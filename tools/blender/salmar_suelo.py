# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · detalle del suelo: rocas, matas, helecho y flores
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_suelo.py -- <carpeta_salida> [render]
#
#  Piezas chicas que se dibujan por miles con MultiMesh (ground_detail.gd): una
#  malla por archivo, origen en la base, tamaño real en metros (el juego varía
#  ±30 %). Presupuesto de 60 a 260 triángulos. Misma paleta que el kit y los
#  árboles (sRGB, a lineal al exportar).
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

# Arte nuevo (2-dic, docs/referencias/): grises de piedra más claros y verdes salvia
# como los árboles nuevos.
PALETTE = {
    "Roca": (0.58, 0.57, 0.54), "Roca_Oscura": (0.45, 0.44, 0.42), "Musgo": (0.50, 0.55, 0.36),
    "Hojas_Mata": (0.44, 0.55, 0.29), "Hojas_Mata_Clara": (0.53, 0.63, 0.35),
    "Helecho": (0.42, 0.56, 0.27), "Tallo": (0.40, 0.50, 0.25),
    "Flor_Amarilla": (0.98, 0.78, 0.16), "Flor_Blanca": (0.96, 0.95, 0.90), "Flor_Violeta": (0.55, 0.34, 0.76),
    "Flor_Rosa": (0.94, 0.60, 0.74), "Centro_Flor": (0.98, 0.76, 0.18), "Centro_Flor_Osc": (0.86, 0.48, 0.10),
    "Baya": (0.66, 0.09, 0.15),
    "Junco": (0.40, 0.52, 0.22), "Junco_Seco": (0.60, 0.57, 0.30), "Totora": (0.40, 0.25, 0.13),
    "Nenufar": (0.30, 0.48, 0.20), "Nenufar_Claro": (0.42, 0.58, 0.27), "Flor_Nenufar": (0.95, 0.66, 0.78),
    "Madera_Tabla": (0.58, 0.44, 0.29), "Madera_Tabla_Osc": (0.47, 0.35, 0.23), "Madera_Poste": (0.36, 0.27, 0.18),
    "Madera_Deriva": (0.60, 0.56, 0.50), "Madera_Deriva_Corte": (0.74, 0.70, 0.62),
    # Más detalle del suelo (2-dic): bosque, dunas, playa y cimas de acantilado
    "Corteza": (0.36, 0.28, 0.20), "Corteza_Oscura": (0.27, 0.21, 0.15), "Madera_Corte": (0.74, 0.62, 0.43),
    "Pie_Hongo": (0.90, 0.87, 0.78), "Sombrero_Pardo": (0.56, 0.36, 0.20), "Sombrero_Rojo": (0.74, 0.16, 0.10),
    "Duna": (0.66, 0.68, 0.42), "Duna_Seca": (0.78, 0.72, 0.50), "Espiga": (0.80, 0.70, 0.44),
    "Pasto_Alto": (0.52, 0.62, 0.30), "Pasto_Alto_Seco": (0.70, 0.66, 0.38),
    "Alga": (0.20, 0.24, 0.11), "Alga_Clara": (0.33, 0.33, 0.14),
    "Brezo": (0.40, 0.40, 0.24), "Brezo_Flor": (0.62, 0.38, 0.62), "Brezo_Flor_Clara": (0.74, 0.52, 0.72),
    "Menhir": (0.56, 0.56, 0.53), "Liquen": (0.70, 0.71, 0.52),
    "Roca_Columna": (0.70, 0.68, 0.71), "Roca_Columna_Sombra": (0.57, 0.55, 0.60),
}
DOUBLE_SIDED = {"Junco", "Junco_Seco", "Flor_Nenufar", "Flor_Amarilla", "Flor_Blanca", "Flor_Rosa", "Helecho", "Hojas_Mata", "Hojas_Mata_Clara", "Tallo", "Duna", "Duna_Seca", "Pasto_Alto", "Pasto_Alto_Seco", "Alga", "Alga_Clara"}

MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.92
    m.use_backface_culling = n not in DOUBLE_SIDED
    MATS[n] = m; return m

_TEX = {}
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear(); _TEX.clear()

def tex(scale, kind="CLOUDS"):
    k = (scale, kind)
    if k not in _TEX:
        t = bpy.data.textures.new("T%.2f%s" % (scale, kind), kind)
        if kind == "CLOUDS": t.noise_scale = scale; t.noise_depth = 2
        else: t.noise_scale = scale; t.distance_metric = "DISTANCE"
        _TEX[k] = t
    return _TEX[k]

def act(): return bpy.context.active_object

# ── Rocas ─────────────────────────────────────────────────────────────────

