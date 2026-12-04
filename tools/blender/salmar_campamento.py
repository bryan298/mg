# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el campamento del arranque (paso 8.1 de docs/ALDEANOS.md, 2-dic)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_campamento.py -- <carpeta_salida> [render]
#
#  Como en Manor Lords: los náufragos llegan sin casa, arman CARPAS y dejan lo que salvaron en
#  PILAS en el suelo; el agua sale de un POZO.
#  - carpa:          a dos aguas, de lona de vela, con la entrada abierta mirando a +Z (Godot)
#  - pila_galleta:   sacos de galleta de barco sobre una lona
#  - pila_pescado:   pescado salado tendido sobre la lona y colgado de un palo
#  - pila_queso:     hormas de queso apiladas
#  - pila_manzanas:  un montón de manzanas y un canasto
#  - pozo:           pozo viejo de piedra (de los Fareros), con armazón, manivela y balde
#  Todo facetado (flat), origen en la base, metros reales. Colores en sRGB → lineal. El frente
#  de cada pieza va hacia −Y de Blender (= +Z en Godot, como la gente).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import salmar_lena   # la leña partida (paso 11a): la comparte con salmar_obras.py
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv

PALETTE = {
    "Lona": (0.80, 0.74, 0.60), "Lona_Sombra": (0.69, 0.62, 0.49), "Lona_Remiendo": (0.62, 0.51, 0.37),
    "Lona_Suelo": (0.56, 0.48, 0.36),
    "Hueco": (0.10, 0.08, 0.07), "Madera": (0.50, 0.35, 0.21), "Madera_Osc": (0.34, 0.23, 0.14),
    "Soga": (0.62, 0.52, 0.36), "Saco": (0.66, 0.54, 0.36), "Saco_Osc": (0.55, 0.44, 0.28),
    "Galleta": (0.86, 0.72, 0.47), "Pescado": (0.66, 0.68, 0.66), "Pescado_Lomo": (0.40, 0.45, 0.46),
    "Queso": (0.93, 0.76, 0.36), "Queso_Corteza": (0.74, 0.50, 0.21), "Manzana": (0.74, 0.18, 0.14),
    "Manzana_Verde": (0.55, 0.66, 0.22), "Canasto": (0.58, 0.43, 0.24),
    "Piedra": (0.78, 0.72, 0.62), "Piedra_Osc": (0.64, 0.58, 0.50), "Agua": (0.12, 0.22, 0.24),
    "Hierro": (0.25, 0.24, 0.24), "Corteza": (0.42, 0.29, 0.18), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Baya": (0.55, 0.12, 0.22), "Baya_Clara": (0.30, 0.18, 0.45), "Hoja": (0.34, 0.48, 0.20),
    "Lena_Corte": (0.86, 0.72, 0.50), "Lena_Cara": (0.76, 0.56, 0.33), "Corteza_Osc": (0.33, 0.21, 0.12),
    "Sal": (0.95, 0.96, 0.94), "Sal_Sombra": (0.82, 0.87, 0.90), "Arpillera": (0.70, 0.58, 0.40), "Arpillera_Osc": (0.58, 0.46, 0.30),
    "Nabo": (0.93, 0.90, 0.86), "Nabo_Morado": (0.56, 0.20, 0.48), "Hoja_Nabo": (0.30, 0.52, 0.18), "Habas": (0.26, 0.16, 0.10),
    "Gavilla": (0.86, 0.64, 0.24), "Espiga": (0.93, 0.72, 0.26), "Grano": (0.86, 0.68, 0.32),
    "Lino": (0.60, 0.66, 0.56), "Lino_Osc": (0.50, 0.57, 0.47), "Lino_Cabeza": (0.62, 0.55, 0.34),
}
DOUBLE_SIDED = {"Lona", "Lona_Sombra", "Lona_Remiendo", "Lona_Suelo"}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.9
    m.use_backface_culling = n not in DOUBLE_SIDED
    MATS[n] = m
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

def cyl(r, depth, loc, mat, verts=8, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat))
    return o

def ico(r, loc, mat, sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = act(); o.data.materials.append(M(mat))
    return o

def mesh_obj(name, verts, faces, mat):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def cloth(w, d, loc=(0, 0, 0), mat="Lona_Suelo", seed=1):
    """Una lona tirada en el suelo, con las puntas un poco levantadas."""
    rnd = random.Random(seed)
    x, y, z = loc
    vs = [(x - w / 2 + rnd.uniform(-0.06, 0.06), y - d / 2 + rnd.uniform(-0.06, 0.06), z + 0.03 + rnd.uniform(0, 0.04)),
          (x + w / 2 + rnd.uniform(-0.06, 0.06), y - d / 2 + rnd.uniform(-0.06, 0.06), z + 0.03 + rnd.uniform(0, 0.04)),
          (x + w / 2 + rnd.uniform(-0.06, 0.06), y + d / 2 + rnd.uniform(-0.06, 0.06), z + 0.03 + rnd.uniform(0, 0.04)),
          (x - w / 2 + rnd.uniform(-0.06, 0.06), y + d / 2 + rnd.uniform(-0.06, 0.06), z + 0.03 + rnd.uniform(0, 0.04)),
          (x, y, z + 0.02)]
    return mesh_obj("lona", vs, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], mat)

