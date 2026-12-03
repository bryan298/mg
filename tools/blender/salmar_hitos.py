# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · hitos del mundo (referencias de la fase 0, 2-dic)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_hitos.py -- <carpeta_salida> [render]
#
#  - ruina_faro:  torre redonda de piedra clara, con almenas y un mordisco en la punta,
#                 puerta, ventanas, zócalo y bloques caídos alrededor.
#  - naufragio:   galeón de 21 m, casco tablado con un boquete que deja ver las costillas,
#                 castillos de popa (dos pisos) y de proa, portas, el mayor roto con la
#                 vela rota colgando, el trinquete caído y la mesana tronchada.
#  - barril, caja, tabla: restos que el juego desparrama alrededor del naufragio.
#  Todo facetado (flat), origen en la base, metros reales. Colores en sRGB → lineal.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv

PALETTE = {
    "Piedra_Ruina": (0.80, 0.74, 0.64), "Piedra_Ruina_Osc": (0.70, 0.64, 0.55),
    "Hueco": (0.13, 0.11, 0.10), "Madera_Puerta": (0.36, 0.24, 0.15),
    "Madera_Casco": (0.47, 0.32, 0.19), "Madera_Casco_Osc": (0.36, 0.24, 0.14),
    "Madera_Cubierta": (0.62, 0.47, 0.30), "Madera_Mastil": (0.52, 0.37, 0.22),
    "Vela": (0.92, 0.89, 0.80), "Vela_Sombra": (0.80, 0.76, 0.66),
    "Hierro": (0.25, 0.24, 0.24), "Madera_Caja": (0.56, 0.40, 0.24),
    "Madera_Costilla": (0.40, 0.27, 0.16),
}
DOUBLE_SIDED = {"Vela", "Vela_Sombra", "Madera_Casco", "Madera_Casco_Osc"}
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

def mesh_obj(name, bm, mats):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    for m in mats: o.data.materials.append(M(m))
    return o

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