def rock(seed, w, d, h):
    """Bloque partido: icoesfera aplastada, con caras grandes (voronoi) y musgo donde mira al cielo."""
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=0.5, location=(0, 0, 0))   # 320 caras: con 80 el voronoi no parte nada
    o = act(); o.scale = (w, d, h)
    o.data.materials.append(M("Roca")); o.data.materials.append(M("Roca_Oscura")); o.data.materials.append(M("Musgo"))
    dv = o.modifiers.new("V", "DISPLACE"); dv.texture = tex(0.45, "VORONOI"); dv.strength = 0.32; dv.texture_coords = "GLOBAL"
    dc = o.modifiers.new("C", "DISPLACE"); dc.texture = tex(0.25); dc.strength = 0.08; dc.texture_coords = "GLOBAL"
    bpy.ops.object.modifier_apply(modifier="V"); bpy.ops.object.modifier_apply(modifier="C")
    bpy.ops.object.transform_apply(scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:            # base plana y un poco enterrada: no flota en pendientes
        v.co.z -= zmin + h * 0.18
        if v.co.z < 0: v.co.z *= 0.25
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        if n.z > 0.72 and random.random() < 0.75: f.material_index = 2   # musgo arriba
        elif n.z < 0.2: f.material_index = 1                                # sucia en los flancos y abajo (antes al azar: damero)
    bm.to_mesh(o.data); bm.free()

# ── Vegetación baja ───────────────────────────────────────────────────────

def bush(seed, w, h):
    random.seed(seed)
    for k in range(7):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, w * 0.32)
        c = (math.cos(a) * r, math.sin(a) * r, random.uniform(0.35, 0.62) * h)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.22, 0.32) * w, location=c)
        o = act(); o.scale = (1, 1, 0.8)
        o.data.materials.append(M(random.choice(["Hojas_Mata", "Hojas_Mata", "Hojas_Mata_Clara"])))
        d = o.modifiers.new("D", "DISPLACE"); d.texture = tex(0.3); d.strength = 0.12 * w; d.texture_coords = "GLOBAL"

def berry_bush(seed, w, h):
    """Mata de bayas (recurso del recolector): la mata de siempre con frutos rojos a la vista,
    para que no se confunda con las decorativas."""
    random.seed(seed)
    centers = []
    for k in range(6):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, w * 0.28)
        c = Vector((math.cos(a) * r, math.sin(a) * r, random.uniform(0.38, 0.6) * h))
        rad = random.uniform(0.22, 0.3) * w
        centers.append((c, rad))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rad, location=c)
        o = act(); o.scale = (1, 1, 0.8); o.data.materials.append(M("Hojas_Mata"))
    for k in range(26):
        c, rad = random.choice(centers)
        d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.2, 1))).normalized()
        p = c + Vector((d.x * rad, d.y * rad, d.z * rad * 0.8)) * 1.02
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.045 * w, location=p)
        act().data.materials.append(M("Baya"))

def driftwood(seed, L, r):
    """Tronco de deriva: lavado y blanqueado por el mar, con muñones de ramas rotas.
    Va a lo largo de Y (como el log de Kenney que reemplaza: 0,7 m)."""
    random.seed(seed)
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=r, depth=L, location=(0, 0, r * 0.8), rotation=(math.pi / 2, 0, 0))
    o = act(); o.data.materials.append(M("Madera_Deriva")); o.data.materials.append(M("Madera_Deriva_Corte"))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=3); bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:   # se afina hacia una punta y se tuerce un poco
        t = (v.co.y / L) + 0.5
        k = 1.0 - 0.35 * t
        v.co.x *= k; v.co.z = (v.co.z - r * 0.8) * k + r * 0.8 + math.sin(t * 2.5) * r * 0.25
    for p in o.data.polygons:   # cortes de los extremos más claros
        if abs(p.normal.y) > 0.9: p.material_index = 1
    for k in range(2):
        y = random.uniform(-0.25, 0.25) * L
        a = random.uniform(0.4, 1.1) * (1 if k else -1)
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r * 0.45, radius2=r * 0.2, depth=r * 2.2,
                                        location=(math.sin(a) * r * 1.2, y, r * 0.8 + math.cos(a) * r * 1.2), rotation=(0, a, 0))
        act().data.materials.append(M("Madera_Deriva"))

