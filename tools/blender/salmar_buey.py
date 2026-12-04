# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el buey (paso 10·3; panel 1 de docs/referencias/fase10/logistica_1_bueyes.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_buey.py -- <carpeta_salida> [render]
#        (el juego lo lee de assets/animals/buey.glb)
#
#  Facetado como la referencia (no de cajas: el de salmar_animales.py era un ladrillo): el cuerpo
#  por secciones octogonales con la giba en la cruz, la cara y el lomo crema, los cuernos que se
#  curvan para arriba, el yugo de madera en el cuello y las pezuñas oscuras.
#  Contrato con el juego (como los animales): mira a −Y de Blender (+Z en Godot); el origen en el
#  suelo, entre las patas; un esqueleto propio, cada pieza RÍGIDA a su hueso (100 % de peso).
#  Animaciones: "quieto" (respira, mira, mueve la cola), "caminar" (al paso: el del guía), "pastar"
#  (la cabeza en el pasto) y "echado" (en el corral).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys
from mathutils import Vector, Matrix, Quaternion

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"
FPS = 24
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

PALETTE = {  # sRGB, de la referencia
    "Pelo": (0.44, 0.24, 0.13), "Pelo_Osc": (0.31, 0.17, 0.09), "Crema": (0.93, 0.84, 0.66),
    "Hocico": (0.86, 0.66, 0.58), "Cuerno": (0.90, 0.85, 0.72), "Pezuna": (0.17, 0.12, 0.09),
    "Yugo": (0.50, 0.33, 0.18), "Yugo_Osc": (0.33, 0.21, 0.11), "Ojo": (0.07, 0.05, 0.04),
}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.9
    MATS[n] = m; return m

PARTS = []
def _rigid(o, bone, mat):
    for p in o.data.polygons: p.use_smooth = False   # facetado
    o.data.materials.append(M(mat))
    vg = o.vertex_groups.new(name=bone); vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    PARTS.append(o)
    return o

