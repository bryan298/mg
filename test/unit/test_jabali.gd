extends GutTest
## El jabalí (paso 12c-2; docs/ALDEANOS.md 5.21, Fight): el revolcadero en el bosque espeso, la piara que
## crece; de día hoza y de noche se echa; al que se le acerca le GRUÑE y el que lo oye se aleja; si se
## queda o se le sigue acercando, carga y lo lastima, y lo suelta afuera de su lugar; contra un jabalí
## nadie se planta con el hacha (cae una de cada dos veces); el cazador lo caza solo si se lo piden, y herido el jabalí
## carga contra él: le sigue tirando y, encima, el cuchillo.

func _flat() -> TerrainData:
	var f := TerrainData.new(100, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _person(at: Vector3, years := 30.0) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

const DEN := Vector3(100, 5, 100)

## Un revolcadero en DEN, de 14 m, con `n` jabalíes; la gente en `pp`.
func _world(n: int, pp: People) -> Array:
	var flat := _flat()
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "jabali", "centro": DEN, "radio": 14.0, "tope": 6, "inicial": n, "giro": 0.0}], 7, 10)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.tents = [Vector3(100, 5, 170)]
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

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-8.0, 0.0, -10.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

func test_el_revolcadero_en_el_bosque_espeso() -> void:
	var t := IslandGenerator.generate(1234)
	t.layers["forest"] = VegetationPlanner.forest_layer(t, 1234)
	var all := WildlifePlanner.places(t, 1234, t.spawn)
	var boars := all.filter(func(p): return p.especie == "jabali")
	assert_between(boars.size(), 1, 2, "uno o dos revolcaderos")
	for b in boars:
		var d := Vector2(b.centro.x - t.spawn.x, b.centro.z - t.spawn.z).length()
		assert_between(d, 109.0, 301.0, "ni encima del campamento ni en la otra punta")
		assert_gte(t.layer_at("forest", b.centro.x, b.centro.z), 0.4, "en el bosque")
		for o in all:
			if o.i == b.i: continue
			assert_gt(Vector2(o.centro.x - b.centro.x, o.centro.z - b.centro.z).length(), 44.9, "no encima de otro lugar")
	assert_eq(str(WildlifePlanner.places(t, 1234, t.spawn)), str(all), "sale igual de la semilla")
	# Los ciervos y los lobos no se movieron por sumar al jabalí (van antes en la lista)
	var no_boar := all.filter(func(p): return p.especie != "jabali")
	assert_eq(no_boar.map(func(p): return p.i), range(no_boar.size()), "los índices de antes no cambian (la partida guardada)")

func test_la_piara_crece_y_una_partida_vieja_la_recibe() -> void:
	var w := Wildlife.new()
	var pl := {"i": 0, "especie": "jabali", "centro": DEN, "radio": 14.0, "tope": 6, "inicial": 3, "giro": 0.0}
	w.setup([pl], 7, 10)
	w.new_day(10 + GameClock.DAYS_PER_SEASON * 4)
	assert_gt(w.count(0), 3, "en un año la piara crece")
	assert_lte(w.count(0), 6, "hasta su tope")
	assert_eq(float(w.animals.values()[0].vida), Fight.BOAR_HP, "con su vida")
	# Una partida guardada antes del jabalí: solo tenía el lugar 0 (ciervos); el revolcadero nuevo arranca con su piara
	var old := Wildlife.new()
	old.setup([{"i": 0, "especie": "ciervo", "centro": Vector3(20, 5, 20), "radio": 8.0, "tope": 8, "inicial": 4}], 7, 10)
	var r := Wildlife.new()
	r.load_state(JSON.parse_string(JSON.stringify(old.save_state())))
	var pl1 := pl.duplicate()
	pl1.i = 1
	r.setup([old.places[0], pl1], 7, 12)
	assert_eq([r.count(0), r.count(1)], [4, 3], "los ciervos de la partida y la piara nueva")

