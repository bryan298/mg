extends GutTest
## Los hitos del mundo (LandmarkPlanner): ruina del faro, naufragio y círculos de piedras.
## Isla a la resolución del juego en la mitad (256 × 4 m) para que las costas sean reales.

var t: TerrainData
var h: Dictionary

func before_all() -> void:
	t = IslandGenerator.generate(1234, 256, 4.0)
	h = LandmarkPlanner.plan(t, 1234)

func test_la_ruina_esta_en_la_cima_del_faro() -> void:
	assert_true(h.has("faro_ruina"))
	var f: Vector3 = t.landmarks["faro"]
	var r: Transform3D = h["faro_ruina"]
	assert_lt(Vector2(r.origin.x, r.origin.z).distance_to(Vector2(f.x, f.z)), 0.5)

func test_el_naufragio_esta_en_una_playa_lejos_del_campamento() -> void:
	assert_true(h.has("naufragio"), "la isla de prueba tiene playas")
	var w: Transform3D = h["naufragio"]
	var p := Vector2(w.origin.x, w.origin.z)
	assert_between(t.get_height(p.x, p.y), 0.3, 2.0, "en la arena, a la orilla")
	assert_lt(t.layer_at("cliff", p.x, p.y), 0.15, "no al pie de un acantilado")
	assert_gt(p.distance_to(Vector2(t.spawn.x, t.spawn.z)), LandmarkPlanner.WRECK_MIN_CAMP)
	assert_lt(w.basis.y.normalized().dot(Vector3.UP), 0.985, "escorado (más de 10°)")

func test_el_galeon_entero_sobre_la_arena_y_asomando() -> void:
	var w: Transform3D = h["naufragio"]
	var suelo := LandmarkPlanner.hull_ground(t, w.origin, w.basis)
	assert_gt(suelo, t.sea_level, "ningún extremo del casco cae al agua")
	var quilla := w.origin.y - LandmarkPlanner.WRECK_KEEL * w.basis.y.y
	assert_between(suelo - quilla, 0.3, 1.4, "la quilla enterrada menos de metro y medio: el casco se ve")
	var obs: Array = LandmarkPlanner.wreck_obstacles(w)
	assert_eq(obs.size(), 3, "el casco largo es tres obstáculos a lo largo de la quilla")

func test_los_circulos_de_piedras() -> void:
	var cs: Array = h["circulos"]
	assert_eq(cs.size(), LandmarkPlanner.CIRCLE_COUNT)
	var camp := Vector2(t.spawn.x, t.spawn.z)
	for c in cs:
		var p := Vector2(c.x, c.z)
		assert_gt(p.distance_to(camp), LandmarkPlanner.CIRCLE_MIN_CAMP, "lejos del campamento")
		assert_lt(t.slope_deg(p.x, p.y), LandmarkPlanner.CIRCLE_MAX_SLOPE + 0.1, "en llano")
	assert_gt(Vector2(cs[0].x, cs[0].z).distance_to(Vector2(cs[1].x, cs[1].z)), LandmarkPlanner.CIRCLE_MIN_APART)
	var stones: Array = h["veg"]["menhir"]
	assert_eq(stones.size(), LandmarkPlanner.CIRCLE_STONES * cs.size())
	var fallen := 0
	for s in stones:
		var near := INF
		for c in cs: near = minf(near, Vector2(s.origin.x, s.origin.z).distance_to(Vector2(c.x, c.z)))
		assert_almost_eq(near, LandmarkPlanner.CIRCLE_RADIUS, 0.5, "en la ronda")
		if (s as Transform3D).basis.y.normalized().dot(Vector3.UP) < 0.5: fallen += 1
	assert_eq(fallen, cs.size(), "uno caído por círculo")

func test_misma_semilla_mismos_hitos() -> void:
	var h2 := LandmarkPlanner.plan(t, 1234)
	assert_eq(h2["circulos"], h["circulos"])
	assert_eq(h2["naufragio"], h["naufragio"])

func test_las_zonas_libres() -> void:
	assert_eq(h["clear"].size(), 2 + h["circulos"].size())
	assert_true(LandmarkPlanner.in_clear(h["clear"], Vector2(h["circulos"][0].x, h["circulos"][0].z)))
	assert_false(LandmarkPlanner.in_clear(h["clear"], Vector2(t.spawn.x, t.spawn.z)))
