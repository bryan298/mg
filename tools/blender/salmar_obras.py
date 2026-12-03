# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · las obras (paso 9.2 de docs/ALDEANOS.md), según la referencia del usuario
#  (docs/referencias/fase9/obras_9.2.jpg, 3-dic)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_obras.py -- <carpeta_salida> [render]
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
#  - recolectora:    la choza de la recolectora (paso 9.3): redonda, de varas tejidas, techo
#                    cónico de paja, canastas con bayas, hongos y hierbas y un secadero; la
#                    pila de bayas la pone el juego a la derecha
#  Facetado, origen en la base, metros reales, como tools/blender/salmar_campamento.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, random, os, sys
from mathutils import Vector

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
    "Hierba_Seca": (0.56, 0.58, 0.28), "Tablilla": (0.55, 0.40, 0.24),
}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.9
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

PIECES = {"choza": hut, "armazon_choza": hut_frame, "deposito": storage_yard, "obra": site_marker,
    "lenador": woodcutter, "recolectora": forager}

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obs) > 1: bpy.ops.object.join()
    p = act(); p.name = name
    bpy.ops.object.shade_flat()
    tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("OBRAS", name, "triangulos", tris, "tamaño %.2f x %.2f x %.2f" % tuple(p.dimensions))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    reset()
    xs = {"obra": (-6.5, 0), "armazon_choza": (0, 0), "choza": (6.0, 0), "deposito": (12.5, 0), "lenador": (19.5, 0), "recolectora": (25.5, 0)}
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
    co.location = (9.5, -27.0, 14.0); co.rotation_euler = (Vector((9.5, 0.0, 1.0)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = 1800; sc.render.resolution_y = 800
    sc.render.filepath = os.path.join(OUT, "obras_render.png"); bpy.ops.render.render(write_still=True)

for n, fn in PIECES.items():
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
