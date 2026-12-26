-- Animaciones R15 por código: caminar, correr (Shift), saltar y agacharse (C).
-- Cada cliente anima a todos los jugadores, porque Transform no se replica.
-- Trepar, nadar y sentarse usan la animación normal de Roblox, con un fundido al entrar y salir.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local UserInputService = game:GetService("UserInputService")

local Poses = require(ReplicatedStorage:WaitForChild("Poses"))
local Marcha = require(ReplicatedStorage:WaitForChild("Marcha"))
local Reglas = require(ReplicatedStorage:WaitForChild("Reglas"))
local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))
local Escalada = require(ReplicatedStorage:WaitForChild("Escalada"))
local remoto = ReplicatedStorage:WaitForChild("EstadoMovimiento")
local remotoSalto = ReplicatedStorage:WaitForChild("Salto")

local local_ = Players.LocalPlayer
local estados = setmetatable({}, { __mode = "k" }) -- personaje -> { pose, joints, mezcla }
local quiereCorrer, quiereAgacharse = false, false
local fovActual = Poses.FOV.normal
local FUNDIDO = 0.25 -- segundos entre las animaciones por código y las de Roblox

local function enviar()
	remoto:FireServer(quiereCorrer, quiereAgacharse)
end

local function ajuste(clave)
	return Ajustes.leer(local_, clave)
end

ContextActionService:BindAction("Correr", function(_, estado)
	if ajuste("correrAlternar") then
		if estado ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		quiereCorrer = not quiereCorrer
	else
		quiereCorrer = estado == Enum.UserInputState.Begin
	end
	if quiereCorrer then
		quiereAgacharse = false
	end
	enviar()
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)

ContextActionService:BindAction("Agacharse", function(_, estado)
	if ajuste("agacharMantener") then
		quiereAgacharse = estado == Enum.UserInputState.Begin
		enviar()
	elseif estado == Enum.UserInputState.Begin then
		quiereAgacharse = not quiereAgacharse
		enviar()
	end
	return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)

ContextActionService:SetTitle("Correr", "Correr")
ContextActionService:SetTitle("Agacharse", "Agachar")

-- El servidor reinicia el estado en cada personaje nuevo.
local_.CharacterAdded:Connect(function()
	quiereCorrer, quiereAgacharse = false, false
end)

-- Sonidos de pasos, salto y aterrizaje -----------------------------------------

local SUELO = {
	[Enum.Material.Grass] = "pasto",
	[Enum.Material.LeafyGrass] = "pasto",
	[Enum.Material.Ground] = "pasto",
	[Enum.Material.Sand] = "pasto",
	[Enum.Material.Wood] = "madera",
	[Enum.Material.WoodPlanks] = "madera",
}
-- Mientras no haya un ID propio, se usan los sonidos que trae Roblox.
local RESPALDO = {
	paso = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", corte = 0.16 },
	salto = { id = "rbxasset://sounds/action_jump.mp3" },
	aterrizaje = { id = "rbxasset://sounds/action_jump_land.mp3" },
}
local TONO_SUELO = { concreto = 1, pasto = 0.75, madera = 0.88 }
local azar = Random.new()

-- Se cargan al entrar para que el primer paso no salga cortado o mudo.
task.spawn(function()
	local lista = {}
	for nombre, id in Ambiente.PASOS do
		local respaldo = RESPALDO[if string.sub(nombre, 1, 4) == "paso" then "paso" else nombre]
		local s = Instance.new("Sound")
		s.SoundId = if id ~= 0 then `rbxassetid://{id}` else respaldo.id
		table.insert(lista, s)
	end
	ContentProvider:PreloadAsync(lista)
end)

local function sonar(raiz, tipo, material, volumen)
	local suelo = SUELO[material] or "concreto"
	local nombre = if tipo == "paso" then "paso_" .. suelo else tipo
	local propio = Ambiente.PASOS[nombre]
	local respaldo = RESPALDO[tipo]
	local s = Instance.new("Sound")
	s.SoundId = if propio ~= 0 then `rbxassetid://{propio}` else respaldo.id
	s.Volume = volumen * ajuste("volPasos") / 10
	s.PlaybackSpeed = azar:NextNumber(0.92, 1.08) * (if propio == 0 then TONO_SUELO[suelo] else 1)
	s.RollOffMaxDistance = 60
	s.Parent = raiz or SoundService
	s:Play()
	task.delay(if propio == 0 and respaldo.corte then respaldo.corte else 1.5, function()
		s:Destroy()
	end)
end

-- Calla los pasos y saltos que Roblox pone por defecto para que no suenen doble.
local function callarRoblox(raiz)
	for _, nombre in { "Running", "Jumping", "Landing" } do
		local s = raiz:FindFirstChild(nombre)
		if s and s:IsA("Sound") and s.SoundId ~= "" then
			s.SoundId = ""
		end
	end
