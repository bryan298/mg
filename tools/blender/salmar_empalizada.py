# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · las defensas de madera (docs/referencias/defensa/empalizada_1.jpg: paneles Palisade wall, Gate,
#  Watchtower, Construction stages, Keeping the wolves out e Icons). Se copia la IMAGEN, no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_empalizada.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar render                    (todas, con fotos)
#    … -- assets/buildings/salmar render porton             (esa sola, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_empalizada_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, triángulos, bisagras, Puesto y Escalera) quedan en <fotos>/medidas.json.
#
#  La empalizada la TRAZA el jugador como una línea: el juego la arma repitiendo MÓDULOS a lo largo de la
#  línea, así que los módulos empalman sin hueco ni solape (el largo va sobre X de Blender, centrado).
#  - empalizada_tramo:     un tramo recto de 2,0 m (x de −1 a +1): ocho troncos parados con la punta afilada
#                          clara, de alturas apenas distintas (2,35–2,6 m a la punta), atados con dos bandas de
#                          soga, metidos en un bordo bajo de tierra; sin puntales (el usuario no los quiso, 7-dic).
#                          Las bandas y el bordo llegan justo a ±1 con el mismo corte en las dos puntas.
#  - empalizada_poste:     el poste grueso de esquina o de punta (escuadrado, 0,38 m, de tope plano), centrado.
#  - armazon_empalizada:   la etapa 1: la zanja cavada con la tierra a los lados, la soga tendida en estacas y
#                          dos troncos acostados esperando.
#  - porton:               el portón, de 3,0 m (x de −1,5 a +1,5) para reemplazar tramos en la línea: dos postes
#                          altos con la viga de arriba atada y sus riostras, y la puerta doble de tablas con los
#                          flejes oscuros. Las hojas son objetos aparte, "Hoja_izq" y "Hoja_der", con el ORIGEN EN
#                          SU BISAGRA (junto al poste): el juego las abre girándolas sobre Z (vertical). Cerradas
#                          por defecto; se abren hacia adentro (+Y): Hoja_izq con +ángulo, Hoja_der con −ángulo.
#  - armazon_porton:       los postes y la viga, sin hojas.
#  - torre_vigia:          la torre (~6,4 m): cuatro patas de tronco con cruces en X, la escalera adelante (−Y),
#                          la plataforma cuadrada de 2,4 m a 4 m con la baranda de tablas a la cintura (con el
#                          hueco de la escalera) y el techo en punta de tablas sobre cuatro postes cortos.
#                          "Puesto": donde se para el arquero, a la altura del piso de la plataforma;
#                          "Escalera": el pie de la escalera en el suelo, donde el aldeano empieza a subir.
#  - armazon_torre_vigia:  la etapa del medio: las patas con las cruces y la plataforma pelada, con la escalera;
#                          sin baranda ni techo.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot), el origen en el suelo. No depende de
#  ningún otro script: los ayudantes están copiados de salmar_ahumadero.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_empalizada_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los troncos: corteza cálida, la más oscura, y la punta afilada clara
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Corteza_Media": (0.42, 0.28, 0.16),
    "Punta": (0.84, 0.70, 0.49), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.38, 0.26, 0.15),
    "Soga": (0.80, 0.70, 0.47), "Soga_Osc": (0.66, 0.56, 0.36),
    "Tabla": (0.62, 0.44, 0.27), "Tabla_Media": (0.54, 0.38, 0.22), "Tabla_Osc": (0.42, 0.29, 0.17),
    "Tabla_Techo": (0.56, 0.40, 0.25), "Tabla_Techo_Osc": (0.46, 0.32, 0.19),
    "Hierro": (0.20, 0.19, 0.19),
    "Tierra": (0.42, 0.33, 0.24), "Tierra_Osc": (0.33, 0.25, 0.18), "Tierra_Zanja": (0.25, 0.19, 0.14),
}
FINISH = {"Hierro": (0.6, 0.4)}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    rough, metal = FINISH.get(n, (0.9, 0.0))
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def mesh_obj(name, verts, faces, mat):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def _fix_normals(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free(); o.data.update()

def _obox_verts(P0, P1, n, w, d):
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized(); n = Vector(n)
    n = (n - n.dot(t) * t).normalized(); s = t.cross(n).normalized()
    hw, hd = s * (w / 2), n * (d / 2)
    vs = [a - hw - hd, a + hw - hd, a + hw + hd, a - hw + hd, b - hw - hd, b + hw - hd, b + hw + hd, b - hw + hd]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return vs, fs

def _wind(vs, fs, center):
    """Da vuelta las caras que miran hacia adentro (sólidos convexos: se compara con el centro)."""
    out = []
    c = Vector(center)
    for f in fs:
        p = [Vector(vs[i]) for i in f]
        nrm = (p[1] - p[0]).cross(p[2] - p[0])
        mid = sum(p, Vector()) / len(p)
        out.append(tuple(f) if nrm.dot(mid - c) >= 0 else tuple(f)[::-1])
    return out

class Acc:
    """Muchas piezas chicas juntadas en una malla por material, sin un objeto por pieza (de
    salmar_ahumadero.py). Cada pieza trae sus caras ya con la vuelta correcta (no se recalcula: hay
    piezas abiertas, como los troncos enterrados sin tapa abajo)."""
    def __init__(self): self.d = {}
    def add(self, mat, verts, faces):
        V, F = self.d.setdefault(mat, ([], []))
        o = len(V); V.extend([tuple(v) for v in verts]); F.extend([tuple(i + o for i in f) for f in faces])
    def board(self, mat, P0, P1, n, w, d, caps=True):
        vs, fs = _obox_verts(P0, P1, n, w, d)
        c = sum((Vector(v) for v in vs), Vector()) / 8
        fs = _wind(vs, fs, c)
        self.add(mat, vs, fs if caps else fs[2:])
    def build(self, name="piezas"):
        for mat, (V, F) in self.d.items():
            if V: mesh_obj(name, V, F, mat)
        self.d = {}

def ring(cx, cy, z, r, sides, rot):
    return [(cx + r * math.cos(rot + math.tau * k / sides), cy + r * math.sin(rot + math.tau * k / sides), z) for k in range(sides)]

def stake(acc, x, y, r, h, tip, bark, sides=6, z0=-0.06, rot=math.pi / 2, lean=(0.0, 0.0), tipmat="Punta"):
    """Un tronco parado con la punta afilada clara: el prisma de corteza (sin tapa abajo, va enterrado) y
    el cono de la punta. `lean` corre la punta (x, y) para que no queden todos derechos."""
    zt = h - tip
    lx, ly = lean
    B = ring(x, y, z0, r, sides, rot)
    T = ring(x + lx * zt / h, y + ly * zt / h, zt, r, sides, rot)
    V = B + T; F = []
    for k in range(sides):
        j = (k + 1) % sides
        F.append((k, j, sides + j, sides + k))
    acc.add(bark, V, F)
    apex = (x + lx, y + ly, h)
    T2 = [(px, py, pz) for (px, py, pz) in T]
    F2 = [(k, (k + 1) % sides, sides) for k in range(sides)]
    acc.add(tipmat, T2 + [apex], F2)

def post_flat(acc, x, y, r, z0, z1, bark, top="Tronco_Corte", sides=6, rot=math.pi / 2):
    """Un poste redondo de tope plano y claro (el corte)."""
    B = ring(x, y, z0, r, sides, rot); T = ring(x, y, z1, r, sides, rot)
    F = [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)]
    acc.add(bark, B + T, F)
    acc.add(top, T, [tuple(range(sides))])

