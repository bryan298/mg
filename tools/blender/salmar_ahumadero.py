# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el ahumadero (docs/referencias/ahumadero/ahumadero_1.jpg: paneles Smoking shed, Construction
#  stages, Smoked goods e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_ahumadero.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                              (todas, con fotos)
#    … -- assets/buildings/salmar render pila_pescado_ahumado         (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_ahumadero_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca y las dos pilas) quedan también en <fotos>/medidas.json.
#
#  - ahumadero:          el cobertizo abierto del panel 1: cuatro postes escuadrados con sus riostras, el
#                        techo de tejuelas de madera a dos aguas con la cumbrera de adelante hacia atrás (el
#                        hastial abierto al frente, con la cabriada a la vista) y una chimenea chica de piedra
#                        en la cumbrera; paredes BAJAS de zarzo (varas tejidas entre estacas) atrás y a los dos
#                        costados, que no llegan al techo; el fogón cuadrado de piedras en el medio, a ras del
#                        frente, con la leña cruzada, las brasas y el fuego; de la vara del FRENTE (atada a los
#                        postes de adelante, bajo el tirante: se ve entera desde la cámara del juego) los trozos
#                        de carne rojo oscuro a la izquierda y los pescados plateados, colgados de la cola, a la
#                        derecha, con el medio libre (el paso y el humo); y lo mismo, más atrás, de dos varas
#                        cortas bajo los aleros. Afuera: la leña partida adelante a la
#                        derecha, barriles atrás a los costados y un tocón con una bandeja adelante a la
#                        izquierda. "Mesa": delante del fogón (adonde mira el que ahuma); "Toca": 0,9 m más
#                        adelante, donde se para; "Humo": la boca de la chimenea (por si el juego le pone humo
#                        como a las casas). El fuego va en la malla, como las brasas del horno de tejas: el
#                        juego apaga todo nodo "Luz" salvo en las casas con leña.
#  - armazon_ahumadero:  la etapa 2 del panel 2: los postes, las soleras, las cabriadas con la cumbrera y las
#                        correas, y el fogón vacío; sin techo, sin zarzo ni lo colgado.
#  - pila_carne_ahumada:   atados de tiras de carne ahumada (marrón oscuro, atadas con hilo) en una bandeja
#                          de tablas ("Base"); Capa_00 … 05, cada una apoyada en las de abajo.
#  - pila_pescado_ahumado: pescados ahumados dorados atados de a dos por la cola, sobre un enrejado de
#                          tablitas ("Base"); Capa_00 … 05.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_talleres_b.py (y la cuña de leña de salmar_lena.py).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_ahumadero_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py y salmar_talleres_b.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Piedra_Clara": (0.69, 0.69, 0.67), "Mortero": (0.58, 0.56, 0.52),
    "Hueco": (0.08, 0.06, 0.05), "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Hollin": (0.17, 0.15, 0.14), "Ceniza": (0.40, 0.38, 0.36), "Brasa": (0.98, 0.50, 0.14),
    "Lena_Cara": (0.80, 0.63, 0.42), "Lena_Corte": (0.88, 0.74, 0.52),
    # el ahumadero: las vigas escuadradas, las tejuelas, el zarzo y el fuego
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15),
    "Tejuela": (0.39, 0.28, 0.20), "Tejuela_Osc": (0.31, 0.22, 0.15), "Tejuela_Clara": (0.46, 0.34, 0.24),
    "Tejuela_Gris": (0.40, 0.34, 0.28), "Tejuela_Base": (0.20, 0.14, 0.10),
    "Zarzo": (0.57, 0.43, 0.26), "Zarzo_Osc": (0.44, 0.32, 0.19), "Zarzo_Claro": (0.67, 0.52, 0.33), "Estaca": (0.42, 0.29, 0.17),
    "Llama": (1.0, 0.36, 0.04), "Llama_Clara": (1.0, 0.72, 0.14),
    "Barril": (0.54, 0.37, 0.22), "Barril_Osc": (0.42, 0.28, 0.16),
    # lo colgado (fresco) y lo ahumado (las pilas)
    "Carne": (0.64, 0.14, 0.12), "Carne_Osc": (0.50, 0.10, 0.09), "Grasa": (0.84, 0.50, 0.46),
    "Ahumada": (0.34, 0.17, 0.10), "Ahumada_Osc": (0.24, 0.12, 0.07), "Ahumada_Veta": (0.52, 0.30, 0.19),
    "Pez_Lomo": (0.30, 0.38, 0.47), "Pez_Plata": (0.67, 0.72, 0.75), "Pez_Vientre": (0.88, 0.89, 0.87), "Pez_Aleta": (0.42, 0.48, 0.54),
    "Dorado_Lomo": (0.40, 0.21, 0.07), "Dorado": (0.74, 0.46, 0.15), "Dorado_Vientre": (0.85, 0.60, 0.25), "Dorado_Aleta": (0.50, 0.27, 0.09),
    "Ojo": (0.08, 0.07, 0.07), "Hilo": (0.82, 0.70, 0.48),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Pez_Plata": (0.45, 0.2), "Pez_Vientre": (0.5, 0.1), "Pez_Lomo": (0.5, 0.15),
          "Dorado": (0.5, 0.0), "Dorado_Lomo": (0.55, 0.0), "Carne": (0.6, 0.0), "Carne_Osc": (0.6, 0.0), "Grasa": (0.6, 0.0)}
