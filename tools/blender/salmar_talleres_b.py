# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · los talleres de materiales y la casa que crece (docs/ALDEANOS.md 5.23;
#  docs/referencias/fase14/talleres_y_casa.jpg, filas BUILDING MATERIALS y THE HOUSE THAT GROWS)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_talleres_b.py -- <carpeta_salida> [render|solo_fotos] [fotos=<carpeta>] [pieza …]
#    … -- assets/buildings/salmar                                  (todas)
#    … -- assets/buildings/salmar render casa casa_piedra          (esas, con fotos)
#  Con `render`, las fotos (sacadas de los glb ya exportados) van a /tmp/salmar_talleres_b_render/ o a
#  `fotos=`, nunca a la carpeta de salida; con `solo_fotos`, solo las fotos de los glb que ya están.
#  Las medidas (sólido, Mesa, pila) quedan también en <fotos>/medidas.json.
#
#  - aserradero:   el foso de aserrar (SAWPIT): un techo de paja de un agua sobre cuatro postes (alto
#                  adelante, para que se vea abajo), el foso rectangular con borde de piedra y forrado de
#                  tablas, un tronco grande sobre dos caballetes con la punta ya abierta en tablones, la
#                  sierra larga de dos hombres metida en el corte, aserrín, costeros y una pila de tablones
#                  a la izquierda (la de la derecha la pone el juego). "Mesa": al borde del foso, en la
#                  sierra; "Toca": donde se para el aserrador.
#  - horno_tejas:  el horno de tejas (TILE KILN): la bóveda de barro beige sobre la base de piedra, la boca
#                  al frente con brasas y leña, la chimenea de ladrillo alta; a la izquierda un estante con
#                  tejas y ladrillos bajo un techito de tejas, a la derecha un secadero abierto con tejas
#                  sin cocer, y adelante el montón de arcilla. "Mesa": la boca del horno.
#  - cantera:      la cantera (QUARRY): un afloramiento de roca gris clara cortado en tres escalones anchos
#                  (los bloques claros) con la loma de rocas grandes alrededor, una grúa de pluma con el
#                  torno de ruedas y la polea que cuelga un bloque, bloques cortados sueltos, picos y la maza
#                  apoyados y las cuñas en la línea de corte del primer escalón ("Mesa"). Sin la casilla
#                  de palos del primer pedido: la referencia no la tiene y quedaba en el paso.
#  - barrero:      el pozo de arcilla (CLAY PIT): un hoyo bajo e irregular, naranja rojizo (la arcilla
#                  húmeda más oscura adentro, charcos), dos palas clavadas, una tabla cruzada y el montón
#                  de arcilla atrás. "Mesa": el borde de adelante.
#  - casa:         la casa (nivel 2): la planta de la choza (salmar_obras.py, 4,2 × 3,4, la puerta en el
#                  hastial de adelante, la ventana en +X, la chimenea atrás a la derecha), paredes de
#                  tablones horizontales entre postes sobre un zócalo de piedra baja, techo de tejas,
#                  ventana con dos postigos abiertos y chimenea de piedra. "Luz": el fuego de la ventana,
#                  como en la choza (el juego lo prende con leña).
#  - casa_piedra:  la casa de piedra (nivel 3): la misma planta con paredes de piedra gris clara (las
#                  esquineras más claras), el triángulo de los hastiales en entramado de madera, techo
#                  de tejas, chimenea, ventana de reja y un porche de tejas sobre la puerta. "Luz".
#  - almacen:      el almacén (5.35, docs/referencias/almacen/almacen_1_edificio.jpg): un galpón de tablas con el
#                  frente largo abierto, piso de tablas, techo de tejas a dos aguas con la cumbrera a lo largo, estantes
#                  al fondo con cueros enrollados, telas, abrigos y zapatos, y a la derecha el cobertizo de tejas de
#                  las dos carretillas. Las pilas de lo que guarda las pone el juego en el piso, adelante de los
#                  estantes (Sites "almacen": 6,8 × 3,0, el medio 0,9 m atrás del centro de la obra).
#  - armazon_<x>:  cada uno a medio hacer (postes, soleras y cabriadas; sin techo ni lo de adentro).
#  - pila_tablones, pila_tejas, pila_arcilla:  "Base" y las capas Capa_00 … Capa_05 (cada una apoya en
#                  las de abajo, que el juego muestra siempre antes).
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_curtiduria.py, salmar_curandera.py y salmar_obras.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = next((a.split("=", 1)[1] for a in argv if a.startswith("fotos=")), "/tmp/salmar_talleres_b_render")
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py, salmar_curtiduria.py y salmar_curandera.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16), "Puerta": (0.30, 0.19, 0.11),
    "Paja": (0.90, 0.72, 0.30), "Paja_Osc": (0.78, 0.58, 0.20), "Paja_Lomo": (0.60, 0.43, 0.14),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Hueco": (0.08, 0.06, 0.05),
    "Soga": (0.62, 0.52, 0.36), "Hierro": (0.25, 0.24, 0.24), "Agua": (0.30, 0.58, 0.78),
    "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    "Tabla": (0.66, 0.48, 0.30), "Tabla_Media": (0.56, 0.40, 0.24), "Tabla_Osc": (0.45, 0.31, 0.18),
    "Ladrillo": (0.62, 0.33, 0.24), "Ladrillo_Osc": (0.50, 0.26, 0.19), "Ventana_Luz": (1.0, 0.62, 0.26),
    "Hierba": (0.36, 0.52, 0.20), "Hierba_Seca": (0.56, 0.58, 0.28), "Lena_Corte": (0.86, 0.72, 0.50),
    # los talleres de materiales y las casas (fase 14)
    "Piedra_Clara": (0.69, 0.69, 0.67), "Piedra_Esquina": (0.79, 0.78, 0.75), "Mortero": (0.58, 0.56, 0.52),
    "Teja": (0.84, 0.38, 0.20), "Teja_Clara": (0.89, 0.45, 0.25), "Teja_Osc": (0.73, 0.31, 0.17), "Teja_Canal": (0.48, 0.19, 0.11),
    "Teja_Cruda": (0.86, 0.66, 0.50),   # la teja moldeada que se seca antes de entrar al horno
    "Arcilla": (0.80, 0.42, 0.24), "Arcilla_Clara": (0.88, 0.55, 0.35), "Arcilla_Osc": (0.66, 0.32, 0.18),
    "Arcilla_Humeda": (0.55, 0.25, 0.14), "Agua_Barro": (0.66, 0.40, 0.29),
    "Barro_Horno": (0.88, 0.71, 0.57), "Barro_Horno_Osc": (0.76, 0.58, 0.45), "Hollin": (0.17, 0.15, 0.14),
    "Brasa": (0.98, 0.50, 0.14), "Ceniza": (0.40, 0.38, 0.36),
    "Roca": (0.57, 0.58, 0.60), "Roca_Clara": (0.68, 0.69, 0.70), "Roca_Osc": (0.46, 0.47, 0.49), "Piedra_Corte": (0.77, 0.77, 0.76),
    "Tablon": (0.78, 0.60, 0.39), "Tablon_Osc": (0.68, 0.50, 0.31), "Aserrin": (0.90, 0.78, 0.55), "Foso": (0.22, 0.16, 0.11),
    "Revoque": (0.92, 0.88, 0.78), "Viga": (0.33, 0.22, 0.14), "Hierro_Claro": (0.62, 0.62, 0.64),
    "Flor_Roja": (0.84, 0.16, 0.13), "Flor_Amarilla": (0.97, 0.80, 0.20), "Hoja": (0.30, 0.52, 0.18),
    # el almacén (5.35, docs/referencias/almacen/almacen_1_edificio.jpg): lo que guarda en sus estantes
    "Cuero": (0.66, 0.46, 0.27), "Cuero_Osc": (0.34, 0.21, 0.12), "Tela": (0.90, 0.87, 0.78), "Tela_Gris": (0.62, 0.62, 0.60),
    "Abrigo": (0.46, 0.36, 0.27),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Hierro_Claro": (0.45, 0.6), "Agua": (0.15, 0.0), "Agua_Barro": (0.12, 0.0), "Arcilla_Humeda": (0.55, 0.0)}
GLOW = {"Ventana_Luz": 2.5}   # la luz del fuego en la ventana: la prende y la apaga el juego (como en la choza)
MATS = {}

def M(n):
    if n in MATS: return MATS[n]
    m = bpy.data.materials.new(n); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in PALETTE[n]], 1)
    rough, metal = FINISH.get(n, (0.9, 0.0))
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if n in GLOW:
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

def obox(P0, P1, n, w, d, mat, name="tabla"):
    """Una tabla o una viga de P0 a P1 (el eje), de `w` de ancho y `d` de grueso hacia `n`
    (la cara: n queda perpendicular al eje; el ancho va de costado, eje × n). Centrada en el eje."""
    a = Vector(P0); b = Vector(P1); t = (b - a).normalized(); n = Vector(n)
    n = (n - n.dot(t) * t).normalized(); s = t.cross(n).normalized()
    hw, hd = s * (w / 2), n * (d / 2)
    vs = [a - hw - hd, a + hw - hd, a + hw + hd, a - hw + hd, b - hw - hd, b + hw - hd, b + hw + hd, b - hw + hd]
    fs = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    o = mesh_obj(name, vs, fs, mat); _fix_normals(o)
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
    """Un sólido de revolución sobre Z: `profile` es [(radio, z)] (los de radio 0 cierran con un abanico)."""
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

def ladder(foot, top, width, rungs):
    fx, fy, fz = foot; tx, ty, tz = top
    for dx in (-width / 2, width / 2):
        beam((fx + dx, fy, fz), (tx + dx, ty, tz), 0.035, "Madera_Osc", 5)
    for k in range(1, rungs + 1):
        t = k / (rungs + 1)
        y = fy + (ty - fy) * t; z = fz + (tz - fz) * t
        beam((fx - width / 2, y, z), (fx + width / 2, y, z), 0.025, "Madera", 5)

def thatch_lean(x0, x1, yf, yb, zf, zb, rnd, rows=6, bundle=0.17):
    """El techo de paja de un agua: de adelante (yf, alto zf) hacia atrás (yb, bajo zb), en hileras de
    manojos angostos y desparejos de largo y de grueso (como las del techo de dos aguas de
    salmar_obras.py: con manojos anchos se leía como tablas), cada hilera con su fleco más oscuro, el
    borde de adelante cortado desparejo y los cantos de los costados."""
    run = math.hypot(yb - yf, zf - zb)
    tilt = -math.atan2(zf - zb, yb - yf)          # baja hacia +Y (atrás)
    dyn, dzn = (yb - yf) / run, (zb - zf) / run   # la pendiente, hacia abajo
    xc, over_x = (x0 + x1) / 2, (x1 - x0) / 2
    nb = max(6, round(2 * over_x / bundle)); bw = 2 * over_x / nb
    for kk in range(rows):
        t0 = kk / rows; t1 = (kk + 1.3) / rows; mid = (t0 + t1) / 2
        y = yf + (yb - yf) * mid
        z = zf + (zb - zf) * mid + 0.06 * (kk % 2)
        for b in range(nb):
            x = xc - over_x + (b + 0.5) * bw
            dl = rnd.uniform(-0.07, 0.09)
            box((bw + 0.03, (t1 - t0) * run + dl, 0.2 + rnd.uniform(-0.03, 0.04)), (x, y + dl * 0.5 * dyn, z + dl * 0.5 * dzn + rnd.uniform(-0.025, 0.025)),
                "Paja" if (kk + (b % 7 == 3) + (b % 11 == 5)) % 2 == 0 else "Paja_Osc", rot=(tilt + rnd.uniform(-0.03, 0.03), rnd.uniform(-0.03, 0.03), rnd.uniform(-0.02, 0.02)))
        if kk < rows - 1:   # el fleco de la hilera: manojos cortos, de largo desparejo
            ye = yf + (yb - yf) * (t1 - 0.02); ze = zf + (zb - zf) * (t1 - 0.02) + 0.06 * (kk % 2) + 0.12
            for b in range(nb + 4):
                x = xc - over_x + (b + 0.5) * (2 * over_x / (nb + 4))
                box((2 * over_x / (nb + 4) + 0.01, 0.15 + rnd.uniform(-0.03, 0.04), 0.07), (x, ye, ze + rnd.uniform(-0.02, 0.02)), "Paja_Lomo", rot=(tilt, 0, rnd.uniform(-0.05, 0.05)))
    for b in range(nb + 2):   # el borde de adelante, cortado desparejo y más oscuro
        x = xc - over_x + (b + 0.5) * (2 * over_x / (nb + 2))
        box((2 * over_x / (nb + 2) + 0.02, 0.28 + rnd.uniform(-0.05, 0.06), 0.18), (x, yf - 0.02, zf + rnd.uniform(-0.04, 0.03)), "Paja_Lomo", rot=(tilt + rnd.uniform(-0.08, 0.08), 0, rnd.uniform(-0.04, 0.04)))
    for sgn in (-1, 1):   # los cantos de los costados, gruesos
        box((0.2, run + 0.1, 0.22), (xc + sgn * (over_x - 0.05), (yf + yb) / 2, (zf + zb) / 2 + 0.04), "Paja_Lomo", rot=(tilt, 0, 0))

