"""
═══════════════════════════════════════════════════════════════════
  gen_palisade_gate.py — Puerta de empalizada medieval con animación
  
  TÉCNICAS (idénticas a gen_palisade.py):
  1. Vertex Colors con AO falso (oscuro abajo, claro arriba)
  2. Flat Shading (sin smooth, cada cara plana)
  3. Troncos pentagonales (chunky low-poly)
  4. Paleta cálida cohesiva (arena, madera, ocre)
  5. Sin micro-detalles
  
  ESTRUCTURA:
  - 2 postes fijos (marco izquierdo y derecho, más gruesos)
  - Travesaño superior fijo (dintel)
  - 2 hojas de puerta (izquierda y derecha) que GIRAN para abrir/cerrar
  - Animación: "open" y "close" (rotación de las hojas en Y)
  
  Ancho total del hueco: ~2.0m (mismo que una sección de empalizada)
  Las hojas giran hacia adentro (eje Y en el borde exterior de cada hoja)
  
  Ejecutar en Blender: File > Scripting > Open > Run Script
═══════════════════════════════════════════════════════════════════
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector

random.seed(77)

# ══════════════════════════════════════════════════════════
#  LIMPIEZA
# ══════════════════════════════════════════════════════════

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
for mesh in list(bpy.data.meshes):
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)
for mat in list(bpy.data.materials):
    if mat.users == 0:
        bpy.data.materials.remove(mat)
for action in list(bpy.data.actions):
    if action.users == 0:
        bpy.data.actions.remove(action)

collection = bpy.data.collections.get("Collection")

# ══════════════════════════════════════════════════════════
#  CONSTANTES
# ══════════════════════════════════════════════════════════

GATE_WIDTH = 2.4          # Ancho total del hueco de la puerta
POST_RADIUS = 0.20        # Radio de los postes del marco (más gruesos)
POST_HEIGHT = 2.8         # Altura de los postes
POST_SIDES = 6            # Hexagonal
TIP_HEIGHT = 0.55         # Punta de los postes
LINTEL_HEIGHT = 2.5       # Altura del dintel (travesaño superior)
LINTEL_BEAM_H = 0.14      # Alto del dintel
LINTEL_BEAM_D = 0.14      # Profundidad del dintel

DOOR_HEIGHT = 2.2          # Altura de cada hoja de puerta
DOOR_HALF_W = GATE_WIDTH / 2.0 - POST_RADIUS  # Ancho de cada hoja
DOOR_LOGS = 5              # Troncos por hoja (verticales)
DOOR_LOG_SIDES = 5         # Pentagonal
DOOR_LOG_RADIUS = 0.09     # Radio de tronco de puerta
DOOR_BEAM_HEIGHTS = [0.5, 1.4]  # Travesaños horizontales en cada hoja

# ══════════════════════════════════════════════════════════
#  PALETA DE COLORES (misma que gen_palisade.py)
# ══════════════════════════════════════════════════════════

WOOD_COLORS = [
    (0.55, 0.40, 0.22),
    (0.50, 0.36, 0.20),
    (0.58, 0.43, 0.25),
    (0.52, 0.38, 0.21),
    (0.48, 0.35, 0.19),
]

AO_BOTTOM = 0.55
AO_MID = 0.85
AO_TOP = 1.0
AO_TIP = 1.10

COLOR_POST = (0.50, 0.36, 0.20)
COLOR_TIP = (0.65, 0.52, 0.30)
COLOR_BEAM = (0.42, 0.30, 0.16)
COLOR_STRUT = (0.46, 0.33, 0.18)
COLOR_SHADOW = (0.32, 0.22, 0.12)
COLOR_DIRT = (0.35, 0.25, 0.14)
COLOR_LINTEL = (0.40, 0.28, 0.14)
COLOR_HINGE = (0.30, 0.20, 0.10)

# ══════════════════════════════════════════════════════════
#  MATERIAL
# ══════════════════════════════════════════════════════════

def create_vertex_color_material(name="PalisadeGate_VertexColor"):
    mat = bpy.data.materials.new(name)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    for node in nodes:
        nodes.remove(node)
    output = nodes.new('ShaderNodeOutputMaterial')
    output.location = (400, 0)
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = 0.92
    bsdf.inputs["Specular IOR Level"].default_value = 0.08
    vc_node = nodes.new('ShaderNodeVertexColor')
    vc_node.location = (-200, 0)
    vc_node.layer_name = "Col"
    links.new(vc_node.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
    return mat

mat_main = create_vertex_color_material()

# ══════════════════════════════════════════════════════════
#  HELPERS
# ══════════════════════════════════════════════════════════

def apply_ao_color(base_color, height_01, is_shadow=False):
    if height_01 < 0.3:
        ao = AO_BOTTOM + (AO_MID - AO_BOTTOM) * (height_01 / 0.3)
    elif height_01 < 0.8:
        ao = AO_MID + (AO_TOP - AO_MID) * ((height_01 - 0.3) / 0.5)
    else:
        ao = AO_TOP + (AO_TIP - AO_TOP) * ((height_01 - 0.8) / 0.2)
    if is_shadow:
        ao *= 0.75
    ao *= random.uniform(0.93, 1.07)
    return (
        min(base_color[0] * ao, 1.0),
        min(base_color[1] * ao, 1.0),
        min(base_color[2] * ao, 1.0),
        1.0
    )


def set_face_color(bm, face, color_rgba):
    color_layer = bm.loops.layers.color.active
    if not color_layer:
        color_layer = bm.loops.layers.color.new("Col")
    for loop in face.loops:
        loop[color_layer] = color_rgba


def create_colored_mesh(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat_main)
    for poly in mesh.polygons:
        poly.use_smooth = False
    collection.objects.link(obj)
    return obj


def make_hex_post(cx, cy, radius, height, n_sides, base_color, name_prefix, tip_height=0.0):
    """Crear un poste hexagonal/pentagonal con vertex colors y AO."""
    objects = []
    
    # Tronco
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    n_rings = 6
    rings = []
    for seg in range(n_rings):
        t = seg / (n_rings - 1)
        z = t * height
        r = radius * (1.0 - t * 0.10)
        r += random.uniform(-0.005, 0.005)
        ring_verts = []
        for i in range(n_sides):
            angle = (2 * math.pi * i / n_sides) + random.uniform(-0.04, 0.04)
            ri = r + random.uniform(-0.004, 0.004)
            x = cx + ri * math.cos(angle)
            y = cy + ri * math.sin(angle)
            v = bm.verts.new((x, y, z))
            ring_verts.append(v)
        rings.append(ring_verts)
    
    bm.verts.ensure_lookup_table()
    
    for seg in range(n_rings - 1):
        t_bot = seg / (n_rings - 1)
        t_top = (seg + 1) / (n_rings - 1)
        h_avg = (t_bot + t_top) / 2.0
        for i in range(n_sides):
            ni = (i + 1) % n_sides
            v1 = rings[seg][i]
            v2 = rings[seg][ni]
            v3 = rings[seg + 1][ni]
            v4 = rings[seg + 1][i]
            face = bm.faces.new([v1, v2, v3, v4])
            face_center_y = (v1.co.y + v2.co.y + v3.co.y + v4.co.y) / 4.0
            is_shadow = face_center_y < 0
            color = apply_ao_color(base_color, h_avg, is_shadow=is_shadow)
            set_face_color(bm, face, color)
    
    # Tapa inferior
    try:
        face = bm.faces.new(rings[0][::-1])
        color = apply_ao_color(base_color, 0.0, is_shadow=True)
        set_face_color(bm, face, color)
    except:
        pass
    
    obj = create_colored_mesh(f"{name_prefix}_Trunk", bm)
    objects.append(obj)
    
    # Punta si tip_height > 0
    if tip_height > 0:
        bm_tip = bmesh.new()
        cl_tip = bm_tip.loops.layers.color.new("Col")
        
        r_tip = radius * 0.88
        base_verts = []
        for i in range(n_sides):
            angle = 2 * math.pi * i / n_sides + random.uniform(-0.03, 0.03)
            ri = r_tip + random.uniform(-0.003, 0.003)
            x = cx + ri * math.cos(angle)
            y = cy + ri * math.sin(angle)
            v = bm_tip.verts.new((x, y, height))
            base_verts.append(v)
        
        tip_x = cx + random.uniform(-0.01, 0.01)
        tip_y = cy + random.uniform(-0.01, 0.01)
        tip = bm_tip.verts.new((tip_x, tip_y, height + tip_height))
        
        bm_tip.verts.ensure_lookup_table()
        
        for i in range(n_sides):
            ni = (i + 1) % n_sides
            face = bm_tip.faces.new([base_verts[i], base_verts[ni], tip])
            face_angle = (2 * math.pi * (i + 0.5) / n_sides)
            is_front = math.sin(face_angle) > 0
            ao = 1.05 if is_front else 0.85
            color = (
                min(COLOR_TIP[0] * ao + random.uniform(-0.03, 0.03), 1.0),
                min(COLOR_TIP[1] * ao + random.uniform(-0.02, 0.02), 1.0),
                min(COLOR_TIP[2] * ao + random.uniform(-0.02, 0.02), 1.0),
                1.0
            )
            set_face_color(bm_tip, face, color)
        
        obj_tip = create_colored_mesh(f"{name_prefix}_Tip", bm_tip)
        objects.append(obj_tip)
    
    return objects


def make_box(cx, cy, cz, w, h, d, base_color, name, ao_height=0.5):
    """Crear una caja con vertex colors."""
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    
    hw, hh, hd = w/2, h/2, d/2
    verts = []
    for sz in [0, 1]:
        for sy in [0, 1]:
            for sx in [0, 1]:
                vx = cx - hw + sx * w
                vy = cy - hd + sy * d
                vz = cz - hh + sz * h
                verts.append(bm.verts.new((vx, vy, vz)))
    
    bm.verts.ensure_lookup_table()
    
    face_defs = [
        ([0,1,3,2], True),   # Abajo
        ([4,5,7,6], False),  # Arriba
        ([0,1,5,4], False),  # Frente
        ([2,3,7,6], True),   # Atrás (shadow)
        ([0,2,6,4], False),  # Izquierda
        ([1,3,7,5], False),  # Derecha
    ]
    
    for fi, is_shadow in face_defs:
        try:
            face = bm.faces.new([verts[j] for j in fi])
            color = apply_ao_color(base_color, ao_height, is_shadow=is_shadow)
            set_face_color(bm, face, color)
        except:
            pass
    
    obj = create_colored_mesh(name, bm)
    return obj


# ══════════════════════════════════════════════════════════
#  1. POSTES DEL MARCO (fijos, más gruesos que los de la empalizada)
# ══════════════════════════════════════════════════════════

print("🏗️  Generando puerta de empalizada...")

frame_objects = []

# Poste izquierdo (X negativo)
left_x = -GATE_WIDTH / 2.0
left_objs = make_hex_post(left_x, 0, POST_RADIUS, POST_HEIGHT, POST_SIDES, COLOR_POST, "FrameL", TIP_HEIGHT)
frame_objects.extend(left_objs)

# Poste derecho (X positivo)
right_x = GATE_WIDTH / 2.0
right_objs = make_hex_post(right_x, 0, POST_RADIUS, POST_HEIGHT, POST_SIDES, COLOR_POST, "FrameR", TIP_HEIGHT)
frame_objects.extend(right_objs)

# ── Dintel (travesaño superior que une los dos postes) ──
lintel = make_box(
    0, -0.02, LINTEL_HEIGHT,
    GATE_WIDTH + POST_RADIUS * 2, LINTEL_BEAM_H, LINTEL_BEAM_D,
    COLOR_LINTEL, "Lintel", ao_height=0.85
)
frame_objects.append(lintel)

# ── Refuerzo diagonal en cada poste (contrafuertes pequeños) ──
for side in [-1, 1]:
    sx = side * GATE_WIDTH / 2.0
    
    bm_strut = bmesh.new()
    cl_s = bm_strut.loops.layers.color.new("Col")
    
    strut_w = 0.05
    top_y = -0.20
    top_z = LINTEL_HEIGHT - 0.1
    bot_y = top_y - 0.6
    bot_z = 0.0
    
    dir_y = bot_y - top_y
    dir_z = bot_z - top_z
    d_len = math.sqrt(dir_y*dir_y + dir_z*dir_z)
    perp_y = -dir_z / d_len
    perp_z = dir_y / d_len
    
    verts = []
    for end in [0, 1]:
        cy_v = top_y + dir_y * end
        cz_v = top_z + dir_z * end
        for py_sign in [-1, 1]:
            for px_sign in [-1, 1]:
                vx = sx + px_sign * strut_w
                vy = cy_v + py_sign * perp_y * strut_w
                vz = cz_v + py_sign * perp_z * strut_w
                verts.append(bm_strut.verts.new((vx, vy, vz)))
    
    bm_strut.verts.ensure_lookup_table()
    
    for fi in [[0,1,3,2], [4,5,7,6], [0,1,5,4], [2,3,7,6], [0,2,6,4], [1,3,7,5]]:
        try:
            face = bm_strut.faces.new([verts[j] for j in fi])
            color = apply_ao_color(COLOR_STRUT, 0.6, is_shadow=True)
            set_face_color(bm_strut, face, color)
        except:
            pass
    
    obj_strut = create_colored_mesh(f"FrameStrut_{'L' if side < 0 else 'R'}", bm_strut)
    frame_objects.append(obj_strut)

# ── Base de tierra ──
base_obj = make_box(0, 0, 0.05, GATE_WIDTH + 0.6, 0.10, 0.50, COLOR_DIRT, "DirtBase", ao_height=0.0)
frame_objects.append(base_obj)

# ── Unir todos los objetos del marco en un solo mesh ──
print(f"📦 Uniendo marco ({len(frame_objects)} objetos)...")
bpy.ops.object.select_all(action='DESELECT')
for obj in frame_objects:
    if obj and obj.name in bpy.data.objects:
        obj.select_set(True)

bpy.context.view_layer.objects.active = frame_objects[0]
bpy.ops.object.join()
frame_mesh = bpy.context.active_object
frame_mesh.name = "GateFrame"
for poly in frame_mesh.data.polygons:
    poly.use_smooth = False
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)


# ══════════════════════════════════════════════════════════
#  2. HOJAS DE PUERTA — cada una gira sobre su borde exterior
# ══════════════════════════════════════════════════════════

def create_door_leaf(side, name_suffix):
    """Crear una hoja de puerta.
    side: -1 = izquierda, +1 = derecha
    El origin (punto de pivote) se coloca en el borde exterior de la hoja,
    que es donde está la bisagra (junto al poste).
    """
    objects = []
    
    # La hoja se crea centrada en X=0 y luego moveremos el origin
    hinge_x = side * GATE_WIDTH / 2.0  # Posición de la bisagra
    
    # Dimensiones de la hoja
    leaf_w = DOOR_HALF_W
    log_spacing = leaf_w / (DOOR_LOGS - 1)
    
    # Crear troncos verticales
    for i in range(DOOR_LOGS):
        local_x = i * log_spacing  # Posición local (0 a leaf_w)
        world_x = hinge_x + side * (-local_x if side > 0 else local_x)
        # Para la hoja izquierda: hinge en X negativo, troncos van hacia +X
        # Para la hoja derecha: hinge en X positivo, troncos van hacia -X
        if side < 0:
            world_x = hinge_x + local_x
        else:
            world_x = hinge_x - local_x
        
        h_var = random.uniform(-0.06, 0.06)
        r_var = random.uniform(-0.008, 0.008)
        rot_z = random.uniform(-0.03, 0.03)
        
        log_h = DOOR_HEIGHT + h_var
        log_r = DOOR_LOG_RADIUS + r_var
        top_r = log_r * 0.88
        
        wood_color = WOOD_COLORS[i % len(WOOD_COLORS)]
        wood_color = (
            wood_color[0] + random.uniform(-0.03, 0.03),
            wood_color[1] + random.uniform(-0.02, 0.02),
            wood_color[2] + random.uniform(-0.02, 0.02),
        )
        
        bm = bmesh.new()
        color_layer = bm.loops.layers.color.new("Col")
        
        n_rings = 4
        rings = []
        for ring_idx in range(n_rings):
            t = ring_idx / (n_rings - 1)
            z = t * log_h + 0.05  # Ligeramente sobre el suelo
            r = log_r + (top_r - log_r) * t
            r += random.uniform(-0.003, 0.003)
            
            ring_verts = []
            for s in range(DOOR_LOG_SIDES):
                angle = (2 * math.pi * s / DOOR_LOG_SIDES) + rot_z + random.uniform(-0.04, 0.04)
                ri = r + random.uniform(-0.003, 0.003)
                vx = world_x + ri * math.cos(angle)
                vy = ri * math.sin(angle)
                v = bm.verts.new((vx, vy, z))
                ring_verts.append(v)
            rings.append(ring_verts)
        
        bm.verts.ensure_lookup_table()
        
        for ring_idx in range(n_rings - 1):
            t_bottom = ring_idx / (n_rings - 1)
            t_top = (ring_idx + 1) / (n_rings - 1)
            for s in range(DOOR_LOG_SIDES):
                ns = (s + 1) % DOOR_LOG_SIDES
                v1 = rings[ring_idx][s]
                v2 = rings[ring_idx][ns]
                v3 = rings[ring_idx + 1][ns]
                v4 = rings[ring_idx + 1][s]
                face = bm.faces.new([v1, v2, v3, v4])
                face_center_y = (v1.co.y + v2.co.y + v3.co.y + v4.co.y) / 4.0
                is_shadow = face_center_y < 0
                h_avg = (t_bottom + t_top) / 2.0
                color = apply_ao_color(wood_color, h_avg, is_shadow=is_shadow)
                set_face_color(bm, face, color)
        
        # Tapa inferior
        try:
            face = bm.faces.new(rings[0][::-1])
            color = apply_ao_color(wood_color, 0.0, is_shadow=True)
            set_face_color(bm, face, color)
        except:
            pass
        
        obj = create_colored_mesh(f"DoorLog_{name_suffix}_{i}", bm)
        objects.append(obj)
    
    # Travesaños horizontales de la hoja
    for b_idx, beam_z in enumerate(DOOR_BEAM_HEIGHTS):
        beam_cx = (hinge_x + (hinge_x + side * (-leaf_w if side > 0 else leaf_w))) / 2.0
        if side < 0:
            beam_cx = hinge_x + leaf_w / 2.0
        else:
            beam_cx = hinge_x - leaf_w / 2.0
        
        obj = make_box(
            beam_cx, -0.06, beam_z,
            leaf_w + 0.04, 0.08, 0.10,
            COLOR_BEAM, f"DoorBeam_{name_suffix}_{b_idx}",
            ao_height=beam_z / (DOOR_HEIGHT + 0.5)
        )
        objects.append(obj)
    
    # Diagonal decorativa (refuerzo en Z)
    bm_diag = bmesh.new()
    cl_d = bm_diag.loops.layers.color.new("Col")
    
    diag_w = 0.04
    
    if side < 0:
        start_x = hinge_x + 0.02
        end_x = hinge_x + leaf_w - 0.02
    else:
        start_x = hinge_x - 0.02
        end_x = hinge_x - leaf_w + 0.02
    
    diag_verts = []
    for end_pt in [0, 1]:
        dx = start_x + (end_x - start_x) * end_pt
        dz = 0.15 + (DOOR_HEIGHT - 0.3) * end_pt
        for py in [-1, 1]:
            for pw in [-1, 1]:
                vx = dx + pw * diag_w
                vy = -0.06 + py * 0.03
                vz = dz
                diag_verts.append(bm_diag.verts.new((vx, vy, vz)))
    
    bm_diag.verts.ensure_lookup_table()
    for fi in [[0,1,3,2], [4,5,7,6], [0,1,5,4], [2,3,7,6], [0,2,6,4], [1,3,7,5]]:
        try:
            face = bm_diag.faces.new([diag_verts[j] for j in fi])
            color = apply_ao_color(COLOR_STRUT, 0.5, is_shadow=True)
            set_face_color(bm_diag, face, color)
        except:
            pass
    
    obj_diag = create_colored_mesh(f"DoorDiag_{name_suffix}", bm_diag)
    objects.append(obj_diag)
    
    # Bisagras decorativas (2 pequeños bloques)
    for hz in [0.4, 1.6]:
        obj_hinge = make_box(
            hinge_x, 0.0, hz,
            0.08, 0.06, 0.18,
            COLOR_HINGE, f"Hinge_{name_suffix}_{hz:.0f}",
            ao_height=hz / DOOR_HEIGHT
        )
        objects.append(obj_hinge)
    
    # ── Unir todos los objetos de esta hoja ──
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        if obj and obj.name in bpy.data.objects:
            obj.select_set(True)
    
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    
    door_leaf = bpy.context.active_object
    door_leaf.name = f"DoorLeaf_{name_suffix}"
    
    for poly in door_leaf.data.polygons:
        poly.use_smooth = False
    
    # ── MOVER ORIGIN al punto de bisagra (borde donde está el poste) ──
    # El origin debe estar en la posición de la bisagra (hinge_x, 0, 0)
    # para que la rotación sea correcta
    cursor_save = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = (hinge_x, 0, 0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = cursor_save
    
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    
    return door_leaf


print("🚪 Generando hojas de puerta...")
door_left = create_door_leaf(-1, "Left")
door_right = create_door_leaf(1, "Right")


# ══════════════════════════════════════════════════════════
#  3. NO ARMATURE — Las hojas son objetos separados con pivote en bisagra
#     La animación se hará desde Godot con Tween (rotar Node3D)
# ══════════════════════════════════════════════════════════

print("✅ Hojas con pivote en bisagra — sin armature")
print(f"   DoorLeaf_Left origin: ({door_left.location.x:.2f}, {door_left.location.y:.2f}, {door_left.location.z:.2f})")
print(f"   DoorLeaf_Right origin: ({door_right.location.x:.2f}, {door_right.location.y:.2f}, {door_right.location.z:.2f})")


# ══════════════════════════════════════════════════════════
#  4. EXPORTAR — Sin armature, objetos separados simples
# ══════════════════════════════════════════════════════════

print("📦 Exportando...")

# Seleccionar todo para exportar
bpy.ops.object.select_all(action='SELECT')

output = r"C:\Users\bryan\Documents\My Games\mg\assets\buildings\palisade_gate.glb"

bpy.ops.export_scene.gltf(
    filepath=output,
    export_format='GLB',
    use_selection=True,
    export_apply=True,   # Aplicar transforms (no hay armature)
    export_materials='EXPORT',
    export_vertex_color='ACTIVE',
    export_animations=False,  # Sin animaciones — se hacen desde Godot
    export_skins=False,       # Sin skinning
)

print(f"✅ Palisade Gate exportado: {output}")
print(f"   Objetos: GateFrame, DoorLeaf_Left, DoorLeaf_Right")
print(f"   Sin armature — animación por Tween en Godot")
print(f"   🎨 Vertex Colors + Flat Shading")

