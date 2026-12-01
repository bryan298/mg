#!/usr/bin/env python3
# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · música compuesta y sintetizada (sin samples ni MIDI de terceros)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  python3 tools/audio/salmar_musica.py <carpeta_salida> [tema primavera ...]
#
#  Un compositor chico y determinista (cada pieza sale de su semilla):
#    - cada pieza es data: tonalidad, modo, tempo, compás, progresión y secciones;
#    - la melodía se arma por frases de 4 compases: notas del acorde en los tiempos
#      fuertes, pasos de escala en los débiles, cierre largo sobre la tónica o la
#      tercera; la segunda frase repite el comienzo de la primera (eso es lo que la
#      hace recordable) y cambia el final;
#  y la sintetiza con instrumentos propios:
#    arpa (Karplus-Strong), flauta (aditiva con soplo y vibrato), cuerdas (sierras
#    desafinadas y filtradas), campana (parciales inarmónicos) y bodhrán.
#  La sala se agrega con ffmpeg: convolución (afir) con una respuesta al impulso
#  sintetizada aquí, y loudnorm para que todas las piezas suenen al mismo nivel.
#
#  velas_negras es un bucle: se renderiza tres veces y se queda la del medio, así
#  la cola de la reverberación del final entra en el principio y no hay costura. Sale
#  en WAV (el Vorbis de ffmpeg le agregaba muestras de relleno al final).
# ═══════════════════════════════════════════════════════════════════════════
import math, os, random, struct, subprocess, sys, wave

SR = 24000
OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/salmar_musica"
ONLY = set(sys.argv[2:])
os.makedirs(OUT, exist_ok=True)

MODES = {
    "dorian":     [0, 2, 3, 5, 7, 9, 10],
    "aeolian":    [0, 2, 3, 5, 7, 8, 10],
    "mixolydian": [0, 2, 4, 5, 7, 9, 10],
    "ionian":     [0, 2, 4, 5, 7, 9, 11],
    "phrygian":   [0, 1, 3, 5, 7, 8, 10],
}

def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)

class Scale:
    def __init__(self, root_midi, mode):
        self.root = root_midi
        self.steps = MODES[mode]
    def midi(self, degree):
        """Grado de escala (0 = tónica, puede ser negativo o pasar la octava) → MIDI."""
        octv, d = divmod(degree, 7)
        return self.root + 12 * octv + self.steps[d]

# ── Instrumentos ────────────────────────────────────────────────────────────

_cache = {}

def harp(midi, dur, bright=0.5):
    key = ("harp", midi, round(dur, 2), round(bright, 1))
    if key in _cache: return _cache[key]
    f = mtof(midi)
    n = int(dur * SR)
    period = max(2, int(SR / f))
    rng = random.Random(midi * 31 + int(dur * 10))
    buf = [rng.uniform(-1, 1) for _ in range(period)]
    # Pulsación más o menos brillante: suavizar el ruido inicial
    for _ in range(int((1.0 - bright) * 3)):
        buf = [(buf[i] + buf[i - 1]) * 0.5 for i in range(period)]
    out = [0.0] * n
    decay = 0.996 if f < 300 else 0.993
    idx = 0
    for i in range(n):
        a = buf[idx]
        b = buf[(idx + 1) % period]
        v = decay * 0.5 * (a + b)
        buf[idx] = v
        out[i] = a
        idx = (idx + 1) % period
    # Cuerpo de la caja: un poco de fundamental y caída final sin clic
    rel = int(0.08 * SR)
    for i in range(max(0, n - rel), n):
        out[i] *= (n - i) / rel
    _cache[key] = out
    return out

