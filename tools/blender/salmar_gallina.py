# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la gallina (docs/referencias/animales/gallinero_1.jpg: las gallinas de los paneles Chicken
#  coop, The keeper at work y Winter, y la del ícono). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_gallina.py -- <carpeta_salida> [render]
#        … -- assets/animals render      deja assets/animals/gallina.glb y, con "render", las fotos (una
#        hoja de cuadros por animación, tira_<animación>.png, y las de presentación) en /tmp/salmar_gallina_render/.
#
#  El método es el de la fauna (salmar_fauna.py), achicado a un bípedo:
#   - Facetado: cortes de 6 a 8 puntos, planos grandes, un tono por material.
#   - Un esqueleto de verdad (12 huesos): cuerpo (la raíz, en la cadera), cola, cuello, cabeza, las dos
#     alas y por pata muslo (la pata emplumada), caña (la amarilla) y pie (los dedos). Cada pieza facetada
#     va entera a UN hueso (sin grietas que esconder: las juntas quedan metidas adentro del cuerpo).
#   - Las patas con IK de dos huesos cuadro por cuadro: el corvejón (la junta que se ve) dobla para atrás,
#     como en las gallinas de verdad. Apoyado, el pie va para atrás justo a la velocidad del cuerpo.
#  Contrato con el juego:
#   - Mira a −Y de Blender (+Z en Godot), el origen en el suelo entre los pies, metros. Alto ~0,40 m (la
#     punta de la cresta).
#   - Animaciones (nombres exactos): "quieto" (bucle, la cabeza mira de a ratos), "caminar" (bucle, el
#     cabeceo de las gallinas), "picotear" (bucle, dos picotazos al suelo), "aletear" (una vez, un aleteo
#     corto) y "morir" (una vez, termina echada de costado). Las de una vez arrancan en la pose del cuadro 0
#     de "quieto"; aletear termina en ella y morir termina acostada.
#   - "caminar" no patina a V = 0,24 m/s (16 cuadros de 24 por segundo, 0,16 m por ciclo, los dos pies).
#     El juego mueve el nodo a esa velocidad (o escala la animación en proporción).
#   - Materiales (nombres exactos, para que el juego tiña cada gallina): "Pluma" (todo el plumaje: marrón
#     cálido por defecto; el juego lo pasa a blanco o a negro moteado), "Cresta" (la cresta y la barbilla,
#     rojas), "Pico" (amarillo), "Pata" (las cañas y los dedos, amarillo anaranjado) y "Ojo" (negro).
#   - Sin gallinas en gallinero.glb: el juego las pone sueltas, con este modelo.
#  No depende de ningún otro script: lo que se usa de salmar_fauna.py está copiado acá.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, Quaternion

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/salmar_gallina"
RENDER = "render" in argv[1:]
FOTOS = "/tmp/salmar_gallina_render"
NAME = "gallina"
FPS = 24        # las animaciones se piensan en cuadros de 24 por segundo...
SUB = 2         # ...y se clavan en medios cuadros (el archivo va a 48), como la fauna
OUT_FPS = FPS * SUB
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
LEGS = ("izq", "der")
LOOPS = ("quieto", "caminar", "picotear")

PALETTE = {
    "Pluma": (0.62, 0.34, 0.15),    # marrón cálido (el juego lo tiñe)
    "Cresta": (0.80, 0.12, 0.08),
    "Pico": (0.93, 0.72, 0.22),
    "Pata": (0.93, 0.62, 0.20),
    "Ojo": (0.06, 0.05, 0.05),
}
ARM = None
PARTS, MATS, REST, LEN, LAST_Q = [], {}, {}, {}, {}
SPEEDS, STANCE = {}, {}
DEFICIT = [0.0]

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.5 if n in ("Ojo", "Pico") else 0.92
    MATS[n] = m; return m

# ── El esqueleto (reposo): (cabeza, cola, padre) ─────────────────────────────
HIP_X = 0.042
BONES = {
    "cuerpo": ((0, 0.03, 0.19), (0, -0.09, 0.21), None),
    "cola": ((0, 0.12, 0.24), (0, 0.19, 0.34), "cuerpo"),
    "cuello": ((0, -0.095, 0.25), (0, -0.122, 0.325), "cuerpo"),
    "cabeza": ((0, -0.122, 0.325), (0, -0.175, 0.345), "cuello"),
    "ala_izq": ((0.08, -0.07, 0.235), (0.088, 0.10, 0.215), "cuerpo"),
    "ala_der": ((-0.08, -0.07, 0.235), (-0.088, 0.10, 0.215), "cuerpo"),
}
for leg, s in (("izq", 1.0), ("der", -1.0)):
    S = (s * HIP_X, 0.0, 0.155); H = (s * HIP_X, 0.035, 0.085); F = (s * HIP_X, 0.0, 0.01); T = (s * HIP_X, -0.055, 0.01)
    BONES["muslo_" + leg] = (S, H, "cuerpo")
    BONES["cana_" + leg] = (H, F, "muslo_" + leg)
    BONES["pie_" + leg] = (F, T, "cana_" + leg)
