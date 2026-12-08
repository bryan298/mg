# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el gallinero (docs/referencias/animales/gallinero_1.jpg: paneles Chicken coop, Construction
#  stages, The keeper at work, Winter y Goods). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_gallinero.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                    (todas, con fotos)
#    … -- assets/buildings/salmar render pila_huevos        (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_gallinero_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca, Comedero, Puerta, patio y la pila) quedan en <fotos>/medidas.json.
#
#  - gallinero:          un corral de animales, NO una casa: el gallinero chico de zarzo (varas tejidas entre
#                        estacas) sobre zancos cortos (el piso a la cintura), con el techo de tejuelas oscuras
#                        a dos aguas (la cumbrera de izquierda a derecha, los hastiales a los costados); el
#                        frente abierto con los dos nidales de paja a la izquierda y la puertita a la derecha,
#                        de donde baja la rampa con sus travesaños; alrededor, el patio de tierra (4,5 × 3,5 m)
#                        cercado con zarzo bajo entre postes redondos, con la portera abierta adelante a la
#                        derecha, el comedero de tablas con el grano atrás a la derecha y el bebedero chato
#                        adelante. SIN gallinas: el juego pone las animadas (assets/animals/gallina.glb).
#                        "Mesa": delante de los nidales (adonde mira el que junta los huevos); "Toca": 0,7 m
#                        más adelante, donde se para; "Comedero": el medio del comedero (donde se echa el
#                        grano); "Puerta": el hueco de la portera.
#  - armazon_gallinero:  la etapa del medio del panel 2: los zancos y el bastidor del piso, el zarzo de las
#                        paredes a medio tejer y los nidales sin paja, sin techo; los postes del cerco con
#                        algo de zarzo atrás y a la izquierda.
#  - pila_huevos:        canastos forrados de paja con huevos marrones y crema sobre un tablado ("Base");
#                        Capa_00 … 05, cada una apoyada en las de abajo.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot), el origen en el suelo en el
#  medio del patio. No depende de ningún otro script: los ayudantes están copiados de salmar_ahumadero.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_gallinero_render")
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

# Los colores del gallinero (además de los del ahumadero): la paja, los huevos, el grano, el agua, los canastos
PALETTE.update({
    "Paja": (0.86, 0.72, 0.40), "Paja_Osc": (0.72, 0.57, 0.28), "Paja_Clara": (0.93, 0.82, 0.52),
    "Huevo_Marron": (0.74, 0.50, 0.33), "Huevo_Crema": (0.93, 0.85, 0.70), "Huevo_Claro": (0.84, 0.68, 0.50),
    "Grano": (0.88, 0.70, 0.27), "Grano_Osc": (0.74, 0.55, 0.18),
    "Agua": (0.42, 0.62, 0.74), "Barro": (0.56, 0.42, 0.30),
    "Cesta": (0.60, 0.43, 0.24), "Cesta_Osc": (0.46, 0.31, 0.17),
    "Tierra_Patio": (0.66, 0.53, 0.36), "Tierra_Patio_Osc": (0.56, 0.44, 0.29),
})
# el zarzo, un poco más oscuro que el del ahumadero (el cerco de la referencia es pardo)
PALETTE.update({"Zarzo": (0.50, 0.37, 0.22), "Zarzo_Osc": (0.39, 0.28, 0.16), "Zarzo_Claro": (0.59, 0.45, 0.28), "Estaca": (0.38, 0.26, 0.15)})
# las tejuelas del gallinero: gris pardo oscuro, como en la referencia (más oscuras que las del ahumadero)
PALETTE.update({"Tejuela": (0.30, 0.25, 0.21), "Tejuela_Osc": (0.23, 0.19, 0.16), "Tejuela_Clara": (0.37, 0.31, 0.26),
                "Tejuela_Gris": (0.34, 0.31, 0.28), "Tejuela_Base": (0.14, 0.11, 0.09)})
FINISH.update({"Agua": (0.15, 0.0), "Huevo_Crema": (0.7, 0.0), "Huevo_Marron": (0.7, 0.0)})

