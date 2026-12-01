# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · tocados medievales del aldeano (pelo, cofia, capucha, fieltro)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeano_tocados.py -- <carpeta_salida>
#
#  El aldeano (villager_salmar.glb) trae un gorro de lana pegado a la malla
#  ("Material.001"): con él todos parecían iguales y fuera de época. Este script
#  modela lo que un campesino de Valdoria llevaba en la cabeza, para colgarlo del
#  hueso mixamorigHead con BoneAttachment3D (VillagerOutfit.gd), como el sombrero
#  de paja y el capacete de aldeano_accesorios.py.
#
#  Medido en Godot sobre el rig en Idle_3 (espacio LOCAL del hueso de la cabeza,
#  unidades del modelo, antes de la escala del aldeano):
#   - la cara mira a +Z del hueso y arriba es +Y (en Blender, exportando Y-up:
#     la cara mira a −Y y arriba es +Z);
#   - el gorro de lana ocupa x ±0,175, alto 0,09 a 0,345, de −0,15 (nuca) a +0,225
#     (frente); la piel de la cabeza llega hasta 0,195: DEBAJO DEL GORRO NO HAY
#     CRÁNEO, así que todo tocado tiene que tapar esa zona;
#   - cuello a −0,125 de alto, hombros (LeftArm) a x ±0,255, alto −0,2, atrás −0,14.
#  El cráneo se aproxima con un elipsoide: centro (0, −0,0375, 0,17) en Blender,
#  radios (0,182; 0,19; 0,18).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"

HC = Vector((0.0, -0.0375, 0.17))     # centro del cráneo (Blender)
HR = Vector((0.182, 0.19, 0.18))      # radios x, y (frente-nuca), z

# Colores neutros: VillagerOutfit tiñe cada tocado en el juego (pelo, tela, fieltro).
PALETTE = {"Pelo": (0.30, 0.19, 0.10), "Cofia": (0.84, 0.81, 0.73),
           "Capucha": (0.38, 0.27, 0.18), "Fieltro": (0.30, 0.24, 0.18)}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.95
    MATS[n] = m; return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def ob():
    return bpy.context.active_object

