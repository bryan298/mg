"""
═══════════════════════════════════════════════════════════════════
  gen_palisade_destroyed.py — Empalizada destruida para Godot
  Variante rota: troncos partidos, astillas, escombros en el suelo.
  Se muestra cuando los enemigos destruyen una sección de empalizada.
═══════════════════════════════════════════════════════════════════
"""
import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix, Euler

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

collection = bpy.data.collections.get("Collection")

# ══════════════════════════════════════════════════════════
#  CONSTANTES
# ══════════════════════════════════════════════════════════

SECTION_W = 2.0
NUM_LOGS = 12
LOG_SPACING = SECTION_W / (NUM_LOGS - 1)
BASE_R = 0.105
LOG_SIDES = 6

# ══════════════════════════════════════════════════════════
#  MATERIALES
# ══════════════════════════════════════════════════════════

def create_material(name, base_color, roughness=0.85, specular=0.15):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = base_color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat

mat_wood      = create_material("D_Wood",         (0.38, 0.26, 0.14, 1.0), 0.88)
mat_wood_dark = create_material("D_WoodDark",     (0.28, 0.18, 0.09, 1.0), 0.92)
mat_wood_lt   = create_material("D_WoodLight",    (0.48, 0.35, 0.20, 1.0), 0.82)
mat_splinter  = create_material("D_Splinter",     (0.55, 0.42, 0.25, 1.0), 0.78)
mat_char      = create_material("D_Charred",      (0.15, 0.10, 0.08, 1.0), 0.95)
mat_dirt      = create_material("D_Dirt",         (0.30, 0.22, 0.12, 1.0), 0.98)
mat_beam      = create_material("D_Beam",         (0.30, 0.20, 0.10, 1.0), 0.90)

WOOD_MATS = [mat_wood, mat_wood_dark, mat_wood_lt]

all_objects = []

def add_obj(obj):
    collection.objects.link(obj)
    all_objects.append(obj)

def create_cylinder(name, r, h, segs, loc, rot=(0,0,0), mat=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True,
                          segments=segs, radius1=r, radius2=r, depth=h)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh); bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc; obj.rotation_euler = Euler(rot)
    if mat: obj.data.materials.append(mat)
    add_obj(obj); return obj

def create_cone(name, r, h, segs, loc, rot=(0,0,0), mat=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True,
                          segments=segs, radius1=r, radius2=0.0, depth=h)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh); bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc; obj.rotation_euler = Euler(rot)
    if mat: obj.data.materials.append(mat)
    add_obj(obj); return obj

def create_box(name, size, loc, rot=(0,0,0), mat=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]; v.co.y *= size[1]; v.co.z *= size[2]
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh); bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc; obj.rotation_euler = Euler(rot)
    if mat: obj.data.materials.append(mat)
    add_obj(obj); return obj

# ══════════════════════════════════════════════════════════
#  1. TOCONES — Troncos rotos a diferentes alturas
# ══════════════════════════════════════════════════════════

print("🪵 Generando tocones rotos...")

