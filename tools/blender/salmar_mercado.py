# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · los puestos del mercado (docs/referencias/mercado/mercado_1.jpg: paneles Produce stall, Fish and
#  meat stall, Fuel stall, Cloth and leather stall, Stock levels y Construction stages). Se copia la IMAGEN,
#  no el texto del prompt.
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_mercado.py -- <carpeta_salida> [<carpeta_fotos>] [sin_fotos] [pieza …]
#    … -- assets/buildings/salmar /tmp/salmar_mercado_render          (todas, con fotos)
#    … -- assets/buildings/salmar /tmp/salmar_mercado_render puesto_lena   (esa sola, con fotos)
#  Las fotos (sacadas de los glb ya exportados) van a la carpeta de fotos (por defecto
#  /tmp/salmar_mercado_render/), nunca a la de salida; ahí quedan también las medidas (medidas.json: sólido,
#  triángulos por nodo, los nodos de los niveles y el frente).
#
#  Los cuatro puestos comparten la planta: 3,2 m de ancho (X) por 2,6 de fondo (Y), los cuatro postes en el
#  mismo lugar (así el armazón de obra sirve para cualquiera) y el frente hacia −Y de Blender (= +Z de Godot),
#  donde se paran los que compran. El origen, en el suelo, en el centro.
#  - puesto_verduras:  toldo de lona a rayas ocre y crema a dos aguas sobre cuatro postes finos, con la caída
#                      de lenguas redondeadas adelante; mostrador de tablas. Lo que vende (Nivel_comida_1..3):
#                      canastos de nabos, manzanas y coles, cajones, panes y quesos.
#  - puesto_pescado:   techo de tablillas a dos aguas; la vara de colgar adelante, los barriles de sal y el
#                      tajo con la cuchilla clavada (siempre). Nivel_comida_1..3: los pescados secos y los
#                      jamones ahumados que cuelgan de la vara se van llenando; arriba del mostrador, pescado
#                      y una tabla con carne; al pie, un cajón de pescado.
#  - puesto_lena:      techo de paja dorada a dos aguas, bajo, grueso y con el alero desflecado, con los palos
#                      cruzados en la cumbrera (así está en la imagen: el texto decía "lean-to"); la carretilla
#                      de mano siempre a la derecha. Nivel_lena_1..3: dos pilas de leña partida con las caras
#                      claras hacia adelante; Nivel_carbon_1..3: bolsas de carbón y, lleno, el carbón en la
#                      carretilla.
#  - puesto_panos:     lona azul verdosa casi plana con las puntas de los postes asomando; mostrador con un
#                      paño azul colgado. Nivel_ropa_1..3: pilas de paño doblado y rollos de lana en el
#                      mostrador, cueros colgados de las vigas, zapatos de cuero colgados, la bolsa y la vasija.
#  - armazon_puesto_mercado: la primera etapa de cualquiera de los cuatro: los postes con las vigas de arriba y
#                      los jabalcones, el mostrador a medio entablar y tablas en el suelo.
#  - cerca_mercado:    la cerca baja de troncos que rodea la plaza (panel Marketplace): un módulo de 2,0 m a lo
#                      largo de X (de −1 a +1) que el juego repite y estira en línea, con un poste de 1,1 m
#                      centrado en cada punta (al repetirse coinciden) y dos varas a 0,45 y 0,85 m.
#  Todo lo que no es Nivel_* se ve siempre. Los niveles los prende el juego de a uno, acumulados
#  (src/world/sites_view.gd: stall_levels / show_levels): el 1 es poco, el 2 la mitad y el 3 lleno.
#  Facetado, metros reales. No depende de ningún otro script: los ayudantes son los de salmar_empalizada.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
NO_SHOTS = "sin_fotos" in argv
RENDER_ONLY = "solo_fotos" in argv

PALETTE = {
    # la madera del puesto (como el puesto de salmar_obras.py)
    "Poste": (0.40, 0.27, 0.16), "Viga": (0.50, 0.35, 0.21), "Viga_Osc": (0.36, 0.24, 0.14),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Mostrador": (0.74, 0.57, 0.37), "Mostrador_Gastado": (0.80, 0.65, 0.45), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14),
    "Tierra": (0.62, 0.50, 0.35),
    # los techos
    "Lona_Ocre": (0.86, 0.57, 0.20), "Lona_Crema": (0.93, 0.86, 0.68),
    "Ripia": (0.56, 0.40, 0.25), "Ripia_Clara": (0.64, 0.47, 0.29), "Ripia_Osc": (0.45, 0.31, 0.19),
    "Paja": (0.94, 0.76, 0.27), "Paja_Osc": (0.80, 0.57, 0.17), "Paja_Lomo": (0.60, 0.42, 0.13),
    "Lona_Azul": (0.24, 0.52, 0.54), "Lona_Azul_Osc": (0.18, 0.41, 0.44),
    # la verdura y lo de la despensa
    "Mimbre": (0.70, 0.55, 0.33), "Mimbre_Osc": (0.48, 0.35, 0.19),
    "Nabo": (0.56, 0.26, 0.50), "Nabo_Blanco": (0.93, 0.88, 0.80), "Hoja": (0.30, 0.52, 0.18),
    "Col": (0.55, 0.74, 0.34), "Col_Osc": (0.36, 0.56, 0.22),
    "Manzana": (0.80, 0.19, 0.15), "Manzana_Verde": (0.58, 0.68, 0.24), "Papa": (0.86, 0.73, 0.44),
    "Pan": (0.80, 0.58, 0.31), "Pan_Corteza": (0.62, 0.40, 0.20),
    "Queso": (0.96, 0.78, 0.30), "Queso_Corteza": (0.82, 0.58, 0.22),
    "Arpillera": (0.70, 0.58, 0.40), "Arpillera_Osc": (0.56, 0.45, 0.29),
    # el pescado y la carne
    "Pez": (0.64, 0.68, 0.70), "Pez_Lomo": (0.30, 0.38, 0.45), "Jamon": (0.58, 0.24, 0.16), "Jamon_Osc": (0.42, 0.17, 0.11),
    "Carne": (0.78, 0.32, 0.28), "Grasa": (0.92, 0.80, 0.70), "Hueso": (0.92, 0.88, 0.80),
    "Sal": (0.95, 0.96, 0.94), "Soga": (0.80, 0.70, 0.47), "Hierro": (0.20, 0.19, 0.19), "Hierro_Filo": (0.62, 0.63, 0.64),
    # la leña y el carbón
    "Lena_Corte": (0.88, 0.74, 0.52), "Lena_Cara": (0.76, 0.56, 0.33),
    "Carbon": (0.09, 0.09, 0.11), "Carbon_Brillo": (0.21, 0.22, 0.26),
    # los paños y el cuero
    "Tela_Crema": (0.90, 0.85, 0.72), "Tela_Azul": (0.26, 0.52, 0.55), "Tela_Marron": (0.55, 0.36, 0.22),
    "Tela_Ocre": (0.76, 0.57, 0.30), "Tela_Roja": (0.62, 0.25, 0.18), "Lana": (0.92, 0.90, 0.84), "Lana_Corte": (0.80, 0.77, 0.70),
    "Cuero": (0.55, 0.32, 0.17), "Cuero_Osc": (0.36, 0.20, 0.11), "Cuero_Claro": (0.70, 0.46, 0.27),
    "Barro": (0.68, 0.37, 0.22), "Hueco": (0.10, 0.07, 0.05),
}
FINISH = {"Hierro": (0.6, 0.4), "Hierro_Filo": (0.35, 0.6), "Manzana": (0.5, 0.0), "Manzana_Verde": (0.55, 0.0),
          "Carbon_Brillo": (0.5, 0.1), "Pez": (0.6, 0.0), "Lona_Ocre": (0.97, 0.0), "Lona_Crema": (0.97, 0.0),
          "Lona_Azul": (0.97, 0.0), "Lona_Azul_Osc": (0.97, 0.0)}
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

# ── La vuelta de las caras ──────────────────────────────────────────────────
def _newell(p):
    """La normal de un polígono cualquiera (también los cóncavos y los de muchos lados)."""
    n = Vector((0.0, 0.0, 0.0))
    for i in range(len(p)):
        a = p[i]; b = p[(i + 1) % len(p)]
        n.x += (a.y - b.y) * (a.z + b.z); n.y += (a.z - b.z) * (a.x + b.x); n.z += (a.x - b.x) * (a.y + b.y)
    return n

def _toward(vs, f, want):
    """La cara `f` con la vuelta que hace que su normal apunte hacia `want`."""
    p = [Vector(vs[i]) for i in f]
    return tuple(f) if _newell(p).dot(Vector(want)) >= 0 else tuple(f)[::-1]

def _wind(vs, fs, center):
    """Da vuelta las caras que miran hacia adentro (sólidos convexos: se compara con el centro)."""
    out = []; c = Vector(center)
    for f in fs:
        p = [Vector(vs[i]) for i in f]
        mid = sum(p, Vector()) / len(p)
        out.append(tuple(f) if _newell(p).dot(mid - c) >= 0 else tuple(f)[::-1])
    return out

def _obox_verts(P0, P1, n, w, d):
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized(); n = Vector(n)
    n = (n - n.dot(t) * t).normalized(); s = t.cross(n).normalized()
    hw, hd = s * (w / 2), n * (d / 2)
    vs = [a - hw - hd, a + hw - hd, a + hw + hd, a - hw + hd, b - hw - hd, b + hw - hd, b + hw + hd, b - hw + hd]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    return vs, fs

