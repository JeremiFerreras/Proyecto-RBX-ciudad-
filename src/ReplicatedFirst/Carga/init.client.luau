-- Pantalla de carga: título, progreso real y, detrás, tu propia ciudad.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local hayAcciones, ContextActionService = pcall(function()
	return game:GetService("ContextActionService")
end)
local TweenService = game:GetService("TweenService")

local NOMBRE = "PROYECTO CIUDAD" -- cambia aquí el nombre del juego
local ESPERA_MAXIMA = 25 -- segundos; después se puede entrar aunque falte algo

if not hayAcciones then -- el simulador de pruebas no tiene este servicio
	return
end

local jugador = Players.LocalPlayer
jugador:SetAttribute("EnMenu", true)

local BLANCO = Color3.fromRGB(240, 238, 232)
local NEGRO = Color3.fromRGB(9, 9, 10)
local LADRILLO = Color3.fromRGB(204, 70, 60)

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

local pantalla = crear("ScreenGui", {
	Name = "Carga",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 100,
}, jugador:WaitForChild("PlayerGui"))
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local fondo = crear("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = NEGRO }, pantalla)
-- Franja baja para que el texto se lea sobre la ciudad.
local franja = crear("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.fromScale(1, 0.45),
	BackgroundColor3 = NEGRO,
}, pantalla)
crear("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.1) }, franja)

local function texto(y, alto, contenido, fuente, tamano)
	return crear("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0.06, 0, 1, y),
		Size = UDim2.new(0.8, 0, 0, alto),
		BackgroundTransparency = 1,
		Font = fuente,
		Text = contenido,
		TextSize = tamano,
		TextColor3 = BLANCO,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, pantalla)
end

texto(-118, 56, NOMBRE, Enum.Font.Oswald, 52)
local estado = texto(-82, 20, "Conectando", Enum.Font.Gotham, 15)
estado.TextTransparency = 0.3

local riel = crear("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0.06, 0, 1, -68),
	Size = UDim2.new(0.34, 0, 0, 3),
	BackgroundColor3 = BLANCO,
	BackgroundTransparency = 0.85,
}, pantalla)
local avance = crear("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = LADRILLO }, riel)

local boton = crear("TextButton", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(0.94, 0, 1, -62),
	Size = UDim2.fromOffset(170, 48),
	BackgroundColor3 = BLANCO,
	AutoButtonColor = true,
	Font = Enum.Font.GothamBlack,
	Text = "ENTRAR",
	TextSize = 18,
	TextColor3 = NEGRO,
	Modal = true, -- suelta el ratón mientras está el menú
	Visible = false,
}, pantalla)
crear("UICorner", { CornerRadius = UDim.new(0, 3) }, boton)

-- Mientras tanto el personaje no se mueve a ciegas.
ContextActionService:BindActionAtPriority("MenuInicial", function()
	return Enum.ContextActionResult.Sink
end, false, 3000, unpack(Enum.PlayerActions:GetEnumItems()))

-- La cámara gira despacio por encima de donde vas a aparecer.
local angulo = 0
local conexion = RunService.RenderStepped:Connect(function(dt)
	local camara = workspace.CurrentCamera
	local raiz = jugador.Character and jugador.Character:FindFirstChild("HumanoidRootPart")
	if not camara or not raiz then
		return
	end
	angulo += dt * 0.04
	local centro = raiz.Position
	camara.CameraType = Enum.CameraType.Scriptable
	camara.CFrame = CFrame.lookAt(centro + Vector3.new(math.cos(angulo) * 70, 32, math.sin(angulo) * 70), centro)
end)

local entrando = false
local function entrar()
	if entrando or not boton.Visible then
		return
	end
	entrando = true
	ContextActionService:UnbindAction("MenuInicial")
	ContextActionService:UnbindAction("EntrarAlJuego")
	conexion:Disconnect()
	local camara = workspace.CurrentCamera
	if camara then
		camara.CameraType = Enum.CameraType.Custom
	end
	jugador:SetAttribute("EnMenu", false)
	pantalla:Destroy()
end
boton.Activated:Connect(entrar)

-- Progreso por pasos que de verdad ocurren.
local inicio = os.clock()
local function esperar(mensaje, parte, listo)
	estado.Text = mensaje
	while not listo() and os.clock() - inicio < ESPERA_MAXIMA do
		task.wait(0.1)
	end
	TweenService:Create(avance, TweenInfo.new(0.25), { Size = UDim2.fromScale(parte, 1) }):Play()
end

esperar("Cargando la ciudad", 0.5, function()
	return game:IsLoaded()
end)
esperar("Preparando tu personaje", 0.75, function()
	return jugador.Character ~= nil and jugador.Character:FindFirstChild("HumanoidRootPart") ~= nil
end)
TweenService:Create(fondo, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
esperar("Cargando texturas y sonidos", 1, function()
	return ContentProvider.RequestQueueSize == 0
end)

estado.Text = "Listo"
boton.Visible = true
ContextActionService:BindActionAtPriority("EntrarAlJuego", function(_, e)
	if e == Enum.UserInputState.Begin then
		entrar()
	end
	return Enum.ContextActionResult.Sink
end, false, 3001, Enum.KeyCode.Return, Enum.KeyCode.ButtonA)
