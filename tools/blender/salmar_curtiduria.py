# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la curtiduría y el abrigo de piel (paso 12e; docs/referencias/fase12/caza_2_cuero_ropa.jpg,
#  paneles TANNERY, THE TANNER, CLOTHES y WINTER)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_curtiduria.py -- <carpeta_salida> [render] [pieza …]
#    … -- assets/buildings/salmar curtiduria armazon_curtiduria pila_abrigo
#  Con `render`, las fotos (del glb ya exportado) van a /tmp/salmar_curtiduria_render/.
#
#  - curtiduria:          el galpón abierto del panel TANNERY: cuatro postes de tronco y el techo de paja
#                         a dos aguas, una pared baja de troncos atrás (el viento), dos tinas redondas de
#                         curtiente bajo el techo, adelante a la izquierda dos piletas cuadradas de remojo
#                         hundidas en la tierra, a la derecha dos bastidores con pieles estiradas y en el
#                         medio el caballete de raspar con una piel encima ("Mesa": donde trabaja el
#                         curtidor, adelante del caballete), y los cueros enrollados contra la pared.
#  - armazon_curtiduria:  a medio hacer: los postes, las soleras y las cabriadas sin la paja, las tinas.
#  - pila_abrigo:         abrigos de piel doblados, con el cuello de pelo, apilados sobre dos tablitas
#                         (Capa_00 … 05).
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_curandera.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = "/tmp/salmar_curtiduria_render"
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Soga": (0.62, 0.52, 0.36),
    "Hierro": (0.25, 0.24, 0.24), "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Osc": (0.45, 0.31, 0.18),
    # la curtiduría (12e)
    "Piel": (0.86, 0.74, 0.58), "Piel_Osc": (0.72, 0.58, 0.42), "Piel_Borde": (0.55, 0.40, 0.27),
    "Cuero": (0.55, 0.32, 0.17), "Cuero_Osc": (0.38, 0.21, 0.11), "Cuero_Claro": (0.68, 0.44, 0.25),
    "Curtiente": (0.20, 0.13, 0.08), "Agua_Turbia": (0.30, 0.27, 0.20), "Barro": (0.25, 0.19, 0.14),
    "Pelaje": (0.62, 0.50, 0.36), "Pelaje_Claro": (0.80, 0.70, 0.54), "Pelaje_Osc": (0.40, 0.31, 0.22),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Curtiente": (0.25, 0.0), "Agua_Turbia": (0.3, 0.0)}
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


# ── La curtiduría ──────────────────────────────────────────────────────────
CT_W, CT_D = 4.6, 3.0     # el galpón (postes en las esquinas)
CT_POST_H = 2.15
CT_PITCH = 38
BEAM_Y = -2.35            # el caballete de raspar, adelante en el medio
STAND = (0.0, -3.05)      # donde se para el curtidor (adelante del caballete)
ORIGINS = {}

def hide_shape(cx, cy, cz, w, h, mat, rnd, rot=(0, 0, 0), name="piel"):
    """Una piel estirada: un polígono plano con el contorno de un cuero (patas y cuello), en el plano XZ
    local (de frente hacia −Y), rotada `rot`."""
    pts = []
    for (u, v) in ((-0.5, 0.42), (-0.38, 0.5), (-0.12, 0.44), (0.0, 0.52), (0.12, 0.44), (0.38, 0.5), (0.5, 0.42),
                   (0.42, 0.12), (0.5, -0.05), (0.44, -0.4), (0.3, -0.5), (0.1, -0.42), (-0.1, -0.42), (-0.3, -0.5),
                   (-0.44, -0.4), (-0.5, -0.05), (-0.42, 0.12)):
        pts.append((u * w + rnd.uniform(-0.02, 0.02), v * h + rnd.uniform(-0.02, 0.02)))
    verts = [(0.0, 0.0, 0.0)] + [(u, 0.0, v) for (u, v) in pts]
    n = len(pts)
    faces = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
    o = mesh_obj(name, verts, faces, mat)
    o.rotation_euler = rot
    o.location = (cx, cy, cz)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # la cara de atrás (que se vea de los dos lados)
    o2 = mesh_obj(name + "_b", verts, [(f[0], f[2], f[1]) for f in faces], mat)
    o2.rotation_euler = rot; o2.location = (cx, cy + 0.005, cz)
    bpy.ops.object.select_all(action="DESELECT"); o2.select_set(True); bpy.context.view_layer.objects.active = o2
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o

