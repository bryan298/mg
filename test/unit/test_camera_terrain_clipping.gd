extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_camera_terrain_clipping.gd — Test de regresión:
##  La cámara debe ajustar su altura sobre el terreno para
##  no atravesar montañas al hacer zoom máximo.
## ═══════════════════════════════════════════════════════════


func test_camera_has_terrain_clearance_constant() -> void:
	var script = load("res://scripts/core/RTSCamera.gd")
	var cam: Node3D = autofree(Node3D.new())
	cam.set_script(script)
	assert_true(
		"TERRAIN_CLEARANCE" in cam,
		"RTSCamera debe tener TERRAIN_CLEARANCE para evitar clipping en montañas"
	)


func test_camera_terrain_clearance_is_positive() -> void:
	var script = load("res://scripts/core/RTSCamera.gd")
	var cam: Node3D = autofree(Node3D.new())
	cam.set_script(script)
	assert_gt(
		cam.TERRAIN_CLEARANCE, 0.0,
		"TERRAIN_CLEARANCE debe ser > 0 para mantener distancia del terreno"
	)


func test_camera_stores_world_reference() -> void:
	var script = load("res://scripts/core/RTSCamera.gd")
	var cam: Node3D = autofree(Node3D.new())
	cam.set_script(script)
	assert_true(
		"_world" in cam,
		"RTSCamera debe tener _world para consultar altura del terreno"
	)