# ── El sólido (lo que se recorta de la malla): se mide de lo que se arma ────
SOLID = {}       # todo lo que está en el suelo (hasta SOLID_Z), con lo que vende lleno
SOLID_FIX = {}   # solo lo que se ve siempre
SOLID_Z = 1.7    # lo que está más alto (el techo, el alero) no estorba el paso
CUR = {"name": None}

def _solid(acc, fixed):
    for store, on in ((SOLID, True), (SOLID_FIX, fixed)):
        if not on: continue
        bb = store.setdefault(CUR["name"], [1e9, 1e9, -1e9, -1e9])
        for mat, (V, F) in acc.d.items():
            if mat.startswith("Tierra"): continue
            for (x, y, z) in V:
                if z > SOLID_Z: continue
                bb[0] = min(bb[0], x); bb[1] = min(bb[1], y); bb[2] = max(bb[2], x); bb[3] = max(bb[3], y)

class Acc:
    """Muchas piezas chicas juntadas en una malla por material, sin un objeto por pieza (de
    salmar_empalizada.py). Cada pieza trae sus caras ya con la vuelta correcta."""
    def __init__(self): self.d = {}
    def add(self, mat, verts, faces):
        V, F = self.d.setdefault(mat, ([], []))
        o = len(V); V.extend([tuple(v) for v in verts]); F.extend([tuple(i + o for i in f) for f in faces])
    def board(self, mat, P0, P1, n, w, d):
        vs, fs = _obox_verts(P0, P1, n, w, d)
        self.add(mat, vs, _wind(vs, fs, sum((Vector(v) for v in vs), Vector()) / 8))
    def build(self, name):
        _solid(self, fixed=not name.startswith("Nivel_"))
        for mat, (V, F) in self.d.items():
            if V: mesh_obj(name, V, F, mat)
        self.d = {}

def pole(acc, a, b, r, mat, sides=5, caps=True, cap_mat=None, rot=0.0):
    """Un palo de `a` a `b` facetado (los postes, los jabalcones, las varas, los rollos de lana)."""
    a = Vector(a); b = Vector(b); t = (b - a).normalized()
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    N = (ref - ref.dot(t) * t).normalized(); Bv = t.cross(N)
    ang = [rot + math.tau * k / sides for k in range(sides)]
    A = [a + r * (math.cos(q) * N + math.sin(q) * Bv) for q in ang]
    B = [b + r * (math.cos(q) * N + math.sin(q) * Bv) for q in ang]
    V = A + B
    F = [(k, (k + 1) % sides, sides + (k + 1) % sides, sides + k) for k in range(sides)]
    acc.add(mat, V, _wind(V, F, (a + b) / 2))
    if caps:
        acc.add(cap_mat or mat, A, [_toward(A, tuple(range(sides)), a - b)])
        acc.add(cap_mat or mat, B, [_toward(B, tuple(range(sides)), b - a)])

def lathe(acc, cx, cy, prof, bands, sides=8, rot=0.0, sx=1.0, sy=1.0, top=None, bottom=None):
    """Un sólido de revolución parado (barriles, canastos, bolsas, quesos, jamones): `prof` = [(z, r)] de
    abajo hacia arriba (r = 0 es una punta); `bands` = [(material, hacia)] por tramo: "out" (la normal sale
    del eje), "in" (el adentro de un canasto), "up" o "down" (los anillos chatos); `top`/`bottom`: el material
    de la tapa (None: abierta). `sx`, `sy` lo estiran (un pan alargado, un cajón)."""
    rings = []
    for (z, r) in prof:
        if r <= 1e-6: rings.append([(cx, cy, z)])
        else: rings.append([(cx + r * sx * math.cos(rot + math.tau * k / sides), cy + r * sy * math.sin(rot + math.tau * k / sides), z) for k in range(sides)])
    for i in range(len(prof) - 1):
        A, B = rings[i], rings[i + 1]
        mat, mode = bands[i] if isinstance(bands[i], tuple) else (bands[i], "out")
        V = A + B; nA = len(A)
        if nA == 1: F = [(0, 1 + (k + 1) % sides, 1 + k) for k in range(sides)]
        elif len(B) == 1: F = [(k, (k + 1) % sides, nA) for k in range(sides)]
        else: F = [(k, (k + 1) % sides, nA + (k + 1) % sides, nA + k) for k in range(sides)]
        out = []
        for f in F:
            p = [Vector(V[j]) for j in f]; mid = sum(p, Vector()) / len(p)
            if mode == "up": want = Vector((0, 0, 1))
            elif mode == "down": want = Vector((0, 0, -1))
            else:
                want = mid - Vector((cx, cy, mid.z))
                if mode == "in": want = -want
            out.append(_toward(V, f, want))
        acc.add(mat, V, out)
    if top and len(rings[-1]) > 1:
        R = rings[-1]; acc.add(top, R, [_toward(R, tuple(range(sides)), (0, 0, 1))])
    if bottom and len(rings[0]) > 1:
        R = rings[0]; acc.add(bottom, R, [_toward(R, tuple(range(sides)), (0, 0, -1))])

def gem(acc, mat, x, y, z, r, h, sides=5, bot=None, rot=0.0, sx=1.0, sy=1.0):
    """Una bolita facetada (manzana, papa, carbón): dos puntas y un anillo; `z` es el centro."""
    lathe(acc, x, y, [(z - h, 0.0), (z, r), (z + h, 0.0)], [bot or mat, mat], sides, rot, sx, sy)

def plate(acc, mat, pts, n, thick):
    """Una chapa con espesor: el contorno `pts` (puede ser cóncavo) mirando hacia `n`, y su espesor hacia atrás."""
    P = [Vector(p) for p in pts]; N = Vector(n).normalized()
    if _newell(P).dot(N) < 0: P = P[::-1]
    Q = [p - N * thick for p in P]
    k = len(P); V = [tuple(p) for p in P + Q]
    F = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))]
    for i in range(k):
        j = (i + 1) % k
        F.append(_toward(V, (i, j, k + j, k + i), (P[j] - P[i]).cross(N)))
    acc.add(mat, V, F)

def sheet(acc, mat, grid, thick, up=(0, 0, 1), skip=()):
    """Una lona o una capa de paja maciza: `grid` es la cara de arriba (filas × columnas de puntos); la de
    abajo, `thick` más abajo (hacia −`up`); los bordes cerrados salvo los de `skip` ("r0", "rN", "c0", "cN":
    los que tapa la franja de al lado)."""
    R, C = len(grid), len(grid[0]); U = Vector(up).normalized()
    top = [[Vector(p) for p in row] for row in grid]
    bot = [[p - U * thick for p in row] for row in top]
    V = []; idx = {}
    def vid(w, r, c):
        key = (w, r, c)
        if key not in idx: idx[key] = len(V); V.append(tuple((top if w == 0 else bot)[r][c]))
        return idx[key]
    F = []
    for r in range(R - 1):
        for c in range(C - 1):
            # en triángulos, con la MISMA diagonal arriba y abajo: un cuadrilátero alabeado se partía distinto en
            # las dos caras y la de abajo asomaba por arriba (los parches oscuros de la lona azul)
            for q in (((r, c), (r, c + 1), (r + 1, c + 1)), ((r, c), (r + 1, c + 1), (r + 1, c))):
                ft = tuple(vid(0, *rc) for rc in q); F.append(_toward(V, ft, U))
                fb = tuple(vid(1, *rc) for rc in q); F.append(_toward(V, fb, -U))
    edges = []
    for c in range(C - 1):
        edges.append(((0, c), (0, c + 1), (0, c), "r0")); edges.append(((R - 1, c), (R - 1, c + 1), (R - 2, c), "rN"))
    for r in range(R - 1):
        edges.append(((r, 0), (r + 1, 0), (r, 0), "c0")); edges.append(((r, C - 1), (r + 1, C - 1), (r, C - 2), "cN"))
    for (a, b, (cr, cc), tag) in edges:
        if tag in skip: continue
        center = (top[cr][cc] + top[cr][cc + 1] + top[cr + 1][cc + 1] + top[cr + 1][cc]) / 4
        mid = (top[a[0]][a[1]] + top[b[0]][b[1]]) / 2
        f = (vid(0, *a), vid(0, *b), vid(1, *b), vid(1, *a))
        F.append(_toward(V, f, mid - center))
    acc.add(mat, V, F)

def prism_y(acc, sec, y0, y1, side_mats, cap_mat):
    """Un prisma a lo largo de Y con la sección [(x, z)] convexa: un material por cara de costado, las tapas aparte."""
    n = len(sec)
    V = [(x, y0, z) for (x, z) in sec] + [(x, y1, z) for (x, z) in sec]
    c = (sum(s[0] for s in sec) / n, (y0 + y1) / 2, sum(s[1] for s in sec) / n)
    for k in range(n):
        j = (k + 1) % n
        f = _wind(V, [(k, j, n + j, n + k)], c)
        acc.add(side_mats[k % len(side_mats)], V, f)
    acc.add(cap_mat, V, _wind(V, [tuple(range(n)), tuple(range(n, 2 * n))], c))

def empty(name, loc):
    o = bpy.data.objects.new(name, None); o.location = loc
    o.empty_display_type = "SPHERE"; o.empty_display_size = 0.2
    bpy.context.scene.collection.objects.link(o)
    return o

INFO = {}

