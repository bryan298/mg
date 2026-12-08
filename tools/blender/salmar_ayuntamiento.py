# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el ayuntamiento en sus cinco niveles y su obra (docs/AYUNTAMIENTO.md; referencia del usuario:
#  docs/referencias/ayuntamiento/ayuntamiento_1.jpg, paneles 1 a 5 y la etapa del medio del panel 7).
#  Se copia la IMAGEN (formas, colores, proporciones), no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_ayuntamiento.py -- <carpeta_salida> [render|solo_fotos] [pieza …]
#    … -- assets/buildings/salmar render                         (todas, con fotos)
#    … -- assets/buildings/salmar render ayuntamiento_3          (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_ayuntamiento_render/ (nunca
#  a la carpeta de salida); con `solo_fotos`, solo las fotos de los glb que ya están. Ahí queda también
#  medidas.json: por pieza, los triángulos, la caja entera, el alto y lo que toca el suelo (los vértices a
#  menos de 0,3 m), partido en el cuerpo (tiene que caber en 6,4 × 4,2) y lo de adelante (escalones y
#  porche: hasta 0,9 m más al frente).
#  Fotos por pieza: _ref (de adelante a la izquierda, como la referencia), _34 (de adelante a la derecha),
#  _juego (la cámara del juego sin girar, a 45°) y _arriba (la planta con el sólido en rojo y la franja de
#  adelante en naranja); niveles.png, los seis en fila.
#
#  La planta es la MISMA en los cinco niveles (el edificio se mejora en el lugar y el juego usa un solo
#  sólido): todo lo que toca el suelo dentro de 6,4 (X) × 4,2 (Y) centrado; los escalones y el porche
#  salen hasta 0,9 m más al frente (−Y). Por eso la cumbrera va a lo largo del frente (X) en los cinco y
#  la puerta en la pared larga de adelante; en la referencia, los niveles 3 a 5 tienen la puerta en el
#  hastial, que acá daría un frontón de 6,4 m sobre una nave de 4,2: el 4 lleva el reloj en un hastial
#  cruzado sobre la puerta y el 5 el campanario adelante, sobre la puerta.
#  - ayuntamiento_1  "Casa comunal": la cabaña de troncos (las cabezas cruzadas en las esquinas), techo de
#                    paja en hileras con los cabios cruzados asomando en la cumbrera, la puerta al medio,
#                    la campanita en su brazo a la izquierda y el tablero de avisos a la derecha, la
#                    ventanita en el hastial izquierdo.
#  - ayuntamiento_2  "Salón del pueblo": zócalo de piedra, revoque blanco con entramado, techo de paja con
#                    los cabios cruzados, ventanas con postigos, el porche de madera con su techito y los
#                    escalones, la espadaña con la campana en la punta derecha de la cumbrera y el
#                    estandarte en su palo a la derecha.
#  - ayuntamiento_3  "Ayuntamiento": dos pisos de entramado sobre zócalo de piedra, el de arriba volado,
#                    techo de tejas rojas, la torrecita con la campana y el chapitel rojo en la punta
#                    izquierda de la cumbrera, ventanas emplomadas y los escalones de piedra a la puerta.
#  - ayuntamiento_4  "Gran ayuntamiento": planta baja de piedra con la puerta en arco y dos faroles, el
#                    piso de arriba de entramado (volado), techo de tejas rojas con la chimenea atrás a la
#                    derecha y el reloj en el hastial cruzado del frente.
#  - ayuntamiento_5  "Salón del concejo": todo de piedra gris, ventanas ojivales, contrafuertes, techo de
#                    pizarra gris azulada, el campanario de piedra adelante (la puerta en arco abajo, la
#                    campana arriba, el chapitel y la veleta), la escalinata con sus pretiles, los dos
#                    estandartes a los lados y la cruz en el hastial de atrás.
#  - armazon_ayuntamiento: la casa comunal a medio hacer (el panel 7, la etapa del medio): la hilada de
#                    piedra, los troncos a media altura con los vanos de la puerta y la ventana, los cabios
#                    en A con la cumbrera y sin paja, la escalera, y adentro los troncos esperando y el
#                    cajón con las herramientas.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot), el origen en el medio de la
#  planta al ras del suelo. No depende de ningún otro script: los ayudantes están copiados de
#  salmar_curandera.py, salmar_talleres_a.py y salmar_talleres_b.py, en versión liviana (troncos de seis
#  caras con las tapas de otro material; paja, tejas y pizarra en hileras de placas con la cara de arriba
#  y el canto) para quedar en ~3.000 triángulos por pieza.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = "/tmp/salmar_ayuntamiento_render"
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py, salmar_curandera.py, salmar_talleres_a.py y salmar_talleres_b.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Piedra_Clara": (0.69, 0.69, 0.67), "Piedra_Esquina": (0.79, 0.78, 0.75), "Mortero": (0.58, 0.56, 0.52),
    "Piedra_Azul": (0.60, 0.62, 0.66), "Roca_Clara": (0.68, 0.69, 0.70),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24), "Bronce": (0.62, 0.45, 0.22),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Revoque": (0.92, 0.88, 0.78), "Viga": (0.33, 0.22, 0.14),
    "Teja": (0.84, 0.38, 0.20), "Teja_Clara": (0.89, 0.45, 0.25), "Teja_Osc": (0.73, 0.31, 0.17), "Teja_Canal": (0.48, 0.19, 0.11),
    "Ventana_Luz": (1.0, 0.62, 0.26), "Ladrillo": (0.62, 0.33, 0.24), "Hollin": (0.17, 0.15, 0.14),
    # el ayuntamiento
    "Campana": (0.80, 0.60, 0.24),                                   # la campana de bronce dorado del panel
    "Papel": (0.93, 0.89, 0.76), "Papel_Osc": (0.84, 0.78, 0.62),     # los avisos del tablero
    "Vidrio_Osc": (0.21, 0.25, 0.30), "Plomo": (0.58, 0.60, 0.60),    # las ventanas emplomadas
    "Pizarra_Azul": (0.38, 0.42, 0.50), "Pizarra_Azul_Clara": (0.46, 0.50, 0.58), "Pizarra_Azul_Osc": (0.27, 0.30, 0.37),
    "Tela_Crema": (0.92, 0.86, 0.70), "Tela_Roja": (0.70, 0.20, 0.14), "Escudo": (0.80, 0.52, 0.20),
    "Reloj": (0.94, 0.90, 0.78),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Campana": (0.35, 0.75), "Bronce": (0.4, 0.6), "Vidrio_Osc": (0.25, 0.0)}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    rough, metal = FINISH.get(n, (0.9, 0.0))
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); ACC.d.clear()

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

def cyl(r, depth, loc, mat, verts=7, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat))
    return o

def mesh_obj(name, verts, faces, mat):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def _fix_normals(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free(); o.data.update()

def beam(a, b, r, mat, verts=4):
    """Un palo de `a` a `b` (puntos 3D); de 4 caras por defecto (12 triángulos)."""
    a = Vector(a); b = Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M(mat))
    return o

def obox(P0, P1, n, w, d, mat, name="tabla"):
    """Una tabla o una viga de P0 a P1 (el eje), de `w` de ancho y `d` de grueso hacia `n` (la cara: n
    queda perpendicular al eje; el ancho va de costado, eje × n). Centrada en el eje (de salmar_talleres_b.py)."""
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized(); n = Vector(n)
    n = (n - n.dot(t) * t).normalized(); s = t.cross(n).normalized()
    hw, hd = s * (w / 2), n * (d / 2)
    vs = [a - hw - hd, a + hw - hd, a + hw + hd, a - hw + hd, b - hw - hd, b + hw - hd, b + hw + hd, b - hw + hd]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    o = mesh_obj(name, vs, fs, mat); _fix_normals(o)
    return o

