# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la veta y la mina de hierro (docs/referencias/hierro/mina_1.jpg: paneles Iron vein, Small iron
#  mine, Construction stages, The miner at work, Exhausted vein, Goods e Icons). Se copia la IMAGEN, no el
#  texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_mina_hierro.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                       (todas, con fotos)
#    … -- assets/buildings/salmar render pila_mineral          (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_mina_hierro_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca, la pila y el radio de la veta) quedan también en <fotos>/medidas.json.
#
#  - veta_hierro:          el afloramiento del panel 1, en el mapa: unas rocas grises grandes y facetadas
#                          (~3 × 2,5 m, ~1,6 m de alto) cruzadas por vetas y manchas de óxido rojo anaranjado
#                          y marrón oscuro, con unas piedras sueltas oxidadas alrededor, sobre un manchón de
#                          pasto y tierra. Lo oxidado va en mallas APARTE: "Herrumbre" (las vetas sobre las
#                          rocas) y "Piedras_herrumbre" (las piedras sueltas); el juego las apaga cuando la
#                          veta se agota y queda el afloramiento gris pelado. El origen, en el suelo en el
#                          medio del afloramiento.
#  - mina_hierro:          la mina chica a cielo abierto del panel 2 (un lugar de trabajo, NO una casa): atrás
#                          el frente de roca gris con vetas de óxido y la boca del socavón (un marco bajo de
#                          troncos con el hueco negro); adelante la fosa baja (la tierra sacada hace el
#                          bordo alrededor) con el pique en el medio, el torno de madera con la soga y el
#                          balde encima, la rampa de tablas, la carretilla de madera, y a la derecha un
#                          tinglado abierto de postes y tablas con el pico, la pala y la maza; sin paredes ni
#                          puerta. Nodos que el juego prende o apaga (se exportan todos visibles):
#                            "Herrumbre"  las vetas de óxido del frente de roca y los terrones oxidados;
#                            "Soga"       la soga del torno y el balde;
#                            "Yuyos"      los yuyos y pastos altos de la fosa y alrededor (solo agotada,
#                                         como el panel Exhausted vein).
#                          Vacíos: "Mesa" (al pie del frente oxidado, donde el minero da con el pico) y
#                          "Toca" (0,9 m más adelante, donde se para).
#  - armazon_mina_hierro:  la etapa del medio del panel 3: la fosa cavada, el marco de troncos del socavón y
#                          los postes del torno, las estacas con la soga y una pila de troncos; sin lo
#                          terminado (sin torno, sin tinglado, sin herramientas).
#  - pila_mineral:         terrones de mineral de hierro (pesados, rojo óxido y gris oscuro con un brillo
#                          metálico apenas) sobre una bandeja de tablas ("Base"); Capa_00 … 05, cada una
#                          apoyada en las de abajo (la misma huella que pila_carne_ahumada, ~1,1 × 0,8 m).
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_ahumadero.py (que los copió de salmar_talleres_b.py y
#  salmar_lena.py).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_mina_hierro_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py y salmar_ahumadero.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Piedra_Clara": (0.69, 0.69, 0.67),
    "Hueco": (0.06, 0.05, 0.04), "Soga": (0.78, 0.68, 0.45), "Hierro": (0.25, 0.24, 0.24),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18), "Tierra_Clara": (0.47, 0.38, 0.28),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Lena_Cara": (0.80, 0.63, 0.42), "Lena_Corte": (0.88, 0.74, 0.52),
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15), "Barril": (0.54, 0.37, 0.22), "Barril_Osc": (0.42, 0.28, 0.16),
    # el afloramiento: la roca gris (más fría que la Piedra de las obras) y el óxido de la veta
    "Roca": (0.47, 0.47, 0.47), "Roca_Osc": (0.38, 0.38, 0.39), "Roca_Clara": (0.55, 0.55, 0.54),
    "Oxido": (0.66, 0.29, 0.13), "Oxido_Osc": (0.36, 0.18, 0.10), "Oxido_Claro": (0.74, 0.40, 0.20),
    # el mineral (los terrones sueltos y la pila): rojo marrón y gris oscuro con un brillo metálico apenas
    "Mineral": (0.40, 0.22, 0.16), "Mineral_Osc": (0.27, 0.24, 0.23), "Mineral_Rojo": (0.50, 0.24, 0.14),
    # el pasto del manchón, los yuyos y el pasto seco
    "Pasto": (0.42, 0.56, 0.22), "Pasto_Osc": (0.33, 0.46, 0.17), "Oliva": (0.50, 0.53, 0.25), "Yuyo_Seco": (0.66, 0.60, 0.34),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Mineral": (0.5, 0.35), "Mineral_Osc": (0.45, 0.5), "Mineral_Rojo": (0.55, 0.25),
          "Oxido": (0.8, 0.05), "Oxido_Osc": (0.75, 0.1)}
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
#  El óxido, los terrones y los yuyos
# ═══════════════════════════════════════════════════════════════════════════
def _slab(pts, n, lo, hi):
    """Lo que queda del polígono convexo `pts` entre los planos n·p = lo y n·p = hi (Sutherland–Hodgman)."""
    for sgn, lim in ((1, hi), (-1, -lo)):
        out = []
        for i, P in enumerate(pts):
            Q = pts[(i + 1) % len(pts)]
            dp, dq = sgn * n.dot(P) - lim, sgn * n.dot(Q) - lim
            if dp <= 0: out.append(P)
            if (dp < 0) != (dq < 0) and abs(dp - dq) > 1e-9:
                out.append(P + (Q - P) * (dp / (dp - dq)))
        pts = out
        if len(pts) < 3: return []
    return pts

