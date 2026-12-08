# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la carbonera (docs/referencias/carbonera/carbonera_1.jpg: paneles Charcoal burner's site,
#  Construction stages, Goods e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_carbonera.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                    (todas, con fotos)
#    … -- assets/buildings/salmar render pila_carbon        (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_carbonera_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, Toca, Humo y la pila) quedan también en <fotos>/medidas.json.
#
#  - carbonera:          el lugar de trabajo del carbonero del panel 1 (un claro, NO una casa): el círculo de
#                        tierra pelada y tiznada (~4,5 m) con el carbón desparramado, y en el medio la
#                        parva en CUATRO etapas, cada una un nodo aparte que el juego prende o apaga (se
#                        exportan todas visibles):
#                          "Etapa_vacia"   solo la estaca del medio sobre el tizne;
#                          "Etapa_cono"    los leños partidos parados en un cono apretado alrededor de la
#                                          estaca (~1,4 m);
#                          "Etapa_tapada"  la parva tapada: la cúpula baja (~3,2 m de ancho, ~1,3 m de alto)
#                                          de champas de pasto y tierra oscura, con dos bocas enmarcadas con
#                                          palos adelante, los respiraderos chicos alrededor de la base y a
#                                          media altura, y la boca de arriba con la brasa adentro;
#                          "Etapa_abierta" la parva abierta: la cúpula rota adelante, el carbón negro
#                                          desparramado hacia el frente y el rastrillo tirado al lado.
#                        Atrás a la derecha, el tinglado abierto de ramas apoyadas (sin paredes) con la
#                        escalera, la pala, el rastrillo y el balde de agua; al costado, la leña partida bien
#                        apilada y una canasta vacía. Vacíos: "Mesa" (el borde de adelante de la parva, donde
#                        trabaja el carbonero), "Toca" (0,9 m más adelante, donde se para), "Humo" (la boca de
#                        arriba de la cúpula) y "Respiradero_00" … "_03" (los de la base). El fuego y las
#                        brasas van en la malla (colores que brillan), nunca luces: el juego apaga los nodos
#                        "Luz". El humo lo pone el juego en los vacíos.
#  - armazon_carbonera:  la etapa del medio del panel 2: el círculo pelado y tiznado, la estaca del medio,
#                        unos leños tirados y el armazón del tinglado sin las ramas de arriba.
#  - pila_carbon:        bolsas de arpillera y canastas de mimbre llenas de terrones de carbón negro (con un
#                        brillo gris frío) sobre unas tablas ("Base"); Capa_00 … 05, cada una apoyada en las
#                        de abajo (la misma huella que pila_carne_ahumada, ~1,1 × 0,8 m).
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot), el origen en el suelo en el
#  medio de la parva. No depende de ningún otro script: los ayudantes están copiados de
#  salmar_ahumadero.py (que los copió de salmar_talleres_b.py y salmar_lena.py).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_carbonera_render")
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
    # (copiados del ahumadero: las vigas, las tejuelas, el zarzo y el fuego; acá se usan pocos)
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
#  La carbonera
# ═══════════════════════════════════════════════════════════════════════════
PALETTE.update({
    # el claro: la tierra pisada, el tizne y el carbón (negro con un brillo gris frío)
    "Tizne": (0.11, 0.10, 0.10), "Tizne_Borde": (0.22, 0.18, 0.15), "Tierra_Clara": (0.46, 0.37, 0.27),
    "Carbon": (0.09, 0.09, 0.11), "Carbon_Brillo": (0.21, 0.22, 0.26),
    # la parva tapada: champas de pasto (verde y oliva) y tierra oscura
    "Champa": (0.36, 0.50, 0.17), "Champa_Clara": (0.50, 0.60, 0.22), "Oliva": (0.42, 0.45, 0.19),
    "Tierra_Parva": (0.33, 0.23, 0.15), "Tierra_Parva_Osc": (0.24, 0.17, 0.11),
    "Brasa_Osc": (0.80, 0.20, 0.05),
    # las bolsas, las canastas y el agua
    "Arpillera": (0.66, 0.53, 0.35), "Arpillera_Osc": (0.54, 0.42, 0.27),
    "Mimbre": (0.74, 0.58, 0.31), "Mimbre_Osc": (0.58, 0.43, 0.22), "Agua": (0.33, 0.45, 0.52),
})
FINISH.update({"Carbon": (0.45, 0.3), "Carbon_Brillo": (0.5, 0.25), "Agua": (0.2, 0.0)})
GLOW.update({"Brasa_Osc": 0.6})

CB_R = 1.55            # el radio de la parva tapada al pie (sin el borde): ~3,2 m de ancho
CB_H = 1.3             # su alto
CB_SEG = 20            # los gajos alrededor
# los anillos de la cúpula: (fracción del radio, alto). El de arriba es el borde de la boca.
CB_RINGS = [(1.04, 0.0), (0.98, 0.2), (0.9, 0.44), (0.79, 0.7), (0.65, 0.93), (0.49, 1.1), (0.33, 1.22), (0.17, 1.28)]
CB_SOOT = 2.25         # el círculo tiznado (~4,5 m)
CB_DOORS = (-90 - 44, -90 + 44)        # las dos bocas enmarcadas de adelante (grados; −90 = el frente, −Y)
CB_VENTS = (-90 - 72, -90 + 72, 30, 150)   # los respiraderos de la base (Respiradero_00 … 03)
CB_VENTS_MID = (-90, -20, -160, 90)    # los de media altura (sin vacío)
CB_LT = (1.05, 2.45)   # el tinglado: el medio, atrás a la derecha
CB_PILA = {"carbon": (-2.3, -1.55, 1.1, 0.8)}   # centro x, y, huella (Blender): adelante a la izquierda

