class_name WorldWater
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldWater.gd — Construcción de ríos, tributarios y lagos
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world


func build_river() -> void:
	var pts: PackedVector2Array = w._river_points
	if pts.size() < 2: return
	
	# Precalcular perpendiculares PROMEDIADAS en cada punto
	# Esto evita los "dientes de sierra" donde los segmentos se unen
	var perps: Array[Vector2] = []
	for i in range(pts.size()):
		var dir: Vector2
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			# Promediar dirección del segmento anterior y posterior
			var d0: Vector2 = (pts[i] - pts[i - 1]).normalized()
			var d1: Vector2 = (pts[i + 1] - pts[i]).normalized()
			dir = (d0 + d1).normalized()
		perps.append(Vector2(-dir.y, dir.x))
	
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = 0.05
	
	for i in range(pts.size() - 1):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		
		if w.get_height(p0.x, p0.y) < -0.1 and w.get_height(p1.x, p1.y) < -0.1:
			continue
			
		var t0: float = w._river_seg_lengths[i]
		var t1: float = w._river_seg_lengths[i + 1]
		var hw0: float = w._get_river_width_at_t(t0) * 0.5
		var hw1: float = w._get_river_width_at_t(t1) * 0.5
		
		var prp0: Vector2 = perps[i]
		var prp1: Vector2 = perps[i + 1]
		
		var a := Vector3(p0.x - prp0.x * hw0, y, p0.y - prp0.y * hw0)
		var b := Vector3(p0.x + prp0.x * hw0, y, p0.y + prp0.y * hw0)
		var c := Vector3(p1.x - prp1.x * hw1, y, p1.y - prp1.y * hw1)
		var d := Vector3(p1.x + prp1.x * hw1, y, p1.y + prp1.y * hw1)
		st.set_normal(Vector3.UP)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
	
	var mi := MeshInstance3D.new()
	mi.name = "RiverMesh"
	mi.mesh = st.commit()
	mi.material_override = _make_water_material(Color(0.18, 0.48, 0.72, 0.92))
	w._water_node.add_child(mi)
	
	_build_riverbanks()
	_build_tributaries()


func _build_riverbanks() -> void:
	var pts: PackedVector2Array = w._river_points
	if pts.size() < 2: return
	
	# Precalcular perpendiculares promediadas (misma técnica que build_river)
	var perps: Array[Vector2] = []
	for i in range(pts.size()):
		var dir: Vector2
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			var d0: Vector2 = (pts[i] - pts[i - 1]).normalized()
			var d1: Vector2 = (pts[i + 1] - pts[i]).normalized()
			dir = (d0 + d1).normalized()
		perps.append(Vector2(-dir.y, dir.x))
	
	for side in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(pts.size() - 1):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			
			if w.get_height(p0.x, p0.y) < -0.1 and w.get_height(p1.x, p1.y) < -0.1:
				continue
				
			var t0: float = w._river_seg_lengths[i]
			var t1: float = w._river_seg_lengths[i + 1]
			var hw0: float = w._get_river_width_at_t(t0) * 0.5
			var hw1: float = w._get_river_width_at_t(t1) * 0.5
			var bw: float = randf_range(1.5, 3.0)
			
			var prp0: Vector2 = perps[i] * side
			var prp1: Vector2 = perps[i + 1] * side
			
			var inner0 := Vector3(p0.x + prp0.x * hw0, 0.025, p0.y + prp0.y * hw0)
			var outer0 := Vector3(p0.x + prp0.x * (hw0 + bw), 0.025, p0.y + prp0.y * (hw0 + bw))
			var inner1 := Vector3(p1.x + prp1.x * hw1, 0.025, p1.y + prp1.y * hw1)
			var outer1 := Vector3(p1.x + prp1.x * (hw1 + bw), 0.025, p1.y + prp1.y * (hw1 + bw))
			st.set_normal(Vector3.UP)
			st.add_vertex(inner0); st.add_vertex(outer0); st.add_vertex(inner1)
			st.add_vertex(outer0); st.add_vertex(outer1); st.add_vertex(inner1)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.58, 0.50, 0.34)
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		w._water_node.add_child(mi)


