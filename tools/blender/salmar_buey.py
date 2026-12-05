# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el buey (paso 10·3; panel 1 de docs/referencias/fase10/logistica_1_bueyes.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_buey.py -- <carpeta_salida> [render] [tiras]
#        (el juego lo lee de assets/animals/buey.glb; "render": fotos de cada animación; "tiras": una
#        tira de cuadros por animación, para juntar con tools/sondas/hoja.py)
#
#  El pulido del buey (4 de diciembre): el de antes era un tubo con patas de ciervo, y caminaba con
#  cinco poses (los cascos patinaban). Este:
#   - Facetado como la referencia: un buey de trabajo, ancho y hondo, con la giba crema en la cruz, la
#     cara blanca con los cachetes colorados, los cuernos cortos que se abren y suben, la papada, la cola
#     con su borla, las pezuñas partidas, el yugo de madera con su arco y el bozal. Cada cara con un
#     tono apenas distinto (como la luz en la referencia).
#   - Un esqueleto de verdad (25 huesos): el cuerpo, dos del cuello, la cabeza, la quijada, las orejas,
#     tres de la cola y cuatro por pata. Las juntas se doblan con peso repartido (sin grietas).
#   - Las patas se resuelven con IK: en cada cuadro se dice dónde está el casco y cuánto se dobla el
#     carpo (o el corvejón) y se calcula el resto. Apoyado, el casco va hacia atrás justo a la velocidad
#     del cuerpo: caminando a WALK_V no patina (el juego pone la animación a la velocidad que camina).
#  Animaciones:
#   - "caminar" (en bucle): al paso, las cuatro patas una por una (atrás-izq, adelante-izq,
#     atrás-der, adelante-der), el lomo sube y baja, se mece y cabecea con cada mano.
#   - "quieto" (bucle): respira, mueve las orejas y la cola, mira a un lado y al otro.
#   - "pastar" (bucle): la cabeza al pasto, arranca un bocado de un tirón y mastica.
#   - "rumiar" (bucle): de pie, la cabeza baja, muele de costado.
#   - "echarse" (una vez): baja la cabeza, se arrodilla con las de adelante, después baja las de atrás
#     y se acomoda de costado.
#   - "echado" (bucle): respira y rumia, mira, las orejas y la cola.
#   - "levantarse" (una vez): al revés, como el vacuno: se impulsa con la cabeza, levanta primero el
#     anca y después las manos, una y otra.
#  Contrato con el juego (como los animales): mira a −Y de Blender (+Z en Godot); el origen en el
#  suelo, entre las patas. src/world/oxen_view.gd (WALK_V, YOKE, NOSE, TRACES) y
#  src/work/oxen_run.gd (LIE_S, RISE_S) dependen de las medidas de acá.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, Quaternion

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv[1:]
STRIPS = "tiras" in argv[1:]
FPS = 24
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FWD = Vector((0, -1, 0))   # adelante

# El paso (OxenView.WALK_V = STRIDE_M / ciclo)
WALK_FRAMES = 26                      # un ciclo de caminar: 1,08 s
STRIDE_M = 0.92                       # lo que avanza el cuerpo en un ciclo (0,85 m/s: el paso del boyero)
WALK_V = STRIDE_M / (WALK_FRAMES / FPS)
LIE_FRAMES = 80                       # echarse (OxenRun.LIE_S = 80/24)
RISE_FRAMES = 68                      # levantarse (OxenRun.RISE_S = 68/24)

PALETTE = {  # sRGB. Calibrado en el juego: cinco bueyes iguales con distinto pelo bajo la misma luz, comparados
    # con la referencia (el pelo terracota #a35a37 al sol y la crema #f1d493). El color de la referencia tal cual
    # salía naranja zanahoria (la luz dorada y el AgX suben el rojo); uno más oscuro salía bordó.
    "Pelo": (0.52, 0.32, 0.215), "Pelo_B": (0.52, 0.32, 0.215), "Pelo_C": (0.52, 0.32, 0.215),
    "Pelo_Osc": (0.36, 0.22, 0.15),
    "Crema": (0.61, 0.52, 0.35), "Crema_B": (0.55, 0.465, 0.315),
    "Hocico": (0.60, 0.46, 0.38), "Nariz": (0.22, 0.14, 0.12), "Ojo": (0.05, 0.035, 0.03),
    "Cuerno": (0.66, 0.59, 0.47), "Cuerno_Punta": (0.46, 0.40, 0.33),
    "Pezuna": (0.20, 0.14, 0.12), "Borla": (0.18, 0.12, 0.09),
    "Yugo": (0.46, 0.33, 0.20), "Yugo_Osc": (0.30, 0.21, 0.13), "Cuero": (0.25, 0.17, 0.11),
}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.92 if not n.startswith(("Cuerno", "Pezuna", "Nariz", "Ojo")) else 0.6
    MATS[n] = m; return m

def coat(base, k):
    """El tono de una cara del pelo: el de base (como la referencia, las facetas las arma la luz; con tonos
    distintos por cara se veía a cuadros)."""
    return base

# ── Las piezas: malla con su material por cara y su peso por vértice ─────────
PARTS = []
def make_obj(name, verts, faces, mats, weights):
    """verts: [Vector]; faces: [(idx…)]; mats: [nombre por cara]; weights: [{hueso: peso} por vértice]."""
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    names = []
    for mn in mats:
        if mn not in names: names.append(mn)
    for mn in names: o.data.materials.append(M(mn))
    for p, mn in zip(o.data.polygons, mats):
        p.material_index = names.index(mn); p.use_smooth = False
    groups = {}
    for i, w in enumerate(weights):
        for bone, val in w.items():
            if bone not in groups: groups[bone] = o.vertex_groups.new(name=bone)
            groups[bone].add([i], val, "REPLACE")
    PARTS.append(o)
    return o

def ring_mesh(rings, cap0=True, cap1=True):
    """Anillos con la misma cantidad de puntos → caras (quads) y tapas."""
    n = len(rings[0]); verts = [v for r in rings for v in r]; faces = []
    for i in range(len(rings) - 1):
        for k in range(n):
            a = i * n + k; b = i * n + (k + 1) % n
            faces.append((a, b, b + n, a + n))
    if cap0: faces.append(tuple(range(n - 1, -1, -1)))
    if cap1: faces.append(tuple((len(rings) - 1) * n + k for k in range(n)))
    return verts, faces

def face_center(verts, f): return sum((verts[i] for i in f), Vector()) / len(f)
def face_normal(verts, f):
    a, b, c = verts[f[0]], verts[f[1]], verts[f[2]]
    nrm = (b - a).cross(c - a)
    return nrm.normalized() if nrm.length > 1e-9 else Vector((0, 0, 1))

def outward(nrm, c, center):
    """La normal de una cara, para afuera (la de face_normal depende del orden de los puntos)."""
    return -nrm if nrm.dot(c - center) < 0 else nrm

def section(y, zt, zb, w, wt, wb, ridge, keel, bulge=0.0, bulge_lo=0.0, cx=0.0):
    """El corte de un cajón con las aristas biseladas (12 puntos, planos grandes como la referencia): el
    lomo apenas en cresta, la panza (o la papada) apenas en quilla. Arriba, la izquierda (+X), abajo, la
    derecha. `bulge`, `bulge_lo`: el costado de arriba y el de abajo, un poco para afuera o para adentro: la paleta
    y la cadera se abren arriba y se meten abajo, y la luz arma los planos en diagonal de la referencia."""
    h = zt - zb
    pts2 = [(0, zt + ridge), (wt, zt), (w + bulge, zt - 0.22 * h), (w + bulge_lo, zb + 0.34 * h), (w * 0.9, zb + 0.13 * h), (wb, zb), (0, zb - keel)]
    full = pts2 + [(-x, z) for (x, z) in reversed(pts2[1:-1])]
    return [Vector((cx + x, y, z)) for (x, z) in full]

# ── El esqueleto ────────────────────────────────────────────────────────────
# Medidas de la referencia (m): 1,45 a la cruz; el cajón del cuerpo de 1,7 de largo y 0,85 de hondo (la
# panza a 0,58 del suelo); patas cortas y gruesas; casi sin cuello; la cabeza grande (0,62) y alta.
# Mira a −Y; izquierda = +X.
LEGS = ("del_izq", "del_der", "tra_izq", "tra_der")
def side_x(leg): return 1.0 if leg.endswith("izq") else -1.0
LEG_REST = {   # la pata derecha es la izquierda espejada: hombro/cadera, codo/babilla, carpo/corvejón, menudillo, punta del casco
    "del": [Vector((0.19, -0.58, 1.15)), Vector((0.19, -0.50, 0.62)), Vector((0.19, -0.545, 0.335)), Vector((0.19, -0.55, 0.125)), Vector((0.19, -0.615, 0.0))],
    "tra": [Vector((0.19, 0.58, 1.14)), Vector((0.19, 0.44, 0.72)), Vector((0.19, 0.645, 0.425)), Vector((0.19, 0.62, 0.125)), Vector((0.19, 0.555, 0.0))],
}
def leg_pts(leg):
    s = side_x(leg); return [Vector((p.x * s, p.y, p.z)) for p in LEG_REST[leg[:3]]]

