# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el horno de metales (docs/referencias/hierro/horno_1.jpg: paneles Metal furnace, Construction
#  stages, The smelter at work, Goods e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_horno_metales.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                              (todas, con fotos)
#    … -- assets/buildings/salmar render pila_lingote                 (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_horno_metales_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca, Humo y la pila) quedan también en <fotos>/medidas.json.
#
#  - horno_metales:          el panel 1: el horno de cuba redondo y retacón (~2 m) de barro y piedras, ancho
#                            abajo y angosto arriba, con la boca de arriba llena de brasas (el humo lo pone el
#                            juego en "Humo"); la boca de abajo, adelante, en arco con el borde de piedras y el
#                            fuego naranja adentro; el fuelle grande de cuero sobre un bastidor bajo de madera, a
#                            la izquierda, que sopla por un caño de barro; el techo abierto de cuatro postes con
#                            sus riostras y tablas/cortezas (sin paredes: es un lugar de trabajo, no una casa),
#                            con el hueco del humo arriba del horno; adelante a la derecha el tocón con el yunque,
#                            las tenazas y el martillo; una canasta de carbón y un montón de mineral oxidado; un
#                            caballete chico con barras de hierro a la derecha. "Mesa": delante de la boca de
#                            abajo (adonde mira el fundidor); "Toca": 0,9 m más adelante, donde se para; "Humo":
#                            la boca de arriba. El fuego va en la malla (colores que brillan), nunca luces: el
#                            juego apaga los nodos "Luz".
#  - armazon_horno_metales:  la etapa del medio del panel 2: la cuba de barro a medio levantar sobre su anillo
#                            de piedras, con la boca en arco, los andamios de palos alrededor, baldes de barro y
#                            palos en el suelo; sin techo.
#  - pila_lingote:           lingotes de hierro gris acero (barras toscas, apenas brillosas, desparejas),
#                            cruzados capa sobre capa como en el panel Goods, sobre tablas ("Base");
#                            Capa_00 … 05, cada una apoyada en las de abajo.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_ahumadero.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_horno_metales_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_ahumadero.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Piedra_Clara": (0.69, 0.69, 0.67), "Mortero": (0.58, 0.56, 0.52),
    "Hueco": (0.08, 0.06, 0.05), "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Hollin": (0.17, 0.15, 0.14), "Ceniza": (0.40, 0.38, 0.36), "Brasa": (0.98, 0.50, 0.14),
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15),
    "Llama": (1.0, 0.36, 0.04), "Llama_Clara": (1.0, 0.72, 0.14),
    # el horno: el barro ocre y quemado, el cuero del fuelle, la canasta, el carbón y el mineral
    "Barro": (0.70, 0.45, 0.27), "Barro_Claro": (0.78, 0.54, 0.33), "Barro_Osc": (0.61, 0.38, 0.22), "Barro_Quemado": (0.38, 0.22, 0.13),
    "Barro_Fresco": (0.52, 0.36, 0.22),
    "Cuero": (0.33, 0.20, 0.12), "Cuero_Osc": (0.22, 0.13, 0.08), "Cuero_Claro": (0.44, 0.28, 0.17),
    "Mimbre": (0.64, 0.48, 0.28), "Mimbre_Osc": (0.48, 0.34, 0.19),
    "Carbon": (0.09, 0.085, 0.085), "Carbon_Brillo": (0.17, 0.165, 0.17),
    "Mineral": (0.55, 0.25, 0.15), "Mineral_Osc": (0.40, 0.18, 0.11), "Mineral_Oxido": (0.68, 0.36, 0.17),
    "Escoria": (0.20, 0.17, 0.16), "Tizne": (0.23, 0.19, 0.16),
    # el hierro: gris acero, apagado y apenas brilloso
    "Lingote": (0.36, 0.37, 0.39), "Lingote_Osc": (0.25, 0.26, 0.28), "Lingote_Claro": (0.48, 0.49, 0.51),
    "Yunque": (0.22, 0.22, 0.23), "Yunque_Cara": (0.42, 0.42, 0.44),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Lingote": (0.55, 0.55), "Lingote_Osc": (0.6, 0.5), "Lingote_Claro": (0.5, 0.6),
          "Yunque": (0.55, 0.55), "Yunque_Cara": (0.45, 0.65), "Carbon_Brillo": (0.5, 0.1), "Cuero": (0.7, 0.0)}
