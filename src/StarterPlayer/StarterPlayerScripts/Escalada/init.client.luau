-- Trepar muros. Corriendo o saltando contra una pared: si es baja se sube solo; si es alta
-- te cuelgas y subes pulsando repetidamente la tecla elegida (Espacio de fábrica). C suelta.
-- Las piezas o modelos con el atributo "NoEscalar" no se pueden trepar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local Escalada = require(ReplicatedStorage:WaitForChild("Escalada"))
local Reglas = require(ReplicatedStorage:WaitForChild("Reglas"))
local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))
local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local azar = Random.new()
local remoto = ReplicatedStorage:WaitForChild("Trepar")

local jugador = Players.LocalPlayer

-- Qué se puede tocar ----------------------------------------------------------

local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
filtro.RespectCanCollide = true

local function prohibido(pieza: BasePart): boolean
	if pieza:IsA("Terrain") then
		return false
	end
	-- Paredes invisibles (límites del mapa), cosas sueltas y todo lo marcado.
	if pieza.Transparency >= 0.9 or not pieza.Anchored then
		return true
	end
	local interiores = workspace:FindFirstChild("Interiores")
	if interiores and pieza:IsDescendantOf(interiores) then
		return true -- dentro de los locales (celdas incluidas) no se trepa
	end
	local objeto: Instance? = pieza
	while objeto and objeto ~= workspace do
		if objeto:GetAttribute("NoEscalar") then
			return true
		end
		objeto = objeto.Parent
	end
	return false
end

local function rayo(desde, direccion)
	local golpe = workspace:Raycast(desde, direccion, filtro)
	if not golpe then
		return nil
	end
	return { Position = golpe.Position, Normal = golpe.Normal, prohibido = prohibido(golpe.Instance) }
end

local function excluirPersonajes()
	local lista = {}
	for _, otro in Players:GetPlayers() do
		if otro.Character then
			table.insert(lista, otro.Character)
		end
	end
	filtro.FilterDescendantsInstances = lista
end

-- Aviso -------------------------------------------------------------------------

local pantalla = Instance.new("ScreenGui")
pantalla.Name = "Trepar"
pantalla.ResetOnSpawn = false
pantalla.Enabled = false
pantalla.Parent = jugador:WaitForChild("PlayerGui")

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

