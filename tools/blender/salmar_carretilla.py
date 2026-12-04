# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la carretilla (paso 10·2; docs/referencias/fase10/logistica_2_carretilla.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_carretilla.py -- <carpeta_salida> [render]
#        (el juego la lee de assets/props/carretilla.glb)
#
#  Contrato con el juego (BarrowsView / PeopleView):
#   - el ORIGEN está en el EJE DE LA RUEDA: inclinarla (empujarla, apoyarla en la pared) es girar
#     sobre el origen; la rueda toca el suelo a RUEDA_R debajo del origen;
#   - la rueda va adelante (−Y de Blender = +Z de Godot) y las manijas atrás;
#   - parada sobre sus patas, las manijas quedan a ~0,5 m del suelo;
#   - mallas por nombre: "Carretilla" (la caja, el bastidor y las patas), "Rueda" (aparte, con su
#     origen en el eje: el juego la hace girar) y las cargas "Carga_madera", "Carga_piedra",
#     "Carga_sacos" y "Carga_lena" (el juego prende la que lleva).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

RUEDA_R = 0.22
PALETTE = {  # sRGB, de la referencia: madera cálida, el aro de hierro oscuro
    "Madera": (0.55, 0.33, 0.17), "Madera_Osc": (0.36, 0.21, 0.11), "Hierro": (0.22, 0.22, 0.24),
    "Tronco": (0.45, 0.30, 0.17), "Corte": (0.80, 0.64, 0.42), "Piedra": (0.62, 0.62, 0.66), "Piedra_Osc": (0.47, 0.47, 0.52),
    "Saco": (0.78, 0.67, 0.48), "Cuerda": (0.52, 0.42, 0.28), "Lena": (0.72, 0.55, 0.34),
}
METAL = {"Hierro": 0.6}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.55 if n in METAL else 0.88
    b.inputs["Metallic"].default_value = METAL.get(n, 0.0)
    MATS[n] = m; return m

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat)); return o

def cyl(r, h, loc, mat, rot=(0, 0, 0), verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat)); return o

