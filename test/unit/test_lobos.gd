extends GutTest
## Los lobos (paso 12c; docs/ALDEANOS.md 5.21, Fight): la guarida lejos y en un hueco del bosque, que
## repone uno por estación; de día echados, al que entra a su territorio lo acechan y lo atacan; el
## desarmado corre a una casa y lo sueltan; el que tiene el hacha pelea; el que cae se desangra hasta que
## otro lo levanta y lo lleva a su cama; sin nadie que lo levante, muere de sus heridas.

func _flat() -> TerrainData:
	var f := TerrainData.new(100, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _person(at: Vector3, years := 30.0) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.bow_shots = Archery.BOW_SHOTS   # 7-dic: el cazador sale con su arco y sus flechas (Archery)
	p.arrows = Archery.QUIVER
	return p

## Una guarida en (100, 5, 100), territorio de 26 m, con `n` lobos; la gente en `pp`.
func _world(n: int, pp: People) -> Array:
	var flat := _flat()
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(100, 5, 100), "radio": 26.0, "tope": 4, "inicial": n, "giro": 0.0}], 7, 10)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.tents = [Vector3(100, 5, 170)]   # la carpa, a 70 m de la guarida
	sim.camp = Vector3(100, 5, 175)
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife = w
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	return [w, sim, run]

func _tick(sim: PeopleSim, run: WildlifeRun, secs: float, dt := 0.1) -> void:
	for i in int(secs / dt):
		sim.step(dt)
		run.tick(dt)

func test_la_guarida_lejos_y_en_un_hueco() -> void:
	var t := IslandGenerator.generate(1234)
	t.layers["forest"] = VegetationPlanner.forest_layer(t, 1234)
	var trees := WildlifePlanner.point_grid([Vector3(10, 0, 10), Vector3(14, 0, 10)])
	assert_true(WildlifePlanner.near_point(trees, Vector3(12, 0, 11), 4.5))
	assert_false(WildlifePlanner.near_point(trees, Vector3(30, 0, 30), 4.5))
	var dens := WildlifePlanner.places(t, 1234, t.spawn).filter(func(p): return p.especie == "lobo")
	assert_between(dens.size(), 1, 2, "una o dos guaridas")
	for d in dens:
		assert_gt(Vector2(d.centro.x - t.spawn.x, d.centro.z - t.spawn.z).length(), 174.0, "más allá de donde trabaja el jugador emulado")

func test_la_guarida_repone_uno_por_estacion() -> void:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(100, 5, 100), "radio": 26.0, "tope": 4, "inicial": 2, "giro": 0.0}], 7, 10)
	w.new_day(10 + GameClock.DAYS_PER_SEASON)
	assert_eq(w.count(0), 3, "una estación: uno más")
	w.new_day(10 + GameClock.DAYS_PER_SEASON * 4)
	assert_eq(w.count(0), 4, "y no pasa del tope")
	for id in w.animals.keys(): w.remove(id)
	w.new_day(10 + GameClock.DAYS_PER_SEASON * 8)
	assert_eq(w.count(0), 0, "vacía, no repone (habría que matarlos a todos para limpiarla)")
	var a := Wildlife.new()
	a.setup(w.places, 7, 10)
	a.animals.values()[0].vida = 21.5
	var r := Wildlife.new()
	r.load_state(JSON.parse_string(JSON.stringify(a.save_state())))
	assert_almost_eq(float(r.animals.values()[0].vida), 21.5, 0.01, "la vida del lobo se guarda")

