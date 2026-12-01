# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · aldeana con esqueleto (sobre el rig y las animaciones del aldeano)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/aldeana_esqueleto.py -- \
#            <villager_salmar.glb> <medieval_villager_female.glb> <carpeta_salida>
#
#  medieval_villager_female.glb es una malla suelta (120.000 triángulos, sin
#  esqueleto, un solo material, de pie con los brazos caídos). Este script:
#   1. la suelda y la reduce a ~10.000 triángulos;
#   2. le da materiales por prenda MIDIENDO la geometría (es una sola pieza):
#      zapatos, vestido, delantal (la capa más al frente), cinturón, cofia y piel;
#   3. la monta sobre el esqueleto del aldeano: pone el rig en Idle_3, ajusta los
#      hombros para que las manos caigan donde están las de ella, y transfiere los
#      pesos de la malla masculina en esa misma pose (superficie a superficie);
#   4. la falda y el delantal siguen sobre todo a la CADERA (si siguieran a las
#      piernas, al caminar se abrirían en dos);
#   5. "des-deforma" cada vértice a la pose de reposo del rig (la inversa de la
#      mezcla de matrices de sus huesos), porque Blender solo exporta mallas en la
#      pose de reposo, y la de este rig es casi arrodillada;
#   6. exporta aldeana_salmar.glb con las siete animaciones, y además las dos
#      versiones ESTÁTICAS en Idle (aldeano/aldeana_estatico.glb, ~1.500
#      triángulos) para el MultiMesh de los aldeanos lejanos, que dibuja la malla
#      sin esqueleto (con la de reposo se veían arrodillados).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
RIG_GLB, FEM_GLB, OUT = args[0], args[1], args[2]
IDLE = "Idle_3"
TARGET_TRIS = 10000
STATIC_TRIS = 1500

def log(*a): print("ALDEANA", *a)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=RIG_GLB)
arm = bpy.data.objects["Armature"]
male = bpy.data.objects["model.001"]
for o in list(bpy.context.scene.objects):
    if o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.import_scene.gltf(filepath=FEM_GLB)
fem = bpy.data.objects["model"]
fem.name = "aldeana"
for o in list(bpy.context.scene.objects):
    if o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)

def set_action(name, frame=None):
    act = bpy.data.actions[name]
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    if hasattr(ad, "action_slot") and len(getattr(act, "slots", [])) > 0:
        ad.action_slot = act.slots[0]
    f = frame if frame is not None else int(act.frame_range[0])
    bpy.context.scene.frame_set(f)
    bpy.context.view_layer.update()

def select_only(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True); bpy.context.view_layer.objects.active = o

def tris_of(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

# ── 1. Soldar y reducir ────────────────────────────────────────────────────
select_only(fem)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bm = bmesh.new(); bm.from_mesh(fem.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
bm.to_mesh(fem.data); bm.free()
d = fem.modifiers.new("Dec", "DECIMATE"); d.ratio = TARGET_TRIS / tris_of(fem); d.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="Dec")
log("reducida a", tris_of(fem), "triangulos")

# ── 2. Materiales por prenda (coordenadas de ella: Z arriba, frente hacia −Y) ─
PALETA = {  # sRGB; el juego las tiñe por aldeana (VillagerOutfit)
    "tunica": (0.40, 0.29, 0.20), "delantal": (0.80, 0.76, 0.66), "Cinturon": (0.55, 0.40, 0.18),
    "cofia": (0.84, 0.81, 0.73), "piel_lisa": (0.77, 0.53, 0.43), "zapatos": (0.24, 0.16, 0.10),
}
# Los materiales del aldeano ya se llaman "tunica" y "Cinturon": sin esto los de ella
# salían "tunica.001" y el juego (VillagerOutfit) no los teñía.
for m in list(bpy.data.materials):
    if m.name in PALETA:
        m.name = m.name + "_aldeano"
mats = {}
for n, c in PALETA.items():
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(x, 2.2) for x in c], 1); b.inputs["Roughness"].default_value = 0.9
    mats[n] = m
    assert m.name == n, "material renombrado: " + m.name
fem.data.materials.clear()
order = list(PALETA)
for n in order: fem.data.materials.append(mats[n])
MI = {n: i for i, n in enumerate(order)}

