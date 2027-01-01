-- Decide cuándo cae un relámpago (solo mientras llueve), igual para todos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ambiente = require(ReplicatedStorage:WaitForChild("Ambiente"))
local azar = Random.new()

local remoto = Instance.new("RemoteEvent")
remoto.Name = "Relampago"
remoto.Parent = ReplicatedStorage

task.spawn(function()
	while true do
		task.wait(azar:NextNumber(Ambiente.RELAMPAGO_CADA[1], Ambiente.RELAMPAGO_CADA[2]))
		if workspace:GetAttribute("Lluvia") == true then
			-- El número son los segundos que tarda en llegar el trueno.
			remoto:FireAllClients(azar:NextNumber(Ambiente.TRUENO_TARDA[1], Ambiente.TRUENO_TARDA[2]))
		end
	end
end)
