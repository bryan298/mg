# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la gente lejana: una caminata en cuadros para el MultiMesh
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeano_lod.py -- <modelo_bloques.glb> <salida.glb> [cuadros]
#
#  VillagerMultiMesh dibuja a la gente que está lejos de la cámara (LOD 2) sin
#  esqueleto. Con una sola malla quieta se veían como estatuas que se deslizan, así
#  que acá se hornean varias poses del mismo modelo de bloques en mallas estáticas:
#    "quieto"                  → Idle_3, primer cuadro;
#    "camina_0" … "camina_N-1" → Walking_4 en N cuadros parejos de un ciclo.
#  El MultiMesh elige la malla de cada uno según se mueva y la hora (una "flipbook").
#  Todas comparten el piso (el de la pose quieta) y el centro, así no saltan al
#  cambiar de cuadro. Los modelos de bloques no se deciman: ya son livianos.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, sys

args = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = args[0], args[1]
FRAMES = int(args[2]) if len(args) > 2 else 6

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
body = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.parent == arm)
ad = arm.animation_data or arm.animation_data_create()

def pose(action_name, frame):
    act = bpy.data.actions[action_name]
    ad.action = act
    if hasattr(ad, "action_slot") and len(getattr(act, "slots", [])) > 0:
        ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(int(round(frame)))
    bpy.context.view_layer.update()

def bake(name):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), depsgraph=dg)
    me.transform(body.matrix_world)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o

def center_xy(me):
    xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]
    return (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2

poses = []
pose("Idle_3", bpy.data.actions["Idle_3"].frame_range[0])
idle = bake("quieto")
poses.append(idle)
z0 = min(v.co.z for v in idle.data.vertices)
cx0, cy0 = center_xy(idle.data)
walk = bpy.data.actions["Walking_4"]
f0, f1 = walk.frame_range
for k in range(FRAMES):
    pose("Walking_4", f0 + (f1 - f0) * k / FRAMES)
    poses.append(bake("camina_%d" % k))

for o in poses:
    cx, cy = center_xy(o.data)
    for v in o.data.vertices:
        v.co.z -= z0                       # el mismo piso para todas
        if o is not idle:                  # la caminata de Mixamo deriva un poco: se recentra
            v.co.x -= cx - cx0; v.co.y -= cy - cy0

bpy.ops.object.select_all(action="DESELECT")
for o in poses: o.select_set(True)
bpy.context.view_layer.objects.active = poses[0]
tris = sum(len(p.vertices) - 2 for p in idle.data.polygons)
print("LOD", DST, len(poses), "poses de", tris, "triangulos, alto %.2f" % idle.dimensions.z)
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", export_yup=True, use_selection=True)
