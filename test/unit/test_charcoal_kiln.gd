extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_charcoal_kiln.gd — Tests del horno de carbón
##  Datos del edificio, job, state, ResourceManager
## ═══════════════════════════════════════════════════════════


# ═══ BUILDING DATA ═══

func test_charcoal_kiln_exists_in_catalog() -> void:
	assert_has(BuildingData3D.CATALOG, "charcoal_kiln",
		"'charcoal_kiln' debe existir en el catálogo")


func test_charcoal_kiln_name() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["name"], "Horno de Carbón")


func test_charcoal_kiln_icon() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["icon"], "🔥")


func test_charcoal_kiln_cost() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	var cost: Dictionary = data["cost"]
	assert_eq(cost["wood"], 12, "Costo: 12 madera")
	assert_eq(cost["stone"], 8, "Costo: 8 piedra")


func test_charcoal_kiln_storage() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["storage"]["charcoal"], 30, "Almacena hasta 30 carbón")
	assert_eq(data["storage"]["wood"], 10, "Buffer de 10 leña para producción")


func test_charcoal_kiln_max_workers() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["workers"], 1, "1 trabajador por defecto")
	assert_eq(data["max_workers"], 2, "Máximo 2 trabajadores")


func test_charcoal_kiln_max_count() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["max_count"], 2, "Máximo 2 hornos")


func test_charcoal_kiln_job_type() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["job_type"], "charcoal_burner")


func test_charcoal_kiln_has_crafting_recipe() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_has(data, "input", "Debe tener receta de entrada")
	assert_has(data, "output", "Debe tener receta de salida")
	assert_has(data, "craft_time", "Debe tener tiempo de craft")


func test_charcoal_kiln_recipe_input() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["input"]["wood"], 3, "Consume 3 madera por lote")


func test_charcoal_kiln_recipe_output() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["output"]["charcoal"], 1, "Produce 1 carbón por lote")


func test_charcoal_kiln_craft_time() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["craft_time"], 6.0, "6 segundos por lote")


# ═══ JOB REGISTRY ═══

func test_charcoal_burner_job_registered() -> void:
	assert_true(JobRegistry.is_valid_job("charcoal_burner"),
		"'charcoal_burner' debe ser un job válido")


func test_charcoal_burner_tool_none() -> void:
	assert_eq(JobRegistry.get_tool("charcoal_burner"), "none",
		"Carbonero no tiene herramienta visual")


# ═══ CHARCOAL BURNER STATE ═══

func test_charcoal_burner_state_exists() -> void:
	var script = load("res://scripts/entities/states/CharcoalBurnerState.gd")
	assert_not_null(script, "CharcoalBurnerState.gd debe existir")


func test_charcoal_burner_state_constants() -> void:
	var script = load("res://scripts/entities/states/CharcoalBurnerState.gd")
	assert_not_null(script)
	# Verificar que las constantes coinciden con BuildingData
	assert_eq(script.CRAFT_TIME, 6.0)
	assert_eq(script.INPUT_WOOD, 3)
	assert_eq(script.OUTPUT_CHARCOAL, 1)


func test_recipe_balance() -> void:
	# 3 madera → 1 carbón es una proporción razonable
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	var input_wood: int = data["input"]["wood"]
	var output_charcoal: int = data["output"]["charcoal"]
	assert_gt(input_wood, output_charcoal,
		"Debe consumir más madera de lo que produce carbón")


# ═══ BUILDING DATA CONSISTENCY ═══

func test_charcoal_kiln_is_buildable() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	assert_has(buildable, "charcoal_kiln",
		"Horno de carbón debe aparecer en edificios construibles")


func test_charcoal_kiln_has_work_radius() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_has(data, "work_radius")
	assert_gt(data["work_radius"], 0.0)


func test_charcoal_kiln_color_defined() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_has(data, "color")
	assert_true(data["color"] is Color)


# ═══ CHARCOAL AS RESOURCE ═══

func test_storehouse_stores_charcoal() -> void:
	var data: Dictionary = BuildingData3D.get_building("storehouse")
	assert_has(data["storage"], "charcoal",
		"Almacén debe tener capacidad de carbón")
	assert_eq(data["storage"]["charcoal"], 500,
		"Almacén: 500 de capacidad de carbón")


func test_storehouse_accepts_charcoal() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.active = true
	b.data = BuildingData3D.CATALOG["storehouse"]
	b.stored = {}
	assert_true(rm._building_accepts(b, "charcoal"),
		"Almacén debe aceptar carbón")


func test_camp_does_not_accept_charcoal() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "camp"
	b.active = true
	b.data = BuildingData3D.CATALOG["camp"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "charcoal"),
		"Camp NO debe aceptar carbón")


func test_granary_does_not_accept_charcoal() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "granary"
	b.active = true
	b.data = BuildingData3D.CATALOG["granary"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "charcoal"),
		"Granero NO debe aceptar carbón")


func test_house_does_not_accept_charcoal() -> void:
	var rm := ResourceManager.new(Node.new())
	var b := BuildingInstance.new()
	b.type = "house"
	b.active = true
	b.data = BuildingData3D.CATALOG["house"]
	b.stored = {}
	assert_false(rm._building_accepts(b, "charcoal"),
		"Casa NO debe aceptar carbón (por ahora)")

