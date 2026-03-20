extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_tree_manager.gd — Tests
## ═══════════════════════════════════════════════════════════

func test_tree_manager_exists() -> void:
	var script = load("res://scripts/world/resources/TreeManager.gd")
	assert_not_null(script)
