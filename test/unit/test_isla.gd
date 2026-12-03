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

func test_hay_acantilados_y_playas() -> void:
	# Recorre la costa: en algunos tramos cae en vertical (acantilado), en otros es playa.
	var big := IslandGenerator.generate(1234, 256, 4.0)
	var cliffs := 0
	var beaches := 0
	var c := Vector2(big.world_size() * 0.5, big.world_size() * 0.5)
	for a in 180:
		var dir := Vector2(cos(a * TAU / 180.0), sin(a * TAU / 180.0))
		var prev_h := big.get_height(c.x, c.y)
		for r in range(0, int(big.world_size() * 0.5), 2):
			var p := c + dir * r
			var h := big.get_height(p.x, p.y)
			if h < 0.0 and prev_h >= 0.0:
				# la orilla: ¿qué alto hay 14 m tierra adentro?
				var q := c + dir * (r - 14)
				if big.get_height(q.x, q.y) > 7.0: cliffs += 1
				elif big.get_height(q.x, q.y) < 3.5: beaches += 1
				break
			prev_h = h
	assert_gt(cliffs, 15, "hay tramos de acantilado (%d de 180)" % cliffs)
	assert_gt(beaches, 15, "y tramos de playa (%d de 180)" % beaches)
	assert_true(big.layers.has("cliff"))

func test_no_quedan_pozos_de_mar_encerrados() -> void:
	# Con estas semillas el ruido de la costa cavaba un pozo tierra adentro (1234: un
	# acantilado de 540 m² hasta −5,5 m rodeado de columnas; 42: un charco de playa)
	for s in [1234, 42]:
		var isla := IslandGenerator.generate(s)
		assert_eq(IslandGenerator.enclosed_sea_cells(isla), 0, "semilla %d: todo el mar llega al mar abierto" % s)

func test_rellenar_un_pozo_hasta_donde_desborda() -> void:
	# Un llano a 2 m con un pozo a −3 en el medio y un borde de 5 m alrededor del pozo,
	# salvo una muesca a 4 m: se llena hasta 4 (por ahí desbordaría), no hasta 5
	var isla := TerrainData.new(10, 1.0)
	for i in isla.heights.size(): isla.heights[i] = 2.0
	for z in 11:
		for x in 11:
			if x == 0 or z == 0 or x == 10 or z == 10: isla.heights[z * 11 + x] = -4.0   # el mar
	for z in range(3, 8):
		for x in range(3, 8):
			isla.heights[z * 11 + x] = 5.0
	for z in range(4, 7):
		for x in range(4, 7):
			isla.heights[z * 11 + x] = -3.0
	isla.heights[5 * 11 + 3] = 4.0   # la muesca
	assert_eq(IslandGenerator.enclosed_sea_cells(isla), 9)
	assert_eq(IslandGenerator.fill_enclosed_sea(isla), 1)
	assert_eq(IslandGenerator.enclosed_sea_cells(isla), 0)
	assert_almost_eq(isla.heights[5 * 11 + 5], 4.0, 0.001, "el fondo sube al nivel de la muesca")
	assert_almost_eq(isla.heights[3 * 11 + 3], 5.0, 0.001, "el borde no se toca")
	assert_almost_eq(isla.heights[1 * 11 + 1], 2.0, 0.001, "el llano tampoco")

func test_el_pozo_vuelve_a_la_altura_de_tierra_adentro() -> void:
	# Con la altura "si no fuera costa" (una meseta a 9 m) el pozo no queda en cráter:
	# vuelve a la meseta, aunque la muesca del borde esté más abajo
	var isla := TerrainData.new(6, 1.0)
	var meseta := PackedFloat32Array()
	meseta.resize(isla.heights.size())
	for z in 7:
		for x in 7:
			var k := z * 7 + x
			meseta[k] = 9.0
			isla.heights[k] = -4.0 if (x == 0 or z == 0 or x == 6 or z == 6) else 9.0
	isla.heights[3 * 7 + 3] = -5.5          # el pozo
	isla.heights[3 * 7 + 1] = 1.0           # una muesca baja hacia el mar
	isla.heights[3 * 7 + 2] = 1.0
	assert_eq(IslandGenerator.fill_enclosed_sea(isla, meseta), 1)
	assert_almost_eq(isla.heights[3 * 7 + 3], 9.0, 0.001, "el fondo vuelve a la meseta")

func test_sin_foso_alrededor_del_pozo_relleno() -> void:
	# Pozo de 3 × 3 a −5,5 con paredes a 5 m (hundidas: tierra adentro serían 9) y una
	# muesca a 1 m hacia el mar. Rellenado, ni el fondo ni las paredes quedan más bajos
	# que la meseta: si solo subiera el fondo, las paredes quedarían como un foso
	var isla := TerrainData.new(12, 1.0)
	var meseta := PackedFloat32Array()
	meseta.resize(isla.heights.size())
	for z in 13:
		for x in 13:
			var k := z * 13 + x
			meseta[k] = 9.0
			var borde := x == 0 or z == 0 or x == 12 or z == 12
			isla.heights[k] = -4.0 if borde else 9.0
			if x >= 4 and x <= 8 and z >= 4 and z <= 8: isla.heights[k] = 5.0
			if x >= 5 and x <= 7 and z >= 5 and z <= 7: isla.heights[k] = -5.5
	for x in range(1, 5): isla.heights[6 * 13 + x] = 1.0   # la muesca
	IslandGenerator.fill_enclosed_sea(isla, meseta)
	for z in range(4, 9):
		for x in range(4, 9):
			assert_almost_eq(isla.heights[z * 13 + x], 9.0, 0.001, "(%d, %d) en la meseta" % [x, z])
	assert_eq(IslandGenerator.enclosed_sea_cells(isla), 0)
