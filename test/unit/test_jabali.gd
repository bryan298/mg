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
	p.bow_shots = Archery.BOW_SHOTS   # 7-dic: el cazador sale con su arco y sus flechas (Archery)
	p.arrows = Archery.QUIVER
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
	# Un caído en el revolcadero: al que va a levantarlo, el gruñido lo aparta (6-dic: seguir era caer al lado,
	# y en la aldea de muestra caían de a nueve, uno detrás del otro)…
	var res := pp.add(_person(DEN + Vector3(0, 0, 9)))
	res.plan = [Plan.go_to(DEN + Vector3(0, 0, 3), "corre a levantar a Ana"), Plan.rescue(99, DEN + Vector3(0, 0, 3), "levanta a Ana")]
	sim.boar_grunt(res, boar)
	assert_true(res.current_step().get("aleja", false) == true, "se aleja: el rescate vuelve a salir cuando el jabalí se aparte")
	# …y al que ya lo lleva al hombro no: sigue a su paso (soltarlo en el revolcadero sería peor)
	var carrier := pp.add(_person(DEN + Vector3(0, 0, 9)))
	carrier.carry = "herido"
	carrier.plan = [Plan.go_to(Vector3(100, 5, 170), "lleva a Ana a la cama")]
	sim.boar_grunt(carrier, boar)
	assert_false(carrier.current_step().get("aleja", false) == true, "con el herido al hombro sigue")
	# Se desangra: la causa nombra lo que lo lastimó
	var q := pp.add(_person(Vector3(10, 5, 10)))
	sim.hurt(q, 5.0, "los colmillos de un jabalí", true)
	assert_eq(q.wound_cause, "los colmillos de un jabalí")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])


## El rescate espera que el jabalí se aparte del caído (6-dic): hozando junto a él en su revolcadero también
## cuenta (antes solo el que ya gruñía o cargaba, y los que iban a levantarlo caían uno detrás del otro).
func test_el_rescate_espera_que_el_jabali_se_aparte() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 12)))   # tendida adentro de lo que defiende (14 + 6 = 20)
	var leo := pp.add(_person(DEN + Vector3(0, 0, 45)))
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var run: WildlifeRun = x[2]
	var boar: int = w.animals.keys()[0]
	ana.fallen = 10.4
	ana.health = 20.0
	w.animals[boar].pos = DEN + Vector3(0, 0, 5)
	assert_eq(run.state(boar), "hoza")
	assert_true(run.boar_guarding(ana.position, Decider.RESCUE_CLEAR), "hozando a 7 m de la caída: la defiende")
	var ctx := {"hour": 11.0, "camp": sim.camp, "from": leo.position, "day": 10, "air": 15.0, "fallen": [ana], "rescues": {}, "wolf_near": sim._wolf_near}
	assert_false(Decider.choose(leo, ctx).why.any(func(wy): return wy[0] == "rescatar"), "con el jabalí ahí, nadie va a levantarla")
	w.animals[boar].pos = DEN + Vector3(0, 0, -12)   # del otro lado del revolcadero: a 24 m de ella
	assert_false(run.boar_guarding(ana.position, Decider.RESCUE_CLEAR))
	assert_eq(String(Decider.choose(leo, ctx).why[0][0]), "rescatar", "se apartó: va")
	w.animals[boar].pos = DEN + Vector3(0, 0, 5)
	assert_false(run.boar_guarding(DEN + Vector3(0, 0, 22), Decider.RESCUE_CLEAR), "afuera de su lugar no lo defiende")
	run._body(boar).estado = "huye"
	assert_false(run.boar_guarding(ana.position, Decider.RESCUE_CLEAR), "el que huye no cuenta")
	run._body(boar).estado = "echado"
	w.animals[boar].vida = Fight.BOAR_HP * 0.5
	assert_false(run.boar_guarding(ana.position, Decider.RESCUE_CLEAR), "ni el herido que se repone echado")
	w.animals[boar].vida = Fight.BOAR_HP
	assert_true(run.boar_guarding(ana.position, Decider.RESCUE_CLEAR), "sano y echado, sí: se despierta y gruñe")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Las zonas que rodean los caminos (6-dic): el revolcadero + `suelta`, el territorio + 6; solo con animales.
