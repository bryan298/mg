"""Íconos de Salmar: cada edificio dibujado desde su propio modelo del juego.

Blender -b --python salmar_iconos.py -- <carpeta_salida> [tipo|all]

Por cada tipo:
  1. importa assets/buildings/salmar/<tipo>.glb (el mismo que se construye en el
     juego; los que no tienen modelo —empalizada, puerta, camino— se arman acá);
  2. lo renderiza en vista 3/4 con luz cálida, fondo transparente y trazo de tinta
     (Freestyle), como una ilustración;
  3. lo compone en un medallón: disco de pergamino con viñeta y textura de papel,
     aro de madera oscura con filetes de bronce y una sombra suave debajo del
     edificio; el color se lleva un poco hacia el sepia para que todos combinen.
Todo local: numpy de Blender, sin servicios externos.
"""
import bpy, os, sys, math
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "/tmp/iconos"
WHICH = argv[1] if len(argv) > 1 else "all"
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "buildings", "salmar")
SIZE = 256                # tamaño final del ícono
RENDER = 512              # render del edificio (se reduce al componer: bordes suaves)
os.makedirs(OUT, exist_ok=True)

TYPES = ["hut", "house", "stone_house", "latrine", "herbalist", "tide_temple",
         "lumberjack", "miner_hut", "forager", "hunter_hut", "fisher_hut", "well",
         "storehouse", "granary", "farm", "sawmill", "charcoal_kiln", "smokehouse", "kitchen",
         "mill", "bakery", "smelter", "blacksmith", "tannery", "saltworks",
         "barracks", "watchtower", "palisade", "palisade_gate", "dike", "road", "dock"]

# ── Escena ──────────────────────────────────────────────────────────────────

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, rough=0.85):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough
    return m

def box(size, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.scale = size; o.data.materials.append(m); return o

def cyl(r, h, loc, m, rot=(0, 0, 0), verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object; o.data.materials.append(m); return o

def cone(r, h, loc, m, verts=8):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=0.0, depth=h, location=loc)
    o = bpy.context.active_object; o.data.materials.append(m); return o

def build_fallback(t):
    """Los que no tienen .glb: una empalizada, una puerta y un tramo de camino."""
    wood = mat("Madera", (0.22, 0.13, 0.07)); dark = mat("Oscura", (0.11, 0.07, 0.04))
    if t in ("palisade", "palisade_gate"):
        for i in range(9):
            x = (i - 4) * 0.42
            if t == "palisade_gate" and abs(i - 4) <= 1: continue
            h = 2.6 + (i % 3) * 0.12
            cyl(0.2, h, (x, 0, h / 2), wood)
            cone(0.2, 0.45, (x, 0, h + 0.22), wood)
        box((3.8, 0.12, 0.14), (0, -0.22, 1.9), dark)
        box((3.8, 0.12, 0.14), (0, -0.22, 0.7), dark)
        if t == "palisade_gate":
            box((1.15, 0.14, 2.2), (0, -0.05, 1.1), dark)
            for z in (0.5, 1.1, 1.7): box((1.2, 0.18, 0.12), (0, -0.14, z), wood)
            box((1.7, 0.3, 0.3), (0, 0, 2.75), wood)
    elif t == "camp":
        # Campamento del naufragio: carpa de lona remendada, fogata y la caja rescatada
        canvas = mat("Lona", (0.62, 0.55, 0.42)); patch = mat("Remiendo", (0.45, 0.33, 0.20))
        verts = [(-1.3, -1.1, 0), (1.3, -1.1, 0), (1.3, 1.1, 0), (-1.3, 1.1, 0), (-1.3, 0, 1.7), (1.3, 0, 1.7)]
        faces = [(0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5)]
        me = bpy.data.meshes.new("Carpa"); me.from_pydata(verts, [], faces); me.update()
        o = bpy.data.objects.new("Carpa", me); bpy.context.collection.objects.link(o)
        o.data.materials.append(canvas)
        o.modifiers.new("S", "SOLIDIFY").thickness = 0.05
        o.location = (-0.3, 0.4, 0)
        box((0.5, 0.04, 0.45), (-0.6, -0.12, 0.55), patch, rot=(math.radians(33), 0, 0))
        for x in (-1.6, 1.0):
            cyl(0.06, 2.0, (x, 0.4, 1.0), wood, verts=6)
        box((0.8, 0.02, 0.9), (-0.3, -0.69, 0.42), dark)            # la entrada en sombra
        bark = mat("Corteza", (0.30, 0.18, 0.09))
        for k in range(4):
            a = k * math.tau / 4 + 0.4
            cyl(0.08, 0.9, (1.5 + math.cos(a) * 0.1, -1.3 + math.sin(a) * 0.1, 0.15), bark, rot=(math.radians(72), 0, a), verts=6)
        fire = emissive("Fuego", (1.0, 0.50, 0.10), 4.0)
        cone(0.28, 0.75, (1.5, -1.3, 0.5), fire, verts=8)
        box((0.7, 0.5, 0.45), (1.55, 0.6, 0.23), mat("Caja", (0.38, 0.24, 0.12)))
        box((0.74, 0.08, 0.06), (1.55, 0.33, 0.38), dark)
    elif t == "road":
        # Un camino de tierra que dobla: franjas continuas (tierra, huellas, pasto)
        dirt = mat("Tierra", (0.22, 0.14, 0.08)); rut = mat("Huella", (0.12, 0.08, 0.05))
        grass = mat("Pasto", (0.12, 0.19, 0.06)); stone = mat("Piedra", (0.32, 0.30, 0.27))
        def strip(x0, x1, z, m):
            verts, faces = [], []
            n = 24
            for k in range(n + 1):
                y = -2.6 + 5.2 * k / n
                off = math.sin(y * 0.75) * 0.75
                verts += [(off + x0, y, z), (off + x1, y, z)]
                if k: faces.append((2 * k - 2, 2 * k - 1, 2 * k + 1, 2 * k))
            me = bpy.data.meshes.new("Franja"); me.from_pydata(verts, [], faces); me.update()
            o = bpy.data.objects.new("Franja", me); bpy.context.collection.objects.link(o)
            o.data.materials.append(m)
        strip(-1.25, -0.72, 0.06, grass); strip(0.72, 1.25, 0.06, grass)
        strip(-0.75, 0.75, 0.02, dirt)
        strip(-0.42, -0.30, 0.03, rut); strip(0.30, 0.42, 0.03, rut)
        import random; random.seed(3)
        for k in range(14):
            y = random.uniform(-2.4, 2.4)
            cyl(random.uniform(0.06, 0.13), 0.08, (math.sin(y * 0.75) * 0.75 + random.choice((-0.6, 0.6)) + random.uniform(-0.1, 0.1), y, 0.07), stone, verts=6)

def torus(r_major, r_minor, loc, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r_major, minor_radius=r_minor, location=loc, rotation=rot,
        major_segments=28, minor_segments=8)
    o = bpy.context.active_object; o.data.materials.append(m); return o

def piece(name, M):
    """Una pieza de otro ícono (build_resource), llevada con `M`: para armar los de las categorías con lo mismo."""
    before = set(bpy.context.scene.objects)
    build_resource(name)
    new = [o for o in bpy.context.scene.objects if o not in before]
    move_all([o for o in new if o.parent is None], M)

def place_m(x, y, z, s=1.0, ry=0.0, rz=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Diagonal((s, s, s, 1.0))

## Las siete categorías del menú de construir (8-dic; panel 2 de docs/referencias/menu_construir/menu_construir_1.jpg)
MENU_CATS = ["cat_vivienda", "cat_comida", "cat_materiales", "cat_talleres", "cat_almacenes", "cat_aldea", "cat_defensa"]

def build_menu_category(t):
    """Los símbolos de las siete pestañas del menú de construir, armados con piezas de los otros íconos."""
    wood = mat("Madera", (0.36, 0.22, 0.11)); dark = mat("Oscura", (0.13, 0.08, 0.05))
    iron = mat("Hierro", (0.26, 0.27, 0.29), rough=0.45)
    if t == "cat_vivienda":       # la casita de paja: la choza del juego
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "choza.glb"))
        for o in list(bpy.context.scene.objects):
            if o.name.startswith("Andamio"): bpy.data.objects.remove(o, do_unlink=True)
    elif t == "cat_comida":       # la gavilla de trigo y un pescado adelante
        piece("sheaf", place_m(-0.55, 0.3, 0.0, 1.0))
        piece("fish", place_m(0.55, -0.6, 0.1, 0.9, rz=-18))
    elif t == "cat_materiales":   # los troncos apilados con el hacha clavada
        piece("wood", place_m(0.0, 0.2, 0.0, 1.0))
        piece("axe", place_m(0.9, -0.5, 0.3, 0.75, ry=18))
    elif t == "cat_talleres":     # el yunque, el martillo apoyado y un carretel de hilo
        box((1.5, 0.6, 0.38), (0, 0, 1.0), iron)                       # la cara del yunque
        cone(0.3, 0.6, (0.98, 0, 1.0), iron, verts=8).rotation_euler = (0, math.radians(90), 0)   # el cuerno
        box((0.55, 0.45, 0.6), (0, 0, 0.55), iron)                     # la cintura
        box((1.0, 0.7, 0.3), (0, 0, 0.15), iron)                       # el pie
        piece("hammer", place_m(-0.25, -0.45, 0.95, 0.55, ry=-40))
        spool = mat("Carretel", (0.55, 0.38, 0.20)); thread = mat("Hilo", (0.58, 0.18, 0.12))
        cyl(0.28, 0.08, (1.15, -0.55, 0.04), spool, verts=14); cyl(0.28, 0.08, (1.15, -0.55, 0.66), spool, verts=14)
        cyl(0.22, 0.56, (1.15, -0.55, 0.35), thread, verts=14)
    elif t == "cat_almacenes":    # barriles, el cajón y la bolsa (lo de guardar)
        build_category("cat_storage")
    elif t == "cat_aldea":        # la campana y un ramito de hierbas (la curandera)
        piece("bell", place_m(-0.35, 0.1, 0.0, 1.0))
        for m in bpy.data.materials:   # el bronce de la campanita chica sale pálido en el medallón: más oscuro y cálido
            if m.name.startswith("Bronce") and m.use_nodes:
                m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.40, 0.22, 0.06, 1.0)
                m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.7   # sin el brillo del cielo, que la lavaba
        piece("herbs", place_m(0.85, -0.45, 0.0, 0.7))
    elif t == "cat_defensa":      # la empalizada de troncos aguzados y el arco adelante
        for k in range(5):
            x = -1.0 + k * 0.5; h = 1.9 + (0.2 if k % 2 else 0.0)
            cyl(0.22, h, (x, 0.35, h / 2), wood, verts=8)
            cone(0.22, 0.45, (x, 0.35, h + 0.22), mat("Punta", (0.52, 0.36, 0.20)), verts=8)
        box((2.4, 0.12, 0.16), (0, 0.1, 1.2), dark)                    # el travesaño
        piece("bow", place_m(0.1, -1.0, 1.0, 1.2, ry=-55))        # grande y parado en diagonal, adelante de los troncos

def build_category(t):
    """Símbolos de las categorías del menú (no son edificios)."""
    if t in MENU_CATS:
        build_menu_category(t); return
    wood = mat("Madera", (0.30, 0.19, 0.10)); dark = mat("Oscura", (0.13, 0.08, 0.05))
    iron = mat("Hierro", (0.22, 0.22, 0.24), rough=0.45); stone = mat("Piedra", (0.40, 0.38, 0.34))
    if t == "cat_resources":
        cyl(0.75, 0.9, (0, 0, 0.45), wood, verts=14)                      # tocón
        cyl(0.62, 0.05, (0, 0, 0.92), mat("Corte", (0.55, 0.40, 0.24)), verts=14)
        box((0.07, 0.07, 1.5), (0.25, 0.0, 1.55), dark, rot=(0, math.radians(-28), 0))   # mango del hacha
        box((0.42, 0.06, 0.3), (0.06, 0.0, 0.98), iron, rot=(0, math.radians(-28), 0))   # hoja clavada
        box((0.07, 0.07, 1.6), (-1.05, 0.15, 0.75), dark, rot=(0, math.radians(22), 0))  # pico apoyado
        box((0.9, 0.08, 0.1), (-1.32, 0.15, 1.45), iron, rot=(0, math.radians(22), 0))
        for k in range(5):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.22, location=(0.9 + (k % 3) * 0.3, -0.5 + (k // 3) * 0.35, 0.15 + (k // 3) * 0.2))
            bpy.context.active_object.data.materials.append(stone)
    elif t == "cat_storage":
        for i, (x, y) in enumerate([(-0.6, 0.2), (0.15, 0.25)]):
            cyl(0.42, 1.0, (x, y, 0.5), wood, verts=14)                    # barriles
            for z in (0.2, 0.8): torus(0.43, 0.035, (x, y, z), iron)
        box((0.9, 0.9, 0.8), (0.9, -0.3, 0.4), mat("Caja", (0.42, 0.29, 0.16)))   # cajón
        for z in (0.1, 0.7): box((0.94, 0.94, 0.08), (0.9, -0.3, z), dark)
        box((0.7, 0.7, 0.6), (0.85, -0.25, 1.1), mat("Caja2", (0.38, 0.26, 0.14)))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, location=(-0.3, -0.6, 0.35))   # bolsa
        o = bpy.context.active_object; o.scale = (1.0, 0.85, 0.8); o.data.materials.append(mat("Arpillera", (0.55, 0.45, 0.30)))
    elif t == "cat_defense":
        for sgn in (-1, 1):                                                   # lanzas cruzadas
            cyl(0.04, 3.2, (0, 0.15, 1.4), dark, rot=(0, math.radians(sgn * 32), 0), verts=6)
            cone(0.1, 0.4, (sgn * 0.86, 0.15, 2.78), iron, verts=6).rotation_euler = (0, math.radians(sgn * 32), 0)
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.85, depth=0.12, location=(0, -0.1, 1.3), rotation=(math.radians(90), 0, 0))
        sh = bpy.context.active_object; sh.scale = (0.9, 1.15, 1.0)
        sh.data.materials.append(mat("Escudo", (0.13, 0.24, 0.38)))
        box((0.22, 0.16, 1.9), (0, -0.18, 1.3), mat("Franja", (0.80, 0.52, 0.16)))
        torus(0.82, 0.05, (0, -0.16, 1.3), iron, rot=(math.radians(90), 0, 0))
    elif t == "cat_naval":
        cyl(0.09, 2.4, (0, 0, 1.4), iron, verts=8)                           # caña
        torus(0.28, 0.07, (0, 0, 2.75), iron, rot=(math.radians(90), 0, 0))   # arganeo
        box((1.2, 0.14, 0.14), (0, 0, 2.2), dark)                             # cepo de madera
        bpy.ops.mesh.primitive_torus_add(major_radius=0.85, minor_radius=0.09, location=(0, 0, 0.95), rotation=(math.radians(90), 0, 0))
        arc = bpy.context.active_object; arc.data.materials.append(iron)
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
        for v in arc.data.vertices:
            if v.co.y > 0.05: v.select = True                                 # media rueda de abajo = brazos
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.delete(type="VERT"); bpy.ops.object.mode_set(mode="OBJECT")
        for sx in (-1, 1): cone(0.2, 0.4, (sx * 0.85, 0, 1.1), iron, verts=4)  # uñas
        torus(0.5, 0.05, (0.15, -0.05, 2.0), mat("Cuerda", (0.62, 0.52, 0.34)), rot=(math.radians(70), 0, math.radians(20)))

def emissive(name, rgb, strength):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    for key in ("Emission Color", "Emission"):
        if key in b.inputs: b.inputs[key].default_value = (*rgb, 1)
    b.inputs["Emission Strength"].default_value = strength
    return m

def rock(r, loc, m, squash=0.75, seed=0):
    import random
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=loc)
    o = bpy.context.active_object
    for v in o.data.vertices:
        v.co *= random.uniform(0.82, 1.12)
    o.scale = (1.0, random.uniform(0.85, 1.05), squash)
    o.data.materials.append(m); return o

def log(r, length, loc, rot, bark, ring):
    cyl(r, length, loc, bark, rot=rot, verts=12)
    d = Vector((0, 0, length / 2 + 0.005)); d.rotate(__import__("mathutils").Euler(rot))
    for sgn in (1, -1):
        cyl(r * 0.92, 0.02, Vector(loc) + d * sgn, ring, rot=rot, verts=12)

def ingot(color, loc=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(loc[0], loc[1], loc[2] + 0.22))
    o = bpy.context.active_object; o.scale = (1.3, 0.6, 0.44)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.object.mode_set(mode="OBJECT")
    for v in o.data.vertices:            # techo más chico: forma de lingote
        if v.co.z > 0: v.co.x *= 0.78; v.co.y *= 0.7
    o.data.materials.append(mat("Metal", color, rough=0.35)); return o

def bowl(r, loc, m):
    cyl(r, r * 0.55, (loc[0], loc[1], loc[2] + r * 0.27), m, verts=20)
    torus(r, r * 0.08, (loc[0], loc[1], loc[2] + r * 0.55), m)

def sack(loc, m, scale=(1.0, 0.9, 1.15)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.8, location=(loc[0], loc[1], loc[2] + 0.75), segments=16, ring_count=10)
    o = bpy.context.active_object; o.scale = scale; o.data.materials.append(m)
    cyl(0.3, 0.35, (loc[0], loc[1], loc[2] + 1.65), m, verts=10)
    torus(0.3, 0.05, (loc[0], loc[1], loc[2] + 1.55), mat("Cuerda", (0.50, 0.38, 0.20)))
    return o

def cloud(loc, m, k=1.0):
    """Una nube de bolas facetadas, chata abajo."""
    import random; random.seed(3)
    for (dx, dz, r) in [(-0.7, 0.0, 0.55), (0.0, 0.25, 0.75), (0.75, 0.05, 0.55), (0.35, -0.12, 0.5), (-0.3, -0.12, 0.5)]:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r * k, location=(loc[0] + dx * k, loc[1], loc[2] + dz * k))
        o = bpy.context.active_object; o.scale = (1.0, 0.7, 0.85); o.data.materials.append(m)

def weather_icon(w):
    """El clima en un objeto (paso 8.2): sol, lluvia, tormenta, nevada, niebla, helada, vendaval
    y sequía, todos del mismo tamaño para la barra de arriba."""
    sun = mat("Sol", (0.98, 0.72, 0.18)); white = mat("Nube", (0.88, 0.89, 0.92)); grey = mat("NubeGris", (0.50, 0.52, 0.58))
    blue = mat("Gota", (0.30, 0.55, 0.90)); ice = mat("Hielo", (0.70, 0.88, 1.0)); bolt = mat("Rayo", (1.0, 0.86, 0.22))
    if w in ("despejado", "sequia"):
        cyl(0.62, 0.22, (0, 0, 1.3), sun, verts=12, rot=(math.radians(90), 0, 0))
        for k in range(10):
            a = k * math.tau / 10
            bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.16, radius2=0.0, depth=0.42, location=(math.cos(a) * 0.95, 0, 1.3 + math.sin(a) * 0.95),
                rotation=(0, math.pi / 2 - a, 0))
            bpy.context.active_object.data.materials.append(sun)
        if w == "sequia":   # la tierra partida abajo
            crack = mat("Tierra", (0.62, 0.40, 0.20))
            for k in range(4):
                box((0.55, 0.3, 0.12), (-0.85 + k * 0.57, 0, 0.12 + (k % 2) * 0.04), crack, rot=(0, 0, 0.08 * k))
    elif w in ("lluvia", "tormenta"):
        cloud((0, 0, 1.75), grey if w == "tormenta" else white)
        if w == "tormenta":
            for (a, b) in [((0.15, 1.2), (-0.15, 0.75)), ((-0.15, 0.75), (0.2, 0.7)), ((0.2, 0.7), (-0.1, 0.1))]:
                d = Vector((b[0] - a[0], 0, b[1] - a[1]))
                bpy.ops.mesh.primitive_cube_add(size=1, location=((a[0] + b[0]) / 2, -0.1, (a[1] + b[1]) / 2))
                o = bpy.context.active_object; o.scale = (0.14, 0.1, d.length); o.rotation_euler = (0, math.atan2(d.x, d.z), 0)
                o.data.materials.append(bolt)
        else:
            for (x, z) in [(-0.6, 0.9), (0.0, 0.7), (0.6, 0.9), (-0.3, 0.3), (0.3, 0.35)]:
                bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.12, radius2=0.0, depth=0.32, location=(x, 0, z + 0.15))
                bpy.context.active_object.data.materials.append(blue)
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.12, location=(x, 0, z))
                bpy.context.active_object.data.materials.append(blue)
    elif w == "nevada":
        for k in range(3):   # el copo: tres brazos que se cruzan, con sus ramitas
            a = k * math.pi / 3
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.3)); o = bpy.context.active_object
            o.scale = (0.12, 0.08, 2.2); o.rotation_euler = (0, a, 0); o.data.materials.append(ice)
            for sgn in (1, -1):
                for t in (0.55, 0.85):
                    cx, cz = math.sin(a) * t * sgn, math.cos(a) * t * sgn
                    for dv in (0.6, -0.6):
                        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, 0, 1.3 + cz)); b = bpy.context.active_object
                        b.scale = (0.07, 0.06, 0.32); b.rotation_euler = (0, a + dv, 0); b.data.materials.append(ice)
    elif w == "niebla":
        for k in range(4):
            box((2.0 - (k % 2) * 0.5, 0.15, 0.2), ((k % 2) * 0.25, 0, 0.5 + k * 0.45), white)
    elif w == "helada":
        for k in range(6):   # un cristal de hielo: un prisma con puntas
            a = k * math.tau / 6
            bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.2, radius2=0.0, depth=0.9, location=(math.cos(a) * 0.45, 0, 1.2 + math.sin(a) * 0.45),
                rotation=(0, math.pi / 2 - a, 0))
            bpy.context.active_object.data.materials.append(ice)
        cyl(0.42, 0.3, (0, 0, 1.2), ice, verts=6, rot=(math.radians(90), 0, 0))
    elif w == "vendaval":
        for k, (r, z) in enumerate([(0.7, 1.75), (0.95, 1.15), (0.6, 0.55)]):
            bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.08, location=(0.3 - k * 0.2, 0, z), rotation=(math.radians(90), 0, 0))
            o = bpy.context.active_object; o.data.materials.append(white)
            bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
            for v in o.data.vertices:
                if v.co.x > 0.1 or v.co.y < -0.2: v.select = True   # media vuelta: el remolino del viento
            bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.delete(type="VERT"); bpy.ops.object.mode_set(mode="OBJECT")
            box((1.3, 0.08, 0.14), (-0.3 - k * 0.2 + 1.0, 0, z + r - 0.02), white)

FLAME = [(0.0, 0.0), (0.42, 0.06), (0.62, 0.3), (0.6, 0.58), (0.74, 0.9), (0.46, 0.78), (0.36, 1.12),
         (0.16, 0.96), (0.02, 1.5), (-0.16, 1.02), (-0.36, 1.22), (-0.42, 0.86), (-0.66, 0.7), (-0.62, 0.34), (-0.42, 0.06)]