GLOW = {"Llama": 0.6, "Llama_Clara": 0.9, "Brasa": 0.8}   # el fuego del horno: siempre prendido (como las brasas del horno de tejas)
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
#  El horno de metales
# ═══════════════════════════════════════════════════════════════════════════
HM_C = (0.0, 0.25)                # el centro de la cuba
HM_TOP = 2.02                     # la boca de arriba
HM_PROFILE = [(0.98, 0.0, 0.0), (1.0, 0.3, 0.03), (0.97, 0.62, 0.035), (0.89, 0.95, 0.035), (0.76, 1.28, 0.03),   # la panza
              (0.6, 1.58, 0.03), (0.46, 1.84, 0.02), (0.39, 1.98, 0.0),                                        # el cuello
              (0.37, HM_TOP, 0.0), (0.29, HM_TOP, 0.0), (0.27, 1.9, 0.0)]                                      # el labio y adentro
HM_OUTER = 8                      # los anillos de afuera (hasta el cuello)
HM_ARCH_W, HM_ARCH_SPRING = 0.34, 0.42   # la boca de abajo: medio ancho y donde arranca el arco
HM_PX, HM_PY = (-2.05, 1.45), (-0.25, 1.8)   # los postes del techo (x de cada lado, y adelante y atrás)
HM_POST_H = (2.62, 2.86)          # el alto de los postes adelante y atrás: el techo cae hacia adelante
HM_BEAM = 0.14
HM_BELLOWS = (-1.62, 0.25)        # el fuelle (centro del tambor)
HM_ANVIL = (1.2, -1.32)           # el tocón con el yunque
HM_PILAS = {"lingote": (2.75, -1.3, 1.1, 0.8)}   # centro x, y, huella (Blender): adelante a la derecha, afuera del techo

def shell(profile, pick, rnd, sides=14, cx=0.0, cy=0.0, mats=("Barro",), zoff=None, name="cuba", tri=False):
    """Un sólido de revolución facetado con cada cara de su material: `profile` es [(radio, z, jit)] (jit
    corre el radio de cada vértice al azar; adelante y abajo no, para que la boca quede pareja), `pick(i, k)`
    elige el índice de `mats` de la cara del anillo i y el lado k; `zoff` (opcional) es {anillo: [dz por
    lado]} para los bordes desparejos; con `tri`, cada cara se parte en dos triángulos, cada uno con su
    material (las manchas del barro quedan desparejas, como piedras revocadas)."""
    verts, rings = [], []
    for i, (r, z, jit) in enumerate(profile):
        ring = []
        for k in range(sides):
            a = math.tau * k / sides - math.pi / 2
            j = 0.0 if (z < 0.85 and math.sin(a) < -0.6) else jit
            rr = r * (1.0 + rnd.uniform(-j, j))
            dz = zoff[i][k] if (zoff and i in zoff) else 0.0
            ring.append(len(verts)); verts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr, z + dz))
        rings.append(ring)
    faces, fm = [], []
    for i, (A, B) in enumerate(zip(rings, rings[1:])):
        for k in range(sides):
            a0, a1, b0, b1 = A[k], A[(k + 1) % sides], B[k], B[(k + 1) % sides]
            if tri:
                if (i + k) % 2: faces += [(a0, a1, b1), (a0, b1, b0)]
                else: faces += [(a0, a1, b0), (a1, b1, b0)]
                fm += [pick(i, k), pick(i, k)]
            else:
                faces.append((a0, a1, b1, b0)); fm.append(pick(i, k))
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces)
    for m in mats: me.materials.append(M(m))
    for p, mi in zip(me.polygons, fm): p.material_index = mi
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    _fix_normals(o)
    return o

def r_at(z):
    """El radio de afuera de la cuba a la altura z (sin el jit)."""
    pr = HM_PROFILE[:HM_OUTER]
    for (r0, z0, _), (r1, z1, _) in zip(pr, pr[1:]):
        if z0 <= z <= z1: return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return pr[-1][0]

def front_y(z, cx=0.0):
    """La cara de adelante de la cuba a la altura z (un vértice queda justo al frente: es la arista)."""
    return HM_C[1] - r_at(z)