func test_las_zonas_que_rodean_los_caminos() -> void:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "jabali", "centro": DEN, "radio": 14.0, "tope": 6, "inicial": 2, "giro": 0.0},
		{"i": 1, "especie": "lobo", "centro": Vector3(300, 5, 100), "radio": 26.0, "tope": 4, "inicial": 3, "giro": 0.0},
		{"i": 2, "especie": "ciervo", "centro": Vector3(200, 5, 300), "radio": 18.0, "tope": 8, "inicial": 5, "giro": 0.0}], 7, 10)
	var z := w.engage_zones()
	assert_eq(z.size(), 2, "los ciervos no")
	assert_eq(z[0], [DEN, 14.0 + float(Wildlife.SPECIES.jabali.suelta), true])
	assert_eq(z[1], [Vector3(300, 5, 100), 26.0 + Wildlife.WOLF_WATCH_M, false], "a la guarida no se entra por su lado")
	for id in w.animals.keys():
		if int(w.animals[id].lugar) == 0: w.animals.erase(id)
	assert_eq(w.engage_zones().size(), 1, "sin jabalíes, ese revolcadero ya no se rodea")

## El que manda a levantar al caído (_send_rescuer) usa la misma compuerta (el revisor del 6-dic: por ahí se
## salteaba la espera), y al que iba le gruñó el jabalí: ese caído espera un rato (si no, va y vuelve sin parar).
func test_el_aviso_del_caido_tambien_espera() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 12)))
	var leo := pp.add(_person(DEN + Vector3(0, 0, 40)))
	var x := _world(1, pp)
	var w: Wildlife = x[0]
	var sim: PeopleSim = x[1]
	var boar: int = w.animals.keys()[0]
	ana.fallen = 10.4
	ana.health = 20.0
	leo.plan = [Plan.wait(600.0, "descansa")]
	ana.name = "Ana Robles"
	leo.name = "Leo"
	w.animals[boar].pos = DEN + Vector3(0, 0, 5)
	var said: Array = []
	var listen := func(t: String, _k: String): said.append(t)
	Events.notify.connect(listen)
	sim._send_rescuer(ana)
	assert_eq(String(leo.current_step().get("que", "")), "descansa", "con el jabalí junto a ella, no despierta a nadie")
	assert_eq(said.size(), 1, "y dice por qué (6-dic, pedido del usuario)")
	assert_string_contains(String(said[0]) if not said.is_empty() else "", "Nadie se acerca a levantar a Ana: hay un jabalí al lado")
	sim._send_rescuer(ana)
	assert_eq(said.size(), 1, "una sola vez por caída")
	w.animals[boar].pos = DEN + Vector3(0, 0, -12)
	sim._send_rescuer(ana)
	assert_ne(String(leo.current_step().get("que", "")), "descansa", "se apartó: lo manda")
	assert_eq(said.size(), 1, "va alguien: no se dice nada más")
	# Al que iba le gruñen: se aleja, y Ana espera (nadie más va por un rato)
	leo.plan = [Plan.go_to(ana.position, "corre a levantar a Ana"), Plan.rescue(ana.id, ana.position, "levanta a Ana")]
	leo.step = 0
	sim.boar_grunt(leo, boar)
	assert_true(leo.current_step().get("aleja", false) == true)
	assert_eq(int(sim.rescues().get(ana.id, -2)), -1, "Ana figura como tomada: espera")
	assert_true(said.any(func(t): return "Leo iba a levantar a Ana y un jabalí le gruñó" in String(t)), "y lo dice: %s" % str(said))
	Events.notify.disconnect(listen)
	var ctx := {"hour": 11.0, "camp": sim.camp, "from": leo.position, "day": 10, "air": 15.0, "fallen": [ana], "rescues": sim.rescues(), "wolf_near": sim._wolf_near}
	assert_false(Decider.choose(leo, ctx).why.any(func(wy): return wy[0] == "rescatar"), "nadie va a buscarla todavía")
	sim._send_rescuer(ana)
	assert_true(leo.current_step().get("aleja", false) == true, "y no lo corta mientras se aleja")
	Clock.hour = 11.0 + PeopleSim.RESCUE_WAIT_H + 0.1
	assert_false(sim.rescues().has(ana.id), "pasado el rato, vuelve a estar para levantar")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El camino de una persona rodea el revolcadero (SafeRoute en PeopleSim._person_query); el de los animales no.