def flame_layer(k, lift, depth, m, x=0.0, z=0.0, thick=0.16):
    """Una capa de la llama: la silueta FLAME (tres lenguas, la del medio más alta) escalada a
    `k`, con espesor, en el plano XZ y adelantada `depth` hacia −Y (hacia la cámara)."""
    pts = [(x + px * k, z + lift + py * k) for px, py in FLAME]
    n = len(pts)
    verts = [(px, -depth - thick / 2, pz) for px, pz in pts] + [(px, -depth + thick / 2, pz) for px, pz in pts]
    faces = [list(range(n))[::-1], [n + i for i in range(n)]]
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new("Llama"); me.from_pydata(verts, [], faces); me.update()
    me.materials.append(m)
    o = bpy.data.objects.new("Llama", me); bpy.context.scene.collection.objects.link(o)
    return o

def flame(x, y, z, k=1.0):
    """La llama del fuego (paso 11a, panel 6 de docs/referencias/fase11/lena_11a.jpg): un emblema
    de tres capas, roja afuera, naranja y amarilla adentro y adelante, con poca emisión para que
    el color no se lave (el cono emisivo de antes salía amarillo pálido; las esferas superpuestas
    dejaban un enrejado de trazos)."""
    out = []
    for col, sc, lift, depth in (((0.86, 0.20, 0.05), 1.0, 0.0, 0.0), ((1.0, 0.50, 0.08), 0.68, 0.06, 0.12), ((1.0, 0.86, 0.32), 0.38, 0.1, 0.24)):
        out.append(flame_layer(k * sc, lift * k, depth, emissive("Llama_%d" % int(sc * 100), col, 0.6), x, z))
    return out

