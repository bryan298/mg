# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · detalle del suelo: rocas, matas, helecho y flores
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_suelo.py -- <carpeta_salida> [render]
#
#  Piezas chicas que se dibujan por miles con MultiMesh (ground_detail.gd): una
#  malla por archivo, origen en la base, tamaño real en metros (el juego varía
#  ±30 %). Presupuesto de 60 a 260 triángulos. Misma paleta que el kit y los
#  árboles (sRGB, a lineal al exportar).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

# Arte nuevo (2-dic, docs/referencias/): grises de piedra más claros y verdes salvia
# como los árboles nuevos.
PALETTE = {
    "Roca": (0.58, 0.57, 0.54), "Roca_Oscura": (0.45, 0.44, 0.42), "Musgo": (0.50, 0.55, 0.36),
    "Hojas_Mata": (0.44, 0.55, 0.29), "Hojas_Mata_Clara": (0.53, 0.63, 0.35),
    "Helecho": (0.42, 0.56, 0.27), "Tallo": (0.40, 0.50, 0.25),
    "Flor_Amarilla": (0.95, 0.72, 0.12), "Flor_Blanca": (0.93, 0.92, 0.86), "Flor_Violeta": (0.55, 0.34, 0.76),
    "Centro_Flor": (0.85, 0.62, 0.15), "Baya": (0.66, 0.09, 0.15),
    "Madera_Deriva": (0.60, 0.56, 0.50), "Madera_Deriva_Corte": (0.74, 0.70, 0.62),
}
DOUBLE_SIDED = {"Helecho", "Hojas_Mata", "Hojas_Mata_Clara", "Tallo"}

MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.92
    m.use_backface_culling = n not in DOUBLE_SIDED
    MATS[n] = m; return m

_TEX = {}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); _TEX.clear()

def tex(scale, kind="CLOUDS"):
    k = (scale, kind)
    if k not in _TEX:
        t = bpy.data.textures.new("T%.2f%s" % (scale, kind), kind)
        if kind == "CLOUDS": t.noise_scale = scale; t.noise_depth = 2
        else: t.noise_scale = scale; t.distance_metric = "DISTANCE"
        _TEX[k] = t
    return _TEX[k]

def act(): return bpy.context.active_object

# ── Rocas ─────────────────────────────────────────────────────────────────

def rock(seed, w, d, h):
    """Bloque partido: icoesfera aplastada, con caras grandes (voronoi) y musgo donde mira al cielo."""
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.5, location=(0, 0, 0))   # 320 caras: con 80 el voronoi no parte nada
    o = act(); o.scale = (w, d, h)
    o.data.materials.append(M("Roca")); o.data.materials.append(M("Roca_Oscura")); o.data.materials.append(M("Musgo"))
    dv = o.modifiers.new("V", "DISPLACE"); dv.texture = tex(0.45, "VORONOI"); dv.strength = 0.32; dv.texture_coords = "GLOBAL"
    dc = o.modifiers.new("C", "DISPLACE"); dc.texture = tex(0.25); dc.strength = 0.08; dc.texture_coords = "GLOBAL"
    bpy.ops.object.modifier_apply(modifier="V"); bpy.ops.object.modifier_apply(modifier="C")
    bpy.ops.object.transform_apply(scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:            # base plana y un poco enterrada: no flota en pendientes
        v.co.z -= zmin + h * 0.18
        if v.co.z < 0: v.co.z *= 0.25
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        if n.z > 0.72 and random.random() < 0.75: f.material_index = 2   # musgo arriba
        elif n.z < 0.2: f.material_index = 1                                # sucia en los flancos y abajo (antes al azar: damero)
    bm.to_mesh(o.data); bm.free()

# ── Vegetación baja ───────────────────────────────────────────────────────

def bush(seed, w, h):
    random.seed(seed)
    for k in range(7):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, w * 0.32)
        c = (math.cos(a) * r, math.sin(a) * r, random.uniform(0.35, 0.62) * h)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.22, 0.32) * w, location=c)
        o = act(); o.scale = (1, 1, 0.8)
        o.data.materials.append(M(random.choice(["Hojas_Mata", "Hojas_Mata", "Hojas_Mata_Clara"])))
        d = o.modifiers.new("D", "DISPLACE"); d.texture = tex(0.3); d.strength = 0.12 * w; d.texture_coords = "GLOBAL"

def berry_bush(seed, w, h):
    """Mata de bayas (recurso del recolector): la mata de siempre con frutos rojos a la vista,
    para que no se confunda con las decorativas."""
    random.seed(seed)
    centers = []
    for k in range(6):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, w * 0.28)
        c = Vector((math.cos(a) * r, math.sin(a) * r, random.uniform(0.38, 0.6) * h))
        rad = random.uniform(0.22, 0.3) * w
        centers.append((c, rad))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rad, location=c)
        o = act(); o.scale = (1, 1, 0.8); o.data.materials.append(M("Hojas_Mata"))
    for k in range(26):
        c, rad = random.choice(centers)
        d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))).normalized()
        p = c + Vector((d.x * rad, d.y * rad, d.z * rad * 0.8)) * 1.02
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.045 * w, location=p)
        act().data.materials.append(M("Baya"))