def libre(x, y, m=0.12):
    """Fuera de la huella de la pila (más un margen): ahí no va nada que asome del suelo."""
    px, py, pw, pd = CB_PILA["carbon"]
    return not (abs(x - px) < pw / 2 + m and abs(y - py) < pd / 2 + m)

def patch(cx, cy, rx, ry, rnd, mat, z, n=22, jit=0.12):
    """Una mancha chata e irregular en el suelo (como trodden, pero a la altura `z`)."""
    ring = []
    for i in range(n):
        a = i * math.tau / n; k = 1.0 + rnd.uniform(-jit, jit)
        ring.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, z))
    mesh_obj("suelo", [(cx, cy, z)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def split_log(P0, P1, r, rnd, out=None, ang=None):
    """Un leño partido (la cuña de salmar_lena.py) de P0 a P1 en cualquier dirección: corteza en la panza,
    la madera clara en las caras partidas y en las puntas; `out` es hacia dónde mira la corteza."""
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    N = (ref - ref.dot(t) * t).normalized(); B = t.cross(N)
    if ang is None: ang = rnd.uniform(1.25, 1.75)
    if out is None: roll = rnd.uniform(0, math.tau)
    else:
        o = Vector(out); roll = math.atan2(o.dot(B), o.dot(N)) - ang / 2
    arc = [roll + ang * k for k in (0.0, 0.34, 0.67, 1.0)]
    sec = [(0.0, 0.0)] + [(r * math.cos(q), r * math.sin(q)) for q in arc]
    cu = sum(p[0] for p in sec) / len(sec); cv = sum(p[1] for p in sec) / len(sec)
    sec = [(u - cu, v - cv) for u, v in sec]
    n = len(sec)
    verts = [P + u * N + v * B for P in (a, b) for (u, v) in sec]
    faces, mats = [list(range(n))[::-1], [n + i for i in range(n)]], [3, 3]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i]); mats.append(2 if (i == 0 or j == 0) else (0 if i % 2 else 1))
    me = bpy.data.meshes.new("lena"); me.from_pydata([tuple(v) for v in verts], [], faces)
    for m in ("Corteza", "Corteza_Osc", "Lena_Cara", "Lena_Corte"): me.materials.append(M(m))
    for k, p in enumerate(me.polygons): p.material_index = mats[k]
    ob = bpy.data.objects.new("lena", me); bpy.context.scene.collection.objects.link(ob)
    _fix_normals(ob)
    return ob

def lump(rnd, loc, r, mats=("Carbon", "Carbon", "Carbon_Brillo")):
    """Un terrón de carbón: una roca chica y angulosa (pocas caras: el brillo frío sale de las facetas)."""
    return crag(loc, (r * rnd.uniform(0.9, 1.25), r * rnd.uniform(0.8, 1.05), r * rnd.uniform(0.6, 0.85)), rnd.choice(mats), rnd, n=7, jit=0.25, sink=0.15, tilt=0.4)

def scatter_lumps(rnd, pts, rmin=0.04, rmax=0.08, cheap=0.5):
    for (x, y, z) in pts:
        r = rnd.uniform(rmin, rmax)
        if rnd.random() < cheap:
            o = bead(r, (0, 0, 0), rnd.choice(("Carbon", "Carbon", "Carbon_Brillo")), 0.7)
            o.location = (x, y, z + r * 0.35); o.rotation_euler = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(0, 3))
        else:
            lump(rnd, (x, y, z), r)

# ── El claro: la tierra pisada y el círculo tiznado ─────────────────────────
def clearing(rnd, soot=True, bits=60):
    patch(0.4, 0.55, 3.25, 3.0, rnd, "Tierra", 0.008, n=26, jit=0.1)         # la tierra pelada de todo el lugar
    patch(1.0, 2.35, 1.6, 0.95, rnd, "Tierra_Osc", 0.015, n=16)            # bajo el tinglado
    if soot:
        patch(0.0, 0.0, CB_SOOT, CB_SOOT, rnd, "Tizne_Borde", 0.022, n=30, jit=0.09)
        patch(0.0, -0.05, CB_SOOT - 0.32, CB_SOOT - 0.36, rnd, "Tizne", 0.03, n=26, jit=0.1)
        # el carbón y la tierra desparramados por el tizne
        pts = []
        for k in range(bits):
            a = rnd.uniform(0, math.tau); d = rnd.uniform(1.55, CB_SOOT - 0.1)
            if libre(math.cos(a) * d, math.sin(a) * d): pts.append((math.cos(a) * d, math.sin(a) * d, 0.03))
        scatter_lumps(rnd, pts, 0.025, 0.05, cheap=0.85)
    for k in range(16):
        a = rnd.uniform(0, math.tau); k2 = rnd.uniform(0.95, 1.05)
        x, y = 0.4 + math.cos(a) * 3.15 * k2, 0.55 + math.sin(a) * 2.9 * k2
        if libre(x, y): grass((x, y, 0.0), (0, 0, 1), rnd, rnd.uniform(0.16, 0.26), rnd.choice(("Champa_Clara", "Champa", "Oliva")), 5)
    if soot:
        for k in range(8):
            a = rnd.uniform(0, math.tau); d = rnd.uniform(1.7, 2.4)
            if libre(math.cos(a) * d, math.sin(a) * d):
                bead(rnd.uniform(0.06, 0.1), (math.cos(a) * d, math.sin(a) * d, 0.035), rnd.choice(("Tierra_Parva", "Tierra_Parva_Osc")), 0.45)

