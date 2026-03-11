"""
═══════════════════════════════════════════════════════════════════════
  Medieval Storehouse Generator — Blender Python Script
  Genera un almacén medieval detallado estilo low-poly para Godot 4
  
  Uso: Abrir en Blender → Scripting → Run Script
  Exporta automáticamente a .glb
═══════════════════════════════════════════════════════════════════════
"""
import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

# ═══════════════════════════════════════════════════
#  CONFIGURACIÓN
# ═══════════════════════════════════════════════════

EXPORT_PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                           "assets", "buildings", "storehouse.glb")

# Paleta de colores medievales
COLORS = {
    # Maderas
    "dark_wood":      (0.22, 0.14, 0.07, 1.0),
    "medium_wood":    (0.35, 0.22, 0.10, 1.0),
    "light_wood":     (0.50, 0.35, 0.18, 1.0),
    "beam_wood":      (0.28, 0.18, 0.08, 1.0),
    "plank_wood":     (0.42, 0.30, 0.15, 1.0),
    "old_wood":       (0.30, 0.20, 0.12, 1.0),
    # Piedra
    "stone_dark":     (0.35, 0.33, 0.30, 1.0),
    "stone_light":    (0.50, 0.48, 0.43, 1.0),
    "stone_moss":     (0.38, 0.40, 0.30, 1.0),
    "cobblestone":    (0.40, 0.38, 0.35, 1.0),
    # Techo
    "thatch_dark":    (0.45, 0.35, 0.18, 1.0),
    "thatch_light":   (0.55, 0.42, 0.22, 1.0),
    "thatch_edge":    (0.38, 0.28, 0.14, 1.0),
    # Metal
    "iron":           (0.25, 0.25, 0.28, 1.0),
    "rusty_iron":     (0.40, 0.25, 0.15, 1.0),
    "bronze":         (0.55, 0.40, 0.18, 1.0),
    # Extras
    "barrel_wood":    (0.38, 0.25, 0.12, 1.0),
    "barrel_band":    (0.30, 0.28, 0.25, 1.0),
    "rope":           (0.50, 0.42, 0.28, 1.0),
    "hay":            (0.65, 0.55, 0.25, 1.0),
    "sack":           (0.55, 0.48, 0.35, 1.0),
    "dirt_floor":     (0.35, 0.28, 0.18, 1.0),
}


# ═══════════════════════════════════════════════════
#  UTILIDADES
# ═══════════════════════════════════════════════════

def clear_scene():
    """Limpiar toda la escena de Blender."""
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    # Limpiar materiales huérfanos
    for mat in bpy.data.materials:
        if mat.users == 0:
            bpy.data.materials.remove(mat)
    for mesh in bpy.data.meshes:
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def create_material(name: str, color_key: str, roughness: float = 0.8) -> bpy.types.Material:
    """Crear material PBR con color de la paleta."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    rgba = COLORS.get(color_key, (0.5, 0.5, 0.5, 1.0))
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.15
    return mat


def add_box(name, size, location, rotation=(0,0,0), material=None, parent=None):
    """Crear un cubo con dimensiones, posición y rotación dados."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], size[2])
    obj.rotation_euler = rotation
    if material:
        obj.data.materials.append(material)
    if parent:
        obj.parent = parent
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return obj


