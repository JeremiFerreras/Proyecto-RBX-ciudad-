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

local escalada = Instance.new("RemoteEvent")
escalada.Name = "Trepar"
escalada.Parent = ReplicatedStorage

local ESCALADA_MAXIMA = 20 -- segundos; nadie se queda colgado para siempre

local estados = {} -- jugador -> { correr, agachado, estamina, agotado, cansado, escalando }

local function alEntrar(jugador)
	if estados[jugador] then
		return
	end
	local estado = { correr = false, agachado = false, estamina = ESTAMINA_MAXIMA, agotado = false, pausa = 0, caida = 0, ultimoSalto = 0, cansado = 0, seguidos = 0, descanso = 0, ultimoPulso = 0 }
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
		estado.escalando, estado.seguidos, estado.descanso = nil, 0, 0
		jugador:SetAttribute("CosteSalto", Reglas.costeSalto(1))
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

local function gastar(estado, cantidad)
	estado.estamina = math.max(0, estado.estamina - cantidad)
	estado.descanso = 0
	if estado.estamina == 0 then
		estado.agotado = true
		estado.cansado = SEGUNDOS_CANSADO
	end
end

-- Cada salto gasta estamina. El cliente avisa; aquí se cobra.
salto.OnServerEvent:Connect(function(jugador)
	local estado = estados[jugador]
	if not estado or os.clock() - estado.ultimoSalto < 0.4 then
		return
	end
	local seguido = os.clock() - estado.ultimoSalto < Reglas.SALTO_VENTANA
	estado.seguidos = if seguido then estado.seguidos + 1 else 1
	estado.ultimoSalto = os.clock()
	gastar(estado, Reglas.costeSalto(estado.seguidos))
	estado.pausa = Reglas.SALTO_PAUSA
end)

-- Para que los demás oigan la escalada. Quien trepa ya pone sus propios sonidos.
local function avisar(jugador, evento)
	for _, otro in Players:GetPlayers() do
		if otro ~= jugador then
			escalada:FireClient(otro, jugador, evento)
		end
	end
end

local function soltar(jugador, estado, arriba)
	avisar(jugador, if arriba then "arriba" else "soltar")
	estado.escalando = nil
	estado.caida = 0
	if jugador.Character then
		jugador.Character:SetAttribute("Borde", nil)
	end
end

-- El cuerpo lo mueve el cliente; aquí se cobra la estamina y se avisa a los demás.
--   "agarrar", altura del borde, sube solo · "borde", altura · "pulso" · "soltar", llegó arriba
escalada.OnServerEvent:Connect(function(jugador, accion, alto, auto)
	local estado = estados[jugador]
	local personaje = jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if not estado or not raiz then
		return
	end
	local alturaValida = type(alto) == "number" and math.abs(alto - raiz.Position.Y) < 17
	if accion == "agarrar" and alturaValida and not estado.escalando then
		local coste = if auto == true then Reglas.ESCALAR_AUTO else Reglas.ESCALAR_AGARRE
		if estado.agotado or estado.estamina < coste then
			return
		end
		estado.escalando = { desde = os.clock(), auto = auto == true }
		estado.caida = 0 -- agarrarse corta la caída
		gastar(estado, coste)
		personaje:SetAttribute("Borde", alto)
		avisar(jugador, "agarrar")
	elseif accion == "borde" and alturaValida and estado.escalando then
		personaje:SetAttribute("Borde", alto)
	elseif accion == "pulso" and estado.escalando and os.clock() - estado.ultimoPulso >= 0.08 then
		estado.ultimoPulso = os.clock()
		gastar(estado, Reglas.ESCALAR_PULSO)
		avisar(jugador, "pulso")
	elseif accion == "soltar" and estado.escalando then
		soltar(jugador, estado, alto == false) -- aquí el segundo dato es "se soltó"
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
		local colgado = estado.escalando
		local corriendo = estado.correr and not estado.agachado and not estado.agotado and moviendose and not colgado

		estado.cansado = math.max(0, estado.cansado - dt)
		if colgado then
			estado.caida = 0
		else
			danoPorCaida(estado, humanoid, v.Y)
		end
		estado.pausa = math.max(0, estado.pausa - dt)

		if estado.seguidos > 0 and os.clock() - estado.ultimoSalto >= Reglas.SALTO_VENTANA then
			estado.seguidos = 0
		end
		if colgado then
			estado.pausa = math.max(estado.pausa, Reglas.SALTO_PAUSA)
			if not colgado.auto then
				gastar(estado, Reglas.ESCALAR_COLGADO * dt)
			end
			-- Sin fuerzas te sueltas.
			if (estado.estamina == 0 and not colgado.auto) or humanoid.Health <= 0
				or os.clock() - colgado.desde > ESCALADA_MAXIMA
			then
				soltar(jugador, estado)
			end
		elseif corriendo then
			gastar(estado, ESTAMINA_MAXIMA / Reglas.SEGUNDOS_VACIAR * dt)
		elseif estado.pausa == 0 and not (estado.agachado and moviendose) then
			-- Agachado y en movimiento no se gasta ni se recupera.
			local segundos = if moviendose then SEGUNDOS_LLENAR_CAMINANDO else SEGUNDOS_LLENAR_QUIETO
			local ritmo = Reglas.ritmoRecuperar(estado.descanso)
			estado.descanso += dt
			estado.estamina = math.min(ESTAMINA_MAXIMA, estado.estamina + ESTAMINA_MAXIMA / segundos * ritmo * dt)
			if estado.estamina >= MINIMO_TRAS_AGOTARSE and estado.cansado == 0 then
				estado.agotado = false
			end
		end

		local coste = Reglas.costeSalto(estado.seguidos + 1)
		if jugador:GetAttribute("CosteSalto") ~= coste then
			jugador:SetAttribute("CosteSalto", coste)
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
