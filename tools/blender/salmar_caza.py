# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la caza (fase 12; docs/referencias/fase12/caza_1_cazador.jpg, caza_2_cuero_ropa.jpg y
#  amenazas_3_lobos.jpg)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_caza.py -- <carpeta_salida> [render] [pieza …]
#
#  Una sola carpeta de salida por corrida: las obras y las pilas van a assets/buildings/salmar/ y
#  los objetos a assets/props/, así que se corre dos veces con el filtro de piezas:
#    … -- assets/buildings/salmar cazador armazon_cazador pila_carne pila_piel guarida_lobo
#    … -- assets/props arco arco_tenso carcaj flecha cuchillo
#  Con `render`, las fotos de cada pieza (sacadas del glb ya exportado, de tres cuartos y de frente)
#  van a /tmp/salmar_caza_render/ (nunca a la carpeta de salida).
#
#  - cazador:          la cabaña del cazador (panel HUNTER'S LODGE): de troncos, techo de paja en
#                      hileras, la cabeza de ciervo con sus astas en la punta del hastial del frente
#                      (la puerta) y un cráneo con astas sobre la puerta; al costado derecho el alero
#                      de tablas con la mesa de carnear ("Mesa": carne y cuchillo encima) y un barril;
#                      adelante a la derecha el secadero (dos caballetes en A y el palo: "Secadero")
#                      con las tiras de carne en tres niveles ("Nivel_carne_1/2/3", que el juego
#                      prende según lo que hay) sobre el fuego de piedras ("Fuego": un vacío en el
#                      centro, para el humo). La pila de pieles y la de carne las pone el juego.
#  - armazon_cazador:  la cabaña a medio hacer (la etapa intermedia del panel): soleras, dos hiladas,
#                      postes, cabios en A, la cumbrera, los postes del alero y algunas tablas, con
#                      el mismo contorno que la terminada (comparten las constantes CAZ_*)
#  - pila_carne:       trozos, piernas, costillar y bifes sobre un cuero en el suelo (Capa_00 … 05)
#  - pila_piel:        pieles dobladas apiladas sobre dos tablitas (Capa_00 … 05)
#  - guarida_lobo:     la guarida (panel WOLF DEN): rocas grises facetadas con la boca negra mirando
#                      a −Y, huesos y piedritas en la tierra pisada; "Boca" (vacío) en la entrada
#  - revolcadero:      el lugar del jabalí (12c-2, panel BOAR de la referencia 3): el barro con un charco
#                      en el medio, la tierra hozada alrededor en terrones, la cama de ramas y hojas secas
#                      atrás (+Y) y un tronco caído al costado con la corteza pelada y embarrada donde se
#                      rascan. Bajo, casi a ras del suelo: entre los árboles se ve el barro, no un edificio
#  - arco / arco_tenso: el arco del cazador, el agarre en el origen, a lo largo de Z, la cuerda
#                      hacia −Y (en reposo y tirada 0,5 m hacia atrás: mismas palas, más curvadas)
#  - carcaj:           el carcaj de cuero con siete flechas; el origen arriba (la boca), cuelga hacia −Z
#  - flecha:           una flecha de 0,75 m a lo largo de Y, la punta hacia −Y, el origen en el medio
#  - cuchillo:         el cuchillo de carnear (0,32 m): el mango en el origen y la hoja hacia +Y, el
#                      filo hacia −Z (la convención de salmar_armas.py)
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_obras.py y salmar_campamento.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
SHOTS = "/tmp/salmar_caza_render"
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24), "Agua": (0.30, 0.58, 0.78),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18), "Poste": (0.40, 0.27, 0.16),
    "Hoja": (0.30, 0.52, 0.18),
    # la caza
    "Carne": (0.70, 0.19, 0.18), "Carne_Osc": (0.52, 0.12, 0.13), "Carne_Seca": (0.46, 0.14, 0.18),
    "Grasa": (0.94, 0.82, 0.72), "Veta": (0.88, 0.56, 0.52), "Hueso": (0.90, 0.86, 0.74), "Asta": (0.78, 0.66, 0.48),
    "Ciervo": (0.55, 0.32, 0.17), "Ciervo_Claro": (0.70, 0.50, 0.32), "Nariz": (0.12, 0.09, 0.08),
    "Cuero": (0.46, 0.29, 0.16), "Cuero_Osc": (0.32, 0.19, 0.10), "Cuero_Claro": (0.60, 0.41, 0.24),
    "Piel": (0.74, 0.55, 0.36), "Piel_Clara": (0.86, 0.72, 0.52), "Piel_Osc": (0.58, 0.40, 0.25), "Piel_Borde": (0.42, 0.28, 0.17),
    "Pelaje": (0.45, 0.34, 0.25), "Pelaje_Osc": (0.30, 0.22, 0.16),
    "Brasa": (0.95, 0.42, 0.10), "Ceniza": (0.34, 0.32, 0.30), "Carbon": (0.12, 0.10, 0.09),
    "Roca": (0.46, 0.48, 0.54), "Roca_Clara": (0.57, 0.59, 0.65), "Roca_Osc": (0.34, 0.36, 0.42),
    "Boca": (0.012, 0.011, 0.012), "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Arco": (0.56, 0.36, 0.18), "Arco_Osc": (0.40, 0.25, 0.12), "Cuerda": (0.90, 0.86, 0.74),
    "Pluma": (0.93, 0.91, 0.86), "Pluma_Roja": (0.72, 0.24, 0.16), "Pluma_Gris": (0.52, 0.52, 0.54),
    "Punta": (0.42, 0.42, 0.44), "Acero": (0.72, 0.74, 0.78), "Filo": (0.88, 0.89, 0.91),
    # el revolcadero (12c-2)
    "Barro": (0.25, 0.19, 0.14), "Barro_Mojado": (0.17, 0.13, 0.10), "Charco": (0.22, 0.20, 0.16),
    "Hojarasca": (0.62, 0.43, 0.20), "Hojarasca_Osc": (0.45, 0.30, 0.14), "Rama_Seca": (0.50, 0.38, 0.25),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Acero": (0.35, 0.8), "Filo": (0.3, 0.8), "Punta": (0.5, 0.6), "Hierro": (0.6, 0.5),
          "Carne": (0.6, 0.0), "Carne_Osc": (0.6, 0.0), "Grasa": (0.6, 0.0), "Boca": (1.0, 0.0),
          "Barro_Mojado": (0.45, 0.0), "Charco": (0.12, 0.0)}
GLOW = {"Brasa": 1.6}
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    rough, metal = FINISH.get(n, (0.9, 0.0))
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if n == "Boca":   # lo hondo de la cueva: que no le saque brillo ni el sol
        b.inputs["Specular IOR Level"].default_value = 0.0
    if n in GLOW:     # las brasas del fuego del secadero
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
        b.inputs["Emission Strength"].default_value = GLOW[n]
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
    """Un caño facetado que sigue la polilínea `pts` con un radio por punto (o uno solo): la sección
    se aplasta con `sx` (hacia `ref`) y `sy`. Para el arco, las astas, la cuerda y los huesos."""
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

def placed(fn, loc=(0, 0, 0), yaw=0.0, tilt=(0.0, 0.0)):
    """Arma algo con `fn` alrededor del origen y lo lleva a `loc`, girado `yaw` (sobre Z) e inclinado
    `tilt` (sobre X y sobre Y). Devuelve lo que devuelva `fn`."""
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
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

def log_gables(W, D, top, r, rnd, pitch_deg=40, inset=0.25):
    """Los hastiales de troncos cada vez más cortos, adelante y atrás."""
    pitch = math.radians(pitch_deg); step = 2 * r - 0.02; j = 0
    while True:
        h = r + j * step
        half = W / 2 - h / math.tan(pitch)
        if half < inset: break
        for y in (-D / 2, D / 2): log_x(-half, half, y, top + h, r, rnd)
        j += 1

def thatch_gable(W, D, top, pitch_deg, rnd, rows=6, eave_out=0.5, over=0.45):
    """El techo de paja a dos aguas de las casas grandes (el de la granja): hileras escalonadas como
    tejas, cada una con su fleco más oscuro abajo, el borde del alero desparejo y la cumbrera."""
    pitch = math.radians(pitch_deg)
    over_y = D / 2 + over
    ridge = top + (W / 2) * math.tan(pitch) + 0.12
    run = (W / 2 + eave_out) / math.cos(pitch)
    for sgn in (-1, 1):
        for k in range(rows):
            t0 = k / rows; t1 = (k + 1.25) / rows; mid = (t0 + t1) / 2
            x = sgn * mid * run * math.cos(pitch)
            z = ridge - mid * run * math.sin(pitch) + 0.06 * (k % 2)
            nb = 14
            for b in range(nb):
                y = -over_y + (b + 0.5) * (2 * over_y / nb)
                dl = rnd.uniform(-0.06, 0.08)
                box(((t1 - t0) * run + dl, 2 * over_y / nb + 0.03, 0.2 + rnd.uniform(-0.03, 0.04)), (x + sgn * dl * 0.5 * math.cos(pitch), y, z + rnd.uniform(-0.025, 0.025) - dl * 0.5 * math.sin(pitch)),
                    "Paja" if (k + (b % 7 == 3)) % 2 == 0 else "Paja_Osc", rot=(rnd.uniform(-0.03, 0.03), sgn * pitch, rnd.uniform(-0.02, 0.02)))
            if k < rows - 1:   # el fleco de la hilera: manojos de largo desparejo
                te = t1 - 0.02
                for b in range(12):
                    y = -over_y + (b + 0.5) * (2 * over_y / 12)
                    box((0.14, 2 * over_y / 12 + 0.01, 0.07), (sgn * te * run * math.cos(pitch), y, ridge - te * run * math.sin(pitch) + 0.06 * (k % 2) + 0.12 + rnd.uniform(-0.02, 0.02)),
                        "Paja_Lomo", rot=(0, sgn * pitch, 0))
        for k in range(12):   # el borde del alero, cortado desparejo
            y = -over_y + (k + 0.5) * (2 * over_y / 12)
            xe = sgn * (W / 2 + eave_out - 0.05)
            ze = ridge - run * math.sin(pitch) + 0.02 + rnd.uniform(-0.04, 0.04)
            box((0.3, 2 * over_y / 12 + 0.02, 0.16), (xe, y, ze), "Paja_Lomo", rot=(0, sgn * pitch, 0))
    box((0.42, 2 * over_y + 0.1, 0.26), (0, 0, ridge + 0.1), "Paja_Lomo")
    return ridge