# ── La estaca del medio ────────────────────────────────────────────────────
def pole(h=1.95):
    cyl(0.055, h, (0.0, 0.0, h / 2), "Poste", verts=7)
    cyl(0.04, 0.06, (0.0, 0.0, h + 0.03), "Tronco_Corte", verts=7)

# ── La cúpula (la parva tapada, o abierta adelante) ─────────────────────────
def _ang_in(a, lo, hi):
    a = (a - lo) % 360.0
    return a <= (hi - lo) % 360.0

def dome_shell(rnd, open_front=False, inner=False, scale=1.0):
    """La cúpula de champas: anillos con un poco de juego; cada cara con su material (champa, champa clara,
    oliva o tierra oscura) por manchas, no al azar. Con `open_front` falta el gajo de adelante (la parva
    abierta); con `inner` es la cara de adentro (tierra quemada, con las normales hacia adentro)."""
    rnd2 = random.Random(9031)   # el mismo juego para la cara de afuera y la de adentro
    rings = []
    verts = []
    for i, (s, z) in enumerate(CB_RINGS):
        ring = []
        for k in range(CB_SEG):
            a = math.tau * (k + (0.5 if i % 2 else 0.0)) / CB_SEG
            j = 1.0 + (rnd2.uniform(-0.045, 0.045) if 0 < i < len(CB_RINGS) - 1 else rnd2.uniform(-0.03, 0.03))
            dz = rnd2.uniform(-0.035, 0.035) if 0 < i else 0.0
            r = CB_R * s * j * scale; zz = (z + dz) * (scale if inner else 1.0) + (0.0 if i else 0.004)
            ring.append(len(verts)); verts.append((math.cos(a) * r, math.sin(a) * r, zz))
        rings.append(ring)
    faces, mats = [], []
    names = ["Champa", "Champa_Clara", "Oliva", "Tierra_Parva", "Tierra_Parva_Osc", "Tizne"]
    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        for k in range(CB_SEG):
            ac = math.degrees(math.tau * (k + 0.5) / CB_SEG)
            if open_front:
                w = 58 if i <= 2 else (44 if i <= 4 else (26 if i == 5 else 0))
                if w and _ang_in(ac, -90 - w, -90 + w): continue
            k1 = (k + 1) % CB_SEG
            f = [A[k], A[k1], B[k1], B[k]]
            if inner: f = f[::-1]
            faces.append(f)
            if inner: mats.append(5); continue
            # las manchas: la tierra abajo (la falda) y en parches, el pasto arriba
            v = math.sin(math.radians(ac) * 2 + i * 0.7) + 0.7 * math.sin(math.radians(ac) * 3 - i * 1.1 + 1.0) + rnd.uniform(-0.45, 0.45)
            if i == 0: m = 3 if v > -0.6 else 4
            elif v > 1.05: m = 3
            elif v > 0.85: m = 4
            elif v < -1.2: m = 1
            elif v < -0.6: m = 2
            else: m = 0
            mats.append(m)
    me = bpy.data.meshes.new("cupula"); me.from_pydata(verts, [], faces)
    for m in names: me.materials.append(M(m))
    for k, p in enumerate(me.polygons): p.material_index = mats[k]
    ob = bpy.data.objects.new("cupula", me); bpy.context.scene.collection.objects.link(ob)
    me.update()
    return ob

def dome_pt(adeg, z):
    """El punto de la cúpula a `adeg` grados y alto `z`, y su normal hacia afuera."""
    for (s0, z0), (s1, z1) in zip(CB_RINGS, CB_RINGS[1:]):
        if z0 <= z <= z1: break
    t = (z - z0) / max(z1 - z0, 1e-6); s = s0 + (s1 - s0) * t
    a = math.radians(adeg); c, sn = math.cos(a), math.sin(a)
    r = CB_R * s
    dr, dz = CB_R * (s1 - s0), (z1 - z0)
    n = Vector((c * dz, sn * dz, -dr)).normalized()
    return Vector((c * r, sn * r, z)), n

def vent(adeg, z, r=0.085, ember=False):
    p, n = dome_pt(adeg, z)
    beam(p - n * 0.04, p + n * 0.035, r, "Hueco", 6)
    if ember: bead(r * 0.55, tuple(p + n * 0.03), "Brasa_Osc", 0.6)
    return p + n * 0.06

def door(adeg, rnd):
    """Una boca enmarcada al pie de la cúpula: el hueco oscuro, dos palitos y el dintel (como la referencia)."""
    a = math.radians(adeg); out = Vector((math.cos(a), math.sin(a), 0)); side = Vector((-math.sin(a), math.cos(a), 0))
    base = out * (CB_R * 1.0)
    w, h = 0.3, 0.6
    # el hueco: un trapecio oscuro afuera de la falda
    p0 = base + out * 0.1
    vs = [p0 - side * w + Vector((0, 0, 0.012)), p0 + side * w + Vector((0, 0, 0.012)),
          p0 + side * w * 0.8 - out * 0.16 + Vector((0, 0, h)), p0 - side * w * 0.8 - out * 0.16 + Vector((0, 0, h))]
    f = (0, 1, 2, 3) if (vs[1] - vs[0]).cross(vs[3] - vs[0]).dot(out) > 0 else (3, 2, 1, 0)
    mesh_obj("boca", vs, [f], "Hueco")
    # los palos (apoyados contra la parva) y el dintel
    for sg in (-1, 1):
        beam(p0 + side * sg * (w + 0.03) + out * 0.03, p0 + side * sg * (w * 0.85 + 0.03) - out * 0.15 + Vector((0, 0, h + 0.08)), 0.032, "Poste", 5)
    beam(p0 - side * (w + 0.12) - out * 0.12 + Vector((0, 0, h + 0.06)), p0 + side * (w + 0.12) - out * 0.12 + Vector((0, 0, h + 0.06)), 0.035, "Corteza", 5)
    # unas champas sueltas encima del dintel
    for k in range(2):
        bead(0.09, tuple(p0 - out * 0.2 + side * (k - 0.5) * 0.25 + Vector((0, 0, h + 0.13))), rnd.choice(("Champa", "Tierra_Parva")), 0.5)

