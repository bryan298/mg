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

const KEY := Vector3(0.005, 0.0025, 0.005)   # la celda de project.godot (0,5 × 0,01)

func test_una_malla_limpia_no_pierde_nada() -> void:
	var v := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)])
	var polys := [PackedInt32Array([0, 1, 2]), PackedInt32Array([0, 2, 3])]
	assert_eq(NavBuilder.overlapping_polygons(v, polys, KEY).size(), 0, "dos triángulos que comparten una arista están bien")

func test_los_poligonos_encimados_se_van() -> void:
	# El caso real de la semilla 99 (costa, tesela 5_6): cuatro triángulos con la misma
	# arista A-B y tres del mismo lado. Se queda el grande de cada lado.
	var a := Vector3(740.0, 2.75, 779.0)
	var b := Vector3(743.5, 1.75, 780.0)
	var v := PackedVector3Array([a, b, Vector3(741.0, 2.5, 779.0), Vector3(743.5, 1.0, 784.5),
		Vector3(740.0, 3.0, 778.0), Vector3(744.5, 3.0, 772.0)])
	var polys := [PackedInt32Array([2, 1, 0]),   # astilla de 0,5 m², encimada
		PackedInt32Array([0, 1, 3]),               # el único del otro lado
		PackedInt32Array([1, 4, 0]),               # 1,75 m², encimado
		PackedInt32Array([5, 1, 0])]               # 14,5 m², el que queda
	var drop := NavBuilder.overlapping_polygons(v, polys, KEY)
	var keys := drop.keys()
	keys.sort()
	assert_eq_deep(keys, [0, 2])
	assert_false(drop.has(1), "el del otro lado queda")
	assert_false(drop.has(3), "de cada lado, el más grande")

func test_drop_overlaps_reescribe_la_malla() -> void:
	var nm := NavigationMesh.new()
	nm.set_vertices(PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 2),
		Vector3(0, 0, -2), Vector3(0.5, 0, 0.3)]))
	nm.add_polygon(PackedInt32Array([0, 1, 2]))   # arriba de la arista 0-1
	nm.add_polygon(PackedInt32Array([1, 0, 3]))   # abajo
	nm.add_polygon(PackedInt32Array([0, 1, 4]))   # arriba otra vez, chico: sobra
	assert_eq(NavBuilder.drop_overlaps(nm, KEY), 1)
	assert_eq(nm.get_polygon_count(), 2)
	assert_eq(NavBuilder.drop_overlaps(nm, KEY), 0, "una segunda pasada no saca nada")

func test_lo_talado_deja_de_ser_obstaculo() -> void:
	var obs := [[Vector3(10, 0, 10), 0.45], [Vector3(20, 0, 20), 1.1], [Vector3(10.6, 0, 10.1), 0.45]]   # dos árboles nunca a menos de 0,6 m
	var left := NavBuilder.prune(obs, [Vector3(10, 0, 10)])
	assert_eq(left.size(), 2, "sale el tronco talado (y solo el de ese lugar)")
	assert_eq(NavBuilder.prune(obs, []), obs)
