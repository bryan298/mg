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
	assert_eq(data["storage"]["wood"], 30, "Capacidad de 30 leña para stockpile")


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
	assert_eq(data["craft_time"], 15.0, "15 segundos por lote")


# ═══ JOB REGISTRY ═══

func test_charcoal_burner_job_registered() -> void:
	assert_true(JobRegistry.is_valid_job("charcoal_burner"),
		"'charcoal_burner' debe ser un job válido")


func test_charcoal_burner_tool_none() -> void:
	assert_eq(JobRegistry.get_tool("charcoal_burner"), "none",
		"Carbonero no tiene herramienta visual")


# ═══ CHARCOAL BURNER STATE ═══

func test_charcoal_burner_state_exists() -> void:
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	assert_not_null(script, "CharcoalBurnerState.gd debe existir")


func test_charcoal_burner_state_constants() -> void:
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	assert_not_null(script)
	# Verificar que las constantes coinciden con BuildingData
	assert_eq(script.CRAFT_TIME, 15.0)
	assert_eq(script.INPUT_WOOD, 3)
	assert_eq(script.OUTPUT_CHARCOAL, 1)
	assert_eq(script.CARRY_AMOUNT, 5)
	assert_almost_eq(script.STOCKPILE_PCT, 0.8, 0.01)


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


func test_charcoal_kiln_has_no_work_radius() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_false(data.has("work_radius"),
		"Horno de carbón NO debe tener work_radius (es edificio de procesamiento)")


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


# ═══ STOCKPILE SYSTEM ═══

func test_stockpile_threshold() -> void:
	"""80% de 30 = 24 leños mínimo antes de hornear."""
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var cap: int = BuildingData3D.CATALOG["charcoal_kiln"]["storage"]["wood"]
	var target: int = int(cap * script.STOCKPILE_PCT)
	assert_eq(target, 24, "Stockpile target: 80%% de %d = 24" % cap)


func test_wood_cap_matches_catalog() -> void:
	"""La capacidad de leña del CATALOG debe coincidir con el stockpile design."""
	var cap: int = BuildingData3D.CATALOG["charcoal_kiln"]["storage"]["wood"]
	assert_eq(cap, 30, "Capacidad de leña debe ser 30 para stockpile eficiente")


func test_carry_amount_divides_stockpile() -> void:
	"""CARRY_AMOUNT (5) debe permitir llenar el horno en pocos viajes."""
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var cap: int = BuildingData3D.CATALOG["charcoal_kiln"]["storage"]["wood"]
	var target: int = int(cap * script.STOCKPILE_PCT)
	var trips: int = ceili(float(target) / script.CARRY_AMOUNT)
	assert_true(trips <= 6, "Debe llenar el horno en ≤6 viajes (actual: %d)" % trips)


func test_batches_per_stockpile() -> void:
	"""Un stockpile completo debe producir múltiples lotes sin ir al almacén."""
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var cap: int = BuildingData3D.CATALOG["charcoal_kiln"]["storage"]["wood"]
	var target: int = int(cap * script.STOCKPILE_PCT)
	var batches: int = target / script.INPUT_WOOD
	assert_gte(batches, 6, "Un stockpile debe dar ≥6 lotes (actual: %d)" % batches)


func test_craft_state_enums_exist() -> void:
	"""Los enums CRAFT_FETCHING y CRAFT_WORKING deben existir en Villager3D.State."""
	var state_keys: Array = Villager3D.State.keys()
	assert_has(state_keys, "CRAFT_FETCHING",
		"Villager3D.State debe tener CRAFT_FETCHING")
	assert_has(state_keys, "CRAFT_WORKING",
		"Villager3D.State debe tener CRAFT_WORKING")


func test_production_rate_reasonable() -> void:
	"""Verificar que la tasa de producción no rompe la economía.
	A 15s/lote, 1 trabajador produce ~4 carbón/min (menos tiempo de viaje).
	Smelter consume 1 carbón cada 8s = 7.5/min → necesita ~2 hornos por fundición."""
	var script = load("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var charcoal_per_min: float = 60.0 / script.CRAFT_TIME * script.OUTPUT_CHARCOAL
	# Debe producir entre 2 y 8 carbón/min (sin contar viajes)
	assert_true(charcoal_per_min >= 2.0 and charcoal_per_min <= 8.0,
		"Producción debe ser 2-8 carbón/min ideal (actual: %.1f)" % charcoal_per_min)
	# Smelter rate
	var smelter_data: Dictionary = BuildingData3D.CATALOG["smelter"]
	var smelter_charcoal_per_min: float = 60.0 / smelter_data["craft_time"] * smelter_data["input"]["charcoal"]
	# El horno debe producir MENOS que lo que consume la fundición
	# (incentiva construir 2 hornos por fundición)
	assert_true(charcoal_per_min < smelter_charcoal_per_min,
		"1 horno NO debe abastecer 1 fundición solo → incentiva multiple hornos")


# ═══ GUARDS — previene errores de regresión ═══

func test_find_storage_only_storehouse() -> void:
	"""_find_storage_with_wood SOLO debe buscar en storehouses, NO en camp."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	# El filtro debe ser SOLO storehouse
	assert_true(script_text.contains('b.type != "storehouse": continue'),
		"CharcoalBurner debe filtrar SOLO por storehouse")
	# NO debe incluir camp en la búsqueda
	assert_false(script_text.contains('b.type != "storehouse" and b.type != "camp"'),
		"CharcoalBurner NO debe buscar en camp")


func test_sawyer_find_storage_only_storehouse() -> void:
	"""SawyerState._find_storehouse_with_wood SOLO debe buscar en storehouses."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/SawyerState.gd")
	assert_true(script_text.contains('b.type != "storehouse": continue'),
		"Sawyer debe filtrar SOLO por storehouse")
	assert_false(script_text.contains('b.type != "storehouse" and b.type != "camp"'),
		"Sawyer NO debe buscar en camp")


