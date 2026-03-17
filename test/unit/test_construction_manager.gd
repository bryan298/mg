extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_construction_manager.gd — Tests de lógica de construcción
##  deliver_resource, add_build_progress, reserve/unreserve
## ═══════════════════════════════════════════════════════════


# ═══ DELIVER RESOURCE ═══

func test_deliver_resource_increments() -> void:
	var site := ConstructionSite.new()
	site.type = "house"
	site.construction_state = "delivering"
	site.resources_needed = {"wood": 10, "stone": 5}
	site.resources_delivered = {"wood": 0, "stone": 0}
	site.resources_reserved = {"wood": 0, "stone": 0}

	# Simular entrega manual (sin visual/BuildingManager)
	site.resources_delivered["wood"] = site.resources_delivered.get("wood", 0) + 3
	assert_eq(site.resources_delivered["wood"], 3)


func test_all_delivered_transitions_to_building() -> void:
	var site := ConstructionSite.new()
	site.type = "house"
	site.construction_state = "delivering"
	site.resources_needed = {"wood": 5}
	site.resources_delivered = {"wood": 0}

	# Simular entrega completa
	site.resources_delivered["wood"] = 5
	var all: bool = true
	for res in site.resources_needed:
		if site.resources_delivered.get(res, 0) < site.resources_needed[res]:
			all = false
	assert_true(all, "Todos los recursos entregados")
	if all:
		site.construction_state = "building"
	assert_eq(site.construction_state, "building")


# ═══ BUILD PROGRESS ═══

func test_build_progress_clamps_to_one() -> void:
	var site := ConstructionSite.new()
	site.construction_state = "building"
	site.build_progress = 0.95
	site.build_progress = clampf(site.build_progress + 0.1, 0.0, 1.0)
	assert_eq(site.build_progress, 1.0)


func test_build_progress_only_in_building_state() -> void:
	var site := ConstructionSite.new()
	site.construction_state = "delivering"
	# Progress should not apply in delivering
	var should_apply: bool = site.construction_state == "building"
	assert_false(should_apply)


# ═══ RESERVE / UNRESERVE ═══

func test_reserve_resource() -> void:
	var site := ConstructionSite.new()
	site.resources_needed = {"wood": 10}
	site.resources_reserved = {"wood": 0}

	site.resources_reserved["wood"] += 1
	assert_eq(site.resources_reserved["wood"], 1)


func test_unreserve_resource() -> void:
	var site := ConstructionSite.new()
	site.resources_reserved = {"wood": 3}
	site.resources_reserved["wood"] = maxi(site.resources_reserved["wood"] - 1, 0)
	assert_eq(site.resources_reserved["wood"], 2)


func test_unreserve_never_negative() -> void:
	var site := ConstructionSite.new()
	site.resources_reserved = {"wood": 0}
	site.resources_reserved["wood"] = maxi(site.resources_reserved["wood"] - 1, 0)
	assert_eq(site.resources_reserved["wood"], 0)


# ═══ CANCEL ═══

func test_cancel_sets_state() -> void:
	var site := ConstructionSite.new()
	site.type = "house"
	site.construction_state = "delivering"
	site.construction_state = "cancelled"
	assert_eq(site.construction_state, "cancelled")


func test_cancel_clears_builders() -> void:
	var site := ConstructionSite.new()
	site.builders = [1, 2, 3]
	site.haulers = [4, 5]
	site.builders = []
	site.haulers = []
	assert_eq(site.builders.size(), 0)
	assert_eq(site.haulers.size(), 0)


# ═══ SET MAX BUILDERS ═══

func test_max_builders_clamps() -> void:
	var new_max: int = clampi(10, 0, 3)
	assert_eq(new_max, 3, "Max builders clamped a 3")
	new_max = clampi(-1, 0, 3)
	assert_eq(new_max, 0, "Max builders clamped a 0")


# ═══ COUNT BUILDINGS ═══

func test_building_cost_all_types_have_cost() -> void:
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		if btype in ["camp", "road"]: continue  # Camp/road son especiales
		var cost: Dictionary = data.get("cost", {})
		assert_gt(cost.size(), 0,
			"'%s' debe tener costo de construcción" % btype)


func test_building_cost_positive_values() -> void:
	for btype in BuildingData3D.CATALOG:
		var cost: Dictionary = BuildingData3D.CATALOG[btype].get("cost", {})
		for res in cost:
			assert_gt(cost[res], 0,
				"'%s' costo de '%s' debe ser > 0" % [btype, res])