func build_riverbanks(_segs: int, _step: float) -> void:
	# Legacy — ya no se usa, delegado a _build_riverbanks()
	_build_riverbanks()


func _build_tributaries() -> void:
	for trib in w._tributaries:
		var pts: PackedVector2Array = trib.get("points", PackedVector2Array())
		if pts.size() < 2: continue
		
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var total: int = pts.size()
		
		for i in range(total - 1):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			
			if w.get_height(p0.x, p0.y) < -0.1 and w.get_height(p1.x, p1.y) < -0.1:
				continue
				
			var lt0: float = float(i) / float(total - 1)
			var lt1: float = float(i + 1) / float(total - 1)
			var hw0: float = w._get_trib_width(trib, lt0) * 0.5
			var hw1: float = w._get_trib_width(trib, lt1) * 0.5
			var y: float = 0.05
			
			var dir: Vector2 = (p1 - p0).normalized()
			var perp := Vector2(-dir.y, dir.x)
			
			var a := Vector3(p0.x - perp.x * hw0, y, p0.y - perp.y * hw0)
			var b := Vector3(p0.x + perp.x * hw0, y, p0.y + perp.y * hw0)
			var c := Vector3(p1.x - perp.x * hw1, y, p1.y - perp.y * hw1)
			var d := Vector3(p1.x + perp.x * hw1, y, p1.y + perp.y * hw1)
			st.set_normal(Vector3.UP)
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
		
		var mi := MeshInstance3D.new()
		mi.name = "Tributary"
		mi.mesh = st.commit()
		mi.material_override = _make_water_material(Color(0.20, 0.50, 0.70, 0.88))
		w._water_node.add_child(mi)
		
		# Orillas del tributario
		_build_tributary_banks(trib)


func _build_tributary_banks(trib: Dictionary) -> void:
	var pts: PackedVector2Array = trib.get("points", PackedVector2Array())
	if pts.size() < 2: return
	var total: int = pts.size()
	
	for side in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(total - 1):
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			
			if w.get_height(p0.x, p0.y) < -0.1 and w.get_height(p1.x, p1.y) < -0.1:
				continue
				
			var lt0: float = float(i) / float(total - 1)
			var lt1: float = float(i + 1) / float(total - 1)
			var hw0: float = w._get_trib_width(trib, lt0) * 0.5
			var hw1: float = w._get_trib_width(trib, lt1) * 0.5
			var bw: float = randf_range(0.8, 1.5)
			
			var dir: Vector2 = (p1 - p0).normalized()
			var perp: Vector2 = Vector2(-dir.y, dir.x) * side
			
			var inner0 := Vector3(p0.x + perp.x * hw0, 0.025, p0.y + perp.y * hw0)
			var outer0 := Vector3(p0.x + perp.x * (hw0 + bw), 0.025, p0.y + perp.y * (hw0 + bw))
			var inner1 := Vector3(p1.x + perp.x * hw1, 0.025, p1.y + perp.y * hw1)
			var outer1 := Vector3(p1.x + perp.x * (hw1 + bw), 0.025, p1.y + perp.y * (hw1 + bw))
			st.set_normal(Vector3.UP)
			st.add_vertex(inner0); st.add_vertex(outer0); st.add_vertex(inner1)
			st.add_vertex(outer0); st.add_vertex(outer1); st.add_vertex(inner1)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.48, 0.32)
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		w._water_node.add_child(mi)


