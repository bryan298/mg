extends GutTest
## ═══════════════════════════════════════════════════════════════════════════════
## TEST: BuildingData3D, BuildingInstance, ConstructionSite
## Tests para catálogo de edificios, instancias y sitios de construcción
## ═══════════════════════════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════════════════════════
# CATALOG — BuildingData3D
# ═══════════════════════════════════════════════════════════════════════════════

func test_catalog_not_empty():
	assert_gt(BuildingData3D.CATALOG.size(), 0, "CATALOG no vacío")

func test_get_building_valid():
	var camp: Dictionary = BuildingData3D.get_building("camp")
	assert_false(camp.is_empty(), "camp existe en catálogo")
	assert_eq(camp.get("name"), "Campamento", "camp se llama Campamento")

func test_get_building_invalid():
	var result: Dictionary = BuildingData3D.get_building("fortress_of_doom")
	assert_true(result.is_empty(), "Edificio inexistente retorna {}")

func test_all_buildings_have_required_keys():
	var required_keys: Array = ["name", "icon", "cost", "provides", "storage", "color", "workers"]
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		for key in required_keys:
			assert_true(data.has(key),
				"Edificio '%s' debe tener key '%s'" % [btype, key])

func test_housing_buildings():
	var housing_types: Array = ["hut", "house", "stone_house"]
	for ht in housing_types:
		var data: Dictionary = BuildingData3D.get_building(ht)
		assert_gt(data.get("provides", {}).get("housing", 0), 0,
			"'%s' debe proveer housing > 0" % ht)

func test_housing_capacity_order():
	var hut_cap: int = BuildingData3D.get_building("hut").get("provides", {}).get("housing", 0)
	var house_cap: int = BuildingData3D.get_building("house").get("provides", {}).get("housing", 0)
	var stone_cap: int = BuildingData3D.get_building("stone_house").get("provides", {}).get("housing", 0)
	assert_lt(hut_cap, house_cap, "Choza < Casa en capacidad")
	assert_lt(house_cap, stone_cap, "Casa < Casa de Piedra en capacidad")

func test_worker_buildings_have_job_type():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		if data.get("workers", 0) > 0:
			assert_true(data.has("job_type"),
				"Edificio '%s' con workers > 0 debe tener job_type" % btype)

func test_crafter_buildings_have_recipe():
	# Sawmill, charcoal_kiln, smokehouse, smelter, blacksmith, mill, bakery, tannery
	var crafter_buildings: Array = [
		"sawmill", "charcoal_kiln", "smokehouse", "smelter",
		"blacksmith", "mill", "bakery", "tannery"
	]
	for btype in crafter_buildings:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_true(data.has("input"), "'%s' debe tener 'input'" % btype)
		assert_true(data.has("output"), "'%s' debe tener 'output'" % btype)
		assert_true(data.has("craft_time"), "'%s' debe tener 'craft_time'" % btype)

func test_crafter_buildings_have_supply():
	var crafter_buildings: Array = [
		"sawmill", "charcoal_kiln", "smokehouse", "smelter",
		"blacksmith", "mill", "bakery", "tannery"
	]
	for btype in crafter_buildings:
		var data: Dictionary = BuildingData3D.get_building(btype)
		assert_true(data.has("supply"), "'%s' debe tener 'supply'" % btype)
		assert_true(data.has("deliver_threshold"), "'%s' debe tener 'deliver_threshold'" % btype)

func test_wall_buildings_are_marked():
	var walls: Array = ["palisade", "palisade_post", "palisade_gate"]
	for w in walls:
		var data: Dictionary = BuildingData3D.get_building(w)
		assert_true(data.get("is_wall", false), "'%s' debe ser is_wall=true" % w)

func test_gate_is_marked():
	var gate_data: Dictionary = BuildingData3D.get_building("palisade_gate")
	assert_true(gate_data.get("is_gate", false), "Puerta debe tener is_gate=true")

func test_camp_has_no_cost():
	var camp_data: Dictionary = BuildingData3D.get_building("camp")
	assert_true(camp_data.get("cost", {}).is_empty(), "Camp no debería tener costo")

func test_get_buildable_excludes_camp():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_false("camp" in buildable, "Camp no debería ser construible por el jugador")
	assert_false("palisade_post" in buildable,
		"palisade_post no debería ser construible")