def pole(acc, a, b, r, mat, sides=5, caps=True):
    """Un palo de `a` a `b` facetado (los puntales, las riostras, los largueros de la escalera)."""
    a = Vector(a); b = Vector(b); t = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    N = (ref - ref.dot(t) * t).normalized(); Bv = t.cross(N)
    A = [a + r * (math.cos(math.tau * k / sides) * N + math.sin(math.tau * k / sides) * Bv) for k in range(sides)]
    Bb = [b + r * (math.cos(math.tau * k / sides) * N + math.sin(math.tau * k / sides) * Bv) for k in range(sides)]
    V = A + Bb
    F = [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)]
    if caps:
        F.append(tuple(range(sides))[::-1]); F.append(tuple(range(sides, 2 * sides)))
    F = _wind(V, F, (a + b) / 2)
    acc.add(mat, V, F)

def prism(acc, mat, section, x0, x1):
    """Un prisma a lo largo de X con la sección [(y, z)] (convexa), con las dos tapas."""
    n = len(section)
    V = [(x0, y, z) for (y, z) in section] + [(x1, y, z) for (y, z) in section]
    F = [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
    F.append(tuple(range(n))); F.append(tuple(range(n, 2 * n)))
    cy = sum(s[0] for s in section) / n; cz = sum(s[1] for s in section) / n
    acc.add(mat, V, _wind(V, F, ((x0 + x1) / 2, cy, cz)))

def flat(acc, mat, pts):
    """Un polígono plano mirando para arriba (manchas de tierra)."""
    acc.add(mat, pts, [tuple(range(len(pts)))])

def empty(name, loc):
    o = bpy.data.objects.new(name, None); o.location = loc
    o.empty_display_type = "SPHERE"; o.empty_display_size = 0.2
    bpy.context.scene.collection.objects.link(o)
    return o

# ── El sólido (lo que se recorta de la malla): se mide de lo que se arma ────
SOLID = {}
CUR = {"name": None}

def solid_from(acc):
    """La huella sólida sale de los vértices de lo que está en `acc` en este momento (sin la tierra al ras)."""
    bb = SOLID.setdefault(CUR["name"], [1e9, 1e9, -1e9, -1e9])
    for mat, (V, F) in acc.d.items():
        for (x, y, z) in V:
            if z < 0.02 and mat.startswith("Tierra"): continue
            bb[0] = min(bb[0], x); bb[1] = min(bb[1], y); bb[2] = max(bb[2], x); bb[3] = max(bb[3], y)

INFO = {}

# ═══════════════════════════════════════════════════════════════════════════
#  La empalizada
# ═══════════════════════════════════════════════════════════════════════════
TR_N = 8                 # troncos por tramo: 8 × 0,25 m = 2,0 m justos
TR_PASO = 2.0 / TR_N
TR_R = 0.132             # radio del hexágono (las caras planas miran a ±X: 0,114 de medio ancho)
BANDAS = (0.62, 1.72)    # las dos bandas de soga
BORDO = [(-0.46, 0.0), (-0.20, 0.20), (0.20, 0.20), (0.46, 0.0)]   # el bordo de tierra (y, z)

def bordo(acc, x0, x1, sec=BORDO):
    sec2 = sec + [(sec[-1][0], -0.02), (sec[0][0], -0.02)]
    prism(acc, "Tierra_Osc", sec2, x0, x1)

def banda(acc, x0, x1, z, half=0.136, h=0.028):
    """La soga tendida a lo ancho, finita (adelante y atrás de los troncos): las vueltas que la atan a
    cada tronco van aparte (`vuelta`)."""
    prism(acc, "Soga_Osc", [(-half, z - h / 2), (half, z - h / 2), (half, z + h / 2), (-half, z + h / 2)], x0, x1)

def vuelta(acc, cx, cy, z, r=0.144, h=0.065, sides=6, rot=math.pi / 2):
    """Una vuelta de soga alrededor de un tronco (sin tapas: el tronco la llena). Con r = 0,144 la de la
    punta del tramo llega a 0,9997: no pasa de ±1."""
    B = ring(cx, cy, z - h / 2, r, sides, rot); T = ring(cx, cy, z + h / 2, r, sides, rot)
    acc.add("Soga", B + T, [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)])

