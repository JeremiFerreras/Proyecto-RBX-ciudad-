-- Ejemplo de prueba unitaria. CI ejecuta con `luau` todos los .luau de tests/luau.
local function check(name: string, condition: boolean)
	assert(condition, "FAIL: " .. name)
	print("PASS: " .. name)
end

check("el entorno de pruebas funciona", 1 + 1 == 2)