PIV = Vector((0, 0.01, 0.16))   # donde gira el cuerpo (la cadera)

def build_rig():
    arm = bpy.data.objects.new(NAME, bpy.data.armatures.new(NAME))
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

# ── Las piezas: cada una entera a un hueso ────────────────────────────────────
def part(name, verts, faces, mat, bone):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = False
    g = o.vertex_groups.new(name=bone); g.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    PARTS.append(o)
    return o

def rings_vf(rings, cap0=True, cap1=True):
    n = len(rings[0]); verts = [v for r in rings for v in r]; faces = []
    for i in range(len(rings) - 1):
        for k in range(n):
            a = i * n + k; b = i * n + (k + 1) % n
            faces.append((a, b, b + n, a + n))
    if cap0: faces.append(tuple(range(n - 1, -1, -1)))
    if cap1: faces.append(tuple((len(rings) - 1) * n + k for k in range(n)))
    return verts, faces

def tube_vf(pts, radii, sides=6, sx=1.0, sy=1.0, ref=(1, 0, 0), rot0=None):
    """Un caño facetado por la polilínea `pts` (un radio por punto); sx/sy lo aplastan."""
    pts = [Vector(p) for p in pts]; n = len(pts)
    if not isinstance(radii, (list, tuple)): radii = [radii] * n
    rings, prev = [], None
    a0 = math.pi / sides if rot0 is None else rot0
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        r0 = Vector(ref) if prev is None else prev
        if abs(r0.dot(t)) > 0.95: r0 = Vector((0, 0, 1)) if abs(t.z) < 0.95 else Vector((0, 1, 0))
        N = (r0 - r0.dot(t) * t).normalized(); B = t.cross(N); prev = N
        rings.append([p + radii[i] * (math.cos(math.tau * k / sides + a0) * sx * N + math.sin(math.tau * k / sides + a0) * sy * B) for k in range(sides)])
    return rings_vf(rings)

def oct_ring(y, zc, rx, rz, top=1.0, n=8, x0=0.0):
    """Un corte de 8 puntos del cuerpo: `top` achata o levanta la mitad de arriba."""
    out = []
    for k in range(n):
        a = math.tau * k / n + math.pi / n
        z = math.sin(a) * rz * (top if math.sin(a) > 0 else 1.0)
        out.append(Vector((x0 + math.cos(a) * rx, y, zc + z)))
    return out

def prism_vf(outline, axis, depth):
    """Un perfil plano (puntos) extruido `depth` a lo largo de `axis` (centrado)."""
    a = Vector(axis).normalized() * depth / 2
    n = len(outline)
    verts = [Vector(p) - a for p in outline] + [Vector(p) + a for p in outline]
    faces = [tuple(range(n - 1, -1, -1)), tuple(n + k for k in range(n))]
    for k in range(n): faces.append((k, (k + 1) % n, n + (k + 1) % n, n + k))
    return verts, faces

