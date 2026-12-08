# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la arquería (docs/referencias/defensa/arqueria_1.jpg: paneles Bowyer's workshop, Construction
#  stages, The bowyer at work, The hunter, Goods e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_arqueria.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                    (todas, con fotos)
#    … -- assets/buildings/salmar render pila_flechas       (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_arqueria_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca y las dos pilas) quedan también en <fotos>/medidas.json.
#
#  - arqueria:          el taller del panel 1, que se lee como lugar de trabajo y no como casa: un techo de
#                       tablas a un agua (cae hacia adelante) sobre cuatro postes con sus riostras, sin
#                       paredes; atrás a la izquierda el bastidor alto con las duelas largas y claras de los
#                       arcos; adelante a la izquierda el banco de trabajo grueso con la prensa de madera que
#                       agarra una duela, la cuchilla de dos mangos y las virutas en el suelo; atrás a la
#                       derecha la mesita con los atados de astiles, el cuenco de plumas grises y las madejas
#                       de hilo de lino (y el banquito); a la izquierda el barril lleno de flechas emplumadas;
#                       colgados del poste de adelante a la derecha dos arcos terminados y la aljaba; a la
#                       derecha la leña partida; la tierra pisada. "Mesa": delante de la prensa del banco
#                       (adonde mira el arquero); "Toca": 0,9 m más adelante, donde se para.
#  - armazon_arqueria:  la etapa del medio del panel 2: los postes con las vigas del techo y las riostras, el
#                       bastidor vacío y el banco; sin las tablas del techo.
#  - pila_arcos:        arcos largos terminados (madera amarilla clara, el agarre envuelto en cuero oscuro, la
#                       cuerda tensa blanquecina) acostados sobre un caballete bajo de tablas ("Base");
#                       Capa_00 … 05, cada una apoyada en las de abajo (uno o dos arcos por capa).
#  - pila_flechas:      atados de flechas (plumas grises y blancas, puntas gris oscuro, astiles marrones)
#                       atados con hilo, sobre una tarima baja de tablas ("Base"); Capa_00 … 05.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_ahumadero.py (y ese, de salmar_talleres_b.py).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_arqueria_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py y salmar_ahumadero.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Hueco": (0.08, 0.06, 0.05), "Piedra": (0.62, 0.60, 0.56), "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18), "Ceniza": (0.40, 0.38, 0.36),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Lena_Cara": (0.80, 0.63, 0.42), "Lena_Corte": (0.88, 0.74, 0.52),
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15),
    "Barril": (0.54, 0.37, 0.22), "Barril_Osc": (0.42, 0.28, 0.16),
    # la arquería: las duelas y los arcos (madera amarilla clara), el cuero, el hilo, las plumas y las puntas
    "Duela": (0.88, 0.74, 0.38), "Duela_Osc": (0.78, 0.62, 0.30), "Duela_Clara": (0.92, 0.82, 0.50),
    "Arco": (0.90, 0.74, 0.32), "Arco_Punta": (0.62, 0.45, 0.22), "Tierra_Pisada": (0.52, 0.42, 0.29),
    "Viruta": (0.90, 0.79, 0.55), "Viruta_Osc": (0.78, 0.64, 0.40),
    "Cuero": (0.40, 0.24, 0.14), "Cuero_Osc": (0.22, 0.13, 0.08),
    "Cuerda": (0.90, 0.87, 0.78), "Lino": (0.84, 0.80, 0.68),
    "Pluma": (0.60, 0.61, 0.62), "Pluma_Blanca": (0.90, 0.90, 0.88), "Pluma_Osc": (0.42, 0.43, 0.45),
    "Punta": (0.27, 0.27, 0.29), "Astil": (0.55, 0.38, 0.22), "Astil_Claro": (0.74, 0.58, 0.36),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Punta": (0.55, 0.45), "Duela": (0.75, 0.0), "Duela_Clara": (0.75, 0.0)}
GLOW = {}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    rough, metal = FINISH.get(n, (0.9, 0.0))
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if n in GLOW:
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
        b.inputs["Emission Strength"].default_value = GLOW[n]
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

def cyl(r, depth, loc, mat, verts=7, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat))
    return o

def ico(r, loc, mat, sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = act(); o.data.materials.append(M(mat))
    return o

def bead(r, loc, mat, sz=0.75):
    """Una bolita barata y facetada (un octaedro, 8 triángulos); `sz` la aplasta en Z."""
    x, y, z = loc
    v = [(x + r, y, z), (x, y + r, z), (x - r, y, z), (x, y - r, z), (x, y, z + r * sz), (x, y, z - r * sz)]
    f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)]
    o = mesh_obj("cuenta", v, f, mat); _fix_normals(o)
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

def beam(a, b, r, mat, verts=6):
    """Un palo de `a` a `b` (puntos 3D)."""
    a = Vector(a); b = Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M(mat))
    return o

def _obox_verts(P0, P1, n, w, d):
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized(); n = Vector(n)
    n = (n - n.dot(t) * t).normalized(); s = t.cross(n).normalized()
    hw, hd = s * (w / 2), n * (d / 2)
    vs = [a - hw - hd, a + hw - hd, a + hw + hd, a - hw + hd, b - hw - hd, b + hw - hd, b + hw + hd, b - hw + hd]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return vs, fs

def obox(P0, P1, n, w, d, mat, name="tabla"):
    """Una tabla o una viga de P0 a P1 (el eje), de `w` de ancho y `d` de grueso hacia `n`
    (la cara: n queda perpendicular al eje; el ancho va de costado, eje × n). Centrada en el eje."""
    vs, fs = _obox_verts(P0, P1, n, w, d)
    o = mesh_obj(name, vs, fs, mat); _fix_normals(o)
    return o

def tube(pts, radii, mat, sides=6, sx=1.0, sy=1.0, ref=(1, 0, 0), name="tubo"):
    """Un caño facetado que sigue la polilínea `pts` con un radio por punto (o uno solo)."""
    pts = [Vector(p) for p in pts]
    if not isinstance(radii, (list, tuple)): radii = [radii] * len(pts)
    n = len(pts)
    verts, faces = [], []
    prev = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        if prev is None:
            r0 = Vector(ref)
            if abs(r0.dot(t)) > 0.95: r0 = Vector((0, 0, 1)) if abs(t.z) < 0.95 else Vector((0, 1, 0))
            N = (r0 - r0.dot(t) * t).normalized()
        else:
            N = (prev - prev.dot(t) * t).normalized()
        B = t.cross(N); prev = N
        for k in range(sides):
            a = math.tau * k / sides + math.pi / sides
            verts.append(p + radii[i] * (math.cos(a) * sx * N + math.sin(a) * sy * B))
    for i in range(n - 1):
        for k in range(sides):
            a = i * sides + k; b = i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range(sides))[::-1]); faces.append(tuple(range((n - 1) * sides, n * sides)))
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def lathe(profile, mat, sides=10, name="torno"):
    """Un sólido de revolución sobre Z: `profile` es [(radio, z)] (los de radio 0 cierran con un abanico)."""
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

