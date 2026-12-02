# Kit de edificios de Salmar (Blender 5.x). Comparte paleta con el faro.
# Uso: Blender -b --python salmar_kit.py -- <salida_dir> <hut|house|stone_house|all> [render]
import bpy, bmesh, math, random, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
WHICH = argv[1] if len(argv) > 1 else "all"
RENDER = len(argv) > 2 and argv[2] == "render"

# ── Paleta (misma familia que tools/blender/faro.py) ──────────────────────
PALETTE = {
    "Piedra_1": (0.50, 0.47, 0.41), "Piedra_2": (0.43, 0.41, 0.36),
    "Piedra_3": (0.36, 0.34, 0.30), "Piedra_Moldura": (0.24, 0.23, 0.21),
    "Mortero": (0.20, 0.19, 0.17),
    "Madera_Oscura": (0.22, 0.15, 0.10), "Madera_Clara": (0.42, 0.30, 0.19),
    "Adobe": (0.84, 0.74, 0.56),   # revoque crema, como docs/referencias/ (antes 0.57/0.50/0.39)
    "Paja": (0.48, 0.39, 0.24), "Paja_Oscura": (0.41, 0.33, 0.20),
    "Pizarra": (0.22, 0.24, 0.27), "Hierro": (0.10, 0.10, 0.11),
    "Ventana_Oscura": (0.05, 0.05, 0.06), "Tela": (0.62, 0.55, 0.42),
    "Baya": (0.45, 0.08, 0.16), "Hierba": (0.30, 0.42, 0.18), "Hierba_Clara": (0.46, 0.56, 0.26),
    "Flor": (0.72, 0.60, 0.78), "Cuero_Crudo": (0.55, 0.40, 0.27), "Agua_Turbia": (0.30, 0.28, 0.18),
    "Tinte": (0.36, 0.20, 0.12), "Pan": (0.70, 0.48, 0.24), "Tierra_Quemada": (0.19, 0.16, 0.13),
    "Carbon": (0.09, 0.09, 0.09), "Brasas": (0.95, 0.45, 0.12), "Mineral": (0.42, 0.26, 0.20),
    "Sal": (0.93, 0.92, 0.88), "Salmuera": (0.55, 0.70, 0.72), "Escudo": (0.45, 0.16, 0.12),
    "Estandarte": (0.18, 0.30, 0.42), "Cuerda": (0.60, 0.52, 0.36),
    "Pescado": (0.60, 0.64, 0.66), "Red": (0.27, 0.25, 0.21), "Corcho": (0.70, 0.52, 0.30),
    "Vela": (0.83, 0.78, 0.66), "Vela_Remiendo": (0.64, 0.53, 0.40),
    "Guiso": (0.45, 0.27, 0.12), "Ceramica": (0.62, 0.40, 0.26), "Verdura": (0.48, 0.55, 0.20),
}
EMISSIVE = {"Brasas": 3.0}
ROUGH = {"Hierro": 0.45, "Ventana_Oscura": 0.3, "Pizarra": 0.75, "Pescado": 0.35}
METAL = {"Hierro": 0.8, "Pescado": 0.25}

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

MATS = {}
def M(name):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    # La paleta está escrita en sRGB (como se elige un color); glTF guarda lineal.
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[name]], 1.0)
    b.inputs["Roughness"].default_value = ROUGH.get(name, 0.9)
    b.inputs["Metallic"].default_value = METAL.get(name, 0.0)
    if name in EMISSIVE:
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[name]], 1.0)
        b.inputs["Emission Strength"].default_value = EMISSIVE[name]
    MATS[name] = m
    return m

def _bevel(ob, w):
    if w <= 0: return
    md = ob.modifiers.new("Bevel", "BEVEL"); md.width = w; md.segments = 1
    md.limit_method = "ANGLE"; md.angle_limit = math.radians(40)

def box(size, loc, mat, rot=(0, 0, 0), bevel=0.02, name="Pieza"):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    o.scale = size
    o.data.materials.append(M(mat))
    _bevel(o, bevel)
    return o

