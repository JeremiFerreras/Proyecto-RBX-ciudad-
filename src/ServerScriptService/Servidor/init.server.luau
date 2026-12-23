-- El servidor decide velocidad, estamina, vida y dinero, para que todos vean lo mismo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Poses = require(ReplicatedStorage:WaitForChild("Poses"))

local VIDA_MAXIMA = 150
local DINERO_INICIAL = 0
local ESTAMINA_MAXIMA = 100
local SEGUNDOS_VACIAR = 8 -- corriendo
local SEGUNDOS_LLENAR_CAMINANDO = 6
local SEGUNDOS_LLENAR_QUIETO = 3
local MINIMO_TRAS_AGOTARSE = 20

local remoto = Instance.new("RemoteEvent")
remoto.Name = "EstadoMovimiento"
remoto.Parent = ReplicatedStorage

local estados = {} -- jugador -> { correr, agachado, estamina, agotado }

local function alEntrar(jugador)
	if estados[jugador] then
		return
	end
	local estado = { correr = false, agachado = false, estamina = ESTAMINA_MAXIMA, agotado = false }
	estados[jugador] = estado
	jugador:SetAttribute("Estamina", ESTAMINA_MAXIMA)
	jugador:SetAttribute("Dinero", DINERO_INICIAL)

	local function alAparecer(personaje)
		estado.correr, estado.agachado, estado.agotado = false, false, false
		estado.estamina = ESTAMINA_MAXIMA
		personaje:SetAttribute("Agachado", false)
		local humanoid = personaje:WaitForChild("Humanoid")
		humanoid.MaxHealth = VIDA_MAXIMA
		humanoid.Health = VIDA_MAXIMA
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

		if corriendo then
			estado.estamina = math.max(0, estado.estamina - ESTAMINA_MAXIMA / SEGUNDOS_VACIAR * dt)
			if estado.estamina == 0 then
				estado.agotado = true
			end
		else
			local segundos = if moviendose then SEGUNDOS_LLENAR_CAMINANDO else SEGUNDOS_LLENAR_QUIETO
			estado.estamina = math.min(ESTAMINA_MAXIMA, estado.estamina + ESTAMINA_MAXIMA / segundos * dt)
			if estado.estamina >= MINIMO_TRAS_AGOTARSE then
				estado.agotado = false
			end
		end

		local visible = math.floor(estado.estamina + 0.5)
		if jugador:GetAttribute("Estamina") ~= visible then
			jugador:SetAttribute("Estamina", visible)
		end

		if personaje:GetAttribute("Agachado") ~= estado.agachado then
			personaje:SetAttribute("Agachado", estado.agachado)
		end
		local velocidades = Poses.VELOCIDAD
		local velocidad = if estado.agachado
			then velocidades.agachado
			elseif estado.correr and not estado.agotado then velocidades.correr
			else velocidades.caminar
		if humanoid.WalkSpeed ~= velocidad then
			humanoid.WalkSpeed = velocidad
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