def prism(outline, y0, y1, mat, name="prisma"):
    """Un prisma a lo largo de Y: `outline` es el contorno [(x, z)] (convexo o casi), de `y0` a `y1`."""
    n = len(outline)
    verts = [(x, y0, z) for (x, z) in outline] + [(x, y1, z) for (x, z) in outline]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def prism_x(outline, x0, x1, mat, name="prisma"):
    """Un prisma a lo largo de X: `outline` es el contorno [(y, z)]."""
    n = len(outline)
    verts = [(x0, y, z) for (y, z) in outline] + [(x1, y, z) for (y, z) in outline]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def lathe(profile, mat, sides=8, name="torno"):
    """Un sólido de revolución sobre Z: `profile` es [(radio, z)]; los de radio 0 cierran con un abanico."""
    verts, faces, rings = [], [], []
    for (r, z) in profile:
        if r < 1e-6:
            rings.append([len(verts)]); verts.append((0.0, 0.0, z))
        else:
            ring = []
            for k in range(sides):
                a = math.tau * k / sides
                ring.append(len(verts)); verts.append((math.cos(a) * r, math.sin(a) * r, z))
            rings.append(ring)
    for A, B in zip(rings, rings[1:]):
        if len(A) == 1 and len(B) == 1: continue
        if len(A) == 1:
            for k in range(sides): faces.append((A[0], B[(k + 1) % sides], B[k]))
        elif len(B) == 1:
            for k in range(sides): faces.append((A[k], A[(k + 1) % sides], B[0]))
        else:
            for k in range(sides): faces.append((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def placed(fn, loc=(0, 0, 0), yaw=0.0):
    """Arma algo con `fn` alrededor del origen y lo lleva a `loc`, girado `yaw` (sobre Z). Lo que fn
    agrega al acumulador ACC también se mueve."""
    before = set(bpy.context.scene.objects)
    mark = ACC.mark()
    out = fn()
    bpy.context.view_layer.update()
    R = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(yaw, 4, "Z")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = R @ o.matrix_world
    ACC.transform_since(mark, R)
    return out

# ── El acumulador: muchas caras sueltas juntas, una malla por material ──────
class Acc:
    """Las placas de los techos y los troncos: caras con el sentido elegido (`want`, la normal hacia
    afuera), sin un objeto por pieza. Las mallas abiertas (las placas) no se recalculan: la normal la
    pone `want`, que es lo que ve Godot con la cara de atrás descartada."""
    def __init__(self): self.d = {}
    def mark(self): return {m: len(V) for m, (V, F) in self.d.items()}
    def transform_since(self, mark, R):
        for m, (V, F) in self.d.items():
            for i in range(mark.get(m, 0), len(V)): V[i] = R @ V[i]
    def poly(self, mat, pts, want=None):
        pts = [Vector(p) for p in pts]
        if want is not None:
            nrm = Vector((0.0, 0.0, 0.0))
            for i in range(len(pts)):   # la normal de Newell
                a, b = pts[i], pts[(i + 1) % len(pts)]
                nrm += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            if nrm.dot(Vector(want)) < 0: pts = pts[::-1]
        V, F = self.d.setdefault(mat, ([], []))
        o = len(V); V.extend(pts); F.append(tuple(range(o, o + len(pts))))
    def build(self, name="placas"):
        for mat, (V, F) in self.d.items():
            if V: mesh_obj(name, V, F, mat)
        self.d = {}

ACC = Acc()

def logp(a, b, r, side, cap, sides=6, spin=0.0):
    """Un tronco de seis caras de `a` a `b`, con las tapas (el corte) de otro material: 20 triángulos."""
    a, b = Vector(a), Vector(b); t = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    N = (ref - ref.dot(t) * t).normalized(); B = t.cross(N)
    ra, rb = [], []
    for k in range(sides):
        ang = spin + math.tau * k / sides
        d = math.cos(ang) * N + math.sin(ang) * B
        ra.append(a + d * r); rb.append(b + d * r)
    for k in range(sides):
        k2 = (k + 1) % sides
        ACC.poly(side, [ra[k], ra[k2], rb[k2], rb[k]], want=(ra[k] + ra[k2]) / 2 - a)
    ACC.poly(cap, ra, want=-t); ACC.poly(cap, rb, want=t)

# ── Troncos (como en salmar_obras.py, de seis caras) ─────────────────────────
def log_x(x0, x1, y, z, r, rnd):
    logp((x0, y, z), (x1, y, z), r * rnd.uniform(0.93, 1.05), "Corteza" if rnd.random() < 0.6 else "Corteza_Osc", "Tronco_Corte", 6, rnd.uniform(0, 1))

def log_y(y0, y1, x, z, r, rnd):
    logp((x, y0, z), (x, y1, z), r * rnd.uniform(0.93, 1.05), "Corteza" if rnd.random() < 0.6 else "Corteza_Osc", "Tronco_Corte", 6, rnd.uniform(0, 1))

def _cut(segs, g0, g1):
    out = []
    for (s0, s1) in segs:
        if g1 <= s0 or g0 >= s1: out.append((s0, s1)); continue
        if g0 > s0: out.append((s0, g0))
        if g1 < s1: out.append((g1, s1))
    return out

def log_walls(W, D, courses, r, rnd, gaps=None, over=0.2):
    """Paredes de troncos apilados que se cruzan en las esquinas. `gaps`: por pared ("front", "back",
    "left", "right"), [(a0, a1, k0, k1)]: el hueco de a0 a a1 en las hiladas k0 ≤ k < k1. Devuelve el alto
    de arriba de las paredes de los costados (las de los hastiales)."""
    gaps = gaps or {}
    step = 2 * r - 0.02
    def runs(a0, a1, wall, k):
        segs = [(a0, a1)]
        for (g0, g1, k0, k1) in gaps.get(wall, []):
            if k0 <= k < k1: segs = _cut(segs, g0, g1)
        return [s for s in segs if s[1] - s[0] > 0.15]
    for k in range(courses):
        z = r + k * step
        for wall, y in (("front", -D / 2), ("back", D / 2)):
            for (s0, s1) in runs(-W / 2 - over, W / 2 + over, wall, k): log_x(s0, s1, y, z, r, rnd)
        zs = z + step * 0.5
        for wall, x in (("left", -W / 2), ("right", W / 2)):
            for (s0, s1) in runs(-D / 2 - over, D / 2 + over, wall, k): log_y(s0, s1, x, zs, r, rnd)
    return r + (courses - 1) * step + r + step * 0.5

def log_gables_x(W, D, top, r, rnd, pitch_deg, out=0.0):
    """Los hastiales de troncos a los costados (±X), cada tronco recortado bajo el techo."""
    tp = math.tan(math.radians(pitch_deg)); step = 2 * r - 0.02; j = 0
    hy = D / 2 + r
    while True:
        zc = top + r - 0.02 + j * step
        half = hy - (zc + r * 0.6 - top) / tp + out
        if half < 0.3: break
        for x in (-W / 2, W / 2): log_y(-half, half, x, zc, r, rnd)
        j += 1

# ── Techos de placas: paja, tejas y pizarra ─────────────────────────────────
ROOF_KINDS = {
    # ancho de cada placa, largo de cada hilera, grueso arriba y abajo, cuánto varía el largo y el grueso,
    # cuánto pisa la hilera de abajo, el material de la base, los de la cara de arriba y los del canto
    "paja":    dict(width=0.68, course=0.7, th0=0.05, th1=0.3, jl=0.05, jt=0.035, ov=0.24, deck="Paja_Lomo", ragged=True, band=0.62,
                    tops=("Paja", "Paja", "Paja_Osc"), edges=("Paja_Lomo", "Paja_Lomo", "Paja_Osc")),
    "tejas":   dict(width=0.56, course=0.5, th0=0.02, th1=0.1, jl=0.0, jt=0.01, ov=0.07, deck="Teja_Canal",
                    tops=("Teja", "Teja", "Teja", "Teja", "Teja_Clara", "Teja_Clara", "Teja_Osc"), edges=("Teja_Osc", "Teja_Canal")),
    "pizarra": dict(width=0.52, course=0.48, th0=0.015, th1=0.075, jl=0.0, jt=0.008, ov=0.06, deck="Pizarra_Azul_Osc",
                    tops=("Pizarra_Azul", "Pizarra_Azul", "Pizarra_Azul_Clara", "Pizarra_Azul_Osc"), edges=("Pizarra_Azul_Osc",)),
    "tablas":  dict(width=0.22, course=0.6, th0=0.02, th1=0.05, jl=0.03, jt=0.008, ov=0.06, deck="Tabla_Osc",
                    tops=("Tabla", "Tabla_Media", "Tabla_Osc"), edges=("Tabla_Osc",)),
}

def shingle_slope(A, u, v, n, run, span, kind, rnd, deck=0.07, stagger=None):
    """Un agua del techo: la base (un tablero del material oscuro) y encima las hileras de placas, de A (el
    medio del borde de arriba, sobre la base) hacia abajo por `u`; `v` a lo ancho, `n` hacia afuera. Cada
    placa es la cara de arriba (más gruesa abajo: se lee el escalón de la hilera) y el canto; los costados
    solo donde se ven (las puntas de la hilera y donde la vecina es más corta). 4–6 triángulos por placa."""
    K = ROOF_KINDS[kind]
    ragged = K.get("ragged", False)   # la paja: sin trabar las hileras y cada manojo con el borde de abajo torcido
    if stagger is None: stagger = not ragged
    A, u, v, n = Vector(A), Vector(u), Vector(v), Vector(n)
    obox(A - n * (deck / 2) - u * 0.02, A + u * run - n * (deck / 2), n, span + 0.02, deck, K["deck"], name="base_techo")
    rows = max(2, round(run / K["course"])); R = run / rows
    w = K["width"]
    for k in range(rows):
        t0 = k * R
        last = k == rows - 1
        t1 = run if last else (k + 1) * R + K["ov"]
        off = w / 2 if (stagger and k % 2) else 0.0
        cuts = []
        s = -span / 2 - off
        while s < span / 2 - 1e-6:
            s0, s1 = max(s, -span / 2), min(s + w, span / 2)
            if s1 - s0 > 0.06: cuts.append((s0, s1))
            s += w
        L = [t1 + rnd.uniform(-K["jl"], K["jl"] * (0.4 if last else 1.0)) for _ in cuts]
        H = [K["th1"] + rnd.uniform(-K["jt"], K["jt"]) for _ in cuts]
        if ragged: L2 = [t + rnd.uniform(-K["jl"], K["jl"] * (0.4 if last else 1.0)) for t in L]
        else: L2 = L
        for j, (s0, s1) in enumerate(cuts):
            tt, hh = L[j], H[j]
            tr = L2[j]
            P = lambda t, s, h: A + u * t + v * s + n * h
            top = K["tops"][(k * 3 + j * 7 + rnd.randrange(3)) % len(K["tops"])] if kind != "paja" else \
                  ("Paja" if (k + (j % 5 == 2)) % 2 == 0 else "Paja_Osc")
            edge = K["edges"][(j + k) % len(K["edges"])]
            if K.get("band"):
                # la paja: cada hilera es una banda abultada; la cara de arriba se quiebra (más plana arriba,
                # más caída abajo y en el tono de sombra) y abajo el canto del fleco
                f = K["band"]
                ml, mr = t0 + (tt - t0) * f, t0 + (tr - t0) * f
                he = hh * 0.55
                ACC.poly(top, [P(t0, s0, K["th0"]), P(ml, s0, hh), P(mr, s1, hh), P(t0, s1, K["th0"])], want=n)
                ACC.poly("Paja_Osc" if top == "Paja" else "Paja_Lomo", [P(ml, s0, hh), P(tt, s0, he), P(tr, s1, he), P(mr, s1, hh)], want=n)
                ACC.poly(edge, [P(tt, s0, he), P(tt, s0, -0.005), P(tr, s1, -0.005), P(tr, s1, he)], want=u)
                prof = lambda side, mine, mm: [P(t0, side, K["th0"]), P(mm, side, hh), P(mine, side, he), P(mine, side, -0.005), P(t0, side, -0.005)]
            else:
                ACC.poly(top, [P(t0, s0, K["th0"]), P(tt, s0, hh), P(tr, s1, hh), P(t0, s1, K["th0"])], want=n)
                ACC.poly(edge, [P(tt, s0, hh), P(tt, s0, -0.005), P(tr, s1, -0.005), P(tr, s1, hh)], want=u)
                prof = lambda side, mine, mm: [P(t0, side, K["th0"]), P(mine, side, hh), P(mine, side, -0.005), P(t0, side, -0.005)]
            for side, sg, nb, mine in ((s0, -1, j - 1, tt), (s1, 1, j + 1, tr)):
                theirs = None if (nb < 0 or nb >= len(cuts)) else (L2[nb] if sg < 0 else L[nb])
                if theirs is None or theirs < mine - 0.01 or H[nb] < hh - 0.02:
                    mm = t0 + (mine - t0) * K.get("band", 1.0)
                    ACC.poly(edge, prof(side, mine, mm), want=v * sg)

def roof_x(hx, hy, top, pitch_deg, eave, over, kind, rnd, cx=0.0, cy=0.0, deck=0.07, ridge=True, sides=(-1, 1)):
    """El techo a dos aguas con la cumbrera a lo largo de X, centrado en (cx, cy): `hx` el medio largo de
    las paredes (sale `over` más a los costados), `hy` el medio ancho hasta la cara de afuera de la pared,
    `top` el alto de arriba de la pared, `eave` lo que sale el alero. Devuelve el alto de la cumbrera
    (arriba de la base, en el eje) y el del borde del alero."""
    p = math.radians(pitch_deg); tp = math.tan(p)
    Az = top + deck / math.cos(p) + hy * tp
    run = (hy + eave) / math.cos(p)
    span = 2 * (hx + over)
    for sg in sides:
        u = (0, sg * math.cos(p), -math.sin(p)); n = (0, sg * math.sin(p), math.cos(p))
        shingle_slope((cx, cy, Az), u, (1, 0, 0), n, run, span, kind, rnd, deck=deck)
    if ridge:
        x0, x1 = cx - hx - over - 0.04, cx + hx + over + 0.04
        if kind == "paja":
            prism_x([(cy - 0.32, Az - 0.1), (cy + 0.32, Az - 0.1), (cy + 0.26, Az + 0.2), (cy, Az + 0.33), (cy - 0.26, Az + 0.2)], x0, x1, "Paja_Lomo")
        elif kind == "tejas":
            nseg = max(2, round((x1 - x0) / 0.9))
            for j in range(nseg):   # las tejas de la cumbrera, de a tramos de dos tonos
                a = x0 + j * (x1 - x0) / nseg; b = a + (x1 - x0) / nseg + 0.02
                prism_x([(cy - 0.17, Az - 0.04), (cy + 0.17, Az - 0.04), (cy + 0.13, Az + 0.11), (cy, Az + 0.16), (cy - 0.13, Az + 0.11)], a, b, "Teja_Osc" if j % 2 else "Teja")
        elif kind == "pizarra":
            prism_x([(cy - 0.14, Az - 0.03), (cy + 0.14, Az - 0.03), (cy, Az + 0.12)], x0, x1, "Pizarra_Azul_Osc")
        else:
            prism_x([(cy - 0.14, Az - 0.03), (cy + 0.14, Az - 0.03), (cy, Az + 0.1)], x0, x1, "Tabla_Osc")
    return Az, Az - run * math.sin(p)

def roof_y(hx, hy, top, pitch_deg, eave, over, kind, rnd, cx=0.0, cy=0.0, deck=0.07, ridge=True, sides=(-1, 1)):
    """El mismo techo con la cumbrera a lo largo de Y (el porche, el hastial cruzado): `hx` es el medio
    ancho (hasta la cara de afuera) y `hy` el medio largo."""
    # se arma con la cumbrera en X en (cy, −cx) y se gira 90°: (x, y) → (−y, x)
    def fn(): return roof_x(hy, hx, top, pitch_deg, eave, over, kind, rnd, cx=cy, cy=-cx, deck=deck, ridge=ridge, sides=sides)
    return placed(fn, (0, 0, 0), math.pi / 2)

def gable_tri_x(x, half, zb, pitch_deg, mat, T=0.2):
    """El triángulo de un hastial a los costados (en el plano YZ, centrado en `x`, de grueso T): base
    2·half a la altura zb y la punta en el medio (de salmar_talleres_a.py)."""
    apex = zb + half * math.tan(math.radians(pitch_deg))
    verts = []
    for xx in (x - T / 2, x + T / 2):
        verts += [(xx, -half, zb), (xx, half, zb), (xx, 0.0, apex)]
    faces = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    o = mesh_obj("hastial", verts, faces, mat); _fix_normals(o)
    return apex

def crossed_rafters(x0, x1, n, Az, pitch_deg, cy=0.0, down=0.62, up=0.4, r=0.045, mat="Madera_Osc"):
    """Los cabios cruzados que asoman en la cumbrera (paneles 1 y 2): de a pares, apoyados en la paja de
    cada agua, que se cruzan arriba y salen en X."""
    tp = math.tan(math.radians(pitch_deg))
    zc = Az + 0.45
    for k in range(n):
        x = x0 + (x1 - x0) * k / (n - 1)
        for sg in (-1, 1):
            beam((x, cy + sg * down, zc - down * tp), (x, cy - sg * up, zc + up * tp), r, mat if (k + (sg > 0)) % 2 else "Corteza")

# ── Paredes de revoque con entramado, ventanas y puertas ────────────────────
def face_pt(axis, f, s, a, z, out=0.03):
    """Un punto sobre la cara de una pared: `axis` 'x' (la pared va a lo largo de X, en y = f) o 'y' (a lo
    largo de Y, en x = f); `s` el signo de afuera; `out` cuánto sale de la cara."""
    return Vector((a, f + s * out, z)) if axis == "x" else Vector((f + s * out, a, z))

def face_n(axis, s): return Vector((0, s, 0)) if axis == "x" else Vector((s, 0, 0))

def timber(axis, f, s, a0, z0, a1, z1, w=0.13, mat="Poste", out=0.03, d=0.07):
    """Una viga del entramado, apoyada en la cara de la pared: solo las caras que se ven (la de afuera y
    los dos cantos largos; 6 triángulos)."""
    a, b = face_pt(axis, f, s, a0, z0, out), face_pt(axis, f, s, a1, z1, out)
    t = (b - a).normalized(); n = face_n(axis, s)
    n = (n - n.dot(t) * t).normalized(); sd = t.cross(n).normalized()
    hw, hd = sd * (w / 2), n * (d / 2)
    ACC.poly(mat, [a - hw + hd, a + hw + hd, b + hw + hd, b - hw + hd], want=n)
    ACC.poly(mat, [a + hw - hd, a + hw + hd, b + hw + hd, b + hw - hd], want=sd)
    ACC.poly(mat, [a - hw - hd, a - hw + hd, b - hw + hd, b - hw - hd], want=-sd)

def fbox(axis, f, s, a, z, wa, wz, depth, mat, out=0.0):
    """Una placa contra la cara de la pared, centrada en (a, z), de wa × wz, que sale `depth`: la cara de
    afuera, la de arriba y los dos costados (la de atrás y la de abajo no se ven; 8 triángulos)."""
    n = face_n(axis, s)
    along = Vector((1, 0, 0)) if axis == "x" else Vector((0, 1, 0))
    up = Vector((0, 0, 1))
    P = lambda da, dz, o: face_pt(axis, f, s, a + da, z + dz, out + o)
    ha, hz = wa / 2, wz / 2
    ACC.poly(mat, [P(-ha, -hz, depth), P(ha, -hz, depth), P(ha, hz, depth), P(-ha, hz, depth)], want=n)
    ACC.poly(mat, [P(-ha, hz, 0), P(ha, hz, 0), P(ha, hz, depth), P(-ha, hz, depth)], want=up)
    ACC.poly(mat, [P(-ha, -hz, 0), P(-ha, hz, 0), P(-ha, hz, depth), P(-ha, -hz, depth)], want=-along)
    ACC.poly(mat, [P(ha, -hz, 0), P(ha, hz, 0), P(ha, hz, depth), P(ha, -hz, depth)], want=along)

def half_timber(axis, f, s, a0, a1, z0, z1, posts, braces=(), rails=(), openings=(), mat="Poste"):
    """El entramado de una cara: la solera de abajo y la de arriba, los postes en `posts` (a), las riostras
    `braces` [(a_abajo, a_arriba)] y los travesaños `rails` [(a0, a1, z)]; nada cruza las `openings`
    [(a0, a1, z0, z1)] (las riostras y los travesaños se cortan ahí)."""
    timber(axis, f, s, a0 - 0.05, z0 + 0.07, a1 + 0.05, z0 + 0.07, 0.14, mat)
    timber(axis, f, s, a0 - 0.05, z1 - 0.07, a1 + 0.05, z1 - 0.07, 0.14, mat)
    for a in posts: timber(axis, f, s, a, z0 + 0.12, a, z1 - 0.12, 0.13, mat)
    for (ab, at) in braces: timber(axis, f, s, ab, z0 + 0.14, at, z1 - 0.14, 0.11, mat)
    for (ra, rb, z) in rails:
        segs = [(ra, rb)]
        for (o0, o1, oz0, oz1) in openings:
            if oz0 - 0.1 < z < oz1 + 0.1: segs = _cut(segs, o0 - 0.08, o1 + 0.08)
        for (p, q) in segs:
            if q - p > 0.12: timber(axis, f, s, p, z, q, z, 0.11, mat)

def window(axis, f, s, a0, a1, z0, z1, style="plomo", rnd=None):
    """Una ventana en la cara de una pared: el marco (una placa más grande), el vidrio o el hueco, el
    alféizar; "plomo": el vidrio oscuro con la cruz clara; "postigos": el hueco con los dos postigos
    abiertos contra la pared; "hueco": solo el hueco oscuro con el marco (la cabaña)."""
    w, h = a1 - a0, z1 - z0
    ac, zc = (a0 + a1) / 2, (z0 + z1) / 2
    fbox(axis, f, s, ac, zc, w + 0.18, h + 0.16, 0.06, "Madera_Osc" if style != "hueco" else "Madera")
    if style == "plomo":
        fbox(axis, f, s, ac, zc, w, h, 0.075, "Vidrio_Osc")
        fbox(axis, f, s, ac, zc, 0.04, h, 0.09, "Plomo")
        fbox(axis, f, s, ac, zc + h * 0.1, w, 0.035, 0.09, "Plomo")
    else:
        fbox(axis, f, s, ac, zc, w, h, 0.075, "Hueco")
        if style == "hueco":
            fbox(axis, f, s, ac, zc, 0.05, h, 0.09, "Madera_Osc")
    if style != "plomo": fbox(axis, f, s, ac, z0 - 0.1, w + 0.3, 0.07, 0.13, "Madera_Osc")   # el alféizar
    if style == "postigos":
        for sg in (-1, 1):   # los postigos abiertos, de dos tablas con un travesaño
            fbox(axis, f, s, ac + sg * (w / 2 + 0.09 + w / 4), zc, w / 2, h, 0.05, "Tabla_Osc" if sg < 0 else "Tabla_Media")
            fbox(axis, f, s, ac + sg * (w / 2 + 0.09 + w / 4), zc - h * 0.22, w / 2 - 0.04, 0.07, 0.07, "Madera_Osc")

def plank_door(axis, f, s, a0, a1, h, frame="Madera_Osc", lintel=True, straps=True):
    """La puerta de tablas: tres tablas, los herrajes, el marco y el dintel."""
    w = (a1 - a0) / 3
    for i in range(3):
        fbox(axis, f, s, a0 + w * (i + 0.5), h / 2, w - 0.015, h, 0.06, "Puerta" if i != 1 else "Madera_Osc")
    if straps:
        for z in (0.35, h - 0.4): fbox(axis, f, s, (a0 + a1) / 2 - w * 0.4, z, (a1 - a0) * 0.75, 0.07, 0.08, "Hierro")
    fbox(axis, f, s, a1 - 0.16, h * 0.5, 0.06, 0.12, 0.1, "Hierro")   # el tirador
    for a in (a0 - 0.07, a1 + 0.07): fbox(axis, f, s, a, (h + 0.1) / 2, 0.13, h + 0.1, 0.09, frame)
    if lintel: fbox(axis, f, s, (a0 + a1) / 2, h + 0.1, a1 - a0 + 0.4, 0.16, 0.11, frame)

def arch_outline(w, h, n=6, x0=0.0, z0=0.0, pointed=False):
    """El contorno de un arco [(a, z)] antihorario visto de frente: los costados rectos y arriba el medio
    punto, o el ojival con `pointed` (dos arcos de radio 0,8·w que se cruzan en la punta)."""
    r = w / 2
    if not pointed:
        zc = h - r
        pts = [(x0 - r, z0), (x0 + r, z0), (x0 + r, z0 + zc)]
        for i in range(1, n): a = math.pi * i / n; pts.append((x0 + r * math.cos(a), z0 + zc + r * math.sin(a)))
        pts.append((x0 - r, z0 + zc))
        return pts
    rr = w * 0.8
    tmax = math.acos((rr - r) / rr)
    zs = h - rr * math.sin(tmax)
    cx = x0 + r - rr
    m = max(2, n // 2)
    right = [(cx + rr * math.cos(tmax * i / m), z0 + zs + rr * math.sin(tmax * i / m)) for i in range(1, m)]
    pts = [(x0 - r, z0), (x0 + r, z0), (x0 + r, z0 + zs)] + right + [(x0, z0 + h)] + [(2 * x0 - a, z) for (a, z) in reversed(right)] + [(x0 - r, z0 + zs)]
    return pts

def face_prism(axis, f, s, outline, depth, mat, out=0.0):
    """Un prisma chato contra la cara de la pared, con el contorno [(a, z)] (convexo)."""
    n = len(outline)
    back = [face_pt(axis, f, s, a, z, out) for (a, z) in outline]
    front = [face_pt(axis, f, s, a, z, out + depth) for (a, z) in outline]
    nn = face_n(axis, s)
    ca = sum(a for (a, z) in outline) / n; cz = sum(z for (a, z) in outline) / n
    c = face_pt(axis, f, s, ca, cz, out + depth / 2)
    ACC.poly(mat, front, want=nn)   # la de atrás queda contra la pared: no va
    for i in range(n):
        j = (i + 1) % n
        q = [back[i], back[j], front[j], front[i]]
        ACC.poly(mat, q, want=(q[0] + q[1]) / 2 - c - nn * nn.dot((q[0] + q[1]) / 2 - c))

def bell(x, y, z, s=1.0, mat="Campana"):
    """La campana: el cuerpo con la boca abierta hacia abajo (cerrado), la corona y el badajo. `z` es la
    corona (arriba)."""
    o = lathe([(0, 0), (0.05 * s, 0), (0.085 * s, -0.04 * s), (0.1 * s, -0.17 * s), (0.15 * s, -0.27 * s), (0.155 * s, -0.3 * s), (0, -0.27 * s)], mat, sides=8)
    o.location = (x, y, z)
    box((0.05 * s, 0.05 * s, 0.06 * s), (x, y, z + 0.03 * s), "Hierro")
    box((0.04 * s, 0.04 * s, 0.07 * s), (x, y, z - 0.31 * s), "Hierro")

def steps(a0, a1, f, n, depth, rise, mat="Piedra", axis="x", s=-1, cheeks=None, mats=None):
    """Los escalones de piedra que bajan desde la cara f hacia afuera (s), el de arriba contra la pared;
    `cheeks`: el grueso de los pretiles a los costados (None: sin pretiles)."""
    mats = mats or (mat, "Piedra_Clara", mat, "Piedra_Esquina")
    for i in range(n):
        h = rise * (n - i)
        d = depth * (i + 1)
        c = face_pt(axis, f, s, (a0 + a1) / 2, h / 2, d / 2)
        if axis == "x": box((a1 - a0 - 0.04 * i, d, h), tuple(c), mats[i % len(mats)])
        else: box((d, a1 - a0 - 0.04 * i, h), tuple(c), mats[i % len(mats)])
    if cheeks:
        D = depth * n; H = rise * n
        for a in (a0 - cheeks / 2, a1 + cheeks / 2):
            out = [(0.0, 0.0), (D, 0.0), (D, H * 0.35), (0.0, H + 0.25)]
            if axis == "x":
                verts = [(a - cheeks / 2, f + s * p, z) for (p, z) in out] + [(a + cheeks / 2, f + s * p, z) for (p, z) in out]
                faces = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
                o = mesh_obj("pretil", verts, faces, "Piedra_Esquina"); _fix_normals(o)

def stone_band(axis, f, s, a0, a1, z0, z1, rows, rnd, mats=("Piedra", "Piedra_Clara", "Piedra_Azul", "Roca_Clara"), lmin=0.45, lmax=0.85, out=0.02, skip=()):
    """Las piedras de la cara de afuera de un muro (sobre su caja): `rows` hiladas trabadas de piedras de
    largo desparejo que asoman `out`; no se ponen en los huecos `skip` [(a0, a1, z0, z1)]."""
    h = (z1 - z0) / rows
    for row in range(rows):
        za, zb = z0 + row * h, z0 + (row + 1) * h
        a = a0 - (0.0 if row % 2 == 0 else lmin * 0.5)
        while a < a1 - 0.05:
            b = min(a + rnd.uniform(lmin, lmax), a1)
            lo = max(a, a0)
            hit = any(o0 - 0.02 < (lo + b) / 2 < o1 + 0.02 and oz0 - h * 0.5 < (za + zb) / 2 < oz1 + h * 0.5 for (o0, o1, oz0, oz1) in skip)
            if b - lo > 0.12 and not hit:
                fbox(axis, f, s, (lo + b) / 2, (za + zb) / 2 + rnd.uniform(-0.01, 0.01), b - lo - 0.035, h - 0.035, out + rnd.uniform(0.0, 0.015), rnd.choice(mats))
            a = b

def quoins(x, y, sx, sy, z0, z1, n, mat="Piedra_Esquina", L=0.42, S=0.26, t=0.05):
    """Las piedras de la esquina (x, y), alternadas largas y cortas sobre las dos caras (sx, sy: hacia
    afuera)."""
    h = (z1 - z0) / n
    for i in range(n):
        lx, ly = (L, S) if i % 2 == 0 else (S, L)
        box((lx + t, ly + t, h - 0.03), (x - sx * lx / 2 + sx * t / 2, y - sy * ly / 2 + sy * t / 2, z0 + (i + 0.5) * h), mat)

def banner(x, y, h=2.6, yaw=0.0, emblem=True, side=1):
    """El estandarte en su palo (paneles 2 y 5): el palo con la punta, el travesaño y la tela crema con
    la orla roja y el escudo, que cuelga hacia −Y (de frente)."""
    def fn():
        beam((0, 0, 0), (0, 0, h), 0.045, "Madera_Osc", 6)
        box((0.11, 0.11, 0.1), (0, 0, h + 0.05), "Bronce")
        beam((-0.05 * side, -0.08, h - 0.2), (0.62 * side, -0.08, h - 0.2), 0.025, "Madera", 4)
        X = lambda pts: [(a * side, z) for (a, z) in pts]
        prism(X([(0.04, h - 0.22), (0.56, h - 0.22), (0.56, h - 1.25), (0.3, h - 1.05), (0.04, h - 1.25)]), -0.1, -0.08, "Tela_Crema")
        prism(X([(0.08, h - 0.27), (0.52, h - 0.27), (0.52, h - 0.34), (0.08, h - 0.34)]), -0.115, -0.1, "Tela_Roja")
        if emblem:   # el escudo: un pentágono rojo con el campo dorado
            prism(X([(0.17, h - 0.48), (0.43, h - 0.48), (0.43, h - 0.68), (0.3, h - 0.8), (0.17, h - 0.68)]), -0.115, -0.1, "Tela_Roja")
            prism(X([(0.21, h - 0.52), (0.39, h - 0.52), (0.39, h - 0.66), (0.3, h - 0.74), (0.21, h - 0.66)]), -0.125, -0.115, "Escudo")
    placed(fn, (x, y, 0.0), yaw)

def lantern(axis, f, s, a, z):
    """El farol de pared (panel 4): el brazo, la caja con el vidrio encendido y el sombrerito."""
    p0 = face_pt(axis, f, s, a, z + 0.25, 0.0); p1 = face_pt(axis, f, s, a, z + 0.25, 0.34)
    beam(p0, p1, 0.02, "Hierro")
    c = face_pt(axis, f, s, a, z, 0.34)
    box((0.15, 0.15, 0.22), tuple(c), "Ventana_Luz")
    box((0.17, 0.17, 0.03), (c.x, c.y, c.z + 0.04), "Hierro")
    cyl(0.13, 0.08, (c.x, c.y, c.z + 0.15), "Hierro", verts=4, rot=(0, 0, math.pi / 4))
    box((0.1, 0.1, 0.04), (c.x, c.y, c.z - 0.13), "Hierro")

# ═══════════════════════════════════════════════════════════════════════════
#  1 · LA CASA COMUNAL (panel 1)
# ═══════════════════════════════════════════════════════════════════════════
PLANTA_W, PLANTA_D, PLANTA_FRENTE = 6.4, 4.2, 0.9
T1_W, T1_D, T1_R = 5.9, 3.6, 0.15          # entre los ejes de los troncos; las cabezas salen 0,2
T1_COURSES, T1_PITCH, T1_OVER = 8, 48, 0.2
T1_DOOR = (-0.5, 0.5)
T1_WIN = (-0.36, 0.36)                     # la ventanita del hastial izquierdo (y)

def corner_stones(W, D, s=0.38, h=0.16):
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((s, s, h), (x, y, h / 2 - 0.04), "Piedra_Osc")

def notice_board(x0, x1, z0, z1, y, rnd):
    """El tablero de avisos clavado en la pared del frente: el marco, el tablero y los papeles."""
    w, h = x1 - x0, z1 - z0
    box((w, 0.05, h), ((x0 + x1) / 2, y - 0.03, (z0 + z1) / 2), "Tabla")
    for (cx, cz, sx, sz) in (((x0 + x1) / 2, z0, w + 0.12, 0.08), ((x0 + x1) / 2, z1, w + 0.12, 0.08), (x0, (z0 + z1) / 2, 0.08, h), (x1, (z0 + z1) / 2, 0.08, h)):
        box((sx, 0.08, sz), (cx, y - 0.05, cz), "Madera_Osc")
    box((w + 0.3, 0.14, 0.08), ((x0 + x1) / 2, y - 0.09, z1 + 0.09), "Madera_Osc")   # el techito
    for (fx, fz, pw, ph, mat) in ((0.22, 0.68, 0.22, 0.26, "Papel"), (0.5, 0.7, 0.2, 0.22, "Papel_Osc"), (0.78, 0.66, 0.2, 0.28, "Papel"),
                                  (0.3, 0.28, 0.24, 0.2, "Papel_Osc"), (0.66, 0.3, 0.26, 0.24, "Papel")):
        box((w * pw, 0.02, h * ph), (x0 + w * fx, y - 0.065, z0 + h * fz), mat, rot=(0, rnd.uniform(-0.12, 0.12), 0))

def bell_bracket(x, y_wall, z, rnd, reach=0.42, s=1.0):
    """La campanita en su brazo de madera, clavado en la pared del frente (−Y)."""
    box((0.1, 0.06, 0.5), (x, y_wall - 0.03, z - 0.05), "Madera_Osc")                       # la tabla en la pared
    beam((x, y_wall - 0.03, z + 0.12), (x, y_wall - reach, z + 0.12), 0.035, "Madera_Osc")    # el brazo
    beam((x, y_wall - 0.03, z - 0.24), (x, y_wall - reach * 0.7, z + 0.1), 0.025, "Madera")    # el puntal
    bell(x, y_wall - reach + 0.06, z + 0.08, s)

def log_cabin(rnd, courses, roof=True):
    """Las paredes de troncos de la casa comunal (y de su armazón, con menos hiladas)."""
    W, D, r = T1_W, T1_D, T1_R
    gaps = {"front": [(T1_DOOR[0], T1_DOOR[1], 0, 6)], "left": [(T1_WIN[0], T1_WIN[1], 3, 5)]}
    return log_walls(W, D, courses, r, rnd, gaps, over=T1_OVER)

def ayuntamiento_1():
    rnd = random.Random(501)
    W, D, r = T1_W, T1_D, T1_R
    top = log_cabin(rnd, T1_COURSES)
    log_gables_x(W, D, top, r, rnd, T1_PITCH)
    corner_stones(W, D)
    Az, eave_z = roof_x(W / 2, D / 2 + r, top, T1_PITCH, 0.5, T1_OVER + 0.32, "paja", rnd)
    crossed_rafters(-W / 2 - 0.15, W / 2 + 0.15, 7, Az, T1_PITCH)
    print("AYUNTAMIENTO 1: arriba de la pared %.2f, cumbrera %.2f, alero %.2f" % (top, Az, eave_z))
    yf = -D / 2 - r   # la cara de afuera de la pared del frente
    plank_door("x", -D / 2 - r + 0.08, -1, T1_DOOR[0], T1_DOOR[1], 1.66, frame="Madera")
    fbox("x", yf + 0.08, -1, 0.0, 1.97, 1.25, 0.2, 0.1, "Madera_Osc")      # la tabla tallada sobre la puerta
    for a in (-0.42, -0.14, 0.14, 0.42): fbox("x", yf + 0.08, -1, a, 1.97, 0.16, 0.1, 0.14, "Madera")
    box((1.2, 0.42, 0.12), (0.0, -D / 2 - r - 0.24, 0.06), "Piedra_Osc")   # el escalón
    bell_bracket(-1.0, yf + 0.05, 1.72, rnd, reach=0.5, s=1.35)
    notice_board(0.95, 2.05, 0.85, 1.6, yf + 0.04, rnd)
    window("y", -W / 2 - r + 0.04, -1, T1_WIN[0], T1_WIN[1], 1.0, 1.52, "hueco")
    window("y", W / 2 + r - 0.04, 1, -0.3, 0.3, 1.0, 1.45, "hueco")
    window("x", D / 2 + r - 0.04, 1, -1.2, -0.6, 1.0, 1.45, "hueco")

# ═══════════════════════════════════════════════════════════════════════════
#  LA OBRA: la casa comunal a medio hacer (panel 7, la etapa del medio)
# ═══════════════════════════════════════════════════════════════════════════
def armazon_ayuntamiento():
    rnd = random.Random(507)
    W, D, r = T1_W, T1_D, T1_R
    # la hilada de piedra de abajo (en el panel los troncos arrancan sobre piedras)
    for (x0, x1, y0, y1) in ((-W / 2 - 0.15, W / 2 + 0.15, -D / 2 - 0.16, -D / 2 + 0.16), (-W / 2 - 0.15, W / 2 + 0.15, D / 2 - 0.16, D / 2 + 0.16),
                             (-W / 2 - 0.16, -W / 2 + 0.16, -D / 2, D / 2), (W / 2 - 0.16, W / 2 + 0.16, -D / 2, D / 2)):
        along_x = (x1 - x0) > (y1 - y0)
        a0, a1 = (x0, x1) if along_x else (y0, y1)
        a = a0
        while a < a1 - 0.05:
            b = min(a + rnd.uniform(0.45, 0.75), a1)
            c = (a + b) / 2
            if along_x: box((b - a - 0.03, y1 - y0, 0.16), (c, (y0 + y1) / 2, 0.08), rnd.choice(("Piedra", "Piedra_Osc", "Piedra_Clara")))
            else: box((x1 - x0, b - a - 0.03, 0.16), ((x0 + x1) / 2, c, 0.08), rnd.choice(("Piedra", "Piedra_Osc", "Piedra_Clara")))
            a = b
    # los troncos a media altura (seis de las ocho hiladas), sobre la piedra
    def walls(): return log_cabin(rnd, 6)
    H = placed(walls, (0, 0, 0.12)) + 0.12   # el alto de arriba de las paredes de los costados
    for (x, y) in ((T1_DOOR[0] - 0.1, -D / 2), (T1_DOOR[1] + 0.1, -D / 2)):   # el marco del vano de la puerta
        beam((x, y, 0.1), (x, y, H - 0.05), 0.07, "Madera", 4)
    beam((T1_DOOR[0] - 0.25, -D / 2, 1.78), (T1_DOOR[1] + 0.25, -D / 2, 1.78), 0.07, "Madera_Osc", 4)   # el dintel
    # los cabios en A sobre las paredes, con la cumbrera y los tirantes (sin paja)
    tp = math.tan(math.radians(T1_PITCH))
    hy = D / 2 + T1_R
    ridge = H + hy * tp
    for k in range(6):
        x = -W / 2 + 0.1 + k * (W - 0.2) / 5
        for sg in (-1, 1):
            beam((x, sg * (hy + 0.3), H - 0.3 * tp), (x, 0, ridge), 0.06, "Madera", 4)
            beam((x, sg * 0.1, ridge - 0.1 * tp), (x, -sg * 0.32, ridge + 0.32 * tp), 0.05, "Madera_Osc", 4)   # el cruce de arriba
        beam((x, -hy * 0.5, H + hy * 0.5 * tp), (x, hy * 0.5, H + hy * 0.5 * tp), 0.045, "Madera_Osc", 4)   # el tirante
    beam((-W / 2 - 0.35, 0, ridge), (W / 2 + 0.35, 0, ridge), 0.07, "Madera_Osc", 4)
    for sg in (-1, 1):   # un listón en cada agua
        z = H + 0.55; y = sg * (hy - 0.55 / tp)
        beam((-W / 2 - 0.3, y, z + 0.06), (W / 2 + 0.3, y, z + 0.06), 0.04, "Madera", 4)
    # la escalera apoyada en la pared de adelante (dentro del contorno: de costado contra la pared)
    for dx in (-0.2, 0.2):
        beam((2.0 + dx, -D / 2 - 0.08, 0.0), (2.0 + dx, -D / 2 + 0.05, H + 0.4), 0.03, "Madera_Osc")
    for k in range(1, 7):
        t = k / 7
        beam((1.8, -D / 2 - 0.08 + 0.13 * t - 0.03, (H + 0.4) * t), (2.2, -D / 2 - 0.08 + 0.13 * t - 0.03, (H + 0.4) * t), 0.022, "Madera")
    # adentro: los troncos esperando, el cajón con las herramientas y la tabla en caballetes
    for (y, z) in ((0.75, 0.15), (1.05, 0.15), (0.9, 0.41)):
        log_x(-2.2, 0.4, y, z, 0.15, rnd)
    cx, cy = 1.3, -0.7
    box((0.7, 0.42, 0.04), (cx, cy, 0.02), "Tabla_Osc")
    for (dx, dy, sx, sy) in ((0, -0.19, 0.7, 0.04), (0, 0.19, 0.7, 0.04), (-0.33, 0, 0.04, 0.42), (0.33, 0, 0.04, 0.42)):
        box((sx, sy, 0.3), (cx + dx, cy + dy, 0.15), "Tabla")
    beam((cx - 0.3, cy, 0.42), (cx + 0.3, cy, 0.42), 0.02, "Madera_Osc")   # el asa
    box((0.05, 0.3, 0.05), (cx - 0.1, cy, 0.33), "Madera")                 # el mango del martillo
    box((0.07, 0.07, 0.12), (cx - 0.1, cy + 0.14, 0.33), "Hierro")
    box((0.4, 0.02, 0.12), (cx + 0.12, cy - 0.06, 0.36), "Hierro", rot=(0.0, 0.0, 0.3))   # la sierra
    for x in (-0.6, 0.2):   # los caballetes con una tabla
        for dy in (-0.15, 0.15):
            beam((x, 0.0 + dy, 0.0), (x, 0.0, 0.55), 0.03, "Madera_Osc")
    box((1.3, 0.22, 0.05), (-0.2, 0.0, 0.58), "Tabla")
    box((0.9, 0.2, 0.04), (0.6, 1.35, 0.02), "Tabla_Media", rot=(0, 0, 0.2))

# ═══════════════════════════════════════════════════════════════════════════
#  Piezas de las casas de revoque y de piedra (niveles 2 a 5)
# ═══════════════════════════════════════════════════════════════════════════
def plinth(hx, hy, h, rnd, faces=("-y", "-x", "+x"), rows=2, mat="Piedra_Osc", lmin=0.55, lmax=0.95):
    """El zócalo: la caja de piedra oscura y las piedras de las caras que se ven."""
    box((2 * hx, 2 * hy, h), (0, 0, h / 2), mat)
    for f in faces:
        axis, fixed, sg = {"-y": ("x", -hy, -1), "+y": ("x", hy, 1), "-x": ("y", -hx, -1), "+x": ("y", hx, 1)}[f]
        a = hx if axis == "x" else hy
        stone_band(axis, fixed, sg, -a, a, 0.0, h, rows, rnd, lmin=lmin, lmax=lmax)

def timber_gable_x(x, half, zb, pitch_deg, face, T=0.2, fill="Revoque"):
    """El hastial de entramado (de salmar_talleres_a.py): el relleno de revoque y, en la cara de afuera, la
    viga de abajo, el pendolón, dos riostras y las tablas del borde bajo el techo."""
    apex = gable_tri_x(x, half, zb, pitch_deg, fill, T)
    f = x + face * T / 2
    rise = apex - zb
    timber("y", f, face, -half, zb + 0.07, half, zb + 0.07, 0.14)
    timber("y", f, face, 0.0, zb + 0.12, 0.0, apex - 0.15, 0.13)
    for sg in (-1, 1):
        timber("y", f, face, sg * half * 0.7, zb + 0.12, sg * 0.07, zb + rise * 0.6, 0.11)
        timber("y", f, face, sg * (half + 0.03), zb + 0.0, 0.0, apex + 0.02, 0.14, "Madera_Osc")
    return apex

def pyramid(x, y, z0, half, h, mat):
    """El chapitel de cuatro aguas (8 triángulos), con las caras alineadas con X e Y."""
    o = lathe([(0, z0), (half * math.sqrt(2), z0), (0, z0 + h)], mat, sides=4)
    o.location = (x, y, 0); o.rotation_euler = (0, 0, math.pi / 4)
    return o

def joists(x0, x1, n, y0, y1, z):
    """Las cabezas de las vigas del piso que asoman bajo el volado."""
    for k in range(n):
        x = x0 + (x1 - x0) * k / (n - 1)
        box((0.12, abs(y1 - y0) + 0.04, 0.13), (x, (y0 + y1) / 2, z), "Viga")

def arched_door(axis, f, s, a, z0, w, h, voussoirs=7, ring="Piedra_Esquina"):
    """La puerta en arco (paneles 4 y 5): la hoja de tablas en arco con sus herrajes, las dovelas
    alrededor del arco y dos piedras de jamba por lado."""
    face_prism(axis, f, s, arch_outline(w, h, n=6, x0=a, z0=z0), 0.07, "Puerta")
    for da in (-w / 6, w / 6): fbox(axis, f, s, a + da, z0 + (h - w / 2) / 2 + 0.1, 0.035, h - w / 2, 0.085, "Madera_Osc")
    for z in (z0 + 0.4, z0 + h * 0.58): fbox(axis, f, s, a, z, w * 0.9, 0.07, 0.09, "Hierro")
    fbox(axis, f, s, a + w * 0.3, z0 + h * 0.45, 0.06, 0.12, 0.11, "Hierro")
    r = w / 2; zc = z0 + h - r
    nn = face_n(axis, s)
    for i in range(voussoirs):
        ang = math.pi * (i + 0.5) / voussoirs
        d0, d1 = r + 0.0, r + 0.26
        p0 = face_pt(axis, f, s, a + d0 * math.cos(ang), zc + d0 * math.sin(ang), 0.04)
        p1 = face_pt(axis, f, s, a + d1 * math.cos(ang), zc + d1 * math.sin(ang), 0.04)
        obox(p0, p1, nn, 2 * (r + 0.13) * math.sin(math.pi / voussoirs / 2) * 2 - 0.03, 0.09, ring if i % 2 == 0 else "Piedra_Clara")
    for sg in (-1, 1):
        for k, (zz, hh) in enumerate(((z0 + 0.3, 0.6), (z0 + 0.95, 0.5))):
            if zz + hh / 2 < zc + 0.05:
                fbox(axis, f, s, a + sg * (r + 0.13 + (0.04 if k % 2 else 0.0)), zz, 0.26 + (0.08 if k % 2 else 0.0), hh - 0.04, 0.09, ring if k % 2 == 0 else "Piedra_Clara")

def pointed_window(axis, f, s, a, z0, w, h, mullion=True):
    """La ventana ojival (panel 5): el marco de piedra clara, el vidrio oscuro y el parteluz."""
    face_prism(axis, f, s, arch_outline(w + 0.22, h + 0.14, n=6, x0=a, z0=z0 - 0.08, pointed=True), 0.05, "Piedra_Clara")
    face_prism(axis, f, s, arch_outline(w, h, n=6, x0=a, z0=z0, pointed=True), 0.08, "Vidrio_Osc")
    if mullion: fbox(axis, f, s, a, z0 + h * 0.42, 0.045, h * 0.84, 0.1, "Plomo")
    if mullion: fbox(axis, f, s, a, z0 - 0.1, w + 0.32, 0.08, 0.12, "Piedra_Clara")

def clock(x, y, z, r=0.3):
    """El reloj del hastial (panel 4): la esfera crema con su aro de madera, las marcas y las agujas."""
    cyl(r + 0.08, 0.07, (x, y + 0.01, z), "Madera_Osc", verts=12, rot=(math.pi / 2, 0, 0))
    cyl(r, 0.07, (x, y - 0.03, z), "Reloj", verts=12, rot=(math.pi / 2, 0, 0))
    for k in range(4):
        a = k * math.pi / 2
        box((0.045, 0.02, 0.045), (x + math.cos(a) * r * 0.8, y - 0.07, z + math.sin(a) * r * 0.8), "Hierro")
    box((0.032, 0.02, r * 0.78), (x - r * 0.1, y - 0.08, z + r * 0.34), "Hierro", rot=(0, -0.25, 0))   # el minutero
    box((r * 0.55, 0.02, 0.04), (x + r * 0.24, y - 0.085, z + 0.03), "Hierro", rot=(0, -0.2, 0))      # la de las horas
    box((0.06, 0.03, 0.06), (x, y - 0.09, z), "Hierro")

def chimney(x, y, z0, z1, w=0.56):
    """La chimenea de piedra (panel 4): el caño, el remate y la boca oscura."""
    box((w, w, z1 - z0), (x, y, (z0 + z1) / 2), "Piedra")
    box((w + 0.12, w + 0.12, 0.14), (x, y, z1 - 0.07), "Piedra_Osc")
    box((w - 0.2, w - 0.2, 0.04), (x, y, z1 + 0.0), "Hollin")

# ═══════════════════════════════════════════════════════════════════════════
#  2 · EL SALÓN DEL PUEBLO (panel 2)
# ═══════════════════════════════════════════════════════════════════════════
T2_HX, T2_HY, T2_P, T2_H, T2_PITCH = 2.72, 1.58, 0.5, 2.85, 48
T2_DOOR = (0.62, 1.42)
T2_PORCH = (-0.05, 2.12, -2.48)      # el piso del porche: x0, x1 y el borde de adelante (y)
T2_STAIR = (1.12, 1.92)

def bell_cote(x, Az):
    """La espadaña de madera sobre la punta derecha de la cumbrera: la base, dos postes, la viga, el
    techito de dos aguas y la campana."""
    zb = Az + 0.1
    box((0.95, 0.6, 0.42), (x, 0, zb + 0.12), "Tabla_Osc")
    for dx in (-0.33, 0.33): box((0.13, 0.15, 1.05), (x + dx, 0, zb + 0.33 + 0.52), "Poste")
    box((0.9, 0.22, 0.12), (x, 0, zb + 1.4), "Madera_Osc")
    p = math.radians(38); zr = zb + 1.46 + 0.4 * math.tan(p)
    for sg in (-1, 1):
        obox((x - 0.6, sg * 0.2, zr - 0.2 * math.tan(p) + 0.03), (x + 0.6, sg * 0.2, zr - 0.2 * math.tan(p) + 0.03),
             (0, sg * math.sin(p), math.cos(p)), 0.42 / math.cos(p), 0.05, "Tabla" if sg < 0 else "Tabla_Media")
    for dx in (-0.45, 0.45): gable_tri_x(x + dx, 0.38, zb + 1.46, 38, "Tabla_Osc", T=0.04)
    prism_x([(-0.05, zr - 0.02), (0.05, zr - 0.02), (0.0, zr + 0.07)], x - 0.62, x + 0.62, "Madera_Osc")
    bell(x, 0, zb + 1.33, s=1.3)

def porch(rnd):
    """El porche de madera del frente (panel 2): el piso sobre su cajón, los cuatro postes, la baranda con
    sus balaustres (abierta donde bajan los escalones), el techito de tablas a dos aguas con el frontón
    y los tres escalones."""
    x0, x1, yf = T2_PORCH
    yb = -T2_HY - 0.1
    P = T2_P
    xc = (x0 + x1) / 2
    box((x1 - x0, yb - yf, P - 0.06), (xc, (yf + yb) / 2, (P - 0.06) / 2), "Tabla_Osc")
    d = (yb - yf) / 3
    for k, m in enumerate(("Tabla", "Tabla_Media", "Tabla")):
        box((x1 - x0 + 0.04, d - 0.015, 0.07), (xc, yf + d * (k + 0.5), P - 0.035), m)
    ph = 2.36
    for (px, py) in ((x0 + 0.07, yf + 0.07), (x1 - 0.07, yf + 0.07), (x0 + 0.07, yb - 0.07), (x1 - 0.07, yb - 0.07)):
        box((0.13, 0.13, ph - P), (px, py, (ph + P) / 2), "Poste")
    s0, s1 = T2_STAIR
    rz = P + 0.52
    box((s0 - x0, 0.07, 0.08), ((x0 + s0) / 2, yf + 0.07, rz), "Madera_Osc")
    box((0.1, 0.1, rz - P + 0.04), (s0, yf + 0.07, (rz + P) / 2), "Poste")
    for k in range(3):
        bx = x0 + (s0 - x0) * (k + 1) / 4
        box((0.05, 0.05, rz - P), (bx, yf + 0.07, (rz + P) / 2), "Tabla_Media")
    for x in (x0 + 0.07, x1 - 0.07):
        box((0.07, yb - yf, 0.08), (x, (yf + yb) / 2, rz), "Madera_Osc")
        box((0.05, 0.05, rz - P), (x, (yf + yb) / 2, (rz + P) / 2), "Tabla_Media")
    box((x1 - x0 + 0.12, 0.14, 0.16), (xc, yf + 0.07, ph + 0.06), "Madera_Osc")
    hxr = (x1 - x0) / 2 + 0.06
    ly = (-T2_HY - yf) / 2
    Ar, _ = roof_y(hxr, ly, ph + 0.14, 36, 0.14, 0.14, "tablas", rnd, cx=xc, cy=(yf - T2_HY) / 2)
    prism([(x0 - 0.02, ph + 0.14), (x1 + 0.02, ph + 0.14), (xc, ph + 0.14 + hxr * math.tan(math.radians(36)))], yf - 0.02, yf + 0.04, "Tabla_Media")
    steps(s0, s1, yf, 3, 0.155, P / 3, mats=("Tabla", "Tabla_Media", "Tabla_Osc"))

def ayuntamiento_2():
    rnd = random.Random(502)
    hx, hy, P, H = T2_HX, T2_HY, T2_P, T2_H
    plinth(hx + 0.1, hy + 0.1, P, rnd)
    box((2 * hx, 2 * hy, H - P), (0, 0, (H + P) / 2), "Revoque")
    # adelante: la ventana con postigos a la izquierda, la puerta detrás del porche
    wf = (-1.95, -1.3, 1.1, 1.75)
    door = (T2_DOOR[0], T2_DOOR[1], P, P + 1.85)
    half_timber("x", -hy, -1, -hx, hx, P, H, posts=(-2.66, -0.62, 0.42, 1.58, 2.66), braces=((-0.55, 0.36), (0.36, -0.55), (2.6, 1.66)),
                rails=((-hx, hx, 1.0),), openings=(wf, door))
    window("x", -hy, -1, *wf, style="postigos")
    placed(lambda: plank_door("x", -hy, -1, T2_DOOR[0], T2_DOOR[1], 1.85), (0, 0, P))
    # el hastial izquierdo: dos ventanas con postigos (como en el panel)
    wl = ((-1.05, -0.45, 1.15, 1.8), (0.45, 1.05, 1.15, 1.8))
    half_timber("y", -hx, -1, -hy, hy, P, H, posts=(-1.52, 0.0, 1.52), rails=((-hy, hy, 0.98),), openings=wl)
    for w in wl: window("y", -hx, -1, *w, style="postigos")
    wr = (-0.3, 0.3, 1.15, 1.8)
    half_timber("y", hx, 1, -hy, hy, P, H, posts=(-1.52, 1.52), braces=((-1.46, -0.85), (1.46, 0.85)), rails=((-hy, hy, 0.98),), openings=(wr,))
    window("y", hx, 1, *wr, style="postigos")
    wb = ((-1.7, -1.1, 1.15, 1.75), (1.1, 1.7, 1.15, 1.75))
    half_timber("x", hy, 1, -hx, hx, P, H, posts=(-2.66, 0.0, 2.66), openings=wb)
    for w in wb: window("x", hy, 1, *w, style="hueco")
    for sg in (-1, 1): timber_gable_x(sg * (hx - 0.1), hy, H, T2_PITCH, sg, T=0.2)
    Az, eave_z = roof_x(hx, hy, H, T2_PITCH, 0.45, 0.42, "paja", rnd)
    crossed_rafters(-hx - 0.1, 1.2, 5, Az, T2_PITCH)
    bell_cote(2.05, Az)
    porch(rnd)
    banner(3.0, -1.95, h=2.7)
    print("AYUNTAMIENTO 2: cumbrera %.2f, alero %.2f" % (Az, eave_z))

# ═══════════════════════════════════════════════════════════════════════════
#  3 · EL AYUNTAMIENTO (panel 3)
# ═══════════════════════════════════════════════════════════════════════════
T3_HX, T3_HY, T3_P, T3_H1 = 2.74, 1.62, 0.42, 2.5        # la planta baja (caras de afuera) y su alto
T3_UX, T3_UY, T3_U0, T3_H2 = 2.88, 1.86, 2.64, 4.4       # el piso de arriba, volado
T3_PITCH = 46

def turret(x, Az, pitch_deg, b=0.46):
    """La torrecita de la campana sobre la cumbrera (panel 3): la base de revoque con los postes de las
    esquinas, el piso, los cuatro pies derechos con la campana adentro, el cerramiento de arriba y el
    chapitel de tejas rojas con su remate."""
    tp = math.tan(math.radians(pitch_deg))
    z0 = Az - b * tp - 0.05; zt = Az + 0.22
    box((2 * b, 2 * b, zt - z0), (x, 0, (z0 + zt) / 2), "Revoque")
    for (dx, dy) in ((-1, -1), (1, -1)):
        box((0.11, 0.11, zt - z0), (x + dx * (b - 0.03), dy * (b - 0.03), (z0 + zt) / 2), "Poste")
    box((0.11, 0.06, zt - z0 - 0.1), (x, -b - 0.02, (z0 + zt) / 2), "Poste", rot=(0, 0.5, 0))
    box((2 * b + 0.14, 2 * b + 0.14, 0.1), (x, 0, zt + 0.05), "Madera_Osc")
    hp = 0.58
    for (dx, dy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        box((0.1, 0.1, hp), (x + dx * (b - 0.05), dy * (b - 0.05), zt + 0.1 + hp / 2), "Poste")
    box((2 * b + 0.1, 2 * b + 0.1, 0.1), (x, 0, zt + 0.15 + hp), "Madera_Osc")
    bell(x, 0, zt + 0.1 + hp - 0.04, s=1.1)
    pyramid(x, 0, zt + 0.2 + hp, b + 0.16, 0.92, "Teja")
    beam((x, 0, zt + 1.02 + hp), (x, 0, zt + 1.34 + hp), 0.025, "Hierro")
    box((0.08, 0.08, 0.08), (x, 0, zt + 1.2 + hp), "Bronce")
    return zt + 1.34 + hp

def ayuntamiento_3():
    rnd = random.Random(503)
    hx, hy, P, H1 = T3_HX, T3_HY, T3_P, T3_H1
    ux, uy, U0, H2 = T3_UX, T3_UY, T3_U0, T3_H2
    plinth(hx + 0.08, hy + 0.08, P, rnd)
    box((2 * hx, 2 * hy, H1 - P), (0, 0, (H1 + P) / 2), "Revoque")
    box((2 * ux + 0.1, 2 * uy + 0.1, U0 - H1), (0, 0, (H1 + U0) / 2), "Viga")   # la viga del volado
    joists(-ux + 0.3, ux - 0.3, 8, -uy, -hy, H1 - 0.065)
    box((2 * ux, 2 * uy, H2 - U0), (0, 0, (U0 + H2) / 2), "Revoque")
    # la planta baja
    door = (-0.48, 0.48, P, P + 1.9)
    wg = ((-2.1, -1.5, 1.2, 1.85), (1.5, 2.1, 1.2, 1.85))
    half_timber("x", -hy, -1, -hx, hx, P, H1, posts=(-2.66, -1.15, -0.64, 0.64, 1.15, 2.66),
                braces=((-2.6, -2.2), (2.6, 2.2), (-1.08, -0.72), (1.08, 0.72)), rails=((-hx, hx, 1.1),), openings=wg + (door,))
    for w in wg: window("x", -hy, -1, *w)
    placed(lambda: plank_door("x", -hy, -1, -0.48, 0.48, 1.9), (0, 0, P))
    steps(-0.62, 0.62, -hy - 0.08, 3, 0.27, P / 3)
    for (sg, f) in ((-1, -hx), (1, hx)):
        wl = (-0.32, 0.32, 1.2, 1.85)
        half_timber("y", f, sg, -hy, hy, P, H1, posts=(-1.55, -0.62, 0.62, 1.55), braces=((-1.48, -1.0), (1.48, 1.0)), rails=((-hy, hy, 1.1),), openings=(wl,))
        window("y", f, sg, *wl)
    half_timber("x", hy, 1, -hx, hx, P, H1, posts=(-2.66, -0.9, 0.9, 2.66), braces=((-2.6, -1.7), (2.6, 1.7)))
    # el piso de arriba
    wu = ((-2.15, -1.6, 3.05, 3.75), (-0.28, 0.28, 3.05, 3.75), (1.6, 2.15, 3.05, 3.75))
    half_timber("x", -uy, -1, -ux, ux, U0, H2, posts=(-2.8, -1.3, -0.62, 0.62, 1.3, 2.8),
                braces=((-2.74, -2.3), (2.74, 2.3), (-1.24, -0.72), (1.24, 0.72)), rails=((-ux, ux, 2.95),), openings=wu)
    for w in wu: window("x", -uy, -1, *w)
    wl2 = ((-1.0, -0.45, 3.05, 3.75), (0.45, 1.0, 3.05, 3.75))
    half_timber("y", -ux, -1, -uy, uy, U0, H2, posts=(-1.78, 0.0, 1.78), braces=((-1.72, -1.16), (1.72, 1.16)), rails=((-uy, uy, 2.95),), openings=wl2)
    for w in wl2: window("y", -ux, -1, *w)
    wr2 = (-0.28, 0.28, 3.05, 3.75)
    half_timber("y", ux, 1, -uy, uy, U0, H2, posts=(-1.78, 1.78), braces=((-1.72, -0.62), (1.72, 0.62)), rails=((-uy, uy, 2.95),), openings=(wr2,))
    window("y", ux, 1, *wr2)
    wb2 = ((-1.4, -0.85, 3.05, 3.75), (0.85, 1.4, 3.05, 3.75))
    half_timber("x", uy, 1, -ux, ux, U0, H2, posts=(-2.8, 0.0, 2.8), openings=wb2)
    for w in wb2: window("x", uy, 1, *w)
    for sg in (-1, 1): timber_gable_x(sg * (ux - 0.1), uy, H2, T3_PITCH, sg, T=0.2)
    Az, eave_z = roof_x(ux, uy, H2, T3_PITCH, 0.32, 0.3, "tejas", rnd)
    tip = turret(-1.75, Az, T3_PITCH)
    print("AYUNTAMIENTO 3: cumbrera %.2f, alero %.2f, punta de la torrecita %.2f" % (Az, eave_z, tip))

# ═══════════════════════════════════════════════════════════════════════════
#  4 · EL GRAN AYUNTAMIENTO (panel 4)
# ═══════════════════════════════════════════════════════════════════════════
T4_HX, T4_HY, T4_H1 = 2.85, 1.72, 2.62                  # la planta baja de piedra
T4_UX, T4_UY, T4_U0, T4_H2 = 3.0, 1.94, 2.78, 4.74      # el piso de arriba de entramado, volado
T4_PITCH = 52
T4_CROSS = 1.22                                         # medio ancho del hastial cruzado del frente

def cross_gable(hw, H2, uy, pitch_deg, rnd, y_back=-0.55):
    """El hastial cruzado sobre la puerta, con el reloj: el triángulo de revoque con su entramado, que se
    mete atrás bajo el techo grande, y su techito de tejas con la cumbrera a lo largo de Y."""
    tp = math.tan(math.radians(pitch_deg))
    apex = H2 + hw * tp
    prism([(-hw, H2 - 0.05), (hw, H2 - 0.05), (0.0, apex)], -uy, y_back, "Revoque")
    f = -uy
    timber("x", f, -1, -hw, H2 + 0.07, hw, H2 + 0.07, 0.14)
    for sg in (-1, 1):
        timber("x", f, -1, sg * (hw + 0.03), H2, 0.0, apex + 0.02, 0.14, "Madera_Osc")
        timber("x", f, -1, sg * hw * 0.72, H2 + 0.12, sg * hw * 0.3, H2 + (apex - H2) * 0.45, 0.1)
    clock(0.0, f - 0.04, H2 + 0.62, 0.3)
    return roof_y(hw, (uy - abs(y_back)) / 2 + 0.0, H2, pitch_deg, 0.28, 0.3, "tejas", rnd, cx=0.0, cy=-(uy + abs(y_back)) / 2)

def ayuntamiento_4():
    rnd = random.Random(504)
    hx, hy, H1 = T4_HX, T4_HY, T4_H1
    ux, uy, U0, H2 = T4_UX, T4_UY, T4_U0, T4_H2
    # la planta baja de piedra
    box((2 * hx + 0.14, 2 * hy + 0.14, 0.3), (0, 0, 0.15), "Piedra_Osc")
    box((2 * hx, 2 * hy, H1), (0, 0, H1 / 2), "Piedra")
    dw, dh = 1.05, 2.05
    door = (-dw / 2 - 0.3, dw / 2 + 0.3, 0.3, 0.3 + dh + 0.3)
    wg = ((-2.25, -1.75, 1.15, 1.8), (1.75, 2.25, 1.15, 1.8))
    lamps = ((-1.12, -0.82, 1.5, 2.2), (0.82, 1.12, 1.5, 2.2))
    gris = ("Piedra", "Piedra_Osc", "Piedra_Azul", "Piedra_Clara", "Piedra")
    stone_band("x", -hy, -1, -hx + 0.3, hx - 0.3, 0.3, H1, 4, rnd, mats=gris, lmin=0.55, lmax=1.0, skip=(door,) + wg + lamps)
    stone_band("y", -hx, -1, -hy + 0.3, hy - 0.3, 0.3, H1, 4, rnd, mats=gris, lmin=0.55, lmax=1.0, skip=((-0.4, 0.4, 1.15, 1.8),))
    stone_band("y", hx, 1, -hy + 0.3, hy - 0.3, 0.3, H1, 3, rnd, mats=gris, lmin=0.7, lmax=1.2, skip=((-0.4, 0.4, 1.15, 1.8),))
    for (x, y, sx, sy, nq) in ((-hx, -hy, -1, -1, 5), (hx, -hy, 1, -1, 5), (hx, hy, 1, 1, 4), (-hx, hy, -1, 1, 4)):
        quoins(x, y, sx, sy, 0.3, H1, nq, mat="Piedra_Clara")
    arched_door("x", -hy, -1, 0.0, 0.3, dw, dh)
    steps(-0.8, 0.8, -hy - 0.07, 2, 0.32, 0.15)
    for (sg, a) in ((-1, -0.97), (1, 0.97)): lantern("x", -hy, -1, a, 1.78)
    for w in wg: window("x", -hy, -1, *w)
    for (sg, f) in ((-1, -hx), (1, hx)): window("y", f, sg, -0.28, 0.28, 1.15, 1.8)
    # el piso de arriba
    box((2 * ux + 0.1, 2 * uy + 0.1, U0 - H1), (0, 0, (H1 + U0) / 2), "Viga")
    joists(-ux + 0.3, ux - 0.3, 6, -uy, -hy, H1 - 0.065)
    box((2 * ux, 2 * uy, H2 - U0), (0, 0, (U0 + H2) / 2), "Revoque")
    wu = ((-2.4, -1.85, 3.25, 3.95), (-0.3, 0.3, 3.2, 3.9), (1.85, 2.4, 3.25, 3.95))
    half_timber("x", -uy, -1, -ux, ux, U0, H2, posts=(-2.92, -1.5, -0.62, 0.62, 1.5, 2.92),
                braces=((-2.86, -2.5), (2.86, 2.5), (-1.44, -0.95), (1.44, 0.95)), rails=((-ux, ux, 3.12),), openings=wu)
    for w in wu: window("x", -uy, -1, *w)
    wl2 = ((-1.05, -0.5, 3.25, 3.95), (0.5, 1.05, 3.25, 3.95))
    half_timber("y", -ux, -1, -uy, uy, U0, H2, posts=(-1.86, 0.0, 1.86), braces=((-1.8, -1.22), (1.8, 1.22)), rails=((-uy, uy, 3.12),), openings=wl2)
    for w in wl2: window("y", -ux, -1, *w)
    wr2 = (-0.28, 0.28, 3.25, 3.95)
    half_timber("y", ux, 1, -uy, uy, U0, H2, posts=(-1.86, 1.86), braces=((-1.8, -0.62), (1.8, 0.62)), rails=((-uy, uy, 3.12),), openings=(wr2,))
    window("y", ux, 1, *wr2)
    wb2 = ((-0.28, 0.28, 3.25, 3.95),)
    half_timber("x", uy, 1, -ux, ux, U0, H2, posts=(-2.92, -0.62, 0.62, 2.92), openings=wb2)
    for w in wb2: window("x", uy, 1, *w)
    for sg in (-1, 1): timber_gable_x(sg * (ux - 0.1), uy, H2, T4_PITCH, sg, T=0.2)
    Az, eave_z = roof_x(ux, uy, H2, T4_PITCH, 0.32, 0.3, "tejas", rnd)
    cross_gable(T4_CROSS, H2, uy, T4_PITCH, rnd)
    chimney(1.9, 0.85, Az - 1.6, Az + 1.42)
    print("AYUNTAMIENTO 4: cumbrera %.2f, alero %.2f, chimenea %.2f" % (Az, eave_z, Az + 1.42))

# ═══════════════════════════════════════════════════════════════════════════
#  5 · EL SALÓN DEL CONCEJO (panel 5)
# ═══════════════════════════════════════════════════════════════════════════
T5_HX, T5_Y0, T5_Y1, T5_H, T5_PITCH = 2.95, -1.45, 1.95, 4.3, 55   # la nave: las caras de afuera y el alto
T5_TW, T5_TY0, T5_TY1 = 0.8, -1.98, -0.5                           # el campanario: medio ancho y de dónde a dónde en y
T5_TH = 6.2                                                        # el alto del fuste del campanario
PIEDRA_5 = ("Piedra_Azul", "Piedra_Clara", "Piedra", "Piedra_Osc", "Roca_Clara")

def ayuntamiento_5():
    rnd = random.Random(505)
    hx, y0, y1, H, pitch = T5_HX, T5_Y0, T5_Y1, T5_H, T5_PITCH
    cy, hy = (y0 + y1) / 2, (y1 - y0) / 2
    tp = math.tan(math.radians(pitch))
    box((2 * hx + 0.14, 2 * hy + 0.14, 0.4), (0, cy, 0.2), "Piedra_Osc")
    box((2 * hx, 2 * hy, H), (0, cy, H / 2), "Piedra")
    # las ventanas ojivales y las piedras de las caras
    wf = (2.12, 0.55, 1.25, 2.1)        # x (±), ancho, abajo, alto
    for sg in (-1, 1): pointed_window("x", y0, -1, sg * wf[0], wf[2], wf[1], wf[3])
    skip_f = tuple((sg * wf[0] - 0.4, sg * wf[0] + 0.4, wf[2] - 0.2, wf[2] + wf[3] + 0.1) for sg in (-1, 1))
    for (a0, a1) in ((-hx + 0.3, -T5_TW), (T5_TW, hx - 0.3)):
        stone_band("x", y0, -1, a0, a1, 0.4, H, 5, rnd, mats=PIEDRA_5, lmin=0.55, lmax=1.0, skip=skip_f)
    for (sg, f) in ((-1, -hx), (1, hx)):
        pointed_window("y", f, sg, cy, 1.25, 0.6, 2.2)
        stone_band("y", f, sg, y0 + 0.3, y1 - 0.3, 0.4, H, 5 if sg < 0 else 3, rnd, mats=PIEDRA_5,
                   lmin=0.55, lmax=1.0, skip=((cy - 0.42, cy + 0.42, 1.05, 3.6),))
    for a in (-1.35, 1.35): pointed_window("x", y1, 1, a, 1.3, 0.5, 2.0, mullion=False)
    for (x, y, sx, sy, nq) in ((-hx, y0, -1, -1, 5), (hx, y0, 1, -1, 5), (hx, y1, 1, 1, 3), (-hx, y1, -1, 1, 3)):
        quoins(x, y, sx, sy, 0.4, H, nq, mat="Piedra_Clara")
    for sg in (-1, 1):   # los contrafuertes del frente, entre la ventana y la esquina
        bx = sg * 2.62
        box((0.34, 0.42, 2.6), (bx, y0 - 0.21, 1.3), "Piedra_Clara")
        prism([(bx - 0.17, 2.6), (bx + 0.17, 2.6), (bx + 0.17, 2.75), (bx - 0.17, 2.75)], y0 - 0.42, y0, "Piedra_Esquina")
        o = prism_x([(y0 - 0.42, 2.75), (y0, 2.75), (y0, 3.25)], bx - 0.17, bx + 0.17, "Piedra_Esquina")
    # los hastiales de piedra, un poco más altos que el techo, con su albardilla
    k = 0.32 / tp
    for sg in (-1, 1):
        def gab(sg=sg): return gable_tri_x(sg * (hx - 0.15), hy + k, H, pitch, "Piedra", T=0.3)
        apex = placed(gab, (0, cy, 0))
        for side in (-1, 1):
            a = Vector((sg * (hx - 0.15), cy + side * (hy + k), H + 0.02)); b = Vector((sg * (hx - 0.15), cy, apex + 0.02))
            obox(a, b, (0, side * math.sin(math.radians(pitch)), math.cos(math.radians(pitch))), 0.38, 0.12, "Piedra_Clara")
    for sg in (-1, 1):   # el óculo de cada hastial
        ring8 = lambda r: [(cy + r * math.cos(math.tau * i / 8 + math.pi / 8), H + 1.05 + r * math.sin(math.tau * i / 8 + math.pi / 8)) for i in range(8)]
        face_prism("y", sg * hx, sg, ring8(0.3), 0.05, "Piedra_Clara")
        face_prism("y", sg * hx, sg, ring8(0.2), 0.08, "Vidrio_Osc")
    xg = hx - 0.15
    box((0.12, 0.12, 0.7), (xg, cy, apex + 0.4), "Piedra_Esquina")            # la cruz del hastial de atrás
    box((0.12, 0.42, 0.12), (xg, cy, apex + 0.52), "Piedra_Esquina")
    Az, eave_z = roof_x(hx - 0.15, hy, H, pitch, 0.3, 0.0, "pizarra", rnd, cy=cy)
    # el campanario adelante, sobre la puerta
    tw, ty0, ty1, TH = T5_TW, T5_TY0, T5_TY1, T5_TH
    tcy = (ty0 + ty1) / 2
    box((2 * tw + 0.14, ty1 - ty0 + 0.14, 0.45), (0, tcy, 0.225), "Piedra_Osc")
    box((2 * tw, ty1 - ty0, TH), (0, tcy, TH / 2), "Piedra")
    for (x, sx) in ((-tw, -1), (tw, 1)): quoins(x, ty0, sx, -1, 0.45, TH, 9, mat="Piedra_Clara", L=0.38, S=0.22)
    for z in (H, TH - 0.12): box((2 * tw + 0.16, ty1 - ty0 + 0.16, 0.16), (0, tcy, z), "Piedra_Clara")
    arched_door("x", ty0, -1, 0.0, 0.6, 0.95, 2.05)
    steps(-0.72, 0.72, ty0, 4, 0.23, 0.15, cheeks=0.22)
    pointed_window("x", ty0, -1, 0.0, 3.35, 0.42, 1.3, mullion=False)
    pointed_window("y", -tw, -1, tcy, 5.05, 0.36, 0.95, mullion=False)
    # la campana entre cuatro pilares, el cerramiento, el chapitel de pizarra y la veleta
    zb, zt = TH, TH + 1.3
    for (dx, dy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        box((0.28, 0.28, zt - zb), (dx * (tw - 0.14), tcy + dy * ((ty1 - ty0) / 2 - 0.14), (zb + zt) / 2), "Piedra")
    for (a, f, s, axis) in ((0.0, ty0, -1, "x"), (tcy, -tw, -1, "y")):   # el arco de arriba de la abertura
        face_prism(axis, f, s, [(a - 0.52, zt - 0.26), (a + 0.52, zt - 0.26), (a + 0.52, zt), (a - 0.52, zt)], 0.06, "Piedra_Clara")
    bell(0.0, tcy, zt - 0.28, s=1.7)
    box((2 * tw + 0.2, ty1 - ty0 + 0.2, 0.22), (0, tcy, zt + 0.11), "Piedra_Clara")
    pyramid(0.0, tcy, zt + 0.22, tw + 0.12, 1.75, "Pizarra_Azul")
    top = zt + 0.22 + 1.75
    beam((0, tcy, top - 0.15), (0, tcy, top + 0.55), 0.025, "Hierro")
    box((0.32, 0.02, 0.03), (0.0, tcy, top + 0.22), "Hierro")              # la flecha
    box((0.05, 0.03, 0.08), (0.17, tcy, top + 0.22), "Hierro", rot=(0, 0.8, 0))
    box((0.16, 0.04, 0.1), (0.0, tcy, top + 0.4), "Hierro")                # el gallo: el cuerpo, la cola y la cabeza
    box((0.05, 0.04, 0.13), (-0.09, tcy, top + 0.47), "Hierro", rot=(0, 0.4, 0))
    box((0.05, 0.04, 0.07), (0.08, tcy, top + 0.48), "Hierro")
    banner(1.18, -2.0, h=2.7)
    banner(-1.18, -2.0, h=2.7, side=-1)
    print("AYUNTAMIENTO 5: cumbrera %.2f, alero %.2f, punta de la veleta %.2f" % (Az, eave_z, top + 0.55))

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"ayuntamiento_1": ayuntamiento_1, "ayuntamiento_2": ayuntamiento_2, "ayuntamiento_3": ayuntamiento_3,
          "ayuntamiento_4": ayuntamiento_4, "ayuntamiento_5": ayuntamiento_5, "armazon_ayuntamiento": armazon_ayuntamiento}
TRIS = {}

def finalize(name):
    """Junta todo en una sola malla con el nombre de la pieza, facetada, y exporta."""
    ACC.build(name)
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obs) > 1: bpy.ops.object.join()
    p = act(); p.name = name; p.data.name = name
    bpy.ops.object.shade_flat()
    tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    TRIS[name] = tris
    per = {}
    for f in p.data.polygons:
        m = p.material_slots[f.material_index].material.name if p.material_slots else "?"
        per[m] = per.get(m, 0) + len(f.vertices) - 2
    print("AYUNTAMIENTO", name, "triangulos", tris, "·", ", ".join("%s %d" % kv for kv in sorted(per.items(), key=lambda kv: -kv[1])[:10]))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

# ── Las fotos y las medidas (desde el glb exportado) ────────────────────────
def stage():
    """La luz de las fotos de salmar_obras.py: el sol, el cielo y el pasto."""
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    g = act(); g.name = "_suelo"; gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.15, 1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    sc.render.engine = "BLENDER_EEVEE"

def load(name, folder=None, offset=(0, 0, 0)):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder or OUT, name + ".glb"))
    new = [o for o in set(bpy.context.scene.objects) - before]
    for o in new:
        if o.parent is None: o.location += Vector(offset)
    bpy.context.view_layer.update()
    return new

def bbox(objs):
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH" or not o.visible_get(): continue
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
    return lo, hi

def shoot(path, objs, view, lens=50, res=(1000, 750), ortho=False, margin=0.8, target=None):
    sc = bpy.context.scene
    lo, hi = bbox(objs)
    c = (lo + hi) / 2 if target is None else Vector(target)
    rad = (hi - lo).length / 2
    cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    d = Vector(view).normalized()
    if ortho:
        cam.type = "ORTHO"; cam.ortho_scale = max(hi.x - lo.x, (hi.y - lo.y) * res[0] / res[1]) * margin
        co.location = c + d * 30.0
    else:
        cam.lens = lens
        fov = 2 * math.atan(18.0 / lens) * min(1.0, res[1] / res[0])
        co.location = c + d * (rad / math.sin(fov / 2) * margin)
    cam.clip_end = 500
    co.rotation_euler = (c - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co)

def marker_mat(name, col):
    mk = bpy.data.materials.new(name); mk.use_nodes = True
    b = mk.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = 2.0
    return mk

def outline(cx, cy, w, d, z, mat, t=0.05):
    marks = []
    for (a, bb) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        p0 = Vector((cx + a[0] * w / 2, cy + a[1] * d / 2, z)); p1 = Vector((cx + bb[0] * w / 2, cy + bb[1] * d / 2, z))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2); m = act()
        m.scale = (max(abs(p1.x - p0.x), t), max(abs(p1.y - p0.y), t), 0.02); m.data.materials.append(mat); marks.append(m)
    return marks

