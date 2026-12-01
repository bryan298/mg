# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · accesorios del aldeano (sombrero de paja, capacete, falda)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeano_accesorios.py -- <carpeta_salida> [render]
#
#  Se cuelgan de un hueso con BoneAttachment3D (VillagerOutfit.gd), así que se
#  modelan en el espacio LOCAL del hueso, en unidades del modelo (antes de la
#  escala del aldeano). Medido en Godot, pose Idle_3:
#   - mixamorigHead: el gorro de lana va de +0,06 a +0,34 en el eje del hueso,
#     con ~0,18 de radio. Los sombreros son simétricos alrededor de ese eje, el
#     único que se conoce seguro en el rig de Mixamo.
#   - mixamorigHips: la cadera está a 0,77 del suelo; el cinturón tiene ~0,24 de radio.
#  Z de Blender = Y del hueso en Godot (exportación Y-up).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {  # sRGB
    "Paja_Sombrero": (0.80, 0.66, 0.38), "Cinta": (0.30, 0.16, 0.10),
    "Hierro_Casco": (0.46, 0.46, 0.47), "Remache": (0.30, 0.28, 0.26),
    "Falda": (0.55, 0.45, 0.32),
}
METAL = {"Hierro_Casco": 0.75, "Remache": 0.6}

MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.45 if n in METAL else 0.9
    b.inputs["Metallic"].default_value = METAL.get(n, 0.0)
    MATS[n] = m; return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def ob():
    return bpy.context.active_object

def wavy(o, amp, freq, axis_r=True):
    """Ondula el borde: el ala de paja no es un disco perfecto."""
    for v in o.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        r = math.hypot(v.co.x, v.co.y)
        if r > 0.25:
            v.co.z += math.sin(a * freq) * amp * (r - 0.25) / 0.2 - (r - 0.25) * 0.18

def straw_hat():
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.43, depth=0.022, location=(0, 0, 0.13))
    brim = ob(); brim.data.materials.append(M("Paja_Sombrero"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=3); bpy.ops.object.mode_set(mode="OBJECT")
    wavy(brim, 0.018, 5)
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.205, radius2=0.165, depth=0.2, location=(0, 0, 0.235))
    ob().data.materials.append(M("Paja_Sombrero"))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=8, radius=0.165, location=(0, 0, 0.335))
    top = ob(); top.scale = (1, 1, 0.28); top.data.materials.append(M("Paja_Sombrero"))
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.207, depth=0.045, location=(0, 0, 0.165))
    ob().data.materials.append(M("Cinta"))

def kettle_helmet():
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.215, location=(0, 0, 0.12))
    dome = ob(); dome.scale = (1, 1, 0.95); dome.data.materials.append(M("Hierro_Casco"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
    for v in dome.data.vertices:
        v.select = v.co.z < -0.01
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.delete(type="VERT"); bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.35, radius2=0.215, depth=0.07, location=(0, 0, 0.115))
    ob().data.materials.append(M("Hierro_Casco"))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.23))
    ridge = ob(); ridge.scale = (0.02, 0.44, 0.22); ridge.data.materials.append(M("Hierro_Casco"))
    ridge.modifiers.new("B", "BEVEL").width = 0.008
    # recortar la cresta a la forma de la cúpula: queda una nervadura de frente a nuca
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.228, location=(0, 0, 0.12))
    cutter = ob(); cutter.scale = (1, 1, 0.95)
    bo = ridge.modifiers.new("I", "BOOLEAN"); bo.operation = "INTERSECT"; bo.object = cutter
    bpy.context.view_layer.objects.active = ridge
    for m in list(ridge.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    for k in range(8):
        a = k * math.pi / 4
        bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, radius=0.014, location=(math.cos(a) * 0.212, math.sin(a) * 0.212, 0.15))
        ob().data.materials.append(M("Remache"))

def skirt():
    """Falda con pliegues, de la cintura al tobillo (se tiñe por aldeana en el juego)."""
    n = 32
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=0.37, radius2=0.25, depth=0.76, location=(0, 0, -0.31), end_fill_type="NOTHING")
    s = ob(); s.data.materials.append(M("Falda"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=4); bpy.ops.object.mode_set(mode="OBJECT")
    for v in s.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        t = (0.07 - v.co.z) / 0.76            # 0 en la cintura, 1 en el ruedo
        fold = math.sin(a * 12) * 0.022 * t   # los pliegues se abren hacia abajo
        r = math.hypot(v.co.x, v.co.y) + fold
        v.co.x, v.co.y = math.cos(a) * r, math.sin(a) * r
    sol = s.modifiers.new("Sol", "SOLIDIFY"); sol.thickness = 0.012
    bpy.ops.object.modifier_apply(modifier="Sol")

BUDGET = {"sombrero_paja": 600, "capacete": 600, "falda": 800}

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    acc = ob(); acc.name = name
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    tris = sum(len(p.vertices) - 2 for p in acc.data.polygons)
    budget = BUDGET[name]          # se ven a 20–60 m: no vale la pena más
    if tris > budget:
        d = acc.modifiers.new("Dec", "DECIMATE"); d.ratio = budget / tris
        bpy.ops.object.modifier_apply(modifier="Dec")
        tris = sum(len(p.vertices) - 2 for p in acc.data.polygons)
    print("ACCESORIO", name, "triangulos", tris)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

for name, fn in (("sombrero_paja", straw_hat), ("capacete", kettle_helmet), ("falda", skirt)):
    reset(); fn(); finalize(name)
print("ACCESORIOS_LISTO")
