-- Escalada: qué se puede trepar, cómo avanza la subida y la pose del cuerpo.
-- Sin servicios de Roblox (el rayo se le pasa desde fuera), para probarlo fuera de Studio.
local Escalada = {}

local V = if Vector3 then Vector3.new else (vector :: any).create

-- Alturas en studs, medidas desde el suelo donde está el personaje.
Escalada.MINIMO = 4 -- más bajo se sube saltando
Escalada.AUTO = 11 -- hasta aquí sube solo
Escalada.PELEA = 15 -- hasta aquí se cuelga y pelea la subida; más alto y liso, no se puede
Escalada.SIGUIENTE = 6 -- salto máximo de un saliente al siguiente

Escalada.PASO_PARED = 0.125 -- avance por pulsación al subir arriba (8 pulsaciones)
Escalada.PASO_SALIENTE = 0.22 -- al pasar de saliente en saliente (5 pulsaciones)
Escalada.INTERVALO = 0.1 -- pulsaciones más seguidas no cuentan
Escalada.RESBALA = 0.22 -- avance que se pierde por segundo si dejas de pulsar

local FONDO = 4 -- alcance de los rayos hacia la pared
local DE_PIE = 0.9 -- cuánto hay que entrar desde el borde para quedar de pie

local ARRIBA, ABAJO = V(0, 1, 0), V(0, -1, 0)

-- Busca el borde agarrable más bajo delante de `origen`.
--   rayo(desde, direccion) -> { Position, Normal, prohibido } o nil
--   frente: dirección horizontal hacia la pared (unitaria)
--   base: altura desde la que se mide; desde/hasta: rango de alturas sobre `base`
-- Devuelve { alto, punto, normal, cabe } o nil. `cabe`: arriba hay sitio para ponerse de pie.
function Escalada.buscar(rayo, origen, frente, base, desde, hasta)
	local function adelante(y)
		local golpe = rayo(V(origen.X, y, origen.Z), frente * FONDO)
		if not golpe then
			return math.huge, nil
		end
		local d = golpe.Position - V(origen.X, y, origen.Z)
		return d.X * frente.X + d.Z * frente.Z, golpe
	end

	local y = base + math.max(0.4, desde - 1)
	local dist, golpe = adelante(y)
	while y <= base + hasta + 0.2 do
		local distArriba, golpeArriba = adelante(y + 0.4)
		-- Más arriba la pared se hunde o se acaba: aquí hay un borde.
		if golpe and distArriba > dist + 0.35 and math.abs(golpe.Normal.Y) < 0.2 and not golpe.prohibido then
			local n = golpe.Normal
			local largo = math.sqrt(n.X * n.X + n.Z * n.Z)
			local normal = V(n.X / largo, 0, n.Z / largo)
			local lado = V(-normal.Z, 0, normal.X)
			local cara = golpe.Position

			local function techo(fondo, costado)
				local p = cara - normal * fondo + lado * costado
				local g = rayo(V(p.X, y + 0.9, p.Z), ABAJO * 1.4)
				return g and not g.prohibido and g.Normal.Y > 0.8 and g.Position.Y or nil
			end

			local alto = techo(0.15, 0)
			if alto and alto - base >= desde and alto - base <= hasta then
				-- Las dos manos necesitan borde: así no se trepa a un poste.
				local i, d = techo(0.15, -0.7), techo(0.15, 0.7)
				if i and d and math.abs(i - alto) < 0.3 and math.abs(d - alto) < 0.3 then
					local atras = techo(DE_PIE - 0.2, 0)
					local pie = cara - normal * DE_PIE
					local cabe = atras ~= nil
						and math.abs(atras - alto) < 0.35
						and rayo(V(pie.X, alto + 0.2, pie.Z), ARRIBA * 4.8) == nil
						and adelante(alto + 1.5) > dist + DE_PIE
					return { alto = alto, punto = V(cara.X, alto, cara.Z), normal = normal, cabe = cabe }
				end
			end
		end
		y += 0.4
		dist, golpe = distArriba, golpeArriba
	end
	return nil
