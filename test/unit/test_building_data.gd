extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: BuildingData3D — Catálogo de edificios, costos, storage, producción
# ═══════════════════════════════════════════════════════════════════════════════

# ── Catálogo completo ────────────────────────────────────────────────────────

func test_catalog_not_empty():
	assert_gt(BuildingData3D.CATALOG.size(), 0, "El catálogo debe tener edificios")

func test_all_buildings_have_required_keys():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "name", "%s debe tener 'name'" % btype)
		assert_has(data, "icon", "%s debe tener 'icon'" % btype)
		assert_has(data, "cost", "%s debe tener 'cost'" % btype)
		assert_has(data, "storage", "%s debe tener 'storage'" % btype)
		assert_has(data, "workers", "%s debe tener 'workers'" % btype)

func test_all_costs_are_non_negative():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var cost: Dictionary = data.get("cost", {})
		for res in cost:
			assert_gte(cost[res], 0, "%s: costo de '%s' no puede ser negativo" % [btype, res])

func test_all_storage_caps_are_non_negative():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var storage: Dictionary = data.get("storage", {})
		for res in storage:
			assert_gte(storage[res], 0, "%s: capacidad de '%s' no puede ser negativa" % [btype, res])

# ── get_building() ───────────────────────────────────────────────────────────

func test_get_building_returns_valid_data():
	var house: Dictionary = BuildingData3D.get_building("house")
	assert_false(house.is_empty(), "house debe existir en el catálogo")
	assert_eq(house["name"], "Casa")

func test_get_building_returns_empty_for_unknown():
	var unknown: Dictionary = BuildingData3D.get_building("dragon_lair")
	assert_true(unknown.is_empty(), "Tipo desconocido debe retornar diccionario vacío")

func test_get_building_camp():
	var camp: Dictionary = BuildingData3D.get_building("camp")
	assert_false(camp.is_empty())
	assert_eq(camp.get("cost", {}).size(), 0, "Camp no debe tener costo")

# ── get_buildable() ──────────────────────────────────────────────────────────

func test_get_buildable_excludes_camp():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_does_not_have(buildable, "camp", "Camp no debe ser construible por el jugador")

func test_get_buildable_excludes_palisade_post():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_does_not_have(buildable, "palisade_post")

func test_get_buildable_includes_house():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_has(buildable, "house")

func test_get_buildable_includes_storehouse():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_has(buildable, "storehouse")

# ── Viviendas (housing) ──────────────────────────────────────────────────────

func test_hut_provides_housing():
	var hut: Dictionary = BuildingData3D.get_building("hut")
	assert_eq(hut.get("provides", {}).get("housing", 0), 2)

func test_house_provides_housing():
	var house: Dictionary = BuildingData3D.get_building("house")
	assert_eq(house.get("provides", {}).get("housing", 0), 4)

func test_stone_house_provides_housing():
	var sh: Dictionary = BuildingData3D.get_building("stone_house")
	assert_eq(sh.get("provides", {}).get("housing", 0), 6)

func test_housing_buildings_have_food_and_water_storage():
	for btype in ["hut", "house", "stone_house"]:
		var data: Dictionary = BuildingData3D.get_building(btype)
		var storage: Dictionary = data.get("storage", {})
		assert_gt(storage.get("food", 0), 0, "%s debe almacenar comida" % btype)
		assert_gt(storage.get("water", 0), 0, "%s debe almacenar agua" % btype)

# ── Edificios de producción (CrafterState) ───────────────────────────────────

func test_production_buildings_have_recipe():
	var production_types: Array = ["sawmill", "charcoal_kiln", "smokehouse", "smelter", "blacksmith"]
	for btype in production_types:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_has(data, "input", "%s debe tener 'input'" % btype)
		assert_has(data, "output", "%s debe tener 'output'" % btype)
		assert_has(data, "craft_time", "%s debe tener 'craft_time'" % btype)
		assert_has(data, "job_type", "%s debe tener 'job_type'" % btype)
		assert_gt(data["craft_time"], 0.0, "%s: craft_time debe ser positivo" % btype)

