extends GutTest
## El suelo de la isla (SoilPlanner): la sal, el agua de abajo y la fertilidad.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _land(i: int) -> bool:
	var wl: PackedFloat32Array = t.layers["water_level"]
	return t.heights[i] >= wl[i]

func test_las_capas_existen_y_van_de_0_a_1() -> void:
	for k in ["fertility", "groundwater", "salt"]:
		assert_true(t.layers.has(k), "capa " + k)
		var L: PackedFloat32Array = t.layers[k]
		assert_eq(L.size(), t.heights.size(), "un valor por vértice: " + k)
		for i in range(0, L.size(), 7):
			assert_between(L[i], 0.0, 1.0)

func test_bajo_el_agua_no_se_cultiva_ni_se_cava_un_pozo() -> void:
	var wl: PackedFloat32Array = t.layers["water_level"]
	var seen := 0
	for i in t.heights.size():
		if t.heights[i] >= wl[i]: continue
		seen += 1
		assert_eq(t.layers["fertility"][i], 0.0)
		assert_eq(t.layers["groundwater"][i], 0.0)
		if wl[i] <= t.sea_level + 0.1: assert_eq(t.layers["salt"][i], 1.0, "el mar es sal")
	assert_gt(seen, 1000)

func test_la_costa_es_salada_y_tierra_adentro_no() -> void:
	var g := SoilPlanner.grid(t)
	var sea := PackedByteArray()
	sea.resize(g.n * g.n)
	for i in g.n * g.n:
		sea[i] = 1 if g.h[i] < g.wl[i] and g.wl[i] <= t.sea_level + 0.1 else 0
	var d := SoilPlanner.distance(sea, g.n, g.step)
	var near := []
	var far := []
	for i in g.n * g.n:
		if sea[i] == 1 or g.h[i] < g.wl[i]: continue
		if d[i] < 10.0: near.append(t.layers["salt"][i])
		elif d[i] > 120.0: far.append(t.layers["salt"][i])
	assert_gt(near.size(), 20)
	assert_gt(far.size(), 100)
	assert_gt(near.reduce(func(a, b): return a + b, 0.0) / near.size(), 0.8, "junto al mar, sal")
	assert_eq(far.max(), 0.0, "a más de 120 m del mar, nada de sal")

func test_reparto_de_la_tierra() -> void:
	var land := 0
	var good := 0
	var poor := 0
	var wells := 0
	for i in t.heights.size():
		if not _land(i): continue
		land += 1
		var f: float = t.layers["fertility"][i]
		if f > 0.6: good += 1
		if f < 0.2: poor += 1
		if t.layers["groundwater"][i] > 0.5: wells += 1
	assert_between(float(good) / land, 0.12, 0.55, "tierra buena: ni rara ni en todos lados")
	assert_between(float(poor) / land, 0.1, 0.5, "y hay tierra pobre (costa, lomas, roca)")
	assert_between(float(wells) / land, 0.15, 0.7, "agua de pozo en parte de la isla")

func test_cerca_del_campamento_hay_tierra_buena_y_agua_dulce() -> void:
	for s in [1234, 7, 99]:
		var ti := IslandGenerator.generate(s, 128, 8.0)
		var good := false
		var well := false
		var n := ti.size + 1
		for i in ti.heights.size():
			var p := Vector2((i % n) * ti.cell, (i / n) * ti.cell)
			if p.distance_to(Vector2(ti.spawn.x, ti.spawn.z)) > 200.0: continue
			if ti.layers["fertility"][i] > 0.6: good = true
			if ti.layers["groundwater"][i] > 0.5 and ti.layers["salt"][i] < SoilPlanner.BRACKISH: well = true
		assert_true(good, "semilla %d: tierra buena a menos de 200 m del campamento" % s)
		assert_true(well, "semilla %d: un lugar para un pozo de agua dulce" % s)

