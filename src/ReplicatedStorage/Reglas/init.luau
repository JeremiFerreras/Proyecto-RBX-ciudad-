-- Números de juego (sin APIs de Roblox, para probarlos fuera de Studio).
local Reglas = {}

Reglas.SALTO_COSTE = 30 -- de 100 de estamina
Reglas.SALTO_PAUSA = 0.8 -- segundos sin recuperar estamina tras saltar

Reglas.CAIDA_SEGURA = 75 -- velocidad de caída (unos 14 studs de altura) sin daño
Reglas.CAIDA_DANO = 0.9 -- vida por cada stud/s de más
Reglas.CAIDA_MAXIMO = 70 -- nunca mata con la vida llena (150)

Reglas.ACELERAR = 30 -- studs/s que gana la velocidad por segundo
Reglas.FRENAR = 45

function Reglas.danoCaida(velocidad)
	return math.clamp((velocidad - Reglas.CAIDA_SEGURA) * Reglas.CAIDA_DANO, 0, Reglas.CAIDA_MAXIMO)
end

-- Daño en pantalla: desde qué parte de la vida empieza a teñirse.
Reglas.VIDA_BAJA = 0.4
Reglas.VIDA_CRITICA = 0.1

-- 0 = pantalla limpia, 1 = casi toda roja.
function Reglas.rojo(vida, maxima)
	local parte = if maxima > 0 then vida / maxima else 0
	return math.clamp((Reglas.VIDA_BAJA - parte) / (Reglas.VIDA_BAJA - Reglas.VIDA_CRITICA), 0, 1)
end

function Reglas.acercar(actual, meta, dt)
	if actual < meta then
		return math.min(meta, actual + Reglas.ACELERAR * dt)
	end
	return math.max(meta, actual - Reglas.FRENAR * dt)
end

return Reglas
