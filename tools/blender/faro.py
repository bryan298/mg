# Faro de Salmar — modelo héroe generado por código (Blender 5.x).
# Uso: Blender -b --python faro.py -- <salida_dir> [ruina]
import bpy, bmesh, math, random, sys, os
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp"
RUINA = len(argv) > 1 and argv[1] == "ruina"
random.seed(7741)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ── Materiales ──────────────────────────────────────────────────────────────
def mat(name, rgb, rough=0.9, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    # Colores escritos en sRGB; glTF guarda lineal.
    b.inputs["Base Color"].default_value = (*[pow(c, 2.2) for c in rgb], 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*[pow(c, 2.2) for c in emit], 1.0)
        b.inputs["Emission Strength"].default_value = 0.0
    return m

# Cuatro tonos de sillar (de claro a gastado) + piedra oscura para molduras.
STONES = [
    mat("Piedra_1", (0.50, 0.47, 0.41)),
    mat("Piedra_2", (0.43, 0.41, 0.36)),
    mat("Piedra_3", (0.36, 0.34, 0.30)),
    mat("Piedra_4", (0.29, 0.28, 0.25), 0.95),
]
STONE_A = STONES[0]
STONE_B = STONES[1]
STONE_D = mat("Piedra_Moldura", (0.24, 0.23, 0.21))
MORTAR = mat("Mortero", (0.20, 0.19, 0.17), 0.95)
WOOD = mat("Madera_Puerta", (0.24, 0.15, 0.09), 0.85)
IRON = mat("Hierro", (0.10, 0.10, 0.11), 0.45, 0.8)
COPPER = mat("Cobre_Verdin", (0.30, 0.52, 0.46), 0.5, 0.55)
SLATE = mat("Pizarra", (0.22, 0.24, 0.27), 0.75)
GLASS = mat("Vidrio_Linterna", (0.95, 0.78, 0.45), 0.15, 0.0, emit=(1.0, 0.78, 0.42))
WINDOW = mat("Ventana_Oscura", (0.05, 0.05, 0.06), 0.3)

def link(obj):
    bpy.context.collection.objects.link(obj)
    return obj

def new_obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(material)
    return link(ob)

def bevel(ob, width=0.03, segments=2):
    m = ob.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(35)

def shade_smooth_by_angle(ob, deg=35):
    for p in ob.data.polygons:
        p.use_smooth = True
    if hasattr(ob.data, "set_sharp_from_angle"):
        ob.data.set_sharp_from_angle(angle=math.radians(deg))

# ── Torre con hiladas de piedra ────────────────────────────────────────────
# Cada hilada es un anillo de 16 sillares con pequeñas irregularidades; entre
# hiladas, un anillo de mortero apenas hundido: se leen las piedras a distancia.
SIDES = 16
H_TOWER = 8.0 if RUINA else 13.0
R0, R1 = 2.55, 1.80
COURSE = 0.55

def tower_radius(y):
    return R0 + (R1 - R0) * (y / 13.0)

def stone_course(y0, y1, idx, broken_top=False, out=None):
    bm = bmesh.new()
    offset = (idx % 2) * (math.pi / SIDES)
    for s in range(SIDES):
        a0 = 2 * math.pi * s / SIDES + offset + 0.012
        a1 = 2 * math.pi * (s + 1) / SIDES + offset - 0.012
        top = y1
        if broken_top:
            top = y0 + (y1 - y0) * random.uniform(-0.2, 1.0)
            if top <= y0 + 0.05:
                continue
        bulge = random.uniform(0.0, 0.05)
        r_in0, r_in1 = tower_radius(y0) - 0.35, tower_radius(top) - 0.35
        r_out0, r_out1 = tower_radius(y0) + bulge, tower_radius(top) + bulge
        verts = []
        for (r, y) in ((r_in0, y0), (r_out0, y0), (r_out1, top), (r_in1, top)):
            for a in (a0, a1):
                verts.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, y)))
        v = verts
        # caras de la caja (8 vértices: pares por ángulo)
        faces = [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0), (0, 2, 4, 6), (1, 7, 5, 3)]
        # Tono: abajo predominan los oscuros (humedad, salitre), arriba los claros.
        t = (y0 - 1.0) / 13.0
        weights = [0.15 + t * 0.6, 0.35, 0.3 - t * 0.15, 0.25 - t * 0.2]
        tone = random.choices(range(4), weights=[max(w, 0.02) for w in weights])[0]
        blk = out[tone] if out is not None else bm
        vv = [blk.verts.new(x.co) for x in v] if out is not None else v
        for f in faces:
            try:
                blk.faces.new([vv[i] for i in f])
            except ValueError:
                pass
    for b in (out if out is not None else [bm]):
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
    return bm

