# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la curandera (fase 12d; docs/referencias/fase12/salud_4_curandero.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_curandera.py -- <carpeta_salida> [render] [pieza …]
#
#  Una sola carpeta de salida por corrida: las obras y la pila van a assets/buildings/salmar/ y los
#  objetos a assets/props/, así que se corre dos veces con el filtro de piezas:
#    … -- assets/buildings/salmar curandera armazon_curandera pila_hierbas
#    … -- assets/props jergon venda
#  Con `render`, las fotos de cada pieza (sacadas del glb ya exportado) van a
#  /tmp/salmar_curandera_render/ (nunca a la carpeta de salida); con `solo_fotos`, solo las fotos de
#  los glb que ya están. La foto de adentro (los jergones en las camas) lee assets/props/jergon.glb:
#  conviene armar primero los objetos.
#
#  - curandera:          la choza de la curandera (panel HEALER'S HUT): de troncos, con la cumbrera a
#                        lo largo del frente (como la granja) y el techo de paja en hileras; la puerta
#                        en la pared larga, bajo el alero, y del borde del alero, en una vara, los
#                        atados de hierbas secándose (lavanda, amarillas, verdes), fuera del vano de la
#                        puerta. Adelante a la derecha la mesa ("Mesa": frascos de colores, el mortero
#                        y un atado; el origen en el medio del tablero, arriba); en el hastial derecho
#                        la mesita con el caldero y un cuenco, y el balde; la canasta junto a la puerta.
#                        Al costado izquierdo la huerta de hierbas cercada (2,6 × 2 m) con la entrada al
#                        medio del frente y las plantas en tres niveles que se suman
#                        ("Nivel_hierbas_1": brotes chicos; "_2": las matas; "_3": las flores, que
#                        salen de los brotes y las matas). "Huerta" (vacío): el medio de la huerta, al
#                        ras del suelo, donde se para a juntar. "Cama_1" y "Cama_2" (vacíos): adentro,
#                        al ras del suelo, el medio de cada jergón (sin girar: la cabecera hacia la
#                        puerta, +Z de Godot).
#  - armazon_curandera:  la choza a medio hacer, con el mismo contorno (las constantes CUR_*): tres
#                        hiladas, postes, soleras, cabios en A con la cumbrera, la escalera, troncos y
#                        tablas esperando, y la huerta carpida con los postes de la cerca.
#  - pila_hierbas:       un canasto bajo de mimbre ("Base") con atados de hierbas secas acostados en
#                        capas (Capa_00 … Capa_05).
#  - jergon:             el jergón de paja del enfermo (panel SICK): 1,9 × 0,8 m a lo largo de Y de
#                        Godot, la cabecera hacia +Z de Godot, la manta sobre la mitad de los pies y el
#                        cuenco de agua al lado de la cabecera; el origen en el medio, al ras del suelo.
#  - venda:              una venda blanca enrollada (0,12 m de diámetro con las vueltas, 0,2 m de
#                        largo) a lo largo de Y de Godot, con dos vueltas marcadas; el origen en el medio.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_obras.py y salmar_caza.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = "/tmp/salmar_curandera_render"
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py y salmar_caza.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24), "Agua": (0.30, 0.58, 0.78),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Mimbre": (0.68, 0.53, 0.32), "Mimbre_Osc": (0.46, 0.34, 0.19),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Hoja": (0.30, 0.52, 0.18), "Hierba_Seca": (0.56, 0.58, 0.28),
    # la curandera
    "Tierra_Clara": (0.52, 0.42, 0.31), "Tierra_Surco": (0.23, 0.18, 0.14),
    "Hoja_Clara": (0.46, 0.66, 0.24), "Hoja_Osc": (0.20, 0.40, 0.15), "Salvia": (0.52, 0.62, 0.45),
    "Tallo": (0.38, 0.46, 0.20), "Tallo_Seco": (0.50, 0.50, 0.30),
    "Lavanda": (0.58, 0.44, 0.82), "Lavanda_Osc": (0.42, 0.30, 0.66),
    "Flor_Roja": (0.84, 0.16, 0.13), "Flor_Amarilla": (0.97, 0.80, 0.20), "Flor_Centro": (0.82, 0.46, 0.10),
    "Flor_Azul": (0.40, 0.44, 0.88), "Flor_Oscura": (0.22, 0.12, 0.08),
    "Vidrio": (0.80, 0.88, 0.86), "Vidrio_Ambar": (0.86, 0.52, 0.16), "Vidrio_Rojo": (0.62, 0.20, 0.14),
    "Vidrio_Verde": (0.40, 0.62, 0.36), "Vidrio_Marron": (0.48, 0.30, 0.16), "Corcho": (0.70, 0.54, 0.34),
    "Mortero": (0.64, 0.63, 0.60), "Mortero_Osc": (0.50, 0.49, 0.47), "Pasta": (0.40, 0.56, 0.20),
    "Caldero": (0.14, 0.14, 0.15), "Pocion": (0.36, 0.50, 0.22),
    "Manta": (0.56, 0.24, 0.19), "Manta_Raya": (0.86, 0.78, 0.60),
    "Venda": (0.95, 0.94, 0.90), "Venda_Linea": (0.76, 0.73, 0.66),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Caldero": (0.55, 0.45), "Agua": (0.15, 0.0), "Pocion": (0.25, 0.0),
          "Vidrio": (0.15, 0.0), "Vidrio_Ambar": (0.25, 0.0), "Vidrio_Rojo": (0.25, 0.0), "Vidrio_Verde": (0.25, 0.0),
          "Vidrio_Marron": (0.25, 0.0), "Mortero": (0.8, 0.0)}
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

def box(size, loc, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = act(); o.scale = size; o.data.materials.append(M(mat))
    return o

def cyl(r, depth, loc, mat, verts=7, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = act(); o.data.materials.append(M(mat))
    return o

def ico(r, loc, mat, sub=1):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = act(); o.data.materials.append(M(mat))
    return o

def bead(r, loc, mat, sz=0.75):
    """Una bolita barata y facetada (un octaedro, 8 triángulos): el centro de las flores y las
    cabezuelas amarillas, que son muchas; `sz` la aplasta en Z."""
    x, y, z = loc
    v = [(x + r, y, z), (x, y + r, z), (x - r, y, z), (x, y - r, z), (x, y, z + r * sz), (x, y, z - r * sz)]
    f = [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)]
    o = mesh_obj("cuenta", v, f, mat); _fix_normals(o)
    return o

def mesh_obj(name, verts, faces, mat):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat))
    return o

def _fix_normals(o):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data); bm.free(); o.data.update()

def beam(a, b, r, mat, verts=6):
    """Un palo de `a` a `b` (puntos 3D)."""
    a = Vector(a); b = Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = act(); o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); o.data.materials.append(M(mat))
    return o

def tube(pts, radii, mat, sides=6, sx=1.0, sy=1.0, ref=(1, 0, 0), name="tubo"):
    """Un caño facetado que sigue la polilínea `pts` con un radio por punto (o uno solo)."""
    pts = [Vector(p) for p in pts]
    if not isinstance(radii, (list, tuple)): radii = [radii] * len(pts)
    n = len(pts)
    verts, faces = [], []
    prev = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        if prev is None:
            r0 = Vector(ref)
            if abs(r0.dot(t)) > 0.95: r0 = Vector((0, 0, 1)) if abs(t.z) < 0.95 else Vector((0, 1, 0))
            N = (r0 - r0.dot(t) * t).normalized()
        else:
            N = (prev - prev.dot(t) * t).normalized()
        B = t.cross(N); prev = N
        for k in range(sides):
            a = math.tau * k / sides + math.pi / sides
            verts.append(p + radii[i] * (math.cos(a) * sx * N + math.sin(a) * sy * B))
    for i in range(n - 1):
        for k in range(sides):
            a = i * sides + k; b = i * sides + (k + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range(sides))[::-1]); faces.append(tuple(range((n - 1) * sides, n * sides)))
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def lathe(profile, mat, sides=10, name="torno"):
    """Un sólido de revolución sobre Z: `profile` es [(radio, z)] de afuera abajo, por el borde y por
    adentro hasta el fondo de adentro (los de radio 0 cierran con un abanico). Para el mortero, el
    caldero, los cuencos y el balde."""
    verts, faces, rings = [], [], []
    for (r, z) in profile:
        if r < 1e-6:
            rings.append([len(verts)]); verts.append((0.0, 0.0, z))
        else:
            ring = []
            for k in range(sides):
                a = math.tau * k / sides
                ring.append(len(verts)); verts.append((math.cos(a) * r, math.sin(a) * r, z))
            rings.append(ring)
    for A, B in zip(rings, rings[1:]):
        if len(A) == 1 and len(B) == 1: continue
        if len(A) == 1:
            for k in range(sides): faces.append((A[0], B[(k + 1) % sides], B[k]))
        elif len(B) == 1:
            for k in range(sides): faces.append((A[k], A[(k + 1) % sides], B[0]))
        else:
            for k in range(sides): faces.append((A[k], A[(k + 1) % sides], B[(k + 1) % sides], B[k]))
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def placed(fn, loc=(0, 0, 0), yaw=0.0, tilt=(0.0, 0.0), up=None):
    """Arma algo con `fn` alrededor del origen y lo lleva a `loc`, girado `yaw` (sobre Z) e inclinado
    `tilt` (sobre X y sobre Y), o con su +Z apuntando a `up`. Devuelve lo que devuelva `fn`."""
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
    if up is not None:
        q = Vector((0, 0, 1)).rotation_difference(Vector(up).normalized())
        R = Matrix.Translation(Vector(loc)) @ q.to_matrix().to_4x4() @ Matrix.Rotation(yaw, 4, "Z")
    else:
        R = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt[1], 4, "Y") @ Matrix.Rotation(tilt[0], 4, "X")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = R @ o.matrix_world
    return out

