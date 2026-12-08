# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el corral de las cabras con la mesa del queso (docs/referencias/animales/cabras_1.jpg: paneles
#  Goat pen, Construction stages, The goatherd at work, Winter, Goods e Icons). Se copia la IMAGEN, no el
#  texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_cabras.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                    (todas, con fotos)
#    … -- assets/buildings/salmar render pila_leche         (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_cabras_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca, Ordene, Comedero, Puerta, el patio y las dos pilas) quedan también en
#  <fotos>/medidas.json.
#
#  - corral_cabras:          un corral abierto, NO una casa (y distinto del corral de los bueyes, que tiene
#                            postes escuadrados, varas lisas y un cobertizo de paja a dos aguas): una cerca de
#                            postes redondos torcidos y dos varas partidas (~6 × 5 m) con el hueco de la
#                            tranquera adelante a la izquierda; atrás, un alero bajo de lajas de corteza gris
#                            a un agua (alto adelante, bajo atrás) sobre seis postes, sin pared al frente, con
#                            la pared de troncos atrás y al costado izquierdo, el pesebre de varillas con el
#                            heno y el tronco ahuecado del agua; adelante a la derecha, adentro de la cerca, el
#                            rincón del queso: un alerito de paja (sobre un poste suelto y tres de la cerca, más
#                            altos) sobre la mesa con el balde de leche, los moldes de mimbre con la cuajada, la
#                            prensa (el molde, la tapa y la piedra, entre dos parantes) y el estante con las
#                            ruedas de queso amarillo pálido de corteza ocre. En el patio, el banquito de ordeñar
#                            con su balde, tierra pisada y paja suelta. SIN cabras (el juego pone las suyas).
#                            Vacíos: "Mesa" (la mesa del queso, adonde mira el quesero), "Toca" (0,7 m detrás
#                            de la mesa, del lado del patio: donde se para, mirando a −Y, a la cámara),
#                            "Ordene" (el banquito: donde se sienta el cabrero a ordeñar), "Comedero" (delante
#                            del pesebre: donde se dejan las gavillas en invierno) y "Puerta" (el hueco de la
#                            tranquera, en la línea de la cerca).
#  - armazon_corral_cabras:  la etapa del medio del panel 2: los postes de la cerca y algunas varas, los
#                            postes y las vigas del alero sin techo, los postes del alerito; nada más.
#  - pila_leche:             baldes de madera con leche blanca sobre una tarima de tablas ("Base");
#                            Capa_00 … 05, cada una apoyada en las de abajo (las de arriba sobre tablones
#                            cruzados encima de los baldes). La del queso ya existe (pila_queso.glb).
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot), el origen en el suelo en el centro
#  de la cerca. No depende de ningún otro script: los ayudantes están copiados de salmar_ahumadero.py.
#
#  El sólido: el corral tiene DOS bultos separados (el alero atrás a la izquierda y el rincón del queso
#  adelante a la derecha); un solo rectángulo que los junte tapa todo el patio. Por eso "solido_blender" es
#  el del alero (la pared de atrás, el pesebre y el bebedero: lo que no se pisa), "solido_queso_blender" el
#  del rincón (la mesa y el estante) y "solidos_blender" los dos juntos en una lista. La cerca no es sólida:
#  a las cabras las encierra "patio" ([xmin, ymin, xmax, ymax], adentro de la cerca con 0,3 m de margen, sin
#  el rincón del queso ni la franja del pesebre y el bebedero).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix, Quaternion

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_cabras_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_ahumadero.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15), "Hierro": (0.25, 0.24, 0.24),
    # la cerca: varas partidas, marrón cálido (el corral de los bueyes las tiene lisas y claras)
    "Vara": (0.55, 0.38, 0.22), "Vara_Osc": (0.44, 0.30, 0.17), "Vara_Clara": (0.64, 0.46, 0.28),
    # el techo del alero: lajas de corteza gris parduzca oscura
    "Laja": (0.33, 0.28, 0.24), "Laja_Osc": (0.25, 0.21, 0.18), "Laja_Clara": (0.40, 0.35, 0.30),
    # la paja del alerito y la suelta, el heno del pesebre
    "Paja": (0.80, 0.66, 0.36), "Paja_Osc": (0.66, 0.52, 0.27), "Heno": (0.74, 0.62, 0.30), "Heno_Osc": (0.58, 0.48, 0.22),
    # el agua, la leche, la cuajada y el queso
    "Agua": (0.34, 0.52, 0.62), "Leche": (0.95, 0.94, 0.90), "Cuajada": (0.96, 0.95, 0.89),
    "Queso": (0.97, 0.83, 0.42), "Queso_Corteza": (0.82, 0.56, 0.20),
    "Mimbre": (0.72, 0.56, 0.32), "Mimbre_Osc": (0.56, 0.42, 0.22),
    "Balde": (0.58, 0.40, 0.23), "Aro": (0.30, 0.26, 0.22),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal
