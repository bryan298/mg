extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: BuildingInstance — Instancias de edificios, stored, serialización
# ═══════════════════════════════════════════════════════════════════════════════

# ── Creación básica ──────────────────────────────────────────────────────────

func test_new_building_instance_is_empty():
	var b := BuildingInstance.new()
	assert_true(b.is_empty(), "BuildingInstance nuevo sin tipo debe ser is_empty()")

func test_building_with_type_is_not_empty():
	var b := BuildingInstance.new()
	b.type = "house"
	assert_false(b.is_empty())

func test_default_values():
	var b := BuildingInstance.new()
	assert_eq(b.type, "")
	assert_eq(b.position, Vector3.ZERO)
	assert_true(b.active)
	assert_eq(b.stored, {})
	assert_eq(b.workers, [])
	assert_eq(b.occupants, [])
	assert_eq(b.rotation_y, 0.0)
	assert_eq(b.wall_hp, -1)
	assert_eq(b.max_workers_override, -1)
	assert_eq(b.housing_total, 0)
	assert_false(b.night_guard)

# ── from_dict / to_dict (Serialización) ─────────────────────────────────────

func test_from_dict_roundtrip():
	var original := BuildingInstance.new()
	original.type = "sawmill"
	original.position = Vector3(10, 5, 20)
	original.active = true
	original.stored = {"wood": 5, "planks": 3}
	original.rotation_y = 1.57
	original.housing_total = 0
	original.night_guard = false

	var d: Dictionary = original.to_dict()
	var restored := BuildingInstance.from_dict(d)

	assert_eq(restored.type, "sawmill")
	assert_eq(restored.position, Vector3(10, 5, 20))
	assert_true(restored.active)
	assert_eq(restored.stored.get("wood", 0), 5)
	assert_eq(restored.stored.get("planks", 0), 3)
	assert_almost_eq(restored.rotation_y, 1.57, 0.01)

func test_from_dict_with_defaults():
	var b := BuildingInstance.from_dict({})
	assert_eq(b.type, "")
	assert_true(b.active)
	assert_eq(b.position, Vector3.ZERO)

func test_to_dict_contains_all_keys():
	var b := BuildingInstance.new()
	b.type = "house"
	var d: Dictionary = b.to_dict()
	assert_has(d, "type")
	assert_has(d, "position")
	assert_has(d, "data")
	assert_has(d, "active")
	assert_has(d, "stored")
	assert_has(d, "workers")
	assert_has(d, "occupants")
	assert_has(d, "rotation_y")
	assert_has(d, "wall_hp")
	assert_has(d, "housing_total")
	assert_has(d, "night_guard")
	assert_has(d, "work_center")

# ── has() ────────────────────────────────────────────────────────────────────

func test_has_standard_properties():
	var b := BuildingInstance.new()
	assert_true(b.has("type"))
	assert_true(b.has("position"))
	assert_true(b.has("data"))
	assert_true(b.has("active"))
	assert_true(b.has("stored"))
	assert_true(b.has("workers"))
	assert_true(b.has("occupants"))
	assert_true(b.has("node"))
	assert_true(b.has("housing_total"))
	assert_true(b.has("night_guard"))
	assert_true(b.has("work_center"))

func test_has_wall_hp_conditional():
	var b := BuildingInstance.new()
	assert_false(b.has("wall_hp"), "wall_hp=-1 debe retornar false")
	b.wall_hp = 80
	assert_true(b.has("wall_hp"), "wall_hp=80 debe retornar true")

func test_has_max_workers_override_conditional():
	var b := BuildingInstance.new()
	assert_false(b.has("max_workers_override"), "override=-1 debe retornar false")
	b.max_workers_override = 2
	assert_true(b.has("max_workers_override"), "override=2 debe retornar true")

func test_has_unknown_key_returns_false():
	var b := BuildingInstance.new()
	assert_false(b.has("banana"))
	assert_false(b.has("magic_power"))

# ── Wall HP para edificios de defensa ────────────────────────────────────────

func test_wall_building_with_hp():
	var b := BuildingInstance.new()
	b.type = "palisade"
	b.wall_hp = 80
	assert_true(b.has("wall_hp"))
	assert_eq(b.wall_hp, 80)

func test_non_wall_building_no_hp():
	var b := BuildingInstance.new()
	b.type = "house"
	assert_false(b.has("wall_hp"))