def named(name, fn):
    """Lo que arma `fn` queda aparte con el nombre `name` (como _level de salmar_obras.py)."""
    before = set(bpy.context.scene.objects)
    out = fn()
    for o in set(bpy.context.scene.objects) - before: o.name = name
    return out

def empty(name, loc):
    o = bpy.data.objects.new(name, None); o.location = loc
    o.empty_display_type = "SPHERE"; o.empty_display_size = 0.2
    bpy.context.scene.collection.objects.link(o)
    return o

def turned(fn, *args, **kw):
    """Arma algo con `fn` y lo gira 90° sobre Z alrededor del origen (lo que está a lo largo de Y
    pasa a ir a lo largo de X). Devuelve lo que devuelva `fn` (de salmar_obras.py)."""
    before = set(bpy.context.scene.objects)
    out = fn(*args, **kw)
    bpy.context.view_layer.update()
    R = Matrix.Rotation(math.pi / 2, 4, "Z")
    for o in set(bpy.context.scene.objects) - before:
        o.matrix_world = R @ o.matrix_world
    return out

# ── Troncos y paja (copiados de salmar_obras.py) ─────────────────────────────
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

def log_walls(W, D, courses, r, rnd, front_gap=None, over=0.24):
    """Paredes de troncos apilados que se cruzan en las esquinas; `front_gap(k)` → (x0, x1) del
    hueco del frente en la hilada k. Devuelve el alto de arriba de la pared."""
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
        for x in (-W / 2, W / 2):
            log_y(-D / 2 - over, D / 2 + over, x, zs, r, rnd)
    return r + (courses - 1) * step + r + step * 0.5

def log_gables_x(W, D, top, r, rnd, pitch_deg=40, inset=0.25):
    """Los hastiales a los costados (±X), para una casa con la cumbrera a lo largo del frente."""
    pitch = math.radians(pitch_deg); step = 2 * r - 0.02; j = 0
    while True:
        h = r + j * step
        half = D / 2 - h / math.tan(pitch)
        if half < inset: break
        for x in (-W / 2, W / 2): log_y(-half, half, x, top + step * 0.5 + h, r, rnd)
        j += 1

def thatch_gable(W, D, top, pitch_deg, rnd, rows=6, eave_out=0.5, over=0.45):
    """El techo de paja a dos aguas de las casas grandes: hileras escalonadas como tejas, cada
    una con su fleco más oscuro abajo, el borde del alero desparejo y la cumbrera. Devuelve el alto
    de la cumbrera y el del alero."""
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

def ladder(foot, top, width, rungs):
    fx, fy, fz = foot; tx, ty, tz = top
    for dx in (-width / 2, width / 2):
        beam((fx + dx, fy, fz), (tx + dx, ty, tz), 0.04, "Madera_Osc", 6)
    for k in range(1, rungs + 1):
        t = k / (rungs + 1)
        y = fy + (ty - fy) * t; z = fz + (tz - fz) * t
        beam((fx - width / 2, y, z), (fx + width / 2, y, z), 0.03, "Madera", 6)

# ── Las hierbas: hojas, brotes, matas y flores ──────────────────────────────
def leaf(base, ang, tilt, length, width, mat, thick=0.012, shape="rombo"):
    """Una hoja chata que sale de `base` hacia el ángulo `ang` (sobre Z), levantada `tilt` (rad):
    "rombo" (la más ancha a 0,4 del largo; 12 triángulos) o "punta" (ancha en la base y aguda en la
    punta, para los atados: 8 triángulos)."""
    L, w, t = length, width / 2, thick / 2
    pts = [(0, 0), (0.4 * L, -w), (L, 0), (0.4 * L, w)] if shape == "rombo" else [(0, -w * 0.8), (L, 0), (0, w * 0.8)]
    R = Matrix.Rotation(ang, 3, "Z") @ Matrix.Rotation(-tilt, 3, "Y")
    b = Vector(base)
    verts = [b + R @ Vector((x, y, t)) for x, y in pts] + [b + R @ Vector((x, y, -t)) for x, y in pts]
    n = len(pts)
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)]
    o = mesh_obj("hoja", verts, faces, mat); _fix_normals(o)
    return o

def star(ro, ri, n, th, mat, name="flor"):
    """Una flor chata vista de arriba: una estrella de `n` pétalos (radios `ro` y `ri`), de grueso
    `th`, con la base en z = 0."""
    verts = [(0, 0, th), (0, 0, 0)]
    for i in range(2 * n):
        r = ro if i % 2 == 0 else ri
        a = i * math.pi / n
        verts.append((math.cos(a) * r, math.sin(a) * r, th * 0.6))
    m = 2 * n
    faces = []
    for i in range(m):   # arriba la estrella, abajo el cono que cierra hacia el tallo
        j = (i + 1) % m
        faces.append((0, 2 + i, 2 + j))
        faces.append((1, 2 + j, 2 + i))
    return mesh_obj(name, verts, faces, mat)

def sprout(rnd, s=1.0):
    """El brote (Nivel 1): una roseta de hojas claras, baja (~0,09·s)."""
    n = rnd.randint(5, 7)
    a0 = rnd.uniform(0, math.tau)
    for i in range(n):
        a = a0 + i * math.tau / n + rnd.uniform(-0.2, 0.2)
        leaf((0, 0, 0.01), a, rnd.uniform(0.4, 0.75), 0.12 * s * rnd.uniform(0.85, 1.1), 0.05 * s, "Hoja_Clara" if i % 3 else "Hoja")
    for i in range(3):   # las hojitas del medio, paradas
        a = a0 + i * math.tau / 3 + 0.5
        leaf((0, 0, 0.02), a, 1.15, 0.08 * s, 0.035 * s, "Hoja_Clara")

def bush(rnd, s=1.0, tones=("Hoja", "Hoja_Osc")):
    """La mata (Nivel 2): bolas de hojas facetadas, de ~0,3·s de alto, y hojas que asoman abajo."""
    for k, (dx, dy, dz, r) in enumerate(((0.0, 0.0, 0.13, 0.115), (0.08, 0.035, 0.085, 0.085), (-0.07, 0.05, 0.09, 0.09),
                                         (0.015, -0.08, 0.085, 0.085), (0.0, 0.01, 0.22, 0.075))):
        o = ico(r * s, (dx * s, dy * s, dz * s), tones[k % len(tones)])
        for v in o.data.vertices: v.co *= rnd.uniform(0.85, 1.12)
        o.scale = (1.0, 1.0, 0.85)
    a0 = rnd.uniform(0, math.tau)
    for i in range(6):
        a = a0 + i * math.tau / 6
        leaf((math.cos(a) * 0.06 * s, math.sin(a) * 0.06 * s, 0.03 * s), a, 0.35, 0.13 * s, 0.05 * s, tones[i % len(tones)])

def stem_to(top, r=0.0065, mat="Tallo", base=(0, 0, 0.01)):
    beam(base, top, r, mat, 3)

def flower_heads(rnd, kind, s=1.0):
    """Las flores (Nivel 3), cada una con su tallo desde la tierra: así, sumadas a un brote o a una
    mata, se leen como la planta florecida.
    lavanda: espigas violetas; roja: flores rojas de cinco pétalos; amarilla: margaritas amarillas
    con el centro naranja; azul: florcitas azules más bajas."""
    if kind == "lavanda":
        n = 8
        for i in range(n):
            a = i * math.tau / n + rnd.uniform(-0.25, 0.25)
            lean = rnd.uniform(0.12, 0.38)
            L = rnd.uniform(0.40, 0.52) * s
            top = Vector((math.cos(a) * math.sin(lean) * L, math.sin(a) * math.sin(lean) * L, math.cos(lean) * L))
            stem_to(top * 0.72, 0.006, "Tallo_Seco")
            tube([top * 0.7, top * 1.06], [0.019 * s, 0.008 * s], "Lavanda" if i % 3 else "Lavanda_Osc", sides=5)
        return
    spec = {"roja": (4, 5, 0.06, 0.03, "Flor_Roja", "Flor_Oscura", (0.30, 0.44)),
            "amarilla": (4, 8, 0.055, 0.032, "Flor_Amarilla", "Flor_Centro", (0.26, 0.38)),
            "azul": (5, 5, 0.04, 0.02, "Flor_Azul", "Flor_Amarilla", (0.18, 0.28))}[kind]
    n, petals, ro, ri, mat, centre, (h0, h1) = spec
    for i in range(n):
        a = i * math.tau / n + rnd.uniform(-0.3, 0.3)
        lean = rnd.uniform(0.15, 0.45) if i else rnd.uniform(0.0, 0.12)
        L = rnd.uniform(h0, h1) * s
        top = Vector((math.cos(a) * math.sin(lean) * L, math.sin(a) * math.sin(lean) * L, math.cos(lean) * L))
        stem_to(top)
        mid = top * 0.5
        leaf(tuple(mid), a + rnd.uniform(-1.2, 1.2), 0.5, 0.07 * s, 0.03 * s, "Hoja")
        face = Vector((top.x, top.y, 0.0)) * 1.2 + Vector((0, 0, 1))   # la flor mira arriba, un poco afuera
        placed(lambda: (star(ro * s, ri * s, petals, 0.018 * s, mat), bead(ro * 0.4 * s, (0, 0, 0.018 * s), centre, 0.6)), tuple(top), rnd.uniform(0, 1), up=tuple(face))

