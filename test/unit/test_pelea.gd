extends GutTest
## La pelea con los lobos (paso 12c; docs/ALDEANOS.md 5.21): lo que tiene que salir de la aritmética,
## medido en miles de peleas con su semilla. Un lobo contra el que tiene el hacha: queda herido y el lobo
## huye. Desarmado y alcanzado: herido si la persecución es corta, caído si es larga. Una manada de tres:
## casi siempre caído. Desde el 6-dic (decisión del usuario, 5.24): al que cae lo rematan con una chance que
## crece con la manada (10, 25 y 50 %) y si no lo dejan a punto de morir; al que pelea con la herramienta,
## nunca. Las bandas de cuántos caen se corrieron con la mordida más seguida (BITE_S 1,3 → 1,15), un punto
## intermedio: lo medido antes y después está en docs/ALDEANOS.md 5.24.

func _runs(wolves: int, armed: bool, chase: float, n := 1500) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var fallen := 0
	var dead := 0
	var alive_min := INF   ## la vida más baja de un caído que quedó vivo
	var alive_max := -INF  ## y la más alta
	var min_life := INF
	var wolves_fled := 0
	for i in n:
		var r := Fight.simulate(wolves, armed, chase, rng)
		if r.caido: fallen += 1
		if r.get("muerto", false): dead += 1
		elif r.caido:
			alive_min = minf(alive_min, float(r.vida))
			alive_max = maxf(alive_max, float(r.vida))
		min_life = minf(min_life, float(r.vida))
		if not r.caido and r.vida < 100.0 and armed: wolves_fled += 1
	return {"caido": float(fallen) / n, "muerto": float(dead) / n, "min": min_life, "vivo_min": alive_min, "vivo_max": alive_max, "huyeron": float(wolves_fled) / n}

func test_un_lobo_contra_el_que_tiene_el_hacha() -> void:
	var r := _runs(1, true, 0.0)
	assert_lt(r.caido, 0.15, "casi nunca cae: %.2f" % r.caido)
	assert_gt(r.huyeron, 0.8, "el lobo herido se va: %.2f" % r.huyeron)

func test_desarmado_lo_salva_la_carrera_corta() -> void:
	var short: float = _runs(1, false, 6.0).caido
	var long: float = _runs(1, false, 15.0).caido
	assert_lt(short, 0.1, "alcanzado cerca del borde: herido")
	assert_between(long, 0.2, 0.5, "alcanzado adentro del territorio: a veces cae (al que corre le cuesta morder; antes del 6-dic, 18 %%): %.2f" % long)

func test_una_manada_de_tres() -> void:
	var near: float = _runs(3, false, 6.0).caido
	assert_between(near, 0.45, 0.75, "tres lobos, cerca del borde: más de la mitad de las veces cae (antes del 6-dic, 42 %%): %.2f" % near)
	assert_gt(_runs(3, false, 15.0).caido, 0.9, "tres lobos y una carrera larga: cae")

func test_al_que_pelea_no_lo_rematan() -> void:
	for c in [[1, true, 0.0], [3, true, 0.0]]:
		var r := _runs(c[0], c[1], c[2])
		assert_eq(r.muerto, 0.0, "con la herramienta en la mano: %s" % str(c))
		assert_gt(r.min, 0.0, "nadie muere en el acto: %s" % str(c))

func test_la_manada_remata_segun_cuantos_son() -> void:
	var three := _runs(3, false, 30.0)
	assert_gt(three.caido, 0.95)
	assert_between(three.muerto, 0.42, 0.58, "tres lobos lo voltean: la mitad de las veces lo matan: %.2f" % three.muerto)
	var two := _runs(2, false, 30.0)
	assert_between(two.muerto / maxf(two.caido, 0.001), 0.18, 0.32, "dos lobos: una de cada cuatro: %.2f" % (two.muerto / maxf(two.caido, 0.001)))
	var one := _runs(1, false, 30.0)
	assert_between(one.muerto / maxf(one.caido, 0.001), 0.04, 0.17, "uno: una de cada diez: %.2f" % (one.muerto / maxf(one.caido, 0.001)))
	assert_lte(three.vivo_max, Fight.NEAR_DEATH, "al que sueltan, lo dejan a punto de morir")
	assert_gt(three.vivo_min, 0.0, "pero vivo")

func test_la_chance_de_rematar() -> void:
	assert_eq(Fight.finish_chance(0, false), 0.0)
	assert_almost_eq(Fight.finish_chance(1, false), 0.10, 0.001)
	assert_almost_eq(Fight.finish_chance(2, false), 0.25, 0.001)
	assert_almost_eq(Fight.finish_chance(3, false), 0.50, 0.001)
	assert_almost_eq(Fight.finish_chance(5, false), 0.50, 0.001, "más de tres, como tres")
	assert_eq(Fight.finish_chance(3, true), 0.0, "armado, nunca")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var before := rng.state
	assert_false(Fight.finishes(rng, 3, true))
	assert_eq(rng.state, before, "sin chance no gasta el azar")

func test_quien_se_defiende() -> void:
	assert_true(Fight.armed_step({"k": "trabajar", "anim": "talar"}), "talando o picando")
	assert_true(Fight.armed_step({"k": "partir"}))
	assert_true(Fight.armed_step({"k": "construir"}))
	assert_false(Fight.armed_step({"k": "trabajar", "anim": "juntar"}), "juntando bayas, no")
	assert_false(Fight.armed_step({"k": "ir"}), "caminando, no")
	assert_false(Fight.armed_step({"k": "enterrar", "lugar": -1}), "echando en la fosa, no")
