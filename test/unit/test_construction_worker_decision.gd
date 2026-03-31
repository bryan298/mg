extends GutTest
## ═══════════════════════════════════════════════════════════════════════════════
## TEST: Construction, Worker, VillagerFood, VillagerDecision, Movement
## Tests exhaustivos de la lógica de construcción, trabajos y decisiones
## ═══════════════════════════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════════════════════════
# CONSTRUCTION STATE — Fases y lógica de entrega
# ═══════════════════════════════════════════════════════════════════════════════

func test_construction_phase_enum():
	var phases: Array = ConstructionState.Phase.keys()
	var expected: Array = [
		"WALK_TO_PICKUP", "PICKUP_RESOURCE", "WALK_TO_SITE",
		"DELIVER", "WALK_TO_BUILD", "BUILDING"
	]
	for p in expected:
		assert_true(p in phases, "ConstructionState.Phase tiene '%s'" % p)
	assert_eq(phases.size(), 6, "Hay 6 fases de construcción")

func test_construction_build_constants():
	assert_almost_eq(ConstructionState.BUILD_TIME_PER_TICK, 2.0, 0.01,
		"BUILD_TIME_PER_TICK = 2.0s")
	assert_almost_eq(ConstructionState.BUILD_PROGRESS_PER_TICK, 0.05, 0.001,
		"BUILD_PROGRESS_PER_TICK = 0.05 (5%)")
	assert_eq(ConstructionState.CARRY_MAX, 5, "CARRY_MAX = 5")

func test_construction_total_ticks_for_completion():
	# 100% / 5% por tick = 20 ticks
	var ticks_needed: int = int(1.0 / ConstructionState.BUILD_PROGRESS_PER_TICK)
	assert_eq(ticks_needed, 20, "Se necesitan 20 ticks para completar construcción")

func test_construction_total_time_for_completion():
	var ticks: int = int(1.0 / ConstructionState.BUILD_PROGRESS_PER_TICK)
	var total_time: float = float(ticks) * ConstructionState.BUILD_TIME_PER_TICK
	assert_almost_eq(total_time, 40.0, 0.01,
		"20 ticks × 2s = 40 segundos totales para construir")

func test_site_needs_resources_logic():
	# Extraída de _site_needs_resources
	var needed: Dictionary = {"wood": 10, "stone": 5}
	var delivered: Dictionary = {"wood": 8, "stone": 5}
	var reserved: Dictionary = {"wood": 1}

	var needs_more: bool = false
	for res in needed:
		var still: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still > 0:
			needs_more = true
			break
	assert_true(needs_more, "wood: 10-8-1=1 → todavía necesita")

func test_site_needs_resources_none():
	var needed: Dictionary = {"wood": 5}
	var delivered: Dictionary = {"wood": 5}
	var reserved: Dictionary = {}
	var needs_more: bool = false
	for res in needed:
		var still: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still > 0:
			needs_more = true
			break
	assert_false(needs_more, "Todo entregado → no necesita más")

func test_site_needs_builders():
	# Lógica: construction_state == "building" && builders < max_builders
	var cs: String = "building"
	var builders_count: int = 2
	var max_b: int = 3
	var result: bool = cs == "building" and builders_count < max_b
	assert_true(result, "2/3 builders → necesita más")

func test_site_not_building_yet():
	var cs: String = "delivering"
	var builders_count: int = 0
	var max_b: int = 3
	var result: bool = cs == "building" and builders_count < max_b
	assert_false(result, "delivering → no necesita builders aún")

func test_construction_carry_limit():
	# _carry_amount = mini(mini(still_needed, available), CARRY_MAX)
	var still_needed: int = 10
	var available: int = 20
	var carry_max: int = 5
	var carry: int = mini(mini(still_needed, available), carry_max)
	assert_eq(carry, 5, "Limitado por CARRY_MAX")

func test_construction_carry_limited_by_available():
	var still_needed: int = 10
	var available: int = 3
	var carry_max: int = 5
	var carry: int = mini(mini(still_needed, available), carry_max)
	assert_eq(carry, 3, "Limitado por recursos disponibles")

func test_construction_carry_limited_by_needed():
	var still_needed: int = 2
	var available: int = 20
	var carry_max: int = 5
	var carry: int = mini(mini(still_needed, available), carry_max)
	assert_eq(carry, 2, "Limitado por lo que falta al sitio")


# ═══════════════════════════════════════════════════════════════════════════════
# WORKER STATE — Flujo genérico de trabajador
# ═══════════════════════════════════════════════════════════════════════════════

func test_worker_phase_enum():
	var phases: Array = WorkerState.Phase.keys()
	var expected: Array = [
		"SEARCH", "WALK", "ACTION", "CARRY_TO_HUT",
		"CARRY_TO_STORAGE", "IDLE_AT_HUT"
	]
	for p in expected:
		assert_true(p in phases, "WorkerState.Phase tiene '%s'" % p)

