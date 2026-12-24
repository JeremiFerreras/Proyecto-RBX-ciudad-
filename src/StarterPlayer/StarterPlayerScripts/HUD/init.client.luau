-- HUD: personaje, estamina, vida y dinero abajo a la izquierda, y barra de estamina al centro.
-- Todo se dibuja con instancias, sin imágenes subidas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Reglas = require(ReplicatedStorage:WaitForChild("Reglas"))

local jugador = Players.LocalPlayer

local BLANCO = Color3.new(1, 1, 1)
local AZUL = Color3.fromRGB(45, 165, 255)
local GRIS = Color3.fromRGB(60, 66, 82)
local OSCURO = Color3.fromRGB(10, 11, 16)

local function crear(clase, propiedades, padre)
	local objeto = Instance.new(clase)
	if objeto:IsA("GuiObject") then
		objeto.BorderSizePixel = 0
	end
	for nombre, valor in propiedades do
		objeto[nombre] = valor
	end
	objeto.Parent = padre
	return objeto
end

local function redondear(objeto, radio)
	crear("UICorner", { CornerRadius = radio or UDim.new(1, 0) }, objeto)
	return objeto
end

local function caja(padre, x, y, ancho, alto, color, propiedades)
	local f = crear("Frame", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(ancho, alto),
		BackgroundColor3 = color or BLANCO,
	}, padre)
	for nombre, valor in propiedades or {} do
		f[nombre] = valor
	end
	return f
end

local function texto(padre, x, y, ancho, alto, contenido, tamano, color, alineado)
	return crear("TextLabel", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(ancho, alto),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = contenido,
		TextSize = tamano,
		TextColor3 = color or BLANCO,
		TextXAlignment = alineado or Enum.TextXAlignment.Left,
	}, padre)
end

-- Rayo dibujado línea a línea.
local RAYO = { { 3, -16 }, { -10, 3 }, { -1, 3 }, { -4, 16 }, { 10, -4 }, { 1, -4 } }
local function rayo(padre, cx, cy, escala)
	local piezas = {}
	for y = -16, 15 do
		local medio, cruces = y + 0.5, {}
		for i, a in RAYO do
			local b = RAYO[i % #RAYO + 1]
			if (a[2] <= medio) ~= (b[2] <= medio) then
				table.insert(cruces, a[1] + (medio - a[2]) / (b[2] - a[2]) * (b[1] - a[1]))
			end
		end
		table.sort(cruces)
		for i = 1, #cruces - 1, 2 do
			table.insert(piezas, crear("Frame", {
				Position = UDim2.fromOffset(cx + cruces[i] * escala, cy + y * escala),
				Size = UDim2.fromOffset((cruces[i + 1] - cruces[i]) * escala, math.ceil(escala)),
				BackgroundColor3 = BLANCO,
			}, padre))
		end
	end
	return piezas
end

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)

local pantalla = crear("ScreenGui", { Name = "HUD", ResetOnSpawn = false }, jugador:WaitForChild("PlayerGui"))

-- Panel. En móvil va arriba para no tapar el joystick.
local tactil = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local panel = crear("Frame", {
	Name = "Panel",
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(400, 130),
	AnchorPoint = Vector2.new(0, if tactil then 0 else 1),
	Position = if tactil then UDim2.fromOffset(12, 56) else UDim2.new(0, 18, 1, -14),
}, pantalla)
-- El panel se dibuja grande y se reduce entero.
crear("UIScale", { Scale = if tactil then 0.5 else 0.62 }, panel)

local fondo = redondear(caja(panel, 56, 24, 340, 98, BLANCO), UDim.new(0, 36))
crear("UIGradient", {
	Color = ColorSequence.new(OSCURO),
	Transparency = NumberSequence.new(0.08, 0.7),
}, fondo)

