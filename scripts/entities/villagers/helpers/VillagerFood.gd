class_name VillagerFood
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerFood.gd — Lógica de comida del aldeano
##  Toda comida se almacena en stored de edificios (unificado)
## ═══════════════════════════════════════════════════════════

var v: Villager3D # Referencia al villager (tipado para autocompletado)

func _init(villager: Villager3D) -> void:
	v = villager


## ═══ MÉTODO PRINCIPAL: intentar comer ═══

func try_eat() -> VillagerState:
	v._last_food_name = ""
	v._last_food_icon = ""
	v._last_food_id = ""
	
	# ── 1. STORED DEL HOGAR (casas reales, NO camp) ──
	var _home_type: String = v.home_ref.type if v.home_ref != null else ""
	if _home_type in ["hut", "house", "stone_house"]:
		var stored = v.home_ref.stored
		
		# Buscar la mejor comida disponible en la casa
		var best_food_id: String = ""
		var food_priority: Array[String] = [
			"stew", "bread", "cooked_meat", "smoked_meat",
			"vegetable", "apple", "berries", "fish",
			"raw_meat", "raw_wolf_meat"
		]
		for fid in food_priority:
			if stored.get(fid, 0) > 0:
				best_food_id = fid
				break
		
		if best_food_id != "":
			stored[best_food_id] = stored.get(best_food_id, 0) - 1
				
			# GLUTTON: come 50% más por ración
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var feed_amount: float = 25.0
			if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
				feed_amount = 37.0
			v.needs.feed(feed_amount)
			v._last_food_name = "comida de casa"
			v._last_food_icon = "🏠"
			v._last_food_id = "home_food"
			v.needs.register_meal("home_food")
			v.state_timer = 2.5
			return EatingState.new(v)
	
	# ── 2. ALMACÉN DE LA ALDEA (FoodManager) - Camp o sin casa ──
	# Aldeanos en camp o sin hogar comen del almacén global.
	if (v.home_ref == null) or _home_type == "camp":
		var fm = v._fm
		if fm and fm.has_method("villager_eat"):
			v.set_meta("hunger_before_eating", v.needs.hunger)
			var result: Dictionary = fm.villager_eat(v)
			if result.get("success", false):
				v._last_food_name = result.get("food_name", "comida")
				v._last_food_icon = result.get("food_icon", "🍖")
				v._last_food_id = result.get("food_id", "generic")
				v.state_timer = 2.5
				return EatingState.new(v)
	
	# ── 3. SIN COMIDA — hambruna ──
	var gm_ref = v._gm
	if OS.is_debug_build():
		# Throttle log: solo 1 print cada 5 min de juego para evitar spam
		var now_min: float = (gm_ref.day * 1440.0 + gm_ref.hour * 60.0) if gm_ref else 0.0
		var last_log: float = v.get_meta("last_no_food_log", -999.0)
		if now_min - last_log >= 5.0:
			v.set_meta("last_no_food_log", now_min)
			print("[⚠️] %s busca comida pero NO HAY (H:%.0f)" % [v.villager_name, v.needs.hunger])
	v._eat_cooldown = 25.0
	if gm_ref and v.needs.hunger < 30.0:
		# Throttle: solo 1 notificación cada 30s para evitar spam con muchos aldeanos
		var now: float = gm_ref.day * 1440.0 + gm_ref.hour * 60.0
		if not gm_ref.has_meta("last_food_warn") or now - gm_ref.get_meta("last_food_warn") > 5.0:
			gm_ref.set_meta("last_food_warn", now)
			gm_ref.game_notification.emit(
				"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hambriento", 5.0, 60.0)
	v.state_timer = randf_range(3.0, 6.0)
	return null


func consume_food() -> void:
	"""Fallback: comida genérica (para EatingState cuando _last_food_name está vacío)."""
	# GLUTTON: come 50% más
	var feed_amount: float = 30.0
	if v.needs.villager_trait == VillagerNeeds3D.Trait.GLUTTON:
		feed_amount = 45.0
	v.needs.feed(feed_amount)
	v.needs.register_meal("generic")
	v._last_food_name = "provisiones"
	v._last_food_icon = "🍖"
	v._last_food_id = "generic"

## ═══ RESERVAS DE COMIDA ═══

func try_reserve_home_ration() -> bool:
	if (v.home_ref == null): return false
	# Solo casas reales reservan; camp come del almacén global
	var ht: String = v.home_ref.type
	if ht not in ["hut", "house", "stone_house"]: return false
	
	var stored = v.home_ref.stored
	var food: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		food += stored.get(ft, 0)
	var reserved: int = stored.get("reserved_food", 0)
	
	# Solo reservar si hay comida física real que no esté ya reservada por otro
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
