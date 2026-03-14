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

# BUG-M3 fix: versión global para invalidar cache cuando se crean pilas nuevas
static var pile_version: int = 0
var _pile_version_local: int = -1

func _init(villager) -> void:
	v = villager

func _get_piles() -> Array:
	"""Obtener pilas cacheadas. Refresca cada 1.5s o si se crearon pilas nuevas."""
	var now: float = Time.get_ticks_msec() / 1000.0
	# BUG-M3 fix: invalidar cache si la versión global cambió
	if _pile_version_local != VillagerWork.pile_version:
		_pile_version_local = VillagerWork.pile_version
		_pile_cache_timer = 0.0 # Forzar refresh
	if now - _pile_cache_timer > PILE_CACHE_TTL:
		_pile_cache_timer = now
		if v.is_inside_tree():
			_cached_piles = v.get_tree().get_nodes_in_group("resource_piles")
		else:
			_cached_piles = []
	else:
		# OPT-2 fix: filtrar pilas destruidas sin esperar TTL completo
		_cached_piles = _cached_piles.filter(func(p): return is_instance_valid(p))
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
	
	spawn_resource_pile(tree_pos, "wood", amount)
	
	var gm = v._gm
	if gm: gm.emit_signal("notification",
		"🪓 %s taló un árbol (+%d 🪵 en el suelo)" % [v.villager_name, amount], "info")
	# LumberjackState maneja la transición de fase — no setear v.state aquí


func spawn_resource_pile(pos: Vector3, res_type: String, amount: int) -> void:
	if amount <= 0: return
	
	if res_type in FOOD_TYPES:
		spawn_food_pile(pos, res_type, amount)
		return
		
	var main_node = v._main
	if not main_node: return
	
	var icon = "📦"
	var model_path = ""
	var fallback_color = Color(0.5, 0.4, 0.3)
	match res_type:
		"wood":
			icon = "🪵"
			model_path = "res://assets/resources/wood_pile.glb"
			fallback_color = Color(0.45, 0.3, 0.15)
		"stone":
			icon = "🪨"
			model_path = "res://assets/resources/stone_pile.glb"
			fallback_color = Color(0.5, 0.5, 0.52)
		"gold":
			icon = "💰"
			fallback_color = Color(0.8, 0.7, 0.2)
			
	var pile := Node3D.new()
	pile.name = "Pile_" + res_type + "_dropped"
	pile.position = pos + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * 1.0
			if res_type == "stone": model.scale = Vector3.ONE * 0.8
			pile.add_child(model)
	else:
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.15, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.075
		var mat := StandardMaterial3D.new()
		mat.albedo_color = fallback_color
		mesh_inst.material_override = mat
		pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
	lbl.position.y = 0.5
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)
	pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
	VillagerWork.pile_version += 1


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
	
	var overflow: Dictionary = {} # res_id -> cantidad que no cupo
	
	for res in v.inventory.keys():
		var amount: int = v.inventory[res]
		if amount <= 0: continue
		
		if res in FOOD_TYPES and fm and fm.has_method("add_food_to_village"):
			var added: int = fm.add_food_to_village(res, amount)
			var leftover: int = amount - added
			if leftover > 0:
				overflow[res] = leftover
		elif gm:
			var leftover: int = gm.add_resource(res, amount)
			if leftover > 0:
				overflow[res] = leftover
	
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
	
	# Spawnear sobras en el suelo (no se pierden)
	for res_id in overflow:
		var leftover_amount: int = overflow[res_id]
		if leftover_amount > 0:
			spawn_resource_pile(v.global_position, res_id, leftover_amount)
			if gm: gm.emit_signal("notification",
				"⚠️ Almacén lleno: %d %s quedaron en el suelo" % [leftover_amount, res_id], "warning")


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
	var best_pile: Node3D = null
	var piles = _get_piles()
	var now: float = Time.get_ticks_msec() / 1000.0
	for child in piles:
		if not is_instance_valid(child): continue
		var amount: int = child.get_meta("resource_amount", 0)
		if amount <= 0: continue
		# Skip pilas reservadas por otro aldeano (con timeout de 30s)
		var reserved_by = child.get_meta("reserved_by", 0)
		if reserved_by != 0 and reserved_by != v.get_instance_id():
			var reserved_time: float = child.get_meta("reserved_time", 0.0)
			if now - reserved_time < 30.0:
				continue  # Otro aldeano ya va por esta pila
		var d: float = v.global_position.distance_to(child.global_position)
		if d < best_dist:
			best_dist = d
			best_pos = child.global_position
			best_pile = child
	# Reservar la pila elegida
	if best_pile:
		best_pile.set_meta("reserved_by", v.get_instance_id())
		best_pile.set_meta("reserved_time", now)
		v.set_meta("_reserved_pile", best_pile)
	return best_pos


func unreserve_pile() -> void:
	"""Liberar reserva de pila (llamar al cambiar de estado o al recoger)."""
	if not v.has_meta("_reserved_pile"): return
	var pile = v.get_meta("_reserved_pile", null)
	if pile and is_instance_valid(pile):
		if pile.has_meta("reserved_by"):
			var reserved_by = pile.get_meta("reserved_by", 0)
			if reserved_by == v.get_instance_id():
				pile.set_meta("reserved_by", 0)
	v.remove_meta("_reserved_pile")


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
	# BUG-C2 fix: agregar tiempo de spawn para limpieza TTL
	pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
	# BUG-M3 fix: incrementar versión global para invalidar caches
	VillagerWork.pile_version += 1


func has_inventory() -> bool:
	for key in v.inventory:
		if v.inventory[key] > 0: return true
	return false


func get_inventory_total() -> int:
	var total: int = 0
	for key in v.inventory: total += v.inventory[key]
	return total
