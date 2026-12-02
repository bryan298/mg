# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · animales "de bloques" (estilo de docs/referencias/) con sus animaciones
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_animales.py -- <carpeta_salida> [render] [especie ...]
#
#  Cada animal es un esqueleto propio y bloques facetados RÍGIDOS (100 % de peso a
#  su hueso), como los aldeanos de salmar_personaje_bloques.py. Las animaciones se
#  arman por keyframes en el script:
#    cuadrúpedos: quieto, caminar, correr, comer (pastar), morir; perro y gato
#                 también sentarse;
#    gallina:     quieto, caminar, correr (aletea), comer (picotea), morir.
#  Miran a −Y de Blender (+Z en Godot), su izquierda es +X, medidas en metros.
#  Las rotaciones se dan sobre ejes del MUNDO y se pasan al espacio de cada hueso
#  (así no importa el "roll" de los huesos).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys
from mathutils import Vector, Matrix, Quaternion

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
RENDER = "render" in args[1:]
ONLY = [a for a in args[1:] if a != "render"]
FPS = 24
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

MATS = {}
def mat(rgb, rough=0.85):
    key = tuple(round(c, 3) for c in rgb)
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new("m_%02x%02x%02x" % tuple(int(c * 255) for c in rgb)); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in rgb], 1)
    b.inputs["Roughness"].default_value = rough
    MATS[key] = m; return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
    bpy.context.scene.render.fps = FPS

# ── Esqueleto ──────────────────────────────────────────────────────────────
class Rig:
    def __init__(self, name):
        self.name = name
        self.obj = bpy.data.objects.new(name, bpy.data.armatures.new(name))
        bpy.context.collection.objects.link(self.obj)
        self.defs = {}
        self.parts = []
    def add(self, n, head, tail, parent=None):
        self.defs[n] = (Vector(head), Vector(tail), parent)
    def build(self):
        o = self.obj
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        eb = o.data.edit_bones
        for n, (h, t, p) in self.defs.items():
            b = eb.new(n); b.head = h; b.tail = t; b.roll = 0.0
        for n, (h, t, p) in self.defs.items():
            if p: eb[n].parent = eb[p]; eb[n].use_connect = False
        bpy.ops.object.mode_set(mode="OBJECT")
    # Piezas: bloque entre dos puntos (ancho sobre X, alto sobre el "z" del marco), o
    # caja alineada al mundo. Facetadas, con bisel de un segmento.
    def _finish(self, o, bone, color, bevel):
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if bevel > 0:
            bv = o.modifiers.new("B", "BEVEL"); bv.width = bevel; bv.segments = 1; bv.limit_method = "NONE"
            bpy.ops.object.modifier_apply(modifier="B")
        for p in o.data.polygons: p.use_smooth = False
        o.data.materials.append(mat(color))
        vg = o.vertex_groups.new(name=bone); vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        self.parts.append(o)
    def seg(self, bone, a, b, w, d, color, bevel=0.01, flare=1.0):
        a, b = Vector(a), Vector(b)
        y = (b - a).normalized()
        lat = X if abs(y.dot(X)) < 0.9 else Y
        x = (lat - y * lat.dot(y)).normalized(); z = x.cross(y)
        L = (b - a).length
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.active_object
        for v in o.data.vertices:
            f = flare if v.co.y > 0 else 1.0
            v.co = Vector((v.co.x * w * f, v.co.y * L, v.co.z * d * f))
        o.matrix_world = Matrix.Translation((a + b) / 2) @ Matrix((x, y, z)).transposed().to_4x4()
        self._finish(o, bone, color, bevel)
    def box(self, bone, center, size, color, bevel=0.008, rot=None):
        bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.active_object
        o.scale = size; o.location = center
        if rot: o.rotation_euler = rot
        self._finish(o, bone, color, bevel)
    def finish(self):
        bpy.ops.object.select_all(action="DESELECT")
        for p in self.parts: p.select_set(True)
        bpy.context.view_layer.objects.active = self.parts[0]
        bpy.ops.object.join()
        body = bpy.context.active_object; body.name = self.name + "_malla"
        body.parent = self.obj
        am = body.modifiers.new("Armature", "ARMATURE"); am.object = self.obj
        self.body = body
        return body

# ── Animación ──────────────────────────────────────────────────────────────
def q(rig, bone, axis, deg):
    """Rotación de `deg` grados alrededor de un eje del MUNDO, en el espacio del hueso."""
    r3 = rig.obj.data.bones[bone].matrix_local.to_3x3()
    return Quaternion((r3.inverted() @ axis).normalized(), math.radians(deg))

def loc(rig, bone, world_offset):
    r3 = rig.obj.data.bones[bone].matrix_local.to_3x3()
    return r3.inverted() @ Vector(world_offset)

def new_action(rig, name):
    o = rig.obj
    o.animation_data_create()
    for pb in o.pose.bones:
        pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    act = bpy.data.actions.new(name); act.use_fake_user = True
    o.animation_data.action = act
    return act

