-- Menú de Configuración. En PC es una barra con icono y texto; en móvil, un botón redondo.
-- Cada opción queda como atributo "Aj_..." del jugador y los demás scripts la leen de ahí.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))

local jugador = Players.LocalPlayer
local BLANCO = Color3.new(1, 1, 1)
local NEGRO = Color3.new(0, 0, 0)
local PANEL = Color3.fromRGB(22, 23, 25)
local VERDE = Color3.fromRGB(38, 160, 62)
local VERDE_CLARO = Color3.fromRGB(110, 220, 130)
local GRIS = Color3.fromRGB(70, 72, 78)
local ROJO = Color3.fromRGB(205, 50, 45)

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

local function caja(padre, x, y, ancho, alto, color, transparencia)
	return crear("Frame", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(ancho, alto),
		BackgroundColor3 = color,
		BackgroundTransparency = transparencia or 0,
	}, padre)
end

-- Letra blanca con contorno negro.
local function contorno(objeto)
	crear("UIStroke", { Color = NEGRO, Thickness = 1.5 }, objeto)
end

local function texto(padre, x, y, ancho, alto, contenido, tamano, alineado)
	local t = crear("TextLabel", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(ancho, alto),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		Text = contenido,
		TextSize = tamano,
		TextColor3 = BLANCO,
		TextXAlignment = alineado or Enum.TextXAlignment.Left,
	}, padre)
	contorno(t)
	return t
end

-- Marco doble: borde oscuro por fuera y una línea clara por dentro.
local function marco(f)
	crear("UIStroke", { Color = NEGRO, Thickness = 3, Transparency = 0.25 }, f)
	local dentro = crear("Frame", {
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
	}, f)
	crear("UIStroke", { Color = BLANCO, Thickness = 1, Transparency = 0.82 }, dentro)
end

local function boton(padre, x, y, ancho, alto, color, contenido, tamano)
	local b = crear("TextButton", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(ancho, alto),
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = Enum.Font.GothamBlack,
		Text = "",
		TextColor3 = BLANCO,
		TextSize = tamano or 16,
	}, padre)
	-- El texto va en una etiqueta aparte para que el contorno rodee las letras y no el botón.
	local etiqueta = texto(b, 0, 0, ancho, alto, contenido or "", tamano or 16, Enum.TextXAlignment.Center)
	return b, etiqueta
end

-- Engranaje dibujado con cuadros, sin imágenes subidas.
local function engranaje(padre, cx, cy)
	local function pieza(ancho, alto, giro, color, radio)
		local f = crear("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(ancho, alto),
			Rotation = giro,
			BackgroundColor3 = color,
		}, padre)
		crear("UICorner", { CornerRadius = radio }, f)
	end
	for giro = 0, 135, 45 do
		pieza(4, 20, giro, BLANCO, UDim.new(0, 1))
	end
	pieza(14, 14, 0, BLANCO, UDim.new(1, 0))
	pieza(6, 6, 0, PANEL, UDim.new(1, 0))
end

local tactil = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local pantalla = crear("ScreenGui", { Name = "Configuracion", ResetOnSpawn = false, DisplayOrder = 5 }, jugador:WaitForChild("PlayerGui"))

-- Botón para abrir
local abrir
if tactil then
	abrir = crear("TextButton", {
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
	}, pantalla)
	crear("UICorner", { CornerRadius = UDim.new(1, 0) }, abrir)
	engranaje(abrir, 22, 22)
else
	abrir = crear("TextButton", {
		Text = "",
		Position = UDim2.fromOffset(16, 10),
		Size = UDim2.fromOffset(196, 36),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.2,
	}, pantalla)
	marco(abrir)
	engranaje(abrir, 21, 18)
	texto(abrir, 40, 0, 130, 36, "Configuración", 16)
	texto(abrir, 164, 0, 24, 36, "P", 13, Enum.TextXAlignment.Center).TextTransparency = 0.45
end

-- Ventana
local ventana = crear("Frame", {
	Name = "Ventana",
	Active = true,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(440, 372),
	BackgroundColor3 = PANEL,
	BackgroundTransparency = 0.12,
	Visible = false,
}, pantalla)
marco(ventana)
local escala = crear("UIScale", {}, ventana)
-- Con la ventana abierta el ratón queda libre aunque la cámara estuviera fija.
crear("TextButton", { Text = "", Modal = true, BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 0) }, ventana)

texto(ventana, 16, 8, 300, 36, "CONFIGURACIÓN", 22)
local cerrar = boton(ventana, 398, 10, 32, 32, ROJO, "X", 18)

local lista = caja(ventana, 10, 92, 420, 222, NEGRO, 1)
local pestanas = {}
local seccionActual = 1

local function valor(clave)
	return Ajustes.leer(jugador, clave)
end

local function poner(clave, nuevo)
	jugador:SetAttribute("Aj_" .. clave, Ajustes.corregir(clave, nuevo))
end