# ── Ruina del faro ─────────────────────────────────────────────────────────
def ruin(seed):
    """Torre de 16 lados hecha por hiladas de 0,9 m (algún sillar más oscuro): cada lado
    tiene su propia altura, así la punta sale escalonada: almenas donde la torre está
    entera y un mordisco grande donde se cayó."""
    random.seed(seed)
    N, R_OUT, R_IN, H, COURSE = 16, 3.7, 2.9, 11.5, 0.9
    bite_a = random.uniform(0, math.pi * 2)
    heights = []
    for i in range(N):
        a = (i + 0.5) * math.pi * 2 / N
        d = math.atan2(math.sin(a - bite_a), math.cos(a - bite_a))
        bite = max(0.0, 1.0 - abs(d) / 1.35) ** 1.2 * 6.5 + (random.uniform(0, 1.6) if abs(d) < 1.6 else 0.0)
        merlon = 1.0 if (i % 2 == 0 and bite < 0.4) else 0.0
        heights.append(max(2.0, H - bite + merlon - random.uniform(0.0, 0.4)))
    bm = bmesh.new()
    def P(r, a, z): return bm.verts.new((r * math.cos(a), r * math.sin(a), z))
    for i in range(N):
        a0 = i * math.pi * 2 / N; a1 = (i + 1) * math.pi * 2 / N; h = heights[i]
        z = 0.0
        while z < h - 0.01:
            z1 = min(h, z + COURSE)
            f = bm.faces.new((P(R_OUT, a0, z), P(R_OUT, a1, z), P(R_OUT, a1, z1), P(R_OUT, a0, z1)))
            f.material_index = 1 if random.random() < 0.08 else 0   # algún sillar más oscuro
            z = z1
        f = bm.faces.new((P(R_IN, a1, 0), P(R_IN, a0, 0), P(R_IN, a0, h), P(R_IN, a1, h))); f.material_index = 1
        f = bm.faces.new((P(R_OUT, a0, h), P(R_OUT, a1, h), P(R_IN, a1, h), P(R_IN, a0, h))); f.material_index = 0
        hn = heights[(i + 1) % N]
        lo, hi = min(h, hn), max(h, hn)
        if hi - lo > 0.01:
            # el escalón mira hacia el lado más bajo (el orden de los vértices lo decide:
            # con caras sueltas, recalc_face_normals daba vuelta algunas y la torre se veía
            # calada)
            f = bm.faces.new((P(R_IN, a1, lo), P(R_OUT, a1, lo), P(R_OUT, a1, hi), P(R_IN, a1, hi)))
            f.material_index = 0
            if h > hn: f.normal_flip()
    for v in bm.verts:   # se afina un poco hacia arriba
        k = 1.0 - 0.1 * (v.co.z / H)
        v.co.x *= k; v.co.y *= k
    mesh_obj("Torre", bm, ["Piedra_Ruina", "Piedra_Ruina_Osc"])
    # Zócalo, cornisa en lo que queda entero, puerta y ventanas
    bpy.ops.mesh.primitive_cylinder_add(vertices=N, radius=R_OUT + 0.5, depth=0.9, location=(0, 0, 0.35))
    act().data.materials.append(M("Piedra_Ruina_Osc"))
    door_a = bite_a + math.pi
    dx, dy = math.cos(door_a), math.sin(door_a)
    box((0.35, 1.5, 2.5), (dx * (R_OUT - 0.05), dy * (R_OUT - 0.05), 1.55), "Hueco", rot=(0, 0, door_a))
    box((0.45, 1.9, 0.35), (dx * R_OUT, dy * R_OUT, 2.95), "Piedra_Ruina_Osc", rot=(0, 0, door_a))
    for (da, z) in ((0.9, 6.2), (-1.2, 9.0), (2.4, 4.6)):
        a = door_a + da
        side = int(((a % (2 * math.pi)) / (2 * math.pi)) * N) % N
        if heights[side] < z + 1.6: continue
        k = 1.0 - 0.07 * (z / H)
        box((0.3, 0.6, 1.0), (math.cos(a) * (R_OUT * k - 0.05), math.sin(a) * (R_OUT * k - 0.05), z), "Hueco", rot=(0, 0, a))
    # Bloques caídos: más del lado del mordisco
    for k in range(16):
        side_bias = bite_a + random.uniform(-0.9, 0.9) if k < 11 else random.uniform(0, math.pi * 2)
        r = random.uniform(R_OUT + 1.0, R_OUT + 6.5)
        s = random.uniform(0.35, 0.9)
        box((s * random.uniform(0.9, 1.6), s, s * 0.7), (math.cos(side_bias) * r, math.sin(side_bias) * r, s * 0.25),
            random.choice(["Piedra_Ruina", "Piedra_Ruina", "Piedra_Ruina_Osc"]),
            rot=(random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3)))

