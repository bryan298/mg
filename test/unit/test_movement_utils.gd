extends GutTest

func test_movement_utils_script_exists() -> void:
	var script = load("res://scripts/core/MovementUtils.gd")
	assert_not_null(script, "MovementUtils.gd debe existir")