def wattle_wall(acc, P0, P1, rnd, h=0.8, spacing=0.3, row=0.06, out=(0, -1, 0), stake_mat="Estaca", tops=True):
    """Un tramo de zarzo de P0 a P1 (P0 y P1 a la altura del pie): estacas paradas y varas que pasan una por
    delante y otra por detrás de cada estaca, de hilera en hilera al revés; arriba, una vara más gruesa que
    remata (con `tops`). En las puntas no pone estaca: ahí van los postes. (De salmar_ahumadero.py.)"""
    P0, P1 = Vector(P0), Vector(P1)
    L = (P1 - P0).length; t = (P1 - P0).normalized(); nrm = Vector(out)
    ns = max(2, round(L / spacing)); step = L / ns
    stakes = [P0 + t * (step * i) for i in range(ns + 1)]
    for i, s in enumerate(stakes):
        if i in (0, ns): continue
        hh = h + rnd.uniform(0.03, 0.09)
        acc.board(stake_mat, s, s + Vector((rnd.uniform(-0.01, 0.01), 0, hh)), nrm, 0.04, 0.04)
    nr = max(2, int((h - 0.08) / row) + 1)
    for k in range(nr):
        z = 0.05 + k * (h - 0.08) / (nr - 1) + rnd.uniform(-0.004, 0.004)
        mat = rnd.choice(("Zarzo", "Zarzo", "Zarzo_Osc", "Zarzo_Claro"))
        pts = []
        for i, s in enumerate(stakes):
            side = 1 if (i + k) % 2 else -1
            pts.append(s + nrm * (side * 0.022) + Vector((0, 0, z + rnd.uniform(-0.006, 0.006))))
        for a, b in zip(pts, pts[1:]):
            acc.board(mat, a, b, (0, 0, 1), 0.03 + rnd.uniform(0, 0.008), 0.05, caps=False)
    if tops:
        for a, b in zip(stakes, stakes[1:]):
            acc.board("Zarzo_Osc", a + Vector((0, 0, h - 0.02)), b + Vector((0, 0, h - 0.02)), (0, 0, 1), 0.05, 0.05)

def shingle_roof(rnd, WH, L, ztop, pitch=34, eave=0.24, course=0.2, deck=0.04):
    """El techo de tejuelas a dos aguas armado alrededor del origen con la cumbrera a lo largo de Y (de −L/2 a
    L/2, con el alero de los hastiales ya incluido): `WH` es el medio ancho hasta la cara de afuera de las
    soleras, `ztop` donde apoya. La base oscura, las tejuelas en hiladas trabadas con la punta de abajo
    levantada, el lomo de la cumbrera y las tablas de los hastiales. (De salmar_ahumadero.py.)"""
    p = math.radians(pitch); tp = math.tan(p)
    Z0 = ztop + deck + WH * tp
    run = (WH + eave) / math.cos(p)
    y0, y1 = -L / 2, L / 2
    acc = Acc()
    tones = ("Tejuela",) * 5 + ("Tejuela_Osc",) * 4 + ("Tejuela_Clara", "Tejuela_Gris")
    for sgn in (-1, 1):
        u = Vector((sgn * math.cos(p), 0, -math.sin(p))); n = Vector((sgn * math.sin(p), 0, math.cos(p))); v = Vector((0, 1, 0))
        A = Vector((0, 0, Z0))
        acc.board("Tejuela_Base", A - n * (deck / 2), A + u * run - n * (deck / 2), n, L + 0.02, deck)
        nc = max(2, round(run / course)); cl = run / nc
        for k in range(nc):
            t0 = max(0.0, k * cl - 0.06); t1 = (k + 1) * cl + (0.03 if k == nc - 1 else 0.0)
            yy = y0 - rnd.uniform(0.0, 0.08) if k % 2 else y0 + rnd.uniform(0.0, 0.03)
            while yy < y1 - 0.05:
                w = min(rnd.uniform(0.15, 0.21), y1 + 0.03 - yy)
                if w < 0.07: break
                c = yy + w / 2
                dl = rnd.uniform(-0.04, 0.03); sk = rnd.uniform(-0.02, 0.02)
                P0 = A + v * c + u * t0 + n * 0.006
                P1 = A + v * (c + sk) + u * (t1 + dl) + n * 0.045
                acc.board(rnd.choice(tones), P0, P1, n, w - 0.014, 0.022)
                yy += w
    acc.board("Viga_Osc", (0, y0 - 0.04, Z0 + 0.03), (0, y1 + 0.04, Z0 + 0.03), (1, 0, 1), 0.14, 0.14)
    for y in (y0 - 0.01, y1 + 0.01):   # las tablas de los hastiales, bajo el canto de las tejuelas
        for sgn in (-1, 1):
            nrm = Vector((sgn * math.sin(p), 0, math.cos(p)))
            xa = WH + eave - 0.02
            a = Vector((sgn * xa, y, Z0 - deck - xa * tp)) - nrm * 0.06
            b = Vector((0, y, Z0 - deck)) - nrm * 0.06
            acc.board("Viga_Osc", a, b, (0, 1, 0), 0.12, 0.045)
    acc.build("tejuelas")
    return Z0