def build_mesh():
    # el cuerpo: gordo de pecho (bajo adelante), el lomo que sube atrás hacia la cola
    rings = [oct_ring(-0.150, 0.228, 0.030, 0.034),
             oct_ring(-0.122, 0.208, 0.066, 0.074, 0.9),
             oct_ring(-0.065, 0.196, 0.088, 0.086, 0.95),
             oct_ring(0.005, 0.200, 0.090, 0.084, 1.0),
             oct_ring(0.070, 0.214, 0.078, 0.072, 1.0),
             oct_ring(0.120, 0.236, 0.055, 0.054, 1.0),
             oct_ring(0.155, 0.258, 0.026, 0.030, 1.0)]
    part("cuerpo", *rings_vf(rings), "Pluma", "cuerpo")
    # la cola: un abanico de cinco plumas largas que suben y se abren (de la rabadilla para arriba y atrás)
    for k, (dx, h, lean) in enumerate(((-0.03, 0.11, -0.25), (-0.014, 0.13, -0.1), (0.0, 0.14, 0.0), (0.014, 0.13, 0.1), (0.03, 0.11, 0.25))):
        b0 = Vector((dx * 0.6, 0.115, 0.235))
        tip = Vector((dx + lean * 0.06, 0.19 + abs(dx) * 0.5, 0.235 + h))
        mid = b0.lerp(tip, 0.5) + Vector((0, 0.025, 0.0))
        part("cola", *tube_vf([b0, mid, tip], [0.022, 0.018, 0.004], 4, sx=0.35, sy=1.0, ref=(1, 0, 0)), "Pluma", "cola")
    # el cuello: grueso abajo (la gorguera), metido en el pecho
    part("cuello", *tube_vf([(0, -0.08, 0.215), (0, -0.105, 0.27), (0, -0.124, 0.33)], [0.046, 0.036, 0.028], 7, ref=(1, 0, 0)), "Pluma", "cuello")
    # la cabeza: un bloque facetado, más largo que ancho
    hr = [oct_ring(-0.108, 0.343, 0.016, 0.018, 1.0, 6),
          oct_ring(-0.128, 0.347, 0.027, 0.030, 1.0, 6),
          oct_ring(-0.152, 0.345, 0.026, 0.027, 1.0, 6),
          oct_ring(-0.170, 0.341, 0.014, 0.016, 1.0, 6)]
    part("cabeza", *rings_vf(hr), "Pluma", "cabeza")
    # el pico: una pirámide de cuatro caras, un poco caída
    bv = [Vector((0.011, -0.165, 0.346)), Vector((-0.011, -0.165, 0.346)), Vector((-0.009, -0.165, 0.331)), Vector((0.009, -0.165, 0.331)), Vector((0, -0.197, 0.334))]
    part("pico", bv, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], "Pico", "cabeza")
    # la cresta: tres dientes parados sobre la cabeza (el del medio más alto) y una base
    for k, (yc, h) in enumerate(((-0.112, 0.022), (-0.130, 0.034), (-0.149, 0.026))):
        prof = [(0, yc + 0.011, 0.366), (0, yc - 0.011, 0.366), (0, yc - 0.003, 0.366 + h), (0, yc + 0.006, 0.366 + h * 0.92)]
        part("cresta", *prism_vf(prof, X, 0.012), "Cresta", "cabeza")
    part("cresta", *prism_vf([(0, -0.104, 0.36), (0, -0.162, 0.356), (0, -0.160, 0.372), (0, -0.106, 0.372)], X, 0.014), "Cresta", "cabeza")
    # la barbilla: dos gotas rojas colgando bajo el pico
    for sx in (-1, 1):
        part("barbilla", *tube_vf([(sx * 0.006, -0.158, 0.330), (sx * 0.007, -0.161, 0.312), (sx * 0.006, -0.158, 0.298)], [0.008, 0.010, 0.003], 5, ref=(1, 0, 0)), "Cresta", "cabeza")
    # los ojos
    for sx in (-1, 1):
        c = Vector((sx * 0.026, -0.143, 0.352)); r = 0.006
        v = [c + Vector((0, r, 0)), c + Vector((0, 0, r)), c + Vector((0, -r, 0)), c + Vector((0, 0, -r)), c + Vector((sx * 0.004, 0, 0))]
        part("ojo", v, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], "Ojo", "cabeza")
    # las alas: una lámina facetada pegada al costado, del hombro a la punta (que cae hacia atrás)
    for leg, s in (("izq", 1.0), ("der", -1.0)):
        prof = [(-0.075, 0.255), (-0.035, 0.27), (0.03, 0.262), (0.09, 0.245), (0.135, 0.225), (0.105, 0.198), (0.05, 0.17), (-0.02, 0.165), (-0.065, 0.19)]
        top = [Vector((s * 0.096, y, z)) for (y, z) in prof]
        # se curva: el borde de abajo más metido (para que abrace el cuerpo)
        for p in top:
            p.x -= s * max(0.0, 0.22 - p.z) * 0.2
        part("ala_" + leg, *prism_vf(top, X, 0.022), "Pluma", "ala_" + leg)
        # las primarias: una pluma más larga encima, que asoma atrás
        part("ala_" + leg, *tube_vf([(s * 0.092, -0.01, 0.235), (s * 0.094, 0.07, 0.225), (s * 0.09, 0.14, 0.215)], [0.022, 0.02, 0.004], 4, sx=0.3, ref=(1, 0, 0)), "Pluma", "ala_" + leg)
    # las patas: el muslo emplumado, la caña amarilla y los dedos
    for leg, s in (("izq", 1.0), ("der", -1.0)):
        S, H, _ = BONES["muslo_" + leg]; F = BONES["cana_" + leg][1]
        S = Vector(S); H = Vector(H); F = Vector(F)
        part("muslo_" + leg, *tube_vf([S + Vector((0, -0.01, 0.01)), S.lerp(H, 0.55), H + (H - S).normalized() * 0.008], [0.034, 0.026, 0.011], 6, ref=(1, 0, 0)), "Pluma", "muslo_" + leg)
        part("cana_" + leg, *tube_vf([H, F + Vector((0, 0, 0.004))], [0.0085, 0.0075], 5, ref=(1, 0, 0)), "Pata", "cana_" + leg)
        # tres dedos adelante (abiertos en abanico) y uno atrás, chatos, apoyados en z = 0
        for ang, L in ((-0.45, 0.05), (0.0, 0.058), (0.45, 0.05), (math.pi, 0.026)):
            d = Vector((math.sin(ang) * s, -math.cos(ang), 0.0))
            a = F + Vector((0, 0, -0.004)); b = a + d * L + Vector((0, 0, -0.002))
            part("pie_" + leg, *tube_vf([a, b], [0.0065, 0.004], 4, sx=1.0, sy=0.6, ref=(0, 0, 1)), "Pata", "pie_" + leg)