GLOW = {"Llama": 0.6, "Llama_Clara": 0.9, "Brasa": 0.8}   # el fuego del fogón: siempre prendido (como las brasas del horno)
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
#  El ahumadero
# ═══════════════════════════════════════════════════════════════════════════
AH_PX, AH_PY = 1.85, 1.3          # los postes (medio ancho y medio fondo, al eje)
AH_POST = 0.17                    # la escuadría de los postes
AH_POST_H = 2.45                  # el alto de los postes (abajo de las soleras): alto, como en la referencia
AH_BEAM = 0.16                    # la escuadría de las soleras y los tirantes
AH_TOP = AH_POST_H + AH_BEAM      # arriba de las soleras: donde apoya el techo
AH_WH = AH_PX + AH_BEAM / 2       # medio ancho hasta la cara de afuera de las soleras
AH_PITCH = 32
AH_EAVE = 0.28                    # el alero de los costados (corto: lo colgado se ve por abajo)
AH_GABLE_F, AH_GABLE_B = 0.2, 0.3   # lo que sale el techo adelante (corto: se ve lo colgado) y atrás
AH_DECK = 0.04
AH_WALL_H = 0.98                  # el zarzo: bajo, no llega al techo (es abierto, no es una casa)
AH_HEARTH = (0.0, -0.74)          # el centro del fogón (a ras del frente)
AH_HEARTH_HALF = (0.56, 0.52)     # su medio ancho y medio fondo, por afuera de las piedras
AH_BAR_X, AH_BAR_Z = 1.58, 1.95   # las varas de lo colgado: bajo cada alero, a lo largo, sobre el zarzo
AH_HANG_Y = [-0.55 + i * 0.38 for i in range(4)]   # las de los costados, más atrás (las de adelante tapaban la del frente)
AH_FRONT_Y, AH_FRONT_Z = -AH_PY - AH_POST / 2 - 0.045, 2.33   # la vara del frente: atada a la cara de adelante de los postes, bajo el tirante
AH_FRONT_X = [0.36 + i * 0.215 for i in range(7)]   # de cada lado (la carne a −X, el pescado a +X); el medio queda libre: el paso y el humo
AH_CHIM_Y = 0.42                  # la chimenea, en la cumbrera, un poco atrás del medio
AH_PILAS = {"carne_ahumada": (-3.35, -0.05, 1.1, 0.8), "pescado_ahumado": (3.45, -0.05, 1.1, 0.8)}   # centro x, y, huella (Blender)

def _tp(): return math.tan(math.radians(AH_PITCH))
def ridge_z(): return AH_TOP + AH_DECK + AH_WH * _tp()          # arriba de la base de las tejuelas, en la cumbrera
def under_z(x): return ridge_z() - AH_DECK - abs(x) * _tp()      # abajo de la base, en cada x

def posts():
    for x in (-AH_PX, AH_PX):
        for y in (-AH_PY, AH_PY):
            obox((x, y, 0.0), (x, y, AH_POST_H), (0, 1, 0), AH_POST, AH_POST, "Viga")

def post_bases(rnd):
    """La piedra chata bajo cada poste (fuera del sólido: no estorba el paso)."""
    for x in (-AH_PX, AH_PX):
        for y in (-AH_PY, AH_PY):
            crag((x, y, -0.02), (0.18, 0.17, 0.06), "Piedra_Osc", rnd, n=10, blocky=True, jit=0.15, sink=0.0, tilt=0.03)

def frame_beams(rnd, full=True):
    """Las soleras (a lo largo de Y, sobre los postes), los tirantes de adelante y de atrás, las riostras de
    las esquinas, las dos cabriadas de los hastiales (con su pendolón y los jabalcones), los cabios del medio
    y la cumbrera. Con `full` en False (el armazón) también las correas, que en el terminado quedan bajo
    las tejuelas."""
    zb = AH_POST_H + AH_BEAM / 2
    for x in (-AH_PX, AH_PX):   # las soleras, que asoman un poco adelante y atrás (como en la referencia)
        obox((x, -AH_PY - 0.22, zb), (x, AH_PY + 0.22, zb), (0, 0, 1), AH_BEAM, AH_BEAM, "Viga_Osc")
    for y in (-AH_PY, AH_PY):   # los tirantes, entre las soleras
        obox((-AH_WH + 0.01, y, zb), (AH_WH - 0.01, y, zb), (0, 0, 1), AH_BEAM * 0.95, AH_BEAM, "Viga")
    for x in (-AH_PX, AH_PX):   # las riostras: de cada poste a la solera y al tirante
        for y in (-AH_PY, AH_PY):
            sy = -1 if y > 0 else 1; sx = -1 if x > 0 else 1
            obox((x, y, AH_POST_H - 0.62), (x, y + sy * 0.6, AH_POST_H - 0.02), (1, 0, 0), 0.1, 0.1, "Viga_Osc")
            obox((x, y, AH_POST_H - 0.62), (x + sx * 0.6, y, AH_POST_H - 0.02), (0, 1, 0), 0.1, 0.1, "Viga_Osc")
    tp = _tp(); p = math.radians(AH_PITCH)
    Z0 = ridge_z()
    rd = 0.13   # el canto de los cabios
    def rafter(y, w=0.11):
        for sg in (-1, 1):
            nrm = Vector((sg * math.sin(p), 0, math.cos(p)))
            a = Vector((sg * (AH_WH + 0.02), y, under_z(AH_WH + 0.02))) - nrm * (rd / 2)
            b = Vector((sg * 0.05, y, under_z(0.05))) - nrm * (rd / 2)
            obox(a, b, nrm, w, rd, "Viga")
    for y in (-AH_PY, AH_PY):   # las cabriadas de los hastiales: los cabios, el pendolón y los jabalcones
        rafter(y)
        obox((0, y, AH_TOP), (0, y, under_z(0) - 0.05), (0, 1, 0), 0.13, 0.13, "Viga_Osc")
        for sg in (-1, 1):
            xs = sg * AH_WH * 0.5
            obox((0, y, AH_TOP + 0.28), (xs, y, under_z(xs) - rd), (0, 1, 0), 0.09, 0.09, "Viga_Osc")
    rafter(0.0)
    obox((0, -AH_PY - 0.06, under_z(0) - 0.07), (0, AH_PY + 0.06, under_z(0) - 0.07), (1, 0, 1), 0.15, 0.15, "Viga_Osc")   # la cumbrera (de canto)
    if not full:
        for sg in (-1, 1):   # las correas, a media agua
            for f in (0.35, 0.72):
                x = sg * AH_WH * f
                nrm = Vector((sg * math.sin(p), 0, math.cos(p)))
                c = Vector((x, 0, under_z(x))) + nrm * 0.045
                obox(c - Vector((0, AH_PY + 0.1, 0)), c + Vector((0, AH_PY + 0.1, 0)), nrm, 0.1, 0.09, "Viga")

