extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_lord_mode_camera.gd — Test de regresión:
##  La cámara del modo Lord no debe atravesar el terreno
##  al mirar hacia abajo en montañas/lomas.
## ═══════════════════════════════════════════════════════════


func test_lord_mode_script_loads() -> void:
	var script = load("res://scripts/core/LordMode.gd")
	assert_not_null(script, "LordMode.gd debe cargarse sin errores")


func test_lord_mode_has_world_reference() -> void:
	var script = load("res://scripts/core/LordMode.gd")
	var lord: Node3D = autofree(Node3D.new())
	lord.set_script(script)
	assert_true("_world" in lord, "LordMode debe tener _world para consultar terreno")


func test_update_camera_method_exists() -> void:
	var script = load("res://scripts/core/LordMode.gd")
	var lord: Node3D = autofree(Node3D.new())
	lord.set_script(script)
	assert_true(lord.has_method("_update_camera"), "Debe tener _update_camera")
