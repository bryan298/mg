extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_tree_manager.gd — Tests del sistema forestal y tocones
## ═══════════════════════════════════════════════════════════

var TreeMgr = load("res://scripts/world/resources/TreeManager.gd")
var _tm: Node

func before_each() -> void:
	_tm = autofree(Node.new())
	_tm.set_script(TreeMgr)
	
	# Inyectar árboles de prueba (Mocks manuales)
	var mock_trees: Array[Dictionary] = []
	mock_trees.append({"position": Vector3(0,0,0), "wood_type": _tm.WoodType.PINE, "size": 1.0, "status": "alive", "fall_timer": 0.0, "regrow_timer": 0.0, "stump_node": null})
	mock_trees.append({"position": Vector3(10,0,0), "wood_type": _tm.WoodType.OAK, "size": 1.5, "status": "alive", "fall_timer": 0.0, "regrow_timer": 0.0, "stump_node": null})
	mock_trees.append({"position": Vector3(-10,0,0), "wood_type": _tm.WoodType.BIRCH, "size": 0.5, "status": "alive", "fall_timer": 0.0, "regrow_timer": 0.0, "stump_node": null})
	_tm.trees = mock_trees
	# Asegurarnos de usar _rebuild_tree_grid para el Spatial Hashing
	_tm._rebuild_tree_grid()

func test_tree_manager_exists() -> void:
	assert_not_null(TreeMgr)

func test_harvest_tree_yields_wood_and_seeds() -> void:
	var result: Dictionary = _tm.harvest_tree(0) # Pine
	assert_gt(result.get("logs", 0), 0, "Debe generar troncos al talar pino")
	assert_eq(result.get("seed_type", ""), "pine_seed", "Pino dropea semilla de pino")
	assert_between(result.get("seeds", 0), 1, 3, "Debe dropear 1-3 semillas")
	assert_eq(_tm.trees[0].status, "falling", "Árbol pasa a estado de caída (animación previa al tocón)")

func test_oak_harvest_yields_oak_seed() -> void:
	var result: Dictionary = _tm.harvest_tree(1) # Oak
	assert_eq(result.get("seed_type", ""), "oak_seed", "Roble dropea bellota de roble")
	assert_gt(result.get("hardwood", 0), 0, "Robles de tamaño >1 dropean madera dura garantizada")

func test_birch_harvest_yields_birch_seed() -> void:
	var result: Dictionary = _tm.harvest_tree(2) # Birch
	assert_eq(result.get("seed_type", ""), "birch_seed", "Abedul dropea semilla de abedul")

func test_tree_decays_dead_after_timer() -> void:
	# Simulamos que el árbol terminó de caer y es ahora un tocón
	_tm.trees[0].status = "stump"
	_tm.trees[0].regrow_timer = 0.5
	_tm._regrowing_stumps.append(0)
	
	# Procesamos más allá de los 0.5s de descomposición
	_tm._process(0.6)
	assert_eq(_tm.trees[0].status, "dead", "El tocón debe morir permanentemente (cero magia regenerativa)")
	
	# Verificamos Spatial Grid: el árbol debe haber sido purgado del mapa colisionable
	var is_in_grid: bool = false
	for arr in _tm._tree_grid.values():
		if 0 in arr: is_in_grid = true
	assert_false(is_in_grid, "Asegurar que el árbol muerto fue purgado del grid Rtree de búsqueda")

func test_get_nearest_tree_ignores_dead_stumps() -> void:
	# Forzamos muerte al árbol central (Pino)
	_tm.trees[0].status = "dead"
	_tm._update_grid_for_tree(0, false) # Simulamos cleanup
	
	# Buscamos en el radio exacto de 5 unidades donde el pino (0) era el único
	var idx = _tm.get_nearest_tree(Vector3(0,0,0), 5.0)
	assert_eq(idx, -1, "El leñador no debe targetear tocones que están en descomposición o muertos")

func test_harvesting_dead_tree_returns_zero() -> void:
	_tm.trees[0].status = "dead"
	var result: Dictionary = _tm.harvest_tree(0)
	assert_eq(result.get("logs", -1), 0, "Talar un árbol muerto da 0 recursos")
	assert_eq(result.get("hardwood", -1), 0, "Talar un árbol muerto da 0 madera dura")
	# Las llaves seed_type/seeds no están presentes si es un árbol muerto (el return de error asume un diccionario vacío sin semillas)
	assert_does_not_have(result, "seed_type", "Talar tocón no dropea semillas infinitas")
