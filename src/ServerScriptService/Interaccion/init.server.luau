-- Sentarse con un botón en vez de al chocar con el asiento.

local DISTANCIA = 7

local function preparar(asiento)
	if not (asiento:IsA("Seat") or asiento:IsA("VehicleSeat")) or asiento:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	asiento.CanTouch = false

	local aviso = Instance.new("ProximityPrompt")
	aviso.ActionText = "Interactuar"
	aviso.KeyboardKeyCode = Enum.KeyCode.E
	aviso.GamepadKeyCode = Enum.KeyCode.ButtonX
	aviso.MaxActivationDistance = DISTANCIA
	aviso.RequiresLineOfSight = false
	aviso.Style = Enum.ProximityPromptStyle.Custom -- lo dibuja el cliente
	aviso.Enabled = asiento.Occupant == nil
	aviso.Parent = asiento

	asiento:GetPropertyChangedSignal("Occupant"):Connect(function()
		aviso.Enabled = asiento.Occupant == nil
	end)
	aviso.Triggered:Connect(function(jugador)
		local personaje = jugador.Character
		local humanoid = personaje and personaje:FindFirstChildOfClass("Humanoid")
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		if not humanoid or not raiz or humanoid.Health <= 0 or humanoid.Sit or asiento.Occupant then
			return
		end
		if (raiz.Position - asiento.Position).Magnitude <= DISTANCIA + 4 then
			asiento:Sit(humanoid)
		end
	end)
end

workspace.DescendantAdded:Connect(preparar)
for _, objeto in workspace:GetDescendants() do
	preparar(objeto)
end