# ── Naufragio ─────────────────────────────────────────────────────────────
def hull_bm(L, W, D, S=12, holes=()):
    """Casco a lo largo de Y (popa en −Y, proa en +Y): secciones en U que se afinan hacia
    la proa; la popa queda ancha y cerrada con un espejo. Tablas: cada hilada alterna tono.
    `holes`: caras (anillo, hilada) que faltan (el boquete). Devuelve también los anillos
    (coordenadas), para poner las costillas donde falta el tablado."""
    bm = bmesh.new()
    prof = [(0.0, -D), (0.42, -0.88 * D), (0.78, -0.52 * D), (0.97, -0.1 * D), (1.0, 0.35 * D), (0.94, 0.8 * D)]
    rings = []
    for s in range(S + 1):
        t = s / S
        w = W * max(0.04, (1.0 - t ** 2.6)) ** 0.55
        sheer = 0.25 * D * (1.0 - math.sin(math.pi * t)) + (0.35 * D if t < 0.12 else 0.0)
        y = -L / 2 + t * L
        ring = []
        for side in (-1, 1):
            pts = prof if side == 1 else list(reversed(prof))
            for (u, z) in pts:
                if side == -1 and u == 0.0: continue    # la quilla una sola vez
                zz = z + (sheer if z > 0 else 0.0) + (0.15 * D * t * t if z < 0 else 0.0)
                # La popa vuela: abajo el casco se mete hacia adelante (no es una pared)
                yy = y + (max(0.0, 0.9 * D - zz) * 0.55 * (1.0 - t / 0.15) if t < 0.15 else 0.0)
                ring.append(bm.verts.new((side * u * w, yy, zz)))
        rings.append(ring)
    n = len(rings[0])
    for s in range(S):
        for k in range(n - 1):
            if (s, k) in holes: continue
            f = bm.faces.new((rings[s][k], rings[s][k + 1], rings[s + 1][k + 1], rings[s + 1][k]))
            f.material_index = k % 2
    bm.faces.new(list(reversed(rings[0])))   # espejo de popa
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    coords = [[Vector(v.co) for v in r] for r in rings]
    return bm, coords

def beam(p0, p1, t, mat):
    """Una viga de sección t × t entre dos puntos."""
    p0 = Vector(p0); p1 = Vector(p1); d = p1 - p0
    bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2)
    o = act(); o.scale = (t, t, d.length)
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y")
    o.data.materials.append(M(mat))
    return o

def half_width(W, t, u=0.965):
    return u * W * max(0.04, (1.0 - t ** 2.6)) ** 0.55

