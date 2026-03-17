extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_building_queries.gd — Tests de consultas de edificios
##  BuildingQueries: nearest, housing cap, well, built types
## ═══════════════════════════════════════════════════════════

const MockBMScript = preload("res://test/helpers/mock_building_manager.gd")

var _mock_bm: Node3D
var _queries: RefCounted


func before_each() -> void:
	_mock_bm = Node3D.new()
	_mock_bm.set_script(MockBMScript)
	add_child_autofree(_mock_bm)

	var QueriesScript = load("res://scripts/buildings/BuildingQueries.gd")
	_queries = QueriesScript.new(_mock_bm)


func _make_building(btype: String, pos: Vector3, active: bool = true) -> BuildingInstance:
	var b := BuildingInstance.new()
	b.type = btype
	b.position = pos
	b.active = active
	b.data = BuildingData3D.CATALOG.get(btype, {})
	b.stored = {}
	_mock_bm.placed_buildings.append(b)
	if not _mock_bm._buildings_by_type.has(btype):
		_mock_bm._buildings_by_type[btype] = []
	_mock_bm._buildings_by_type[btype].append(b)
	return b


# ═══ GET NEAREST ═══

func test_nearest_building_single() -> void:
	_make_building("storehouse", Vector3(10, 0, 10))
	var result = _queries.get_nearest_building(Vector3(0, 0, 0))
	assert_not_null(result)
	assert_eq(result.type, "storehouse")


func test_nearest_building_picks_closest() -> void:
	_make_building("storehouse", Vector3(50, 0, 50))
	_make_building("granary", Vector3(10, 0, 10))
	var result = _queries.get_nearest_building(Vector3(0, 0, 0))
	assert_eq(result.type, "granary", "Granary está más cerca")


func test_nearest_building_by_type() -> void:
	_make_building("storehouse", Vector3(10, 0, 10))
	_make_building("granary", Vector3(50, 0, 50))
	var result = _queries.get_nearest_building(Vector3(0, 0, 0), "granary")
	assert_eq(result.type, "granary")


func test_nearest_building_skips_inactive() -> void:
	_make_building("storehouse", Vector3(5, 0, 5), false)
	_make_building("granary", Vector3(50, 0, 50))
	var result = _queries.get_nearest_building(Vector3(0, 0, 0))
	assert_eq(result.type, "granary", "Debe ignorar edificios inactivos")


func test_nearest_returns_null_empty() -> void:
	var result = _queries.get_nearest_building(Vector3(0, 0, 0))
	assert_null(result)


# ═══ HAS WELL ═══

func test_has_well_true() -> void:
	_make_building("well", Vector3(10, 0, 10))
	assert_true(_queries.has_well())


func test_has_well_false_empty() -> void:
	assert_false(_queries.has_well())


func test_has_well_false_inactive() -> void:
	_make_building("well", Vector3(10, 0, 10), false)
	assert_false(_queries.has_well(), "Pozo inactivo = no hay pozo")


func test_get_well_pos() -> void:
	_make_building("well", Vector3(25, 0, 30))
	assert_eq(_queries.get_well_pos(), Vector3(25, 0, 30))


func test_get_well_pos_none() -> void:
	assert_eq(_queries.get_well_pos(), Vector3.ZERO)


# ═══ HOUSING CAP ═══

func test_housing_cap_single_hut() -> void:
	_make_building("hut", Vector3(0, 0, 0))
	var cap: int = _queries.get_housing_cap()
	assert_gt(cap, 0, "Una choza debe dar housing > 0")


func test_housing_cap_multiple_houses() -> void:
	_make_building("hut", Vector3(0, 0, 0))
	_make_building("house", Vector3(20, 0, 0))
	var cap: int = _queries.get_housing_cap()
	var hut_h: int = BuildingData3D.CATALOG["hut"].get("provides", {}).get("housing", 0)
	var house_h: int = BuildingData3D.CATALOG["house"].get("provides", {}).get("housing", 0)
	assert_eq(cap, hut_h + house_h)


func test_housing_cap_zero_no_buildings() -> void:
	assert_eq(_queries.get_housing_cap(), 0)


func test_housing_cap_ignores_inactive() -> void:
	_make_building("hut", Vector3(0, 0, 0), false)
	assert_eq(_queries.get_housing_cap(), 0)


# ═══ BUILT TYPES ═══

func test_get_built_types() -> void:
	_make_building("storehouse", Vector3(0, 0, 0))
	_make_building("granary", Vector3(20, 0, 0))
	var types: Array[String] = _queries.get_built_types()
	assert_has(types, "storehouse")
	assert_has(types, "granary")


func test_get_built_types_empty() -> void:
	var types: Array[String] = _queries.get_built_types()
	assert_eq(types.size(), 0)


# ═══ GET ALL BUILDINGS ═══

func test_get_all_buildings_active() -> void:
	_make_building("hut", Vector3(0, 0, 0))
	_make_building("storehouse", Vector3(10, 0, 0), false)
	_make_building("granary", Vector3(20, 0, 0))
	var all: Array = _queries.get_all_buildings()
	assert_eq(all.size(), 2, "Solo 2 activos de 3")


# ═══ GET CAMP POS ═══

func test_get_camp_pos() -> void:
	_make_building("camp", Vector3(50, 0, 50))
	assert_eq(_queries.get_camp_pos(), Vector3(50, 0, 50))


func test_get_camp_pos_fallback() -> void:
	var pos: Vector3 = _queries.get_camp_pos()
	assert_eq(pos, Vector3(100, 0, 100))


# ═══ BUILDING AT POSITION ═══

func test_get_building_at_close() -> void:
	_make_building("hut", Vector3(10, 0, 10))
	var result = _queries.get_building_at(Vector3(11, 0, 11))
	assert_not_null(result)
	assert_eq(result.type, "hut")


func test_get_building_at_too_far() -> void:
	_make_building("hut", Vector3(100, 0, 100))
	var result = _queries.get_building_at(Vector3(0, 0, 0))
	assert_null(result, "Demasiado lejos para detectar")
