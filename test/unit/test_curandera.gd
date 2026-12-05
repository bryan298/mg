extends GutTest
## La curandera (paso 12d; docs/ALDEANOS.md 5.21; docs/referencias/fase12/salud_4_curandero.jpg): el herido
## que camina va a su mesa y ella le cura la herida (con una hierba si tiene); al caído lo llevan a una de
## sus camas (reservada: dos no van a la misma); ella junta hierbas de su huerta de primavera a otoño.

func test_las_reglas() -> void:
	assert_almost_eq(Healing.heal_factor(-1.0, false, 10.0, false), 1.0, 0.001, "sin curar, como siempre")
	assert_almost_eq(Healing.heal_factor(11.0, true, 10.0, false), Healing.HEAL_HERBS, 0.001, "curado con hierbas")
	assert_almost_eq(Healing.heal_factor(11.0, false, 10.0, false), Healing.HEAL_PLAIN, 0.001, "sin hierbas, menos")
	assert_almost_eq(Healing.heal_factor(9.0, true, 10.0, true), Healing.HEAL_BED, 0.001, "la cura se le pasó; en su cama, igual mejor")
	assert_true(Healing.needs_care(true, 50.0, -1.0, 10.0))
	assert_false(Healing.needs_care(false, 50.0, -1.0, 10.0), "la vida baja por hambre no es una herida")
	assert_false(Healing.needs_care(true, 90.0, -1.0, 10.0), "con mucha vida, no")
	assert_false(Healing.needs_care(true, 50.0, 10.5, 10.0), "con una cura que le dura, no")
	assert_true(Healing.herbs_grow(0) and Healing.herbs_grow(2))
	assert_false(Healing.herbs_grow(3), "en invierno la huerta descansa")
	var s := Sites.new()
	var hut := s.get_site(s.place("curandera", Vector3.ZERO))
	assert_eq(Healing.free_bed(hut, []), 0)
	assert_eq(Healing.free_bed(hut, [0]), 1)
	assert_eq(Healing.free_bed(hut, [0, 1]), -1, "dos camas")

func test_el_plan_se_guarda() -> void:
	var plan := [Plan.await_care(3, Vector3(1, 0, 1), 90.0, "espera"), Plan.treat(7, 3, Vector3.ZERO, "cura"), Plan.garden(3, Vector3.ZERO, "junta"),
		Plan.patient(3, 1, 160.0, "se repone"), Plan.lay_down(7, 3, "acuesta", 1)]
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify(plan)))
	assert_eq(back.map(func(st): return st.k), ["curarse", "curar", "huerta", "paciente", "acostar"])
	assert_eq([back[3].obra, back[3].cama, back[4].cama], [3, 1, 1])
	var p := Person.new()
	p.wounded = true
	p.treated_until = 12.25
	p.treated_herbs = true
	var r := Person.new()
	r.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq([r.wounded, r.treated_until, r.treated_herbs], [true, 12.25, true], "herido y curado, se guarda")

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-12.0, 0.0, -10.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

## Una choza de la curandera en (20, 5, 20) con su curandera; la gente en `pp`.
func _world(pp: People, herbs := 3) -> Array:
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var hut_id := s.place("curandera", Vector3(20, 5, 20))
	var hut := s.get_site(hut_id)
	hut.estado = "lista"
	hut.auto = false
	hut.cupo = 1
	var healer := pp.add(_person(Vector3(20, 5, 24)))
	healer.job = hut_id
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(hut.pos)
	sim.tents = [Vector3(80, 5, 80), Vector3(84, 5, 80)]
	var hp := sim.stocks.drop_pile("hierbas", hut.pos)
	if herbs > 0: sim.stocks.deposit_at(hp, "hierbas", herbs)
	add_child_autofree(sim)
	return [sim, hut, healer, hp]

