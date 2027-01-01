local Semaforos = require("../../src/ReplicatedStorage/Semaforos")

for t = 0, 120 do
	local x, z = Semaforos.luces(t + 0.5)
	assert(x == "Rojo" or z == "Rojo", "FAIL: los dos ejes a la vez sin rojo")
end
assert(Semaforos.luces(0) == "Verde", "FAIL: empieza en verde el eje X")
assert(select(2, Semaforos.luces(15)) == "Verde", "FAIL: luego toca el eje Z")
assert(Semaforos.luces(28) == "Verde", "FAIL: el ciclo se repite")
print("PASS: ciclo de semáforos")
