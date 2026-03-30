extends Node

## Gestor unificado de yacimientos minerales (piedra, hierro, oro).
## Lee posiciones del WorldGenerator y gestiona minado + marcadores 3D.
## No se regeneran — una vez agotados, desaparecen para siempre.

signal rock_mined(deposit_index: int, resource_type: String, amount: int)
signal deposit_depleted(deposit_index: int)

const _MarkerScene = preload("res://scripts/world/resources/ResourceMarker3D.gd")

# ── Tipos de mineral ──
enum MineralType {STONE, IRON, GOLD}

const MINERAL_NAMES: Dictionary = {
	MineralType.STONE: "Piedra",
	MineralType.IRON: "Hierro",
	MineralType.GOLD: "Oro"
}

const MINERAL_ICONS: Dictionary = {
	MineralType.STONE: "🪨",
	MineralType.IRON: "⚙️",
	MineralType.GOLD: "✨"
}

const MINERAL_COLORS: Dictionary = {
	MineralType.STONE: Color(0.6, 0.6, 0.6),
	MineralType.IRON: Color(0.55, 0.35, 0.25),
	MineralType.GOLD: Color(0.85, 0.75, 0.25)
}

const QUALITY_LABELS: Dictionary = {1: "Pobre", 2: "Normal", 3: "Rico"}

# ── Capacidad por tipo × calidad ──
const BASE_CAPACITY: Dictionary = {
	MineralType.STONE: 150,
	MineralType.IRON: 80,
	MineralType.GOLD: 40
}
const QUALITY_MULT: Dictionary = {1: 1.0, 2: 1.5, 3: 2.0}

# ── Rendimiento por ciclo de minado ──
const MINE_YIELD: Dictionary = {
	MineralType.STONE: 2,
	MineralType.IRON: 1,
	MineralType.GOLD: 1
}

const MINE_DURATION: Dictionary = {
	MineralType.STONE: 20.0,
	MineralType.IRON: 25.0,
	MineralType.GOLD: 35.0
}

# ── Estado ──
var deposits: Array[Dictionary] = []
var _world: Node3D = null
var _initialized: bool = false
var _markers: Array[Node3D] = []

# Iconos cargados en runtime
var _icon_textures: Dictionary = {}

func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true

	# Cargar iconos
	const ICON_PATHS: Dictionary = {
		MineralType.STONE: "res://assets/ui/icons/deposit_stone.png",
		MineralType.IRON:  "res://assets/ui/icons/deposit_iron.png",
		MineralType.GOLD:  "res://assets/ui/icons/deposit_gold.png",
	}
	for mt in ICON_PATHS:
		var path: String = ICON_PATHS[mt]
		if ResourceLoader.exists(path, "Texture2D"):
			_icon_textures[mt] = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)

	# Obtener referencia al mundo
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")

	if _world and _world.has_method("get_mineral_deposits"):
		_build_deposits_from_world()

# ── Inicialización ──

func _build_deposits_from_world() -> void:
	"""Leer posiciones del WorldGenerator y crear depósitos con capacidad."""
	var raw: Array[Dictionary] = _world.get_mineral_deposits()

	for data in raw:
		var mt: int = int(data.get("mineral_type", 0))
		var quality: int = int(data.get("quality", 1))
		var base: int = BASE_CAPACITY.get(mt, 100)
		var capacity: int = int(base * QUALITY_MULT.get(quality, 1.0))

		deposits.append({
			"position": data.center,
			"mineral_type": mt,
			"quality": quality,
			"remaining": capacity,
			"max_capacity": capacity,
			"depleted": false,
			"island_id": data.get("island_id", 0),
		})

	_create_markers()

	if OS.is_debug_build():
		var stone_n: int = 0; var iron_n: int = 0; var gold_n: int = 0
		for d in deposits:
			match d.mineral_type:
				MineralType.STONE: stone_n += 1
				MineralType.IRON: iron_n += 1
				MineralType.GOLD: gold_n += 1
		print("[RockMgr] ⛏️ %d depósitos — 🪨%d ⚙️%d ✨%d" % [
			deposits.size(), stone_n, iron_n, gold_n])

# ── Marcadores 3D ──

func _create_markers() -> void:
	"""Crear marcadores con ícono sobre cada yacimiento."""
	for marker in _markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_markers.clear()

	for i in deposits.size():
		var dep: Dictionary = deposits[i]
		if dep.depleted: continue

		var mt: int = dep.mineral_type
		var tex: Texture2D = _icon_textures.get(mt, null) as Texture2D
		var quality: int = dep.quality
		var stars: String = "⭐".repeat(quality)

		var marker: Node3D = _MarkerScene.build(
			tex, quality, stars, dep.position, 4.0
		)
		marker.name = "DepositMarker_%d" % i
		marker.set_meta("deposit_index", i)
		marker.set_meta("deposit_pos", dep.position + Vector3(0, 4.0, 0))
		marker.add_to_group("deposit_markers")
		add_child(marker)
		_markers.append(marker)