func test_la_pelea_contra_un_jabali() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var fled_down := 0
	var fought_down := 0
	var dead := 0
	for i in 1000:
		var a := Fight.simulate(1, false, 4.0, rng, 100.0, "jabali")   # se aleja corriendo: unos 4 s hasta el borde de su lugar
		if a.caido: fled_down += 1
		var b := Fight.simulate(1, true, 0.0, rng, 100.0, "jabali")    # se planta con el hacha
		if b.caido: fought_down += 1
		if float(a.vida) <= 0.0 or float(b.vida) <= 0.0: dead += 1
	assert_lt(fled_down, 30, "corriendo, casi nunca cae: %d de mil" % fled_down)
	assert_gt(fought_down, 400, "plantado con el hacha, cae una de cada dos veces: %d de mil (por eso nadie lo pelea)" % fought_down)
	assert_eq(dead, 0, "nunca muerto en el acto: cae y el jabalí lo suelta")
	# Uno más fuerte y más lento que un lobo
	assert_gt(Fight.BOAR_HP, Fight.WOLF_HP)
	assert_gt((Fight.TUSK_MIN + Fight.TUSK_MAX) * 0.5, (Fight.BITE_MIN + Fight.BITE_MAX) * 0.5)
	assert_gt(Fight.TUSK_S, Fight.BITE_S)

func test_le_grune_y_se_aleja_sin_que_cargue() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 10)))   # a 10 m del revolcadero, de día
	ana.plan = [Plan.wait(600.0, "junta bayas")]
	var x := _world(2, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	for id in w.animals: w.animals[id].pos = DEN + Vector3(0, 0, 1)   # los dos en el medio
	var grunted := false
	var walked := false
	for i in 40:
		_tick(sim, run, 0.1)
		for id in w.animals: if run.state(id) == "grune": grunted = true
		if ana.current_step().get("aleja", false) == true: walked = true
	assert_true(grunted, "le gruñe")
	assert_true(walked, "y ella se aleja: %s" % str(ana.current_step()))
	_tick(sim, run, 30.0)
	assert_eq(ana.health, 100.0, "sin un rasguño: el gruñido avisa")
	assert_eq(int(run.stats.cargas), 0, "no cargó")
	assert_gt(Vector2(ana.position.x - DEN.x, ana.position.z - DEN.z).length(), Fight.GRUNT_M + 1.0, "quedó lejos")
	for id in w.animals: assert_true(run.state(id) in ["hoza", "camina", "quieto"], "y vuelven a hozar: %s" % run.state(id))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_si_se_le_sigue_acercando_carga_y_lo_suelta() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var bruno := pp.add(_person(DEN + Vector3(0, 0, 4)))   # encima: a 4 m
	bruno.plan = [Plan.wait(600.0, "tala")]
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	var boar: int = w.animals.keys()[0]
	w.animals[boar].pos = DEN
	var charged := false
	var fled := false
	for i in 300:
		_tick(sim, run, 0.1)
		if run.state(boar) == "carga": charged = true
		if bruno.current_step().get("huye", false) == true: fled = true
	assert_true(charged, "tan cerca, carga")
	assert_true(fled, "y él huye corriendo")
	assert_gt(int(run.stats.colmillazos), 0, "le dio al menos un colmillazo (o lo intentó)")
	assert_gt(bruno.health, 0.0, "vivo")
	_tick(sim, run, 30.0)
	assert_false(run.hunted(bruno.id), "lo soltó: salió de su lugar")
	assert_true(run.state(boar) in ["vuelve", "hoza", "camina", "echado"], "y volvió a lo suyo: %s" % run.state(boar))
	assert_gt(Vector2(bruno.position.x - DEN.x, bruno.position.z - DEN.z).length(), 14.0 + float(Wildlife.SPECIES.jabali.suelta), "afuera de su lugar")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_de_noche_se_echa_en_el_revolcadero() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 22.0
	var pp := People.new()
	var x := _world(3, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	_tick(sim, run, 40.0)
	for id in w.animals:
		assert_eq(run.state(id), "echado")
		assert_lt(Vector2(w.animals[id].pos.x - DEN.x, w.animals[id].pos.z - DEN.z).length(), 7.0, "en el revolcadero")
	Clock.hour = 9.0
	_tick(sim, run, 5.0)
	for id in w.animals: assert_ne(run.state(id), "echado", "de día, a hozar")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_el_cazador_caza_jabalies_solo_si_se_lo_piden() -> void:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "jabali", "centro": Vector3(40, 5, 0), "radio": 14.0, "tope": 6, "inicial": 4, "giro": 0.0}], 7, 10)
	var calm := func(_id): return "hoza"
	assert_eq(Hunting.pick_prey(Vector3.ZERO, 60.0, Vector3.ZERO, w, {}, calm), -1, "sin pedirlo, no")
	var prey := Hunting.pick_prey(Vector3.ZERO, 60.0, Vector3.ZERO, w, {}, calm, true)
	assert_true(w.animals.has(prey), "pedido, sí")
	assert_false(Hunting.huntable("jabali", 2, 0), "deja dos por guarida")
	assert_string_contains(Hunting.wait_why(Vector3.ZERO, 60.0, w, false), "no hay ciervos")
	assert_eq(Hunting.yield_of("jabali"), {"carne": 50, "piel": 2}, "mucha carne (el doble de un ciervo) y dos pieles")
	assert_lt(Hunting.carry_slow("jabali"), Hunting.carry_slow("ciervo"), "pesa más")

