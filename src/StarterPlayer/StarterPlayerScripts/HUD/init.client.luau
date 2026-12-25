-- HUD: retrato, vida, estamina y dinero abajo a la izquierda, y barra de estamina al centro.
-- Todo se dibuja con instancias, sin imágenes subidas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Reglas = require(ReplicatedStorage:WaitForChild("Reglas"))
local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))

local jugador = Players.LocalPlayer

local BLANCO = Color3.new(1, 1, 1)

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

-- Panel sin caja. En móvil va arriba para no tapar el joystick.
local tactil = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local panel = crear("Frame", {
	Name = "Panel",
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(470, 156),
	AnchorPoint = Vector2.new(0, if tactil then 0 else 1),
	Position = if tactil then UDim2.fromOffset(12, 56) else UDim2.new(0, 18, 1, -14),
}, pantalla)
-- El panel se dibuja grande y se reduce entero.
crear("UIScale", { Scale = if tactil then 0.5 else 0.62 }, panel)

local NEGRO = Color3.new(0, 0, 0)

-- Sombra suave detrás de todo, para que se lea sobre cualquier fondo.
for i = 0, 3 do
	local capaSombra = redondear(caja(panel, 24 + i * 6, 6 + i * 7, 446 - i * 12, 150 - i * 14, NEGRO))
	crear("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.84),
			NumberSequenceKeypoint.new(0.55, 0.88),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, capaSombra)
end

-- Texto con su sombra debajo. Devuelve una función para cambiarlo.
local function rotulo(x, y, ancho, alto, contenido, tamano, color)
	local sombra = texto(panel, x + 1, y + 3, ancho, alto, contenido, tamano, NEGRO)
	sombra.TextTransparency = 0.45
	local frente = texto(panel, x, y, ancho, alto, contenido, tamano, color)
	sombra.Font, frente.Font = Enum.Font.GothamBlack, Enum.Font.GothamBlack
	return function(nuevo)
		sombra.Text, frente.Text = nuevo, nuevo
	end, frente, sombra
end

-- Retrato circular
redondear(caja(panel, 0, 24, 116, 116, NEGRO, { BackgroundTransparency = 0.55 }))
local retrato = redondear(caja(panel, 0, 18, 116, 116, BLANCO))
retrato.BackgroundColor3 = Color3.fromRGB(28, 29, 32)
crear("UIStroke", { Thickness = 3, Color = BLANCO, Transparency = 0.4 }, retrato)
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

rotulo(132, 12, 300, 20, jugador.DisplayName, 16, BLANCO)

-- Vida
local ponerVida = rotulo(132, 34, 110, 42, "150", 40, BLANCO)
local ponerMaxima, etiquetaMaxima, sombraMaxima = rotulo(220, 48, 90, 22, "/ 150", 15, Color3.fromRGB(190, 190, 188))

local ANCHO_VIDA, ANCHO_AGUANTE = 312, 264
local function riel(y, ancho, alto)
	return redondear(caja(panel, 132, y, ancho, alto, NEGRO, { BackgroundTransparency = 0.45 }))
end
local function relleno(padre, color)
	return redondear(caja(padre, 0, 0, 0, 0, color, { Size = UDim2.fromScale(1, 1) }))
end

local rielVida = riel(84, ANCHO_VIDA, 15)
local barraVida = relleno(rielVida, Color3.fromRGB(204, 70, 60))

-- Estamina, pegada bajo la vida
local rielAguante = riel(105, ANCHO_AGUANTE, 10)
local barraAguante = relleno(rielAguante, Color3.fromRGB(136, 170, 198))

-- Dinero, con lo que se acaba de ganar
local ponerDinero = rotulo(132, 123, 220, 30, "$ 0", 24, BLANCO)
local ganancia = texto(panel, 232, 116, 120, 20, "", 17, Color3.fromRGB(143, 201, 154))
ganancia.Font = Enum.Font.GothamBlack
ganancia.TextStrokeTransparency = 0.5
ganancia.Visible = false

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

local carrilCentral = aguja(8, Color3.new(0, 0, 0), 0.45)
local brillo = aguja(11, BLANCO, 0.82)
local blanca = aguja(5, BLANCO, 0)
local iconoCentral = rayo(central, (ANCHO + 20) / 2, 9, 0.45)

local function animar(objeto, segundos, meta)
	TweenService:Create(objeto, TweenInfo.new(segundos, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), meta):Play()