def fern(seed, L):
    """Helecho: frondas curvadas que salen de un centro (planos con doble cara)."""
    random.seed(seed)
    for k in range(8):
        a = k * math.pi * 2 / 8 + random.uniform(-0.2, 0.2)
        n = 6
        bm = bmesh.new()
        prev = None
        for i in range(n + 1):
            t = i / n
            # sube y se arquea hacia afuera
            r = t * L
            z = math.sin(t * math.pi * 0.85) * L * 0.55
            width = (0.16 * L) * math.sin(t * math.pi) + 0.01
            cx, cy = math.cos(a) * r, math.sin(a) * r
            px, py = -math.sin(a) * width, math.cos(a) * width
            v1 = bm.verts.new((cx - px, cy - py, z)); v2 = bm.verts.new((cx + px, cy + py, z))
            if prev: bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
        me = bpy.data.meshes.new("Fronda"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("Fronda", me); bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(M("Helecho"))

def flowers(seed, color):
    """Mata de flores: tallos finos, hojas en la base y corolas aplanadas."""
    random.seed(seed)
    for k in range(9):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0, 0.16)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(0.18, 0.36)
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.006, radius2=0.004, depth=h, location=(x, y, h / 2))
        act().data.materials.append(M("Tallo"))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.028, 0.042), location=(x, y, h))
        p = act(); p.scale = (1, 1, 0.45); p.data.materials.append(M(color))
        if color != "Flor_Amarilla":
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.012, location=(x, y, h + 0.012))
            act().data.materials.append(M("Centro_Flor"))
    for k in range(5):   # hojas basales
        a = random.uniform(0, math.pi * 2)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(math.cos(a) * 0.06, math.sin(a) * 0.06, 0.04), rotation=(0.9, 0, a))
        l = act(); l.scale = (0.05, 0.13, 1); l.data.materials.append(M("Tallo"))

# ── Arte nuevo: piedras y matas facetadas (docs/referencias/) ─────────────
def rock2(seed, w, d, h):
    """Piedra facetada: icoesfera de 80 caras con los vértices corridos al azar, base
    plana y un poco enterrada, gris clara con la base más oscura y algo de musgo arriba."""
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.5, location=(0, 0, 0))
    o = act(); o.scale = (w, d, h)
    o.data.materials.append(M("Roca")); o.data.materials.append(M("Roca_Oscura")); o.data.materials.append(M("Musgo"))
    bpy.ops.object.transform_apply(scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:
        v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.6, 0.6))) * 0.07 * max(w, d)
    zmin = min(v.co.z for v in bm.verts)
    for v in bm.verts:
        v.co.z -= zmin + h * 0.15
        if v.co.z < 0: v.co.z *= 0.2
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        if n.z > 0.9 and random.random() < 0.22: f.material_index = 2   # pocas manchas de musgo
        elif n.z < 0.15: f.material_index = 1
    bm.to_mesh(o.data); bm.free()

def bush2(seed, w, h, berries=False):
    """Mata redonda: una esfera facetada grande al centro y 3 o 4 menores alrededor, muy
    solapadas (como las copas de los árboles nuevos); la de bayas, con frutos rojos."""
    random.seed(seed)
    centers = [(Vector((0, 0, h * 0.5)), w * 0.36)]
    n = random.choice((3, 4))
    a0 = random.uniform(0, math.pi * 2)
    for k in range(n):
        a = a0 + k * math.pi * 2 / n + random.uniform(-0.35, 0.35)
        r = w * random.uniform(0.17, 0.22)
        centers.append((Vector((math.cos(a) * r, math.sin(a) * r, h * random.uniform(0.34, 0.46))), w * random.uniform(0.24, 0.29)))
    for c, rad in centers:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=rad, location=c)
        o = act(); o.scale = (1, 1, 0.82); o.rotation_euler = (0, 0, random.uniform(0, 3))
        tone = "Hojas_Mata" if (berries or c.z > h * 0.48) else random.choice(["Hojas_Mata", "Hojas_Mata_Clara"])
        o.data.materials.append(M(tone))
    if berries:
        for k in range(26):
            c, rad = random.choice(centers)
            d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0.0, 1))).normalized()
            p = c + Vector((d.x * rad, d.y * rad, d.z * rad * 0.82)) * 0.98
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.04 * w, location=p)
            act().data.materials.append(M("Baya"))

def flowers2(seed, color):
    """Matita florida facetada: un cojín de hojas bajo con flores de cinco pétalos que
    apenas asoman (de lejos se lee como pasto con puntos de color, no como hongos)."""
    random.seed(seed)
    for k in range(3):   # cojín de hojas
        a = k * math.pi * 2 / 3 + random.uniform(-0.4, 0.4); r = 0.0 if k == 0 else random.uniform(0.06, 0.09)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.08, 0.1), location=(math.cos(a) * r, math.sin(a) * r, 0.04))
        o = act(); o.scale = (1.25, 1.25, 0.6); o.data.materials.append(M("Tallo"))
    for k in range(8):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0.02, 0.15)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(0.1, 0.19)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, h / 2))
        o = act(); o.scale = (0.012, 0.012, h); o.data.materials.append(M("Tallo"))
        # corola: un icosaedro chato (20 caras); de cerca se lee como pétalos facetados
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.034, location=(x, y, h))
        pe = act(); pe.scale = (1, 1, 0.38); pe.rotation_euler = (0, 0, random.uniform(0, math.pi)); pe.data.materials.append(M(color))
        bpy.ops.mesh.primitive_cube_add(size=0.016, location=(x, y, h + 0.01))
        act().data.materials.append(M("Centro_Flor"))