def ladder(foot, top, width, rungs):
    fx, fy, fz = foot; tx, ty, tz = top
    for dx in (-width / 2, width / 2):
        beam((fx + dx, fy, fz), (tx + dx, ty, tz), 0.04, "Madera_Osc", 6)
    for k in range(1, rungs + 1):
        t = k / (rungs + 1)
        y = fy + (ty - fy) * t; z = fz + (tz - fz) * t
        beam((fx - width / 2, y, z), (fx + width / 2, y, z), 0.03, "Madera", 6)

def barrel(loc, r=0.27, h=0.62):
    x, y, z = loc
    cyl(r, h, (x, y, z + h / 2), "Madera_Osc", verts=10)
    for dz in (0.1, h - 0.1):
        cyl(r + 0.012, 0.04, (x, y, z + dz), "Hierro", verts=10)
    cyl(r - 0.03, 0.03, (x, y, z + h - 0.005), "Tabla_Media", verts=10)   # la tapa

# ── La carne, los cueros y los huesos ───────────────────────────────────────
def steak(s=1.0, bone=True):
    """Un bife (BRINGING IT HOME): la carne roja con el borde de grasa y el hueso; alto 0,045·s."""
    o = cyl(0.12 * s, 0.035 * s, (0, 0, 0.0175 * s), "Grasa", verts=9); o.scale = (1.3, 1.0, 1.0)
    o = cyl(0.104 * s, 0.04 * s, (0.006 * s, 0.004 * s, 0.022 * s), "Carne", verts=9); o.scale = (1.28, 0.93, 1.0)
    if bone: cyl(0.022 * s, 0.043 * s, (-0.06 * s, 0.02 * s, 0.022 * s), "Hueso", verts=6)
    return 0.045 * s

def chunk(rnd, s=1.0):
    """Un trozo de carne facetado con su capa de grasa; alto ~0,16·s."""
    o = ico(0.11 * s, (0, 0, 0.08 * s), "Carne")
    for v in o.data.vertices: v.co *= rnd.uniform(0.85, 1.1)
    o.scale = (1.3, 1.0, 0.72)
    g = ico(0.085 * s, (0.035 * s, -0.02 * s, 0.11 * s), "Grasa"); g.scale = (1.2, 0.95, 0.45)
    return 0.155 * s

def haunch(rnd, s=1.0):
    """Una pierna (pernil): el muslo grande con su grasa, la caña que se angosta y el hueso con la
    articulación asomando; a lo largo de +X, alto ~0,2·s."""
    o = ico(0.13 * s, (0, 0, 0.1 * s), "Carne")
    for v in o.data.vertices: v.co *= rnd.uniform(0.9, 1.08)
    o.scale = (1.45, 1.0, 0.78)
    g = ico(0.1 * s, (-0.1 * s, 0.0, 0.1 * s), "Grasa"); g.scale = (0.75, 0.95, 0.75)   # la grasa de la punta gruesa
    tube([(0.14 * s, 0, 0.09 * s), (0.25 * s, 0, 0.075 * s), (0.34 * s, 0, 0.065 * s)], [0.07 * s, 0.05 * s, 0.038 * s], "Carne_Osc", sides=7)
    tube([(0.33 * s, 0, 0.065 * s), (0.43 * s, 0, 0.06 * s)], [0.022 * s, 0.02 * s], "Hueso", sides=6)
    ico(0.032 * s, (0.445 * s, 0, 0.06 * s), "Hueso").scale = (0.8, 1.25, 1.0)
    return 0.2 * s

def ribs(rnd, s=1.0):
    """Un costillar: la plancha de carne con las costillas marcadas arriba, claras, que asoman de un
    lado; alto ~0,08·s."""
    box((0.34 * s, 0.22 * s, 0.05 * s), (0, 0, 0.03 * s), "Carne_Osc")
    for k in range(6):
        x = -0.14 * s + k * 0.056 * s
        box((0.034 * s, 0.2 * s, 0.03 * s), (x, -0.005 * s, 0.062 * s), "Carne")   # la carne entre costilla y costilla
        tube([(x + 0.028 * s, -0.1 * s, 0.058 * s), (x + 0.03 * s, 0.04 * s, 0.07 * s), (x + 0.032 * s, 0.15 * s, 0.04 * s)], 0.012 * s, "Hueso", sides=5)
    return 0.08 * s

def bone(length, r, mat="Hueso"):
    """Un hueso largo a lo largo de X: la caña y una perilla doble en cada punta (la guarida)."""
    tube([(-length / 2, 0, r), (length / 2, 0, r)], r, mat, sides=5)
    for sx in (-1, 1):
        for dy in (-r * 0.8, r * 0.8):
            ico(r * 1.15, (sx * length / 2, dy, r * 1.1), mat)

def hide(w, d, thick, droop, rnd, mat, edge="Piel_Borde", fold=True, lobes=4):
    """Un cuero chato y facetado: el contorno de un cuero de verdad (las cuatro patas, el cogote y
    la cola) o, con `lobes` = 0, apenas desparejo; el borde que cae y, si está doblado (`fold`), un
    lado derecho y redondo (el pliegue). Las caras del canto van más oscuras (`edge`), así se lee
    cada cuero de la pila. Se arma con el fondo del medio en z = 0."""
    n = 30
    ring, sag = [], []
    def bump(a, c, wdt):
        da = math.atan2(math.sin(a - c), math.cos(a - c))
        return math.exp(-(da / wdt) ** 2)
    for i in range(n):
        a = math.tau * i / n
        if lobes:   # las patas, a ±40° de adelante y de atrás; el cogote y la cola, chicos
            leg = sum(bump(a, c, 0.2) for c in (0.75, -0.75, math.pi - 0.75, math.pi + 0.75))
            rr = 0.86 + 0.26 * leg + 0.1 * bump(a, math.pi / 2, 0.25) + 0.08 * bump(a, -math.pi / 2, 0.18) + rnd.uniform(-0.04, 0.03)
        else:
            leg = 0.0
            rr = 1.0 + 0.08 * math.sin(4 * a + 1.0) + rnd.uniform(-0.05, 0.04)
        x, y = math.cos(a) * w / 2 * rr, math.sin(a) * d / 2 * rr
        if fold and x > 0.3 * w: x, leg = 0.3 * w + (x - 0.3 * w) * 0.12, 0.0   # el pliegue: un lado casi derecho
        ring.append((x, y)); sag.append(droop * (1.0 + 0.9 * min(leg, 1.0)) + rnd.uniform(-0.003, 0.003))   # las patas caen más
    verts = [(0, 0, thick)] + [(x * 0.55, y * 0.55, thick) for x, y in ring] + [(x, y, thick - sg) for (x, y), sg in zip(ring, sag)]
    verts += [(0, 0, 0)] + [(x * 0.55, y * 0.55, 0) for x, y in ring] + [(x, y, -sg) for (x, y), sg in zip(ring, sag)]
    B = 2 * n + 1
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append((0, 1 + i, 1 + j))                                   # arriba: el medio
        faces.append((1 + i, 1 + n + i, 1 + n + j, 1 + j))                # arriba: el borde
        faces.append((B, B + 1 + j, B + 1 + i))                           # abajo
        faces.append((B + 1 + i, B + 1 + j, B + 1 + n + j, B + 1 + n + i))
        faces.append((1 + n + i, B + 1 + n + i, B + 1 + n + j, 1 + n + j))  # el canto
    o = mesh_obj("cuero", verts, faces, mat)
    o.data.materials.append(M(edge))
    for p in o.data.polygons:
        if len(p.vertices) == 4 and all((v >= 1 + n and v < B) or v >= B + 1 + n for v in p.vertices): p.material_index = 1
    _fix_normals(o)
    if fold:   # el lomo redondo del pliegue, a lo largo del lado derecho
        ys = [y for x, y in ring if x > 0.28 * w]
        xf = max(x for x, y in ring)
        if ys:
            tube([(xf - thick * 0.25, min(ys) * 0.78, thick / 2 - droop * 0.5), (xf - thick * 0.15, 0.0, thick / 2 - droop * 0.2), (xf - thick * 0.25, max(ys) * 0.78, thick / 2 - droop * 0.5)],
                 thick * 0.55, mat, sides=6, ref=(0, 0, 1))
    return o

