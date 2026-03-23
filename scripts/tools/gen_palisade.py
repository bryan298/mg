"""
═══════════════════════════════════════════════════════════════════
  gen_palisade.py — Empalizada medieval estilo low-poly con vertex colors
  
  TÉCNICAS USADAS (como las imágenes de referencia):
  1. Vertex Colors con AO falso (oscuro abajo, claro arriba)
  2. Flat Shading (sin smooth, cada cara plana)
  3. Troncos cuadrados/pentagonales (chunky low-poly)
  4. Paleta cálida cohesiva (arena, madera, ocre)
  5. Travesaños rectangulares gruesos
  6. Contrafuertes diagonales traseros prominentes
  7. Sin micro-detalles (sin cuerdas, clavos, musgo)
  
  Sección de 2m de ancho.
  Ejecutar en Blender: File > Scripting > Open > Run Script
═══════════════════════════════════════════════════════════════════
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Color

random.seed(42)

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

collection = bpy.data.collections.get("Collection")

# ══════════════════════════════════════════════════════════
#  CONSTANTES
# ══════════════════════════════════════════════════════════

SECTION_W = 2.0          # Ancho total de la sección
NUM_LOGS = 10            # Troncos por sección (denso pero legible)
LOG_SPACING = SECTION_W / (NUM_LOGS - 1)
WALL_H = 2.3             # Altura del muro
TIP_H = 0.65             # Altura de las puntas (más prominentes)
BASE_R = 0.12            # Radio base de los troncos (más gruesos)
LOG_SIDES = 5            # Lados por tronco (pentagonal = más chunky/low-poly)
BEAM_HEIGHTS = [0.5, 1.5]  # Alturas de travesaños
STRUT_COUNT = 2          # Contrafuertes traseros

# ══════════════════════════════════════════════════════════
#  PALETA DE COLORES (vertex colors)
#  Inspirada en las imágenes de referencia:
#  - Tonos cálidos arena/madera/ocre
#  - AO falso: oscuro en base/uniones, claro en puntas/caras
# ══════════════════════════════════════════════════════════

# Colores base para troncos (variación sutil entre ellos)
WOOD_COLORS = [
    (0.55, 0.40, 0.22),   # Madera base cálida
    (0.50, 0.36, 0.20),   # Un poco más oscuro
    (0.58, 0.43, 0.25),   # Un poco más claro
    (0.52, 0.38, 0.21),   # Variante media
    (0.48, 0.35, 0.19),   # Variante oscura
]

# Gradiente vertical para AO falso
AO_BOTTOM = 0.55         # Factor oscurecimiento en la base (más oscuro)
AO_MID = 0.85            # Factor a media altura
AO_TOP = 1.0             # Factor en la parte superior (sin oscurecer)
AO_TIP = 1.10            # Factor en las puntas (ligeramente más brillante)

# Colores especiales
COLOR_TIP = (0.65, 0.52, 0.30)      # Puntas: madera cortada, más clara/amarilla
COLOR_BEAM = (0.42, 0.30, 0.16)     # Travesaños: un poco más oscuro
COLOR_STRUT = (0.46, 0.33, 0.18)    # Contrafuertes
COLOR_SHADOW = (0.32, 0.22, 0.12)   # Caras en sombra (lado trasero)

# ══════════════════════════════════════════════════════════
#  MATERIAL ÚNICO CON VERTEX COLORS
# ══════════════════════════════════════════════════════════

def create_vertex_color_material():
    """Crear material que usa VERTEX COLORS como albedo.
    Esto es la clave del look: un solo material, colores por vértice."""
    mat = bpy.data.materials.new("Palisade_VertexColor")
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    
    # Limpiar nodos default
    for node in nodes:
        nodes.remove(node)
    
    # Output
    output = nodes.new('ShaderNodeOutputMaterial')
    output.location = (400, 0)
    
    # Principled BSDF
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.location = (100, 0)
    bsdf.inputs["Roughness"].default_value = 0.92  # Muy mate, madera sin barniz
    bsdf.inputs["Specular IOR Level"].default_value = 0.08  # Casi sin brillo
    
    # Vertex Color node — LECTURA de colores por vértice
    vc_node = nodes.new('ShaderNodeVertexColor')
    vc_node.location = (-200, 0)
    vc_node.layer_name = "Col"  # Nombre de la capa de vertex colors
    
    # Conectar: Vertex Color → Base Color del BSDF → Output
    links.new(vc_node.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
    
    return mat

mat_main = create_vertex_color_material()

# ══════════════════════════════════════════════════════════
#  HELPERS
# ══════════════════════════════════════════════════════════

def apply_ao_color(base_color, height_01, face_normal_y=0.0, is_shadow_side=False):
    """Calcular color con AO falso basado en la altura y orientación.
    
    base_color: (r, g, b) tuple
    height_01: 0.0 = base del tronco, 1.0 = top
    face_normal_y: componente Y de la normal (para oscurecer caras laterales bajas)
    is_shadow_side: True para caras que miran atrás (lado interior)
    """
    # Interpolación del factor AO según altura
    if height_01 < 0.3:
        ao = AO_BOTTOM + (AO_MID - AO_BOTTOM) * (height_01 / 0.3)
    elif height_01 < 0.8:
        ao = AO_MID + (AO_TOP - AO_MID) * ((height_01 - 0.3) / 0.5)
    else:
        ao = AO_TOP + (AO_TIP - AO_TOP) * ((height_01 - 0.8) / 0.2)
    
    # Oscurecer caras que miran hacia atrás (simular sombra)
    if is_shadow_side:
        ao *= 0.75
    
    # Variación aleatoria sutil por cara
    ao *= random.uniform(0.93, 1.07)
    
    r = min(base_color[0] * ao, 1.0)
    g = min(base_color[1] * ao, 1.0)
    b = min(base_color[2] * ao, 1.0)
    
    return (r, g, b, 1.0)


def set_face_color(bm, face, color_rgba):
    """Asignar un color a todos los vértices de una cara en la capa de vertex colors."""
    color_layer = bm.loops.layers.color.active
    if not color_layer:
        color_layer = bm.loops.layers.color.new("Col")
    
    for loop in face.loops:
        loop[color_layer] = color_rgba


def create_colored_mesh(name, bm):
    """Convertir bmesh a mesh y crear objeto con el material de vertex colors."""
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat_main)
    
    # FLAT SHADING — clave del look low-poly
    for poly in mesh.polygons:
        poly.use_smooth = False
    
    collection.objects.link(obj)
    return obj


all_objects = []

# ══════════════════════════════════════════════════════════
#  1. TRONCOS VERTICALES — Pentagonales con vertex colors
# ══════════════════════════════════════════════════════════

print("🪵 Generando troncos con vertex colors...")
log_data = []

for i in range(NUM_LOGS):
    x = -SECTION_W / 2.0 + i * LOG_SPACING
    
    # Variación orgánica por tronco
    h_var = random.uniform(-0.10, 0.12)
    r_var = random.uniform(-0.012, 0.015)
    rot_z = random.uniform(-0.03, 0.03)
    
    log_h = WALL_H + h_var
    log_r = BASE_R + r_var
    top_r = log_r * 0.85  # Cónico: más delgado arriba
    
    # Color base para este tronco (variación entre troncos)
    wood_color = WOOD_COLORS[i % len(WOOD_COLORS)]
    # Pequeña variación aleatoria adicional
    wood_color = (
        wood_color[0] + random.uniform(-0.03, 0.03),
        wood_color[1] + random.uniform(-0.02, 0.02),
        wood_color[2] + random.uniform(-0.02, 0.02),
    )
    
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    # Crear anillos verticales (4 secciones para gradiente de AO)
    n_rings = 5
    rings = []
    for ring_idx in range(n_rings):
        t = ring_idx / (n_rings - 1)
        y = t * log_h
        r = log_r + (top_r - log_r) * t  # Interpolación cónica
        r += random.uniform(-0.005, 0.005)  # Irregularidad orgánica
        
        ring_verts = []
        for s in range(LOG_SIDES):
            angle = (2 * math.pi * s / LOG_SIDES) + rot_z + random.uniform(-0.05, 0.05)
            ri = r + random.uniform(-0.004, 0.004)
            vx = x + ri * math.cos(angle)
            vy = ri * math.sin(angle)
            v = bm.verts.new((vx, vy, y))
            ring_verts.append(v)
        rings.append(ring_verts)
    
    bm.verts.ensure_lookup_table()
    
    # Crear caras entre anillos con colores de AO
    for ring_idx in range(n_rings - 1):
        t_bottom = ring_idx / (n_rings - 1)
        t_top = (ring_idx + 1) / (n_rings - 1)
        
        for s in range(LOG_SIDES):
            ns = (s + 1) % LOG_SIDES
            
            v1 = rings[ring_idx][s]
            v2 = rings[ring_idx][ns]
            v3 = rings[ring_idx + 1][ns]
            v4 = rings[ring_idx + 1][s]
            
            face = bm.faces.new([v1, v2, v3, v4])
            
            # Calcular si esta cara mira "atrás" (shadow side)
            # El eje Y positivo es el "frente" de la empalizada
            face_center_y = (v1.co.y + v2.co.y + v3.co.y + v4.co.y) / 4.0
            is_shadow = face_center_y < 0  # Caras que miran al interior
            
            # Color con AO — mezcla de la altura inferior y superior
            h_avg = (t_bottom + t_top) / 2.0
            color = apply_ao_color(wood_color, h_avg, is_shadow_side=is_shadow)
            set_face_color(bm, face, color)
    
    # Tapa inferior
    bottom_verts = rings[0]
    try:
        face = bm.faces.new(bottom_verts[::-1])
        color = apply_ao_color(wood_color, 0.0, is_shadow_side=True)
        set_face_color(bm, face, color)
    except:
        pass
    
    obj = create_colored_mesh(f"Log_{i:02d}", bm)
    all_objects.append(obj)
    
    log_data.append({
        'x': x, 'h': log_h, 'r': log_r, 'top_r': top_r,
        'rot_z': rot_z, 'color': wood_color
    })

# ══════════════════════════════════════════════════════════
#  2. PUNTAS AFILADAS — Piramidales con color de madera cortada
# ══════════════════════════════════════════════════════════

print("🔺 Generando puntas piramidales...")

for i, ld in enumerate(log_data):
    tip_h = TIP_H + random.uniform(-0.08, 0.10)
    tip_r = ld['top_r'] * 0.95
    
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    # Base de la punta (mismo número de lados que el tronco)
    base_verts = []
    for s in range(LOG_SIDES):
        angle = (2 * math.pi * s / LOG_SIDES) + ld['rot_z'] + random.uniform(-0.04, 0.04)
        ri = tip_r + random.uniform(-0.003, 0.003)
        vx = ld['x'] + ri * math.cos(angle)
        vy = ri * math.sin(angle)
        v = bm.verts.new((vx, vy, ld['h']))
        base_verts.append(v)
    
    # Punta superior (ligeramente descentrada para look orgánico)
    tip_x = ld['x'] + random.uniform(-0.01, 0.01)
    tip_y = random.uniform(-0.01, 0.01)
    tip_vert = bm.verts.new((tip_x, tip_y, ld['h'] + tip_h))
    
    bm.verts.ensure_lookup_table()
    
    # Caras triangulares de la punta
    for s in range(LOG_SIDES):
        ns = (s + 1) % LOG_SIDES
        face = bm.faces.new([base_verts[s], base_verts[ns], tip_vert])
        
        # Color de punta: madera cortada (más clara/amarillenta)
        # Cada cara tiene un tono ligeramente diferente para dar volumen
        face_angle = (2 * math.pi * (s + 0.5) / LOG_SIDES)
        is_front = math.sin(face_angle) > 0
        
        tip_color_var = (
            COLOR_TIP[0] + random.uniform(-0.04, 0.04),
            COLOR_TIP[1] + random.uniform(-0.03, 0.03),
            COLOR_TIP[2] + random.uniform(-0.02, 0.02),
        )
        
        ao_factor = 1.05 if is_front else 0.85  # Caras frontales más claras
        color = (
            min(tip_color_var[0] * ao_factor, 1.0),
            min(tip_color_var[1] * ao_factor, 1.0),
            min(tip_color_var[2] * ao_factor, 1.0),
            1.0
        )
        set_face_color(bm, face, color)
    
    obj = create_colored_mesh(f"Tip_{i:02d}", bm)
    all_objects.append(obj)

# ══════════════════════════════════════════════════════════
#  3. TRAVESAÑOS HORIZONTALES — Vigas rectangulares gruesas
# ══════════════════════════════════════════════════════════

print("━━ Generando travesaños...")

for b_idx, beam_z in enumerate(BEAM_HEIGHTS):
    beam_w = SECTION_W + 0.30  # Sobresale un poco por los lados
    beam_h = 0.10              # Alto del travesaño
    beam_d = 0.12              # Profundidad (grosor)
    
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    # Posición: ligeramente por detrás del centro de los troncos
    cy = -0.08
    
    # 8 vértices del paralelepípedo
    hw = beam_w / 2.0
    hh = beam_h / 2.0
    hd = beam_d / 2.0
    
    verts = []
    for sz in [0, 1]:       # abajo/arriba
        for sy in [0, 1]:   # frente/atrás
            for sx in [0, 1]:  # izquierda/derecha
                vx = -hw + sx * beam_w
                vy = cy - hd + sy * beam_d
                vz = beam_z - hh + sz * beam_h
                verts.append(bm.verts.new((vx, vy, vz)))
    
    bm.verts.ensure_lookup_table()
    
    # Caras del paralelepípedo
    face_defs = [
        ([0, 1, 3, 2], False),   # Abajo
        ([4, 5, 7, 6], False),   # Arriba
        ([0, 1, 5, 4], True),    # Frente
        ([2, 3, 7, 6], True),    # Atrás (shadow)
        ([0, 2, 6, 4], False),   # Izquierda
        ([1, 3, 7, 5], False),   # Derecha
    ]
    
    for face_indices, is_main_face in face_defs:
        try:
            face = bm.faces.new([verts[fi] for fi in face_indices])
            # AO del travesaño: altura relativa al muro
            h_01 = beam_z / (WALL_H + TIP_H)
            
            beam_color_var = (
                COLOR_BEAM[0] + random.uniform(-0.02, 0.02),
                COLOR_BEAM[1] + random.uniform(-0.02, 0.02),
                COLOR_BEAM[2] + random.uniform(-0.01, 0.01),
            )
            
            # Caras frontales/traseras más claras/oscuras
            face_ao = 0.85 if (face_indices == [2, 3, 7, 6]) else 1.0
            color = (
                min(beam_color_var[0] * face_ao, 1.0),
                min(beam_color_var[1] * face_ao, 1.0),
                min(beam_color_var[2] * face_ao, 1.0),
                1.0
            )
            set_face_color(bm, face, color)
        except:
            pass
    
    obj = create_colored_mesh(f"Beam_{b_idx}", bm)
    all_objects.append(obj)

# ══════════════════════════════════════════════════════════
#  4. UNIONES TRONCO-TRAVESAÑO — Pequeños bloques de refuerzo
# ══════════════════════════════════════════════════════════

print("🔗 Generando uniones...")

for b_idx, beam_z in enumerate(BEAM_HEIGHTS):
    for i, ld in enumerate(log_data):
        if i % 2 != 0:  # Cada otro tronco
            continue
        
        bm = bmesh.new()
        color_layer = bm.loops.layers.color.new("Col")
        
        # Pequeño bloque donde el travesaño toca el tronco
        block_w = 0.06
        block_h = 0.08
        block_d = 0.06
        
        verts = []
        for sz in [0, 1]:
            for sy in [0, 1]:
                for sx in [0, 1]:
                    vx = ld['x'] - block_w/2 + sx * block_w
                    vy = -0.14 - block_d/2 + sy * block_d
                    vz = beam_z - block_h/2 + sz * block_h
                    verts.append(bm.verts.new((vx, vy, vz)))
        
        bm.verts.ensure_lookup_table()
        
        face_defs = [
            [0,1,3,2], [4,5,7,6], [0,1,5,4],
            [2,3,7,6], [0,2,6,4], [1,3,7,5]
        ]
        
        for fi in face_defs:
            try:
                face = bm.faces.new([verts[j] for j in fi])
                # Color más oscuro para simular unión/sombra
                joint_color = (
                    ld['color'][0] * 0.70 + random.uniform(-0.02, 0.02),
                    ld['color'][1] * 0.70 + random.uniform(-0.02, 0.02),
                    ld['color'][2] * 0.70 + random.uniform(-0.01, 0.01),
                    1.0
                )
                set_face_color(bm, face, joint_color)
            except:
                pass
        
        obj = create_colored_mesh(f"Joint_{b_idx}_{i}", bm)
        all_objects.append(obj)

# ══════════════════════════════════════════════════════════
#  5. CONTRAFUERTES DIAGONALES — Soportes traseros prominentes
# ══════════════════════════════════════════════════════════

print("╱ Generando contrafuertes...")

strut_positions = []
for s in range(STRUT_COUNT):
    sx = -SECTION_W / 2.0 + (s + 0.5) * (SECTION_W / STRUT_COUNT)
    strut_positions.append(sx)

for s_idx, sx in enumerate(strut_positions):
    # CONTRAFUERTE: viga diagonal del muro al suelo (trasero)
    strut_angle_deg = 58 + random.uniform(-3, 3)
    strut_angle = math.radians(strut_angle_deg)
    strut_len = 1.8
    strut_w = 0.065   # Ancho
    strut_d = 0.055   # Profundidad
    
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    # Top: donde toca el muro (detrás de los troncos)
    top_y = -0.18
    top_z = BEAM_HEIGHTS[-1] + 0.05
    
    # Bottom: donde toca el suelo
    bot_y = top_y - strut_len * math.cos(strut_angle)
    bot_z = 0.0
    
    # Crear los 8 vértices de la viga diagonal
    # Dirección del contrafuerte
    dir_y = bot_y - top_y
    dir_z = bot_z - top_z
    d_len = math.sqrt(dir_y*dir_y + dir_z*dir_z)
    
    # Perpendiculares
    perp_y = -dir_z / d_len
    perp_z = dir_y / d_len
    
    verts = []
    for end in [0, 1]:  # 0=top, 1=bottom
        cy = top_y + dir_y * end
        cz = top_z + dir_z * end
        
        for py_sign in [-1, 1]:
            for px_sign in [-1, 1]:
                vx = sx + px_sign * strut_w
                vy = cy + py_sign * perp_y * strut_d
                vz = cz + py_sign * perp_z * strut_d
                verts.append(bm.verts.new((vx, vy, vz)))
    
    bm.verts.ensure_lookup_table()
    
    face_defs = [
        ([0,1,3,2], 0.80),   # Cara superior (oscura, auto-sombra)
        ([4,5,7,6], 0.95),   # Cara inferior
        ([0,1,5,4], 1.00),   # Cara lateral
        ([2,3,7,6], 0.85),   # Cara lateral opuesta
        ([0,2,6,4], 0.92),   # Cara frontal
        ([1,3,7,5], 0.88),   # Cara trasera
    ]
    
    for face_indices, ao_mult in face_defs:
        try:
            face = bm.faces.new([verts[fi] for fi in face_indices])
            color = (
                COLOR_STRUT[0] * ao_mult + random.uniform(-0.02, 0.02),
                COLOR_STRUT[1] * ao_mult + random.uniform(-0.02, 0.02),
                COLOR_STRUT[2] * ao_mult + random.uniform(-0.01, 0.01),
                1.0
            )
            set_face_color(bm, face, color)
        except:
            pass
    
    obj = create_colored_mesh(f"Strut_{s_idx}", bm)
    all_objects.append(obj)
    
    # PIE DEL CONTRAFUERTE — bloque anclado al suelo
    bm_foot = bmesh.new()
    cl_foot = bm_foot.loops.layers.color.new("Col")
    
    foot_w = 0.10
    foot_d = 0.10
    foot_h = 0.08
    
    verts_f = []
    for fz in [0, 1]:
        for fy in [0, 1]:
            for fx in [0, 1]:
                vx = sx - foot_w/2 + fx * foot_w
                vy = bot_y - foot_d/2 + fy * foot_d
                vz = fz * foot_h
                verts_f.append(bm_foot.verts.new((vx, vy, vz)))
    
    bm_foot.verts.ensure_lookup_table()
    
    for fi in [[0,1,3,2], [4,5,7,6], [0,1,5,4], [2,3,7,6], [0,2,6,4], [1,3,7,5]]:
        try:
            face = bm_foot.faces.new([verts_f[j] for j in fi])
            # Pie: color oscuro (tierra/sombra)
            foot_color = (
                COLOR_SHADOW[0] + random.uniform(-0.02, 0.02),
                COLOR_SHADOW[1] + random.uniform(-0.02, 0.02),
                COLOR_SHADOW[2] + random.uniform(-0.01, 0.01),
                1.0
            )
            set_face_color(bm_foot, face, foot_color)
        except:
            pass
    
    obj_f = create_colored_mesh(f"StrutFoot_{s_idx}", bm_foot)
    all_objects.append(obj_f)

# ══════════════════════════════════════════════════════════
#  6. BASE — Montículo de tierra simple
# ══════════════════════════════════════════════════════════

print("🌱 Generando base...")

# Barra de tierra en la base (simple, limpia)
bm_base = bmesh.new()
cl_base = bm_base.loops.layers.color.new("Col")

base_w = SECTION_W + 0.25
base_d = 0.40
base_h = 0.10

verts_b = []
for bz in [0, 1]:
    for by in [0, 1]:
        for bx in [0, 1]:
            vx = -base_w/2 + bx * base_w
            vy = -base_d/2 + by * base_d
            vz = bz * base_h
            verts_b.append(bm_base.verts.new((vx, vy, vz)))

bm_base.verts.ensure_lookup_table()

for fi in [[0,1,3,2], [4,5,7,6], [0,1,5,4], [2,3,7,6], [0,2,6,4], [1,3,7,5]]:
    try:
        face = bm_base.faces.new([verts_b[j] for j in fi])
        # Color tierra: marrón oscuro cálido
        dirt_color = (
            0.35 + random.uniform(-0.03, 0.03),
            0.25 + random.uniform(-0.02, 0.02),
            0.14 + random.uniform(-0.02, 0.02),
            1.0
        )
        set_face_color(bm_base, face, dirt_color)
    except:
        pass

obj_base = create_colored_mesh("DirtBase", bm_base)
all_objects.append(obj_base)

# ══════════════════════════════════════════════════════════
#  UNIR TODO Y EXPORTAR
# ══════════════════════════════════════════════════════════

print(f"📦 Uniendo {len(all_objects)} objetos...")

# Seleccionar todos
bpy.ops.object.select_all(action='DESELECT')
for obj in all_objects:
    if obj and obj.name in bpy.data.objects:
        obj.select_set(True)

# Unir
if all_objects:
    bpy.context.view_layer.objects.active = all_objects[0]
    bpy.ops.object.join()
    
    final = bpy.context.active_object
    final.name = "Palisade"
    
    # FLAT SHADING — asegurar que se mantiene después del join
    for poly in final.data.polygons:
        poly.use_smooth = False
    
    # Aplicar transformaciones
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

# ── Exportar ──
output = r"C:\Users\bryan\Documents\My Games\mg\assets\buildings\palisade.glb"

bpy.ops.export_scene.gltf(
    filepath=output,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_materials='EXPORT',
    export_vertex_color='ACTIVE',  # Exportar vertex colors activos
)

print(f"✅ Palisade exportado: {output}")
print(f"   Objetos unidos: {len(all_objects)}")
print(f"   Troncos: {NUM_LOGS}")
print(f"   Vértices: {len(final.data.vertices)}")
print(f"   Polígonos: {len(final.data.polygons)}")
print(f"")
print(f"   🎨 TÉCNICAS USADAS:")
print(f"   - Vertex Colors con AO falso (gradiente vertical)")
print(f"   - Flat Shading (cada cara plana)")
print(f"   - Troncos pentagonales (5 lados)")
print(f"   - Paleta cálida: arena/madera/ocre")
print(f"   - Sin micro-detalles (estilo limpio)")
