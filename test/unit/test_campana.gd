extends GutTest
## La campana (paso 12c-3; docs/ALDEANOS.md 5.21, panel ALARM): el más cerca corre a tocarla, los demás
## se meten en la casa o la carpa más cerca y se quedan mientras suene; con "Ya pasó" vuelven. Lo que
## arregló el revisor: con hambre o sed salen, se calla sola, se guarda tocada, si al que toca lo cortan
## la toca otro, y al caído lo levantan aunque suene.

func _person(at: Vector3, years := 30.0) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Una campana en (40, 5, 40) y dos chozas terminadas (sin `chozas`, ninguna casa); la gente en `pp`.
func _world(pp: People, chozas := true) -> Array:
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var bell := s.place("campana", Vector3(40, 5, 40))
	s.get_site(bell).estado = "lista"
	for at in ([Vector3(20, 5, 20), Vector3(60, 5, 20)] if chozas else []):
		var h := s.get_site(s.place("choza", at))
		h.estado = "lista"
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.tents = [Vector3(80, 5, 80)]
	sim.camp = Vector3(82, 5, 82)
	add_child_autofree(sim)
	return [sim, s, bell]

func _run(sim: PeopleSim, secs: float) -> void:
	for i in int(secs / 0.1): sim.step(0.1)

func test_la_tocan_y_todos_adentro() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var folks: Array = []
	for at in [Vector3(44, 5, 44), Vector3(30, 5, 30), Vector3(55, 5, 30), Vector3(36, 5, 52)]:
		var q := pp.add(_person(at))
		q.plan = [Plan.wait(600.0, "junta bayas")]
		folks.append(q)
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var s: Sites = x[1]
	var bell: int = x[2]
	s.set_ringing(bell, true)
	var ringer: Person = null
	for i in 400:
		sim.step(0.1)
		for q in folks:
			if String(q.current_step().get("k", "")) == "tocar_campana": ringer = q
		if ringer: break
	assert_eq(ringer, folks[0], "la toca el más cerca")
	_run(sim, 60.0)
	assert_true(folks.all(func(q): return q.hidden()), "todos adentro, también el que tocó: %s" % str(folks.map(func(q): return q.current_step().get("que", ""))))
	assert_true(bool(s.get_site(bell).get("tocada", false)), "tocada")
	var r := Sites.new()
	r.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_true(r.ringing(bell) and bool(r.get_site(bell).get("tocada", false)), "se guarda sonando y tocada (al cargar nadie la vuelve a tocar)")
	s.set_ringing(bell, false)
	_run(sim, 3.0)
	assert_true(folks.all(func(q): return not q.hidden()), "ya pasó: salen")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Sin carpas (8-dic, docs/ALDEANOS.md 5.57): sin ninguna casa, el refugio de la campana es la manta de cada uno, a la
