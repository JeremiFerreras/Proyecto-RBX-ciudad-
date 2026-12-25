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

## Imágenes 3D

`sim/render3d.py` arma el lugar (mapa + `src/`) y lo dibuja en 3D sin Studio, con
[r-object](https://github.com/Anime-Vanguards/r-object) (programa aparte, GPL; aquí no se copia su código).

```bash
cargo install --locked --git https://github.com/Anime-Vanguards/r-object --rev 91d05d7b480ce58b10ba03ec75a18c53a8f36b30 --bin r-object r-object
python3 sim/render3d.py            # todas las vistas de sim/camaras.json, en build/render3d/
python3 sim/render3d.py calle      # solo una
```

Necesita Python 3, Rust y una GPU con Vulkan, Direct3D 12 o Metal (en Linux sin GPU sirve
`mesa-vulkan-drivers`). En GitHub lo hace solo el job **render-3d** del workflow **Simulate game**, que deja las
imágenes como artefacto descargable.

Dibuja el lugar guardado: no ejecuta los scripts, así que no salen personajes ni interfaz, y la hora
del día es la del mapa. El terreno (Terrain) guardado en el archivo no se dibuja.
