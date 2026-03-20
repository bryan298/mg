extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_world_managers.gd — Tests de managers del mundo
##  TreeManager, RockManager, BerryPatchManager scripts
## ═══════════════════════════════════════════════════════════


func test_tree_manager_exists() -> void:
	var script = load("res://scripts/world/resources/TreeManager.gd")
	assert_not_null(script)


func test_rock_manager_exists() -> void:
	var script = load("res://scripts/world/resources/RockManager.gd")
	assert_not_null(script)


func test_berry_patch_manager_exists() -> void:
	var script = load("res://scripts/world/resources/BerryPatchManager.gd")
	assert_not_null(script)


func test_day_night_cycle_exists() -> void:
	var script = load("res://scripts/world/Atmosfera/DayNightCycle3D.gd")
	assert_not_null(script)


func test_road_placement_exists() -> void:
	var script = load("res://scripts/buildings/RoadPlacement.gd")
	assert_not_null(script)


func test_services_autoload_exists() -> void:
	var script = load("res://scripts/autoload/Services.gd")
	assert_not_null(script)