# ═══════════════════════════════════════════════════════════════════════════
#  Lo común: la planta, los postes, el mostrador, el suelo
# ═══════════════════════════════════════════════════════════════════════════
PX, PYF, PYB = 1.42, -0.95, 1.00          # los cuatro postes (los mismos en los cuatro puestos y en la obra)
POSTS = ((-PX, PYF), (PX, PYF), (-PX, PYB), (PX, PYB))
POST_R = 0.075
CX = 1.30                                  # medio ancho del mostrador (entre los postes de adelante)
CY0, CY1 = -0.92, -0.46                    # el mostrador: la cara de adelante y la de atrás
CH = 0.88                                  # el alto del mostrador (arriba de la tapa)
FOOT_Y = -1.19                             # al pie del mostrador, adelante: lo que se vende en el suelo

def suelo(acc, rnd, rx=1.95, ry=1.68):
    """El parche de tierra pisada (Tierra: se saca para el ícono)."""
    n = 10
    pts = [(rx * rnd.uniform(0.93, 1.03) * math.cos(math.tau * k / n + 0.2), ry * rnd.uniform(0.93, 1.03) * math.sin(math.tau * k / n + 0.2) - 0.05, 0.006) for k in range(n)]
    acc.add("Tierra", pts, [_toward(pts, tuple(range(n)), (0, 0, 1))])

def postes(acc, hf, hb, braces=True, poke=0.0, cap="Tronco_Corte"):
    """Los cuatro postes (de `hf` adelante y `hb` atrás; `poke`: lo que asoman por arriba de las vigas), las
    vigas de arriba en los cuatro lados y los jabalcones."""
    for (x, y) in POSTS:
        h = (hf if y < 0 else hb) + poke
        pole(acc, (x, y, -0.05), (x, y, h), POST_R, "Poste", sides=6, caps=True, cap_mat=cap, rot=0.4)
    for (y, h) in ((PYF, hf), (PYB, hb)):    # las vigas de adelante y de atrás, con el tope arriba del poste
        acc.board("Viga", (-PX - 0.16, y, h - 0.065), (PX + 0.16, y, h - 0.065), (0, 0, 1), 0.12, 0.13)
    for x in (-PX, PX):                        # los largueros de los costados, apenas más abajo
        acc.board("Viga_Osc", (x, PYF - 0.12, hf - 0.15), (x, PYB + 0.12, hb - 0.15), (0, 0, 1), 0.11, 0.11)
    if not braces: return
    for (x, y) in POSTS:
        h = hf if y < 0 else hb
        sx = 1 if x < 0 else -1
        pole(acc, (x, y, h - 0.62), (x + sx * 0.46, y, h - 0.1), 0.034, "Viga", sides=4, caps=False)
        if y < 0:
            pole(acc, (x, y, h - 0.58), (x, y + 0.42, h - 0.19), 0.032, "Viga", sides=4, caps=False)

def mostrador(acc, rnd, planks=range(6), top=True, paño=False):
    """El mostrador de tablas (paneles 2 a 5): la cara de adelante de tablas paradas en tres tonos con un
    travesaño, la tapa de dos tablas gastadas, los costados y las patas de atrás."""
    n = 6; w = 2 * CX / n
    tones = ("Tabla", "Tabla_Media", "Tabla_Osc")
    for i in range(n):
        if i not in planks: continue
        x = -CX + w * (i + 0.5); h = CH - 0.05 - rnd.uniform(0.0, 0.03)
        acc.board(tones[(i * 2 + rnd.randrange(2)) % 3], (x, CY0 + 0.025, -0.02), (x, CY0 + 0.025, h), (0, -1, 0), w - 0.014, 0.045)
    acc.board("Viga_Osc", (-CX + 0.03, CY0 - 0.012, 0.56), (CX - 0.03, CY0 - 0.012, 0.56), (0, -1, 0), 0.075, 0.03)
    for x in (-CX + 0.025, CX - 0.025):
        acc.board("Tabla_Osc", (x, CY0 + 0.01, (CH - 0.05) / 2 - 0.01), (x, CY1, (CH - 0.05) / 2 - 0.01), (1, 0, 0), CH - 0.07, 0.04)
        acc.board("Poste", (x, CY1 - 0.02, -0.02), (x, CY1 - 0.02, CH - 0.05), (0, 1, 0), 0.07, 0.07)
    if top:
        for (y, mat, dx) in ((CY0 + 0.11, "Mostrador_Gastado", 0.0), (CY1 - 0.12, "Mostrador", 0.02)):
            acc.board(mat, (-CX - 0.04 + dx, y, CH - 0.025), (CX + 0.04 - dx, y, CH - 0.025), (0, 0, 1), 0.235, 0.05)
        acc.board("Tabla_Media", (-CX + 0.06, CY1 - 0.2, 0.34), (CX - 0.06, CY1 - 0.2, 0.34), (0, 0, 1), 0.3, 0.03)   # el estante de abajo
    else:
        acc.board("Mostrador", (-CX - 0.04, CY0 + 0.11, CH - 0.025), (CX + 0.04, CY0 + 0.11, CH - 0.025), (0, 0, 1), 0.235, 0.05)

def mesa_fondo(acc, y=0.70, half=0.85, h=0.72):
    """La mesa del fondo, entre los postes de atrás: donde el mercader tiene lo que no entra en el mostrador."""
    acc.board("Tabla", (-half, y, h - 0.025), (half, y, h - 0.025), (0, 0, 1), 0.36, 0.05)
    for x in (-half + 0.07, half - 0.07):
        for dy in (-0.13, 0.13):
            acc.board("Viga_Osc", (x, y + dy, -0.02), (x, y + dy, h - 0.05), (0, 1, 0), 0.06, 0.06)
    acc.board("Viga_Osc", (-half + 0.07, y, 0.22), (half - 0.07, y, 0.22), (0, 0, 1), 0.05, 0.05)
    return h

# ── Lo que se vende: canastos, cajones, verdura, pan y queso ─────────────────
def fruta(acc, kind, x, y, z, rnd):
    """Una cosa de comer apoyada en `z`: nabo (morado con la raíz blanca y una hoja), manzana, papa, col."""
    rot = rnd.uniform(0, math.tau)
    if kind in ("Manzana", "Manzana_Verde"):
        gem(acc, kind, x, y, z + 0.045, 0.052, 0.046, sides=5, rot=rot)
    elif kind == "Papa":
        gem(acc, "Papa", x, y, z + 0.04, 0.05, 0.04, sides=5, rot=rot, sx=1.3)
    elif kind == "Nabo":
        lathe(acc, x, y, [(z, 0.0), (z + 0.075, 0.062), (z + 0.12, 0.0)], ["Nabo_Blanco", "Nabo"], sides=5, rot=rot)
        a = rnd.uniform(0, math.tau); u = Vector((math.cos(a), math.sin(a), 0))
        p = Vector((x, y, z + 0.11))
        plate(acc, "Hoja", [p - u * 0.025, p + u * 0.025, p + u * 0.05 + Vector((0, 0, 0.13))], Vector((-u.y, u.x, 0)), 0.01)
    elif kind == "Col":
        lathe(acc, x, y, [(z, 0.0), (z + 0.06, 0.115), (z + 0.15, 0.092), (z + 0.2, 0.0)], ["Col_Osc", "Col_Osc", "Col"], sides=6, rot=rot)

def cesto(acc, x, y, z, rnd, kind, n, r=0.17, h=0.13):
    """Un canasto de mimbre con el montón de lo que lleva y unas cuantas arriba."""
    fill = {"Nabo": "Nabo", "Manzana": "Manzana", "Manzana_Verde": "Manzana_Verde", "Papa": "Papa", "Col": "Col_Osc"}[kind]
    zt = z + h + 0.03
    lathe(acc, x, y, [(z, r * 0.74), (z + h, r), (zt, r * 1.06), (zt, r * 0.9), (zt + 0.06, 0.0)],
          [("Mimbre", "out"), ("Mimbre_Osc", "out"), ("Mimbre_Osc", "up"), (fill, "out")], sides=8, rot=rnd.uniform(0, 1))
    for i in range(n):
        a = rnd.uniform(0, math.tau) if i else 0.0; d = rnd.uniform(0.0, r * 0.5) if i else 0.0
        fruta(acc, kind, x + math.cos(a) * d, y + math.sin(a) * d, zt + 0.035 - d * 0.25, rnd)