# ── Ayudantes nuevos: rocas, piedras, tejas, tablas ─────────────────────────
def crag(loc, size, mat, rnd, n=16, jit=0.16, blocky=False, sink=0.12, yaw=None, tilt=0.08):
    """Una roca angulosa: la cáscara convexa de puntos al azar (en un elipsoide o, con `blocky`, en las
    esquinas y los bordes de una caja), de caras grandes y planas como las de la referencia. `loc` es el
    pie al ras del suelo; `size` los semiejes; abajo queda enterrada `sink` (fracción del alto)."""
    sx, sy, sz = size
    bm = bmesh.new()
    if blocky:
        for cx in (-1, 1):
            for cy in (-1, 1):
                for cz in (-1, 1):
                    k = 1.0 - rnd.uniform(0.0, jit)
                    bm.verts.new((cx * sx * k, cy * sy * (1.0 - rnd.uniform(0.0, jit)), cz * sz * (1.0 - rnd.uniform(0.0, jit * 0.5))))
        for i in range(n - 8):   # algunos puntos en los bordes, para que no sea una caja
            ax = rnd.randrange(3); p = [rnd.choice((-1, 1)) * (1.0 - rnd.uniform(0.02, jit)) for _ in range(3)]
            p[ax] = rnd.uniform(-0.8, 0.8)
            bm.verts.new((p[0] * sx, p[1] * sy, p[2] * sz))
    else:
        for i in range(n):
            u = rnd.uniform(-1, 1); a = rnd.uniform(0, math.tau); r = math.sqrt(1 - u * u); k = rnd.uniform(1.0 - jit, 1.0)
            bm.verts.new((sx * r * math.cos(a) * k, sy * r * math.sin(a) * k, sz * u * k))
    res = bmesh.ops.convex_hull(bm, input=list(bm.verts))
    junk = list({g for g in res.get("geom_interior", []) + res.get("geom_unused", []) if isinstance(g, bmesh.types.BMVert) and g.is_valid})
    if junk: bmesh.ops.delete(bm, geom=junk, context="VERTS")
    me = bpy.data.meshes.new("roca"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("roca", me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(M(mat)); _fix_normals(o)
    o.rotation_euler = (rnd.uniform(-tilt, tilt), rnd.uniform(-tilt, tilt), rnd.uniform(0, math.tau) if yaw is None else yaw)
    o.location = (loc[0], loc[1], loc[2] + sz * (1.0 - 2 * sink))
    return o

def mound(cx, cy, r, h, mat, rnd, sides=11, sy=1.0, jit=0.12, z=0.0):
    """Un montón (de arcilla, de tierra, de aserrín): un domo bajo y facetado, desparejo."""
    o = lathe([(0.0, 0.0), (r, 0.0), (r * 0.82, h * 0.42), (r * 0.48, h * 0.85), (r * 0.12, h), (0.0, h * 0.98)], mat, sides=sides, name="monton")
    for v in o.data.vertices:
        if v.co.z > 0.001:
            k = 1.0 + rnd.uniform(-jit, jit)
            v.co.x *= k; v.co.y *= k; v.co.z *= 1.0 + rnd.uniform(-jit, jit)
    o.scale = (1.0, sy, 1.0); o.location = (cx, cy, z); o.rotation_euler.z = rnd.uniform(0, math.tau)
    return o

def slab(ax, f, s0, s1, z0, z1, thick, mat, holes=()):
    """Una pared lisa (el relleno detrás de las piedras o de las tablas, el revoque) a lo largo de `ax`
    ("x" o "y") en la coordenada fija `f`, de s0 a s1 y de z0 a z1, con los vanos `holes`
    [(s0, s1, z0, z1)]."""
    pieces = []
    cur = s0
    for (h0, h1, hz0, hz1) in sorted(holes):
        if h0 > cur: pieces.append((cur, h0, z0, z1))
        if hz0 > z0: pieces.append((max(h0, s0), min(h1, s1), z0, hz0))
        if hz1 < z1: pieces.append((max(h0, s0), min(h1, s1), hz1, z1))
        cur = max(cur, h1)
    if cur < s1: pieces.append((cur, s1, z0, z1))
    for (a, b, za, zb) in pieces:
        if b - a < 0.005 or zb - za < 0.005: continue
        if ax == "x": box((b - a, thick, zb - za), ((a + b) / 2, f, (za + zb) / 2), mat)
        else: box((thick, b - a, zb - za), (f, (a + b) / 2, (za + zb) / 2), mat)

def _cut(segs, g0, g1):
    out = []
    for (a, b) in segs:
        if b <= g0 or a >= g1: out.append((a, b, False, False)); continue
        if a < g0: out.append((a, g0, False, True))
        if b > g1: out.append((g1, b, True, False))
    return out

STONE_MATS = ("Piedra_Clara", "Piedra", "Piedra_Clara", "Piedra_Osc", "Piedra_Clara")

def stone_walls(Wo, Do, t, z0, heights, rnd, gaps=None, quoin=None, jamb=None, mats=STONE_MATS, lmin=0.32, lmax=0.62, core="Mortero"):
    """Paredes de piedra en hiladas (Wo × Do por afuera, `t` de grueso), de z0 hacia arriba con las alturas
    `heights`. En las esquinas las piedras se traban: una hilada la cruzan las paredes de adelante y atrás,
    la siguiente las de los costados; con `quoin`, la piedra de la esquina es la esquinera (más clara y
    larga) y con `jamb` las del borde de los vanos. `gaps`: {"front"|"back"|"left"|"right": [(s0, s1,
    z_hasta)]} (s: la x adelante y atrás, la y en los costados). Atrás, el mortero (lo que se ve en las
    juntas). Devuelve el alto de arriba. Los vanos cortan las hiladas que empiezan entre z_desde y z_hasta
    (que conviene que caigan en las juntas: el dintel o el alféizar los pone quien llama)."""
    gaps = gaps or {}
    walls = {"front": ("x", -Do / 2 + t / 2, -1), "back": ("x", Do / 2 - t / 2, 1), "left": ("y", -Wo / 2 + t / 2, -1), "right": ("y", Wo / 2 - t / 2, 1)}
    ztop = z0 + sum(heights)
    for w, (ax, f, sg) in walls.items():   # el mortero, sin los vanos
        s0, s1 = (-Wo / 2 + 0.03, Wo / 2 - 0.03) if ax == "x" else (-Do / 2 + t, Do / 2 - t)
        holes = [(g0, g1, gz0, gz1) for (g0, g1, gz0, gz1) in gaps.get(w, [])]
        slab(ax, f, s0, s1, z0 + 0.01, ztop - 0.015, t - 0.07, core, holes)
    z = z0
    for k, h in enumerate(heights):
        for w, (ax, f, sg) in walls.items():
            longc = (k % 2 == 0) == (ax == "x")
            if ax == "x": s0, s1 = (-Wo / 2, Wo / 2) if longc else (-Wo / 2 + t, Wo / 2 - t)
            else: s0, s1 = (-Do / 2, Do / 2) if longc else (-Do / 2 + t, Do / 2 - t)
            # las piedras: la de cada punta es la esquinera (en las hiladas que cruzan la esquina)
            q = rnd.uniform(0.46, 0.58) if (quoin and longc) else None
            segs, pos = [], s0
            if q: segs.append((s0, s0 + q, "q")); pos = s0 + q
            end = s1 - q if q else s1
            while pos < end - 0.04:
                l = rnd.uniform(lmin, lmax)
                if end - (pos + l) < lmin * 0.55: l = end - pos
                segs.append((pos, pos + l, None)); pos += l
            if q: segs.append((s1 - q, s1, "q"))
            for (a, b, kind) in segs:
                pieces = [(a, b, False, False)]
                for (g0, g1, gz0, gz1) in gaps.get(w, []):
                    if gz0 - 0.01 <= z < gz1 - 0.01:
                        cut = []
                        for (pa, pb, pl, pr) in pieces:
                            for (qa, qb, ql, qr) in _cut([(pa, pb)], g0, g1): cut.append((qa, qb, pl or ql, pr or qr))
                        pieces = cut
                for (pa, pb, cl, cr) in pieces:
                    if pb - pa < 0.07: continue
                    mat = quoin if kind == "q" else (jamb if (jamb and (cl or cr)) else rnd.choice(mats))
                    out = 0.03 if kind == "q" else rnd.uniform(-0.005, 0.02)
                    L, H = pb - pa - 0.024, h - 0.026
                    c = (pa + pb) / 2
                    rz = rnd.uniform(-0.012, 0.012)
                    if ax == "x": box((L, t + out, H), (c, f + sg * out / 2, z + h / 2), mat, rot=(rnd.uniform(-0.01, 0.01), 0, rz))
                    else: box((t + out, L, H), (f + sg * out / 2, c, z + h / 2), mat, rot=(0, rnd.uniform(-0.01, 0.01), rz))
        z += h
    return ztop

class Acc:
    """Muchas piezas chicas (las tejas) juntadas en una malla por material, sin un objeto por pieza."""
    def __init__(self): self.d = {}
    def add(self, mat, verts, faces):
        V, F = self.d.setdefault(mat, ([], []))
        o = len(V); V.extend(verts); F.extend([tuple(i + o for i in f) for f in faces])
    def build(self, name="tejas"):
        for mat, (V, F) in self.d.items():
            if V:
                o = mesh_obj(name, V, F, mat); _fix_normals(o)
        self.d = {}

def arch_seg(acc, mat, S, E, v, n, w0, h0, w1, h1):
    """Una teja curva (o la cumbrera): media caña facetada de S a E, `v` a lo ancho y `n` hacia la
    panza; cerrada abajo (12 triángulos). En S mide w0 × h0 y en E w1 × h1 (la boca de la teja)."""
    S, E, v, n = Vector(S), Vector(E), Vector(v), Vector(n)
    def ring(P, w, h): return [P - v * w / 2, P - v * w * 0.28 + n * h * 0.86, P + v * w * 0.28 + n * h * 0.86, P + v * w / 2]
    acc.add(mat, ring(S, w0, h0) + ring(E, w1, h1), [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 3, 2, 1), (4, 5, 6, 7)])

TILE_PICK = ("Teja", "Teja", "Teja", "Teja", "Teja", "Teja", "Teja_Clara", "Teja_Clara", "Teja_Osc")

def tile_plane(acc, A, u, v, n, run, span, rnd, rib=0.27, course=0.36, deck=0.05, pick=TILE_PICK):
    """Un agua de tejas: la base oscura (las canales) y encima las cobijas en hileras, de A (el medio del
    borde de arriba, sobre la base) hacia abajo por `u`; `v` a lo ancho, `n` hacia arriba. Cada hilera
    termina un poco levantada sobre la de abajo: se lee el escalón de las tejas."""
    A, u, v, n = Vector(A), Vector(u), Vector(v), Vector(n)
    obox(A - n * (deck / 2), A + u * run - n * (deck / 2), n, span + 0.02, deck, "Teja_Canal", name="base_tejas")
    nr = max(2, round(span / rib)); rw = span / nr
    nc = max(1, round(run / course))
    for k in range(nc):
        t0 = max(0.0, k * run / nc - 0.05); t1 = run if k == nc - 1 else (k + 1) * run / nc + 0.015
        for j in range(nr):
            off = -span / 2 + (j + 0.5) * rw + rnd.uniform(-0.006, 0.006)
            P = A + v * off
            arch_seg(acc, rnd.choice(pick), P + u * t0 + n * 0.004, P + u * t1 + n * 0.03, v, n, rw * 0.74, 0.06, rw * 0.84, 0.075)

def tile_roof(Wh, top, pitch_deg, eave_out, over_y, rnd, deck=0.06):
    """El techo de tejas a dos aguas de las casas (la cumbrera a lo largo de Y, como la choza): `Wh` es
    el medio ancho hasta la cara de afuera de la pared y `top` el alto de arriba de la pared. Devuelve
    el alto de la cumbrera (arriba de la base) y la función del alto de abajo de la base en cada x."""
    p = math.radians(pitch_deg); tp = math.tan(p)
    Z0 = top + deck + Wh * tp
    run = (Wh + eave_out) / math.cos(p)
    acc = Acc()
    for sgn in (-1, 1):
        u = (sgn * math.cos(p), 0, -math.sin(p)); n = (sgn * math.sin(p), 0, math.cos(p))
        tile_plane(acc, (0, 0, Z0), u, (0, 1, 0), n, run, 2 * over_y, rnd, deck=deck)
    k = max(2, round((2 * over_y + 0.1) / 0.38)); L = (2 * over_y + 0.1) / k
    for j in range(k):   # la cumbrera: tejas grandes encimadas a lo largo
        y0 = -over_y - 0.05 + j * L
        arch_seg(acc, "Teja_Osc" if j % 2 else "Teja", (0, y0 - 0.03, Z0 - 0.1), (0, y0 + L, Z0 - 0.08), (1, 0, 0), (0, 0, 1), 0.42, 0.2, 0.46, 0.22)
    acc.build()
    return Z0, (lambda x: Z0 - deck - abs(x) * tp)

def barge_boards(xe, ze, Z0, y, deck=0.06):
    """Las tablas de borde de los hastiales, bajo el canto de las tejas."""
    for sgn in (-1, 1):
        obox((sgn * xe, y, ze - deck - 0.06), (0, y, Z0 - deck - 0.06), (0, 1 if y > 0 else -1, 0), 0.16, 0.05, "Madera_Osc")

def board_row(P0, P1, n_out, z_up, w, d, mat, tilt=0.09):
    """Una tabla de pared (tinglado): el borde de abajo un poco afuera."""
    n = Vector(n_out) * math.cos(tilt) + Vector((0, 0, 1)) * math.sin(tilt)
    obox(P0, P1, n, w, d, mat)

def tool_axes(foot, top, side=(1, 0, 0)):
    f, t = Vector(foot), Vector(top)
    ax = (t - f).normalized(); s = Vector(side); s = (s - s.dot(ax) * ax)
    if s.length < 1e-3: s = Vector((0, 1, 0)); s = s - s.dot(ax) * ax
    s.normalize(); return f, t, ax, s, ax.cross(s)

def shovel(foot, top, side=(1, 0, 0)):
    """Una pala: el cabo, la manija en D y la hoja de hierro (la punta en `foot`)."""
    f, t, ax, s, nn = tool_axes(foot, top, side)
    beam(f + ax * 0.26, t, 0.021, "Madera", 6)
    obox(t - s * 0.07, t + s * 0.07, ax, 0.04, 0.04, "Madera_Osc")
    obox(f, f + ax * 0.3, nn, 0.22, 0.02, "Hierro")
    obox(f + ax * 0.28, f + ax * 0.33, nn, 0.06, 0.05, "Hierro")

def pickaxe(foot, top, side=(1, 0, 0)):
    """Un pico: el cabo de `foot` a `top` y la cabeza de hierro curva, de dos puntas."""
    f, t, ax, s, nn = tool_axes(foot, top, side)
    beam(f, t, 0.022, "Madera", 6)
    for sg in (-1, 1):
        obox(t, t + s * sg * 0.28 - ax * 0.07, nn, 0.045, 0.04, "Hierro")

def sledge(foot, top, side=(1, 0, 0)):
    f, t, ax, s, nn = tool_axes(foot, top, side)
    beam(f, t, 0.022, "Madera", 6)
    obox(t - s * 0.12, t + s * 0.12, nn, 0.1, 0.1, "Hierro")

def bucket(x, y, z, water=True):
    lathe([(0, 0), (0.13, 0), (0.15, 0.27), (0.13, 0.27), (0.115, 0.03), (0, 0.03)], "Tabla_Osc", sides=10).location = (x, y, z)
    for dz, r in ((0.05, 0.138), (0.21, 0.148)):
        cyl(r, 0.025, (x, y, z + dz), "Hierro", verts=10)
    if water: cyl(0.125, 0.01, (x, y, z + 0.22), "Agua", verts=10)

def trodden(cx, cy, rx, ry, rnd, mat="Tierra_Osc", n=18):
    """La tierra pisada: una mancha irregular (no un cuadrado)."""
    ring = []
    for i in range(n):
        a = i * math.tau / n; k = 1.0 + rnd.uniform(-0.1, 0.1)
        ring.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k, 0.008 + rnd.uniform(0, 0.006)))
    mesh_obj("tierra", [(cx, cy, 0.012)] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

def chips(cx, cy, rx, ry, n, rnd, mats, rmin=0.025, rmax=0.07, z=0.0):
    for k in range(n):
        a = rnd.uniform(0, math.tau); d = math.sqrt(rnd.random())
        r = rnd.uniform(rmin, rmax)
        o = bead(r, (0, 0, 0), rnd.choice(mats), 0.6); o.location = (cx + math.cos(a) * rx * d, cy + math.sin(a) * ry * d, z + r * 0.3)
        o.rotation_euler.z = rnd.uniform(0, 3); o.scale = (rnd.uniform(0.8, 1.4), rnd.uniform(0.7, 1.1), 1.0)

def ring_pts(cx, cy, a, b, z, noise, power=2.0):
    """Un anillo (CCW visto de arriba) en una elipse o un rectángulo redondeado (`power` grande),
    con el ruido por ángulo `noise` (el mismo para todos los anillos: así la forma es una sola)."""
    n = len(noise); pts = []
    for i in range(n):
        t = math.tau * i / n; c, s = math.cos(t), math.sin(t)
        e = 2.0 / power
        x = a * math.copysign(abs(c) ** e, c); y = b * math.copysign(abs(s) ** e, s)
        pts.append(Vector((cx + x * noise[i], cy + y * noise[i], z)))
    return pts

def band(inner, outer, mat):
    """La cara entre dos anillos (de adentro hacia afuera): de frente hacia arriba / hacia el centro."""
    n = len(inner)
    mesh_obj("banda", inner + outer, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], mat)

def fan(ring, center, mat):
    n = len(ring)
    mesh_obj("disco", [center] + ring, [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], mat)

# ── El sólido (lo que se recorta de la malla): se mide de lo que se arma ────
SOLID = {}      # pieza → [xmin, ymin, xmax, ymax] (Blender)
CUR = {"name": None}

def solid(fn):
    """Lo que arma `fn` cuenta para la huella sólida de la pieza (se mide de los vértices)."""
    before = set(bpy.context.scene.objects)
    out = fn()
    bpy.context.view_layer.update()
    bb = SOLID.setdefault(CUR["name"], [1e9, 1e9, -1e9, -1e9])
    for o in set(bpy.context.scene.objects) - before:
        if o.type != "MESH": continue
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            if p.z < 0.02 and o.data.materials and o.data.materials[0].name.startswith(("Tierra", "Aserrin", "Ceniza")): continue
            bb[0] = min(bb[0], p.x); bb[1] = min(bb[1], p.y); bb[2] = max(bb[2], p.x); bb[3] = max(bb[3], p.y)
    return out

# Lo que el juego necesita de cada taller (Blender: x, y): la Mesa (adonde mira el que trabaja; el juego
# lo para a 0,9 m, del lado de donde viene), donde se para y la pila sugerida (centro y huella).
INFO = {}

# ═══════════════════════════════════════════════════════════════════════════
#  1. El aserradero (SAWPIT)
# ═══════════════════════════════════════════════════════════════════════════
AS_PX, AS_PY = 1.95, 1.3             # los postes del cobertizo
AS_ZF, AS_ZB = 2.85, 2.15            # el alto de las soleras adelante y atrás (alto adelante: se ve abajo)
AS_PIT = (0.0, 0.05, 2.7, 0.8)       # el foso: centro x, y, largo (X) y ancho (Y) por adentro
AS_CURB = 0.26                       # el borde de piedra
AS_CROSS = 0.6                       # arriba de los travesaños de los caballetes
AS_LOG_R = 0.25
AS_CUT_X = 0.35                      # hasta dónde llegó el corte (de +X hacia acá)
AS_TRESTLES = (-0.95, 1.05)
AS_MESA = (AS_CUT_X, AS_PIT[1] - AS_PIT[3] / 2 - 0.05 - AS_CURB - 0.13)   # 0,13 m delante del borde de piedra (el sólido)
AS_TOCA = (AS_CUT_X, AS_MESA[1] - 0.9)

