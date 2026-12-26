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

-- Dónde va cada luz respecto al centro del modelo (ejes del propio semáforo, en studs).
-- Medido sobre capturas del juego. El tercer número es lo que sale hacia delante (hacia los lentes).
Semaforos.FOCOS = {
	["GTA V Traffic Signal"] = {
		Rojo = { -8.7, 5.3, 1 },
		Amarillo = { -8.7, 3.65, 1 },
		Verde = { -8.7, 2, 1 },
	},
	["GTA V Short Traffic Signal"] = {
		Rojo = { 0, 7.4, 1.2 },
		Amarillo = { 0, 5.8, 1.2 },
		Verde = { 0, 4.1, 1.2 },
	},
}
Semaforos.DIAMETROS = {
	["GTA V Traffic Signal"] = 1.15,
	["GTA V Short Traffic Signal"] = 0.95,
}
Semaforos.FONDO = 0.4 -- grosor de cada luz: solo asoma por la cara de los lentes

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
