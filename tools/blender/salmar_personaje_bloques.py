# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · aldeano "de bloques" (estilo de docs/referencias/), sobre el rig actual
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_personaje_bloques.py -- \
#            <villager_salmar.glb> <carpeta_salida> [render]
#
#  El usuario pidió rehacer los personajes en low-poly facetado "de bloques"
#  (cabeza grande y cúbica, cara marcada, barba y pelo en bloques, ropa por
#  piezas). Ese estilo son piezas RÍGIDAS: cada bloque se arma alineado a su
#  hueso del rig Mixamo de villager_salmar.glb, con 100 % de peso a ese hueso,
#  así hereda las siete animaciones sin animar nada a mano.
#
#  Ejes (rig en reposo, de pie): el personaje mira a −Y de Blender, su izquierda
#  es +X y arriba +Z. Para cada hueso se arma un marco: y = a lo largo del hueso,
#  x = el lateral (ortogonalizado), z = x × y (en los huesos que suben, el frente).
#
#  Materiales con los nombres que tiñe VillagerOutfit: tunica, pantalon, Cinturon,
#  piel, barba, pelo, botas; "ojos" no se tiñe.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
RIG, OUT = args[0], args[1]
RENDER = "render" in args[2:]
MUJER = "mujer" in args[2:]        ## la aldeana: sin barba, cofia, vestido largo y delantal
NINO = "nino" in args[2:]          ## niño o niña: cabeza más grande (el juego lo achica por edad)
ANCIANO = "anciano" in args[2:]    ## anciano o anciana: barba larga o chal, y bastón
ARMOR = next((a for a in ("cuero", "cota", "placas") if a in args[2:]), "")   ## armadura (milicia y séquito)
SENOR = "senor" in args[2:]        ## el señor de Salmar (LordMode): corona, túnica púrpura y oro, capa
NAME = ("aldeana" if MUJER else "aldeano") + ("_nino" if NINO else "_anciano" if ANCIANO else "") \
    + ("_" + ARMOR if ARMOR else "") + "_bloques"
if SENOR: NAME = "senor_bloques"

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=RIG)
arm = bpy.data.objects["Armature"]
for o in list(bpy.context.scene.objects):
    if o.type == "MESH":
        bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.materials):
    bpy.data.materials.remove(m)
BONES = {b.name: b for b in arm.data.bones}

def bone(n): return BONES["mixamorig" + n]
def head(n): return arm.matrix_world @ bone(n).head_local
def tail(n): return arm.matrix_world @ bone(n).tail_local

LAT = Vector((1, 0, 0))
FRONT = Vector((0, -1, 0))

# Colores base (sRGB) de las referencias: tierra apagada. En el juego VillagerOutfit
# los cambia por oficio; estos son los del render y del LOD.
PALETTE = {
    "tunica": (0.45, 0.40, 0.33), "pantalon": (0.36, 0.27, 0.20), "Cinturon": (0.30, 0.20, 0.12),
    "piel": (0.86, 0.66, 0.52), "barba": (0.36, 0.23, 0.13), "pelo": (0.36, 0.23, 0.13),
    "botas": (0.30, 0.19, 0.11), "ojos": (0.10, 0.07, 0.06),
    "cofia": (0.86, 0.83, 0.75), "delantal": (0.82, 0.78, 0.68), "boca": (0.62, 0.36, 0.32),
    "chal": (0.36, 0.30, 0.24), "baston": (0.42, 0.30, 0.18),
    "cuero": (0.46, 0.31, 0.18), "malla": (0.52, 0.53, 0.55), "acero": (0.70, 0.72, 0.75),
    "remache": (0.36, 0.34, 0.32), "visera": (0.08, 0.08, 0.09),
    "oro": (0.86, 0.67, 0.22), "capa": (0.45, 0.13, 0.12), "gema": (0.72, 0.1, 0.12),
}
if SENOR:
    # LordMode no tiñe la ropa (no pasa por VillagerOutfit): los colores del señor van
    # en el modelo, los de las referencias (púrpura y oro).
    PALETTE["tunica"] = (0.42, 0.2, 0.47)
    PALETTE["pantalon"] = (0.3, 0.22, 0.16)