def placed(fn, loc=(0, 0, 0), yaw=0.0, tilt=(0.0, 0.0), up=None):
    """Arma algo con `fn` alrededor del origen y lo lleva a `loc`, girado `yaw` (sobre Z) e inclinado
    `tilt` (sobre X y sobre Y), o con su +Z apuntando a `up`. Devuelve lo que devuelva `fn`."""
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
    if up is not None:
        q = Vector((0, 0, 1)).rotation_difference(Vector(up).normalized())
        R = Matrix.Translation(Vector(loc)) @ q.to_matrix().to_4x4() @ Matrix.Rotation(yaw, 4, "Z")
    else:
        R = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt[1], 4, "Y") @ Matrix.Rotation(tilt[0], 4, "X")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = R @ o.matrix_world
    return out

def named(name, fn):
    """Lo que arma `fn` queda aparte con el nombre `name` (como _level de salmar_obras.py)."""
    before = set(bpy.context.scene.objects)
    out = fn()
    for o in set(bpy.context.scene.objects) - before: o.name = name
    return out

def empty(name, loc):
    o = bpy.data.objects.new(name, None); o.location = loc
    o.empty_display_type = "SPHERE"; o.empty_display_size = 0.2
    bpy.context.scene.collection.objects.link(o)
    return o

def crag(loc, size, mat, rnd, n=16, jit=0.16, blocky=False, sink=0.12, yaw=None, tilt=0.08):
    """Una roca angulosa: la cáscara convexa de puntos al azar (en un elipsoide o, con `blocky`, en las
    esquinas y los bordes de una caja). `loc` es el pie al ras del suelo; `size` los semiejes; abajo queda
    enterrada `sink` (fracción del alto). (De salmar_talleres_b.py.)"""
    sx, sy, sz = size
    bm = bmesh.new()
    if blocky:
        for cx in (-1, 1):
            for cy in (-1, 1):
                for cz in (-1, 1):
                    k = 1.0 - rnd.uniform(0.0, jit)
                    bm.verts.new((cx * sx * k, cy * sy * (1.0 - rnd.uniform(0.0, jit)), cz * sz * (1.0 - rnd.uniform(0.0, jit * 0.5))))
        for i in range(n - 8):
            ax = rnd.randrange(3); p = [rnd.choice((-1, 1)) * (1.0 - rnd.uniform(0.02, jit)) for _ in range(3)]
            p[ax] = rnd.uniform(-0.8, 0.8)
            bm.verts.new((p[0] * sx, p[1] * sy, p[2] * sz))
    else:
        for i in range(n):
            u = rnd.uniform(-1, 1); a = rnd.uniform(0, math.tau); r = math.sqrt(1 - u * u); k = rnd.uniform(1.0 - jit, 1.0)
            bm.verts.new((sx * r * math.cos(a) * k, sy * r * math.sin(a) * k, sz * u * k))
    res = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    junk = list({g for g in res.get("geom_interior", []) + res.get("geom_unused", []) if isinstance(g, bmesh.types.BMVert) and g.is_valid})
    if junk: bmesh.ops.delete(bm, geom=junk, context="VERTS")
    me = bpy.data.meshes.new("roca"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("roca", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat)); _fix_normals(o)
    o.rotation_euler = (rnd.uniform(-tilt, tilt), rnd.uniform(-tilt, tilt), rnd.uniform(0, math.tau) if yaw is None else yaw)
    o.location = (loc[0], loc[1], loc[2] + sz * (1.0 - 2 * sink))
    return o

class Acc:
    """Muchas piezas chicas (las tejuelas, las varas del zarzo) juntadas en una malla por material, sin un
    objeto por pieza (de salmar_talleres_b.py)."""
    def __init__(self): self.d = {}
    def add(self, mat, verts, faces):
        V, F = self.d.setdefault(mat, ([], []))
        o = len(V); V.extend(verts); F.extend([tuple(i + o for i in f) for f in faces])
    def board(self, mat, P0, P1, n, w, d, caps=True):
        vs, fs = _obox_verts(P0, P1, n, w, d); self.add(mat, vs, fs if caps else fs[2:])
    def build(self, name="piezas"):
        for mat, (V, F) in self.d.items():
            if V:
                o = mesh_obj(name, V, F, mat); _fix_normals(o)
        self.d = {}

