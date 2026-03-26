extends Node

signal rock_mined(deposit_index: int, resource_type: String, amount: int)
signal deposit_depleted(deposit_index: int)

var _ICON_STONE: Texture2D = null
var _ICON_IRON: Texture2D = null
var _ICON_GOLD: Texture2D = null
const _MarkerScene = preload("res://scripts/world/resources/ResourceMarker3D.gd")

enum MineralType {STONE, IRON, GOLD}

const MINERAL_NAMES: Dictionary = {
	MineralType.STONE: "Piedra",
	MineralType.IRON: "Hierro",
	MineralType.GOLD: "Oro"
}

const MINERAL_COLORS: Dictionary = {
	MineralType.STONE: Color(0.6, 0.6, 0.6),
	MineralType.IRON: Color(0.55, 0.35, 0.25),
	MineralType.GOLD: Color(0.85, 0.75, 0.25)
}

const DEPOSIT_CAPACITY: Dictionary = {
	MineralType.STONE: {"min": 200, "max": 500},
	MineralType.IRON: {"min": 80, "max": 200},
	MineralType.GOLD: {"min": 30, "max": 80}
}

const MINE_YIELD: Dictionary = {
	MineralType.STONE: 5,
	MineralType.IRON: 2,
	MineralType.GOLD: 1
}

const SPAWN_CHANCE: Dictionary = {
	MineralType.STONE: 0.70,
	MineralType.IRON: 0.25,
	MineralType.GOLD: 0.05
}

var deposits: Array[Dictionary] = []

var _world: Node3D = null
var _initialized: bool = false
var _markers: Array[Node3D] = []

const MINERAL_ICONS: Dictionary = {
	MineralType.STONE: "🪨",
	MineralType.IRON: "⚙️",
	MineralType.GOLD: "✨"
}

const QUALITY_LABELS: Dictionary = {
	1: "Pobre",
	2: "Normal",
	3: "Rico"
}

func _ready() -> void:
	pass

