-- Barra flotante negra "E  Interactuar" sobre lo que se puede usar.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local jugador = Players.LocalPlayer
local BLANCO = Color3.new(1, 1, 1)
local NEGRO = Color3.fromRGB(10, 10, 11)

local function crear(clase, propiedades, padre)
	local objeto = Instance.new(clase)
	for nombre, valor in propiedades do
		objeto[nombre] = valor
	end
	objeto.Parent = padre
	return objeto
end

local function tecla(aviso, entrada)
	if entrada == Enum.ProximityPromptInputType.Gamepad then
		return "X"
	elseif entrada == Enum.ProximityPromptInputType.Touch then
		return "●"
	end
	return aviso.KeyboardKeyCode.Name
end

local function mostrar(aviso, entrada)
	local destino = aviso.Parent
	if aviso.Style ~= Enum.ProximityPromptStyle.Custom or not destino then
		return
	end
	local cartel = crear("BillboardGui", {
		Name = "Interactuar",
		Adornee = destino,
		AlwaysOnTop = true,
		Active = true,
		ResetOnSpawn = false,
		Size = UDim2.fromOffset(170, 40),
		StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0),
	}, jugador:WaitForChild("PlayerGui"))

	local barra = crear("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = NEGRO,
		BackgroundTransparency = 1,
	}, cartel)
	crear("UICorner", { CornerRadius = UDim.new(0, 6) }, barra)
	local orilla = crear("UIStroke", { Color = BLANCO, Transparency = 1, Thickness = 1 }, barra)
	local cuadro = crear("TextLabel", {
		Text = tecla(aviso, entrada),
		Font = Enum.Font.GothamBlack,
		TextSize = 18,
		TextColor3 = NEGRO,
		BackgroundColor3 = BLANCO,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(7, 7),
		Size = UDim2.fromOffset(26, 26),
	}, barra)
	crear("UICorner", { CornerRadius = UDim.new(0, 4) }, cuadro)
	local accion = crear("TextLabel", {
		Text = aviso.ActionText,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = BLANCO,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -48, 1, 0),
	}, barra)

	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(barra, info, { BackgroundTransparency = 0.15 }):Play()
	TweenService:Create(orilla, info, { Transparency = 0.75 }):Play()

	-- En móvil (o con el ratón) se puede tocar la barra.
	barra.InputBegan:Connect(function(e)
		if e.UserInputType == Enum.UserInputType.Touch or e.UserInputType == Enum.UserInputType.MouseButton1 then
			aviso:InputHoldBegin()
		end
	end)
	barra.InputEnded:Connect(function(e)
		if e.UserInputType == Enum.UserInputType.Touch or e.UserInputType == Enum.UserInputType.MouseButton1 then
			aviso:InputHoldEnd()
		end
	end)

	-- Las puertas cambian entre "Abrir" y "Cerrar" con la barra a la vista.
	local cambio = aviso:GetPropertyChangedSignal("ActionText"):Connect(function()
		accion.Text = aviso.ActionText
	end)

	aviso.PromptHidden:Once(function()
		cambio:Disconnect()
		cartel:Destroy()
	end)
end

ProximityPromptService.PromptShown:Connect(mostrar)