def antler(base, side, s=1.0, mat="Asta"):
    """Un asta de ciervo: la vara que sube abriéndose y va hacia atrás (+Y), con tres puntas hacia
    adelante y arriba. `side` = ±1 (el lado en X)."""
    b = Vector(base)
    P = [b, b + Vector((side * 0.10, 0.02, 0.12)) * s, b + Vector((side * 0.22, 0.06, 0.27)) * s,
         b + Vector((side * 0.30, 0.11, 0.43)) * s, b + Vector((side * 0.31, 0.17, 0.58)) * s]
    tube(P, [0.032 * s, 0.028 * s, 0.024 * s, 0.019 * s, 0.012 * s], mat, sides=6)
    for p, d, r in ((P[1], (side * 0.02, -0.14, 0.08), 0.017), (P[2], (side * 0.04, -0.10, 0.15), 0.016), (P[3], (-side * 0.05, -0.05, 0.15), 0.014)):
        tube([p, p + Vector(d) * s * 0.5, p + Vector(d) * s], [r * s, r * s * 0.8, r * s * 0.45], mat, sides=5)

# ── La cabaña del cazador ───────────────────────────────────────────────────
#  La planta (Blender): la cabaña de W × D con la puerta en el hastial de adelante (−Y); el alero de
#  tablas al costado derecho (+X), de la pared hasta los postes en CAZ_LEAN_X; adelante a la derecha
#  el secadero sobre el fuego. La terminada y el armazón usan las mismas.
CAZ_W, CAZ_D, CAZ_R = 2.8, 3.2, 0.14   # la cabaña (troncos de 0,14 de radio, como la choza)
CAZ_COURSES = 8
CAZ_PITCH = 40
CAZ_EAVE, CAZ_OVER = 0.32, 0.4         # cuánto sale la paja al costado (poco: el alero de tablas entra abajo) y adelante/atrás
CAZ_DOOR = (-0.45, 0.45)
CAZ_LEAN_X = 2.95                      # la línea de los postes del alero
CAZ_LEAN_Y = 1.45                      # los postes, a ±Y
CAZ_LEAN_Z_IN, CAZ_LEAN_Z_OUT = 1.90, 1.80   # el alto de arriba de las tablas, contra la pared y afuera (justo abajo del borde de la paja)
CAZ_LEAN_END = 3.15                    # hasta dónde salen las tablas
CAZ_TABLE = (2.25, -1.45, 0.8, 1.1, 0.6)     # la mesa: x, y, alto, largo (X), ancho (Y); en el borde de adelante del alero, que se vea desde arriba
CAZ_RACK = (2.05, -3.15)               # el secadero y su fuego (el que carnea se para entre la mesa y el secadero)
CAZ_RACK_HALF = 0.75                   # medio largo del palo del secadero (en X)
ORIGINS = {}                           # el origen de los nodos que el juego busca por nombre

def lean_z(x):
    """El alto de arriba de las tablas del alero en x (bajan apenas hacia afuera)."""
    x_in = CAZ_W / 2 + CAZ_R
    return CAZ_LEAN_Z_IN + (CAZ_LEAN_Z_OUT - CAZ_LEAN_Z_IN) * (x - x_in) / (CAZ_LEAN_END - x_in)

def lean_to_frame(rnd, x_led=None):
    """Los postes del alero sobre su piedra, la viga de afuera y el larguero contra la pared (las
    tablas apoyan directo en los dos) y los jabalcones. Devuelve el alto de abajo de las tablas en la
    viga de afuera."""
    x_out = CAZ_LEAN_X
    zb_out = lean_z(x_out) - 0.05
    for y in (-CAZ_LEAN_Y, CAZ_LEAN_Y):
        box((0.27, 0.25, 0.1), (x_out, y, 0.03), "Piedra_Osc", rot=(0, 0, rnd.uniform(-0.4, 0.4)))
        beam((x_out, y, 0.0), (x_out, y, zb_out - 0.07), 0.075, "Corteza", 6)
        beam((x_out, y + (0.42 if y < 0 else -0.42), zb_out - 0.07), (x_out, y, zb_out - 0.55), 0.035, "Madera", 5)   # el jabalcón
    beam((x_out, -CAZ_LEAN_Y - 0.2, zb_out - 0.07), (x_out, CAZ_LEAN_Y + 0.2, zb_out - 0.07), 0.07, "Madera_Osc", 6)
    x_led = x_led or CAZ_W / 2 + CAZ_R + 0.07   # contra los troncos (en el armazón, contra los postes)
    beam((x_led, -1.35, lean_z(x_led) - 0.05 - 0.06), (x_led, 1.35, lean_z(x_led) - 0.05 - 0.06), 0.06, "Madera_Osc", 6)
    return zb_out

def lean_to_planks(rnd, every=1):
    """Las tablas del alero, a lo largo de X, de la pared hacia afuera; las de las puntas empiezan
    después de las cabezas de los troncos del frente y de atrás."""
    x_in = CAZ_W / 2 + CAZ_R + 0.01
    n = 11
    y0, y1 = -CAZ_D / 2 - 0.15, CAZ_D / 2 + 0.15
    tilt = math.atan2(CAZ_LEAN_Z_IN - CAZ_LEAN_Z_OUT, CAZ_LEAN_END - x_in)
    tones = ("Tabla", "Tabla_Media", "Tabla_Osc")
    for i in range(n):
        if i % every: continue
        y = y0 + (i + 0.5) * (y1 - y0) / n
        xa = x_in if abs(y) < CAZ_D / 2 - 0.2 else CAZ_W / 2 + 0.26
        xb = CAZ_LEAN_END + rnd.uniform(-0.04, 0.05)
        xm = (xa + xb) / 2
        box((xb - xa, (y1 - y0) / n - 0.018, 0.05), (xm, y + rnd.uniform(-0.01, 0.01), lean_z(xm) - 0.025), tones[rnd.randrange(3)], rot=(rnd.uniform(-0.015, 0.015), tilt, rnd.uniform(-0.015, 0.015)))

def deer_head(x, y, z, s=1.0):
    """La cabeza de ciervo con sus astas, colgada en la punta del hastial (mira a −Y); la tabla
    queda en `y` y lo demás sale hacia −Y."""
    def head():
        box((0.34, 0.04, 0.4), (0, 0.03, -0.02), "Madera_Osc")                    # la tabla
        box((0.2, 0.2, 0.22), (0, -0.1, 0.02), "Ciervo", rot=(0.15, 0, 0))         # el cogote
        box((0.2, 0.2, 0.18), (0, -0.18, 0.08), "Ciervo")                          # la cabeza
        box((0.13, 0.22, 0.12), (0, -0.33, 0.02), "Ciervo_Claro", rot=(-0.28, 0, 0))   # el hocico
        box((0.08, 0.05, 0.06), (0, -0.44, -0.01), "Nariz", rot=(-0.28, 0, 0))
        for sx in (-1, 1):
            box((0.03, 0.03, 0.03), (sx * 0.1, -0.26, 0.11), "Nariz")             # los ojos
            box((0.06, 0.03, 0.15), (sx * 0.15, -0.15, 0.17), "Ciervo", rot=(0.1, sx * 0.9, 0))   # las orejas
            antler((sx * 0.06, -0.17, 0.17), sx, s=1.1)
    before = set(bpy.context.scene.objects)
    head()
    bpy.context.view_layer.update()
    T = Matrix.Translation((x, y, z)) @ Matrix.Scale(s, 4)
    for o in set(bpy.context.scene.objects) - before: o.matrix_world = T @ o.matrix_world

def skull_trophy(x, y, z):
    """El cráneo con astas sobre la puerta, en una tabla."""
    box((0.24, 0.03, 0.26), (x, y + 0.02, z), "Madera")
    box((0.13, 0.1, 0.11), (x, y - 0.05, z + 0.03), "Hueso")
    box((0.08, 0.17, 0.065), (x, y - 0.15, z - 0.02), "Hueso", rot=(-0.25, 0, 0))
    for sx in (-1, 1):
        box((0.035, 0.02, 0.03), (x + sx * 0.04, y - 0.105, z + 0.04), "Hueco")
        antler((x + sx * 0.045, y - 0.06, z + 0.08), sx, s=0.55)

def drying_rack(rnd, cx, cy):
    """El secadero (HUNTER'S LODGE): dos caballetes en A cruzados arriba y el palo apoyado en las
    horquetas, a lo largo de X. Devuelve el alto del palo."""
    zp = 1.45
    for x in (cx - CAZ_RACK_HALF + 0.12, cx + CAZ_RACK_HALF - 0.12):
        for sy in (-1, 1):
            beam((x, cy + sy * 0.5, 0.0), (x + rnd.uniform(-0.02, 0.02), cy - sy * 0.12, 1.66), 0.035, "Corteza", 6)
    beam((cx - CAZ_RACK_HALF - 0.08, cy, zp), (cx + CAZ_RACK_HALF + 0.08, cy, zp + 0.01), 0.035, "Madera", 6)
    return zp