local retrato = redondear(caja(panel, 0, 6, 122, 122, Color3.fromRGB(24, 29, 44)))
crear("UIStroke", { Thickness = 3, Color = BLANCO, Transparency = 0.65 }, retrato)
local foto = redondear(crear("ImageLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
}, retrato))
task.spawn(function()
	local ok, imagen = pcall(function()
		return Players:GetUserThumbnailAsync(
			jugador.UserId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
	end)
	if ok then
		foto.Image = imagen
	end
end)

-- Aro de estamina: cada mitad es un círculo recortado cuyo borde se descubre girando un degradado.
local aro = redondear(caja(panel, 93, 90, 38, 38, OSCURO))
crear("UIStroke", { Thickness = 4, Color = GRIS }, aro)
local function mitad(x)
	local recorte = caja(aro, x, -6, 25, 50, BLANCO, { BackgroundTransparency = 1, ClipsDescendants = true })
	local circulo = redondear(caja(recorte, -x, 6, 38, 38, BLANCO, { BackgroundTransparency = 1 }))
	local borde = crear("UIStroke", { Thickness = 4, Color = AZUL }, circulo)
	return crear("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.501, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, borde)
end
local derecha, izquierda = mitad(19), mitad(-6)
local iconoAro = rayo(aro, 19, 19, 0.7)

-- Vida
local numeroVida = texto(panel, 144, 36, 70, 28, "150", 28)
local maximoVida = texto(panel, 204, 42, 80, 20, "/ 150", 13, Color3.fromRGB(150, 158, 178))
local rielVida = redondear(caja(panel, 144, 70, 232, 14, Color3.fromRGB(55, 30, 38)))
local barraVida = redondear(caja(rielVida, 0, 0, 0, 0, BLANCO, { Size = UDim2.fromScale(1, 1) }))
crear("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(255, 100, 110), Color3.fromRGB(205, 35, 60)),
}, barraVida)

-- Dinero
local placa = redondear(caja(panel, 262, 92, 114, 24, Color3.fromRGB(70, 215, 125), { BackgroundTransparency = 0.82 }))
local dinero = texto(placa, 0, 0, 114, 24, "$ 0", 18, Color3.fromRGB(125, 240, 160), Enum.TextXAlignment.Center)

-- Barra central
local ANCHO = 200
local central = crear("CanvasGroup", {
	Name = "Estamina",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -72),
	Size = UDim2.fromOffset(ANCHO + 20, 30),
	GroupTransparency = 1,
}, pantalla)

local function puntas(objeto, transparencia)
	crear("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.09, transparencia),
			NumberSequenceKeypoint.new(0.91, transparencia),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, objeto)
end

local function aguja(alto, color, transparencia)
	local f = redondear(crear("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 22),
		Size = UDim2.fromOffset(ANCHO, alto),
		BackgroundColor3 = color,
	}, central))
	puntas(f, transparencia)
	return f
end

aguja(8, Color3.new(0, 0, 0), 0.45)
local brillo = aguja(11, BLANCO, 0.82)
local blanca = aguja(5, BLANCO, 0)
rayo(central, (ANCHO + 20) / 2, 9, 0.45)

local function animar(objeto, segundos, meta)
	TweenService:Create(objeto, TweenInfo.new(segundos, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), meta):Play()
end

-- El porcentaje se suaviza cuadro a cuadro para que aro y barra se muevan juntos.
local nivel, meta = 1, 1

local function dibujar()
	local p = math.clamp(nivel, 0, 1)
	derecha.Rotation = math.clamp(p * 360, 0, 180)
	izquierda.Rotation = math.clamp(p * 360, 180, 360)
	blanca.Size = UDim2.fromOffset(ANCHO * p, 5)
	brillo.Size = UDim2.fromOffset(ANCHO * p, 11)
	blanca.Visible, brillo.Visible = p > 0.01, p > 0.01
	for _, pieza in iconoAro do
		pieza.BackgroundColor3 = if p > 0.01 then BLANCO else Color3.fromRGB(110, 115, 130)
	end
end
dibujar()
RunService.RenderStepped:Connect(function(dt)
	if nivel ~= meta then
		nivel += (meta - nivel) * math.min(1, dt * 14)
		if math.abs(meta - nivel) < 0.001 then
			nivel = meta
		end
		dibujar()
	end
end)

local function alCambiarEstamina()
	local p = (jugador:GetAttribute("Estamina") or 100) / 100
	meta = p
	-- Se ve mientras no esté llena.
	animar(central, if p < 1 then 0.15 else 0.6, { GroupTransparency = if p < 1 then 0 else 1 })
end
jugador:GetAttributeChangedSignal("Estamina"):Connect(alCambiarEstamina)
alCambiarEstamina()

