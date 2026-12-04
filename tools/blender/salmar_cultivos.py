# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · los cultivos del campo (la siembra, parte 3: docs/referencias/fase11/siembra_2_campos.jpg
#  y siembra_3_cultivos.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_cultivos.py -- <carpeta_salida> [render]
#
#  Un solo cultivos.glb con una malla por pieza (FieldsView las instancia de a miles en un
#  MultiMesh, así que van con poquísimos triángulos y el color pintado en los vértices: una sola
#  superficie, sin materiales):
#  - trigo_0/1/2, nabo_0/1/2, habas_0/1/2, lino_0/1/2: la mata de cada cultivo joven, a medias y
#    madura (una mata ≈ 0,6 m de ancho: a 0,66 m hacen alfombra, como la referencia)
#  - rastrojo: los tallos cortados que quedan del trigo y el lino
#  - parva: tres gavillas paradas en el rastrojo (el campo a medio cosechar)
#  - flor_0/1: el trébol del barbecho con una flor blanca o violeta
#  El origen va en la base de la mata; el alto de la planta es +Z acá (+Y en Godot).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, random, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv

COL = {
    "Verde": (0.36, 0.60, 0.18), "Verde_Claro": (0.50, 0.70, 0.24), "Verde_Osc": (0.20, 0.42, 0.14),
    "Espiga_Verde": (0.56, 0.66, 0.26), "Paja": (0.86, 0.66, 0.24), "Paja_Clara": (0.94, 0.78, 0.36), "Espiga": (0.90, 0.64, 0.20),
    "Rastrojo": (0.86, 0.76, 0.46), "Nabo": (0.94, 0.91, 0.87), "Nabo_Morado": (0.58, 0.18, 0.50),
    "Flor_Blanca": (0.96, 0.95, 0.90), "Flor_Ojo": (0.10, 0.08, 0.08), "Vaina": (0.44, 0.62, 0.20),
    "Lino_Tallo": (0.46, 0.62, 0.34), "Lino_Flor": (0.62, 0.72, 0.96), "Lino_Seco": (0.70, 0.54, 0.28), "Lino_Capsula": (0.78, 0.60, 0.30),
    "Trebol": (0.24, 0.50, 0.16), "Flor_Violeta": (0.66, 0.44, 0.84), "Soga": (0.62, 0.48, 0.26),
}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in COL[n]], 1)
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def blade(base, tip, w, col, bend=Vector((0, 0, 0)), segs=2):
    """Una hoja: una cinta que se afina hasta la punta, con un quiebre (segs tramos)."""
    base = Vector(base); tip = Vector(tip); d = tip - base
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
    vs, fs = [], []
    for k in range(segs + 1):
        t = k / segs
        p = base + d * t + bend * (t * t)
        ww = w * (1.0 - t) + 0.004
        vs += [p - side * ww * 0.5, p + side * ww * 0.5]
    for k in range(segs):
        a = k * 2
        fs.append((a, a + 1, a + 3, a + 2))
    me = bpy.data.meshes.new("hoja"); me.from_pydata(vs, [], fs); me.update(); me.materials.append(M(col))
    o = bpy.data.objects.new("hoja", me); bpy.context.scene.collection.objects.link(o); return o

def stalk(base, tip, r, col, verts=4):
    a = Vector(base); b = Vector(tip); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2, end_fill_type="NOTHING")
    o = act(); o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(M(col)); return o

def lump(r, loc, col, scale=(1, 1, 1), axis=None, sub=1):
    """Un bulto facetado: un octaedro (8 triángulos; van de a miles en el campo)."""
    vs = [(r, 0, 0), (-r, 0, 0), (0, r, 0), (0, -r, 0), (0, 0, r), (0, 0, -r)]
    fs = [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)]
    me = bpy.data.meshes.new("bulto"); me.from_pydata(vs, [], fs); me.update(); me.materials.append(M(col))
    o = bpy.data.objects.new("bulto", me); bpy.context.scene.collection.objects.link(o)
    o.location = loc; o.scale = scale
    if axis is not None: o.rotation_euler = Vector(axis).normalized().to_track_quat("Z", "Y").to_euler()
    return o

