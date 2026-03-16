class_name SleepingState
extends VillagerState

func get_state_name() -> String: return "SLEEPING"
func get_state_enum() -> int: return villager.State.SLEEPING
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# Depositar inventario ANTES de dormir (no perder recursos)
	if villager._has_inventory():
		villager._deposit_inventory()
	villager._set_visible(false)

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	# ── Hambre durante el sueño: comer INTERNAMENTE sin salir ──
	if villager.needs.hunger < 20.0 and villager._eat_cooldown <= 0.0:
		if _try_eat_in_bed():
			# Comió en casa silenciosamente — sigue durmiendo
			villager._eat_cooldown = 30.0
		else:
			# No hay comida en ningún lado — seguir durmiendo, no despertar
			villager._eat_cooldown = 30.0
			if villager._gm and villager.needs.hunger < 10.0:
				villager._gm.game_notification.emit(
					"⚠️ %s duerme con hambre — ¡no hay comida!" % villager.villager_name, "warning")
		# NUNCA despertar por hambre — solo comer internamente o esperar
		return null
	
	# Si es vigía y activaron guardia nocturna → despertarse para ir a la torre
	# requiere energía mínima para evitar bucle despertar→torre→dormir→despertar
	if villager.job == "watchman" and villager.workplace_ref != null:
		# verificar que workplace tenga la propiedad night_guard
		if "night_guard" in villager.workplace_ref and villager.workplace_ref.night_guard and villager.is_bed_time():
			if villager.needs.energy >= 30.0:
				if OS.is_debug_build():
					print("[🗼 %s] ¡Guardia nocturna activada! Despertando... (E:%.0f)" % [villager.villager_name, villager.needs.energy])
				villager.state_timer = 0.5
				return IdleState.new(villager)
	
	# Hora de despertar normal
	if not villager.is_bed_time() and villager.needs.energy >= 50.0:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	return null

func exit() -> void:
	villager._set_visible(true)
	# Safety: depositar cualquier cosa que aún tenga al despertar
	if villager._has_inventory():
		villager._deposit_inventory()


func _try_eat_in_bed() -> bool:
	"""Intentar comer silenciosamente sin salir de casa."""
	
	# 1. Bolsillo (ración personal)
	if villager.pocket.has("food"):
		var pocket_food: Array = villager.pocket["food"]
		if pocket_food.size() > 0:
			var ration: Dictionary = pocket_food.pop_back()
			villager.pocket["food"] = pocket_food
			villager.needs.feed(25.0)
			villager.needs.register_meal(ration.get("id", "generic"))
			return true
	
	# verificar home_ref antes de acceder a sus propiedades
	if villager.home_ref == null:
		return false
	
	# 2. Pantry de casa (casas reales)
	var home_type: String = villager.home_ref.type
	if home_type in ["hut", "house", "stone_house"]:
		var pantry: Dictionary = villager.home_ref.pantry
		if pantry.get("food", 0) > 0:
			pantry["food"] = pantry["food"] - 1
			villager.needs.feed(25.0)
			villager.needs.register_meal("home_food")
			return true
	
	# 3. Almacén global (FoodManager) — fallback para TODOS si pantry vacía
	var fm = villager._fm
	if fm and fm.has_method("villager_eat"):
		var result: Dictionary = fm.villager_eat(villager)
		if result.get("success", false):
			# Si villager_eat no hizo feed() internamente, hacerlo aquí
			if not result.get("fed", false):
				villager.needs.feed(result.get("nutrition", 25.0))
			villager.needs.register_meal(result.get("food_id", "generic"))  # M6 fix
			return true
	
	# 4. No hay comida en ningún lado
	return false
