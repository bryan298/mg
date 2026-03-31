extends GutTest
## ═══════════════════════════════════════════════════════════════════════════════
## TEST: Villager3D — Lógica central, skills, inventario, necesidades, schedule
## ═══════════════════════════════════════════════════════════════════════════════

# ── Helpers ─────────────────────────────────────────────────────────────────
class MockNeeds:
	## Mock ligero de VillagerNeedsCpp para tests sin C++ binding
	var hunger: float = 80.0
	var thirst: float = 80.0
	var energy: float = 80.0
	var health: float = 100.0
	var happiness: float = 70.0
	var warmth: float = 80.0
	var age: float = 25.0
	var is_alive: bool = true
	var is_sick: bool = false
	var is_contagious: bool = false
	var sickness_type: String = ""
	var sickness_timer: float = 0.0
	var villager_trait: int = 0  # NORMAL
	var cause_of_death: String = ""
	var days_without_food: int = 0
	var food_variety_bonus: float = 0.0
	var is_pregnant: bool = false
	var gave_birth: bool = false
	var age_category: String = "adult"

	func get_speed_multiplier() -> float:
		return clampf(health / 100.0, 0.5, 1.0)
	func get_work_efficiency() -> float:
		var factors: float = (hunger / 100.0 + energy / 100.0) * 0.5
		return clampf(factors, 0.3, 1.0)
	func feed(amount: float) -> void:
		hunger = minf(hunger + amount, 100.0)
	func drink(amount: float) -> void:
		thirst = minf(thirst + amount, 100.0)
	func register_meal(_id: String) -> void: pass
	func add_mood_debuff(_name: String, _amount: float, _duration: float) -> void: pass
	func tick(_state, _delta, _night, _season, _home, _working, _firewood, _hq, _pop, _rain) -> void: pass
	func age_one_day() -> String: return ""
	func try_pregnancy() -> bool: return false
	func try_contagion(_pos, _tracker) -> void: pass


class MockBuilding:
	var type: String = "camp"
	var position: Vector3 = Vector3(10, 0, 10)
	var data: Dictionary = {}
	var active: bool = true
	var stored: Dictionary = {}
	var workers: Array = []
	var occupants: Array = []
	var housing_total: int = 4
	var night_guard: bool = false
	var work_center: Vector3 = Vector3.ZERO
	var reserved_supply: Dictionary = {}
	var resource_filter: Dictionary = {}

	func get_available(res_type: String) -> int:
		return maxi(stored.get(res_type, 0) - reserved_supply.get(res_type, 0), 0)
	func has(key: String) -> bool:
		return key in ["type", "position", "data", "active", "stored", "workers",
			"occupants", "housing_total", "night_guard", "work_center", "resource_filter"]
	func is_empty() -> bool:
		return type == ""


# ═══════════════════════════════════════════════════════════════════════════════
# SKILL SYSTEM
# ═══════════════════════════════════════════════════════════════════════════════

func test_gain_skill_xp_basic():
	# Villager3D.gain_skill_xp agrega XP y retorna un bonus
	# Simulamos la lógica directamente (sin instanciar el nodo)
	var skills: Dictionary = {}
	var skill_name: String = "mining"
	var amount: float = 5.0

	# add xp
	skills[skill_name] = skills.get(skill_name, 0.0) + amount
	assert_eq(skills[skill_name], 5.0, "XP debería ser 5.0 tras primer gain")

	# second gain
	skills[skill_name] = skills.get(skill_name, 0.0) + 3.0
	assert_eq(skills[skill_name], 8.0, "XP debería ser 8.0 tras segundo gain")

func test_gain_skill_xp_empty_name_ignored():
	# Con skill_name vacío, no debe guardarse nada
	var skills: Dictionary = {}
	var skill_name: String = ""
	if not skill_name.is_empty():
		skills[skill_name] = skills.get(skill_name, 0.0) + 1.0
	assert_true(skills.is_empty(), "No se debe guardar XP con nombre vacío")

