# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · armas "de bloques" para la milicia (estilo de docs/referencias/)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_armas.py -- <carpeta_salida> [render]
#
#  Cuelgan del hueso de la mano (BoneAttachment3D) igual que el hacha del leñador
#  (VillagerVisual.attach_axe): el puño en el origen y el arma hacia +Y de Blender,
#  que exportando Y-up es −Z de Godot, el lado al que apunta un mango agarrado en
#  este rig. Unidades del rig (antes de la escala 0,88 del aldeano).
#  El escudo trae el blasón en su propio material ("blason") para pintarlo del color
#  del bando en el juego.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
RENDER = "render" in args[1:]

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, metal=0.0, rough=0.8, emit=0.0):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in rgb], 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in rgb], 1)
        b.inputs["Emission Strength"].default_value = emit
    return m

PARTS = []
def box(center, size, m, bevel=0.006, taper=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    o = bpy.context.active_object; o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if taper:   # angosta el extremo de +Y (la punta)
        for v in o.data.vertices:
            if v.co.y > 0: v.co.x *= taper; v.co.z *= taper
    if bevel:
        bv = o.modifiers.new("B", "BEVEL"); bv.width = bevel; bv.segments = 1; bv.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier="B")
    for p in o.data.polygons: p.use_smooth = False
    o.data.materials.append(m)
    PARTS.append(o)
    return o

def point(base_y, length, w, d, m):
    """Punta piramidal hacia +Y."""
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=w, radius2=0.0, depth=length,
                                    location=(0, base_y + length / 2, 0), rotation=(-math.pi / 2, 0, math.pi / 4))
    o = bpy.context.active_object
    o.scale = (1, 1, 1)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    for v in o.data.vertices: v.co.z *= d / w
    for p in o.data.polygons: p.use_smooth = False
    o.data.materials.append(m); PARTS.append(o)

WOOD, DARK, LEATHER = (0.5, 0.34, 0.2), (0.32, 0.22, 0.13), (0.36, 0.22, 0.12)
STEEL, IRON = (0.72, 0.74, 0.78), (0.42, 0.42, 0.44)

def lanza():
    box((0, 0.4, 0), (0.04, 1.9, 0.04), mat("madera", WOOD), 0.005)
    box((0, 1.37, 0), (0.05, 0.05, 0.05), mat("hierro", IRON, 0.6, 0.5), 0.004)
    box((0, 1.47, 0), (0.07, 0.16, 0.02), mat("acero", STEEL, 0.8, 0.35), 0.004, taper=0.7)
    point(1.55, 0.14, 0.05, 0.015, mat("acero", STEEL, 0.8, 0.35))

def espada(sal=False):
    blade = mat("sal", (0.62, 0.9, 1.0), 0.2, 0.3, 2.2) if sal else mat("acero", STEEL, 0.8, 0.35)
    box((0, -0.05, 0), (0.035, 0.16, 0.035), mat("cuero", LEATHER), 0.004)        # puño
    box((0, -0.15, 0), (0.06, 0.05, 0.06), mat("hierro", IRON, 0.6, 0.5), 0.006)    # pomo
    box((0, 0.05, 0), (0.24, 0.035, 0.05), mat("hierro", IRON, 0.6, 0.5), 0.005)    # guarda
    box((0, 0.43, 0), (0.07, 0.72, 0.018), blade, 0.003)                            # hoja
    point(0.79, 0.12, 0.035, 0.009, blade)
    if sal:
        box((0, 0.43, 0), (0.015, 0.66, 0.022), mat("sal_veta", (0.92, 1.0, 1.0), 0.0, 0.2, 4.0), 0.0)

def garrote():
    box((0, 0.05, 0), (0.05, 0.3, 0.05), mat("madera", WOOD), 0.005)
    box((0, 0.42, 0), (0.1, 0.5, 0.1), mat("madera", WOOD), 0.012, taper=1.25)
    for k in range(3):
        box((0.06 * (1 if k % 2 else -1), 0.35 + k * 0.13, 0.03), (0.03, 0.03, 0.03), mat("hierro", IRON, 0.6, 0.5), 0.003)

def escudo():
    # Escudo de lágrima (heater) de tablas, con borde de hierro y el blasón en el
    # medio; el plano mira a +X de la mano (la normal de la palma).
    wood = mat("madera", WOOD)
    for k in range(4):
        box((0.0, 0.0, -0.21 + k * 0.14), (0.03, 0.62, 0.135), wood, 0.004)
    box((0.02, 0.0, 0.0), (0.012, 0.36, 0.32), mat("blason", (0.25, 0.34, 0.5)), 0.003)
    box((0.02, 0.0, 0.0), (0.016, 0.09, 0.09), mat("hierro", IRON, 0.6, 0.5), 0.004)   # umbo
    for (y, z, sy, sz) in ((0.31, 0, 0.03, 0.58), (-0.31, 0, 0.03, 0.4), (0, 0.29, 0.6, 0.03), (0, -0.29, 0.6, 0.03)):
        box((0.0, y, z), (0.04, sy, sz), mat("hierro", IRON, 0.6, 0.5), 0.004)
    point(-0.33, 0.16, 0.16, 0.02, wood)            # la punta de abajo
    for o in PARTS[-1:]:
        o.rotation_euler = (0, 0, math.pi); bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(rotation=True)

def export(name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in PARTS: o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    o = bpy.context.active_object; o.name = name
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True)
    print("ARMA", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangulos ->", path)
    return o

ALL = (("lanza", lanza), ("espada", espada), ("espada_sal", lambda: espada(True)), ("garrote", garrote), ("escudo", escudo))
shown = []
for name, fn in ALL:
    reset(); PARTS.clear(); fn(); export(name)
print("ARMAS_LISTO")
