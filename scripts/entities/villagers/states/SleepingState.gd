class_name SleepingState
extends VillagerState

func get_state_name() -> String: return "SLEEPING"
func get_state_enum() -> int: return villager.State.SLEEPING
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# El inventario se PRESERVA al dormir — el aldeano no suelta lo que lleva
	villager._set_visible(false)
func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	# ── Sed crítica mientras duerme — despertar si es necesario ──
	if villager.needs.thirst < 10.0:
		# Intentar beber agua guardada en casa (sin despertar)
		if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
			villager.home_ref.stored["water"] = villager.home_ref.stored.get("water", 0) - 1
			villager.needs.drink(50.0)
		else:
			# No hay agua en casa — despertar para ir a buscar
			villager.state_timer = 0.5
			return IdleState.new(villager)
	
	if villager.needs.hunger < 20.0 and villager._eat_cooldown <= 0.0:
		if _try_eat_in_bed():
			villager._eat_cooldown = 30.0
		else:
			villager._eat_cooldown = 30.0
			if villager._gm and villager.needs.hunger < 10.0:
				villager._gm.game_notification.emit(
					"⚠️ %s duerme con hambre — ¡no hay comida!" % villager.villager_name, "warning")
		return null
	
	if villager.job == "watchman" and villager.workplace_ref != null:
		# verificar que workplace tenga la propiedad night_guard
		if "night_guard" in villager.workplace_ref and villager.workplace_ref.night_guard and villager.is_bed_time():
			if villager.needs.energy >= 30.0:
				villager.state_timer = 0.5
				return IdleState.new(villager)
	
	if not villager.is_bed_time() and villager.needs.energy >= 50.0:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	return null

func exit() -> void:
	villager._set_visible(true)
	# ── L1: Marcar que acaba de despertar para proteger primer ciclo ──
	villager.on_wake_up()
	# El inventario se PRESERVA al despertar — el aldeano sigue con lo que tenía

func _try_eat_in_bed() -> bool:
	"""Intentar comer silenciosamente sin salir de casa."""
	
	if villager.home_ref == null:
		return false
	
	var home_type: String = villager.home_ref.type
	if home_type in ["hut", "house", "stone_house"]:
		var stored: Dictionary = villager.home_ref.stored
		var best_id: String = ""
		for fid in ["stew", "bread", "smoked_meat", "vegetable", "pumpkin_food", "apple", "berries", "milk", "egg", "fish", "raw_meat"]:
			if stored.get(fid, 0) > 0:
				best_id = fid
				break
		if best_id != "":
			stored[best_id] = stored.get(best_id, 0) - 1
			villager.needs.feed(25.0)
			villager.needs.register_meal(VillagerFood.meal_category(best_id))
			return true
	
	var fm = villager.fm
	if fm and fm.has_method("villager_eat"):
		var result: Dictionary = fm.villager_eat(villager)
		if result.get("success", false):
			if not result.get("fed", false):
				villager.needs.feed(result.get("nutrition", 25.0))
			villager.needs.register_meal(VillagerFood.meal_category(result.get("food_id", "generic")))
			return true
	
	return false