def mesh_obj(name, bm, mats):
    """Un objeto nuevo con la malla de un bmesh y sus materiales."""
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for m in mats: o.data.materials.append(M(m))
    return o

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

# ── Lago (referencia docs/referencias/fase0/lago_arroyo.jpg) ─────────────────
def cattails(seed):
    """Mata de juncos y totoras: cintas largas que se arquean hacia afuera y tallos con la
    totora parda arriba. Crece en el agua baja y el barro de la orilla."""
    random.seed(seed)
    for k in range(13):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0.0, 0.14)
        d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-d.y, d.x, 0))
        base = d * r
        L = random.uniform(0.9, 1.5); lean = random.uniform(0.12, 0.38)
        bm = bmesh.new(); rows = []
        for i in range(4):
            t = i / 3
            c = base + d * (lean * L * t * t) + Vector((0, 0, L * (t - 0.12 * t * t)))
            hw = 0.024 * (1 - t) ** 0.6 + 0.002
            rows.append((bm.verts.new(c - s * hw), bm.verts.new(c + s * hw)))
        for i in range(3):
            bm.faces.new((rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]))
        mesh_obj("Hoja", bm, ["Junco" if random.random() < 0.75 else "Junco_Seco"])
    for k in range(5):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0.0, 0.1)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(1.25, 1.75)
        box((0.016, 0.016, h), (x, y, h / 2), "Junco")
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.036, depth=0.24, location=(x, y, h - 0.17))
        act().data.materials.append(M("Totora"))

def lilypads(seed):
    """Nenúfares: hojas redondas facetadas con su muesca, flotando juntas, y una flor."""
    random.seed(seed)
    first = None
    for k in range(5):
        a = random.uniform(0, math.pi * 2); r = 0.0 if k == 0 else random.uniform(0.3, 0.75)
        R = random.uniform(0.2, 0.36)
        cx, cy = math.cos(a) * r, math.sin(a) * r
        notch = random.uniform(0, math.pi * 2)
        bm = bmesh.new(); c = bm.verts.new((cx, cy, 0.012)); ring = []
        N = 12
        for i in range(N + 1):
            ang = notch + 0.32 + i * (math.pi * 2 - 0.64) / N
            ring.append(bm.verts.new((cx + math.cos(ang) * R, cy + math.sin(ang) * R, 0.012)))
        for i in range(N):
            bm.faces.new((c, ring[i], ring[i + 1]))
        mesh_obj("Hoja", bm, ["Nenufar" if k % 2 == 0 else "Nenufar_Claro"])
        if first is None: first = (cx, cy)
    # La flor, sobre la primera hoja: pétalos en dos coronas y el centro amarillo
    bm = bmesh.new(); fx, fy = first
    for ring_k, (rr, zz, n) in enumerate(((0.09, 0.05, 7), (0.06, 0.08, 6))):
        for i in range(n):
            pa = i * math.pi * 2 / n + ring_k * 0.4
            p0 = bm.verts.new((fx + math.cos(pa - 0.25) * 0.015, fy + math.sin(pa - 0.25) * 0.015, 0.03))
            p1 = bm.verts.new((fx + math.cos(pa) * rr, fy + math.sin(pa) * rr, zz))
            p2 = bm.verts.new((fx + math.cos(pa + 0.25) * 0.015, fy + math.sin(pa + 0.25) * 0.015, 0.03))
            bm.faces.new((p0, p1, p2))
    mesh_obj("Flor", bm, ["Flor_Nenufar"])
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.018, depth=0.03, location=(fx, fy, 0.07))
    act().data.materials.append(M("Centro_Flor"))

def jetty(seed):
    """Muelle de tablas: 7 m sobre el agua, de la orilla hacia adentro (a lo largo de +Y),
    con vigas, postes que entran al agua y un poste de amarre en la punta."""
    random.seed(seed)
    L, W = 7.0, 1.6
    n = int(L / 0.32)
    for i in range(n):
        if i == n - 3 and random.random() < 0.9: continue   # una tabla que falta
        y = 0.16 + i * 0.32
        box((W + random.uniform(-0.06, 0.06), 0.29, 0.06), (random.uniform(-0.04, 0.04), y, 0.42),
            "Madera_Tabla" if i % 3 else "Madera_Tabla_Osc", rot=(0, 0, random.uniform(-0.03, 0.03)))
    for x in (-0.6, 0.6):
        box((0.12, L, 0.1), (x, L / 2, 0.34), "Madera_Poste")
    for y in (0.35, 3.5, 6.75):
        for x in (-W / 2 + 0.08, W / 2 - 0.08):
            box((0.14, 0.14, 2.9), (x, y, 0.42 - 1.45 + 0.08), "Madera_Poste")
    bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=0.1, depth=1.1, location=(W / 2 - 0.08, L - 0.25, 0.85))
    act().data.materials.append(M("Madera_Poste"))

