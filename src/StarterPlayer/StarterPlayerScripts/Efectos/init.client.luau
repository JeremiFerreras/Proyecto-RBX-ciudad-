-- Sonidos sueltos (puertas, asientos, jadeo, clics), vaho, relámpagos y ventiladores.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))

local local_ = Players.LocalPlayer
local azar = Random.new()

local function sonar(nombre, padre, volumen)
	local id = Ambiente.EFECTOS[nombre]
	if id == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = volumen * Ajustes.leer(local_, "volAmbiente") / 10
	s.PlaybackSpeed = azar:NextNumber(0.95, 1.05)
	s.RollOffMaxDistance = 60
	s.Parent = padre or SoundService
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
end

-- Puertas -------------------------------------------------------------------

local function puerta(objeto)
	if objeto.Name == "Tirador" and objeto:IsA("BasePart") then
		objeto:GetAttributeChangedSignal("Abierta"):Connect(function()
			sonar(if objeto:GetAttribute("Abierta") then "puerta_abrir" else "puerta_cerrar", objeto, 0.6)
		end)
	end
end
workspace.DescendantAdded:Connect(puerta)
for _, objeto in workspace:GetDescendants() do
	puerta(objeto)
end

-- Jugadores: asiento, jadeo y vaho -----------------------------------------

local alientos = {} -- jugador -> { emisor, falta }

local function prepararPersonaje(jugador, personaje)
	local humanoid = personaje:WaitForChild("Humanoid", 10)
	local cabeza = personaje:WaitForChild("Head", 10)
	if not humanoid or not cabeza then
		return
	end
	humanoid.Seated:Connect(function(sentado)
		if sentado then
			sonar("asiento", cabeza, 0.5)
		end
	end)

	local boca = Instance.new("Attachment")
	boca.Position = Vector3.new(0, -0.2, -0.65)
	boca.Parent = cabeza
	local vaho = Instance.new("ParticleEmitter")
	vaho.Texture = "rbxasset://textures/particles/smoke_main.dds"
	vaho.Enabled = false
	vaho.EmissionDirection = Enum.NormalId.Front
	vaho.Lifetime = NumberRange.new(0.8, 1.4)
	vaho.Speed = NumberRange.new(0.8, 1.4)
	vaho.SpreadAngle = Vector2.new(12, 12)
	vaho.Drag = 1.5
	vaho.Acceleration = Vector3.new(0, 0.4, 0)
	vaho.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	vaho.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	vaho.Parent = boca
	alientos[jugador] = { emisor = vaho, falta = azar:NextNumber(0, 3) }
end

local function prepararJugador(jugador)
	jugador.CharacterAdded:Connect(function(personaje)
		prepararPersonaje(jugador, personaje)
	end)
	if jugador.Character then
		task.spawn(prepararPersonaje, jugador, jugador.Character)
	end
	jugador:GetAttributeChangedSignal("Cansado"):Connect(function()
		local cabeza = jugador.Character and jugador.Character:FindFirstChild("Head")
		if jugador:GetAttribute("Cansado") and cabeza then
			sonar("jadeo", cabeza, 0.7)
		end
	end)
end
Players.PlayerAdded:Connect(prepararJugador)
for _, jugador in Players:GetPlayers() do
	prepararJugador(jugador)
end
Players.PlayerRemoving:Connect(function(jugador)
	alientos[jugador] = nil
end)

-- Clics del menú de Configuración ------------------------------------------

local function clic(objeto)
	if objeto:IsA("TextButton") and objeto:FindFirstAncestor("Configuracion") then
		objeto.Activated:Connect(function()
			sonar("clic", nil, 0.4)
		end)
	end
end
local gui = local_:WaitForChild("PlayerGui")
gui.DescendantAdded:Connect(clic)
for _, objeto in gui:GetDescendants() do
	clic(objeto)
end

-- Relámpagos ---------------------------------------------------------------

local destello = Instance.new("ColorCorrectionEffect")
destello.Name = "Relampago"
destello.Parent = Lighting

task.spawn(function()
	ReplicatedStorage:WaitForChild("Relampago").OnClientEvent:Connect(function(tarda)
		-- Dos destellos seguidos, el segundo más flojo.
		for _, brillo in { 0.35, 0.2 } do
			destello.Brightness = brillo
			task.wait(0.07)
			destello.Brightness = 0
			task.wait(0.09)
		end
		task.wait(tarda)
		-- Cuanto más tarda, más lejos cayó y más bajo suena.
		sonar("trueno", nil, math.clamp(1 - tarda / 8, 0.3, 0.9))
	end)
end)

-- Ventiladores de azotea ----------------------------------------------------

local carpeta = Instance.new("Folder")
carpeta.Name = "Ventiladores"
carpeta.Parent = workspace

local function pieza(tamano, color, marco)
	local p = Instance.new("Part")
	p.Size = tamano
	p.Color = color
	p.CFrame = marco
	p.Material = Enum.Material.Metal
	p.Anchored = true
	p.CanTouch, p.CanQuery, p.CastShadow = false, false, false
	p.Parent = carpeta
	return p
end

local aspas = {}
for _, punto in Ambiente.VENTILADORES do
	local base = CFrame.new(punto[1], punto[2], punto[3])
	pieza(Vector3.new(6, 1.6, 6), Color3.fromRGB(115, 118, 122), base * CFrame.new(0, 0.8, 0))
	pieza(Vector3.new(5.2, 0.1, 5.2), Color3.fromRGB(35, 36, 40), base * CFrame.new(0, 1.65, 0)).CanCollide = false
	local centro = base * CFrame.new(0, 1.8, 0)
	local fase = azar:NextNumber(0, math.pi)
	for i = 0, 1 do
		local p = pieza(Vector3.new(4.8, 0.12, 0.7), Color3.fromRGB(160, 163, 168), centro)
		p.CanCollide = false
		table.insert(aspas, { parte = p, centro = centro, fase = fase + i * math.pi / 2 })
	end
end

-- Bucle --------------------------------------------------------------------

local giro = 0
RunService.RenderStepped:Connect(function(dt)
	giro = (giro + dt * 7) % (math.pi * 2)
	local piezas, marcos = {}, {}
	for _, a in aspas do
		table.insert(piezas, a.parte)
		table.insert(marcos, a.centro * CFrame.Angles(0, giro + a.fase, 0))
	end
	workspace:BulkMoveTo(piezas, marcos, Enum.BulkMoveMode.FireCFrameChanged)

	local noche = workspace:GetAttribute("Noche") == true
	for jugador, a in alientos do
		a.falta -= dt
		if a.falta <= 0 then
			local cansado = jugador:GetAttribute("Cansado") == true
			a.falta = if cansado then 1 else azar:NextNumber(2.6, 3.4)
			if noche and a.emisor.Parent then
				a.emisor:Emit(if cansado then 9 else 5)
			end
		end
	end
end)