func test_el_camino_de_la_gente_rodea_el_revolcadero() -> void:
	var pp := People.new()
	var x := _world(2, pp)
	var sim: PeopleSim = x[1]
	var a := DEN + Vector3(-40, 0, 0)
	var b := DEN + Vector3(40, 0, 0)
	var zone_r: float = 14.0 + float(Wildlife.SPECIES.jabali.suelta)
	var mine: PackedVector3Array = sim._person_query(a, b)
	assert_gte(SafeRoute.closest(mine, DEN), zone_r - 0.01, "la persona lo rodea")
	assert_eq(int(sim.stats.get("rodeos", 0)), 1, "y se cuenta")
	assert_lt(SafeRoute.closest(sim.query.call(a, b), DEN), zone_r, "el camino de la malla (el de los animales) va derecho")
	# Y caminando, con el bucle del juego (si se saca el enganche de los pedidos, esto falla)
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var run: WildlifeRun = x[2]
	var walker := pp.add(_person(a))
	walker.plan = [Plan.go_to(b, "va al otro lado")]
	var seen := INF
	for i in 1500:
		sim.step(0.1)
		run.tick(0.1)
		seen = minf(seen, SafeRoute._flat(walker.position, DEN))
		if SafeRoute._flat(walker.position, b) < 1.0: break
	assert_lt(SafeRoute._flat(walker.position, b), 1.0, "llega")
	assert_gte(seen, zone_r - 0.5, "caminando por afuera: lo más cerca, %.1f m" % seen)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El aviso de por qué nadie va a levantar a un caído (6-dic, pedido del usuario).
func test_el_aviso_de_por_que_nadie_va() -> void:
	assert_eq(PeopleSim.rescue_blocked_text("Ana", "jabali", 6), "Nadie se acerca a levantar a Ana: hay un jabalí al lado. Esperan a que se aparte (le quedan unas 6 horas).")
	assert_eq(PeopleSim.rescue_blocked_text("Ana", "lobos", 3, "Tocá la campana: todos adentro y el cazador sale."), "Nadie se acerca a levantar a Ana: los lobos siguen cerca. Esperan a que se vayan (le quedan unas 3 horas). Tocá la campana: todos adentro y el cazador sale.")
	assert_eq(PeopleSim.rescue_blocked_text("Ana", "grunido", 1, "", "Leo"), "Leo iba a levantar a Ana y un jabalí le gruñó: esperan un rato a que se aparte (le queda menos de una hora).")
	# De noche, en el territorio de los lobos, esperan la mañana; y sin nadie que pueda ir, se dice (el revisor del 6-dic)
	assert_eq(PeopleSim.rescue_blocked_text("Ana", "lobos_noche", 5), "Nadie se acerca a levantar a Ana: es de noche y está en el territorio de los lobos. Esperan a que amanezca (le quedan unas 5 horas).")
	assert_eq(PeopleSim.rescue_blocked_text("Ana", "lejos", 4), "Nadie puede ir a levantar a Ana: no hay nadie libre cerca (le quedan unas 4 horas).")