def rust_on(o, rnd, veins=1, band=0.16, mats=("Oxido", "Oxido_Osc"), spot=0.2, lift=0.01, name="Herrumbre"):
    """Las vetas de óxido sobre una roca, en mallas APARTE (con nombre `name`): cada veta es un plano al
    azar que corta la roca (casi parado, inclinado) y en cada cara que cruza queda la tajada de la cara
    entre dos planos paralelos (el ancho cambia de cara en cara, así el borde sale mordido): una franja
    ancha marrón oscura y encima el filón rojo anaranjado, más angosto, que siguen de una cara a la otra
    como una veta que cruza la piedra. Fuera de las vetas, alguna mancha chica suelta (`spot`)."""
    bpy.context.view_layer.update()
    mw = o.matrix_world; nm = mw.to_3x3().inverted().transposed()
    me = o.data
    cen = sum((mw @ v.co for v in me.vertices), Vector()) / len(me.vertices)
    size = max(o.dimensions) * 0.5
    planes = []
    for _ in range(veins):
        a = rnd.uniform(0, math.tau)
        n = Vector((math.cos(a), math.sin(a), rnd.uniform(-0.8, 0.8))).normalized()
        off = n.dot(cen) + rnd.uniform(-0.35, 0.35) * size
        # la veta no da toda la vuelta: corre desde un punto del plano y se corta a un largo al azar
        P0 = cen + n * (off - n.dot(cen))
        anchor = P0 + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(0, 1))) * size * 0.5
        planes.append((n, P0, band * size * rnd.uniform(0.7, 1.15), anchor, size * rnd.uniform(1.0, 1.6)))
    acc = Acc()
    for p in me.polygons:
        nw = (nm @ p.normal).normalized()
        if nw.z < -0.4: continue
        pts = [mw @ me.vertices[i].co for i in p.vertices]
        c = sum(pts, Vector()) / len(pts)
        if c.z < 0.04: continue
        hit = False
        for (n0, P0, hw, anchor, reach) in planes:
            if (c - anchor).length > reach: continue
            # en cada cara el plano se tuerce un poco: la veta serpentea y el borde sale mordido
            n = (n0 + Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18)))).normalized()
            off = n.dot(P0)
            layers = [(mats[0], hw * rnd.uniform(0.3, 0.85), lift)]
            if rnd.random() > 0.33: layers.insert(0, (mats[1], hw * rnd.uniform(0.8, 1.7), lift * 0.6))
            for (mat, w, lf) in layers:
                sh = rnd.uniform(-0.3, 0.3) * hw
                poly = _slab(pts, n, off + sh - w, off + sh + w)
                if len(poly) < 3: continue
                hit = True
                pc = sum(poly, Vector()) / len(poly)
                verts = [pc + (q - pc) * 0.97 + nw * lf for q in poly]
                acc.add(mat, verts, [(0, i, i + 1) for i in range(1, len(verts) - 1)])
        if not hit and rnd.random() < spot:
            k0 = rnd.uniform(0.2, 0.4); ring = []
            for i, q in enumerate(pts):
                r = pts[(i + 1) % len(pts)]
                ring.append(c + (q - c) * k0 * rnd.uniform(0.7, 1.05))
                ring.append(c + ((q + r) / 2 - c) * k0 * rnd.uniform(0.4, 1.0))
            verts = [c + nw * lift] + [v + nw * lift for v in ring]
            m = len(ring)
            acc.add(rnd.choice(mats), verts, [(0, 1 + i, 1 + (i + 1) % m) for i in range(m)])
    acc.build(name)

def boulder(loc, size, rnd, mat=None, veins=1, band=0.16, rust=True, n=18, jit=0.18, sink=0.12, yaw=None, tilt=0.08):
    """Una roca gris del afloramiento (con su veta de óxido aparte, en "Herrumbre")."""
    o = crag(loc, size, mat or rnd.choice(("Roca", "Roca", "Roca_Osc", "Roca_Clara")), rnd, n=n, jit=jit, sink=sink, yaw=yaw, tilt=tilt)
    if rust: rust_on(o, rnd, veins=veins, band=band)
    return o

def lump(loc, r, rnd, mats=("Mineral", "Mineral", "Mineral_Osc", "Mineral_Rojo"), rust=0.5, name=None, sink=0.15):
    """Un terrón de mineral: una roca chica pesada, rojo marrón o gris oscuro, con manchas de óxido."""
    o = crag(loc, (r * rnd.uniform(0.95, 1.2), r * rnd.uniform(0.85, 1.05), r * rnd.uniform(0.7, 0.9)), rnd.choice(mats), rnd,
             n=16, jit=0.16, sink=sink, tilt=0.2)
    if rust > 0: rust_on(o, rnd, veins=1, band=0.22, spot=rust * 0.3, mats=("Oxido", "Oxido_Osc"), lift=0.004, name=name or "Herrumbre")
    return o

def tuft(x, y, h, rnd, mats=("Pasto", "Pasto_Osc", "Oliva"), blades=6, spread=0.12):
    """Una mata de pasto alto: hojas finas facetadas (una pirámide chata de tres caras cada una)."""
    acc = Acc()
    for _ in range(blades):
        a = rnd.uniform(0, math.tau); lean = rnd.uniform(0.1, 0.45)
        bx, by = x + math.cos(a) * rnd.uniform(0, spread * 0.4), y + math.sin(a) * rnd.uniform(0, spread * 0.4)
        hh = h * rnd.uniform(0.6, 1.1); w = rnd.uniform(0.025, 0.04)
        tip = Vector((bx + math.cos(a) * hh * lean, by + math.sin(a) * hh * lean, hh))
        p = Vector((-math.sin(a), math.cos(a), 0)) * w
        b0 = Vector((bx, by, 0.0)) + p; b1 = Vector((bx, by, 0.0)) - p; b2 = Vector((bx, by, 0.0)) - Vector((math.cos(a), math.sin(a), 0)) * w * 0.6
        acc.add(rnd.choice(mats), [b0, b1, b2, tip], [(0, 1, 3), (1, 2, 3), (2, 0, 3)])
    acc.build("mata")

