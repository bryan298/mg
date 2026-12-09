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

## ── Los obstáculos entran por su extensión, no por su centro ────────────────────────────────────────
## Antes cada obstáculo entraba en una tesela si su CENTRO caía a menos de BORDER + 4 m (7 m) de ella, y
## _mark_dirty marcaba con ese mismo margen fijo. Un tramo de empalizada de 12 m (medio largo 6,85 m) o el
## muro de un cementerio grande (8,1 m) llegan más lejos: la tesela de al lado no los recortaba.

const SEAM := 128.0   # la costura entre las teselas (0, 0) y (1, 0)

func _muro_a_lo_largo() -> Array:
	# 12 m a lo largo de x, el centro a 7,5 m de la costura: la caja llega a 128,65
	return Walls.obstacle(Vector3(SEAM + 1.5, 2.0, 40.0), Vector3(SEAM + 13.5, 2.0, 40.0))

func test_la_extension_cubre_el_contorno() -> void:
	var obs := [[Vector3(10, 1, 20), 0.45],
		Walls.obstacle(Vector3(0, 0, 0), Vector3(8, 0, 5)),                       # caja girada
		[Vector3(30, 1, 30), 2.0, Vector3(30.6, 1, 29.7), 2.4, 1.3, 0.7]]           # roca con huella corrida, elipse girada
	for ob in obs:
		var e := NavBuilder.extent_of(ob).grow(0.001)
		for p in NavBuilder.shape_of(ob):
			assert_true(e.has_point(Vector2(p.x, p.z)), "el punto (%.2f, %.2f) de %s cae en su extensión" % [p.x, p.z, str(ob)])

func test_un_muro_largo_con_el_centro_lejos_entra_en_las_dos_teselas() -> void:
	var ob := _muro_a_lo_largo()
	var c: Vector3 = ob[0]
	assert_almost_eq(c.x - SEAM, 7.5, 0.001)
	assert_false(Rect2(0, 0, NavBuilder.TILE, NavBuilder.TILE).grow(NavBuilder.BORDER + 4.0).has_point(Vector2(c.x, c.z)), "por el centro, la de al lado no lo veía")
	var tiles := NavBuilder.tiles_touching(NavBuilder.extent_of(ob))
	assert_true(tiles.has(Vector2i(0, 0)), "toca el borde que hornea la tesela de al lado")
	assert_true(tiles.has(Vector2i(1, 0)), "y la suya")
	assert_eq(NavBuilder.tile_obstacles([ob], Vector2i(0, 0)).size(), 1, "_rebake lo recorta en la de al lado")
	assert_eq(NavBuilder.tile_obstacles([ob], Vector2i(1, 0)).size(), 1)
	var bins := NavBuilder.bin_obstacles([ob])
	assert_eq(bins.get(Vector2i(0, 0), []).size(), 1, "build también")
	assert_eq(bins.get(Vector2i(1, 0), []).size(), 1)

func test_el_muro_de_un_cementerio_grande_se_mete_en_la_tesela_de_al_lado() -> void:
	# El caso en que la malla cruzaba el muro: el del fondo (8,1 m de medio largo) pasa la costura, no solo el borde
	var sz := Cemetery.size_of(Cemetery.COLS.y, Cemetery.ROWS.y)
	var site := {"tipo": "cementerio", "pos": Vector3(SEAM + 7.5, 2.0, 60.0), "yaw": 0.0, "ancho": sz.x, "fondo": sz.y}
	var back: Array = Sites.fence_obstacles(site)[0]
	assert_almost_eq((back[0] as Vector3).x - SEAM, 7.5, 0.001)
	assert_lt(NavBuilder.extent_of(back).position.x, SEAM, "llega adentro de la tesela (0, 0)")
	assert_eq(NavBuilder.tile_obstacles([back], Vector2i(0, 0)).size(), 1)

func test_un_muro_paralelo_a_la_costura_no_entra_en_la_vecina() -> void:
	# El mismo muro girado: a lo ancho mide 0,95 m, así que a 7,5 m no toca (hx y hz no se cruzan)
	var ob := Walls.obstacle(Vector3(SEAM + 7.5, 2.0, 34.0), Vector3(SEAM + 7.5, 2.0, 46.0))
	assert_eq(NavBuilder.tile_obstacles([ob], Vector2i(0, 0)).size(), 0)
	assert_eq(NavBuilder.tile_obstacles([ob], Vector2i(1, 0)).size(), 1)

func test_un_obstaculo_chico_lejos_no_entra() -> void:
	var lejos := [Vector3(SEAM + 7.5, 1.0, 40.0), 0.45]
	var tiles := NavBuilder.tiles_touching(NavBuilder.extent_of(lejos))
	assert_eq(tiles.size(), 1, "solo la suya")
	assert_eq(tiles[0], Vector2i(1, 0))
	assert_eq(NavBuilder.tile_obstacles([lejos], Vector2i(0, 0)).size(), 0)
	var en_el_borde := [Vector3(SEAM + 2.5, 1.0, 40.0), 0.45]   # adentro del borde que hornea la de al lado
	assert_eq(NavBuilder.tile_obstacles([en_el_borde], Vector2i(0, 0)).size(), 1)

func test_build_y_rebake_reparten_igual() -> void:
	var obs := [_muro_a_lo_largo(), [Vector3(SEAM + 7.5, 1.0, 40.0), 0.45], [Vector3(130.0, 1.0, 127.0), 0.45],
		Walls.obstacle(Vector3(250, 0, 120), Vector3(262, 0, 131)), [Vector3(5.0, 1.0, 5.0), 1.1]]
	var bins := NavBuilder.bin_obstacles(obs)
	for tz in 3:
		for tx in 3:
			var k := Vector2i(tx, tz)
			assert_eq_deep(bins.get(k, []), NavBuilder.tile_obstacles(obs, k))

func test_mark_dirty_marca_la_vecina() -> void:
	var nb: NavBuilder = autofree(NavBuilder.new())
	for k in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)]: nb._regions[k] = true
	var ob := _muro_a_lo_largo()
	nb.add_obstacle_entry(ob)
	assert_true(nb._dirty.has(Vector2i(0, 0)), "al agregarlo, la vecina que lo recorta")
	assert_true(nb._dirty.has(Vector2i(1, 0)))
	assert_false(nb._dirty.has(Vector2i(2, 0)), "no las que no toca")
	assert_false(nb._dirty.has(Vector2i(0, 1)))
	nb._dirty.clear()
	nb.remove_obstacle_entry(ob)
	assert_true(nb._dirty.has(Vector2i(0, 0)), "al sacarlo, también")
	nb._dirty.clear()
	nb.add_obstacle_entry(ob)
	nb._dirty.clear()
	nb.remove_obstacles_at(ob[0])
	assert_true(nb._dirty.has(Vector2i(0, 0)), "y al podarlo por el lugar")
	assert_true(nb._dirty.has(Vector2i(1, 0)))
