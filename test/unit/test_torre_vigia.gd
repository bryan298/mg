extends GutTest
## La torre de vigía (8-dic, Watchtower; docs/AYUNTAMIENTO.md): una por nivel del ayuntamiento; el vigía con arco y
## flechas sube y le tira a los lobos y jabalíes que entren en su alcance (no a los ciervos); arriba no lo alcanzan;
## de a turnos cortos; el plan se guarda y se carga.

func _flat() -> TerrainData:
	var f := TerrainData.new(100, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _guard(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.bow_shots = Archery.BOW_SHOTS
	p.arrows = Archery.QUIVER
	return p

func test_una_torre_por_nivel_del_ayuntamiento() -> void:
	var s := Sites.new()
	assert_ne(s.build_locked("torre_vigia"), "", "sin ayuntamiento, con candado")
	var th := s.place(TownHall.TIPO, Vector3(10, 5, 10))
	s.get_site(th).estado = "lista"
	assert_eq(s.build_locked("torre_vigia"), "", "la casa comunal deja una")
	assert_eq(s.build_locked("arqueria"), "", "y la arquería, que hace las flechas")
	s.place("torre_vigia", Vector3(40, 5, 40))
	assert_ne(s.build_locked("torre_vigia"), "", "la segunda espera el nivel 2")
	assert_string_contains(s.build_locked("torre_vigia"), "torre")

func test_el_ayuntamiento_no_se_desarma() -> void:
	var s := Sites.new()
	var th := s.place(TownHall.TIPO, Vector3(10, 5, 10))
	s.get_site(th).estado = "lista"
	assert_ne(Sites.demolish_why_not(s.get_site(th)), "")

func test_le_tira_a_lobos_y_jabalies_en_su_alcance() -> void:
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.animals = {
		1: {"id": 1, "especie": "ciervo", "lugar": 0, "macho": true, "pos": Vector3(45, 5, 40), "yaw": 0.0},
		2: {"id": 2, "especie": "lobo", "lugar": 0, "macho": true, "pos": Vector3(60, 5, 40), "yaw": 0.0},
		3: {"id": 3, "especie": "jabali", "lugar": 0, "macho": true, "pos": Vector3(40, 5, 85), "yaw": 0.0}}
	var site := {"id": 1, "tipo": "torre_vigia", "pos": Vector3(40, 5, 40), "yaw": 0.0}
	assert_eq(Watchtower.target(site, w), 2, "el lobo a 20 m; el ciervo, más cerca, no; el jabalí, a 45 m, fuera")
	w.animals.erase(2)
	assert_eq(Watchtower.target(site, w), -1)
	assert_gt(Watchtower.hit_chance(20.0), Hunting.hit_chance(20.0), "desde arriba acierta un poco más")
	var top := Watchtower.top(site)
	assert_almost_eq(top.y, 9.0, 0.01, "el puesto, a 4 m del pie")
	assert_gt(Watchtower.ladder(site).z, 40.0, "la escalera adelante (+Z)")

func test_el_vigia_sube_y_le_tira_al_lobo() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var flat := _flat()
	var s := Sites.new()
	var tid := s.place("torre_vigia", Vector3(60, 5, 60))
	var tower := s.get_site(tid)
	tower.estado = "lista"
	tower.auto = false
	tower.cupo = 1
	var pp := People.new()
	var g := pp.add(_guard(Vector3(60, 5, 66)))
	g.job = tid
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(170, 5, 170), "radio": 20.0, "tope": 4, "inicial": 0, "giro": 0.0}], 7, 10)
	w.animals[50] = {"id": 50, "especie": "lobo", "lugar": 0, "macho": true, "pos": Vector3(60, 5, 82), "yaw": 0.0}
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = Stocks.new()   # sin pilas: ya está armado
	sim.stocks.setup([])
	sim.tents = [Vector3(90, 5, 20)]
	sim.camp = Vector3(90, 5, 20)
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife = w
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	var up := false
	var safe := true
	for i in 600:
		sim.step(0.1)
		if String(g.current_step().get("k", "")) == "vigilar" and not g.walking:
			up = true
			if not g.out_of_reach(): safe = false
		if not w.animals.has(50): break
	assert_true(up, "subió a vigilar: %s · %s · job %d" % [str(g.current_step()), str(g.why.slice(0, 5)), g.job])
	assert_true(safe, "arriba no lo alcanzan")
	assert_lt(g.arrows, Archery.QUIVER, "tiró")
	assert_gt(int(sim.stats.get("flechas_torre", 0)), 0)
	assert_false(w.animals.has(50) and float(w.animals[50].get("vida", Fight.hp_of("lobo"))) >= Fight.hp_of("lobo"), "le pegó (o lo mató)")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_sin_flechas_espera_y_lo_dice() -> void:
	var p := _guard(Vector3.ZERO)
	p.arrows = 0
	assert_ne(Archery.wait_why(p, 0, 0), "", "sin flechas y sin de dónde sacar")
	assert_eq(Watchtower.watch_text(false, false), "sin arco o sin flechas: los hace la arquería")