def patch(cx, cy, rx, ry, rnd, mat, z=0.008, n=16, jag=0.14, name="manchon"):
    """Un manchón chato e irregular (pasto, tierra o la fosa)."""
    ring = []
    for i in range(n):
        a = i * math.tau / n; k = 1.0 + rnd.uniform(-jag, jag)
        ring.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, z + rnd.uniform(0, 0.004)))
    o = mesh_obj(name, [(cx, cy, z + 0.003)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)
    return o

# ═══════════════════════════════════════════════════════════════════════════
#  La veta (el afloramiento en el mapa)
# ═══════════════════════════════════════════════════════════════════════════
VETA_ROCAS = [   # (x, y, semiejes, vetas): la grande en el medio, las otras apretadas alrededor
    ((0.1, 0.25), (0.95, 0.78, 0.9), 3),
    ((-0.92, 0.05), (0.62, 0.58, 0.62), 2),
    ((0.98, -0.05), (0.58, 0.52, 0.55), 2),
    ((-0.25, -0.55), (0.5, 0.42, 0.42), 1),
    ((0.55, 0.85), (0.5, 0.45, 0.62), 2),
    ((-0.72, 0.78), (0.45, 0.42, 0.5), 1),
    ((0.5, -0.62), (0.34, 0.3, 0.3), 1),
]

def veta_hierro():
    rnd = random.Random(911)
    patch(0.0, 0.05, 1.95, 1.7, rnd, "Pasto", z=0.006)
    patch(0.05, -0.05, 1.55, 1.3, rnd, "Tierra", z=0.011, jag=0.2)
    def rocks():
        for (x, y), s, v in VETA_ROCAS:
            boulder((x, y, 0.0), s, rnd, veins=v)
    solid(rocks)
    for (x, y, r) in ((-1.45, -0.55, 0.16), (1.5, 0.6, 0.13), (-1.3, 0.95, 0.12), (1.2, -0.85, 0.11)):   # piedras grises chicas
        crag((x, y, 0.0), (r * 1.2, r, r * 0.8), rnd.choice(("Roca", "Roca_Clara")), rnd, n=12, sink=0.2)
    def loose():
        for (x, y, r) in ((-0.65, -1.1, 0.26), (0.15, -1.2, 0.2), (0.98, -1.0, 0.22), (-1.3, -0.3, 0.11),
                          (0.45, -1.32, 0.08), (-0.25, -1.35, 0.07), (1.35, 0.1, 0.09)):
            lump((x, y, 0.0), r, rnd, name="Piedras_herrumbre")
    named("Piedras_herrumbre", loose)
    for (x, y, h) in ((-1.55, 0.25, 0.32), (1.6, -0.35, 0.28), (-0.9, -1.2, 0.25), (1.1, 1.25, 0.3), (-0.1, 1.45, 0.3), (1.65, 1.0, 0.22)):
        tuft(x, y, h, rnd)
    bb = SOLID["veta_hierro"]
    INFO["veta_hierro"] = {"radio": round(max(math.hypot(bb[0], bb[1]), math.hypot(bb[2], bb[3]), math.hypot(bb[0], bb[3]), math.hypot(bb[2], bb[1])) * 0.92, 2)}

# ═══════════════════════════════════════════════════════════════════════════
#  La mina
# ═══════════════════════════════════════════════════════════════════════════
MI_ADIT_X, MI_ADIT_Y = -1.0, 1.2          # la boca del socavón (el medio, la cara de adelante del marco)
MI_ADIT_W, MI_ADIT_H = 0.92, 1.45         # entre postes (al eje) y alto hasta el cabezal
MI_PIT = (-0.45, -0.3, 1.45, 1.0)         # la fosa: centro y semiejes del piso
MI_SHAFT = (-0.95, -0.42)                 # el pique con el torno
MI_ORE = (0.75, 1.55)                     # la roca del frente con la veta (donde pica el minero)
MI_SHED = (1.72, 2.92, 1.15, 2.25)         # el tinglado: x0, x1, y0, y1 (los postes al eje)
MI_PILAS = {"mineral": (2.3, -1.35, 1.1, 0.8)}

def rock_face(rnd, rust=True):
    """El frente de roca de atrás: rocas grandes a los dos lados de la boca, una encima del marco y otras
    detrás, más un lomo de tierra con pasto que las junta por atrás."""
    ax = MI_ADIT_X
    # (las de los dos lados de la boca y la de atrás van sin girar: giradas metían una punta en el hueco)
    for (x, y), s, v, yaw in (((-2.5, 1.75), (0.72, 0.66, 0.92), 1, None), ((-1.98, 1.72), (0.5, 0.5, 1.0), 1, 0.0),
                              ((ax, 2.15), (0.85, 0.5, 1.08), 1, 0.0), ((-0.02, 1.72), (0.5, 0.5, 0.98), 1, 0.0),
                              ((MI_ORE[0], MI_ORE[1]), (0.7, 0.55, 0.92), 2, None), ((1.3, 1.95), (0.5, 0.45, 0.78), 1, None),
                              ((-2.72, 1.2), (0.38, 0.3, 0.4), 1, None), ((-1.6, 2.25), (0.8, 0.42, 1.02), 1, None),
                              ((-2.55, 2.25), (0.62, 0.35, 0.88), 1, None), ((0.4, 2.2), (0.85, 0.38, 1.02), 1, None), ((1.25, 2.33), (0.52, 0.3, 0.82), 1, None)):
        boulder((x, y, 0.0), s, rnd, veins=v, band=0.18 if v > 1 else 0.15, rust=rust, n=22, jit=0.12, yaw=yaw)
    boulder((ax + 0.05, 1.75, MI_ADIT_H + 0.02), (0.66, 0.42, 0.5), rnd, veins=1, rust=rust, sink=0.02, yaw=0.0)   # la de arriba del marco
    # el lomo de atrás (tierra con pasto encima), que tapa el fondo del socavón
    o = crag((-0.8, 2.3, 0.0), (2.4, 0.42, 1.15), "Pasto_Osc", rnd, n=20, jit=0.1, sink=0.25, yaw=0.0, tilt=0.0)

def adit(rnd, full=True):
    """El marco del socavón: dos postes de tronco, el cabezal encima, un segundo marco más adentro, las
    tablas de los costados y el hueco negro."""
    ax, ay, w, h = MI_ADIT_X, MI_ADIT_Y, MI_ADIT_W, MI_ADIT_H
    for dy, s in ((0.0, 1.0), (0.42, 0.92)):
        for sx in (-1, 1):
            beam((ax + sx * w / 2 * s, ay + dy, 0.0), (ax + sx * w / 2 * s, ay + dy, h * s), 0.085, "Corteza" if dy == 0 else "Corteza_Osc", verts=7)
        beam((ax - w / 2 * s - 0.14, ay + dy, h * s + 0.07), (ax + w / 2 * s + 0.14, ay + dy, h * s + 0.07), 0.09, "Corteza", verts=7)
        cyl(0.075, 0.02, (ax - w / 2 * s - 0.15, ay + dy, h * s + 0.07), "Tronco_Corte", verts=7, rot=(0, math.pi / 2, 0))
        cyl(0.075, 0.02, (ax + w / 2 * s + 0.15, ay + dy, h * s + 0.07), "Tronco_Corte", verts=7, rot=(0, math.pi / 2, 0))
    if not full: return
    box((w * 0.86, 0.75, h * 0.95), (ax, ay + 0.55, h * 0.95 / 2), "Hueco")
    for sx in (-1, 1):   # las tablas de los costados, entre los dos marcos
        for k in range(3):
            obox((ax + sx * (w / 2 - 0.02), ay - 0.02, 0.12 + k * 0.42), (ax + sx * (w / 2 - 0.05), ay + 0.5, 0.12 + k * 0.42), (sx, 0, 0), 0.36, 0.04, "Tabla_Osc")
    for k in range(4):   # las tablas del techo, encima del cabezal
        obox((ax - w / 2 + 0.05 + k * 0.27, ay - 0.05, h + 0.18), (ax - w / 2 + 0.05 + k * 0.27, ay + 0.55, h + 0.16), (0, 0, 1), 0.24, 0.04, "Tabla_Osc")

def pit(rnd, berm_h=0.32):
    """La fosa: el piso de tierra oscura y el bordo de la tierra sacada alrededor (por dentro baja al piso,
    por fuera al suelo). Es poco profunda: no se puede cavar el terreno del juego, así que la hondura la
    hace el bordo."""
    cx, cy, rx, ry = MI_PIT
    patch(cx, cy, rx * 1.05, ry * 1.05, rnd, "Tierra_Osc", z=0.02, n=20, jag=0.08, name="fosa")
    n = 28
    inner, top, outer = [], [], []
    for i in range(n):
        a = i * math.tau / n
        back = max(0.0, math.sin(a))          # hacia atrás (el frente de roca) el bordo baja
        hh = berm_h * (1.0 - 0.75 * back) * rnd.uniform(0.8, 1.15)
        k = 1.0 + rnd.uniform(-0.06, 0.06)
        inner.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, 0.022))
        top.append((cx + math.cos(a) * rx * (1.2 + rnd.uniform(-0.03, 0.03)), cy + math.sin(a) * ry * (1.22 + rnd.uniform(-0.03, 0.03)), hh))
        outer.append((cx + math.cos(a) * rx * (1.42 + rnd.uniform(-0.04, 0.05)), cy + math.sin(a) * ry * (1.5 + rnd.uniform(-0.04, 0.05)), 0.0))
    # las caras van en este orden para que miren hacia arriba (por dentro, hacia la fosa; por fuera, hacia afuera)
    mesh_obj("bordo", inner + top, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], "Tierra")
    mesh_obj("bordo", top + outer, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], "Tierra_Clara")
    chips(cx, cy, rx * 0.8, ry * 0.8, 14, rnd, ("Roca", "Roca_Osc", "Tierra"), 0.03, 0.07, 0.024)