def meat_strip(x, y, zp, rnd, mat, length):
    """Una tira de carne colgada del palo (HUNTER'S LODGE; el palo en y, zp): doblada por encima del
    palo, con la punta corta atrás y lo largo colgando adelante (−Y), gruesa, más ancha arriba, que se
    tuerce un poco, con dos vetas de grasa sesgadas de cada lado."""
    w = rnd.uniform(0.085, 0.11)
    yaw = rnd.uniform(-0.2, 0.2)
    side = 0.035 + 0.014   # el radio del palo y medio grueso de la tira
    box((w * 0.95, 2 * side + 0.026, 0.026), (x, y, zp + 0.035 + 0.013), mat)                                   # por encima del palo
    box((w * 0.9, 0.026, length * 0.3), (x, y + side, zp + 0.035 - length * 0.15), mat, rot=(0, 0, yaw * 0.5))   # la punta de atrás
    def strip():
        # de canto hacia ±Y: el pedazo de arriba y el de abajo, que se angosta y se tuerce
        pts = [(0, 0.0), (0.012, -length * 0.5), (-0.004, -length)]
        for k in range(2):
            (x0, z0), (x1, z1) = pts[k], pts[k + 1]
            ww = w * (1.0 - 0.22 * k)
            o = box((ww, 0.026, abs(z1 - z0) + 0.02), ((x0 + x1) / 2, 0.0, (z0 + z1) / 2), mat, rot=(0, math.atan2(x1 - x0, z0 - z1), 0.12 * k))
        for sy in (-1, 1):   # las vetas de grasa: una larga a lo largo y una sesgada
            box((0.02, 0.006, length * 0.55), (-w * 0.2, sy * 0.014, -length * 0.42), "Veta", rot=(0, 0.03, 0))
            box((w * 0.6, 0.006, 0.022), (0.01, sy * 0.014, -length * 0.2), "Veta", rot=(0, 0.4, 0))
    placed(strip, (x, y - side, zp + 0.045), yaw)

def fire_pit(rnd, cx, cy):
    """El fuego de piedras: el aro, los leños cruzados, las brasas y la ceniza."""
    n = 11
    for i in range(n):   # el aro de piedras de campo, chatas y grises
        a = i * math.tau / n + rnd.uniform(-0.08, 0.08)
        h = 0.1 + rnd.uniform(0, 0.04)
        box((0.17, 0.14, h), (cx + math.cos(a) * 0.4, cy + math.sin(a) * 0.4, h / 2 - 0.01), "Piedra_Osc" if i % 3 else "Piedra", rot=(rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), a + rnd.uniform(-0.2, 0.2)))
    cyl(0.32, 0.025, (cx, cy, 0.0125), "Ceniza", verts=10)
    for k in range(5):   # los leños, en pirámide, apoyados en el medio y quemados en la punta
        a = k * math.tau / 5 + 0.4
        p0 = (cx + math.cos(a) * 0.36, cy + math.sin(a) * 0.36, 0.05)
        p1 = (cx + math.cos(a) * 0.07, cy + math.sin(a) * 0.07, 0.27)
        beam(p0, p1, 0.045, "Corteza_Osc" if k % 2 else "Corteza", 6)
        beam(p1, (cx + math.cos(a) * 0.01, cy + math.sin(a) * 0.01, 0.31), 0.04, "Carbon", 6)
        beam((p0[0] - math.cos(a) * 0.01, p0[1] - math.sin(a) * 0.01, 0.045), (p0[0] + math.cos(a) * 0.01, p0[1] + math.sin(a) * 0.01, 0.045), 0.04, "Tronco_Corte", 6)
    for k in range(7):
        a = k * 0.9
        ico(0.055, (cx + math.cos(a) * 0.13, cy + math.sin(a) * 0.13, 0.04), "Brasa" if k % 2 == 0 else "Carbon").scale = (1.0, 0.8, 0.55)
    ico(0.085, (cx, cy, 0.08), "Brasa").scale = (1.0, 1.0, 0.8)

def hunter_lodge():
    rnd = random.Random(73)
    W, D, r = CAZ_W, CAZ_D, CAZ_R
    top = log_walls(W, D, CAZ_COURSES, r, rnd, front_gap=lambda k: CAZ_DOOR if k < 6 else None)
    log_gables(W, D, top, r, rnd, CAZ_PITCH)
    ridge = thatch_gable(W, D, top, CAZ_PITCH, rnd, rows=6, eave_out=CAZ_EAVE, over=CAZ_OVER)
    # La puerta de tablas con dos travesaños, la argolla, el dintel y el escalón
    for i in range(3):
        box((0.29, 0.06, 1.52), (CAZ_DOOR[0] + 0.155 + i * 0.29, -D / 2 + 0.06, 0.76), "Puerta" if i != 1 else "Madera_Osc")
    for z in (0.35, 1.2): box((0.84, 0.04, 0.09), (0.0, -D / 2 + 0.02, z), "Madera_Osc")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.012, major_segments=8, minor_segments=4, location=(0.25, -D / 2 - 0.0, 0.78), rotation=(math.pi / 2, 0, 0))
    act().data.materials.append(M("Hierro"))
    box((1.16, 0.2, 0.18), (0.0, -D / 2, 1.62), "Madera_Osc")
    box((0.95, 0.5, 0.1), (0.0, -D / 2 - 0.38, 0.05), "Piedra_Osc", rot=(0, 0, 0.04))
    # Los trofeos: la cabeza con astas en la punta del hastial (sobre la cumbrera: se ve desde arriba)
    # y el cráneo con astas sobre la puerta
    deer_head(0.0, -D / 2 - CAZ_OVER - 0.08, ridge - 0.04, s=1.3)
    skull_trophy(0.0, -D / 2 - r - 0.03, top + 0.12)
    # Una vara apoyada al lado de la puerta
    beam((-0.78, -D / 2 - 0.42, 0.0), (-0.66, -D / 2 - r - 0.03, 1.7), 0.03, "Madera", 5)
    # Piedras de base en las esquinas
    for x in (-W / 2, W / 2):
        for y in (-D / 2, D / 2):
            box((0.45, 0.45, 0.16), (x, y, 0.05), "Piedra_Osc", rot=(0, 0, rnd.uniform(0, 1)))
    # El alero de tablas al costado derecho, con el barril y un balde atrás
    lean_to_frame(rnd)
    lean_to_planks(rnd)
    barrel((2.55, 0.95, 0.0))
    cyl(0.15, 0.24, (2.45, 0.35, 0.12), "Madera", verts=9)
    for z in (0.05, 0.19): cyl(0.155, 0.03, (2.45, 0.35, z), "Hierro", verts=9)
    # La mesa de carnear: el tablero, las patas con su travesaño y, arriba, la carne y el cuchillo
    tx, ty, th, tl, tw = CAZ_TABLE
    def table():
        for k, (dy, mat) in enumerate(((-tw / 3, "Tabla"), (0.0, "Tabla_Media"), (tw / 3, "Tabla"))):
            box((tl + 0.02 * (k % 2), tw / 3 - 0.012, 0.06), (tx, ty + dy, th - 0.03), mat, rot=(0, 0, rnd.uniform(-0.01, 0.01)))
        for dx in (-tl / 2 + 0.09, tl / 2 - 0.09):
            for dy in (-tw / 2 + 0.08, tw / 2 - 0.08):
                box((0.08, 0.08, th - 0.06), (tx + dx, ty + dy, (th - 0.06) / 2), "Madera_Osc", rot=(0, rnd.uniform(-0.03, 0.03), 0))
            box((0.06, tw - 0.12, 0.06), (tx + dx, ty, 0.22), "Madera_Osc")
        box((tl - 0.16, 0.05, 0.06), (tx, ty, 0.22), "Madera_Osc")
        placed(lambda: haunch(rnd, 0.8), (tx - 0.3, ty + 0.08, th), 0.15)      # la pierna que se está cortando
        placed(lambda: steak(1.0), (tx + 0.3, ty + 0.1, th), 0.3)
        placed(lambda: steak(0.85, bone=False), (tx + 0.38, ty - 0.12, th), -0.6)
        placed(lambda: chunk(rnd, 0.7), (tx + 0.06, ty + 0.16, th), 1.2)
        placed(knife_on_table, (tx - 0.02, ty - 0.17, th), 0.25 - math.pi / 2)
    named("Mesa", table)
    ORIGINS["Mesa"] = (tx, ty, th)
    # El secadero adelante a la derecha, sobre el fuego, con las tiras en tres niveles
    cx, cy = CAZ_RACK
    zp = named("Secadero", lambda: drying_rack(rnd, cx, cy))
    ORIGINS["Secadero"] = (cx, cy, 0.0)
    spots = [cx - CAZ_RACK_HALF + 0.27 + i * (2 * CAZ_RACK_HALF - 0.54) / 8 for i in range(9)]
    mats = ("Carne", "Carne_Seca", "Carne_Osc")
    for lv, idx in ((1, (1, 4, 7)), (2, (2, 5, 8)), (3, (0, 3, 6))):
        named("Nivel_carne_%d" % lv, lambda idx=idx: [meat_strip(spots[i], cy, zp, rnd, mats[(i * 2) % 3], rnd.uniform(0.48, 0.6)) for i in idx])
    fire_pit(rnd, cx, cy)
    empty("Fuego", (cx, cy, 0.15))

