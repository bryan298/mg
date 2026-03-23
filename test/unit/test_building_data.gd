extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_building_data.gd — Tests del catálogo de edificios
## ═══════════════════════════════════════════════════════════


# ═══ CATALOG INTEGRITY ═══

func test_catalog_has_camp() -> void:
	var catalog: Dictionary = BuildingData3D.CATALOG
	assert_has(catalog, "camp", "Catálogo debe tener campamento")


func test_all_buildings_have_required_fields() -> void:
	var required_fields: Array = ["name", "icon", "cost", "provides", "storage", "color", "workers"]
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		for field in required_fields:
			assert_has(data, field, "%s debe tener campo '%s'" % [btype, field])


func test_all_costs_use_valid_resource_types() -> void:
	var valid_resources: Array = ["wood", "stone", "gold", "food"]
	for btype in BuildingData3D.CATALOG:
		var cost: Dictionary = BuildingData3D.CATALOG[btype].get("cost", {})
		for res_type in cost:
			assert_has(valid_resources, res_type,
				"%s tiene costo de recurso inválido: '%s'" % [btype, res_type])


func test_camp_is_not_buildable() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	assert_does_not_have(buildable, "camp",
		"Camp no debería estar en la lista de edificios construibles")


func test_all_non_camp_are_buildable() -> void:
	var buildable: Array = BuildingData3D.get_buildable()
	var excluded: Array = ["camp", "palisade_post"]  # Internos, no construibles directamente
	for btype in BuildingData3D.CATALOG:
		if btype in excluded: continue
		assert_has(buildable, btype,
			"%s debería ser construible" % btype)


func test_get_building_returns_data() -> void:
	var data: Dictionary = BuildingData3D.get_building("house")
	assert_ne(data.size(), 0, "get_building('house') no debería ser vacío")
	assert_eq(data["name"], "Casa")


func test_get_building_invalid_returns_empty() -> void:
	var data: Dictionary = BuildingData3D.get_building("castillo_imaginario")
	assert_eq(data.size(), 0, "Edificio inválido debería retornar dict vacío")


# ═══ STORAGE CAPS ═══

func test_camp_has_storage() -> void:
	var camp: Dictionary = BuildingData3D.CATALOG["camp"]
	var storage: Dictionary = camp.get("storage", {})
	assert_gt(storage.get("wood", 0), 0, "Camp debe almacenar wood")
	assert_gt(storage.get("stone", 0), 0, "Camp debe almacenar stone")
	assert_gt(storage.get("food", 0), 0, "Camp debe almacenar food")


func test_storehouse_stores_wood_and_stone() -> void:
	var storage: Dictionary = BuildingData3D.CATALOG["storehouse"].get("storage", {})
	assert_gt(storage.get("wood", 0), 0, "Storehouse debe almacenar wood")
	assert_gt(storage.get("stone", 0), 0, "Storehouse debe almacenar stone")
	# No debería almacenar comida
	assert_eq(storage.get("food", 0), 0, "Storehouse NO debe almacenar comida")


func test_granary_stores_food() -> void:
	var storage: Dictionary = BuildingData3D.CATALOG["granary"].get("storage", {})
	assert_gt(storage.get("food", 0), 0, "Granary debe almacenar food")


# ═══ BUILDING INSTANCE ═══

func test_building_instance_from_dict() -> void:
	var d: Dictionary = {
		"type": "house",
		"position": Vector3(10, 0, 20),
		"data": BuildingData3D.CATALOG["house"],
		"active": true,
		"stored": {"wood": 5, "berries": 3},
	}
	var b: BuildingInstance = autofree(BuildingInstance.from_dict(d))
	assert_eq(b.type, "house")
	assert_eq(b.position, Vector3(10, 0, 20))
	assert_true(b.active)
	assert_eq(b.stored["wood"], 5)
	assert_eq(b.stored["berries"], 3)


func test_building_instance_to_dict_roundtrip() -> void:
	var b: BuildingInstance = autofree(BuildingInstance.new())
	b.type = "storehouse"
	b.position = Vector3(5, 0, 10)
	b.active = true
	b.stored = {"wood": 100, "stone": 50}
	b.rotation_y = 1.57

	var exported: Dictionary = b.to_dict()
	var restored: BuildingInstance = autofree(BuildingInstance.from_dict(exported))

	assert_eq(restored.type, "storehouse")
	assert_eq(restored.position, Vector3(5, 0, 10))
	assert_eq(restored.stored["wood"], 100)
	assert_eq(restored.rotation_y, 1.57)