BONES = {
    "cuerpo": ((0, 0.70, 1.0), (0, -0.70, 1.0), None),
    "cuello": ((0, -0.40, 0.98), (0, -0.78, 1.17), "cuerpo"),   # hondo, dentro del pecho: así llega al pasto
    "nuca": ((0, -0.78, 1.17), (0, -1.00, 1.40), "cuello"),
    "cabeza": ((0, -1.00, 1.40), (0, -1.47, 1.00), "nuca"),
    "quijada": ((0, -1.10, 1.00), (0, -1.40, 0.84), "cabeza"),
    "oreja_izq": ((0.20, -1.10, 1.27), (0.41, -1.12, 1.21), "cabeza"),
    "oreja_der": ((-0.20, -1.10, 1.27), (-0.41, -1.12, 1.21), "cabeza"),
    "cola1": ((0, 0.86, 1.34), (0, 0.905, 1.10), "cuerpo"),
    "cola2": ((0, 0.905, 1.10), (0, 0.92, 0.80), "cola1"),
    "cola3": ((0, 0.92, 0.80), (0, 0.925, 0.48), "cola2"),
}
SEG = ("sup", "med", "inf", "casco")
for leg in LEGS:
    p = leg_pts(leg)
    for i, sname in enumerate(SEG):
        BONES["pata_%s_%s" % (leg, sname)] = (tuple(p[i]), tuple(p[i + 1]), "cuerpo" if i == 0 else "pata_%s_%s" % (leg, SEG[i - 1]))

def build_rig():
    arm = bpy.data.objects.new("buey", bpy.data.armatures.new("buey"))
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for n, (h, t, p) in BONES.items():
        b = eb.new(n); b.head = h; b.tail = t; b.roll = 0.0
    for n, (h, t, p) in BONES.items():
        if p: eb[n].parent = eb[p]; eb[n].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm

# ── El cuerpo: un cajón hondo con el anca plana ─────────────────────────────
# (y, lomo, panza, semiancho, semiancho arriba, semiancho abajo, cresta, quilla, costado afuera)
BODY_KEYS = [
    (0.875, 1.31, 0.70, 0.25, 0.17, 0.16, 0.0, 0.0, 0.0),       # la cara de atrás del anca, plana
    (0.80, 1.385, 0.58, 0.32, 0.25, 0.21, 0.01, 0.0, 0.01),     # el borde del anca (las nalgas), con las puntas de los isquiones
    (0.55, 1.40, 0.51, 0.34, 0.27, 0.235, 0.012, 0.02, 0.045, -0.03),  # la cadera: las puntas de la cadera arriba
    (0.25, 1.40, 0.48, 0.35, 0.235, 0.25, 0.01, 0.035, -0.01),
    (-0.05, 1.41, 0.465, 0.355, 0.22, 0.26, 0.01, 0.05, -0.01, 0.02),  # el barril, la panza que cuelga (hondo: las patas, 36 % del alto)
    (-0.36, 1.445, 0.475, 0.35, 0.205, 0.25, 0.022, 0.04, -0.005),# las costillas, subiendo a la cruz
    (-0.60, 1.475, 0.50, 0.34, 0.20, 0.22, 0.045, 0.045, 0.05, -0.035), # la cruz con la giba y la paleta (la punta del hombro afuera)
    (-0.78, 1.43, 0.54, 0.31, 0.19, 0.18, 0.025, 0.05, 0.01),
    (-0.87, 1.33, 0.62, 0.25, 0.15, 0.14, 0.0, 0.05, 0.0),      # el frente del pecho, hondo
]
def body():
    rings = []
    for i, k in enumerate(BODY_KEYS):
        ring = section(*k)
        if 0 < i < len(BODY_KEYS) - 1:   # los costados apenas quebrados: la luz arma facetas triangulares, como la referencia
            r = random.Random(77 + i)
            for j in (2, 3, 9, 10):
                ring[j] = ring[j] + Vector((math.copysign(r.uniform(-0.004, 0.012), ring[j].x), r.uniform(-0.03, 0.03), r.uniform(-0.02, 0.02)))
        rings.append(ring)
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        nrm = outward(face_normal(verts, f), c, Vector((0, c.y, 1.0)))
        mat = "Pelo"
        # La giba crema: arriba en la cruz y el lomo de adelante, bajando un poco por la paleta
        if nrm.z > 0.3 and -0.9 < c.y < -0.12: mat = "Crema"
        # El pecho crema por delante, debajo del arco (la referencia, de tres cuartos)
        if c.y < -0.74 and c.z < 0.92 and nrm.y < 0.2: mat = "Crema"
        if nrm.z > 0.3 and -0.12 <= c.y < 0.05 and abs(c.x) < 0.12: mat = "Crema"
        if abs(nrm.x) > 0.5 and -0.75 < c.y < -0.45 and c.z > 1.22: mat = "Crema"
        # La panza crema, entre las patas: abajo y el bisel de abajo de los costados (la franja que se ve de
        # costado), elegidos por su lugar en el corte (k: 5 a 8 son los de abajo)
        k = fi % 12 if fi < (len(rings) - 1) * 12 else -1
        if (k in (6, 7) and -0.9 < c.y < 0.5) or (k in (5, 8) and -0.9 < c.y < 0.05): mat = "Crema_B"   # ancha adelante, se angosta hacia el anca
        mats.append(coat(mat, fi))
    make_obj("Cuerpo", verts, faces, mats, [{"cuerpo": 1.0}] * len(verts))