def arch_outline(w, spring, n=7):
    """El contorno de la boca (x, z): las jambas y el arco."""
    pts = [(-w, 0.0), (-w, spring)]
    for i in range(1, n):
        a = math.pi - math.pi * i / n
        pts.append((math.cos(a) * w, spring + math.sin(a) * w))
    pts += [(w, spring), (w, 0.0)]
    return pts

def arch_panel(scale, dy, mat, zscale=1.0, w=HM_ARCH_W, spring=HM_ARCH_SPRING):
    """Una tapa plana con la forma de la boca, inclinada como la cuba, `dy` delante de su cara."""
    pts = arch_outline(w * scale, spring * zscale)
    cx = HM_C[0]
    vs = [(cx + x, front_y(z) - 0.012 - dy, z + 0.002) for (x, z) in pts]
    c = (cx, front_y(0.25) - 0.012 - dy, 0.25 * zscale)
    o = mesh_obj("boca", [c] + vs, [(0, 1 + i, 2 + i) for i in range(len(vs) - 1)], mat)
    _fix_normals(o)
    # que mire hacia adelante (−Y)
    if o.data.polygons[0].normal.y > 0:
        for p in o.data.polygons: p.flip()
    return o

def arch_stones(rnd):
    """El borde de piedras de la boca: las jambas y las dovelas del arco, salientes de la cara de la cuba."""
    w, sp = HM_ARCH_W + 0.1, HM_ARCH_SPRING
    spots = [(-w, 0.08), (-w, 0.24), (w, 0.08), (w, 0.24)]
    for i in range(8):
        a = math.pi - math.pi * i / 7
        spots.append((math.cos(a) * w, sp + math.sin(a) * (w + 0.01)))
    for (x, z) in spots:
        crag((HM_C[0] + x, front_y(z) - 0.03, z), (0.095, 0.075, 0.085), rnd.choice(("Piedra", "Piedra_Clara", "Piedra_Clara", "Piedra_Osc")),
             rnd, n=12, jit=0.12, blocky=True, sink=0.5, yaw=rnd.uniform(-0.2, 0.2), tilt=0.1)

def base_ring(rnd, skip_front=0.56):
    """El anillo de piedras de campo al pie de la cuba (abierto adelante, donde va la boca)."""
    n = 19
    for i in range(n):
        a = math.tau * i / n - math.pi / 2 + math.pi / n
        x, y = math.cos(a) * 1.0, math.sin(a) * 1.0
        if y < -0.5 and abs(x) < skip_front: continue
        crag((HM_C[0] + x, HM_C[1] + y, 0.0), (rnd.uniform(0.15, 0.19), rnd.uniform(0.12, 0.15), rnd.uniform(0.11, 0.15)),
             rnd.choice(("Piedra", "Piedra_Osc", "Piedra_Clara")), rnd, n=12, jit=0.14, blocky=True, sink=0.25, yaw=a, tilt=0.08)

def furnace(rnd):
    """La cuba entera: el barro en manchas (ocre, claro, oscuro; quemado cerca de la boca), las brasas
    adentro de la boca de arriba, la boca de abajo con el fuego y su borde de piedras."""
    mats = ("Barro", "Barro_Claro", "Barro_Osc", "Barro_Quemado")
    def pick(i, k):
        if i >= 7: return 3                       # el labio y adentro: quemado
        if i == 6: return rnd.choice((2, 3, 3))
        return rnd.choices((0, 1, 2, 3), (8, 3, 2, 1 if i > 3 else 0))[0]
    shell(HM_PROFILE, pick, rnd, sides=16, cx=HM_C[0], cy=HM_C[1], mats=mats, tri=True)
    # las brasas de la boca de arriba
    cyl(0.285, 0.05, (HM_C[0], HM_C[1], 1.92), "Brasa", verts=10)
    for k in range(6):
        a = k * math.tau / 6 + 0.3; d = 0.15 if k % 2 else 0.08
        bead(0.06, (HM_C[0] + math.cos(a) * d, HM_C[1] + math.sin(a) * d, 1.96), "Llama_Clara" if k % 3 == 0 else ("Carbon" if k % 3 == 1 else "Llama"), 0.6)
    # la boca de abajo: el hueco oscuro, el fuego y el centro amarillo
    arch_panel(1.0, 0.0, "Hueco")
    arch_panel(0.84, 0.006, "Llama", zscale=0.9)
    arch_panel(0.62, 0.012, "Brasa", zscale=0.72)
    arch_panel(0.36, 0.018, "Llama_Clara", zscale=0.5)
    arch_stones(rnd)