def loft(name, bone, sections, mat, sides=8, rot0=math.pi / 8):
    """Un tubo facetado por secciones: [(centro Vector, semiancho X, semialto Z), …] a lo largo de Y
    (o de lo que vayan marcando los centros). Tapado en las dos puntas."""
    vs, fs = [], []
    for c, hw, hh in sections:
        for k in range(sides):
            a = rot0 + k * 2 * math.pi / sides
            vs.append((c.x + math.cos(a) * hw, c.y, c.z + math.sin(a) * hh))
    n = len(sections)
    for i in range(n - 1):
        for k in range(sides):
            a = i * sides + k; b = i * sides + (k + 1) % sides
            fs.append((a, b, b + sides, a + sides))
    fs.append(tuple(range(sides - 1, -1, -1)))
    fs.append(tuple((n - 1) * sides + k for k in range(sides)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return _rigid(o, bone, mat)

def tube(name, bone, pts, radii, mat, sides=6):
    """Un tubo que sigue una línea de puntos (cuernos, cola, patas): radios por punto."""
    vs, fs = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = (Z if abs(d.dot(Z)) < 0.9 else X).cross(d).normalized()
        w = d.cross(u).normalized()
        for k in range(sides):
            a = k * 2 * math.pi / sides
            vs.append(tuple(p + (u * math.cos(a) + w * math.sin(a)) * radii[i]))
    n = len(pts)
    for i in range(n - 1):
        for k in range(sides):
            a = i * sides + k; b = i * sides + (k + 1) % sides
            fs.append((a, b, b + sides, a + sides))
    fs.append(tuple(range(sides - 1, -1, -1)))
    fs.append(tuple((n - 1) * sides + k for k in range(sides)))
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    return _rigid(o, bone, mat)

def box(name, bone, center, size, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return _rigid(o, bone, mat)

# ── El esqueleto ────────────────────────────────────────────────────────────
# Medidas (m): 2,3 de largo, 1,5 a la cruz. Mira a −Y.
LEG_TOP, KNEE = 0.86, 0.44
LEGS = {("del", "izq"): (0.26, -0.62), ("del", "der"): (-0.26, -0.62), ("tra", "izq"): (0.25, 0.66), ("tra", "der"): (-0.25, 0.66)}
BONES = {
    "cuerpo": ((0, 0.75, 1.05), (0, -0.75, 1.05), None),
    "cuello": ((0, -0.78, 1.22), (0, -1.05, 1.12), "cuerpo"),
    "cabeza": ((0, -1.05, 1.12), (0, -1.42, 0.92), "cuello"),
    "cola": ((0, 0.95, 1.22), (0, 1.02, 0.6), "cuerpo"),
}
for (end, side), (x, y) in LEGS.items():
    BONES["pata_%s_%s_sup" % (end, side)] = ((x, y, LEG_TOP + 0.16), (x, y, KNEE), "cuerpo")
    BONES["pata_%s_%s_inf" % (end, side)] = ((x, y, KNEE), (x, y, 0.0), "pata_%s_%s_sup" % (end, side))

def build_rig():
    arm = bpy.data.objects.new("buey", bpy.data.armatures.new("buey"))
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for n, (h, t, p) in BONES.items():
        b = eb.new(n); b.head = h; b.tail = t; b.roll = 0.0
    for n, (h, t, p) in BONES.items():
        if p: eb[n].parent = eb[p]; eb[n].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm

# ── El cuerpo ───────────────────────────────────────────────────────────────
def body():
    V = Vector
    # Del anca (atrás, +Y) al pecho (adelante, −Y): la giba en la cruz, la panza más baja al medio
    loft("Cuerpo", "cuerpo", [
        (V((0, 0.98, 1.06)), 0.22, 0.2),
        (V((0, 0.82, 1.06)), 0.34, 0.3),
        (V((0, 0.45, 1.04)), 0.41, 0.36),
        (V((0, 0.0, 1.02)), 0.44, 0.4),
        (V((0, -0.42, 1.08)), 0.44, 0.42),   # la cruz
        (V((0, -0.72, 1.06)), 0.38, 0.38),
        (V((0, -0.86, 1.04)), 0.26, 0.28),
    ], "Pelo")
    # La giba crema sobre la cruz y la mancha del lomo (como la referencia)
    loft("Giba", "cuerpo", [(V((0, -0.66, 1.4)), 0.16, 0.05), (V((0, -0.42, 1.46)), 0.3, 0.06), (V((0, -0.12, 1.4)), 0.24, 0.05)], "Crema")   # encastrada en el lomo
    # El pecho, un poco más claro abajo (la papada)
    loft("Papada", "cuerpo", [(V((0, -0.9, 0.86)), 0.12, 0.08), (V((0, -0.8, 0.74)), 0.16, 0.12), (V((0, -0.62, 0.72)), 0.14, 0.08)], "Pelo_Osc")
    # El cuello, corto y grueso
    loft("Cuello", "cuello", [(V((0, -0.66, 1.12)), 0.36, 0.36), (V((0, -0.86, 1.12)), 0.31, 0.32), (V((0, -1.02, 1.1)), 0.24, 0.25), (V((0, -1.12, 1.08)), 0.19, 0.2)], "Pelo")
    # La cabeza: la frente ancha y crema, el hocico más angosto, rosado
    loft("Cabeza", "cabeza", [(V((0, -1.04, 1.12)), 0.2, 0.2), (V((0, -1.2, 1.06)), 0.19, 0.19), (V((0, -1.36, 0.96)), 0.15, 0.15)], "Pelo")
    loft("Cara", "cabeza", [(V((0, -1.12, 1.18)), 0.15, 0.1), (V((0, -1.28, 1.12)), 0.14, 0.12), (V((0, -1.4, 1.0)), 0.12, 0.1)], "Crema", rot0=math.pi / 8)
    loft("Hocico", "cabeza", [(V((0, -1.36, 0.95)), 0.14, 0.11), (V((0, -1.47, 0.9)), 0.13, 0.1), (V((0, -1.52, 0.88)), 0.11, 0.08)], "Hocico")
    for s in (1, -1):
        box("Fosa", "cabeza", (s * 0.05, -1.535, 0.89), (0.03, 0.01, 0.03), "Ojo")
        box("Ojo", "cabeza", (s * 0.175, -1.22, 1.1), (0.012, 0.04, 0.035), "Ojo")
        box("Oreja", "cabeza", (s * 0.25, -1.12, 1.14), (0.12, 0.05, 0.06), "Pelo_Osc", rot=(0, s * 0.3, 0))
        # Los cuernos: salen de la frente para los costados y se curvan para arriba
        pts = [V((s * 0.14, -1.1, 1.24)), V((s * 0.26, -1.1, 1.27)), V((s * 0.36, -1.12, 1.33)), V((s * 0.41, -1.14, 1.43))]
        tube("Cuerno", "cabeza", pts, [0.045, 0.038, 0.028, 0.012], "Cuerno")
    # El yugo: la viga sobre la nuca y los arcos que rodean el cuello
    box("Yugo", "cuello", (0, -0.98, 1.37), (0.9, 0.11, 0.09), "Yugo")   # apoyado sobre la nuca
    for s in (1, -1):
        box("Yugo_punta", "cuello", (s * 0.47, -0.98, 1.37), (0.06, 0.13, 0.12), "Yugo_Osc")
        arc = [V((s * 0.27, -0.98, 1.35)), V((s * 0.31, -0.98, 1.16)), V((s * 0.27, -0.98, 0.98)), V((s * 0.1, -0.98, 0.88))]
        tube("Arco", "cuello", arc, [0.025] * 4, "Yugo_Osc", sides=5)
    # La cola: fina, con la borla oscura
    tube("Cola", "cola", [V((0, 0.97, 1.22)), V((0, 1.02, 1.0)), V((0, 1.03, 0.75))], [0.035, 0.03, 0.025], "Pelo")
    loft("Borla", "cola", [(V((0, 1.03, 0.76)), 0.04, 0.04), (V((0, 1.04, 0.64)), 0.06, 0.06), (V((0, 1.04, 0.56)), 0.03, 0.03)], "Pelo_Osc", sides=6)
    # Las patas: el muslo ancho arriba, la caña fina, la pezuña oscura
    for (end, side), (x, y) in LEGS.items():
        up = "pata_%s_%s_sup" % (end, side); lo = "pata_%s_%s_inf" % (end, side)
        thick = 0.18 if end == "tra" else 0.16   # de buey: gruesas (con 0,12 parecía un ciervo)
        tube("Muslo", up, [V((x, y, LEG_TOP + 0.12)), V((x, y, (LEG_TOP + KNEE) * 0.5)), V((x, y, KNEE))], [thick, thick * 0.78, 0.095], "Pelo")
        tube("Cana", lo, [V((x, y, KNEE)), V((x, y, 0.2)), V((x, y, 0.09))], [0.088, 0.075, 0.08], "Pelo")
        box("Pezuna", lo, (x, y - 0.02, 0.045), (0.16, 0.19, 0.09), "Pezuna")

def finish(arm):
    bpy.ops.object.select_all(action="DESELECT")
    for p in PARTS: p.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    m = bpy.context.active_object; m.name = "buey_malla"
    m.parent = arm
    am = m.modifiers.new("Armature", "ARMATURE"); am.object = arm
    return m

# ── Animaciones (rotaciones sobre ejes del MUNDO, pasadas al espacio de cada hueso) ──
def q(arm, bone, axis, deg):
    r3 = arm.data.bones[bone].matrix_local.to_3x3()
    return Quaternion((r3.inverted() @ axis).normalized(), math.radians(deg))

def loc(arm, bone, off):
    return arm.data.bones[bone].matrix_local.to_3x3().inverted() @ Vector(off)

def action(arm, name):
    arm.animation_data_create()
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    act = bpy.data.actions.new(name); act.use_fake_user = True
    arm.animation_data.action = act
    return act

def key(arm, frame, poses):
    for pb in arm.pose.bones:   # los que no se nombran vuelven a su lugar (cada cuadro es una pose entera)
        qq, ll = poses.get(pb.name, (None, None))
        pb.rotation_quaternion = qq if qq is not None else Quaternion()
        pb.location = ll if ll is not None else Vector()
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)

def animations(arm):
    legs = [n[:-4] for n in BONES if n.endswith("_sup")]
    diag = [l for l in legs if ("del_izq" in l or "tra_der" in l)]
    # quieto (48): respira, mira a un lado y al otro, la cola
    action(arm, "quieto")
    for f, yaw, tail, bob in ((0, 0, 0, 0), (12, 12, 16, 0.008), (24, 0, 0, 0), (36, -12, -16, 0.008), (48, 0, 0, 0)):
        key(arm, f, {"cabeza": (q(arm, "cabeza", Z, yaw), None), "cola": (q(arm, "cola", Y, tail), None),
                     "cuerpo": (None, loc(arm, "cuerpo", (0, 0, -bob)))})
    # caminar (32, al paso pesado): pares en diagonal, la rodilla dobla al levantar, la cabeza cabecea
    action(arm, "caminar")
    for i, f in enumerate([0, 8, 16, 24, 32]):
        ph = [1, 0, -1, 0, 1][i]
        poses = {}
        for l in legs:
            s = 1 if l in diag else -1
            up = (i in (1, 3)) and ((s > 0) == (i == 1))
            poses[l + "_sup"] = (q(arm, l + "_sup", X, 16 * ph * s), None)
            poses[l + "_inf"] = (q(arm, l + "_inf", X, -24 if up else 0), None)
        poses["cuerpo"] = (q(arm, "cuerpo", Y, 2 * ph), loc(arm, "cuerpo", (0, 0, 0.018 if i in (1, 3) else 0)))
        poses["cabeza"] = (q(arm, "cabeza", X, 5 * ph), None)
        poses["cola"] = (q(arm, "cola", Y, 10 * ph), None)
        key(arm, f, poses)
    # pastar (48, en bucle): el cuello baja al pasto y mastica, la cola espanta moscas
    action(arm, "pastar")
    for f, chew, tail in ((0, 0, 0), (12, 7, 14), (24, 0, 0), (36, 7, -14), (48, 0, 0)):
        key(arm, f, {"cuello": (q(arm, "cuello", X, 42), None), "cabeza": (q(arm, "cabeza", X, 18 + chew), None), "cola": (q(arm, "cola", Y, tail), None)})
    # echado (en el corral): las patas dobladas debajo, el cuerpo en el suelo, rumia
    action(arm, "echado")
    drop = 0.62
    for f, chew in ((0, 0), (24, 6), (48, 0)):
        poses = {"cuerpo": (None, loc(arm, "cuerpo", (0, 0, -drop))), "cabeza": (q(arm, "cabeza", X, -8 + chew), None), "cola": (q(arm, "cola", Y, 30), None)}
        for l in legs:
            if "del" in l:
                poses[l + "_sup"] = (q(arm, l + "_sup", X, 80), None)
                poses[l + "_inf"] = (q(arm, l + "_inf", X, -160), None)
            else:
                poses[l + "_sup"] = (q(arm, l + "_sup", X, -85), None)
                poses[l + "_inf"] = (q(arm, l + "_inf", X, 160), None)
        key(arm, f, poses)
    arm.animation_data.action = None

def export(arm, mesh):
    for pb in arm.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT, "buey.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False)
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print("BUEY triangulos", tris, "acciones", [a.name for a in bpy.data.actions], "->", path)

def photo(arm):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 1400; sc.render.resolution_y = 700
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.7, 0.6, 1)
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
    fm = bpy.data.materials.new("suelo"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1)
    bpy.context.active_object.data.materials.append(fm)
    bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
    sun.data.energy = 3.2; sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    # Dos copias: quieto de 3/4 y caminando de costado (la del medio de la animación)
    mesh = [o for o in sc.objects if o.type == "MESH" and o.name == "buey_malla"][0]
    arm.animation_data.action = bpy.data.actions["quieto"]; sc.frame_set(1)
    bpy.ops.object.camera_add(location=(4.2, -6.2, 3.0)); cam = bpy.context.active_object; sc.camera = cam
    cam.rotation_euler = (Vector((0.4, -0.2, 0.8)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 50
    sc.render.filepath = os.path.join(OUT, "buey_quieto.png"); bpy.ops.render.render(write_still=True)
    arm.animation_data.action = bpy.data.actions["echado"]; sc.frame_set(1)
    sc.render.filepath = os.path.join(OUT, "buey_echado.png"); bpy.ops.render.render(write_still=True)
    arm.animation_data.action = bpy.data.actions["caminar"]; sc.frame_set(9)
    cam.location = (6.5, -0.3, 1.6); cam.rotation_euler = (Vector((0, -0.2, 0.9)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "buey_caminar.png"); bpy.ops.render.render(write_still=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
arm = build_rig()
body()
mesh = finish(arm)
animations(arm)
export(arm, mesh)
if RENDER: photo(arm)
print("BUEY_LISTO")