def shaft(rnd):
    """El pique: el hueco negro con el brocal de cuatro troncos."""
    sx, sy = MI_SHAFT; h = 0.36
    mesh_obj("pique", [(sx - h, sy - h, 0.02), (sx + h, sy - h, 0.02), (sx + h, sy + h, 0.02), (sx - h, sy + h, 0.02)], [(0, 1, 2, 3)], "Hueco")
    for (a, b) in (((-h - 0.08, -h - 0.04), (h + 0.08, -h - 0.04)), ((-h - 0.08, h + 0.04), (h + 0.08, h + 0.04))):
        beam((sx + a[0], sy + a[1], 0.07), (sx + b[0], sy + b[1], 0.07), 0.075, "Corteza", verts=7)
    for (a, b) in (((-h - 0.04, -h - 0.1), (-h - 0.04, h + 0.1)), ((h + 0.04, -h - 0.1), (h + 0.04, h + 0.1))):
        beam((sx + a[0], sy + a[1], 0.19), (sx + b[0], sy + b[1], 0.19), 0.07, "Corteza_Osc", verts=7)

WL_Z = 1.05   # el eje del torno

def windlass_posts(rnd):
    """Los dos caballetes del torno (dos patas en A con su solera y un travesaño), a los costados del pique."""
    sx, sy = MI_SHAFT
    for side in (-1, 1):
        x = sx + side * 0.62
        obox((x, sy - 0.45, 0.06), (x, sy + 0.45, 0.06), (0, 0, 1), 0.12, 0.1, "Viga_Osc")
        for dy in (-1, 1):
            obox((x, sy + dy * 0.4, 0.1), (x, sy + dy * 0.04, WL_Z + 0.08), (side, 0, 0), 0.1, 0.09, "Viga")
        obox((x, sy - 0.24, 0.52), (x, sy + 0.24, 0.52), (0, 0, 1), 0.08, 0.07, "Viga_Osc")
        box((0.13, 0.16, 0.06), (x, sy, WL_Z + 0.1), "Viga_Osc")