def finish(arm):
    bpy.ops.object.select_all(action="DESELECT")
    for p in PARTS: p.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    m = bpy.context.active_object; m.name = NAME + "_malla"
    m.parent = arm
    am = m.modifiers.new("Armature", "ARMATURE"); am.object = arm
    return m

def cache_rest(arm):
    for b in arm.data.bones:
        REST[b.name] = b.matrix_local.copy(); LEN[b.name] = b.length

# ── Poses (copiado de salmar_fauna.py) ───────────────────────────────────────
def child_pose(Mp, parent, child, q_world=None):
    """La pose de un hueso que cuelga de su padre, girado `q_world` (ejes del animal en reposo) en su cabeza."""
    Mc = Mp @ REST[parent].inverted() @ REST[child]
    if q_world is not None:
        R3 = REST[child].to_3x3()
        Mc = Mc @ (R3.inverted() @ q_world.to_matrix() @ R3).to_4x4()
    return Mc

def aim_pose(Mp, parent, child, head, tail):
    base = (Mp @ REST[parent].inverted() @ REST[child]).to_3x3()
    d0 = (base @ Vector((0, 1, 0))).normalized()
    q = d0.rotation_difference((tail - head).normalized())
    return Matrix.Translation(head) @ (q.to_matrix() @ base).to_4x4()

def two_bone(S, T, l1, l2, pole):
    d = T - S; dist = d.length
    reach = max(min(dist, l1 + l2 - 1e-4), abs(l1 - l2) + 1e-4)
    u = d.normalized() if dist > 1e-6 else Vector((0, 0, -1))
    ca = max(-1.0, min(1.0, (l1 * l1 + reach * reach - l2 * l2) / (2 * l1 * reach)))
    sa = math.sqrt(1 - ca * ca)
    v = pole - u * pole.dot(u)
    v = v.normalized() if v.length > 1e-6 else Vector((0, 0, 1))
    return S + u * (l1 * ca) + v * (l1 * sa), max(0.0, dist - (l1 + l2))

def R(axis, deg): return Quaternion(axis, math.radians(deg))

class Pose:
    """Lo que hace la gallina en un cuadro, en palabras."""
    def __init__(self):
        self.off = Vector()       # el cuerpo, corrido (m)
        self.pitch = 0.0          # + = el pecho baja (grados, sobre la cadera)
        self.roll = 0.0           # + = se ladea hacia la izquierda (+X baja)
        self.yaw = 0.0
        self.neck = 0.0           # + = el cuello va para adelante y abajo
        self.head = 0.0           # + = el pico baja
        self.hyaw = 0.0           # la cabeza mira a un costado
        self.tail = 0.0           # + = la cola baja
        self.flap = 0.0           # las alas: cuánto se levantan (grados)
        self.spread = 0.0         # cuánto se va la punta al costado (grados)
        self.fold = 0.0           # cuánto se acuesta la lámina del ala (90 = abierta, plana)
        self.feet = {}            # por pata: (punto del tobillo, ángulo de los dedos) en el suelo; si falta, la del cuerpo
        self.tuck = 0.0           # 0..1: los pies recogidos contra el cuerpo (al morir)
        self.full_feet = False    # los dedos siguen el giro entero del cuerpo (no solo el rumbo)

def body_matrix(p):
    Rb = (Matrix.Rotation(math.radians(p.yaw), 4, "Z") @ Matrix.Rotation(math.radians(p.roll), 4, "Y")
          @ Matrix.Rotation(math.radians(p.pitch), 4, "X"))
    return Matrix.Translation(p.off) @ Matrix.Translation(PIV) @ Rb @ Matrix.Translation(-PIV)