func test_el_desarmado_corre_a_la_carpa_y_lo_sueltan() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(100, 5, 112)))   # a 12 m de la guarida, de día
	ana.plan = [Plan.wait(600.0, "junta bayas")]
	var x := _world(2, pp)
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	_tick(sim, run, 3.0)
	assert_true(run.hunted(ana.id), "la acechan")
	assert_true(ana.current_step().get("huye", false) == true or String(ana.current_step().get("k", "")) == "refugiarse", "corre a la carpa: %s" % str(ana.current_step()))
	_tick(sim, run, 60.0)
	assert_gt(ana.health, 0.0, "viva")
	assert_false(run.hunted(ana.id), "la soltaron (se metió adentro o salió del territorio)")
	_tick(sim, run, 40.0)
	for id in x[0].animals: assert_true(run.state(id) in ["vuelve", "echado", "quieto"], "los lobos vuelven a la guarida: %s" % run.state(id))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_con_el_hacha_pelea() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var bruno := pp.add(_person(Vector3(100, 5, 112)))
	bruno.plan = [Plan.work(-1, 600.0, "talar", Vector3(101, 5, 113), "tala un árbol")]
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	var fought := false
	for i in 400:
		_tick(sim, run, 0.1, 0.1)
		if String(bruno.current_step().get("k", "")) == "pelear": fought = true
	assert_true(fought, "se plantó y peleó")
	assert_gt(int(sim.stats.get("golpes", 0)), 0, "le pegó")
	var wolf_hurt := w.animals.is_empty() or float(w.animals.values()[0].vida) < Fight.WOLF_HP
	assert_true(wolf_hurt, "el lobo quedó herido (o muerto)")
	assert_gt(bruno.health, 0.0, "vivo")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_el_caido_se_desangra_y_lo_levantan() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(40, 5, 60)))
	var bruno := pp.add(_person(Vector3(40, 5, 90)))
	bruno.plan = [Plan.wait(600.0, "espera")]
	var x := _world(0, pp)   # sin lobos: ya se fueron
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	ana.health = 18.0
	sim.fall(ana)
	assert_true(ana.fallen >= 0.0, "cayó")
	assert_eq(ana.current_step().get("k"), "caido")
	var carried := false
	for i in 3000:
		_tick(sim, run, 0.1, 0.1)
		if ana.carried_by == bruno.id: carried = true
		if ana.fallen < 0.0: break
	assert_true(carried, "Bruno la levantó y la cargó")
	assert_lt(ana.fallen, 0.0, "y la acostó: ya no está caída")
	assert_eq(ana.current_step().get("k"), "reposar", "en cama, reponiéndose")
	assert_false(ana.hidden(), "sin casa la acuestan al raso, sobre su manta: a la vista")
	assert_eq(bruno.carry, "", "Bruno ya no la lleva")
	assert_gt(ana.health, 0.0)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_sin_nadie_que_lo_levante_muere_de_sus_heridas() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(40, 5, 60)))
	var x := _world(0, pp)
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	ana.health = 10.0
	sim.fall(ana)
	var hours := 10.0 / PeopleSim.BLEED_PER_HOUR
	_tick(sim, run, GameClock.SECONDS_PER_DAY_HOUR * hours * 0.6, 0.25)
	assert_not_null(pp.get_person(ana.id), "todavía viva: le queda tiempo")
	_tick(sim, run, GameClock.SECONDS_PER_DAY_HOUR * hours * 0.6, 0.25)
	assert_null(pp.get_person(ana.id), "pasado su tiempo, muere")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_el_peligro_y_lo_que_se_guarda() -> void:
	var pp := People.new()
	var x := _world(2, pp)
	var run: WildlifeRun = x[2]
	assert_true(run.danger_at(Vector3(100, 5, 120)), "adentro del territorio")
	assert_false(run.danger_at(Vector3(100, 5, 160)), "lejos, no")
	var p := _person(Vector3(1, 0, 1))
	p.fallen = 12.5
	p.carried_by = 4
	var r := Person.new()
	r.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq([r.fallen, r.carried_by], [12.5, 4], "caído y quién lo llevaba, se guardan")
	var plan := [Plan.flee(Vector3(5, 0, 5), "huye"), Plan.shelter(3, 40.0, "se refugia"), Plan.fight(7, "hacha", "pelea"), Plan.rescue(2, Vector3.ZERO, "levanta"), Plan.lay_down(2, 3, "acuesta"), Plan.rest(60.0, "repone")]
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify(plan)))
	assert_eq(back.map(func(st): return st.k), ["ir", "refugiarse", "pelear", "rescatar", "acostar", "reposar"])
	assert_true(back[0].get("huye", false) == true and float(back[0].corre) > 1.0, "huyendo, corre")