def dome_top(rnd):
    """La boca de arriba: el hueco con la brasa adentro (el humo lo pone el juego en "Humo")."""
    s, z = CB_RINGS[-1]
    r = CB_R * s
    cyl(r * 0.98, 0.06, (0.0, 0.0, z - 0.06), "Hueco", verts=CB_SEG // 2)
    bead(r * 0.55, (0.0, 0.0, z - 0.04), "Brasa", 0.4)
    bead(r * 0.35, (0.06, -0.04, z - 0.01), "Llama_Clara", 0.5)
    return z + 0.02

def grass(p, up, rnd, h=0.16, mat="Champa_Clara", blades=4):
    """Una matita de pasto: unas hojas finitas (pirámides de tres caras) que se abren desde `p`."""
    p = Vector(p); up = Vector(up).normalized()
    t1 = up.cross(Vector((0.31, 0.95, 0.0))).normalized(); t2 = up.cross(t1)
    acc = Acc()
    for k in range(blades):
        a = math.tau * k / blades + rnd.uniform(-0.4, 0.4); d = t1 * math.cos(a) + t2 * math.sin(a)
        b = p + d * 0.02; w = 0.018
        tip = p + up * h * rnd.uniform(0.7, 1.1) + d * h * rnd.uniform(0.25, 0.5)
        acc.add(mat, [tuple(b + t1 * w), tuple(b - t1 * w * 0.5 + t2 * w), tuple(b - t1 * w * 0.5 - t2 * w), tuple(tip)], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)])
    acc.build("pasto")

def tufts(rnd, n=18):
    """Matitas de pasto en la cúpula (las champas)."""
    for k in range(n):
        a = rnd.uniform(0, 360); z = rnd.uniform(0.25, 1.15)
        p, nn = dome_pt(a, z)
        grass(p - nn * 0.01, nn + Vector((0, 0, 0.8)), rnd, rnd.uniform(0.1, 0.17), rnd.choice(("Champa_Clara", "Champa", "Oliva")))

def etapa_tapada(rnd):
    dome_shell(rnd)
    for a in CB_DOORS: door(a, rnd)
    tufts(rnd)
    vents = [vent(a, 0.2, 0.085, ember=(k % 2 == 0)) for k, a in enumerate(CB_VENTS)]
    for a in CB_VENTS_MID: vent(a, 0.72, 0.07)
    top = dome_top(rnd)
    return vents, top

# ── La parva abierta ───────────────────────────────────────────────────────
def charcoal_heap(rnd, R=1.3, H=0.5, seg=14):
    """El montón de carbón que quedó adentro: una cúpula baja de terrones, cada cara negra o gris fría."""
    rows = [(1.0, 0.0), (0.78, H * 0.55), (0.45, H * 0.9), (0.0, H)]
    verts, rings = [], []
    for i, (s, z) in enumerate(rows):
        if s == 0.0:
            rings.append([len(verts)]); verts.append((0.0, 0.25, z)); continue
        ring = []
        for k in range(seg):
            a = math.tau * (k + 0.5 * (i % 2)) / seg; j = 1.0 + rnd.uniform(-0.08, 0.08)
            ring.append(len(verts)); verts.append((math.cos(a) * R * s * j, 0.15 + math.sin(a) * R * s * j, z + (rnd.uniform(-0.04, 0.04) if i else 0.034)))
        rings.append(ring)
    faces = []
    for A, B in zip(rings, rings[1:]):
        for k in range(seg):
            k1 = (k + 1) % seg
            if len(B) == 1: faces.append((A[k], A[k1], B[0]))
            else: faces.append((A[k], A[k1], B[k1], B[k]))
    me = bpy.data.meshes.new("carbon"); me.from_pydata(verts, [], faces)
    for m in ("Carbon", "Carbon_Brillo"): me.materials.append(M(m))
    for p in me.polygons: p.material_index = 1 if rnd.random() < 0.25 else 0
    ob = bpy.data.objects.new("carbon", me); bpy.context.scene.collection.objects.link(ob)
    _fix_normals(ob)