MEDIDAS = os.path.join(SHOTS, "medidas.json")
GROUND_Z = 0.3   # lo que está a menos de esto del suelo "toca el suelo"
EPS = 0.005

def measure(name, meshes):
    """Las medidas del glb reimportado (Blender: x, y con el frente en −Y, z arriba)."""
    pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    tris = sum(len(f.vertices) - 2 for o in meshes for f in o.data.polygons)
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    gnd = [p for p in pts if p.z < GROUND_Z]
    body = [p for p in gnd if p.y >= -PLANTA_D / 2 - EPS]
    front = [p for p in gnd if p.y < -PLANTA_D / 2 - EPS]
    def bb(ps): return [round(min(p.x for p in ps), 3), round(min(p.y for p in ps), 3), round(max(p.x for p in ps), 3), round(max(p.y for p in ps), 3)] if ps else None
    e = {"tris": tris, "alto": round(hi.z, 3), "caja_blender": [round(lo.x, 3), round(lo.y, 3), round(hi.x, 3), round(hi.y, 3)],
         "suelo_blender": bb(gnd), "suelo_cuerpo_blender": bb(body), "suelo_adelante_blender": bb(front),
         "permitido_blender": {"cuerpo": [-PLANTA_W / 2, -PLANTA_D / 2, PLANTA_W / 2, PLANTA_D / 2],
                               "adelante": [-PLANTA_W / 2, -PLANTA_D / 2 - PLANTA_FRENTE, PLANTA_W / 2, -PLANTA_D / 2]}}
    g = bb(gnd)
    e["suelo_godot"] = {"x": [g[0], g[2]], "z": [round(-g[3], 3), round(-g[1], 3)]} if g else None
    problems = []
    for p in body:
        if abs(p.x) > PLANTA_W / 2 + EPS or p.y > PLANTA_D / 2 + EPS: problems.append("cuerpo"); break
    for p in front:
        if abs(p.x) > PLANTA_W / 2 + EPS or p.y < -PLANTA_D / 2 - PLANTA_FRENTE - EPS: problems.append("adelante"); break
    if tris > 3000: problems.append("triangulos")
    e["dentro_de_la_planta"] = not any(k in problems for k in ("cuerpo", "adelante"))
    e["avisos"] = problems
    print("MEDIDA %s: %d triángulos, alto %.2f; suelo x %.2f…%.2f, y %.2f…%.2f (adelante: %s) %s"
          % (name, tris, hi.z, g[0], g[2], g[1], g[3], bb(front), ("AVISO " + ", ".join(problems)) if problems else "ok"))
    return e

