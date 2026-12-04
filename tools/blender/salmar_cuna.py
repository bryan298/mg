# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la cuna (paso 11.5·3; panel 2 de docs/referencias/fase11/vida_6_familias.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_cuna.py -- <carpeta_salida> [render]
#        (el juego la lee de assets/props/cuna.glb)
#
#  Contrato con el juego: el origen en el suelo, en el centro; el largo a lo largo de X (la cabecera
#  a +X); mira a +Z de Godot (−Y de Blender) el costado que da al frente. Dos mallas: "Cuna" (la
#  madera: los balancines, los barrotes y las cabeceras) y "Bebe" (el bebé envuelto, con su cara),
#  que el juego prende si hay un bebé en la casa.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {  # sRGB, de la referencia: madera cálida, la manta blanca y la cara
    "Madera": (0.55, 0.34, 0.18), "Madera_Osc": (0.36, 0.22, 0.11), "Manta": (0.93, 0.90, 0.82),
    "Manta_Sombra": (0.80, 0.76, 0.68), "Piel": (0.93, 0.74, 0.58), "Colchon": (0.70, 0.52, 0.36),
}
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

def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    j = act(); j.name = name; j.data.name = name
    return j

def cradle():
    p = []
    L, W, H = 0.9, 0.5, 0.42      # el cajón
    base = 0.16                    # su fondo, sobre los balancines
    # Los balancines: dos arcos bajo las cabeceras (de a tramos)
    for sx in (-1, 1):
        x = sx * (L / 2 - 0.05)
        for k in range(6):
            a0 = math.radians(-60 + k * 20); a1 = math.radians(-60 + (k + 1) * 20)
            r = 0.36
            y0, z0 = math.sin(a0) * r, 0.36 - math.cos(a0) * r
            y1, z1 = math.sin(a1) * r, 0.36 - math.cos(a1) * r
            o = box((0.05, abs(y1 - y0) + 0.02, 0.05), (x, (y0 + y1) / 2, (z0 + z1) / 2 + 0.02), "Madera_Osc")
            o.rotation_euler.x = math.atan2(z1 - z0, y1 - y0)
            p.append(o)
        p.append(box((0.05, 0.05, base), (x, 0, base / 2 + 0.02), "Madera_Osc"))   # el pie que lo une al cajón
    # El fondo y el colchón
    p.append(box((L, W, 0.04), (0, 0, base + 0.02), "Madera"))
    # Las cabeceras: tablas más altas, la de la cabeza con el borde redondeado (escalonado)
    for sx, h in ((1, H + 0.12), (-1, H)):
        x = sx * (L / 2)
        p.append(box((0.05, W + 0.04, h), (x, 0, base + h / 2), "Madera"))
        p.append(box((0.07, W - 0.1, 0.05), (x, 0, base + h + 0.02), "Madera_Osc"))
    # Los costados: la baranda de arriba y los barrotes
    for sy in (-1, 1):
        y = sy * (W / 2)
        p.append(box((L, 0.05, 0.05), (0, y, base + H - 0.02), "Madera_Osc"))
        p.append(box((L, 0.05, 0.05), (0, y, base + 0.06), "Madera"))
        for k in range(7):
            x = -L / 2 + 0.1 + k * (L - 0.2) / 6
            p.append(box((0.03, 0.03, H - 0.08), (x, y, base + H / 2 + 0.02), "Madera"))
    join(p, "Cuna")
    # El bebé envuelto (la manta blanca, como en la referencia) con su carita a la cabecera
    q = []
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.13, location=(-0.04, 0, base + 0.2))
    o = act(); o.scale = (1.6, 0.95, 0.75); o.data.materials.append(M("Manta")); q.append(o)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.09, location=(0.2, 0, base + 0.24))
    o = act(); o.data.materials.append(M("Manta_Sombra")); q.append(o)        # la capucha
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.065, location=(0.23, 0, base + 0.27))
    o = act(); o.scale = (0.6, 1.0, 1.0); o.data.materials.append(M("Piel")); q.append(o)   # la cara
    q.append(box((0.8, 0.44, 0.1), (0.0, 0, base + 0.09), "Colchon"))
    join(q, "Bebe")

def finalize():
    tris = sum(sum(len(pl.vertices) - 2 for pl in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("CUNA triangulos", tris)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cuna.glb"), export_format="GLB", export_yup=True)

def render():
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 0))
    g = act(); gm = bpy.data.materials.new("Suelo"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1)
    g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.6, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 50; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (1.3, -1.8, 1.9); co.rotation_euler = (Vector((0, 0, 0.3)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = -0.2
    except Exception: pass
    sc.render.resolution_x = 900; sc.render.resolution_y = 700
    sc.render.filepath = os.path.join(OUT, "cuna_render.png"); bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
cradle()
finalize()
if RENDER: render()
print("CUNA_LISTA")