def shingle_roof(rnd, course=0.31):
    """El techo de tejuelas de madera a dos aguas, con la cumbrera a lo largo de Y: la base oscura y encima
    las tejuelas en hiladas trabadas, de ancho y largo desparejos, cada hilera con la punta de abajo
    levantada sobre la de abajo (se lee el escalón), el lomo de la cumbrera y las tablas de los hastiales."""
    p = math.radians(AH_PITCH)
    Z0 = ridge_z()
    run = (AH_WH + AH_EAVE) / math.cos(p)
    y0, y1 = -AH_PY - AH_GABLE_F, AH_PY + AH_GABLE_B
    span = y1 - y0; yc = (y0 + y1) / 2
    acc = Acc()
    tones = ("Tejuela",) * 6 + ("Tejuela_Osc",) * 3 + ("Tejuela_Clara", "Tejuela_Gris")
    for sgn in (-1, 1):
        u = Vector((sgn * math.cos(p), 0, -math.sin(p))); n = Vector((sgn * math.sin(p), 0, math.cos(p))); v = Vector((0, 1, 0))
        A = Vector((0, yc, Z0))
        acc.board("Tejuela_Base", A - n * (AH_DECK / 2), A + u * run - n * (AH_DECK / 2), n, span + 0.02, AH_DECK)
        nc = max(2, round(run / course)); cl = run / nc
        for k in range(nc):
            t0 = max(0.0, k * cl - 0.07); t1 = (k + 1) * cl + (0.03 if k == nc - 1 else 0.0)
            yy = y0 - rnd.uniform(0.0, 0.1) if k % 2 else y0 + rnd.uniform(0.0, 0.04)
            while yy < y1 - 0.06:
                w = min(rnd.uniform(0.22, 0.3), y1 + 0.03 - yy)
                if w < 0.08: break
                c = yy + w / 2
                dl = rnd.uniform(-0.05, 0.03)
                sk = rnd.uniform(-0.02, 0.02)   # un poco torcida
                P0 = A + v * (c - yc) + u * t0 + n * 0.006
                P1 = A + v * (c - yc + sk) + u * (t1 + dl) + n * 0.05
                acc.board(rnd.choice(tones), P0, P1, n, w - 0.014, 0.024)
                yy += w
    # el lomo de la cumbrera: un madero de canto, oscuro
    acc.board("Viga_Osc", (0, y0 - 0.04, Z0 + 0.03), (0, y1 + 0.04, Z0 + 0.03), (1, 0, 1), 0.17, 0.17)
    # las tablas de los hastiales, bajo el canto de las tejuelas
    for y in (y0 - 0.01, y1 + 0.01):
        for sgn in (-1, 1):
            nrm = Vector((sgn * math.sin(p), 0, math.cos(p)))
            a = Vector((sgn * (AH_WH + AH_EAVE - 0.02), y, under_z(AH_WH + AH_EAVE - 0.02))) - nrm * 0.07
            b = Vector((0, y, Z0 - AH_DECK)) - nrm * 0.07
            acc.board("Viga_Osc", a, b, (0, 1, 0), 0.15, 0.05)
    acc.build("tejuelas")

def chimney(rnd):
    """La chimenea chica de piedra en la cumbrera: hiladas de dos piedras (cruzadas de una hilada a la
    otra) y la losa de arriba con la boca negra. Devuelve el alto de la boca."""
    x, y = 0.0, AH_CHIM_Y
    z = under_z(0.25) - 0.05
    top = ridge_z() + 0.58
    k = 0
    while z < top - 0.01:
        h = min(rnd.uniform(0.13, 0.16), top - z)
        for j in (-1, 1):
            if k % 2 == 0: size, loc = (0.21, 0.44, h - 0.012), (x + j * 0.11, y, z + h / 2)
            else: size, loc = (0.44, 0.21, h - 0.012), (x, y + j * 0.11, z + h / 2)
            box(size, loc, rnd.choice(("Piedra_Clara", "Piedra_Clara", "Piedra", "Piedra_Osc")), rot=(rnd.uniform(-0.02, 0.02), rnd.uniform(-0.02, 0.02), rnd.uniform(-0.05, 0.05)))
        box((0.4, 0.4, 0.014), (x, y, z + h - 0.006), "Mortero")
        z += h; k += 1
    box((0.54, 0.54, 0.07), (x, y, top + 0.035), "Piedra_Osc")
    box((0.24, 0.24, 0.02), (x, y, top + 0.075), "Hueco")
    return top + 0.08

