# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · el cementerio (paso 11.5·4; docs/referencias/fase11/vida_7_cementerio.jpg, paneles 1 a 3)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_cementerio.py -- <carpeta_salida> [render]
#        (el juego los lee de assets/buildings/salmar/)
#
#  El cementerio se traza del tamaño que quiera el jugador, así que el juego lo arma con piezas:
#    muro_cementerio.glb   un tramo de muro de piedra seca de 1 m, a lo largo de X, centrado, apoyado en z = 0
#    esquina_cementerio.glb  el pilar de una esquina (0,55 × 0,55)
#    tranquera_cementerio.glb  la entrada: dos pilares y la tranquera de tablas, 1,6 m de ancho, a lo largo de X
#    tumba.glb             una tumba de 1,2 × 2,4 (el largo a lo largo de Y de Blender = −Z de Godot), con
#                          sus estados por nombre: "Fosa" (abierta, con la tierra al lado y la pala),
#                          "Fresca" (el montículo de tierra con la cruz y flores) y "Asentada" (con pasto)
#    estaca_cementerio.glb una estaca con su soga (la obra: panel 2)
# ═══════════════════════════════════════════════════════════════════════════
import bpy, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {"Hueco": (0.16, 0.11, 0.07), "Piedra": (0.50, 0.49, 0.47), "Piedra_Osc": (0.34, 0.33, 0.32), "Piedra_Clara": (0.60, 0.59, 0.56),
    "Musgo": (0.36, 0.44, 0.22), "Madera": (0.55, 0.38, 0.22), "Madera_Osc": (0.36, 0.24, 0.14), "Hierro": (0.25, 0.24, 0.24),
    "Tierra": (0.42, 0.30, 0.19), "Tierra_Osc": (0.30, 0.21, 0.13), "Pasto": (0.36, 0.52, 0.20),
    "Flor_Lila": (0.58, 0.40, 0.78), "Flor_Amarilla": (0.95, 0.80, 0.25), "Flor_Blanca": (0.95, 0.94, 0.90), "Tallo": (0.28, 0.45, 0.16),
    "Soga": (0.62, 0.52, 0.36)}
MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.92
    MATS[n] = m; return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
def act(): return bpy.context.active_object
def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat)); return o
def beam(a, b, r, mat, verts=6):
    a = Vector(a); b = Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M(mat)); return o
def stone(loc, size, rnd, mat=None):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1.0, location=loc)
    o = act(); o.scale = size; o.rotation_euler = (rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2), rnd.uniform(0, math.tau))
    o.data.materials.append(M(mat or rnd.choice(["Piedra", "Piedra", "Piedra_Osc", "Piedra_Clara"]))); return o

def finalize(name, keep=()):
    """Junta todo en una malla `name`, salvo los grupos de `keep` (por el prefijo del nombre)."""
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    groups = {}
    for o in obs:
        key = next((k for k in keep if o.name.startswith(k)), name)
        groups.setdefault(key, []).append(o)
    for key, members in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in members: o.select_set(True)
        bpy.context.view_layer.objects.active = members[0]
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if len(members) > 1: bpy.ops.object.join()
        p = act(); p.name = key; p.data.name = key
        bpy.ops.object.shade_flat()
        print("CEMENTERIO", name, key, "triangulos", sum(len(f.vertices) - 2 for f in p.data.polygons))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

H, T = 0.72, 0.42   # el alto y el ancho del muro

def wall_piece():
    """Un tramo de 1 m de piedra seca: hileras de piedras apenas encimadas, las de arriba más chatas,
    con algo de musgo; el núcleo oscuro tapa los huecos."""
    rnd = random.Random(3)
    box((1.02, T * 0.8, H * 0.85), (0, 0, H * 0.42), "Piedra_Osc")
    rows = 4
    for r in range(rows):
        z = 0.1 + r * (H - 0.12) / rows
        x = -0.5 + (0.12 if r % 2 else 0.0)
        while x < 0.5:
            w = rnd.uniform(0.2, 0.32)
            cx = min(x + w / 2, 0.48)
            for side in (-1, 1):
                stone((cx, side * T * 0.36, z), (w / 2, 0.1, rnd.uniform(0.08, 0.11)), rnd)
            x += w * 0.92
    for k in range(4):   # las de arriba (la cumbrera), atravesadas
        stone((-0.38 + k * 0.25, 0, H - 0.02), (0.13, T * 0.55, 0.07), rnd, "Piedra_Clara" if k % 2 else "Piedra")
    for k in range(2):
        box((rnd.uniform(0.15, 0.28), 0.04, 0.03), (rnd.uniform(-0.35, 0.35), rnd.choice([-1, 1]) * T * 0.47, rnd.uniform(0.1, 0.5)), "Musgo")