# ═══════════════════════════════════════════════════════════════════════════
#  El gallinero
# ═══════════════════════════════════════════════════════════════════════════
FX, FY = 2.25, 1.75               # el cerco: medio ancho y medio fondo, al eje (4,5 × 3,5 m)
GATE = (0.85, 1.65)               # el hueco de la portera en el cerco de adelante (x)
CX0, CX1 = -1.70, -0.10           # el gallinero (el cuerpo de zarzo): de izquierda a derecha...
CY0, CY1 = 0.10, 1.20             # ...y de adelante hacia atrás (atrás a la izquierda del patio, como en la referencia)
CCX, CCY = (CX0 + CX1) / 2, (CY0 + CY1) / 2
FL = 0.72                         # el piso: a la cintura (los zancos)
WALL = 0.82                       # el alto de las paredes sobre el piso
CPOST = 0.11                      # la escuadría de los postes de las esquinas (los zancos siguen hasta arriba)
NEST_X = (-1.62, -0.66)           # los dos nidales, a la izquierda del frente
NEST_D, NEST_H = 0.42, 0.34       # su fondo y su alto
DOOR_X = -0.37                    # la puertita (a la derecha del frente), de donde baja la rampa
RAMP_LEN = 1.05                   # lo que avanza la rampa hacia adelante
TROUGH = (1.30, 0.95)             # el comedero (centro), a lo largo de X
DISH = (0.20, -1.12)              # el bebedero
PILE = (2.62, -2.38, 1.1, 0.8)    # la pila de huevos: afuera, adelante a la derecha de la portera

def stilts():
    """Los cuatro postes de las esquinas: zancos y esquinas de la pared en una pieza, como en la referencia."""
    for x in (CX0 + CPOST / 2, CX1 - CPOST / 2):
        for y in (CY0 + CPOST / 2, CY1 - CPOST / 2):
            obox((x, y, 0.0), (x, y, FL + WALL), (0, 1, 0), CPOST, CPOST, "Viga")
    # el poste del medio del frente (entre los nidales y la puertita)
    obox((NEST_X[1] + 0.06, CY0 + 0.05, FL), (NEST_X[1] + 0.06, CY0 + 0.05, FL + WALL), (0, 1, 0), 0.08, 0.08, "Viga_Osc")

def floor_frame(full=True):
    """Las soleras del piso (a lo largo de X, sobre los zancos), las riostras de los zancos y el piso de
    tablas (con `full` en False, solo algunas tablas: el armazón)."""
    zb = FL - 0.1
    for y in (CY0 + CPOST / 2, CY1 - CPOST / 2):
        obox((CX0 - 0.06, y, zb), (CX1 + 0.06, y, zb), (0, 0, 1), 0.1, 0.1, "Viga_Osc")
    for x in (CX0 + CPOST / 2, CX1 - CPOST / 2):
        obox((x, CY0 - 0.02, zb + 0.005), (x, CY1 + 0.02, zb + 0.005), (0, 0, 1), 0.09, 0.09, "Viga_Osc")
        obox((x, CY0 + 0.1, 0.12), (x, CY1 - 0.1, zb - 0.05), (1, 0, 0), 0.06, 0.06, "Viga_Osc")   # la cruz de los zancos
    n = 7
    for k in range(n):
        if not full and k % 2: continue
        y = CY0 + 0.04 + (k + 0.5) * (CY1 - CY0 - 0.08) / n
        obox((CX0 + 0.02, y, FL - 0.02), (CX1 - 0.02, y, FL - 0.02), (0, 0, 1), (CY1 - CY0 - 0.08) / n - 0.012, 0.035,
             ("Tabla", "Tabla_Media", "Tabla_Osc")[k % 3])

def coop_walls(rnd, h=WALL, partial=False):
    """El zarzo de atrás y de los dos costados, y el dintel del frente; los hastiales de tablas paradas."""
    acc = Acc()
    e = CPOST / 2
    z = FL
    wattle_wall(acc, (CX0, CY0 + e, z), (CX0, CY1 - e, z), rnd, h=h, out=(-1, 0, 0))
    wattle_wall(acc, (CX0 + e, CY1, z), (CX1 - e, CY1, z), rnd, h=h, out=(0, 1, 0))
    if not partial:
        wattle_wall(acc, (CX1, CY0 + e, z), (CX1, CY1 - e, z), rnd, h=h, out=(1, 0, 0))
    acc.build("zarzo")
    if partial: return
    zt = FL + WALL + 0.05
    for y in (CY0 + 0.02, CY1 - 0.02):   # las soleras de arriba (donde apoya el techo)
        obox((CX0 - 0.03, y, zt), (CX1 + 0.03, y, zt), (0, 0, 1), 0.1, 0.1, "Viga_Osc")
    for x in (CX0 + 0.02, CX1 - 0.02):
        obox((x, CY0, zt), (x, CY1, zt), (0, 0, 1), 0.09, 0.1, "Viga_Osc")

def gables(rnd, z_ridge):
    """Los hastiales (a los costados): tablas paradas del alto que les da el techo."""
    p = math.radians(34); tp = math.tan(p)
    zt = FL + WALL + 0.1
    hw = (CY1 - CY0) / 2 + 0.03
    for x in (CX0 + 0.02, CX1 - 0.02):
        nb = 7
        for k in range(nb):
            y = CY0 - 0.03 + (k + 0.5) * (2 * hw) / nb
            top = z_ridge - 0.06 - abs(y - CCY) * tp
            if top - zt < 0.04: continue
            obox((x, y, zt - 0.02), (x, y, top), (1, 0, 0), 2 * hw / nb - 0.012, 0.03, ("Tabla_Media", "Tabla_Osc")[k % 2])