# ── Los atados de hierbas ───────────────────────────────────────────────────
BUNDLE = {   # el cuerpo del atado, lo de abajo (las puntas) y el tallo
    "lavanda": ("Tallo_Seco", "Lavanda", "Tallo_Seco"),
    "amarilla": ("Hoja", "Flor_Amarilla", "Tallo"),
    "verde": ("Hoja", "Hoja_Clara", "Tallo"),
    "salvia": ("Salvia", "Salvia", "Tallo_Seco"),
    "seca": ("Hierba_Seca", "Hierba_Seca", "Tallo_Seco"),
}

def herb_bundle(kind, rnd, L=0.38, cord=True, detail="medio"):
    """Un atado de hierbas colgado cabeza abajo: el nudo en el origen; cuelga hacia −Z. Los tallos
    cortados asoman arriba del nudo; el cuerpo es un cono que se abre hacia abajo, cubierto de hojas
    caídas en tres vueltas, y abajo (lo que más se ve) las espigas de lavanda, las cabezuelas
    amarillas o más hojas, con unas puntas que asoman. Con `cord`, el hilo que sube 0,065. `detail`:
    "medio" (los colgados del alero) o "liviano" (menos hojas y más pegadas al cono: los acostados de
    la mesa y de la pila)."""
    light = detail == "liviano"
    body, tip, stalk = BUNDLE[kind]
    tones = LEAF_TONES[kind]
    if cord: beam((0, 0, -0.01), (0, 0, 0.065), 0.005, "Soga", 4)
    ns = 3 if light else 4
    for k in range(ns):   # los tallos cortados, arriba del nudo
        a = k * math.tau / ns + 0.3
        beam((0, 0, -0.03), (math.cos(a) * 0.022, math.sin(a) * 0.022, 0.04), 0.0065, stalk, 4)
    cyl(0.028, 0.04, (0, 0, -0.03), "Soga", verts=6 if light else 7)   # el nudo
    tube([(0, 0, -0.04), (0, 0, -L * 0.4), (0, 0, -L * 0.8)], [0.03, 0.06, 0.08], body, sides=6 if light else 8)   # el cuerpo
    def spike(a, b, r, mat):   # la espiga de lavanda, de un tramo
        tube([a, b], [r, r * 0.45], mat, sides=4 if light else 5)
    down = Vector((0, 0, -1))
    rings = ((0.36, 3, 0.05), (0.58, 4, 0.068), (0.79, 4, 0.08)) if light else ((0.36, 4, 0.05), (0.58, 5, 0.068), (0.79, 6, 0.08))
    droop = -1.35 if light else -1.1
    for ring, (f, n, rad) in enumerate(rings):
        z = -L * f
        off = rnd.uniform(0, math.tau)
        for i in range(n):
            a = off + i * math.tau / n + rnd.uniform(-0.2, 0.2)
            out = Vector((math.cos(a), math.sin(a), 0.0))
            p = out * rad + Vector((0, 0, z))
            if kind == "lavanda" and ring:   # las espigas, de punta hacia abajo y un poco afuera
                d = (out * 0.4 + down).normalized()
                spike(p - d * 0.02, p + d * 0.115, 0.019, "Lavanda" if (i + ring) % 3 else "Lavanda_Osc")
            elif kind == "amarilla" and ring:   # las cabezuelas, de a dos
                for j in range(2):
                    q = p + out * 0.022 + Vector((rnd.uniform(-0.018, 0.018), rnd.uniform(-0.018, 0.018), -0.02 - 0.03 * j))
                    bead(0.028, tuple(q), "Flor_Amarilla" if (i + j) % 4 else "Flor_Centro")
            else:   # las hojas caídas
                leaf(tuple(p), a, droop + rnd.uniform(-0.15, 0.15), 0.105, 0.05, tones[(i + ring) % len(tones)], shape="punta")
    nb = 2 if light else 4
    for i in range(nb):   # abajo: lo que asoma del cono
        a = i * math.tau / nb + rnd.uniform(-0.3, 0.3)
        out = Vector((math.cos(a), math.sin(a), 0.0))
        p = out * 0.045 + Vector((0, 0, -L * 0.8))
        q = out * 0.065 + Vector((0, 0, -L * rnd.uniform(0.98, 1.06)))
        if kind == "lavanda":
            spike(p, q, 0.018, "Lavanda" if i % 2 else "Lavanda_Osc")
        elif kind == "amarilla":
            beam(p, q, 0.007, stalk, 4)
            bead(0.029, tuple(q), "Flor_Amarilla")
        else:
            leaf(tuple(p), a, -1.35, 0.1, 0.046, tones[i % len(tones)], shape="punta")

LEAF_TONES = {"lavanda": ("Salvia", "Tallo_Seco"), "amarilla": ("Hoja", "Hoja_Osc"), "verde": ("Hoja", "Hoja_Clara", "Hoja_Osc"),
              "salvia": ("Salvia", "Hierba_Seca"), "seca": ("Hierba_Seca", "Tallo_Seco")}

# ── Canastos, cuencos y frascos ─────────────────────────────────────────────
def wicker(loc, rx, ry, h, n=14, handles=False):
    """Un canasto de mimbre: varas paradas en dos tonos, el fondo, dos aros y el borde (ovalado si
    `rx` ≠ `ry`); con `handles`, las dos asas en las puntas de X."""
    x, y, z = loc
    rr = min(0.03, min(rx, ry) * 0.16)
    for i in range(n):
        a = i * math.tau / n
        p0 = (x + math.cos(a) * rx * 0.84, y + math.sin(a) * ry * 0.84, z + 0.01)
        p1 = (x + math.cos(a) * rx, y + math.sin(a) * ry, z + h)
        beam(p0, p1, rr, "Mimbre" if i % 2 else "Mimbre_Osc", 4)
    o = cyl(1.0, 0.025, (x, y, z + 0.0125), "Mimbre_Osc", verts=n); o.scale = (rx * 0.86, ry * 0.86, 1.0)
    for dz, k in ((h * 0.45, 0.93), (h, 1.03)):
        bpy.ops.mesh.primitive_torus_add(major_radius=rx * k, minor_radius=0.016, major_segments=n, minor_segments=3, location=(x, y, z + dz))
        t = act(); t.scale = (1.0, ry / rx, 1.0); t.data.materials.append(M("Mimbre_Osc"))
    if handles:
        for sx in (-1, 1):
            tube([(x + sx * rx * 0.98, y - 0.08, z + h), (x + sx * (rx + 0.05), y - 0.05, z + h + 0.06), (x + sx * (rx + 0.05), y + 0.05, z + h + 0.06), (x + sx * rx * 0.98, y + 0.08, z + h)],
                 0.014, "Mimbre_Osc", sides=5)

def jar(x, y, z, r, h, content, rnd):
    """Un frasco: el contenido de color que se ve por el vidrio, el vidrio vacío de arriba, el cuello
    y el corcho."""
    cyl(r, h * 0.74, (x, y, z + h * 0.37), content, verts=8)
    cyl(r * 1.02, h * 0.14, (x, y, z + h * 0.81), "Vidrio", verts=8)
    cyl(r * 0.66, h * 0.1, (x, y, z + h * 0.93), "Vidrio", verts=8)
    cyl(r * 0.56, h * 0.14, (x, y, z + h * 1.02), "Corcho", verts=7, rot=(rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), 0))

def mortar(x, y, z, s=1.0):
    """El mortero de piedra con la pasta verde adentro y la mano apoyada (inclinada hacia +X)."""
    o = lathe([(0, 0), (0.072 * s, 0), (0.086 * s, 0.03 * s), (0.098 * s, 0.09 * s), (0.102 * s, 0.118 * s), (0.082 * s, 0.118 * s), (0.07 * s, 0.075 * s), (0.042 * s, 0.05 * s), (0, 0.045 * s)], "Mortero", sides=9)
    o.location = (x, y, z)
    cyl(0.062 * s, 0.012 * s, (x, y, z + 0.057 * s), "Pasta", verts=9)
    beam((x - 0.01 * s, y, z + 0.06 * s), (x + 0.075 * s, y + 0.02 * s, z + 0.23 * s), 0.017 * s, "Mortero_Osc", 6)
    ico(0.027 * s, (x - 0.008 * s, y, z + 0.064 * s), "Mortero_Osc")

