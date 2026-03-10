class_name VillagerWork
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerWork.gd — Lógica de trabajo: leñador, recolección, inventario
## ═══════════════════════════════════════════════════════════

const _FoodDB = preload("res://scripts/food/FoodDatabase3D.gd")

const FOOD_TYPES: Array[String] = ["berries", "apple", "cooked_meat", "vegetable", "bread", "raw_meat", "fish", "raw_wolf_meat", "stew", "smoked_meat"]

var v: Variant # Referencia al villager

# Cache de pilas de recursos (evita get_nodes_in_group cada llamada)
var _cached_piles: Array = []
var _pile_cache_timer: float = 0.0
const PILE_CACHE_TTL: float = 1.5 # Segundos de vida del cache

func _init(villager) -> void:
	v = villager

func _get_piles() -> Array:
	"""Obtener pilas cacheadas. Refresca cada 1.5s."""
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _pile_cache_timer > PILE_CACHE_TTL:
		_pile_cache_timer = now
		if v.is_inside_tree():
			_cached_piles = v.get_tree().get_nodes_in_group("resource_piles")
		else:
			_cached_piles = []
	return _cached_piles


# ═══ LEÑADOR ═══

func find_tree_to_chop() -> void:
	"""Busca el árbol más cercano y setea _target_tree_idx / _target_pos.
	LumberjackState lee _target_tree_idx para decidir la fase (no setear v.state aquí)."""
	var tm = v._tm
	if not tm:
		v._target_tree_idx = -1
		return
	
	var tree_idx: int = tm.get_nearest_tree(v.global_position, 40.0)
	if tree_idx < 0:
		v._target_tree_idx = -1
		return
	
	v._target_tree_idx = tree_idx
	v._target_pos = tm.get_tree_position(tree_idx)
	if v._world:
		v._target_pos.y = v._world.get_height(v._target_pos.x, v._target_pos.z)


func fell_tree() -> void:
	var tree_pos: Vector3 = v._target_pos
	
	var tm = v._tm
	if tm and v._target_tree_idx >= 0:
		tm.remove_tree(v._target_tree_idx)
	
	var amount: int = randi_range(3, 6)
	v._target_tree_idx = -1
	
	spawn_wood_pile(tree_pos, amount)
	
	var gm = v._gm
	if gm: gm.emit_signal("notification",
		"🪓 %s taló un árbol (+%d 🪵 en el suelo)" % [v.villager_name, amount], "info")
	# LumberjackState maneja la transición de fase — no setear v.state aquí


func spawn_wood_pile(pos: Vector3, amount: int) -> void:
	"""Crear una pila de madera en el suelo."""
	var main_node = v._main
	if not main_node: return
	
	var pile := Node3D.new()
	pile.name = "Pile_wood_felled"
	pile.position = pos
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", "wood")
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", "🪵")
	
	var model_path: String = "res://assets/resources/wood_pile.glb"
	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * 1.0
			pile.add_child(model)
	else:
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.15, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.075
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.3, 0.15)
		mesh_inst.material_override = mat
		pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🪵 ×%d" % amount
	lbl.position.y = 0.5
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)


func find_tree_pos() -> Vector3:
	var tm = v._tm
	if not tm: return Vector3.ZERO
	var idx: int = tm.get_nearest_tree(v.global_position, 30.0)
	if idx < 0: return Vector3.ZERO
	v._target_tree_idx = idx
	return tm.get_tree_position(idx)


# ═══ RECOLECCIÓN ═══

