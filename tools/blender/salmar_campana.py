# ═══════════════════════════════════════════════════════════════════════════
#  Salmar · la campana (paso 12c-3; docs/referencias/fase12/amenazas_3_lobos.jpg, panel ALARM)
# ═══════════════════════════════════════════════════════════════════════════
#  Uso:  Blender -b --python tools/blender/salmar_campana.py -- <carpeta_salida> [render] [pieza …]
#    … -- assets/buildings/salmar campana armazon_campana
#  Con `render`, las fotos (del glb ya exportado) van a /tmp/salmar_campana_render/.
#
#  - campana:          el poste de la campana del panel ALARM: un poste alto de tronco sobre un pie de
#                      piedras, el brazo que sale hacia adelante con su riostra en diagonal, la campana
#                      de bronce colgada del brazo por su yugo y la soga que baja hasta la mano del que
#                      toca. La campana va en su propio nodo ("Campana", el origen en el eje de donde
#                      cuelga: el juego la hace balancear girándola en X) y la soga también ("Soga", el
#                      origen arriba: se balancea con ella). "Toca" (vacío): donde se para el que toca.
#  - armazon_campana:  a medio hacer: el pie de piedras, el poste parado con el puntal y el brazo en el
#                      suelo, todavía sin la campana.
#  Facetado, metros reales, el frente hacia −Y de Blender (= +Z de Godot). No depende de ningún otro
#  script: los ayudantes están copiados de salmar_curandera.py.
# ═══════════════════════════════════════════════════════════════════════════
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RENDER = "render" in argv
RENDER_ONLY = "solo_fotos" in argv   # no arma nada: saca las fotos de los glb que ya están en la carpeta
SHOTS = "/tmp/salmar_campana_render"
HERE = os.path.dirname(os.path.abspath(__file__))

PALETTE = {
    # los de salmar_obras.py
    "Corteza": (0.47, 0.32, 0.19), "Corteza_Osc": (0.36, 0.24, 0.14), "Tronco_Corte": (0.80, 0.64, 0.42),
    "Madera": (0.62, 0.45, 0.27), "Madera_Osc": (0.36, 0.24, 0.14), "Poste": (0.40, 0.27, 0.16),
    "Piedra": (0.62, 0.60, 0.56), "Piedra_Osc": (0.48, 0.46, 0.43), "Soga": (0.62, 0.52, 0.36),
    "Hierro": (0.25, 0.24, 0.24), "Tierra": (0.38, 0.31, 0.24), "Tierra_Osc": (0.29, 0.23, 0.18),
    # la campana (12c-3)
    "Bronce": (0.70, 0.46, 0.22), "Bronce_Osc": (0.45, 0.28, 0.13), "Badajo": (0.30, 0.29, 0.28),
}
# (aspereza, metal): lo que no está acá va con 0,9 y sin metal, como en salmar_obras.py
FINISH = {"Hierro": (0.6, 0.5), "Bronce": (0.45, 0.75), "Bronce_Osc": (0.55, 0.7), "Badajo": (0.6, 0.6)}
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

# ── La campana ──────────────────────────────────────────────────────────────
POST_H = 3.3          # alto del poste
ARM_Y = -1.05         # hasta dónde sale el brazo hacia adelante (−Y)
ARM_Z = 3.05          # a qué altura va el brazo
PIVOT = (0.0, -0.85, ARM_Z - 0.1)   # el eje de la campana (debajo del brazo)
BELL_H = 0.66         # alto de la campana (sin el yugo): grande, que se lea desde la cámara del juego
ROPE_FOOT = (0.4, -0.95, 1.0)       # donde termina la soga (a la altura de la mano), afuera de la campana
STAND = (0.55, -1.25)                # donde se para el que toca (x, y de Blender)

