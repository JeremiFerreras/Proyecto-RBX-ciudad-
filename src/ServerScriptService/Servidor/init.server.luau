-- El servidor decide velocidad, estamina, vida y dinero, para que todos vean lo mismo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Poses = require(ReplicatedStorage:WaitForChild("Poses"))
local Reglas = require(ReplicatedStorage:WaitForChild("Reglas"))

-- Quita la placa de plantilla. Los puntos de aparición están en el mapa (workspace.Apariciones);
-- Roblox reparte a los jugadores entre ellos.
for _, objeto in workspace:GetDescendants() do
	if objeto:IsA("BasePart") and objeto.Name == "Baseplate" then
		objeto:Destroy()
	end
end

local VIDA_MAXIMA = 150
local DINERO_INICIAL = 0
local ESTAMINA_MAXIMA = 100
local SEGUNDOS_VACIAR = 8 -- corriendo
local SEGUNDOS_LLENAR_CAMINANDO = 6
local SEGUNDOS_LLENAR_QUIETO = 3
local MINIMO_TRAS_AGOTARSE = 20
local SEGUNDOS_CANSADO = 4 -- más lento por dejar la estamina en 0

local remoto = Instance.new("RemoteEvent")
remoto.Name = "EstadoMovimiento"
remoto.Parent = ReplicatedStorage

local salto = Instance.new("RemoteEvent")
salto.Name = "Salto"
salto.Parent = ReplicatedStorage

local estados = {} -- jugador -> { correr, agachado, estamina, agotado, cansado }

local function alEntrar(jugador)
	if estados[jugador] then
		return
	end
	local estado = { correr = false, agachado = false, estamina = ESTAMINA_MAXIMA, agotado = false, pausa = 0, caida = 0, ultimoSalto = 0, cansado = 0 }
	estados[jugador] = estado
	-- El Shift Lock de Roblox usa la misma tecla que correr; el juego trae su propia cámara.
	pcall(function() -- el simulador de pruebas no tiene esta propiedad
		jugador.DevEnableMouseLock = false
	end)
	jugador:SetAttribute("Estamina", ESTAMINA_MAXIMA)
	jugador:SetAttribute("Dinero", DINERO_INICIAL)

	local function alAparecer(personaje)
		estado.correr, estado.agachado, estado.agotado = false, false, false
		estado.estamina, estado.cansado = ESTAMINA_MAXIMA, 0
		estado.pausa, estado.caida, estado.pose, estado.joints = 0, 0, nil, nil
		jugador:SetAttribute("Cansado", false)
		personaje:SetAttribute("Agachado", false)
		local humanoid = personaje:WaitForChild("Humanoid")
		humanoid.MaxHealth = VIDA_MAXIMA
		humanoid.Health = VIDA_MAXIMA
		personaje:SetAttribute("Velocidad", Poses.VELOCIDAD.caminar)
		humanoid.WalkSpeed = Poses.VELOCIDAD.caminar
	end
	jugador.CharacterAdded:Connect(alAparecer)
	if jugador.Character then
		alAparecer(jugador.Character)
	end
end

remoto.OnServerEvent:Connect(function(jugador, correr, agachado)
	local estado = estados[jugador]
	if not estado or typeof(correr) ~= "boolean" or typeof(agachado) ~= "boolean" then
		return
	end
	estado.correr, estado.agachado = correr, agachado
end)

-- Cada salto gasta estamina. El cliente avisa; aquí se cobra.
salto.OnServerEvent:Connect(function(jugador)
	local estado = estados[jugador]
	if not estado or os.clock() - estado.ultimoSalto < 0.4 then
		return
	end
	estado.ultimoSalto = os.clock()
	estado.estamina = math.max(0, estado.estamina - Reglas.SALTO_COSTE)
	estado.pausa = Reglas.SALTO_PAUSA
	if estado.estamina == 0 then
		estado.agotado = true
		estado.cansado = SEGUNDOS_CANSADO
	end
end)

local function danoPorCaida(estado, humanoid, velocidadY)
	local s = humanoid:GetState()
	if s == Enum.HumanoidStateType.Swimming or s == Enum.HumanoidStateType.Climbing then
		estado.caida = 0
	elseif velocidadY < -5 then
		estado.caida = math.max(estado.caida, -velocidadY)
	elseif estado.caida > 0 then
		local dano = Reglas.danoCaida(estado.caida)
		estado.caida = 0
		if dano > 0 then
			humanoid:TakeDamage(dano)
		end
	end
