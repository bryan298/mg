class_name FoodItem3D
## ═══════════════════════════════════════════════════════════
##  FoodItem3D.gd — Unidad individual de comida con caducidad
## ═══════════════════════════════════════════════════════════

const _FDB = preload("res://scripts/food/FoodDatabase3D.gd")

var food_id: String = ""
var freshness: float = 100.0
var quantity: int = 1
var is_stored: bool = false
var _spoil_days_left: float = 0.0

const FRESH_THRESHOLD: float = 70.0
const DECENT_THRESHOLD: float = 40.0
const STALE_THRESHOLD: float = 15.0


func _init(id: String = "", qty: int = 1, stored: bool = false) -> void:
	food_id = id
	quantity = qty
	is_stored = stored
	freshness = 100.0
	var data: Dictionary = _FDB.get_food(food_id)
	if not data.is_empty():
		if is_stored:
			_spoil_days_left = float(data.get("spoil_days_stored", 10))
		else:
			_spoil_days_left = float(data.get("spoil_days", 5))


func decay_one_day(season: int) -> void:
	var data: Dictionary = _FDB.get_food(food_id)
	if data.is_empty(): return
	var total_days: float
	if is_stored:
		total_days = float(data.get("spoil_days_stored", 10))
	else:
		total_days = float(data.get("spoil_days", 5))
	var season_mult: float = _FDB.SEASON_SPOIL_MULT.get(season, 1.0)
	var decay_per_day: float = (100.0 / total_days) * season_mult
	freshness -= decay_per_day
	_spoil_days_left -= 1.0 / season_mult
	freshness = maxf(freshness, 0.0)
	_spoil_days_left = maxf(_spoil_days_left, 0.0)


func is_fresh() -> bool: return freshness >= FRESH_THRESHOLD
func is_decent() -> bool: return freshness >= DECENT_THRESHOLD and freshness < FRESH_THRESHOLD
func is_stale() -> bool: return freshness >= STALE_THRESHOLD and freshness < DECENT_THRESHOLD
func is_spoiled() -> bool: return freshness < STALE_THRESHOLD


func get_effective_nutrition() -> Dictionary:
	var data: Dictionary = _FDB.get_food(food_id)
	if data.is_empty():
		return {"nutrition": 0, "energy": 0, "health": 0, "happiness": 0}
	var freshness_mult: float
	var health_penalty: float = 0.0
	if freshness >= FRESH_THRESHOLD: freshness_mult = 1.0
	elif freshness >= DECENT_THRESHOLD: freshness_mult = 0.8
	elif freshness >= STALE_THRESHOLD:
		freshness_mult = 0.5
		health_penalty = -5.0
	else:
		freshness_mult = 0.2
		health_penalty = -15.0
	return {
		"nutrition": int(data.get("nutrition", 0) * freshness_mult),
		"energy": int(data.get("energy_bonus", 0) * freshness_mult),
		"health": int(data.get("health_bonus", 0) + health_penalty),
		"happiness": int(data.get("happiness_bonus", 0) * freshness_mult),
		"food_quality": data.get("quality", 0),
		"is_spoiled": is_spoiled(),
		"sickness_chance": _get_sickness_chance(),
	}


func _get_sickness_chance() -> float:
	var data: Dictionary = _FDB.get_food(food_id)
	var base_chance: float = 0.0
	if data.get("category", "") == _FDB.CATEGORY_RAW:
		base_chance = 0.15
	if is_spoiled(): base_chance += 0.30
	elif is_stale(): base_chance += 0.08
	return clampf(base_chance, 0.0, 0.6)


func store() -> void:
	if is_stored: return
	is_stored = true
	var data: Dictionary = _FDB.get_food(food_id)
	var raw_days: float = float(data.get("spoil_days", 5))
	var stored_days: float = float(data.get("spoil_days_stored", 10))
	_spoil_days_left *= stored_days / maxf(raw_days, 1.0)


func unstore() -> void:
	if not is_stored: return
	is_stored = false
	var data: Dictionary = _FDB.get_food(food_id)
	var raw_days: float = float(data.get("spoil_days", 5))
	var stored_days: float = float(data.get("spoil_days_stored", 10))
	_spoil_days_left *= raw_days / maxf(stored_days, 1.0)


func consume_one_serving() -> Dictionary:
	var effects: Dictionary = get_effective_nutrition()
	# Bug #106 fix: SIEMPRE decrementar quantity en 1 al consumir un serving.
	# Antes: si servings==1 (berries, apple, etc.), hacía quantity=0 destruyendo el stack entero.
	quantity = maxi(quantity - 1, 0)
	return effects


func get_display_name() -> String:
	var data: Dictionary = _FDB.get_food(food_id)
	return "%s %s" % [data.get("icon", "?"), data.get("name", "?")]

func get_days_left() -> int:
	return maxi(int(_spoil_days_left), 0)