courses = int(H_TOWER / COURSE)
tone_bms = [bmesh.new() for _ in range(4)]
for i in range(courses):
    y0 = 1.0 + i * COURSE
    y1 = y0 + COURSE - 0.04
    last = RUINA and i >= courses - 3
    scratch = stone_course(y0, y1, i, broken_top=last, out=tone_bms)
    scratch.free()
for k in range(4):
    ob = new_obj("Torre_Sillares_%d" % k, tone_bms[k], STONES[k])
    bevel(ob, 0.04, 2)
    shade_smooth_by_angle(ob)

# Núcleo de mortero (rellena las juntas)
bpy.ops.mesh.primitive_cone_add(vertices=SIDES, radius1=R0 - 0.06, radius2=tower_radius(1.0 + H_TOWER) - 0.06,
                                depth=H_TOWER, location=(0, 0, 1.0 + H_TOWER / 2))
core = bpy.context.active_object; core.name = "Torre_Mortero"
core.data.materials.append(MORTAR)

# Zócalo octogonal escalonado
for k, (r, h, z) in enumerate(((3.6, 0.45, 0.22), (3.2, 0.45, 0.67))):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=h, location=(0, 0, z))
    base = bpy.context.active_object; base.name = "Zocalo_%d" % k
    base.data.materials.append(STONE_D)
    bevel(base, 0.06, 2)

# Puerta en arco con dintel
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -tower_radius(1.5) - 0.02, 2.0))
door = bpy.context.active_object; door.name = "Puerta"; door.scale = (0.95, 0.12, 1.9)
door.data.materials.append(WOOD); bevel(door, 0.03, 1)
# Arco de medio punto con 7 dovelas sobre la puerta (antes un disco pegado).
door_y = -tower_radius(2.9) - 0.06
for k in range(7):
    a = math.pi * (k + 0.5) / 7
    rr = 0.72
    bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * rr, door_y, 2.95 + math.sin(a) * rr))
    vs = bpy.context.active_object; vs.name = "Dovela"
    vs.scale = (0.3, 0.34, 0.24); vs.rotation_euler = (0, -(a - math.pi / 2), 0)
    vs.data.materials.append(STONE_D); bevel(vs, 0.03, 1)
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.5, depth=0.14, location=(0, door_y + 0.12, 2.95), rotation=(math.pi / 2, 0, 0))
tym = bpy.context.active_object; tym.name = "Timpano"; tym.data.materials.append(WOOD)
for x in (-0.68, 0.68):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -tower_radius(2.0) - 0.05, 2.0))
    jamb = bpy.context.active_object; jamb.name = "Jamba"; jamb.scale = (0.22, 0.3, 2.0)
    jamb.data.materials.append(STONE_D); bevel(jamb, 0.03, 1)

# Ventanas en espiral (troneras)
n_win = 3 if RUINA else 5
for i in range(n_win):
    y = 3.8 + i * 1.9
    if y > H_TOWER - 0.5: break
    a = math.radians(70 + i * 105)
    r = tower_radius(y)
    x, z0 = math.cos(a) * r, math.sin(a) * r
    # Hueco oscuro apenas hundido + alféizar y dintel que sobresalen un poco.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x * 0.995, z0 * 0.995, y))
    w = bpy.context.active_object; w.name = "Ventana_%d" % i
    w.scale = (0.42, 0.34, 0.78); w.rotation_euler = (0, 0, a)
    w.data.materials.append(WINDOW)
    for dz, sz in ((0.47, 0.16), (-0.47, 0.12)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x * 1.035, z0 * 1.035, y + dz))
        l = bpy.context.active_object; l.name = "Marco_%d" % i
        l.scale = (0.22, 0.6, sz); l.rotation_euler = (0, 0, a)
        l.data.materials.append(STONE_D); bevel(l, 0.02, 1)

