# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · los talleres de la aldea, primera tanda (docs/ALDEANOS.md 5.23; referencia del usuario:
#  docs/referencias/fase14/talleres_y_casa.jpg, fila FOOD AND CLOTH; estilo de fase12/caza_2_cuero_ropa.jpg
#  y fase9/obras_9.2.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_talleres_a.py -- <carpeta_salida> [render|solo_fotos] [juntos] [pieza …]
#    … -- assets/buildings/salmar                       (todo)
#    … -- assets/buildings/salmar render zapatero armazon_zapatero pila_zapatos
#  Con `render`, las fotos (del glb ya exportado) van a $SALMAR_FOTOS o, si no está, a
#  /tmp/salmar_talleres_a_render/ (nunca a la carpeta de salida); con `solo_fotos`, solo las fotos de
#  los glb que ya están; con `juntos`, además los cinco al lado de la choza. Por pieza: _34 (de adelante
#  a la derecha), _ref (de adelante a la izquierda, como la referencia), _frente, _juego (la cámara del
#  juego sin girar, a 45°) y _arriba (el sólido, su margen, la Mesa, la pila y su punto de uso marcados).
#
#  La referencia se ve de adelante a la izquierda: el frente (−Y de Blender = +Z de Godot) es el lado largo
#  con el puesto de trabajo; las casitas tienen la puerta en el hastial izquierdo (−X).
#  - molino:      la choza de troncos abierta adelante (panel MILL), la cumbrera a lo largo del frente y los
#                 hastiales de tablas; la piedra de moler grande asomando del vano (la losa ochavada, las
#                 dos ruedas y el palo parado en el ojo, metido arriba en una viga, con la palanca hacia
#                 adelante a la derecha), el grano y la harina derramados y los sacos afuera a la izquierda.
#  - panaderia:   la casa de troncos con los hastiales de entramado y relleno claro, la puerta en el de la
#                 izquierda; el estante con panes largos en la pared de adelante y la mesa de amasar con la
#                 masa y los bollos; el horno de barro rosado adosado a la derecha sobre su base de piedra
#                 (el nicho de la leña, la boca al frente con las brasas y el hollín, la chimenea corta); la
#                 leña apilada a los dos lados.
#  - tejedor:     el galpón de un agua (alto adelante) sobre postes, la pared de troncos atrás y medias
#                 paredes a los costados; el telar de bastidor con la urdimbre parada y la tela de lino a
#                 medio tejer; las madejas de lino colgadas de la viga de adelante; el canasto de estopa y
#                 el taburete con el huso.
#  - sastre:      la casita de revoque crema (zócalo de piedra, postes en las esquinas, entramado en los
#                 hastiales, techo de paja), la ventana adelante; la mesa de cortar con la tela que cae por
#                 el borde, la tijera, la vara y un rollo; el maniquí con la túnica blanca; el banco con ropa
#                 doblada y el costurero; los rollos de tela contra la pared.
#  - zapatero:    la casita de revoque chica: el cuero colgado y el par de zapatos colgados en la pared, a
#                 los lados de la ventana; el banco de trabajo (la horma con un zapato a medio hacer, el
#                 martillo, la lezna, recortes, un par terminado), el tronco con el pie de hierro y los
#                 cueros enrollados contra el costado.
#  - armazon_<x>: cada uno a medio hacer con el mismo contorno (las mismas constantes): postes, soleras y
#                 cabriadas sin la paja, las primeras hiladas o el zócalo, pocas piezas de adentro (la rueda
#                 de abajo, la base del horno), la escalera y el material esperando.
#  - pila_harina (bolsas de harina en una tarima), pila_pan (hogazas en un canasto), pila_tela (rollos de
#                 lino), pila_ropa (túnicas dobladas), pila_zapatos (pares en un estante): seis capas que se
#                 suman (Capa_00 … Capa_05, como pila_abrigo) sobre su "Base".
#  En cada taller, "Mesa" (vacío, al ras del suelo): donde se para el que trabaja, adelante del puesto,
#  mirando al puesto (hacia −Z de Godot). INFO tiene, por taller, el radio, el sólido y su centro, el
#  puesto, la Mesa y la pila sugerida; al final se imprimen en ejes de Godot ("GODOT …").
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_curtiduria.py y salmar_curandera.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
TOGETHER = "juntos" in argv
SHOTS = os.environ.get("SALMAR_FOTOS", "/tmp/salmar_talleres_a_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py, salmar_curtiduria.py y salmar_curandera.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24), "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Mimbre": (0.68, 0.53, 0.32), "Mimbre_Osc": (0.46, 0.34, 0.19),
    "Cuero": (0.55, 0.32, 0.17), "Cuero_Osc": (0.38, 0.21, 0.11), "Cuero_Claro": (0.68, 0.44, 0.25), "Piel": (0.86, 0.74, 0.58),
    "Lino": (0.90, 0.86, 0.76), "Lino_Sombra": (0.78, 0.73, 0.62),
    # el molino y la panadería
    "Arpillera": (0.70, 0.58, 0.40), "Arpillera_Osc": (0.58, 0.46, 0.30), "Grano": (0.86, 0.68, 0.34),
    "Harina": (0.97, 0.96, 0.92), "Saco_Harina": (0.86, 0.80, 0.66), "Saco_Harina_Osc": (0.78, 0.71, 0.56),
    "Piedra_Molino": (0.68, 0.66, 0.62), "Piedra_Molino_Osc": (0.54, 0.52, 0.49),
    "Barro_Horno": (0.87, 0.65, 0.53), "Barro_Horno_Osc": (0.74, 0.52, 0.41), "Hollin": (0.20, 0.15, 0.13),
    "Piedra_Clara": (0.80, 0.76, 0.68), "Piedra_Azul": (0.60, 0.62, 0.66),
    "Revoque": (0.91, 0.79, 0.59), "Revoque_Claro": (0.93, 0.86, 0.72),
    "Brasa": (0.98, 0.52, 0.14), "Brasa_Osc": (0.74, 0.24, 0.07),
    "Masa": (0.94, 0.87, 0.71), "Pan": (0.77, 0.50, 0.24), "Pan_Osc": (0.60, 0.36, 0.16), "Pan_Corte": (0.91, 0.77, 0.53),
    # el tejedor y el sastre
    "Lino_Crudo": (0.80, 0.74, 0.60), "Hilo": (0.86, 0.80, 0.64), "Estopa": (0.86, 0.73, 0.44), "Estopa_Osc": (0.74, 0.60, 0.34), "Pesa": (0.60, 0.43, 0.30),
    "Tela_Ocre": (0.74, 0.56, 0.30), "Tela_Marron": (0.55, 0.36, 0.22), "Tela_Verde": (0.48, 0.54, 0.34),
    # el zapatero
    "Horma": (0.80, 0.65, 0.44),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5)}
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
    """Una bolita barata y facetada (un octaedro, 8 triángulos); `sz` la aplasta en Z."""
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
    adentro hasta el fondo de adentro (los de radio 0 cierran con un abanico)."""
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

def prism(outline, y0, y1, mat, name="prisma"):
    """Un prisma a lo largo de Y: `outline` es el contorno [(x, z)] (convexo o casi), de `y0` a `y1`."""
    n = len(outline)
    verts = [(x, y0, z) for (x, z) in outline] + [(x, y1, z) for (x, z) in outline]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj(name, verts, faces, mat); _fix_normals(o)
    return o

def flat(outline, y, mat, name="plano"):
    """Un polígono plano en el plano XZ a la altura `y`, de frente hacia −Y (un abanico desde el
    centro: sirve para contornos con una panza, como el arco de una boca)."""
    cx = sum(p[0] for p in outline) / len(outline); cz = sum(p[1] for p in outline) / len(outline)
    verts = [(cx, y, cz)] + [(x, y, z) for (x, z) in outline]
    n = len(outline)
    faces = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]   # el contorno, antihorario visto de frente
    o = mesh_obj(name, verts, faces, mat)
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

def log_walls(W, D, courses, r, rnd, front_gap=None, over=0.24, left_gap=None):
    """Paredes de troncos apilados que se cruzan en las esquinas; `front_gap(k)` → (x0, x1) del
    hueco del frente en la hilada k, `left_gap(k)` → (y0, y1) del hueco de la pared izquierda (−X).
    Devuelve el alto de arriba de la pared."""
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
            gap = left_gap(k) if (x < 0 and left_gap) else None
            if gap:
                log_y(-D / 2 - over, gap[0], x, zs, r, rnd)
                log_y(gap[1], D / 2 + over, x, zs, r, rnd)
            else:
                log_y(-D / 2 - over, D / 2 + over, x, zs, r, rnd)
    return r + (courses - 1) * step + r + step * 0.5

def log_walls_open(W, D, courses, r, rnd, over=0.24, front_end=None):
    """Tres paredes de troncos (atrás y los costados), el frente abierto: los troncos de los costados
    llegan hasta `front_end` (por defecto, el poste de la esquina de adelante). Devuelve el alto de
    arriba de la pared."""
    step = 2 * r - 0.02
    y_front = -D / 2 if front_end is None else front_end
    for k in range(courses):
        z = r + k * step
        log_x(-W / 2 - over, W / 2 + over, D / 2, z, r, rnd)
        for x in (-W / 2, W / 2):
            log_y(y_front, D / 2 + over, x, z + step * 0.5, r, rnd)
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

def log_gables_y(W, D, z0, r, rnd, pitch_deg=40, inset=0.25, sides=(1,)):
    """El hastial de troncos de atrás (+Y; `sides` (−1,) el de adelante), para una casa con la cumbrera
    de adelante hacia atrás: hiladas que se acortan desde `z0` (el centro de la primera)."""
    pitch = math.radians(pitch_deg); step = 2 * r - 0.02; j = 0
    while True:
        h = j * step
        half = W / 2 - (h + r * 1.6) / math.tan(pitch)
        if half < inset: break
        for s in sides: log_x(-half, half, s * D / 2, z0 + h, r, rnd)
        j += 1

def thatch_gable(W, D, top, pitch_deg, rnd, rows=6, eave_out=0.5, over=0.45):
    """El techo de paja a dos aguas: hileras escalonadas como tejas, cada una con su fleco más oscuro
    abajo, el borde del alero desparejo y la cumbrera (a lo largo de Y). Devuelve el alto de la
    cumbrera y el del alero."""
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

# ── Piezas comunes de las chozas ────────────────────────────────────────────
def corner_stones(W, D, rnd, s=0.42):
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((s, s, 0.15), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))

def door(x0, x1, y, h, step_stone=True):
    """La puerta de tablas en el hueco (x0…x1) de la pared de adelante (en `y`, el eje de los troncos):
    tres tablas, dos travesaños, la argolla, el dintel y el escalón de piedra."""
    w = (x1 - x0) / 3
    for i in range(3):
        box((w - 0.01, 0.06, h), (x0 + w * (i + 0.5), y + 0.04, h / 2), "Puerta" if i != 1 else "Madera_Osc")
    for z in (0.3, h - 0.32): box((x1 - x0 - 0.06, 0.04, 0.09), ((x0 + x1) / 2, y - 0.01, z), "Madera_Osc")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.045, minor_radius=0.011, major_segments=8, minor_segments=4, location=(x1 - 0.15, y - 0.04, h * 0.5), rotation=(math.pi / 2, 0, 0))
    act().data.materials.append(M("Hierro"))
    box((x1 - x0 + 0.26, 0.24, 0.16), ((x0 + x1) / 2, y, h + 0.06), "Madera_Osc")
    if step_stone: box((x1 - x0 + 0.1, 0.45, 0.1), ((x0 + x1) / 2, y - 0.36, 0.05), "Piedra_Osc", rot=(0, 0, 0.05))

def window(x0, x1, z0, z1, y, rnd, shutters=True):
    """Una ventanita en la pared de adelante (y: la cara de afuera de los troncos): el marco, el hueco
    oscuro y los dos postigos abiertos."""
    w, h = x1 - x0, z1 - z0
    box((w, 0.05, h), ((x0 + x1) / 2, y + 0.02, (z0 + z1) / 2), "Hueco")
    for (cx, cz, sx, sz) in (((x0 + x1) / 2, z0 - 0.03, w + 0.16, 0.07), ((x0 + x1) / 2, z1 + 0.03, w + 0.16, 0.07), (x0 - 0.04, (z0 + z1) / 2, 0.07, h), (x1 + 0.04, (z0 + z1) / 2, 0.07, h)):
        box((sx, 0.07, sz), (cx, y - 0.01, cz), "Madera_Osc")
    if shutters:
        for (sx, ang) in ((x0 - 0.08, 0.35), (x1 + 0.08, -0.35)):
            def sh(sx=sx, ang=ang):
                for i in range(2):
                    box((w / 4 - 0.01, 0.035, h), ((-1 if ang > 0 else 1) * (w / 8 + i * w / 4), 0, 0), "Puerta" if i else "Tabla_Osc")
                box((w / 2, 0.03, 0.05), ((-1 if ang > 0 else 1) * w / 4, -0.025, h * 0.3), "Madera_Osc")
            placed(sh, (sx, y - 0.04, (z0 + z1) / 2), ang)

def trodden(rnd, cx, cy, rx, ry, n=18):
    """La tierra pisada: una mancha irregular (no un cuadrado)."""
    ring = []
    for i in range(n):
        a = i * math.tau / n
        rr = 1.0 + rnd.uniform(-0.1, 0.1)
        ring.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr, 0.008 + rnd.uniform(0, 0.006)))
    mesh_obj("tierra", [(cx, cy, 0.012)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], "Tierra_Osc")

def table(tx, ty, th, tl, tw, rnd, legs=0.08, mats=("Tabla", "Tabla_Media", "Tabla")):
    """La mesa de tablas: el tablero de tres tablas, las patas y los travesaños (como en salmar_curandera.py)."""
    for k, (dy, mat) in enumerate(((-tw / 3, mats[0]), (0.0, mats[1]), (tw / 3, mats[2]))):
        box((tl + 0.02 * (k % 2), tw / 3 - 0.012, 0.06), (tx, ty + dy, th - 0.03), mat, rot=(0, 0, rnd.uniform(-0.01, 0.01)))
    for dx in (-tl / 2 + 0.09, tl / 2 - 0.09):
        for dy in (-tw / 2 + 0.07, tw / 2 - 0.07):
            box((legs, legs, th - 0.06), (tx + dx, ty + dy, (th - 0.06) / 2), "Madera_Osc", rot=(0, rnd.uniform(-0.03, 0.03), 0))
        box((0.06, tw - 0.1, 0.06), (tx + dx, ty, 0.2), "Madera_Osc")
    box((tl - 0.16, 0.05, 0.06), (tx, ty, 0.2), "Madera_Osc")

def stool(x, y, h=0.45, r=0.17, rnd=None):
    """Un taburete de tres patas con el asiento redondo."""
    cyl(r, 0.05, (x, y, h - 0.025), "Tabla", verts=9)
    for k in range(3):
        a = k * math.tau / 3 + 0.4
        beam((x + math.cos(a) * r * 1.15, y + math.sin(a) * r * 1.15, 0.0), (x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, h - 0.04), 0.022, "Madera_Osc", 5)

def bench(x0, x1, y, h=0.45, d=0.3, rnd=None):
    """Un banco largo de una tabla gruesa sobre dos pares de patas (a lo largo de X)."""
    box((x1 - x0, d, 0.06), ((x0 + x1) / 2, y, h - 0.03), "Tabla")
    for x in (x0 + 0.12, x1 - 0.12):
        for dy in (-d * 0.32, d * 0.32):
            beam((x, y + dy * 1.25, 0.0), (x, y + dy, h - 0.05), 0.026, "Madera_Osc", 5)

def wicker(loc, rx, ry, h, n=14, handles=False):
    """Un canasto de mimbre: varas paradas en dos tonos, el fondo, dos aros y el borde (ovalado si
    `rx` ≠ `ry`); con `handles`, las dos asas en las puntas de X (de salmar_curandera.py)."""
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

def log_round(x, y, r, h, rnd):
    """Un tronco cortado parado (un tocón para trabajar encima): corteza y la cara de arriba clara."""
    cyl(r, h - 0.02, (x, y, (h - 0.02) / 2), "Corteza" if rnd.random() < 0.6 else "Corteza_Osc", verts=9)
    cyl(r * 0.92, 0.02, (x, y, h - 0.01), "Tronco_Corte", verts=9)

def split_log(a, b, r, rnd):
    """Una astilla de leña: un tronco partido en tres (corteza) con las puntas claras."""
    o = beam(a, b, r, "Corteza" if rnd.random() < 0.55 else "Corteza_Osc", 3)
    d = (Vector(b) - Vector(a)).normalized()
    for p, s in ((Vector(a), -1), (Vector(b), 1)):
        beam(p + d * s * 0.004, p + d * s * 0.016, r * 0.86, "Tronco_Corte", 3).rotation_quaternion = o.rotation_quaternion

def hide_shape(cx, cy, cz, w, h, mat, rnd, rot=(0, 0, 0), name="piel"):
    """Un cuero estirado: un polígono plano con el contorno de una piel (patas y cuello), en el plano XZ
    local (de frente hacia −Y), rotado `rot`, con su cara de atrás (de salmar_curtiduria.py)."""
    pts = []
    for (u, v) in ((-0.5, 0.42), (-0.38, 0.5), (-0.12, 0.44), (0.0, 0.52), (0.12, 0.44), (0.38, 0.5), (0.5, 0.42),
                   (0.42, 0.12), (0.5, -0.05), (0.44, -0.4), (0.3, -0.5), (0.1, -0.42), (-0.1, -0.42), (-0.3, -0.5),
                   (-0.44, -0.4), (-0.5, -0.05), (-0.42, 0.12)):
        pts.append((u * w + rnd.uniform(-0.02, 0.02), v * h + rnd.uniform(-0.02, 0.02)))
    verts = [(0.0, 0.0, 0.0)] + [(u, 0.0, v) for (u, v) in pts]
    n = len(pts)
    faces = [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)]
    for fs, dy in ((faces, 0.0), ([(f[0], f[2], f[1]) for f in faces], 0.006)):
        o = mesh_obj(name, verts, fs, mat)
        o.rotation_euler = rot; o.location = (cx, cy + dy, cz)
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# ═══════════════════════════════════════════════════════════════════════════
#  Piezas de las casas: la casita de revoque, los hastiales, el techo de un agua
# ═══════════════════════════════════════════════════════════════════════════
REV_T = 0.2     # el grueso de las paredes de revoque
REV_P = 0.42    # el alto del zócalo de piedra

def arch_outline(w, h, n=7, x0=0.0, z0=0.0):
    """El contorno de un arco de medio punto, [(x, z)] antihorario visto de frente: los costados rectos
    y el semicírculo arriba (ancho `w`, alto `h`)."""
    r = w / 2; zc = h - r
    pts = [(x0 - r, z0), (x0 + r, z0), (x0 + r, z0 + zc)]
    for i in range(1, n):
        a = math.pi * i / n
        pts.append((x0 + r * math.cos(a), z0 + zc + r * math.sin(a)))
    pts.append((x0 - r, z0 + zc))
    return pts

def flat_h(outline, z, mat, name="plano"):
    """Un polígono plano horizontal a la altura `z`, de cara arriba (`outline` [(x, y)] antihorario
    visto de arriba)."""
    cx = sum(p[0] for p in outline) / len(outline); cy = sum(p[1] for p in outline) / len(outline)
    n = len(outline)
    return mesh_obj(name, [(cx, cy, z)] + [(x, y, z) for (x, y) in outline], [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def bar(a, b, w, h, mat):
    """Una tabla o viga escuadrada de `a` a `b` (de ancho `w` y alto `h` de canto); su ancho queda
    horizontal."""
    a = Vector(a); b = Vector(b); d = b - a
    o = box((w, d.length, h), tuple((a + b) / 2), mat)
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Y", "Z")
    return o

def stone_course(x0, x1, y0, y1, z0, z1, rnd, faces=("-y",)):
    """El zócalo: un cajón de piedra (Piedra_Osc) con las piedras de la cara de afuera (`faces`: '-y',
    '+y', '-x', '+x') en dos hiladas trabadas, que asoman un poco."""
    box((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), "Piedra_Osc")
    for f in faces:
        along_x = f in ("-y", "+y")
        a0, a1 = (x0, x1) if along_x else (y0, y1)
        fixed = {"-y": y0, "+y": y1, "-x": x0, "+x": x1}[f]
        out = -1 if f[0] == "-" else 1
        h = (z1 - z0) / 2
        for row in range(2):
            a = a0 - (0.0 if row % 2 == 0 else 0.14)
            while a < a1 - 0.04:
                b = min(a + rnd.uniform(0.24, 0.4), a1)
                lo = max(a, a0)
                if b - lo > 0.1:
                    c = (lo + b) / 2; l = b - lo - 0.035
                    zc = z0 + h * (row + 0.5) + rnd.uniform(-0.01, 0.01)
                    mat = rnd.choice(("Piedra", "Piedra", "Piedra_Azul", "Piedra_Clara"))
                    dz = h - 0.035 + rnd.uniform(-0.02, 0.01)
                    if along_x: box((l, 0.07, dz), (c, fixed + out * 0.012, zc), mat, rot=(0, rnd.uniform(-0.04, 0.04), 0))
                    else: box((0.07, l, dz), (fixed + out * 0.012, c, zc), mat, rot=(rnd.uniform(-0.04, 0.04), 0, 0))
                a = b

def gable_tri_x(x, half, zb, pitch_deg, mat, T=0.2):
    """El triángulo de un hastial a los costados (en el plano YZ, centrado en `x`, de grueso T): base
    2·half a la altura zb y la punta en el medio."""
    apex = zb + half * math.tan(math.radians(pitch_deg))
    verts = []
    for xx in (x - T / 2, x + T / 2):
        verts += [(xx, -half, zb), (xx, half, zb), (xx, 0.0, apex)]
    faces = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
    o = mesh_obj("hastial", verts, faces, mat); _fix_normals(o)
    return apex

def timber_gable_x(x, half, zb, pitch_deg, face, T=0.2, fill="Revoque_Claro"):
    """El hastial de entramado (panel BAKERY y TAILOR): el relleno de revoque claro y, en la cara de
    afuera (`face` = ±1 en X), la viga de abajo, el pendolón del medio, dos riostras y las tablas del
    borde bajo la paja."""
    apex = gable_tri_x(x, half, zb, pitch_deg, fill, T)
    xf = x + face * (T / 2 + 0.025)
    rise = apex - zb
    bar((xf, -half - 0.05, zb + 0.06), (xf, half + 0.05, zb + 0.06), 0.06, 0.13, "Madera_Osc")
    box((0.06, 0.13, apex - zb - 0.2), (xf, 0.0, (zb + apex) / 2), "Madera_Osc")
    for s in (-1, 1):
        bar((xf, s * half * 0.72, zb + 0.12), (xf, s * 0.06, zb + rise * 0.6), 0.055, 0.1, "Madera_Osc")
        bar((xf, s * (half + 0.02), zb + 0.02), (xf, 0.0, apex + 0.02), 0.06, 0.13, "Madera_Osc")
    return apex

def plank_gable_x(x, half, zb, pitch_deg, rnd, T=0.06):
    """El hastial de tablas paradas (panel MILL): tablas de ancho desparejo hasta debajo de la paja."""
    t = math.tan(math.radians(pitch_deg))
    n = max(4, int(2 * half / 0.21))
    for i in range(n):
        y0 = -half + i * (2 * half / n); y1 = y0 + 2 * half / n; yc = (y0 + y1) / 2
        h = (half - abs(yc)) * t - 0.03
        if h > 0.06:
            box((T, (y1 - y0) - 0.016, h), (x, yc, zb + h / 2), rnd.choice(("Tabla", "Tabla_Media", "Tabla_Osc")))
    bar((x, -half, zb + 0.04), (x, half, zb + 0.04), T + 0.04, 0.1, "Madera_Osc")

def thatch_shed(W, y_hi, z_hi, y_lo, z_lo, rnd, rows=5, over_side=0.3, over_hi=0.25, over_lo=0.35):
    """El techo de paja de un agua (el galpón del tejedor): alto en `y_hi` (adelante), bajo en `y_lo`
    (atrás); las hileras como en thatch_gable, el fleco de cada una, el borde de abajo desparejo y el
    lomo arriba."""
    u = Vector((0.0, y_lo - y_hi, z_lo - z_hi)); L = u.length; u.normalize()
    n = Vector((0.0, -u.z, u.y))
    ang = math.atan2(u.z, u.y)
    S = Vector((0.0, y_hi, z_hi)) - u * over_hi
    Lt = L + over_hi + over_lo
    xw = W / 2 + over_side
    for k in range(rows):
        t0 = k / rows; t1 = (k + 1.25) / rows; mid = (t0 + t1) / 2
        c = S + u * (mid * Lt) + n * (0.1 + 0.06 * (k % 2))
        nb = 16
        for b in range(nb):
            x = -xw + (b + 0.5) * (2 * xw / nb)
            dl = rnd.uniform(-0.06, 0.08)
            p = c + u * (dl * 0.5) + n * rnd.uniform(-0.025, 0.025)
            box((2 * xw / nb + 0.03, (t1 - t0) * Lt + dl, 0.2 + rnd.uniform(-0.03, 0.04)), (x, p.y, p.z),
                "Paja" if (k + (b % 7 == 3)) % 2 == 0 else "Paja_Osc", rot=(ang + rnd.uniform(-0.02, 0.02), rnd.uniform(-0.03, 0.03), 0))
        if k < rows - 1:
            e = S + u * ((t1 - 0.02) * Lt) + n * (0.22 + 0.06 * (k % 2))
            for b in range(14):
                x = -xw + (b + 0.5) * (2 * xw / 14)
                box((2 * xw / 14 + 0.01, 0.14, 0.07), (x, e.y, e.z + rnd.uniform(-0.02, 0.02)), "Paja_Lomo", rot=(ang, 0, 0))
    e = S + u * (Lt - 0.05) + n * 0.12
    for b in range(14):   # el borde de abajo, cortado desparejo
        x = -xw + (b + 0.5) * (2 * xw / 14)
        box((2 * xw / 14 + 0.02, 0.3, 0.16), (x, e.y, e.z + rnd.uniform(-0.04, 0.04)), "Paja_Lomo", rot=(ang, 0, 0))
    e = S + u * 0.06 + n * 0.2
    for b in range(14):   # el borde de arriba, desflecado
        x = -xw + (b + 0.5) * (2 * xw / 14)
        box((2 * xw / 14 + 0.02, 0.18, 0.12), (x, e.y, e.z + rnd.uniform(-0.02, 0.03)), "Paja_Lomo", rot=(ang, 0, 0))

def plaster_house(W, D, H, rnd, door, window, pitch=40, eave=0.3, over=0.34):
    """La casita de revoque de los paneles TAILOR y COBBLER, con la cumbrera a lo largo del frente: el
    zócalo de piedra, las paredes de revoque crema, los postes de las esquinas, las soleras, la puerta
    en el hastial izquierdo (−X; `door` = (y0, y1, alto)), la ventana adelante (`window` = (x0, x1, z0,
    z1)), los hastiales de entramado y el techo de paja. Devuelve el alto del alero."""
    T, P = REV_T, REV_P
    dy0, dy1, dh = door
    wx0, wx1, wz0, wz1 = window
    hx, hy, t2 = W / 2, D / 2, T / 2
    pt = T + 0.1   # el zócalo, más grueso que la pared
    stone_course(-hx - pt / 2, hx + pt / 2, -hy - pt / 2, -hy + pt / 2, 0.0, P, rnd, ("-y",))
    stone_course(-hx - pt / 2, hx + pt / 2, hy - pt / 2, hy + pt / 2, 0.0, P, rnd, ("+y",))
    stone_course(hx - pt / 2, hx + pt / 2, -hy + pt / 2, hy - pt / 2, 0.0, P, rnd, ("+x",))
    stone_course(-hx - pt / 2, -hx + pt / 2, -hy + pt / 2, dy0 - 0.1, 0.0, P, rnd, ("-x",))
    stone_course(-hx - pt / 2, -hx + pt / 2, dy1 + 0.1, hy - pt / 2, 0.0, P, rnd, ("-x",))
    def wall(x0, x1, y0, y1, z0, z1, mat="Revoque"):
        if x1 - x0 > 0.01 and y1 - y0 > 0.01 and z1 - z0 > 0.01:
            box((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), mat)
    wall(-hx, wx0, -hy - t2, -hy + t2, P, H); wall(wx1, hx, -hy - t2, -hy + t2, P, H)          # adelante
    wall(wx0, wx1, -hy - t2, -hy + t2, P, wz0); wall(wx0, wx1, -hy - t2, -hy + t2, wz1, H)
    wall(-hx, hx, hy - t2, hy + t2, P, H)                                                       # atrás
    wall(hx - t2, hx + t2, -hy, hy, P, H)                                                       # derecha
    wall(-hx - t2, -hx + t2, -hy, dy0, P, H); wall(-hx - t2, -hx + t2, dy1, hy, P, H)          # izquierda
    wall(-hx - t2, -hx + t2, dy0, dy1, dh, H)
    box((0.05, dy1 - dy0, dh), (-hx + t2 - 0.04, (dy0 + dy1) / 2, dh / 2), "Hueco")             # adentro, oscuro
    box((wx1 - wx0, 0.05, wz1 - wz0), ((wx0 + wx1) / 2, -hy + t2 - 0.04, (wz0 + wz1) / 2), "Hueco")
    # el entramado: los postes de las esquinas, las soleras, el marco de la puerta y el de la ventana
    for sx in (-1, 1):
        for sy in (-1, 1):
            box((0.28, 0.28, H + 0.05), (sx * hx, sy * hy, (H + 0.05) / 2), "Poste")
    for sy in (-1, 1): box((W + 0.36, 0.25, 0.17), (0.0, sy * hy, H + 0.06), "Madera_Osc")
    for sx in (-1, 1): box((0.25, D + 0.2, 0.17), (sx * hx, 0.0, H + 0.06), "Madera_Osc")
    for y in (dy0 - 0.07, dy1 + 0.07):
        box((T + 0.08, 0.14, dh + 0.08), (-hx, y, (dh + 0.08) / 2), "Madera_Osc")
    box((T + 0.1, dy1 - dy0 + 0.42, 0.16), (-hx, (dy0 + dy1) / 2, dh + 0.08), "Madera_Osc")
    box((0.5, dy1 - dy0 + 0.24, 0.1), (-hx - 0.32, (dy0 + dy1) / 2, 0.05), "Piedra_Osc", rot=(0, 0, 0.04))   # el escalón
    for x in (wx0 - 0.06, wx1 + 0.06):
        box((0.12, T + 0.08, wz1 - wz0 + 0.24), (x, -hy, (wz0 + wz1) / 2), "Madera_Osc")
    box((wx1 - wx0 + 0.34, T + 0.1, 0.13), ((wx0 + wx1) / 2, -hy, wz1 + 0.07), "Madera_Osc")
    box((wx1 - wx0 + 0.4, T + 0.18, 0.08), ((wx0 + wx1) / 2, -hy - 0.03, wz0 - 0.04), "Madera_Osc")   # el alféizar
    box((0.04, 0.03, wz1 - wz0), ((wx0 + wx1) / 2, -hy - t2 + 0.06, (wz0 + wz1) / 2), "Madera_Osc")  # el parante del medio
    # los hastiales y el techo
    top = H + 0.15
    for sx in (-1, 1):
        timber_gable_x(sx * hx, hy + t2, top - 0.02, pitch, sx, T)
    ridge, eave_z = turned(thatch_gable, D + T, W + T, top, pitch, rnd, rows=5, eave_out=eave, over=over)
    return eave_z

def plaster_frame(W, D, H, rnd, door, window, pitch=40, eave=0.42):
    """El armazón de la casita de revoque: el zócalo ya hecho, los postes (esquinas, puerta y ventana),
    las soleras, los cabios en A con la cumbrera y dos listones; el revoque todavía no."""
    T, P = REV_T, REV_P
    dy0, dy1, dh = door
    wx0, wx1, wz0, wz1 = window
    hx, hy = W / 2, D / 2
    pt = T + 0.1
    stone_course(-hx - pt / 2, hx + pt / 2, -hy - pt / 2, -hy + pt / 2, 0.0, P, rnd, ("-y",))
    stone_course(-hx - pt / 2, hx + pt / 2, hy - pt / 2, hy + pt / 2, 0.0, P, rnd, ("+y",))
    stone_course(hx - pt / 2, hx + pt / 2, -hy + pt / 2, hy - pt / 2, 0.0, P, rnd, ("+x",))
    stone_course(-hx - pt / 2, -hx + pt / 2, -hy + pt / 2, dy0 - 0.1, 0.0, P, rnd, ("-x",))
    stone_course(-hx - pt / 2, -hx + pt / 2, dy1 + 0.1, hy - pt / 2, 0.0, P, rnd, ("-x",))
    for (x, y) in ((-hx, dy0 - 0.07), (-hx, dy1 + 0.07), (wx0 - 0.06, -hy), (wx1 + 0.06, -hy), (0.0, hy)):
        box((0.14, 0.14, H), (x, y, H / 2), "Madera")
    box((0.14, dy1 - dy0 + 0.3, 0.14), (-hx, (dy0 + dy1) / 2, dh + 0.07), "Madera_Osc")
    box((wx1 - wx0 + 0.3, 0.14, 0.12), ((wx0 + wx1) / 2, -hy, wz1 + 0.06), "Madera_Osc")
    box((wx1 - wx0 + 0.3, 0.14, 0.1), ((wx0 + wx1) / 2, -hy, wz0 - 0.05), "Madera_Osc")
    hut_frame(W, D, H, pitch, eave, rnd)

# ═══════════════════════════════════════════════════════════════════════════
#  EL MOLINO (panel MILL)
# ═══════════════════════════════════════════════════════════════════════════
#  La choza de troncos abierta adelante, con la cumbrera a lo largo del frente y los hastiales de tablas
#  a los costados; la piedra de moler grande adelante, asomando del vano: la losa de piedra, las dos
#  ruedas y el palo parado en el medio, metido arriba en una viga, con la palanca hacia adelante a la
#  derecha (donde empuja el molinero); el grano derramado al pie; los sacos afuera a la izquierda.
MOL_W, MOL_D, MOL_R = 3.0, 2.6, 0.13
MOL_COURSES = 8
MOL_Y = 0.25                       # el medio de la choza (corrida atrás: la piedra asoma adelante)
MOL_PITCH, MOL_EAVE, MOL_OVER = 40, 0.35, 0.32
MOL_Q = (0.0, -0.72)               # el medio de la piedra de moler
MOL_LEVER = (0.72, -1.38, 0.98)    # la punta de la palanca
MOL_STAND = (0.8, -1.85)          # donde se para el molinero ("Mesa")

def millstone(x, y, rnd, top=True, pole_top=2.0):
    """La piedra de moler: la losa ochavada de piedra, la rueda de abajo y la de arriba (con el canto
    biselado y el ojo con grano), el palo parado en el ojo hasta `pole_top` y la palanca."""
    o = cyl(0.78, 0.12, (x, y, 0.06), "Piedra", verts=8); o.rotation_euler = (0, 0, math.pi / 8)
    cyl(0.62, 0.3, (x, y, 0.12 + 0.15), "Piedra_Molino_Osc", verts=16)
    if not top:
        cyl(0.12, 0.012, (x, y, 0.425), "Hueco", verts=10)   # el ojo de la rueda de abajo
        return
    cyl(0.6, 0.02, (x, y, 0.43), "Hueco", verts=16)   # la junta entre las ruedas
    zt = 0.44
    cyl(0.6, 0.24, (x, y, zt + 0.12), "Piedra_Molino", verts=16)
    cyl(0.55, 0.04, (x, y, zt + 0.26), "Piedra_Molino", verts=16)   # el bisel de arriba
    cyl(0.12, 0.012, (x, y, zt + 0.282), "Hueco", verts=10)
    bead(0.1, (x - 0.05, y + 0.04, zt + 0.29), "Grano", 0.45)
    for k in range(6):   # granos sueltos arriba
        a = k * 1.7 + 0.3; d = 0.2 + 0.05 * (k % 3)
        bead(0.025, (x + math.cos(a) * d, y + math.sin(a) * d, zt + 0.285), "Grano", 0.6)
    beam((x, y, zt + 0.2), (x, y, pole_top), 0.06, "Madera", 7)            # el palo
    lx, ly, lz = MOL_LEVER
    beam((x, y, lz + 0.12), (x + lx, y + (ly - MOL_Q[1]), lz), 0.04, "Madera_Osc", 6)   # la palanca
    beam((x + lx, y + (ly - MOL_Q[1]), lz - 0.12), (x + lx, y + (ly - MOL_Q[1]), lz + 0.08), 0.032, "Madera", 6)  # la manija
    box((0.1, 0.1, 0.1), (x, y, lz + 0.12), "Madera_Osc", rot=(0, 0, 0.5))   # la cuña de la palanca

def grain_sack(x, y, rnd, content=None, s=1.0, mat=None):
    """Una bolsa de arpillera parada (como salmar_campamento.py): panzona abajo; atada arriba, o
    abierta con el borde enrollado y lo que tiene (`content`: Grano, Harina) asomando."""
    mat = mat or ("Arpillera" if rnd.random() < 0.6 else "Arpillera_Osc")
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=0.21 * s, depth=0.52 * s, location=(x, y, 0.26 * s))
    o = act(); o.data.materials.append(M(mat))
    for v in o.data.vertices:
        if v.co.z < 0: v.co.x *= 1.1; v.co.y *= 1.1
        else: v.co.x *= 0.92 if content else 0.86; v.co.y *= 0.92 if content else 0.86
    if content:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.19 * s, minor_radius=0.035 * s, major_segments=9, minor_segments=4, location=(x, y, 0.52 * s))
        act().data.materials.append(M(mat))
        o = ico(0.17 * s, (x, y, 0.5 * s), content); o.scale = (1.0, 1.0, 0.45)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.12 * s, radius2=0.035 * s, depth=0.18 * s, location=(x, y, 0.6 * s))
        act().data.materials.append(M(mat))
        box((0.2 * s, 0.2 * s, 0.035 * s), (x, y, 0.53 * s), "Soga", rot=(0, 0, rnd.uniform(0, 1)))
        for k in range(2):   # las puntas de la boca
            a = rnd.uniform(0, math.tau)
            beam((x, y, 0.66 * s), (x + math.cos(a) * 0.06 * s, y + math.sin(a) * 0.06 * s, 0.74 * s), 0.02 * s, mat, 4)

def spilled(x, y, rx, ry, mat, rnd, n=8):
    """Un montoncito derramado al ras del suelo y unos granos sueltos alrededor."""
    o = ico(1.0, (x, y, 0.0), mat); o.scale = (rx, ry, 0.06 if mat == "Grano" else 0.035)
    for k in range(n):
        a = rnd.uniform(0, math.tau); d = rnd.uniform(1.0, 1.5)
        bead(0.03, (x + math.cos(a) * rx * d, y + math.sin(a) * ry * d, 0.012), mat, 0.5)

def mill_hut(rnd, frame=False):
    W, D, r = MOL_W, MOL_D, MOL_R
    step = 2 * r - 0.02
    def build():
        if frame:
            log_walls_open(W, D, 3, r, rnd)
            hut_frame(W, D, 2.0, MOL_PITCH, MOL_EAVE, rnd)
            return None
        top = log_walls_open(W, D, MOL_COURSES, r, rnd)
        for x in (-W / 2, W / 2):   # los postes de las esquinas de adelante
            beam((x, -D / 2, 0.0), (x, -D / 2, top), 0.13, "Corteza", 8)
            box((0.4, 0.4, 0.14), (x, -D / 2, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
        log_x(-W / 2 - 0.24, W / 2 + 0.24, -D / 2, top - r, r, rnd)   # la viga de adelante, sobre los postes
        for x in (-W / 2, W / 2): box((0.4, 0.4, 0.14), (x, D / 2, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
        for sx in (-1, 1):
            plank_gable_x(sx * W / 2, D / 2 + 0.12, top - 0.02, MOL_PITCH, rnd)
        # la viga del palo: de la de adelante a la pared de atrás, sobre la piedra
        log_y(-D / 2 - 0.1, D / 2 + 0.1, MOL_Q[0], top + 0.02, 0.1, rnd)
        turned(thatch_gable, D, W, top + 0.1, MOL_PITCH, rnd, rows=5, eave_out=MOL_EAVE, over=MOL_OVER)
        # la ventanita del hastial izquierdo (el panel) y una criba colgada atrás
        box((0.06, 0.34, 0.26), (-W / 2 - r + 0.02, 0.25, 1.25), "Hueco")
        bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.022, major_segments=12, minor_segments=4, location=(0.85, D / 2 - r - 0.03, 1.3), rotation=(math.pi / 2, 0, 0))
        act().data.materials.append(M("Madera"))
        cyl(0.19, 0.01, (0.85, D / 2 - r - 0.03, 1.3), "Arpillera_Osc", verts=12, rot=(math.pi / 2, 0, 0))
        return top
    return placed(build, (0.0, MOL_Y, 0.0))

def molino():
    rnd = random.Random(201)
    trodden(rnd, 0.0, -1.3, 1.8, 0.95)
    top = mill_hut(rnd)
    millstone(MOL_Q[0], MOL_Q[1], rnd, pole_top=top + 0.02)
    spilled(MOL_Q[0] + 0.55, MOL_Q[1] - 0.72, 0.28, 0.2, "Grano", rnd)
    spilled(MOL_Q[0] - 0.3, MOL_Q[1] - 0.8, 0.18, 0.13, "Harina", rnd, n=4)
    grain_sack(-1.95, -1.25, rnd, content="Grano")
    grain_sack(-1.55, -1.62, rnd, content="Harina", s=0.95, mat="Saco_Harina")
    grain_sack(-1.12, -1.38, rnd, s=0.9)
    grain_sack(-2.0, -0.78, rnd, s=0.95)
    empty("Mesa", (MOL_STAND[0], MOL_STAND[1], 0.0))

def armazon_molino():
    rnd = random.Random(202)
    trodden(rnd, 0.0, -1.3, 1.8, 0.95)
    mill_hut(rnd, frame=True)
    millstone(MOL_Q[0], MOL_Q[1], rnd, top=False)
    cyl(0.6, 0.24, (1.4, -1.95, 0.12), "Piedra_Molino", verts=16)   # la rueda de arriba, esperando en el suelo
    cyl(0.12, 0.012, (1.4, -1.95, 0.245), "Hueco", verts=10)
    ladder((-1.0, MOL_Y - MOL_D / 2 - 0.75, 0.0), (-1.0, MOL_Y - MOL_D / 2 - 0.05, 2.15), 0.44, 6)
    waiting_wood(-MOL_W / 2 - 0.7, MOL_Y + 0.1, rnd)

# ═══════════════════════════════════════════════════════════════════════════
#  LA PANADERÍA (panel BAKERY)
# ═══════════════════════════════════════════════════════════════════════════
#  La casa de troncos corrida a la izquierda, la cumbrera a lo largo del frente, los hastiales de
#  entramado con relleno claro y la puerta en el de la izquierda; en la pared de adelante el estante con
#  las hogazas y delante la mesa de amasar; a la derecha, adosado, el horno de barro sobre su base de
#  piedra, la boca al frente con las brasas y la chimenea corta; la leña a los dos lados.
PAN_W, PAN_D, PAN_R = 2.6, 2.5, 0.13
PAN_X, PAN_Y = -0.9, 0.3
PAN_COURSES = 8
PAN_DOOR = (-0.55, 0.15)                 # el vano de la puerta en el hastial izquierdo (y local)
PAN_PITCH, PAN_EAVE, PAN_OVER = 40, 0.45, 0.32
OVEN = (1.63, -0.1, 0.84, 0.55)          # el horno: x, y, radio de la bóveda, alto de la base
PAN_TABLE = (-0.45, -1.75, 0.82, 1.1, 0.6)
PAN_STAND = (-0.45, -2.4)

def loaf(r=0.1, h=0.075, longf=1.0, mat="Pan", cuts=1):
    """Un pan (redondo, o largo con `longf`): una cúpula facetada con la base en z = 0 y los cortes claros
    arriba (`cuts`: 0, una cruz o tres tajos)."""
    prof = [(0.0, 0.0), (r * 0.88, 0.0), (r, h * 0.2), (r * 0.96, h * 0.5), (r * 0.76, h * 0.82), (r * 0.42, h * 0.97), (0.0, h)]
    o = lathe(prof, mat, sides=10, name="pan"); o.scale = (longf, 1.0, 1.0)
    if cuts == 1 and longf < 1.2:
        for a in (0.0, math.pi / 2):
            box((r * 0.9, 0.011, 0.008), (0.0, 0.0, h * 0.985), "Pan_Corte", rot=(0, 0, a + 0.3))
    elif cuts:
        for k in (-1, 0, 1):
            box((r * 0.75, 0.016, 0.012), (k * r * longf * 0.42, 0.0, h * 0.95 - 0.006 * abs(k)), "Pan_Corte", rot=(0, 0, 0.9))

def bread_oven(rnd, dome=True):
    """El horno de barro (panel BAKERY): la base de piedra clara con el nicho de la leña adelante y la
    repisa frente a la boca, la bóveda de barro rosado, la boca en arco con el borde grueso, las brasas
    y el hollín, y la chimenea corta arriba de la boca."""
    cx, cy, R, BH = OVEN
    o = box((2 * R + 0.22, 2 * R + 0.42, BH), (cx, cy - 0.12, BH / 2), "Piedra_Clara")
    bpy.ops.object.modifier_add(type="BEVEL"); o.modifiers[-1].width = 0.1; o.modifiers[-1].segments = 2
    bpy.ops.object.modifier_apply(modifier=o.modifiers[-1].name)
    yb = cy - 0.12 - R - 0.21          # la cara de adelante de la base
    for k in range(7):                 # piedras que asoman en el frente de la base
        x = cx - R + 0.05 + k * (2 * R - 0.1) / 6 + rnd.uniform(-0.04, 0.04)
        zc = 0.12 if k % 2 else BH - 0.11
        box((0.22, 0.05, 0.16), (x, yb - 0.005, zc), rnd.choice(("Piedra", "Piedra_Clara", "Piedra_Azul")), rot=(0, rnd.uniform(-0.05, 0.05), 0))
    box((0.78, 0.06, 0.24), (cx, yb + 0.02, 0.21), "Hueco")   # el nicho de la leña
    for k in range(9):
        lx = cx - 0.3 + (k % 5) * 0.15 + (0.075 if k >= 5 else 0.0); lz = 0.14 + (k // 5) * 0.12
        cyl(0.055, 0.05, (lx, yb - 0.005, lz), "Tronco_Corte", verts=7, rot=(math.pi / 2, 0, 0))
    if not dome: return
    prof = [(R, 0.0), (R * 0.995, 0.12), (R * 0.94, 0.3), (R * 0.82, 0.47), (R * 0.62, 0.61), (R * 0.34, 0.7), (0.0, 0.73)]
    d = lathe(prof, "Barro_Horno", sides=14, name="boveda"); d.location = (cx, cy, BH)
    cyl(R + 0.03, 0.06, (cx, cy, BH + 0.03), "Barro_Horno_Osc", verts=14)   # el pie de la bóveda
    # la boca: el arco que sale de la bóveda, el hueco, las brasas y el hollín
    yf = cy - R - 0.1
    prism(arch_outline(0.62, 0.56, 8, cx, BH), yf, cy - R * 0.55, "Barro_Horno_Osc", name="boca")
    flat(arch_outline(0.38, 0.4, 8, cx, BH + 0.02), yf - 0.004, "Hueco", name="hueco")
    flat([(cx - 0.17, BH + 0.025), (cx + 0.17, BH + 0.025), (cx + 0.15, BH + 0.08), (cx + 0.07, BH + 0.12), (cx - 0.02, BH + 0.085),
          (cx - 0.09, BH + 0.13), (cx - 0.16, BH + 0.075)], yf - 0.008, "Brasa", name="brasas")
    for k in range(3):
        box((0.06, 0.04, 0.035), (cx - 0.1 + k * 0.1, yf - 0.012, BH + 0.04), "Brasa_Osc", rot=(0, 0.3 * k, 0))
    flat([(cx - 0.12, BH + 0.43), (cx + 0.12, BH + 0.43), (cx + 0.08, BH + 0.53), (cx, BH + 0.555), (cx - 0.08, BH + 0.53)], yf - 0.004, "Hollin", name="hollin")
    # la chimenea corta, sobre la bóveda arriba de la boca
    ch = lathe([(0.0, 0.0), (0.22, 0.0), (0.18, 0.45), (0.15, 0.7), (0.2, 0.73), (0.2, 0.82), (0.12, 0.82), (0.12, 0.6), (0.0, 0.6)], "Barro_Horno", sides=8, name="chimenea")
    ch.location = (cx, cy - R * 0.4, BH + 0.55)
    cyl(0.12, 0.01, (cx, cy - R * 0.4, BH + 1.3), "Hollin", verts=8)

def woodpile(x0, y0, y1, cols, rows, rnd, r=0.065):
    """La leña apilada: troncos chicos a lo largo de Y (las caras cortadas al frente), en `rows` pisos
    trabados desde x0 hacia +X."""
    for j in range(rows):
        for i in range(cols - (j % 2)):
            x = x0 + r + i * 2 * r + (r if j % 2 else 0.0) + rnd.uniform(-0.01, 0.01)
            log_y(y0 + rnd.uniform(-0.04, 0.03), y1 + rnd.uniform(-0.03, 0.04), x, r + j * (2 * r - 0.02), r, rnd)

def bread_shelf(rnd):
    """El estante de la pared de adelante (del panel): la tabla sobre dos ménsulas y cuatro panes largos."""
    fy = PAN_Y - PAN_D / 2 - PAN_R
    x0, x1, z = PAN_X - 0.2, PAN_X + 1.05, 1.02
    box((x1 - x0, 0.3, 0.045), ((x0 + x1) / 2, fy - 0.15, z), "Tabla")
    box((x1 - x0, 0.03, 0.06), ((x0 + x1) / 2, fy - 0.29, z + 0.035), "Tabla_Osc")   # el listón del borde
    for x in (x0 + 0.12, x1 - 0.12):
        bar((x, fy - 0.01, z - 0.3), (x, fy - 0.27, z - 0.03), 0.045, 0.06, "Madera_Osc")
    for k in range(4):
        placed(lambda: loaf(0.075, 0.08, 1.8, "Pan" if k % 2 else "Pan_Osc", cuts=3), (x0 + 0.18 + k * 0.29, fy - 0.15, z + 0.022), rnd.uniform(-0.08, 0.08))

def kneading_table(rnd):
    """La mesa de amasar (panel): la masa estirada, dos bollos, la harina, el cuenco y la artesa."""
    tx, ty, th, tl, tw = PAN_TABLE
    table(tx, ty, th, tl, tw, rnd)
    box((0.5, 0.36, 0.006), (tx - 0.05, ty - 0.02, th + 0.003), "Harina", rot=(0, 0, 0.1))
    o = cyl(0.21, 0.035, (tx - 0.08, ty - 0.02, th + 0.022), "Masa", verts=12); o.scale = (1.15, 0.9, 1.0)
    for (dx, dy, r) in ((0.27, 0.12, 0.085), (0.32, -0.1, 0.075)):
        o = ico(r, (tx + dx, ty + dy, th + r * 0.5), "Masa", sub=2); o.scale = (1.0, 1.0, 0.62)
    b = lathe([(0.0, 0.0), (0.07, 0.0), (0.12, 0.05), (0.13, 0.08), (0.11, 0.08), (0.1, 0.05), (0.0, 0.03)], "Madera", sides=10); b.location = (tx - 0.42, ty + 0.13, th)
    cyl(0.1, 0.01, (tx - 0.42, ty + 0.13, th + 0.06), "Harina", verts=10)
    box((0.09, 0.05, 0.012), (tx + 0.12, ty - 0.2, th + 0.008), "Madera_Osc", rot=(0, 0, 0.5))   # la rasqueta

def bakery_house(rnd, frame=False):
    W, D, r = PAN_W, PAN_D, PAN_R
    step = 2 * r - 0.02
    def build():
        if frame:
            log_walls(W, D, 3, r, rnd, left_gap=lambda k: PAN_DOOR)
            hut_frame(W, D, 2.05, PAN_PITCH, PAN_EAVE, rnd, posts_extra=((-W / 2, PAN_DOOR[0] - 0.07), (-W / 2, PAN_DOOR[1] + 0.07)))
            return None
        top = log_walls(W, D, PAN_COURSES, r, rnd, left_gap=lambda k: PAN_DOOR if k < 7 else None)
        for sx in (-1, 1):
            timber_gable_x(sx * W / 2, D / 2 + 0.1, top - 0.03, PAN_PITCH, sx, T=0.16)
        turned(thatch_gable, D, W, top + 0.1, PAN_PITCH, rnd, rows=5, eave_out=PAN_EAVE, over=PAN_OVER)
        # la puerta: el marco grueso y el hueco oscuro (como el panel), el escalón
        y0, y1 = PAN_DOOR
        box((0.06, y1 - y0, 1.66), (-W / 2 + 0.05, (y0 + y1) / 2, 0.83), "Hueco")
        for y in (y0 - 0.06, y1 + 0.06): box((0.32, 0.12, 1.74), (-W / 2, y, 0.87), "Madera_Osc")
        box((0.34, y1 - y0 + 0.36, 0.16), (-W / 2, (y0 + y1) / 2, 1.76), "Madera_Osc")
        box((0.5, y1 - y0 + 0.2, 0.1), (-W / 2 - 0.36, (y0 + y1) / 2, 0.05), "Piedra_Osc", rot=(0, 0, 0.05))
        corner_stones(W, D, rnd)
        return top
    return placed(build, (PAN_X, PAN_Y, 0.0))

def panaderia():
    rnd = random.Random(211)
    trodden(rnd, 0.4, -1.45, 2.2, 0.95)
    bakery_house(rnd)
    bread_oven(rnd)
    bread_shelf(rnd)
    kneading_table(rnd)
    bx = OVEN[0] + OVEN[2] + 0.11
    woodpile(bx + 0.03, -1.05, -0.45, 2, 3, rnd, r=0.062)                              # al costado del horno
    woodpile(PAN_X - PAN_W / 2 - 0.5, PAN_Y + 0.58, PAN_Y + 1.05, 3, 3, rnd, r=0.062)   # atrás de la puerta (antes de las cabezas de la pared de atrás)
    empty("Mesa", (PAN_STAND[0], PAN_STAND[1], 0.0))

def armazon_panaderia():
    rnd = random.Random(212)
    trodden(rnd, 0.4, -1.45, 2.2, 0.95)
    bakery_house(rnd, frame=True)
    bread_oven(rnd, dome=False)
    cx, cy, R, BH = OVEN
    o = ico(1.0, (cx + 0.45, cy - 1.75, 0.0), "Barro_Horno"); o.scale = (0.42, 0.32, 0.26)   # el barro esperando
    for k in range(5):
        box((0.24, 0.18, 0.14), (cx - 0.35 + (k % 3) * 0.26, cy - 1.62 - (k // 3) * 0.22, 0.07), "Piedra_Clara", rot=(0, 0, rnd.uniform(0, 1)))
    placed(lambda: ladder((0.6, -PAN_D / 2 - 0.75, 0.0), (0.6, -PAN_D / 2 - 0.05, 2.2), 0.44, 6), (PAN_X, PAN_Y, 0.0))

# ═══════════════════════════════════════════════════════════════════════════
#  EL TEJEDOR (panel WEAVER)
# ═══════════════════════════════════════════════════════════════════════════
#  El galpón de un agua: alto adelante y bajo atrás, sobre postes; la pared de troncos atrás y medias
#  paredes a los costados (atrás); el telar de bastidor adelante, con la urdimbre parada atrás y la tela de
#  lino a medio tejer que viene hacia el frente; las madejas de lino colgadas de la viga de adelante.
TEJ_W, TEJ_D = 3.0, 2.4
TEJ_Y = 0.25
TEJ_HI, TEJ_LO = 2.8, 1.72            # el alto de la viga de adelante y el de la de atrás
LOOM = (0.0, -0.3)                    # el medio del telar
TEJ_STAND = (0.0, -1.2)

def flax_bundle(rnd, L=0.55, mat="Estopa"):
    """Una madeja de lino colgada (como las del panel): atada arriba con la cinta, panzona, con las
    hebras sueltas abajo; el nudo en el origen y cuelga hacia −Z, con el hilo que sube 0,14."""
    pts = [(0, 0, 0.0), (0, 0, -0.06), (0, 0, -L * 0.35), (0, 0, -L * 0.7), (0, 0, -L * 0.92)]
    radii = [0.026, 0.05, 0.078, 0.092, 0.088]
    o = tube(pts, radii, mat, sides=8)
    for v in o.data.vertices:
        if v.co.z < -0.1: v.co.x *= rnd.uniform(0.93, 1.07); v.co.y *= rnd.uniform(0.93, 1.07)
    cyl(0.034, 0.04, (0, 0, -0.045), "Tela_Verde", verts=8)   # la atadura
    for k in range(10):   # las hebras: rayas a lo largo y las puntas sueltas abajo
        a = k * math.tau / 10 + rnd.uniform(-0.15, 0.15)
        c, sn = math.cos(a), math.sin(a)
        beam((c * 0.052, sn * 0.052, -0.08), (c * 0.094, sn * 0.094, -L * 0.72), 0.009, "Estopa_Osc" if k % 2 else mat, 3)
        beam((c * 0.07, sn * 0.07, -L * 0.86), (c * 0.1, sn * 0.1, -L - rnd.uniform(0.02, 0.08)), 0.012, mat if k % 3 else "Estopa_Osc", 3)
    beam((0, 0, 0.0), (0, 0, 0.14), 0.005, "Soga", 4)

def frame_loom(rnd, cx, cy):
    """El telar de bastidor (panel WEAVER): las patas y los largueros, los parantes altos de atrás con
    la urdimbre parada entre el enjulio de arriba y el de abajo, el lizo y el batán, y la tela de lino
    que viene hacia el frente y se enrolla en el pecho del telar."""
    W, D = 1.3, 1.0
    yf, yb = cy - D / 2, cy + D / 2
    for sx in (-1, 1):
        x = cx + sx * W / 2
        box((0.07, 0.07, 0.86), (x, yf, 0.43), "Madera")              # las patas de adelante
        box((0.08, 0.08, 1.62), (x, yb, 0.81), "Madera")              # los parantes de atrás
        box((0.07, D + 0.12, 0.07), (x, cy, 0.22), "Madera_Osc")      # el larguero de abajo
        box((0.07, D + 0.16, 0.08), (x, cy, 0.8), "Madera")           # el de arriba
        box((0.06, 0.06, 0.62), (x, cy + 0.06, 1.08), "Madera")       # el soporte del lizo
        beam((x, yb, 0.7), (x, yb - 0.28, 0.24), 0.025, "Madera_Osc", 5)   # la riostra
    for (y, z, r) in ((yf, 0.86, 0.05), (yb, 1.52, 0.05), (yb, 0.96, 0.042)):   # pecho, enjulio de arriba y de abajo
        beam((cx - W / 2 - 0.08, y, z), (cx + W / 2 + 0.08, y, z), r, "Madera", 8)
    beam((cx - W / 2, yf + 0.06, 0.6), (cx + W / 2, yf + 0.06, 0.6), 0.075, "Lino", 10)     # la tela enrollada abajo
    beam((cx - W / 2 - 0.08, yf + 0.06, 0.6), (cx + W / 2 + 0.08, yf + 0.06, 0.6), 0.03, "Madera_Osc", 6)
    # la urdimbre: hilos parados atrás y la parte que baja hacia el lizo
    n = 22
    for i in range(n):
        x = cx - W / 2 + 0.1 + i * (W - 0.2) / (n - 1)
        beam((x, yb - 0.01, 1.5), (x, yb - 0.01, 0.98), 0.0045, "Hilo", 3)
        beam((x, yb - 0.01, 0.98), (x, cy + 0.06, 0.93), 0.0045, "Hilo", 3)
    # el lizo (un marco colgado) y el batán
    for z in (1.2, 1.0):
        beam((cx - W / 2, cy + 0.06, z), (cx + W / 2, cy + 0.06, z), 0.022, "Madera_Osc", 6)
    for i in range(12):
        x = cx - W / 2 + 0.12 + i * (W - 0.24) / 11
        beam((x, cy + 0.06, 1.0), (x, cy + 0.06, 1.2), 0.004, "Soga", 3)
    box((W - 0.08, 0.05, 0.12), (cx, cy - 0.05, 0.98), "Madera_Osc")   # el batán, colgado de sus dos brazos
    for sx in (-1, 1):
        bar((cx + sx * (W / 2 - 0.06), cy - 0.05, 0.98), (cx + sx * (W / 2 - 0.06), cy + 0.06, 1.37), 0.04, 0.05, "Madera")
    beam((cx - W / 2, cy + 0.06, 1.37), (cx + W / 2, cy + 0.06, 1.37), 0.03, "Madera_Osc", 6)   # el travesaño de arriba
    # la tela tejida: del batán al pecho, apenas inclinada, y la vuelta que baja al rollo
    tl = Vector((0.0, cy - 0.08, 0.905)); tf = Vector((0.0, yf, 0.905))
    box((W - 0.24, (tl - tf).length, 0.012), (cx, (tl.y + tf.y) / 2, 0.918), "Lino")
    box((W - 0.24, 0.012, 0.24), (cx, yf - 0.05, 0.75), "Lino", rot=(0.18, 0, 0))
    for k in range(3):   # unas pasadas más oscuras, que se lea tejida
        box((W - 0.24, 0.02, 0.004), (cx, cy - 0.16 - k * 0.12, 0.925), "Lino_Sombra")

def weaver_shed(rnd, frame=False):
    W, D = TEJ_W, TEJ_D
    def build():
        hi, lo = TEJ_HI, TEJ_LO
        posts = [(-W / 2, -D / 2, hi), (W / 2, -D / 2, hi), (-W / 2, D / 2, lo), (W / 2, D / 2, lo)]
        for (x, y, h) in posts:
            beam((x, y, 0.0), (x, y, h), 0.11, "Corteza", 8)
            box((0.38, 0.38, 0.14), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
        log_x(-W / 2 - 0.3, W / 2 + 0.3, -D / 2, hi, 0.11, rnd)          # la viga de adelante
        log_x(-W / 2 - 0.3, W / 2 + 0.3, D / 2, lo, 0.11, rnd)           # la de atrás
        for x in (-W / 2, W / 2):                                         # las de los costados, en pendiente
            beam((x, -D / 2 - 0.1, hi + 0.04), (x, D / 2 + 0.1, lo + 0.04), 0.09, "Corteza_Osc", 7)
        courses_b, courses_s = (3, 2) if frame else (8, 5)
        for k in range(courses_b):                                        # la pared de atrás
            log_x(-W / 2 - 0.2, W / 2 + 0.2, D / 2, 0.11 + k * 0.2, 0.11, rnd)
        for k in range(courses_s):                                        # medias paredes a los costados, atrás
            for x in (-W / 2, W / 2):
                log_y(-0.15, D / 2 + 0.2, x, 0.21 + k * 0.2, 0.11, rnd)
        if frame:
            for k in range(5):                                            # los cabios sin la paja
                x = -W / 2 + k * W / 4
                beam((x, -D / 2 - 0.25, hi + 0.12), (x, D / 2 + 0.3, lo + 0.08), 0.055, "Madera", 6)
            return
        for k in range(4):                                                # los cabios
            x = -W / 2 + 0.3 + k * (W - 0.6) / 3
            beam((x, -D / 2 - 0.2, hi + 0.13), (x, D / 2 + 0.25, lo + 0.09), 0.05, "Madera", 6)
        thatch_shed(W, -D / 2, hi + 0.12, D / 2, lo + 0.1, rnd, rows=4, over_side=0.3, over_hi=0.22, over_lo=0.32)
        # las madejas colgadas de la viga de adelante: tres a la izquierda y dos a la derecha
        for (x, L) in ((-1.25, 0.58), (-0.95, 0.52), (-0.65, 0.56), (0.75, 0.55), (1.05, 0.6)):
            placed(lambda L=L: flax_bundle(rnd, L), (x, -D / 2 + 0.02, hi - 0.25), rnd.uniform(0, math.tau))
    placed(build, (0.0, TEJ_Y, 0.0))

def tejedor():
    rnd = random.Random(221)
    trodden(rnd, 0.0, -0.9, 1.9, 1.1)
    weaver_shed(rnd)
    frame_loom(rnd, LOOM[0], LOOM[1])
    # el canasto de estopa a la izquierda y un taburete a la derecha con un huso
    wicker((-1.05, -0.55, 0.0), 0.24, 0.24, 0.3, n=12)
    for k in range(5):
        a = k * 1.3; o = ico(0.1, (-1.05 + math.cos(a) * 0.08, -0.55 + math.sin(a) * 0.08, 0.3 + (k % 2) * 0.04), "Estopa"); o.scale = (1.0, 1.0, 0.6)
    stool(1.05, -0.7, 0.45, 0.16)
    beam((1.0, -0.72, 0.47), (1.16, -0.62, 0.47), 0.012, "Madera", 5)   # el huso
    o = ico(0.045, (1.06, -0.68, 0.48), "Hilo"); o.scale = (1.6, 1.0, 1.0)
    empty("Mesa", (TEJ_STAND[0], TEJ_STAND[1], 0.0))

def armazon_tejedor():
    rnd = random.Random(222)
    trodden(rnd, 0.0, -0.9, 1.9, 1.1)
    weaver_shed(rnd, frame=True)
    ladder((1.2, TEJ_Y - TEJ_D / 2 - 0.85, 0.0), (1.2, TEJ_Y - TEJ_D / 2 - 0.08, 2.6), 0.44, 7)
    for k in range(3):   # tablas del telar esperando
        box((0.08, 1.6, 0.06), (-0.5 + k * 0.14, -0.6, 0.03 + (0.06 if k == 1 else 0.0)), "Madera", rot=(0, 0, 0.1 + rnd.uniform(-0.05, 0.05)))
    waiting_wood(-TEJ_W / 2 - 0.75, TEJ_Y + 0.1, rnd, boards=False)

# ═══════════════════════════════════════════════════════════════════════════
#  EL SASTRE (panel TAILOR)
# ═══════════════════════════════════════════════════════════════════════════
#  La casita de revoque con la puerta en el hastial izquierdo y la ventana adelante; delante, la mesa de
#  cortar con la tela tendida que cae por el borde, la tijera, la vara y un rollo; a la derecha el
#  maniquí con la túnica de lino; a la izquierda el banco con ropa doblada y el costurero; los rollos de
#  tela apoyados en la pared a la derecha de la ventana.
SAS_W, SAS_D, SAS_H = 3.1, 2.5, 2.05
SAS_Y = 0.3
SAS_DOOR = (-0.32, 0.42, 1.78)          # en el hastial izquierdo: y0, y1 (locales) y el alto
SAS_WIN = (0.25, 0.8, 0.95, 1.45)         # adelante: x0, x1, z0, z1
SAS_TABLE = (-0.35, -1.75, 0.82, 1.3, 0.68)
SAS_STAND = (-0.35, -2.45)
SAS_DUMMY = (0.9, -1.62)

def mannequin(x, y, rnd, s=1.0):
    """El maniquí de madera (panel TAILOR): la cruz de patas, el palo y el torso, con la túnica de lino
    blanca puesta (el cuerpo que se abre abajo, las mangas cortas, el escote en V, el cinto) y el
    remate de madera arriba."""
    for a in (0.35, 0.35 + math.pi / 2):
        box((0.56, 0.07, 0.05), (x, y, 0.03), "Madera_Osc", rot=(0, 0, a))
    beam((x, y, 0.0), (x, y, 0.86), 0.03, "Madera_Osc", 6)
    tube([(x, y, 0.8), (x, y, 1.0), (x, y, 1.22), (x, y, 1.4), (x, y, 1.46)], [0.2, 0.165, 0.16, 0.175, 0.12], "Lino", sides=8, sx=1.0, sy=0.62)
    for sx in (-1, 1):
        tube([(x + sx * 0.14, y, 1.4), (x + sx * 0.25, y, 1.3), (x + sx * 0.3, y, 1.18)], [0.07, 0.065, 0.06], "Lino", sides=6)
    tube([(x, y, 1.08), (x, y, 1.12)], [0.168, 0.168], "Tela_Marron", sides=8, sx=1.02, sy=0.64)   # el cinto
    flat([(x - 0.06, 1.44), (x, 1.31), (x + 0.06, 1.44)], y - 0.115, "Lino_Sombra", name="escote")
    cyl(0.035, 0.1, (x, y, 1.5), "Horma", verts=7)
    o = ico(0.06, (x, y, 1.58), "Horma"); o.scale = (1.0, 0.8, 0.9)

def cloth_roll(x, y, z, L, r, mat, rnd, axis="x", end="Lino_Sombra"):
    """Un rollo de tela acostado (a lo largo de `axis`): el cilindro, las dos caras con la espiral y la
    punta suelta pegada."""
    if axis == "x": a, b = (x - L / 2, y, z), (x + L / 2, y, z); rot = (0, math.pi / 2, 0)
    else: a, b = (x, y - L / 2, z), (x, y + L / 2, z); rot = (math.pi / 2, 0, 0)
    beam(a, b, r, mat, 10)
    for p in (a, b):
        cyl(r * 0.62, 0.012, p, end, verts=10, rot=rot)
        cyl(r * 0.22, 0.016, p, "Madera_Osc", verts=6, rot=rot)
    if axis == "x": box((L * 0.96, 0.08, 0.008), (x, y - r * 0.6, z - r * 0.85), mat, rot=(0.6, 0, 0))
    else: box((0.08, L * 0.96, 0.008), (x - r * 0.6, y, z - r * 0.85), mat, rot=(0, -0.6, 0))

def folded_tunic(x, y, z, yaw, mat, rnd, s=1.0):
    """Una túnica doblada: el cuerpo chato, el doblez de arriba, el escote en V y una manga encima."""
    def build():
        o = box((0.44 * s, 0.34 * s, 0.052 * s), (0, 0, 0.026 * s), mat)
        bpy.ops.object.modifier_add(type="BEVEL"); o.modifiers[-1].width = 0.016 * s; o.modifiers[-1].segments = 1
        bpy.ops.object.modifier_apply(modifier=o.modifiers[-1].name)
        trim = "Tela_Marron" if mat.startswith("Lino") else "Lino"
        flat_h([(-0.075 * s, -0.172 * s), (0.075 * s, -0.172 * s), (0.0, -0.06 * s)], 0.0525 * s, "Lino_Sombra")   # el escote en V
        for sx in (-1, 1):   # el ribete del escote y las mangas dobladas hacia el medio
            bar((sx * 0.08 * s, -0.172 * s, 0.056 * s), (0.0, -0.058 * s, 0.056 * s), 0.014 * s, 0.008 * s, trim)
            bar((sx * 0.2 * s, -0.12 * s, 0.062 * s), (sx * 0.07 * s, 0.1 * s, 0.062 * s), 0.09 * s, 0.022 * s, mat)
        box((0.44 * s, 0.045 * s, 0.014 * s), (0, 0.15 * s, 0.058 * s), "Lino_Sombra" if mat.startswith("Lino") else mat)   # el ruedo doblado
    placed(build, (x, y, z), yaw)

def cutting_table(rnd):
    """La mesa de cortar (panel): la tela tendida que cae por el borde de adelante, un rollo al fondo,
    la tijera, la vara de medir, un molde cortado y el acerico."""
    tx, ty, th, tl, tw = SAS_TABLE
    table(tx, ty, th, tl, tw, rnd)
    box((0.58, tw + 0.02, 0.008), (tx + 0.08, ty, th + 0.004), "Lino")
    box((0.58, 0.008, 0.36), (tx + 0.08, ty - tw / 2 - 0.006, th - 0.17), "Lino", rot=(0.05, 0, 0))
    cloth_roll(tx - 0.38, ty + 0.18, th + 0.065, 0.42, 0.065, "Lino_Crudo", rnd)
    for a in (0.25, -0.15):   # la tijera
        box((0.2, 0.022, 0.008), (tx - 0.36, ty - 0.14, th + 0.012), "Hierro", rot=(0, 0, a))
    for dx in (-0.1, -0.08):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.025, minor_radius=0.007, major_segments=8, minor_segments=3, location=(tx - 0.36 + dx - 0.03, ty - 0.14 + (dx + 0.09) * 1.4, th + 0.012))
        act().data.materials.append(M("Hierro"))
    box((0.7, 0.035, 0.012), (tx + 0.42, ty + 0.2, th + 0.006), "Madera", rot=(0, 0, -0.08))   # la vara
    placed(lambda: flat_h([(0.0, 0.0), (0.16, 0.0), (0.2, 0.12), (0.06, 0.16), (-0.02, 0.08)], 0.0, "Tela_Ocre"), (tx + 0.3, ty - 0.2, th + 0.009), 0.4)   # un molde cortado
    o = ico(0.04, (tx + 0.5, ty - 0.05, th + 0.02), "Tela_Verde"); o.scale = (1.0, 1.0, 0.6)   # el acerico
    for k in range(3):
        beam((tx + 0.5 + 0.01 * k, ty - 0.05, th + 0.03), (tx + 0.49 + 0.02 * k, ty - 0.05 + 0.01 * k, th + 0.07), 0.003, "Hierro", 3)

def tailor_front(rnd):
    """Lo de la pared de adelante: los rollos parados a la derecha de la ventana y el banco con la ropa."""
    fy = SAS_Y - SAS_D / 2 - REV_T / 2
    for k, (mat, dx) in enumerate((("Lino", 0.0), ("Tela_Ocre", 0.2), ("Lino_Crudo", 0.38))):
        lean = 0.12 + 0.03 * k
        a = Vector((0.98 + dx * 0.8, fy - 0.16, 0.0)); b = a + Vector((0.0, math.sin(lean) * 0.95, math.cos(lean) * 0.95))
        beam(tuple(a), tuple(b), 0.065, mat, 9)
        cyl(0.04, 0.012, tuple(b), "Lino_Sombra", verts=8, rot=(-lean, 0, 0))
    bench(-1.62, -1.08, -1.75, 0.45, 0.32)   # el banco, a lo largo de X a la izquierda de la mesa
    folded_tunic(-1.48, -1.75, 0.45, 0.1, "Lino", rnd, s=0.8)
    folded_tunic(-1.48, -1.75, 0.495, -0.05, "Lino_Crudo", rnd, s=0.8)
    wicker((-1.2, -1.76, 0.45), 0.11, 0.09, 0.08, n=10)   # el costurero
    o = ico(0.05, (-1.2, -1.76, 0.52), "Tela_Ocre"); o.scale = (1.4, 1.0, 0.5)

def tailor_house(rnd, frame=False):
    def build():
        if frame:
            plaster_frame(SAS_W, SAS_D, SAS_H, rnd, SAS_DOOR, SAS_WIN)
            return
        plaster_house(SAS_W, SAS_D, SAS_H, rnd, SAS_DOOR, SAS_WIN)
    placed(build, (0.0, SAS_Y, 0.0))

def sastre():
    rnd = random.Random(231)
    trodden(rnd, -0.1, -1.8, 1.9, 0.85)
    tailor_house(rnd)
    cutting_table(rnd)
    mannequin(SAS_DUMMY[0], SAS_DUMMY[1], rnd)
    tailor_front(rnd)
    empty("Mesa", (SAS_STAND[0], SAS_STAND[1], 0.0))

def armazon_sastre():
    rnd = random.Random(232)
    trodden(rnd, -0.1, -1.8, 1.9, 0.85)
    tailor_house(rnd, frame=True)
    ladder((0.9, SAS_Y - SAS_D / 2 - 0.8, 0.0), (0.9, SAS_Y - SAS_D / 2 - 0.08, 2.1), 0.44, 6)
    o = cyl(0.3, 0.32, (-1.0, -1.65, 0.16), "Tabla_Osc", verts=10); cyl(0.27, 0.01, (-1.0, -1.65, 0.325), "Revoque", verts=10)   # la tina del revoque
    waiting_wood(SAS_W / 2 + 0.65, SAS_Y + 0.05, rnd, logs=False)

# ═══════════════════════════════════════════════════════════════════════════
#  EL ZAPATERO (panel COBBLER)
# ═══════════════════════════════════════════════════════════════════════════
#  La casita de revoque chica, la puerta en el hastial izquierdo; adelante, a la izquierda, un cuero
#  colgado en la pared, la ventana y a su derecha el par de zapatos colgados; delante, el banco de trabajo
#  (la horma con un zapato a medio hacer, el martillo, la lezna, recortes y un par terminado), el tronco con
#  el pie de hierro a la izquierda y los cueros enrollados contra el costado derecho.
ZAP_W, ZAP_D, ZAP_H = 2.8, 2.3, 1.95
ZAP_Y = 0.3
ZAP_DOOR = (-0.32, 0.4, 1.74)
ZAP_WIN = (0.05, 0.55, 0.92, 1.38)
ZAP_BENCH = (0.32, -1.5, 0.8, 1.1, 0.5)   # el banco de trabajo: x, y, alto, largo (X), ancho (Y)
ZAP_STAND = (0.32, -2.1)                  # donde se para el zapatero ("Mesa")

def boot(mat="Cuero", sole="Cuero_Osc", cuff="Cuero_Claro", s=1.0, low=False):
    """Una bota corta de cuero, parada, la punta hacia −Y y la suela en z = 0: la suela, el pie (un caño
    redondeado, chato abajo), la caña, el doblez claro de arriba, la boca oscura y la correa."""
    L, W = 0.27 * s, 0.1 * s
    pts = [(0.0, -0.5), (0.3, -0.46), (0.48, -0.3), (0.5, 0.05), (0.42, 0.38), (0.24, 0.5), (-0.24, 0.5), (-0.42, 0.38), (-0.5, 0.05), (-0.48, -0.3), (-0.3, -0.46)]
    ring_ = [(u * W, v * L) for (u, v) in pts]
    n = len(ring_)
    verts = [(x, y, 0.0) for x, y in ring_] + [(x, y, 0.022 * s) for x, y in ring_]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj("suela", verts, faces, sole); _fix_normals(o)
    ys = (0.1, 0.05, -0.03, -0.09, -0.12, -0.132)
    rs = (0.04, 0.046, 0.046, 0.036, 0.022, 0.008)
    tube([(0.0, y * s, 0.02 * s + r * s * 0.82) for y, r in zip(ys, rs)], [r * s for r in rs], mat, sides=7, sx=1.0, sy=0.82)
    if low:   # el zapato bajo (los colgados del panel): el talón cerrado y la boca oscura arriba
        cyl(0.047 * s, 0.05 * s, (0.0, 0.07 * s, 0.07 * s), mat, verts=8)
        o = cyl(0.04 * s, 0.006, (0.0, 0.04 * s, 0.096 * s), "Hueco", verts=8); o.scale = (0.85, 1.5, 1.0)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.046 * s, minor_radius=0.008 * s, major_segments=8, minor_segments=3, location=(0.0, 0.04 * s, 0.094 * s))
        t = act(); t.scale = (0.9, 1.45, 1.0); t.data.materials.append(M(cuff))
        return
    cyl(0.047 * s, 0.13 * s, (0.0, 0.07 * s, 0.1 * s), mat, verts=8)
    cyl(0.052 * s, 0.035 * s, (0.0, 0.07 * s, 0.165 * s), cuff, verts=8)
    cyl(0.036 * s, 0.006, (0.0, 0.07 * s, 0.183 * s), "Hueco", verts=8)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.049 * s, minor_radius=0.007 * s, major_segments=8, minor_segments=3, location=(0.0, 0.07 * s, 0.08 * s))
    act().data.materials.append(M(sole))

def shoe_last(s=1.0, mat="Horma"):
    """La horma de madera: el pie (un huevo largo y chato) con el tarugo del tobillo; la planta en z = 0,
    la punta hacia −Y."""
    f = ico(1.0, (0.0, -0.01 * s, 0.045 * s), mat); f.scale = (0.05 * s, 0.13 * s, 0.045 * s)
    cyl(0.038 * s, 0.07 * s, (0.0, 0.07 * s, 0.1 * s), mat, verts=7)
    box((0.06 * s, 0.03 * s, 0.012 * s), (0.0, 0.07 * s, 0.138 * s), "Madera_Osc")

def cobbler_jack(x, y, rnd):
    """El pie de zapatero: un tronco cortado con el pie de hierro clavado, la horma de hierro arriba con
    la planta hacia arriba, y un cuero tirado encima del tronco."""
    log_round(x, y, 0.2, 0.42, rnd)
    beam((x + 0.05, y, 0.41), (x + 0.05, y, 0.78), 0.022, "Hierro", 6)
    o = ico(1.0, (x + 0.05, y - 0.01, 0.81), "Hierro"); o.scale = (0.05, 0.12, 0.035)
    box((0.06, 0.18, 0.012), (x + 0.05, y - 0.01, 0.846), "Hierro")
    box((0.2, 0.26, 0.012), (x - 0.06, y + 0.02, 0.426), "Cuero_Claro", rot=(0.0, 0.05, 0.4))

def cobbler_bench(rnd):
    """El banco de trabajo: la mesa, la horma con un zapato a medio hacer, el martillo, la lezna, el
    carrete de hilo, recortes de cuero y un par terminado en la punta derecha."""
    tx, ty, th, tl, tw = ZAP_BENCH
    table(tx, ty, th, tl, tw, rnd)
    placed(lambda: shoe_last(1.1), (tx - 0.22, ty + 0.03, th), 0.35)
    def half_shoe():
        box((0.115, 0.2, 0.06), (0.0, -0.035, 0.055), "Cuero_Claro", rot=(0.12, 0, 0))
        box((0.12, 0.29, 0.02), (0.0, -0.005, 0.01), "Cuero_Osc")
    placed(half_shoe, (tx - 0.22, ty + 0.03, th), 0.35)
    beam((tx + 0.0, ty - 0.12, th + 0.016), (tx + 0.2, ty - 0.17, th + 0.016), 0.012, "Madera", 5)   # el martillo
    box((0.04, 0.09, 0.035), (tx + 0.205, ty - 0.17, th + 0.02), "Hierro", rot=(0, 0, -0.25))
    beam((tx - 0.02, ty + 0.16, th + 0.012), (tx + 0.12, ty + 0.15, th + 0.012), 0.012, "Madera_Osc", 5)   # la lezna
    beam((tx + 0.12, ty + 0.15, th + 0.012), (tx + 0.2, ty + 0.145, th + 0.012), 0.004, "Hierro", 4)
    cyl(0.03, 0.06, (tx + 0.08, ty + 0.03, th + 0.03), "Hilo", verts=8)
    cyl(0.038, 0.012, (tx + 0.08, ty + 0.03, th + 0.006), "Madera", verts=8)
    cyl(0.038, 0.012, (tx + 0.08, ty + 0.03, th + 0.066), "Madera", verts=8)
    for k, (dx, dy, a, sx, sy) in enumerate(((-0.02, -0.17, 0.4, 0.2, 0.13), (0.1, 0.18, -0.2, 0.16, 0.1), (-0.42, -0.15, 0.9, 0.12, 0.08))):
        box((sx, sy, 0.006), (tx + dx, ty + dy, th + 0.003 + 0.002 * k), ("Cuero", "Cuero_Claro", "Cuero_Osc")[k], rot=(0, 0, a))
    for dx in (-0.06, 0.06):
        placed(lambda: boot(s=1.0), (tx + 0.38 + dx, ty + 0.06, th), 0.1)

def hanging_boots(x, y, z, s=1.45):
    """Un par de zapatos colgados de un clavo (panel COBBLER): la suela contra la pared, la punta abajo
    y la boca hacia afuera, cada uno de su tiro de soga."""
    box((0.035, 0.09, 0.035), (x, y + 0.03, z), "Madera_Osc")
    for sx in (-1, 1):
        bx = x + sx * 0.085 * s
        beam((x, y - 0.012, z), (bx, y - 0.02, z - 0.07 * s), 0.005, "Soga", 4)
        # Rx(+90°): la punta (−Y) va abajo, la suela (−Z) contra la pared (+Y) y la boca hacia −Y
        placed(lambda: boot(s=s, low=True), (bx, y - 0.005, z - 0.17 * s), 0.0, tilt=(math.pi / 2, sx * 0.08))

def rolled_leathers(x, y, rnd, n=3):
    """Cueros enrollados parados contra la pared (un poco inclinados hacia +X: la pared del costado)."""
    for k in range(n):
        dy = k * 0.21
        mat = ("Cuero", "Cuero_Osc", "Cuero_Claro")[k % 3]
        lean = rnd.uniform(0.14, 0.22)
        a = Vector((x, y + dy, 0.0)); b = a + Vector((-math.sin(lean) * 0.75, rnd.uniform(-0.03, 0.03), math.cos(lean) * 0.75))
        beam(tuple(a), tuple(b), 0.085, mat, 8)
        cyl(0.05, 0.02, tuple(b), "Cuero_Osc", verts=8, rot=(0, -lean, 0))

def cobbler_house(rnd, frame=False):
    def build():
        if frame:
            plaster_frame(ZAP_W, ZAP_D, ZAP_H, rnd, ZAP_DOOR, ZAP_WIN)
            return
        plaster_house(ZAP_W, ZAP_D, ZAP_H, rnd, ZAP_DOOR, ZAP_WIN)
    placed(build, (0.0, ZAP_Y, 0.0))

def zapatero():
    rnd = random.Random(301)
    trodden(rnd, 0.0, -1.65, 1.6, 0.85)
    cobbler_house(rnd)
    cobbler_bench(rnd)
    cobbler_jack(-0.62, -1.42, rnd)
    fy = ZAP_Y - ZAP_D / 2 - REV_T / 2   # la cara de afuera de la pared de adelante
    hanging_boots(0.93, fy, 1.4)
    hide_shape(-0.72, fy - 0.03, 1.02, 0.62, 0.62, "Cuero", rnd)   # un cuero colgado en la pared
    box((0.04, 0.05, 0.04), (-0.72, fy - 0.02, 1.32), "Madera_Osc")
    rolled_leathers(ZAP_W / 2 + 0.28, -0.85, rnd)
    empty("Mesa", (ZAP_STAND[0], ZAP_STAND[1], 0.0))

def armazon_zapatero():
    rnd = random.Random(302)
    trodden(rnd, 0.0, -1.65, 1.6, 0.85)
    cobbler_house(rnd, frame=True)
    ladder((0.8, ZAP_Y - ZAP_D / 2 - 0.8, 0.0), (0.8, ZAP_Y - ZAP_D / 2 - 0.08, 2.05), 0.44, 6)
    log_round(-0.62, -1.42, 0.2, 0.42, rnd)   # el tronco del pie, ya puesto
    waiting_wood(ZAP_W / 2 + 0.6, ZAP_Y + 0.05, rnd, logs=False)

# ── Comunes de los armazones ────────────────────────────────────────────────
def hut_frame(W, D, H, pitch_deg, eave, rnd, ridge_x=True, posts_extra=()):
    """El armazón (como armazon_curandera): los postes de las esquinas (y `posts_extra`), las soleras, los
    jabalcones, los cabios en A con la cumbrera y dos listones en el agua de adelante."""
    pitch = math.radians(pitch_deg)
    posts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2)] + list(posts_extra)
    for (x, y) in posts:
        beam((x, y, 0.0), (x, y, H), 0.075, "Madera", 6)
    for (a, b) in (((-W / 2, -D / 2), (W / 2, -D / 2)), ((-W / 2, D / 2), (W / 2, D / 2)), ((-W / 2, -D / 2), (-W / 2, D / 2)), ((W / 2, -D / 2), (W / 2, D / 2))):
        beam((a[0], a[1], H), (b[0], b[1], H), 0.08, "Madera_Osc", 6)
    for (x, y) in posts[:4]:   # los jabalcones de las esquinas
        sx = 1 if x < 0 else -1; sy = 1 if y < 0 else -1
        beam((x, y, H - 0.55), (x + sx * 0.5, y, H - 0.04), 0.035, "Madera", 5)
        beam((x, y, H - 0.55), (x, y + sy * 0.5, H - 0.04), 0.035, "Madera", 5)
    ridge = H + (D / 2) * math.tan(pitch)
    n = max(3, int(round(W / 0.8)) + 1)
    for k in range(n):
        x = -W / 2 + k * W / (n - 1)
        for s in (-1, 1):
            beam((x, s * (D / 2 + eave * 0.6), H - eave * 0.6 * math.tan(pitch)), (x, 0, ridge), 0.055, "Madera", 6)
    beam((-W / 2 - 0.3, 0, ridge), (W / 2 + 0.3, 0, ridge), 0.065, "Madera_Osc", 6)
    for k in range(2):   # dos listones en el agua de adelante (donde va la paja)
        z = H + 0.3 + k * 0.4
        y = -(D / 2 - (z - H) / math.tan(pitch))
        beam((-W / 2 - 0.22, y, z), (W / 2 + 0.22, y, z), 0.032, "Madera", 5)
    return ridge

def waiting_wood(x, y, rnd, logs=True, boards=True, yaw=0.0):
    """Lo que espera en la obra: tres troncos apilados (a lo largo de Y) y unas tablas al lado."""
    def build():
        if logs:
            for (dx, z) in ((0.0, 0.12), (0.25, 0.12), (0.125, 0.33)):
                log_y(-0.75, 0.75, dx, z, 0.12, rnd)
        if boards:
            for k in range(3):
                box((0.2, 1.3, 0.045), ((0.6 if logs else 0.0) + k * 0.03, 0.05 * k, 0.025 + 0.045 * k), "Tabla" if k % 2 else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.08, 0.08)))
    placed(build, (x, y, 0.0), yaw)

# ═══════════════════════════════════════════════════════════════════════════
#  Las pilas (Capa_00 … Capa_05 sobre su "Base", como pila_abrigo)
# ═══════════════════════════════════════════════════════════════════════════
class Heap:
    """Lo apilado hasta ahora, como círculos con su alto: lo nuevo se apoya en lo más alto que tenga
    debajo (de salmar_curandera.py: una capa nunca flota sobre las de abajo)."""
    def __init__(self, floor): self.items = []; self.floor = floor
    def base(self, x, y, r):
        z = self.floor
        for (ix, iy, ir, top) in self.items:
            if math.hypot(x - ix, y - iy) < (r + ir) * 0.8: z = max(z, top)
        return z
    def put(self, x, y, r, h, sink=0.02):
        z = self.base(x, y, r)
        if z > self.floor + 0.001: z -= sink
        self.items.append((x, y, r, z + h))
        return z

def pallet(w, d):
    """La tarima de tablas (de salmar_campamento.py)."""
    for k in range(5):
        box((w, d / 5 - 0.03, 0.04), (0, -d / 2 + (k + 0.5) * d / 5, 0.07), "Madera" if k % 2 else "Madera_Osc")
    for x in (-w / 2 + 0.08, 0.0, w / 2 - 0.08):
        box((0.1, d, 0.05), (0, 0, 0.025), "Madera_Osc")

def flour_sack(x, y, z, yaw, rnd, mat="Saco_Harina"):
    """Una bolsa de harina acostada (la boca hacia −Y, atada), blanca de lino, con harina en la boca."""
    def build():
        o = ico(1.0, (0, 0, 0), mat, sub=2)   # el cuerpo: una almohada facetada, chata abajo
        for v in o.data.vertices:
            v.co.z = max(v.co.z, -0.62) * (1.0 if v.co.z > 0 else 0.9)
            v.co.y *= 1.0 + 0.12 * (1.0 - abs(v.co.z))
            v.co.x *= rnd.uniform(0.97, 1.03)
        o.scale = (0.155, 0.235, 0.12); o.location = (0, 0, 0.118 * 0.62 + 0.002)
        cyl(0.05, 0.07, (0, -0.255, 0.085), mat, verts=7, rot=(math.pi / 2, 0, 0))              # el cuello
        bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.013, major_segments=8, minor_segments=3, location=(0, -0.27, 0.085), rotation=(math.pi / 2, 0, 0))
        act().data.materials.append(M("Soga"))
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=0.035, radius2=0.085, depth=0.08, location=(0, -0.32, 0.085), rotation=(math.pi / 2, 0, 0))
        act().data.materials.append(M(mat))                                                           # la boca atada, abierta en flor
        o = ico(0.06, (0.02, -0.12, 0.205), "Harina"); o.scale = (1.3, 1.0, 0.18)                    # harina encima
    placed(build, (x, y, z), yaw)

def pila_harina():
    """Las bolsas de harina sobre una tarima ("Base"): tres abajo (Capa_00…02), dos encima en las
    canaletas (03, 04) y una arriba (05)."""
    rnd = random.Random(241)
    pallet(1.04, 0.62)
    z0 = 0.095
    spots = ((-0.32, z0, "Saco_Harina"), (0.0, z0, "Saco_Harina_Osc"), (0.32, z0, "Saco_Harina"),
             (-0.16, z0 + 0.175, "Saco_Harina_Osc"), (0.16, z0 + 0.175, "Saco_Harina"), (0.0, z0 + 0.35, "Saco_Harina"))
    for k, (x, z, mat) in enumerate(spots):
        named("Capa_%02d" % k, lambda x=x, z=z, mat=mat: flour_sack(x, rnd.uniform(-0.02, 0.02), z, rnd.uniform(-0.06, 0.06), rnd, mat))
    o = ico(1.0, (0.3, -0.4, 0.0), "Harina"); o.scale = (0.16, 0.1, 0.025)   # harina volcada al pie

def pila_pan():
    """Las hogazas en un canasto bajo y ancho ("Base"): seis abajo (dos por capa: Capa_00…02) y encima,
    en los huecos, Capa_03…05."""
    rnd = random.Random(251)
    wicker((0.0, 0.0, 0.0), 0.44, 0.32, 0.15, n=16, handles=True)
    heap = Heap(0.025)
    r, h = 0.105, 0.085
    spots = (((-0.24, -0.1), (-0.24, 0.11)), ((0.0, -0.11), (0.0, 0.1)), ((0.24, -0.1), (0.24, 0.11)),
             ((-0.12, 0.0), (-0.13, -0.17)), ((0.12, 0.0), (0.13, 0.16)), ((0.0, -0.02), (0.02, 0.17)))
    for k, pair in enumerate(spots):
        def layer(pair=pair, k=k):
            for j, (x, y) in enumerate(pair):
                if k >= 3 and j == 1 and k != 5: continue   # las de arriba, de a una (salvo la última)
                x += rnd.uniform(-0.015, 0.015); y += rnd.uniform(-0.015, 0.015)
                z = heap.put(x, y, r, h * 0.9, sink=0.035)
                tilt = (0.0, 0.0) if k < 3 else (rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25))
                placed(lambda: loaf(r, h, 1.0, "Pan" if (k + j) % 3 else "Pan_Osc", cuts=1), (x, y, z), rnd.uniform(0, math.tau), tilt=tilt)
        named("Capa_%02d" % k, layer)

def pila_tela():
    """Los rollos de lino acostados (a lo largo de Y: las caras con la espiral al frente) sobre dos
    calzas ("Base"): tres abajo (Capa_00…02), dos encima (03, 04) y uno arriba (05)."""
    rnd = random.Random(261)
    for y in (-0.24, 0.24):
        box((0.7, 0.1, 0.06), (0.0, y, 0.03), "Madera_Osc")
        for sx in (-1, 1): box((0.06, 0.1, 0.05), (sx * 0.33, y, 0.085), "Madera_Osc")
    r = 0.095; z0 = 0.06 + r
    dz = math.sqrt((2 * r) ** 2 - r ** 2) - 0.004
    spots = ((-0.2, z0, "Lino"), (0.0, z0, "Lino_Crudo"), (0.2, z0, "Lino"),
             (-0.1, z0 + dz, "Lino_Crudo"), (0.1, z0 + dz, "Lino"), (0.0, z0 + 2 * dz, "Lino_Crudo"))
    for k, (x, z, mat) in enumerate(spots):
        named("Capa_%02d" % k, lambda x=x, z=z, mat=mat: cloth_roll(x, rnd.uniform(-0.03, 0.03), z, 0.62, r, mat, rnd, axis="y"))

def pila_ropa():
    """Túnicas de lino dobladas, apiladas sobre dos tablitas ("Base"), Capa_00 … 05 (como pila_abrigo)."""
    rnd = random.Random(271)
    for sx in (-0.17, 0.17):
        box((0.1, 0.5, 0.06), (sx, 0.0, 0.03), "Tabla_Osc")
    for k in range(6):
        mat = ("Lino", "Lino_Crudo", "Lino", "Lino_Crudo", "Lino", "Lino_Crudo")[k]
        named("Capa_%02d" % k, lambda k=k, mat=mat: folded_tunic(rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), 0.06 + k * 0.068, rnd.uniform(-0.2, 0.2), mat, rnd))

def pila_zapatos():
    """Un estante bajo de dos pisos ("Base") con los pares: Capa_00…02 en el de abajo (de izquierda a
    derecha) y Capa_03…05 en el de arriba."""
    rnd = random.Random(311)
    Wd, Dp = 0.78, 0.34
    for sx in (-1, 1):
        box((0.04, Dp, 0.5), (sx * (Wd / 2 + 0.02), 0.0, 0.25), "Tabla_Osc")
    for z in (0.04, 0.3):
        box((Wd, Dp, 0.03), (0.0, 0.0, z), "Tabla" if z < 0.1 else "Tabla_Media")
    box((Wd + 0.08, 0.03, 0.06), (0.0, Dp / 2 - 0.015, 0.49), "Tabla_Osc")
    for k in range(6):
        z = 0.055 if k < 3 else 0.315
        x = (-0.25, 0.0, 0.25)[k % 3]
        mats = (("Cuero", "Cuero_Osc", "Cuero_Claro"), ("Cuero_Osc", "Cuero_Osc", "Cuero"), ("Cuero_Claro", "Cuero_Osc", "Cuero"))[k % 3]
        def pair(x=x, z=z, mats=mats):
            for dx in (-0.055, 0.055):
                placed(lambda: boot(mats[0], mats[1], mats[2], s=0.92), (x + dx, rnd.uniform(-0.02, 0.01), z), rnd.uniform(-0.12, 0.12))
        named("Capa_%02d" % k, pair)

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar, medir
# ═══════════════════════════════════════════════════════════════════════════
PIECES = {"molino": molino, "armazon_molino": armazon_molino, "panaderia": panaderia, "armazon_panaderia": armazon_panaderia,
          "tejedor": tejedor, "armazon_tejedor": armazon_tejedor, "sastre": sastre, "armazon_sastre": armazon_sastre,
          "zapatero": zapatero, "armazon_zapatero": armazon_zapatero,
          "pila_harina": pila_harina, "pila_pan": pila_pan, "pila_tela": pila_tela, "pila_ropa": pila_ropa, "pila_zapatos": pila_zapatos}
KEEP = ("Capa_",)

# Lo que el juego necesita de cada taller, en Blender (x, y): el radio, el rectángulo sólido (ancho X,
# fondo Y, su centro), el medio del puesto de trabajo, la parada ("Mesa") y la pila sugerida.
# El sólido de los galpones abiertos (molino, tejedor) deja afuera lo de adelante, por donde entra el
# que trabaja (como el de la curtiduría).
def _solid(x0, x1, y0, y1): return {"solido": (x1 - x0, y1 - y0), "solido_c": ((x0 + x1) / 2, (y0 + y1) / 2)}
_RV = REV_T / 2 + 0.07   # lo que sale la casita de revoque de su eje: la pared, el zócalo y los postes
INFO = {
    "molino": dict(radio=2.3, puesto=MOL_Q, mesa=MOL_STAND, pila=(2.35, 0.3),
                   **_solid(-MOL_W / 2 - 0.24, MOL_W / 2 + 0.24, MOL_Q[1], MOL_Y + MOL_D / 2 + 0.24)),
    "panaderia": dict(radio=2.8, puesto=PAN_TABLE[:2], mesa=PAN_STAND, pila=(-3.05, -0.95),
                      **_solid(PAN_X - PAN_W / 2 - 0.24, OVEN[0] + OVEN[2] + 0.11, OVEN[1] - 0.12 - OVEN[2] - 0.21, PAN_Y + PAN_D / 2 + 0.24)),
    "tejedor": dict(radio=2.3, puesto=LOOM, mesa=TEJ_STAND, pila=(-2.35, 0.4),
                    **_solid(-TEJ_W / 2 - 0.2, TEJ_W / 2 + 0.2, TEJ_Y - 0.15, TEJ_Y + TEJ_D / 2 + 0.11)),
    "sastre": dict(radio=2.2, puesto=SAS_TABLE[:2], mesa=SAS_STAND, pila=(2.45, 0.4),
                   **_solid(-SAS_W / 2 - _RV, SAS_W / 2 + _RV, SAS_Y - SAS_D / 2 - _RV, SAS_Y + SAS_D / 2 + _RV)),
    "zapatero": dict(radio=2.0, puesto=ZAP_BENCH[:2], mesa=ZAP_STAND, pila=(2.4, 0.5),
                     **_solid(-ZAP_W / 2 - _RV, ZAP_W / 2 + _RV, ZAP_Y - ZAP_D / 2 - _RV, ZAP_Y + ZAP_D / 2 + _RV)),
}
SOLID_PAD = 0.5          # lo que el juego agrega alrededor del sólido (Sites.SOLID_PAD)
PILE_FOOT = (0.9, 0.6)   # lo que ocupa una pila, más o menos
USE_AHEAD = 1.7          # dónde se para el que usa la pila: adelante (+Z de Godot = −Y de Blender)

def inside_rect(p, c, w, d, pad):
    return abs(p[0] - c[0]) < w / 2 + pad and abs(p[1] - c[1]) < d / 2 + pad

def check(name):
    """Avisa si la Mesa, la pila o su punto de uso caen adentro del sólido con su margen."""
    i = INFO.get(name)
    if not i: return
    c, (w, d) = i["solido_c"], i["solido"]
    pile = i["pila"]; use = (pile[0], pile[1] - USE_AHEAD)
    for lbl, p, pad in (("la Mesa", i["mesa"], SOLID_PAD), ("la pila", pile, PILE_FOOT[0] / 2 + 0.1), ("el uso de la pila", use, SOLID_PAD)):
        if inside_rect(p, c, w, d, pad): print("AVISO:", name, lbl, "cae en el sólido con su margen:", p)
    gap = abs(i["mesa"][1] - c[1]) - d / 2 - SOLID_PAD
    print("  %s: la Mesa queda a %.2f m del sólido con su margen" % (name, gap))

def finalize(name):
    """Junta todo en una malla por nombre: la pieza y aparte las capas de las pilas ("Capa_NN"); en la
    pila, el resto se llama "Base". Los vacíos ("Mesa") quedan como están."""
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
        if p.name != key and p.name != "Base": print("AVISO: el nodo", key, "quedó como", p.name)
    for o in bpy.context.scene.objects:
        if o.type == "EMPTY" and "." in o.name: print("AVISO: el vacío", o.name, "tiene sufijo")
    caps = sorted(o.name for o in bpy.context.scene.objects if o.name.startswith("Capa_"))
    if name.startswith("pila_") and caps != ["Capa_%02d" % k for k in range(6)]: print("AVISO: las capas de", name, "son", caps)
    print("TALLERES", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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

def disk(x, y, r, z, mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=r, depth=0.02, location=(x, y, z)); m = act(); m.data.materials.append(mat)
    return m

def ring(x, y, r, z, mat, n=48, t=0.03):
    marks = []
    for k in range(n):
        a0, a1 = k * math.tau / n, (k + 1) * math.tau / n
        p0 = Vector((x + math.cos(a0) * r, y + math.sin(a0) * r, z)); p1 = Vector((x + math.cos(a1) * r, y + math.sin(a1) * r, z))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2); m = act()
        m.scale = ((p1 - p0).length, t, 0.02); m.rotation_euler = (0, 0, math.atan2(p1.y - p0.y, p1.x - p0.x)); m.data.materials.append(mat); marks.append(m)
    return marks

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name); report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if name.startswith("pila_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), lens=60, res=(900, 900), margin=1.1)
        shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), lens=60, res=(900, 900), margin=1.1)
        caps = sorted([o for o in objs if o.name.startswith("Capa_")], key=lambda o: o.name)
        for k in (1, 3):
            for j, o in enumerate(caps): o.hide_render = j >= k
            shoot(os.path.join(SHOTS, "%s_%dcapas.png" % (name, k)), meshes, (0.85, -1.15, 0.75), lens=60, res=(900, 900), margin=1.1)
        for o in caps: o.hide_render = False
        return
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_ref.png"), meshes, (-0.95, -1.0, 0.8), margin=0.9)   # como la referencia (fase14/talleres_y_casa.jpg): desde adelante a la izquierda
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.32))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    i = INFO.get(name)
    if i:
        # Arriba, ortográfica: el sólido (rojo) y su margen (naranja), la pila (azul) y su punto de uso
        # (celeste), la Mesa (verde), el puesto (amarillo) y el radio (blanco). Solo en la foto.
        red, ora, blue, cyan, grn, yel, wht = (marker_mat(n, c) for n, c in (("R", (1, 0.05, 0.05)), ("O", (1, 0.5, 0.05)), ("A", (0.1, 0.3, 1.0)), ("C", (0.1, 0.9, 1.0)), ("G", (0.1, 1.0, 0.2)), ("Y", (1.0, 0.85, 0.05)), ("B", (1, 1, 1))))
        z = 5.0
        (cx, cy), (w, d) = i["solido_c"], i["solido"]
        marks = outline(cx, cy, w, d, z, red) + outline(cx, cy, w + 2 * SOLID_PAD, d + 2 * SOLID_PAD, z, ora, t=0.025)
        px, py = i["pila"]
        marks += outline(px, py, PILE_FOOT[0], PILE_FOOT[1], z, blue) + [disk(px, py - USE_AHEAD, 0.12, z, cyan)]
        marks += [disk(i["mesa"][0], i["mesa"][1], 0.15, z, grn), disk(i["puesto"][0], i["puesto"][1], 0.08, z, yel)]
        marks += ring(0.0, 0.0, i["radio"], z, wht)
        shoot(os.path.join(SHOTS, name + "_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1100, 1100), margin=1.05,
              target=(0.0, 0.0, 0.0))
        for m in marks: bpy.data.objects.remove(m)

def render_together():
    """Los cinco talleres al lado de la choza, con la cámara del juego (y de tres cuartos)."""
    reset(); stage()
    folder = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    objs = []
    for k, n in enumerate(("choza", "molino", "panaderia", "tejedor", "sastre", "zapatero")):
        f = OUT if os.path.exists(os.path.join(OUT, n + ".glb")) else folder
        if os.path.exists(os.path.join(f, n + ".glb")):
            objs += load(n, folder=f, offset=(-14.0 + k * 6.2 + (0.0 if k else -0.8), 0.0, 0.0))
    meshes = [o for o in objs if o.type == "MESH"]
    if meshes:
        shoot(os.path.join(SHOTS, "talleres_juntos_juego.png"), meshes, (0.0, -1.0, 1.0), res=(2000, 700), margin=0.36)
        shoot(os.path.join(SHOTS, "talleres_juntos_34.png"), meshes, (0.55, -1.15, 0.6), res=(1800, 900), margin=0.5)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); fn(); finalize(n)
    check(n)
    done.append(n)
if RENDER or RENDER_ONLY:
    for n in done: render_piece(n)
if TOGETHER:
    render_together()
for n in done:
    i = INFO.get(n)
    if not i: continue
    print("GODOT %s: radio %.1f · solido [%.2f, %.2f] · solido_c [%.2f, %.2f] · Mesa (%.2f, 0, %.2f) · puesto (%.2f, 0, %.2f) · pila (%.2f, 0, %.2f)"
          % (n, i["radio"], i["solido"][0], i["solido"][1], i["solido_c"][0], -i["solido_c"][1], i["mesa"][0], -i["mesa"][1],
             i["puesto"][0], -i["puesto"][1], i["pila"][0], -i["pila"][1]))