def solve(p):
    m = {}
    B = body_matrix(p)
    m["cuerpo"] = B @ REST["cuerpo"]
    m["cola"] = child_pose(m["cuerpo"], "cuerpo", "cola", R(X, p.tail))
    m["cuello"] = child_pose(m["cuerpo"], "cuerpo", "cuello", R(X, p.neck))
    m["cabeza"] = child_pose(m["cuello"], "cuello", "cabeza", R(Z, p.hyaw) @ R(X, p.head))
    for leg, s in (("izq", 1.0), ("der", -1.0)):
        # el ala se abre: primero el borde de abajo sale para afuera (fold: la lámina queda acostada), después
        # la punta se va al costado (spread) y al final sube y baja (flap), todo desde el hombro
        m["ala_" + leg] = child_pose(m["cuerpo"], "cuerpo", "ala_" + leg, R(Y, -s * p.flap) @ R(Z, -s * p.spread) @ R(Y, -s * p.fold))
    Rb3 = B.to_3x3()
    Ryaw = Matrix.Rotation(math.radians(p.yaw), 3, "Z")
    for leg in LEGS:
        mu, ca, pi = "muslo_" + leg, "cana_" + leg, "pie_" + leg
        S = B @ Vector(BONES[mu][0])
        if leg in p.feet:
            F, toe = p.feet[leg]; F = Vector(F)
            base = Ryaw
        else:   # en el marco del cuerpo (morir): el pie de reposo, recogido hacia el vientre
            F0 = Vector(BONES[ca][1]); F0 = F0.lerp(Vector((F0.x * 0.8, -0.03, 0.10)), p.tuck)
            F = B @ F0; toe = -50.0 * p.tuck
            base = Rb3
        pole = (Rb3 if p.full_feet else Ryaw) @ Vector((0, 1, 0))   # el corvejón, para atrás
        Hk, miss = two_bone(S, F, LEN[mu], LEN[ca], pole)
        DEFICIT[0] = max(DEFICIT[0], miss)
        m[mu] = aim_pose(m["cuerpo"], "cuerpo", mu, S, Hk)
        m[ca] = aim_pose(m[mu], mu, ca, Hk, F)
        if p.full_feet: base = Rb3
        d = base @ (Matrix.Rotation(math.radians(toe), 3, "X") @ Vector((0, -1, 0)))
        rest3 = base @ REST[pi].to_3x3()
        q = (rest3 @ Vector((0, 1, 0))).normalized().rotation_difference(d.normalized())
        m[pi] = Matrix.Translation(F) @ (q.to_matrix() @ rest3).to_4x4()
    return m

def key_pose(frame, p):
    mats = solve(p)
    for pb in ARM.pose.bones:
        n = pb.name
        par = ARM.data.bones[n].parent
        if par is None: basis = REST[n].inverted() @ mats[n]
        else: basis = (mats[par.name] @ REST[par.name].inverted() @ REST[n]).inverted() @ mats[n]
        loc, q, _ = basis.decompose()
        prev = LAST_Q.get(n)
        if prev is not None and prev.dot(q) < 0: q = -q
        LAST_Q[n] = q
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        pb.location = loc
        pb.keyframe_insert("rotation_quaternion", frame=frame)
        pb.keyframe_insert("location", frame=frame)

def new_action(name):
    ARM.animation_data_create()
    act = bpy.data.actions.new(name); act.use_fake_user = True
    ARM.animation_data.action = act
    LAST_Q.clear(); DEFICIT[0] = 0.0
    return act

def action_fcurves(act):
    if hasattr(act, "fcurves"): return list(act.fcurves)
    out = []
    for layer in act.layers:
        for strip in layer.strips:
            for cb in strip.channelbags: out.extend(cb.fcurves)
    return out

def end_action(act, name):
    for fc in action_fcurves(act):
        for kp in fc.keyframe_points: kp.interpolation = "LINEAR"
    print("ACCION gallina %-9s %5.3f s  lo que no alcanza una pata: %.3f m" % (name, (act.frame_range[1] - act.frame_range[0]) / OUT_FPS, DEFICIT[0]))

# ── Curvas ──────────────────────────────────────────────────────────────────
def smooth(t): t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
def bump(u): return math.sin(math.pi * max(0.0, min(1.0, u)))
def lerp(a, b, k): return a + (b - a) * k
def window(t, a, b, ramp): return smooth((t - a) / ramp) * (1.0 - smooth((t - (b - ramp)) / ramp))

def keyed(name, N, fn):
    act = new_action(name)
    for f in range(N * SUB + 1): key_pose(f, fn(f / (N * SUB)))
    end_action(act, name)

FOOT = {"izq": (HIP_X, 0.0, 0.01), "der": (-HIP_X, 0.0, 0.01)}