func build_lakes() -> void:
	for lake in w._lakes:
		var lc: Vector3 = lake.center
		var segs: int = 96 # Muchos segmentos para formas org\u00e1nicas con l\u00f3bulos

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0: float = float(i) / float(segs) * TAU
			var a1: float = float(i + 1) / float(segs) * TAU
			# Usar la función orgánica de deformación del WorldGenerator
			var r0: float = w._get_lake_radius_at(lake, a0)
			var r1: float = w._get_lake_radius_at(lake, a1)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(lc.x, 0.05, lc.z))
			st.add_vertex(Vector3(lc.x + cos(a0) * r0, 0.05, lc.z + sin(a0) * r0))
			st.add_vertex(Vector3(lc.x + cos(a1) * r1, 0.05, lc.z + sin(a1) * r1))
		var mi := MeshInstance3D.new()
		mi.name = "Lake"
		mi.mesh = st.commit()
		mi.material_override = _make_water_material(Color(0.14, 0.42, 0.65, 0.90))
		w._water_node.add_child(mi)

		# Orilla orgánica del lago
		_build_lake_shore(lake, lc, segs)

		# Lirios
		if not w._lily_scenes.is_empty():
			for _l in range(randi_range(4, 10)):
				var ang: float = randf() * TAU
				var r_at: float = w._get_lake_radius_at(lake, ang)
				var rd: float = randf_range(1.5, r_at * 0.65)
				var lily: Node3D = w._pick(w._lily_scenes).instantiate()
				lily.position = Vector3(lc.x + cos(ang) * rd, 0.06, lc.z + sin(ang) * rd)
				lily.rotation.y = randf() * TAU
				lily.scale = Vector3.ONE * randf_range(0.9, 1.4)
				w._water_node.add_child(lily)


func _build_lake_shore(lake: Dictionary, lc: Vector3, segs: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var r0: float = w._get_lake_radius_at(lake, a0)
		var r1: float = w._get_lake_radius_at(lake, a1)
		var bw0: float = randf_range(1.5, 3.0)
		var bw1: float = randf_range(1.5, 3.0)
		var inner0 := Vector3(lc.x + cos(a0) * r0, 0.025, lc.z + sin(a0) * r0)
		var outer0 := Vector3(lc.x + cos(a0) * (r0 + bw0), 0.025, lc.z + sin(a0) * (r0 + bw0))
		var inner1 := Vector3(lc.x + cos(a1) * r1, 0.025, lc.z + sin(a1) * r1)
		var outer1 := Vector3(lc.x + cos(a1) * (r1 + bw1), 0.025, lc.z + sin(a1) * (r1 + bw1))
		st.set_normal(Vector3.UP)
		st.add_vertex(inner0); st.add_vertex(outer0); st.add_vertex(inner1)
		st.add_vertex(outer0); st.add_vertex(outer1); st.add_vertex(inner1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.48, 0.32)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	w._water_node.add_child(mi)


func _make_water_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.04
	mat.metallic = 0.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.18, 0.38)
	mat.emission_energy_multiplier = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func build_river_details() -> void:
	var ws: float = w.world_size * 2.0
	# Canoas
	if w._canoe_scene:
		for _i in range(randi_range(1, 3)):
			var z: float = randf_range(15, ws - 15)
			var rx: float = w._get_river_x(z)
			var rw: float = w._get_river_width(z) * 0.5
			var canoe: Node3D = w._canoe_scene.instantiate()
			canoe.position = Vector3(rx + randf_range(-rw * 0.3, rw * 0.3), 0.08, z)
			canoe.rotation.y = randf_range(-0.3, 0.3)
			canoe.scale = Vector3.ONE * randf_range(0.7, 1.0)
			w._water_node.add_child(canoe)
	# Puentes
	if not w._bridge_scenes.is_empty():
		var bridge_z: float = ws * randf_range(0.3, 0.7)
		var bx: float = w._get_river_x(bridge_z)
		var bridge: Node3D = w._pick(w._bridge_scenes).instantiate()
		bridge.position = Vector3(bx, w.get_height(bx, bridge_z) + 0.2, bridge_z)
		bridge.rotation.y = PI * 0.5
		bridge.scale = Vector3.ONE * 1.2
		w._water_node.add_child(bridge)
