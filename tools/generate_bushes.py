"""
generate_bushes.py
==================
Script de Blender para generar arbustos low-poly estilo imagen de referencia.

USO:
  1. Abre Blender (versión 3.x o 4.x)
  2. Ve a Scripting > New
  3. Pega este script completo
  4. Run Script  (Alt+P o botón Play)
  5. Se generan 6 archivos .glb en la carpeta del proyecto

Los archivos listos para Godot:
  bush_01_small_round.glb
  bush_02_medium_round.glb
  bush_03_large_round.glb
  bush_04_small_cluster.glb
  bush_05_berry_bush.glb
  bush_06_flat_shrub.glb
"""

import bpy
import bmesh
import math
import random
from mathutils import Vector, Matrix

# ══════════════════════════════════════════════════════════════
#  CONFIGURACIÓN — ruta de salida al proyecto Godot
# ══════════════════════════════════════════════════════════════
OUTPUT_DIR = "C:/Users/bryan/Documents/My Games/mg/assets/bushes/"

EXPORT_INDIVIDUAL = True
EXPORT_COLLECTION = False

# ══════════════════════════════════════════════════════════════
#  PALETA DE COLORES — extraída de la imagen de referencia
# ══════════════════════════════════════════════════════════════
BUSH_COLORS = {
    # Colores exactos del usuario (hex convertidos a sRGB 0-1)
    # #213f17 — verde oscuro
    "dark_green"    : (0.129, 0.247, 0.090, 1.0),
    # #336d21 — verde medio
    "mid_green"     : (0.200, 0.427, 0.129, 1.0),
    # #529f2e — verde brillante
    "bright_green"  : (0.322, 0.624, 0.180, 1.0),
    # #6bb438 — amarillo-verde
    "yellow_green"  : (0.420, 0.706, 0.220, 1.0),
    # Sombra extra oscura
    "shadow_green"  : (0.070, 0.150, 0.050, 1.0),
    # Troncos
    "trunk_dark"    : (0.180, 0.100, 0.040, 1.0),
    "trunk_mid"     : (0.280, 0.160, 0.065, 1.0),
    # Bayas
    "berry_red"     : (0.650, 0.060, 0.040, 1.0),
}

# ══════════════════════════════════════════════════════════════
#  UTILIDADES
# ══════════════════════════════════════════════════════════════

def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for mat in bpy.data.materials:
        bpy.data.materials.remove(mat)
    for mesh in bpy.data.meshes:
        bpy.data.meshes.remove(mesh)


def make_material(name: str, color: tuple, roughness=0.85) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    # En Blender 5.0 use_nodes se activa automáticamente
    try:
        mat.use_nodes = True
    except:
        pass
    nodes = mat.node_tree.nodes
    nodes.clear()

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = roughness
    # Nombre del input cambia según versión de Blender
    for spec_name in ["Specular IOR Level", "Specular", "IOR Level"]:
        if spec_name in bsdf.inputs:
            bsdf.inputs[spec_name].default_value = 0.05
            break

    out = nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def flat_shade_mesh(obj):
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.shade_flat()


def randomize_vertices(bm, intensity=0.08, rng=None):
    if rng is None:
        rng = random.Random(42)
    for v in bm.verts:
        v.co.x += rng.uniform(-intensity, intensity)
        v.co.y += rng.uniform(-intensity, intensity)
        v.co.z += rng.uniform(-intensity * 0.5, intensity)


def assign_vertex_colors_by_height(obj, col_bottom, col_top):
    mesh = obj.data
    if not mesh.vertex_colors:
        mesh.vertex_colors.new()
    vc = mesh.vertex_colors.active

    zs = [v.co.z for v in mesh.vertices]
    z_min, z_max = min(zs), max(zs)
    z_range = z_max - z_min if z_max != z_min else 1.0

    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            vid = mesh.loops[loop_idx].vertex_index
            t = (mesh.vertices[vid].co.z - z_min) / z_range
            r = col_bottom[0] + (col_top[0] - col_bottom[0]) * t
            g = col_bottom[1] + (col_top[1] - col_bottom[1]) * t
            b = col_bottom[2] + (col_top[2] - col_bottom[2]) * t
            vc.data[loop_idx].color = (r, g, b, 1.0)


def export_glb(obj, filepath: str):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    for child in obj.children_recursive:
        child.select_set(True)
    bpy.context.view_layer.objects.active = obj

    # Parámetros compatibles con Blender 4.x y 5.x
    export_args = {
        'filepath': filepath,
        'use_selection': True,
        'export_format': 'GLB',
        'export_apply': True,
        'export_materials': 'EXPORT',
        'export_normals': True,
        'export_tangents': False,
        'export_animations': False,
        'export_yup': True,
    }
    # export_colors solo existe en Blender < 5.0
    try:
        bpy.ops.export_scene.gltf(**export_args, export_colors=True)
    except TypeError:
        bpy.ops.export_scene.gltf(**export_args)
    print(f"  ✓ Exportado: {filepath}")