def saw_pit(rnd, dug_only=False):
    """El foso: el fondo oscuro, el forro de tablas y el borde de piedra (al ras, nada bajo el suelo)."""
    cx, cy, L, Wd = AS_PIT
    box((L, Wd, 0.02), (cx, cy, 0.012), "Foso")
    for sy in (-1, 1):   # el forro de tablas, por adentro
        box((L + 0.06, 0.05, 0.2), (cx, cy + sy * (Wd / 2 + 0.025), 0.1), "Tabla_Osc")
    for sx in (-1, 1):
        box((0.05, Wd, 0.2), (cx + sx * (L / 2 + 0.025), cy, 0.1), "Tabla_Osc")
    for k in range(5):   # las tablas del forro se ven de a una: juntas oscuras
        x = cx - L / 2 + (k + 0.5) * L / 5
        for sy in (-1, 1): box((0.02, 0.02, 0.19), (x + L / 10, cy + sy * (Wd / 2 - 0.002), 0.1), "Madera_Osc")
    # el borde de piedra: piedras chatas en fila, trabadas en las esquinas
    C = AS_CURB
    ox, oy = L / 2 + 0.05, Wd / 2 + 0.05
    for (ax, f, s0, s1) in (("x", cy - oy - C / 2, cx - ox - C, cx + ox + C), ("x", cy + oy + C / 2, cx - ox - C, cx + ox + C),
                            ("y", cx - ox - C / 2, cy - oy, cy + oy), ("y", cx + ox + C / 2, cy - oy, cy + oy)):
        pos = s0
        while pos < s1 - 0.05:
            l = rnd.uniform(0.32, 0.55)
            if s1 - (pos + l) < 0.2: l = s1 - pos
            c = pos + l / 2; h = rnd.uniform(0.14, 0.19)
            mat = rnd.choice(("Piedra_Clara", "Piedra", "Piedra_Clara", "Piedra_Osc"))
            if ax == "x": crag((c, f, 0.0), ((l - 0.03) / 2, C / 2 * rnd.uniform(0.85, 1.0), h / 2), mat, rnd, blocky=True, jit=0.12, sink=0.1, yaw=rnd.uniform(-0.04, 0.04))
            else: crag((f, c, 0.0), (C / 2 * rnd.uniform(0.85, 1.0), (l - 0.03) / 2, h / 2), mat, rnd, blocky=True, jit=0.12, sink=0.1, yaw=rnd.uniform(-0.04, 0.04))
            pos += l

def trestle(x, rnd):
    """Un caballete bajo: dos patas en A a cada lado del foso (sobre el borde) y el travesaño arriba."""
    cy = AS_PIT[1]; foot = AS_PIT[3] / 2 + 0.05 + AS_CURB / 2
    for sx in (-0.13, 0.13):
        beam((x + sx, cy - foot, 0.1), (x + sx * 0.3, cy - 0.3, AS_CROSS - 0.05), 0.045, "Madera_Osc", 6)
        beam((x + sx, cy + foot, 0.1), (x + sx * 0.3, cy + 0.3, AS_CROSS - 0.05), 0.045, "Madera_Osc", 6)
    box((0.16, foot * 2 + 0.1, 0.12), (x, cy, AS_CROSS - 0.06), "Madera")
    for sy in (-1, 1):   # las cuñas que no dejan rodar el tronco
        box((0.12, 0.08, 0.07), (x, cy + sy * (AS_LOG_R * 0.72), AS_CROSS + 0.03), "Madera_Osc", rot=(sy * 0.5, 0, 0))

def sawn_log(rnd):
    """El tronco sobre los caballetes: entero de −X hasta el corte y de ahí en tablones (de canto, como
    los saca la sierra), con la corteza arriba y en los de afuera; el hilo entintado arriba."""
    cy = AS_PIT[1]; R = AS_LOG_R; zc = AS_CROSS + R
    x0, x1 = -1.65, 1.6
    beam((x0, cy, zc), (AS_CUT_X, cy, zc), R, "Corteza", 9)
    beam((x0 - 0.01, cy, zc), (x0 + 0.01, cy, zc), R * 0.9, "Tronco_Corte", 9)
    beam((x0 + 0.5, cy, zc + R * 0.97), (AS_CUT_X - 0.02, cy, zc + R * 0.97), 0.008, "Hollin", 4)   # el hilo entintado
    tb, gap = 0.09, 0.016
    for k, yc in enumerate((-1.5, -0.5, 0.5, 1.5)):
        y = cy + yc * (tb + gap)
        outer = abs(yc) > 1
        hh = R * (1.45 if outer else 1.9)
        spread = (0.012 if yc > 0 else -0.012) * (2 if outer else 1)
        mat = "Tablon" if k % 2 else "Tablon_Osc"
        zm = AS_CROSS + hh / 2   # apoyados en los travesaños
        box((x1 - AS_CUT_X, tb, hh), ((AS_CUT_X + x1) / 2, y, zm), mat, rot=(0, 0, spread * 0.4))
        box((x1 - AS_CUT_X - 0.02, tb * 0.9, 0.03), ((AS_CUT_X + x1) / 2, y, zm + hh / 2 + 0.01), "Corteza", rot=(0, 0, spread * 0.4))
        if outer: box((x1 - AS_CUT_X - 0.02, 0.03, hh * 0.8), ((AS_CUT_X + x1) / 2, y + (0.05 if yc > 0 else -0.05), zm), "Corteza", rot=(0, 0, spread * 0.4))
    # aserrín encima, junto al corte
    for k in range(5): bead(0.03, (AS_CUT_X + 0.04 + k * 0.05, cy + rnd.uniform(-0.12, 0.12), zc + R * 0.95), "Aserrin", 0.5)

def pit_saw():
    """La sierra larga de dos hombres, metida en el corte (el plano del corte: y = el medio del foso):
    la hoja en diagonal con los dientes abajo, una manija arriba (para el de arriba) y la otra en el
    foso."""
    cy = AS_PIT[1]
    top = Vector((AS_CUT_X + 0.75, cy, 1.85)); bot = Vector((AS_CUT_X - 0.2, cy, 0.18))
    ax = (top - bot).normalized(); s = Vector((0, 1, 0)); nn = ax.cross(s)
    if nn.x < 0: nn = -nn   # el lomo de la hoja mira hacia +X (los dientes, hacia donde falta cortar)
    obox(bot, top, (0, 1, 0), 0.14, 0.008, "Hierro_Claro", name="hoja")   # la hoja, ancha en el plano del corte
    n_teeth = 22
    acc = Acc()
    for i in range(n_teeth):   # los dientes: triángulos en el borde de −X
        a = bot.lerp(top, (i + 0.1) / n_teeth) - nn * 0.068; b = bot.lerp(top, (i + 0.9) / n_teeth) - nn * 0.068
        m = (a + b) / 2 - nn * 0.04
        dy = Vector((0, 0.005, 0))
        acc.add("Hierro", [a - dy, b - dy, m - dy, a + dy, b + dy, m + dy], [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
    acc.build("dientes")
    for P in (top, bot):   # las manijas: un travesaño a lo largo de Y y el puño
        beam(P - Vector((0, 0.26, 0)), P + Vector((0, 0.26, 0)), 0.03, "Madera", 6)
        obox(P - ax * 0.12 * (1 if P is top else -1), P, (0, 1, 0), 0.07, 0.03, "Madera_Osc")

def plank_stack(cx, cy, length, layers, rnd, along="y", per=3, w=0.24, th=0.07):
    """Una pila de tablones de la misma dirección sobre dos durmientes, con separadores entre capas."""
    sl = length / 2
    for s in (-sl * 0.6, sl * 0.6):   # los durmientes
        if along == "y": box((per * (w + 0.03) + 0.1, 0.1, 0.1), (cx, cy + s, 0.05), "Madera_Osc")
        else: box((0.1, per * (w + 0.03) + 0.1, 0.1), (cx + s, cy, 0.05), "Madera_Osc")
    z = 0.1
    for k in range(layers):
        for i in range(per):
            off = (i - (per - 1) / 2) * (w + 0.03) + rnd.uniform(-0.015, 0.015)
            dl = rnd.uniform(-0.05, 0.05); mat = rnd.choice(("Tablon", "Tablon_Osc", "Tablon", "Tabla"))
            if along == "y":
                box((w, length + dl, th), (cx + off, cy + dl / 2, z + th / 2), mat, rot=(0, 0, rnd.uniform(-0.012, 0.012)))
                for sg in (-1, 1): box((w - 0.01, 0.012, th - 0.008), (cx + off, cy + dl / 2 + sg * (length + dl) / 2, z + th / 2), "Tronco_Corte")
            else:
                box((length + dl, w, th), (cx + dl / 2, cy + off, z + th / 2), mat, rot=(0, 0, rnd.uniform(-0.012, 0.012)))
                for sg in (-1, 1): box((0.012, w - 0.01, th - 0.008), (cx + dl / 2 + sg * (length + dl) / 2, cy + off, z + th / 2), "Tronco_Corte")
        z += th
        if k < layers - 1:   # los separadores
            for s in (-sl * 0.6, sl * 0.6):
                if along == "y": box((per * (w + 0.03), 0.05, 0.035), (cx, cy + s, z + 0.0175), "Madera_Osc")
                else: box((0.05, per * (w + 0.03), 0.035), (cx + s, cy, z + 0.0175), "Madera_Osc")
            z += 0.035
    return z

def sawdust(rnd):
    cx, cy = AS_PIT[0], AS_PIT[1]
    mound(AS_CUT_X - 0.05, cy, 0.32, 0.11, "Aserrin", rnd, sy=0.75, z=0.015)      # bajo el corte, en el foso
    for (px, py, a, b) in ((AS_CUT_X - 0.15, AS_MESA[1] - 0.22, 0.42, 0.2), (AS_CUT_X + 0.35, AS_MESA[1] - 0.4, 0.25, 0.14), (-0.9, AS_MESA[1] - 0.15, 0.3, 0.13)):   # el que sacaron por adelante: manchas chatas
        nz = [rnd.uniform(0.75, 1.15) for _ in range(9)]
        fan(ring_pts(px, py, a, b, 0.018, nz), Vector((px, py, 0.026)), "Aserrin")
    chips(AS_CUT_X - 0.1, AS_MESA[1] - 0.45, 0.7, 0.35, 16, rnd, ("Aserrin", "Lena_Corte"), 0.02, 0.04)

def sawmill_shed(rnd, roof=True):
    X, Y = AS_PX, AS_PY
    for x in (-X, X):
        for (y, z) in ((-Y, AS_ZF), (Y, AS_ZB)):
            beam((x, y, 0.0), (x, y, z), 0.1, "Corteza", 8)
            crag((x, y, 0.0), (0.22, 0.22, 0.08), "Piedra_Osc", rnd, blocky=True, jit=0.15, sink=0.2)
    log_x(-X - 0.25, X + 0.25, -Y, AS_ZF, 0.1, rnd)
    log_x(-X - 0.25, X + 0.25, Y, AS_ZB, 0.1, rnd)
    for x in (-X, -X / 3, X / 3, X):   # los cabios, de adelante (alto) a atrás
        beam((x, -Y - 0.3, AS_ZF + 0.1 + 0.3 * (AS_ZF - AS_ZB) / (2 * Y)), (x, Y + 0.3, AS_ZB + 0.1 - 0.3 * (AS_ZF - AS_ZB) / (2 * Y)), 0.055, "Madera_Osc", 6)
    for x in (-X, X):   # los jabalcones, adelante
        sx = 1 if x < 0 else -1
        beam((x, -Y, AS_ZF - 0.55), (x + sx * 0.5, -Y, AS_ZF - 0.06), 0.04, "Madera", 5)
        beam((x, Y, AS_ZB - 0.5), (x + sx * 0.45, Y, AS_ZB - 0.06), 0.04, "Madera", 5)
    if roof:
        sl = (AS_ZF - AS_ZB) / (2 * Y)
        thatch_lean(-X - 0.38, X + 0.38, -Y - 0.38, Y + 0.38, AS_ZF + 0.24 + 0.38 * sl, AS_ZB + 0.24 - 0.38 * sl, rnd, rows=6)

def sawmill():
    rnd = random.Random(401)
    trodden(0.0, -0.2, 3.1, 2.5, rnd)
    solid(lambda: saw_pit(rnd))
    sawmill_shed(rnd)
    for x in AS_TRESTLES: trestle(x, rnd)
    sawn_log(rnd)
    pit_saw()
    sawdust(rnd)
    solid(lambda: plank_stack(-2.6, 0.18, 1.6, 4, rnd, along="y", per=3))   # los tablones ya hechos, a la izquierda (sin pasar del frente del foso)
    for k in range(3):   # los costeros (la corteza que sale primero), apoyados en el poste de adelante a la izquierda
        box((0.16, 0.05, 1.5 + k * 0.08), (-AS_PX + 0.25 + k * 0.17, -AS_PY - 0.25, 0.72 + k * 0.04), "Corteza_Osc" if k % 2 else "Corteza", rot=(-0.18, 0.0, 0.05 * k))
    # el tajo con el hacha (la herramienta del aserrador), adelante a la derecha
    bx, by = 1.5, -1.95
    cyl(0.26, 0.42, (bx, by, 0.21), "Corteza_Osc", verts=9)
    cyl(0.235, 0.03, (bx, by, 0.43), "Tronco_Corte", verts=9)
    beam((bx + 0.04, by, 0.45), (bx + 0.36, by - 0.14, 0.98), 0.026, "Madera", 5)
    box((0.06, 0.18, 0.15), (bx + 0.03, by + 0.02, 0.5), "Hierro", rot=(0.2, 0.3, -0.5))
    empty("Mesa", (AS_MESA[0], AS_MESA[1], 0.0))
    empty("Toca", (AS_TOCA[0], AS_TOCA[1], 0.0))
    INFO["aserradero"] = {"mesa": AS_MESA, "toca": AS_TOCA, "pila": (3.3, 0.2, 1.6, 1.6)}

def sawmill_frame():
    rnd = random.Random(402)
    trodden(0.0, -0.2, 3.1, 2.5, rnd)
    saw_pit(rnd)
    sawmill_shed(rnd, roof=False)
    ladder((1.2, -AS_PY - 0.9, 0.0), (1.2, -AS_PY - 0.1, AS_ZF + 0.1), 0.42, 7)
    for (x, z) in ((0.0, 0.13), (0.27, 0.13), (0.135, 0.36)):   # troncos esperando, a la izquierda
        log_y(-1.0, 1.0, -2.75 + x, z, 0.13, rnd)
    for k in range(3):   # tablas sueltas, adelante a la izquierda
        box((1.6, 0.22, 0.05), (-1.1 + k * 0.06, -2.0 - k * 0.2, 0.025 + (0.05 if k == 1 else 0.0)), "Tabla" if k % 2 else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.1, 0.1)))

# ═══════════════════════════════════════════════════════════════════════════
#  2. El horno de tejas (TILE KILN)
# ═══════════════════════════════════════════════════════════════════════════
HT_K = (0.0, 0.35)          # el centro del horno
HT_RING = 1.15              # el radio de la base de piedra (al medio de las piedras)
HT_BASE_H = 0.5
HT_DOME = [(1.1, 0.0), (1.11, 0.2), (1.07, 0.48), (0.95, 0.8), (0.76, 1.08), (0.5, 1.3), (0.23, 1.42), (0.0, 1.46)]   # (radio, alto sobre la base)
HT_MOUTH = 0.34             # medio ancho de la boca (rad)
HT_LEFT = (-2.15, 0.35)      # el estante con techito (izquierda)
HT_RIGHT = (2.15, 0.35)      # el secadero abierto (derecha)
HT_MESA = (0.0, HT_K[1] - HT_RING - 0.37)   # 0,13 m delante de la leña de la boca (el sólido)
HT_TOCA = (0.0, HT_MESA[1] - 0.9)

def kiln_base(rnd):
    """La base de piedra: dos hiladas en anillo con la boca al frente, el relleno de barro adentro."""
    kx, ky = HT_K
    cyl(HT_RING - 0.1, HT_BASE_H - 0.02, (kx, ky, HT_BASE_H / 2), "Mortero", verts=14)
    for k, (z0, h) in enumerate(((0.0, 0.26), (0.26, 0.24))):
        n = 13; off = 0.5 * (k % 2)
        for i in range(n):
            a = (i + off) * math.tau / n
            if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < HT_MOUTH + 0.12: continue
            arc = math.tau * HT_RING / n
            crag((kx + math.cos(a) * HT_RING, ky + math.sin(a) * HT_RING, z0), (0.17, (arc - 0.04) / 2, h / 2), rnd.choice(("Piedra_Clara", "Piedra", "Piedra_Clara")), rnd,
                 blocky=True, jit=0.1, sink=0.0, yaw=a, tilt=0.02)
    # la boca del fogón: las jambas, lo oscuro, las brasas y la leña adentro (la bóveda sigue el arco arriba)
    my = ky - HT_RING
    for sx in (-1, 1):
        crag((kx + sx * 0.39, my, 0.0), (0.13, 0.18, 0.26), "Piedra_Osc", rnd, blocky=True, jit=0.08, sink=0.0, tilt=0.0, yaw=0.0)
    box((0.58, 0.3, 0.52), (kx, my + 0.08, 0.26), "Hueco")
    for k in range(5):
        bead(rnd.uniform(0.035, 0.055), (kx - 0.18 + k * 0.09, my - 0.06, 0.05), "Brasa", 0.6)
    for k in range(3):   # leña asomando de la boca
        beam((kx - 0.15 + k * 0.15, my - 0.22, 0.09 + 0.02 * (k % 2)), (kx - 0.1 + k * 0.12, my + 0.25, 0.12), 0.055, "Corteza" if k % 2 else "Corteza_Osc", 6)
        cyl(0.048, 0.02, (kx - 0.15 + k * 0.15, my - 0.225, 0.09 + 0.02 * (k % 2)), "Tronco_Corte", verts=6, rot=(math.pi / 2 - 0.06, 0, 0))
    box((0.9, 0.5, 0.02), (kx, my - 0.3, 0.01), "Ceniza", rot=(0, 0, 0.05))