def trodden(cx, cy, rx, ry, rnd, mat="Tierra_Osc", n=18):
    """La tierra pisada: una mancha irregular (no un cuadrado)."""
    ring = []
    for i in range(n):
        a = i * math.tau / n; k = 1.0 + rnd.uniform(-0.1, 0.1)
        ring.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, 0.008 + rnd.uniform(0, 0.006)))
    mesh_obj("tierra", [(cx, cy, 0.012)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def chips(cx, cy, rx, ry, n, rnd, mats, rmin=0.025, rmax=0.07, z=0.0):
    for k in range(n):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random())
        r = rnd.uniform(rmin, rmax)
        o = bead(r, (0, 0, 0), rnd.choice(mats), 0.6); o.location = (cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, z + r * 0.3)
        o.rotation_euler.z = rnd.uniform(0, 3); o.scale = (rnd.uniform(0.8, 1.4), rnd.uniform(0.7, 1.1), 1.0)

def wedge(center, yaw, length, r, roll, rnd, ang=None):
    """Una cuña de leña partida acostada (de salmar_lena.py): su largo va según `yaw` (0 = a lo largo de Y),
    `roll` la gira sobre su largo, `center` es el medio de la pieza. Corteza afuera, la madera clara en las
    caras partidas y en las puntas."""
    if ang is None: ang = rnd.uniform(1.25, 1.75)
    arc = [roll + ang * t for t in (0.0, 0.34, 0.67, 1.0)]
    sec = [(0.0, 0.0)] + [(r * math.cos(a), r * math.sin(a)) for a in arc]
    cu = sum(p[0] for p in sec) / len(sec); cv = sum(p[1] for p in sec) / len(sec)
    sec = [(u - cu, v - cv) for u, v in sec]
    n = len(sec); half = length / 2.0
    c, s = math.cos(yaw), math.sin(yaw)
    verts = []
    for y in (-half, half):
        for u, v in sec:
            verts.append((center[0] + u * c - y * s, center[1] + u * s + y * c, center[2] + v))
    faces, mats = [], []
    faces.append(list(range(n))[::-1]); mats.append(3)
    faces.append([n + i for i in range(n)]); mats.append(3)
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
        mats.append(2 if (i == 0 or j == 0) else (0 if i % 2 else 1))
    me = bpy.data.meshes.new("lena"); me.from_pydata(verts, [], faces)
    for m in ("Corteza", "Corteza_Osc", "Lena_Cara", "Lena_Corte"): me.materials.append(M(m))
    for k, p in enumerate(me.polygons): p.material_index = mats[k]
    o = bpy.data.objects.new("lena", me); bpy.context.scene.collection.objects.link(o)
    _fix_normals(o)
    return o

def log_round(x, y, r, h, rnd):
    """Un tronco cortado parado (un tocón): corteza y la cara de arriba clara."""
    cyl(r, h - 0.02, (x, y, (h - 0.02) / 2), "Corteza" if rnd.random() < 0.6 else "Corteza_Osc", verts=9)
    cyl(r * 0.92, 0.02, (x, y, h - 0.01), "Tronco_Corte", verts=9)

# ── El sólido (lo que se recorta de la malla): se mide de lo que se arma ────
SOLID = {}      # pieza → [xmin, ymin, xmax, ymax] (Blender)
CUR = {"name": None}

def solid(fn):
    """Lo que arma `fn` cuenta para la huella sólida de la pieza (se mide de los vértices)."""
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
    bb = SOLID.setdefault(CUR["name"], [1e9, 1e9, -1e9, -1e9])
    for o in set(bpy.context.scene.objects) - before:
        if o.type != "MESH": continue
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            if p.z < 0.02 and o.data.materials and o.data.materials[0].name.startswith(("Tierra", "Ceniza")): continue
            bb[0] = min(bb[0], p.x); bb[1] = min(bb[1], p.y); bb[2] = max(bb[2], p.x); bb[3] = max(bb[3], p.y)
    return out

# Lo que el juego necesita del taller (Blender: x, y): la Mesa (adonde mira el que trabaja; el juego lo
# para a 0,9 m, del lado de donde viene), donde se para y las pilas de salida (centro y huella).
INFO = {}


# ═══════════════════════════════════════════════════════════════════════════
#  La arquería
# ═══════════════════════════════════════════════════════════════════════════
AQ_PX = 1.65                      # los postes: medio ancho (al eje)
AQ_YF, AQ_YB = -0.4, 1.3          # los postes de adelante y los de atrás
AQ_POST = 0.15                    # la escuadría de los postes
AQ_HF, AQ_HB = 2.62, 2.92         # su alto adelante y atrás: el techo cae hacia adelante (a un agua); alto, para que
                                  # desde la cámara del juego se vean las duelas por abajo del alero
AQ_BEAM = 0.15                    # las soleras (a lo ancho, arriba de los postes)
AQ_RAF = 0.12                     # los cabios (de adelante hacia atrás, arriba de las soleras)
AQ_EAVE_F, AQ_EAVE_B, AQ_EAVE_X = 0.14, 0.3, 0.3   # lo que sale el techo adelante (corto: se ve el bastidor), atrás y a los costados
AQ_DECK = 0.04                    # el grueso de las tablas del techo
AQ_RACK_Y = 0.68                  # el bastidor de las duelas (atrás a la izquierda, adelantado: se ve desde el juego)
AQ_RACK_X = (-1.45, -0.08)
AQ_BENCH = (-0.72, -1.1)          # el banco de trabajo (adelante a la izquierda): centro, ancho, fondo, alto
AQ_BENCH_W, AQ_BENCH_D, AQ_BENCH_H = 1.7, 0.5, 0.8
AQ_VISE_X = -1.25                 # la prensa, sobre el banco, a la izquierda
AQ_TABLE = (0.85, 0.75)           # la mesita (atrás a la derecha)
AQ_PILAS = {"arco": (0.35, -2.2, 1.6, 0.6), "flechas": (2.3, -1.25, 1.0, 0.7)}   # centro x, y, huella (Blender)

def _slope(): return (AQ_HB - AQ_HF) / (AQ_YB - AQ_YF)
def raf_z(y): return AQ_HF + AQ_BEAM + AQ_RAF / 2 + _slope() * (y - AQ_YF)   # el eje de los cabios en cada y

def posts():
    for x in (-AQ_PX, AQ_PX):
        for (y, h) in ((AQ_YF, AQ_HF), (AQ_YB, AQ_HB)):
            box((AQ_POST, AQ_POST, h), (x, y, h / 2), "Poste")

def post_bases(rnd):
    """Una piedra chata al pie de cada poste (para que no se pudra)."""
    for x in (-AQ_PX, AQ_PX):
        for y in (AQ_YF, AQ_YB):
            box((0.26, 0.26, 0.06), (x, y, 0.02), "Piedra", rot=(0, 0, rnd.uniform(-0.2, 0.2)))

def frame_beams(rnd):
    """Las soleras a lo ancho, los cabios de adelante hacia atrás (con las colas a la vista) y las riostras
    en escuadra (las de adelante se ven enteras desde la cámara del juego)."""
    for (y, h) in ((AQ_YF, AQ_HF), (AQ_YB, AQ_HB)):
        box((2 * AQ_PX + 0.42, AQ_BEAM, AQ_BEAM), (0, y, h + AQ_BEAM / 2), "Viga")
    y0, y1 = AQ_YF - AQ_EAVE_F + 0.06, AQ_YB + AQ_EAVE_B - 0.05
    for x in (-AQ_PX, -AQ_PX / 3, AQ_PX / 3, AQ_PX):
        obox((x, y0, raf_z(y0)), (x, y1, raf_z(y1)), (0, -_slope(), 1), AQ_RAF * 0.8, AQ_RAF, "Viga_Osc")
    for x in (-AQ_PX, AQ_PX):
        for (y, h) in ((AQ_YF, AQ_HF), (AQ_YB, AQ_HB)):
            s = -1 if x > 0 else 1
            obox((x + s * 0.06, y, h - 0.55), (x + s * 0.55, y, h - 0.02), (0, 1, 0), 0.1, 0.1, "Viga_Osc")
        # y una a lo largo, en los postes de atrás (traba el techo de adelante hacia atrás)
        obox((x, AQ_YB - 0.06, AQ_HB - 0.5), (x, AQ_YB - 0.48, AQ_HB - 0.02), (1, 0, 0), 0.09, 0.09, "Viga_Osc")

def plank_roof(rnd):
    """Las tablas del techo, de adelante hacia atrás sobre los cabios, desparejas de largo y de tono."""
    acc = Acc()
    s = _slope(); n = Vector((0, -s, 1)).normalized()
    xw = AQ_PX + AQ_EAVE_X; k = 14; pitch = 2 * xw / k
    for i in range(k):
        x = -xw + pitch * (i + 0.5) + rnd.uniform(-0.01, 0.01)
        ya = AQ_YF - AQ_EAVE_F + rnd.uniform(-0.05, 0.04); yb = AQ_YB + AQ_EAVE_B + rnd.uniform(-0.04, 0.04)
        dz = rnd.uniform(0.0, 0.012)
        za = raf_z(ya) + AQ_RAF / 2 + AQ_DECK / 2 + dz; zb = raf_z(yb) + AQ_RAF / 2 + AQ_DECK / 2 + dz
        mat = ("Tabla", "Tabla_Media", "Tabla", "Tabla_Osc")[rnd.randrange(4)]
        acc.board(mat, (x, ya, za), (x + rnd.uniform(-0.015, 0.015), yb, zb), n, pitch - 0.022, AQ_DECK)
    acc.build("techo")

# ── El bastidor de las duelas ──────────────────────────────────────────────
def stave(rnd, x, y, z0, z1, bend, r=0.021, mat="Duela", sides=5, n=6):
    """Una duela de arco parada: un palo largo, claro, apenas curvo (`bend` hacia −Y), más fino en las puntas."""
    pts, rr = [], []
    for k in range(n):
        t = k / (n - 1)
        pts.append((x + rnd.uniform(-0.004, 0.004), y - bend * math.sin(math.pi * t), z0 + (z1 - z0) * t))
        rr.append(r * (0.55 + 0.45 * math.sin(math.pi * t)))
    tube(pts, rr, mat, sides=sides, name="duela")

def rack(rnd, staves=True):
    """El bastidor alto de atrás a la izquierda: dos parantes, los travesaños de arriba y de abajo con sus
    clavijas, y las duelas largas y claras paradas en fila (como en el panel 1)."""
    x0, x1 = AQ_RACK_X; y = AQ_RACK_Y
    for x in (x0, x1):
        box((0.1, 0.1, 2.08), (x, y, 1.04), "Poste")
    box((x1 - x0 + 0.16, 0.09, 0.1), ((x0 + x1) / 2, y, 2.0), "Viga")
    box((x1 - x0 + 0.08, 0.08, 0.08), ((x0 + x1) / 2, y + 0.02, 0.3), "Viga_Osc")
    if not staves: return
    k = 9
    for i in range(k):
        x = x0 + 0.13 + (x1 - x0 - 0.26) * i / (k - 1)
        box((0.025, 0.12, 0.025), (x - 0.06, y - 0.06, 1.92), "Viga_Osc")   # la clavija de arriba
        mat = ("Duela", "Duela_Clara", "Duela_Osc")[i % 3] if rnd.random() < 0.8 else "Duela"
        stave(rnd, x, y - 0.09, 0.06, 1.98 + rnd.uniform(-0.12, 0.02), rnd.uniform(0.05, 0.12), mat=mat)

# ── El banco de trabajo ─────────────────────────────────────────────────────
def bench(rnd, full=True):
    """El banco grueso de adelante: la tapa de dos tablones, cuatro patas abiertas con sus travesaños, y la
    prensa de madera a la izquierda (dos mordazas y el tornillo con su manija hacia adelante). Con `full`, la
    duela agarrada en la prensa, la cuchilla de dos mangos y unas virutas encima."""
    cx, cy = AQ_BENCH; W, D, H = AQ_BENCH_W, AQ_BENCH_D, AQ_BENCH_H
    for k, sy in enumerate((-1, 1)):
        box((W, D / 2 - 0.01, 0.08), (cx, cy + sy * D / 4, H - 0.04), ("Tabla_Media", "Tabla")[k], rot=(0, 0, rnd.uniform(-0.01, 0.01)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            top = Vector((cx + sx * (W / 2 - 0.16), cy + sy * (D / 2 - 0.1), H - 0.08))
            foot = Vector((cx + sx * (W / 2 - 0.08), cy + sy * (D / 2 - 0.03), 0.0))
            obox(top, foot, (0, 1, 0), 0.1, 0.1, "Viga")
        box((0.08, D - 0.08, 0.07), (cx + sx * (W / 2 - 0.13), cy, 0.22), "Viga_Osc")
    box((W - 0.3, 0.07, 0.07), (cx, cy, 0.24), "Viga_Osc")
    # la prensa: dos mordazas paradas sobre el banco, el tornillo a lo largo de Y y la manija en cruz
    vx = AQ_VISE_X
    for k, dy in enumerate((-0.07, 0.07)):
        box((0.12, 0.07, 0.2), (vx, cy + dy, H + 0.1), ("Tabla_Osc", "Viga")[k])
    cyl(0.02, 0.42, (vx, cy - 0.12, H + 0.13), "Madera_Osc", verts=6, rot=(math.pi / 2, 0, 0))
    cyl(0.014, 0.3, (vx, cy - 0.33, H + 0.13), "Madera_Osc", verts=6, rot=(0, math.pi / 2, 0.2))
    box((0.05, 0.08, 0.08), (vx, cy - 0.33, H + 0.13), "Viga_Osc")
    if not full: return
    # la duela agarrada en la prensa, a lo largo del banco y apoyada al otro lado en una cuña
    x0, x1 = vx - 0.28, cx + W / 2 + 0.12
    pts, rr = [], []
    for k in range(6):
        t = k / 5
        pts.append((x0 + (x1 - x0) * t, cy + 0.01 * math.sin(math.pi * t), H + 0.16 - 0.08 * t + 0.03 * math.sin(math.pi * t)))
        rr.append(0.017 * (0.6 + 0.4 * math.sin(math.pi * min(1.0, t * 1.3))))
    tube(pts, rr, "Duela", sides=5, name="duela")
    box((0.08, 0.08, 0.06), (x1 - 0.2, cy, H + 0.03), "Tabla_Osc")
    # la cuchilla de dos mangos, sobre el banco adelante
    bx, by = cx + 0.25, cy - 0.15
    box((0.32, 0.035, 0.008), (bx, by, H + 0.006), "Hierro", rot=(0, 0, 0.12))
    for sx in (-1, 1):
        cyl(0.012, 0.12, (bx + sx * 0.18 * math.cos(0.12), by + sx * 0.18 * math.sin(0.12) - 0.05, H + 0.013), "Madera_Osc", verts=5, rot=(math.pi / 2, 0, 0.12))
    chips(cx + 0.05, cy + 0.05, 0.4, 0.12, 6, rnd, ("Viruta", "Viruta_Osc"), 0.012, 0.03, z=H)

def curl(rnd, x, y, z=0.0):
    """Una viruta enrulada en el suelo (un caño finito en arco)."""
    r = rnd.uniform(0.03, 0.055); a0 = rnd.uniform(0, math.tau); w = rnd.uniform(0.008, 0.013)
    pts = [(x + r * math.cos(a0 + t * 2.2), y + r * math.sin(a0 + t * 2.2), z + 0.012 + 0.02 * t) for t in (0, 0.33, 0.66, 1.0)]
    tube(pts, w, rnd.choice(("Viruta", "Viruta_Osc", "Viruta")), sides=3, name="viruta")

def shavings(rnd):
    """Las virutas en el suelo, delante y a la izquierda del banco (como en el panel 1)."""
    cx, cy = AQ_BENCH
    for k in range(14):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random())
        curl(rnd, cx - 0.2 + math.cos(a) * 0.95 * d, cy - 0.38 + math.sin(a) * 0.32 * d)
    chips(cx - 0.3, cy - 0.35, 0.9, 0.3, 10, rnd, ("Viruta", "Viruta_Osc"), 0.02, 0.04)

# ── Las flechas, los arcos y lo de la mesita ───────────────────────────────
def _fin(acc, mat, f0, f1, wdir, tdir, h0, h1, th):
    """Una pluma: una aleta chata de f0 a f1, ancha `h0` atrás y `h1` adelante, de grueso `th`."""
    vs = [f0 - wdir * h0 - tdir * th, f0 + wdir * h0 - tdir * th, f0 + wdir * h0 + tdir * th, f0 - wdir * h0 + tdir * th,
          f1 - wdir * h1 - tdir * th, f1 + wdir * h1 - tdir * th, f1 + wdir * h1 + tdir * th, f1 - wdir * h1 + tdir * th]
    acc.add(mat, vs, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])

def arrow(acc, P0, P1, rnd, feathers=True, r=0.0048, tip=True, shaft="Astil"):
    """Una flecha de P0 (la cola, con las plumas) a P1 (la punta): el astil de cuatro caras, la punta de
    hierro en pirámide y dos plumas en cruz (grises o blancas)."""
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized()
    up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    n1 = (up - up.dot(t) * t).normalized(); n2 = t.cross(n1)
    tip0 = b - t * 0.05 if tip else b
    acc.board(shaft, a, tip0, n1, r * 1.7, r * 1.7, caps=False)
    if tip:
        c = tip0
        acc.add("Punta", [c + n1 * 0.011, c + n2 * 0.011, c - n1 * 0.011, c - n2 * 0.011, b],
                [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)])
    if feathers:
        f0, f1 = a + t * 0.025, a + t * 0.15
        for k, (wd, td) in enumerate(((n1, n2), (n2, n1))):
            mat = rnd.choice(("Pluma", "Pluma_Blanca", "Pluma", "Pluma_Osc")) if k == 0 else rnd.choice(("Pluma_Blanca", "Pluma"))
            _fin(acc, mat, f0, f1, wd, td, 0.021, 0.006, 0.0018)