def tramo_troncos(acc, rnd):
    for i in range(TR_N):
        x = -1.0 + TR_PASO * (i + 0.5)
        h = rnd.uniform(2.36, 2.62)
        tip = rnd.uniform(0.34, 0.44)
        bark = ("Corteza", "Corteza_Osc", "Corteza_Media")[rnd.randrange(3)]
        y = rnd.uniform(-0.012, 0.012)
        lx = rnd.uniform(-0.02, 0.02)
        if i == 0: lx = abs(lx)              # los de las puntas solo se inclinan hacia adentro del tramo:
        if i == TR_N - 1: lx = -abs(lx)      # nada pasa de ±1 (el tramo siguiente empieza ahí)
        ly = rnd.uniform(-0.03, 0.02)
        stake(acc, x, y, TR_R, h, tip, bark, lean=(lx, ly))
        zt = h - tip
        for z in BANDAS:      # el centro del tronco a esa altura (la inclinación crece de abajo, z0 = −0,06)
            f = (zt / h) * (z + 0.06) / (zt + 0.06)
            vuelta(acc, x + lx * f, y + ly * f, z)

def empalizada_tramo():
    rnd = random.Random(31)
    acc = Acc()
    tramo_troncos(acc, rnd)
    for z in BANDAS: banda(acc, -1.0, 1.0, z)
    bordo(acc, -1.0, 1.0)
    solid_from(acc)
    # Sin puntales (pedido del usuario, 7-dic: "esos muros con ese palito que lo sostiene no me gustan"): los troncos
    # quedan parados solos en el bordo, con sus dos vueltas de soga.
    acc.build("empalizada_tramo")

def empalizada_poste():
    acc = Acc()
    # escuadrado con las aristas rebajadas (un octógono de lados desparejos), tope plano y claro
    h, a, c = 2.95, 0.19, 0.055
    sec = [(a - c, -a), (a, -a + c), (a, a - c), (a - c, a), (-a + c, a), (-a, a - c), (-a, -a + c), (-a + c, -a)]
    B = [(x, y, -0.06) for (x, y) in sec]; T = [(x, y, h) for (x, y) in sec]
    F = [(k, (k + 1) % 8, 8 + (k + 1) % 8, 8 + k) for k in range(8)]
    acc.add("Viga", B + T, F)
    acc.add("Tronco_Corte", T, [tuple(range(8))])
    for z in BANDAS:
        acc.board("Soga", (0, 0, z - 0.045), (0, 0, z + 0.045), (0, 1, 0), 0.43, 0.43)
    solid_from(acc)
    # el montículo de tierra al pie
    sec2 = ring(0, 0, 0.0, 0.42, 8, math.pi / 8); top = ring(0, 0, 0.16, 0.24, 8, math.pi / 8)
    F2 = [(k, (k + 1) % 8, 8 + (k + 1) % 8, 8 + k) for k in range(8)]
    acc.add("Tierra_Osc", sec2 + top, F2 + [tuple(range(8, 16))])
    acc.build("empalizada_poste")