# ── La carpa ─────────────────────────────────────────────────────────────
def tent():
    W, L, H = 2.5, 3.0, 1.75
    f, b = -L / 2, L / 2          # frente (−Y) y fondo (+Y)
    # Las dos aguas y el fondo cerrado
    mesh_obj("techo_izq", [(-W / 2, f, 0), (0, f, H), (0, b, H), (-W / 2, b, 0)], [(0, 1, 2, 3)], "Lona")
    mesh_obj("techo_der", [(W / 2, f, 0), (W / 2, b, 0), (0, b, H), (0, f, H)], [(0, 1, 2, 3)], "Lona_Sombra")
    mesh_obj("fondo", [(-W / 2, b, 0), (0, b, H), (W / 2, b, 0)], [(0, 1, 2)], "Lona_Sombra")
    # Adentro, oscuro: se ve la entrada abierta
    mesh_obj("adentro", [(-W / 2 + 0.25, f + 0.35, 0.01), (0, f + 0.35, H - 0.2), (W / 2 - 0.25, f + 0.35, 0.01)], [(0, 1, 2)], "Hueco")
    # Las dos solapas de la entrada, abiertas hacia afuera
    mesh_obj("solapa_izq", [(-W / 2, f, 0), (0, f, H), (-0.55, f - 0.55, 0.05)], [(0, 1, 2)], "Lona")
    mesh_obj("solapa_der", [(W / 2, f, 0), (0.55, f - 0.55, 0.05), (0, f, H)], [(0, 1, 2)], "Lona")
    # Un remiendo en el agua de la izquierda (es lona de una vela)
    mesh_obj("remiendo", [(-W / 2 * 0.72, 0.1, H * 0.29), (-W / 2 * 0.42, 0.1, H * 0.59), (-W / 2 * 0.42, 0.8, H * 0.59), (-W / 2 * 0.72, 0.8, H * 0.29)], [(0, 1, 2, 3)], "Lona_Remiendo")
    # Palos y cumbrera
    for y in (f - 0.02, b + 0.02):
        box((0.08, 0.08, H + 0.15), (0, y, (H + 0.15) / 2), "Madera")
    box((0.07, L + 0.3, 0.07), (0, 0, H + 0.03), "Madera_Osc")
    # Vientos y estacas
    for (x, y) in ((-W / 2 - 0.5, f - 0.35), (W / 2 + 0.5, f - 0.35), (-W / 2 - 0.5, b + 0.35), (W / 2 + 0.5, b + 0.35)):
        box((0.06, 0.06, 0.25), (x, y, 0.1), "Madera_Osc")
    for (x0, y0, x1, y1) in ((0, f - 0.02, 0, f - 0.9), (0, b + 0.02, 0, b + 0.9)):
        a = Vector((x0, y0, H + 0.1)); c = Vector((x1, y1, 0.05)); m = (a + c) / 2; d = c - a
        bpy.ops.mesh.primitive_cylinder_add(vertices=4, radius=0.015, depth=d.length, location=m)
        o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M("Soga"))
        box((0.06, 0.06, 0.25), (x1, y1, 0.1), "Madera_Osc")

# ── Las pilas de lo salvado ──────────────────────────────────────────────
def sack(loc, rot, s=1.0, mat="Saco"):
    o = box((0.55 * s, 0.38 * s, 0.32 * s), loc, mat, rot=rot)
    bpy.ops.object.modifier_add(type="BEVEL"); o.modifiers[-1].width = 0.08 * s; o.modifiers[-1].segments = 1
    bpy.ops.object.modifier_apply(modifier=o.modifiers[-1].name)
    box((0.12 * s, 0.12 * s, 0.1 * s), (loc[0] + 0.3 * s * math.cos(rot[2]), loc[1] + 0.3 * s * math.sin(rot[2]), loc[2]), "Soga", rot=rot)   # la boca atada
    return o

def pile_biscuit():
    cloth(1.7, 1.5, seed=3)
    for (x, y, z, r) in ((-0.35, -0.2, 0.2, 0.2), (0.3, -0.25, 0.2, -0.3), (0.0, 0.3, 0.2, 1.4), (-0.05, -0.02, 0.48, 0.6)):
        sack((x, y, z), (0, 0, r), mat="Saco" if z < 0.3 else "Saco_Osc")
    # Un saco abierto, con galleta a la vista
    sack((0.55, 0.35, 0.18), (0, 0, 2.2), 0.9)
    for k in range(5):
        box((0.12, 0.12, 0.03), (0.72 + 0.06 * k, 0.05 + 0.04 * (k % 2), 0.06 + 0.02 * k), "Galleta", rot=(0.2, 0.1, k))