def kiln_dome(rnd, full=True):
    """La bóveda de barro beige con la boca de carga arriba de la de fuego, el hollín y unos remiendos."""
    kx, ky = HT_K
    prof = [(r, HT_BASE_H + z) for (r, z) in HT_DOME] if full else [(r, HT_BASE_H + z) for (r, z) in HT_DOME[:2]] + [(0.0, HT_BASE_H + HT_DOME[1][1])]
    o = lathe(prof, "Barro_Horno", sides=14, name="boveda")
    for v in o.data.vertices:
        if v.co.z > HT_BASE_H + 0.05 and (v.co.x ** 2 + v.co.y ** 2) > 0.01:
            k = 1.0 + rnd.uniform(-0.025, 0.025); v.co.x *= k; v.co.y *= k
    o.location = (kx, ky, 0.0)
    if not full: return
    # la boca en arco, encima de la del fogón (juntas se leen como una sola boca alta): el marco de barro
    # más oscuro y lo negro adentro
    def mouth():
        box((0.74, 0.16, 0.36), (0, 0, 0.18), "Barro_Horno_Osc")
        box((0.56, 0.1, 0.38), (0, -0.04, 0.18), "Hueco")
        cyl(0.37, 0.16, (0, 0, 0.36), "Barro_Horno_Osc", verts=12, rot=(math.pi / 2, 0, 0))
        cyl(0.28, 0.1, (0, -0.04, 0.36), "Hueco", verts=12, rot=(math.pi / 2, 0, 0))
    placed(mouth, (kx, ky - HT_DOME[0][0] + 0.05, HT_BASE_H - 0.01), 0.0, tilt=(-0.16, 0.0))
    for (a, z, s) in ((0.9, 0.35, 0.18), (2.4, 0.6, 0.15), (-0.4, 0.75, 0.13), (3.6, 0.25, 0.16)):   # remiendos de barro
        r = HT_DOME[0][0]
        for (r0, z0), (r1, z1) in zip(HT_DOME, HT_DOME[1:]):
            if z0 <= z <= z1: r = r0 + (r1 - r0) * (z - z0) / (z1 - z0)
        nrm = Vector((math.cos(a), math.sin(a), 0.45)).normalized()
        placed(lambda s=s: ico(1.0, (0, 0, 0), "Barro_Horno_Osc", sub=1), (kx + math.cos(a) * (r - 0.03), ky + math.sin(a) * (r - 0.03), HT_BASE_H + z), 0.0, up=tuple(nrm))
        act().scale = (s, s * 0.8, 0.05)

def kiln_chimney(rnd, full=True):
    """La chimenea de ladrillo, alta, en lo alto de la bóveda, un poco atrás."""
    kx, ky = HT_K
    x, y = kx + 0.05, ky + 0.22
    z = HT_BASE_H + 1.15
    top = HT_BASE_H + (2.8 if full else 1.6)
    k = 0
    while z < top - 0.01:
        h = min(0.15, top - z)
        rot = 0.0 if k % 2 == 0 else 0.0
        box((0.42, 0.42, h - 0.012), (x, y, z + h / 2), "Ladrillo" if k % 3 else "Ladrillo_Osc", rot=(0, 0, rot))
        box((0.4, 0.4, 0.014), (x, y, z + h - 0.006), "Mortero")
        z += h; k += 1
    if full:
        box((0.52, 0.52, 0.08), (x, y, top + 0.04), "Ladrillo_Osc")
        box((0.24, 0.24, 0.02), (x, y, top + 0.085), "Hueco")

def rack(cx, cy, w, d, levels, rnd, front_h, back_h, roof=False, frame_only=False):
    """Un estante de palos: cuatro postes, travesaños y `levels` estantes de dos tablas; con `roof`, el
    techito de tejas de un agua (alto adelante)."""
    xs, ys = (cx - w / 2, cx + w / 2), (cy - d / 2, cy + d / 2)
    for x in xs:
        beam((x, ys[0], 0.0), (x, ys[0], front_h), 0.04, "Poste", 6)
        beam((x, ys[1], 0.0), (x, ys[1], back_h), 0.04, "Poste", 6)
    beam((xs[0] - 0.1, ys[0], front_h - 0.04), (xs[1] + 0.1, ys[0], front_h - 0.04), 0.04, "Madera_Osc", 6)
    beam((xs[0] - 0.1, ys[1], back_h - 0.04), (xs[1] + 0.1, ys[1], back_h - 0.04), 0.04, "Madera_Osc", 6)
    for x in xs: beam((x, ys[0] - 0.05, front_h - 0.06), (x, ys[1] + 0.05, back_h - 0.06), 0.035, "Madera_Osc", 5)
    for x in xs:   # la cruz de atrás de los costados
        beam((x, ys[0], 0.1), (x, ys[1], back_h - 0.3), 0.025, "Madera", 5)
    if frame_only: return
    zs = []
    for z in levels:
        for x in xs: box((0.05, d + 0.04, 0.05), (x, cy, z - 0.045), "Madera_Osc")
        for k, dy in enumerate((-d / 4, d / 4)):
            box((w + 0.06, d / 2 - 0.02, 0.035), (cx, cy + dy, z - 0.0175), "Tabla" if k else "Tabla_Media", rot=(0, 0, rnd.uniform(-0.01, 0.01)))
        zs.append(z)
    if roof:
        sl = math.atan2(front_h - back_h, d)
        u = (0, math.cos(sl), -math.sin(sl)); n = (0, math.sin(sl), math.cos(sl))
        acc = Acc()
        tile_plane(acc, (cx, ys[0] - 0.2 * math.cos(sl), front_h + 0.04 + 0.2 * math.sin(sl)), u, (1, 0, 0), n, (d + 0.4) / math.cos(sl), w + 0.4, rnd, rib=0.25, course=0.34)
        acc.build()
    return zs

def tiles_on_shelf(acc, x0, x1, y, z, n, rnd, mats, L=0.38):
    """Tejas curvas acostadas en un estante, a lo largo de Y, la panza para arriba."""
    step = (x1 - x0) / n
    for i in range(n):
        x = x0 + (i + 0.5) * step + rnd.uniform(-0.01, 0.01)
        dy = rnd.uniform(-0.02, 0.02)
        arch_seg(acc, rnd.choice(mats), (x, y - L / 2 + dy, z), (x, y + L / 2 + dy, z), (1, 0, 0), (0, 0, 1), step * 0.78, 0.07, step * 0.9, 0.085)

def bricks_on_shelf(x0, x1, y, z, rnd, mat="Ladrillo", rows=2):
    for r in range(rows):
        x = x0
        while x < x1 - 0.2:
            box((0.22, 0.11, 0.065), (x + 0.115, y + (r - (rows - 1) / 2) * 0.13, z + 0.033), rnd.choice((mat, mat, "Ladrillo_Osc")), rot=(0, 0, rnd.uniform(-0.04, 0.04)))
            x += 0.235

def clay_heap(cx, cy, r, h, rnd, spade=True, lumps=7):
    mound(cx, cy, r, h, "Arcilla", rnd, sides=11, jit=0.14)
    for k in range(lumps):   # bollos sueltos encima y alrededor
        a = rnd.uniform(0, math.tau); d = rnd.uniform(0.3, 1.15) * r
        zz = max(0.0, h * (1 - (d / r) ** 1.6)) if d < r else 0.0
        o = ico(1.0, (cx + math.cos(a) * d, cy + math.sin(a) * d, zz + 0.04), rnd.choice(("Arcilla_Osc", "Arcilla", "Arcilla_Clara")), sub=1)
        s = rnd.uniform(0.07, 0.12); o.scale = (s * 1.2, s, s * 0.75); o.rotation_euler.z = rnd.uniform(0, 3)
    if spade: shovel((cx + r * 0.25, cy - r * 0.1, h * 0.55), (cx + r * 0.55, cy - r * 0.45, h + 0.95), side=(1, 0, 0))

def tile_kiln():
    rnd = random.Random(501)
    trodden(0.0, 0.0, 3.0, 2.3, rnd)
    solid(lambda: (kiln_base(rnd), kiln_dome(rnd), kiln_chimney(rnd)))
    # el estante de la izquierda, con techito: tejas cocidas y ladrillos
    lx, ly = HT_LEFT
    def left():
        zs = rack(lx, ly, 1.05, 0.72, (0.32, 0.72, 1.12), rnd, 1.72, 1.5, roof=True)
        acc = Acc()
        tiles_on_shelf(acc, lx - 0.5, lx + 0.5, ly, zs[0], 5, rnd, ("Teja", "Teja_Osc", "Teja_Clara"))
        tiles_on_shelf(acc, lx - 0.5, lx + 0.5, ly, zs[1], 5, rnd, ("Teja", "Teja_Clara", "Teja"))
        acc.build()
        bricks_on_shelf(lx - 0.5, lx + 0.5, ly, zs[2], rnd)
    solid(left)
    # el secadero de la derecha, abierto: tejas crudas arriba y en el estante de abajo
    rx, ry = HT_RIGHT
    def right():
        zs = rack(rx, ry, 1.05, 0.72, (0.42, 0.98), rnd, 1.02, 1.02)
        acc = Acc()
        tiles_on_shelf(acc, rx - 0.5, rx + 0.5, ry, zs[0], 5, rnd, ("Teja_Cruda",))
        tiles_on_shelf(acc, rx - 0.5, rx + 0.5, ry, zs[1], 5, rnd, ("Teja_Cruda", "Teja_Cruda", "Teja_Clara"))
        acc.build()
    solid(right)
    clay_heap(-1.25, -1.35, 0.5, 0.42, rnd)
    for k in range(3):   # leña para el horno, adelante a la derecha de la boca
        log_y(-1.3, -0.7, 1.0 + k * 0.2, 0.08, 0.08, rnd)
    log_y(-1.27, -0.73, 1.1, 0.23, 0.08, rnd); log_y(-1.27, -0.73, 1.3, 0.23, 0.08, rnd)
    bucket(-0.7, -0.95, 0.0)
    empty("Mesa", (HT_MESA[0], HT_MESA[1], 0.0))
    empty("Toca", (HT_TOCA[0], HT_TOCA[1], 0.0))
    INFO["horno_tejas"] = {"mesa": HT_MESA, "toca": HT_TOCA, "pila": (3.8, 0.3, 1.0, 1.0)}

def tile_kiln_frame():
    rnd = random.Random(502)
    trodden(0.0, 0.0, 3.0, 2.3, rnd)
    kiln_base(rnd)
    kiln_dome(rnd, full=False)
    kx, ky = HT_K
    for k in range(4):   # la cimbra: los arcos de madera sobre los que se levanta la bóveda
        a = k * math.pi / 4
        pts = []
        for (r, z) in HT_DOME[1:] + [(0.0, HT_DOME[-1][1])]:
            pts.append((r * 0.97, z))
        for sg in (-1, 1):
            beam_pts = [(kx + sg * math.cos(a) * r, ky + sg * math.sin(a) * r, HT_BASE_H + z) for (r, z) in pts]
            for p, q in zip(beam_pts, beam_pts[1:]): beam(p, q, 0.035, "Madera", 5)
    rack(HT_LEFT[0], HT_LEFT[1], 1.05, 0.72, (), rnd, 1.72, 1.5, frame_only=True)
    rack(HT_RIGHT[0], HT_RIGHT[1], 1.05, 0.72, (), rnd, 1.02, 1.02, frame_only=True)
    for k in range(4):   # piedras y ladrillos esperando
        crag((-1.2 + k * 0.32, -1.5 - (k % 2) * 0.25, 0.0), (0.16, 0.13, 0.11), rnd.choice(("Piedra_Clara", "Piedra")), rnd, blocky=True, jit=0.15)
    bricks_on_shelf(0.8, 1.5, -1.5, 0.0, rnd)

# ═══════════════════════════════════════════════════════════════════════════
#  3. La cantera (QUARRY)
# ═══════════════════════════════════════════════════════════════════════════
QU_STEPS = ((0.3, 1.3, 0.55, -1.6, 2.2), (1.2, 2.2, 1.15, -1.4, 2.0), (2.1, 3.0, 1.8, -1.2, 1.8))   # (y adelante, y atrás, alto, x0, x1): anchos y planos
QU_MAST = (1.85, 0.95)       # el mástil de la grúa, a la derecha del primer escalón
QU_TIP = (0.55, 0.8, 3.1)    # la punta de la pluma: sobre el primer escalón (el bloque no cuelga sobre donde se camina)
QU_SPLIT_Y = 0.75            # la línea de cuñas en el primer escalón
QU_MESA = (-0.6, QU_STEPS[0][0] - 0.13)   # 0,13 m delante del primer escalón (el sólido)
QU_TOCA = (QU_MESA[0], QU_MESA[1] - 0.9)
# la loma: (x, y, semiejes) de las rocas grandes y angulosas que rodean el corte (izquierda, atrás, derecha)
QU_HILL = ((-2.35, 0.95, 0.75, 0.7, 0.85), (-2.2, 2.1, 0.8, 0.75, 1.1), (-1.6, 3.15, 0.8, 0.6, 1.25), (-0.4, 3.4, 1.0, 0.55, 1.3),
           (0.9, 3.35, 0.95, 0.55, 1.25), (2.05, 3.05, 0.7, 0.6, 1.05), (2.6, 1.0, 0.45, 0.65, 0.42), (2.5, 2.1, 0.55, 0.6, 0.75))
QU_UNCUT = ((-0.9, 0.85, 0.75, 0.6, 0.5), (0.6, 0.8, 0.85, 0.6, 0.45), (1.75, 0.85, 0.5, 0.55, 0.42), (-0.6, 1.8, 0.9, 0.65, 0.85),
            (0.8, 1.75, 0.9, 0.65, 0.8), (0.0, 2.6, 1.0, 0.6, 1.1), (1.4, 2.55, 0.6, 0.6, 1.0))   # el armazón: donde van los escalones, roca sin tocar

def tuft_on(o, rnd):
    """Unas matas de pasto en lo más alto de la roca `o` (sobre la roca, no en el aire)."""
    bpy.context.view_layer.update()
    mw = o.matrix_world
    top = max((mw @ v.co for v in o.data.vertices), key=lambda p: p.z)
    for j in range(3):
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.05, depth=0.26, location=(top.x + rnd.uniform(-0.1, 0.1), top.y + rnd.uniform(-0.1, 0.1), top.z + 0.06),
                                        rotation=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), 0))
        act().data.materials.append(M("Hierba" if j % 2 else "Hierba_Seca"))

def quarry_rock(rnd, cut=True):
    """El afloramiento: con `cut`, los escalones de bloques cortados (claros, de caras planas y anchas) y a
    los costados y atrás la roca de la loma, más oscura, de caras grandes; sin `cut` (el armazón), la loma
    entera, sin tocar."""
    if cut:
        zb = 0.0
        for (yf, yb, zt, x0, x1) in QU_STEPS:
            box((x1 - x0 - 0.1, yb - yf - 0.1, zt - zb - 0.04), ((x0 + x1) / 2, (yf + yb) / 2 + 0.05, (zb + zt) / 2), "Roca_Osc")   # el relleno (las juntas)
            x = x0
            while x < x1 - 0.2:
                w = rnd.uniform(1.05, 1.45)
                if x1 - (x + w) < 0.6: w = x1 - x
                h = zt + rnd.uniform(-0.025, 0.025) - zb
                dy = rnd.uniform(-0.03, 0.05)
                crag((x + w / 2, (yf + dy + yb) / 2, zb), ((w - 0.05) / 2, (yb - yf - dy) / 2, h / 2), rnd.choice(("Roca_Clara", "Piedra_Corte", "Roca_Clara")), rnd,
                     blocky=True, jit=0.035, sink=0.0, yaw=rnd.uniform(-0.02, 0.02), tilt=0.006)
                x += w
            zb = zt - 0.12
        # la línea de corte con las cuñas, en el primer escalón (adonde mira el cantero)
        box((1.2, 0.03, 0.04), (QU_MESA[0], QU_SPLIT_Y, QU_STEPS[0][2] + 0.0), "Hueco")
        for k in range(5):
            box((0.05, 0.035, 0.12), (QU_MESA[0] - 0.5 + k * 0.25, QU_SPLIT_Y, QU_STEPS[0][2] + 0.05), "Hierro", rot=(0, rnd.uniform(-0.1, 0.1), 0))
        for (x, z) in ((-1.25, 0.3), (0.35, 0.28), (0.9, 0.85)):   # marcas de las barretas en los frentes
            box((0.03, 0.02, 0.18), (x, QU_STEPS[0][0] - 0.005 if z < 0.5 else QU_STEPS[1][0] - 0.005, z), "Roca_Osc")
    rocks = QU_HILL + (() if cut else QU_UNCUT)
    for (x, y, sx, sy, sz) in rocks:
        o = crag((x, y, 0.0), (sx, sy, sz), rnd.choice(("Roca", "Roca_Osc", "Roca")), rnd, n=18, jit=0.22, sink=0.02, tilt=0.06)
        if sz > 0.8 and y > 1.8: tuft_on(o, rnd)