func test_sawmill_recipe():
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_eq(data["input"], {"wood": 2})
	assert_eq(data["output"], {"planks": 3})

func test_charcoal_kiln_recipe():
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_eq(data["input"], {"wood": 3})
	assert_eq(data["output"], {"charcoal": 1})

func test_smokehouse_recipe():
	var data: Dictionary = BuildingData3D.get_building("smokehouse")
	assert_eq(data["input"], {"raw_meat": 2, "charcoal": 1})
	assert_eq(data["output"], {"smoked_meat": 2})

func test_smelter_recipe():
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_eq(data["input"], {"iron_ore": 2, "charcoal": 1})
	assert_eq(data["output"], {"iron_ingot": 1})

func test_blacksmith_recipe():
	var data: Dictionary = BuildingData3D.get_building("blacksmith")
	assert_eq(data["input"], {"iron_ingot": 2, "charcoal": 1})
	assert_eq(data["output"], {"tools": 1})

func test_production_buildings_store_their_inputs_and_outputs():
	var production_types: Array = ["sawmill", "charcoal_kiln", "smokehouse", "smelter", "blacksmith"]
	for btype in production_types:
		var data: Dictionary = BuildingData3D.get_building(btype)
		var storage: Dictionary = data.get("storage", {})
		for res in data.get("output", {}):
			assert_gt(storage.get(res, 0), 0, "%s debe almacenar su output '%s'" % [btype, res])

func test_production_buildings_have_deliver_threshold():
	var production_types: Array = ["sawmill", "charcoal_kiln", "smokehouse", "smelter", "blacksmith"]
	for btype in production_types:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_has(data, "deliver_threshold", "%s debe tener deliver_threshold" % btype)
		assert_gt(data["deliver_threshold"], 0, "%s: deliver_threshold debe ser positivo" % btype)

# ── Edificios con trabajadores ───────────────────────────────────────────────

func test_worker_buildings_have_job_type():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		if data.get("workers", 0) > 0:
			assert_has(data, "job_type", "%s con workers>0 debe tener job_type" % btype)

func test_worker_buildings_have_max_count():
	var limited: Array = ["lumberjack", "miner_hut", "forager", "farm", "sawmill",
		"charcoal_kiln", "smokehouse", "smelter", "blacksmith", "watchtower", "hunter_hut"]
	for btype in limited:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_has(data, "max_count", "%s debe tener max_count" % btype)
		assert_gt(data["max_count"], 0)

# ── Defensas ─────────────────────────────────────────────────────────────────

func test_wall_buildings_have_wall_flag():
	for btype in ["palisade", "palisade_post", "palisade_gate"]:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_true(data.get("is_wall", false), "%s debe ser is_wall=true" % btype)

func test_gate_has_gate_flag():
	var gate: Dictionary = BuildingData3D.get_building("palisade_gate")
	assert_true(gate.get("is_gate", false))

func test_palisade_provides_wall_hp():
	var pal: Dictionary = BuildingData3D.get_building("palisade")
	assert_gt(pal.get("provides", {}).get("wall_hp", 0), 0)

# ── Almacenes ────────────────────────────────────────────────────────────────

func test_storehouse_has_large_capacity():
	var sh: Dictionary = BuildingData3D.get_building("storehouse")
	var storage: Dictionary = sh.get("storage", {})
	assert_gte(storage.get("wood", 0), 1000, "Almacén debe tener gran capacidad de madera")
	assert_gte(storage.get("stone", 0), 1000, "Almacén debe tener gran capacidad de piedra")

func test_storehouse_stores_tools():
	var sh: Dictionary = BuildingData3D.get_building("storehouse")
	var storage: Dictionary = sh.get("storage", {})
	assert_gt(storage.get("tools", 0), 0, "Almacén debe almacenar herramientas")

func test_granary_has_large_food_capacity():
	var gr: Dictionary = BuildingData3D.get_building("granary")
	var storage: Dictionary = gr.get("storage", {})
	assert_gte(storage.get("food", 0), 1000)