def bow_mesh(L=1.5, sag=0.13, r=0.017, n=9, sides=5):
    """Un arco largo armado, acostado en el plano XY y apoyado en z = 0, centrado en el origen: el largo a lo
    largo de X, el lomo curvado hacia +Y y la cuerda tensa recta, de punta a punta; el agarre envuelto en
    cuero oscuro en el medio y las puntas más oscuras."""
    pts, rr = [], []
    for k in range(n):
        u = -1 + 2 * k / (n - 1); x = u * L / 2
        pts.append((x, sag * (1 - u * u) - sag / 2, r)); rr.append(r * (0.42 + 0.58 * (1 - abs(u) ** 1.4)))
    tube(pts, rr, "Arco", sides=sides, name="arco")
    tube([(-0.075, sag / 2 - 0.0013, r), (0.0, sag / 2, r), (0.075, sag / 2 - 0.0013, r)], r * 1.22, "Cuero_Osc", sides=sides, name="agarre")
    for sx in (-1, 1):
        tube([(sx * (L / 2 - 0.07), -sag / 2 + sag * (1 - (1 - 0.14 / L) ** 2), r), (sx * L / 2, -sag / 2, r)], r * 0.55, "Arco_Punta", sides=4, name="punta")
    tube([(-L / 2 + 0.03, -sag / 2 + 0.006, r), (L / 2 - 0.03, -sag / 2 + 0.006, r)], 0.0032, "Cuerda", sides=3, name="cuerda")