end

-- El servidor también dobla el cuerpo al agacharse: así la zona donde te pueden
-- dar baja de verdad, y la caja invisible de la raíz no cuenta para los rayos.
local function cuerpoAgachado(jugador, estado, dt)
	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if not raiz or (not estado.agachado and not estado.pose) then
		return
	end
	if not estado.pose then
		estado.pose, estado.joints = Poses.nuevoEstado(), {}
		for _, d in personaje:GetDescendants() do
			if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
				estado.joints[d.Name] = d
			end
		end
	end
	raiz.CanQuery = not estado.agachado
	local v = raiz.AssemblyLinearVelocity
	local pose = Poses.calcular(estado.pose, {
		velocidad = Vector3.new(v.X, 0, v.Z).Magnitude,
		velocidadY = v.Y,
		enAire = false,
		agachado = estado.agachado,
		tiempo = os.clock(),
	}, dt)
	local listo = not estado.agachado and estado.pose.agachado.x < 0.02
	for nombre, a in pose do
		local joint = estado.joints[nombre]
		if joint then
			joint.Transform = if listo
				then CFrame.identity
				else CFrame.new(a.lado, a.subir, 0) * CFrame.Angles(math.rad(a.x), math.rad(a.y), math.rad(a.z))
		end
	end
	if listo then
		estado.pose, estado.joints = nil, nil
	end
end

RunService.PreSimulation:Connect(function(dt)
	for jugador, estado in estados do
		cuerpoAgachado(jugador, estado, dt)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for jugador, estado in estados do
		local personaje = jugador.Character
		local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if not humanoid or not raiz then
			continue
		end

		local v = raiz.AssemblyLinearVelocity
		local moviendose = Vector3.new(v.X, 0, v.Z).Magnitude > 1
		local corriendo = estado.correr and not estado.agachado and not estado.agotado and moviendose

		estado.cansado = math.max(0, estado.cansado - dt)
		danoPorCaida(estado, humanoid, v.Y)
		estado.pausa = math.max(0, estado.pausa - dt)

		if corriendo then
			estado.estamina = math.max(0, estado.estamina - ESTAMINA_MAXIMA / SEGUNDOS_VACIAR * dt)
			if estado.estamina == 0 then
				estado.agotado = true
				estado.cansado = SEGUNDOS_CANSADO
			end
		elseif estado.pausa == 0 and not (estado.agachado and moviendose) then
			-- Agachado y en movimiento no se gasta ni se recupera.
			local segundos = if moviendose then SEGUNDOS_LLENAR_CAMINANDO else SEGUNDOS_LLENAR_QUIETO
			estado.estamina = math.min(ESTAMINA_MAXIMA, estado.estamina + ESTAMINA_MAXIMA / segundos * dt)
			if estado.estamina >= MINIMO_TRAS_AGOTARSE and estado.cansado == 0 then
				estado.agotado = false
			end
		end

		local visible = math.floor(estado.estamina + 0.5)
		if jugador:GetAttribute("Estamina") ~= visible then
			jugador:SetAttribute("Estamina", visible)
		end
		if jugador:GetAttribute("Cansado") ~= (estado.cansado > 0) then
			jugador:SetAttribute("Cansado", estado.cansado > 0)
		end

		if personaje:GetAttribute("Agachado") ~= estado.agachado then
			personaje:SetAttribute("Agachado", estado.agachado)
		end
		local velocidades = Poses.VELOCIDAD
		local velocidad = if estado.agachado
			then velocidades.agachado
			elseif estado.cansado > 0 then velocidades.cansado
			elseif estado.correr and not estado.agotado then velocidades.correr
			else velocidades.caminar
		-- El servidor fija la velocidad a la que se quiere llegar; cada cliente acelera hasta ella
		-- (ver Movimiento), sin el retardo de la red.
		if personaje:GetAttribute("Velocidad") ~= velocidad then
			personaje:SetAttribute("Velocidad", velocidad)
		end
	end
end)

Players.PlayerAdded:Connect(alEntrar)
Players.PlayerRemoving:Connect(function(jugador)
	estados[jugador] = nil
end)
for _, jugador in Players:GetPlayers() do
	task.spawn(alEntrar, jugador)
end
