"""Texturas de la interfaz de Salmar: madera, bronce y pergamino (todo local, numpy).

Blender -b --python salmar_ui_texturas.py -- <carpeta_salida>

Genera texturas para StyleBoxTexture con 9-slice (los márgenes van en UITheme.gd):
  ui_madera.png        panel de madera oscura con marco biselado, filete de bronce y
                       esquineras de bronce con remache (margen 22 px)
  ui_seccion.png       hueco de madera más oscura con sombra interior (margen 8 px)
  ui_boton*.png        placa de madera para botones: normal, encima y apretado (margen 10 px)
  ui_pergamino.png     hoja de pergamino con fibras, bordes quemados e irregulares (margen 40 px)
"""
import bpy, os, sys, math
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/ui"
os.makedirs(OUT, exist_ok=True)

def blur(a, r):
    out = a.copy()
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0)] * out.ndim; pad[axis] = (r, r)
            p = np.pad(out, pad, mode="wrap")
            c = np.cumsum(p, axis=axis)
            zs = list(c.shape); zs[axis] = 1
            c = np.concatenate([np.zeros(zs, dtype=c.dtype), c], axis=axis)
            n = out.shape[axis]
            out = (np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis) - np.take(c, np.arange(0, n), axis=axis)) / (2 * r + 1)
    return out

