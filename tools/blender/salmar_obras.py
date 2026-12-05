# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · las obras (paso 9.2 de docs/ALDEANOS.md), según la referencia del usuario
#  (docs/referencias/fase9/obras_9.2.jpg, 3-dic)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_obras.py -- <carpeta_salida> [render] [pieza …]
#
#  - choza:          la primera casa de los náufragos: troncos apilados con las esquinas
#                    cruzadas, techo de paja, puerta de tablas, una ventanita y chimenea de
#                    piedra (el humo lo pone el juego). El frente (la puerta) mira a −Y (+Z en Godot)
#  - armazon_choza:  la choza a medio hacer (etapa b de la referencia): soleras, postes,
#                    vigas, cabios y una escalera apoyada
#  - deposito:       el Stockyard de Farthest Frontier: un corral de troncos apilados, sin
#                    techo, abierto en el medio del frente; las pilas las pone el juego adentro
#  - obra:           la obra marcada (etapa a): estacas con una soga y tablas sueltas
#  - lenador:        la cabaña del leñador (paso 9.3): troncos, techo de paja en hileras, un alero
#                    de paja abierto al costado con leña partida, el tocón de partir con el hacha
#                    clavada y un caballete; la pila de troncos la pone el juego a la derecha
#  - lenera:         la leñera (paso 11a, docs/referencias/fase11/lena_11a.jpg): un alero de paja
#                    en hileras con dos huecos llenos de leña partida, el tajo con un leño a medio
#                    partir adelante a la izquierda (Sites "tajo") y un caballete con un tronco; la
#                    pila de leña la pone el juego a la derecha
#  - recolectora:    la choza de la recolectora (paso 9.3): redonda, de varas tejidas, techo
#                    cónico de paja, canastas con bayas, hongos y hierbas y un secadero; la
#                    pila de bayas la pone el juego a la derecha
#  - granero:        el granero del barrio (paso 10c): de troncos como la choza, sobre pilotes de
#                    piedra con sombrero (para que no suban los ratones), piso de tablas, techo de
#                    paja, puerta con escalerita y sacos al costado; las pilas de comida las pone el
#                    juego adelante, en fila (Sites "granero")
#  - saladero:       el saladero (paso 11e, panel 5 de la referencia de la sal): galpón abierto de
#                    tablas con techo de paja, barriles y bolsas de sal adentro, la mesa adelante a
#                    la izquierda con pescados abiertos bajo sal gruesa (Sites "mesa") y el secadero
#                    en A al costado izquierdo con pescados colgados; la pila de pescado salado la
#                    pone el juego a la derecha
#  - granja:         la granja (la siembra, parte 3, docs/referencias/fase11/siembra_1_granja.jpg):
#                    casa de troncos con techo de paja en hileras, el alero abierto a la izquierda
#                    con la era (Sites "era") y las herramientas, el pajar atrás y el barril de
#                    lluvia; las pilas de la cosecha las pone el juego (Sites "granja")
#  Facetado, origen en la base, metros reales, como tools/blender/salmar_campamento.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import salmar_lena   # la leña partida (paso 11a): la comparte con salmar_campamento.py

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv

PALETTE = {
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24),
    "Mimbre": (0.68, 0.53, 0.32), "Mimbre_Osc": (0.46, 0.34, 0.19), "Baya": (0.72, 0.12, 0.13),
    "Hongo": (0.88, 0.80, 0.64), "Hongo_Sombrero": (0.62, 0.38, 0.22), "Hierba": (0.36, 0.52, 0.20),
    "Hierba_Seca": (0.56, 0.58, 0.28), "Tablilla": (0.55, 0.40, 0.24), "Lena_Corte": (0.86, 0.72, 0.50), "Lena_Cara": (0.76, 0.56, 0.33),
    "Ventana_Luz": (1.0, 0.62, 0.26),
    "Pez": (0.66, 0.70, 0.72), "Pez_Lomo": (0.28, 0.37, 0.44), "Red": (0.30, 0.26, 0.20), "Bote": (0.44, 0.30, 0.18),
    "Ladrillo": (0.62, 0.33, 0.24), "Ladrillo_Osc": (0.50, 0.26, 0.19), "Barro_Fondo": (0.66, 0.56, 0.42),
    "Salmuera": (0.15, 0.44, 0.45), "Salmuera_Clara": (0.47, 0.74, 0.68), "Sal": (0.95, 0.96, 0.94), "Sal_Sombra": (0.84, 0.88, 0.90),
    "Toldo_Rojo": (0.70, 0.20, 0.16), "Toldo_Crema": (0.93, 0.86, 0.70), "Nabo": (0.56, 0.26, 0.50), "Nabo_Blanco": (0.93, 0.88, 0.80),
    "Hoja": (0.30, 0.52, 0.18), "Queso": (0.95, 0.76, 0.28), "Queso_Corte": (0.98, 0.88, 0.52), "Pan": (0.78, 0.56, 0.30), "Manzana": (0.78, 0.18, 0.14),
    "Arpillera": (0.70, 0.58, 0.40), "Agua": (0.30, 0.58, 0.78), "Era": (0.60, 0.46, 0.30), "Pez_Salado": (0.90, 0.64, 0.50), "Pez_Piel": (0.52, 0.55, 0.56),
}
MATS = {}
GLOW = {"Ventana_Luz": 2.5}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.9
    if n in GLOW:   # la luz del fuego en la ventana (11a): la prende y la apaga el juego
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
        b.inputs["Emission Strength"].default_value = GLOW[n]
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

def cyl(r, depth, loc, mat, verts=7, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat))
    return o

def mesh_obj(name, verts, faces, mat):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def beam(a, b, r, mat, verts=6):
    """Un palo de `a` a `b` (puntos 3D)."""
    a = Vector(a); b = Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M(mat))
    return o

def log_x(x0, x1, y, z, r, rnd):
    """Un tronco a lo largo de X, con las caras cortadas claras."""
    mat = "Corteza" if rnd.random() < 0.6 else "Corteza_Osc"
    rr = r * rnd.uniform(0.93, 1.05)
    beam((x0, y, z), (x1, y, z), rr, mat, 7)
    for x in (x0 - 0.005, x1 + 0.005):
        beam((x - 0.01, y, z), (x + 0.01, y, z), rr * 0.9, "Tronco_Corte", 7)

def log_y(y0, y1, x, z, r, rnd):
    mat = "Corteza" if rnd.random() < 0.6 else "Corteza_Osc"
    rr = r * rnd.uniform(0.93, 1.05)
    beam((x, y0, z), (x, y1, z), rr, mat, 7)
    for y in (y0 - 0.005, y1 + 0.005):
        beam((x, y - 0.01, z), (x, y + 0.01, z), rr * 0.9, "Tronco_Corte", 7)

def log_walls(W, D, courses, r, rnd, front_gap=None, side_gap=None, over=0.24):
    """Paredes macizas de troncos apilados: en CADA hilada un tronco por pared; los de los
    costados (Y) van medio tronco más arriba que los de adelante y atrás (X), así se cruzan en
    las esquinas como en una cabaña de verdad. `front_gap(k)` → (x0, x1) del hueco del frente en
    la hilada k (o None); `side_gap(k)` igual para el costado derecho (+X), en Y. Devuelve el
    alto de arriba de la pared."""
    step = 2 * r - 0.02
    for k in range(courses):
        z = r + k * step
        for y, front in ((-D / 2, True), (D / 2, False)):
            gap = front_gap(k) if (front and front_gap) else None
            if gap:
                log_x(-W / 2 - over, gap[0], y, z, r, rnd)
                log_x(gap[1], W / 2 + over, y, z, r, rnd)
            else:
                log_x(-W / 2 - over, W / 2 + over, y, z, r, rnd)
        zs = z + step * 0.5
        for x, right in ((-W / 2, False), (W / 2, True)):
            gap = side_gap(k) if (right and side_gap) else None
            if gap:
                log_y(-D / 2 - over, gap[0], x, zs, r, rnd)
                log_y(gap[1], D / 2 + over, x, zs, r, rnd)
            else:
                log_y(-D / 2 - over, D / 2 + over, x, zs, r, rnd)
    return r + (courses - 1) * step + r + step * 0.5

# ── La choza ─────────────────────────────────────────────────────────────
def hut():
    rnd = random.Random(5)
    W, D, r = 4.2, 3.4, 0.14
    door = (-0.48, 0.48)
    top = log_walls(W, D, 8, r, rnd,
                    front_gap=lambda k: door if k < 6 else None,
                    side_gap=lambda k: (-0.38, 0.38) if k in (3, 4, 5) else None)
    # La puerta (tablas), su dintel y la ventanita con su postigo
    for i in range(3):
        box((0.3, 0.06, 1.55), (-0.3 + i * 0.3, -D / 2 + 0.06, 0.78), "Puerta" if i != 1 else "Madera_Osc")
    box((1.2, 0.2, 0.18), (0.0, -D / 2, 1.62), "Madera_Osc")
    box((0.05, 0.6, 0.55), (W / 2 + 0.02, 0.0, 1.15), "Hueco")
    # El fuego visto por la ventana (11a, panel 4 de la referencia): su propio nodo, "Luz", que el
    # juego muestra solo cuando la casa tiene leña
    box((0.03, 0.5, 0.45), (W / 2 + 0.05, 0.0, 1.15), "Ventana_Luz")
    act().name = "Luz"
    box((0.06, 0.32, 0.6), (W / 2 + 0.16, -0.5, 1.15), "Madera", rot=(0, 0, 0.6))
    # Los hastiales: troncos cada vez más cortos, adelante y atrás (como en la referencia)
    pitch = math.radians(40)
    step = 2 * r - 0.02
    j = 0
    while True:
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < 0.25: break
        for y in (-D / 2, D / 2):
            log_x(-half, half, y, top + h, r, rnd)
        j += 1
    # El techo de paja: en cada agua, hileras escalonadas de la cumbrera al alero (como tejas),
    # con el borde de abajo desparejo y más oscuro, y la cumbrera
    eave_out = 0.55
    over_y = D / 2 + 0.5
    ridge = top + (W / 2) * math.tan(pitch) + 0.12
    run = (W / 2 + eave_out) / math.cos(pitch)          # largo del agua, de la cumbrera al alero
    rows = 6
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows
            t1 = (k + 1.25) / rows
            mid = (t0 + t1) / 2
            x = sgn * mid * run * math.cos(pitch)
            z = ridge - mid * run * math.sin(pitch) + 0.06 * (k % 2)
            length = (t1 - t0) * run
            col = "Paja" if k % 2 == 0 else "Paja_Osc"
            box((length, 2 * over_y, 0.2), (x, 0, z), col, rot=(0, sgn * pitch, 0))
        for k in range(10):   # el borde del alero, cortado desparejo
            y = -over_y + (k + 0.5) * (2 * over_y / 10)
            xe = sgn * (W / 2 + eave_out - 0.05)
            ze = ridge - run * math.sin(pitch) + 0.02 + rnd.uniform(-0.04, 0.04)
            box((0.3, 2 * over_y / 10 + 0.02, 0.16), (xe, y, ze), "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.42, 2 * over_y + 0.1, 0.26), (0, 0, ridge + 0.1), "Paja_Lomo")
    # La chimenea de piedra, atrás a la derecha, que sale por el techo
    cx, cy = W / 2 - 0.75, D / 2 - 0.35
    for k in range(15):   # sale bien por encima de la paja
        sz = 0.52 if k < 10 else 0.44
        box((sz, sz, 0.3), (cx + rnd.uniform(-0.02, 0.02), cy, 0.15 + k * 0.3), "Piedra" if k % 2 else "Piedra_Osc", rot=(0, 0, rnd.uniform(-0.05, 0.05)))
    box((0.3, 0.3, 0.05), (cx, cy, 0.15 + 14 * 0.3 + 0.16), "Hueco")
    # Piedras de base en las esquinas
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((0.45, 0.45, 0.16), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))

# ── La choza a medio hacer (etapa b) ─────────────────────────────────────
def hut_frame():
    rnd = random.Random(9)
    W, D, H = 4.2, 3.4, 1.9
    pitch = math.radians(40)
    # Soleras en el suelo y dos hiladas de troncos ya puestas
    log_walls(W, D, 2, 0.14, rnd, front_gap=lambda k: (-0.48, 0.48))
    # Postes en las esquinas, al lado de la puerta y en el medio de los costados
    posts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2), (-0.55, -D / 2), (0.55, -D / 2), (-W / 2, 0), (W / 2, 0), (0, D / 2)]
    for (x, y) in posts:
        beam((x, y, 0.0), (x, y, H), 0.075, "Madera", 6)
    for (a, b) in [((-W / 2, -D / 2), (W / 2, -D / 2)), ((-W / 2, D / 2), (W / 2, D / 2)), ((-W / 2, -D / 2), (-W / 2, D / 2)), ((W / 2, -D / 2), (W / 2, D / 2))]:
        beam((a[0], a[1], H), (b[0], b[1], H), 0.08, "Madera_Osc", 6)
    # Cabios en A y la cumbrera
    ridge = H + (W / 2) * math.tan(pitch)
    for k in range(5):
        y = -D / 2 + k * D / 4
        beam((-W / 2 - 0.2, y, H - 0.15), (0, y, ridge), 0.06, "Madera", 6)
        beam((W / 2 + 0.2, y, H - 0.15), (0, y, ridge), 0.06, "Madera", 6)
    beam((0, -D / 2 - 0.25, ridge), (0, D / 2 + 0.25, ridge), 0.07, "Madera_Osc", 6)
    # Dos travesaños en un agua (empiezan a poner la paja)
    for k in range(2):
        z = H + 0.35 + k * 0.45
        x = (z - H) / math.tan(pitch)
        beam((W / 2 - x, -D / 2 - 0.2, z), (W / 2 - x, D / 2 + 0.2, z), 0.04, "Madera", 5)
    # La escalera apoyada en el frente, a la derecha
    lx = 1.25
    for dx in (-0.22, 0.22):
        beam((lx + dx, -D / 2 - 0.85, 0.0), (lx + dx, -D / 2 - 0.08, H + 0.25), 0.035, "Madera_Osc", 5)
    for k in range(6):
        t = (k + 0.7) / 7.0
        y = -D / 2 - 0.85 + 0.77 * t
        z = (H + 0.25) * t
        beam((lx - 0.22, y, z), (lx + 0.22, y, z), 0.025, "Madera", 5)

# ── El depósito ──────────────────────────────────────────────────────────
def storage_yard():
    """Un corral de troncos apilados (tres de alto), sin techo, abierto en el medio del frente
    (−Y acá, +Z en Godot). 5,4 × 4,2 m, como en Sites.BUILDINGS."""
    rnd = random.Random(3)
    log_walls(5.4, 4.2, 4, 0.13, rnd, front_gap=lambda k: (-1.05, 1.05))
    for (x, y) in ((-2.7, -2.1), (2.7, -2.1), (2.7, 2.1), (-2.7, 2.1)):
        box((0.42, 0.42, 0.12), (x, y, 0.04), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))

# ── La obra marcada (etapa a) ────────────────────────────────────────────
def site_marker():
    W, D = 5.4, 4.2
    pts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2)]
    for (x, y) in pts:
        box((0.08, 0.08, 0.6), (x, y, 0.3), "Madera", rot=(0.05, -0.04, 0.3))
    for i in range(4):   # la soga, que cuelga un poco entre estaca y estaca
        a, b = pts[i], pts[(i + 1) % 4]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.38)
        beam((a[0], a[1], 0.52), mid, 0.013, "Soga", 4)
        beam(mid, (b[0], b[1], 0.52), 0.013, "Soga", 4)
    for k in range(3):
        box((1.6, 0.22, 0.05), (-0.8 + k * 0.35, -0.6 + k * 0.28, 0.03 + k * 0.05), "Madera" if k % 2 else "Madera_Osc", rot=(0, 0, 0.15 * k))

