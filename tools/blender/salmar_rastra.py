# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la rastra del buey (paso 10·3b; panel 3 de docs/referencias/fase10/logistica_1_bueyes.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_rastra.py -- <carpeta_salida> [render]
#        (el juego la lee de assets/props/rastra.glb)
#
#  Contrato con el juego (OxenView): el origen en el suelo, en el medio del frente (de donde salen las
#  sogas al yugo, que dibuja el juego); la rastra va hacia atrás (+Y de Blender = −Z de Godot) y su
#  frente mira a −Y (+Z de Godot, hacia el buey). Mallas por nombre: "Rastra" (los patines y la
#  plataforma) y las cargas "Carga_madera" (los troncos atados) y "Carga_piedra" (las piedras), que el
#  juego prende según lo que lleva.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {"Madera": (0.52, 0.33, 0.18), "Madera_Osc": (0.33, 0.21, 0.11), "Soga": (0.62, 0.50, 0.32),
    "Tronco": (0.45, 0.30, 0.17), "Corte": (0.80, 0.64, 0.42), "Piedra": (0.62, 0.62, 0.66), "Piedra_Osc": (0.47, 0.47, 0.52)}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.88
    MATS[n] = m; return m

def act(): return bpy.context.active_object
def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat)); return o
def cyl(r, h, loc, mat, rot=(0, 0, 0), verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat)); return o

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    j = act(); j.name = name; j.data.name = name
    bpy.ops.object.shade_flat()
    return j

L, W = 1.9, 1.0   # largo y ancho de la plataforma; empieza 0,2 atrás del frente
def sledge():
    p = []
    for sx in (-1, 1):   # los patines, con la punta levantada adelante
        p.append(box((0.1, L, 0.08), (sx * W * 0.42, 0.2 + L / 2, 0.05), "Madera_Osc"))
        p.append(box((0.1, 0.32, 0.08), (sx * W * 0.42, 0.06, 0.13), "Madera_Osc", rot=(math.radians(-32), 0, 0)))
    for k in range(7):   # las tablas de la plataforma, de costado
        p.append(box((W, 0.24, 0.05), (0, 0.32 + k * 0.27, 0.12), "Madera" if k % 2 else "Madera_Osc"))
    for sx in (-1, 1):   # las estacas de los costados (sujetan la carga)
        for y in (0.4, 1.35, 1.95):
            p.append(box((0.06, 0.06, 0.42), (sx * W * 0.47, y, 0.33), "Madera_Osc"))
    p.append(box((W * 0.9, 0.08, 0.08), (0, 0.18, 0.2), "Madera"))   # el travesaño de adelante, donde se atan las sogas
    join(p, "Rastra")

def loads():
    rnd = random.Random(5)
    z0 = 0.15
    logs = []
    rows = [(-0.3, 0.0), (0.0, 0.0), (0.3, 0.0), (-0.15, 0.25), (0.15, 0.25), (0.0, 0.48)]   # seis, en pirámide
    for (x, z) in rows:
        logs.append(cyl(0.13, L + 0.2, (x, 0.2 + L / 2, z0 + 0.13 + z), "Tronco", rot=(math.radians(90), 0, 0)))
        for e in (-1, 1): logs.append(cyl(0.12, 0.01, (x, 0.2 + L / 2 + e * (L + 0.2) / 2, z0 + 0.13 + z), "Corte", rot=(math.radians(90), 0, 0)))
    for y in (0.6, 1.5):   # las sogas que los atan
        bpy.ops.mesh.primitive_torus_add(major_radius=0.42, minor_radius=0.02, location=(0, y, z0 + 0.36), rotation=(math.radians(90), 0, 0))
        o = act(); o.scale = (1.0, 1.0, 0.9); o.data.materials.append(M("Soga")); logs.append(o)
    join(logs, "Carga_madera")
    stones = []
    for k in range(7):
        x = rnd.uniform(-0.32, 0.32); y = rnd.uniform(0.5, 1.8); s = rnd.uniform(0.16, 0.24)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=s, location=(x, y, z0 + s * 0.8 + (0.18 if k > 4 else 0)))
        o = act(); o.scale = (1.0, 0.9, 0.75); o.rotation_euler = (rnd.random(), rnd.random(), rnd.random())
        o.data.materials.append(M("Piedra" if k % 2 == 0 else "Piedra_Osc")); stones.append(o)
    join(stones, "Carga_piedra")

def render():
    sc = bpy.context.scene
    src = [o for o in sc.objects if o.type == "MESH"]
    for i, keep in enumerate(["Carga_madera", "Carga_piedra"]):
        for o in src:
            if o.name.startswith("Carga_") and o.name != keep: continue
            c = o.copy(); c.data = o.data; sc.collection.objects.link(c); c.location.x += i * 1.6 - 0.8
    for o in src: o.hide_render = True
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 0))
    g = act(); gm = bpy.data.materials.new("Suelo"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.6, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 45; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (2.8, -3.0, 2.6); co.rotation_euler = (Vector((0, 1.0, 0.3)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 1200; sc.render.resolution_y = 700
    sc.render.filepath = os.path.join(OUT, "rastra_render.png"); bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sledge(); loads()
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "rastra.glb"), export_format="GLB", export_yup=True)
print("RASTRA triangulos", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"))
if RENDER: render()
print("RASTRA_LISTA")
