extends GutTest

class SimNeeds:
	var hunger: float = 80.0
	var thirst: float = 80.0
	var energy: float = 90.0
	var health: float = 100.0
	var happiness: float = 70.0
	var warmth: float = 80.0
	var is_alive: bool = true
	
	func tick(delta: float, is_sleeping: bool, is_working: bool) -> void:
		if is_sleeping:
			energy = minf(energy + delta * 0.13, 100.0)
			hunger -= delta * 0.017
			thirst -= delta * 0.025
			warmth = minf(warmth + delta * 0.05, 100.0)
		elif is_working:
			hunger -= delta * 0.05
			thirst -= delta * 0.067
			energy -= delta * 0.033
			warmth -= delta * 0.008
		else:
			hunger -= delta * 0.033
			thirst -= delta * 0.05
			energy -= delta * 0.017
			warmth -= delta * 0.005
		
		hunger = maxf(hunger, 0.0)
		thirst = maxf(thirst, 0.0)
		energy = maxf(energy, 0.0)
		warmth = maxf(warmth, 0.0)
		
		if hunger < 10.0: health -= delta * 0.017
		if thirst < 10.0: health -= delta * 0.025
		health = maxf(health, 0.0)
		if health <= 0.0: is_alive = false
	
	func eat() -> void:
		hunger = minf(hunger + 25.0, 100.0)
		happiness = minf(happiness + 3.0, 100.0)
	
	func drink() -> void:
		thirst = minf(thirst + 30.0, 100.0)
	
	func get_mood() -> String:
		var avg: float = (hunger + thirst + energy + happiness) / 4.0
		if avg > 70: return "😊 Feliz"
		elif avg > 50: return "😐 Contento"
		elif avg > 30: return "😟 Infeliz"
		return "😰 Miserable"
	
	func get_work_efficiency() -> float:
		var factor: float = 1.0
		if hunger < 30: factor *= 0.7
		if thirst < 20: factor *= 0.6
		if energy < 30: factor *= 0.5
		return maxf(factor, 0.3)

class SimBuilding:
	var type: String
	var data: Dictionary
	var stored: Dictionary = {}
	
	func _init(btype: String) -> void:
		type = btype
		data = BuildingData3D.get_building(btype)
		for res in data.get("storage", {}):
			stored[res] = 0
	
	func deposit(res: String, amount: int) -> int:
		var max_cap: int = data.get("storage", {}).get(res, 0)
		var can_fit: int = max_cap - stored.get(res, 0)
		var deposited: int = mini(amount, can_fit)
		stored[res] = stored.get(res, 0) + deposited
		return deposited
	
	func withdraw(res: String, amount: int) -> int:
		var available: int = stored.get(res, 0)
		var taken: int = mini(amount, available)
		stored[res] -= taken
		return taken

class SimWorld:
	var hour: float = 7.0
	var day: int = 1
	var total_seconds: float = 0.0
	
	const SECONDS_PER_GAME_HOUR: float = 25.0
	
	func advance(real_seconds: float) -> void:
		total_seconds += real_seconds
		var game_hours: float = real_seconds / SECONDS_PER_GAME_HOUR
		hour += game_hours
		while hour >= 24.0:
			hour -= 24.0
			day += 1
	
	func is_bed_time() -> bool:
		return hour >= 20.0 or hour < 7.0
	
	func is_work_time() -> bool:
		return hour >= 7.0 and hour < 18.0
	
	func is_evening() -> bool:
		return hour >= 18.0 and hour < 20.0
	
	func get_time_string() -> String:
		return "Día %d %02d:%02d" % [day, int(hour), int(fmod(hour * 60, 60))]

