# Proyecto-RBX-ciudad-
El nombre actual es indefinido, no hay nombres.

## Estructura

| Ruta | Contenido |
|---|---|
| `src/` | El lugar de Roblox extraído: un directorio por instancia (`instance.json` + `.luau`). Es la fuente de verdad. |
| `tools/place.py` | Extraer (`export`), reconstruir (`build`) y comprobar (`verify`) el lugar. |
| `tools/rbxl-convert/` | Convierte un `.rbxl` binario a `.rbxlx` (Rust). |
| `sim/` | Simulador de servidor y clientes (ver `sim/README.md`). |
| `tests/luau/` | Pruebas unitarias. |
| `.github/workflows/` | CI: construir el lugar y ejecutar pruebas y simulación. |

## Comandos

```bash
python3 tools/place.py build build/place.rbxlx        # generar el lugar para Roblox Studio
python3 tools/place.py export MiLugar.rbxlx           # extraer sobre src/ un lugar guardado en Studio
python3 tools/place.py verify MiLugar.rbxlx           # comprobar que src/ lo reproduce exactamente
cargo run --manifest-path tools/rbxl-convert/Cargo.toml -- MiLugar.rbxl MiLugar.rbxlx
python3 sim/run.py                                    # simulación
luau tests/luau/run-example-tests.luau                # pruebas
```

`export` no borra las carpetas de instancias eliminadas: revisa `git status` después de extraer.
Para empezar desde un lugar propio, borra `src/` antes de extraerlo.
