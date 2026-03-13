extends Node
## ═══════════════════════════════════════════════════════════
##  RockManager.gd — Sistema de rocas y depósitos minerales
##  Inspirado en Farthest Frontier:
##  - Depósitos de piedra, hierro y oro
##  - Recursos finitos que se agotan
##  - Calidad variable de depósitos
##  - Requieren mineros para extraer
## ═══════════════════════════════════════════════════════════

signal rock_mined(deposit_index: int, resource_type: String, amount: int)
signal deposit_depleted(deposit_index: int)

# ── Tipos de recurso mineral ─────────────────────────────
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

# ── Depósitos ─────────────────────────────────────────────
# Capacidad base por tipo de depósito
const DEPOSIT_CAPACITY: Dictionary = {
	MineralType.STONE: {"min": 200, "max": 500},
	MineralType.IRON: {"min": 80, "max": 200},
	MineralType.GOLD: {"min": 30, "max": 80}
}

# Cuánto se extrae por ciclo de minería
const MINE_YIELD: Dictionary = {
	MineralType.STONE: 5, # Piedra: fácil de extraer
	MineralType.IRON: 2, # Hierro: más lento
	MineralType.GOLD: 1 # Oro: muy lento
}

# Probabilidad de aparición por tipo
const SPAWN_CHANCE: Dictionary = {
	MineralType.STONE: 0.70, # 70% de depósitos son piedra
	MineralType.IRON: 0.25, # 25% hierro
	MineralType.GOLD: 0.05 # 5% oro (muy raro)
}

# ── Estado ────────────────────────────────────────────────
var deposits: Array[Dictionary] = []
# Cada deposit: {
#   position: Vector3,
#   mineral_type: MineralType,
#   remaining: int,          # Recursos restantes
#   max_capacity: int,       # Capacidad total
#   quality: int,            # 1-3 estrellas
#   depleted: bool,          # Agotado?
#   rocks: Array[int],       # Índices de rocas visuales (mm_group, mm_instance)
# }

var _world: Node3D = null
var _initialized: bool = false


func _ready() -> void:
	pass # No hacer nada — esperar a que Main llame initialize()


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if _world:
		_initialize_deposits()


func _initialize_deposits() -> void:
	"""Convertir grupos de rocas del mundo en depósitos minerales."""
	var rocks_node: Node3D = _world.get_node_or_null("Rocks")
	if not rocks_node: return
	
	# Cada MultiMeshInstance3D en Rocks es un grupo de rocas del mismo modelo
	# Agrupamos por proximidad para crear "depósitos"
	var all_positions: Array[Vector3] = []
	
	for child in rocks_node.get_children():
		if child is MultiMeshInstance3D and child.multimesh:
			var mm: MultiMesh = child.multimesh
			for i in mm.instance_count:
				var xform: Transform3D = mm.get_instance_transform(i)
				all_positions.append(xform.origin)
	
	# Agrupar rocas cercanas en depósitos (radio de 15 unidades)
	var assigned: Array[bool] = []
	assigned.resize(all_positions.size())
	assigned.fill(false)
	
	for i in all_positions.size():
		if assigned[i]: continue
		
		# Nueva zona de depósito
		var cluster_positions: Array[Vector3] = [all_positions[i]]
		assigned[i] = true
		
		# Buscar rocas cercanas
		for j in range(i + 1, all_positions.size()):
			if assigned[j]: continue
			if all_positions[j].distance_to(all_positions[i]) < 15.0:
				cluster_positions.append(all_positions[j])
				assigned[j] = true
		
		# Solo crear depósito si tiene al menos 2 rocas
		if cluster_positions.size() < 2: continue
		
		# Calcular centro del cluster
		var center := Vector3.ZERO
		for pos in cluster_positions:
			center += pos
		center /= float(cluster_positions.size())
		
		# Determinar tipo de mineral
		var mineral_type: MineralType = _roll_mineral_type()
		
		# Calidad basada en cantidad de rocas
		var quality: int
		if cluster_positions.size() >= 6:
			quality = 3 # ⭐⭐⭐
		elif cluster_positions.size() >= 4:
			quality = 2 # ⭐⭐
		else:
			quality = 1 # ⭐
		
		# Capacidad según tipo y calidad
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