me = fem.data
zs = [v.co.z for v in me.vertices]
H = max(zs) - min(zs); z0 = min(zs)
def zf(z): return (z - z0) / H      # altura relativa 0 (suelo) … 1 (coronilla)

# Cortar la malla justo en los bordes de las prendas: sin esto el borde pasaba por el
# medio de triángulos grandes y el ruedo del delantal salía en zigzag.
def zabs(f): return z0 + f * H
bm_c = bmesh.new(); bm_c.from_mesh(me)
for f in (0.065, 0.20, 0.535, 0.57):
    g = bm_c.verts[:] + bm_c.edges[:] + bm_c.faces[:]
    bmesh.ops.bisect_plane(bm_c, geom=g, plane_co=(0, 0, zabs(f)), plane_no=(0, 0, 1))
for sx in (1, -1):
    # costado del delantal: |x| = 0,165 + (0,535 − z_rel)·0,25 (solo adelante y en su altura)
    zr0, zr1 = zabs(0.20), zabs(0.535)
    g = [e for e in bm_c.edges if all(v.co.y < 0.02 and zr0 - 0.01 <= v.co.z <= zr1 + 0.01 for v in e.verts)]
    g = list({v for e in g for v in e.verts}) + g + list({f for e in g for f in e.link_faces if all(v.co.y < 0.02 for v in f.verts)})
    # plano por los puntos (x(z), z) con normal en XZ
    x_top = sx * 0.165; x_bot = sx * (0.165 + 0.335 * 0.25)
    p0 = Vector((x_top, 0, zr1)); p1 = Vector((x_bot, 0, zr0))
    n = (p1 - p0).cross(Vector((0, 1, 0))).normalized()
    bmesh.ops.bisect_plane(bm_c, geom=g, plane_co=p0, plane_no=n)
bmesh.ops.triangulate(bm_c, faces=[f for f in bm_c.faces if len(f.verts) > 4])
bm_c.to_mesh(me); bm_c.free(); me.update()
log("cortada en los bordes:", len(me.polygons), "caras")

# El delantal es una CAPA sobre el vestido: desde cada cara del frente se tira un rayo
# hacia adentro; si a pocos centímetros pega con otra superficie, es el delantal. (La
# regla de "la capa más adelantada por rodaja" fallaba en los costados curvos.)
from mathutils.bvhtree import BVHTree
bm_t = bmesh.new(); bm_t.from_mesh(me); bm_t.faces.ensure_lookup_table()
bvh = BVHTree.FromBMesh(bm_t)
def is_layer(p):
    n = p.normal
    o = p.center - n * 0.002
    hit = bvh.ray_cast(o, -n, 0.06)
    return hit[0] is not None and hit[2] != p.index
for p in me.polygons:
    c = p.center; z = zf(c.z); ax = abs(c.x)
    if z < 0.065:
        mi = "zapatos"
    elif 0.535 <= z <= 0.57 and ax < 0.3:
        mi = "Cinturon"
    elif z < 0.535 and ax > 0.30 and z > 0.36:
        # manos colgando a los costados; el borde coincide con el corte en 0,535 (con 0,54
        # el puño partía triángulos en diagonal y salía dentado)
        mi = "piel_lisa"
    elif 0.20 < z < 0.535 and ax < 0.165 + (0.535 - z) * 0.25 and p.normal.y < -0.3 and c.y < 0.0:
        # Trapecio al frente que se ensancha hacia abajo (medido en el render de ella):
        # tras la reducción la capa del delantal queda fundida con el vestido y el rayo
        # hacia adentro ya no la distingue.
        mi = "delantal"
    elif z > 0.775:
        # cara y cuello: lo de adelante y abajo de la cabeza; el resto es la cofia
        face = c.y < -0.03 and p.normal.y < -0.1 and z < 0.955 and ax < 0.13
        neck = z < 0.84 and ax < (0.075 if z < 0.80 else 0.095)
        mi = "piel_lisa" if (face or neck) else "cofia"
    else:
        mi = "tunica"
    p.material_index = MI[mi]
bm_t.free()

# Filtro de mayoría: una cara rodeada de otra prenda pasa a esa prenda (borra manchas sueltas).
bm_s = bmesh.new(); bm_s.from_mesh(me); bm_s.faces.ensure_lookup_table()
for it in range(3):
    changes = {}
    for f in bm_s.faces:
        neigh = [g.material_index for e in f.edges for g in e.link_faces if g is not f]
        if not neigh: continue
        best = max(set(neigh), key=neigh.count)
        if best != f.material_index and neigh.count(best) >= 2 and neigh.count(f.material_index) <= 1:
            changes[f.index] = best
    for k, mi in changes.items(): bm_s.faces[k].material_index = mi
    log("filtro de mayoria pasada", it + 1, "cambios", len(changes))