def daisies(seed, petal, centre):
    """Grupito de margaritas (referencia docs/referencias/fase0/pradera_viento.jpg): 8
    flores de 7 pétalos sueltos alrededor de un centro, mirando arriba, en tallos de 13 a
    26 cm, con hojitas en la base. Las cabezas miden 13 cm: el GDD pide exagerar lo chico
    para que se lea desde la cámara (las corolas de 3 cm de antes no se veían y quedaba
    solo el cojín de hojas, como un bulto)."""
    random.seed(seed)
    for k in range(5):   # hojitas de la base: cintas cortas que se abren
        a = k * math.pi * 2 / 5 + random.uniform(-0.3, 0.3)
        bm = bmesh.new()
        d = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-d.y, d.x, 0))
        L = random.uniform(0.09, 0.14)
        p0 = d * 0.01; tip = d * L * 0.8 + Vector((0, 0, L * 0.5))
        v = [bm.verts.new(p0 - s * 0.022), bm.verts.new(p0 + s * 0.022), bm.verts.new(tip)]
        bm.faces.new(v)
        o = mesh_obj("Hojita", bm, ["Tallo"])
    for k in range(8):
        a = random.uniform(0, math.pi * 2); r = random.uniform(0.02, 0.17)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = random.uniform(0.13, 0.26)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, h / 2))
        o = act(); o.scale = (0.014, 0.014, h); o.data.materials.append(M("Tallo"))
        bm = bmesh.new()
        tilt = (random.uniform(-0.35, 0.35), random.uniform(-0.35, 0.35))
        def P(rr, aa, z=0.0):
            px, py = math.cos(aa) * rr, math.sin(aa) * rr
            return bm.verts.new((x + px, y + py, h + z + px * tilt[0] + py * tilt[1]))
        spin = random.uniform(0, math.pi * 2)
        for i in range(7):   # pétalos: triángulos sueltos (se ven las separaciones)
            pa = spin + i * math.pi * 2 / 7
            f = bm.faces.new((P(0.014, pa - 0.2), P(0.065, pa, 0.008), P(0.014, pa + 0.2)))
            f.material_index = 0
        ring = [P(0.02, spin + i * math.pi * 2 / 6, 0.012) for i in range(6)]
        c = bm.faces.new(ring); c.material_index = 1
        o = mesh_obj("Flor", bm, [petal, centre])

# ── Bosque: tocones, troncos caídos y hongos ──────────────────────────────
def stump(seed, r, h):
    """Tocón: tronco cortado con el corte claro arriba y raíces que se abren en la base."""
    random.seed(seed)
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=r, depth=h, location=(0, 0, h / 2))
    o = act(); o.data.materials.append(M("Corteza")); o.data.materials.append(M("Madera_Corte"))
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:   # corte en bisel y algo de irregularidad
        if v.co.z > 0: v.co.z += v.co.x * 0.35 + random.uniform(-0.03, 0.03)
        v.co.x *= random.uniform(0.92, 1.06); v.co.y *= random.uniform(0.92, 1.06)
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z > 0.7: f.material_index = 1
    bm.to_mesh(o.data); bm.free()
    for k in range(5):
        a = k * math.pi * 2 / 5 + random.uniform(-0.3, 0.3)
        L = r * random.uniform(1.4, 2.0)
        bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=r * 0.38, radius2=r * 0.08, depth=L,
                                        location=(math.cos(a) * (r + L * 0.35), math.sin(a) * (r + L * 0.35), r * 0.12),
                                        rotation=(0, math.pi / 2 - 0.25, a))
        act().data.materials.append(M("Corteza_Oscura"))