func test_el_herido_va_a_su_mesa_y_lo_cura() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(40, 5, 30)))
	ana.wounded = true
	ana.health = 50.0
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var hp: int = x[3]
	var seen := {}
	for i in 3000:
		sim.step(0.1)
		seen[String(ana.current_step().get("k", ""))] = true
		if ana.treated_until > 10.0: break
	assert_true(seen.has("curarse"), "fue a sentarse a la mesa: %s" % str(seen.keys()))
	assert_gt(ana.treated_until, 10.0, "la curó")
	assert_true(ana.treated_herbs, "con una hierba")
	assert_eq(int(sim.stocks.piles[hp].n), 3 + int(sim.stats.get("hierbas", 0)) - 1, "gastó una (las que juntó mientras tanto, aparte)")
	assert_eq(int(sim.stats.get("curados", 0)), 1)
	# Curada, se repone más rápido que sin curar
	var b := _person(Vector3.ZERO)
	b.health = 50.0
	assert_gt(Healing.heal_factor(ana.treated_until, true, 10.2, false), Healing.heal_factor(b.treated_until, false, 10.2, false))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_sin_heridos_junta_hierbas_menos_en_invierno() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10   # primavera... no: el día 10 es verano (7 días por estación); también crece
	Clock.hour = 10.0
	var pp := People.new()
	var x := _world(pp, 0)
	var sim: PeopleSim = x[0]
	var hp: int = x[3]
	var healer: Person = x[2]
	for i in 1500: sim.step(0.1)
	assert_gt(int(sim.stocks.piles[hp].n), 0, "juntó hierbas de su huerta")
	Clock.day = 3 * GameClock.DAYS_PER_SEASON + 2   # invierno
	var before: int = int(sim.stocks.piles[hp].n)
	healer.plan = []
	var gardened := false
	for i in 1500:
		sim.step(0.1)
		if String(healer.current_step().get("k", "")) == "huerta": gardened = true
	assert_eq(int(sim.stocks.piles[hp].n), before, "en invierno la huerta descansa")
	assert_false(gardened, "ni va a la huerta")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_al_caido_lo_llevan_a_sus_camas_reservadas() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var fallen: Array = []
	for at in [Vector3(30, 5, 40), Vector3(10, 5, 40), Vector3(20, 5, 44)]:
		var f := pp.add(_person(at))
		f.wounded = true
		fallen.append(f)
	for at in [Vector3(30, 5, 46), Vector3(10, 5, 46), Vector3(20, 5, 50)]:
		var r := pp.add(_person(at))
		r.plan = [Plan.wait(600.0, "espera")]
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var hut: Dictionary = x[1]
	for f in fallen:
		f.health = 18.0
		sim.fall(f)
	for i in 4000:
		sim.step(0.1)
		if fallen.all(func(f): return f.fallen < 0.0): break
	var in_beds: Array = fallen.filter(func(f): return String(f.current_step().get("k", "")) == "paciente")
	var beds: Array = in_beds.map(func(f): return int(f.current_step().cama))
	assert_eq(in_beds.size(), 2, "dos en las camas de la curandera (tiene dos)")
	assert_ne(beds[0], beds[1], "cada uno en su cama")
	assert_true(fallen.all(func(f): return f.fallen < 0.0), "a los tres los levantaron")
	assert_eq(fallen.filter(func(f): return String(f.current_step().get("k", "")) == "reposar").size(), 1, "el tercero, a la cama más cerca")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_la_carta_dice_la_herida() -> void:
	var p := Person.new()
	p.sex = "f"
	p.health = 50.0
	assert_eq(VillagerCard.health_words(p, 10.0), "débil", "la vida baja sin herida (hambre, frío)")
	p.wounded = true
	assert_eq(VillagerCard.health_words(p, 10.0), "herida: tiene que curarse")
	p.treated_until = 10.5
	p.treated_herbs = true
	assert_eq(VillagerCard.health_words(p, 10.0), "herida: la curaron con hierbas")
	p.fallen = 9.9
	p.health = 11.0
	assert_string_contains(VillagerCard.health_words(p, 10.0), "tendida: le quedan unas 5 horas si no la levantan")

func test_la_herida_se_marca_y_sana() -> void:
	var pp := People.new()
	var p := pp.add(_person(Vector3(40, 5, 30)))
	p.plan = [Plan.wait(600.0, "espera")]
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	p.health = 80.0
	sim.hurt(p, 5.0, "hambre")
	assert_false(p.wounded, "el hambre no es una herida")
	sim.hurt(p, 5.0, "lobos", true)
	assert_true(p.wounded, "una mordida sí")
	p.wounded = false
	sim.hurt(p, 5.0, "una herida")
	assert_true(p.wounded, "golpe de trabajo, también")
	p.health = 94.999
	p.need_t = PeopleSim.NEED_STEP
	sim.step(0.1)
	assert_gte(p.health, 95.0)
	assert_false(p.wounded, "casi sano: la herida se cerró")

