extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: VillageData — Datos de aldea, serialización, señales
# ═══════════════════════════════════════════════════════════════════════════════

# ── Creación ─────────────────────────────────────────────────────────────────

func test_default_values():
	var vd := VillageData.new()
	assert_eq(vd.village_id, "player")
	assert_eq(vd.village_name, "Tu Aldea")
	assert_true(vd.is_player)
	assert_eq(vd.island_id, 0)
	assert_eq(vd.population, 0)
	assert_eq(vd.max_population, 0)
	assert_eq(vd.villagers_died, 0)
	assert_eq(vd.center_position, Vector3.ZERO)
	assert_almost_eq(vd.territory_radius, 80.0, 0.01)

func test_resources_have_all_basic_types():
	var vd := VillageData.new()
	assert_has(vd.resources, "wood")
	assert_has(vd.resources, "stone")
	assert_has(vd.resources, "gold")
	assert_has(vd.resources, "food")
	assert_has(vd.resources, "berries")
	assert_has(vd.resources, "water")

func test_all_resources_start_at_zero():
	var vd := VillageData.new()
	for key in vd.resources:
		assert_eq(vd.resources[key], 0, "%s debe empezar en 0" % key)

# ── update_population() ─────────────────────────────────────────────────────

func test_update_population():
	var vd := VillageData.new()
	vd.update_population(5, 10)
	assert_eq(vd.population, 5)
	assert_eq(vd.max_population, 10)

func test_update_population_emits_signal():
	var vd := VillageData.new()
	watch_signals(vd)
	vd.update_population(3, 8)
	assert_signal_emitted(vd, "population_changed")

# ── update_resources() ───────────────────────────────────────────────────────

func test_update_resources():
	var vd := VillageData.new()
	var new_res: Dictionary = {"wood": 50, "stone": 30, "gold": 0, "food": 20, "berries": 5, "water": 10}
	vd.update_resources(new_res)
	assert_eq(vd.resources.get("wood", 0), 50)
	assert_eq(vd.resources.get("food", 0), 20)

func test_update_resources_emits_signal():
	var vd := VillageData.new()
	watch_signals(vd)
	vd.update_resources({"wood": 10})
	assert_signal_emitted(vd, "resources_changed")

# ── register_death() ────────────────────────────────────────────────────────

func test_register_death():
	var vd := VillageData.new()
	assert_eq(vd.villagers_died, 0)
	vd.register_death()
	assert_eq(vd.villagers_died, 1)
	vd.register_death()
	assert_eq(vd.villagers_died, 2)

# ── Serialización ────────────────────────────────────────────────────────────

func test_serialize_roundtrip():
	var vd := VillageData.new()
	vd.village_id = "ai_1"
	vd.village_name = "Aldea Rival"
	vd.is_player = false
	vd.island_id = 2
	vd.resources = {"wood": 100, "stone": 50, "gold": 10, "food": 30, "berries": 0, "water": 20}
	vd.population = 8
	vd.max_population = 12
	vd.villagers_died = 3
	vd.center_position = Vector3(100, 5, 200)
	vd.territory_radius = 120.0

	var data: Dictionary = vd.serialize()
	var restored := VillageData.new()
	restored.deserialize(data)

	assert_eq(restored.village_id, "ai_1")
	assert_eq(restored.village_name, "Aldea Rival")
	assert_false(restored.is_player)
	assert_eq(restored.island_id, 2)
	assert_eq(restored.resources.get("wood", 0), 100)
	assert_eq(restored.resources.get("stone", 0), 50)
	assert_eq(restored.population, 8)
	assert_eq(restored.max_population, 12)
	assert_eq(restored.villagers_died, 3)
	assert_almost_eq(restored.center_position.x, 100.0, 0.01)
	assert_almost_eq(restored.center_position.z, 200.0, 0.01)
	assert_almost_eq(restored.territory_radius, 120.0, 0.01)

func test_deserialize_adds_water_if_missing():
	var vd := VillageData.new()
	var data: Dictionary = {
		"resources": {"wood": 10, "stone": 5, "gold": 0, "food": 0, "berries": 0}
	}
	vd.deserialize(data)
	assert_has(vd.resources, "water", "deserialize debe añadir 'water' si falta")
	assert_eq(vd.resources["water"], 0)

func test_deserialize_with_empty_data():
	var vd := VillageData.new()
	vd.deserialize({})
	assert_eq(vd.village_id, "player")
	assert_eq(vd.population, 0)
	assert_has(vd.resources, "water")

func test_serialize_includes_all_keys():
	var vd := VillageData.new()
	var data: Dictionary = vd.serialize()
	assert_has(data, "village_id")
	assert_has(data, "village_name")
	assert_has(data, "is_player")
	assert_has(data, "island_id")
	assert_has(data, "resources")
	assert_has(data, "population")
	assert_has(data, "max_population")
	assert_has(data, "villagers_died")
	assert_has(data, "center_position")
	assert_has(data, "territory_radius")

func test_serialize_center_position_format():
	var vd := VillageData.new()
	vd.center_position = Vector3(1, 2, 3)
	var data: Dictionary = vd.serialize()
	var cp: Dictionary = data.get("center_position", {})
	assert_eq(cp.get("x", 0), 1.0)
	assert_eq(cp.get("y", 0), 2.0)
	assert_eq(cp.get("z", 0), 3.0)
