-- Matemática de las animaciones R15, sin APIs de Roblox (se puede probar fuera de Studio).
-- Ángulos en grados. x positivo: hacia delante. La rodilla dobla en negativo.
local Poses = {}

-- Ajusta estos valores para cambiar el estilo.
Poses.VELOCIDAD = { caminar = 10, correr = 22, agachado = 6 }
Poses.FOV = { normal = 70, correr = 86 }

local ZANCADA = { caminar = 6, correr = 10, agachado = 4 } -- studs por paso doble
local PIERNA = { caminar = 32, correr = 55, agachado = 22 }
local BRAZO = { caminar = 28, correr = 60, agachado = 12 }
local INCLINACION = { caminar = 4, correr = 16 }
local MUSLO, ESPINILLA = 0.9, 0.9 -- studs, para bajar la cadera al doblar las piernas

local function mezclar(a, b, t)
	return a + (b - a) * t
end

function Poses.nuevoEstado()
	return { fase = 0, peso = 0, agachado = 0, aire = 0, golpe = 0, enAire = false }
end

local function acercar(actual, meta, dt, rapidez)
	return mezclar(actual, meta, math.min(1, dt * rapidez))
end

-- entrada: { velocidad, velocidadY, enAire, agachado, tiempo }
-- Devuelve { NombreDeArticulacion = { x, z, subir } }
function Poses.calcular(e, entrada, dt)
	local v = entrada.velocidad
	local carrera = math.clamp((v - Poses.VELOCIDAD.caminar) / (Poses.VELOCIDAD.correr - Poses.VELOCIDAD.caminar), 0, 1)

	-- Transiciones suaves entre estados.
	e.peso = acercar(e.peso, math.clamp(v / Poses.VELOCIDAD.agachado, 0, 1), dt, 10)
	e.agachado = acercar(e.agachado, entrada.agachado and 1 or 0, dt, 9)
	e.aire = acercar(e.aire, entrada.enAire and 1 or 0, dt, 12)
	if e.enAire and not entrada.enAire then
		e.golpe = 1 -- acaba de aterrizar
	end
	e.enAire = entrada.enAire
	e.golpe = math.max(0, e.golpe - dt * 4)

	local c, a, j, p = carrera, e.agachado, e.aire, e.peso
	local zancada = mezclar(mezclar(ZANCADA.caminar, ZANCADA.correr, c), ZANCADA.agachado, a)
	e.fase = (e.fase + v / zancada * math.pi * 2 * dt) % (math.pi * 2)

	local seno, coseno = math.sin(e.fase), math.cos(e.fase)
	local pierna = mezclar(mezclar(PIERNA.caminar, PIERNA.correr, c), PIERNA.agachado, a) * p
	local brazo = mezclar(mezclar(BRAZO.caminar, BRAZO.correr, c), BRAZO.agachado, a) * p
	local respira = math.sin(entrada.tiempo * 2) * (1 - p)
	local golpe = math.sin(e.golpe * math.pi / 2) * (1 - j)

	-- Suelo: caminar/correr + agacharse + amortiguar el aterrizaje.
	local caderaI = seno * pierna + 62 * a + 30 * golpe
	local caderaD = -seno * pierna + 62 * a + 30 * golpe
	local rodillaI = -(5 * p + math.max(0, coseno) * pierna * 1.4) - 108 * a - 60 * golpe
	local rodillaD = -(5 * p + math.max(0, -coseno) * pierna * 1.4) - 108 * a - 60 * golpe
	local tronco = -mezclar(INCLINACION.caminar, INCLINACION.correr, c) * p * (1 - a) - 28 * a - 18 * golpe + respira * 1.5
	local hombroI, hombroD = -seno * brazo + 28 * a, seno * brazo + 28 * a
	local hombroZ = 5 + respira
	local codo = mezclar(10 + mezclar(10, 70, c) * p, 55, a)

	-- Bajar la cadera lo justo para que el pie de apoyo siga en el suelo.
	local function altura(cadera, rodilla)
		return MUSLO * math.cos(math.rad(cadera)) + ESPINILLA * math.cos(math.rad(cadera + rodilla))
	end
	local bajar = (MUSLO + ESPINILLA - math.max(altura(caderaI, rodillaI), altura(caderaD, rodillaD))) * (1 - j)
	local tobilloI, tobilloD = -(caderaI + rodillaI) * a, -(caderaD + rodillaD) * a

	-- Aire: subiendo recoge las piernas y alza los brazos; cayendo se estira.
	local sube = math.clamp(entrada.velocidadY / 30 + 0.5, 0, 1)
	local function aire(suelo, subiendo, cayendo)
		return mezclar(suelo, mezclar(cayendo, subiendo, sube), j)
	end

	return {
		Root = { x = 0, z = 0, subir = -bajar },
		Waist = { x = aire(tronco, -12, 4), z = 0 },
		Neck = { x = respira - tronco * 0.6 * (1 - j), z = 0 },
		LeftHip = { x = aire(caderaI, 65, 22), z = 0 },
		RightHip = { x = aire(caderaD, 25, -8), z = 0 },
		LeftKnee = { x = aire(rodillaI, -95, -30), z = 0 },
		RightKnee = { x = aire(rodillaD, -55, -18), z = 0 },
		LeftAnkle = { x = aire(tobilloI, -15, 0), z = 0 },
		RightAnkle = { x = aire(tobilloD, -15, 0), z = 0 },
		LeftShoulder = { x = aire(hombroI, 95, 25), z = aire(-hombroZ, -18, -65) },
		RightShoulder = { x = aire(hombroD, 60, 25), z = aire(hombroZ, 18, 65) },
		LeftElbow = { x = aire(codo, 45, 20), z = 0 },
		RightElbow = { x = aire(codo, 45, 20), z = 0 },
		LeftWrist = { x = 0, z = 0 },
		RightWrist = { x = 0, z = 0 },
	}
end

return Poses