def flute(midi, dur, breath=0.05):
    key = ("flute", midi, round(dur, 2))
    if key in _cache: return _cache[key]
    f = mtof(midi)
    n = int(dur * SR)
    rng = random.Random(midi * 7 + int(dur * 100))
    out = [0.0] * n
    ph = 0.0
    att, rel = 0.07, min(0.16, dur * 0.4)
    lp = 0.0
    a_lp = math.exp(-2 * math.pi * 2500 / SR)
    for i in range(n):
        t = i / SR
        vib = 1.0 + 0.0045 * math.sin(2 * math.pi * 5.2 * t) * min(1.0, max(0.0, (t - 0.25) / 0.3))
        ph += 2 * math.pi * f * vib / SR
        env = min(1.0, t / att) * min(1.0, (dur - t) / rel) if t < dur else 0.0
        tone = math.sin(ph) + 0.22 * math.sin(2 * ph) + 0.07 * math.sin(3 * ph) + 0.03 * math.sin(4 * ph)
        lp = (1 - a_lp) * rng.uniform(-1, 1) + a_lp * lp
        # El soplo se oye más en el ataque
        out[i] = (tone * 0.8 + lp * breath * (1.0 + 3.0 * max(0.0, 1.0 - t / 0.12))) * max(env, 0.0)
    _cache[key] = out
    return out

def strings(midi, dur, cutoff=1400.0):
    key = ("str", midi, round(dur, 2), int(cutoff))
    if key in _cache: return _cache[key]
    f = mtof(midi)
    n = int(dur * SR)
    out = [0.0] * n
    p1 = p2 = p3 = 0.0
    d1, d2, d3 = f / SR, f * 1.004 / SR, f * 0.9965 / SR
    lp1 = lp2 = 0.0
    a = math.exp(-2 * math.pi * cutoff / SR)
    att, rel = min(0.9, dur * 0.35), min(1.0, dur * 0.4)
    for i in range(n):
        t = i / SR
        p1 = (p1 + d1) % 1.0; p2 = (p2 + d2) % 1.0; p3 = (p3 + d3) % 1.0
        saw = (2 * p1 - 1) + (2 * p2 - 1) + (2 * p3 - 1)
        lp1 = (1 - a) * saw + a * lp1
        lp2 = (1 - a) * lp1 + a * lp2
        env = min(1.0, t / att) * min(1.0, (dur - t) / rel)
        out[i] = lp2 * 0.33 * max(env, 0.0)
    _cache[key] = out
    return out

def bell(midi, dur):
    key = ("bell", midi, round(dur, 2))
    if key in _cache: return _cache[key]
    f = mtof(midi)
    n = int(dur * SR)
    parts = [(1.0, 1.0, 1.1), (2.0, 0.5, 1.8), (2.76, 0.35, 2.4), (5.4, 0.12, 4.0)]
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        v = 0.0
        for (m, amp, d) in parts:
            v += amp * math.sin(2 * math.pi * f * m * t) * math.exp(-t * d)
        out[i] = v * min(1.0, t * 300) * 0.45
    _cache[key] = out
    return out

def bodhran(dur=0.5, low=True):
    key = ("drum", round(dur, 2), low)
    if key in _cache: return _cache[key]
    n = int(dur * SR)
    rng = random.Random(5 if low else 6)
    out = [0.0] * n
    ph = 0.0
    lp = 0.0
    a = math.exp(-2 * math.pi * 900 / SR)
    for i in range(n):
        t = i / SR
        f = (78 if low else 140) * (1.0 + 0.6 * math.exp(-t * 30))
        ph += 2 * math.pi * f / SR
        lp = (1 - a) * rng.uniform(-1, 1) + a * lp
        out[i] = (math.sin(ph) * math.exp(-t * (9 if low else 16)) + lp * 1.6 * math.exp(-t * 35)) * 0.8
    _cache[key] = out
    return out

# ── Mezcla ─────────────────────────────────────────────────────────────────

class Track:
    def __init__(self, seconds):
        self.n = int(seconds * SR) + SR * 4
        self.l = [0.0] * self.n
        self.r = [0.0] * self.n
    def add(self, wav, start, gain, pan=0.5):
        i0 = int(start * SR)
        gl = gain * math.cos(pan * math.pi / 2)
        gr = gain * math.sin(pan * math.pi / 2)
        L, R = self.l, self.r
        end = min(self.n, i0 + len(wav))
        for k in range(i0, end):
            v = wav[k - i0]
            L[k] += v * gl
            R[k] += v * gr

# ── Composición ────────────────────────────────────────────────────────────

