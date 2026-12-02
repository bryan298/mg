extends Node

const _FDB = preload("res://scripts/food/FoodDatabase3D.gd")

var FOOD_TYPES: Array[String]:
	get: return ResourceManager.FOOD_TYPES

## El trigo en grano va último: se come solo si no queda otra cosa (es lo que muele
## el molino). Calabaza y trigo contaban como comida disponible pero no estaban acá:
## el aldeano iba al granero, no tomaba nada y repetía.
const FOOD_PRIORITY: Array[String] = [
	"stew", "bread", "smoked_meat",
	"vegetable", "pumpkin_food", "apple", "berries", "milk", "egg", "fish",
	"raw_meat", "wheat_grain"
]

var _gm: Node = null
var _bm: Node = null
var total_spoiled_today: int = 0
var total_food_eaten: int = 0

func _ready() -> void:
	await get_tree().process_frame
	var svc = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	_bm = svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")
	if _gm:
		_gm.connect("day_changed", _on_day_changed)

func _on_day_changed(_day: int) -> void:
	"""Decay diario: reducir comida almacenada por probabilidad."""
	total_spoiled_today = 0
	if not _bm: return
	
	var season: int = _gm.season if _gm else 0
	var season_spoil: Dictionary = {0: 1.0, 1: 1.5, 2: 1.2, 3: 0.6}
	var season_mult: float = season_spoil.get(season, 1.0)

	# Salmar: la sal de las salinas conserva. Se gasta 1 de sal cada 20 de comida
	# guardada; con toda la sal necesaria, la comida se pudre un 70 % menos.
	var total_food: int = 0
	for b in _bm.placed_buildings:
		if not b.active: continue
		for food_id in FOOD_TYPES:
			total_food += int(b.stored.get(food_id, 0))
	var salt_needed: int = int(ceil(float(total_food) / 20.0))
	var salt_used: int = 0
	if salt_needed > 0 and _gm and _gm.has_method("spend_resource"):
		for amount in [salt_needed, salt_needed / 2, salt_needed / 4, 1]:
			if amount > 0 and _gm.spend_resource("salt", amount):
				salt_used = amount
				break
	var salt_protection: float = 1.0 - 0.7 * (float(salt_used) / float(maxi(salt_needed, 1)))
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		var stored: Dictionary = b.stored
		var btype: String = b.type
		# Factor de preservación por tipo de edificio
		var preservation: float = 1.0
		match btype:
			"camp": preservation = 0.85
			"granary": preservation = 0.6
			"hut", "house", "stone_house": preservation = 0.9
		
		for food_id in FOOD_TYPES:
			var qty: int = stored.get(food_id, 0)
			if qty <= 0: continue
			var data: Dictionary = _FDB.get_food(food_id)
			var spoil_days: float = float(data.get("spoil_days_stored", 10))
			# Saber «Conservas en salmuera»: se pudre a la mitad de velocidad
			var decay_chance: float = (1.0 / spoil_days) * season_mult * preservation * salt_protection * Saberes.spoil_mult()
			var spoiled: int = 0
			for _i in range(qty):
				if randf() < decay_chance:
					spoiled += 1
			if spoiled > 0:
				stored[food_id] = qty - spoiled
				total_spoiled_today += spoiled
				if OS.is_debug_build():
					var _fname = data.get("name", food_id)
					var _season_names = ["Primavera", "Verano", "Otoño", "Invierno"]
					var _sname = _season_names[season] if season >= 0 and season < 4 else "Desconocida"
	
	if total_spoiled_today > 0:
		if _gm:
			_gm.game_notification.emit(
				"🗑️ %d alimentos se estropearon%s" % [total_spoiled_today, "" if salt_used > 0 else " (la sal de las salinas los conserva)"], "warning")
			_gm.recalc_resources()