def key(rig, frame, poses):
    """poses: {hueso: (quaternion o None, location o None)}"""
    for bone, (qq, ll) in poses.items():
        pb = rig.obj.pose.bones[bone]
        pb.rotation_quaternion = qq if qq is not None else Quaternion()
        pb.location = ll if ll is not None else Vector()
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)

def compose(*qs):
    r = Quaternion()
    for x in qs: r = x @ r
    return r

def legs_of(rig):
    return [n[:-4] for n in rig.defs if n.endswith("_sup")]

def quad_actions(rig, sp):
    legs = legs_of(rig)
    diag_a = [l for l in legs if ("del_izq" in l or "tra_der" in l)]
    A, B = sp.get("swing", 24), sp.get("bend", 30)
    tail_side = Z
    # quieto: respira, mira a los costados, mueve la cola (48 cuadros)
    new_action(rig, "quieto")
    for f, yaw, tail, bob in ((0, 0, 0, 0), (12, 14, 18, 0.006), (24, 0, 0, 0), (36, -14, -18, 0.006), (48, 0, 0, 0)):
        key(rig, f, {"cabeza": (q(rig, "cabeza", Z, yaw), None), "cola": (q(rig, "cola", tail_side, tail), None),
                     "cuerpo": (None, loc(rig, "cuerpo", (0, 0, -bob)))})
    # caminar (24): pares en diagonal, la rodilla dobla al levantar, el cuerpo sube y baja
    def gait(name, n, amp, bend, bob, pitch, pair_mode):
        new_action(rig, name)
        for i, f in enumerate([0, n // 4, n // 2, 3 * n // 4, n]):
            ph = [1, 0, -1, 0, 1][i]
            poses = {}
            for l in legs:
                if pair_mode == "diag": s = 1 if l in diag_a else -1
                else: s = 1 if "del" in l else -1                  # galope: adelante juntas, atrás juntas
                sw = amp * ph * s
                up = (i in (1, 3)) and ((s > 0) == (i == 1))
                poses[l + "_sup"] = (q(rig, l + "_sup", X, sw), None)
                poses[l + "_inf"] = (q(rig, l + "_inf", X, -bend if up else 0), None)
            dz = bob if i in (1, 3) else 0
            poses["cuerpo"] = (q(rig, "cuerpo", X, pitch * ph), loc(rig, "cuerpo", (0, 0, dz)))
            poses["cabeza"] = (q(rig, "cabeza", X, 4 * ph), None)
            poses["cola"] = (q(rig, "cola", Z, 12 * ph), None)
            key(rig, f, poses)
    gait("caminar", 24, A, B, sp.get("bob", 0.02), 0, "diag")
    gait("correr", 12, A * 1.6, B * 1.4, sp.get("bob", 0.02) * 2.5, 6, "galope")
    # comer: el cuello baja al pasto y mastica (48, en bucle)
    new_action(rig, "comer")
    for f, chew in ((0, 0), (12, 8), (24, 0), (36, 8), (48, 0)):
        key(rig, f, {"cuello": (q(rig, "cuello", X, sp.get("graze", 55)), None), "cabeza": (q(rig, "cabeza", X, 10 + chew), None),
                     "cola": (q(rig, "cola", Z, chew * 1.5), None)})
    # morir: se va de costado y queda (30)
    new_action(rig, "morir")
    drop = sp["zc"] - sp["body"][1] * 0.5
    key(rig, 0, {"cuerpo": (None, None)})
    key(rig, 18, {"cuerpo": (q(rig, "cuerpo", Y, 90), loc(rig, "cuerpo", (0, 0, -drop))), "cuello": (q(rig, "cuello", X, 20), None)})
    key(rig, 30, {"cuerpo": (q(rig, "cuerpo", Y, 90), loc(rig, "cuerpo", (0, 0, -drop))), "cuello": (q(rig, "cuello", X, 25), None)})
    if sp.get("sits"):
        # sentarse: las patas de atrás se doblan, el lomo baja atrás (24, queda)
        new_action(rig, "sentarse")
        lo = sp["legs"][0] * 0.55
        for f, t in ((0, 0.0), (12, 1.0), (24, 1.0)):
            poses = {"cuerpo": (q(rig, "cuerpo", X, 28 * t), loc(rig, "cuerpo", (0, 0, -lo * t)))}
            for l in legs:
                if "tra" in l:
                    poses[l + "_sup"] = (q(rig, l + "_sup", X, -70 * t), None)
                    poses[l + "_inf"] = (q(rig, l + "_inf", X, 120 * t), None)
                else:
                    poses[l + "_sup"] = (q(rig, l + "_sup", X, -28 * t), None)
            poses["cola"] = (q(rig, "cola", X, 40 * t), None)
            key(rig, f, poses)

# ── Cuadrúpedo genérico ────────────────────────────────────────────────────
def quadruped(sp):
    name = sp["name"]
    L, H, W = sp["body"][0], sp["body"][1], sp["body"][2]
    up, lo, lw = sp["legs"]
    zb = up + lo
    zc = zb + H * 0.5
    sp["zc"] = zc
    rig = Rig(name)
    rig.add("cuerpo", (0, L * 0.35, zc), (0, -L * 0.35, zc))
    nl, nw, na = sp["neck"]
    a = math.radians(na)
    n0 = Vector((0, -L * 0.42, zc + H * 0.18))
    n1 = n0 + Vector((0, -math.cos(a), math.sin(a))) * nl
    rig.add("cuello", n0, n1, "cuerpo")
    hl, hw, hh = sp["head"]
    h1 = n1 + Vector((0, -hl, -hh * 0.15))
    rig.add("cabeza", n1, h1, "cuello")
    tl, tw, td = sp["tail"]
    t0 = Vector((0, L * 0.5, zc + H * 0.3))
    d = math.radians(td)
    t1 = t0 + Vector((0, math.cos(d), -math.sin(d))) * tl
    rig.add("cola", t0, t1, "cuerpo")
    for side, sx in (("izq", 1), ("der", -1)):
        for end, sy in (("del", -1), ("tra", 1)):
            x = sx * (W * 0.5 - lw * 0.55); y = sy * (L * 0.5 - lw * 0.9)
            rig.add("pata_%s_%s_sup" % (end, side), (x, y, zb + H * 0.25), (x, y, lo), "cuerpo")
            rig.add("pata_%s_%s_inf" % (end, side), (x, y, lo), (x, y, 0.0), "pata_%s_%s_sup" % (end, side))
    rig.build()
    C = sp["colors"]
    # cuerpo
    rig.seg("cuerpo", (0, L * 0.5, zc), (0, -L * 0.5, zc), W, H, C["body"], 0.03)
    if sp.get("chest"):
        rig.box("cuerpo", (0, -L * 0.36, zc - H * 0.08), (W * 0.82, L * 0.3, H * 0.9), C.get("belly", C["body"]), 0.02)
    # cuello y cabeza
    rig.seg("cuello", n0 + (n0 - n1).normalized() * 0.03, n1 + (n1 - n0).normalized() * nw * 0.3, nw, nw * 1.05, C.get("neck", C["body"]), 0.02)
    hc = (n1 + h1) / 2
    rig.box("cabeza", hc, (hw, hl, hh), C.get("head", C["body"]), 0.02)
    sn = sp.get("snout")
    if sn:
        rig.box("cabeza", h1 + Vector((0, -sn[0] * 0.3, -hh * 0.18)), (sn[1], sn[0], sn[2]), C.get("snout", C.get("head", C["body"])), 0.012)
        for s in (1, -1):   # fosas nasales
            rig.box("cabeza", h1 + Vector((s * sn[1] * 0.22, -sn[0] * 0.8, -hh * 0.14)), (sn[1] * 0.16, 0.012, sn[2] * 0.16), (0.12, 0.08, 0.07), 0.002)
    for s in (1, -1):
        # Ojos en la superficie del costado, hacia el frente (antes quedaban adentro).
        es = max(0.016, hh * 0.09)
        rig.box("cabeza", hc + Vector((s * (hw * 0.5 + 0.003), -hl * 0.2, hh * 0.16)), (0.012, es * 1.2, es * 1.3), (0.08, 0.06, 0.05), 0.002)
        e = sp.get("ears")
        if e:
            rig.box("cabeza", hc + Vector((s * (hw * 0.5 + e[0] * 0.3), hl * 0.18, hh * 0.42)), (e[0], e[1], e[2]), C.get("ear", C.get("head", C["body"])), 0.006,
                    rot=(0, s * math.radians(e[3]), 0))
        hn = sp.get("horns")
        if hn:
            base = hc + Vector((s * hw * 0.32, hl * 0.25, hh * 0.5))
            rig.seg("cabeza", base, base + Vector((s * hn[0], hn[1], hn[2])), hn[3], hn[3], C.get("horn", (0.85, 0.8, 0.68)), 0.006)
    # cola
    rig.seg("cola", t0, t1, tw, tw, C.get("tail", C["body"]), 0.008, flare=sp.get("tail_flare", 1.0))
    # patas
    for side, sx in (("izq", 1), ("der", -1)):
        for end, sy in (("del", -1), ("tra", 1)):
            x = sx * (W * 0.5 - lw * 0.55); y = sy * (L * 0.5 - lw * 0.9)
            leg = C.get("leg", C["body"])
            rig.seg("pata_%s_%s_sup" % (end, side), (x, y, zb + H * 0.3), (x, y, lo - 0.01), lw * 1.1, lw * 1.15, C.get("thigh", leg), 0.012)
            hoof = sp.get("hoof", 0.06)
            rig.seg("pata_%s_%s_inf" % (end, side), (x, y, lo + 0.01), (x, y, hoof), lw, lw, leg, 0.01)
            rig.box("pata_%s_%s_inf" % (end, side), (x, y - lw * 0.08, hoof * 0.5), (lw * 1.1, lw * 1.25, hoof), C.get("hoof", (0.18, 0.13, 0.1)), 0.006)
    extra = sp.get("extra")
    if extra: extra(rig, sp, locals())
    rig.finish()
    quad_actions(rig, sp)
    return rig

# Detalles por especie (manchas, lana, crin, barba, collar, yugo…)
def vaca_extra(rig, sp, v):
    L, H, W, zc = sp["body"][0], sp["body"][1], sp["body"][2], sp["zc"]
    white = (0.95, 0.93, 0.88)
    # Manchas irregulares: cada una, tres rectángulos encimados (uno solo parecía ventana).
    for (yy, zz, s, w, h) in ((-0.2, 0.1, 1, 0.38, 0.3), (0.38, -0.06, 1, 0.34, 0.36), (0.12, 0.12, -1, 0.44, 0.28), (-0.42, -0.08, -1, 0.24, 0.26)):
        x = s * W * 0.5
        rig.box("cuerpo", (x, yy, zc + zz), (0.02, w, h), white, 0.004)
        rig.box("cuerpo", (x, yy + w * 0.35, zc + zz + h * 0.32), (0.022, w * 0.5, h * 0.55), white, 0.004)
        rig.box("cuerpo", (x, yy - w * 0.38, zc + zz - h * 0.3), (0.022, w * 0.45, h * 0.5), white, 0.004)
    rig.box("cuerpo", (0.05, -0.05, zc + H * 0.5), (W * 0.55, 0.42, 0.02), white, 0.004)
    rig.box("cuerpo", (-0.08, 0.12, zc + H * 0.5), (W * 0.35, 0.3, 0.022), white, 0.004)
    rig.box("cuerpo", (0, L * 0.22, zc - H * 0.55), (0.24, 0.22, 0.12), (0.93, 0.68, 0.66), 0.01)   # ubre

def oveja_extra(rig, sp, v):
    L, H, W, zc = sp["body"][0], sp["body"][1], sp["body"][2], sp["zc"]
    wool = sp["colors"]["body"]
    wool2 = tuple(c * 0.95 for c in wool)
    import random
    rnd = random.Random(3)
    # Motas de lana de distintos tamaños, salpicadas (en filas parecía un radiador).
    for _ in range(34):
        side = rnd.choice(("izq", "der", "arriba"))
        y = rnd.uniform(-L * 0.42, L * 0.42)
        sz = rnd.uniform(0.11, 0.19)
        if side == "arriba":
            c = (rnd.uniform(-W * 0.32, W * 0.32), y, zc + H * 0.5)
        else:
            sx = 1 if side == "izq" else -1
            c = (sx * W * 0.5, y, zc + rnd.uniform(-H * 0.32, H * 0.38))
        rig.box("cuerpo", c, (sz, sz * rnd.uniform(0.9, 1.3), sz * rnd.uniform(0.8, 1.1)), rnd.choice((wool, wool2)), 0.03)
    rig.box("cabeza", v["hc"] + Vector((0, sp["head"][0] * 0.25, sp["head"][2] * 0.5)), (sp["head"][1] * 1.05, sp["head"][0] * 0.5, 0.07), wool, 0.02)

def caballo_extra(rig, sp, v):
    n0, n1, hc = v["n0"], v["n1"], v["hc"]
    mane = sp["colors"]["mane"]
    for i in range(5):
        t = i / 4.0
        p = n0.lerp(n1, t) + Vector((0, 0.06, 0.1))
        rig.box("cuello", p, (0.07, 0.12, 0.16), mane, 0.01)
    rig.box("cabeza", hc + Vector((0, 0.08, sp["head"][2] * 0.55)), (0.08, 0.12, 0.08), mane, 0.008)   # copete
    leather = (0.28, 0.17, 0.1)
    for s in (1, -1):
        rig.box("cabeza", hc + Vector((s * sp["head"][1] * 0.52, -0.02, -0.02)), (0.015, sp["head"][0] * 0.95, 0.035), leather, 0.003)   # cabezada
    rig.seg("cuello", hc + Vector((sp["head"][1] * 0.55, -0.12, -0.06)), n0 + Vector((sp["body"][2] * 0.3, 0.1, -0.05)), 0.018, 0.018, leather, 0.002)  # riendas
    rig.seg("cuello", hc + Vector((-sp["head"][1] * 0.55, -0.12, -0.06)), n0 + Vector((-sp["body"][2] * 0.3, 0.1, -0.05)), 0.018, 0.018, leather, 0.002)

def buey_extra(rig, sp, v):
    n0 = v["n0"]
    wood = (0.45, 0.32, 0.2)
    rig.box("cuello", n0 + Vector((0, -0.06, 0.22)), (0.95, 0.12, 0.1), wood, 0.012)    # yugo
    for s in (1, -1):
        rig.box("cuello", n0 + Vector((s * 0.22, -0.06, 0.08)), (0.04, 0.04, 0.26), wood, 0.006)

def cabra_extra(rig, sp, v):
    hc, h1 = v["hc"], v["h1"]
    rig.box("cabeza", h1 + Vector((0, 0.03, -sp["head"][2] * 0.6)), (0.05, 0.05, 0.1), (0.85, 0.82, 0.75), 0.006)   # barba

def perro_extra(rig, sp, v):
    n0, n1 = v["n0"], v["n1"]
    rig.box("cuello", n0.lerp(n1, 0.55), (sp["neck"][1] * 1.25, sp["neck"][1] * 1.15, 0.04), (0.55, 0.16, 0.12), 0.006)   # collar

def cerdo_extra(rig, sp, v):
    t1 = v["t1"]
    rig.box("cola", t1 + Vector((0, 0.02, 0.03)), (0.035, 0.035, 0.035), sp["colors"]["body"], 0.005)

SPECIES = {
    "vaca": dict(body=(1.6, 0.74, 0.66), legs=(0.3, 0.3, 0.15), neck=(0.3, 0.3, 22), head=(0.42, 0.3, 0.32),
                 snout=(0.14, 0.26, 0.2), ears=(0.12, 0.05, 0.08, 20), horns=(0.12, -0.04, 0.1, 0.045), tail=(0.6, 0.045, 75),
                 tail_flare=1.6, chest=False, graze=60, swing=20, bend=28,
                 colors=dict(body=(0.55, 0.34, 0.2), head=(0.93, 0.9, 0.84), snout=(0.93, 0.7, 0.67), leg=(0.55, 0.34, 0.2),
                             hoof=(0.2, 0.15, 0.12), horn=(0.86, 0.82, 0.7)), extra=vaca_extra),
    "buey": dict(body=(1.72, 0.8, 0.74), legs=(0.3, 0.3, 0.17), neck=(0.28, 0.34, 15), head=(0.44, 0.32, 0.34),
                 snout=(0.12, 0.28, 0.2), ears=(0.12, 0.05, 0.08, 15), horns=(0.34, -0.06, 0.12, 0.05), tail=(0.62, 0.05, 78),
                 tail_flare=1.5, graze=55, swing=18, bend=26,
                 colors=dict(body=(0.46, 0.3, 0.19), head=(0.42, 0.27, 0.17), snout=(0.28, 0.2, 0.16), hoof=(0.18, 0.13, 0.1),
                             horn=(0.88, 0.84, 0.72)), extra=buey_extra),
    "caballo": dict(body=(1.5, 0.6, 0.52), legs=(0.45, 0.44, 0.13), neck=(0.58, 0.32, 55), head=(0.6, 0.25, 0.3),
                    snout=(0.16, 0.2, 0.2), ears=(0.05, 0.04, 0.11, 0), tail=(0.66, 0.1, 62), tail_flare=1.5,
                    graze=70, swing=26, bend=40, bob=0.025,
                    colors=dict(body=(0.36, 0.21, 0.13), head=(0.36, 0.21, 0.13), snout=(0.26, 0.16, 0.11), tail=(0.16, 0.11, 0.08),
                                mane=(0.16, 0.11, 0.08), hoof=(0.14, 0.11, 0.09)), extra=caballo_extra),
    "oveja": dict(body=(0.9, 0.56, 0.6), legs=(0.17, 0.2, 0.08), neck=(0.14, 0.22, 30), head=(0.26, 0.2, 0.22),
                  snout=(0.08, 0.16, 0.13), ears=(0.1, 0.04, 0.05, 50), tail=(0.12, 0.08, 70), graze=60, swing=26, bend=30,
                  colors=dict(body=(0.93, 0.9, 0.83), head=(0.86, 0.82, 0.74), snout=(0.8, 0.74, 0.66), leg=(0.32, 0.27, 0.22),
                              ear=(0.86, 0.82, 0.74), hoof=(0.16, 0.13, 0.1)), extra=oveja_extra),
    "cabra": dict(body=(0.85, 0.42, 0.36), legs=(0.26, 0.24, 0.07), neck=(0.26, 0.15, 52), head=(0.28, 0.15, 0.18),
                  snout=(0.08, 0.12, 0.11), ears=(0.09, 0.03, 0.04, 35), horns=(0.05, 0.14, 0.12, 0.035), tail=(0.12, 0.05, -30),
                  graze=65, swing=26, bend=34,
                  colors=dict(body=(0.74, 0.67, 0.56), head=(0.78, 0.72, 0.62), snout=(0.7, 0.64, 0.55), hoof=(0.2, 0.16, 0.13),
                              horn=(0.55, 0.5, 0.42)), extra=cabra_extra),
    "cerdo": dict(body=(0.86, 0.46, 0.5), legs=(0.12, 0.12, 0.09), neck=(0.08, 0.36, 8), head=(0.26, 0.3, 0.28),
                  snout=(0.08, 0.16, 0.13), ears=(0.1, 0.03, 0.09, 40), tail=(0.1, 0.03, 20), graze=40, swing=24, bend=20,
                  colors=dict(body=(0.92, 0.7, 0.66), snout=(0.88, 0.58, 0.56), hoof=(0.42, 0.3, 0.28)), extra=cerdo_extra),
    "perro": dict(body=(0.62, 0.26, 0.26), legs=(0.17, 0.18, 0.07), neck=(0.17, 0.14, 55), head=(0.22, 0.18, 0.18),
                  snout=(0.12, 0.1, 0.09), ears=(0.05, 0.03, 0.08, 0), tail=(0.26, 0.04, -40), sits=True, graze=45,
                  swing=30, bend=36, hoof=0.035, chest=True,
                  colors=dict(body=(0.74, 0.52, 0.3), belly=(0.9, 0.82, 0.68), head=(0.74, 0.52, 0.3), snout=(0.9, 0.82, 0.68),
                              hoof=(0.3, 0.22, 0.16), ear=(0.6, 0.4, 0.22)), extra=perro_extra),
    "gato": dict(body=(0.42, 0.16, 0.15), legs=(0.065, 0.065, 0.05), neck=(0.05, 0.1, 60), head=(0.12, 0.15, 0.13),
                 snout=(0.02, 0.06, 0.035), ears=(0.045, 0.02, 0.055, 12), tail=(0.36, 0.03, -60), sits=True, graze=40,
                 swing=30, bend=36, hoof=0.02,
                 colors=dict(body=(0.56, 0.5, 0.44), head=(0.6, 0.54, 0.47), snout=(0.85, 0.8, 0.74), hoof=(0.5, 0.45, 0.4))),
}

# ── Salvajes: ciervo, cierva, lobo ─────────────────────────────────────────
def astas(rig, sp, v):
    hc, hl, hh = v["hc"], sp["head"][0], sp["head"][2]
    antler = (0.8, 0.72, 0.58)
    for s_ in (1, -1):
        base = hc + Vector((s_ * 0.06, hl * 0.2, hh * 0.5))
        top = base + Vector((s_ * 0.16, 0.12, 0.34))
        rig.seg("cabeza", base, top, 0.035, 0.035, antler, 0.005)
        for t, d in ((0.35, (0.0, -0.12, 0.1)), (0.7, (s_ * 0.05, -0.1, 0.12)), (1.0, (s_ * 0.1, 0.04, 0.1))):
            p0 = base.lerp(top, t)
            rig.seg("cabeza", p0, p0 + Vector(d), 0.026, 0.026, antler, 0.004)

def lobo_extra(rig, sp, v):
    L, H, zc = sp["body"][0], sp["body"][1], sp["zc"]
    rig.box("cuerpo", (0, 0.0, zc + H * 0.5), (sp["body"][2] * 0.5, L * 0.8, 0.03), (0.32, 0.31, 0.3), 0.004)   # lomo oscuro
    n0, n1 = v["n0"], v["n1"]
    rig.box("cuello", n0.lerp(n1, 0.4), (sp["neck"][1] * 1.35, sp["neck"][1] * 1.2, sp["neck"][1] * 1.2), (0.56, 0.55, 0.52), 0.02)   # gorguera

SPECIES.update({
    "ciervo": dict(body=(1.1, 0.55, 0.42), legs=(0.45, 0.42, 0.08), neck=(0.42, 0.17, 62), head=(0.32, 0.16, 0.18),
                   snout=(0.1, 0.12, 0.11), ears=(0.1, 0.03, 0.06, 40), tail=(0.1, 0.06, -25), chest=True, graze=72,
                   swing=26, bend=40, bob=0.03, hoof=0.04,
                   colors=dict(body=(0.58, 0.4, 0.24), belly=(0.86, 0.8, 0.7), head=(0.6, 0.42, 0.26), snout=(0.36, 0.26, 0.18),
                               tail=(0.92, 0.9, 0.86), hoof=(0.2, 0.15, 0.12)), extra=astas),
    "cierva": dict(body=(1.0, 0.5, 0.38), legs=(0.42, 0.4, 0.075), neck=(0.4, 0.15, 62), head=(0.3, 0.15, 0.17),
                   snout=(0.1, 0.11, 0.1), ears=(0.11, 0.03, 0.065, 40), tail=(0.1, 0.06, -25), chest=True, graze=72,
                   swing=26, bend=40, bob=0.03, hoof=0.04,
                   colors=dict(body=(0.64, 0.46, 0.28), belly=(0.88, 0.82, 0.72), head=(0.66, 0.48, 0.3), snout=(0.38, 0.28, 0.2),
                               tail=(0.92, 0.9, 0.86), hoof=(0.2, 0.15, 0.12))),
    "lobo": dict(body=(0.95, 0.42, 0.34), legs=(0.3, 0.28, 0.08), neck=(0.2, 0.2, 35), head=(0.26, 0.2, 0.2),
                 snout=(0.18, 0.11, 0.09), ears=(0.07, 0.03, 0.13, 0), tail=(0.42, 0.1, 30), tail_flare=1.4, chest=True,
                 graze=50, swing=30, bend=38, hoof=0.035,
                 colors=dict(body=(0.48, 0.47, 0.45), belly=(0.72, 0.7, 0.66), head=(0.5, 0.49, 0.47), snout=(0.56, 0.55, 0.53),
                             tail=(0.42, 0.41, 0.4), hoof=(0.25, 0.24, 0.23)), extra=lobo_extra),
})

# ── Gallina ────────────────────────────────────────────────────────────────
def gallina():
    rig = Rig("gallina")
    zc = 0.24
    rig.add("cuerpo", (0, 0.08, zc), (0, -0.08, zc))
    rig.add("cuello", (0, -0.07, zc + 0.06), (0, -0.1, zc + 0.16), "cuerpo")
    rig.add("cabeza", (0, -0.1, zc + 0.16), (0, -0.16, zc + 0.18), "cuello")
    rig.add("cola", (0, 0.1, zc + 0.04), (0, 0.16, zc + 0.14), "cuerpo")
    for side, sx in (("izq", 1), ("der", -1)):
        rig.add("ala_" + side, (sx * 0.1, -0.04, zc + 0.04), (sx * 0.11, 0.1, zc), "cuerpo")
        rig.add("pata_%s_sup" % side, (sx * 0.05, 0.01, zc - 0.06), (sx * 0.05, 0.02, 0.07), "cuerpo")
        rig.add("pata_%s_inf" % side, (sx * 0.05, 0.02, 0.07), (sx * 0.05, 0.0, 0.0), "pata_%s_sup" % side)
    rig.build()
    brown, light, beak, red, legc = (0.62, 0.4, 0.22), (0.78, 0.56, 0.32), (0.92, 0.66, 0.2), (0.78, 0.15, 0.12), (0.9, 0.62, 0.22)
    rig.box("cuerpo", (0, 0.0, zc), (0.2, 0.28, 0.2), brown, 0.02)
    rig.box("cuerpo", (0, -0.08, zc - 0.02), (0.17, 0.12, 0.17), light, 0.015)          # pechuga
    rig.box("cuello", (0, -0.09, zc + 0.12), (0.1, 0.09, 0.14), brown, 0.012)
    rig.box("cabeza", (0, -0.12, zc + 0.19), (0.09, 0.1, 0.09), brown, 0.01)
    rig.box("cabeza", (0, -0.185, zc + 0.185), (0.04, 0.05, 0.03), beak, 0.004)
    rig.box("cabeza", (0, -0.12, zc + 0.25), (0.025, 0.08, 0.05), red, 0.004)            # cresta
    rig.box("cabeza", (0, -0.175, zc + 0.15), (0.025, 0.02, 0.04), red, 0.003)           # barbilla
    for s in (1, -1):
        rig.box("cabeza", (s * 0.046, -0.14, zc + 0.2), (0.01, 0.018, 0.018), (0.08, 0.06, 0.05), 0.002)
        rig.box("ala_" + ("izq" if s > 0 else "der"), (s * 0.105, 0.02, zc + 0.01), (0.03, 0.18, 0.13), (0.52, 0.32, 0.17), 0.01)
        side = "izq" if s > 0 else "der"
        rig.seg("pata_%s_sup" % side, (s * 0.05, 0.01, zc - 0.07), (s * 0.05, 0.02, 0.07), 0.035, 0.035, light, 0.006)
        rig.seg("pata_%s_inf" % side, (s * 0.05, 0.02, 0.075), (s * 0.05, 0.0, 0.012), 0.018, 0.018, legc, 0.003)
        rig.box("pata_%s_inf" % side, (s * 0.05, -0.02, 0.008), (0.05, 0.07, 0.016), legc, 0.003)
    rig.box("cola", (0, 0.15, zc + 0.11), (0.06, 0.06, 0.16), (0.42, 0.26, 0.14), 0.01)
    rig.finish()
    legs = ["pata_izq", "pata_der"]
    new_action(rig, "quieto")
    for f, yaw in ((0, 0), (10, 25), (14, 25), (26, -20), (30, -20), (40, 0), (48, 0)):
        key(rig, f, {"cabeza": (q(rig, "cabeza", Z, yaw), None)})
    def walk(name, n, amp, flap):
        new_action(rig, name)
        for i, f in enumerate([0, n // 4, n // 2, 3 * n // 4, n]):
            ph = [1, 0, -1, 0, 1][i]
            poses = {"pata_izq_sup": (q(rig, "pata_izq_sup", X, amp * ph), None),
                     "pata_der_sup": (q(rig, "pata_der_sup", X, -amp * ph), None),
                     "cuello": (q(rig, "cuello", X, 12 if i in (0, 2, 4) else -6), None),
                     "cuerpo": (None, loc(rig, "cuerpo", (0, 0, 0.012 if i in (1, 3) else 0)))}
            if flap:
                fl = flap if i % 2 == 0 else -flap * 0.3
                poses["ala_izq"] = (q(rig, "ala_izq", Y, -fl), None)
                poses["ala_der"] = (q(rig, "ala_der", Y, fl), None)
            key(rig, f, poses)
    walk("caminar", 16, 30, 0)
    walk("correr", 10, 45, 45)
    new_action(rig, "comer")
    for f, d in ((0, 0), (5, 1), (8, 0.4), (11, 1), (16, 0), (24, 0)):
        key(rig, f, {"cuerpo": (q(rig, "cuerpo", X, 25 * d), None), "cuello": (q(rig, "cuello", X, 45 * d), None)})
    new_action(rig, "morir")
    key(rig, 0, {"cuerpo": (None, None)})
    key(rig, 14, {"cuerpo": (q(rig, "cuerpo", Y, 90), loc(rig, "cuerpo", (0, 0, -0.14)))})
    key(rig, 24, {"cuerpo": (q(rig, "cuerpo", Y, 90), loc(rig, "cuerpo", (0, 0, -0.14)))})
    return rig

# ── Carro (para el buey) ───────────────────────────────────────────────────
def carro():
    rig = Rig("carro")
    rig.add("caja", (0, 0.5, 0.55), (0, -0.5, 0.55))
    rig.add("rueda_izq", (0.62, 0.15, 0.36), (0.72, 0.15, 0.36), "caja")
    rig.add("rueda_der", (-0.62, 0.15, 0.36), (-0.72, 0.15, 0.36), "caja")
    rig.build()
    wood, dark = (0.55, 0.38, 0.22), (0.36, 0.24, 0.14)
    rig.box("caja", (0, 0.1, 0.55), (1.0, 1.5, 0.08), wood, 0.012)
    for s in (1, -1):
        rig.box("caja", (s * 0.48, 0.1, 0.72), (0.06, 1.5, 0.3), wood, 0.01)
        rig.seg("caja", (s * 0.18, -0.6, 0.55), (s * 0.12, -1.9, 0.62), 0.07, 0.07, dark, 0.01)        # varas
    rig.box("caja", (0, 0.84, 0.72), (1.0, 0.06, 0.3), wood, 0.01)
    for s, side in ((1, "izq"), (-1, "der")):
        # Rueda maciza de ocho lados, con llanta oscura y cubo (los rayos sueltos no se leían).
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.34, depth=0.07, location=(s * 0.62, 0.15, 0.36), rotation=(0, math.pi / 2, 0))
        rig._finish(bpy.context.active_object, "rueda_" + side, dark, 0.012)
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.27, depth=0.08, location=(s * 0.62, 0.15, 0.36), rotation=(0, math.pi / 2, 0))
        rig._finish(bpy.context.active_object, "rueda_" + side, wood, 0.01)
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.07, depth=0.16, location=(s * 0.62, 0.15, 0.36), rotation=(0, math.pi / 2, 0))
        rig._finish(bpy.context.active_object, "rueda_" + side, dark, 0.006)
    for (x, y) in ((0.22, 0.4), (-0.22, 0.4), (0.0, -0.15)):          # barriles
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.16, depth=0.36, location=(x, y, 0.78))
        o = bpy.context.active_object; rig._finish(o, "caja", (0.5, 0.34, 0.2), 0.01)
        rig.box("caja", (x, y, 0.88), (0.34, 0.34, 0.03), (0.3, 0.3, 0.3), 0.004)
    rig.finish()
    new_action(rig, "rodar")
    for f, a in ((0, 0), (24, 180), (48, 360)):
        key(rig, f, {"rueda_izq": (q(rig, "rueda_izq", X, -a), None), "rueda_der": (q(rig, "rueda_der", X, -a), None)})
    return rig