def hunter_lodge_frame():
    """La cabaña a medio hacer (la etapa intermedia del panel): la solera y una hilada de troncos con
    el hueco de la puerta, los postes, las soleras de arriba, los cabios en A con la cumbrera, los
    jabalcones de las esquinas, el alero con sus postes y la mitad de las tablas, la escalera apoyada
    y tablas y troncos esperando."""
    rnd = random.Random(74)
    W, D = CAZ_W, CAZ_D
    H = 2.2
    pitch = math.radians(CAZ_PITCH)
    log_walls(W, D, 2, CAZ_R, rnd, front_gap=lambda k: CAZ_DOOR)
    posts = [(-W / 2, -D / 2), (W / 2, -D / 2), (W / 2, D / 2), (-W / 2, D / 2), (CAZ_DOOR[0] - 0.08, -D / 2), (CAZ_DOOR[1] + 0.08, -D / 2), (-W / 2, 0), (W / 2, 0), (0, D / 2)]
    for (x, y) in posts:
        beam((x, y, 0.0), (x, y, H), 0.075, "Madera", 6)
    for (a, b) in [((-W / 2, -D / 2), (W / 2, -D / 2)), ((-W / 2, D / 2), (W / 2, D / 2)), ((-W / 2, -D / 2), (-W / 2, D / 2)), ((W / 2, -D / 2), (W / 2, D / 2))]:
        beam((a[0], a[1], H), (b[0], b[1], H), 0.08, "Madera_Osc", 6)
    for (x, y) in posts[:4]:   # los jabalcones de las esquinas, en las dos paredes
        sx = 1 if x < 0 else -1; sy = 1 if y < 0 else -1
        beam((x, y, H - 0.6), (x + sx * 0.55, y, H - 0.04), 0.035, "Madera", 5)
        beam((x, y, H - 0.6), (x, y + sy * 0.55, H - 0.04), 0.035, "Madera", 5)
    beam((CAZ_DOOR[0] - 0.08, -D / 2, 1.6), (CAZ_DOOR[1] + 0.08, -D / 2, 1.6), 0.06, "Madera_Osc", 6)   # el dintel
    ridge = H + (W / 2) * math.tan(pitch)
    for k in range(5):
        y = -D / 2 + k * D / 4
        beam((-W / 2 - CAZ_EAVE * 0.6, y, H - CAZ_EAVE * 0.6 * math.tan(pitch)), (0, y, ridge), 0.06, "Madera", 6)
        beam((W / 2 + CAZ_EAVE * 0.6, y, H - CAZ_EAVE * 0.6 * math.tan(pitch)), (0, y, ridge), 0.06, "Madera", 6)
    beam((0, -D / 2 - 0.3, ridge), (0, D / 2 + 0.3, ridge), 0.07, "Madera_Osc", 6)
    for k in range(2):   # dos listones en el agua de la izquierda (donde va la paja)
        z = H + 0.3 + k * 0.42
        x = (z - H) / math.tan(pitch)
        beam((-W / 2 + x, -D / 2 - 0.25, z), (-W / 2 + x, D / 2 + 0.25, z), 0.035, "Madera", 5)
    # El alero: los postes, la viga, el larguero, los cabios y la mitad de las tablas
    lean_to_frame(rnd, x_led=W / 2 + 0.075 + 0.06)
    for y in (-1.0, 1.0):   # el larguero cuelga de los postes del medio y de las esquinas
        beam((W / 2 + 0.07, y * 1.35, lean_z(W / 2 + 0.2) - 0.11), (W / 2 + 0.07, y * 1.35, H - 0.04), 0.03, "Madera", 5)
    lean_to_planks(rnd, every=2)
    # La escalera apoyada en el frente, a la izquierda, y lo que espera en el suelo
    ladder((-0.95, -D / 2 - 0.85, 0.0), (-0.95, -D / 2 - 0.1, H + 0.2), 0.44, 6)
    for k in range(3):
        box((1.5, 0.2, 0.05), (1.35 + k * 0.05, -D / 2 - 1.15 - k * 0.22, 0.025 + (0.05 if k == 1 else 0.0)), "Tabla" if k % 2 else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.1, 0.1)))
    for k, (x, z) in enumerate(((0.0, 0.13), (0.27, 0.13), (0.135, 0.36))):
        log_y(-0.9, 0.9, -W / 2 - 0.75 - x, z, 0.13, rnd)

# ── La pila de la carne ─────────────────────────────────────────────────────
class Heap:
    """Lo apilado hasta ahora, como círculos con su alto: lo nuevo se apoya en lo más alto que tenga
    debajo (así una capa nunca flota sobre las de abajo, que el juego muestra siempre antes)."""
    def __init__(self, floor): self.items = []; self.floor = floor
    def base(self, x, y, r):
        z = self.floor
        for (ix, iy, ir, top) in self.items:
            if math.hypot(x - ix, y - iy) < (r + ir) * 0.8: z = max(z, top)
        return z
    def put(self, circles, sink=0.045):
        """`circles`: [(x, y, r, alto)] de la misma cosa; devuelve el z donde apoya."""
        z = max(self.base(x, y, r) for (x, y, r, h) in circles)
        if z > self.floor + 0.001: z -= sink
        for (x, y, r, h) in circles: self.items.append((x, y, r, z + h))
        return z

# La huella de cada cosa en el plano (círculos locales: dx, dy, radio, alto), antes de girarla
FOOT = {"haunch": ((0.0, 0.0, 0.17, 0.2), (0.3, 0.0, 0.07, 0.1)), "chunk": ((0.0, 0.0, 0.13, 0.155),),
        "steak": ((0.0, 0.0, 0.14, 0.045),), "ribs": ((0.0, 0.0, 0.16, 0.075), (0.0, 0.12, 0.08, 0.06))}

def pile_meat():
    rnd = random.Random(81)
    # El cuero en el suelo y unas hojas que asoman: fuera de las capas (lo podrido se pinta en las capas)
    for (x, y, a) in ((-0.5, 0.22, 2.6), (0.5, -0.2, -0.4), (0.3, 0.36, 0.8)):
        o = cyl(0.08, 0.01, (x, y, 0.005), "Hoja", verts=6, rot=(0, 0, a)); o.scale = (2.2, 0.7, 1.0)
    placed(lambda: hide(1.08, 0.86, 0.018, 0.0, rnd, "Cuero", edge="Cuero_Osc", fold=False, lobes=4), (0, 0, 0.004), 0.1)
    heap = Heap(0.022)
    def put(layer, kind, x, y, yaw, s=1.0):
        c, sn = math.cos(yaw), math.sin(yaw)
        circles = [(x + (dx * c - dy * sn) * s, y + (dx * sn + dy * c) * s, r * s, h * s) for (dx, dy, r, h) in FOOT[kind]]
        z = heap.put(circles)
        fn = {"haunch": lambda: haunch(rnd, s), "chunk": lambda: chunk(rnd, s), "steak": lambda: steak(s), "ribs": lambda: ribs(rnd, s)}[kind]
        named(layer, lambda: placed(fn, (x, y, z), yaw))
    put("Capa_00", "haunch", -0.12, 0.1, math.pi + 0.1)     # la pierna, con la caña hacia afuera (−X)
    put("Capa_00", "chunk", 0.28, -0.12, 0.4)
    put("Capa_01", "steak", 0.3, 0.2, 0.2)
    put("Capa_01", "steak", 0.06, -0.22, -0.3)
    put("Capa_01", "chunk", -0.3, -0.2, 1.9, 0.9)
    put("Capa_02", "haunch", 0.1, 0.03, -0.45)              # la segunda, encima, con la caña hacia adelante a la derecha
    put("Capa_03", "ribs", -0.2, -0.04, 0.3)
    put("Capa_04", "steak", -0.3, 0.2, 1.1, 0.95)
    put("Capa_04", "chunk", 0.33, -0.02, 0.3, 0.85)
    put("Capa_04", "steak", 0.05, 0.25, -0.9, 0.9)
    put("Capa_05", "haunch", 0.0, -0.06, 1.75, 0.95)        # y la de arriba, en el medio, con la caña hacia atrás

# ── La pila de las pieles ───────────────────────────────────────────────────
def pile_hides():
    rnd = random.Random(83)
    for x in (-0.24, 0.24):   # dos tablitas para que no tomen la humedad del suelo (fuera de las capas)
        box((0.12, 0.6, 0.045), (x, 0.0, 0.0225), "Tabla_Osc", rot=(0, 0, rnd.uniform(-0.04, 0.04)))
    # los tonos de la referencia: casi todos de cuero curtido, alguno con el pelo para arriba
    tones = (("Piel", "Piel_Borde"), ("Piel_Osc", "Piel_Borde"), ("Pelaje", "Pelaje_Osc"), ("Piel_Clara", "Piel_Borde"), ("Piel", "Piel_Borde"), ("Piel_Clara", "Piel_Borde"))
    z = 0.045 + 0.022   # el borde del cuero de abajo cae: así no se mete en las tablitas
    for k in range(6):
        th, droop = 0.026, 0.035
        w, d = 1.12 * (0.975 ** k), 0.88 * (0.975 ** k)
        yaw = rnd.uniform(-0.2, 0.2) + (math.pi if k % 2 else 0.0)
        tilt = (rnd.uniform(-0.015, 0.015), rnd.uniform(-0.015, 0.015))
        named("Capa_%02d" % k, lambda w=w, d=d, k=k: placed(lambda: hide(w, d, th, droop, rnd, tones[k][0], edge=tones[k][1]), (rnd.uniform(-0.035, 0.035), rnd.uniform(-0.03, 0.03), z), yaw, tilt=tilt))
        z += th + 0.02

