extends Node
## ═══════════════════════════════════════════════════════════
##  FoodManager3D.gd — Gestor global de comida
##  Decay diario, estadísticas, API para aldeanos
## ═══════════════════════════════════════════════════════════

const _FDB = preload("res://scripts/food/FoodDatabase3D.gd")
const _FI = preload("res://scripts/food/FoodItem3D.gd")
const _FS = preload("res://scripts/food/FoodStorage3D.gd")

var _village_storage = null
var total_spoiled_today: int = 0
var total_food_eaten: int = 0


func _ready() -> void:
	_village_storage = _FS.new("camp", 50)
	# Comida inicial en pilas del suelo (Main.gd) — NO agregar aquí
	
	await get_tree().process_frame
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.connect("day_changed", _on_day_changed)


func _on_day_changed(_day: int) -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	var season: int = gm.season if gm else 0
	total_spoiled_today = 0
	var result: Dictionary = _village_storage.process_daily_decay(season)
	total_spoiled_today += result["spoiled_count"]
	if total_spoiled_today > 0 and gm:
		gm.emit_signal("notification",
			"🗑️ %d alimentos se estropearon" % total_spoiled_today, "warning")


func villager_eat(villager: Node) -> Dictionary:
	"""Un aldeano intenta comer."""
	if _village_storage.has_food():
		var food = _village_storage.take_best_food(true)
		if food:
			var result: Dictionary = _apply_food_effects(villager, food)
			# Actualizar contador global para el HUD
			var gm = get_node_or_null("/root/GameManager3D")
			if gm:
				gm.resources["food"] = get_total_food_count()
				gm.emit_signal("resources_changed", gm.resources)
			return result
	return {"success": false, "reason": "no_food"}


func _apply_food_effects(villager: Node, food) -> Dictionary:
	var effects: Dictionary = food.consume_one_serving()
	var data: Dictionary = _FDB.get_food(food.food_id)
	villager.needs.hunger += effects.get("nutrition", 0)
	villager.needs.energy += effects.get("energy", 0)
	villager.needs.health += effects.get("health", 0)
	villager.needs.happiness += effects.get("happiness", 0)
	villager.needs.hunger = clampf(villager.needs.hunger, 0.0, 100.0)
	villager.needs.energy = clampf(villager.needs.energy, 0.0, 100.0)
	villager.needs.health = clampf(villager.needs.health, 0.0, 100.0)
	villager.needs.happiness = clampf(villager.needs.happiness, 0.0, 100.0)
	
	var sickness_chance: float = effects.get("sickness_chance", 0.0)
	if randf() < sickness_chance and not villager.needs.is_sick:
		villager.needs.is_sick = true
		villager.needs.sickness_type = "food_poisoning"
		villager.needs.sickness_timer = randf_range(3.0, 6.0)
	
	total_food_eaten += 1
	return {"success": true, "food_name": data.get("name", "?"), "food_icon": data.get("icon", "?")}


func take_food_for_pocket() -> Dictionary:
	"""Tomar comida del almacén SIN aplicar efectos nutricionales (para bolsillo)."""
	if _village_storage.has_food():
		var food = _village_storage.take_best_food(true)
		if food:
			var data: Dictionary = _FDB.get_food(food.food_id)
			# Actualizar contador global
			var gm = get_node_or_null("/root/GameManager3D")
			if gm:
				gm.resources["food"] = get_total_food_count()
				gm.emit_signal("resources_changed", gm.resources)
			return {"success": true, "food_name": data.get("name", "?"), "food_icon": data.get("icon", "?")}
	return {"success": false}


func add_food_to_village(food_id: String, qty: int = 1) -> int:
	var added: int = _village_storage.add_food(food_id, qty)
	# Actualizar recursos globales
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.resources["food"] = get_total_food_count()
		gm.emit_signal("resources_changed", gm.resources)
	return added


func add_wolf_meat_drop() -> void:
	add_food_to_village("raw_wolf_meat", 2)


func get_total_food_count() -> int:
	return _village_storage.get_total_items()

func get_village_storage():
	return _village_storage

func get_food_summary() -> Dictionary:
	"""Retorna {food_id: cantidad} de todos los alimentos almacenados."""
	var summary: Dictionary = {}
	for item in _village_storage.items:
		if item.quantity <= 0: continue
		summary[item.food_id] = summary.get(item.food_id, 0) + item.quantity
	return summary

func get_food_summary_text() -> String:
	var total: int = get_total_food_count()
	var fresh: float = _village_storage.get_average_freshness()
	return "🍖%d items | %.0f%% fresco" % [total, fresh]