def spilled_embers():
    """Las brasas caídas y la escoria delante de la boca (afuera del sólido: no corren la Mesa)."""
    fy = front_y(0.0)
    for (x, y, r, m) in ((-0.12, -0.2, 0.045, "Brasa"), (0.08, -0.24, 0.04, "Llama_Clara"), (0.2, -0.17, 0.035, "Brasa"),
                         (-0.25, -0.3, 0.035, "Escoria"), (0.3, -0.33, 0.04, "Escoria"), (0.02, -0.36, 0.03, "Brasa")):
        bead(r, (HM_C[0] + x, fy + y, r * 0.4), m, 0.55)

def roof(rnd):
    """El techo abierto (los postes los arma el sólido): las riostras, las vigas, y las tablas y cortezas a lo largo del
    fondo, cayendo hacia adelante, con el hueco del humo arriba de la cuba y dos listones encima."""
    zf, zb = HM_POST_H[0], HM_POST_H[1]
    acc = Acc()
    # las vigas de adelante y de atrás (a lo largo de X), arriba de los postes
    for j, y in enumerate(HM_PY):
        z = HM_POST_H[j] + HM_BEAM / 2
        acc.board("Viga", (HM_PX[0] - 0.3, y, z), (HM_PX[1] + 0.3, y, z), (0, 0, 1), HM_BEAM, HM_BEAM)
    # las de los costados (a lo largo de Y), un poco más abajo
    for x in HM_PX:
        acc.board("Viga_Osc", (x, HM_PY[0] - 0.15, zf - 0.08), (x, HM_PY[1] + 0.15, zb - 0.08), (1, 0, 0), 0.12, 0.12)
    # las riostras: de cada poste a la viga, en los dos sentidos
    for x in HM_PX:
        for j, y in enumerate(HM_PY):
            h = HM_POST_H[j]
            sx = 1 if x < 0 else -1
            acc.board("Viga_Osc", (x, y, h - 0.62), (x + sx * 0.6, y, h + 0.02), (0, 1, 0), 0.08, 0.08)
            sy = 1 if j == 0 else -1
            acc.board("Viga_Osc", (x, y, h - 0.6), (x, y + sy * 0.58, h - 0.1 + (0.03 if j == 0 else -0.03)), (1, 0, 0), 0.08, 0.08)
    acc.build("vigas")
    # las tablas: a lo largo de Y, una al lado de la otra, apoyadas en las vigas; el hueco del humo en el medio
    y0, y1 = HM_PY[0] - 0.12, HM_PY[1] + 0.3   # poco vuelo adelante: la cuba queda en el borde del techo
    def zt(y): return zf + HM_BEAM + (zb - zf) * (y - HM_PY[0]) / (HM_PY[1] - HM_PY[0])
    x = HM_PX[0] - 0.34
    acc = Acc()
    while x < HM_PX[1] + 0.32:
        w = rnd.uniform(0.2, 0.27)
        xc = x + w / 2
        if abs(xc - HM_C[0]) > 0.17:
            m = rnd.choice(("Tabla", "Tabla_Media", "Tabla_Osc", "Corteza", "Tabla_Media"))
            d0, d1 = rnd.uniform(-0.08, 0.06), rnd.uniform(-0.06, 0.08)
            acc.board(m, (xc, y0 + d0, zt(y0 + d0) + 0.02), (xc, y1 + d1, zt(y1 + d1) + 0.02), (rnd.uniform(-0.05, 0.05), 0, 1), w - 0.02, 0.045)
        x += w
    # dos listones encima, a lo largo, que atan las tablas (y cruzan el hueco)
    for y in (0.3, 1.45):
        acc.board("Viga_Osc", (HM_PX[0] - 0.34, y, zt(y) + 0.09), (HM_PX[1] + 0.32, y, zt(y) + 0.09), (0, -0.08, 1), 0.08, 0.06)
    acc.build("tablas")
    return zb

