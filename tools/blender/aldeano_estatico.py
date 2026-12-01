# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · aldeanos estáticos para el LOD lejano
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeano_estatico.py -- <entrada_con_rig.glb> <salida.glb> [triangulos]
#
#  VillagerMultiMesh dibuja a los aldeanos lejanos con un MultiMesh: la malla SIN
#  esqueleto. Con la malla del rig sale en su pose de reposo, que en este rig de
#  Mixamo es casi arrodillada (por eso de lejos parecían agachados). Acá se hornea
#  la pose Idle_3 en una malla estática liviana (por defecto 1.500 triángulos), con
#  el origen en los pies y los mismos materiales.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, sys

args = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = args[0], args[1]
TARGET = int(args[2]) if len(args) > 2 else 1500

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
body = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.parent == arm)
act = bpy.data.actions["Idle_3"]
ad = arm.animation_data or arm.animation_data_create()
ad.action = act
if hasattr(ad, "action_slot") and len(getattr(act, "slots", [])) > 0:
    ad.action_slot = act.slots[0]
bpy.context.scene.frame_set(int(act.frame_range[0]))
bpy.context.view_layer.update()

dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), depsgraph=dg)
me.transform(body.matrix_world)
st = bpy.data.objects.new(body.name + "_estatico", me)
bpy.context.scene.collection.objects.link(st)
zmin = min(v.co.z for v in me.vertices)
for v in me.vertices:
    v.co.z -= zmin            # origen en los pies
bpy.ops.object.select_all(action="DESELECT")
st.select_set(True); bpy.context.view_layer.objects.active = st
tris = sum(len(p.vertices) - 2 for p in me.polygons)
d = st.modifiers.new("Dec", "DECIMATE"); d.ratio = min(1.0, TARGET / tris)
bpy.ops.object.modifier_apply(modifier="Dec")
print("ESTATICO", DST, sum(len(p.vertices) - 2 for p in st.data.polygons), "triangulos, alto %.2f" % st.dimensions.z)
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", export_yup=True, use_selection=True)