def stone_foot(rnd):
    for k in range(9):   # el pie de piedras alrededor del poste
        a = k * math.tau / 9 + rnd.uniform(-0.2, 0.2)
        d = rnd.uniform(0.32, 0.48)
        o = box((rnd.uniform(0.22, 0.32), rnd.uniform(0.18, 0.26), rnd.uniform(0.14, 0.22)), (math.cos(a) * d, math.sin(a) * d, 0.07), "Piedra" if k % 3 else "Piedra_Osc",
            rot=(rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), a))
    bpy.ops.mesh.primitive_cylinder_add(vertices=9, radius=0.62, depth=0.03, location=(0, 0, 0.012))
    o = act(); o.data.materials.append(M("Tierra_Osc"))

def post_and_arm(rnd, with_arm=True):
    tube([(0, 0, 0.0), (0.01, 0.005, POST_H * 0.5), (0, 0, POST_H)], [0.15, 0.14, 0.13], "Poste", sides=8)
    tube([(0, 0, POST_H), (0, 0, POST_H + 0.04)], 0.13, "Tronco_Corte", sides=8)   # el corte de arriba
    if not with_arm: return
    tube([(0, 0.12, ARM_Z), (0, ARM_Y - 0.12, ARM_Z - 0.02)], [0.1, 0.09], "Poste", sides=7)   # el brazo, entra en el poste
    tube([(0, ARM_Y - 0.14, ARM_Z - 0.02), (0, ARM_Y - 0.18, ARM_Z - 0.02)], 0.09, "Tronco_Corte", sides=7)
    tube([(0, -0.08, ARM_Z - 0.95), (0, -0.62, ARM_Z - 0.06)], [0.065, 0.06], "Madera_Osc", sides=6)   # la riostra en diagonal
    for z in (ARM_Z - 0.06, ARM_Z + 0.06):   # las sogas que atan el brazo al poste
        tube([(0.13, -0.1, z), (0.13, 0.1, z)], 0.02, "Soga", sides=5)
        tube([(-0.13, -0.1, z), (-0.13, 0.1, z)], 0.02, "Soga", sides=5)
    px, py, pz = PIVOT
    for sx in (-1, 1):   # los dos herrajes de donde cuelga el yugo
        box((0.03, 0.05, 0.16), (sx * 0.2, py, pz + 0.05), "Hierro")

def bell():
    """La campana con su yugo, colgando del eje (PIVOT); el origen queda en el eje."""
    px, py, pz = PIVOT
    top = pz - 0.1
    # El yugo de madera y el eje de hierro
    box((0.44, 0.16, 0.13), (px, py, pz - 0.02), "Madera_Osc")
    tube([(px - 0.23, py, pz), (px + 0.23, py, pz)], 0.024, "Hierro", sides=6)
    # El cuerpo: un perfil de campana girado (radio, alto desde abajo)
    k = BELL_H / 0.52   # el perfil, medido para 0,52 m de alto
    prof = [(r * k, h * k) for (r, h) in [(0.0, 0.52), (0.075, 0.52), (0.13, 0.49), (0.155, 0.42), (0.165, 0.30),
            (0.19, 0.16), (0.235, 0.06), (0.27, 0.02), (0.27, 0.0), (0.24, 0.0)]]
    bot = top - BELL_H
    pts = [(r, bot + h) for (r, h) in prof]
    o = lathe(pts, "Bronce", sides=14, name="cuerpo")
    o.location = (px, py, 0)
    # El labio de abajo, más oscuro, y la corona de arriba
    tube([(px, py, bot + 0.005), (px, py, bot + 0.05)], [0.275 * k, 0.275 * k], "Bronce_Osc", sides=14)
    tube([(px, py, top), (px, py, top + 0.06)], [0.07 * k, 0.06 * k], "Bronce_Osc", sides=8)
    # El badajo, adentro, asomando
    tube([(px, py, top - 0.03), (px, py, bot + 0.02)], 0.015, "Badajo", sides=5)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, radius=0.06, location=(px, py, bot + 0.02))
    b = act(); b.data.materials.append(M("Badajo"))

