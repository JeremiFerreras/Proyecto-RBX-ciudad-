local Ambiente = require("../../src/ReplicatedStorage/Ambiente")

local function tarda(desde, hasta)
	local hora, segundos = desde, 0
	repeat
		hora = Ambiente.avanzar(hora, 1)
		segundos += 1
	until math.abs(hora - hasta) < 0.001 or segundos > 2000
	return segundos
end

assert(tarda(6, 18) == 720, "FAIL: el día dura 12 minutos")
assert(tarda(18, 6) == 480, "FAIL: la noche dura 8 minutos")
assert(math.abs(Ambiente.avanzar(9, 1200) - 9) < 1e-6, "FAIL: el ciclo dura 20 minutos")
print("PASS: ciclo de día y noche")
