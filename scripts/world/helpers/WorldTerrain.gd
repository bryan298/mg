class_name WorldTerrain
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldTerrain.gd — Malla de Terreno Chunked
## ═══════════════════════════════════════════════════════════
var w: Variant

func _init(world) -> void:
	w = world

func build_terrain_mesh() -> void:
	var ws: float = w.world_size * 2.0
	var chunk_count: int = 6
	var chunk_res: int = 48

	var mat := _create_terrain_shader()

	if w._world_gen_cpp:
		var chunks: Array = w._world_gen_cpp.generate_terrain_chunks(w, ws, chunk_count, chunk_res)
		for chunk_data in chunks:
			if not chunk_data["has_land"]:
				continue

			var vertices: PackedVector3Array = chunk_data["vertices"]
			var chunk_normals: PackedVector3Array = chunk_data["normals"]
			var colors: PackedColorArray = chunk_data["colors"]

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in vertices.size():
				st.set_normal(chunk_normals[i])
				st.set_color(colors[i])
				st.add_vertex(vertices[i])

			var mi := MeshInstance3D.new()
			mi.name = "Terrain_%d_%d" % [chunk_data["cx"], chunk_data["cz"]]
			mi.mesh = st.commit()
			mi.material_override = mat
			w._terrain_node.add_child(mi)
			mi.create_trimesh_collision()

		if OS.is_debug_build():
			print("[World] 🗺️ Terreno: %d chunks (%dx%d), res=%d [C++]" % [
			chunk_count * chunk_count, chunk_count, chunk_count, chunk_res])
	else:
		var chunk_size: float = ws / float(chunk_count)
		var step: float = chunk_size / float(chunk_res)

		for cx in range(chunk_count):
			for cz in range(chunk_count):
				var origin_x: float = cx * chunk_size
				var origin_z: float = cz * chunk_size

				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var has_land: bool = false

				for gx in range(chunk_res):
					for gz in range(chunk_res):
						var x0: float = origin_x + gx * step
						var z0: float = origin_z + gz * step
						var x1: float = x0 + step
						var z1: float = z0 + step

						var h0: float = w.get_height(x0, z0)
						var h1: float = w.get_height(x1, z0)
						var h2: float = w.get_height(x0, z1)
						var h3: float = w.get_height(x1, z1)

						if h0 < -0.5 and h1 < -0.5 and h2 < -0.5 and h3 < -0.5:
							continue

						has_land = true

						var p: Array[Vector3] = [
							Vector3(x0, maxf(h0, -0.3), z0),
							Vector3(x1, maxf(h1, -0.3), z0),
							Vector3(x0, maxf(h2, -0.3), z1),
							Vector3(x1, maxf(h3, -0.3), z1),
						]

						var col: Array[Color] = [
							_boost_color(w._get_ground_color(x0, z0)),
							_boost_color(w._get_ground_color(x1, z0)),
							_boost_color(w._get_ground_color(x0, z1)),
							_boost_color(w._get_ground_color(x1, z1)),
						]

						var n1: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
						var flat_col1: Color = _mix3(col[0], col[1], col[2])
						st.set_normal(n1); st.set_color(flat_col1); st.add_vertex(p[0])
						st.set_normal(n1); st.set_color(flat_col1); st.add_vertex(p[1])
						st.set_normal(n1); st.set_color(flat_col1); st.add_vertex(p[2])

						var n2: Vector3 = (p[3] - p[1]).cross(p[2] - p[1]).normalized()
						var flat_col2: Color = _mix3(col[1], col[3], col[2])
						st.set_normal(n2); st.set_color(flat_col2); st.add_vertex(p[1])
						st.set_normal(n2); st.set_color(flat_col2); st.add_vertex(p[3])
						st.set_normal(n2); st.set_color(flat_col2); st.add_vertex(p[2])

				if not has_land:
					continue

				var mi := MeshInstance3D.new()
				mi.name = "Terrain_%d_%d" % [cx, cz]
				mi.mesh = st.commit()
				mi.material_override = mat
				w._terrain_node.add_child(mi)
				mi.create_trimesh_collision()

				await w.get_tree().process_frame

		if OS.is_debug_build():
			print("[World] 🗺️ Terreno: %d chunks (%dx%d), res=%d [GDScript]" % [
			chunk_count * chunk_count, chunk_count, chunk_count, chunk_res])

	# ══ NavigationRegion3D ══
	var nav_region := NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_slope = 70.0
	nav_mesh.cell_size = 1.5
	nav_mesh.cell_height = 0.4
	nav_mesh.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_WATERSHED
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_MESH_INSTANCES
	nav_mesh.filter_walkable_low_height_spans = true
	nav_region.navigation_mesh = nav_mesh
	w._terrain_node.add_child(nav_region)
	nav_region.bake_navigation_mesh(true)

	if OS.is_debug_build():
		print("[World] 🗺️ NavigationMesh baking en hilo secundario...")