def rope():
    """La soga, de la palanca del yugo a la mano (el origen arriba, en el eje)."""
    px, py, pz = PIVOT
    tube([(px + 0.2, py, pz - 0.02), (px + 0.3, py - 0.05, pz - 0.8), (ROPE_FOOT[0], ROPE_FOOT[1], ROPE_FOOT[2])], [0.018, 0.018, 0.017], "Soga", sides=5)
    tube([(ROPE_FOOT[0], ROPE_FOOT[1], ROPE_FOOT[2] + 0.02), (ROPE_FOOT[0], ROPE_FOOT[1], ROPE_FOOT[2] - 0.1)], 0.028, "Soga", sides=5)   # el nudo

ORIGINS = {}

def bell_post():
    rnd = random.Random(41)
    stone_foot(rnd)
    post_and_arm(rnd)
    named("Campana", bell)
    named("Soga", rope)
    ORIGINS["Campana"] = PIVOT
    ORIGINS["Soga"] = PIVOT
    empty("Toca", (STAND[0], STAND[1], 0.0))

def bell_post_frame():
    rnd = random.Random(41)
    stone_foot(rnd)
    post_and_arm(rnd, with_arm=False)
    tube([(0.0, -0.05, 1.8), (0.0, -1.6, 0.05)], [0.07, 0.06], "Madera_Osc", sides=6)   # el puntal que lo sostiene
    tube([(0.9, -0.6, 0.1), (0.95, 0.5, 0.1)], [0.1, 0.09], "Poste", sides=7)            # el brazo, en el suelo
    tube([(-0.8, -0.5, 0.07), (-0.8, 0.4, 0.07)], [0.065, 0.06], "Madera_Osc", sides=6)   # la riostra, en el suelo

PIECES = {"campana": bell_post, "armazon_campana": bell_post_frame}
KEEP = ("Campana", "Soga")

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
        p.name = key
        p.data.name = key
        bpy.ops.object.shade_flat()
        if key in ORIGINS:
            bpy.context.scene.cursor.location = ORIGINS[key]
            bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        tris += sum(len(f.vertices) - 2 for f in p.data.polygons)
    print("CAMPANA", name, "triangulos", tris, "nodos", sorted(o.name for o in bpy.context.scene.objects))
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
    shoot(os.path.join(SHOTS, name + "_34.png"), meshes, (0.85, -1.15, 0.55), margin=0.9)
    shoot(os.path.join(SHOTS, name + "_frente.png"), meshes, (0.0, -1.0, 0.25))
    shoot(os.path.join(SHOTS, name + "_lado.png"), meshes, (1.0, 0.0, 0.2))
    shoot(os.path.join(SHOTS, name + "_juego.png"), meshes, (0.0, -1.0, 1.0), margin=0.95)
    if name == "campana":   # balanceada, como suena en el juego
        for o in objs:
            if o.name in ("Campana", "Soga"): o.rotation_euler.x += math.radians(28)
        bpy.context.view_layer.update()
        shoot(os.path.join(SHOTS, "campana_sonando.png"), meshes, (1.0, -0.4, 0.3))
        choza = os.path.join(HERE, "..", "..", "assets", "buildings", "salmar")
        if os.path.exists(os.path.join(choza, "choza.glb")):
            other = load("choza", folder=choza, offset=(-5.5, 1.0, 0.0))
            shoot(os.path.join(SHOTS, "campana_y_choza.png"), meshes + [o for o in other if o.type == "MESH"], (0.55, -1.15, 0.5), res=(1600, 900), margin=0.95)

ONLY = [a for a in argv[1:] if a in PIECES]
done = []
for n, fn in PIECES.items():
    if ONLY and n not in ONLY: continue
    reset(); ORIGINS.clear(); fn(); finalize(n); done.append(n)
if RENDER:
    for n in done: render_piece(n)
    print("TOCA (Godot): (%.2f, 0, %.2f)" % (STAND[0], -STAND[1]))
