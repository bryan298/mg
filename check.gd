extends SceneTree

func _init():
	var packed = load("res://assets/buildings/medieval_house.glb")
	if not packed:
		print("Failed to load model")
		quit()
		return
		
	var inst = packed.instantiate()
	var aabb = _get_aabb(inst)
	print("Model AABB size: ", aabb.size)
	print("Model AABB position: ", aabb.position)
	
	quit()

func _get_aabb(node: Node) -> AABB:
	var total_aabb = AABB()
	var first = true
	var queue = [node]
	
	while queue.size() > 0:
		var curr = queue.pop_front()
		if curr is MeshInstance3D:
			var m_aabb = curr.get_aabb()
			if first:
				total_aabb = m_aabb
				first = false
			else:
				total_aabb = total_aabb.merge(m_aabb)
		for c in curr.get_children():
			queue.append(c)
	return total_aabb
