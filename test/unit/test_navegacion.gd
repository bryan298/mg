extends GutTest
## La geometría que se hornea para la navegación (NavBuilder.tile_faces, obstacle_list).

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func test_el_agua_no_es_caminable() -> void:
	var faces := NavBuilder.tile_faces(t, Rect2(0, 0, t.world_size(), t.world_size()))
	assert_gt(faces.size(), 3000, "la isla tiene piso")
	for i in range(0, faces.size(), 11):
		assert_gt(faces[i].y, t.sea_level, "ningún vértice caminable bajo el agua")

func test_una_tesela_de_mar_abierto_no_tiene_piso() -> void:
	assert_eq(NavBuilder.tile_faces(t, Rect2(0, 0, 64, 64)).size(), 0, "la esquina del mundo es mar")

func test_los_triangulos_miran_hacia_arriba() -> void:
	# Con el orden de vértices al revés, el navmesh ve el piso boca abajo y no hay camino.
	var faces := NavBuilder.tile_faces(t, Rect2(t.spawn.x - 40, t.spawn.z - 40, 80, 80))
	assert_gt(faces.size(), 30)
	for i in range(0, faces.size(), 3):
		var n := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		assert_lt(n.y, 0.0, "mismo orden que la malla visible (Godot: horario)")

func test_obstaculos_de_arboles_y_rocas() -> void:
	var plan := {"pine_large": [Transform3D(Basis().scaled(Vector3.ONE * 2.5), Vector3(10, 3, 10))],
		"roca_b": [Transform3D(Basis().scaled(Vector3.ONE * 2.0), Vector3(20, 3, 20))],
		"flores_blancas": [Transform3D.IDENTITY]}
	var obs := NavBuilder.obstacle_list(plan)
	assert_eq(obs.size(), 2, "las flores no estorban")
	assert_almost_eq(float(obs[0][1]), 0.45, 0.01, "el tronco es angosto aunque el árbol sea grande")
	assert_almost_eq(float(obs[1][1]), 2.2, 0.01, "la roca, según su tamaño")