def bowl(x, y, z, r, mat, fill=None):
    """Un cuenco; `fill`: el material de lo que tiene adentro (agua, pasta)."""
    o = lathe([(0, 0), (r * 0.55, 0), (r * 0.9, r * 0.35), (r, r * 0.62), (r * 0.86, r * 0.62), (r * 0.76, r * 0.38), (0, r * 0.3)], mat, sides=10)
    o.location = (x, y, z)
    if fill: cyl(r * 0.8, 0.01, (x, y, z + r * 0.48), fill, verts=10)

def cauldron(x, y, z):
    """El caldero de hierro negro con el brebaje verde, tres patitas y las dos orejas."""
    o = lathe([(0, 0.04), (0.11, 0.04), (0.168, 0.09), (0.195, 0.16), (0.186, 0.225), (0.158, 0.265), (0.176, 0.29), (0.15, 0.29), (0.138, 0.262), (0, 0.25)], "Caldero", sides=12)
    o.location = (x, y, z)
    cyl(0.142, 0.012, (x, y, z + 0.257), "Pocion", verts=12)
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        cyl(0.022, 0.06, (x + math.cos(a) * 0.095, y + math.sin(a) * 0.095, z + 0.03), "Caldero", verts=6)
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.035, minor_radius=0.01, major_segments=8, minor_segments=4, location=(x + sx * 0.19, y, z + 0.25), rotation=(math.pi / 2, 0, 0))
        act().data.materials.append(M("Caldero"))
    beam((x - 0.02, y + 0.03, z + 0.24), (x + 0.11, y + 0.19, z + 0.47), 0.012, "Madera", 5)   # el cucharón apoyado

def bucket(x, y, z, water=True):
    lathe([(0, 0), (0.13, 0), (0.15, 0.27), (0.13, 0.27), (0.115, 0.03), (0, 0.03)], "Tabla_Osc", sides=10).location = (x, y, z)
    for dz, r in ((0.05, 0.138), (0.21, 0.148)):
        cyl(r, 0.025, (x, y, z + dz), "Hierro", verts=10)
    if water: cyl(0.125, 0.01, (x, y, z + 0.22), "Agua", verts=10)
    tube([(x - 0.145, y, z + 0.25), (x - 0.1, y, z + 0.4), (x + 0.1, y, z + 0.4), (x + 0.145, y, z + 0.25)], 0.008, "Hierro", sides=4)

def table(tx, ty, th, tl, tw, rnd, legs=0.08):
    """La mesa de tablas: el tablero de tres tablas, las patas y los travesaños (como en salmar_caza.py)."""
    for k, (dy, mat) in enumerate(((-tw / 3, "Tabla"), (0.0, "Tabla_Media"), (tw / 3, "Tabla"))):
        box((tl + 0.02 * (k % 2), tw / 3 - 0.012, 0.06), (tx, ty + dy, th - 0.03), mat, rot=(0, 0, rnd.uniform(-0.01, 0.01)))
    for dx in (-tl / 2 + 0.09, tl / 2 - 0.09):
        for dy in (-tw / 2 + 0.07, tw / 2 - 0.07):
            box((legs, legs, th - 0.06), (tx + dx, ty + dy, (th - 0.06) / 2), "Madera_Osc", rot=(0, rnd.uniform(-0.03, 0.03), 0))
        box((0.06, tw - 0.1, 0.06), (tx + dx, ty, 0.2), "Madera_Osc")
    box((tl - 0.16, 0.05, 0.06), (tx, ty, 0.2), "Madera_Osc")

# ── La choza de la curandera ────────────────────────────────────────────────
#  La planta (Blender): la choza de W × D con la cumbrera a lo largo del frente (X) y la puerta en la
#  pared de adelante (−Y), corrida a la izquierda; la vara de los atados al borde del alero de adelante;
#  la mesa adelante a la derecha y la mesita con el caldero en el hastial derecho; la huerta al costado
#  izquierdo. La terminada y el armazón usan las mismas.
CUR_W, CUR_D, CUR_R = 4.0, 3.5, 0.14
CUR_COURSES = 8
CUR_PITCH = 40
CUR_EAVE, CUR_OVER = 0.5, 0.42          # cuánto sale la paja adelante/atrás (el alero) y a los costados
CUR_DOOR = (-1.0, -0.15)                # el vano de la puerta (x)
CUR_HERB_Y, CUR_HERB_Z = -2.34, 1.70    # la vara de los atados: al borde de afuera del alero (que la paja no la tape desde arriba)
CUR_HERBS = ((-1.95, "lavanda"), (-1.62, "verde"), (-1.29, "amarilla"),            # a la izquierda de la puerta
             (0.10, "amarilla"), (0.43, "verde"), (0.76, "lavanda"), (1.09, "salvia"), (1.42, "amarilla"), (1.75, "verde"), (2.05, "lavanda"))
CUR_TABLE = (1.05, -3.32, 0.8, 1.1, 0.6)     # la mesa: x, y, alto, largo (X), ancho (Y)
CUR_STAND = (1.05, -2.74)                    # donde se para la curandera: atrás de la mesa, mirando al frente
CUR_SIDE = (2.85, -0.95, 0.62, 0.72, 0.5)    # la mesita del caldero: x, y, alto, largo (Y), ancho (X)
CUR_BASKET = (-1.52, -2.4)                   # la canasta junto a la puerta
CUR_GARDEN = (-3.95, -0.9, 2.6, 2.0)         # la huerta: centro (x, y), ancho (X) y fondo (Y) de la cerca
CUR_GATE = 0.32                              # medio ancho de la entrada de la huerta (al medio del frente)
CUR_BEDS = ((-1.3, 0.5), (0.95, 0.5))         # el medio de cada jergón, adentro (Cama_1, Cama_2): entra con su cuenco sin tocar las paredes
ORIGINS = {}                                 # el origen de los nodos que el juego busca por nombre

# Las plantas de la huerta: (columna, fila, la base, la flor). La base va en el Nivel 1 (brote) o en
# el 2 (mata); la flor, en el 3, sale de esa misma planta.
GARDEN_XS = (-0.95, -0.52, 0.52, 0.95)
GARDEN_YS = (-0.6, -0.2, 0.2, 0.6)
GARDEN_PLANTS = (
    (0, 0, "brote", "roja"), (0, 1, "mata", "lavanda"), (0, 2, "brote", "amarilla"), (0, 3, "mata", None),
    (1, 0, "mata", "azul"), (1, 1, "brote", None), (1, 2, "mata", "lavanda"), (1, 3, "brote", "roja"),
    (2, 0, "brote", "amarilla"), (2, 1, "mata", "lavanda"), (2, 2, "brote", "roja"), (2, 3, "mata", "azul"),
    (3, 0, "mata", None), (3, 1, "brote", "roja"), (3, 2, "mata", "lavanda"), (3, 3, "brote", "amarilla"))

def garden_fence(rnd, rails=True, posts_only_h=None):
    """La cerca de la huerta: postes y dos travesaños, con la entrada al medio del frente y la
    portezuela abierta hacia afuera. Con `rails` = False, solo los postes (el armazón)."""
    gx, gy, gw, gd = CUR_GARDEN
    x0, x1, y0, y1 = gx - gw / 2, gx + gw / 2, gy - gd / 2, gy + gd / 2
    def post(x, y, h):
        box((0.085, 0.085, h), (x, y, h / 2), "Madera_Osc", rot=(rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), rnd.uniform(0, 0.4)))
        box((0.1, 0.1, 0.03), (x, y, h + 0.005), "Tronco_Corte", rot=(0, 0, rnd.uniform(0, 0.4)))
    H = posts_only_h or 0.72
    xs = [x0 + k * gw / 4 for k in range(5)]
    ys = [y0 + k * gd / 3 for k in range(4)]
    for x in xs:   # el frente (con la entrada) y atrás
        for y in (y0, y1):
            if y == y0 and abs(x - gx) < CUR_GATE + 0.05: continue
            post(x, y, H + (0.08 if x in (x0, x1) else 0.0))
    for x in (gx - CUR_GATE, gx + CUR_GATE): post(x, y0, H + 0.1)   # los de la entrada, más altos
    for y in ys[1:-1]:
        for x in (x0, x1): post(x, y, H)
    if not rails: return
    for z in (0.3, 0.58):
        for (a, b) in (((x0, y1), (x1, y1)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y0), (gx - CUR_GATE, y0)), ((gx + CUR_GATE, y0), (x1, y0))):
            beam((a[0], a[1], z), (b[0], b[1], z + rnd.uniform(-0.025, 0.025)), 0.03, "Madera" if rnd.random() < 0.6 else "Tabla_Media", 6)
    def gate():   # la portezuela: dos travesaños, los dos montantes y la riostra
        w = 2 * CUR_GATE - 0.06
        for z in (0.22, 0.55): box((w, 0.035, 0.07), (w / 2, 0, z), "Tabla")
        for x in (0.03, w - 0.03): box((0.05, 0.04, 0.5), (x, 0, 0.39), "Madera")
        box((math.hypot(w, 0.33), 0.03, 0.05), (w / 2, 0, 0.385), "Tabla_Media", rot=(0, -math.atan2(0.33, w), 0))
    placed(gate, (gx - CUR_GATE + 0.03, y0 - 0.02, 0.0), -1.85)

