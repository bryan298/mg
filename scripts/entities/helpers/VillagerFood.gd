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
			v._last_food_id = result.get("food_id", "generic")
			v._change_state(EatingState.new(v))
			v.state = v.State.EATING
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
						tmp_gm.emit_signal("notification", msg, "info")
						print("[🎒] " + msg)
			return
	
	# ── 4. SIN COMIDA — hambruna ──
	var gm_ref = v._gm
	print("[⚠️] %s busca comida pero NO HAY (H:%.0f)" % [v.villager_name, v.needs.hunger])
	v._eat_cooldown = 60.0  # No intentar comer por 60 seg, hacer otras cosas
	if gm_ref and v.needs.hunger < 30.0:
		gm_ref.emit_signal("notification",
			"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hungry", 5.0, 60.0)
	v.state_timer = randf_range(3.0, 6.0)  # Volver a decidir rápido para hacer otras cosas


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
	v.needs.feed(30.0)
	v.needs.register_meal("generic")
	v._last_food_name = "provisiones"
	v._last_food_icon = "🍖"
	v._last_food_id = "generic"