def rake(rnd, head, yaw, lying=True, top=None):
    """El rastrillo de madera: el cabo y la cabeza con los dientes. Tirado (`lying`): el cabo hacia `yaw`
    desde la cabeza; si no, apoyado con la cabeza abajo y el cabo hasta `top`."""
    head = Vector(head)
    if lying:
        d = Vector((math.cos(yaw), math.sin(yaw), 0.0)); end = head + d * 1.55 + Vector((0, 0, 0.0))
        beam(head + Vector((0, 0, 0.045)), end + Vector((0, 0, 0.025)), 0.021, "Madera", 6)
        side = Vector((-d.y, d.x, 0.0))
        obox(head - side * 0.24 + Vector((0, 0, 0.055)), head + side * 0.24 + Vector((0, 0, 0.055)), (0, 0, 1), 0.05, 0.045, "Madera_Osc")
        for k in range(7):
            p = head + side * (-0.2 + k * 0.4 / 6) - d * 0.04
            box((0.014, 0.014, 0.08), (p.x, p.y, 0.04), "Madera_Osc", rot=(0, 0, yaw))
    else:
        top = Vector(top); d = (top - head).normalized()
        beam(head, top, 0.021, "Madera", 6)
        side = Vector((0, 0, 1)).cross(d).normalized()
        obox(head - side * 0.24, head + side * 0.24, d, 0.05, 0.045, "Madera_Osc")
        fw = d.cross(side).normalized()
        for k in range(7):
            p = head + side * (-0.2 + k * 0.4 / 6)
            beam(p, p + fw * 0.09 - d * 0.03, 0.009, "Madera_Osc", 4)

def etapa_abierta(rnd):
    dome_shell(rnd, open_front=True)
    dome_shell(rnd, open_front=True, inner=True, scale=0.93)
    charcoal_heap(rnd)
    # los terrones desparramados hacia adelante (y unos pocos al costado), con alguna brasa
    pts = []
    for k in range(70):
        a = math.radians(-90 + rnd.gauss(0, 26)); d = rnd.uniform(0.9, 2.15)
        if libre(math.cos(a) * d, math.sin(a) * d): pts.append((math.cos(a) * d, math.sin(a) * d, 0.03))
    scatter_lumps(rnd, pts, 0.045, 0.09, cheap=0.55)
    for k in range(6):
        a = math.radians(-90 + rnd.uniform(-40, 40)); d = rnd.uniform(0.5, 1.1)
        bead(rnd.uniform(0.035, 0.055), (math.cos(a) * d, math.sin(a) * d, 0.3 * (1 - d / 1.3) + 0.02), "Brasa_Osc", 0.6)
    # las champas sacadas, tiradas al costado de la boca
    for sg in (-1, 1):
        for k in range(4):
            a = math.radians(-90 + sg * rnd.uniform(62, 85)); d = rnd.uniform(1.6, 1.95)
            crag((math.cos(a) * d, math.sin(a) * d, 0.0), (0.16, 0.12, 0.07), rnd.choice(("Champa", "Tierra_Parva", "Tierra_Parva_Osc")), rnd, n=8, jit=0.2, sink=0.1)
    rake(rnd, (0.75, -1.85, 0.0), math.radians(15))

def etapa_cono(rnd):
    """Los leños partidos parados alrededor de la estaca, apretados en un cono (~1,4 m), en dos vueltas."""
    pole(1.85)
    for (n, rb, rt, h, r) in ((10, 0.38, 0.1, 1.38, 0.1), (16, 0.72, 0.2, 1.12, 0.11)):
        for k in range(n):
            a = math.tau * (k + rnd.uniform(-0.15, 0.15)) / n + (0.2 if n == 10 else 0.0)
            hh = h * rnd.uniform(0.94, 1.04)
            P0 = Vector((math.cos(a) * rb, math.sin(a) * rb, 0.0)); P1 = Vector((math.cos(a) * rt, math.sin(a) * rt, hh))
            split_log(P0, P1, r * rnd.uniform(0.9, 1.1), rnd, out=(-math.cos(a), -math.sin(a), 0.0))
    # unas astillas al pie
    for k in range(5):
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.85, 1.15)
        P = Vector((math.cos(a) * d, math.sin(a) * d, 0.04)); q = rnd.uniform(0, math.tau)
        split_log(P - Vector((math.cos(q), math.sin(q), 0)) * 0.2, P + Vector((math.cos(q), math.sin(q), 0)) * 0.2, 0.05, rnd)

def etapa_vacia(rnd):
    pole(1.95)
    for k in range(4):   # unas astillas y brasas apagadas al pie de la estaca
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.15, 0.4)
        bead(rnd.uniform(0.03, 0.05), (math.cos(a) * d, math.sin(a) * d, 0.04), "Carbon", 0.6)

# ── El tinglado de ramas (atrás a la derecha), con las herramientas ─────────
LT_W, LT_FY, LT_BY, LT_FZ = 1.15, -0.5, 0.8, 1.95   # medio ancho, el frente (alto) y el fondo (en el suelo)