def armazon_empalizada():
    rnd = random.Random(7)
    acc = Acc()
    # la zanja: el fondo oscuro y la tierra sacada a los dos lados (adentro, más)
    flat(acc, "Tierra_Zanja", [(-1.0, -0.2, 0.012), (1.0, -0.2, 0.012), (1.0, 0.2, 0.012), (-1.0, 0.2, 0.012)])
    prism(acc, "Tierra", [(0.21, 0.0), (0.70, 0.0), (0.50, 0.17), (0.30, 0.15)], -0.97, 0.97)
    prism(acc, "Tierra", [(-0.55, 0.0), (-0.21, 0.0), (-0.28, 0.10), (-0.42, 0.11)], -0.97, 0.97)
    # las estacas con la soga tendida (adelante, marca la línea)
    xs = (-0.92, 0.0, 0.92)
    for x in xs:
        stake(acc, x, -0.32, 0.035, 0.62, 0.08, "Corteza_Media", sides=5, z0=-0.05, tipmat="Corteza_Media")
    for a, b in zip(xs, xs[1:]):
        acc.board("Soga", (a, -0.32, 0.52), (b, -0.32, 0.50), (0, 0, 1), 0.025, 0.025)
    solid_from(acc)
    # dos troncos acostados adentro, esperando, con el corte claro en las puntas
    for (x0, x1, y, r) in ((-0.85, 0.95, 0.95, 0.12), (-0.55, 0.85, 1.28, 0.115)):
        pole(acc, (x0, y, r), (x1, y + 0.05, r), r, "Corteza", sides=6, caps=False)
        for xe, s in ((x0, -1), (x1, 1)):
            ye = y if xe == x0 else y + 0.05
            P = [(xe, ye + r * math.cos(math.tau * k / 6), r + r * math.sin(math.tau * k / 6)) for k in range(6)]
            acc.add("Tronco_Corte", P, _wind(P, [tuple(range(6))], (xe - s, ye, r)))
    acc.build("armazon_empalizada")

# ═══════════════════════════════════════════════════════════════════════════
#  El portón
# ═══════════════════════════════════════════════════════════════════════════
PT_POSTE_X = 1.32        # centro de los postes (0,34 de lado: llegan a ±1,49)
PT_POSTE_A = 0.17
PT_POSTE_H = 3.50
PT_VIGA_Z = 3.18
PT_LUZ = PT_POSTE_X - PT_POSTE_A          # 1,15: la cara de adentro de cada poste
BISAGRA = {"Hoja_izq": (-PT_LUZ, 0.0, 0.0), "Hoja_der": (PT_LUZ, 0.0, 0.0)}

def porton_marco(acc):
    for s in (-1, 1):
        x = s * PT_POSTE_X
        acc.board("Viga", (x, 0, -0.06), (x, 0, PT_POSTE_H), (0, -1, 0), 0.34, 0.34)
        acc.board("Tronco_Corte", (x, 0, PT_POSTE_H), (x, 0, PT_POSTE_H + 0.01), (0, -1, 0), 0.30, 0.30)
    solid_from(acc)
    # la viga de arriba, que sobresale, atada a los postes, y las riostras (adentro del marco)
    acc.board("Viga_Osc", (-1.82, 0, PT_VIGA_Z), (1.82, 0, PT_VIGA_Z), (0, 0, 1), 0.30, 0.28)
    for s in (-1, 1):
        x = s * PT_POSTE_X
        for z in (PT_VIGA_Z - 0.22, PT_VIGA_Z + 0.20):
            acc.board("Soga", (x, 0, z - 0.04), (x, 0, z + 0.04), (0, -1, 0), 0.40, 0.40)
        acc.board("Soga", (x - 0.21, 0, PT_VIGA_Z), (x + 0.21, 0, PT_VIGA_Z), (0, 0, 1), 0.08, 0.36)
        pole(acc, (s * (PT_LUZ + 0.02), 0, 2.62), (s * 0.80, 0, PT_VIGA_Z - 0.12), 0.07, "Corteza_Media", sides=5)
    # los montículos al pie de los postes y la huella del paso
    for s in (-1, 1):
        x = s * PT_POSTE_X
        B = ring(x, 0, 0.0, 0.40, 8, math.pi / 8); T = ring(x, 0, 0.15, 0.23, 8, math.pi / 8)
        acc.add("Tierra_Osc", B + T, [(k, (k + 1) % 8, 8 + (k + 1) % 8, 8 + k) for k in range(8)] + [tuple(range(8, 16))])
    flat(acc, "Tierra", [(-1.1, -1.4, 0.01), (-0.5, -1.55, 0.01), (0.6, -1.5, 0.01), (1.12, -1.3, 0.01),
                         (1.12, 1.3, 0.01), (0.5, 1.55, 0.01), (-0.6, 1.5, 0.01), (-1.1, 1.35, 0.01)])

def arco_z(gx):
    """La cresta de la puerta: un arco bajo (más alta en el medio)."""
    return 2.30 + 0.38 * math.sqrt(max(0.0, 1.0 - (gx / 1.30) ** 2))

