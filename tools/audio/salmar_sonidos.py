#!/usr/bin/env python3
# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · sonidos sintetizados (sin samples de terceros)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  python3 tools/audio/salmar_sonidos.py <carpeta_salida>
#  Genera WAV estéreo y los pasa a OGG Vorbis con ffmpeg (encoder nativo).
#
#  Ambientes en bucle (el final se funde con el principio: no hay costura):
#    mar, viento, aves (día), grillos (noche), lluvia
#  Efectos:
#    canon (cañonazo), campana (alarma / velas negras), martillo (obra), clic (UI),
#    hacha y arbol_cae (leñadores), pico (mineros), chapoteo (barco que se hunde)
#  Para regenerar solo algunos: salmar_sonidos.py <carpeta> hacha pico
#  Solo biblioteca estándar: se puede regenerar en cualquier máquina.
# ═══════════════════════════════════════════════════════════════════════════
import math, os, random, struct, subprocess, sys, wave

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/salmar_audio"
os.makedirs(OUT, exist_ok=True)

def lowpass(x, cutoff):
    a = math.exp(-2.0 * math.pi * cutoff / SR)
    y, prev = [], 0.0
    for v in x:
        prev = (1 - a) * v + a * prev
        y.append(prev)
    return y

def highpass(x, cutoff):
    lp = lowpass(x, cutoff)
    return [a - b for a, b in zip(x, lp)]

def white(n, rng):
    return [rng.uniform(-1, 1) for _ in range(n)]

def brown(n, rng):
    y, v = [], 0.0
    for _ in range(n):
        v = (v + rng.uniform(-1, 1) * 0.02) * 0.998
        y.append(v)
    m = max(1e-6, max(abs(s) for s in y))
    return [s / m for s in y]

def normalize(x, peak=0.85):
    m = max(1e-6, max(abs(s) for s in x))
    return [s * peak / m for s in x]

def seamless(x, fade_s=1.5):
    """Bucle sin costura: los últimos fade_s segundos se funden sobre el principio."""
    f = int(fade_s * SR)
    body = x[:-f]
    tail = x[-f:]
    for i in range(f):
        t = i / f
        body[i] = body[i] * t + tail[i] * (1 - t)
    return body

def write(name, left, right=None, loop=False):
    right = right if right is not None else left
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        frames = bytearray()
        for l, r in zip(left, right):
            frames += struct.pack("<hh", int(max(-1, min(1, l)) * 32767), int(max(-1, min(1, r)) * 32767))
        w.writeframes(bytes(frames))
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "vorbis", "-strict", "-2", "-q:a", "4", ogg], check=True)
    os.remove(path)
    print("SONIDO", name, "%.1f s" % (len(left) / SR), "bucle" if loop else "")

# ── Ambientes ─────────────────────────────────────────────────────────────

def mar(seconds=24.0):
    rng = random.Random(1)
    n = int((seconds + 1.5) * SR)
    def canal(seed):
        r = random.Random(seed)
        base = lowpass(brown(n, r), 900)
        foam = lowpass(lowpass(highpass(white(n, r), 900), 2600), 3200)
        out = []
        # Oleadas: cada 6–9 s una ola que crece, rompe (espuma) y se retira
        swells = []
        t = 0.0
        while t < seconds + 1.5:
            swells.append((t, r.uniform(6.0, 9.0), r.uniform(0.6, 1.0)))
            t += r.uniform(5.5, 8.5)
        for i in range(n):
            ts = i / SR
            env, crash = 0.25, 0.0
            for (s0, dur, amp) in swells:
                u = (ts - s0) / dur
                if 0 <= u <= 1:
                    env += amp * math.sin(math.pi * u) ** 2
                    if 0.45 < u < 0.85:
                        crash += amp * math.sin(math.pi * (u - 0.45) / 0.4) ** 2   # rompe y se apaga suave
            out.append(base[i] * 0.8 * env + foam[i] * 0.22 * crash)
        return out
    l, r = canal(11), canal(12)
    write("mar", normalize(seamless(l)), normalize(seamless(r)), loop=True)

def viento(seconds=24.0):
    n = int((seconds + 1.5) * SR)
    def canal(seed):
        r = random.Random(seed)
        nz = white(n, r)
        out, lp, lp2 = [], 0.0, 0.0
        phase = r.uniform(0, 6.28)
        for i in range(n):
            ts = i / SR
            gust = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(ts * 0.37 + phase)) * (0.5 + 0.5 * math.sin(ts * 0.91 + phase * 1.7))
            cutoff = 250 + 900 * gust                     # la ráfaga "silba" más agudo
            a = math.exp(-2 * math.pi * cutoff / SR)
            lp = (1 - a) * nz[i] + a * lp
            lp2 = (1 - a) * lp + a * lp2                  # dos polos: más suave
            out.append(lp2 * gust)
        return out
    write("viento", normalize(seamless(canal(21)), 0.8), normalize(seamless(canal(22)), 0.8), loop=True)

