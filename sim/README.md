# Simulador

Ejecuta los scripts de `src/` en la línea de comandos de Luau: un servidor y varios clientes, cada uno
con su propio árbol de instancias, a 60 Hz virtuales. No es el motor de Roblox; la prueba final es en Studio.

```bash
python3 sim/run.py                 # todos los escenarios; informe en build/sim/report/
python3 sim/run.py smoke           # uno
python3 sim/run.py --luau /ruta/a/luau --no-render
```

Requisitos: `luau` 0.748; para las imágenes, Pillow y `ffmpeg`.

## Qué scripts arrancan solos

- Servidor: `Script` dentro de `ServerScriptService`.
- Cliente: `LocalScript` dentro de `ReplicatedFirst`, y `Script` con `RunContext = Client` en
  `ReplicatedFirst` o `ReplicatedStorage`.
- Los scripts de `StarterPlayer`, `StarterGui` y `Workspace` **no** se ejecutan en el simulador.

## Escenarios

Un escenario es un archivo en `sim/scenarios/` con `run(sim)`. Funciones principales:
`sim:addPlayer(nombre, config)`, `sim:removePlayer(c)`, `sim:run(segundos)`,
`sim:waitUntil(segundos, condicion)`, `sim:check(nombre, ok, detalle)`, `sim:findGui(c, nombre)`,
`sim:tap(c, nombre)`, `sim:screenshot(c, etiqueta)`, `sim:record(nombre, c, segundos, fps)`.

Para observar módulos del juego: `Scenario.options` puede devolver `{ onModule = function(sim, world, name, module) end }`.

## Límites

La emulación cubre lo que usaba el juego del que salió (GUI 2D, remotos, input, sonidos, avatares).
Si falta una clase, propiedad o método, el simulador falla igual que ante un nombre mal escrito:
añadirlo en `sim/runtime/` solo si existe en Roblox (`sim/validate_api.py` lo contrasta con la API).