def skull_shell(scale, mat, keep):
    """Un elipsoide del cráneo agrandado `scale`; `keep(x, f, z)` decide qué vértices
    quedan: f = cuánto mira al frente (1 frente, 0 costado, −1 nuca), z relativo al
    centro del cráneo."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=18, radius=1.0, location=(0, 0, 0))
    o = ob()
    for v in o.data.vertices:
        v.co = Vector((v.co.x * HR.x * scale, v.co.y * HR.y * scale, v.co.z * HR.z * scale))
    gone = []
    for v in o.data.vertices:
        f = -v.co.y / (HR.y * scale)
        if not keep(v.co.x, f, v.co.z): gone.append(v.index)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
    for i in gone: o.data.vertices[i].select = True
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.delete(type="VERT"); bpy.ops.object.mode_set(mode="OBJECT")
    o.location = HC
    o.data.materials.append(M(mat))
    return o

def solid(o, t):
    s = o.modifiers.new("S", "SOLIDIFY"); s.thickness = t; s.offset = 1.0

def jag_bottom(o, amp, seed):
    """El borde de abajo del pelo, desparejo (tijera, no torno)."""
    rnd = random.Random(seed)
    zs = [v.co.z for v in o.data.vertices]
    zmin = min(zs)
    for v in o.data.vertices:
        if v.co.z < zmin + 0.03:
            v.co.z -= rnd.uniform(0.0, amp)

def pelo():
    # Corte de tazón: flequillo sobre la frente, por encima de las orejas, a la nuca.
    def keep(x, f, z):
        cut = -0.07 + 0.075 * f if f >= 0.0 else -0.07 + 0.085 * f
        return z >= cut
    o = skull_shell(1.045, "Pelo", keep)
    jag_bottom(o, 0.018, 7)
    solid(o, 0.014)

def cofia():
    # Cofia de lino ceñida: tapa la coronilla, la nuca y las orejas; deja la cara.
    def keep(x, f, z):
        if z < -0.2: return False
        if f > 0.3 and z < 0.0: return False       # la cara
        return True
    o = skull_shell(1.06, "Cofia", keep)
    solid(o, 0.01)
    # Cintas bajo el mentón: dos tiras finas desde las sienes.
    for side in (-1, 1):
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.009, depth=0.2,
            location=(side * 0.13, HC.y - 0.07, HC.z - 0.2))
        t = ob(); t.rotation_euler = (0.25, side * -0.55, 0); t.data.materials.append(M("Cofia"))

def capucha():
    # Capucha con esclavina: la capucha holgada con la cara abierta, una capita sobre
    # los hombros y el pico (liripipe) que cae por la espalda.
    def keep(x, f, z):
        if z < -0.12: return False                  # abajo sigue la esclavina
        if f > 0.28 and z < 0.075: return False     # la cara
        return True
    hood = skull_shell(1.17, "Capucha", keep)
    hood.location.z += 0.012
    solid(hood, 0.012)
    # Esclavina: un cono abierto del cuello a los hombros, centrado un poco atrás
    # (el cuello está detrás del hueso de la cabeza).
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.37, radius2=0.2, depth=0.29,
        location=(0, 0.06, -0.11), end_fill_type="NOTHING")
    cape = ob(); cape.scale = (1.0, 0.82, 1.0); cape.data.materials.append(M("Capucha"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=2); bpy.ops.object.mode_set(mode="OBJECT")
    for v in cape.data.vertices:                    # pliegues suaves en el ruedo
        a = math.atan2(v.co.y, v.co.x)
        t = (0.145 - v.co.z) / 0.29
        r = math.hypot(v.co.x, v.co.y) + math.sin(a * 9) * 0.012 * t
        v.co.x, v.co.y = math.cos(a) * r, math.sin(a) * r
    solid(cape, 0.012)
    # Liripipe: un cono largo que sale de la coronilla hacia atrás y cae.
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.07, radius2=0.012, depth=0.36,
        location=(0, HC.y + 0.26, HC.z + 0.02))
    lp = ob(); lp.rotation_euler = (math.radians(-125), 0, 0); lp.data.materials.append(M("Capucha"))

def fieltro():
    # Sombrero de fieltro de copa redonda y ala corta, levantada atrás.
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.30, depth=0.02, location=(0, HC.y, 0.155))
    brim = ob(); brim.data.materials.append(M("Fieltro"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=3); bpy.ops.object.mode_set(mode="OBJECT")
    for v in brim.data.vertices:
        r = math.hypot(v.co.x, v.co.y)
        if r > 0.19:
            back = max(0.0, v.co.y) / 0.30          # atrás (+Y en Blender) se levanta
            v.co.z += back * 0.07 * (r - 0.19) / 0.11 - (r - 0.19) * 0.12
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=12, radius=0.2, location=(0, HC.y, 0.25))
    crown = ob(); crown.scale = (1.0, 1.0, 0.72); crown.data.materials.append(M("Fieltro"))
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.203, depth=0.04, location=(0, HC.y, 0.18))
    ob().data.materials.append(M("Fieltro"))

BUDGET = {"pelo": 700, "cofia": 600, "capucha": 1100, "sombrero_fieltro": 700}

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    acc = ob(); acc.name = name
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    tris = sum(len(p.vertices) - 2 for p in acc.data.polygons)
    budget = BUDGET[name]
    if tris > budget:
        d = acc.modifiers.new("Dec", "DECIMATE"); d.ratio = budget / tris
        bpy.ops.object.modifier_apply(modifier="Dec")
        tris = sum(len(p.vertices) - 2 for p in acc.data.polygons)
    print("TOCADO", name, "triangulos", tris)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

for name, fn in (("pelo", pelo), ("cofia", cofia), ("capucha", capucha), ("sombrero_fieltro", fieltro)):
    reset(); fn(); finalize(name)
print("TOCADOS_LISTO")
