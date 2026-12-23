-- Las transiciones entre estados no pueden dar tirones.
local Poses = require("../../src/ReplicatedStorage/Poses")

local DT = 1 / 60

local function entrada(velocidad, enAire, vy, agachado, t)
	return { velocidad = velocidad, enAire = enAire, velocidadY = vy, agachado = agachado, tiempo = t }
end

-- Cada escenario: { nombre, función(t) -> velocidad, enAire, velocidadY, agachado }
local escenarios = {
	{ "arrancar y frenar", function(t) return (t > 1 and t < 3) and 10 or 0, false, 0, false end },
	{ "caminar a correr", function(t) return (t > 1 and t < 3) and 22 or 10, false, 0, false end },
	{ "agacharse", function(t) return 0, false, 0, t > 1 and t < 3 end },
	{ "saltar y aterrizar", function(t)
		local s = t - 1
		if s > 0 and s < 0.5 then
			return 0, true, 50 - 200 * s, false
		end
		return 0, false, 0, false
	end },
}

for _, caso in escenarios do
	local estado = Poses.nuevoEstado()
	local antes, peor, donde = nil, 0, ""
	for i = 1, 240 do
		local t = i * DT
		local v, enAire, vy, agachado = caso[2](t)
		local pose = Poses.calcular(estado, entrada(v, enAire, vy, agachado, t), DT)
		for nombre, parte in pose do
			for eje, valor in parte do
				assert(valor == valor, `FAIL: NaN en {nombre}.{eje}`)
				if antes and eje ~= "subir" and eje ~= "lado" then
					local salto = math.abs(valor - antes[nombre][eje])
					if salto > peor then
						peor, donde = salto, `{nombre}.{eje} t={string.format("%.2f", t)}`
					end
				end
			end
		end
		antes = pose
	end
	print(string.format("%-20s peor salto por cuadro: %5.1f grados (%s)", caso[1], peor, donde))
	-- Correr mueve las piernas hasta unos 20 grados por cuadro por sí solo.
	assert(peor < 28, `FAIL: tirón en {caso[1]}`)
end
print("PASS: transiciones sin tirones")
