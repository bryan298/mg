extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_decision.gd — Tests de lógica de decisión
##  VillagerDecision helpers, prioridades
## ═══════════════════════════════════════════════════════════


# ═══ DECISION SCRIPTS EXIST ═══

func test_decision_helper_exists() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_not_null(script, "VillagerDecision.gd debe existir")


func test_food_helper_exists() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerFood.gd")
	assert_not_null(script, "VillagerFood.gd debe existir")


func test_movement_helper_exists() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	assert_not_null(script, "VillagerMovement.gd debe existir")


func test_combat_helper_exists() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerCombat.gd")
	assert_not_null(script, "VillagerCombat.gd debe existir")


func test_work_helper_exists() -> void:
	var script = load("res://scripts/entities/villagers/helpers/VillagerWork.gd")
	assert_not_null(script, "VillagerWork.gd debe existir")


# ═══ ALL HELPER SCRIPTS COMPILE ═══

func test_all_helpers_load_without_error() -> void:
	var helpers: Array = [
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd",
		"res://scripts/entities/villagers/helpers/VillagerFood.gd",
		"res://scripts/entities/villagers/helpers/VillagerMovement.gd",
		"res://scripts/entities/villagers/helpers/VillagerCombat.gd",
		"res://scripts/entities/villagers/helpers/VillagerWork.gd",
	]
	for path in helpers:
		var script = load(path)
		assert_not_null(script, "Helper '%s' debe cargar sin error" % path)


# ═══ PRIORITY ORDERING — Regression for craft workers not working ═══

func test_work_priority_before_home_stocking() -> void:
	"""Trabajo asignado debe evaluarse ANTES que abastecer casa.
	Bug: carboneros/aserradores nunca trabajaban porque P4 (abastecer casa)
	se evaluaba antes de P4.5 (trabajo), y la casa siempre necesitaba algo."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_true(script_text.length() > 0, "VillagerDecision.gd debe ser legible")
	
	# JobRegistry.create_work_state debe aparecer ANTES de FetchHomeScript.new
	var work_pos: int = script_text.find("JobRegistry.create_work_state")
	var home_pos: int = script_text.find("_FetchHomeScript.new")
	
	assert_true(work_pos > 0, "Debe existir JobRegistry.create_work_state en VillagerDecision")
	assert_true(home_pos > 0, "Debe existir _FetchHomeScript.new en VillagerDecision")
	assert_true(work_pos < home_pos,
		"Trabajo asignado (create_work_state) debe evaluarse ANTES de abastecer casa (FetchHomeScript)")


# ═══ HOME STOCKING SOURCE VALIDATION ═══

func test_home_stocking_wood_source() -> void:
	"""Al abastecer leña en casa, VillagerDecision debe buscar un storehouse o camp.
	El aldeano camina a un edificio fuente, NO recoge pilas del suelo."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Para leña: busca primero storehouse, luego camp como fallback
	var wood_section: int = script_text.find("# 3. Leña")
	assert_true(wood_section > 0, "Debe existir sección '# 3. Leña' en VillagerDecision")
	var after_wood: String = script_text.substr(wood_section, 400)
	assert_true(after_wood.contains("storehouse"),
		"Abastecimiento de leña debe buscar storehouse")


func test_home_stocking_food_source() -> void:
	"""Al abastecer comida en casa, VillagerDecision busca granary o camp."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Buscar que en algún lugar se busca granary para comida
	assert_true(script_text.contains("granary"),
		"VillagerDecision debe buscar granary para abastecimiento de comida")


func test_sleep_priority_before_work() -> void:
	"""P0 (dormir) debe evaluarse ANTES que P4 (trabajo)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var sleep_pos: int = script_text.find("PRIORIDAD 0")
	var work_pos: int = script_text.find("PRIORIDAD 4")
	assert_true(sleep_pos > 0 and work_pos > 0, "Deben existir prioridades 0 y 4")
	assert_true(sleep_pos < work_pos, "Dormir (P0) debe ir ANTES que trabajo (P4)")