def standing(breath=0.0):
    """La pose de pie (la del cuadro 0 de quieto, de donde arrancan las de una vez)."""
    p = Pose()
    p.off = Vector((0, 0, 0.003 * math.sin(math.tau * breath)))
    p.feet = {leg: (FOOT[leg], 0.0) for leg in LEGS}
    return p

# ── Las animaciones ──────────────────────────────────────────────────────────
def anim_quieto():
    """48 cuadros: respira, mira a un lado, al otro, ladea la cabeza (el ojo de costado) y vuelve."""
    def fn(t):
        p = standing(2 * t)
        p.hyaw = 28 * window(t, 0.12, 0.42, 0.06) - 24 * window(t, 0.55, 0.85, 0.06)
        p.head = -10 * window(t, 0.62, 0.82, 0.05)
        p.neck = 4 * math.sin(math.tau * t)
        p.tail = -3 * math.sin(math.tau * 2 * t)
        return p
    keyed("quieto", 48, fn)

WALK_N, WALK_STRIDE, WALK_DUTY = 16, 0.16, 0.62

def anim_caminar():
    """Un paso por pie en el ciclo; el pie apoyado va para atrás a la velocidad del cuerpo. La cabeza hace
    el cabeceo de las gallinas: se queda quieta en el mundo mientras el cuerpo avanza y después se
    adelanta de golpe (una vez por paso)."""
    v = WALK_STRIDE / (WALK_N / FPS)
    SPEEDS["caminar"] = v
    STANCE["caminar"] = {leg: set() for leg in LEGS}
    offs = {"izq": 0.0, "der": 0.5}
    half = WALK_STRIDE * WALK_DUTY / 2
    def fn(t):
        p = Pose()
        for leg in LEGS:
            ph = (t - offs[leg]) % 1.0
            x = FOOT[leg][0] * 0.92
            if ph < WALK_DUTY:
                y = -half + WALK_STRIDE * ph; z = 0.01; toe = 0.0
            else:
                u = (ph - WALK_DUTY) / (1 - WALK_DUTY)
                y = half - 2 * half * smooth(u); z = 0.01 + 0.04 * bump(u); toe = 40 * bump(u)
            p.feet[leg] = ((x, y, z), toe)
        s = (2 * t) % 1.0   # el paso
        p.off = Vector((0, 0, 0.006 * math.cos(math.tau * 2 * t) - 0.004))
        p.roll = 3.0 * math.sin(math.tau * t)
        p.pitch = 4.0
        # la cabeza: para atrás despacio (75 % del paso) y adelante de golpe
        k = s / 0.75 if s < 0.75 else 1.0 - smooth((s - 0.75) / 0.25)
        p.neck = lerp(14, -10, k)
        p.head = -p.neck * 0.9
        p.tail = 4 * math.sin(math.tau * 2 * t)
        return p
    act = new_action("caminar")
    for f in range(WALK_N * SUB + 1):
        t = f / (WALK_N * SUB)
        for leg in LEGS:
            if (t - offs[leg]) % 1.0 < WALK_DUTY - 1e-6: STANCE["caminar"][leg].add(f)
        key_pose(f, fn(t))
    end_action(act, "caminar")

def peck_pose(k, dip=0.0):
    """Agachada hacia el suelo (k de 0 a 1) y el picotazo (dip)."""
    p = standing()
    p.pitch = 44 * k
    p.off = Vector((0, 0, -0.011 * k))
    p.neck = 72 * k + 11 * dip
    p.head = -12 * k + 4 * dip   # el pico apunta al suelo (no para atrás)
    p.tail = -14 * k
    p.spread = 0.0
    return p

def anim_picotear():
    """36 cuadros: se agacha, dos picotazos al suelo y vuelve a la pose de pie (cierra el bucle)."""
    def fn(t):
        k = smooth(t / 0.22) * (1.0 - smooth((t - 0.8) / 0.2))
        dip = bump((t - 0.3) / 0.14) + bump((t - 0.52) / 0.14) + 0.6 * bump((t - 0.68) / 0.1)
        return peck_pose(k, dip)
    keyed("picotear", 36, fn)

def anim_aletear():
    """20 cuadros: se estira para arriba, tres aletazos (el último más chico) y vuelve a estar de pie."""
    def fn(t):
        p = standing()
        w = smooth(t / 0.12) * (1.0 - smooth((t - 0.85) / 0.15))
        flap = 0.5 + 0.5 * math.cos(math.tau * 3 * t + math.pi)   # 0 → 1 → 0, tres veces
        p.flap = w * lerp(-15, 65, flap) * (1.0 - 0.35 * smooth((t - 0.6) / 0.25))
        p.spread = w * 55
        p.fold = w * 85
        p.pitch = -14 * w
        p.off = Vector((0, 0, 0.012 * w))
        p.neck = -12 * w; p.head = 12 * w
        p.tail = -10 * w
        return p
    keyed("aletear", 20, fn)

