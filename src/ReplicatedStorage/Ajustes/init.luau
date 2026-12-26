-- Opciones del menú de Configuración (sin APIs de Roblox, para probarlas fuera de Studio).
local Ajustes = {}

Ajustes.SECCIONES = {
	{ nombre = "Cámara", claves = { "sensibilidad", "fovDinamico", "balanceo", "sacudida", "hombroIzquierdo" } },
	{ nombre = "Controles", claves = { "correrAlternar", "agacharMantener", "teclaEscalar" } },
	{ nombre = "Sonido", claves = { "volPasos", "volAmbiente" } },
	{ nombre = "Pantalla", claves = { "hud", "barraCentral", "mira", "sombras" } },
}

-- Las de sí/no llevan "textos" = { texto si es falso, texto si es verdadero }.
local SI_NO = { "No", "Sí" }
Ajustes.OPCIONES = {
	sensibilidad = { texto = "Sensibilidad del ratón", defecto = 5, minimo = 1, maximo = 10 },
	fovDinamico = { texto = "Abrir la vista al correr", defecto = true, textos = SI_NO },
	balanceo = { texto = "Balanceo al caminar", defecto = true, textos = SI_NO },
	sacudida = { texto = "Sacudida al recibir daño", defecto = true, textos = SI_NO },
	hombroIzquierdo = { texto = "Hombro de la cámara (V)", defecto = false, textos = { "Derecho", "Izquierdo" } },
	correrAlternar = { texto = "Correr (Shift)", defecto = false, textos = { "Mantener", "Alternar" } },
	agacharMantener = { texto = "Agacharse (C)", defecto = false, textos = { "Alternar", "Mantener" } },
	teclaEscalar = { texto = "Tecla para trepar", defecto = "Space", lista = { "Space", "F", "R", "G" } },
	volPasos = { texto = "Pasos y saltos", defecto = 10, minimo = 0, maximo = 10 },
	volAmbiente = { texto = "Ambiente de la ciudad", defecto = 10, minimo = 0, maximo = 10 },
	hud = { texto = "Panel de vida y dinero", defecto = true, textos = SI_NO },
	barraCentral = { texto = "Barra de estamina del centro", defecto = true, textos = SI_NO },
	mira = { texto = "Punto de mira", defecto = true, textos = SI_NO },
	sombras = { texto = "Sombras (quitar si va lento)", defecto = true, textos = SI_NO },
}

-- Devuelve el valor si sirve para esa opción; si no, el de fábrica.
function Ajustes.corregir(clave, valor)
	local opcion = Ajustes.OPCIONES[clave]
	if not opcion then
		return nil
	end
	if type(valor) ~= type(opcion.defecto) or valor ~= valor then
		return opcion.defecto
	end
	if opcion.lista then
		return if table.find(opcion.lista, valor) then valor else opcion.defecto
	end
	if type(valor) == "number" then
		return math.clamp(math.floor(valor + 0.5), opcion.minimo, opcion.maximo)
	end
	return valor
end

-- Tabla completa y limpia a partir de cualquier cosa (datos guardados o del cliente).
function Ajustes.validar(datos)
	local limpio = {}
	for clave in Ajustes.OPCIONES do
		local valor
		if type(datos) == "table" then
			valor = datos[clave]
		end
		limpio[clave] = Ajustes.corregir(clave, valor)
	end
	return limpio
end

function Ajustes.leer(jugador, clave)
	return Ajustes.corregir(clave, jugador:GetAttribute("Aj_" .. clave))
end

return Ajustes
