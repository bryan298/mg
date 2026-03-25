extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: Villager3D — Enums de Estado, constantes, skills, inventario
# ═══════════════════════════════════════════════════════════════════════════════

# ── Enum State ───────────────────────────────────────────────────────────────

func test_state_enum_has_idle():
	assert_eq(Villager3D.State.IDLE, 0)

func test_state_enum_covers_all_work_types():
	var work_states: Array = [
		"LUMBERJACK_SEARCH", "LUMBERJACK_WALK", "LUMBERJACK_CHOP", "LUMBERJACK_RETURN",
		"FORAGER_SEARCH", "FORAGER_WALK", "FORAGER_GATHER", "FORAGER_RETURN",
		"FARMER_SEARCH", "FARMER_WALK", "FARMER_WORK", "FARMER_RETURN",
		"MINER_SEARCH", "MINER_WALK", "MINER_MINE", "MINER_RETURN",
	]
	var keys: Array = Villager3D.State.keys()
	for ws in work_states:
		assert_has(keys, ws, "State enum debe tener %s" % ws)

func test_state_enum_has_survival_states():
	var survival_states: Array = [
		"EATING", "DRINKING", "SLEEPING", "EXHAUSTED", "RESTING_SIT",
		"FETCHING_WATER", "CARRYING_WATER", "FETCHING_FOOD",
	]
	var keys: Array = Villager3D.State.keys()
	for ss in survival_states:
		assert_has(keys, ss, "State enum debe tener %s" % ss)

func test_state_enum_has_combat_states():
	var combat_states: Array = [
		"FLEEING_WOLF", "HIDING",
		"MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
		"MILITIA_FIGHTING", "MILITIA_RETREATING",
	]
	var keys: Array = Villager3D.State.keys()
	for cs in combat_states:
		assert_has(keys, cs, "State enum debe tener %s" % cs)

func test_state_enum_has_construction():
	var keys: Array = Villager3D.State.keys()
	assert_has(keys, "HAULING_TO_SITE")
	assert_has(keys, "CONSTRUCTING")

func test_state_enum_has_watchman():
	var keys: Array = Villager3D.State.keys()
	assert_has(keys, "WATCHMAN_CLIMBING")
	assert_has(keys, "WATCHMAN_GUARDING")

func test_state_enum_has_crafter():
	var keys: Array = Villager3D.State.keys()
	assert_has(keys, "CRAFT_FETCHING")
	assert_has(keys, "CRAFT_WORKING")

func test_state_enum_has_hunter():
	var keys: Array = Villager3D.State.keys()
	assert_has(keys, "HUNTER_SEARCH")
	assert_has(keys, "HUNTER_WALK")
	assert_has(keys, "HUNTER_HUNT")
	assert_has(keys, "HUNTER_RETURN")

func test_all_states_are_unique():
	var values = Villager3D.State.values()
	var unique := {}
	for v in values:
		assert_false(unique.has(v), "State value %d está duplicado" % v)
		unique[v] = true

# ── Constantes ───────────────────────────────────────────────────────────────

func test_base_speed_positive():
	assert_gt(Villager3D.BASE_SPEED, 0.0)

func test_road_speed_multiplier_greater_than_one():
	assert_gt(Villager3D.ROAD_SPEED_MULT, 1.0, "Camino debe acelerar al aldeano")

func test_arrival_distance_reasonable():
	assert_gt(Villager3D.ARRIVAL_DIST, 0.0)
	assert_lt(Villager3D.ARRIVAL_DIST, 5.0, "ARRIVAL_DIST debe ser < 5 metros")

func test_wolf_detect_range_positive():
	assert_gt(Villager3D.WOLF_DETECT_RANGE, 0.0)

func test_chop_duration_positive():
	assert_gt(Villager3D.CHOP_DURATION, 0.0)

# ── Skill system (estático) ──────────────────────────────────────────────────

func _make_villager() -> Villager3D:
	var v := Villager3D.new()
	v.villager_name = "TestVillager"
	v.skills = {}
	return v

func test_gain_skill_xp_returns_bonus():
	var v = _make_villager()
	var bonus: float = v.gain_skill_xp("lumberjack", 5.0)
	assert_gt(bonus, 1.0, "Con XP debes tener bonus > 1.0")
	v.free()