def hoja(acc, nombre):
    """Una hoja de la puerta, armada donde va (cerrada); el origen se lleva a la bisagra al juntar."""
    hx = BISAGRA[nombre][0]
    s = 1 if nombre == "Hoja_izq" else -1      # hacia dónde se extiende desde la bisagra
    n = 5; L = PT_LUZ - 0.012; w = L / n
    for i in range(n):
        lx = s * (w * (i + 0.5)); gx = hx + lx
        top = arco_z(gx)
        acc.board(("Tabla", "Tabla_Media")[i % 2], (gx, 0, 0.06), (gx, 0, top), (0, -1, 0), w - 0.012, 0.075)
    # los flejes de hierro adelante (−Y), con la bisagra que da la vuelta al canto, y la manija
    for z in (0.52, 1.90):
        acc.board("Hierro", (hx + s * 0.005, -0.048, z), (hx + s * (L - 0.06), -0.048, z), (0, 0, 1), 0.14, 0.022)
        acc.board("Hierro", (hx - s * 0.015, 0.0, z), (hx + s * 0.01, 0.0, z), (0, 0, 1), 0.10, 0.11)
        for k in (0.25, 0.6, 0.95):
            acc.board("Hierro", (hx + s * L * k, -0.06, z - 0.025), (hx + s * L * k, -0.06, z + 0.025), (0, -1, 0), 0.04, 0.012)
    acc.board("Hierro", (hx + s * (L - 0.16), -0.05, 1.12), (hx + s * (L - 0.16), -0.05, 1.42), (0, -1, 0), 0.14, 0.02)
    acc.board("Hierro", (hx + s * (L - 0.12), -0.10, 1.27), (hx + s * (L - 0.20), -0.10, 1.27), (0, 0, 1), 0.035, 0.035)
    # atrás (+Y): dos travesaños y la diagonal
    for z in (0.46, 1.98):
        acc.board("Tabla_Osc", (hx + s * 0.10, 0.06, z), (hx + s * (L - 0.04), 0.06, z), (0, 0, 1), 0.15, 0.05)
    acc.board("Tabla_Osc", (hx + s * 0.16, 0.065, 0.56), (hx + s * (L - 0.12), 0.065, 1.88), (0, 1, 0), 0.13, 0.045)

def porton():
    acc = Acc(); porton_marco(acc); acc.build("porton")
    for nombre in ("Hoja_izq", "Hoja_der"):
        a = Acc(); hoja(a, nombre); a.build(nombre)
    INFO["porton"] = {"bisagras": {k: [round(c, 3) for c in v] for k, v in BISAGRA.items()},
                      "abrir_grados_sobre_z": {"Hoja_izq": 90, "Hoja_der": -90}}

def armazon_porton():
    acc = Acc(); porton_marco(acc); acc.build("armazon_porton")

# ═══════════════════════════════════════════════════════════════════════════
#  La torre de vigía
# ═══════════════════════════════════════════════════════════════════════════
TV_PIE = 1.25            # las patas al pie (±x, ±y): abiertas abajo, como en la imagen
TV_ARR = 0.98            # y a la altura de la plataforma (se cierran un poco)
TV_PISO = 4.0            # arriba del piso de la plataforma
TV_LADO = 2.4
TV_ALERO = 5.30          # donde apoya el techo
TV_PUNTA = 6.45
ESC_X = 0.45             # la escalera, adelante (−Y), corrida a la derecha como en la imagen
ESC_PIE_Y = -1.95
ESC_ANCHO = 0.50

def leg_xy(sx, sy, z):
    k = min(1.0, z / TV_PISO)
    r = TV_PIE + (TV_ARR - TV_PIE) * k
    return (sx * r, sy * r)

def torre_patas(acc, rnd, alto):
    for sx in (-1, 1):
        for sy in (-1, 1):
            x0, y0 = leg_xy(sx, sy, 0); x1, y1 = leg_xy(sx, sy, TV_PISO)
            # hasta el piso se cierra; arriba sigue derecho hasta `alto`
            pole(acc, (x0, y0, -0.06), (x1, y1, TV_PISO), 0.125, ("Corteza", "Corteza_Media")[(sx + sy) % 2], sides=7, caps=False)
            post_flat(acc, x1, y1, 0.115, TV_PISO - 0.02, alto, "Corteza", sides=7)
            P = ring(x0, y0, 0.0, 0.30, 6, 0.3); Q = ring(x0, y0, 0.08, 0.17, 6, 0.3)
            acc.add("Tierra_Osc", P + Q, [(k, (k + 1) % 6, 6 + (k + 1) % 6, 6 + k) for k in range(6)] + [tuple(range(6, 12))])

def torre_cruces(acc):
    """Las cruces en X de las cuatro caras, en dos pisos, con un larguero al medio."""
    niveles = (0.35, 2.10, 3.72)
    caras = (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1)))
    for (a, b) in caras:
        out = Vector((a[0] + b[0], a[1] + b[1], 0)).normalized() * 0.13
        for z0, z1 in zip(niveles, niveles[1:]):
            p0 = Vector((*leg_xy(*a, z0), z0)) + out; p1 = Vector((*leg_xy(*b, z1), z1)) + out
            q0 = Vector((*leg_xy(*b, z0), z0)) + out; q1 = Vector((*leg_xy(*a, z1), z1)) + out
            pole(acc, p0, p1, 0.06, "Corteza_Media", sides=5)
            pole(acc, q0, q1, 0.06, "Corteza", sides=5)
        z = niveles[1]
        acc.board("Viga", Vector((*leg_xy(*a, z), z)) + out * 0.9, Vector((*leg_xy(*b, z), z)) + out * 0.9, (0, 0, 1), 0.11, 0.10)

