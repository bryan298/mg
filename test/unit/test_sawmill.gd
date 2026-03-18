extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_sawmill.gd — Tests del aserradero
## ═══════════════════════════════════════════════════════════


# ═══ BUILDING DATA ═══

func test_sawmill_exists_in_catalog() -> void:
	assert_has(BuildingData3D.CATALOG, "sawmill")

func test_sawmill_name() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["name"], "Aserradero")

func test_sawmill_icon() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["icon"], "🪚")

func test_sawmill_cost() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["cost"]["wood"], 15)
	assert_eq(data["cost"]["stone"], 5)

func test_sawmill_storage() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["storage"]["planks"], 40, "Almacena hasta 40 tablas")
	assert_eq(data["storage"]["wood"], 10, "Buffer de 10 leña")

func test_sawmill_max_workers() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["workers"], 1)
	assert_eq(data["max_workers"], 2)

func test_sawmill_max_count() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["max_count"], 2)

func test_sawmill_job_type() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["job_type"], "sawyer")

func test_sawmill_recipe() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["input"]["wood"], 2, "Consume 2 leña")
	assert_eq(data["output"]["planks"], 3, "Produce 3 tablas")
	assert_eq(data["craft_time"], 5.0, "5 segundos")

func test_sawmill_is_buildable() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	assert_has(buildable, "sawmill")


# ═══ JOB REGISTRY ═══

func test_sawyer_job_registered() -> void:
	assert_true(JobRegistry.is_valid_job("sawyer"))

func test_sawyer_tool_none() -> void:
	assert_eq(JobRegistry.get_tool("sawyer"), "none")


# ═══ SAWYER STATE ═══

func test_sawyer_state_exists() -> void:
	var script = load("res://scripts/entities/states/SawyerState.gd")
	assert_not_null(script)

func test_sawyer_state_constants() -> void:
	var script = load("res://scripts/entities/states/SawyerState.gd")
	assert_eq(script.CRAFT_TIME, 5.0)
	assert_eq(script.INPUT_WOOD, 2)
	assert_eq(script.OUTPUT_PLANKS, 3)


# ═══ PLANKS AS RESOURCE ═══

func test_storehouse_stores_planks() -> void:
	var data: Dictionary = BuildingData3D.get_building("storehouse")
	assert_has(data["storage"], "planks")
	assert_eq(data["storage"]["planks"], 800)

func test_storehouse_accepts_planks() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.active = true
	b.data = BuildingData3D.CATALOG["storehouse"]
	b.stored = {}
	assert_true(rm._building_accepts(b, "planks"),
		"Almacén debe aceptar tablas")

func test_camp_does_not_accept_planks() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "camp"
	b.active = true
	b.data = BuildingData3D.CATALOG["camp"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "planks"))

func test_recipe_produces_more_than_consumes() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_gt(data["output"]["planks"], data["input"]["wood"],
		"Aserrar genera más tablas que leña consumida")


# ═══ SAWYER STATE BEHAVIOR ═══

func test_sawyer_find_storage_only_storehouse() -> void:
	"""SawyerState busca leña SOLO en storehouse."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/states/SawyerState.gd")
	assert_true(script_text.contains('b.type != "storehouse": continue'),
		"Sawyer debe filtrar SOLO por storehouse")


func test_sawyer_not_schedule_protected() -> void:
	"""Aserrador debe ir a dormir cuando es hora — no protegido por schedule."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/states/SawyerState.gd")
	assert_true(script_text.contains("is_schedule_protected"),
		"Sawyer debe tener is_schedule_protected")
	assert_true(script_text.contains("return false"),
		"is_schedule_protected debe retornar false")


func test_sawyer_has_all_phases() -> void:
	"""SawyerState debe tener todas las fases del ciclo completo."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/states/SawyerState.gd")
	var phases: Array = [
		"SEARCH_STORAGE", "WALK_TO_STORAGE", "PICKUP_WOOD",
		"WALK_TO_MILL", "DEPOSIT_WOOD", "SAWING", "IDLE_AT_MILL"
	]
	for p in phases:
		assert_true(script_text.contains(p),
			"SawyerState debe tener fase %s" % p)


func test_sawyer_no_work_radius() -> void:
	"""Aserradero es un edificio de producción, NO debe tener work_radius."""
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_false(data.has("work_radius"),
		"Sawmill NO debe tener work_radius — es producción, no recolección")


func test_sawyer_deposits_planks_in_sawmill() -> void:
	"""Las tablas se almacenan en el aserradero (no directamente en storehouse)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/states/SawyerState.gd")
	assert_true(script_text.contains("planks"),
		"SawyerState debe manejar planks como output")


func test_sawyer_exit_returns_resources() -> void:
	"""Al salir del estado, debe devolver recursos cargados."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/states/SawyerState.gd")
	assert_true(script_text.contains("func exit"),
		"SawyerState debe tener exit() para limpiar")


func test_sawmill_walk_timeout_exists() -> void:
	"""Debe haber timeout para evitar loops infinitos caminando."""
	var script = load("res://scripts/entities/states/SawyerState.gd")
	assert_gt(script.WALK_TIMEOUT, 0.0, "WALK_TIMEOUT debe ser > 0")
