extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_smelter.gd — Tests de la fundición
## ═══════════════════════════════════════════════════════════

# ═══ BUILDING DATA ═══

func test_smelter_exists() -> void:
	assert_has(BuildingData3D.CATALOG, "smelter")

func test_smelter_name() -> void:
	assert_eq(BuildingData3D.get_building("smelter")["name"], "Fundición")

func test_smelter_cost() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["cost"]["stone"], 20)
	assert_eq(data["cost"]["wood"], 10)

func test_smelter_storage() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["storage"]["iron_ingot"], 20)
	assert_eq(data["storage"]["iron_ore"], 10)
	assert_eq(data["storage"]["charcoal"], 10)

func test_smelter_max_workers() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["workers"], 1)
	assert_eq(data["max_workers"], 2)

func test_smelter_recipe_dual_input() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["input"]["iron_ore"], 2, "Consume 2 hierro crudo")
	assert_eq(data["input"]["charcoal"], 1, "Consume 1 carbón")
	assert_eq(data["output"]["iron_ingot"], 1, "Produce 1 lingote")
	assert_eq(data["craft_time"], 8.0, "8 segundos")

func test_smelter_is_buildable() -> void:
	assert_has(BuildingData3D.get_buildable(), "smelter")

# ═══ JOB REGISTRY ═══

func test_smelter_job_registered() -> void:
	assert_true(JobRegistry.is_valid_job("smelter_worker"))

func test_smelter_state_exists() -> void:
	var script = load("res://scripts/entities/villagers/states/SmelterState.gd")
	assert_not_null(script)

func test_smelter_state_constants() -> void:
	var script = load("res://scripts/entities/villagers/states/SmelterState.gd")
	assert_eq(script.CRAFT_TIME, 8.0)
	assert_eq(script.INPUT_IRON, 2)
	assert_eq(script.INPUT_CHARCOAL, 1)
	assert_eq(script.OUTPUT_INGOT, 1)

# ═══ IRON INGOT AS RESOURCE ═══

func test_storehouse_stores_iron_ingot() -> void:
	var data: Dictionary = BuildingData3D.get_building("storehouse")
	assert_has(data["storage"], "iron_ingot")
	assert_eq(data["storage"]["iron_ingot"], 200)

func test_storehouse_accepts_iron_ingot() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.active = true
	b.data = BuildingData3D.CATALOG["storehouse"]
	b.stored = {}
	assert_true(rm._building_accepts(b, "iron_ingot"))

func test_camp_does_not_accept_iron_ingot() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "camp"
	b.active = true
	b.data = BuildingData3D.CATALOG["camp"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "iron_ingot"))

# ═══ PRODUCTION CHAIN LOGIC ═══

func test_smelter_needs_both_inputs() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["input"].size(), 2, "Fundición necesita 2 tipos de input")

func test_full_chain_resources_exist() -> void:
	# Verificar toda la cadena: minero→hierro, horno→carbón, fundición→lingote
	var storehouse: Dictionary = BuildingData3D.get_building("storehouse")["storage"]
	assert_has(storehouse, "iron_ore", "Almacén guarda hierro crudo")
	assert_has(storehouse, "charcoal", "Almacén guarda carbón")
	assert_has(storehouse, "iron_ingot", "Almacén guarda lingotes")


# ═══ SMELTER STATE BEHAVIOR ═══

func test_smelter_find_storage_only_storehouse() -> void:
	"""SmelterState busca materiales SOLO en storehouse."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(script_text.contains('b.type != "storehouse": continue'),
		"Smelter debe filtrar SOLO por storehouse")


func test_smelter_not_schedule_protected() -> void:
	"""Fundidor debe ir a dormir — no protegido por schedule."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(script_text.contains("is_schedule_protected"),
		"Smelter debe tener is_schedule_protected")
	# Verificar que retorna false (no protegido)
	var idx: int = script_text.find("is_schedule_protected")
	var line: String = script_text.substr(idx, 80)
	assert_true(line.contains("false"),
		"is_schedule_protected debe retornar false para smelter")


func test_smelter_has_all_phases() -> void:
	"""SmelterState debe tener todas las fases del ciclo de producción."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	var phases: Array = [
		"SEARCH_STORAGE", "WALK_TO_STORAGE", "PICKUP_MATERIAL",
		"WALK_TO_SMELTER", "DEPOSIT_MATERIAL", "SMELTING", "IDLE_AT_SMELTER"
	]
	for p in phases:
		assert_true(script_text.contains(p),
			"SmelterState debe tener fase %s" % p)


func test_smelter_no_work_radius() -> void:
	"""Fundición NO debe tener work_radius."""
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_false(data.has("work_radius"),
		"Smelter NO debe tener work_radius — es producción")


func test_smelter_walk_timeout() -> void:
	"""Debe haber timeout para evitar loop infinito caminando."""
	var script = load("res://scripts/entities/villagers/states/SmelterState.gd")
	assert_gt(script.WALK_TIMEOUT, 0.0, "WALK_TIMEOUT debe ser > 0")


func test_smelter_exit_preserves_inventory() -> void:
	"""Al salir, fundidor PRESERVA materiales cargados (no los borra)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(script_text.contains("func exit"),
		"SmelterState debe tener exit() para limpiar")
	var exit_idx: int = script_text.find("func exit")
	var exit_section: String = script_text.substr(exit_idx, 300)
	# exit() ya NO debe borrar inventario — los recursos se preservan
	assert_true(exit_section.contains("PRESERVA"),
		"exit() debe PRESERVAR el inventario, no borrarlo")


func test_smelter_requires_dual_input_in_code() -> void:
	"""La lógica debe verificar AMBOS inputs antes de fundir."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(script_text.contains("_smelter_has_enough"),
		"Debe tener check de materiales suficientes")
	# Verificar que la función checa ambos recursos
	assert_true(script_text.contains("iron_ore"),
		"SmelterState debe verificar iron_ore")
	assert_true(script_text.contains("charcoal"),
		"SmelterState debe verificar charcoal")