def garden_beds(dug=False):
    """La tierra de la huerta: el piso de tierra, los dos canteros a los lados del caminito del medio
    (con los surcos) y el caminito de tierra pisada. `dug`: recién carpida (el armazón)."""
    gx, gy, gw, gd = CUR_GARDEN
    box((gw - 0.12, gd - 0.12, 0.03), (gx, gy, 0.015), "Tierra")
    box((0.56, gd - 0.16, 0.035), (gx, gy, 0.02), "Tierra_Clara")   # el caminito
    for sx in (-1, 1):
        cx = gx + sx * 0.735
        box((0.86, gd - 0.3, 0.07), (cx, gy, 0.035), "Tierra_Osc" if not dug else "Tierra")
        for dx in (-0.215, 0.215):   # el lomo de cada surco, apenas más alto
            box((0.3, gd - 0.36, 0.03), (cx + dx, gy, 0.078), "Tierra_Osc" if not dug else "Tierra_Osc", rot=(0, 0, 0.0))
        box((0.05, gd - 0.34, 0.012), (cx, gy, 0.072), "Tierra_Surco")    # el surco del medio

def herb_garden(rnd):
    gx, gy = CUR_GARDEN[:2]
    garden_beds()
    garden_fence(rnd)
    lv = {1: [], 2: [], 3: []}
    for (i, j, base, flor) in GARDEN_PLANTS:
        x = gx + GARDEN_XS[i] + rnd.uniform(-0.04, 0.04)
        y = gy + GARDEN_YS[j] + rnd.uniform(-0.04, 0.04)
        yaw = rnd.uniform(0, math.tau)
        sz = 1.2 * rnd.uniform(0.9, 1.1)
        if base == "brote":
            lv[1].append((lambda sz=sz: sprout(rnd, sz), (x, y, 0.085), yaw))
        else:
            tones = ("Salvia", "Hoja_Osc") if flor == "lavanda" else (("Hoja", "Hoja_Osc") if (i + j) % 3 else ("Hoja_Clara", "Hoja"))
            lv[2].append((lambda sz=sz, tones=tones: bush(rnd, sz, tones), (x, y, 0.08), yaw))
        if flor:
            lv[3].append((lambda flor=flor, sz=sz: flower_heads(rnd, flor, sz), (x, y, 0.08), yaw))
    for k in (1, 2, 3):
        named("Nivel_hierbas_%d" % k, lambda k=k: [placed(fn, loc, yaw) for (fn, loc, yaw) in lv[k]])
    empty("Huerta", (gx, gy, 0.0))

def door_and_front(rnd, top):
    D = CUR_D
    x0, x1 = CUR_DOOR
    w = (x1 - x0) / 3
    for i in range(3):   # la puerta de tablas con dos travesaños, la argolla, el dintel y el escalón
        box((w - 0.01, 0.06, 1.55), (x0 + w * (i + 0.5), -D / 2 + 0.06, 0.775), "Puerta" if i != 1 else "Madera_Osc")
    for z in (0.35, 1.2): box((x1 - x0 - 0.06, 0.04, 0.09), ((x0 + x1) / 2, -D / 2 + 0.02, z), "Madera_Osc")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.012, major_segments=8, minor_segments=4, location=(x1 - 0.18, -D / 2, 0.78), rotation=(math.pi / 2, 0, 0))
    act().data.materials.append(M("Hierro"))
    box((x1 - x0 + 0.3, 0.2, 0.18), ((x0 + x1) / 2, -D / 2, 1.62), "Madera_Osc")
    box((x1 - x0 + 0.1, 0.5, 0.1), ((x0 + x1) / 2, -D / 2 - 0.36, 0.05), "Piedra_Osc", rot=(0, 0, 0.05))

def herb_line(rnd):
    """La vara de los atados al borde del alero, colgada de tres hilos, y los atados (fuera del vano
    de la puerta)."""
    y, z = CUR_HERB_Y, CUR_HERB_Z
    beam((-2.2, y, z), (2.2, y + 0.01, z + 0.01), 0.022, "Madera", 6)
    for x in (-2.12, -0.58, 2.12):
        beam((x, y, z), (x, y + 0.05, z + 0.32), 0.006, "Soga", 4)
    for (x, kind) in CUR_HERBS:
        placed(lambda kind=kind: herb_bundle(kind, rnd, L=rnd.uniform(0.36, 0.41)), (x + rnd.uniform(-0.02, 0.02), y, z - 0.085), rnd.uniform(0, math.tau))

def healer_table(rnd):
    """La mesa (Mesa): el tablero, los frascos de colores, el mortero con la mano, un atado y unas
    hojas sueltas."""
    tx, ty, th, tl, tw = CUR_TABLE
    def build():
        table(tx, ty, th, tl, tw, rnd)
        for (dx, dy, r, h, content) in ((-0.43, 0.15, 0.065, 0.21, "Vidrio_Ambar"), (-0.29, 0.18, 0.055, 0.16, "Vidrio_Rojo"), (-0.43, -0.06, 0.052, 0.14, "Vidrio_Verde"),
                                        (-0.3, 0.02, 0.045, 0.12, "Vidrio_Marron"), (-0.18, 0.2, 0.04, 0.1, "Vidrio_Ambar")):
            jar(tx + dx, ty + dy, th, r, h, content, rnd)
        mortar(tx + 0.0, ty + 0.08, th, s=1.2)
        bowl(tx + 0.2, ty - 0.15, th, 0.08, "Madera", fill="Pasta")
        placed(lambda: placed(lambda: herb_bundle("lavanda", rnd, L=0.32, cord=False, detail="liviano"), (0, 0, 0), 0.7), (tx + 0.52, ty + 0.17, th + 0.075), 0.0, tilt=(0.0, math.pi / 2))   # acostado, las puntas hacia −X
        for k in range(5):   # hojas sueltas sobre el tablero
            leaf((tx - 0.2 + k * 0.05, ty - 0.19 + (k % 2) * 0.05, th + 0.004), rnd.uniform(0, math.tau), 0.0, 0.07, 0.03, "Hoja_Clara" if k % 2 else "Hoja", thick=0.008)
    named("Mesa", build)
    ORIGINS["Mesa"] = (tx, ty, th)

def side_table(rnd):
    """La mesita del hastial derecho con el caldero y un cuenco; el balde al lado."""
    sx, sy, sh, sl, sw = CUR_SIDE
    for k, (dx, mat) in enumerate(((-sw / 3, "Tabla_Media"), (0.0, "Tabla"), (sw / 3, "Tabla_Osc"))):
        box((sw / 3 - 0.012, sl + 0.02 * (k % 2), 0.05), (sx + dx, sy, sh - 0.025), mat)
    for dx in (-sw / 2 + 0.07, sw / 2 - 0.07):
        for dy in (-sl / 2 + 0.07, sl / 2 - 0.07):
            box((0.07, 0.07, sh - 0.05), (sx + dx, sy + dy, (sh - 0.05) / 2), "Madera_Osc", rot=(rnd.uniform(-0.03, 0.03), 0, 0))
    box((sw - 0.1, 0.05, 0.05), (sx, sy, 0.18), "Madera_Osc")
    cauldron(sx, sy - 0.08, sh)
    bowl(sx - 0.06, sy + 0.24, sh, 0.075, "Mortero", fill="Agua")
    bucket(sx + 0.5, sy - 0.2, 0.0)

def door_basket(rnd):
    """La canasta junto a la puerta, con hierbas y flores recién juntadas."""
    x, y = CUR_BASKET
    wicker((x, y, 0.0), 0.2, 0.2, 0.24, n=12, handles=True)
    for k in range(9):
        a = k * 2.4; d = 0.03 + 0.11 * ((k * 37) % 10) / 10
        px, py = x + math.cos(a) * d, y + math.sin(a) * d
        if k % 3 == 0:
            tube([(px, py, 0.18), (px + math.cos(a) * 0.03, py + math.sin(a) * 0.03, 0.34)], [0.014, 0.01], "Lavanda", sides=5)
        elif k % 3 == 1:
            leaf((px, py, 0.2), a, 1.0, 0.13, 0.045, "Hoja" if k % 2 else "Hoja_Clara")
        else:
            bead(0.034, (px, py, 0.27), "Flor_Amarilla", 0.7)