RHYTHMS = {
    8: [[2, 2, 2, 2], [3, 1, 2, 2], [2, 1, 1, 4], [4, 2, 2], [2, 2, 4], [1, 1, 2, 2, 2], [3, 1, 4], [6, 2]],
    6: [[3, 3], [2, 1, 3], [2, 1, 2, 1], [3, 2, 1], [1, 1, 1, 3], [2, 1, 1, 2]],
}
END_RHYTHMS = {8: [[4, 4], [2, 6], [8]], 6: [[6], [3, 3], [2, 4]]}
HARP_PATTERNS = {
    8: [[0, 1, 2, 3, 4, 3, 2, 1], [0, 2, 1, 3, 2, 4, 3, 2], [0, 1, 2, 1, 3, 2, 4, 2]],
    6: [[0, 1, 2, 3, 2, 1], [0, 2, 3, 4, 3, 2], [0, 1, 3, 2, 4, 3]],
}

def chord_degrees(deg):
    """Tríada sobre un grado: tónica, tercera, quinta (en grados de escala)."""
    return [deg, deg + 2, deg + 4]

def nearest(target_set, cur, lo, hi):
    """El grado del conjunto (en cualquier octava) más cercano a cur, dentro del registro."""
    best, bd = cur, 99
    for d in target_set:
        for o in range(-3, 4):
            c = d % 7 + 7 * o
            if lo <= c <= hi and abs(c - cur) < bd:
                best, bd = c, abs(c - cur)
    return best

def make_phrase(rng, prog, units, lo, hi, start, seed_rhythm=None, ending="root"):
    """Una frase de len(prog) compases. Devuelve [(offset_unidades, dur_unidades, grado)].

    La frase tiene CURVA: sube hacia un punto alto (penúltimo compás) y baja a la
    cadencia. En los tiempos fuertes va una nota del acorde cerca de esa curva; en los
    débiles se camina por grado hacia la próxima nota fuerte (o una bordadura)."""
    notes = []
    n = len(prog)
    peak = rng.choice(PEAK_RANGE.get(_current_piece[0], [3, 4, 5]))
    last_dir = 1
    rhythms = list(seed_rhythm) if seed_rhythm else []
    cur = start
    for b, deg in enumerate(prog):
        last = b == n - 1
        if b < len(rhythms):
            rh = rhythms[b]
        else:
            pool = END_RHYTHMS[units] if last else RHYTHMS[units]
            # Preferir los ritmos con más notas: la frase camina
            weights = [len(r) ** 1.4 for r in pool]
            rh = rng.choices(pool, weights=weights)[0]
            rhythms.append(rh)
        chord = chord_degrees(deg)
        arch = start + peak * math.sin(math.pi * (b + 0.6) / (n + 0.4))
        # Dónde están los tiempos fuertes de este compás y adónde apunta cada uno
        pos = 0
        for k, d in enumerate(rh):
            strong = pos == 0 or (units == 8 and pos == 4) or (units == 6 and pos == 3)
            if last and k == len(rh) - 1:
                cur = nearest([deg] if ending == "root" else [deg + 2], cur, lo, hi)
            elif strong:
                new = nearest(chord, int(round(min(arch, hi - 1))) + rng.choice([-1, 0, 0, 1]), lo, hi)
                if new != cur: last_dir = 1 if new > cur else -1
                cur = new
            else:
                # Por grado conjunto hacia la curva; ya en ella, sigue de paso en la
                # dirección que traía (no rebota: "mi fa mi fa" sonaba a trino).
                tgt = int(round(min(arch, hi - 1)))
                step = (1 if tgt > cur else -1) if tgt != cur else last_dir
                if rng.random() < 0.12: step = -step                    # bordadura ocasional
                new = cur + step
                if len(notes) >= 2 and new == notes[-2][2] and notes[-1][2] == cur:
                    new = cur - step if (cur - step) != notes[-2][2] else cur + step
                    new = cur + (cur - notes[-2][2]) if cur != notes[-2][2] else new
                if new > hi or new < lo:
                    new = cur - step
                last_dir = 1 if new > cur else -1
                cur = new
            notes.append((b * units + pos, d, cur))
            pos += d
    return notes, rhythms