func villager_eat(villager: Node) -> Dictionary:
	"""Un aldeano intenta comer del almacén global (camp/granary)."""
	if not is_instance_valid(villager) or not villager.is_alive:
		return {"success": false, "reason": "dead_villager"}
	
	var best_food_id: String = ""
	var best_building = null
	
	if _bm:
		for food_id in FOOD_PRIORITY:
			for b in _bm.placed_buildings:
				if not b.active: continue
				if b.type not in ["camp", "granary"]: continue
				if b.stored.get(food_id, 0) > 0:
					best_food_id = food_id
					best_building = b
					break
			if best_food_id != "":
				break
	
	if best_food_id == "" or best_building == null:
		return {"success": false, "reason": "no_food"}
	
	# Raciones (edicto): 0, 1 o 2 unidades; nunca más de lo que hay en ese edificio.
	var units: int = mini(EdictSystem.meal_units_now(), int(best_building.stored.get(best_food_id, 0)))
	best_building.stored[best_food_id] = best_building.stored.get(best_food_id, 0) - units
	
	var data: Dictionary = _FDB.get_food(best_food_id)
	var nutrition: float = data.get("nutrition", 25.0)
	# Las claves de FoodDatabase3D son *_bonus: con "energy"/"health"/"happiness" los
	# bonos de cada comida eran siempre 0 (el pan y el estofado no se distinguían).
	var energy: float = data.get("energy_bonus", 0.0)
	var health: float = data.get("health_bonus", 0.0)
	var happiness: float = data.get("happiness_bonus", 0.0)
	
	villager.needs.hunger = clampf(villager.needs.hunger + nutrition, 0.0, 100.0)
	villager.needs.energy = clampf(villager.needs.energy + energy, 0.0, 100.0)
	villager.needs.health = clampf(villager.needs.health + health, 0.0, 100.0)
	villager.needs.happiness = clampf(villager.needs.happiness + happiness, 0.0, 100.0)
	
	var warmth_bonus: float = data.get("warmth", 0.0)
	if warmth_bonus > 0.0 and "warmth" in villager.needs:
		villager.needs.warmth = clampf(villager.needs.warmth + warmth_bonus, 0.0, 100.0)
	
	var sickness_chance: float = data.get("sickness_chance", 0.0)
	if sickness_chance > 0.0 and randf() < sickness_chance and not villager.needs.is_sick:
		villager.needs.is_sick = true
		villager.needs.sickness_type = "food_poisoning"
		villager.needs.sickness_timer = randf_range(3.0, 6.0)
	
	total_food_eaten += 1
	
	if _gm:
		_gm.recalc_resources()
	
	return {
		"success": true,
		"food_name": data.get("name", "comida"),
		"food_icon": data.get("icon", "🍖"),
		"food_id": best_food_id,
		"fed": true,
		"leftover_servings": 0
	}

func add_food_to_village(food_id: String, qty: int = 1) -> int:
	"""Agregar comida a los edificios vía ResourceManager. Retorna cuánto se agregó."""
	if _gm:
		var leftover: int = _gm.add_resource(food_id, qty)
		return qty - leftover
	return 0

func add_wolf_meat_drop() -> void:
	add_food_to_village("raw_meat", 2)

func get_total_food_count() -> int:
	"""Total de comida en TODOS los edificios (lee de gm.resources)."""
	if _gm:
		return _gm.resources.get("food", 0)
	return 0

func get_food_summary() -> Dictionary:
	"""Retorna {food_id: cantidad} de todos los alimentos en todos los edificios."""
	var summary: Dictionary = {}
	if not _bm: return summary
	for b in _bm.placed_buildings:
		if not b.active: continue
		for food_id in FOOD_TYPES:
			var qty: int = b.stored.get(food_id, 0)
			if qty > 0:
				summary[food_id] = summary.get(food_id, 0) + qty
	return summary

func get_food_summary_text() -> String:
	var total: int = get_total_food_count()
	return "🍖%d items" % total

func serialize() -> Dictionary:
	return {
		"total_spoiled_today": total_spoiled_today,
		"total_food_eaten": total_food_eaten,
	}

func deserialize(data: Dictionary) -> void:
	total_spoiled_today = data.get("total_spoiled_today", 0)
	total_food_eaten = data.get("total_food_eaten", 0)