def wattle_wall(acc, P0, P1, rnd, h=AH_WALL_H, spacing=0.3, row=0.052, out=(0, -1, 0)):
    """Un tramo de zarzo de P0 a P1 (en el suelo): estacas paradas y varas que pasan una por delante y otra
    por detrás de cada estaca, de hilera en hilera al revés; arriba, una vara más gruesa que remata."""
    P0, P1 = Vector(P0), Vector(P1)
    L = (P1 - P0).length; t = (P1 - P0).normalized(); nrm = Vector(out)
    ns = max(2, round(L / spacing)); step = L / ns
    stakes = [P0 + t * (step * i) for i in range(ns + 1)]
    for i, s in enumerate(stakes):
        if i in (0, ns): continue   # en las puntas están los postes
        hh = h + rnd.uniform(0.03, 0.09)
        acc.board("Estaca", s, s + Vector((rnd.uniform(-0.01, 0.01), 0, hh)), nrm, 0.04, 0.04)
    nr = int((h - 0.08) / row) + 1
    for k in range(nr):
        z = 0.05 + k * (h - 0.08) / (nr - 1) + rnd.uniform(-0.004, 0.004)
        mat = rnd.choice(("Zarzo", "Zarzo", "Zarzo_Osc", "Zarzo_Claro"))
        pts = []
        for i, s in enumerate(stakes):
            side = 1 if (i + k) % 2 else -1
            pts.append(s + nrm * (side * 0.022) + Vector((0, 0, z + rnd.uniform(-0.006, 0.006))))
        for a, b in zip(pts, pts[1:]):
            acc.board(mat, a, b, (0, 0, 1), 0.028 + rnd.uniform(0, 0.006), 0.05, caps=False)
    for a, b in zip(stakes, stakes[1:]):   # el remate
        acc.board("Zarzo_Osc", a + Vector((0, 0, h - 0.02)), b + Vector((0, 0, h - 0.02)), (0, 0, 1), 0.05, 0.05)

def walls(rnd):
    acc = Acc()
    e = AH_POST / 2
    wattle_wall(acc, (-AH_PX, -AH_PY + e, 0.0), (-AH_PX, AH_PY - e, 0.0), rnd, out=(-1, 0, 0))   # izquierda
    wattle_wall(acc, (AH_PX, -AH_PY + e, 0.0), (AH_PX, AH_PY - e, 0.0), rnd, out=(1, 0, 0))      # derecha
    wattle_wall(acc, (-AH_PX + e, AH_PY, 0.0), (AH_PX - e, AH_PY, 0.0), rnd, out=(0, 1, 0))      # atrás
    acc.build("zarzo")

def hearth(rnd, fire=True):
    """El fogón cuadrado: dos hiladas de piedras claras alrededor, la ceniza adentro y, con `fire`, la leña
    cruzada, las brasas y las llamas."""
    cx, cy = AH_HEARTH; hx, hy = AH_HEARTH_HALF
    box((2 * hx - 0.16, 2 * hy - 0.16, 0.05), (cx, cy, 0.025), "Ceniza")
    sw = 0.2   # el grueso de las piedras (hacia adentro)
    for course, (z0, h) in enumerate(((0.0, 0.15), (0.15, 0.13))):
        off = 0.5 * (course % 2)
        for ys in (-1, 1):   # adelante y atrás: de punta a punta
            n = 4
            for i in range(n):
                L = 2 * hx / n
                x = cx - hx + (i + 0.5) * L + (off * L * 0.25 if i not in (0, n - 1) else 0.0)
                crag((x, cy + ys * (hy - sw / 2), z0), (L / 2 - 0.012, sw / 2, h / 2), rnd.choice(("Piedra_Clara", "Piedra_Clara", "Piedra")), rnd,
                     n=10, blocky=True, jit=0.12, sink=0.0, yaw=0.0, tilt=0.03)
        for xs in (-1, 1):   # los costados, entre las de adelante y atrás
            n = 3
            for i in range(n):
                L = (2 * hy - 2 * sw) / n
                y = cy - hy + sw + (i + 0.5) * L
                crag((cx + xs * (hx - sw / 2), y, z0), (sw / 2, L / 2 - 0.012, h / 2), rnd.choice(("Piedra_Clara", "Piedra", "Piedra_Clara")), rnd,
                     n=10, blocky=True, jit=0.12, sink=0.0, yaw=0.0, tilt=0.03)
    if not fire: return
    # la leña cruzada, ya quemándose (las puntas negras)
    for (a, b, r) in (((-0.3, -0.12, 0.07), (0.16, 0.1, 0.2), 0.055), ((0.3, -0.14, 0.07), (-0.12, 0.12, 0.2), 0.055),
                      ((-0.05, 0.26, 0.07), (0.04, -0.14, 0.22), 0.05), ((-0.28, 0.16, 0.06), (0.22, -0.02, 0.12), 0.05)):
        A = Vector((cx + a[0], cy + a[1], a[2])); B = Vector((cx + b[0], cy + b[1], b[2]))
        beam(A, A + (B - A) * 0.7, r, rnd.choice(("Corteza", "Corteza_Osc")), 6)
        beam(A + (B - A) * 0.7, B, r * 0.92, "Hollin", 6)
    for k in range(14):   # las brasas
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.0, 0.3)
        bead(rnd.uniform(0.03, 0.05), (cx + math.cos(a) * d, cy + math.sin(a) * d * 0.9, 0.06), rnd.choice(("Brasa", "Brasa", "Hollin")), 0.6)
    # las llamas: lenguas facetadas, naranjas afuera y amarillas adentro, un poco torcidas
    def tongue(x, y, h, r, mat):
        bend = (rnd.uniform(-0.06, 0.06), rnd.uniform(-0.06, 0.06))
        a0 = rnd.uniform(0, math.tau)
        vs = []
        for (rr, zz, bb) in ((r, 0.0, 0.0), (r * 0.72, h * 0.42, 0.45), (r * 0.36, h * 0.75, 0.8)):
            for k in range(4):
                a = a0 + k * math.pi / 2 + (0.3 if zz > 0 else 0.0)
                vs.append((x + math.cos(a) * rr + bend[0] * bb, y + math.sin(a) * rr + bend[1] * bb, 0.1 + zz))
        vs.append((x + bend[0] * 1.4, y + bend[1] * 1.4, 0.1 + h))
        fs = [(0, 3, 2, 1)]
        for ring in (0, 4):
            for k in range(4):
                fs.append((ring + k, ring + (k + 1) % 4, ring + 4 + (k + 1) % 4, ring + 4 + k))
        for k in range(4): fs.append((8 + k, 8 + (k + 1) % 4, 12))
        o = mesh_obj("llama", vs, fs, mat); _fix_normals(o)
    for (dx, dy, h, r) in ((-0.17, -0.06, 0.58, 0.12), (0.15, -0.08, 0.62, 0.12), (0.02, 0.12, 0.74, 0.13), (-0.1, 0.16, 0.46, 0.1),
                           (0.2, 0.12, 0.42, 0.1), (0.0, -0.17, 0.5, 0.11), (-0.22, 0.06, 0.4, 0.09)):
        tongue(cx + dx, cy + dy, h, r, "Llama")
    for (dx, dy, h, r) in ((-0.07, -0.06, 0.46, 0.085), (0.08, -0.03, 0.52, 0.085), (0.0, 0.06, 0.4, 0.075)):
        tongue(cx + dx, cy + dy - 0.04, h, r, "Llama_Clara")