func test_get_buildable_includes_houses():
	var buildable: Array = BuildingData3D.get_buildable()
	assert_true("hut" in buildable, "Choza construible")
	assert_true("house" in buildable, "Casa construible")
	assert_true("stone_house" in buildable, "Casa de piedra construible")

func test_sawmill_recipe_correctness():
	var data: Dictionary = BuildingData3D.get_building("sawmill")
	var inp: Dictionary = data.get("input", {})
	var out: Dictionary = data.get("output", {})
	assert_eq(inp.get("wood", 0), 2, "Sawmill: input 2 wood")
	assert_eq(out.get("planks", 0), 3, "Sawmill: output 3 planks")
	assert_almost_eq(float(data.get("craft_time", 0)), 10.0, 0.01, "Sawmill craft_time=10s")

func test_smelter_has_multiple_recipes():
	var data: Dictionary = BuildingData3D.get_building("smelter")
	assert_true(data.has("recipes"), "Smelter debe tener 'recipes'")
	assert_eq(data.get("recipes", []).size(), 2, "Smelter tiene 2 recetas")

func test_smelter_recipes_have_input_output():
	var data: Dictionary = BuildingData3D.get_building("smelter")
	for recipe in data.get("recipes", []):
		assert_true(recipe.has("input"), "Receta debe tener 'input'")
		assert_true(recipe.has("output"), "Receta debe tener 'output'")
		assert_true(recipe.has("craft_time"), "Receta debe tener 'craft_time'")

func test_storage_buildings_have_high_capacity():
	var storehouse: Dictionary = BuildingData3D.get_building("storehouse")
	var granary: Dictionary = BuildingData3D.get_building("granary")
	assert_gte(storehouse.get("storage", {}).get("wood", 0), 100,
		"Storehouse: wood >= 100 de capacidad")
	assert_gte(granary.get("storage", {}).get("food", 0), 100,
		"Granary: food >= 100 de capacidad")


# ═══════════════════════════════════════════════════════════════════════════════
# BUILDING INSTANCE
# ═══════════════════════════════════════════════════════════════════════════════

func test_building_instance_creation():
	var b := BuildingInstance.new()
	b.type = "hut"
	b.position = Vector3(10, 0, 10)
	b.active = true
	b.stored = {"wood": 5, "food": 10}
	assert_eq(b.type, "hut")
	assert_true(b.active)
	assert_eq(b.stored.get("wood", 0), 5)

func test_building_instance_get_available():
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.stored = {"wood": 20}
	b.reserved_supply = {"wood": 5}
	assert_eq(b.get_available("wood"), 15,
		"Available = stored - reserved = 20 - 5 = 15")

func test_building_instance_get_available_clamped():
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.stored = {"wood": 3}
	b.reserved_supply = {"wood": 10}
	assert_eq(b.get_available("wood"), 0,
		"Available nunca es negativo (clamped a 0)")

func test_building_instance_get_available_missing_key():
	var b := BuildingInstance.new()
	b.type = "storehouse"
	b.stored = {}
	assert_eq(b.get_available("gold"), 0,
		"Recurso no existente → 0")

func test_building_instance_has_known_keys():
	var b := BuildingInstance.new()
	assert_true(b.has("type"), "has('type') = true")
	assert_true(b.has("stored"), "has('stored') = true")
	assert_true(b.has("workers"), "has('workers') = true")
	assert_true(b.has("occupants"), "has('occupants') = true")
	assert_false(b.has("nonexistent"), "has('nonexistent') = false")

func test_building_instance_is_empty():
	var b := BuildingInstance.new()
	assert_true(b.is_empty(), "Instancia sin type es vacía")
	b.type = "hut"
	assert_false(b.is_empty(), "Instancia con type no es vacía")

func test_building_instance_from_dict():
	var d: Dictionary = {
		"type": "sawmill",
		"position": Vector3(5, 0, 5),
		"active": true,
		"stored": {"planks": 10},
	}
	var b := BuildingInstance.from_dict(d)
	assert_eq(b.type, "sawmill", "from_dict: type correcto")
	assert_eq(b.stored.get("planks", 0), 10, "from_dict: stored correcto")

func test_building_instance_to_dict_roundtrip():
	var b := BuildingInstance.new()
	b.type = "camp"
	b.position = Vector3(1, 2, 3)
	b.active = true
	b.stored = {"wood": 10}
	var d: Dictionary = b.to_dict()
	assert_eq(d.get("type"), "camp")
	assert_true(d.has("position"))
	assert_eq(d.get("stored", {}).get("wood", 0), 10)