def lean_to_frame(rnd, full=True):
    """El armazón en coordenadas propias (el frente abierto hacia −Y): dos horcones adelante con la vara de
    arriba, la vara del fondo en el suelo y tres cabios; con `full`, las ramas apoyadas de techo."""
    for sx in (-1, 1):
        x = sx * (LT_W - 0.1)
        beam((x, LT_FY, 0.0), (x + sx * 0.03, LT_FY, LT_FZ + 0.08), 0.065, "Poste", 7)
        for d in (-1, 1):   # la horqueta
            beam((x + sx * 0.03, LT_FY, LT_FZ - 0.08), (x + sx * 0.03 + d * 0.08, LT_FY, LT_FZ + 0.12), 0.03, "Poste", 5)
    beam((-LT_W - 0.15, LT_FY, LT_FZ), (LT_W + 0.15, LT_FY, LT_FZ), 0.055, "Corteza", 7)
    beam((-LT_W - 0.1, LT_BY, 0.05), (LT_W + 0.1, LT_BY, 0.05), 0.05, "Corteza_Osc", 6)
    for x in (-LT_W + 0.1, 0.0, LT_W - 0.1):
        beam((x, LT_FY - 0.12, LT_FZ + 0.1), (x, LT_BY + 0.1, -0.02), 0.045, "Poste", 6)
    # un travesaño bajo adelante, donde se cuelgan y se apoyan las herramientas
    beam((-LT_W - 0.05, LT_FY, 0.85), (LT_W + 0.05, LT_FY, 0.85), 0.035, "Corteza", 6)
    if not full: return
    n = 15
    for k in range(n):
        x = -LT_W + 0.05 + k * (2 * LT_W - 0.1) / (n - 1) + rnd.uniform(-0.03, 0.03)
        y0 = LT_FY - rnd.uniform(0.12, 0.3); z0 = LT_FZ + 0.12 + rnd.uniform(-0.02, 0.06)
        beam((x, y0, z0), (x + rnd.uniform(-0.08, 0.08), LT_BY + rnd.uniform(0.05, 0.2), 0.0), rnd.uniform(0.026, 0.036), rnd.choice(("Corteza", "Corteza_Osc", "Madera")), 5)
    for t in (0.3, 0.62):   # dos varas atravesadas encima
        y = LT_FY + (LT_BY - LT_FY) * t; z = (LT_FZ + 0.12) * (1 - t) + 0.08
        beam((-LT_W - 0.1, y - 0.04, z + 0.05), (LT_W + 0.1, y + 0.04, z), 0.03, "Corteza_Osc", 5)

def ladder(P0, P1, w=0.42, rungs=6):
    P0 = Vector(P0); P1 = Vector(P1); d = (P1 - P0); side = Vector((1, 0, 0))
    for sg in (-1, 1):
        beam(P0 + side * sg * w / 2, P1 + side * sg * w / 2, 0.028, "Madera", 6)
    for k in range(rungs):
        t = (k + 0.7) / (rungs + 0.4); p = P0 + d * t
        beam(p - side * (w / 2 + 0.03), p + side * (w / 2 + 0.03), 0.018, "Madera_Osc", 5)

def shovel(foot, top):
    """La pala apoyada: la hoja abajo (de hierro) y el cabo hasta `top`."""
    foot = Vector(foot); top = Vector(top); d = (top - foot).normalized()
    blade_top = foot + d * 0.32
    beam(blade_top, top, 0.02, "Madera", 6)
    side = Vector((0, 0, 1)).cross(d).normalized(); nrm = d.cross(side)
    obox(foot, blade_top, nrm, 0.22, 0.02, "Hierro")
    box((0.04, 0.04, 0.04), tuple(blade_top + d * 0.02), "Hierro")

def bucket(x, y, rnd):
    o = lathe([(0.0, 0.0), (0.15, 0.0), (0.17, 0.16), (0.19, 0.32), (0.175, 0.32), (0.155, 0.04), (0.0, 0.04)], "Barril", sides=9, name="balde")
    o.location = (x, y, 0.0)
    for zz in (0.07, 0.27): cyl(0.185 if zz > 0.1 else 0.16, 0.03, (x, y, zz), "Hierro", verts=9)
    cyl(0.165, 0.01, (x, y, 0.27), "Agua", verts=9)
    beam((x - 0.19, y, 0.32), (x, y, 0.47), 0.008, "Hierro", 4); beam((x, y, 0.47), (x + 0.19, y, 0.32), 0.008, "Hierro", 4)

def firewood_stack(rnd, cx, cy):
    """La leña partida bien apilada: hileras a lo largo de Y (las caras cortadas al frente), en pirámide."""
    L = 0.55; r = 0.11
    rows = (5, 4, 3, 2)
    for j, nrow in enumerate(rows):
        for i in range(nrow):
            x = cx + (i - (nrow - 1) / 2) * 0.19 + rnd.uniform(-0.012, 0.012)
            z = 0.085 + j * 0.14
            y0 = cy - L / 2 + rnd.uniform(-0.03, 0.03)
            ang = rnd.uniform(1.3, 1.7)
            out = (rnd.uniform(-1, 1), 0.0, 1.0 if (i + j) % 2 else -1.0)
            split_log((x, y0, z), (x, y0 + L, z), r, rnd, out=out, ang=ang)
    for sx in (-1, 1):   # las estacas que la sostienen
        beam((cx + sx * 0.55, cy - 0.1, 0.0), (cx + sx * 0.55, cy - 0.1, 0.62), 0.03, "Poste", 5)
        beam((cx + sx * 0.55, cy + 0.15, 0.0), (cx + sx * 0.55, cy + 0.15, 0.62), 0.03, "Poste", 5)