def jib_crane(rnd, full=True):
    """La grúa de pluma (la de la referencia): el mástil sobre el primer escalón con sus puntales, la pluma
    inclinada hacia adelante sostenida con la soga del tope, el torno de dos ruedas con la manivela al
    pie y, con `full`, la polea, la soga, el gancho y el bloque colgado delante del escalón."""
    mx, my = QU_MAST; z0 = QU_STEPS[0][2]
    mtop = z0 + 2.6
    beam((mx, my, z0), (mx, my, mtop), 0.09, "Corteza", 8)
    for (dx, dy) in ((0.33, 0.0), (-0.38, 0.0), (0.0, 0.2)):   # los puntales del pie
        beam((mx + dx, my + dy, z0), (mx, my, z0 + 0.75), 0.045, "Madera_Osc", 6)
    if not full:
        return
    tip = Vector(QU_TIP)
    base = Vector((mx - 0.06, my, z0 + 0.55))
    beam(base, tip, 0.07, "Madera", 7)
    beam((mx, my, mtop - 0.05), tip + Vector((0.02, 0, 0.02)), 0.014, "Soga", 4)   # la soga que sostiene la pluma
    beam((mx, my, mtop - 0.1), (mx + 0.1, my + 0.75, QU_STEPS[1][2]), 0.014, "Soga", 4)   # el viento, atrás
    cyl(0.1, 0.12, (mx, my, mtop), "Soga", verts=8)
    # el torno: el tambor entre dos ruedas, delante del mástil, con la manivela
    wx, wy, wz = mx, my - 0.47, z0 + 0.5
    for sx in (-0.2, 0.2):
        cyl(0.36, 0.05, (wx + sx, wy, wz), "Madera_Osc", verts=12, rot=(0, math.pi / 2, 0))
        for k in range(4):   # los rayos
            a = k * math.pi / 4
            obox((wx + sx, wy - math.cos(a) * 0.34, wz - math.sin(a) * 0.34), (wx + sx, wy + math.cos(a) * 0.34, wz + math.sin(a) * 0.34), (1, 0, 0), 0.05, 0.06, "Madera")
        beam((wx + sx, wy - 0.12, z0), (wx + sx, wy, wz), 0.045, "Madera_Osc", 6)
        beam((wx + sx, wy + 0.12, z0), (wx + sx, wy, wz), 0.045, "Madera_Osc", 6)
    cyl(0.12, 0.4, (wx, wy, wz), "Soga", verts=10, rot=(0, math.pi / 2, 0))
    beam((wx - 0.25, wy, wz), (wx - 0.32, wy, wz), 0.03, "Madera_Osc", 5)
    beam((wx - 0.32, wy, wz), (wx - 0.32, wy - 0.22, wz - 0.12), 0.025, "Hierro", 5)
    beam((wx, wy, wz + 0.12), (mx, my, mtop - 0.25), 0.012, "Soga", 4)   # del torno al tope
    beam((mx, my, mtop - 0.25), tip + Vector((0, 0.0, -0.05)), 0.012, "Soga", 4)   # a lo largo de la pluma
    cyl(0.11, 0.06, tuple(tip + Vector((0, 0, -0.12))), "Madera_Osc", verts=10, rot=(0, math.pi / 2, 0))   # la polea
    hook = Vector((tip.x, tip.y, QU_STEPS[0][2] + 1.1))
    beam(tip + Vector((0, 0, -0.2)), hook, 0.014, "Soga", 4)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.06, minor_radius=0.015, major_segments=8, minor_segments=4, location=tuple(hook + Vector((0, 0, -0.05))), rotation=(math.pi / 2, 0, 0))
    act().data.materials.append(M("Hierro"))
    # el bloque colgado, con su eslinga
    bz0, bh = QU_STEPS[0][2] + 0.28, 0.42
    crag((tip.x, tip.y, bz0), (0.3, 0.24, bh / 2), "Piedra_Corte", rnd, blocky=True, jit=0.05, sink=0.0, yaw=0.15, tilt=0.0)
    for sx in (-0.17, 0.17):
        beam((tip.x + sx, tip.y, bz0 + bh + 0.02), hook + Vector((0, 0, -0.1)), 0.012, "Soga", 4)
        obox((tip.x + sx, tip.y - 0.27, bz0 + bh + 0.01), (tip.x + sx, tip.y + 0.27, bz0 + bh + 0.01), (0, 0, 1), 0.03, 0.02, "Soga")

def quarry():
    rnd = random.Random(601)
    trodden(0.0, 0.3, 3.6, 2.7, rnd)
    solid(lambda: quarry_rock(rnd))
    jib_crane(rnd)
    # bloques cortados sueltos, adelante a la izquierda (los de la referencia)
    for (x, y, sx, sy, sz, yaw) in ((-2.25, -0.55, 0.32, 0.25, 0.22, 0.1), (-1.85, -1.2, 0.3, 0.24, 0.21, -0.25), (-2.55, -1.3, 0.26, 0.22, 0.2, 0.4)):
        crag((x, y, 0.0), (sx, sy, sz), rnd.choice(("Piedra_Corte", "Roca_Clara")), rnd, blocky=True, jit=0.05, sink=0.0, yaw=yaw, tilt=0.0)
    crag((-2.2, -0.6, 0.43), (0.26, 0.2, 0.17), "Piedra_Corte", rnd, blocky=True, jit=0.05, sink=0.0, yaw=0.3, tilt=0.0)
    # los picos y la maza apoyados contra el primer escalón, la barreta contra la roca de la derecha
    pickaxe((0.05, 0.05, 0.0), (0.15, QU_STEPS[0][0] - 0.03, 0.82), side=(1, 0, 0))
    pickaxe((0.42, 0.06, 0.0), (0.55, QU_STEPS[0][0] - 0.03, 0.8), side=(1, 0.3, 0))
    sledge((-1.15, 0.1, 0.0), (-1.05, QU_STEPS[0][0] - 0.02, 0.7), side=(1, 0, 0))
    beam((2.25, 0.05, 0.0), (2.32, 0.38, 0.85), 0.022, "Hierro", 6)   # la barreta
    # astillas al pie del corte y un montón de cascajo
    chips(0.2, 0.08, 2.0, 0.22, 32, rnd, ("Roca_Clara", "Piedra_Corte", "Roca"))
    mound(-1.6, -0.05, 0.3, 0.15, "Roca", rnd, sides=8)
    chips(-1.6, -0.05, 0.32, 0.25, 10, rnd, ("Roca_Clara", "Roca"), 0.03, 0.06, z=0.06)
    empty("Mesa", (QU_MESA[0], QU_MESA[1], 0.0))
    empty("Toca", (QU_TOCA[0], QU_TOCA[1], 0.0))
    INFO["cantera"] = {"mesa": QU_MESA, "toca": QU_TOCA, "pila": (4.5, -0.7, 1.8, 1.4)}

def quarry_frame():
    """La cantera a medio hacer: la loma entera, sin cortar; el mástil de la grúa parado con sus puntales,
    la pluma y unos palos esperando en el suelo, un pico."""
    rnd = random.Random(602)
    trodden(0.0, 0.3, 3.6, 2.7, rnd)
    quarry_rock(rnd, cut=False)
    beam((1.6, -1.1, 0.0), (1.6, -1.1, 2.6), 0.09, "Corteza", 8)
    for (dx, dy) in ((0.5, 0.0), (-0.5, 0.0), (0.0, 0.45)):
        beam((1.6 + dx, -1.1 + dy, 0.0), (1.6, -1.1, 0.7), 0.045, "Madera_Osc", 6)
    log_x(-1.6, 1.0, -1.35, 0.08, 0.08, rnd)
    for k in range(3): beam((-1.0 + k * 0.3, -1.95, 0.04), (0.6 + k * 0.3, -1.8, 0.04), 0.04, "Madera", 6)
    pickaxe((-0.5, -0.8, 0.03), (-0.4, -0.2, 0.03), side=(0, 0, 1))
    cyl(0.25, 0.08, (-1.6, -0.5, 0.04), "Soga", verts=10)   # un rollo de soga

# ═══════════════════════════════════════════════════════════════════════════
#  4. El barrero (CLAY PIT)
# ═══════════════════════════════════════════════════════════════════════════
BA_C = (-0.15, 0.2)           # el centro del hoyo
BA_N = 15                     # vértices del contorno (facetado como la referencia)
BA_MESA = (0.15, BA_C[1] - 1.37)   # 0,13 m delante del labio del hoyo (el sólido)
BA_TOCA = (0.15, BA_MESA[1] - 0.9)

def clay_pit(rnd, dug=False):
    """El hoyo, bajo y sin bajar del suelo: el borde de arcilla cortada, adentro la arcilla húmeda más
    oscura, un escalón donde se cava y los charcos. Con `dug` (el armazón): recién empezado, de tierra."""
    cx, cy = BA_C
    noise = [rnd.uniform(0.86, 1.12) for _ in range(BA_N)]
    R = lambda a, b, z, p=2.2: ring_pts(cx, cy, a, b, z, noise, p)
    if dug:
        band(R(1.05, 0.72, 0.1), R(1.5, 1.08, 0.0), "Tierra")
        band(R(0.9, 0.6, 0.06), R(1.05, 0.72, 0.1), "Tierra_Osc")
        fan(R(0.9, 0.6, 0.06), Vector((cx, cy, 0.05)), "Arcilla_Osc")
        return
    band(R(1.25, 0.9, 0.13), R(1.55, 1.12, 0.0), "Arcilla_Clara")      # el labio de afuera
    band(R(1.13, 0.8, 0.14), R(1.25, 0.9, 0.13), "Arcilla")            # el borde, cortado
    band(R(1.03, 0.72, 0.07), R(1.13, 0.8, 0.14), "Arcilla_Osc")       # la pared de adentro
    band(R(0.95, 0.66, 0.06), R(1.03, 0.72, 0.07), "Arcilla")          # un escalón
    band(R(0.88, 0.6, 0.025), R(0.95, 0.66, 0.06), "Arcilla_Osc")
    fan(R(0.88, 0.6, 0.025), Vector((cx, cy, 0.022)), "Arcilla_Humeda")
    for (px, py, a, b) in ((-0.45, 0.1, 0.24, 0.15), (0.25, 0.28, 0.16, 0.1), (0.05, -0.25, 0.12, 0.08)):   # charcos
        nz = [rnd.uniform(0.8, 1.15) for _ in range(9)]
        fan(ring_pts(cx + px, cy + py, a, b, 0.029, nz), Vector((cx + px, cy + py, 0.03)), "Agua_Barro")
    for k in range(4):   # terrones cortados en el escalón de atrás
        a = math.pi * 0.25 + k * 0.32
        crag((cx + math.cos(a) * 0.78, cy + math.sin(a) * 0.52, 0.03), (0.1, 0.08, 0.06), rnd.choice(("Arcilla", "Arcilla_Osc")), rnd, blocky=True, jit=0.15, sink=0.0)

def clay_pit_site():
    rnd = random.Random(701)
    trodden(0.0, 0.2, 2.6, 2.1, rnd)
    cx, cy = BA_C
    solid(lambda: clay_pit(rnd))
    # la tabla cruzada en diagonal: del fondo sube y apoya en el borde de la derecha
    a0 = Vector((cx - 0.15, cy - 0.1, 0.05)); a1 = Vector((cx + 1.12, cy + 0.56, 0.165))
    obox(a0, a1, (0, 0, 1), 0.3, 0.045, "Tabla_Media")
    for t in (0.35, 0.7):
        p = a0.lerp(a1, t); obox(p + Vector((0.07, -0.13, 0.024)), p + Vector((-0.07, 0.13, 0.024)), (0, 0, 1), 0.04, 0.012, "Tabla_Osc")
    # dos palas clavadas
    shovel((cx - 0.45, cy - 0.2, 0.0), (cx - 0.62, cy - 0.38, 1.12), side=(1, 0, 0))
    shovel((cx + 0.45, cy - 0.3, 0.0), (cx + 0.6, cy - 0.52, 1.12), side=(1, 0.3, 0))
    # el montón de arcilla, atrás a la derecha
    solid(lambda: clay_heap(cx + 0.75, cy + 1.75, 0.55, 0.5, rnd, spade=False, lumps=8))
    chips(cx, cy - 1.25, 1.2, 0.25, 9, rnd, ("Arcilla", "Arcilla_Osc"), 0.04, 0.07)   # terrones sueltos adelante
    bucket(cx - 1.3, cy - 1.05, 0.0)
    empty("Mesa", (BA_MESA[0], BA_MESA[1], 0.0))
    empty("Toca", (BA_TOCA[0], BA_TOCA[1], 0.0))
    INFO["barrero"] = {"mesa": BA_MESA, "toca": BA_TOCA, "pila": (2.7, 0.3, 1.0, 1.0)}

def clay_pit_frame():
    rnd = random.Random(702)
    trodden(0.0, 0.2, 2.6, 2.1, rnd)
    cx, cy = BA_C
    clay_pit(rnd, dug=True)
    pts = [(cx + math.cos(a) * 1.6, cy + math.sin(a) * 1.18) for a in (0.0, 1.05, 2.1, 3.14, 4.19, 5.24)]
    for (x, y) in pts:   # las estacas y la soga
        box((0.06, 0.06, 0.55), (x, y, 0.27), "Madera", rot=(0.05, -0.04, 0.3))
    for i in range(6):
        a, b = pts[i], pts[(i + 1) % 6]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.36)
        beam((a[0], a[1], 0.48), mid, 0.011, "Soga", 4); beam(mid, (b[0], b[1], 0.48), 0.011, "Soga", 4)
    mound(cx + 1.0, cy + 1.35, 0.45, 0.32, "Tierra", rnd)   # la tierra que sacaron
    shovel((cx + 0.3, cy - 0.1, 0.0), (cx + 0.45, cy + 0.1, 1.1), side=(1, 0, 0))
    obox((cx - 1.6, cy - 1.45, 0.025), (cx - 0.1, cy - 1.6, 0.025), (0, 0, 1), 0.3, 0.05, "Tabla_Media")

# ═══════════════════════════════════════════════════════════════════════════
#  5. Las casas que crecen: la misma planta que la choza (salmar_obras.py)
# ═══════════════════════════════════════════════════════════════════════════
CASA_W, CASA_D = 4.2, 3.4        # la planta de la choza
CASA_DOOR = (-0.48, 0.48)
CASA_WIN = (-0.38, 0.38)         # la ventana, en la pared de +X (como la choza)
CASA_CHIM = (1.35, 1.35)         # la chimenea, atrás a la derecha
CASA_PITCH = 40
CASA_EAVE = 0.5

def window_lattice(x, y0, y1, z0, z1):
    """La reja de la ventana (la de la casa de piedra): una cuadrícula de varillas oscuras sobre la luz."""
    n = 4
    for i in range(1, n):
        yy = y0 + (y1 - y0) * i / n
        box((0.015, 0.018, z1 - z0), (x, yy, (z0 + z1) / 2), "Viga")
    for j in range(1, n + 1):
        zz = z0 + (z1 - z0) * j / (n + 1)
        box((0.015, y1 - y0, 0.018), (x, (y0 + y1) / 2, zz), "Viga")

def window_x(hx, z0, z1, rnd, shutters=2, lattice=False, frame_mat="Madera_Osc"):
    """La ventana de la pared de +X: el hueco, "Luz" (el fuego de adentro, como en la choza), el marco,
    el alféizar y los postigos abiertos contra la pared."""
    y0, y1 = CASA_WIN
    zc = (z0 + z1) / 2
    box((0.06, y1 - y0, z1 - z0), (hx - 0.02, (y0 + y1) / 2, zc), "Hueco")
    box((0.03, y1 - y0 - 0.1, z1 - z0 - 0.08), (hx + 0.005, (y0 + y1) / 2, zc), "Ventana_Luz")
    act().name = "Luz"
    if lattice: window_lattice(hx + 0.03, y0 + 0.02, y1 - 0.02, z0 + 0.02, z1 - 0.02)
    else:
        box((0.02, 0.035, z1 - z0), (hx + 0.03, (y0 + y1) / 2, zc), frame_mat)
        box((0.02, y1 - y0, 0.035), (hx + 0.03, (y0 + y1) / 2, zc), frame_mat)
    for y in (y0 - 0.04, y1 + 0.04): box((0.08, 0.08, z1 - z0 + 0.16), (hx + 0.03, y, zc), frame_mat)
    box((0.08, y1 - y0 + 0.16, 0.08), (hx + 0.03, (y0 + y1) / 2, z1 + 0.04), frame_mat)
    box((0.16, y1 - y0 + 0.24, 0.06), (hx + 0.06, (y0 + y1) / 2, z0 - 0.04), frame_mat)
    sw = (y1 - y0) / 2 if shutters == 2 else (y1 - y0)
    for side in ((-1, 1) if shutters == 2 else ((-1,) if shutters == 1 else ())):   # los postigos, abiertos contra la pared
        yc = (y0 - 0.08 - sw / 2) if side < 0 else (y1 + 0.08 + sw / 2)
        box((0.04, sw - 0.02, z1 - z0 - 0.02), (hx + 0.07, yc, zc), "Tabla_Media")
        for k in range(3): box((0.012, 0.006, z1 - z0 - 0.04), (hx + 0.09, yc - sw / 2 + (k + 1) * sw / 4, zc), "Tabla_Osc")
        for zz in (z0 + 0.1, z1 - 0.1): box((0.03, sw - 0.06, 0.06), (hx + 0.1, yc, zz), "Madera_Osc")
        obox((hx + 0.1, yc - sw / 2 + 0.04, z0 + 0.12), (hx + 0.1, yc + sw / 2 - 0.04, z1 - 0.12), (1, 0, 0), 0.05, 0.03, "Tabla_Osc")
        for zz in (z0 + 0.1, z1 - 0.1): box((0.03, 0.12, 0.03), (hx + 0.07, (y0 if side < 0 else y1) + side * 0.05, zz), "Hierro")