if not RUINA:
    top = 1.0 + H_TOWER
    # Ménsulas bajo la galería
    for s in range(SIDES):
        a = 2 * math.pi * (s + 0.5) / SIDES
        r = tower_radius(top) + 0.18
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * r, math.sin(a) * r, top - 0.25))
        c = bpy.context.active_object; c.name = "Mensula"
        c.scale = (0.45, 0.2, 0.5); c.rotation_euler = (0, 0, a)
        c.data.materials.append(STONE_D); bevel(c, 0.03, 1)
    # Piso de la galería
    bpy.ops.mesh.primitive_cylinder_add(vertices=SIDES, radius=2.55, depth=0.32, location=(0, 0, top + 0.16))
    deck = bpy.context.active_object; deck.name = "Galeria"
    deck.data.materials.append(STONE_D); bevel(deck, 0.05, 2)
    # Baranda de hierro
    for s in range(24):
        a = 2 * math.pi * s / 24
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.035, depth=0.95, location=(math.cos(a) * 2.42, math.sin(a) * 2.42, top + 0.8))
        p = bpy.context.active_object; p.name = "Baranda_Poste"; p.data.materials.append(IRON)
    for zz in (top + 1.25, top + 0.75):
        bpy.ops.mesh.primitive_torus_add(major_radius=2.42, minor_radius=0.03, major_segments=48, minor_segments=6, location=(0, 0, zz))
        t = bpy.context.active_object; t.name = "Baranda_Riel"; t.data.materials.append(IRON)
    # Linterna octogonal: base, vidrio, montantes, cúpula
    lz = top + 0.32
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=1.45, depth=0.55, location=(0, 0, lz + 0.27))
    lb = bpy.context.active_object; lb.name = "Linterna_Base"; lb.data.materials.append(STONE_D); bevel(lb, 0.04, 1)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=1.28, depth=2.0, location=(0, 0, lz + 1.55))
    glass = bpy.context.active_object; glass.name = "Glass"; glass.data.materials.append(GLASS)
    for s in range(8):
        a = 2 * math.pi * s / 8 + math.pi / 8
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * 1.30, math.sin(a) * 1.30, lz + 1.55))
        m_ = bpy.context.active_object; m_.name = "Montante"
        m_.scale = (0.09, 0.09, 2.05); m_.rotation_euler = (0, 0, a)
        m_.data.materials.append(IRON)
    bpy.ops.mesh.primitive_torus_add(major_radius=1.32, minor_radius=0.06, major_segments=8, minor_segments=6, location=(0, 0, lz + 2.58))
    rim = bpy.context.active_object; rim.name = "Cornisa"; rim.data.materials.append(IRON)
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=1.62, radius2=0.12, depth=1.5, location=(0, 0, lz + 3.33))
    dome = bpy.context.active_object; dome.name = "Cupula"; dome.data.materials.append(COPPER)
    shade_smooth_by_angle(dome, 40)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.2, location=(0, 0, lz + 4.15))
    ball = bpy.context.active_object; ball.name = "Remate"; ball.data.materials.append(COPPER)
    shade_smooth_by_angle(ball, 80)
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.04, radius2=0.0, depth=0.8, location=(0, 0, lz + 4.7))
    sp = bpy.context.active_object; sp.name = "Pararrayos"; sp.data.materials.append(IRON)
else:
    # Escombros caídos alrededor de la torre rota
    for i in range(26):
        a = random.uniform(0, 2 * math.pi); r = random.uniform(3.4, 7.0)
        s = random.uniform(0.25, 0.6)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(math.cos(a) * r, math.sin(a) * r, s * 0.35))
        rb = bpy.context.active_object; rb.name = "Escombro"
        rb.scale = (s * random.uniform(1.0, 1.6), s, s * 0.7)
        rb.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4), random.uniform(0, math.pi))
        rb.data.materials.append(STONE_A if i % 2 else STONE_B); bevel(rb, 0.04, 1)