def cyl(r, h, loc, mat, verts=10, rot=(0, 0, 0), name="Cilindro"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    o.data.materials.append(M(mat))
    return o

# ── Piezas del kit ─────────────────────────────────────────────────────────

def stone_footing(w, d, h, z0=0.0):
    """Cimiento de piedra irregular: bloques de tres tonos alrededor del perímetro."""
    box((w + 0.25, d + 0.25, h * 0.6), (0, 0, z0 + h * 0.3), "Mortero", bevel=0.03, name="Cimiento")
    for side in range(4):
        length = w if side % 2 == 0 else d
        n = max(2, int(length / 0.75))
        for k in range(n):
            t = (k + 0.5) / n - 0.5
            sz = (length / n * random.uniform(0.85, 0.98), 0.32, h * random.uniform(0.85, 1.05))
            if side == 0: loc, rot = (t * length, -d / 2 - 0.05, z0 + sz[2] / 2), 0
            elif side == 1: loc, rot = (w / 2 + 0.05, t * length, z0 + sz[2] / 2), math.pi / 2
            elif side == 2: loc, rot = (t * length, d / 2 + 0.05, z0 + sz[2] / 2), 0
            else: loc, rot = (-w / 2 - 0.05, t * length, z0 + sz[2] / 2), math.pi / 2
            box(sz, loc, random.choice(["Piedra_1", "Piedra_2", "Piedra_3"]), rot=(0, 0, rot), bevel=0.05, name="Sillar")

def timber_walls(w, d, h, z0, braces=True):
    """Entramado: adobe hundido entre postes, soleras y riostras de madera oscura."""
    box((w - 0.08, d - 0.08, h), (0, 0, z0 + h / 2), "Adobe", bevel=0.0, name="Relleno")
    t = 0.2
    # Soleras inferior y superior
    for zz in (z0 + t / 2, z0 + h - t / 2):
        box((w + 0.04, t, t), (0, -d / 2, zz), "Madera_Oscura", name="Viga")
        box((w + 0.04, t, t), (0, d / 2, zz), "Madera_Oscura", name="Viga")
        box((t, d + 0.04, t), (-w / 2, 0, zz), "Madera_Oscura", name="Viga")
        box((t, d + 0.04, t), (w / 2, 0, zz), "Madera_Oscura", name="Viga")
    # Postes: esquinas y cada ~1.6 m
    for (len_, axis) in ((w, "x"), (d, "y")):
        n = max(1, int(len_ / 1.6))
        for k in range(n + 1):
            p = -len_ / 2 + len_ * k / n
            for side in (-1, 1):
                loc = (p, side * d / 2, z0 + h / 2) if axis == "x" else (side * w / 2, p, z0 + h / 2)
                box((t, t, h), loc, "Madera_Oscura", name="Poste")
            if braces and k < n:
                mid = p + len_ / n / 2
                ang = math.atan2(h - 2 * t, len_ / n)
                diag = math.hypot(len_ / n, h - 2 * t) * 0.92
                for side in (-1, 1):
                    if axis == "x":
                        box((diag, 0.14, 0.14), (mid, side * (d / 2 + 0.01), z0 + h / 2), "Madera_Oscura",
                            rot=(0, -ang if k % 2 == 0 else ang, 0), name="Riostra")
                    else:
                        box((0.14, diag, 0.14), (side * (w / 2 + 0.01), mid, z0 + h / 2), "Madera_Oscura",
                            rot=(ang if k % 2 == 0 else -ang, 0, 0), name="Riostra")

def stone_walls(w, d, h, z0):
    """Muro de sillares individuales de tres tonos sobre un núcleo de mortero,
    con esquineros claros alternados (misma lectura que la torre del faro)."""
    box((w - 0.1, d - 0.1, h), (0, 0, z0 + h / 2), "Mortero", bevel=0.0, name="Nucleo")
    course = 0.42
    tones = ["Piedra_1", "Piedra_2", "Piedra_3", "Piedra_3"]
    for k in range(int(h / course)):
        z = z0 + course * (k + 0.5)
        for side in range(4):
            length = w if side % 2 == 0 else d
            x = -length / 2 + (0.0 if k % 2 == 0 else 0.3)
            while x < length / 2 - 0.05:
                bl = min(random.uniform(0.45, 0.85), length / 2 - x)
                c = x + bl / 2
                sz = (bl - 0.04, 0.22, course - 0.045)
                out = random.uniform(0.0, 0.025)
                if side == 0: loc, rot = (c, -d / 2 - out, z), 0
                elif side == 1: loc, rot = (w / 2 + out, c, z), math.pi / 2
                elif side == 2: loc, rot = (c, d / 2 + out, z), 0
                else: loc, rot = (-w / 2 - out, c, z), math.pi / 2
                box(sz, loc, random.choice(tones), rot=(0, 0, rot), bevel=0.03, name="Sillar")
                x += bl
        big = k % 2 == 0
        for sx in (-1, 1):
            for sy in (-1, 1):
                box((0.55 if big else 0.36, 0.36 if big else 0.55, course - 0.04),
                    (sx * (w / 2 - (0.2 if big else 0.12)), sy * (d / 2 - (0.12 if big else 0.2)), z),
                    "Piedra_1", bevel=0.03, name="Esquinero")

_THATCH_TEX = None
def _thatch_noise():
    global _THATCH_TEX
    if _THATCH_TEX is None:
        _THATCH_TEX = bpy.data.textures.new("RuidoPaja", "CLOUDS")
        _THATCH_TEX.noise_scale = 0.16
        _THATCH_TEX.noise_depth = 3
    return _THATCH_TEX

def organic(ob, cuts=4, strength=0.09):
    """Subdivide y desplaza con ruido: la paja deja de ser una tabla."""
    sub = ob.modifiers.new("Sub", "SUBSURF"); sub.subdivision_type = "SIMPLE"; sub.levels = cuts; sub.render_levels = cuts
    disp = ob.modifiers.new("Disp", "DISPLACE"); disp.texture = _thatch_noise(); disp.strength = strength; disp.mid_level = 0.5
    # Presupuesto de polígonos: el relieve se conserva con un tercio de las caras.
    dec = ob.modifiers.new("Dec", "DECIMATE"); dec.ratio = 0.33

def thatch_roof(w, d, z0, pitch_deg=48, overhang=0.45, layers=5):
    """Techo de paja a dos aguas por hiladas escalonadas, con cumbrera."""
    run = d / 2 + overhang
    rise = math.tan(math.radians(pitch_deg)) * (d / 2)
    slope_len = math.hypot(run, rise + overhang * math.tan(math.radians(pitch_deg)))
    ang = math.radians(pitch_deg)
    for side in (-1, 1):
        for k in range(layers):
            frac = k / layers
            seg = slope_len / layers * 1.18
            cx = 0
            cy = side * (run - (run * (frac + 0.5 / layers)))
            cz = z0 - overhang * math.tan(ang) + (rise + overhang * math.tan(ang)) * (frac + 0.5 / layers)
            mat = "Paja" if k % 2 == 0 else "Paja_Oscura"
            o = box((w + overhang * 2 - k * 0.03 + random.uniform(-0.06, 0.06), seg, 0.34), (cx, cy, cz), mat,
                rot=(side * -ang, 0, 0) if side > 0 else (ang, 0, 0), bevel=0.0, name="Paja")
            organic(o, cuts=4, strength=0.16)
    o = box((w + overhang * 2 + 0.1, 0.6, 0.42), (0, 0, z0 + rise + 0.12), "Paja_Oscura", rot=(math.radians(45), 0, 0), bevel=0.0, name="Cumbrera")
    organic(o, cuts=3, strength=0.08)
    # Hastiales (triángulos de adobe bajo el techo)
    for sx in (-1, 1):
        bm = bmesh.new()
        pts = [(sx * w / 2, -d / 2, z0), (sx * w / 2, d / 2, z0), (sx * w / 2, 0, z0 + rise)]
        v = [bm.verts.new(p) for p in pts]
        bm.faces.new(v)
        me = bpy.data.meshes.new("Hastial"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("Hastial", me); bpy.context.collection.objects.link(o)
        o.data.materials.append(M("Adobe"))
        sol = o.modifiers.new("S", "SOLIDIFY"); sol.thickness = 0.12
    return rise

def slate_roof(w, d, z0, pitch_deg=40, overhang=0.35):
    ang = math.radians(pitch_deg)
    rise = math.tan(ang) * (d / 2)
    slope = math.hypot(d / 2 + overhang, rise + overhang * math.tan(ang))
    for side in (-1, 1):
        cy = side * (d / 4 + overhang / 2 - 0.05)
        cz = z0 + rise / 2 - overhang * math.tan(ang) / 2
        box((w + overhang * 2, slope, 0.16), (0, cy, cz), "Pizarra",
            rot=(-ang, 0, 0) if side > 0 else (ang, 0, 0), bevel=0.02, name="Pizarra")
        # Hiladas de pizarra (listones apenas salientes)
        for k in range(6):
            f = (k + 0.5) / 6
            yy = side * (d / 2 + overhang) * (1 - f)
            zz = z0 - overhang * math.tan(ang) + (rise + overhang * math.tan(ang)) * f + 0.09
            box((w + overhang * 2, 0.05, 0.05), (0, yy, zz), "Piedra_Moldura", bevel=0.0, name="Hilada")
    box((w + overhang * 2 + 0.06, 0.26, 0.26), (0, 0, z0 + rise + 0.04), "Piedra_Moldura", rot=(math.radians(45), 0, 0), bevel=0.02, name="Cumbrera")
    for sx in (-1, 1):
        bm = bmesh.new()
        v = [bm.verts.new(p) for p in [(sx * w / 2, -d / 2, z0), (sx * w / 2, d / 2, z0), (sx * w / 2, 0, z0 + rise)]]
        bm.faces.new(v)
        me = bpy.data.meshes.new("Hastial"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("Hastial", me); bpy.context.collection.objects.link(o)
        o.data.materials.append(M("Piedra_3"))
        sol = o.modifiers.new("S", "SOLIDIFY"); sol.thickness = 0.3
    return rise

def chimney(x, y, z_base, top, w=0.7):
    h = top - z_base
    box((w, w, h), (x, y, z_base + h / 2), "Piedra_2", bevel=0.04, name="Chimenea")
    box((w + 0.16, w + 0.16, 0.18), (x, y, top + 0.05), "Piedra_Moldura", bevel=0.03, name="Chimenea_Remate")

def door(x, y, z0, facing_y=-1, w=0.95, h=1.95):
    box((w, 0.12, h), (x, y + facing_y * 0.02, z0 + h / 2), "Madera_Clara", bevel=0.02, name="Puerta")
    for k in (-1, 0, 1):   # juntas de las tablas
        box((0.03, 0.03, h * 0.96), (x + k * w / 4, y + facing_y * 0.085, z0 + h / 2), "Madera_Oscura", bevel=0.0, name="Tabla")
    for sx in (-1, 1):     # jambas
        box((0.12, 0.2, h + 0.1), (x + sx * (w / 2 + 0.06), y + facing_y * 0.03, z0 + h / 2), "Madera_Oscura", name="Jamba")
    for k in range(3):
        box((w * 0.98, 0.05, 0.07), (x, y + facing_y * 0.09, z0 + 0.3 + k * 0.65), "Hierro", bevel=0.0, name="Herraje")
    box((w + 0.3, 0.22, 0.2), (x, y + facing_y * 0.05, z0 + h + 0.1), "Madera_Oscura", name="Dintel")
    box((w + 0.4, 0.55, 0.16), (x, y + facing_y * 0.3, z0 - 0.02), "Piedra_2", bevel=0.03, name="Escalon")

def window(x, y, z, facing_y=-1, w=0.7, h=0.8, shutters=True):
    box((w, 0.1, h), (x, y + facing_y * 0.02, z), "Ventana_Oscura", bevel=0.0, name="Ventana")
    box((w + 0.16, 0.16, 0.1), (x, y + facing_y * 0.06, z + h / 2 + 0.04), "Madera_Oscura", name="Marco")
    box((w + 0.2, 0.22, 0.09), (x, y + facing_y * 0.08, z - h / 2 - 0.04), "Madera_Oscura", name="Alfeizar")
    for sx in (-1, 1):     # jambas: el marco cierra los cuatro lados
        box((0.09, 0.15, h + 0.08), (x + sx * (w / 2 + 0.035), y + facing_y * 0.06, z), "Madera_Oscura", name="Jamba")
    # Parteluz y travesaño: cuatro vidrios, como las ventanas de las referencias.
    box((0.05, 0.05, h), (x, y + facing_y * 0.08, z), "Madera_Oscura", bevel=0.0, name="Parteluz")
    box((w, 0.05, 0.05), (x, y + facing_y * 0.08, z), "Madera_Oscura", bevel=0.0, name="Travesano")
    if shutters:
        for sx in (-1, 1):
            box((w * 0.5, 0.06, h), (x + sx * (w * 0.75 + 0.07), y + facing_y * 0.07, z), "Madera_Clara",
                rot=(0, 0, sx * 0.25), bevel=0.01, name="Postigo")

def props_woodpile(x, y, z0=0.0):
    for k in range(9):
        r = k // 3; c = k % 3
        cyl(0.14, 1.1, (x + c * 0.3 - 0.3, y, z0 + 0.15 + r * 0.26), "Madera_Clara", verts=7, rot=(0, math.pi / 2, 0), name="Lena")

def props_barrel(x, y, z0=0.0):
    """Barril panzón en tres tramos (el del medio más ancho), con aros en los cambios
    de tramo y tapa más oscura."""
    cyl(0.3, 0.27, (x, y, z0 + 0.135), "Madera_Clara", verts=12, name="Barril")
    cyl(0.335, 0.28, (x, y, z0 + 0.41), "Madera_Clara", verts=12, name="Barril")
    cyl(0.3, 0.27, (x, y, z0 + 0.685), "Madera_Clara", verts=12, name="Barril")
    for zz in (0.27, 0.55):
        cyl(0.345, 0.05, (x, y, z0 + zz), "Hierro", verts=12, name="Aro")
    cyl(0.25, 0.03, (x, y, z0 + 0.82), "Madera_Oscura", verts=12, name="Tapa")

def props_crate(x, y, z0=0.0, s=0.7, rot=0.0):
    """Cajón de tablas claras con el canto y una diagonal en madera oscura por cara
    (como los cajones de las referencias). Se arma en el origen y se gira entero."""
    made = []
    def keep(o): made.append(o)
    keep(box((s * 0.96, s * 0.96, s * 0.96), (0, 0, s / 2), "Madera_Clara", bevel=0.02, name="Cajon"))
    t, e = 0.07, s / 2
    for sx in (-1, 1):
        for sy in (-1, 1):
            keep(box((t, t, s), (sx * (e - t / 2), sy * (e - t / 2), s / 2), "Madera_Oscura", bevel=0.01, name="Canto"))
    for zz in (t / 2, s - t / 2):
        for sy in (-1, 1):
            keep(box((s, t, t), (0, sy * (e - t / 2), zz), "Madera_Oscura", bevel=0.01, name="Canto"))
            keep(box((t, s, t), (sy * (e - t / 2), 0, zz), "Madera_Oscura", bevel=0.01, name="Canto"))
    diag = (s - 2 * t) * 1.38
    for sy in (-1, 1):
        keep(box((diag, 0.04, 0.06), (0, sy * e, s / 2), "Madera_Oscura", rot=(0, sy * math.pi / 4, 0), bevel=0.0, name="Diagonal"))
        keep(box((0.04, diag, 0.06), (sy * e, 0, s / 2), "Madera_Oscura", rot=(sy * math.pi / 4, 0, 0), bevel=0.0, name="Diagonal"))
    cz, sz = math.cos(rot), math.sin(rot)
    for o in made:
        lx, ly, lz = o.location
        o.location = (x + lx * cz - ly * sz, y + lx * sz + ly * cz, z0 + lz)
        o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1], o.rotation_euler[2] + rot)

# ── Edificios ──────────────────────────────────────────────────────────────

def build_hut():
    random.seed(11)
    w, d = 3.6, 3.0
    stone_footing(w, d, 0.4)
    timber_walls(w, d, 1.9, 0.4, braces=False)
    thatch_roof(w, d, 2.3, pitch_deg=52, overhang=0.5, layers=4)
    door(-0.6, -d / 2 - 0.06, 0.4, w=0.85, h=1.7)
    window(0.9, -d / 2 - 0.06, 1.45, w=0.5, h=0.5, shutters=False)
    props_woodpile(w / 2 + 0.7, 0.4)
    props_barrel(-w / 2 - 0.6, -0.9)

def build_house():
    random.seed(23)
    w, d = 5.6, 4.2
    stone_footing(w, d, 0.6)
    timber_walls(w, d, 2.6, 0.6, braces=True)
    rise = thatch_roof(w, d, 3.2, pitch_deg=50, overhang=0.5, layers=5)
    chimney(w / 2 - 0.55, 0.9, 0.6, 3.2 + rise + 0.6)
    door(-0.9, -d / 2 - 0.06, 0.6)
    window(1.3, -d / 2 - 0.06, 1.9)
    window(-1.6, d / 2 + 0.06, 1.9, facing_y=1)
    props_woodpile(-w / 2 - 0.7, 0.8)
    props_barrel(w / 2 + 0.55, -1.4)

def build_stone_house():
    random.seed(37)
    w, d = 6.4, 4.8
    stone_footing(w, d, 0.5)
    stone_walls(w, d, 3.6, 0.5)
    rise = slate_roof(w, d, 4.1, pitch_deg=42, overhang=0.35)
    chimney(-w / 2 + 0.6, 0.0, 0.5, 4.1 + rise + 0.8, w=0.8)
    chimney(w / 2 - 0.6, 0.0, 0.5, 4.1 + rise + 0.8, w=0.8)
    door(0.0, -d / 2 - 0.06, 0.5)
    for x in (-1.9, 1.9):
        window(x, -d / 2 - 0.06, 1.9, w=0.8, h=1.0)
        window(x, -d / 2 - 0.06, 3.4, w=0.7, h=0.7, shutters=False)
    window(0.0, d / 2 + 0.06, 2.0, facing_y=1)
    props_barrel(w / 2 + 0.6, -1.6)
    props_barrel(w / 2 + 0.6, -0.9)

def open_shed_roof(w, d, z0, posts_h, pitch_deg=30, mat="Paja"):
    """Cobertizo: postes + techo a dos aguas de paja (para fraguas y talleres abiertos)."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.22, 0.22, posts_h), (sx * w / 2, sy * d / 2, z0 + posts_h / 2), "Madera_Oscura", name="Poste")
    for sy in (-1, 1):
        box((w + 0.3, 0.22, 0.22), (0, sy * d / 2, z0 + posts_h), "Madera_Oscura", name="Viga")
    return thatch_roof(w, d, z0 + posts_h, pitch_deg=pitch_deg, overhang=0.4, layers=3)

def build_storehouse():
    random.seed(51)
    w, d = 7.0, 5.0
    stone_footing(w, d, 0.5)
    timber_walls(w, d, 3.0, 0.5, braces=True)
    thatch_roof(w, d, 3.5, pitch_deg=45, overhang=0.55, layers=5)
    # Portón de carga doble
    for sx in (-1, 1):
        box((1.0, 0.14, 2.4), (sx * 0.52, -d / 2 - 0.07, 1.7), "Madera_Clara", bevel=0.02, name="Porton")
        box((0.9, 0.06, 0.12), (sx * 0.52, -d / 2 - 0.15, 1.2), "Hierro", bevel=0.0, name="Herraje")
        box((0.9, 0.06, 0.12), (sx * 0.52, -d / 2 - 0.15, 2.3), "Hierro", bevel=0.0, name="Herraje")
    box((2.6, 0.25, 0.22), (0, -d / 2 - 0.08, 3.0), "Madera_Oscura", name="Dintel")
    # Rampa y carga en la puerta
    box((2.4, 1.2, 0.18), (0, -d / 2 - 0.65, 0.35), "Madera_Clara", rot=(0.2, 0, 0), name="Rampa")
    for k in range(3):
        props_crate(-w / 2 + 0.4 + k * 0.75, -d / 2 - 1.0, rot=random.uniform(-0.2, 0.2))
    props_crate(-w / 2 + 0.78, -d / 2 - 1.02, z0=0.7, s=0.6, rot=0.15)   # uno encima
    for k in range(2):
        props_barrel(w / 2 + 0.6, -0.8 + k * 0.75)
    for k in range(4):
        box((0.9, 0.55, 0.45), (w / 2 - 0.5 - (k % 2) * 0.95, -d / 2 - 1.0 - (k // 2) * 0.6, 0.23 + (k // 2) * 0.0), "Tela", rot=(0, 0, 0.1), bevel=0.15, name="Fardo")

def build_granary():
    random.seed(61)
    w, d = 5.0, 4.0
    # Piedras de hongo: el granero queda elevado y las ratas no suben
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            x, y = sx * (w / 2 - 0.3), sy * (d / 2 - 0.3)
            cyl(0.18, 0.7, (x, y, 0.35), "Piedra_2", verts=8, name="Pie")
            cyl(0.42, 0.16, (x, y, 0.78), "Piedra_1", verts=10, name="Sombrero")
    box((w + 0.2, d + 0.2, 0.25), (0, 0, 0.98), "Madera_Oscura", name="Plataforma")
    # Paredes de tablas verticales
    box((w, d, 2.4), (0, 0, 2.3), "Madera_Clara", bevel=0.02, name="Tablas")
    for k in range(int(w / 0.35)):
        x = -w / 2 + 0.18 + k * 0.35
        for sy in (-1, 1):
            box((0.05, 0.04, 2.4), (x, sy * (d / 2 + 0.02), 2.3), "Madera_Oscura", bevel=0.0, name="Listón")
    for k in range(int(d / 0.35)):
        y = -d / 2 + 0.18 + k * 0.35
        for sx in (-1, 1):
            box((0.04, 0.05, 2.4), (sx * (w / 2 + 0.02), y, 2.3), "Madera_Oscura", bevel=0.0, name="Listón")
    thatch_roof(w, d, 3.5, pitch_deg=50, overhang=0.6, layers=4)
    box((0.9, 0.12, 1.5), (0, -d / 2 - 0.07, 2.0), "Madera_Oscura", name="Puerta")
    # Escalera suelta (se saca de noche)
    for k in range(5):
        box((0.75, 0.08, 0.05), (0.0, -d / 2 - 0.55 - k * 0.12, 0.25 + k * 0.2), "Madera_Clara", bevel=0.0, name="Peldano")
    for sx in (-1, 1):
        box((0.07, 0.07, 1.3), (sx * 0.38, -d / 2 - 0.8, 0.65), "Madera_Clara", rot=(-0.45, 0, 0), bevel=0.0, name="Larguero")
    for k in range(3):
        box((0.7, 0.45, 0.35), (w / 2 + 0.6, -1 + k * 0.6, 0.18), "Tela", bevel=0.12, name="Saco")

def build_well():
    random.seed(71)
    # Brocal de piedra: dos hiladas trabadas (la de arriba corrida media piedra) y un
    # remate de lajas más ancho, como el pozo de las referencias.
    for row in range(2):
        for k in range(12):
            a = 2 * math.pi * (k + 0.5 * row) / 12
            box((0.5, 0.34, 0.36), (math.cos(a) * 0.85, math.sin(a) * 0.85, 0.19 + row * 0.38),
                random.choice(["Piedra_1", "Piedra_2", "Piedra_3"]), rot=(0, 0, a + math.pi / 2), bevel=0.05, name="Brocal")
    for k in range(10):
        a = 2 * math.pi * k / 10
        box((0.6, 0.42, 0.1), (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.8), "Piedra_1",
            rot=(0, 0, a + math.pi / 2), bevel=0.03, name="Remate")
    cyl(0.72, 0.1, (0, 0, 0.62), "Ventana_Oscura", verts=16, name="Agua")
    # Postes, torno y techito
    for sx in (-1, 1):
        box((0.16, 0.16, 2.0), (sx * 0.95, 0, 1.0), "Madera_Oscura", name="Poste")
    cyl(0.12, 2.1, (0, 0, 1.55), "Madera_Clara", verts=8, rot=(0, math.pi / 2, 0), name="Torno")
    box((0.08, 0.5, 0.08), (1.1, 0.22, 1.55), "Hierro", name="Manivela")
    cyl(0.18, 0.3, (0, 0, 1.05), "Madera_Clara", verts=10, name="Balde")
    slope = math.tan(0.6)
    for side in (-1, 1):
        # El faldón baja hacia afuera: girar con -side (con +side quedaba abierto en V).
        box((2.4, 0.9, 0.06), (0, side * 0.38, 2.22), "Madera_Oscura", rot=(-side * 0.6, 0, 0), bevel=0.0, name="Tejadillo")
        for k in range(3):   # tres hileras de tablillas apoyadas en el tablero, escalonadas
            r = 0.13 + k * 0.26
            z = 2.22 + (0.38 - r) * slope + 0.05 + k * 0.025
            box((2.5, 0.34, 0.05), (0, side * r, z), "Madera_Clara" if k % 2 == 0 else "Paja_Oscura",
                rot=(-side * 0.6, 0, 0), bevel=0.01, name="Tablilla")
    box((2.55, 0.16, 0.16), (0, 0, 2.53), "Madera_Oscura", rot=(math.pi / 4, 0, 0), name="Cumbrera")

def build_lumberjack():
    random.seed(81)
    w, d = 4.6, 3.6
    stone_footing(w, d, 0.4)
    timber_walls(w, d, 2.2, 0.4, braces=False)
    thatch_roof(w, d, 2.6, pitch_deg=48, overhang=0.5, layers=4)
    door(-0.7, -d / 2 - 0.06, 0.4, w=0.9, h=1.8)
    window(0.9, -d / 2 - 0.06, 1.5, w=0.55, h=0.55)
    # Pila grande de troncos y caballete
    for k in range(14):
        r = k // 5; c = k % 5
        cyl(0.2, 2.6, (w / 2 + 1.3, -1.2 + c * 0.42 + r * 0.2, 0.2 + r * 0.36), "Madera_Clara", verts=8, rot=(0, math.pi / 2, math.pi / 2), name="Tronco")
    for sx in (-1, 1):
        box((0.08, 0.08, 1.0), (-w / 2 - 1.2 + sx * 0.25, -0.8, 0.45), "Madera_Oscura", rot=(0, sx * 0.4, 0), name="Caballete")
    cyl(0.18, 1.6, (-w / 2 - 1.2, -0.8, 0.85), "Madera_Clara", verts=8, rot=(math.pi / 2, 0, 0), name="Tronco_Corte")
    cyl(0.35, 0.5, (-w / 2 - 0.7, 0.9, 0.25), "Madera_Clara", verts=10, name="Tocon")
    box((0.06, 0.06, 0.7), (-w / 2 - 0.7, 0.9, 0.75), "Madera_Oscura", rot=(0.3, 0, 0), name="Hacha_Mango")

def build_smokehouse():
    random.seed(91)
    w, d = 4.0, 3.4
    stone_footing(w, d, 0.4)
    timber_walls(w, d, 2.3, 0.4, braces=False)
    rise = thatch_roof(w, d, 2.7, pitch_deg=50, overhang=0.45, layers=4)
    # Respiradero de humo en la cumbrera
    box((0.9, 0.7, 0.5), (0, 0, 2.7 + rise + 0.25), "Madera_Oscura", bevel=0.02, name="Respiradero")
    box((1.2, 0.9, 0.12), (0, 0, 2.7 + rise + 0.55), "Paja_Oscura", bevel=0.04, name="Respiradero_Techo")
    door(0.0, -d / 2 - 0.06, 0.4, w=0.9, h=1.8)
    # Costillar colgado afuera
    box((2.2, 0.1, 0.1), (0, -d / 2 - 0.55, 2.0), "Madera_Oscura", name="Barra")
    for k in range(4):
        box((0.22, 0.12, 0.55), (-0.8 + k * 0.55, -d / 2 - 0.55, 1.62), "Madera_Oscura", bevel=0.05, name="Pieza_Ahumada")
    props_woodpile(w / 2 + 0.7, 0.6)

def build_blacksmith():
    random.seed(101)
    w, d = 5.4, 4.2
    box((w + 0.4, d + 0.4, 0.3), (0, 0, 0.15), "Piedra_2", bevel=0.04, name="Solado")
    rise = open_shed_roof(w, d, 0.3, 2.5, pitch_deg=32)
    # Fragua de piedra con chimenea
    box((1.6, 1.3, 1.0), (-w / 2 + 1.0, d / 2 - 0.8, 0.8), "Piedra_2", bevel=0.05, name="Fragua")
    box((0.9, 0.7, 0.1), (-w / 2 + 1.0, d / 2 - 0.8, 1.34), "Ventana_Oscura", name="Brasas")
    chimney(-w / 2 + 1.0, d / 2 - 0.6, 1.3, 2.8 + rise + 0.8, w=0.9)
    # Yunque sobre tocón
    # Yunque: pie ancho, cintura, mesa, talón y cuerno, sobre un tocón (como el de las referencias)
    ax, ay = 0.3, -0.3
    cyl(0.34, 0.6, (ax, ay, 0.6), "Madera_Clara", verts=10, name="Tocon_Yunque")
    box((0.42, 0.34, 0.1), (ax, ay, 0.95), "Hierro", bevel=0.02, name="Yunque")
    box((0.2, 0.18, 0.16), (ax, ay, 1.08), "Hierro", bevel=0.02, name="Yunque")
    box((0.62, 0.26, 0.13), (ax, ay, 1.225), "Hierro", bevel=0.02, name="Yunque")
    box((0.14, 0.18, 0.1), (ax - 0.37, ay, 1.24), "Hierro", bevel=0.02, name="Yunque")
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.12, radius2=0.01, depth=0.34,
                                    location=(ax + 0.47, ay, 1.24), rotation=(0, math.pi / 2, 0))
    bpy.context.active_object.name = "Cuerno"; bpy.context.active_object.data.materials.append(M("Hierro"))
    box((0.05, 0.38, 0.05), (ax + 0.05, ay + 0.12, 1.32), "Madera_Clara", rot=(0, 0, 0.5), bevel=0.0, name="Mango")
    box((0.16, 0.08, 0.08), (ax - 0.04, ay - 0.04, 1.33), "Hierro", rot=(0, 0, 0.5), bevel=0.01, name="Martillo")
    # Tina de agua, fuelle y herramientas
    cyl(0.45, 0.6, (1.6, 0.9, 0.6), "Madera_Clara", verts=12, name="Tina")
    box((0.9, 0.5, 0.25), (-w / 2 + 2.1, d / 2 - 0.8, 1.1), "Madera_Oscura", rot=(0, 0.3, 0), bevel=0.06, name="Fuelle")
    box((1.8, 0.08, 1.2), (w / 2 - 0.1, 0.0, 1.2), "Madera_Oscura", name="Panel_Herramientas")
    for k in range(5):
        box((0.06, 0.04, 0.6), (w / 2 - 0.16, -0.7 + k * 0.35, 1.25), "Hierro", bevel=0.0, name="Herramienta")
    props_barrel(-w / 2 - 0.5, -1.2)

# ── Piezas extra ────────────────────────────────────────────────────────────

def log_walls(w, d, h, z0):
    """Cabaña de troncos horizontales (cazador): cada tronco es un cilindro."""
    r = 0.16
    n = int(h / (r * 1.9))
    for k in range(n):
        z = z0 + r + k * r * 1.9
        for sy in (-1, 1):
            cyl(r, w + 0.5, (0, sy * d / 2, z), "Madera_Clara" if k % 2 else "Madera_Oscura", verts=8, rot=(0, math.pi / 2, 0), name="Tronco")
        for sx in (-1, 1):
            cyl(r, d + 0.5, (sx * w / 2, 0, z + r * 0.95), "Madera_Clara" if k % 2 == 0 else "Madera_Oscura", verts=8, rot=(math.pi / 2, 0, 0), name="Tronco")
    box((w - 0.1, d - 0.1, h), (0, 0, z0 + h / 2), "Madera_Oscura", bevel=0.0, name="Interior")

def _mound_noise():
    # Ruido ancho para cerros: la esfera es unitaria en local, así que 0.45 da dos o tres lomos por radio.
    t = bpy.data.textures.get("RuidoCerro")
    if t is None:
        t = bpy.data.textures.new("RuidoCerro", "CLOUDS"); t.noise_scale = 0.45; t.noise_depth = 2
    return t

def mound(r, h, loc, mat, strength=0.25):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=1, location=loc)
    o = bpy.context.active_object; o.name = "Monticulo"
    o.scale = (r, r, h); o.data.materials.append(M(mat))
    sub = o.modifiers.new("S", "SUBSURF"); sub.levels = 2; sub.render_levels = 2
    disp = o.modifiers.new("D", "DISPLACE"); disp.texture = _mound_noise(); disp.strength = strength * 0.5
    return o

def tub(x, y, r=0.55, h=0.7, liquid="Ventana_Oscura"):
    cyl(r, h, (x, y, h / 2), "Madera_Clara", verts=14, name="Tina")
    cyl(r * 0.88, 0.05, (x, y, h - 0.06), liquid, verts=14, name="Liquido")
    for zz in (0.12, h - 0.15):
        cyl(r + 0.015, 0.05, (x, y, zz), "Hierro", verts=14, name="Aro")

def rack(x, y, w=2.0, h=1.8, rot=0.0, hang="Tela"):
    for sx in (-1, 1):
        box((0.1, 0.1, h), (x + math.cos(rot) * sx * w / 2, y + math.sin(rot) * sx * w / 2, h / 2), "Madera_Oscura", name="Poste_Rack")
    box((w + 0.2, 0.08, 0.08), (x, y, h), "Madera_Oscura", rot=(0, 0, rot), name="Barra_Rack")
    box((w * 0.8, 0.04, h * 0.6), (x, y, h * 0.62), hang, rot=(0, 0, rot), bevel=0.0, name="Cuero")

# ── Edificios de recursos ──────────────────────────────────────────────────

def build_miner_hut():
    random.seed(111)
    w, d = 4.2, 3.4
    stone_footing(w, d, 0.4)
    stone_walls(w, d, 2.0, 0.4)
    slate_roof(w, d, 2.4, pitch_deg=38, overhang=0.3)
    door(-0.6, -d / 2 - 0.08, 0.4, w=0.85, h=1.7)
    window(0.9, -d / 2 - 0.08, 1.4, w=0.5, h=0.5, shutters=False)
    # Boca de mina en un cerro de roca al costado
    mound(2.6, 2.0, (w / 2 + 2.3, 1.2, 0.0), "Piedra_3", strength=0.35)
    for sx in (-1, 1):
        box((0.22, 0.22, 1.9), (w / 2 + 1.2 + sx * 0.6, -0.2, 0.95), "Madera_Oscura", name="Entibo")
    box((1.6, 0.25, 0.25), (w / 2 + 1.2, -0.2, 1.95), "Madera_Oscura", name="Entibo_Dintel")
    box((1.0, 0.3, 1.6), (w / 2 + 1.2, -0.05, 0.8), "Ventana_Oscura", name="Boca")
    # Vagoneta y montón de piedra
    box((1.0, 0.7, 0.5), (w / 2 + 1.2, -1.4, 0.45), "Madera_Oscura", bevel=0.03, name="Vagoneta")
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl(0.15, 0.08, (w / 2 + 1.2 + sx * 0.35, -1.4 + sy * 0.3, 0.15), "Hierro", verts=10, rot=(0, math.pi / 2, 0), name="Rueda")
    for k in range(10):
        box((random.uniform(0.25, 0.45),) * 3, (-w / 2 - 0.9 + random.uniform(-0.5, 0.5), -0.8 + random.uniform(-0.6, 0.6), 0.18 + (k // 5) * 0.25),
            random.choice(["Piedra_1", "Piedra_2"]), rot=(random.random(), random.random(), random.random()), bevel=0.05, name="Piedra_Suelta")

def build_forager():
    random.seed(121)
    w, d = 3.8, 3.0
    stone_footing(w, d, 0.35)
    timber_walls(w, d, 2.0, 0.35, braces=False)
    thatch_roof(w, d, 2.35, pitch_deg=50, overhang=0.5, layers=4)
    door(0.0, -d / 2 - 0.06, 0.35, w=0.85, h=1.7)
    # Canastos de bayas y secadero de hierbas
    for k in range(3):
        cyl(0.32, 0.4, (-w / 2 - 0.6 + k * 0.75, -d / 2 - 0.9, 0.2), "Madera_Clara", verts=12, name="Canasto")
        for j in range(6):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.08, location=(-w / 2 - 0.6 + k * 0.75 + random.uniform(-0.15, 0.15), -d / 2 - 0.9 + random.uniform(-0.15, 0.15), 0.42))
            o = bpy.context.active_object; o.name = "Baya"; o.data.materials.append(M("Baya"))
    rack(w / 2 + 0.9, 0.0, w=1.8, h=1.6, rot=math.pi / 2, hang="Hierba")

def build_hunter_hut():
    random.seed(131)
    w, d = 4.0, 3.4
    box((w + 0.5, d + 0.5, 0.3), (0, 0, 0.15), "Piedra_2", bevel=0.04, name="Base")
    log_walls(w, d, 2.0, 0.3)
    thatch_roof(w, d, 2.4, pitch_deg=48, overhang=0.6, layers=4)
    door(0.0, -d / 2 - 0.2, 0.3, w=0.85, h=1.7)
    # Cornamenta sobre la puerta
    for sx in (-1, 1):
        box((0.06, 0.06, 0.5), (sx * 0.2, -d / 2 - 0.25, 2.35), "Tela", rot=(0, sx * 0.6, 0), bevel=0.0, name="Asta")
    rack(-w / 2 - 1.1, -0.4, w=1.6, h=1.7, rot=math.pi / 2, hang="Cuero_Crudo")
    rack(w / 2 + 1.1, 0.4, w=1.6, h=1.7, rot=math.pi / 2, hang="Cuero_Crudo")

# ── Producción ─────────────────────────────────────────────────────────────

def build_tannery():
    random.seed(141)
    w, d = 5.0, 3.8
    box((w + 0.3, d + 0.3, 0.25), (0, 0, 0.12), "Piedra_2", bevel=0.04, name="Solado")
    open_shed_roof(w, d, 0.25, 2.3, pitch_deg=34)
    tub(-1.2, -0.6); tub(0.2, -0.6, liquid="Agua_Turbia"); tub(1.5, -0.6, r=0.5, liquid="Tinte")
    rack(-1.0, d / 2 + 1.0, w=2.2, h=1.9, hang="Cuero_Crudo")
    rack(1.6, d / 2 + 1.0, w=2.2, h=1.9, hang="Cuero_Crudo")
    for k in range(3):
        box((0.9, 0.6, 0.12), (w / 2 + 0.7, -1.0 + k * 0.1, 0.06 + k * 0.12), "Cuero_Crudo", rot=(0, 0, k * 0.2), bevel=0.03, name="Pila_Cueros")

def build_mill():
    """Molino de viento: torre de piedra troncocónica, sombrerete de madera y aspas."""
    random.seed(151)
    h = 7.5
    for k in range(int(h / 0.5)):
        z = 0.25 + k * 0.5
        rr = 2.4 - 0.7 * (z / h)
        cyl(rr, 0.46, (0, 0, z), random.choice(["Piedra_1", "Piedra_2", "Piedra_3"]), verts=16, name="Anillo_Piedra")
    cyl(1.65, 0.3, (0, 0, h + 0.1), "Madera_Oscura", verts=16, name="Brocal")
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=1.9, radius2=0.25, depth=2.0, location=(0, 0, h + 1.2))
    cap = bpy.context.active_object; cap.name = "Sombrerete"; cap.data.materials.append(M("Paja"))
    organic(cap, cuts=2, strength=0.08)
    # Eje y aspas (nodo propio "Aspas" para que el juego las haga girar)
    hub_y = -2.15
    cyl(0.25, 0.9, (0, hub_y + 0.2, h + 0.6), "Madera_Oscura", verts=10, rot=(math.pi / 2, 0, 0), name="Eje")
    blades = []
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * 2.6, hub_y, h + 0.6 + math.sin(a) * 2.6), rotation=(0, -a, 0))
        bl = bpy.context.active_object; bl.name = "Aspas_Brazo"; bl.scale = (5.0, 0.08, 0.12); bl.data.materials.append(M("Madera_Oscura")); blades.append(bl)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * 3.1, hub_y - 0.03, h + 0.6 + math.sin(a) * 3.1), rotation=(0, -a, 0))
        sail = bpy.context.active_object; sail.name = "Aspas_Vela"; sail.scale = (3.6, 0.03, 0.9); sail.data.materials.append(M("Tela")); blades.append(sail)
    global PIVOTS
    PIVOTS["Aspas"] = (0.0, hub_y, h + 0.6)
    door(0.0, -2.38, 0.0, w=0.9, h=1.9)
    window(0.0, -2.0, 3.8, w=0.45, h=0.55, shutters=False)
    for k in range(4):
        box((0.8, 0.5, 0.4), (2.3 + (k % 2) * 0.85, -1.5 - (k // 2) * 0.55, 0.2), "Tela", bevel=0.15, name="Saco")
    return blades

def build_bakery():
    random.seed(161)
    w, d = 5.2, 4.0
    stone_footing(w, d, 0.5)
    stone_walls(w, d, 2.6, 0.5)
    rise = thatch_roof(w, d, 3.1, pitch_deg=46, overhang=0.5, layers=5)
    chimney(w / 2 - 0.6, 0.8, 0.5, 3.1 + rise + 0.7)
    door(-0.9, -d / 2 - 0.08, 0.5)
    window(1.2, -d / 2 - 0.08, 1.8)
    # Horno de cúpula afuera
    box((2.0, 2.0, 0.6), (-w / 2 - 1.3, -0.3, 0.3), "Piedra_2", bevel=0.05, name="Base_Horno")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=7, radius=0.95, location=(-w / 2 - 1.3, -0.3, 0.6))
    dome = bpy.context.active_object; dome.scale = (1, 1, 0.8); dome.name = "Horno"; dome.data.materials.append(M("Adobe"))
    box((0.5, 0.3, 0.45), (-w / 2 - 1.3, -1.25, 0.88), "Ventana_Oscura", name="Boca_Horno")
    # Mesa con hogazas
    box((1.4, 0.7, 0.08), (0.9, -d / 2 - 1.1, 0.8), "Madera_Clara", name="Mesa")
    for sx in (-1, 1):
        box((0.08, 0.6, 0.78), (0.9 + sx * 0.6, -d / 2 - 1.1, 0.39), "Madera_Oscura", name="Pata")
    for k in range(4):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.16, location=(0.45 + k * 0.3, -d / 2 - 1.1, 0.9))
        o = bpy.context.active_object; o.scale = (1.3, 1, 0.7); o.name = "Hogaza"; o.data.materials.append(M("Pan"))
    props_woodpile(w / 2 + 0.7, -0.6)

def build_charcoal_kiln():
    random.seed(171)
    mound(2.6, 1.7, (0, 0, 0.0), "Tierra_Quemada", strength=0.22)
    cyl(0.25, 0.4, (0, 0, 1.75), "Ventana_Oscura", verts=10, name="Respiradero")
    for a in range(5):
        ang = a * 2 * math.pi / 5
        cyl(0.12, 0.3, (math.cos(ang) * 2.0, math.sin(ang) * 2.0, 0.7), "Ventana_Oscura", verts=8, name="Tiro")
    # Pilas de leña para cargar y sacos de carbón
    for k in range(12):
        r = k // 4; c = k % 4
        cyl(0.13, 1.2, (3.4, -1.0 + c * 0.3 + r * 0.15, 0.14 + r * 0.24), "Madera_Clara", verts=7, rot=(0, math.pi / 2, 0), name="Lena")
    for k in range(3):
        box((0.7, 0.45, 0.4), (-3.2 + k * 0.1, -0.8 + k * 0.55, 0.2), "Carbon", bevel=0.12, name="Saco_Carbon")
    box((0.08, 0.08, 1.6), (-2.6, 1.6, 0.8), "Madera_Oscura", rot=(0.2, 0, 0), name="Pala")

def build_smelter():
    random.seed(181)
    box((5.6, 4.4, 0.25), (0, 0, 0.12), "Piedra_2", bevel=0.04, name="Solado")
    open_shed_roof(5.0, 3.8, 0.25, 2.6, pitch_deg=30)
    # Horno de reducción troncocónico de piedra (fuera del techo)
    for k in range(9):
        z = 0.4 + k * 0.4
        cyl(1.1 - k * 0.06, 0.38, (2.8, 1.6, z), random.choice(["Piedra_2", "Piedra_3"]), verts=12, name="Horno_Anillo")
    cyl(0.5, 0.3, (2.8, 1.6, 4.0), "Ventana_Oscura", verts=10, name="Boca_Superior")
    box((0.6, 0.4, 0.5), (2.8, 0.55, 0.55), "Brasas", name="Sangria")
    box((1.0, 0.6, 0.3), (1.6, 1.4, 0.9), "Madera_Oscura", rot=(0, 0.35, 0), bevel=0.06, name="Fuelle")
    for k in range(8):
        box((0.3, 0.3, 0.25), (-1.5 + random.uniform(-0.5, 0.5), -0.9 + random.uniform(-0.4, 0.4), 0.37 + (k // 4) * 0.2),
            "Mineral", rot=(random.random(), random.random(), 0), bevel=0.05, name="Mineral")
    for k in range(4):
        box((0.45, 0.2, 0.12), (0.8 + k * 0.5, -1.2, 0.33), "Hierro", bevel=0.02, name="Lingote")

def build_sawmill():
    random.seed(191)
    w, d = 7.0, 4.0
    box((w + 0.4, d + 0.4, 0.25), (0, 0, 0.12), "Madera_Oscura", bevel=0.03, name="Tarima")
    open_shed_roof(w, d, 0.25, 2.8, pitch_deg=28)
    # Caballete alto con tronco y sierra de dos hombres
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.16, 0.16, 1.6), (sx * 1.6, sy * 0.35, 1.05), "Madera_Oscura", rot=(sy * 0.15, 0, 0), name="Pata_Caballete")
    cyl(0.28, 4.2, (0, 0, 1.95), "Madera_Clara", verts=10, rot=(0, math.pi / 2, 0), name="Tronco_Aserrado")
    box((0.04, 0.5, 2.4), (0.6, 0, 1.95), "Hierro", bevel=0.0, name="Sierra")
    # Pila de tablones
    for k in range(10):
        box((3.2, 0.32, 0.06), (0.0, -d / 2 - 1.0 + (k % 4) * 0.34, 0.06 + (k // 4) * 0.07), "Madera_Clara", bevel=0.0, name="Tablon")
    for k in range(6):
        cyl(0.25, 3.6, (0.0, d / 2 + 1.0 + (k % 3) * 0.5, 0.25 + (k // 3) * 0.45), "Madera_Clara", verts=9, rot=(0, math.pi / 2, 0), name="Tronco")

def build_saltworks():
    random.seed(201)
    # Eras de evaporación: marcos de madera con salmuera y sal
    for i in range(3):
        x = -3.0 + i * 2.6
        box((2.4, 3.4, 0.2), (x, 0.9, 0.1), "Madera_Oscura", bevel=0.02, name="Era")
        box((2.1, 3.1, 0.06), (x, 0.9, 0.2), "Sal" if i != 1 else "Salmuera", bevel=0.0, name="Sal")
        for k in range(4):
            bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.22, radius2=0.0, depth=0.3, location=(x + random.uniform(-0.6, 0.6), 0.9 + random.uniform(-1.0, 1.0), 0.38))
            o = bpy.context.active_object; o.name = "Monton_Sal"; o.data.materials.append(M("Sal"))
    # Cobertizo de cocción con caldero
    open_shed_roof(3.0, 2.4, 0.0, 2.2, pitch_deg=30)
    for k in range(6):
        a = k * math.pi / 3
        box((0.4, 0.3, 0.5), (0.0 + math.cos(a) * 0.65, -2.6 + math.sin(a) * 0.65, 0.25), "Piedra_2", rot=(0, 0, a), bevel=0.04, name="Fogon")
    cyl(0.6, 0.55, (0.0, -2.6, 0.75), "Hierro", verts=14, name="Caldero")
    cyl(0.52, 0.04, (0.0, -2.6, 1.0), "Salmuera", verts=14, name="Salmuera_Caldero")
    props_woodpile(2.0, -2.8)

def build_latrine():
    random.seed(211)
    box((1.4, 1.4, 0.15), (0, 0, 0.08), "Piedra_2", bevel=0.03, name="Base")
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.1, 0.1, 2.0), (sx * 0.62, sy * 0.62, 1.08), "Madera_Oscura", name="Poste")
    for side in range(4):
        for k in range(5):
            off = -0.5 + k * 0.25
            if side == 0 and abs(off) < 0.3: continue
            loc = [(off, -0.64), (0.64, off), (off, 0.64), (-0.64, off)][side]
            box((0.24 if side % 2 == 0 else 0.04, 0.04 if side % 2 == 0 else 0.24, 1.9), (loc[0], loc[1], 1.08), "Madera_Clara", bevel=0.0, name="Tabla")
    box((0.6, 0.05, 1.8), (0.0, -0.66, 1.03), "Madera_Clara", bevel=0.0, name="Puerta")
    box((0.12, 0.06, 0.12), (0.0, -0.7, 1.7), "Ventana_Oscura", bevel=0.0, name="Media_Luna")
    box((1.7, 1.7, 0.1), (0, 0.1, 2.15), "Madera_Oscura", rot=(0.18, 0, 0), bevel=0.02, name="Techo")

def build_herbalist():
    random.seed(221)
    w, d = 4.4, 3.4
    stone_footing(w, d, 0.4)
    timber_walls(w, d, 2.1, 0.4, braces=True)
    rise = thatch_roof(w, d, 2.5, pitch_deg=50, overhang=0.5, layers=4)
    chimney(-w / 2 + 0.5, -0.6, 0.4, 2.5 + rise + 0.5, w=0.6)
    door(0.6, -d / 2 - 0.06, 0.4, w=0.85, h=1.7)
    window(-0.9, -d / 2 - 0.06, 1.5, w=0.55, h=0.55)
    # Huerta de hierbas en canteros
    for k in range(3):
        box((1.0, 2.2, 0.25), (w / 2 + 1.0 + k * 1.15, 0.0, 0.12), "Madera_Oscura", bevel=0.02, name="Cantero")
        box((0.9, 2.1, 0.08), (w / 2 + 1.0 + k * 1.15, 0.0, 0.26), "Tierra_Quemada", bevel=0.0, name="Tierra")
        for j in range(5):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.17, location=(w / 2 + 1.0 + k * 1.15 + random.uniform(-0.25, 0.25), -0.8 + j * 0.4, 0.42))
            o = bpy.context.active_object; o.name = "Planta"; o.scale = (1, 1, 0.8)
            o.data.materials.append(M(random.choice(["Hierba", "Hierba_Clara", "Flor"])))
    box((2.4, 0.08, 0.08), (0, -d / 2 - 0.5, 2.05), "Madera_Oscura", name="Barra_Secado")
    for k in range(6):
        box((0.14, 0.14, 0.45), (-1.0 + k * 0.4, -d / 2 - 0.5, 1.78), "Hierba", bevel=0.04, name="Manojo")

# ── Militar y puerto ───────────────────────────────────────────────────────

def build_barracks():
    random.seed(231)
    w, d = 8.0, 4.6
    stone_footing(w, d, 0.6)
    timber_walls(w, d, 2.7, 0.6, braces=True)
    thatch_roof(w, d, 3.3, pitch_deg=44, overhang=0.55, layers=5)
    door(0.0, -d / 2 - 0.06, 0.6, w=1.2, h=2.1)
    for x in (-2.6, 2.6):
        window(x, -d / 2 - 0.06, 2.0, w=0.6, h=0.6)
    # Armero con lanzas y escudos, y mástil con estandarte
    box((2.4, 0.5, 0.1), (-w / 2 - 1.4, -1.0, 1.4), "Madera_Oscura", name="Armero")
    for k in range(6):
        box((0.05, 0.05, 2.2), (-w / 2 - 2.4 + k * 0.38, -1.0, 1.1), "Madera_Clara", rot=(0.12, 0, 0), bevel=0.0, name="Lanza")
    for k in range(3):
        cyl(0.4, 0.08, (-w / 2 - 2.0 + k * 0.85, -0.6, 0.7), "Escudo", verts=12, rot=(math.pi / 2, 0, 0), name="Escudo")
    cyl(0.07, 5.5, (w / 2 + 1.0, -d / 2 - 0.4, 2.75), "Madera_Oscura", verts=8, name="Mastil")
    box((1.3, 0.04, 0.9), (w / 2 + 1.7, -d / 2 - 0.4, 4.8), "Estandarte", bevel=0.0, name="Estandarte")

def build_watchtower():
    random.seed(241)
    top = 3.1   # WatchmanState._tower_top_y: el vigía queda parado acá
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.25, 0.25, top + 2.4), (sx * 1.2, sy * 1.2, (top + 2.4) / 2), "Madera_Oscura", rot=(sy * -0.05, sx * 0.05, 0), name="Pie")
    for zz in (1.2, top - 0.1):
        for side in range(4):
            loc = [(0, -1.2), (1.2, 0), (0, 1.2), (-1.2, 0)][side]
            box((2.6 if side % 2 == 0 else 0.15, 0.15 if side % 2 == 0 else 2.6, 0.15), (loc[0], loc[1], zz), "Madera_Oscura", name="Travesano")
    # Cruces de San Andrés
    for side in range(4):
        loc = [(0, -1.22), (1.22, 0), (0, 1.22), (-1.22, 0)][side]
        for s in (-1, 1):
            box((2.7 if side % 2 == 0 else 0.1, 0.1 if side % 2 == 0 else 2.7, 0.1), (loc[0], loc[1], (1.2 + top) / 2),
                "Madera_Oscura", rot=(0, s * 0.6, 0) if side % 2 == 0 else (s * 0.6, 0, 0), name="Cruz")
    box((3.0, 3.0, 0.15), (0, 0, top), "Madera_Clara", bevel=0.02, name="Plataforma")
    # Parapeto de tablas
    for side in range(4):
        loc = [(0, -1.45), (1.45, 0), (0, 1.45), (-1.45, 0)][side]
        box((3.0 if side % 2 == 0 else 0.08, 0.08 if side % 2 == 0 else 3.0, 0.9), (loc[0], loc[1], top + 0.5), "Madera_Clara", bevel=0.0, name="Parapeto")
    thatch_roof(2.8, 2.8, top + 2.3, pitch_deg=40, overhang=0.45, layers=3)
    for k in range(12):
        box((0.6, 0.06, 0.05), (0.0, -1.7 - k * 0.04, 0.2 + k * 0.25), "Madera_Clara", bevel=0.0, name="Peldano")
    for sx in (-1, 1):
        box((0.07, 0.07, 3.4), (sx * 0.3, -1.95, 1.6), "Madera_Clara", rot=(-0.16, 0, 0), bevel=0.0, name="Larguero")
    cyl(0.25, 0.4, (0.9, 0.9, top + 0.3), "Hierro", verts=10, name="Brasero")

def build_dock():
    """Muelle: tablazón sobre pilotes que entra al mar (−Y en Blender = +Z en Godot)."""
    random.seed(251)
    L, W = 10.0, 3.2
    for k in range(int(L / 0.35)):
        y = -k * 0.35 - 0.2
        box((W + random.uniform(-0.08, 0.08), 0.33, 0.1), (random.uniform(-0.04, 0.04), y, 0.35), random.choice(["Madera_Clara", "Madera_Clara", "Madera_Oscura"]), bevel=0.01, name="Tablon")
    for k in range(5):
        y = -0.6 - k * (L - 1.0) / 4
        for sx in (-1, 1):
            cyl(0.16, 3.2, (sx * (W / 2 - 0.1), y, -1.15), "Madera_Oscura", verts=9, name="Pilote")
    for sy in (-L + 0.4,):
        for sx in (-1, 1):
            cyl(0.18, 0.9, (sx * (W / 2 - 0.3), sy, 0.8), "Madera_Oscura", verts=10, name="Bolardo")
            cyl(0.24, 0.12, (sx * (W / 2 - 0.3), sy, 0.47), "Cuerda", verts=12, name="Cabo")
    for k in range(3):
        box((0.7, 0.7, 0.7), (W / 2 - 0.5, -1.5 - k * 0.8, 0.75), "Madera_Clara", rot=(0, 0, random.uniform(-0.2, 0.2)), bevel=0.04, name="Cajon")
    props_barrel(-W / 2 + 0.5, -2.0, z0=0.4)
    props_barrel(-W / 2 + 0.5, -2.7, z0=0.4)
    cyl(0.07, 2.4, (-W / 2 + 0.2, -L + 0.3, 1.55), "Madera_Oscura", verts=8, name="Poste_Farol")
    box((0.3, 0.3, 0.35), (-W / 2 + 0.2, -L + 0.3, 2.8), "Brasas", name="Farol")

def _fish(x, y, z, rot_z=0.0, scale=1.0, hanging=True):
    """Un pescado: elipsoide aplastado con cola. Colgado mira hacia abajo."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=1.0, location=(x, y, z))
    o = bpy.context.active_object; o.name = "Pescado"
    o.scale = (0.045 * scale, 0.025 * scale, 0.17 * scale) if hanging else (0.17 * scale, 0.045 * scale, 0.03 * scale)
    o.rotation_euler = (0, 0, rot_z)
    o.data.materials.append(M("Pescado"))
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.06 * scale, radius2=0.0, depth=0.08 * scale,
        location=(x, y, z - 0.19 * scale) if hanging else (x + 0.2 * scale, y, z))
    t = bpy.context.active_object; t.name = "Cola"
    if not hanging: t.rotation_euler = (0, math.pi / 2, 0)
    t.data.materials.append(M("Pescado"))

