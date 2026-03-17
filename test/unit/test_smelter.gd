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
	var script = load("res://scripts/entities/states/SmelterState.gd")
	assert_not_null(script)

func test_smelter_state_constants() -> void:
	var script = load("res://scripts/entities/states/SmelterState.gd")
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
