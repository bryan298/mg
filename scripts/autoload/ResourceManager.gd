class_name ResourceManager
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  ResourceManager.gd — Gestión de recursos globales
##  Extraído de GameManager3D para separar responsabilidades
##  Maneja: add/spend/recalc recursos, building caps, storage
## ═══════════════════════════════════════════════════════════

const FOOD_TYPES: Array[String] = [
	"food", "berries", "apple", "cooked_meat", "vegetable", "bread",
	"raw_meat", "fish", "raw_wolf_meat", "stew", "smoked_meat"
]

var _gm: Node = null  # Referencia al GameManager (para signals)
var _bm_cached: Node = null


func _init(gm: Node) -> void:
	_gm = gm


func _get_bm():
	# PERF-A4: cache building manager reference
	if is_instance_valid(_bm_cached): return _bm_cached
	var svc = _gm.get_node_or_null("/root/Services") if _gm else null
	if svc and svc.building_manager:
		_bm_cached = svc.building_manager
		return _bm_cached
	_bm_cached = _gm.get_node_or_null("/root/Main/BuildingManager") if _gm else null
	return _bm_cached


func _building_accepts(b: Dictionary, res_type: String) -> bool:
	"""¿Este edificio puede guardar este tipo de recurso?"""
	var btype: String = b.get("type", "")
	if not b.get("active", false): return false
	# Camp SIEMPRE acepta wood, stone, y comida (hardcoded, no depende de save)
	if btype == "camp":
		return res_type in ["wood", "stone"] or res_type in FOOD_TYPES
	# Storehouse acepta madera/piedra
	if btype == "storehouse":
		return res_type in ["wood", "stone"]
	# Granary acepta comida
	if btype == "granary":
		return res_type in FOOD_TYPES
	return false


func _get_building_cap(b: Dictionary, res_type: String) -> int:
	"""Capacidad máxima de este edificio para este recurso."""
	var storage_caps: Dictionary = b.get("data", {}).get("storage", {})
	# Camp: fallback a 40 para compatibilidad con saves viejos
	if b.get("type", "") == "camp":
		if res_type in FOOD_TYPES and res_type != "food":
			return storage_caps.get("food", 40)
		return storage_caps.get(res_type, 40)
	# Para comida en granary, usar "food" como key de cap
	if res_type in FOOD_TYPES and res_type != "food":
		return storage_caps.get("food", 0)
	return storage_caps.get(res_type, 0)


func _get_building_stored(b: Dictionary, res_type: String) -> int:
	"""Cuánto tiene este edificio de este recurso."""
	var stored: Dictionary = b.get("stored", {})
	# Para comida, sumar TODOS los food types guardados si buscamos el total "food"
	if res_type == "food":
		var total: int = 0
		for ft in FOOD_TYPES:
			total += stored.get(ft, 0)
		return total
	return stored.get(res_type, 0)


func _get_building_food_total(b: Dictionary) -> int:
	"""Total de comida en un edificio (todas las variantes)."""
	var stored: Dictionary = b.get("stored", {})
	var total: int = 0
	for ft in FOOD_TYPES:
		total += stored.get(ft, 0)
	return total


func recalc_resources() -> void:
	"""Recalcular gm.resources como SUMA de edificios de almacenamiento permanente."""
	var totals: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
	var bm = _get_bm()
	if bm:
		# SCALE-7: solo iterar storage building types via index
		var storage_types: Array = ["camp", "storehouse", "granary"]
		var storage_buildings: Array = []
		if bm.has_method("get_buildings_of_type"):
			for st in storage_types:
				storage_buildings.append_array(bm.get_buildings_of_type(st))
		else:
			for b in bm.placed_buildings:
				if b.get("type", "") in storage_types:
					storage_buildings.append(b)
		for b in storage_buildings:
			if not b.get("active", false): continue
			var stored: Dictionary = b.get("stored", {})
			for key in stored:
				if key in FOOD_TYPES:
					totals["food"] = totals.get("food", 0) + stored[key]
				else:
					totals[key] = totals.get(key, 0) + stored[key]
	_gm.resources = totals
	_gm.resources_changed.emit(totals)


func add_resource(type: String, amount: int) -> int:
	"""Depositar recurso en edificios. Retorna lo que NO cupo."""
	var bm = _get_bm()
	if not bm: return amount
	var remaining: int = amount
	
	# Buscar edificios que acepten este recurso (camp primero)
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not _building_accepts(b, type): continue
		
		var stored: Dictionary = b.get("stored", {})
		var cap: int = _get_building_cap(b, type)
		# Para comida: el espacio es cap - total_de_toda_comida
		var current: int
		if type in FOOD_TYPES:
			current = _get_building_food_total(b)
		else:
			current = stored.get(type, 0)
		var space: int = cap - current
		if space <= 0: continue
		
		var deposit: int = mini(remaining, space)
		stored[type] = stored.get(type, 0) + deposit
		b["stored"] = stored
		remaining -= deposit
	
	recalc_resources()
	return remaining


func spend_resource(type: String, amount: int) -> bool:
	"""Gastar recurso de los edificios. Retorna true si se pudo."""
	var bm = _get_bm()
	if not bm: return false
	
	# Primero verificar que hay suficiente en total
	var total_available: int = _get_total_stored(type)
	if total_available < amount: return false
	
	var remaining: int = amount
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not b.get("active", false): continue
		var stored: Dictionary = b.get("stored", {})
		var has: int = stored.get(type, 0)
		if has <= 0: continue
		var take: int = mini(has, remaining)
		stored[type] = has - take
		b["stored"] = stored
		remaining -= take
	
	recalc_resources()
	return remaining <= 0


func has_resources(cost: Dictionary) -> bool:
	for r in cost:
		if _get_total_stored(r) < cost[r]: return false
	return true


func _get_total_stored(type: String) -> int:
	"""Sumar cuánto hay de un recurso en TODOS los edificios."""
	var bm = _get_bm()
	if not bm: return 0
	var total: int = 0
	for b in bm.placed_buildings:
		if not b.get("active", false): continue
		total += b.get("stored", {}).get(type, 0)
	return total


func get_storage_cap(type: String) -> int:
	"""Capacidad total para un recurso (suma de todos los edificios)."""
	var bm = _get_bm()
	if not bm: return 0
	var total: int = 0
	for b in bm.placed_buildings:
		if not b.get("active", false): continue
		if _building_accepts(b, type):
			total += _get_building_cap(b, type)
	return total