def facing_camera(objs, extra_z=0.0):
    """Gira un grupo armado en el plano XZ para que mire a la cámara de los íconos."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)   # el giro de cada pieza, adentro (si no, el de la primera se pisaba)
    bpy.ops.object.join()
    j = bpy.context.active_object
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
    j.rotation_euler = (math.radians(-22), 0, math.radians(-38) + extra_z)
    return j

LOGISTICS = ["limit_stop", "limit_resume", "barrow", "barrow_full", "ox"]
ROADS = ["road_tool", "road_dirt", "road_gravel", "road_cobble", "road_upgrade"]   ## los caminos (13; panel 4 de docs/referencias/fase13/caminos_2_interfaz.jpg)
LIFE = ["cross", "boat", "couple", "baby"]   ## la vida (11.5; panel 6 de docs/referencias/fase11/vida_8_cronica.jpg)

def build_logistics(t):
    """Los íconos de la logística (paso 10·1, panel 6 de docs/referencias/fase10/logistica_4_interfaz.jpg)."""
    parts = []
    if t == "ox":   # el buey del juego (10·3, tools/blender/salmar_buey.py), de costado y 3/4
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "animals", "buey.glb"))
        for o in list(bpy.context.scene.objects):   # la esfera que el importador crea para dibujar los huesos: si queda, el encuadre la cuenta y el buey sale chico y corrido
            if o.type == "MESH" and o.name.startswith("Icosphere"): bpy.data.objects.remove(o, do_unlink=True)
        for o in bpy.context.scene.objects:
            if o.parent is None:
                o.rotation_mode = "XYZ"   # el glTF viene en cuaternión: si no, girar no hacía nada
                o.rotation_euler = (0.0, 0.0, math.radians(-70))   # la cara hacia la cámara
        return
    if t in ("barrow", "barrow_full"):   # la carretilla del juego (10·2, tools/blender/salmar_carretilla.py): vacía (estacionada) o con troncos (en uso)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "props", "carretilla.glb"))
        for o in list(bpy.context.scene.objects):
            if o.type == "MESH" and o.name.startswith("Carga_") and not (t == "barrow_full" and o.name == "Carga_madera"):
                bpy.data.objects.remove(o, do_unlink=True)
        for o in bpy.context.scene.objects:
            if o.parent is None: o.rotation_euler.z = math.radians(-60)   # de costado, la rueda a la izquierda
        return
    if t == "limit_stop":       # parar: el aro rojo tachado (también va encima del producto en el aviso)
        red = mat("Rojo", (0.80, 0.13, 0.10), rough=0.45); dark = mat("Rojo_Osc", (0.45, 0.06, 0.05), rough=0.5)
        bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.16, major_segments=28, minor_segments=8, location=(0, 0, 0), rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object; o.data.materials.append(red); parts.append(o)
        bpy.ops.mesh.primitive_torus_add(major_radius=1.17, minor_radius=0.05, major_segments=28, minor_segments=6, location=(0, 0.04, 0), rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object; o.data.materials.append(dark); parts.append(o)
        o = box((1.95, 0.22, 0.27), (0, 0, 0), red, rot=(0, math.radians(45), 0)); parts.append(o)   # de arriba a la izquierda hacia abajo a la derecha
    elif t == "limit_resume":   # volver: dos flechas verdes en rueda
        green = mat("Verde", (0.20, 0.58, 0.22), rough=0.45); dark = mat("Verde_Osc", (0.10, 0.32, 0.12), rough=0.5)
        R = 0.92
        for a0, a1 in ((25.0, 155.0), (205.0, 335.0)):
            n = 9
            pts = [(R * math.cos(math.radians(a0 + (a1 - a0) * k / n)), 0.0, R * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]
            for k in range(n):
                parts.append(rod(pts[k], pts[k + 1], 0.15, green, verts=8))
            # la punta: un triángulo con espesor, siguiendo la tangente al final del arco
            ang = math.radians(a1)
            tip = Vector((R * math.cos(ang), 0.0, R * math.sin(ang)))
            tan = Vector((-math.sin(ang), 0.0, math.cos(ang)))
            nor = Vector((math.cos(ang), 0.0, math.sin(ang)))
            ps = [tip + tan * 0.42, tip - nor * 0.36, tip + nor * 0.36]
            vs = [(p.x, 0.17, p.z) for p in ps] + [(p.x, -0.17, p.z) for p in ps]
            fs = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
            me = bpy.data.meshes.new("Punta"); me.from_pydata(vs, [], fs); me.update()
            ob = bpy.data.objects.new("Punta", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(dark)
            parts.append(ob)
    facing_camera(parts)

def build_life(t):
    """Los íconos de la vida (11.5)."""
    parts = []
    if t == "cross":   # la cruz de madera de las tumbas: el aviso de quien murió de viejo, tranquilo
        wood = mat("Madera_Cruz", (0.50, 0.33, 0.17)); dark = mat("Madera_Cruz_Osc", (0.30, 0.19, 0.09))
        parts.append(box((0.34, 0.26, 2.3), (0, 0, 0), wood))
        parts.append(box((1.45, 0.26, 0.32), (0, 0, 0.42), wood))
        parts.append(box((0.4, 0.3, 0.1), (0, 0, 0.42), dark))   # el atado donde se cruzan
        parts.append(box((0.9, 0.5, 0.2), (0, 0, -1.2), mat("Tierra", (0.36, 0.25, 0.14))))   # el montículo
    elif t == "couple":   # la pareja que se junta (11.5·3; panel 1 de vida_6_familias.jpg): un corazón rojo con brillo
        red = mat("Corazon", (0.46, 0.0, 0.02), rough=0.55); shine = mat("Corazon_Brillo", (1.0, 0.55, 0.55), rough=0.3)
        n = 40
        pts = []
        for k in range(n):   # la curva del corazón, en el plano XZ
            a = k * 2 * math.pi / n
            x = 16 * math.sin(a) ** 3
            z = 13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)
            pts.append((x / 16.0, z / 16.0))
        vs = [(x, 0.18, z) for x, z in pts] + [(x, -0.18, z) for x, z in pts]
        fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)]
        me = bpy.data.meshes.new("Corazon"); me.from_pydata(vs, [], fs); me.update()
        ob = bpy.data.objects.new("Corazon", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(red)
        bev = ob.modifiers.new("Borde", "BEVEL"); bev.width = 0.08; bev.segments = 2
        bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier="Borde")
        parts.append(ob)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.13, location=(-0.42, -0.2, 0.42))
        o = bpy.context.active_object; o.scale = (1.0, 0.4, 0.7); o.data.materials.append(shine); parts.append(o)   # el brillo
    elif t == "baby":   # el bebé que nace (11.5·3; panel 2 de vida_6_familias.jpg): envuelto en su manta, la cara asomando
        cloth = mat("Manta", (0.93, 0.90, 0.82), rough=0.8); fold = mat("Manta_Pliegue", (0.78, 0.74, 0.66)); skin = mat("Piel_Bebe", (0.94, 0.74, 0.58))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=0.62, location=(0, 0, -0.15))
        o = bpy.context.active_object; o.scale = (0.85, 0.75, 1.35); o.data.materials.append(cloth); parts.append(o)   # el cuerpo envuelto
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=0.45, location=(0, 0.02, 0.78))
        o = bpy.context.active_object; o.data.materials.append(fold); parts.append(o)   # la capucha
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.37, location=(0, -0.22, 0.72))
        o = bpy.context.active_object; o.scale = (1.0, 0.7, 0.95); o.data.materials.append(skin); parts.append(o)   # la cara
        for sx in (-1, 1):   # los ojitos cerrados y las mejillas
            parts.append(box((0.12, 0.04, 0.03), (sx * 0.14, -0.48, 0.8), mat("Ojo_Bebe", (0.25, 0.15, 0.1))))
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=5, radius=0.08, location=(sx * 0.2, -0.46, 0.64))
            o = bpy.context.active_object; o.scale = (1.0, 0.4, 0.7); o.data.materials.append(mat("Mejilla", (0.95, 0.55, 0.5))); parts.append(o)
        for k in range(3):   # las vueltas de la manta
            parts.append(box((1.0, 0.85, 0.06), (0, 0, -0.6 + k * 0.32), fold, rot=(0, math.radians(18 - k * 18), 0)))
    elif t == "boat":   # el bote de remos de los que llegan por mar (11.5·2): el casco, el banco, dos remos y el agua
        wood = mat("Casco", (0.52, 0.32, 0.15)); dark = mat("Casco_Osc", (0.30, 0.18, 0.08))
        # el casco: secciones en U a lo largo (x, media manga, puntal, borda), unidas en caras
        st = [(-1.30, 0.04, 0.22, 0.66), (-0.95, 0.40, 0.46, 0.50), (0.0, 0.52, 0.56, 0.42), (0.95, 0.38, 0.46, 0.50), (1.40, 0.03, 0.20, 0.74)]
        vs = []
        for x, w, d, z in st:
            vs += [(x, -w, z), (x, -w * 0.62, z - d * 0.8), (x, 0.0, z - d), (x, w * 0.62, z - d * 0.8), (x, w, z)]
        fs = []
        for i in range(len(st) - 1):
            for k in range(4):
                a = i * 5 + k; b = (i + 1) * 5 + k
                fs.append((a, b, b + 1, a + 1))
        fs.append((0, 1, 2, 3, 4)); n = (len(st) - 1) * 5; fs.append((n + 4, n + 3, n + 2, n + 1, n))
        me = bpy.data.meshes.new("Casco"); me.from_pydata(vs, [], fs); me.update()
        ob = bpy.data.objects.new("Casco", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(wood)
        sol = ob.modifiers.new("Grosor", "SOLIDIFY"); sol.thickness = 0.06
        bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier="Grosor")
        parts.append(ob)
        parts.append(box((0.22, 0.96, 0.07), (0.15, 0, 0.30), dark))   # el banco
        for sgn in (-1, 1):   # los remos, apoyados en la borda y abiertos hacia afuera
            parts.append(rod((0.55, sgn * 0.20, 0.55), (-0.35, sgn * 1.25, -0.05), 0.05, dark, verts=6))
            parts.append(box((0.42, 0.06, 0.16), (-0.48, sgn * 1.42, -0.12), dark, rot=(0, 0, sgn * math.radians(55))))
        j = facing_camera(parts)
        # Acostado y apenas en diagonal, inclinado hacia la cámara (de frente-izquierda, 28° arriba) sobre
        # el eje horizontal que ella ve de costado: se ve adentro, el banco y los dos remos
        side = Vector((math.cos(math.radians(-38)), math.sin(math.radians(-38)), 0.0))
        j.rotation_mode = "QUATERNION"
        j.rotation_quaternion = (Matrix.Rotation(math.radians(30), 4, side) @ Matrix.Rotation(math.radians(-14), 4, "Z")).to_quaternion()
        return
    facing_camera(parts)

def build_roads(t):
    """Los íconos de los caminos (13): la herramienta de trazar y un tramo de cada nivel."""
    import random
    parts = []
    dirt = mat("Camino_Tierra", (0.30, 0.19, 0.10)); rut = mat("Camino_Huella", (0.17, 0.11, 0.06))
    grass = mat("Camino_Pasto", (0.14, 0.24, 0.07)); wood = mat("Camino_Madera", (0.48, 0.32, 0.17))
    if t == "road_tool":   # la pala inclinada con la hoja apoyada en la tierra, dos estacas y la soga
        parts.append(box((2.4, 1.3, 0.16), (0, 0, -1.0), dirt))
        parts.append(box((2.4, 0.22, 0.17), (0, -0.45, -0.99), rut)); parts.append(box((2.4, 0.22, 0.17), (0, 0.45, -0.99), rut))
        iron = mat("Camino_Hierro", (0.24, 0.25, 0.28), rough=0.45)
        tilt = math.radians(-24)
        d = Vector((math.sin(tilt), 0.0, math.cos(tilt)))            # hacia arriba, a lo largo del mango
        blade = Vector((0.6, -0.1, -0.55))
        top_blade = blade + d * 0.31
        handle = top_blade + d * 1.0
        grip = top_blade + d * 2.0
        parts.append(box((0.5, 0.08, 0.62), tuple(blade), iron, rot=(0, tilt, 0)))       # la hoja
        parts.append(box((0.12, 0.12, 2.0), tuple(handle), wood, rot=(0, tilt, 0)))      # el mango
        parts.append(box((0.5, 0.13, 0.12), tuple(grip), wood, rot=(0, tilt, 0)))        # el travesaño, arriba del mango
        for x in (-1.0, 1.0):
            parts.append(box((0.13, 0.13, 1.1), (x, 0.42, -0.45), wood))                    # las estacas
        parts.append(box((2.0, 0.035, 0.035), (0, 0.42, -0.05), mat("Camino_Soga", (0.80, 0.66, 0.40))))  # la soga
        facing_camera(parts)
        return
    if t == "road_upgrade":   # mejorar (13c): la pila de adoquines y la flecha dorada para arriba (el ícono UPGRADE de la referencia)
        cob = mat("Camino_Adoquin", (0.38, 0.39, 0.41)); cob2 = mat("Camino_Adoquin_Claro", (0.52, 0.53, 0.55))
        k = 0
        for row, (n, z, w) in enumerate([(4, -0.95, 0.5), (3, -0.62, 0.5), (2, -0.30, 0.5)]):
            for c in range(n):
                x = (c - (n - 1) * 0.5) * w
                parts.append(rock(0.27, (x, 0.0, z), cob if (row + c) % 2 else cob2, squash=0.62, seed=60 + k))
                k += 1
        gold = mat("Flecha_Oro", (0.92, 0.62, 0.12), rough=0.35)
        parts.append(box((0.34, 0.3, 0.75), (0, 0, 0.42), gold))   # el asta
        ps = [Vector((0.0, 0.0, 1.42)), Vector((-0.62, 0.0, 0.76)), Vector((0.62, 0.0, 0.76))]   # la punta: un triángulo con espesor
        vs = [(p.x, 0.15, p.z) for p in ps] + [(p.x, -0.15, p.z) for p in ps]
        me = bpy.data.meshes.new("Punta_Mejora")
        me.from_pydata(vs, [], [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)])
        me.update()
        tip = bpy.data.objects.new("Punta_Mejora", me)
        bpy.context.collection.objects.link(tip)
        tip.data.materials.append(gold)
        parts.append(tip)
        facing_camera(parts)
        return
    else:   # un tramo de camino de 3/4, con el pasto a los costados
        for sy in (-1, 1): parts.append(box((2.5, 0.42, 0.22), (0, sy * 1.1, -0.04), grass))
        if t == "road_dirt":
            parts.append(box((2.5, 1.8, 0.2), (0, 0, -0.05), dirt))
            for sy in (-1, 1): parts.append(box((2.5, 0.2, 0.21), (0, sy * 0.45, -0.045), rut))
        elif t == "road_gravel":
            parts.append(box((2.5, 1.8, 0.24), (0, 0, -0.03), mat("Camino_Grava", (0.55, 0.50, 0.42))))
            random.seed(5)
            peb = mat("Camino_Piedrita", (0.40, 0.37, 0.33)); light = mat("Camino_Piedrita_Clara", (0.72, 0.68, 0.60))
            for k in range(34):
                parts.append(rock(random.uniform(0.05, 0.1), (random.uniform(-1.15, 1.15), random.uniform(-0.78, 0.78), 0.1), peb if k % 2 else light, squash=0.5, seed=k))
            for sy in (-1, 1):
                for k in range(6): parts.append(rock(0.15, (-1.05 + k * 0.42, sy * 0.88, 0.08), peb, squash=0.6, seed=40 + k))
        else:   # road_cobble: las piedras redondas en hileras y el cordón oscuro a cada lado
            parts.append(box((2.5, 1.8, 0.2), (0, 0, -0.06), mat("Camino_Junta", (0.16, 0.16, 0.17))))
            cob = mat("Camino_Adoquin", (0.38, 0.39, 0.41)); cob2 = mat("Camino_Adoquin_Claro", (0.50, 0.51, 0.53))
            for row in range(5):
                for col in range(7):
                    x = -1.05 + col * 0.35 + (0.17 if row % 2 else 0.0)
                    if x > 1.15: continue
                    parts.append(rock(0.16, (x, -0.64 + row * 0.32, 0.08), cob if (row + col) % 3 else cob2, squash=0.45, seed=row * 7 + col))
            for sy in (-1, 1): parts.append(box((2.5, 0.2, 0.3), (0, sy * 0.95, 0.0), mat("Camino_Cordon", (0.22, 0.22, 0.24))))
    # Un tramo acostado: inclinado hacia la cámara sobre el eje que ella ve de costado (como el bote),
    # así se ve la cara de arriba y no el canto
    j = facing_camera(parts)
    side = Vector((math.cos(math.radians(-38)), math.sin(math.radians(-38)), 0.0))
    j.rotation_mode = "QUATERNION"
    j.rotation_quaternion = (Matrix.Rotation(math.radians(34), 4, side) @ Matrix.Rotation(math.radians(-30), 4, "Z")).to_quaternion()

def build_resource(t):
    """Objetos de los recursos (íconos chicos, sin medallón)."""
    if t in ROADS:
        build_roads(t); return
    if t in FARMING:
        build_farming(t); return
    if t in LOGISTICS:
        build_logistics(t); return
    if t in LIFE:
        build_life(t); return
    if t in CRAFTS:
        build_crafts(t); return
    import random; random.seed(7)
    bark = mat("Corteza", (0.24, 0.14, 0.07)); ring = mat("Anillos", (0.62, 0.45, 0.25))
    stone = mat("Piedra", (0.46, 0.44, 0.40)); dark = mat("Oscura", (0.13, 0.08, 0.05))
    wood = mat("Madera", (0.48, 0.32, 0.17))
    if t == "wood":
        for i, (x, z) in enumerate([(-0.45, 0.32), (0.45, 0.32), (0.0, 0.95)]):
            log(0.34, 2.0, (x, 0, z), (math.radians(90), 0, math.radians(-12)), bark, ring)
    elif t == "axe":       # el hacha de Cosechar (paso 9.2): mango en diagonal, hoja de hierro
        handle = mat("Mango", (0.50, 0.33, 0.17)); iron = mat("Hierro", (0.42, 0.43, 0.46), rough=0.45)
        edge = mat("Filo", (0.70, 0.71, 0.73), rough=0.35)
        box((0.16, 0.16, 2.5), (0, 0, 1.25), handle)                    # el mango, parado
        box((0.62, 0.14, 0.42), (0.36, 0, 2.15), iron)                  # la hoja, de costado
        box((0.14, 0.15, 0.68), (0.70, 0, 2.15), edge)                  # el filo, más ancho
    elif t == "hammer":    # el mazo de Construir
        handle = mat("Mango", (0.50, 0.33, 0.17)); head = mat("Cabeza", (0.36, 0.24, 0.13))
        box((0.15, 0.15, 2.2), (0, 0, 1.1), handle, rot=(0, math.radians(-35), 0))
        box((0.55, 0.55, 1.0), (-0.62, 0, 2.0), head, rot=(0, math.radians(55), 0))
    elif t == "demolish":  # demoler (8-dic; panel 6 de docs/referencias/demoler/demoler_1.jpg): maza y barreta cruzadas sobre una viga rota
        beam = mat("Viga", (0.40, 0.25, 0.12)); split = mat("Astilla", (0.66, 0.47, 0.25))
        handle = mat("Mango", (0.50, 0.33, 0.17)); steel = mat("Acero", (0.55, 0.57, 0.60), rough=0.4)
        iron = mat("Hierro", (0.30, 0.31, 0.34), rough=0.5); grip = mat("Puno", (0.66, 0.13, 0.08))
        for sx, tilt in ((-1, 16), (1, -16)):   # la viga partida, atrás: dos mitades que se abren en V, con astillas
            box((1.45, 0.34, 0.36), (sx * 0.86, 0.55, 1.02), beam, rot=(0, math.radians(tilt), 0))
            for k, (dz, ang) in enumerate([(0.12, 35), (-0.1, -30), (0.0, 60)]):
                box((0.36, 0.12, 0.07), (sx * 0.12, 0.5, 1.02 + dz), split, rot=(0, math.radians(sx * ang), 0))
        rod((0.98, -0.1, 0.12), (-0.62, -0.1, 2.02), 0.085, handle, verts=8)   # la maza: mango en diagonal
        hd = Vector((-1.6, 0, 1.9)).normalized()
        ang = math.degrees(math.atan2(hd.x, hd.z)) + 90.0
        box((0.5, 0.5, 1.05), (-0.70, -0.12, 2.12), steel, rot=(0, math.radians(ang), 0))
        rod((-0.98, -0.28, 0.12), (0.80, -0.28, 2.12), 0.07, iron, verts=8)    # la barreta, cruzada
        rod((-0.98, -0.28, 0.12), (-0.48, -0.28, 0.72), 0.1, grip, verts=8)    # su puño rojo
        rod((0.80, -0.28, 2.12), (0.92, -0.28, 2.42), 0.07, iron, verts=8)     # y la uña curvada arriba
        rod((0.92, -0.28, 2.42), (0.74, -0.28, 2.6), 0.07, iron, verts=8)
        rod((0.74, -0.28, 2.6), (0.54, -0.28, 2.5), 0.06, iron, verts=8, r2=0.025)
    elif t == "padlock":   # el candado de lo que no se puede construir (8-dic, panel 4 de docs/referencias/menu_construir/menu_construir_1.jpg)
        brass = mat("Laton", (0.62, 0.44, 0.16), rough=0.4); dark = mat("Ojo", (0.12, 0.08, 0.04)); steel = mat("Arco", (0.42, 0.43, 0.46), rough=0.4)
        box((1.5, 0.55, 1.25), (0, 0, 0.62), brass)                        # el cuerpo
        torus(0.5, 0.11, (0, 0, 1.3), steel, rot=(math.radians(90), 0, 0))   # el arco de arriba
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.14, depth=0.2, location=(0, -0.28, 0.78), rotation=(math.radians(90), 0, 0))
        bpy.context.active_object.data.materials.append(dark)              # la cerradura
        box((0.09, 0.2, 0.34), (0, -0.28, 0.55), dark)
    elif t == "ledger":    # el libro de cuentas (8-dic, panel 6 de docs/referencias/cuentas/cuentas_1.jpg): abierto, con la pluma
        leather = mat("Cuero", (0.36, 0.12, 0.06)); page = mat("Hoja", (0.93, 0.87, 0.72)); ink = mat("Tinta", (0.25, 0.18, 0.12))
        quill = mat("Pluma", (0.92, 0.90, 0.85)); ribbon = mat("Cinta", (0.62, 0.14, 0.10))
        for sx in (-1, 1):   # las dos tapas abiertas en V suave y las hojas encima
            box((1.15, 1.5, 0.08), (sx * 0.6, 0, 0.12), leather, rot=(0, math.radians(sx * -8), 0))
            box((1.05, 1.38, 0.12), (sx * 0.56, 0, 0.22), page, rot=(0, math.radians(sx * -8), 0))
            for k in range(4):   # renglones de tinta
                box((0.7, 0.04, 0.01), (sx * 0.56, 0.45 - k * 0.28, 0.29 + (0.0 if sx > 0 else 0.0)), ink, rot=(0, math.radians(sx * -8), 0))
        box((0.12, 1.5, 0.16), (0, 0, 0.12), leather)                   # el lomo
        box((0.1, 0.5, 0.02), (0.05, -0.85, 0.2), ribbon, rot=(0, 0, math.radians(8)))   # el señalador que cuelga
        rod((0.3, -0.3, 0.32), (0.95, 0.35, 0.9), 0.06, quill, verts=6, r2=0.02)           # la pluma, apoyada sobre la hoja
        for k in range(4):
            box((0.26, 0.04, 0.1), (0.5 + k * 0.14, -0.1 + k * 0.14, 0.5 + k * 0.13), quill, rot=(0, 0, math.radians(45)))
    elif t == "cane":      # el bastón de la vejez (las causas de muerte del libro de cuentas)
        wood = mat("Baston", (0.45, 0.28, 0.13))
        rod((0.0, 0, 0.0), (0.0, 0, 2.2), 0.1, wood, verts=8)
        rod((0.0, 0, 2.2), (0.25, 0, 2.55), 0.1, wood, verts=8)
        rod((0.25, 0, 2.55), (0.6, 0, 2.55), 0.1, wood, verts=8)
        rod((0.6, 0, 2.55), (0.78, 0, 2.3), 0.1, wood, verts=8)
    elif t == "pine":      # un pino chico: el medallón de los árboles marcados
        green = mat("Pino", (0.10, 0.30, 0.12)); trunk = mat("Tronco", (0.42, 0.26, 0.13))
        cyl(0.16, 0.6, (0, 0, 0.3), trunk)
        for i, (r, z) in enumerate([(1.0, 0.95), (0.78, 1.6), (0.52, 2.2)]):
            cone(r, 1.0, (0, 0, z), green, verts=7)
    elif t == "basket":    # la canasta de la recolectora (paso 9.3): mimbre con bayas
        wick = mat("Mimbre", (0.50, 0.34, 0.16)); rim = mat("Borde", (0.34, 0.22, 0.10))
        berry = mat("Baya", (0.62, 0.06, 0.07)); leaf = mat("Hoja", (0.16, 0.36, 0.12))
        cyl(0.95, 0.9, (0, 0, 0.45), wick, verts=16)
        torus(0.95, 0.09, (0, 0, 0.9), rim)
        for k in range(5):   # el tejido: bandas un poco más oscuras
            torus(0.97, 0.035, (0, 0, 0.16 + k * 0.16), rim)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.72, minor_radius=0.07, location=(0, 0, 0.95), rotation=(math.radians(90), 0, 0))
        bpy.context.active_object.data.materials.append(rim)   # el asa
        for k in range(16):
            a = k * 2.4; rr = 0.15 + 0.6 * ((k * 37) % 10) / 10
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.2, location=(math.cos(a) * rr, math.sin(a) * rr, 0.98 + 0.08 * (k % 3)))
            bpy.context.active_object.data.materials.append(berry)
        for k in range(3):
            box((0.35, 0.12, 0.05), (-0.4 + k * 0.4, 0.3 - k * 0.25, 1.12), leaf, rot=(0.3, 0, k * 1.3))
    elif t == "firewood":  # el atado de leña (paso 11a, panel 6 de la referencia): las mismas cuñas partidas del juego, en pirámide, con dos sogas
        import random as _random
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import salmar_lena
        cols = {"Corteza": (0.30, 0.17, 0.08), "Corteza_Osc": (0.22, 0.12, 0.06), "Lena_Cara": (0.66, 0.44, 0.22), "Lena_Corte": (0.88, 0.68, 0.42)}
        made = {}
        def M(n):
            if n not in made: made[n] = mat(n, cols[n])
            return made[n]
        rnd = _random.Random(5)
        rope = mat("Cuerda", (0.46, 0.34, 0.17))
        for (y, z) in [(-0.56, 0.33), (0.0, 0.33), (0.56, 0.33), (-0.28, 0.85), (0.28, 0.85), (0.0, 1.37)]:
            ang = rnd.uniform(1.4, 1.7)
            salmar_lena.wedge(M, (0.0, y, z), math.pi / 2, 1.5, 0.38, math.pi / 2 - ang / 2 + rnd.uniform(-0.4, 0.4), rnd, ang=ang)
        for xx in (-0.38, 0.38):
            torus(0.8, 0.07, (xx, 0, 0.8), rope, rot=(0, math.radians(90), 0))
    elif t == "fire":      # el fuego del hogar (paso 11a): dos leños cruzados y la llama encima
        bark = mat("Corteza", (0.30, 0.17, 0.08)); ring = mat("Anillos", (0.80, 0.58, 0.32))
        log(0.2, 1.7, (0, 0, 0.2), (math.radians(90), 0, math.radians(-40)), bark, ring)
        log(0.2, 1.7, (0, 0, 0.34), (math.radians(90), 0, math.radians(40)), bark, ring)
        facing_camera(flame(0, 0, 0.3, 1.15))
    elif t == "rod":       # la caña de pescar (paso 11b, la referencia): curvada, con el carrete, la línea y el anzuelo
        wood = mat("Cana", (0.45, 0.28, 0.13)); grip = mat("Puno", (0.24, 0.14, 0.07)); metal = mat("Metal", (0.55, 0.56, 0.58), rough=0.35)
        line_m = mat("Linea", (0.92, 0.88, 0.78))
        pts = [(-1.0, 0, 0.05), (-0.4, 0, 0.55), (0.25, 0, 1.0), (0.85, 0, 1.25), (1.35, 0, 1.3)]   # curvada hacia la punta
        parts = []
        for k in range(len(pts) - 1):
            a, b = Vector(pts[k]), Vector(pts[k + 1])
            d = b - a
            bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.07 - 0.012 * k, depth=d.length, location=(a + b) / 2)
            o = bpy.context.active_object; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(wood if k else grip); parts.append(o)
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.17, depth=0.1, location=(-0.55, -0.12, 0.32), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.active_object; o.data.materials.append(metal); parts.append(o)   # el carrete
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.012, depth=1.25, location=(1.36, 0, 0.68))
        o = bpy.context.active_object; o.data.materials.append(line_m); parts.append(o)   # la línea que cae
        bpy.ops.mesh.primitive_torus_add(major_radius=0.09, minor_radius=0.018, location=(1.42, 0, 0.02), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.active_object; o.data.materials.append(metal); parts.append(o)   # el anzuelo
        facing_camera(parts)
    elif t == "cold":      # la casa sin leña (paso 11a): un copo grueso, celeste, con sus ramitas
        ice = mat("Hielo", (0.60, 0.80, 0.96), rough=0.35); core = mat("Hielo_Claro", (0.86, 0.94, 1.0), rough=0.3)
        parts = []
        for k in range(6):
            a = k * math.pi / 3
            ca, sa = math.cos(a), math.sin(a)
            parts.append(box((0.24, 0.16, 1.9), (ca * 0.95, 0, sa * 0.95), ice, rot=(0, math.pi / 2 - a, 0)))
            for d, ln in ((0.85, 0.6), (1.35, 0.42)):   # las ramitas, en V hacia afuera
                for sg in (-1, 1):
                    b = a + sg * math.radians(48)
                    cx, cz = ca * d + math.cos(b) * ln / 2, sa * d + math.sin(b) * ln / 2
                    parts.append(box((0.17, 0.15, ln), (cx, 0, cz), ice, rot=(0, math.pi / 2 - b, 0)))
            parts.append(box((0.2, 0.17, 0.2), (ca * 1.9, 0, sa * 1.9), core, rot=(0, math.pi / 4 - a, 0)))   # la punta, un rombo
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.42, depth=0.2, location=(0, 0, 0), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.active_object; o.data.materials.append(core); parts.append(o)
        facing_camera(parts)
    elif t == "sack":      # la bolsa del peón (paso 9.3): arpillera llena, la boca fruncida y atada
        cloth = mat("Arpillera", (0.55, 0.40, 0.22)); rope = mat("Cuerda", (0.30, 0.20, 0.09))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.85, location=(0, 0, 0.78), segments=14, ring_count=9)
        o = bpy.context.active_object; o.scale = (1.0, 0.92, 0.95); o.data.materials.append(cloth)
        for v in o.data.vertices:   # el fondo, apoyado y chato
            if v.co.z < -0.55: v.co.z = -0.55
        cone(0.2, 0.42, (0, 0, 1.62), cloth, verts=10)                    # el cuello
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.18, radius2=0.42, depth=0.32, location=(0, 0, 1.95))
        bpy.context.active_object.data.materials.append(cloth)            # la boca, fruncida y abierta
        torus(0.22, 0.07, (0, 0, 1.68), rope)                             # el atado
        box((0.08, 0.05, 0.45), (0.22, -0.1, 1.45), rope, rot=(0.2, 0.4, 0))   # la punta de la cuerda
    elif t.startswith("w_"):   # los íconos del clima (paso 8.2): la barra de arriba
        weather_icon(t[2:])
    elif t == "stone":
        for i, (x, y, z, r) in enumerate([(-0.5, 0, 0.35, 0.55), (0.45, 0.1, 0.32, 0.5), (0.0, -0.1, 0.85, 0.48), (0.1, 0.5, 0.3, 0.4)]):
            rock(r, (x, y, z), stone, squash=0.8, seed=i + 1)
    elif t == "charcoal":   # el carbón (7-dic, panel 6 de docs/referencias/carbonera/carbonera_1.jpg): la bolsa de arpillera abierta con los terrones negros
        coal = mat("Carbon", (0.045, 0.045, 0.05), rough=0.45); sheen = mat("Carbon_Brillo", (0.16, 0.17, 0.19), rough=0.35)
        burlap = mat("Arpillera", (0.62, 0.48, 0.30)); burlap_d = mat("Arpillera_Osc", (0.46, 0.34, 0.20)); twine = mat("Hilo", (0.55, 0.40, 0.22))
        burlap = mat("Arpillera", (0.50, 0.38, 0.24)); burlap_d = mat("Arpillera_Osc", (0.36, 0.26, 0.15))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.85, location=(0, 0, 0.66), segments=10, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.05, 0.95, 0.9); o.data.materials.append(burlap)
        paint(o, burlap_d, lambda ce, n: n.z < -0.2 or abs(n.x) > 0.8)
        for k in range(8):                                              # la boca: el borde doblado para afuera, en pliegues
            a = k * math.tau / 8.0
            box((0.5, 0.12, 0.34), (0.72 * math.cos(a), 0.72 * math.sin(a), 1.28), burlap if k % 2 else burlap_d, rot=(0.55, 0, a + math.pi / 2))
        torus(0.66, 0.05, (0, 0, 1.12), twine)                          # el hilo que la cerraba
        random.seed(5)
        for i in range(11):                                             # los terrones, de a montón arriba
            a = i * 2.4; rr = 0.18 + 0.42 * ((i * 7) % 5) / 5.0
            rock(0.2 + 0.05 * (i % 3), (rr * math.cos(a), rr * math.sin(a), 1.32 + 0.12 * (i % 4)), coal if i % 4 else sheen, squash=0.85, seed=i + 3)
    elif t == "eggs":   # los huevos (7-dic, panel 6 de docs/referencias/animales/gallinero_1.jpg): tres huevos en un nido de paja
        straw = mat("Paja", (0.86, 0.68, 0.32)); straw_d = mat("Paja_Osc", (0.66, 0.48, 0.20))
        shells = [mat("Huevo_Marron", (0.78, 0.52, 0.34), rough=0.5), mat("Huevo_Crema", (0.93, 0.84, 0.70), rough=0.5), mat("Huevo_Rojizo", (0.72, 0.44, 0.28), rough=0.5)]
        random.seed(8)
        for k in range(26):                                             # el nido: briznas en ronda
            a = k * math.tau / 26.0 + random.uniform(-0.1, 0.1)
            box((0.9, 0.07, 0.06), (0.9 * math.cos(a), 0.9 * math.sin(a), 0.2 + random.uniform(-0.05, 0.12)), straw if k % 3 else straw_d, rot=(random.uniform(-0.2, 0.2), random.uniform(-0.3, 0.3), a + math.pi / 2 + random.uniform(-0.4, 0.4)))
        cyl(0.85, 0.12, (0, 0, 0.1), straw_d, verts=12)
        for (x, y, k) in ((-0.38, 0.1, 0), (0.36, 0.14, 1), (0.0, -0.32, 2)):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.42, location=(x, y, 0.62), segments=14, ring_count=10)
            o = bpy.context.active_object; o.scale = (0.82, 0.82, 1.08); o.rotation_euler = (0.25 if k == 2 else 0.0, 0.2 * (k - 1), 0.0); o.data.materials.append(shells[k])
    elif t == "milk":   # la leche (7-dic, panel 6 de docs/referencias/animales/cabras_1.jpg): el balde de duelas con la leche
        wood_l = mat("Duela", (0.62, 0.42, 0.22)); wood_d = mat("Duela_Osc", (0.44, 0.28, 0.14)); hoop = mat("Aro", (0.24, 0.24, 0.26), rough=0.5)
        n = 12
        cyl(0.8, 1.1, (0, 0, 0.55), wood_l, verts=n)                    # el cuerpo
        for k in range(n):                                              # las juntas de las duelas
            a = (k + 0.5) * math.tau / n
            box((0.04, 0.04, 1.08), (0.79 * math.cos(a), 0.79 * math.sin(a), 0.55), wood_d, rot=(0, 0, a))
        for z in (0.25, 0.95): torus(0.86, 0.05, (0, 0, z), hoop)
        cyl(0.78, 0.04, (0, 0, 1.08), mat("Leche", (0.97, 0.96, 0.92), rough=0.25), verts=16)
        for sg in (-1, 1): box((0.1, 0.16, 0.5), (sg * 0.92, 0, 1.3), wood_d)   # las orejas del asa
        box((1.95, 0.08, 0.08), (0, 0, 1.56), wood_d)
    elif t == "iron_ore":   # el mineral de hierro (7-dic, panel Icons de docs/referencias/hierro/mina_1.jpg): tres terrones herrumbrados con gris y un brillo de metal
        rust = mat("Herrumbre", (0.22, 0.055, 0.025), rough=0.55); rust_l = mat("Herrumbre_Clara", (0.32, 0.09, 0.04), rough=0.5)
        dark = mat("Mena_Osc", (0.10, 0.09, 0.09), rough=0.4); glint = mat("Brillo", (0.45, 0.45, 0.48), rough=0.25)
        for i, (x, y, z, r) in enumerate([(-0.55, 0.25, 0.42, 0.5), (0.5, 0.3, 0.4, 0.46), (0.0, -0.4, 0.45, 0.48)]):
            o = rock(r, (x, y, z), rust if i != 1 else rust_l, squash=0.85, seed=i + 31)
            paint(o, dark, lambda ce, n, k=i: (ce.x * 3.1 + ce.y * 1.7 + k) % 1.0 < 0.35)
            paint(o, glint, lambda ce, n, k=i: n.z > 0.75 and (ce.x * 5.0 + k) % 1.0 < 0.25)
        rock(0.14, (0.85, -0.55, 0.12), rust, squash=0.8, seed=41)   # una miguita suelta
    elif t == "gold_ore":
        rock(0.8, (0, 0, 0.5), mat("MenaG", (0.32, 0.29, 0.25)), squash=0.8, seed=5)
        for i in range(7):
            rock(0.12, (random.uniform(-0.5, 0.5), -0.58, random.uniform(0.3, 0.8)), mat("Pepita", (0.95, 0.70, 0.18), rough=0.3), seed=i + 19)
    elif t == "bow":   # el arco (7-dic, panel Icons de docs/referencias/defensa/arqueria_1.jpg): el arco largo tensado, de madera clara con el agarre oscuro, acostado de frente a la cámara
        wood = mat("Arco", (0.78, 0.60, 0.22), rough=0.5); grip = mat("Agarre", (0.16, 0.09, 0.05)); cord = mat("Cuerda", (0.92, 0.89, 0.80))
        n = 14; R = 1.7; prev = None
        for k in range(n + 1):   # la duela: un arco de círculo acostado en el plano XY
            a = math.radians(-60 + 120 * k / n)
            p_ = Vector((math.sin(a) * R, math.cos(a) * R * 1.0, 0.12))
            if prev is not None:
                mid = (p_ + prev) / 2; d = p_ - prev
                box((d.length + 0.04, 0.14, 0.12), (mid.x, mid.y, mid.z), wood, rot=(0, 0, math.atan2(d.y, d.x)))
            prev = p_
        box((0.16, 0.42, 0.16), (0, R * 1.0, 0.12), grip)
        tip_x = math.sin(math.radians(60)) * R; tip_y = math.cos(math.radians(60)) * R * 1.0
        box((2 * tip_x, 0.03, 0.03), (0, tip_y, 0.12), cord)
        move_all([o for o in bpy.context.scene.objects if o.type == "MESH"], Matrix.Rotation(math.radians(-35), 4, Vector((0, 0, 1))))
    elif t == "arrows":   # las flechas (7-dic, panel Icons): un haz atado, plumas grises y puntas oscuras
        shaft = mat("Asta", (0.52, 0.32, 0.14)); tipm = mat("Punta", (0.18, 0.18, 0.20), rough=0.4)
        feather = mat("Pluma", (0.86, 0.86, 0.88)); feather_d = mat("Pluma_Osc", (0.55, 0.56, 0.6)); twine = mat("Hilo", (0.82, 0.72, 0.48))
        for k in range(7):
            ox = (k % 3 - 1) * 0.13 + (0.065 if k >= 3 else 0.0); oy = (k // 3 - 1) * 0.13
            spread = (k - 3) * 0.035
            def at(u):   # el punto del asta a lo largo de X (de -1.3 a 1.3), un poco abierto en abanico hacia las plumas
                return (u, oy + spread * (u + 1.3) / 2.6, 0.5 + ox * 0.7)
            box((2.4, 0.05, 0.05), at(0.0), shaft, rot=(0, 0, spread * 0.08))
            cone(0.11, 0.34, at(-1.36), tipm, verts=4).rotation_euler = (0, math.radians(-90), 0)
            for sg in (-1, 1):
                box((0.6, 0.02, 0.2), (at(1.0)[0], at(1.0)[1] + sg * 0.07, at(1.0)[2] + 0.06), feather if (k + sg) % 2 else feather_d, rot=(sg * 0.6, 0, 0))
        for u in (-0.35, 0.45):
            box((0.09, 0.5, 0.5), (u, 0.0, 0.5), twine)
        move_all([o for o in bpy.context.scene.objects if o.type == "MESH"], Matrix.Rotation(math.radians(-55), 4, Vector((0, 0, 1))))
    elif t == "iron_ingot":   # el lingote de hierro (7-dic, panel Icons de docs/referencias/hierro/horno_1.jpg): dos barras gris oscuro cruzadas y una miguita de mineral
        steel = mat("Hierro", (0.11, 0.115, 0.13), rough=0.4); shine = mat("Hierro_Brillo", (0.30, 0.31, 0.34), rough=0.3)
        def bar(loc, yaw):
            bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
            o = bpy.context.active_object; o.scale = (2.0, 0.55, 0.38)
            bpy.ops.object.transform_apply(scale=True)
            for v in o.data.vertices:   # el techo un poco más chico: forma de lingote
                if v.co.z > 0: v.co.x *= 0.9; v.co.y *= 0.72
            o.rotation_euler = (0, 0, yaw); o.data.materials.append(steel)
            paint(o, shine, lambda ce, n: n.z > 0.8)
            return o
        bar((0, 0, 0.19), math.radians(30))
        bar((0, 0, 0.56), math.radians(-30))
        rock(0.12, (0.85, -0.6, 0.1), mat("Herrumbre", (0.22, 0.055, 0.025), rough=0.55), squash=0.8, seed=43)
    elif t == "gold_ingot":
        ingot((0.92, 0.68, 0.18)); ingot((0.88, 0.64, 0.16), (0.25, 0.35, 0.44))
    elif t == "water":
        cyl(0.75, 1.0, (0, 0, 0.5), wood, verts=16)
        for z in (0.2, 0.8): torus(0.76, 0.04, (0, 0, z), mat("Aro", (0.25, 0.25, 0.27)))
        cyl(0.7, 0.04, (0, 0, 0.92), mat("Agua", (0.20, 0.50, 0.70), rough=0.1), verts=16)
    elif t == "berries":
        leaf = mat("Hoja", (0.18, 0.40, 0.12))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.9, location=(0, 0, 0.05)); o = bpy.context.active_object
        o.scale = (1.2, 0.8, 0.12); o.data.materials.append(leaf)
        for i in range(9):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(random.uniform(-0.5, 0.5), random.uniform(-0.35, 0.35), 0.3 + random.uniform(0, 0.2)), segments=12, ring_count=8)
            bpy.context.active_object.data.materials.append(mat("Baya", (0.18, 0.15, 0.48)))
    elif t == "apple":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.75, location=(0, 0, 0.72), segments=20, ring_count=12)
        o = bpy.context.active_object; o.scale = (1.0, 1.0, 0.9); o.data.materials.append(mat("Manzana", (0.75, 0.12, 0.08), rough=0.4))
        cyl(0.04, 0.35, (0, 0, 1.45), dark)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.25, location=(0.25, 0, 1.5)); o = bpy.context.active_object
        o.scale = (1.4, 0.6, 0.15); o.data.materials.append(mat("Hoja", (0.20, 0.45, 0.12)))
    elif t == "smoked_meat":   # la carne ahumada (el ahumadero, panel 5 de docs/referencias/ahumadero/ahumadero_1.jpg): dos atados de tiras marrón rojizo oscuro, cruzados, atados con hilo
        import random as _rr
        g = _rr.Random(17)
        tops = [mat("Ahumada%d" % k, c) for k, c in enumerate(((0.15, 0.036, 0.019), (0.12, 0.028, 0.015), (0.18, 0.045, 0.022)))]
        dark = mat("Ahumada_Osc", (0.06, 0.015, 0.008)); vein = mat("Ahumada_Veta", (0.36, 0.12, 0.06))
        twine = mat("Hilo", (0.62, 0.46, 0.24))
        def bundle(cx, cy, cz, yaw, L=2.5):
            c, s_ = math.cos(yaw), math.sin(yaw)
            W, T = 0.36, 0.19
            for (i, j) in ((-1, 0), (0, 0), (1, 0), (-0.5, 1), (0.5, 1)):
                dl = g.uniform(-0.3, 0.05); off = g.uniform(-0.08, 0.08)
                v = i * W; m = g.choice(tops); ww = W * g.uniform(0.84, 0.96); tt = T * g.uniform(0.85, 1.0)
                for sg in (-1, 1):   # cada tira en dos mitades apenas quebradas: se lee carne y no tabla
                    u = off + sg * (L + dl) / 4
                    o = box(((L + dl) / 2 + 0.04, ww * g.uniform(0.9, 1.0), tt), (cx + u * c - v * s_, cy + u * s_ + v * c, cz + tt / 2 + j * T * 0.95 + 0.02),
                            m, rot=(g.uniform(-0.05, 0.05), sg * g.uniform(0.03, 0.08), yaw + g.uniform(-0.06, 0.06)))
                    paint(o, dark, lambda ce, n: abs(n.z) < 0.5)   # los cantos, oscuros
                vu = g.uniform(-0.35, 0.35)
                box((L * g.uniform(0.3, 0.45), 0.05, 0.02), (cx + vu * c - v * s_, cy + vu * s_ + v * c, cz + tt + j * T * 0.95 + 0.035), vein, rot=(0, 0, yaw + g.uniform(-0.1, 0.1)))
            for uu in (-L * 0.22, L * 0.2):   # el hilo: dos vueltas por atado
                x, y = cx + uu * c, cy + uu * s_
                box((0.08, 3 * W + 0.08, 0.05), (x, y, cz + 2 * T + 0.01), twine, rot=(0, 0, yaw))
                for sg in (-1, 1):
                    box((0.08, 0.05, 2 * T), (x - sg * (1.5 * W + 0.04) * s_, y + sg * (1.5 * W + 0.04) * c, cz + T), twine, rot=(0, 0, yaw))
        bundle(0.0, 0.34, 0.0, math.radians(20))
        bundle(0.05, -0.32, 0.34, math.radians(-34))
        bpy.context.view_layer.update()
        side = Vector((math.cos(math.radians(-38)), math.sin(math.radians(-38)), 0.0))   # el eje que la cámara ve de costado
        move_all([o for o in bpy.context.scene.objects if o.type == "MESH"], Matrix.Rotation(math.radians(24), 4, side))
    elif t == "smoked_fish":   # el pescado ahumado (el ahumadero, panel 5): dos pescados dorados atados por la cola, en V
        flank = mat("Dorado", (0.56, 0.25, 0.045), rough=0.55); back = mat("Dorado_Lomo", (0.17, 0.065, 0.015), rough=0.6)
        belly = mat("Dorado_Vientre", (0.74, 0.44, 0.12), rough=0.55); fin = mat("Dorado_Aleta", (0.26, 0.10, 0.02), rough=0.6)
        eye = mat("Ojo", (0.02, 0.02, 0.02), rough=0.3); twine = mat("Hilo", (0.62, 0.46, 0.24))
        FL = 2.6
        def fish_icon(L=FL, H=0.64, T=0.28, n=12):
            """Un pescado parado en el plano XZ (de costado a −Y), la boca en x = 0 y la cola en x = L."""
            st = ((0.0, 0.0, 0.0, -0.04), (0.05, 0.24, 0.4, -0.03), (0.14, 0.4, 0.75, -0.01), (0.3, 0.47, 0.9, 0.0), (0.48, 0.44, 0.82, 0.01),
                  (0.64, 0.3, 0.56, 0.01), (0.78, 0.13, 0.3, 0.02), (0.85, 0.08, 0.2, 0.02))
            V, F, I = [], [], []
            rings = []
            for (s_, hh, ww, zc) in st:
                if hh == 0.0:
                    rings.append([len(V)]); V.append((s_ * L, 0.0, zc * H)); continue
                ring = []
                for k in range(n):
                    th = k * math.tau / n
                    ring.append(len(V)); V.append((s_ * L, ww * T / 2 * math.sin(th), zc * H + hh * H * math.cos(th)))
                rings.append(ring)
            def tone(j):   # 0 costado, 1 lomo, 2 panza
                a = (j + 0.5) * 360.0 / n
                return 1 if (a < 50 or a > 310) else (2 if 130 < a < 230 else 0)
            for A, B in zip(rings, rings[1:]):
                if len(A) == 1:
                    for j in range(n): F.append((A[0], B[(j + 1) % n], B[j])); I.append(tone(j))
                else:
                    for j in range(n): F.append((A[j], A[(j + 1) % n], B[(j + 1) % n], B[j])); I.append(tone(j))
            F.append(tuple(rings[-1])); I.append(0)
            def finp(poly, th):   # una aleta: chapa con espesor
                k = len(poly); o = len(V)
                for (x, z) in poly: V.append((x, -th / 2, z))
                for (x, z) in poly: V.append((x, th / 2, z))
                F.append(tuple(range(o, o + k))[::-1]); I.append(3)
                F.append(tuple(range(o + k, o + 2 * k))); I.append(3)
                for i in range(k):
                    j = (i + 1) % k
                    F.append((o + i, o + j, o + k + j, o + k + i)); I.append(3)
            zt = 0.02 * H
            finp([(0.8 * L, zt + 0.1 * H), (1.02 * L, zt + 0.62 * H), (0.95 * L, zt), (1.02 * L, zt - 0.62 * H), (0.8 * L, zt - 0.1 * H)], T * 0.2)
            finp([(0.28 * L, 0.44 * H), (0.38 * L, 0.74 * H), (0.58 * L, 0.36 * H)], T * 0.16)
            finp([(0.6 * L, -0.28 * H), (0.7 * L, -0.48 * H), (0.74 * L, -0.12 * H)], T * 0.14)
            o = mesh_from("Pez", V, F, [flank, back, belly, fin], I)
            e = cyl(0.065, T * 0.9, (0.09 * L, 0.0, 0.08 * H), eye, rot=(math.pi / 2, 0, 0), verts=10)
            return [o, e]
        # los dos con las colas juntas arriba a la izquierda y las bocas abiertas en V hacia abajo a la
        # derecha (θ: hacia dónde va de la cola a la boca, en el plano XZ); el lomo para arriba; el de atrás
        # corrido en +Y para que no se corten
        tie = Vector((-0.9, 0.0, 0.95))
        parts = []
        for (th, dy) in ((-20.0, -0.17), (-72.0, 0.17)):
            phi = -math.radians(th + 180.0)
            objs = fish_icon()
            R = Matrix.Rotation(phi, 4, "Y") @ Matrix.Rotation(math.pi, 4, "X")
            tail = R @ Vector((0.8 * FL, 0.0, 0.0))
            move_all(objs, Matrix.Translation(tie + Vector((0.0, dy, 0.0)) - tail) @ R)
            parts += objs
        d = Vector((math.cos(math.radians(-45)), 0.0, math.sin(math.radians(-45))))   # el hilo: vueltas alrededor de las dos colas
        q = Vector((0, 0, 1)).rotation_difference(d)
        for k in (-0.07, 0.07):
            bpy.ops.mesh.primitive_torus_add(major_radius=0.26, minor_radius=0.045, major_segments=14, minor_segments=5, location=tie + d * k)
            o = bpy.context.active_object; o.rotation_mode = "QUATERNION"; o.rotation_quaternion = q
            o.data.materials.append(twine); parts.append(o)
        bpy.context.view_layer.update()
        facing_camera(parts)
    elif t in ("raw_meat", "smoked_meat", "food"):
        col = {"raw_meat": (0.70, 0.22, 0.20), "smoked_meat": (0.40, 0.20, 0.10), "food": (0.48, 0.24, 0.12)}[t]
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.7, location=(-0.2, 0, 0.55), segments=16, ring_count=10)
        o = bpy.context.active_object; o.scale = (1.3, 0.9, 0.85); o.data.materials.append(mat("Carne", col))
        bone = mat("Hueso", (0.88, 0.84, 0.74))
        cyl(0.12, 1.0, (0.85, 0, 0.55), bone, rot=(0, math.radians(90), 0))
        for dy in (-0.12, 0.12): bpy.ops.mesh.primitive_uv_sphere_add(radius=0.14, location=(1.35, dy, 0.55)); bpy.context.active_object.data.materials.append(bone)
    elif t == "biscuit":   # la galleta de barco (10c, panel 7 de docs/referencias/fase10): redonda, chata, con sus agujeritos
        crust = mat("Galleta", (0.78, 0.58, 0.32)); top = mat("Galleta_Clara", (0.88, 0.72, 0.45))
        cyl(0.95, 0.34, (0, 0, 0.17), crust, verts=16)
        cyl(0.86, 0.06, (0, 0, 0.36), top, verts=16)
        for i in range(3):
            for j in range(3):
                cyl(0.07, 0.04, (-0.42 + i * 0.42, -0.42 + j * 0.42, 0.4), mat("Agujero", (0.50, 0.33, 0.16)), verts=6)
    elif t == "cheese":    # el queso (10c): la rueda con la cáscara más oscura y una cuña cortada adelante
        paste = mat("Queso", (0.96, 0.80, 0.30)); rind = mat("Cascara", (0.86, 0.62, 0.18))
        cyl(0.92, 0.62, (0, 0, 0.31), rind, verts=18)
        cyl(0.88, 0.04, (0, 0, 0.63), paste, verts=18)
        def prism(pts, h, z0, m):   # una cuña: el triángulo de `pts` (x, y) parado de z0 a z0 + h
            vs = [(x, y, z0) for x, y in pts] + [(x, y, z0 + h) for x, y in pts]
            me = bpy.data.meshes.new("cuna"); me.from_pydata(vs, [], [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)]); me.update()
            ob = bpy.data.objects.new("cuna", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(m)
        prism([(0.05, -0.05), (1.25, -0.55), (1.25, 0.35)], 0.6, 0.0, paste)   # la cuña, afuera de la rueda
        for k in range(3):   # los ojos del queso en la cuña
            cyl(0.06, 0.02, (0.75 + k * 0.15, -0.1 + (k % 2) * 0.2, 0.61), mat("Ojo", (0.80, 0.60, 0.16)), verts=6)
    elif t == "salted_fish":   # el pescado salado (10c): abierto y chato, pálido, con granos de sal encima
        flesh = mat("Salado", (0.92, 0.66, 0.50), rough=0.6); skin = mat("Piel", (0.42, 0.42, 0.40), rough=0.6)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.8, location=(0.15, 0, 0.32), segments=14, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.45, 1.0, 0.36); o.data.materials.append(skin)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.74, location=(0.17, 0, 0.42), segments=14, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.36, 0.88, 0.3); o.data.materials.append(flesh)
        box((1.7, 0.09, 0.06), (0.2, 0, 0.64), mat("Espina", (0.80, 0.55, 0.40)))   # la espina, al medio
        for k in range(5):   # las costillas
            box((0.05, 1.1, 0.04), (-0.4 + k * 0.28, 0, 0.62), mat("Espina", (0.80, 0.55, 0.40)))
        c = cone(0.55, 0.8, (-1.15, 0, 0.36), skin, verts=4)   # la cola, pegada al cuerpo
        c.rotation_euler = (0, math.radians(-90), 0); c.scale = (0.45, 1.0, 1.0)
        salt = mat("Sal", (0.97, 0.97, 0.95), rough=0.3)
        random.seed(11)
        for k in range(16):
            box((0.09, 0.09, 0.06), (random.uniform(-0.75, 1.05), random.uniform(-0.45, 0.45), 0.68), salt, rot=(0, 0, random.uniform(0, 1)))
    elif t == "vegetable":
        for i, x in enumerate((-0.35, 0.35)):
            c = cone(0.25, 1.6, (x, 0, 0.3), mat("Zanahoria", (0.90, 0.42, 0.08)), verts=10)
            c.rotation_euler = (0, math.radians(-75 + i * 12), math.radians(i * 25))
            for k in range(3): cone(0.08, 0.6, (x + 0.75 * (1 if i else 1), (k - 1) * 0.1, 0.45 + i * 0.05), mat("Hojas", (0.22, 0.48, 0.12)), verts=6).rotation_euler = (0, math.radians(70), math.radians((k - 1) * 25))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.55, location=(0, 0.6, 0.5)); bpy.context.active_object.data.materials.append(mat("Repollo", (0.45, 0.62, 0.25)))
    elif t == "fish":      # el pescado fresco (paso 11b): panza plateada, lomo azul grisáceo, aletas y cola en V, el ojo
        belly = mat("Panza", (0.72, 0.76, 0.78), rough=0.35); back = mat("Lomo", (0.20, 0.30, 0.38), rough=0.4)
        fin = mat("Aleta", (0.30, 0.40, 0.46), rough=0.5)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6, location=(0, 0, 0.5), segments=12, ring_count=7)
        o = bpy.context.active_object; o.scale = (1.7, 0.44, 0.62); o.data.materials.append(belly)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6, location=(0.05, 0, 0.64), segments=12, ring_count=7)
        o = bpy.context.active_object; o.scale = (1.55, 0.46, 0.42); o.data.materials.append(back)
        def tri(pts, m):
            me = bpy.data.meshes.new("tri"); me.from_pydata(pts, [], [(0, 1, 2), (2, 1, 0)]); me.update()
            ob = bpy.data.objects.new("tri", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(m)
        tri([(-0.3, 0, 0.98), (0.45, 0, 0.98), (-0.05, 0, 1.38)], fin)            # la aleta de arriba
        tri([(-0.95, 0, 0.5), (-1.55, 0, 1.05), (-1.4, 0, 0.5)], fin)              # la cola, en V
        tri([(-0.95, 0, 0.5), (-1.4, 0, 0.5), (-1.55, 0, -0.02)], fin)
        tri([(0.2, -0.1, 0.18), (0.55, -0.1, 0.2), (0.35, -0.12, -0.05)], fin)    # la aleta de abajo
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.1, location=(0.78, -0.25, 0.62), segments=8, ring_count=5)
        bpy.context.active_object.data.materials.append(dark)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.035, location=(0.8, -0.33, 0.66), segments=6, ring_count=4)
        bpy.context.active_object.data.materials.append(mat("Brillo", (0.95, 0.95, 0.95)))
    elif t == "rot":       # lo que se pudre (paso 11c, panel 6 de la referencia): el pescado oliva, sin brillo, con dos moscas encima
        belly = mat("Panza", (0.42, 0.44, 0.20), rough=0.9); back = mat("Lomo", (0.24, 0.26, 0.10), rough=0.9)
        fin = mat("Aleta", (0.30, 0.30, 0.14), rough=0.9); spot = mat("Mancha", (0.18, 0.15, 0.07), rough=0.95)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6, location=(0, 0, 0.42), segments=12, ring_count=7)
        o = bpy.context.active_object; o.scale = (1.7, 0.44, 0.58); o.data.materials.append(belly)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6, location=(0.05, 0, 0.55), segments=12, ring_count=7)
        o = bpy.context.active_object; o.scale = (1.55, 0.46, 0.4); o.data.materials.append(back)
        def tri(pts, m):
            me = bpy.data.meshes.new("tri"); me.from_pydata(pts, [], [(0, 1, 2), (2, 1, 0)]); me.update()
            ob = bpy.data.objects.new("tri", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(m)
        tri([(-0.3, 0, 0.88), (0.45, 0, 0.88), (-0.05, 0, 1.2)], fin)             # la aleta, caída
        tri([(-0.95, 0, 0.42), (-1.5, 0, 0.9), (-1.38, 0, 0.42)], fin)              # la cola
        tri([(-0.95, 0, 0.42), (-1.38, 0, 0.42), (-1.5, 0, -0.02)], fin)
        for (x, z, r) in ((-0.35, 0.62, 0.16), (0.3, 0.5, 0.13), (0.62, 0.6, 0.1)):   # las manchas oscuras
            bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, -0.2, z), segments=8, ring_count=5)
            o = bpy.context.active_object; o.scale = (1.0, 0.5, 0.8); o.data.materials.append(spot)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.1, location=(0.78, -0.25, 0.55), segments=8, ring_count=5)
        bpy.context.active_object.data.materials.append(mat("Ojo", (0.30, 0.30, 0.22)))   # el ojo, opaco
        black = mat("Mosca", (0.05, 0.05, 0.06), rough=0.4); wing = mat("Ala", (0.80, 0.84, 0.90), rough=0.15)
        for (x, z, k) in ((-0.6, 1.55, 1.0), (0.5, 1.95, 0.85)):   # dos moscas: cuerpo, cabeza y las dos alas abiertas, planas
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.14 * k, location=(x, 0, z), segments=8, ring_count=5)
            o = bpy.context.active_object; o.scale = (1.5, 1.0, 0.9); o.data.materials.append(black)
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.09 * k, location=(x + 0.22 * k, 0, z + 0.02), segments=6, ring_count=4)
            bpy.context.active_object.data.materials.append(black)
            for sgn in (-1, 1):
                bpy.ops.mesh.primitive_uv_sphere_add(radius=0.2 * k, location=(x - 0.08 * k, sgn * 0.2 * k, z + 0.12 * k), segments=8, ring_count=4)
                o = bpy.context.active_object; o.scale = (1.25, 0.6, 0.12); o.rotation_euler = (0, 0, math.radians(sgn * -30))
                o.data.materials.append(wing)
    elif t == "warning":   # la advertencia de los avisos (paso 8.2, panel 3 de la referencia): triángulo amarillo con el signo
        plate = mat("Placa", (0.93, 0.70, 0.18), rough=0.5); rim = mat("Borde", (0.45, 0.30, 0.12)); ink = mat("Tinta", (0.10, 0.07, 0.05))
        parts = []
        def prism(r, y0, y1, m):   # un triángulo de frente (plano XZ), la punta arriba, con espesor en Y
            pts = [(0.0, r), (-r * 0.866, -r * 0.5), (r * 0.866, -r * 0.5)]
            vs = [(x, y0, z) for (x, z) in pts] + [(x, y1, z) for (x, z) in pts]
            fs = [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]
            me = bpy.data.meshes.new("tri"); me.from_pydata(vs, [], fs); me.update()
            ob = bpy.data.objects.new("tri", me); bpy.context.scene.collection.objects.link(ob); ob.data.materials.append(m)
            return ob
        parts.append(prism(1.3, 0.1, -0.1, rim))
        parts.append(prism(1.08, 0.05, -0.15, plate))
        parts.append(box((0.19, 0.08, 0.66), (0, -0.2, 0.12), ink))   # el signo: el trazo …
        parts.append(box((0.19, 0.08, 0.19), (0, -0.2, -0.42), ink))  # … y el punto
        facing_camera(parts)
    elif t == "bed":       # el descanso de la carta (paso 8.2, panel 6): una cama de madera con su manta y la almohada
        wood = mat("Madera", (0.52, 0.34, 0.17)); blanket = mat("Manta", (0.62, 0.20, 0.16)); pillow = mat("Almohada", (0.92, 0.88, 0.78))
        box((2.2, 1.2, 0.35), (0, 0, 0.45), wood)                 # el bastidor
        box((0.2, 1.3, 1.0), (-1.1, 0, 0.6), wood)                # la cabecera
        box((0.18, 1.3, 0.55), (1.1, 0, 0.42), wood)              # los pies
        box((1.7, 1.15, 0.22), (0.18, 0, 0.72), blanket)          # la manta
        box((0.5, 0.9, 0.22), (-0.72, 0, 0.78), pillow)           # la almohada
        for x in (-1.05, 1.05):
            for y in (-0.5, 0.5):
                box((0.16, 0.16, 0.3), (x, y, 0.15), wood)        # las patas
    elif t == "heart":     # la vida de la carta (paso 8.2, panel 6): un corazón rojo facetado
        red = mat("Corazon", (0.78, 0.14, 0.12), rough=0.4)
        for x in (-0.42, 0.42):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.62, location=(x, 0, 1.05), segments=12, ring_count=8)
            o = bpy.context.active_object; o.scale = (1.0, 0.55, 1.0); o.data.materials.append(red)
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=1.02, radius2=0.0, depth=1.25, location=(0, 0, 0.42), rotation=(math.radians(180), 0, 0))
        o = bpy.context.active_object; o.scale = (1.0, 0.55, 1.0); o.data.materials.append(red)
    elif t == "bell":      # la campanita de los avisos (paso 8.2): bronce, con el badajo y el asa
        bronze = mat("Bronce", (0.78, 0.55, 0.22), rough=0.35); dark = mat("Oscuro", (0.30, 0.20, 0.10))
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.95, radius2=0.42, depth=1.2, location=(0, 0, 0.75))
        bpy.context.active_object.data.materials.append(bronze)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.43, location=(0, 0, 1.33), segments=14, ring_count=7)
        bpy.context.active_object.data.materials.append(bronze)
        torus(0.96, 0.08, (0, 0, 0.16), bronze)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.17, location=(0, 0, 0.0), segments=8, ring_count=5)
        bpy.context.active_object.data.materials.append(dark)
        torus(0.2, 0.06, (0, 0, 1.82), dark, rot=(math.radians(90), 0, 0))
    elif t == "stew":
        bowl(0.9, (0, 0, 0), mat("Ceramica", (0.55, 0.32, 0.18)))
        cyl(0.8, 0.05, (0, 0, 0.42), mat("Guiso", (0.50, 0.28, 0.10)), verts=20)
        for i in range(5):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12, location=(random.uniform(-0.45, 0.45), random.uniform(-0.45, 0.45), 0.46))
            bpy.context.active_object.data.materials.append(mat("Trozo", (0.85, 0.45, 0.12) if i % 2 else (0.35, 0.50, 0.15)))
    elif t in ("pine_seed", "oak_seed", "birch_seed"):
        sack((0, 0, 0), mat("Saco", (0.55, 0.45, 0.28)), scale=(0.8, 0.7, 0.8))
        for i in range(6):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.13, location=(0.6 + random.uniform(-0.2, 0.4), -0.6 + random.uniform(-0.2, 0.2), 0.12))
            o = bpy.context.active_object; o.scale = (1.0, 0.8, 1.3); o.data.materials.append(mat("Semilla", (0.40, 0.25, 0.10)))
    elif t == "hide":
        bpy.ops.mesh.primitive_plane_add(size=2.2, location=(0, 0, 0.05)); o = bpy.context.active_object
        for v in o.data.vertices: v.co.x *= random.uniform(0.75, 1.0); v.co.y *= random.uniform(0.7, 1.0)
        o.rotation_euler = (math.radians(20), 0, 0)
        o.data.materials.append(mat("Piel", (0.48, 0.32, 0.18)))
    elif t == "leather":
        cyl(0.45, 1.8, (0, 0, 0.45), mat("Cuero", (0.38, 0.20, 0.10)), rot=(0, math.radians(90), 0), verts=16)
        for x in (-0.4, 0.4): torus(0.47, 0.04, (x, 0, 0.45), dark, rot=(0, math.radians(90), 0))
    elif t == "tools":
        box((0.08, 0.08, 1.8), (0, 0, 0.9), wood, rot=(0, math.radians(30), 0))      # martillo
        box((0.5, 0.22, 0.22), (0.44, 0, 1.68), mat("Hierro", (0.35, 0.36, 0.38), rough=0.4), rot=(0, math.radians(30), 0))
        box((0.08, 0.08, 1.8), (0, 0.2, 0.9), wood, rot=(0, math.radians(-30), 0))   # hacha
        box((0.42, 0.06, 0.4), (-0.52, 0.2, 1.62), mat("Hierro2", (0.40, 0.41, 0.43), rough=0.4), rot=(0, math.radians(-30), 0))
    elif t == "wheat_grain":
        for i in range(9):
            a = (i - 4) * 0.07
            cyl(0.03, 2.0, (a * 3, 0, 1.0), mat("Tallo", (0.80, 0.65, 0.28)), rot=(0, a, 0), verts=5)
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.12, location=(a * 3 + math.sin(a) * 1.0, 0, 2.05)); o = bpy.context.active_object
            o.scale = (0.7, 0.7, 2.0); o.data.materials.append(mat("Espiga", (0.88, 0.70, 0.30)))
        torus(0.2, 0.05, (0, 0, 0.9), mat("Atadura", (0.45, 0.30, 0.15)))
    elif t == "salt":      # la sal (paso 11d, panel 6 de la referencia): un montón blanco facetado
        salt_m = mat("Sal", (0.95, 0.96, 0.94), rough=0.6); shade = mat("Sal_Sombra", (0.80, 0.86, 0.90), rough=0.6)
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=1.15, radius2=0.0, depth=1.25, location=(0, 0, 0.62))
        o = bpy.context.active_object; o.data.materials.append(salt_m)
        for v in o.data.vertices:
            if v.co.z > 0: v.co.x += 0.06
        for k in range(9):   # granos sueltos al pie
            a = k * 0.7; rr = 1.2 + 0.1 * (k % 3)
            box((0.1, 0.1, 0.05), (math.cos(a) * rr, math.sin(a) * rr, 0.03), shade if k % 2 else salt_m, rot=(0, 0, a))
    elif t == "salt_sack":   # la bolsa de sal abierta (panel 6): arpillera panzona, el borde doblado y la sal asomando
        jute = mat("Arpillera", (0.70, 0.58, 0.40)); jute_d = mat("Arpillera_Osc", (0.52, 0.40, 0.25))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.9, location=(0, 0, 0.82), segments=12, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.0, 0.95, 0.95); o.data.materials.append(jute)
        for v in o.data.vertices:   # chata abajo (apoyada) y abierta arriba
            if v.co.z < -0.55: v.co.z = -0.55 + (v.co.z + 0.55) * 0.3
            if v.co.z > 0.62: v.co.z = 0.62
        bpy.ops.mesh.primitive_torus_add(major_radius=0.68, minor_radius=0.13, major_segments=12, minor_segments=5, location=(0, 0, 1.42))
        o = bpy.context.active_object; o.data.materials.append(jute_d)   # el borde de la tela, doblado para afuera
        for v in o.data.vertices: v.co.z += 0.05 * math.sin(v.co.x * 7.0 + v.co.y * 5.0)
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.68, radius2=0.0, depth=0.5, location=(0, 0, 1.62))
        bpy.context.active_object.data.materials.append(mat("Sal", (0.95, 0.96, 0.94), rough=0.6))
    elif t == "rake":      # el rastrillo del salinero (panel 6): mango largo en diagonal y el peine de dientes abajo
        handle = mat("Mango", (0.58, 0.39, 0.20)); head = mat("Cabeza", (0.42, 0.27, 0.13))
        ang = math.radians(-38)
        d = Vector((math.sin(ang), 0, math.cos(ang)))        # a lo largo del mango (hacia arriba a la izquierda)
        across = Vector((math.cos(ang), 0, -math.sin(ang)))   # atravesado al mango
        c = Vector((0, 0, 1.45))
        box((0.13, 0.13, 2.9), tuple(c), handle, rot=(0, ang, 0))
        foot = c - d * 1.45                                    # la punta de abajo del mango
        box((1.25, 0.16, 0.16), tuple(foot), head, rot=(0, ang, 0))
        for k in range(7):
            p = foot + across * ((k - 3) * 0.19) - d * 0.2
            box((0.07, 0.07, 0.3), tuple(p), head, rot=(0, ang, 0))
    elif t == "sal_de_luz":
        glow = emissive("Luz", (1.0, 0.72, 0.30), 3.5)
        for i, (x, h, tilt) in enumerate([(0, 1.8, 0), (-0.4, 1.2, -18), (0.38, 1.0, 20)]):
            c = cone(0.28, h, (x, 0, h / 2), glow, verts=6); c.rotation_euler = (0, math.radians(tilt), 0)
            c2 = cone(0.28, 0.35, (x, 0, -0.1), glow, verts=6); c2.rotation_euler = (math.radians(180), math.radians(tilt), 0)
        rock(0.6, (0, 0.1, -0.1), mat("Base", (0.30, 0.28, 0.26)), squash=0.5, seed=2)
    elif t == "whale_oil":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.7, location=(0, 0, 0.8), segments=16, ring_count=10)
        o = bpy.context.active_object; o.scale = (0.85, 0.85, 1.15); o.data.materials.append(mat("Barro", (0.55, 0.32, 0.18)))
        cyl(0.22, 0.5, (0, 0, 1.75), mat("Barro2", (0.52, 0.30, 0.17)), verts=12)
        cyl(0.25, 0.12, (0, 0, 2.02), mat("Tapon", (0.30, 0.20, 0.12)), verts=12)
    elif t == "herbs":
        for i in range(7):
            c = cone(0.18, 1.4, ((i - 3) * 0.12, 0, 0.9), mat("Hierba%d" % (i % 2), (0.25, 0.48, 0.18) if i % 2 else (0.35, 0.52, 0.22)), verts=6)
            c.rotation_euler = (0, math.radians((i - 3) * 8), 0)
        torus(0.25, 0.05, (0, 0, 0.5), mat("Cordel", (0.55, 0.40, 0.22)))
    elif t == "gold":
        coin = mat("Moneda", (0.92, 0.70, 0.20), rough=0.3)
        for k in range(6): cyl(0.5, 0.1, (random.uniform(-0.04, 0.04), random.uniform(-0.04, 0.04), 0.05 + k * 0.11), coin, verts=20)
        for k in range(4): cyl(0.5, 0.1, (0.9 + random.uniform(-0.04, 0.04), 0.2, 0.05 + k * 0.11), coin, verts=20)

# ── La siembra (parte 3, docs/referencias/fase11/siembra_7_iconos.jpg) ──────

FARMING = ["sheaf", "grain_sack", "turnip", "bean_pod", "flax", "seed_bag", "sickle", "plow", "flail",
           "fallow", "plowed", "frost_leaf", "dry_soil", "rotting_sheaf", "calendar"]

def rod(a, b, r, m, verts=6, r2=None):
    """Un palo de `a` a `b` con radio `r` (y `r2` en la punta, si se da: cónico)."""
    a, b = Vector(a), Vector(b); d = b - a
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=d.length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(m); return o

def blob(r, loc, m, scale=(1, 1, 1), axis=None, seg=8, rings=5):
    """Una bola facetada, estirada con `scale` y apuntada a lo largo de `axis`."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=seg, ring_count=rings)
    o = bpy.context.active_object; o.scale = scale
    if axis is not None:
        o.rotation_euler = Vector(axis).normalized().to_track_quat("Z", "Y").to_euler()
    o.data.materials.append(m); return o