# ── La guarida de los lobos ─────────────────────────────────────────────────
def boulder(loc, size, rnd, mat, rot=None, bevel=0.2):
    """Una roca grande facetada: un bloque con las aristas achaflanadas y los vértices corridos."""
    o = box(size, loc, mat, rot=rot if rot else (rnd.uniform(-0.12, 0.12), rnd.uniform(-0.12, 0.12), rnd.uniform(-0.5, 0.5)))
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mod = o.modifiers.new("B", "BEVEL"); mod.width = bevel * min(size); mod.segments = 1; mod.limit_method = "NONE"
    bpy.ops.object.modifier_apply(modifier="B")
    for v in o.data.vertices:
        v.co += Vector((rnd.uniform(-1, 1) * size[0], rnd.uniform(-1, 1) * size[1], rnd.uniform(-1, 1) * size[2])) * 0.06
    return o

def pebble(loc, r, rnd, mat):
    o = ico(r, loc, mat)
    for v in o.data.vertices: v.co *= rnd.uniform(0.8, 1.15)
    o.scale = (1.2, 1.0, 0.6); o.rotation_euler.z = rnd.uniform(0, math.tau)
    return o

DEN_MOUTH = (0.72, 1.32, -1.05)   # medio ancho, alto y la cara de la boca (y)

def wolf_den():
    rnd = random.Random(91)
    hw, hh, yf = DEN_MOUTH
    # Lo hondo: un túnel de arco negro que entra en el montón de rocas; su cara de adelante es la boca
    arc = [(-hw, 0.0), (hw, 0.0)] + [(math.cos(a) * hw, hh - hw * 0.55 + math.sin(a) * hw * 0.55) for a in [k * math.pi / 8 for k in range(9)]]
    pts = [(x, z) for x, z in arc]
    n = len(pts)
    verts = [(x, yf, z) for x, z in pts] + [(x, yf + 1.3, z) for x, z in pts]
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj("boca", verts, faces, "Boca"); _fix_normals(o)
    # El suelo de adelante: tierra pisada, desparejo, que entra en la boca
    ring = []
    for i in range(16):
        a = i * math.tau / 16
        rr = 1.0 + rnd.uniform(-0.12, 0.1)
        ring.append((math.cos(a) * 1.75 * rr, -2.05 + math.sin(a) * 1.15 * rr))
    vs = [(0.0, -1.8, 0.03)] + [(x, max(y, -3.2), 0.012 + rnd.uniform(0, 0.012)) for x, y in ring]
    mesh_obj("tierra", vs, [(0, 1 + i, 1 + (i + 1) % 16) for i in range(16)], "Tierra")
    box((2 * hw + 0.1, 0.9, 0.03), (0.0, yf - 0.3, 0.015), "Tierra_Osc")   # el umbral, más oscuro y gastado
    # Las rocas: las jambas, el dintel, las masas de los costados y de atrás, y el lomo de arriba
    R = lambda: rnd.choice(("Roca", "Roca", "Roca_Clara", "Roca_Osc"))
    boulder((-hw - 0.55, yf - 0.05, 0.72), (1.15, 1.1, 1.5), rnd, "Roca", rot=(0.0, 0.05, 0.12))      # jamba izquierda
    boulder((hw + 0.6, yf - 0.02, 0.66), (1.25, 1.15, 1.4), rnd, "Roca_Clara", rot=(0.0, -0.06, -0.15))   # jamba derecha
    boulder((0.05, yf + 0.05, hh + 0.32), (2.1, 1.0, 0.75), rnd, "Roca_Osc", rot=(0.04, 0.0, 0.05))   # el dintel
    boulder((0.0, yf + 1.0, 1.95), (2.4, 1.7, 1.1), rnd, "Roca", rot=(-0.1, 0.0, 0.0))                 # el lomo
    boulder((-0.3, yf + 1.2, 2.25), (1.3, 1.1, 0.55), rnd, "Roca_Clara", rot=(0.05, 0.1, 0.4))           # arriba
    boulder((-1.85, yf + 0.9, 0.85), (1.4, 1.8, 1.7), rnd, R())
    boulder((1.95, yf + 0.95, 0.8), (1.35, 1.9, 1.6), rnd, R())
    boulder((-1.2, yf + 1.2, 1.75), (1.2, 1.4, 0.8), rnd, R())
    boulder((1.25, yf + 1.35, 1.7), (1.2, 1.3, 0.85), rnd, R())
    boulder((0.0, yf + 2.65, 1.05), (2.6, 1.3, 2.0), rnd, "Roca_Osc")
    boulder((-1.4, yf + 2.75, 0.6), (1.3, 1.1, 1.2), rnd, R())
    boulder((1.5, yf + 2.7, 0.55), (1.3, 1.2, 1.1), rnd, R())
    boulder((-2.3, yf + 0.1, 0.35), (0.65, 0.6, 0.7), rnd, "Roca_Clara")   # rocas sueltas al pie
    boulder((2.4, yf + 0.25, 0.3), (0.6, 0.65, 0.6), rnd, "Roca")
    boulder((-2.45, yf + 1.75, 0.4), (0.7, 0.8, 0.8), rnd, "Roca_Osc")
    boulder((2.45, yf + 1.9, 0.35), (0.65, 0.7, 0.7), rnd, "Roca_Clara")
    boulder((1.45, yf - 0.85, 0.16), (0.42, 0.36, 0.32), rnd, "Roca")
    boulder((-1.55, yf - 1.0, 0.13), (0.34, 0.3, 0.26), rnd, "Roca_Clara")
    for sx in (-1, 1):   # las piedras de las esquinas de arriba de la boca, sesgadas: le redondean el arco
        boulder((sx * (hw - 0.02), yf - 0.12, hh - 0.1), (0.62, 0.7, 0.42), rnd, "Roca_Osc" if sx < 0 else "Roca", rot=(0.0, sx * 0.72, sx * 0.08), bevel=0.25)
    boulder((0.95, yf + 0.45, 1.6), (1.0, 0.9, 0.7), rnd, "Roca", rot=(0.1, -0.2, 0.3))   # tapa el hueco entre el dintel y la masa de la derecha
    # Huesos, un costillar, un asta rota y piedritas en la tierra de adelante
    for (x, y, a, L) in ((-1.1, -2.25, 0.5, 0.42), (0.75, -2.55, -0.3, 0.38), (1.15, -1.75, 1.2, 0.3), (-0.45, -2.85, 1.9, 0.34), (0.15, -1.95, 2.6, 0.26)):
        placed(lambda L=L: bone(L, 0.022), (x, y, 0.012), a)
    def ribcage():
        tube([(-0.14, 0, 0.03), (0.14, 0, 0.03)], 0.025, "Hueso", sides=5)   # el espinazo
        for k in range(5):
            x = -0.12 + k * 0.06
            for sy in (-1, 1):
                tube([(x, 0, 0.04), (x + 0.01, sy * 0.1, 0.11), (x + 0.02, sy * 0.19, 0.04)], 0.012, "Hueso", sides=4)
    placed(ribcage, (-0.15, -2.45, 0.012), 0.3)
    placed(lambda: antler((0, 0, 0.03), 1, s=0.7), (1.3, -2.35, 0.0), 1.0, tilt=(1.35, 0.0))
    for k in range(16):
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.3, 1.55)
        pebble((math.cos(a) * d * 1.1, -2.0 + math.sin(a) * d * 0.7, 0.03), rnd.uniform(0.035, 0.08), rnd, "Roca" if k % 3 else "Roca_Clara")
    empty("Boca", (0.0, yf - 0.1, 0.0))

