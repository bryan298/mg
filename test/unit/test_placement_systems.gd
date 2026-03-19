extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_build_placement.gd companion — Tests del sistema BuildPlacement
##  Verifica constantes, scripts de placement, y NavMesh config
## ═══════════════════════════════════════════════════════════


# ═══ BUILD PLACEMENT CONSTANTS — REAL ═══

func test_build_placement_script_exists() -> void:
	var script = load("res://scripts/buildings/BuildPlacement.gd")
	assert_not_null(script)

func test_min_dist_buildings() -> void:
	assert_eq(BuildPlacement.MIN_DIST_BUILDINGS, 4.0,
		"Distancia mínima entre edificios = 4u")

func test_min_dist_water() -> void:
	assert_eq(BuildPlacement.MIN_DIST_WATER, 3.0,
		"Distancia mínima al agua = 3u")

func test_max_slope() -> void:
	assert_eq(BuildPlacement.MAX_SLOPE, 3.0,
		"Pendiente máxima = 3u de diferencia")

func test_max_build_dist() -> void:
	assert_eq(BuildPlacement.MAX_BUILD_DIST, 45.0,
		"Radio máximo de construcción = 45u")

func test_rotation_step() -> void:
	assert_almost_eq(BuildPlacement.ROTATION_STEP, PI / 8.0, 0.001,
		"Rotación de 22.5° por paso")

func test_road_snap_dist() -> void:
	assert_eq(BuildPlacement.ROAD_SNAP_DIST, 5.0,
		"Snap al camino en rango de 5u")

func test_road_offset() -> void:
	assert_eq(BuildPlacement.ROAD_OFFSET, 2.5,
		"Offset del edificio al camino = 2.5u")


# ═══ NAVMESH GENERATOR CONSTANTS — REAL ═══

func test_navmesh_script_exists() -> void:
	var script = load("res://scripts/world/NavMeshGenerator.gd")
	assert_not_null(script)

func test_navmesh_cell_size() -> void:
	var NMScript = load("res://scripts/world/NavMeshGenerator.gd")
	var nm: Node3D = autofree(Node3D.new())
	nm.set_script(NMScript)
	assert_eq(nm.NAV_CELL_SIZE, 2.0, "Celda = 2x2 unidades")
	assert_eq(nm.NAV_MAX_SLOPE, 35.0, "Pendiente max = 35°")
	assert_eq(nm.NAV_AGENT_RADIUS, 0.5, "Radio agente = 0.5u")
	assert_eq(nm.NAV_AGENT_HEIGHT, 1.8, "Altura agente = 1.8u")
	assert_eq(nm.NAV_MARGIN, 8.0, "Margen borde = 8u")


# ═══ ORDERED TASK STATE — REAL ═══

func test_ordered_task_state_exists() -> void:
	var script = load("res://scripts/entities/states/OrderedTaskState.gd")
	assert_not_null(script)

func test_ordered_task_phase_enum() -> void:
	assert_eq(OrderedTaskState.Phase.WALK_TO_TARGET, 0)
	assert_eq(OrderedTaskState.Phase.DO_ACTION, 1)
	assert_eq(OrderedTaskState.Phase.CARRY_TO_CAMP, 2)
	assert_eq(OrderedTaskState.Phase.DONE, 3)

func test_ordered_task_phase_count() -> void:
	assert_eq(OrderedTaskState.Phase.size(), 4)

func test_ordered_task_action_times() -> void:
	assert_eq(OrderedTaskState.CHOP_TIME, 4.0, "Talar = 4s")
	assert_eq(OrderedTaskState.MINE_TIME, 5.0, "Minar = 5s")
	assert_eq(OrderedTaskState.GATHER_TIME, 3.0, "Recolectar = 3s")

func test_ordered_task_mine_slower_than_gather() -> void:
	assert_gt(OrderedTaskState.MINE_TIME, OrderedTaskState.GATHER_TIME,
		"Minar debe ser más lento que recolectar")


# ═══ WORKER STATE — REAL ═══

func test_worker_state_exists() -> void:
	var script = load("res://scripts/entities/states/WorkerState.gd")
	assert_not_null(script)

func test_worker_phase_enum() -> void:
	assert_eq(WorkerState.Phase.SEARCH, 0)
	assert_eq(WorkerState.Phase.WALK, 1)
	assert_eq(WorkerState.Phase.ACTION, 2)
	assert_eq(WorkerState.Phase.CARRY_TO_HUT, 3)
	assert_eq(WorkerState.Phase.CARRY_TO_STORAGE, 4)
	assert_eq(WorkerState.Phase.IDLE_AT_HUT, 5)

func test_worker_phase_count() -> void:
	assert_eq(WorkerState.Phase.size(), 6)


# ═══ PLOT PLACEMENT — REAL ═══

func test_plot_placement_script_exists() -> void:
	var script = load("res://scripts/buildings/PlotPlacement.gd")
	assert_not_null(script)


# ═══ BUILDING MANAGER — REAL ═══

func test_building_manager_script_exists() -> void:
	var script = load("res://scripts/buildings/BuildingManager3D.gd")
	assert_not_null(script)

func test_construction_manager_script_exists() -> void:
	var script = load("res://scripts/buildings/ConstructionManager.gd")
	assert_not_null(script)


# ═══ BALANCE: BUILD DISTANCES — REAL ═══

func test_build_dist_covers_reasonable_area() -> void:
	# 45u radius = ~6,362 sq units of buildable area
	var area: float = PI * BuildPlacement.MAX_BUILD_DIST * BuildPlacement.MAX_BUILD_DIST
	assert_gt(area, 5000.0, "Área de construcción > 5000 u²")
	assert_lt(area, 10000.0, "Área de construcción < 10000 u² (no infinita)")

func test_min_dist_prevents_overlap() -> void:
	# Los edificios más pequeños (hut) necesitan ~2u radio
	assert_gte(BuildPlacement.MIN_DIST_BUILDINGS, 3.0,
		"Distancia mínima debe prevenir overlap visual")

func test_max_slope_allows_gentle_hills() -> void:
	# 3u de diferencia en 1.5u horizontal = pendiente pronunciada pero jugable
	assert_gte(BuildPlacement.MAX_SLOPE, 2.0, "Debe permitir colinas suaves")
	assert_lte(BuildPlacement.MAX_SLOPE, 5.0, "No debe permitir acantilados")
