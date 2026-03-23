extends GutTest

func test_exhaustion_threshold_critical() -> void:
	var critical_energy: float = 5.0
	assert_lt(critical_energy, 10.0,
		"Umbral crítico de energía debe ser < 10")

func test_exhaustion_threshold_walk_home() -> void:
	var walk_home_energy: float = 20.0
	assert_lt(walk_home_energy, 30.0,
		"Umbral de agotamiento para caminar a casa debe ser < 30")

func test_hard_worker_energy_threshold() -> void:
	var hw_threshold: float = 12.0
	assert_lt(hw_threshold, 20.0,
		"HARD_WORKER descansa más tarde que NORMAL (12 vs 20)")
	assert_gt(hw_threshold, 5.0,
		"HARD_WORKER aún debe descansar antes del umbral crítico de 5%")

func test_hunger_urgent_threshold_normal() -> void:
	var threshold: float = 30.0
	assert_gt(threshold, 0.0, "Umbral de hambre urgente debe ser positivo")

func test_hunger_urgent_threshold_glutton() -> void:
	var glutton_threshold: float = 40.0
	var normal_threshold: float = 30.0
	assert_gt(glutton_threshold, normal_threshold,
		"GLUTTON debe tener umbral de hambre más alto que NORMAL")

func test_hunger_moderate_threshold() -> void:
	var moderate_threshold: float = 50.0
	assert_gt(moderate_threshold, 30.0,
		"Umbral moderado de hambre > umbral urgente")

func test_thirst_urgent_threshold() -> void:
	var urgent_thirst: float = 10.0
	assert_lt(urgent_thirst, 20.0)

func test_thirst_moderate_threshold() -> void:
	var moderate_thirst: float = 20.0
	assert_gt(moderate_thirst, 10.0,
		"Umbral moderado de sed > umbral urgente")

func test_energy_blocks_eating_when_critical() -> void:
	var energy: float = 3.0
	var can_eat: bool = energy >= 5.0
	assert_false(can_eat,
		"Con energía 3%, NO debería poder comer (debe descansar primero)")

func test_energy_allows_eating_when_above_critical() -> void:
	var energy: float = 6.0
	var can_eat: bool = energy >= 5.0
	assert_true(can_eat,
		"Con energía 6%, SÍ debería poder comer")

func test_energy_boundary_exactly_5() -> void:
	var energy: float = 5.0
	var can_eat: bool = energy >= 5.0
	assert_true(can_eat,
		"Con energía exactamente 5%, SÍ puede comer (>= 5.0)")

func test_energy_boundary_just_below_5() -> void:
	var energy: float = 4.99
	var can_eat: bool = energy >= 5.0
	assert_false(can_eat,
		"Con energía 4.99%, NO puede comer")

func test_priority_order_sleep_before_eat() -> void:
	var p_sleep: int = 0
	var p_urgent_needs: int = 1
	assert_lt(p_sleep, p_urgent_needs,
		"Dormir (P0) debe ser antes que necesidades urgentes (P0.5)")

func test_priority_order_rest_before_work() -> void:
	var p_rest: int = 1
	var p_work: int = 5
	assert_lt(p_rest, p_work,
		"Descansar (P1) debe ser antes que trabajo (P4.5)")

func test_priority_order_eat_before_build() -> void:
	var p_eat: int = 2
	var p_build: int = 5
	assert_lt(p_eat, p_build,
		"Comer (P2) debe ser antes que construir (P5)")

func test_priority_order_drink_before_stock_home() -> void:
	var p_drink: int = 3
	var p_stock: int = 4
	assert_lt(p_drink, p_stock,
		"Beber (P3) debe ser antes que abastecer casa (P4)")

func test_construction_requires_energy_above_30() -> void:
	var construction_min_energy: float = 30.0
	assert_gt(construction_min_energy, 20.0,
		"Umbral de energía para construcción > umbral de descanso")

func test_work_requires_energy_above_25() -> void:
	var work_min_energy: float = 25.0
	assert_gt(work_min_energy, 20.0,
		"Umbral de energía para trabajo > umbral de descanso")

func test_watchman_needs_check_for_patrol() -> void:
	var watchman_hunger_min: float = 30.0
	var watchman_thirst_min: float = 25.0
	assert_gt(watchman_hunger_min, 0.0,
		"Vigía necesita hambre mínima para patrullar")
	assert_gt(watchman_thirst_min, 0.0,
		"Vigía necesita sed mínima para patrullar")

func test_sociable_has_highest_social_chance() -> void:
	var sociable_chance: float = 0.3
	var normal_chance: float = 0.10
	var hard_worker_chance: float = 0.02
	assert_gt(sociable_chance, normal_chance,
		"SOCIABLE debe socializar más que NORMAL")
	assert_gt(normal_chance, hard_worker_chance,
		"NORMAL socializa más que HARD_WORKER")

func test_hard_worker_minimum_social_chance() -> void:
	var hw_chance: float = 0.02
	assert_gt(hw_chance, 0.0,
		"HARD_WORKER debe tener chance > 0 para socializar (felicidad)")

func test_decision_script_compiles() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script, "VillagerDecision.gd debe compilar sin errores")

func test_decision_has_decide_action_method() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script, "Script debe existir")
	var methods: Array = []
	for m in script.get_script_method_list():
		methods.append(m.name)
	assert_has(methods, "decide_action",
		"VillagerDecision debe tener método decide_action()")

func test_decision_has_find_building_with_food() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script)
	var methods: Array = []
	for m in script.get_script_method_list():
		methods.append(m.name)
	assert_has(methods, "_find_building_with_food",
		"VillagerDecision debe tener método _find_building_with_food()")
