local E = require("../../src/ReplicatedStorage/Escalada")
local V = (vector :: any).create

-- Mundo de cajas: cada una { min, max, prohibido }.
local function mundo(cajas)
	return function(o, d)
		local mejor, normal, prohibido = 2, nil, nil
		for _, c in cajas do
			local entra, sale, eje = -math.huge, math.huge, nil
			for _, k in { "x", "y", "z" } do
				local de, dir, a, b = (o :: any)[k], (d :: any)[k], (c.min :: any)[k], (c.max :: any)[k]
				if dir == 0 then
					if de < a or de > b then
						entra = math.huge
					end
				else
					local t1, t2 = (a - de) / dir, (b - de) / dir
					if t1 > t2 then
						t1, t2 = t2, t1
					end
					if t1 > entra then
						entra, eje = t1, k
					end
					sale = math.min(sale, t2)
				end
			end
			-- Como en Roblox, un rayo que nace dentro de una pieza no la ve.
			if eje and entra >= 0 and entra <= sale and entra <= 1 and entra < mejor then
				local s = -math.sign((d :: any)[eje])
				mejor, prohibido = entra, c.prohibido
				normal = V(if eje == "x" then s else 0, if eje == "y" then s else 0, if eje == "z" then s else 0)
			end
		end
		if not normal then
			return nil
		end
		return { Position = o + d * mejor, Normal = normal, prohibido = prohibido }
	end
end

local function caja(x0, x1, y0, y1, z0, z1, prohibido)
	return { min = V(x0, y0, z0 or -8), max = V(x1, y1, z1 or 8), prohibido = prohibido }
end
local suelo = caja(-50, 50, -2, 0, -50, 50)

local function mirar(cajas)
	local rayo = mundo(cajas)
	local a = E.buscar(rayo, V(-1.5, 3, 0), V(1, 0, 0), 0, E.MINIMO, E.PELEA)
	return a and E.tipo(rayo, a, 0), a, rayo
end

local t, a = mirar({ suelo, caja(0, 6, 0, 8.5) })
assert(t == "auto" and math.abs(a.alto - 8.5) < 0.05, "muro bajo: sube solo")
assert(mirar({ suelo, caja(0, 6, 0, 10.8) }) == "auto", "hasta 11 sube solo")
t, a = mirar({ suelo, caja(0, 6, 0, 12.5) })
assert(t == "pelea" and a.cabe, "muro grande: pelea")
assert(not mirar({ suelo, caja(0, 6, 0, 16) }), "muro liso muy alto: no")
assert(not mirar({ suelo, caja(0, 6, 0, 3) }), "muro muy bajo: se salta")
assert(not mirar({ suelo, caja(0, 0.6, 0, 10, -0.3, 0.3) }), "un poste no se trepa")
assert(not mirar({ suelo, caja(0, 6, 0, 8.5, -8, 8, true) }), "marcado como no escalar")

-- Fachada lisa de 17 con dos cornisas: se sube de una en una.
local fachada = { suelo, caja(0, 6, 0, 17), caja(-0.8, 0, 7.5, 8), caja(-0.8, 0, 12, 12.5) }
local rayo
t, a, rayo = mirar(fachada)
assert(t == "pelea" and math.abs(a.alto - 8) < 0.05 and not a.cabe, "primera cornisa")
local b = E.siguiente(rayo, a)
assert(b and math.abs(b.alto - 12.5) < 0.05 and not b.cabe, "segunda cornisa")
local c = E.siguiente(rayo, b)
assert(c and math.abs(c.alto - 17) < 0.05 and c.cabe, "azotea")
-- Una cornisa suelta en una pared altísima no lleva a ningún sitio.
assert(not mirar({ suelo, caja(0, 6, 0, 40), caja(-0.8, 0, 7.5, 8) }), "cornisa sin salida")
assert(not mirar({ suelo, caja(0, 6, 0, 40), caja(-0.8, 0, 7.5, 8), caja(-0.8, 0, 12, 12.5) }), "cadena sin salida")
print("PASS: qué se puede trepar")

local p = E.nuevaPelea(E.PASO_PARED)
for _ = 1, 3 do
	assert(E.pulsar(p))
	assert(not E.pulsar(p), "dos pulsaciones a la vez cuentan una")
	E.pasar(p, 0.15)
end
assert(p.avance == 1, "tres pulsaciones suben")
p = E.nuevaPelea(E.PASO_PARED)
E.pulsar(p)
for _ = 1, 60 do
	E.pasar(p, 1 / 60)
end
assert(p.avance < E.PASO_PARED, "si paras, resbala")
print("PASS: pulsaciones")

-- La mano llega donde se pide.
for _, meta in { { 0.9, 1.4 }, { 1.2, 0.2 }, { 0.9, -0.6 }, { 0.4, 1.5 } } do
	local h, codo = E.brazo(meta[1], meta[2])
	local x = 0.73 * math.sin(math.rad(h)) + 1.0 * math.sin(math.rad(h + codo))
	local y = -0.73 * math.cos(math.rad(h)) - 1.0 * math.cos(math.rad(h + codo))
	assert(math.abs(x - meta[1]) < 0.05 and math.abs(y - meta[2]) < 0.05, "mano")
end
for rel = -3, 3, 0.1 do
	for _, parte in E.pose(rel, 0.5, 1) do
		for _, v in parte do
			assert(v == v and math.abs(v) < 200)
		end
	end
end
local fin = E.encima(c, 1, 3)
assert(fin.y > c.alto + 3 and fin.x > 0, "termina de pie arriba")
print("PASS: recorrido y pose")

-- Subir al borde no se frena a la mitad.
local antes = E.encima(c, 0.2, 3)
for t = 0.25, 0.8, 0.05 do
	local ahora = E.encima(c, t, 3)
	local d = ahora - antes
	assert(math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z) > 0.1, "se detiene a media subida")
	antes = ahora
end
print("PASS: subida continua")
