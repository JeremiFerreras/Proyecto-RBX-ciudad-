-- Ciclo de los semáforos (sin APIs de Roblox, para probarlo fuera de Studio).
local Semaforos = {}

-- Cada fase: segundos, luz para quien circula en el eje X y luz para el eje Z.
Semaforos.FASES = {
	{ 10, "Verde", "Rojo" },
	{ 3, "Amarillo", "Rojo" },
	{ 1, "Rojo", "Rojo" },
	{ 10, "Rojo", "Verde" },
	{ 3, "Rojo", "Amarillo" },
	{ 1, "Rojo", "Rojo" },
}

-- Dónde van las luces respecto al centro de cada modelo (ejes del propio semáforo, en studs).
-- Si no coinciden con las cajas del semáforo, se ajusta aquí.
Semaforos.FOCOS = {
	["GTA V Traffic Signal"] = {
		Rojo = { -8.5, 13.5, 0 },
		Amarillo = { -8.5, 12, 0 },
		Verde = { -8.5, 10.5, 0 },
	},
	["GTA V Short Traffic Signal"] = {
		Rojo = { 0, 7.3, 0 },
		Amarillo = { 0, 5.8, 0 },
		Verde = { 0, 4.3, 0 },
	},
}
Semaforos.DIAMETRO = 1.1
Semaforos.FONDO = 3.7 -- largo de cada luz, para que asome por las dos caras

-- Luz del eje X y del eje Z a los t segundos de haber empezado.
function Semaforos.luces(t)
	local total = 0
	for _, fase in Semaforos.FASES do
		total += fase[1]
	end
	t %= total
	for _, fase in Semaforos.FASES do
		if t < fase[1] then
			return fase[2], fase[3]
		end
		t -= fase[1]
	end
	return "Rojo", "Rojo"
end

return Semaforos
