# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el cuerpo en su mortaja (paso 11.5·4a; docs/referencias/fase11/vida_7_cementerio.jpg, panel 4)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_mortaja.py -- <carpeta_salida> [render]
#        (el juego la lee de assets/props/mortaja.glb)
#
#  Contrato con el juego (BodiesView): el origen en el suelo, en el medio del cuerpo; la cabeza hacia
#  +Y de Blender (−Z de Godot). Mide 1,75 m: el juego la achica para un chico (Person.age_scale). Una
#  sola malla, "Mortaja": el lino crema con los pliegues y las tres ataduras de soga.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {"Lino": (0.90, 0.86, 0.76), "Lino_Sombra": (0.78, 0.73, 0.62), "Soga": (0.55, 0.43, 0.27)}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.92
    MATS[n] = m; return m

def act(): return bpy.context.active_object

L = 1.75
# Las secciones a lo largo del cuerpo (desde los pies, en −Y): (y, medio ancho, alto total). Facetado: 8 lados.
SECTIONS = [(-L / 2, 0.06, 0.12), (-L / 2 + 0.08, 0.11, 0.18), (-0.55, 0.12, 0.19), (-0.25, 0.16, 0.22),
            (0.05, 0.20, 0.26), (0.35, 0.23, 0.28), (0.50, 0.21, 0.25), (0.58, 0.10, 0.17), (0.66, 0.11, 0.21),
            (0.78, 0.12, 0.23), (L / 2 - 0.02, 0.08, 0.17), (L / 2, 0.04, 0.10)]
FLAT = 0.3   # lo que se aplana abajo: apoya en el suelo
SIDES = 8

def loft():
    verts, faces = [], []
    for (y, w, h) in SECTIONS:
        for k in range(SIDES):
            a = math.tau * k / SIDES + math.pi / SIDES
            # el óvalo achatado abajo: va de 0 (el suelo) a h
            z = h * (max(math.sin(a), -FLAT) + FLAT) / (1.0 + FLAT)
            verts.append((math.cos(a) * w, y, z))
    n = len(SECTIONS)
    for i in range(n - 1):
        for k in range(SIDES):
            a, b = i * SIDES + k, i * SIDES + (k + 1) % SIDES
            faces.append((a, b, b + SIDES, a + SIDES))
    faces.append(tuple(range(SIDES))[::-1])
    faces.append(tuple((n - 1) * SIDES + k for k in range(SIDES)))
    me = bpy.data.meshes.new("Mortaja"); me.from_pydata(verts, [], faces); me.update()
    ob = bpy.data.objects.new("Mortaja", me); bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(M("Lino"))
    return ob

def band(y, w, h):
    """Una atadura de soga, ceñida a la sección del cuerpo en `y` (medio ancho `w`, alto `h`)."""
    lo = 0.0
    hi = h
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.02, major_segments=12, minor_segments=4, location=(0, y, (lo + hi) / 2), rotation=(math.radians(90), 0, 0))
    o = act(); o.scale = (w + 0.01, (hi - lo) / 2 + 0.01, 1.0); o.data.materials.append(M("Soga"))
    return o

def build():
    parts = [loft()]
    for (y, w, h) in ((0.58, 0.10, 0.17), (0.02, 0.20, 0.26), (-0.62, 0.12, 0.19)):   # el cuello, la cintura y los tobillos
        parts.append(band(y, w, h))
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    j = act(); j.name = "Mortaja"; j.data.name = "Mortaja"
    bpy.ops.object.shade_flat()
    return j

def render():
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 0))
    g = act(); gm = bpy.data.materials.new("Suelo"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.6, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 50; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (1.8, -1.9, 1.5); co.rotation_euler = (Vector((0, 0.0, 0.15)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 1000; sc.render.resolution_y = 650
    sc.render.filepath = os.path.join(OUT, "mortaja_render.png"); bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
body = build()
bpy.ops.object.select_all(action="DESELECT"); body.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "mortaja.glb"), export_format="GLB", export_yup=True, use_selection=True)
print("MORTAJA triangulos", sum(len(p.vertices) - 2 for p in body.data.polygons))
if RENDER: render()
print("MORTAJA_LISTA")
