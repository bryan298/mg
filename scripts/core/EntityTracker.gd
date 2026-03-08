extends Node
## ═══════════════════════════════════════════════════════════
##  EntityTracker.gd — Cache de entidades y spatial hash
##  Evita llamar get_nodes_in_group() en cada entidad cada frame.
##  Provee detección espacial O(1) en vez de O(n).
## ═══════════════════════════════════════════════════════════

# ── Listas cacheadas (se actualizan cada 0.3s) ──
var villagers: Array = []
var wolves: Array = []
var deer: Array = []

# ── Spatial hash grid ──
const CELL_SIZE: float = 20.0  # 20×20 unidades por celda
var _grid: Dictionary = {}  # Vector2i -> Array[Node]
var _update_timer: float = 0.0

func _process(delta: float) -> void:
	_update_timer -= delta
	if _update_timer > 0.0: return
	_update_timer = 0.25  # Actualizar cada 0.25s
	
	# Refrescar listas cacheadas
	villagers = get_tree().get_nodes_in_group("villagers")
	wolves = get_tree().get_nodes_in_group("wolves")
	deer = get_tree().get_nodes_in_group("deer")
	
	# Reconstruir spatial hash
	_grid.clear()
	for entity in villagers:
		if is_instance_valid(entity) and entity.is_alive:
			_insert(entity)
	for entity in wolves:
		if is_instance_valid(entity) and entity.is_alive:
			_insert(entity)
	for entity in deer:
		if is_instance_valid(entity) and entity.is_alive:
			_insert(entity)


func _insert(entity: Node) -> void:
	var cell := _pos_to_cell(entity.global_position)
	if not _grid.has(cell):
		_grid[cell] = []
	_grid[cell].append(entity)


func _pos_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(int(pos.x / CELL_SIZE), int(pos.z / CELL_SIZE))


func get_nearby(pos: Vector3, radius: float, group_filter: String = "") -> Array:
	"""Obtener entidades cercanas a una posición. O(1) en promedio."""
	var result: Array = []
	var cells_to_check: int = ceili(radius / CELL_SIZE)
	var center_cell := _pos_to_cell(pos)
	var radius_sq: float = radius * radius
	
	for dx in range(-cells_to_check, cells_to_check + 1):
		for dz in range(-cells_to_check, cells_to_check + 1):
			var cell := Vector2i(center_cell.x + dx, center_cell.y + dz)
			if not _grid.has(cell): continue
			for entity in _grid[cell]:
				if not is_instance_valid(entity): continue
				if not entity.is_alive: continue
				if group_filter != "" and not entity.is_in_group(group_filter):
					continue
				var dist_sq: float = pos.distance_squared_to(entity.global_position)
				if dist_sq <= radius_sq:
					result.append(entity)
	
	return result


func get_nearest(pos: Vector3, radius: float, group_filter: String = "", exclude: Node = null) -> Node:
	"""Obtener la entidad más cercana. Útil para detección de amenazas."""
	var best: Node = null
	var best_dist_sq: float = radius * radius
	var cells_to_check: int = ceili(radius / CELL_SIZE)
	var center_cell := _pos_to_cell(pos)
	
	for dx in range(-cells_to_check, cells_to_check + 1):
		for dz in range(-cells_to_check, cells_to_check + 1):
			var cell := Vector2i(center_cell.x + dx, center_cell.y + dz)
			if not _grid.has(cell): continue
			for entity in _grid[cell]:
				if entity == exclude: continue
				if not is_instance_valid(entity): continue
				if not entity.is_alive: continue
				if group_filter != "" and not entity.is_in_group(group_filter):
					continue
				var dist_sq: float = pos.distance_squared_to(entity.global_position)
				if dist_sq < best_dist_sq:
					best = entity
					best_dist_sq = dist_sq
	
	return best
