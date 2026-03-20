extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_berry_patch_manager.gd — Tests
## ═══════════════════════════════════════════════════════════

func test_berry_patch_manager_exists() -> void:
	var script = load("res://scripts/world/resources/BerryPatchManager.gd")
	assert_not_null(script)