def noise(h, w, sy, sx, seed):
    """Ruido suave anisótropo (sy, sx = tamaño de celda en y y en x)."""
    rng = np.random.default_rng(seed)
    n = rng.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    n = np.kron(n, np.ones((sy, sx), dtype=np.float32))[:h, :w]
    return blur(n, max(min(sy, sx) // 2, 1))

def wood(h, w, seed, base, dark, plank=48):
    """Madera de tablas horizontales con veta."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    warp = noise(h, w, 6, 48, seed) * 10.0
    grain = 0.5 + 0.5 * np.sin((yy + warp) * 0.55 + noise(h, w, 2, 64, seed + 1) * 4.0)
    fine = noise(h, w, 1, 24, seed + 2)
    rng = np.random.default_rng(seed + 3)
    tone = np.ones((h, w), dtype=np.float32)
    for i in range(h // plank + 1):
        tone[i * plank:(i + 1) * plank] = rng.uniform(0.86, 1.1)
    seam = (((yy.astype(int) % plank) == 0) | ((yy.astype(int) % plank) == plank - 1)).astype(np.float32)
    t = np.clip(grain * 0.55 + fine * 0.45, 0, 1)[..., None]
    rgb = (np.array(dark) * (1 - t) + np.array(base) * t) * tone[..., None]
    rgb = rgb * (1 - seam[..., None] * 0.55)
    return rgb

def frame_mask(h, w, inset, width):
    """1 sobre un marco rectangular de ancho `width` a `inset` px del borde."""
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)).astype(np.float32)
    return ((d >= inset) & (d < inset + width)).astype(np.float32), d

BRONZE = np.array([0.66, 0.49, 0.24])
BRONZE_HI = np.array([0.92, 0.76, 0.44])

def bronze_corner(rgb, alpha, cx, cy, size, flip_x, flip_y):
    """Esquinera en L de bronce con remache."""
    h, w = alpha.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    lx = (xx - cx) * (-1 if flip_x else 1)
    ly = (yy - cy) * (-1 if flip_y else 1)
    arm = 7
    m = (((lx >= 0) & (lx < size) & (ly >= 0) & (ly < arm)) | ((ly >= 0) & (ly < size) & (lx >= 0) & (lx < arm))).astype(np.float32)
    shade = np.clip(1.0 - (lx + ly) / (size * 2.2), 0.55, 1.0)
    col = BRONZE * shade[..., None]
    rgb[:] = rgb * (1 - m[..., None]) + col * m[..., None]
    # remache
    r = np.sqrt((lx - arm / 2) ** 2 + (ly - arm / 2) ** 2)
    rv = (r < 2.6).astype(np.float32)
    rgb[:] = rgb * (1 - rv[..., None]) + BRONZE_HI * rv[..., None]

def panel_madera(S=192, margin=22, seed=1):
    rgb = wood(S, S, seed, (0.27, 0.17, 0.09), (0.12, 0.07, 0.04))
    rgb *= 0.78                                             # interior más oscuro: que el texto se lea
    fr, d = frame_mask(S, S, 0, margin)
    edge = wood(S, S, seed + 7, (0.33, 0.21, 0.11), (0.15, 0.09, 0.05), plank=S)
    # bisel del marco: luz arriba-izquierda, sombra abajo-derecha
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    bevel = np.where(xx + yy < S, 1.12, 0.78)
    rgb = rgb * (1 - fr[..., None]) + edge * bevel[..., None] * fr[..., None]
    # sombra del marco sobre el interior
    inner_sh = np.clip(1 - (d - margin) / 8.0, 0, 1) * (d >= margin)
    rgb *= (1 - inner_sh[..., None] * 0.45)
    # filete de bronce
    fil, _ = frame_mask(S, S, margin - 6, 2)
    rgb = rgb * (1 - fil[..., None]) + BRONZE * fil[..., None]
    out_line, _ = frame_mask(S, S, 0, 1)
    rgb *= (1 - out_line[..., None] * 0.6)
    alpha = np.ones((S, S), dtype=np.float32) * 0.97
    for fx, fy, cx, cy in ((False, False, 3, 3), (True, False, S - 4, 3), (False, True, 3, S - 4), (True, True, S - 4, S - 4)):
        bronze_corner(rgb, alpha, cx, cy, 18, fx, fy)
    return np.dstack([np.clip(rgb, 0, 1), alpha])

def seccion(S=64, margin=8, seed=3):
    rgb = wood(S, S, seed, (0.17, 0.11, 0.06), (0.08, 0.05, 0.03), plank=S) * 0.85
    _, d = frame_mask(S, S, 0, 1)
    sh = np.clip(1 - d / 6.0, 0, 1)
    rgb *= (1 - sh[..., None] * 0.55)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    hi = ((yy >= S - 2) | (xx >= S - 2)).astype(np.float32)          # luz abajo-derecha: hundido
    rgb = rgb * (1 - hi[..., None] * 0.5) + np.array([0.45, 0.34, 0.2]) * hi[..., None] * 0.5
    fil, _ = frame_mask(S, S, 0, 1)
    rgb = rgb * (1 - fil[..., None] * 0.6) + BRONZE * fil[..., None] * 0.6
    return np.dstack([np.clip(rgb, 0, 1), np.ones((S, S), dtype=np.float32) * 0.9])

def boton(state, S=48, seed=5):
    base = {"normal": (0.36, 0.23, 0.12), "hover": (0.46, 0.30, 0.15), "press": (0.24, 0.15, 0.08)}[state]
    rgb = wood(S, S, seed, base, tuple(c * 0.5 for c in base), plank=S)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    _, d = frame_mask(S, S, 0, 1)
    bev = np.clip(1 - d / 4.0, 0, 1)
    light = np.where(xx + yy < S, 1.0, -1.0) * (1 if state != "press" else -1)
    rgb = rgb * (1 + bev[..., None] * 0.35 * light[..., None])
    border = BRONZE_HI if state == "hover" else BRONZE * 0.8
    fil, _ = frame_mask(S, S, 0, 2 if state == "hover" else 1)
    rgb = rgb * (1 - fil[..., None]) + border * fil[..., None]
    return np.dstack([np.clip(rgb, 0, 1), np.ones((S, S), dtype=np.float32)])

def viga(S=64, seed=11):
    """Viga para barras finas: tablas con un filete de bronce abajo y sombra arriba."""
    rgb = wood(S, S, seed, (0.24, 0.15, 0.08), (0.10, 0.06, 0.035), plank=S) * 0.8
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    top = np.clip(1 - yy / 5.0, 0, 1)
    rgb *= (1 - top[..., None] * 0.5)
    fil = ((yy >= S - 4) & (yy < S - 2)).astype(np.float32)
    rgb = rgb * (1 - fil[..., None]) + BRONZE * fil[..., None]
    dark = (yy >= S - 2).astype(np.float32)
    rgb *= (1 - dark[..., None] * 0.7)
    return np.dstack([np.clip(rgb, 0, 1), np.ones((S, S), dtype=np.float32) * 0.96])

def pergamino(S=256, margin=40, seed=9):
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    fibers = noise(S, S, 1, 18, seed) * 0.5 + noise(S, S, 18, 1, seed + 1) * 0.2 + noise(S, S, 8, 8, seed + 2) * 0.3
    base = np.array([0.86, 0.79, 0.62]); burnt = np.array([0.48, 0.33, 0.17])
    _, d = frame_mask(S, S, 0, 1)
    rough = noise(S, S, 4, 4, seed + 3) * 14.0
    t = np.clip(1 - (d - rough * 0.4) / 34.0, 0, 1) ** 1.6
    rgb = base * (0.9 + fibers[..., None] * 0.18)
    rgb = rgb * (1 - t[..., None]) + burnt * t[..., None]
    # mancha suave al centro y algunas manchas de humedad
    blot = np.clip(noise(S, S, 48, 48, seed + 4) - 0.55, 0, 1) * 0.5
    rgb *= (1 - blot[..., None] * 0.25)
    alpha = np.clip((d - rough * 0.35 - 1.5) / 2.5, 0, 1)        # borde irregular
    return np.dstack([np.clip(rgb, 0, 1), alpha])

def tira(S=64, seed=13):
    """Tira de pergamino para avisos: bordes quemados finos (margen 10 px)."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    fibers = noise(S, S, 1, 12, seed) * 0.5 + noise(S, S, 6, 6, seed + 1) * 0.5
    base = np.array([0.84, 0.77, 0.60]); burnt = np.array([0.50, 0.35, 0.18])
    _, d = frame_mask(S, S, 0, 1)
    rough = noise(S, S, 3, 3, seed + 2) * 4.0
    t = np.clip(1 - (d - rough * 0.4) / 8.0, 0, 1) ** 1.5
    rgb = base * (0.92 + fibers[..., None] * 0.14)
    rgb = rgb * (1 - t[..., None]) + burnt * t[..., None]
    alpha = np.clip((d - rough * 0.3 - 0.5) / 1.5, 0, 1) * 0.97
    return np.dstack([np.clip(rgb, 0, 1), alpha])

# ── El pase de arte del 8.2 (docs/referencias/fase8/clima_8.2.jpg) ──────────────

IRON = np.array([0.20, 0.19, 0.18])
IRON_HI = np.array([0.46, 0.44, 0.41])
STEEL = np.array([0.55, 0.59, 0.63])
STEEL_HI = np.array([0.84, 0.88, 0.92])

def _rivet(rgb, cx, cy, r, base, hi):
    """Un remache: un botón con luz arriba a la izquierda."""
    h, w = rgb.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    m = np.clip(r + 0.5 - d, 0, 1)
    lit = np.clip(1.0 - np.sqrt((xx - cx + r * 0.4) ** 2 + (yy - cy + r * 0.4) ** 2) / (r * 1.3), 0, 1)
    col = base * (0.7 + 0.3 * lit[..., None]) + hi * (lit[..., None] ** 2) * 0.6
    rgb[:] = rgb * (1 - m[..., None]) + col * m[..., None]

def barra(S=96, margin=16, seed=21):
    """La barra de arriba (panel 1): madera oscura con un marco de hierro, el filete de bronce por dentro
    y remaches en las esquinas (9-slice, margen 16 px)."""
    rgb = wood(S, S, seed, (0.25, 0.16, 0.085), (0.11, 0.065, 0.035)) * 0.8
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    iron, d = frame_mask(S, S, 0, 5)
    bevel = np.where(xx + yy < S, 1.15, 0.8)
    rgb = rgb * (1 - iron[..., None]) + IRON * bevel[..., None] * iron[..., None]
    hil, _ = frame_mask(S, S, 1, 1)
    rgb = rgb * (1 - hil[..., None] * 0.6) + IRON_HI * hil[..., None] * 0.6
    fil, _ = frame_mask(S, S, 7, 2)
    rgb = rgb * (1 - fil[..., None]) + BRONZE * fil[..., None]
    sh = np.clip(1 - (d - 9) / 6.0, 0, 1) * (d >= 9)
    rgb *= (1 - sh[..., None] * 0.4)
    for cx, cy in ((10, 10), (S - 11, 10), (10, S - 11), (S - 11, S - 11)):
        _rivet(rgb, cx, cy, 3.2, IRON, IRON_HI)
    return np.dstack([np.clip(rgb, 0, 1), np.ones((S, S), dtype=np.float32)])

def _curl(mask, cx, cy, r, th, a0, a1, w, h):
    """Un trazo en arco (la voluta), de a0 a a1 (radianes), de grosor th."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xx - cx, yy - cy
    d = np.sqrt(dx ** 2 + dy ** 2)
    ang = np.mod(np.arctan2(dy, dx) - a0, 2 * np.pi)
    span = np.mod(a1 - a0, 2 * np.pi)
    m = np.clip(th / 2 + 0.5 - np.abs(d - r), 0, 1) * (ang <= span)
    np.maximum(mask, m, out=mask)

def divisor(W=28, H=80):
    """El divisor entre grupos de la barra (las uniones de la referencia): un poste de bronce con una
    voluta arriba y otra abajo, y un rombo en el medio."""
    m = np.zeros((H, W), dtype=np.float32)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cx = W / 2 - 0.5
    m = np.maximum(m, np.clip(2.6 - np.abs(xx - cx), 0, 1) * ((yy > 14) & (yy < H - 14)))   # el poste
    for top in (True, False):   # las volutas: dos rulos que se abren desde el poste
        y0 = 12 if top else H - 13
        for sgn in (-1, 1):
            _curl(m, cx + sgn * 6.5, y0, 5.5, 2.4, 0.0, 2 * np.pi * 0.85, W, H)
        m = np.maximum(m, np.clip(3.0 - np.abs(xx - cx), 0, 1) * (np.abs(yy - y0) < 6))
    dia = np.clip(5.5 - (np.abs(xx - cx) + np.abs(yy - H / 2) * 0.8), 0, 1)   # el rombo
    m = np.maximum(m, dia)
    lit = np.clip(1.0 - (xx - cx + 3) / 10.0, 0.55, 1.15)
    rgb = BRONZE[None, None, :] * lit[..., None] + BRONZE_HI * (dia[..., None] ** 2) * 0.4
    shadow = np.roll(np.roll(m, 1, 0), 1, 1) * 0.5
    a = np.maximum(m, shadow)
    rgb = rgb * (m[..., None] > 0.01) + np.array([0.05, 0.03, 0.02]) * ((m < 0.01) & (shadow > 0))[..., None]
    return np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])

def aro(S=128, kind="bronce"):
    """El aro de una medalla (la estación y el clima): transparente adentro. Bronce con puntas de
    estrella (la estación) o acero con remaches (el clima)."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    c = S / 2 - 0.5
    dx, dy = xx - c, yy - c
    d = np.sqrt(dx ** 2 + dy ** 2)
    r_out, r_in = S * 0.43, S * 0.355
    ring = np.clip(r_out + 0.5 - d, 0, 1) * np.clip(d - r_in + 0.5, 0, 1)
    base, hi = (STEEL, STEEL_HI) if kind == "acero" else (BRONZE, BRONZE_HI)
    lit = np.clip(0.75 - (dx + dy) / (S * 0.9), 0.45, 1.2)
    rgb = base[None, None, :] * lit[..., None]
    groove = np.clip(1.2 - np.abs(d - (r_in + r_out) / 2), 0, 1) * 0.35   # una ranura en el medio del aro
    rgb = rgb * (1 - groove[..., None])
    rim = np.clip(1.0 - np.abs(d - r_in), 0, 1) * 0.6 + np.clip(1.0 - np.abs(d - r_out), 0, 1) * 0.4
    rgb = rgb * (1 - rim[..., None]) + np.array([0.08, 0.05, 0.03]) * rim[..., None]
    a = ring.copy()
    if kind == "liso":   # el del retrato (panel 6): el aro solo, un poco más fino
        pass
    elif kind == "bronce":   # ocho puntas de estrella hacia afuera, como la brújula de la referencia
        ang = np.arctan2(dy, dx)
        for k in range(8):
            t = k * np.pi / 4
            da = np.abs(np.mod(ang - t + np.pi, 2 * np.pi) - np.pi)
            tip = np.clip((S * 0.5 - 1 - d) / (S * 0.07), 0, 1) * (d > r_out - 2) * (da < (0.22 * (1 - (d - r_out) / (S * 0.08))))
            a = np.maximum(a, tip)
            rgb = rgb * (1 - tip[..., None]) + base * 0.85 * tip[..., None] + hi * 0.15 * tip[..., None]
    else:   # seis remaches sobre el aro de acero
        for k in range(6):
            t = k * np.pi / 3 + np.pi / 6
            _rivet(rgb, c + np.cos(t) * (r_in + r_out) / 2, c + np.sin(t) * (r_in + r_out) / 2, 2.6, IRON_HI, STEEL_HI)
    return np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])

