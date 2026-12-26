-- Números de juego (sin APIs de Roblox, para probarlos fuera de Studio).
local Reglas = {}

-- Estamina (sobre 100).
Reglas.SEGUNDOS_VACIAR = 18 -- corriendo
Reglas.SALTO_COSTE = 14 -- un salto suelto
Reglas.SALTO_CADENA = { 14, 18, 22 } -- saltar seguido cuesta cada vez más
Reglas.SALTO_VENTANA = 2 -- segundos entre saltos para que cuenten como seguidos
Reglas.SALTO_PAUSA = 0.8 -- segundos sin recuperar estamina tras saltar
Reglas.ESCALAR_AUTO = 8 -- muro bajo, sube solo
Reglas.ESCALAR_AGARRE = 4 -- colgarse
Reglas.ESCALAR_PULSO = 1 -- cada pulsación
Reglas.ESCALAR_COLGADO = 0.8 -- por segundo colgado

-- Coste del salto número `seguidos` (1 el primero).
function Reglas.costeSalto(seguidos)
	return Reglas.SALTO_CADENA[math.clamp(seguidos, 1, #Reglas.SALTO_CADENA)]
end

-- La recuperación empieza despacio y se acelera cuanto más tiempo lleva.
function Reglas.ritmoRecuperar(segundos)
	return math.clamp(0.6 + segundos * 0.5, 0.6, 1.5)
end

Reglas.CAIDA_SEGURA = 75 -- velocidad de caída (unos 14 studs de altura) sin daño
Reglas.CAIDA_DANO = 0.9 -- vida por cada stud/s de más
Reglas.CAIDA_MAXIMO = 70 -- nunca mata con la vida llena (150)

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

return Reglas
