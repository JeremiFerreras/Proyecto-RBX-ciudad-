-- Semáforos. El estado se publica para que carros y NPC lo lean después:
--   workspace:GetAttribute("SemaforoX") y ("SemaforoZ"): "Rojo", "Amarillo" o "Verde".
--   Cada semáforo: atributos "Eje" ("X" o "Z") y "Luz", y la etiqueta "Semaforo".

local hayEtiquetas, CollectionService = pcall(function() -- el simulador de pruebas no tiene este servicio
	return game:GetService("CollectionService")
end)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Semaforos = require(ReplicatedStorage:WaitForChild("Semaforos"))

local COLORES = {
	Rojo = Color3.fromRGB(255, 40, 30),
	Amarillo = Color3.fromRGB(255, 190, 20),
	Verde = Color3.fromRGB(40, 255, 110),
}
local APAGADO = Color3.fromRGB(30, 30, 30)

local carpeta = Instance.new("Folder")
carpeta.Name = "LucesSemaforo"
carpeta.Parent = workspace

local lista = {}

local function preparar(semaforo)
	local focos = Semaforos.FOCOS[semaforo.Name]
	if not focos or not semaforo:IsA("BasePart") then
		return
	end
	-- El brazo cruza la calle: si apunta en X, el semáforo manda sobre el tráfico que va en Z.
	local brazo = semaforo.CFrame.RightVector
	local eje = if math.abs(brazo.X) >= math.abs(brazo.Z) then "Z" else "X"
	semaforo:SetAttribute("Eje", eje)
	if hayEtiquetas then
		CollectionService:AddTag(semaforo, "Semaforo")
	end

	local luces = {}
	local diametro = Semaforos.DIAMETROS[semaforo.Name]
	for color, p in focos do
		local foco = Instance.new("Part")
		foco.Name = color
		foco.Shape = Enum.PartType.Cylinder
		foco.Size = Vector3.new(Semaforos.FONDO, diametro, diametro)
		-- El eje del cilindro es X; se gira para que mire hacia delante.
		foco.CFrame = semaforo.CFrame * CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, math.rad(90), 0)
		foco.Anchored = true
		foco.CanCollide, foco.CanTouch, foco.CanQuery, foco.CastShadow = false, false, false, false
		foco.Color = APAGADO
		foco.Material = Enum.Material.SmoothPlastic
		foco.Parent = carpeta
		luces[color] = foco
	end
	table.insert(lista, { semaforo = semaforo, eje = eje, luces = luces })
end

for _, objeto in workspace:GetDescendants() do
	preparar(objeto)
end

local inicio = os.clock()
local ultimoX, ultimoZ

local function actualizar()
	local x, z = Semaforos.luces(os.clock() - inicio)
	if x == ultimoX and z == ultimoZ then
		return
	end
	ultimoX, ultimoZ = x, z
	workspace:SetAttribute("SemaforoX", x)
	workspace:SetAttribute("SemaforoZ", z)
	for _, s in lista do
		local luz = if s.eje == "X" then x else z
		s.semaforo:SetAttribute("Luz", luz)
		for color, foco in s.luces do
			local encendido = color == luz
			foco.Color = if encendido then COLORES[color] else APAGADO
			foco.Material = if encendido then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

actualizar()
RunService.Heartbeat:Connect(actualizar)