def torre_plataforma(acc):
    h = TV_LADO / 2
    # las vigas de abajo (en el marco de las patas, por afuera) y el piso de tablas sobre ellas
    zb = TV_PISO - 0.20
    for y in (-TV_ARR - 0.13, TV_ARR + 0.13):
        acc.board("Viga_Osc", (-h - 0.05, y, zb), (h + 0.05, y, zb), (0, 0, 1), 0.16, 0.20)
    for x in (-TV_ARR - 0.13, 0.0, TV_ARR + 0.13):
        acc.board("Viga_Osc", (x, -h, zb - 0.01), (x, h, zb - 0.01), (0, 0, 1), 0.14, 0.18)
    n = 10; w = TV_LADO / n
    for i in range(n):
        y = -h + w * (i + 0.5)
        acc.board(("Tabla", "Tabla_Media")[i % 2], (-h, y, TV_PISO - 0.04), (h, y, TV_PISO - 0.04), (0, 0, 1), w - 0.01, 0.08)

def torre_escalera(acc):
    top = Vector((ESC_X, -TV_LADO / 2 - 0.04, TV_PISO + 0.45))
    foot = Vector((ESC_X, ESC_PIE_Y, 0.0))
    for dx in (-ESC_ANCHO / 2, ESC_ANCHO / 2):
        pole(acc, foot + Vector((dx, 0, -0.04)), top + Vector((dx, 0, 0)), 0.045, "Corteza_Media", sides=5)
    d = top - foot
    k = 1
    while True:
        t = (0.32 * k) / d.z
        if t > 0.97: break
        p = foot + d * t
        acc.board("Tabla_Osc", p + Vector((-ESC_ANCHO / 2 - 0.03, 0, 0)), p + Vector((ESC_ANCHO / 2 + 0.03, 0, 0)), (0, 0, 1), 0.05, 0.04)
        k += 1

def torre_baranda(acc):
    h = TV_LADO / 2; z0 = TV_PISO; z1 = TV_PISO + 1.0
    hueco = (ESC_X - ESC_ANCHO / 2 - 0.02, ESC_X + ESC_ANCHO / 2 + 0.02)
    lados = (((-h, -h), (h, -h), (0, -1)), ((h, -h), (h, h), (1, 0)), ((h, h), (-h, h), (0, 1)), ((-h, h), (-h, -h), (-1, 0)))
    for li, (a, b, nrm) in enumerate(lados):
        a = Vector((*a, 0)); b = Vector((*b, 0)); L = (b - a).length; t = (b - a) / L
        n = 11; w = L / n
        for i in range(n):
            p = a + t * (w * (i + 0.5)) - Vector((*nrm, 0)) * 0.03
            if li == 0 and hueco[0] < p.x < hueco[1]: continue
            top = z1 - (0.04 if i % 3 == 1 else 0.0)
            acc.board(("Tabla", "Tabla_Media", "Tabla_Osc")[(i + li) % 3], (p.x, p.y, z0), (p.x, p.y, top), (*nrm, 0), w - 0.012, 0.05)
        # el pasamanos arriba (adelante partido por el hueco)
        q = Vector((*nrm, 0)) * 0.03
        if li == 0:
            acc.board("Viga", (a.x, a.y - 0.03, z1 + 0.03), (hueco[0], a.y - 0.03, z1 + 0.03), (0, 0, 1), 0.12, 0.07)
            acc.board("Viga", (hueco[1], a.y - 0.03, z1 + 0.03), (b.x, b.y - 0.03, z1 + 0.03), (0, 0, 1), 0.12, 0.07)
        else:
            acc.board("Viga", a - q + Vector((0, 0, z1 + 0.03)), b - q + Vector((0, 0, z1 + 0.03)), (0, 0, 1), 0.12, 0.07)

def torre_techo(acc):
    """El techo en punta: la solera sobre los postes, la cara de abajo y las tablas del alero a la punta."""
    zr = TV_ALERO
    for (a, b) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        pa = Vector((a[0] * (TV_ARR + 0.06), a[1] * (TV_ARR + 0.06), zr)); pb = Vector((b[0] * (TV_ARR + 0.06), b[1] * (TV_ARR + 0.06), zr))
        acc.board("Viga_Osc", pa, pb, (0, 0, 1), 0.14, 0.16)
    E = 1.55; apex = Vector((0, 0, TV_PUNTA))
    esq = [Vector((-E, -E, zr + 0.05)), Vector((E, -E, zr + 0.05)), Vector((E, E, zr + 0.05)), Vector((-E, E, zr + 0.05))]
    # la cara de abajo (oscura) y las tablas encima, en franjas de alero a cumbre
    under = [e - Vector((0, 0, 0.06)) for e in esq]
    for i in range(4):
        a, b = under[i], under[(i + 1) % 4]
        acc.add("Tabla_Techo_Osc", [a, b, apex - Vector((0, 0, 0.06))], [(1, 0, 2), (0, 1, 2)])   # de las dos caras: se ve por las juntas
    n = 7
    for i in range(4):
        a, b = esq[i], esq[(i + 1) % 4]
        out = Vector((((a + b) / 2).x, ((a + b) / 2).y, 0)).normalized()
        for k in range(n):
            e0 = a + (b - a) * (k / n); e1 = a + (b - a) * ((k + 1) / n)
            lift = Vector((0, 0, 0.0))      # todas en el mismo plano: levantarlas abría rendijas en el alero
            p = [e0 + lift, e1 + lift, apex + (e1 - apex) * 0.04 + lift, apex + (e0 - apex) * 0.04 + lift]
            # el canto del alero de cada tabla
            drop = Vector((0, 0, -0.06))
            V = p + [e0 + lift + drop, e1 + lift + drop]
            F = [(0, 1, 2, 3), (4, 5, 1, 0)]
            c = Vector((0, 0, zr - 1.0))
            acc.add(("Tabla_Techo", "Tabla_Techo_Osc", "Tabla_Media")[(k + i) % 3], V, _wind(V, F, c))
        # el listón de la arista
        acc.board("Viga_Osc", a + Vector((0, 0, 0.03)), apex + Vector((0, 0, 0.03)), Vector((a.x, a.y, 2.0)), 0.08, 0.05)
    # el remate
    P = ring(0, 0, TV_PUNTA - 0.05, 0.08, 6, 0);
    acc.add("Viga", P + [(0, 0, TV_PUNTA + 0.22)], [(k, (k + 1) % 6, 6) for k in range(6)])