def wreck(seed):
    """Galeón mercante varado (referencia de la fase 0): 21 m de eslora, casco tablado con
    un boquete en el costado de babor (el que queda arriba al escorarse) que deja ver las
    costillas, castillo de popa de dos pisos con ventanas, castillo de proa, portas de
    cañón, el mayor roto con la verga y la vela rota, el trinquete caído y el palo de
    mesana tronchado. El origen es la línea de flotación; la quilla queda a −D."""
    random.seed(seed)
    L, W, D, S = 21.0, 3.3, 2.4, 14
    # El boquete: hiladas 0-2 de babor (arriba), anillos 5-8, con el borde mordido
    holes = {(s, k) for s in range(5, 9) for k in (0, 1, 2) if not (k == 2 and s in (5, 8))}
    holes |= {(4, 1), (9, 0)}
    bm, rings = hull_bm(L, W, D, S, holes)
    mesh_obj("Casco", bm, ["Madera_Casco", "Madera_Casco_Osc"])
    # Costillas a la vista en el boquete (un poco adentro del tablado)
    for s in range(4, 11):
        r = rings[s]
        for k in range(0, 4):
            a = Vector(r[k]); b = Vector(r[k + 1])
            a.x *= 0.95; b.x *= 0.95
            beam(a, b, 0.24, "Madera_Costilla")
    deck_z = 0.55 * D
    # Cubierta
    box((W * 1.62, L * 0.74, 0.14), (0, -0.4, deck_z), "Madera_Cubierta")
    # Castillo de popa: dos pisos, con ventanas atrás y a los costados
    y1 = -L / 2 + 2.6
    box((W * 1.6, 4.4, 1.7), (0, y1, deck_z + 0.85), "Madera_Casco")
    box((W * 1.7, 4.6, 0.18), (0, y1, deck_z + 1.75), "Madera_Casco_Osc")
    box((W * 1.3, 3.0, 1.4), (0, y1 - 0.5, deck_z + 2.55), "Madera_Casco")
    box((W * 1.4, 3.2, 0.18), (0, y1 - 0.5, deck_z + 3.3), "Madera_Casco_Osc")
    for x in (-1.1, -0.35, 0.35, 1.1):
        box((0.42, 0.1, 0.5), (x, -L / 2 + 0.42, deck_z + 0.9), "Hueco")
    for x in (-0.7, 0.0, 0.7):
        box((0.38, 0.1, 0.45), (x, y1 - 2.02, deck_z + 2.6), "Hueco")
    for side in (-1, 1):
        for yy in (y1 - 1.0, y1 + 1.0):
            box((0.1, 0.5, 0.5), (side * W * 0.81, yy, deck_z + 0.95), "Hueco")
        box((0.1, 3.0, 0.4), (side * W * 0.68, y1 - 0.5, deck_z + 3.6), "Madera_Casco_Osc")   # baranda de arriba
    # Castillo de proa
    yf = L / 2 - 3.6
    box((W * 1.25, 3.2, 1.1), (0, yf, deck_z + 0.55), "Madera_Casco")
    box((W * 1.35, 3.4, 0.16), (0, yf, deck_z + 1.15), "Madera_Casco_Osc")
    # Portas de cañón a los dos costados (las del boquete no: ahí no hay tablas)
    for i in range(6):
        y = -3.8 + i * 2.1
        t = (y + L / 2) / L
        for side in (-1, 1):
            s_ring = int(t * S)
            if side == -1 and 4 <= s_ring <= 9: continue
            box((0.14, 0.55, 0.5), (side * (half_width(W, t) + 0.02), y, 0.62 * D), "Hueco")
    # Mástil mayor roto (punta astillada) con su verga y la vela rota colgando
    mast_h = 10.0
    my = 1.0
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.24, depth=mast_h, location=(0, my, deck_z + mast_h / 2))
    m = act(); m.data.materials.append(M("Madera_Mastil"))
    m.rotation_euler = (0.1, 0.06, 0)
    for (dx, dy, h) in ((0.12, 0.05, 0.9), (-0.1, 0.0, 0.55), (0.0, -0.12, 0.7)):   # astillas
        box((0.08, 0.08, h), (dx, my + 1.0 + dy, deck_z + mast_h + h / 2 - 0.2), "Madera_Mastil", rot=(random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0))
    yard_z = deck_z + mast_h - 1.4
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.13, depth=6.6, location=(0, my + 0.95, yard_z), rotation=(0, math.pi / 2 - 0.22, 0.18))
    act().data.materials.append(M("Madera_Mastil"))
    # Vela: una tela de 6 × 5 que cuelga de la verga, combada, con agujeros y desgarrada abajo
    sb = bmesh.new()
    NX, NZ = 9, 8
    grid = []
    for j in range(NZ + 1):
        row = []
        for i in range(NX + 1):
            u = i / NX; v = j / NZ
            x = (u - 0.5) * 5.8
            z = yard_z - 0.1 - v * 5.2 * (1.0 - 0.35 * abs(u - 0.5) * random.uniform(0.5, 1.2))
            y = my + 0.95 + math.sin(u * math.pi) * 0.8 * v + random.uniform(-0.14, 0.14) + v * 0.7
            row.append(sb.verts.new((x, y, z)))
        grid.append(row)
    for j in range(NZ):
        for i in range(NX):
            if j >= 3 and random.random() < 0.18: continue       # agujeros
            if j == NZ - 1 and random.random() < 0.5: continue   # el borde de abajo, deshilachado
            sb.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    sail = mesh_obj("Vela", sb, ["Vela"])
    sail.rotation_euler = (0, 0.15, 0.2)
    # Mesana tronchada sobre el castillo de popa
    bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=0.18, depth=3.2, location=(0, y1 - 0.5, deck_z + 3.4 + 1.6))
    act().data.materials.append(M("Madera_Mastil"))
    # Trinquete caído atravesado sobre la cubierta y la borda
    bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=0.2, depth=8.5, location=(1.2, 6.0, deck_z + 0.7), rotation=(0.22, math.pi / 2 - 0.32, 0.45))
    act().data.materials.append(M("Madera_Mastil"))
    # Bauprés roto
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.16, depth=4.0, location=(0, L / 2 + 0.9, deck_z + 0.9), rotation=(math.pi / 2 - 0.35, 0, 0))
    act().data.materials.append(M("Madera_Mastil"))
    # Cajas y barriles sobre la cubierta
    for (x, y) in ((0.9, -2.0), (-0.8, 3.2), (0.6, 4.3), (-1.0, -0.6)):
        box((0.8, 0.8, 0.7), (x, y, deck_z + 0.42), "Madera_Caja", rot=(0, 0, random.uniform(0, 1)))