# ── Lo colgado: tiras de carne roja y pescados plateados ───────────────────
def fish_mesh(L, H, T, mats, name="pez", lite=False):
    """Un pescado facetado a lo largo de +X (la boca en x = 0, la cola en x = L), alto en Z y chato en Y:
    el lomo oscuro, los costados, la panza clara, la aleta de arriba, la cola en V y el ojo. `mats` =
    (lomo, costado, panza, aleta). Con `lite` (los de la pila, acostados y chicos): seis caras por anillo,
    un anillo menos, sin la aleta de abajo y un solo ojo (el de arriba, +Y): ~80 triángulos en vez de ~140."""
    lomo, costado, panza, aleta = mats
    if lite:
        st = ((0.0, 0.0, 0.0, -0.04), (0.08, 0.32, 0.5, -0.03), (0.26, 0.47, 0.88, 0.0), (0.52, 0.4, 0.72, 0.01),
              (0.76, 0.14, 0.3, 0.02), (0.84, 0.08, 0.2, 0.02))
    else:
        st = ((0.0, 0.0, 0.0, -0.04), (0.07, 0.3, 0.45, -0.03), (0.2, 0.46, 0.85, 0.0), (0.4, 0.45, 0.8, 0.01),
              (0.6, 0.32, 0.55, 0.01), (0.76, 0.14, 0.3, 0.02), (0.84, 0.08, 0.2, 0.02))   # (x/L, medio alto/H, medio ancho/(T/2), centro/H)
    ns = 6 if lite else 8
    verts, faces, mi = [], [], []
    rings = []
    for (s, hh, ww, zc) in st:
        if hh == 0.0:
            rings.append([len(verts)]); verts.append((s * L, 0.0, zc * H)); continue
        ring = []
        for k in range(ns):
            th = k * math.tau / ns
            ring.append(len(verts)); verts.append((s * L, ww * T / 2 * math.sin(th), zc * H + hh * H * math.cos(th)))
        rings.append(ring)
    def tone(j):
        a = (j + 0.5) * 360.0 / ns
        return 0 if (a < 50 or a > 310) else (2 if 130 < a < 230 else 1)
    for A, B in zip(rings, rings[1:]):
        if len(A) == 1:
            for j in range(ns): faces.append((A[0], B[(j + 1) % ns], B[j])); mi.append(tone(j))
        else:
            for j in range(ns): faces.append((A[j], A[(j + 1) % ns], B[(j + 1) % ns], B[j])); mi.append(tone(j))
    faces.append(tuple(rings[-1])); mi.append(1)
    # la cola en V y la aleta de arriba: chapas con espesor
    def fin(poly, th):
        n = len(poly); o = len(verts)
        for (x, z) in poly: verts.append((x, -th / 2, z))
        for (x, z) in poly: verts.append((x, th / 2, z))
        faces.append(tuple(range(o, o + n))[::-1]); mi.append(3)
        faces.append(tuple(range(o + n, o + 2 * n))); mi.append(3)
        for i in range(n):
            j = (i + 1) % n
            faces.append((o + i, o + j, o + n + j, o + n + i)); mi.append(3)
    zt = 0.02 * H
    fin([(0.8 * L, zt + 0.1 * H), (1.0 * L, zt + 0.52 * H), (0.93 * L, zt), (1.0 * L, zt - 0.52 * H), (0.8 * L, zt - 0.1 * H)], T * 0.22)
    fin([(0.3 * L, 0.44 * H), (0.4 * L, 0.66 * H), (0.56 * L, 0.36 * H)], T * 0.18)
    if not lite: fin([(0.62 * L, -0.28 * H), (0.7 * L, -0.42 * H), (0.74 * L, -0.12 * H)], T * 0.16)
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces)
    for m in (lomo, costado, panza, aleta): me.materials.append(M(m))
    for p, k in zip(me.polygons, mi): p.material_index = k
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); _fix_normals(o)
    if lite:   # un ojo, el de arriba: una pirámide de cuatro caras
        e = 0.011 * L / 0.4; cx, cy, cz = 0.085 * L, T * 0.24, 0.08 * H
        eo = mesh_obj("ojo", [(cx - e, cy, cz - e), (cx + e, cy, cz - e), (cx, cy, cz + e), (cx, cy + e * 0.9, cz)], [(0, 2, 1), (0, 1, 3), (1, 2, 3), (2, 0, 3)], "Ojo"); _fix_normals(eo)
    else:
        for sy in (-1, 1):   # el ojo
            bead(0.011 * L / 0.4, (0.085 * L, sy * T * 0.22, 0.08 * H), "Ojo", 0.9)
    return o

