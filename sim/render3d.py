#!/usr/bin/env python3
"""Imágenes 3D del juego (mapa + src/) sin abrir Roblox Studio, con r-object.

r-object es un programa aparte (GPL): https://github.com/Anime-Vanguards/r-object
Se busca en la variable R_OBJECT o en el PATH.
"""
import argparse, json, os, pathlib, shutil, subprocess, sys

RAIZ = pathlib.Path(__file__).resolve().parents[1]
VISTAS = RAIZ / "sim" / "camaras.json"


def correr(orden, **kw):
    subprocess.run([str(x) for x in orden], check=True, cwd=RAIZ, **kw)


def armar_lugar():
    """El mismo lugar que arma el workflow de Studio: mapa + scripts."""
    src, lugar = RAIZ / "build" / "src.rbxlx", RAIZ / "build" / "juego.rbxl"
    correr([sys.executable, "tools/place.py", "build", src])
    correr(["cargo", "run", "-q", "--release", "--locked", "--manifest-path", "tools/rbxl-build/Cargo.toml",
            "--", "assets/mapa.rbxl", src, lugar])
    return lugar


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("vistas", nargs="*", help="nombres de sim/camaras.json (por defecto, todas)")
    p.add_argument("--lugar", help="usar este .rbxl en vez de armarlo")
    p.add_argument("--salida", default="build/render3d")
    p.add_argument("--tamano", default="1280x720")
    p.add_argument("--sin-red", action="store_true", help="no descargar mallas ni texturas de Roblox")
    a = p.parse_args()

    programa = os.environ.get("R_OBJECT") or shutil.which("r-object")
    if not programa:
        sys.exit("Falta r-object: instálalo (ver sim/README.md) o pon su ruta en la variable R_OBJECT.")
    camaras = json.loads(VISTAS.read_text(encoding="utf-8"))
    nombres = a.vistas or list(camaras)
    faltan = [n for n in nombres if n not in camaras]
    if faltan:
        sys.exit(f"No existe la vista {faltan[0]!r}. Hay: {', '.join(camaras)}")

    lugar = pathlib.Path(a.lugar).resolve() if a.lugar else armar_lugar()
    salida = (RAIZ / a.salida).resolve()
    orden = [programa, "render", lugar, "--camera",
             json.dumps([{"mode": "lookAt", **camaras[n]} for n in nombres]),
             "--size", a.tamano, "--no-service", "--no-billboards", "--out", salida]
    if a.sin_red:
        orden.append("--offline")
    with open(RAIZ / "build" / "render3d.log", "w") as registro:  # r-object avisa de cada recurso que falta
        try:
            correr(orden, stdout=registro, stderr=registro)
        except subprocess.CalledProcessError:
            sys.exit("r-object falló; mira build/render3d.log")

    # r-object numera las imágenes: camera1.png... (o render.png si es una sola).
    for i, nombre in enumerate(nombres, 1):
        hecha = salida / (f"camera{i}.png" if len(nombres) > 1 else "render.png")
        if not hecha.exists() and len(nombres) == 1:
            hecha = salida / "camera1.png"
        hecha.replace(salida / f"{nombre}.png")
        print(salida / f"{nombre}.png")


if __name__ == "__main__":
    main()
