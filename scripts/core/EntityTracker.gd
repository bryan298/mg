extends Node
## ═══════════════════════════════════════════════════════════
##  EntityTracker.gd — Cache de entidades y spatial hash
##  Evita llamar get_nodes_in_group() en cada entidad cada frame.
##  Provee detección espacial O(1) en vez de O(n).
## ═══════════════════════════════════════════════════════════

# ── Listas cacheadas (se actualizan cada 0.25s) ──
var villagers: Array = []
var wolves: Array = []
var deer: Array = []
var bandits: Array = []

# ── Spatial hash grid ──
const CELL_SIZE: float = 20.0 # 20×20 unidades por celda
var _grid: Dictionary = {} # Vector2i -> Array[Node]
var _update_timer: float = 0.0

func _process(delta: float) -> void:
	_update_timer -= delta
	if _update_timer > 0.0: return
	_update_timer = 0.25 # Actualizar cada 0.25s
	
	# Refrescar listas cacheadas
	villagers = get_tree().get_nodes_in_group("villagers")
	wolves = get_tree().get_nodes_in_group("wolves")
	deer = get_tree().get_nodes_in_group("deer")
	bandits = get_tree().get_nodes_in_group("bandits")
	
	# Actualización incremental del spatial hash
	var all_current: Dictionary = {}
	
	for entity in villagers:
		if is_instance_valid(entity) and entity.is_alive:
			_update_entity(entity)
			all_current[entity.get_instance_id()] = true
	for entity in wolves:
		if is_instance_valid(entity) and entity.is_alive:
			_update_entity(entity)
			all_current[entity.get_instance_id()] = true
	for entity in deer:
		if is_instance_valid(entity) and entity.is_alive:
			_update_entity(entity)
			all_current[entity.get_instance_id()] = true
	for entity in bandits:
		if is_instance_valid(entity) and "is_alive" in entity and entity.is_alive:
			_update_entity(entity)
			all_current[entity.get_instance_id()] = true
	
	# Limpiar entidades muertas/removidas del grid (cada 10 ciclos para ahorrar CPU)
	_cleanup_counter += 1
	if _cleanup_counter >= 10:
		_cleanup_counter = 0
		_cleanup_dead_entities()


var _entity_cells: Dictionary = {} # entity_id -> Vector2i (última celda conocida)
var _cleanup_counter: int = 0


func _update_entity(entity: Node) -> void:
	var new_cell := _pos_to_cell(entity.global_position)
	var eid: int = entity.get_instance_id()
	
	if _entity_cells.has(eid):
		var old_cell: Vector2i = _entity_cells[eid]
		if old_cell == new_cell:
			return # No se movió de celda, nada que hacer
		# Remover de celda vieja
		if _grid.has(old_cell):
			_grid[old_cell].erase(entity)
			if _grid[old_cell].is_empty():
				_grid.erase(old_cell)
	
	# Insertar en celda nueva
	if not _grid.has(new_cell):
		_grid[new_cell] = []

	if entity not in _grid[new_cell]:
		_grid[new_cell].append(entity)
	_entity_cells[eid] = new_cell


func _cleanup_dead_entities() -> void:
	"""Remover entidades inválidas del grid (GC seguro)."""
	var to_remove: Array[int] = []
	for eid in _entity_cells:
		# Verificar si la entidad sigue existiendo
		var inst = instance_from_id(eid)
		if not inst or not is_instance_valid(inst):
			to_remove.append(eid)
	for eid in to_remove:
		if _entity_cells.has(eid):
			var cell: Vector2i = _entity_cells[eid]
			if _grid.has(cell):
				# Filtrar entidades inválidas de esta celda
				_grid[cell] = _grid[cell].filter(func(e): return is_instance_valid(e))
				if _grid[cell].is_empty():
					_grid.erase(cell)
			_entity_cells.erase(eid)


func _insert(entity: Node) -> void:
	var cell := _pos_to_cell(entity.global_position)
	if not _grid.has(cell):
		_grid[cell] = []
	_grid[cell].append(entity)


func _pos_to_cell(pos: Vector3) -> Vector2i:

	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.z / CELL_SIZE))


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