def drying_frame(x, y, yaw, rnd):
    """El bastidor: dos parantes, dos travesaños y la piel atada con sogas en las cuatro puntas."""
    c, s = math.cos(yaw), math.sin(yaw)
    def P(u, z, v=0.0): return (x + u * c - v * s, y + u * s + v * c, z)
    for u in (-0.62, 0.62):
        beam(P(u, 0.0, 0.08), P(u, 1.62, 0.0), 0.045, "Poste", 6)
        beam(P(u, 0.0, -0.28), P(u, 1.1, -0.02), 0.035, "Madera_Osc", 6)   # el puntal de atrás
    for z in (0.32, 1.5):
        beam(P(-0.68, z), P(0.68, z), 0.035, "Madera", 6)
    hide_shape(x, y, 0.92, 1.0, 1.0, "Piel", rnd, rot=(0, 0, yaw))
    for (u, z) in ((-0.5, 0.42), (0.5, 0.42), (-0.5, 1.4), (0.5, 1.4)):
        beam(P(u, z, -0.01), P(u + (0.1 if u > 0 else -0.1), z + (0.06 if z > 1 else -0.06), -0.01), 0.008, "Soga", 4)

def vat(x, y, r, h, rnd):
    """Una tina de duelas con aros de hierro y el curtiente oscuro adentro."""
    pts = [(r * 0.92, 0.0), (r, h * 0.5), (r * 0.95, h), (r * 0.88, h), (r * 0.9, h * 0.08)]
    o = lathe(pts, "Madera_Osc", sides=12, name="tina"); o.location = (x, y, 0.0)
    for z in (0.12, h - 0.12):
        bpy.ops.mesh.primitive_torus_add(major_radius=r * (0.99 if z > 0.2 else 0.95), minor_radius=0.018, major_segments=14, minor_segments=4, location=(x, y, z))
        t = act(); t.data.materials.append(M("Hierro"))
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=r * 0.88, depth=0.02, location=(x, y, h - 0.07))
    l = act(); l.data.materials.append(M("Curtiente"))

def soak_pit(x, y, w, d, rnd):
    """La batea de remojo: un cajón bajo de tablas sobre el suelo (hundida en la tierra quedaba bajo el pasto
    en una pendiente), con el agua turbia y una piel adentro."""
    H = 0.32
    box((w + 0.4, d + 0.4, 0.03), (x, y, 0.015), "Barro")
    for (sx, sy, lx, ly) in ((0, -1, w + 0.12, 0.08), (0, 1, w + 0.12, 0.08), (-1, 0, 0.08, d), (1, 0, 0.08, d)):
        box((lx, ly, H), (x + sx * w / 2, y + sy * d / 2, H / 2), "Tabla_Osc")
    for (sx, sy) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):   # las estacas de las esquinas
        box((0.09, 0.09, H + 0.08), (x + sx * w / 2, y + sy * d / 2, (H + 0.08) / 2), "Poste")
    box((w - 0.04, d - 0.04, 0.02), (x, y, H - 0.06), "Agua_Turbia")
    hide_shape(x + w * 0.15, y - d * 0.1, H - 0.04, w * 0.55, d * 0.6, "Piel_Osc", rnd, rot=(math.radians(-90), 0, 0.4), name="piel_remojo")   # una piel en remojo

def scraping_beam(rnd):
    """El caballete de raspar: un tronco inclinado sobre dos patas, con una piel encima colgando."""
    y = BEAM_Y
    beam((-0.75, y, 0.25), (0.6, y, 0.95), 0.1, "Corteza", 8)
    beam((0.45, y - 0.22, 0.0), (0.45, y, 0.95), 0.05, "Poste", 6)
    beam((0.45, y + 0.22, 0.0), (0.45, y, 0.95), 0.05, "Poste", 6)
    beam((-0.8, y, 0.0), (-0.75, y, 0.3), 0.08, "Poste", 6)
    hide_shape(0.05, y, 0.62, 0.95, 0.8, "Piel", rnd, rot=(math.radians(-70), 0, 0), name="piel_raspar")
    # el raspador de hierro apoyado arriba
    beam((0.25, y - 0.06, 0.82), (0.55, y - 0.06, 0.92), 0.012, "Hierro", 5)
    for sx in (0.22, 0.58):
        beam((sx, y - 0.06, 0.8 + (sx - 0.22) * 0.33), (sx, y - 0.06, 0.93 + (sx - 0.22) * 0.33), 0.018, "Madera_Osc", 5)

