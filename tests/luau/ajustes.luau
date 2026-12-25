local Ajustes = require("../../src/ReplicatedStorage/Ajustes")

local limpio = Ajustes.validar(nil)
for clave, opcion in Ajustes.OPCIONES do
	assert(limpio[clave] == opcion.defecto, clave)
end
for _, seccion in Ajustes.SECCIONES do
	for _, clave in seccion.claves do
		assert(Ajustes.OPCIONES[clave], clave)
	end
end
local sucio = Ajustes.validar({ sensibilidad = 99, volPasos = -3, hud = "no", mira = false, otra = 1 })
assert(sucio.sensibilidad == 10 and sucio.volPasos == 0)
assert(sucio.hud == true and sucio.mira == false and sucio.otra == nil)
assert(Ajustes.corregir("sensibilidad", 0 / 0) == 5)
print("PASS ajustes")