def barrel(x, y, r, h, rnd):
    o = lathe([(0.0, 0.0), (r * 0.86, 0.0), (r * 0.97, h * 0.25), (r, h * 0.5), (r * 0.97, h * 0.75), (r * 0.86, h), (r * 0.8, h), (r * 0.8, h - 0.05), (0.0, h - 0.05)], "Barril", sides=12, name="barril")
    o.location = (x, y, 0.0)
    for zz, k in ((0.14 * h, 0.95), (0.5 * h, 1.0), (0.86 * h, 0.95)):
        cyl(r * k + 0.012, 0.04, (x, y, zz), "Hierro", verts=12)
    cyl(r * 0.79, 0.01, (x, y, h - 0.06), "Hueco", verts=12)

def barrel_arrows(rnd, x, y, r=0.28, h=0.68):
    """El barril lleno de flechas paradas, las plumas arriba, abiertas en abanico."""
    barrel(x, y, r, h, rnd)
    acc = Acc()
    for k in range(15):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random()) * r * 0.6
        bx, by = x + math.cos(a) * d, y + math.sin(a) * d
        lean = 0.12 + d * 0.9
        tx, ty = bx + math.cos(a) * lean, by + math.sin(a) * lean
        L = rnd.uniform(0.74, 0.82)
        top = Vector((tx, ty, h - 0.25 + L))
        bot = Vector((bx, by, h - 0.3))
        arrow(acc, top, bot, rnd, tip=False)
    acc.build("flechas")

def shaft_bundle(acc, cx, cy, z, L, yaw, rnd, n=7, tie="Lino"):
    """Un atado de astiles sin plumas, acostado a lo largo de `yaw`, atado en el medio."""
    c, s = math.cos(yaw), math.sin(yaw)
    for k in range(n):
        off = (k - (n - 1) / 2) * 0.011; zz = z + 0.006 + (0.01 if k % 2 else 0.0)
        d = rnd.uniform(-0.02, 0.02)
        P0 = (cx - c * (L / 2 + d) - s * off, cy - s * (L / 2 + d) + c * off, zz)
        P1 = (cx + c * (L / 2 - d) - s * off, cy + s * (L / 2 - d) + c * off, zz)
        arrow(acc, P0, P1, rnd, feathers=False, tip=False, shaft="Astil_Claro")
    acc.board(tie, (cx - c * 0.012, cy - s * 0.012, z + 0.01), (cx + c * 0.012, cy + s * 0.012, z + 0.01), (0, 0, 1), n * 0.011 + 0.012, 0.03)