def leaf(base, d, length, width, col):
    """Una hoja ancha (de nabo o de haba): un rombo con el nervio levantado, un poco cóncava."""
    base = Vector(base); d = Vector(d).normalized()
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
    up = side.cross(d).normalized()
    mid = base + d * length * 0.45
    vs = [base, mid - side * width * 0.5 + up * 0.02, base + d * length, mid + side * width * 0.5 + up * 0.02, mid + up * 0.05]
    fs = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    me = bpy.data.meshes.new("hoja"); me.from_pydata(vs, [], fs); me.update(); me.materials.append(M(col))
    o = bpy.data.objects.new("hoja", me); bpy.context.scene.collection.objects.link(o); return o

# ── Las matas ─────────────────────────────────────────────────────────────
def wheat(stage, rnd):
    n = (7, 11, 11)[stage]
    for k in range(n):
        a = rnd.uniform(0, math.tau); r = rnd.uniform(0.0, 0.2)
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        lean = Vector((math.cos(a), math.sin(a), 0)) * rnd.uniform(0.04, 0.12)
        if stage == 0:
            h = rnd.uniform(0.14, 0.26)
            blade(base, base + lean + Vector((0, 0, h)), 0.035, "Verde" if k % 2 else "Verde_Claro", bend=lean * 0.8)
            continue
        h = rnd.uniform(0.62, 0.82) * (1.0 if stage == 1 else 1.06)
        top = base + lean * (1.0 if stage == 1 else 1.6) + Vector((0, 0, h))
        stalk(base, top, 0.012, "Verde" if stage == 1 else "Paja", 3)
        d = (top - base).normalized()
        if stage == 2: d = (d + Vector((math.cos(a), math.sin(a), 0)) * 0.7 - Vector((0, 0, 0.25))).normalized()   # la espiga se vence
        lump(0.03, top + d * 0.08, "Espiga_Verde" if stage == 1 else "Espiga", scale=(0.8, 0.8, 3.0), axis=d)
        if k % 3 == 0:   # alguna hoja abajo
            blade(base, base + lean * 2.5 + Vector((0, 0, h * 0.45)), 0.03, "Verde_Osc" if stage == 1 else "Paja_Clara", bend=lean * 2)

def turnip(stage, rnd):
    if stage == 2:   # el nabo asomando: morado arriba, blanco abajo
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.1, location=(0, 0, 0.05))
        o = act(); o.scale = (1, 1, 0.95); o.data.materials.append(M("Nabo"))
        o.data.materials.append(M("Nabo_Morado"))
        for p in o.data.polygons: p.material_index = 1 if p.center.z > -0.01 else 0
    n, L, W = ((4, 0.1, 0.07), (6, 0.32, 0.17), (6, 0.34, 0.18))[stage]
    for k in range(n):
        a = k * math.tau / n + rnd.uniform(-0.25, 0.25)
        tilt = (0.35, 0.75, 0.7)[stage]
        d = Vector((math.cos(a) * (1 - tilt), math.sin(a) * (1 - tilt), tilt))
        leaf((math.cos(a) * 0.02, math.sin(a) * 0.02, 0.1 if stage == 2 else 0.01), d, L * rnd.uniform(0.85, 1.1), W, "Verde_Osc" if k % 2 else "Verde")