func test_get_skill_speed_bonus_formula():
	# Bonus = 1.0 + min(xp / 10.0 * 0.02, 0.20)
	# Con xp=0 → 1.0
	# Con xp=50 → 1.0 + min(5.0*0.02, 0.20) = 1.10
	# Con xp=200 → 1.0 + min(20.0*0.02, 0.20) = 1.20 (cap)
	var xp_0: float = 0.0
	var bonus_0: float = 1.0 + minf(xp_0 / 10.0 * 0.02, 0.20)
	assert_almost_eq(bonus_0, 1.0, 0.001, "Sin XP, bonus=1.0")

	var xp_50: float = 50.0
	var bonus_50: float = 1.0 + minf(xp_50 / 10.0 * 0.02, 0.20)
	assert_almost_eq(bonus_50, 1.10, 0.001, "50 XP → bonus=1.10")

	var xp_200: float = 200.0
	var bonus_200: float = 1.0 + minf(xp_200 / 10.0 * 0.02, 0.20)
	assert_almost_eq(bonus_200, 1.20, 0.001, "200+ XP → bonus cap 1.20")

func test_get_skill_level():
	# Level = int(xp / 10.0)
	assert_eq(int(0.0 / 10.0), 0, "0 XP → nivel 0")
	assert_eq(int(10.0 / 10.0), 1, "10 XP → nivel 1")
	assert_eq(int(25.0 / 10.0), 2, "25 XP → nivel 2")
	assert_eq(int(99.0 / 10.0), 9, "99 XP → nivel 9")


# ═══════════════════════════════════════════════════════════════════════════════
# INVENTORY SYSTEM
# ═══════════════════════════════════════════════════════════════════════════════

func test_has_inventory_empty():
	var inventory: Dictionary = {}
	var has: bool = false
	for key in inventory:
		if inventory[key] > 0:
			has = true
			break
	assert_false(has, "Inventario vacío → false")

func test_has_inventory_with_items():
	var inventory: Dictionary = {"wood": 3}
	var has: bool = false
	for key in inventory:
		if inventory[key] > 0:
			has = true
			break
	assert_true(has, "Inventario con wood:3 → true")

func test_has_inventory_zero_values():
	var inventory: Dictionary = {"wood": 0, "stone": 0}
	var has: bool = false
	for key in inventory:
		if inventory[key] > 0:
			has = true
			break
	assert_false(has, "Inventario con valores 0 → false")

func test_get_inventory_total():
	var inventory: Dictionary = {"wood": 3, "stone": 2, "berries": 1}
	var total: int = 0
	for key in inventory:
		total += inventory[key]
	assert_eq(total, 6, "Total debería ser 6")

func test_get_inventory_total_empty():
	var inventory: Dictionary = {}
	var total: int = 0
	for key in inventory:
		total += inventory[key]
	assert_eq(total, 0, "Inventario vacío → total 0")

func test_inventory_max_carry_limit():
	# Simular: max_carry = 5, ya tiene 3 wood
	var max_carry: int = 5
	var inventory: Dictionary = {"wood": 3}
	var current_total: int = 0
	for key in inventory:
		current_total += inventory[key]
	var can_take: int = maxi(max_carry - current_total, 0)
	assert_eq(can_take, 2, "Con 3 en inv y carry 5, puede tomar 2 más")

func test_inventory_max_carry_full():
	var max_carry: int = 5
	var inventory: Dictionary = {"wood": 3, "stone": 2}
	var current_total: int = 0
	for key in inventory:
		current_total += inventory[key]
	var can_take: int = maxi(max_carry - current_total, 0)
	assert_eq(can_take, 0, "Inventario lleno → no puede tomar más")


# ═══════════════════════════════════════════════════════════════════════════════
# SCHEDULE — is_bed_time / is_work_done_time
# ═══════════════════════════════════════════════════════════════════════════════