def healer_hut():
    rnd = random.Random(121)
    W, D, r = CUR_W, CUR_D, CUR_R
    step = 2 * r - 0.02
    top = log_walls(W, D, CUR_COURSES, r, rnd, front_gap=lambda k: CUR_DOOR if k < 6 else None)
    log_gables_x(W, D, top - step * 0.5, r, rnd, CUR_PITCH)
    ridge, eave_z = turned(thatch_gable, D, W, top, CUR_PITCH, rnd, rows=6, eave_out=CUR_EAVE, over=CUR_OVER)
    print("CURANDERA cumbrera %.2f, alero %.2f, arriba de la pared %.2f" % (ridge, eave_z, top))
    door_and_front(rnd, top)
    for x in (-W / 2, W / 2):   # piedras de base en las esquinas
        for y in (-D / 2, D / 2):
            box((0.45, 0.45, 0.16), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
    herb_line(rnd)
    healer_table(rnd)
    side_table(rnd)
    door_basket(rnd)
    herb_garden(rnd)
    for k, (x, y) in enumerate(CUR_BEDS):
        empty("Cama_%d" % (k + 1), (x, y, 0.0))

def healer_hut_frame():
    """La choza a medio hacer: tres hiladas de troncos con el vano de la puerta, los postes, las
    soleras de arriba, los cabios en A con la cumbrera, los jabalcones, dos listones en el agua de
    adelante, la escalera apoyada, troncos y tablas esperando; y la huerta carpida con los postes
    de la cerca, los travesaños en el suelo y la pala clavada."""
    rnd = random.Random(122)
    W, D = CUR_W, CUR_D
    H = 2.1
    pitch = math.radians(CUR_PITCH)
    log_walls(W, D, 3, CUR_R, rnd, front_gap=lambda k: CUR_DOOR)
    x0, x1 = CUR_DOOR
    posts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2), (x0 - 0.08, -D / 2), (x1 + 0.08, -D / 2),
             (-W / 2, 0), (W / 2, 0), (-0.7, D / 2), (0.7, D / 2), (1.1, -D / 2)]
    for (x, y) in posts:
        beam((x, y, 0.0), (x, y, H), 0.075, "Madera", 6)
    for (a, b) in [((-W / 2, -D / 2), (W / 2, -D / 2)), ((-W / 2, D / 2), (W / 2, D / 2)), ((-W / 2, -D / 2), (-W / 2, D / 2)), ((W / 2, -D / 2), (W / 2, D / 2))]:
        beam((a[0], a[1], H), (b[0], b[1], H), 0.08, "Madera_Osc", 6)
    for (x, y) in posts[:4]:   # los jabalcones de las esquinas, en las dos paredes
        sx = 1 if x < 0 else -1; sy = 1 if y < 0 else -1
        beam((x, y, H - 0.6), (x + sx * 0.55, y, H - 0.04), 0.035, "Madera", 5)
        beam((x, y, H - 0.6), (x, y + sy * 0.55, H - 0.04), 0.035, "Madera", 5)
    beam((x0 - 0.08, -D / 2, 1.6), (x1 + 0.08, -D / 2, 1.6), 0.06, "Madera_Osc", 6)   # el dintel
    ridge = H + (D / 2) * math.tan(pitch)
    for k in range(5):
        x = -W / 2 + k * W / 4
        beam((x, -D / 2 - CUR_EAVE * 0.6, H - CUR_EAVE * 0.6 * math.tan(pitch)), (x, 0, ridge), 0.06, "Madera", 6)
        beam((x, D / 2 + CUR_EAVE * 0.6, H - CUR_EAVE * 0.6 * math.tan(pitch)), (x, 0, ridge), 0.06, "Madera", 6)
    beam((-W / 2 - 0.3, 0, ridge), (W / 2 + 0.3, 0, ridge), 0.07, "Madera_Osc", 6)
    for k in range(2):   # dos listones en el agua de adelante (donde va la paja)
        z = H + 0.3 + k * 0.42
        y = -D / 2 + (z - H) / math.tan(pitch)
        beam((-W / 2 - 0.25, y, z), (W / 2 + 0.25, y, z), 0.035, "Madera", 5)
    ladder((1.55, -D / 2 - 0.85, 0.0), (1.55, -D / 2 - 0.1, H + 0.2), 0.44, 6)
    for k in range(3):   # tablas esperando, adelante a la derecha
        box((1.5, 0.2, 0.05), (1.35 + k * 0.05, -D / 2 - 1.35 - k * 0.22, 0.025 + (0.05 if k == 1 else 0.0)), "Tabla" if k % 2 else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.1, 0.1)))
    for (x, z) in ((0.0, 0.13), (0.27, 0.13), (0.135, 0.36)):   # troncos esperando, a la derecha
        log_y(-0.9, 0.9, W / 2 + 0.75 + x, z, 0.13, rnd)
    # La huerta: carpida, los postes de la cerca y los travesaños en el suelo, la pala clavada
    gx, gy, gw, gd = CUR_GARDEN
    garden_beds(dug=True)
    garden_fence(rnd, rails=False)
    for k in range(4):
        beam((gx - 0.9 + k * 0.05, gy - gd / 2 - 0.45 - k * 0.09, 0.03), (gx + 0.9 + k * 0.03, gy - gd / 2 - 0.42 - k * 0.09, 0.03), 0.03, "Madera", 6)
    beam((gx + 0.55, gy + 0.3, 0.05), (gx + 0.62, gy + 0.36, 1.0), 0.02, "Madera", 5)   # la pala
    box((0.18, 0.03, 0.22), (gx + 0.545, gy + 0.3, 0.06), "Hierro", rot=(0.05, 0.0, 0.7))
    box((0.16, 0.04, 0.035), (gx + 0.625, gy + 0.36, 1.0), "Madera_Osc", rot=(0, 0, 0.7))

# ── La pila de las hierbas ──────────────────────────────────────────────────
class Heap:
    """Lo apilado hasta ahora, como círculos con su alto: lo nuevo se apoya en lo más alto que tenga
    debajo (así una capa nunca flota sobre las de abajo, que el juego muestra siempre antes)."""
    def __init__(self, floor): self.items = []; self.floor = floor
    def base(self, x, y, r):
        z = self.floor
        for (ix, iy, ir, top) in self.items:
            if math.hypot(x - ix, y - iy) < (r + ir) * 0.8: z = max(z, top)
        return z
    def put(self, circles, sink=0.03):
        z = max(self.base(x, y, r) for (x, y, r, h) in circles)
        if z > self.floor + 0.001: z -= sink
        for (x, y, r, h) in circles: self.items.append((x, y, r, z + h))
        return z

PILE_RX, PILE_RY, PILE_H = 0.4, 0.3, 0.12   # el canasto (medio largo, medio ancho y el alto del borde)

def pile_herbs():
    """Nueve atados acostados a lo largo del canasto, de a dos por hilera (los nudos al medio y las
    puntas hacia las asas): Capa_00 y Capa_01 llenan las dos hileras de afuera (uno de cada lado en
    cada capa), Capa_02 la del medio y Capa_03, 04 y 05, uno cada una, coronan el montón."""
    rnd = random.Random(131)
    wicker((0, 0, 0), PILE_RX, PILE_RY, PILE_H, n=16, handles=True)
    heap = Heap(0.025)
    s = 0.75
    # Acostado, el atado va a lo largo de −X desde el nudo (las puntas hacia −X): la huella en tres
    # círculos (nudo, cuerpo, puntas) con su alto
    foot = ((0.0, 0.0, 0.045, 0.08), (-0.17, 0.0, 0.07, 0.15), (-0.31, 0.0, 0.08, 0.17))
    def put(layer, kind, x, y, yaw):
        c, sn = math.cos(yaw), math.sin(yaw)
        circles = [(x + (dx * c - dy * sn) * s, y + (dx * sn + dy * c) * s, r * s, h * s) for (dx, dy, r, h) in foot]
        z = heap.put(circles, sink=0.045)
        roll = rnd.uniform(0, math.tau)   # cada atado, girado sobre su eje
        named(layer, lambda: placed(lambda: placed(lambda: herb_bundle(kind, rnd, L=0.4 * s, cord=False, detail="liviano"), (0, 0, 0), roll),
                                    (x, y, z + 0.12 * s), yaw, tilt=(0.0, math.pi / 2)))
    # (el nudo en x, y; yaw 0 = las puntas hacia −X, a la izquierda; π = hacia +X)
    L, R = 0.0, math.pi
    put("Capa_00", "verde", -0.03, -0.12, L + 0.05)
    put("Capa_00", "amarilla", 0.03, 0.12, R - 0.06)
    put("Capa_01", "lavanda", 0.03, -0.12, R + 0.05)
    put("Capa_01", "salvia", -0.03, 0.12, L - 0.07)
    put("Capa_02", "lavanda", -0.03, 0.0, L + 0.04)
    put("Capa_02", "seca", 0.03, 0.0, R - 0.04)
    put("Capa_03", "amarilla", -0.02, -0.06, L - 0.12)
    put("Capa_04", "verde", 0.02, 0.06, R + 0.1)
    put("Capa_05", "lavanda", 0.1, 0.0, L + 0.3)

# ── El jergón y la venda ────────────────────────────────────────────────────
JER_W, JER_L, JER_TOP = 0.8, 1.9, 0.13   # ancho (X), largo (Y) y alto de arriba del colchón de paja

