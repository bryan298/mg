extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_world_generator_3d.gd — Tests de World Generator
## ═══════════════════════════════════════════════════════════

func test_world_generator_script_exists() -> void:
	var script = load("res://scripts/world/WorldGenerator3D.gd")
	assert_not_null(script, "El compilador debe cargar WorldGenerator3D sin errores de sintaxis.")

func test_world_generator_has_essential_methods() -> void:
	var script = load("res://scripts/world/WorldGenerator3D.gd")
	var world_gen: Node3D = autofree(Node3D.new())
	world_gen.set_script(script)
	
	# Verificar si existen los métodos base del generador procedural	
	assert_true(world_gen.has_method("generate_world"))
	assert_true(world_gen.has_method("_build_terrain_mesh"))
	assert_true(world_gen.has_method("_classify_water"))