## El revisor (5-dic): de noche una hora de juego dura 9 s y no 20, y se desangraba el doble de rápido;
## con la carpa a 240 m, se moría al hombro de quien la llevaba. Se mide en horas de día, al hombro pierde
## menos y la llevan a la cama más cerca.
func test_de_noche_y_lejos_llega_con_vida() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 19.5
	var pp := People.new()
	var ana := pp.add(_person(Vector3(40, 5, 60)))
	var bruno := pp.add(_person(Vector3(40, 5, 90)))
	var x := _world(0, pp)
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	sim.tents = [Vector3(40, 5, 190)]   # la única cama, a 130 m
	ana.health = 18.0
	sim.fall(ana)
	for i in 8000:
		sim.step(0.1)
		run.tick(0.1)
		Clock.hour = fmod(Clock.hour + 0.1 / GameClock.SECONDS_PER_DAY_HOUR, 24.0)
		if ana.fallen < 0.0 or pp.get_person(ana.id) == null: break
	assert_not_null(pp.get_person(ana.id), "llega viva")
	assert_lt(ana.fallen, 0.0, "y la acostaron")
	assert_eq(String(bruno.carry), "", "Bruno ya no la lleva")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_el_cazador_sale_a_defender() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(100, 5, 112)))
	ana.plan = [Plan.wait(600.0, "junta bayas")]
	var hunter := pp.add(_person(Vector3(100, 5, 150)))
	hunter.plan = [Plan.wait(600.0, "espera en su puesto")]
	var x := _world(2, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var s := Sites.new()
	var lodge := s.place("cazador", Vector3(100, 5, 160))
	s.get_site(lodge).estado = "lista"
	sim.sites = s
	hunter.job = lodge
	var wolf: int = w.animals.keys()[0]
	sim.wolf_bite(ana, wolf, 5.0)
	assert_true(hunter.plan.any(func(st): return st.get("k") == "cazar" and st.get("defensa", false) == true), "el cazador sale a tirarle al lobo")
	assert_eq(int(hunter.plan[0].presa), wolf)
	sim.wolf_bite(hunter, wolf, 5.0)   # lo muerde a él: sigue tirando (6-dic, el revisor: huía a la primera mordida)
	assert_false(hunter.current_step().get("huye", false) == true, "no huye: %s" % str(hunter.current_step()))
	assert_true(hunter.plan.any(func(st): return st.get("k") == "cazar" and st.get("defensa", false) == true), "sigue defendiendo")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El revisor (5-dic): defendiendo, el cazador se paraba a 32 m del lobo (más que el tiro) y nunca tiraba.
func test_defendiendo_va_derecho_a_tiro() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var h := pp.add(_person(Vector3(100, 5, 170)))
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var wolf: int = w.animals.keys()[0]
	var plan := Plan.hunt(wolf, -1, w.animals[wolf].pos, "defiende")
	plan["defensa"] = true
	h.plan = [plan]
	h.step = 0
	sim.step(0.1)
	var first: Dictionary = h.plan[0]
	assert_eq(String(first.k), "ir", "se acerca")
	var to := Vector3(float(first.x), 0, float(first.z))
	var at: Vector3 = w.animals[wolf].pos
	assert_lt(Vector2(to.x - at.x, to.z - at.z).length(), Hunting.SHOOT_M, "hasta tenerlo a tiro, no a 32 m")
	assert_false(first.has("lento"), "derecho, sin agacharse")
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify(h.plan)))
	assert_true(back[1].get("defensa", false) == true, "defendiendo, también al cargar")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El revisor (5-dic): al cargar se perdía lo que se llevaba al hombro (el herido, el ciervo).