func test_el_cazador_contra_el_jabali() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 8.0
	var flat := _flat()
	var s := Sites.new()
	var lodge_id := s.place("cazador", Vector3(100, 5, 150))
	var lodge := s.get_site(lodge_id)
	lodge.estado = "lista"
	lodge.auto = false
	lodge.cupo = 1
	s.set_boar_hunt(lodge_id, true)
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "jabali", "centro": DEN, "radio": 14.0, "tope": 6, "inicial": 4, "giro": 0.0}], 7, 10)
	var pp := People.new()
	var hunter := pp.add(_person(lodge.pos + Vector3(0, 0, -3)))
	hunter.job = lodge_id
	hunter.rng.seed = 5   # el azar del cazador (sus flechas), fijo: la prueba sale igual cada vez
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(lodge.pos)
	sim.water = [{"uso": lodge.pos + Vector3(-6, 0, 4), "mira": lodge.pos + Vector3(-7, 0, 4), "nombre": "del arroyo"}]   # sin agua, la sed le bajaba la vida
	sim.wildlife = w
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	var meat0: int = sim.stocks.amount("carne")
	var seen := {}
	for f in 9000:
		sim.step(0.1)
		run.tick(0.1)
		var st: Dictionary = hunter.current_step()
		seen[String(st.get("k", "")) + ("·" + String(st.get("herramienta", ""))) if String(st.get("k", "")) == "pelear" else String(st.get("k", ""))] = true
		if sim.stocks.amount("carne") > meat0: break
	assert_true(seen.has("cazar"), "salió a cazar el jabalí: %s" % str(seen.keys()))
	assert_gt(int(run.stats.cargas), 0, "herido, cargó contra él")
	assert_eq(sim.stocks.amount("carne") - meat0, int(Hunting.YIELD.jabali.carne), "lo trajo y lo carneó: la carne")
	assert_eq(sim.stocks.amount("piel"), int(Hunting.YIELD.jabali.piel), "y las dos pieles")
	assert_gt(hunter.health, 0.0, "vivo")
	assert_eq(w.count(0), 3, "la piara tiene uno menos")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_lo_que_arreglo_el_revisor() -> void:
	# El panel del cazador: la guarida de jabalí no es "un manchón con ciervos"
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "jabali", "centro": Vector3(40, 5, 0), "radio": 14.0, "tope": 6, "inicial": 3, "giro": 0.0}], 7, 10)
	var txt := SiteCard.hunt_text(w, Vector3.ZERO, 55.0)
	assert_string_contains(txt, "No hay ciervos")
	assert_string_contains(txt, "Jabalíes: 3 de 6")
	# Herido por el cazador desde lejos, carga y no lo suelta enseguida
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var hunter := pp.add(_person(DEN + Vector3(0, 0, 22)))   # a 22 m: afuera de su lugar (14 + 6)
	hunter.plan = [Plan.wait(600.0, "apunta")]
	var x := _world(1, pp)
	var wl: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	var boar: int = wl.animals.keys()[0]
	wl.animals[boar].pos = DEN
	run.damage(boar, Fight.ARROW_DMG, hunter.position, hunter.id)
	_tick(sim, run, 3.0)
	assert_eq(run.state(boar), "carga", "sigue cargando contra el que lo hirió")
	# Un caído al borde del revolcadero: al que va a levantarlo no lo hacen dar la vuelta
	var res := pp.add(_person(DEN + Vector3(0, 0, 9)))
	res.plan = [Plan.go_to(DEN + Vector3(0, 0, 3), "corre a levantar a Ana"), Plan.rescue(99, DEN + Vector3(0, 0, 3), "levanta a Ana")]
	sim.boar_grunt(res, boar)
	assert_eq(String(res.current_step().get("k", "")), "ir")
	assert_false(res.current_step().get("aleja", false) == true, "sigue hacia el caído")
	# Se desangra: la causa nombra lo que lo lastimó
	var q := pp.add(_person(Vector3(10, 5, 10)))
	sim.hurt(q, 5.0, "los colmillos de un jabalí", true)
	assert_eq(q.wound_cause, "los colmillos de un jabalí")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