def nests(rnd, straw=True):
    """Los dos nidales del frente: un cajón de tablas partido en dos, con el labio bajo adelante (se ve la paja)
    y un estante arriba; adentro la paja con algún huevo."""
    x0, x1 = NEST_X
    y0, y1 = CY0 - 0.1, CY0 - 0.1 + NEST_D
    z0 = FL
    xs = (x0, (x0 + x1) / 2, x1)
    for x in xs:   # los lados y el divisor
        obox((x, y0, z0 + NEST_H / 2), (x, y1, z0 + NEST_H / 2), (1, 0, 0), NEST_H, 0.035, "Tabla_Osc")
    obox((x0 - 0.02, (y0 + y1) / 2, z0 + NEST_H + 0.015), (x1 + 0.02, (y0 + y1) / 2, z0 + NEST_H + 0.015), (0, 0, 1), NEST_D + 0.04, 0.03, "Tabla")   # el estante
    obox((x0, y0 + 0.015, z0 + 0.06), (x1, y0 + 0.015, z0 + 0.06), (0, 1, 0), 0.12, 0.03, "Tabla_Media")   # el labio
    obox((x0, (y0 + y1) / 2, z0 - 0.02), (x1, (y0 + y1) / 2, z0 - 0.02), (0, 0, 1), NEST_D, 0.04, "Tabla_Osc")   # el fondo (sobresale del piso)
    # el puntal que sostiene lo que sobresale de los nidales
    for x in (x0 + 0.05, x1 - 0.05):
        obox((x, y0 + 0.06, z0 - 0.04), (x, CY0 + 0.05, z0 - 0.3), (1, 0, 0), 0.05, 0.05, "Viga_Osc")
    if straw: nest_straw(rnd)

def nest_straw(rnd):
    """La paja de los nidales (con las pajas que asoman por el labio) y unos huevos. Va aparte del sólido:
    las pajas sueltas que salen adelante no son el gallinero."""
    x0, x1 = NEST_X
    y0, y1 = CY0 - 0.1, CY0 - 0.1 + NEST_D
    z0 = FL
    xs = (x0, (x0 + x1) / 2, x1)
    acc = Acc()
    for i in range(2):
        cx = (xs[i] + xs[i + 1]) / 2; w = (x1 - x0) / 2 - 0.05
        # la cama de paja: un montón chato y desparejo
        acc.board("Paja", (cx - w / 2, (y0 + y1) / 2, z0 + 0.06), (cx + w / 2, (y0 + y1) / 2, z0 + 0.06), (0, 0, 1), NEST_D - 0.06, 0.1)
        for k in range(14):   # las pajas sueltas que asoman por el labio y por arriba
            a = rnd.uniform(-w / 2, w / 2)
            P0 = Vector((cx + a, y0 + rnd.uniform(0.03, 0.2), z0 + rnd.uniform(0.09, 0.13)))
            d = Vector((rnd.uniform(-0.12, 0.12), rnd.uniform(-0.2, -0.05), rnd.uniform(-0.03, 0.06)))
            acc.board(rnd.choice(("Paja", "Paja_Clara", "Paja_Osc")), P0, P0 + d, (0, 0, 1), 0.014, 0.006)
    acc.build("paja")
    for (ex, ey, m) in ((-1.36, CY0 + 0.05, "Huevo_Marron"), (-1.26, CY0 + 0.1, "Huevo_Crema"), (-0.88, CY0 + 0.06, "Huevo_Marron")):
        placed(lambda m=m: egg(m, 1.15), (ex, ey, FL + 0.12), up=(rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.4))

def ramp(rnd):
    """La rampa de tablas con travesaños, de la puertita al suelo, hacia adelante."""
    top = Vector((DOOR_X, CY0 - 0.02, FL - 0.02)); bot = Vector((DOOR_X + 0.08, CY0 - RAMP_LEN, 0.03))
    t = (bot - top).normalized(); side = Vector((0, 0, 1)).cross(t).normalized(); n = t.cross(side).normalized()
    if n.z < 0: n = -n
    obox(top, bot, n, 0.36, 0.03, "Tabla_Media")
    for s in (-1, 1):
        obox(top + side * s * 0.17 - n * 0.03, bot + side * s * 0.17 - n * 0.03, n, 0.04, 0.06, "Tabla_Osc")
    L = (bot - top).length; k = 0.12
    while k < L - 0.05:
        c = top + t * k + n * 0.025
        obox(c - side * 0.17, c + side * 0.17, n, 0.035, 0.025, "Viga_Osc")
        k += 0.15
    # la puertita: el marco oscuro
    obox((DOOR_X - 0.2, CY0 - 0.01, FL + 0.48), (DOOR_X + 0.2, CY0 - 0.01, FL + 0.48), (0, 1, 0), 0.06, 0.04, "Viga_Osc")

