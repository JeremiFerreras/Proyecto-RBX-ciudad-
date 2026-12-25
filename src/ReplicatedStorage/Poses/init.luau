-- Matemática de las animaciones R15, sin APIs de Roblox (se puede probar fuera de Studio).
-- Ángulos en grados. x positivo: hacia delante. La rodilla dobla en negativo.
local Poses = {}

-- Ajusta estos valores para cambiar el estilo.
Poses.VELOCIDAD = { caminar = 10, correr = 22, agachado = 5, cansado = 6 }
Poses.FOV = { normal = 70, correr = 86 }

local ZANCADA = { caminar = 7.5, correr = 12, agachado = 4 } -- studs por paso doble
local PIERNA = { caminar = 34, correr = 62, agachado = 22 }
local BRAZO = { caminar = 34, correr = 72, agachado = 12 }
local INCLINACION = { caminar = 4, correr = 20 }
local MUSLO, ESPINILLA = 0.9, 0.9 -- studs, para bajar la cadera al doblar las piernas

local function mezclar(a, b, t)
	return a + (b - a) * t
end

-- Caminar (gángster) y correr (atlético). Solo actúan al moverse de pie en el suelo,
-- así que reposo, salto y agachado no cambian.
-- Un retraso pequeño entre partes evita que se vea robótico sin que quede flojo.
local function pasoCaminar(f)
	local c = 0
	local function ola(retraso)
		return math.sin(f - retraso)
	end
	-- 0..1, máximo cuando la pierna va hacia delante en el aire
	local function recoge(desfase)
		return ((1 + math.cos(f + desfase)) / 2) ^ 2
	end
	local function m(caminar, correr)
		return mezclar(caminar, correr, c)
	end

	local cadI = m(5 + 29 * ola(0), 16 + 58 * ola(0))
	local cadD = m(5 - 29 * ola(0), 16 - 58 * ola(0))
	local rodI = -m(6 + 52 * recoge(0), 18 + 112 * recoge(0.35))
	local rodD = -m(6 + 40 * recoge(math.pi), 18 + 112 * recoge(math.pi + 0.35))
	local function altura(cadera, rodilla)
		return MUSLO * math.cos(math.rad(cadera)) + ESPINILLA * math.cos(math.rad(cadera + rodilla))
	end
	local apoyo = MUSLO + ESPINILLA - math.max(altura(cadI, rodI), altura(cadD, rodD))
	-- Caminando se hunde más en un lado (el "tumbao"); corriendo despega del suelo.
	local hundir = m(0.11 * math.max(0, -ola(0.25)) ^ 2 + 0.03 * math.abs(ola(0.25)), -0.2 * ola(0) ^ 2)

	local function art(x, z, y, subir, lado)
		return { x = x, z = z or 0, y = y or 0, subir = subir or 0, lado = lado or 0 }
	end

	return {
		Root = art(m(0, -6), m(-2 * math.cos(f - 0.2), -1 * math.cos(f)), m(-4 * ola(0), -6 * ola(0)), -apoyo * m(1, 0.4) - hundir + 0.25, m(0.08 * math.cos(f - 0.2), 0.02 * math.cos(f))),
		-- Caminando saca un poco el pecho; corriendo se lanza hacia delante.
		Waist = art(m(4 + 0.8 * math.sin(2 * f), -17 + 1.5 * math.sin(2 * f)), m(4 * math.cos(f - 0.4) - 2, 1.5 * math.cos(f - 0.2)), m(7 * ola(0.15), 13 * ola(0.1))),
		Neck = art(m(1 - 2 * math.sin(2 * f - 0.5), 13), m(-2.5 * math.cos(f - 0.6) + 3, 0), m(-3 * ola(0.3), -7 * ola(0.2))),
		LeftHip = art(cadI, m(-5, -2), m(7, 0)),
		RightHip = art(cadD, m(5, 2), m(-7, 0)),
		LeftKnee = art(rodI),
		RightKnee = art(rodD),
		LeftAnkle = art(m(10 * math.cos(f - 0.1), -22 * recoge(math.pi * 0.75) + 6)),
		RightAnkle = art(m(-10 * math.cos(f - 0.1), -22 * recoge(math.pi * 1.75) + 6)),
		-- Caminando: el izquierdo barre un poco más; el derecho va algo recogido.
		LeftShoulder = art(m(-2 - 24 * ola(0.15), 8 - 60 * ola(0.05)), m(-9, -8 - 2 * math.abs(ola(0))), m(-5, 4)),
		RightShoulder = art(m(2 + 14 * ola(0.15), 8 + 60 * ola(0.05)), m(11, 8 + 2 * math.abs(ola(0))), m(7, -4)),
		LeftElbow = art(m(18 - 8 * ola(0.4), 90 - 14 * ola(0.2))),
		RightElbow = art(m(36 + 6 * ola(0.4), 90 + 14 * ola(0.2))),
		LeftWrist = art(m(-4 * ola(0.6), 0)),
		RightWrist = art(m(6 + 3 * ola(0.6), 0)),
	}