local function dibujar()
	for _, hijo in lista:GetChildren() do
		hijo:Destroy()
	end
	for i, p in pestanas do
		p.etiqueta.TextColor3 = if i == seccionActual then VERDE_CLARO else BLANCO
		p.raya.Visible = i == seccionActual
	end
	for i, clave in Ajustes.SECCIONES[seccionActual].claves do
		local opcion = Ajustes.OPCIONES[clave]
		local fila = caja(lista, 0, (i - 1) * 44, 420, 40, NEGRO, 0.55)
		texto(fila, 10, 0, 250, 40, opcion.texto, 14)
		local actual = valor(clave)
		if opcion.lista then
			-- Cada pulsación pasa a la siguiente tecla.
			local b = boton(fila, 290, 5, 122, 30, GRIS, if actual == "Space" then "ESPACIO" else actual, 15)
			b.Activated:Connect(function()
				local i = table.find(opcion.lista, valor(clave)) or 1
				poner(clave, opcion.lista[i % #opcion.lista + 1])
				dibujar()
			end)
		elseif opcion.textos then
			local esSiNo = opcion.textos[1] == "No"
			local color = if esSiNo and actual then VERDE else GRIS
			local b = boton(fila, 290, 5, 122, 30, color, opcion.textos[if actual then 2 else 1], 15)
			b.Activated:Connect(function()
				poner(clave, not valor(clave))
				dibujar()
			end)
		else
			local menos = boton(fila, 270, 5, 30, 30, GRIS, "<")
			local mas = boton(fila, 382, 5, 30, 30, GRIS, ">")
			texto(fila, 306, 2, 70, 22, tostring(actual), 16, Enum.TextXAlignment.Center)
			local riel = caja(fila, 308, 27, 66, 6, NEGRO, 0.2)
			caja(riel, 0, 0, 0, 0, BLANCO).Size = UDim2.fromScale((actual - opcion.minimo) / (opcion.maximo - opcion.minimo), 1)
			menos.Activated:Connect(function()
				poner(clave, valor(clave) - 1)
				dibujar()
			end)
			mas.Activated:Connect(function()
				poner(clave, valor(clave) + 1)
				dibujar()
			end)
		end
	end
end

for i, seccion in Ajustes.SECCIONES do
	local b, etiqueta = boton(ventana, 10 + (i - 1) * 106, 50, 102, 34, NEGRO, seccion.nombre, 15)
	b.BackgroundTransparency = 0.45
	local raya = caja(b, 0, 31, 102, 3, VERDE_CLARO)
	pestanas[i] = { etiqueta = etiqueta, raya = raya }
	b.Activated:Connect(function()
		seccionActual = i
		dibujar()
	end)
end

local restablecer = boton(ventana, 10, 326, 150, 34, GRIS, "Restablecer", 14)
restablecer.Activated:Connect(function()
	for clave, opcion in Ajustes.OPCIONES do
		poner(clave, opcion.defecto)
	end
	dibujar()
end)

local guardado = nil -- lo último que se mandó al servidor
local function empaquetar()
	local t = {}
	for clave in Ajustes.OPCIONES do
		t[clave] = valor(clave)
	end
	return t
end

local function abrirCerrar(abierta)
	if abierta and jugador:GetAttribute("EnMenu") then
		return
	end
	ventana.Visible = abierta
	jugador:SetAttribute("MenuAbierto", abierta)
	if abierta then
		local camara = workspace.CurrentCamera
		escala.Scale = if camara then math.min(1, (camara.ViewportSize.Y - 40) / 372) else 1
		dibujar()
		return
	end
	-- Se guarda al cerrar, no en cada clic.
	local remoto = ReplicatedStorage:FindFirstChild("GuardarAjustes")
	local ahora = empaquetar()
	local cambio = false
	for clave, v in ahora do
		if not guardado or guardado[clave] ~= v then
			cambio = true
		end
	end
	if remoto and cambio then
		guardado = ahora
		remoto:FireServer(ahora)
	end
end

abrir.Activated:Connect(function()
	abrirCerrar(not ventana.Visible)
end)
cerrar.Activated:Connect(function()
	abrirCerrar(false)
end)
ContextActionService:BindAction("Configuracion", function(_, estado)
	if estado == Enum.UserInputState.Begin then
		abrirCerrar(not ventana.Visible)
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.P, Enum.KeyCode.ButtonSelect)

local function mostrarBoton()
	abrir.Visible = not jugador:GetAttribute("EnMenu")
end
jugador:GetAttributeChangedSignal("EnMenu"):Connect(mostrarBoton)
mostrarBoton()

local function alCambiarSombras()
	Lighting.GlobalShadows = valor("sombras")
end
jugador:GetAttributeChangedSignal("Aj_sombras"):Connect(alCambiarSombras)

-- Lo guardado llega del servidor un momento después de entrar (ya como atributos).
local function cargar()
	if not jugador:GetAttribute("AjustesListos") or guardado then
		return
	end
	guardado = empaquetar()
	alCambiarSombras()
	if ventana.Visible then
		dibujar()
	end
end
jugador:GetAttributeChangedSignal("AjustesListos"):Connect(cargar)
cargar()