# ══════════════════════════════════════════════════════════════
#  CONSTRUCTORES DE MALLA
# ══════════════════════════════════════════════════════════════

def build_icosphere_canopy(name, radius, subdivisions, squash_y, jitter, z_offset, rng):
    bpy.ops.mesh.primitive_ico_sphere_add(
        subdivisions=subdivisions, radius=radius, location=(0, 0, z_offset)
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale.z = squash_y
    bpy.ops.object.transform_apply(scale=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    randomize_vertices(bm, intensity=jitter, rng=rng)
    bm.to_mesh(obj.data)
    bm.free()
    flat_shade_mesh(obj)
    return obj


def build_trunk(name, height, radius_bottom, radius_top, segments=5):
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=segments, radius=radius_bottom, depth=height, location=(0, 0, height * 0.5)
    )
    obj = bpy.context.active_object
    obj.name = name

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for v in bm.verts:
        if v.co.z > 0:
            v.co.x *= radius_top / radius_bottom
            v.co.y *= radius_top / radius_bottom
    bm.to_mesh(obj.data)
    bm.free()
    flat_shade_mesh(obj)
    return obj


def build_lollipop_canopy(name, radius, segments_lat, segments_lon, jitter, z_offset, rng):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segments_lon, ring_count=segments_lat, radius=radius, location=(0, 0, z_offset)
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale.z = rng.uniform(0.75, 0.90)
    bpy.ops.object.transform_apply(scale=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    to_delete = [v for v in bm.verts if v.co.z < -radius * 0.15]
    bmesh.ops.delete(bm, geom=to_delete, context='VERTS')
    randomize_vertices(bm, intensity=jitter, rng=rng)
    bm.to_mesh(obj.data)
    bm.free()
    flat_shade_mesh(obj)
    return obj


def add_berry_spheres(parent, count, canopy_radius, berry_radius, rng):
    mat_berry = make_material("berry_red", BUSH_COLORS["berry_red"], roughness=0.6)
    for i in range(count):
        theta = rng.uniform(0, math.tau)
        phi   = rng.uniform(0.3, 1.2)
        r     = canopy_radius * rng.uniform(0.85, 1.05)
        x = r * math.sin(phi) * math.cos(theta)
        y = r * math.sin(phi) * math.sin(theta)
        z = r * math.cos(phi) * 0.75

        bpy.ops.mesh.primitive_ico_sphere_add(
            subdivisions=1, radius=berry_radius, location=(x, y, z + parent.location.z)
        )
        berry = bpy.context.active_object
        berry.name = f"berry_{i:02d}"
        berry.data.materials.append(mat_berry)
        flat_shade_mesh(berry)
        berry.parent = parent


# ══════════════════════════════════════════════════════════════
#  GENERADORES DE CADA TIPO DE ARBUSTO
# ══════════════════════════════════════════════════════════════

def create_bush_01_small_round(rng):
    """Pequeño — COLOR: dark_green → mid_green"""
    trunk = build_trunk("trunk", height=0.08, radius_bottom=0.04, radius_top=0.03, segments=5)
    trunk.data.materials.append(make_material("mat_trunk", BUSH_COLORS["trunk_mid"]))
    canopy = build_icosphere_canopy(
        "canopy", radius=0.25, subdivisions=2, squash_y=0.80,
        jitter=0.04, z_offset=0.22, rng=rng,
    )
    canopy.data.materials.append(make_material("mat_canopy_01", BUSH_COLORS["dark_green"]))
    assign_vertex_colors_by_height(canopy, BUSH_COLORS["shadow_green"], BUSH_COLORS["mid_green"])
    canopy.parent = trunk
    return trunk


def create_bush_02_medium_round(rng):
    """Mediano — COLOR: mid_green → bright_green"""
    trunk = build_trunk("trunk", height=0.12, radius_bottom=0.06, radius_top=0.04, segments=6)
    trunk.data.materials.append(make_material("mat_trunk", BUSH_COLORS["trunk_dark"]))
    canopy = build_lollipop_canopy(
        "canopy", radius=0.38, segments_lat=5, segments_lon=7,
        jitter=0.06, z_offset=0.35, rng=rng,
    )
    canopy.data.materials.append(make_material("mat_canopy_02", BUSH_COLORS["mid_green"]))
    assign_vertex_colors_by_height(canopy, BUSH_COLORS["dark_green"], BUSH_COLORS["bright_green"])
    canopy.parent = trunk
    return trunk


def create_bush_03_large_round(rng):
    """Grande — COLOR: bright_green → yellow_green"""
    trunk = build_trunk("trunk", height=0.15, radius_bottom=0.08, radius_top=0.05, segments=6)
    trunk.data.materials.append(make_material("mat_trunk", BUSH_COLORS["trunk_dark"]))
    canopy = build_icosphere_canopy(
        "canopy", radius=0.50, subdivisions=2, squash_y=0.82,
        jitter=0.07, z_offset=0.45, rng=rng,
    )
    canopy.data.materials.append(make_material("mat_canopy_03", BUSH_COLORS["bright_green"]))
    assign_vertex_colors_by_height(canopy, BUSH_COLORS["mid_green"], BUSH_COLORS["yellow_green"])
    canopy.parent = trunk
    return trunk


def create_bush_04_small_cluster(rng):
    """Cluster — 3 lóbulos con DISTINTOS colores"""
    bpy.ops.object.empty_add(location=(0, 0, 0))
    root = bpy.context.active_object
    root.name = "bush_cluster_root"

    offsets = [(0.0, 0.0, 0.0), (0.22, 0.10, 0.0), (-0.16, 0.14, 0.0)]
    sizes   = [0.22, 0.16, 0.19]
    colors  = ["dark_green", "mid_green", "bright_green"]

    for i, (ox, oy, oz) in enumerate(offsets):
        r = sizes[i]
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=(ox, oy, oz + r * 0.75))
        sphere = bpy.context.active_object
        sphere.name = f"lobe_{i}"
        sphere.scale.z = rng.uniform(0.78, 0.88)
        bpy.ops.object.transform_apply(scale=True)

        bm = bmesh.new()
        bm.from_mesh(sphere.data)
        randomize_vertices(bm, intensity=0.03, rng=rng)
        bm.to_mesh(sphere.data)
        bm.free()

        flat_shade_mesh(sphere)
        sphere.data.materials.append(make_material(f"mat_lobe_{i}", BUSH_COLORS[colors[i]]))
        sphere.parent = root

    return root


def create_bush_05_berry_bush(rng):
    """Con bayas — COLOR: dark_green oscuro"""
    trunk = build_trunk("trunk", height=0.10, radius_bottom=0.05, radius_top=0.035, segments=5)
    trunk.data.materials.append(make_material("mat_trunk", BUSH_COLORS["trunk_mid"]))
    canopy = build_lollipop_canopy(
        "canopy", radius=0.32, segments_lat=4, segments_lon=6,
        jitter=0.05, z_offset=0.30, rng=rng,
    )
    canopy.data.materials.append(make_material("mat_canopy_05", BUSH_COLORS["dark_green"]))
    assign_vertex_colors_by_height(canopy, BUSH_COLORS["shadow_green"], BUSH_COLORS["mid_green"])
    canopy.parent = trunk
    add_berry_spheres(canopy, count=rng.randint(5, 8), canopy_radius=0.32, berry_radius=0.03, rng=rng)
    return trunk


def create_bush_06_flat_shrub(rng):
    """Matorral bajo — COLOR: mid_green a bright_green"""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.40, location=(0, 0, 0.16))
    obj = bpy.context.active_object
    obj.name = "shrub"
    obj.scale = (1.2, 1.0, 0.48)
    bpy.ops.object.transform_apply(scale=True)

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    to_delete = [v for v in bm.verts if v.co.z < 0.02]
    bmesh.ops.delete(bm, geom=to_delete, context='VERTS')
    randomize_vertices(bm, intensity=0.05, rng=rng)
    bm.to_mesh(obj.data)
    bm.free()

    flat_shade_mesh(obj)
    obj.data.materials.append(make_material("mat_shrub", BUSH_COLORS["mid_green"]))
    assign_vertex_colors_by_height(obj, BUSH_COLORS["dark_green"], BUSH_COLORS["bright_green"])
    return obj


