extends GutTest
## La isla (IslandGenerator + TerrainData). Se genera a resolución baja (128 celdas
## de 8 m, el mismo mundo de 1024 m) para que la prueba sea rápida.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func test_misma_semilla_misma_isla() -> void:
	var t2 := IslandGenerator.generate(1234, 128, 8.0)
	assert_eq(t.heights, t2.heights)
	var t3 := IslandGenerator.generate(99, 128, 8.0)
	assert_ne(t.heights, t3.heights, "otra semilla, otra isla")

func test_los_bordes_son_mar() -> void:
	var w := t.world_size()
	for p in [Vector2(5, 5), Vector2(w - 5, 5), Vector2(5, w - 5), Vector2(w - 5, w - 5), Vector2(w / 2, 4)]:
		assert_lt(t.get_height(p.x, p.y), -3.0, "el borde %s es mar" % p)

func test_el_claro_del_campamento_es_tierra_llana() -> void:
	assert_gt(t.spawn.y, 1.5, "el campamento queda arriba del agua")
	assert_lt(t.spawn.y, 8.0)
	for a in 8:
		var q := t.spawn + Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * 25.0
		assert_false(t.is_water(q.x, q.z), "a 25 m del campamento hay tierra")
		assert_lt(t.slope_deg(q.x, q.z), 12.0, "y es llano para construir")

func test_la_colina_del_faro() -> void:
	var f: Vector3 = t.landmarks["faro"]
	assert_gt(f.y, 15.0, "el faro está en alto")
	assert_lt(t.slope_deg(f.x, f.z), 15.0, "la cima es llana para la torre")
	var lejos := Vector2(f.x, f.z).distance_to(Vector2(t.spawn.x, t.spawn.z))
	assert_gt(lejos, 150.0, "el faro queda lejos del campamento")

func test_tamaño_razonable() -> void:
	var lf := t.land_fraction()
	assert_between(lf, 0.25, 0.6, "la isla ocupa una parte del mundo (%.2f)" % lf)
	assert_lt(t.max_height(), 40.0)
	for h in t.heights:
		assert_true(is_finite(h))

func test_la_altura_bilineal_coincide_en_la_grilla() -> void:
	assert_almost_eq(t.get_height(10 * 8.0, 20 * 8.0), t.h_at(10, 20), 0.0001)
	var mid := t.get_height(10.5 * 8.0, 20 * 8.0)
	assert_almost_eq(mid, (t.h_at(10, 20) + t.h_at(11, 20)) / 2.0, 0.0001)
	assert_lt(t.get_height(-50, 100), -5.0, "fuera del mundo: mar")