def fallen_log(seed, L, r):
    """Tronco caído en el bosque: corteza oscura, musgo encima, cortes claros y ramas rotas.
    A lo largo de Y, apoyado en el suelo."""
    random.seed(seed)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r, depth=L, location=(0, 0, r * 0.75), rotation=(math.pi / 2, 0, 0))
    o = act()
    for n in ("Corteza", "Madera_Corte", "Musgo", "Corteza_Oscura"): o.data.materials.append(M(n))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=4); bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:
        t = (v.co.y / L) + 0.5
        k = 1.0 - 0.25 * t
        v.co.x *= k; v.co.z = (v.co.z - r * 0.75) * k + r * 0.75 + math.sin(t * 3.1) * r * 0.15
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
    for f in bm.faces:
        if abs(f.normal.y) > 0.9: f.material_index = 1
        elif f.normal.z > 0.55 and random.random() < 0.8: f.material_index = 2
        elif f.normal.z < -0.3: f.material_index = 3
    bm.to_mesh(o.data); bm.free()
    for k in range(3):
        y = random.uniform(-0.35, 0.35) * L
        a = random.uniform(0.5, 1.2) * (1 if k % 2 else -1)
        bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=r * 0.35, radius2=r * 0.12, depth=r * 2.6,
                                        location=(math.sin(a) * r * 1.3, y, r * 0.75 + math.cos(a) * r * 1.3), rotation=(0, a, 0))
        act().data.materials.append(M("Corteza"))

def mushrooms(seed, cap, dots=False):
    """Matita de hongos: pies blancos y sombreros chatos facetados; los rojos con pintas."""
    random.seed(seed)
    for k in range(5):
        a = random.uniform(0, math.pi * 2); rr = 0.0 if k == 0 else random.uniform(0.05, 0.13)
        x, y = math.cos(a) * rr, math.sin(a) * rr
        s = random.uniform(0.6, 1.0) * (1.25 if k == 0 else 1.0)
        h = 0.11 * s
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.016 * s, depth=h, location=(x, y, h / 2))
        act().data.materials.append(M("Pie_Hongo"))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.05 * s, location=(x, y, h))
        c = act(); c.scale = (1, 1, 0.55); c.data.materials.append(M(cap))
        if dots:
            for j in range(4):
                b = random.uniform(0, math.pi * 2)
                bpy.ops.mesh.primitive_cube_add(size=0.012 * s, location=(x + math.cos(b) * 0.028 * s, y + math.sin(b) * 0.028 * s, h + 0.022 * s))
                act().data.materials.append(M("Pie_Hongo"))

# ── Pastos altos: duna y prado ────────────────────────────────────────────
def blades(seed, n, hmin, hmax, spread, mats, heads=None):
    """Mata de hojas largas: cada hoja es una tira afinada de 3 tramos que se arquea hacia
    afuera (doble cara). `heads` = material de una espiga en la punta de algunas."""
    random.seed(seed)
    bm = bmesh.new()
    mat_idx = []
    for k in range(n):
        a = random.uniform(0, math.pi * 2)
        r0 = random.uniform(0, spread)
        H = random.uniform(hmin, hmax)
        lean = random.uniform(0.15, 0.45)
        wid = random.uniform(0.012, 0.022)
        bx, by = math.cos(a) * r0, math.sin(a) * r0
        prev = None
        for i in range(4):
            t = i / 3
            cx = bx + math.cos(a) * lean * H * t * t
            cy = by + math.sin(a) * lean * H * t * t
            z = H * t * (1 - 0.18 * t)
            w = wid * (1 - t * 0.9)
            px, py = -math.sin(a) * w, math.cos(a) * w
            v1 = bm.verts.new((cx - px, cy - py, z)); v2 = bm.verts.new((cx + px, cy + py, z))
            if prev:
                f = bm.faces.new((prev[0], prev[1], v2, v1)); f.material_index = k % len(mats)
            prev = (v1, v2)
    me = bpy.data.meshes.new("Hojas"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("Hojas", me); bpy.context.scene.collection.objects.link(o)
    for m in mats: o.data.materials.append(M(m))
    if heads:
        for k in range(5):
            a = random.uniform(0, math.pi * 2); r0 = random.uniform(0, spread)
            H = random.uniform(hmax * 0.95, hmax * 1.15)
            bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * r0, math.sin(a) * r0, H / 2))
            st = act(); st.scale = (0.008, 0.008, H); st.data.materials.append(M(mats[-1]))
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=0, radius=0.03, location=(math.cos(a) * r0, math.sin(a) * r0, H))
            hd = act(); hd.scale = (0.6, 0.6, 1.9); hd.data.materials.append(M(heads))

def seaweed(seed):
    """Alga varada en la línea de la marea: tiras chatas y enredadas, verde oscuro."""
    random.seed(seed)
    bm = bmesh.new()
    for k in range(7):
        a = random.uniform(0, math.pi * 2); L = random.uniform(0.35, 0.7)
        x0, y0 = random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15)
        prev = None
        for i in range(6):
            t = i / 5
            ang = a + math.sin(t * 5 + k) * 0.6
            cx = x0 + math.cos(ang) * L * t; cy = y0 + math.sin(ang) * L * t
            w = 0.05 * (1 - 0.5 * t)
            px, py = -math.sin(ang) * w, math.cos(ang) * w
            z = 0.015 + 0.02 * math.sin(t * 7 + k)
            v1 = bm.verts.new((cx - px, cy - py, z)); v2 = bm.verts.new((cx + px, cy + py, z + 0.01))
            if prev:
                f = bm.faces.new((prev[0], prev[1], v2, v1)); f.material_index = k % 2
            prev = (v1, v2)
    me = bpy.data.meshes.new("Alga"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("Alga", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M("Alga")); o.data.materials.append(M("Alga_Clara"))
    for k in range(3):   # bultos
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=random.uniform(0.07, 0.11), location=(random.uniform(-0.12, 0.12), random.uniform(-0.12, 0.12), 0.02))
        b = act(); b.scale = (1.4, 1.0, 0.35); b.data.materials.append(M("Alga"))