def plate(pts, y0, y1, m, name="Placa"):
    """Un polígono del plano XZ (`pts` = [(x, z)…]) con espesor de y0 a y1."""
    n = len(pts)
    vs = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    fs = [list(range(n))[::-1], [n + i for i in range(n)]]
    for i in range(n):
        j = (i + 1) % n
        fs.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update(); me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def prism_up(pts, z0, z1, m, name="Losa"):
    """Un polígono del plano XY (`pts` = [(x, y)…]) parado de z0 a z1."""
    n = len(pts)
    vs = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    fs = [list(range(n))[::-1], [n + i for i in range(n)]]
    for i in range(n):
        j = (i + 1) % n
        fs.append([i, j, n + j, n + i])
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); me.update(); me.materials.append(m)
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def spin_all(deg):
    """Gira toda la escena alrededor del eje Z (los terrones se ven como rombo)."""
    import mathutils
    R = mathutils.Matrix.Rotation(math.radians(deg), 4, "Z")
    bpy.context.view_layer.update()   # si no, el último objeto hecho con bpy.ops trae la matriz vieja (identidad) y queda un cubo suelto
    for o in bpy.context.scene.objects:
        o.matrix_world = R @ o.matrix_world

def sheaf(stalk_c, ear_c, tie_c, droop=0.0, mold=None, seed=3):
    """La gavilla (panel 1 de la referencia): tallos en abanico, ceñidos al medio con una
    torzal de paja, las espigas arriba. `droop` las vence (la gavilla podrida) y `mold`
    le pone manchas de moho."""
    import random as _r
    rnd = _r.Random(seed)
    stalk = mat("Tallo", stalk_c); ear = mat("Espiga", ear_c); tie = mat("Atadura", tie_c)
    cut = mat("Corte", tuple(min(1.0, c * 1.12) for c in stalk_c))
    for i in range(40):
        a = i * 2.39996; k = (i % 7) / 6.0
        ca, sa = math.cos(a), math.sin(a)
        base = Vector((ca * (0.2 + 0.24 * k), sa * (0.2 + 0.24 * k), 0.0))
        waist = Vector((ca * (0.1 + 0.09 * k), sa * (0.1 + 0.09 * k), 0.82))
        top = Vector((ca * (0.28 + 0.5 * k), sa * (0.28 + 0.5 * k), 1.85 + 0.25 * rnd.random() - 0.3 * k))
        rod(base, waist, 0.06, stalk, 5); rod(waist, top, 0.06, stalk, 5)
        cyl(0.05, 0.02, base, cut, verts=6)
        d = (top - waist).normalized()
        d = (d + Vector((ca, sa, 0)) * (0.25 + droop * (0.6 + k))).normalized()
        d.z -= droop * (1.0 + k)
        d = d.normalized()
        blob(0.13, top + d * 0.3, ear, scale=(0.8, 0.8, 2.6), axis=d, seg=6, rings=4)
    torus(0.2, 0.07, (0, 0, 0.82), tie)
    torus(0.21, 0.05, (0, 0, 0.94), tie, rot=(math.radians(10), 0, 0))
    if mold:
        mm = mat("Moho", mold)
        for i in range(9):
            a = rnd.uniform(0, math.tau); z = rnd.uniform(0.25, 1.6)
            rr = 0.16 + 0.22 * (abs(z - 0.82) / 0.8)
            blob(rnd.uniform(0.09, 0.15), (math.cos(a) * rr, math.sin(a) * rr, z), mm, scale=(1.0, 1.0, 1.4))