FRESH = ("Pez_Lomo", "Pez_Plata", "Pez_Vientre", "Pez_Aleta")
SMOKED = ("Dorado_Lomo", "Dorado", "Dorado_Vientre", "Dorado_Aleta")

def hung_meat(rnd, L):
    """Un trozo de carne rojo oscuro colgado (alrededor del origen: arriba en z = 0, de cara a −Y): grueso y
    ancho (del ancho de un pescado o más), angosto donde lo ata el hilo, más ancho a un tercio y redondeado
    abajo, un poco torcido, con el borde de grasa arriba y una veta en la cara."""
    w = rnd.uniform(0.16, 0.2); th = rnd.uniform(0.06, 0.075)
    r = [w * 0.34, w * 0.5, w * 0.47, w * 0.3]
    tube([(0, 0, 0.0), (rnd.uniform(-0.01, 0.01), 0, -L * 0.3), (rnd.uniform(-0.02, 0.02), 0, -L * 0.68), (rnd.uniform(-0.03, 0.03), 0, -L)], r,
         rnd.choice(("Carne", "Carne_Osc", "Carne_Osc")), sides=6, sy=th / w, ref=(1, 0, 0))
    box((w * 0.62, th * 0.9, 0.035), (0, 0, -0.03), "Grasa", rot=(0, rnd.uniform(-0.1, 0.1), 0))   # el borde de grasa
    box((0.016, 0.01, L * 0.32), (rnd.uniform(-0.03, 0.03), -th * 0.42, -L * rnd.uniform(0.42, 0.55)), "Grasa", rot=(0, rnd.uniform(-0.35, 0.35), 0))
    box((0.035, 0.035, 0.03), (0, 0, 0.012), "Hilo")   # el nudo

def hang_piece(rnd, sx, x, y, bar_z, yaw):
    """Una pieza colgada de su hilo: carne (sx < 0) o un pescado plateado colgado de la cola (sx > 0)."""
    if sx < 0:
        L = rnd.uniform(0.4, 0.48)
        top = bar_z - 0.08
        beam((x, y, bar_z), (x, y, top), 0.007, "Hilo", 4)
        placed(lambda: hung_meat(rnd, L), (x, y, top), yaw)
    else:
        L = rnd.uniform(0.5, 0.56)
        top = bar_z - 0.07
        beam((x, y, bar_z), (x, y, top), 0.007, "Hilo", 4)
        # colgado de la cola: la boca abajo (el +X del pescado pasa a +Z)
        placed(lambda: (fish_mesh(L, L * 0.27, L * 0.12, FRESH), box((0.035, 0.035, 0.045), (L - 0.07, 0, 0), "Hilo")), (x, y, top - L), yaw, tilt=(0.0, -math.pi / 2))

def hang_rows(rnd):
    """Lo colgado, como en los paneles 1 y 3: la vara del FRENTE, atada a los postes de adelante bajo el
    tirante (se ve entera desde la cámara del juego), con la carne en la mitad izquierda y los pescados en la
    derecha, el medio libre sobre el fogón; y dos varas cortas bajo los aleros, más atrás, con lo mismo. Cada
    pieza de su hilo, de cara hacia adelante (las mueve el aire)."""
    y, zb = AH_FRONT_Y, AH_FRONT_Z
    beam((-AH_PX - 0.12, y, zb), (AH_PX + 0.12, y, zb), 0.036, "Madera", 6)
    for x in (-AH_PX, AH_PX):   # las ataduras a los postes
        box((0.06, 0.1, 0.09), (x, y + 0.02, zb), "Soga")
    for sx in (-1, 1):
        for x in AH_FRONT_X:
            hang_piece(rnd, sx, sx * x + rnd.uniform(-0.015, 0.015), y, zb, rnd.uniform(-0.22, 0.22))
    zt = AH_POST_H   # abajo de los tirantes
    for sx in (-1, 1):
        x = sx * AH_BAR_X
        y0 = AH_HANG_Y[0] - 0.25
        beam((x, y0, AH_BAR_Z), (x, AH_PY + 0.05, AH_BAR_Z), 0.034, "Madera", 6)
        beam((x, AH_PY, zt + 0.02), (x, AH_PY, AH_BAR_Z - 0.03), 0.022, "Madera_Osc", 5)   # el colgante del tirante de atrás
        beam((x, 0.0, under_z(x) - 0.12), (x, 0.0, AH_BAR_Z), 0.008, "Soga", 4)            # la soga del cabio del medio
        beam((x, y0 + 0.05, under_z(x) - 0.05), (x, y0 + 0.05, AH_BAR_Z), 0.008, "Soga", 4)  # y la de adelante
        for y in AH_HANG_Y:
            hang_piece(rnd, sx, x, y + rnd.uniform(-0.03, 0.03), AH_BAR_Z, -sx * 0.3 + rnd.uniform(-0.2, 0.2))

