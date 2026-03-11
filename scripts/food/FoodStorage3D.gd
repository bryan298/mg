extends RefCounted
class_name FoodStorage3D
## ═══════════════════════════════════════════════════════════
##  FoodStorage3D.gd — Almacén de alimentos
## ═══════════════════════════════════════════════════════════

const _FDB = preload("res://scripts/food/FoodDatabase3D.gd")
const _FI = preload("res://scripts/food/FoodItem3D.gd")

var items: Array = []
var capacity: int = 20
var storage_type: String = "basic"

const PRESERVATION_BONUS: Dictionary = {
	"basic": 1.0, "camp": 0.85, "granary": 0.6,
	"root_cellar": 0.5, "smokehouse": 0.3,
}


func _init(type: String = "basic", cap: int = 20) -> void:
	storage_type = type
	capacity = cap


func add_food(food_id: String, qty: int = 1) -> int:
	if get_total_items() >= capacity: return 0
	var space: int = capacity - get_total_items()
	var actual_qty: int = mini(qty, space)
	# Bug #60 fix: solo apilar con items MUY frescos (>= 80%), no con items rancios
	for item in items:
		if item.food_id == food_id and item.freshness >= 80.0:
			item.quantity += actual_qty
			item.is_stored = true
			return actual_qty
	var new_item := _FI.new(food_id, actual_qty, true)
	items.append(new_item)
	return actual_qty


func take_best_food(prefer_cooked: bool = true):
	if items.is_empty(): return null
	var best_item = null
	var best_score: float = - INF
	for item in items:
		if item.quantity <= 0: continue
		var data: Dictionary = _FDB.get_food(item.food_id)
		var score: float = 0.0
		if prefer_cooked and _FDB.is_cooked(item.food_id): score += 50.0
		score += item.freshness * 0.3
		score += data.get("quality", 0) * 10.0
		score += data.get("nutrition", 0) * 0.2
		if data.get("requires_cooking", false): score -= 20.0
		if score > best_score:
			best_score = score
			best_item = item
	if best_item == null: return null
	if best_item.quantity > 1:
		best_item.quantity -= 1
		var taken := _FI.new(best_item.food_id, 1, false)
		taken.freshness = best_item.freshness
		taken._spoil_days_left = best_item._spoil_days_left
		taken.unstore()
		return taken
	else:
		items.erase(best_item)
		best_item.unstore()
		return best_item


func process_daily_decay(season: int) -> Dictionary:
	var spoiled_count: int = 0
	var preservation_mult: float = PRESERVATION_BONUS.get(storage_type, 1.0)
	var to_remove: Array = []
	for item in items:
		var data: Dictionary = _FDB.get_food(item.food_id)
		var total_days: float
		if item.is_stored:
			total_days = float(data.get("spoil_days_stored", 10))
		else:
			total_days = float(data.get("spoil_days", 5))
		var season_mult: float = _FDB.SEASON_SPOIL_MULT.get(season, 1.0)
		var decay: float = (100.0 / total_days) * season_mult * preservation_mult
		item.freshness -= decay
		item._spoil_days_left -= 1.0 / (season_mult * preservation_mult)
		item.freshness = maxf(item.freshness, 0.0)
		if item.freshness <= 0.0:
			to_remove.append(item)
			spoiled_count += item.quantity
	for item in to_remove:
		items.erase(item)
	return {"spoiled_count": spoiled_count, "remaining": get_total_items()}


func get_total_items() -> int:
	var total: int = 0
	for item in items: total += item.quantity
	return total

func has_food() -> bool: return get_total_items() > 0

func get_average_freshness() -> float:
	if items.is_empty(): return 0.0
	var total: float = 0.0
	var count: int = 0
	for item in items:
		total += item.freshness * item.quantity
		count += item.quantity
	if count == 0: return 0.0
	return total / float(count)

func get_inventory_text() -> String:
	if items.is_empty(): return "Vacío"
	var lines: Array = []
	for item in items:
		if item.quantity <= 0: continue
		var data: Dictionary = _FDB.get_food(item.food_id)
		lines.append("%s×%d" % [data.get("icon", "?"), item.quantity])
	return " ".join(lines) if not lines.is_empty() else "Vacío"