func test_lo_que_se_lleva_al_hombro_se_guarda() -> void:
	var a := _person(Vector3(1, 0, 1))
	a.carry = "herido"
	a.carry_n = 1
	var b := Person.new()
	b.load_state(JSON.parse_string(JSON.stringify(a.save_state())))
	assert_eq(b.carry, "herido")
	a.carry = "presa_cierva"
	b.load_state(JSON.parse_string(JSON.stringify(a.save_state())))
	assert_eq(b.carry, "presa_cierva")
	a.carry = "cualquier_cosa"
	b.load_state(JSON.parse_string(JSON.stringify(a.save_state())))
	assert_eq(b.carry, "", "lo que no existe, no")
	# El ciervo al hombro va con el que lo lleva, y al cargar queda con él
	var pp := People.new()
	var h := pp.add(_person(Vector3(40, 5, 40)))
	var x := _world(0, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	w.places.append({"i": 1, "especie": "ciervo", "centro": Vector3(60, 5, 60), "radio": 10.0, "tope": 8, "inicial": 0})
	w.herds[1] = {"cria": 0.0, "nacidos": 0}
	var id: int = w._spawn(w.places[1])
	w.kill(id)
	w.carcasses[id].por = h.id
	h.carry = "presa_ciervo"
	h.plan = [Plan.go_to(Vector3(40, 5, 90), "lleva el ciervo")]
	h.step = 0
	for i in 50: sim.step(0.1)
	assert_almost_eq(Vector2(w.carcasses[id].pos.x - h.position.x, w.carcasses[id].pos.z - h.position.z).length(), 0.0, 0.01, "el cuerpo va con él")
	sim.restore_hunts()
	assert_eq(int(w.carcasses[id].por), h.id, "y al cargar sigue al hombro")
	h.carry = ""
	sim.restore_hunts()
	assert_eq(int(w.carcasses[id].por), -1, "si ya no lo lleva, queda en el suelo")

## El revisor (5-dic): el lobo herido se levantaba y se echaba cada 0,4 s.
func test_el_lobo_herido_descansa() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	w.animals[id].vida = Fight.WOLF_FLEE - 2.0
	var changes := 0
	var last := run.state(id)
	for i in 400:
		run.tick(0.1)
		if run.state(id) != last:
			changes += 1
			last = run.state(id)
	assert_lt(changes, 4, "herido, se queda echado junto a la guarida (cambió %d veces)" % changes)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## La manada que voltea (decisión del usuario, 6-dic; 5.24), en el juego: con los tres lobos encima, al
## desarmado que cae lo rematan o lo dejan a punto de morir; al que pelea, con la herramienta o con el arco,
## nunca. El azar es el de la persona: se elige una semilla que remata y otra que no.
func _seed_where(finish: bool) -> int:
	for s in range(1, 500):
		var r := RandomNumberGenerator.new()
		r.seed = s
		if (r.randf() < Fight.finish_chance(3, false)) == finish: return s
	return 1

func _pack_on(run: WildlifeRun, w: Wildlife, who: Person) -> void:
	for id in w.animals:
		var b: Dictionary = run._body(id)
		b.estado = "ataca"
		b.mira = who.id

func _caught(plan: Array, finish: bool) -> Dictionary:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(100, 5, 110)))
	ana.plan = plan
	var x := _world(3, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	_pack_on(run, w, ana)
	ana.rng.seed = _seed_where(finish)
	ana.health = 25.0
	sim.wolf_bite(ana, w.animals.keys()[0], 5.0)   # cae (20 de vida)
	var out := {"viva": pp.get_person(ana.id) != null, "vida": ana.health, "caida": ana.fallen >= 0.0,
		"rematados": int(sim.stats.get("rematados", 0)), "manada": int(sim.stats.get("manada_al_caer", -1))}
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return out

func test_la_manada_la_remata() -> void:
	var r := _caught([Plan.wait(600.0, "junta bayas")], true)
	assert_eq(r.manada, 3, "la chance sale de los tres que la atacan")
	assert_false(r.viva, "la remataron")
	assert_eq(r.rematados, 1)

func test_o_la_deja_a_punto_de_morir() -> void:
	var r := _caught([Plan.wait(600.0, "junta bayas")], false)
	assert_true(r.viva)
	assert_true(r.caida, "tendida")
	assert_lte(r.vida, Fight.NEAR_DEATH, "a punto de morir")
	assert_eq(r.rematados, 0)

func test_al_que_pelea_no_lo_rematan() -> void:
	var axe := _caught([Plan.fight(-1, "hacha", "se defiende del lobo")], true)
	assert_true(axe.viva, "con el hacha, aunque el azar diga que sí")
	assert_true(axe.caida)
	var defend := Plan.hunt(-1, -1, Vector3(100, 5, 100), "defiende a alguien del lobo")
	defend["defensa"] = true
	var bow := _caught([defend], true)
	assert_true(bow.viva, "el cazador que salió a defender, con el arco, tampoco")
	var deer := _caught([Plan.hunt(-1, -1, Vector3(100, 5, 100), "caza un ciervo")], true)
	assert_false(deer.viva, "el que cazaba ciervos y se topa con la manada no pelea con ella: huye")

## El lugar peligroso (puro): el territorio de los lobos o el revolcadero de un jabalí, mientras tengan animales.
func test_el_lugar_peligroso() -> void:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(100, 5, 100), "radio": 26.0, "tope": 4, "inicial": 2, "giro": 0.0},
		{"i": 1, "especie": "jabali", "centro": Vector3(300, 5, 100), "radio": 10.0, "tope": 4, "inicial": 1, "giro": 0.0},
		{"i": 2, "especie": "ciervo", "centro": Vector3(500, 5, 100), "radio": 30.0, "tope": 8, "inicial": 4, "giro": 0.0}], 7, 10)
	assert_eq(w.danger_place(Vector3(110, 5, 100)), "lobo")
	assert_eq(w.danger_place(Vector3(100, 5, 100 + 26 + 7)), "lobo", "con el margen")
	assert_eq(w.danger_place(Vector3(100, 5, 100 + 26 + 9)), "", "afuera del margen")
	assert_eq(w.danger_place(Vector3(305, 5, 100)), "jabali")
	assert_eq(w.danger_place(Vector3(500, 5, 100)), "", "los ciervos no son peligro")
	for id in w.animals.keys():
		if String(w.animals[id].especie) == "jabali": w.kill(id)
	assert_eq(w.danger_place(Vector3(305, 5, 100)), "", "sin jabalíes, el revolcadero ya no es peligro")