## El aviso, una vez por motivo: el mismo no se repite (en dos horas), otro sí; sin nadie cerca también se
## avisa (el revisor del 6-dic: se repetía al mandar a alguien que no iba y callaba sin nadie a 140 m).
func test_el_aviso_una_vez_por_motivo() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 11.0
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 200)))
	var x := _world(1, pp)
	var sim: PeopleSim = x[1]
	ana.fallen = 10.4
	ana.health = 20.0
	ana.name = "Ana"
	var said: Array = []
	var listen := func(t: String, _k: String): said.append(t)
	Events.notify.connect(listen)
	sim._send_rescuer(ana)
	assert_eq(said.size(), 1, "sola, lejos de todos: se avisa")
	assert_string_contains(String(said[0]) if not said.is_empty() else "", "Nadie puede ir a levantar a Ana")
	sim._send_rescuer(ana)
	assert_eq(said.size(), 1, "el mismo motivo no se repite")
	Clock.hour = 13.5
	sim._send_rescuer(ana)
	assert_eq(said.size(), 2, "a las dos horas, el mismo se recuerda")
	sim._say_rescue_blocked(ana, "lobos")
	assert_eq(said.size(), 3, "otro motivo, enseguida")
	sim._say_rescue_blocked(ana, "lobos_noche")
	assert_eq(said.size(), 3, "los lobos de noche son el mismo motivo que los de cerca: no se repite")
	Events.notify.disconnect(listen)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Las horas que le quedan al caído: pierde BLEED_PER_HOUR por hora, de día y de noche (la noche es solo visual, 7-dic).
func test_las_horas_que_le_quedan_son_de_reloj() -> void:
	assert_almost_eq(PeopleSim.bleed_hours_left(10.0), 10.0 / PeopleSim.BLEED_PER_HOUR, 0.001)
	assert_almost_eq(PeopleSim.bleed_hours_left(2.0), 2.0 / PeopleSim.BLEED_PER_HOUR, 0.001)
	assert_eq(PeopleSim.bleed_hours_left(0.0), 0.0)
	assert_eq(PeopleSim.bleed_hours_left(-3.0), 0.0)

## La revisión de Gemini (8-dic): al que duerme al raso lo ve el jabalí (no está adentro), así que el gruñido lo
## tiene que despertar y apartar; antes `boar_grunt` lo salteaba como si estuviera en la carpa.
func test_el_gruñido_despierta_al_que_duerme_al_raso() -> void:
	var pp := People.new()
	var p := pp.add(_person(DEN + Vector3(0, 0, 8)))
	var nap := Plan.sleep("duerme al raso, sobre su manta")
	nap["raso"] = true
	p.plan = [nap]
	p.step = 0
	var x := _world(1, pp)
	var sim: PeopleSim = x[1]
	var boar: int = (x[0] as Wildlife).animals.keys()[0]
	assert_false(p.out_of_reach(), "el jabalí lo ve")
	sim.boar_grunt(p, boar)
	assert_ne(String(p.current_step().get("k", "")), "dormir", "se despierta y se aparta: %s" % str(p.current_step()))

## La revisión de Gemini (8-dic): el colmillo no alcanza al que ya subió a la torre (o entró en su casa) en el rato
## en que el jabalí todavía no volvió a pensar (al lobo ya se le había corregido lo mismo).
func test_el_colmillo_no_alcanza_al_vigia_arriba() -> void:
	var pp := People.new()
	var g := pp.add(_person(DEN + Vector3(0, 0, 1)))
	g.plan = [Plan.watch(1, DEN + Vector3(0, 4, -2.4), 600.0, "vigila desde la torre")]
	g.step = 0
	g.walking = false
	var x := _world(1, pp)
	var wl: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var boar: int = wl.animals.keys()[0]
	run.tick(0.1)   # el cuerpo del jabalí nace en el primer tick
	wl.animals[boar].pos = DEN
	g.position = DEN + Vector3(0, 0, 1)
	var b: Dictionary = run._bodies[boar]
	b.estado = "carga"
	b.mira = g.id
	b.bite_t = 0.0
	var hp := g.health
	assert_true(g.out_of_reach(), "arriba de la torre")
	run._tusk_step(wl.animals[boar], b, 0.1)
	assert_eq(int(run.stats.get("colmillazos", 0)), 0, "arriba no lo alcanza")
	assert_eq(g.health, hp)
	g.plan = [Plan.wait(600.0, "espera al pie")]   # el mismo, en el piso: sí (que la prueba pruebe algo)
	b.bite_t = 0.0
	run._tusk_step(wl.animals[boar], b, 0.1)
	assert_eq(int(run.stats.get("colmillazos", 0)), 1, "en el piso lo alcanza")
