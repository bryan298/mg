extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_movement_utils.gd — Tests de utilidades de movimiento
## ═══════════════════════════════════════════════════════════


func test_movement_utils_script_exists() -> void:
	var script = load("res://scripts/core/MovementUtils.gd")
	assert_not_null(script, "MovementUtils.gd debe existir")