local function alCambiarDinero()
	dinero.Text = `$ {jugador:GetAttribute("Dinero") or 0}`
end
jugador:GetAttributeChangedSignal("Dinero"):Connect(alCambiarDinero)
alCambiarDinero()

-- Respuesta al daño: destello, sacudida y pantalla roja con poca vida --------

local ROJO = Color3.fromRGB(165, 0, 12)

local capa = crear("ScreenGui", {
	Name = "Dano",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = -1, -- por debajo del HUD, para que la vida se siga leyendo
}, jugador:WaitForChild("PlayerGui"))

local velo = caja(capa, 0, 0, 0, 0, ROJO, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })

-- Cuatro bordes que se apagan hacia el centro.
local bordes = {}
for _, b in {
	{ ancla = Vector2.new(0, 0), x = 0, y = 0, ancho = 1, alto = 0.3, giro = 90 },
	{ ancla = Vector2.new(0, 1), x = 0, y = 1, ancho = 1, alto = 0.3, giro = -90 },
	{ ancla = Vector2.new(0, 0), x = 0, y = 0, ancho = 0.22, alto = 1, giro = 0 },
	{ ancla = Vector2.new(1, 0), x = 1, y = 0, ancho = 0.22, alto = 1, giro = 180 },
} do
	local f = caja(capa, 0, 0, 0, 0, ROJO, {
		AnchorPoint = b.ancla,
		Position = UDim2.fromScale(b.x, b.y),
		Size = UDim2.fromScale(b.ancho, b.alto),
		BackgroundTransparency = 1,
	})
	crear("UIGradient", { Rotation = b.giro, Transparency = NumberSequence.new(0, 1) }, f)
	table.insert(bordes, f)
end

local destello, sacudida = 0, 0
local vidaRoja = 0 -- 0 limpio, 1 casi todo rojo
local azar = Random.new()

local function recibirDano(cantidad, maxima)
	local fuerza = math.clamp(cantidad / maxima * 3, 0.25, 1)
	destello = math.max(destello, fuerza)
	sacudida = math.max(sacudida, fuerza)
end

RunService.RenderStepped:Connect(function(dt)
	destello = math.max(0, destello - dt * 2.2)
	local humanoid = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
	local meta = if humanoid then Reglas.rojo(humanoid.Health, humanoid.MaxHealth) else 0
	vidaRoja += (meta - vidaRoja) * math.min(1, dt * 4)

	-- Con poca vida late como un corazón.
	local latido = math.max(0, math.sin(os.clock() * 6)) ^ 3 * vidaRoja * 0.1
	local tinte = math.clamp(vidaRoja * 0.55 + latido + destello * 0.3, 0, 0.7)
	velo.BackgroundTransparency = 1 - tinte
	local orilla = math.clamp(math.max(vidaRoja, destello), 0, 1)
	for _, f in bordes do
		f.BackgroundTransparency = 1 - orilla
	end
end)

-- La sacudida va después de la cámara de Roblox.
RunService:BindToRenderStep("SacudidaDano", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if sacudida <= 0 then
		return
	end
	sacudida = math.max(0, sacudida - dt * 3.5)
	local camara = workspace.CurrentCamera
	if camara then
		local fuerza = math.rad(2.2) * sacudida * sacudida
		camara.CFrame *= CFrame.Angles(
			azar:NextNumber(-fuerza, fuerza),
			azar:NextNumber(-fuerza, fuerza),
			azar:NextNumber(-fuerza, fuerza)
		)
	end
end)

local function seguirVida(personaje)
	local humanoid = personaje:WaitForChild("Humanoid")
	local anterior = humanoid.Health
	local function actualizar()
		if humanoid.Health < anterior - 0.5 then
			recibirDano(anterior - humanoid.Health, humanoid.MaxHealth)
		end
		anterior = humanoid.Health
		numeroVida.Text = tostring(math.ceil(humanoid.Health))
		maximoVida.Text = `/ {math.ceil(humanoid.MaxHealth)}`
		animar(barraVida, 0.25, { Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1) })
	end
	humanoid.HealthChanged:Connect(actualizar)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(actualizar)
	actualizar()
end
jugador.CharacterAdded:Connect(seguirVida)
if jugador.Character then
	task.spawn(seguirVida, jugador.Character)
end
