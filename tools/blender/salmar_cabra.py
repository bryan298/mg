# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la cabra (docs/referencias/animales/cabras_1.jpg: paneles Goat pen, The goatherd at work,
#  Winter e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_cabra.py -- <carpeta_salida> [render]
#    … -- assets/animals render        (deja assets/animals/cabra.glb; NO assets/animales/, que es el viejo)
#  "render": fotos sueltas y una tira de 8 cuadros por animación en /tmp/salmar_cabra_render/.
#
#  El método es el de la fauna pulida (salmar_fauna.py: el ciervo, el jabalí y el lobo). Este script NO
#  depende de aquel: la parte común (las piezas facetadas, el esqueleto de 27 huesos, las patas con IK de
#  dos huesos, los generadores de animación, las pruebas, la exportación y las fotos) está COPIADA tal cual
#  más abajo; lo de la cabra (la ficha, los materiales, los cuernos y la barba, y las animaciones) va al final.
#   - La ficha sale de la del ciervo, achicada a 0,70 m a la cruz (s = 0,63) y más ancha (w = 1,2): el
#     barril más hondo, el cuello más corto y echado para adelante, la cara más corta, las orejas
#     caídas para el costado, la cola cortita y parada, dos cuernos chicos que se curvan para atrás y la
#     barba bajo la quijada.
#   - Materiales con nombre fijo para que el juego le cambie el color a cada cabra:
#       "Pelaje" (el pelo: el juego lo tiñe blanco, marrón o negro), "Mancha" (la panza, el hocico, el
#       adentro de las orejas y las medias: puede quedar blanca), "Cuerno", "Pezuna", "Ojo" (también las
#       fosas de la nariz).
#   - Animaciones (cuadros a 24 por segundo, clavadas en medios cuadros, el archivo va a 48):
#       "quieto" (bucle), "caminar" (bucle), "pastar" (bucle, la cabeza abajo comiendo: pasto o la gavilla
#       del comedero), "echarse" (una vez: dobla las manos, después las patas, y queda como "echada"),
#       "echada" (bucle: rumia con la cabeza arriba), "morir" (una vez: termina volcada de costado).
#   - VELOCIDAD: "caminar" no patina a 0,60 m/s (zancada 0,45 m en 18 cuadros). La imprime ANDAR y la
#     mide PATINA.
#  Contrato con el juego (como la fauna): mira a −Y de Blender (+Z en Godot), el origen en el suelo entre
#  las patas, metros. "echarse" y "morir" arrancan en la pose del cuadro 0 de "quieto"; "echarse" termina
#  en la del cuadro 0 de "echada".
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

# ═══════════════════════════════════════════════════════════════════════════
#  La cabra (lo propio; lo de arriba es la parte común copiada de salmar_fauna.py)
# ═══════════════════════════════════════════════════════════════════════════
ESPECIES = ("cabra",)
WANT = ["cabra"]
FOTOS = "/tmp/salmar_cabra_render"
LOOPS = ("quieto", "caminar", "pastar", "echada")
V_CAMINAR = 0.60      # m/s: a esta velocidad "caminar" no patina
N_CAMINAR = 18        # cuadros (a 24) por ciclo