def add_cylinder(name, radius, depth, location, rotation=(0,0,0), 
                 vertices=16, material=None, parent=None):
    """Crear cilindro."""
    bpy.ops.mesh.primitive_cylinder_add(
        radius=radius, depth=depth, vertices=vertices,
        location=location
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = rotation
    if material:
        obj.data.materials.append(material)
    if parent:
        obj.parent = parent
    return obj


def add_cone(name, radius1, radius2, depth, location, 
             rotation=(0,0,0), vertices=16, material=None, parent=None):
    """Crear cono/tronco de cono."""
    bpy.ops.mesh.primitive_cone_add(
        radius1=radius1, radius2=radius2, depth=depth,
        vertices=vertices, location=location
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = rotation
    if material:
        obj.data.materials.append(material)
    if parent:
        obj.parent = parent
    return obj


def add_wedge_roof(name, width, depth, height, location, material=None, parent=None):
    """Crear techo a dos aguas usando un prisma triangular."""
    verts = [
        (-width/2, -depth/2, 0),
        ( width/2, -depth/2, 0),
        ( width/2,  depth/2, 0),
        (-width/2,  depth/2, 0),
        (0, -depth/2, height),
        (0,  depth/2, height),
    ]
    faces = [
        (0, 1, 2, 3),  # Base
        (0, 1, 4),      # Frente
        (2, 3, 5),      # Atrás
        (0, 3, 5, 4),   # Izquierda
        (1, 2, 5, 4),   # Derecha
    ]
    mesh = bpy.data.meshes.new(name + "_mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    if material:
        obj.data.materials.append(material)
    if parent:
        obj.parent = parent
    return obj


# ═══════════════════════════════════════════════════
#  MATERIALES
# ═══════════════════════════════════════════════════

def create_all_materials():
    """Crear todos los materiales necesarios."""
    mats = {}
    mats["dark_wood"]    = create_material("DarkWood", "dark_wood", 0.85)
    mats["medium_wood"]  = create_material("MediumWood", "medium_wood", 0.80)
    mats["light_wood"]   = create_material("LightWood", "light_wood", 0.75)
    mats["beam_wood"]    = create_material("BeamWood", "beam_wood", 0.82)
    mats["plank_wood"]   = create_material("PlankWood", "plank_wood", 0.78)
    mats["old_wood"]     = create_material("OldWood", "old_wood", 0.85)
    mats["stone_dark"]   = create_material("StoneDark", "stone_dark", 0.90)
    mats["stone_light"]  = create_material("StoneLight", "stone_light", 0.88)
    mats["stone_moss"]   = create_material("StoneMoss", "stone_moss", 0.85)
    mats["cobblestone"]  = create_material("Cobblestone", "cobblestone", 0.92)
    mats["thatch_dark"]  = create_material("ThatchDark", "thatch_dark", 0.90)
    mats["thatch_light"] = create_material("ThatchLight", "thatch_light", 0.88)
    mats["thatch_edge"]  = create_material("ThatchEdge", "thatch_edge", 0.92)
    mats["iron"]         = create_material("Iron", "iron", 0.60)
    mats["rusty_iron"]   = create_material("RustyIron", "rusty_iron", 0.75)
    mats["bronze"]       = create_material("Bronze", "bronze", 0.50)
    mats["barrel_wood"]  = create_material("BarrelWood", "barrel_wood", 0.80)
    mats["barrel_band"]  = create_material("BarrelBand", "barrel_band", 0.65)
    mats["rope"]         = create_material("Rope", "rope", 0.90)
    mats["hay"]          = create_material("Hay", "hay", 0.92)
    mats["sack"]         = create_material("Sack", "sack", 0.88)
    mats["dirt_floor"]   = create_material("DirtFloor", "dirt_floor", 0.95)
    return mats


# ═══════════════════════════════════════════════════
#  FUNDACIÓN DE PIEDRA
# ═══════════════════════════════════════════════════

def build_stone_foundation(mats, parent):
    """Construir base de piedra con irregularidades."""
    # Plataforma principal
    foundation = add_box(
        "Foundation_Base",
        size=(3.6, 0.35, 2.8),
        location=(0, 0, 0.175),
        material=mats["stone_dark"],
        parent=parent
    )
    
    # Escalón frontal
    add_box(
        "Foundation_Step",
        size=(1.2, 0.12, 0.5),
        location=(0, -1.55, 0.06),
        material=mats["stone_light"],
        parent=parent
    )
    
    # Piedras decorativas en las esquinas
    corners = [
        (-1.7, -1.3), (1.7, -1.3),
        (-1.7,  1.3), (1.7,  1.3),
    ]
    for i, (x, y) in enumerate(corners):
        add_box(
            f"Foundation_Stone_{i}",
            size=(0.35, 0.40, 0.30),
            location=(x, y, 0.20),
            rotation=(0.05 * (i % 2), 0, 0.03 * ((i+1) % 3)),
            material=mats["stone_moss"] if i % 2 == 0 else mats["cobblestone"],
            parent=parent
        )
    
    # Piedras aleatorias en la base para darle irregularidad
    stone_positions = [
        (-1.2, -1.4, 0.12), (0.5, -1.4, 0.10), (1.3, -1.4, 0.11),
        (-1.5, 1.4, 0.13), (0.8, 1.4, 0.10), (1.5, 1.4, 0.12),
    ]
    for i, (x, y, z) in enumerate(stone_positions):
        size_var = 0.18 + (i * 0.03) % 0.15
        add_box(
            f"Foundation_Rubble_{i}",
            size=(size_var, 0.14, size_var * 0.8),
            location=(x, y, z),
            rotation=(0.1 * (i % 3), 0.05, 0.08 * (i % 2)),
            material=mats["stone_light"] if i % 2 else mats["stone_dark"],
            parent=parent
        )
    
    return foundation


# ═══════════════════════════════════════════════════
#  ESTRUCTURA DE MADERA — TIMBER FRAME
# ═══════════════════════════════════════════════════

def build_timber_frame(mats, parent):
    """Construir la estructura de vigas de madera (half-timber)."""
    beam_h = 0.12  # Grosor de vigas
    wall_h = 1.8   # Altura de muros
    base_y = 0.35  # Altura de la fundación
    
    # ── POSTES VERTICALES (COLUMNAS) ──
    post_positions = [
        # Fachada frontal (Y negativo)
        (-1.65, -1.25), (-0.55, -1.25), (0.55, -1.25), (1.65, -1.25),
        # Fachada trasera (Y positivo)
        (-1.65, 1.25), (-0.55, 1.25), (0.55, 1.25), (1.65, 1.25),
        # Laterales intermedios
        (-1.65, 0.0), (1.65, 0.0),
    ]
    
    for i, (x, y) in enumerate(post_positions):
        add_box(
            f"Post_{i}",
            size=(beam_h, beam_h, wall_h),
            location=(x, y, base_y + wall_h/2),
            material=mats["beam_wood"],
            parent=parent
        )
    
    # ── VIGAS HORIZONTALES INFERIORES (SOLERA BAJA) ──
    # Frontal
    add_box("Beam_Front_Low", size=(3.42, beam_h, beam_h),
            location=(0, -1.25, base_y + beam_h/2),
            material=mats["beam_wood"], parent=parent)
    # Trasera
    add_box("Beam_Back_Low", size=(3.42, beam_h, beam_h),
            location=(0, 1.25, base_y + beam_h/2),
            material=mats["beam_wood"], parent=parent)
    # Laterales
    add_box("Beam_Left_Low", size=(beam_h, 2.62, beam_h),
            location=(-1.65, 0, base_y + beam_h/2),
            material=mats["beam_wood"], parent=parent)
    add_box("Beam_Right_Low", size=(beam_h, 2.62, beam_h),
            location=(1.65, 0, base_y + beam_h/2),
            material=mats["beam_wood"], parent=parent)
    
    # ── VIGAS HORIZONTALES SUPERIORES (SOLERA ALTA) ──
    top_z = base_y + wall_h
    add_box("Beam_Front_Top", size=(3.42, beam_h, beam_h),
            location=(0, -1.25, top_z - beam_h/2),
            material=mats["dark_wood"], parent=parent)
    add_box("Beam_Back_Top", size=(3.42, beam_h, beam_h),
            location=(0, 1.25, top_z - beam_h/2),
            material=mats["dark_wood"], parent=parent)
    add_box("Beam_Left_Top", size=(beam_h, 2.62, beam_h),
            location=(-1.65, 0, top_z - beam_h/2),
            material=mats["dark_wood"], parent=parent)
    add_box("Beam_Right_Top", size=(beam_h, 2.62, beam_h),
            location=(1.65, 0, top_z - beam_h/2),
            material=mats["dark_wood"], parent=parent)
    
    # ── VIGAS HORIZONTALES MEDIAS ──
    mid_z = base_y + wall_h * 0.5
    add_box("Beam_Front_Mid", size=(3.42, beam_h * 0.8, beam_h * 0.8),
            location=(0, -1.25, mid_z),
            material=mats["medium_wood"], parent=parent)
    add_box("Beam_Back_Mid", size=(3.42, beam_h * 0.8, beam_h * 0.8),
            location=(0, 1.25, mid_z),
            material=mats["medium_wood"], parent=parent)
    
    # ── DIAGONALES / CRUCES DE SAN ANDRÉS ──
    diag_thickness = 0.08
    diag_length = 1.35
    
    # Fachada frontal — cruces entre postes
    diag_pairs = [
        ((-1.1, -1.25), (-0.55, -1.25), "Front"),
        ((0.55, -1.25), (1.1, -1.25), "Front2"),
    ]
    for i, (start, end, suffix) in enumerate(diag_pairs):
        # Diagonal /
        add_box(
            f"Diag_{suffix}_A",
            size=(diag_thickness, diag_thickness, diag_length),
            location=((start[0]+end[0])/2, start[1], base_y + wall_h/2),
            rotation=(0, 0.65, 0),
            material=mats["medium_wood"],
            parent=parent
        )
        # Diagonal \
        add_box(
            f"Diag_{suffix}_B",
            size=(diag_thickness, diag_thickness, diag_length),
            location=((start[0]+end[0])/2, start[1], base_y + wall_h/2),
            rotation=(0, -0.65, 0),
            material=mats["medium_wood"],
            parent=parent
        )
    
    # Laterales — cruces
    for side_y, side_name in [(-1.65, "Left"), (1.65, "Right")]:
        add_box(
            f"Diag_{side_name}_A",
            size=(diag_thickness, diag_thickness, 1.6),
            location=(side_y, 0, base_y + wall_h/2),
            rotation=(0.55, 0, 0),
            material=mats["medium_wood"],
            parent=parent
        )
        add_box(
            f"Diag_{side_name}_B",
            size=(diag_thickness, diag_thickness, 1.6),
            location=(side_y, 0, base_y + wall_h/2),
            rotation=(-0.55, 0, 0),
            material=mats["medium_wood"],
            parent=parent
        )


# ═══════════════════════════════════════════════════
#  PANELES DE PARED (relleno entre vigas)
# ═══════════════════════════════════════════════════

def build_wall_panels(mats, parent):
    """Construir paneles de pared entre las vigas (daub/wattle style)."""
    wall_h = 1.8
    base_y = 0.35
    panel_thick = 0.06
    
    # ── Paneles frontales (entre postes) ──
    front_panels = [
        # Izquierda del portón
        {"name": "Panel_Front_L", "size": (0.98, panel_thick, wall_h - 0.24),
         "pos": (-1.1, -1.26, base_y + wall_h/2)},
        # Derecha del portón
        {"name": "Panel_Front_R", "size": (0.98, panel_thick, wall_h - 0.24),
         "pos": (1.1, -1.26, base_y + wall_h/2)},
        # Encima del portón (dintel)
        {"name": "Panel_Front_Top", "size": (1.0, panel_thick, 0.35),
         "pos": (0.0, -1.26, base_y + wall_h - 0.30)},
    ]
    
    for p in front_panels:
        add_box(p["name"], size=p["size"], location=p["pos"],
                material=mats["plank_wood"], parent=parent)
    
    # ── Panel trasero (completo) ──
    add_box("Panel_Back", size=(3.18, panel_thick, wall_h - 0.24),
            location=(0, 1.26, base_y + wall_h/2),
            material=mats["plank_wood"], parent=parent)
    
    # ── Paneles laterales ──
    for side_x, name in [(-1.66, "Left"), (1.66, "Right")]:
        # Panel inferior
        add_box(f"Panel_{name}_Low", size=(panel_thick, 2.38, wall_h * 0.45),
                location=(side_x, 0, base_y + wall_h * 0.25),
                material=mats["plank_wood"], parent=parent)
        # Panel superior
        add_box(f"Panel_{name}_High", size=(panel_thick, 2.38, wall_h * 0.40),
                location=(side_x, 0, base_y + wall_h * 0.75),
                material=mats["light_wood"], parent=parent)


# ═══════════════════════════════════════════════════
#  TECHO A DOS AGUAS (THATCH ROOF)
# ═══════════════════════════════════════════════════

def build_roof(mats, parent):
    """Construir techo de paja a dos aguas con alero."""
    base_z = 0.35
    wall_h = 1.8
    roof_base = base_z + wall_h
    roof_height = 1.2
    half_w = 2.0          # Mitad del ancho del techo (con alero)
    half_d = 1.6          # Mitad de profundidad  (con alero)
    
    # Ángulo del techo: atan2(height, half_width)
    roof_angle = math.atan2(roof_height, half_w)  # ~0.54 rad (~31°)
    # Longitud de cada faldón desde cumbrera hasta alero
    rafter_len = math.sqrt(half_w**2 + roof_height**2)  # ~2.33
    
    # ── Techo principal — prisma triangular ──
    add_wedge_roof(
        "Roof_Main",
        width=half_w * 2,
        depth=half_d * 2,
        height=roof_height,
        location=(0, 0, roof_base),
        material=mats["thatch_dark"],
        parent=parent
    )
    
    # ── Viga cumbrera (ridgepole) ──
    add_box("Ridgepole", size=(0.10, half_d * 2 + 0.2, 0.10),
            location=(0, 0, roof_base + roof_height + 0.02),
            material=mats["dark_wood"], parent=parent)
    
    # ── Vigas del techo (rafters) — siguen la pendiente ──
    rafter_count = 5
    for i in range(rafter_count):
        y_pos = -half_d + 0.3 + i * ((half_d * 2 - 0.6) / (rafter_count - 1))
        
        # Rafter izquierdo: centro a mitad de la pendiente izquierda
        # Rota alrededor de Y para seguir la pendiente
        cx_l = -half_w / 2
        cz_l = roof_base + roof_height / 2
        add_box(
            f"Rafter_L_{i}",
            size=(rafter_len, 0.07, 0.07),
            location=(cx_l, y_pos, cz_l),
            rotation=(0, -roof_angle, 0),
            material=mats["beam_wood"], parent=parent
        )
        # Rafter derecho: espejado
        cx_r = half_w / 2
        add_box(
            f"Rafter_R_{i}",
            size=(rafter_len, 0.07, 0.07),
            location=(cx_r, y_pos, cz_l),
            rotation=(0, roof_angle, 0),
            material=mats["beam_wood"], parent=parent
        )
    
    # ── Vigas de alero frontales (gable trim) ──
    # Triángulo frontal y trasero
    for y_sign, suffix in [(-1, "Front"), (1, "Back")]:
        y_pos = y_sign * half_d
        # Lado izquierdo del triángulo
        add_box(f"Gable_{suffix}_L", size=(rafter_len, 0.08, 0.06),
                location=(-half_w/2, y_pos, roof_base + roof_height/2),
                rotation=(0, -roof_angle, 0),
                material=mats["thatch_edge"], parent=parent)
        # Lado derecho del triángulo
        add_box(f"Gable_{suffix}_R", size=(rafter_len, 0.08, 0.06),
                location=(half_w/2, y_pos, roof_base + roof_height/2),
                rotation=(0, roof_angle, 0),
                material=mats["thatch_edge"], parent=parent)


# ═══════════════════════════════════════════════════
#  PUERTAS DEL ALMACÉN
# ═══════════════════════════════════════════════════

def build_doors(mats, parent):
    """Construir las puertas dobles de entrada con herrajes."""
    base_y = 0.35
    door_h = 1.40
    door_w = 0.45
    
    # ── Puerta izquierda ──
    add_box("Door_L", size=(door_w, 0.06, door_h),
            location=(-0.25, -1.30, base_y + door_h/2 + 0.05),
            rotation=(0, 0, 0.03),  # Ligeramente abierta
            material=mats["dark_wood"], parent=parent)
    
    # ── Puerta derecha ──
    add_box("Door_R", size=(door_w, 0.06, door_h),
            location=(0.25, -1.32, base_y + door_h/2 + 0.05),
            rotation=(0, 0, -0.05),  # Ligeramente abierta
            material=mats["dark_wood"], parent=parent)
    
    # ── Travesaños de las puertas ──
    for z_offset in [0.35, 0.75, 1.15]:
        for side, x in [("L", -0.25), ("R", 0.25)]:
            add_box(
                f"Door_Bar_{side}_{int(z_offset*100)}",
                size=(door_w - 0.06, 0.04, 0.06),
                location=(x, -1.33 if side == "R" else -1.31,
                         base_y + z_offset + 0.05),
                material=mats["medium_wood"], parent=parent
            )
    
    # ── Dintel de madera sobre la puerta ──
    add_box("Door_Lintel", size=(1.15, 0.14, 0.10),
            location=(0, -1.25, base_y + door_h + 0.15),
            material=mats["dark_wood"], parent=parent)
    
    # ── Herrajes de hierro (bisagras) ──
    hinge_positions = [
        (-0.48, -1.34, base_y + 0.45),
        (-0.48, -1.34, base_y + 1.15),
        (0.48, -1.34, base_y + 0.45),
        (0.48, -1.34, base_y + 1.15),
    ]
    for i, pos in enumerate(hinge_positions):
        # Placa de bisagra
        add_box(f"Hinge_{i}", size=(0.08, 0.02, 0.12),
                location=pos,
                material=mats["rusty_iron"], parent=parent)
        # Decoración (tachón)
        add_cylinder(f"Hinge_Stud_{i}", radius=0.015, depth=0.03,
                     location=(pos[0], pos[1] - 0.02, pos[2]),
                     rotation=(math.pi/2, 0, 0), vertices=8,
                     material=mats["iron"], parent=parent)
    
    # ── Anilla del portón (tirador) ──
    add_cylinder("Door_Ring", radius=0.06, depth=0.02,
                 location=(0.0, -1.36, base_y + 0.75),
                 rotation=(math.pi/2, 0, 0), vertices=12,
                 material=mats["iron"], parent=parent)
    add_cylinder("Door_Ring_Mount", radius=0.025, depth=0.04,
                 location=(0.0, -1.35, base_y + 0.82),
                 rotation=(math.pi/2, 0, 0), vertices=8,
                 material=mats["rusty_iron"], parent=parent)


# ═══════════════════════════════════════════════════
#  VENTANAS LATERALES
# ═══════════════════════════════════════════════════

def build_windows(mats, parent):
    """Construir ventanas con contraventanas de madera."""
    base_y = 0.35
    win_h = 0.40
    win_w = 0.35
    win_z = base_y + 1.2
    
    window_positions = [
        # Lado izquierdo
        (-1.68, -0.5, win_z, "L1"),
        (-1.68,  0.5, win_z, "L2"),
        # Lado derecho
        (1.68, -0.5, win_z, "R1"),
        (1.68,  0.5, win_z, "R2"),
    ]
    
    for x, y, z, suffix in window_positions:
        # Marco de la ventana
        frame_depth = 0.08
        # Superior
        add_box(f"WinFrame_T_{suffix}", size=(win_w + 0.08, frame_depth, 0.04),
                location=(x, y, z + win_h/2 + 0.02),
                material=mats["dark_wood"], parent=parent)
        # Inferior
        add_box(f"WinFrame_B_{suffix}", size=(win_w + 0.08, frame_depth, 0.04),
                location=(x, y, z - win_h/2 - 0.02),
                material=mats["dark_wood"], parent=parent)
        # Laterales
        for side_offset in [-win_w/2 - 0.02, win_w/2 + 0.02]:
            add_box(f"WinFrame_S_{suffix}_{'+' if side_offset > 0 else '-'}",
                    size=(0.04, frame_depth, win_h + 0.12),
                    location=(x, y + side_offset if abs(x) < 1.5 else y,
                             z),
                    material=mats["dark_wood"], parent=parent)
        
        # Cruz de madera en la ventana
        add_box(f"WinCross_H_{suffix}", size=(win_w, 0.03, 0.03),
                location=(x, y, z),
                material=mats["medium_wood"], parent=parent)
        add_box(f"WinCross_V_{suffix}", size=(0.03, 0.03, win_h),
                location=(x, y, z),
                material=mats["medium_wood"], parent=parent)
        
        # Repisa inferior
        is_left = x < 0
        ledge_x = x - 0.06 if is_left else x + 0.06
        add_box(f"WinLedge_{suffix}", size=(0.12, win_w + 0.12, 0.03),
                location=(ledge_x, y, z - win_h/2 - 0.035),
                material=mats["stone_light"], parent=parent)


# ═══════════════════════════════════════════════════
#  BARRILES Y CAJAS
# ═══════════════════════════════════════════════════

def build_barrel(name, location, rotation_y, scale_factor, mats, parent):
    """Construir un barril individual con aros de metal."""
    barrel_r = 0.18 * scale_factor
    barrel_h = 0.45 * scale_factor
    
    # Cuerpo del barril
    body = add_cylinder(
        f"{name}_Body", radius=barrel_r, depth=barrel_h,
        location=location, vertices=12,
        material=mats["barrel_wood"], parent=parent
    )
    body.rotation_euler = (0, 0, rotation_y)
    
    # Aros de metal (superior, medio, inferior)
    for z_off, ring_r in [(barrel_h*0.38, barrel_r+0.008),
                          (0, barrel_r+0.01),
                          (-barrel_h*0.38, barrel_r+0.008)]:
        ring = add_cylinder(
            f"{name}_Ring_{int(z_off*100)}",
            radius=ring_r, depth=0.015,
            location=(location[0], location[1], location[2] + z_off),
            vertices=16,
            material=mats["barrel_band"], parent=parent
        )
    
    # Tapa superior (disco)
    add_cylinder(
        f"{name}_Lid", radius=barrel_r * 0.85, depth=0.02,
        location=(location[0], location[1], location[2] + barrel_h/2 + 0.01),
        vertices=12,
        material=mats["old_wood"], parent=parent
    )


def build_crate(name, location, size, rotation_y, mats, parent):
    """Construir una caja de madera con listones."""
    # Cuerpo principal
    add_box(f"{name}_Body", size=size, location=location,
            rotation=(0, rotation_y, 0),
            material=mats["light_wood"], parent=parent)
    
    # Listones decorativos
    lath_w = 0.02
    cx, cy, cz = location
    # Listones cruzados en la parte superior
    add_box(f"{name}_Lath_H", size=(size[0] * 0.9, lath_w, size[2] + 0.01),
            location=(cx, cy, cz + size[2]/2),
            rotation=(0, rotation_y, 0),
            material=mats["medium_wood"], parent=parent)
    add_box(f"{name}_Lath_V", size=(lath_w, size[1] * 0.9, size[2] + 0.01),
            location=(cx, cy, cz + size[2]/2),
            rotation=(0, rotation_y, 0),
            material=mats["medium_wood"], parent=parent)


def build_storage_items(mats, parent):
    """Construir barriles, cajas y sacos dentro y fuera del almacén."""
    base_y = 0.35
    
    # ── Grupo de barriles (interior izquierdo) ──
    barrel_group = [
        ("Barrel_1", (-1.1, -0.4, base_y + 0.225), 0.0, 1.0),
        ("Barrel_2", (-1.1,  0.1, base_y + 0.225), 0.15, 0.95),
        ("Barrel_3", (-1.1,  0.6, base_y + 0.225), -0.10, 1.05),
        # Barril apilado
        ("Barrel_4", (-1.1, -0.15, base_y + 0.65), 0.25, 0.90),
    ]
    for name, loc, rot, scale in barrel_group:
        build_barrel(name, loc, rot, scale, mats, parent)
    
    # ── Barriles exteriores (al lado de la puerta) ──
    build_barrel("Barrel_Ext_1", (-2.0, -1.0, base_y + 0.225), 0.3, 1.0, mats, parent)
    build_barrel("Barrel_Ext_2", (-2.0, -0.5, base_y + 0.225), -0.1, 0.9, mats, parent)
    
    # ── Cajas de madera (interior derecho) ──
    crate_group = [
        ("Crate_1", (1.0, -0.3, base_y + 0.175), (0.35, 0.35, 0.35), 0.08),
        ("Crate_2", (1.0,  0.3, base_y + 0.15),  (0.30, 0.30, 0.30), -0.12),
        ("Crate_3", (1.0,  0.8, base_y + 0.20),  (0.40, 0.35, 0.40), 0.0),
        # Caja apilada
        ("Crate_4", (1.0, -0.3, base_y + 0.52),  (0.28, 0.28, 0.28), 0.35),
    ]
    for name, loc, size, rot in crate_group:
        build_crate(name, loc, size, rot, mats, parent)
    
    # ── Cajas exteriores ──
    build_crate("Crate_Ext_1", (2.0, -0.8, base_y + 0.175),
                (0.35, 0.35, 0.35), 0.15, mats, parent)
    
    # ── Sacos (interior fondo) ──
    sack_positions = [
        ("Sack_1", (0.0, 0.8, base_y + 0.12), (0.25, 0.30, 0.24)),
        ("Sack_2", (0.3, 0.9, base_y + 0.10), (0.22, 0.25, 0.20)),
        ("Sack_3", (-0.3, 0.85, base_y + 0.14), (0.28, 0.22, 0.28)),
        # Sacos apilados
        ("Sack_4", (0.1, 0.85, base_y + 0.34), (0.20, 0.24, 0.18)),
    ]
    for name, loc, size in sack_positions:
        add_box(name, size=size, location=loc,
                rotation=(0.05, 0.08, 0.03),
                material=mats["sack"], parent=parent)
    
    # ── Heno/paja en el suelo ──
    hay_patches = [
        ("Hay_1", (-0.5, -0.8, base_y + 0.04), (0.8, 0.5, 0.08)),
        ("Hay_2", (0.5, 0.2, base_y + 0.04), (0.6, 0.6, 0.08)),
        ("Hay_3", (0.0, -0.2, base_y + 0.03), (1.5, 1.0, 0.06)),
    ]
    for name, loc, size in hay_patches:
        add_box(name, size=size, location=loc,
                material=mats["hay"], parent=parent)


# ═══════════════════════════════════════════════════
#  DETALLES EXTERIORES
# ═══════════════════════════════════════════════════

def build_exterior_details(mats, parent):
    """Construir detalles exteriores: poste con farol, cartel, estantes."""
    base_y = 0.35
    
    # ── Poste con farol ──
    post_x = 2.2
    post_y = -1.4
    # Poste vertical
    add_box("Lantern_Post", size=(0.08, 0.08, 1.8),
            location=(post_x, post_y, base_y + 0.9),
            material=mats["dark_wood"], parent=parent)
    # Brazo horizontal
    add_box("Lantern_Arm", size=(0.06, 0.35, 0.06),
            location=(post_x, post_y - 0.18, base_y + 1.75),
            material=mats["dark_wood"], parent=parent)
    # Farol (caja de metal)
    add_box("Lantern_Body", size=(0.12, 0.12, 0.18),
            location=(post_x, post_y - 0.35, base_y + 1.65),
            material=mats["iron"], parent=parent)
    # Techo del farol
    add_cone("Lantern_Top", radius1=0.10, radius2=0.0, depth=0.08,
             location=(post_x, post_y - 0.35, base_y + 1.78),
             vertices=4, material=mats["rusty_iron"], parent=parent)
    # Cadena (cilindro delgado)
    add_cylinder("Lantern_Chain", radius=0.01, depth=0.12,
                 location=(post_x, post_y - 0.35, base_y + 1.82),
                 vertices=6, material=mats["iron"], parent=parent)
    
    # ── Cartel de madera ──
    sign_x = -2.1
    sign_y = -1.4
    # Poste del cartel
    add_box("Sign_Post", size=(0.06, 0.06, 1.4),
            location=(sign_x, sign_y, base_y + 0.7),
            material=mats["medium_wood"], parent=parent)
    # Tablero del cartel
    add_box("Sign_Board", size=(0.04, 0.5, 0.3),
            location=(sign_x, sign_y, base_y + 1.3),
            material=mats["light_wood"], parent=parent)
    # Marco del cartel
    add_box("Sign_Frame_T", size=(0.05, 0.55, 0.03),
            location=(sign_x, sign_y, base_y + 1.45),
            material=mats["dark_wood"], parent=parent)
    add_box("Sign_Frame_B", size=(0.05, 0.55, 0.03),
            location=(sign_x, sign_y, base_y + 1.15),
            material=mats["dark_wood"], parent=parent)
    
    # ── Estante exterior lateral ──
    shelf_x = 1.72
    # Soportes
    add_box("Shelf_Bracket_1", size=(0.20, 0.04, 0.04),
            location=(shelf_x + 0.10, -0.7, base_y + 0.55),
            material=mats["beam_wood"], parent=parent)
    add_box("Shelf_Bracket_2", size=(0.20, 0.04, 0.04),
            location=(shelf_x + 0.10, 0.0, base_y + 0.55),
            material=mats["beam_wood"], parent=parent)
    # Tabla del estante
    add_box("Shelf_Plank", size=(0.22, 0.80, 0.03),
            location=(shelf_x + 0.12, -0.35, base_y + 0.58),
            material=mats["plank_wood"], parent=parent)
    # Objetos en el estante
    add_box("Shelf_Obj_1", size=(0.10, 0.10, 0.15),
            location=(shelf_x + 0.12, -0.55, base_y + 0.67),
            material=mats["sack"], parent=parent)
    add_cylinder("Shelf_Obj_2", radius=0.05, depth=0.14,
                 location=(shelf_x + 0.12, -0.2, base_y + 0.66),
                 vertices=8, material=mats["barrel_wood"], parent=parent)
    
    # ── Cuerda con ganchos en la pared trasera ──
    rope_z = base_y + 1.4
    rope_y = 1.30
    add_cylinder("Rope_Main", radius=0.012, depth=2.8,
                 location=(0, rope_y, rope_z),
                 rotation=(0, math.pi/2, 0), vertices=8,
                 material=mats["rope"], parent=parent)
    # Ganchos
    for gx in [-1.0, -0.3, 0.4, 1.1]:
        add_box(f"Hook_{int(gx*10)}", size=(0.03, 0.03, 0.10),
                location=(gx, rope_y + 0.02, rope_z - 0.06),
                rotation=(0.3, 0, 0),
                material=mats["iron"], parent=parent)


# ═══════════════════════════════════════════════════
#  PISO INTERIOR
# ═══════════════════════════════════════════════════

def build_floor(mats, parent):
    """Construir el piso interior con tablas de madera."""
    base_y = 0.35
    
    # Piso principal
    add_box("Floor_Main", size=(3.2, 2.4, 0.05),
            location=(0, 0, base_y + 0.025),
            material=mats["dirt_floor"], parent=parent)
    
    # Tablas de madera del piso (detalle visual)
    plank_width = 0.30
    num_planks = 10
    for i in range(num_planks):
        x = -1.35 + i * plank_width
        add_box(f"FloorPlank_{i}",
                size=(plank_width - 0.02, 2.3, 0.03),
                location=(x, 0, base_y + 0.06),
                material=mats["plank_wood"] if i % 2 == 0 else mats["old_wood"],
                parent=parent)


# ═══════════════════════════════════════════════════
#  DETALLES ADICIONALES
# ═══════════════════════════════════════════════════

def build_details(mats, parent):
    """Detalles finos finales."""
    base_y = 0.35
    
    # ── Escalones de piedra frente a la puerta ──
    add_box("Step_1", size=(1.0, 0.30, 0.08),
            location=(0, -1.45, base_y - 0.04),
            material=mats["cobblestone"], parent=parent)
    add_box("Step_2", size=(1.1, 0.35, 0.06),
            location=(0, -1.58, base_y - 0.10),
            material=mats["stone_light"], parent=parent)
    
    # ── Chimenea / Respiradero en el techo ──
    chimney_x = 1.2
    chimney_y = 0.5
    chimney_base = base_y + 1.8 + 0.8  # Sobre el techo
    add_box("Chimney_Base", size=(0.25, 0.25, 0.4),
            location=(chimney_x, chimney_y, chimney_base),
            material=mats["stone_dark"], parent=parent)
    add_box("Chimney_Cap", size=(0.32, 0.32, 0.04),
            location=(chimney_x, chimney_y, chimney_base + 0.22),
            material=mats["stone_light"], parent=parent)
    
    # ── Rueda de carreta apoyada en la pared ──
    wheel_x = -1.80
    wheel_y = 0.6
    add_cylinder("Wheel_Outer", radius=0.30, depth=0.05,
                 location=(wheel_x, wheel_y, base_y + 0.32),
                 rotation=(0, math.pi/2, 0.15), vertices=16,
                 material=mats["old_wood"], parent=parent)
    add_cylinder("Wheel_Hub", radius=0.06, depth=0.06,
                 location=(wheel_x - 0.01, wheel_y, base_y + 0.32),
                 rotation=(0, math.pi/2, 0.15), vertices=8,
                 material=mats["iron"], parent=parent)
    # Radios de la rueda
    for angle in range(0, 360, 45):
        rad = math.radians(angle)
        spoke_len = 0.24
        cx = wheel_x - 0.01
        cy = wheel_y + math.cos(rad + 0.15) * spoke_len * 0.5
        cz = base_y + 0.32 + math.sin(rad + 0.15) * spoke_len * 0.5
        add_box(f"Spoke_{angle}", size=(0.02, spoke_len, 0.02),
                location=(cx, cy, cz),
                rotation=(rad + 0.15, 0, 0),
                material=mats["medium_wood"], parent=parent)
    
    # ── Herramientas apoyadas: pala y azucha ──
    tool_x = 1.75
    # Mango de pala
    add_cylinder("Shovel_Handle", radius=0.015, depth=1.0,
                 location=(tool_x, -0.9, base_y + 0.55),
                 rotation=(0.15, 0, 0), vertices=6,
                 material=mats["light_wood"], parent=parent)
    # Hoja de pala
    add_box("Shovel_Blade", size=(0.15, 0.12, 0.02),
            location=(tool_x, -0.97, base_y + 0.08),
            rotation=(0.15, 0, 0),
            material=mats["iron"], parent=parent)
    
    # Mango de escoba
    add_cylinder("Broom_Handle", radius=0.012, depth=0.9,
                 location=(tool_x, -0.7, base_y + 0.50),
                 rotation=(0.12, 0, 0.08), vertices=6,
                 material=mats["old_wood"], parent=parent)
    
    # ── Troncos apilados en la esquina trasera ──
    log_positions = [
        (1.3, 1.0, base_y + 0.08, 0.0),
        (1.3, 1.15, base_y + 0.08, 0.1),
        (1.3, 1.08, base_y + 0.22, 0.05),
    ]
    for i, (lx, ly, lz, lr) in enumerate(log_positions):
        add_cylinder(f"Log_{i}", radius=0.06, depth=0.5,
                     location=(lx, ly, lz),
                     rotation=(0, math.pi/2, lr), vertices=8,
                     material=mats["medium_wood"], parent=parent)


# ═══════════════════════════════════════════════════
#  ENSAMBLAJE FINAL
# ═══════════════════════════════════════════════════

def build_storehouse():
    """Función principal: construir el almacén medieval completo."""
    print("═══════════════════════════════════════════")
    print("  Medieval Storehouse Generator v1.0")
    print("═══════════════════════════════════════════")
    
    # Limpiar escena
    clear_scene()
    
    # Crear parent vacío
    bpy.ops.object.empty_add(type='PLAIN_AXES', location=(0, 0, 0))
    root = bpy.context.active_object
    root.name = "Storehouse"
    
    # Crear materiales
    print("[1/9] Creando materiales...")
    mats = create_all_materials()
    
    # Construir componentes
    print("[2/9] Fundación de piedra...")
    build_stone_foundation(mats, root)
    
    print("[3/9] Estructura timber-frame...")
    build_timber_frame(mats, root)
    
    print("[4/9] Paneles de pared...")
    build_wall_panels(mats, root)
    
    print("[5/9] Techo de paja a dos aguas...")
    build_roof(mats, root)
    
    print("[6/9] Puertas y ventanas...")
    build_doors(mats, root)
    build_windows(mats, root)
    
    print("[7/9] Piso interior...")
    build_floor(mats, root)
    
    print("[8/9] Barriles, cajas y almacenaje...")
    build_storage_items(mats, root)
    
    print("[9/9] Detalles exteriores y decoración...")
    build_exterior_details(mats, root)
    build_details(mats, root)
    
    # Seleccionar todo para exportar
    bpy.ops.object.select_all(action='DESELECT')
    root.select_set(True)
    for child in root.children_recursive:
        child.select_set(True)
    bpy.context.view_layer.objects.active = root
    
    # Contar objetos
    obj_count = len(root.children_recursive) + 1
    print(f"\n✅ Almacén generado: {obj_count} objetos")
    
    # Guardar .blend en la carpeta blander (donde están todos los modelos)
    blend_path = "/Users/programador/Documents/React/blander/storehouse.blend"
    print(f"💾 Guardando .blend: {blend_path}")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    
    # Exportar a GLB
    print(f"📦 Exportando .glb: {EXPORT_PATH}")
    os.makedirs(os.path.dirname(EXPORT_PATH), exist_ok=True)
    
    bpy.ops.export_scene.gltf(
        filepath=EXPORT_PATH,
        export_format='GLB',
        use_selection=True,
        export_apply=True,
        export_materials='EXPORT',
        export_yup=True,
    )
    
    print("✅ ¡Exportación completada!")
    print(f"   Archivo: {EXPORT_PATH}")
    print(f"   Objetos: {obj_count}")
    print("═══════════════════════════════════════════")


# ═══════════════════════════════════════════════════
#  EJECUTAR
# ═══════════════════════════════════════════════════

if __name__ == "__main__":
    build_storehouse()