def beans(stage, rnd):
    h = (0.14, 0.5, 0.66)[stage]
    stalk((0, 0, 0), (0.02, 0.0, h), 0.018 if stage else 0.01, "Verde_Osc", 4)
    if stage == 0:
        for k in range(3):
            a = k * math.tau / 3
            leaf((0, 0, h * 0.8), (math.cos(a), math.sin(a), 0.5), 0.08, 0.06, "Verde")
        return
    for k in range(9 if stage == 1 else 8):   # las matas de hojas
        a = k * 2.39; z = h * (0.25 + 0.7 * k / 9)
        lump(0.09 if stage == 1 else 0.08, (math.cos(a) * 0.12, math.sin(a) * 0.12, z), "Verde_Osc" if k % 2 else "Verde", scale=(1.3, 1.3, 0.6))
    if stage == 1:   # las flores blancas con su ojo oscuro
        for k in range(5):
            a = k * 1.3 + 0.4; z = h * (0.4 + 0.12 * k)
            lump(0.035, (math.cos(a) * 0.17, math.sin(a) * 0.17, z), "Flor_Blanca", scale=(1, 1, 0.7), sub=1)
            lump(0.016, (math.cos(a) * 0.2, math.sin(a) * 0.2, z + 0.01), "Flor_Ojo", sub=1)
    else:            # las vainas colgando
        for k in range(6):
            a = k * 1.05 + 0.2; z = h * (0.3 + 0.1 * k)
            p = Vector((math.cos(a) * 0.17, math.sin(a) * 0.17, z))
            lump(0.03, p - Vector((0, 0, 0.07)), "Vaina", scale=(0.9, 0.9, 3.5), axis=(math.cos(a) * 0.3, math.sin(a) * 0.3, -1))

def flax(stage, rnd):
    n = (6, 8, 8)[stage]
    for k in range(n):
        a = rnd.uniform(0, math.tau); r = rnd.uniform(0.0, 0.16)
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        h = ((0.1, 0.18), (0.5, 0.66), (0.52, 0.66))[stage]
        top = base + Vector((math.cos(a) * 0.05, math.sin(a) * 0.05, rnd.uniform(*h)))
        if stage == 0:
            blade(base, top, 0.02, "Lino_Tallo"); continue
        stalk(base, top, 0.008, "Lino_Tallo" if stage == 1 else "Lino_Seco", 3)
        if stage == 1 and k % 2 == 0:
            for p in range(5):
                b = p * math.tau / 5
                lump(0.022, top + Vector((math.cos(b) * 0.03, math.sin(b) * 0.03, 0.01)), "Lino_Flor", scale=(1, 1, 0.4), sub=1)
        elif stage == 2:
            lump(0.03, top + Vector((0, 0, 0.02)), "Lino_Capsula", sub=1)

def stubble(rnd):
    for k in range(14):
        a = rnd.uniform(0, math.tau); r = rnd.uniform(0.0, 0.26)
        base = Vector((math.cos(a) * r, math.sin(a) * r, 0))
        stalk(base, base + Vector((rnd.uniform(-0.02, 0.02), rnd.uniform(-0.02, 0.02), rnd.uniform(0.06, 0.13))), 0.012, "Rastrojo", 3)

def sheaf_at(x, y, tilt_dir, rnd):
    parts = []
    def fr(r1, r2, h, z0, col):
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r1, radius2=r2, depth=h, location=(0, 0, z0 + h / 2))
        o = act(); o.data.materials.append(M(col)); parts.append(o)
    fr(0.08, 0.05, 0.28, 0.0, "Paja"); fr(0.05, 0.12, 0.28, 0.28, "Paja_Clara"); fr(0.13, 0.03, 0.12, 0.56, "Espiga")
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    j = act(); j.location = (x, y, 0); j.rotation_euler = (-math.sin(tilt_dir) * 0.25, math.cos(tilt_dir) * 0.25, 0)

def stook(rnd):
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        sheaf_at(math.cos(a) * 0.1, math.sin(a) * 0.1, a + math.pi, rnd)