func _create_terrain_shader() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec3 base_color = COLOR.rgb;
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wxz = world_pos.xz;

	float greenness = base_color.g - max(base_color.r, base_color.b);
	float is_grass = smoothstep(-0.02, 0.08, greenness);
	float sandy = smoothstep(0.55, 0.75, base_color.r + base_color.g)
	            * (1.0 - smoothstep(0.08, 0.25, abs(base_color.r - base_color.g)));
	is_grass *= (1.0 - sandy);

	float n_big  = vnoise(wxz * 0.06);
	float n_med  = vnoise(wxz * 0.25 + 50.0);
	float n_fine = vnoise(wxz * 2.5 + 100.0);

	vec3 col = base_color;
	if (is_grass > 0.01) {
		float big_var = (n_big - 0.5) * 0.10;
		col.rgb += vec3(big_var * 0.7, big_var, big_var * 0.4);
		float med_var = (n_med - 0.5) * 0.08;
		col.r += med_var * 0.5;
		col.g += med_var * 0.3;
		col.b -= med_var * 0.4;
		col += (n_fine - 0.5) * 0.04 * is_grass;
	}
	col = clamp(col, vec3(0.0), vec3(1.0));
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.0;
	METALLIC = 0.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


func _boost_color(c: Color) -> Color:
	var max_c: float = maxf(maxf(c.r, c.g), c.b)
	var min_c: float = minf(minf(c.r, c.g), c.b)
	var delta: float = max_c - min_c
	var v: float = max_c
	var s: float = 0.0 if max_c == 0.0 else delta / max_c
	var h: float = 0.0

	if delta == 0.0:
		h = 0.0
	elif max_c == c.r:
		h = fmod((c.g - c.b) / delta, 6.0) / 6.0
	elif max_c == c.g:
		h = ((c.b - c.r) / delta + 2.0) / 6.0
	else:
		h = ((c.r - c.g) / delta + 4.0) / 6.0
	if h < 0.0: h += 1.0

	s = minf(s * 1.55, 1.0)
	v = minf(v * 1.15, 1.0)

	if s == 0.0:
		return Color(v, v, v, c.a)
	var i: int = int(h * 6.0)
	var f: float = h * 6.0 - float(i)
	var p: float = v * (1.0 - s)
	var q: float = v * (1.0 - f * s)
	var t: float = v * (1.0 - (1.0 - f) * s)
	match i % 6:
		0: return Color(v, t, p, c.a)
		1: return Color(q, v, p, c.a)
		2: return Color(p, v, t, c.a)
		3: return Color(p, q, v, c.a)
		4: return Color(t, p, v, c.a)
		5: return Color(v, p, q, c.a)
	return c


func _mix3(a: Color, b: Color, c: Color) -> Color:
	return Color(
		(a.r + b.r + c.r) / 3.0,
		(a.g + b.g + c.g) / 3.0,
		(a.b + b.b + c.b) / 3.0,
		1.0
	)