local panel = crear("TextButton", {
	Text = "",
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -112),
	Size = UDim2.fromOffset(300, 66),
	BackgroundColor3 = Color3.fromRGB(10, 10, 11),
	BackgroundTransparency = 0.15,
}, pantalla)
crear("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)
local tecla = crear("TextLabel", {
	Position = UDim2.fromOffset(12, 10),
	Size = UDim2.fromOffset(100, 32),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Font = Enum.Font.GothamBlack,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(10, 10, 11),
}, panel)
crear("UICorner", { CornerRadius = UDim.new(0, 5) }, tecla)
crear("TextLabel", {
	Position = UDim2.fromOffset(124, 10),
	Size = UDim2.fromOffset(170, 32),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Pulsa para subir",
	TextSize = 17,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
local riel = crear("Frame", {
	Position = UDim2.fromOffset(12, 50),
	Size = UDim2.fromOffset(276, 7),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 0.85,
}, panel)
local lleno = crear("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(244, 178, 62) }, riel)

-- Sonidos y polvo -----------------------------------------------------------------

-- Se reutilizan los sonidos de pasos, salto y aterrizaje que ya están subidos.
local function sonar(nombre, volumen, tono, de)
	local id = Ambiente.PASOS[nombre]
	local personaje = de or jugador.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if not raiz or not id or id == 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.Volume = volumen * Ajustes.leer(jugador, "volPasos") / 10
	s.PlaybackSpeed = tono * azar:NextNumber(0.92, 1.08)
	s.RollOffMaxDistance = 60 -- los de otros jugadores se oyen solo de cerca
	s.Parent = raiz
	s:Play()
	task.delay(1.5, function()
		s:Destroy()
	end)
end

-- Los sonidos de los demás llegan por el servidor.
remoto.OnClientEvent:Connect(function(quien, evento)
	local personaje = quien.Character
	if not personaje then
		return
	end
	if evento == "agarrar" then
		sonar("salto", 0.4, 1, personaje)
		sonar("paso_concreto", 0.6, 0.75, personaje)
	elseif evento == "pulso" then
		sonar("salto", 0.35, 1.15, personaje)
		sonar("paso_concreto", 0.3, 0.9, personaje)
	elseif evento == "arriba" then
		sonar("aterrizaje", 0.45, 1.05, personaje)
	elseif evento == "soltar" then
		sonar("salto", 0.35, 0.8, personaje)
	end
end)

-- Polvillo donde apoyan las manos.
local function polvo(agarre, cantidad)
	local lado = Vector3.new(-agarre.normal.Z, 0, agarre.normal.X)
	for _, costado in { -0.7, 0.7 } do
		local punto = Instance.new("Attachment")
		punto.Parent = workspace.Terrain
		punto.WorldPosition = agarre.punto + lado * costado + agarre.normal * 0.15
		local nube = Instance.new("ParticleEmitter")
		nube.Texture = "rbxasset://textures/particles/smoke_main.dds"
		nube.Enabled = false
		nube.Lifetime = NumberRange.new(0.3, 0.6)
		nube.Speed = NumberRange.new(0.5, 2)
		nube.SpreadAngle = Vector2.new(70, 70)
		nube.Acceleration = Vector3.new(0, -5, 0)
		nube.Size = NumberSequence.new(0.25, 0.7)
		nube.Transparency = NumberSequence.new(0.5, 1)
		nube.Color = ColorSequence.new(Color3.fromRGB(190, 180, 165))
		nube.Parent = punto
		nube:Emit(cantidad)
		task.delay(1, function()
			punto:Destroy()
		end)
	end
end

-- Estado ------------------------------------------------------------------------

local sube = nil -- la escalada en curso
local espera = 0 -- tras soltarse no se vuelve a agarrar al instante

local function partes()
	local personaje = jugador.Character
	local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	return personaje, humanoid, raiz
end

local function terminar(soltado: boolean)
	local s = sube
	if not s then
		return
	end
	sube = nil
	espera = if soltado then 0.8 else 0.3
	pantalla.Enabled = false
	ContextActionService:UnbindAction("Trepar")
	ContextActionService:UnbindAction("Soltar")
	remoto:FireServer("soltar", soltado)
	s.personaje:SetAttribute("BordeLocal", nil)
	s.personaje:SetAttribute("Golpe", 0)
	if s.humanoid.Parent then
		s.humanoid.PlatformStand = false
		s.humanoid:ChangeState(if soltado then Enum.HumanoidStateType.Freefall else Enum.HumanoidStateType.Landed)
		local raiz = s.humanoid.RootPart
		if raiz and soltado then
			raiz.AssemblyLinearVelocity = s.agarre.normal * 7 -- se despega de la pared
		elseif raiz then
			-- Arriba sigue con impulso si se está empujando hacia delante.
			if s.humanoid.MoveDirection.Magnitude > 0.5 then
				raiz.AssemblyLinearVelocity = s.agarre.normal * (if s.corriendo then -20 else -8)
			end
		end
	end
	if soltado then
		sonar("salto", 0.35, 0.8)
	else
		sonar("aterrizaje", 0.45, 1.05)
	end
end

local function pulsar()
	local s = sube
	if not s or s.fase ~= "pelea" or not Escalada.pulsar(s.pelea) then
		return
	end
	s.golpe = 0
	s.lado = -s.lado
	remoto:FireServer("pulso")
	sonar("salto", 0.35, 1.15) -- roce de ropa del tirón
	sonar("paso_concreto", 0.3, 0.9) -- la mano vuelve a agarrar
	polvo(s.agarre, 2)
end
panel.Activated:Connect(pulsar)
-- El botón de salto del móvil también vale.
UserInputService.JumpRequest:Connect(function()
	if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		pulsar()
	end
end)

local function prepararPelea()
	-- Hacia un saliente sin sitio arriba hay menos que subir.
	sube.pelea = Escalada.nuevaPelea(if sube.agarre.cabe then Escalada.PASO_PARED else Escalada.PASO_SALIENTE)
	sube.siguiente = if sube.agarre.cabe then nil else Escalada.siguiente(rayo, sube.agarre)
end

local function ir(fase)
	local _, _, raiz = partes()
	sube.fase, sube.t, sube.desde = fase, 0, raiz.Position
	sube.giro = raiz.CFrame.Rotation
	-- Cuanto más lejos está el borde, más tarda en llegar: así no parece que se teletransporta.
	local lejos = (Escalada.colgado(sube.agarre, 0) - raiz.Position).Magnitude
	sube.duracion = if sube.corriendo
		then math.clamp(lejos / 34, 0.08, 0.2)
		else math.clamp(lejos / 16, 0.18, 0.4)
end

local function empezar(agarre, tipo)
	local personaje, humanoid, raiz = partes()
	local elegida = Ajustes.leer(jugador, "teclaEscalar")
	sube = {
		personaje = personaje,
		humanoid = humanoid,
		agarre = agarre,
		auto = tipo == "auto",
		-- Llegar corriendo hace la subida mucho más rápida y conserva el impulso.
		corriendo = humanoid.WalkSpeed >= 17,
		golpe = 9,
		lado = 1,
		-- Distancia de la raíz a los pies.
		pies = humanoid.HipHeight + raiz.Size.Y / 2,
		edad = 0,
		visto = 0, -- avance que se dibuja, con un poco de inercia
		velocidad = 0,
	}
	ir("agarrar")
	sonar("salto", 0.4, 1)
	humanoid.PlatformStand = true
	personaje:SetAttribute("BordeLocal", agarre.alto)
	remoto:FireServer("agarrar", agarre.alto, sube.auto)
	if not sube.auto then
		prepararPelea()
		if sube.corriendo then
			sube.pelea.avance = 0.25 -- el impulso ya te sube un poco
		end
		tecla.Text = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			then "TOCA"
			elseif elegida == "Space" then "ESPACIO"
			else elegida
	end
	-- Mientras trepas, la tecla y el salto del mando empujan hacia arriba en vez de saltar.
	ContextActionService:BindActionAtPriority("Trepar", function(_, estado)
		if estado == Enum.UserInputState.Begin then
			pulsar()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, (Enum.KeyCode :: any)[elegida], Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	ContextActionService:BindActionAtPriority("Soltar", function(_, estado)
		if estado == Enum.UserInputState.Begin then
			terminar(true)
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
end

local function buscar()
	local personaje, humanoid, raiz = partes()
	if not raiz or humanoid.Health <= 0 or humanoid.Sit or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	if jugador:GetAttribute("EnMenu") or jugador:GetAttribute("MenuAbierto") or jugador:GetAttribute("Cansado") then
		return
	end
	local direccion = humanoid.MoveDirection
	local plano = Vector3.new(direccion.X, 0, direccion.Z)
	if plano.Magnitude < 0.5 or personaje:GetAttribute("Agachado") then
		return
	end
	local estado = humanoid:GetState()
	local enAire = estado == Enum.HumanoidStateType.Jumping or estado == Enum.HumanoidStateType.Freefall
	-- Andando no se trepa: solo corriendo o saltando.
	if not enAire and humanoid.WalkSpeed < 14 then
		return
	end
	if raiz.AssemblyLinearVelocity.Y < -60 then
		return -- cayendo demasiado rápido para agarrarse
	end
	excluirPersonajes()
	local frente = plano.Unit
	local pies = raiz.Position.Y - humanoid.HipHeight - raiz.Size.Y / 2
	local cerca = rayo(raiz.Position, frente * 2.4) or rayo(raiz.Position + Vector3.new(0, 2, 0), frente * 2.4)
	if not cerca or cerca.prohibido or math.abs(cerca.Normal.Y) > 0.2 or frente:Dot(cerca.Normal) > -0.6 then
		return
	end
	-- Las alturas cuentan desde el suelo, para que saltar no alargue el alcance.
	local suelo = rayo(raiz.Position, Vector3.new(0, -12, 0))
	local base = if suelo then math.max(suelo.Position.Y, pies - 8) else pies
	-- Se busca de frente al muro, aunque se llegue en diagonal.
	local normal = Vector3.new(cerca.Normal.X, 0, cerca.Normal.Z).Unit
	local origen = Vector3.new(cerca.Position.X, raiz.Position.Y, cerca.Position.Z) + normal * 1.5
	frente = -normal
	local desde = math.max(Escalada.MINIMO, pies - base + 1.5)
	local agarre = Escalada.buscar(rayo, origen, frente, base, desde, Escalada.PELEA)
	if not agarre then
		return
	end
	local tipo = Escalada.tipo(rayo, agarre, base)
	local coste = if tipo == "auto" then Reglas.ESCALAR_AUTO else Reglas.ESCALAR_AGARRE
	if tipo and (jugador:GetAttribute("Estamina") or 100) >= coste then
		empezar(agarre, tipo)
	end
end

local function mover(s, raiz, posicion)
	local mira = CFrame.lookAt(posicion, posicion - s.agarre.normal)
	raiz.CFrame = sube.giro:Lerp(mira.Rotation, math.min(1, sube.t / 0.15)) + posicion
	raiz.AssemblyLinearVelocity = Vector3.zero
	raiz.AssemblyAngularVelocity = Vector3.zero
end

local function avanzar(dt)
	local s = sube
	local personaje, humanoid, raiz = partes()
	if personaje ~= s.personaje or not raiz or humanoid.Health <= 0 then
		terminar(true)
		return
	end
	s.t += dt
	s.edad += dt
	s.golpe += dt
	-- Sin estamina (o pasado el tiempo máximo) te caes.
	if not s.auto and s.fase ~= "subir" and ((jugador:GetAttribute("Estamina") or 100) <= 0 or s.edad > 19) then
		terminar(true)
		return
	end
	local golpe = if s.golpe < 0.2 then math.sin(s.golpe / 0.2 * math.pi) else 0
	personaje:SetAttribute("Golpe", golpe)
	personaje:SetAttribute("Lado", s.lado)

	if s.fase == "agarrar" or s.fase == "saltar" then
		-- Salto hasta quedar colgado del borde.
		local a = math.min(1, s.t / s.duracion)
		local meta = Escalada.colgado(s.agarre, 0)
		mover(s, raiz, s.desde:Lerp(meta, a * a * (3 - 2 * a)) + Vector3.new(0, math.sin(a * math.pi) * 0.7, 0))
		if a == 1 then
			-- Golpe de las manos contra el borde.
			sonar("paso_concreto", 0.6, 0.75)
			polvo(s.agarre, 6)
			s.visto, s.velocidad = 0, -1.2 -- el peso hace que se hunda un poco
			ir(if s.auto then "auto" else "pelea")
		end
	elseif s.fase == "auto" then
		local a = math.min(1, s.t / (if s.corriendo then 0.08 else 0.25))
		mover(s, raiz, Escalada.colgado(s.agarre, a))
		if a == 1 then
			ir("subir")
		end
	elseif s.fase == "pelea" then
		Escalada.pasar(s.pelea, dt)
		pantalla.Enabled = true
		lleno.Size = UDim2.fromScale(s.pelea.avance, 1)
		tecla.BackgroundColor3 = if s.golpe < 0.1 then Color3.fromRGB(244, 178, 62) else Color3.new(1, 1, 1)
		-- Muelle: cada tirón se pasa un poco y vuelve, en vez de deslizarse.
		local paso = math.min(dt, 1 / 30)
		s.velocidad += ((s.pelea.avance - s.visto) * 220 - s.velocidad * 18) * paso
		s.visto += s.velocidad * paso
		local avance = math.clamp(s.visto, -0.15, 1.05)
		-- Con poca estamina los brazos tiemblan.
		local poca = math.clamp(1 - (jugador:GetAttribute("Estamina") or 100) / 30, 0, 1)
		local temblor = math.sin(s.edad * 38) * 0.04 * poca
		mover(s, raiz, Escalada.colgado(s.agarre, avance) + Vector3.new(0, golpe * 0.15 + temblor, 0))
		if s.pelea.avance >= 1 and s.golpe > 0.2 then
			pantalla.Enabled = false
			if s.siguiente then
				s.agarre = s.siguiente
				personaje:SetAttribute("BordeLocal", s.agarre.alto)
				remoto:FireServer("borde", s.agarre.alto)
				prepararPelea()
				ir("saltar")
			elseif s.agarre.cabe then
				ir("subir")
			else
				terminar(true) -- el saliente no lleva a ningún sitio
			end
		end
	elseif s.fase == "subir" then
		local duracion = if s.auto then 0.45 else 0.6
		if s.corriendo then
			duracion = if s.auto then 0.24 else 0.38
		end
		local a = math.min(1, s.t / duracion)
		mover(s, raiz, Escalada.encima(s.agarre, a, s.pies))
		if a == 1 then
			terminar(false)
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	espera = math.max(0, espera - dt)
	if sube then
		avanzar(dt)
	elseif espera == 0 then
		buscar()
	end
end)

jugador.CharacterAdded:Connect(function()
	terminar(true)
end)
