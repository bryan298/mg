class_name SleepingState
extends VillagerState

func get_state_name() -> String: return "SLEEPING"
func get_state_enum() -> int: return villager.State.SLEEPING
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# El inventario se PRESERVA al dormir — el aldeano no suelta lo que lleva
	villager._set_visible(false)
	if OS.is_debug_build():
		print("[Casa] 💤 %s entró a su casa a dormir (E:%d)" % [villager.villager_name, int(villager.needs.energy)])

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	# ── Hambre durante el sueño: comer INTERNAMENTE sin salir ──
	if villager.needs.hunger < 20.0 and villager._eat_cooldown <= 0.0:
		if _try_eat_in_bed():
			if OS.is_debug_build():
				print("[Casa] 🏠 %s comió su provisión nocturna (H:%d)" % [villager.villager_name, int(villager.needs.hunger)])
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
		if villager.AI_DEBUG:
			var gm = villager._gm
			print("[Casa] ☀️ %s despertó (h:%.0f E:%.0f H:%.0f T:%.0f)" % [
				villager.villager_name, gm.hour if gm else -1,
				villager.needs.energy, villager.needs.hunger, villager.needs.thirst])
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	return null

func exit() -> void:
	villager._set_visible(true)
	if OS.is_debug_build():
		print("[Casa] ☀️ %s salió de casa (E:%d)" % [villager.villager_name, int(villager.needs.energy)])
	# El inventario se PRESERVA al despertar — el aldeano sigue con lo que tenía


func _try_eat_in_bed() -> bool:
	"""Intentar comer silenciosamente sin salir de casa."""
	
	# verificar home_ref antes de acceder a sus propiedades
	if villager.home_ref == null:
		return false
	
	# 1. Stored de casa (casas reales) — buscar cualquier tipo de comida
	var home_type: String = villager.home_ref.type
	if home_type in ["hut", "house", "stone_house"]:
		var stored: Dictionary = villager.home_ref.stored
		var best_id: String = ""
		for fid in ["stew", "bread", "cooked_meat", "smoked_meat", "vegetable", "apple", "berries", "fish", "raw_meat", "raw_wolf_meat"]:
			if stored.get(fid, 0) > 0:
				best_id = fid
				break
		if best_id != "":
			stored[best_id] = stored.get(best_id, 0) - 1
			villager.needs.feed(25.0)
			villager.needs.register_meal("home_food")
			return true
	
	# 2. Almacén global (FoodManager) — fallback si stored vacío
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