func test_sim_villager_3_day_life() -> void:
	gut.p("")
	gut.p("╔══════════════════════════════════════════════════════╗")
	gut.p("║  SIMULACIÓN: 3 Días de vida — Pedro el Leñador     ║")
	gut.p("╚══════════════════════════════════════════════════════╝")
	gut.p("")
	
	var world := SimWorld.new()
	var needs := SimNeeds.new()
	
	var house := SimBuilding.new("hut")
	house.deposit("food", 5)
	house.deposit("water", 10)
	house.deposit("wood", 3)
	
	var lj_hut := SimBuilding.new("lumberjack")
	var storehouse := SimBuilding.new("storehouse")
	storehouse.deposit("food", 30)
	
	var state: String = "SLEEPING"
	var wood_chopped_total: int = 0
	var meals_eaten: int = 0
	var drinks_taken: int = 0
	var trips_to_forest: int = 0
	var times_slept: int = 0
	var wood_deposited_storehouse: int = 0
	
	var activity_timer: float = 0.0
	var lj_trip_timer: float = 0.0
	
	const CHOP_DURATION: float = 6.0
	const WOOD_PER_CHOP: int = 5
	const TRIP_TIME: float = 25.0
	const EAT_DURATION: float = 8.0
	const DRINK_DURATION: float = 5.0
	const SIM_STEP: float = 5.0
	const TOTAL_DAYS: int = 3
	
	var log_lines: Array[String] = []
	var last_state: String = ""
	var day_summaries: Array[String] = []
	var current_day: int = 1
	var day_wood: int = 0
	var day_meals: int = 0
	var day_drinks: int = 0
	
	while world.day <= TOTAL_DAYS:
		if world.day > current_day:
			day_summaries.append("  📅 Día %d: 🪵%d cortada, 🍖%d comidas, 💧%d bebidas" % [
				current_day, day_wood, day_meals, day_drinks])
			current_day = world.day
			day_wood = 0
			day_meals = 0
			day_drinks = 0
		
		var prev_state: String = state
		
		if world.is_bed_time() and state != "SLEEPING":
			if state != "WALKING_HOME":
				state = "WALKING_HOME"
				activity_timer = 15.0
		
		elif needs.hunger < 30.0 and state not in ["EATING", "SLEEPING"]:
			if house.stored.get("food", 0) > 0 or storehouse.stored.get("food", 0) > 0:
				state = "EATING"
				activity_timer = EAT_DURATION
		
		elif needs.thirst < 10.0 and state not in ["DRINKING", "SLEEPING"]:
			state = "DRINKING"
			activity_timer = DRINK_DURATION
		
		elif needs.energy < 5.0 and state != "RESTING_SIT":
			state = "RESTING_SIT"
			activity_timer = 30.0
		
		elif needs.hunger < 50.0 and state == "IDLE" and (house.stored.get("food", 0) > 0 or storehouse.stored.get("food", 0) > 0):
			state = "EATING"
			activity_timer = EAT_DURATION
		
		elif needs.thirst < 20.0 and state == "IDLE":
			state = "DRINKING"
			activity_timer = DRINK_DURATION
		
		elif state == "IDLE" and world.is_evening():
			var home_food: int = house.stored.get("food", 0)
			var food_cap: int = house.data.get("storage", {}).get("food", 20)
			if home_food < food_cap * 0.5 and storehouse.stored.get("food", 0) > 0:
				state = "FETCHING_HOME"
				activity_timer = 30.0
		
		elif state == "IDLE" and world.is_work_time() and needs.energy > 25.0:
			state = "LUMBERJACK_SEARCH"
			activity_timer = 5.0
		
		match state:
			"SLEEPING":
				needs.tick(SIM_STEP, true, false)
				if not world.is_bed_time() and needs.energy > 50.0:
					state = "IDLE"
					times_slept += 1
			
			"WALKING_HOME":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					state = "SLEEPING"
			
			"RESTING_SIT":
				needs.tick(SIM_STEP, true, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					state = "IDLE"
			
			"EATING":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					if house.stored.get("food", 0) > 0:
						house.withdraw("food", 1)
					elif storehouse.stored.get("food", 0) > 0:
						storehouse.withdraw("food", 1)
					needs.eat()
					meals_eaten += 1
					day_meals += 1
					state = "IDLE"
			
			"DRINKING":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					if house.stored.get("water", 0) > 0:
						house.withdraw("water", 1)
					needs.drink()
					drinks_taken += 1
					day_drinks += 1
					state = "IDLE"
			
			"FETCHING_HOME":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					var taken: int = storehouse.withdraw("food", 5)
					house.deposit("food", taken)
					state = "IDLE"
			
			"LUMBERJACK_SEARCH":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					state = "LUMBERJACK_WALK"
					activity_timer = 10.0
			
			"LUMBERJACK_WALK":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					state = "LUMBERJACK_CHOP"
					activity_timer = CHOP_DURATION
			
			"LUMBERJACK_CHOP":
				needs.tick(SIM_STEP, false, true)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					wood_chopped_total += WOOD_PER_CHOP
					day_wood += WOOD_PER_CHOP
					trips_to_forest += 1
					state = "LUMBERJACK_RETURN"
					activity_timer = 10.0
			
			"LUMBERJACK_RETURN":
				needs.tick(SIM_STEP, false, false)
				activity_timer -= SIM_STEP
				if activity_timer <= 0:
					var dep: int = lj_hut.deposit("wood", WOOD_PER_CHOP)
					if dep < WOOD_PER_CHOP:
						var overflow: int = WOOD_PER_CHOP - dep
						var to_sh: int = storehouse.deposit("wood", overflow)
						wood_deposited_storehouse += to_sh
					state = "IDLE"
			
			"IDLE":
				needs.tick(SIM_STEP, false, false)
		
		if state != prev_state:
			var line: String = "  %s | %s → %s | H:%d%% S:%d%% E:%d%% | %s" % [
				world.get_time_string(), prev_state, state,
				int(needs.hunger), int(needs.thirst), int(needs.energy),
				needs.get_mood()]
			log_lines.append(line)
		
		world.advance(SIM_STEP)
		
		if not needs.is_alive:
			log_lines.append("  💀 ¡PEDRO MURIÓ el %s!" % world.get_time_string())
			break
	
	day_summaries.append("  📅 Día %d: 🪵%d cortada, 🍖%d comidas, 💧%d bebidas" % [
		current_day, day_wood, day_meals, day_drinks])
	
	gut.p("📋 LOG DE ACTIVIDADES (cambios de estado):")
	gut.p("  ─────────────────────────────────────────────────")
	for line in log_lines:
		gut.p(line)
	
	gut.p("")
	gut.p("📊 RESUMEN POR DÍA:")
	for s in day_summaries:
		gut.p(s)
	
	gut.p("")
	gut.p("📊 TOTALES (3 días):")
	gut.p("  🪵 Madera cortada: %d" % wood_chopped_total)
	gut.p("  🪵 Depositada en almacén: %d" % wood_deposited_storehouse)
	gut.p("  🪓 Viajes al bosque: %d" % trips_to_forest)
	gut.p("  🍖 Comidas: %d" % meals_eaten)
	gut.p("  💧 Bebidas: %d" % drinks_taken)
	gut.p("  😴 Siestas/noches: %d" % times_slept)
	
	gut.p("")
	gut.p("🏠 Estado final casa:")
	gut.p("  🍖 Comida: %d | 💧 Agua: %d | 🪵 Leña: %d" % [
		house.stored.get("food", 0),
		house.stored.get("water", 0),
		house.stored.get("wood", 0)])
	
	gut.p("🏪 Estado final almacén:")
	gut.p("  🍖 Comida: %d | 🪵 Madera: %d" % [
		storehouse.stored.get("food", 0),
		storehouse.stored.get("wood", 0)])
	
	gut.p("🧑 Estado final Pedro:")
	gut.p("  Hambre: %d%% | Sed: %d%% | Energía: %d%% | Salud: %d%% | %s" % [
		int(needs.hunger), int(needs.thirst), int(needs.energy),
		int(needs.health), needs.get_mood()])
	gut.p("  Vivo: %s" % ("✅ SÍ" if needs.is_alive else "❌ NO"))
	
	assert_true(needs.is_alive, "Pedro debe sobrevivir 3 días")
	assert_gt(wood_chopped_total, 0, "Debe haber cortado madera")
	assert_gt(meals_eaten, 0, "Debe haber comido")
	assert_gt(drinks_taken, 0, "Debe haber bebido")
	assert_gt(times_slept, 0, "Debe haber dormido")
	assert_gt(needs.health, 50.0, "Salud debe estar razonable después de 3 días")
	assert_true(needs.hunger > 0.0 or meals_eaten > 5, "No debe morir de hambre")