def plank_door(y_face, z0, z1, x0=CASA_DOOR[0], x1=CASA_DOOR[1], inset=0.04):
    """La puerta de tablas con dos travesaños, las bisagras largas y la argolla."""
    w = (x1 - x0) / 3
    for i in range(3):
        box((w - 0.01, 0.05, z1 - z0), (x0 + w * (i + 0.5), y_face + inset, (z0 + z1) / 2), "Puerta" if i != 1 else "Madera_Osc")
    for z in (z0 + 0.3, z1 - 0.32):
        box((x1 - x0 - 0.06, 0.035, 0.09), ((x0 + x1) / 2, y_face + inset - 0.04, z), "Madera_Osc")
        box((0.42, 0.02, 0.04), (x0 + 0.24, y_face + inset - 0.065, z), "Hierro")
    bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.012, major_segments=8, minor_segments=4, location=(x1 - 0.16, y_face + inset - 0.04, (z0 + z1) / 2), rotation=(math.pi / 2, 0, 0))
    act().data.materials.append(M("Hierro"))

def stone_chimney(x, y, z0, z_roof, top, rnd, size=0.58, bricks=0):
    """La chimenea de piedra: hiladas de dos piedras trabadas sobre el relleno, la tapa y lo negro;
    con `bricks`, las últimas hiladas de ladrillo."""
    box((size - 0.05, size - 0.05, top - z0), (x, y, (z0 + top) / 2), "Mortero")
    z = z0; k = 0
    bz = top - bricks * 0.1
    while z < top - 0.01:
        if bricks and z >= bz - 0.001:
            h = min(0.1, top - z)
            box((size - 0.03, size - 0.03, h - 0.015), (x, y, z + h / 2), "Ladrillo" if k % 2 else "Ladrillo_Osc")
            z += h; k += 1; continue
        h = min(rnd.uniform(0.2, 0.27), top - z)
        if bricks and z + h > bz: h = bz - z
        if h < 0.05: z += h; continue
        for sg in (-1, 1):
            mat = rnd.choice(("Piedra_Clara", "Piedra", "Piedra_Osc", "Piedra_Clara"))
            if k % 2 == 0: box((size / 2 - 0.02, size + 0.01, h - 0.02), (x + sg * size / 4, y + rnd.uniform(-0.01, 0.01), z + h / 2), mat, rot=(0, 0, rnd.uniform(-0.02, 0.02)))
            else: box((size + 0.01, size / 2 - 0.02, h - 0.02), (x + rnd.uniform(-0.01, 0.01), y + sg * size / 4, z + h / 2), mat, rot=(0, 0, rnd.uniform(-0.02, 0.02)))
        z += h; k += 1
    box((size + 0.14, size + 0.14, 0.08), (x, y, top + 0.04), "Piedra_Osc")
    box((size * 0.6, size * 0.6, 0.12), (x, y, top + 0.14), "Piedra")
    box((size * 0.38, size * 0.38, 0.02), (x, y, top + 0.205), "Hueco")

def gable_prism(y, half, top, apex, thick, mat):
    """El triángulo del hastial (relleno), de `thick` hacia adentro desde y."""
    sg = 1 if y > 0 else -1
    yi = y - sg * thick
    v = [(-half, y, top), (half, y, top), (0, y, apex), (-half, yi, top), (half, yi, top), (0, yi, apex)]
    o = mesh_obj("hastial", v, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], mat); _fix_normals(o)

def house_l2(frame=False):
    """La casa (nivel 2). Las tablas: tinglado horizontal entre los postes de las esquinas y los de la
    puerta, sobre la solera; el zócalo de piedra baja; el hastial de tablas paradas."""
    rnd = random.Random(801 if not frame else 802)
    W, D = CASA_W, CASA_D
    hx, hy = W / 2, D / 2            # la cara de afuera del forro de tablas
    PL, SILL, TOP = 0.32, 0.48, 2.42
    tp = math.tan(math.radians(CASA_PITCH))
    solid(lambda: stone_walls(W + 0.18, D + 0.18, 0.3, 0.0, [0.17, 0.15], rnd, mats=("Piedra_Clara", "Piedra", "Piedra_Clara", "Piedra_Osc")))
    # las soleras sobre el zócalo y las de arriba
    for (zz, hh) in ((PL, SILL - PL), (TOP - 0.16, 0.16)):
        for sg in (-1, 1):
            box((W + 0.04, 0.2, hh), (0, sg * (hy - 0.08), zz + hh / 2), "Madera_Osc")
            box((0.2, D - 0.36, hh), (sg * (hx - 0.08), 0, zz + hh / 2), "Madera_Osc")
    # los postes: las esquinas, los de la puerta y unos del medio
    for sx in (-1, 1):
        for sy in (-1, 1): box((0.22, 0.22, TOP - SILL), (sx * (hx - 0.07), sy * (hy - 0.07), (SILL + TOP) / 2), "Madera_Osc")
    for x in (-1.2, 1.2): box((0.14, 0.18, TOP - SILL), (x, hy - 0.05, (SILL + TOP) / 2), "Madera_Osc")   # los del medio, atrás y a la izquierda
    for y in (-0.6, 0.6): box((0.18, 0.14, TOP - SILL), (-hx + 0.05, y, (SILL + TOP) / 2), "Madera_Osc")
    door_z1 = 2.1
    if frame:
        # el armazón: los cabios en A, la cumbrera, unos tirantes; dos tablas puestas y la escalera
        Z0 = TOP + hx * tp
        for k in range(6):
            y = -hy - 0.3 + k * (D + 0.6) / 5
            beam((-hx - 0.35, y, TOP - 0.35 * tp), (0, y, Z0), 0.06, "Madera", 6)
            beam((hx + 0.35, y, TOP - 0.35 * tp), (0, y, Z0), 0.06, "Madera", 6)
        beam((0, -hy - 0.4, Z0), (0, hy + 0.4, Z0), 0.07, "Madera_Osc", 6)
        for y in (-hy + 0.1, 0.0, hy - 0.1): beam((-hx, y, TOP + 0.55), (hx, y, TOP + 0.55), 0.045, "Madera", 5)
        box((CASA_DOOR[1] - CASA_DOOR[0] + 0.3, 0.16, 0.14), (0, -hy + 0.02, door_z1 + 0.07), "Madera_Osc")
        for k in range(2):
            board_row((-hx + 0.19, hy + 0.02, SILL + 0.1 + k * 0.2), (hx - 0.19, hy + 0.02, SILL + 0.1 + k * 0.2), (0, 1, 0), 0, 0.22, 0.03, "Tabla")
        ladder((1.25, -hy - 0.85, 0.0), (1.25, -hy - 0.08, TOP + 0.25), 0.44, 7)
        for k in range(3):   # tablones esperando a la derecha y una pila de tejas a la izquierda
            box((0.24, 1.7, 0.06), (hx + 0.45 + k * 0.03, -0.2, 0.03 + k * 0.06), "Tablon" if k % 2 else "Tablon_Osc", rot=(0, 0, rnd.uniform(-0.04, 0.04)))
        acc = Acc()
        for r in range(2):
            for i in range(9):
                x = -1.75 + i * 0.045
                arch_seg(acc, rnd.choice(TILE_PICK), (x, -hy - 0.55 + r * 0.45 - 0.2, 0.1), (x, -hy - 0.55 + r * 0.45 + 0.2, 0.1), (0, 0, 1), (1, 0, 0), 0.17, 0.065, 0.19, 0.075)
        acc.build()
        return
    # el forro de adentro (tapa las juntas) y el tinglado
    holes_f = [(CASA_DOOR[0], CASA_DOOR[1], SILL - 0.01, door_z1)]
    holes_r = [(CASA_WIN[0], CASA_WIN[1], 1.05, 1.6)]
    slab("x", -hy + 0.07, -hx + 0.1, hx - 0.1, SILL, TOP - 0.16, 0.12, "Tabla_Osc", holes_f)
    slab("x", hy - 0.07, -hx + 0.1, hx - 0.1, SILL, TOP - 0.16, 0.12, "Tabla_Osc")
    slab("y", -hx + 0.07, -hy + 0.1, hy - 0.1, SILL, TOP - 0.16, 0.12, "Tabla_Osc")
    slab("y", hx - 0.07, -hy + 0.1, hy - 0.1, SILL, TOP - 0.16, 0.12, "Tabla_Osc", holes_r)
    rows = 9; bh = (TOP - 0.16 - SILL) / rows
    walls = (("front", "x", -hy, (0, -1, 0), holes_f), ("back", "x", hy, (0, 1, 0), []), ("left", "y", -hx, (-1, 0, 0), []), ("right", "y", hx, (1, 0, 0), holes_r))
    for (wn, ax, f, nout, holes) in walls:
        half = hx if ax == "x" else hy
        for i in range(rows):
            z = SILL + (i + 0.5) * bh
            segs = [(-half + 0.18, half - 0.18)]
            for (h0, h1, hz0, hz1) in holes:
                if z + bh / 2 > hz0 and z - bh / 2 < hz1:
                    segs = [(a, b) for (a0, b0) in segs for (a, b) in ((a0, min(b0, h0 - 0.06)), (max(a0, h1 + 0.06), b0)) if b - a > 0.05]
            for (a, b) in segs:
                o = 0.015
                mat = rnd.choice(("Tabla", "Tabla", "Tabla_Media", "Tabla", "Tabla_Media", "Tabla_Osc"))
                if ax == "x": board_row((a, f + nout[1] * o, z), (b, f + nout[1] * o, z), nout, 0, bh + 0.025, 0.03, mat)
                else: board_row((f + nout[0] * o, a, z), (f + nout[0] * o, b, z), nout, 0, bh + 0.025, 0.03, mat)
    # la puerta: el marco, el dintel, la puerta y el escalón de piedra
    for x in (CASA_DOOR[0] - 0.05, CASA_DOOR[1] + 0.05): box((0.1, 0.1, door_z1 - SILL + 0.05), (x, -hy - 0.02, (SILL + door_z1) / 2), "Madera_Osc")
    box((CASA_DOOR[1] - CASA_DOOR[0] + 0.36, 0.14, 0.14), (0, -hy - 0.02, door_z1 + 0.07), "Madera_Osc")
    plank_door(-hy, SILL, door_z1)
    crag((0.0, -hy - 0.32, 0.0), (0.6, 0.22, 0.12), "Piedra_Osc", rnd, blocky=True, jit=0.06, sink=0.0, yaw=0.02, tilt=0.0)
    # la ventana de +X, con sus dos postigos
    window_x(hx + 0.02, 1.05, 1.6, rnd, shutters=2)
    # el techo de tejas y los hastiales de tablas paradas
    Wh = hx + 0.04
    over_y = hy + CASA_EAVE
    Z0, zu = tile_roof(Wh, TOP, CASA_PITCH, CASA_EAVE, over_y, rnd)
    for sg in (-1, 1):
        y = sg * hy
        gable_prism(y - sg * 0.02, hx, TOP, zu(0) - 0.01, 0.08, "Tabla_Osc")
        x = -hx + 0.11
        while x < hx - 0.1:
            zt = zu(abs(x) + 0.105) - 0.012
            if zt - TOP > 0.05:
                box((0.2, 0.04, zt - TOP), (x, y + sg * 0.005, (TOP + zt) / 2), rnd.choice(("Tabla_Media", "Tabla", "Tabla_Media")))
            x += 0.21
        box((W + 0.1, 0.08, 0.1), (0, y + sg * 0.03, TOP + 0.02), "Madera_Osc")
        barge_boards(Wh + CASA_EAVE - 0.02, Z0 - (Wh + CASA_EAVE) * tp, Z0, sg * (over_y - 0.03))
        if sg < 0:   # el respiradero del hastial de adelante
            box((0.3, 0.03, 0.24), (0, y - 0.03, TOP + 0.85), "Hueco")
            for dz in (-0.14, 0.14): box((0.38, 0.05, 0.05), (0, y - 0.04, TOP + 0.85 + dz), "Madera_Osc")
            for dx in (-0.17, 0.17): box((0.05, 0.05, 0.33), (dx, y - 0.04, TOP + 0.85), "Madera_Osc")
    # la chimenea de piedra, atrás a la derecha (sale de adentro, pasa por el techo)
    cx_, cy_ = CASA_CHIM
    stone_chimney(cx_, cy_, TOP - 0.2, zu(cx_), Z0 + 0.6, rnd, size=0.6)