def fence_runs():
    """Los tramos del cerco (de poste a poste): adelante (con el hueco de la portera), a la derecha, atrás y a
    la izquierda. Devuelve [(P0, P1, afuera)] y los postes."""
    runs = [((-FX, -FY), (GATE[0], -FY), (0, -1)), ((GATE[1], -FY), (FX, -FY), (0, -1)),
            ((FX, -FY), (FX, FY), (1, 0)), ((FX, FY), (-FX, FY), (0, 1)), ((-FX, FY), (-FX, -FY), (-1, 0))]
    segs, posts = [], []
    for (a, b, out) in runs:
        a, b = Vector((*a, 0)), Vector((*b, 0)); L = (b - a).length
        n = max(1, math.ceil(L / 1.15))
        pts = [a + (b - a) * (i / n) for i in range(n + 1)]
        for p, q in zip(pts, pts[1:]): segs.append((p, q, (out[0], out[1], 0)))
        for p in pts:
            if not any((p - o).length < 0.01 for o in posts): posts.append(p)
    return segs, posts

def fence(rnd, partial=False):
    segs, posts = fence_runs()
    for p in posts:
        gate = abs(p.y + FY) < 0.01 and min(abs(p.x - GATE[0]), abs(p.x - GATE[1])) < 0.01
        h = (1.08 if gate else 0.95) + rnd.uniform(-0.04, 0.04)
        cyl(0.065 if gate else 0.052, h, (p.x, p.y, h / 2), rnd.choice(("Corteza", "Corteza_Osc")), verts=7)
        cyl((0.065 if gate else 0.052) * 0.85, 0.012, (p.x, p.y, h + 0.006), "Tronco_Corte", verts=7)
    acc = Acc()
    for (p, q, out) in segs:
        if partial:
            # el armazón: zarzo bajo atrás y en la mitad de la izquierda, nada adelante ni a la derecha
            if out == (0, 1, 0): wattle_wall(acc, p, q, rnd, h=0.42, spacing=0.4, row=0.1, out=out, tops=False)
            elif out == (-1, 0, 0) and p.y > 0: wattle_wall(acc, p, q, rnd, h=0.3, spacing=0.4, row=0.1, out=out, tops=False)
            else:
                # solo las estacas clavadas
                L = (q - p).length; ns = max(2, round(L / 0.4))
                for i in range(1, ns):
                    s = p + (q - p) * (i / ns); acc.board("Estaca", s, s + Vector((0, 0, 0.55 + rnd.uniform(0, 0.15))), out, 0.04, 0.04)
            continue
        wattle_wall(acc, p, q, rnd, h=0.74, spacing=0.33, row=0.062, out=out)
    acc.build("cerco")

def gate_leaf(rnd):
    """La portera de varas, abierta hacia adentro, colgada del poste de la derecha."""
    hinge = Vector((GATE[1] - 0.06, -FY + 0.04, 0.0))
    d = Vector((math.cos(math.radians(80)), math.sin(math.radians(80)), 0))   # hacia adentro y un poco a la derecha
    w = GATE[1] - GATE[0] - 0.12
    nrm = Vector((0, 0, 1)).cross(d).normalized()
    for z in (0.14, 0.44, 0.74):
        obox(hinge + Vector((0, 0, z)), hinge + d * w + Vector((0, 0, z)), (0, 0, 1), 0.05, 0.04, "Viga")
    for k in range(5):
        p = hinge + d * (0.03 + k * (w - 0.06) / 4)
        obox(p + Vector((0, 0, 0.08)), p + Vector((0, 0, 0.84)), nrm, 0.045, 0.035, "Estaca")
    obox(hinge + Vector((0, 0, 0.16)), hinge + d * w + Vector((0, 0, 0.72)), nrm, 0.05, 0.035, "Viga_Osc")   # la diagonal