end

-- El porcentaje se suaviza cuadro a cuadro para que las dos barras se muevan juntas.
local nivel, meta = 1, 1

local function dibujar()
	local p = math.clamp(nivel, 0, 1)
	barraAguante.Size = UDim2.fromScale(p, 1)
	barraAguante.Visible = p > 0.01
	blanca.Size = UDim2.fromOffset(ANCHO * p, 5)
	brillo.Size = UDim2.fromOffset(ANCHO * p, 11)
	blanca.Visible, brillo.Visible = p > 0.01, p > 0.01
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

-- Al quedarse sin estamina, las dos barras (ya vacías) se ponen rojas un instante.
local ROJO_CANSADO = Color3.fromRGB(235, 55, 65)
local DESTELLO_ROJO = 0.6
local turnoCansado = 0
jugador:GetAttributeChangedSignal("Cansado"):Connect(function()
	if not jugador:GetAttribute("Cansado") then
		return
	end
	turnoCansado += 1
	local mio = turnoCansado
	rielAguante.BackgroundColor3, rielAguante.BackgroundTransparency = ROJO_CANSADO, 0
	carrilCentral.BackgroundColor3 = ROJO_CANSADO
	for _, pieza in iconoCentral do
		pieza.BackgroundColor3 = ROJO_CANSADO
	end
	task.delay(DESTELLO_ROJO, function()
		if turnoCansado ~= mio then
			return
		end
		animar(rielAguante, 0.3, { BackgroundColor3 = NEGRO, BackgroundTransparency = 0.45 })
		animar(carrilCentral, 0.3, { BackgroundColor3 = NEGRO })
		for _, pieza in iconoCentral do
			animar(pieza, 0.3, { BackgroundColor3 = BLANCO })
		end
	end)
end)

local function conMiles(n)
	local cifras = tostring(math.floor(n))
	return (cifras:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local dineroAnterior = jugador:GetAttribute("Dinero") or 0
local ganado, aviso = 0, 0

local function alCambiarDinero()
	local total = jugador:GetAttribute("Dinero") or 0
	local cifra = `$ {conMiles(total)}`
	ponerDinero(cifra)
	if total > dineroAnterior then
		-- Las ganancias seguidas se suman en el mismo aviso.
		ganado += total - dineroAnterior
		aviso += 1
		local este = aviso
		-- Se coloca justo después de la cifra (unos 17 px por carácter).
		local x = 132 + #cifra * 17
		ganancia.Text = `+ ${conMiles(ganado)}`
		ganancia.Position = UDim2.fromOffset(x + 6, 129)
		ganancia.TextTransparency, ganancia.TextStrokeTransparency = 0, 0.5
		ganancia.Visible = true
		animar(ganancia, 0.3, { Position = UDim2.fromOffset(x + 6, 124) })
		task.delay(1.6, function()
			if este == aviso then
				animar(ganancia, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
				ganado = 0
			end
		end)
	end
	dineroAnterior = total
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
	if Ajustes.leer(jugador, "sacudida") then
		sacudida = math.max(sacudida, fuerza)
	end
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

-- Lo que se ve según la Configuración.
local function aplicarAjustes()
	pantalla.Enabled = not jugador:GetAttribute("EnMenu")
	panel.Visible = Ajustes.leer(jugador, "hud")
	central.Visible = Ajustes.leer(jugador, "barraCentral")
end
for _, nombre in { "EnMenu", "Aj_hud", "Aj_barraCentral" } do
	jugador:GetAttributeChangedSignal(nombre):Connect(aplicarAjustes)
end
aplicarAjustes()

local function seguirVida(personaje)
	local humanoid = personaje:WaitForChild("Humanoid")
	local anterior = humanoid.Health
	local function actualizar()
		if humanoid.Health < anterior - 0.5 then
			recibirDano(anterior - humanoid.Health, humanoid.MaxHealth)
		end
		anterior = humanoid.Health
		local cifra = tostring(math.ceil(humanoid.Health))
		ponerVida(cifra)
		ponerMaxima(`/ {math.ceil(humanoid.MaxHealth)}`)
		-- "/ 150" va justo después de la cifra (unos 28 px por dígito).
		local x = 132 + #cifra * 28 + 8
		etiquetaMaxima.Position = UDim2.fromOffset(x, 48)
		sombraMaxima.Position = UDim2.fromOffset(x + 1, 51)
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