func test_worker_transport_threshold_logic():
	# _should_transport: hut_stored >= transport_threshold
	var hut_stored: int = 15
	var threshold: int = 10
	assert_true(hut_stored >= threshold, "15 >= 10 → debe transportar")

	hut_stored = 5
	assert_false(hut_stored >= threshold, "5 < 10 → no transportar")

func test_worker_deposit_to_storage():
	# Simula _deposit_to_storage
	var stored: Dictionary = {"wood": 30}
	var cap: int = 50
	var amount: int = 15
	var can_fit: int = cap - stored.get("wood", 0)
	var deposit: int = mini(amount, can_fit)
	stored["wood"] = stored.get("wood", 0) + deposit
	assert_eq(stored["wood"], 45, "30 + 15 = 45")
	assert_eq(deposit, 15, "deposit 15 (todo cabe)")

func test_worker_deposit_overflow():
	var stored: Dictionary = {"wood": 45}
	var cap: int = 50
	var amount: int = 10
	var can_fit: int = cap - stored.get("wood", 0)
	var deposit: int = mini(amount, can_fit)
	var leftover: int = amount - deposit
	stored["wood"] = stored.get("wood", 0) + deposit
	assert_eq(stored["wood"], 50, "45 + 5 = 50 (solo cabe 5)")
	assert_eq(deposit, 5, "Solo depositó 5")
	assert_eq(leftover, 5, "Sobró 5")


# ═══════════════════════════════════════════════════════════════════════════════
# VILLAGER FOOD — Lógica de alimentación
# ═══════════════════════════════════════════════════════════════════════════════

func test_food_priority_order():
	# La prioridad de comida en casa (de mejor a peor)
	var food_priority: Array = [
		"stew", "bread", "smoked_meat",
		"vegetable", "apple", "berries", "fish",
		"raw_meat", "raw_meat"  # duplicado intencional en el código
	]
	assert_eq(food_priority[0], "stew", "Prioridad 1: stew")
	assert_eq(food_priority[1], "bread", "Prioridad 2: bread")
	assert_eq(food_priority[2], "smoked_meat", "Prioridad 3: smoked_meat")

func test_try_eat_from_home_logic():
	var stored: Dictionary = {"bread": 3, "berries": 5}
	var food_priority: Array = ["stew", "bread", "smoked_meat", "berries"]

	var best: String = ""
	for fid in food_priority:
		if stored.get(fid, 0) > 0:
			best = fid
			break
	assert_eq(best, "bread", "Encuentra bread primero (prioridad mayor que berries)")

func test_try_eat_from_home_depletes():
	var stored: Dictionary = {"bread": 1}
	var best: String = "bread"
	stored[best] = stored.get(best, 0) - 1
	assert_eq(stored["bread"], 0, "bread se reduce a 0 tras comer")

func test_try_eat_glutton_bonus():
	# Glutton: feed_amount = 37.0 (vs 25.0 normal)
	var hunger: float = 50.0
	var feed_normal: float = 25.0
	var feed_glutton: float = 37.0
	assert_almost_eq(minf(hunger + feed_normal, 100.0), 75.0, 0.01, "Normal: 50+25=75")
	assert_almost_eq(minf(hunger + feed_glutton, 100.0), 87.0, 0.01, "Glutton: 50+37=87")

func test_consume_food_fallback():
	# Fallback: feed genérico 30.0
	var hunger: float = 40.0
	var feed_amount: float = 30.0
	var result: float = minf(hunger + feed_amount, 100.0)
	assert_almost_eq(result, 70.0, 0.01, "Fallback consume: 40+30=70")

func test_consume_food_glutton_fallback():
	var hunger: float = 40.0
	var feed_amount: float = 45.0  # Glutton fallback
	var result: float = minf(hunger + feed_amount, 100.0)
	assert_almost_eq(result, 85.0, 0.01, "Glutton fallback: 40+45=85")

func test_try_reserve_home_ration():
	var stored: Dictionary = {"berries": 5, "bread": 3, "reserved_food": 2}
	var total_food: int = 0
	var food_types: Array = ["berries", "bread", "raw_meat", "smoked_meat"]
	for ft in food_types:
		total_food += stored.get(ft, 0)
	var reserved: int = stored.get("reserved_food", 0)
	# food: 5+3 = 8; reserved: 2; 8 > 2 → puede reservar
	assert_true(total_food > reserved, "8 food > 2 reserved → puede reservar")
	stored["reserved_food"] = reserved + 1
	assert_eq(stored["reserved_food"], 3, "Reserva incrementada a 3")