def basket(x, y, rnd, fill=False, s=1.0, yaw=0.0):
    """Una canasta de mimbre (un torno de pocas caras, con bandas más oscuras y dos asas); `fill` la llena
    de terrones de carbón. Devuelve el alto del borde."""
    h = 0.32 * s; R = 0.22 * s
    o = lathe([(0.0, 0.0), (R * 0.78, 0.0), (R * 0.95, h * 0.25), (R, h * 0.8), (R * 1.04, h), (R * 0.95, h), (R * 0.88, h * 0.3), (0.0, h * 0.18)], "Mimbre", sides=10, name="canasta")
    o.location = (x, y, 0.0); o.rotation_euler.z = yaw
    for zz in (h * 0.35, h * 0.68): cyl(R * (0.97 if zz < h / 2 else 1.0) + 0.006, 0.03 * s, (x, y, zz), "Mimbre_Osc", verts=10)
    rim = lathe([(R * 0.92, h - 0.022 * s), (R * 1.07, h - 0.022 * s), (R * 1.07, h + 0.012 * s), (R * 0.92, h + 0.012 * s), (R * 0.92, h - 0.022 * s)], "Mimbre_Osc", sides=10, name="aro")
    rim.location = (x, y, 0.0)
    for sg in (-1, 1):
        c, sn = math.cos(yaw), math.sin(yaw)
        pts = []
        for k in range(5):
            t = math.pi * k / 4
            u = sg * (R * 0.95 + math.sin(t) * 0.06 * s); w = math.cos(t) * 0.09 * s
            pts.append((x + u * c - w * sn, y + u * sn + w * c, h + math.sin(t) * 0.02 * s - 0.01))
        tube(pts, 0.012 * s, "Mimbre_Osc", sides=4)
    if fill:   # colmada: un montoncito negro y los terrones grandes encima (como el panel Goods)
        o = lathe([(0.0, h - 0.03 * s), (R * 0.93, h - 0.03 * s), (R * 0.7, h + 0.04 * s), (R * 0.3, h + 0.08 * s), (0.0, h + 0.09 * s)], "Carbon", sides=10, name="colmo")
        o.location = (x, y, 0.0)
        for k in range(8):
            a = math.tau * k / 8 + rnd.uniform(-0.2, 0.2); d = R * (0.62 if k % 2 else 0.4) * rnd.uniform(0.9, 1.1)
            lump(rnd, (x + math.cos(a) * d, y + math.sin(a) * d, h + (0.0 if k % 2 else 0.035) * s), rnd.uniform(0.06, 0.08) * s)
        lump(rnd, (x, y, h + 0.07 * s), 0.075 * s)
    return h

def carbonera():
    rnd = random.Random(811)
    clearing(rnd)
    vents, top = [], 0.0
    def tapada():
        nonlocal vents, top
        vents, top = etapa_tapada(rnd)
    solid(lambda: named("Etapa_tapada", tapada))
    named("Etapa_vacia", lambda: etapa_vacia(rnd))
    named("Etapa_cono", lambda: etapa_cono(rnd))
    named("Etapa_abierta", lambda: etapa_abierta(rnd))
    solid(lambda: placed(lambda: lean_to_frame(rnd, True), (CB_LT[0], CB_LT[1], 0.0)))
    # las herramientas del tinglado (no cuentan para el sólido: sobresalen adelante)
    def tools():
        ladder((0.5, LT_FY - 0.62, 0.0), (0.5, LT_FY - 0.08, LT_FZ - 0.05))
        shovel((-0.45, LT_FY - 0.42, 0.0), (-0.38, LT_FY - 0.06, 1.35))
        rake(rnd, (-0.78, LT_FY - 0.36, 0.06), 0.0, lying=False, top=(-0.84, LT_FY - 0.07, 1.6))
    placed(tools, (CB_LT[0], CB_LT[1], 0.0))
    bucket(CB_LT[0] - LT_W - 0.45, CB_LT[1] - 0.35, rnd)
    firewood_stack(rnd, 2.75, 0.75)
    basket(2.45, -0.9, rnd, fill=False, s=0.95, yaw=0.3)
    bb = SOLID["carbonera"]
    mesa = (0.0, bb[1] - 0.13, 0.0)   # 0,13 m delante del borde de la parva
    toca = (0.0, mesa[1] - 0.9, 0.0)
    empty("Mesa", mesa)
    empty("Toca", toca)
    empty("Humo", (0.0, 0.0, top))
    for k, p in enumerate(vents): empty("Respiradero_%02d" % k, tuple(p))
    INFO["carbonera"] = {"mesa": mesa, "toca": toca, "humo": (0.0, 0.0, round(top, 3)), "pilas": CB_PILA}

def armazon_carbonera():
    """La etapa del medio del panel 2: el claro pelado y tiznado, la estaca, unos leños tirados y el
    armazón del tinglado sin las ramas."""
    rnd = random.Random(811)
    clearing(rnd, bits=20)
    pole(1.95)
    for k in range(7):   # los leños que van a ir al cono, tirados alrededor
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.8, 1.6); q = a + rnd.uniform(-0.6, 0.6) + math.pi / 2
        P = Vector((math.cos(a) * d, math.sin(a) * d, 0.08)); t = Vector((math.cos(q), math.sin(q), 0))
        split_log(P - t * 0.45, P + t * 0.45, 0.1, rnd, out=(0, 0, -1))   # la corteza abajo: se ven las caras partidas, claras
    placed(lambda: lean_to_frame(rnd, False), (CB_LT[0], CB_LT[1], 0.0))