def fish(loc, yaw, s=1.4, hang=False):
    """Un pescado salado, abierto y chato: un rombo largo con la cola en V."""
    x, y, z = loc
    L, W, T = 0.36 * s, 0.11 * s, 0.025 * s
    vs = [(-L / 2, 0, 0), (0, -W / 2, 0), (L * 0.32, 0, 0), (0, W / 2, 0), (0, 0, T), (0, 0, -T * 0.4),
          (L * 0.32, 0, 0), (L / 2 + 0.03 * s, -W * 0.45, 0), (L / 2 + 0.03 * s, W * 0.45, 0)]
    faces = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5), (6, 7, 8)]
    o = mesh_obj("pez", vs, faces, "Pescado")
    o.data.polygons[0].material_index = 0
    o.data.materials.append(M("Pescado_Lomo"))
    for k in (1, 2):
        o.data.polygons[k].material_index = 1   # el lomo, más oscuro
    if hang:
        o.rotation_euler = (math.pi / 2, math.pi / 2, yaw)
    else:
        o.rotation_euler = (0, 0, yaw)
    o.location = (x, y, z)
    return o

def pile_fish():
    cloth(1.6, 1.4, seed=5)
    rnd = random.Random(11)
    for i in range(4):
        for j in range(2):
            fish((-0.45 + i * 0.3, -0.32 + j * 0.5, 0.06), math.pi / 2 + rnd.uniform(-0.25, 0.25))
    # Un palo donde se secan colgados
    for x in (-0.6, 0.6):
        box((0.06, 0.06, 1.1), (x, 0.55, 0.55), "Madera")
    box((1.35, 0.06, 0.06), (0, 0.55, 1.08), "Madera_Osc")
    for k in range(4):
        fish((-0.42 + k * 0.28, 0.55, 0.86), 0.0, hang=True)
    # Un montón de sal gruesa
    ico(0.18, (0.55, -0.45, 0.06), "Lona", 1).scale = (1.0, 1.0, 0.45)

def pile_cheese():
    cloth(1.5, 1.4, seed=7)
    for (x, y, n) in ((-0.3, -0.15, 3), (0.32, 0.1, 2), (-0.1, 0.42, 1)):
        for k in range(n):
            cyl(0.24, 0.13, (x + 0.02 * k, y, 0.1 + k * 0.14), "Queso_Corteza", verts=10)
            cyl(0.2, 0.135, (x + 0.02 * k, y, 0.1 + k * 0.14), "Queso", verts=10)
    # Una horma cortada
    cyl(0.2, 0.13, (0.45, -0.38, 0.09), "Queso", verts=10)

