extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_entity_tracker.gd — Tests del spatial hash grid
##  Valida el sistema de detección espacial O(1)
## ═══════════════════════════════════════════════════════════

# Se usa un script externo como MockEntity para evitar inner-classes
# que confunden al parser de GUT.
const MockEntityScript = preload("res://test/helpers/mock_entity.gd")

var _tracker: Node


func before_each() -> void:
	var TrackerScript = load("res://scripts/core/EntityTracker.gd")
	_tracker = autofree(Node.new())
	_tracker.set_script(TrackerScript)
	add_child(_tracker)
	await wait_physics_frames(1)


func _make_entity(pos: Vector3 = Vector3.ZERO) -> Node3D:
	var e: Node3D = add_child_autofree(Node3D.new())
	e.set_script(MockEntityScript)
	e.global_position = pos
	return e


# ═══ POS TO CELL ═══

func test_pos_to_cell_origin() -> void:
	var cell: Vector2i = _tracker._pos_to_cell(Vector3(0, 0, 0))
	assert_eq(cell, Vector2i(0, 0), "Origen debería ser celda (0,0)")


func test_pos_to_cell_positive() -> void:
	var cell: Vector2i = _tracker._pos_to_cell(Vector3(25, 0, 45))
	assert_eq(cell, Vector2i(1, 2), "Pos (25,45) → celda (1,2)")


func test_pos_to_cell_negative() -> void:
	var cell: Vector2i = _tracker._pos_to_cell(Vector3(-10, 0, -30))
	assert_eq(cell, Vector2i(-1, -2), "Pos (-10,-30) → celda (-1,-2)")


func test_pos_to_cell_boundary() -> void:
	var cell: Vector2i = _tracker._pos_to_cell(Vector3(20, 0, 20))
	assert_eq(cell, Vector2i(1, 1), "Pos (20,20) exacto → celda (1,1)")


# ═══ INSERT & GRID ═══

func test_insert_entity_into_grid() -> void:
	var entity := _make_entity(Vector3(10, 0, 10))
	_tracker._insert(entity)
	var cell := Vector2i(0, 0)
	assert_has(_tracker._grid, cell, "Grid debería tener celda (0,0)")
	assert_has(_tracker._grid[cell], entity, "Celda debería contener la entidad")


func test_update_entity_moves_between_cells() -> void:
	var entity := _make_entity(Vector3(10, 0, 10))
	_tracker._update_entity(entity)
	var old_cell := Vector2i(0, 0)
	assert_has(_tracker._grid, old_cell)

	entity.global_position = Vector3(50, 0, 50)
	_tracker._update_entity(entity)

	var new_cell := Vector2i(2, 2)
	assert_has(_tracker._grid, new_cell, "Grid debería tener nueva celda")
	assert_does_not_have(_tracker._grid, old_cell,
		"Celda vacía debería eliminarse del grid")


func test_update_same_cell_no_duplicate() -> void:
	var entity := _make_entity(Vector3(5, 0, 5))
	_tracker._update_entity(entity)
	entity.global_position = Vector3(8, 0, 8)
	_tracker._update_entity(entity)
	var cell := Vector2i(0, 0)
	assert_eq(_tracker._grid[cell].size(), 1, "No debería duplicar")


# ═══ GET NEARBY ═══

func test_get_nearby_finds_entities() -> void:
	var e1 := _make_entity(Vector3(10, 0, 10))
	e1.add_to_group("villagers")
	_tracker._update_entity(e1)

	var e2 := _make_entity(Vector3(15, 0, 15))
	e2.add_to_group("villagers")
	_tracker._update_entity(e2)

	var nearby: Array = _tracker.get_nearby(Vector3(12, 0, 12), 10.0)
	assert_eq(nearby.size(), 2, "Debería encontrar 2 entidades cercanas")


func test_get_nearby_excludes_far_entities() -> void:
	var close := _make_entity(Vector3(5, 0, 5))
	_tracker._update_entity(close)

	var far := _make_entity(Vector3(100, 0, 100))
	_tracker._update_entity(far)

	var nearby: Array = _tracker.get_nearby(Vector3(0, 0, 0), 15.0)
	assert_eq(nearby.size(), 1, "Solo debería encontrar la entidad cercana")
	assert_has(nearby, close)


func test_get_nearby_excludes_dead() -> void:
	var alive := _make_entity(Vector3(5, 0, 5))
	alive.is_alive = true
	_tracker._update_entity(alive)

	var dead := _make_entity(Vector3(6, 0, 6))
	dead.is_alive = false
	_tracker._update_entity(dead)

	var nearby: Array = _tracker.get_nearby(Vector3(0, 0, 0), 20.0)
	assert_eq(nearby.size(), 1, "No debería incluir entidades muertas")


func test_get_nearby_with_group_filter() -> void:
	var villager := _make_entity(Vector3(5, 0, 5))
	villager.add_to_group("villagers")
	_tracker._update_entity(villager)

	var wolf := _make_entity(Vector3(6, 0, 6))
	wolf.add_to_group("wolves")
	_tracker._update_entity(wolf)

	var nearby: Array = _tracker.get_nearby(Vector3(0, 0, 0), 20.0, "villagers")
	assert_eq(nearby.size(), 1, "Solo villagers")
	assert_has(nearby, villager)


# ═══ GET NEAREST ═══

func test_get_nearest_returns_closest() -> void:
	var near := _make_entity(Vector3(3, 0, 3))
	_tracker._update_entity(near)

	var far := _make_entity(Vector3(15, 0, 15))
	_tracker._update_entity(far)

	var nearest: Node = _tracker.get_nearest(Vector3(0, 0, 0), 30.0)
	assert_eq(nearest, near, "Debería retornar la entidad más cercana")


func test_get_nearest_with_exclude() -> void:
	var self_entity := _make_entity(Vector3(1, 0, 1))
	_tracker._update_entity(self_entity)

	var other := _make_entity(Vector3(10, 0, 10))
	_tracker._update_entity(other)

	var nearest: Node = _tracker.get_nearest(Vector3(0, 0, 0), 30.0, "", self_entity)
	assert_eq(nearest, other, "Debería excluir self_entity")


func test_get_nearest_returns_null_when_empty() -> void:
	var nearest: Node = _tracker.get_nearest(Vector3(0, 0, 0), 10.0)
	assert_null(nearest, "Sin entidades debería retornar null")


func test_get_nearest_returns_null_when_out_of_range() -> void:
	var far := _make_entity(Vector3(100, 0, 100))
	_tracker._update_entity(far)

	var nearest: Node = _tracker.get_nearest(Vector3(0, 0, 0), 5.0)
	assert_null(nearest, "Entidad fuera de rango debería ser null")


# ═══ CLEANUP ═══

func test_cleanup_removes_freed_entities() -> void:
	var entity := Node3D.new()
	entity.set_script(MockEntityScript)
	add_child(entity)
	entity.global_position = Vector3(5, 0, 5)
	_tracker._update_entity(entity)
	assert_gt(_tracker._entity_cells.size(), 0, "Debería tener entidad registrada")

	entity.queue_free()
	await wait_physics_frames(2)

	_tracker._cleanup_dead_entities()
	assert_eq(_tracker._entity_cells.size(), 0,
		"Después de cleanup, no debería haber entidades registradas")


# ═══ CELL SIZE ═══

func test_cell_size_is_20() -> void:
	assert_eq(_tracker.CELL_SIZE, 20.0, "Cell size debería ser 20.0")
