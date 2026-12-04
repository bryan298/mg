# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · barcos: coca mercante y coca de guerra
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_barcos.py -- <carpeta_salida> [render] [nombre…]
#         (con nombres, solo esos: "bote" es el de los que llegan por mar, paso 11.5·2)
#
#  Contrato con el juego (Boat3D / BoatPhysics):
#   - el origen está en la LÍNEA DE FLOTACIÓN (z = 0), en el centro del barco;
#   - la proa mira a −Y de Blender = +Z de Godot (Boat3D orienta con atan2(x, z));
#   - materiales por nombre: "Vela" y "Estandarte" se tiñen de negro en los barcos
#     de incursión (Boat3D._paint_enemy).
#   Antes no existían modelos: todo barco era una caja de 5 m con una vela plana.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, os, sys, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = len(argv) > 1 and argv[1] == "render"

PALETTE = {  # sRGB
    "Casco": (0.42, 0.29, 0.18), "Casco_Oscuro": (0.24, 0.16, 0.10), "Cubierta": (0.58, 0.45, 0.30),
    "Madera_Mastil": (0.36, 0.25, 0.15), "Vela": (0.86, 0.80, 0.66), "Cuerda": (0.55, 0.47, 0.32),
    "Estandarte": (0.18, 0.30, 0.44), "Hierro": (0.25, 0.25, 0.26), "Brea": (0.10, 0.09, 0.08),
    "Carga": (0.62, 0.50, 0.32),
}
METAL = {"Hierro": 0.7}
DOUBLE = {"Vela", "Estandarte"}

MATS = {}
def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    b.inputs["Roughness"].default_value = 0.5 if n in METAL else 0.88
    b.inputs["Metallic"].default_value = METAL.get(n, 0.0)
    m.use_backface_culling = n not in DOUBLE
    MATS[n] = m; return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

def act(): return bpy.context.active_object

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat)); return o

def cyl(r, h, loc, mat, rot=(0, 0, 0), verts=10, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat)); return o

def rope(a, b, r=0.025):
    a, b = Vector(a), Vector(b)
    d = b - a
    o = cyl(r, d.length, (a + b) / 2, "Cuerda", verts=5)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o

# ── Casco ────────────────────────────────────────────────────────────────