def pile_apples():
    cloth(1.5, 1.5, seed=9)
    rnd = random.Random(4)
    for k in range(34):
        a = rnd.uniform(0, math.tau); r = rnd.uniform(0, 0.42) * (1.0 - k / 60)
        z = 0.08 + (0.42 - r) * 0.55
        ico(0.075, (r * math.cos(a) - 0.12, r * math.sin(a), z), "Manzana" if rnd.random() < 0.75 else "Manzana_Verde", 1)
    # Un canasto lleno
    cyl(0.25, 0.32, (0.5, 0.42, 0.17), "Canasto", verts=8)
    for k in range(6):
        ico(0.07, (0.42 + 0.06 * (k % 3), 0.38 + 0.07 * (k // 3), 0.36), "Manzana", 1)

# ── El pozo viejo ────────────────────────────────────────────────────────
def well():
    rnd = random.Random(2)
    R_out, R_in, H = 0.78, 0.5, 0.72
    n = 10
    for i in range(n):
        if i == 7: continue   # le falta una piedra: es viejo
        a0 = i * math.tau / n; a1 = (i + 1) * math.tau / n
        h = H + rnd.uniform(-0.08, 0.06)
        vs = []
        for (r, z) in ((R_in, 0), (R_out, 0), (R_out, h), (R_in, h)):
            vs += [(r * math.cos(a0 + 0.02), r * math.sin(a0 + 0.02), z), (r * math.cos(a1 - 0.02), r * math.sin(a1 - 0.02), z)]
        faces = [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0), (0, 2, 4, 6), (1, 7, 5, 3)]
        mesh_obj("piedra", vs, faces, "Piedra" if i % 2 == 0 else "Piedra_Osc")
    box((0.3, 0.22, 0.2), (R_out + 0.25, -0.2, 0.1), "Piedra_Osc", rot=(0.2, 0.1, 0.7))   # la piedra caída
    cyl(R_in, 0.04, (0, 0, 0.35), "Agua", verts=10)    # el agua, abajo
    # Armazón, manivela, soga y balde
    for x in (-0.62, 0.62):
        box((0.1, 0.1, 1.7), (x, 0, 0.85), "Madera")
    cyl(0.06, 1.3, (0, 0, 1.55), "Madera_Osc", verts=6, rot=(0, math.pi / 2, 0))
    box((0.05, 0.05, 0.3), (0.72, 0.12, 1.55), "Hierro", rot=(0.6, 0, 0))
    bpy.ops.mesh.primitive_cylinder_add(vertices=4, radius=0.012, depth=0.9, location=(0, 0, 1.1))
    act().data.materials.append(M("Soga"))
    cyl(0.12, 0.2, (0.0, 0.0, 0.62), "Madera", verts=8)
    cyl(0.125, 0.03, (0.0, 0.0, 0.66), "Hierro", verts=8)
    # Un techito de tablas, medio roto
    box((1.5, 0.55, 0.05), (0, -0.22, 1.82), "Madera_Osc", rot=(0.45, 0, 0))
    box((1.1, 0.45, 0.05), (0.15, 0.25, 1.8), "Madera", rot=(-0.5, 0.06, 0))

# ── Lo que se cosecha (paso 9.1): troncos, piedras y bayas ────────────────────
def log(loc, length, r, yaw):
    o = cyl(r, length, loc, "Corteza", verts=7, rot=(math.pi / 2, 0, yaw))
    for sgn in (-1, 1):   # las caras cortadas, claras
        d = Vector((math.cos(yaw + math.pi / 2), math.sin(yaw + math.pi / 2), 0)) * 0
        end = Vector(loc) + Vector((-math.sin(yaw), math.cos(yaw), 0)) * (length / 2 + 0.005) * sgn
        cyl(r * 0.92, 0.02, tuple(end), "Tronco_Corte", verts=7, rot=(math.pi / 2, 0, yaw))
    return o

def pile_logs():
    # Dos travesaños en el suelo y los troncos encima, en pirámide (de lado, mirando a +Z)
    for x in (-0.55, 0.55):
        box((0.14, 1.5, 0.12), (x, 0, 0.06), "Madera_Osc")
    rows = [(4, 0.0), (3, 0.0), (2, 0.0)]
    r = 0.16
    for k, (n, _) in enumerate(rows):
        for i in range(n):
            x = (i - (n - 1) / 2) * (2 * r + 0.02)
            log((x, 0, 0.12 + r + k * (2 * r - 0.04)), 1.9, r * (0.92 + 0.08 * ((i + k) % 2)), math.pi / 2)
    box((0.06, 0.06, 0.9), (0.95, 0.25, 0.45), "Madera", rot=(0.0, 0.25, 0))   # un hacha apoyada
    box((0.06, 0.22, 0.14), (1.05, 0.25, 0.86), "Hierro", rot=(0.0, 0.25, 0))

def pile_stones():
    rnd = random.Random(21)
    cloth(1.6, 1.4, seed=13)
    for k in range(9):
        a = rnd.uniform(0, math.tau); rr = rnd.uniform(0, 0.45)
        z = 0.14 if k < 6 else 0.36
        o = box((rnd.uniform(0.3, 0.45), rnd.uniform(0.25, 0.38), rnd.uniform(0.2, 0.28)), (rr * math.cos(a), rr * math.sin(a), z),
                "Piedra" if k % 3 else "Piedra_Osc", rot=(rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), rnd.uniform(0, 3)))
    box((0.05, 0.05, 0.8), (0.7, -0.4, 0.35), "Madera", rot=(0.4, 0.2, 0))   # un pico apoyado
    box((0.42, 0.05, 0.06), (0.75, -0.42, 0.72), "Hierro", rot=(0.4, 0.2, 0.3))

def pile_berries():
    cloth(1.4, 1.3, seed=17)
    rnd = random.Random(8)
    for (x, y) in ((-0.3, -0.15), (0.32, 0.12)):
        cyl(0.27, 0.3, (x, y, 0.16), "Canasto", verts=8)
        for k in range(9):
            a = rnd.uniform(0, math.tau); rr = rnd.uniform(0, 0.2)
            ico(0.05, (x + rr * math.cos(a), y + rr * math.sin(a), 0.32 + rnd.uniform(0, 0.05)), "Baya" if k % 3 else "Baya_Clara", 1)
    for k in range(10):   # unas sueltas y hojas sobre la lona
        a = rnd.uniform(0, math.tau); rr = rnd.uniform(0.35, 0.6)
        ico(0.045, (rr * math.cos(a), rr * math.sin(a), 0.07), "Baya", 1)
    for k in range(4):
        box((0.14, 0.07, 0.01), (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.45, 0.45), 0.06), "Hoja", rot=(0, 0, rnd.uniform(0, 3)))

def pile_firewood():
    """La leña (paso 11a, panel 2 de docs/referencias/fase11/lena_11a.jpg): cuñas partidas en
    siete capas cruzadas, un cuadro de 0,95 m, sobre dos travesaños para que no tome la humedad
    del suelo. Cada capa sale como su propio nodo (Capa_00 … Capa_06): el juego muestra tantas
    como atados haya (chica, a medias, llena), en vez de aplastar la pila."""
    rnd = random.Random(31)
    for x in (-0.33, 0.33):
        box((0.11, 0.98, 0.09), (x, 0, 0.045), "Madera_Osc")
    salmar_lena.crisscross(M, rnd, layers=7, size=0.95, per_layer=6, z0=0.2)