def coil(x, y, z, R, rnd, mat="Lino", turns=2):
    """Una madeja de hilo de lino: un par de vueltas de un caño finito, apenas corridas."""
    for k in range(turns):
        pts = []
        ox, oy = rnd.uniform(-0.01, 0.01), rnd.uniform(-0.01, 0.01)
        for i in range(9):
            a = math.tau * i / 8
            pts.append((x + ox + math.cos(a) * R, y + oy + math.sin(a) * R, z + 0.008 + k * 0.011))
        tube(pts, 0.0075, mat, sides=4, name="madeja")

def table(rnd):
    """La mesita de atrás a la derecha: tapa de tablas y cuatro patas, con los atados de astiles, el cuenco
    de plumas grises y blancas, dos madejas de hilo y unas flechas sueltas; y el banquito delante."""
    cx, cy = AQ_TABLE; W, D, H = 1.1, 0.55, 0.78
    for k, sy in enumerate((-1, 1)):
        box((W, D / 2 - 0.008, 0.05), (cx, cy + sy * D / 4, H - 0.025), ("Tabla", "Tabla_Media")[k])
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.07, 0.07, H - 0.05), (cx + sx * (W / 2 - 0.08), cy + sy * (D / 2 - 0.07), (H - 0.05) / 2), "Viga")
        box((0.05, D - 0.14, 0.05), (cx + sx * (W / 2 - 0.08), cy, 0.18), "Viga_Osc")
    acc = Acc()
    shaft_bundle(acc, cx - 0.2, cy - 0.06, H, 0.8, 0.1, rnd)
    shaft_bundle(acc, cx - 0.16, cy + 0.12, H, 0.78, -0.05, rnd, n=6)
    for k in range(3):
        yy = cy - 0.2 + k * 0.03
        arrow(acc, (cx + 0.05 + k * 0.02, yy, H + 0.006), (cx + 0.5, yy + 0.04, H + 0.006), rnd)
    acc.build("mesa_flechas")
    # el cuenco con las plumas
    bx, by = cx + 0.3, cy + 0.12
    o = lathe([(0.0, 0.0), (0.06, 0.0), (0.11, 0.05), (0.12, 0.09), (0.105, 0.09), (0.095, 0.05), (0.0, 0.03)], "Madera_Osc", sides=9, name="cuenco")
    o.location = (bx, by, H)
    acc = Acc()
    for k in range(7):
        a = k * math.tau / 7 + rnd.uniform(-0.2, 0.2)
        f0 = Vector((bx + math.cos(a) * 0.02, by + math.sin(a) * 0.02, H + 0.04))
        f1 = Vector((bx + math.cos(a) * 0.16, by + math.sin(a) * 0.16, H + 0.16 + rnd.uniform(-0.03, 0.03)))
        t = (f1 - f0).normalized(); w = Vector((-math.sin(a), math.cos(a), 0)); th = t.cross(w).normalized()
        _fin(acc, rnd.choice(("Pluma", "Pluma_Blanca", "Pluma_Osc")), f0, f1, w, th, 0.012, 0.03, 0.002)
    acc.build("plumas")
    coil(cx + 0.08, cy + 0.05, H, 0.07, rnd)
    coil(cx + 0.36, cy - 0.15, H, 0.06, rnd, mat="Cuerda")
    # el banquito, delante de la mesa
    sx_, sy_ = cx - 0.05, cy - 0.5
    cyl(0.17, 0.05, (sx_, sy_, 0.45), "Tabla_Media", verts=8)
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        obox((sx_ + math.cos(a) * 0.09, sy_ + math.sin(a) * 0.09, 0.43), (sx_ + math.cos(a) * 0.16, sy_ + math.sin(a) * 0.16, 0.0), (0, 0, 1), 0.04, 0.04, "Viga")

def hung_gear(rnd):
    """Del poste de adelante a la derecha: dos arcos terminados colgados de una clavija (de frente a la cámara
    del juego) y, del costado de afuera, la aljaba de cuero con las plumas asomando."""
    x, y = AQ_PX, AQ_YF - AQ_POST / 2
    cyl(0.018, 0.16, (x, y - 0.07, 2.02), "Madera_Osc", verts=5, rot=(math.pi / 2, 0, 0))
    placed(lambda: bow_mesh(1.45, 0.14, 0.016), (x - 0.02, y - 0.06, 1.3), 0.0, tilt=(math.pi / 2, -math.pi / 2))
    placed(lambda: bow_mesh(1.42, 0.12, 0.016), (x + 0.03, y - 0.11, 1.27), 0.08, tilt=(math.pi / 2, -math.pi / 2))
    # la aljaba, del costado de afuera del poste
    qx, qy = x + AQ_POST / 2 + 0.075, AQ_YF - 0.02
    cyl(0.016, 0.14, (x + AQ_POST / 2 + 0.06, qy, 1.72), "Madera_Osc", verts=5, rot=(0, math.pi / 2, 0))
    def quiver():
        lathe([(0.0, 0.0), (0.055, 0.0), (0.07, 0.3), (0.075, 0.58), (0.064, 0.58), (0.064, 0.54), (0.0, 0.54)], "Cuero", sides=8, name="aljaba")
        for zz in (0.08, 0.5): cyl(0.076 if zz > 0.3 else 0.066, 0.03, (0, 0, zz), "Cuero_Osc", verts=8)
        acc = Acc()
        for k in range(5):
            a = k * math.tau / 5
            p = Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, 0.5))
            arrow(acc, p + Vector((math.cos(a) * 0.04, math.sin(a) * 0.04, 0.22)), p, rnd, tip=False)
        acc.build("aljaba_flechas")
    placed(quiver, (qx, qy, 1.02), 0.0, tilt=(0.1, 0.12))
    obox((qx, qy, 1.6), (x + AQ_POST / 2 + 0.06, qy, 1.72), (0, 1, 0), 0.03, 0.008, "Cuero_Osc")

def firewood(rnd, cx, cy):
    """La leña partida de la derecha: cuñas a lo largo de Y, en pirámide, y dos sueltas al pie."""
    L = 0.5; r = 0.12
    for j, nrow in enumerate((3, 2, 1)):
        for i in range(nrow):
            x = cx + (i - (nrow - 1) / 2) * 0.2 + rnd.uniform(-0.015, 0.015)
            wedge((x, cy + rnd.uniform(-0.04, 0.04), 0.085 + j * 0.15), rnd.uniform(-0.06, 0.06), L + rnd.uniform(-0.05, 0.05), r,
                  math.pi / 2 - 0.75 + rnd.uniform(-0.5, 0.5) + (math.pi if (i + j) % 2 else 0.0), rnd)
    wedge((cx - 0.05, cy - 0.45, 0.06), 1.35, 0.44, 0.1, 0.4, rnd)

