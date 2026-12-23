-- Animación por código para personajes R15: reposo, caminar y correr. No usa assets.
-- Cada cliente anima a todos los jugadores (Transform no se replica).
-- Saltar, caer, trepar, nadar y sentarse siguen con la animación normal de Roblox.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Ajusta estos valores para cambiar el estilo.
local VELOCIDAD_CORRER = 20 -- a esta velocidad la zancada es la de correr
local ZANCADA = { caminar = 5, correr = 9 } -- studs por cada paso doble
local PIERNA = { caminar = 30, correr = 55 } -- grados
local BRAZO = { caminar = 25, correr = 60 }
local INCLINACION = { caminar = 3, correr = 14 }

local estados = setmetatable({}, { __mode = "k" }) -- personaje -> { fase, peso, joints }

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

local function mezclar(a, b, t)
	return a + (b - a) * t
end

local function animar(personaje, dt)
	local humanoid = personaje:FindFirstChildOfClass("Humanoid")
	local raiz = personaje:FindFirstChild("HumanoidRootPart")
	if not humanoid or not raiz or humanoid.RigType ~= Enum.HumanoidRigType.R15 or humanoid.Health <= 0 then
		return
	end

	local estado = estados[personaje]
	if not estado then
		estado = { fase = 0, peso = 0, joints = {} }
		estados[personaje] = estado
	end
	-- El personaje puede terminar de cargar después: se vuelve a buscar hasta tener las piernas.
	if not (estado.joints.LeftHip and estado.joints.LeftHip.Parent) then
		estado.joints = buscarArticulaciones(personaje)
	end

	local s = humanoid:GetState()
	if s ~= Enum.HumanoidStateType.Running and s ~= Enum.HumanoidStateType.RunningNoPhysics then
		return
	end

	local v = raiz.AssemblyLinearVelocity
	local velocidad = Vector3.new(v.X, 0, v.Z).Magnitude
	local carrera = math.clamp((velocidad - 8) / (VELOCIDAD_CORRER - 8), 0, 1)
	-- peso: 0 = reposo, 1 = en movimiento. Cambia suave para que no haya saltos.
	estado.peso = mezclar(estado.peso, math.clamp(velocidad / 8, 0, 1), math.min(1, dt * 10))
	local zancada = mezclar(ZANCADA.caminar, ZANCADA.correr, carrera)
	estado.fase = (estado.fase + velocidad / zancada * math.pi * 2 * dt) % (math.pi * 2)

	local p = estado.peso
	local seno = math.sin(estado.fase)
	local pierna = mezclar(PIERNA.caminar, PIERNA.correr, carrera) * p
	local brazo = mezclar(BRAZO.caminar, BRAZO.correr, carrera) * p
	local respira = math.sin(os.clock() * 2) * (1 - p)

	local function poner(nombre, x, z, y)
		local joint = estado.joints[nombre]
		if joint then
			joint.Transform = CFrame.new(0, y or 0, 0) * CFrame.Angles(math.rad(x), 0, math.rad(z or 0))
		end
	end

	-- x positivo: hacia delante. La rodilla dobla hacia atrás y el codo hacia delante.
	poner("Root", 0, 0, math.abs(math.cos(estado.fase)) * mezclar(0.08, 0.2, carrera) * p)
	poner("Waist", -mezclar(INCLINACION.caminar, INCLINACION.correr, carrera) * p + respira * 1.5)
	poner("Neck", respira)
	poner("LeftHip", seno * pierna)
	poner("RightHip", -seno * pierna)
	poner("LeftKnee", -(5 + math.max(0, math.cos(estado.fase)) * pierna * 1.4) * p)
	poner("RightKnee", -(5 + math.max(0, -math.cos(estado.fase)) * pierna * 1.4) * p)
	poner("LeftAnkle", 0)
	poner("RightAnkle", 0)
	poner("LeftShoulder", -seno * brazo, -5 - respira)
	poner("RightShoulder", seno * brazo, 5 + respira)
	poner("LeftElbow", 10 + mezclar(10, 70, carrera) * p)
	poner("RightElbow", 10 + mezclar(10, 70, carrera) * p)
	poner("LeftWrist", 0)
	poner("RightWrist", 0)
end

-- PreSimulation va después del Animator, así estos valores mandan sobre la animación normal.
RunService.PreSimulation:Connect(function(dt)
	for _, jugador in Players:GetPlayers() do
		if jugador.Character then
			animar(jugador.Character, dt)
		end
	end
end)