def compose_melody(rng, prog, units, lo, hi, start):
    """Dos frases: la segunda arranca igual que la primera (los dos primeros compases)
    y cierra distinto, sobre la tónica."""
    half = len(prog) // 2
    q = half // 2
    p1, _ = make_phrase(rng, prog[:half], units, lo, hi, start, ending="third")
    head = [(o, d, g) for (o, d, g) in p1 if o < q * units]
    last = head[-1][2] if head else start
    tail, _ = make_phrase(rng, prog[half + q:], units, lo, hi, last, ending="root")
    p2 = head + [(o + q * units, d, g) for (o, d, g) in tail]
    return p1 + [(o + half * units, d, g) for (o, d, g) in p2]

# ── Piezas ─────────────────────────────────────────────────────────────────

## Cuánto sube la curva de cada frase (en grados de escala), por pieza.
PEAK_RANGE = {"tema": [4, 5, 6], "otono": [4, 5, 6], "invierno": [4, 5, 6], "primavera": [3, 4, 5], "verano": [3, 4, 5],
              "primavera_b": [4, 5], "verano_b": [3, 4], "otono_b": [4, 5, 6], "invierno_b": [4, 5, 6]}
_current_piece = [""]

def render_piece(spec):
    _current_piece[0] = spec.get("name", "")
    rng = random.Random(spec["seed"])
    sc = Scale(spec["root"], spec["mode"])
    units = spec["units"]
    unit_s = 60.0 / spec["bpm"] / 2.0          # una corchea
    bar_s = unit_s * units
    sections = spec["sections"]
    total_bars = sum(len(s["prog"]) for s in sections)
    tr = Track(total_bars * bar_s + spec.get("tail", 4.0))
    melodies = {}
    bar0 = 0
    for sec in sections:
        prog = sec["prog"]
        t0 = bar0 * bar_s
        # Melodía (se compone una vez por nombre y se reutiliza: A … A')
        lead = sec.get("lead")
        if lead:
            mkey = sec.get("melody", sec["name"])
            if mkey not in melodies:
                melodies[mkey] = compose_melody(rng, prog, units, spec["lo"], spec["hi"], spec["start"])
            for (o, d, g) in melodies[mkey]:
                st = t0 + o * unit_s + rng.uniform(-0.008, 0.008)
                dur = d * unit_s
                m = sc.midi(g) + sec.get("lead_oct", 0) * 12
                vel = 0.9 if (o % units) == 0 else 0.72
                if lead == "flute":
                    tr.add(flute(m, dur * 0.97 + 0.05), st, 0.34 * vel, 0.55)
                elif lead == "strings":
                    tr.add(strings(m, dur + 0.25, 2200), st, 0.42 * vel, 0.45)
                elif lead == "harp":
                    tr.add(harp(m, min(3.0, dur + 1.2), 0.8), st, 0.55 * vel, 0.5)
                elif lead == "bell":
                    tr.add(bell(m, 3.5), st, 0.28 * vel, 0.6)
        for b, deg in enumerate(prog):
            tb = t0 + b * bar_s
            chord = chord_degrees(deg)
            # Arpa: arpegio del acorde (bajo, quinta, octava, tercera arriba, quinta arriba)
            if sec.get("harp", True):
                voicing = [sc.midi(deg - 7), sc.midi(deg - 3), sc.midi(deg), sc.midi(deg + 2), sc.midi(deg + 4)]
                pat = HARP_PATTERNS[units][(bar0 + b) % len(HARP_PATTERNS[units]) if sec.get("harp_vary") else 0]
                step = sec.get("harp_step", 1)
                for k in range(0, units, step):
                    m = voicing[pat[k]]
                    vel = 0.9 if k == 0 else 0.6 + 0.15 * rng.random()
                    tr.add(harp(m, 2.4, 0.45), tb + k * unit_s + rng.uniform(-0.006, 0.006), 0.42 * vel * sec.get("harp_gain", 1.0), 0.3 + 0.1 * (k % 3))
            # Cuerdas: el acorde sostenido
            if sec.get("pad"):
                for j, d in enumerate(chord):
                    tr.add(strings(sc.midi(d - 7), bar_s + 0.6, 1100), tb, 0.16 * sec.get("pad_gain", 1.0), 0.25 + 0.25 * j)
            # Bordón: la tónica grave todo el compás
            if sec.get("drone"):
                tr.add(strings(sc.midi(-14), bar_s + 0.8, 500), tb, 0.30, 0.5)
            # Bodhrán
            if sec.get("drum"):
                for k, (u, low, g) in enumerate(spec["drum_pattern"]):
                    tr.add(bodhran(0.6, low), tb + u * unit_s, g * sec.get("drum_gain", 1.0), 0.5)
            # Campana: la tónica al comienzo de cada dos compases
            if sec.get("bells") and b % 2 == 0:
                tr.add(bell(sc.midi(deg + 7), 4.0), tb, 0.16, 0.7)
        bar0 += len(prog)
    # Acorde final que se apaga
    if spec.get("final", True):
        tf = bar0 * bar_s
        fdeg = spec.get("final_deg", 0)
        for d in [fdeg - 7, fdeg - 3, fdeg, fdeg + 2]:
            tr.add(harp(sc.midi(d), 3.5, 0.5), tf + 0.03 * (d - fdeg + 7), 0.4, 0.4)
        tr.add(strings(sc.midi(fdeg - 7), 3.5, 900), tf, 0.18, 0.5)
    return tr, bar_s