# ── El revolcadero del jabalí (12c-2) ───────────────────────────────────────
def _blob(cx, cy, rx, ry, z, mat, rnd, n=14, wobble=0.14, name="mancha"):
    """Una mancha plana e irregular (un abanico de triángulos) a la altura `z`."""
    ring = []
    for i in range(n):
        a = i * math.tau / n
        rr = 1.0 + rnd.uniform(-wobble, wobble)
        ring.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr, z + rnd.uniform(0.0, 0.006)))
    vs = [(cx, cy, z + 0.004)] + ring
    return mesh_obj(name, vs, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def wallow():
    rnd = random.Random(53)
    # La tierra hozada: un anillo grande y desparejo, el barro adentro y el charco en el medio
    _blob(0.0, -0.1, 2.3, 1.9, 0.010, "Tierra_Osc", rnd, n=18, wobble=0.18, name="hozado")
    _blob(-0.15, -0.25, 1.45, 1.15, 0.020, "Barro", rnd, n=16, wobble=0.16, name="barro")
    _blob(-0.25, -0.35, 0.95, 0.7, 0.028, "Barro_Mojado", rnd, n=14, wobble=0.2, name="barro_mojado")
    _blob(-0.3, -0.4, 0.5, 0.36, 0.034, "Charco", rnd, n=12, wobble=0.22, name="charco")
    # Terrones dados vuelta alrededor (lo que el hocico levantó)
    for k in range(34):
        a = rnd.uniform(0, math.tau); d = rnd.uniform(1.25, 2.45)
        x, y = math.cos(a) * d * 1.05, -0.1 + math.sin(a) * d * 0.86
        if y > 1.0 and abs(x) < 1.1: continue   # ahí va la cama
        c = box((rnd.uniform(0.09, 0.2), rnd.uniform(0.07, 0.16), rnd.uniform(0.05, 0.1)), (x, y, 0.03), "Tierra" if k % 3 else "Tierra_Osc",
            rot=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(0, math.pi)))
    # La cama: un nido bajo de ramas quebradas y hojas secas, atrás
    _blob(0.0, 1.55, 0.95, 0.7, 0.03, "Hojarasca_Osc", rnd, n=14, wobble=0.12, name="cama")
    for k in range(46):   # las hojas: plaquitas inclinadas, de dos tonos
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random())
        x, y = math.cos(a) * d * 0.9, 1.55 + math.sin(a) * d * 0.65
        z = 0.05 + 0.08 * (1.0 - d) + rnd.uniform(0, 0.03)
        box((rnd.uniform(0.07, 0.11), rnd.uniform(0.05, 0.08), 0.012), (x, y, z), "Hojarasca" if k % 2 else "Hojarasca_Osc",
            rot=(rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), rnd.uniform(0, math.pi)))
    for k in range(16):   # las ramas del borde del nido, cruzadas
        a = k * math.tau / 16 + rnd.uniform(-0.15, 0.15)
        x0, y0 = math.cos(a) * 0.95, 1.55 + math.sin(a) * 0.68
        L = rnd.uniform(0.45, 0.8); b = a + math.pi * 0.5 + rnd.uniform(-0.6, 0.6)
        tube([(x0 - math.cos(b) * L * 0.5, y0 - math.sin(b) * L * 0.5, 0.06 + rnd.uniform(0, 0.05)),
              (x0 + math.cos(b) * L * 0.5, y0 + math.sin(b) * L * 0.5, 0.04 + rnd.uniform(0, 0.05))],
             [rnd.uniform(0.016, 0.026), 0.01], "Rama_Seca", sides=5)
    # El tronco caído al costado: la corteza, un tramo pelado y embarrado donde se rascan, el corte
    log_pts = [(-2.05, -1.25, 0.2), (-1.95, 0.05, 0.22), (-1.75, 1.45, 0.19)]
    tube(log_pts, [0.22, 0.21, 0.18], "Corteza", sides=8)
    tube([(-1.97, -0.45, 0.22), (-1.94, 0.45, 0.225)], [0.226, 0.224], "Barro", sides=8)   # embarrado a la altura del lomo
    tube([(-2.05, -1.27, 0.2), (-2.05, -1.32, 0.2)], 0.2, "Tronco_Corte", sides=8)
    tube([(-1.75, 1.45, 0.19), (-1.95, 1.95, 0.32), (-1.98, 2.15, 0.46)], [0.07, 0.05, 0.02], "Corteza_Osc", sides=5)   # una rama quebrada
    for k in range(5):   # piedritas y raíces al aire en el borde
        a = rnd.uniform(0, math.tau); d = rnd.uniform(1.6, 2.2)
        pebble((math.cos(a) * d, -0.1 + math.sin(a) * d * 0.8, 0.03), rnd.uniform(0.04, 0.07), rnd, "Piedra" if k % 2 else "Piedra_Osc")

# ── El arco, el carcaj, la flecha y el cuchillo ────────────────────────────
BOW_HALF = 0.69          # en reposo: las puntas a ±0,69 en Z (1,38 m de punta a punta)
BOW_BRACE = 0.18         # cuánto vienen las puntas hacia la cuerda (−Y), en reposo
BOW_TENSE = (0.60, 0.33, 0.5)   # tenso: las puntas a ±0,60 en Z, a 0,33 hacia −Y, y la cuerda 0,5 m más atrás

def bow_stave(half, brace):
    """La vara del arco: una parábola del agarre (el origen) a las puntas, que vienen hacia −Y; más
    ancha en X que gruesa en Y, que se afina hacia las puntas, con el agarre envuelto en cuero y las
    puntas de cuerno."""
    n = 14
    pts, rad = [], []
    for i in range(n + 1):
        s = -1.0 + 2.0 * i / n
        pts.append((0.0, -brace * s * s, half * s))
        rad.append(0.024 - 0.012 * abs(s) ** 1.3)
    tube(pts, rad, "Arco", sides=6, sx=1.25, sy=0.8)
    tube([(0, 0.004, -0.075), (0, 0.004, 0.075)], 0.027, "Cuero", sides=6, sx=1.2, sy=0.95)   # el agarre envuelto
    for z in (-0.07, -0.025, 0.02, 0.065):   # las vueltas del cuero
        tube([(0, 0.004, z - 0.006), (0, 0.004, z + 0.006)], 0.03, "Cuero_Osc", sides=6, sx=1.2, sy=0.95)
    for sz in (-1, 1):   # las puntas de cuerno, donde se ata la cuerda
        tube([(0, -brace * 0.93, sz * half * 0.965), (0, -brace, sz * half), (0, -brace * 1.07, sz * (half + 0.025))], [0.014, 0.012, 0.007], "Arco_Osc", sides=6)
    return (0.0, -brace, half), (0.0, -brace, -half)

def bow():
    a, b = bow_stave(BOW_HALF, BOW_BRACE)
    tube([a, b], 0.004, "Cuerda", sides=4)

def bow_tense():
    half, brace, pull = BOW_TENSE
    a, b = bow_stave(half, brace)
    nock = (0.0, -BOW_BRACE - pull, 0.0)
    tube([a, nock], 0.004, "Cuerda", sides=4)
    tube([nock, b], 0.004, "Cuerda", sides=4)

def arrow_parts(length=0.75, r=0.006, fletch=("Pluma", "Pluma", "Pluma_Roja")):
    """Una flecha a lo largo de Y con la punta hacia −Y y el medio en el origen: la vara, la punta de
    hierro en hoja con su atadura, las tres plumas y el culatín."""
    L = length / 2
    tube([(0, -L + 0.055, 0), (0, L - 0.008, 0)], r, "Arco", sides=5)
    # la punta: un rombo chato
    tip = [(0, -L, 0), (0.016, -L + 0.035, 0), (0, -L + 0.065, 0), (-0.016, -L + 0.035, 0), (0, -L + 0.035, 0.005), (0, -L + 0.035, -0.005)]
    o = mesh_obj("punta", tip, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)], "Punta"); _fix_normals(o)
    tube([(0, -L + 0.058, 0), (0, -L + 0.085, 0)], r * 1.35, "Soga", sides=5)
    for k, mat in enumerate(fletch):   # las plumas, a 120°
        a = math.pi / 2 + k * math.tau / 3
        ux, uz = math.cos(a), math.sin(a)
        y0, y1 = L - 0.15, L - 0.035
        vs = [(ux * r, y0, uz * r), (ux * r, y1, uz * r), (ux * (r + 0.024), y1 - 0.01, uz * (r + 0.024)), (ux * (r + 0.012), y0 + 0.03, uz * (r + 0.012))]
        th = Vector((-uz, 0, ux)) * 0.0018
        verts = [Vector(v) + th for v in vs] + [Vector(v) - th for v in vs]
        o = mesh_obj("pluma", verts, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], mat); _fix_normals(o)
    tube([(0, L - 0.012, 0), (0, L + 0.004, 0)], r * 1.25, "Arco_Osc", sides=5)   # el culatín

def arrow():
    arrow_parts()

def quiver():
    """El carcaj de cuero (cuelga de la boca, el origen; el cuerpo baja por −Z): el tubo un poco
    ovalado que se angosta, el ruedo y el fondo más oscuros, dos tientos, la presilla de atrás (+Y)
    y siete flechas con las plumas arriba."""
    rnd = random.Random(97)
    Lq = 0.6
    tube([(0, 0, -Lq), (0, 0, -Lq * 0.5), (0, 0, -0.02)], [0.058, 0.066, 0.074], "Cuero", sides=8, sx=1.0, sy=0.8, ref=(1, 0, 0))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.074, minor_radius=0.014, major_segments=10, minor_segments=4, location=(0, 0, -0.012))   # el ruedo de la boca
    act().scale = (1.0, 0.8, 1.0); act().data.materials.append(M("Cuero_Osc"))
    tube([(0, 0, -Lq - 0.01), (0, 0, -Lq + 0.045)], 0.063, "Cuero_Osc", sides=8, sx=1.0, sy=0.8)   # el fondo
    cyl(0.068, 0.004, (0, 0, -0.017), "Hueco", verts=8).scale = (1.0, 0.8, 1.0)              # lo oscuro de adentro, abajo del ruedo
    def body_r(z):   # el radio del tubo a la altura z
        return 0.058 + 0.008 * (z + Lq) / (Lq * 0.5) if z < -Lq * 0.5 else 0.066 + 0.008 * (z + Lq * 0.5) / (Lq * 0.5 - 0.02)
    for z in (-0.2, -0.45):   # los tientos
        tube([(0, 0, z - 0.012), (0, 0, z + 0.012)], body_r(z) + 0.006, "Cuero_Claro", sides=8, sx=1.0, sy=0.8)
    for z in (-0.08, -0.5):   # las presillas de atrás, donde pasa la correa
        box((0.05, 0.03, 0.07), (0, 0.062, z), "Cuero_Osc")
    fl = (("Pluma", "Pluma", "Pluma_Roja"), ("Pluma_Gris", "Pluma_Gris", "Pluma"), ("Pluma", "Pluma_Roja", "Pluma"))
    spots = [(-0.035, -0.02), (0.0, -0.03), (0.035, -0.015), (-0.03, 0.018), (0.005, 0.012), (0.038, 0.022), (-0.008, -0.002)]
    for i, (x, y) in enumerate(spots):
        up = rnd.uniform(0.17, 0.24)   # cuánto asoma la cola
        # la flecha va con la punta hacia abajo y hacia el medio del fondo: las colas abiertas arriba, las
        # puntas juntas abajo (adentro del tubo, que se angosta)
        top = Vector((x * 1.15, y * 1.15, up))
        tip = Vector((x * 0.25, y * 0.25, up - 0.75))
        d = (tip - top).normalized()
        q = Vector((0, -1, 0)).rotation_difference(d)
        R = Matrix.Translation((top + tip) / 2) @ q.to_matrix().to_4x4() @ Matrix.Rotation(rnd.uniform(0, math.tau), 4, "Y")
        before = set(bpy.context.scene.objects)
        arrow_parts(fletch=fl[i % 3])
        bpy.context.view_layer.update()
        for o in set(bpy.context.scene.objects) - before: o.matrix_world = R @ o.matrix_world