## vista; se quedan ahí mientras suena y con "Ya pasó" vuelven a lo suyo. En una partida la campana llega con la casa
## comunal, que pide dos chozas (docs/AYUNTAMIENTO.md): esto es lo que pasa si después se demuelen. El caso con casas lo
## prueban test_la_tocan_y_todos_adentro y sonda_campana.
func test_sin_casas_a_su_manta_a_la_vista() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var folks: Array = []
	for at in [Vector3(44, 5, 44), Vector3(30, 5, 30), Vector3(55, 5, 30)]:
		var q := pp.add(_person(at))
		q.plan = [Plan.wait(600.0, "junta bayas")]
		folks.append(q)
	var x := _world(pp, false)
	var sim: PeopleSim = x[0]
	var s: Sites = x[1]
	var bell: int = x[2]
	sim.mantas = [Vector3(76, 5, 80), Vector3(80, 5, 76), Vector3(84, 5, 80)]
	s.set_ringing(bell, true)
	_run(sim, 120.0)
	assert_true(bool(s.get_site(bell).get("tocada", false)), "la tocaron")
	var spots := {}
	for q in folks:
		var st: Dictionary = q.current_step()
		assert_eq(String(st.get("k", "")), "refugiarse", "se refugia: %s" % str(st))
		assert_true(st.get("raso", false) == true and not q.hidden(), "al raso, a la vista: %s" % str(st))
		var manta: Vector3 = sim.manta_of(q)
		assert_lt(Vector2(q.position.x, q.position.z).distance_to(Vector2(manta.x, manta.z)), 1.0, "junto a su manta")
		spots[manta] = true
	assert_eq(spots.size(), folks.size(), "cada uno en la suya")
	_run(sim, 10.0)
	assert_true(folks.all(func(q): return String(q.current_step().get("k", "")) == "refugiarse"), "se quedan mientras suena")
	s.set_ringing(bell, false)
	_run(sim, 3.0)
	assert_true(folks.all(func(q): return String(q.current_step().get("k", "")) != "refugiarse"), "ya pasó: vuelven a lo suyo")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_con_hambre_sale_y_se_calla_sola() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(30, 5, 30)))
	a.plan = [Plan.wait(600.0, "junta bayas")]
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var s: Sites = x[1]
	var bell: int = x[2]
	s.set_ringing(bell, true)
	_run(sim, 40.0)
	var b := pp.add(_person(Vector3(31, 5, 31)))   # otro, adentro con la campana, con hambre
	b.plan = [Plan.shelter(-1, 1.0, "se refugia: suena la campana", Vector3.INF, bell)]
	b.step = 0
	b.needs.saciedad = PeopleBalance.URGENT - 1.0
	_run(sim, 1.0)
	assert_ne(String(b.current_step().get("k", "")), "refugiarse", "con hambre, sale a comer")
	# Pasan las horas: se calla sola
	Clock.hour = 10.0 + PeopleSim.BELL_MAX_H + 0.5
	_run(sim, 1.0)
	assert_false(s.ringing(bell), "a las %d horas se calla sola" % int(PeopleSim.BELL_MAX_H))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_si_cortan_al_que_toca_la_toca_otro() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(44, 5, 44)))
	var b := pp.add(_person(Vector3(30, 5, 30)))
	for q in [a, b]: q.plan = [Plan.wait(600.0, "espera")]
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var s: Sites = x[1]
	var bell: int = x[2]
	s.set_ringing(bell, true)
	_run(sim, 0.5)
	assert_true(a.plan.any(func(st): return st.get("k") == "tocar_campana"), "va el más cerca")
	sim.interrupt(a)   # algo lo corta antes de tocar
	a.plan = [Plan.wait(600.0, "otra cosa")]
	a.step = 0
	var rung := false
	for i in 600:
		sim.step(0.1)
		if String(b.current_step().get("k", "")) == "tocar_campana" or String(a.current_step().get("k", "")) == "tocar_campana": rung = true
		if bool(s.get_site(bell).get("tocada", false)): break
	assert_true(rung and bool(s.get_site(bell).get("tocada", false)), "la tocó alguien (no queda sonando muda)")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El que salió a comer con la campana sonando vuelve adentro apenas termina: no se queda una hora afuera haciendo
## mandados (la auditoría del 7-dic: ya comido, salía a llenar la despensa o con la carretilla, con la campana sonando).
func test_el_que_salio_a_comer_no_se_queda_haciendo_mandados() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(30, 5, 30)))
	a.plan = [Plan.wait(600.0, "junta bayas")]
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var s: Sites = x[1]
	var bell: int = x[2]
	s.set_ringing(bell, true)
	_run(sim, 2.0)
	var b := pp.add(_person(Vector3(31, 5, 31)))
	sim._bell_out[b.id] = sim.now_hours()   # salió a comer hace un rato
	b.plan = [Plan.go_to(Vector3(10, 5, 50), "va a buscar carne para su choza"), Plan.take(0, Vector3(10, 5, 50), "agarra carne"), Plan.wait(600.0, "lleva carne a su choza")]
	b.step = 0
	_run(sim, 1.0)
	assert_true(_has_shelter(b), "ya comido, adentro: %s" % str(b.current_step()))
	var c := pp.add(_person(Vector3(32, 5, 32)))
	sim._bell_out[c.id] = sim.now_hours()   # sigue comiendo: lo dejan
	c.plan = [Plan.wait(30.0, "se sienta a comer"), {"k": "comer", "s": 10.0, "que": "come"}]
	c.step = 0
	_run(sim, 1.0)
	assert_false(_has_shelter(c), "mientras come, lo dejan")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func _has_shelter(q: Person) -> bool:
	for i in range(q.step, q.plan.size()):
		if String(q.plan[i].get("k", "")) == "refugiarse": return true
	return q.hidden()