def _upturned_boat(x, y, z, length=3.4, beam=1.15):
    """Bote dado vuelta: medio casco (la quilla arriba) con su quilla de madera."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=10, radius=1.0, location=(0, 0, 0))
    o = bpy.context.active_object; o.name = "Bote"
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.02], context="VERTS")
    bm.to_mesh(o.data); bm.free()
    o.scale = (beam / 2, length / 2, 0.42)
    o.location = (x, y, z)
    o.data.materials.append(M("Madera_Oscura"))
    sol = o.modifiers.new("Grosor", "SOLIDIFY"); sol.thickness = 0.05
    box((0.08, length * 0.96, 0.08), (x, y, z + 0.42), "Madera_Clara", bevel=0.01, name="Quilla")
    for k in range(4):
        box((beam * 0.9, 0.04, 0.03), (x, y - length * 0.3 + k * length * 0.2, z + 0.02), "Madera_Clara", bevel=0.0, name="Banco")

def build_fisher_hut():
    """Cabaña del pescador: casa chica, secadero con pescado, red tendida y un bote
    dado vuelta sobre caballetes. El agua queda al frente (−Y en Blender)."""
    random.seed(271)
    w, d = 3.6, 3.0
    stone_footing(w, d, 0.4)
    timber_walls(w, d, 1.9, 0.4, braces=False)
    thatch_roof(w, d, 2.3, pitch_deg=50, overhang=0.5, layers=4)
    door(0.6, -d / 2 - 0.06, 0.4, w=0.85, h=1.7)
    window(-0.8, -d / 2 - 0.06, 1.45, w=0.5, h=0.5, shutters=True)
    # Secadero: dos caballetes en A y tres varas con pescado colgado
    rx, ry = w / 2 + 1.5, 0.3
    for sy in (-1, 1):
        for sx in (-1, 1):
            box((0.09, 0.09, 2.1), (rx + sx * 0.35, ry + sy * 1.1, 1.0), "Madera_Oscura", rot=(0, -sx * 0.17, 0), name="Pata_Secadero")
    for k, zz in enumerate((1.15, 1.5, 1.85)):
        box((0.05, 2.5, 0.05), (rx + (k - 1) * 0.12, ry, zz), "Madera_Clara", bevel=0.0, name="Vara")
        for j in range(7):
            _fish(rx + (k - 1) * 0.12, ry - 1.0 + j * 0.33 + random.uniform(-0.05, 0.05), zz - 0.2, rot_z=random.uniform(-0.4, 0.4), scale=random.uniform(0.85, 1.15))
    # Red tendida entre dos postes, con corchos arriba
    nx, ny = -w / 2 - 1.2, 0.9
    for sy in (-1, 1):
        box((0.1, 0.1, 2.2), (nx, ny + sy * 1.2, 1.1), "Madera_Oscura", name="Poste_Red")
    box((0.05, 2.3, 1.6), (nx, ny, 1.25), "Red", bevel=0.0, name="Red")
    box((0.04, 2.4, 0.04), (nx, ny, 2.05), "Cuerda", bevel=0.0, name="Cabo_Red")
    for k in range(8):
        cyl(0.06, 0.1, (nx + 0.03, ny - 1.05 + k * 0.3, 2.0), "Corcho", verts=8, rot=(0, math.pi / 2, 0), name="Corcho")
    # Bote dado vuelta sobre dos caballetes, al frente
    bx, by = -1.4, -d / 2 - 2.0
    for sy in (-1, 1):
        box((1.3, 0.12, 0.12), (bx, by + sy * 1.0, 0.6), "Madera_Oscura", name="Caballete")
        for sx in (-1, 1):
            box((0.08, 0.08, 0.65), (bx + sx * 0.5, by + sy * 1.0, 0.3), "Madera_Oscura", rot=(0, sx * 0.25, 0), name="Pata_Caballete")
    _upturned_boat(bx, by, 0.66)
    box((0.06, 2.6, 0.06), (bx + 1.0, by + 0.2, 0.05), "Madera_Clara", rot=(0, 0, 0.12), bevel=0.0, name="Remo")
    box((0.22, 0.5, 0.03), (bx + 1.05, by + 1.45, 0.05), "Madera_Clara", rot=(0, 0, 0.12), bevel=0.0, name="Pala_Remo")
    # Barriles y canasto con pescado
    props_barrel(w / 2 + 0.4, -d / 2 - 0.7)
    props_barrel(w / 2 + 0.9, -d / 2 - 0.2)
    cyl(0.36, 0.35, (1.2, -d / 2 - 1.3, 0.18), "Madera_Clara", verts=12, name="Canasto")
    for j in range(5):
        _fish(1.2 + random.uniform(-0.18, 0.18), -d / 2 - 1.3 + random.uniform(-0.15, 0.15), 0.38, rot_z=random.uniform(0, 3.1), scale=0.85, hanging=False)

def build_kitchen():
    """Cocina comunal: cobertizo abierto de paja con fogón de piedra, caldero sobre
    trípode, mesa larga con cuencos, bancos, barriles y leña."""
    random.seed(281)
    w, d = 5.2, 3.6
    # Piso de lajas
    box((w + 0.8, d + 0.8, 0.18), (0, 0, 0.09), "Piedra_2", bevel=0.04, name="Piso")
    for k in range(14):
        box((random.uniform(0.6, 1.0), random.uniform(0.5, 0.9), 0.04), (random.uniform(-w / 2, w / 2), random.uniform(-d / 2, d / 2), 0.19),
            random.choice(["Piedra_1", "Piedra_3"]), rot=(0, 0, random.uniform(0, 3.1)), bevel=0.02, name="Laja")
    open_shed_roof(w, d, 0.18, 2.4, pitch_deg=40)
    # Fogón: anillo de piedras con brasas, trípode y caldero
    fx, fy = -1.0, 0.2
    for k in range(9):
        a = k * math.tau / 9
        box((0.32, 0.26, 0.24), (fx + math.cos(a) * 0.62, fy + math.sin(a) * 0.62, 0.32), random.choice(["Piedra_1", "Piedra_2"]),
            rot=(0, 0, a), bevel=0.05, name="Piedra_Fogon")
    box((0.8, 0.8, 0.08), (fx, fy, 0.24), "Carbon", bevel=0.02, name="Ceniza")
    for k in range(5):
        box((0.12, 0.12, 0.12), (fx + random.uniform(-0.25, 0.25), fy + random.uniform(-0.25, 0.25), 0.3), "Brasas", bevel=0.03, name="Brasa")
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        box((0.07, 0.07, 1.8), (fx + math.cos(a) * 0.45, fy + math.sin(a) * 0.45, 1.05), "Madera_Oscura",
            rot=(math.sin(a) * 0.25, -math.cos(a) * 0.25, 0), name="Tripode")
    cyl(0.03, 0.9, (fx, fy, 1.45), "Hierro", verts=6, name="Cadena")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.42, location=(fx, fy, 0.82))
    o = bpy.context.active_object; o.name = "Caldero"; o.scale = (1.0, 1.0, 0.8); o.data.materials.append(M("Hierro"))
    cyl(0.36, 0.04, (fx, fy, 1.12), "Guiso", verts=16, name="Guiso")
    # Mesa larga con cuencos y verduras, y dos bancos
    tx, ty = 1.3, 0.0
    box((0.9, 2.6, 0.08), (tx, ty, 0.95), "Madera_Clara", bevel=0.02, name="Tablero")
    for sy in (-1, 1):
        box((0.7, 0.1, 0.78), (tx, ty + sy * 1.1, 0.56), "Madera_Oscura", name="Pata_Mesa")
    for sx in (-1, 1):
        box((0.3, 2.4, 0.06), (tx + sx * 0.85, ty, 0.5), "Madera_Clara", bevel=0.01, name="Banco")
        for sy in (-1, 1):
            box((0.25, 0.08, 0.32), (tx + sx * 0.85, ty + sy * 1.0, 0.33), "Madera_Oscura", name="Pata_Banco")
    for k in range(5):
        y = ty - 1.0 + k * 0.5
        cyl(0.12, 0.08, (tx + random.choice([-0.2, 0.2]), y, 1.03), "Ceramica", verts=10, name="Cuenco")
        cyl(0.1, 0.02, (tx + random.choice([-0.2, 0.2]), y, 1.08), "Guiso", verts=10, name="Guiso_Cuenco")
    for k in range(4):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.09, location=(tx + random.uniform(-0.3, 0.3), ty + 1.0 + random.uniform(-0.1, 0.1), 1.07))
        o = bpy.context.active_object; o.name = "Verdura"; o.data.materials.append(M(random.choice(["Verdura", "Pan"])))
    # Ristras colgadas de la viga, barriles y leña
    for k in range(4):
        box((0.06, 0.06, 0.55), (-w / 2 + 0.6 + k * 0.4, d / 2 - 0.1, 2.15), random.choice(["Hierba", "Tinte", "Pan"]), bevel=0.02, name="Ristra")
    props_barrel(w / 2 + 0.6, d / 2 - 0.4)
    props_barrel(w / 2 + 0.6, d / 2 - 1.2)
    props_woodpile(-w / 2 - 0.9, -0.6)

def build_farm():
    """Casa de campo con granero chico y almiares (el campo lo dibuja FarmManager)."""
    random.seed(261)
    w, d = 5.0, 3.8
    stone_footing(w, d, 0.5)
    timber_walls(w, d, 2.4, 0.5, braces=True)
    rise = thatch_roof(w, d, 2.9, pitch_deg=48, overhang=0.5, layers=4)
    door(-0.8, -d / 2 - 0.06, 0.5)
    window(1.1, -d / 2 - 0.06, 1.7)
    for k in range(2):
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=1.0, radius2=0.15, depth=2.0, location=(w / 2 + 1.4, -1.0 + k * 2.2, 1.0))
        o = bpy.context.active_object; o.name = "Almiar"; o.data.materials.append(M("Paja"))
        organic(o, cuts=2, strength=0.08)
    box((1.6, 0.8, 0.5), (-w / 2 - 1.2, -0.9, 0.25), "Madera_Oscura", bevel=0.03, name="Carreta")
    for sy in (-1, 1):
        cyl(0.45, 0.1, (-w / 2 - 1.2, -0.9 + sy * 0.45, 0.45), "Madera_Oscura", verts=12, rot=(math.pi / 2, 0, 0), name="Rueda")

def build_tide_temple():
    """Templo de las mareas: capilla de piedra con techo de pizarra, una espadaña con
    campana en un extremo y, al frente (−Y), la pila de marea: una pileta de piedra
    con agua de mar y una estela con la ola tallada."""
    random.seed(888)
    w, d = 7.2, 4.6
    stone_footing(w, d, 0.6)
    stone_walls(w, d, 3.4, 0.6)
    rise = slate_roof(w, d, 4.0, pitch_deg=48, overhang=0.35)
    door(0.0, -d / 2 - 0.06, 0.6, w=1.2, h=2.3)
    # Ventanas altas y angostas, de a pares
    for x in (-2.4, -1.5, 1.5, 2.4):
        window(x, -d / 2 - 0.06, 2.6, w=0.38, h=1.3, shutters=False)
        window(x, d / 2 + 0.06, 2.6, facing_y=1, w=0.38, h=1.3, shutters=False)
    # Espadaña: muro que sube por encima del techo en el extremo +X, con un arco y la campana
    ex = w / 2 + 0.05
    ztop = 4.0 + rise + 1.7
    box((0.5, 2.2, ztop - 0.6), (ex, 0, 0.6 + (ztop - 0.6) / 2), "Piedra_2", bevel=0.04, name="Espadana")
    box((0.62, 2.4, 0.22), (ex, 0, ztop + 0.08), "Piedra_Moldura", bevel=0.03, name="Espadana_Remate")
    box((0.56, 0.85, 1.05), (ex, 0, ztop - 0.75), "Ventana_Oscura", bevel=0.0, name="Arco")
    cyl(0.3, 0.55, (ex, 0, ztop - 0.75), "Hierro", verts=12, name="Campana")
    cyl(0.05, 0.9, (ex, 0, ztop - 0.35), "Madera_Oscura", verts=6, rot=(math.pi / 2, 0, 0), name="Yugo")
    # Pila de marea al frente: pileta de sillares con agua y una estela con la ola
    py = -d / 2 - 2.4
    for sx in (-1, 1):
        box((0.3, 1.9, 0.55), (sx * 1.0, py, 0.28), "Piedra_1", bevel=0.04, name="Pila")
    for sy in (-1, 1):
        box((2.3, 0.3, 0.55), (0, py + sy * 0.8, 0.28), "Piedra_1", bevel=0.04, name="Pila")
    box((1.75, 1.35, 0.06), (0, py, 0.45), "Salmuera", bevel=0.0, name="Agua_Pila")
    box((0.5, 0.22, 1.4), (0, py + 1.15, 0.7), "Piedra_2", bevel=0.05, name="Estela")
    for k in range(3):
        box((0.32, 0.06, 0.06), (-0.08 + (k % 2) * 0.12, py + 1.04, 0.95 + k * 0.18), "Salmuera", rot=(0, 0.35 if k % 2 else -0.35, 0), bevel=0.0, name="Ola_Tallada")
    # Dos faroles de piedra junto a la puerta
    for sx in (-1, 1):
        box((0.28, 0.28, 1.1), (sx * 1.0, -d / 2 - 0.55, 0.55), "Piedra_3", bevel=0.03, name="Farol")
        box((0.34, 0.34, 0.26), (sx * 1.0, -d / 2 - 0.55, 1.23), "Brasas", bevel=0.02, name="Farol_Luz")

# ── Campamento del naufragio (el arranque de la partida) ───────────────────
# "Ocho personas llegan a la playa y suben hasta el primer claro con lo poco que el
# mar devolvió" (OpeningScenario). Dos piezas sueltas, porque BuildingVisuals las
# acomoda por separado: la carpa y la fogata (la fogata con el fuego en el origen,
# donde el juego pone las partículas y la luz).

def _tri_prism(pts2d, y0, y1, mat, name):
    """Prisma de sección triangular (x, z) entre y0 e y1: el fondo cerrado de la carpa."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in pts2d]
    b = [bm.verts.new((x, y1, z)) for x, z in pts2d]
    bm.faces.new(a[::-1]); bm.faces.new(b)
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((a[i], a[j], b[j], b[i]))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def build_camp_tent():
    """La vela del barco tendida sobre un remo: carpa a dos aguas con el frente abierto,
    remiendos, vientos con estacas y lo rescatado alrededor."""
    random.seed(131)
    L, half_w, top = 3.6, 1.55, 2.15
    ang = math.atan2(top, half_w)
    slope_len = math.hypot(top, half_w)
    for sx in (-1, 1):   # faldones de lona
        box((0.06, L, slope_len), (sx * half_w / 2, 0, top / 2), "Vela",
            rot=(0, -sx * (math.pi / 2 - ang), 0), bevel=0.0, name="Lona")
        for k in range(2):   # remiendos de otra tela
            u = random.uniform(0.3, 0.7); v = random.uniform(-0.3, 0.3)
            box((0.07, random.uniform(0.5, 0.8), random.uniform(0.35, 0.55)),
                (sx * half_w * (1 - u) + sx * 0.02, v * L, top * u), "Vela_Remiendo",
                rot=(0, -sx * (math.pi / 2 - ang), 0), bevel=0.0, name="Remiendo")
    # fondo cerrado; el frente (-Y) queda abierto
    _tri_prism([(-half_w, 0.0), (half_w, 0.0), (0.0, top)], L / 2 - 0.06, L / 2, "Vela", "Lona_Fondo")
    # el remo hace de cumbrera, sobre dos horquillas
    cyl(0.07, L + 1.1, (0, -0.25, top + 0.05), "Madera_Clara", verts=8, rot=(math.pi / 2, 0, 0), name="Remo")
    box((0.22, 0.6, 0.05), (0, -L / 2 - 0.95, top + 0.05), "Madera_Clara", bevel=0.01, name="Pala_Remo")
    for y in (-L / 2 - 0.05, L / 2 + 0.05):
        box((0.1, 0.1, top + 0.1), (0, y, (top + 0.1) / 2), "Madera_Oscura", bevel=0.01, name="Horquilla")
    # vientos y estacas
    for sx in (-1, 1):
        for y in (-L / 2 + 0.3, L / 2 - 0.3):
            gx = sx * (half_w + 0.9)
            box((0.06, 0.06, 0.35), (gx, y, 0.12), "Madera_Oscura", rot=(0, sx * 0.3, 0), bevel=0.0, name="Estaca")
            mid = Vector(((sx * half_w * 0.55 + gx) / 2, y, (top * 0.45) / 2 + 0.1))
            d = Vector((gx - sx * half_w * 0.55, 0, 0.2 - top * 0.45))
            box((d.length, 0.025, 0.025), mid, "Cuerda", rot=(0, -math.atan2(d.z, d.x), 0), bevel=0.0, name="Viento")
    # adentro: dos petates
    for x in (-0.6, 0.6):
        box((0.7, 1.8, 0.12), (x, 0.3, 0.06), random.choice(["Tela", "Cuero_Crudo"]), bevel=0.04, name="Petate")
    # lo que devolvió el mar
    props_crate(half_w + 0.9, -1.2, rot=0.35)
    props_crate(half_w + 1.05, -0.5, z0=0.0, s=0.55, rot=-0.2)
    props_barrel(-half_w - 0.8, -1.3)
    for k in range(3):   # tablas del casco, apiladas
        box((1.8, 0.28, 0.06), (-half_w - 0.9, 0.4, 0.04 + k * 0.07), "Madera_Oscura" if k % 2 else "Madera_Clara",
            rot=(0, 0, 1.4 + random.uniform(-0.15, 0.15)), bevel=0.01, name="Tabla_Casco")
    for k in range(3):   # rollo de cabo
        cyl(0.3 - k * 0.07, 0.07, (-half_w - 0.5, 1.4, 0.04 + k * 0.07), "Cuerda", verts=12, name="Cabo")

