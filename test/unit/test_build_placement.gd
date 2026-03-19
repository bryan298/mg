extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_build_placement.gd — Tests REALES del catálogo de edificios
##  Lee BuildingData3D.CATALOG real, verifica recetas, costos,
##  storage, workers, job types
## ═══════════════════════════════════════════════════════════


# ═══ BUILDABLE LIST — REAL ═══

func test_camp_not_in_buildable_list() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	assert_does_not_have(buildable, "camp",
		"Camp no se puede construir manualmente")

func test_buildable_count() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	assert_gt(buildable.size(), 10,
		"Deben existir >10 edificios construibles")

func test_all_buildable_have_valid_cost() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	for btype in buildable:
		if btype == "road": continue  # Road es gratis (decorativo)
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var cost: Dictionary = data.get("cost", {})
		assert_gt(cost.size(), 0,
			"'%s' debe tener algún costo de construcción" % btype)

func test_all_buildable_have_name() -> void:
	for btype in BuildingData3D.get_buildable():
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "name",
			"'%s' debe tener name" % btype)
		assert_ne(data["name"], "",
			"'%s' name no debe ser vacío" % btype)

func test_all_buildable_have_icon() -> void:
	for btype in BuildingData3D.get_buildable():
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "icon",
			"'%s' debe tener icon" % btype)


# ═══ ROAD — REAL ═══

func test_road_is_free() -> void:
	var road: Dictionary = BuildingData3D.CATALOG["road"]
	var cost: Dictionary = road.get("cost", {})
	assert_eq(cost.size(), 0, "Road no tiene costo (decorativo/gratis)")


# ═══ PALISADE — REAL ═══

func test_palisade_has_wall_hp() -> void:
	var palisade: Dictionary = BuildingData3D.CATALOG["palisade"]
	var wall_hp: int = palisade.get("provides", {}).get("wall_hp", 0)
	assert_gt(wall_hp, 0, "Palisade debe tener wall_hp > 0 en provides")

func test_palisade_is_wall() -> void:
	var palisade: Dictionary = BuildingData3D.CATALOG["palisade"]
	assert_true(palisade.get("is_wall", false), "Palisade debe tener is_wall=true")

func test_palisade_high_max_count() -> void:
	var palisade: Dictionary = BuildingData3D.CATALOG["palisade"]
	assert_gte(palisade.get("max_count", 0), 10,
		"Palisade debe poder colocar muchas (≥10)")


# ═══ HOUSING — REAL ═══

func test_housing_buildings_provide_housing() -> void:
	var housing_types: Array = ["hut", "house", "stone_house"]
	for btype in housing_types:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var housing: int = data.get("provides", {}).get("housing", 0)
		assert_gt(housing, 0, "'%s' debe dar vivienda" % btype)

func test_housing_progression() -> void:
	var hut_h: int = BuildingData3D.CATALOG["hut"]["provides"]["housing"]
	var house_h: int = BuildingData3D.CATALOG["house"]["provides"]["housing"]
	var stone_h: int = BuildingData3D.CATALOG["stone_house"]["provides"]["housing"]
	assert_lt(hut_h, house_h, "house > hut en vivienda")
	assert_lt(house_h, stone_h, "stone_house > house en vivienda")

func test_cost_progression() -> void:
	var hut_total: int = 0
	var stone_total: int = 0
	for res in BuildingData3D.CATALOG["hut"]["cost"]:
		hut_total += BuildingData3D.CATALOG["hut"]["cost"][res]
	for res in BuildingData3D.CATALOG["stone_house"]["cost"]:
		stone_total += BuildingData3D.CATALOG["stone_house"]["cost"][res]
	assert_gt(stone_total, hut_total,
		"Stone house debe costar más que hut")


# ═══ WORK BUILDINGS — REAL ═══

func test_work_buildings_have_job_type() -> void:
	var work_buildings: Array = ["lumberjack", "miner_hut", "forager", "farm",
		"charcoal_kiln", "sawmill", "smelter", "watchtower"]
	for btype in work_buildings:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "job_type",
			"'%s' debe tener job_type" % btype)
		assert_true(JobRegistry.is_valid_job(data["job_type"]),
			"'%s' job_type='%s' debe ser válido en JobRegistry" % [btype, data["job_type"]])