# ═══════════════════════════════════════════════════════════════════════════
#  La pila (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
def sack(rnd, x, y, z, h=0.5, R=0.19, lying=False, yaw=0.0):
    """Una bolsa de arpillera llena de carbón: parada y abierta arriba (los terrones a la vista) o acostada
    y atada (a lo largo de `yaw`)."""
    if not lying:
        o = lathe([(0.0, 0.0), (R * 0.82, 0.0), (R, h * 0.12), (R * 1.02, h * 0.5), (R * 0.92, h * 0.82), (R * 0.8, h), (R * 0.88, h * 1.04), (R * 0.72, h * 0.96), (0.0, h * 0.92)],
                  rnd.choice(("Arpillera", "Arpillera_Osc")), sides=9, name="bolsa")
        o.location = (x, y, z); o.rotation_euler.z = rnd.uniform(0, 1)
        o.scale = (1.0, rnd.uniform(0.88, 0.96), 1.0)
        for k in range(6):
            a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random()) * R * 0.55
            lump(rnd, (x + math.cos(a) * d, y + math.sin(a) * d, z + h * 0.92 + (0.03 if d < R * 0.3 else 0.0)), rnd.uniform(0.045, 0.065))
        return z + h
    def build():
        o = lathe([(0.0, -h * 0.5), (R * 0.75, -h * 0.5), (R, -h * 0.35), (R * 1.02, 0.0), (R * 0.95, h * 0.3), (R * 0.55, h * 0.45), (0.06, h * 0.5), (0.05, h * 0.6), (0.09, h * 0.68), (0.0, h * 0.68)],
                  rnd.choice(("Arpillera", "Arpillera_Osc")), sides=9, name="bolsa")
        cyl(0.065, 0.03, (0, 0, h * 0.5), "Soga", verts=6)
    # acostada: su eje (Z) pasa a lo largo de X
    placed(build, (x, y, z + R * 0.85), yaw, tilt=(0.0, math.pi / 2))
    return z + R * 1.7

def pila_carbon():
    """Las tablas ("Base") con dos canastas adelante (Capa_00, 01) y dos bolsas paradas atrás (02, 03); encima
    una bolsa acostada y atada sobre las de atrás (04) y una canasta chica sobre las dos de adelante (05)."""
    rnd = random.Random(831)
    for k, y in enumerate((-0.25, 0.0, 0.25)):   # el piso de tablas
        box((1.02, 0.23, 0.03), (0.0, y, 0.015), ("Tabla_Media", "Tabla", "Tabla_Media")[k], rot=(0, 0, rnd.uniform(-0.02, 0.02)))
    for sx in (-1, 1): box((0.06, 0.76, 0.03), (sx * 0.4, 0.0, -0.0), "Tabla_Osc")
    z0 = 0.03
    hb = [0.0]
    def bk(x, y, yaw):
        def f():
            hb[0] = basket(0.0, 0.0, rnd, fill=True, s=1.0, yaw=yaw)
        placed(f, (x, y, z0))
    named("Capa_00", lambda: bk(-0.25, -0.16, 0.2))
    named("Capa_01", lambda: bk(0.25, -0.16, -0.3))
    named("Capa_02", lambda: sack(rnd, -0.25, 0.2, z0, 0.5, 0.18))
    named("Capa_03", lambda: sack(rnd, 0.25, 0.2, z0, 0.47, 0.18))
    named("Capa_04", lambda: sack(rnd, 0.0, 0.2, z0 + 0.45, 0.4, 0.13, lying=True, yaw=0.08))
    named("Capa_05", lambda: placed(lambda: basket(0.0, 0.0, rnd, fill=True, s=0.68, yaw=0.5), (0.0, -0.16, z0 + hb[0] - 0.005)))

#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"carbonera": carbonera, "armazon_carbonera": armazon_carbonera, "pila_carbon": pila_carbon}
KEEP = ("Capa_", "Etapa_")   # las capas de la pila y las cuatro etapas de la parva quedan aparte
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte "Capa_NN" (en la pila, el resto se llama
    "Base") y "Etapa_*" (en la carbonera). Los vacíos ("Mesa", "Toca", "Humo", "Respiradero_NN") quedan
    como están."""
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
    print("CARBONERA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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

ETAPAS = ("Etapa_vacia", "Etapa_cono", "Etapa_tapada", "Etapa_abierta")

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
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), res=(900, 675), margin=0.95)
        return
    # una etapa a la vez (las otras apagadas, como hace el juego)
    def solo(etapa):
        for o in meshes:
            if o.name.startswith("Etapa_"):
                off = not o.name.startswith(etapa)
                o.hide_render = off; o.hide_set(off)
    for etapa in ETAPAS:
        solo(etapa)
        tag = etapa.split("_")[1]
        shoot(os.path.join(SHOTS, name + "_juego_" + tag + ".png"), meshes, (0.0, -1.0, 1.0), margin=0.95)
        shoot(os.path.join(SHOTS, name + "_34_" + tag + ".png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    solo("Etapa_tapada")
    shoot(os.path.join(SHOTS, name + "_34izq.png"), meshes, (-0.85, -1.15, 0.7), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.3), res=(900, 675))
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
    # con la pila en su lugar y junto al ahumadero (la escala)
    pila = []
    if os.path.exists(os.path.join(OUT, "pila_carbon.glb")):
        px, py = CB_PILA["carbon"][:2]
        pila = [o for o in load("pila_carbon", offset=(px, py, 0)) if o.type == "MESH"]
        shoot(os.path.join(SHOTS, name + "_con_pila.png"), meshes + pila, (0.0, -1.0, 1.0), margin=0.95)
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    others = []
    if os.path.exists(os.path.join(folder, "ahumadero.glb")): others += load("ahumadero", folder=folder, offset=(-7.5, 0, 0))
    if others:
        shoot(os.path.join(SHOTS, "carbonera_junto_a_otros.png"), meshes + pila + [o for o in others if o.type == "MESH"], (0.3, -1.15, 0.8), res=(1400, 700), margin=0.65)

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
            if "humo" in e: line += ", humo (%.2f, %.2f, %.2f)" % (e["humo"][0], e["humo"][2], -e["humo"][1])
            for k, p in e.get("pilas", {}).items(): line += ", pila %s (%.2f, 0, %.2f)" % (k, p[0], -p[1])
            print(line)