def build_camp_fire():
    """Fogata del claro: anillo de piedras, leña en pirámide sobre brasas, trípode con
    caldero y dos troncos de asiento. El fuego queda en el origen."""
    random.seed(137)
    for k in range(9):
        a = 2 * math.pi * k / 9 + random.uniform(-0.1, 0.1)
        box((0.34, 0.26, 0.22), (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.1),
            random.choice(["Piedra_1", "Piedra_2", "Piedra_3"]), rot=(0, 0, a + random.uniform(-0.3, 0.3)), bevel=0.06, name="Piedra_Fogata")
    cyl(0.48, 0.06, (0, 0, 0.03), "Tierra_Quemada", verts=10, name="Ceniza")
    box((0.5, 0.5, 0.1), (0, 0, 0.08), "Brasas", rot=(0, 0, 0.4), bevel=0.04, name="Brasas")
    # Un palo inclinado con la punta hacia el centro: rot = (k·sen a, −k·cos a, 0)
    # (con el signo al revés se abren hacia arriba, como un ramo).
    for k in range(5):   # leña apoyada en pirámide
        a = 2 * math.pi * k / 5
        box((0.09, 0.09, 0.72), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0.3), "Madera_Oscura",
            rot=(math.sin(a) * 0.5, -math.cos(a) * 0.5, 0), bevel=0.01, name="Lena_Fogata")
    for k in range(3):   # trípode (las patas se juntan arriba, a 1,66 m) y caldero
        a = 2 * math.pi * k / 3 + 0.3
        box((0.06, 0.06, 1.75), (math.cos(a) * 0.27, math.sin(a) * 0.27, 0.82), "Madera_Clara",
            rot=(math.sin(a) * 0.3, -math.cos(a) * 0.3, 0), bevel=0.0, name="Tripode")
    box((0.02, 0.02, 0.5), (0, 0, 1.41), "Hierro", bevel=0.0, name="Cadena")
    cyl(0.24, 0.3, (0, 0, 1.0), "Hierro", verts=10, name="Caldero")
    cyl(0.2, 0.02, (0, 0, 1.15), "Guiso", verts=10, name="Guiso")
    for a in (0.5, 0.5 + math.pi * 0.95):   # troncos para sentarse
        cyl(0.2, 1.3, (math.cos(a) * 1.55, math.sin(a) * 1.55, 0.2), "Madera_Clara", verts=8,
            rot=(0, math.pi / 2, a + math.pi / 2), name="Asiento")

