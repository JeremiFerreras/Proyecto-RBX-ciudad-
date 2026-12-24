-- Aceleración del personaje, sin APIs de Roblox (se puede probar fuera de Studio).
local Marcha = {}

Marcha.ARRANQUE = 8 -- studs/s con los que se empieza a andar
Marcha.ACELERACION = 32 -- studs/s que se ganan cada segundo
Marcha.FRENADO = 50 -- al soltar correr o agacharse se pierde velocidad más rápido

-- Velocidad del siguiente cuadro. Parado se vuelve al arranque: cada salida empieza despacio.
function Marcha.paso(actual: number, objetivo: number, moviendose: boolean, dt: number): number
	local arranque = math.min(Marcha.ARRANQUE, objetivo)
	if not moviendose then
		return arranque
	end
	if actual < objetivo then
		return math.min(objetivo, math.max(actual, arranque) + Marcha.ACELERACION * dt)
	end
	return math.max(objetivo, actual - Marcha.FRENADO * dt)
end

return Marcha