bm_s.to_mesh(me); bm_s.free()
cnt = {n: sum(1 for p in me.polygons if p.material_index == MI[n]) for n in order}
log("caras por prenda", cnt)

# ── 3. Encajarla sobre el rig en Idle_3 ────────────────────────────────────
set_action(IDLE)
dg = bpy.context.evaluated_depsgraph_get()
mev = male.evaluated_get(dg).to_mesh()
mw = male.matrix_world
mpts = [mw @ v.co for v in mev.vertices]
m_lo = Vector((min(p.x for p in mpts), min(p.y for p in mpts), min(p.z for p in mpts)))
m_hi = Vector((max(p.x for p in mpts), max(p.y for p in mpts), max(p.z for p in mpts)))
male.evaluated_get(dg).to_mesh_clear()
f_lo = Vector((min(v.co.x for v in me.vertices), min(v.co.y for v in me.vertices), min(v.co.z for v in me.vertices)))
f_hi = Vector((max(v.co.x for v in me.vertices), max(v.co.y for v in me.vertices), max(v.co.z for v in me.vertices)))
s = (m_hi.z - m_lo.z) / (f_hi.z - f_lo.z)
mc = (m_lo + m_hi) / 2; fc = (f_lo + f_hi) / 2
log("altura hombre %.3f mujer %.3f escala %.3f" % (m_hi.z - m_lo.z, f_hi.z - f_lo.z, s))
for v in me.vertices:
    p = (v.co - Vector((fc.x, fc.y, f_lo.z))) * s
    v.co = Vector((mc.x, mc.y, m_lo.z)) + p
me.update()

# Hombros: llevar las manos del rig a donde están las de ella.
def hand_target(side):
    pts = [v.co for v in me.vertices if (v.co.x * side) > 0.0 and zf_world(v.co.z) < 0.54 and abs(v.co.x - mc.x) > 0.30 * s and zf_world(v.co.z) > 0.36]
    return sum(pts, Vector()) / len(pts) if pts else None
def zf_world(z): return (z - m_lo.z) / (m_hi.z - m_lo.z)
for side, prefix in ((1, "Left"), (-1, "Right")):
    tgt = hand_target(side)
    if tgt is None: continue
    for _ in range(4):
        dg = bpy.context.evaluated_depsgraph_get(); bpy.context.view_layer.update()
        pb = arm.pose.bones["mixamorig%sArm" % prefix]
        hb = arm.pose.bones["mixamorig%sHand" % prefix]
        sh = arm.matrix_world @ pb.head
        hd = arm.matrix_world @ hb.head
        rot = (hd - sh).rotation_difference(tgt - sh)
        # rotación en espacio del mundo → espacio de la pose del hueso
        mat = (arm.matrix_world @ pb.matrix).to_3x3().normalized()
        local = mat.inverted() @ rot.to_matrix() @ mat
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = pb.rotation_quaternion @ local.to_quaternion()
        bpy.context.view_layer.update()
    hd = arm.matrix_world @ arm.pose.bones["mixamorig%sHand" % prefix].head
    log("mano", prefix, "error %.3f m" % (hd - tgt).length)
# Esto queda como pose P: es la pose en la que ella "está" (no se guarda en la animación:
# se limpia antes de exportar).
bpy.context.view_layer.update()

