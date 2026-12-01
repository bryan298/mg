# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · árboles propios (pino, roble, abedul) en tres tamaños
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_arboles.py -- <carpeta_salida> [especie|all] [render]
#
#  Contrato con el juego (tree_decoration.gd):
#   - una sola malla por archivo, con el origen en la base del tronco;
#   - el juego la escala entre 1,6 y 3,4 por instancia: la altura del modelo
#     se elige para que el árbol final mida lo que mide uno de verdad
#     (pino 5–15 m, roble 4–12 m, abedul 4,5–13 m);
#   - los materiales de follaje se llaman "Hojas_*" (SeasonVisuals los tiñe por
#     estación y los hace caer en otoño); la corteza "Corteza_*".
#   - presupuesto: hay ~3.000 árboles en la isla, así que 250–700 triángulos cada uno.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, random, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
WHICH = argv[1] if len(argv) > 1 else "all"
RENDER = len(argv) > 2 and argv[2] == "render"

# Paleta en sRGB (se pasa a lineal al crear el material, como en el kit).
PALETTE = {
    "Hojas_Pino": (0.15, 0.25, 0.14), "Hojas_Pino_Claro": (0.20, 0.31, 0.16),
    "Hojas_Roble": (0.29, 0.41, 0.15), "Hojas_Roble_Claro": (0.36, 0.47, 0.18),
    "Hojas_Abedul": (0.44, 0.54, 0.21),
    "Corteza_Pino": (0.32, 0.21, 0.14), "Corteza_Roble": (0.26, 0.19, 0.13),
    "Corteza_Abedul": (0.85, 0.83, 0.77), "Corteza_Marcas": (0.13, 0.12, 0.11),
}

MATS = {}
_NOISE = {}
def M(name):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[name]], 1.0)
    b.inputs["Roughness"].default_value = 0.9
    MATS[name] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
    _NOISE.clear()   # el reset borra las texturas: la caché quedaría apuntando a nada

def noise(scale):
    if scale not in _NOISE:
        t = bpy.data.textures.new("Ruido%.2f" % scale, "CLOUDS"); t.noise_scale = scale; t.noise_depth = 2
        _NOISE[scale] = t
    return _NOISE[scale]

def displace(ob, scale, strength, subdiv=0):
    if subdiv:
        s = ob.modifiers.new("S", "SUBSURF"); s.subdivision_type = "SIMPLE"; s.levels = subdiv; s.render_levels = subdiv
    d = ob.modifiers.new("D", "DISPLACE"); d.texture = noise(scale); d.strength = strength; d.texture_coords = "GLOBAL"

def cone(r1, r2, h, loc, mat, verts=8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object; o.data.materials.append(M(mat)); return o

def blob(r, loc, mat, scale=(1, 1, 1), subdiv=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=r, location=loc)
    o = bpy.context.active_object; o.scale = scale; o.data.materials.append(M(mat)); return o

def branch(base, direction, length, r, mat):
    """Rama cónica desde `base` en la dirección dada."""
    d = Vector(direction).normalized()
    mid = Vector(base) + d * length / 2
    rot = d.to_track_quat("Z", "Y").to_euler()
    return cone(r, r * 0.45, length, mid, mat, verts=6, rot=rot)

# ── Especies ────────────────────────────────────────────────────────────────

def pine(H, seed):
    """Pino silvestre: tronco recto y fino, pisos de ramas irregulares que se achican hacia la punta."""
    random.seed(seed)
    cone(0.032 * H, 0.012 * H, 0.6 * H, (0, 0, 0.3 * H), "Corteza_Pino", verts=7)
    tiers = 7
    base_z = 0.20 * H
    for k in range(tiers):
        f = k / (tiers - 1)
        r = (0.27 - 0.21 * f) * H * random.uniform(0.88, 1.1)
        h = (0.24 - 0.10 * f) * H
        z = base_z + f * 0.66 * H + h / 2
        mat = "Hojas_Pino" if k % 2 == 0 else "Hojas_Pino_Claro"
        o = cone(r, r * 0.08, h, (random.uniform(-0.025, 0.025) * H, random.uniform(-0.025, 0.025) * H, z), mat, verts=10,
                 rot=(random.uniform(-0.07, 0.07), random.uniform(-0.07, 0.07), random.uniform(0, math.pi)))
        displace(o, 0.35, 0.07 * H, subdiv=1)

def _clumps(center, radii, n, mats, H, rng_scale=(1, 1, 0.8), clump=(0.10, 0.16), strength=0.06, low=-0.35):
    """Copa hecha de racimos: puntos sobre un elipsoide (y algunos adentro), cada uno una masa con ruido."""
    for k in range(n):
        u = random.uniform(low, 1.0)                   # cuánto baja la copa por debajo de su centro
        a = random.uniform(0, math.pi * 2)
        shell = random.uniform(0.55, 1.0)
        p = Vector((math.cos(a) * math.sqrt(1 - u * u) * radii[0] * shell,
                    math.sin(a) * math.sqrt(1 - u * u) * radii[1] * shell,
                    u * radii[2] * shell)) + center
        o = blob(random.uniform(*clump) * H, p, random.choice(mats), scale=rng_scale, subdiv=1)
        displace(o, 0.25, strength * H)

def oak(H, seed):
    """Roble: tronco corto que se abre en ramas gruesas y una copa ancha y despareja."""
    random.seed(seed)
    trunk_h = 0.36 * H
    cone(0.06 * H, 0.04 * H, trunk_h, (0, 0, trunk_h / 2), "Corteza_Roble", verts=8)
    fork = Vector((0, 0, trunk_h * 0.9))
    for k in range(4):
        a = k * math.pi / 2 + random.uniform(-0.4, 0.4)
        d = (math.cos(a) * 0.8, math.sin(a) * 0.8, 1.0)
        branch(fork, d, 0.30 * H * random.uniform(0.85, 1.1), 0.026 * H, "Corteza_Roble")
    _clumps(Vector((0, 0, 0.64 * H)), (0.33 * H, 0.31 * H, 0.27 * H), 22,
            ["Hojas_Roble", "Hojas_Roble", "Hojas_Roble_Claro"], H, clump=(0.14, 0.20), strength=0.05, low=-0.75)

def birch(H, seed):
    """Abedul: tronco fino y blanco con marcas oscuras; copa alta, angosta, clara y suelta."""
    random.seed(seed)
    lean = random.uniform(-0.05, 0.05)
    trunk_h = 0.85 * H
    cone(0.022 * H, 0.008 * H, trunk_h, (lean * trunk_h / 2, 0, trunk_h / 2), "Corteza_Abedul", verts=7, rot=(0, lean, 0))
    for k in range(7):
        z = random.uniform(0.06, 0.5) * H
        r = 0.022 * H * (1 - z / trunk_h * 0.6)
        a = random.uniform(0, math.pi * 2)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * r + lean * z, math.sin(a) * r, z), rotation=(0, 0, a))
        o = bpy.context.active_object; o.scale = (0.008 * H, 0.022 * H, 0.008 * H); o.data.materials.append(M("Corteza_Marcas"))
    _clumps(Vector((lean * 0.62 * H, 0, 0.62 * H)), (0.15 * H, 0.14 * H, 0.30 * H), 16,
            ["Hojas_Abedul"], H, rng_scale=(1, 1, 1.2), clump=(0.09, 0.13), strength=0.04, low=-0.8)

