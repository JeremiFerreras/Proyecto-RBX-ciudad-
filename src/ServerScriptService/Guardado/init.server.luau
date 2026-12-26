-- Guarda la Configuración de cada jugador entre partidas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Ajustes = require(ReplicatedStorage:WaitForChild("Ajustes"))

local remoto = Instance.new("RemoteEvent")
remoto.Name = "GuardarAjustes"
remoto.Parent = ReplicatedStorage

-- En Studio sin acceso a la API, o si Roblox falla, el juego sigue con los valores de fábrica.
local hayAlmacen, almacen = pcall(function()
	return DataStoreService:GetDataStore("Ajustes_v1")
end)

local datos = {} -- jugador -> { leido, cambiado, valores }
local pendientes = 0 -- guardados en curso; el servidor no se apaga mientras haya

local function alEntrar(jugador)
	local d = { leido = false, cambiado = false }
	datos[jugador] = d
	local guardado
	if hayAlmacen then
		d.leido = pcall(function()
			guardado = almacen:GetAsync(tostring(jugador.UserId))
		end)
	end
	d.valores = d.valores or Ajustes.validar(guardado)
	for clave, v in d.valores do
		jugador:SetAttribute("Aj_" .. clave, v)
	end
	jugador:SetAttribute("AjustesListos", true)
end

local function guardar(jugador)
	local d = datos[jugador]
	-- Si no se pudo leer, no se escribe: así no se pisa lo que ya había.
	if not d or not d.leido or not d.cambiado then
		return
	end
	d.cambiado = false
	pendientes += 1
	local ok = pcall(function()
		almacen:SetAsync(tostring(jugador.UserId), d.valores)
	end)
	pendientes -= 1
	if not ok then
		d.cambiado = true
		warn("[Guardado] No se pudo guardar la configuración de " .. jugador.Name)
	end
end

remoto.OnServerEvent:Connect(function(jugador, nuevos)
	local d = datos[jugador]
	if d and type(nuevos) == "table" then
		d.valores, d.cambiado = Ajustes.validar(nuevos), true
	end
end)

Players.PlayerAdded:Connect(alEntrar)
Players.PlayerRemoving:Connect(function(jugador)
	guardar(jugador)
	datos[jugador] = nil
end)
pcall(function() -- el simulador de pruebas no tiene BindToClose
	game:BindToClose(function()
		for jugador in datos do
			task.spawn(guardar, jugador)
		end
		-- También se esperan los que empezaron al salir cada jugador.
		while pendientes > 0 do
			task.wait()
		end
	end)
end)
for _, jugador in Players:GetPlayers() do
	task.spawn(alEntrar, jugador)
end
