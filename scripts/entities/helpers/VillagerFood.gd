class_name VillagerFood
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerFood.gd — Lógica de comida del aldeano
## ═══════════════════════════════════════════════════════════

var v: Variant  # Referencia al villager (CharacterBody3D)

func _init(villager) -> void:
	v = villager


func try_eat() -> void:
	v._last_food_name = ""
	v._last_food_icon = ""
	v._last_food_id = ""
	
	# ── 1. RACIÓN PERSONAL (inventario) ──
	if v.food_rations > 0:
		v.food_rations -= 1
		v.needs.feed(25.0)
		var rtype: String = v._food_ration_type if v._food_ration_type != "" else "ración"
		v._last_food_name = rtype
		v._last_food_icon = "🍖"
		v._last_food_id = rtype
		v.needs.register_meal(rtype)
		v._change_state(EatingState.new(v))
		v.state = v.State.EATING
		v.state_timer = 2.0
		if v.food_rations <= 0:
			v._food_ration_type = ""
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
			try_reserve_ration(result)
			return
	
	# ── 4. SIN COMIDA — hambruna ──
	var gm = v._gm
	if gm and v.needs.hunger < 30.0:
		gm.emit_signal("notification",
			"⚠️ %s tiene hambre — ¡no hay comida!" % v.villager_name, "warning")
	v.needs.add_mood_debuff("hungry", 5.0, 60.0)
	v.state = v.State.IDLE
	v.state_timer = randf_range(20.0, 40.0)


func try_reserve_ration(eat_result: Dictionary) -> void:
	"""Después de comer del almacén, chance de guardar una ración extra."""
	if v.food_rations >= v.MAX_RATIONS: return
	
	var reserve_chance: float = 0.40
	match v.needs.villager_trait:
		VillagerNeeds3D.Trait.GLUTTON: reserve_chance = 0.80
		VillagerNeeds3D.Trait.HARD_WORKER: reserve_chance = 0.30
		VillagerNeeds3D.Trait.SOCIABLE: reserve_chance = 0.20
		VillagerNeeds3D.Trait.EARLY_BIRD: reserve_chance = 0.25
		VillagerNeeds3D.Trait.NIGHT_OWL: reserve_chance = 0.25
	
	if randf() < reserve_chance:
		var fm = v._fm
		if fm and fm.has_method("villager_eat"):
			var extra: Dictionary = fm.villager_eat(v)
			if extra.get("success", false):
				v.food_rations += 1
				v._food_ration_type = extra.get("food_name", "ración")


func consume_food() -> void:
	v.needs.feed(30.0)
	v.needs.register_meal("generic")
	v._last_food_name = "provisiones"
	v._last_food_icon = "🍖"
	v._last_food_id = "generic"
