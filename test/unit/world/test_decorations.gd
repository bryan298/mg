extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_decorations.gd — Tests del sistema visual
## ═══════════════════════════════════════════════════════════

func test_cloud_decoration_exists() -> void:
	var script = load("res://scripts/world/terrain/cloud_decoration.gd")
	assert_not_null(script)

func test_tree_decoration_exists() -> void:
	var script = load("res://scripts/world/terrain/tree_decoration.gd")
	assert_not_null(script)

func test_grass_decoration_exists() -> void:
	var script = load("res://scripts/world/terrain/grass_decoration.gd")
	assert_not_null(script)

func test_beach_decoration_exists() -> void:
	var script = load("res://scripts/world/terrain/beach_decoration.gd")
	assert_not_null(script)

func test_lake_decoration_exists() -> void:
	var script = load("res://scripts/world/terrain/lake_decoration.gd")
	assert_not_null(script)