def aves(seconds=20.0):
    rng = random.Random(31)
    n = int((seconds + 1.5) * SR)
    l = [0.0] * n; r = [0.0] * n
    bed = lowpass(white(n, rng), 1200)
    for i in range(n):
        l[i] = r[i] = bed[i] * 0.008
    t = 0.3
    while t < seconds:
        # un pájaro: frase de 2–6 gorjeos con barrido de frecuencia y armónico
        base = rng.uniform(2200, 4200)
        pan = rng.uniform(0.15, 0.85)
        notes = rng.randint(2, 6)
        nt = t
        for k in range(notes):
            dur = rng.uniform(0.05, 0.16)
            f0 = base * rng.uniform(0.85, 1.15)
            f1 = f0 * rng.uniform(0.7, 1.4)
            i0 = int(nt * SR); i1 = min(n, i0 + int(dur * SR))
            ph = 0.0
            for i in range(i0, i1):
                u = (i - i0) / max(1, i1 - i0)
                f = f0 + (f1 - f0) * u
                ph += 2 * math.pi * f / SR
                env = math.sin(math.pi * u) ** 1.5
                v = (math.sin(ph) + 0.25 * math.sin(2 * ph)) * env * 0.35
                l[i] += v * (1 - pan); r[i] += v * pan
            nt += dur + rng.uniform(0.03, 0.12)
        t = nt + rng.uniform(0.8, 3.2)
    write("aves", normalize(seamless(l), 0.6), normalize(seamless(r), 0.6), loop=True)

def grillos(seconds=16.0):
    rng = random.Random(41)
    n = int((seconds + 1.5) * SR)
    l = [0.0] * n; r = [0.0] * n
    for c in range(5):                                  # cinco grillos, cada uno con su ritmo
        f = rng.uniform(4200, 5200)
        rate = rng.uniform(2.5, 4.0)                    # chirridos por segundo
        pan = rng.uniform(0.1, 0.9)
        amp = rng.uniform(0.15, 0.3)
        off = rng.uniform(0, 1)
        for i in range(n):
            ts = i / SR
            cyc = (ts * rate + off) % 1.0
            # cada chirrido: 3 pulsos rápidos, cada uno con su envolvente (sin clics)
            if cyc < 0.18:
                ph = (cyc * 3 / 0.18) % 1.0
                pulse = math.sin(math.pi * ph / 0.6) ** 2 if ph < 0.6 else 0.0
                v = math.sin(2 * math.pi * f * ts) * pulse * amp
                l[i] += v * (1 - pan); r[i] += v * pan
    write("grillos", normalize(seamless(l), 0.45), normalize(seamless(r), 0.45), loop=True)

def lluvia(seconds=16.0):
    n = int((seconds + 1.5) * SR)
    def canal(seed):
        r = random.Random(seed)
        hiss = lowpass(highpass(white(n, r), 900), 6000)
        out = [h * 0.5 for h in hiss]
        for _ in range(int(seconds * 90)):              # gotas sobre hojas y techos
            i0 = r.randint(0, n - 400)
            f = r.uniform(1500, 4000)
            a = r.uniform(0.1, 0.4)
            for k in range(300):
                out[i0 + k] += math.sin(2 * math.pi * f * k / SR) * a * math.exp(-k / 40.0)
        return out
    write("lluvia", normalize(seamless(canal(51)), 0.7), normalize(seamless(canal(52)), 0.7), loop=True)

# ── Efectos ───────────────────────────────────────────────────────────────

def canon():
    rng = random.Random(61)
    n = int(2.6 * SR)
    nz = lowpass(white(n, rng), 1800)
    out = []
    for i in range(n):
        t = i / SR
        boom = math.sin(2 * math.pi * (55 - 20 * t) * t) * math.exp(-t * 3.0)
        crack = nz[i] * math.exp(-t * 18.0)
        rumble = nz[i] * 0.25 * math.exp(-t * 1.6)
        out.append(boom * 0.9 + crack * 0.8 + rumble)
    out = lowpass(out, 2500)
    write("canon", normalize(out, 0.95))

def campana():
    # Parciales inarmónicos de campana con distinta caída
    partials = [(1.0, 1.0, 1.2), (2.0, 0.6, 1.6), (2.4, 0.5, 2.0), (3.0, 0.35, 2.6), (4.2, 0.25, 3.4), (5.4, 0.15, 4.5)]
    f0 = 330.0
    n = int(3.5 * SR)
    out = []
    for i in range(n):
        t = i / SR
        v = 0.0
        for (m, a, d) in partials:
            v += a * math.sin(2 * math.pi * f0 * m * t) * math.exp(-t * d)
        v *= min(1.0, t * 400)                          # ataque del badajo
        out.append(v)
    write("campana", normalize(out, 0.8))