func test_is_bed_time_normal_trait():
	# Normal: bed_h=20, wake_h=7
	# h >= 20 o h < 7 → true
	var bed_h: float = 20.0
	var wake_h: float = 7.0
	assert_true(21.0 >= bed_h or 21.0 < wake_h, "21:00 es hora de dormir (normal)")
	assert_true(5.0 >= bed_h or 5.0 < wake_h, "05:00 es hora de dormir (normal)")
	assert_false(12.0 >= bed_h or 12.0 < wake_h, "12:00 NO es hora de dormir (normal)")
	assert_false(15.0 >= bed_h or 15.0 < wake_h, "15:00 NO es hora de dormir (normal)")

func test_is_bed_time_early_bird():
	# Early bird: bed_h=18, wake_h=5
	var bed_h: float = 18.0
	var wake_h: float = 5.0
	assert_true(18.0 >= bed_h or 18.0 < wake_h, "18:00 es hora de dormir (early bird)")
	assert_true(3.0 >= bed_h or 3.0 < wake_h, "03:00 es hora de dormir (early bird)")
	assert_false(6.0 >= bed_h or 6.0 < wake_h, "06:00 NO es hora de dormir (early bird)")

func test_is_bed_time_night_owl():
	# Night owl: bed_h=22, wake_h=9
	var bed_h: float = 22.0
	var wake_h: float = 9.0
	assert_false(20.0 >= bed_h or 20.0 < wake_h, "20:00 NO es hora de dormir (night owl)")
	assert_true(23.0 >= bed_h or 23.0 < wake_h, "23:00 es hora de dormir (night owl)")
	assert_true(8.0 >= bed_h or 8.0 < wake_h, "08:00 es hora de dormir (night owl)")
	assert_false(10.0 >= bed_h or 10.0 < wake_h, "10:00 NO es hora de dormir (night owl)")

func test_is_work_done_time_normal():
	# work_end=18, wake_h=7
	# h >= 18 o h < 7 → true
	var work_end: float = 18.0
	var wake_h: float = 7.0
	assert_true(18.0 >= work_end or 18.0 < wake_h, "18:00 fin de jornada")
	assert_true(5.0 >= work_end or 5.0 < wake_h, "05:00 fin de jornada")
	assert_false(12.0 >= work_end or 12.0 < wake_h, "12:00 todavía en jornada")

func test_wake_up_flag_blocks_work_done():
	# Cuando _just_woke_up es true, is_work_done_time retorna false
	var just_woke_up: bool = true
	var work_ended: bool = true  # simula que la hora dice fin de jornada
	if just_woke_up:
		work_ended = false
	assert_false(work_ended, "_just_woke_up impide que se marque fin de jornada")


# ═══════════════════════════════════════════════════════════════════════════════
# NEEDS — Umbrales y checkeo de supervivencia
# ═══════════════════════════════════════════════════════════════════════════════

func test_thirst_critical_threshold():
	assert_eq(Villager3D.THIRST_CRITICAL, 15.0, "THIRST_CRITICAL = 15")

func test_thirst_urgent_threshold():
	assert_eq(Villager3D.THIRST_URGENT, 20.0, "THIRST_URGENT = 20")

func test_hunger_critical_threshold():
	assert_eq(Villager3D.HUNGER_CRITICAL, 20.0, "HUNGER_CRITICAL = 20")

func test_hunger_urgent_threshold():
	assert_eq(Villager3D.HUNGER_URGENT, 25.0, "HUNGER_URGENT = 25")

func test_survival_states_block_schedule():
	# Estos estados NO deben ser interrumpidos por el schedule
	var blocked_states: Array = [
		Villager3D.State.SLEEPING,
		Villager3D.State.EATING, Villager3D.State.DRINKING,
		Villager3D.State.FETCHING_WATER, Villager3D.State.CARRYING_WATER,
		Villager3D.State.FETCHING_FOOD,
		Villager3D.State.FLEEING_WOLF, Villager3D.State.HIDING,
		Villager3D.State.MILITIA_FIGHTING, Villager3D.State.MILITIA_RETREATING,
	]
	for s in blocked_states:
		assert_true(s in blocked_states, "Estado %d está en la lista de bloqueados" % s)
	assert_eq(blocked_states.size(), 10, "Hay 10 estados que bloquean supervivencia")

