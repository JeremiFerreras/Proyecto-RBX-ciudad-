-- El lugar arranca (servidor y un jugador) sin errores ni avisos.
local Scenario = { title = "Arranque del servidor y un jugador" }

function Scenario.run(sim)
	local player = sim:addPlayer("Ana")
	sim:run(2)
	sim:check("flow: the player is on the server",
		sim.server.service("Players"):FindFirstChild("Ana") ~= nil and player ~= nil)
end

return Scenario
