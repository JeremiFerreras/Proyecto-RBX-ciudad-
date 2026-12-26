#!/usr/bin/env python3
"""Fotos 3D de cerca de los semáforos, con sus tres luces puestas donde las pondrá el juego.

El render no ejecuta scripts, así que las luces se añaden aquí al lugar (solo para la foto).
Usa los mismos valores que src/ReplicatedStorage/Semaforos. Requiere cargo y r-object (R_OBJECT).
"""
import json, os, pathlib, re, shutil, subprocess, sys
import xml.etree.ElementTree as ET

RAIZ = pathlib.Path(__file__).resolve().parents[1]
BUILD = RAIZ / "build"
COLORES = {"Rojo": (255, 40, 30), "Amarillo": (255, 190, 20), "Verde": (40, 255, 110)}
# Un semáforo grande y uno corto del mapa, vistos de frente, por detrás y de lado.
VISTAS = {
    "grande_frente": ([97.8, 52, 392], [97.8, 50, 358.6]),
    "grande_atras": ([97.8, 52, 325], [97.8, 50, 358.6]),
    "grande_lado": ([62, 60, 375], [92, 54, 358.6]),
    "corto_frente": ([-58.6, 60, -600], [-58.6, 59, -615.3]),
    "corto_atras": ([-58.6, 60, -630], [-58.6, 59, -615.3]),
    "corto_lado": ([-46, 62, -607], [-58.6, 59, -615.3]),
}


def correr(orden, **kw):
    subprocess.run([str(x) for x in orden], check=True, cwd=RAIZ, **kw)


def ajustes():
    texto = (RAIZ / "src/ReplicatedStorage/Semaforos/init.luau").read_text(encoding="utf-8")
    numero = lambda n: float(re.search(rf"Semaforos\.{n} = ([\d.]+)", texto).group(1))
    focos = {}
    for modelo, cuerpo in re.findall(r'\["([^"]+)"\] = \{(.*?)\n\t\},', texto, re.S):
        focos[modelo] = {c: [float(v) for v in xyz.split(",")]
                         for c, xyz in re.findall(r"(\w+) = \{([^}]*)\}", cuerpo)}
    diametros = {m: float(v) for m, v in re.findall(r'\["([^"]+)"\] = ([\d.]+),', texto)}
    return focos, diametros, numero("FONDO")


def semaforos(modelos):
    xml = BUILD / "mapa.rbxlx"
    correr(["cargo", "run", "-q", "--release", "--manifest-path", "tools/rbxl-convert/Cargo.toml",
            "--", "assets/mapa.rbxl", xml])
    for item in ET.parse(xml).getroot().iter("Item"):
        props = item.find("Properties")
        nombre = props.findtext('string[@name="Name"]') if props is not None else None
        if nombre in modelos:
            cf = props.find('CoordinateFrame[@name="CFrame"]')
            yield nombre, {e.tag: float(e.text) for e in cf}


def poner(padre, etiqueta, nombre, texto=None):
    e = ET.SubElement(padre, etiqueta, name=nombre)
    e.text = texto
    return e


def foco(workspace, i, color, centro, r, diametro, fondo):
    item = ET.SubElement(workspace, "Item", {"class": "Part", "referent": f"RBXFOCO{i}"})
    p = ET.SubElement(item, "Properties")
    poner(p, "string", "Name", f"Foco{i}")
    poner(p, "bool", "Anchored", "true")
    poner(p, "bool", "CanCollide", "false")
    poner(p, "token", "shape", "2")  # cilindro
    poner(p, "token", "Material", "288")  # neón
    rr, g, b = COLORES[color]
    poner(p, "Color3uint8", "Color3uint8", str((255 << 24) | (rr << 16) | (g << 8) | b))
    size = poner(p, "Vector3", "size")
    for eje, v in zip("XYZ", (fondo, diametro, diametro)):
        ET.SubElement(size, eje).text = str(v)
    cf = poner(p, "CoordinateFrame", "CFrame")
    # Igual que en el juego: girado 90° en Y para que el cilindro mire hacia delante.
    giro = [-r["R02"], r["R01"], r["R00"], -r["R12"], r["R11"], r["R10"], -r["R22"], r["R21"], r["R20"]]
    for k, v in zip("XYZ", centro):
        ET.SubElement(cf, k).text = str(v)
    for k, v in zip(("R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"), giro):
        ET.SubElement(cf, k).text = str(v)


def main():
    programa = os.environ.get("R_OBJECT") or shutil.which("r-object")
    BUILD.mkdir(exist_ok=True)
    src, lugar = BUILD / "src.rbxlx", BUILD / "semaforos.rbxl"
    correr([sys.executable, "tools/place.py", "build", src])
    focos, diametros, fondo = ajustes()
    arbol = ET.parse(src)
    workspace = next(i for i in arbol.getroot().findall("Item") if i.get("class") == "Workspace")
    n = 0
    for nombre, cf in semaforos(focos):
        for color, (x, y, z) in focos[nombre].items():
            centro = [cf[eje] + cf[f"R{f}0"] * x + cf[f"R{f}1"] * y + cf[f"R{f}2"] * z
                      for f, eje in enumerate("XYZ")]
            n += 1
            foco(workspace, n, color, centro, cf, diametros[nombre], fondo)
    arbol.write(src, encoding="utf-8", xml_declaration=True)
    print("luces añadidas:", n)
    correr(["cargo", "run", "-q", "--release", "--locked", "--manifest-path", "tools/rbxl-build/Cargo.toml",
            "--", "assets/mapa.rbxl", src, lugar])
    if not programa:
        sys.exit("Falta r-object: el lugar quedó en build/semaforos.rbxl")
    salida = BUILD / "semaforos"
    camaras = [{"mode": "lookAt", "eye": e, "target": t} for e, t in VISTAS.values()]
    correr([programa, "render", lugar, "--camera", json.dumps(camaras), "--size", "960x720",
            "--no-service", "--no-billboards", "--out", salida])
    for i, nombre in enumerate(VISTAS, 1):
        (salida / f"camera{i}.png").replace(salida / f"{nombre}.png")


if __name__ == "__main__":
    main()