func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	const _ICON_PATHS := {
		"stone": "res://assets/ui/icons/deposit_stone.png",
		"iron":  "res://assets/ui/icons/deposit_iron.png",
		"gold":  "res://assets/ui/icons/deposit_gold.png",
	}
	if ResourceLoader.exists(_ICON_PATHS["stone"], "Texture2D"): _ICON_STONE = ResourceLoader.load(_ICON_PATHS["stone"], "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
	if ResourceLoader.exists(_ICON_PATHS["iron"],  "Texture2D"): _ICON_IRON  = ResourceLoader.load(_ICON_PATHS["iron"],  "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
	if ResourceLoader.exists(_ICON_PATHS["gold"],  "Texture2D"): _ICON_GOLD  = ResourceLoader.load(_ICON_PATHS["gold"],  "Texture2D", ResourceLoader.CACHE_MODE_REUSE)

	
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_initialize_deposits()

func _initialize_deposits() -> void:
	"""Convertir grupos de rocas del mundo en depósitos minerales."""
	var rocks_node: Node3D = _world.get_node_or_null("Rocks")
	if not rocks_node: return
	
	var all_positions: Array[Vector3] = []
	
	for child in rocks_node.get_children():
		if child is MultiMeshInstance3D and child.multimesh:
			var mm: MultiMesh = child.multimesh
			for i in mm.instance_count:
				var xform: Transform3D = mm.get_instance_transform(i)
				all_positions.append(xform.origin)
	
	var assigned: Array[bool] = []
	assigned.resize(all_positions.size())
	assigned.fill(false)
	
	for i in all_positions.size():
		if assigned[i]: continue
		
		var cluster_positions: Array[Vector3] = [all_positions[i]]
		assigned[i] = true
		
		for j in range(i + 1, all_positions.size()):
			if assigned[j]: continue
			if all_positions[j].distance_to(all_positions[i]) < 15.0:
				cluster_positions.append(all_positions[j])
				assigned[j] = true
		
		if cluster_positions.size() < 2: continue
		
		var center := Vector3.ZERO
		for pos in cluster_positions:
			center += pos
		center /= float(cluster_positions.size())
		
		var camp_center: Vector3 = Vector3.ZERO
		if _world and _world.has_method("get_center"):
			camp_center = _world.get_center()
		elif _world and "_center" in _world:
			camp_center = _world._center
		elif _world and "world_size" in _world:
			var ws: float = _world.world_size
			camp_center = Vector3(ws, 0, ws)
		var dist_to_camp: float = Vector2(center.x, center.z).distance_to(
			Vector2(camp_center.x, camp_center.z))
		
		var mineral_type: MineralType = _roll_mineral_type_by_distance(dist_to_camp)
		
		var quality: int = _roll_quality_by_distance(dist_to_camp)
		
		var cap_range: Dictionary = DEPOSIT_CAPACITY[mineral_type]
		var base_cap: int = randi_range(cap_range.min, cap_range.max)
		var capacity: int = int(base_cap * (0.7 + quality * 0.3))
		
		deposits.append({
			"position": center,
			"mineral_type": mineral_type,
			"remaining": capacity,
			"max_capacity": capacity,
			"quality": quality,
			"depleted": false,
			"rock_count": cluster_positions.size()
		})
	
	_print_summary()
	_create_markers()

func _create_markers() -> void:
	"""Crear marcadores con tamaño constante en pantalla (ResourceMarker3D)."""
	for marker in _markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_markers.clear()
	
	var icon_textures: Dictionary = {
		MineralType.STONE: _ICON_STONE,
		MineralType.IRON: _ICON_IRON,
		MineralType.GOLD: _ICON_GOLD,
	}
	
	for i in deposits.size():
		var dep: Dictionary = deposits[i]
		if dep.depleted: continue
		
		var mt_i: MineralType = dep.mineral_type as MineralType
		var tex: Texture2D = icon_textures.get(mt_i, null) as Texture2D
		# tex puede ser null → ResourceMarker3D usará fallback Label3D
		
		var quality: int = dep.quality
		var stars: String = ""
		for _s in quality: stars += "⭐"
		
		var marker: Node3D = _MarkerScene.build(
			tex,
			quality,
			stars,
			dep.position,
			4.0
		)
		marker.name = "DepositMarker_%d" % i
		marker.set_meta("deposit_index", i)
		marker.set_meta("deposit_pos", dep.position + Vector3(0, 4.0, 0))
		marker.add_to_group("deposit_markers")
		add_child(marker)
		_markers.append(marker)

func update_marker(deposit_index: int) -> void:
	"""Actualizar marcador tras minar un depósito."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return
	var dep: Dictionary = deposits[deposit_index]
	
	for marker in _markers:
		if not is_instance_valid(marker): continue
		if marker.get_meta("deposit_index", -1) == deposit_index:
			if dep.depleted:
				marker.queue_free()
				_markers.erase(marker)
			break

func _roll_mineral_type_by_distance(dist: float) -> MineralType:
	"""Tipo de mineral según distancia al campamento.
	Cerca = piedra, Lejos = hierro/oro."""
	var roll: float = randf()
	if dist < 40.0:
		if roll < 0.10: return MineralType.IRON
		return MineralType.STONE
	elif dist < 80.0:
		if roll < 0.10: return MineralType.GOLD
		elif roll < 0.45: return MineralType.IRON
		return MineralType.STONE
	else:
		if roll < 0.25: return MineralType.GOLD
		elif roll < 0.70: return MineralType.IRON
		return MineralType.STONE

func _roll_quality_by_distance(dist: float) -> int:
	"""Calidad del depósito según distancia al campamento.
	Cerca = pobre, Lejos = rico."""
	var roll: float = randf()
	if dist < 30.0:
		if roll < 0.80: return 1
		return 2
	elif dist < 60.0:
		if roll < 0.50: return 1
		elif roll < 0.90: return 2
		return 3
	elif dist < 100.0:
		if roll < 0.10: return 1
		elif roll < 0.60: return 2
		return 3
	else:
		if roll < 0.05: return 1
		elif roll < 0.35: return 2
		return 3

func _print_summary() -> void:
	var _stone: int = 0
	var _iron: int = 0
	var _gold: int = 0
	for d in deposits:
		match d.mineral_type:
			MineralType.STONE: _stone += 1
			MineralType.IRON: _iron += 1
			MineralType.GOLD: _gold += 1
func mine_deposit(deposit_index: int, cycles: int = 1) -> Dictionary:
	"""Extraer recursos de un depósito. Retorna lo obtenido."""
	if deposit_index < 0 or deposit_index >= deposits.size():
		return {"type": "", "amount": 0}
	
	var dep: Dictionary = deposits[deposit_index]
	var mt: int = int(dep.mineral_type)
	if dep.depleted:
		return {"type": MINERAL_NAMES[mt], "amount": 0}
	
	var yield_per_cycle: int = MINE_YIELD[mt]
	var total_yield: int = yield_per_cycle * cycles
	var extracted: int = mini(total_yield, dep.remaining)
	
	dep.remaining -= extracted
	
	if dep.remaining <= 0:
		dep.depleted = true
		dep.remaining = 0
		deposit_depleted.emit(deposit_index)
	rock_mined.emit(deposit_index, MINERAL_NAMES[mt], extracted)
	
	return {
		"type": MINERAL_NAMES[mt],
		"amount": extracted
	}

func get_nearest_deposit(world_pos: Vector3, mineral_filter: int = -1, max_dist: float = 100.0) -> int:
	"""Encontrar el depósito más cercano (opcionalmente filtrado por tipo)."""
	var best_idx: int = -1
	var best_dist: float = max_dist
	
	for i in deposits.size():
		if deposits[i].depleted: continue
		if mineral_filter >= 0 and deposits[i].mineral_type != mineral_filter: continue
		
		var d: float = deposits[i].position.distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	
	return best_idx

func get_deposits_in_area(center: Vector3, radius: float) -> Array[int]:
	"""Obtener depósitos no agotados en un área."""
	var result: Array[int] = []
	for i in deposits.size():
		if deposits[i].depleted: continue
		if deposits[i].position.distance_to(center) <= radius:
			result.append(i)
	return result

func get_deposit_info(deposit_index: int) -> Dictionary:
	"""Info de un depósito para la UI."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return {}
	var d: Dictionary = deposits[deposit_index]
	var mt: int = int(d.mineral_type)
	var q: int = int(d.quality)
	return {
		"mineral": MINERAL_NAMES[mt],
		"type_name": MINERAL_NAMES[mt],
		"icon": MINERAL_ICONS[mt],
		"mineral_type": mt,
		"quality": q,
		"quality_name": QUALITY_LABELS.get(q, ""),
		"quality_stars": "⭐".repeat(q),
		"remaining": d.remaining,
		"max_capacity": d.max_capacity,
		"fill_percent": int(float(d.remaining) / float(d.max_capacity) * 100),
		"depleted": d.depleted,
		"rock_count": d.rock_count,
		"position": d.position,
		"yield_per_cycle": MINE_YIELD[mt],
		"color": MINERAL_COLORS[mt]
	}

func get_total_deposits() -> int:
	return deposits.size()

func get_active_deposits() -> int:
	var count: int = 0
	for d in deposits:
		if not d.depleted: count += 1
	return count

func get_total_resource(mineral_type: MineralType) -> int:
	"""Total de recurso disponible en todo el mapa."""
	var total: int = 0
	for d in deposits:
		if d.mineral_type == mineral_type and not d.depleted:
			total += d.remaining
	return total

func serialize() -> Array:
	"""Guardar estado COMPLETO de cada depósito."""
	var result: Array = []
	for d in deposits:
		result.append({
			"px": d.position.x,
			"py": d.position.y,
			"pz": d.position.z,
			"mineral_type": d.mineral_type,
			"remaining": d.remaining,
			"max_capacity": d.max_capacity,
			"quality": d.quality,
			"depleted": d.depleted,
			"rock_count": d.get("rock_count", 3),
		})
	return result

func deserialize(data: Array) -> void:
	"""Restaurar depósitos COMPLETOS desde datos guardados."""
	if not _world:
		var svc = get_node_or_null("/root/Services")
		if svc and svc.world_generator:
			_world = svc.world_generator
		if not _world:
			_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	
	deposits.clear()
	for entry in data:
		var pos := Vector3(
			entry.get("px", 0.0),
			entry.get("py", 0.0),
			entry.get("pz", 0.0)
		)
		deposits.append({
			"position": pos,
			"mineral_type": int(entry.get("mineral_type", MineralType.STONE)),
			"remaining": int(entry.get("remaining", 100)),
			"max_capacity": int(entry.get("max_capacity", 100)),
			"quality": int(entry.get("quality", 1)),
			"depleted": entry.get("depleted", false),
			"rock_count": int(entry.get("rock_count", 3)),
		})
	
	_initialized = true
	_create_markers()
	
	if OS.is_debug_build():
		var _depleted_count: int = 0
		for d in deposits:
			if d.depleted: _depleted_count += 1