def driftwood(seed, L, r):
    """Tronco de deriva: lavado y blanqueado por el mar, con muñones de ramas rotas.
    Va a lo largo de Y (como el log de Kenney que reemplaza: 0,7 m)."""
    random.seed(seed)
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=r, depth=L, location=(0, 0, r * 0.8), rotation=(math.pi / 2, 0, 0))
    o = act(); o.data.materials.append(M("Madera_Deriva")); o.data.materials.append(M("Madera_Deriva_Corte"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=3); bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:   # se afina hacia una punta y se tuerce un poco
        t = (v.co.y / L) + 0.5
        k = 1.0 - 0.35 * t
        v.co.x *= k; v.co.z = (v.co.z - r * 0.8) * k + r * 0.8 + math.sin(t * 2.5) * r * 0.25
    for p in o.data.polygons:   # cortes de los extremos más claros
        if abs(p.normal.y) > 0.9: p.material_index = 1
    for k in range(2):
        y = random.uniform(-0.25, 0.25) * L
        a = random.uniform(0.4, 1.1) * (1 if k else -1)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r * 0.45, radius2=r * 0.2, depth=r * 2.2,
                                        location=(math.sin(a) * r * 1.2, y, r * 0.8 + math.cos(a) * r * 1.2), rotation=(0, a, 0))
        act().data.materials.append(M("Madera_Deriva"))

def fern(seed, L):
    """Helecho: frondas curvadas que salen de un centro (planos con doble cara)."""
    random.seed(seed)
    for k in range(8):
        a = k * math.pi * 2 / 8 + random.uniform(-0.2, 0.2)
        n = 6
        bm = bmesh.new()
        prev = None
        for i in range(n + 1):
            t = i / n
            # sube y se arquea hacia afuera
            r = t * L
            z = math.sin(t * math.pi * 0.85) * L * 0.55
            width = (0.16 * L) * math.sin(t * math.pi) + 0.01
            cx, cy = math.cos(a) * r, math.sin(a) * r
            px, py = -math.sin(a) * width, math.cos(a) * width
            v1 = bm.verts.new((cx - px, cy - py, z)); v2 = bm.verts.new((cx + px, cy + py, z))
            if prev: bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
        me = bpy.data.meshes.new("Fronda"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("Fronda", me); bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(M("Helecho"))

def flowers(seed, color):
    """Mata de flores: tallos finos, hojas en la base y corolas aplanadas."""
    random.seed(seed)
    for k in range(9):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, 0.16)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(0.18, 0.36)
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.006, radius2=0.004, depth=h, location=(x, y, h / 2))
        act().data.materials.append(M("Tallo"))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.028, 0.042), location=(x, y, h))
        p = act(); p.scale = (1, 1, 0.45); p.data.materials.append(M(color))
        if color != "Flor_Amarilla":
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.012, location=(x, y, h + 0.012))
            act().data.materials.append(M("Centro_Flor"))
    for k in range(5):   # hojas basales
        a = random.uniform(0, math.pi * 2)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(math.cos(a) * 0.06, math.sin(a) * 0.06, 0.04), rotation=(0.9, 0, a))
        l = act(); l.scale = (0.05, 0.13, 1); l.data.materials.append(M("Tallo"))

# ── Arte nuevo: piedras y matas facetadas (docs/referencias/) ─────────────
def rock2(seed, w, d, h):
    """Piedra facetada: icoesfera de 80 caras con los vértices corridos al azar, base
    plana y un poco enterrada, gris clara con la base más oscura y algo de musgo arriba."""
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.5, location=(0, 0, 0))
    o = act(); o.scale = (w, d, h)
    o.data.materials.append(M("Roca")); o.data.materials.append(M("Roca_Oscura")); o.data.materials.append(M("Musgo"))
    bpy.ops.object.transform_apply(scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:
        v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.6, 0.6))) * 0.07 * max(w, d)
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= zmin + h * 0.15
        if v.co.z < 0: v.co.z *= 0.2
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        if n.z > 0.9 and random.random() < 0.22: f.material_index = 2   # pocas manchas de musgo
        elif n.z < 0.15: f.material_index = 1
    bm.to_mesh(o.data); bm.free()