def corner_piece():
    rnd = random.Random(4)
    box((0.5, 0.5, H + 0.12), (0, 0, (H + 0.12) / 2), "Piedra_Osc")
    for r in range(5):
        z = 0.08 + r * 0.16
        for (dx, dy) in ((-0.22, 0), (0.22, 0), (0, -0.22), (0, 0.22)):
            stone((dx, dy, z), (0.16, 0.16, 0.09), rnd)
    stone((0, 0, H + 0.14), (0.3, 0.3, 0.08), rnd, "Piedra_Clara")

GATE_W = 1.6
def gate_piece():
    """La entrada (panel 1): dos pilares de piedra y la tranquera de tablas entreabierta."""
    rnd = random.Random(5)
    for sx in (-1, 1):
        x = sx * (GATE_W / 2 + 0.25)
        box((0.48, 0.5, H + 0.3), (x, 0, (H + 0.3) / 2), "Piedra_Osc")
        for r in range(6):
            stone((x + rnd.uniform(-0.05, 0.05), rnd.choice([-0.22, 0.22]), 0.08 + r * 0.16), (0.22, 0.1, 0.09), rnd)
        stone((x, 0, H + 0.33), (0.3, 0.3, 0.08), rnd, "Piedra_Clara")
    # La tranquera: una hoja de tablas abierta hacia adentro (+Y, Godot −Z), con dos travesaños y la diagonal
    hinge = Vector((-GATE_W / 2, 0, 0))
    ang = math.radians(35)
    d = Vector((math.cos(ang), math.sin(ang), 0))
    leaf = GATE_W * 0.95
    for k in range(6):
        p = hinge + d * (0.08 + k * leaf / 6)
        box((0.1, 0.05, 0.95), (p.x, p.y, 0.55), "Madera" if k % 2 else "Madera_Osc", rot=(0, 0, ang))
    for z in (0.3, 0.85):
        beam(hinge + Vector((0, 0, z)), hinge + d * leaf + Vector((0, 0, z)), 0.04, "Madera_Osc", 5)
    beam(hinge + Vector((0, 0, 0.3)), hinge + d * leaf + Vector((0, 0, 0.85)), 0.035, "Madera_Osc", 5)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.06, minor_radius=0.015, major_segments=8, minor_segments=4, location=(hinge.x + 0.02, 0, 0.6))
    act().data.materials.append(M("Hierro"))
    # El camino de tierra que entra
    box((GATE_W, 0.9, 0.02), (0, -0.2, 0.01), "Tierra")

def cross(x, y, rnd, h=0.95):
    box((0.09, 0.07, h), (x, y, h / 2), "Madera", rot=(0, 0, rnd.uniform(-0.05, 0.05)))
    box((0.5, 0.07, 0.08), (x, y, h * 0.7), "Madera_Osc")

def headstone(x, y, rnd, h=0.75):
    """La lápida de piedra (panel 1): un bloque con el arco arriba, apenas torcida."""
    tilt = (rnd.uniform(-0.06, 0.02), rnd.uniform(-0.04, 0.04), rnd.uniform(-0.08, 0.08))
    box((0.52, 0.14, h - 0.22), (x, y, (h - 0.22) / 2), "Piedra_Clara", rot=tilt)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.26, depth=0.14, location=(x, y, h - 0.22), rotation=(math.radians(90), 0, 0))
    o = act(); o.data.materials.append(M("Piedra_Clara")); o.rotation_euler = (math.radians(90) + tilt[0], tilt[1], tilt[2])
    box((0.3, 0.02, 0.025), (x, y - 0.075, h * 0.62), "Piedra_Osc", rot=tilt)   # el nombre grabado, en dos renglones
    box((0.22, 0.02, 0.025), (x, y - 0.075, h * 0.5), "Piedra_Osc", rot=tilt)
    box((0.62, 0.24, 0.08), (x, y, 0.04), "Piedra")   # la base