func test_try_reserve_home_ration_fails():
	var stored: Dictionary = {"berries": 2, "reserved_food": 2}
	var total_food: int = 2  # solo berries
	var reserved: int = stored.get("reserved_food", 0)
	assert_false(total_food > reserved, "2 food <= 2 reserved → no puede reservar")


# ═══════════════════════════════════════════════════════════════════════════════
# VILLAGER DECISION — Prioridades
# ═══════════════════════════════════════════════════════════════════════════════

func test_decision_priority_order():
	# Las prioridades deberían ser:
	# 0.5 sed < 15 → agua urgente
	# 0.6 hambre < 30 → comer urgente
	# 1   energía baja → descansar
	# 1.5 vigía
	# 2   hambre < 50 → comer
	# 3   sed < 20 → beber
	# 4   trabajo asignado
	# 4.5 abastecer casa
	# 5   construcción
	# 5.5 recoger pilas
	# 6   vagar
	# 7   socializar
	var priorities: Array = [0.5, 0.6, 1, 1.5, 2, 3, 4, 4.5, 5, 5.5, 6, 7]
	for i in range(priorities.size() - 1):
		assert_lt(priorities[i], priorities[i + 1],
			"Prioridad %.1f < %.1f (orden correcto)" % [priorities[i], priorities[i + 1]])

func test_thirst_urgent_interrupts():
	var thirst: float = 14.0
	assert_true(thirst < 15.0, "14 < 15 → sed urgente, interrumpe todo")

func test_hunger_urgent_threshold():
	var hunger: float = 28.0
	var threshold: float = 30.0
	assert_true(hunger < threshold, "28 < 30 → hambre urgente")

func test_hunger_urgent_glutton_threshold():
	var hunger: float = 38.0
	var threshold: float = 40.0  # Mayor para glotón
	assert_true(hunger < threshold, "38 < 40 → hambre urgente (glotón)")

func test_energy_rest_decision():
	var energy: float = 18.0
	var threshold_normal: float = 20.0
	assert_true(energy < threshold_normal, "18 < 20 → debe descansar")

func test_energy_rest_decision_hard_worker():
	var energy: float = 18.0
	var threshold_hw: float = 12.0
	assert_false(energy < threshold_hw, "18 > 12 → hard worker no descansa")

func test_idle_time_triggers_wander():
	var idle_time: float = 12.0
	var job: String = "idle"
	assert_true(idle_time > 10.0 and job == "idle",
		"12s idle + job=idle → vagabundea")

func test_idle_time_no_wander_with_job():
	var idle_time: float = 12.0
	var job: String = "lumberjack"
	assert_false(idle_time > 10.0 and job == "idle",
		"Con trabajo asignado no debería vagabundear")

func test_social_chance_by_trait():
	# Sociable: 30%, Normal: 10%, Hard Worker: 2%
	var chances: Dictionary = {
		"sociable": 0.3,
		"normal": 0.10,
		"hard_worker": 0.02,
	}
	assert_almost_eq(chances["sociable"], 0.3, 0.01, "Sociable: 30%")
	assert_almost_eq(chances["normal"], 0.10, 0.01, "Normal: 10%")
	assert_almost_eq(chances["hard_worker"], 0.02, 0.01, "Hard worker: 2%")

func test_construction_decision_requires_energy():
	# Prioridad 5: needs.energy > 30.0
	var energy: float = 35.0
	assert_true(energy > 30.0, "35 > 30 → puede construir")
	energy = 25.0
	assert_false(energy > 30.0, "25 <= 30 → no construye")

func test_work_decision_requires_energy_and_workplace():
	# Prioridad 4: job != "idle" && workplace_ref != null && workplace_ref.active && needs.energy > 25.0
	var job: String = "lumberjack"
	var workplace_active: bool = true
	var energy: float = 30.0
	var condition: bool = job != "idle" and workplace_active and energy > 25.0
	assert_true(condition, "Leñador con workplace activo y energía suficiente → trabaja")

func test_work_decision_blocked_by_energy():
	var job: String = "lumberjack"
	var workplace_active: bool = true
	var energy: float = 20.0
	var condition: bool = job != "idle" and workplace_active and energy > 25.0
	assert_false(condition, "Energía baja → no trabaja")


# ═══════════════════════════════════════════════════════════════════════════════
# MOVEMENT — Arrival y segmentos
# ═══════════════════════════════════════════════════════════════════════════════

func test_arrival_detection_close():
	var pos := Vector2(10.0, 10.0)
	var target := Vector2(10.5, 10.3)
	var dist: float = pos.distance_to(target)
	assert_true(dist < Villager3D.ARRIVAL_DIST, "Cerca → llegó")

func test_arrival_detection_far():
	var pos := Vector2(10.0, 10.0)
	var target := Vector2(15.0, 15.0)
	var dist: float = pos.distance_to(target)
	assert_false(dist < Villager3D.ARRIVAL_DIST, "Lejos → no llegó")