end

local function efectos(personaje, humanoid, raiz, estado, velocidad)
	local pose = estado.pose
	local material = humanoid.FloorMaterial
	local cerca = not workspace.CurrentCamera
		or (workspace.CurrentCamera.CFrame.Position - raiz.Position).Magnitude < 80
	-- El pie toca el suelo cuando la pierna llega al frente: cambia el signo del coseno.
	local lado = math.cos(pose.fase) >= 0
	if lado ~= estado.lado then
		estado.lado = lado
		if cerca and velocidad > 2 and not pose.enAire and personaje:GetAttribute("Agachado") ~= true then
			sonar(raiz, "paso", material, if velocidad > 14 then 0.55 else 0.3)
		end
	end
	if pose.enAire then
		-- Se guarda la caída más rápida para que el golpe suene según la altura.
		estado.caida = math.max(estado.caida or 0, -raiz.AssemblyLinearVelocity.Y)
	end
	if pose.enAire ~= (estado.enAire == true) then
		estado.enAire = pose.enAire
		if cerca then
			if pose.enAire then
				sonar(raiz, "salto", material, 0.4)
			else
				sonar(raiz, "aterrizaje", material, math.clamp((estado.caida or 0) / 100, 0.25, 0.9))
			end
		end
		if not pose.enAire then
			estado.caida = 0
		end
	end
end

local function buscarArticulaciones(personaje)
	local joints = {}
	for _, d in personaje:GetDescendants() do
		-- Los avatares pueden usar Motor6D o AnimationConstraint.
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			joints[d.Name] = d
		end
	end
	return joints
end

local function animar(personaje, dt)
	local humanoid = personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje:FindFirstChild("HumanoidRootPart")
	if not humanoid or not raiz or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end

	local estado = estados[personaje]
	if not estado then
		estado = { pose = Poses.nuevoEstado(), joints = {}, mezcla = 1 }
		estados[personaje] = estado
	end
	if not (estado.joints.LeftHip and estado.joints.LeftHip.Parent) then
		estado.joints = buscarArticulaciones(personaje)
	end

	-- Trepando manda la pose de escalada. El propio usa el dato local; los demás, el del servidor.
	local borde = personaje:GetAttribute(if personaje == local_.Character then "BordeLocal" else "Borde")
	if borde then
		estado.trepa = math.min(1, (estado.trepa or 0) + dt / 0.15)
		estado.borde = borde
	else
		estado.trepa = math.max(0, (estado.trepa or 0) - dt / 0.22)
	end
	if borde then
		local golpe = personaje:GetAttribute("Golpe") or 0
		local lado = personaje:GetAttribute("Lado") or 1
		estado.trepando = estado.trepando or {}
		for nombre, a in Escalada.pose(raiz.Position.Y - borde, golpe, lado, os.clock()) do
			local joint = estado.joints[nombre]
			if joint then
				local meta = CFrame.new(a.lado, a.subir, 0) * CFrame.Angles(math.rad(a.x), math.rad(a.y), math.rad(a.z))
				-- Desde la postura en la que venía hasta la de trepar.
				if estado.trepa < 1 then
					meta = joint.Transform:Lerp(meta, estado.trepa)
				end
				joint.Transform = meta
				estado.trepando[nombre] = meta
			end
		end
		callarRoblox(raiz)
		return
	end

	local s = humanoid:GetState()
	local deRoblox = s == Enum.HumanoidStateType.Climbing
		or s == Enum.HumanoidStateType.Swimming
		or s == Enum.HumanoidStateType.Seated
	estado.mezcla = math.clamp(estado.mezcla + (if deRoblox then -dt else dt) / FUNDIDO, 0, 1)
	if estado.mezcla == 0 then
		return
	end
	local mezcla = estado.mezcla * estado.mezcla * (3 - 2 * estado.mezcla)

	local v = raiz.AssemblyLinearVelocity
	local enAire = s == Enum.HumanoidStateType.Jumping or s == Enum.HumanoidStateType.Freefall
	local relativa = raiz.CFrame:VectorToObjectSpace(v)
	local pose = Poses.calcular(estado.pose, {
		direccion = math.deg(math.atan2(-relativa.X, -relativa.Z)),
		velocidad = Vector3.new(v.X, 0, v.Z).Magnitude,
		velocidadY = v.Y,
		enAire = enAire,
		agachado = personaje:GetAttribute("Agachado") == true,
		tiempo = os.clock(),
	}, dt)

	callarRoblox(raiz)
	efectos(personaje, humanoid, raiz, estado, Vector3.new(v.X, 0, v.Z).Magnitude)

	for nombre, a in pose do
		local joint = estado.joints[nombre]
		if joint then
			local meta = CFrame.new(a.lado, a.subir, 0) * CFrame.Angles(math.rad(a.x), math.rad(a.y), math.rad(a.z))
			joint.Transform = if mezcla < 1 then joint.Transform:Lerp(meta, mezcla) else meta
			-- Al terminar de trepar se pasa poco a poco a la postura normal.
			local antes = estado.trepa > 0 and estado.trepando and estado.trepando[nombre]
			if antes then
				joint.Transform = joint.Transform:Lerp(antes, estado.trepa)
			end
		end
	end