func test_el_turno_se_guarda() -> void:
	var st := Plan.watch(7, Vector3(1.5, 9.0, -2.25), 33.0, "vigila desde la torre")
	var back: Array = Plan.sanitize([st])
	assert_eq(back.size(), 1)
	assert_eq(String(back[0].k), "vigilar")
	assert_eq(int(back[0].obra), 7)
	assert_almost_eq(float(back[0].ay), 9.0, 0.01)
	assert_almost_eq(float(back[0].s), 33.0, 0.01)

## Lo del revisor (8-dic): la alarma de los lobos y la campana no bajan al vigía de la torre, ni lo mandan a tocarla.
func test_la_alarma_no_baja_al_vigia() -> void:
	var pp := People.new()
	var g := pp.add(_guard(Vector3(60, 5, 66)))
	var sim := PeopleSim.new()
	sim.setup(pp, _flat(), RID(), Vector3.ZERO)
	add_child_autofree(sim)
	g.plan = [Plan.watch(1, Vector3(60, 9, 60), 30.0, "vigila desde la torre")]
	g.step = 0
	g.walking = false
	assert_true(g.out_of_reach())
	sim._alarm(g.position, -1)
	assert_eq(String(g.current_step().get("k", "")), "vigilar", "sigue arriba")
	assert_false(sim._can_ring(g), "no baja a tocar la campana")
	var back: Array = Plan.sanitize([{"k": "vigilar", "obra": 1, "s": 30.0, "ax": 1.0, "ay": 9.0, "az": 2.0, "que": "vigila", "tiro": 0.8}])
	assert_almost_eq(float(back[0].tiro), 0.8, 0.001, "el tiro a medias se guarda")


## El vigía sin arco (8-dic): va a las pilas, se cuelga el arco, llena el carcaj y recién ahí sube.
func test_sin_arco_va_a_buscarlo_y_sube() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var s := Sites.new()
	var tid := s.place("torre_vigia", Vector3(60, 5, 60))
	var tower := s.get_site(tid)
	tower.estado = "lista"
	tower.auto = false
	tower.cupo = 1
	var pp := People.new()
	var g := pp.add(_guard(Vector3(60, 5, 66)))
	g.bow_shots = 0
	g.arrows = 0
	g.job = tid
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, _flat(), RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = Stocks.new()
	sim.stocks.setup([{"tipo": "arco", "uso": Vector3(50, 5, 60)}, {"tipo": "flechas", "uso": Vector3(50, 5, 64)}])
	sim.stocks.deposit_at(0, "arco", 2)
	sim.stocks.deposit_at(1, "flechas", 20)
	sim.tents = [Vector3(90, 5, 20)]
	sim.camp = Vector3(90, 5, 20)
	add_child_autofree(sim)
	var up := false
	for i in 1500:
		sim.step(0.1)
		if String(g.current_step().get("k", "")) == "vigilar" and not g.walking:
			up = true
			break
	assert_true(up, "subió: %s · %s" % [str(g.current_step()), str(g.why.slice(0, 4))])
	assert_true(Archery.armed(g), "con arco y flechas")
	assert_eq(g.bow_shots, Archery.BOW_SHOTS)
	assert_eq(g.arrows, Archery.QUIVER)
	assert_eq(int(sim.stocks.piles[0].n), 1, "se llevó un arco")
	assert_eq(int(sim.stocks.piles[1].n), 20 - Archery.QUIVER, "y un carcaj")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