def flowers(cx, cy, rnd, n=6, spread=(0.2, 0.14)):
    for k in range(n):
        x = cx + rnd.uniform(-spread[0], spread[0]); y = cy + rnd.uniform(-spread[1], spread[1])
        z0 = 0.0
        beam((x, y, z0), (x, y, z0 + 0.22), 0.012, "Tallo", 4)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.055, location=(x, y, z0 + 0.24))
        o = act(); o.scale = (1.0, 1.0, 0.7); o.data.materials.append(M(rnd.choice(["Flor_Lila", "Flor_Amarilla", "Flor_Blanca", "Flor_Lila"])))

def mound(y, length, width, height, mat, rnd, lumps=4):
    """Un montículo redondeado y facetado, con algún terrón encima."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1.0, location=(0, y, 0.0))
    o = act(); o.scale = (width / 2, length / 2, height); o.data.materials.append(M(mat))
    for k in range(lumps):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(0.07, 0.11), location=(rnd.uniform(-width * 0.3, width * 0.3), y + rnd.uniform(-length * 0.35, length * 0.35), height * 0.85))
        act().data.materials.append(M("Tierra_Osc" if mat != "Pasto" else "Musgo"))

PLOT_W, PLOT_D = 1.2, 2.4
def grave_piece():
    """Los tres estados de una tumba, con nombre (el juego prende uno): "Fosa", "Fresca" y "Asentada".
    La cabecera va hacia +Y de Blender (−Z de Godot: el fondo del cementerio). Fresca, con la cruz de
    madera; asentada, con la lápida de piedra y el nombre (panel 1)."""
    rnd = random.Random(6)
    head = PLOT_D / 2 - 0.25
    before = set(bpy.context.scene.objects)
    # La fosa abierta (panel 3): el pozo con su borde de tierra, el montón al costado y la pala clavada
    box((0.72, 1.85, 0.02), (0, 0, 0.004), "Hueco")
    for sx in (-1, 1):
        box((0.08, 1.95, 0.08), (sx * 0.4, 0, 0.03), "Tierra")
    for sy in (-1, 1):
        box((0.88, 0.08, 0.08), (0, sy * 0.96, 0.03), "Tierra")
    for k in range(5):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.3, location=(0.78 + rnd.uniform(-0.05, 0.05), -0.75 + k * 0.36, 0.06))
        o = act(); o.scale = (0.85, 1.0, rnd.uniform(0.5, 0.75)); o.data.materials.append(M("Tierra" if k % 2 else "Tierra_Osc"))
    beam((0.6, 0.85, 0.0), (0.66, 0.9, 1.0), 0.025, "Madera", 5)
    box((0.17, 0.035, 0.24), (0.595, 0.845, 0.08), "Hierro", rot=(0, 0.05, 0))
    for o in set(bpy.context.scene.objects) - before: o.name = "Fosa"
    before = set(bpy.context.scene.objects)
    # La tumba fresca (panel 3): el montículo de tierra, la cruz y un ramo de flores
    mound(-0.05, 2.0, 0.85, 0.24, "Tierra", rnd)
    cross(0, head, rnd)
    flowers(0.05, 0.05, rnd, 6, (0.12, 0.18))
    for o in set(bpy.context.scene.objects) - before: o.name = "Fresca"
    before = set(bpy.context.scene.objects)
    # La asentada (panel 1): baja, con pasto, la lápida con el nombre y flores silvestres al pie
    mound(-0.05, 2.05, 0.9, 0.12, "Pasto", rnd, 2)
    headstone(0, head, rnd)
    flowers(-0.22, head - 0.35, rnd, 3, (0.08, 0.08))
    flowers(0.25, -0.6, rnd, 2, (0.08, 0.1))
    for o in set(bpy.context.scene.objects) - before: o.name = "Asentada"

FOSA_W, FOSA_D = 4.0, 3.0
def mass_grave_piece():
    """La fosa común (pedido del usuario): un pozo cercado por tres lados, el montón de tierra atrás y la
    pala; adentro, la tierra sube a medida que se llena ("Lleno_1..3") y, llena, se tapa ("Tapada").
    La boca (sin cerca) mira a −Y de Blender (+Z de Godot)."""
    rnd = random.Random(8)
    W, D = FOSA_W, FOSA_D
    before = set(bpy.context.scene.objects)
    # El pozo: el fondo oscuro y un borde alto de tierra removida (el suelo no se cava: el borde hace el hoyo)
    box((W - 1.0, D - 1.0, 0.02), (0, 0, 0.004), "Hueco")
    for sx in (-1, 1):
        box((0.45, D - 0.5, 0.34), (sx * (W - 0.55) / 2, 0, 0.12), "Tierra", rot=(0, sx * 0.25, 0))
    for sy in (-1, 1):
        box((W - 0.5, 0.45, 0.34), (0, sy * (D - 0.55) / 2, 0.12), "Tierra", rot=(-sy * 0.25, 0, 0))
    # La cerca baja de postes y un travesaño, por tres lados (el frente abierto para echar)
    posts = [(-W / 2, -D / 2), (-W / 2, 0), (-W / 2, D / 2), (0, D / 2), (W / 2, D / 2), (W / 2, 0), (W / 2, -D / 2)]
    for (x, y) in posts:
        box((0.1, 0.1, 0.8), (x, y, 0.4), "Madera_Osc", rot=(rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04), rnd.uniform(0, 0.3)))
    for i in range(len(posts) - 1):
        a, b = posts[i], posts[i + 1]
        beam((a[0], a[1], 0.62), (b[0], b[1], 0.62 + rnd.uniform(-0.03, 0.03)), 0.035, "Madera", 5)
    # El montón de tierra atrás y la pala
    for k in range(6):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.45, location=(-1.2 + k * 0.48, D / 2 + 0.55, 0.12))
        o = act(); o.scale = (1.0, 0.8, rnd.uniform(0.55, 0.8)); o.data.materials.append(M("Tierra" if k % 2 else "Tierra_Osc"))
    beam((1.6, D / 2 + 0.35, 0.0), (1.7, D / 2 + 0.45, 1.0), 0.025, "Madera", 5)
    box((0.17, 0.035, 0.24), (1.595, D / 2 + 0.345, 0.08), "Hierro")
    for o in set(bpy.context.scene.objects) - before: o.name = "Pozo"
    # Lo que se va llenando: la tierra sube de a capas (cada una cubre lo de abajo)
    for lv, h in enumerate((0.06, 0.12, 0.18), start=1):
        before = set(bpy.context.scene.objects)
        box((W - 1.05, D - 1.05, 0.03), (0, 0, h), "Tierra_Osc" if lv % 2 else "Tierra")
        for k in range(3 + lv):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(0.12, 0.2), location=(rnd.uniform(-1.3, 1.3), rnd.uniform(-0.8, 0.8), h + 0.03))
            o = act(); o.scale = (1.0, 1.0, 0.5); o.data.materials.append(M("Tierra"))
        for o in set(bpy.context.scene.objects) - before: o.name = "Lleno_%d" % lv
    # Tapada: un montículo largo con pasto ralo, y una estaca de madera sin nombre
    before = set(bpy.context.scene.objects)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=1.0, location=(0, 0, 0.0))
    o = act(); o.scale = ((W - 0.9) / 2, (D - 0.9) / 2, 0.3); o.data.materials.append(M("Tierra"))
    for k in range(8):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(0.08, 0.14), location=(rnd.uniform(-1.4, 1.4), rnd.uniform(-0.9, 0.9), 0.26))
        act().data.materials.append(M("Musgo" if k % 2 else "Pasto"))
    box((0.08, 0.08, 0.7), (-1.5, -1.1, 0.35), "Madera_Osc", rot=(0.06, 0.04, 0.3))
    for o in set(bpy.context.scene.objects) - before: o.name = "Tapada"

def stake_piece():
    """Una estaca de la obra con la soga (panel 2): la soga sale hacia +X, 1 m, y la arma el juego tramo a tramo."""
    rnd = random.Random(7)
    box((0.09, 0.09, 1.0), (0, 0, 0.5), "Madera_Osc", rot=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), 0.2))
    beam((0, 0, 0.85), (0.5, 0, 0.72), 0.012, "Soga", 4)
    beam((0.5, 0, 0.72), (1.0, 0, 0.85), 0.012, "Soga", 4)

def icon_cemetery():
    """Solo para el ícono del menú (el juego lo arma por tramos, CemeteryView): uno chico de 5 × 4,2 m con
    el muro, la tranquera y tres tumbas."""
    W, D = 5.0, 4.2
    def place(fn, x, y, rz=0.0, sx=1.0):
        before = set(bpy.context.scene.objects)
        fn()
        bpy.context.view_layer.update()   # si no, matrix_world todavía no tiene la escala de cada piedra
        for o in set(bpy.context.scene.objects) - before:
            mat = __import__("mathutils").Matrix.Rotation(rz, 4, "Z")
            o.matrix_world = __import__("mathutils").Matrix.Translation((x, y, 0)) @ mat @ o.matrix_world
    for k in range(5):
        place(wall_piece, -W / 2 + 0.5 + k, D / 2)
    for k in range(4):
        place(wall_piece, -W / 2, -D / 2 + 0.55 + k, math.radians(90))
        place(wall_piece, W / 2, -D / 2 + 0.55 + k, math.radians(90))
    place(wall_piece, -W / 2 + 0.55, -D / 2); place(wall_piece, W / 2 - 0.55, -D / 2)
    for (x, y) in ((-W / 2, D / 2), (W / 2, D / 2), (-W / 2, -D / 2), (W / 2, -D / 2)):
        place(corner_piece, x, y)
    place(gate_piece, 0, -D / 2, math.radians(180))
    rnd = random.Random(12)
    for k, (x, kind) in enumerate(((-1.4, "Asentada"), (0.0, "Asentada"), (1.4, "Fresca"))):
        before = set(bpy.context.scene.objects)
        grave_piece()
        for o in set(bpy.context.scene.objects) - before:
            if not o.name.startswith(kind): bpy.data.objects.remove(o, do_unlink=True)
            else: o.location.x += x; o.location.y += 0.5
    box((W - 0.3, D - 0.3, 0.02), (0, 0, 0.01), "Pasto")

PIECES = {"cementerio": (icon_cemetery, ()), "muro_cementerio": (wall_piece, ()), "esquina_cementerio": (corner_piece, ()), "tranquera_cementerio": (gate_piece, ()),
    "tumba": (grave_piece, ("Fosa", "Fresca", "Asentada")), "estaca_cementerio": (stake_piece, ()),
    "fosa_comun": (mass_grave_piece, ("Pozo", "Lleno_1", "Lleno_2", "Lleno_3", "Tapada"))}

def render():
    reset()
    def imp(n, x, y, keep=None):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in set(bpy.data.objects) - before:
            if o.parent is None: o.location.x += x; o.location.y += y
            if keep and not o.name.startswith(keep): o.hide_render = True
    for k in range(5): imp("muro_cementerio", -2.0 + k, 2.0)
    imp("esquina_cementerio", -2.7, 2.0)
    imp("tranquera_cementerio", 4.0, 2.0)
    imp("tumba", -1.5, -1.0, "Fosa"); imp("tumba", 0.2, -1.0, "Fresca"); imp("tumba", 1.9, -1.0, "Asentada")
    imp("estaca_cementerio", 4.0, -1.5)
    imp("fosa_comun", 7.5, 0.5, "Pozo"); imp("fosa_comun", 7.5, 0.5, "Lleno_2"); imp("fosa_comun", 12.5, 0.5, "Tapada")
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
    g = act(); gm = bpy.data.materials.new("Suelo"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.42, 0.18, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.7, 0.6, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 32; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (5.0, -12.0, 7.0); co.rotation_euler = (Vector((4.5, 0.4, 0.3)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x = 1600; sc.render.resolution_y = 800
    sc.render.filepath = os.path.join(OUT, "cementerio_render.png"); bpy.ops.render.render(write_still=True)

for name, (fn, keep) in PIECES.items():
    reset(); fn(); finalize(name, keep)
if RENDER: render()
print("CEMENTERIO_LISTO")