def open_sack(cloth_c, rim_c, fill_c, seeds_c, small=False):
    """La bolsa abierta (el grano, las semillas): panzona, chata abajo, el borde doblado y lo
    que lleva asomando en montoncito; unos granos sueltos al pie."""
    cloth = mat("Arpillera", cloth_c); rim = mat("Borde", rim_c); fill = mat("Relleno", fill_c)
    k = 0.8 if small else 1.0
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.9 * k, location=(0, 0, 0.82 * k), segments=12, ring_count=8)
    o = bpy.context.active_object; o.scale = (1.0, 0.95, 1.08); o.data.materials.append(cloth)
    for v in o.data.vertices:
        if v.co.z < -0.55 * k: v.co.z = -0.55 * k + (v.co.z + 0.55 * k) * 0.3
        if v.co.z > 0.62 * k: v.co.z = 0.62 * k
    if small:   # la bolsa de semillas: el cuello fruncido, atado con un cordel
        rod((0, 0, 1.3 * k), (0, 0, 1.62 * k), 0.4 * k, cloth, 10, r2=0.22 * k)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.34 * k, minor_radius=0.12 * k, major_segments=10, minor_segments=5, location=(0, 0, 1.76 * k))
        o = bpy.context.active_object; o.data.materials.append(cloth)   # la boca, el borde de tela fruncido
        for v in o.data.vertices: v.co.z += 0.06 * math.sin(v.co.x * 9.0 + v.co.y * 7.0)
        torus(0.24 * k, 0.06, (0, 0, 1.6 * k), rim)
        rod((0.26 * k, -0.12, 1.58 * k), (0.42 * k, -0.2, 1.2 * k), 0.035, rim, 5)
        rod((0.2 * k, -0.18, 1.58 * k), (0.12 * k, -0.34, 1.18 * k), 0.035, rim, 5)
        top = 1.74 * k; cone_r = 0.3 * k
    else:
        bpy.ops.mesh.primitive_torus_add(major_radius=0.68, minor_radius=0.13, major_segments=12, minor_segments=5, location=(0, 0, 1.42))
        o = bpy.context.active_object; o.data.materials.append(rim)
        for v in o.data.vertices: v.co.z += 0.05 * math.sin(v.co.x * 7.0 + v.co.y * 5.0)
        top = 1.5; cone_r = 0.66
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=cone_r, radius2=0.0, depth=0.42 * k, location=(0, 0, top + 0.1 * k))
    bpy.context.active_object.data.materials.append(fill)
    seed = mat("Grano", seeds_c)
    for (x, y, z) in ((-0.18, -0.2, top + 0.2), (0.15, -0.25, top + 0.14), (0.02, 0.1, top + 0.25), (-0.25, 0.12, top + 0.12)):
        blob(0.07, (x * k, y * k, z), seed, scale=(1.0, 0.8, 0.7))
    for (x, y) in ((0.9, -0.65), (1.08, -0.42), (0.78, -0.9), (1.15, -0.78), (0.6, -1.0)):
        blob(0.075, (x * k, y * k, 0.05), seed, scale=(1.0, 0.75, 0.6))

def soil_block(top_c, side_c, h=0.42):
    """El terrón cuadrado de los íconos del campo; arriba en z = 0."""
    box((2.4, 2.4, h), (0, 0, -h / 2), mat("Tierra_Lado", side_c))
    return mat("Tierra_Arriba", top_c)