def rolled_leathers(x, y, rnd):
    for k, (dx, dz) in enumerate(((0, 0.11), (0.23, 0.11), (0.46, 0.11), (0.12, 0.31), (0.35, 0.31), (0.23, 0.5))):
        mat = ("Cuero", "Cuero_Osc", "Cuero_Claro")[k % 3]
        beam((x + dx, y - 0.4, dz), (x + dx, y + 0.4, dz), 0.11, mat, 8)
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.06, depth=0.02, location=(x + dx, y - 0.41, dz), rotation=(math.pi / 2, 0, 0))
        e = act(); e.data.materials.append(M("Cuero_Osc"))   # la espiral del rollo

def shed(rnd, roof=True):
    W, D = CT_W, CT_D
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            beam((x, y, 0.0), (x, y, CT_POST_H), 0.12, "Corteza", 8)
            box((0.42, 0.42, 0.14), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
    for y in (-D / 2, D / 2):   # las soleras de arriba
        log_x(-W / 2 - 0.25, W / 2 + 0.25, y, CT_POST_H, 0.11, rnd)
    for x in (-W / 2, 0.0, W / 2):   # los tirantes
        log_y(-D / 2 - 0.2, D / 2 + 0.2, x, CT_POST_H + 0.18, 0.09, rnd)
    for k in range(3):   # la pared baja de atrás (el viento)
        log_x(-W / 2, W / 2, D / 2 + 0.02, 0.12 + k * 0.22, 0.11, rnd)
    if roof:   # la cumbrera a lo largo del frente, como en la referencia (el alero sobre lo de adelante)
        top = CT_POST_H + 0.25
        ridge, eave = turned(thatch_gable, D, W, top, CT_PITCH, rnd, rows=5, eave_out=0.5, over=0.5)
        rise = ridge - top
        for x in (-W / 2 - 0.1, W / 2 + 0.1):   # los hastiales abiertos: la cabriada a la vista
            beam((x, -D / 2 - 0.3, top), (x, 0.0, ridge - 0.12), 0.06, "Madera_Osc", 6)
            beam((x, D / 2 + 0.3, top), (x, 0.0, ridge - 0.12), 0.06, "Madera_Osc", 6)
    else:
        top = CT_POST_H + 0.25
        rise = (CT_D / 2) * math.tan(math.radians(CT_PITCH))
        for x in (-W / 2, 0.0, W / 2):   # las cabriadas sin la paja
            beam((x, -D / 2 - 0.2, top), (x, 0.0, top + rise), 0.06, "Madera", 6)
            beam((x, D / 2 + 0.2, top), (x, 0.0, top + rise), 0.06, "Madera", 6)
        beam((-W / 2 - 0.2, 0.0, top + rise), (W / 2 + 0.2, 0.0, top + rise), 0.07, "Madera", 6)

def trodden(rnd):
    """La tierra pisada: una mancha irregular (no un cuadrado)."""
    n = 18
    ring = []
    for i in range(n):
        a = i * math.tau / n
        rr = 1.0 + rnd.uniform(-0.1, 0.1)
        ring.append((math.cos(a) * 3.7 * rr, -0.9 + math.sin(a) * 3.3 * rr, 0.008 + rnd.uniform(0, 0.006)))
    mesh_obj("tierra", [(0.0, -0.9, 0.012)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], "Tierra_Osc")

def tannery():
    rnd = random.Random(77)
    trodden(rnd)
    shed(rnd)
    vat(-1.2, 0.55, 0.52, 0.78, rnd)
    vat(0.15, 0.7, 0.48, 0.72, rnd)
    rolled_leathers(1.45, 0.75, rnd)
    soak_pit(-1.9, -2.55, 0.95, 0.85, rnd)
    soak_pit(-1.9, -3.75, 0.95, 0.85, rnd)
    drying_frame(1.85, -2.45, 0.25, rnd)
    drying_frame(2.95, -1.55, 0.9, rnd)
    scraping_beam(rnd)
    for k in range(3):   # unos baldes junto a las piletas
        bx, by = -0.95 + k * 0.05, -3.35 - k * 0.32
        pts = [(0.14, 0.0), (0.17, 0.3), (0.15, 0.3), (0.12, 0.02)]
        o = lathe(pts, "Madera_Osc", sides=9, name="balde"); o.location = (bx, by, 0.0)
    empty("Mesa", (0.0, BEAM_Y, 0.0))
    empty("Toca", (STAND[0], STAND[1], 0.0))

def tannery_frame():
    rnd = random.Random(77)
    trodden(rnd)
    shed(rnd, roof=False)
    vat(-1.2, 0.55, 0.52, 0.78, rnd)
    soak_pit(-1.9, -2.55, 0.95, 0.85, rnd)

# ── La pila de abrigos ─────────────────────────────────────────────────────
def folded_coat(x, y, z, yaw, rnd, mat, side=-1.0):
    """Un abrigo de piel doblado: el cuerpo de cuero y, adelante, el cuello de pelo hecho de mechones
    chatos encimados (mullido, no un rollo), con la manga doblada encima."""
    c, s = math.cos(yaw), math.sin(yaw)
    def P(u, v, h): return (x + u * c - v * s, y + u * s + v * c, z + h)
    box((0.56, 0.4, 0.055), P(0, 0.02, 0), mat, rot=(0, 0, yaw))
    for k in range(5):   # el cuello: mechones chatos, un poco más altos que el cuero, de un lado
        u = -0.22 + k * 0.11 + rnd.uniform(-0.015, 0.015)
        box((0.12, 0.09, 0.045), P(u, side * 0.17, 0.02 + rnd.uniform(0.0, 0.012)), ("Pelaje", "Pelaje_Claro", "Pelaje_Osc")[k % 3],
            rot=(rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), yaw + rnd.uniform(-0.4, 0.4)))
    box((0.14, 0.26, 0.04), P(0.13, 0.05, 0.045), mat, rot=(0, 0, yaw + 0.25))   # la manga doblada
    box((0.13, 0.06, 0.045), P(0.1, -0.08, 0.05), "Pelaje", rot=(0, 0, yaw + 0.25))  # su puño de pelo