def stick(a, b, r, mat, verts=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    o = cyl(r, d.length, (a + b) / 2, mat, verts=verts)
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return o

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    j = act(); j.name = name; j.data.name = name
    return j

def barrow():
    """La caja abierta adelante arriba, el bastidor de dos varas que sale en manijas, las patas y la rueda."""
    parts = []
    # Las varas: de la rueda (y = 0) hasta las manijas (y = +1.25); suben de la rueda a la caja
    for sx in (-1, 1):
        x = sx * 0.24
        parts.append(stick((x * 0.55, -0.02, 0.0), (x, 0.35, 0.10), 0.03, "Madera_Osc"))
        parts.append(stick((x, 0.35, 0.10), (x * 1.15, 1.25, 0.32), 0.03, "Madera_Osc"))
        parts.append(box((0.05, 0.12, 0.05), (x * 1.15, 1.22, 0.315), "Madera"))   # el puño
        # La pata, bajo la caja, hasta el suelo (z = −RUEDA_R con la carretilla parada)
        parts.append(stick((x, 0.78, 0.20), (x * 1.05, 0.86, -RUEDA_R + 0.01), 0.028, "Madera_Osc"))
    parts.append(box((0.42, 0.05, 0.05), (0, 0.80, 0.07), "Madera_Osc"))   # el travesaño de las patas
    # La caja: el fondo y cuatro lados abiertos hacia arriba (más ancha arriba), con el frente inclinado
    floor_z = 0.16
    parts.append(box((0.46, 0.62, 0.04), (0, 0.55, floor_z), "Madera"))
    for sx in (-1, 1):   # los costados, abiertos hacia afuera
        o = box((0.035, 0.66, 0.26), (sx * 0.275, 0.55, floor_z + 0.13), "Madera")
        o.rotation_euler.y = sx * math.radians(12)
        parts.append(o)
    o = box((0.56, 0.035, 0.26), (0, 0.885, floor_z + 0.13), "Madera"); o.rotation_euler.x = math.radians(-8); parts.append(o)   # atrás
    o = box((0.56, 0.035, 0.30), (0, 0.18, floor_z + 0.12), "Madera"); o.rotation_euler.x = math.radians(38); parts.append(o)    # el frente, inclinado
    for sx in (-1, 1):   # los listones del borde
        o = box((0.05, 0.70, 0.04), (sx * 0.31, 0.55, floor_z + 0.265), "Madera_Osc"); parts.append(o)
    j = join(parts, "Carretilla")
    # La rueda: aparte, con su origen en el eje (el juego la hace girar)
    w = []
    w.append(cyl(RUEDA_R, 0.06, (0, 0, 0), "Hierro", rot=(0, math.radians(90), 0), verts=12))   # el aro
    w.append(cyl(RUEDA_R - 0.03, 0.075, (0, 0, 0), "Madera", rot=(0, math.radians(90), 0), verts=12))
    for k in range(6):   # los rayos
        a = k * math.pi / 3
        w.append(stick((0, 0, 0), (0, math.cos(a) * (RUEDA_R - 0.04), math.sin(a) * (RUEDA_R - 0.04)), 0.016, "Madera_Osc", verts=5))
    w.append(cyl(0.045, 0.1, (0, 0, 0), "Madera_Osc", rot=(0, math.radians(90), 0), verts=8))   # el cubo
    rueda = join(w, "Rueda")
    stick((-0.14, 0, 0), (0.14, 0, 0), 0.015, "Hierro").name = "Eje"
    return floor_z

def loads(floor_z):
    random.seed(4)
    z0 = floor_z + 0.02
    out = {}
    # Troncos: cuatro, a lo largo, de a dos y dos encima
    p = []
    for i, (x, z) in enumerate([(-0.1, 0.09), (0.1, 0.09), (-0.05, 0.24), (0.12, 0.3)]):   # los de arriba asoman sobre el borde
        o = cyl(0.075, 0.68, (x, 0.55, z0 + z), "Tronco", rot=(math.radians(90), 0, 0), verts=8); p.append(o)
        for e in (-1, 1): p.append(cyl(0.068, 0.012, (x, 0.55 + e * 0.345, z0 + z), "Corte", rot=(math.radians(90), 0, 0), verts=8))
    out["Carga_madera"] = p
    # Piedras: cuatro bloques gruesos facetados, apilados
    p = []
    for i, (x, y, z, s) in enumerate([(-0.11, 0.42, 0.08, 0.17), (0.12, 0.45, 0.08, 0.16), (0.0, 0.68, 0.09, 0.18), (0.02, 0.55, 0.26, 0.16)]):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=s, location=(x, y, z0 + z))
        o = act(); o.scale = (1.0, 0.9, 0.72); o.rotation_euler = (random.random(), random.random(), random.random())
        o.data.materials.append(M("Piedra" if i % 2 == 0 else "Piedra_Osc")); p.append(o)
    out["Carga_piedra"] = p
    # Sacos: cuatro, panzones, atados arriba
    p = []
    for i, (x, y) in enumerate([(-0.1, 0.4), (0.11, 0.42), (-0.08, 0.68), (0.12, 0.7)]):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.14, location=(x, y, z0 + 0.13))
        o = act(); o.scale = (1.0, 0.95, 1.15); o.data.materials.append(M("Saco")); p.append(o)
        p.append(cyl(0.035, 0.05, (x, y, z0 + 0.3), "Cuerda", verts=6))
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.045, radius2=0.01, depth=0.07, location=(x, y, z0 + 0.35))
        o = act(); o.data.materials.append(M("Saco")); p.append(o)
    out["Carga_sacos"] = p
    # Leña: astillas partidas, cruzadas en dos capas
    p = []
    for layer in range(4):   # la de arriba asoma sobre el borde
        for k in range(4 - (layer == 3)):
            x = -0.15 + k * 0.1 + (0.05 if layer == 3 else 0.0)
            o = box((0.07, 0.6, 0.06), (x, 0.55, z0 + 0.05 + layer * 0.075), "Lena")
            o.rotation_euler.y = math.radians(45); o.rotation_euler.z = math.radians(random.uniform(-4, 4)); p.append(o)
    out["Carga_lena"] = p
    for name, objs in out.items(): join(objs, name)

def finalize():
    # La rueda adelante en −Y: el bastidor se armó con la rueda en y = 0 y las manijas en +Y. Bien.
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("CARRETILLA triangulos", tris)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "carretilla.glb"), export_format="GLB", export_yup=True)

def render():
    sc = bpy.context.scene
    # Cuatro copias a la vista: vacía de costado, con troncos, con piedras y con sacos (de la referencia)
    src = [o for o in sc.objects if o.type == "MESH"]
    for i, keep in enumerate(["", "Carga_madera", "Carga_piedra", "Carga_sacos", "Carga_lena"]):
        for o in src:
            if o.name.startswith("Carga_") and o.name != keep: continue
            c = o.copy(); c.data = o.data; sc.collection.objects.link(c)
            c.location = Vector((i * 1.1 - 2.2, 0, RUEDA_R)) + o.location
    for o in src: o.hide_render = True
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
    g = act(); gm = bpy.data.materials.new("Suelo"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1)
    g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.6, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 50; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (3.2, -5.6, 3.0); co.rotation_euler = (Vector((0.2, 0.4, 0.25)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = -0.2
    except Exception: pass
    sc.render.resolution_x = 1400; sc.render.resolution_y = 700
    sc.render.filepath = os.path.join(OUT, "carretilla_render.png"); bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
fz = barrow()
loads(fz)
finalize()
if RENDER: render()
print("CARRETILLA_LISTA")