# ── Sala y salida ──────────────────────────────────────────────────────────

def write_wav(path, l, r):
    m = max(1e-6, max(max(abs(v) for v in l), max(abs(v) for v in r)))
    g = 0.9 / m
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        fr = bytearray()
        for a, b in zip(l, r):
            fr += struct.pack("<hh", int(a * g * 32767), int(b * g * 32767))
        w.writeframes(bytes(fr))

def impulse_response(path, seconds=2.6, wet=0.32):
    """Sala de piedra: el impulso directo + una cola de ruido que decae, más oscura al final."""
    rng = random.Random(99)
    n = int(seconds * SR)
    l = [0.0] * n; r = [0.0] * n
    l[0] = r[0] = 1.0
    lpl = lpr = 0.0
    for i in range(int(0.012 * SR), n):
        t = i / SR
        env = math.exp(-t * 2.6) * wet
        a = math.exp(-2 * math.pi * (5500 - 4000 * min(1.0, t / seconds)) / SR)
        lpl = (1 - a) * rng.uniform(-1, 1) + a * lpl
        lpr = (1 - a) * rng.uniform(-1, 1) + a * lpr
        l[i] = lpl * env; r[i] = lpr * env
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        fr = bytearray()
        for a, b in zip(l, r):
            fr += struct.pack("<hh", int(max(-1, min(1, a)) * 32767), int(max(-1, min(1, b)) * 32767))
        w.writeframes(bytes(fr))

def _read_wav(path):
    with wave.open(path, "rb") as w:
        n = w.getnframes()
        data = struct.unpack("<%dh" % (n * 2), w.readframes(n))
    return [data[k] / 32768.0 for k in range(0, len(data), 2)], [data[k] / 32768.0 for k in range(1, len(data), 2)]

TARGET_LUFS = -21.0

def _lufs(path):
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                         capture_output=True, text=True).stderr
    vals = [l for l in out.splitlines() if l.strip().startswith("I:")]
    return float(vals[-1].split()[1]) if vals else TARGET_LUFS

def _peak_db(path):
    l, r = _read_wav(path)
    m = max(1e-6, max(max(abs(v) for v in l), max(abs(v) for v in r)))
    return 20 * math.log10(m)

