class_name TerrainMeshBuilder
extends RefCounted
## Construye el mesh del terreno en chunks con colisión selectiva.
## Extraído de WorldGenerator3D para responsabilidad única.

var _world = null  # WorldGenerator3D

func _init(world) -> void:
	_world = world

func build() -> void:
	"""Genera el mesh del terreno en chunks y lo añade al nodo contenedor."""
	var gs: int = _world.grid_size
	var chunk_count: int = 6
	var step: int = 3
	@warning_ignore("integer_division")
	var cells_per_chunk: int = gs / chunk_count
	# Shader de terreno propio (assets/shaders/terrain.gdshader). Si faltara,
	# vuelve al material plano de antes.
	var mat: Material
	var shader: Shader = load("res://assets/shaders/terrain.gdshader") if ResourceLoader.exists("res://assets/shaders/terrain.gdshader") else null
	if shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("sea_level", _world.sea_level)
		mat = sm
		_world.set_meta("terrain_material", sm)
	else:
		var flat := StandardMaterial3D.new()
		flat.vertex_color_use_as_albedo = true
		flat.roughness = 1.0
		flat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		flat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = flat
	var pending: Array = []
	var om_size: int = _world._ocean_mask.size()
	for chunk_z in range(chunk_count):
		for chunk_x in range(chunk_count):
			var start_x: int = chunk_x * cells_per_chunk
			var start_z: int = chunk_z * cells_per_chunk
			var end_x: int = mini(start_x + cells_per_chunk, gs)
			var end_z: int = mini(start_z + cells_per_chunk, gs)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			# Normales suaves: antes cada triángulo tenía su propia normal y color y las
			# colinas se veían facetadas en manchones.
			st.set_smooth_group(0)
			var has_land: bool = false
			var w_om: int = gs + 1
			for lz in range(start_z, end_z, step):
				for lx in range(start_x, end_x, step):
					var rx: int = mini(lx + step, gs)
					var rz: int = mini(lz + step, gs)
					var h00: float = _world._heights[lz * _world._hw + lx]
					var h10: float = _world._heights[lz * _world._hw + rx]
					var h01: float = _world._heights[rz * _world._hw + lx]
					var h11: float = _world._heights[rz * _world._hw + rx]
					if maxf(maxf(h00, h10), maxf(h01, h11)) < _world.sea_level - 8.0:
						continue
					has_land = true
					var om_idx: int = lz * w_om + lx
					var is_ocean: bool = om_idx >= 0 and om_idx < om_size and _world._ocean_mask[om_idx] == 1
					var fx: float = float(lx)
					var fz: float = float(lz)
					var fs: float = float(step)
					var v0 := Vector3(fx, h00, fz)
					var v1 := Vector3(fx + fs, h10, fz)
					var v2 := Vector3(fx, h01, fz + fs)
					var v3 := Vector3(fx + fs, h11, fz + fs)
					# Color por VÉRTICE (no por triángulo): el shader interpola sin escalones.
					var c00: Color = _world._biome_color(h00, lx, lz, is_ocean)
					var c10: Color = _world._biome_color(h10, rx, lz, is_ocean)
					var c01: Color = _world._biome_color(h01, lx, rz, is_ocean)
					var c11: Color = _world._biome_color(h11, rx, rz, is_ocean)
					st.set_color(c00); st.add_vertex(v0)
					st.set_color(c01); st.add_vertex(v2)
					st.set_color(c10); st.add_vertex(v1)
					st.set_color(c10); st.add_vertex(v1)
					st.set_color(c01); st.add_vertex(v2)
					st.set_color(c11); st.add_vertex(v3)
			if not has_land:
				continue
			st.generate_normals()
			var mi := MeshInstance3D.new()
			mi.name = "Terrain_%d_%d" % [chunk_x, chunk_z]
			mi.mesh = st.commit()
			if mi.mesh.get_surface_count() == 0:
				mi.free()
				continue
			mi.mesh.surface_set_material(0, mat)
			var cx_f: float = float(start_x + end_x) * 0.5
			var cz_f: float = float(start_z + end_z) * 0.5
			var pcx: float = _world._island_gen.islands[0].center.x * float(gs)
			var pcz: float = _world._island_gen.islands[0].center.y * float(gs)
			var cd: float = Vector2(cx_f - pcx, cz_f - pcz).length()
			pending.append([mi, cd])
	for entry in pending:
		_world._terrain_node.add_child(entry[0])
		if entry[1] < 350.0:
			# Deferir la creación de colisión para no bloquear la carga
			entry[0].call_deferred("create_trimesh_collision")

