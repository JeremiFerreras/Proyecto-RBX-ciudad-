#!/usr/bin/env python3
"""Genera los sonidos del ambiente (originales, en bucle) en assets/audio/. Requiere numpy y ffmpeg."""
import pathlib, subprocess, sys, numpy as np
SR, rng = 44100, np.random.default_rng(7)
OUT = pathlib.Path(__file__).resolve().parents[1] / 'assets/audio'

def sumar(mezcla, sonido, inicio):
    # Lo que sobresale del final vuelve al principio: así el bucle no tiene corte.
    idx = (np.arange(len(sonido)) + int(inicio * SR)) % len(mezcla)
    np.add.at(mezcla, idx, sonido)

def ruido(seg, bajo, alto):
    # Filtrado por frecuencias sobre toda la duración: es periódico.
    n = int(seg * SR); f = np.fft.rfft(rng.standard_normal(n)); hz = np.fft.rfftfreq(n, 1 / SR)
    f *= 1 / (1 + (bajo / np.maximum(hz, 1)) ** 4) / (1 + (hz / alto) ** 4)
    x = np.fft.irfft(f, n); return x / np.abs(x).max()

def tono(f0, f1, seg):
    t = np.arange(int(seg * SR)) / SR
    fase = 2 * np.pi * (f0 * t + (f1 - f0) * t * t / (2 * seg))
    return np.sin(fase) * np.sin(np.pi * t / seg) ** 2

def pajaros(seg=40):
    x = np.zeros(int(seg * SR))
    def silbido(f0, f1, largo, vol, inicio):
        # Barrido rápido con armónico: suena a pío y no a pitido plano.
        sumar(x, (tono(f0, f1, largo) + 0.25 * tono(2 * f0, 2 * f1, largo)) * vol, inicio)
    for _ in range(9):  # "pío-pío": dos notas que suben
        t, f, v = rng.uniform(0, seg), rng.uniform(4200, 5200), rng.uniform(0.15, 0.3)
        for i in range(int(rng.integers(2, 4))):
            silbido(f, f * 1.55, 0.09, v, t + i * 0.16)
    for _ in range(7):  # trino agudo y rápido
        t, f, v = rng.uniform(0, seg), rng.uniform(5800, 7000), rng.uniform(0.08, 0.18)
        for i in range(int(rng.integers(8, 15))):
            silbido(f * (1.12 if i % 2 else 1), f * (0.9 if i % 2 else 1.25), 0.035, v, t + i * 0.042)
    for _ in range(6):  # silbido de tres notas que baja
        t, f, v = rng.uniform(0, seg), rng.uniform(3600, 4300), rng.uniform(0.12, 0.25)
        for i, paso in enumerate((1.5, 1.26, 1.0)):
            silbido(f * paso * 1.08, f * paso * 0.92, 0.16, v, t + i * 0.2)
    return x

def grillos(seg=30):
    x = ruido(seg, 200, 1500) * 0.012
    for f, cada, vol in [(4300, 0.75, 0.12), (3850, 1.0, 0.07), (4700, 1.5, 0.045)]:
        for k in range(int(seg / cada)):
            for i in range(3):
                sumar(x, tono(f, f, 0.035) * vol, k * cada + i * 0.055)
    return x

def viento(seg=30):
    t = np.arange(int(seg * SR)) / SR
    rafaga = 0.6 + 0.25 * np.sin(2 * np.pi * t * 3 / seg) + 0.15 * np.sin(2 * np.pi * t * 7 / seg)
    return ruido(seg, 70, 380) * rafaga * 0.6

def lluvia(seg=20):
    x = ruido(seg, 500, 7000) * 0.35
    for _ in range(1600):
        sumar(x, tono(rng.uniform(1200, 5000), 900, 0.012) * rng.uniform(0.02, 0.2), rng.uniform(0, seg))
    return x