def anim_morir():
    """30 cuadros: un sacudón con las alas, se tambalea y cae de costado (sobre la izquierda); el cuello
    queda flojo en el suelo y los pies recogidos."""
    def fn(t):
        p = standing()
        jolt = bump(t / 0.22)
        p.flap = 40 * jolt; p.spread = 45 * jolt; p.fold = 80 * jolt
        p.neck = -20 * jolt
        fall = smooth((t - 0.18) / 0.55)
        p.roll = 86 * fall
        p.pitch = 6 * fall
        p.off = Vector((0.05 * fall, 0.0, -0.059 * fall + 0.02 * jolt + 0.025 * bump((t - 0.18) / 0.55)))
        p.full_feet = fall > 0.0
        if fall > 0.0:
            p.feet = {}; p.tuck = smooth((t - 0.3) / 0.5)
        p.flap = lerp(p.flap, 0, fall); p.spread = lerp(p.spread, 0, fall); p.fold = lerp(p.fold, 0, fall)
        p.neck = lerp(p.neck, 55, smooth((t - 0.45) / 0.4))
        p.head = lerp(0, 25, smooth((t - 0.5) / 0.4))
        p.hyaw = -10 * fall
        p.tail = 8 * fall
        return p
    keyed("morir", 30, fn)

# ── Las pruebas ───────────────────────────────────────────────────────────────
def eval_verts(mesh):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg)
    return [ev.matrix_world @ v.co for v in ev.data.vertices]

def ground_check(mesh):
    sc = bpy.context.scene
    for act in bpy.data.actions:
        ARM.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        lo = 1e9
        for f in range(f0, f1 + 1, 2):
            sc.frame_set(f); lo = min(lo, min(v.z for v in eval_verts(mesh)))
        sc.frame_set(f1); last = min(v.z for v in eval_verts(mesh))
        print("SUELO gallina %-9s lo más bajo %.3f m (último cuadro %.3f)" % (act.name, lo, last))
    ARM.animation_data.action = None

def slip_check():
    sc = bpy.context.scene
    for name, v in SPEEDS.items():
        act = bpy.data.actions[name]; ARM.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        track = {leg: {} for leg in LEGS}
        for f2 in range(2 * f0, 2 * f1 + 1):
            f = f2 / 2
            sc.frame_set(int(f), subframe=f - int(f))
            for leg in LEGS:
                tip = ARM.pose.bones["pie_" + leg].tail
                track[leg][f] = (tip.y - v * f / OUT_FPS, tip.z)
        worst = {}
        for leg in LEGS:
            fr = sorted(STANCE.get(name, {}).get(leg, ()))
            runs, cur = [], []
            for f in fr:
                if cur and f != cur[-1] + 1: runs.append(cur); cur = []
                cur.append(f)
            if cur: runs.append(cur)
            runs = [[x / 2 for x in range(2 * r[0], 2 * r[-1] + 1)] for r in runs]
            sl = max((max(track[leg][f][0] for f in r) - min(track[leg][f][0] for f in r) for r in runs if len(r) > 1), default=0.0)
            up = max((abs(track[leg][f][1] - 0.01) for r in runs for f in r), default=0.0)
            worst[leg] = (sl, up)
        print("PATINA gallina %-9s V %.3f m/s  %s" % (name, v, "  ".join("%s %.1f/%.1f mm" % (k, a * 1000, b * 1000) for k, (a, b) in worst.items())))
    ARM.animation_data.action = None

def loop_check():
    sc = bpy.context.scene
    for act in bpy.data.actions:
        if act.name not in LOOPS: continue
        ARM.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        sc.frame_set(f0); a = {pb.name: pb.matrix.copy() for pb in ARM.pose.bones}
        sc.frame_set(f1); worst = 0.0
        for pb in ARM.pose.bones:
            d = pb.matrix - a[pb.name]
            worst = max(worst, max(abs(d[i][j]) for i in range(4) for j in range(4)))
        print("BUCLE gallina %-9s cierra con %.5f %s" % (act.name, worst, "" if worst < 1e-3 else "<<< SALTA"))
    ARM.animation_data.action = None

def beak_check():
    """El picotazo tiene que llegar al suelo: la punta del pico, lo más baja en picotear."""
    sc = bpy.context.scene
    act = bpy.data.actions["picotear"]; ARM.animation_data.action = act
    lo = 1e9
    for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
        sc.frame_set(f)
        tip = ARM.matrix_world @ ARM.pose.bones["cabeza"].matrix @ (REST["cabeza"].inverted() @ Vector((0, -0.197, 0.334)))
        lo = min(lo, tip.z)
    print("PICO gallina lo más bajo en picotear %.3f m" % lo)
    ARM.animation_data.action = None