end

-- Aceleración: solo del personaje propio, que es el que este cliente simula.
RunService.PreSimulation:Connect(function(dt)
	local personaje = local_.Character
	local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
	local objetivo = personaje and personaje:GetAttribute("Velocidad")
	if humanoid and objetivo then
		local moviendose = humanoid.MoveDirection.Magnitude > 0.1
		humanoid.WalkSpeed = Marcha.paso(humanoid.WalkSpeed, objetivo, moviendose, dt)
	end
end)

-- PreSimulation va después del Animator, así estos valores mandan sobre la animación normal.
RunService.PreSimulation:Connect(function(dt)
	for _, jugador in Players:GetPlayers() do
		if jugador.Character then
			animar(jugador.Character, dt)
		end
	end
end)

-- Saltar estando agachado solo te pone de pie.
UserInputService.JumpRequest:Connect(function()
	if quiereAgacharse then
		quiereAgacharse = false
		enviar()
	end
end)

-- Salto: cuesta estamina y sin suficiente no se puede saltar.
local function prepararSalto(personaje)
	local humanoid = personaje:WaitForChild("Humanoid")
	humanoid.Seated:Connect(function(sentado)
		if sentado then
			quiereCorrer, quiereAgacharse = false, false
			enviar()
		end
	end)
	humanoid.StateChanged:Connect(function(anterior, nuevo)
		-- Levantarse de un asiento no cuesta estamina.
		if nuevo == Enum.HumanoidStateType.Jumping and anterior ~= Enum.HumanoidStateType.Seated then
			remotoSalto:FireServer()
		end
	end)
end
local_.CharacterAdded:Connect(prepararSalto)
if local_.Character then
	task.spawn(prepararSalto, local_.Character)
end

-- Cámara al hombro (tipo tercera persona de acción) -----------------------------
-- Q o R3: activar. V o cruceta abajo: cambiar de hombro. En móvil hay botón.

local HOMBRO = Vector3.new(2, 0.4, 0)
local alHombro, lado, mezclaHombro = false, 1, 0
local zoomAntes = nil
local filtroPared = RaycastParams.new()
filtroPared.FilterType = Enum.RaycastFilterType.Exclude
filtroPared.RespectCanCollide = true

local mira = Instance.new("ScreenGui")
mira.Name = "Mira"
mira.ResetOnSpawn = false
mira.Enabled = false
local punto = Instance.new("Frame")
punto.AnchorPoint = Vector2.new(0.5, 0.5)
punto.Position = UDim2.fromScale(0.5, 0.5)
punto.Size = UDim2.fromOffset(5, 5)
punto.BackgroundColor3 = Color3.new(1, 1, 1)
punto.BorderSizePixel = 0
local redondo = Instance.new("UICorner")
redondo.CornerRadius = UDim.new(1, 0)
redondo.Parent = punto
local borde = Instance.new("UIStroke")
borde.Transparency = 0.4
borde.Parent = punto
punto.Parent = mira
mira.Parent = local_:WaitForChild("PlayerGui")

-- Con un menú abierto el ratón queda libre.
local function hayMenu()
	return local_:GetAttribute("MenuAbierto") == true or local_:GetAttribute("EnMenu") == true
end
local function verMira()
	mira.Enabled = alHombro and ajuste("mira") and not hayMenu()
end
for _, nombre in { "Aj_mira", "MenuAbierto", "EnMenu" } do
	local_:GetAttributeChangedSignal(nombre):Connect(function()
		verMira()
		if hayMenu() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
	end)
end

local function aplicarAjustes()
	UserInputService.MouseDeltaSensitivity = ajuste("sensibilidad") / 5
	lado = if ajuste("hombroIzquierdo") then -1 else 1
end
for _, nombre in { "Aj_sensibilidad", "Aj_hombroIzquierdo" } do
	local_:GetAttributeChangedSignal(nombre):Connect(aplicarAjustes)
end
aplicarAjustes()

local function ponerCamara(activa)
	alHombro = activa
	verMira()
	if activa then
		zoomAntes = zoomAntes or { local_.CameraMinZoomDistance, local_.CameraMaxZoomDistance }
		local_.CameraMaxZoomDistance = 9
		local_.CameraMinZoomDistance = 7
	else
		if zoomAntes then
			local_.CameraMaxZoomDistance = zoomAntes[2]
			local_.CameraMinZoomDistance = zoomAntes[1]
			zoomAntes = nil
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		local humanoid = local_.Character and local_.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.AutoRotate = true
		end
	end
