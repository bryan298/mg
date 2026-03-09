class_name VillagerFood
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerFood.gd — Lógica de comida del aldeano
##  Usa v.pocket["food"] para raciones personales (bolsillo)
## ═══════════════════════════════════════════════════════════

var v: Variant  # Referencia al villager (CharacterBody3D)

func _init(villager) -> void:
	v = villager


## ═══ MÉTODO PRINCIPAL: intentar comer ═══

func try_eat() -> void:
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
		v._change_state(EatingState.new(v))
		v.state = v.State.EATING
		v.state_timer = 2.0
		return
	
	# ── 2. PANTRY DEL HOGAR ──
	if not v.home_ref.is_empty() and v.home_ref.has("pantry"):
		var pantry_food: int = v.home_ref["pantry"].get("food", 0)
		if pantry_food > 0:
			v.home_ref["pantry"]["food"] = pantry_food - 1
			v.needs.feed(25.0)
			v._last_food_name = "comida de casa"
			v._last_food_icon = "🏠"
			v._last_food_id = "home_food"
			v.needs.register_meal("home_food")
			v._change_state(EatingState.new(v))
			v.state = v.State.EATING
			v.state_timer = 2.5
			return
	
	# ── 3. ALMACÉN DE LA ALDEA (FoodManager) ──
	var fm = v._fm
	if fm and fm.has_method("villager_eat"):
		var result: Dictionary = fm.villager_eat(v)
		if result.get("success", false):
			v._last_food_name = result.get("food_name", "comida")
			v._last_food_icon = result.get("food_icon", "🍖")
			v._last_food_id = result.get("food_name", "generic")
			v._change_state(EatingState.new(v))
			v.state = v.State.EATING
			v.state_timer = 2.5
			# Intentar reservar ración extra al bolsillo
			_try_reserve_to_pocket(fm)
			return
	
	# ── 4. SIN COMIDA — hambruna ──
	var gm = v._gm
	print("[⚠️] %s busca comida pero NO HAY (H:%.0f)" % [v.villager_name, v.needs.hunger])
	v._eat_cooldown = 60.0  # No intentar comer por 60 seg, hacer otras cosas
	if gm and v.needs.hunger < 30.0:
		gm.emit_signal("notification",
			"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hungry", 5.0, 60.0)
	v.state = v.State.IDLE
	v.state_timer = randf_range(3.0, 6.0)  # Volver a decidir rápido para hacer otras cosas


## ═══ BOLSILLO ═══

func _get_pocket_food() -> Array:
	"""Obtener array de raciones del bolsillo."""
	if not v.pocket.has("food"):
		v.pocket["food"] = []
	return v.pocket["food"]


func get_pocket_food_count() -> int:
	return _get_pocket_food().size()


func _try_reserve_to_pocket(fm) -> void:
	"""Después de comer del almacén, chance de guardar una ración extra al bolsillo."""
	var pocket_food: Array = _get_pocket_food()
	if pocket_food.size() >= v.MAX_POCKET_FOOD: return
	
	var reserve_chance: float = 0.40
	match v.needs.villager_trait:
		VillagerNeeds3D.Trait.GLUTTON: reserve_chance = 0.80
		VillagerNeeds3D.Trait.HARD_WORKER: reserve_chance = 0.30
		VillagerNeeds3D.Trait.SOCIABLE: reserve_chance = 0.20
		VillagerNeeds3D.Trait.EARLY_BIRD: reserve_chance = 0.25
		VillagerNeeds3D.Trait.NIGHT_OWL: reserve_chance = 0.25
	
	if randf() < reserve_chance:
		if fm.has_method("take_food_for_pocket"):
			var extra: Dictionary = fm.take_food_for_pocket()
			if extra.get("success", false):
				var ration: Dictionary = {
					"id": extra.get("food_name", "generic"),
					"name": extra.get("food_name", "ración"),
					"icon": extra.get("food_icon", "🍖"),
				}
				pocket_food.append(ration)
				v.pocket["food"] = pocket_food
				var gm = v._gm
				if gm:
					var pocket_msg: String = "🎒 %s guardó %s %s en su bolsillo" % [v.villager_name, ration["icon"], ration["name"]]
					gm.emit_signal("notification", pocket_msg, "info")
					print("[🎒] %s (%d/%d)" % [pocket_msg, pocket_food.size(), v.MAX_POCKET_FOOD])


func consume_food() -> void:
	"""Fallback: comida genérica (para EatingState cuando _last_food_name está vacío)."""
	v.needs.feed(30.0)
	v.needs.register_meal("generic")
	v._last_food_name = "provisiones"
	v._last_food_icon = "🍖"
	v._last_food_id = "generic"
