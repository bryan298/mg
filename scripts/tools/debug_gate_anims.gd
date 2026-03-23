extends SceneTree

func _init():
	var path = "res://assets/buildings/palisade_gate.glb"
	if not ResourceLoader.exists(path):
		pass # print("❌ Archivo no existe: %s" % path)
		quit()
		return
	
	var packed: PackedScene = load(path)
	if not packed:
		pass # print("❌ No se pudo cargar: %s" % path)
		quit()
		return
	
	var instance = packed.instantiate()
	pass # print("═══ PALISADE GATE DIAGNÓSTICO ═══")
	pass # print("Nodo raíz: %s (%s)" % [instance.name, instance.get_class()])
	_print_tree(instance, 0)
	
	var anim_player = _find_anim(instance)
	if anim_player:
		pass # print("\n✅ AnimationPlayer encontrado: %s" % anim_player.name)
		pass # print("   Animaciones disponibles:")
		for anim_name in anim_player.get_animation_list():
			var anim = anim_player.get_animation(anim_name)
			pass # print("   - '%s' (duración: %.2fs, tracks: %d)" % [anim_name, anim.length, anim.get_track_count()])
	else:
		pass # print("\n❌ NO se encontró AnimationPlayer")
	
	instance.free()
	quit()

func _print_tree(node: Node, depth: int):
	var indent = "  ".repeat(depth)
	var extra = ""
	if node is AnimationPlayer:
		extra = " ← ANIMATION PLAYER"
	elif node is MeshInstance3D:
		extra = " (mesh)"
	elif node is Skeleton3D:
		extra = " ← SKELETON"
	pass # print("%s%s (%s)%s" % [indent, node.name, node.get_class(), extra])
	for child in node.get_children():
		_print_tree(child, depth + 1)

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var result = _find_anim(child)
		if result:
			return result
	return null