func test_building_instance_has_method() -> void:
	var b: BuildingInstance = autofree(BuildingInstance.new())
	b.type = "house"
	assert_true(b.has("type"), "has('type') debería ser true")
	assert_true(b.has("stored"), "has('stored') debería ser true")
	assert_false(b.has("algo_inventado"), "has('algo_inventado') debería ser false")


func test_building_instance_is_empty() -> void:
	var b: BuildingInstance = autofree(BuildingInstance.new())
	assert_true(b.is_empty(), "BuildingInstance nuevo sin type debería ser vacío")
	b.type = "house"
	assert_false(b.is_empty(), "BuildingInstance con type no debería ser vacío")


func test_wall_hp_has_check() -> void:
	var b: BuildingInstance = autofree(BuildingInstance.new())
	b.wall_hp = -1
	assert_false(b.has("wall_hp"), "wall_hp -1 = no tiene wall_hp")
	b.wall_hp = 80
	assert_true(b.has("wall_hp"), "wall_hp 80 = sí tiene wall_hp")


# ═══ JOB BUILDINGS ═══

func test_job_buildings_have_job_type() -> void:
	var job_buildings: Array = ["lumberjack", "miner_hut", "forager", "farm", "watchtower"]
	for btype in job_buildings:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "job_type", "%s debe tener job_type" % btype)
		assert_gt(data.get("workers", 0), 0, "%s debe requerir al menos 1 worker" % btype)


func test_job_buildings_have_work_radius() -> void:
	var job_buildings: Array = ["lumberjack", "miner_hut", "forager", "farm", "watchtower"]
	for btype in job_buildings:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "work_radius", "%s debe tener work_radius" % btype)
		assert_gt(data["work_radius"], 0.0, "%s work_radius debe ser positivo" % btype)


# ═══ PRODUCTION BUILDINGS ═══

func test_production_buildings_have_job_type() -> void:
	"""Edificios de producción (horno, aserradero, fundición) deben tener job_type."""
	var production: Array = ["charcoal_kiln", "sawmill", "smelter"]
	for btype in production:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "job_type", "%s debe tener job_type" % btype)

func test_production_buildings_have_recipe() -> void:
	"""Edificios de producción deben tener input, output, y craft_time."""
	var production: Array = ["charcoal_kiln", "sawmill", "smelter"]
	for btype in production:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "input", "%s debe tener input" % btype)
		assert_has(data, "output", "%s debe tener output" % btype)
		assert_has(data, "craft_time", "%s debe tener craft_time" % btype)
		assert_gt(data["craft_time"], 0.0, "%s craft_time debe ser > 0" % btype)


func test_production_buildings_no_work_radius() -> void:
	"""Edificios de producción NO deben tener work_radius — trabajan en su ubicación."""
	var production: Array = ["charcoal_kiln", "sawmill", "smelter"]
	for btype in production:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_false(data.has("work_radius"),
			"%s NO debe tener work_radius" % btype)


func test_production_buildings_have_max_count() -> void:
	"""Edificios de producción deben tener límite de construcción."""
	var production: Array = ["charcoal_kiln", "sawmill", "smelter"]
	for btype in production:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "max_count", "%s debe tener max_count" % btype)
		assert_gt(data["max_count"], 0, "%s max_count debe ser > 0" % btype)


# ═══ HOUSES STORAGE ═══

func test_house_has_storage_for_essentials() -> void:
	"""Casas deben tener storage para wood, water, y food."""
	for house_type in ["hut", "house", "stone_house"]:
		var data: Dictionary = BuildingData3D.CATALOG[house_type]
		var storage: Dictionary = data.get("storage", {})
		assert_has(storage, "wood",
			"%s debe tener storage de wood" % house_type)
		assert_has(storage, "water",
			"%s debe tener storage de water" % house_type)
		assert_has(storage, "food",
			"%s debe tener storage de food" % house_type)


func test_house_provides_housing() -> void:
	"""Casas deben proveer housing > 0."""
	for house_type in ["hut", "house", "stone_house"]:
		var data: Dictionary = BuildingData3D.CATALOG[house_type]
		var housing: int = data.get("provides", {}).get("housing", 0)
		assert_gt(housing, 0,
			"%s debe proveer housing > 0 (tiene %d)" % [house_type, housing])