end

-- El siguiente saliente por encima del que se está agarrado.
function Escalada.siguiente(rayo, agarre)
	local origen = agarre.punto + agarre.normal * 1.3
	return Escalada.buscar(rayo, origen, agarre.normal * -1, agarre.alto, 1.5, Escalada.SIGUIENTE)
end

-- "auto", "pelea" o nil (no se puede).
function Escalada.tipo(rayo, agarre, base)
	local altura = agarre.alto - base
	if agarre.cabe then
		return if altura <= Escalada.AUTO then "auto" else "pelea"
	end
	-- Un saliente sin sitio para quedarse solo vale si la cadena acaba en un sitio donde ponerse.
	local actual = agarre
	for _ = 1, 8 do
		actual = Escalada.siguiente(rayo, actual)
		if not actual then
			return nil
		elseif actual.cabe then
			return "pelea"
		end
	end
	return nil
end

-- Avance de la pelea ---------------------------------------------------------------

function Escalada.nuevaPelea(paso)
	return { avance = 0, paso = paso, quieto = 0, desdePulso = 9 }
end

function Escalada.pulsar(pelea): boolean
	if pelea.desdePulso < Escalada.INTERVALO then
		return false
	end
	pelea.desdePulso, pelea.quieto = 0, 0
	pelea.avance = math.min(1, pelea.avance + pelea.paso)
	return true
end

function Escalada.pasar(pelea, dt)
	pelea.desdePulso += dt
	pelea.quieto += dt
	if pelea.quieto > 0.3 and pelea.avance < 1 then
		pelea.avance = math.max(0, pelea.avance - Escalada.RESBALA * dt)
	end
end

-- Recorrido del cuerpo ---------------------------------------------------------------

Escalada.COLGADO = -2.2 -- altura de la raíz respecto al borde, colgado
Escalada.ASOMADO = -0.8 -- con el pecho sobre el borde
local PARED = 0.85 -- distancia de la raíz a la pared

local function suave(t)
	return t * t * (3 - 2 * t)
end

-- Colgado (avance 0) hasta asomado (avance 1).
function Escalada.colgado(agarre, avance)
	local p = agarre.punto + agarre.normal * PARED
	return V(p.X, agarre.alto + Escalada.COLGADO + (Escalada.ASOMADO - Escalada.COLGADO) * suave(avance), p.Z)
end

-- Del pecho en el borde a de pie encima (t de 0 a 1). `pies`: distancia de la raíz a los pies.
function Escalada.encima(agarre, t, pies)
	local a = Escalada.colgado(agarre, 1)
	-- Curva: primero sube pegado a la pared y al final entra, sin pararse por el camino.
	local b = a + V(0, 2.4, 0)
	local c = agarre.punto + agarre.normal * 0.2 + V(0, pies + 0.4, 0)
	local d = agarre.punto - agarre.normal * DE_PIE + V(0, pies + 0.05, 0)
	local u = suave(t)
	local r = 1 - u
	return a * (r * r * r) + b * (3 * r * r * u) + c * (3 * r * u * u) + d * (u * u * u)
end

-- Pose -----------------------------------------------------------------------------

-- Medidas del R15 estándar.
local BRAZO, ANTEBRAZO = 0.73, 1.0 -- hombro-codo y codo-mano
local HOMBRO = 0.76 -- altura del hombro sobre la raíz

-- Brazo en el plano vertical: devuelve ángulos (grados) de hombro y codo para que la mano
-- llegue a (delante, arriba) respecto al hombro. 0 = brazo colgando, 90 = al frente.
function Escalada.brazo(delante, arriba)
	local d = math.clamp(math.sqrt(delante * delante + arriba * arriba), 0.25, BRAZO + ANTEBRAZO - 0.01)
	local hacia = math.atan2(delante, -arriba)
	local abre = math.acos(math.clamp((BRAZO ^ 2 + d * d - ANTEBRAZO ^ 2) / (2 * BRAZO * d), -1, 1))
	local codo = math.pi - math.acos(math.clamp((BRAZO ^ 2 + ANTEBRAZO ^ 2 - d * d) / (2 * BRAZO * ANTEBRAZO), -1, 1))
	return math.deg(hacia - abre), math.deg(codo)
