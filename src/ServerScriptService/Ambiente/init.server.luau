-- Ambiente global: hora, cielo, luces, ventanas, alcantarillas, luciérnagas y clima.
-- Lo decide el servidor para que todos vean lo mismo.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local azar = Random.new()

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Momentos clave del cielo; entre uno y otro se mezcla.
local function momento(hora, brillo, exterior, interior, aire, ocaso, densidad, neblina, tinte, exposicion)
	return {
		hora = hora, brillo = brillo, exterior = exterior, interior = interior, aire = aire,
		ocaso = ocaso, densidad = densidad, neblina = neblina, tinte = tinte, exposicion = exposicion,
	}
end
local NOCHE_EXT, NOCHE_INT = rgb(92, 104, 140), rgb(62, 68, 92)
local CIELO = {
	momento(0, 1.6, NOCHE_EXT, NOCHE_INT, rgb(70, 84, 120), rgb(30, 40, 70), 0.28, 1, rgb(225, 232, 255), 0.15),
	momento(5.2, 1.6, NOCHE_EXT, NOCHE_INT, rgb(80, 90, 125), rgb(45, 50, 80), 0.3, 1.2, rgb(225, 232, 255), 0.15),
	momento(6.3, 1.8, rgb(150, 125, 120), rgb(90, 80, 85), rgb(235, 180, 140), rgb(190, 110, 90), 0.34, 1.8, rgb(255, 232, 215), 0.05),
	momento(7.5, 2.3, rgb(138, 140, 148), rgb(80, 80, 86), rgb(205, 215, 230), rgb(150, 140, 135), 0.3, 1.2, rgb(255, 248, 238), 0),
	momento(12, 2.6, rgb(140, 145, 155), rgb(78, 80, 88), rgb(195, 212, 235), rgb(110, 125, 150), 0.27, 0.8, rgb(255, 252, 247), 0),
	momento(16.2, 2.5, rgb(148, 134, 125), rgb(84, 76, 74), rgb(230, 200, 165), rgb(170, 115, 80), 0.3, 1.3, rgb(255, 238, 215), 0),
	momento(17.6, 2.1, rgb(150, 112, 105), rgb(92, 72, 76), rgb(240, 160, 110), rgb(200, 90, 65), 0.34, 2, rgb(255, 222, 195), 0.05),
	momento(18.8, 1.6, NOCHE_EXT, NOCHE_INT, rgb(85, 92, 130), rgb(60, 48, 85), 0.3, 1.2, rgb(228, 232, 255), 0.15),
	momento(24, 1.6, NOCHE_EXT, NOCHE_INT, rgb(70, 84, 120), rgb(30, 40, 70), 0.28, 1, rgb(225, 232, 255), 0.15),
}

-- Brillo general de la ciudad, por encima de las horas del día: subir o bajar aquí.
local FACTOR_BRILLO = 0.85
local AJUSTE_EXPOSICION = -0.15
local FACTOR_AMBIENTE = 0.92

-- Devuelve el único efecto de esa clase y apaga las copias que traiga el mapa.
local function efecto(clase, padre)
	local elegido
	for _, hijo in padre:GetChildren() do
		if hijo:IsA(clase) then
			if not elegido then
				elegido = hijo
			elseif hijo:IsA("PostEffect") then
				hijo.Enabled = false
			end
		end
	end
	if not elegido then
		elegido = Instance.new(clase)
		elegido.Parent = padre
	end
	return elegido
end

for _, hijo in Lighting:GetChildren() do
	if hijo:IsA("DepthOfFieldEffect") then
		hijo.Enabled = false -- emborrona la ciudad a lo lejos
	end
end
local atmosfera = efecto("Atmosphere", Lighting)
local color = efecto("ColorCorrectionEffect", Lighting)
local bloom = efecto("BloomEffect", Lighting)
local rayos = efecto("SunRaysEffect", Lighting)
bloom.Intensity, bloom.Size, bloom.Threshold = 0.35, 24, 1.6
rayos.Intensity, rayos.Spread = 0.05, 0.7
color.Contrast, color.Saturation = 0.06, 0.05
local terreno = workspace:FindFirstChildOfClass("Terrain")
local nubes = terreno and efecto("Clouds", terreno)

local lluvia = 0 -- 0 seco, 1 lloviendo; cambia poco a poco

