class_name ResourceManager
extends RefCounted

const FOOD_TYPES: Array[String] = [
	"berries", "apple", "vegetable", "bread",
	"raw_meat", "fish", "stew", "smoked_meat",
	"pumpkin_food", "wheat_grain", "egg", "milk"
]

var _gm: Node = null
var _bm_cached: Node = null

func _init(gm: Node) -> void:
	_gm = gm

func _get_bm():
	if is_instance_valid(_bm_cached): return _bm_cached
	var svc = _gm.get_node_or_null("/root/Services") if _gm else null
	if svc and svc.building_manager:
		_bm_cached = svc.building_manager
		return _bm_cached
	_bm_cached = _gm.get_node_or_null("/root/Main/BuildingManager") if _gm else null
	return _bm_cached

func _building_accepts(b, res_type: String) -> bool:
	"""¿Este edificio puede guardar este tipo de recurso?"""
	var btype: String = b.type
	if not b.active: return false
	if btype == "camp":
		return res_type in ["wood", "stone", "tools", "iron_ingot"] or res_type in FOOD_TYPES
	if btype == "storehouse":
		# Acepta todo lo que su catálogo declara en "storage" (antes una lista fija dejaba
		# afuera oro, cuero, herramientas y lingotes de oro, que se perdían al depositar).
		return b.data.get("storage", {}).has(res_type)
	if btype == "granary":
		return res_type in FOOD_TYPES or res_type.ends_with("_seed")
	return false

func _get_building_cap(b, res_type: String) -> int:
	"""Capacidad máxima de este edificio para este recurso."""
	var storage_caps: Dictionary = b.data.get("storage", {})
	if b.type == "camp":
		if res_type in FOOD_TYPES:
			return storage_caps.get("food", 40)
		return storage_caps.get(res_type, 40)
	if res_type in FOOD_TYPES:
		return storage_caps.get("food", 0)
	return storage_caps.get(res_type, 0)

func _get_building_stored(b, res_type: String) -> int:
	"""Cuánto tiene este edificio de este recurso."""
	var stored: Dictionary = b.stored
	if res_type == "food":
		var total: int = 0
		for ft in FOOD_TYPES:
			total += stored.get(ft, 0)
		return total
	return stored.get(res_type, 0)

func _get_building_food_total(b) -> int:
	"""Total de comida en un edificio (todas las variantes)."""
	var stored: Dictionary = b.stored
	var total: int = 0
	for ft in FOOD_TYPES:
		total += stored.get(ft, 0)
	var legacy: int = stored.get("food", 0)
	if legacy > 0:
		stored["raw_meat"] = stored.get("raw_meat", 0) + legacy
		stored.erase("food")
		total += legacy
	return total

func recalc_resources() -> void:
	"""Recalcular gm.resources como SUMA de stored de TODOS los edificios.
	Todo edificio usa stored: camp, granary, casas, etc."""
	var totals: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
	var bm = _get_bm()
	if bm:
		for b in bm.placed_buildings:
			if not b.active: continue
			var stored: Dictionary = b.stored
			if stored.has("food"):
				var legacy: int = stored.get("food", 0)
				if legacy > 0:
					stored["raw_meat"] = stored.get("raw_meat", 0) + legacy
				stored.erase("food")
			for key in stored:
				if key == "reserved_food": continue
				if key in FOOD_TYPES:
					totals["food"] = totals.get("food", 0) + stored[key]
				else:
					totals[key] = totals.get(key, 0) + stored[key]
	_gm.resources = totals
	if _gm.player_village:
		_gm.player_village.update_resources(totals)
	_gm.resources_changed.emit(totals)

func add_resource(type: String, amount: int) -> int:
	"""Depositar recurso en edificios. Retorna lo que NO cupo."""
	# "food" genérico (cosechas viejas, recompensas) no lo guardaba ningún edificio.
	if type == "food":
		type = "vegetable"
	var bm = _get_bm()
	if not bm: return amount
	var remaining: int = amount
	
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not _building_accepts(b, type): continue
		
		var stored: Dictionary = b.stored
		var cap: int = _get_building_cap(b, type)
		var current: int
		if type in FOOD_TYPES:
			current = _get_building_food_total(b)
		else:
			current = stored.get(type, 0)
		var space: int = cap - current
		if space <= 0: continue
		
		var deposit: int = mini(remaining, space)
		stored[type] = stored.get(type, 0) + deposit
		b.stored = stored
		remaining -= deposit
		
	recalc_resources()
	return remaining

func spend_resource(type: String, amount: int) -> bool:
	"""Gastar recurso de los edificios. Retorna true si se pudo."""
	var bm = _get_bm()
	if not bm: return false
	
	var total_available: int = _get_total_stored(type)
	if total_available < amount: return false
	
	var remaining: int = amount
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not b.active: continue
		var stored: Dictionary = b.stored
		var has_amount: int = stored.get(type, 0)
		if has_amount <= 0: continue
		var take: int = mini(has_amount, remaining)
		stored[type] = has_amount - take
		b.stored = stored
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
		if not b.active: continue
		total += b.stored.get(type, 0)
	return total

func get_storage_cap(type: String) -> int:
	"""Capacidad total para un recurso (suma de todos los edificios).
	'food' = capacidad total de comida (cualquier tipo)."""
	var bm = _get_bm()
	if not bm: return 0
	var total: int = 0
	
	if type == "food":
		for b in bm.placed_buildings:
			if not b.active: continue
			var storage_caps: Dictionary = b.data.get("storage", {})
			if storage_caps.has("food"):
				total += storage_caps["food"]
		return total
	
	for b in bm.placed_buildings:
		if not b.active: continue
		if _building_accepts(b, type):
			total += _get_building_cap(b, type)
	return total