func _update_marker(deposit_index: int) -> void:
	"""Ocultar marcador de un depósito agotado."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return
	var dep: Dictionary = deposits[deposit_index]
	if not dep.depleted: return

	for marker in _markers:
		if not is_instance_valid(marker): continue
		if marker.get_meta("deposit_index", -1) == deposit_index:
			marker.queue_free()
			_markers.erase(marker)
			break

# ── Minado ──

func mine_deposit(deposit_index: int, cycles: int = 1) -> Dictionary:
	"""Extraer recursos de un depósito. Retorna {type, amount}."""
	if deposit_index < 0 or deposit_index >= deposits.size():
		return {"type": "", "amount": 0}

	var dep: Dictionary = deposits[deposit_index]
	if dep.depleted:
		return {"type": MINERAL_NAMES[dep.mineral_type], "amount": 0}

	var yield_per_cycle: int = MINE_YIELD.get(dep.mineral_type, 1)
	var total_yield: int = yield_per_cycle * cycles
	var extracted: int = mini(total_yield, dep.remaining)

	dep.remaining -= extracted

	if dep.remaining <= 0:
		dep.depleted = true
		dep.remaining = 0
		deposit_depleted.emit(deposit_index)
		_update_marker(deposit_index)

	rock_mined.emit(deposit_index, MINERAL_NAMES[dep.mineral_type], extracted)
	return {"type": MINERAL_NAMES[dep.mineral_type], "amount": extracted}

# ── Búsqueda ──

func get_nearest_deposit(world_pos: Vector3, mineral_filter: int = -1, max_dist: float = 100.0) -> int:
	"""Encontrar el depósito más cercano no agotado."""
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

# ── Info para UI ──

func get_deposit_info(deposit_index: int) -> Dictionary:
	"""Info de un depósito para el panel de selección."""
	if deposit_index < 0 or deposit_index >= deposits.size(): return {}
	var d: Dictionary = deposits[deposit_index]
	var mt: int = d.mineral_type
	var q: int = d.quality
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
		"fill_percent": int(float(d.remaining) / float(maxi(d.max_capacity, 1)) * 100),
		"depleted": d.depleted,
		"position": d.position,
		"yield_per_cycle": MINE_YIELD.get(mt, 1),
		"color": MINERAL_COLORS[mt]
	}

func get_total_deposits() -> int:
	return deposits.size()

func get_active_deposits() -> int:
	var count: int = 0
	for d in deposits:
		if not d.depleted: count += 1
	return count

# ── Save / Load ──

func serialize() -> Array:
	"""Guardar estado de cada depósito."""
	var result: Array = []
	for d in deposits:
		result.append({
			"px": d.position.x, "py": d.position.y, "pz": d.position.z,
			"mineral_type": d.mineral_type,
			"remaining": d.remaining,
			"max_capacity": d.max_capacity,
			"quality": d.quality,
			"depleted": d.depleted,
			"island_id": d.get("island_id", 0),
		})
	return result

func deserialize(data: Array) -> void:
	"""Restaurar depósitos desde partida guardada."""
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
		deposits.append({
			"position": Vector3(
				entry.get("px", 0.0), entry.get("py", 0.0), entry.get("pz", 0.0)),
			"mineral_type": int(entry.get("mineral_type", MineralType.STONE)),
			"remaining": int(entry.get("remaining", 100)),
			"max_capacity": int(entry.get("max_capacity", 100)),
			"quality": int(entry.get("quality", 1)),
			"depleted": entry.get("depleted", false),
			"island_id": int(entry.get("island_id", 0)),
		})

	_initialized = true

	# Cargar iconos si no se han cargado
	if _icon_textures.is_empty():
		const ICON_PATHS: Dictionary = {
			MineralType.STONE: "res://assets/ui/icons/deposit_stone.png",
			MineralType.IRON:  "res://assets/ui/icons/deposit_iron.png",
			MineralType.GOLD:  "res://assets/ui/icons/deposit_gold.png",
		}
		for mt in ICON_PATHS:
			var path: String = ICON_PATHS[mt]
			if ResourceLoader.exists(path, "Texture2D"):
				_icon_textures[mt] = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)

	_create_markers()

	if OS.is_debug_build():
		var active: int = get_active_deposits()
		print("[RockMgr] 💾 %d depósitos cargados (%d activos)" % [deposits.size(), active])