def trough(rnd):
    """El comedero: un cajón largo y abierto de tablas sobre dos caballetes, lleno de grano hasta cerca del
    borde (se ve desde la cámara del juego), y algo derramado adelante."""
    x, y = TROUGH; L = 1.0; zb = 0.14; h = 0.17; w = 0.3
    for s in (-1, 1):   # los costados largos, un poco abiertos
        obox((x - L / 2, y + s * (w / 2 - 0.015), zb + h / 2), (x + L / 2, y + s * (w / 2 - 0.015), zb + h / 2), (0, s, 0), h, 0.03, "Tabla_Media")
    obox((x - L / 2, y, zb + 0.015), (x + L / 2, y, zb + 0.015), (0, 0, 1), w, 0.03, "Tabla_Osc")   # el fondo
    for sx in (-1, 1):   # las cabeceras, que asoman, y los caballetes
        obox((x + sx * (L / 2 + 0.015), y, zb - 0.02), (x + sx * (L / 2 + 0.015), y, zb + h + 0.03), (1, 0, 0), w + 0.08, 0.035, "Tabla_Osc")
        for sy in (-1, 1):
            obox((x + sx * (L / 2 - 0.1), y + sy * 0.17, 0.0), (x + sx * (L / 2 - 0.1), y + sy * 0.05, zb + 0.01), (1, 0, 0), 0.05, 0.05, "Viga_Osc")
    box((L - 0.03, w - 0.07, 0.05), (x, y, zb + h - 0.045), "Grano")
    for k in range(9):
        bead(rnd.uniform(0.025, 0.04), (x + rnd.uniform(-L / 2 + 0.08, L / 2 - 0.08), y + rnd.uniform(-0.08, 0.08), zb + h - 0.02), rnd.choice(("Grano", "Grano_Osc")), 0.5)
    chips(x, y - 0.38, 0.55, 0.14, 12, rnd, ("Grano", "Grano_Osc"), 0.012, 0.022)

def water_dish(rnd):
    """El bebedero: un plato chato de barro con el agua."""
    x, y = DISH
    o = lathe([(0.0, 0.0), (0.17, 0.0), (0.22, 0.07), (0.2, 0.08), (0.16, 0.025), (0.0, 0.025)], "Barro", sides=12, name="plato")
    o.location = (x, y, 0.0)
    cyl(0.185, 0.01, (x, y, 0.058), "Agua", verts=12)

def egg(mat, s=1.0):
    """Un huevo facetado (un torno de 6 caras), parado sobre su punta gorda en el origen."""
    r, h = 0.024 * s, 0.062 * s
    return lathe([(0.0, 0.0), (r * 0.72, h * 0.06), (r, h * 0.36), (r * 0.82, h * 0.72), (0.0, h)], mat, sides=6, name="huevo")

def gallinero():
    rnd = random.Random(811)
    trodden(0.0, -0.02, FX + 0.08, FY + 0.06, rnd, "Tierra_Patio", n=22)
    trodden(1.25, -2.0, 0.6, 0.36, rnd, "Tierra_Patio_Osc", n=12)   # el pisoteado de la portera
    trodden(-0.9, -0.15, 0.9, 0.5, rnd, "Tierra_Patio_Osc", n=12)    # bajo los nidales y la rampa
    solid(lambda: (stilts(), floor_frame(), coop_walls(rnd), nests(rnd, straw=False)))
    nest_straw(rnd)
    zr = placed(lambda: shingle_roof(rnd, (CY1 - CY0) / 2 + 0.05, (CX1 - CX0) + 0.5, FL + WALL + 0.1), (CCX, CCY, 0.0), yaw=math.pi / 2)
    gables(rnd, zr)
    ramp(rnd)
    fence(rnd)
    gate_leaf(rnd)
    trough(rnd)
    water_dish(rnd)
    # la paja suelta bajo el gallinero y delante de los nidales
    acc = Acc()
    for k in range(16):
        P0 = Vector((rnd.uniform(CX0, CX1), rnd.uniform(CY0 - 0.5, CY1), 0.015))
        d = Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), 0.0))
        acc.board(rnd.choice(("Paja", "Paja_Osc")), P0, P0 + d, (0, 0, 1), 0.016, 0.006)
    acc.build("paja_suelta")
    bb = SOLID["gallinero"]
    mesa = ((NEST_X[0] + NEST_X[1]) / 2, bb[1] - 0.15)
    toca = (mesa[0], mesa[1] - 0.7)
    empty("Mesa", (mesa[0], mesa[1], 0.0))
    empty("Toca", (toca[0], toca[1], 0.0))
    empty("Comedero", (TROUGH[0], TROUGH[1], 0.0))
    empty("Puerta", ((GATE[0] + GATE[1]) / 2, -FY, 0.0))
    m = 0.25
    INFO["gallinero"] = {"mesa": mesa, "toca": toca, "comedero": TROUGH, "puerta": ((GATE[0] + GATE[1]) / 2, -FY),
                         "patio": (-FX + m, -FY + m, FX - m, FY - m), "pilas": {"huevos": PILE}}

def armazon_gallinero():
    rnd = random.Random(811)
    trodden(0.0, -0.05, FX + 0.25, FY + 0.22, rnd, "Tierra_Patio", n=22)
    stilts()
    floor_frame(full=False)
    coop_walls(rnd, h=0.46, partial=True)
    nests(rnd, straw=False)
    fence(rnd, partial=True)
    for k in range(4):   # varas para el zarzo, tiradas en el suelo
        y = -1.0 + k * 0.08
        beam((0.2, y, 0.03), (1.6, y + rnd.uniform(-0.1, 0.1), 0.03), 0.018, rnd.choice(("Zarzo", "Zarzo_Osc")), verts=5)

