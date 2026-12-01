# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · aldeano liviano
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeano_optimizar.py -- <entrada.glb> <salida.glb> [triangulos]
#
#  medieval_villager.glb traía:
#   - la malla con 120.000 triángulos (360.000 vértices sin soldar);
#   - una COPIA entera de esa malla en un segundo esqueleto escalado al 1 %
#     (invisible, pero se dibujaba en cada aldeano);
#   - dos icoesferas sueltas y un trozo blanco con el material __DEFAULT.
#  Con 50 aldeanos eran ~12 millones de triángulos con esqueleto por cuadro.
#
#  Este script deja una sola malla soldada y reducida (por defecto 9.000
#  triángulos) con sus grupos de vértices, el esqueleto original y las siete
#  animaciones con los mismos nombres (VillagerVisual los usa tal cual).
#  Los materiales conservan su nombre: el juego tiñe "tunica", "pantalon",
#  "Cinturon" y "Material.001" (el gorro) por oficio, y oculta "barba" en las mujeres.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, sys

args = sys.argv[sys.argv.index("--") + 1:]
SRC, DST = args[0], args[1]
TARGET = int(args[2]) if len(args) > 2 else 9000

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

# 1. Fuera la basura: segundo esqueleto con su copia, icoesferas.
# (La lista se arma ANTES de borrar: al quitar Armature.001 su copia queda sin padre.)
junk = [o for o in bpy.context.scene.objects
        if o.name.startswith("Icosphere") or o.name == "Armature.001" or (o.parent and o.parent.name == "Armature.001")]
for o in junk:
    bpy.data.objects.remove(o, do_unlink=True)

body = bpy.data.objects["model.001"]
bpy.context.view_layer.objects.active = body
for o in bpy.context.scene.objects: o.select_set(o == body)

# 2. Fuera las caras del material __DEFAULT (el trozo blanco).
bpy.ops.object.mode_set(mode="EDIT")
bm = bmesh.from_edit_mesh(body.data)
idx = [i for i, m in enumerate(body.data.materials) if m and m.name == "__DEFAULT"]
if idx:
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in idx], context="FACES")
# 3. Soldar: los vértices partidos impiden que la reducción colapse aristas.
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
bmesh.update_edit_mesh(body.data)
bpy.ops.object.mode_set(mode="OBJECT")
if idx:
    body.data.materials.pop(index=idx[0])

tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
print("ALDEANO soldado", tris, "triangulos", len(body.data.vertices), "vertices")

# 4. Reducir conservando los grupos de vértices (el skinning) y los bordes de material.
dec = body.modifiers.new("Dec", "DECIMATE")
dec.decimate_type = "COLLAPSE"
dec.ratio = min(1.0, TARGET / max(tris, 1))
dec.use_collapse_triangulate = True
# El modificador Armature va después: la reducción se aplica a la pose de reposo.
for m in list(body.modifiers):
    if m.type == "ARMATURE":
        body.modifiers.move(body.modifiers.find(m.name), len(body.modifiers) - 1)
bpy.ops.object.modifier_apply(modifier="Dec")
bpy.ops.object.shade_smooth_by_angle(angle=0.9)

tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
print("ALDEANO final", tris, "triangulos", len(body.data.vertices), "vertices", [m.name for m in body.data.materials])

# 5. Exportar con todas las acciones (Idle_3, Walking_4, Run_5, Take_2, Building_6, Dead_1, shot_arrow).
keep = {"Armature", "model.001"}
for o in bpy.context.scene.objects:
    o.select_set(o.name in keep or (o.parent and o.parent.name == "Armature" and o.type == "EMPTY"))
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", export_yup=True, use_selection=True,
                          export_animations=True, export_animation_mode="ACTIONS",
                          export_skins=True, export_apply=False)
print("ALDEANO_LISTO", DST)