def pile_fresh_fish():
    """El pescado fresco (paso 11b, la referencia del usuario, panel 4): un cajón de tablas y, al
    lado, una canasta de mimbre. Los pescados van en capas (Capa_00 … Capa_03): el juego muestra
    tantas como corresponda a lo que hay (chica, a medias, llena), como la leña."""
    rnd = random.Random(41)
    for x in (-0.45, 0.45):   # el cajón: los lados, el frente y el fondo
        box((0.06, 0.9, 0.32), (x - 0.2, 0, 0.16), "Madera")
    for y in (-0.42, 0.42):
        box((0.84, 0.06, 0.3), (-0.2, y, 0.15), "Madera_Osc")
    box((0.84, 0.86, 0.05), (-0.2, 0, 0.03), "Madera_Osc")
    # La canasta, a la derecha: un cilindro abierto de mimbre con su borde
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.3, depth=0.36, location=(0.62, 0.05, 0.18), end_fill_type="NOTHING")
    o = act(); o.data.materials.append(M("Canasto"))
    for v in o.data.vertices:   # más ancha arriba
        if v.co.z > 0: v.co.x *= 1.15; v.co.y *= 1.15
    cyl(0.33, 0.05, (0.62, 0.05, 0.36), "Madera_Osc", verts=12)
    cyl(0.27, 0.03, (0.62, 0.05, 0.03), "Canasto", verts=12)
    def layer_fish(name, items):
        for (x, y, z, yaw) in items:
            f = fish((x, y, z), yaw, s=1.9)
            f.scale = (1.0, 1.0, 2.6)
            f.name = name
    caps = []
    for layer in range(3):   # en el cajón, tres capas
        items = []
        for k in range(4):
            items.append((-0.47 + k * 0.18 + rnd.uniform(-0.02, 0.02), rnd.uniform(-0.1, 0.1), 0.13 + layer * 0.075,
                          math.pi / 2 + rnd.uniform(-0.15, 0.15) + (math.pi if (k + layer) % 2 else 0)))
        caps.append(items)
    # y la canasta llena, encima de todo (la cuarta capa), con las colas para afuera
    caps.append([(0.62 + math.cos(a) * 0.1, 0.05 + math.sin(a) * 0.1, 0.36, a + rnd.uniform(-0.3, 0.3)) for a in (0.3, 1.9, 3.5, 5.0)])
    for k, items in enumerate(caps):
        layer_fish("Capa_%02d" % k, items)

def salt_heap(x, y, z, r, h, rnd, name):
    """Un montón de sal (panel 3 de la referencia): un cono facetado blanco, con la punta un poco corrida."""
    bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=r, radius2=0.0, depth=h, location=(x, y, z + h / 2))
    o = act(); o.data.materials.append(M("Sal"))
    for v in o.data.vertices:
        if v.co.z > 0: v.co.x += rnd.uniform(-0.04, 0.04); v.co.y += rnd.uniform(-0.04, 0.04)
        else: v.co.x *= rnd.uniform(0.9, 1.08); v.co.y *= rnd.uniform(0.9, 1.08)
    o.name = name
    for k in range(5):   # granos sueltos alrededor
        a = rnd.uniform(0, math.tau)
        g = box((0.05, 0.05, 0.02), (x + math.cos(a) * r * 1.05, y + math.sin(a) * r * 1.05, z + 0.01), "Sal_Sombra", rot=(0, 0, a))
        g.name = name