def build_farming(t):
    import random as _r
    rnd = _r.Random(17)
    wood = mat("Madera", (0.52, 0.34, 0.17)); wood_d = mat("Madera_Osc", (0.36, 0.22, 0.11))
    iron = mat("Hierro", (0.42, 0.44, 0.47), rough=0.35); iron_d = mat("Hierro_Osc", (0.26, 0.27, 0.29), rough=0.4)
    if t == "sheaf":            # la gavilla de trigo: dorada
        sheaf((0.86, 0.58, 0.12), (0.95, 0.64, 0.10), (0.58, 0.36, 0.12))
    elif t == "rotting_sheaf":  # la gavilla mojada: oliva y gris, las espigas vencidas, con moho
        sheaf((0.38, 0.36, 0.18), (0.42, 0.38, 0.17), (0.30, 0.24, 0.12), droop=0.55, mold=(0.20, 0.24, 0.18))
    elif t == "grain_sack":     # el grano trillado: la bolsa de arpillera abierta, llena
        open_sack((0.62, 0.48, 0.30), (0.46, 0.34, 0.20), (0.86, 0.64, 0.24), (0.80, 0.58, 0.20))
    elif t == "seed_bag":       # las semillas: la bolsa de tela chica, atada, con semillas pardas
        open_sack((0.58, 0.52, 0.42), (0.36, 0.24, 0.12), (0.40, 0.25, 0.12), (0.44, 0.28, 0.13), small=True)
    elif t == "turnip":         # el nabo: blanco abajo, morado arriba, la colita y tres hojas
        white = mat("Nabo_Blanco", (0.94, 0.91, 0.88)); purple = mat("Nabo_Morado", (0.56, 0.17, 0.48))
        leaf = mat("Hoja", (0.22, 0.50, 0.16)); leaf2 = mat("Hoja_Clara", (0.34, 0.60, 0.20)); stem = mat("Tallo_Nabo", (0.50, 0.64, 0.30))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.85, location=(0, 0, 0.95), segments=14, ring_count=9)
        o = bpy.context.active_object; o.scale = (1.0, 1.0, 0.92)
        for v in o.data.vertices:
            if v.co.z < -0.25:
                f = (-v.co.z - 0.25) / 0.6
                v.co.x *= 1 - 0.5 * f; v.co.y *= 1 - 0.5 * f; v.co.z -= 0.22 * f
        o.data.materials.append(white); o.data.materials.append(purple)
        for p in o.data.polygons:
            ang = math.atan2(p.center.y, p.center.x)
            p.material_index = 1 if p.center.z > 0.02 + 0.12 * math.sin(ang * 3) else 0
        rod((0, 0, 0.12), (0.06, 0, -0.45), 0.07, white, 6, r2=0.0)
        for d, m in (((-0.55, 0.1, 1.0), leaf), ((0.62, -0.12, 1.0), leaf2), ((0.08, 0.55, 1.0), leaf), ((0.0, -0.3, 1.0), leaf2)):
            dv = Vector(d).normalized(); base = Vector((0, 0, 1.68))
            rod(base, base + dv * 0.5, 0.05, stem, 5)
            blob(0.5, base + dv * 1.0, m, scale=(0.55, 0.12, 1.0), axis=dv, seg=8, rings=6)
    elif t == "bean_pod":       # las habas: tres vainas gordas en abanico (verde, parda y oliva) con el bulto de cada grano
        parts = []
        for (x0, z0, ang, col, ln) in ((-0.62, -0.55, 60, (0.38, 0.50, 0.16), 1.9), (0.0, -0.72, 72, (0.32, 0.22, 0.12), 2.1), (0.6, -0.5, 84, (0.48, 0.48, 0.20), 1.8)):
            m = mat("Vaina%d" % int(ang), col); a = math.radians(ang)
            u = Vector((math.cos(a), 0, math.sin(a))); n = Vector((-u.z, 0, u.x))
            mid = Vector((x0, 0, z0)) + u * (ln * 0.5) + n * 0.12
            parts.append(blob(0.24, mid, m, scale=(1.0, 0.8, ln / 0.48 * 0.92), axis=u, seg=10, rings=8))   # la vaina
            for s_ in (0.22, 0.42, 0.62, 0.8):   # los granos, abultando
                p = Vector((x0, 0, z0)) + u * (ln * s_) + n * (0.12 + 0.06 * math.sin(math.pi * s_))
                parts.append(blob(0.24, p + Vector((0, -0.04, 0)), m, scale=(1.0, 0.85, 1.15), axis=u, seg=8, rings=6))
            tip = Vector((x0, 0, z0)) + u * (ln * 1.02) + n * 0.08
            parts.append(rod(tip - u * 0.12, tip + u * 0.22, 0.1, m, 6, r2=0.0))
            parts.append(rod(Vector((x0, 0, z0)) + n * 0.1, Vector((x0, 0, z0)) - u * 0.25 + n * 0.02, 0.05, mat("Pezon", (0.30, 0.34, 0.14)), 5))
        facing_camera(parts)
    elif t == "flax":           # el lino: tallos finos verde plata atados, con las flores celestes arriba
        stem = mat("Lino", (0.56, 0.66, 0.50)); stem2 = mat("Lino_Osc", (0.44, 0.54, 0.40))
        petal = mat("Petalo", (0.56, 0.66, 0.94)); eye = mat("Ojo_Flor", (0.95, 0.85, 0.40)); cord = mat("Cordel", (0.55, 0.38, 0.20))
        lean = Vector((0.35, 0.0, 0.0))
        for i in range(18):
            a = i * 2.39996; k = (i % 6) / 5.0
            ca, sa = math.cos(a), math.sin(a)
            base = Vector((ca * 0.18 * (0.5 + k), sa * 0.18 * (0.5 + k), 0.0))
            waist = Vector((ca * 0.07, sa * 0.07, 0.7)) + lean * 0.7
            h = 2.1 + 0.35 * rnd.random()
            top = Vector((ca * (0.25 + 0.45 * k), sa * (0.25 + 0.45 * k), h)) + lean * h
            m = stem if i % 3 else stem2
            rod(base, waist, 0.03, m, 4); rod(waist, top, 0.03, m, 4)
            if i % 3 != 2:   # la flor: cinco pétalos y el ojo
                for p in range(5):
                    b = p * math.tau / 5
                    blob(0.1, top + Vector((math.cos(b) * 0.12, math.sin(b) * 0.12, 0.02)), petal, scale=(1.0, 1.0, 0.45))
                blob(0.04, top + Vector((0, 0, 0.05)), eye)
            else:            # un capullo
                blob(0.06, top + Vector((0, 0, 0.04)), stem2, scale=(1.0, 1.0, 1.6))
        torus(0.13, 0.05, tuple(Vector((0, 0, 0.7)) + lean * 0.7), cord)
        torus(0.14, 0.04, tuple(Vector((0, 0, 0.8)) + lean * 0.8), cord, rot=(math.radians(12), 0, 0))
    elif t == "sickle":         # la hoz: la hoja en media luna y el mango de madera
        parts = []
        C = Vector((-0.1, 0, 0.55)); R = 0.95; n = 18
        th0, th1 = math.radians(-28), math.radians(205)
        outer, inner = [], []
        for i in range(n + 1):
            s = i / n; th = th0 + (th1 - th0) * s
            w = 0.24 * (1 - s) ** 0.7 + 0.015
            dv = Vector((math.cos(th), 0, math.sin(th)))
            outer.append(C + dv * R); inner.append(C + dv * (R - w))
        pts = [(p.x, p.z) for p in outer] + [(p.x, p.z) for p in reversed(inner)]
        parts.append(plate(pts, -0.035, 0.035, iron, "Hoja"))
        sp = [(p.x, p.z) for p in outer[:-3]] + [(p.x, p.z) for p in reversed([C + (q - C) * 0.985 for q in outer[:-3]])]
        parts.append(plate(sp, -0.05, 0.05, iron_d, "Lomo"))
        ed = [(p.x, p.z) for p in inner[:-2]] + [(p.x, p.z) for p in reversed([C + (q - C) * 1.035 for q in inner[:-2]])]
        parts.append(plate(ed, -0.045, 0.045, mat("Filo", (0.80, 0.82, 0.84), rough=0.3), "Filo"))
        base = outer[0] * 0.5 + inner[0] * 0.5
        parts.append(rod(base, base + Vector((0.08, 0, -0.18)), 0.09, iron_d, 8))
        parts.append(rod(base + Vector((0.08, 0, -0.16)), base + Vector((0.36, 0, -1.3)), 0.12, wood, 8, r2=0.1))
        facing_camera(parts)
    elif t == "plow":           # el arado de mano (ard): la viga, la reja de hierro, la esteva con su manija
        parts = []
        parts.append(rod((-1.05, 0, 1.0), (0.35, 0, 0.18), 0.11, wood, 8))                  # la viga
        parts.append(rod((-0.25, 0, 0.0), (0.95, 0, 0.0), 0.11, wood_d, 6))                 # el dental (la suela)
        parts.append(plate([(-0.25, -0.1), (-0.25, 0.12), (-0.85, -0.12)], -0.09, 0.09, iron, "Reja"))
        parts.append(rod((0.75, 0, 0.0), (1.05, 0, 1.35), 0.09, wood, 8))                   # la esteva
        parts.append(rod((0.9, 0, 1.3), (1.32, 0, 1.18), 0.07, wood_d, 6))                  # la manija
        parts.append(rod((-0.05, 0, 0.55), (0.05, 0, 0.02), 0.07, wood_d, 6))               # el puntal
        parts.append(rod((-1.05, 0, 1.0), (-1.22, 0, 1.12), 0.08, wood_d, 6))               # la punta, para el tiro
        facing_camera(parts)
    elif t == "flail":          # el mayal: el mango largo y el palo corto, unidos por dos argollas
        parts = []
        parts.append(rod((-0.85, 0, -1.1), (-0.12, 0, 0.98), 0.11, wood, 8, r2=0.095))
        parts.append(rod((0.82, 0, -0.9), (0.26, 0, 0.9), 0.13, wood_d, 8, r2=0.11))
        parts.append(cyl(0.12, 0.12, (-0.1, 0, 1.0), iron_d, rot=(0, math.radians(-20), 0), verts=8))
        parts.append(cyl(0.14, 0.12, (0.25, 0, 0.92), iron_d, rot=(0, math.radians(17), 0), verts=8))
        for x in (-0.03, 0.15):
            parts.append(torus(0.1, 0.03, (x, 0, 1.12), iron, rot=(math.radians(90), 0, 0)))
        facing_camera(parts)
    elif t == "fallow":         # el barbecho: el terrón con pasto bajo, trébol y florcitas
        top = soil_block((0.34, 0.50, 0.20), (0.40, 0.27, 0.15))
        box((2.4, 2.4, 0.08), (0, 0, 0.04), top)
        greens = [mat("Pasto%d" % i, c) for i, c in enumerate(((0.26, 0.48, 0.16), (0.40, 0.58, 0.22), (0.20, 0.40, 0.14)))]
        for i in range(48):
            x, y = rnd.uniform(-1.1, 1.1), rnd.uniform(-1.1, 1.1)
            c = cone(rnd.uniform(0.07, 0.12), rnd.uniform(0.22, 0.48), (x, y, 0.16 + 0.1 * rnd.random()), greens[i % 3], verts=4)
            c.rotation_euler = (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3))
        clover = mat("Trebol", (0.22, 0.52, 0.18))
        for i in range(10):
            x, y = rnd.uniform(-1.0, 1.0), rnd.uniform(-1.0, 1.0)
            for k in range(3):
                b = k * math.tau / 3
                blob(0.08, (x + math.cos(b) * 0.08, y + math.sin(b) * 0.08, 0.12), clover, scale=(1.0, 1.0, 0.3))
        for i, c in enumerate(((0.96, 0.95, 0.90), (0.96, 0.84, 0.26), (0.96, 0.95, 0.90), (0.72, 0.52, 0.86))):
            fm = mat("Flor%d" % i, c)
            for k in range(3):
                blob(0.08, (rnd.uniform(-1.05, 1.05), rnd.uniform(-1.05, 1.05), 0.36), fm, scale=(1.0, 1.0, 0.6))
        spin_all(7)
    elif t == "plowed":         # el campo arado: el terrón con los surcos paralelos
        soil_block((0.40, 0.25, 0.13), (0.30, 0.19, 0.10))
        ridge = mat("Surco", (0.46, 0.29, 0.15)); deep = mat("Surco_Fondo", (0.26, 0.16, 0.08))
        box((2.4, 2.4, 0.02), (0, 0, 0.0), deep)
        for i in range(6):
            box((2.4, 0.29, 0.29), (0, -1.0 + i * 0.4, 0.0), ridge, rot=(math.radians(45), 0, 0))
        spin_all(7)
    elif t == "dry_soil":       # la sequía: el terrón pálido, partido en placas
        soil_block((0.0, 0.0, 0.0), (0.50, 0.36, 0.20))
        box((2.4, 2.4, 0.02), (0, 0, 0.0), mat("Grieta", (0.30, 0.20, 0.10)))
        N = 4; S = 2.4 / N
        grid = [[Vector((-1.2 + i * S + (rnd.uniform(-0.18, 0.18) if 0 < i < N else 0), -1.2 + j * S + (rnd.uniform(-0.18, 0.18) if 0 < j < N else 0), 0)) for j in range(N + 1)] for i in range(N + 1)]
        for i in range(N):
            for j in range(N):
                q = [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
                c = sum(q, Vector()) / 4
                q = [c + (p - c) * 0.9 for p in q]
                tone = 0.92 + 0.08 * rnd.random()
                prism_up([(p.x, p.y) for p in q], 0.0, 0.1 + 0.04 * rnd.random(), mat("Placa%d%d" % (i, j), (0.90 * tone, 0.74 * tone, 0.44 * tone)))
        spin_all(7)
    elif t == "frost_leaf":     # la helada: una hoja escarchada con carámbanos colgando
        parts = []
        leaf = mat("Hoja_Escarcha", (0.46, 0.60, 0.76), rough=0.4); rib = mat("Nervio", (0.84, 0.90, 0.97), rough=0.3)
        ice = mat("Carambano", (0.70, 0.84, 0.96), rough=0.2)
        B = Vector((-0.75, 0, -0.9)); T = Vector((0.85, 0, 1.15))
        u = (T - B).normalized(); L = (T - B).length; nrm = Vector((-u.z, 0, u.x))
        left, right = [], []
        for i in range(17):
            s = i / 16; w = 0.78 * math.sin(math.pi * s) ** 0.75 * (1.0 + (0.1 if i % 2 else -0.04))
            left.append(B + u * (L * s) + nrm * w); right.append(B + u * (L * s) - nrm * w)
        pts = [(p.x, p.z) for p in left] + [(p.x, p.z) for p in reversed(right[1:-1])]
        parts.append(plate(pts, -0.03, 0.03, leaf, "Hoja"))
        parts.append(rod(B - u * 0.45, T - u * 0.1, 0.045, rib, 5))
        for s in (0.25, 0.45, 0.65):
            p = B + u * (L * s)
            for sg in (1, -1):
                parts.append(rod(p + Vector((0, -0.04, 0)), p + (u * 0.35 + nrm * sg * 0.55) + Vector((0, -0.04, 0)), 0.025, rib, 4))
        for i in (4, 6, 8, 10, 12):   # carámbanos del borde de abajo
            p = right[i]
            parts.append(rod(p, p + Vector((0, 0, -0.22 - 0.16 * (i % 3))), 0.07, ice, 5, r2=0.0))
        for i in range(10):
            s = rnd.uniform(0.15, 0.85); p = B + u * (L * s) + nrm * rnd.uniform(-0.5, 0.5)
            parts.append(box((0.07, 0.04, 0.07), tuple(p + Vector((0, -0.06, 0))), rib, rot=(0, rnd.uniform(0, 1.5), 0)))
        facing_camera(parts)
    elif t == "calendar":       # la rueda del año: cuatro estaciones, el aro de madera y la aguja de hoy
        parts = []
        cols = ((0.40, 0.64, 0.20), (0.94, 0.74, 0.18), (0.84, 0.42, 0.12), (0.56, 0.72, 0.90))
        R = 1.05
        for q in range(4):   # primavera arriba a la derecha y en el sentido del reloj
            a0 = math.radians(90 - q * 90); a1 = math.radians(90 - (q + 1) * 90)
            pts = [(0.0, 0.0)] + [(math.cos(a0 + (a1 - a0) * s / 8) * R, math.sin(a0 + (a1 - a0) * s / 8) * R) for s in range(9)]
            parts.append(plate(pts, -0.03, 0.03, mat("Estacion%d" % q, cols[q]), "Cuarto"))
        bpy.ops.mesh.primitive_torus_add(major_radius=1.13, minor_radius=0.11, major_segments=28, minor_segments=6, location=(0, 0, 0), rotation=(math.radians(90), 0, 0))
        o = bpy.context.active_object; o.data.materials.append(wood); parts.append(o)
        for k in range(4):
            a = math.radians(k * 90)
            parts.append(rod((0, -0.05, 0), (math.cos(a) * 1.05, -0.05, math.sin(a) * 1.05), 0.035, wood_d, 5))
        bronze = mat("Bronce", (0.78, 0.55, 0.22), rough=0.35)
        a = math.radians(20)
        tip = Vector((math.cos(a) * 0.9, -0.1, math.sin(a) * 0.9))
        parts.append(rod((0, -0.1, 0), tip, 0.045, bronze, 5))
        parts.append(rod(tip, tip + Vector((math.cos(a) * 0.18, 0, math.sin(a) * 0.18)), 0.1, bronze, 4, r2=0.0))
        parts.append(cyl(0.16, 0.12, (0, -0.1, 0), bronze, rot=(math.radians(90), 0, 0), verts=10))
        facing_camera(parts)

# ── Los talleres: lo que sale del molino, la panadería, el telar, la sastrería, la zapatería,
#    el aserradero, el tejar y el barrero (fase 14; la tira de abajo de
#    docs/referencias/fase14/talleres_y_casa.jpg: FLOUR, BREAD, LINEN, TUNIC, SHOES, PLANKS, TILES, CLAY) ──

CRAFTS = ["flour", "bread", "cloth", "clothes", "shoes", "planks", "tiles", "clay"]

def mesh_from(name, verts, faces, mats, idx=None):
    """Un objeto desde vértices y caras, con un material por cara (`idx`, índice en `mats`) y las
    normales para afuera. Pintar por cara no dibuja trazo: la tinta solo sale en silueta y pliegues."""
    import bmesh
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    for m in mats: me.materials.append(m)
    if idx is not None:
        for p, k in zip(me.polygons, idx): p.material_index = k
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o

def paint(o, m, test):
    """Pinta con `m` las caras de `o` cuyo centro y normal (del objeto, sin escala) cumplen `test`."""
    o.data.materials.append(m); k = len(o.data.materials) - 1
    for p in o.data.polygons:
        if test(p.center, p.normal): p.material_index = k

def carve(o, cutters, m):
    """Resta los `cutters` de `o` (booleano exacto); lo que queda a la vista del corte lleva `m`."""
    for c in cutters:
        c.data.materials.clear(); c.data.materials.append(m)
        mod = o.modifiers.new("Corte", "BOOLEAN"); mod.operation = "DIFFERENCE"; mod.object = c
        try:
            mod.solver = "EXACT"; mod.material_mode = "TRANSFER"
        except (AttributeError, TypeError):
            pass
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(c, do_unlink=True)

def move_all(objs, M):
    """Lleva un grupo armado con `M` (encima de su propia ubicación). Antes actualiza: si no, lo que se
    giró con rotation_euler trae la matriz vieja y queda suelto (ver spin_all)."""
    bpy.context.view_layer.update()
    for o in objs:
        o.matrix_world = M @ o.matrix_world

def bake_all():
    """Aplica giro y escala de todo: la caja de cada objeto queda alineada con el mundo y el encuadre
    (bounds) no cuenta las esquinas vacías de una caja girada (el pan salía chico y corrido)."""
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes: o.select_set(True)
    if meshes:
        bpy.context.view_layer.objects.active = meshes[0]
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

def ellipsoid(loc, axes, radii, m, seg=12, rings=7):
    """Una bola estirada con sus tres ejes dados (vectores ortonormales) y sus tres radios."""
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=loc, segments=seg, ring_count=rings)
    o = bpy.context.active_object
    R = Matrix((axes[0], axes[1], axes[2])).transposed()
    o.matrix_world = Matrix.Translation(loc) @ R.to_4x4() @ Matrix.Diagonal((*radii, 1.0))
    o.data.materials.append(m); return o

def surface_hit(p, n):
    """El punto (y la normal) de la superficie que se encuentra viniendo desde p + 4n hacia −n."""
    bpy.context.view_layer.update()
    ok, loc, nrm, *_ = bpy.context.scene.ray_cast(bpy.context.evaluated_depsgraph_get(), p + n * 4.0, -n)
    return (loc, nrm) if ok else (p, n)

def stamp(marks, m):
    """Un dibujo estampado sobre lo que está a la vista: cada marca (punto, dirección, largo, ancho) en el
    plano de la pantalla se pega a la superficie como una bola casi chata, apenas hundida."""
    h = Vector((-0.616, -0.788, 0.0)).normalized()   # hacia la cámara, en el suelo (la cámara está en −X −Y)
    hits = [surface_hit(Vector(p), h) for p, _, _, _ in marks]   # todas las superficies antes de pegar la primera
    out = []
    for (p, d, ln, w), (q, n) in zip(marks, hits):
        d = Vector(d); y = (d - n * d.dot(n)).normalized(); x = y.cross(n).normalized()
        out.append(ellipsoid(q - n * 0.006, (x, y, n), (w, ln, 0.014), m, seg=8, rings=5))
    return out

def board(L, W, T, mats, seed, grain=(0.18, 0.44, 0.7, 0.88)):
    """Un tablón aserrado (largo en X, ancho en Y, apoyado en z = 0, centrado). Arriba la veta: franjas
    finas y onduladas pintadas por cara; los cantos y las testas de otro tono. mats = [cara, veta, canto, testa]."""
    import random as _r
    rnd = _r.Random(seed)
    cuts = [0.0]
    for c in grain: cuts += [c - 0.028, c + 0.028]
    cuts.append(1.0)
    R = len(cuts); NL = 16
    ph = [rnd.uniform(0, math.tau) for _ in cuts]; amp = [rnd.uniform(0.03, 0.06) for _ in cuts]
    verts = []
    for z in (T, 0.0):
        for i in range(NL + 1):
            x = -L / 2 + L * i / NL
            for j, c in enumerate(cuts):
                y = -W / 2 + W * c
                if 0 < j < R - 1:   # los dos bordes de cada veta ondulan juntos: la línea no cambia de grueso
                    y += W * amp[(j + 1) // 2] * math.sin(x * 2.4 + ph[(j + 1) // 2])
                verts.append((x, y, z))
    V = lambda i, j, top: (0 if top else (NL + 1) * R) + i * R + j
    faces, idx = [], []
    for i in range(NL):
        for j in range(R - 1):
            faces.append([V(i, j, 1), V(i + 1, j, 1), V(i + 1, j + 1, 1), V(i, j + 1, 1)]); idx.append(1 if j % 2 else 0)
            faces.append([V(i, j + 1, 0), V(i + 1, j + 1, 0), V(i + 1, j, 0), V(i, j, 0)]); idx.append(2)
        for j in (0, R - 1):
            faces.append([V(i, j, 0), V(i + 1, j, 0), V(i + 1, j, 1), V(i, j, 1)]); idx.append(2)
    for i in (0, NL):
        for j in range(R - 1):
            faces.append([V(i, j, 0), V(i, j, 1), V(i, j + 1, 1), V(i, j + 1, 0)]); idx.append(3)
    return mesh_from("Tablon", verts, faces, mats, idx)

def pantile(W, L, th, mats, n=16):
    """Una teja ondulada (la de la referencia): de perfil, un canal ancho y un lomo, extruida a lo largo
    de Y; apoyada en z = 0. mats = [arriba, abajo, canto]."""
    prof = []
    for k in range(n + 1):
        s = k / n
        z = -0.12 * math.sin(math.pi * s / 0.6) if s < 0.6 else 0.16 * math.sin(math.pi * (s - 0.6) / 0.4)
        prof.append((s * W - W / 2, z + 0.12))
    verts = [(x, y, z + dz) for y in (-L / 2, L / 2) for dz in (th, 0.0) for x, z in prof]
    V = lambda e, top, k: (e * 2 + (0 if top else 1)) * (n + 1) + k
    faces, idx = [], []
    for k in range(n):
        faces.append([V(0, 1, k), V(0, 1, k + 1), V(1, 1, k + 1), V(1, 1, k)]); idx.append(0)
        faces.append([V(0, 0, k), V(1, 0, k), V(1, 0, k + 1), V(0, 0, k + 1)]); idx.append(1)
        for e in (0, 1):
            faces.append([V(e, 0, k), V(e, 0, k + 1), V(e, 1, k + 1), V(e, 1, k)]); idx.append(2)
    for k in (0, n):
        faces.append([V(0, 0, k), V(0, 1, k), V(1, 1, k), V(1, 0, k)]); idx.append(2)
    return mesh_from("Teja", verts, faces, mats, idx)

def shoe(mats, L=1.5):
    """Un zapato de cuero de una pieza (el talón en x = 0, la punta en +X): la capellada en secciones
    redondeadas, la suela más oscura, la boca del tobillo y el cordón de cuero que cruza el empeine y
    se anuda del lado +Y. mats = [cuero, suela, boca, cordón]. Devuelve las piezas."""
    leather, sole, mouth, lace = mats
    S = [(-0.03, 0.10, 0.50), (0.0, 0.19, 0.60), (0.08, 0.25, 0.64), (0.2, 0.27, 0.64), (0.33, 0.28, 0.58), (0.48, 0.29, 0.45),
         (0.62, 0.30, 0.36), (0.76, 0.29, 0.31), (0.87, 0.25, 0.27), (0.95, 0.17, 0.21), (1.0, 0.06, 0.12)]   # (s, medio ancho, alto)
    n = 12; z0 = 0.08
    verts, faces = [], []
    for s, w, h in S:
        for k in range(n + 1):
            a = math.pi * k / n
            c, sn = math.cos(a), math.sin(a)
            verts.append((s * L, w * math.copysign(abs(c) ** 0.7, c), z0 + h * abs(sn) ** 0.6))
    m = len(S)
    for i in range(m - 1):
        for k in range(n):
            a, b = i * (n + 1) + k, (i + 1) * (n + 1) + k
            faces.append([a, b, b + 1, a + 1])
    faces.append([k for k in range(n + 1)])                                   # el talón
    faces.append([(m - 1) * (n + 1) + k for k in range(n + 1)][::-1])         # la punta
    faces.append([i * (n + 1) for i in range(m)][::-1] + [i * (n + 1) + n for i in range(m)])   # la planta
    parts = [mesh_from("Capellada", verts, faces, [leather])]
    out = [(s * L, w * 1.1) for s, w, h in S]
    pts = [(x, -y) for x, y in out] + [(x, y) for x, y in reversed(out)]
    parts.append(prism_up(pts, 0.0, z0 + 0.03, sole, "Suela"))
    parts.append(blob(1.0, (0.16 * L, 0.0, z0 + 0.6), mouth, scale=(0.2 * L, 0.18, 0.06)))   # la boca del tobillo
    xl = 0.34 * L   # el cordón: una vuelta por el empeine y el nudo del lado +Y, con dos puntas cortas
    for k in range(10):
        a0, a1 = math.pi * k / 10, math.pi * (k + 1) / 10
        p0 = (xl, 0.3 * math.cos(a0), z0 + 0.6 * math.sin(a0) ** 0.6 + 0.01)
        p1 = (xl, 0.3 * math.cos(a1), z0 + 0.6 * math.sin(a1) ** 0.6 + 0.01)
        parts.append(rod(p0, p1, 0.04, lace, 5))
    knot = Vector((xl, 0.31, z0 + 0.34))
    parts.append(blob(0.07, tuple(knot), lace))
    for sg in (-1, 1):
        parts.append(rod(knot, knot + Vector((sg * 0.1, 0.04, -0.22)), 0.035, lace, 5))
    return parts

def build_crafts(t):
    import random as _r
    rnd = _r.Random(29)
    if t == "planks":           # dos tablones lado a lado y uno cruzado encima, madera clara recién aserrada, con la veta
        tones = [((0.80, 0.55, 0.28), (0.44, 0.25, 0.09), (0.62, 0.40, 0.19), (0.90, 0.69, 0.42)),
                 ((0.76, 0.51, 0.26), (0.42, 0.24, 0.09), (0.58, 0.37, 0.18), (0.87, 0.66, 0.39)),
                 ((0.84, 0.59, 0.31), (0.46, 0.27, 0.10), (0.66, 0.43, 0.21), (0.92, 0.71, 0.44))]
        T = 0.22; W = 0.66
        base = math.radians(-8)
        nrm = Vector((-math.sin(base), math.cos(base), 0))
        for k, (off, z, rz) in enumerate(((-0.34, 0.0, 0.0), (0.34, 0.0, 2.0), (0.0, T, 36.0))):
            c = tones[k]
            o = board(2.2, W, T, [mat("Tabla%d_%d" % (k, q), c[q]) for q in range(4)], seed=k + 1)
            p = nrm * off
            o.location = (p.x, p.y, z); o.rotation_euler = (0, 0, base + math.radians(rz))
    elif t == "tiles":          # dos tejas onduladas de barro cocido, rojas, una montada sobre la otra
        parts = []
        for k, (dx, dy, dz) in enumerate(((0.0, 0.0, 0.0), (0.82, -0.32, 0.07))):
            top = (0.56, 0.12, 0.035) if k == 0 else (0.62, 0.15, 0.045)
            ms = [mat("Teja%d" % k, top), mat("Teja%d_Abajo" % k, (0.36, 0.09, 0.03)), mat("Teja%d_Canto" % k, (0.46, 0.12, 0.04))]
            o = pantile(1.0, 1.7, 0.08, ms)
            o.location = (dx, dy, dz); parts.append(o)
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action="DESELECT")
        for o in parts: o.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        j = bpy.context.active_object
        # acostadas, inclinadas hacia la cámara sobre el eje que ella ve de costado (como los caminos):
        # se ve la cara de arriba con el canal y el lomo, y en la punta de adelante el perfil ondulado
        side = Vector((math.cos(math.radians(-38)), math.sin(math.radians(-38)), 0.0))
        j.rotation_mode = "QUATERNION"
        j.rotation_quaternion = (Matrix.Rotation(math.radians(30), 4, side) @ Matrix.Rotation(math.radians(-62), 4, "Z")).to_quaternion()
    elif t == "clay":           # un montón de arcilla rojiza, facetado, con dos jorobas y caras de tono variado; dos terrones al pie
        clay = mat("Arcilla", (0.50, 0.16, 0.06), rough=0.6); dark = mat("Arcilla_Osc", (0.37, 0.11, 0.04), rough=0.6)
        light = mat("Arcilla_Clara", (0.60, 0.23, 0.10), rough=0.6)
        def heap(r, loc, sc, seed):
            g = _r.Random(seed)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=loc)
            o = bpy.context.active_object
            for v in o.data.vertices:
                if v.co.z < 0: v.co.z = 0.0; continue   # apoyado: la mitad de abajo, chata
                v.co.x *= g.uniform(0.86, 1.1); v.co.y *= g.uniform(0.86, 1.1); v.co.z *= g.uniform(0.82, 1.08)
            o.scale = sc; o.data.materials.append(clay)
            tone = lambda c: (math.sin(c.x * 12.9898 + c.y * 78.233 + c.z * 37.719) * 43758.5453) % 1.0
            paint(o, dark, lambda c, nrm: c.z > 0.01 and tone(c) < 0.28)
            paint(o, light, lambda c, nrm: c.z > 0.01 and tone(c) > 0.86 and nrm.z > 0.3)
            return o
        heap(1.0, (0.0, 0.0, 0.0), (1.25, 1.1, 0.8), 4)          # la loma
        heap(0.55, (-0.42, -0.28, 0.18), (1.0, 0.95, 0.75), 9)  # una joroba baja adelante a la izquierda
        heap(0.6, (0.3, 0.32, 0.42), (1.0, 1.0, 0.95), 13)      # y la cumbre, atrás a la derecha
        for (x, y, rr) in ((-1.3, -0.62, 0.24), (0.62, -1.08, 0.18)):   # los terrones sueltos
            rock(rr, (x, y, rr * 0.55), clay, squash=0.62, seed=int(rr * 100))
    elif t == "flour":          # la bolsa de arpillera abierta, alta y de boca angosta, el borde doblado y la harina en copete;
                                # la espiga estampada. Alta y angosta a propósito: la bolsa de sal es baja y de boca ancha
        jute = mat("Arpillera_Harina", (0.56, 0.46, 0.31)); rim = mat("Borde_Harina", (0.45, 0.36, 0.23))
        white = mat("Harina", (0.99, 0.99, 0.97)); ink = mat("Estampa", (0.28, 0.19, 0.10))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.9, location=(0, 0, 0.0), segments=16, ring_count=10)
        o = bpy.context.active_object
        for v in o.data.vertices:
            if v.co.z < -0.58: v.co.z = -0.58 + (v.co.z + 0.58) * 0.25          # chata abajo, apoyada
            if v.co.z > 0.2:                                                    # se cierra hacia la boca
                f = min(1.0, (v.co.z - 0.2) / 0.7); v.co.x *= 1 - 0.42 * f; v.co.y *= 1 - 0.42 * f
            if v.co.z > 0.64: v.co.z = 0.64
        o.scale = (0.94, 0.9, 1.34); o.location = (0, 0, 0.77); o.data.materials.append(jute)
        top = 0.64 * 1.34 + 0.77
        bpy.ops.mesh.primitive_torus_add(major_radius=0.44, minor_radius=0.13, major_segments=14, minor_segments=6, location=(0, 0, top))
        r = bpy.context.active_object; r.data.materials.append(rim)            # el borde de la tela, doblado para afuera
        for v in r.data.vertices: v.co.z += 0.06 * math.sin(math.atan2(v.co.y, v.co.x) * 4 + 0.5)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, top + 0.02), segments=14, ring_count=8)
        h = bpy.context.active_object; h.data.materials.append(white)          # el copete de harina
        for v in h.data.vertices:
            if v.co.z < 0: v.co.z *= 0.2
            else: v.co.z = v.co.z ** 1.5 + 0.08 * math.sin(math.atan2(v.co.y, v.co.x) * 3) * v.co.z
        h.scale = (0.46, 0.44, 0.5)
        # la espiga estampada en la tela, de frente a la cámara: el tallo y los granos en V
        right = Vector((0.788, -0.616, 0.0))
        P = lambda s, z: (right.x * s, right.y * s, z)
        up = (0, 0, 1)
        marks = [(P(0.0, 0.7), up, 0.34, 0.03)]
        for k, z in enumerate((0.64, 0.8, 0.96)):
            for sg in (-1, 1):
                d = tuple(Vector((0, 0, 1)) * 0.8 + right * (sg * 0.6))
                marks.append((P(sg * 0.1, z), d, 0.1, 0.05))
        marks.append((P(0.0, 1.09), up, 0.1, 0.045))
        stamp(marks, ink)
    elif t == "bread":          # una hogaza alargada dorada con tres cortes al sesgo (la de la referencia)
        crust = mat("Corteza_Pan", (0.86, 0.52, 0.16)); toast = mat("Tostado", (0.70, 0.38, 0.10)); crumb = mat("Miga", (0.98, 0.88, 0.62))
        under = mat("Base_Pan", (0.62, 0.32, 0.09))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, 0), segments=20, ring_count=12)
        o = bpy.context.active_object
        for v in o.data.vertices:
            if v.co.z < -0.4: v.co.z = -0.4 + (v.co.z + 0.4) * 0.2
        o.data.materials.append(crust)
        paint(o, toast, lambda c, nrm: c.z > 0.62)
        paint(o, under, lambda c, nrm: c.z < -0.25)
        sc = (1.5, 0.8, 0.66)
        o.scale = sc; o.location = (0, 0, 0.4 * sc[2])
        spots = []
        for cx in (-0.62, 0.0, 0.62):   # los cortes: cruzan el lomo al sesgo
            p = Vector((cx * sc[0], 0.0, 0.0))
            q, n = surface_hit(p, Vector((0, 0, 1)))
            spots.append(q)
        cs = [box((0.24, 1.05, 0.5), (q.x, q.y, q.z + 0.25 - 0.12), crumb, rot=(0, 0, math.radians(58))) for q in spots]
        carve(o, cs, crumb)
    elif t == "cloth":          # el lino: tres paños doblados en pila, los bordes del doblez redondeados
        tones = [(0.66, 0.58, 0.42), (0.62, 0.54, 0.39), (0.69, 0.61, 0.45)]   # el render los aclara: así salen crudos, no blancos
        z = 0.0
        for k, (th, dx, dy, rz) in enumerate(((0.2, 0.0, 0.0, 0.0), (0.18, 0.05, -0.04, 3.5), (0.18, -0.03, 0.03, -2.5))):
            o = box((1.75, 1.45, th), (dx, dy, z + th / 2), mat("Lino%d" % k, tones[k]), rot=(0, 0, math.radians(rz)))
            bpy.ops.object.select_all(action="DESELECT")
            bpy.context.view_layer.objects.active = o; o.select_set(True)
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)   # el bisel, en medidas de verdad
            bev = o.modifiers.new("Doblez", "BEVEL"); bev.width = th * 0.48; bev.segments = 4
            bpy.ops.object.modifier_apply(modifier="Doblez")
            z += th
    elif t == "clothes":        # la túnica de lino crudo: mangas cortas, cuello con abertura y el cinto de cuero anudado con las puntas colgando
        linen = mat("Tunica", (0.64, 0.55, 0.39)); collar = mat("Cuello", (0.50, 0.41, 0.27)); slit = mat("Abertura", (0.30, 0.20, 0.10))
        belt = mat("Cinto", (0.40, 0.22, 0.09)); belt_d = mat("Nudo", (0.30, 0.16, 0.06))
        parts = []
        body = [(-0.24, 1.02), (-0.6, 0.97), (-0.52, 0.44), (-0.72, -1.0), (0.72, -1.0), (0.52, 0.44), (0.6, 0.97), (0.24, 1.02),
                (0.12, 0.94), (0.0, 0.91), (-0.12, 0.94)]
        parts.append(plate(body, -0.06, 0.06, linen, "Cuerpo"))
        for sg in (-1, 1):   # las mangas, cortas y anchas
            sl = [(sg * 0.5, 0.98), (sg * 1.1, 0.74), (sg * 0.93, 0.3), (sg * 0.5, 0.46)]
            parts.append(plate(sl if sg < 0 else sl[::-1], -0.05, 0.05, linen, "Manga"))
        ring = [(-0.26, 1.03), (-0.12, 0.95), (0.0, 0.92), (0.12, 0.95), (0.26, 1.03), (0.16, 1.03), (0.08, 0.99), (0.0, 0.98), (-0.08, 0.99), (-0.16, 1.03)]
        parts.append(plate(ring[::-1], -0.085, -0.045, collar, "Cuello"))
        parts.append(plate([(-0.025, 0.93), (0.025, 0.93), (0.02, 0.68), (-0.02, 0.68)], -0.09, -0.05, slit, "Abertura"))
        parts.append(plate([(-0.62, -0.04), (0.63, -0.04), (0.64, -0.21), (-0.63, -0.21)], -0.11, -0.04, belt, "Cinto"))
        parts.append(blob(1.0, (0.02, -0.13, -0.125), belt_d, scale=(0.14, 0.07, 0.12)))   # el nudo
        parts.append(plate([(-0.04, -0.15), (0.06, -0.15), (-0.03, -0.62), (-0.13, -0.6)], -0.13, -0.09, belt, "Punta1"))
        parts.append(plate([(0.02, -0.15), (0.11, -0.15), (0.2, -0.55), (0.1, -0.57)], -0.12, -0.08, belt, "Punta2"))
        facing_camera(parts)
    elif t == "shoes":          # el par de zapatos de cuero, las puntas hacia la izquierda, con el cordón de cuero al empeine
        ms = [mat("Cuero_Zapato", (0.46, 0.26, 0.11)), mat("Suela", (0.17, 0.10, 0.05)), mat("Boca", (0.10, 0.06, 0.03)), mat("Cordon", (0.24, 0.13, 0.05))]
        ms2 = [mat("Cuero_Zapato2", (0.40, 0.22, 0.09))] + ms[1:]
        move_all(shoe(ms2), Matrix.Translation((0.62, 0.62, 0)) @ Matrix.Rotation(math.radians(176), 4, "Z"))
        move_all(shoe(ms), Matrix.Translation((0.88, -0.08, 0)) @ Matrix.Rotation(math.radians(168), 4, "Z"))
    bake_all()