# ── Casa del farero ────────────────────────────────────────────────────────
cx, cy = 0.0, 4.6
bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cy, 1.5))
house = bpy.context.active_object; house.name = "Casa_Muros"; house.scale = (4.2, 3.6, 2.2)
house.data.materials.append(STONES[2]); bevel(house, 0.06, 2)
# Esquineros alternados (piedra clara) y zócalo oscuro
for sx in (-1, 1):
    for sy in (-1, 1):
        for k in range(5):
            big = k % 2 == 0
            bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + sx * (2.1 - (0.18 if big else 0.12)), cy + sy * (1.8 - (0.12 if big else 0.18)), 0.62 + k * 0.42))
            q = bpy.context.active_object; q.name = "Esquinero"
            q.scale = (0.5 if big else 0.32, 0.32 if big else 0.5, 0.38)
            q.data.materials.append(STONES[0]); bevel(q, 0.025, 1)
bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cy, 0.22))
zz = bpy.context.active_object; zz.name = "Casa_Zocalo"; zz.scale = (4.4, 3.8, 0.44)
zz.data.materials.append(STONE_D); bevel(zz, 0.04, 1)
if not RUINA:
    # Techo a dos aguas de pizarra
    bm = bmesh.new()
    w, d, h0, h1 = 2.4, 2.1, 2.6, 4.1
    pts = [(-w, -d, h0), (w, -d, h0), (w, d, h0), (-w, d, h0), (-w, 0, h1), (w, 0, h1)]
    vv = [bm.verts.new((cx + x, cy + y, z)) for (x, y, z) in pts]
    for f in ((0, 1, 5, 4), (3, 4, 5, 2), (0, 4, 3), (1, 2, 5)):
        bm.faces.new([vv[i] for i in f])
    roof = new_obj("Casa_Techo", bm, SLATE)
    sol = roof.modifiers.new("Grosor", "SOLIDIFY"); sol.thickness = 0.14
    bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + 1.5, cy + 0.9, 4.0))
    ch = bpy.context.active_object; ch.name = "Chimenea"; ch.scale = (0.55, 0.55, 1.4)
    ch.data.materials.append(STONE_D); bevel(ch, 0.03, 1)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + 2.11, cy, 1.25))
    dd = bpy.context.active_object; dd.name = "Casa_Puerta"; dd.scale = (0.1, 0.9, 1.7)
    dd.data.materials.append(WOOD)
    for wy in (-1.1, 1.1):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + wy, cy + 1.81, 1.7))
        ww = bpy.context.active_object; ww.name = "Casa_Ventana"; ww.scale = (0.6, 0.06, 0.6)
        ww.data.materials.append(WINDOW)

# ── Unir por material y aplicar modificadores (menos draw calls en Godot) ──
bpy.ops.object.select_all(action="DESELECT")
for ob in list(scene.objects):
    if ob.type != "MESH": continue
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def join_by_material():
    groups = {}
    for ob in list(scene.objects):
        if ob.type != "MESH" or ob.name == "Glass": continue
        key = ob.data.materials[0].name if ob.data.materials else "none"
        groups.setdefault(key, []).append(ob)
    for key, obs in groups.items():
        if len(obs) < 2:
            obs[0].name = key
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        bpy.context.active_object.name = key
join_by_material()

tris = sum(len(o.data.polygons) for o in scene.objects if o.type == "MESH")
print("FARO_POLIGONOS", tris)

name = "lighthouse_ruin" if RUINA else "lighthouse"
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True)

# ── Render de revisión ─────────────────────────────────────────────────────
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
ground = bpy.context.active_object
ground.data.materials.append(mat("Pasto", (0.20, 0.30, 0.11), 1.0))
sun = bpy.data.lights.new("Sol", "SUN"); sun.energy = 4.5; sun.angle = math.radians(2)
so = bpy.data.objects.new("Sol", sun); so.rotation_euler = (math.radians(50), math.radians(10), math.radians(35)); link(so)
world = bpy.data.worlds.new("Cielo"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.68, 0.85, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
cam = bpy.data.cameras.new("Cam"); cam.lens = 40
co = bpy.data.objects.new("Cam", cam); link(co)
co.location = (17, -21, 10);
direction = Vector((0, 1.5, 7.0)) - co.location
co.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
scene.camera = co
for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue
scene.render.resolution_x = 1100; scene.render.resolution_y = 1100
try:
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -0.4
except Exception:
    pass
scene.render.filepath = os.path.join(OUT, name + "_render.png")
bpy.ops.render.render(write_still=True)
print("FARO_LISTO", name)