# ═══════════════════════════════════════════════════════════════════════════════
# CONSTRUCTION SITE
# ═══════════════════════════════════════════════════════════════════════════════

func test_construction_site_default():
	var s := ConstructionSite.new()
	assert_eq(s.type, "", "Default type vacío")
	assert_eq(s.construction_state, "delivering", "Default state=delivering")
	assert_almost_eq(s.build_progress, 0.0, 0.001, "Default progress=0")
	assert_true(s.is_empty(), "Sin type → is_empty = true")

func test_construction_site_has():
	var s := ConstructionSite.new()
	assert_true(s.has("type"), "has('type') = true")
	assert_true(s.has("builders"), "has('builders') = true")
	assert_true(s.has("haulers"), "has('haulers') = true")
	assert_true(s.has("build_progress"), "has('build_progress') = true")
	assert_false(s.has("magic_power"), "has('magic_power') = false")

func test_construction_site_needs_resources():
	var s := ConstructionSite.new()
	s.type = "hut"
	s.resources_needed = {"wood": 5}
	s.resources_delivered = {"wood": 2}
	s.resources_reserved = {"wood": 1}
	# still_needed = 5 - 2 - 1 = 2
	var still_needed: int = s.resources_needed["wood"] - s.resources_delivered.get("wood", 0) - s.resources_reserved.get("wood", 0)
	assert_eq(still_needed, 2, "Faltan 2 wood para completar")

func test_construction_site_all_resources_delivered():
	var s := ConstructionSite.new()
	s.type = "hut"
	s.resources_needed = {"wood": 5}
	s.resources_delivered = {"wood": 5}
	s.resources_reserved = {}
	var needs_more: bool = false
	for res in s.resources_needed:
		var still: int = s.resources_needed[res] - s.resources_delivered.get(res, 0) - s.resources_reserved.get(res, 0)
		if still > 0:
			needs_more = true
			break
	assert_false(needs_more, "No necesita más recursos")

func test_construction_site_from_dict():
	var d: Dictionary = {
		"type": "house",
		"construction_state": "building",
		"build_progress": 0.5,
		"resources_needed": {"wood": 10, "stone": 5},
		"resources_delivered": {"wood": 10, "stone": 5},
		"max_builders": 4,
	}
	var s := ConstructionSite.from_dict(d)
	assert_eq(s.type, "house")
	assert_eq(s.construction_state, "building")
	assert_almost_eq(s.build_progress, 0.5, 0.001)
	assert_eq(s.max_builders, 4)

func test_construction_site_to_dict():
	var s := ConstructionSite.new()
	s.type = "watchtower"
	s.construction_state = "delivering"
	s.build_progress = 0.3
	s.resources_needed = {"wood": 20, "stone": 15}
	var d: Dictionary = s.to_dict()
	assert_eq(d.get("type"), "watchtower")
	assert_eq(d.get("construction_state"), "delivering")
	assert_almost_eq(float(d.get("build_progress", 0.0)), 0.3, 0.001)

func test_construction_site_build_progress_tracking():
	var s := ConstructionSite.new()
	s.type = "hut"
	s.build_progress = 0.0
	# Simular ticks de construcción (BUILD_PROGRESS_PER_TICK = 0.05)
	var progress_per_tick: float = 0.05
	for _i in range(20):
		s.build_progress += progress_per_tick
	assert_almost_eq(s.build_progress, 1.0, 0.001, "20 ticks × 0.05 = 1.0 (completo)")

func test_construction_site_max_builders():
	var s := ConstructionSite.new()
	s.max_builders = 3
	s.builders = ["v1", "v2", "v3"]
	assert_false(s.builders.size() < s.max_builders,
		"Con 3/3 builders, no puede aceptar más")
	s.builders.append("v4")
	assert_true(s.builders.size() > s.max_builders,
		"4 builders excede max_builders=3")

func test_construction_multiple_resource_types():
	var s := ConstructionSite.new()
	s.type = "house"
	s.resources_needed = {"wood": 10, "stone": 5}
	s.resources_delivered = {"wood": 8, "stone": 3}
	s.resources_reserved = {}

	var all_delivered: bool = true
	for res in s.resources_needed:
		var still: int = s.resources_needed[res] - s.resources_delivered.get(res, 0)
		if still > 0:
			all_delivered = false
			break
	assert_false(all_delivered, "No se han entregado todos los recursos (wood 8/10, stone 3/5)")