def knife():
    """El cuchillo de carnear: el mango de madera con dos remaches, el pomo y la virola, la hoja de
    acero con el lomo derecho y el filo que sube a la punta. El mango en el origen, la hoja hacia +Y y
    el filo hacia −Z (la convención de salmar_armas.py)."""
    box((0.026, 0.12, 0.034), (0, 0.0, 0), "Madera_Osc")
    for y in (-0.03, 0.03): cyl(0.006, 0.03, (0, y, 0), "Acero", verts=6, rot=(0, math.pi / 2, 0))
    box((0.03, 0.016, 0.038), (0, -0.066, 0), "Hierro")                    # el pomo
    box((0.032, 0.014, 0.044), (0, 0.067, 0), "Hierro")                    # la virola
    # la hoja, de canto: el lomo arriba (+Z), el filo abajo (−Z) que se curva hacia la punta
    prof = [(0.074, 0.016), (0.074, -0.022), (0.15, -0.024), (0.21, -0.016), (0.245, 0.0), (0.25, 0.012), (0.2, 0.016)]
    t = 0.0035
    verts = [(t, y, z) for y, z in prof] + [(-t, y, z) for y, z in prof]
    n = len(prof)
    faces = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    o = mesh_obj("hoja", verts, faces, "Acero"); _fix_normals(o)
    edge = [(0.08, -0.019), (0.15, -0.021), (0.21, -0.013), (0.243, 0.001)]   # el filo, más claro
    verts = [(t + 0.0008, y, z) for y, z in edge] + [(t + 0.0008, y, z - 0.004) for y, z in edge[::-1]]
    verts += [(-t - 0.0008, y, z) for y, z in edge] + [(-t - 0.0008, y, z - 0.004) for y, z in edge[::-1]]
    m = len(edge) * 2
    o = mesh_obj("filo", verts, [list(range(m)), list(range(2 * m - 1, m - 1, -1))], "Filo"); _fix_normals(o)

def knife_on_table():
    """El cuchillo acostado de plano sobre la mesa (la hoja hacia +Y, apoyado en el mango)."""
    placed(knife, (0, 0, 0.017), 0.0, tilt=(0.0, math.pi / 2))

# ── Juntar, exportar ────────────────────────────────────────────────────────
PIECES = {"cazador": hunter_lodge, "armazon_cazador": hunter_lodge_frame, "pila_carne": pile_meat, "pila_piel": pile_hides,
          "guarida_lobo": wolf_den, "revolcadero": wallow, "arco": bow, "arco_tenso": bow_tense, "carcaj": quiver, "flecha": arrow, "cuchillo": knife}
KEEP = ("Mesa", "Secadero", "Nivel_", "Capa_")   # lo que va en su propio nodo

def finalize(name):
    """Junta todo en una malla por nombre: la pieza, y aparte lo que el juego busca ("Mesa",
    "Secadero", "Nivel_carne_N", "Capa_NN"); en las pilas, el resto se llama "Base". Los vacíos
    ("Fuego", "Boca") quedan como están. Pone los orígenes de ORIGINS y exporta."""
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
    print("CAZA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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
            l2, h2 = bbox([o]); dims = "  caja %.2f x %.2f x %.2f" % (h2.x - l2.x, h2.y - l2.y, h2.z - l2.z)
        print("  nodo %-16s %-6s Godot (%.2f, %.2f, %.2f)%s" % (o.name, o.type, p.x, p.z, -p.y, dims))

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name); report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    lo, hi = bbox(meshes)
    if name in ("arco", "arco_tenso", "carcaj", "flecha", "cuchillo"):   # los objetos: apoyados en el pasto
        for o in objs:
            if o.parent is None: o.location.z += -lo.z + 0.01
        bpy.context.view_layer.update()
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.9, -1.0, 0.55), lens=60, res=(900, 900), margin=1.0)
        shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.15), lens=60, res=(900, 900), margin=1.0)
        shoot(os.path.join(SHOTS, name + "_lado.png"), meshes, (1.0, 0.0, 0.12), lens=60, res=(900, 900), margin=1.0)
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
    if name == "cazador":
        sec = [o for o in objs if o.name.startswith(("Secadero", "Nivel_carne"))]
        for o in objs:
            if o.name in ("Nivel_carne_2", "Nivel_carne_3"): o.hide_render = True
        shoot(os.path.join(SHOTS, "cazador_secadero_nivel1.png"), sec, (0.3, -1.0, 0.45), margin=1.5)
        for o in objs: o.hide_render = False
        shoot(os.path.join(SHOTS, "cazador_secadero_nivel3.png"), sec, (0.3, -1.0, 0.45), margin=1.5)
        mesa = [o for o in objs if o.name == "Mesa"]
        shoot(os.path.join(SHOTS, "cazador_mesa.png"), mesa, (0.2, -1.0, 0.9), margin=1.6)
        # Arriba, ortográfica, con el rectángulo sólido y los dos lugares de las pilas marcados (solo en la foto)
        mk = bpy.data.materials.new("Marca"); mk.use_nodes = True
        b = mk.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (1, 0.05, 0.05, 1)
        b.inputs["Emission Color"].default_value = (1, 0.05, 0.05, 1); b.inputs["Emission Strength"].default_value = 2.0
        marks = []
        sw, sd = SOLIDO; scx, scy = SOLIDO_C
        for (a, bb) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            p0 = Vector((scx + a[0] * sw / 2, scy + a[1] * sd / 2, 4.5)); p1 = Vector((scx + bb[0] * sw / 2, scy + bb[1] * sd / 2, 4.5))
            bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2); m = act()
            m.scale = (max(abs(p1.x - p0.x), 0.04), max(abs(p1.y - p0.y), 0.04), 0.02); m.data.materials.append(mk); marks.append(m)
        for (px, py, w, d) in PILAS.values():
            bpy.ops.mesh.primitive_cube_add(size=1, location=(px, py, 4.5)); m = act(); m.scale = (w, d, 0.01); m.data.materials.append(mk); m.display_type = "WIRE"
            mm = bpy.data.materials.new("Marca2"); mm.use_nodes = True; mm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.1, 0.3, 1.0, 1)
            m.data.materials.clear(); m.data.materials.append(mm); marks.append(m)
        shoot(os.path.join(SHOTS, "cazador_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1200, 1200), margin=1.15)
        for m in marks: bpy.data.objects.remove(m)
        # Al lado de la choza, para comparar la escala y el estilo
        choza = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
        other = load("choza", folder=choza, offset=(-6.0, 0.0, 0.0))
        shoot(os.path.join(SHOTS, "cazador_y_choza.png"), meshes + [o for o in other if o.type == "MESH"], (0.55, -1.15, 0.6), res=(1600, 900), margin=1.0)

# Dónde van el rectángulo sólido y las pilas, en Blender (x, y); el reporte los pasa a Godot
SOLIDO = (3.3, 3.7)        # los troncos de la cabaña, con las cabezas de las esquinas
SOLIDO_C = (0.0, 0.0)
PILAS = {"carne": (-2.55, -0.55, 1.0, 0.8), "piel": (3.75, -3.0, 1.0, 0.8)}

def render_extra():
    """El arco en reposo y tenso, uno al lado del otro, y todos los objetos juntos."""
    reset(); stage()
    a = load("arco", offset=(0, 0, 0.75)); b = load("arco_tenso", offset=(0, 0.9, 0.75))
    shoot(os.path.join(SHOTS, "arcos_lado.png"), [o for o in a + b if o.type == "MESH"], (1.0, 0.0, 0.1), lens=60, res=(1200, 900))
    reset(); stage()
    objs = []
    for (n, off) in (("arco", (0, 0, 0.75)), ("carcaj", (0.6, 0, 0.66)), ("flecha", (1.1, 0, 0.02)), ("cuchillo", (1.1, -0.6, 0.03))):
        objs += load(n, offset=off)
    shoot(os.path.join(SHOTS, "objetos.png"), [o for o in objs if o.type == "MESH"], (0.9, -1.0, 0.5), lens=50, res=(1200, 900))

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    reset(); ORIGINS.clear(); fn(); finalize(n); done.append(n)
if RENDER:
    for n in done: render_piece(n)
    if all(p in done for p in ("arco", "arco_tenso", "carcaj", "flecha", "cuchillo")): render_extra()
    print("PILAS (Godot): " + ", ".join("%s (%.2f, 0, %.2f)" % (k, v[0], -v[1]) for k, v in PILAS.items()))
    print("SOLIDO (Godot): %.2f x %.2f, centro (%.2f, %.2f)" % (SOLIDO[0], SOLIDO[1], SOLIDO_C[0], -SOLIDO_C[1]))