# ── Exportar y foto ────────────────────────────────────────────────────────
def export(rig):
    o = rig.obj
    if o.animation_data: o.animation_data.action = None
    for pb in o.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True); rig.body.select_set(True)
    bpy.context.view_layer.objects.active = o
    path = os.path.join(OUT, rig.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False)
    tris = sum(len(p.vertices) - 2 for p in rig.body.data.polygons)
    print("ANIMAL", rig.name, "triangulos", tris, "acciones", [a.name for a in bpy.data.actions], "->", path)

def photo(rig, size):
    sc = bpy.context.scene
    try: sc.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception: sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 700; sc.render.resolution_y = 700
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.68, 0.72, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, 0))
    fm = bpy.data.materials.new("suelo"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.36, 0.33, 0.28, 1)
    bpy.context.active_object.data.materials.append(fm)
    bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
    sun.data.energy = 3.0; sun.data.color = (1.0, 0.93, 0.82); sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    k = size
    bpy.ops.object.camera_add(location=(1.25 * k, -1.9 * k, 1.05 * k)); cam = bpy.context.active_object
    sc.camera = cam
    tgt = Vector((0, -0.1 * k, 0.38 * k))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    o = rig.obj
    act = bpy.data.actions.get("quieto") or bpy.data.actions.get("rodar")
    if act:
        o.animation_data.action = act
        if hasattr(o.animation_data, "action_slot") and len(getattr(act, "slots", [])) > 0:
            o.animation_data.action_slot = act.slots[0]
    sc.frame_set(1)
    sc.render.filepath = os.path.join(OUT, "foto_" + rig.name + ".png")
    bpy.ops.render.render(write_still=True)
    print("FOTO", sc.render.filepath)

ALL = list(SPECIES.keys()) + ["gallina", "carro"]
SIZE = {"ciervo": 2.0, "cierva": 1.9, "lobo": 1.5, "vaca": 2.2, "buey": 2.4, "caballo": 2.5, "oveja": 1.4, "cabra": 1.4, "cerdo": 1.2, "perro": 1.0, "gato": 0.62, "gallina": 0.55, "carro": 2.6}
for name in (ONLY or ALL):
    reset()
    if name == "gallina": rig = gallina()
    elif name == "carro": rig = carro()
    else:
        sp = dict(SPECIES[name]); sp["name"] = name
        rig = quadruped(sp)
    export(rig)
    if RENDER: photo(rig, SIZE[name])
print("ANIMALES_LISTO")