def arqueria():
    rnd = random.Random(811)
    trodden(0.0, -0.3, 2.45, 1.8, rnd, mat="Tierra_Pisada")
    solid(lambda: (posts(), rack(rnd), bench(rnd), table(rnd), barrel_arrows(rnd, -2.02, -0.8)))
    post_bases(rnd)
    frame_beams(rnd)
    plank_roof(rnd)
    shavings(rnd)
    hung_gear(rnd)
    firewood(rnd, 2.25, 0.45)
    coil(-0.05, -0.15, 0.0, 0.09, rnd, mat="Lino")
    bb = SOLID["arqueria"]
    mesa = (AQ_VISE_X, bb[1] - 0.13)   # 0,13 m delante del frente del sólido (la prensa del banco)
    toca = (mesa[0], mesa[1] - 0.9)
    empty("Mesa", (mesa[0], mesa[1], 0.0))
    empty("Toca", (toca[0], toca[1], 0.0))
    INFO["arqueria"] = {"mesa": mesa, "toca": toca, "pilas": AQ_PILAS}

def armazon_arqueria():
    rnd = random.Random(811)
    trodden(0.0, -0.3, 2.45, 1.8, rnd, mat="Tierra_Pisada")
    posts(); post_bases(rnd)
    frame_beams(rnd)
    rack(rnd, staves=False)
    bench(rnd, full=False)

# ═══════════════════════════════════════════════════════════════════════════
#  Las pilas (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
class Heap:
    """Lo apilado hasta ahora, como círculos con su alto (de salmar_talleres_b.py), con piezas largas
    hechas de varios círculos."""
    def __init__(self, floor): self.items = []; self.floor = floor
    def base(self, circles):
        z = self.floor
        for (x, y, r) in circles:
            for (ix, iy, ir, top) in self.items:
                if math.hypot(x - ix, y - iy) < (r + ir) * 0.8: z = max(z, top)
        return z
    def put(self, circles, h, sink=0.0):
        z = self.base(circles)
        if z > self.floor + 0.001: z -= sink
        for (x, y, r) in circles: self.items.append((x, y, r, z + h))
        return z

def along(x, y, yaw, L, r, n=3):
    """Los círculos de una pieza larga (de largo L, a lo largo de `yaw`)."""
    c, s = math.cos(yaw), math.sin(yaw)
    return [(x + c * L * (k / (n - 1) - 0.5), y + s * L * (k / (n - 1) - 0.5), r) for k in range(n)]

def stack(rnd, plan, maker, L, circ_r, h, floor):
    """Apila según `plan` (una lista por capa de (x, y, yaw)): cada pieza apoya en lo que tiene abajo."""
    heap = Heap(floor)
    for k, items in enumerate(plan):
        def layer(items=items):
            for (x, y, yaw) in items:
                x += rnd.uniform(-0.01, 0.01); y += rnd.uniform(-0.01, 0.01); yaw += rnd.uniform(-0.05, 0.05)
                z = heap.put(along(x, y, yaw, L * 0.7, circ_r), h, sink=0.004)
                placed(lambda: maker(rnd, L), (x, y, z), yaw)
        named("Capa_%02d" % k, layer)


def arrow_bundle(rnd, L=0.8):
    """Un atado de siete flechas a lo largo de X (las plumas a −X, las puntas a +X), centrado en el origen y
    apoyado en z = 0: una al medio y seis alrededor, abiertas en las puntas, atadas con hilo en dos lugares."""
    acc = Acc()
    R = 0.016; zc = 0.03
    ring = [(0.0, 0.0)] + [(math.cos(k * math.tau / 6 + 0.3) * R, math.sin(k * math.tau / 6 + 0.3) * R) for k in range(6)]
    for (u, v) in ring:
        d = rnd.uniform(-0.02, 0.02)
        P0 = (-L / 2 + d, u * 1.5, zc + v * 1.5)
        P1 = (L / 2 + d, u * 1.25, zc + v * 1.25)
        arrow(acc, P0, P1, rnd)
    acc.build("atado")
    for xx in (-0.13, 0.15):
        cyl(R + 0.009, 0.022, (xx, 0.0, zc), "Cuerda", verts=6, rot=(0, math.pi / 2, 0))

def pila_arcos():
    """Los arcos terminados acostados sobre un caballete bajo de tablas ("Base"): dos y dos en la cama
    (Capa_00, 01), encima uno y uno (02, 03) y uno y uno más arriba (04, 05), todos con el lomo hacia atrás
    (como se guardan, uno dentro del otro)."""
    rnd = random.Random(821)
    for x in (-0.58, 0.0, 0.58):   # los tres durmientes
        box((0.09, 0.62, 0.08), (x, 0.0, 0.04), "Viga_Osc")
    for k, y in enumerate((-0.2, 0.0, 0.2)):
        box((1.6, 0.18, 0.025), (rnd.uniform(-0.02, 0.02), y, 0.0925), ("Tabla_Media", "Tabla", "Tabla_Media")[k])
    L = 1.5
    plan = [[(0.0, -0.2, 0.0), (0.02, -0.05, 0.0)], [(-0.02, 0.09, 0.0), (0.0, 0.225, 0.0)],
            [(0.03, -0.125, 0.025)], [(-0.02, 0.155, -0.02)],
            [(0.0, 0.0, 0.03)], [(0.03, 0.06, -0.025)]]
    heap = Heap(0.105)
    for k, items in enumerate(plan):
        def layer(items=items):
            for (x, y, yaw) in items:
                x += rnd.uniform(-0.01, 0.01); y += rnd.uniform(-0.008, 0.008); yaw += rnd.uniform(-0.02, 0.02)
                z = heap.put(along(x, y, yaw, L * 0.8, 0.07, n=5), 0.04, sink=0.003)
                placed(lambda: bow_mesh(L + rnd.uniform(-0.04, 0.02), 0.12, 0.02), (x, y, z), yaw)
        named("Capa_%02d" % k, layer)