def fallow(variant, rnd):
    for k in range(4):   # el trébol: tres hojitas redondas
        a = k * math.tau / 4 + rnd.uniform(-0.3, 0.3); r = rnd.uniform(0.05, 0.2)
        c = Vector((math.cos(a) * r, math.sin(a) * r, 0.05))
        for j in range(3):
            b = j * math.tau / 3
            lump(0.035, c + Vector((math.cos(b) * 0.035, math.sin(b) * 0.035, 0)), "Trebol", scale=(1, 1, 0.3), sub=1)
    for k in range(5):
        a = rnd.uniform(0, math.tau)
        blade((math.cos(a) * 0.1, math.sin(a) * 0.1, 0), (math.cos(a) * 0.18, math.sin(a) * 0.18, rnd.uniform(0.12, 0.2)), 0.03, "Verde_Claro")
    stalk((0.0, 0.0, 0.0), (0.02, 0.0, 0.18), 0.008, "Verde", 3)
    lump(0.04, (0.02, 0.0, 0.2), "Flor_Blanca" if variant == 0 else "Flor_Violeta", scale=(1, 1, 0.6), sub=1)

PIECES = {}
for st in range(3):
    PIECES["trigo_%d" % st] = (wheat, st)
    PIECES["nabo_%d" % st] = (turnip, st)
    PIECES["habas_%d" % st] = (beans, st)
    PIECES["lino_%d" % st] = (flax, st)
PIECES["rastrojo"] = (lambda st, rnd: stubble(rnd), 0)
PIECES["parva"] = (lambda st, rnd: stook(rnd), 0)
PIECES["flor_0"] = (lambda st, rnd: fallow(0, rnd), 0)
PIECES["flor_1"] = (lambda st, rnd: fallow(1, rnd), 1)

def bake(name):
    """Junta lo armado en un objeto `name` con el color de cada material pintado en los vértices
    (una sola superficie, sin materiales: lo que pide un MultiMesh barato)."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.get("pieza") is None]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obs) > 1: bpy.ops.object.join()
    o = act(); o.name = name; o.data.name = name; o["pieza"] = True
    me = o.data
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        m = me.materials[p.material_index] if me.materials else None
        c = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value if m else (1, 1, 1, 1)
        for li in p.loop_indices:
            attr.data[li].color = (c[0], c[1], c[2], 1.0)
    me.color_attributes.active_color = attr
    me.materials.clear()
    bpy.ops.object.shade_flat()
    return sum(len(p.vertices) - 2 for p in me.polygons)

bpy.ops.wm.read_factory_settings(use_empty=True)
done = []
for i, (name, (fn, st)) in enumerate(PIECES.items()):
    rnd = random.Random(100 + i)
    before = set(bpy.context.scene.objects)
    fn(st, rnd)
    # lo nuevo se arma en el origen; bake() junta solo lo que no es pieza todavía
    tris = bake(name)
    o = bpy.data.objects[name]; o.location = (0, 0, 0)
    done.append(o)
    print("CULTIVO", name, "triangulos", tris)
for k, o in enumerate(done):   # en fila, para mirarlos; el juego usa solo la malla
    o.location = ((k % 6) * 1.2, -(k // 6) * 1.2, 0)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cultivos.glb"), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE")
if RENDER:
    bpy.ops.mesh.primitive_plane_add(size=30, location=(3, -2, -0.01))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.20, 0.12, 0.06, 1); g.data.materials.append(gm)
    vc = bpy.data.materials.new("VC"); vc.use_nodes = True
    attr_node = vc.node_tree.nodes.new("ShaderNodeVertexColor"); attr_node.layer_name = "Col"
    vc.node_tree.links.new(attr_node.outputs["Color"], vc.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    for o in done: o.data.materials.append(vc)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 40; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (3.0, -9.5, 4.5); co.rotation_euler = (Vector((3.0, -1.8, 0.2)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 1600; sc.render.resolution_y = 900
    sc.render.filepath = os.path.join(OUT, "cultivos_render.png"); bpy.ops.render.render(write_still=True)
print("CULTIVOS_LISTOS")