end

local function pasoCorrer(f)
	local c = 1
	local function ola(retraso)
		return math.sin(f - retraso)
	end
	-- 0..1, máximo cuando la pierna va hacia delante en el aire
	local function recoge(desfase)
		return ((1 + math.cos(f + desfase)) / 2) ^ 2
	end
	local function m(caminar, correr)
		return mezclar(caminar, correr, c)
	end

	local cadI = m(6 + 30 * ola(0), 16 + 58 * ola(0))
	local cadD = m(6 - 30 * ola(0), 16 - 58 * ola(0))
	local rodI = -m(6 + 52 * recoge(0), 18 + 112 * recoge(0.35))
	local rodD = -m(6 + 40 * recoge(math.pi), 18 + 112 * recoge(math.pi + 0.35))
	local function altura(cadera, rodilla)
		return MUSLO * math.cos(math.rad(cadera)) + ESPINILLA * math.cos(math.rad(cadera + rodilla))
	end
	local apoyo = MUSLO + ESPINILLA - math.max(altura(cadI, rodI), altura(cadD, rodD))
	-- Caminando se hunde más en un lado (el "tumbao"); corriendo despega del suelo.
	local hundir = m(0.22 * math.max(0, -ola(0.5)) ^ 2 + 0.05 * math.abs(ola(0.5)), -0.3 * ola(0) ^ 2)

	local function art(x, z, y, subir, lado)
		return { x = x, z = z or 0, y = y or 0, subir = subir or 0, lado = lado or 0 }
	end

	return {
		Root = art(m(0, -6), m(-5 * math.cos(f - 0.3), -2 * math.cos(f)), m(-7 * ola(0), -10 * ola(0)), -apoyo * m(1, 0.4) - hundir, m(0.2 * math.cos(f - 0.3), 0.04 * math.cos(f))),
		-- Caminando saca pecho hacia atrás; corriendo se lanza hacia delante.
		Waist = art(m(7 + 2 * math.sin(2 * f), -19 + 3 * math.sin(2 * f)), m(11 * math.cos(f - 0.8) - 4, 3 * math.cos(f - 0.5)), m(14 * ola(0.35), 22 * ola(0.25))),
		Neck = art(m(5 - 6 * math.sin(2 * f - 1.1), 14), m(-7 * math.cos(f - 1.3) + 6, 0), m(-7 * ola(0.9), -12 * ola(0.5))),
		LeftHip = art(cadI, m(-7, -3), m(11, 0)),
		RightHip = art(cadD, m(7, 3), m(-11, 0)),
		LeftKnee = art(rodI),
		RightKnee = art(rodD),
		LeftAnkle = art(m(14 * math.cos(f - 0.2), -28 * recoge(math.pi * 0.75) + 8)),
		RightAnkle = art(m(-14 * math.cos(f - 0.2), -28 * recoge(math.pi * 1.75) + 8)),
		-- Caminando: el izquierdo cuelga suelto y barre amplio; el derecho va recogido a la cintura.
		LeftShoulder = art(m(-4 - 36 * ola(0.45), 8 - 68 * ola(0.15)), m(-15, -10 - 5 * math.abs(ola(0))), m(-10, 6)),
		RightShoulder = art(m(4 + 14 * ola(0.45), 8 + 68 * ola(0.15)), m(19, 10 + 5 * math.abs(ola(0))), m(14, -6)),
		LeftElbow = art(m(16 - 18 * ola(1.1), 88 - 26 * ola(0.6))),
		RightElbow = art(m(52 + 14 * ola(1.1), 88 + 26 * ola(0.6))),
		LeftWrist = art(m(-16 * ola(1.7), 0)),
		RightWrist = art(m(14 + 10 * ola(1.7), 0)),
	}