# ═══════════════════════════════════════════════════════════════════════════
#  La pila de huevos (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
BASKET_R, BASKET_H = 0.2, 0.1

def basket(rnd, nmin=7, nmax=9):
    """Un canasto chato de mimbre con el borde trenzado, forrado de paja, lleno de huevos marrones y crema.
    Centrado en el origen, apoyado en z = 0; devuelve su alto."""
    r, h = BASKET_R, BASKET_H
    lathe([(0.0, 0.0), (r * 0.74, 0.0), (r * 0.96, h * 0.55), (r, h), (r * 0.9, h), (r * 0.7, 0.03), (0.0, 0.03)], "Cesta", sides=10, name="canasto")
    lathe([(r * 0.95, h * 0.5), (r * 1.0, h * 0.56), (r * 0.98, h * 0.62)], "Cesta_Osc", sides=10, name="faja")
    tube([(math.cos(a) * r * 0.97, math.sin(a) * r * 0.97, h) for a in [k * math.tau / 10 for k in range(11)]], 0.018, "Cesta_Osc", sides=4, name="borde")
    acc = Acc()
    acc.add("Paja", [(math.cos(a) * r * 0.9, math.sin(a) * r * 0.9, h * 0.7) for a in [k * math.tau / 9 for k in range(9)]] + [(0, 0, h * 0.74)],
            [(k, (k + 1) % 9, 9) for k in range(9)])
    for k in range(10):   # las pajas que asoman por el borde
        a = rnd.uniform(0, math.tau)
        P0 = Vector((math.cos(a) * r * 0.75, math.sin(a) * r * 0.75, h * 0.8))
        P1 = Vector((math.cos(a + rnd.uniform(-0.3, 0.3)) * r * 1.25, math.sin(a + rnd.uniform(-0.3, 0.3)) * r * 1.25, h + rnd.uniform(0.0, 0.05)))
        acc.board(rnd.choice(("Paja", "Paja_Clara", "Paja_Osc")), P0, P1, (0, 0, 1), 0.013, 0.005)
    acc.build("paja")
    # los huevos, grandes y amontonados (se tienen que leer desde la cámara del juego): un anillo acostado
    # sobre la paja y dos en el medio, más arriba
    n = rnd.randint(nmin, nmax)
    ring = [(math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, h * 0.62) for a in [k * math.tau / n + rnd.uniform(-0.1, 0.1) for k in range(n)]]
    mid = [(rnd.uniform(-0.02, 0.02), rnd.uniform(-0.02, 0.02), h * 0.62 + 0.045)]
    for (x, y, z) in ring + mid:
        m = rnd.choice(("Huevo_Marron", "Huevo_Marron", "Huevo_Crema", "Huevo_Claro"))
        lean = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(0.25, 0.6)))
        placed(lambda m=m: egg(m, rnd.uniform(1.4, 1.55)), (x, y, z), up=lean)
    return h