def bush2(seed, w, h, berries=False):
    """Mata redonda: una esfera facetada grande al centro y 3 o 4 menores alrededor, muy
    solapadas (como las copas de los árboles nuevos); la de bayas, con frutos rojos."""
    random.seed(seed)
    centers = [(Vector((0, 0, h * 0.5)), w * 0.36)]
    n = random.choice((3, 4))
    a0 = random.uniform(0, math.pi * 2)
    for k in range(n):
        a = a0 + k * math.pi * 2 / n + random.uniform(-0.35, 0.35)
        r = w * random.uniform(0.17, 0.22)
        centers.append((Vector((math.cos(a) * r, math.sin(a) * r, h * random.uniform(0.34, 0.46))), w * random.uniform(0.24, 0.29)))
    for c, rad in centers:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rad, location=c)
        o = act(); o.scale = (1, 1, 0.82); o.rotation_euler = (0, 0, random.uniform(0, 3))
        tone = "Hojas_Mata" if (berries or c.z > h * 0.48) else random.choice(["Hojas_Mata", "Hojas_Mata_Clara"])
        o.data.materials.append(M(tone))
    if berries:
        for k in range(26):
            c, rad = random.choice(centers)
            d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0.0, 1))).normalized()
            p = c + Vector((d.x * rad, d.y * rad, d.z * rad * 0.82)) * 0.98
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.04 * w, location=p)
            act().data.materials.append(M("Baya"))

def flowers2(seed, color):
    """Matita florida facetada: un cojín de hojas bajo con flores de cinco pétalos que
    apenas asoman (de lejos se lee como pasto con puntos de color, no como hongos)."""
    random.seed(seed)
    for k in range(3):   # cojín de hojas
        a = k * math.pi * 2 / 3 + random.uniform(-0.4, 0.4); r = 0.0 if k == 0 else random.uniform(0.06, 0.09)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.08, 0.1), location=(math.cos(a) * r, math.sin(a) * r, 0.04))
        o = act(); o.scale = (1.25, 1.25, 0.6); o.data.materials.append(M("Tallo"))
    for k in range(8):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0.02, 0.15)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(0.1, 0.19)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, h / 2))
        o = act(); o.scale = (0.012, 0.012, h); o.data.materials.append(M("Tallo"))
        # corola: un icosaedro chato (20 caras); de cerca se lee como pétalos facetados
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.034, location=(x, y, h))
        pe = act(); pe.scale = (1, 1, 0.38); pe.rotation_euler = (0, 0, random.uniform(0, math.pi)); pe.data.materials.append(M(color))
        bpy.ops.mesh.primitive_cube_add(size=0.016, location=(x, y, h + 0.01))
        act().data.materials.append(M("Centro_Flor"))

PIECES = {
    "roca_a": lambda: rock2(1, 1.1, 0.9, 0.7),
    "roca_b": lambda: rock2(2, 1.6, 1.1, 0.8),
    "roca_c": lambda: rock2(3, 0.7, 0.6, 0.55),
    # Del tamaño de las piedras de Kenney que reemplazan en lagos y playas
    "piedra_chica_a": lambda: rock2(4, 0.42, 0.40, 0.22),
    "piedra_chica_b": lambda: rock2(5, 0.38, 0.34, 0.20),
    "piedra_grande": lambda: rock2(6, 0.85, 1.0, 0.34),
    "mata_a": lambda: bush2(11, 1.3, 0.9),
    "mata_b": lambda: bush2(12, 0.9, 0.7),
    "mata_bayas": lambda: bush2(13, 1.1, 0.8, berries=True),
    "helecho": lambda: fern(21, 0.6),
    "tronco_deriva": lambda: driftwood(41, 0.7, 0.1),
    "flores_amarillas": lambda: flowers2(31, "Flor_Amarilla"),
    "flores_blancas": lambda: flowers2(32, "Flor_Blanca"),
    "flores_violetas": lambda: flowers2(33, "Flor_Violeta"),
}
BUDGET = {"tronco": 260, "roca": 420, "piedra": 200, "mata": 1100, "helecho": 120, "flores": 620}

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obs) > 1: bpy.ops.object.join()
    p = act(); p.name = name
    bpy.ops.object.shade_flat()               # todo facetado, como las referencias
    tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    budget = BUDGET[name.split("_")[0]]
    if tris > budget:
        d = p.modifiers.new("Dec", "DECIMATE"); d.ratio = budget / tris
        bpy.ops.object.modifier_apply(modifier="Dec")
        tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("SUELO", name, "triangulos", tris, "tamaño %.2f x %.2f x %.2f" % tuple(p.dimensions))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    """Hoja de estudio: las piezas en una grilla de 5 columnas sobre pasto."""
    reset()
    cols, step = 5, 1.9
    for idx, n in enumerate(PIECES):
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x = (idx % cols) * step; o.location.y = (idx // cols) * step
    cx, cy = (cols - 1) * step / 2, step
    bpy.ops.mesh.primitive_plane_add(size=60, location=(cx, cy, 0))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.24, 0.08, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.85, 0.1, -0.6); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.52, 0.64, 0.8, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 50; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (cx, cy - 10.5, 6.5); co.rotation_euler = (Vector((cx, cy, 0.2)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = -0.3
    except Exception: pass
    sc.render.resolution_x = 1600; sc.render.resolution_y = 1000
    sc.render.filepath = os.path.join(OUT, "suelo_render.png"); bpy.ops.render.render(write_still=True)

for n, fn in PIECES.items():
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
print("SUELO_LISTO")