def cajon(acc, x, y, z, rnd, kind, n, w=0.44, d=0.32, h=0.22):
    """Un cajón de tablas lleno hasta el borde, con lo de arriba suelto."""
    fill = {"Nabo": "Nabo", "Manzana": "Manzana", "Manzana_Verde": "Manzana_Verde", "Papa": "Papa", "Col": "Col_Osc"}[kind]
    R = math.sqrt(0.5)
    zf = z + h - 0.04
    lathe(acc, x, y, [(z, R), (z + h * 0.5, R), (z + h, R), (z + h, R * 0.86), (zf, R * 0.86)],
          [("Tabla_Media", "out"), ("Tabla", "out"), ("Tabla_Osc", "up"), ("Tabla_Osc", "in")],
          sides=4, rot=math.pi / 4, sx=w, sy=d, top=fill)
    cols = 3 if kind == "Col" else 4
    for i in range(n):
        cxx = x - w * 0.3 + (i % cols) * (w * 0.6 / (cols - 1)) + rnd.uniform(-0.02, 0.02)
        cyy = y - d * 0.2 + ((i // cols) % 2) * d * 0.4 + rnd.uniform(-0.02, 0.02)
        fruta(acc, kind, cxx, cyy, zf - (0.07 if kind == "Col" else 0.015), rnd)

def pan(acc, x, y, z, rnd, along=(0, 1)):
    sx, sy = (1.6, 1.0) if along[0] else (1.0, 1.6)
    lathe(acc, x, y, [(z, 0.07), (z + 0.045, 0.08), (z + 0.088, 0.0)], ["Pan_Corteza", "Pan"], sides=6, rot=rnd.uniform(-0.2, 0.2), sx=sx, sy=sy)

def queso(acc, x, y, z, r=0.14, h=0.1):
    lathe(acc, x, y, [(z, r), (z + h, r), (z + h + 0.015, r * 0.86)], ["Queso_Corteza", "Queso_Corteza"], sides=8, top="Queso")

def bolsa(acc, x, y, z, rnd, fill="Papa", h=0.5, r=0.2, fill_items=3):
    """Una bolsa de arpillera parada y abierta, con el ruedo doblado y lo que guarda asomando."""
    lathe(acc, x, y, [(z, r * 0.8), (z + h * 0.3, r), (z + h * 0.82, r * 0.86), (z + h * 0.9, r * 0.95), (z + h * 0.9, r * 0.78), (z + h * 0.98, 0.0)],
          [("Arpillera", "out"), ("Arpillera", "out"), ("Arpillera_Osc", "out"), ("Arpillera_Osc", "up"), (fill, "out")], sides=7, rot=rnd.uniform(0, 1))
    for i in range(fill_items):
        a = i * 2.1; d = 0.05 + 0.03 * (i % 2)
        if fill in ("Carbon",):
            gem(acc, "Carbon_Brillo" if i % 2 else "Carbon", x + math.cos(a) * d, y + math.sin(a) * d, z + h * 0.95, 0.05, 0.04, sides=4, rot=a)
        else:
            fruta(acc, fill, x + math.cos(a) * d, y + math.sin(a) * d, z + h * 0.9, rnd)

# ═══════════════════════════════════════════════════════════════════════════
#  1 · El puesto de verduras (Produce stall)
# ═══════════════════════════════════════════════════════════════════════════
TV_Y, TV_ZE, TV_ZR = 1.40, 2.12, 2.80     # el toldo: el alero a ±1,40, a 2,12 m; la cumbrera a 2,80
TV_X = 1.70
TV_N = 8                                   # franjas de lona

def toldo_z(y):
    return TV_ZR + (TV_ZE - TV_ZR) * min(1.0, abs(y) / TV_Y)

def toldo_rayado(acc):
    """La lona a rayas ocre y crema a dos aguas, las franjas de atrás hacia adelante pasando por la cumbrera,
    con una panza en el medio de cada faldón y la caída de adelante en lenguas redondeadas (panel 2)."""
    w = 2 * TV_X / TV_N
    ys = (TV_Y, TV_Y * 0.5, 0.0, -TV_Y * 0.5, -TV_Y)
    for i in range(TV_N):
        a = -TV_X + i * w; b = a + w
        mat = "Lona_Ocre" if i % 2 == 0 else "Lona_Crema"
        grid = [[(x, y, toldo_z(y) + 0.035 - (0.045 if 0 < abs(y) < TV_Y else 0.0)) for x in (a, b)] for y in ys]
        skip = (() if i == 0 else ("c0",)) + (() if i == TV_N - 1 else ("cN",))
        sheet(acc, mat, grid, 0.035, skip=skip)
        zt = toldo_z(-TV_Y) + 0.035
        yf = -TV_Y - 0.002
        plate(acc, mat, [(a, yf, zt), (b, yf, zt), (b, yf, zt - 0.15), (b - w * 0.22, yf, zt - 0.205), (a + w * 0.22, yf, zt - 0.205), (a, yf, zt - 0.15)], (0, -1, 0), 0.025)
    # lo que la sostiene: la cumbrera sobre dos pies derechos y las varas de las puntas
    pole(acc, (-TV_X + 0.05, 0.0, TV_ZR - 0.04), (TV_X - 0.05, 0.0, TV_ZR - 0.04), 0.04, "Viga", sides=5)
    for x in (-PX, PX):
        pole(acc, (x, 0.0, 2.15), (x, 0.0, TV_ZR - 0.06), 0.045, "Poste", sides=5, caps=False)
        for s in (-1, 1):
            pole(acc, (x, s * (TV_Y - 0.03), toldo_z(TV_Y) - 0.03), (x, 0.0, TV_ZR - 0.04), 0.03, "Viga", sides=4, caps=False)

def puesto_verduras():
    rnd = random.Random(11)
    a = Acc()
    suelo(a, rnd)
    postes(a, toldo_z(PYF) - 0.04, toldo_z(PYB) - 0.04)
    toldo_rayado(a)
    mostrador(a, rnd)
    top = CH
    th = mesa_fondo(a)
    L = {k: Acc() for k in ("Nivel_comida_1", "Nivel_comida_2", "Nivel_comida_3")}
    # 1 · poco: un canasto de nabos en el mostrador y un cajón de manzanas al pie
    l = L["Nivel_comida_1"]
    cesto(l, -0.80, -0.68, top, rnd, "Nabo", 4)
    cajon(l, -0.62, FOOT_Y, 0.0, rnd, "Manzana", 6)
    # 2 · la mitad: panes y un queso arriba; coles y otro canasto de nabos al pie
    l = L["Nivel_comida_2"]
    for k, x in enumerate((0.0, 0.17, 0.34)): pan(l, x, -0.72 + 0.02 * (k % 2), top, rnd)
    pan(l, 0.09, -0.68, top + 0.075, rnd, along=(1, 0))
    queso(l, 0.64, -0.66, top)
    cajon(l, 0.0, FOOT_Y, 0.0, rnd, "Col", 3)
    cesto(l, -1.12, -1.15, 0.0, rnd, "Nabo", 4, r=0.19, h=0.16)
    # 3 · lleno: manzanas y quesos apilados arriba, papas y coles al pie, la mesa del fondo cargada
    l = L["Nivel_comida_3"]
    cesto(l, -0.32, -0.64, top, rnd, "Manzana", 5, r=0.15, h=0.11)
    queso(l, 0.98, -0.66, top, r=0.13); queso(l, 0.97, -0.66, top + 0.115, r=0.115, h=0.09)
    cajon(l, 0.56, FOOT_Y, 0.0, rnd, "Papa", 6)
    cesto(l, 1.08, -1.15, 0.0, rnd, "Col", 3, r=0.19, h=0.15)
    cajon(l, -0.42, 0.70, th, rnd, "Manzana_Verde", 6)
    bolsa(l, 0.42, 0.70, th, rnd, "Papa", h=0.42, r=0.17)
    a.build("puesto_verduras")
    for k, acc in L.items(): acc.build(k)

# ═══════════════════════════════════════════════════════════════════════════
#  2 · El puesto de pescado y carne (Fish and meat stall)
# ═══════════════════════════════════════════════════════════════════════════
TP_Y, TP_ZE, TP_ZR, TP_X = 1.38, 2.10, 2.86, 1.72   # el techo de tablillas: alero, cumbrera, ancho
RAIL_Z = 1.98                                        # la vara de colgar, entre los postes de adelante

def techo_z(y, ye, ze, zr):
    return zr + (ze - zr) * min(1.0, abs(y) / ye)

def techo_tablillas(acc, rnd):
    """El techo a dos aguas de tablillas grandes en tres hileras por faldón, cada hilera montada arriba de la
    de abajo, en tres tonos y desparejas (panel 3)."""
    for s in (-1, 1):   # −1: el faldón de adelante
        eave = Vector((0, s * TP_Y, TP_ZE)); ridge = Vector((0, 0, TP_ZR))
        up = (ridge - eave).normalized()
        nrm = Vector((0, s * (TP_ZR - TP_ZE), TP_Y)).normalized()
        for row, (s0, s1) in enumerate(((0.0, 0.42), (0.33, 0.74), (0.65, 1.03))):
            off = (0.0, 0.29, 0.13)[row] * (1 if s < 0 else -1)
            x = -TP_X - off
            while x < TP_X - 0.05:
                wdt = rnd.uniform(0.48, 0.64)
                xa, xb = max(x, -TP_X), min(x + wdt, TP_X)
                x += wdt
                if xb - xa < 0.14: continue
                xm = (xa + xb) / 2
                L = (ridge - eave).length
                p0 = eave + up * (L * (s0 + rnd.uniform(-0.02, 0.02))) + nrm * (0.03 + 0.03 * row + 0.03)
                p1 = eave + up * (L * s1) + nrm * (0.03 + 0.03 * row)
                p0.x = p1.x = xm
                mat = ("Ripia", "Ripia_Clara", "Ripia_Osc")[rnd.randrange(3)]
                acc.board(mat, p0, p1, nrm, xb - xa - 0.025, 0.04)
    acc.board("Ripia_Osc", (-TP_X - 0.02, 0, TP_ZR + 0.1), (TP_X + 0.02, 0, TP_ZR + 0.1), (0, 0, 1), 0.2, 0.06)   # la cumbrera
    # lo que lo sostiene: la viga de la cumbrera, los pies derechos y los cabios de las puntas
    pole(acc, (-TP_X + 0.04, 0.0, TP_ZR - 0.06), (TP_X - 0.04, 0.0, TP_ZR - 0.06), 0.06, "Viga_Osc", sides=5)
    for x in (-PX, PX):
        pole(acc, (x, 0.0, 2.1), (x, 0.0, TP_ZR - 0.08), 0.05, "Poste", sides=5, caps=False)
        for s in (-1, 1):
            pole(acc, (x, s * (TP_Y - 0.04), TP_ZE + 0.01), (x, 0.0, TP_ZR - 0.02), 0.04, "Viga", sides=4, caps=False)
        acc.board("Viga", (x, -1.15, 2.22), (x, 1.15, 2.22), (0, 0, 1), 0.08, 0.1)   # el tirante del hastial

def barril(acc, x, y, rnd, r=0.24, h=0.62, salt=True):
    """Un barril de duelas con dos zunchos oscuros; con sal, la sal gruesa arriba en montón."""
    lathe(acc, x, y, [(0.0, r * 0.86), (0.07, r * 0.9), (h * 0.5, r), (h - 0.07, r * 0.9), (h, r * 0.86)],
          ["Hierro", "Tabla_Media", "Tabla", "Hierro"], sides=8, rot=rnd.uniform(0, 1), top="Tabla_Osc")
    if salt:
        lathe(acc, x, y, [(h - 0.01, r * 0.8), (h + 0.08, 0.0)], ["Sal"], sides=7)

def pescado(acc, head, tail, side, rnd, body=0.075):
    """Un pescado seco facetado de la cabeza a la cola: la cabeza en punta, la panza ancha, el cuerpo que se
    afina hacia la cola (el lomo oscuro, la panza plateada) y la cola abierta, una chapa con espesor. `side` es
    hacia dónde está el lomo."""
    h = Vector(head); t = Vector(tail); ax = t - h; Lf = ax.length; ax.normalize()
    sd = Vector(side); sd = (sd - sd.dot(ax) * ax).normalized(); up = ax.cross(sd).normalized()
    def ring(f, w):
        m = h + ax * (Lf * f)
        return [m + sd * w, m + up * w * 0.4, m - sd * w, m - up * w * 0.4]
    V = [tuple(h)] + [tuple(p) for p in ring(0.18, body * 0.8) + ring(0.45, body) + ring(0.78, body * 0.22)]
    c = h + ax * (Lf * 0.42)
    for k in range(4):
        j = (k + 1) % 4
        mat = "Pez_Lomo" if k in (0, 3) else "Pez"
        acc.add(mat, V, _wind(V, [(0, 1 + k, 1 + j), (1 + k, 1 + j, 5 + j, 5 + k), (5 + k, 5 + j, 9 + j, 9 + k)], c))
    acc.add("Pez", V, _wind(V, [(9, 10, 11, 12)], c))
    base = h + ax * (Lf * 0.76)
    plate(acc, "Pez_Lomo", [base - sd * 0.016, base + sd * 0.016, t + sd * body * 1.05 + ax * 0.03, t - sd * body * 1.05 + ax * 0.03], up, 0.014)

def colgado(acc, x, y, z, length=0.12):
    pole(acc, (x, y, z), (x, y, z - length), 0.007, "Soga", sides=3, caps=False)

def pescado_colgado(acc, x, rnd, y=PYF - 0.02):
    colgado(acc, x, y, RAIL_Z)
    z = RAIL_Z - 0.11
    pescado(acc, (x + rnd.uniform(-0.02, 0.02), y, z - 0.5), (x, y, z), (1, 0, 0), rnd, body=0.085)

def jamon(acc, x, rnd, y=PYF - 0.02):
    """Un jamón ahumado colgado del hueso: el cuerpo oscuro rojizo en gota y el hueso claro arriba."""
    colgado(acc, x, y, RAIL_Z, 0.1)
    zt = RAIL_Z - 0.1
    lathe(acc, x, y, [(zt - 0.47, 0.0), (zt - 0.41, 0.085), (zt - 0.27, 0.125), (zt - 0.13, 0.075), (zt - 0.05, 0.035), (zt - 0.05, 0.022), (zt, 0.022)],
          ["Jamon_Osc", "Jamon", "Jamon", "Jamon_Osc", ("Grasa", "up"), "Hueso"], sides=5, rot=rnd.uniform(0, 1), sy=0.85, top="Hueso")

def puesto_pescado():
    rnd = random.Random(23)
    a = Acc()
    suelo(a, rnd)
    hf = techo_z(PYF, TP_Y, TP_ZE, TP_ZR) - 0.05; hb = techo_z(PYB, TP_Y, TP_ZE, TP_ZR) - 0.05
    postes(a, hf, hb)
    techo_tablillas(a, rnd)
    mostrador(a, rnd)
    pole(a, (-PX, PYF - 0.02, RAIL_Z), (PX, PYF - 0.02, RAIL_Z), 0.03, "Viga_Osc", sides=5)   # la vara de colgar
    # siempre: los barriles de sal (uno al pie, adelante a la izquierda, y uno atrás), el tajo con la cuchilla
    barril(a, -1.12, -1.2, rnd)
    barril(a, -0.98, 0.72, rnd, r=0.22, h=0.56, salt=False)
    barril(a, -0.5, 0.78, rnd, r=0.2, h=0.5)
    lathe(a, 1.12, -1.2, [(0.0, 0.23), (0.06, 0.21), (0.44, 0.2)], ["Corteza_Osc", "Corteza"], sides=7, top="Tronco_Corte")
    a.board("Hierro_Filo", (1.08, -1.22, 0.44), (1.08, -1.22, 0.6), (0, -1, 0), 0.2, 0.012)       # la hoja clavada
    pole(a, (1.18, -1.22, 0.585), (1.42, -1.22, 0.66), 0.018, "Viga_Osc", sides=4)                  # el mango
    a.board("Tabla_Media", (0.45, -0.66, CH + 0.015), (0.95, -0.66, CH + 0.015), (0, 0, 1), 0.32, 0.03)   # la tabla de cortar
    L = {k: Acc() for k in ("Nivel_comida_1", "Nivel_comida_2", "Nivel_comida_3")}
    top = CH
    # 1 · poco: dos pescados colgados y uno arriba del mostrador
    l = L["Nivel_comida_1"]
    for x in (-0.75, 0.45): pescado_colgado(l, x, rnd)
    pescado(l, (-1.0, -0.72, top + 0.035), (-0.48, -0.66, top + 0.035), (0, 1, 0), rnd)
    # 2 · la mitad: un jamón y dos pescados más colgados, la carne en la tabla, otro pescado
    l = L["Nivel_comida_2"]
    jamon(l, -0.15, rnd)
    for x in (-1.05, 1.05): pescado_colgado(l, x, rnd)
    lathe(l, 0.7, -0.66, [(top + 0.03, 0.12), (top + 0.08, 0.1), (top + 0.1, 0.0)], ["Carne", ("Carne", "out")], sides=6, sx=1.5, rot=0.3)
    lathe(l, 0.6, -0.66, [(top + 0.03, 0.04), (top + 0.1, 0.03)], ["Grasa"], sides=5, top="Grasa")
    pescado(l, (-0.92, -0.56, top + 0.035), (-0.4, -0.58, top + 0.035), (0, 1, 0), rnd)
    # 3 · lleno: la vara llena (dos jamones y un pescado más), un cajón de pescado arriba y otro al pie
    l = L["Nivel_comida_3"]
    for x in (-0.45, 0.75): jamon(l, x, rnd)
    pescado_colgado(l, 0.15, rnd)
    for (cx, cy, cz) in ((0.05, -0.68, top), (-0.45, FOOT_Y, 0.0)):
        R = math.sqrt(0.5)
        lathe(l, cx, cy, [(cz, R), (cz + 0.16, R), (cz + 0.16, R * 0.86), (cz + 0.12, R * 0.86)],
              [("Tabla_Media", "out"), ("Tabla_Osc", "up"), ("Tabla_Osc", "in")], sides=4, rot=math.pi / 4, sx=0.5, sy=0.34, top="Sal")
        for k in range(2):
            pescado(l, (cx - 0.22, cy - 0.06 + k * 0.12, cz + 0.15), (cx + 0.22, cy - 0.05 + k * 0.12, cz + 0.15), (0, 1, 0), rnd, body=0.065)
    a.build("puesto_pescado")
    for k, acc in L.items(): acc.build(k)

# ═══════════════════════════════════════════════════════════════════════════
#  3 · El puesto de leña y carbón (Fuel stall)
# ═══════════════════════════════════════════════════════════════════════════
TL_Y, TL_ZE, TL_ZR, TL_X = 1.34, 2.12, 2.72, 1.78    # el techo de paja: ancho, con el alero bajo; arriba de todo (los palos) ~3 m

def techo_paja(acc, rnd):
    """La paja dorada en dos capas gruesas por faldón, cada una con el borde de abajo desflecado en mechones,
    la cumbrera en rollo y los palos cruzados encima (panel 4)."""
    n = 13
    xs = [-TL_X + 2 * TL_X * k / (n - 1) for k in range(n)]
    for s in (-1, 1):
        def P(t, x, lift):
            return (x, s * TL_Y * (1 - t), TL_ZE + (TL_ZR - TL_ZE) * t + lift)
        for layer, (t0, t1, lift, mat) in enumerate(((-0.02, 0.62, 0.17, "Paja_Osc"), (0.48, 1.04, 0.26, "Paja"))):
            hi = [P(t1, x, lift) for x in xs]
            lo = []
            for k, x in enumerate(xs):
                jag = 0.0 if k % 2 == 0 else 0.07
                lo.append(P(t0 - 0.02 + jag * 0.5 + rnd.uniform(-0.015, 0.015), x, lift - (0.07 if k % 2 == 0 else 0.0)))
            grid = [hi, lo] if s < 0 else [lo, hi]
            sheet(acc, mat, grid, 0.17)
    prism_y_ridge = [(-0.19, TL_ZR + 0.13), (0.0, TL_ZR + 0.25), (0.19, TL_ZR + 0.13), (0.0, TL_ZR + 0.04)]
    V = [(x, y, z) for x in (-TL_X - 0.04, TL_X + 0.04) for (y, z) in prism_y_ridge]
    F = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 1, 2, 3), (4, 5, 6, 7)]
    acc.add("Paja_Lomo", V, _wind(V, F, (0, 0, TL_ZR + 0.14)))
    for x in (-1.45, -0.72, 0.0, 0.72, 1.45):   # los palos cruzados de la cumbrera
        for s in (-1, 1):
            pole(acc, (x, s * 0.34, TL_ZR + 0.04), (x, -s * 0.16, TL_ZR + 0.27), 0.024, "Corteza_Osc", sides=4)
    # lo que lo sostiene
    pole(acc, (-TL_X + 0.05, 0.0, TL_ZR - 0.02), (TL_X - 0.05, 0.0, TL_ZR - 0.02), 0.06, "Corteza", sides=5)
    for x in (-PX, PX):
        pole(acc, (x, 0.0, 2.05), (x, 0.0, TL_ZR - 0.05), 0.055, "Poste", sides=5, caps=False)
        for s in (-1, 1):
            pole(acc, (x, s * (TL_Y - 0.05), TL_ZE + 0.08), (x, 0.0, TL_ZR + 0.02), 0.045, "Corteza", sides=4, caps=False)

