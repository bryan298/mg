# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la fauna salvaje (fase 12): el ciervo, la cierva, el jabalí y el lobo
#  (docs/referencias/fase12/caza_1_cazador.jpg: GAME ANIMALS y THE HUNT; amenazas_3_lobos.jpg: WOLF,
#  WILD BOAR y FIGHTING BACK)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_fauna.py -- <carpeta_salida> [render] [tiras] [especie ...]
#        especies: ciervo cierva jabali lobo (sin ninguna: las cuatro). Deja <especie>.glb en la carpeta
#        (el juego los lee de assets/animals/). "render": fotos en /tmp/salmar_fauna_render/<especie>/;
#        "tiras": además, una hoja de 8 cuadros por animación (tira_<animación>.png, en esa carpeta).
#
#  El método es el del buey pulido (salmar_buey.py), no el de los animales viejos de bloques:
#   - Facetado como las referencias: cortes de 8 a 12 puntos, planos grandes, un tono por material.
#   - Un esqueleto de verdad (28 huesos): el tronco partido en dos (cuerpo = la cadera y el lomo de atrás;
#     pecho = la cruz y el pecho, hijo del cuerpo), así el galope se estira y se recoge; cuello, nuca,
#     cabeza, quijada, orejas, tres de la cola, cuatro por pata y la crin (el lomo erizado: se levanta).
#     Las juntas con el peso repartido (sin grietas).
#   - Las patas con IK de dos huesos cuadro por cuadro: apoyado, el casco (o la almohadilla) va para atrás
#     justo a la velocidad del cuerpo; a la velocidad que se informa (V de cada andar) no patina.
#  Contrato con el juego (como el buey): mira a −Y de Blender (+Z en Godot), el origen en el suelo entre
#  las patas, metros. Las de una vez (morir, atacar, aullar) arrancan en la pose del cuadro 0 de "quieto";
#  atacar y aullar terminan en ella y morir termina en la de "muerto". "cargado": el punto de la panza
#  que apoya en los hombros del cazador queda en el origen; el lomo a lo largo de +Z de Godot, la cabeza
#  y las patas cuelgan.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector, Matrix, Quaternion

ESPECIES = ("ciervo", "cierva", "jabali", "lobo")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/salmar_fauna"
FLAGS = argv[1:]
RENDER = "render" in FLAGS
STRIPS = "tiras" in FLAGS
WANT = [a for a in ESPECIES if a in FLAGS] or list(ESPECIES)
FOTOS = "/tmp/salmar_fauna_render"
FPS = 24        # las animaciones se piensan en cuadros de 24 por segundo (los N de cada una)...
SUB = 2         # ...y se clavan en medios cuadros (el archivo va a 48): en los galopes la pata gira mucho por
OUT_FPS = FPS * SUB   # cuadro y, interpolando de a 24, la pezuña apoyada saltaba hasta 3 cm entre dos claves
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FWD = Vector((0, -1, 0))   # adelante
LEGS = ("del_izq", "del_der", "tra_izq", "tra_der")
SEG = ("sup", "med", "inf", "casco")
CATS = ("tronco", "cuello", "cabeza", "orejas", "astas", "colmillos", "patas", "cascos", "cola", "crin")
LOOPS = ("quieto", "pastar", "alerta", "caminar", "correr", "muerto", "cargado", "hozar", "olfatear",
         "trotar", "acechar", "grunir", "echado")

class Ficha:
    def __init__(self, **kw): self.__dict__.update(kw)

SP = None      # la ficha de la especie que se está armando
ARM = None
PARTS, MATS, REST, LEN, LAST_Q = [], {}, {}, {}, {}
SPEEDS = {}    # la velocidad de cada andar (m/s), por animación
STANCE = {}    # los cuadros en que cada pata está apoyada, por animación
REPORT = {}    # lo que se informa al final, por especie

def reset_state():
    PARTS.clear(); MATS.clear(); REST.clear(); LEN.clear(); LAST_Q.clear(); SPEEDS.clear(); STANCE.clear()

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in SP.palette[n]], 1)
    shiny = n.startswith(("Asta_Punta", "Pezuna", "Nariz", "Ojo", "Colmillo", "Diente", "Boca"))
    b.inputs["Roughness"].default_value = 0.55 if shiny else 0.92
    MATS[n] = m; return m

# ── Las piezas: malla con su material por cara, su peso por vértice y su categoría ──
def make_obj(name, verts, faces, mats, weights, cat="tronco"):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    names = []
    for mn in mats:
        if mn not in names: names.append(mn)
    for mn in names: o.data.materials.append(M(mn))
    for p, mn in zip(o.data.polygons, mats):
        p.material_index = names.index(mn); p.use_smooth = False
    groups = {}
    for i, w in enumerate(weights):
        for bone, val in w.items():
            if val <= 0: continue
            if bone not in groups: groups[bone] = o.vertex_groups.new(name=bone)
            groups[bone].add([i], val, "REPLACE")
    a = me.attributes.new("parte", "INT", "POINT")
    a.data.foreach_set("value", [CATS.index(cat)] * len(me.vertices))
    PARTS.append(o)
    return o

def ring_mesh(rings, cap0=True, cap1=True):
    """Anillos con la misma cantidad de puntos → caras (quads) y tapas."""
    n = len(rings[0]); verts = [v for r in rings for v in r]; faces = []
    for i in range(len(rings) - 1):
        for k in range(n):
            a = i * n + k; b = i * n + (k + 1) % n
            faces.append((a, b, b + n, a + n))
    if cap0: faces.append(tuple(range(n - 1, -1, -1)))
    if cap1: faces.append(tuple((len(rings) - 1) * n + k for k in range(n)))
    return verts, faces

def face_center(verts, f): return sum((verts[i] for i in f), Vector()) / len(f)
def face_normal(verts, f):
    c = face_center(verts, f); nrm = Vector()
    for i in range(len(f)):   # Newell: sirve para caras de más de 3 puntos un poco alabeadas
        a, b = verts[f[i]], verts[f[(i + 1) % len(f)]]
        nrm += (a - c).cross(b - c)
    return nrm.normalized() if nrm.length > 1e-9 else Vector((0, 0, 1))
def outward(nrm, c, center): return -nrm if nrm.dot(c - center) < 0 else nrm

def section(y, zt, zb, w, wt, wb, ridge, keel, bulge=0.0, bulge_lo=0.0, cx=0.0):
    """El corte del tronco (12 puntos, aristas biseladas, como el buey): arriba, la izquierda (+X), abajo,
    la derecha. `ridge`: el lomo en cresta; `keel`: la quilla del pecho o la panza; `bulge`, `bulge_lo`: el
    costado de arriba y el de abajo, para afuera (la paleta y el muslo) o para adentro."""
    h = zt - zb
    pts2 = [(0, zt + ridge), (wt, zt), (w + bulge, zt - 0.22 * h), (w + bulge_lo, zb + 0.34 * h), (w * 0.88, zb + 0.12 * h), (wb, zb), (0, zb - keel)]
    full = pts2 + [(-x, z) for (x, z) in reversed(pts2[1:-1])]
    return [Vector((cx + x, y, z)) for (x, z) in full]