# ══════════════════════════════════════════════════════════════
#  MAIN
# ══════════════════════════════════════════════════════════════

BUSH_GENERATORS = [
    ("bush_01_small_round",   create_bush_01_small_round),
    ("bush_02_medium_round",  create_bush_02_medium_round),
    ("bush_03_large_round",   create_bush_03_large_round),
    ("bush_04_small_cluster", create_bush_04_small_cluster),
    ("bush_05_berry_bush",    create_bush_05_berry_bush),
    ("bush_06_flat_shrub",    create_bush_06_flat_shrub),
]


def main():
    import os
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    print("\n" + "=" * 60)
    print("  GENERADOR DE ARBUSTOS LOW-POLY")
    print("  Estilo: imagen de referencia RTS")
    print("=" * 60)

    for bush_name, generator_fn in BUSH_GENERATORS:
        print(f"\n> Generando {bush_name}...")
        clear_scene()
        seed = hash(bush_name) % 99999
        rng = random.Random(seed)
        root_obj = generator_fn(rng)
        root_obj.name = bush_name

        if EXPORT_INDIVIDUAL:
            out_path = os.path.join(OUTPUT_DIR, f"{bush_name}.glb")
            export_glb(root_obj, out_path)

    print("\n" + "=" * 60)
    print(f"  Completado — {len(BUSH_GENERATORS)} arbustos exportados")
    print(f"  Carpeta: {OUTPUT_DIR}")
    print("=" * 60 + "\n")


main()