def leno(acc, x, z, y0, y1, r, rot):
    """Un leño partido acostado a lo largo de Y: cuña de tres caras (dos partidas claras y la corteza) con las
    puntas cortadas bien claras hacia adelante y atrás."""
    sec = [(x + r * math.cos(rot + math.tau * k / 3), z + r * math.sin(rot + math.tau * k / 3)) for k in range(3)]
    prism_y(acc, sec, y0, y1, ["Lena_Cara", "Corteza", "Lena_Cara"], "Lena_Corte")

def pila(rows, x0, x1, y0, y1, r, rnd):
    """Los lugares de una pila de leña: [(x, z, rot)] por fila, de abajo hacia arriba."""
    out = []
    for i, n in enumerate(rows):
        span = (x1 - x0) - i * r * 0.9
        cx = (x0 + x1) / 2
        row = []
        for k in range(n):
            x = cx - span / 2 + span * (k + 0.5) / n
            rot = (math.pi / 2 if (k + i) % 2 else -math.pi / 2) + rnd.uniform(-0.25, 0.25)
            row.append((x + rnd.uniform(-0.015, 0.015), r * 0.62 + i * r * 1.42, rot))
        out.append(row)
    return out

def rueda(acc, cx, cy, cz, R, w=0.05):
    """Una rueda de rayos parada (el eje a lo largo de Y): la llanta de ocho lados, dos palos en cruz y el cubo."""
    n = 8; ri = R - 0.05
    def pt(r, k, y): a = math.tau * k / n + 0.2; return (cx + r * math.cos(a), y, cz + r * math.sin(a))
    V = [pt(R, k, cy - w / 2) for k in range(n)] + [pt(R, k, cy + w / 2) for k in range(n)] + \
        [pt(ri, k, cy - w / 2) for k in range(n)] + [pt(ri, k, cy + w / 2) for k in range(n)]
    F = []
    for k in range(n):
        j = (k + 1) % n
        mid = Vector(pt((R + ri) / 2, k + 0.5, cy))
        radial = mid - Vector((cx, cy, cz))
        F.append(_toward(V, (k, j, n + j, n + k), radial))                         # afuera
        F.append(_toward(V, (2 * n + k, 2 * n + j, 3 * n + j, 3 * n + k), -radial))  # adentro
        F.append(_toward(V, (k, j, 2 * n + j, 2 * n + k), (0, -1, 0)))              # cara de adelante
        F.append(_toward(V, (n + k, n + j, 3 * n + j, 3 * n + k), (0, 1, 0)))       # cara de atrás
    acc.add("Viga_Osc", V, F)
    for a in (0.2, 0.2 + math.pi / 2):
        d = Vector((math.cos(a), 0, math.sin(a))) * ri
        acc.board("Viga", Vector((cx, cy, cz)) - d, Vector((cx, cy, cz)) + d, (0, 1, 0), 0.04, 0.03)
    pole(acc, (cx, cy - 0.06, cz), (cx, cy + 0.06, cz), 0.05, "Viga_Osc", sides=6)