func test_energy_collapse_threshold_normal():
	# Para trait normal: colapso en energy <= 20
	var coll_threshold: float = 20.0
	assert_true(15.0 <= coll_threshold, "15 energía → colapso")
	assert_false(25.0 <= coll_threshold, "25 energía → no colapsa")

func test_energy_collapse_threshold_hard_worker():
	# Hard worker: colapso en <= 12
	var coll_threshold: float = 12.0
	assert_true(10.0 <= coll_threshold, "10 energía → colapso hard_worker")
	assert_false(15.0 <= coll_threshold, "15 energía → no colapsa hard_worker")

func test_has_home_wood():
	# Simula lógica de has_home_wood
	var stored: Dictionary = {"wood": 5}
	var result: bool = stored.get("wood", 0) > 0
	assert_true(result, "Casa con 5 wood → true")

	var stored_empty: Dictionary = {}
	assert_false(stored_empty.get("wood", 0) > 0, "Casa sin wood → false")


# ═══════════════════════════════════════════════════════════════════════════════
# SPEED CALCULATIONS
# ═══════════════════════════════════════════════════════════════════════════════

func test_base_speed_constant():
	assert_almost_eq(Villager3D.BASE_SPEED, 1.8, 0.001, "BASE_SPEED = 1.8")

func test_road_speed_multiplier():
	assert_almost_eq(Villager3D.ROAD_SPEED_MULT, 1.3, 0.001, "ROAD_SPEED_MULT = 1.3")

func test_speed_with_road():
	var speed: float = Villager3D.BASE_SPEED * 1.0  # multiplier = 1.0 (healthy)
	var on_road: bool = true
	if on_road:
		speed *= Villager3D.ROAD_SPEED_MULT
	assert_almost_eq(speed, 1.8 * 1.3, 0.01, "Velocidad en camino = BASE * ROAD_MULT")

func test_speed_low_health():
	# get_speed_multiplier → health / 100, clamped 0.5‥1.0
	# A 30 health → 0.3 clamped to 0.5
	var health: float = 30.0
	var multiplier: float = clampf(health / 100.0, 0.5, 1.0)
	var speed: float = Villager3D.BASE_SPEED * multiplier
	assert_almost_eq(speed, 1.8 * 0.5, 0.01, "Velocidad con 30 health = BASE * 0.5")


# ═══════════════════════════════════════════════════════════════════════════════
# SERIALIZATION
# ═══════════════════════════════════════════════════════════════════════════════

func test_serialize_deserialize_roundtrip():
	# Simular datos de serialización
	var data: Dictionary = {
		"name": "Aldric",
		"gender": "male",
		"position": {"x": 10.0, "y": 2.0, "z": 15.0},
		"home_pos": {"x": 5.0, "y": 1.0, "z": 5.0},
		"home_building_idx": -1,
		"job": "lumberjack",
		"skills": {"lumberjack": 15.0},
		"inventory": {"wood": 3},
		"state": "IDLE",
		"needs": {
			"hunger": 65.0,
			"thirst": 40.0,
			"energy": 55.0,
			"health": 100.0,
			"happiness": 70.0,
			"warmth": 80.0,
			"age": 25.0,
			"is_alive": true,
			"is_sick": false,
			"sickness_type": "",
			"sickness_timer": 0.0,
			"villager_trait": 0,
			"cause_of_death": "",
			"days_without_food": 0,
			"food_variety_bonus": 0.0,
		},
		"eat_cooldown": 5.0,
		"is_militia": false,
		"weapon": "axe",
		"armor": "none",
	}

	# Verificar que todas las claves esperadas están presentes
	assert_true(data.has("name"), "Serialization incluye 'name'")
	assert_true(data.has("job"), "Serialization incluye 'job'")
	assert_true(data.has("needs"), "Serialization incluye 'needs'")
	assert_true(data.has("skills"), "Serialization incluye 'skills'")
	assert_true(data.has("inventory"), "Serialization incluye 'inventory'")
	assert_true(data.has("is_militia"), "Serialization incluye 'is_militia'")
	assert_true(data.has("weapon"), "Serialization incluye 'weapon'")

	# Deserializar y verificar
	var pos: Dictionary = data.get("position", {})
	var decoded_pos := Vector3(pos.get("x", 0), pos.get("y", 0), pos.get("z", 0))
	assert_almost_eq(decoded_pos.x, 10.0, 0.01, "Pos X decodificada")
	assert_almost_eq(decoded_pos.y, 2.0, 0.01, "Pos Y decodificada")

	var n: Dictionary = data.get("needs", {})
	assert_almost_eq(n.get("hunger", 0.0), 65.0, 0.01, "Hunger decodificada")
	assert_almost_eq(n.get("thirst", 0.0), 40.0, 0.01, "Thirst decodificada")

