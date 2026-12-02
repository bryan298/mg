# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · sombreros de oficio "de bloques" para la cabeza de los aldeanos nuevos
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_sombreros_bloques.py -- <carpeta_salida>
#
#  Cuelgan del hueso mixamorigHead con BoneAttachment3D (VillagerOutfit). Se modelan
#  en el espacio LOCAL de ese hueso, a la medida de la cabeza de bloques de
#  salmar_personaje_bloques.py (×1,18): centro a 0,17 sobre el hueso, ~0,40 de ancho,
#  el pelo llega a ~0,42 de alto y la cara a +0,19 de frente.
#  Ejes: en Godot el hueso tiene arriba +Y y la cara a +Z; exportando Y-up, en
#  Blender eso es arriba +Z y la cara a −Y. Las piezas se definen en (lateral,
#  arriba, frente) y se pasan con `G()`.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, os, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]

def G(x, up, front):          # (lateral, arriba, frente) del hueso → Blender
    return Vector((x, -front, up))

def mat(name, rgb, metal=0.0):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in rgb], 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = 0.45 if metal else 0.9
    return m

PARTS = []
def box(c, size, m, bevel=0.008):
    """c = (lateral, arriba, frente); size = (ancho, alto, fondo)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=G(*c))
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        bv = o.modifiers.new("B", "BEVEL"); bv.width = bevel; bv.segments = 1; bv.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier="B")
    for p in o.data.polygons: p.use_smooth = False
    o.data.materials.append(m)
    PARTS.append(o)

STRAW, BAND = (0.82, 0.68, 0.38), (0.36, 0.2, 0.12)
CLOTH, LINEN, FELT = (0.5, 0.36, 0.24), (0.86, 0.83, 0.75), (0.32, 0.26, 0.2)
STEEL = (0.62, 0.63, 0.66)

def paja():
    s = mat("paja", STRAW)
    box((0, 0.36, -0.01), (0.7, 0.03, 0.68), s, 0.01)          # ala ancha
    box((0, 0.45, -0.01), (0.47, 0.16, 0.47), s, 0.012)        # copa
    box((0, 0.395, -0.01), (0.48, 0.045, 0.48), mat("cinta", BAND), 0.005)

def capucha():
    """Capucha con esclavina. Una caja lisa del alto del pelo más un dedo parecía una
    caja de cartón: ahora queda justa sobre el pelo (arriba a ~0,48) y la silueta se
    escalona hacia arriba y hacia atrás (nuca en dos tramos, coronilla más angosta que
    los lados, un escalón final), así se lee redonda. La esclavina baja en dos
    escalones y el pico (liripipe) cuelga por la espalda."""
    c = mat("capucha", CLOTH)
    for s_ in (-1, 1):
        box((s_ * 0.235, 0.2, -0.04), (0.05, 0.36, 0.38), c, 0.01)      # lados (la cara queda abierta)
        box((s_ * 0.205, 0.39, -0.05), (0.06, 0.07, 0.34), c, 0.008)    # hombro de la coronilla
    box((0, 0.425, -0.05), (0.38, 0.06, 0.38), c, 0.012)       # coronilla
    box((0, 0.465, -0.07), (0.26, 0.035, 0.26), c, 0.01)       # escalón de arriba
    box((0, 0.18, -0.245), (0.46, 0.36, 0.05), c, 0.01)        # nuca
    box((0, 0.39, -0.225), (0.38, 0.08, 0.05), c, 0.008)       # nuca, tramo de arriba
    box((0, 0.395, 0.15), (0.42, 0.05, 0.05), c, 0.006)        # borde de la frente
    box((0, -0.02, -0.03), (0.54, 0.08, 0.46), c, 0.012)       # esclavina, escalón de arriba
    box((0, -0.11, -0.04), (0.7, 0.1, 0.54), c, 0.014)         # esclavina sobre los hombros
    box((0, 0.25, -0.29), (0.1, 0.26, 0.07), c, 0.008)         # pico que cuelga por la espalda
    box((0, 0.09, -0.3), (0.07, 0.1, 0.06), c, 0.006)

def fieltro():
    f = mat("fieltro", FELT)
    box((0, 0.37, -0.01), (0.6, 0.025, 0.58), f, 0.008)
    box((0, 0.46, -0.01), (0.46, 0.15, 0.46), f, 0.012)
    box((0, 0.545, -0.01), (0.34, 0.04, 0.34), f, 0.01)
    box((0, 0.4, -0.01), (0.47, 0.04, 0.47), mat("cinta", BAND), 0.005)

def cofia():
    l = mat("cofia_lino", LINEN)
    box((0, 0.435, -0.02), (0.47, 0.06, 0.45), l, 0.012)
    box((0, 0.24, -0.24), (0.47, 0.38, 0.05), l, 0.01)
    for s_ in (-1, 1):
        box((s_ * 0.238, 0.25, -0.04), (0.05, 0.34, 0.36), l, 0.008)

def capacete():
    st = mat("acero", STEEL, 0.6)
    box((0, 0.37, -0.01), (0.66, 0.03, 0.64), st, 0.01)        # ala
    box((0, 0.45, -0.01), (0.47, 0.15, 0.47), st, 0.014)       # copa
    box((0, 0.535, -0.01), (0.06, 0.03, 0.48), st, 0.006)      # nervadura

for name, fn in (("paja_bloques", paja), ("capucha_bloques", capucha), ("fieltro_bloques", fieltro),
                 ("cofia_bloques", cofia), ("capacete_bloques", capacete)):
    bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); fn()
    bpy.ops.object.select_all(action="DESELECT")
    for o in PARTS: o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True)
    print("SOMBRERO", name, "->", path)
print("SOMBREROS_LISTO")