def export(mesh):
    for pb in ARM.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    ARM.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active = ARM
    path = os.path.join(OUT, NAME + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False,
                              export_optimize_animation_size=True)
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print("GLB gallina triangulos %d huesos %d acciones %s -> %s" % (tris, len(ARM.data.bones), sorted(a.name for a in bpy.data.actions), path))
    return path

def verify(path):
    """Se relee el glb: nombres de las animaciones y de los materiales, triángulos y alto."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(NAME)]
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    mats = sorted({s.material.name for o in meshes for s in o.material_slots if s.material})
    hi = max((o.matrix_world @ v.co).z for o in meshes for v in o.data.vertices)
    lo = min((o.matrix_world @ v.co).z for o in meshes for v in o.data.vertices)
    print("RELEIDO gallina acciones %s materiales %s triangulos %d alto %.3f (piso %.3f)" % (sorted(a.name for a in bpy.data.actions), mats, tris, hi, lo))

# ── Las fotos ─────────────────────────────────────────────────────────────────
def setup_photo():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.74, 0.64, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    fm = bpy.data.materials.new("suelo"); fm.use_nodes = True
    fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.40, 0.17, 1)
    bpy.context.active_object.data.materials.append(fm)
    bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
    sun.data.energy = 3.4; sun.rotation_euler = (math.radians(48), math.radians(8), math.radians(-38))
    sun.data.angle = math.radians(3)
    bpy.ops.object.camera_add(location=(0, 0, 0)); cam = bpy.context.active_object; sc.camera = cam
    return cam

def shoot(cam, path, action, frame, loc, look, lens=55, res=(720, 500)):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.data.lens = lens
    ARM.animation_data.action = bpy.data.actions[action] if action else None
    if not action:
        for pb in ARM.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    sc.frame_set(frame)
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)

def hoja(files, out, cols):
    """Junta las fotos en una hoja (numpy de Blender: en esta Mac no hay PIL)."""
    import numpy as np
    imgs = [bpy.data.images.load(f) for f in files]
    w, h = imgs[0].size
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.full((rows * h, cols * w, 4), 0.25, dtype=np.float32)
    for k, im in enumerate(imgs):
        a = np.empty(w * h * 4, dtype=np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4)
        r = rows - 1 - k // cols; c = k % cols
        a[:, :2, :3] = 0.15; a[:2, :, :3] = 0.15
        sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = a
    out_img = bpy.data.images.new("hoja", cols * w, rows * h, alpha=True)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = out; out_img.file_format = "PNG"; out_img.save()
    for im in imgs: bpy.data.images.remove(im)
    for f in files: os.remove(f)

def photos(mesh):
    os.makedirs(FOTOS, exist_ok=True)
    cam = setup_photo()
    look = (0, -0.02, 0.17)
    # la de presentación (3/4) y la de la cámara del juego (de arriba, 3/4)
    shoot(cam, os.path.join(FOTOS, "gallina_34.png"), None, 0, (0.75, -0.95, 0.55), look, lens=60, res=(800, 700))
    shoot(cam, os.path.join(FOTOS, "gallina_juego.png"), None, 0, (0.9, -1.3, 1.6), look, lens=70, res=(700, 600))
    shoot(cam, os.path.join(FOTOS, "gallina_costado.png"), None, 0, (1.2, 0.0, 0.2), look, lens=60, res=(800, 600))
    for act in bpy.data.actions:
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        files = []
        for k in range(8):
            f = round(f0 + (f1 - f0) * k / 7)
            fp = os.path.join(FOTOS, "_c%02d.png" % k)
            view = (1.0, -0.15, 0.35) if act.name != "morir" else (0.8, -0.8, 0.6)
            shoot(cam, fp, act.name, f, view, look, lens=60, res=(360, 300))
            files.append(fp)
        hoja(files, os.path.join(FOTOS, "tira_%s.png" % act.name), 4)
    ARM.animation_data.action = None

def main():
    global ARM
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = OUT_FPS
    ARM = build_rig()
    build_mesh()
    mesh = finish(ARM)
    cache_rest(ARM)
    anim_quieto(); anim_caminar(); anim_picotear(); anim_aletear(); anim_morir()
    ARM.animation_data.action = None
    ground_check(mesh); slip_check(); loop_check(); beak_check()
    path = export(mesh)
    if RENDER: photos(mesh)
    verify(path)

main()