def pile_coats():
    rnd = random.Random(19)
    for sx in (-0.2, 0.2):
        box((0.1, 0.7, 0.06), (sx, 0.0, 0.03), "Tabla_Osc")
    for k in range(6):
        named("Capa_%02d" % k, lambda k=k: folded_coat(rnd.uniform(-0.04, 0.04), rnd.uniform(-0.04, 0.04), 0.12 + k * 0.1, rnd.uniform(-0.25, 0.25), rnd, ("Cuero", "Cuero_Osc", "Cuero_Claro")[k % 3], -1.0 if k % 2 == 0 else 1.0))

PIECES = {"curtiduria": tannery, "armazon_curtiduria": tannery_frame, "pila_abrigo": pile_coats}
KEEP = ("Capa_",)

def finalize(name):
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
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("CURTIDURIA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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


def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name); report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.32))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)
    if name == "curtiduria":
        choza = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
        if os.path.exists(os.path.join(choza, "choza.glb")):
            other = load("choza", folder=choza, offset=(-8.5, 1.0, 0.0))
            shoot(os.path.join(SHOTS, "curtiduria_y_choza.png"), meshes + [o for o in other if o.type == "MESH"], (0.55, -1.15, 0.6), res=(1600, 900), margin=0.95)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    reset(); ORIGINS.clear(); fn(); finalize(n); done.append(n)
if RENDER:
    for n in done: render_piece(n)
    print("MESA (Godot): (%.2f, 0, %.2f) · PARADA: (%.2f, 0, %.2f)" % (0.0, -BEAM_Y, STAND[0], -STAND[1]))
