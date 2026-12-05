extends GutTest
## La fauna (paso 12a; docs/ALDEANOS.md 5.21): dónde vive (sin mover el bosque ni gastar el azar de
## nadie), cómo crece la manada (logística, como Manor Lords: sin crías con menos de 2, nunca más que
## el tope), que se guarda, y el ciervo que pasta, se alerta y huye con los suyos.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234)
	t.layers["forest"] = VegetationPlanner.forest_layer(t, 1234)

func test_los_lugares_salen_del_lugar_y_no_mueven_nada() -> void:
	var forest: PackedFloat32Array = (t.layers["forest"] as PackedFloat32Array).duplicate()
	var a := WildlifePlanner.places(t, 1234, t.spawn)
	var b := WildlifePlanner.places(t, 1234, t.spawn)
	assert_eq(str(a), str(b), "la misma semilla, los mismos lugares")
	assert_eq(t.layers["forest"], forest, "elegir los lugares no toca el bosque")
	var deer := a.filter(func(p): return p.especie == "ciervo")
	assert_between(deer.size(), 2, WildlifePlanner.KINDS.ciervo.cuantos, "hay manchones de ciervos")
	for p in deer:
		var d := Vector2(p.centro.x - t.spawn.x, p.centro.z - t.spawn.z).length()
		assert_between(d, 60.0, 230.0, "ni encima del campamento ni en la otra punta")
		assert_true(WildlifePlanner.ground_ok(t, p.centro.x, p.centro.z), "en suelo andable")
	for i in deer.size():
		for j in range(i + 1, deer.size()):
			assert_gt(Vector2(deer[i].centro.x - deer[j].centro.x, deer[i].centro.z - deer[j].centro.z).length(), 69.9, "separados")
	assert_ne(str(WildlifePlanner.places(t, 99, t.spawn)), str(a), "otra semilla desempata distinto")

func test_las_crias() -> void:
	assert_eq(Wildlife.births(0.1, 1, 8, 0), 0.0, "uno solo no tiene crías")
	assert_eq(Wildlife.births(0.1, 8, 8, 0), 0.0, "lleno, no")
	assert_almost_eq(Wildlife.births(0.1, 4, 8, 1), 0.1 * 4 * 0.5 * Wildlife.SEASON_BIRTHS[1], 0.0001)
	assert_gt(Wildlife.births(0.1, 4, 8, 0), Wildlife.births(0.1, 4, 8, 3), "más en primavera que en invierno")
	var avg := 0.0
	for k in Wildlife.SEASON_BIRTHS: avg += float(k)
	assert_almost_eq(avg / 4.0, 1.0, 0.0001, "en el año, en promedio, la r de la especie")

func _wild(day := 1) -> Wildlife:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "ciervo", "centro": Vector3(100, 5, 100), "radio": 18.0, "tope": 8, "inicial": 3},
		{"i": 1, "especie": "ciervo", "centro": Vector3(300, 5, 100), "radio": 18.0, "tope": 8, "inicial": 1}], 1234, day)
	return w

func test_la_manada_crece_hasta_su_tope() -> void:
	var w := _wild()
	assert_eq([w.count(0), w.count(1)], [3, 1], "la población inicial")
	assert_true(w.of_place(0).all(func(a): return Vector2(a.pos.x - 100, a.pos.z - 100).length() <= 18.0), "cerca de su manchón")
	var days := [3]
	w.new_day(29)
	days.append(w.count(0))
	assert_between(w.count(0), 4, 8, "en un año creció")
	w.new_day(29 * 6)
	assert_eq(w.count(0), 8, "y llega al tope")
	assert_eq(w.count(1), 1, "uno solo no tiene crías")
	# El mismo año de a un día o de un saque: lo mismo (sin azar en las crías)
	var a := _wild()
	var b := _wild()
	for d in range(2, 40): a.new_day(d)
	b.new_day(39)
	assert_eq([a.count(0), a.next_id], [b.count(0), b.next_id], "de a un día o de un saque, lo mismo")
	assert_eq(str(a.of_place(0).map(func(x): return x.pos)), str(b.of_place(0).map(func(x): return x.pos)), "y en los mismos lugares")

