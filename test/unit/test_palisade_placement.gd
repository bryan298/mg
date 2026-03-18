extends GutTest

var palisade_placer: PalisadePlacement

class MockWorld extends Node3D:
	var world_size = 50.0
	func get_height(_x: float, _z: float) -> float:
		return 0.0

class MockGM extends Node:
	var resources = {"wood": 100}
	signal game_notification(msg, type)

func before_each():
	palisade_placer = PalisadePlacement.new()
	palisade_placer._world = MockWorld.new()
	palisade_placer._gm = MockGM.new()
	add_child_autofree(palisade_placer)
	add_child_autofree(palisade_placer._world)
	add_child_autofree(palisade_placer._gm)


func test_initial_state():
	assert_eq(palisade_placer.state, PalisadePlacement.State.IDLE)
	assert_false(palisade_placer.is_active())


func test_start_placement():
	palisade_placer.start_palisade_placement()
	assert_eq(palisade_placer.state, PalisadePlacement.State.PLACING)
	assert_true(palisade_placer.is_active())
	assert_not_null(palisade_placer._preview_container)
	assert_eq(palisade_placer._points.size(), 0)


func test_cancel_emits_signal():
	watch_signals(palisade_placer)
	palisade_placer.start_palisade_placement()
	palisade_placer.cancel_palisade()
	assert_eq(palisade_placer.state, PalisadePlacement.State.IDLE)
	assert_signal_emitted(palisade_placer, "palisade_cancelled")


func test_cancel_clears_state():
	palisade_placer.start_palisade_placement()
	palisade_placer._points.append(Vector3(1, 0, 1))
	palisade_placer.cancel_palisade()
	assert_eq(palisade_placer._points.size(), 0)
	assert_null(palisade_placer._preview_container)


func test_interpolate_path_straight():
	var pts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(10, 0, 0)]
	var result = palisade_placer._interpolate_path(pts)
	assert_gt(result.size(), 2, "Debe subdividir la línea recta")
	assert_eq(result[0], Vector3(0, 0, 0))
	assert_eq(result[-1], Vector3(10, 0, 0))


func test_undo_last_point():
	palisade_placer.state = PalisadePlacement.State.PLACING
	palisade_placer._points.append(Vector3(1, 0, 1))
	palisade_placer._points.append(Vector3(5, 0, 5))
	palisade_placer._undo_last_point()
	assert_eq(palisade_placer._points.size(), 1)
	assert_eq(palisade_placer._points[0], Vector3(1, 0, 1))


func test_validate_terrain_bounds():
	assert_false(palisade_placer._validate_terrain(Vector3(2, 0, 2)), "Rechazar borde")
	assert_true(palisade_placer._validate_terrain(Vector3(50, 0, 50)), "Centro ok")


func test_preview_uses_ribbon_not_ghosts():
	"""Regresión: el preview NO debe crear ghosts individuales (mata FPS)."""
	var source = FileAccess.get_file_as_string("res://scripts/buildings/PalisadePlacement.gd")
	assert_false(source.contains("create_ghost"), "No debe usar BuildingVisuals.create_ghost — usar malla ribbon en su lugar")


func test_wall_ribbon_creates_single_mesh():
	"""Regresión: el preview debe ser un solo MeshInstance3D, no docenas."""
	var pts: Array[Vector3] = [Vector3(0, 0, 0), Vector3(5, 0, 0), Vector3(10, 0, 0)]
	var node: Node3D = palisade_placer._create_wall_ribbon(pts)
	add_child_autofree(node)
	var mesh_count: int = 0
	for child in node.get_children():
		if child is MeshInstance3D:
			mesh_count += 1
	assert_eq(mesh_count, 1, "Debe ser una sola malla ribbon")
