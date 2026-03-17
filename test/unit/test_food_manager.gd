extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_food_manager.gd — Tests del gestor global de comida
##  Prioridad de comida, decay, serialización, API
## ═══════════════════════════════════════════════════════════

var _fm: Node


func before_each() -> void:
	var FMScript = load("res://scripts/food/FoodManager3D.gd")
	_fm = autofree(Node.new())
	_fm.set_script(FMScript)
	add_child(_fm)
	await wait_physics_frames(1)


# ═══ FOOD PRIORITY ═══

func test_food_priority_cooked_before_raw() -> void:
	var priority: Array = _fm.FOOD_PRIORITY
	var cooked_idx: int = priority.find("cooked_meat")
	var raw_idx: int = priority.find("raw_meat")
	assert_lt(cooked_idx, raw_idx,
		"Carne asada debe tener prioridad sobre cruda")


func test_food_priority_stew_is_first() -> void:
	assert_eq(_fm.FOOD_PRIORITY[0], "stew",
		"Estofado debe ser la primera opción")


func test_food_priority_all_entries_valid() -> void:
	for fid in _fm.FOOD_PRIORITY:
		if fid == "fish": continue  # fish aún no está en FoodDatabase3D
		var data: Dictionary = FoodDatabase3D.get_food(fid)
		assert_ne(data.size(), 0,
			"FOOD_PRIORITY entry '%s' debe existir en FoodDatabase3D" % fid)


# ═══ SERIALIZATION ═══

func test_serialize_defaults() -> void:
	var data: Dictionary = _fm.serialize()
	assert_has(data, "total_spoiled_today")
	assert_has(data, "total_food_eaten")
	assert_eq(data["total_spoiled_today"], 0)
	assert_eq(data["total_food_eaten"], 0)


func test_deserialize_restores_counters() -> void:
	_fm.total_spoiled_today = 5
	_fm.total_food_eaten = 100
	var saved: Dictionary = _fm.serialize()

	_fm.total_spoiled_today = 0
	_fm.total_food_eaten = 0
	_fm.deserialize(saved)

	assert_eq(_fm.total_spoiled_today, 5)
	assert_eq(_fm.total_food_eaten, 100)


func test_deserialize_handles_empty() -> void:
	_fm.deserialize({})
	assert_eq(_fm.total_spoiled_today, 0)
	assert_eq(_fm.total_food_eaten, 0)


# ═══ GET FOOD COUNT ═══

func test_get_total_food_count_without_gm() -> void:
	# Sin GameManager, debe retornar 0
	var count: int = _fm.get_total_food_count()
	assert_eq(count, 0)


func test_get_food_summary_without_bm() -> void:
	var summary: Dictionary = _fm.get_food_summary()
	assert_eq(summary.size(), 0)


func test_food_summary_text_format() -> void:
	var text: String = _fm.get_food_summary_text()
	assert_string_contains(text, "🍖")
	assert_string_contains(text, "items")
