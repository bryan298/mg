class_name WaterMeshBuilder
extends RefCounted
## Construye los meshes de agua: lago, océano, y texturas de máscara/gradiente.
## Extraído de WorldGenerator3D para responsabilidad única.

var _world = null  # WorldGenerator3D

func _init(world) -> void:
	_world = world

# ══════════════════════════════════════════════════════════════════════════════
# Lago
# ══════════════════════════════════════════════════════════════════════════════

func build_lake() -> void:
	var gs: int = _world.grid_size
	var y: float = _world.sea_level + 0.12

	var lake_cells: Dictionary = _world._lake_cells
	if lake_cells.is_empty():
		return

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var up := Vector3.UP
	var inv_gs: float = 1.0 / float(gs)

	var cell_count: int = lake_cells.size()
	vertices.resize(cell_count * 4)
	normals.resize(cell_count * 4)
	uvs.resize(cell_count * 4)
	indices.resize(cell_count * 6)
	var vi: int = 0
	var ii: int = 0

	for cell_key in lake_cells:
		var fx: float = float(cell_key.x)
		var fz: float = float(cell_key.y)
		vertices[vi] = Vector3(fx, y, fz)
		vertices[vi + 1] = Vector3(fx + 1.0, y, fz)
		vertices[vi + 2] = Vector3(fx, y, fz + 1.0)
		vertices[vi + 3] = Vector3(fx + 1.0, y, fz + 1.0)
		normals[vi] = up; normals[vi + 1] = up; normals[vi + 2] = up; normals[vi + 3] = up
		uvs[vi] = Vector2(fx * inv_gs, fz * inv_gs)
		uvs[vi + 1] = Vector2((fx + 1.0) * inv_gs, fz * inv_gs)
		uvs[vi + 2] = Vector2(fx * inv_gs, (fz + 1.0) * inv_gs)
		uvs[vi + 3] = Vector2((fx + 1.0) * inv_gs, (fz + 1.0) * inv_gs)
		indices[ii] = vi; indices[ii + 1] = vi + 2; indices[ii + 2] = vi + 1
		indices[ii + 3] = vi + 1; indices[ii + 4] = vi + 2; indices[ii + 5] = vi + 3
		vi += 4
		ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.name = "LakeWater"
	mi.mesh = arr_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("lake_water")
	if ResourceLoader.exists("res://assets/shaders/lake_water.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/lake_water.gdshader")
		arr_mesh.surface_set_material(0, mat)
	_world._water_node.add_child(mi)

# ══════════════════════════════════════════════════════════════════════════════
# Océano
# ══════════════════════════════════════════════════════════════════════════════

func build_ocean() -> void:
	var gs: int = _world.grid_size
	var margin: float = 800.0
	var size: float   = float(gs) + margin * 2.0

	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 200
	plane.subdivide_depth = 200

	var mask_tex := _generate_island_mask_texture()
	var coast_tex := _generate_coast_gradient_texture()

	var mi := MeshInstance3D.new()
	mi.name = "OceanWater"
	mi.mesh = plane
	mi.position = Vector3(float(gs) * 0.5, _world.sea_level + 0.05, float(gs) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("ocean_water")

	var mat := ShaderMaterial.new()
	var ocean_shader = load("res://assets/shaders/ocean.gdshader")
	if ocean_shader:
		mat.shader = ocean_shader
	else:
		push_error("[🪸 ERROR] Océano no cargó el archivo gdshader")

	mat.set_shader_parameter("island_mask_tex", mask_tex)
	mat.set_shader_parameter("coast_gradient_tex", coast_tex)
	mat.set_shader_parameter("mask_world_origin", Vector2(0.0, 0.0))
	mat.set_shader_parameter("mask_world_size", Vector2(float(gs), float(gs)))
	mat.set_shader_parameter("noise_tex", _generate_noise_texture())
	mat.set_shader_parameter("heightmap_tex", _generate_heightmap_texture())
	mat.set_shader_parameter("lake_mask_tex", _generate_lake_mask_texture())

	mi.material_override = mat
	_world._water_node.add_child(mi)

# ══════════════════════════════════════════════════════════════════════════════
# Texturas auxiliares
# ══════════════════════════════════════════════════════════════════════════════

func _generate_island_mask_texture() -> ImageTexture:
	"""Genera textura con island_mask para el shader del océano.
	Muestreo MAX en vecindario 3×3 para dilatar la máscara.
	Resolución reducida a gs/8 — suficiente para masking de baja frecuencia."""
	var gs: int = _world.grid_size
	var w: int = gs + 1
	@warning_ignore("integer_division")
	var hm_res: int = gs / 8
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RF)

	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 8, 0, gs)
			var src_z: int = clampi(hz * 8, 0, gs)
			# Muestreo MAX en vecindario 3×3 para dilatar máscara
			var mask_val: float = 0.0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var sx: int = clampi(src_x + dx * 2, 0, gs)
					var sz: int = clampi(src_z + dz * 2, 0, gs)
					var idx: int = sz * w + sx
					if idx >= 0 and idx < _world._island_masks.size():
						mask_val = maxf(mask_val, _world._island_masks[idx])
			img.set_pixel(hx, hz, Color(mask_val, 0.0, 0.0, 1.0))

	return ImageTexture.create_from_image(img)

