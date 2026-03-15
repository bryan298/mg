class_name BuildingQueries
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingQueries.gd — Consultas de edificios
##  Extraído de BuildingManager3D para separar responsabilidades
## ═══════════════════════════════════════════════════════════

var _bm: Node3D  # Referencia a BuildingManager3D


func _init(bm: Node3D) -> void:
	_bm = bm


func get_nearest_building(pos: Vector3, btype: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq: float = INF
	var px: float = pos.x
	var pz: float = pos.z
	# SCALE-2: use index when type is specified
	var search_list: Array = _bm._buildings_by_type.get(btype, []) if btype != "" else _bm.placed_buildings
	for b in search_list:
		if not b["active"]: continue
		var bpos: Vector3 = b["position"]
		var dx: float = bpos.x - px
		var dz: float = bpos.z - pz
		var d_sq: float = dx * dx + dz * dz
		if d_sq < best_dist_sq:
			best = b
			best_dist_sq = d_sq
	return best


func get_camp_pos() -> Vector3:
	# SCALE-1: O(1) via index
	var camps: Array = _bm._buildings_by_type.get("camp", [])
	for b in camps:
		if b["active"]:
			return b["position"]
	if _bm._world:
		return _bm._world.get_center()
	return Vector3(100, 0, 100)


func has_well() -> bool:
	# SCALE-1: O(1) via index
	var wells: Array = _bm._buildings_by_type.get("well", [])
	for b in wells:
		if b["active"]: return true
	return false


func get_well_pos() -> Vector3:
	# SCALE-1: O(1) via index
	var wells: Array = _bm._buildings_by_type.get("well", [])
	for b in wells:
		if b["active"]:
			return b["position"]
	return Vector3.ZERO


func get_housing_cap() -> int:
	var cap: int = 0
	for b in _bm.placed_buildings:
		if not b["active"]: continue
		# Bug #59 fix: usar housing_total del building si existe (parcelas con bonus)
		var building_housing: int = b.get("housing_total", 0)
		if building_housing <= 0:
			building_housing = b["data"].get("provides", {}).get("housing", 0)
		cap += building_housing
	return cap


func get_built_types() -> Array[String]:
	"""Lista de tipos de edificio activos (para desbloqueo de armas)."""
	# SCALE-1: O(1) — keys del índice son los tipos
	var types: Array[String] = []
	for t in _bm._buildings_by_type:
		var arr: Array = _bm._buildings_by_type[t]
		for b in arr:
			if b.get("active", false):
				types.append(t)
				break  # Solo necesitamos saber si hay al menos 1 activo
	return types


func get_building_at(pos: Vector3, max_dist: float = 4.0) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = max_dist
	for b in _bm.placed_buildings:
		if not b["active"]: continue
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best


func get_construction_at(pos: Vector3, max_dist: float = 5.0) -> Dictionary:
	"""Buscar sitio de construcción cerca de una posición."""
	var best: Dictionary = {}
	var best_dist: float = max_dist
	for site in _bm.construction_sites:
		var d: float = pos.distance_to(site["position"])
		if d < best_dist:
			best = site
			best_dist = d
	return best


func get_all_buildings() -> Array:
	"""Retorna todos los edificios activos para detección de click."""
	var result: Array = []
	for b in _bm.placed_buildings:
		if b.get("active", false):
			result.append(b)
	return result


func get_construction_sites() -> Array:
	"""Retorna todos los sitios de construcción activos."""
	return _bm.construction_sites