def finish(name, tr, loop_bars_s=None):
    dry = os.path.join(OUT, name + "_dry.wav")
    wet = os.path.join(OUT, name + "_wet.wav")
    ir = os.path.join(OUT, "_sala.wav")
    if not os.path.exists(ir): impulse_response(ir)
    write_wav(dry, tr.l, tr.r)
    ogg = os.path.join(OUT, name + ".ogg")
    if loop_bars_s:
        # Bucle: la vuelta del medio (ya trae la cola de la anterior) más 30 ms que se
        # funden sobre su comienzo. Cortar justo en el compás dejaba un salto de
        # amplitud 0,1 en la unión: un clic en cada vuelta.
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", dry, "-i", ir, "-filter_complex",
                        "[0:a][1:a]afir", "-ar", str(SR), wet], check=True)
        l, r = _read_wav(wet)
        a, b = int(loop_bars_s[0] * SR), int(loop_bars_s[1] * SR)
        xf = int(0.03 * SR)
        L, R = l[a:b], r[a:b]
        for k in range(xf):
            t = k / xf
            L[k] = L[k] * t + l[b + k] * (1 - t)
            R[k] = R[k] * t + r[b + k] * (1 - t)
        write_wav(wet, L, R)
    else:
        # Solo la cola: el silencio del final (dar vuelta, recortar el principio, volver)
        fc = "[0:a][1:a]afir,areverse,silenceremove=start_periods=1:start_threshold=-58dB,areverse"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", dry, "-i", ir, "-filter_complex", fc,
                        "-ar", str(SR), wet], check=True)
    # Nivel: ganancia FIJA hacia -21 LUFS (dos pasadas). loudnorm en modo dinámico
    # cambia la ganancia en el tiempo: el principio y el final del bucle no coincidían.
    gain = TARGET_LUFS - _lufs(wet)
    peak = _peak_db(wet)
    gain = min(gain, -1.5 - peak)
    if loop_bars_s:
        # El bucle va en WAV: el codificador Vorbis de ffmpeg agrega muestras de relleno
        # al final (12 en velas_negras) y la vuelta saltaba. Godot repite un WAV justo
        # en la muestra (MusicManager le pone loop_end).
        ogg = os.path.join(OUT, name + ".wav")
        l, r = _read_wav(wet)
        g = 10 ** (gain / 20.0)
        with wave.open(ogg, "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            fr = bytearray()
            for a, b in zip(l, r):
                fr += struct.pack("<hh", int(max(-1, min(1, a * g)) * 32767), int(max(-1, min(1, b * g)) * 32767))
            w.writeframes(bytes(fr))
    else:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wet, "-af", "volume=%.2fdB" % gain,
                        "-ar", str(SR), "-c:a", "vorbis", "-strict", "-2", "-q:a", "5", ogg], check=True)
    for f in (dry, wet):
        if os.path.exists(f): os.remove(f)
    dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", ogg],
                               capture_output=True, text=True).stdout.strip() or 0)
    print("MUSICA", name, "%.1f s" % dur, "bucle" if loop_bars_s else "")