func test_work_buildings_have_workers() -> void:
	var work_buildings: Array = ["lumberjack", "miner_hut", "forager", "farm"]
	for btype in work_buildings:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_gt(data.get("workers", 0), 0,
			"'%s' debe aceptar workers > 0" % btype)

func test_work_buildings_have_work_radius() -> void:
	var work_buildings: Array = ["lumberjack", "miner_hut", "forager", "farm"]
	for btype in work_buildings:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "work_radius",
			"'%s' debe tener work_radius" % btype)
		assert_gt(data["work_radius"], 0.0,
			"'%s' work_radius debe ser positivo" % btype)


# ═══ PRODUCTION BUILDINGS RECIPES — REAL ═══

func test_sawmill_recipe() -> void:
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	assert_has(data, "input", "Sawmill debe tener input")
	assert_has(data, "output", "Sawmill debe tener output")
	assert_has(data["input"], "wood", "Sawmill input = wood")
	assert_has(data["output"], "planks", "Sawmill output = planks")

func test_charcoal_kiln_recipe() -> void:
	var data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	assert_has(data["input"], "wood", "Charcoal kiln input = wood")
	assert_has(data["output"], "charcoal", "Charcoal kiln output = charcoal")

func test_smelter_recipe() -> void:
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_has(data["input"], "iron_ore", "Smelter input incluye iron_ore")
	assert_has(data["input"], "charcoal", "Smelter input incluye charcoal")
	assert_has(data["output"], "iron_ingot", "Smelter output = iron_ingot")

func test_production_craft_times_positive() -> void:
	var production_buildings: Array = ["sawmill", "charcoal_kiln", "smelter"]
	for btype in production_buildings:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_has(data, "craft_time",
			"'%s' debe tener craft_time" % btype)
		assert_gt(data["craft_time"], 0.0,
			"'%s' craft_time debe ser > 0" % btype)

func test_production_input_output_no_overlap() -> void:
	var production: Array = ["sawmill", "charcoal_kiln", "smelter"]
	for btype in production:
		var data: Dictionary = BuildingData3D.get_building(btype)
		for res in data["input"]:
			assert_does_not_have(data["output"], res,
				"'%s': input '%s' no debe ser output (recipe inválida)" % [btype, res])


# ═══ STORAGE — REAL ═══

func test_storehouse_has_high_capacity() -> void:
	var storage: Dictionary = BuildingData3D.CATALOG["storehouse"]["storage"]
	assert_gte(storage.get("wood", 0), 500,
		"Storehouse debe almacenar mucha madera")
	assert_gte(storage.get("stone", 0), 500,
		"Storehouse debe almacenar mucha piedra")

func test_camp_has_initial_storage() -> void:
	var camp: Dictionary = BuildingData3D.CATALOG["camp"]
	assert_gt(camp["storage"].get("wood", 0), 0, "Camp almacena wood")
	assert_gt(camp["storage"].get("stone", 0), 0, "Camp almacena stone")
	assert_gt(camp["storage"].get("food", 0), 0, "Camp almacena food")


# ═══ BARRACKS — REAL ═══

func test_barracks_provides_militia_slots() -> void:
	var barracks: Dictionary = BuildingData3D.CATALOG["barracks"]
	var slots: int = barracks.get("provides", {}).get("militia_slots", 0)
	assert_gt(slots, 0, "Barracks debe dar militia_slots")

func test_watchtower_provides_detection() -> void:
	var tower: Dictionary = BuildingData3D.CATALOG["watchtower"]
	var detect: int = tower.get("provides", {}).get("detection_range", 0)
	assert_gt(detect, 0, "Watchtower debe dar detection_range")


# ═══ GET_BUILDING FALLBACK ═══

func test_get_building_nonexistent_returns_empty() -> void:
	var data: Dictionary = BuildingData3D.get_building("castle_of_doom")
	assert_eq(data.size(), 0, "Edificio inexistente → dict vacío")

func test_get_building_valid_returns_data() -> void:
	var data: Dictionary = BuildingData3D.get_building("hut")
	assert_gt(data.size(), 0, "Edificio válido → dict con datos")
	assert_has(data, "name")
	assert_has(data, "cost")