def ficha_cabra():
    s, w = 0.63, 1.2       # 0,70 m a la cruz; más ancha que el ciervo (el barril de la cabra)
    P = scaled(s, w)
    sp = Ficha(name="cabra", s=s, w=w, kind="cabra", hembra=True)
    sp.palette = {   # sRGB: el pelo blanco cremoso de la referencia (el juego lo tiñe por cabra)
        "Pelaje": (0.88, 0.86, 0.80), "Mancha": (0.95, 0.94, 0.91),
        "Cuerno": (0.52, 0.46, 0.38), "Pezuna": (0.16, 0.14, 0.12), "Ojo": (0.06, 0.05, 0.04),
    }
    # (y, lomo, panza, semiancho, semiancho arriba, abajo, cresta, quilla, costado arriba, costado abajo):
    # el del ciervo con la panza más honda y el lomo más recto (la cabra es un tonel sobre patas cortas)
    T = [( 0.635, 0.985, 0.74, 0.09, 0.064, 0.062, 0.0, 0.0, 0.0, 0.0),
         ( 0.575, 1.05, 0.60, 0.150, 0.11, 0.10, 0.012, 0.0, 0.014, -0.01),   # el anca, con el hueso marcado
         ( 0.42, 1.06, 0.57, 0.175, 0.12, 0.11, 0.014, 0.0, 0.014, -0.02),
         ( 0.23, 1.04, 0.56, 0.18, 0.115, 0.115, 0.01, 0.01, 0.0, 0.01),
         ( 0.02, 1.05, 0.53, 0.195, 0.125, 0.135, 0.008, 0.03, 0.0, 0.02),    # el barril, hondo
         (-0.21, 1.07, 0.54, 0.19, 0.122, 0.125, 0.01, 0.035, 0.0, 0.0),
         (-0.39, 1.10, 0.55, 0.165, 0.104, 0.104, 0.02, 0.04, 0.02, -0.02),   # la cruz
         (-0.53, 1.05, 0.58, 0.14, 0.09, 0.09, 0.01, 0.04, 0.0, 0.0),
         (-0.62, 0.95, 0.64, 0.10, 0.068, 0.064, 0.0, 0.025, 0.0, 0.0)]
    sp.trunk = [(y * s, zt * s, zb * s, a * s * w, b * s * w, c * s * w, r * s, k * s, bu * s * w, bl * s * w) for (y, zt, zb, a, b, c, r, k, bu, bl) in T]
    sp.pivot = Vector((0, 0, 0.85 * s)); sp.spine_y = 0.0; sp.spine_band = 0.16 * s
    sp.belly_mid = 0.58 * s
    sp.h = 1.30 * s
    sp.legs = {   # las del ciervo: las patas de la cabra, a esta escala, ya son cortas y firmes
        "del": [P(0.112, -0.42, 0.93), P(0.112, -0.33, 0.62), P(0.112, -0.38, 0.34), P(0.112, -0.395, 0.095), P(0.112, -0.45, 0.0)],
        "tra": [P(0.112, 0.48, 0.92), P(0.112, 0.37, 0.64), P(0.112, 0.56, 0.42), P(0.112, 0.53, 0.095), P(0.112, 0.48, 0.0)],
    }
    sp.bones = {
        "cuerpo": (tuple(P(0, 0.55, 0.85)), tuple(P(0, 0.0, 0.85)), None),
        "pecho": (tuple(P(0, 0.0, 0.85)), tuple(P(0, -0.55, 0.85)), "cuerpo"),
        # el cuello más corto y echado para adelante que el del ciervo; la cara corta y en cuña
        "cuello": (tuple(P(0, -0.48, 0.96)), tuple(P(0, -0.70, 1.11)), "pecho"),
        "nuca": (tuple(P(0, -0.70, 1.11)), tuple(P(0, -0.82, 1.26)), "cuello"),
        "cabeza": (tuple(P(0, -0.82, 1.26)), tuple(P(0, -1.10, 1.05)), "nuca"),
        # la cola cortita y PARADA: sube del anca y apenas se va para atrás
        "cola1": (tuple(P(0, 0.655, 0.99)), tuple(P(0, 0.69, 1.07)), "cuerpo"),
        "cola2": (tuple(P(0, 0.69, 1.07)), tuple(P(0, 0.715, 1.13)), "cola1"),
        "cola3": (tuple(P(0, 0.715, 1.13)), tuple(P(0, 0.73, 1.16)), "cola2"),
    }
    sp.leg_radii = {   # (semiancho, semihondo, tramo, fracción): del tronco a la pezuña
        "del": [(0.062, 0.09, 0, 0.0), (0.06, 0.09, 0, 0.5), (0.048, 0.062, 1, 0.0), (0.042, 0.052, 1, 0.5),
                (0.036, 0.042, 2, 0.0), (0.03, 0.033, 2, 0.5), (0.034, 0.037, 3, 0.0), (0.032, 0.037, 3, 0.45)],
        "tra": [(0.07, 0.115, 0, 0.0), (0.068, 0.12, 0, 0.45), (0.054, 0.08, 1, 0.0), (0.042, 0.06, 1, 0.5),
                (0.034, 0.046, 2, 0.0), (0.03, 0.033, 2, 0.5), (0.034, 0.037, 3, 0.0), (0.032, 0.037, 3, 0.45)],
    }
    sp.foot = lambda leg, p, bones: hoof(leg, p, bones, (0.09 * s, 0.07 * s * w, 0.075 * s))
    # la cabeza: (t, semiancho arriba, al medio, abajo, sobre la frente, hasta la quijada)
    H = [(-0.04, 0.046, 0.058, 0.05, 0.026, 0.10),
         ( 0.10, 0.062, 0.076, 0.06, 0.04, 0.13),
         ( 0.26, 0.068, 0.084, 0.058, 0.036, 0.138),    # los ojos, lo más ancho
         ( 0.50, 0.05, 0.06, 0.046, 0.022, 0.118),
         ( 0.78, 0.038, 0.048, 0.04, 0.012, 0.094),
         ( 0.93, 0.034, 0.042, 0.036, 0.006, 0.084),
         ( 1.00, 0.026, 0.032, 0.028, -0.006, 0.068)]
    sp.head_keys = [(t, a * s * w, b * s * w, c * s * w, u * s, d * s) for (t, a, b, c, u, d) in H]
    J = [(0.22, 0.05, 0.10, 0.15), (0.5, 0.04, 0.088, 0.128), (0.8, 0.032, 0.07, 0.10), (0.95, 0.027, 0.06, 0.088)]
    sp.jaw_keys = [(t, a * s * w, b * s, c * s) for (t, a, b, c) in J]
    sp.eye = (0.27, 0.083 * s * w, -0.03 * s, (0.016 * s, 0.042 * s, 0.03 * s))
    sp.ear_radii = [0.026, 0.062, 0.056, 0.018]   # largas y anchas (caen)
    sp.neck_star = 0.0
    sp.tail_shape = [(0, 0.0, 0.034), (0, 0.6, 0.04), (1, 0.2, 0.038), (1, 0.8, 0.03), (2, 0.6, 0.014)]
    sp.tail_sides, sp.tail_star, sp.tail_flat = 6, 0.0, (0.5, Y)
    return sp