for i in range(NUM_LOGS):
    x = -SECTION_W / 2.0 + i * LOG_SPACING
    r = BASE_R + random.uniform(-0.015, 0.012)
    
    # Altura aleatoria del tocón (roto a diferentes alturas)
    # Algunos muy bajos (casi destruidos), otros medio altos
    stump_type = random.choice(["low", "mid", "high", "gone"])
    
    if stump_type == "gone":
        # Tronco completamente destruido, solo queda un pedacito
        stump_h = random.uniform(0.05, 0.15)
        create_cylinder(f"Stump_{i}", r * 1.1, stump_h, LOG_SIDES,
                       (x, 0, stump_h / 2),
                       rot=(random.uniform(-0.1, 0.1), 0, random.uniform(-0.1, 0.1)),
                       mat=mat_char)
    elif stump_type == "low":
        stump_h = random.uniform(0.3, 0.7)
        # Tocón bajo con borde irregular
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True,
                              segments=LOG_SIDES, radius1=r, radius2=r*0.85, depth=stump_h)
        mesh = bpy.data.meshes.new(f"Stump_{i}")
        bm.to_mesh(mesh); bm.free()
        obj = bpy.data.objects.new(f"Stump_{i}", mesh)
        obj.location = (x, 0, stump_h / 2)
        obj.rotation_euler.z = random.uniform(-0.05, 0.05)
        obj.data.materials.append(WOOD_MATS[i % 3])
        add_obj(obj)
        
        # Astilla en el borde superior
        for s in range(random.randint(1, 3)):
            spl_h = random.uniform(0.1, 0.25)
            spl_angle = random.uniform(0, math.tau)
            spl_x = x + math.cos(spl_angle) * r * 0.5
            spl_y = math.sin(spl_angle) * r * 0.5
            create_box(f"SplinterUp_{i}_{s}",
                      (0.02, 0.01, spl_h),
                      (spl_x, spl_y, stump_h + spl_h/2),
                      rot=(random.uniform(-0.3, 0.3), 0, random.uniform(-0.3, 0.3)),
                      mat=mat_splinter)
    elif stump_type == "mid":
        stump_h = random.uniform(0.8, 1.4)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True,
                              segments=LOG_SIDES, radius1=r, radius2=r*0.9, depth=stump_h)
        mesh = bpy.data.meshes.new(f"Stump_{i}")
        bm.to_mesh(mesh); bm.free()
        obj = bpy.data.objects.new(f"Stump_{i}", mesh)
        obj.location = (x, 0, stump_h / 2)
        obj.rotation_euler = Euler((random.uniform(-0.08, 0.08), 0, random.uniform(-0.08, 0.08)))
        obj.data.materials.append(WOOD_MATS[i % 3])
        add_obj(obj)
        
        # Punta rota jagged (conos invertidos/torcidos)
        for s in range(random.randint(2, 4)):
            jag_h = random.uniform(0.08, 0.2)
            jag_off = random.uniform(-r*0.6, r*0.6)
            create_cone(f"Jagged_{i}_{s}", 0.02, jag_h, 3,
                       (x + jag_off, random.uniform(-r*0.4, r*0.4), stump_h + jag_h/2),
                       rot=(random.uniform(-0.4, 0.4), 0, random.uniform(-0.4, 0.4)),
                       mat=mat_splinter)
    else:  # high
        stump_h = random.uniform(1.5, 2.0)
        # Tronco alto pero inclinado (como si lo empujaron)
        lean = random.uniform(-0.25, 0.25)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True,
                              segments=LOG_SIDES, radius1=r, radius2=r*0.88, depth=stump_h)
        mesh = bpy.data.meshes.new(f"Stump_{i}")
        bm.to_mesh(mesh); bm.free()
        obj = bpy.data.objects.new(f"Stump_{i}", mesh)
        obj.location = (x, 0, stump_h / 2)
        obj.rotation_euler = Euler((lean, 0, random.uniform(-0.1, 0.1)))
        obj.data.materials.append(WOOD_MATS[i % 3])
        add_obj(obj)

# ══════════════════════════════════════════════════════════
#  2. TRONCOS CAÍDOS EN EL SUELO
# ══════════════════════════════════════════════════════════

print("📦 Generando troncos caídos...")

for i in range(4):
    log_len = random.uniform(0.8, 1.8)
    log_r = BASE_R + random.uniform(-0.01, 0.01)
    log_x = random.uniform(-SECTION_W/2 - 0.3, SECTION_W/2 + 0.3)
    log_y = random.uniform(-0.4, 0.6)
    rot_z = random.uniform(-0.3, 0.3)
    
    # Tronco horizontal en el suelo
    create_cylinder(f"FallenLog_{i}", log_r, log_len, LOG_SIDES,
                   (log_x, log_y, log_r + 0.02),
                   rot=(math.pi/2 + random.uniform(-0.2, 0.2), rot_z, 0),
                   mat=WOOD_MATS[i % 3])
    
    # Punta rota en un extremo
    if random.random() < 0.6:
        create_cone(f"FallenTip_{i}", log_r, 0.3, LOG_SIDES,
                   (log_x + log_len/2 * math.cos(rot_z),
                    log_y + log_len/2 * math.sin(rot_z),
                    log_r + 0.02),
                   rot=(math.pi/2, rot_z, random.uniform(-0.3, 0.3)),
                   mat=mat_splinter)

# ══════════════════════════════════════════════════════════
#  3. TRAVESAÑOS ROTOS
# ══════════════════════════════════════════════════════════

print("━━ Generando travesaños rotos...")

# Travesaño inferior - roto en dos pedazos
beam_w1 = SECTION_W * 0.4
beam_w2 = SECTION_W * 0.35
create_box("BrokenBeamL", (beam_w1, 0.10, 0.09),
           (-SECTION_W/4, -0.12, 0.5),
           rot=(0, 0, random.uniform(-0.08, 0.08)),
           mat=mat_beam)
create_box("BrokenBeamR", (beam_w2, 0.10, 0.09),
           (SECTION_W/4 + 0.1, -0.10, 0.45),
           rot=(0, 0, random.uniform(-0.1, 0.1)),
           mat=mat_beam)