def pila_huevos():
    """Los canastos de huevos sobre un tablado ("Base"): cuatro abajo (Capa_00…03), uno encima entre los dos
    de la izquierda (04) y otro entre los dos de la derecha (05), cada uno sobre una cama de paja."""
    rnd = random.Random(821)
    for k, y in enumerate((-0.25, 0.0, 0.25)):   # el tablado: tres tablas sobre dos listones
        box((1.0, 0.23, 0.025), (0.0, y, 0.055), ("Tabla_Media", "Tabla", "Tabla_Media")[k])
    for sx in (-1, 1): box((0.07, 0.72, 0.042), (sx * 0.38, 0.0, 0.021), "Tabla_Osc")
    acc = Acc()
    for k in range(12):   # la paja suelta sobre el tablado
        P0 = Vector((rnd.uniform(-0.48, 0.48), rnd.uniform(-0.36, 0.36), 0.07))
        d = Vector((rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), 0.0))
        acc.board(rnd.choice(("Paja", "Paja_Osc", "Paja_Clara")), P0, P0 + d, (0, 0, 1), 0.016, 0.006)
    acc.build("paja")
    floor = 0.068
    heap = Heap(floor)
    plan = [(-0.25, -0.17), (0.25, -0.17), (-0.25, 0.19), (0.25, 0.19), (-0.25, 0.01), (0.25, 0.01)]
    for k, (x, y) in enumerate(plan):
        def layer(x=x, y=y, k=k):
            x += rnd.uniform(-0.01, 0.01); y += rnd.uniform(-0.01, 0.01)
            z = heap.put([(x, y, BASKET_R * 0.95)], BASKET_H + 0.04)
            if k >= 4:   # la cama de paja entre los canastos de abajo y el de arriba
                z += 0.035
                acc2 = Acc()
                acc2.add("Paja_Osc", [(x + math.cos(a) * 0.17, y + math.sin(a) * 0.2, z - 0.035) for a in [j * math.tau / 8 for j in range(8)]] + [(x, y, z - 0.005)],
                         [(j, (j + 1) % 8, 8) for j in range(8)])
                acc2.build("paja")
            placed(lambda: basket(rnd, 5, 6), (x, y, z), rnd.uniform(0, math.tau))
        named("Capa_%02d" % k, layer)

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

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"gallinero": gallinero, "armazon_gallinero": armazon_gallinero, "pila_huevos": pila_huevos}
KEEP = ("Capa_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base"). Los vacíos ("Mesa", "Toca", "Comedero", "Puerta") quedan como están."""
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
    print("GALLINERO", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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


def hens(positions):
    """Para las fotos nada más (no van en el glb): gallinas de assets/animals/gallina.glb, teñidas."""
    path = os.path.join(HERE, "..", "..", "assets", "animals")
    if not os.path.exists(os.path.join(path, "gallina.glb")): return []
    out = []
    for (x, y, yaw, col) in positions:
        new = load("gallina", folder=path)
        for o in new:
            if o.parent is None:
                o.location = (x, y, 0.0); o.rotation_mode = "XYZ"; o.rotation_euler = (o.rotation_euler.x, o.rotation_euler.y, yaw)
            if o.type == "MESH":
                for sl in o.material_slots:
                    if sl.material and sl.material.name.startswith("Pluma"):
                        mt = sl.material.copy(); sl.material = mt
                        mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in col], 1)
        out += new
    bpy.context.view_layer.update()
    return out

HEN_COLS = [(0.62, 0.33, 0.14), (0.92, 0.90, 0.86), (0.25, 0.24, 0.24), (0.62, 0.33, 0.14), (0.92, 0.90, 0.86)]

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name)
    report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if name.startswith("pila_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), lens=60, res=(800, 600), margin=1.0)
        lo, hi = bbox(meshes); w = (hi.x - lo.x) * 1.5
        extra = []
        for j, k in enumerate((1, 4)):
            new = load(name, offset=(-(2 - j) * w, 0, 0))
            for o in new:
                if o.name.startswith("Capa_") and int(o.name[5:7]) >= k: o.hide_render = True; o.hide_set(True)
            extra += [o for o in new if o.type == "MESH"]
        shoot(os.path.join(SHOTS, name + "_capas.png"), meshes + extra, (0.6, -1.15, 0.8), lens=50, res=(1100, 550), margin=0.95)
        return
    if name.startswith("armazon_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        return
    # con unas gallinas sueltas por el patio (solo en la foto: la escala y cómo se lee)
    hh = hens([(0.6, -0.4, 0.4, HEN_COLS[0]), (-0.3, -0.9, -0.6, HEN_COLS[1]), (1.2, 0.35, 2.6, HEN_COLS[2]),
               (1.0, -1.1, 1.2, HEN_COLS[3]), (-1.4, 0.4, 0.2, HEN_COLS[4])])
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_34izq.png"), meshes, (-0.85, -1.15, 0.7), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.3), res=(900, 675))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    for o in hh: bpy.data.objects.remove(o)
    # arriba, ortográfica: el sólido (rojo), Mesa/Toca/Comedero/Puerta (verde), el patio (amarillo), la pila (azul)
    info = {}
    if os.path.exists(MEDIDAS):
        info = json.load(open(MEDIDAS)).get(name, {})
    red, blue, grn, yel = marker_mat("R", (1, 0.05, 0.05)), marker_mat("A", (0.1, 0.3, 1.0)), marker_mat("G", (0.1, 1.0, 0.2)), marker_mat("Y", (1.0, 0.9, 0.1))
    lo, hi = bbox(meshes)
    zt = hi.z + 0.2
    marks = []
    if "solido_blender" in info:
        x0, y0, x1, y1 = info["solido_blender"]
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, red)
    if "patio" in info:
        x0, y0, x1, y1 = info["patio"]
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, yel, t=0.03)
    for k, r in (("mesa", 0.12), ("toca", 0.2), ("comedero", 0.14), ("puerta", 0.14)):
        if k in info: marks.append(disc(info[k][0], info[k][1], zt, r, grn))
    for k, (px, py, pw, pd) in info.get("pilas", {}).items():
        marks += outline(px, py, pw, pd, zt, blue)
    allb = meshes + marks
    shoot(os.path.join(SHOTS, name + "_arriba.png"), allb, (0.0, 0.0, 1.0), ortho=True, res=(1000, 800), margin=1.15, target=None)
    for m in marks: bpy.data.objects.remove(m)
    # junto al ahumadero (la escala) y la pila en su lugar
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    others = []
    if os.path.exists(os.path.join(OUT, "pila_huevos.glb")) and "pilas" in info:
        px, py = info["pilas"]["huevos"][:2]
        others += load("pila_huevos", offset=(px, py, 0))
    if os.path.exists(os.path.join(folder, "ahumadero.glb")): others += load("ahumadero", folder=folder, offset=(-7.5, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "gallinero_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.7), res=(1600, 700), margin=0.6)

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