def house_l3(frame=False):
    """La casa de piedra (nivel 3): las paredes de piedra gris clara hasta arriba, con las esquineras y las
    jambas más claras; el triángulo de los hastiales en entramado (las vigas oscuras sobre el revoque),
    el techo de tejas, la ventana de reja, la chimenea con el remate de ladrillo y el porche de tejas
    sobre dos postes delante de la puerta."""
    rnd = random.Random(901 if not frame else 902)
    W, D = CASA_W, CASA_D
    hx, hy = W / 2 + 0.1, D / 2 + 0.1       # las caras de afuera de la piedra: 4,4 × 3,6
    T = 0.36
    tp = math.tan(math.radians(CASA_PITCH))
    heights = [0.27, 0.25, 0.26, 0.24, 0.26, 0.25, 0.24, 0.26, 0.25, 0.24] if not frame else [0.27, 0.25, 0.26, 0.24, 0.26]
    joints = [sum(heights[:k]) for k in range(len(heights) + 1)]   # 0, .27, .52, .78, 1.02, 1.28, 1.53, 1.77, 2.03, 2.28, 2.52
    door = (-0.52, 0.52); door_z1 = 2.03          # la puerta llega a una junta; la hilada de arriba es el dintel
    win_z = (1.02, 1.53)                           # la ventana, entre juntas; arriba, el dintel de piedra
    gaps = {"front": [(door[0], door[1], 0.0, 2.28 if not frame else 9.0)], "right": [(CASA_WIN[0] - 0.02, CASA_WIN[1] + 0.02, win_z[0], 1.77 if not frame else 9.0)]}
    zt = solid(lambda: stone_walls(2 * hx, 2 * hy, T, 0.0, heights, rnd, gaps=gaps, quoin="Piedra_Esquina", jamb="Piedra_Esquina"))
    TOP = (zt if not frame else 2.52) + 0.16       # la solera de madera sobre la piedra
    if not frame:
        # los dinteles de piedra (una piedra larga y clara sobre cada vano) y el alféizar
        box((door[1] - door[0] + 0.36, T + 0.03, 2.28 - door_z1 - 0.02), (0, -hy + T / 2 - 0.015, (door_z1 + 2.28) / 2), "Piedra_Esquina")
        box((T + 0.03, CASA_WIN[1] - CASA_WIN[0] + 0.4, 1.77 - win_z[1] - 0.02), (hx - T / 2 + 0.015, 0, (win_z[1] + 1.77) / 2), "Piedra_Esquina")
        box((T + 0.03, CASA_WIN[1] - CASA_WIN[0], win_z[1] - win_z[0] + 0.02), (hx - T / 2 - 0.02, 0, (win_z[0] + win_z[1]) / 2), "Hueco")
        box((T + 0.1, CASA_WIN[1] - CASA_WIN[0] + 0.24, 0.07), (hx - T / 2 + 0.05, 0, win_z[0] - 0.035), "Piedra_Esquina")
        # la solera, de madera oscura, arriba de la piedra
        for sg in (-1, 1):
            box((2 * hx + 0.04, T + 0.02, 0.16), (0, sg * (hy - T / 2), zt + 0.08), "Viga")
            box((T + 0.02, 2 * hy - 2 * T, 0.16), (sg * (hx - T / 2), 0, zt + 0.08), "Viga")
    else:
        # el armazón: la piedra a media altura, los postes de las esquinas, las soleras y los cabios
        for sx in (-1, 1):
            for sy in (-1, 1): beam((sx * (hx - 0.12), sy * (hy - 0.12), zt), (sx * (hx - 0.12), sy * (hy - 0.12), TOP), 0.08, "Madera", 6)
        for x in (door[0] - 0.08, door[1] + 0.08): beam((x, -hy + 0.12, 0.0), (x, -hy + 0.12, door_z1), 0.06, "Madera", 6)
        for (a, b) in [((-hx, -hy), (hx, -hy)), ((-hx, hy), (hx, hy)), ((-hx, -hy), (-hx, hy)), ((hx, -hy), (hx, hy))]:
            beam((a[0] * 0.95, a[1] * 0.93, TOP), (b[0] * 0.95, b[1] * 0.93, TOP), 0.08, "Madera_Osc", 6)
        Z0 = TOP + hx * tp
        for k in range(6):
            y = -hy - 0.3 + k * (2 * hy + 0.6) / 5
            beam((-hx - 0.35, y, TOP - 0.35 * tp), (0, y, Z0), 0.06, "Madera", 6)
            beam((hx + 0.35, y, TOP - 0.35 * tp), (0, y, Z0), 0.06, "Madera", 6)
        beam((0, -hy - 0.4, Z0), (0, hy + 0.4, Z0), 0.07, "Madera_Osc", 6)
        ladder((1.3, -hy - 0.85, 0.0), (1.3, -hy - 0.06, TOP + 0.2), 0.44, 7)
        for k in range(6):   # piedras esperando adelante a la izquierda
            crag((-1.6 + (k % 3) * 0.32, -hy - 0.5 - (k // 3) * 0.3, 0.0 if k < 3 else 0.0), (0.15, 0.12, 0.1), rnd.choice(STONE_MATS), rnd, blocky=True, jit=0.15)
        # un andamio de dos palos y un tablón a la izquierda
        for y in (-0.8, 0.8): beam((-hx - 0.55, y, 0.0), (-hx - 0.55, y, 1.7), 0.04, "Madera", 5)
        box((0.3, 1.9, 0.05), (-hx - 0.4, 0.0, 1.3), "Tablon")
        for y in (-0.8, 0.8): beam((-hx - 0.55, y, 1.27), (-hx - 0.05, y, 1.27), 0.03, "Madera_Osc", 5)
        return
    # la puerta y su marco
    for x in (door[0] + 0.04, door[1] - 0.04): box((0.08, T + 0.02, door_z1), (x, -hy + T / 2, door_z1 / 2), "Viga")
    plank_door(-hy, 0.0, door_z1, door[0] + 0.08, door[1] - 0.08, inset=0.1)
    crag((0.0, -hy - 0.25, 0.0), (0.6, 0.2, 0.08), "Piedra_Osc", rnd, blocky=True, jit=0.06, sink=0.0, yaw=0.0, tilt=0.0)
    # la ventana de reja, con el marco de madera (sin postigos, como la referencia)
    window_x(hx + 0.01, win_z[0], win_z[1], rnd, shutters=0, lattice=True, frame_mat="Viga")
    # el techo de tejas y los hastiales en entramado
    Wh = hx + 0.02
    over_y = hy + 0.45
    Z0, zu = tile_roof(Wh, TOP, CASA_PITCH, CASA_EAVE, over_y, rnd)
    apex = zu(0) - 0.01
    for sg in (-1, 1):
        y = sg * (hy - 0.03)
        gable_prism(y, hx - 0.02, TOP, apex, 0.2, "Revoque")
        yo = y + sg * 0.03
        n = (0, sg, 0)
        def tim(x0, z0, x1, z1, w=0.13):
            obox((x0, yo, z0), (x1, yo, z1), n, w, 0.06, "Viga")
        tim(-hx, TOP + 0.06, hx, TOP + 0.06, w=0.14)          # la solera del hastial
        tim(0.0, TOP + 0.12, 0.0, apex - 0.08)                 # el pendolón
        zc = TOP + 0.78
        hc = (apex - zc - 0.1) / tp - 0.04
        tim(-hc, zc, hc, zc)                                   # el tirante alto
        for sx in (-1, 1):
            tim(sx * 1.2, TOP + 0.12, sx * 1.2, zu(1.2 + 0.07) - 0.06)   # dos montantes
            tim(sx * 0.08, TOP + 0.14, sx * 1.12, zc - 0.07, w=0.11)      # las riostras en V
            x0 = hx - 0.1
            tim(sx * x0, zu(x0) - 0.11, sx * 0.1, zu(0.1) - 0.11, w=0.13)   # los cabios de afuera, bajo las tejas
        barge_boards(Wh + CASA_EAVE - 0.02, Z0 - (Wh + CASA_EAVE) * tp, Z0, sg * (over_y - 0.03))
        if sg < 0:   # una ventanita en el hastial de adelante
            box((0.3, 0.03, 0.34), (-0.6, yo - 0.02, TOP + 0.42), "Hueco")
            for dz in (-0.19, 0.19): box((0.4, 0.05, 0.06), (-0.6, yo - 0.03, TOP + 0.42 + dz), "Viga")
    # la chimenea, atrás a la derecha, con el remate de ladrillo
    cx_, cy_ = CASA_CHIM
    stone_chimney(cx_, cy_, TOP - 0.2, zu(cx_), Z0 + 0.65, rnd, size=0.66, bricks=3)
    # el porche: dos postes sobre piedras, la viga, los cabios y un techito de tejas a dos aguas
    px, pyf = 0.85, -hy - 0.85
    pz = 2.08
    for sx in (-1, 1):
        solid(lambda: crag((sx * px, pyf, 0.0), (0.16, 0.16, 0.08), "Piedra_Osc", rnd, blocky=True, jit=0.1, sink=0.1))
        box((0.14, 0.14, pz), (sx * px, pyf, pz / 2), "Viga")
        obox((sx * px, pyf, pz - 0.45), (sx * px, pyf + 0.4, pz - 0.02), (1, 0, 0), 0.08, 0.08, "Viga")   # el jabalcón
        box((0.12, 0.88, 0.12), (sx * px, (pyf - hy) / 2 - 0.0, pz + 0.06), "Viga")                     # la viga hasta la pared
    box((2 * px + 0.3, 0.12, 0.14), (0, pyf, pz + 0.07), "Viga")
    pp = math.radians(33); ptp = math.tan(pp)
    pw = px + 0.3
    pZ0 = pz + 0.13 + 0.05 + pw * ptp
    run = (pw + 0.0) / math.cos(pp)
    acc = Acc()
    py0, py1 = pyf - 0.22, -hy
    for sgn in (-1, 1):
        tile_plane(acc, (0, (py0 + py1) / 2, pZ0), (sgn * math.cos(pp), 0, -math.sin(pp)), (0, 1, 0), (sgn * math.sin(pp), 0, math.cos(pp)), run, py1 - py0, rnd, rib=0.26, course=0.34)
    kk = 3; L = (py1 - py0) / kk
    for j in range(kk):
        arch_seg(acc, "Teja_Osc", (0, py0 + j * L - 0.02, pZ0 - 0.08), (0, py0 + (j + 1) * L, pZ0 - 0.06), (1, 0, 0), (0, 0, 1), 0.34, 0.16, 0.38, 0.18)
    acc.build()
    gable_prism(pyf - 0.06, pw - 0.05, pz + 0.14, pZ0 - 0.06, 0.06, "Revoque")   # el triangulito del porche
    obox((0, pyf - 0.1, pz + 0.16), (0, pyf - 0.1, pZ0 - 0.1), (0, -1, 0), 0.1, 0.05, "Viga")
    for sx in (-1, 1): obox((sx * (pw - 0.05), pyf - 0.1, pz + 0.16), (0, pyf - 0.1, pZ0 - 0.08), (0, -1, 0), 0.1, 0.05, "Viga")
    # el banco junto a la puerta
    for x in (-1.75, -1.0): crag((x, -hy - 0.25, 0.0), (0.1, 0.13, 0.2), "Piedra", rnd, blocky=True, jit=0.08, sink=0.0, tilt=0.0)
    box((1.05, 0.32, 0.06), (-1.38, -hy - 0.25, 0.43), "Tabla_Media")

# ═══════════════════════════════════════════════════════════════════════════
#  6. Las pilas (Capa_00 … Capa_05, cada una apoyada en las de abajo)
# ═══════════════════════════════════════════════════════════════════════════
class Heap:
    """Lo apilado hasta ahora, como círculos con su alto (de salmar_curandera.py)."""
    def __init__(self, floor): self.items = []; self.floor = floor
    def base(self, x, y, r):
        z = self.floor
        for (ix, iy, ir, top) in self.items:
            if math.hypot(x - ix, y - iy) < (r + ir) * 0.8: z = max(z, top)
        return z
    def put(self, x, y, r, h, sink=0.03):
        z = self.base(x, y, r)
        if z > self.floor + 0.001: z -= sink
        self.items.append((x, y, r, z + h))
        return z

def pile_planks():
    """Tablones apilados cruzados (una capa a lo largo de X, la siguiente a lo largo de Y) sobre dos
    durmientes."""
    rnd = random.Random(1001)
    L, w, th = 1.45, 0.25, 0.075
    for x in (-0.48, 0.48): box((0.12, 1.3, 0.1), (x, 0.0, 0.05), "Madera_Osc")
    z = 0.1
    for k in range(6):
        def layer(k=k, z=z):
            for i in range(4):
                off = (i - 1.5) * 0.37 + rnd.uniform(-0.015, 0.015)
                dl = rnd.uniform(-0.04, 0.04); mat = rnd.choice(("Tablon", "Tablon_Osc", "Tablon", "Tabla"))
                rz = rnd.uniform(-0.015, 0.015)
                if k % 2 == 0:
                    box((L + dl, w, th), (dl / 2, off, z + th / 2), mat, rot=(0, 0, rz))
                    for sg in (-1, 1): box((0.012, w - 0.012, th - 0.01), (dl / 2 + sg * (L + dl) / 2, off, z + th / 2), "Tronco_Corte", rot=(0, 0, rz))
                else:
                    box((w, L + dl, th), (off, dl / 2, z + th / 2), mat, rot=(0, 0, rz))
                    for sg in (-1, 1): box((w - 0.012, 0.012, th - 0.01), (off, dl / 2 + sg * (L + dl) / 2, z + th / 2), "Tronco_Corte", rot=(0, 0, rz))
        named("Capa_%02d" % k, layer)
        z += th

def pile_tiles():
    """Tejas curvas paradas de canto, encajadas una en otra en filas (dos filas por piso, tres pisos),
    sobre dos tablas."""
    rnd = random.Random(1002)
    for x in (-0.22, 0.22): box((0.1, 1.0, 0.06), (x, 0.0, 0.03), "Tabla_Osc")
    L, cw, bh = 0.42, 0.2, 0.075
    n = 12; step = 0.042
    k = 0
    for tier in range(3):
        for row, yc in enumerate((-0.23, 0.23)):
            def lay(tier=tier, yc=yc):
                acc = Acc()
                z = 0.06 + tier * (cw + 0.004)
                x0 = -(n - 1) * step / 2 - bh / 2 + rnd.uniform(-0.01, 0.01)
                for i in range(n):
                    x = x0 + i * step
                    dy = rnd.uniform(-0.012, 0.012)
                    arch_seg(acc, rnd.choice(TILE_PICK), (x, yc - L / 2 + dy, z + cw * 0.45), (x, yc + L / 2 + dy, z + cw / 2), (0, 0, 1), (1, 0, 0), cw * 0.88, bh * 0.85, cw, bh)
                acc.build()
            named("Capa_%02d" % k, lay)
            k += 1

def pile_clay():
    """Bollos de arcilla rojiza amontonados sobre una tabla: nueve abajo, cuatro encima y dos arriba."""
    rnd = random.Random(1003)
    for y in (-0.23, 0.23): box((0.95, 0.44, 0.05), (0.0, y, 0.025), "Tabla_Media" if y < 0 else "Tabla_Osc")
    heap = Heap(0.05)
    r, hh = 0.14, 0.17
    g = 0.27
    spots = [[(-g, -g), (0, -g), (g, -g), (-g, 0), (0, 0)], [(g, 0), (-g, g), (0, g), (g, g)],
             [(-g / 2, -g / 2), (g / 2, -g / 2)], [(-g / 2, g / 2), (g / 2, g / 2)], [(0.0, -0.03)], [(0.02, 0.1)]]
    for k, layer in enumerate(spots):
        def lay(layer=layer):
            for (x, y) in layer:
                x += rnd.uniform(-0.015, 0.015); y += rnd.uniform(-0.015, 0.015)
                z = heap.put(x, y, r * 0.75, hh * 0.85, sink=0.05)
                o = ico(1.0, (0, 0, 0), rnd.choice(("Arcilla", "Arcilla_Osc", "Arcilla", "Arcilla_Clara")), sub=1)
                for v in o.data.vertices:
                    k2 = 1.0 + rnd.uniform(-0.1, 0.1); v.co *= k2
                o.scale = (r * rnd.uniform(1.0, 1.15), r * rnd.uniform(0.9, 1.05), hh / 2)
                o.rotation_euler.z = rnd.uniform(0, math.tau)
                o.location = (x, y, z + hh / 2 - 0.005)
        named("Capa_%02d" % k, lay)

# ═══════════════════════════════════════════════════════════════════════════
#  Juntar, exportar
# ═══════════════════════════════════════════════════════════════════════════
# ── El almacén (5.35, docs/referencias/almacen/almacen_1_edificio.jpg) ──────────────────────────
ALM_W, ALM_D, ALM_Y = 6.8, 3.0, 0.9   # el galpón: ancho, fondo y dónde está su medio (atrás del centro: +Y)
ALM_TOP, ALM_PITCH, ALM_EAVE, ALM_EAVE_F = 3.0, 30, 0.55, 0.2   # el alero de adelante, corto: desde la cámara del juego se ve lo guardado

def storehouse(frame=False):
    """El almacén: el frente largo abierto (−Y), las tablas atrás y a los costados, el piso de tablas, los
    estantes del fondo con lo que no va en las pilas del juego, el techo de tejas con la cumbrera a lo largo
    (X) y el cobertizo de las carretillas a la derecha (+X). Con `frame`, a medio hacer: el zócalo, el piso,
    los postes, las soleras y los cabios, sin tablas ni tejas."""
    rnd = random.Random(901 if not frame else 902)
    hx, hy = ALM_W / 2, ALM_D / 2
    y0, y1 = ALM_Y - hy, ALM_Y + hy   # adelante (abierto) y atrás
    TOP = ALM_TOP
    tp = math.tan(math.radians(ALM_PITCH))
    # el zócalo de piedra baja (atrás y a los costados; adelante, una solera sobre piedras sueltas)
    for (a, b) in (((-hx, y1), (hx, y1)), ((-hx, y0), (-hx, y1)), ((hx, y0), (hx, y1))):
        L = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
        n = max(1, round(L / 0.55))
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            cx, cy = a[0] + (b[0] - a[0]) * (t0 + t1) / 2, a[1] + (b[1] - a[1]) * (t0 + t1) / 2
            sz = (L / n - 0.03, 0.3) if abs(b[0] - a[0]) > 0.1 else (0.3, L / n - 0.03)
            box((sz[0], sz[1], 0.16 + rnd.uniform(-0.02, 0.02)), (cx, cy, 0.07), rnd.choice(STONE_MATS))
    for x in (-hx + 0.2, -1.1, 1.1, hx - 0.2):
        crag((x, y0 + 0.05, 0.0), (0.32, 0.28, 0.12), "Piedra_Osc", rnd, blocky=True, jit=0.05, sink=0.0, yaw=rnd.uniform(-0.2, 0.2), tilt=0.0)
    # el piso de tablas (a lo largo de X), apenas levantado: las pilas del juego se apoyan encima
    k = 0
    y = y0 + 0.08
    while y < y1 - 0.1:
        box((ALM_W - 0.3, 0.27, 0.05), (rnd.uniform(-0.03, 0.03), y + 0.135, 0.15), rnd.choice(("Tabla", "Tabla_Media", "Tabla", "Tabla_Osc")) if not frame or k % 2 == 0 else "Tabla_Media")
        y += 0.29
        k += 1
    # los postes: las esquinas, dos adelante (el frente abierto en tres vanos) y dos atrás
    posts = [(-hx + 0.1, y0 + 0.1), (hx - 0.1, y0 + 0.1), (-hx + 0.1, y1 - 0.1), (hx - 0.1, y1 - 0.1), (-1.1, y0 + 0.1), (1.1, y0 + 0.1), (-1.1, y1 - 0.1), (1.1, y1 - 0.1)]
    for (x, y) in posts: box((0.2, 0.2, TOP - 0.18), (x, y, 0.18 + (TOP - 0.18) / 2), "Madera_Osc")
    for y in (y0 + 0.1, y1 - 0.1): box((ALM_W + 0.1, 0.2, 0.18), (0, y, TOP - 0.09), "Madera_Osc")   # las soleras de arriba
    for x in (-hx + 0.1, hx - 0.1): box((0.2, ALM_D - 0.2, 0.18), (x, ALM_Y, TOP - 0.09), "Madera_Osc")
    for x in (-1.1, 1.1):   # las ménsulas del frente (como en la referencia)
        for sg in (-1, 1): beam((x + sg * 0.1, y0 + 0.1, TOP - 0.55), (x + sg * 0.55, y0 + 0.1, TOP - 0.1), 0.045, "Madera_Osc", 5)
    Z0 = TOP + 0.06 + (hy + 0.05) * tp
    if frame:
        # los cabios en A y la cumbrera, sin tejas; tablas esperando y la escalera
        for k in range(8):
            x = -hx - 0.2 + k * (ALM_W + 0.4) / 7
            beam((x, y0 - 0.35, TOP - 0.35 * tp), (x, ALM_Y, Z0), 0.06, "Madera", 6)
            beam((x, y1 + 0.35, TOP - 0.35 * tp), (x, ALM_Y, Z0), 0.06, "Madera", 6)
        beam((-hx - 0.4, ALM_Y, Z0), (hx + 0.4, ALM_Y, Z0), 0.07, "Madera_Osc", 6)
        for k in range(3):
            board_row((-hx + 0.2, y1 + 0.02, 0.35 + k * 0.22), (hx - 0.2, y1 + 0.02, 0.35 + k * 0.22), (0, 1, 0), 0, 0.24, 0.03, "Tabla")
        ladder((hx - 0.9, y0 - 0.85, 0.0), (hx - 0.9, y0 - 0.05, TOP + 0.3), 0.44, 7)
        for k in range(4):
            box((0.24, 2.1, 0.06), (hx + 0.6 + k * 0.02, ALM_Y, 0.03 + k * 0.06), "Tablon" if k % 2 else "Tablon_Osc", rot=(0, 0, rnd.uniform(-0.04, 0.04)))
        return
    # las paredes: tablas horizontales (tinglado) atrás y a los costados
    rows = 10; bh = (TOP - 0.2 - 0.18) / rows
    for i in range(rows):
        z = 0.18 + (i + 0.5) * bh
        mat = rnd.choice(("Tabla", "Tabla", "Tabla_Media", "Tabla", "Tabla_Media", "Tabla_Osc"))
        board_row((-hx + 0.2, y1 + 0.015, z), (hx - 0.2, y1 + 0.015, z), (0, 1, 0), 0, bh + 0.025, 0.03, mat)
        for sg in (-1, 1):
            board_row((sg * (hx + 0.015), y0 + 0.2, z), (sg * (hx + 0.015), y1 - 0.2, z), (sg, 0, 0), 0, bh + 0.025, 0.03, rnd.choice(("Tabla", "Tabla_Media", "Tabla_Osc")))
    # los estantes del fondo: dos niveles de tablas sobre ménsulas, con lo que se guarda doblado o enrollado
    for x in (-3.0, -1.1, 1.1, 3.0): box((0.08, 0.5, 2.0), (x, y1 - 0.4, 1.12), "Madera_Osc")
    for z in (1.0, 1.7):
        box((ALM_W - 0.6, 0.5, 0.04), (0, y1 - 0.4, z), "Tabla_Media")
    acc = Acc()
    x = -2.85
    while x < 2.8:   # arriba: cueros enrollados, telas dobladas y abrigos; abajo: zapatos y más telas
        kind = rnd.choice(("cuero", "tela", "abrigo", "cuero", "tela"))
        if kind == "cuero":
            cyl(0.1, 0.42, (x + 0.12, y1 - 0.4, 1.83), rnd.choice(("Cuero", "Cuero", "Cuero_Osc")), verts=8, rot=(math.pi / 2, 0, 0))
            x += 0.28
        elif kind == "tela":
            for j in range(rnd.randint(2, 4)): box((0.34, 0.34, 0.06), (x + 0.18, y1 - 0.42, 1.75 + j * 0.065), rnd.choice(("Tela", "Tela", "Tela_Gris")), rot=(0, 0, rnd.uniform(-0.06, 0.06)))
            x += 0.42
        else:
            for j in range(2): box((0.38, 0.32, 0.09), (x + 0.2, y1 - 0.42, 1.77 + j * 0.09), "Abrigo", rot=(0, 0, rnd.uniform(-0.05, 0.05)))
            x += 0.44
    x = -2.8
    while x < 2.7:
        if rnd.random() < 0.55:   # pares de zapatos
            for dx in (0.0, 0.13): box((0.1, 0.24, 0.08), (x + dx, y1 - 0.45, 1.06), "Cuero_Osc")
            x += 0.36
        else:
            for j in range(rnd.randint(1, 3)): box((0.3, 0.3, 0.06), (x + 0.15, y1 - 0.42, 1.05 + j * 0.06), rnd.choice(("Tela", "Tela_Gris")))
            x += 0.4
    acc.build()
    # el techo de tejas a dos aguas, la cumbrera a lo largo (X); adelante el alero cubre el frente abierto
    p = math.radians(ALM_PITCH)
    over_x = hx + 0.35
    acc = Acc()
    for sgn in (-1, 1):
        run = (hy + 0.05 + (ALM_EAVE_F if sgn < 0 else ALM_EAVE)) / math.cos(p)
        tile_plane(acc, (0, ALM_Y, Z0), (0, sgn * math.cos(p), -math.sin(p)), (1, 0, 0), (0, sgn * math.sin(p), math.cos(p)), run, 2 * over_x, rnd)
    k = max(2, round((2 * over_x + 0.1) / 0.38)); L = (2 * over_x + 0.1) / k
    for j in range(k):   # la cumbrera: tejas grandes encimadas a lo largo
        x0 = -over_x - 0.05 + j * L
        arch_seg(acc, "Teja_Osc" if j % 2 else "Teja", (x0 - 0.03, ALM_Y, Z0 - 0.1), (x0 + L, ALM_Y, Z0 - 0.08), (0, 1, 0), (0, 0, 1), 0.42, 0.2, 0.46, 0.22)
    acc.build()
    zu = lambda y: Z0 - 0.06 - abs(y - ALM_Y) * tp   # lo de abajo del techo en cada y
    for sg in (-1, 1):   # los hastiales de tablas paradas, a los costados
        y = y0 + 0.1
        while y < y1 - 0.1:
            zt = zu(y + 0.105) - 0.012
            if zt - TOP > 0.05: box((0.04, 0.2, zt - TOP), (sg * (hx + 0.005), y + 0.1, (TOP + zt) / 2), rnd.choice(("Tabla_Media", "Tabla", "Tabla_Media")))
            y += 0.21
        for (yy, ev) in ((y0 - ALM_EAVE_F + 0.03, ALM_EAVE_F), (y1 + ALM_EAVE - 0.03, ALM_EAVE)):   # las tablas de borde
            obox((sg * (over_x - 0.02), yy, Z0 - (hy + 0.05 + ev) * tp - 0.12), (sg * (over_x - 0.02), ALM_Y, Z0 - 0.12), (sg, 0, 0), 0.16, 0.05, "Madera_Osc")
    # el cobertizo de las carretillas, a la derecha: dos postes, un techito de tejas de un agua y tablas atrás
    cx0, cx1, cy0, cy1 = hx + 0.05, hx + 1.25, y0 + 0.55, y1 - 0.05
    for y in (cy0 + 0.08, cy1 - 0.08): box((0.16, 0.16, 1.62), (cx1 - 0.08, y, 0.81), "Madera_Osc")
    box((0.16, cy1 - cy0, 0.14), (cx1 - 0.08, (cy0 + cy1) / 2, 1.62), "Madera_Osc")
    for i in range(6):
        z = 0.12 + (i + 0.5) * 0.25
        board_row((cx0 + 0.05, cy1 + 0.015, z), (cx1 - 0.15, cy1 + 0.015, z), (0, 1, 0), 0, 0.27, 0.03, rnd.choice(("Tabla", "Tabla_Media")))
    sl = math.atan2(2.1 - 1.62, cx1 - cx0)
    acc = Acc()
    tile_plane(acc, (cx0, (cy0 + cy1) / 2, 2.12), (math.cos(sl), 0, -math.sin(sl)), (0, 1, 0), (math.sin(sl), 0, math.cos(sl)), (cx1 - cx0 + 0.35) / math.cos(sl), cy1 - cy0 + 0.4, rnd, rib=0.25, course=0.34)
    acc.build()
    # un cajón y un rollo de soga adelante a la izquierda, como en la referencia
    box((0.5, 0.42, 0.4), (-hx - 0.45, y0 + 0.5, 0.2), "Tabla_Media", rot=(0, 0, 0.2))
    for j in range(4): box((0.52, 0.04, 0.05), (-hx - 0.45, y0 + 0.29 + j * 0.0, 0.08 + j * 0.1), "Madera_Osc", rot=(0, 0, 0.2))

PIECES = {
    "almacen": lambda: storehouse(False), "armazon_almacen": lambda: storehouse(True),
    "aserradero": sawmill, "armazon_aserradero": sawmill_frame,
    "horno_tejas": tile_kiln, "armazon_horno_tejas": tile_kiln_frame,
    "cantera": quarry, "armazon_cantera": quarry_frame,
    "barrero": clay_pit_site, "armazon_barrero": clay_pit_frame,
    "casa": lambda: house_l2(False), "armazon_casa": lambda: house_l2(True),
    "casa_piedra": lambda: house_l3(False), "armazon_casa_piedra": lambda: house_l3(True),
    "pila_tablones": pile_planks, "pila_tejas": pile_tiles, "pila_arcilla": pile_clay,
}
KEEP = ("Capa_", "Luz")
TRIS = {}

def finalize(name):
    """Junta todo en una malla por nombre: la pieza, y aparte "Luz" (la ventana) y "Capa_NN" (en la pila,
    el resto se llama "Base"). Los vacíos ("Mesa", "Toca") quedan como están."""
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
    TRIS[name] = tris
    print("TALLERES_B", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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

def shoot(path, objs, view, lens=50, res=(1000, 750), ortho=False, margin=0.8, target=None):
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
        print("  nodo %-16s %-6s Godot (%.2f, %.2f, %.2f)" % (o.name, o.type, p.x, p.z, -p.y))
    return lo, hi

def marker_mat(name, col):
    mk = bpy.data.materials.new(name); mk.use_nodes = True
    b = mk.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Emission Color"].default_value = (*col, 1); b.inputs["Emission Strength"].default_value = 2.0
    return mk

def outline(cx, cy, w, d, z, mat, t=0.05):
    marks = []
    for (a, bb) in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        p0 = Vector((cx + a[0] * w / 2, cy + a[1] * d / 2, z)); p1 = Vector((cx + bb[0] * w / 2, cy + bb[1] * d / 2, z))
        bpy.ops.mesh.primitive_cube_add(size=1, location=(p0 + p1) / 2); m = act()
        m.scale = (max(abs(p1.x - p0.x), t), max(abs(p1.y - p0.y), t), 0.02); m.data.materials.append(mat); marks.append(m)
    return marks

def disc(x, y, z, r, mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=r, depth=0.02, location=(x, y, z)); m = act(); m.data.materials.append(mat)
    return m

MEDIDAS = os.path.join(SHOTS, "medidas.json")

def save_measures():
    os.makedirs(SHOTS, exist_ok=True)
    old = {}
    if os.path.exists(MEDIDAS):
        try: old = json.load(open(MEDIDAS))
        except Exception: old = {}
    for n, bb in SOLID.items():
        e = old.setdefault(n, {})
        e["solido_blender"] = bb
        e["tris"] = TRIS.get(n)
        if n in INFO: e.update({k: list(v) for k, v in INFO[n].items()})
    for n, t in TRIS.items(): old.setdefault(n, {})["tris"] = t
    json.dump(old, open(MEDIDAS, "w"), indent=1)

def render_piece(name):
    os.makedirs(SHOTS, exist_ok=True)
    reset(); stage()
    objs = load(name)
    print("FOTO", name)
    report(objs)
    meshes = [o for o in objs if o.type == "MESH"]
    if name.startswith("pila_"):
        caps = sorted([o for o in objs if o.name.startswith("Capa_")], key=lambda o: o.name)
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), lens=60, res=(800, 600), margin=1.0)
        # 1, 3 y 6 capas, lado a lado
        lo, hi = bbox(meshes); w = (hi.x - lo.x) * 1.5
        extra = []
        for j, k in enumerate((1, 3)):
            new = load(name, offset=(-(2 - j) * w, 0, 0))
            for o in new:
                if o.name.startswith("Capa_") and int(o.name[5:7]) >= k: o.hide_render = True; o.hide_set(True)
            extra += [o for o in new if o.type == "MESH"]
        shoot(os.path.join(SHOTS, name + "_capas.png"), meshes + extra, (0.6, -1.15, 0.8), lens=50, res=(1100, 550), margin=0.95)
        return
    if name.startswith("armazon_"):
        shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), res=(900, 675), margin=0.9)
        return
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.75), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)   # la cámara del juego sin girar, a 45°
    if name.startswith("casa"):
        shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.3), res=(900, 675))
        shoot(os.path.join(SHOTS, name + "_lado.png"), meshes, (1.0, -0.25, 0.35), res=(900, 675))
        return
    # arriba, ortográfica: el sólido (rojo), la Mesa y donde se para (verde), la pila sugerida y su lugar de uso (azul)
    info = {}
    if os.path.exists(MEDIDAS):
        info = json.load(open(MEDIDAS)).get(name, {})
    red, blue, grn = marker_mat("R", (1, 0.05, 0.05)), marker_mat("A", (0.1, 0.3, 1.0)), marker_mat("G", (0.1, 1.0, 0.2))
    lo, hi = bbox(meshes)
    zt = hi.z + 0.2
    marks = []
    if "solido_blender" in info:
        x0, y0, x1, y1 = info["solido_blender"]
        marks += outline((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, zt, red)
    if "mesa" in info:
        marks.append(disc(info["mesa"][0], info["mesa"][1], zt, 0.14, grn))
        marks.append(disc(info["toca"][0], info["toca"][1], zt, 0.22, grn))
    if "pila" in info:
        px, py, pw, pd = info["pila"]
        marks += outline(px, py, pw, pd, zt, blue)
        marks.append(disc(px, py - 1.7, zt, 0.2, blue))
    shoot(os.path.join(SHOTS, name + "_arriba.png"), meshes + marks, (0.0, 0.0, 1.0), ortho=True, res=(1000, 800), margin=1.15, target=None)
    for m in marks: bpy.data.objects.remove(m)

def render_houses():
    """La choza (de assets), la casa y la casa de piedra lado a lado: se tienen que leer como la misma casa."""
    reset(); stage()
    choza_dir = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    objs = []
    for (n, x, folder) in (("choza", -6.8, choza_dir), ("casa", 0.0, None), ("casa_piedra", 6.8, None)):
        p = os.path.join(folder or OUT, n + ".glb")
        if os.path.exists(p): objs += load(n, folder=folder, offset=(x, 0, 0))
    meshes = [o for o in objs if o.type == "MESH"]
    shoot(os.path.join(SHOTS, "casas_juntas.png"), meshes, (0.4, -1.15, 0.55), res=(1500, 700), margin=0.62)
    shoot(os.path.join(SHOTS, "casas_juego.png"), meshes, (0.0, -1.0, 1.0), res=(1500, 700), margin=0.62)

def render_workshops():
    reset(); stage()
    choza_dir = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
    objs = []
    for (n, x, folder) in (("choza", -13.0, choza_dir), ("aserradero", -6.5, None), ("horno_tejas", 0.0, None), ("cantera", 7.5, None), ("barrero", 14.5, None)):
        p = os.path.join(folder or OUT, n + ".glb")
        if os.path.exists(p): objs += load(n, folder=folder, offset=(x, 0, 0))
    meshes = [o for o in objs if o.type == "MESH"]
    shoot(os.path.join(SHOTS, "talleres_juntos.png"), meshes, (0.25, -1.15, 0.8), res=(1600, 650), margin=0.55)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    if not RENDER_ONLY:
        reset(); CUR["name"] = n; fn(); finalize(n)
    done.append(n)
if not RENDER_ONLY: save_measures()
if RENDER or RENDER_ONLY:
    for n in done: render_piece(n)
    if any(n in done for n in ("casa", "casa_piedra")): render_houses()
    if any(n in done for n in ("aserradero", "horno_tejas", "cantera", "barrero")): render_workshops()
    if os.path.exists(MEDIDAS):
        for n, e in json.load(open(MEDIDAS)).items():
            if "solido_blender" not in e: continue
            x0, y0, x1, y1 = e["solido_blender"]
            line = "MEDIDA %s: solido [%.2f, %.2f], solido_c [%.2f, %.2f]" % (n, x1 - x0, y1 - y0, (x0 + x1) / 2, -(y0 + y1) / 2)
            if "mesa" in e: line += ", mesa (%.2f, 0, %.2f), toca (%.2f, 0, %.2f), pila (%.2f, 0, %.2f)" % (e["mesa"][0], -e["mesa"][1], e["toca"][0], -e["toca"][1], e["pila"][0], -e["pila"][1])
            print(line)