def cabra_bones2(sp):
    """Lo que depende del marco de la cabeza: quijada, orejas (caídas para el costado), el cuello por anillos."""
    s, w = sp.s, sp.w
    sp.bones["quijada"] = (tuple(head_point(0.24, 0, -0.10 * s)), tuple(head_point(0.95, 0, -0.068 * s)), "cabeza")
    for side, n in ((1, "oreja_izq"), (-1, "oreja_der")):
        b0 = head_point(0.12, side * 0.05 * s * w, -0.005 * s)
        sp.bones[n] = (tuple(b0), tuple(b0 + Vector((side * 0.17, -0.03, -0.075)) * s), "cabeza")
    c0 = bone_head("cuello"); c1 = bone_tail("cuello"); c2 = bone_tail("nuca"); hp = head_point(0.12, 0, -0.06 * s)
    a1 = (c1 - c0); a2 = (c2 - c1)
    sp.neck_keys = [
        (c0 + Vector((0, 0.06, -0.07)) * s, a1, 0.13 * s * w, 0.19 * s, 0.11 * s, {"pecho": 1.0}),
        (c0.lerp(c1, 0.5), a1, 0.112 * s * w, 0.15 * s, 0.096 * s, {"pecho": 0.35, "cuello": 0.65}),
        (c1, (a1 + a2) / 2, 0.094 * s * w, 0.115 * s, 0.08 * s, {"cuello": 0.5, "nuca": 0.5}),
        (c1.lerp(c2, 0.55), a2, 0.078 * s * w, 0.092 * s, 0.066 * s, {"nuca": 0.85, "cabeza": 0.15}),
        (hp, a2, 0.058 * s * w, 0.068 * s, 0.052 * s, {"cabeza": 1.0}),
    ]