def figure(x, y, tunic, skin=(0.78, 0.58, 0.42), h=1.0):
    cone(0.42 * h, 1.3 * h, (x, y, 0.65 * h), mat("Tunica%.2f" % tunic[0], tunic), verts=10)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.26 * h, location=(x, y, 1.45 * h), segments=12, ring_count=8)
    bpy.context.active_object.data.materials.append(mat("Piel", skin))

def build_stat(t):
    """Íconos de estado de la barra de arriba."""
    dark = mat("Oscura", (0.13, 0.08, 0.05)); iron = mat("Hierro", (0.55, 0.56, 0.60), rough=0.35)
    if t == "population":
        figure(-0.65, 0.2, (0.20, 0.32, 0.50)); figure(0.65, 0.2, (0.55, 0.22, 0.14)); figure(0.0, -0.25, (0.38, 0.45, 0.22), h=1.12)
    elif t == "houses":
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "hut.glb"))
    elif t == "homeless":
        cloth = mat("Lona", (0.70, 0.62, 0.46))
        bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1.2, radius2=0.0, depth=1.9, location=(-0.3, 0, 0.95))
        o = bpy.context.active_object; o.rotation_euler = (0, 0, math.radians(45)); o.data.materials.append(cloth)
        for k in range(5):
            a = k * math.tau / 5
            box((0.5, 0.08, 0.08), (0.95 + math.cos(a) * 0.15, 0.4 + math.sin(a) * 0.15, 0.08), dark, rot=(0, 0, a))
        cone(0.28, 0.75, (0.95, 0.4, 0.42), emissive("Fuego", (1.0, 0.55, 0.12), 4.0), verts=6)
    elif t == "morale":
        mug = mat("Jarra", (0.45, 0.28, 0.14))
        cyl(0.55, 1.1, (0, 0, 0.55), mug, verts=16)
        for z in (0.2, 0.9): torus(0.56, 0.04, (0, 0, z), dark)
        torus(0.32, 0.08, (0.6, 0, 0.6), mug, rot=(math.radians(90), 0, 0))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.56, location=(0, 0, 1.12)); o = bpy.context.active_object
        o.scale = (1.0, 1.0, 0.45); o.data.materials.append(mat("Espuma", (0.95, 0.92, 0.82)))
    elif t == "sword":
        # el escudo de frente a la cámara (vista 3/4 desde el frente-derecha)
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.75, depth=0.12, location=(-0.25, 0.15, 0.9), rotation=(math.radians(90), 0, math.radians(-38)))
        bpy.context.active_object.data.materials.append(mat("Escudo", (0.15, 0.27, 0.42)))
        torus(0.73, 0.05, (-0.25, 0.10, 0.9), iron, rot=(math.radians(90), 0, math.radians(-38)))
        box((0.18, 0.04, 1.4), (-0.27, 0.06, 0.9), mat("Franja", (0.80, 0.52, 0.16)), rot=(0, 0, math.radians(-38)))
        box((0.12, 0.05, 1.8), (0.25, -0.05, 1.05), iron, rot=(0, math.radians(-35), 0))
        box((0.55, 0.1, 0.1), (0.0, -0.05, 0.55), mat("Guarda", (0.70, 0.52, 0.22)), rot=(0, math.radians(-35), 0))
        box((0.09, 0.09, 0.4), (-0.15, -0.05, 0.33), dark, rot=(0, math.radians(-35), 0))
    elif t == "clock":
        glass = mat("Vidrio", (0.75, 0.85, 0.90), rough=0.1); sand = mat("Arena", (0.90, 0.72, 0.38)); wood = mat("Madera", (0.40, 0.25, 0.12))
        cone(0.45, 0.8, (0, 0, 1.25), glass, verts=12).rotation_euler = (math.radians(180), 0, 0)
        cone(0.45, 0.8, (0, 0, 0.55), glass, verts=12)
        cone(0.32, 0.4, (0, 0, 0.35), sand, verts=12)
        for z in (0.1, 1.7): cyl(0.6, 0.15, (0, 0, z), wood, verts=12)
        for k in range(3):
            a = k * math.tau / 3
            cyl(0.05, 1.6, (math.cos(a) * 0.52, math.sin(a) * 0.52, 0.9), wood, verts=6)
    elif t == "season_0":       # primavera: flores en una rama
        twig = mat("Rama", (0.30, 0.20, 0.12))
        cyl(0.05, 1.8, (0, 0, 0.9), twig, rot=(0, math.radians(20), 0), verts=6)
        for i, (x, z) in enumerate([(0.15, 1.6), (-0.3, 1.1), (0.4, 0.8)]):
            for k in range(5):
                a = k * math.tau / 5
                bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=(x + math.cos(a) * 0.16, -0.1, z + math.sin(a) * 0.16))
                bpy.context.active_object.data.materials.append(mat("Petalo", (0.95, 0.72, 0.80)))
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.08, location=(x, -0.2, z)); bpy.context.active_object.data.materials.append(mat("Centro", (0.95, 0.80, 0.25)))
    elif t == "season_1":       # verano: sol
        sun = emissive("Sol", (1.0, 0.78, 0.25), 2.5)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6, location=(0, 0, 1.0)); bpy.context.active_object.data.materials.append(sun)
        for k in range(10):
            a = k * math.tau / 10
            c = cone(0.14, 0.45, (math.cos(a) * 0.95, 0, 1.0 + math.sin(a) * 0.95), sun, verts=4)
            c.rotation_euler = (0, -a + math.pi / 2, 0)
    elif t == "season_2":       # otoño: una hoja con nervaduras, naranja rojiza
        leaf = mat("Hoja", (0.82, 0.32, 0.08)); vein = mat("Nervio", (0.55, 0.18, 0.05))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.8, location=(0, 0, 1.05), segments=20, ring_count=12)
        o = bpy.context.active_object; o.scale = (0.62, 0.08, 1.0); o.rotation_euler = (0, math.radians(-25), 0)
        o.data.materials.append(leaf)
        box((0.05, 0.05, 1.7), (0.05, -0.08, 1.0), vein, rot=(0, math.radians(-25), 0))
        for k in range(4):
            for sgn in (-1, 1):
                box((0.5, 0.03, 0.03), (0.05 + sgn * 0.18 - k * 0.12 * 0.4, -0.09, 0.55 + k * 0.3), vein, rot=(0, math.radians(-25 + sgn * 35), 0))
        cyl(0.04, 0.6, (0.45, -0.05, 0.1), mat("Tallo", (0.45, 0.20, 0.08)), rot=(0, math.radians(-25), 0), verts=6)
    elif t == "season_3":       # invierno: copo de nieve
        ice = mat("Hielo", (0.78, 0.90, 1.0), rough=0.2)
        for k in range(3):
            box((0.12, 0.08, 2.0), (0, 0, 1.0), ice, rot=(0, math.radians(60 * k), 0))
        for k in range(6):
            a = math.radians(60 * k)
            for sgn in (-1, 1):
                box((0.07, 0.06, 0.45), (math.sin(a) * 0.6 + math.sin(a + sgn * 0.7) * 0.15, 0, 1.0 + math.cos(a) * 0.6 + math.cos(a + sgn * 0.7) * 0.15), ice, rot=(0, a + sgn * math.radians(40), 0))

def build_need(t):
    """Íconos de las necesidades del aldeano (panel lateral)."""
    dark = mat("Oscura", (0.13, 0.08, 0.05))
    if t == "health":
        red = mat("Corazon", (0.72, 0.12, 0.10), rough=0.4)
        for x in (-0.38, 0.38):
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.55, location=(x, 0, 1.15), segments=20, ring_count=12)
            bpy.context.active_object.data.materials.append(red)
        bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.88, radius2=0.0, depth=1.25, location=(0, 0, 0.55), rotation=(math.radians(180), 0, 0))
        o = bpy.context.active_object; o.scale = (1.06, 0.62, 1.0); o.data.materials.append(red)
    elif t == "energy":
        # luna creciente (descanso): esfera aplastada menos otra esfera, con dos estrellas
        moon = emissive("Luna", (0.96, 0.86, 0.52), 0.6)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, 1.0), segments=32, ring_count=16)
        o = bpy.context.active_object; o.scale = (1.0, 0.32, 1.0); o.data.materials.append(moon)
        bpy.ops.object.shade_smooth()
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.86, location=(0.46, 0, 1.22), segments=32, ring_count=16)
        cut = bpy.context.active_object; cut.scale = (1.0, 0.6, 1.0)
        mod = o.modifiers.new("Corte", "BOOLEAN"); mod.operation = "DIFFERENCE"; mod.object = cut
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bpy.ops.object.modifier_apply(modifier="Corte")
        bpy.data.objects.remove(cut, do_unlink=True)
        o.rotation_euler = (0, 0, math.radians(-38))
        star = emissive("Estrella", (1.0, 0.93, 0.62), 2.0)
        for (x, z, r) in ((0.78, 1.72, 0.15), (1.02, 1.18, 0.10)):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r, location=(x, -0.2, z))
            bpy.context.active_object.data.materials.append(star)
    elif t == "hunger":
        build_resource("bread")
    elif t == "thirst":
        # gota de agua: una esfera estirada hacia arriba y afinada en punta
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, 0), segments=32, ring_count=20)
        o = bpy.context.active_object
        for v in o.data.vertices:
            z = v.co.z
            if z > 0:
                k = 1.0 - z * 0.62
                v.co.x *= k; v.co.y *= k; v.co.z = z * 1.75
        o.location = (0, 0, 1.0)
        bpy.ops.object.shade_smooth()
        o.data.materials.append(mat("Agua", (0.16, 0.46, 0.80), rough=0.12))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.16, location=(-0.42, -0.85, 1.35), segments=12, ring_count=8)
        h = bpy.context.active_object; h.scale = (0.7, 0.5, 1.3)
        h.data.materials.append(emissive("Brillo", (0.85, 0.94, 1.0), 1.2))
    elif t == "happiness":
        build_stat("morale")
    elif t == "warmth":    # el calor: el mismo fuego del hogar (11a); antes un cono emisivo que salía pálido
        build_resource("fire")
    elif t == "male":
        figure(0, 0, (0.20, 0.32, 0.55), h=1.3)
        torus(0.25, 0.05, (0, 0, 0.95), mat("Cinto", (0.30, 0.18, 0.08)))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.36, location=(0, 0.05, 2.02), segments=12, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.0, 1.0, 0.55); o.data.materials.append(mat("Gorro", (0.36, 0.22, 0.11)))
    elif t == "female":
        bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.70, radius2=0.16, depth=1.7, location=(0, 0, 0.85))
        bpy.context.active_object.data.materials.append(mat("Vestido", (0.66, 0.20, 0.16)))
        torus(0.26, 0.05, (0, 0, 1.15), mat("Delantal", (0.90, 0.86, 0.76)))
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.34, location=(0, 0, 1.92), segments=12, ring_count=8)
        bpy.context.active_object.data.materials.append(mat("Piel", (0.78, 0.58, 0.42)))
        # pañuelo atrás y arriba de la cabeza: la cara queda a la vista
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.38, location=(0.06, 0.16, 2.02), segments=12, ring_count=8)
        o = bpy.context.active_object; o.scale = (1.0, 0.9, 0.85); o.data.materials.append(mat("Panuelo", (0.95, 0.93, 0.87)))

NEEDS = ["health", "energy", "hunger", "thirst", "happiness", "warmth", "male", "female"]

STATS = ["population", "houses", "homeless", "morale", "sword", "clock", "season_0", "season_1", "season_2", "season_3"]

WEATHER = ["w_despejado", "w_lluvia", "w_tormenta", "w_nevada", "w_niebla", "w_helada", "w_vendaval", "w_sequia"]
RESOURCES = ["axe", "hammer", "demolish", "padlock", "ledger", "cane", "pine", "basket", "sack", "firewood", "fire", "cold", "rod", "rot", "salt_sack", "rake", "warning", "bell", "bed", "heart", "wood", "stone", "charcoal", "planks", "iron_ore", "gold_ore", "iron_ingot", "gold_ingot",
             "water", "berries", "apple", "raw_meat", "smoked_meat", "smoked_fish", "food", "bread", "vegetable", "fish", "biscuit", "cheese", "salted_fish",
             "stew", "pine_seed", "oak_seed", "birch_seed", "hide", "leather", "tools", "flour",
             "wheat_grain", "salt", "sal_de_luz", "whale_oil", "herbs", "gold", "eggs", "milk", "bow", "arrows"]

def load_model(t):
    if t.startswith("need_"):
        build_need(t[5:]); return
    if t.startswith("boat_"):
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "boats", t[5:] + ".glb")); return
    if t.startswith("stat_"):
        build_stat(t[5:]); return
    if t.startswith("res_"):
        build_resource(t[4:]); return
    if t.startswith("cat_"):
        build_category(t); return
    if t == "empalizada":   # 7-dic: un módulo de troncos con su poste en la punta (la empalizada se arma de esos)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "empalizada_tramo.glb"))
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "empalizada_poste.glb"))
        for o in bpy.context.selected_objects:
            if o.parent is None: o.location.x += 1.05
        return
    if t == "mercado":   # 7-dic: el mercado se dibuja con el puesto de verduras lleno (toldo a rayas, cajones adelante)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "puesto_verduras.glb"))
        return
    path = os.path.join(MODELS, ICON_MODEL.get(t, t) + ".glb")
    if os.path.exists(path):
        bpy.ops.import_scene.gltf(filepath=path)
        for o in list(bpy.context.scene.objects):   # el edificio terminado: sin la escalera ni las tablas de la obra (salmar_obras.py "Andamio")
            if o.name.startswith("Andamio"): bpy.data.objects.remove(o, do_unlink=True)
    else:
        build_fallback(t)

def bounds():
    lo = Vector((1e9, 1e9, 1e9)); hi = Vector((-1e9, -1e9, -1e9))
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    return lo, hi