func test_curado_se_repone_mas_rapido() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(40, 5, 30)))
	var b := pp.add(_person(Vector3(44, 5, 30)))
	for q in [a, b]:
		q.plan = [Plan.wait(600.0, "espera")]
		q.health = 50.0
	a.treated_until = 10.5
	a.treated_herbs = true
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	a.need_t = PeopleSim.NEED_STEP
	b.need_t = PeopleSim.NEED_STEP
	sim.step(0.1)
	assert_gt(b.health, 50.0, "sin curar también se repone")
	assert_almost_eq((a.health - 50.0) / (b.health - 50.0), Healing.HEAL_HERBS, 0.01, "curado con hierbas, tanto más rápido")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_grave_a_su_cama_y_lo_cura_ahi() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var p := pp.add(_person(Vector3(40, 5, 30)))
	p.wounded = true
	p.health = 30.0
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var hut: Dictionary = x[1]
	var obra := -2
	for i in 3000:
		sim.step(0.1)
		var st := p.current_step()
		if String(st.get("k", "")) == "paciente": obra = SaveGame.whole(st, "obra", -1)
		if p.treated_until > 10.0: break
	assert_eq(obra, int(hut.id), "grave y herido: a una cama de ella, no a la suya")
	assert_gt(p.treated_until, 10.0, "la curandera lo curó en la cama")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_sin_cama_libre_el_grave_va_a_la_mesa() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var p := pp.add(_person(Vector3(40, 5, 30)))
	p.wounded = true
	p.health = 30.0
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var hut: Dictionary = x[1]
	for cama in 2:   # las dos camas, ocupadas
		var q := pp.add(_person(Sites.door_of(hut)))
		q.plan = [Plan.patient(int(hut.id), cama, 600.0, "se repone")]
		q.treated_until = 11.0   # ya curados: ella no los atiende
	var seen := {}
	for i in 1500:
		sim.step(0.1)
		seen[String(p.current_step().get("k", ""))] = true
		if p.treated_until > 10.0: break
	assert_false(seen.has("paciente"))
	assert_true(seen.has("curarse"), "a la mesa, antes que a su casa: %s" % str(seen.keys()))
	assert_gt(p.treated_until, 10.0, "y lo curó")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_a_la_tarde_no_va_ni_ella_se_cura_sola() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = Healing.CARE_UNTIL + 0.2
	var pp := People.new()
	var p := pp.add(_person(Vector3(40, 5, 30)))
	p.wounded = true
	p.health = 50.0
	var x := _world(pp)
	var sim: PeopleSim = x[0]
	var healer: Person = x[2]
	var seen := {}
	for i in 600:
		sim.step(0.1)
		seen[String(p.current_step().get("k", ""))] = true
	assert_false(seen.has("curarse"), "a la tarde ya no va a la mesa")
	# Herida ella misma, de mañana: no se sienta a su propia mesa
	Clock.hour = 9.0
	healer.wounded = true
	healer.health = 50.0
	healer.plan = []
	p.wounded = false
	var hers := {}
	for i in 600:
		sim.step(0.1)
		hers[String(healer.current_step().get("k", ""))] = true
	assert_false(hers.has("curarse"), "no se atiende a sí misma: %s" % str(hers.keys()))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_deja_la_huerta_si_alguien_se_sienta() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var x := _world(pp, 0)
	var sim: PeopleSim = x[0]
	var hut: Dictionary = x[1]
	var healer: Person = x[2]
	var hp: int = x[3]
	for i in 600:   # hasta que esté juntando hierbas
		sim.step(0.1)
		if String(healer.current_step().get("k", "")) == "huerta" and healer.step_t > 2.0: break
	assert_eq(String(healer.current_step().get("k", "")), "huerta", "juntando hierbas")
	var before: int = int(sim.stocks.piles[hp].n)
	# Alguien ya sentado a su mesa, esperando
	var ana := pp.add(_person(Healing.patient_spot(hut)))
	ana.wounded = true
	ana.health = 50.0
	var mesa: Vector3 = hut.pos + Basis(Vector3.UP, float(hut.yaw)) * Vector3(Sites.BUILDINGS[hut.tipo].mesa)
	ana.plan = [Plan.await_care(int(hut.id), mesa, Healing.WAIT_S, "espera")]
	ana.step = 0
	for i in 15: sim.step(0.1)
	assert_ne(String(healer.current_step().get("k", "")), "huerta", "deja la huerta")
	assert_eq(int(sim.stocks.piles[hp].n), before, "y el atado a medias no cuenta")
	for i in 1500:
		sim.step(0.1)
		if ana.treated_until > 10.0: break
	assert_gt(ana.treated_until, 10.0, "la cura")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