def windlass(rnd):
    """El rodillo con la manivela de hierro (lo fijo del torno; la soga y el balde van en "Soga")."""
    sx, sy = MI_SHAFT
    beam((sx - 0.74, sy, WL_Z), (sx + 0.74, sy, WL_Z), 0.075, "Corteza", verts=8)
    for side in (-1, 1): cyl(0.068, 0.02, (sx + side * 0.75, sy, WL_Z), "Tronco_Corte", verts=8, rot=(0, math.pi / 2, 0))
    x = sx + 0.8   # la manivela: el brazo y el mango
    box((0.04, 0.05, 0.3), (x, sy, WL_Z - 0.13), "Hierro")
    beam((x, sy, WL_Z - 0.27), (x + 0.2, sy, WL_Z - 0.27), 0.022, "Hierro", verts=5)

def rope_bucket(rnd):
    """La soga enrollada en el rodillo, el tramo que baja y el balde con mineral (todo en "Soga")."""
    sx, sy = MI_SHAFT
    beam((sx - 0.2, sy, WL_Z), (sx + 0.2, sy, WL_Z), 0.1, "Soga", verts=8)
    for k in range(5):
        cyl(0.104, 0.025, (sx - 0.16 + k * 0.08, sy, WL_Z), "Soga", verts=8, rot=(0, math.pi / 2, 0))
    bz = 0.42   # el fondo del balde
    beam((sx + 0.02, sy - 0.1, WL_Z - 0.02), (sx + 0.02, sy, bz + 0.42), 0.018, "Soga", verts=5)
    def bucket():
        lathe([(0.0, 0.0), (0.12, 0.0), (0.15, 0.27), (0.13, 0.27), (0.11, 0.03), (0.0, 0.03)], "Barril", sides=10)
        for z in (0.05, 0.21): cyl(0.135 + z * 0.1, 0.025, (0, 0, z), "Hierro", verts=10)
        for i in range(5):
            a = i * math.tau / 5
            bead(0.05, (math.cos(a) * 0.06, math.sin(a) * 0.06, 0.25), rnd.choice(("Mineral", "Mineral_Rojo", "Oxido")), 0.8)
        tube([(-0.15, 0, 0.26), (-0.1, 0, 0.38), (0.0, 0, 0.42), (0.1, 0, 0.38), (0.15, 0, 0.26)], 0.012, "Hierro", sides=4)
    placed(bucket, (sx + 0.02, sy, bz))

def ramp(rnd):
    """La rampa de tablas: del piso de la fosa sube por encima del bordo de adelante."""
    a = Vector((0.12, -0.28, 0.03)); b = Vector((0.42, -1.6, 0.31))
    t = (b - a).normalized(); side = Vector((0, 0, 1)).cross(t).normalized(); up = t.cross(side).normalized()
    for k in (-1, 0, 1):
        o = side * k * 0.17
        obox(a + o + up * 0.02, b + o + up * 0.02 + t * rnd.uniform(-0.05, 0.05), up, 0.16, 0.04, ("Tabla", "Tabla_Media", "Tabla")[k + 1])
    for f in (0.2, 0.55, 0.88):   # los travesaños de abajo
        p = a + (b - a) * f
        obox(p - side * 0.27 - up * 0.02, p + side * 0.27 - up * 0.02, up, 0.08, 0.04, "Tabla_Osc")

def wheelbarrow(rnd, x, y, yaw):
    """La carretilla de madera: la caja de tablas abierta, la rueda adelante, las dos varas y las patas."""
    def build():
        acc = Acc()
        L, W, H, z0 = 0.62, 0.48, 0.24, 0.32
        acc.board("Tabla_Media", (-L / 2, 0, z0), (L / 2, 0, z0), (0, 0, 1), W, 0.03)
        for sy in (-1, 1):
            acc.board("Tabla", (-L / 2, sy * W / 2, z0 + H / 2), (L / 2 + 0.06, sy * (W / 2 + 0.05), z0 + H / 2), (0, sy, 0.25), H, 0.03)
        acc.board("Tabla_Osc", (L / 2 + 0.05, -W / 2 - 0.04, z0 + H / 2), (L / 2 + 0.05, W / 2 + 0.04, z0 + H / 2), (1, 0, 0.35), H, 0.03)
        acc.board("Tabla_Osc", (-L / 2, -W / 2, z0 + H / 2), (-L / 2, W / 2, z0 + H / 2), (-1, 0, 0), H, 0.03)
        for sy in (-1, 1):   # las varas: de la rueda a los mangos, por debajo de la caja
            acc.board("Viga", (L / 2 + 0.3, sy * 0.13, 0.2), (-L / 2 - 0.42, sy * 0.24, z0 + 0.12), (0, 0, 1), 0.05, 0.05)
            acc.board("Viga_Osc", (-L / 2 + 0.05, sy * 0.2, 0.0), (-L / 2 + 0.08, sy * 0.21, z0), (1, 0, 0), 0.05, 0.05)
        acc.build("carretilla")
        cyl(0.2, 0.06, (L / 2 + 0.3, 0, 0.2), "Madera_Osc", verts=10, rot=(math.pi / 2, 0, 0))
        cyl(0.05, 0.08, (L / 2 + 0.3, 0, 0.2), "Hierro", verts=6, rot=(math.pi / 2, 0, 0))
        def ore():   # unos terrones adentro (van con la "Herrumbre": agotada, la carretilla queda vacía)
            for i in range(4):
                bead(0.07, (-0.15 + i * 0.1, rnd.uniform(-0.1, 0.1), z0 + 0.07), rnd.choice(("Mineral", "Mineral_Osc", "Mineral_Rojo")), 0.75)
        named("Herrumbre", ore)
    placed(build, (x, y, 0.0), yaw)

