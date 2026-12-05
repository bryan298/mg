extends GutTest
## La pelea con los lobos (paso 12c; docs/ALDEANOS.md 5.21): lo que tiene que salir de la aritmética,
## medido en miles de peleas con su semilla. Un lobo contra el que tiene el hacha: queda herido y el lobo
## huye. Desarmado y alcanzado: herido si la persecución es corta, caído si es larga. Una manada de tres:
## casi siempre caído. Y nadie muere en el acto: los lobos sueltan al caído.

func _runs(wolves: int, armed: bool, chase: float, n := 1500) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var fallen := 0
	var min_life := INF
	var wolves_fled := 0
	for i in n:
		var r := Fight.simulate(wolves, armed, chase, rng)
		if r.caido: fallen += 1
		min_life = minf(min_life, float(r.vida))
		if not r.caido and r.vida < 100.0 and armed: wolves_fled += 1
	return {"caido": float(fallen) / n, "min": min_life, "huyeron": float(wolves_fled) / n}

func test_un_lobo_contra_el_que_tiene_el_hacha() -> void:
	var r := _runs(1, true, 0.0)
	assert_lt(r.caido, 0.15, "casi nunca cae: %.2f" % r.caido)
	assert_gt(r.huyeron, 0.8, "el lobo herido se va: %.2f" % r.huyeron)

func test_desarmado_lo_salva_la_carrera_corta() -> void:
	var short: float = _runs(1, false, 6.0).caido
	var long: float = _runs(1, false, 15.0).caido
	assert_lt(short, 0.1, "alcanzado cerca del borde: herido")
	assert_between(long, 0.1, 0.5, "alcanzado adentro del territorio: a veces cae (al que corre le cuesta morder)")

func test_una_manada_de_tres() -> void:
	assert_between(_runs(3, false, 6.0).caido, 0.3, 0.7, "tres lobos, cerca del borde: la mitad de las veces cae")
	assert_gt(_runs(3, false, 15.0).caido, 0.9, "tres lobos y una carrera larga: cae")

func test_nadie_muere_en_el_acto() -> void:
	for c in [[1, true, 0.0], [1, false, 30.0], [3, false, 30.0], [3, true, 0.0]]:
		assert_gt(_runs(c[0], c[1], c[2]).min, 0.0, "los lobos sueltan al caído: %s" % str(c))

func test_quien_se_defiende() -> void:
	assert_true(Fight.armed_step({"k": "trabajar", "anim": "talar"}), "talando o picando")
	assert_true(Fight.armed_step({"k": "partir"}))
	assert_true(Fight.armed_step({"k": "construir"}))
	assert_false(Fight.armed_step({"k": "trabajar", "anim": "juntar"}), "juntando bayas, no")
	assert_false(Fight.armed_step({"k": "ir"}), "caminando, no")
	assert_false(Fight.armed_step({"k": "enterrar", "lugar": -1}), "echando en la fosa, no")