func test_construction_priority_after_home_stocking() -> void:
	"""Abastecer casa debe evaluarse ANTES de construcción."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# FetchHomeScript.new debe aparecer ANTES de ConstructionState.new
	var home_pos: int = script_text.find("_FetchHomeScript.new")
	var build_pos: int = script_text.find("ConstructionState.new")
	assert_true(home_pos > 0 and build_pos > 0,
		"Deben existir FetchHomeScript y ConstructionState")
	assert_true(home_pos < build_pos,
		"Abastecer casa debe evaluarse ANTES que construcción")


# ═══ STATE ENUM COVERAGE ═══

func test_all_states_have_hud_names() -> void:
	"""Cada valor del enum State debe tener nombre en el HUD."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/ui/helpers/HUDPanelHelper.gd")
	var state_count: int = Villager3D.State.size()
	for i in range(state_count):
		var key_str: String = "%d:" % i
		# Buscar "N:" donde N es el valor del estado
		assert_true(script_text.contains(key_str),
			"Estado %d (%s) debe tener nombre en el HUD" % [i, Villager3D.State.keys()[i]])


func test_production_state_scripts_compile() -> void:
	"""SawyerState, SmelterState, CharcoalBurnerState deben cargar sin error."""
	var craft_states: Array = [
		"CharcoalBurnerState", "SawyerState", "SmelterState"
	]
	for state_name in craft_states:
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var script = load(path)
		assert_not_null(script, "Estado '%s' debe existir y compilar" % state_name)


func test_smelter_find_storage_only_storehouse() -> void:
	"""SmelterState debe buscar recursos SOLO en storehouse."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(script_text.contains('b.type != "storehouse": continue'),
		"Smelter debe filtrar SOLO por storehouse")
	assert_false(script_text.contains('b.type != "storehouse" and b.type != "camp"'),
		"Smelter NO debe buscar en camp")


# ═══ FETCHING HOME — SOURCE STRICTNESS ═══

func test_fetching_home_food_only_from_granary_or_camp() -> void:
	"""FetchingHomeState toma comida SOLO de granary o camp."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/FetchingHomeState.gd")
	assert_true(script_text.contains('"camp", "granary"') or
		script_text.contains('"granary", "camp"'),
		"FetchingHomeState debe buscar comida en camp y granary")


func test_fetching_home_water_from_well() -> void:
	"""FetchingHomeState: Agua viene del pozo (fuente infinita)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/FetchingHomeState.gd")
	assert_true(script_text.contains("fuente infinita"),
		"FetchingHome debe tratar agua como fuente infinita del pozo")


# ═══ WATCHMAN PRIORITY — Regression for vigía leaving tower ═══

func test_watchman_blocked_from_home_stocking() -> void:
	"""Bug: vigía dejaba la torre para abastecer su casa durante ataque.
	El vigía SOLO puede: dormir, comer, beber, vigilar. NADA MÁS.
	Fix: P1.5 tiene un else-return que bloquea caer a P4.5."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Verificar que hay un return explícito para bloquear vigías
	assert_true(script_text.contains("NUNCA abastece casa"),
		"P1.5 debe documentar que vigía NUNCA abastece casa")
	# El segundo return (else branch) debe existir después del WatchmanState return
	var watchman_idx: int = script_text.find("WatchmanState.new")
	var after_watchman: String = script_text.substr(watchman_idx, 200)
	assert_true(after_watchman.contains("NO caer"),
		"Debe haber un guard que bloquee al vigía de caer a prioridades inferiores")


func test_watchman_excluded_from_p45() -> void:
	"""P4.5 (abastecer casa) debe excluir vigías explícitamente."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Buscar que 'watchman' aparece en el contexto de abastecer casa
	# (debe haber un check de watchman antes del primer _FetchHomeScript.new)
	var watch_check: int = script_text.find('job == "watchman": pass')
	var fetch_home: int = script_text.find("_FetchHomeScript.new")
	assert_true(watch_check > 0, "Debe haber un check de watchman-pass para P4.5")
	assert_true(fetch_home > 0, "Debe existir _FetchHomeScript.new")
	assert_true(watch_check < fetch_home,
		"El check de watchman debe estar ANTES de FetchHomeScript")


func test_watchman_priority_order() -> void:
	"""P1.5 (vigía) debe evaluarse ANTES de P4.5 (abastecer casa)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var watch_pos: int = script_text.find("PRIORIDAD 1.5")
	var home_pos: int = script_text.find("PRIORIDAD 4.5")
	assert_true(watch_pos > 0 and home_pos > 0,
		"Deben existir prioridades 1.5 y 4.5")
	assert_true(watch_pos < home_pos,
		"Vigía (P1.5) debe evaluarse ANTES de abastecer casa (P4.5)")
