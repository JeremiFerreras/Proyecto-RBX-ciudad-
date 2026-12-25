-- Detalles que solo existen cerca de cada jugador: hojas, polillas, lluvia y sonido.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))
local azar = Random.new()

local carpeta = Instance.new("Folder")
carpeta.Name = "AmbienteLocal"
carpeta.Parent = workspace

local function pieza(nombre, tamano, color, transparencia)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Size = tamano
	p.Color = color or Color3.new(1, 1, 1)
	p.Transparency = transparencia or 0
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Parent = carpeta
	return p
end

local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
filtro.RespectCanCollide = true

local function rayo(desde, direccion)
	filtro.FilterDescendantsInstances = { carpeta, game:GetService("Players").LocalPlayer.Character }
	return workspace:Raycast(desde, direccion, filtro)
end

local VIENTO = Vector3.new(1, 0, 0.35).Unit

-- Hojas ----------------------------------------------------------------------------

local HOJAS = {
	Color3.fromRGB(122, 140, 60), Color3.fromRGB(170, 120, 45),
	Color3.fromRGB(150, 80, 40), Color3.fromRGB(190, 160, 60),
}
local sueltos = {}
for i = 1, 32 do
	sueltos[i] = { parte = pieza("Hoja", Vector3.new(0.45, 0.03, 0.3), HOJAS[i % #HOJAS + 1]), vida = 0 }
end

local function nacer(s, centro)
	-- Aparecen a barlovento para cruzar por delante del jugador.
	local punto = centro
		+ Vector3.new(azar:NextNumber(-45, 45), 25, azar:NextNumber(-45, 45))
		- VIENTO * 10
	local suelo = rayo(punto, Vector3.new(0, -80, 0))
	s.suelo = if suelo then suelo.Position.Y else centro.Y - 3
	s.posicion = Vector3.new(punto.X, s.suelo + azar:NextNumber(0.1, 5), punto.Z)
	s.vida = azar:NextNumber(5, 10)
	s.edad = 0
	s.fase = azar:NextNumber(0, math.pi * 2)
	s.rapidez = azar:NextNumber(2.5, 6)
end

local function moverSueltos(centro, t, dt)
	local piezas, marcos = {}, {}
	for _, s in sueltos do
		if s.vida <= 0 or (s.posicion - centro).Magnitude > 75 then
			nacer(s, centro)
		end
		s.vida -= dt
		s.edad += dt
		-- Ráfagas: el viento sube y baja; con él las hojas se levantan y vuelven al suelo.
		local rafaga = math.max(0, math.sin(t * 0.6 + s.posicion.X * 0.05 + s.fase * 0.3))
		local alto = s.suelo + 0.1 + rafaga * (1.2 + math.sin(t * 3 + s.fase))
		local y = s.posicion.Y + (alto - s.posicion.Y) * math.min(1, dt * 1.5)
		local lado = Vector3.new(-VIENTO.Z, 0, VIENTO.X) * math.sin(t * 2 + s.fase)
		local avance = (VIENTO * s.rapidez + lado) * (0.15 + rafaga) * dt
		s.posicion = Vector3.new(s.posicion.X + avance.X, math.max(y, s.suelo + 0.05), s.posicion.Z + avance.Z)
		local giro = s.fase + t * 4 * rafaga
		-- Crecen y encogen suave para no aparecer de golpe.
		s.parte.Transparency = 1 - math.clamp(math.min(s.edad, s.vida) * 2, 0, 1)
		table.insert(piezas, s.parte)
		table.insert(marcos, CFrame.new(s.posicion)
			* CFrame.Angles(math.sin(giro) * rafaga, s.fase + rafaga * t, math.cos(giro * 1.3) * rafaga))
	end
	workspace:BulkMoveTo(piezas, marcos, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Polillas en los faroles más cercanos ----------------------------------------------

local polillas = {}
for i = 1, 24 do
	polillas[i] = {
		parte = pieza("Polilla", Vector3.new(0.22, 0.05, 0.14), Color3.fromRGB(230, 215, 170), 1),
		fase = azar:NextNumber(0, 10),
		radio = azar:NextNumber(0.8, 2.4),
	}
end

-- Con streaming el mapa llega por partes, así que también se atienden las piezas nuevas.
local todos = {}
local function anotar(objeto)
	if objeto.Name == "Street Lamp" and objeto:IsA("BasePart") then
		todos[objeto] = true
	end
end
workspace.DescendantAdded:Connect(anotar)
for _, objeto in workspace:GetDescendants() do
	anotar(objeto)
end

local faroles = {}
local function buscarFaroles(centro)
	local cerca = {}
	for farol in todos do
		if farol.Parent and (farol.Position - centro).Magnitude < 90 then
			table.insert(cerca, farol)
		end
	end
	table.sort(cerca, function(a, b)
		return (a.Position - centro).Magnitude < (b.Position - centro).Magnitude
	end)
	faroles = cerca
end

local function moverPolillas(t, visibles)
	for i, p in polillas do
		local farol = faroles[(i - 1) % 4 + 1] -- hasta 4 faroles, 6 polillas cada uno
		p.parte.Transparency = if visibles and farol then 0 else 1
		if visibles and farol then
			local v = t * 3 + p.fase
			local punto = farol.Position
				+ Vector3.new(0, farol.Size.Y / 2 - 2, 0)
				+ Vector3.new(
					math.cos(v * 1.3) * p.radio,
					math.sin(v * 2.1) * 0.8 + math.sin(v * 9) * 0.12,
					math.sin(v * 1.7) * p.radio
				)
			p.parte.CFrame = CFrame.new(punto) * CFrame.Angles(math.sin(v * 25) * 0.7, v, 0)
		end
	end
end

-- Lluvia ----------------------------------------------------------------------------

local nube = pieza("Lluvia", Vector3.new(90, 1, 90), nil, 1)
local gotas = Instance.new("ParticleEmitter")
gotas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
gotas.Enabled = false
gotas.Rate = 700
gotas.EmissionDirection = Enum.NormalId.Bottom
gotas.Lifetime = NumberRange.new(0.8, 1)
gotas.Speed = NumberRange.new(55, 65)
gotas.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
gotas.Squash = NumberSequence.new(3) -- gotas alargadas
gotas.Size = NumberSequence.new(0.35)
gotas.Color = ColorSequence.new(Color3.fromRGB(185, 205, 235))
gotas.Transparency = NumberSequence.new(0.45)
gotas.LightInfluence = 0.8
gotas.Parent = nube

local charco = pieza("Salpicaduras", Vector3.new(50, 0.1, 50), nil, 1)
local salpicar = Instance.new("ParticleEmitter")
salpicar.Texture = "rbxasset://textures/particles/sparkles_main.dds"
salpicar.Enabled = false
salpicar.Rate = 220
salpicar.Lifetime = NumberRange.new(0.12, 0.25)
salpicar.Speed = NumberRange.new(1, 3)
salpicar.SpreadAngle = Vector2.new(60, 60)
salpicar.Acceleration = Vector3.new(0, -30, 0)
salpicar.Size = NumberSequence.new(0.18)
salpicar.Transparency = NumberSequence.new(0.4)
salpicar.Color = gotas.Color
salpicar.Parent = charco

-- Sonido ----------------------------------------------------------------------------

local sonidos = {}
for nombre, id in Ambiente.SONIDOS do
	if id ~= 0 then
		local s = Instance.new("Sound")
		s.Name = nombre
		s.SoundId = `rbxassetid://{id}`
		s.Looped = true
		s.Volume = 0
		s.Parent = SoundService
		s:Play()
		sonidos[nombre] = s
	end
end

-- Grillos y pájaros no suenan seguido: un rato sí y un rato más largo no.
local turnos = {}
for nombre, tiempos in Ambiente.RATOS do
	turnos[nombre] = { suena = false, falta = azar:NextNumber(3, 8), tiempos = tiempos }
end

local function turno(nombre, dt)
	local r = turnos[nombre]
	r.falta -= dt
	if r.falta <= 0 then
		r.suena = not r.suena
		local rango = if r.suena then r.tiempos.suena else r.tiempos.calla
		r.falta = azar:NextNumber(rango[1], rango[2])
	end
	return if r.suena then 1 else 0
end

-- Cada sonido sube o baja poco a poco según la hora y el clima.
local function mezclarSonido(dt, noche, lluvia, techo, rapidez)
	local metas = {
		pajaros = if noche or lluvia then 0 else turno("pajaros", dt),
		grillos = if noche and not lluvia then turno("grillos", dt) else 0,
		-- Casi imperceptible al caminar; se nota de verdad al correr.
		viento = Ambiente.VIENTO_QUIETO
			+ (1 - Ambiente.VIENTO_QUIETO) * math.clamp((rapidez - 12) / 10, 0, 1),
		lluvia = if lluvia then (if techo then 0.4 else 1) else 0,
	}
	for nombre, s in sonidos do
		local volumen = Ajustes.leer(game:GetService("Players").LocalPlayer, "volAmbiente") / 10
		local meta = metas[nombre] * Ambiente.VOLUMEN[nombre] * volumen
		s.Volume += (meta - s.Volume) * math.min(1, dt * 0.7)
	end
end

-- Bucle -----------------------------------------------------------------------------

local techo = false
local revisar = 0

RunService.RenderStepped:Connect(function(dt)
	local camara = workspace.CurrentCamera
	if not camara then
		return
	end
	local personaje = game:GetService("Players").LocalPlayer.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	local centro = if raiz then raiz.Position else camara.CFrame.Position
	local t = os.clock()
	local noche = workspace:GetAttribute("Noche") == true
	local lluvia = workspace:GetAttribute("Lluvia") == true

	revisar -= dt
	if revisar <= 0 then
		revisar = 0.5
		buscarFaroles(centro)
		techo = rayo(camara.CFrame.Position, Vector3.new(0, 80, 0)) ~= nil
		local suelo = rayo(centro, Vector3.new(0, -30, 0))
		charco.Position = if suelo then suelo.Position + Vector3.new(0, 0.1, 0) else centro - Vector3.new(0, 3, 0)
	end

	moverSueltos(centro, t, dt)
	moverPolillas(t, noche and not lluvia)

	nube.Position = camara.CFrame.Position + Vector3.new(0, 35, 0)
	gotas.Enabled = lluvia and not techo -- bajo techo no llueve
	salpicar.Enabled = lluvia and not techo
	local v = if raiz then raiz.AssemblyLinearVelocity else Vector3.zero
	mezclarSonido(dt, noche, lluvia, techo, Vector3.new(v.X, 0, v.Z).Magnitude)
end)