def save_measure(name, e):
    os.makedirs(SHOTS, exist_ok=True)
    old = {}
    if os.path.exists(MEDIDAS):
        try: old = json.load(open(MEDIDAS))
        except Exception: old = {}
    old[name] = e
    json.dump(old, open(MEDIDAS, "w"), indent=1)

def cull(objs):
    """Las fotos con la cara de atrás descartada, como las ve Godot: una placa al revés se vería hueca."""
    for o in objs:
        if o.type == "MESH":
            for sl in o.material_slots:
                if sl.material: sl.material.use_backface_culling = True

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    cull(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    save_measure(name, measure(name, meshes))
    shoot(os.path.join(SHOTS, name + "_ref.png"), meshes, (-0.85, -1.15, 0.7), margin=0.85)
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.85)
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.9)
    red, orange = marker_mat("R", (1, 0.05, 0.05)), marker_mat("N", (1.0, 0.5, 0.05))
    lo, hi = bbox(meshes)
    marks = outline(0, 0, PLANTA_W, PLANTA_D, hi.z + 0.2, red)
    marks += outline(0, -PLANTA_D / 2 - PLANTA_FRENTE / 2, PLANTA_W, PLANTA_FRENTE, hi.z + 0.2, orange)
    shoot(os.path.join(SHOTS, name + "_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1000, 800), margin=1.15, target=(0, -0.4, 0))
    for m in marks: bpy.data.objects.remove(m)

def render_lineup():
    reset(); stage()
    objs = []
    names = [n for n in ("armazon_ayuntamiento", "ayuntamiento_1", "ayuntamiento_2", "ayuntamiento_3", "ayuntamiento_4", "ayuntamiento_5")
             if os.path.exists(os.path.join(OUT, n + ".glb"))]
    for i, n in enumerate(names):
        objs += load(n, offset=((i - (len(names) - 1) / 2) * 8.5, 0, 0))
    cull(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if meshes:
        shoot(os.path.join(SHOTS, "niveles.png"), meshes, (-0.35, -1.15, 0.55), res=(1800, 700), margin=0.55)
    # los de piedra al lado de la casa de piedra que ya está en el juego (los tonos con la misma luz)
    reset(); stage()
    objs = []
    for (n, x) in (("casa_piedra", -7.5), ("ayuntamiento_4", 0.0), ("ayuntamiento_5", 7.5)):
        if os.path.exists(os.path.join(OUT, n + ".glb")): objs += load(n, offset=(x, 0, 0))
    cull(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if meshes:
        shoot(os.path.join(SHOTS, "piedra_comparada.png"), meshes, (-0.35, -1.15, 0.6), res=(1500, 700), margin=0.6)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); fn(); finalize(n)
    done.append(n)
if RENDER or RENDER_ONLY:
    for n in done: render_piece(n)
    render_lineup()
