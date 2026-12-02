class_name TerrainView
extends Node3D
## Dibuja la isla de un TerrainData: una malla por trozo de CHUNK celdas (64 m con
## celdas de 2 m), con normales calculadas sobre la grilla entera (sin costuras entre
## trozos), el shader del terreno y la colisión para el ratón y las físicas.
## Los trozos que quedan del todo bajo el fondo del mar no se arman.

const CHUNK: int = 32
const SHADER := preload("res://src/world/shaders/terrain.gdshader")

var data: TerrainData = null
var material: ShaderMaterial = null
var chunk_count: int = 0
var triangle_count: int = 0

func build(t: TerrainData) -> void:
	data = t
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("sea_level", t.sea_level)
	var chunks := int(ceil(float(t.size) / CHUNK))
	var normals := _grid_normals(t)
	for cz in chunks:
		for cx in chunks:
			var mi := _chunk_mesh(t, normals, cx * CHUNK, cz * CHUNK)
			if mi: add_child(mi)
	_build_collision(t)

## Normales de toda la grilla (diferencias centrales), una vez.
func _grid_normals(t: TerrainData) -> PackedVector3Array:
	var n := t.size + 1
	var out := PackedVector3Array()
	out.resize(n * n)
	var e := t.cell
	for iz in n:
		for ix in n:
			var dx := t.h_at(ix + 1, iz) - t.h_at(ix - 1, iz)
			var dz := t.h_at(ix, iz + 1) - t.h_at(ix, iz - 1)
			out[iz * n + ix] = Vector3(-dx, 2.0 * e, -dz).normalized()
	return out

func _chunk_mesh(t: TerrainData, normals: PackedVector3Array, x0: int, z0: int) -> MeshInstance3D:
	var n := t.size + 1
	var x1 := mini(x0 + CHUNK, t.size)
	var z1 := mini(z0 + CHUNK, t.size)
	var w := x1 - x0 + 1
	var hmax := -INF
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var h := t.heights[iz * n + ix]
			hmax = maxf(hmax, h)
			verts.append(Vector3(ix * t.cell, h, iz * t.cell))
			norms.append(normals[iz * n + ix])
			uvs.append(Vector2(ix, iz) / float(t.size))
	if hmax < IslandGenerator.SEA_FLOOR + 0.5:
		return null   # fondo del mar parejo: no se ve ni hace falta
	var idx := PackedInt32Array()
	for iz in range(z1 - z0):
		for ix in range(x1 - x0):
			var a := iz * w + ix
			var b := a + 1
			var c := a + w
			var d := c + 1
			# Diagonal alternada: el relieve no se ve "peinado" en una dirección
			if (ix + iz) % 2 == 0:
				idx.append_array([a, b, d, a, d, c])
			else:
				idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.name = "Trozo_%d_%d" % [x0 / CHUNK, z0 / CHUNK]
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	chunk_count += 1
	triangle_count += idx.size() / 3
	return mi

## Colisión: un HeightMapShape3D de toda la isla. La forma va centrada y con paso 1,
## así que se escala parejo por `cell` y las alturas se dividen por `cell`.
func _build_collision(t: TerrainData) -> void:
	var body := StaticBody3D.new()
	body.name = "ColisionTerreno"
	body.collision_layer = 1
	var shape := HeightMapShape3D.new()
	shape.map_width = t.size + 1
	shape.map_depth = t.size + 1
	var scaled := PackedFloat32Array()
	scaled.resize(t.heights.size())
	for i in t.heights.size():
		scaled[i] = t.heights[i] / t.cell
	shape.map_data = scaled
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3.ONE * t.cell
	body.add_child(cs)
	body.position = Vector3(t.world_size() * 0.5, 0.0, t.world_size() * 0.5)
	add_child(body)