def cabra_mats(sp):
    s = sp.s
    def trunk_mat(c, n, k):
        if k in (5, 6) and -0.5 * s < c.y < 0.45 * s: return "Mancha"     # la panza, entre las patas
        if n.z < -0.6: return "Mancha"
        return "Pelaje"
    def neck_mat(c, n, T):
        return "Pelaje"
    def head_mat(t, u, n, c):
        if t > 0.8: return "Mancha"                         # el hocico
        if t > 0.35 and n.dot(sp.hup) > 0.55: return "Mancha"   # la lista de la frente
        return "Pelaje"
    def jaw_mat(t, n):
        return "Mancha" if t > 0.6 else "Pelaje"
    def ear_mat(n, thin, s_):
        return "Mancha" if n.dot(thin) > 0.35 else "Pelaje"
    def leg_mat(c, n, leg):
        if c.z < 0.2 * s: return "Mancha"                   # las medias
        return "Pelaje"
    def tail_mat(n, along):
        return "Pelaje"
    sp.trunk_mat, sp.neck_mat, sp.head_mat, sp.jaw_mat = trunk_mat, neck_mat, head_mat, jaw_mat
    sp.ear_mat, sp.leg_mat, sp.tail_mat = ear_mat, leg_mat, tail_mat
    sp.ear_thin = lambda side: Vector((side * 0.25, -0.35, -0.9)).normalized()   # la cara de adentro, para abajo

def cabra_extras(sp):
    s = sp.s
    # las fosas de la nariz
    for side in (1, -1):
        v, f = box_geo(head_point(1.0, side * 0.013 * s, -0.02 * s), (0.015 * s, 0.011 * s, 0.013 * s), sp.hax, sp.hup)
        make_obj("Fosa", v, f, ["Ojo"] * len(f), [{"cabeza": 1.0}] * len(v), "cabeza")
    # los cuernos: chicos, de la frente para arriba y atrás, curvados, un poco abiertos
    for side in (1, -1):
        B = head_point(0.13, side * 0.026 * s, 0.028 * s)
        def A(x, y, z): return Vector((side * x, y, z))
        pts = [B - A(0, 0, 0.01), B + A(0.008, 0.012, 0.04), B + A(0.018, 0.045, 0.075), B + A(0.03, 0.09, 0.09), B + A(0.04, 0.13, 0.075)]
        v, f = tube_geo(pts, [0.017, 0.015, 0.012, 0.008, 0.002], 5)
        make_obj("Cuerno", v, f, ["Cuerno"] * len(f), [{"cabeza": 1.0}] * len(v), "astas")
    # la barba: cuelga de la quijada, para abajo y un poco atrás
    P0 = head_point(0.70, 0, -0.088 * s)
    pts = [P0 + Vector((0, -0.005, 0.012)), P0 + Vector((0, 0.008, -0.03)), P0 + Vector((0, 0.022, -0.065)), P0 + Vector((0, 0.03, -0.085))]
    v, f = tube_geo(pts, [0.016, 0.014, 0.01, 0.003], 5, flat=(0.6, X))
    make_obj("Barba", v, f, ["Pelaje"] * len(f), [{"quijada": 1.0}] * len(v), "cabeza")

def cabra_dead(sp):
    s = sp.s
    sp.dead = {
        "z": 0.20 * s * sp.w,
        "flex": 5,
        "neck": [10, 2], "nape": [6, 0], "head": [14, 0, 40],
        "ears": [28, 10, 25],
        "tail": [[-20, 10], [0, 0], [0, 0]],
        "legs": {
            "del_der": (0.80 * s, -0.24 * s, 0.03 * s, 10), "tra_der": (0.82 * s, 0.26 * s, 0.03 * s, 14),
            "del_izq": (0.72 * s, -0.40 * s, 0.07 * s, 18), "tra_izq": (0.74 * s, 0.40 * s, 0.07 * s, 22),
        },
    }