func test_misma_semilla_mismo_suelo() -> void:
	var a := IslandGenerator.generate(55, 64, 16.0)
	var b := IslandGenerator.generate(55, 64, 16.0)
	assert_eq(a.layers["fertility"], b.layers["fertility"])
	assert_eq(a.layers["groundwater"], b.layers["groundwater"])

func test_la_sal_va_de_plena_a_nada() -> void:
	assert_eq(SoilPlanner.salt_of(0.0, 0.0), 1.0)
	assert_eq(SoilPlanner.salt_of(200.0, 0.0), 0.0)
	assert_gt(SoilPlanner.salt_of(30.0, 0.0), SoilPlanner.salt_of(50.0, 0.0), "baja al alejarse del mar")

func test_lo_llano_bajo_y_humedo_es_lo_mejor() -> void:
	var vega := SoilPlanner.fertility_of(4.0, -3.0, 2.0, 0.0, 0.8, 0.0, 0.0)
	var ladera := SoilPlanner.fertility_of(12.0, 0.0, 30.0, 0.0, 0.3, 0.0, 0.0)
	var cumbre := SoilPlanner.fertility_of(24.0, 4.0, 8.0, 0.0, 0.1, 0.0, 0.0)
	var roca := SoilPlanner.fertility_of(10.0, 0.0, 5.0, 1.0, 0.5, 0.0, 0.0)
	assert_gt(vega, 0.75)
	assert_lt(ladera, 0.15, "en la ladera el suelo es delgado")
	assert_lt(cumbre, vega - 0.3, "en lo alto, peor")
	assert_lt(roca, 0.2, "en la roca de la costa alta, casi nada")
	assert_eq(SoilPlanner.fertility_of(4.0, -3.0, 2.0, 0.0, 0.8, 1.0, 0.0), 0.0, "la sal la quema")

func test_el_lago_y_la_hondonada_suben_el_agua() -> void:
	var lejos := SoilPlanner.groundwater_of(8.0, 0.0, 400.0, 3.0, 0.0, 0.0)
	assert_gt(SoilPlanner.groundwater_of(8.0, 0.0, 10.0, 3.0, 0.0, 0.0), lejos + 0.3, "junto al lago")
	assert_gt(SoilPlanner.groundwater_of(8.0, -5.0, 400.0, 3.0, 0.0, 0.0), lejos + 0.15, "en la hondonada")
	assert_lt(SoilPlanner.groundwater_of(22.0, 5.0, 400.0, 3.0, 0.0, 0.0), lejos, "en la loma alta, menos")

func test_el_suelo_en_palabras() -> void:
	assert_eq(SoilPlanner.describe({"fertility": 0.8, "groundwater": 0.6, "salt": 0.0}), "Tierra muy buena (80 %) · agua cerca (60 %) · dulce")
	assert_eq(SoilPlanner.describe({"fertility": 0.1, "groundwater": 0.9, "salt": 0.7}), "Tierra pobre (10 %) · agua a flor de tierra (90 %) · salobre")
	assert_eq(SoilPlanner.describe({"fertility": 0.5, "groundwater": 0.1, "salt": 0.0}), "Tierra buena (50 %) · sin agua de pozo (10 %)", "sin agua, no se dice si es dulce")

func test_distancia_y_promedio() -> void:
	var mark := PackedByteArray()
	mark.resize(25)
	mark[12] = 1   # el centro de una grilla de 5 × 5
	var d := SoilPlanner.distance(mark, 5, 2.0)
	assert_eq(d[12], 0.0)
	assert_eq(d[14], 4.0, "dos celdas a la derecha")
	assert_almost_eq(d[18], 2.0 * 1.41421, 0.01, "una en diagonal")
	var flat := PackedFloat32Array()
	flat.resize(25)
	flat.fill(3.0)
	var b := SoilPlanner.box_blur(flat, 5, 2)
	for v in b: assert_almost_eq(v, 3.0, 0.0001, "un campo parejo no cambia")