def pick(P, yaw, lean):
    """Un pico apoyado: el cabo y la cabeza curva de hierro arriba."""
    def b():
        L = 0.95
        obox((0, 0, 0), (0, 0, L), (1, 0, 0), 0.04, 0.04, "Madera")
        tube([(-0.3, 0, L - 0.12), (-0.15, 0, L - 0.02), (0, 0, L + 0.01), (0.15, 0, L - 0.02), (0.3, 0, L - 0.12)], [0.012, 0.025, 0.035, 0.025, 0.012], "Hierro", sides=5)
    placed(b, P, yaw, tilt=(lean, 0.0))

def shovel(P, yaw, lean):
    def b():
        obox((0, 0, 0.3), (0, 0, 1.15), (1, 0, 0), 0.035, 0.035, "Madera")
        obox((-0.06, 0, 1.12), (0.06, 0, 1.12), (0, 1, 0), 0.03, 0.03, "Madera_Osc")
        mesh_obj("pala", [(-0.12, 0, 0.32), (0.12, 0, 0.32), (0.11, 0.0, 0.06), (0, 0, 0.0), (-0.11, 0.0, 0.06)], [(0, 1, 2, 3, 4)], "Hierro")
        mesh_obj("pala", [(-0.12, 0, 0.32), (0.12, 0, 0.32), (0.11, 0.0, 0.06), (0, 0, 0.0), (-0.11, 0.0, 0.06)], [(4, 3, 2, 1, 0)], "Hierro")
    placed(b, P, yaw, tilt=(lean, 0.0))

def sledge(P, yaw, lean):
    def b():
        obox((0, 0, 0), (0, 0, 0.8), (1, 0, 0), 0.04, 0.04, "Madera")
        box((0.22, 0.09, 0.09), (0, 0, 0.82), "Hierro")
    placed(b, P, yaw, tilt=(lean, 0.0))

def shed(rnd, full=True):
    """El tinglado abierto: cuatro postes (los de adelante más altos), las soleras, el techo de tablas
    que cae hacia atrás, una baranda atrás; con las herramientas apoyadas en la baranda."""
    x0, x1, y0, y1 = MI_SHED
    hf, hb = 1.95, 1.65
    for (x, y, h) in ((x0, y0, hf), (x1, y0, hf), (x0, y1, hb), (x1, y1, hb)):
        obox((x, y, 0.0), (x, y, h + 0.08), (0, -1, 0), 0.13, 0.13, "Poste")
    for (y, h) in ((y0, hf), (y1, hb)):
        obox((x0 - 0.2, y, h), (x1 + 0.2, y, h), (0, 0, 1), 0.12, 0.12, "Viga")
    for x in (x0, x1):
        obox((x, y0 - 0.15, hf + 0.1), (x, y1 + 0.15, hb + 0.1), (0, 0, 1), 0.1, 0.1, "Viga_Osc")
        obox((x, y0 + 0.05, hf - 0.45), (x, y0 + 0.5, hf - 0.02), (1, 0, 0), 0.08, 0.06, "Viga_Osc")   # el jabalcón
    if not full: return
    acc = Acc()
    nb = 8; span = (x1 - x0) + 0.5
    for k in range(nb):   # las tablas del techo, de adelante hacia atrás
        x = x0 - 0.25 + (k + 0.5) * span / nb
        dz = rnd.uniform(-0.01, 0.015)
        acc.board(rnd.choice(("Tabla", "Tabla_Media", "Tabla_Osc")), (x, y0 - 0.12, hf + 0.18 + dz), (x, y1 + 0.25 + rnd.uniform(-0.08, 0.05), hb + 0.18 + dz),
                  (0, 0.3 * (hf - hb) / (y1 - y0), 1), span / nb * 0.95, 0.035)
    acc.build("techo")
    obox((x0, y1, 0.85), (x1, y1, 0.85), (0, -1, 0), 0.08, 0.07, "Viga_Osc")   # la baranda de atrás
    obox((x0, y1, 0.35), (x1, y1, 0.35), (0, -1, 0), 0.08, 0.07, "Viga_Osc")
    pick((x0 + 0.3, y1 - 0.42, 0.0), 0.0, -0.32)
    shovel((x0 + 0.62, y1 - 0.38, 0.0), 0.2, -0.3)
    pick((x0 + 0.9, y1 - 0.4, 0.0), 0.1, -0.3)
    sledge((x0 + 1.05, y1 - 0.3, 0.0), -0.2, -0.27)
    for i, (x, y) in enumerate(((x0 + 0.55, y0 + 0.45), (x0 + 0.8, y0 + 0.62))):   # un par de leños cortos (cuñas para entibar)
        beam((x, y, 0.08), (x + 0.5, y + 0.05, 0.08), 0.075, "Corteza_Osc" if i else "Corteza", verts=7)