def bellows(rnd):
    """El fuelle de pie: un tambor de cuero plegado (eje vertical) entre dos tapas de madera, sobre un bastidor
    bajo de tablas, con el pasamanos atrás y el caño de barro que sopla en la cuba."""
    bx, by = HM_BELLOWS
    # el bastidor: dos durmientes, la tarima y las patas cortas
    for sy in (-1, 1):
        box((1.05, 0.1, 0.1), (bx - 0.05, by + sy * 0.38, 0.05), "Viga_Osc")
    for k in range(4):
        box((0.24, 0.98, 0.04), (bx - 0.43 + k * 0.255, by, 0.12), ("Tabla", "Tabla_Media", "Tabla_Osc")[k % 3], rot=(0, 0, rnd.uniform(-0.02, 0.02)))
    # el tambor: pliegues de cuero
    prof = [(0.38, 0.17, 0.0)]
    z = 0.17
    for k in range(7):
        z += 0.085
        prof.append((0.45 if k % 2 == 0 else 0.35, z, 0.0))
    shell(prof, lambda i, k: (0, 2, 1)[i % 3] if i % 2 == 0 else 1, rnd, sides=12, cx=bx, cy=by, mats=("Cuero", "Cuero_Osc", "Cuero_Claro"), name="fuelle")
    cyl(0.4, 0.05, (bx, by, 0.165), "Madera_Osc", verts=12)
    cyl(0.46, 0.06, (bx, by, z + 0.03), "Madera", verts=12)
    box((0.5, 0.08, 0.05), (bx, by, z + 0.085), "Viga_Osc")   # la tabla donde pisa
    # el pasamanos: dos parantes atrás a la izquierda y el travesaño
    for py in (by - 0.42, by + 0.42):
        box((0.09, 0.09, 1.45), (bx - 0.56, py, 0.725), "Poste")
    box((0.08, 0.98, 0.08), (bx - 0.56, by, 1.38), "Viga_Osc")
    box((0.06, 0.9, 0.06), (bx - 0.56, by, 0.95), "Viga_Osc")
    # la tobera de madera y el caño de barro hasta la cuba
    tube([(bx + 0.4, by, 0.5), (bx + 0.62, by, 0.47)], [0.1, 0.07], "Madera_Osc", sides=7)
    x_in = HM_C[0] - r_at(0.42) + 0.08
    tube([(bx + 0.6, by, 0.47), (bx + 1.0, by, 0.44), (x_in, by, 0.41)], [0.085, 0.085, 0.08], "Barro_Osc", sides=7)
    cyl(0.12, 0.1, (x_in - 0.1, by, 0.41), "Barro_Quemado", verts=8, rot=(0, math.pi / 2, 0))   # el collar de barro en la cuba

def basket(x, y, r, h, rnd, fill="Carbon"):
    """Una canasta de mimbre (fajas de dos tonos) llena hasta el borde: de carbón negro o de mineral."""
    prof = [(r * 0.78, 0.0, 0.0), (r * 0.9, h * 0.3, 0.0), (r, h * 0.65, 0.0), (r * 1.03, h, 0.0), (r * 0.96, h + 0.025, 0.0)]
    shell(prof, lambda i, k: (i + k) % 2 if i < 3 else 1, rnd, sides=10, cx=x, cy=y, mats=("Mimbre", "Mimbre_Osc"), name="canasta")
    cyl(r * 0.92, 0.02, (x, y, h - 0.03), "Hueco", verts=10)
    for k in range(16):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random()) * r * 0.78
        rr = rnd.uniform(0.045, 0.065)
        m = rnd.choice(("Carbon", "Carbon", "Carbon_Brillo")) if fill == "Carbon" else rnd.choice(("Mineral", "Mineral_Osc", "Mineral_Oxido"))
        o = bead(rr, (0, 0, 0), m, 0.8)
        o.location = (x + math.cos(a) * d, y + math.sin(a) * d, h - 0.01 + (r * 0.78 - d) * 0.35)
        o.rotation_euler = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(0, 3))

def ore_heap(cx, cy, rnd, n=13):
    """El montón de mineral de hierro: terrones angulosos rojizos y oxidados."""
    for k in range(n):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random()) * 0.32
        s = rnd.uniform(0.085, 0.13) * (1.15 if d < 0.15 else 1.0)
        z = 0.0 if d > 0.16 else 0.07
        crag((cx + math.cos(a) * d, cy + math.sin(a) * d * 0.8, z), (s, s * rnd.uniform(0.8, 1.0), s * 0.85),
             rnd.choice(("Mineral", "Mineral", "Mineral_Osc", "Mineral_Oxido")), rnd, n=10, jit=0.2, sink=0.15, tilt=0.4)