# Progresiones en grados (0 = i/I)
D = 62   # Re4
PIECES = {
    # Menú: "La luz del cabo". Re dórico, tranquilo; arpa sola, entra la flauta, las
    # cuerdas toman la melodía una octava abajo y vuelve la flauta.
    "tema": dict(seed=11, root=D, mode="dorian", bpm=72, units=8, lo=-1, hi=9, start=4, sections=[
        dict(name="intro", prog=[0, 6, 3, 0], harp=True, harp_gain=0.9, drone=True),
        dict(name="A", prog=[0, 6, 3, 0, 0, 2, 6, 0], lead="flute", pad=True, drone=True),
        dict(name="B", prog=[3, 6, 0, 4, 3, 6, 4, 0], lead="strings", pad=False, harp_vary=True),
        dict(name="A2", melody="A", prog=[0, 6, 3, 0, 0, 2, 6, 0], lead="flute", pad=True, drone=True, harp_vary=True),
    ]),
    # Primavera: Sol mixolidio a 6/8, la flauta juguetona sobre el arpa.
    "primavera": dict(seed=23, root=67, mode="mixolydian", bpm=100, units=6, lo=-2, hi=8, start=2, sections=[
        dict(name="intro", prog=[0, 6, 0, 4], harp=True),
        dict(name="A", prog=[0, 6, 3, 0, 0, 6, 4, 0], lead="flute"),
        dict(name="B", prog=[3, 0, 6, 4, 3, 0, 4, 0], lead="harp", harp_gain=0.6, pad=True, pad_gain=0.7),
        dict(name="A2", melody="A", prog=[0, 6, 3, 0, 0, 6, 4, 0], lead="flute", harp_vary=True),
    ]),
    # Verano: Re mixolidio, giga a 6/8 con bodhrán. Lo más luminoso del año.
    "verano": dict(seed=37, root=D, mode="mixolydian", bpm=116, units=6, lo=0, hi=9, start=4,
        drum_pattern=[(0, True, 0.55), (3, True, 0.4), (5, False, 0.25)], sections=[
        dict(name="intro", prog=[0, 6, 0, 4], drum=True, drum_gain=0.7),
        dict(name="A", prog=[0, 3, 6, 0, 0, 3, 4, 0], lead="flute", drum=True),
        dict(name="B", prog=[6, 3, 0, 4, 6, 3, 4, 4], lead="flute", lead_oct=0, drum=True, pad=True, pad_gain=0.6, harp_vary=True),
        dict(name="A2", melody="A", prog=[0, 3, 6, 0, 0, 3, 4, 0], lead="flute", drum=True, harp_vary=True),
    ]),
    # Otoño: La eólico; las cuerdas cantan la melodía, el arpa acompaña.
    "otono": dict(seed=41, root=57, mode="aeolian", bpm=76, units=8, lo=0, hi=9, start=4, sections=[
        dict(name="intro", prog=[0, 5, 2, 6], pad=True, pad_gain=0.8),
        dict(name="A", prog=[0, 5, 2, 6, 0, 3, 4, 0], lead="strings", lead_oct=0, pad=False),
        dict(name="B", prog=[5, 2, 6, 0, 5, 3, 4, 4], lead="flute", lead_oct=0, pad=True, pad_gain=0.6, harp_vary=True),
        dict(name="A2", melody="A", prog=[0, 5, 2, 6, 0, 3, 4, 0], lead="strings", pad=True, pad_gain=0.5),
    ]),
    # Invierno: Mi eólico, lento y con aire; arpa de a negras, campanas y bordón.
    "invierno": dict(seed=53, root=64, mode="aeolian", bpm=58, units=8, lo=0, hi=9, start=4, sections=[
        dict(name="intro", prog=[0, 5, 3, 0], harp_step=2, drone=True, bells=True),
        dict(name="A", prog=[0, 5, 3, 4, 0, 5, 6, 0], lead="bell", harp_step=2, pad=True, pad_gain=0.9, drone=True),
        dict(name="B", prog=[3, 0, 5, 4, 3, 0, 4, 0], lead="flute", lead_oct=-1, harp_step=2, pad=True, pad_gain=0.7),
        dict(name="A2", melody="A", prog=[0, 5, 3, 4, 0, 5, 6, 0], lead="bell", harp_step=2, drone=True, bells=True),
    ]),
    # ── Segundas piezas: más variedad en estaciones largas ──────────────────
    # Primavera B, "Brotes": Do jónico a 4/4, flauta y arpa que cambia de figura.
    "primavera_b": dict(seed=29, root=60, mode="ionian", bpm=92, units=8, lo=0, hi=9, start=4, sections=[
        dict(name="intro", prog=[0, 3, 4, 0], harp_vary=True),
        dict(name="A", prog=[0, 5, 3, 4, 0, 5, 3, 0], lead="flute", harp_vary=True),
        dict(name="B", prog=[3, 4, 2, 5, 3, 4, 4, 0], lead="strings", pad=True, pad_gain=0.6),
        dict(name="A2", melody="A", prog=[0, 5, 3, 4, 0, 5, 3, 0], lead="flute", pad=True, pad_gain=0.4),
    ]),
    # Verano B, "Redes al sol": Sol mixolidio, reel a 4/4 con bodhrán.
    "verano_b": dict(seed=43, root=67, mode="mixolydian", bpm=124, units=8, lo=-1, hi=8, start=2,
        drum_pattern=[(0, True, 0.5), (2, False, 0.22), (4, True, 0.42), (6, False, 0.22)], sections=[
        dict(name="intro", prog=[0, 6, 0, 4], drum=True, drum_gain=0.6),
        dict(name="A", prog=[0, 6, 3, 0, 0, 6, 4, 0], lead="flute", drum=True),
        dict(name="B", prog=[3, 0, 6, 4, 3, 0, 4, 0], lead="flute", drum=True, pad=True, pad_gain=0.5, harp_vary=True),
        dict(name="A2", melody="A", prog=[0, 6, 3, 0, 0, 6, 4, 0], lead="flute", drum=True, harp_vary=True),
    ]),
    # Otoño B, "Humo de turba": Re eólico a 6/8 lento, las cuerdas solas y la flauta en B.
    "otono_b": dict(seed=47, root=62, mode="aeolian", bpm=66, units=6, lo=-1, hi=8, start=2, sections=[
        dict(name="intro", prog=[0, 5, 6, 0], pad=True, pad_gain=0.7, drone=True),
        dict(name="A", prog=[0, 5, 2, 6, 0, 3, 6, 0], lead="strings", drone=True),
        dict(name="B", prog=[2, 6, 5, 4, 2, 6, 4, 0], lead="flute", pad=True, pad_gain=0.6, harp_vary=True),
        dict(name="A2", melody="A", prog=[0, 5, 2, 6, 0, 3, 6, 0], lead="strings", pad=True, pad_gain=0.4),
    ]),
    # Invierno B, "Hielo en el puerto": Si eólico, el arpa canta sola sobre el bordón.
    "invierno_b": dict(seed=59, root=59, mode="aeolian", bpm=54, units=8, lo=0, hi=9, start=4, sections=[
        dict(name="intro", prog=[0, 3, 5, 0], harp_step=4, drone=True, bells=True),
        dict(name="A", prog=[0, 3, 5, 6, 0, 3, 4, 0], lead="harp", harp_step=4, harp_gain=0.6, drone=True, pad=True, pad_gain=0.6),
        dict(name="B", prog=[5, 2, 3, 4, 5, 2, 4, 0], lead="bell", harp_step=2, pad=True, pad_gain=0.8),
        dict(name="A2", melody="A", prog=[0, 3, 5, 6, 0, 3, 4, 0], lead="harp", harp_step=4, harp_gain=0.6, drone=True, bells=True),
    ]),
}