CART = dict(x0=0.12, x1=0.86, y=-1.24, z=0.32, w=0.5, h=0.2, wx=0.98, wr=0.27)

def carretilla(acc):
    """La carretilla de mano, siempre a la derecha adelante (panel 4): la caja de tablas, la rueda en la punta de
    la derecha, los dos brazos hacia la izquierda y las dos patas."""
    c = CART
    xm = (c["x0"] + c["x1"]) / 2; R = math.sqrt(0.5)
    lathe(acc, xm, c["y"], [(c["z"], R), (c["z"] + c["h"], R), (c["z"] + c["h"], R * 0.88), (c["z"] + 0.04, R * 0.88)],
          [("Tabla_Media", "out"), ("Tabla_Osc", "up"), ("Tabla", "in")], sides=4, rot=math.pi / 4, sx=c["x1"] - c["x0"], sy=c["w"],
          bottom="Tabla_Osc", top=None)
    acc.board("Tabla", (c["x0"] + 0.03, c["y"], c["z"] + 0.045), (c["x1"] - 0.03, c["y"], c["z"] + 0.045), (0, 0, 1), c["w"] - 0.06, 0.02)   # el piso
    rueda(acc, c["wx"], c["y"], c["wr"], c["wr"])
    for s in (-1, 1):
        y = c["y"] + s * (c["w"] / 2 - 0.03)
        pole(acc, (c["wx"], y, c["wr"]), (c["x0"] - 0.55, y, c["z"] + 0.2), 0.026, "Viga", sides=5)   # los brazos
        pole(acc, (c["x0"] + 0.06, y, c["z"]), (c["x0"] + 0.02, y, -0.01), 0.025, "Viga_Osc", sides=4)  # las patas
    pole(acc, (c["wx"], c["y"] - c["w"] / 2 + 0.02, c["wr"]), (c["wx"], c["y"] + c["w"] / 2 - 0.02, c["wr"]), 0.018, "Hierro", sides=4)

def puesto_lena():
    rnd = random.Random(37)
    a = Acc()
    suelo(a, rnd)
    hf = techo_z(PYF, TL_Y, TL_ZE, TL_ZR) - 0.1; hb = techo_z(PYB, TL_Y, TL_ZE, TL_ZR) - 0.1
    postes(a, hf, hb)
    techo_paja(a, rnd)
    carretilla(a)
    # los durmientes donde apoyan las pilas (siempre: se ven con el puesto vacío)
    for x0, x1 in ((-1.28, -0.1), (0.12, 1.28)):
        for y in (-0.16, 0.58):
            a.board("Corteza_Osc", (x0, y, 0.04), (x1, y, 0.04), (0, 0, 1), 0.1, 0.08)
    L = {k: Acc() for k in ("Nivel_lena_1", "Nivel_lena_2", "Nivel_lena_3", "Nivel_carbon_1", "Nivel_carbon_2", "Nivel_carbon_3")}
    r = 0.1; y0, y1 = -0.3, 0.72
    izq = pila((6, 6, 5, 5, 4, 3), -1.28, -0.1, y0, y1, r, rnd)
    der = pila((6, 6, 5, 5, 4, 3), 0.12, 1.28, y0 + 0.04, y1 + 0.04, r, rnd)
    lift = 0.06   # arriba de los durmientes
    # qué filas de qué pila van en cada nivel: crecen las dos parejas (poco, la mitad, lleno)
    plan = {"Nivel_lena_1": ((izq, (0, 1)),), "Nivel_lena_2": ((izq, (2, 3)), (der, (0, 1))), "Nivel_lena_3": ((izq, (4, 5)), (der, (2, 3, 4, 5)))}
    for name, parts in plan.items():
        for (p, rows) in parts:
            yy0, yy1 = (y0, y1) if p is izq else (y0 + 0.04, y1 + 0.04)
            for i in rows:
                for (x, z, rot) in p[i]:
                    d = rnd.uniform(-0.04, 0.04)
                    leno(L[name], x, z + lift, yy0 + d, yy1 + d, r, rot)
    # el carbón: una bolsa, dos más, y la carretilla cargada
    bolsa(L["Nivel_carbon_1"], -1.18, -1.15, 0.0, rnd, "Carbon", h=0.56, r=0.21)
    bolsa(L["Nivel_carbon_2"], -0.74, -1.24, 0.0, rnd, "Carbon", h=0.5, r=0.2)
    bolsa(L["Nivel_carbon_2"], -1.02, -0.72, 0.0, rnd, "Carbon", h=0.6, r=0.22)
    c = CART; l = L["Nivel_carbon_3"]
    xm = (c["x0"] + c["x1"]) / 2
    lathe(l, xm, c["y"], [(c["z"] + 0.12, 0.62), (c["z"] + c["h"] + 0.1, 0.0)], ["Carbon"], sides=4, rot=math.pi / 4, sx=c["x1"] - c["x0"] - 0.05, sy=c["w"] - 0.05)
    for k in range(6):
        gem(l, "Carbon_Brillo" if k % 2 else "Carbon", xm - 0.24 + k * 0.1, c["y"] + rnd.uniform(-0.1, 0.1), c["z"] + c["h"] + 0.02 + rnd.uniform(0, 0.04), 0.06, 0.045, sides=4, rot=k)
    bolsa(l, -0.42, -1.2, 0.0, rnd, "Carbon", h=0.46, r=0.18)
    a.build("puesto_lena")
    for k, acc in L.items(): acc.build(k)