def salt_sack(x, y, rnd, name, open_top=False, s=1.0):
    """Una bolsa de arpillera de pie (panel 3): atada arriba, o abierta con la sal asomando."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.2 * s, depth=0.5 * s, location=(x, y, 0.25 * s))
    o = act(); o.data.materials.append(M("Arpillera" if rnd.random() < 0.6 else "Arpillera_Osc")); o.name = name
    for v in o.data.vertices:   # panzona abajo, más angosta arriba
        if v.co.z < 0: v.co.x *= 1.12; v.co.y *= 1.12
        else: v.co.x *= 0.88; v.co.y *= 0.88
    if open_top:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.17 * s, location=(x, y, 0.5 * s))
        g = act(); g.scale = (1.0, 1.0, 0.45); g.data.materials.append(M("Sal")); g.name = name
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.12 * s, radius2=0.03 * s, depth=0.16 * s, location=(x, y, 0.56 * s))
        g = act(); g.data.materials.append(M("Arpillera_Osc")); g.name = name
        box((0.2 * s, 0.2 * s, 0.03 * s), (x, y, 0.5 * s), "Soga").name = name

def pile_salt():
    """La sal (paso 11d, panel 3 de la referencia del usuario): dos tablas en el suelo y, en capas que
    se suman (Capa_00 … Capa_03, como la leña), un montón chico, dos bolsas, un montón grande y
    tres bolsas más, una abierta."""
    rnd = random.Random(51)
    for (x, w) in ((-0.35, 0.9), (0.42, 0.62)):   # las tablas
        for k in range(3):
            box((w, 0.2, 0.04), (x, -0.22 + k * 0.21, 0.02), "Madera" if k % 2 else "Madera_Osc")
    salt_heap(0.42, -0.02, 0.04, 0.26, 0.26, rnd, "Capa_00")
    salt_sack(0.95, 0.35, rnd, "Capa_01"); salt_sack(1.05, -0.1, rnd, "Capa_01", s=0.9)
    salt_heap(-0.35, 0.0, 0.04, 0.4, 0.42, rnd, "Capa_02")
    salt_sack(-1.05, 0.25, rnd, "Capa_03", open_top=True); salt_sack(-1.1, -0.25, rnd, "Capa_03", s=0.85); salt_sack(0.05, 0.62, rnd, "Capa_03", s=0.95)

# ── Las pilas de la granja (la siembra, parte 3: panel 4 de docs/referencias/fase11/siembra_1_granja.jpg) ──
# Todas en capas (Capa_00 …): el juego muestra tantas como corresponda a lo que hay, como la leña.

def joined(objs, name, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Junta piezas armadas alrededor del origen en un objeto `name`, puesto en `loc` y girado `rot`."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    j = act(); j.name = name; j.location = loc; j.rotation_euler = rot
    return j

def frustum(r1, r2, h, z0, mat, verts=7):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=h, location=(0, 0, z0 + h / 2))
    o = act(); o.data.materials.append(M(mat)); return o

def turnip(x, y, z, rnd, name):
    """Un nabo: blanco abajo, morado arriba, y dos hojas."""
    o = ico(0.11, (x, y, z + 0.1), "Nabo"); o.data.materials.append(M("Nabo_Morado"))
    o.scale = (1.0, 1.0, 0.9); o.rotation_euler = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 0)
    for p in o.data.polygons: p.material_index = 1 if p.center.z > 0.01 else 0
    o.name = name
    for k in range(2):
        a = rnd.uniform(0, math.tau)
        box((0.07, 0.02, 0.2), (x + math.cos(a) * 0.04, y + math.sin(a) * 0.04, z + 0.26), "Hoja_Nabo", rot=(math.sin(a) * 0.6, -math.cos(a) * 0.6, a)).name = name

def crate(cx, cy, w, d, h):
    for x in (cx - w / 2, cx + w / 2):
        box((0.05, d, h), (x, cy, h / 2), "Madera")
    for y in (cy - d / 2, cy + d / 2):
        box((w + 0.05, 0.05, h - 0.04), (cx, y, (h - 0.04) / 2), "Madera_Osc")
    box((w, d, 0.04), (cx, cy, 0.02), "Madera_Osc")

def pile_turnips():
    """Los nabos: un cajón bajo de tablas que se va llenando y, lleno, el montón desborda."""
    rnd = random.Random(71)
    crate(0.0, 0.0, 1.0, 0.7, 0.3)
    for name, z, n, spread in (("Capa_00", 0.04, 6, 0.36), ("Capa_01", 0.14, 7, 0.34), ("Capa_02", 0.24, 6, 0.25)):
        for k in range(n):
            turnip(rnd.uniform(-spread, spread), rnd.uniform(-0.22, 0.22) * spread / 0.36, z + (0.05 if name == "Capa_02" and abs(k - 2.5) < 1.5 else 0), rnd, name)
    for (x, y) in ((0.62, -0.35), (-0.55, -0.45)):
        turnip(x, y, -0.04, rnd, "Capa_02")

def bean_sack(x, y, rnd, name, s=1.0, open_top=True):
    """Una bolsa de arpillera parada, abierta con las habas oscuras a la vista (o atada)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.22 * s, depth=0.52 * s, location=(x, y, 0.26 * s + 0.08))
    o = act(); o.data.materials.append(M("Arpillera" if rnd.random() < 0.6 else "Arpillera_Osc")); o.name = name
    for v in o.data.vertices:
        if v.co.z < 0: v.co.x *= 1.12; v.co.y *= 1.12
        else: v.co.x *= 0.9; v.co.y *= 0.9
    if open_top:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.2 * s, minor_radius=0.05 * s, major_segments=8, minor_segments=4, location=(x, y, 0.53 * s + 0.08))
        o = act(); o.data.materials.append(M("Arpillera_Osc")); o.name = name
        g = ico(0.18 * s, (x, y, 0.5 * s + 0.08), "Habas"); g.scale = (1.0, 1.0, 0.45); g.name = name
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.13 * s, radius2=0.03 * s, depth=0.18 * s, location=(x, y, 0.6 * s + 0.08))
        g = act(); g.data.materials.append(M("Arpillera_Osc")); g.name = name
        box((0.2 * s, 0.2 * s, 0.03 * s), (x, y, 0.53 * s + 0.08), "Soga").name = name