# ── Restos sueltos ───────────────────────────────────────────────────────
def barrel():
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.32, depth=0.85, location=(0, 0, 0.32), rotation=(math.pi / 2, 0, 0))
    o = act(); o.data.materials.append(M("Madera_Caja"))
    bm = bmesh.new(); bm.from_mesh(o.data)
    for v in bm.verts:    # panza del barril
        k = 1.0 + 0.12 * math.cos((v.co.z / 0.85) * math.pi)
        v.co.x *= k; v.co.y *= k
    bm.to_mesh(o.data); bm.free()
    for yy in (-0.3, 0.3):
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.35, depth=0.06, location=(0, yy, 0.32), rotation=(math.pi / 2, 0, 0))
        act().data.materials.append(M("Hierro"))

def crate():
    box((0.75, 0.75, 0.7), (0, 0, 0.33), "Madera_Caja", rot=(0, 0, 0))
    for z in (0.1, 0.56):
        box((0.79, 0.79, 0.08), (0, 0, z), "Madera_Casco_Osc")

def plank():
    box((0.32, 2.2, 0.07), (0, 0, 0.035), "Madera_Cubierta", rot=(0, 0, 0))
    box((0.3, 1.1, 0.07), (0.25, 0.4, 0.06), "Madera_Casco", rot=(0, 0.05, 0.5))

PIECES = {
    "ruina_faro": (lambda: ruin(7), "hito"),
    "naufragio": (lambda: wreck(9), "hito"),
    "barril": (barrel, "suelo"),
    "caja": (crate, "suelo"),
    "tabla": (plank, "suelo"),
}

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
    print("HITO", name, "triangulos", tris, "tamaño %.2f x %.2f x %.2f" % tuple(p.dimensions))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

def render_sheet():
    reset()
    xs = {"ruina_faro": (0, 0), "naufragio": (20, 2), "barril": (8, -9), "caja": (10, -9), "tabla": (12.5, -9)}
    for n, (x, y) in xs.items():
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, n + ".glb"))
        for o in bpy.context.selected_objects:
            o.location.x += x; o.location.y += y
            if n == "naufragio" and o.parent is None:
                o.rotation_mode = "XYZ"   # el importador deja cuaterniones: sin esto no gira
                o.rotation_euler = (0, math.radians(15), math.radians(62))
    bpy.ops.mesh.primitive_plane_add(size=120, location=(8, 0, 0))
    g = act(); gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.75, 0.62, 0.38, 1); g.data.materials.append(gm)
    sc = bpy.context.scene
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    cam = bpy.data.cameras.new("C"); cam.lens = 35; co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
    co.location = (11, -38, 25); co.rotation_euler = (Vector((11, 0, 4)) - co.location).to_track_quat("-Z", "Y").to_euler(); sc.camera = co
    sc.render.engine = "BLENDER_EEVEE"
    try: sc.view_settings.view_transform = "AgX"
    except Exception: pass
    sc.render.resolution_x = 1600; sc.render.resolution_y = 1000
    sc.render.filepath = os.path.join(OUT, "hitos_render.png"); bpy.ops.render.render(write_still=True)

for n, (fn, _) in PIECES.items():
    reset(); fn(); finalize(n)
if RENDER: render_sheet()
print("HITOS_LISTO")