def anvil_stump(rnd):
    """El tocón con el yunque, las tenazas apoyadas y el martillo en el suelo."""
    x, y = HM_ANVIL
    log_round(x, y, 0.27, 0.5, rnd)
    def anvil():
        box((0.27, 0.2, 0.07), (0, 0, 0.535), "Yunque")
        box((0.14, 0.11, 0.1), (0, 0, 0.62), "Yunque")
        box((0.44, 0.17, 0.08), (0, 0, 0.71), "Yunque")
        box((0.43, 0.16, 0.012), (0, 0, 0.756), "Yunque_Cara")
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.075, radius2=0.01, depth=0.22, location=(0.33, 0, 0.715), rotation=(0, math.pi / 2, 0))
        act().data.materials.append(M("Yunque"))
        box((0.07, 0.14, 0.07), (-0.25, 0, 0.715), "Yunque")
    placed(anvil, (x, y, 0.0), 0.35)
    # las tenazas apoyadas en el tocón
    for d in (-0.035, 0.035):
        beam((x - 0.33 + d, y - 0.42, 0.01), (x - 0.18, y - 0.16 + d, 0.48), 0.014, "Hierro", verts=4)
    # el martillo en el suelo
    beam((x + 0.2, y - 0.5, 0.025), (x + 0.55, y - 0.38, 0.025), 0.02, "Madera", verts=5)
    box((0.07, 0.13, 0.06), (x + 0.57, y - 0.37, 0.035), "Hierro", rot=(0, 0, 0.33))

def ingot(rnd, L=0.44, w=0.11, h=0.066, name="lingote"):
    """Un lingote tosco a lo largo de X, centrado y apoyado en z = 0: más angosto arriba que abajo, con las
    aristas desparejas; la cara de arriba algo más clara (el brillo apagado del hierro)."""
    j = lambda: rnd.uniform(-0.006, 0.006)
    lt, wt = L * 0.9, w * 0.74
    vs = [(-L / 2 + j(), -w / 2 + j(), 0), (L / 2 + j(), -w / 2 + j(), 0), (L / 2 + j(), w / 2 + j(), 0), (-L / 2 + j(), w / 2 + j(), 0),
          (-lt / 2 + j(), -wt / 2 + j(), h + j()), (lt / 2 + j(), -wt / 2 + j(), h + j()), (lt / 2 + j(), wt / 2 + j(), h + j()), (-lt / 2 + j(), wt / 2 + j(), h + j())]
    fs = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs)
    for m in ("Lingote", "Lingote_Osc", "Lingote_Claro"): me.materials.append(M(m))
    top = rnd.choice((0, 2, 2))
    for k, p in enumerate(me.polygons):
        p.material_index = top if k == 1 else (1 if k in (3, 5) else rnd.choice((0, 0, 1)))
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    _fix_normals(o)
    return o

def bar_rack(rnd, x, y):
    """El caballete chico a la derecha: dos marcos con dos travesaños y las barras de hierro cruzadas en
    los dos estantes."""
    acc = Acc()
    for sy in (-1, 1):
        for sx in (-1, 1):
            acc.board("Poste", (x + sx * 0.2, y + sy * 0.46, 0.0), (x + sx * 0.2, y + sy * 0.46, 0.98), (0, 1, 0), 0.07, 0.07)
        for z in (0.36, 0.78):
            acc.board("Viga_Osc", (x - 0.25, y + sy * 0.46, z), (x + 0.25, y + sy * 0.46, z), (0, 0, 1), 0.06, 0.06)
    for sx in (-1, 1):
        for z in (0.36, 0.78):
            acc.board("Viga", (x + sx * 0.17, y - 0.52, z + 0.05), (x + sx * 0.17, y + 0.52, z + 0.05), (0, 0, 1), 0.06, 0.05)
    acc.build("caballete")
    for (z, ys) in ((0.435, (-0.3, -0.12, 0.08, 0.27)), (0.855, (-0.28, -0.1, 0.12))):
        for yy in ys:
            placed(lambda: ingot(rnd, 0.42, 0.1, 0.06), (x + rnd.uniform(-0.02, 0.02), y + yy, z), rnd.uniform(-0.06, 0.06))

