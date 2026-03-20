extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_nav_mesh_generator.gd — Tests del NavMesh Generator
## ═══════════════════════════════════════════════════════════

func test_navmesh_script_exists() -> void:
	var script = load("res://scripts/world/NavMeshGenerator.gd")
	assert_not_null(script)

func test_navmesh_constants_and_cell_size() -> void:
	var NMScript = load("res://scripts/world/NavMeshGenerator.gd")
	var nm: Node3D = autofree(Node3D.new())
	nm.set_script(NMScript)
	assert_eq(nm.NAV_CELL_SIZE, 2.0, "Celda = 2x2 unidades")
	assert_eq(nm.NAV_MAX_SLOPE, 35.0, "Pendiente max = 35°")
	assert_eq(nm.NAV_AGENT_RADIUS, 0.5, "Radio agente = 0.5u")
	assert_eq(nm.NAV_AGENT_HEIGHT, 1.8, "Altura agente = 1.8u")
	assert_eq(nm.NAV_MARGIN, 8.0, "Margen borde = 8u")