# ── Lo de afuera ───────────────────────────────────────────────────────────
def barrel(x, y, r, h, rnd, lid=True):
    o = lathe([(0.0, 0.0), (r * 0.86, 0.0), (r * 0.97, h * 0.25), (r, h * 0.5), (r * 0.97, h * 0.75), (r * 0.86, h), (0.0, h)], "Barril", sides=12, name="barril")
    o.location = (x, y, 0.0)
    for zz in (0.14 * h, 0.86 * h):
        rr = r * (0.95 if zz < h / 2 else 0.95)
        cyl(rr + 0.012, 0.04, (x, y, zz), "Hierro", verts=12)
    cyl(r * 0.995 + 0.012, 0.04, (x, y, h * 0.5), "Hierro", verts=12)
    if lid:
        for k in range(3):
            box((0.05, r * 1.55, 0.012), (x - r * 0.5 + k * r * 0.5, y, h + 0.006), "Barril_Osc", rot=(0, 0, rnd.uniform(-0.05, 0.05)))

def firewood(rnd, cx, cy):
    """La leña partida apilada adelante a la derecha: cuñas a lo largo de Y (las caras cortadas al frente),
    en pirámide, y dos sueltas al pie."""
    L = 0.5; r = 0.12
    rows = (4, 3, 2)
    for j, nrow in enumerate(rows):
        for i in range(nrow):
            x = cx + (i - (nrow - 1) / 2) * 0.2 + rnd.uniform(-0.015, 0.015)
            z = 0.085 + j * 0.15
            wedge((x, cy + rnd.uniform(-0.04, 0.04), z), rnd.uniform(-0.06, 0.06), L + rnd.uniform(-0.05, 0.05), r, math.pi / 2 - 0.75 + rnd.uniform(-0.5, 0.5) + (math.pi if (i + j) % 2 else 0.0), rnd)
    wedge((cx - 0.12, cy - 0.5, 0.06), 1.35, 0.46, 0.1, 0.4, rnd)
    wedge((cx + 0.2, cy - 0.46, 0.06), 1.05, 0.42, 0.1, 2.2, rnd)

def stump_tray(rnd, x, y):
    """El tocón con la bandeja encima (adelante a la izquierda) y en ella un par de pescados ya ahumados."""
    log_round(x, y, 0.25, 0.46, rnd)
    z = 0.46
    box((0.62, 0.44, 0.025), (x, y, z + 0.0125), "Tabla_Media", rot=(0, 0, 0.15))
    def rims():
        for sy in (-1, 1): box((0.64, 0.035, 0.06), (0, sy * 0.21, 0.03), "Tabla_Osc")
        for sx in (-1, 1): box((0.035, 0.42, 0.06), (sx * 0.31, 0, 0.03), "Tabla_Osc")
    placed(rims, (x, y, z + 0.02), 0.15)
    placed(lambda: fish_pair(rnd, 0.32), (x + 0.02, y, z + 0.04), 0.15)

def ahumadero():
    rnd = random.Random(711)
    trodden(0.0, -0.45, 3.0, 2.45, rnd)
    solid(lambda: (posts(), walls(rnd), hearth(rnd)))
    post_bases(rnd)
    frame_beams(rnd)
    shingle_roof(rnd)
    top = chimney(rnd)
    hang_rows(rnd)
    chips(AH_HEARTH[0], AH_HEARTH[1] - 0.75, 0.5, 0.22, 8, rnd, ("Ceniza", "Hollin"), 0.02, 0.05)
    firewood(rnd, 2.42, -0.95)
    barrel(-2.32, 0.75, 0.29, 0.66, rnd)
    barrel(2.32, 0.4, 0.29, 0.66, rnd)
    barrel(2.42, 1.0, 0.24, 0.5, rnd, lid=False)
    stump_tray(rnd, -2.4, -1.15)
    bb = SOLID["ahumadero"]
    mesa = (AH_HEARTH[0], bb[1] - 0.13)   # 0,13 m delante del frente del sólido (el fogón y los postes de adelante)
    toca = (mesa[0], mesa[1] - 0.9)
    empty("Mesa", (mesa[0], mesa[1], 0.0))
    empty("Toca", (toca[0], toca[1], 0.0))
    empty("Humo", (0.0, AH_CHIM_Y, top))
    INFO["ahumadero"] = {"mesa": mesa, "toca": toca, "pilas": AH_PILAS}

def armazon_ahumadero():
    rnd = random.Random(711)
    trodden(0.0, -0.45, 3.0, 2.45, rnd)
    posts(); post_bases(rnd)
    frame_beams(rnd, full=False)
    hearth(rnd, fire=False)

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