end

local function art(x, z, y)
	return { x = x, z = z or 0, y = y or 0, subir = 0, lado = 0 }
end

local function mezclar(a, b, t)
	return a + (b - a) * math.clamp(t, 0, 1)
end

-- rel: altura de la raíz respecto al borde. golpe: 0..1 tirón de la pulsación. lado: 1 o -1.
-- tiempo: segundos, para que colgado no quede tieso.
function Escalada.pose(rel, golpe, lado, tiempo)
	tiempo = tiempo or 0
	local subida = math.clamp((rel - Escalada.ASOMADO) / 1.8, 0, 1) -- la rodilla llega arriba
	local final = math.clamp((rel - 1.2) / 1.7, 0, 1) -- ponerse de pie
	local avance = math.clamp((rel - Escalada.COLGADO) / (Escalada.ASOMADO - Escalada.COLGADO), 0, 1)

	local inclina = mezclar(mezclar(-4, 16, avance), 40, subida)
	inclina = mezclar(inclina, 8, final)

	-- Al inclinarse el torso el hombro avanza y baja: se descuenta para no meter las manos en la pared.
	local angulo = math.rad(inclina)
	local delante = PARED + 0.05 - HOMBRO * math.sin(angulo)
	local arriba = -rel - HOMBRO * math.cos(angulo)
	-- En cada tirón una mano se despega, sube un poco y vuelve a agarrar.
	local function mano(suya)
		local suelta = if suya then golpe * (1 - subida) else 0
		local hombro, codo = Escalada.brazo(delante - 0.3 * suelta, arriba + 0.45 * suelta)
		hombro += inclina -- el ángulo es respecto al torso, que está inclinado
		return mezclar(hombro, 8, final), mezclar(codo, 12, final)
	end
	local hombroI, codoI = mano(lado < 0)
	local hombroD, codoD = mano(lado > 0)

	-- Colgado, las piernas se mecen un poco.
	local colgando = (1 - avance * 0.7) * (1 - subida)
	local mece = math.sin(tiempo * 2.3) * 6 * colgando
	local ladeo = (lado * golpe * 7 + math.sin(tiempo * 1.4) * 2 * colgando) * (1 - final)

	local pataI = if lado < 0 then golpe else 0
	local pataD = if lado > 0 then golpe else 0
	local caderaI = mezclar(mezclar(28 + mece + 45 * pataI, 15, subida), 2, final)
	local rodillaI = mezclar(mezclar(-55 - 50 * pataI, -35, subida), -4, final)
	local caderaD = mezclar(mezclar(48 - mece + 45 * pataD, 105, subida), 2, final)
	local rodillaD = mezclar(mezclar(-85 - 40 * pataD, -120, subida), -4, final)

	return {
		Root = art(0, ladeo * 0.5),
		Waist = art(-inclina, ladeo, ladeo * 1.2),
		Neck = art(mezclar(mezclar(22, 5, subida), 0, final)),
		LeftHip = art(caderaI, -6),
		RightHip = art(caderaD, 6),
		LeftKnee = art(rodillaI),
		RightKnee = art(rodillaD),
		LeftAnkle = art(mezclar(12, 0, final)),
		RightAnkle = art(mezclar(12, 0, final)),
		LeftShoulder = art(hombroI, -mezclar(8, 6, final)),
		RightShoulder = art(hombroD, mezclar(8, 6, final)),
		LeftElbow = art(codoI),
		RightElbow = art(codoD),
		LeftWrist = art(mezclar(15, 0, final)),
		RightWrist = art(mezclar(15, 0, final)),
	}
end

return Escalada