def yuyos(rnd):
    cx, cy, rx, ry = MI_PIT
    spots = [(cx + rnd.uniform(-rx, rx) * 0.8, cy + rnd.uniform(-ry, ry) * 0.8) for _ in range(9)]
    spots += [(-2.6, -0.4), (-2.2, 0.55), (-2.85, -1.4), (1.45, 0.7), (1.35, -0.6), (-1.6, -1.75), (0.95, -1.8), (-0.4, 0.95),
              (-0.25, -1.7), (2.95, 0.4), (1.25, 1.2), (-2.1, 1.05), (2.2, 0.3)]
    for (x, y) in spots:
        if math.hypot(x - MI_SHAFT[0], y - MI_SHAFT[1]) < 0.45: continue
        tuft(x, y, rnd.uniform(0.35, 0.62), rnd, mats=("Pasto", "Oliva", "Yuyo_Seco", "Pasto_Osc"), blades=7, spread=0.18)

def ore_lumps(rnd):
    """Los terrones oxidados sueltos al pie del frente y en la fosa (van con la "Herrumbre")."""
    for (x, y, r) in ((0.3, 1.12, 0.13), (1.15, 1.08, 0.12), (0.72, 0.98, 0.09), (-0.05, 0.62, 0.08), (0.95, 0.35, 0.07),
                      (-1.6, 0.25, 0.08), (0.45, 0.2, 0.06)):
        lump((x, y, 0.012), r, rnd, rust=0.6)

def mina_hierro():
    rnd = random.Random(931)
    trodden(-0.2, -0.3, 3.0, 2.15, rnd, mat="Tierra")
    solid(lambda: (rock_face(rnd), adit(rnd), shed(rnd)))
    pit(rnd)
    shaft(rnd)
    windlass_posts(rnd); windlass(rnd)
    named("Soga", lambda: rope_bucket(rnd))
    ramp(rnd)
    wheelbarrow(rnd, -2.35, -1.75, 2.6)
    named("Herrumbre", lambda: ore_lumps(rnd))
    named("Yuyos", lambda: yuyos(rnd))
    for (x, y, h) in ((-2.95, 0.2, 0.3), (2.95, -0.6, 0.28), (-2.9, -2.1, 0.25), (3.0, 1.0, 0.3), (1.6, 2.6, 0.32)):
        tuft(x, y, h, rnd)
    bb = SOLID["mina_hierro"]
    mesa = (MI_ORE[0], bb[1] - 0.13)
    toca = (mesa[0], mesa[1] - 0.9)
    empty("Mesa", (mesa[0], mesa[1], 0.0))
    empty("Toca", (toca[0], toca[1], 0.0))
    INFO["mina_hierro"] = {"mesa": mesa, "toca": toca, "pilas": MI_PILAS}

def armazon_mina_hierro():
    """La etapa del medio: la fosa cavada con el bordo, el marco del socavón contra un lomo de tierra con
    dos rocas, los caballetes del torno sobre el pique, las estacas con la soga y la pila de troncos."""
    rnd = random.Random(931)
    trodden(-0.2, -0.3, 3.0, 2.15, rnd, mat="Tierra")
    pit(rnd, berm_h=0.38)
    shaft(rnd)
    windlass_posts(rnd)
    crag((-1.0, 2.05, 0.0), (1.7, 0.75, 0.85), "Tierra", rnd, n=20, jit=0.1, sink=0.25, yaw=0.0, tilt=0.0)
    for (x, y, s) in ((-2.4, 1.6, (0.55, 0.6, 0.7)), (0.4, 1.75, (0.5, 0.5, 0.75))):
        crag((x, y, 0.0), s, "Roca", rnd, n=16)
    adit(rnd, full=False)
    stakes = [(-2.9, 0.2), (-2.9, -2.2), (0.0, -2.35), (2.9, -2.2), (2.9, 0.2), (2.9, 2.4)]   # abierta atrás (el lomo)
    for (x, y) in stakes:
        beam((x, y, 0.0), (x, y, 0.62), 0.04, "Poste", verts=5)
    for a, b in zip(stakes, stakes[1:]):
        beam((a[0], a[1], 0.5), (b[0], b[1], 0.5), 0.012, "Soga", verts=4)
    for i, (dx, z) in enumerate(((0, 0.11), (0.23, 0.11), (0.46, 0.11), (0.115, 0.31), (0.345, 0.31), (0.23, 0.5))):   # la pila de troncos
        beam((1.85 + dx, 0.95, z), (1.85 + dx + 0.05, 2.25, z), 0.11, "Corteza" if i % 2 else "Corteza_Osc", verts=7)
        cyl(0.1, 0.02, (1.85 + dx, 0.94, z), "Tronco_Corte", verts=7, rot=(math.pi / 2, 0, 0))
    chips(1.2, 0.6, 0.6, 0.4, 8, rnd, ("Lena_Cara", "Tierra_Clara"), 0.02, 0.05)