def cabra_anims(sp):
    s = sp.s
    def quieto(t):
        p = standing(Pose(), math.sin(2 * math.pi * 4 * t), math.sin(2 * math.pi * t))
        look = 24 * window(t, 0.12, 0.40, 0.08) - 20 * window(t, 0.58, 0.82, 0.08)
        p.neck = [3 * pulse(t, 0.5, 0.06), look * 0.5]
        p.nape = [0, look * 0.3]
        p.head = [-2 * pulse(t, 0.5, 0.06), look * 0.25, -look * 0.1]
        chew = window(t, 0.45, 0.95, 0.05)   # rumia
        p.jaw = [4 * chew * max(0.0, math.sin(2 * math.pi * 10 * t)), 3 * chew * math.sin(2 * math.pi * 10 * t + 1.0)]
        el = 14 * pulse(t, 0.07, 0.02) + 10 * pulse(t, 0.5, 0.018)
        er = 16 * pulse(t, 0.33, 0.02) + 10 * pulse(t, 0.9, 0.018)
        p.ears = [[-el * 0.5, el * 0.4, 0], [-er * 0.5, er * 0.4, 0]]
        flick = pulse(t, 0.22, 0.015) + pulse(t, 0.25, 0.015) + pulse(t, 0.7, 0.015)
        p.tail = [[0, 18 * math.sin(2 * math.pi * 6 * t) * min(1.0, flick)], [0, 0], [0, 0]]   # la cola menea de costado
        return p
    loop("quieto", 192, quieto)
    stand0 = quieto(0.0)

    low = Pose(); low.pitch = 8.0; low.off = Vector((0, 0.02 * s, -0.07 * s))
    neck_to(low, (-0.80 * s, 0.05 * s), 70)   # el hocico en el pasto, delante de las manos
    def pastar(t):
        reach = 1.0 - window(t, 0.55, 0.85, 0.08)
        sweep = 12 * math.sin(2 * math.pi * t) * reach
        p = Pose()
        p.pitch = low.pitch * reach; p.off = low.off * reach
        p.neck[0], p.nape[0], p.head[0] = lerp(-2, low.neck[0], reach), lerp(0, low.nape[0], reach), lerp(0, low.head[0], reach)
        p.neck[1] = sweep * 0.5; p.nape[1] = sweep * 0.3; p.head[1] = sweep * 0.3; p.head[2] = -sweep * 0.2
        b = standing(Pose(), math.sin(2 * math.pi * 3 * t)); p.off += b.off
        for at in (0.08, 0.2, 0.33, 0.45, 0.95):   # los tirones: arranca y mastica
            k = pulse(t, at, 0.025) * reach
            p.head[0] -= 9 * k; p.head[2] += 7 * k; p.nape[0] -= 4 * k
        chew = 1.0 - max(pulse(t, a, 0.03) for a in (0.08, 0.2, 0.33, 0.45, 0.95))
        p.jaw = [7 * chew * max(0.0, math.sin(2 * math.pi * 14 * t)), 3 * chew * math.sin(2 * math.pi * 14 * t + 1.2)]
        up = 1 - reach
        p.ears = [[6 * reach, 6 + 20 * pulse(t, 0.68, 0.03), 0], [6 * reach, 6 + 18 * pulse(t, 0.76, 0.03), 0]]
        flick = pulse(t, 0.3, 0.02)
        p.tail = [[0, 16 * math.sin(2 * math.pi * 8 * t) * flick], [0, 0], [0, 0]]
        return p
    loop("pastar", 144, pastar)

    # Al paso: atrás-izq, adelante-izq, atrás-der, adelante-der (como el ciervo, a su escala)
    def walk_body(p, t):
        p.off = Vector((0, 0, (-0.02 + 0.007 * math.cos(4 * math.pi * (t - 0.1))) * s))
        p.roll = 1.6 * math.sin(2 * math.pi * (t - 0.05))
        p.yaw = 1.0 * math.sin(2 * math.pi * (t + 0.15))
        p.pitch = 0.6 * math.cos(4 * math.pi * t)
        p.flex = 0.8 * math.sin(4 * math.pi * (t - 0.1))
        nod = math.cos(4 * math.pi * (t - 0.3))
        p.neck = [3.0 + 3.0 * nod, -1.5 * math.sin(2 * math.pi * t)]
        p.nape = [1.5 * nod, 0.0]
        p.head = [-2.0 * nod, 1.0 * math.sin(2 * math.pi * t), 0.0]
        p.ears = [[4 + 4 * nod, 2, 0], [4 + 4 * nod, 2, 0]]   # las orejas caídas rebotan
        p.tail = [[0, 6 * math.sin(2 * math.pi * (t - 0.2))], [0, 4 * math.sin(2 * math.pi * (t - 0.3))], [0, 0]]
    gait("caminar", N_CAMINAR, V_CAMINAR * N_CAMINAR / FPS, {"tra_izq": 0.0, "del_izq": 0.25, "tra_der": 0.5, "del_der": 0.75}, 0.62, walk_body,
         {"del": {"lift": 0.12 * s, "curl": 50, "bend": 85, "bend_peak": 0.4, "scap": 0.04 * s, "heel": 16, "center": -0.01 * s},
          "tra": {"lift": 0.10 * s, "curl": 40, "bend": 40, "bend_peak": 0.35, "scap": 0.0, "heel": 18, "center": -0.02 * s}})

    # Echada (como se echan las cabras): las manos dobladas debajo del pecho, las patas plegadas, la panza
    # en el suelo, la cabeza arriba y rumiando
    def lying(t):
        p = Pose()
        br = math.sin(2 * math.pi * 3 * t)
        p.off = Vector((0, 0.02 * s, -0.47 * s + 0.004 * br)); p.pitch = -2.0; p.roll = 4
        for leg in ("del_izq", "del_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.10 * sx * s, -0.46 * s, 0.045 * s)), Vector((0.05 * sx, 1, -0.02)), Vector((0, 0.7, 0.5)))
        for leg in ("tra_izq", "tra_der"):
            sx = side_x(leg)
            p.legs[leg] = ("K", Vector((0.21 * sx * s, 0.56 * s, 0.055 * s)), Vector((0.22 * sx, -1, 0.0)), Vector((0.15 * sx, -1, 0.06)))
        p.neck = [-14, 0]; p.nape = [-4, 0]; p.head = [4, 0, 0]
        look = 18 * window(t, 0.15, 0.4, 0.06) - 14 * window(t, 0.6, 0.85, 0.06)
        p.neck[1] = look * 0.5; p.head[1] = look * 0.3
        p.jaw = [4 * max(0.0, math.sin(2 * math.pi * 12 * t)), 3 * math.sin(2 * math.pi * 12 * t + 1.0)]
        el = 14 * pulse(t, 0.3, 0.02); er = 12 * pulse(t, 0.78, 0.02)
        p.ears = [[8 - el * 0.5, 4 + el * 0.4, 0], [8 - er * 0.5, 4 + er * 0.4, 0]]
        p.tail = [[-10, 0], [-6, 0], [0, 0]]
        return p
    loop("echada", 144, lying)
    lie0 = lying(0.0)

    # Echarse: baja la cabeza, dobla las manos (queda arrodillada), después pliega las patas y se acomoda
    kneel = stand0.copy(); kneel.pitch = 14; kneel.off = Vector((0, -0.03 * s, -0.20 * s))
    kneel.neck = [6, 0]; kneel.nape = [2, 0]; kneel.head = [4, 0, 0]
    for leg in ("del_izq", "del_der"):
        sx = side_x(leg)
        kneel.legs[leg] = ("K", Vector((0.10 * sx * s, -0.40 * s, 0.045 * s)), Vector((0.03 * sx, 1, 0.02)), Vector((0, 0.8, 0.45)))
    sink = lie0.copy(); sink.off = lie0.off + Vector((0, 0, 0.03 * s)); sink.roll = 2; sink.neck = [-6, 0]; sink.head = [4, 0, 0]
    timeline("echarse", 40, [
        (0, stand0, {}),
        (8, stand0.copy(), {}),
        (18, kneel, {"del_izq": (0.0, 0.9), "del_der": (0.12, 1.0)}, {"del_izq": 0.04 * s, "del_der": 0.04 * s}),
        (31, sink, {"tra_izq": (0.0, 0.9), "tra_der": (0.1, 1.0)}, {"tra_izq": 0.05 * s, "tra_der": 0.05 * s}),
        (40, lie0, {}),
    ])

    # Morir: se estremece, le fallan las manos, cae de rodillas y se vuelca de costado
    dead = dead_pose()
    hit = stand0.copy(); hit.neck = [-12, 0]; hit.nape = [-6, 0]; hit.head = [-8, 0, 6]; hit.off = Vector((0, 0.02 * s, 0.01 * s))
    hit.ears = [[-10, -6, 10], [-10, -6, 10]]; hit.tail = [[20, 0], [8, 0], [0, 0]]
    kn = stand0.copy(); kn.pitch = 16; kn.off = Vector((0, -0.04 * s, -0.24 * s)); kn.roll = -6
    kn.neck = [26, -8]; kn.nape = [10, -4]; kn.head = [12, -4, -8]
    for leg in ("del_izq", "del_der"):
        sx = side_x(leg)
        kn.legs[leg] = ("K", Vector((0.12 * sx * s, -0.36 * s, 0.045 * s)), Vector((0.0, 1, 0.04)), Vector((0, 0.85, 0.5)))
    for leg in ("tra_izq", "tra_der"):
        g0, dp0, a0 = rest_leg(leg)[1:]
        kn.legs[leg] = ("G", g0 + Vector((0, 0.03 * s, 0)), dp0, a0 + math.radians(25))
    over = blend_poses(kn, dead, 0.5, None, shoulders(kn), shoulders(dead))
    over.roll = -55; over.off = Vector((0, 0, (sp.dead["z"] - sp.pivot.z) * 0.55 - 0.16 * s))
    down = dead_pose(squash=0.008 * s); down.roll = -92
    timeline("morir", 27, [
        (0, stand0, {}),
        (5, hit, {}),
        (11, kn, {"del_izq": (0.0, 0.9), "del_der": (0.1, 1.0)}, {"del_izq": 0.05 * s, "del_der": 0.05 * s}),
        (18, over, {"tra_izq": (0.0, 0.85), "tra_der": (0.1, 1.0)}),
        (23, down, {}),
        (27, dead, {}),
    ])

def build_species(name):
    global SP, ARM
    reset_state()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = OUT_FPS
    SP = ficha_cabra(); head_frame(); cabra_bones2(SP); cabra_mats(SP); cabra_dead(SP)
    build_bones()
    ARM = build_rig()
    build_trunk(); build_neck(); build_head(); build_legs(); build_tail(); cabra_extras(SP)
    mesh = finish(ARM)
    cache_rest(ARM)
    cabra_anims(SP)
    ARM.animation_data.action = None
    return mesh

def photos(mesh):
    """Fotos sueltas y una tira de 8 cuadros por animación, en FOTOS (no en la carpeta de salida)."""
    d = FOTOS; os.makedirs(d, exist_ok=True)
    cam = setup_photo()
    k = SP.h / 1.1
    def V(x, y, z): return (x * k, y * k, z * k)
    look = V(0, -0.15, 0.55)
    shots = [("lado.png", "quieto", 0, V(6.4, -0.3, 1.1), look),
             ("tres_cuartos.png", "quieto", 0, V(4.4, -4.8, 2.2), look),
             ("frente.png", "quieto", 0, V(0.6, -6.2, 1.4), look),
             ("atras.png", "quieto", 0, V(-2.0, 5.8, 2.0), look),
             ("juego.png", "quieto", 0, V(3.2, -5.4, 5.8), V(0, -0.1, 0.4)),   # la cámara del juego, de arriba a 3/4
             ("pastar.png", "pastar", 20, V(4.6, -3.6, 1.7), V(0, -0.3, 0.4)),
             ("echada.png", "echada", 20, V(4.4, -3.4, 2.4), V(0, -0.2, 0.3)),
             ("morir_fin.png", "morir", 27 * SUB, V(4.4, -3.4, 2.6), V(0.3, -0.1, 0.2))]
    for (fn, a, f, loc, lk) in shots:
        shoot(cam, os.path.join(d, fn), a, f, loc, lk)
    for act in sorted(bpy.data.actions, key=lambda a: a.name):
        n = int(act.frame_range[1])
        frames = [round(n * i / 7) for i in range(8)]
        files = []
        lk = V(0, -0.2, 0.5)
        loc = V(5.2, -1.6, 1.4) if act.name not in ("morir", "echada", "echarse") else V(4.4, -3.4, 2.4)
        for i, f in enumerate(frames):
            fp = os.path.join(d, "_c%02d.png" % i)
            shoot(cam, fp, act.name, f, loc, lk, res=(400, 290)); files.append(fp)
        hoja(files, os.path.join(d, "tira_%s.png" % act.name), 4)
    print("FOTOS", d)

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
    print("CABRA_LISTA", REPORT)

main()