FINISH = {"Agua": (0.15, 0.0), "Leche": (0.45, 0.0), "Cuajada": (0.6, 0.0), "Queso": (0.6, 0.0), "Aro": (0.6, 0.3)}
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


def tierra(cx, cy, a, b, rnd, mat="Tierra", n=32, p=3.5, z=0.008):
    """La tierra pisada con forma de rectángulo de esquinas redondas (una superelipse), con el borde comido."""
    ring = []
    for i in range(n):
        t = i * math.tau / n; c, s = math.cos(t), math.sin(t)
        k = 1.0 + rnd.uniform(-0.06, 0.06)
        ring.append((cx + a * k * math.copysign(abs(c) ** (2 / p), c), cy + b * k * math.copysign(abs(s) ** (2 / p), s), z + rnd.uniform(0, 0.004)))
    mesh_obj("tierra", [(cx, cy, z + 0.004)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def extrude_x(profile, x0, x1, mat, name="perfil"):
    """Un perfil (y, z) cerrado, estirado a lo largo de X de x0 a x1, con las dos tapas."""
    n = len(profile)
    vs = [(x0, y, z) for (y, z) in profile] + [(x1, y, z) for (y, z) in profile]
    fs = [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n; fs.append((i, j, n + j, n + i))
    o = mesh_obj(name, vs, fs, mat); _fix_normals(o)
    return o

def hoop(rin, rout, z0, z1, mat="Aro", sides=10):
    """Un aro (una banda cerrada, sin tapas que tapen lo de adentro)."""
    return lathe([(rin, z0), (rout, z0), (rout, z1), (rin, z1), (rin, z0)], mat, sides=sides, name="aro")

# ── El sólido (lo que no se pisa): se mide de lo que se arma, por bulto ─────
SOLID = {}       # pieza → [xmin, ymin, xmax, ymax] (Blender): el del alero
BULTOS = {}      # (pieza, bulto) → [xmin, ymin, xmax, ymax]
CUR = {"name": None}

def solid(fn, part="alero"):
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
    bb = BULTOS.setdefault((CUR["name"], part), [1e9, 1e9, -1e9, -1e9])
    for o in set(bpy.context.scene.objects) - before:
        if o.type != "MESH": continue
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            bb[0] = min(bb[0], p.x); bb[1] = min(bb[1], p.y); bb[2] = max(bb[2], p.x); bb[3] = max(bb[3], p.y)
    return out

INFO = {}

# ═══════════════════════════════════════════════════════════════════════════
#  El corral
# ═══════════════════════════════════════════════════════════════════════════
FX, FY = 3.0, 2.5                       # la cerca (medio ancho y medio fondo, al eje de los postes)
GATE = (-1.45, -0.45)                   # los dos postes de la tranquera (el hueco entre ellos)
RAIL_Z = (0.42, 0.86)                   # las dos varas
# el alero: tres postes adelante (altos) y tres atrás (bajos), a un agua hacia atrás
LT_X = (-3.0, -1.0, 0.95)
LT_YF, LT_YB = 0.95, 2.5
LT_HF, LT_HB = 2.0, 1.38
LT_PLATE = 0.12
def lt_z(y):
    """La cara de arriba de las vigas (donde apoyan los cabios) en cada y."""
    zf, zb = LT_HF + LT_PLATE, LT_HB + LT_PLATE
    return zf + (y - LT_YF) * (zb - zf) / (LT_YB - LT_YF)
# el rincón del queso: los postes del alerito (los de adelante son de la cerca)
QX = (1.5, 3.0)
QYF, QYB = -2.5, -1.15
QHF, QHB = 2.25, 1.95
def q_z(y):
    zf, zb = QHF + 0.1, QHB + 0.1
    return zf + (y - QYF) * (zb - zf) / (QYB - QYF)
TABLE = (2.03, -2.1)                    # el centro de la mesa (1,15 × 0,56, arriba a 0,80)
TABLE_TOP = 0.80
STOOL = (-0.15, -0.55)
RACK_X = (-2.75, -1.25)
TROUGH = (-0.75, 0.65, 2.02)            # x0, x1, y del tronco ahuecado
PILAS = {"leche": (3.85, -1.95, 1.1, 0.8), "queso": (3.85, -0.95, 1.1, 0.8)}   # afuera, a la derecha del rincón

FRONT_L = [(-3.0, -2.5), (-2.2, -2.5), (GATE[0], -2.5)]
FRONT_R = [(GATE[1], -2.5), (0.5, -2.5), (1.5, -2.5), (2.25, -2.5), (3.0, -2.5)]
RIGHT = [(3.0, -2.5), (3.0, -1.85), (3.0, QYB), (3.0, -0.25), (3.0, 0.7), (3.0, 1.6), (3.0, 2.5)]
BACK = [(3.0, 2.5), (2.0, 2.5), (0.95, 2.5)]
LEFT = [(-3.0, -2.5), (-3.0, -1.6), (-3.0, -0.7), (-3.0, 0.2), (-3.0, 0.95)]
SIDES = (FRONT_L, FRONT_R, RIGHT, BACK, LEFT)
LT_POLES = {(x, y) for x in LT_X for y in (LT_YF, LT_YB)}
AWNING_POSTS = {(QX[0], QYF): QHF, (QX[1], QYF): QHF, (QX[0], QYB): QHB, (QX[1], QYB): QHB}

def fence_posts(rnd, full=True):
    """Los postes redondos de la cerca, torcidos y desparejos (los del alero los pone el alero; los del
    alerito son más altos y los de la tranquera más gruesos)."""
    pts = []
    for side in SIDES:
        for p in side:
            if p not in pts: pts.append(p)
    pts.append((QX[0], QYB))   # el poste suelto del alerito
    for (x, y) in pts:
        if (x, y) in LT_POLES: continue
        if (x, y) in AWNING_POSTS: h, r = AWNING_POSTS[(x, y)], 0.075
        elif x in GATE and y == -2.5: h, r = 1.32, 0.085
        else: h, r = 1.08 + rnd.uniform(-0.06, 0.07), 0.062 + rnd.uniform(-0.008, 0.01)
        o = cyl(r, h, (x, y, h / 2 - 0.03), rnd.choice(("Poste", "Corteza", "Corteza_Osc")), verts=7)
        o.rotation_euler = (rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04), rnd.uniform(0, 3))
        cyl(r * 0.9, 0.02, (x, y, h - 0.03 + 0.008), "Tronco_Corte", verts=7)

def split_rail(P0, P1, z, rnd):
    """Una vara partida (rústica, de sección despareja) de un poste al otro, pasada unos centímetros."""
    a = Vector((P0[0], P0[1], 0)); b = Vector((P1[0], P1[1], 0)); d = (b - a).normalized()
    a = a - d * rnd.uniform(0.06, 0.13); b = b + d * rnd.uniform(0.06, 0.13)
    a.z = z + rnd.uniform(-0.035, 0.035); b.z = z + rnd.uniform(-0.035, 0.035)
    m = (a + b) / 2; m.z -= rnd.uniform(0.0, 0.02); m += Vector((-d.y, d.x, 0)) * rnd.uniform(-0.02, 0.02)
    tube([a, m, b], [0.05, 0.055, 0.048], rnd.choice(("Vara", "Vara", "Vara_Osc", "Vara_Clara")), sides=5,
         sx=rnd.uniform(0.9, 1.1), sy=0.62, ref=(0, 0, 1), name="vara")

def fence_rails(rnd, which=None):
    for si, side in enumerate(SIDES):
        for i in range(len(side) - 1):
            for k, z in enumerate(RAIL_Z):
                if which is not None and not which(si, i, k): continue
                split_rail(side[i], side[i + 1], z, rnd)

def leanto_frame(rnd, rafters=True):
    """Los postes del alero, las dos vigas (adelante alta, atrás baja) y los cabios."""
    for x in LT_X:
        for (y, h) in ((LT_YF, LT_HF), (LT_YB, LT_HB)):
            o = cyl(0.082, h, (x, y, h / 2), rnd.choice(("Poste", "Corteza_Osc")), verts=7)
            o.rotation_euler = (rnd.uniform(-0.025, 0.025), rnd.uniform(-0.025, 0.025), rnd.uniform(0, 3))
    for (y, h) in ((LT_YF, LT_HF), (LT_YB, LT_HB)):
        obox((LT_X[0] - 0.22, y, h + LT_PLATE / 2 - 0.01), (LT_X[-1] + 0.22, y + rnd.uniform(-0.02, 0.02), h + LT_PLATE / 2 - 0.01),
             (0, 0, 1), 0.13, LT_PLATE, "Viga")
    if not rafters: return
    for x in (-3.0, -2.0, -1.0, 0.0, 0.95):
        y0, y1 = LT_YF - 0.32, LT_YB + 0.28
        obox((x, y0, lt_z(y0) + 0.045), (x, y1, lt_z(y1) + 0.045), (0, -(lt_z(1) - lt_z(0)), 1), 0.09, 0.09, "Viga_Osc")

def leanto_roof(rnd):
    """Las lajas de corteza: dos capas (la de arriba tapa las juntas de la de abajo), cada laja algo
    torcida sobre su largo y de tono desparejo."""
    k = lt_z(1) - lt_z(0)
    nr = Vector((0, -k, 1)).normalized()
    y0, y1 = LT_YF - 0.45, LT_YB + 0.38
    acc = Acc()
    for layer, (off, x0) in enumerate(((0.115, -3.28), (0.15, -3.13))):
        x = x0
        while x < 1.25:
            w = rnd.uniform(0.27, 0.34)
            a = Vector((x + rnd.uniform(-0.03, 0.03), y0 + rnd.uniform(-0.06, 0.04), 0)); b = Vector((x + rnd.uniform(-0.04, 0.04), y1 + rnd.uniform(-0.04, 0.06), 0))
            a.z = lt_z(a.y) + off; b.z = lt_z(b.y) + off
            t = (b - a).normalized()
            n = Quaternion(t, rnd.uniform(-0.14, 0.14)) @ nr
            acc.board(rnd.choice(("Laja", "Laja", "Laja_Osc", "Laja_Clara")), a, b, n, w if layer == 0 else w * 0.75, 0.035)
            x += 0.3
    # dos varas que las sujetan, atadas a los cabios
    for yy in (LT_YF + 0.1, LT_YB - 0.25):
        acc.board("Vara_Osc", (LT_X[0] - 0.3, yy, lt_z(yy) + 0.2), (LT_X[-1] + 0.3, yy, lt_z(yy) + 0.2), nr, 0.06, 0.06)
    acc.build("laja")

def leanto_walls(rnd):
    """La pared de atrás: troncos partidos acostados, hasta 1,1 m (arriba queda la rendija)."""
    for i in range(6):
        z = 0.1 + i * 0.18
        tube([(LT_X[0] - 0.05, LT_YB - 0.07, z), (LT_X[-1] + 0.06, LT_YB - 0.07, z + rnd.uniform(-0.02, 0.02))], 0.095,
             rnd.choice(("Corteza", "Corteza_Osc", "Poste")), sides=6, sx=1.0, sy=0.6, ref=(0, 0, 1), name="tronco")

def leanto_side(rnd):
    """La pared del costado izquierdo, más baja (va sobre la línea de la cerca: no cuenta para el sólido)."""
    for i in range(4):
        z = 0.1 + i * 0.18
        tube([(LT_X[0] + 0.06, LT_YF - 0.05, z), (LT_X[0] + 0.06, LT_YB - 0.1, z + rnd.uniform(-0.02, 0.02))], 0.09,
             rnd.choice(("Corteza", "Corteza_Osc", "Poste")), sides=6, sx=1.0, sy=0.6, ref=(0, 0, 1), name="tronco")

def hay_rack(rnd):
    """El pesebre de varillas contra la pared de atrás: la vara de abajo apoyada en la pared, la de arriba
    adelante sobre dos patas, las varillas inclinadas entre las dos y el heno adentro (asoma arriba)."""
    x0, x1 = RACK_X
    yb, zb = LT_YB - 0.17, 0.45
    yf, zf = LT_YB - 0.62, 1.15
    for x in (x0, x1):
        beam((x, yf, 0.0), (x, yf, zf + 0.06), 0.04, "Poste", verts=6)
        obox((x, yb, zb), (x, yf, zf), (1, 0, 0), 0.05, 0.05, "Viga_Osc")
        obox((x, yb + 0.05, zb - 0.03), (x, yf, zb - 0.03), (0, 0, 1), 0.05, 0.05, "Viga_Osc")
    obox((x0 - 0.06, yf, zf), (x1 + 0.06, yf, zf), (0, 0, 1), 0.07, 0.06, "Viga")
    obox((x0 - 0.04, yb, zb), (x1 + 0.04, yb, zb), (0, 0, 1), 0.06, 0.06, "Viga")
    obox((x0, (yb + yf) / 2 + 0.03, zb - 0.06), (x1, (yb + yf) / 2 + 0.03, zb - 0.06), (0, 0, 1), 0.5, 0.03, "Tabla_Osc")   # el fondo
    acc = Acc()
    n = int((x1 - x0) / 0.12)
    for i in range(1, n):
        x = x0 + i * (x1 - x0) / n + rnd.uniform(-0.01, 0.01)
        acc.board(rnd.choice(("Vara", "Vara_Clara")), (x, yb, zb - 0.02), (x, yf, zf + 0.02), (0, 1, 0.6), 0.032, 0.022)
    acc.build("varilla")
    for i in range(5):   # el heno: llena la cuña y asoma por arriba y entre las varillas
        x = x0 + 0.15 + i * (x1 - x0 - 0.3) / 4 + rnd.uniform(-0.05, 0.05)
        crag((x, yb - 0.17, zb - 0.05), (0.2, 0.17, 0.32 + rnd.uniform(0, 0.08)), rnd.choice(("Heno", "Heno", "Heno_Osc")), rnd, n=14, jit=0.25, sink=0.0, tilt=0.1)

def hay_fallen(rnd):
    x0, x1 = RACK_X; yf = LT_YB - 0.62
    for i in range(3):   # lo que se cayó abajo del pesebre (se pisa: no es sólido)
        x = x0 + 0.25 + i * 0.5 + rnd.uniform(-0.1, 0.1)
        crag((x, yf - 0.05 + rnd.uniform(-0.05, 0.1), 0.0), (0.25, 0.18, 0.05), rnd.choice(("Heno", "Heno_Osc")), rnd, n=12, jit=0.2, sink=0.3)

def trough(rnd):
    """El bebedero: un tronco ahuecado acostado, cortado plano arriba, con las puntas enteras y el agua."""
    x0, x1, yc = TROUGH
    R, r, cz = 0.21, 0.155, 0.19
    outer = [math.radians(a) for a in range(160, 381, 22)]
    inner = outer[::-1]
    U = [(yc + R * math.cos(a), cz + R * math.sin(a)) for a in outer] + [(yc + r * math.cos(a), cz + r * math.sin(a)) for a in inner]
    extrude_x(U, x0 + 0.08, x1 - 0.08, "Corteza_Osc", name="bebedero")
    end = [(yc + R * math.cos(a), cz + R * math.sin(a)) for a in outer]
    extrude_x(end, x0, x0 + 0.08, "Corteza_Osc", name="bebedero")
    extrude_x(end, x1 - 0.08, x1, "Corteza_Osc", name="bebedero")
    top = cz + R * math.sin(math.radians(20))
    for xx in (x0 + 0.004, x1 - 0.004):   # las caras del corte en las puntas, claras
        box((0.01, 2 * R * 0.9, 0.012), (xx, yc, top - 0.004), "Tronco_Corte")
    box((x1 - x0 - 0.17, 2 * 0.146, 0.01), ((x0 + x1) / 2, yc, cz + 0.025), "Agua")
    for xx in (x0 + 0.25, x1 - 0.25):    # dos cuñas que lo calzan
        box((0.1, 0.12, 0.06), (xx, yc - R * 0.85, 0.03), "Tabla_Osc", rot=(0, 0, 0.2))

def bucket(h=0.25, rb=0.11, rt=0.13, milk=0.84, mat="Balde", sides=10):
    """Un balde de duelas (las facetas son las duelas) con dos aros y la leche adentro; apoyado en z = 0."""
    lathe([(0, 0.0), (rb, 0.0), (rb + 0.006, 0.012), (rt, h), (rt - 0.011, h), (rt - 0.016, h * milk - 0.004), (0, h * milk - 0.004)], mat, sides=sides, name="balde")
    def rr(z): return rb + 0.006 + (rt - rb - 0.006) * (z - 0.012) / (h - 0.012)
    for z in (h * 0.22, h * 0.78):
        hoop(rr(z) - 0.003, rr(z) + 0.006, z - 0.012, z + 0.012, "Aro", sides)
    cyl(rr(h * milk) - 0.014, 0.004, (0, 0, h * milk), "Leche", verts=sides)

def mold(curd=True, r=0.085, h=0.09):
    """Un molde redondo de mimbre con la cuajada blanca asomando, abombada."""
    lathe([(0, 0), (r - 0.006, 0), (r, h), (r - 0.01, h), (r - 0.012, h - 0.015), (0, h - 0.015)], "Mimbre", sides=10, name="molde")
    for z in (h * 0.3, h * 0.7): hoop(r - 0.004, r + 0.003, z - 0.008, z + 0.008, "Mimbre_Osc", 10)
    if curd:
        lathe([(0, h - 0.016), (r - 0.013, h - 0.016), (r - 0.02, h + 0.008), (r * 0.5, h + 0.02), (0, h + 0.024)], "Cuajada", sides=10, name="cuajada")

def wheel(r=0.11, h=0.075):
    """Una rueda de queso amarillo pálido con la corteza ocre en el canto."""
    lathe([(0, 0), (r - 0.012, 0), (r, 0.012), (r + 0.003, h * 0.5), (r, h - 0.012), (r - 0.012, h), (0, h)], "Queso", sides=10, name="queso")
    hoop(r - 0.004, r + 0.005, 0.014, h - 0.014, "Queso_Corteza", 10)

def cheese_table(rnd):
    """La mesa de tablas con las patas abiertas y sus travesaños."""
    tx, ty = TABLE
    for k, dy in enumerate((-0.19, 0.0, 0.19)):
        box((1.15 + rnd.uniform(-0.02, 0.02), 0.18, 0.045), (tx + rnd.uniform(-0.01, 0.01), ty + dy, TABLE_TOP - 0.0225), ("Tabla", "Tabla_Media", "Tabla")[k])
    for sx in (-1, 1):
        box((0.07, 0.5, 0.05), (tx + sx * 0.46, ty, TABLE_TOP - 0.07), "Tabla_Osc")
        for sy in (-1, 1):
            beam((tx + sx * 0.46, ty + sy * 0.18, TABLE_TOP - 0.05), (tx + sx * 0.51, ty + sy * 0.23, 0.0), 0.032, "Viga_Osc", verts=6)
    obox((tx - 0.48, ty, 0.22), (tx + 0.48, ty, 0.22), (0, 0, 1), 0.05, 0.04, "Viga_Osc")

def cheese_props(rnd):
    """Lo de arriba de la mesa: el balde de leche, dos moldes con cuajada y la prensa (el molde con la tapa
    y la piedra, entre dos parantes con su travesaño), sobre una tabla de escurrir."""
    tx, ty = TABLE; z = TABLE_TOP
    placed(lambda: bucket(0.25, 0.11, 0.13), (tx - 0.4, ty - 0.02, z), 0.2)
    placed(lambda: mold(), (tx - 0.12, ty - 0.12, z), 0.0)
    placed(lambda: mold(), (tx - 0.1, ty + 0.13, z), 0.5)
    px = tx + 0.3
    box((0.36, 0.32, 0.03), (px, ty, z + 0.015), "Tabla_Media")
    placed(lambda: mold(False, 0.1, 0.11), (px, ty, z + 0.03), 0.3)
    cyl(0.092, 0.03, (px, ty, z + 0.03 + 0.11), "Tabla", verts=10)
    crag((px, ty, z + 0.03 + 0.125), (0.12, 0.1, 0.075), "Piedra", rnd, n=12, jit=0.15, sink=0.0, tilt=0.05)
    for sx in (-1, 1):
        obox((px + sx * 0.16, ty, z + 0.03), (px + sx * 0.16, ty, z + 0.42), (1, 0, 0), 0.06, 0.06, "Viga_Osc")
    obox((px - 0.21, ty, z + 0.42), (px + 0.21, ty, z + 0.42), (0, 0, 1), 0.06, 0.05, "Viga_Osc")
    cyl(0.018, 0.13, (px, ty, z + 0.355), "Viga_Osc", verts=6)   # el tarugo que baja hasta la piedra

def cheese_shelf(rnd):
    """El estante corto contra la cerca de la derecha, con las ruedas de queso."""
    x0, x1 = 2.66, 2.9
    y0, y1 = TABLE[1] - 0.27, TABLE[1] + 0.27
    for x in (x0, x1):
        for y in (y0, y1):
            box((0.04, 0.04, 1.12), (x, y, 0.56), "Viga_Osc")
    for k, z in enumerate((0.36, 0.72, 1.08)):
        box((x1 - x0 + 0.06, y1 - y0 + 0.08, 0.03), ((x0 + x1) / 2, (y0 + y1) / 2, z), "Tabla" if k % 2 else "Tabla_Media")
        n = 2 if k < 2 else 1
        for j in range(n):
            yy = (y0 + y1) / 2 + (j - (n - 1) / 2) * 0.25
            placed(lambda: wheel(0.105, 0.072), ((x0 + x1) / 2 + rnd.uniform(-0.01, 0.01), yy, z + 0.015), rnd.uniform(0, 3))
            if k == 0 and j == 0:
                placed(lambda: wheel(0.09, 0.06), ((x0 + x1) / 2, yy + 0.01, z + 0.087), 0.4)

def awning(rnd, roof=True):
    """El alerito del queso: las vigas sobre los cuatro postes (el suelto de atrás a la izquierda y tres de
    la cerca, más altos) y el techo de atados de paja a un agua, alto adelante (desde la cámara del juego se
    ve la mesa por abajo del alero) y bajo atrás."""
    for (y, h) in ((QYF, QHF), (QYB, QHB)):
        obox((QX[0] - 0.14, y, h + 0.04), (QX[1] + 0.14, y, h + 0.04), (0, 0, 1), 0.1, 0.1, "Viga")
    k = q_z(1) - q_z(0)
    nr = Vector((0, -k, 1)).normalized()
    for x in (QX[0], (QX[0] + QX[1]) / 2, QX[1]):
        y0, y1 = QYF - 0.3, QYB + 0.25
        obox((x, y0, q_z(y0) + 0.03), (x, y1, q_z(y1) + 0.03), nr, 0.07, 0.07, "Viga_Osc")
    if not roof: return
    acc = Acc()   # los atados de paja, en hileras de atrás (abajo) hacia adelante (encima)
    y_lo, y_hi = QYB + 0.25, QYF - 0.3
    rows = 4
    for i in range(rows):
        yc = y_lo + (y_hi - y_lo) * (i + 0.5) / rows
        x = QX[0] - 0.2
        while x < QX[1] + 0.2:
            w = rnd.uniform(0.16, 0.22)
            ya, yb = yc + 0.36 + rnd.uniform(-0.03, 0.03), yc - 0.36 - rnd.uniform(0.0, 0.07)
            off = 0.12 + i * 0.03
            a = Vector((x + w / 2 + rnd.uniform(-0.02, 0.02), ya, q_z(ya) + off)); b = Vector((x + w / 2 + rnd.uniform(-0.02, 0.02), yb, q_z(yb) + off))
            t = (b - a).normalized()
            acc.board(rnd.choice(("Paja", "Paja", "Paja_Osc")), a, b, Quaternion(t, rnd.uniform(-0.12, 0.12)) @ nr, w * 1.15, rnd.uniform(0.09, 0.13))
            x += w
    acc.build("paja_techo")
    acc = Acc()   # el flequillo de adelante
    x = QX[0] - 0.2
    while x < QX[1] + 0.2:
        L = rnd.uniform(0.08, 0.17); y = QYF - 0.36
        acc.board(rnd.choice(("Paja", "Paja_Osc")), (x, y + 0.05, q_z(y) + 0.2), (x + rnd.uniform(-0.02, 0.02), y - 0.02, q_z(y) + 0.17 - L), (0, -1, 0.2), 0.11, 0.05)
        x += 0.1
    acc.build("flequillo")

def stool_and_pail(rnd):
    """El banquito de ordeñar (tres patas) y el balde al lado."""
    sx, sy = STOOL
    cyl(0.15, 0.045, (sx, sy, 0.3), "Tabla", verts=9)
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        beam((sx + math.cos(a) * 0.08, sy + math.sin(a) * 0.08, 0.29), (sx + math.cos(a) * 0.16, sy + math.sin(a) * 0.16, 0.0), 0.022, "Viga_Osc", verts=5)
    placed(lambda: bucket(0.24, 0.1, 0.12, milk=0.5), (sx + 0.38, sy - 0.15, 0.0), 0.4)

def straw(rnd):
    """La paja y el heno sueltos: mucho delante del pesebre, algo por el patio y bajo el alero."""
    acc = Acc()
    def spot(cx, cy, rx, ry, n):
        for k in range(n):
            a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random())
            x, y = cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d
            L = rnd.uniform(0.12, 0.26); yaw = rnd.uniform(0, math.pi)
            c, s = math.cos(yaw) * L / 2, math.sin(yaw) * L / 2
            z = 0.02 + rnd.uniform(0, 0.012)
            acc.board(rnd.choice(("Paja", "Paja_Osc", "Heno")), (x - c, y - s, z), (x + c, y + s, z + rnd.uniform(-0.01, 0.01)), (0, 0, 1), 0.011, 0.007, caps=False)
    spot(-2.0, 1.55, 0.9, 0.35, 70)
    spot(-0.5, 1.4, 1.3, 0.35, 35)
    spot(-0.6, -0.4, 2.0, 1.6, 22)
    spot(2.0, -1.5, 0.6, 0.35, 15)
    acc.build("paja")

def corral_cabras():
    rnd = random.Random(1201)
    tierra(0.0, 0.0, 3.05, 2.55, rnd, "Tierra")
    trodden(-1.0, 1.55, 2.0, 0.85, rnd, "Tierra_Osc")
    trodden(GATE[0] / 2 + GATE[1] / 2, -2.35, 0.75, 0.5, rnd, "Tierra_Osc")
    fence_posts(rnd)
    fence_rails(rnd)
    leanto_frame(rnd)
    leanto_roof(rnd)
    leanto_side(rnd)
    hay_fallen(rnd)
    solid(lambda: (leanto_walls(rnd), hay_rack(rnd), trough(rnd)), "alero")
    solid(lambda: (cheese_table(rnd), cheese_props(rnd), cheese_shelf(rnd)), "queso")
    awning(rnd)
    stool_and_pail(rnd)
    straw(rnd)
    n = CUR["name"]
    alero = [round(v, 3) for v in BULTOS[(n, "alero")]]
    queso = [round(v, 3) for v in BULTOS[(n, "queso")]]
    SOLID[n] = alero
    tx, ty = TABLE
    mesa = (tx, round(queso[3] + 0.08, 3))           # 0,08 m detrás del borde de la mesa (del lado del patio)
    toca = (tx, round(mesa[1] + 0.7, 3))             # donde se para el quesero, mirando a la mesa (a −Y)
    ordene = STOOL
    comedero = ((RACK_X[0] + RACK_X[1]) / 2, round(alero[1] - 0.25, 3))   # delante del pesebre
    puerta = ((GATE[0] + GATE[1]) / 2, -FY)
    patio = (-FX + 0.3, -FY + 0.3, round(queso[0] - 0.3, 3), round(alero[1] - 0.3, 3))
    for (nm, p) in (("Mesa", mesa), ("Toca", toca), ("Ordene", ordene), ("Comedero", comedero), ("Puerta", puerta)):
        empty(nm, (p[0], p[1], 0.0))
    INFO[n] = {"mesa": mesa, "toca": toca, "ordene": ordene, "comedero": comedero, "puerta": puerta, "patio": patio,
               "pilas": PILAS, "solido_queso_blender": queso, "solidos_blender": [alero, queso]}

def armazon_corral_cabras():
    rnd = random.Random(1201)
    tierra(0.0, 0.0, 3.05, 2.55, rnd, "Tierra")
    fence_posts(rnd)
    # algunas varas: la de abajo en casi todos los tramos y la de arriba solo en la izquierda y atrás
    fence_rails(random.Random(5), lambda si, i, k: (k == 0 and (si, i) not in ((1, 3), (2, 4), (2, 5))) or (k == 1 and si in (3, 4)))
    leanto_frame(rnd)
    awning(rnd, roof=False)

# ═══════════════════════════════════════════════════════════════════════════
#  La pila de leche (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
def pila_leche():
    """Baldes de leche sobre una tarima ("Base"): seis abajo (Capa_00 los tres de adelante, 01 los de
    atrás); encima dos tablones cruzados y dos y dos baldes (02, 03); arriba un tablón y uno y uno (04, 05)."""
    rnd = random.Random(1231)
    for k, y in enumerate((-0.27, 0.0, 0.27)):
        box((1.1, 0.24, 0.03), (0.0, y, 0.065), ("Tabla_Media", "Tabla", "Tabla_Media")[k])
    for sx in (-1, 1): box((0.07, 0.78, 0.05), (sx * 0.4, 0.0, 0.025), "Tabla_Osc")
    H, z0 = 0.24, 0.08
    def pails(pts, z):
        for (x, y) in pts:
            placed(lambda: bucket(H, 0.112, 0.133), (x + rnd.uniform(-0.01, 0.01), y + rnd.uniform(-0.01, 0.01), z), rnd.uniform(0, 3))
    named("Capa_00", lambda: pails([(-0.36, -0.185), (0.0, -0.185), (0.36, -0.185)], z0))
    named("Capa_01", lambda: pails([(-0.36, 0.185), (0.0, 0.185), (0.36, 0.185)], z0))
    z1 = z0 + H
    def l2():
        for y in (-0.15, 0.15): box((0.98, 0.2, 0.025), (rnd.uniform(-0.01, 0.01), y, z1 + 0.0125), "Tabla_Media" if y < 0 else "Tabla")
        pails([(-0.18, -0.14), (0.18, -0.14)], z1 + 0.025)
    named("Capa_02", l2)
    named("Capa_03", lambda: pails([(-0.18, 0.145), (0.18, 0.145)], z1 + 0.025))
    z2 = z1 + 0.025 + H
    def l4():
        box((0.62, 0.3, 0.025), (0.0, 0.0, z2 + 0.0125), "Tabla")
        pails([(-0.15, 0.0)], z2 + 0.025)
    named("Capa_04", l4)
    named("Capa_05", lambda: pails([(0.15, 0.01)], z2 + 0.025))

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"corral_cabras": corral_cabras, "armazon_corral_cabras": armazon_corral_cabras, "pila_leche": pila_leche}
KEEP = ("Capa_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base"). Los vacíos quedan como están."""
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
    print("CABRAS", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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

def shoot(path, objs, view, lens=50, res=(1000, 750), ortho=False, margin=0.8, target=None, dist=None):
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
        co.location = c + d * (dist if dist else rad / math.sin(fov / 2) * margin)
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
                if isinstance(v, dict): e[k] = {kk: list(vv) for kk, vv in v.items()}
                elif v and isinstance(v[0], (list, tuple)): e[k] = [list(x) for x in v]
                else: e[k] = list(v)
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
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_34izq.png"), meshes, (-0.85, -1.15, 0.7), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.3), res=(900, 675))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    shoot(os.path.join(SHOTS, name + "_queso.png"), meshes, (0.3, -1.0, 0.7), lens=50, res=(900, 675), target=(TABLE[0], TABLE[1] + 0.1, 0.85), dist=4.2)   # el rincón del queso, de cerca
    # arriba, ortográfica: los sólidos (rojo), los puntos de trabajo (verde), el patio (amarillo) y las pilas (azul)
    info = {}
    if os.path.exists(MEDIDAS):
        info = json.load(open(MEDIDAS)).get(name, {})
    red, blue, grn, yel = marker_mat("R", (1, 0.05, 0.05)), marker_mat("A", (0.1, 0.3, 1.0)), marker_mat("G", (0.1, 1.0, 0.2)), marker_mat("Y", (1.0, 0.85, 0.05))
    lo, hi = bbox(meshes)
    zt = hi.z + 0.2
    marks = []
    for r in info.get("solidos_blender", [info["solido_blender"]] if "solido_blender" in info else []):
        x0, y0, x1, y1 = r
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, red)
    if "patio" in info:
        x0, y0, x1, y1 = info["patio"]
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, yel)
    for k, rr in (("mesa", 0.1), ("toca", 0.2), ("ordene", 0.16), ("comedero", 0.16), ("puerta", 0.2)):
        if k in info: marks.append(disc(info[k][0], info[k][1], zt, rr, grn))
    for k, (px, py, pw, pd) in info.get("pilas", {}).items():
        marks += outline(px, py, pw, pd, zt, blue)
    shoot(os.path.join(SHOTS, name + "_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1000, 800), margin=1.25, target=None)
    for m in marks: bpy.data.objects.remove(m)
    # con las dos pilas en su lugar, desde la cámara del juego
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    piles = []
    for k, (px, py, pw, pd) in info.get("pilas", {}).items():
        f = os.path.join(OUT if os.path.exists(os.path.join(OUT, "pila_" + k + ".glb")) else folder, "pila_" + k + ".glb")
        if os.path.exists(f): piles += load("pila_" + k, folder=os.path.dirname(f), offset=(px, py, 0))
    if piles:
        shoot(os.path.join(SHOTS, name + "_con_pilas.png"), meshes + [o for o in piles if o.type == "MESH"], (0.0, -1.0, 1.0), margin=0.95)
    # junto al corral de los bueyes y al ahumadero (la escala y que no se parezcan)
    others = []
    for (n, x) in (("corral", -7.5), ("ahumadero", 7.5)):
        if os.path.exists(os.path.join(folder, n + ".glb")): others += load(n, folder=folder, offset=(x, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "corral_cabras_junto_a_otros.png"), meshes + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.9), res=(1600, 700), margin=0.6)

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