func _roll_mineral_type() -> MineralType:
	"""Determinar tipo de mineral aleatorio basado en probabilidades."""
	var roll: float = randf()
	if roll < SPAWN_CHANCE[MineralType.GOLD]:
		return MineralType.GOLD
	elif roll < SPAWN_CHANCE[MineralType.GOLD] + SPAWN_CHANCE[MineralType.IRON]:
		return MineralType.IRON
	else:
		return MineralType.STONE


func _print_summary() -> void:
	var stone: int = 0; var iron: int = 0; var gold: int = 0
	for d in deposits:
		match d.mineral_type:
			MineralType.STONE: stone += 1
			MineralType.IRON: iron += 1
			MineralType.GOLD: gold += 1
	if OS.is_debug_build():
		print("[Minerales] ⛏️ Depósitos: %d (Piedra:%d Hierro:%d Oro:%d)" % [
		deposits.size(), stone, iron, gold])


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA — Para mineros y UI
## ═══════════════════════════════════════════════════════════

func mine_deposit(deposit_index: int, cycles: int = 1) -> Dictionary:
	"""Extraer recursos de un depósito. Retorna lo obtenido."""
	if deposit_index < 0 or deposit_index >= deposits.size():
		return {"type": "", "amount": 0}
	
	var dep: Dictionary = deposits[deposit_index]
	if dep.depleted:
		return {"type": MINERAL_NAMES[dep.mineral_type], "amount": 0}
	
	var yield_per_cycle: int = MINE_YIELD[dep.mineral_type]
	var total_yield: int = yield_per_cycle * cycles
	var extracted: int = mini(total_yield, dep.remaining)
	
	dep.remaining -= extracted
	
	if dep.remaining <= 0:
		dep.depleted = true
		dep.remaining = 0
		deposit_depleted.emit(deposit_index)
		if OS.is_debug_build():
			print("[Minerales] ⛏️ Depósito #%d agotado (%s)" % [
			deposit_index, MINERAL_NAMES[dep.mineral_type]])
	
	rock_mined.emit(deposit_index, MINERAL_NAMES[dep.mineral_type], extracted)
	
	return {
		"type": MINERAL_NAMES[dep.mineral_type],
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
	return {
		"mineral": MINERAL_NAMES[d.mineral_type],
		"mineral_type": d.mineral_type,
		"quality": d.quality,
		"quality_stars": "⭐".repeat(d.quality),
		"remaining": d.remaining,
		"max_capacity": d.max_capacity,
		"fill_percent": int(float(d.remaining) / float(d.max_capacity) * 100),
		"depleted": d.depleted,
		"rock_count": d.rock_count,
		"position": d.position,
		"yield_per_cycle": MINE_YIELD[d.mineral_type],
		"color": MINERAL_COLORS[d.mineral_type]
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


## ═══════════════════════════════════════════════════════════
##  SAVE / LOAD
## ═══════════════════════════════════════════════════════════

func serialize() -> Array:
	"""Guardar estado de cada depósito (remaining, depleted)."""
	var result: Array = []
	for d in deposits:
		result.append({
			"remaining": d.remaining,
			"depleted": d.depleted,
		})
	return result


func deserialize(data: Array) -> void:
	"""Restaurar estado de depósitos."""
	if not _initialized: return
	var count: int = mini(data.size(), deposits.size())
	for i in count:
		var entry: Dictionary = data[i]
		deposits[i].remaining = entry.get("remaining", deposits[i].remaining)
		deposits[i].depleted = entry.get("depleted", false)
	if OS.is_debug_build():
		var depleted_count: int = 0
		for d in deposits:
			if d.depleted: depleted_count += 1
		print("[Minerales] 🔄 Restaurados %d depósitos (%d agotados)" % [count, depleted_count])