def neck():
    """El cuello: corto y grueso, sale de arriba del pecho y se mete en la cabeza (al pastar se estira
    fuera del cuerpo). Debajo, la papada crema hasta el pecho."""
    keys = [(-0.62, 1.15, 0.26, 0.29), (-0.80, 1.18, 0.255, 0.29), (-0.93, 1.19, 0.235, 0.27), (-1.05, 1.17, 0.2, 0.23)]
    wts = [{"cuerpo": 0.6, "cuello": 0.4}, {"cuello": 0.75, "nuca": 0.25}, {"cuello": 0.3, "nuca": 0.7}, {"nuca": 1.0}]
    rings = []
    for (y, zc, w, h) in keys:
        pts2 = [(0, h + 0.01), (w * 0.62, h), (w, h * 0.35), (w, -h * 0.4), (w * 0.6, -h), (0, -h - 0.01)]
        full = pts2 + [(-x, z) for (x, z) in reversed(pts2[1:-1])]
        rings.append([Vector((x, y, zc + z)) for (x, z) in full])
    verts, faces = ring_mesh(rings)
    mats = [coat("Pelo", 300 + i) for i in range(len(faces))]
    make_obj("Cuello", verts, faces, mats, [wts[i // 10] for i in range(len(verts))])
    # La papada: una cuña crema que cuelga de la garganta al pecho
    keys = [(-1.04, 1.0, 0.88, 0.11), (-0.95, 0.98, 0.68, 0.15), (-0.85, 0.95, 0.55, 0.17), (-0.72, 0.9, 0.50, 0.14)]
    wts = [{"nuca": 0.6, "cuello": 0.4}, {"cuello": 0.7, "cuerpo": 0.3}, {"cuello": 0.3, "cuerpo": 0.7}, {"cuerpo": 1.0}]
    rings = []
    for (y, zt, zb, w) in keys:
        pts2 = [(0, zt), (w, zt - 0.03), (w * 0.75, zb + 0.08), (0, zb)]
        full = pts2 + [(-x, z) for (x, z) in reversed(pts2[1:-1])]
        rings.append([Vector((x, y, z)) for (x, z) in full])
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        mats.append("Crema" if c.y < -0.78 or c.z < 0.8 else coat("Pelo", 400 + fi))
    make_obj("Papada", verts, faces, mats, [wts[i // 6] for i in range(len(verts))])

# ── La cabeza: una cuña grande, la cara blanca ──────────────────────────────
POLL, MUZZLE = Vector(BONES["cabeza"][0]), Vector(BONES["cabeza"][1])
HEAD_AXIS = (MUZZLE - POLL).normalized()
HEAD_UP = HEAD_AXIS.cross(X).normalized()          # perpendicular, hacia arriba-adelante (la frente)
if HEAD_UP.z < 0: HEAD_UP = -HEAD_UP
HEAD_LEN = (MUZZLE - POLL).length
def head_point(t, x, u):
    """Un punto de la cabeza: `t` a lo largo (0 la nuca, 1 la nariz), `x` al costado, `u` hacia la frente
    (la línea de la frente es el eje; la quijada queda hacia −u)."""
    return POLL + HEAD_AXIS * (t * HEAD_LEN) + X * x + HEAD_UP * u

# (t, semiancho arriba, semiancho al medio, semiancho abajo, sobre la frente, hasta la quijada)
HEAD_KEYS = [   # una cuña: alta atrás (la quijada casi horizontal), baja en el hocico
    (-0.03, 0.17, 0.205, 0.185, 0.05, 0.44),
    (0.20, 0.185, 0.23, 0.195, 0.045, 0.50),  # los ojos, los cachetes (una cabeza de bloque, como la referencia)
    (0.50, 0.165, 0.19, 0.17, 0.035, 0.41),
    (0.80, 0.15, 0.17, 0.155, 0.03, 0.30),
    (0.95, 0.155, 0.175, 0.16, 0.025, 0.25),  # el hocico, ancho
    (1.00, 0.14, 0.155, 0.145, 0.012, 0.20),
]
def head_ring(t, wt, wm, wb, up, dn, grow=1.0):
    pts = [(0, up + 0.01), (wt, up), (wm, -dn * 0.3), (wm * 0.97, -dn * 0.62), (wb, -dn), (0, -dn - 0.005)]
    full = pts + [(-x, u) for (x, u) in reversed(pts[1:-1])]
    return [head_point(t, x * grow, (u + 0.0) * grow if u > 0 else u * grow) for (x, u) in full]

def head_at(t):
    """La sección de la cabeza en `t` (interpolada entre las claves)."""
    for a, b in zip(HEAD_KEYS, HEAD_KEYS[1:]):
        if a[0] <= t <= b[0]:
            k = (t - a[0]) / (b[0] - a[0])
            return tuple(x + (y - x) * k for x, y in zip(a, b))
    return HEAD_KEYS[-1]

def head():
    rings = [head_ring(*k) for k in HEAD_KEYS]
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        t = (c - POLL).dot(HEAD_AXIS) / HEAD_LEN
        u = (c - POLL).dot(HEAD_UP)
        nrm = outward(face_normal(verts, f), c, head_point(t, 0, -0.12))
        side = abs(nrm.x)
        front = nrm.dot(HEAD_UP)
        if t > 0.88 and u < -0.02: mat = "Hocico"          # el hocico rosado
        elif t > 0.9: mat = "Hocico"
        elif front > 0.55: mat = "Crema"                   # la frente y la cara, blancas
        elif side > 0.55 and u > -0.2 and t < 0.75: mat = "Pelo"   # los cachetes colorados, alrededor de los ojos
        elif front > 0.0 and t > 0.3: mat = "Crema"
        elif t < 0.06 and nrm.z > 0.2: mat = "Crema"       # la nuca, crema entre los cuernos
        else: mat = "Pelo"
        mats.append(coat(mat, 500 + fi))
    make_obj("Cabeza", verts, faces, mats, [{"cabeza": 1.0}] * len(verts))
    # La quijada: el mentón y la boca, abajo (mastica)
    keys = [(0.20, 0.17, 0.42, 0.52), (0.50, 0.15, 0.34, 0.43), (0.80, 0.13, 0.25, 0.32), (0.94, 0.125, 0.21, 0.27)]
    rings = []
    for (t, w, top, bot) in keys:
        pts = [(0, -top), (w, -top - 0.01), (w * 0.85, -bot), (0, -bot - 0.01)]
        full = pts + [(-x, u) for (x, u) in reversed(pts[1:-1])]
        rings.append([head_point(t, x, u) for (x, u) in full])
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        t = (c - POLL).dot(HEAD_AXIS) / HEAD_LEN
        mats.append("Hocico" if t > 0.85 else coat("Pelo", 700 + fi))
    make_obj("Quijada", verts, faces, mats, [{"quijada": 1.0}] * len(verts))
    # La nariz: las dos fosas oscuras en la punta
    for s in (1, -1):
        v, f = box_geo(head_point(1.004, s * 0.055, -0.075), (0.045, 0.03, 0.03), HEAD_AXIS)
        make_obj("Fosa", v, f, ["Nariz"] * len(f), [{"cabeza": 1.0}] * len(v))
    # Los ojos, a los costados, en lo colorado
    for s in (1, -1):
        v, f = box_geo(head_point(0.24, s * 0.228, -0.12), (0.03, 0.085, 0.075), HEAD_AXIS)
        make_obj("Ojo", v, f, ["Ojo"] * len(f), [{"cabeza": 1.0}] * len(v))
    # Los cuernos: gruesos, salen de arriba de la frente para los costados y se curvan para arriba
    for s in (1, -1):
        b = head_point(0.04, s * 0.15, 0.03)
        pts = [b, b + Vector((s * 0.11, 0.0, 0.01)), b + Vector((s * 0.21, -0.01, 0.05)), b + Vector((s * 0.27, -0.04, 0.13)),
               b + Vector((s * 0.28, -0.09, 0.22)), b + Vector((s * 0.26, -0.14, 0.27))]   # la punta para adelante
        v, f = tube_geo(pts, [0.085, 0.078, 0.065, 0.05, 0.032, 0.008], 6)
        mats = []
        for ff in f:
            c = face_center(v, ff)
            mats.append("Cuerno_Punta" if c.z > b.z + 0.2 else "Cuerno")
        make_obj("Cuerno", v, f, mats, [{"cabeza": 1.0}] * len(v))
    # Las orejas: hojas anchas que salen a los costados, bajo los cuernos
    for s, bone in ((1, "oreja_izq"), (-1, "oreja_der")):
        h0 = Vector(BONES[bone][0]); h1 = Vector(BONES[bone][1])
        d = (h1 - h0)
        pts = [h0 - d * 0.1, h0 + d * 0.35, h0 + d * 0.75, h0 + d * 1.02]
        v, f = tube_geo(pts, [0.04, 0.075, 0.055, 0.01], 6, flat=(0.4, Vector((0, 0.3, 1)).normalized()))
        make_obj("Oreja", v, f, [coat("Pelo", 900 + i) for i in range(len(f))], [{bone: 1.0}] * len(v))
    # La soga del boyero se ata entre los cuernos (OxenView.NOSE): ahí, un nudo de cuero
    c0 = head_point(0.05, 0.0, 0.07)
    v, f = box_geo(c0, (0.09, 0.07, 0.05), HEAD_AXIS)
    make_obj("Nudo", v, f, ["Cuero"] * len(f), [{"cabeza": 1.0}] * len(v))
    print("PUNTO NOSE (Godot) %.3f %.3f %.3f" % (c0.x, c0.z, -c0.y))

def box_geo(c, size, fwd=None):
    """Una caja (verts, caras), con el largo (size[1]) a lo largo de `fwd` si se da."""
    sx, sy, sz = [s / 2 for s in size]
    ax = X; ay = Y; az = Z
    if fwd is not None:
        ay = -fwd.normalized(); ax = X; az = ax.cross(ay).normalized(); ax = ay.cross(az).normalized()
    verts = [c + ax * x * sx + ay * y * sy + az * z * sz for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return verts, faces

def frame_of(d):
    u = (Z if abs(d.dot(Z)) < 0.9 else X).cross(d).normalized()
    return u, d.cross(u).normalized()

def tube_geo(pts, radii, sides, flat=None, rot0=0.0):
    """Un tubo por una línea de puntos. `flat` = (cuánto, hacia dónde): lo aplasta (las orejas)."""
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u, w = frame_of(d)
        ring = []
        for k in range(sides):
            a = rot0 + k * 2 * math.pi / sides
            off = (u * math.cos(a) + w * math.sin(a)) * radii[i]
            if flat:
                k_, dirv = flat
                off = off - dirv * off.dot(dirv) * (1 - k_)
            ring.append(p + off)
        rings.append(ring)
    return ring_mesh(rings)

def loop_tube_geo(ring_pts, r, sides):
    """Un tubo cerrado (un aro) por los puntos."""
    n = len(ring_pts); rings = []
    for i, p in enumerate(ring_pts):
        d = (ring_pts[(i + 1) % n] - ring_pts[i - 1]).normalized()
        u, w = frame_of(d)
        rings.append([p + (u * math.cos(k * 2 * math.pi / sides) + w * math.sin(k * 2 * math.pi / sides)) * r for k in range(sides)])
    verts = [v for rr in rings for v in rr]; faces = []
    for i in range(n):
        j = (i + 1) % n
        for k in range(sides):
            a = i * sides + k; b = i * sides + (k + 1) % sides
            faces.append((a, b, j * sides + (k + 1) % sides, j * sides + k))
    return verts, faces

# ── Las patas: columnas cortas y gruesas que se doblan en cada junta, y la pezuña oscura ─
LEG_RADII = {   # (radio, ubicación como fracción entre dos puntos de LEG_REST): del cuerpo al casco
    "del": [(0.14, 0, 0.0), (0.15, 0, 0.55), (0.175, 1, 0.0), (0.162, 1, 0.5), (0.148, 2, 0.0), (0.133, 2, 0.5), (0.137, 3, 0.0), (0.14, 3, 0.4)],
    "tra": [(0.14, 0, 0.0), (0.155, 0, 0.5), (0.185, 1, 0.0), (0.162, 1, 0.5), (0.145, 2, 0.0), (0.128, 2, 0.5), (0.134, 3, 0.0), (0.137, 3, 0.4)],
}
def legs():
    for leg in LEGS:
        p = leg_pts(leg); bones = ["pata_%s_%s" % (leg, s) for s in SEG]
        pts, radii, wts = [], [], []
        for (r, i, f) in LEG_RADII[leg[:3]]:
            pts.append(p[i].lerp(p[i + 1], f)); radii.append(r)
            if i == 0 and f == 0.0: wts.append({"cuerpo": 0.75, bones[0]: 0.25})   # arriba, metida en el cuerpo
            elif f == 0.0: wts.append({bones[i - 1]: 0.5, bones[i]: 0.5})          # la junta, repartida
            else: wts.append({bones[i]: 1.0})
        v, f = tube_geo(pts, radii, 6, rot0=math.pi / 6)
        mats = []
        for fi, ff in enumerate(f):
            c = face_center(v, ff)
            mats.append("Pelo_Osc" if c.z < 0.11 else coat("Pelo", 1000 + fi + LEGS.index(leg) * 97))
        make_obj("Pata", v, f, mats, [wts[i // 6] for i in range(len(v))])
        # La pezuña: un taco oscuro y ancho, partido adelante
        F, G = p[3], p[4]
        for s in (1, -1):
            c = Vector((G.x + s * 0.066, (F.y + G.y) / 2 - 0.01, 0.06))
            v2 = [c + Vector((x, y, z)) for (x, y, z) in [
                (-0.064, 0.10, -0.06), (0.064, 0.10, -0.06), (0.056, -0.12, -0.06), (-0.056, -0.12, -0.06),
                (-0.063, 0.09, 0.06), (0.063, 0.09, 0.06), (0.05, -0.055, 0.045), (-0.05, -0.055, 0.045)]]
            f2 = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)]
            make_obj("Pezuna", v2, f2, ["Pezuna"] * len(f2), [{bones[3]: 1.0}] * len(v2))

# ── La cola, el yugo ────────────────────────────────────────────────────────
def tail():
    a = [Vector(BONES["cola1"][0]), Vector(BONES["cola1"][1]), Vector(BONES["cola2"][1]), Vector(BONES["cola3"][1])]
    pts = [a[0] + Vector((0, -0.03, 0.02)), a[0].lerp(a[1], 0.5), a[1], a[1].lerp(a[2], 0.5), a[2], a[2].lerp(a[3], 0.4)]
    wts = [{"cuerpo": 0.6, "cola1": 0.4}, {"cola1": 1.0}, {"cola1": 0.5, "cola2": 0.5}, {"cola2": 1.0}, {"cola2": 0.5, "cola3": 0.5}, {"cola3": 1.0}]
    v, f = tube_geo(pts, [0.055, 0.045, 0.035, 0.03, 0.028, 0.028], 6)
    make_obj("Cola", v, f, [coat("Pelo", 1300 + i) for i in range(len(f))], [wts[i // 6] for i in range(len(v))])
    # La borla oscura, en punta
    t0 = a[2].lerp(a[3], 0.25)
    pts = [t0, t0 + Vector((0, 0.004, -0.07)), t0 + Vector((0, 0.008, -0.2)), a[3] + Vector((0, 0.005, -0.07))]
    v, f = tube_geo(pts, [0.03, 0.068, 0.06, 0.008], 6)
    make_obj("Borla", v, f, ["Borla"] * len(f), [{"cola3": 1.0}] * len(v))

YOKE_Y, YOKE_Z = -0.91, 1.50
YOKE_W = {"cuello": 0.45, "nuca": 0.55}   # OxenView: los puntos del yugo se mueven con esta mezcla
def yoke():
    """El yugo de cuello (la referencia): la viga apenas curva sobre la nuca, con dos clavijas que asoman, y
    el arco ancho que abraza el cuello por abajo, delante de la paleta. Con el peso del cuello de abajo (YOKE_W): se mueve con él."""
    rings = []
    for k in range(7):
        x = -0.33 + k * 0.66 / 6
        z = YOKE_Z + 0.04 * (abs(x) / 0.33) ** 2   # las puntas un poco levantadas
        hw, hh = (0.075, 0.06) if abs(x) < 0.28 else (0.065, 0.052)
        rings.append([Vector((x, YOKE_Y + dy, z + dz)) for (dy, dz) in ((-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh))])
    verts, faces = ring_mesh(rings)
    # el anillo va a lo largo de X: los anillos se arman en el plano YZ
    make_obj("Yugo", verts, faces, ["Yugo"] * len(faces), [YOKE_W] * len(verts))
    for s in (1, -1):
        c = Vector((s * 0.235, YOKE_Y, YOKE_Z))
        v, f = tube_geo([c, c + Vector((0, 0, 0.1)), c + Vector((0, 0, 0.14)), c + Vector((0, 0, 0.155))], [0.034, 0.034, 0.03, 0.012], 6)   # la clavija, con la cabeza redonda
        make_obj("Clavija", v, f, ["Yugo"] * len(f), [YOKE_W] * len(v))
    bow = [Vector((0.24, YOKE_Y, YOKE_Z - 0.03)), Vector((0.285, YOKE_Y, 1.30)), Vector((0.28, YOKE_Y + 0.005, 1.06)),
           Vector((0.21, YOKE_Y + 0.01, 0.86)), Vector((0.0, YOKE_Y + 0.015, 0.78)), Vector((-0.21, YOKE_Y + 0.01, 0.86)),
           Vector((-0.28, YOKE_Y + 0.005, 1.06)), Vector((-0.285, YOKE_Y, 1.30)), Vector((-0.24, YOKE_Y, YOKE_Z - 0.03))]
    v, f = tube_geo(bow, [0.062] * len(bow), 6, flat=(0.35, X))   # una banda ancha, como la referencia
    make_obj("Arco", v, f, ["Yugo"] * len(f), [YOKE_W] * len(v))
    print("PUNTO YOKE (Godot) 0 %.3f %.3f · TRACES ±0.33 %.3f %.3f" % (YOKE_Z, -YOKE_Y, YOKE_Z + 0.04, -YOKE_Y))

def finish(arm):
    bpy.ops.object.select_all(action="DESELECT")
    for p in PARTS: p.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    m = bpy.context.active_object; m.name = "buey_malla"
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)   # las caras para afuera (Godot no dibuja la de atrás)
    bpy.ops.object.mode_set(mode="OBJECT")
    m.parent = arm
    am = m.modifiers.new("Armature", "ARMATURE"); am.object = arm
    return m

# ═══ Las poses: matrices en el espacio de la armadura ═════════════════════════
REST = {}
LEN = {}
def cache_rest(arm):
    for b in arm.data.bones:
        REST[b.name] = b.matrix_local.copy()
        LEN[b.name] = b.length

def rot_world(axis, deg): return Quaternion(axis, math.radians(deg))

def child_pose(Mp, parent, child, q_world=None):
    """La pose de un hueso que cuelga de su padre, girado `q_world` (ejes del buey en reposo) en su cabeza."""
    Mc = Mp @ REST[parent].inverted() @ REST[child]
    if q_world is not None:
        R3 = REST[child].to_3x3()
        Mc = Mc @ (R3.inverted() @ q_world.to_matrix() @ R3).to_4x4()
    return Mc

def aim_pose(Mp, parent, child, head, tail):
    """La pose de un hueso de la pata con la cabeza en `head` y la cola hacia `tail`: el giro más corto desde
    como lo deja su padre (no se tuerce)."""
    base = (Mp @ REST[parent].inverted() @ REST[child]).to_3x3()
    d0 = (base @ Vector((0, 1, 0))).normalized()
    q = d0.rotation_difference((tail - head).normalized())
    return Matrix.Translation(head) @ (q.to_matrix() @ base).to_4x4()

def two_bone(S, T, l1, l2, pole):
    d = T - S; dist = d.length
    reach = max(min(dist, l1 + l2 - 1e-4), abs(l1 - l2) + 1e-4)
    u = d.normalized()
    ca = max(-1.0, min(1.0, (l1 * l1 + reach * reach - l2 * l2) / (2 * l1 * reach)))
    sa = math.sqrt(1 - ca * ca)
    v = pole - u * pole.dot(u)
    v = v.normalized() if v.length > 1e-6 else Vector((0, 0, 1))
    return S + u * (l1 * ca) + v * (l1 * sa), max(0.0, dist - (l1 + l2))

DEFICIT = [0.0]   # lo que le faltó a una pata para llegar (se informa: tiene que ser ~0)
DEF_BY = {}
def leg_joints(leg, S, desc):
    """Los puntos de una pata (S, E, K, F, G) según lo que se pide: ("G", casco, dirección del casco, dobles
    del carpo/corvejón) o ("K", carpo/corvejón, dirección de la caña, dirección del casco)."""
    b = ["pata_%s_%s" % (leg, s) for s in SEG]
    l1, l2, l3, l4 = [LEN[n] for n in b]
    front = leg.startswith("del")
    sx = side_x(leg)
    pole_upper = Vector((0, 1, 0)) if front else Vector((0, -1, 0))   # el codo atrás, la babilla adelante
    if desc[0] == "K":
        _, K, dc, dp = desc
        E, miss = two_bone(S, K, l1, l2, pole_upper)
        DEFICIT[0] = max(DEFICIT[0], miss); DEF_BY[leg] = max(DEF_BY.get(leg, 0.0), miss)
        K = E + (K - E).normalized() * l2
        F = K + dc.normalized() * l3
        G = F + dp.normalized() * l4
        return S, E, K, F, G
    _, G, dp, alpha = desc
    F = G - dp.normalized() * l4
    Le = math.sqrt(l2 * l2 + l3 * l3 + 2 * l2 * l3 * math.cos(alpha))
    E, miss = two_bone(S, F, l1, Le, pole_upper)
    DEFICIT[0] = max(DEFICIT[0], miss); DEF_BY[leg] = max(DEF_BY.get(leg, 0.0), miss)
    u = (F - E).normalized()
    knee_side = FWD if front else -FWD   # el carpo sale adelante; el corvejón, atrás
    side = knee_side - u * knee_side.dot(u)
    side = side.normalized() if side.length > 1e-6 else knee_side
    delta = math.asin(max(-1.0, min(1.0, l3 * math.sin(alpha) / max(Le, 1e-4))))
    K = E + (u * math.cos(delta) + side * math.sin(delta)) * l2
    F = K + (F - K).normalized() * l3
    G = F + dp.normalized() * l4
    return S, E, K, F, G

def rest_leg(leg):
    """Lo que pide la pata quieta, como en reposo: el casco donde está, su dirección y el doblez de la junta."""
    p = leg_pts(leg)
    d1 = (p[2] - p[1]).normalized(); d2 = (p[3] - p[2]).normalized()
    return ("G", p[4].copy(), (p[4] - p[3]).normalized(), math.acos(max(-1, min(1, d1.dot(d2)))))

def to_k(leg, S, desc):
    """Cualquier pedido de pata pasado al modo "K" (para mezclar con una pata doblada)."""
    S_, E, K, F, G = leg_joints(leg, S, desc)
    return ("K", K, (F - K).normalized(), (G - F).normalized())

class Pose:
    """Lo que hace el buey en un cuadro, en palabras: el cuerpo (corrido y girado), el cuello, la cabeza, la
    quijada, las orejas, la cola y cada pata."""
    def __init__(self):
        self.off = Vector()        # el cuerpo, corrido (m)
        self.pitch = 0.0           # + = la nariz baja (grados)
        self.roll = 0.0            # + = se inclina a la izquierda
        self.yaw = 0.0             # + = gira a la izquierda
        self.neck = [0.0, 0.0]     # el cuello: baja (+) y gira (+ izquierda)
        self.nape = [0.0, 0.0]     # la nuca
        self.head = [0.0, 0.0, 0.0]  # la cabeza: baja, gira, se ladea
        self.jaw = [0.0, 0.0]      # la quijada: abre (+), muele de costado
        self.ears = [[0.0, 0.0], [0.0, 0.0]]   # cada oreja: cae (+), para atrás (+)
        self.tail = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]   # cada tramo: para atrás/adelante, a los costados
        self.legs = {leg: rest_leg(leg) for leg in LEGS}
        self.scap = {leg: 0.0 for leg in LEGS}   # la paleta corrida (m): estira la mano al caminar

PIVOT = Vector((0, 0, 1.0))
def solve(p):
    """Las matrices de todos los huesos para la pose `p`."""
    out = {}
    R = (rot_world(Z, p.yaw) @ rot_world(X, p.pitch) @ rot_world(Y, p.roll)).to_matrix().to_4x4()
    Mb = Matrix.Translation(PIVOT + p.off) @ R @ Matrix.Translation(-PIVOT) @ REST["cuerpo"]
    out["cuerpo"] = Mb
    out["cuello"] = child_pose(Mb, "cuerpo", "cuello", rot_world(Z, p.neck[1]) @ rot_world(X, p.neck[0]))
    out["nuca"] = child_pose(out["cuello"], "cuello", "nuca", rot_world(Z, p.nape[1]) @ rot_world(X, p.nape[0]))
    out["cabeza"] = child_pose(out["nuca"], "nuca", "cabeza", rot_world(Z, p.head[1]) @ rot_world(X, p.head[0]) @ rot_world(Y, p.head[2]))
    out["quijada"] = child_pose(out["cabeza"], "cabeza", "quijada", rot_world(Z, p.jaw[1]) @ rot_world(X, p.jaw[0]))
    for i, (bone, s) in enumerate((("oreja_izq", 1), ("oreja_der", -1))):
        droop, back = p.ears[i]
        out[bone] = child_pose(out["cabeza"], "cabeza", bone, rot_world(Y, s * droop) @ rot_world(Z, s * back))
    prev, pm = "cuerpo", Mb
    for i, bone in enumerate(("cola1", "cola2", "cola3")):
        bk, sw = p.tail[i]
        out[bone] = child_pose(pm, prev, bone, rot_world(Y, sw) @ rot_world(X, bk))
        prev, pm = bone, out[bone]
    body_from_rest = Mb @ REST["cuerpo"].inverted()
    for leg in LEGS:
        b = ["pata_%s_%s" % (leg, s) for s in SEG]
        S = body_from_rest @ (leg_pts(leg)[0] + Vector((0, p.scap[leg], 0)))
        S, E, K, F, G = leg_joints(leg, S, p.legs[leg])
        out[b[0]] = aim_pose(Mb, "cuerpo", b[0], S, E)
        out[b[1]] = aim_pose(out[b[0]], b[0], b[1], E, K)
        out[b[2]] = aim_pose(out[b[1]], b[1], b[2], K, F)
        out[b[3]] = aim_pose(out[b[2]], b[2], b[3], F, G)
    return out

LAST_Q = {}
def key_pose(arm, frame, p):
    mats = solve(p)
    for pb in arm.pose.bones:
        n = pb.name
        par = arm.data.bones[n].parent
        if par is None: basis = REST[n].inverted() @ mats[n]
        else: basis = (mats[par.name] @ REST[par.name].inverted() @ REST[n]).inverted() @ mats[n]
        loc, q, _ = basis.decompose()
        prev = LAST_Q.get(n)
        if prev is not None and prev.dot(q) < 0: q = -q   # que la interpolación no dé la vuelta larga
        LAST_Q[n] = q
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        pb.location = loc
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)

def new_action(arm, name):
    arm.animation_data_create()
    act = bpy.data.actions.new(name); act.use_fake_user = True
    arm.animation_data.action = act
    LAST_Q.clear()
    DEFICIT[0] = 0.0; DEF_BY.clear()
    return act

def action_fcurves(act):
    """Las curvas de una acción (en Blender 5 viven en capas y ranuras)."""
    if hasattr(act, "fcurves"): return list(act.fcurves)
    out = []
    for layer in act.layers:
        for strip in layer.strips:
            for cb in strip.channelbags: out.extend(cb.fcurves)
    return out

def end_action(arm, act, name):
    for fc in action_fcurves(act):
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"
    print("ACCION %-10s %3d cuadros  lo que no alcanza una pata (o el cuello): %.3f m %s" % (name, int(act.frame_range[1] - act.frame_range[0]), DEFICIT[0], {k: round(v, 3) for k, v in DEF_BY.items() if v > 0.005}))

# ── Curvas ──────────────────────────────────────────────────────────────────
def smooth(t): t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
def smoother(t): t = max(0.0, min(1.0, t)); return t * t * t * (t * (t * 6 - 15) + 10)
def bump(u, peak=0.5):
    """0 en las puntas, 1 en `peak`, suave."""
    u = max(0.0, min(1.0, u))
    return math.sin(math.pi * (u / peak * 0.5 if u < peak else 0.5 + (u - peak) / (1 - peak) * 0.5)) ** 1.0
def pulse(t, at, width):
    """Un golpe suave centrado en `at` (en el ciclo 0..1, da la vuelta)."""
    d = abs(((t - at + 0.5) % 1.0) - 0.5)
    return 0.5 * (1 + math.cos(math.pi * d / width)) if d < width else 0.0
def rotv(v, axis, deg): return rot_world(axis, deg) @ v

# ═══ Las animaciones ═════════════════════════════════════════════════════════
def anim_walk(arm):
    """Al paso, de a una pata: atrás-izq, adelante-izq, atrás-der, adelante-der. Apoyada, la pata va para
    atrás a la velocidad del cuerpo (no patina); en el aire, se dobla, sube y vuelve adelante."""
    act = new_action(arm, "caminar")
    duty = 0.6
    Lh = STRIDE_M * duty / 2
    offs = {"tra_izq": 0.0, "del_izq": 0.25, "tra_der": 0.5, "del_der": 0.75}
    for f in range(WALK_FRAMES + 1):
        t = f / WALK_FRAMES
        p = Pose()
        p.off = Vector((0, 0, -0.022 + 0.012 * math.cos(4 * math.pi * (t - 0.08))))   # caminando, un poco más bajo (las patas con juego)
        p.roll = 1.4 * math.sin(2 * math.pi * (t - 0.05))
        p.yaw = 1.0 * math.sin(2 * math.pi * (t + 0.15))
        p.pitch = 0.5 * math.cos(4 * math.pi * t)
        nod = math.cos(4 * math.pi * (t - 0.3))
        p.neck = [4.0 + 2.5 * nod, -1.2 * math.sin(2 * math.pi * t)]
        p.nape = [1.0 * nod, 0.0]
        p.head = [-1.5 * nod, 0.8 * math.sin(2 * math.pi * t), 0.0]
        p.ears = [[4 + 2 * nod, 6], [4 + 2 * nod, 6]]
        sw = math.sin(2 * math.pi * (t - 0.1))
        p.tail = [[-4.0, 5 * sw], [3.0, 7 * math.sin(2 * math.pi * (t - 0.2))], [2.0, 9 * math.sin(2 * math.pi * (t - 0.3))]]
        for leg in LEGS:
            front = leg.startswith("del")
            ph = (t - offs[leg]) % 1.0
            g0, dp0, a0 = rest_leg(leg)[1:]
            center = 0.0 if front else -0.025   # las patas de atrás barren un poco más adelante
            if ph < duty:
                u = ph / duty
                y = g0.y + center - Lh + 2 * Lh * u
                z = 0.0
                lift_heel = smooth((u - 0.8) / 0.2) * 14   # al final, despega el talón
                dp = rotv(dp0, X, -lift_heel)
                alpha = a0 + math.radians(0 if front else -6 * math.sin(math.pi * u))
                if front: p.scap[leg] = -0.07 * (1 - u) + 0.05 * u   # la paleta adelanta la mano al apoyar y la acompaña al empujar
                else: p.scap[leg] = 0.0
            else:
                u = (ph - duty) / (1 - duty)
                s = smoother(u)
                y = g0.y + center + Lh - 2 * Lh * s
                z = (0.13 if front else 0.10) * bump(u, 0.42)
                dp = rotv(dp0, X, (38 if front else 30) * bump(u, 0.35))
                alpha = a0 + math.radians((78 if front else 34) * bump(u, 0.38 if front else 0.32))
                if front: p.scap[leg] = 0.05 - 0.12 * s
            p.legs[leg] = ("G", Vector((g0.x, y, z)), dp, alpha)
        key_pose(arm, f, p)
    end_action(arm, act, "caminar")

def standing(p, breath, weight=0.0):
    """De pie: respira (el lomo sube un poquito) y pasa el peso de un lado al otro."""
    p.off = Vector((0.004 * weight, 0, 0.004 * breath))
    p.roll = 0.6 * weight
    return p

def anim_idle(arm):
    """Quieto (8 s): respira, mueve las orejas, espanta moscas con la cola, mira a un lado y al otro."""
    act = new_action(arm, "quieto")
    N = 192
    for f in range(N + 1):
        t = f / N
        p = standing(Pose(), math.sin(2 * math.pi * 3 * t), math.sin(2 * math.pi * t))
        look = 26 * (smoother((t - 0.12) / 0.12) - smoother((t - 0.42) / 0.12)) - 18 * (smoother((t - 0.6) / 0.1) - smoother((t - 0.82) / 0.12))
        p.neck = [2 + 3 * pulse(t, 0.3, 0.12), look * 0.55]
        p.nape = [0, look * 0.25]
        p.head = [-2 * pulse(t, 0.3, 0.12), look * 0.25, -look * 0.12]
        p.jaw = [0, 0]
        el = 30 * pulse(t, 0.08, 0.025) + 20 * pulse(t, 0.55, 0.02)
        er = 32 * pulse(t, 0.36, 0.025) + 22 * pulse(t, 0.9, 0.02)
        p.ears = [[6 - 8 * pulse(t, 0.18, 0.08), 8 + el], [6 - 8 * pulse(t, 0.7, 0.08), 8 + er]]
        swish = math.sin(2 * math.pi * 6 * t) * (pulse(t, 0.25, 0.1) + 0.5 * pulse(t, 0.75, 0.08))
        p.tail = [[-2, 4 * swish], [2 + 6 * pulse(t, 0.25, 0.1), 16 * swish], [3, 24 * swish]]
        key_pose(arm, f, p)
    end_action(arm, act, "quieto")

def sag(v):
    """El ángulo de una dirección en el plano del buey (grados bajo la horizontal, hacia adelante)."""
    return math.degrees(math.atan2(-v.z, -v.y))

def neck_to(p, muzzle, head_deg):
    """Pone el hocico en `muzzle` (y, z del buey) con la cara a `head_deg` bajo la horizontal: resuelve el
    cuello y la nuca (la nuca se arquea para arriba) y deja los ángulos en la pose `p`."""
    R = (rot_world(X, p.pitch)).to_matrix()
    P = PIVOT + p.off + R @ (Vector(BONES["cuello"][0]) - PIVOT)
    ln = (Vector(BONES["cuello"][1]) - Vector(BONES["cuello"][0])).length
    la = (Vector(BONES["nuca"][1]) - Vector(BONES["nuca"][0])).length
    lh = (MUZZLE - POLL).length
    hd = Vector((0, -math.cos(math.radians(head_deg)), -math.sin(math.radians(head_deg))))
    Q = Vector((0, muzzle[0], muzzle[1])) - hd * lh
    J, miss = two_bone(P, Q, ln, la, Vector((0, 0, 1)))
    DEFICIT[0] = max(DEFICIT[0], miss)
    r_n = sag(Vector(BONES["cuello"][1]) - Vector(BONES["cuello"][0]))
    r_a = sag(Vector(BONES["nuca"][1]) - Vector(BONES["nuca"][0]))
    r_h = sag(MUZZLE - POLL)
    a_n, a_a = sag(J - P), sag(Q - J)
    p.neck[0] = a_n - r_n - p.pitch
    p.nape[0] = (a_a - a_n) - (r_a - r_n)
    p.head[0] = (head_deg - a_a) - (r_h - r_a)
    return p

def graze_pose(p, reach, sweep):
    """La cabeza al pasto: el cuello baja derecho desde el encuentro, la cara casi vertical y el hocico en
    el suelo. `reach`: 0 a 1, cuánto baja; `sweep`: grados a un costado."""
    p.pitch = 6.0 * reach
    p.off = Vector((0, 0.03 * reach, -0.07 * reach))   # las manos un poco abiertas: el encuentro baja
    neck_to(p, (-0.98 - 0.04 * reach, 0.05 + 0.9 * (1 - reach)), 80 + 12 * reach)
    p.neck[1] = sweep * 0.5
    p.nape[1] = sweep * 0.3
    p.head[1] = sweep * 0.3
    p.head[2] = -sweep * 0.2
    return p

def anim_graze(arm):
    """Pastar (4 s): con la cabeza en el pasto arranca un bocado de un tirón, mastica, corre la cabeza a un
    costado y arranca otro."""
    act = new_action(arm, "pastar")
    N = 96
    for f in range(N + 1):
        t = f / N
        sweep = 9 * math.sin(2 * math.pi * t)
        p = graze_pose(Pose(), 1.0 - 0.06 * (pulse(t, 0.3, 0.12) + pulse(t, 0.8, 0.12)), sweep)
        p = standing(p, math.sin(2 * math.pi * 2 * t))
        p.off += Vector((0, 0, -0.01))
        # Los tirones: la cabeza para arriba y al costado, de golpe
        for at in (0.12, 0.62):
            k = pulse(t, at + 0.03, 0.04)
            p.head[0] -= 9 * k; p.head[2] += 7 * k; p.nape[0] -= 4 * k
        # Masticar entre bocados (la quijada abre y muele)
        chew = 0.0 if (0.08 < t < 0.18 or 0.58 < t < 0.68) else 1.0
        p.jaw = [5 * chew * max(0.0, math.sin(2 * math.pi * 8 * t)), 3 * chew * math.sin(2 * math.pi * 8 * t + 1.2)]
        p.ears = [[10, 4 + 18 * pulse(t, 0.45, 0.03)], [10, 4 + 16 * pulse(t, 0.93, 0.03)]]
        swish = math.sin(2 * math.pi * 5 * t) * pulse(t, 0.4, 0.15)
        p.tail = [[-1, 3 * swish], [2, 14 * swish], [3, 20 * swish]]
        key_pose(arm, f, p)
    end_action(arm, act, "pastar")

def anim_ruminate(arm):
    """Rumiar de pie (4 s): la cabeza un poco baja, muele de costado, las orejas flojas."""
    act = new_action(arm, "rumiar")
    N = 96
    for f in range(N + 1):
        t = f / N
        p = standing(Pose(), math.sin(2 * math.pi * 2 * t), 0.4 * math.sin(2 * math.pi * t))
        p.neck = [7, 0]
        p.nape = [3, 0]
        p.head = [4, 2 * math.sin(2 * math.pi * t), 0]
        c = 2 * math.pi * 5 * t
        p.jaw = [3.5 * (0.5 + 0.5 * math.sin(c)), 5 * math.sin(c + 1.4)]
        p.head[2] += 1.2 * math.sin(c + 1.4)
        p.ears = [[16, 10 + 14 * pulse(t, 0.6, 0.03)], [16, 10]]
        swish = math.sin(2 * math.pi * 4 * t) * pulse(t, 0.2, 0.12)
        p.tail = [[-1, 3 * swish], [1, 12 * swish], [2, 18 * swish]]
        key_pose(arm, f, p)
    end_action(arm, act, "rumiar")

# ── Echado: la pose del suelo ────────────────────────────────────────────────
LIE_OFF = Vector((0.0, 0.03, -0.44))
LIE_ROLL = 7.0
def lying_legs():
    """Las patas dobladas: las manos bajo el pecho, con el carpo adelante y la caña para atrás; las patas de
    atrás a los costados, el corvejón en el suelo atrás y la caña para adelante."""
    out = {}
    for leg in LEGS:
        sx = side_x(leg)
        if leg.startswith("del"):
            K = Vector((0.175 * sx, -0.60, 0.125))   # el carpo apoyado (su radio: no se hunde)
            out[leg] = ("K", K, Vector((0.02 * sx, 1, -0.02)), Vector((0.0, 0.97, -0.1)))
        else:
            K = Vector((0.40 * sx + (0.03 if sx < 0 else 0.0), 0.80, 0.125))
            out[leg] = ("K", K, Vector((0.08 * sx, -1, -0.06)), Vector((0.12 * sx, -0.95, 0.05)))
    return out
LYING_LEGS = None

def lying_pose(p, breath, chew, look=0.0):
    p.off = LIE_OFF + Vector((0, 0, 0.006 * breath))
    p.pitch = -2.0
    p.roll = LIE_ROLL
    p.neck = [-6, look * 0.5]
    p.nape = [-2, look * 0.3]
    p.head = [8, look * 0.3, -3]
    c = 2 * math.pi * chew
    p.jaw = [3 * (0.5 + 0.5 * math.sin(c)), 4.5 * math.sin(c + 1.4)]
    p.legs = dict(LYING_LEGS)
    p.tail = [[4, -14], [16, -22], [42, -18]]   # la cola cae y se dobla a un costado, sobre el pasto
    p.ears = [[18, 12], [18, 12]]
    return p

def anim_lying(arm):
    """Echado (8 s): respira, rumia, mira a un costado, las orejas y la cola."""
    act = new_action(arm, "echado")
    N = 192
    for f in range(N + 1):
        t = f / N
        look = 24 * (smoother((t - 0.45) / 0.1) - smoother((t - 0.7) / 0.1))
        p = lying_pose(Pose(), math.sin(2 * math.pi * 4 * t), 10 * t, look)
        p.ears[0][1] += 26 * pulse(t, 0.2, 0.025)
        p.ears[1][1] += 24 * pulse(t, 0.82, 0.025)
        sw = math.sin(2 * math.pi * 3 * t) * pulse(t, 0.3, 0.12)
        p.tail[2][1] += 18 * sw
        key_pose(arm, f, p)
    end_action(arm, act, "echado")

def blend_poses(a, b, k, legs_k=None, sa=None, sb=None):
    """La pose entre `a` y `b` (k de 0 a 1). Las patas: con `legs_k` cada una a su ritmo; si las dos están
    plantadas en el mismo casco, se mezcla el doblez; si no, en el modo "K" (la rodilla y las cañas)."""
    p = Pose()
    lerp = lambda x, y, kk: x + (y - x) * kk
    p.off = a.off.lerp(b.off, k)
    p.pitch, p.roll, p.yaw = lerp(a.pitch, b.pitch, k), lerp(a.roll, b.roll, k), lerp(a.yaw, b.yaw, k)
    p.neck = [lerp(x, y, k) for x, y in zip(a.neck, b.neck)]
    p.nape = [lerp(x, y, k) for x, y in zip(a.nape, b.nape)]
    p.head = [lerp(x, y, k) for x, y in zip(a.head, b.head)]
    p.jaw = [lerp(x, y, k) for x, y in zip(a.jaw, b.jaw)]
    p.ears = [[lerp(x, y, k) for x, y in zip(ea, eb)] for ea, eb in zip(a.ears, b.ears)]
    p.tail = [[lerp(x, y, k) for x, y in zip(ta, tb)] for ta, tb in zip(a.tail, b.tail)]
    for leg in LEGS:
        kk = (legs_k or {}).get(leg, k)
        p.scap[leg] = lerp(a.scap[leg], b.scap[leg], kk)
        da, db = a.legs[leg], b.legs[leg]
        if da[0] == "G" and db[0] == "G":
            p.legs[leg] = ("G", da[1].lerp(db[1], kk), da[2].lerp(db[2], kk).normalized(), lerp(da[3], db[3], kk))
        else:
            ka = da if da[0] == "K" else to_k(leg, sa[leg], da)
            kb = db if db[0] == "K" else to_k(leg, sb[leg], db)
            # La caña se dobla antes de que baje la rodilla, y se estira después de que suba: el casco no
            # atraviesa el suelo
            kd = min(1.0, kk * 1.7) if kb[1].z < ka[1].z else max(0.0, (kk - 0.35) / 0.65)
            knee = ka[1].lerp(kb[1], kk) + Vector((0, 0, 0.07 * math.sin(math.pi * kk)))   # la rodilla hace un arco: el casco pasa por arriba
            p.legs[leg] = ("K", knee, ka[2].lerp(kb[2], kd).normalized(), ka[3].lerp(kb[3], kd).normalized())
    return p

def shoulders(p):
    """Dónde quedan el hombro y la cadera de cada pata con el cuerpo de la pose `p` (para pasar al modo K)."""
    R = (rot_world(Z, p.yaw) @ rot_world(X, p.pitch) @ rot_world(Y, p.roll)).to_matrix().to_4x4()
    T = Matrix.Translation(PIVOT + p.off) @ R @ Matrix.Translation(-PIVOT)
    return {leg: T @ leg_pts(leg)[0] for leg in LEGS}

def timeline(arm, name, N, keys):
    """Una animación de una vez por poses clave: [(cuadro, Pose, {pata: (desde, hasta) fracción del tramo})].
    Entre dos claves, suave (smootherstep); cada pata puede moverse en su parte del tramo."""
    act = new_action(arm, name)
    for f in range(N + 1):
        for i in range(len(keys) - 1):
            f0, pa, _ = keys[i]; f1, pb, win = keys[i + 1]
            if f0 <= f <= f1: break
        k = (f - f0) / max(f1 - f0, 1)
        legs_k = {leg: smoother((k - w[0]) / max(w[1] - w[0], 1e-4)) for leg, w in win.items()}
        p = blend_poses(pa, pb, smoother(k), legs_k, shoulders(pa), shoulders(pb))
        key_pose(arm, f, p)
    end_action(arm, act, name)

def stand_pose():
    p = Pose(); p.ears = [[6, 8], [6, 8]]; p.tail = [[-2, 0], [2, 0], [3, 0]]
    return p

def kneel_pose():
    """Arrodillado adelante: los carpos en el suelo, el anca todavía arriba (la nariz baja)."""
    p = stand_pose()
    p.off = Vector((0, 0.05, -0.15))
    p.pitch = 13.0
    p.neck = [-14, 0]; p.nape = [-6, 0]; p.head = [6, 0, 0]
    for leg in LEGS:
        if leg.startswith("del"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.18 * sx, -0.49, 0.125)), Vector((0.02 * sx, 1, -0.03)), Vector((0, 0.97, -0.1)))
    return p

def anim_lie_down(arm):
    """Echarse: huele el suelo, dobla las manos y se arrodilla; después baja el anca con las patas de atrás
    dobladas a los costados, y se acomoda de lado."""
    a = stand_pose()
    sniff = stand_pose(); sniff.neck = [30, 6]; sniff.nape = [12, 3]; sniff.head = [14, 3, 0]; sniff.off = Vector((0, 0.03, 0))
    kneel = kneel_pose()
    down = lying_pose(Pose(), 0, 0)
    down.jaw = [0, 0]
    half = blend_poses(kneel, down, 0.55, None, shoulders(kneel), shoulders(down))
    half.off = Vector((0, 0.07, -0.36)); half.pitch = 9; half.roll = 3
    settle = lying_pose(Pose(), 0, 0); settle.jaw = [0, 0]; settle.neck = [-2, 8]; settle.head = [10, 5, -2]
    front = {"del_izq": (0.0, 0.85), "del_der": (0.15, 1.0)}
    hind = {"tra_izq": (0.0, 0.9), "tra_der": (0.1, 1.0)}
    timeline(arm, "echarse", LIE_FRAMES, [
        (0, a, {}),
        (12, sniff, {}),
        (36, kneel, front),
        (56, half, hind),
        (70, settle, {}),
        (LIE_FRAMES, lying_pose(Pose(), 0, 0), {}),
    ])

def anim_get_up(arm):
    """Levantarse como el vacuno: cabecea para adelante (el impulso), levanta el anca primero (queda
    arrodillado adelante) y después las manos, una y otra."""
    a = lying_pose(Pose(), 0, 0)
    lunge = lying_pose(Pose(), 0, 0); lunge.neck = [18, 0]; lunge.nape = [8, 0]; lunge.head = [16, 0, 0]; lunge.off = LIE_OFF + Vector((0, -0.06, 0.02)); lunge.roll = 2
    rear_up = kneel_pose(); rear_up.neck = [6, 0]; rear_up.head = [10, 0, 0]
    one_hand = kneel_pose()
    one_hand.off = Vector((0, 0.03, -0.12)); one_hand.pitch = 8
    one_hand.legs["del_izq"] = ("G", Vector((0.19, -0.74, 0.0)), (rest_leg("del_izq")[2]), rest_leg("del_izq")[3] + 0.5)
    up = stand_pose(); up.neck = [-4, 0]; up.head = [-2, 0, 0]
    timeline(arm, "levantarse", RISE_FRAMES, [
        (0, a, {}),
        (12, lunge, {}),
        (32, rear_up, {"tra_izq": (0.0, 0.9), "tra_der": (0.1, 1.0)}),
        (46, one_hand, {"del_izq": (0.0, 1.0)}),
        (60, up, {"del_der": (0.0, 0.85), "del_izq": (0.2, 1.0)}),
        (RISE_FRAMES, stand_pose(), {}),
    ])

def animations(arm):
    global LYING_LEGS
    cache_rest(arm)
    LYING_LEGS = lying_legs()
    anim_idle(arm)
    anim_walk(arm)
    anim_graze(arm)
    anim_ruminate(arm)
    anim_lie_down(arm)
    anim_lying(arm)
    anim_get_up(arm)
    arm.animation_data.action = None

def export(arm, mesh):
    for pb in arm.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT, "buey.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False,
                              export_optimize_animation_size=True)
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print("BUEY triangulos", tris, "huesos", len(arm.data.bones), "acciones", sorted(a.name for a in bpy.data.actions), "->", path)
    print("BUEY WALK_V %.4f m/s, STRIDE_M %.3f, LIE_S %.4f, RISE_S %.4f" % (WALK_V, STRIDE_M, LIE_FRAMES / FPS, RISE_FRAMES / FPS))

def ground_check(arm, mesh):
    """Lo más bajo del buey en cada animación (que no se hunda en el suelo) y dónde quedan los puntos de las
    sogas en reposo (OxenView)."""
    sc = bpy.context.scene
    dg = bpy.context.evaluated_depsgraph_get()
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        arm.animation_data.action = act
        lo, who = 9.0, ""
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        for f in range(f0, f1 + 1, 2):
            sc.frame_set(f)
            ev = mesh.evaluated_get(dg)
            me = ev.to_mesh()
            mw = mesh.matrix_world
            for v in me.vertices:
                z = (mw @ v.co).z
                if z < lo:
                    lo = z
                    g = max(mesh.data.vertices[v.index].groups, key=lambda gg: gg.weight)
                    who = "%s @%d" % (mesh.vertex_groups[g.group].name, f)
            ev.to_mesh_clear()
        print("SUELO %-10s lo más bajo %.3f m (%s)" % (act.name, lo, who))
    arm.animation_data.action = None

def photo(arm, mesh):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 900; sc.render.resolution_y = 600
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.74, 0.64, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    fm = bpy.data.materials.new("suelo"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.40, 0.17, 1)
    bpy.context.active_object.data.materials.append(fm)
    bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
    sun.data.energy = 3.4; sun.rotation_euler = (math.radians(48), math.radians(8), math.radians(-38))
    sun.data.angle = math.radians(3)
    bpy.ops.object.camera_add(location=(0, 0, 0)); cam = bpy.context.active_object; sc.camera = cam
    cam.data.lens = 55
    def shoot(name, action, frame, loc, look=(0, -0.1, 0.75)):
        arm.animation_data.action = bpy.data.actions[action] if action else None
        if not action:
            for pb in arm.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
        sc.frame_set(frame)
        cam.location = loc
        cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, name); bpy.ops.render.render(write_still=True)
        print("FOTO", sc.render.filepath)
    arm.animation_data_create()
    sc.render.resolution_x = 720; sc.render.resolution_y = 500
    cam.data.lens = 70
    shoot("comparar_lado.png", "quieto", 0, (-7.2, -2.9, 2.2), look=(0, -0.25, 0.72))   # como el buey de costado de la referencia
    shoot("comparar_34.png", "quieto", 0, (-5.6, -4.3, 3.3), look=(0, -0.3, 0.72))      # de tres cuartos, de adelante a la derecha (la fila de abajo)
    shoot("comparar_frente.png", "quieto", 0, (-0.9, -8.0, 2.1), look=(0, 0, 0.75))
    sc.render.resolution_x = 900; sc.render.resolution_y = 600
    cam.data.lens = 55
    shoot("buey_34.png", "quieto", 0, (4.6, -5.6, 2.6))
    shoot("buey_costado.png", "quieto", 0, (6.6, -0.2, 1.3))
    shoot("buey_frente.png", "quieto", 0, (0.4, -6.4, 1.6))
    shoot("buey_atras.png", "quieto", 0, (-0.5, 6.2, 1.9))
    shoot("buey_echado.png", "echado", 0, (4.2, -4.8, 2.4), look=(0, -0.1, 0.4))
    shoot("buey_pastar.png", "pastar", 30, (5.0, -3.8, 1.8), look=(0, -0.4, 0.6))
    if STRIPS:
        sc.render.resolution_x = 480; sc.render.resolution_y = 320
        for action, frames, loc, look in [
                ("caminar", [0, 3, 7, 10, 14, 17, 20, 24], (5.6, -0.6, 1.1), (0, -0.3, 0.7)),
                ("echarse", [0, 12, 24, 36, 46, 56, 66, 80], (4.8, -3.0, 1.6), (0, -0.3, 0.55)),
                ("levantarse", [0, 12, 22, 32, 40, 46, 56, 68], (4.8, -3.0, 1.6), (0, -0.3, 0.55)),
                ("pastar", [0, 8, 14, 20, 40, 60, 68, 84], (4.6, -3.4, 1.4), (0, -0.4, 0.6)),
                ("quieto", [0, 30, 50, 80, 110, 130, 160, 180], (4.0, -4.6, 1.7), (0, -0.3, 0.8)),
                ("rumiar", [0, 6, 12, 18, 24, 48, 72, 90], (2.4, -4.4, 1.5), (0, -0.8, 1.0)),
                ("echado", [0, 30, 60, 90, 110, 130, 160, 180], (4.2, -3.8, 1.5), (0, -0.3, 0.4))]:
            for k, fr in enumerate(frames):
                shoot("tira_%s_%02d.png" % (action, k), action, fr, loc, look)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
arm = build_rig()
body(); neck(); head(); legs(); tail(); yoke()
mesh = finish(arm)
animations(arm)
ground_check(arm, mesh)
export(arm, mesh)
if RENDER: photo(arm, mesh)
print("BUEY_LISTO")