end

local function paso(f, c)
	local pose, correr = pasoCaminar(f), pasoCorrer(f)
	for nombre, parte in pose do
		for eje, valor in parte do
			parte[eje] = mezclar(valor, correr[nombre][eje], c)
		end
	end
	return pose
end

function Poses.nuevoEstado()
	local function resorte()
		return { x = 0, v = 0 }
	end
	return {
		fase = 0,
		rapidez = resorte(),
		carrera = resorte(),
		peso = resorte(),
		agachado = resorte(),
		aire = resorte(),
		sube = { x = 0.5, v = 0 },
		golpe = resorte(),
		enAire = false,
		tiempoAire = 0,
		caida = 0,
		giro = resorte(),
		reversa = false,
	}
end

-- Resorte sin rebote (críticamente amortiguado): arranca y frena suave, aunque la meta cambie de golpe.
local function seguir(r, meta, dt, rigidez)
	local x = r.x - meta
	local temp = (r.v + rigidez * x) * dt
	local decae = math.exp(-rigidez * dt)
	r.v = (r.v - rigidez * temp) * decae
	r.x = meta + (x + temp) * decae
	return r.x
end

local function limitar(valor)
	return math.clamp(valor, 0, 1)
end

-- entrada: { velocidad, velocidadY, enAire, agachado, tiempo, direccion }
-- direccion: grados entre hacia donde mira y hacia donde se mueve (positivo = izquierda).
-- Devuelve { NombreDeArticulacion = { x, y, z, subir, lado } }
function Poses.calcular(e, entrada, dt)
	local v = math.max(0, seguir(e.rapidez, entrada.velocidad, dt, 18))

	-- Un escalón o bordillo no cuenta como salto: caer solo cuenta tras un instante.
	e.tiempoAire = entrada.enAire and e.tiempoAire + dt or 0
	local enAire = entrada.enAire and (entrada.velocidadY > 5 or e.tiempoAire > 0.1)

	if enAire then
		e.caida = math.min(e.caida, entrada.velocidadY)
	elseif e.enAire then
		-- Aterrizaje: el impulso es proporcional a la velocidad de la caída y entra progresivo.
		e.golpe.v += limitar(-e.caida / 50) * 12 * math.exp(1)
		e.caida = 0
	end
	e.enAire = enAire

	-- Transiciones suaves entre estados.
	local avance = math.clamp((v - Poses.VELOCIDAD.caminar) / (Poses.VELOCIDAD.correr - Poses.VELOCIDAD.caminar), 0, 1)
	local c = limitar(seguir(e.carrera, avance, dt, 11))
	local p = limitar(seguir(e.peso, limitar(v / Poses.VELOCIDAD.agachado), dt, 16))
	local a = limitar(seguir(e.agachado, entrada.agachado and 1 or 0, dt, 13))
	local j = limitar(seguir(e.aire, enAire and 1 or 0, dt, 18))
	local sube = limitar(seguir(e.sube, limitar(entrada.velocidadY / 30 + 0.5), dt, 14))
	local impacto = limitar(seguir(e.golpe, 0, dt, 12))
	local zancada = mezclar(mezclar(ZANCADA.caminar, ZANCADA.correr, c), ZANCADA.agachado, a)
	-- De lado, las piernas giran hacia donde va; de espaldas, el paso va al revés.
	local direccion = if v > 0.5 then entrada.direccion or 0 else 0
	local limite = if e.reversa then 80 else 100 -- margen para que no parpadee
	e.reversa = math.abs(direccion) > limite
	if e.reversa then
		direccion -= math.sign(direccion) * 180
	end
	local giroPiernas = seguir(e.giro, math.clamp(direccion, -70, 70), dt, 12)
	local sentido = if e.reversa then -1 else 1
	e.fase = (e.fase + sentido * v / zancada * math.pi * 2 * dt) % (math.pi * 2)

	local seno, coseno = math.sin(e.fase), math.cos(e.fase)
	local pierna = mezclar(mezclar(PIERNA.caminar, PIERNA.correr, c), PIERNA.agachado, a) * p
	local brazo = mezclar(mezclar(BRAZO.caminar, BRAZO.correr, c), BRAZO.agachado, a) * p
	local respira = math.sin(entrada.tiempo * 2) * (1 - p)
	local golpe = impacto * (1 - j)

	-- Suelo: caminar/correr + agacharse + amortiguar el aterrizaje.
	local caderaI = seno * pierna + 62 * a + 38 * golpe
	local caderaD = -seno * pierna + 62 * a + 38 * golpe
	local rodillaI = -(5 * p + math.max(0, coseno) * pierna * 1.4) - 108 * a - 76 * golpe
	local rodillaD = -(5 * p + math.max(0, -coseno) * pierna * 1.4) - 108 * a - 76 * golpe
	local tronco = -mezclar(INCLINACION.caminar, INCLINACION.correr, c) * p * (1 - a) - 28 * a - 18 * golpe + respira * 1.5
	local hombroI, hombroD = -seno * brazo + 28 * a, seno * brazo + 28 * a
	local hombroZ = 5 + respira
	local codo = mezclar(10 + mezclar(10, 70, c) * p, 55, a)

	-- Estilo "de calle". q = quieto, w = en movimiento de pie, s = agachado y quieto.
	local de_pie = 1 - a
	local q, w, s = (1 - p) * de_pie, p * de_pie, (1 - p) * a
	local t = entrada.tiempo
	local peso_lado = math.sin(t * 0.9) -- reposo: cambia el peso de una pierna a otra
	local mirar = math.sin(math.clamp(math.sin(t * 0.7) * 1.8, -1, 1) * math.pi / 2) -- mira a un lado y a otro
	local ritmo = math.sin(t * 3.2)

	-- Agachado y quieto: una rodilla casi en el suelo, la otra adelante.
	caderaI = mezclar(caderaI, 82, s)
	rodillaI = mezclar(rodillaI, -102, s)
	caderaD = mezclar(caderaD, 12, s)
	rodillaD = mezclar(rodillaD, -104, s)
	-- Reposo: la pierna sin peso queda floja.
	local flojaI, flojaD = math.max(0, peso_lado) * q, math.max(0, -peso_lado) * q
	caderaI, rodillaI = caderaI + 10 * flojaI, rodillaI - 18 * flojaI
	caderaD, rodillaD = caderaD + 10 * flojaD, rodillaD - 18 * flojaD

	-- Bajar la cadera lo justo para que el pie de apoyo siga en el suelo.
	local function altura(cadera, rodilla)
		return MUSLO * math.cos(math.rad(cadera)) + ESPINILLA * math.cos(math.rad(cadera + rodilla))
	end
	local bajar = (MUSLO + ESPINILLA - math.max(altura(caderaI, rodillaI), altura(caderaD, rodillaD))) * (1 - j)
	local rebote = math.abs(seno) * mezclar(0.14, 0.1, c) * w
	local tobilloI, tobilloD = -(caderaI + rodillaI) * a, -(caderaD + rodillaD) * a
	tobilloD = mezclar(tobilloD, 55, s)

	-- Hombros y cadera giran al contrario; la cabeza se mantiene al frente.
	local giro = seno * mezclar(13, 18, c) * w
	local vaiven = coseno * w * (1 - c) -- balanceo lateral al caminar

	-- Un brazo suelto y amplio, el otro más corto y pegado.
	hombroI = hombroI * mezclar(1, 0.6, (1 - c) * de_pie)
	hombroD = hombroD * mezclar(1, 1.3, (1 - c) * de_pie)
	local hombroIz = -(hombroZ + 8 * w + 3 * q)
	local hombroDz = hombroZ + 14 * w + 3 * q
	local codoI = codo + 8 * q + 20 * w * (1 - c)
	local codoD = codo - 4 * w * (1 - c) + 14 * c * w

	-- Agachado: brazo apoyado en la rodilla y la otra mano baja.
	hombroI, codoI = mezclar(hombroI, 62, s), mezclar(codoI, 48, s)
	hombroD, codoD = mezclar(hombroD, 12, s), mezclar(codoD, 30, s)

	-- Aire: salto quieto con un puño arriba; corriendo, zancada larga.
	local function aire(suelo, subiendo, cayendo, corriendoSube, corriendoCae)
		local quieto = mezclar(cayendo, subiendo, sube)
		if corriendoSube then
			quieto = mezclar(quieto, mezclar(corriendoCae, corriendoSube, sube), c)
		end
		return mezclar(suelo, quieto, j)
	end

	local function art(x, z, y, subir, lado)
		return { x = x, z = z or 0, y = y or 0, subir = subir or 0, lado = lado or 0 }
	end

	local pose = {
		Root = art(
			0,
			-vaiven * 4 - peso_lado * 3 * q,
			aire(-giro * 0.5 + 12 * q, 18, 8, 0, 0),
			-bajar - rebote + ritmo * 0.025 * q,
			(vaiven * 0.16 + peso_lado * 0.16 * q) * (1 - j)
		),
		Waist = art(
			aire(tronco - 6 * c * w + 4 * q, -14, 8, -20, -6),
			vaiven * 9 + peso_lado * 5 * q,
			aire(giro * 1.5 - 8 * q + mirar * 14 * s, -20, -8, 14, 6)
		),
		Neck = art(
			(respira - tronco * 0.6) * (1 - j) + math.abs(seno) * 7 * w * (1 - c) - 7 * q,
			-vaiven * 8 - peso_lado * 4 * q,
			aire(-giro + mirar * 32 * q + mirar * 34 * s, 6, 0, -8, -4)
		),
		LeftHip = art(aire(caderaI, 78, 25, 75, 45), aire(-4 * q - 5 * w * (1 - c) - 10 * a, -8, -10, 0, -6)),
		RightHip = art(aire(caderaD, 18, -10, -35, 10), aire(4 * q + 5 * w * (1 - c) + 10 * a, 10, 12, 0, 6)),
		LeftKnee = art(aire(rodillaI, -118, -35, -55, -40)),
		RightKnee = art(aire(rodillaD, -75, -20, -105, -55)),
		LeftAnkle = art(aire(tobilloI, -20, 0)),
		RightAnkle = art(aire(tobilloD, -30, 0)),
		LeftShoulder = art(aire(hombroI, 165, 40, -55, 20), aire(hombroIz, -16, -70, -18, -45)),
		RightShoulder = art(aire(hombroD, -30, 30, 105, 60), aire(hombroDz, 38, 70, 18, 45)),
		LeftElbow = art(aire(codoI, 20, 30, 40, 30)),
		RightElbow = art(aire(codoD, 85, 30, 75, 40)),
		LeftWrist = art(8 * w),
		RightWrist = art(ritmo * 12 * q + 8 * w),
	}

	local mezcla = w * (1 - j) * (1 - golpe)
	for nombre, meta in paso(e.fase, c) do
		local parte = pose[nombre]
		for eje, valor in meta do
			parte[eje] = mezclar(parte[eje], valor, mezcla)
		end
	end
	-- La cadera sigue a la dirección y el torso se queda mirando al frente.
	local enSuelo = 1 - j
	pose.Root.y += giroPiernas * enSuelo
	pose.Waist.y -= giroPiernas * enSuelo
	return pose
end

return Poses