func test_skill_speed_bonus_starts_at_one():
	var v = _make_villager()
	var bonus: float = v.get_skill_speed_bonus("miner")
	assert_eq(bonus, 1.0, "Sin XP el bonus debe ser 1.0")
	v.free()

func test_skill_speed_bonus_caps_at_1_20():
	var v = _make_villager()
	v.skills["test"] = 10000.0
	var bonus: float = v.get_skill_speed_bonus("test")
	assert_lte(bonus, 1.20, "Bonus no debe superar 1.20 (20%%)")
	v.free()

func test_skill_level_starts_at_zero():
	var v = _make_villager()
	assert_eq(v.get_skill_level("farmer"), 0)
	v.free()

func test_skill_level_increases_with_xp():
	var v = _make_villager()
	v.skills["farmer"] = 30.0
	assert_eq(v.get_skill_level("farmer"), 3, "30 XP / 10 = nivel 3")
	v.free()

# ── Inventario ───────────────────────────────────────────────────────────────

func test_new_villager_empty_inventory():
	var v = _make_villager()
	assert_eq(v.inventory, {})
	v.free()

func test_max_carry_default():
	var v = _make_villager()
	assert_eq(v.max_carry, 5)
	v.free()

# ── Estado inicial ───────────────────────────────────────────────────────────

func test_initial_state_is_idle():
	var v = _make_villager()
	assert_eq(v.state, Villager3D.State.IDLE)
	v.free()

func test_initial_job_is_idle():
	var v = _make_villager()
	assert_eq(v.job, "idle")
	v.free()

func test_initial_alive():
	var v = _make_villager()
	assert_true(v.is_alive)
	v.free()

func test_initial_not_militia():
	var v = _make_villager()
	assert_false(v.is_militia)
	v.free()

func test_initial_weapon():
	var v = _make_villager()
	assert_eq(v.weapon, "fists")
	v.free()

# ── Serialización ────────────────────────────────────────────────────────────

func test_serialize_contains_required_keys():
	var v = _make_villager()
	add_child_autoqfree(v)
	v.global_position = Vector3(10, 5, 20)
	v.home_pos = Vector3(5, 0, 5)
	v.job = "lumberjack"
	v.skills = {"lumberjack": 15.0}
	v.inventory = {"wood": 3}
	v.gender = "female"

	var data: Dictionary = v.serialize()
	assert_has(data, "name")
	assert_has(data, "gender")
	assert_has(data, "position")
	assert_has(data, "home_pos")
	assert_has(data, "job")
	assert_has(data, "skills")
	assert_has(data, "inventory")
	assert_has(data, "state")
	assert_has(data, "needs")
	assert_has(data, "is_militia")
	assert_has(data, "weapon")
	assert_has(data, "armor")

	assert_eq(data["name"], "TestVillager")
	assert_eq(data["gender"], "female")
	assert_eq(data["job"], "lumberjack")
	assert_eq(data["inventory"].get("wood", 0), 3)

func test_serialize_needs_subdict():
	var v = _make_villager()
	add_child_autoqfree(v)
	var data: Dictionary = v.serialize()
	var needs: Dictionary = data.get("needs", {})
	assert_has(needs, "hunger")
	assert_has(needs, "thirst")
	assert_has(needs, "energy")
	assert_has(needs, "health")
	assert_has(needs, "happiness")
	assert_has(needs, "warmth")
	assert_has(needs, "age")
	assert_has(needs, "is_alive")
	assert_has(needs, "is_sick")
	assert_has(needs, "villager_trait")
	assert_has(needs, "cause_of_death")

func test_serialize_position_format():
	var v = _make_villager()
	add_child_autoqfree(v)
	v.global_position = Vector3(100, 5, 200)
	var data: Dictionary = v.serialize()
	var pos: Dictionary = data["position"]
	assert_almost_eq(float(pos["x"]), 100.0, 0.1)
	assert_almost_eq(float(pos["z"]), 200.0, 0.1)

# ── Bed/Work schedule ────────────────────────────────────────────────────────

func test_has_home_wood_returns_false_without_home():
	var v = _make_villager()
	v.home_ref = null
	assert_false(v.has_home_wood())
	v.free()