func _generate_coast_gradient_texture() -> ImageTexture:
	"""Genera textura con dirección hacia costa usando shore_dist.
	Resolución reducida a gs/8 — suficiente para gradientes suaves."""
	var gs: int = _world.grid_size
	var w: int = gs + 1
	const MAX_COAST_DIST: int = 120

	@warning_ignore("integer_division")
	var hm_res: int = gs / 8
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RGBA8)

	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 8, 1, gs - 1)
			var src_z: int = clampi(hz * 8, 1, gs - 1)
			var idx: int = src_z * w + src_x
			var dist_here: float = _world._shore_dist[idx]

			if dist_here > 9000.0:
				img.set_pixel(hx, hz, Color(0.5, 0.5, 1.0, 1.0))
				continue

			var dr: float = _world._shore_dist[idx + 1]
			var dl: float = _world._shore_dist[idx - 1]
			var dd: float = _world._shore_dist[idx + w]
			var du: float = _world._shore_dist[idx - w]
			if dr > 9000.0: dr = dist_here
			if dl > 9000.0: dl = dist_here
			if dd > 9000.0: dd = dist_here
			if du > 9000.0: du = dist_here

			var gx: float = dr - dl
			var gz: float = dd - du
			var glen: float = sqrt(gx * gx + gz * gz)
			if glen > 0.001:
				gx /= glen
				gz /= glen
			else:
				gx = 0.0
				gz = 0.0

			var r_val: float = -gx * 0.5 + 0.5
			var g_val: float = -gz * 0.5 + 0.5
			var b_val: float = clampf(dist_here / float(MAX_COAST_DIST), 0.0, 1.0)
			img.set_pixel(hx, hz, Color(r_val, g_val, b_val, 1.0))

	return ImageTexture.create_from_image(img)

func _generate_noise_texture() -> ImageTexture:
	"""Genera textura de ruido 256×256 pre-baked para el shader del océano."""
	var size: int = 256
	var n := FastNoiseLite.new()
	n.seed = 42
	n.noise_type = FastNoiseLite.TYPE_VALUE
	n.frequency = 0.03
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	n.fractal_lacunarity = 2.1
	n.fractal_gain = 0.5
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in range(size):
		for x in range(size):
			var v: float = (n.get_noise_2d(float(x), float(y)) + 1.0) * 0.5
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)

func _generate_heightmap_texture() -> ImageTexture:
	"""Genera textura de alturas del terreno para suprimir olas sobre tierra.
	Resolución gs/8, kernel reducido a 5×5 — ahorro ~90% vs anterior."""
	var gs: int = _world.grid_size
	var w: int = gs + 1
	var sea: float = _world.sea_level
	@warning_ignore("integer_division")
	var hm_res: int = gs / 8
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RF)

	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 8, 0, gs)
			var src_z: int = clampi(hz * 8, 0, gs)
			# Altura MAX en vecindario 5×5 (radio ~20m con stride 8)
			var max_h: float = -99.0
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var sx: int = clampi(src_x + dx * 2, 0, gs)
					var sz: int = clampi(src_z + dz * 2, 0, gs)
					var idx: int = sz * w + sx
					if idx >= 0 and idx < _world._heights.size():
						max_h = maxf(max_h, _world._heights[idx])
			# Normalizar relativo al nivel del mar
			var h_norm: float = (max_h - sea) / 10.0
			img.set_pixel(hx, hz, Color(h_norm, 0.0, 0.0, 1.0))

	return ImageTexture.create_from_image(img)

func _generate_lake_mask_texture() -> ImageTexture:
	"""Genera textura que marca las celdas de lago para suprimir el océano debajo.
	Resolución gs/8 con dilatación 5×5 para cobertura completa."""
	var gs: int = _world.grid_size
	@warning_ignore("integer_division")
	var hm_res: int = gs / 8
	var img := Image.create(hm_res, hm_res, false, Image.FORMAT_RF)

	var lake_cells: Dictionary = _world._lake_cells
	if lake_cells.is_empty():
		return ImageTexture.create_from_image(img)

	for hz in range(hm_res):
		for hx in range(hm_res):
			var src_x: int = clampi(hx * 8, 0, gs)
			var src_z: int = clampi(hz * 8, 0, gs)
			var mask_val: float = 0.0
			# Muestreo MAX en vecindario 5×5 para dilatar máscara
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var sx: int = clampi(src_x + dx * 2, 0, gs)
					var sz: int = clampi(src_z + dz * 2, 0, gs)
					if lake_cells.has(Vector2i(sx, sz)):
						mask_val = 1.0
				if mask_val > 0.0:
					break
			img.set_pixel(hx, hz, Color(mask_val, 0.0, 0.0, 1.0))

	return ImageTexture.create_from_image(img)