def musica(bpm=138):
    # Alegre y alocada: bombo, palmas, bajo saltarín y una melodía juguetona.
    negra = 60 / bpm; compas = 4 * negra; compases = 32
    x = np.zeros(int(round(compases * compas * SR)))
    hz = lambda n: 440 * 2 ** ((n - 69) / 12)
    def nota(n, largo, vol, inicio, forma='cuadrada', caida=6.0):
        t = np.arange(int(largo * SR)) / SR; f = hz(n)
        armonicos = range(1, 10, 2) if forma == 'cuadrada' else range(1, 7)
        onda = sum(np.sin(2 * np.pi * f * k * t) / k for k in armonicos if f * k < 9000)
        env = np.minimum(1, t / 0.005) * np.minimum(1, (largo - t) / 0.02) * np.exp(-t * caida)
        sumar(x, onda * env * vol, inicio)
    bombo = tono(150, 45, 0.16)[int(0.04 * SR):] * 0.55
    def golpe(largo, bajo, alto, vol, caida):
        r = ruido(largo, bajo, alto); return r * np.exp(-np.arange(len(r)) / SR * caida) * vol
    caja, plato = golpe(0.18, 900, 6000, 0.3, 22), golpe(0.06, 6000, 12000, 0.11, 60)
    raices = [45, 41, 48, 43]  # La menor, Fa, Do, Sol
    terceras = [3, 4, 4, 4]
    escala = [69, 72, 74, 76, 79, 81, 84]
    frases = [[int(rng.choice(escala)) if rng.random() < 0.65 else 0 for _ in range(8)] for _ in range(3)]
    for c in range(compases):
        ini = c * compas; raiz = raices[c % 4]; tercera = terceras[c % 4]
        parte = c // 8  # 0 y 2: con melodía A; 1: melodía B; 3: solo arpegio
        for b_ in range(4):
            sumar(x, bombo, ini + b_ * negra)
            if b_ % 2: sumar(x, caja, ini + b_ * negra)
        for i in range(8):
            t = ini + i * negra / 2
            sumar(x, plato, t + negra / 4)
            nota(raiz + (12 if i % 2 else 0) + (7 if i == 6 else 0), negra / 2, 0.17, t, caida=4)
        for i in (1, 3, 5, 7):  # acordes a contratiempo
            for n in (raiz + 12, raiz + 12 + tercera, raiz + 19):
                nota(n, negra * 0.35, 0.045, ini + i * negra / 2, 'sierra', 9)
        if parte == 3:
            for i in range(16):
                nota(raiz + 24 + (0, tercera, 7, 12)[i % 4], negra / 4, 0.07, ini + i * negra / 4)
        else:
            for i, n in enumerate(frases[2 if parte == 1 else c % 2]):
                if n: nota(n, negra / 2, 0.1, ini + i * negra / 2, caida=5)
        if c % 8 == 7:  # redoble antes de cambiar de parte
            for i in range(8):
                sumar(x, caja * (0.3 + i / 10), ini + 2 * negra + i * negra / 4)
    return x

def impacto(seg, bajo, alto, caida, grave, peso):
    # Ataque inmediato (2 ms) y cola que se apaga: cuerpo grave más textura de ruido.
    r = ruido(seg, bajo, alto); t = np.arange(len(r)) / SR
    ataque = np.minimum(1, t / 0.002); fin = np.minimum(1, (seg - t) / 0.01)
    cuerpo = np.sin(2 * np.pi * grave * t * (1 - 0.8 * t)) * np.exp(-t * caida * 1.3)
    return (r * np.exp(-t * caida) + cuerpo * peso) * ataque * fin

def pisada(seg, talon, punta, separacion, volumen_punta=0.55):
    # Un paso son dos toques: primero el talón y enseguida la punta.
    x = np.zeros(int(seg * SR))
    for sonido, inicio, vol in ((talon, 0, 1), (punta, separacion, volumen_punta)):
        i = int(inicio * SR); n = min(len(sonido), len(x) - i); x[i:i + n] += sonido[:n] * vol
    return x

def paso_concreto():
    return pisada(0.2, impacto(0.12, 180, 2500, 55, 95, 0.9), impacto(0.1, 900, 4500, 60, 140, 0.2), 0.055)
def paso_pasto():
    return pisada(0.28, impacto(0.18, 900, 6000, 24, 80, 0.35), impacto(0.17, 2000, 8000, 22, 90, 0.1), 0.065, 0.7)