def build_dike():
    """Dique: muro de sillares de 10 m que frena la Crecida. La cara del mar (−Y)
    baja escalonada; la de tierra es recta. Abajo, piedra oscura donde moja la marea,
    y arriba una hilada de coronación."""
    random.seed(613)
    length, courses, ch = 10.0, 4, 0.42
    box((length + 0.2, 1.9, 0.18), (0, 0.15, 0.09), "Mortero", bevel=0.03, name="Base")
    for c in range(courses):
        z = 0.18 + c * ch + ch / 2
        depth = 1.75 - c * 0.28                 # escalones hacia el mar
        y_front = 1.0 - depth                   # la cara de tierra queda en y = +1.0
        x = -length / 2
        while x < length / 2 - 0.05:
            bl = min(random.uniform(0.75, 1.35), length / 2 - x)
            tone = "Piedra_3" if c == 0 else random.choice(["Piedra_1", "Piedra_2", "Piedra_2", "Piedra_3"])
            box((bl - 0.04, depth, ch - 0.03), (x + bl / 2, y_front + depth / 2, z), tone,
                rot=(0, 0, random.uniform(-0.01, 0.01)), bevel=0.05, name="Sillar")
            x += bl
    # Coronación: losas lisas
    ztop = 0.18 + courses * ch + 0.08
    x = -length / 2
    while x < length / 2 - 0.05:
        bl = min(random.uniform(0.9, 1.5), length / 2 - x)
        box((bl - 0.03, 0.95, 0.16), (x + bl / 2, 0.52, ztop), "Piedra_Moldura", bevel=0.03, name="Coronacion")
        x += bl
    # Piedras sueltas al pie del lado del mar (escollera)
    for k in range(14):
        r = random.uniform(0.22, 0.42)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r,
            location=(random.uniform(-length / 2 + 0.4, length / 2 - 0.4), -0.95 - random.uniform(0.1, 0.6), r * 0.45))
        o = bpy.context.active_object; o.name = "Escollera"
        o.scale = (1.0, random.uniform(0.7, 1.1), random.uniform(0.55, 0.8))
        o.data.materials.append(M("Piedra_3"))
    # Dos bolardos de madera para amarrar
    for sx in (-1, 1):
        cyl(0.13, 0.7, (sx * 3.2, 0.55, ztop + 0.4), "Madera_Oscura", verts=10, name="Bolardo")