def heather(seed, w):
    """Brezo de las cimas ventosas: cojín bajo de bolitas facetadas, verde pardo, con la
    copa salpicada de flores lila."""
    random.seed(seed)
    for k in range(6):
        a = random.uniform(0, math.pi * 2); r = 0.0 if k == 0 else random.uniform(0.12, 0.3) * w
        rad = random.uniform(0.17, 0.24) * w
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rad, location=(math.cos(a) * r, math.sin(a) * r, rad * 0.45))
        o = act(); o.scale = (1, 1, 0.6)
        o.data.materials.append(M("Brezo")); o.data.materials.append(M("Brezo_Flor")); o.data.materials.append(M("Brezo_Flor_Clara"))
        bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
        for f in bm.faces:
            if f.normal.z > 0.35 and random.random() < 0.7: f.material_index = 1 if random.random() < 0.65 else 2
        bm.to_mesh(o.data); bm.free()

def menhir(seed, w, d, h):
    """Piedra parada (de los que estuvieron antes): bloque alto, facetado, apenas inclinado,
    con liquen claro y la base enterrada."""
    random.seed(seed)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.5))
    o = act()
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=2); bpy.ops.object.mode_set(mode="OBJECT")
    o.scale = (w, d, h); bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(M("Menhir")); o.data.materials.append(M("Roca_Oscura")); o.data.materials.append(M("Liquen"))
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:
        t = v.co.z / h
        k = 1.0 - 0.35 * t * t                     # se afina hacia arriba
        v.co.x *= k; v.co.y *= k
        v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.5, 0.5))) * 0.06 * w
        if t > 0.95: v.co.z -= abs(v.co.x) * 0.4  # punta redondeada y gastada
        v.co.z -= h * 0.12                         # enterrada
    bm.normal_update()
    for f in bm.faces:
        if f.calc_center_median().z < h * 0.1: f.material_index = 1
        elif random.random() < 0.18: f.material_index = 2
    bm.to_mesh(o.data); bm.free()
    o.rotation_euler = (random.uniform(-0.06, 0.06), random.uniform(-0.06, 0.06), 0)

# ── Acantilado: columnas de roca (referencias de la fase 0) ────────────────
def column(seed, w, H):
    """Columnas de roca prismáticas, de 10 m: tres o cuatro prismas de 5 o 6 caras pegados,
    de alturas distintas, con la punta tallada en bisel y una junta horizontal (cada prisma
    son dos tramos un poco corridos). El juego las estira a la altura de cada acantilado."""
    random.seed(seed)
    n = random.choice((3, 4))
    for k in range(n):
        a = k * math.pi * 2 / n + random.uniform(-0.3, 0.3)
        r = w * random.uniform(0.16, 0.24)
        cx, cy = math.cos(a) * r, math.sin(a) * r
        rad = w * random.uniform(0.26, 0.34)
        top = H * random.uniform(0.82, 1.0)
        joint = top * random.uniform(0.45, 0.65)
        verts = random.choice((5, 6))
        rot = random.uniform(0, math.pi)
        for (z0, z1, rr) in ((-1.0, joint, rad), (joint, top, rad * random.uniform(0.9, 0.98))):
            bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=rr, depth=z1 - z0,
                                                location=(cx + random.uniform(-0.05, 0.05) * w, cy, (z0 + z1) / 2),
                                                rotation=(0, 0, rot))
            o = act(); o.data.materials.append(M("Roca_Columna")); o.data.materials.append(M("Roca_Columna_Sombra"))
            bm = bmesh.new(); bm.from_mesh(o.data)
            zmax = max(v.co.z for v in bm.verts)
            tilt = (random.uniform(-0.35, 0.35), random.uniform(-0.35, 0.35))
            for v in bm.verts:
                if abs(v.co.z - zmax) < 1e-4 and z1 == top:   # punta tallada en bisel
                    v.co.z += v.co.x * tilt[0] + v.co.y * tilt[1]
            bm.normal_update()
            for f in bm.faces:
                if abs(f.normal.z) < 0.3 and random.random() < 0.35: f.material_index = 1
            bm.to_mesh(o.data); bm.free()