func test_craft_states_not_schedule_protected() -> void:
	"""CRAFT_FETCHING y CRAFT_WORKING NO deben estar en estados protegidos
	de _check_schedule, para que los trabajadores vuelvan a casa de noche."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/Villager3D.gd")
	# Buscar el bloque de estados protegidos en _check_schedule
	var protected_start: int = script_text.find("No interrumpir estados protegidos")
	assert_true(protected_start > 0, "Debe existir sección de estados protegidos")
	# Extraer las siguientes 300 chars para buscar los estados
	var protected_block: String = script_text.substr(protected_start, 500)
	assert_false(protected_block.contains("CRAFT_FETCHING"),
		"CRAFT_FETCHING NO debe estar en estados protegidos (si no, no va a casa)")
	assert_false(protected_block.contains("CRAFT_WORKING"),
		"CRAFT_WORKING NO debe estar en estados protegidos (si no, no va a casa)")


func test_sawmill_has_no_work_radius() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_false(data.has("work_radius"),
		"Aserradero NO debe tener work_radius (edificio de procesamiento)")


func test_smelter_has_no_work_radius() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_false(data.has("work_radius"),
		"Fundición NO debe tener work_radius (edificio de procesamiento)")


func test_charcoal_state_enum_crafting() -> void:
	"""Verificar que get_state_enum retorna CRAFT_WORKING durante horneado."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	# Debe retornar CRAFT_WORKING para la fase CRAFTING
	assert_true(script_text.contains("CRAFT_WORKING"),
		"CharcoalBurnerState debe usar CRAFT_WORKING")
	# Debe retornar CRAFT_FETCHING para fases de búsqueda
	assert_true(script_text.contains("CRAFT_FETCHING"),
		"CharcoalBurnerState debe usar CRAFT_FETCHING")
	# NO debe retornar IDLE como estado genérico (excepto para IDLE_AT_KILN)
	# Verificar que get_state_enum NO retorna solo IDLE para todo
	assert_false(script_text.contains("func get_state_enum() -> int: return villager.State.IDLE"),
		"get_state_enum NO debe retornar IDLE para todo — debe diferenciar fases")


# ═══ TRANSPORTE DE CARBÓN ═══

func test_charcoal_transport_phases_exist() -> void:
	"""El estado debe tener fases de transporte de carbón."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	assert_true(script_text.contains("PICKUP_CHARCOAL"),
		"Debe tener fase PICKUP_CHARCOAL")
	assert_true(script_text.contains("WALK_TO_DEPOSIT"),
		"Debe tener fase WALK_TO_DEPOSIT")
	assert_true(script_text.contains("DEPOSIT_CHARCOAL"),
		"Debe tener fase DEPOSIT_CHARCOAL")


func test_charcoal_transport_only_storehouse() -> void:
	"""El transporte de carbón SOLO debe ir al storehouse."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	# _find_storehouse debe filtrar SOLO por storehouse
	assert_true(script_text.contains("_find_storehouse"),
		"Debe tener función _find_storehouse para transporte")


func test_charcoal_deposit_picks_up_wood() -> void:
	"""Al depositar carbón, el carbonero debe recoger leña de paso."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	# La fase DEPOSIT_CHARCOAL debe incluir lógica de recoger leña
	assert_true(script_text.contains("optimizando viaje") or
		script_text.contains("De paso"),
		"DEPOSIT_CHARCOAL debe recoger leña de paso para optimizar viaje")


func test_charcoal_full_triggers_transport() -> void:
	"""Cuando el carbón llega al máximo, debe activar transporte."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	assert_true(script_text.contains("_kiln_charcoal_full"),
		"Debe tener check de horno lleno de carbón")
	# Después de producir, si está lleno → debe ir a PICKUP_CHARCOAL
	var craft_section: int = script_text.find("_phase_craft")
	assert_true(craft_section > 0, "Debe tener _phase_craft")
	var after_craft: String = script_text.substr(craft_section, 800)
	assert_true(after_craft.contains("_kiln_charcoal_full"),
		"_phase_craft debe checar si el horno está lleno de carbón")
