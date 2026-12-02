extends SceneTree
var m
var t := 0
func _initialize():
	m = load("res://assets/characters/villager_salmar.glb").instantiate()
	root.add_child(m)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	for lib in ap.get_animation_library_list():
		for a in ap.get_animation_library(lib).get_animation_list():
			if a == "Idle_3": ap.play(a if lib == "" else lib + "/" + a)
func _process(_d):
	t += 1
	if t < 5: return false
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var hi := sk.find_bone("mixamorigHead")
	var g: Transform3D = sk.global_transform * sk.get_bone_global_pose(hi)
	var inv := g.affine_inverse()
	var fwd: Vector3 = (inv.basis * Vector3(0, 0, 1)).normalized()
	var up: Vector3 = (inv.basis * Vector3(0, 1, 0)).normalized()
	var right: Vector3 = (inv.basis * Vector3(-1, 0, 0)).normalized()
	print("CABEZA origen mundo ", g.origin, " escala ", g.basis.get_scale())
	print("FRENTE en local del hueso (Godot) ", fwd.snapped(Vector3.ONE * 0.01))
	print("ARRIBA en local del hueso (Godot) ", up.snapped(Vector3.ONE * 0.01))
	print("DERECHA del personaje en local (Godot) ", right.snapped(Vector3.ONE * 0.01))
	for bn in ["mixamorigNeck", "mixamorigLeftShoulder", "mixamorigLeftArm", "mixamorigRightArm", "mixamorigSpine2"]:
		var bi := sk.find_bone(bn)
		var gp: Vector3 = sk.global_transform * sk.get_bone_global_pose(bi).origin
		print("HUESO ", bn, " en local de la cabeza ", (inv * gp).snapped(Vector3.ONE * 0.005))
	# Puntos de la malla de la cabeza: vertices de cada superficie en el espacio del hueso
	var mi: MeshInstance3D = null
	for n in m.find_children("*", "MeshInstance3D", true, false):
		if n.mesh and n.mesh.get_surface_count() >= 5: mi = n
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s)
		var nm: String = mat.resource_name if mat else "?"
		if nm in ["Material.001", "piel", "barba", "tunica"]:
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var weights = arr[Mesh.ARRAY_WEIGHTS]
			var lo := Vector3.INF; var hi3 := -Vector3.INF
			var n_ok := 0
			for i in verts.size():
				# piel en pose: skin con los huesos
				var p := Vector3.ZERO
				var wsum := 0.0
				for k in 4:
					var b: int = bones[i * 4 + k]; var w: float = weights[i * 4 + k]
					if w <= 0.0: continue
					var bt: Transform3D = sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()
					p += (bt * verts[i]) * w; wsum += w
				if wsum <= 0.0: continue
				var lp: Vector3 = inv * (sk.global_transform * (p / wsum))
				if nm == "piel" and lp.y < -0.15: continue
				if nm == "tunica" and (lp.y < -0.45 or lp.y > 0.0): continue
				lo = lo.min(lp); hi3 = hi3.max(lp); n_ok += 1
			print("SUPERFICIE ", nm, " verts=", n_ok, " min=", lo.snapped(Vector3.ONE * 0.005), " max=", hi3.snapped(Vector3.ONE * 0.005))
	quit()
	return false