PIECES = {
    "roca_a": lambda: rock2(1, 1.1, 0.9, 0.7),
    "roca_b": lambda: rock2(2, 1.6, 1.1, 0.8),
    "roca_c": lambda: rock2(3, 0.7, 0.6, 0.55),
    # Del tamaño de las piedras de Kenney que reemplazan en lagos y playas
    "piedra_chica_a": lambda: rock2(4, 0.42, 0.40, 0.22),
    "piedra_chica_b": lambda: rock2(5, 0.38, 0.34, 0.20),
    "piedra_grande": lambda: rock2(6, 0.85, 1.0, 0.34),
    "mata_a": lambda: bush2(11, 1.3, 0.9),
    "mata_b": lambda: bush2(12, 0.9, 0.7),
    "mata_bayas": lambda: bush2(13, 1.1, 0.8, berries=True),
    "helecho": lambda: fern(21, 0.6),
    "tronco_deriva": lambda: driftwood(41, 0.7, 0.1),
    "flores_amarillas": lambda: daisies(31, "Flor_Amarilla", "Centro_Flor_Osc"),
    "flores_blancas": lambda: daisies(32, "Flor_Blanca", "Centro_Flor"),
    "flores_rosas": lambda: daisies(33, "Flor_Rosa", "Centro_Flor"),
    "juncos": lambda: cattails(121),
    "nenufares": lambda: lilypads(122),
    "muelle": lambda: jetty(123),
    "tocon": lambda: stump(51, 0.26, 0.42),
    "tronco_caido": lambda: fallen_log(52, 3.2, 0.2),
    "hongos_pardos": lambda: mushrooms(61, "Sombrero_Pardo"),
    "hongos_rojos": lambda: mushrooms(62, "Sombrero_Rojo", dots=True),
    "pasto_duna": lambda: blades(71, 26, 0.45, 0.8, 0.12, ["Duna", "Duna_Seca", "Duna"], heads="Espiga"),
    "pasto_alto": lambda: blades(72, 30, 0.4, 0.7, 0.14, ["Pasto_Alto", "Pasto_Alto", "Pasto_Alto_Seco"], heads="Espiga"),
    "alga_varada": lambda: seaweed(81),
    "brezo_a": lambda: heather(91, 0.9),
    "brezo_b": lambda: heather(92, 0.6),
    "menhir": lambda: menhir(101, 0.85, 0.55, 2.8),
    "columna_roca_a": lambda: column(111, 5.0, 10.0),
    "columna_roca_b": lambda: column(112, 6.0, 10.0),
    "columna_roca_c": lambda: column(113, 4.2, 10.0),
}
BUDGET = {"tronco": 360, "roca": 420, "piedra": 200, "mata": 1100, "helecho": 120, "flores": 620,
          "tocon": 220, "hongos": 420, "pasto": 600, "alga": 260, "brezo": 700, "menhir": 160,
          "columna": 400, "juncos": 500, "nenufares": 260, "muelle": 900}

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(obs) > 1: bpy.ops.object.join()
    p = act(); p.name = name
    bpy.ops.object.shade_flat()               # todo facetado, como las referencias
    tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    budget = BUDGET[name.split("_")[0]]
    if tris > budget:
        d = p.modifiers.new("Dec", "DECIMATE"); d.ratio = budget / tris
        bpy.ops.object.modifier_apply(modifier="Dec")
        tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("SUELO", name, "triangulos", tris, "tamaño %.2f x %.2f x %.2f" % tuple(p.dimensions))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    """Hoja de estudio: las piezas en una grilla de 5 columnas sobre pasto."""
    reset()
    cols, step = 5, 1.9
    for idx, n in enumerate(PIECES):
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x = (idx % cols) * step; o.location.y = (idx // cols) * step
    cx, cy = (cols - 1) * step / 2, step
    bpy.ops.mesh.primitive_plane_add(size=60, location=(cx, cy, 0))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.24, 0.08, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.85, 0.1, -0.6); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.52, 0.64, 0.8, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 50; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (cx, cy - 10.5, 6.5); co.rotation_euler = (Vector((cx, cy, 0.2)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = -0.3
    except Exception: pass
    sc.render.resolution_x = 1600; sc.render.resolution_y = 1000
    sc.render.filepath = os.path.join(OUT, "suelo_render.png"); bpy.ops.render.render(write_still=True)

# `solo=a,b` arma solo esas piezas (las demás quedan como están en la carpeta).
SOLO = [a[5:].split(",") for a in argv if a.startswith("solo=")]
SOLO = SOLO[0] if SOLO else None
RENDER = RENDER or "render" in argv
for n, fn in PIECES.items():
    if SOLO and n not in SOLO: continue
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
print("SUELO_LISTO")
