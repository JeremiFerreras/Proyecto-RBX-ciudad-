-- Configuración del ambiente y cuentas del ciclo de día y noche (sin APIs de Roblox).
local Ambiente = {}

-- IDs de los MP3 de assets/audio/ subidos a Roblox. Con 0 ese sonido no suena.
Ambiente.SONIDOS = {
	pajaros = 91422231504349, -- assets/audio/pajaros.mp3 (de día)
	grillos = 86569394091212, -- assets/audio/grillos.mp3 (de noche)
	viento = 93814224353658, -- assets/audio/viento.mp3 (muy bajo; sube al correr)
	lluvia = 84595549052289, -- assets/audio/lluvia.mp3 (cuando llueve)
}
Ambiente.VOLUMEN = { pajaros = 0.25, grillos = 0.2, viento = 0.1, lluvia = 0.35 }
-- Pasos propios (assets/audio/). Sube cada MP3 a Roblox y pon su ID; con 0 suena el de Roblox.
Ambiente.PASOS = {
	paso_concreto = 114405201481259,
	paso_pasto = 135897592916132,
	paso_madera = 138252775818141,
	salto = 95284970238497,
	aterrizaje = 74838220852855,
}
Ambiente.VIENTO_QUIETO = 0.25 -- parte del volumen de viento cuando no se corre

-- Segundos (mínimo, máximo) que suena y que calla cada uno.
Ambiente.RATOS = {
	grillos = { suena = { 4, 8 }, calla = { 25, 50 } },
	pajaros = { suena = { 5, 10 }, calla = { 20, 40 } },
}

Ambiente.SEGUNDOS_DIA = 12 * 60 -- de las 6:00 a las 18:00
Ambiente.SEGUNDOS_NOCHE = 8 * 60 -- de las 18:00 a las 6:00
Ambiente.HORA_INICIAL = 9

Ambiente.LLUVIA_CADA = { 240, 420 } -- segundos secos entre lluvias
Ambiente.LLUVIA_DURA = { 60, 110 }

-- Avanza la hora del juego (0 a 24) dt segundos reales.
function Ambiente.avanzar(hora, dt)
	while dt > 0 do
		local dia = hora >= 6 and hora < 18
		local porSegundo = 12 / (if dia then Ambiente.SEGUNDOS_DIA else Ambiente.SEGUNDOS_NOCHE)
		local limite = if hora < 6 then 6 elseif hora < 18 then 18 else 30
		local paso = math.min(dt, (limite - hora) / porSegundo)
		hora += paso * porSegundo
		dt -= paso
		if limite - hora < 1e-9 then
			hora = limite % 24
		end
	end
	return hora % 24
end

function Ambiente.esNoche(hora)
	return hora >= 17.75 or hora < 6.25
end

return Ambiente
