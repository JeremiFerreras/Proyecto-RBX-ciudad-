# Proyecto-RBX-ciudad-
El nombre actual es indefinido, no hay nombres.

## Estructura

| Ruta | Contenido |
|---|---|
| `assets/mapa.rbxl` | El mapa, en binario. Se edita en Studio y se sube el archivo nuevo. |
| `src/` | Los scripts (y lo que necesiten): un directorio por instancia (`instance.json` + `.luau`). |
| `tools/rbxl-build/` | Junta el mapa y `src/` en un `.rbxl` binario (Rust). |
| `tools/place.py` | Empaqueta `src/` como XML (`build`); también `export` y `verify`. |
| `tools/rbxl-convert/` | Convierte un `.rbxl` binario a `.rbxlx` (Rust). |
| `sim/` | Simulador de servidor y clientes (ver `sim/README.md`). |
| `tests/luau/` | Pruebas unitarias. |
| `.github/workflows/` | CI: construir el lugar y ejecutar pruebas y simulación. |

## Lugares con interior

Concesionario, comisaría (con celdas), armería, café de la esquina y almacén del puerto. Sus puertas,
muebles y letreros están en el mapa, en `Workspace.Interiores`; `src/ServerScriptService/Puertas/` abre
las puertas (tecla E) y escribe los letreros. Para añadir una puerta basta copiar un modelo `Puerta`
(`Tirador`, y hojas `HojaA…`/`HojaB…` con su `Bisagra`).

## Escalada y estamina

Corriendo o saltando contra un muro: hasta 11 studs sube solo (corriendo, mucho más rápido); hasta 15 te cuelgas y subes pulsando
repetidamente la tecla de *Configuración → Controles* (Espacio de fábrica); **C** suelta. Con cornisas o
salientes se puede llegar más alto, de uno en uno. Las paredes lisas más altas, las invisibles y lo de
dentro de los locales no se trepan. Para proteger una zona, pon el atributo `NoEscalar` (verdadero) en la
pieza o en el modelo, en Studio.

Las alturas están en `src/ReplicatedStorage/Escalada/` y los costes de estamina en
`src/ReplicatedStorage/Reglas/`.

## Puntos de aparición

Diez, repartidos por la ciudad, en `Workspace.Apariciones` del mapa. Roblox elige entre ellos; para
mover o añadir uno basta editarlo en Studio.

## Generar el lugar

GitHub lo hace solo al subir cambios: el workflow **Build Roblox Studio place** deja `place.rbxl` como
artefacto de la ejecución. En local:

```bash
python3 tools/place.py build build/src.rbxlx
cargo run --release --manifest-path tools/rbxl-build/Cargo.toml -- assets/mapa.rbxl build/src.rbxlx build/place.rbxl
```

Cómo se juntan:

- Lo que está en `src/` y no en el mapa se añade.
- Un script que está en los dos toma el contenido de `src/`.
- Todo lo demás, incluidas las propiedades de los servicios, queda como en el mapa.
- Un script que solo está en el mapa se conserva y el build avisa. Si borras un script de `src/`, bórralo
  también del mapa en caso de que lo hayas subido con él.

**No extraigas el mapa completo sobre `src/`**: son unas 39 mil instancias, una carpeta por cada una.

## Pruebas

```bash
python3 sim/run.py                          # simulación (solo scripts; no carga el mapa)
luau tests/luau/run-example-tests.luau      # pruebas unitarias
```