MATS = {}
def mat(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.85
    MATS[n] = m; return m

PARTS = []

def frame_of(y_dir, lateral=LAT):
    y = y_dir.normalized()
    x = (lateral - y * lateral.dot(y)).normalized()
    z = x.cross(y)
    return x, y, z

def _finish(o, bone_name, material, bevel):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bevel > 0:
        bv = o.modifiers.new("B", "BEVEL"); bv.width = bevel; bv.segments = 1; bv.limit_method = "NONE"
        bpy.ops.object.modifier_apply(modifier="B")
    for p in o.data.polygons: p.use_smooth = False          # facetado
    o.data.materials.append(mat(material))
    vg = o.vertex_groups.new(name="mixamorig" + bone_name)
    vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    PARTS.append(o)
    return o

def block(name, bone_name, a, b, w, d, material, bevel=0.012, flare=1.0, lateral=LAT, ext=0.025):
    """Bloque de `a` a `b` (mundo), ancho `w` sobre el lateral y fondo `d`. `flare`
    agranda el extremo `b` (el ruedo de la túnica, la bota). `ext` lo alarga un poco
    de cada lado: así las articulaciones se solapan y no se ven huecos al doblar."""
    dirv = (b - a).normalized()
    a = a - dirv * ext; b = b + dirv * ext
    x, y, z = frame_of(b - a, lateral)
    L = (b - a).length
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object; o.name = name
    for v in o.data.vertices:
        f = flare if v.co.y > 0 else 1.0
        v.co = Vector((v.co.x * w * f, v.co.y * L, v.co.z * d * f))
    basis = Matrix((x, y, z)).transposed().to_4x4()
    o.matrix_world = Matrix.Translation((a + b) / 2) @ basis
    return _finish(o, bone_name, material, bevel)

def cube_at(name, bone_name, origin, fr, off, size, material, bevel=0.008):
    """Cubo en el marco `fr` = (x, y, z) del hueso: `off` y `size` en (lateral, a lo
    largo, frente)."""
    x, y, z = fr
    c = origin + x * off[0] + y * off[1] + z * off[2]
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object; o.name = name
    for v in o.data.vertices:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    o.matrix_world = Matrix.Translation(c) @ Matrix((x, y, z)).transposed().to_4x4()
    return _finish(o, bone_name, material, bevel)

# ── Cabeza: grande y cúbica, con la cara marcada ──────────────────────────
H0 = head("Head")
hf = frame_of(tail("Head") - H0)
if hf[2].dot(FRONT) < 0:          # que z sea el frente
    hf = (-hf[0], hf[1], -hf[2])
UP0 = 0.17                         # centro de la cabeza, sobre el hueso
HS = 1.45 if NINO else 1.18        # cabeza grande, como en las referencias; la de los chicos, más
def hcube(name, material, off, size, bevel=0.008):
    return cube_at(name, "Head", H0, hf, (off[0] * HS, UP0 + off[1] * HS, off[2] * HS),
                   (size[0] * HS, size[1] * HS, size[2] * HS), material, bevel * HS)
hcube("cabeza", "piel", (0, 0, 0), (0.34, 0.36, 0.32), 0.02)
F = 0.16                           # el plano de la cara (antes de HS)
for s_ in (-1, 1):
    hcube("ojo", "ojos", (s_ * 0.075, 0.02, F + 0.006), (0.045, 0.035, 0.02), 0.004)
    if MUJER:   # cejas finas
        hcube("ceja", "pelo", (s_ * 0.078, 0.062, F + 0.006), (0.08, 0.016, 0.018), 0.003)
    else:
        hcube("ceja", "pelo", (s_ * 0.078, 0.065, F + 0.01), (0.09, 0.028, 0.03), 0.005)
    hcube("oreja", "piel", (s_ * 0.18, -0.005, 0.0), (0.035, 0.08, 0.06), 0.006)
    hcube("patilla", "pelo", (s_ * 0.176, 0.055, -0.04), (0.04, 0.2, 0.24), 0.008)
hcube("nariz", "piel", (0, -0.03, F + 0.025), (0.06, 0.085, 0.06), 0.008)
if not MUJER:
    if not NINO:
        hcube("bigote", "barba", (0, -0.085, F + 0.018), (0.17, 0.035, 0.035), 0.006)
        hcube("barba", "barba", (0, -0.14, F - 0.02), (0.31, 0.12, 0.08), 0.01)
        hcube("barbilla", "barba", (0, -0.19, F - 0.04), (0.22, 0.07, 0.09), 0.01)
    else:
        hcube("boca", "boca", (0, -0.1, F + 0.002), (0.085, 0.022, 0.012), 0.003)
    if ANCIANO:
        # Barba larga hasta el pecho y la coronilla calva (pelo solo a los lados y atrás).
        hcube("barba_larga", "barba", (0, -0.27, F - 0.05), (0.26, 0.16, 0.08), 0.01)
        hcube("barba_punta", "barba", (0, -0.36, F - 0.06), (0.15, 0.08, 0.07), 0.008)
        hcube("pelo_atras", "pelo", (0, 0.02, -0.168), (0.375, 0.26, 0.055), 0.01)
        hcube("sien_pelo", "pelo", (0, 0.1, -0.12), (0.375, 0.1, 0.1), 0.01)
    else:
        # Pelo con volumen: una capa arriba un poco más ancha que la cabeza, otra encima
        # más chica (el remolino), la nuca, y el flequillo en dos escalones.
        hcube("pelo_arriba", "pelo", (0, 0.175, -0.012), (0.375, 0.08, 0.355), 0.012)
        hcube("pelo_copete", "pelo", (0.02, 0.215, -0.03), (0.30, 0.045, 0.27), 0.01)
        hcube("pelo_atras", "pelo", (0, 0.03, -0.168), (0.375, 0.3, 0.055), 0.01)
        hcube("flequillo", "pelo", (-0.03, 0.135, F - 0.002), (0.30, 0.05, 0.045), 0.008)
        hcube("flequillo2", "pelo", (0.1, 0.115, F - 0.004), (0.12, 0.04, 0.04), 0.006)
elif NINO:
    # La nena: el pelo suelto (sin cofia), con raya y dos trenzas.
    hcube("boca", "boca", (0, -0.1, F + 0.002), (0.085, 0.022, 0.012), 0.003)
    hcube("pelo_arriba", "pelo", (0, 0.175, -0.012), (0.375, 0.08, 0.355), 0.012)
    hcube("pelo_atras", "pelo", (0, -0.02, -0.168), (0.375, 0.36, 0.055), 0.01)
    hcube("flequillo", "pelo", (0, 0.13, F - 0.004), (0.33, 0.05, 0.04), 0.008)
    for s_ in (-1, 1):
        hcube("mecha", "pelo", (s_ * 0.18, 0.02, 0.02), (0.04, 0.24, 0.14), 0.008)
        hcube("trenza", "pelo", (s_ * 0.15, -0.26, -0.12), (0.06, 0.2, 0.06), 0.008)
else:
    hcube("boca", "boca", (0, -0.1, F + 0.002), (0.085, 0.022, 0.012), 0.003)
    # Cofia de lino sobre la coronilla y la nuca; el pelo asoma en la frente, cae a
    # los lados de la cara y por la espalda hasta los hombros.
    hcube("cofia_arriba", "cofia", (0, 0.172, -0.02), (0.39, 0.09, 0.37), 0.014)
    hcube("cofia_atras", "cofia", (0, 0.06, -0.172), (0.39, 0.26, 0.06), 0.012)
    hcube("cofia_borde", "cofia", (0, 0.13, F - 0.03), (0.39, 0.05, 0.05), 0.01)
    hcube("flequillo", "pelo", (0, 0.098, F - 0.004), (0.3, 0.035, 0.035), 0.006)
    for s_ in (-1, 1):
        hcube("mecha", "pelo", (s_ * 0.18, -0.02, 0.03), (0.04, 0.26, 0.12), 0.008)
    hcube("pelo_largo", "pelo", (0, -0.12, -0.17), (0.34, 0.24, 0.05), 0.01)

# ── Cuello y torso ─────────────────────────────────────────────────────────
block("cuello", "Neck", head("Neck"), H0 + (tail("Head") - H0).normalized() * 0.02, 0.15, 0.15, "piel", 0.01)
block("vientre", "Spine", head("Hips"), head("Spine2"), 0.38, 0.26, "tunica", 0.02)
block("pecho", "Spine2", head("Spine2"), head("Neck"), 0.42, 0.28, "tunica", 0.02, flare=1.04)
sp = (head("Spine2") - head("Hips")).normalized()
block("cinturon", "Hips", head("Hips") - sp * 0.03, head("Hips") + sp * 0.05, 0.40, 0.28, "Cinturon", 0.008)
cube_at("hebilla", "Hips", head("Hips"), frame_of(sp) if frame_of(sp)[2].dot(FRONT) > 0 else (-frame_of(sp)[0], frame_of(sp)[1], -frame_of(sp)[2]),
        (0, 0.01, 0.145), (0.06, 0.06, 0.02), "botas", 0.004)
if not MUJER:
    block("faldon", "Hips", head("Hips") - sp * 0.02, head("Hips") - sp * 0.22, 0.42, 0.30, "tunica", 0.015, flare=1.12, ext=0.0)
else:
    # Vestido hasta la pantorrilla, con vuelo: al caminar las piernas quedan adentro.
    block("falda", "Hips", head("Hips") - sp * 0.02, head("Hips") - sp * 0.56, 0.42, 0.31, "tunica", 0.015, flare=1.32, ext=0.0)
    fr_ = frame_of(sp)
    if fr_[2].dot(FRONT) < 0: fr_ = (-fr_[0], fr_[1], -fr_[2])
    cube_at("delantal", "Hips", head("Hips"), fr_, (0, -0.2, 0.19), (0.3, 0.4, 0.03), "delantal", 0.006)
    cube_at("delantal_pecho", "Spine2", head("Spine2"), fr_, (0, 0.06, 0.15), (0.22, 0.16, 0.025), "delantal", 0.005)

# ── Brazos y piernas ───────────────────────────────────────────────────────
for side in ("Left", "Right"):
    a0, a1 = head(side + "Arm"), tail(side + "Arm")
    up = (a1 - a0).normalized()
    block("hombro", side + "Arm", a0 - up * 0.05, a1, 0.15, 0.15, "tunica", 0.015)
    block("antebrazo", side + "ForeArm", head(side + "ForeArm"), tail(side + "ForeArm"), 0.13, 0.13, "tunica", 0.012, flare=1.08)
    h0 = head(side + "Hand"); hd = (tail(side + "Hand") - h0).normalized()
    block("mano", side + "Hand", h0 - hd * 0.01, h0 + hd * 0.12, 0.1, 0.075, "piel", 0.012)
    block("muslo", side + "UpLeg", head(side + "UpLeg"), tail(side + "UpLeg"), 0.16, 0.16, "pantalon", 0.015)
    block("pierna", side + "Leg", head(side + "Leg"), tail(side + "Leg"), 0.14, 0.14, "pantalon", 0.012)
    # Bota: chata sobre el suelo, del talón a la punta, rígida al pie.
    ank, toe = head(side + "Foot"), tail(side + "ToeBase")
    heel = Vector((ank.x, ank.y + 0.05, toe.z))
    tip = Vector((toe.x, toe.y + 0.07, toe.z))
    mid = (heel + tip) / 2
    a_ = Vector((mid.x, heel.y, mid.z + 0.06)); b_ = Vector((mid.x, tip.y, mid.z + 0.06))
    block("bota", side + "Foot", a_, b_, 0.13, 0.12, "botas", 0.012, lateral=LAT, ext=0.0)
    block("cana_bota", side + "Leg", tail(side + "Leg") + (head(side + "Leg") - tail(side + "Leg")).normalized() * 0.12,
          tail(side + "Leg"), 0.155, 0.155, "botas", 0.012)

if ANCIANO:
    # Bastón en la mano derecha, hasta el suelo.
    rh = head("RightHand"); rd = (tail("RightHand") - rh).normalized()
    top = rh + rd * 0.06
    block("baston", "RightHand", top + Vector((0, 0, 0.08)), Vector((top.x, top.y - 0.04, -0.4)), 0.045, 0.045, "baston", 0.006, ext=0.0)
    block("baston_puno", "RightHand", top + Vector((0, 0.06, 0.08)), top + Vector((0, -0.08, 0.08)), 0.05, 0.05, "baston", 0.006, ext=0.0)
    if MUJER:
        # Chal de lana sobre los hombros.
        block("chal", "Spine2", head("Spine2") + (head("Neck") - head("Spine2")) * 0.35, head("Neck") + Vector((0, 0, 0.02)), 0.5, 0.32, "chal", 0.015, ext=0.0)

if SENOR:
    # Túnica larga hasta la rodilla, con ribetes de oro: ruedo, franja del pecho,
    # cuello y puños; manto y capa granate a la espalda; corona de oro con gema.
    block("tunica_larga", "Hips", head("Hips") - sp * 0.02, head("Hips") - sp * 0.42, 0.43, 0.31, "tunica", 0.015, flare=1.18, ext=0.0)
    block("ruedo_oro", "Hips", head("Hips") - sp * 0.40, head("Hips") - sp * 0.44, 0.51, 0.37, "oro", 0.006, ext=0.0)
    frs = frame_of(sp)
    if frs[2].dot(FRONT) < 0: frs = (-frs[0], frs[1], -frs[2])
    cube_at("franja_pecho", "Spine2", head("Spine2"), frs, (0, 0.04, 0.152), (0.09, 0.42, 0.015), "oro", 0.004)
    cube_at("franja_falda", "Hips", head("Hips"), frs, (0, -0.2, 0.172), (0.09, 0.38, 0.015), "oro", 0.004)
    ng = head("Neck")
    block("cuello_oro", "Spine2", ng - (ng - head("Spine2")).normalized() * 0.05, ng + Vector((0, 0, 0.02)), 0.3, 0.3, "oro", 0.008, ext=0.0)
    for side in ("Left", "Right"):
        f0, f1 = head(side + "ForeArm"), tail(side + "ForeArm")
        block("puno_oro", side + "ForeArm", f0.lerp(f1, 0.82), f1, 0.15, 0.15, "oro", 0.006, ext=0.0)
    s2 = head("Spine2")
    block("manto", "Spine2", s2 + (ng - s2) * 0.55, ng + Vector((0, 0, 0.03)), 0.54, 0.36, "capa", 0.015, ext=0.0)
    cube_at("capa_arriba", "Spine2", s2, frs, (0, 0.0, -0.165), (0.48, 0.44, 0.03), "capa", 0.006)
    cube_at("capa_abajo", "Hips", head("Hips"), frs, (0, -0.26, -0.2), (0.5, 0.56, 0.03), "capa", 0.006)
    hcube("corona", "oro", (0, 0.205, -0.01), (0.395, 0.065, 0.375), 0.006)
    for (px, pz) in ((-0.16, 0.17), (0.0, 0.17), (0.16, 0.17), (-0.16, -0.19), (0.16, -0.19), (0.0, -0.19), (-0.18, -0.01), (0.18, -0.01)):
        hcube("punta", "oro", (px, 0.255, pz), (0.055, 0.06, 0.035), 0.005)
    hcube("gema", "gema", (0, 0.205, 0.19), (0.05, 0.035, 0.02), 0.004)

# ── Armaduras (como en Farthest Frontier: cuero, cota de malla, placas) ────
# Piezas apenas más grandes que la ropa, rígidas a los mismos huesos. El tabardo
# va de "tunica": el juego lo tiñe del color del bando (Salmar glasto, rival granate).
def armor_torso(material, grow, skirt_len, flare=1.08):
    block("ar_vientre", "Spine", head("Hips"), head("Spine2"), 0.38 + grow, 0.26 + grow, material, 0.02)
    block("ar_pecho", "Spine2", head("Spine2"), head("Neck"), 0.42 + grow, 0.28 + grow, material, 0.02, flare=1.04)
    if skirt_len > 0:
        block("ar_faldon", "Hips", head("Hips") - sp * 0.0, head("Hips") - sp * skirt_len, 0.43 + grow, 0.31 + grow, material, 0.015, flare=flare, ext=0.0)

def tabard():
    fr = frame_of(sp)
    if fr[2].dot(FRONT) < 0: fr = (-fr[0], fr[1], -fr[2])
    for k, zoff in (("tabardo", 1), ("tabardo_esp", -1)):
        cube_at(k, "Spine2", head("Spine2"), fr, (0, 0.02, zoff * 0.175), (0.26, 0.36, 0.02), "tunica", 0.005)
        cube_at(k + "_bajo", "Hips", head("Hips"), fr, (0, -0.12, zoff * 0.18), (0.26, 0.34, 0.02), "tunica", 0.005)

def limb_armor(part, bone_name, a, b, w, material, bevel=0.012):
    block(part, bone_name, a, b, w, w, material, bevel)

if ARMOR == "cuero":
    armor_torso("cuero", 0.035, 0.24, 1.1)
    block("cinturon2", "Hips", head("Hips") - sp * 0.02, head("Hips") + sp * 0.05, 0.45, 0.33, "Cinturon", 0.008)
    for side in ("Left", "Right"):
        a0 = head(side + "Arm"); up = (tail(side + "Arm") - a0).normalized()
        limb_armor("hombrera", side + "Arm", a0 - up * 0.06, a0 + up * 0.08, 0.2, "cuero", 0.02)
        f0, f1 = head(side + "ForeArm"), tail(side + "ForeArm")
        limb_armor("brazal", side + "ForeArm", f0.lerp(f1, 0.45), f1, 0.15, "cuero")
    # Gorro de cuero acolchado (tapa el pelo o la cofia).
    hcube("gorro_cuero", "cuero", (0, 0.175, -0.012), (0.4, 0.1, 0.38), 0.014)
    hcube("gorro_nuca", "cuero", (0, 0.06, -0.18), (0.4, 0.24, 0.05), 0.012)
    for s_ in (-1, 1):
        hcube("orejera", "cuero", (s_ * 0.19, 0.06, -0.02), (0.035, 0.2, 0.22), 0.008)
elif ARMOR == "cota":
    armor_torso("malla", 0.03, 0.3, 1.12)
    tabard()
    block("cinturon2", "Hips", head("Hips") - sp * 0.02, head("Hips") + sp * 0.05, 0.46, 0.34, "Cinturon", 0.008)
    for side in ("Left", "Right"):
        a0, a1 = head(side + "Arm"), tail(side + "Arm")
        limb_armor("manga_malla", side + "Arm", a0 - (a1 - a0).normalized() * 0.04, a1, 0.17, "malla")
    # Almófar (capucha de malla) y yelmo nasal.
    hcube("almofar_atras", "malla", (0, 0.04, -0.175), (0.4, 0.32, 0.06), 0.01)
    for s_ in (-1, 1):
        hcube("almofar_lado", "malla", (s_ * 0.188, 0.03, 0.0), (0.04, 0.3, 0.34), 0.01)
    hcube("almofar_cuello", "malla", (0, -0.2, -0.02), (0.38, 0.1, 0.32), 0.01)
    hcube("yelmo", "acero", (0, 0.19, -0.01), (0.4, 0.13, 0.38), 0.02)
    hcube("yelmo_punta", "acero", (0, 0.27, -0.01), (0.26, 0.06, 0.24), 0.015)
    hcube("nasal", "acero", (0, 0.07, F + 0.03), (0.045, 0.16, 0.025), 0.005)
elif ARMOR == "placas":
    armor_torso("acero", 0.045, 0.2, 1.12)
    tabard()
    block("cinturon2", "Hips", head("Hips") - sp * 0.02, head("Hips") + sp * 0.05, 0.48, 0.35, "Cinturon", 0.008)
    for side in ("Left", "Right"):
        a0, a1 = head(side + "Arm"), tail(side + "Arm")
        up = (a1 - a0).normalized()
        limb_armor("hombrera", side + "Arm", a0 - up * 0.07, a0 + up * 0.1, 0.23, "acero", 0.02)
        limb_armor("brazal", side + "ForeArm", head(side + "ForeArm"), tail(side + "ForeArm"), 0.155, "acero")
        limb_armor("guantelete", side + "Hand", head(side + "Hand"), head(side + "Hand") + (tail(side + "Hand") - head(side + "Hand")).normalized() * 0.11, 0.12, "acero")
        limb_armor("quijote", side + "UpLeg", head(side + "UpLeg"), tail(side + "UpLeg"), 0.185, "acero")
        limb_armor("greba", side + "Leg", head(side + "Leg"), tail(side + "Leg"), 0.165, "acero")
    # Yelmo cerrado: caja que tapa la cabeza, con la ranura de la visera y remaches.
    # Más alto y más hondo que la cara: tapa la nariz y la barba (asomaban).
    hcube("yelmo_cerrado", "acero", (0, 0.0, 0.02), (0.42, 0.5, 0.44), 0.02)
    hcube("visera", "visera", (0, 0.05, 0.243), (0.3, 0.03, 0.01), 0.003)
    hcube("cresta", "acero", (0, 0.26, 0.0), (0.06, 0.05, 0.4), 0.008)
    for s_ in (-1, 1):
        for k in range(3):
            hcube("respiro", "visera", (s_ * 0.07, -0.06 - k * 0.04, 0.243), (0.02, 0.02, 0.01), 0.002)

# ── Unir, al rig, exportar ─────────────────────────────────────────────────
bpy.ops.object.select_all(action="DESELECT")
for o in PARTS: o.select_set(True)
bpy.context.view_layer.objects.active = PARTS[0]
bpy.ops.object.join()
body = bpy.context.active_object; body.name = NAME
body.data.name = NAME
body.parent = arm
body.matrix_parent_inverse = arm.matrix_world.inverted()
am = body.modifiers.new("Armature", "ARMATURE"); am.object = arm
tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
print("BLOQUES triangulos", tris, "materiales", [m.name for m in body.data.materials])

def set_action(name, frame):
    act = bpy.data.actions[name]
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    if hasattr(ad, "action_slot") and len(getattr(act, "slots", [])) > 0:
        ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()

# ── Animaciones nuevas (además de las 7 del rig) ───────────────────────────
# talar (leñador y minero), cavar (campesino), comer, sentado (descansar), tajo
# (espada y garrote) y estocada (lanza). Se arman sobre la pose de Idle_3: a cada
# hueso se le suma una rotación alrededor de un eje del MUNDO (X = lateral: negativo
# levanta un brazo hacia adelante y positivo inclina el torso hacia adelante; Z =
# girar el torso). Las poses se calculan primero, sin acción asignada, y recién
# después se insertan los keyframes (así la animación no pisa la pose a mano).
from mathutils import Quaternion
AW = arm.matrix_world.to_3x3()
XW, ZW = Vector((1, 0, 0)), Vector((0, 0, 1))

def _depth(b):
    d, p = 0, b.parent
    while p: d, p = d + 1, p.parent
    return d
ORDERED = sorted(arm.pose.bones, key=lambda pb: _depth(pb.bone))

def _base_pose():
    set_action("Idle_3", 1)
    base = {pb.name: (pb.rotation_quaternion.copy(), pb.location.copy()) for pb in arm.pose.bones}
    arm.animation_data.action = None
    return base

def _pose(base, offsets, drop):
    for pb in arm.pose.bones:
        q0, l0 = base[pb.name]
        pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = q0; pb.location = l0
    bpy.context.view_layer.update()
    if drop:
        hp = arm.pose.bones["mixamorigHips"]
        r3 = hp.bone.matrix_local.to_3x3()
        hp.location = base[hp.name][1] + r3.inverted() @ (AW.inverted() @ Vector((0, 0, -drop)))
        bpy.context.view_layer.update()
    for pb in ORDERED:
        for axis, deg in offsets.get(pb.name[len("mixamorig"):], []):
            P3 = pb.matrix.to_3x3().normalized()
            L3 = pb.rotation_quaternion.to_matrix()
            B3 = P3 @ L3.inverted()
            D = B3.inverted() @ Matrix.Rotation(math.radians(deg), 3, (AW.inverted() @ axis).normalized()) @ B3
            pb.rotation_quaternion = (D @ L3).to_quaternion()
            bpy.context.view_layer.update()
    return {pb.name: (pb.rotation_quaternion.copy(), pb.location.copy()) for pb in arm.pose.bones}

def make_action(name, keys, drop=0.0):
    base = BASE
    poses = [(f, _pose(base, offs, drop)) for f, offs in keys]
    act = bpy.data.actions.new(name); act.use_fake_user = True
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    for f, pose in poses:
        for pb in arm.pose.bones:
            q0, l0 = pose[pb.name]
            pb.rotation_quaternion = q0; pb.location = l0
            pb.keyframe_insert("rotation_quaternion", frame=f)
            pb.keyframe_insert("location", frame=f)
    ad.action = None
    print("ANIMACION", name, len(poses), "claves")

BASE = _base_pose()
R = lambda d: [(XW, d)]
make_action("tajo", [
    (0, {}),
    (6, {"RightArm": R(-150), "RightForeArm": R(-35), "Spine": [(ZW, 20)], "Spine2": R(-8)}),
    (10, {"RightArm": R(-45), "RightForeArm": R(-5), "Spine": [(ZW, -22)], "Spine2": R(14)}),
    (14, {"RightArm": R(-30), "Spine": [(ZW, -10)], "Spine2": R(8)}),
    (20, {})])
EST0 = {"RightArm": R(-45), "RightForeArm": R(-60), "LeftArm": R(-40), "LeftForeArm": R(-50)}
make_action("estocada", [
    (0, EST0),
    (6, {"RightArm": R(-40), "RightForeArm": R(-90), "LeftArm": R(-35), "LeftForeArm": R(-70), "Spine": [(ZW, 12)], "Spine2": R(-6)}),
    (9, {"RightArm": R(-80), "RightForeArm": R(-8), "LeftArm": R(-70), "LeftForeArm": R(-15), "Spine": [(ZW, -8)], "Spine2": R(16)}),
    (13, {"RightArm": R(-65), "RightForeArm": R(-30), "LeftArm": R(-55), "LeftForeArm": R(-35), "Spine2": R(8)}),
    (18, EST0)])
TAL0 = {"RightArm": R(-40), "LeftArm": R(-40), "Spine2": R(10)}
make_action("talar", [
    (0, TAL0),
    (8, {"RightArm": R(-130), "LeftArm": R(-130), "RightForeArm": R(-32), "LeftForeArm": R(-32), "Spine2": R(-10)}),
    (13, {"RightArm": R(-45), "LeftArm": R(-45), "Spine2": R(28), "Spine": [(ZW, -12)]}),
    (18, {"RightArm": R(-35), "LeftArm": R(-35), "Spine2": R(20), "Spine": [(ZW, -8)]}),
    (24, TAL0)])
CAV0 = {"RightArm": R(-55), "LeftArm": R(-60), "RightForeArm": R(-30), "LeftForeArm": R(-25), "Spine2": R(15)}
make_action("cavar", [
    (0, CAV0),
    (8, {"RightArm": R(-110), "LeftArm": R(-105), "RightForeArm": R(-20), "LeftForeArm": R(-20)}),
    (13, {"RightArm": R(-35), "LeftArm": R(-40), "RightForeArm": R(-10), "LeftForeArm": R(-10), "Spine2": R(30)}),
    (18, {"RightArm": R(-45), "LeftArm": R(-50), "Spine2": R(25)}),
    (24, CAV0)])
COM0 = {"RightArm": R(-25), "RightForeArm": R(-80)}
COM1 = {"RightArm": R(-35), "RightForeArm": R(-135), "Head": R(6)}
make_action("comer", [(0, COM0), (8, COM1), (16, COM0), (24, COM1), (32, COM0)])
# Pescar (paso 11b): la caña tendida adelante con las dos manos, el cuerpo apenas inclinado, y
# cada tanto un tironcito de la punta (la mano derecha arriba, la izquierda más abajo en el mango)
# (los brazos se levantan hacia adelante sobre X y se cierran hacia el medio sobre Z: las dos manos
# juntas al frente; la derecha, más alta, adelante en el mango)
PES0 = {"RightArm": [(XW, -55), (ZW, 30)], "RightForeArm": R(-38), "LeftArm": [(XW, -42), (ZW, -34)], "LeftForeArm": R(-52),
        "Spine2": R(6), "Head": R(6)}
PES1 = {"RightArm": [(XW, -61), (ZW, 30)], "RightForeArm": R(-34), "LeftArm": [(XW, -46), (ZW, -34)], "LeftForeArm": R(-50),
        "Spine2": R(5), "Head": R(6)}
make_action("pescar", [(0, PES0), (14, PES0), (18, PES1), (22, PES0), (40, PES0)])
# Sacar el pez: un tirón hacia arriba y atrás, y vuelve
make_action("sacar", [(0, PES0),
    (5, {"RightArm": [(XW, -118), (ZW, 22)], "RightForeArm": R(-24), "LeftArm": [(XW, -100), (ZW, -26)], "LeftForeArm": R(-34), "Spine2": R(-10), "Head": R(-6)}),
    (9, {"RightArm": [(XW, -108), (ZW, 24)], "RightForeArm": R(-30), "LeftArm": [(XW, -92), (ZW, -28)], "LeftForeArm": R(-40), "Spine2": R(-6)}),
    (16, PES0)])
# Rastrillar (paso 11d, panel 2 de la referencia de la sal): el rastrillo largo adelante y abajo con
# las dos manos, el cuerpo inclinado; estira los brazos y tira la sal hacia sí, y otra vez
RAS0 = {"RightArm": [(XW, -72), (ZW, 26)], "RightForeArm": R(-18), "LeftArm": [(XW, -58), (ZW, -30)], "LeftForeArm": R(-26),
        "Spine2": R(24), "Spine": [(ZW, 6)], "Head": R(10)}
RAS1 = {"RightArm": [(XW, -28), (ZW, 26)], "RightForeArm": R(-62), "LeftArm": [(XW, -18), (ZW, -30)], "LeftForeArm": R(-66),
        "Spine2": R(10), "Spine": [(ZW, -4)], "Head": R(8)}
make_action("rastrillar", [(0, RAS0), (11, RAS1), (16, RAS1), (26, RAS0)])
# La siembra (parte 3, panel 3, 4 y 6 de docs/referencias/fase11/siembra_4_trabajo.jpg). Arar es
# "cavar" con la azada (panel 2) y trillar es "talar" con el mayal: esas ya estaban.
# Sembrar: la bolsa al hombro izquierdo, la mano izquierda en la correa; la derecha mete la mano en
# la bolsa y tira la semilla al voleo, adelante y hacia afuera
SEM0 = {"RightArm": [(XW, -18), (ZW, 24)], "RightForeArm": R(-48), "LeftArm": [(XW, -20), (ZW, -26)], "LeftForeArm": R(-72),
        "Spine2": R(6), "Head": R(4)}
SEM1 = {"RightArm": [(XW, -78), (ZW, -38)], "RightForeArm": R(-8), "LeftArm": [(XW, -20), (ZW, -26)], "LeftForeArm": R(-72),
        "Spine2": R(2), "Spine": [(ZW, -12)], "Head": R(0)}
make_action("sembrar", [(0, SEM0), (9, SEM1), (13, SEM1), (22, SEM0)])
# Cosechar con la hoz (panel 4): agachado, la izquierda junta un manojo abajo y la derecha pasa la
# hoz a ras del suelo, de afuera hacia adentro
COS0 = {"Spine2": R(30), "Spine": R(10), "Head": R(-12), "LeftArm": [(XW, -62), (ZW, -8)], "LeftForeArm": R(-18),
        "RightArm": [(XW, -50), (ZW, -42)], "RightForeArm": R(-22), "LeftUpLeg": R(-18), "RightUpLeg": R(-18), "LeftLeg": R(24), "RightLeg": R(24)}
COS1 = {"Spine2": R(32), "Spine": [(XW, 10), (ZW, 14)], "Head": R(-12), "LeftArm": [(XW, -58), (ZW, -8)], "LeftForeArm": R(-26),
        "RightArm": [(XW, -60), (ZW, 34)], "RightForeArm": R(-38), "LeftUpLeg": R(-18), "RightUpLeg": R(-18), "LeftLeg": R(24), "RightLeg": R(24)}
make_action("cosechar", [(0, COS0), (7, COS1), (11, COS1), (20, COS0)], drop=0.07)
# Arrancar nabos (panel 6): en cuclillas, las dos manos abajo agarran las hojas y tiran para arriba
ARR0 = {"LeftUpLeg": R(-62), "RightUpLeg": R(-62), "LeftLeg": R(84), "RightLeg": R(84), "Spine2": R(26), "Spine": R(12),
        "LeftArm": [(XW, -58), (ZW, -14)], "RightArm": [(XW, -58), (ZW, 14)], "LeftForeArm": R(-8), "RightForeArm": R(-8), "Head": R(-8)}
ARR1 = {"LeftUpLeg": R(-50), "RightUpLeg": R(-50), "LeftLeg": R(66), "RightLeg": R(66), "Spine2": R(10), "Spine": R(4),
        "LeftArm": [(XW, -80), (ZW, -14)], "RightArm": [(XW, -80), (ZW, 14)], "LeftForeArm": R(-58), "RightForeArm": R(-58), "Head": R(0)}
make_action("arrancar", [(0, ARR0), (8, ARR0), (14, ARR1), (19, ARR1), (28, ARR0)], drop=0.2)
SEN = {"LeftUpLeg": R(-88), "RightUpLeg": R(-88), "LeftLeg": R(85), "RightLeg": R(85), "Spine": R(-4),
       "LeftArm": R(-20), "RightArm": R(-20), "LeftForeArm": R(-40), "RightForeArm": R(-40)}
SEN2 = dict(SEN); SEN2["Spine2"] = R(3)
make_action("sentado", [(0, SEN), (12, SEN2), (24, SEN)], drop=0.38)

if RENDER and "poses" in args[2:]:
    # Hoja de poses de las animaciones nuevas, para mostrarle al usuario.
    pass

if RENDER:
    # Una foto de estudio para mostrarle al usuario antes de llevarlo al juego.
    sc = bpy.context.scene
    try: sc.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception: sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 1000; sc.render.resolution_y = 1000
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.68, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, -0.405))
    floor = bpy.context.active_object
    fm = bpy.data.materials.new("suelo"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.30, 0.26, 1)
    floor.data.materials.append(fm)
    bpy.ops.object.light_add(type="SUN", location=(2, -3, 4)); sun = bpy.context.active_object
    sun.data.energy = 3.2; sun.data.color = (1.0, 0.93, 0.82); sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    bpy.ops.object.camera_add(location=(2.0, -3.4, 1.7)); cam = bpy.context.active_object
    sc.camera = cam
    tgt = Vector((0.1, 0.0, 0.62))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    pre = "bloques_" + NAME
    shots = [("Idle_3", 10, pre + "_quieto.png"), ("Walking_4", 12, pre + "_caminando.png")]
    if "poses" in args[2:]:
        shots += [("talar", 8, "pose_talar_arriba.png"), ("talar", 13, "pose_talar_golpe.png"), ("cavar", 13, "pose_cavar.png"),
                  ("comer", 8, "pose_comer.png"), ("sentado", 12, "pose_sentado.png"), ("tajo", 6, "pose_tajo_arriba.png"),
                  ("tajo", 10, "pose_tajo_golpe.png"), ("estocada", 9, "pose_estocada.png"),
                  ("pescar", 0, "pose_pescar.png"), ("pescar", 18, "pose_pescar_tirón.png"), ("sacar", 5, "pose_sacar.png"),
                  ("rastrillar", 0, "pose_rastrillar_estira.png"), ("rastrillar", 13, "pose_rastrillar_tira.png"),
                  ("sembrar", 0, "pose_sembrar_mete.png"), ("sembrar", 11, "pose_sembrar_tira.png"),
                  ("cosechar", 0, "pose_cosechar_afuera.png"), ("cosechar", 9, "pose_cosechar_corta.png"),
                  ("arrancar", 4, "pose_arrancar_agarra.png"), ("arrancar", 16, "pose_arrancar_tira.png")]
    for act, fr, name in shots:
        set_action(act, fr)
        sc.render.filepath = os.path.join(OUT, name)
        bpy.ops.render.render(write_still=True)
        print("RENDER", sc.render.filepath)
    bpy.data.objects.remove(floor, do_unlink=True); bpy.data.objects.remove(sun, do_unlink=True); bpy.data.objects.remove(cam, do_unlink=True)

# Pose limpia: mandan las animaciones.
ad = arm.animation_data
if ad: ad.action = None
for pb in arm.pose.bones:
    pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
    o.select_set(o in (arm, body) or (o.parent == arm and o.type == "EMPTY"))
bpy.context.view_layer.objects.active = arm
path = os.path.join(OUT, NAME + ".glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                          export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False)
print("BLOQUES_LISTO", path)
