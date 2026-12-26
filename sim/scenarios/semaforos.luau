-- El servidor publica la luz de cada semáforo y del eje, y va cambiando.
-- El simulador no carga el mapa: se pone un semáforo de prueba justo antes de que el script los busque.
local Scenario = { title = "Semáforos: estado publicado y ciclo completo" }

local semaforo

function Scenario.options()
	return {
		onModule = function(sim, world, name)
			if world == sim.server and not semaforo and string.find(tostring(name), "Semaforos") then
				semaforo = sim.system.create(world, "Part", "GTA V Traffic Signal")
				sim.system.setParent(semaforo, world.service("Workspace"))
			end
		end,
	}
end

function Scenario.run(sim)
	sim:addPlayer("Ana")
	sim:run(1)
	local workspace = sim.server.service("Workspace")
	sim:check("semaforos: se encontró el de prueba", semaforo ~= nil and semaforo:GetAttribute("Eje") ~= nil)

	local vistas, orden = {}, {}
	for _ = 1, 58 do -- dos vueltas de 28 s
		local x, z = workspace:GetAttribute("SemaforoX"), workspace:GetAttribute("SemaforoZ")
		sim:check("semaforos: nunca los dos ejes sin rojo", x == "Rojo" or z == "Rojo", `{x} {z}`)
		if semaforo then
			local mia = if semaforo:GetAttribute("Eje") == "X" then x else z
			sim:check("semaforos: cada uno publica la luz de su eje", semaforo:GetAttribute("Luz") == mia)
		end
		if orden[#orden] ~= `{x}/{z}` then
			table.insert(orden, `{x}/{z}`)
		end
		vistas[`{x}`] = true
		sim:run(1)
	end
	sim:check("semaforos: pasa por los tres colores", vistas.Rojo and vistas.Amarillo and vistas.Verde)
	sim:check("semaforos: el ciclo avanza", #orden >= 10, table.concat(orden, " > "))
end

return Scenario