local function pintar(hora)
	local i = 1
	while CIELO[i + 1].hora <= hora do
		i += 1
	end
	local a, b = CIELO[i], CIELO[i + 1]
	local t = (hora - a.hora) / (b.hora - a.hora)
	local function n(campo)
		return a[campo] + (b[campo] - a[campo]) * t
	end
	local gris = rgb(120, 128, 140)
	Lighting.ClockTime = hora
	Lighting.Brightness = n("brillo") * FACTOR_BRILLO * (1 - 0.4 * lluvia)
	Lighting.OutdoorAmbient = rgb(0, 0, 0):Lerp(a.exterior:Lerp(b.exterior, t), FACTOR_AMBIENTE)
	Lighting.Ambient = rgb(0, 0, 0):Lerp(a.interior:Lerp(b.interior, t), FACTOR_AMBIENTE)
	Lighting.ExposureCompensation = n("exposicion") + AJUSTE_EXPOSICION
	atmosfera.Color = a.aire:Lerp(b.aire, t):Lerp(gris, lluvia * 0.6)
	atmosfera.Decay = a.ocaso:Lerp(b.ocaso, t)
	atmosfera.Density = n("densidad") + 0.12 * lluvia
	atmosfera.Haze = n("neblina") + 1.5 * lluvia
	atmosfera.Glare = 0.2 * (1 - lluvia)
	color.TintColor = a.tinte:Lerp(b.tinte, t)
	if nubes then
		nubes.Cover = 0.45 + 0.4 * lluvia
		nubes.Density = 0.25 + 0.5 * lluvia
		nubes.Color = rgb(235, 235, 240):Lerp(rgb(135, 140, 150), lluvia)
	end
end

-- Piezas del mapa ---------------------------------------------------------------

local luces, focos, ventanas = {}, {}, {}
local calles, matas = {}, {}

local function esVidrio(p)
	if p.Material ~= Enum.Material.SmoothPlastic or p.Color ~= rgb(163, 162, 165) or p.Transparency >= 0.9 then
		return false
	end
	local s = p.Size
	local lados = { s.X, s.Y, s.Z }
	table.sort(lados)
	return lados[1] <= 0.2 and lados[2] >= 2 and math.abs(p.CFrame.UpVector.Y) > 0.9 and s.Y >= 2
end

for _, d in workspace:GetDescendants() do
	if d:IsA("PointLight") then
		local p = d.Parent
		if p and p.Name == "Street Lamp" then
			d.Color, d.Range, d.Brightness, d.Shadows = rgb(255, 205, 140), 44, 1.6, false
			table.insert(luces, d)
		elseif p and p:IsA("BasePart") and p.Size.Magnitude < 1 then
			d.Color, d.Shadows = rgb(255, 214, 160), false
			table.insert(luces, d)
			if p.Transparency < 1 then
				table.insert(focos, { parte = p, material = p.Material })
			end
		end
	elseif d:IsA("BasePart") then
		if esVidrio(d) then
			-- Solo se enciende una parte de las ventanas, como en una ciudad de verdad.
			if azar:NextNumber() < 0.4 then
				local calida = azar:NextNumber()
				table.insert(ventanas, {
					parte = d, color = d.Color, material = d.Material,
					luz = rgb(190, 140, 80):Lerp(rgb(200, 180, 135), calida),
				})
			end
		elseif d.Name == "Road" then
			table.insert(calles, d)
		elseif d.Name == "Bush" or d.Name == "Plant" then
			table.insert(matas, d)
		end
	end
end

local function encender(noche, poco)
	for _, luz in luces do
		luz.Enabled = noche
	end
	for _, f in focos do
		f.parte.Material = if noche then Enum.Material.Neon else f.material
	end
	task.spawn(function()
		for i, v in ventanas do
			v.parte.Material = if noche then Enum.Material.Neon else v.material
			v.parte.Color = if noche then v.luz else v.color
			-- Al anochecer se van encendiendo por tandas.
			if poco and i % 25 == 0 then
				task.wait(0.15)
			end
		end
	end)
end

-- Alcantarillas con vapor, repartidas por las calles.
local carpeta = Instance.new("Folder")
carpeta.Name = "Ambiente"
carpeta.Parent = workspace