# Altura del modelo (el juego lo multiplica por 1,6–3,4)
SPECIES = {
    # ×1,6–3,4 en el juego: pino 5–15 m, roble 4–12 m, abedul 4,5–13 m.
    # (Con un 20 % más el bosque tapaba la aldea en la vista media.)
    "pine":  (pine,  {"small": 2.8, "medium": 3.6, "large": 4.4}),
    "oak":   (oak,   {"small": 2.3, "medium": 2.95, "large": 3.6}),
    "birch": (birch, {"small": 2.6, "medium": 3.3, "large": 3.9}),
}

BUDGET = {"pine": 420, "oak": 680, "birch": 480}   # triángulos: ~3.000 árboles en la isla

def finalize(name):
    scene = bpy.context.scene
    obs = [o for o in scene.objects if o.type == "MESH"]
    for ob in obs:
        bpy.context.view_layer.objects.active = ob
        for m in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    tree = bpy.context.active_object
    tree.name = name
    # Copa con facetas suaves: sombreado suave por ángulo (el look "pintado", no de origami).
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    tris = sum(len(p.vertices) - 2 for p in tree.data.polygons)
    budget = BUDGET[name.split("_")[0]]
    if tris > budget:
        dec = tree.modifiers.new("Dec", "DECIMATE"); dec.ratio = budget / tris
        bpy.ops.object.modifier_apply(modifier="Dec")
        tris = sum(len(p.vertices) - 2 for p in tree.data.polygons)
    print("ARBOL", name, "triangulos", tris, "alto %.2f" % tree.dimensions.z)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_apply=True)
    return tree

def render_sheet(names):
    """Todas las variantes en fila, para revisarlas juntas."""
    reset()
    x = 0.0
    for n in names:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x = x
        x += 5.5
    bpy.ops.mesh.primitive_plane_add(size=80, location=(x / 2, 0, 0))
    g = bpy.context.active_object
    gm = bpy.data.materials.new("Pasto"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.20, 0.06, 1)
    g.data.materials.append(gm)
    scene = bpy.context.scene
    sun = bpy.data.lights.new("Sol", "SUN"); sun.energy = 3.5; sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sol", sun); so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
    scene.collection.objects.link(so)
    world = bpy.data.worlds.new("Cielo"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.52, 0.64, 0.80, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
    cam = bpy.data.cameras.new("Cam"); cam.lens = 35
    co = bpy.data.objects.new("Cam", cam); scene.collection.objects.link(co)
    co.location = (x / 2 - 2.75, -48.0, 6.0)
    co.rotation_euler = (Vector((x / 2 - 2.75, 0, 2.4)) - co.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = co
    scene.render.engine = "BLENDER_EEVEE"
    try:
        scene.view_settings.view_transform = "AgX"; scene.view_settings.exposure = -0.3
    except Exception:
        pass
    scene.render.resolution_x = 2000; scene.render.resolution_y = 560
    scene.render.filepath = os.path.join(OUT, "arboles_render.png")
    bpy.ops.render.render(write_still=True)

done = []
for sp, (fn, sizes) in SPECIES.items():
    if WHICH not in ("all", sp): continue
    for i, (sz, H) in enumerate(sizes.items()):
        reset()
        fn(H, seed=100 * list(SPECIES).index(sp) + i)   # determinista (hash() cambia entre corridas)
        finalize("%s_%s" % (sp, sz))
        done.append("%s_%s" % (sp, sz))
if RENDER:
    render_sheet(done)
print("ARBOLES_LISTO")
