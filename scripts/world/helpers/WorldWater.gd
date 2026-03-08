class_name WorldWater
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldWater.gd — Construcción de ríos y lagos
## ═══════════════════════════════════════════════════════════

var w: Variant  # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world


func build_river() -> void:
	var ws: float = w.world_size * 2.0
	var segs: int = 80
	var step: float = ws / float(segs)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs):
		var z0: float = i * step
		var z1: float = (i + 1) * step
		var x0: float = w._get_river_x(z0)
		var x1: float = w._get_river_x(z1)
		var hw0: float = w._get_river_width(z0) * 0.5
		var hw1: float = w._get_river_width(z1) * 0.5
		var y: float = 0.05

		var a := Vector3(x0 - hw0, y, z0)
		var b := Vector3(x0 + hw0, y, z0)
		var c := Vector3(x1 - hw1, y, z1)
		var d := Vector3(x1 + hw1, y, z1)
		st.set_normal(Vector3.UP)
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)

	var mi := MeshInstance3D.new()
	mi.name = "RiverMesh"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.48, 0.72, 0.92)
	mat.roughness = 0.04
	mat.metallic = 0.35
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.18, 0.38)
	mat.emission_energy_multiplier = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	w._water_node.add_child(mi)

	build_riverbanks(segs, step)


func build_riverbanks(segs: int, step: float) -> void:
	for side in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var z0: float = i * step
			var z1: float = (i + 1) * step
			var x0: float = w._get_river_x(z0)
			var x1: float = w._get_river_x(z1)
			var hw0: float = w._get_river_width(z0) * 0.5
			var hw1: float = w._get_river_width(z1) * 0.5
			var bw: float = randf_range(2.5, 4.5)
			var inner0 := Vector3(x0 + hw0 * side, 0.025, z0)
			var outer0 := Vector3(x0 + (hw0 + bw) * side, 0.025, z0)
			var inner1 := Vector3(x1 + hw1 * side, 0.025, z1)
			var outer1 := Vector3(x1 + (hw1 + bw) * side, 0.025, z1)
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


func build_lakes() -> void:
	for lake in w._lakes:
		var lc: Vector3 = lake.center
		var lr: float = lake.radius
		var segs: int = 56

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0: float = float(i) / float(segs) * TAU
			var a1: float = float(i+1) / float(segs) * TAU
			var r0: float = lr + w._micro_noise.get_noise_2d(cos(a0)*8, sin(a0)*8) * lr * 0.28
			var r1: float = lr + w._micro_noise.get_noise_2d(cos(a1)*8, sin(a1)*8) * lr * 0.28
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(lc.x, 0.05, lc.z))
			st.add_vertex(Vector3(lc.x + cos(a0)*r0, 0.05, lc.z + sin(a0)*r0))
			st.add_vertex(Vector3(lc.x + cos(a1)*r1, 0.05, lc.z + sin(a1)*r1))
		var mi := MeshInstance3D.new()
		mi.name = "Lake"
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.42, 0.65, 0.90)
		mat.roughness = 0.04
		mat.metallic = 0.4
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.05, 0.18, 0.38)
		mat.emission_energy_multiplier = 0.3
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		w._water_node.add_child(mi)

		# Lirios
		if not w._lily_scenes.is_empty():
			for _l in range(randi_range(4, 10)):
				var ang: float = randf() * TAU
				var rd: float = randf_range(1.5, lr * 0.65)
				var lily: Node3D = w._pick(w._lily_scenes).instantiate()
				lily.position = Vector3(lc.x + cos(ang)*rd, 0.06, lc.z + sin(ang)*rd)
				lily.rotation.y = randf() * TAU
				lily.scale = Vector3.ONE * randf_range(0.9, 1.4)
				w._water_node.add_child(lily)


func build_river_details() -> void:
	var ws: float = w.world_size * 2.0
	# Canoas
	if w._canoe_scene:
		for _i in range(randi_range(1, 3)):
			var z: float = randf_range(15, ws - 15)
			var rx: float = w._get_river_x(z)
			var rw: float = w._get_river_width(z) * 0.5
			var canoe: Node3D = w._canoe_scene.instantiate()
			canoe.position = Vector3(rx + randf_range(-rw*0.3, rw*0.3), 0.08, z)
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