# ═══════════════════════════════════════════════════════════════════════════
#  4 · El puesto de paños y cueros (Cloth and leather stall)
# ═══════════════════════════════════════════════════════════════════════════
TC_X, TC_Y, TC_Z = 1.68, 1.40, 2.66          # la lona: casi plana, con la punta en el medio y panza en los bordes

def lona_z(x, y):
    u = max(abs(x) / TC_X, abs(y) / TC_Y)
    z = TC_Z - 0.24 * u
    if u > 0.99 and min(abs(abs(x) - TC_X), abs(abs(y) - TC_Y)) < 1e-6 and not (abs(abs(x) - TC_X) < 1e-6 and abs(abs(y) - TC_Y) < 1e-6):
        z -= 0.07   # el borde, entre las puntas, cuelga
    elif 0.3 < u < 0.7:
        z -= 0.025
    return z

def lona_azul(acc):
    xs = [-TC_X + 2 * TC_X * k / 4 for k in range(5)]
    ys = [TC_Y - 2 * TC_Y * k / 4 for k in range(5)]
    grid = [[(x, y, lona_z(x, y)) for x in xs] for y in ys]
    sheet(acc, "Lona_Azul", grid, 0.035)
    # la caída de los bordes de adelante y de los costados, con la orilla de abajo ondeada
    for (pts_top, n) in (([(x, -TC_Y - 0.002, lona_z(x, -TC_Y)) for x in xs], (0, -1, 0)),
                         ([(-TC_X - 0.002, y, lona_z(-TC_X, y)) for y in ys], (-1, 0, 0)),
                         ([(TC_X + 0.002, y, lona_z(TC_X, y)) for y in ys[::-1]], (1, 0, 0))):
        bot = []
        for k, p in enumerate(pts_top[::-1]):
            drop = 0.2 if k % 2 == 0 else 0.15
            bot.append((p[0], p[1], p[2] - drop))
        plate(acc, "Lona_Azul_Osc", pts_top + bot, n, 0.02)

def cuero(acc, H, U, n, mat="Cuero", k=1.0, cord=0.12):
    """Un cuero curtido colgado, estirado: la silueta del animal (cuello, patas, cola) parada en el plano de `U`
    (horizontal) y Z, mirando hacia `n`, colgado de `H` (arriba al medio)."""
    half = [(0.06, 0.0), (0.22, -0.08), (0.27, -0.16), (0.19, -0.24), (0.2, -0.48), (0.28, -0.6), (0.14, -0.62), (0.03, -0.74)]
    outline = half + [(-u, v) for (u, v) in half[::-1]]
    H = Vector(H); U = Vector(U).normalized()
    pts = [H + U * (u * k) + Vector((0, 0, v * k)) for (u, v) in outline]
    plate(acc, mat, pts, n, 0.022)
    pole(acc, H + Vector((0, 0, cord)), H - Vector((0, 0, 0.01)), 0.008, "Soga", sides=3, caps=False)

def zapatos(acc, x, y, z, lace=0.38):
    """Un par de zapatos de cuero colgados de los cordones, de punta para abajo."""
    for dx in (-0.06, 0.06):
        pole(acc, (x, y, z), (x + dx, y, z - lace), 0.006, "Soga", sides=3, caps=False)
        zb = z - lace - 0.22
        lathe(acc, x + dx, y, [(zb, 0.0), (zb + 0.06, 0.05), (zb + 0.2, 0.045), (zb + 0.22, 0.04)],
              ["Cuero_Osc", "Cuero_Osc", "Cuero"], sides=5, sx=0.8, sy=1.25, rot=0.3, top="Hueco")

def pliegos(acc, x, y, z, mats, rnd, w=0.38, d=0.28, h=0.055):
    """Una pila de paños doblados, cada uno un poco corrido."""
    for i, m in enumerate(mats):
        a = rnd.uniform(-0.12, 0.12); dx = rnd.uniform(-0.02, 0.02)
        u = Vector((math.cos(a), math.sin(a), 0)) * (w / 2)
        zc = z + h * (i + 0.5)
        c = Vector((x + dx, y, zc))
        acc.board(m, c - u, c + u, (0, 0, 1), d, h - 0.004)

def rollo(acc, a, b, r, mat, cap="Lana_Corte"):
    pole(acc, a, b, r, mat, sides=7, caps=True, cap_mat=cap)

def puesto_panos():
    rnd = random.Random(53)
    a = Acc()
    suelo(a, rnd)
    hf = hb = 2.30   # abajo de la lona también en las puntas de las vigas (ahí la lona cae: asomaban)
    postes(a, hf, hb, poke=0.26, cap="Viga_Osc")
    lona_azul(a)
    mostrador(a, rnd)
    # el paño azul que cuelga por delante del mostrador (siempre: la seña del puesto)
    yf = CY0 - 0.01
    plate(a, "Tela_Azul", [(-0.42, yf, CH + 0.005), (0.18, yf, CH + 0.005), (0.18, yf, 0.42), (0.04, yf, 0.34), (-0.12, yf, 0.4), (-0.28, yf, 0.33), (-0.42, yf, 0.41)], (0, -1, 0), 0.015)
    a.board("Tela_Azul", (-0.42, CY0 + 0.12, CH + 0.008), (0.18, CY0 + 0.12, CH + 0.008), (0, 0, 1), 0.25, 0.012)
    L = {k: Acc() for k in ("Nivel_ropa_1", "Nivel_ropa_2", "Nivel_ropa_3")}
    top = CH + 0.016
    # 1 · poco: una pila de paño crudo en el mostrador y un cuero colgado al costado
    l = L["Nivel_ropa_1"]
    pliegos(l, -0.82, -0.68, top, ["Tela_Crema", "Tela_Crema", "Lana", "Tela_Crema"], rnd)
    cuero(l, (-PX - 0.08, -0.35, hf - 0.16), (0, 1, 0), (-1, 0, 0))
    # 2 · la mitad: paño azul y marrón, un rollo de lana, otro cuero adelante y un par de zapatos
    l = L["Nivel_ropa_2"]
    pliegos(l, -0.1, -0.7, top + 0.012, ["Tela_Marron", "Tela_Azul", "Tela_Marron"], rnd)
    rollo(l, (0.35, -0.6, top + 0.09), (0.85, -0.62, top + 0.09), 0.088, "Lana")
    cuero(l, (-0.98, PYF - 0.06, hf - 0.4), (1, 0, 0), (0, -1, 0), "Cuero_Claro", k=0.9, cord=0.32)
    zapatos(l, -0.46, PYF - 0.06, hf - 0.1)
    # 3 · lleno: más paño y rollos, el cuero de la derecha, otro par de zapatos, la bolsa y la vasija al pie
    l = L["Nivel_ropa_3"]
    pliegos(l, -0.46, -0.6, top, ["Tela_Ocre", "Tela_Roja", "Tela_Ocre"], rnd, w=0.3, d=0.24)
    rollo(l, (0.38, -0.78, top + 0.08), (0.84, -0.79, top + 0.08), 0.078, "Tela_Azul", cap="Tela_Azul")
    rollo(l, (0.42, -0.69, top + 0.23), (0.86, -0.7, top + 0.23), 0.075, "Tela_Ocre", cap="Tela_Ocre")
    pliegos(l, 1.08, -0.66, top, ["Cuero_Claro", "Cuero"], rnd, w=0.32, d=0.3, h=0.03)
    cuero(l, (PX + 0.08, -0.32, hf - 0.16), (0, 1, 0), (1, 0, 0), "Cuero_Osc")
    zapatos(l, 0.98, PYF - 0.06, hf - 0.1)
    lathe(l, 1.02, -1.2, [(0.0, 0.1), (0.12, 0.13), (0.26, 0.1)], ["Cuero", "Cuero"], sides=6, sx=1.35, rot=0.2, top="Cuero_Osc")   # la bolsa
    l.board("Cuero_Osc", (0.88, -1.33, 0.25), (1.16, -1.33, 0.25), (0, -1, 0), 0.12, 0.015)
    lathe(l, 1.26, -1.06, [(0.0, 0.075), (0.09, 0.13), (0.22, 0.095), (0.26, 0.11), (0.26, 0.085)],
          ["Barro", "Barro", "Barro", ("Barro", "up")], sides=7, top="Hueco")   # la vasija
    a.build("puesto_panos")
    for k, acc in L.items(): acc.build(k)

# ═══════════════════════════════════════════════════════════════════════════
#  5 · La obra (Construction stages, la primera): una sola para los cuatro
# ═══════════════════════════════════════════════════════════════════════════
def armazon_puesto_mercado():
    rnd = random.Random(5)
    a = Acc()
    suelo(a, rnd)
    postes(a, 2.28, 2.24)
    mostrador(a, rnd, planks=(0, 2, 3, 5), top=False)
    for k in range(3):   # tablas esperando, a la derecha
        a.board(("Tabla", "Tabla_Media", "Tabla_Osc")[k], (0.15 + k * 0.03, 0.15 + k * 0.17, 0.02 + (k == 2) * 0.04),
                (1.2 + k * 0.03, 0.2 + k * 0.17, 0.02 + (k == 2) * 0.04), (0, 0, 1), 0.16, 0.035)
    a.build("armazon_puesto_mercado")

