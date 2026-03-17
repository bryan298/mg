extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_construction_site.gd — Tests del sistema de construcción
##  ConstructionSite tipado, fases, serialización
## ═══════════════════════════════════════════════════════════


# ═══ DEFAULTS ═══

func test_default_state_is_delivering() -> void:
	var site := ConstructionSite.new()
	assert_eq(site.construction_state, "delivering")


func test_default_progress_is_zero() -> void:
	var site := ConstructionSite.new()
	assert_eq(site.build_progress, 0.0)


func test_default_max_builders_is_3() -> void:
	var site := ConstructionSite.new()
	assert_eq(site.max_builders, 3)


func test_empty_site_is_empty() -> void:
	var site := ConstructionSite.new()
	assert_true(site.is_empty(), "Site sin tipo debe ser vacío")


func test_site_with_type_not_empty() -> void:
	var site := ConstructionSite.new()
	site.type = "house"
	assert_false(site.is_empty(), "Site con tipo NO debe ser vacío")


# ═══ FROM_DICT ═══

func test_from_dict_basic() -> void:
	var d: Dictionary = {
		"type": "storehouse",
		"position": Vector3(50, 0, 30),
		"construction_state": "building",
		"build_progress": 0.75,
		"resources_needed": {"wood": 10, "stone": 5},
		"resources_delivered": {"wood": 10, "stone": 5},
	}
	var site := ConstructionSite.from_dict(d)
	assert_eq(site.type, "storehouse")
	assert_eq(site.position, Vector3(50, 0, 30))
	assert_eq(site.construction_state, "building")
	assert_eq(site.build_progress, 0.75)
	assert_eq(site.resources_needed["wood"], 10)


func test_from_dict_defaults() -> void:
	var site := ConstructionSite.from_dict({})
	assert_eq(site.type, "")
	assert_eq(site.construction_state, "delivering")
	assert_eq(site.build_progress, 0.0)
	assert_eq(site.max_builders, 3)


func test_from_dict_plot_data() -> void:
	var d: Dictionary = {
		"type": "house",
		"is_plot": true,
		"housing_total": 6,
		"plot_data": {"corners": [], "size": 10},
	}
	var site := ConstructionSite.from_dict(d)
	assert_true(site.is_plot)
	assert_eq(site.housing_total, 6)
	assert_eq(site.plot_data["size"], 10)


# ═══ TO_DICT ROUNDTRIP ═══

func test_to_dict_roundtrip() -> void:
	var site := ConstructionSite.new()
	site.type = "granary"
	site.position = Vector3(10, 5, 20)
	site.construction_state = "building"
	site.build_progress = 0.5
	site.resources_needed = {"wood": 8}
	site.resources_delivered = {"wood": 4}
	site.max_builders = 5

	var d: Dictionary = site.to_dict()
	var restored := ConstructionSite.from_dict(d)
	assert_eq(restored.type, "granary")
	assert_eq(restored.construction_state, "building")
	assert_eq(restored.build_progress, 0.5)
	assert_eq(restored.max_builders, 5)
	assert_eq(restored.resources_needed["wood"], 8)
	assert_eq(restored.resources_delivered["wood"], 4)


# ═══ HAS ═══

func test_has_known_keys() -> void:
	var site := ConstructionSite.new()
	assert_true(site.has("type"))
	assert_true(site.has("position"))
	assert_true(site.has("construction_state"))
	assert_true(site.has("build_progress"))
	assert_true(site.has("resources_needed"))
	assert_true(site.has("builders"))
	assert_true(site.has("haulers"))
	assert_true(site.has("is_plot"))


func test_has_unknown_key() -> void:
	var site := ConstructionSite.new()
	assert_false(site.has("magic_power"))
	assert_false(site.has("alien_tech"))


# ═══ RESOURCE TRACKING ═══

func test_resources_delivered_tracks_progress() -> void:
	var site := ConstructionSite.new()
	site.resources_needed = {"wood": 10, "stone": 5}
	site.resources_delivered = {"wood": 0, "stone": 0}

	# Simular entrega
	site.resources_delivered["wood"] = 10
	site.resources_delivered["stone"] = 5

	var all_delivered: bool = true
	for res in site.resources_needed:
		if site.resources_delivered.get(res, 0) < site.resources_needed[res]:
			all_delivered = false
	assert_true(all_delivered, "Todos los recursos deben estar entregados")


func test_resources_reserved_default_zero() -> void:
	var site := ConstructionSite.new()
	site.resources_needed = {"wood": 5}
	site.resources_reserved = {"wood": 0}
	assert_eq(site.resources_reserved["wood"], 0)
