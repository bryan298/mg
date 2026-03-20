extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_day_night_cycle_3d.gd — Tests
## ═══════════════════════════════════════════════════════════

func test_day_night_cycle_exists() -> void:
	var script = load("res://scripts/world/Atmosfera/DayNightCycle3D.gd")
	assert_not_null(script)