func pickup_ground_resources() -> void:
	"""Recoger recursos de pilas del suelo."""
	if not v.is_inside_tree(): return
	var piles = _get_piles()
	for child in piles:
		if not is_instance_valid(child): continue
		if v.global_position.distance_to(child.global_position) > 3.0: continue
		
		var pile_type: String = child.get_meta("resource_type", "wood")
		var pile_amount: int = child.get_meta("resource_amount", 0)
		if pile_amount <= 0: continue
		
		var take: int = mini(pile_amount, v.max_carry - get_inventory_total())
		if take <= 0: continue
		
		v.inventory[pile_type] = v.inventory.get(pile_type, 0) + take
		var remaining: int = pile_amount - take
		child.set_meta("resource_amount", remaining)
		
		
		var lbl = child.get_node_or_null("Label")
		if lbl and is_instance_valid(lbl):
			var icon: String = child.get_meta("pile_icon", "📦")
			lbl.text = "%s ×%d" % [icon, remaining]
		
		if remaining <= 0:
			child.queue_free()
		return


func deposit_inventory() -> void:
	"""Depositar inventario: comida al FoodManager, materiales al GameManager.
	Si el almacén de comida está lleno, las sobras se spawnean en el suelo."""
	if v.inventory.is_empty(): return # Nada que depositar
	
	var gm = v._gm
	var fm = v._fm
	
	var overflow: Dictionary = {} # food_id -> cantidad que no cupo
	
	for res in v.inventory.keys():
		var amount: int = v.inventory[res]
		if amount <= 0: continue
		
		if res in FOOD_TYPES and fm and fm.has_method("add_food_to_village"):
			var added: int = fm.add_food_to_village(res, amount)
			var leftover: int = amount - added
			if leftover > 0:
				overflow[res] = leftover
		elif gm:
			gm.add_resource(res, amount)
	
	if not v.inventory.is_empty():
		var summary: String = ""
		for res in v.inventory:
			var deposited: int = v.inventory[res] - overflow.get(res, 0)
			if deposited > 0:
				summary += " %s×%d" % [res, deposited]
		if summary != "":
			if gm: gm.emit_signal("notification",
				"📦 %s depositó%s" % [v.villager_name, summary], "success")
	
	v.inventory.clear()
	
	# Spawnear sobras de comida en el suelo (no se pierden)
	for food_id in overflow:
		var leftover_amount: int = overflow[food_id]
		if leftover_amount > 0:
			spawn_food_pile(v.global_position, food_id, leftover_amount)
			if gm: gm.emit_signal("notification",
				"⚠️ Almacén lleno: %d %s quedaron en el suelo" % [leftover_amount, food_id], "warning")


func has_ground_resources_nearby() -> bool:
	if not v.is_inside_tree(): return false
	var piles = _get_piles()
	for child in piles:
		if not is_instance_valid(child): continue
		var amount: int = child.get_meta("resource_amount", 0)
		if amount <= 0: continue
		if v.global_position.distance_to(child.global_position) <= 3.0:
			return true
	return false


func find_nearest_ground_pile() -> Vector3:
	if not v.is_inside_tree(): return Vector3.ZERO
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = 30.0
	var piles = _get_piles()
	for child in piles:
		if not is_instance_valid(child): continue
		var amount: int = child.get_meta("resource_amount", 0)
		if amount <= 0: continue
		var d: float = v.global_position.distance_to(child.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = child.global_position
	return best_pos


func spawn_food_pile(pos: Vector3, food_id: String, amount: int) -> void:
	"""Crear una pila de comida en el suelo (cuando el almacén está lleno)."""
	var main_node = v._main
	if not main_node: return
	
	var data: Dictionary = _FoodDB.get_food(food_id)
	var icon: String = data.get("icon", "🍖")
	
	var pile := Node3D.new()
	pile.name = "Pile_food_%s" % food_id
	pile.position = pos + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", food_id)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	
	# Visual: mesh simple para la pila de comida
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.25, 0.12, 0.2)
	mesh_inst.mesh = mesh
	mesh_inst.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.35, 0.2)
	mesh_inst.material_override = mat
	pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
	lbl.position.y = 0.4
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)


func has_inventory() -> bool:
	for key in v.inventory:
		if v.inventory[key] > 0: return true
	return false


func get_inventory_total() -> int:
	var total: int = 0
	for key in v.inventory: total += v.inventory[key]
	return total