def pallet(w, d):
    for k in range(5):
        box((w, d / 5 - 0.03, 0.04), (0, -d / 2 + (k + 0.5) * d / 5, 0.07), "Madera" if k % 2 else "Madera_Osc")
    for x in (-w / 2 + 0.08, 0.0, w / 2 - 0.08):
        box((0.1, d, 0.05), (x, 0, 0.025), "Madera_Osc")

def pile_beans():
    """Las habas: bolsas de arpillera abiertas sobre una tarima, y unas habas desparramadas."""
    rnd = random.Random(73)
    pallet(1.2, 0.9)
    bean_sack(-0.3, -0.15, rnd, "Capa_00")
    bean_sack(0.28, -0.2, rnd, "Capa_01", s=0.95); bean_sack(0.0, 0.25, rnd, "Capa_01", s=1.05, open_top=False)
    bean_sack(-0.38, 0.28, rnd, "Capa_02", s=1.0, open_top=False); bean_sack(0.38, 0.25, rnd, "Capa_02", s=0.9)
    for k in range(6):
        a = rnd.uniform(-1.2, 1.2)
        g = ico(0.035, (0.5 + math.cos(a) * 0.25, -0.55 + math.sin(a) * 0.1, 0.02), "Habas"); g.scale = (1.3, 1.0, 0.6); g.name = "Capa_02"

def sheaf_objs(rnd, h=1.0):
    """Una gavilla de pie: abajo los tallos cortados, ceñida al medio, arriba las espigas abiertas."""
    out = [frustum(0.1 * h, 0.06 * h, 0.34 * h, 0.0, "Gavilla"), frustum(0.06 * h, 0.15 * h, 0.34 * h, 0.34 * h, "Gavilla"),
           frustum(0.16 * h, 0.04 * h, 0.16 * h, 0.66 * h, "Espiga")]
    bpy.ops.mesh.primitive_torus_add(major_radius=0.068 * h, minor_radius=0.022 * h, major_segments=8, minor_segments=4, location=(0, 0, 0.34 * h))
    o = act(); o.data.materials.append(M("Soga")); out.append(o)
    for k in range(5):   # espigas sueltas que sobresalen
        a = k * 1.26 + rnd.uniform(-0.2, 0.2)
        e = box((0.03, 0.03, 0.16 * h), (math.cos(a) * 0.12 * h, math.sin(a) * 0.12 * h, 0.78 * h), "Espiga", rot=(-math.sin(a) * 0.5, math.cos(a) * 0.5, 0))
        out.append(e)
    return out

def stook(cx, cy, rnd, name):
    """Una parva de gavillas: cuatro apoyadas entre sí alrededor de una parada."""
    joined(sheaf_objs(rnd, 1.05), name, (cx, cy, 0.0))
    for k in range(4):
        a = k * math.pi / 2 + 0.4 + rnd.uniform(-0.15, 0.15)
        joined(sheaf_objs(rnd, rnd.uniform(0.9, 1.0)), name, (cx + math.cos(a) * 0.17, cy + math.sin(a) * 0.17, 0.0), (-math.sin(a) * 0.28, math.cos(a) * 0.28, 0.0))

def pile_sheaves():
    """Las gavillas de trigo: parvas de pie en el suelo, una por capa (panel 4, "wheat")."""
    rnd = random.Random(75)
    for name, (x, y) in (("Capa_00", (-0.3, 0.25)), ("Capa_01", (0.35, 0.3)), ("Capa_02", (-0.32, -0.3)), ("Capa_03", (0.38, -0.28))):
        stook(x, y, rnd, name)

def pile_grain():
    """El grano trillado: bolsas de arpillera sobre una tarima con un caballete atrás (panel 4)."""
    rnd = random.Random(77)
    pallet(1.2, 0.85)
    for x in (-0.55, 0.55):
        box((0.06, 0.06, 0.9), (x, 0.48, 0.45), "Madera_Osc")
    box((1.2, 0.06, 0.06), (0, 0.48, 0.85), "Madera_Osc")
    bean_sack(-0.32, -0.12, rnd, "Capa_00", s=0.95)
    o = act()
    for name, items in (("Capa_01", ((0.0, 0.18, 0.25, 0.05), (0.3, -0.2, 0.25, -0.1))), ("Capa_02", ((-0.22, 0.15, 0.57, 0.1), (0.2, 0.12, 0.57, -0.06))), ("Capa_03", ((0.0, 0.1, 0.88, 0.0),))):
        for (x, y, z, r) in items:
            sack((x, y, z), (0, 0, r), 1.0, "Saco" if rnd.random() < 0.5 else "Saco_Osc").name = name
            for ob in bpy.context.scene.objects:
                if ob.name.startswith("Cube") and ob.data.materials and ob.data.materials[0].name.startswith("Soga"): ob.name = name
    # el grano de la bolsa abierta (Capa_00) es grano, no habas
    for ob in bpy.context.scene.objects:
        if ob.name.startswith("Capa_00") and ob.data.materials and ob.data.materials[0].name.startswith("Habas"):
            ob.data.materials[0] = M("Grano")