def straw_pallet(rnd):
    """El colchón de paja: chato arriba, el borde que cae desparejo, con las caras del canto más
    oscuras; la base en z = 0."""
    n = 32
    ring = []
    for i in range(n):
        a = math.tau * i / n
        c, s = math.cos(a), math.sin(a)
        # un rectángulo de esquinas redondas (superelipse), desparejo
        rx = JER_W / 2 * math.copysign(abs(c) ** 0.4, c)
        ry = JER_L / 2 * math.copysign(abs(s) ** 0.4, s)
        k = rnd.uniform(0.97, 1.04)
        ring.append((rx * k, ry * k))
    top = [(x * 0.86, y * 0.93, JER_TOP + rnd.uniform(-0.004, 0.004)) for x, y in ring]
    mid = [(x, y, 0.06 + rnd.uniform(-0.01, 0.012)) for x, y in ring]
    bot = [(x * 1.02, y * 1.01, 0.0) for x, y in ring]
    verts = [(0, 0, JER_TOP)] + top + mid + bot + [(0, 0, 0)]
    T, Mi, B, C = 1, 1 + n, 1 + 2 * n, 1 + 3 * n
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append((0, T + i, T + j))
        faces.append((T + i, Mi + i, Mi + j, T + j))
        faces.append((Mi + i, B + i, B + j, Mi + j))
        faces.append((C, B + j, B + i))
    o = mesh_obj("jergon", verts, faces, "Paja")
    o.data.materials.append(M("Paja_Osc"))
    for p in o.data.polygons:
        if len(p.vertices) == 4 and any(Mi <= v < C for v in p.vertices) and all(v >= Mi for v in p.vertices): p.material_index = 1
    _fix_normals(o)
    # la paja suelta del borde y unas briznas encima
    for k in range(56):   # la paja suelta del borde: corta, apenas asoma
        i = (k * 7 + rnd.randrange(3)) % n
        x, y = ring[i]
        if x > 0.2 and -0.85 < y < -0.2: continue   # ahí va el cuenco
        a = math.atan2(y / JER_L, x / JER_W) + rnd.uniform(-0.7, 0.7)
        L = rnd.uniform(0.1, 0.17)
        box((L, 0.02, 0.012), (x * 0.96 + math.cos(a) * L * 0.2, y * 0.98 + math.sin(a) * L * 0.2, rnd.uniform(0.03, 0.09)), rnd.choice(("Paja", "Paja_Osc", "Paja_Lomo")),
            rot=(0, rnd.uniform(-0.3, 0.05), a))
    for k in range(26):   # las briznas de arriba, casi todas a lo largo
        box((rnd.uniform(0.12, 0.24), 0.02, 0.01), (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.85, 0.85), JER_TOP + 0.004), rnd.choice(("Paja_Osc", "Paja_Osc", "Paja_Lomo")),
            rot=(0, 0, math.pi / 2 + rnd.uniform(-0.6, 0.6)))

def blanket(y0, y1):
    """La manta de lana sobre la mitad de los pies: chata arriba, cae por los costados, con la vuelta
    doblada en el borde de arriba y dos rayas claras abajo."""
    z0 = JER_TOP + 0.003
    prof = [(-0.45, 0.05), (-0.42, z0 - 0.03), (-0.37, z0 + 0.012), (0.37, z0 + 0.012), (0.42, z0 - 0.03), (0.45, 0.05)]
    th = 0.02
    def prism(y_a, y_b, zoff, mat, sc=1.0):
        P = [(x * sc, z + zoff) for x, z in prof]
        ring_a = [(x, y_a, z) for x, z in P] + [(x, y_a, z - th) for x, z in P[::-1]]
        ring_b = [(x, y_b, z) for x, z in P] + [(x, y_b, z - th) for x, z in P[::-1]]
        m = len(ring_a)
        faces = [list(range(m))[::-1], list(range(m, 2 * m))] + [[i, (i + 1) % m, m + (i + 1) % m, m + i] for i in range(m)]
        o = mesh_obj("manta", ring_a + ring_b, faces, mat); _fix_normals(o)
    prism(y0, y1, 0.0, "Manta")
    prism(y0 - 0.015, y0 + 0.14, 0.02, "Manta_Raya", sc=1.02)          # la vuelta doblada, clara
    for yy in (y1 - 0.2, y1 - 0.12):                                      # las dos rayas de abajo
        prism(yy, yy + 0.035, 0.002, "Manta_Raya", sc=1.005)

def pallet():
    rnd = random.Random(141)
    straw_pallet(rnd)
    blanket(-0.02, JER_L / 2 - 0.05)
    # el cuenco de agua al lado de la cabecera (−Y de Blender = +Z de Godot) y dos piedritas
    bowl(0.6, -0.55, 0.0, 0.12, "Madera", fill="Agua")
    for (x, y, r) in ((0.58, -0.8, 0.035), (0.72, -0.36, 0.028)):
        o = bead(r, (0, 0, 0), "Piedra"); o.location = (x, y, r * 0.45); o.scale = (1.3, 1.0, 0.8)

def bandage():
    """La venda enrollada: un cilindro facetado a lo largo de Z de Blender (= Y de Godot), con dos
    vueltas marcadas (un poco sesgadas, cada una con su raya en el borde) y la punta suelta pegada."""
    R, L = 0.06, 0.2
    cyl(R - 0.005, L, (0, 0, 0), "Venda", verts=10)
    for (z, tilt) in ((-0.05, 0.1), (0.05, -0.09)):
        cyl(R - 0.001, 0.05, (0, 0, z), "Venda", verts=10, rot=(tilt, 0, 0))
        for dz in (-0.026, 0.026):
            cyl(R - 0.0005, 0.005, (0, 0, z + dz), "Venda_Linea", verts=10, rot=(tilt, 0, 0))
    box((0.034, 0.008, 0.075), (0.01, -R + 0.0035, 0.0), "Venda", rot=(0, 0.1, 0.0))   # la punta suelta, pegada

# ── Juntar, exportar ────────────────────────────────────────────────────────
PIECES = {"curandera": healer_hut, "armazon_curandera": healer_hut_frame, "pila_hierbas": pile_herbs,
          "jergon": pallet, "venda": bandage}
KEEP = ("Mesa", "Nivel_", "Capa_")   # lo que va en su propio nodo

def finalize(name):
    """Junta todo en una malla por nombre: la pieza, y aparte lo que el juego busca ("Mesa",
    "Nivel_hierbas_N", "Capa_NN"); en la pila, el resto se llama "Base". Los vacíos ("Huerta",
    "Cama_1", "Cama_2") quedan como están. Pone los orígenes de ORIGINS y exporta."""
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
        p = act()
        p.name = "Base" if (name.startswith("pila_") and key == name and len(groups) > 1) else key
        p.data.name = p.name
        bpy.ops.object.shade_flat()
        if key in ORIGINS:
            bpy.context.scene.cursor.location = ORIGINS[key]
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
        if p.name != key and not p.name == "Base": print("AVISO: el nodo", key, "quedó como", p.name)
    for o in bpy.context.scene.objects:
        if o.type == "EMPTY" and "." in o.name: print("AVISO: el vacío", o.name, "tiene sufijo")
    print("CURANDERA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True)

# ── Las fotos (desde el glb exportado) ──────────────────────────────────────
def stage():
    """La luz de las fotos de salmar_obras.py: el sol, el cielo y el pasto."""
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    g = act(); g.name = "_suelo"; gm = bpy.data.materials.new("P"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.15, 1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("S", "SUN"); sun.energy = 4.0; so = bpy.data.objects.new("S", sun); so.rotation_euler = (0.95, 0.15, -0.7); sc.collection.objects.link(so)
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.65, 0.75, 1)
    sc.render.engine = "BLENDER_EEVEE"

def load(name, folder=None, offset=(0, 0, 0)):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder or OUT, name + ".glb"))
    new = [o for o in set(bpy.context.scene.objects) - before]
    for o in new:
        if o.parent is None: o.location += Vector(offset)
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

def shoot(path, objs, view, lens=50, res=(1200, 900), ortho=False, margin=0.8, target=None):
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
    """Las medidas y los nodos, leídos del glb reimportado, en ejes de Godot (x, y arriba, z adelante)."""
    lo, hi = bbox(objs)
    print("  medidas (ancho X, fondo Z, alto Y): %.2f x %.2f x %.2f  ·  x %.2f…%.2f, z(Godot) %.2f…%.2f, alto %.2f…%.2f"
          % (hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, lo.x, hi.x, -hi.y, -lo.y, lo.z, hi.z))
    for o in sorted(objs, key=lambda o: o.name):
        p = o.matrix_world.translation
        dims = ""
        if o.type == "MESH":
            l2, h2 = bbox([o]); dims = "  caja %.2f x %.2f x %.2f  (x %.2f…%.2f, z %.2f…%.2f, alto %.2f…%.2f)" % (h2.x - l2.x, h2.y - l2.y, h2.z - l2.z, l2.x, h2.x, -h2.y, -l2.y, l2.z, h2.z)
        print("  nodo %-16s %-6s Godot (%.2f, %.2f, %.2f)%s" % (o.name, o.type, p.x, p.z, -p.y, dims))

def marker_mat(name, col):
    mk = bpy.data.materials.new(name); mk.use_nodes = True
    b = mk.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = 2.0
    return mk

