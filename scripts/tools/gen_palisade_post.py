"""
═══════════════════════════════════════════════════════════════════
  gen_palisade_post.py — Poste de empalizada medieval
  Estilo: vertex colors con AO falso, flat shading, low-poly
  
  COORDENADAS: Z-up (convención de Blender)
    X = lateral, Y = profundidad (frente/atrás), Z = ALTURA
  
  Ejecutar en Blender: File > Scripting > Open > Run Script
═══════════════════════════════════════════════════════════════════
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector

random.seed(99)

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

POST_RADIUS = 0.18       # Radio del poste (grueso)
POST_HEIGHT = 2.7        # Altura del poste
TIP_HEIGHT = 0.55        # Altura de la punta
POST_SIDES = 6           # Lados (hexagonal, low-poly)
BEAM_STUB_HEIGHTS = [0.5, 1.5]  # Mismas alturas que travesaños del muro
STRUT_COUNT = 4          # Contrafuertes en 4 direcciones

# ══════════════════════════════════════════════════════════
#  PALETA DE COLORES (misma que gen_palisade.py)
# ══════════════════════════════════════════════════════════

COLOR_POST = (0.50, 0.36, 0.20)
COLOR_TIP = (0.62, 0.50, 0.28)
COLOR_STUB = (0.44, 0.32, 0.17)
COLOR_STRUT = (0.46, 0.33, 0.18)
COLOR_SHADOW = (0.32, 0.22, 0.12)
COLOR_DIRT = (0.35, 0.25, 0.14)

AO_BOTTOM = 0.55
AO_MID = 0.85
AO_TOP = 1.0
AO_TIP = 1.10

# ══════════════════════════════════════════════════════════
#  MATERIAL CON VERTEX COLORS
# ══════════════════════════════════════════════════════════

def create_vertex_color_material():
    mat = bpy.data.materials.new("PalisadePost_VertexColor")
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
all_objects = []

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


# ══════════════════════════════════════════════════════════
#  1. TRONCO PRINCIPAL — Z es ALTURA
# ══════════════════════════════════════════════════════════

def make_main_post():
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    n_rings = 6
    rings = []
    
    for seg in range(n_rings):
        t = seg / (n_rings - 1)
        z = t * POST_HEIGHT  # Z = ALTURA (convención Blender)
        r = POST_RADIUS * (1.0 - t * 0.12)
        r += random.uniform(-0.006, 0.006)
        
        ring_verts = []
        for i in range(POST_SIDES):
            angle = (2 * math.pi * i / POST_SIDES) + random.uniform(-0.04, 0.04)
            ri = r + random.uniform(-0.005, 0.005)
            x = ri * math.cos(angle)
            y = ri * math.sin(angle)
            # (X, Y) = sección transversal, Z = altura
            v = bm.verts.new((x, y, z))
            ring_verts.append(v)
        rings.append(ring_verts)
    
    bm.verts.ensure_lookup_table()
    
    for seg in range(n_rings - 1):
        t_bot = seg / (n_rings - 1)
        t_top = (seg + 1) / (n_rings - 1)
        h_avg = (t_bot + t_top) / 2.0
        
        for i in range(POST_SIDES):
            ni = (i + 1) % POST_SIDES
            v1 = rings[seg][i]
            v2 = rings[seg][ni]
            v3 = rings[seg + 1][ni]
            v4 = rings[seg + 1][i]
            
            face = bm.faces.new([v1, v2, v3, v4])
            
            # Shadow: caras que miran -Y (lado trasero)
            face_center_y = (v1.co.y + v2.co.y + v3.co.y + v4.co.y) / 4.0
            is_shadow = face_center_y < 0
            
            color = apply_ao_color(COLOR_POST, h_avg, is_shadow=is_shadow)
            set_face_color(bm, face, color)
    
    # Tapa inferior
    try:
        face = bm.faces.new(rings[0][::-1])
        color = apply_ao_color(COLOR_POST, 0.0, is_shadow=True)
        set_face_color(bm, face, color)
    except:
        pass
    
    obj = create_colored_mesh("PostTrunk", bm)
    all_objects.append(obj)


# ══════════════════════════════════════════════════════════
#  2. PUNTA PIRAMIDAL — Z = altura
# ══════════════════════════════════════════════════════════

def make_tip():
    bm = bmesh.new()
    color_layer = bm.loops.layers.color.new("Col")
    
    r = POST_RADIUS * 0.88
    base_verts = []
    for i in range(POST_SIDES):
        angle = 2 * math.pi * i / POST_SIDES + random.uniform(-0.03, 0.03)
        ri = r + random.uniform(-0.004, 0.004)
        x = ri * math.cos(angle)
        y = ri * math.sin(angle)
        # Base de la punta a la altura del tronco
        v = bm.verts.new((x, y, POST_HEIGHT))
        base_verts.append(v)
    
    tip_x = random.uniform(-0.012, 0.012)
    tip_y = random.uniform(-0.012, 0.012)
    # Punta arriba en Z
    tip = bm.verts.new((tip_x, tip_y, POST_HEIGHT + TIP_HEIGHT))
    
    bm.verts.ensure_lookup_table()
    
    for i in range(POST_SIDES):
        ni = (i + 1) % POST_SIDES
        face = bm.faces.new([base_verts[i], base_verts[ni], tip])
        
        face_angle = (2 * math.pi * (i + 0.5) / POST_SIDES)
        is_front = math.sin(face_angle) > 0
        ao = 1.05 if is_front else 0.85
        
        color = (
            min(COLOR_TIP[0] * ao + random.uniform(-0.03, 0.03), 1.0),
            min(COLOR_TIP[1] * ao + random.uniform(-0.02, 0.02), 1.0),
            min(COLOR_TIP[2] * ao + random.uniform(-0.02, 0.02), 1.0),
            1.0
        )
        set_face_color(bm, face, color)
    
    obj = create_colored_mesh("PostTip", bm)
    all_objects.append(obj)


# ══════════════════════════════════════════════════════════
#  3. MUESCAS DE TRAVESAÑO — Z = altura
# ══════════════════════════════════════════════════════════

def make_beam_stubs():
    for h in BEAM_STUB_HEIGHTS:
        for side in range(4):
            angle = side * math.pi / 2
            bm = bmesh.new()
            cl = bm.loops.layers.color.new("Col")
            
            stub_w = 0.055   # ancho lateral
            stub_h = 0.05    # alto (Z)
            stub_d = 0.40    # profundidad (hacia afuera del poste)
            
            # Dirección radial en XY
            dir_x = math.cos(angle)
            dir_y = math.sin(angle)
            # Perpendicular en XY
            perp_x = -math.sin(angle)
            perp_y = math.cos(angle)
            
            # Punto de inicio: borde del poste
            start_x = dir_x * POST_RADIUS
            start_y = dir_y * POST_RADIUS
            
            verts = []
            for dz in [-1, 1]:       # abajo/arriba del travesaño
                for dw in [-1, 1]:    # laterales
                    for dd in [0, 1]: # inicio/fin del saliente
                        vx = start_x + dir_x * stub_d * dd + perp_x * stub_w * dw
                        vy = start_y + dir_y * stub_d * dd + perp_y * stub_w * dw
                        vz = h + stub_h * dz
                        verts.append(bm.verts.new((vx, vy, vz)))
            
            bm.verts.ensure_lookup_table()
            
            faces = [
                [0,1,3,2], [4,5,7,6], [0,1,5,4],
                [2,3,7,6], [0,2,6,4], [1,3,7,5]
            ]
            for fi in faces:
                try:
                    face = bm.faces.new([verts[j] for j in fi])
                    h_01 = h / (POST_HEIGHT + TIP_HEIGHT)
                    color = apply_ao_color(COLOR_STUB, h_01, is_shadow=(side >= 2))
                    set_face_color(bm, face, color)
                except:
                    pass
            
            obj = create_colored_mesh(f"Stub_{side}_{h:.0f}", bm)
            all_objects.append(obj)


# ══════════════════════════════════════════════════════════
#  4. CONTRAFUERTES DIAGONALES — Z = altura
# ══════════════════════════════════════════════════════════

def make_struts():
    for i in range(STRUT_COUNT):
        angle = (2 * math.pi * i / STRUT_COUNT) + math.pi / 4
        
        bm = bmesh.new()
        cl = bm.loops.layers.color.new("Col")
        
        strut_w = 0.04
        
        # Top: toca el poste a 1.2m de altura
        top_x = math.cos(angle) * POST_RADIUS * 1.1
        top_y = math.sin(angle) * POST_RADIUS * 1.1
        top_z = 1.2 + random.uniform(-0.1, 0.1)
        
        # Bottom: toca el suelo a distancia radial 0.55
        bot_x = math.cos(angle) * 0.55
        bot_y = math.sin(angle) * 0.55
        bot_z = 0.0
        
        # Perpendicular en el plano XY
        perp_x = -math.sin(angle)
        perp_y = math.cos(angle)
        
        verts = []
        for end in [0, 1]:  # 0=top, 1=bottom
            cx = top_x + (bot_x - top_x) * end
            cy = top_y + (bot_y - top_y) * end
            cz = top_z + (bot_z - top_z) * end
            
            for side in [-1, 1]:
                verts.append(bm.verts.new((
                    cx + perp_x * strut_w * side,
                    cy + perp_y * strut_w * side,
                    cz
                )))
        
        bm.verts.ensure_lookup_table()
        
        # Cara frontal
        try:
            face = bm.faces.new([verts[0], verts[1], verts[3], verts[2]])
            h_avg = (top_z + bot_z) / 2.0 / POST_HEIGHT
            color = apply_ao_color(COLOR_STRUT, h_avg, is_shadow=True)
            set_face_color(bm, face, color)
        except:
            pass
        
        # Cara trasera
        try:
            face = bm.faces.new([verts[2], verts[3], verts[1], verts[0]])
            h_avg = (top_z + bot_z) / 2.0 / POST_HEIGHT
            color = apply_ao_color(COLOR_STRUT, h_avg * 0.9, is_shadow=False)
            set_face_color(bm, face, color)
        except:
            pass
        
        obj = create_colored_mesh(f"Strut_{i}", bm)
        all_objects.append(obj)


# ══════════════════════════════════════════════════════════
#  5. BASE DE TIERRA — Z = altura
# ══════════════════════════════════════════════════════════

def make_base_mound():
    bm = bmesh.new()
    cl = bm.loops.layers.color.new("Col")
    
    mound_sides = 8
    outer_verts = []
    for i in range(mound_sides):
        angle = 2 * math.pi * i / mound_sides + random.uniform(-0.1, 0.1)
        r = 0.38 + random.uniform(-0.05, 0.05)
        x = r * math.cos(angle)
        y = r * math.sin(angle)
        z = random.uniform(0.0, 0.05)  # Ligeramente sobre el suelo
        outer_verts.append(bm.verts.new((x, y, z)))
    
    # Centro un poco elevado
    center = bm.verts.new((0, 0, 0.08))
    
    bm.verts.ensure_lookup_table()
    
    for i in range(mound_sides):
        ni = (i + 1) % mound_sides
        try:
            face = bm.faces.new([outer_verts[i], outer_verts[ni], center])
            color = (
                COLOR_DIRT[0] + random.uniform(-0.03, 0.03),
                COLOR_DIRT[1] + random.uniform(-0.02, 0.02),
                COLOR_DIRT[2] + random.uniform(-0.02, 0.02),
                1.0
            )
            set_face_color(bm, face, color)
        except:
            pass
    
    obj = create_colored_mesh("BaseMound", bm)
    all_objects.append(obj)


# ══════════════════════════════════════════════════════════
#  CONSTRUIR TODO
# ══════════════════════════════════════════════════════════

print("🏗️  Generando poste de empalizada (Z-up)...")
make_main_post()
make_tip()
make_beam_stubs()
make_struts()
make_base_mound()

print(f"📦 Uniendo {len(all_objects)} objetos...")

bpy.ops.object.select_all(action='DESELECT')
for obj in all_objects:
    if obj and obj.name in bpy.data.objects:
        obj.select_set(True)

if all_objects:
    bpy.context.view_layer.objects.active = all_objects[0]
    bpy.ops.object.join()
    
    final = bpy.context.active_object
    final.name = "PalisadePost"
    
    for poly in final.data.polygons:
        poly.use_smooth = False
    
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

# ── Exportar ──
output = r"C:\Users\bryan\Documents\My Games\mg\assets\buildings\palisade_post.glb"

bpy.ops.export_scene.gltf(
    filepath=output,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_materials='EXPORT',
    export_vertex_color='ACTIVE',
)

print(f"✅ Palisade Post exportado: {output}")
print(f"   Objetos: {len(all_objects)}")
print(f"   Vértices: {len(final.data.vertices)}")
print(f"   Polígonos: {len(final.data.polygons)}")
print(f"   🎨 Vertex Colors + Flat Shading + Z-up")