def paso_madera():
    return pisada(0.24, impacto(0.16, 120, 1200, 34, 175, 1.5), impacto(0.12, 250, 2000, 45, 240, 0.8), 0.06)
def salto():
    # Roce de ropa al impulsarse, con un empujón suave.
    r = ruido(0.24, 500, 3000); t = np.arange(len(r)) / SR
    x = r * np.sin(np.pi * np.minimum(1, t / 0.24)) ** 2 * 0.7
    empujon = impacto(0.09, 150, 1500, 50, 110, 0.8)
    x[:len(empujon)] += empujon * 0.6
    return x
def aterrizaje():
    return pisada(0.38, impacto(0.3, 80, 1800, 18, 65, 1.8), impacto(0.22, 200, 2600, 24, 85, 0.9), 0.03, 0.8)

def puerta_abrir():
    # Clic del picaporte y un chirrido corto.
    x = np.zeros(int(0.7 * SR))
    sumar(x, impacto(0.07, 1200, 6000, 70, 220, 0.3) * 0.8, 0)
    t = np.arange(int(0.45 * SR)) / SR
    fase = 2 * np.pi * np.cumsum(330 + 90 * t + 25 * np.sin(2 * np.pi * 9 * t)) / SR
    sumar(x, np.sin(fase) ** 7 * np.sin(np.pi * t / 0.45) ** 2 * 0.18, 0.08)
    sumar(x, ruido(0.45, 200, 1500) * np.sin(np.pi * t / 0.45) * 0.15, 0.08)
    return x
def puerta_cerrar():
    return pisada(0.45, impacto(0.3, 80, 1500, 20, 80, 1.6), impacto(0.07, 1500, 6000, 70, 250, 0.3), 0.07, 0.5)
def asiento():
    return pisada(0.4, impacto(0.25, 100, 900, 18, 90, 1.0), impacto(0.18, 500, 2500, 22, 180, 0.3), 0.1, 0.5)
def jadeo():
    # Tres respiraciones agitadas: aire que entra (agudo) y que sale (grave).
    x = np.zeros(int(3.2 * SR))
    for i in range(3):
        for largo, bajo, alto, vol, inicio in ((0.35, 900, 3500, 0.45, 0), (0.45, 350, 2000, 0.8, 0.45)):
            r = ruido(largo, bajo, alto)
            sumar(x, r * np.sin(np.pi * np.arange(len(r)) / len(r)) ** 2 * vol * (1 - 0.2 * i), 0.05 + i * 1.05 + inicio)
    return x
def clic():
    return impacto(0.05, 2000, 8000, 130, 900, 0.5)
def trueno():
    seg = 5.0; t = np.arange(int(seg * SR)) / SR
    retumbo = ruido(seg, 20, 160) * np.exp(-t * 0.8) * (1 + 0.6 * np.sin(2 * np.pi * 2.3 * t))
    chasquido = ruido(seg, 300, 4000) * np.exp(-t * 7) * 0.5
    return (retumbo + chasquido) * np.minimum(1, t / 0.02) * np.minimum(1, (seg - t) / 0.3)

OUT.mkdir(parents=True, exist_ok=True)
for nombre, hacer in [('pajaros', pajaros), ('grillos', grillos), ('viento', viento), ('lluvia', lluvia), ('musica', musica),
                      ('paso_concreto', paso_concreto), ('paso_pasto', paso_pasto), ('paso_madera', paso_madera),
                      ('salto', salto), ('aterrizaje', aterrizaje),
                      ('puerta_abrir', puerta_abrir), ('puerta_cerrar', puerta_cerrar), ('asiento', asiento),
                      ('jadeo', jadeo), ('clic', clic), ('trueno', trueno)]:
    if sys.argv[1:] and nombre not in sys.argv[1:]:
        continue
    x = hacer(); x = x / np.abs(x).max() * (0.35 if nombre == 'viento' else 0.8)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-',
                    '-b:a', '128k', str(OUT / f'{nombre}.mp3')], input=x.astype(np.float32).tobytes(), check=True)
    print(nombre, round(len(x) / SR), 's')