# ═══════════════════════════════════════════════════════════════════════════
#  La pila de mineral (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
def pila_mineral():
    """Los terrones de mineral sobre una bandeja de tablas ("Base"): una cama de tres y tres y tres
    (Capa_00…02, tres por fila, de adelante hacia atrás), encima dos y dos (03, 04) y uno arriba (05)."""
    rnd = random.Random(951)
    for k, y in enumerate((-0.22, 0.0, 0.22)):   # el fondo de tres tablas
        box((0.98, 0.21, 0.025), (0.0, y, 0.0125), ("Tabla_Media", "Tabla", "Tabla_Media")[k])
    for sy in (-1, 1): box((1.02, 0.04, 0.06), (0.0, sy * 0.33, 0.03), "Tabla_Osc")
    for sx in (-1, 1):
        box((0.04, 0.7, 0.06), (sx * 0.49, 0.0, 0.03), "Tabla_Osc")
        box((0.05, 0.22, 0.04), (sx * 0.53, 0.0, 0.05), "Tabla_Osc")   # las agarraderas
    # la altura de cada capa va fija (los terrones son gordos y las filas se tocan: apilados por contacto,
    # cada fila se subía a la de adelante): la cama en la bandeja, 03 y 04 en los huecos, 05 arriba de todo
    floor_z = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.12, 4: 0.12, 5: 0.24}
    plan = [[(-0.3, -0.19), (0.0, -0.2), (0.3, -0.18)],
            [(-0.31, 0.01), (0.01, 0.0), (0.3, 0.02)],
            [(-0.3, 0.2), (0.0, 0.21), (0.31, 0.19)],
            [(-0.16, -0.09), (-0.15, 0.12)],
            [(0.16, -0.1), (0.15, 0.11)],
            [(0.0, 0.01)]]
    for k, items in enumerate(plan):
        def layer(items=items, k=k):
            for (x, y) in items:
                r = rnd.uniform(0.13, 0.15) if k < 5 else 0.14
                x += rnd.uniform(-0.01, 0.01); y += rnd.uniform(-0.01, 0.01)
                z = 0.025 + floor_z[k]
                lump((x, y, z), r, rnd, rust=0.7, name="Capa_%02d" % k, sink=0.02)
        named("Capa_%02d" % k, layer)

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"veta_hierro": veta_hierro, "mina_hierro": mina_hierro, "armazon_mina_hierro": armazon_mina_hierro,
          "pila_mineral": pila_mineral}
# las capas de la pila y los nodos que el juego prende o apaga quedan aparte
KEEP = ("Capa_", "Herrumbre", "Piedras_herrumbre", "Soga", "Yuyos")
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base"), "Herrumbre", "Piedras_herrumbre", "Soga" y "Yuyos". Los vacíos ("Mesa", "Toca") quedan como
    están."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        base = o.name.split(".")[0]
        key = base if base.startswith(KEEP) else name
        groups.setdefault(key, []).append(o)
    tris = 0
    per = {}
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
        t = sum(len(f.vertices) - 2 for f in p.data.polygons)
        tris += t; per[p.name] = t
        if p.name != key and p.name != "Base": print("AVISO: el nodo", key, "quedó como", p.name)
    for o in bpy.context.scene.objects:
        if o.type == "EMPTY" and "." in o.name: print("AVISO: el vacío", o.name, "tiene sufijo")
    TRIS[name] = tris
    print("MINA", name, "triangulos", tris, "por nodo", per)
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
        print("  nodo %-18s %-6s Godot (%.2f, %.2f, %.2f)" % (o.name, o.type, p.x, p.z, -p.y))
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
        e["solido_blender"] = [round(v, 3) for v in bb]
        if n in INFO:
            for k, v in INFO[n].items():
                if isinstance(v, dict): e[k] = {kk: [round(c, 3) for c in vv] for kk, vv in v.items()}
                elif isinstance(v, (int, float)): e[k] = v
                else: e[k] = [round(c, 3) for c in v]
    for n, t in TRIS.items(): old.setdefault(n, {})["tris"] = t
    json.dump(old, open(MEDIDAS, "w"), indent=1)

def show(objs, names, on):
    for o in objs:
        if o.name.split(".")[0] in names: o.hide_render = not on; o.hide_set(not on)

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
        for j, k in enumerate((1, 3)):
            new = load(name, offset=(-(2 - j) * w, 0, 0))
            for o in new:
                if o.name.startswith("Capa_") and int(o.name[5:7]) >= k: o.hide_render = True; o.hide_set(True)
            extra += [o for o in new if o.type == "MESH"]
        shoot(os.path.join(SHOTS, name + "_capas.png"), meshes + extra, (0.6, -1.15, 0.8), lens=50, res=(1100, 550), margin=0.95)
        return
    if name.startswith("armazon_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), res=(900, 675), margin=0.95)
        return
    if name == "veta_hierro":
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), res=(900, 675), margin=0.95)
        show(objs, ("Herrumbre", "Piedras_herrumbre"), False)
        shoot(os.path.join(SHOTS, name + "_agotada_juego.png"), meshes, (0.0, -1.0, 1.0), res=(900, 675), margin=0.95)
        return
    # la mina: normal (sin yuyos) y agotada (sin óxido ni soga, con yuyos)
    show(objs, ("Yuyos",), False)
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_34izq.png"), meshes, (-0.85, -1.15, 0.7), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    show(objs, ("Herrumbre", "Soga"), False); show(objs, ("Yuyos",), True)
    shoot(os.path.join(SHOTS, name + "_agotada_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_agotada_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)
    show(objs, ("Herrumbre", "Soga"), True); show(objs, ("Yuyos",), False)
    # arriba, ortográfica: el sólido (rojo), la Mesa y donde se para (verde), la pila (azul)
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
    # junto al ahumadero y a la carbonera (la escala)
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    others = []
    for (n, x) in (("ahumadero", -7.5), ("veta_hierro", 6.5)):
        if os.path.exists(os.path.join(folder, n + ".glb")): others += load(n, folder=folder, offset=(x, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "mina_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.7), res=(1600, 700), margin=0.6)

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
            if "radio" in e: line += ", radio %.2f" % e["radio"]
            for k, p in e.get("pilas", {}).items(): line += ", pila %s (%.2f, 0, %.2f)" % (k, p[0], -p[1])
            print(line)