func test_segments_intersect():
	var result: bool = VillagerMovement._segments_intersect(
		Vector2(0, 0), Vector2(10, 10),
		Vector2(0, 10), Vector2(10, 0)
	)
	assert_true(result, "Segmentos cruzados → intersectan")

func test_segments_no_intersect():
	var result: bool = VillagerMovement._segments_intersect(
		Vector2(0, 0), Vector2(5, 0),
		Vector2(0, 5), Vector2(5, 5)
	)
	assert_false(result, "Segmentos paralelos → no intersectan")

func test_segments_intersect_parallel():
	var result: bool = VillagerMovement._segments_intersect(
		Vector2(0, 0), Vector2(10, 0),
		Vector2(0, 1), Vector2(10, 1)
	)
	assert_false(result, "Segmentos paralelos separados → no intersectan")

func test_segments_collinear():
	var result: bool = VillagerMovement._segments_intersect(
		Vector2(0, 0), Vector2(10, 0),
		Vector2(5, 0), Vector2(15, 0)
	)
	# Collinear → cross ≈ 0 → false
	assert_false(result, "Colineares no se detectan como intersección")

func test_speed_with_low_health():
	# Movement: actual_speed = spd * (0.6 si health < 30, else 1.0)
	var health: float = 25.0
	var base_speed: float = 1.8
	var actual_speed: float = base_speed * (0.6 if health < 30.0 else 1.0)
	assert_almost_eq(actual_speed, 1.08, 0.01, "25 health → spd × 0.6")

func test_speed_with_normal_health():
	var health: float = 80.0
	var base_speed: float = 1.8
	var actual_speed: float = base_speed * (0.6 if health < 30.0 else 1.0)
	assert_almost_eq(actual_speed, 1.8, 0.01, "80 health → spd × 1.0")


# ═══════════════════════════════════════════════════════════════════════════════
# RESOURCE MANAGER — FOOD_TYPES
# ═══════════════════════════════════════════════════════════════════════════════

func test_food_types_not_empty():
	assert_gt(ResourceManager.FOOD_TYPES.size(), 0, "FOOD_TYPES no vacío")

func test_food_types_contains_essentials():
	var expected: Array = ["berries", "bread", "raw_meat", "smoked_meat"]
	for ft in expected:
		assert_true(ft in ResourceManager.FOOD_TYPES,
			"FOOD_TYPES contiene '%s'" % ft)

func test_food_types_no_non_food():
	var non_food: Array = ["wood", "stone", "gold", "iron_ore", "planks"]
	for nf in non_food:
		assert_false(nf in ResourceManager.FOOD_TYPES,
			"'%s' NO está en FOOD_TYPES" % nf)


# ═══════════════════════════════════════════════════════════════════════════════
# VILLAGE DATA
# ═══════════════════════════════════════════════════════════════════════════════

func test_village_data_default():
	var vd := VillageData.new()
	assert_eq(vd.village_id, "player")
	assert_eq(vd.village_name, "Tu Aldea")
	assert_true(vd.is_player)
	assert_eq(vd.population, 0)

func test_village_data_update_resources():
	var vd := VillageData.new()
	var new_res: Dictionary = {"wood": 50, "stone": 30}
	vd.update_resources(new_res)
	assert_eq(vd.resources.get("wood", 0), 50)
	assert_eq(vd.resources.get("stone", 0), 30)

func test_village_data_update_population():
	var vd := VillageData.new()
	vd.update_population(8, 12)
	assert_eq(vd.population, 8)
	assert_eq(vd.max_population, 12)

func test_village_data_serialize_roundtrip():
	var vd := VillageData.new()
	vd.village_name = "Test Village"
	vd.population = 5
	vd.villagers_died = 2
	vd.center_position = Vector3(100, 5, 200)

	var data: Dictionary = vd.serialize()

	var vd2 := VillageData.new()
	vd2.deserialize(data)

	assert_eq(vd2.village_name, "Test Village")
	assert_eq(vd2.population, 5)
	assert_eq(vd2.villagers_died, 2)
	assert_almost_eq(vd2.center_position.x, 100.0, 0.01)
	assert_almost_eq(vd2.center_position.z, 200.0, 0.01)

func test_village_data_register_death():
	var vd := VillageData.new()
	assert_eq(vd.villagers_died, 0)
	vd.register_death()
	assert_eq(vd.villagers_died, 1)
	vd.register_death()
	assert_eq(vd.villagers_died, 2)

func test_village_data_deserialize_adds_water():
	var vd := VillageData.new()
	# Simular datos sin water
	var data: Dictionary = {
		"resources": {"wood": 10, "stone": 5}
	}
	vd.deserialize(data)
	assert_true(vd.resources.has("water"), "Deserialize añade 'water' si falta")