def horno_metales():
    rnd = random.Random(1311)
    trodden(0.0, -0.15, 2.75, 2.2, rnd)
    placed(lambda: trodden(HM_C[0], front_y(0.0) - 0.34, 0.44, 0.26, rnd, mat="Tizne", n=12), (0, 0, 0.012))   # el tizne delante de la boca (arriba de la tierra)
    solid(lambda: (furnace(rnd), base_ring(rnd), bellows(rnd),
                   [cyl(0.095, HM_POST_H[j], (x, y, HM_POST_H[j] / 2), "Poste", verts=6) for x in HM_PX for j, y in enumerate(HM_PY)]))
    spilled_embers()
    roof(rnd)
    anvil_stump(rnd)
    basket(-1.35, -1.05, 0.27, 0.38, rnd)            # el carbón, adelante a la izquierda
    basket(0.98, 1.2, 0.25, 0.36, rnd)               # y otra atrás, a la derecha de la cuba
    ore_heap(-0.72, -1.5, rnd)
    for k in range(5):
        crag((-1.15 + k * 0.15 + rnd.uniform(-0.05, 0.05), -1.78 + rnd.uniform(-0.1, 0.1), 0), (0.05, 0.045, 0.04), rnd.choice(("Mineral", "Mineral_Osc")), rnd, n=8, sink=0.2)
    bar_rack(rnd, 2.05, 0.55)
    chips(0.3, -1.5, 0.6, 0.3, 7, rnd, ("Escoria", "Ceniza", "Hollin"), 0.02, 0.045)
    bb = SOLID["horno_metales"]
    mesa = (HM_C[0], bb[1] - 0.13)   # 0,13 m delante del frente del sólido (el umbral de la boca)
    toca = (mesa[0], mesa[1] - 0.9)
    humo = (HM_C[0], HM_C[1], HM_TOP)
    empty("Mesa", (mesa[0], mesa[1], 0.0))
    empty("Toca", (toca[0], toca[1], 0.0))
    empty("Humo", humo)
    INFO["horno_metales"] = {"mesa": mesa, "toca": toca, "humo": humo, "pilas": HM_PILAS}

def armazon_horno_metales():
    """La etapa del medio: la cuba a medio levantar (el borde de arriba desparejo, se ve el adentro), el anillo
    de piedras, la boca con su arco, los andamios atados y los baldes de barro."""
    rnd = random.Random(1311)
    trodden(0.0, -0.15, 2.75, 2.2, rnd)
    base_ring(rnd)
    rz = random.Random(5)
    top = [rz.uniform(-0.12, 0.1) for _ in range(14)]
    prof = [(0.98, 0.0, 0.0), (0.97, 0.26, 0.03), (0.91, 0.68, 0.035), (0.84, 1.0, 0.03), (0.83, 1.08, 0.0),
            (0.68, 1.08, 0.0), (0.72, 0.55, 0.0), (0.76, 0.05, 0.0)]
    def pick(i, k):
        if i >= 4: return 2           # adentro: más oscuro
        if i == 3: return 1           # el borde de arriba: el barro fresco, más claro
        return rnd.choices((0, 1, 2), (5, 2, 2))[0]
    shell(prof, pick, rnd, sides=14, cx=HM_C[0], cy=HM_C[1], mats=("Barro", "Barro_Claro", "Barro_Osc"),
          zoff={4: top, 5: top}, name="cuba")
    cyl(0.75, 0.04, (HM_C[0], HM_C[1], 0.04), "Tierra_Osc", verts=12)   # el piso de adentro
    arch_panel(1.0, 0.0, "Hueco")
    arch_stones(rnd)
    # los andamios: cuatro palos parados, los travesaños atados y unas diagonales
    cx, cy = HM_C
    P = [(cx - 1.25, cy - 1.05), (cx + 1.25, cy - 1.05), (cx + 1.25, cy + 1.15), (cx - 1.25, cy + 1.15)]
    for (x, y) in P:
        beam((x, y, 0.0), (x + rnd.uniform(-0.04, 0.04), y + rnd.uniform(-0.04, 0.04), 2.25), 0.05, "Poste", verts=6)
    for z in (0.95, 1.65):
        for a, b in zip(P, P[1:] + P[:1]):
            beam((a[0], a[1], z + rnd.uniform(-0.04, 0.04)), (b[0], b[1], z + rnd.uniform(-0.04, 0.04)), 0.038, "Madera", verts=5)
        for (x, y) in P:
            cyl(0.06, 0.07, (x, y, z), "Soga", verts=6)   # la atadura
    for a, b in ((P[0], P[3]), (P[1], P[2])):
        beam((a[0], a[1], 0.1), (b[0], b[1], 1.6), 0.035, "Madera_Osc", verts=5)
    # una tabla de apoyo atrás, a la altura del borde
    box((2.4, 0.28, 0.04), (cx, cy + 1.15, 0.99), "Tabla_Media")
    # los baldes de barro, adelante a la izquierda
    for (x, y) in ((-1.35, -1.0), (-1.0, -1.42)):
        placed(lambda: lathe([(0.0, 0.0), (0.17, 0.0), (0.2, 0.32), (0.0, 0.32)], "Tabla", sides=9), (x, y, 0.0))
        for z in (0.07, 0.25): cyl(0.19 + z * 0.09, 0.03, (x, y, z), "Hierro", verts=9)   # los aros
        cyl(0.185, 0.02, (x, y, 0.315), "Barro_Osc", verts=9)
        box((0.025, 0.42, 0.025), (x, y, 0.42), "Soga")
    # el montón de barro para seguir y unos palos en el suelo, adelante a la derecha
    o = ico(0.32, (-1.75, 0.95, 0.0), "Barro_Fresco", sub=1); o.scale = (1.0, 0.9, 0.45)
    for k in range(4):
        y = -1.25 - k * 0.1
        beam((0.75, y, 0.05 + (0.08 if k == 3 else 0)), (2.1, y - 0.25, 0.05 + (0.08 if k == 3 else 0)), 0.05, ("Corteza", "Poste")[k % 2], verts=6)