# ── La cabaña del leñador (paso 9.3) ─────────────────────────────────────
def woodcutter():
    rnd = random.Random(11)
    W, D, r = 3.0, 2.5, 0.13
    door = (-0.42, 0.42)
    top = log_walls(W, D, 6, r, rnd, front_gap=lambda k: door if k < 5 else None)
    for i in range(3):
        box((0.27, 0.06, 1.25), (-0.27 + i * 0.27, -D / 2 + 0.06, 0.63), "Puerta" if i != 1 else "Madera_Osc")
    box((1.05, 0.2, 0.16), (0.0, -D / 2, 1.32), "Madera_Osc")
    pitch = math.radians(35)
    step = 2 * r - 0.02
    j = 0
    while True:   # los hastiales de troncos
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < 0.22: break
        for y in (-D / 2, D / 2):
            log_x(-half, half, y, top + h, r, rnd)
        j += 1
    # Techo de paja en hileras escalonadas, como la referencia del usuario (fase9/puestos_9.3.jpg):
    # cada hilera partida en manojos apenas desparejos, el borde del alero cortado y la cumbrera
    eave_out = 0.42
    over_y = D / 2 + 0.38
    ridge = top + (W / 2) * math.tan(pitch) + 0.12
    run = (W / 2 + eave_out) / math.cos(pitch)
    rows = 5
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows
            t1 = (k + 1.3) / rows
            mid = (t0 + t1) / 2
            x = sgn * mid * run * math.cos(pitch)
            z = ridge - mid * run * math.sin(pitch) + 0.05 * (k % 2)
            length = (t1 - t0) * run
            n = 6
            for b in range(n):
                y = -over_y + (b + 0.5) * (2 * over_y / n)
                col = "Paja" if k % 2 == 0 else "Paja_Osc"   # por hilera, como la choza (por manojo quedaba a cuadros)
                box((length, 2 * over_y / n + 0.04, 0.17), (x, y, z + rnd.uniform(-0.02, 0.02)), col, rot=(0, sgn * pitch, rnd.uniform(-0.02, 0.02)))
        for k in range(9):   # el borde del alero, desparejo y más oscuro
            y = -over_y + (k + 0.5) * (2 * over_y / 9)
            xe = sgn * (W / 2 + eave_out - 0.05)
            ze = ridge - run * math.sin(pitch) + 0.03 + rnd.uniform(-0.03, 0.03)
            box((0.26, 2 * over_y / 9 + 0.02, 0.14), (xe, y, ze), "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.36, 2 * over_y + 0.08, 0.22), (0, 0, ridge + 0.1), "Paja_Lomo")
    # El alero abierto a la izquierda (−X): dos postes, una tabla y el techo inclinado, con leña
    lx = -W / 2 - 1.45
    for y in (-D / 2 + 0.15, D / 2 - 0.15):
        beam((lx, y, 0.0), (lx, y, 1.55), 0.07, "Corteza", 6)
    beam((lx, -D / 2 - 0.05, 1.55), (lx, D / 2 + 0.05, 1.55), 0.07, "Madera_Osc", 6)
    lean = math.atan2(top - 0.15 - 1.55, 1.45)
    for b in range(6):
        y = -D / 2 - 0.1 + (b + 0.5) * ((D + 0.2) / 6)
        box((1.8, (D + 0.2) / 6 + 0.03, 0.14), (-W / 2 - 0.72, y, (top - 0.1 + 1.6) / 2 + 0.04), "Paja" if b % 2 else "Paja_Osc", rot=(0, lean, 0))
    for b in range(7):   # el borde del alero del costado
        y = -D / 2 - 0.1 + (b + 0.5) * ((D + 0.2) / 7)
        box((0.22, (D + 0.2) / 7 + 0.02, 0.12), (lx - 0.18, y, 1.58), "Paja_Lomo", rot=(0, lean, 0))
    for row in range(3):   # leña partida apilada bajo el alero
        for k in range(5):
            y = -D / 2 + 0.35 + k * 0.42
            cyl(0.1, 0.55, (lx + 0.65, y, 0.1 + row * 0.19), "Corteza" if (k + row) % 2 else "Corteza_Osc", verts=6, rot=(0, math.pi / 2, 0))
            cyl(0.085, 0.02, (lx + 0.65 + 0.28, y, 0.1 + row * 0.19), "Tronco_Corte", verts=6, rot=(0, math.pi / 2, 0))
    # El tocón de partir con el hacha clavada, adelante a la izquierda
    bx, by = -1.05, -D / 2 - 1.05
    cyl(0.3, 0.45, (bx, by, 0.22), "Corteza_Osc", verts=9)
    cyl(0.27, 0.03, (bx, by, 0.46), "Tronco_Corte", verts=9)
    beam((bx + 0.05, by, 0.47), (bx + 0.42, by - 0.15, 1.05), 0.03, "Madera", 5)
    box((0.06, 0.2, 0.16), (bx + 0.04, by + 0.02, 0.52), "Hierro", rot=(0.2, 0.3, -0.5))
    for k in range(3):   # astillas y leña partida al lado
        box((0.32, 0.08, 0.07), (bx + 0.45 + k * 0.1, by + 0.25 - k * 0.12, 0.04), "Tronco_Corte", rot=(0, 0, rnd.uniform(0, 3)))
    # El caballete con un tronco, adelante a la derecha
    sx, sy = 1.15, -D / 2 - 1.15
    for dx in (-0.45, 0.45):
        beam((sx + dx - 0.2, sy - 0.18, 0.0), (sx + dx + 0.12, sy + 0.1, 0.7), 0.035, "Madera_Osc", 5)
        beam((sx + dx + 0.2, sy - 0.18, 0.0), (sx + dx - 0.12, sy + 0.1, 0.7), 0.035, "Madera_Osc", 5)
    log_x(sx - 0.7, sx + 0.7, sy, 0.78, 0.12, rnd)
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((0.4, 0.4, 0.14), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))

# ── La choza de la recolectora (paso 9.3) ────────────────────────────────
def forager():
    rnd = random.Random(17)
    R, H = 1.3, 1.45
    n = 18
    door_a = -math.pi / 2   # el frente: −Y
    def in_door(a):
        return abs(math.atan2(math.sin(a - door_a), math.cos(a - door_a))) < 0.36
    # La pared de varas tejidas: estacas, varas que se cruzan adentro y afuera, y el relleno
    cyl(R - 0.06, H, (0, 0, H / 2), "Mimbre_Osc", verts=n)
    for i in range(n):
        a = i * math.tau / n
        beam((math.cos(a) * R, math.sin(a) * R, 0.0), (math.cos(a) * R, math.sin(a) * R, H + 0.08), 0.035, "Madera_Osc", 5)
    for band in range(7):
        z = 0.14 + band * 0.19
        for i in range(n):
            a0 = i * math.tau / n
            a1 = (i + 1) * math.tau / n
            if in_door((a0 + a1) / 2) and band < 5: continue
            rr = R + (0.03 if (i + band) % 2 else -0.0)
            beam((math.cos(a0) * rr, math.sin(a0) * rr, z), (math.cos(a1) * rr, math.sin(a1) * rr, z + 0.02), 0.03, "Mimbre", 5)
    # La puerta: el hueco oscuro y una cortina de cuero a medio correr
    box((0.62, 0.08, 1.05), (0.0, -R - 0.01, 0.53), "Hueco")
    box((0.22, 0.05, 1.0), (0.24, -R - 0.05, 0.55), "Corteza", rot=(0, 0, 0.1))
    # El techo cónico de paja, en pisos, con el borde desparejo y un remate atado
    floors = [(R + 0.62, 0.95, H + 0.02, 0.62, "Paja"), (1.05, 0.55, H + 0.55, 0.5, "Paja_Osc"), (0.65, 0.12, H + 0.98, 0.55, "Paja")]
    for (r1, r2, z, d, mat) in floors:
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=r1, radius2=r2, depth=d, location=(0, 0, z + d / 2))
        o = act(); o.data.materials.append(M(mat)); o.rotation_euler.z = rnd.uniform(0, 1)
    for k in range(14):   # el borde del alero, cortado desparejo
        a = k * math.tau / 14 + 0.1
        box((0.42, 0.2, 0.12), (math.cos(a) * (R + 0.5), math.sin(a) * (R + 0.5), H + 0.06 + rnd.uniform(-0.03, 0.03)), "Paja_Lomo", rot=(0, 0.35, a + math.pi / 2))
    cyl(0.12, 0.3, (0, 0, H + 1.6), "Paja_Lomo", verts=7)
    beam((0, 0, H + 1.55), (0.05, 0.02, H + 1.95), 0.025, "Madera_Osc", 5)
    # Canastas al lado de la puerta: bayas, hongos y hierbas
    def basket(x, y, what):
        cyl(0.24, 0.26, (x, y, 0.13), "Mimbre", verts=10)
        cyl(0.25, 0.04, (x, y, 0.27), "Mimbre_Osc", verts=10)
        for k in range(9):
            a = k * 2.4
            rr = 0.06 + 0.11 * ((k * 37) % 10) / 10
            px, py = x + math.cos(a) * rr, y + math.sin(a) * rr
            if what == "bayas":
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.055, location=(px, py, 0.29))
                act().data.materials.append(M("Baya"))
            elif what == "hongos":
                cyl(0.02, 0.06, (px, py, 0.29), "Hongo", verts=5)
                bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.07, radius2=0.01, depth=0.05, location=(px, py, 0.33))
                act().data.materials.append(M("Hongo_Sombrero"))
            else:
                box((0.06, 0.03, 0.14), (px, py, 0.32), "Hierba" if k % 2 else "Hierba_Seca", rot=(0.3, 0.2, a))
    basket(-0.75, -R - 0.55, "bayas")
    basket(-1.25, -R - 0.2, "hongos")
    basket(0.7, -R - 0.6, "hierbas")
    # El secadero a la izquierda: dos postes, el travesaño y los atados de hierbas colgando
    for y in (-0.7, 0.7):
        beam((-R - 0.85, y, 0.0), (-R - 0.85, y, 1.35), 0.04, "Madera_Osc", 5)
    beam((-R - 0.85, -0.78, 1.3), (-R - 0.85, 0.78, 1.3), 0.035, "Madera", 5)
    for k in range(5):
        y = -0.55 + k * 0.27
        beam((-R - 0.85, y, 1.3), (-R - 0.85, y, 1.12), 0.008, "Soga", 4)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.08, radius2=0.03, depth=0.3, location=(-R - 0.85, y, 0.97), rotation=(math.pi, 0, 0))
        act().data.materials.append(M(("Hierba", "Baya", "Hierba_Seca")[k % 3]))   # hierbas y flores secándose
    for k in range(6):   # piedras alrededor de la base
        a = k * math.tau / 6 + 0.3
        if in_door(a): continue
        box((0.3, 0.25, 0.12), (math.cos(a) * (R + 0.05), math.sin(a) * (R + 0.05), 0.04), "Piedra_Osc", rot=(0, 0, a))

# ── La leñera (paso 11a) ─────────────────────────────────────────────────
def firewood_shed():
    """La leñera según el panel 1 de docs/referencias/fase11/lena_11a.jpg: un alero de paja en
    hileras que cae hacia adelante, con dos huecos llenos de leña partida (las puntas a la vista)
    contra una pared de troncos; adelante a la izquierda el tajo con un leño a medio partir y
    astillas; a la derecha el caballete con su tronco. La pila de leña la pone el juego a la
    derecha (Sites "pilas") y el que parte se para junto al tajo (Sites "tajo")."""
    rnd = random.Random(23)
    W, D = 3.0, 1.5
    zf, zb = 2.25, 1.85                       # alto adelante, bajo atrás: la lluvia cae detrás y el frente queda a la vista
    # La pared de atrás, de troncos, y los postes
    k = 0
    while 0.13 + k * 0.24 < zb - 0.05:
        log_x(-W / 2 - 0.12, W / 2 + 0.12, D / 2 + 0.06, 0.13 + k * 0.24, 0.12, rnd)
        k += 1
    for x in (-W / 2, 0.0, W / 2):
        beam((x, -D / 2, 0.0), (x, -D / 2, zf), 0.075, "Corteza", 6)
        beam((x, D / 2 - 0.08, 0.0), (x, D / 2 - 0.08, zb), 0.075, "Corteza", 6)
    for y, z in ((-D / 2, zf), (D / 2 - 0.08, zb)):
        beam((-W / 2 - 0.12, y, z), (W / 2 + 0.12, y, z), 0.065, "Madera_Osc", 6)
    for x in (-W / 2, W / 2):   # los largueros de los costados, que sostienen el techo
        beam((x, -D / 2 - 0.1, zf), (x, D / 2, zb), 0.06, "Madera_Osc", 6)
    # La leña estibada en los dos huecos, sobre dos travesaños, hasta casi el techo de atrás
    for x0, x1 in ((-W / 2 + 0.09, -0.09), (0.09, W / 2 - 0.09)):
        for y in (-D / 2 + 0.3, D / 2 - 0.35):
            box((x1 - x0, 0.1, 0.08), ((x0 + x1) / 2, y, 0.04), "Madera_Osc")
        salmar_lena.stack(M, rnd, x0, x1, -D / 2 + 0.06, D / 2 - 0.16, 0.08, zb - 0.12, r=0.105)
    # El techo de paja en hileras, de adelante (alto) hacia atrás (bajo); cada hilera de manojos
    # del mismo tono, con un fleco más oscuro abajo (así se lee paja y no tablas)
    yf, yb = -D / 2 - 0.35, D / 2 + 0.3
    zrf, zrb = zf + 0.14, zb - 0.02
    run = math.hypot(yb - yf, zrf - zrb)
    tilt = -math.atan2(zrf - zrb, yb - yf)          # baja hacia +Y (atrás)
    rows, bundles = 6, 13
    over_x = W / 2 + 0.3
    for kk in range(rows):
        t0 = kk / rows
        t1 = (kk + 1.35) / rows
        mid = (t0 + t1) / 2
        y = yf + (yb - yf) * mid
        z = zrf + (zrb - zrf) * mid + 0.045 * (kk % 2)
        col = "Paja" if kk % 2 == 0 else "Paja_Osc"
        for b in range(bundles):
            x = -over_x + (b + 0.5) * (2 * over_x / bundles)
            box((2 * over_x / bundles + 0.03, (t1 - t0) * run, 0.16), (x, y, z + rnd.uniform(-0.025, 0.025)), col, rot=(tilt, rnd.uniform(-0.03, 0.03), rnd.uniform(-0.02, 0.02)))
        ye = yf + (yb - yf) * t1 - 0.03                # el fleco del borde de abajo de la hilera
        ze = zrf + (zrb - zrf) * t1 + 0.045 * (kk % 2) + 0.07
        if kk < rows - 1:
            for b in range(bundles + 3):
                x = -over_x + (b + 0.5) * (2 * over_x / (bundles + 3))
                box((2 * over_x / (bundles + 3) + 0.01, 0.12, 0.06), (x, ye, ze + rnd.uniform(-0.02, 0.02)), "Paja_Lomo", rot=(tilt, 0, rnd.uniform(-0.05, 0.05)))
    for b in range(15):   # el borde del alero de adelante, cortado desparejo y más oscuro
        x = -over_x + (b + 0.5) * (2 * over_x / 15)
        box((2 * over_x / 15 + 0.02, 0.24, 0.17), (x, yf - 0.02, zrf + rnd.uniform(-0.03, 0.03)), "Paja_Lomo", rot=(tilt, 0, rnd.uniform(-0.04, 0.04)))
    for sgn in (-1, 1):   # los cantos de los costados, gruesos
        box((0.2, run + 0.1, 0.2), (sgn * (over_x - 0.05), (yf + yb) / 2, (zrf + zrb) / 2 + 0.03), "Paja_Lomo", rot=(tilt, 0, 0))
    # El tajo (adelante a la izquierda: Sites "tajo" = (-0.6, 0, 1.9) → −Y acá) con un leño a medio
    # partir parado encima: las dos mitades abiertas, como en la referencia
    bx, by = -0.6, -1.9
    cyl(0.32, 0.5, (bx, by, 0.25), "Corteza_Osc", verts=9)
    cyl(0.29, 0.03, (bx, by, 0.51), "Tronco_Corte", verts=9)
    for sgn in (-1, 1):   # medio tronco a cada lado, parado, la cara partida hacia adentro y abiertos en V
        # acostado a lo largo de Y con la corteza del lado de afuera (roll ±π/2), se lo para
        # girándolo 90° sobre X y se lo inclina hacia afuera sobre Y
        o = salmar_lena.wedge(M, (0.0, 0.0, 0.0), 0.0, 0.42, 0.15, (math.pi / 2 if sgn < 0 else -math.pi / 2), rnd, ang=math.pi)
        o.rotation_euler = (math.pi / 2, sgn * 0.3, 0.0)
        o.location = (bx + sgn * 0.12, by, 0.53 + 0.2)
    for kk in range(9):   # astillas desparramadas alrededor del tajo
        a = kk * 0.8 + rnd.uniform(-0.2, 0.2)
        d = rnd.uniform(0.45, 0.8)
        box((rnd.uniform(0.12, 0.24), 0.05, 0.04), (bx + math.cos(a) * d, by + math.sin(a) * d, 0.025), "Lena_Corte", rot=(0, 0, a * 1.7))
    # El caballete con un tronco esperando, adelante a la derecha
    sx, sy = 0.95, -1.6
    for dx in (-0.4, 0.4):
        beam((sx + dx - 0.18, sy - 0.16, 0.0), (sx + dx + 0.1, sy + 0.1, 0.65), 0.035, "Madera_Osc", 5)
        beam((sx + dx + 0.18, sy - 0.16, 0.0), (sx + dx - 0.1, sy + 0.1, 0.65), 0.035, "Madera_Osc", 5)
    log_x(sx - 0.65, sx + 0.65, sy, 0.72, 0.12, rnd)
    # Un tocón atrás a la izquierda, donde nadie pasa
    cyl(0.24, 0.3, (-W / 2 - 0.35, D / 2 + 0.45, 0.15), "Corteza_Osc", verts=8)
    cyl(0.21, 0.03, (-W / 2 - 0.35, D / 2 + 0.45, 0.31), "Tronco_Corte", verts=8)