# Fragmento de travesaño superior caído
create_box("FallenBeam", (SECTION_W * 0.6, 0.10, 0.09),
           (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), 0.06),
           rot=(math.pi/2 * 0.85, random.uniform(-0.2, 0.2), random.uniform(-0.3, 0.3)),
           mat=mat_beam)

# ══════════════════════════════════════════════════════════
#  4. ASTILLAS Y ESCOMBROS EN EL SUELO
# ══════════════════════════════════════════════════════════

print("💥 Generando escombros...")

for i in range(15):
    spl_w = random.uniform(0.015, 0.04)
    spl_h = random.uniform(0.06, 0.25)
    spl_d = random.uniform(0.008, 0.02)
    spl_x = random.uniform(-SECTION_W/2 - 0.5, SECTION_W/2 + 0.5)
    spl_y = random.uniform(-0.6, 0.6)
    
    create_box(f"Splinter_{i}", (spl_w, spl_d, spl_h),
              (spl_x, spl_y, spl_h/2 * 0.3),
              rot=(random.uniform(-1.0, 1.0),
                   random.uniform(-0.5, 0.5),
                   random.uniform(-1.0, 1.0)),
              mat=random.choice([mat_splinter, mat_wood, mat_wood_lt]))

# Pedazos de madera más grandes
for i in range(5):
    chunk_w = random.uniform(0.06, 0.15)
    chunk_h = random.uniform(0.04, 0.10)
    chunk_d = random.uniform(0.04, 0.08)
    
    create_box(f"WoodChunk_{i}", (chunk_w, chunk_d, chunk_h),
              (random.uniform(-SECTION_W/2, SECTION_W/2),
               random.uniform(-0.5, 0.5),
               chunk_h/2),
              rot=(random.uniform(-0.5, 0.5), 0, random.uniform(-0.5, 0.5)),
              mat=random.choice(WOOD_MATS))

# ══════════════════════════════════════════════════════════
#  5. MARCAS DE QUEMADURA / IMPACTO
# ══════════════════════════════════════════════════════════

print("🔥 Generando marcas de impacto...")

for i in range(3):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1,
                               radius=random.uniform(0.08, 0.18))
    mesh = bpy.data.meshes.new(f"ScorchMark_{i}")
    bm.to_mesh(mesh); bm.free()
    obj = bpy.data.objects.new(f"ScorchMark_{i}", mesh)
    obj.location = (random.uniform(-SECTION_W/2, SECTION_W/2),
                    random.uniform(-0.2, 0.2), 0.01)
    obj.scale = (1.0, 1.0, 0.15)
    obj.data.materials.append(mat_char)
    add_obj(obj)

# ══════════════════════════════════════════════════════════
#  6. MONTÍCULO DE TIERRA / BASE
# ══════════════════════════════════════════════════════════

print("🌱 Generando base de tierra...")

create_box("DirtBase", (SECTION_W + 0.3, 0.45, 0.10),
           (0, 0, 0.03), mat=mat_dirt)

for d in range(4):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1,
                               radius=random.uniform(0.08, 0.15))
    mesh = bpy.data.meshes.new(f"DirtPile_{d}")
    bm.to_mesh(mesh); bm.free()
    obj = bpy.data.objects.new(f"DirtPile_{d}", mesh)
    obj.location = (random.uniform(-SECTION_W/2, SECTION_W/2),
                    random.uniform(-0.2, 0.2), 0.02)
    obj.scale = (1.0, 1.0, 0.35)
    obj.data.materials.append(mat_dirt)
    add_obj(obj)

# ══════════════════════════════════════════════════════════
#  UNIR Y EXPORTAR
# ══════════════════════════════════════════════════════════

print(f"📦 Uniendo {len(all_objects)} objetos...")

bpy.ops.object.select_all(action='DESELECT')
for obj in all_objects:
    if obj and obj.name in bpy.data.objects:
        obj.select_set(True)

if all_objects:
    bpy.context.view_layer.objects.active = all_objects[0]
    bpy.ops.object.join()
    final = bpy.context.active_object
    final.name = "PalisadeDestroyed"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

output = r"C:\Users\bryan\Documents\My Games\mg\assets\buildings\palisade_destroyed.glb"

bpy.ops.export_scene.gltf(
    filepath=output,
    export_format='GLB',
    use_selection=True,
    export_apply=True,
    export_materials='EXPORT',
)

print(f"✅ Palisade destruida exportada: {output}")
print(f"   Objetos: {len(all_objects)}")
print(f"   Vértices: {len(final.data.vertices)}")
print(f"   Polígonos: {len(final.data.polygons)}")