def hull(L, W, H, draft, sheer=0.9):
    """Casco por costillas: manga que se afina en las puntas, quilla curva y borda
    que sube en proa y popa. Proa hacia −Y. Devuelve la función de manga y la de
    altura de borda para ubicar la cubierta y lo demás."""
    N, K = 26, 9                    # costillas a lo largo, puntos por media costilla
    def width(t):                   # t ∈ [0,1], 0 = proa
        u = 2.0 * t - 1.0
        return W * 0.5 * max(0.0, 1.0 - abs(u) ** 2.6) ** 0.55
    def top(t):
        u = 2.0 * t - 1.0
        return H + sheer * abs(u) ** 2.2 + (0.25 if u < 0 else 0.0) * abs(u) ** 4
    def keel(t):
        u = 2.0 * t - 1.0
        return -draft * (1.0 - abs(u) ** 3.0)
    bm = bmesh.new()
    rings = []
    for i in range(N + 1):
        t = i / N
        y = -L * 0.5 + t * L
        w, zt, zk = width(t), top(t), keel(t)
        ring = []
        for k in range(-K, K + 1):            # de borda babor a borda estribor pasando por la quilla
            a = (k / K) * (math.pi / 2)        # −90°…90°
            # perfil en U: lados casi verticales arriba, redondo abajo
            x = math.sin(a) * w
            zr = 1.0 - math.cos(a) ** 1.6
            z = zk + (zt - zk) * zr if abs(k) > 0 else zk
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)
    for i in range(N):
        for k in range(2 * K):
            v = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
            if len({id(x) for x in v}) == 4:
                bm.faces.new(v)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.02)
    me = bpy.data.meshes.new("Casco"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("Casco", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M("Casco"))
    sol = o.modifiers.new("Sol", "SOLIDIFY"); sol.thickness = 0.12; sol.offset = -1
    # Tracas: franjas más oscuras pintadas por altura (la brea de las juntas)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="Sol")
    o.data.materials.append(M("Casco_Oscuro")); o.data.materials.append(M("Brea"))
    # Las tracas siguen la curva del casco: altura RELATIVA entre quilla y borda de esa
    # costilla (por altura absoluta salía un damero, porque la borda sube en las puntas).
    for p in o.data.polygons:
        c = p.center
        t = min(max((c.y + L * 0.5) / L, 0.0), 1.0)
        zk, zt = keel(t), top(t)
        rel = (c.z - zk) / max(zt - zk, 0.01)
        if c.z < 0.05: p.material_index = 2                    # obra viva embreada
        elif rel > 0.93: p.material_index = 1                  # regala
        elif int(rel * 9.0) % 2 == 0: p.material_index = 1
    return width, top

def deck(L, width, top, inset=0.12):
    """Cubierta: tablones a la altura de la borda menos el francobordo."""
    N = 20
    for i in range(N):
        t0, t1 = 0.05 + i / N * 0.9, 0.05 + (i + 1) / N * 0.9
        tm = (t0 + t1) / 2
        w = max(width(tm) - inset, 0.05)
        z = top(0.5) - 0.45
        y = -L * 0.5 + tm * L
        box((w * 2.0, (t1 - t0) * L * 0.98, 0.08), (0, y, z), "Cubierta")

def mast_and_sail(x, y, deck_z, h, yard_w, sail_h, sail_mat="Vela"):
    cyl(0.16, h, (x, y, deck_z + h / 2), "Madera_Mastil", verts=10, r2=0.11)
    yard_z = deck_z + h * 0.86
    cyl(0.08, yard_w, (x, y, yard_z), "Madera_Mastil", rot=(0, math.pi / 2, 0), verts=8)
    # Vela cuadrada hinchada (hacia la proa: −Y)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y - 0.25, yard_z - sail_h / 2), rotation=(math.pi / 2, 0, 0))
    s = act(); s.scale = (yard_w * 0.95, sail_h, 1); s.data.materials.append(M(sail_mat))
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.subdivide(number_cuts=8); bpy.ops.object.mode_set(mode="OBJECT")
    for v in s.data.vertices:
        u = v.co.x / (yard_w * 0.5)
        w = (v.co.z) / (sail_h * 0.5)      # local antes de rotar: el plano está en XY → tras rotar Y=altura
        v.co.y -= 0.0
    # panza: desplazar hacia −Y en el mundo según la distancia al borde
    for v in s.data.vertices:
        wp = s.matrix_world @ v.co
        u = (wp.x - x) / (yard_w * 0.5)
        hgt = (wp.z - (yard_z - sail_h / 2)) / (sail_h * 0.5)
        bulge = (1 - u * u) * (1 - hgt * hgt) * 0.75
        v.co += s.matrix_world.inverted().to_3x3() @ Vector((0, -bulge, 0))
    # escotas a las bordas
    rope((x - yard_w * 0.47, y - 0.3, yard_z - sail_h), (x - 1.0, y + 2.2, deck_z + 0.6))
    rope((x + yard_w * 0.47, y - 0.3, yard_z - sail_h), (x + 1.0, y + 2.2, deck_z + 0.6))
    return yard_z

def castle(L, y, width, top_z, w, length, merlons=True):
    """Castillo de proa o popa: plataforma con parapeto almenado."""
    box((w, length, 1.2), (0, y, top_z + 0.6), "Casco")
    box((w + 0.2, length + 0.2, 0.15), (0, y, top_z + 1.25), "Casco_Oscuro")
    if merlons:
        n = int(length / 0.7)
        for side in (-1, 1):
            for k in range(n):
                if k % 2 == 0:
                    box((0.18, 0.45, 0.45), (side * w * 0.5, y - length / 2 + 0.35 + k * 0.7, top_z + 1.55), "Casco")
        for end in (-1, 1):
            for k in range(int(w / 0.7)):
                if k % 2 == 0:
                    box((0.45, 0.18, 0.45), (-w / 2 + 0.35 + k * 0.7, y + end * length / 2, top_z + 1.55), "Casco")

def cog(L, W, H, draft, warship=False):
    random.seed(7 if warship else 3)
    width, top = hull(L, W, H, draft, sheer=1.1 if warship else 0.9)
    deck(L, width, top)
    deck_z = top(0.5) - 0.41
    # Codaste y timón (popa = +Y)
    box((0.12, 0.5, H + draft), (0, L * 0.5 - 0.1, (H - draft) / 2 - 0.1), "Madera_Mastil")
    box((0.1, 0.9, H + draft * 0.8), (0, L * 0.5 + 0.35, (H - draft) / 2), "Casco_Oscuro")
    # Bauprés
    rope((0, -L * 0.5 + 0.2, top(0.0) - 0.2), (0, -L * 0.5 - 2.4, top(0.0) + 0.8), r=0.09)
    mx_h = 9.5 if warship else 8.0
    yard_z = mast_and_sail(0, -L * 0.05, deck_z, mx_h, W * 1.35, 5.2 if warship else 4.4)
    # Estayes: del tope a proa y popa
    rope((0, -L * 0.05, deck_z + mx_h), (0, -L * 0.5 - 2.2, top(0.0) + 0.8))
    rope((0, -L * 0.05, deck_z + mx_h), (0, L * 0.5 - 0.6, top(1.0) + 0.3))
    for side in (-1, 1):
        for k in range(3):
            rope((side * 0.2, -L * 0.05, deck_z + mx_h * 0.95), (side * (width(0.45 + k * 0.05) - 0.05), -L * 0.05 + (k - 1) * 0.6, deck_z + 0.3), r=0.018)
    if warship:
        castle(L, -L * 0.38, width, top(0.1) - 0.45, W * 0.78, L * 0.18)
        castle(L, L * 0.36, width, top(0.9) - 0.45, W * 0.85, L * 0.22)
        # Estandarte en el tope y cañones por banda
        cyl(0.05, 1.6, (0, -L * 0.05, deck_z + mx_h + 0.8), "Madera_Mastil", verts=6)
        box((0.04, 1.8, 0.9), (0, -L * 0.05 + 0.95, deck_z + mx_h + 1.2), "Estandarte")
        for side in (-1, 1):
            for k in range(2):
                y = -L * 0.12 + k * L * 0.18
                w = width(0.5 + (y / L))
                cyl(0.14, 1.1, (side * (w + 0.1), y, deck_z + 0.45), "Hierro", rot=(0, side * math.pi / 2, 0), verts=10, r2=0.11)
                box((0.2, 0.5, 0.45), (side * (w - 0.02), y, deck_z + 0.45), "Brea")   # porta
                box((0.5, 0.7, 0.35), (side * (w - 0.3), y, deck_z + 0.25), "Casco_Oscuro")
        # Escudos colgados de la borda
        for side in (-1, 1):
            for k in range(5):
                y = -L * 0.22 + k * L * 0.11
                w = width(0.5 + y / L)
                cyl(0.42, 0.08, (side * (w + 0.06), y, top(0.5 + y / L) - 0.35), "Estandarte" if k % 2 else "Casco_Oscuro", rot=(0, math.pi / 2, 0), verts=12)
    else:
        # Carga en cubierta: barriles, fardos y cajones
        for k in range(4):
            cyl(0.35, 0.8, (-0.7 + (k % 2) * 1.4, L * 0.15 + (k // 2) * 1.0, deck_z + 0.4), "Carga", verts=10)
        for k in range(3):
            box((1.0, 0.8, 0.6), (0.4 - k * 0.4, -L * 0.25 + k * 0.9, deck_z + 0.3 + (k % 2) * 0.6), "Carga", rot=(0, 0, random.uniform(-0.2, 0.2)))
        # Toldo de popa
        box((W * 0.7, L * 0.16, 0.08), (0, L * 0.36, top(0.86) + 1.3), "Vela")
        for sx in (-1, 1):
            for sy in (-1, 1):
                cyl(0.06, 1.5, (sx * W * 0.32, L * 0.36 + sy * L * 0.07, top(0.86) + 0.55), "Madera_Mastil", verts=6)

def stick(a, b, r, mat, verts=6):
    """Un palo de `a` a `b` (los remos)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    o = cyl(r, d.length, (a + b) / 2, mat, verts=verts)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o

def rowboat(L=4.6, W=1.55, H=0.55, draft=0.22):
    """El bote de remos de los que llegan por mar (paso 11.5·2; panel 4 de
    docs/referencias/fase11/vida_6_familias.jpg): casco de tracas, dos bancadas, dos remos
    apoyados en la borda con las palas afuera, y un bulto atado en el fondo."""
    width, top = hull(L, W, H, draft, sheer=0.38)
    N = 14   # el piso: tablones de punta a punta, apenas ARRIBA de la flotación (sin él, o debajo, el mar se veía adentro)
    for i in range(N):
        t0, t1 = 0.06 + i / N * 0.88, 0.06 + (i + 1) / N * 0.88
        tm = (t0 + t1) / 2
        box((max(width(tm) * 1.2, 0.1), (t1 - t0) * L * 1.02, 0.06), (0, -L * 0.5 + tm * L, 0.07), "Cubierta")
    for t in (0.36, 0.64):   # las bancadas, de borda a borda
        y = -L * 0.5 + t * L
        box(((width(t) - 0.06) * 2.0, 0.28, 0.07), (0, y, top(t) - 0.16), "Cubierta")
    box((0.5, 0.32, 0.06), (0, -L * 0.5 + 0.86 * L, top(0.86) - 0.2), "Cubierta")   # el asiento de popa
    for sx in (-1, 1):       # los remos: el mango adentro, la pala afuera
        handle = Vector((sx * 0.18, -0.15, top(0.5) - 0.02))
        blade = Vector((sx * (W * 0.5 + 1.35), 0.55, 0.02))
        stick(handle, blade, 0.035, "Madera_Mastil")
        tip = handle + (blade - handle) * 0.92
        box((0.12, 0.5, 0.03), (tip.x, tip.y, tip.z), "Madera_Mastil", rot=(0, 0, (blade - handle).to_track_quat("Y", "Z").to_euler().z))
        cyl(0.05, 0.12, (sx * (W * 0.5 - 0.04), 0.05, top(0.5) + 0.04), "Hierro", verts=6)   # el tolete
    box((0.55, 0.45, 0.32), (0.1, L * 0.18, top(0.5) - 0.38), "Carga")   # lo que traen
    rope((0.36, L * 0.18 - 0.2, top(0.5) - 0.22), (-0.16, L * 0.18 + 0.2, top(0.5) - 0.22))

BOATS = {
    "merchant_boat": lambda: cog(11.0, 3.6, 1.55, 0.9, warship=False),
    "warship": lambda: cog(15.0, 4.6, 1.9, 1.1, warship=True),
    "bote": lambda: rowboat(),
}
BUDGET = 6000

def finalize(name):
    obs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in obs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # Juntar por material (como el kit): pocas superficies y nombres que el juego reconoce
    groups = {}
    for o in obs:
        key = o.data.materials[0].name if o.data.materials else "x"
        if o.name == "Casco": key = "__casco"
        groups.setdefault(key, []).append(o)
    for key, g in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in g: o.select_set(True)
        bpy.context.view_layer.objects.active = g[0]
        if len(g) > 1: bpy.ops.object.join()
        act().name = key.strip("_")
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    dims = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    zmin = min((o.matrix_world @ Vector(c)).z for o in dims for c in o.bound_box)
    zmax = max((o.matrix_world @ Vector(c)).z for o in dims for c in o.bound_box)
    print("BARCO", name, "triangulos", tris, "alto %.1f..%.1f" % (zmin, zmax))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render(names):
    reset()
    x = 0.0
    for n in names:
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            if o.parent is None: o.location.x = x; o.rotation_euler.z = 0.5
        x += 16.0
    bpy.ops.mesh.primitive_plane_add(size=200, location=(x / 2, 0, -0.02))
    g = act(); gm = bpy.data.materials.new("Mar"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.16, 0.22, 1)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.2
    g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 3.5; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.9, 0.1, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.66, 0.8, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 40; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (x / 2 - 8, -34, 12); co.rotation_euler = (Vector((x / 2 - 8, 0, 3)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"; sc.view_settings.exposure = -0.3
    except Exception: pass
    sc.render.resolution_x = 1600; sc.render.resolution_y = 700
    sc.render.filepath = os.path.join(OUT, "barcos_render.png"); bpy.ops.render.render(write_still=True)

ONLY = [a for a in argv[1:] if a in BOATS] or list(BOATS)
for n in ONLY:
    reset(); BOATS[n](); finalize(n)
if RENDER: render(ONLY)
print("BARCOS_LISTO")