BUILDERS = {
    "miner_hut": build_miner_hut, "forager": build_forager, "hunter_hut": build_hunter_hut,
    "tannery": build_tannery, "mill": build_mill, "bakery": build_bakery,
    "charcoal_kiln": build_charcoal_kiln, "smelter": build_smelter, "sawmill": build_sawmill,
    "saltworks": build_saltworks, "latrine": build_latrine, "herbalist": build_herbalist,
    "barracks": build_barracks, "watchtower": build_watchtower, "dock": build_dock, "farm": build_farm,
    "hut": build_hut, "house": build_house, "stone_house": build_stone_house,
    "storehouse": build_storehouse, "granary": build_granary, "well": build_well,
    "lumberjack": build_lumberjack, "smokehouse": build_smokehouse, "blacksmith": build_blacksmith,
    "fisher_hut": build_fisher_hut, "kitchen": build_kitchen, "dike": build_dike,
    "tide_temple": build_tide_temple,
    "camp_tent": build_camp_tent, "camp_fire": build_camp_fire,
}

PIVOTS = {}   # nodos que el juego anima: prefijo del nombre → pivote

def finalize_and_export(name):
    scene = bpy.context.scene
    for ob in list(scene.objects):
        if ob.type != "MESH": continue
        bpy.context.view_layer.objects.active = ob
        for m in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    # Escala y rotación a la malla: un nodo con escala desigual se cizalla al animarlo en Godot.
    bpy.ops.object.select_all(action="DESELECT")
    for ob in scene.objects:
        if ob.type == "MESH": ob.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    groups = {}
    for ob in list(scene.objects):
        if ob.type != "MESH": continue
        key = ob.data.materials[0].name if ob.data.materials else "none"
        for pref in PIVOTS:
            if ob.name.startswith(pref): key = pref
        groups.setdefault(key, []).append(ob)
    for key, obs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1: bpy.ops.object.join()
        bpy.context.active_object.name = key
        if key in PIVOTS:
            bpy.context.scene.cursor.location = PIVOTS[key]
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    polys = sum(len(o.data.polygons) for o in scene.objects if o.type == "MESH")
    print("KIT", name, "poligonos", polys)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True)