def box_geo(c, size, fwd=None, up=None):
    """Una caja, con el largo (size[1]) a lo largo de `fwd` si se da."""
    sx, sy, sz = [s / 2 for s in size]
    ax, ay, az = X, Y, Z
    if fwd is not None:
        ay = -fwd.normalized(); upv = up if up is not None else Z
        ax = ay.cross(upv); ax = ax.normalized() if ax.length > 1e-6 else X
        if ax.dot(X) < 0: ax = -ax
        az = ax.cross(ay).normalized()
    verts = [c + ax * x * sx + ay * y * sy + az * z * sz for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return verts, faces

def frame_of(d):
    u = (Z if abs(d.dot(Z)) < 0.9 else X).cross(d).normalized()
    return u, d.cross(u).normalized()

def tube_geo(pts, radii, sides, flat=None, rot0=0.0, side=None, star=0.0):
    """Un tubo por una línea de puntos, con el marco transportado (no se tuerce). `radii`: un radio o
    (radio a lo ancho, radio a lo hondo); `side`: el eje del ancho (las patas: X); `flat` = (cuánto, hacia
    dónde): lo aplasta (las orejas); `star`: los puntos impares más adentro (el pelo, en mechones)."""
    rings, u_prev = [], None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if side is not None: u = side - d * side.dot(d)
        elif u_prev is None: u = frame_of(d)[0]
        else: u = u_prev - d * u_prev.dot(d)
        u = u.normalized() if u.length > 1e-6 else frame_of(d)[0]
        u_prev = u
        w = d.cross(u).normalized()
        r = radii[i]; ra, rb = (r, r) if not isinstance(r, (tuple, list)) else r
        ring = []
        for k in range(sides):
            a = rot0 + k * 2 * math.pi / sides
            kk = (1 - star) if (star and k % 2) else 1.0
            off = (u * math.cos(a) * ra + w * math.sin(a) * rb) * kk
            if flat:
                f_, dirv = flat
                off = off - dirv * off.dot(dirv) * (1 - f_)
            ring.append(p + off)
        rings.append(ring)
    return ring_mesh(rings)

def ring_at(c, a, w, dt, db, star=0.0, n8=True):
    """Un anillo de 8 (o 16 con `star`) puntos alrededor del eje `a` (cuello, cola): `w` el semiancho,
    `dt` hacia adelante-abajo (la garganta), `db` hacia atrás-arriba (la nuca)."""
    a = a.normalized()
    T = FWD - a * a.dot(FWD)
    if T.length < 1e-4: T = -Z - a * a.dot(-Z)
    T.normalize(); L = a.cross(T).normalized()
    if L.dot(X) < 0: L = -L
    base = [(0, dt), (0.72 * w, 0.72 * dt), (w, 0.0), (0.72 * w, -0.72 * db), (0, -db), (-0.72 * w, -0.72 * db), (-w, 0.0), (-0.72 * w, 0.72 * dt)]
    if star:
        pts = []
        for i in range(8):
            x0, y0 = base[i]; x1, y1 = base[(i + 1) % 8]
            pts.append((x0, y0)); pts.append(((x0 + x1) * 0.5 * (1 - star), (y0 + y1) * 0.5 * (1 - star)))
        base = pts
    return [c + L * x + T * y for (x, y) in base], T

# ── El esqueleto ────────────────────────────────────────────────────────────
def side_x(leg): return 1.0 if leg.endswith("izq") else -1.0
def leg_pts(leg):
    s = side_x(leg); return [Vector((p.x * s, p.y, p.z)) for p in SP.legs[leg[:3]]]

def build_bones():
    """Los huesos de la especie a partir de su ficha (nombres iguales en las cuatro)."""
    b = SP.bones
    for leg in LEGS:
        p = leg_pts(leg)
        for i, sname in enumerate(SEG):
            par = ("pecho" if leg.startswith("del") else "cuerpo") if i == 0 else "pata_%s_%s" % (leg, SEG[i - 1])
            b["pata_%s_%s" % (leg, sname)] = (tuple(p[i]), tuple(p[i + 1]), par)

def build_rig():
    arm = bpy.data.objects.new(SP.name, bpy.data.armatures.new(SP.name))
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for n, (h, t, p) in SP.bones.items():
        b = eb.new(n); b.head = h; b.tail = t; b.roll = 0.0
    for n, (h, t, p) in SP.bones.items():
        if p: eb[n].parent = eb[p]; eb[n].use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm

def bone_head(n): return Vector(SP.bones[n][0])
def bone_tail(n): return Vector(SP.bones[n][1])

# ── El cabezal: un marco a lo largo de la cabeza (de la nuca a la nariz) ────────
def head_frame():
    SP.poll, SP.nose = bone_head("cabeza"), bone_tail("cabeza")
    SP.hax = (SP.nose - SP.poll).normalized()
    up = SP.hax.cross(X).normalized()
    SP.hup = up if up.z > 0 else -up
    SP.hlen = (SP.nose - SP.poll).length

def head_point(t, x, u):
    """Un punto de la cabeza: `t` a lo largo (0 la nuca, 1 la nariz), `x` al costado, `u` hacia la frente."""
    return SP.poll + SP.hax * (t * SP.hlen) + X * x + SP.hup * u

# ═══ Las piezas comunes ══════════════════════════════════════════════════════
def trunk_weights(y):
    """El tronco se dobla en la mitad: atrás el cuerpo, adelante el pecho, repartido en ±SP.spine_band."""
    k = max(0.0, min(1.0, (SP.spine_y - y) / (2 * SP.spine_band) + 0.5))
    k = k * k * (3 - 2 * k)
    return {"cuerpo": 1 - k, "pecho": k}

def build_trunk():
    rings = []
    for i, k in enumerate(SP.trunk):
        ring = section(*k)
        if 0 < i < len(SP.trunk) - 1:   # los costados apenas quebrados: la luz arma facetas
            r = random.Random(77 + i)
            for j in (2, 3, 9, 10):
                ring[j] = ring[j] + Vector((math.copysign(r.uniform(-0.003, 0.008) * SP.s, ring[j].x), r.uniform(-0.02, 0.02) * SP.s, r.uniform(-0.012, 0.012) * SP.s))
        rings.append(ring)
    verts, faces = ring_mesh(rings)
    mats = []
    nside = (len(rings) - 1) * 12
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        nrm = outward(face_normal(verts, f), c, Vector((0, c.y, SP.pivot.z)))
        k = fi % 12 if fi < nside else -1
        mats.append(SP.trunk_mat(c, nrm, k))
    make_obj("Tronco", verts, faces, mats, [trunk_weights(v.y) for v in verts])

def build_neck():
    """El cuello: anillos de 8 puntos desde adentro del pecho hasta adentro de la cabeza."""
    rings, Ts = [], []
    for (c, a, w, dt, db, wt) in SP.neck_keys:
        r, T = ring_at(c, a, w, dt, db, star=SP.neck_star)
        rings.append(r); Ts.append(T)
    verts, faces = ring_mesh(rings)
    n = len(rings[0])
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        i = min(fi // n, len(rings) - 2)
        T = (Ts[i] + Ts[i + 1]).normalized()
        nrm = outward(face_normal(verts, f), c, (SP.neck_keys[i][0] + SP.neck_keys[i + 1][0]) / 2)
        mats.append(SP.neck_mat(c, nrm, T))
    wts = [SP.neck_keys[i // n][5] for i in range(len(verts))]
    make_obj("Cuello", verts, faces, mats, wts, "cuello")

def build_head():
    rings = []
    for (t, wt, wm, wb, up, dn) in SP.head_keys:
        pts = [(0, up + 0.006 * SP.s), (wt, up), (wm, -dn * 0.3), (wm * 0.96, -dn * 0.62), (wb, -dn), (0, -dn - 0.004 * SP.s)]
        full = pts + [(-x, u) for (x, u) in reversed(pts[1:-1])]
        rings.append([head_point(t, x, u) for (x, u) in full])
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        t = (c - SP.poll).dot(SP.hax) / SP.hlen
        u = (c - SP.poll).dot(SP.hup)
        nrm = outward(face_normal(verts, f), c, head_point(t, 0, -SP.head_keys[1][5] * 0.4))
        mats.append(SP.head_mat(t, u, nrm, c))
    make_obj("Cabeza", verts, faces, mats, [{"cabeza": 1.0}] * len(verts), "cabeza")
    # La quijada: abajo, abre y mastica
    rings = []
    for (t, w, top, bot) in SP.jaw_keys:
        pts = [(0, -top), (w, -top - 0.004 * SP.s), (w * 0.85, -bot), (0, -bot - 0.004 * SP.s)]
        full = pts + [(-x, u) for (x, u) in reversed(pts[1:-1])]
        rings.append([head_point(t, x, u) for (x, u) in full])
    verts, faces = ring_mesh(rings)
    mats = []
    for fi, f in enumerate(faces):
        c = face_center(verts, f)
        t = (c - SP.poll).dot(SP.hax) / SP.hlen
        nrm = outward(face_normal(verts, f), c, head_point(t, 0, -(SP.jaw_keys[1][2] + SP.jaw_keys[1][3]) / 2))
        mats.append(SP.jaw_mat(t, nrm))
    make_obj("Quijada", verts, faces, mats, [{"quijada": 1.0}] * len(verts), "cabeza")
    # Los ojos
    t, x, u, sz = SP.eye
    for s in (1, -1):
        v, f = box_geo(head_point(t, s * x, u), sz, SP.hax, SP.hup)
        make_obj("Ojo", v, f, ["Ojo"] * len(f), [{"cabeza": 1.0}] * len(v), "cabeza")
    # Las orejas: hojas que se aplastan a lo largo de su grosor
    for s, bone in ((1, "oreja_izq"), (-1, "oreja_der")):
        h0 = bone_head(bone); h1 = bone_tail(bone); d = h1 - h0
        rads = [r * SP.s for r in SP.ear_radii]
        pts = [h0 - d * 0.08, h0 + d * 0.3, h0 + d * 0.66, h0 + d * 1.0]
        thin = SP.ear_thin(s)
        v, f = tube_geo(pts, rads, 6, flat=(0.32, thin))
        mats = []
        for ff in f:
            c = face_center(v, ff); nrm = outward(face_normal(v, ff), c, h0 + d * 0.5)
            mats.append(SP.ear_mat(nrm, thin, s))
        make_obj("Oreja", v, f, mats, [{bone: 1.0}] * len(v), "orejas")

def build_legs():
    for leg in LEGS:
        p = leg_pts(leg); bones = ["pata_%s_%s" % (leg, s) for s in SEG]
        pts, radii, wts = [], [], []
        for (ra, rb, i, f) in SP.leg_radii[leg[:3]]:
            pts.append(p[i].lerp(p[i + 1], f)); radii.append((ra * SP.s * SP.w, rb * SP.s))
            par = "pecho" if leg.startswith("del") else "cuerpo"
            if i == 0 and f == 0.0: wts.append({par: 0.7, bones[0]: 0.3})       # arriba, metida en el tronco
            elif f == 0.0: wts.append({bones[i - 1]: 0.5, bones[i]: 0.5})      # la junta, repartida
            else: wts.append({bones[i]: 1.0})
        v, f = tube_geo(pts, radii, 6, rot0=math.pi / 6, side=X)
        mats = []
        for fi, ff in enumerate(f):
            c = face_center(v, ff); nrm = outward(face_normal(v, ff), c, Vector((p[0].x, c.y, c.z)))
            mats.append(SP.leg_mat(c, nrm, leg))
        make_obj("Pata", v, f, mats, [wts[i // 6] for i in range(len(v))], "patas")
        SP.foot(leg, p, bones)

def hoof(leg, p, bones, size):
    """La pezuña partida: dos tacos oscuros que se afinan hacia la punta."""
    F, G = p[3], p[4]
    L, W, H = size
    d = (G - F); d.z = 0; d = d.normalized() if d.length > 1e-6 else FWD
    side = d.cross(Z).normalized()
    for s in (1, -1):
        c = Vector((G.x, G.y, 0.0)) - d * (L * 0.45) + side * s * W * 0.27
        pts = []
        for (a, b, h) in [(-0.5, -0.5, 0.0), (-0.5, 0.5, 0.0), (0.5, 0.42, 0.0), (0.5, -0.42, 0.0),
                          (-0.5, -0.46, 1.0), (-0.5, 0.46, 1.0), (0.18, 0.36, 0.62), (0.18, -0.36, 0.62)]:
            pts.append(c + d * (a * L) + side * (b * W * 0.5) + Z * (h * H))
        f2 = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)]
        make_obj("Pezuna", pts, f2, ["Pezuna"] * len(f2), [{bones[3]: 1.0}] * len(pts), "cascos")

def paw(leg, p, bones, size, mat):
    """La pata del lobo: la almohadilla plana con los dedos adelante (de F a la punta G)."""
    F, G = p[3], p[4]
    L, W, H = size
    d = (G - F); d.z = 0; d = d.normalized() if d.length > 1e-6 else FWD
    side = d.cross(Z).normalized()
    c0 = Vector((F.x, F.y, 0.0)) - d * (L * 0.15)
    rings = []
    for (a, w, h) in [(0.0, 0.62, 0.9), (0.35, 1.0, 1.0), (0.75, 0.95, 0.75), (1.0, 0.6, 0.4)]:
        cc = c0 + d * (a * L)
        rings.append([cc + side * (x * W * 0.5 * w) + Z * (z * H * h) for (x, z) in ((-1, 0), (1, 0), (0.8, 1), (-0.8, 1))])
    v, f = ring_mesh(rings)
    make_obj("Mano", v, f, [mat] * len(f), [{bones[3]: 1.0}] * len(v), "cascos")

def build_tail():
    a = [bone_head("cola1"), bone_tail("cola1"), bone_tail("cola2"), bone_tail("cola3")]
    pts, wts = [], []
    for (seg, f, r) in SP.tail_shape:
        pts.append(a[seg].lerp(a[min(seg + 1, 3)], f))
        if seg == 0 and f <= 0.01: wts.append({"cuerpo": 0.6, "cola1": 0.4})
        elif f <= 0.01: wts.append({"cola%d" % seg: 0.5, "cola%d" % (seg + 1): 0.5})
        else: wts.append({"cola%d" % min(seg + 1, 3): 1.0})
    radii = [r * SP.s for (_, _, r) in SP.tail_shape]
    v, f = tube_geo(pts, radii, SP.tail_sides, star=SP.tail_star, flat=SP.tail_flat)
    mats = []
    for ff in f:
        c = face_center(v, ff)
        nrm = outward(face_normal(v, ff), c, sum(pts, Vector()) / len(pts))
        along = min(range(len(pts)), key=lambda i: (pts[i] - c).length) / (len(pts) - 1)
        mats.append(SP.tail_mat(nrm, along))
    make_obj("Cola", v, f, mats, [wts[i // SP.tail_sides] for i in range(len(v))], "cola")

def crest(points, heights, base_w, mat, weight_base, tip_bone=None, teeth=2, cat="crin", lean=0.9, rows=((0.0, 1.0),), seed=5):
    """Una crin de mechones a lo largo del lomo: cada tramo, mechones de pelo que suben inclinados para
    atrás (`lean`), de alturas desparejas, en una o más filas. La base pesa con el tronco (o el cuello);
    las puntas, con la crin (que se levanta) si se da."""
    verts, faces, mats, wts = [], [], [], []
    rnd = random.Random(seed)
    for (rx, rh) in rows:
      for i in range(len(points) - 1):
        a, b = points[i] + Vector((rx, 0, -abs(rx) * 0.5)), points[i + 1] + Vector((rx, 0, -abs(rx) * 0.5))
        for k in range(teeth):
            p0 = a.lerp(b, k / teeth); p1 = a.lerp(b, (k + 1) / teeth)
            h = (heights[i] + (heights[i + 1] - heights[i]) * (k + 0.5) / teeth) * SP.s * rh * rnd.uniform(0.75, 1.15)
            back = (p1 - p0); back = back.normalized() if back.y >= 0 else -back.normalized()
            tip = p0.lerp(p1, 0.5) + back * (lean * h) + Vector((rx * 0.6, 0, h))
            n0 = len(verts)
            verts += [p0 + Vector((base_w, 0, 0)), p0 - Vector((base_w, 0, 0)), p1 + Vector((base_w * 0.8, 0, 0)), p1 - Vector((base_w * 0.8, 0, 0)), tip]
            faces += [(n0, n0 + 2, n0 + 4), (n0 + 3, n0 + 1, n0 + 4), (n0 + 1, n0, n0 + 4), (n0 + 2, n0 + 3, n0 + 4), (n0, n0 + 1, n0 + 3, n0 + 2)]
            mats += [mat] * 5
            for v in verts[n0:n0 + 4]: wts.append(weight_base(v))
            wb = weight_base(p0.lerp(p1, 0.5))
            if tip_bone:   # la parte de "pecho" pasa a la crin (hija del pecho): al doblarse el lomo la punta no se separa de su base
                wb = {(tip_bone if b_ == "pecho" else b_): w_ for b_, w_ in wb.items()}
            wts.append(wb)
    make_obj("Crin", verts, faces, mats, wts, cat)

def finish(arm):
    bpy.ops.object.select_all(action="DESELECT")
    for p in PARTS: p.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    m = bpy.context.active_object; m.name = SP.name + "_malla"
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)   # las caras para afuera (Godot no dibuja la de atrás)
    bpy.ops.object.mode_set(mode="OBJECT")
    check_islands(m)
    m.parent = arm
    am = m.modifiers.new("Armature", "ARMATURE"); am.object = arm
    return m

def check_islands(m):
    """Cada isla de la malla, cerrada y con las caras para afuera: el volumen con signo tiene que dar
    positivo (una isla dada vuelta se ve hueca en Godot). Si alguna da negativo, se la da vuelta."""
    import bmesh
    bm = bmesh.new(); bm.from_mesh(m.data)
    seen, islands = set(), []
    for f in bm.faces:
        if f.index in seen: continue
        stack, isl = [f], []
        seen.add(f.index)
        while stack:
            g_ = stack.pop(); isl.append(g_)
            for e in g_.edges:
                for h in e.link_faces:
                    if h.index not in seen: seen.add(h.index); stack.append(h)
        islands.append(isl)
    bad, opened = 0, 0
    for isl in islands:
        vol = 0.0
        for f in isl:
            vs = [v.co for v in f.verts]
            for i in range(1, len(vs) - 1): vol += vs[0].dot(vs[i].cross(vs[i + 1])) / 6.0
        if any(not e.is_manifold for f in isl for e in f.edges): opened += 1
        if vol < 0:
            bad += 1
            bmesh.ops.reverse_faces(bm, faces=isl)
    bm.to_mesh(m.data); bm.free()
    print("CARAS %s islas %d, dadas vuelta (corregidas) %d, abiertas %d" % (SP.name, len(islands), bad, opened))

# ═══ Las poses: matrices en el espacio de la armadura ═════════════════════════
def cache_rest(arm):
    for b in arm.data.bones:
        REST[b.name] = b.matrix_local.copy(); LEN[b.name] = b.length

def rot_world(axis, deg): return Quaternion(axis, math.radians(deg))
def rotv(v, axis, deg): return rot_world(axis, deg) @ v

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

DEFICIT = [0.0]
DEF_BY = {}
def leg_joints(leg, S, desc):
    """Los puntos de una pata (S, E, K, F, G): ("G", punta, dirección del casco, doblez de la junta) o
    ("K", carpo/corvejón, dirección de la caña, dirección del casco)."""
    b = ["pata_%s_%s" % (leg, s) for s in SEG]
    l1, l2, l3, l4 = [LEN[n] for n in b]
    front = leg.startswith("del")
    pole_upper = Vector((0, 1, 0)) if front else Vector((0, -1, 0))   # el codo atrás, la babilla adelante
    if desc[0] == "K":
        _, K, dc, dp = desc
        E, miss = two_bone(S, K, l1, l2, pole_upper)
        DEFICIT[0] = max(DEFICIT[0], miss); DEF_BY[leg] = max(DEF_BY.get(leg, 0.0), miss)
        K = E + (K - E).normalized() * l2
        F = K + dc.normalized() * l3
        return S, E, K, F, F + dp.normalized() * l4
    _, G, dp, alpha = desc
    F = G - dp.normalized() * l4
    Le = math.sqrt(l2 * l2 + l3 * l3 + 2 * l2 * l3 * math.cos(alpha))
    E, miss = two_bone(S, F, l1, Le, pole_upper)
    DEFICIT[0] = max(DEFICIT[0], miss); DEF_BY[leg] = max(DEF_BY.get(leg, 0.0), miss)
    u = (F - E).normalized()
    knee_side = FWD if front else -FWD   # el carpo sale adelante; el corvejón, atrás
    side = knee_side - u * knee_side.dot(u)
    side = side.normalized() if side.length > 1e-6 else knee_side
    delta = math.asin(max(-1.0, min(1.0, l3 * math.sin(alpha) / max(Le, 1e-4))))
    K = E + (u * math.cos(delta) + side * math.sin(delta)) * l2
    F = K + (F - K).normalized() * l3
    return S, E, K, F, F + dp.normalized() * l4

def rest_leg(leg):
    p = leg_pts(leg)
    d1 = (p[2] - p[1]).normalized(); d2 = (p[3] - p[2]).normalized()
    return ("G", p[4].copy(), (p[4] - p[3]).normalized(), math.acos(max(-1, min(1, d1.dot(d2)))))

def to_k(leg, S, desc):
    S_, E, K, F, G = leg_joints(leg, S, desc)
    return ("K", K, (F - K).normalized(), (G - F).normalized())

class Pose:
    """Lo que hace el animal en un cuadro, en palabras."""
    def __init__(self):
        self.off = Vector()        # el cuerpo, corrido (m)
        self.pitch = 0.0           # + = la nariz baja (grados)
        self.roll = 0.0            # + = se inclina a la izquierda (−90: echado sobre el lado derecho)
        self.yaw = 0.0             # + = gira a la izquierda
        self.flex = 0.0            # el espinazo: + = se arquea (se recoge), − = se estira
        self.twist = 0.0           # el pecho gira a la izquierda respecto del cuerpo
        self.stretch = 0.0         # el pecho, corrido para adelante (m)
        self.neck = [0.0, 0.0]     # el cuello: baja (+) y gira (+ izquierda)
        self.nape = [0.0, 0.0]
        self.head = [0.0, 0.0, 0.0]  # baja, gira, se ladea
        self.jaw = [0.0, 0.0]      # abre (+), muele
        self.ears = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]   # cae (+), gira para afuera (+), se aplasta para atrás (+)
        self.tail = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]  # cada tramo: para atrás y arriba (+), al costado
        self.crin = 0.0            # la crin levantada (m)
        self.legs = {leg: rest_leg(leg) for leg in LEGS}
        self.scap = {leg: 0.0 for leg in LEGS}   # la paleta (o la cadera) corrida (m): − adelante

    def copy(self):
        p = Pose()
        for k, v in self.__dict__.items():
            if isinstance(v, Vector): setattr(p, k, v.copy())
            elif isinstance(v, list): setattr(p, k, [list(x) if isinstance(x, list) else x for x in v])
            elif isinstance(v, dict): setattr(p, k, dict(v))
            else: setattr(p, k, v)
        return p

def trunk_mats(p):
    R = (rot_world(Z, p.yaw) @ rot_world(X, p.pitch) @ rot_world(Y, p.roll)).to_matrix().to_4x4()
    Mb = Matrix.Translation(SP.pivot + p.off) @ R @ Matrix.Translation(-SP.pivot) @ REST["cuerpo"]
    Mp = child_pose(Mb, "cuerpo", "pecho", rot_world(Z, p.twist) @ rot_world(X, p.flex))
    if p.stretch: Mp = Mp @ Matrix.Translation((0, p.stretch, 0))
    return Mb, Mp

def shoulders(p):
    Mb, Mp = trunk_mats(p)
    out = {}
    for leg in LEGS:
        Mx = (Mp @ REST["pecho"].inverted()) if leg.startswith("del") else (Mb @ REST["cuerpo"].inverted())
        out[leg] = Mx @ (leg_pts(leg)[0] + Vector((0, p.scap[leg], 0)))
    return out

def solve(p):
    out = {}
    Mb, Mp = trunk_mats(p)
    out["cuerpo"], out["pecho"] = Mb, Mp
    out["cuello"] = child_pose(Mp, "pecho", "cuello", rot_world(Z, p.neck[1]) @ rot_world(X, p.neck[0]))
    out["nuca"] = child_pose(out["cuello"], "cuello", "nuca", rot_world(Z, p.nape[1]) @ rot_world(X, p.nape[0]))
    out["cabeza"] = child_pose(out["nuca"], "nuca", "cabeza", rot_world(Z, p.head[1]) @ rot_world(X, p.head[0]) @ rot_world(Y, p.head[2]))
    out["quijada"] = child_pose(out["cabeza"], "cabeza", "quijada", rot_world(Z, p.jaw[1]) @ rot_world(X, p.jaw[0]))
    for i, (bone, s) in enumerate((("oreja_izq", 1), ("oreja_der", -1))):
        droop, swivel, back = p.ears[i]
        out[bone] = child_pose(out["cabeza"], "cabeza", bone, rot_world(Y, s * droop) @ rot_world(Z, s * swivel) @ rot_world(X, -back))
    prev, pm = "cuerpo", Mb
    for i, bone in enumerate(("cola1", "cola2", "cola3")):
        bk, sw = p.tail[i]
        out[bone] = child_pose(pm, prev, bone, rot_world(Y, sw) @ rot_world(X, bk))
        prev, pm = bone, out[bone]
    if "crin" in SP.bones:
        out["crin"] = child_pose(Mp, "pecho", "crin") @ Matrix.Translation((0, 0, p.crin))
    for leg in LEGS:
        b = ["pata_%s_%s" % (leg, s) for s in SEG]
        front = leg.startswith("del")
        Mx = (Mp @ REST["pecho"].inverted()) if front else (Mb @ REST["cuerpo"].inverted())
        S = Mx @ (leg_pts(leg)[0] + Vector((0, p.scap[leg], 0)))
        S, E, K, F, G = leg_joints(leg, S, p.legs[leg])
        par = "pecho" if front else "cuerpo"
        out[b[0]] = aim_pose(out[par], par, b[0], S, E)
        out[b[1]] = aim_pose(out[b[0]], b[0], b[1], E, K)
        out[b[2]] = aim_pose(out[b[1]], b[1], b[2], K, F)
        out[b[3]] = aim_pose(out[b[2]], b[2], b[3], F, G)
    return out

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
    LAST_Q.clear(); DEFICIT[0] = 0.0; DEF_BY.clear()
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
    print("ACCION %-9s %-9s %5.3f s  lo que no alcanza una pata: %.3f m %s" % (SP.name, name, (act.frame_range[1] - act.frame_range[0]) / OUT_FPS, DEFICIT[0], {k: round(v, 3) for k, v in DEF_BY.items() if v > 0.005}))

# ── Curvas ──────────────────────────────────────────────────────────────────
def smooth(t): t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)
def smoother(t): t = max(0.0, min(1.0, t)); return t * t * t * (t * (t * 6 - 15) + 10)
def bump(u, peak=0.5):
    u = max(0.0, min(1.0, u))
    return math.sin(math.pi * (u / peak * 0.5 if u < peak else 0.5 + (u - peak) / (1 - peak) * 0.5))
def pulse(t, at, width):
    d = abs(((t - at + 0.5) % 1.0) - 0.5)
    return 0.5 * (1 + math.cos(math.pi * d / width)) if d < width else 0.0
def window(t, a, b, ramp):
    """1 entre a y b, con rampas suaves de `ramp` (sin dar la vuelta)."""
    return smoother((t - a) / ramp) - smoother((t - b) / ramp)
def lerp(a, b, k): return a + (b - a) * k

# ── Generadores de animación ────────────────────────────────────────────────
def loop(name, N, fn):
    act = new_action(name)
    for f in range(N * SUB + 1): key_pose(f, fn(f / (N * SUB)))
    end_action(act, name)

def still(name, p, N=24):
    """Una pose quieta como bucle (unos cuadros iguales: Godot no tiene que lidiar con un largo 0)."""
    act = new_action(name)
    key_pose(0, p); key_pose(N * SUB, p)
    end_action(act, name)

def gait(name, N, stride, offs, duty, body, cfg):
    """Un andar en bucle. `offs`: cuándo apoya cada pata (fracción del ciclo); `duty`: cuánto del ciclo
    está apoyada (uno o por pata); `cfg[del|tra]`: alzada, doblez y curva del casco en el aire. Apoyada,
    la punta va para atrás a stride/ciclo (el juego la pone a esa velocidad): no patina."""
    act = new_action(name)
    v = stride / (N / FPS)
    SPEEDS[name] = v
    for f in range(N * SUB + 1):
        t = f / (N * SUB)
        p = Pose(); body(p, t)
        for leg in LEGS:
            fr = leg[:3]; c = cfg[fr]
            d = duty[leg] if isinstance(duty, dict) else duty
            Lh = stride * d / 2
            ph = (t - offs[leg]) % 1.0
            g0, dp0, a0 = rest_leg(leg)[1:]
            yc = g0.y + c.get("center", 0.0)
            gx = g0.x + side_x(leg) * c.get("wide", 0.0)
            sc = c.get("scap", 0.0)
            if ph < d - 1e-9:
                u = ph / d
                STANCE.setdefault(name, {}).setdefault(leg, set()).add(f)
                y = yc - Lh + 2 * Lh * u
                ha = c.get("heel_at", 0.75)
                dp = rotv(dp0, X, smooth((u - ha) / (1 - ha)) * c.get("heel", 14))   # el talón se levanta: para abajo
                alpha = a0 + math.radians(c.get("stance_bend", 0.0) * math.sin(math.pi * u))
                p.legs[leg] = ("G", Vector((gx, y, 0.0)), dp, alpha)
                p.scap[leg] = sc * (2 * u - 1)
            else:
                u = (ph - d) / (1 - d); s = smoother(u)
                y = yc + Lh - 2 * Lh * s
                z = c["lift"] * bump(u, c.get("lift_peak", 0.42))
                heel0 = c.get("heel", 14) * (1 - smooth(u / 0.3))   # el talón sigue levantado al despegar
                dp = rotv(dp0, X, c["curl"] * bump(u, c.get("curl_peak", 0.35)) + heel0)
                alpha = a0 + math.radians(c["bend"] * bump(u, c.get("bend_peak", 0.38)))
                p.legs[leg] = ("G", Vector((gx, y, z)), dp, alpha)
                p.scap[leg] = sc * (1 - 2 * s)
        key_pose(f, p)
    end_action(act, name)
    print("ANDAR %-9s %-9s V = %.4f m/s (zancada %.4f m en %d cuadros)" % (SP.name, name, v, stride, N))
    return v

def blend_poses(a, b, k, legs_k=None, sa=None, sb=None, lift=None):
    p = Pose()
    p.off = a.off.lerp(b.off, k)
    for f in ("pitch", "roll", "yaw", "flex", "twist", "stretch", "crin"):
        setattr(p, f, lerp(getattr(a, f), getattr(b, f), k))
    p.neck = [lerp(x, y, k) for x, y in zip(a.neck, b.neck)]
    p.nape = [lerp(x, y, k) for x, y in zip(a.nape, b.nape)]
    p.head = [lerp(x, y, k) for x, y in zip(a.head, b.head)]
    p.jaw = [lerp(x, y, k) for x, y in zip(a.jaw, b.jaw)]
    p.ears = [[lerp(x, y, k) for x, y in zip(ea, eb)] for ea, eb in zip(a.ears, b.ears)]
    p.tail = [[lerp(x, y, k) for x, y in zip(ta, tb)] for ta, tb in zip(a.tail, b.tail)]
    for leg in LEGS:
        kk = (legs_k or {}).get(leg, k)
        p.scap[leg] = lerp(a.scap[leg], b.scap[leg], kk)
        da, db = a.legs[leg], b.legs[leg]
        if da[0] == "G" and db[0] == "G":
            g = da[1].lerp(db[1], kk)
            g.z += (lift or {}).get(leg, 0.0) * math.sin(math.pi * kk)
            p.legs[leg] = ("G", g, da[2].lerp(db[2], kk).normalized(), lerp(da[3], db[3], kk))
        else:
            ka = da if da[0] == "K" else to_k(leg, sa[leg], da)
            kb = db if db[0] == "K" else to_k(leg, sb[leg], db)
            kd = min(1.0, kk * 1.7) if kb[1].z < ka[1].z else max(0.0, (kk - 0.35) / 0.65)
            knee = ka[1].lerp(kb[1], kk) + Vector((0, 0, ((lift or {}).get(leg, 0.0) + 0.05 * SP.s) * math.sin(math.pi * kk)))
            p.legs[leg] = ("K", knee, ka[2].lerp(kb[2], kd).normalized(), ka[3].lerp(kb[3], kd).normalized())
    return p

def timeline(name, N, keys):
    """Una de una vez por poses clave: [(cuadro, Pose, {pata: (desde, hasta)}, {pata: alzada})]."""
    act = new_action(name)
    for fo in range(N * SUB + 1):
        f = fo / SUB
        for i in range(len(keys) - 1):
            f0, pa = keys[i][0], keys[i][1]; f1, pb, win = keys[i + 1][0], keys[i + 1][1], keys[i + 1][2]
            lift = keys[i + 1][3] if len(keys[i + 1]) > 3 else None
            if f0 <= f <= f1: break
        k = (f - f0) / max(f1 - f0, 1)
        legs_k = {leg: smoother((k - w[0]) / max(w[1] - w[0], 1e-4)) for leg, w in win.items()}
        p = blend_poses(pa, pb, smoother(k), legs_k, shoulders(pa), shoulders(pb), lift)
        key_pose(fo, p)
    end_action(act, name)

def sag(v): return math.degrees(math.atan2(-v.z, -v.y))

def neck_to(p, muzzle, head_deg):
    """Pone la punta de la nariz en `muzzle` (y, z) con la cara a `head_deg` bajo la horizontal: resuelve
    cuello y nuca (arqueados para arriba) y deja los ángulos en `p`."""
    Mb, Mp = trunk_mats(p)
    P = (Mp @ REST["pecho"].inverted()) @ bone_head("cuello")
    ln, la, lh = LEN["cuello"], LEN["nuca"], LEN["cabeza"]
    hd = Vector((0, -math.cos(math.radians(head_deg)), -math.sin(math.radians(head_deg))))
    Q = Vector((P.x, muzzle[0], muzzle[1])) - hd * lh
    J, miss = two_bone(P, Q, ln, la, Vector((0, 0, 1)))
    DEFICIT[0] = max(DEFICIT[0], miss)
    r_n = sag(bone_tail("cuello") - bone_head("cuello"))
    r_a = sag(bone_tail("nuca") - bone_head("nuca"))
    r_h = sag(bone_tail("cabeza") - bone_head("cabeza"))
    a_n, a_a = sag(J - P), sag(Q - J)
    base = p.pitch + p.flex
    p.neck[0] = a_n - r_n - base
    p.nape[0] = (a_a - a_n) - (r_a - r_n)
    p.head[0] = (head_deg - a_a) - (r_h - r_a)
    return p

def lbs(p, v, w):
    """Dónde queda el punto `v` (en reposo) con pesos `w` en la pose `p` (como lo mueve la malla)."""
    mats = solve(p)
    return sum(((mats[b] @ REST[b].inverted() @ v) * k for b, k in w.items()), Vector())

def standing(p, breath, weight=0.0):
    p.off = Vector((0.004 * weight * SP.s, 0, 0.004 * breath * SP.s))
    p.roll = 0.5 * weight
    return p

# ── Poses del suelo: muerto y cargado (comunes; los números, de la ficha) ─────────
def dead_pose(squash=0.0):
    """Muerto, echado sobre el lado derecho (las patas hacia +X): la panza mira al costado, las patas de
    abajo en el suelo, las de arriba apenas caídas encima; el cuello estirado, la cabeza de cachete."""
    d = SP.dead
    p = Pose()
    p.roll = -90.0
    p.off = Vector((0, 0, d["z"] - SP.pivot.z - squash))
    p.flex = d.get("flex", 0.0)
    p.neck = list(d["neck"]); p.nape = list(d["nape"]); p.head = list(d["head"])
    p.jaw = [d.get("jaw", 3.0), 0.0]
    p.ears = [list(d["ears"]), list(d["ears"])]
    p.tail = [list(x) for x in d["tail"]]
    S = shoulders(p)
    for leg in LEGS:
        g = d["legs"][leg]
        G = Vector((S[leg].x + g[0], S[leg].y + g[1], g[2]))
        dirv = (G - S[leg]); dirv.z = min(dirv.z, 0.0)
        dp = (dirv.normalized() + Vector((0, 0, -0.15))).normalized()
        p.legs[leg] = ("G", G, dp, math.radians(g[3]))
    return p

def carried_pose():
    """Colgando sin vida sobre los hombros: el lomo arqueado (las dos puntas caídas), el cuello y la
    cabeza colgando, las patas flojas para abajo. El punto de la panza que apoya, en el origen."""
    c = SP.carry
    p = Pose()
    p.pitch = c["pitch"]; p.flex = c["flex"]
    p.neck = list(c["neck"]); p.nape = list(c["nape"]); p.head = list(c["head"])
    p.jaw = [c.get("jaw", 5.0), 0.0]
    p.ears = [list(c["ears"]), list(c["ears"])]
    p.tail = [list(x) for x in c["tail"]]
    zb = SP.belly_mid
    C = lbs(p, Vector((0, SP.spine_y, zb)), trunk_weights(SP.spine_y))
    p.off = p.off - C
    S = shoulders(p)
    for leg in LEGS:
        g = c["legs"][leg[:3]]
        G = S[leg] + Vector((side_x(leg) * g[0], g[1], -g[2]))
        dp = Vector((0, g[4], -1)).normalized()
        p.legs[leg] = ("G", G, dp, math.radians(g[3]))
    return p

# ═══ Las especies ═════════════════════════════════════════════════════════════
def scaled(s, w):
    def P(x, y, z): return Vector((x * s * w, y * s, z * s))
    return P

# ── El ciervo y la cierva ─────────────────────────────────────────────────────
def ficha_ciervo(hembra=False):
    s = 0.91 if hembra else 1.0   # la cierva, más chica (1,0 m a la cruz)
    w = 0.88 if hembra else 1.0   # y más fina
    P = scaled(s, w)
    sp = Ficha(name="cierva" if hembra else "ciervo", s=s, w=w, kind="ciervo", hembra=hembra)
    sp.palette = {   # sRGB, del calibrado del buey (#a35a37 al sol salía zanahoria): un poco más rojizo
        "Pelo": (0.53, 0.29, 0.17) if not hembra else (0.55, 0.33, 0.20),
        "Lomo": (0.45, 0.25, 0.15) if not hembra else (0.48, 0.29, 0.18),
        "Claro": (0.72, 0.60, 0.44), "Cola_Clara": (0.80, 0.72, 0.58),
        "Hocico": (0.62, 0.50, 0.38), "Nariz": (0.08, 0.06, 0.05), "Ojo": (0.04, 0.03, 0.025),
        "Oreja_In": (0.70, 0.55, 0.45), "Pezuna": (0.12, 0.09, 0.07),
        "Asta": (0.40, 0.29, 0.19), "Asta_Punta": (0.80, 0.73, 0.60),
    }
    # (y, lomo, panza, semiancho, semiancho arriba, abajo, cresta, quilla, costado arriba, costado abajo)
    T = [( 0.635, 0.975, 0.74, 0.09, 0.064, 0.062, 0.0, 0.0, 0.0, 0.0),     # las nalgas, redondas
         ( 0.575, 1.045, 0.625, 0.155, 0.11, 0.10, 0.008, 0.0, 0.014, -0.01),   # el anca
         ( 0.42, 1.065, 0.605, 0.175, 0.12, 0.105, 0.012, 0.0, 0.014, -0.02),  # la cadera y el muslo
         ( 0.23, 1.035, 0.66, 0.165, 0.11, 0.105, 0.008, 0.008, 0.0, 0.0),   # el ijar: la panza recogida
         ( 0.02, 1.045, 0.61, 0.188, 0.122, 0.128, 0.008, 0.028, 0.0, 0.01),    # el barril
         (-0.21, 1.075, 0.575, 0.19, 0.122, 0.122, 0.01, 0.035, 0.0, 0.0),       # las costillas
         (-0.39, 1.11, 0.56, 0.168, 0.104, 0.104, 0.022, 0.04, 0.022, -0.02),  # la cruz y la paleta
         (-0.53, 1.055, 0.58, 0.145, 0.092, 0.09, 0.01, 0.04, 0.0, 0.0),
         (-0.62, 0.95, 0.64, 0.10, 0.068, 0.064, 0.0, 0.025, 0.0, 0.0)]       # el pecho, adelante
    sp.trunk = [(y * s, zt * s, zb * s, a * s * w, b * s * w, c * s * w, r * s, k * s, bu * s * w, bl * s * w) for (y, zt, zb, a, b, c, r, k, bu, bl) in T]
    sp.pivot = Vector((0, 0, 0.85 * s)); sp.spine_y = 0.0; sp.spine_band = 0.16 * s
    sp.belly_mid = 0.625 * s
    sp.h = 1.105 * s
    sp.legs = {
        "del": [P(0.112, -0.42, 0.93), P(0.112, -0.325, 0.62), P(0.112, -0.385, 0.34), P(0.112, -0.405, 0.095), P(0.112, -0.465, 0.0)],
        "tra": [P(0.112, 0.48, 0.92), P(0.112, 0.36, 0.64), P(0.112, 0.565, 0.42), P(0.112, 0.53, 0.095), P(0.112, 0.475, 0.0)],
    }
    sp.bones = {
        "cuerpo": (tuple(P(0, 0.55, 0.85)), tuple(P(0, 0.0, 0.85)), None),
        "pecho": (tuple(P(0, 0.0, 0.85)), tuple(P(0, -0.55, 0.85)), "cuerpo"),
        "cuello": (tuple(P(0, -0.50, 0.96)), tuple(P(0, -0.655, 1.20)), "pecho"),
        "nuca": (tuple(P(0, -0.655, 1.20)), tuple(P(0, -0.775, 1.42)), "cuello"),
        "cabeza": (tuple(P(0, -0.775, 1.42)), tuple(P(0, -1.095, 1.215)), "nuca"),
        "cola1": (tuple(P(0, 0.665, 0.965)), tuple(P(0, 0.705, 0.905)), "cuerpo"),
        "cola2": (tuple(P(0, 0.705, 0.905)), tuple(P(0, 0.722, 0.85)), "cola1"),
        "cola3": (tuple(P(0, 0.722, 0.85)), tuple(P(0, 0.728, 0.815)), "cola2"),
    }
    sp.leg_radii = {   # (semiancho, semihondo, tramo, fracción): del tronco al casco
        "del": [(0.06, 0.085, 0, 0.0), (0.058, 0.085, 0, 0.5), (0.046, 0.06, 1, 0.0), (0.04, 0.05, 1, 0.5),
                (0.034, 0.04, 2, 0.0), (0.026, 0.03, 2, 0.5), (0.03, 0.034, 3, 0.0), (0.028, 0.034, 3, 0.45)],
        "tra": [(0.068, 0.11, 0, 0.0), (0.066, 0.115, 0, 0.45), (0.052, 0.078, 1, 0.0), (0.04, 0.058, 1, 0.5),
                (0.032, 0.044, 2, 0.0), (0.026, 0.03, 2, 0.5), (0.03, 0.034, 3, 0.0), (0.028, 0.034, 3, 0.45)],
    }
    sp.foot = lambda leg, p, bones: hoof(leg, p, bones, (0.085 * s, 0.064 * s * w, 0.07 * s))
    # la cabeza: (t, semiancho arriba, al medio, abajo, sobre la frente, hasta la quijada)
    H = [(-0.04, 0.046, 0.06, 0.05, 0.024, 0.10),
         ( 0.10, 0.064, 0.079, 0.062, 0.035, 0.135),
         ( 0.26, 0.072, 0.09, 0.06, 0.033, 0.145),    # los ojos, lo más ancho
         ( 0.50, 0.052, 0.064, 0.048, 0.02, 0.122),
         ( 0.78, 0.04, 0.051, 0.04, 0.012, 0.096),
         ( 0.93, 0.036, 0.045, 0.036, 0.006, 0.086),
         ( 1.00, 0.027, 0.034, 0.029, -0.006, 0.07)]
    sp.head_keys = [(t, a * s * w, b * s * w, c * s * w, u * s, d * s) for (t, a, b, c, u, d) in H]
    J = [(0.22, 0.05, 0.106, 0.158), (0.5, 0.042, 0.092, 0.134), (0.8, 0.033, 0.072, 0.106), (0.95, 0.028, 0.063, 0.091)]
    sp.jaw_keys = [(t, a * s * w, b * s, c * s) for (t, a, b, c) in J]
    sp.eye = (0.27, 0.087 * s * w, -0.036 * s, (0.014 * s, 0.04 * s, 0.034 * s))
    sp.ear_radii = [0.02, 0.05, 0.045, 0.008] if not hembra else [0.021, 0.054, 0.048, 0.008]
    sp.neck_star = 0.0
    sp.tail_shape = [(0, 0.0, 0.03), (0, 0.5, 0.034), (1, 0.0, 0.032), (1, 0.6, 0.026), (2, 0.5, 0.012)]
    sp.tail_sides, sp.tail_star, sp.tail_flat = 6, 0.0, (0.55, Y)
    return sp

def ciervo_bones2(sp):
    """Lo que depende del marco de la cabeza: quijada, orejas, el cuello por anillos."""
    s, w = sp.s, sp.w
    sp.bones["quijada"] = (tuple(head_point(0.24, 0, -0.105 * s)), tuple(head_point(0.95, 0, -0.07 * s)), "cabeza")
    e = 1.12 if sp.hembra else 1.0
    for side, n in ((1, "oreja_izq"), (-1, "oreja_der")):
        b0 = head_point(0.05, side * 0.045 * s * w, 0.012 * s)
        sp.bones[n] = (tuple(b0), tuple(b0 + Vector((side * 0.12, 0.05, 0.12)) * s * e), "cabeza")
    # el cuello: (centro, eje, semiancho, hondo de la garganta, hondo de la nuca, pesos)
    c0 = bone_head("cuello"); c1 = bone_tail("cuello"); c2 = bone_tail("nuca"); hp = head_point(0.12, 0, -0.06 * s)
    a1 = (c1 - c0); a2 = (c2 - c1)
    sp.neck_keys = [
        (c0 + Vector((0, 0.06, -0.06)) * s, a1, 0.125 * s * w, 0.18 * s, 0.11 * s, {"pecho": 1.0}),
        (c0.lerp(c1, 0.5), a1, 0.108 * s * w, 0.14 * s, 0.095 * s, {"pecho": 0.35, "cuello": 0.65}),
        (c1, (a1 + a2) / 2, 0.09 * s * w, 0.108 * s, 0.078 * s, {"cuello": 0.5, "nuca": 0.5}),
        (c1.lerp(c2, 0.55), a2, 0.074 * s * w, 0.088 * s, 0.064 * s, {"nuca": 0.85, "cabeza": 0.15}),
        (hp, a2, 0.056 * s * w, 0.066 * s, 0.05 * s, {"cabeza": 1.0}),
    ]

def ciervo_mats(sp):
    s = sp.s
    def trunk_mat(c, n, k):
        if k in (5, 6) and -0.55 * s < c.y < 0.5 * s: return "Claro"                    # la panza, entre las patas
        if n.z < -0.6: return "Claro"
        if c.y > 0.6 * s and n.y > 0.35 and c.z > 0.72 * s: return "Cola_Clara"          # el espejo del anca
        if n.z > 0.75 and -0.45 * s < c.y < 0.55 * s: return "Lomo"
        return "Pelo"
    def neck_mat(c, n, T):
        if n.dot(T) > 0.45: return "Claro"     # la garganta
        return "Pelo"
    def head_mat(t, u, n, c):
        side = abs(n.x); front = n.dot(sp.hup)
        if t > 0.94 and u > -0.05 * s: return "Nariz"
        if t > 0.97: return "Nariz"
        if t > 0.72 and u < -0.045 * s: return "Hocico"   # la boca y el mentón claros
        if front < -0.4 and t > 0.3: return "Claro"         # la garganta bajo la cara
        return "Pelo"
    def jaw_mat(t, n):
        return "Hocico" if t > 0.6 or n.z < -0.5 else "Claro"
    def ear_mat(n, thin, s_):
        return "Oreja_In" if n.dot(thin) > 0.35 else "Pelo"
    def leg_mat(c, n, leg):
        if leg.startswith("tra") and c.z > 0.7 * s and n.dot(Vector((-side_x(leg), 0, 0))) > 0.4: return "Claro"
        if c.z > 0.55 * s and n.dot(Vector((-side_x(leg), 0, 0))) > 0.5: return "Claro"   # adentro del brazo
        return "Pelo"
    def tail_mat(n, along):
        return "Cola_Clara" if n.y < -0.1 else "Pelo"
    sp.trunk_mat, sp.neck_mat, sp.head_mat, sp.jaw_mat = trunk_mat, neck_mat, head_mat, jaw_mat
    sp.ear_mat, sp.leg_mat, sp.tail_mat = ear_mat, leg_mat, tail_mat
    sp.ear_thin = lambda side: Vector((-side * 0.25, -1.0, 0.1)).normalized()   # la oreja abre para adelante

def antlers(sp):
    """Las astas del ciervo: una vara que sube para atrás y afuera y se curva para adelante arriba, con la
    luchadera adelante, la contraluchadera, el candil del medio y la corona de tres puntas. Cinco lados."""
    s = sp.s
    for side in (1, -1):
        def A(x, y, z): return Vector((side * x, y, z)) * s
        B = head_point(0.13, side * 0.04 * s, 0.024 * s)
        beam = [B, B + A(0.05, 0.02, 0.07), B + A(0.13, 0.06, 0.17), B + A(0.22, 0.08, 0.28), B + A(0.28, 0.06, 0.39), B + A(0.30, 0.0, 0.48), B + A(0.28, -0.07, 0.55)]
        rads = [0.032, 0.029, 0.025, 0.021, 0.017, 0.012, 0.004]
        tines = [  # (punto de la vara, hacia dónde, largo, radio)
            (B + A(0.04, 0.017, 0.06), A(0.1, -0.85, 0.5), 0.17, 0.017),      # la luchadera, adelante
            (B + A(0.09, 0.04, 0.12), A(0.2, -0.8, 0.55), 0.14, 0.015),       # la contraluchadera
            (B + A(0.21, 0.08, 0.27), A(0.15, -0.85, 0.5), 0.15, 0.014),      # el candil del medio
            (B + A(0.29, 0.03, 0.44), A(0.6, 0.35, 0.75), 0.12, 0.012),       # la corona: afuera y atrás
            (B + A(0.29, 0.02, 0.44), A(-0.4, -0.25, 0.9), 0.12, 0.011),      # y adentro
        ]
        v, f = tube_geo(beam, [r * s for r in rads], 5)
        parts = [(v, f, beam)]
        for (p0, d, L, r) in tines:
            d = d.normalized(); L *= s; r *= s
            pts = [p0 - d * 0.01 * s, p0 + d * L * 0.35 + Z * 0.012 * s, p0 + d * L * 0.75 + Z * 0.03 * s, p0 + d * L + Z * 0.05 * s]
            v2, f2 = tube_geo(pts, [r, r * 0.8, r * 0.5, 0.002 * s], 5)
            parts.append((v2, f2, pts))
        for (v, f, pts) in parts:
            mats = []
            for ff in f:
                c = face_center(v, ff)
                k = min(range(len(pts)), key=lambda i: (pts[i] - c).length) / (len(pts) - 1)
                mats.append("Asta_Punta" if k > 0.62 else "Asta")
            make_obj("Asta", v, f, mats, [{"cabeza": 1.0}] * len(v), "astas")

def ciervo_extras(sp):
    s = sp.s
    # La nariz: dos fosas oscuras en la punta
    for side in (1, -1):
        v, f = box_geo(head_point(1.0, side * 0.014 * s, -0.024 * s), (0.016 * s, 0.012 * s, 0.014 * s), sp.hax, sp.hup)
        make_obj("Fosa", v, f, ["Nariz"] * len(f), [{"cabeza": 1.0}] * len(v), "cabeza")
    if not sp.hembra: antlers(sp)

def ciervo_anims(sp):
    s = sp.s
    def rest_like(p):
        p.ears = [[0, 0, 0], [0, 0, 0]]; p.tail = [[0, 0], [0, 0], [0, 0]]
        return p

    def quieto(t):
        p = standing(Pose(), math.sin(2 * math.pi * 4 * t), math.sin(2 * math.pi * t))
        look = 26 * window(t, 0.12, 0.40, 0.08) - 22 * window(t, 0.58, 0.82, 0.08)
        p.neck = [3 * pulse(t, 0.5, 0.06), look * 0.5]
        p.nape = [0, look * 0.3]
        p.head = [-2 * pulse(t, 0.5, 0.06), look * 0.25, -look * 0.08]
        el = 30 * pulse(t, 0.07, 0.02) + 24 * pulse(t, 0.5, 0.018)
        er = 34 * pulse(t, 0.33, 0.02) + 20 * pulse(t, 0.9, 0.018)
        p.ears = [[-4, el, 0], [-4, er, 0]]
        flick = pulse(t, 0.22, 0.02) + pulse(t, 0.68, 0.02)
        p.tail = [[22 * flick, 4 * math.sin(2 * math.pi * 3 * t) * flick], [4 * flick, 0], [0, 0]]
        return p
    loop("quieto", 192, quieto)
    stand0 = quieto(0.0)

    low = Pose(); low.pitch = 5.0; low.off = Vector((0, 0.03 * s, -0.05 * s))
    neck_to(low, (-0.75 * s, 0.03 * s), 76)   # el hocico en el pasto, delante de las manos
    def graze_angles(t, reach, sweep):
        p = Pose()
        p.pitch = low.pitch * reach
        p.off = low.off * reach
        p.neck[0], p.nape[0], p.head[0] = lerp(-2, low.neck[0], reach), lerp(0, low.nape[0], reach), lerp(0, low.head[0], reach)
        p.neck[1] = sweep * 0.5; p.nape[1] = sweep * 0.3; p.head[1] = sweep * 0.3; p.head[2] = -sweep * 0.2
        return p

    def pastar(t):
        reach = 1.0 - window(t, 0.52, 0.84, 0.08)
        sweep = 10 * math.sin(2 * math.pi * t) * reach
        p = graze_angles(t, reach, sweep)
        b = standing(Pose(), math.sin(2 * math.pi * 3 * t))
        p.off += b.off
        for at in (0.08, 0.25, 0.42, 0.95):   # los tirones: arranca el pasto
            k = pulse(t, at, 0.03) * reach
            p.head[0] -= 10 * k; p.head[2] += 8 * k; p.nape[0] -= 5 * k
        chew = 1.0 - max(pulse(t, a, 0.035) for a in (0.08, 0.25, 0.42, 0.95))
        p.jaw = [6 * chew * max(0.0, math.sin(2 * math.pi * 12 * t)), 3 * chew * math.sin(2 * math.pi * 12 * t + 1.2)]
        up = 1 - reach
        look = 18 * up * math.sin(2 * math.pi * (t - 0.6) / 0.24 * 0.5) if 0.6 < t < 0.84 else 0.0
        p.neck[1] += look * 0.5; p.head[1] += look * 0.3
        p.ears = [[-5 * up, 8 + 40 * pulse(t, 0.66, 0.03) - 20 * up, 0], [-5 * up, 10 + 36 * pulse(t, 0.74, 0.03) - 20 * up, 0]]
        flick = pulse(t, 0.3, 0.02)
        p.tail = [[18 * flick, 0], [4 * flick, 0], [0, 0]]
        return p
    loop("pastar", 144, pastar)

    def alerta(t):
        p = standing(Pose(), 0.4 * math.sin(2 * math.pi * 6 * t))   # respira corto, tieso
        p.off.z += 0.012 * s
        turn = 14 * window(t, 0.30, 0.55, 0.05) - 10 * window(t, 0.72, 0.9, 0.04)
        p.neck = [-16, turn * 0.5]
        p.nape = [-8, turn * 0.25]
        p.head = [-6, turn * 0.25, 0]
        p.ears = [[-12, -20, 0], [-12, -20 + 70 * window(t, 0.1, 0.32, 0.05), 0]]   # una gira para atrás y vuelve
        p.tail = [[28, 0], [6, 0], [0, 0]]    # la cola levantada
        # golpea el suelo con la mano (avisa a la manada)
        k = window(t, 0.62, 0.70, 0.03)
        g0, dp0, a0 = rest_leg("del_izq")[1:]
        g = g0.copy(); g.z = 0.09 * s * bump((t - 0.6) / 0.12, 0.45) if 0.6 < t < 0.72 else 0.0
        p.legs["del_izq"] = ("G", g, rotv(dp0, X, 35 * k), a0 + math.radians(45 * k))
        return p
    loop("alerta", 96, alerta)

    # Al paso: atrás-izq, adelante-izq, atrás-der, adelante-der
    def walk_body(p, t):
        p.off = Vector((0, 0, (-0.03 + 0.01 * math.cos(4 * math.pi * (t - 0.1))) * s))
        p.roll = 1.2 * math.sin(2 * math.pi * (t - 0.05))
        p.yaw = 0.8 * math.sin(2 * math.pi * (t + 0.15))
        p.pitch = 0.6 * math.cos(4 * math.pi * t)
        p.flex = 1.0 * math.sin(4 * math.pi * (t - 0.1))
        nod = math.cos(4 * math.pi * (t - 0.3))
        p.neck = [3.0 + 3.5 * nod, -1.5 * math.sin(2 * math.pi * t)]
        p.nape = [1.5 * nod, 0.0]
        p.head = [-2.5 * nod, 1.0 * math.sin(2 * math.pi * t), 0.0]
        p.ears = [[2 + 2 * nod, 4, 0], [2 + 2 * nod, 4, 0]]
        p.tail = [[6, 4 * math.sin(2 * math.pi * (t - 0.2))], [2, 6 * math.sin(2 * math.pi * (t - 0.3))], [0, 0]]
    gait("caminar", 22, 1.0 * 22 / FPS, {"tra_izq": 0.0, "del_izq": 0.25, "tra_der": 0.5, "del_der": 0.75}, 0.62, walk_body,
         {"del": {"lift": 0.12 * s, "curl": 45, "bend": 85, "bend_peak": 0.4, "scap": 0.05 * s, "heel": 16, "center": -0.01 * s},
          "tra": {"lift": 0.10 * s, "curl": 35, "bend": 40, "bend_peak": 0.35, "scap": 0.0, "heel": 18, "center": -0.03 * s}})

    # A la carrera: saltos con dos vuelos (estirado después del empuje de atrás, recogido después de las manos)
    def run_body(p, t):
        p.off = Vector((0, 0, (-0.06 - 0.045 * math.cos(4 * math.pi * (t - 0.14))) * s))
        p.pitch = -8 * math.cos(2 * math.pi * (t - 0.22))       # la nariz arriba al empujar atrás, abajo al empujar las manos
        p.flex = -6 * math.cos(2 * math.pi * (t - 0.28))        # se estira en el vuelo largo, se recoge en el corto
        p.stretch = 0.035 * s * math.cos(2 * math.pi * (t - 0.30))
        p.roll = 1.5 * math.sin(2 * math.pi * t)
        p.neck = [6 + 6 * math.cos(2 * math.pi * (t - 0.22)), 0]
        p.nape = [-4, 0]
        p.head = [-8 + 3 * math.cos(2 * math.pi * (t - 0.22)), 0, 0]
        p.ears = [[-6, -10, 18], [-6, -10, 18]]
        p.tail = [[40, 0], [12, 0], [4, 0]]   # la cola en bandera: el anca blanca
    gait("correr", 11, 5.0 * 11 / FPS, {"tra_izq": 0 / 11, "tra_der": 1 / 11, "del_izq": 5 / 11, "del_der": 6 / 11}, 3 / 11, run_body,
         {"del": {"lift": 0.30 * s, "lift_peak": 0.35, "curl": 85, "curl_peak": 0.3, "bend": 125, "bend_peak": 0.32, "scap": 0.085 * s, "heel": 22, "heel_at": 0.5, "center": 0.025 * s},
          "tra": {"lift": 0.24 * s, "lift_peak": 0.55, "curl": 60, "curl_peak": 0.5, "bend": 60, "bend_peak": 0.55, "scap": 0.0, "heel": 25, "heel_at": 0.5, "center": -0.02 * s}})

    dead = dead_pose()
    still("muerto", dead)
    still("cargado", carried_pose())

    # Morir: se estremece, le fallan las manos, cae de rodillas y se vuelca de costado
    hit = stand0.copy(); hit.neck = [-12, 0]; hit.nape = [-6, 0]; hit.head = [-8, 0, 6]; hit.off = Vector((0, 0.02 * s, 0.01 * s))
    hit.ears = [[-10, -10, 20], [-10, -10, 20]]; hit.tail = [[30, 0], [8, 0], [0, 0]]
    kneel = stand0.copy(); kneel.pitch = 16; kneel.off = Vector((0, -0.04 * s, -0.24 * s)); kneel.roll = -6
    kneel.neck = [26, -8]; kneel.nape = [10, -4]; kneel.head = [12, -4, -8]
    for leg in ("del_izq", "del_der"):
        sx = side_x(leg)
        kneel.legs[leg] = ("K", Vector((0.12 * sx * s, -0.36 * s, 0.045 * s)), Vector((0.0, 1, 0.04)), Vector((0, 0.85, 0.5)))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]
        kneel.legs[leg] = ("G", g0 + Vector((0, 0.03 * s, 0)), dp0, a0 + math.radians(25))
    over = blend_poses(kneel, dead, 0.5, None, shoulders(kneel), shoulders(dead))
    over.roll = -55; over.off = Vector((0, 0, (sp.dead["z"] - sp.pivot.z) * 0.55 - 0.16 * s))
    down = dead_pose(squash=0.008 * s); down.roll = -92
    timeline("morir", 27, [
        (0, stand0, {}),
        (5, hit, {}),
        (11, kneel, {"del_izq": (0.0, 0.9), "del_der": (0.1, 1.0)}, {"del_izq": 0.05 * s, "del_der": 0.05 * s}),
        (18, over, {"tra_izq": (0.0, 0.85), "tra_der": (0.1, 1.0)}),
        (23, down, {}),
        (27, dead, {}),
    ])

def ciervo_dead_carry(sp):
    s = sp.s
    sp.dead = {
        "z": 0.205 * s * sp.w,
        "flex": 5,
        "neck": [14, 2], "nape": [8, 0], "head": [16, 0, 40],
        "ears": [28, 10, 25],
        "tail": [[-20, 10], [0, 0], [0, 0]],
        "legs": {   # (afuera, adelante(−)/atrás(+), alto de la punta, doblez)
            "del_der": (0.84 * s, -0.24 * s, 0.03 * s, 10), "tra_der": (0.86 * s, 0.26 * s, 0.03 * s, 14),
            "del_izq": (0.76 * s, -0.40 * s, 0.07 * s, 18), "tra_izq": (0.78 * s, 0.40 * s, 0.07 * s, 22),
        },
    }
    sp.carry = {
        "pitch": -14, "flex": 30,
        "neck": [62, 0], "nape": [28, 0], "head": [28, 0, 0],
        "ears": [35, 0, 30],
        "tail": [[-40, 0], [0, 0], [0, 0]],
        "legs": {"del": (0.01 * s, 0.06 * s, 0.82 * s, 18, 0.35), "tra": (0.01 * s, -0.06 * s, 0.86 * s, 22, 0.35)},
    }

# ═══ El armado de una especie ═════════════════════════════════════════════════
def build_species(name):
    global SP, ARM
    reset_state()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = OUT_FPS
    if name in ("ciervo", "cierva"):
        SP = ficha_ciervo(hembra=(name == "cierva"))
        head_frame(); ciervo_bones2(SP); ciervo_mats(SP); ciervo_dead_carry(SP)
        build_bones()
        extras, anims = ciervo_extras, ciervo_anims
    elif name == "jabali":
        SP = ficha_jabali(); head_frame(); jabali_bones2(SP); jabali_mats(SP); jabali_dead_carry(SP)
        build_bones()
        extras, anims = jabali_extras, jabali_anims
    else:
        SP = ficha_lobo(); head_frame(); lobo_bones2(SP); lobo_mats(SP); lobo_dead_carry(SP)
        build_bones()
        extras, anims = lobo_extras, lobo_anims
    ARM = build_rig()
    build_trunk(); build_neck(); build_head(); build_legs(); build_tail(); extras(SP)
    mesh = finish(ARM)
    cache_rest(ARM)
    anims(SP)
    ARM.animation_data.action = None
    return mesh

# ═══ Las pruebas ═══════════════════════════════════════════════════════════════
def parts_of(mesh):
    return [v.value for v in mesh.data.attributes["parte"].data]

def eval_verts(mesh):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = mesh.evaluated_get(dg); me = ev.to_mesh()
    mw = mesh.matrix_world
    out = [mw @ v.co for v in me.vertices]
    ev.to_mesh_clear()
    return out

def ground_check(mesh):
    """Lo más bajo de cada parte en cada animación: nada atraviesa el suelo; y en las poses del suelo,
    lo que tiene que tocar toca."""
    sc = bpy.context.scene
    cats = parts_of(mesh)
    grp = [mesh.vertex_groups[max(v.groups, key=lambda g_: g_.weight).group].name if v.groups else "" for v in mesh.data.vertices]
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        ARM.animation_data.action = act
        lo = {}
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        for f in range(f0, f1 + 1, 1 if f1 - f0 <= 30 else 2):
            sc.frame_set(f)
            for i, (v, c) in enumerate(zip(eval_verts(mesh), cats)):
                if v.z < lo.get(c, (9.0, 0, ""))[0]: lo[c] = (v.z, f, grp[i])
        txt = "  ".join("%s %.3f@%d%s" % (CATS[c], z, f, ("(" + gn.replace("pata_", "") + ")") if z < -0.012 else "") for c, (z, f, gn) in sorted(lo.items()))
        bad = min(z for z, f, gn in lo.values())
        print("SUELO %-9s %-9s %s %s" % (SP.name, act.name, txt, "  <<< SE HUNDE" if bad < -0.02 and act.name != "cargado" else ""))
    ARM.animation_data.action = None

def slip_check():
    """El patinaje medido: en los cuadros en que la pata está apoyada, la punta (menos lo que avanzó el
    cuerpo) tiene que quedar quieta y en el suelo."""
    sc = bpy.context.scene
    for name, v in SPEEDS.items():
        act = bpy.data.actions[name]; ARM.animation_data.action = act
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        track = {leg: {} for leg in LEGS}
        for f2 in range(2 * f0, 2 * f1 + 1):   # en medios cuadros: lo que interpola el juego entre claves
            f = f2 / 2
            sc.frame_set(int(f), subframe=f - int(f))
            for leg in LEGS:
                tip = ARM.pose.bones["pata_%s_casco" % leg].tail
                track[leg][f] = (tip.y - v * f / OUT_FPS, tip.z)
        worst = {}
        for leg in LEGS:
            fr = sorted(STANCE.get(name, {}).get(leg, ()))
            runs, cur = [], []
            for f in fr:
                if cur and f != cur[-1] + 1: runs.append(cur); cur = []
                cur.append(f)
            if cur: runs.append(cur)
            runs = [[x / 2 for x in range(2 * r[0], 2 * r[-1] + 1)] for r in runs]   # con los medios cuadros del tramo apoyado
            sl = max((max(track[leg][f][0] for f in r) - min(track[leg][f][0] for f in r) for r in runs if len(r) > 1), default=0.0)
            up = max((abs(track[leg][f][1]) for r in runs for f in r), default=0.0)
            worst[leg] = (sl, up)
        print("PATINA %-9s %-9s V %.3f  %s" % (SP.name, name, v, "  ".join("%s %.1f/%.1f mm" % (k, a * 1000, b * 1000) for k, (a, b) in worst.items())))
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
        print("BUCLE %-9s %-9s cierra con %.5f %s" % (SP.name, act.name, worst, "" if worst < 1e-3 else "<<< SALTA"))
    ARM.animation_data.action = None

def g(v): return "(%.3f, %.3f, %.3f)" % (v.x, v.z, -v.y)   # Blender → Godot

def measure(mesh):
    """Las medidas para el juego, en ejes de Godot."""
    sc = bpy.context.scene
    ARM.animation_data.action = None
    for pb in ARM.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    sc.frame_set(0)
    vs = eval_verts(mesh); cats = parts_of(mesh)
    trunk = [v for v, c in zip(vs, cats) if CATS[c] == "tronco"]
    head = [v for v, c in zip(vs, cats) if CATS[c] == "cabeza"]
    withers = max(v.z for v in trunk if v.y < 0)
    crin = max((v.z for v, c in zip(vs, cats) if CATS[c] == "crin"), default=0.0)
    top = max(v.z for v in vs)
    ys = [v.y for v in vs]
    nose = bone_tail("cabeza")
    mouth = head_point(1.0, 0, -SP.jaw_keys[-1][2] * 0.9)
    rep = REPORT.setdefault(SP.name, {})
    rep.update(cruz=withers, crin=crin, cabeza=max(v.z for v in head), alto=top, largo=max(ys) - min(ys),
               nariz=g(nose), boca=g(mouth), velocidades=dict(SPEEDS))
    print("MEDIDAS %s cruz %.3f (con la crin %.3f)  cabeza %.3f  lo más alto %.3f  largo %.3f (de %.3f a %.3f en z de Godot)" % (
        SP.name, withers, crin, max(v.z for v in head), top, max(ys) - min(ys), -max(ys), -min(ys)))
    print("MEDIDAS %s nariz (Godot) %s  boca %s" % (SP.name, g(nose), g(mouth)))
    for name in ("atacar",):
        if name in bpy.data.actions:
            act = bpy.data.actions[name]; ARM.animation_data.action = act
            best = None
            for f in range(int(act.frame_range[0]), int(act.frame_range[1]) + 1):
                sc.frame_set(f)
                m = ARM.pose.bones["cabeza"].matrix @ Matrix.Translation((0, LEN["cabeza"], 0))
                pt = m.translation
                if best is None or pt.y < best[1].y: best = (f, pt.copy())
            rep["boca_ataque"] = (best[0], g(best[1]))
            print("MEDIDAS %s atacar: la nariz llega más lejos a los %.3f s, en %s (Godot)" % (SP.name, best[0] / OUT_FPS, g(best[1])))
            ARM.animation_data.action = None
    for act in bpy.data.actions:
        if act.name not in LOOPS:
            rep.setdefault("duraciones", {})[act.name] = (act.frame_range[1] - act.frame_range[0]) / OUT_FPS
    # cargado: el centro del cuerpo y la caja
    if "cargado" in bpy.data.actions:
        ARM.animation_data.action = bpy.data.actions["cargado"]; sc.frame_set(0)
        vs = eval_verts(mesh)
        tr = [v for v, c in zip(vs, cats) if CATS[c] == "tronco"]
        cen = sum(tr, Vector()) / len(tr)
        rep["cargado_centro"] = g(cen)
        print("MEDIDAS %s cargado: apoyo en el origen; centro del tronco %s; de %.3f a %.3f en y (Godot), de %.3f a %.3f en z" % (
            SP.name, g(cen), min(v.z for v in vs), max(v.z for v in vs), -max(v.y for v in vs), -min(v.y for v in vs)))
        ARM.animation_data.action = None

def export(mesh):
    for pb in ARM.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    ARM.select_set(True); mesh.select_set(True)
    bpy.context.view_layer.objects.active = ARM
    path = os.path.join(OUT, SP.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, use_selection=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_skins=True, export_apply=False,
                              export_optimize_animation_size=True)
    tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
    print("GLB %s triangulos %d huesos %d acciones %s -> %s" % (SP.name, tris, len(ARM.data.bones), sorted(a.name for a in bpy.data.actions), path))
    return path

# ═══ Las fotos ═══════════════════════════════════════════════════════════════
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
        a[:, :2, :3] = 0.15; a[:2, :, :3] = 0.15   # un filete entre cuadros
        sheet[r * h:(r + 1) * h, c * w:(c + 1) * w] = a
    out_img = bpy.data.images.new("hoja", cols * w, rows * h, alpha=True)
    out_img.pixels.foreach_set(sheet.ravel())
    out_img.filepath_raw = out; out_img.file_format = "PNG"; out_img.save()
    for im in imgs: bpy.data.images.remove(im)
    for f in files: os.remove(f)

def hunter_proxy():
    """Un aldeano de 1,8 m en cajas (solo para la foto de "cargado")."""
    mat = bpy.data.materials.new("aldeano"); mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.25, 0.14, 1)
    objs = []
    for (c, sz) in [((0.09, 0, 0.42), (0.13, 0.15, 0.84)), ((-0.09, 0, 0.42), (0.13, 0.15, 0.84)),
                    ((0, 0, 1.13), (0.42, 0.24, 0.6)), ((0, 0, 1.6), (0.26, 0.26, 0.3)),
                    ((0.27, -0.02, 1.13), (0.11, 0.12, 0.62)), ((-0.27, -0.02, 1.13), (0.11, 0.12, 0.62))]:
        bpy.ops.mesh.primitive_cube_add(size=1, location=c); o = bpy.context.active_object
        o.scale = sz; o.data.materials.append(mat); objs.append(o)
    return objs

def photos(mesh):
    d = os.path.join(FOTOS, SP.name); os.makedirs(d, exist_ok=True)
    cam = setup_photo()
    h = SP.h
    k = h / 1.1   # las cámaras, a la escala del animal
    def V(x, y, z): return (x * k, y * k, z * k)
    look = V(0, -0.15, 0.62)
    shots = [("lado.png", "quieto", 0, V(6.4, -0.3, 1.1), look),
             ("tres_cuartos.png", "quieto", 0, V(4.4, -4.8, 2.2), look),
             ("frente.png", "quieto", 0, V(0.6, -6.2, 1.4), look),
             ("atras.png", "quieto", 0, V(-2.0, 5.8, 2.0), look),
             ("muerto.png", "muerto", 0, V(3.8, -4.4, 2.6), V(0.3, -0.1, 0.2)),
             ("muerto_lado.png", "muerto", 0, V(0.4, -0.3, 6.5), V(0.3, -0.1, 0.0))]
    for a in ("pastar", "hozar", "olfatear", "alerta", "grunir", "echado"):
        if a in bpy.data.actions: shots.append((a + ".png", a, 20, V(4.6, -3.6, 1.7), V(0, -0.3, 0.5)))
    for a, fr in (("correr", None),):
        act = bpy.data.actions[a]; n = int(act.frame_range[1])
        for j, f in enumerate((round(n * 0.40), round(n * 0.88))):
            shots.append(("correr_%d.png" % j, a, f, V(6.0, -0.6, 1.0), V(0, -0.2, 0.6)))
    for (fn, a, f, loc, lk) in shots:
        shoot(cam, os.path.join(d, fn), a, f, loc, lk)
    # cargado sobre un aldeano de prueba: el animal cruzado sobre los hombros
    objs = hunter_proxy()
    ARM.location = (0, 0.16, 1.42); ARM.rotation_euler = (0, 0, math.radians(90))
    shoot(cam, os.path.join(d, "cargado.png"), "cargado", 0, (2.6, -3.6, 2.2), (0, 0, 1.1))
    shoot(cam, os.path.join(d, "cargado_frente.png"), "cargado", 0, (0.2, -4.4, 1.5), (0, 0, 1.1))
    ARM.location = (0, 0, 0); ARM.rotation_euler = (0, 0, 0)
    for o in objs: bpy.data.objects.remove(o)
    print("FOTOS", d)
    if not STRIPS: return
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        n = int(act.frame_range[1])
        frames = [round(n * i / 7) for i in range(8)] if n > 8 else list(range(n + 1))
        files = []
        lk = V(0, -0.2, 0.55)
        loc = V(5.2, -1.6, 1.4) if act.name not in ("muerto", "cargado", "morir", "echado") else V(4.4, -3.4, 2.4)
        for i, f in enumerate(frames):
            fp = os.path.join(d, "_c%02d.png" % i)
            shoot(cam, fp, act.name, f, loc, lk, res=(400, 290)); files.append(fp)
        hoja(files, os.path.join(d, "tira_%s.png" % act.name), 4)
    print("TIRAS", d)

# ═══ Reimportar lo que se exportó ═════════════════════════════════════════════
def verify(paths):
    for path in paths:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        arms = [o for o in bpy.data.objects if o.type == "ARMATURE"]
        meshes = [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]
        acts = sorted((a.name, round((a.frame_range[1] - a.frame_range[0]) / bpy.context.scene.render.fps, 3)) for a in bpy.data.actions)
        bb = [m.matrix_world @ Vector(c) for m in meshes for c in m.bound_box]
        print("VERIFICA %s huesos %d acciones %s" % (os.path.basename(path), len(arms[0].data.bones) if arms else 0, acts))
        print("VERIFICA %s caja x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f (Blender)" % (os.path.basename(path),
              min(v.x for v in bb), max(v.x for v in bb), min(v.y for v in bb), max(v.y for v in bb), min(v.z for v in bb), max(v.z for v in bb)))

# ═══ El jabalí ════════════════════════════════════════════════════════════════
def ficha_jabali():
    s = 1.0
    P = scaled(1.0, 1.0)
    sp = Ficha(name="jabali", s=s, w=1.0, kind="jabali", hembra=False)
    sp.palette = {   # pardo oscuro casi negro: el del buey bajo la misma luz, mucho más oscuro
        "Pelo": (0.24, 0.19, 0.155), "Pelo_Osc": (0.12, 0.093, 0.078), "Panza": (0.29, 0.232, 0.195),
        "Cara": (0.31, 0.255, 0.215), "Hocico": (0.64, 0.42, 0.40), "Nariz": (0.24, 0.12, 0.12),
        "Ojo": (0.03, 0.02, 0.02), "Oreja_In": (0.40, 0.29, 0.26), "Colmillo": (0.88, 0.84, 0.72),
        "Pezuna": (0.08, 0.065, 0.055),
    }
    T = [( 0.46, 0.565, 0.38, 0.08, 0.055, 0.055, 0.0, 0.0, 0.0, 0.0),      # las nalgas, chicas
         ( 0.40, 0.625, 0.315, 0.135, 0.09, 0.08, 0.01, 0.0, 0.01, -0.01),   # el anca, caída
         ( 0.24, 0.665, 0.275, 0.165, 0.10, 0.105, 0.012, 0.02, 0.0, 0.0),
         ( 0.04, 0.71, 0.255, 0.188, 0.11, 0.122, 0.014, 0.03, 0.0, 0.01),   # la panza, honda
         (-0.16, 0.75, 0.25, 0.202, 0.11, 0.125, 0.022, 0.03, 0.012, 0.0),
         (-0.32, 0.772, 0.262, 0.208, 0.105, 0.125, 0.032, 0.03, 0.026, -0.01),   # la cruz alta, las paletas: lo más ancho
         (-0.45, 0.738, 0.295, 0.192, 0.10, 0.11, 0.02, 0.03, 0.01, 0.0),
         (-0.53, 0.668, 0.355, 0.162, 0.09, 0.09, 0.0, 0.02, 0.0, 0.0)]       # el pecho, casi sin cuello
    sp.trunk = T
    sp.pivot = Vector((0, 0, 0.52)); sp.spine_y = -0.02; sp.spine_band = 0.15
    sp.belly_mid = 0.255
    sp.h = 0.80
    sp.legs = {
        "del": [P(0.105, -0.32, 0.55), P(0.105, -0.255, 0.32), P(0.105, -0.295, 0.165), P(0.105, -0.305, 0.062), P(0.105, -0.355, 0.0)],
        "tra": [P(0.10, 0.30, 0.53), P(0.10, 0.21, 0.33), P(0.10, 0.325, 0.18), P(0.10, 0.31, 0.062), P(0.10, 0.265, 0.0)],
    }
    sp.bones = {
        "cuerpo": ((0, 0.42, 0.52), (0, -0.02, 0.52), None),
        "pecho": ((0, -0.02, 0.52), (0, -0.45, 0.52), "cuerpo"),
        "cuello": ((0, -0.38, 0.56), (0, -0.48, 0.60), "pecho"),
        "nuca": ((0, -0.48, 0.60), (0, -0.56, 0.635), "cuello"),
        "cabeza": ((0, -0.56, 0.635), (0, -0.99, 0.345), "nuca"),
        "cola1": ((0, 0.455, 0.555), (0, 0.49, 0.49), "cuerpo"),
        "cola2": ((0, 0.49, 0.49), (0, 0.50, 0.42), "cola1"),
        "cola3": ((0, 0.50, 0.42), (0, 0.502, 0.36), "cola2"),
        "crin": ((0, -0.45, 0.74), (0, 0.12, 0.74), "pecho"),
    }
    sp.leg_radii = {
        "del": [(0.08, 0.115, 0, 0.0), (0.076, 0.11, 0, 0.5), (0.058, 0.068, 1, 0.0), (0.048, 0.054, 1, 0.5),
                (0.04, 0.044, 2, 0.0), (0.033, 0.035, 2, 0.5), (0.035, 0.037, 3, 0.0), (0.033, 0.037, 3, 0.45)],
        "tra": [(0.085, 0.13, 0, 0.0), (0.082, 0.13, 0, 0.45), (0.06, 0.078, 1, 0.0), (0.047, 0.056, 1, 0.5),
                (0.038, 0.043, 2, 0.0), (0.033, 0.035, 2, 0.5), (0.035, 0.037, 3, 0.0), (0.033, 0.037, 3, 0.45)],
    }
    sp.foot = lambda leg, p, bones: hoof(leg, p, bones, (0.075, 0.07, 0.065))
    sp.head_keys = [(-0.04, 0.095, 0.122, 0.102, 0.04, 0.24),
                    ( 0.15, 0.104, 0.138, 0.108, 0.045, 0.255),  # los cachetes, anchos
                    ( 0.38, 0.08, 0.102, 0.082, 0.026, 0.178),
                    ( 0.66, 0.06, 0.074, 0.062, 0.014, 0.125),
                    ( 0.90, 0.053, 0.064, 0.055, 0.01, 0.104),
                    ( 0.95, 0.064, 0.072, 0.064, 0.018, 0.114),  # el disco del hocico, más ancho
                    ( 1.00, 0.062, 0.068, 0.062, 0.016, 0.11)]
    sp.jaw_keys = [(0.22, 0.088, 0.19, 0.27), (0.5, 0.064, 0.142, 0.195), (0.75, 0.05, 0.104, 0.148), (0.9, 0.042, 0.094, 0.13)]
    sp.eye = (0.34, 0.085, -0.03, (0.012, 0.028, 0.022))
    sp.ear_radii = [0.03, 0.052, 0.038, 0.006]
    sp.neck_star = 0.0
    sp.tail_shape = [(0, 0.0, 0.018), (0, 0.5, 0.014), (1, 0.0, 0.012), (2, 0.0, 0.011), (2, 0.55, 0.03), (2, 1.0, 0.006)]
    sp.tail_sides, sp.tail_star, sp.tail_flat = 6, 0.0, (0.45, Y)
    return sp

def jabali_bones2(sp):
    sp.bones["quijada"] = (tuple(head_point(0.22, 0, -0.18)), tuple(head_point(0.9, 0, -0.115)), "cabeza")
    for side, n in ((1, "oreja_izq"), (-1, "oreja_der")):
        b0 = head_point(0.10, side * 0.07, 0.024)
        sp.bones[n] = (tuple(b0), tuple(b0 + Vector((side * 0.08, 0.03, 0.135))), "cabeza")
    c0 = bone_head("cuello"); c1 = bone_tail("cuello"); c2 = bone_tail("nuca"); hp = head_point(0.14, 0, -0.1)
    a1 = (c1 - c0); a2 = (c2 - c1)
    sp.neck_keys = [   # corto y grueso: casi no se ve, une la cabeza al pecho
        (c0 + Vector((0, 0.06, -0.04)), a1, 0.17, 0.2, 0.13, {"pecho": 1.0}),
        (c0.lerp(c1, 0.6), a1, 0.168, 0.205, 0.125, {"pecho": 0.4, "cuello": 0.6}),
        (c1.lerp(c2, 0.4), (a1 + a2) / 2, 0.155, 0.2, 0.11, {"cuello": 0.4, "nuca": 0.6}),
        (hp, a2, 0.115, 0.16, 0.06, {"nuca": 0.3, "cabeza": 0.7}),
    ]

def jabali_mats(sp):
    def trunk_mat(c, n, k):
        if n.z < -0.6 or k in (5, 6): return "Panza"
        return "Pelo"
    def neck_mat(c, n, T): return "Pelo"
    def head_mat(t, u, n, c):
        side = abs(n.x); front = n.dot(sp.hup)
        if t > 0.935: return "Hocico"            # el disco rosado
        if front > 0.6 and t < 0.3: return "Pelo_Osc"
        if side > 0.45 and 0.06 < t < 0.55 and u < -0.07: return "Cara"   # los cachetes canosos
        if front < -0.5: return "Cara"
        return "Pelo"
    def jaw_mat(t, n): return "Hocico" if t > 0.86 else "Cara"
    def ear_mat(n, thin, s_): return "Oreja_In" if n.dot(thin) > 0.4 else "Pelo_Osc"
    def leg_mat(c, n, leg): return "Pelo_Osc" if c.z < 0.2 else "Pelo"
    def tail_mat(n, along): return "Pelo_Osc" if along > 0.6 else "Pelo"
    sp.trunk_mat, sp.neck_mat, sp.head_mat, sp.jaw_mat = trunk_mat, neck_mat, head_mat, jaw_mat
    sp.ear_mat, sp.leg_mat, sp.tail_mat = ear_mat, leg_mat, tail_mat
    sp.ear_thin = lambda side: Vector((-side * 0.35, -1.0, 0.15)).normalized()

def jabali_extras(sp):
    # Las fosas, en el disco
    for side in (1, -1):
        v, f = box_geo(head_point(1.0, side * 0.022, -0.045), (0.018, 0.012, 0.022), sp.hax, sp.hup)
        make_obj("Fosa", v, f, ["Nariz"] * len(f), [{"cabeza": 1.0}] * len(v), "cabeza")
    # Los colmillos: los de abajo, grandes, salen de la quijada y suben curvos para afuera y atrás; los de arriba, chicos
    for side in (1, -1):
        b = head_point(0.80, side * 0.05, -0.105)
        H, A, Xs = sp.hup, sp.hax, X * side
        pts = [b - H * 0.012, b + H * 0.035 + Xs * 0.016, b + H * 0.07 + Xs * 0.03 - A * 0.012, b + H * 0.098 + Xs * 0.036 - A * 0.04, b + H * 0.11 + Xs * 0.03 - A * 0.07]
        v, f = tube_geo(pts, [0.013, 0.012, 0.01, 0.0065, 0.0015], 5)
        make_obj("Colmillo", v, f, ["Colmillo"] * len(f), [{"quijada": 1.0}] * len(v), "colmillos")
        b = head_point(0.84, side * 0.056, -0.075)
        pts = [b - H * 0.01, b + Xs * 0.02 + H * 0.012, b + Xs * 0.028 + H * 0.03 - A * 0.012]
        v, f = tube_geo(pts, [0.008, 0.006, 0.0015], 5)
        make_obj("Colmillo", v, f, ["Colmillo"] * len(f), [{"cabeza": 1.0}] * len(v), "colmillos")
    # La crin erizada: de la nuca por la cruz hasta el lomo (las puntas de atrás se levantan con "crin")
    rows = ((0.0, 1.0), (0.03, 0.7), (-0.03, 0.7))
    neck_pts = [head_point(0.04, 0, 0.035), head_point(-0.1, 0, 0.03), Vector((0, -0.5, 0.71))]
    crest(neck_pts, [0.04, 0.06, 0.075], 0.024, "Pelo_Osc", lambda v: {"nuca": 0.6, "cuello": 0.4}, None, teeth=3, rows=rows, seed=3)
    back = [Vector((0, y, z)) for (y, z) in ((-0.5, 0.71), (-0.40, 0.765), (-0.28, 0.785), (-0.14, 0.768), (0.02, 0.73), (0.18, 0.69), (0.32, 0.655))]
    crest(back, [0.085, 0.09, 0.085, 0.07, 0.05, 0.03, 0.015], 0.028, "Pelo_Osc", lambda v: trunk_weights(v.y), "crin", teeth=3, rows=rows, seed=7)

def jabali_dead_carry(sp):
    sp.dead = {
        "z": 0.238,
        "flex": 4,
        "neck": [6, 4], "nape": [4, 2], "head": [10, 0, 28],
        "ears": [20, 10, 20],
        "tail": [[-10, 15], [0, 0], [0, 0]],
        "jaw": 6,
        "legs": {
            "del_der": (0.47, -0.10, 0.035, 12), "tra_der": (0.48, 0.12, 0.035, 16),
            "del_izq": (0.42, -0.20, 0.075, 22), "tra_izq": (0.44, 0.22, 0.075, 26),
        },
    }
    sp.carry = {
        "pitch": -12, "flex": 26,
        "neck": [40, 0], "nape": [18, 0], "head": [30, 0, 0],
        "ears": [30, 0, 20],
        "tail": [[-20, 0], [0, 0], [0, 0]],
        "jaw": 8,
        "legs": {"del": (0.01, 0.04, 0.47, 15, 0.35), "tra": (0.01, -0.04, 0.48, 18, 0.35)},
    }

def jabali_anims(sp):
    def quieto(t):
        p = standing(Pose(), math.sin(2 * math.pi * 5 * t), math.sin(2 * math.pi * t))
        look = 20 * window(t, 0.15, 0.40, 0.08) - 16 * window(t, 0.6, 0.85, 0.08)
        sniff = sum(pulse(t, a, 0.04) for a in (0.08, 0.47, 0.9))   # levanta el hocico y olfatea
        p.neck = [-4 * sniff, look * 0.4]; p.nape = [-2 * sniff, look * 0.3]
        p.head = [-7 * sniff + 2.0 * sniff * math.sin(2 * math.pi * 24 * t), look * 0.3, 0]
        p.ears = [[0, 22 * pulse(t, 0.3, 0.02), 0], [0, 24 * pulse(t, 0.75, 0.02), 0]]
        sw = math.sin(2 * math.pi * 6 * t) * (pulse(t, 0.2, 0.1) + pulse(t, 0.62, 0.1))
        p.tail = [[10, 25 * sw], [0, 22 * sw], [0, 12 * sw]]
        return p
    loop("quieto", 144, quieto)
    stand0 = quieto(0.0)

    low = Pose(); low.pitch = 4.0; low.off = Vector((0, 0.02, -0.03))
    neck_to(low, (-0.70, 0.05), 64)
    def hozar(t):
        p = standing(Pose(), math.sin(2 * math.pi * 4 * t), 0.5 * math.sin(2 * math.pi * t))
        p.pitch = low.pitch; p.off += low.off
        p.neck[0], p.nape[0], p.head[0] = low.neck[0], low.nape[0], low.head[0]
        ph = (t * 4) % 1.0            # cuatro empujones: mete el hocico, empuja y levanta la tierra
        push = smooth(ph / 0.5) - smooth((ph - 0.6) / 0.25)
        flick = pulse(ph, 0.68, 0.12)
        p.off.y -= 0.035 * push
        p.head[0] += 5 * push - 16 * flick
        p.nape[0] += 3 * push - 6 * flick
        p.neck[1] = 7 * math.sin(2 * math.pi * t); p.head[1] = 5 * math.sin(2 * math.pi * t)
        p.jaw = [7 * flick, 0]
        p.ears = [[8, 12, 0], [8, 12, 0]]
        sw = math.sin(2 * math.pi * 8 * t) * pulse(t, 0.5, 0.15)
        p.tail = [[15, 22 * sw], [0, 16 * sw], [0, 0]]
        return p
    loop("hozar", 96, hozar)

    def walk_body(p, t):
        p.off = Vector((0, 0, -0.022 + 0.008 * math.cos(4 * math.pi * (t - 0.1))))
        p.roll = 1.6 * math.sin(2 * math.pi * (t - 0.05))
        p.yaw = 1.2 * math.sin(2 * math.pi * (t + 0.15))
        p.pitch = 0.6 * math.cos(4 * math.pi * t)
        nod = math.cos(4 * math.pi * (t - 0.3))
        p.neck = [4 + 2 * nod, -3 * math.sin(2 * math.pi * t)]
        p.nape = [1 * nod, 0]
        p.head = [-1.5 * nod, 3 * math.sin(2 * math.pi * t), 0]
        p.ears = [[4, 6, 0], [4, 6, 0]]
        p.tail = [[8, 10 * math.sin(2 * math.pi * (t - 0.2))], [0, 12 * math.sin(2 * math.pi * (t - 0.3))], [0, 6 * math.sin(2 * math.pi * (t - 0.4))]]
    gait("caminar", 20, 0.8 * 20 / FPS, {"tra_izq": 0.0, "del_izq": 0.25, "tra_der": 0.5, "del_der": 0.75}, 0.62, walk_body,
         {"del": {"lift": 0.09, "curl": 45, "bend": 75, "bend_peak": 0.4, "scap": 0.035, "heel": 14, "center": -0.005},
          "tra": {"lift": 0.075, "curl": 35, "bend": 40, "bend_peak": 0.35, "heel": 16, "center": -0.02}})

    def run_body(p, t):   # la carga: pesada, la cabeza baja, la cola parada, la crin erizada
        p.off = Vector((0, 0, -0.075 - 0.028 * math.cos(4 * math.pi * (t - 0.17))))
        p.pitch = -5 * math.cos(2 * math.pi * (t - 0.22))
        p.flex = -4 * math.cos(2 * math.pi * (t - 0.28)); p.stretch = 0.02 * math.cos(2 * math.pi * (t - 0.3))
        p.roll = 2 * math.sin(2 * math.pi * t)
        p.neck = [4 + 3 * math.cos(2 * math.pi * (t - 0.22)), 0]; p.nape = [2, 0]; p.head = [0, 0, 0]
        p.ears = [[0, -10, 25], [0, -10, 25]]
        p.tail = [[70, 0], [15, 0], [0, 0]]
        p.crin = 0.035
        p.jaw = [4, 0]
    gait("correr", 9, 4.0 * 9 / FPS, {"tra_izq": 0.0, "tra_der": 1 / 9, "del_izq": 4 / 9, "del_der": 5 / 9}, 3 / 9, run_body,
         {"del": {"lift": 0.16, "lift_peak": 0.35, "curl": 70, "curl_peak": 0.3, "bend": 100, "bend_peak": 0.32, "scap": 0.06, "heel": 18, "heel_at": 0.5, "center": 0.015},
          "tra": {"lift": 0.12, "lift_peak": 0.5, "curl": 50, "curl_peak": 0.45, "bend": 50, "bend_peak": 0.5, "heel": 20, "heel_at": 0.5, "center": -0.01}})

    # Atacar: baja la cabeza, se tira adelante y levanta el colmillo de abajo para arriba, de costado
    duck = stand0.copy(); duck.off = Vector((0, 0.05, -0.05)); duck.pitch = 4
    neck_to(duck, (-0.66, 0.08), 70); duck.crin = 0.04; duck.ears = [[0, -10, 25], [0, -10, 25]]; duck.tail = [[50, 0], [10, 0], [0, 0]]
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; duck.legs[leg] = ("G", g0, dp0, a0 + math.radians(12))
    thrust = duck.copy(); thrust.off = Vector((0, -0.13, -0.01)); thrust.pitch = -4
    thrust.neck = [duck.neck[0] - 16, 18]; thrust.nape = [duck.nape[0] - 8, 8]; thrust.head = [duck.head[0] - 26, 10, 32]; thrust.jaw = [12, 0]
    for leg in ("del_izq", "del_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; thrust.legs[leg] = ("G", g0 + Vector((0, -0.12, 0)), dp0, a0)
    follow = thrust.copy(); follow.off = Vector((0, -0.11, 0.01)); follow.neck = [thrust.neck[0] - 8, 22]; follow.head = [thrust.head[0] - 10, 14, 36]; follow.jaw = [6, 0]
    lift_front = {"del_izq": 0.07, "del_der": 0.07}
    timeline("atacar", 17, [
        (0, stand0, {}),
        (5, duck, {}),
        (9, thrust, {"del_izq": (0.0, 0.8), "del_der": (0.15, 1.0)}, lift_front),
        (12, follow, {}),
        (17, stand0, {"del_izq": (0.1, 0.9), "del_der": (0.0, 0.8)}, lift_front),
    ])

    # Gruñir (12c-2, panel BOAR de la referencia 3): la advertencia. Plantado de frente, la cabeza baja con
    # los colmillos adelante, la crin erizada, las quijadas que castañetean, las orejas atrás, la cola
    # tiesa; resopla dando un tirón con la cabeza y escarba la tierra con una mano.
    def grunir(t):
        p = standing(Pose(), math.sin(2 * math.pi * 6 * t), 0.0)
        p.pitch = 3.0; p.off += Vector((0, 0.02, -0.03))
        neck_to(p, (-0.90, 0.24), 38)
        huff = pulse(t, 0.3, 0.06) + pulse(t, 0.8, 0.06)
        p.head[0] -= 7 * huff; p.nape[0] -= 3 * huff
        p.head[1] = 0; p.head[2] = 0
        p.jaw = [3 + 9 * abs(math.sin(2 * math.pi * 6 * t)), 0]
        p.ears = [[-6, -14, 30], [-6, -14, 30]]
        p.crin = 0.045
        p.tail = [[62, 0], [12, 0], [0, 0]]
        scrape = pulse(t, 0.55, 0.14)
        g0, dp0, a0 = rest_leg("del_der")[1:]
        p.legs["del_der"] = ("G", g0 + Vector((0, 0.07 * scrape, 0.07 * pulse(t, 0.5, 0.08))), dp0, a0 + math.radians(18 * scrape))
        return p
    loop("grunir", 48, grunir)

    # Echado (12c-2): de noche en el revolcadero, la panza en el suelo, las manos dobladas debajo del pecho,
    # las patas de atrás recogidas al costado, el hocico apoyado adelante; respira.
    def lying(t):
        p = Pose()
        br = math.sin(2 * math.pi * 3 * t)
        p.off = Vector((0, 0.02, -0.215 + 0.004 * br)); p.pitch = -1.0; p.roll = 5
        for leg in ("del_izq", "del_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.10 * sx, -0.30, 0.035)), Vector((0, 1, 0.05)), Vector((0, 1, -0.15)))
        for leg in ("tra_izq", "tra_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.15 * sx, 0.30, 0.04)), Vector((0.02 * sx, -1, 0.0)), Vector((0.04 * sx, -1, 0.0)))
        neck_to(p, (-0.90, 0.09), 26)
        p.head[1] = 0; p.head[2] = 0
        el = 24 * pulse(t, 0.3, 0.02); er = 22 * pulse(t, 0.78, 0.02)
        p.ears = [[8, 6 + el, 4], [8, 6 + er, 4]]
        p.tail = [[-10, 18], [-10, 14], [-4, 8]]
        return p
    loop("echado", 144, lying)

    dead = dead_pose()
    still("muerto", dead)
    still("cargado", carried_pose())
    hit = stand0.copy(); hit.neck = [-10, 0]; hit.head = [-12, 0, 8]; hit.off = Vector((0, 0.03, 0.01)); hit.jaw = [14, 0]; hit.crin = 0.03
    hit.tail = [[50, 0], [10, 0], [0, 0]]
    kneel = stand0.copy(); kneel.pitch = 12; kneel.off = Vector((0, -0.03, -0.17)); kneel.roll = -8
    kneel.neck = [-8, -6]; kneel.nape = [-6, 0]; kneel.head = [-6, -4, -8]; kneel.jaw = [8, 0]
    for leg in ("del_izq", "del_der"):
        kneel.legs[leg] = ("K", Vector((0.105 * side_x(leg), -0.29, 0.04)), Vector((0, 1, 0.04)), Vector((0, 0.85, 0.5)))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; kneel.legs[leg] = ("G", g0 + Vector((0, 0.02, 0)), dp0, a0 + math.radians(25))
    over = blend_poses(kneel, dead, 0.5, None, shoulders(kneel), shoulders(dead))
    over.roll = -55; over.off = Vector((0, 0, (sp.dead["z"] - sp.pivot.z) * 0.55 - 0.06)); over.neck[1] += 16; over.nape[1] += 6
    down = dead_pose(squash=0.008); down.roll = -92
    timeline("morir", 26, [
        (0, stand0, {}),
        (5, hit, {}),
        (11, kneel, {"del_izq": (0.0, 0.9), "del_der": (0.1, 1.0)}, {"del_izq": 0.04, "del_der": 0.04}),
        (17, over, {"tra_izq": (0.0, 0.85), "tra_der": (0.1, 1.0)}),
        (22, down, {}),
        (26, dead, {}),
    ])

# ═══ El lobo ═══════════════════════════════════════════════════════════════════
def ficha_lobo():
    s = 1.0
    P = scaled(1.0, 1.0)
    sp = Ficha(name="lobo", s=s, w=1.0, kind="lobo", hembra=False)
    sp.palette = {
        "Pelo": (0.47, 0.47, 0.455), "Oscuro": (0.30, 0.30, 0.295), "Claro": (0.75, 0.73, 0.67),
        "Patas": (0.62, 0.60, 0.55), "Nariz": (0.05, 0.05, 0.05), "Ojo": (0.05, 0.04, 0.03),
        "Boca": (0.42, 0.13, 0.14), "Diente": (0.92, 0.90, 0.82), "Oreja_In": (0.72, 0.68, 0.62),
    }
    sp.trunk = [( 0.50, 0.705, 0.53, 0.085, 0.06, 0.058, 0.0, 0.0, 0.0, 0.0),
                ( 0.43, 0.765, 0.475, 0.13, 0.09, 0.08, 0.008, 0.0, 0.012, -0.01),   # la cadera
                ( 0.25, 0.77, 0.535, 0.125, 0.085, 0.08, 0.006, 0.0, 0.0, 0.0),     # el ijar, recogido
                ( 0.05, 0.775, 0.49, 0.14, 0.09, 0.088, 0.008, 0.015, 0.0, 0.0),
                (-0.17, 0.795, 0.43, 0.155, 0.098, 0.088, 0.01, 0.035, 0.0, 0.0),   # las costillas, el pecho hondo
                (-0.35, 0.815, 0.42, 0.148, 0.092, 0.08, 0.02, 0.04, 0.015, -0.015),  # la cruz
                (-0.47, 0.775, 0.44, 0.132, 0.082, 0.07, 0.01, 0.035, 0.0, 0.0),
                (-0.56, 0.69, 0.50, 0.095, 0.062, 0.05, 0.0, 0.02, 0.0, 0.0)]
    sp.pivot = Vector((0, 0, 0.63)); sp.spine_y = 0.0; sp.spine_band = 0.14
    sp.belly_mid = 0.49
    sp.h = 0.82
    sp.legs = {
        "del": [P(0.085, -0.37, 0.67), P(0.085, -0.30, 0.44), P(0.085, -0.345, 0.165), P(0.085, -0.35, 0.05), P(0.085, -0.43, 0.0)],
        "tra": [P(0.085, 0.36, 0.66), P(0.085, 0.26, 0.43), P(0.085, 0.42, 0.21), P(0.085, 0.39, 0.05), P(0.085, 0.32, 0.0)],
    }
    sp.bones = {
        "cuerpo": ((0, 0.5, 0.63), (0, 0.0, 0.63), None),
        "pecho": ((0, 0.0, 0.63), (0, -0.5, 0.63), "cuerpo"),
        "cuello": ((0, -0.42, 0.70), (0, -0.55, 0.81), "pecho"),
        "nuca": ((0, -0.55, 0.81), (0, -0.635, 0.885), "cuello"),
        "cabeza": ((0, -0.635, 0.885), (0, -0.93, 0.80), "nuca"),
        "cola1": ((0, 0.49, 0.72), (0, 0.585, 0.62), "cuerpo"),
        "cola2": ((0, 0.585, 0.62), (0, 0.64, 0.48), "cola1"),
        "cola3": ((0, 0.64, 0.48), (0, 0.66, 0.33), "cola2"),
        "crin": ((0, -0.52, 0.80), (0, -0.05, 0.80), "pecho"),
    }
    sp.leg_radii = {
        "del": [(0.062, 0.09, 0, 0.0), (0.06, 0.088, 0, 0.5), (0.05, 0.062, 1, 0.0), (0.042, 0.05, 1, 0.5),
                (0.034, 0.04, 2, 0.0), (0.03, 0.035, 2, 0.5), (0.032, 0.036, 3, 0.0), (0.032, 0.036, 3, 0.4)],
        "tra": [(0.07, 0.115, 0, 0.0), (0.068, 0.115, 0, 0.45), (0.05, 0.07, 1, 0.0), (0.04, 0.055, 1, 0.5),
                (0.032, 0.04, 2, 0.0), (0.028, 0.032, 2, 0.5), (0.03, 0.035, 3, 0.0), (0.03, 0.035, 3, 0.4)],
    }
    sp.foot = lambda leg, p, bones: paw(leg, p, bones, (0.11, 0.075, 0.05), "Patas")
    sp.head_keys = [(-0.05, 0.066, 0.084, 0.072, 0.035, 0.10),
                    ( 0.12, 0.086, 0.102, 0.082, 0.046, 0.126),  # el cráneo ancho y los cachetes
                    ( 0.34, 0.066, 0.078, 0.06, 0.026, 0.11),    # los ojos, el stop
                    ( 0.55, 0.046, 0.054, 0.046, 0.004, 0.088),  # el hocico
                    ( 0.82, 0.04, 0.046, 0.04, -0.004, 0.074),
                    ( 1.00, 0.03, 0.036, 0.031, -0.012, 0.062)]
    sp.jaw_keys = [(0.24, 0.058, 0.085, 0.122), (0.5, 0.042, 0.075, 0.102), (0.8, 0.033, 0.066, 0.086), (0.97, 0.026, 0.058, 0.074)]
    sp.eye = (0.34, 0.068, 0.008, (0.013, 0.034, 0.015))
    sp.ear_radii = [0.044, 0.038, 0.021, 0.003]
    sp.neck_star = 0.14
    sp.tail_shape = [(0, 0.0, 0.035), (0, 0.5, 0.055), (1, 0.0, 0.065), (1, 0.5, 0.07), (2, 0.0, 0.062), (2, 0.6, 0.042), (2, 1.0, 0.012)]
    sp.tail_sides, sp.tail_star, sp.tail_flat = 10, 0.28, None
    return sp

def lobo_bones2(sp):
    sp.bones["quijada"] = (tuple(head_point(0.22, 0, -0.09)), tuple(head_point(0.97, 0, -0.064)), "cabeza")
    for side, n in ((1, "oreja_izq"), (-1, "oreja_der")):
        b0 = head_point(0.1, side * 0.05, 0.035)
        sp.bones[n] = (tuple(b0), tuple(b0 + Vector((side * 0.04, 0.025, 0.12))), "cabeza")
    c0 = bone_head("cuello"); c1 = bone_tail("cuello"); c2 = bone_tail("nuca"); hp = head_point(0.12, 0, -0.05)
    a1 = (c1 - c0); a2 = (c2 - c1)
    sp.neck_keys = [   # grueso, con la gola de pelo (los anillos en mechones)
        (c0 + Vector((0, 0.05, -0.05)), a1, 0.14, 0.19, 0.12, {"pecho": 1.0}),
        (c0.lerp(c1, 0.5), a1, 0.136, 0.18, 0.11, {"pecho": 0.35, "cuello": 0.65}),
        (c1, (a1 + a2) / 2, 0.122, 0.15, 0.10, {"cuello": 0.5, "nuca": 0.5}),
        (c1.lerp(c2, 0.55), a2, 0.102, 0.122, 0.08, {"nuca": 0.85, "cabeza": 0.15}),
        (hp, a2, 0.075, 0.09, 0.06, {"cabeza": 1.0}),
    ]

def lobo_mats(sp):
    def trunk_mat(c, n, k):
        if n.z < -0.6 or k in (5, 6): return "Claro"
        if c.y < -0.47 and n.y < -0.3 and c.z < 0.72: return "Claro"    # el pecho
        if n.z > 0.72 and -0.45 < c.y < 0.38: return "Oscuro"           # la montura
        return "Pelo"
    def neck_mat(c, n, T):
        if n.dot(T) > 0.3: return "Claro"
        if n.dot(T) < -0.6: return "Oscuro"
        return "Pelo"
    def head_mat(t, u, n, c):
        front = n.dot(sp.hup)
        if t > 0.93 and u > -0.035: return "Nariz"
        if t > 0.98: return "Nariz"
        if front < -0.55 and t > 0.35: return "Boca"          # el paladar: se ve con la boca abierta
        if t > 0.35 and u < -0.025: return "Claro"            # los costados del hocico, claros
        if t < 0.35 and u < -0.055: return "Claro"            # los cachetes
        if front > 0.6 and t < 0.25: return "Oscuro"
        return "Pelo"
    def jaw_mat(t, n): return "Boca" if n.dot(sp.hup) > 0.5 else "Claro"
    def ear_mat(n, thin, s_): return "Oreja_In" if n.dot(thin) > 0.4 else "Oscuro"
    def leg_mat(c, n, leg):
        if c.z < 0.36: return "Patas"
        if n.dot(Vector((-side_x(leg), 0, 0))) > 0.4: return "Claro"
        return "Pelo"
    def tail_mat(n, along):
        if along > 0.82: return "Oscuro"
        if n.z > 0.35 or n.y > 0.6: return "Oscuro"
        if n.y < -0.4: return "Claro"
        return "Pelo"
    sp.trunk_mat, sp.neck_mat, sp.head_mat, sp.jaw_mat = trunk_mat, neck_mat, head_mat, jaw_mat
    sp.ear_mat, sp.leg_mat, sp.tail_mat = ear_mat, leg_mat, tail_mat
    sp.ear_thin = lambda side: Vector((-side * 0.2, -1.0, 0.1)).normalized()

def lobo_extras(sp):
    for side in (1, -1):   # los colmillos: arriba bajan, abajo suben (con la boca cerrada quedan adentro)
        b = head_point(0.86, side * 0.026, -0.058)
        v, f = tube_geo([b, b - sp.hup * 0.016, b - sp.hup * 0.03], [0.007, 0.005, 0.001], 4)
        make_obj("Diente", v, f, ["Diente"] * len(f), [{"cabeza": 1.0}] * len(v), "colmillos")
        b = head_point(0.9, side * 0.021, -0.066)
        v, f = tube_geo([b, b + sp.hup * 0.013, b + sp.hup * 0.024], [0.006, 0.0045, 0.001], 4)
        make_obj("Diente", v, f, ["Diente"] * len(f), [{"quijada": 1.0}] * len(v), "colmillos")
        for t in (0.6, 0.72):   # las muelas, a los costados
            b = head_point(t, side * 0.036, -0.072)
            v, f = tube_geo([b, b - sp.hup * 0.012], [0.006, 0.002], 4)
            make_obj("Diente", v, f, ["Diente"] * len(f), [{"cabeza": 1.0}] * len(v), "colmillos")
    # La nariz: la trufa negra
    v, f = box_geo(head_point(0.99, 0, -0.015), (0.046, 0.034, 0.036), sp.hax, sp.hup)
    make_obj("Trufa", v, f, ["Nariz"] * len(f), [{"cabeza": 1.0}] * len(v), "cabeza")
    # El lomo erizado: la crin de la nuca (quieta) y la de la cruz (se levanta al gruñir)
    rows = ((0.0, 1.0), (0.035, 0.75), (-0.035, 0.75))
    neck_pts = [head_point(-0.02, 0, 0.035), Vector((0, -0.58, 0.875)), Vector((0, -0.5, 0.825))]
    crest(neck_pts, [0.026, 0.034, 0.034], 0.03, "Oscuro", lambda v: {"nuca": 0.6, "cuello": 0.4}, None, teeth=3, lean=1.3, rows=rows, seed=11)
    back = [Vector((0, y, z)) for (y, z) in ((-0.5, 0.82), (-0.38, 0.834), (-0.24, 0.822), (-0.08, 0.802), (0.06, 0.79))]
    crest(back, [0.034, 0.034, 0.03, 0.022, 0.012], 0.032, "Oscuro", lambda v: trunk_weights(v.y), "crin", teeth=3, lean=1.3, rows=rows, seed=13)

def lobo_dead_carry(sp):
    sp.dead = {
        "z": 0.165,
        "flex": -4,
        "neck": [4, -4], "nape": [-4, 0], "head": [-4, 0, 30],
        "ears": [10, 0, 30],
        "tail": [[30, 25], [6, 8], [0, 0]],
        "jaw": 10,
        "legs": {
            "del_der": (0.62, -0.26, 0.03, 10), "tra_der": (0.62, 0.22, 0.03, 14),
            "del_izq": (0.56, -0.38, 0.07, 18), "tra_izq": (0.56, 0.34, 0.07, 22),
        },
    }
    sp.carry = {
        "pitch": -14, "flex": 30,
        "neck": [50, 0], "nape": [20, 0], "head": [26, 0, 0],
        "ears": [30, 0, 30],
        "tail": [[-30, 0], [-5, 0], [0, 0]],
        "jaw": 10,
        "legs": {"del": (0.01, 0.05, 0.62, 15, 0.6), "tra": (0.01, -0.05, 0.62, 20, 0.6)},
    }

def lobo_anims(sp):
    def quieto(t):
        p = standing(Pose(), math.sin(2 * math.pi * 5 * t), math.sin(2 * math.pi * t))
        look = 24 * window(t, 0.12, 0.38, 0.08) - 20 * window(t, 0.58, 0.82, 0.08)
        p.neck = [2 + 3 * pulse(t, 0.5, 0.08), look * 0.45]
        p.nape = [0, look * 0.3]
        p.head = [-1, look * 0.25, -look * 0.1]
        p.ears = [[0, 30 * pulse(t, 0.08, 0.02) + 18 * pulse(t, 0.47, 0.02), 0], [0, 28 * pulse(t, 0.3, 0.02) + 22 * pulse(t, 0.9, 0.02), 0]]
        sway = math.sin(2 * math.pi * 2 * t)
        p.tail = [[4, 5 * sway], [2, 7 * sway], [2, 9 * sway]]
        return p
    loop("quieto", 192, quieto)
    stand0 = quieto(0.0)

    def walk_body(p, t, low=0.0, head_low=0.0):
        p.off = Vector((0, 0, -0.035 - low + 0.009 * math.cos(4 * math.pi * (t - 0.1))))
        p.roll = 1.2 * math.sin(2 * math.pi * (t - 0.05))
        p.yaw = 0.8 * math.sin(2 * math.pi * (t + 0.15))
        p.pitch = 0.6 * math.cos(4 * math.pi * t) + low * 10
        p.flex = 1.0 * math.sin(4 * math.pi * (t - 0.1))
        nod = math.cos(4 * math.pi * (t - 0.3))
        p.neck = [5 + 2.5 * nod + head_low, -1.5 * math.sin(2 * math.pi * t)]
        p.nape = [1 * nod, 0]
        p.head = [-2 * nod - head_low * 0.4, 1.0 * math.sin(2 * math.pi * t), 0]
        p.ears = [[2, 4, 0], [2, 4, 0]]
        p.tail = [[2, 6 * math.sin(2 * math.pi * (t - 0.2))], [2, 8 * math.sin(2 * math.pi * (t - 0.3))], [2, 10 * math.sin(2 * math.pi * (t - 0.4))]]
    LS = {"tra_izq": 0.0, "del_izq": 0.25, "tra_der": 0.5, "del_der": 0.75}
    gait("caminar", 20, 1.1 * 20 / FPS, LS, 0.6, walk_body,
         {"del": {"lift": 0.1, "curl": 50, "bend": 80, "bend_peak": 0.4, "scap": 0.04, "heel": 16, "center": -0.005},
          "tra": {"lift": 0.085, "curl": 40, "bend": 40, "bend_peak": 0.35, "heel": 18, "center": -0.025}})

    # Olfatear: casi parado, la nariz al suelo, barre a los lados (avanza apenas: V_olfatear)
    low = Pose(); low.pitch = 4.0; low.off = Vector((0, 0.02, -0.05))
    neck_to(low, (-0.70, 0.05), 62)
    def sniff_body(p, t):
        walk_body(p, t, low=0.02)
        p.pitch = low.pitch + 0.4 * math.cos(4 * math.pi * t); p.off += Vector((0, 0.02, -0.02))
        sweep = 14 * math.sin(2 * math.pi * t)
        sn = math.sin(2 * math.pi * 14 * t) * (0.5 + 0.5 * math.sin(2 * math.pi * 3 * t))
        p.neck = [low.neck[0], sweep * 0.5]; p.nape = [low.nape[0] + 1.5 * sn, sweep * 0.3]; p.head = [low.head[0] + 2.5 * sn, sweep * 0.3, -sweep * 0.15]
        p.ears = [[0, -8, 0], [0, -8, 0]]
        p.tail = [[6, 8 * math.sin(2 * math.pi * t)], [2, 10 * math.sin(2 * math.pi * (t - 0.1))], [2, 12 * math.sin(2 * math.pi * (t - 0.2))]]
    gait("olfatear", 36, 0.3 * 36 / FPS, LS, 0.75, sniff_body,
         {"del": {"lift": 0.06, "curl": 40, "bend": 60, "bend_peak": 0.4, "scap": 0.02, "heel": 10, "center": 0.0},
          "tra": {"lift": 0.05, "curl": 30, "bend": 30, "bend_peak": 0.35, "heel": 12, "center": -0.02}})

    def trot_body(p, t):
        p.off = Vector((0, 0, -0.05 - 0.012 * math.cos(4 * math.pi * (t - 0.18))))
        p.roll = 1.5 * math.sin(2 * math.pi * t)
        p.pitch = 0.8 * math.cos(4 * math.pi * (t - 0.1))
        p.flex = 1.2 * math.sin(4 * math.pi * (t - 0.05))
        p.neck = [9 + 1.5 * math.cos(4 * math.pi * (t - 0.25)), 0]; p.nape = [2, 0]; p.head = [-6, 0, 0]
        p.ears = [[0, -4, 8], [0, -4, 8]]
        p.tail = [[8, 4 * math.sin(2 * math.pi * t)], [3, 6 * math.sin(2 * math.pi * (t - 0.1))], [2, 8 * math.sin(2 * math.pi * (t - 0.2))]]
    gait("trotar", 14, 2.4 * 14 / FPS, {"tra_izq": 0.0, "del_der": 0.0, "tra_der": 0.5, "del_izq": 0.5}, 6 / 14, trot_body,
         {"del": {"lift": 0.13, "curl": 60, "bend": 95, "bend_peak": 0.38, "scap": 0.05, "heel": 20, "heel_at": 0.6, "center": 0.0},
          "tra": {"lift": 0.11, "curl": 45, "bend": 45, "bend_peak": 0.4, "heel": 22, "heel_at": 0.6, "center": -0.025}})

    def run_body(p, t):   # galope rotado: atrás-izq, atrás-der, adelante-der, adelante-izq; el lomo se estira y se recoge
        p.off = Vector((0, 0, -0.095 - 0.035 * math.cos(4 * math.pi * (t - 0.14))))
        p.pitch = -6 * math.cos(2 * math.pi * (t - 0.2))
        p.flex = -9 * math.cos(2 * math.pi * (t - 0.2)); p.stretch = 0.04 * math.cos(2 * math.pi * (t - 0.22))
        p.roll = 2 * math.sin(2 * math.pi * t)
        p.neck = [14 + 5 * math.cos(2 * math.pi * (t - 0.2)), 0]; p.nape = [2, 0]; p.head = [-12, 0, 0]
        p.ears = [[0, -6, 30], [0, -6, 30]]
        p.tail = [[22 - 8 * math.cos(2 * math.pi * (t - 0.3)), 0], [6, 0], [4, 0]]
        p.jaw = [6, 0]
    gait("correr", 10, 5.5 * 10 / FPS, {"tra_izq": 0.0, "tra_der": 0.1, "del_der": 0.4, "del_izq": 0.5}, 0.3, run_body,
         {"del": {"lift": 0.2, "lift_peak": 0.35, "curl": 80, "curl_peak": 0.3, "bend": 115, "bend_peak": 0.32, "scap": 0.085, "heel": 22, "heel_at": 0.5, "center": 0.035},
          "tra": {"lift": 0.16, "lift_peak": 0.55, "curl": 55, "curl_peak": 0.5, "bend": 55, "bend_peak": 0.55, "heel": 25, "heel_at": 0.5, "center": -0.03}})

    # Acechar: bajo, la cabeza baja y adelantada, el paso lento y medido
    def stalk_body(p, t):
        p.off = Vector((0, 0.02, -0.13 + 0.004 * math.cos(4 * math.pi * (t - 0.1))))
        p.roll = 0.8 * math.sin(2 * math.pi * (t - 0.05))
        p.pitch = 3.0
        p.neck = [24, -1 * math.sin(2 * math.pi * t)]; p.nape = [-4, 0]; p.head = [-14, 0.5 * math.sin(2 * math.pi * t), 0]
        p.ears = [[-6, -14, 0], [-6, -14, 0]]
        p.tail = [[-6, 0], [0, 0], [0, 0]]
    gait("acechar", 36, 0.5 * 36 / FPS, LS, 0.72, stalk_body,
         {"del": {"lift": 0.11, "lift_peak": 0.5, "curl": 55, "bend": 95, "bend_peak": 0.45, "scap": 0.03, "heel": 12, "center": -0.01, "stance_bend": 6},
          "tra": {"lift": 0.07, "lift_peak": 0.45, "curl": 35, "bend": 40, "bend_peak": 0.4, "heel": 14, "center": -0.03}})

    # Gruñir: la amenaza: la cabeza baja, los dientes, el lomo erizado, la cola tiesa
    def grunir(t):
        p = Pose()
        tremble = math.sin(2 * math.pi * 16 * t)
        snarl = pulse(t, 0.25, 0.08) + pulse(t, 0.72, 0.08)
        p.off = Vector((0, -0.03 + 0.003 * tremble, -0.07 + 0.006 * math.sin(2 * math.pi * 2 * t)))
        p.pitch = 5
        p.neck = [16 + 3 * snarl, 0]; p.nape = [-6, 0]; p.head = [-8 - 6 * snarl + 0.6 * tremble, 0, 0]
        p.jaw = [12 + 8 * snarl + 1.5 * math.sin(2 * math.pi * 6 * t), 0]
        p.ears = [[-4, -10, 32], [-4, -10, 32]]
        p.crin = 0.045
        p.tail = [[38, 0], [6, 0], [0, 0]]
        for leg in ("del_izq", "del_der"):
            g0, dp0, a0 = rest_leg(leg)[1:]
            p.legs[leg] = ("G", g0 + Vector((side_x(leg) * 0.025, -0.05, 0)), dp0, a0 + math.radians(6))
        return p
    loop("grunir", 48, grunir)
    snarl0 = grunir(0.0)

    # Atacar: se agazapa, salta corto con la boca abierta, muerde en el aire y cae; vuelve a su lugar
    crouch = snarl0.copy(); crouch.off = Vector((0, 0.06, -0.12)); crouch.pitch = 4; crouch.jaw = [10, 0]
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; crouch.legs[leg] = ("G", g0, dp0, a0 + math.radians(20))
    leap = crouch.copy(); leap.off = Vector((0, -0.28, 0.03)); leap.pitch = -3; leap.flex = -6; leap.stretch = 0.03
    leap.neck = [10, 0]; leap.nape = [-4, 0]; leap.head = [-8, 0, 0]; leap.jaw = [34, 0]; leap.tail = [[30, 0], [4, 0], [0, 0]]
    for leg in ("del_izq", "del_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; leap.legs[leg] = ("G", g0 + Vector((0, -0.3, 0.14)), rotv(dp0, X, 20), a0 + math.radians(45))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; leap.legs[leg] = ("G", g0, rotv(dp0, X, 25), a0)
    bite = leap.copy(); bite.off = Vector((0, -0.31, 0.01)); bite.jaw = [1, 0]; bite.head = [4, 0, 8]; bite.nape = [2, 0]; bite.neck = [14, 0]
    land = bite.copy(); land.off = Vector((0, -0.16, -0.05)); land.pitch = 5; land.flex = 2; land.stretch = 0.0; land.jaw = [8, 0]
    land.neck = [12, 0]; land.head = [-4, 0, 0]
    for leg in ("del_izq", "del_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; land.legs[leg] = ("G", g0 + Vector((0, -0.16, 0)), dp0, a0 + math.radians(8))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; land.legs[leg] = ("G", g0, dp0, a0 + math.radians(10))
    timeline("atacar", 15, [
        (0, stand0, {}),
        (3, crouch, {}),
        (7, leap, {}),
        (9, bite, {}),
        (12, land, {}),
        (15, stand0, {"del_izq": (0.0, 0.85), "del_der": (0.15, 1.0)}, {"del_izq": 0.06, "del_der": 0.06}),
    ])

    # Sentado (para aullar)
    def sit_pose():
        p = stand0.copy()
        p.pitch = -36; p.off = Vector((0, 0.12, -0.235)); p.flex = 4
        p.neck = [-22, 0]; p.nape = [-6, 0]; p.head = [-4, 0, 0]
        p.tail = [[62, 30], [10, 15], [5, 10]]
        for leg in ("del_izq", "del_der"):
            g0, dp0, a0 = rest_leg(leg)[1:]; p.legs[leg] = ("G", g0 + Vector((0, 0.17, 0)), dp0, a0)
        for leg in ("tra_izq", "tra_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.11 * sx, 0.47, 0.046)), Vector((0.02 * sx, -1, 0.0)), Vector((0, -1, 0.0)))
        return p
    sit = sit_pose()
    up = sit.copy(); up.neck = [-34, 0]; up.nape = [-14, 0]; up.head = [-24, 0, 0]; up.jaw = [3, 0]; up.ears = [[0, 0, 12], [0, 0, 12]]
    howl = up.copy(); howl.jaw = [26, 0]; howl.head = [-28, 0, 0]
    howl2 = howl.copy(); howl2.jaw = [22, 0]; howl2.head = [-31, 0, 3]; howl2.nape = [-17, 0]
    close = up.copy(); close.jaw = [2, 0]; close.neck = [-30, 0]; close.head = [-10, 0, 0]
    hind = {"tra_izq": (0.0, 0.9), "tra_der": (0.1, 1.0)}
    timeline("aullar", 76, [
        (0, stand0, {}),
        (14, sit, hind),
        (22, up, {}),
        (27, howl, {}),
        (52, howl2, {}),
        (60, close, {}),
        (76, stand0, hind, {"del_izq": 0.0}),
    ])

    # Echado: la cabeza sobre las manos, respira
    def lying(t):
        p = Pose()
        br = math.sin(2 * math.pi * 3 * t)
        p.off = Vector((0, 0.03, -0.375 + 0.004 * br)); p.pitch = -1.5; p.roll = 6
        for leg in ("del_izq", "del_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.085 * sx, -0.62, 0.04)), Vector((0, -1, 0.02)), Vector((0, -1, -0.02)))
        for leg in ("tra_izq", "tra_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.19 * sx, 0.40, 0.046)), Vector((0.02 * sx, -1, 0.0)), Vector((0.05 * sx, -1, 0.0)))
        neck_to(p, (-0.90, 0.115), 4)
        p.head[1] = 0; p.head[2] = 0
        el = 26 * pulse(t, 0.3, 0.02); er = 24 * pulse(t, 0.78, 0.02)
        p.ears = [[10, 8 + el, 6], [10, 8 + er, 6]]
        p.tail = [[-14, 22], [-18, 20], [-8, 14]]
        return p
    loop("echado", 144, lying)

    dead = dead_pose()
    still("muerto", dead)
    still("cargado", carried_pose())
    hit = stand0.copy(); hit.neck = [-12, 0]; hit.head = [-10, 0, 10]; hit.off = Vector((0, 0.03, 0.01)); hit.jaw = [16, 0]
    buckle = stand0.copy(); buckle.pitch = 10; buckle.off = Vector((0, -0.02, -0.16)); buckle.roll = -10
    buckle.neck = [18, -6]; buckle.head = [8, -4, -8]; buckle.jaw = [10, 0]
    for leg in ("del_izq", "del_der"):
        buckle.legs[leg] = ("K", Vector((0.085 * side_x(leg), -0.34, 0.035)), Vector((0, 1, 0.04)), Vector((0, 0.9, 0.4)))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]; buckle.legs[leg] = ("G", g0 + Vector((0, 0.02, 0)), dp0, a0 + math.radians(28))
    over = blend_poses(buckle, dead, 0.5, None, shoulders(buckle), shoulders(dead))
    over.roll = -55; over.off = Vector((0, 0, (sp.dead["z"] - sp.pivot.z) * 0.55 - 0.12))
    down = dead_pose(squash=0.008); down.roll = -92
    timeline("morir", 26, [
        (0, stand0, {}),
        (5, hit, {}),
        (11, buckle, {"del_izq": (0.0, 0.9), "del_der": (0.1, 1.0)}, {"del_izq": 0.04, "del_der": 0.04}),
        (17, over, {"tra_izq": (0.0, 0.85), "tra_der": (0.1, 1.0)}),
        (22, down, {}),
        (26, dead, {}),
    ])

# ═══ Main ════════════════════════════════════════════════════════════════════
def main():
    os.makedirs(OUT, exist_ok=True)
    paths = []
    for name in WANT:
        mesh = build_species(name)
        ground_check(mesh); slip_check(); loop_check()
        measure(mesh)
        paths.append(export(mesh))
        if RENDER: photos(mesh)
    verify(paths)
    print("FAUNA_LISTA", REPORT)

main()
