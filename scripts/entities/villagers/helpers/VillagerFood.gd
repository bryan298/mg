class_name VillagerFood
extends RefCounted

var v: Villager3D

func _init(villager: Villager3D) -> void:
	v = villager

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
			"vegetable", "apple", "berries", "fish",
			"raw_meat", "raw_meat"
		]
		for fid in food_priority:
			if stored.get(fid, 0) > 0:
				best_food_id = fid
				break
		
		if best_food_id != "":
			stored[best_food_id] = stored.get(best_food_id, 0) - 1
				
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var feed_amount: float = 25.0
			if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
				feed_amount = 37.0
			v.needs.feed(feed_amount)
			v.last_food_name = "comida de casa"
			v.last_food_icon = "🏠"
			v.last_food_id = "home_food"
			v.needs.register_meal("home_food")
			v.state_timer = 2.5
			if v.AI_DEBUG:
				v._vlog("🍽️ Comió %s de CASA | hambre: %.0f → %.0f" % [
					best_food_id, v.get_meta("hunger_before_eating"), v.needs.hunger])
			return EatingState.new(v)
	
	if (v.home_ref == null) or _home_type == "camp":
		var fm = v.fm
		if fm and fm.has_method("villager_eat"):
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var result: Dictionary = fm.villager_eat(v)
			if result.get("success", false):
				v.last_food_name = result.get("food_name", "comida")
				v.last_food_icon = result.get("food_icon", "🍖")
				v.last_food_id = result.get("food_id", "generic")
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
