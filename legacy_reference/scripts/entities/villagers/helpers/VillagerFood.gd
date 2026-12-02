class_name VillagerFood
extends RefCounted

var v: Villager3D

func _init(villager: Villager3D) -> void:
	v = villager

## Categoría de una comida para la variedad de la dieta. El C++ (register_meal)
## compara el plato favorito de cada rasgo con "meat", "fruit", "bread" y "vegetable",
## y cuenta como variedad las categorías distintas de las últimas 6 comidas. Antes se
## registraba siempre "home_food": ni favorito ni variedad funcionaban.
static func meal_category(food_id: String) -> String:
	match food_id:
		"smoked_meat", "raw_meat", "fish": return "meat"
		"berries", "apple": return "fruit"
		"bread": return "bread"
		"vegetable", "pumpkin_food": return "vegetable"
		"egg", "milk": return "farm"   # lo del ganado cuenta como una categoría más de la dieta
		"stew": return "stew"
	return food_id

## Más lejos que esto, se va a casa a comer en vez de comer "a distancia".
const HOME_EAT_RANGE: float = 8.0

func try_eat() -> VillagerState:
	v.last_food_name = ""
	v.last_food_icon = ""
	v.last_food_id = ""
	
	var _home_type: String = v.home_ref.type if v.home_ref != null else ""
	if _home_type in ["hut", "house", "stone_house"]:
		var stored = v.home_ref.stored
		
		var best_food_id: String = ""
		var food_priority: Array[String] = [
			"stew", "bread", "smoked_meat",
			"vegetable", "pumpkin_food", "apple", "berries", "milk", "egg", "fish",
			"raw_meat"
		]
		for fid in food_priority:
			if stored.get(fid, 0) > 0:
				best_food_id = fid
				break
		
		if best_food_id != "" and v.global_position.distance_to(v.home_ref.position) > HOME_EAT_RANGE:
			# La comida está en casa: se camina hasta ahí (WalkingHomeState vuelve a
			# llamar a try_eat al llegar, ya de cerca). Antes se comía desde el bosque.
			v._target_pos = v.home_ref.position
			return WalkingHomeState.new(v)
		if best_food_id != "":
			# Las raciones (edicto) deciden cuánto se gasta: escasas se saltean una
			# comida de cada cuatro, abundantes cobran doble una de cada cuatro.
			var units: int = mini(EdictSystem.meal_units_now(), int(stored.get(best_food_id, 0)))
			stored[best_food_id] = stored.get(best_food_id, 0) - units
				
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var feed_amount: float = 25.0
			if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
				feed_amount = 37.0
			v.needs.feed(feed_amount)
			v.last_food_name = "comida de casa"
			v.last_food_icon = "🏠"
			v.last_food_id = best_food_id
			v.needs.register_meal(meal_category(best_food_id))
			v.state_timer = 2.5
			if v.AI_DEBUG:
				v._vlog("🍽️ Comió %s de CASA | hambre: %.0f → %.0f" % [
					best_food_id, v.get_meta("hunger_before_eating"), v.needs.hunger])
			return EatingState.new(v)
	
	# Sin casa, casa-campamento o casa sin comida: se come del granero/almacén del pueblo.
	if true:
		var fm = v.fm
		if fm and fm.has_method("villager_eat"):
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var result: Dictionary = fm.villager_eat(v)
			if result.get("success", false):
				v.last_food_name = result.get("food_name", "comida")
				v.last_food_icon = result.get("food_icon", "🍖")
				v.last_food_id = result.get("food_id", "generic")
				v.needs.register_meal(meal_category(v.last_food_id))
				v.state_timer = 2.5
				if v.AI_DEBUG:
					v._vlog("🍽️ Comió %s del PUEBLO | hambre: %.0f → %.0f" % [
						v.last_food_id, v.get_meta("hunger_before_eating"), v.needs.hunger])
				return EatingState.new(v)
	
	var gm_ref = v._gm
	if OS.is_debug_build():
		var now_min: float = (gm_ref.day * 1440.0 + gm_ref.hour * 60.0) if gm_ref else 0.0
		var last_log: float = v.get_meta("last_no_food_log", -999.0)
		if now_min - last_log >= 5.0:
			v.set_meta("last_no_food_log", now_min)
	if v.AI_DEBUG:
		var home_type: String = v.home_ref.type if v.home_ref != null else "sin_casa"
		v._vlog("🍽️ SIN COMIDA | hambre:%.0f | casa:%s | cooldown:25s" % [
			v.needs.hunger, home_type])
	v._eat_cooldown = 25.0
	if gm_ref and v.needs.hunger < 30.0:
		var now: float = gm_ref.day * 1440.0 + gm_ref.hour * 60.0
		if not gm_ref.has_meta("last_food_warn") or now - gm_ref.get_meta("last_food_warn") > 5.0:
			gm_ref.set_meta("last_food_warn", now)
			gm_ref.game_notification.emit(
				"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hambriento", 5.0, 60.0)
	v.state_timer = randf_range(3.0, 6.0)
	return null

func consume_food() -> void:
	"""Fallback: comida genérica (para EatingState cuando last_food_name está vacío)."""
	var feed_amount: float = 30.0
	if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
		feed_amount = 45.0
	v.needs.feed(feed_amount)
	v.needs.register_meal("generic")
	v.last_food_name = "provisiones"
	v.last_food_icon = "🍖"
	v.last_food_id = "generic"

func try_reserve_home_ration() -> bool:
	if (v.home_ref == null): return false
	var ht: String = v.home_ref.type
	if ht not in ["hut", "house", "stone_house"]: return false
	
	var stored = v.home_ref.stored
	var food: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		food += stored.get(ft, 0)
	var reserved: int = stored.get("reserved_food", 0)
	
	if food > reserved:
		stored["reserved_food"] = reserved + 1
		return true
		
	return false

func unreserve_home_ration() -> void:
	if (v.home_ref == null): return
	
	var stored = v.home_ref.stored
	var reserved: int = stored.get("reserved_food", 0)
	if reserved > 0:
		stored["reserved_food"] = reserved - 1
