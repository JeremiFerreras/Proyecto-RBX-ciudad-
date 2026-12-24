local Marcha = require("../../src/ReplicatedStorage/Marcha")

local function correr(actual, objetivo, segundos)
	for _ = 1, math.floor(segundos * 60 + 0.5) do
		actual = Marcha.paso(actual, objetivo, true, 1 / 60)
	end
	return actual
end

local parado = Marcha.paso(22, 22, false, 1 / 60)
assert(parado == Marcha.ARRANQUE, "FAIL: parado se vuelve al arranque")
assert(correr(parado, 22, 0.15) < 15, "FAIL: no se llega a correr de golpe")
assert(correr(parado, 22, 0.5) == 22, "FAIL: se llega a la velocidad de carrera")
print("PASS: aceleración al arrancar")

local frenando = correr(22, 10, 0.1)
assert(frenando > 10 and frenando < 22, "FAIL: frena de forma gradual")
assert(correr(22, 10, 1) == 10, "FAIL: termina en la velocidad de caminar")
assert(Marcha.paso(0, 3, false, 1 / 60) == 3, "FAIL: un objetivo lento no se supera al arrancar")
print("PASS: frenado")