# Vista por tipo. "verts": el encuadre se ajusta a los vértices proyectados y no a las 8 esquinas de la
# caja: los talleres de la fase 14 traen su parche de tierra y, con la caja, los bajos o con el montón en
# una esquina (cantera, barrero, horno) quedaban chicos en el disco. az/el giran la vista 3/4 para que
# se vea lo que dice qué es (el horno de la panadería, el muñeco del sastre, los zapatos colgados).
RADIO_VERTS = 0.76   # hasta dónde llena el disco un encuadre "verts" (el pergamino llega a 0.84)
VISTA = {
    "molino": {"fit": "verts"},
    "panaderia": {"fit": "verts", "az": -20},                    # el horno al costado, a la vista
    "tejedor": {"fit": "verts", "az": -20},                      # el telar de frente bajo el alero
    "sastre": {"fit": "verts", "az": -20, "el": 18},             # el frente: la mesa con la tela y el muñeco
    "zapatero": {"fit": "verts", "az": -20, "el": 18},           # el frente: el cuero colgado y los zapatos
    "aserradero": {"fit": "verts", "el": 16},                   # más bajo: el tronco y la sierra bajo el techo
    "horno_tejas": {"fit": "verts"}, "cantera": {"fit": "verts"},
    "barrero": {"fit": "verts", "az": -20, "quitar": ["Tierra_Osc"]},   # sin el parche: el pozo de arcilla
    "casa": {"fit": "verts"}, "casa_piedra": {"fit": "verts"},
    "almacen": {"fit": "verts", "el": 24},                       # 5.35: de frente, se ve lo guardado en los estantes
    "ahumadero": {"fit": "verts", "az": -30, "el": 16},          # bajo: el hastial abierto, el fuego y los pescados bajo el alero
    "carbonera": {"fit": "verts", "az": -30, "el": 22, "ocultar": ["Etapa_vacia", "Etapa_cono", "Etapa_abierta"]},   # 7-dic: el montículo tapado, el de la referencia
    "gallinero": {"fit": "verts", "az": -25, "el": 26},          # 7-dic: el gallinerito en patas con su patio
    "corral_cabras": {"fit": "verts", "az": -30, "el": 26},      # 7-dic: la cerca, el alero y la quesería
    "horno_metales": {"fit": "verts", "az": -25, "el": 20},      # 7-dic: el horno de barro con la boca prendida y los fuelles
    "mina_hierro": {"fit": "verts", "az": -25, "el": 26, "ocultar": ["Yuyos"]},   # 7-dic: la mina con la herrumbre, sin los yuyos de agotada
    "arqueria": {"fit": "verts", "az": -28, "el": 22},          # 7-dic: el alero con el estante de duelas y el banco
    "empalizada": {"fit": "verts", "az": -32, "el": 16},        # 7-dic: los troncos aguzados con sus puntales y el poste
    "porton": {"fit": "verts", "az": -22, "el": 12},            # 7-dic: el portón cerrado, de frente
    "mercado": {"fit": "verts", "az": -30, "el": 20, "quitar": ["Tierra"]},   # 7-dic: el puesto de verduras, sin el parche de tierra
    "res_demolish": {"az": -8, "el": 12},
    "res_padlock": {"az": -14, "el": 14},
    "res_ledger": {"az": -20, "el": 48},
    "res_cane": {"az": -5, "el": 10},                        # 8-dic: casi de frente, como el medallón de la referencia
}

def quitar_materiales(nombres):
    """Borra las caras con esos materiales (el parche de tierra de un taller que es casi todo suelo)."""
    import bmesh
    for o in bpy.context.scene.objects:
        if o.type != "MESH": continue
        idx = {i for i, m in enumerate(o.data.materials) if m and m.name in nombres}
        if not idx: continue
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in idx], context="FACES")
        bm.to_mesh(o.data); bm.free(); o.data.update()

def setup_render(t):
    scene = bpy.context.scene
    vista = VISTA.get(t, {})
    if vista.get("quitar"):
        quitar_materiales(vista["quitar"]); bpy.context.view_layer.update()
    for nombre in vista.get("ocultar", []):   # las otras etapas de un modelo que las trae todas (la carbonera, 7-dic)
        o = bpy.data.objects.get(nombre)
        if o: bpy.data.objects.remove(o, do_unlink=True)
    if vista.get("ocultar"): bpy.context.view_layer.update()
    lo, hi = bounds()
    center = (lo + hi) * 0.5
    # Vista 3/4 desde el frente-derecha y un poco arriba. glTF importa con Y arriba
    # convertido a Z arriba: el frente de los modelos (−Y en el kit) queda en −Y.
    az, el = math.radians(vista.get("az", -38)), math.radians(vista.get("el", 28))
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    cam = bpy.data.cameras.new("Cam"); cam.type = "ORTHO"
    co = bpy.data.objects.new("Cam", cam); scene.collection.objects.link(co)
    co.location = center + d * 60.0
    co.rotation_euler = (center - co.location).to_track_quat("-Z", "Y").to_euler()
    # Encuadre: proyectar las 8 esquinas al plano de la cámara (o todos los vértices, con "verts")
    bpy.context.view_layer.update()
    inv = co.matrix_world.inverted()
    xs, ys = [], []
    if vista.get("fit") == "verts":
        pts = []
        for o in scene.objects:
            if o.type != "MESH" or not len(o.data.vertices): continue
            m = inv @ o.matrix_world
            v = np.empty(len(o.data.vertices) * 3, dtype=np.float32)
            o.data.vertices.foreach_get("co", v)
            pts.append((v.reshape(-1, 3) @ np.array(m.to_3x3(), dtype=np.float32).T + np.array(m.translation, dtype=np.float32))[:, :2])
        P = np.concatenate(pts)
        xs = [float(P[:, 0].min()), float(P[:, 0].max())]; ys = [float(P[:, 1].min()), float(P[:, 1].max())]
    else:
        for x in (lo.x, hi.x):
            for y in (lo.y, hi.y):
                for z in (lo.z, hi.z):
                    p = inv @ Vector((x, y, z)); xs.append(p.x); ys.append(p.y)
    w = max(xs) - min(xs); h = max(ys) - min(ys)
    cam.ortho_scale = max(w, h) * 1.08
    if vista.get("fit") == "verts":
        # Que el edificio llene el disco hasta RADIO_VERTS, sea cuadrado o chato: el menor encuadre en que
        # todos los vértices caen en ese círculo (centrado donde fit_building deja el centro del disco,
        # un poco arriba del centro del render) y dentro del cuadro del render.
        lado = int(SIZE * 0.76)
        sube = (SIZE / 2 - ((SIZE - lado) // 2 - int(SIZE * 0.03) + lado / 2)) / lado
        radio = RADIO_VERTS * (SIZE / 2) / lado
        cx, cy = (xs[0] + xs[1]) / 2, (ys[0] + ys[1]) / 2
        def cabe(s):
            r = np.sqrt((P[:, 0] - cx) ** 2 + (P[:, 1] - (cy + sube * s)) ** 2).max()
            return r <= radio * s and max(w, h) * 1.08 <= s
        a, b = max(w, h) * 1.08, max(w, h) * 3
        for _ in range(40):
            if cabe((a + b) / 2): b = (a + b) / 2
            else: a = (a + b) / 2
        cam.ortho_scale = b
    co.location += co.matrix_world.to_3x3() @ Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, 0))
    scene.camera = co
    # Luz: sol cálido de frente-izquierda, relleno frío del cielo
    sun = bpy.data.lights.new("Sol", "SUN"); sun.energy = 4.2; sun.angle = math.radians(6)
    sun.color = (1.0, 0.90, 0.76)
    so = bpy.data.objects.new("Sol", sun); scene.collection.objects.link(so)
    so.rotation_euler = (math.radians(50), 0, math.radians(-60))
    world = bpy.data.worlds.new("W"); scene.world = world; world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.60, 0.68, 1); bg.inputs["Strength"].default_value = 0.9
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = eng; break
        except TypeError:
            continue
    try:
        if t.startswith("res_") or t.startswith("stat_") or t.startswith("need_") or t.startswith("boat_"):
            # Recursos: color estándar, más saturado (a 20 px el AgX los dejaba pálidos)
            scene.view_settings.view_transform = "Standard"; scene.view_settings.look = "None"
            scene.view_settings.exposure = -0.35
        else:
            scene.view_settings.view_transform = "AgX"; scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    scene.render.film_transparent = True
    scene.render.resolution_x = RENDER; scene.render.resolution_y = RENDER
    scene.render.image_settings.file_format = "PNG"; scene.render.image_settings.color_mode = "RGBA"
    # Trazo de tinta (Freestyle)
    try:
        scene.render.use_freestyle = True
        scene.render.line_thickness_mode = "ABSOLUTE"
        scene.render.line_thickness = 2.0
        vl = scene.view_layers[0]
        vl.use_freestyle = True
        fs = vl.freestyle_settings
        fs.crease_angle = math.radians(140)
        ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Tinta")
        if ls.linestyle is None:
            ls.linestyle = bpy.data.linestyles.new("Tinta")
        ls.select_by_visibility = True
        ls.select_silhouette = True; ls.select_border = True; ls.select_crease = True
        ls.linestyle.color = (0.10, 0.07, 0.04)
        ls.linestyle.thickness = 2.0
        ls.linestyle.alpha = 0.85
    except Exception as e:
        print("SIN_FREESTYLE", e)

# ── Composición del medallón (numpy) ────────────────────────────────────────

def load_rgba(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(img)
    return a   # filas de abajo hacia arriba (como Blender)

def downsample(a, f):
    h, w, c = a.shape
    return a.reshape(h // f, f, w // f, f, c).mean(axis=(1, 3))

def blur(a, r):
    """Desenfoque de caja separable, tres pasadas (casi gaussiano)."""
    out = a.copy()
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0)] * out.ndim; pad[axis] = (r, r)
            p = np.pad(out, pad, mode="edge")
            c = np.cumsum(p, axis=axis)
            zero_shape = list(c.shape); zero_shape[axis] = 1
            c = np.concatenate([np.zeros(zero_shape, dtype=c.dtype), c], axis=axis)
            n = out.shape[axis]
            hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
            lo = np.take(c, np.arange(0, n), axis=axis)
            out = (hi - lo) / (2 * r + 1)
    return out

def noise(shape, scale, seed):
    rng = np.random.default_rng(seed)
    n = rng.random((shape[0] // scale + 2, shape[1] // scale + 2)).astype(np.float32)
    n = np.kron(n, np.ones((scale, scale), dtype=np.float32))[:shape[0], :shape[1]]
    return blur(n, max(scale // 2, 1))

def medallion(building, seed):
    S = SIZE
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = cy = (S - 1) / 2.0
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (S / 2.0)
    out = np.zeros((S, S, 4), dtype=np.float32)
    # Pergamino: más claro al centro, viñeta hacia el borde, textura de papel
    paper = noise((S, S), 6, seed) * 0.6 + noise((S, S), 24, seed + 1) * 0.4
    base = np.array([0.83, 0.75, 0.58]); edge = np.array([0.58, 0.47, 0.32])
    t = np.clip((r / 0.84) ** 2.2, 0, 1)[..., None]
    col = base * (1 - t) + edge * t
    col = col * (0.92 + paper[..., None] * 0.16)
    inner = (r <= 0.84).astype(np.float32)
    # Aro de madera oscura con veta y filetes de bronce
    grain = 0.5 + 0.5 * np.sin(np.arctan2(yy - cy, xx - cx) * 40 + noise((S, S), 8, seed + 2) * 6)
    wood = np.array([0.23, 0.14, 0.08]) * (0.85 + grain[..., None] * 0.25)
    ring = ((r > 0.84) & (r <= 0.985)).astype(np.float32)
    bronze = np.array([0.70, 0.53, 0.27])
    fil = ((np.abs(r - 0.855) < 0.012) | (np.abs(r - 0.972) < 0.011)).astype(np.float32)
    rgb = col * inner[..., None] + wood * ring[..., None]
    rgb = rgb * (1 - fil[..., None]) + bronze * fil[..., None]
    # Sombra interior del aro sobre el pergamino
    shade = np.clip((r - 0.70) / 0.14, 0, 1) * inner
    rgb = rgb * (1 - shade[..., None] * 0.22)
    alpha = np.clip((0.99 - r) * S / 2.0, 0, 1)        # borde exterior suave
    # El edificio: ajustado al disco, con sombra suave y llevado un poco al sepia
    b = building
    lum = (b[..., 0] * 0.3 + b[..., 1] * 0.59 + b[..., 2] * 0.11)[..., None]
    sepia = np.concatenate([lum * 1.07, lum * 0.95, lum * 0.78], axis=2)
    b_rgb = b[..., :3] * 0.82 + sepia * 0.18
    b_a = b[..., 3:4]
    # Sombra: el alfa desplazado hacia abajo-derecha y desenfocado
    sh = blur(np.roll(np.roll(b_a[..., 0], -int(S * 0.025), axis=0), int(S * 0.02), axis=1), 4)[..., None]
    sh = sh * inner[..., None] * 0.45
    rgb = rgb * (1 - sh) + np.array([0.22, 0.15, 0.08]) * sh
    rgb = rgb * (1 - b_a) + b_rgb * b_a
    out[..., :3] = np.clip(rgb, 0, 1)
    out[..., 3] = alpha
    return out

def fit_building(render_rgba):
    """Achica el render al 76 % del disco y lo centra un poco hacia abajo."""
    S = SIZE
    small = downsample(render_rgba, RENDER // S)          # 512 → 256 con promedio (antialias)
    # premultiplicar para escalar sin halos
    pm = small.copy(); pm[..., :3] *= pm[..., 3:4]
    target = int(S * 0.76)
    idx = (np.arange(target) * (S / target)).astype(int)
    scaled = pm[idx][:, idx]
    canvas = np.zeros((S, S, 4), dtype=np.float32)
    off_x = (S - target) // 2
    off_y = (S - target) // 2 - int(S * 0.03)              # filas de abajo hacia arriba: − baja
    canvas[off_y:off_y + target, off_x:off_x + target] = scaled
    a = canvas[..., 3:4]
    canvas[..., :3] = np.where(a > 1e-4, canvas[..., :3] / np.maximum(a, 1e-4), 0)
    return canvas

def fit_card(render_rgba):
    """El render para la tarjeta del menú: más grande que en el medallón (no hay aro) y un poco hacia abajo."""
    S = SIZE
    small = downsample(render_rgba, RENDER // S)
    pm = small.copy(); pm[..., :3] *= pm[..., 3:4]
    target = int(S * 0.92)
    idx = (np.arange(target) * (S / target)).astype(int)
    scaled = pm[idx][:, idx]
    canvas = np.zeros((S, S, 4), dtype=np.float32)
    off = (S - target) // 2
    off_y = off - int(S * 0.02)
    canvas[off_y:off_y + target, off:off + target] = scaled
    a = canvas[..., 3:4]
    canvas[..., :3] = np.where(a > 1e-4, canvas[..., :3] / np.maximum(a, 1e-4), 0)
    return canvas

def card(building, seed):
    """El retrato de una tarjeta del menú de construir (8-dic, panel 4 de docs/referencias/menu_construir/
    menu_construir_1.jpg): el edificio sobre un cuadrado de pergamino claro con viñeta suave y esquinas redondeadas,
    sin el aro del medallón (el marco lo pone la tarjeta)."""
    S = SIZE
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    nx = xx / (S - 1) * 2 - 1; ny = yy / (S - 1) * 2 - 1
    r = np.sqrt(nx ** 2 + ny ** 2)
    paper = noise((S, S), 6, seed) * 0.6 + noise((S, S), 24, seed + 1) * 0.4
    base = np.array([0.90, 0.83, 0.66]); edge = np.array([0.74, 0.62, 0.43])
    t = np.clip((r / 1.35) ** 2.0, 0, 1)[..., None]
    rgb = (base * (1 - t) + edge * t) * (0.93 + paper[..., None] * 0.14)
    rad = 0.09 * S   # las esquinas redondeadas
    qx = np.maximum(np.abs(xx - (S - 1) / 2) - ((S - 1) / 2 - rad), 0); qy = np.maximum(np.abs(yy - (S - 1) / 2) - ((S - 1) / 2 - rad), 0)
    alpha = np.clip(rad - np.sqrt(qx ** 2 + qy ** 2) + 0.5, 0, 1)
    b = building
    lum = (b[..., 0] * 0.3 + b[..., 1] * 0.59 + b[..., 2] * 0.11)[..., None]
    sepia = np.concatenate([lum * 1.07, lum * 0.95, lum * 0.78], axis=2)
    b_rgb = b[..., :3] * 0.86 + sepia * 0.14
    b_a = b[..., 3:4]
    sh = blur(np.roll(np.roll(b_a[..., 0], -int(S * 0.025), axis=0), int(S * 0.02), axis=1), 4)[..., None] * 0.4
    rgb = rgb * (1 - sh) + np.array([0.25, 0.17, 0.09]) * sh
    rgb = rgb * (1 - b_a) + b_rgb * b_a
    out = np.zeros((S, S, 4), dtype=np.float32)
    out[..., :3] = np.clip(rgb, 0, 1)
    out[..., 3] = alpha
    return out

def item_icon(render_rgba):
    """Ícono chico de recurso: el objeto al 88 % con una sombra suave, sin fondo."""
    S = SIZE
    small = downsample(render_rgba, RENDER // S)
    pm = small.copy(); pm[..., :3] *= pm[..., 3:4]
    target = int(S * 0.88)
    idx = (np.arange(target) * (S / target)).astype(int)
    scaled = pm[idx][:, idx]
    canvas = np.zeros((S, S, 4), dtype=np.float32)
    o = (S - target) // 2
    canvas[o:o + target, o:o + target] = scaled
    a = canvas[..., 3]
    rgb = np.where(a[..., None] > 1e-4, canvas[..., :3] / np.maximum(a[..., None], 1e-4), 0)
    # Contorno oscuro alrededor (alfa dilatado): se lee sobre cualquier fondo
    dil = np.clip(blur(a, 3) * 4.0, 0, 1)
    ring = np.clip(dil - a, 0, 1) * 0.92
    ink = np.array([0.09, 0.06, 0.035])
    sh = blur(np.roll(np.roll(dil, -int(S * 0.03), axis=0), int(S * 0.02), axis=1), 3) * 0.45
    out = np.zeros((S, S, 4), dtype=np.float32)
    # capas de abajo hacia arriba: sombra, contorno, objeto
    col = np.zeros((S, S, 3), dtype=np.float32); al = np.zeros((S, S), dtype=np.float32)
    for layer_rgb, layer_a in ((np.broadcast_to(ink, col.shape), sh), (np.broadcast_to(ink, col.shape), ring), (rgb, a)):
        col = layer_rgb * layer_a[..., None] + col * (1 - layer_a[..., None])
        al = layer_a + al * (1 - layer_a)
    out[..., :3] = np.where(al[..., None] > 1e-4, col / np.maximum(al[..., None], 1e-4), 0)
    out[..., 3] = al
    return out

def save_rgba(a, path):
    S = a.shape[0]
    img = bpy.data.images.new("icono", S, S, alpha=True)
    img.pixels[:] = a.astype(np.float32).ravel()
    img.filepath_raw = path; img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

# ── Principal ───────────────────────────────────────────────────────────────

CATS = ["cat_resources", "cat_storage", "cat_defense", "cat_naval"]
## Las tarjetas del menú de construir (8-dic): cada edificio del juego, con su modelo (los que se llaman distinto)
CARD_TYPES = ["choza", "recolectora", "cazador", "pescador", "granja", "molino", "panaderia", "gallinero", "corral_cabras", "salina",
              "saladero", "ahumadero", "lenador", "lenera", "aserradero", "cantera", "barrero", "horno_tejas", "carbonera", "mina_hierro",
              "horno_metales", "curtiduria", "tejedor", "sastre", "zapatero", "deposito", "almacen", "granero", "mercado", "corral",
              "ayuntamiento", "pozo", "curandera", "campana", "cementerio", "fosa", "arqueria", "torre_vigia", "empalizada", "porton"]
CARD_MODEL = {"pozo": "pozo_aldea", "fosa": "fosa_comun", "ayuntamiento": "ayuntamiento_1"}   # el ayuntamiento se pone como casa comunal
## Los medallones con otro modelo (8-dic): el del ayuntamiento es el del nivel 3, como el panel 11 de
## docs/referencias/ayuntamiento/ayuntamiento_1.jpg; cada nivel tiene además el suyo (ayuntamiento_1 … _5) para su ficha.
ICON_MODEL = {"ayuntamiento": "ayuntamiento_3"}
# Fase 14: los talleres nuevos y las casas de nivel 2 y 3 (para la ficha de la casa), desde sus modelos
FASE14 = ["molino", "panaderia", "tejedor", "sastre", "zapatero", "aserradero", "horno_tejas",
          "cantera", "barrero", "casa", "casa_piedra"]
if WHICH == "all": targets = TYPES + CATS
elif WHICH == "fase14": targets = FASE14
elif WHICH == "cats": targets = CATS
elif WHICH == "menu": targets = MENU_CATS
elif WHICH == "tarjetas": targets = ["card_" + c for c in CARD_TYPES]
elif WHICH.startswith("tarjeta:"): targets = ["card_" + WHICH[8:]]
elif WHICH == "ayuntamiento": targets = ["ayuntamiento"] + ["ayuntamiento_%d" % n for n in range(1, 6)]   # el retrato aparte (tarjeta:ayuntamiento): sale con el mismo nombre
elif WHICH == "recursos": targets = ["res_" + r for r in RESOURCES + FARMING + LOGISTICS + LIFE + ROADS + [c for c in CRAFTS if c not in RESOURCES]]
elif WHICH == "talleres": targets = ["res_" + r for r in CRAFTS]
elif WHICH == "siembra": targets = ["res_" + r for r in FARMING]
elif WHICH == "logistica": targets = ["res_" + r for r in LOGISTICS]
elif WHICH == "vida": targets = ["res_" + r for r in LIFE]
elif WHICH == "caminos": targets = ["res_" + r for r in ROADS]
elif WHICH == "clima": targets = ["res_" + r for r in WEATHER]
elif WHICH == "estado": targets = ["stat_" + r for r in STATS]
elif WHICH == "necesidades": targets = ["need_" + r for r in NEEDS]
elif WHICH == "barcos": targets = ["boat_merchant_boat", "boat_warship"]
else: targets = [WHICH]
for i, t in enumerate(targets):
    reset()
    if t.startswith("card_"):   # la tarjeta: el modelo del edificio, con la vista de su medallón
        name = t[5:]
        load_model(CARD_MODEL.get(name, name))
        setup_render(name)
    else:
        load_model(t)
        setup_render(t)
    raw = os.path.join(OUT, "_raw_" + t + ".png")
    bpy.context.scene.render.filepath = raw
    bpy.ops.render.render(write_still=True)
    a = load_rgba(raw)
    os.remove(raw)
    if t.startswith("card_"):
        save_rgba(card(fit_card(a), seed=11 + i), os.path.join(OUT, t[5:] + ".png"))
    elif t.startswith("res_"):
        save_rgba(item_icon(a), os.path.join(OUT, "icon_%s_resource.png" % t[4:]))
    elif t.startswith("stat_"):
        save_rgba(item_icon(a), os.path.join(OUT, "icon_%s.png" % t[5:]))
    elif t.startswith("need_") or t.startswith("boat_"):
        save_rgba(item_icon(a), os.path.join(OUT, "icon_%s.png" % t[5:]))
    else:
        icon = medallion(fit_building(a), seed=11 + i)
        save_rgba(icon, os.path.join(OUT, t + ".png"))
    print("ICONO", t)
print("ICONOS_LISTOS")