# ═══════════════════════════════════════════════════════════════════════════
#  La pila (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
def pila_lingote():
    """Los lingotes de hierro cruzados capa sobre capa en una tarima de tablas ("Base"): a lo largo, cruzados,
    a lo largo… cada capa más chica, como el montón del panel Goods."""
    rnd = random.Random(1331)
    for x in (-0.42, 0.0, 0.42): box((0.07, 0.76, 0.05), (x, 0.0, 0.025), "Tabla_Osc")
    for k, y in enumerate((-0.28, -0.093, 0.093, 0.28)):
        box((1.06, 0.18, 0.025), (0.0, y, 0.0625), ("Tabla_Media", "Tabla", "Tabla_Media", "Tabla_Osc")[k], rot=(0, 0, rnd.uniform(-0.015, 0.015)))
    floor, h, L = 0.075, 0.066, 0.44
    X, Y = 0.0, math.pi / 2
    plan = [
        [(sx, y, X) for sx in (-0.25, 0.25) for y in (-0.255, -0.085, 0.085, 0.255)],
        [(x, 0.0, Y) for x in (-0.42, -0.28, -0.14, 0.0, 0.14, 0.28, 0.42)],
        [(sx, y, X) for sx in (-0.25, 0.25) for y in (-0.17, 0.0, 0.17)],
        [(x, 0.0, Y) for x in (-0.35, -0.21, -0.07, 0.07, 0.21, 0.35)],
        [(sx, y, X) for sx in (-0.24, 0.24) for y in (-0.085, 0.085)],
        [(x, 0.0, Y) for x in (-0.14, 0.0, 0.14)],
    ]
    for k, items in enumerate(plan):
        z = floor + k * (h - 0.004)
        def layer(items=items, z=z):
            for (x, y, yaw) in items:
                placed(lambda: ingot(rnd, L + rnd.uniform(-0.03, 0.01)),
                       (x + rnd.uniform(-0.012, 0.012), y + rnd.uniform(-0.012, 0.012), z), yaw + rnd.uniform(-0.05, 0.05))
        named("Capa_%02d" % k, layer)
# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"horno_metales": horno_metales, "armazon_horno_metales": armazon_horno_metales, "pila_lingote": pila_lingote}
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
    print("HORNO_METALES", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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
        for o in extra: o.hide_render = True
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), lens=60, res=(800, 600), margin=1.0)
        return
    if name.startswith("armazon_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), res=(900, 675), margin=0.95)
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
    for (n, x) in (("carbonera", -7.0), ("horno_tejas", 7.0)):
        if os.path.exists(os.path.join(folder, n + ".glb")): others += load(n, folder=folder, offset=(x, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "horno_metales_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.7), res=(1600, 700), margin=0.6)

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
