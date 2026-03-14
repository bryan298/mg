class_name WorldTerrain
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldTerrain.gd — Malla de Terreno Chunked (sin LOD)
##  4×4 = 16 chunks, con aceleración C++ opcional
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world

func build_terrain_mesh() -> void:
	var ws: float = w.world_size * 2.0
	var chunk_count: int = 4
	var chunk_res: int = 32
	
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.metallic_specular = 0.12
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	if w._world_gen_cpp:
		# ══════════════════════════════════════════════
		#  C++ PATH: genera datos de todos los chunks de una vez
		# ══════════════════════════════════════════════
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
		# ══════════════════════════════════════════════
		#  GDSCRIPT FALLBACK: chunk por chunk con yields
		# ══════════════════════════════════════════════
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
						
						if h0 < 0.0 and h1 < 0.0 and h2 < 0.0 and h3 < 0.0:
							continue
						
						has_land = true

						var p: Array[Vector3] = [
							Vector3(x0, h0, z0), Vector3(x1, h1, z0),
							Vector3(x0, h2, z1), Vector3(x1, h3, z1),
						]
						var col: Array[Color] = [
							w._get_ground_color(x0, z0), w._get_ground_color(x1, z0),
							w._get_ground_color(x0, z1), w._get_ground_color(x1, z1),
						]

						var n1: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
						st.set_normal(n1)
						st.set_color(col[0]); st.add_vertex(p[0])
						st.set_color(col[1]); st.add_vertex(p[1])
						st.set_color(col[2]); st.add_vertex(p[2])

						var n2: Vector3 = (p[3] - p[1]).cross(p[2] - p[1]).normalized()
						st.set_normal(n2)
						st.set_color(col[1]); st.add_vertex(p[1])
						st.set_color(col[3]); st.add_vertex(p[3])
						st.set_color(col[2]); st.add_vertex(p[2])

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
	
	# ══ NavigationRegion3D — pathfinding para entidades ══
	var nav_region := NavigationRegion3D.new()
	nav_region.name = "NavRegion"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 2.0
	nav_mesh.agent_max_slope = 70.0
	nav_mesh.cell_size = 2.0
	nav_mesh.cell_height = 0.5
	nav_mesh.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_WATERSHED
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_MESH_INSTANCES
	nav_mesh.filter_walkable_low_height_spans = true
	nav_region.navigation_mesh = nav_mesh
	w._terrain_node.add_child(nav_region)
	nav_region.bake_navigation_mesh(true) # Fire-and-forget en hilo secundario
	if OS.is_debug_build():
		print("[World] 🗺️ NavigationMesh baking en hilo secundario...")