def outline(cx, cy, w, d, z, mat, t=0.04):
    marks = []
    for (a, bb) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        p0 = Vector((cx + a[0] * w / 2, cy + a[1] * d / 2, z)); p1 = Vector((cx + bb[0] * w / 2, cy + bb[1] * d / 2, z))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2); m = act()
        m.scale = (max(abs(p1.x - p0.x), t), max(abs(p1.y - p0.y), t), 0.02); m.data.materials.append(mat); marks.append(m)
    return marks

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name); report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    lo, hi = bbox(meshes)
    if name in ("jergon", "venda"):   # los objetos: apoyados en el pasto
        if name == "venda":
            for o in objs:
                if o.parent is None: o.location.z += -lo.z + 0.01
            bpy.context.view_layer.update()
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.9, -1.0, 0.7), lens=60, res=(900, 900), margin=1.0)
        shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.15), lens=60, res=(900, 900), margin=1.0)
        shoot(os.path.join(SHOTS, name + "_lado.png"), meshes, (1.0, 0.0, 0.12), lens=60, res=(900, 900), margin=1.0)
        if name == "jergon":
            shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), lens=60, res=(900, 900), margin=1.0)
        return
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.32))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    if name.startswith("pila_"):   # una, tres y seis capas
        caps = sorted([o for o in objs if o.name.startswith("Capa_")], key=lambda o: o.name)
        for k in (1, 3):
            for j, o in enumerate(caps): o.hide_render = j >= k
            shoot(os.path.join(SHOTS, "%s_%dcapas.png" % (name, k)), meshes, (0.85, -1.15, 0.75))
        for o in caps: o.hide_render = False
        shoot(os.path.join(SHOTS, "%s_6capas.png" % name), meshes, (0.85, -1.15, 0.75))
    if name == "curandera":
        main = [o for o in objs if o.name == "curandera"][0]
        vs = [main.matrix_world @ v.co for v in main.data.vertices if (main.matrix_world @ v.co).z > 1.8 and abs((main.matrix_world @ v.co).x) < 3.0 and abs((main.matrix_world @ v.co).y) < 3.0]
        print("  techo (Godot, lo que está arriba de 1,8 m): x %.2f…%.2f, z %.2f…%.2f" % (min(v.x for v in vs), max(v.x for v in vs), -max(v.y for v in vs), -min(v.y for v in vs)))
        print("  puerta (Godot): x %.2f…%.2f en z %.2f; los atados del alero: z %.2f, de x %.2f a %.2f, hasta %.2f m del suelo"
              % (CUR_DOOR[0], CUR_DOOR[1], CUR_D / 2, -CUR_HERB_Y, CUR_HERBS[0][0], CUR_HERBS[-1][0], CUR_HERB_Z - 0.085 - 0.41 * 1.06))
        # La huerta en sus tres niveles (1, 1+2, 1+2+3)
        lv = {o.name: o for o in objs if o.name.startswith("Nivel_hierbas")}
        gx, gy, gw, gd = CUR_GARDEN
        huerta = [o for o in meshes if o.name.startswith("Nivel_hierbas")]
        for k in (1, 2, 3):
            for j in (1, 2, 3):
                o = lv.get("Nivel_hierbas_%d" % j)
                if o: o.hide_render = j > k
            shoot(os.path.join(SHOTS, "curandera_huerta_nivel%d.png" % k), huerta, (0.25, -1.0, 0.9), margin=1.45, target=(gx, gy, 0.3))
        for o in lv.values(): o.hide_render = False
        mesa = [o for o in objs if o.name == "Mesa"]
        shoot(os.path.join(SHOTS, "curandera_mesa.png"), mesa, (0.2, -1.0, 0.8), margin=1.5)
        # Los atados del alero, de cerca, con la cámara del juego
        shoot(os.path.join(SHOTS, "curandera_atados.png"), meshes, (0.0, -1.0, 1.0), lens=80, margin=0.5, target=(0.0, -2.4, 1.4))
        # Arriba, ortográfica, con el sólido (rojo), las pilas (azul), las camas (amarillo), la
        # huerta y la mesa (verde) marcados (solo en la foto)
        red, blue, yel, grn = marker_mat("R", (1, 0.05, 0.05)), marker_mat("A", (0.1, 0.3, 1.0)), marker_mat("Y", (1.0, 0.85, 0.05)), marker_mat("G", (0.1, 1.0, 0.2))
        marks = outline(SOLIDO_C[0], SOLIDO_C[1], SOLIDO[0], SOLIDO[1], 4.6, red)
        for (px, py, w, d) in PILAS.values(): marks += outline(px, py, w, d, 4.6, blue)
        for o in objs:
            if o.name.startswith("Cama_"):
                p = o.matrix_world.translation
                marks += outline(p.x, p.y, JER_W, JER_L, 4.6, yel)
                marks += outline(p.x + 0.6, p.y - 0.55, 0.24, 0.24, 4.6, yel, t=0.03)   # el cuenco
            if o.name in ("Huerta", "Mesa"):
                p = o.matrix_world.translation
                bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.12, depth=0.02, location=(p.x, p.y, 4.6)); m = act(); m.data.materials.append(grn); marks.append(m)
        st = CUR_STAND
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.18, depth=0.02, location=(st[0], st[1], 4.6)); m = act(); m.data.materials.append(grn); marks.append(m)
        shoot(os.path.join(SHOTS, "curandera_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1400, 1000), margin=1.08)
        for m in marks: bpy.data.objects.remove(m)
        # Adentro, cortado a 1,9 m (lo de arriba queda detrás de la cámara), con un jergón en cada cama
        sun = bpy.data.objects.get("S")
        if sun: sun.data.use_shadow = False
        props = os.path.join(OUT, "..", "..", "props") if os.path.basename(os.path.normpath(OUT)) == "salmar" else OUT
        extra = []
        if os.path.exists(os.path.join(props, "jergon.glb")):
            for o in objs:
                if o.name.startswith("Cama_"):
                    p = o.matrix_world.translation
                    extra += load("jergon", folder=props, offset=(p.x, p.y, 0.0))
        sc = bpy.context.scene
        cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co)
        cam.type = "ORTHO"; cam.ortho_scale = 5.2; cam.clip_start = 0.01
        co.location = (0.0, 0.0, 1.9); co.rotation_euler = (0, 0, 0); sc.camera = co
        sc.render.resolution_x, sc.render.resolution_y = 1100, 1000
        sc.render.filepath = os.path.join(SHOTS, "curandera_adentro.png"); bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(co)
        for o in extra: bpy.data.objects.remove(o)
        if sun: sun.data.use_shadow = True
        # Al lado de la choza, para comparar la escala y el estilo
        choza = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
        other = load("choza", folder=choza, offset=(-9.0, 0.0, 0.0))
        shoot(os.path.join(SHOTS, "curandera_y_choza.png"), meshes + [o for o in other if o.type == "MESH"], (0.55, -1.15, 0.6), res=(1600, 900), margin=0.95)

# Dónde van el rectángulo sólido y las pilas, en Blender (x, y); el reporte los pasa a Godot
SOLIDO = (CUR_W + 0.48, CUR_D + 0.48)   # los troncos de la choza, con las cabezas de las esquinas
SOLIDO_C = (0.0, 0.0)
PILAS = {"hierbas_1": (-2.5, -2.95, 1.0, 0.8), "hierbas_2": (3.05, 0.55, 1.0, 0.8)}

def render_extra():
    """La venda y el jergón con la pila, para ver los tamaños juntos."""
    reset(); stage()
    objs = []
    for (n, off) in (("jergon", (0, 0, 0)), ("venda", (1.0, -0.6, 0.06)), ("pila_hierbas", (-1.1, -0.3, 0.0))):
        folder = OUT
        if not os.path.exists(os.path.join(folder, n + ".glb")):
            for f in (os.path.join(OUT, "..", "..", "props"), os.path.join(OUT, "..", "buildings", "salmar"), os.path.join(OUT, "..", "props")):
                if os.path.exists(os.path.join(f, n + ".glb")): folder = f; break
        if os.path.exists(os.path.join(folder, n + ".glb")):
            objs += load(n, folder=folder, offset=off)
    if objs:
        shoot(os.path.join(SHOTS, "objetos.png"), [o for o in objs if o.type == "MESH"], (0.9, -1.0, 0.7), lens=50, res=(1200, 900))

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); ORIGINS.clear(); fn(); finalize(n)
    done.append(n)
if RENDER or RENDER_ONLY:
    for n in done: render_piece(n)
    if "jergon" in done or "venda" in done: render_extra()
    print("PILAS (Godot): " + ", ".join("%s (%.2f, 0, %.2f)" % (k, v[0], -v[1]) for k, v in PILAS.items()))
    print("SOLIDO (Godot): %.2f x %.2f, centro (%.2f, %.2f)" % (SOLIDO[0], SOLIDO[1], SOLIDO_C[0], -SOLIDO_C[1]))
    print("PARADA DE LA MESA (Godot): (%.2f, 0, %.2f)" % (CUR_STAND[0], -CUR_STAND[1]))
