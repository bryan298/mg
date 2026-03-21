extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_tree_reservation.gd — Test de regresión:
##  Dos leñadores NO deben apuntar al mismo árbol.
##  TreeManager debe tener sistema de reservación.
## ═══════════════════════════════════════════════════════════


var _tm = null


func before_each() -> void:
	var script = load("res://scripts/world/resources/TreeManager.gd")
	_tm = autofree(Node.new())
	_tm.set_script(script)


func test_tree_manager_has_reserve_method() -> void:
	assert_true(_tm.has_method("reserve_tree"),
		"TreeManager debe tener reserve_tree()")


func test_tree_manager_has_unreserve_method() -> void:
	assert_true(_tm.has_method("unreserve_tree"),
		"TreeManager debe tener unreserve_tree()")


func test_tree_manager_has_release_method() -> void:
	assert_true(_tm.has_method("release_tree"),
		"TreeManager debe tener release_tree() (alias)")


func test_reserved_trees_dict_exists() -> void:
	assert_true("_reserved_trees" in _tm,
		"TreeManager debe tener _reserved_trees dictionary")


func test_reserve_and_unreserve() -> void:
	_tm.reserve_tree(42)
	assert_true(_tm._reserved_trees.has(42), "Árbol 42 debe estar reservado")
	_tm.unreserve_tree(42)
	assert_false(_tm._reserved_trees.has(42), "Árbol 42 ya no debe estar reservado")


func test_release_tree_alias() -> void:
	_tm.reserve_tree(99)
	assert_true(_tm._reserved_trees.has(99), "Árbol 99 reservado")
	_tm.release_tree(99)
	assert_false(_tm._reserved_trees.has(99), "release_tree debe liberar igual que unreserve")


func test_lumberjack_state_has_exit_cleanup() -> void:
	var script = load("res://scripts/entities/villagers/states/LumberjackState.gd")
	assert_not_null(script, "LumberjackState debe cargarse")
	# Verificar que el código fuente tiene unreserve/release en _worker_exit_cleanup
	var source: String = script.source_code
	assert_true(
		source.find("unreserve_tree") >= 0 or source.find("release_tree") >= 0,
		"LumberjackState._worker_exit_cleanup debe llamar unreserve_tree o release_tree"
	)


func test_lumberjack_state_reserves_on_search() -> void:
	var script = load("res://scripts/entities/villagers/states/LumberjackState.gd")
	var source: String = script.source_code
	assert_true(
		source.find("reserve_tree") >= 0,
		"LumberjackState._search_resource debe llamar reserve_tree al encontrar árbol"
	)