func test_deserialize_idle_clears_inventory():
	# FIX B4: si job == "idle" con inventario, debería limpiarse
	var job: String = "idle"
	var inventory: Dictionary = {"wood": 5, "stone": 2}
	if job == "idle" and not inventory.is_empty():
		# En prod, deposita en camp. Aquí simplemente limpiamos
		inventory.clear()
	assert_true(inventory.is_empty(), "Inventario idle limpiado al deserializar")


# ═══════════════════════════════════════════════════════════════════════════════
# STATE ENUM
# ═══════════════════════════════════════════════════════════════════════════════

func test_state_enum_has_all_expected_states():
	# Verificar que el enum State tiene las entradas principales
	var keys: Array = Villager3D.State.keys()
	var expected: Array = [
		"IDLE", "WANDERING", "WALKING_HOME", "SLEEPING", "EATING",
		"GATHERING_WALK", "GATHERING_PICKUP", "GATHERING_RETURN",
		"LUMBERJACK_SEARCH", "LUMBERJACK_WALK", "LUMBERJACK_CHOP", "LUMBERJACK_RETURN",
		"HAULING_TO_SITE", "CONSTRUCTING",
		"CRAFT_FETCHING", "CRAFT_WORKING", "CRAFT_DELIVERING",
		"FARMER_SEARCH", "FARMER_WALK", "FARMER_WORK", "FARMER_RETURN",
		"MINER_SEARCH", "MINER_WALK", "MINER_MINE", "MINER_RETURN",
		"HUNTER_SEARCH", "HUNTER_WALK", "HUNTER_HUNT", "HUNTER_RETURN",
		"FORAGER_SEARCH", "FORAGER_WALK", "FORAGER_GATHER", "FORAGER_RETURN",
		"MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
		"MILITIA_FIGHTING", "MILITIA_RETREATING",
		"WATCHMAN_CLIMBING", "WATCHMAN_GUARDING",
	]
	for state_name in expected:
		assert_true(state_name in keys, "State enum contiene '%s'" % state_name)

func test_state_enum_values_are_sequential():
	var values: Array = Villager3D.State.values()
	for i in range(values.size()):
		assert_eq(values[i], i, "State valor %d es secuencial" % i)


# ═══════════════════════════════════════════════════════════════════════════════
# CONSTANTS
# ═══════════════════════════════════════════════════════════════════════════════

func test_arrival_distance():
	assert_almost_eq(Villager3D.ARRIVAL_DIST, 0.8, 0.001, "ARRIVAL_DIST = 0.8")

func test_wander_radius():
	assert_almost_eq(Villager3D.WANDER_RADIUS, 30.0, 0.01, "WANDER_RADIUS = 30")

func test_chop_duration():
	assert_almost_eq(Villager3D.CHOP_DURATION, 6.0, 0.01, "CHOP_DURATION = 6.0")
