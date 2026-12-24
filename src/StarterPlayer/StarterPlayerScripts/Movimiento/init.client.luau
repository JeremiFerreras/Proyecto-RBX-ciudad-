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

ContextActionService:BindAction("Correr", function(_, estado)
	quiereCorrer = estado == Enum.UserInputState.Begin
	if quiereCorrer then
		quiereAgacharse = false
	end
	enviar()
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)

ContextActionService:BindAction("Agacharse", function(_, estado)
	if estado == Enum.UserInputState.Begin then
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
	s.Volume = volumen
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
	local pose = Poses.calcular(estado.pose, {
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
	humanoid.StateChanged:Connect(function(_, nuevo)
		if nuevo == Enum.HumanoidStateType.Jumping then
			remotoSalto:FireServer()
		end
	end)
end
local_.CharacterAdded:Connect(prepararSalto)
if local_.Character then
	task.spawn(prepararSalto, local_.Character)
end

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
		(local_:GetAttribute("Estamina") or 100) >= Reglas.SALTO_COSTE
			and personaje:GetAttribute("Agachado") ~= true
	)

	local v = raiz.AssemblyLinearVelocity
	local velocidad = Vector3.new(v.X, 0, v.Z).Magnitude
	local corriendo = quiereCorrer and velocidad > Poses.VELOCIDAD.caminar + 2
	local meta = corriendo and Poses.FOV.correr or Poses.FOV.normal
	fovActual += (meta - fovActual) * math.min(1, dt * 7)
	camara.FieldOfView = fovActual

	-- Balanceo al moverse y hundimiento al aterrizar.
	local estado = estados[personaje]
	local fase = estado and estado.pose.fase or 0
	local impacto = estado and math.clamp(estado.pose.golpe.x, 0, 1) or 0
	local enSuelo = not (estado and estado.pose.enAire)
	local metaPaso = if enSuelo then math.clamp(velocidad / Poses.VELOCIDAD.correr, 0, 1) else 0
	pasoCamara += (metaPaso - pasoCamara) * math.min(1, dt * 8)
	local agachado = personaje:GetAttribute("Agachado") and -1.4 or 0
	alturaCamara += (agachado - alturaCamara) * math.min(1, dt * 10)
	humanoid.CameraOffset = Vector3.new(
		math.cos(fase) * 0.09 * pasoCamara,
		alturaCamara - math.abs(math.sin(fase)) * 0.18 * pasoCamara - impacto * 0.9,
		0
	)
end)