def torre_vigia():
    rnd = random.Random(5)
    acc = Acc()
    torre_patas(acc, rnd, TV_ALERO + 0.04)
    torre_escalera(acc)
    solid_from(acc)
    torre_cruces(acc); torre_plataforma(acc); torre_baranda(acc); torre_techo(acc)
    acc.build("torre_vigia")
    empty("Puesto", (0.0, 0.10, TV_PISO))
    empty("Escalera", (ESC_X, ESC_PIE_Y - 0.35, 0.0))
    INFO["torre_vigia"] = {"puesto": [0.0, 0.10, TV_PISO], "escalera": [ESC_X, ESC_PIE_Y - 0.35]}

def armazon_torre_vigia():
    rnd = random.Random(5)
    acc = Acc()
    torre_patas(acc, rnd, TV_PISO + 0.55)
    torre_escalera(acc)
    solid_from(acc)
    torre_cruces(acc); torre_plataforma(acc)
    acc.build("armazon_torre_vigia")

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"empalizada_tramo": empalizada_tramo, "empalizada_poste": empalizada_poste, "armazon_empalizada": armazon_empalizada,
          "porton": porton, "armazon_porton": armazon_porton,
          "torre_vigia": torre_vigia, "armazon_torre_vigia": armazon_torre_vigia}
KEEP = ("Hoja_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte las hojas del portón ("Hoja_izq", "Hoja_der"),
    cada una con el origen llevado a su bisagra. Los vacíos ("Puesto", "Escalera") quedan como están."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        base = o.name.split(".")[0]
        key = base if base.startswith(KEEP) else name
        groups.setdefault(key, []).append(o)
    tris = 0
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act(); p.name = key; p.data.name = key
        bpy.ops.object.shade_flat()
        if key in BISAGRA:
            h = Vector(BISAGRA[key])
            p.data.transform(Matrix.Translation(-h)); p.location = h
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
        if p.name != key: print("AVISO: el nodo", key, "quedó como", p.name)
    for o in bpy.context.scene.objects:
        if o.type == "EMPTY" and "." in o.name: print("AVISO: el vacío", o.name, "tiene sufijo")
    TRIS[name] = tris
    print("EMPALIZADA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

# ── Las fotos (desde el glb exportado) ──────────────────────────────────────
def stage():
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    g = act(); g.name = "_suelo"; gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.15, 1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    sc.render.engine = "BLENDER_EEVEE"

def load(name, folder=None, offset=(0, 0, 0), yaw=0.0):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder or OUT, name + ".glb"))
    new = [o for o in set(bpy.context.scene.objects) - before]
    T = Matrix.Translation(Vector(offset)) @ Matrix.Rotation(yaw, 4, "Z")
    for o in new:
        if o.parent is None: o.matrix_world = T @ o.matrix_world
        if o.type == "MESH":      # Godot no dibuja la cara de atrás: las fotos tampoco (una cara al revés se ve hueca)
            for m in o.data.materials:
                if m: m.use_backface_culling = True
    bpy.context.view_layer.update()
    return new

def bbox(objs):
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH" or not o.visible_get(): continue
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
    return lo, hi

def shoot(path, objs, view, lens=50, res=(1000, 750), ortho=False, margin=0.8, target=None):
    sc = bpy.context.scene
    lo, hi = bbox(objs)
    c = (lo + hi) / 2 if target is None else Vector(target)
    rad = (hi - lo).length / 2
    cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    d = Vector(view).normalized()
    if ortho:
        cam.type = "ORTHO"; cam.ortho_scale = max(hi.x - lo.x, (hi.y - lo.y) * res[0] / res[1]) * margin
        co.location = c + d * 30.0
    else:
        cam.lens = lens
        fov = 2 * math.atan(18.0 / lens) * min(1.0, res[1] / res[0])
        co.location = c + d * (rad / math.sin(fov / 2) * margin)
    cam.clip_end = 500
    co.rotation_euler = (c - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co)