## De noche nadie entra al territorio de los lobos (+8 m) a levantar a un caído (el Decider espera a la mañana).
## Al caído del borde (afuera de lo hondo, adentro de ese margen) _send_rescuer no tiene que despertar a nadie
## para nada, y tiene que decir por qué nadie va (6-dic, sonda_lobos_aldea: el aviso salía solo en lo hondo).
func test_de_noche_al_borde_del_territorio_nadie_va_y_lo_dice() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 23.0
	var pp := People.new()
	var ana := pp.add(_person(Vector3(130, 5, 100)))   # a 30 m del centro: radio 26, lo hondo hasta 22, el margen de la noche hasta 34
	var leo := pp.add(_person(Vector3(130, 5, 140)))
	var x := _world(3, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	for id in w.animals: w.animals[id].pos = Vector3(75, 5, 100)   # la manada, del otro lado de la guarida (a 55 m)
	ana.name = "Ana Robles"
	ana.fallen = 10.9
	ana.health = 9.0
	leo.plan = [Plan.wait(600.0, "descansa")]
	var said: Array = []
	var listen := func(t: String, _k: String): said.append(t)
	Events.notify.connect(listen)
	sim._send_rescuer(ana)
	sim._send_rescuer(ana)
	Events.notify.disconnect(listen)
	assert_eq(String(leo.current_step().get("que", "")), "descansa", "no lo despierta: de noche no va a ir")
	assert_eq(said.size(), 1, "dice una vez por qué nadie va")
	assert_string_contains(String(said[0]) if not said.is_empty() else "", "Nadie se acerca a levantar a Ana")
	Clock.day = 10
	Clock.hour = 9.0
	said.clear()
	Events.notify.connect(listen)
	sim._send_rescuer(ana)
	Events.notify.disconnect(listen)
	assert_ne(String(leo.current_step().get("que", "")), "descansa", "de día, con la manada lejos, sí lo mandan")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