def pila_flechas():
    """Los atados de flechas sobre una tarima baja de tablas ("Base"): dos y dos en la cama (Capa_00, 01),
    encima uno y uno (02, 03) y uno y uno más arriba (04, 05), con las puntas alternadas."""
    rnd = random.Random(831)
    for sy in (-1, 1): box((0.92, 0.08, 0.07), (0.0, sy * 0.25, 0.035), "Viga_Osc")
    for k in range(5): box((0.13, 0.66, 0.022), (-0.36 + k * 0.18, 0.0, 0.081), "Tabla_Media" if k % 2 else "Tabla")
    plan = [[(0.0, -0.2, 0.0), (0.02, -0.07, math.pi)], [(-0.02, 0.07, 0.0), (0.0, 0.2, math.pi)],
            [(0.01, -0.135, 0.03)], [(-0.01, 0.135, math.pi - 0.03)],
            [(0.0, -0.05, 0.06)], [(0.02, 0.06, math.pi + 0.08)]]
    stack(rnd, plan, arrow_bundle, 0.8, 0.055, 0.058, 0.092)

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"arqueria": arqueria, "armazon_arqueria": armazon_arqueria,
          "pila_arcos": pila_arcos, "pila_flechas": pila_flechas}
KEEP = ("Capa_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base"). Los vacíos ("Mesa", "Toca") quedan como están."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        base = o.name.split(".")[0]
        key = base if base.startswith(KEEP) else name
        groups.setdefault(key, []).append(o)
    tris = 0
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act()
        p.name = "Base" if (name.startswith("pila_") and key == name and len(groups) > 1) else key
        p.data.name = p.name
        bpy.ops.object.shade_flat()
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
        if p.name != key and p.name != "Base": print("AVISO: el nodo", key, "quedó como", p.name)
    for o in bpy.context.scene.objects:
        if o.type == "EMPTY" and "." in o.name: print("AVISO: el vacío", o.name, "tiene sufijo")
    TRIS[name] = tris
    print("ARQUERIA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

# ── Las fotos (desde el glb exportado) ──────────────────────────────────────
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

def report(objs):
    """Las medidas y los nodos, leídos del glb reimportado, en ejes de Godot (x, y arriba, z adelante)."""
    lo, hi = bbox(objs)
    print("  medidas (ancho X, fondo Z, alto Y): %.2f x %.2f x %.2f  ·  x %.2f…%.2f, z(Godot) %.2f…%.2f, alto %.2f…%.2f"
          % (hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, lo.x, hi.x, -hi.y, -lo.y, lo.z, hi.z))
    for o in sorted(objs, key=lambda o: o.name):
        p = o.matrix_world.translation
        print("  nodo %-16s %-6s Godot (%.2f, %.2f, %.2f)" % (o.name, o.type, p.x, p.z, -p.y))
    return lo, hi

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

def disc(x, y, z, r, mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=r, depth=0.02, location=(x, y, z)); m = act(); m.data.materials.append(mat)
    return m

MEDIDAS = os.path.join(SHOTS, "medidas.json")

def save_measures():
    os.makedirs(SHOTS, exist_ok=True)
    old = {}
    if os.path.exists(MEDIDAS):
        try: old = json.load(open(MEDIDAS))
        except Exception: old = {}
    for n, bb in SOLID.items():
        e = old.setdefault(n, {})
        e["solido_blender"] = bb
        if n in INFO:
            for k, v in INFO[n].items():
                e[k] = {kk: list(vv) for kk, vv in v.items()} if isinstance(v, dict) else list(v)
    for n, t in TRIS.items(): old.setdefault(n, {})["tris"] = t
    json.dump(old, open(MEDIDAS, "w"), indent=1)

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name)
    report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if name.startswith("pila_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), lens=60, res=(800, 600), margin=1.0)
        # 1, 3 y 6 capas, lado a lado
        lo, hi = bbox(meshes); w = (hi.x - lo.x) * 1.5
        extra = []
        for j, k in enumerate((1, 3)):
            new = load(name, offset=(-(2 - j) * w, 0, 0))
            for o in new:
                if o.name.startswith("Capa_") and int(o.name[5:7]) >= k: o.hide_render = True; o.hide_set(True)
            extra += [o for o in new if o.type == "MESH"]
        shoot(os.path.join(SHOTS, name + "_capas.png"), meshes + extra, (0.6, -1.15, 0.8), lens=50, res=(1100, 550), margin=0.95)
        return
    if name.startswith("armazon_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        return
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_34izq.png"), meshes, (-0.85, -1.15, 0.7), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.3), res=(900, 675))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    # arriba, ortográfica: el sólido (rojo), la Mesa y donde se para (verde), las pilas y su lugar de uso (azul)
    info = {}
    if os.path.exists(MEDIDAS):
        info = json.load(open(MEDIDAS)).get(name, {})
    red, blue, grn = marker_mat("R", (1, 0.05, 0.05)), marker_mat("A", (0.1, 0.3, 1.0)), marker_mat("G", (0.1, 1.0, 0.2))
    lo, hi = bbox(meshes)
    zt = hi.z + 0.2
    marks = []
    if "solido_blender" in info:
        x0, y0, x1, y1 = info["solido_blender"]
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, red)
    if "mesa" in info:
        marks.append(disc(info["mesa"][0], info["mesa"][1], zt, 0.14, grn))
        marks.append(disc(info["toca"][0], info["toca"][1], zt, 0.22, grn))
    for k, (px, py, pw, pd) in info.get("pilas", {}).items():
        marks += outline(px, py, pw, pd, zt, blue)
    shoot(os.path.join(SHOTS, name + "_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1000, 800), margin=1.25, target=None)
    for m in marks: bpy.data.objects.remove(m)
    # junto a la curtiduría y al horno de tejas (la escala)
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    others = []
    for (n, x) in (("curtiduria", -7.0), ("horno_tejas", 7.0)):
        if os.path.exists(os.path.join(folder, n + ".glb")): others += load(n, folder=folder, offset=(x, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "arqueria_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.7), res=(1600, 700), margin=0.6)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); CUR["name"] = n; fn(); finalize(n)
    done.append(n)
if not RENDER_ONLY: save_measures()
if RENDER or RENDER_ONLY:
    for n in done: render_piece(n)
    if os.path.exists(MEDIDAS):
        for n, e in json.load(open(MEDIDAS)).items():
            if "solido_blender" not in e: continue
            x0, y0, x1, y1 = e["solido_blender"]
            line = "MEDIDA %s: solido [%.2f, %.2f], solido_c [%.2f, %.2f]" % (n, x1 - x0, y1 - y0, (x0 + x1) / 2, -(y0 + y1) / 2)
            if "mesa" in e: line += ", mesa (%.2f, 0, %.2f), toca (%.2f, 0, %.2f)" % (e["mesa"][0], -e["mesa"][1], e["toca"][0], -e["toca"][1])
            for k, p in e.get("pilas", {}).items(): line += ", pila %s (%.2f, 0, %.2f)" % (k, p[0], -p[1])
            print(line)