def report(objs):
    lo, hi = bbox(objs)
    print("  medidas (ancho X, fondo Z, alto Y): %.2f x %.2f x %.2f  ·  x %.2f…%.2f, z(Godot) %.2f…%.2f, alto %.2f…%.2f"
          % (hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, lo.x, hi.x, -hi.y, -lo.y, lo.z, hi.z))
    for o in sorted(objs, key=lambda o: o.name):
        p = o.matrix_world.translation
        print("  nodo %-16s %-6s Godot (%.3f, %.3f, %.3f)" % (o.name, o.type, p.x, p.z, -p.y))

MEDIDAS = os.path.join(SHOTS, "medidas.json")

def save_measures():
    os.makedirs(SHOTS, exist_ok=True)
    old = {}
    if os.path.exists(MEDIDAS):
        try: old = json.load(open(MEDIDAS))
        except Exception: old = {}
    for n, bb in SOLID.items():
        old.setdefault(n, {})["solido_blender"] = [round(v, 3) for v in bb]
    for n, d in INFO.items(): old.setdefault(n, {}).update(d)
    for n, t in TRIS.items(): old.setdefault(n, {})["tris"] = t
    json.dump(old, open(MEDIDAS, "w"), indent=1)

def meshes_of(objs): return [o for o in objs if o.type == "MESH"]

def abrir(objs, grados):
    for o in objs:
        if o.name.startswith("Hoja_izq"): o.rotation_mode = "XYZ"; o.rotation_euler.z = math.radians(grados)
        if o.name.startswith("Hoja_der"): o.rotation_mode = "XYZ"; o.rotation_euler.z = math.radians(-grados)
    bpy.context.view_layer.update()

def render_all(done):
    os.makedirs(SHOTS, exist_ok=True)
    have = lambda n: os.path.exists(os.path.join(OUT, n + ".glb"))
    # 1) la línea: portón, cuatro tramos, el poste de esquina y un tramo doblado a 90°
    if all(have(n) for n in ("empalizada_tramo", "empalizada_poste", "porton")):
        for estado, grados in (("cerrado", 0), ("abierto", 90)):
            reset(); stage(); objs = []
            g = load("porton", offset=(-5.5, 0, 0)); objs += g; abrir(g, grados)
            for x in (-3.0, -1.0, 1.0, 3.0): objs += load("empalizada_tramo", offset=(x, 0, 0))
            objs += load("empalizada_poste", offset=(4.0, 0, 0))
            objs += load("empalizada_tramo", offset=(4.0, 1.0, 0), yaw=math.pi / 2)
            objs += load("empalizada_tramo", offset=(4.0, 3.0, 0), yaw=math.pi / 2)
            if estado == "cerrado":
                print("FOTO línea"); report([o for o in g])
            m = meshes_of(objs)
            shoot(os.path.join(SHOTS, "linea_%s_juego.png" % estado), m, (0.0, -1.0, 1.0), res=(1400, 800), margin=0.85)
            if estado == "abierto":
                shoot(os.path.join(SHOTS, "linea_abierto_adentro.png"), m, (-0.35, 1.0, 0.8), res=(1400, 800), margin=0.85)
        # de cerca, el empalme de dos tramos y el portón
        reset(); stage(); objs = []
        for x in (-1.0, 1.0): objs += load("empalizada_tramo", offset=(x, 0, 0))
        shoot(os.path.join(SHOTS, "tramos_cerca_34.png"), meshes_of(objs), (0.85, -1.15, 0.6), res=(1000, 750), margin=0.75)
        reset(); stage(); g = load("porton"); report(g)
        shoot(os.path.join(SHOTS, "porton_34.png"), meshes_of(g), (0.7, -1.15, 0.55), margin=0.85)
    # 2) la torre
    if have("torre_vigia"):
        reset(); stage(); t = load("torre_vigia"); print("FOTO torre_vigia"); report(t)
        shoot(os.path.join(SHOTS, "torre_vigia_34.png"), meshes_of(t), (0.85, -1.15, 0.55), res=(800, 1000), margin=0.85)
        shoot(os.path.join(SHOTS, "torre_vigia_juego.png"), meshes_of(t), (0.0, -1.0, 1.0), res=(900, 900), margin=0.9)
    # el poste y la obra del tramo, de cerca
    if have("empalizada_poste") and have("armazon_empalizada"):
        reset(); stage(); objs = load("armazon_empalizada") + load("empalizada_poste", offset=(1.0, 0, 0))
        objs += load("empalizada_tramo", offset=(2.0, 0, 0))
        shoot(os.path.join(SHOTS, "obra_tramo_poste_34.png"), meshes_of(objs), (0.6, -1.15, 0.75), res=(1200, 700), margin=0.7)
    # 3) las obras, lado a lado
    arm = [n for n in ("armazon_empalizada", "armazon_porton", "armazon_torre_vigia") if have(n)]
    if arm:
        reset(); stage(); objs = []
        for i, n in enumerate(arm): objs += load(n, offset=(-5.0 + 5.0 * i, 0, 0))
        shoot(os.path.join(SHOTS, "obras_34.png"), meshes_of(objs), (0.6, -1.15, 0.75), res=(1500, 700), margin=0.75)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); CUR["name"] = n; fn(); finalize(n)
    done.append(n)
if not RENDER_ONLY: save_measures()
if RENDER or RENDER_ONLY:
    render_all(done)
    print("MEDIDAS", json.dumps(json.load(open(MEDIDAS))))
