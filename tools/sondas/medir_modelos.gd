extends SceneTree
func _initialize() -> void:
	for d in ["res://assets/trees/salmar/", "res://assets/ground/salmar/", "res://assets/buildings/salmar/", "res://assets/boats/"]:
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".glb"): continue
			var n: Node3D = load(d + f).instantiate()
			var box := AABB()
			var first := true
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var a: AABB = mi.get_aabb()
				var xf: Transform3D = mi.transform
				var p = mi.get_parent()
				while p != null and p != n:
					xf = p.transform * xf
					p = p.get_parent()
				a = xf * a
				box = a if first else box.merge(a)
				first = false
			print("MODELO ", f, " tamaño ", box.size.snapped(Vector3.ONE * 0.01))
			n.free()
	quit()