def martillo():
    rng = random.Random(71)
    n = int(0.9 * SR)
    nz = white(n, rng)
    out = []
    for i in range(n):
        t = i / SR
        out.append(nz[i] * math.exp(-t * 60) * 0.8 + math.sin(2 * math.pi * 180 * t) * math.exp(-t * 18) * 0.6
                   + math.sin(2 * math.pi * 1250 * t) * math.exp(-t * 30) * 0.25)
    write("martillo", normalize(lowpass(out, 4000), 0.8))

def clic():
    n = int(0.08 * SR)
    out = [math.sin(2 * math.pi * 1400 * (i / SR)) * math.exp(-(i / SR) * 90) for i in range(n)]
    write("clic", normalize(out, 0.5))

def hacha():
    # Golpe de hacha en tronco: el "toc" grave de la madera y la astilla aguda
    rng = random.Random(81)
    n = int(0.45 * SR)
    nz = white(n, rng)
    body = []
    for i in range(n):
        t = i / SR
        thud = (math.sin(2 * math.pi * 145 * t) + 0.6 * math.sin(2 * math.pi * 310 * t + 0.4)) * math.exp(-t * 26)
        knock = math.sin(2 * math.pi * 820 * t) * math.exp(-t * 55) * 0.35
        splinter = nz[i] * math.exp(-t * 70) * 0.7
        body.append(thud * 0.8 + knock + splinter)
    write("hacha", normalize(lowpass(body, 3500), 0.8))

def pico():
    # Pico contra roca: chasquido metálico con parciales agudos y polvo de piedra
    rng = random.Random(91)
    n = int(0.6 * SR)
    nz = highpass(white(n, rng), 1500)
    out = []
    for i in range(n):
        t = i / SR
        ring = (math.sin(2 * math.pi * 2350 * t) + 0.5 * math.sin(2 * math.pi * 3720 * t) + 0.3 * math.sin(2 * math.pi * 5100 * t)) * math.exp(-t * 22)
        crack = nz[i] * math.exp(-t * 45)
        thump = math.sin(2 * math.pi * 120 * t) * math.exp(-t * 30) * 0.5
        out.append(ring * 0.35 + crack * 0.6 + thump)
    write("pico", normalize(lowpass(out, 6500), 0.75))

def arbol_cae():
    # Crujido de la fibra que cede, el silbido de la copa y el golpe contra el suelo
    rng = random.Random(101)
    n = int(3.2 * SR)
    nz = white(n, rng)
    leaves = lowpass(highpass(white(n, rng), 1200), 5000)
    out = []
    creak_ph = 0.0
    for i in range(n):
        t = i / SR
        v = 0.0
        if t < 1.4:                                    # crujido: tono que tiembla, a golpes
            f = 95 + 40 * math.sin(t * 7.0) + 25 * rng.uniform(-1, 1)
            creak_ph += 2 * math.pi * f / SR
            grain = 1.0 if (int(t * 38) % 3) else 0.35
            v += math.sin(creak_ph) * (0.5 + 0.5 * math.sin(math.pi * t / 1.4)) * 0.45 * grain
        if 0.9 < t < 2.2:                              # la copa barre el aire
            u = (t - 0.9) / 1.3
            v += leaves[i] * math.sin(math.pi * u) ** 2 * 0.5
        if t >= 2.05:                                  # golpe
            u = t - 2.05
            v += (math.sin(2 * math.pi * 52 * u) * 0.9 + nz[i] * 0.5) * math.exp(-u * 5.5)
        out.append(v)
    write("arbol_cae", normalize(lowpass(out, 4000), 0.85))

def chapoteo():
    # Un casco que se hunde: agua que se abre y burbujas
    rng = random.Random(111)
    n = int(2.4 * SR)
    wash = lowpass(white(n, rng), 1600)
    out = [wash[i] * math.exp(-(i / SR) * 2.2) * 0.8 for i in range(n)]
    for _ in range(60):                                # burbujas: tonos que suben y se apagan
        i0 = rng.randint(int(0.2 * SR), n - 900)
        f0 = rng.uniform(300, 900)
        a = rng.uniform(0.05, 0.18)
        ph = 0.0
        for k in range(800):
            ph += 2 * math.pi * f0 * (1 + k / 800.0) / SR
            out[i0 + k] += math.sin(ph) * a * math.exp(-k / 160.0)
    write("chapoteo", normalize(out, 0.8))

import sys as _sys
_solo = set(_sys.argv[2:])
for fn in (mar, viento, aves, grillos, lluvia, canon, campana, martillo, clic, hacha, pico, arbol_cae, chapoteo):
    if _solo and fn.__name__ not in _solo: continue
    fn()
print("SONIDOS_LISTOS")