# Velas negras: Do frigio, pulso de bodhrán y cuerdas graves. Bucle de 8 compases.
# El grado 4 (Sol-Si♭-Re♭) es disminuido a propósito: la tensión antes de volver a Do.
VELAS = dict(seed=67, root=60, mode="phrygian", bpm=88, units=8, lo=-3, hi=5, start=0,
    drum_pattern=[(0, True, 0.75), (3, True, 0.45), (4, True, 0.6), (6, False, 0.3), (7, False, 0.22)],
    final=False, tail=0.0, sections=[
    dict(name="L", prog=[0, 1, 0, 6, 0, 1, 5, 4], lead="strings", lead_oct=-1, harp=True, harp_step=2, harp_gain=0.8,
         drone=True, drum=True, pad=True, pad_gain=1.2),
])

def velas_negras():
    # Tres vueltas seguidas; se queda la del medio (la reverberación ya trae la cola).
    spec = dict(VELAS)
    sec = spec["sections"][0]
    spec["sections"] = [sec, dict(sec, melody="L"), dict(sec, melody="L")]
    tr, bar_s = render_piece(spec)
    loop = len(sec["prog"]) * bar_s
    finish("velas_negras", tr, (loop, 2 * loop))

if __name__ == "__main__":
    for name, spec in PIECES.items():
        if ONLY and name not in ONLY: continue
        spec["name"] = name
        tr, _ = render_piece(spec)
        finish(name, tr)
    if not ONLY or "velas_negras" in ONLY:
        velas_negras()
    ir = os.path.join(OUT, "_sala.wav")
    if os.path.exists(ir): os.remove(ir)
    print("MUSICA_LISTA")