# ═══════════════════════════════════════════════════════════════════════════
#  6 · La cerca baja de troncos que rodea la plaza (panel Marketplace)
# ═══════════════════════════════════════════════════════════════════════════
#  Un módulo de 2,0 m a lo largo de X (de −1 a +1), como empalizada_tramo: el juego lo repite y lo estira a lo
#  largo de una línea. Los dos postes van CENTRADOS en las puntas (x = ±1): al repetirse, el poste de la punta
#  de un módulo cae exactamente sobre el del siguiente (la misma malla en el mismo lugar, no se nota) y las
#  dos varas llegan justo a ±1 con la misma altura y el mismo grosor, metidas en el poste. Por eso el sólido
#  pasa apenas de ±1 (el medio poste de cada punta).
CE_H = 1.1                  # el alto de los postes
CE_R = 0.085                # su radio
CE_VARAS = (0.45, 0.85)     # las dos varas de troncos

def cerca_mercado():
    a = Acc()
    for x in (-1.0, 1.0):
        pole(a, (x, 0.0, -0.05), (x, 0.0, CE_H), CE_R, "Corteza", sides=6, caps=True, cap_mat="Tronco_Corte", rot=0.0)
    for i, z in enumerate(CE_VARAS):
        r = 0.058 - 0.006 * i; sag = 0.025 + 0.01 * i
        mat = ("Corteza_Osc", "Corteza")[i]
        # dos tramos con una panza apenas en el medio: las puntas, iguales en ±1 (empalman con el módulo de al lado)
        pole(a, (-1.0, 0.0, z), (0.0, 0.0, z - sag), r, mat, sides=6, caps=False, rot=0.3)
        pole(a, (0.0, 0.0, z - sag), (1.0, 0.0, z), r, mat, sides=6, caps=False, rot=0.3)
        for x in (-1.0, 1.0):   # la atadura de soga al poste (simétrica: la del módulo de al lado cae encima)
            pole(a, (x, 0.0, z - 0.045), (x, 0.0, z + 0.045), CE_R + 0.012, "Soga", sides=6, caps=False)
    a.build("cerca_mercado")
    INFO["cerca_mercado"] = {"modulo_x": [-1.0, 1.0], "postes_x": [-1.0, 1.0], "alto": CE_H, "varas_z": list(CE_VARAS),
                             "empalme": "postes centrados en ±1: al repetir, el poste de la punta coincide con el del módulo siguiente"}

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"puesto_verduras": puesto_verduras, "puesto_pescado": puesto_pescado, "puesto_lena": puesto_lena,
          "puesto_panos": puesto_panos, "armazon_puesto_mercado": armazon_puesto_mercado, "cerca_mercado": cerca_mercado}
STALLS = ("puesto_verduras", "puesto_pescado", "puesto_lena", "puesto_panos")
KEEP = ("Nivel_",)
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y, aparte, cada nivel de lo que vende ("Nivel_<cosa>_<n>")."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        base = o.name.split(".")[0]
        key = base if base.startswith(KEEP) else name
        groups.setdefault(key, []).append(o)
    per = {}
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act(); p.name = key; p.data.name = key
        bpy.ops.object.shade_flat()
        per[key] = sum(len(f.vertices) - 2 for f in p.data.polygons)
        if p.name != key: print("AVISO: el nodo", key, "quedó como", p.name)
    TRIS[name] = per
    print("MERCADO", name, "triangulos", sum(per.values()), per)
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

def load(name, offset=(0, 0, 0), yaw=0.0):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    new = [o for o in set(bpy.context.scene.objects) - before]
    T = Matrix.Translation(Vector(offset)) @ Matrix.Rotation(yaw, 4, "Z")
    for o in new:
        if o.parent is None: o.matrix_world = T @ o.matrix_world
        if o.type == "MESH":      # Godot no dibuja la cara de atrás: las fotos tampoco (una cara al revés se ve hueca)
            for m in o.data.materials:
                if m: m.use_backface_culling = True
    bpy.context.view_layer.update()
    return new

def niveles(objs, k):
    """Muestra los niveles hasta `k` (0: vacío), acumulados como hace el juego."""
    for o in objs:
        base = o.name.split(".")[0]
        if not base.startswith("Nivel_"): continue
        vis = int(base.split("_")[2]) <= k
        o.hide_render = not vis; o.hide_set(not vis)
    bpy.context.view_layer.update()

def bbox(objs):
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH" or not o.visible_get(): continue
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, p)); hi = Vector(map(max, hi, p))
    return lo, hi

def shoot(path, objs, view, lens=50, res=(1000, 800), margin=0.8):
    sc = bpy.context.scene
    lo, hi = bbox(objs)
    c = (lo + hi) / 2
    rad = (hi - lo).length / 2
    cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    d = Vector(view).normalized()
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

def meshes_of(objs): return [o for o in objs if o.type == "MESH"]

VIEW_34 = (-0.62, -0.95, 0.72)   # de adelante a la izquierda y de arriba, como los paneles de la referencia

def render_all(shots, done):
    os.makedirs(shots, exist_ok=True)
    have = lambda n: os.path.exists(os.path.join(OUT, n + ".glb"))
    for n in done:
        if not have(n): continue
        reset(); stage(); objs = load(n)
        m = meshes_of(objs)
        niveles(objs, 3)
        shoot(os.path.join(shots, "%s_34.png" % n), m, VIEW_34)
        if n in STALLS:
            shoot(os.path.join(shots, "%s_lado.png" % n), m, (-1.0, -0.25, 0.3))   # de costado: el hastial, lo que asoma
            niveles(objs, 0)
            shoot(os.path.join(shots, "%s_vacio_34.png" % n), m, VIEW_34)
            # los cuatro estados lado a lado: vacío, poco, la mitad, lleno
            reset(); stage(); allm = []
            for k in range(4):
                o = load(n, offset=(k * 4.3, 0, 0)); niveles(o, k); allm += meshes_of(o)
            shoot(os.path.join(shots, "%s_niveles.png" % n), allm, (-0.25, -1.0, 0.62), lens=85, res=(1800, 560), margin=0.5)
    if have("cerca_mercado"):   # la cerca repetida: cuatro módulos en línea, uno estirado y la vuelta a 90°
        reset(); stage(); allm = []
        for k, x in enumerate((-3.0, -1.0, 1.0)): allm += meshes_of(load("cerca_mercado", offset=(x, 0, 0)))
        o = load("cerca_mercado", offset=(2.8, 0, 0))
        for ob in o: ob.scale.x *= 0.8
        allm += meshes_of(o)
        allm += meshes_of(load("cerca_mercado", offset=(3.6, 1.0, 0), yaw=math.pi / 2))
        bpy.context.view_layer.update()
        shoot(os.path.join(shots, "cerca_mercado_linea.png"), allm, (-0.45, -1.0, 0.55), res=(1400, 600), margin=0.7)
    stalls_ok = [n for n in PIECES if n != "cerca_mercado" and have(n)]
    if len(stalls_ok) == 5:
        reset(); stage(); allm = []
        for i, n in enumerate(stalls_ok[::-1]):
            o = load(n, offset=(-8.6 + i * 4.3, 0, 0)); niveles(o, 3); allm += meshes_of(o)
        if have("cerca_mercado"):
            for x in (-9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0):
                allm += meshes_of(load("cerca_mercado", offset=(x, 2.4, 0)))
        shoot(os.path.join(shots, "mercado_juntos.png"), allm, (-0.3, -1.0, 0.75), res=(1800, 640), margin=0.62)

def save_measures(shots):
    os.makedirs(shots, exist_ok=True)
    path = os.path.join(shots, "medidas.json")
    old = {}
    if os.path.exists(path):
        try: old = json.load(open(path))
        except Exception: old = {}
    for n, bb in SOLID.items():
        d = old.setdefault(n, {})
        d["solido_blender"] = [round(v, 3) for v in bb]
        d["solido_godot_xz"] = [round(bb[0], 3), round(-bb[3], 3), round(bb[2], 3), round(-bb[1], 3)]
        d["solido_medidas"] = [round(bb[2] - bb[0], 3), round(bb[3] - bb[1], 3)]
        if n in SOLID_FIX:
            f = SOLID_FIX[n]
            d["solido_fijo_blender"] = [round(v, 3) for v in f]
            d["solido_fijo_medidas"] = [round(f[2] - f[0], 3), round(f[3] - f[1], 3)]
        d["frente"] = "-Y de Blender = +Z de Godot (el mostrador mira para ahí)"
    for n, per in TRIS.items():
        d = old.setdefault(n, {})
        d["tris"] = sum(per.values()); d["tris_por_nodo"] = per
        d["niveles"] = sorted(k for k in per if k.startswith("Nivel_"))
    for n, d in INFO.items(): old.setdefault(n, {}).update(d)
    json.dump(old, open(path, "w"), indent=1, ensure_ascii=False)
    return path

ONLY = [a for a in argv[1:] if a in PIECES]
SHOTS = next((a.split("=", 1)[1] for a in argv[1:] if a.startswith("fotos=")), None) or \
        next((a for a in argv[1:] if a not in PIECES and a not in ("sin_fotos", "solo_fotos")), None) or "/tmp/salmar_mercado_render"
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); CUR["name"] = n; fn(); finalize(n)
    done.append(n)
if not RENDER_ONLY: print("MEDIDAS", save_measures(SHOTS))
if not NO_SHOTS: render_all(SHOTS, done)