def fish(loc, yaw, k=1.0, hang=False):
    """Un pez facetado: el cuerpo plateado con el lomo oscuro y la cola (11b)."""
    x, y, z = loc
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.1 * k, location=(x, y, z))
    o = act(); o.scale = (2.2, 0.55, 0.75) if not hang else (0.75, 0.55, 2.2); o.rotation_euler = (0, 0, yaw)
    o.data.materials.append(M("Pez"))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=0.06 * k, location=(x, y, z + (0.05 * k if not hang else 0.0)))
    o2 = act(); o2.scale = (2.6, 0.5, 0.5) if not hang else (0.6, 0.5, 2.6); o2.rotation_euler = (0, 0, yaw)
    o2.data.materials.append(M("Pez_Lomo"))
    if hang:
        box((0.04, 0.12 * k, 0.1 * k), (x, y, z - 0.26 * k), "Pez_Lomo", rot=(0, 0, yaw))
    else:
        d = (math.cos(yaw) * 0.24 * k, math.sin(yaw) * 0.24 * k)
        box((0.08 * k, 0.03, 0.14 * k), (x - d[0], y - d[1], z), "Pez_Lomo", rot=(0, 0, yaw))

def fisher_hut():
    """La choza del pescador (paso 11b, según docs/referencias/prompt_11b_pesca.md hasta que llegue
    la imagen): troncos, techo de paja en hileras, un secadero con pescados colgados a la
    izquierda, la red tendida entre dos palos atrás, un barril y una canasta con pescado en la
    puerta y un bote chico dado vuelta. La pila de pescado la pone el juego a la derecha."""
    rnd = random.Random(31)
    W, D, r = 3.0, 2.6, 0.13
    door = (-0.42, 0.42)
    top = log_walls(W, D, 6, r, rnd, front_gap=lambda k: door if k < 5 else None)
    for i in range(3):
        box((0.27, 0.06, 1.25), (-0.27 + i * 0.27, -D / 2 + 0.06, 0.63), "Puerta" if i != 1 else "Madera_Osc")
    box((1.05, 0.2, 0.16), (0.0, -D / 2, 1.32), "Madera_Osc")
    pitch = math.radians(38)
    step = 2 * r - 0.02
    j = 0
    while True:   # los hastiales de troncos
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < 0.22: break
        for y in (-D / 2, D / 2):
            log_x(-half, half, y, top + h, r, rnd)
        j += 1
    eave_out = 0.42
    over_y = D / 2 + 0.38
    ridge = top + (W / 2) * math.tan(pitch) + 0.12
    run = (W / 2 + eave_out) / math.cos(pitch)
    rows = 5
    for sgn in (-1, 1):   # el techo de paja en hileras, como la cabaña del leñador
        for k in range(rows):
            t0 = k / rows
            t1 = (k + 1.3) / rows
            mid = (t0 + t1) / 2
            x = sgn * mid * run * math.cos(pitch)
            z = ridge - mid * run * math.sin(pitch) + 0.05 * (k % 2)
            length = (t1 - t0) * run
            for b in range(10):
                y = -over_y + (b + 0.5) * (2 * over_y / 10)
                box((length, 2 * over_y / 10 + 0.03, 0.17), (x, y, z + rnd.uniform(-0.025, 0.025)), "Paja" if k % 2 == 0 else "Paja_Osc", rot=(0, sgn * pitch, rnd.uniform(-0.03, 0.03)))
            if k < rows - 1:   # el fleco de la hilera, más oscuro (así se lee paja y no tejas)
                xf = sgn * t1 * run * math.cos(pitch)
                zf = ridge - t1 * run * math.sin(pitch) + 0.05 * (k % 2) + 0.07
                for b in range(13):
                    y = -over_y + (b + 0.5) * (2 * over_y / 13)
                    box((0.1, 2 * over_y / 13 + 0.01, 0.06), (xf, y, zf + rnd.uniform(-0.02, 0.02)), "Paja_Lomo", rot=(0, sgn * pitch, rnd.uniform(-0.05, 0.05)))
        for k in range(9):
            y = -over_y + (k + 0.5) * (2 * over_y / 9)
            xe = sgn * (W / 2 + eave_out - 0.05)
            ze = ridge - run * math.sin(pitch) + 0.03 + rnd.uniform(-0.03, 0.03)
            box((0.26, 2 * over_y / 9 + 0.02, 0.14), (xe, y, ze), "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.36, 2 * over_y + 0.08, 0.22), (0, 0, ridge + 0.1), "Paja_Lomo")
    # El secadero, a la izquierda: dos caballetes y un palo con pescados colgados
    sx = -W / 2 - 1.0
    for y in (-0.9, 0.9):
        beam((sx - 0.25, y, 0.0), (sx, y, 1.55), 0.035, "Madera_Osc", 5)
        beam((sx + 0.25, y, 0.0), (sx, y, 1.55), 0.035, "Madera_Osc", 5)
    beam((sx, -1.05, 1.52), (sx, 1.05, 1.52), 0.035, "Madera", 5)
    for k in range(6):
        y = -0.75 + k * 0.3
        beam((sx, y, 1.52), (sx, y, 1.38), 0.008, "Soga", 4)
        fish((sx, y, 1.15), math.pi / 2, k=0.8, hang=True)
    # La red colgada en diagonal desde un palo hasta la esquina de la choza (como la referencia):
    # una malla de hilos cruzados que cae con una curva
    px, py = W / 2 + 1.1, -0.2
    beam((px, py, 0.0), (px, py, 1.9), 0.045, "Madera_Osc", 5)
    top_a, top_b = Vector((px, py, 1.85)), Vector((W / 2 + 0.05, D / 2 - 0.1, 1.55))
    for k in range(7):   # los hilos a lo largo, colgando
        f = k / 6.0
        a = top_a.lerp(top_b, f)
        sag = 0.9 + 0.35 * math.sin(f * math.pi)
        beam((a.x, a.y, a.z), (a.x + 0.12, a.y + 0.05, a.z - sag), 0.009, "Red", 4)
    for j in range(5):   # los hilos cruzados
        h = 0.18 + j * 0.18
        pts = []
        for k in range(7):
            f = k / 6.0
            a = top_a.lerp(top_b, f)
            sag = 0.9 + 0.35 * math.sin(f * math.pi)
            t = h / 1.0
            pts.append((a.x + 0.12 * t, a.y + 0.05 * t, a.z - sag * min(t, 1.0)))
        for k in range(6):
            beam(pts[k], pts[k + 1], 0.008, "Red", 4)
    for k in range(3):   # los corchos de la red
        a = top_a.lerp(top_b, (k + 0.5) / 3.0)
        cyl(0.05, 0.08, (a.x, a.y, a.z - 0.02), "Tablilla", verts=6)
    # Tres barriles juntos y la canasta con pescado, en la puerta (como la referencia)
    for bx_, by_ in ((0.85, -D / 2 - 0.45), (1.42, -D / 2 - 0.35), (1.12, -D / 2 - 0.95)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.27, depth=0.62, location=(bx_, by_, 0.31))
        act().data.materials.append(M("Madera"))
        for zz in (0.12, 0.5):
            cyl(0.285, 0.05, (bx_, by_, zz), "Hierro", verts=10)
        cyl(0.25, 0.03, (bx_, by_, 0.62), "Madera_Osc", verts=10)
    cyl(0.3, 0.26, (-0.95, -D / 2 - 0.5, 0.13), "Mimbre", verts=10)
    for k in range(4):
        fish((-0.95 + (k % 2 - 0.5) * 0.18, -D / 2 - 0.5 + (k // 2 - 0.5) * 0.14, 0.27 + 0.03 * k), rnd.uniform(0, 3), k=0.8)
    # El bote de remos, derecho en la arena (como la referencia): el casco abierto, la borda, dos
    # bancos y los dos remos adentro
    bx, by = W / 2 + 0.95, D / 2 + 0.4
    L, Wb, Hb = 2.3, 0.86, 0.4
    secs, arc = 9, 8
    verts, faces = [], []
    for i in range(secs):
        t = i / (secs - 1) * 2.0 - 1.0
        taper = 1.0 - abs(t) ** 2.4 * 0.88
        for j in range(arc + 1):
            a = math.pi + math.pi * j / arc   # el arco de abajo: el casco con la boca para arriba
            verts.append((t * L / 2, math.cos(a) * Wb / 2 * taper, Hb + math.sin(a) * Hb * (0.45 + 0.55 * taper)))
    for i in range(secs - 1):
        for j in range(arc):
            a0 = i * (arc + 1) + j
            faces.append((a0, a0 + arc + 1, a0 + arc + 2, a0 + 1))
    hull = mesh_obj("Bote", verts, faces, "Bote")
    hull.location = (bx, by, 0.02)
    hull.rotation_euler = (0, 0, 0.12)
    rot = (0, 0, 0.12)
    c, s_ = math.cos(0.12), math.sin(0.12)
    def local(x, y, z): return (bx + x * c - y * s_, by + x * s_ + y * c, z)
    for sgn in (-1, 1):   # la borda
        box((L * 0.86, 0.05, 0.06), local(0, sgn * Wb * 0.47, Hb + 0.03), "Madera_Osc", rot=rot)
    for x in (-0.35, 0.4):   # los bancos
        box((0.18, Wb * 0.82, 0.04), local(x, 0, Hb - 0.08), "Madera", rot=rot)
    for sgn in (-1, 1):   # los remos, cruzados adentro
        beam(local(-0.9, sgn * 0.12, Hb - 0.02), local(0.9, -sgn * 0.12, Hb + 0.06), 0.025, "Madera", 5)
        box((0.32, 0.12, 0.02), local(0.9 + 0.16, -sgn * 0.14, Hb + 0.07), "Madera", rot=(0, 0, 0.12 - sgn * 0.13))

def pier():
    """El muelle del pescador (paso 11b, la referencia del usuario): tablas sobre pilotes largos.
    El juego lo pone en el lugar de pesca más cerca de la choza, con el origen en la orilla (la
    punta de tierra, arriba de la cubierta) y avanzando hacia el agua por −Y (+Z en Godot); los
    pilotes bajan 2,6 m: llegan al fondo aunque la orilla sea alta."""
    rnd = random.Random(47)
    Lp, Wp = 3.6, 1.15
    for k in range(13):   # las tablas, apenas desparejas
        y = -0.15 - k * (Lp / 13)
        box((Wp + rnd.uniform(-0.05, 0.05), Lp / 13 - 0.02, 0.07), (rnd.uniform(-0.03, 0.03), y, -0.035), "Madera" if k % 3 else "Madera_Osc", rot=(0, 0, rnd.uniform(-0.03, 0.03)))
    for sgn in (-1, 1):   # las vigas de abajo
        box((0.1, Lp, 0.12), (sgn * (Wp / 2 - 0.12), -Lp / 2 - 0.1, -0.13), "Madera_Osc")
    for y in (-0.3, -1.5, -2.7, -Lp + 0.05):   # los pilotes, de a pares
        for sgn in (-1, 1):
            beam((sgn * (Wp / 2 - 0.02), y, 0.22), (sgn * (Wp / 2 - 0.02), y, -2.6), 0.07, "Corteza", 6)

# ── El granero (10c, docs/referencias/fase10/pozo_granero_10c.jpg, paneles 4 y 5) ──
def staddles(W, D, rnd):
    """Los pilotes de piedra del granero: un bloque redondo y su tapa un poco más ancha."""
    for x in (-W / 2 + 0.2, 0.0, W / 2 - 0.2):
        for y in (-D / 2 + 0.2, D / 2 - 0.2):
            cyl(0.2, 0.44, (x, y, 0.22), "Piedra_Osc" if rnd.random() < 0.5 else "Piedra", verts=8, rot=(0, 0, rnd.uniform(0, 1)))
            cyl(0.25, 0.1, (x, y, 0.48), "Piedra", verts=8, rot=(0, 0, rnd.uniform(0, 1)))

def plank_floor(W, D, lift):
    for i in range(9):
        y = -D / 2 - 0.1 + (i + 0.5) * ((D + 0.2) / 9)
        box((W + 0.3, (D + 0.2) / 9 - 0.015, 0.08), (0.0, y, lift - 0.06), "Tablilla" if i % 2 else "Madera")

def ladder(foot, top, width, rungs):
    """Una escalera de mano: dos largueros y sus peldaños, de `foot` a `top` (puntos en el suelo y arriba)."""
    fx, fy, fz = foot; tx, ty, tz = top
    for dx in (-width / 2, width / 2):
        beam((fx + dx, fy, fz), (tx + dx, ty, tz), 0.04, "Madera_Osc", 6)
    for k in range(1, rungs + 1):
        t = k / (rungs + 1)
        y = fy + (ty - fy) * t; z = fz + (tz - fz) * t
        beam((fx - width / 2, y, z), (fx + width / 2, y, z), 0.03, "Madera", 6)

def granary():
    rnd = random.Random(21)
    W, D, r = 3.2, 2.6, 0.12
    lift = 0.62   # el piso, arriba de los pilotes (para que no suban los ratones)
    staddles(W, D, rnd)
    plank_floor(W, D, lift)
    # Las paredes de troncos, arriba del piso (log_walls arma desde el suelo: se suben después)
    before = set(bpy.context.scene.objects)
    door = (-0.36, 0.36)
    top = log_walls(W, D, 6, r, rnd, front_gap=lambda k: door if k < 5 else None, over=0.2)
    pitch = math.radians(40)
    step = 2 * r - 0.02
    j = 0
    while True:   # los hastiales, como los de la choza
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < 0.22: break
        for y in (-D / 2, D / 2): log_x(-half, half, y, top + h, r, rnd)
        j += 1
    for o in set(bpy.context.scene.objects) - before: o.location.z += lift
    top += lift
    gable_roof(0.0, 0.0, W, D, top, 40, rnd, eave=0.45, rows=4)
    # La puerta de tablas con su dintel y la escalera de mano apoyada en el umbral (la referencia)
    for i in range(3):
        box((0.24, 0.06, 1.1), (-0.24 + i * 0.24, -D / 2 + 0.05, lift + 0.56), "Puerta" if i != 1 else "Madera_Osc")
    box((0.92, 0.18, 0.16), (0.0, -D / 2, lift + 1.17), "Madera_Osc")
    ladder((0.0, -D / 2 - 0.75, 0.0), (0.0, -D / 2 - 0.05, lift + 0.02), 0.5, 3)
    # Los sacos de harina a la derecha (+X, el costado que se ve) y un canasto
    for dy, dz, sc in ((-0.6, 0.0, 1.0), (-0.05, 0.0, 0.95), (0.5, 0.0, 1.05), (-0.32, 0.48, 0.9)):
        cx = W / 2 + 0.55
        cyl(0.27 * sc, 0.5 * sc, (cx, dy, 0.25 * sc + dz), "Arpillera", verts=7, rot=(0.0, rnd.uniform(-0.15, 0.15), rnd.uniform(0, 1)))
        cyl(0.09 * sc, 0.1 * sc, (cx, dy, 0.53 * sc + dz), "Soga", verts=6)   # el atado de arriba
    cyl(0.24, 0.32, (W / 2 + 0.5, 1.05, 0.16), "Mimbre", verts=8)
    cyl(0.21, 0.05, (W / 2 + 0.5, 1.05, 0.31), "Mimbre_Osc", verts=8)

def granary_frame():
    """El granero a medio hacer (panel 5): los pilotes, el piso, cuatro hiladas sin techo, la
    escalera apoyada y troncos al costado."""
    rnd = random.Random(22)
    W, D, r = 3.2, 2.6, 0.12
    lift = 0.62
    staddles(W, D, rnd)
    plank_floor(W, D, lift)
    before = set(bpy.context.scene.objects)
    log_walls(W, D, 4, r, rnd, front_gap=lambda k: (-0.36, 0.36), over=0.2)
    for o in set(bpy.context.scene.objects) - before: o.location.z += lift
    ladder((-0.9, -D / 2 - 0.8, 0.0), (-0.9, -D / 2 - 0.08, lift + 1.0), 0.45, 5)
    for k, (x, z) in enumerate(((0.0, 0.13), (0.27, 0.13), (0.54, 0.13), (0.13, 0.36), (0.4, 0.36))):
        log_y(-0.9, 0.9, W / 2 + 0.6 + x, z, 0.13, rnd)

# ── El saladero (11e, panel 5 de la referencia de la sal) ─────────────────
def split_fish(loc, yaw, rnd, salted=True, hang=False):
    """Un pescado abierto: la piel gris por abajo, la carne rosada arriba y, salado, granos de sal."""
    x, y, z = loc
    if hang:   # colgado de la cola: parado, de canto
        cyl(0.11, 0.42, (x, y, z), "Pez_Piel", verts=6, rot=(0, 0, yaw)).scale = (1.0, 0.3, 1.0)
        cyl(0.095, 0.36, (x, y - 0.03, z - 0.01), "Pez_Salado", verts=6, rot=(0, 0, yaw)).scale = (1.0, 0.25, 1.0)
        return
    o = cyl(0.13, 0.05, (x, y, z), "Pez_Piel", verts=7, rot=(0, 0, yaw)); o.scale = (2.0, 1.0, 1.0)
    o = cyl(0.11, 0.03, (x, y, z + 0.035), "Pez_Salado", verts=7, rot=(0, 0, yaw)); o.scale = (1.9, 0.9, 1.0)
    if salted:
        for k in range(5):
            box((0.035, 0.035, 0.03), (x + rnd.uniform(-0.18, 0.18), y + rnd.uniform(-0.07, 0.07), z + 0.06), "Sal", rot=(0, 0, rnd.uniform(0, 1)))

def barrel(loc, rnd, r=0.27, h=0.62, salt=True):
    x, y, z = loc
    cyl(r, h, (x, y, z + h / 2), "Madera_Osc", verts=10)
    for dz in (0.1, h - 0.1):
        cyl(r + 0.012, 0.04, (x, y, z + dz), "Hierro", verts=10)
    if salt: cyl(r - 0.04, 0.03, (x, y, z + h - 0.01), "Sal", verts=10)

def salting_house():
    rnd = random.Random(41)
    W, D = 3.6, 2.8
    H = 2.05
    # Los postes: cuatro esquinas y dos al medio de atrás
    for x, y in ((-W / 2, -D / 2), (W / 2, -D / 2), (-W / 2, D / 2), (W / 2, D / 2), (0.0, D / 2)):
        box((0.14, 0.14, H), (x, y, H / 2), "Madera")
    for y in (-D / 2, D / 2):   # las soleras de arriba
        box((W + 0.2, 0.12, 0.12), (0, y, H - 0.04), "Madera_Osc")
    for x in (-W / 2, W / 2):
        box((0.12, D + 0.2, 0.12), (x, 0, H - 0.04), "Madera_Osc")
    # La pared de atrás de tablas paradas y medias paredes a los costados (el frente, abierto)
    n = 12
    for i in range(n):
        x = -W / 2 + (i + 0.5) * W / n
        box((W / n - 0.02, 0.06, H - 0.1 + rnd.uniform(-0.05, 0.03)), (x, D / 2 + 0.02, (H - 0.1) / 2), "Tablilla" if i % 2 else "Madera")
    for x in (-W / 2, W / 2):
        for i in range(8):
            y = -D / 2 + (i + 0.5) * D / 8
            box((0.06, D / 8 - 0.02, 0.95), (x + (0.02 if x > 0 else -0.02), y, 0.475), "Madera" if i % 2 else "Tablilla")
    gable_roof(0.0, 0.0, W, D, H, 36, rnd, eave=0.4, rows=4)
    # Adentro: barriles con sal, bolsas de sal abiertas y un barril de pescado salado
    barrel((-1.15, 0.85, 0.0), rnd)
    barrel((-0.55, 0.95, 0.0), rnd, r=0.24, h=0.55)
    barrel((1.25, 0.9, 0.0), rnd, salt=False)
    for k, (bx, by) in enumerate(((0.25, 0.95), (0.7, 0.75), (0.45, 0.35))):
        cyl(0.24, 0.5, (bx, by, 0.25), "Arpillera", verts=8, rot=(0, 0, rnd.uniform(0, 1)))
        cyl(0.2, 0.06, (bx, by, 0.5), "Sal", verts=8)
    for k in range(3):   # pescados salados apilados en el barril de la derecha
        split_fish((1.25 + rnd.uniform(-0.06, 0.06), 0.9 + rnd.uniform(-0.06, 0.06), 0.64 + k * 0.05), rnd.uniform(0, 3), rnd)
    # La mesa de salar adelante a la izquierda (Sites "mesa": Godot (−0.7, 0, 2.0) = aquí (−0.7, −2.0))
    tx, ty = -0.7, -2.0
    box((1.3, 0.62, 0.07), (tx, ty, 0.82), "Tablilla")
    for dx in (-0.55, 0.55):
        for dy in (-0.24, 0.24):
            box((0.07, 0.07, 0.8), (tx + dx, ty + dy, 0.4), "Madera_Osc")
    for k in range(4):
        split_fish((tx - 0.42 + k * 0.28, ty + rnd.uniform(-0.1, 0.1), 0.88), math.pi / 2 + rnd.uniform(-0.2, 0.2), rnd)
    cyl(0.16, 0.09, (tx + 0.5, ty + 0.12, 0.9), "Sal", verts=7)   # el montoncito de sal gruesa
    # El secadero en A al costado izquierdo, con pescados colgados
    rx = -W / 2 - 0.75
    for y in (-0.75, 0.75):
        beam((rx - 0.45, y, 0.0), (rx, y, 1.55), 0.045, "Madera", 6)
        beam((rx + 0.45, y, 0.0), (rx, y, 1.55), 0.045, "Madera", 6)
    beam((rx, -0.85, 1.5), (rx, 0.85, 1.5), 0.04, "Madera_Osc", 6)
    for k in range(6):
        y = -0.6 + k * 0.24
        beam((rx, y, 1.48), (rx, y, 1.36), 0.008, "Soga", 4)
        split_fish((rx, y, 1.14), 0.0, rnd, hang=True)

# ── El pozo del barrio (10c, paneles 1 y 2) ─────────────────────────────
def stone_ring(R, courses, rnd, n=11, h=0.25, skip=()):
    """Un aro de piedras de campo en hiladas trabadas (cada hilada corrida media piedra)."""
    for k in range(courses):
        for i in range(n):
            if (k, i) in skip: continue
            a = (i + 0.5 * (k % 2)) * math.tau / n
            w = 2 * math.pi * R / n * rnd.uniform(0.86, 0.96)
            box((0.3, w, h * rnd.uniform(0.9, 1.05)), (R * math.cos(a), R * math.sin(a), h * 0.5 + k * h),
                "Piedra" if (i + k) % 3 else "Piedra_Osc", rot=(0, 0, a + rnd.uniform(-0.05, 0.05)))

def bucket(loc, rnd, water=True):
    x, y, z = loc
    cyl(0.14, 0.24, (x, y, z + 0.12), "Madera", verts=8)
    for dz in (0.05, 0.19):
        cyl(0.145, 0.03, (x, y, z + dz), "Hierro", verts=8)
    if water: cyl(0.12, 0.02, (x, y, z + 0.23), "Agua", verts=8)
    beam((x - 0.13, y, z + 0.24), (x, y, z + 0.38), 0.012, "Hierro", 4)
    beam((x, y, z + 0.38), (x + 0.13, y, z + 0.24), 0.012, "Hierro", 4)

def village_well():
    rnd = random.Random(31)
    R = 0.62
    # El empedrado redondo alrededor (la referencia): lajas apretadas en dos anillos sobre un piso oscuro
    cyl(R + 0.98, 0.05, (0, 0, 0.025), "Piedra_Osc", verts=14)
    for ring, (d, n) in enumerate(((R + 0.33, 11), (R + 0.75, 16))):
        for i in range(n):
            a = (i + 0.5 * ring) * math.tau / n + rnd.uniform(-0.04, 0.04)
            cyl(d * math.pi / n * rnd.uniform(0.92, 1.02), 0.07, (d * math.cos(a), d * math.sin(a), 0.05), "Piedra" if (i + ring) % 4 else "Piedra_Osc",
                verts=rnd.choice((5, 6)), rot=(0, 0, rnd.uniform(0, 1)))
    stone_ring(R, 3, rnd)
    cyl(R - 0.16, 0.04, (0, 0, 0.74), "Hueco", verts=11)   # lo hondo, oscuro
    cyl(R - 0.17, 0.02, (0, 0, 0.45), "Agua", verts=11)
    # Los dos postes a los costados, la viga de arriba y el torno con su manivela (el eje en X)
    for x in (-0.85, 0.85):
        box((0.13, 0.13, 1.95), (x, 0, 0.98), "Madera")
        beam((x, 0.0, 0.05), (x * 0.75, 0.3, 0.02), 0.05, "Madera_Osc", 6)   # el tornapunta
    cyl(0.09, 1.62, (0, 0, 1.25), "Madera_Osc", verts=7, rot=(0, math.pi / 2, 0))
    for k in range(5):   # la soga enrollada
        cyl(0.11, 0.05, (-0.25 + k * 0.08, 0, 1.25), "Soga", verts=7, rot=(0, math.pi / 2, 0))
    beam((0.93, 0.0, 1.25), (0.98, 0.0, 1.25), 0.03, "Hierro", 5)
    beam((0.98, 0.0, 1.25), (0.98, -0.2, 1.05), 0.025, "Hierro", 5)
    beam((0.98, -0.2, 1.05), (1.08, -0.2, 1.05), 0.03, "Madera_Osc", 5)
    beam((0.0, 0.0, 1.15), (0.0, 0.0, 0.95), 0.012, "Soga", 4)
    bucket((0.0, 0.0, 0.7), rnd)
    bucket((0.55, -R - 0.5, 0.08), rnd)   # uno lleno en el suelo, adelante a la derecha
    # El techo de paja empinado, con la cumbrera a lo largo del torno (X), gruesa y en hileras
    pitch = math.radians(55)
    half = 0.6                        # medio ancho del techo en Y, hasta el alero
    run = half / math.cos(pitch)
    ridge = 1.9 + half * math.tan(pitch) * 0.7
    over_x = 0.98
    rows = 5
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows; t1 = (k + 1.35) / rows; mid = (t0 + t1) / 2
            box((2 * over_x, (t1 - t0) * run, 0.13), (0.0, sgn * mid * run * math.cos(pitch), ridge - mid * run * math.sin(pitch) + 0.035 * (k % 2)),
                "Paja" if k % 2 == 0 else "Paja_Osc", rot=(-sgn * pitch, 0, 0))
        for k in range(7):   # el borde del alero, cortado desparejo
            x = -over_x + (k + 0.5) * (2 * over_x / 7)
            box((2 * over_x / 7 + 0.02, 0.18, 0.11), (x, sgn * (run * math.cos(pitch) - 0.04), ridge - run * math.sin(pitch) + rnd.uniform(-0.03, 0.03)),
                "Paja_Lomo", rot=(-sgn * pitch, 0, 0))
    box((2 * over_x + 0.06, 0.22, 0.16), (0.0, 0.0, ridge + 0.05), "Paja_Lomo")
    box((1.8, 0.1, 0.1), (0.0, 0.0, 1.9), "Madera_Osc")   # la viga de arriba, entre los postes
    # El abrevadero de piedra adelante a la izquierda (se ve desde la cámara), con agua
    tx, ty = -R - 0.55, -R - 0.55
    box((1.15, 0.5, 0.34), (tx, ty, 0.17), "Piedra_Osc", rot=(0, 0, 0.8))
    box((1.0, 0.36, 0.06), (tx, ty, 0.31), "Agua", rot=(0, 0, 0.8))

def well_frame():
    """El pozo a medio hacer (panel 2): una hilada y media del aro, piedras sueltas y la soga en rollo."""
    rnd = random.Random(32)
    R = 0.62
    cyl(R + 0.3, 0.05, (0, 0, 0.025), "Piedra_Osc", verts=12)
    stone_ring(R, 2, rnd, skip={(1, i) for i in range(5, 11)})
    cyl(R - 0.16, 0.03, (0, 0, 0.03), "Hueco", verts=11)
    for k in range(9):   # las piedras que faltan, apiladas al costado
        a = 2.4 + rnd.uniform(-0.5, 0.5); d = R + 0.75 + rnd.uniform(0, 0.4)
        box((0.3, 0.24, 0.2), (d * math.cos(a), d * math.sin(a), 0.1 + (0.2 if k > 5 else 0.0)), "Piedra" if k % 2 else "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 3)))
    for k in range(4):   # la soga en rollo
        bpy.ops.mesh.primitive_torus_add(major_radius=0.22 - k * 0.012, minor_radius=0.025, major_segments=10, minor_segments=4, location=(R + 0.7, -0.7, 0.03 + k * 0.035))
        act().data.materials.append(M("Soga"))

def gable_roof(cx, cy, w, d, wall_top, pitch_deg, rnd, eave=0.3, rows=3):
    """Un techo de paja a dos aguas (cumbrera a lo largo de Y), en hileras, para casillas chicas."""
    pitch = math.radians(pitch_deg)
    ridge = wall_top + (w / 2) * math.tan(pitch) + 0.08
    run = (w / 2 + eave) / math.cos(pitch)
    over_y = d / 2 + 0.25
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows; t1 = (k + 1.3) / rows; mid = (t0 + t1) / 2
            box(((t1 - t0) * run, 2 * over_y, 0.14), (cx + sgn * mid * run * math.cos(pitch), cy, ridge - mid * run * math.sin(pitch) + 0.04 * (k % 2)),
                "Paja" if k % 2 == 0 else "Paja_Osc", rot=(0, sgn * pitch, 0))
        for k in range(5):
            y = cy - over_y + (k + 0.5) * (2 * over_y / 5)
            box((0.2, 2 * over_y / 5 + 0.02, 0.12), (cx + sgn * (w / 2 + eave - 0.04), y, ridge - run * math.sin(pitch) + rnd.uniform(-0.03, 0.03)),
                "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.26, 2 * over_y + 0.06, 0.18), (cx, cy, ridge + 0.06), "Paja_Lomo")

def salt_works():
    """La salina (paso 11d, la referencia del usuario: docs/referencias/fase11/sal_11d_descripcion.md):
    seis estanques en grilla de 3 × 2 con bordes de ladrillo, el canal de tablas que trae el agua
    del mar por atrás (+Y de Blender = −Z de Godot: BuildTool la gira hacia el agua) y la casilla de
    troncos con paja a un costado. Cada estanque trae sus tres caras, cada una su propio nodo:
    "Estanque_<i>_Agua", "_Medio" (a medio secar) y "_Sal" (la costra lista); el juego muestra una
    según la sal que hay. Se rastrilla desde adelante (−Y), frente a cada columna."""
    rnd = random.Random(23)
    cols = [-2.2, -0.6, 1.0]      # el centro de cada columna (X), como Sites "rastrillos"
    rows = [-0.75, 0.75]          # adelante (tierra) y atrás (mar)
    pw, pd, rim, rh = 1.6, 1.5, 0.17, 0.17
    x0, x1 = cols[0] - pw / 2, cols[-1] + pw / 2
    y0, y1 = rows[0] - pd / 2, rows[-1] + pd / 2
    # El fondo de barro, apenas sobre la arena
    box((x1 - x0, y1 - y0, 0.05), ((x0 + x1) / 2, (y0 + y1) / 2, 0.025), "Barro_Fondo")
    # Los bordes de ladrillo: el de afuera y los tabiques, en tramos de dos tonos (como ladrillos)
    def rim_x(xa, xb, y):
        n = max(int((xb - xa) / 0.42), 1)
        for k in range(n):
            a = xa + (xb - xa) * k / n; b = xa + (xb - xa) * (k + 1) / n
            box((b - a - 0.015, rim, rh + rnd.uniform(-0.015, 0.015)), ((a + b) / 2, y, rh / 2), "Ladrillo" if (k + int(y * 10)) % 2 else "Ladrillo_Osc")
    def rim_y(ya, yb, x):
        n = max(int((yb - ya) / 0.42), 1)
        for k in range(n):
            a = ya + (yb - ya) * k / n; b = ya + (yb - ya) * (k + 1) / n
            box((rim, b - a - 0.015, rh + rnd.uniform(-0.015, 0.015)), (x, (a + b) / 2, rh / 2), "Ladrillo" if (k + int(x * 10)) % 2 else "Ladrillo_Osc")
    for y in (y0, (y0 + y1) / 2, y1): rim_x(x0 - rim / 2, x1 + rim / 2, y)
    for x in [x0] + [c + pw / 2 for c in cols]: rim_y(y0, y1, x)
    # Las tres caras de cada estanque (adelante primero, de izquierda a derecha: así los llena el juego)
    i = 0
    for yc in rows:
        for xc in cols:
            iw, idp = pw - rim - 0.02, pd - rim - 0.02
            box((iw, idp, 0.03), (xc, yc, 0.075), "Salmuera"); act().name = "Estanque_%d_Agua" % i
            parts = [act()]
            box((iw, idp, 0.03), (xc, yc, 0.075), "Salmuera_Clara")   # a medio secar: turquesa claro con manchas
            parts = [act()]
            for k in range(5):
                box((rnd.uniform(0.25, 0.5), rnd.uniform(0.2, 0.4), 0.02), (xc + rnd.uniform(-0.4, 0.4), yc + rnd.uniform(-0.35, 0.35), 0.095), "Sal", rot=(0, 0, rnd.uniform(0, 3)))
                parts.append(act())
            for o in parts: o.name = "Estanque_%d_Medio" % i
            box((iw, idp, 0.04), (xc, yc, 0.08), "Sal")   # la costra: blanca, con terrones
            parts = [act()]
            for k in range(6):
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(0.08, 0.14), location=(xc + rnd.uniform(-0.5, 0.5), yc + rnd.uniform(-0.45, 0.45), 0.1))
                o = act(); o.scale = (1.0, 1.0, 0.35); o.data.materials.append(M("Sal" if k % 2 else "Sal_Sombra")); parts.append(o)
            for o in parts: o.name = "Estanque_%d_Sal" % i
            i += 1
    # El canal: dos tablas que traen el agua del mar a la esquina de atrás a la izquierda, con su compuerta
    for xx in (x0 + 0.12, x0 + 0.52):
        box((0.08, 1.7, 0.2), (xx, y1 + 0.85, 0.06), "Madera_Osc", rot=(0, 0, rnd.uniform(-0.03, 0.03)))
    box((0.5, 0.06, 0.32), (x0 + 0.32, y1 + 0.12, 0.16), "Madera")
    box((0.06, 0.06, 0.5), (x0 + 0.08, y1 + 0.12, 0.25), "Madera_Osc"); box((0.06, 0.06, 0.5), (x0 + 0.56, y1 + 0.12, 0.25), "Madera_Osc")
    # La casilla de troncos con paja, a un costado (la puerta adelante, oscura)
    sx, sy, sw, sd = 2.75, 0.25, 1.15, 1.1
    for k in range(5):   # troncos apilados, cruzados en las esquinas
        z = 0.09 + k * 0.16
        for y in (sy - sd / 2, sy + sd / 2):
            if not (y < sy and k < 4):
                log_x(sx - sw / 2 - 0.12, sx + sw / 2 + 0.12, y, z, 0.09, rnd)
            else:   # el frente con la puerta en el medio
                log_x(sx - sw / 2 - 0.12, sx - 0.2, y, z, 0.09, rnd)
                log_x(sx + 0.2, sx + sw / 2 + 0.12, y, z, 0.09, rnd)
        for x in (sx - sw / 2, sx + sw / 2):
            log_y(sy - sd / 2 - 0.12, sy + sd / 2 + 0.12, x, z + 0.08, 0.09, rnd)
    box((0.4, 0.05, 0.64), (sx, sy - sd / 2 + 0.03, 0.32), "Hueco")
    gable_roof(sx, sy, sw, sd, 0.92, 38, rnd)
    # Junto a la casilla: el rastrillo apoyado, la pala y una bolsa de sal abierta
    rx, ry = sx - sw / 2 + 0.05, sy - sd / 2 - 0.13   # contra la pared del frente, a la izquierda de la puerta
    beam((rx, ry - 0.3, 0.0), (rx, ry, 0.82), 0.025, "Madera")
    box((0.46, 0.05, 0.06), (rx, ry, 0.84), "Madera_Osc")
    for k in range(6):
        box((0.02, 0.02, 0.09), (rx - 0.2 + k * 0.08, ry - 0.02, 0.77), "Madera_Osc")
    beam((sx + sw / 2 + 0.15, sy - sd / 2 - 0.2, 0.0), (sx + sw / 2 + 0.05, sy - sd / 2 + 0.05, 1.1), 0.022, "Madera")
    box((0.2, 0.04, 0.26), (sx + sw / 2 + 0.16, sy - sd / 2 - 0.22, 0.12), "Hierro", rot=(0.3, 0, 0))
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.2, depth=0.42, location=(sx + 0.3, sy - sd / 2 - 0.45, 0.21))
    o = act(); o.data.materials.append(M("Arpillera"))
    for v in o.data.vertices:
        if v.co.z < 0: v.co.x *= 1.15; v.co.y *= 1.15
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.17, location=(sx + 0.3, sy - sd / 2 - 0.45, 0.42))
    o = act(); o.scale = (1.0, 1.0, 0.5); o.data.materials.append(M("Sal"))

# ── La granja (la siembra, parte 3: panel 1 y 3 de docs/referencias/fase11/siembra_1_granja.jpg) ──
def thatch_gable(W, D, top, pitch_deg, rnd, rows=6, eave_out=0.5, over=0.45):
    """El techo de paja a dos aguas de las casas grandes: hileras escalonadas como tejas, cada
    una con su fleco más oscuro abajo, el borde del alero desparejo y la cumbrera."""
    pitch = math.radians(pitch_deg)
    over_y = D / 2 + over
    ridge = top + (W / 2) * math.tan(pitch) + 0.12
    run = (W / 2 + eave_out) / math.cos(pitch)
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows; t1 = (k + 1.25) / rows; mid = (t0 + t1) / 2
            x = sgn * mid * run * math.cos(pitch)
            z = ridge - mid * run * math.sin(pitch) + 0.06 * (k % 2)
            nb = 16   # la hilera, en manojos un poco desparejos: se lee paja y no tablas
            for b in range(nb):
                y = -over_y + (b + 0.5) * (2 * over_y / nb)
                dl = rnd.uniform(-0.06, 0.08)
                box(((t1 - t0) * run + dl, 2 * over_y / nb + 0.03, 0.2 + rnd.uniform(-0.03, 0.04)), (x + sgn * dl * 0.5 * math.cos(pitch), y, z + rnd.uniform(-0.025, 0.025) - dl * 0.5 * math.sin(pitch)),
                    "Paja" if (k + (b % 7 == 3)) % 2 == 0 else "Paja_Osc", rot=(rnd.uniform(-0.03, 0.03), sgn * pitch, rnd.uniform(-0.02, 0.02)))
            if k < rows - 1:   # el fleco de la hilera: manojos de largo desparejo
                te = t1 - 0.02
                for b in range(14):
                    y = -over_y + (b + 0.5) * (2 * over_y / 14)
                    box((0.14, 2 * over_y / 14 + 0.01, 0.07), (sgn * te * run * math.cos(pitch), y, ridge - te * run * math.sin(pitch) + 0.06 * (k % 2) + 0.12 + rnd.uniform(-0.02, 0.02)),
                        "Paja_Lomo", rot=(0, sgn * pitch, 0))
        for k in range(14):   # el borde del alero, cortado desparejo
            y = -over_y + (k + 0.5) * (2 * over_y / 14)
            xe = sgn * (W / 2 + eave_out - 0.05)
            ze = ridge - run * math.sin(pitch) + 0.02 + rnd.uniform(-0.04, 0.04)
            box((0.3, 2 * over_y / 14 + 0.02, 0.16), (xe, y, ze), "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.42, 2 * over_y + 0.1, 0.26), (0, 0, ridge + 0.1), "Paja_Lomo")
    return ridge, ridge - run * math.sin(pitch)

def log_gables(W, D, top, r, rnd, pitch_deg=40, inset=0.25):
    """Los hastiales de troncos cada vez más cortos, adelante y atrás."""
    pitch = math.radians(pitch_deg); step = 2 * r - 0.02; j = 0
    while True:
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < inset: break
        for y in (-D / 2, D / 2): log_x(-half, half, y, top + h, r, rnd)
        j += 1

def log_gables_x(W, D, top, r, rnd, pitch_deg=40, inset=0.25):
    """Los hastiales a los costados (±X), para una casa con la cumbrera a lo largo del frente."""
    pitch = math.radians(pitch_deg); step = 2 * r - 0.02; j = 0
    while True:
        h = r + j * step
        half = D / 2 - h / math.tan(pitch)
        if half < inset: break
        for x in (-W / 2, W / 2): log_y(-half, half, x, top + step * 0.5 + h, r, rnd)
        j += 1

def turned(fn, *args, **kw):
    """Arma algo con `fn` y lo gira 90° sobre Z alrededor del origen (lo que está a lo largo de
    Y pasa a ir a lo largo de X). Devuelve lo que devuelva `fn`."""
    import mathutils
    before = set(bpy.context.scene.objects)
    out = fn(*args, **kw)
    bpy.context.view_layer.update()
    R = mathutils.Matrix.Rotation(math.pi / 2, 4, "Z")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = R @ o.matrix_world
    return out

def hanging_sickle(x, y, z):
    """Una hoz colgada de la pared (la hoja en media luna y el mango hacia abajo)."""
    pts = [(x + 0.2 * math.cos(math.radians(a)), y, z + 0.2 * math.sin(math.radians(a))) for a in (-20, 30, 80, 130, 180, 215)]
    for a, b in zip(pts, pts[1:]): beam(a, b, 0.022, "Hierro", 4)
    beam(pts[0], (pts[0][0] + 0.04, y, pts[0][2] - 0.3), 0.03, "Madera", 5)

def farmhouse_lean_to(W, D, rnd, roof=True):
    """El alero de la era, pegado a la pared izquierda (−X): postes, la pared de tablas atrás con
    las herramientas colgadas y, con `roof`, el techo de paja que cae hacia afuera."""
    x_in, x_out = -W / 2, -W / 2 - 2.3
    zin, zout = 1.98, 1.62
    for y in (-D / 2 + 0.05, 0.0, D / 2 - 0.05):
        beam((x_out + 0.12, y, 0.0), (x_out + 0.12, y, zout), 0.08, "Corteza", 6)
    beam((x_out + 0.12, -D / 2 - 0.1, zout), (x_out + 0.12, D / 2 + 0.1, zout), 0.07, "Madera_Osc", 6)
    beam((x_out + 0.12, -D / 2 + 0.05, 0.9), (x_out + 0.55, -D / 2 + 0.05, zout - 0.02), 0.045, "Madera_Osc", 5)   # el pie de amigo
    if not roof: return
    for k in range(5):   # los cabios
        y = -D / 2 - 0.1 + k * (D + 0.2) / 4
        beam((x_in, y, zin), (x_out - 0.2, y, zout - 0.04), 0.05, "Madera", 5)
    # La pared de atrás, de tablas paradas, del suelo al techo
    n = 9
    for i in range(n):
        x = x_out + 0.15 + (i + 0.5) * ((x_in - x_out - 0.15) / n)
        h = zout + (zin - zout) * ((x - x_out) / (x_in - x_out))
        box(((x_in - x_out - 0.15) / n - 0.015, 0.06, h), (x, D / 2 - 0.03, h / 2), "Tablilla" if i % 2 else "Madera")
    # Las herramientas colgadas: dos hoces, un mayal y un rastrillo (panel 1)
    yw = D / 2 - 0.1
    hanging_sickle(-2.7, yw, 1.45); hanging_sickle(-3.1, yw, 1.45)
    beam((-3.55, yw, 1.55), (-3.62, yw, 0.55), 0.03, "Madera", 5); beam((-3.72, yw, 1.55), (-3.85, yw, 0.95), 0.035, "Madera_Osc", 5)
    beam((-4.0, yw, 1.45), (-4.0, yw, 0.25), 0.025, "Madera", 5)
    box((0.42, 0.05, 0.05), (-4.0, yw, 0.28), "Madera_Osc")
    for k in range(6): box((0.025, 0.025, 0.12), (-4.18 + k * 0.072, yw, 0.2), "Madera_Osc")
    # El techo de paja: cuatro hileras que bajan hacia afuera (debajo del alero del hastial)
    over_y = D / 2 + 0.2
    run = math.hypot(x_in - (x_out - 0.25), zin - zout)
    tilt = math.atan2(zin - zout, x_in - (x_out - 0.25))
    rows = 4
    for k in range(rows):
        t0 = k / rows; t1 = (k + 1.3) / rows; mid = (t0 + t1) / 2
        x = x_in - (x_in - (x_out - 0.25)) * mid
        z = zin + 0.12 - (zin - zout) * mid + 0.04 * (k % 2)
        for b in range(12):
            y = -over_y + (b + 0.5) * (2 * over_y / 12)
            box(((t1 - t0) * run + rnd.uniform(-0.05, 0.06), 2 * over_y / 12 + 0.03, 0.16 + rnd.uniform(-0.03, 0.03)), (x, y, z + rnd.uniform(-0.02, 0.02)),
                "Paja" if (k + (b % 6 == 2)) % 2 == 0 else "Paja_Osc", rot=(rnd.uniform(-0.03, 0.03), tilt, rnd.uniform(-0.02, 0.02)))
    for k in range(12):
        y = -over_y + (k + 0.5) * (2 * over_y / 12)
        box((0.24, 2 * over_y / 12 + 0.02, 0.14), (x_out - 0.2, y, zout + 0.07 + rnd.uniform(-0.03, 0.03)), "Paja_Lomo", rot=(0, tilt, 0))
    for sgn in (-1, 1):
        box((run, 0.16, 0.16), ((x_in + x_out - 0.25) / 2, sgn * over_y, (zin + zout) / 2 + 0.14), "Paja_Lomo", rot=(0, tilt, 0))

def threshing_floor(cx, cy, rnd, straw=True):
    """La era: tierra apisonada, chata, con paja desparramada (panel 1)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=1.0, depth=0.05, location=(cx, cy, 0.02))
    o = act(); o.scale = (1.05, 1.45, 1.0); o.data.materials.append(M("Era"))
    for v in o.data.vertices:
        if v.co.z > 0: v.co.x *= rnd.uniform(0.92, 1.05); v.co.y *= rnd.uniform(0.92, 1.05)
    if straw:
        for k in range(14):
            a = rnd.uniform(0, math.tau); d = rnd.uniform(0.1, 0.8)
            box((rnd.uniform(0.25, 0.5), 0.05, 0.03), (cx + math.cos(a) * d, cy + math.sin(a) * d * 1.3, 0.06), "Paja" if k % 2 else "Paja_Osc", rot=(0, 0, rnd.uniform(0, math.pi)))

def farmhouse():
    """La granja (panel 1): casa de troncos de 4,2 × 3,4 m con la cumbrera a lo largo del frente
    y el techo de paja en hileras; la puerta ancha de tablas a la izquierda, bajo el alero, y una
    ventanita a la derecha; pegado al hastial izquierdo el alero abierto con la era (Sites "era")
    y las herramientas colgadas; en el hastial derecho el pajar abierto y atrás el barril de
    lluvia con la canaleta. Las pilas las pone el juego (Sites "granja")."""
    rnd = random.Random(61)
    W, D, r = 4.2, 3.4, 0.14
    door = (-0.95, -0.15)
    top = log_walls(W, D, 8, r, rnd, front_gap=lambda k: door if k < 6 else None)
    log_gables_x(W, D, top - (2 * r - 0.02) * 0.5, r, rnd)
    ridge, eave_z = turned(thatch_gable, D, W, top, 40, rnd)
    # La puerta (tablas con dos travesaños), el dintel y el escalón de piedra
    for i in range(3):
        box((0.26, 0.06, 1.6), (door[0] + 0.14 + i * 0.26, -D / 2 + 0.06, 0.8), "Puerta" if i != 1 else "Madera_Osc")
    for z in (0.35, 1.25): box((0.8, 0.04, 0.09), ((door[0] + door[1]) / 2, -D / 2 + 0.02, z), "Madera_Osc")
    box((1.1, 0.2, 0.18), ((door[0] + door[1]) / 2, -D / 2, 1.68), "Madera_Osc")
    box((0.9, 0.5, 0.1), ((door[0] + door[1]) / 2, -D / 2 - 0.35, 0.05), "Piedra_Osc", rot=(0, 0, 0.05))
    # La ventanita con su marco y la cruz
    wx = 1.15
    box((0.66, 0.08, 0.6), (wx, -D / 2 - 0.1, 1.3), "Madera_Osc")
    box((0.5, 0.05, 0.44), (wx, -D / 2 - 0.13, 1.3), "Hueco")
    box((0.04, 0.05, 0.44), (wx, -D / 2 - 0.16, 1.3), "Madera")
    box((0.5, 0.05, 0.04), (wx, -D / 2 - 0.16, 1.3), "Madera")
    # En el hastial derecho: el pajar abierto, con el heno asomando
    box((0.08, 0.8, 0.6), (W / 2 + 0.13, 0.0, top + 0.5), "Hueco")
    for k in range(7):
        box((0.3, rnd.uniform(0.25, 0.45), 0.08), (W / 2 + 0.24, rnd.uniform(-0.28, 0.28), top + 0.27 + rnd.uniform(0, 0.25)), "Paja" if k % 2 else "Paja_Osc", rot=(0, rnd.uniform(-0.3, 0.3), rnd.uniform(-0.6, 0.6)))
    # Atrás a la derecha, el barril de lluvia con la canaleta del alero de atrás y el caño
    bx, by = W / 2 - 0.25, D / 2 + 0.55
    cyl(0.3, 0.75, (bx, by, 0.375), "Madera_Osc", verts=10)
    for z in (0.15, 0.6): cyl(0.31, 0.05, (bx, by, z), "Hierro", verts=10)
    cyl(0.27, 0.02, (bx, by, 0.75), "Agua", verts=10)
    beam((-W / 2 - 0.4, D / 2 + 0.52, eave_z - 0.18), (W / 2 + 0.4, D / 2 + 0.52, eave_z - 0.12), 0.05, "Madera_Osc", 6)
    beam((bx, by, eave_z - 0.16), (bx, by, 0.8), 0.04, "Madera_Osc", 5)
    # Un rastrillo apoyado al lado de la puerta y un balde
    beam((0.15, -D / 2 - 0.35, 0.0), (0.25, -D / 2 - 0.05, 1.5), 0.025, "Madera", 5)
    box((0.42, 0.05, 0.05), (0.25, -D / 2 - 0.05, 1.5), "Madera_Osc")
    cyl(0.17, 0.26, (2.45, -D / 2 - 0.45, 0.13), "Madera", verts=9)
    cyl(0.18, 0.03, (2.45, -D / 2 - 0.45, 0.2), "Hierro", verts=9)
    # Piedras de base en las esquinas
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((0.45, 0.45, 0.16), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
    # El alero de la era, a la izquierda, y la era (Sites "era" = (−3,3, 0, 0,5) → y = −0,5 acá)
    farmhouse_lean_to(W, D, rnd)
    threshing_floor(-3.3, -0.35, rnd)

def farmhouse_frame():
    """La granja a medio hacer (panel 3, pasos 2 y 3): dos hiladas de troncos, los postes, las
    soleras de arriba, los cabios en A con la cumbrera, los postes del alero, la escalera apoyada
    y troncos al costado."""
    rnd = random.Random(62)
    W, D, H = 4.2, 3.4, 2.1
    pitch = math.radians(40)
    log_walls(W, D, 3, 0.14, rnd, front_gap=lambda k: (-0.95, -0.15))
    posts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2), (-1.05, -D / 2), (-0.05, -D / 2), (-W / 2, 0), (W / 2, 0), (0, D / 2)]
    for (x, y) in posts:
        beam((x, y, 0.0), (x, y, H), 0.075, "Madera", 6)
    for (a, b) in [((-W / 2, -D / 2), (W / 2, -D / 2)), ((-W / 2, D / 2), (W / 2, D / 2)), ((-W / 2, -D / 2), (-W / 2, D / 2)), ((W / 2, -D / 2), (W / 2, D / 2))]:
        beam((a[0], a[1], H), (b[0], b[1], H), 0.08, "Madera_Osc", 6)
    ridge = H + (D / 2) * math.tan(pitch)
    for k in range(5):
        x = -W / 2 + k * W / 4
        beam((x, -D / 2 - 0.2, H - 0.15), (x, 0, ridge), 0.06, "Madera", 6)
        beam((x, D / 2 + 0.2, H - 0.15), (x, 0, ridge), 0.06, "Madera", 6)
    beam((-W / 2 - 0.25, 0, ridge), (W / 2 + 0.25, 0, ridge), 0.07, "Madera_Osc", 6)
    farmhouse_lean_to(W, D, rnd, roof=False)
    threshing_floor(-3.3, -0.35, rnd, straw=False)
    ladder((1.3, -D / 2 - 0.85, 0.0), (1.3, -D / 2 - 0.08, H + 0.25), 0.44, 6)
    for k, (x, z) in enumerate(((0.0, 0.13), (0.27, 0.13), (0.54, 0.13), (0.13, 0.36), (0.4, 0.36))):
        log_y(-1.0, 1.0, W / 2 + 0.7 + x, z, 0.13, rnd)

# ── El corral de los bueyes (10·3, panel 2 de docs/referencias/fase10/logistica_1_bueyes.jpg) ──
CORRAL_W, CORRAL_D = 6.4, 5.2   # como Sites.BUILDINGS["corral"]: el frente (−Y acá, +Z en Godot) tiene la tranquera

def rail_fence(W, D, rnd, gate=(-0.9, 0.9), rails=(0.45, 0.85), post_h=1.15):
    """La cerca de postes y dos travesaños, con la tranquera abierta al medio del frente."""
    def side(a, b, skip=None):
        n = max(2, int(round((b - a).length / 1.3)))
        pts = [a.lerp(b, k / n) for k in range(n + 1)]
        for p in pts:
            if skip and skip[0] < p.x < skip[1] and abs(p.y + D / 2) < 0.01: continue
            box((0.12, 0.12, post_h), (p.x, p.y, post_h / 2), "Madera_Osc", rot=(rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), rnd.uniform(0, 0.4)))
        for z in rails:
            if skip:   # el frente, en dos tramos a los lados de la tranquera
                for (x0, x1) in ((a.x, skip[0]), (skip[1], b.x)):
                    beam((x0, a.y, z), (x1, a.y, z + rnd.uniform(-0.03, 0.03)), 0.045, "Madera", 6)
            else:
                beam((a.x, a.y, z), (b.x, b.y, z + rnd.uniform(-0.03, 0.03)), 0.045, "Madera", 6)
    c = [Vector((-W / 2, -D / 2, 0)), Vector((W / 2, -D / 2, 0)), Vector((W / 2, D / 2, 0)), Vector((-W / 2, D / 2, 0))]
    side(c[0], c[1], skip=gate)
    side(c[1], c[2]); side(c[2], c[3]); side(c[3], c[0])

def ox_pen():
    rnd = random.Random(31)
    W, D = CORRAL_W, CORRAL_D
    box((W - 0.2, D - 0.2, 0.04), (0, 0, 0.02), "Era")   # la tierra pisada
    rail_fence(W, D, rnd)
    # El cobertizo atrás: cuatro postes y el techo de paja a dos aguas, abierto adelante
    sw, sd, top = 3.6, 2.2, 1.9
    y0 = D / 2 - sd / 2 - 0.25
    for (x, y) in ((-sw / 2, y0 - sd / 2), (sw / 2, y0 - sd / 2), (-sw / 2, y0 + sd / 2), (sw / 2, y0 + sd / 2)):
        box((0.16, 0.16, top), (x, y, top / 2), "Madera_Osc", rot=(0, 0, rnd.uniform(0, 0.3)))
    for y in (y0 - sd / 2, y0 + sd / 2):
        beam((-sw / 2, y, top), (sw / 2, y, top), 0.07, "Madera", 6)
    before = set(bpy.context.scene.objects)
    thatch_gable(sw, sd, top, 32, rnd, rows=4, eave_out=0.35, over=0.35)
    for o in set(bpy.context.scene.objects) - before: o.location.y += y0
    # La pared de atrás del cobertizo: tablas
    for i in range(6):
        box((sw / 6 - 0.02, 0.06, top - 0.2), (-sw / 2 + (i + 0.5) * sw / 6, y0 + sd / 2 - 0.02, (top - 0.2) / 2), "Madera" if i % 2 else "Madera_Osc")
    # El montón de pasto a la izquierda, adelante del cobertizo
    for k, (x, y, s) in enumerate(((-1.9, -0.2, 0.75), (-1.55, 0.25, 0.55), (-2.15, 0.35, 0.5))):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=s, location=(x, y, s * 0.35))
        o = act(); o.scale = (1.2, 1.0, 0.75); o.data.materials.append(M("Paja" if k % 2 == 0 else "Paja_Osc"))
    # El bebedero a la derecha: una batea de tablas con agua
    bx, by = 2.15, -0.1
    for (sx, sy, dx, dy) in ((1.5, 0.08, 0, -0.28), (1.5, 0.08, 0, 0.28), (0.08, 0.6, -0.75, 0), (0.08, 0.6, 0.75, 0)):
        box((sx, sy, 0.38), (bx + dx, by + dy, 0.24), "Madera_Osc")
    box((1.44, 0.5, 0.05), (bx, by, 0.36), "Agua")
    for dx in (-0.6, 0.6):
        box((0.1, 0.6, 0.1), (bx + dx, by, 0.05), "Madera")
    # Pasto suelto en el suelo
    for k in range(10):
        box((rnd.uniform(0.25, 0.5), rnd.uniform(0.15, 0.3), 0.04), (rnd.uniform(-2.5, 1.0), rnd.uniform(-1.8, 1.0), 0.05), "Paja", rot=(0, 0, rnd.uniform(0, 3)))

def ox_pen_frame():
    """El corral en obra (panel 2, "under construction"): los postes clavados y la soga, la tierra
    removida y troncos al costado."""
    rnd = random.Random(32)
    W, D = CORRAL_W, CORRAL_D
    box((W - 0.4, D - 0.4, 0.03), (0, 0, 0.015), "Era")
    c = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2)]
    posts = []
    for i in range(4):
        a, b = Vector(c[i] + (0,)), Vector(c[(i + 1) % 4] + (0,))
        n = 4
        for k in range(n):
            p = a.lerp(b, k / n)
            if i == 0 and -0.9 < p.x < 0.9: continue
            h = rnd.uniform(0.9, 1.15)
            box((0.12, 0.12, h), (p.x, p.y, h / 2), "Madera_Osc", rot=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(0, 0.4)))
            posts.append((p.x, p.y, h))
    for i in range(len(posts) - 1):   # la soga que marca, colgando entre poste y poste
        a, b = posts[i], posts[i + 1]
        if (Vector(a[:2]) - Vector(b[:2])).length > 2.5: continue
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, min(a[2], b[2]) - 0.25)
        beam((a[0], a[1], a[2] - 0.12), mid, 0.014, "Soga", 4)
        beam(mid, (b[0], b[1], b[2] - 0.12), 0.014, "Soga", 4)
    for k, (x, z) in enumerate(((0.0, 0.13), (0.27, 0.13), (0.13, 0.36))):
        log_y(-1.0, 1.0, W / 2 + 0.6 + x, z, 0.13, rnd)

# ── El puesto de mercado (paso 10·4; docs/referencias/fase10/logistica_3_mercado.jpg) ──────
# Rehecho en el pulido del mercado (4-dic, noche) con los paneles 1 a 3: el toldo de lona a rayas,
# con su panza entre las varas y la caída ondulada adelante; postes sobre piedras con sus jabalcones;
# el mostrador de tablas en tres tonos con travesaños; la balanza; la vara de colgar el pescado; y lo
# que guarda, más rico en cada nivel. El mostrador va adelante, entre los postes de adelante, como en la
# referencia (en el medio lo tapaba el toldo desde la cámara del juego); el mercader atiende atrás, bajo
# el toldo, con la mesa del fondo. Lo de adelante del mostrador queda libre para los que vienen a buscar
# algo (Market.FRONT); la comida va a la izquierda, la leña y el agua a la derecha.
STALL_W, STALL_D = 2.6, 2.4   # como Sites.BUILDINGS["puesto"]: el frente (−Y acá, +Z en Godot) es el del mostrador
STALL_COUNTER_Y = -0.55        # el mostrador, adelante (Sites lo recorta de la malla con "solido" y "solido_c" = 0,55 hacia +Z); el mercader, atrás
STALL_HF, STALL_HB = 2.15, 2.45 # el alto de las vigas de adelante y de atrás: el toldo baja hacia adelante
STALL_RAFTERS = (-1.25, -0.42, 0.42, 1.25)   # las varas del toldo (x)
STALL_STRIPES = 8
STALL_COUNTER = (2.1, 0.6, 0.92)   # ancho, fondo y alto del mostrador (Sites "solido": 2.3 × 0.6 con lo que sobresale la tapa)
# Los colores y lo áspero de lo nuevo del puesto (los de la paleta van todos con 0.9)
PALETTE.update({
    "Lona_Roja": (0.62, 0.22, 0.17), "Lona_Crema": (0.86, 0.77, 0.58), "Lona_Costura": (0.46, 0.17, 0.13),
    "Poste": (0.40, 0.27, 0.16), "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Mostrador": (0.74, 0.57, 0.37), "Mostrador_Gastado": (0.80, 0.65, 0.45), "Bronce": (0.62, 0.45, 0.22),
    "Queso_Corteza": (0.80, 0.56, 0.22), "Manzana_Lustre": (0.80, 0.19, 0.15), "Manzana_Verde": (0.56, 0.66, 0.24), "Haba": (0.45, 0.52, 0.22),
    "Galleta": (0.84, 0.68, 0.44), "Arpillera_Osc": (0.58, 0.46, 0.30), "Tallo": (0.36, 0.25, 0.12)})
ROUGH = {"Lona_Roja": 0.97, "Lona_Crema": 0.97, "Lona_Costura": 0.97, "Mostrador_Gastado": 0.75, "Bronce": 0.45,
    "Manzana_Lustre": 0.45, "Manzana_Verde": 0.5, "Queso_Corteza": 0.7}

def MR(n):
    """Como M, con su aspereza (ROUGH): la lona más mate, la manzana con brillo, el bronce de la balanza."""
    m = M(n)
    if n in ROUGH: m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = ROUGH[n]
    return m

def _level(name, fn):
    """Lo que arma `fn` queda aparte con el nombre `name` (el juego lo prende según lo que guarda el puesto,
    o, los "Andamio_*", lo muestra solo mientras se levanta)."""
    before = set(bpy.context.scene.objects)
    fn()
    for o in set(bpy.context.scene.objects) - before: o.name = name

def _fix_normals(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free(); o.data.update()

def slab(name, grid, thick, mat):
    """Una lona maciza: `grid` es la cara de arriba (filas × columnas de puntos); la de abajo, la misma
    `thick` más abajo; los bordes, cerrados. Facetada."""
    R, C = len(grid), len(grid[0])
    verts = [tuple(p) for row in grid for p in row] + [(p[0], p[1], p[2] - thick) for row in grid for p in row]
    off = R * C
    faces = []
    for r in range(R - 1):
        for c in range(C - 1):
            a, b, cc, d = r * C + c, r * C + c + 1, (r + 1) * C + c + 1, (r + 1) * C + c
            faces.append([a, b, cc, d]); faces.append([off + d, off + cc, off + b, off + a])
    ring = [(0, c) for c in range(C)] + [(r, C - 1) for r in range(1, R)] + [(R - 1, c) for c in range(C - 2, -1, -1)] + [(r, 0) for r in range(R - 2, 0, -1)]
    for k in range(len(ring)):
        i = ring[k][0] * C + ring[k][1]; j = ring[(k + 1) % len(ring)][0] * C + ring[(k + 1) % len(ring)][1]
        faces.append([i, j, off + j, off + i])
    o = mesh_obj(name, verts, faces, "Lona_Roja")
    o.data.materials.clear(); o.data.materials.append(MR(mat))
    _fix_normals(o)
    return o

def vslab(name, pts_xz, y, thick, mat):
    """Una pieza plana parada (la caída del toldo): el contorno `pts_xz` en el plano XZ a la altura `y`, con espesor."""
    n = len(pts_xz)
    verts = [(x, y, z) for x, z in pts_xz] + [(x, y + thick, z) for x, z in pts_xz]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    o = mesh_obj(name, verts, faces, "Lona_Roja")
    o.data.materials.clear(); o.data.materials.append(MR(mat))
    _fix_normals(o)
    return o

def _beam_y():
    """Dónde están las vigas de adelante y de atrás (y)."""
    return -STALL_D / 2 + 0.1, STALL_D / 2 - 0.1

def awning_z(x, y):
    """El alto de la lona en (x, y): la recta de las vigas, apoyada arriba de las varas, con la panza entre
    vara y vara y la punta de adelante que cae un poco (la lona sobresale de la viga)."""
    yF, yB = _beam_y()
    t = (yB - y) / (yB - yF)
    z = STALL_HB + (STALL_HF - STALL_HB) * t + 0.13   # arriba de las vigas: la panza no las deja asomar
    xs = STALL_RAFTERS
    for a, b in zip(xs, xs[1:]):
        if a <= x <= b: z -= 0.085 * math.sin(math.pi * (x - a) / (b - a))
    if x < xs[0]: z -= 0.18 * (xs[0] - x)
    if x > xs[-1]: z -= 0.18 * (x - xs[-1])
    if y < yF: z -= 0.22 * (yF - y)   # lo que sobresale adelante cae
    return z

def stall_awning():
    """El toldo (panel 1): STALL_STRIPES franjas de lona roja y crema de atrás hacia adelante, cada una con
    su panza; adelante, la caída: una lengüeta por franja con el borde de abajo redondo (la onda)."""
    x0, x1 = -STALL_W / 2 - 0.2, STALL_W / 2 + 0.2
    y_back, y_front = STALL_D / 2 + 0.12, -STALL_D / 2 - 0.3
    sw = (x1 - x0) / STALL_STRIPES
    rows = 9
    for i in range(STALL_STRIPES):
        a, b = x0 + i * sw, x0 + (i + 1) * sw
        mat = "Lona_Roja" if i % 2 == 0 else "Lona_Crema"
        cols = [a + (b - a) * k / 3 for k in range(4)]
        grid = [[(x, y_back + (y_front - y_back) * r / (rows - 1), awning_z(x, y_back + (y_front - y_back) * r / (rows - 1))) for x in cols] for r in range(rows)]
        slab("Toldo", grid, 0.035, mat)
        # La caída de adelante: arriba sigue el borde de la lona; abajo, media onda
        top = [(x, awning_z(x, y_front) - 0.02) for x in cols]
        drop = 0.14
        bottom = []
        for k in range(7):
            x = b - (b - a) * k / 6
            bottom.append((x, awning_z(x, y_front) - 0.02 - drop - 0.065 * math.sin(math.pi * k / 6)))
        vslab("Toldo", top + bottom, y_front - 0.005, 0.03, mat)
        # La costura entre franjas, apenas más oscura (se lee la tela de cerca)
        if i > 0:
            yF = _beam_y()[0]
            beam((a, y_back, awning_z(a, y_back) + 0.004), (a, yF, awning_z(a, yF) + 0.004), 0.011, "Lona_Costura", 4)
            beam((a, yF, awning_z(a, yF) + 0.004), (a, y_front, awning_z(a, y_front) + 0.004), 0.011, "Lona_Costura", 4)
    # Los costados: un ruedo derecho, de la franja de la punta
    for (x, mat) in ((x0 + 0.01, "Lona_Roja"), (x1 - 0.01, "Lona_Crema" if STALL_STRIPES % 2 == 0 else "Lona_Roja")):
        pts = []
        for k in range(6):
            y = y_back + (y_front - y_back) * k / 5
            pts.append((y, awning_z(x, y) - 0.02))
        for k in range(5, -1, -1):
            y = y_back + (y_front - y_back) * k / 5
            pts.append((y, awning_z(x, y) - 0.15))
        n = len(pts)
        verts = [(x - 0.012, yy, zz) for yy, zz in pts] + [(x + 0.012, yy, zz) for yy, zz in pts]
        faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        o = mesh_obj("Toldo", verts, faces, "Lona_Roja"); o.data.materials.clear(); o.data.materials.append(MR(mat)); _fix_normals(o)

def stall_posts(rnd, braces=True):
    """Los cuatro postes sobre su piedra, las vigas de arriba, los largueros de los costados y los jabalcones."""
    W = STALL_W
    yF, yB = _beam_y()
    for (x, y, h) in ((-W / 2 + 0.1, yF, STALL_HF), (W / 2 - 0.1, yF, STALL_HF), (-W / 2 + 0.1, yB, STALL_HB), (W / 2 - 0.1, yB, STALL_HB)):
        box((0.27, 0.25, 0.1), (x, y, 0.03), "Piedra" if rnd.random() < 0.5 else "Piedra_Osc", rot=(0, 0, rnd.uniform(-0.4, 0.4)))
        box((0.14, 0.14, h), (x, y, h / 2 + 0.05), "Poste", rot=(0, 0, rnd.uniform(-0.06, 0.06)))
        box((0.17, 0.17, 0.05), (x, y, h + 0.04), "Madera_Osc")   # el tope
        if braces:   # los jabalcones: del poste a la viga y al larguero
            sx = 1 if x < 0 else -1
            beam((x, y, h - 0.5), (x + sx * 0.42, y, h - 0.06), 0.035, "Madera", 5)
            sy = 1 if y < 0 else -1
            beam((x, y, h - 0.45), (x, y + sy * 0.38, h - 0.06 + (0.05 if y < 0 else -0.05)), 0.032, "Madera", 5)
    for (y, h) in ((yF, STALL_HF), (yB, STALL_HB)):   # un poco abajo de la punta de los postes: la panza de la lona no las deja asomar
        box((W + 0.12, 0.13, 0.12), (0, y, h - 0.06), "Madera_Osc")
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        beam((x, yF, STALL_HF + 0.02), (x, yB, STALL_HB + 0.02), 0.055, "Madera", 6)
    for x in STALL_RAFTERS:   # las varas del toldo, que sobresalen adelante
        y_end = -STALL_D / 2 - 0.3
        beam((x, yB + 0.1, awning_z(x, yB + 0.1) - 0.065), (x, y_end, awning_z(x, y_end) - 0.06), 0.028, "Madera", 5)

def stall_counter(rnd, finished=True):
    """El mostrador de tablas (panel 1): la cara de adelante de tablas paradas en tres tonos con dos
    travesaños, los costados, la tapa gastada que sobresale y el estante de atrás. A medio hacer (el
    armazón), sin la mitad de las tablas de adelante."""
    cw, cd, ch = STALL_COUNTER
    n = 8
    tones = ["Tabla", "Tabla_Media", "Tabla_Osc"]
    for i in range(n):
        if not finished and i % 2: continue
        w = cw / n
        h = ch - 0.08 + rnd.uniform(-0.03, 0.0)
        box((w - 0.014, 0.045, h), (-cw / 2 + (i + 0.5) * w, STALL_COUNTER_Y - cd / 2, h / 2 + 0.02), tones[rnd.randrange(3)], rot=(rnd.uniform(-0.01, 0.01), 0, 0))
    for z in (0.22, 0.68):
        box((cw - 0.02, 0.035, 0.075), (0, STALL_COUNTER_Y - cd / 2 - 0.04, z), "Madera_Osc")
    for x in (-cw / 2, cw / 2):
        box((0.06, cd, ch - 0.04), (x, STALL_COUNTER_Y, (ch - 0.04) / 2), "Madera_Osc")
        box((0.08, 0.08, ch - 0.02), (x, STALL_COUNTER_Y + cd / 2 - 0.04, (ch - 0.02) / 2), "Poste")   # el pie de atrás
    if finished:
        for k, (y, mat) in enumerate(((-0.21, "Mostrador_Gastado"), (0.0, "Mostrador"), (0.21, "Mostrador_Gastado"))):
            box((cw + 0.16 - 0.03 * k, 0.205, 0.055), (0.01 * k, STALL_COUNTER_Y + y, ch), mat)
        box((cw - 0.1, 0.28, 0.035), (0, STALL_COUNTER_Y + cd / 2 - 0.16, 0.42), "Tabla_Media")   # el estante de atrás
    else:
        for y in (-0.21, 0.21):
            box((cw + 0.16, 0.205, 0.055), (0, STALL_COUNTER_Y + y, ch), "Mostrador")

def balance(x, y, z):
    """La balanza de platillos sobre el mostrador (de bronce, con su pie de madera)."""
    box((0.12, 0.1, 0.03), (x, y, z + 0.015), "Madera_Osc")
    beam((x, y, z + 0.03), (x, y, z + 0.36), 0.012, "Bronce", 5)
    beam((x - 0.17, y, z + 0.35), (x + 0.17, y, z + 0.35), 0.009, "Bronce", 4)
    for sx in (-1, 1):
        for dy in (-0.035, 0.035):
            beam((x + sx * 0.17, y, z + 0.35), (x + sx * 0.17, y + dy, z + 0.16), 0.004, "Bronce", 3)
        cyl(0.065, 0.02, (x + sx * 0.17, y, z + 0.15), "Bronce", verts=8)

def basket(loc, rnd, fill=None, r=0.2, h=0.18):
    """Un canasto de mimbre trenzado: varas paradas en dos tonos, dos aros y el borde; `fill`:
    [(material, cuántos, radio)] lo que lleva adentro, en montón (el nabo con su hoja y su raíz, la
    manzana con su cabito)."""
    x, y, z = loc
    k_sl = 12
    for i in range(k_sl):
        a = i * math.tau / k_sl
        p0 = (x + math.cos(a) * r * 0.82, y + math.sin(a) * r * 0.82, z + 0.01)
        p1 = (x + math.cos(a) * r, y + math.sin(a) * r, z + h)
        beam(p0, p1, r * 0.17, "Mimbre" if i % 2 else "Mimbre_Osc", 4)
    cyl(r * 0.85, 0.02, (x, y, z + 0.012), "Mimbre_Osc", verts=k_sl)
    for dz, rr in ((h * 0.45, r * 0.93), (h, r * 1.03)):
        bpy.ops.mesh.primitive_torus_add(major_radius=rr, minor_radius=0.016, major_segments=k_sl, minor_segments=4, location=(x, y, z + dz))
        act().data.materials.append(M("Mimbre_Osc"))
    if not fill: return
    k = 0
    for (mat, n, rr) in fill:
        for i in range(n):
            a = rnd.uniform(0, math.tau); d = rnd.uniform(0, r * 0.55)
            loc2 = (x + math.cos(a) * d, y + math.sin(a) * d, z + h * 0.8 + rr * 0.5 + (k // 5) * rr * 0.7)
            produce(mat, loc2, rr, rnd)
            k += 1

def produce(mat, loc, rr, rnd):
    """Una cosa de comer: nabo (morado con la raíz blanca y la hoja), manzana (con brillo y cabito), haba."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rr, location=loc)
    o = act(); o.data.materials.append(MR(mat))
    if mat == "Nabo":
        o.scale = (1.0, 1.0, 0.9)
        bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=rr * 0.55, depth=rr * 1.1, location=(loc[0], loc[1], loc[2] - rr * 0.95), rotation=(math.pi, 0, 0))
        act().data.materials.append(M("Nabo_Blanco"))
        for s in (-1, 1):
            box((0.025, 0.012, 0.12), (loc[0] + s * 0.02, loc[1], loc[2] + rr + 0.05), "Hoja", rot=(rnd.uniform(-0.2, 0.2), s * 0.35, 0))
    elif mat in ("Manzana_Lustre", "Manzana_Verde"):
        box((0.008, 0.008, 0.03), (loc[0], loc[1], loc[2] + rr + 0.008), "Tallo")

def cheese(loc, rnd, r=0.14, cut=True):
    """Una rueda de queso con su corteza; `cut`: con la cuña sacada (se ve la pasta)."""
    x, y, z = loc
    cyl(r, 0.11, (x, y, z + 0.055), "Queso", verts=12)
    cyl(r + 0.004, 0.02, (x, y, z + 0.01), "Queso_Corteza", verts=12)
    cyl(r + 0.004, 0.02, (x, y, z + 0.1), "Queso_Corteza", verts=12)
    if cut:
        box((r * 0.9, 0.02, 0.1), (x + r * 0.3, y - r * 0.5, z + 0.055), "Queso_Corte", rot=(0, 0, rnd.uniform(-0.3, 0.3)))

def sack(loc, rnd, top=None, h=0.55, r=0.2):
    """Una bolsa de arpillera parada y abierta, con el ruedo doblado y, arriba, lo que guarda."""
    x, y, z = loc
    bpy.ops.mesh.primitive_uv_sphere_add(segments=9, ring_count=6, radius=r, location=(x, y, z + h * 0.42))
    o = act(); o.scale = (1.0, 0.95, h / (2 * r) * 1.05); o.data.materials.append(M("Arpillera" if rnd.random() < 0.6 else "Arpillera_Osc"))
    bpy.ops.mesh.primitive_torus_add(major_radius=r * 0.82, minor_radius=0.035, major_segments=9, minor_segments=4, location=(x, y, z + h * 0.82))
    act().data.materials.append(M("Arpillera_Osc"))
    if top:
        mat, n, rr = top
        for i in range(n):
            a = i * 2.4; d = (0.04 + 0.03 * (i % 3))
            produce(mat, (x + math.cos(a) * d * 1.7, y + math.sin(a) * d * 1.7, z + h * 0.84 + rr * 0.6 + (i // 5) * rr), rr, rnd)

def loaves(x, y, z, rnd, n=3):
    for k in range(n):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.085, location=(x + k * 0.16, y + rnd.uniform(-0.03, 0.03), z + 0.05))
        o = act(); o.scale = (1.35, 0.95, 0.62); o.rotation_euler = (0, 0, rnd.uniform(-0.3, 0.3)); o.data.materials.append(M("Pan"))
        for s in (-0.04, 0.04):   # los cortes de arriba
            box((0.012, 0.11, 0.012), (x + k * 0.16 + s, y, z + 0.1), "Madera_Osc", rot=(0, 0, rnd.uniform(-0.3, 0.3)))

def biscuit_board(x, y, z, rnd):
    """Una tabla con galletas de barco apiladas."""
    box((0.26, 0.17, 0.03), (x, y, z + 0.015), "Madera")
    for k in range(6):
        box((0.075, 0.075, 0.022), (x - 0.075 + (k % 3) * 0.075, y - 0.035 + (k // 3) * 0.07, z + 0.04 + (k % 2) * 0.022), "Galleta", rot=(0, 0, rnd.uniform(-0.3, 0.3)))

def firewood_bundle(x, y, row, rnd, r=0.075, length=0.82):
    """Un atado de leña acostado a lo largo de Y: siete cuñas en racimo y dos sogas (el atado que lleva
    el mercader a la espalda; panel 3 de la referencia). `row`: en qué piso de la pila va."""
    z = 0.17 + row * 0.3
    for (dx, dz) in ((0, 0), (0.1, 0.0), (-0.1, 0.0), (0.05, 0.09), (-0.05, 0.09), (0.05, -0.08), (-0.05, -0.08)):
        salmar_lena.wedge(M, (x + dx, y + rnd.uniform(-0.03, 0.03), z + dz), rnd.uniform(-0.03, 0.03), length * rnd.uniform(0.92, 1.0), r, rnd.uniform(0, math.tau), rnd)
    for dy in (-length * 0.28, length * 0.28):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.17, minor_radius=0.013, major_segments=12, minor_segments=4, location=(x, y + dy, z), rotation=(math.radians(90), 0, 0))
        act().data.materials.append(M("Soga"))

def hang_fish(x, y, z, rnd):
    """Un pescado entero colgado de la cola con su piolín, plateado con el lomo oscuro (panel 1; el
    abierto y salado, de canto, se leía como una tabla rosada)."""
    beam((x, y, z), (x, y, z - 0.1), 0.006, "Soga", 3)
    fish((x, y, z - 0.31), rnd.uniform(-0.4, 0.4), 0.95, hang=True)

def back_table(rnd):
    """La mesa del fondo, entre los postes de atrás: donde el mercader tiene lo que no entra en el mostrador."""
    yB = _beam_y()[1]
    y = yB - 0.16
    box((1.7, 0.34, 0.05), (0.0, y, 0.78), "Tabla")
    for x in (-0.78, 0.78):
        for dy in (-0.12, 0.12):
            box((0.06, 0.06, 0.76), (x, y + dy, 0.38), "Madera_Osc")
    box((1.6, 0.04, 0.05), (0.0, y, 0.25), "Madera_Osc")   # el travesaño de abajo
    return y

def crate(loc, rnd, fill=None):
    """Un cajón de tablas con lo que lleva arriba."""
    x, y, z = loc
    for dz in (0.05, 0.15):
        for (dx, dy, sx, sy) in ((0, -0.16, 0.44, 0.03), (0, 0.16, 0.44, 0.03), (-0.21, 0, 0.03, 0.3), (0.21, 0, 0.03, 0.3)):
            box((sx, sy, 0.085), (x + dx, y + dy, z + dz), "Tabla" if rnd.random() < 0.5 else "Tabla_Media")
    box((0.42, 0.3, 0.02), (x, y, z + 0.01), "Tabla_Osc")
    if fill:
        mat, n, rr = fill
        for i in range(n):
            produce(mat, (x - 0.13 + (i % 4) * 0.087, y - 0.07 + (i // 4) * 0.075, z + 0.17 + (i % 3) * 0.012), rr, rnd)

def market_stall():
    rnd = random.Random(41)
    W, D = STALL_W, STALL_D
    yF, yB = _beam_y()
    stall_posts(rnd)
    stall_awning()
    stall_counter(rnd)
    cw, cd, ch = STALL_COUNTER
    top = ch + 0.03
    cy = STALL_COUNTER_Y
    foot = cy - cd / 2 - 0.22   # al pie del mostrador, adelante (adentro del margen que no se camina)
    hang_y, hang_z = yF + 0.03, STALL_HF - 0.12   # los pescados cuelgan de la viga de adelante, a los costados (panel 1)
    # Siempre: la balanza, un canasto vacío adelante a la izquierda, la mesa del fondo y el banquito del mercader
    balance(0.8, cy + 0.02, top)
    basket((-1.3, -D / 2 - 0.45, 0.0), rnd, r=0.17, h=0.16)
    ty = back_table(rnd)
    box((0.3, 0.3, 0.04), (0.78, 0.45, 0.45), "Tabla_Media")
    for (dx, dy) in ((-0.11, -0.11), (0.11, -0.11), (-0.11, 0.11), (0.11, 0.11)):
        beam((0.78 + dx, 0.45 + dy, 0.0), (0.78 + dx * 0.8, 0.45 + dy * 0.8, 0.44), 0.02, "Madera_Osc", 4)
    # La comida, en tres niveles (panel 1: casi vacío, a medias, lleno): en el mostrador, colgada, al pie,
    # en la mesa del fondo y a la izquierda
    def food1():   # casi vacío: un canasto con tres nabos en el mostrador, uno suelto y otro en el suelo
        basket((-0.62, cy, top), rnd, [("Nabo", 3, 0.065)], r=0.18, h=0.15)
        produce("Nabo", (-0.93, cy - 0.17, top + 0.05), 0.06, rnd)
        produce("Nabo", (-1.05, -D / 2 - 0.5, 0.055), 0.06, rnd)
    _level("Nivel_comida_1", food1)
    def food2():   # a medias: manzanas y un queso arriba, dos pescados colgados, nabos al pie y en el fondo
        basket((-0.2, cy + 0.04, top), rnd, [("Manzana_Lustre", 8, 0.05), ("Manzana_Verde", 2, 0.048)], r=0.19, h=0.15)
        cheese((0.22, cy - 0.12, top), rnd, r=0.14)
        for x in (-1.0, 0.98): hang_fish(x, hang_y, hang_z, rnd)
        basket((-0.55, foot, 0.0), rnd, [("Nabo", 8, 0.065)], r=0.24, h=0.22)
        crate((-0.45, ty, 0.805), rnd, ("Nabo", 8, 0.06))
        basket((-1.7, -0.7, 0.0), rnd, [("Haba", 14, 0.035)], r=0.22, h=0.2)
    _level("Nivel_comida_2", food2)
    def food3():   # lleno: quesos apilados, pan, galletas, más pescado, canastos al pie, las bolsas y el fondo lleno
        cheese((0.4, cy + 0.15, top), rnd, r=0.12, cut=False)
        cheese((0.39, cy + 0.15, top + 0.11), rnd, r=0.1, cut=False)
        loaves(-0.93, cy + 0.14, top, rnd, n=1)
        biscuit_board(0.04, cy + 0.17, top, rnd)
        for x in (-0.78, 0.78): hang_fish(x, hang_y, hang_z, rnd)
        basket((0.3, foot, 0.0), rnd, [("Manzana_Lustre", 8, 0.052), ("Manzana_Verde", 4, 0.05)], r=0.24, h=0.22)
        basket((0.85, foot - 0.04, 0.0), rnd, [("Nabo", 6, 0.065)], r=0.21, h=0.2)
        sack((-1.78, -0.05, 0.0), rnd, ("Manzana_Lustre", 7, 0.055), h=0.66, r=0.23)
        sack((-1.66, 0.5, 0.0), rnd, ("Haba", 12, 0.034), h=0.58, r=0.21)
        crate((0.4, ty, 0.805), rnd, ("Manzana_Verde", 8, 0.05))
        for k in range(2): cheese((-0.05 + k * 0.03, ty, 0.805 + k * 0.11), rnd, r=0.12, cut=False)
    _level("Nivel_comida_3", food3)
    # La leña, en atados, a la derecha: uno, tres (dos y uno encima) y seis (tres, dos y uno)
    bx, by = W / 2 + 0.28, 0.42
    spots = [(bx, by, 0), (bx + 0.3, by, 0), (bx + 0.15, by, 1), (bx + 0.6, by, 0), (bx + 0.45, by, 1), (bx + 0.3, by, 2)]
    for lv, (a, b) in enumerate(((0, 1), (1, 3), (3, 6)), start=1):
        _level("Nivel_lena_%d" % lv, lambda a=a, b=b: [firewood_bundle(spots[i][0], spots[i][1], spots[i][2], rnd) for i in range(a, b)])
    # El agua, adelante a la derecha: un balde, dos, y el barril con otro balde
    _level("Nivel_agua_1", lambda: bucket((W / 2 + 0.3, -0.85, 0.0), rnd))
    _level("Nivel_agua_2", lambda: bucket((W / 2 + 0.62, -1.08, 0.0), rnd))
    def water3():
        barrel((W / 2 + 0.6, -0.42, 0.0), rnd, salt=False)
        cyl(0.23, 0.02, (W / 2 + 0.6, -0.42, 0.61), "Agua", verts=10)   # el agua del barril
        bucket((W / 2 + 0.25, -1.3, 0.0), rnd)
    _level("Nivel_agua_3", water3)
    # Mientras se levanta (panel 2, el paso 3): la escalera apoyada adelante y las tablas que sobran
    def scaffold():
        ladder((W / 2 - 0.35, -D / 2 - 0.62, 0.0), (W / 2 - 0.35, yF - 0.08, STALL_HF + 0.05), 0.42, 6)
        for k in range(2):
            box((1.3, 0.16, 0.04), (-0.4 + k * 0.1, -D / 2 - 0.85 - k * 0.2, 0.02 + k * 0.04), "Tabla", rot=(0, 0, rnd.uniform(-0.15, 0.15)))
    _level("Andamio", scaffold)

def market_stall_frame():
    """El puesto en obra (panel 2, el paso 2): los postes sobre sus piedras, las vigas, los jabalcones y
    las varas del toldo todavía sin la lona, el mostrador a medio entablar, la lona enrollada y la madera
    que espera en el suelo."""
    rnd = random.Random(42)
    W, D = STALL_W, STALL_D
    stall_posts(rnd)
    stall_counter(rnd, finished=False)
    for k in range(3):   # tablas, esperando
        box((1.5, 0.17, 0.04), (0.2, -D / 2 - 0.75 - k * 0.04, 0.02 + k * 0.042), "Tabla" if k % 2 else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.08, 0.08)))
    for k, (x, z) in enumerate(((0.0, 0.13), (0.26, 0.13), (0.13, 0.36))):   # dos troncos y uno encima
        log_y(-0.6, 0.6, W / 2 + 0.55 + x, z, 0.12, rnd)
    n = 8   # la lona enrollada, esperando: las franjas se ven como anillos a lo largo del rollo
    for k in range(n):
        cyl(0.12, 1.6 / n, (-0.8 + (k + 0.5) * 1.6 / n - 0.5, -D / 2 - 1.15, 0.12), "Lona_Roja" if k % 2 == 0 else "Lona_Crema", verts=10, rot=(0, math.pi / 2, 0))
        MR("Lona_Roja"); MR("Lona_Crema")
    for x in (-1.15, -0.15):   # las dos sogas que lo atan
        bpy.ops.mesh.primitive_torus_add(major_radius=0.125, minor_radius=0.012, major_segments=10, minor_segments=4, location=(x, -D / 2 - 1.15, 0.12), rotation=(0, math.pi / 2, 0))
        act().data.materials.append(M("Soga"))

PIECES = {"choza": hut, "armazon_choza": hut_frame, "deposito": storage_yard, "obra": site_marker,
    "lenador": woodcutter, "recolectora": forager, "lenera": firewood_shed, "pescador": fisher_hut, "muelle": pier, "salina": salt_works,
    "granero": granary, "armazon_granero": granary_frame, "pozo_aldea": village_well, "armazon_pozo": well_frame, "saladero": salting_house,
    "granja": farmhouse, "armazon_granja": farmhouse_frame, "corral": ox_pen, "armazon_corral": ox_pen_frame,
    "puesto": market_stall, "armazon_puesto": market_stall_frame}

def finalize(name):
    """Junta todo en una malla, salvo lo que el juego prende y apaga por su nombre ("Luz")."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:   # lo que el juego prende y apaga: la ventana ("Luz") y las caras de los estanques
        key = "Luz" if o.name.startswith("Luz") else (o.name.split(".")[0] if o.name.startswith("Estanque_") or o.name.startswith("Nivel_") or o.name.startswith("Andamio") else name)
        groups.setdefault(key, []).append(o)
    tris = 0
    dims = (0, 0, 0)
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act(); p.name = key
        bpy.ops.object.shade_flat()
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
        if key == name: dims = tuple(p.dimensions)
    print("OBRAS", name, "triangulos", tris, "tamaño %.2f x %.2f x %.2f" % dims)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    reset()
    xs = {"obra": (-6.5, 0), "armazon_choza": (0, 0), "choza": (6.0, 0), "deposito": (12.5, 0), "lenador": (19.5, 0), "recolectora": (25.5, 0), "lenera": (31.0, 0), "granero": (37.0, 0), "pozo_aldea": (42.0, 0)}
    for n, (x, y) in xs.items():
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x += x; o.location.y += y
    bpy.ops.mesh.primitive_plane_add(size=120, location=(9, 0, 0))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.15, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 30; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (12.5, -31.0, 15.0); co.rotation_euler = (Vector((12.5, 0.0, 1.0)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 1800; sc.render.resolution_y = 800
    sc.render.filepath = os.path.join(OUT, "obras_render.png"); bpy.ops.render.render(write_still=True)

ONLY = [a for a in argv[1:] if a in PIECES]   # sólo esas piezas (p. ej. "granja armazon_granja")
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