local puestas = {}
for _, calle in calles do
	if #puestas >= 22 then
		break
	end
	local s = calle.Size
	if calle.CFrame.UpVector.Y < 0.99 or math.min(s.X, s.Z) < 6 then
		continue
	end
	local punto = calle.Position + Vector3.new(0, s.Y / 2 + 0.05, 0)
	local lejos = true
	for _, otro in puestas do
		if (otro - punto).Magnitude < 117 then
			lejos = false
			break
		end
	end
	if not lejos then
		continue
	end
	table.insert(puestas, punto)

	local tapa = Instance.new("Part")
	tapa.Name = "Alcantarilla"
	tapa.Shape = Enum.PartType.Cylinder
	tapa.Size = Vector3.new(0.1, 3.2, 3.2)
	tapa.CFrame = CFrame.new(punto) * CFrame.Angles(0, 0, math.rad(90))
	tapa.Material = Enum.Material.DiamondPlate
	tapa.Color = rgb(55, 55, 60)
	tapa.Anchored, tapa.CanCollide = true, false
	tapa.Parent = carpeta

	local salida = Instance.new("Attachment")
	salida.CFrame = CFrame.Angles(0, 0, math.rad(-90)) -- su "arriba" apunta al cielo
	salida.Parent = tapa
	local vapor = Instance.new("ParticleEmitter")
	vapor.Texture = "rbxasset://textures/particles/smoke_main.dds"
	vapor.Rate = 5
	vapor.Lifetime = NumberRange.new(2.5, 4)
	vapor.Speed = NumberRange.new(1.2, 2.5)
	vapor.SpreadAngle = Vector2.new(12, 12)
	vapor.Acceleration = Vector3.new(0.6, 0.4, 0.2)
	vapor.Rotation = NumberRange.new(0, 360)
	vapor.RotSpeed = NumberRange.new(-20, 20)
	vapor.LightInfluence = 1
	vapor.Color = ColorSequence.new(rgb(220, 222, 228))
	vapor.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 6) })
	vapor.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	vapor.Parent = salida
end

-- Luciérnagas sobre arbustos y plantas.
local luciernagas = {}
for i, mata in matas do
	if i > 50 then
		break
	end
	local l = Instance.new("ParticleEmitter")
	l.Name = "Luciernagas"
	l.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	l.Enabled = false
	l.Rate = 1.5
	l.Lifetime = NumberRange.new(3, 6)
	l.Speed = NumberRange.new(0.4, 1.4)
	l.SpreadAngle = Vector2.new(180, 180)
	l.Drag = 0.4
	l.LightEmission, l.LightInfluence, l.Brightness = 1, 0, 3
	l.Color = ColorSequence.new(rgb(210, 255, 120))
	l.Size = NumberSequence.new(0.22)
	l.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.5, 0.8),
		NumberSequenceKeypoint.new(0.7, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	l.Parent = mata
	table.insert(luciernagas, l)
end

-- Reloj y clima -----------------------------------------------------------------

local hora = Ambiente.HORA_INICIAL
local noche = Ambiente.esNoche(hora)
local lloviendo = false
local faltaClima = azar:NextNumber(Ambiente.LLUVIA_CADA[1], Ambiente.LLUVIA_CADA[2])
local acumulado = 0

local function publicar()
	workspace:SetAttribute("Noche", noche)
	workspace:SetAttribute("Lluvia", lloviendo)
	for _, l in luciernagas do
		l.Enabled = noche and not lloviendo
	end
end

pintar(hora)
encender(noche, false)
publicar()

RunService.Heartbeat:Connect(function(dt)
	acumulado += dt
	if acumulado < 0.1 then
		return
	end
	local paso = acumulado
	acumulado = 0

	hora = Ambiente.avanzar(hora, paso)
	faltaClima -= paso
	if faltaClima <= 0 then
		lloviendo = not lloviendo
		local rango = if lloviendo then Ambiente.LLUVIA_DURA else Ambiente.LLUVIA_CADA
		faltaClima = azar:NextNumber(rango[1], rango[2])
		publicar()
	end
	lluvia = math.clamp(lluvia + (if lloviendo then paso else -paso) / 8, 0, 1)
	pintar(hora)

	if Ambiente.esNoche(hora) ~= noche then
		noche = not noche
		encender(noche, true)
		publicar()
	end
end)