end

ContextActionService:BindAction("CamaraHombro", function(_, estado)
	if estado == Enum.UserInputState.Begin then
		ponerCamara(not alHombro)
	end
	return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonR3)
ContextActionService:SetTitle("CamaraHombro", "Cámara")

ContextActionService:BindAction("CambiarHombro", function(_, estado)
	if not alHombro then
		return Enum.ContextActionResult.Pass
	end
	if estado == Enum.UserInputState.Begin then
		lado = -lado
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.V, Enum.KeyCode.DPadDown)

-- Va después de la cámara de Roblox: fija el ratón y gira el cuerpo hacia donde miras.
RunService:BindToRenderStep("GiroAlHombro", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not alHombro or hayMenu() then
		return
	end
	local camara = workspace.CurrentCamera
	local personaje = local_.Character
	local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if not camara or not humanoid or not raiz then
		return
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false

	local s = humanoid:GetState()
	local libre = humanoid.Health > 0
		and not humanoid.Sit
		and not personaje:GetAttribute("BordeLocal")
		and s ~= Enum.HumanoidStateType.Climbing
		and s ~= Enum.HumanoidStateType.Swimming
	humanoid.AutoRotate = not libre
	local frente = camara.CFrame.LookVector
	local plano = Vector3.new(frente.X, 0, frente.Z)
	if libre and plano.Magnitude > 0.01 then
		local meta = CFrame.lookAt(raiz.Position, raiz.Position + plano)
		raiz.CFrame = raiz.CFrame:Lerp(meta, math.min(1, dt * 25))
	end
end)

-- El salto, el FOV y la cámara solo cambian para quien juega.
local alturaCamara, pasoCamara = 0, 0
RunService.RenderStepped:Connect(function(dt)
	local camara = workspace.CurrentCamera
	local personaje = local_.Character
	local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if not camara or not humanoid or not raiz then
		return
	end

	humanoid:SetStateEnabled(
		Enum.HumanoidStateType.Jumping,
		humanoid.Sit
			or (
				(local_:GetAttribute("Estamina") or 100) >= (local_:GetAttribute("CosteSalto") or Reglas.SALTO_COSTE)
				and personaje:GetAttribute("Agachado") ~= true
			)
	)

	local v = raiz.AssemblyLinearVelocity
	local velocidad = Vector3.new(v.X, 0, v.Z).Magnitude
	local corriendo = quiereCorrer and velocidad > Poses.VELOCIDAD.caminar + 2
	local meta = corriendo and ajuste("fovDinamico") and Poses.FOV.correr or Poses.FOV.normal
	fovActual += (meta - fovActual) * math.min(1, dt * 7)
	camara.FieldOfView = fovActual

	-- Balanceo al moverse y hundimiento al aterrizar.
	local estado = estados[personaje]
	local fase = estado and estado.pose.fase or 0
	local impacto = estado and math.clamp(estado.pose.golpe.x, 0, 1) or 0
	local enSuelo = not (estado and estado.pose.enAire)
	local metaPaso = if enSuelo and ajuste("balanceo") then math.clamp(velocidad / Poses.VELOCIDAD.correr, 0, 1) else 0
	pasoCamara += (metaPaso - pasoCamara) * math.min(1, dt * 8)
	local agachado = personaje:GetAttribute("Agachado") and -1.4 or 0
	alturaCamara += (agachado - alturaCamara) * math.min(1, dt * 10)
	mezclaHombro += ((if alHombro then 1 else 0) - mezclaHombro) * math.min(1, dt * 10)
	-- Pegado a una pared, la cámara se acerca al cuerpo en vez de atravesarla.
	local ancho = HOMBRO.X * lado * mezclaHombro
	if math.abs(ancho) > 0.05 then
		filtroPared.FilterDescendantsInstances = { personaje }
		local desde = raiz.Position + Vector3.new(0, 1.5, 0)
		local meta = raiz.CFrame.RightVector * (ancho + math.sign(ancho) * 0.6)
		local golpePared = workspace:Raycast(desde, meta, filtroPared)
		if golpePared then
			ancho = math.sign(ancho) * math.max(0, (golpePared.Position - desde).Magnitude - 0.6)
		end
	end
	local hombro = Vector3.new(ancho, HOMBRO.Y * mezclaHombro, 0)
	humanoid.CameraOffset = hombro
		+ Vector3.new(
			math.cos(fase) * 0.09 * pasoCamara,
			alturaCamara - math.abs(math.sin(fase)) * 0.18 * pasoCamara - impacto * 0.9
				- (if ajuste("balanceo") then (personaje:GetAttribute("Golpe") or 0) * 0.3 else 0),
			0
		)
end)
