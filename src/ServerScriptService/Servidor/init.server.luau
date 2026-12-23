-- El servidor decide la velocidad y publica quién está agachado, para que todos lo vean.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Poses = require(ReplicatedStorage:WaitForChild("Poses"))

local remoto = Instance.new("RemoteEvent")
remoto.Name = "EstadoMovimiento"
remoto.Parent = ReplicatedStorage

local function aplicar(personaje, correr, agachado)
	local humanoid = personaje:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	personaje:SetAttribute("Agachado", agachado)
	local v = Poses.VELOCIDAD
	humanoid.WalkSpeed = if agachado then v.agachado elseif correr then v.correr else v.caminar
end

remoto.OnServerEvent:Connect(function(jugador, correr, agachado)
	if typeof(correr) ~= "boolean" or typeof(agachado) ~= "boolean" or not jugador.Character then
		return
	end
	aplicar(jugador.Character, correr, agachado)
end)

local function alEntrar(jugador)
	jugador.CharacterAdded:Connect(function(personaje)
		personaje:WaitForChild("Humanoid")
		aplicar(personaje, false, false)
	end)
	if jugador.Character then
		aplicar(jugador.Character, false, false)
	end
end

Players.PlayerAdded:Connect(alEntrar)
for _, jugador in Players:GetPlayers() do
	alEntrar(jugador)
end