def boton_redondo(state, S=64):
    """Los botones de la velocidad (panel 1): un aro de bronce con el centro de madera; el activo se
    prende naranja por dentro."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    c = S / 2 - 0.5
    dx, dy = xx - c, yy - c
    d = np.sqrt(dx ** 2 + dy ** 2)
    r_out, r_in = S * 0.47, S * 0.38
    disk = np.clip(r_out + 0.5 - d, 0, 1)
    center = wood(S, S, 31, (0.28, 0.18, 0.09), (0.13, 0.08, 0.04), plank=S) * 0.85
    lit = np.clip(0.8 - (dx + dy) / (S * 1.1), 0.5, 1.25)
    ringm = np.clip(d - r_in + 0.5, 0, 1)
    bronze = (BRONZE_HI if state == "encima" else BRONZE)[None, None, :] * lit[..., None]
    rgb = center * (1 - ringm[..., None]) + bronze * ringm[..., None]
    inner_sh = np.clip(1 - (r_in - d) / 5.0, 0, 1) * (d < r_in)
    rgb *= (1 - inner_sh[..., None] * 0.45)
    if state == "activo":   # el brillo naranja de la referencia: el centro prendido y un halo en el aro
        glow = (np.clip(1 - d / r_in, 0, 1) ** 0.6) * 0.85
        inside = (d < r_in)[..., None]
        lit_in = rgb * (1 - glow[..., None]) + np.array([0.98, 0.58, 0.18]) * glow[..., None]
        rgb = np.where(inside, lit_in, rgb)
        halo = np.clip(1.0 - np.abs(d - r_out) / 2.0, 0, 1) * 0.5
        rgb = rgb + np.array([1.0, 0.75, 0.35]) * halo[..., None]
    rim = np.clip(1.0 - np.abs(d - r_out + 0.5), 0, 1) * 0.7
    rgb = rgb * (1 - rim[..., None]) + np.array([0.08, 0.05, 0.03]) * rim[..., None]
    return np.dstack([np.clip(rgb, 0, 1), disk])

def engranaje(S=64):
    """El engranaje de Ajustes (panel 1): bronce, diez dientes y el agujero del eje."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    c = S / 2 - 0.5
    dx, dy = xx - c, yy - c
    d = np.sqrt(dx ** 2 + dy ** 2)
    ang = np.arctan2(dy, dx)
    teeth = (np.cos(ang * 10) > 0.25).astype(np.float32)
    r_body, r_tooth, r_hole = S * 0.32, S * 0.44, S * 0.12
    shape = np.clip(r_body + 0.5 - d, 0, 1) + teeth * np.clip(r_tooth + 0.5 - d, 0, 1) * (d >= r_body - 1)
    shape = np.clip(shape, 0, 1) * np.clip(d - r_hole + 0.5, 0, 1)
    lit = np.clip(0.85 - (dx + dy) / (S * 0.9), 0.5, 1.25)
    rgb = BRONZE[None, None, :] * lit[..., None]
    inner = np.clip(1.0 - np.abs(d - S * 0.22), 0, 1) * 0.35
    rgb = rgb * (1 - inner[..., None])
    return np.dstack([np.clip(rgb, 0, 1), shape])

def save(a, name):
    h, w = a.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels[:] = np.flipud(a).astype(np.float32).ravel()
    img.filepath_raw = os.path.join(OUT, name + ".png"); img.file_format = "PNG"
    img.save(); bpy.data.images.remove(img)
    print("TEXTURA", name)

save(panel_madera(), "ui_madera")
save(seccion(), "ui_seccion")
for st, nm in (("normal", "ui_boton"), ("hover", "ui_boton_encima"), ("press", "ui_boton_apretado")):
    save(boton(st), nm)
save(pergamino(), "ui_pergamino")
save(viga(), "ui_viga")
save(barra(), "ui_barra")
save(divisor(), "ui_divisor")
save(aro(kind="bronce"), "ui_aro_bronce")
save(aro(kind="acero"), "ui_aro_acero")
save(aro(kind="liso"), "ui_aro_liso")
for st in ("normal", "encima", "activo"):
    save(boton_redondo(st), "ui_boton_redondo" + ("" if st == "normal" else "_" + st))
save(engranaje(), "ui_engranaje")
save(tira(), "ui_tira")
print("TEXTURAS_LISTAS")