def meat_bundle(rnd, L=0.46):
    """Un atado de tiras de carne ahumada a lo largo de X, centrado en el origen y apoyado en z = 0: tres
    abajo y dos encima, de largo y de tono desparejos, alguna veta clara, atado con hilo en dos lugares."""
    w, t = 0.068, 0.033
    for (i, j) in ((-1, 0), (0, 0), (1, 0), (-0.5, 1), (0.5, 1)):
        dl = rnd.uniform(-0.07, 0.02)
        mat = rnd.choice(("Ahumada", "Ahumada", "Ahumada_Osc"))
        box((L + dl, w * rnd.uniform(0.84, 0.98), t * rnd.uniform(0.85, 1.0)), (rnd.uniform(-0.025, 0.025), i * w, t / 2 + j * t * 0.95),
            mat, rot=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.03, 0.03), rnd.uniform(-0.05, 0.05)))
        if j == 1 or rnd.random() < 0.3:
            box((L * rnd.uniform(0.3, 0.5), 0.012, 0.005), (rnd.uniform(-0.08, 0.08), i * w + rnd.uniform(-0.012, 0.012), t + j * t * 0.95 + 0.002), "Ahumada_Veta", rot=(0, 0, rnd.uniform(-0.1, 0.1)))
    for xx in (-L * 0.26, L * 0.24):   # el hilo: la vuelta de arriba y las de los costados, y el nudo
        box((0.012, 2 * w + 0.012, 0.007), (xx, 0, 2 * t + 0.002), "Hilo")
        for sy in (-1, 1): box((0.012, 0.007, t + 0.004), (xx, sy * (1.5 * w + 0.004), t / 2), "Hilo")
        bead(0.012, (xx, 0.0, 2 * t + 0.008), "Hilo", 0.8)

def fish_pair(rnd, L=0.36, lite=False):
    """Dos pescados ahumados acostados de costado, uno al lado del otro y atados por la cola (las colas se
    juntan un poco), a lo largo de X (las bocas hacia −X), centrados en el origen y apoyados en z = 0."""
    H, T = L * 0.27, L * 0.13
    for sy in (-1, 1):
        yaw = -sy * 0.13
        # el pescado de costado: su alto pasa a −Y, su ancho a +Z (girado sobre X)
        placed(lambda: fish_mesh(L, H, T, SMOKED, lite=lite), (-L / 2 * math.cos(yaw), sy * (H * 0.6) - L / 2 * math.sin(yaw), T / 2), yaw, tilt=(math.pi / 2, 0.0))
    xx = L / 2 - 0.055
    box((0.011, H * 0.9, T * 1.12), (xx, 0, T / 2), "Soga")   # el hilo que ata las dos colas
    if not lite: bead(0.01, (xx, 0, T * 1.08), "Soga", 0.8)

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

def pila_carne_ahumada():
    """Los atados de tiras de carne ahumada en una bandeja de tablas ("Base"): una cama de seis atados a lo
    largo (Capa_00…02, de adelante hacia atrás), encima dos y dos (03, 04) y uno cruzado arriba (05)."""
    rnd = random.Random(731)
    for k, y in enumerate((-0.22, 0.0, 0.22)):   # el fondo de tres tablas
        box((0.98, 0.21, 0.025), (0.0, y, 0.0125), ("Tabla_Media", "Tabla", "Tabla_Media")[k])
    for sy in (-1, 1): box((1.02, 0.04, 0.06), (0.0, sy * 0.33, 0.03), "Tabla_Osc")
    for sx in (-1, 1):
        box((0.04, 0.7, 0.06), (sx * 0.49, 0.0, 0.03), "Tabla_Osc")
        box((0.05, 0.22, 0.04), (sx * 0.53, 0.0, 0.05), "Tabla_Osc")   # las agarraderas
    plan = [[(-0.235, -0.205, 0.0), (0.235, -0.205, math.pi)], [(-0.235, 0.0, math.pi), (0.235, 0.0, 0.0)], [(-0.235, 0.205, 0.0), (0.235, 0.205, math.pi)],
            [(-0.22, -0.1, 0.05), (-0.23, 0.11, math.pi)], [(0.22, -0.1, math.pi), (0.23, 0.11, 0.05)],
            [(0.0, 0.0, math.pi / 2 + 0.1)]]
    stack(rnd, plan, meat_bundle, 0.46, 0.08, 0.066, 0.025)

def pila_pescado_ahumado():
    """Los pescados ahumados atados de a dos por la cola, sobre un enrejado de tablitas ("Base"): una cama
    de seis pares (Capa_00…02, de adelante hacia atrás, las bocas hacia afuera y las colas al medio),
    encima uno y uno (03, 04) y uno cruzado arriba (05). Con los pescados livianos (~1.700 triángulos, como
    pila_pan)."""
    rnd = random.Random(741)
    for sx in (-1, 1): box((0.07, 0.74, 0.05), (sx * 0.34, 0.0, 0.025), "Tabla_Osc")
    for k in range(5): box((0.94, 0.11, 0.022), (0.0, -0.28 + k * 0.14, 0.061), "Tabla_Media" if k % 2 else "Tabla")
    L = 0.4
    plan = [[(-0.22, -0.22, 0.0), (0.22, -0.22, math.pi)], [(-0.22, 0.0, 0.0), (0.22, 0.0, math.pi)], [(-0.22, 0.22, 0.0), (0.22, 0.22, math.pi)],
            [(-0.2, 0.0, 0.0)], [(0.2, 0.0, math.pi)],
            [(0.0, 0.0, math.pi / 2 + 0.12)]]
    stack(rnd, plan, lambda r, l: fish_pair(r, l, lite=True), L, 0.085, L * 0.13 + 0.004, 0.072)

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"ahumadero": ahumadero, "armazon_ahumadero": armazon_ahumadero,
          "pila_carne_ahumada": pila_carne_ahumada, "pila_pescado_ahumado": pila_pescado_ahumado}
KEEP = ("Capa_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base"). Los vacíos ("Mesa", "Toca", "Humo") quedan como están."""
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
    print("AHUMADERO", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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
        shoot(os.path.join(SHOTS, "ahumadero_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.7), res=(1600, 700), margin=0.6)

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