CAMS = {"mill": ((15.0, -19.0, 9.0), 5.0), "watchtower": ((10.5, -13.0, 7.5), 3.2),
        "dock": ((10.0, -4.0, 8.0), 0.5), "barracks": ((12.0, -14.0, 7.5), 2.0),
        "well": ((4.2, -5.0, 3.2), 1.2), "camp_fire": ((3.6, -4.2, 2.6), 0.5),
        "camp_tent": ((6.5, -8.0, 4.0), 1.0)}

def render_preview(name):
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
    g = bpy.context.active_object
    gm = bpy.data.materials.new("Pasto"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.20, 0.30, 0.11, 1)
    g.data.materials.append(gm)
    sun = bpy.data.lights.new("Sol", "SUN"); sun.energy = 3.5; sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sol", sun); so.rotation_euler = (math.radians(48), math.radians(12), math.radians(-30))
    scene.collection.objects.link(so)
    world = bpy.data.worlds.new("Cielo"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.52, 0.64, 0.80, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
    cam = bpy.data.cameras.new("Cam"); cam.lens = 45
    co = bpy.data.objects.new("Cam", cam); scene.collection.objects.link(co)
    loc, aim = CAMS.get(name, ((9.5, -11.5, 6.5), 2.0))
    co.location = loc
    co.rotation_euler = (Vector((0, 0, aim)) - co.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = co
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = eng; break
        except TypeError:
            continue
    try:
        scene.view_settings.view_transform = "AgX"; scene.view_settings.exposure = -0.3
    except Exception:
        pass
    scene.render.resolution_x = 900; scene.render.resolution_y = 700
    scene.render.filepath = os.path.join(OUT, name + "_render.png")
    bpy.ops.render.render(write_still=True)

targets = list(BUILDERS.keys()) if WHICH == "all" else [WHICH]
def _reset_globals():
    global _THATCH_TEX
    _THATCH_TEX = None
    PIVOTS.clear()
for t in targets:
    reset(); MATS.clear(); _reset_globals()
    BUILDERS[t]()
    finalize_and_export(t)
    if RENDER:
        render_preview(t)
print("KIT_LISTO")
