extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: ConstructionSite — Sitios de construcción, fases, recursos
# ═══════════════════════════════════════════════════════════════════════════════

# ── Creación ─────────────────────────────────────────────────────────────────

func test_new_site_defaults():
	var s := ConstructionSite.new()
	assert_eq(s.type, "")
	assert_eq(s.construction_state, "delivering")
	assert_eq(s.build_progress, 0.0)
	assert_eq(s.max_builders, 3)
	assert_false(s.is_plot)
	assert_eq(s.housing_total, 0)
	assert_true(s.is_empty())

func test_site_with_type_is_not_empty():
	var s := ConstructionSite.new()
	s.type = "house"
	assert_false(s.is_empty())

# ── from_dict / to_dict ─────────────────────────────────────────────────────

func test_from_dict_roundtrip():
	var original := ConstructionSite.new()
	original.type = "sawmill"
	original.position = Vector3(50, 3, 80)
	original.construction_state = "building"
	original.resources_needed = {"wood": 15, "stone": 5}
	original.resources_delivered = {"wood": 10, "stone": 5}
	original.build_progress = 0.45
	original.max_builders = 2
	original.is_plot = false

	var d: Dictionary = original.to_dict()
	var restored := ConstructionSite.from_dict(d)

	assert_eq(restored.type, "sawmill")
	assert_eq(restored.position, Vector3(50, 3, 80))
	assert_eq(restored.construction_state, "building")
	assert_eq(restored.resources_needed.get("wood", 0), 15)
	assert_eq(restored.resources_delivered.get("wood", 0), 10)
	assert_almost_eq(restored.build_progress, 0.45, 0.001)
	assert_eq(restored.max_builders, 2)

func test_from_dict_defaults():
	var s := ConstructionSite.from_dict({})
	assert_eq(s.type, "")
	assert_eq(s.construction_state, "delivering")
	assert_eq(s.build_progress, 0.0)
	assert_eq(s.max_builders, 3)

# ── has() ────────────────────────────────────────────────────────────────────

func test_has_known_properties():
	var s := ConstructionSite.new()
	assert_true(s.has("type"))
	assert_true(s.has("position"))
	assert_true(s.has("construction_state"))
	assert_true(s.has("resources_needed"))
	assert_true(s.has("resources_delivered"))
	assert_true(s.has("resources_reserved"))
	assert_true(s.has("build_progress"))
	assert_true(s.has("builders"))
	assert_true(s.has("haulers"))
	assert_true(s.has("max_builders"))
	assert_true(s.has("is_plot"))
	assert_true(s.has("plot_data"))
	assert_true(s.has("housing_total"))

func test_has_unknown_returns_false():
	var s := ConstructionSite.new()
	assert_false(s.has("unknown_key"))
	assert_false(s.has("magic"))

# ── Estados de construcción ──────────────────────────────────────────────────

func test_initial_state_is_delivering():
	var s := ConstructionSite.new()
	s.type = "house"
	assert_eq(s.construction_state, "delivering")

func test_state_transitions_to_building():
	var s := ConstructionSite.new()
	s.type = "house"
	s.construction_state = "building"
	assert_eq(s.construction_state, "building")

func test_state_transitions_to_complete():
	var s := ConstructionSite.new()
	s.type = "house"
	s.construction_state = "complete"
	assert_eq(s.construction_state, "complete")

func test_state_can_be_cancelled():
	var s := ConstructionSite.new()
	s.type = "house"
	s.construction_state = "cancelled"
	assert_eq(s.construction_state, "cancelled")

# ── Progreso de construcción ─────────────────────────────────────────────────

func test_progress_starts_at_zero():
	var s := ConstructionSite.new()
	assert_eq(s.build_progress, 0.0)

func test_progress_can_be_incremented():
	var s := ConstructionSite.new()
	s.build_progress = 0.5
	assert_almost_eq(s.build_progress, 0.5, 0.001)

func test_progress_maxes_at_one():
	var s := ConstructionSite.new()
	s.build_progress = clampf(1.5, 0.0, 1.0)
	assert_almost_eq(s.build_progress, 1.0, 0.001)

# ── Recursos necesarios vs entregados ────────────────────────────────────────

func test_resource_delivery_tracking():
	var s := ConstructionSite.new()
	s.type = "house"
	s.resources_needed = {"wood": 10, "stone": 5}
	s.resources_delivered = {"wood": 0, "stone": 0}

	s.resources_delivered["wood"] = 3
	assert_eq(s.resources_delivered["wood"], 3)
	assert_eq(s.resources_delivered["stone"], 0)

func test_all_resources_delivered_check():
	var s := ConstructionSite.new()
	s.resources_needed = {"wood": 10, "stone": 5}
	s.resources_delivered = {"wood": 10, "stone": 5}

	var all_done: bool = true
	for res in s.resources_needed:
		if s.resources_delivered.get(res, 0) < s.resources_needed[res]:
			all_done = false
			break
	assert_true(all_done, "Cuando todos entregados == necesarios, all_done debe ser true")

func test_partial_resources_not_complete():
	var s := ConstructionSite.new()
	s.resources_needed = {"wood": 10, "stone": 5}
	s.resources_delivered = {"wood": 10, "stone": 3}

	var all_done: bool = true
	for res in s.resources_needed:
		if s.resources_delivered.get(res, 0) < s.resources_needed[res]:
			all_done = false
			break
	assert_false(all_done, "Con stone 3/5, no debe estar completo")

# ── Reserved resources ───────────────────────────────────────────────────────

func test_resource_reservation():
	var s := ConstructionSite.new()
	s.resources_reserved = {"wood": 0, "stone": 0}
	s.resources_reserved["wood"] = 5
	assert_eq(s.resources_reserved["wood"], 5)

func test_reserved_plus_delivered_vs_needed():
	var s := ConstructionSite.new()
	s.resources_needed = {"wood": 10}
	s.resources_delivered = {"wood": 3}
	s.resources_reserved = {"wood": 4}
	var still_needed: int = s.resources_needed["wood"] - s.resources_delivered["wood"] - s.resources_reserved["wood"]
	assert_eq(still_needed, 3, "10 - 3 - 4 = 3 aún necesarios")

# ── Plot de casa ─────────────────────────────────────────────────────────────

func test_plot_construction_site():
	var s := ConstructionSite.new()
	s.type = "house"
	s.is_plot = true
	s.plot_data = {"fence_points": [], "house_pos": Vector3(10, 0, 10)}
	s.housing_total = 6
	assert_true(s.is_plot)
	assert_eq(s.housing_total, 6)
	assert_false(s.plot_data.is_empty())