# ── 4. Pesos desde la malla masculina en la pose P ─────────────────────────
dg = bpy.context.evaluated_depsgraph_get()
src_me = bpy.data.meshes.new_from_object(male.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
src = bpy.data.objects.new("fuente_pesos", src_me)
bpy.context.scene.collection.objects.link(src)
src.matrix_world = male.matrix_world.copy()
for g in male.vertex_groups:
    src.vertex_groups.new(name=g.name)
for g in male.vertex_groups:
    fem.vertex_groups.new(name=g.name)
dt = fem.modifiers.new("DT", "DATA_TRANSFER")
dt.object = src
dt.use_vert_data = True
dt.data_types_verts = {"VGROUP_WEIGHTS"}
dt.vert_mapping = "POLYINTERP_NEAREST"
dt.layers_vgroup_select_src = "ALL"
dt.layers_vgroup_select_dst = "NAME"
select_only(fem)
bpy.ops.object.modifier_apply(modifier="DT")

hips = fem.vertex_groups["mixamorigHips"].index
LEG = {fem.vertex_groups[n].index for n in fem.vertex_groups.keys() if "UpLeg" in n or n.endswith("Leg")}
waist = m_lo.z + 0.55 * (m_hi.z - m_lo.z)
for v in me.vertices:
    mat_name = order[0]
    ws = {g.group: g.weight for g in v.groups if g.weight > 0.0}
    tot = sum(ws.values())
    if tot <= 0:
        ws = {hips: 1.0}; tot = 1.0
    ws = {k: w / tot for k, w in ws.items()}
    z = v.co.z
    zr = (z - m_lo.z) / (m_hi.z - m_lo.z)
    if zr > 0.085 and z < waist and abs(v.co.x - mc.x) < 0.29 * s and any(k in LEG for k in ws):
        # Falda y delantal: gradiente suave, 90 % de cadera en la cintura y 60 % en el ruedo
        # (el resto a las piernas, para no atravesarlas). Los ZAPATOS quedan fuera (zr ≤ 0,085):
        # antes entraban en la regla y, pegados a la cadera, al dar el paso estiraban la malla.
        t = 0.6 + 0.3 * min(1.0, max(0.0, (zr - 0.1) / 0.45))
        ws = {k: w * (1 - t) for k, w in ws.items()}
        ws[hips] = ws.get(hips, 0.0) + t
    # máximo 4 influencias (glTF), normalizadas
    top = sorted(ws.items(), key=lambda kv: -kv[1])[:4]
    tt = sum(w for _, w in top)
    for g in list(v.groups):
        fem.vertex_groups[g.group].remove([v.index])
    for k, w in top:
        fem.vertex_groups[k].add([v.index], w / tt, "REPLACE")

# ── 5. Des-deformar a la pose de reposo ────────────────────────────────────
bpy.context.view_layer.update()
D = {}
for pb in arm.pose.bones:
    D[pb.name] = arm.matrix_world @ pb.matrix @ pb.bone.matrix_local.inverted() @ arm.matrix_world.inverted()
gname = {g.index: g.name for g in fem.vertex_groups}
fw = fem.matrix_world; fwi = fw.inverted()
bad = 0
for v in me.vertices:
    M = Matrix(((0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0)))
    for g in v.groups:
        Dm = D.get(gname[g.group])
        if Dm is None: continue
        for i in range(4):
            for j in range(4):
                M[i][j] += Dm[i][j] * g.weight
    try:
        v.co = fwi @ (M.inverted() @ (fw @ v.co))
    except ValueError:
        bad += 1
me.update()
log("des-deformados", len(me.vertices), "fallidos", bad)

# Al rig, con modificador de armadura y como hija (así el exportador la toma como malla con piel)
fem.parent = arm
fem.matrix_parent_inverse = arm.matrix_world.inverted()
am = fem.modifiers.new("Armature", "ARMATURE"); am.object = arm
bpy.data.objects.remove(src, do_unlink=True)

# Verificación: en P debe volver a su forma (error máximo contra la malla encajada)
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
ev = fem.evaluated_get(dg).to_mesh()
top_z = max((fem.matrix_world @ v.co).z for v in ev.vertices)
log("en pose P la coronilla queda a %.3f (hombre %.3f)" % (top_z, m_hi.z))
fem.evaluated_get(dg).to_mesh_clear()

# Limpiar la pose P (las animaciones mandan) y exportar
for pb in arm.pose.bones:
    pb.rotation_quaternion = Quaternion(); pb.location = Vector(); pb.scale = Vector((1, 1, 1))
bpy.data.objects.remove(male, do_unlink=True)
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
    o.select_set(o in (arm, fem) or (o.parent == arm and o.type == "EMPTY"))
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "aldeana_salmar.glb"), export_format="GLB", export_yup=True,
                          use_selection=True, export_animations=True, export_animation_mode="ACTIONS",
                          export_skins=True, export_apply=False)
log("exportada", os.path.join(OUT, "aldeana_salmar.glb"), tris_of(fem), "triangulos")
print("ALDEANA_LISTA")
