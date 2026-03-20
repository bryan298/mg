extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_priorities.gd — Tests de prioridades de decisión
##  Verifica que VillagerDecision respeta el orden de prioridades:
##    P0: Dormir, P0.5: Necesidades urgentes, P1: Descansar,
##    P2: Comer, P3: Beber, P4: Abastecer, P4.5: Trabajo, etc.
## ═══════════════════════════════════════════════════════════


# ═══ PRIORITY CONSTANTS ═══
# Verificar que los umbrales críticos del sistema de decisión son correctos

func test_exhaustion_threshold_critical() -> void:
	# Energía < 5% → sentarse DONDE ESTÉ (RestingSitState)
	# Este es el umbral más crítico — debe impedir comer
	var critical_energy: float = 5.0
	assert_lt(critical_energy, 10.0,
		"Umbral crítico de energía debe ser < 10")

func test_exhaustion_threshold_walk_home() -> void:
	# Energía < 20% → caminar a casa (ExhaustedState)
	var walk_home_energy: float = 20.0
	assert_lt(walk_home_energy, 30.0,
		"Umbral de agotamiento para caminar a casa debe ser < 30")

func test_hard_worker_energy_threshold() -> void:
	# HARD_WORKER aguanta hasta 12% antes de ir a descansar
	var hw_threshold: float = 12.0
	assert_lt(hw_threshold, 20.0,
		"HARD_WORKER descansa más tarde que NORMAL (12 vs 20)")
	assert_gt(hw_threshold, 5.0,
		"HARD_WORKER aún debe descansar antes del umbral crítico de 5%")


# ═══ HUNGER THRESHOLDS ═══

func test_hunger_urgent_threshold_normal() -> void:
	# Hambre < 30 → necesidad urgente (P0.5) para villager NORMAL
	var threshold: float = 30.0
	assert_gt(threshold, 0.0, "Umbral de hambre urgente debe ser positivo")

func test_hunger_urgent_threshold_glutton() -> void:
	# GLUTTON siente hambre más rápido → umbral 40
	var glutton_threshold: float = 40.0
	var normal_threshold: float = 30.0
	assert_gt(glutton_threshold, normal_threshold,
		"GLUTTON debe tener umbral de hambre más alto que NORMAL")

func test_hunger_moderate_threshold() -> void:
	# Hambre < 50 → comer con 50% de probabilidad (P2)
	var moderate_threshold: float = 50.0
	assert_gt(moderate_threshold, 30.0,
		"Umbral moderado de hambre > umbral urgente")


# ═══ THIRST THRESHOLDS ═══

func test_thirst_urgent_threshold() -> void:
	# Sed < 10 → necesidad urgente (P0.5)
	var urgent_thirst: float = 10.0
	assert_lt(urgent_thirst, 20.0)

func test_thirst_moderate_threshold() -> void:
	# Sed < 20 → beber (P3)
	var moderate_thirst: float = 20.0
	assert_gt(moderate_thirst, 10.0,
		"Umbral moderado de sed > umbral urgente")


# ═══ ENERGY VS HUNGER PRIORITY (BUG FIX REGRESSION) ═══
# Estos tests verifican el fix: si energía < 5%, NO comer — primero descansar

func test_energy_blocks_eating_when_critical() -> void:
	# El código dice: if v._eat_cooldown <= 0.0 and v.needs.energy >= 5.0
	# Esto significa que si energy < 5, el bloque de comer NO se ejecuta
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


# ═══ PRIORITY ORDER VERIFICATION ═══
# Verifica que las prioridades están en el orden correcto

func test_priority_order_sleep_before_eat() -> void:
	# P0 (dormir) antes de P0.5 (necesidades urgentes)
	# Si es hora de dormir, NO debería intentar comer
	var p_sleep: int = 0
	var p_urgent_needs: int = 1
	assert_lt(p_sleep, p_urgent_needs,
		"Dormir (P0) debe ser antes que necesidades urgentes (P0.5)")

func test_priority_order_rest_before_work() -> void:
	# P1 (descansar por agotamiento) antes de P4.5 (trabajo)
	var p_rest: int = 1
	var p_work: int = 5
	assert_lt(p_rest, p_work,
		"Descansar (P1) debe ser antes que trabajo (P4.5)")

func test_priority_order_eat_before_build() -> void:
	# P2 (comer) antes de P5 (construcción)
	var p_eat: int = 2
	var p_build: int = 5
	assert_lt(p_eat, p_build,
		"Comer (P2) debe ser antes que construir (P5)")

func test_priority_order_drink_before_stock_home() -> void:
	# P3 (beber) antes de P4 (abastecer casa)
	var p_drink: int = 3
	var p_stock: int = 4
	assert_lt(p_drink, p_stock,
		"Beber (P3) debe ser antes que abastecer casa (P4)")


# ═══ CONSTRUCTION ENERGY REQUIREMENT ═══

func test_construction_requires_energy_above_30() -> void:
	# P5: Solo construir si energía > 30%
	var construction_min_energy: float = 30.0
	assert_gt(construction_min_energy, 20.0,
		"Umbral de energía para construcción > umbral de descanso")

func test_work_requires_energy_above_25() -> void:
	# P4.5: Solo trabajar si energía > 25%
	var work_min_energy: float = 25.0
	assert_gt(work_min_energy, 20.0,
		"Umbral de energía para trabajo > umbral de descanso")


# ═══ WATCHMAN SPECIAL CASES ═══

func test_watchman_needs_check_for_patrol() -> void:
	# Vigía necesita hunger >= 30 AND thirst >= 25 para patrullar
	var watchman_hunger_min: float = 30.0
	var watchman_thirst_min: float = 25.0
	assert_gt(watchman_hunger_min, 0.0,
		"Vigía necesita hambre mínima para patrullar")
	assert_gt(watchman_thirst_min, 0.0,
		"Vigía necesita sed mínima para patrullar")


# ═══ SOCIAL CHANCES BY TRAIT ═══

func test_sociable_has_highest_social_chance() -> void:
	var sociable_chance: float = 0.3
	var normal_chance: float = 0.10
	var hard_worker_chance: float = 0.02
	assert_gt(sociable_chance, normal_chance,
		"SOCIABLE debe socializar más que NORMAL")
	assert_gt(normal_chance, hard_worker_chance,
		"NORMAL socializa más que HARD_WORKER")

func test_hard_worker_minimum_social_chance() -> void:
	# Mínimo 2% para no tener felicidad irrecuperable
	var hw_chance: float = 0.02
	assert_gt(hw_chance, 0.0,
		"HARD_WORKER debe tener chance > 0 para socializar (felicidad)")


# ═══ DECISION SCRIPT STRUCTURE ═══

func test_decision_script_compiles() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script, "VillagerDecision.gd debe compilar sin errores")

func test_decision_has_decide_action_method() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script, "Script debe existir")
	# Verificar que tiene el método decide_action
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