def flax_objs(rnd):
    out = [frustum(0.075, 0.05, 0.5, 0.0, "Lino"), frustum(0.05, 0.1, 0.55, 0.5, "Lino_Osc"), frustum(0.1, 0.02, 0.12, 1.05, "Lino_Cabeza", verts=6)]
    bpy.ops.mesh.primitive_torus_add(major_radius=0.058, minor_radius=0.02, major_segments=8, minor_segments=4, location=(0, 0, 0.5))
    o = act(); o.data.materials.append(M("Soga")); out.append(o)
    return out

def pile_flax():
    """El lino: atados largos verde ceniza apoyados contra un caballete (panel 4)."""
    rnd = random.Random(79)
    for x in (-0.55, 0.55):
        box((0.06, 0.06, 0.95), (x, 0.3, 0.47), "Madera_Osc")
    box((1.25, 0.06, 0.06), (0, 0.3, 0.9), "Madera_Osc")
    for name, xs, y, tilt in (("Capa_00", (-0.3, -0.1), 0.05, 0.28), ("Capa_01", (0.1, 0.3, 0.45), 0.05, 0.28), ("Capa_02", (-0.4, -0.15, 0.15, 0.4), -0.22, 0.42)):
        for x in xs:
            joined(flax_objs(rnd), name, (x + rnd.uniform(-0.03, 0.03), y, 0.0), (tilt, rnd.uniform(-0.08, 0.08), rnd.uniform(0, 1)))

# Las obras (el depósito, la choza, el armazón y la obra marcada) están en salmar_obras.py.

PIECES = {
    "carpa": tent,
    "pila_galleta": pile_biscuit,
    "pila_pescado": pile_fish,
    "pila_queso": pile_cheese,
    "pila_manzanas": pile_apples,
    "pozo": well,
    "pila_madera": pile_logs,
    "pila_piedra": pile_stones,
    "pila_bayas": pile_berries,
    "pila_lena": pile_firewood,
    "pila_pescado_fresco": pile_fresh_fish,
    "pila_sal": pile_salt,
    "pila_nabo": pile_turnips, "pila_habas": pile_beans, "pila_gavilla": pile_sheaves, "pila_grano": pile_grain, "pila_lino": pile_flax,
}

# Los materiales de comida (paso 11c): sus piezas van en su propia malla, "Comida", para que el
# juego les pinte las manchas de lo podrido sin tocar la lona, el cajón ni el canasto.
FOOD_MATS = {"Galleta", "Pescado", "Pescado_Lomo", "Queso", "Queso_Corteza", "Manzana", "Manzana_Verde", "Baya", "Baya_Clara"}

def finalize(name):
    """Junta todo en una malla; si hay capas (objetos "Capa_NN", la pila de leña), una malla por
    capa con ese nombre; la comida (FOOD_MATS) en "Comida"; y el resto en "Base"."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        if o.name.startswith("Capa_"): key = o.name.split(".")[0]
        elif o.data.materials and o.data.materials[0] and o.data.materials[0].name.split(".")[0] in FOOD_MATS: key = "Comida"
        else: key = name
        groups.setdefault(key, []).append(o)
    tris = 0
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act(); p.name = "Base" if (key == name and len(groups) > 1) else key
        bpy.ops.object.shade_flat()
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("CAMPAMENTO", name, "triangulos", tris, "capas", sum(1 for k in groups if k.startswith("Capa_")), "comida" if "Comida" in groups else "")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    reset()
    xs = {"carpa": (0, 0), "pozo": (4.2, 0), "pila_galleta": (-1.5, -3.6), "pila_pescado": (0.6, -3.6), "pila_queso": (2.6, -3.6), "pila_manzanas": (4.6, -3.6),
          "pila_madera": (-1.5, -6.4), "pila_piedra": (1.2, -6.4), "pila_bayas": (3.6, -6.4), "pila_lena": (6.0, -6.4)}
    for n, (x, y) in xs.items():
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x += x; o.location.y += y
    bpy.ops.mesh.primitive_plane_add(size=60, location=(2, -1, 0))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.15, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 35; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (4.0, -19.5, 9.5); co.rotation_euler = (Vector((3.8, -3.0, 0.6)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"
    except Exception: pass
    sc.render.resolution_x = 1600; sc.render.resolution_y = 1000
    sc.render.filepath = os.path.join(OUT, "campamento_render.png"); bpy.ops.render.render(write_still=True)

ONLY = [a for a in argv[1:] if a in PIECES]   # sólo esas piezas (p. ej. "pila_nabo pila_habas")
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
