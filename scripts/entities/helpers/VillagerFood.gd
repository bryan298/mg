class_name VillagerFood
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerFood.gd — Lógica de comida del aldeano
##  Usa v.pocket["food"] para raciones personales (bolsillo)
## ═══════════════════════════════════════════════════════════

var v: Villager3D # Referencia al villager (tipado para autocompletado)

func _init(villager: Villager3D) -> void:
	v = villager


## ═══ MÉTODO PRINCIPAL: intentar comer ═══

func try_eat() -> VillagerState:
	v._last_food_name = ""
	v._last_food_icon = ""
	v._last_food_id = ""
	
	# ── 1. BOLSILLO (ración personal) ──
	var pocket_food: Array = _get_pocket_food()
	if pocket_food.size() > 0:
		var ration: Dictionary = pocket_food.pop_back()
		v.pocket["food"] = pocket_food
		v.needs.feed(25.0)
		v._last_food_name = ration.get("name", "ración")
		v._last_food_icon = ration.get("icon", "🍖")
		v._last_food_id = ration.get("id", "generic")
		v.needs.register_meal(v._last_food_id)
		v.state_timer = 2.0
		return EatingState.new(v)
	
	# ── 2. PANTRY DEL HOGAR (solo casas reales, NO camp) ──
	# La comida del hogar ahora requiere una reserva previa antes de caminar.
	# El campamento usa el almacén global (FoodManager) directamente.
	var _home_type: String = v.home_ref.get("type", "")
	if _home_type in ["hut", "house", "stone_house"] and v.home_ref.has("pantry"):
		var pantry = v.home_ref["pantry"]
		var pantry_food: int = pantry.get("food", 0)
		var pantry_reserved: int = pantry.get("reserved_food", 0)
		
		# Solo comemos si hay comida *y* tenemos una reserva (o hay de sobra)
		if pantry_food > 0 and (pantry_reserved > 0 or pantry_food > pantry_reserved):
			pantry["food"] = pantry_food - 1
			if pantry_reserved > 0:
				pantry["reserved_food"] = max(0, pantry_reserved - 1)
				
			# GLUTTON: come 50% más por ración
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
	
	# ── 3. ALMACÉN DE LA ALDEA (FoodManager) - Camp o sin casa ──
	# Aldeanos en casas reales comen de su pantry (paso 2).
	# Aldeanos en camp o sin hogar comen del almacén global.
	if v.home_ref.is_empty() or _home_type == "camp":
		var fm = v._fm
		if fm and fm.has_method("villager_eat"):
			var result: Dictionary = fm.villager_eat(v)
			if result.get("success", false):
				v._last_food_name = result.get("food_name", "comida")
				v._last_food_icon = result.get("food_icon", "🍖")
				v._last_food_id = result.get("food_id", "generic")
				v.state_timer = 2.5
				# Guardar sobras reales en el bolsillo
				var leftovers: int = result.get("leftover_servings", 0)
				for i in range(leftovers):
					var pf: Array = _get_pocket_food()
					if pf.size() < v.MAX_POCKET_FOOD:
						var ration: Dictionary = {
							"id": result.get("food_id", "generic"),
							"name": result.get("food_name", "comida"),
							"icon": result.get("food_icon", "🍖")
						}
						pf.append(ration)
						v.pocket["food"] = pf
						var tmp_gm = v._gm
						if tmp_gm:
							var msg = "🎒 %s guardó sobras de %s en su bolsillo" % [v.villager_name, ration["name"]]
							tmp_gm.game_notification.emit(msg, "info")
							if OS.is_debug_build():
								print("[🎒] " + msg)
				return EatingState.new(v)
	
	# ── 4. SIN COMIDA — hambruna ──
	var gm_ref = v._gm
	if OS.is_debug_build():
		print("[⚠️] %s busca comida pero NO HAY (H:%.0f)" % [v.villager_name, v.needs.hunger])
	v._eat_cooldown = 25.0
	if gm_ref and v.needs.hunger < 30.0:
		# Throttle: solo 1 notificación cada 30s para evitar spam con muchos aldeanos
		var now: float = gm_ref.day * 1440.0 + gm_ref.hour * 60.0  # tiempo en "minutos de juego"
		if not gm_ref.has_meta("last_food_warn") or now - gm_ref.get_meta("last_food_warn") > 5.0:
			gm_ref.set_meta("last_food_warn", now)
			gm_ref.game_notification.emit(
				"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hungry", 5.0, 60.0)
	v.state_timer = randf_range(3.0, 6.0)
	return null


## ═══ BOLSILLO ═══

func _get_pocket_food() -> Array:
	"""Obtener array de raciones del bolsillo."""
	if not v.pocket.has("food"):
		v.pocket["food"] = []
	return v.pocket["food"]


func get_pocket_food_count() -> int:
	return _get_pocket_food().size()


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
	if v.home_ref.is_empty() or not v.home_ref.has("pantry"): return false
	# Solo casas reales reservan pantry; camp come del almacén global
	var ht: String = v.home_ref.get("type", "")
	if ht not in ["hut", "house", "stone_house"]: return false
	
	var pantry = v.home_ref["pantry"]
	var food: int = pantry.get("food", 0)
	var reserved: int = pantry.get("reserved_food", 0)
	
	# Solo reservar si hay comida física real que no esté ya reservada por otro
	if food > reserved:
		pantry["reserved_food"] = reserved + 1
		return true
		
	return false

func unreserve_home_ration() -> void:
	if v.home_ref.is_empty() or not v.home_ref.has("pantry"): return
	
	var pantry = v.home_ref["pantry"]
	var reserved: int = pantry.get("reserved_food", 0)
	if reserved > 0:
		pantry["reserved_food"] = reserved - 1