func test_se_guarda() -> void:
	var w := _wild()
	w.new_day(20)
	var r := Wildlife.new()
	r.load_state(JSON.parse_string(JSON.stringify(w.save_state())))
	r.setup(w.places, 1234, 20)
	assert_eq(r.animals.size(), w.animals.size(), "los mismos animales")
	assert_eq(r.count(0), w.count(0))
	assert_eq(r.next_id, w.next_id)
	var id: int = w.animals.keys()[0]
	assert_almost_eq((r.animals[id].pos as Vector3).distance_to(w.animals[id].pos), 0.0, 0.02, "donde estaba")
	assert_eq(r.animals[id].macho, w.animals[id].macho)
	r.new_day(40)
	w.new_day(40)
	assert_eq(r.count(0), w.count(0), "y sigue creciendo igual")
	var old := Wildlife.new()
	old.setup(w.places, 1234, 20)
	assert_eq(old.count(0), 3, "una partida vieja sin fauna arranca con la población inicial")

## Un terreno plano y andable, de 160 m de lado.
func _flat() -> TerrainData:
	var f := TerrainData.new(80, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _sim(pp: People) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	return autofree(sim)

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.id = 900 + randi() % 1000
	p.name = "Ana"
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	return p

func test_pasta_se_alerta_y_huye_con_los_suyos() -> void:
	var flat := _flat()
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "ciervo", "centro": Vector3(80, 5, 80), "radio": 18.0, "tope": 8, "inicial": 4}], 7, 10)
	var pp := People.new()
	var sim := _sim(pp)
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	autofree(run)
	for i in 40: run.tick(0.25)
	var ids: Array = w.animals.keys()
	assert_true(ids.all(func(id): return run.state(id) in ["pasta", "camina", "quieto"]), "solos, pastan y pasean")
	# Alguien a 20 m del primero: levanta la cabeza
	var first: Dictionary = w.animals[ids[0]]
	var dir := Vector3(1, 0, 0)
	var p := pp.add(_person(first.pos + dir * 20.0))
	for i in 3: run.tick(0.25)
	assert_eq(run.state(ids[0]), "alerta", "a 20 m, alerta")
	# Se acerca a 8 m: sale corriendo para el otro lado, y los de su manada con él
	p.position = first.pos + dir * 8.0
	var from: Vector3 = first.pos
	for i in 4: run.tick(0.25)
	assert_eq(run.state(ids[0]), "huye", "a 8 m, huye")
	for i in 12: run.tick(0.25)
	assert_lt(first.pos.x, from.x - 5.0, "corre para el otro lado")
	assert_true(ids.all(func(id): return run.state(id) in ["huye", "alerta"]), "la manada huye con él")
	assert_gt(run.speed(ids[0]), 3.0, "corriendo")
	# Lejos, mira un rato y vuelve a pastar; nadie se metió en el agua ni salió del mapa
	pp.remove(p.id)
	for i in 400: run.tick(0.25)
	assert_true(ids.all(func(id): return run.state(id) in ["pasta", "camina", "quieto"]), "pasado el susto, vuelve a pastar")
	assert_lt(Vector2(first.pos.x - 80, first.pos.z - 80).length(), 18.0 * WildlifeRun.HOME_PULL + 12.0, "y a su manchón")

func test_el_tiempo_no_depende_de_la_velocidad() -> void:
	var flat := _flat()
	var res: Array = []
	for step in [0.05, 1.0]:
		var w := Wildlife.new()
		w.setup([{"i": 0, "especie": "ciervo", "centro": Vector3(80, 5, 80), "radio": 18.0, "tope": 8, "inicial": 1}], 3, 10)
		var pp := People.new()
		var run := WildlifeRun.new()
		run.setup(w, flat, _sim(pp))
		autofree(run)
		var a: Dictionary = w.animals.values()[0]
		var p := pp.add(_person(a.pos + Vector3(6, 0, 0)))
		var n := int(round(6.0 / step))
		for i in n: run.tick(step)
		res.append(run.state(a.id))
	assert_eq(res, ["huye", "huye"], "a velocidad 1 o 30, el susto no se saltea")

func test_las_patas_y_los_pasos() -> void:
	assert_eq(WildlifeView.gait_for(0.1, ""), "", "quieto")
	assert_eq(WildlifeView.gait_for(0.3, ""), "caminar")
	assert_eq(WildlifeView.gait_for(0.15, "caminar"), "caminar", "sin parpadear al frenar")
	assert_eq(WildlifeView.gait_for(3.0, "caminar"), "correr")
	assert_eq(WildlifeView.gait_for(2.0, "correr"), "correr", "sin parpadear entre correr y caminar")
	assert_eq(WildlifeView.idle_for("pasta"), "pastar")
	assert_eq(WildlifeView.idle_for("alerta"), "alerta")
	assert_almost_eq(WildlifeRun.turn(0.0, PI / 2.0, 1.0, 0.5), 0.5, 0.0001, "gira de a poco")
	assert_almost_eq(WildlifeRun.turn(3.0, -3.0, 10.0, 1.0), -3.0, 0.0001, "por el lado corto")
