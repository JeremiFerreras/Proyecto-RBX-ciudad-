-- Puertas y letreros de los lugares de interés (workspace.Interiores, en el mapa).
--   Puerta: "Tirador" + hojas "HojaA*"/"HojaB*" que giran sobre su "Bisagra" (A hacia +, B hacia −).
--   Portón: "Tirador" + "Corre", que se desliza hacia la izquierda del tirador.
--   Letrero: cualquier pieza llamada "Letrero:TEXTO:r,g,b"; el texto va en su cara frontal.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ANGULO = math.rad(100)
local SEGUNDOS_ABRIR = 0.55
local SEGUNDOS_ABIERTA = 8
local RADIO_OCUPADA = 12

local interiores = workspace:FindFirstChild("Interiores")
if not interiores then
	return
end

local function ponerLetrero(pieza)
	local texto, r, g, b = string.match(pieza.Name, "^Letrero:(.-):(%d+),(%d+),(%d+)$")
	if not texto then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.5
	local etiqueta = Instance.new("TextLabel")
	etiqueta.BackgroundTransparency = 1
	etiqueta.Position = UDim2.fromScale(0.05, 0.1)
	etiqueta.Size = UDim2.fromScale(0.9, 0.8)
	etiqueta.Font = Enum.Font.GothamBlack
	etiqueta.TextScaled = true
	etiqueta.TextColor3 = Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b))
	etiqueta.Text = (string.gsub(texto, "\\n", "\n"))
	etiqueta.Parent = gui
	gui.Parent = pieza
end

-- Devuelve las piezas que se mueven, con la función que las coloca según lo abierta que esté (0 a 1).
local function piezasMoviles(puerta, tirador)
	local moviles = {}
	for _, hoja in puerta:GetChildren() do
		local signo = if string.find(hoja.Name, "^HojaA") then 1 elseif string.find(hoja.Name, "^HojaB") then -1 else nil
		local corre = hoja.Name == "Corre"
		if signo or corre then
			local bisagra = hoja:FindFirstChild("Bisagra")
			local desliz = (tirador.CFrame * CFrame.new(-tirador.Size.X, 0, 0)).Position - tirador.Position
			for _, pieza in hoja:GetDescendants() do
				if pieza:IsA("BasePart") then
					local inicial = pieza.CFrame
					local colocar
					if corre then
						function colocar(abierta)
							pieza.CFrame = inicial + desliz * abierta
						end
					elseif bisagra then
						local eje = bisagra.CFrame
						local relativa = eje:Inverse() * inicial
						function colocar(abierta)
							pieza.CFrame = eje * CFrame.Angles(0, signo * ANGULO * abierta, 0) * relativa
						end
					end
					if colocar then
						table.insert(moviles, { pieza = pieza, choca = pieza.CanCollide, colocar = colocar })
					end
				end
			end
		end
	end
	return moviles
end

local function hayAlguien(posicion)
	for _, jugador in Players:GetPlayers() do
		local personaje = jugador.Character
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if raiz and (raiz.Position - posicion).Magnitude < RADIO_OCUPADA then
			return true
		end
	end
	return false
end

local function prepararPuerta(puerta)
	local tirador = puerta:FindFirstChild("Tirador")
	if not tirador then
		return
	end
	local moviles = piezasMoviles(puerta, tirador)

	local aviso = Instance.new("ProximityPrompt")
	aviso.ActionText = "Abrir"
	aviso.MaxActivationDistance = 10
	aviso.RequiresLineOfSight = false
	aviso.Style = Enum.ProximityPromptStyle.Custom -- lo dibuja el cliente (Interaccion)
	aviso.Parent = tirador

	local abierta, objetivo, moviendo, turno = 0, 0, false, 0

	local function mover(nuevo)
		objetivo = nuevo
		aviso.ActionText = if nuevo == 1 then "Cerrar" else "Abrir"
		tirador:SetAttribute("Abierta", nuevo == 1) -- el cliente pone el sonido
		if moviendo then
			return -- el bucle en marcha ya sigue el objetivo nuevo
		end
		moviendo = true
		-- Sin choque mientras se mueve, para que no lance a quien esté al lado.
		for _, m in moviles do
			m.pieza.CanCollide = false
		end
		task.spawn(function()
			while abierta ~= objetivo do
				local paso = RunService.Heartbeat:Wait() / SEGUNDOS_ABRIR
				abierta = if objetivo > abierta then math.min(objetivo, abierta + paso) else math.max(objetivo, abierta - paso)
				local suave = abierta * abierta * (3 - 2 * abierta)
				for _, m in moviles do
					m.colocar(suave)
				end
			end
			for _, m in moviles do
				m.pieza.CanCollide = m.choca
			end
			moviendo = false
		end)
	end

	aviso.Triggered:Connect(function()
		turno += 1
		local mio = turno
		mover(if objetivo == 1 then 0 else 1)
		if objetivo == 1 then
			task.spawn(function()
				repeat
					task.wait(SEGUNDOS_ABIERTA)
				until turno ~= mio or not hayAlguien(tirador.Position)
				if turno == mio then
					mover(0)
				end
			end)
		end
	end)
end

for _, objeto in interiores:GetDescendants() do
	if objeto:IsA("BasePart") then
		ponerLetrero(objeto)
	elseif objeto:IsA("Model") and objeto:FindFirstChild("Tirador") then
		prepararPuerta(objeto)
	end
end
