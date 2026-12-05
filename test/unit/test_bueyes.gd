extends GutTest
## Los bueyes, parte a (paso 10·3, como Manor Lords; docs/ALDEANOS.md 5.17): los dos del naufragio en
## la estaca, el corral con dos lugares, la mudanza y su aviso, el guardado y lo que hacen quietos.
## (Caminar hasta el corral y dibujarlos, en la sonda: sonda_bueyes.gd.)

func _pen(s: Sites, at: Vector3, done := true) -> int:
	var id := s.place("corral", at)
	if done: s.get_site(id).estado = "lista"
	return id

func test_los_del_naufragio_en_la_estaca() -> void:
	var o := Oxen.new()
	o.start(Vector3(10, 0, 10))
	assert_eq(o.oxen.size(), Oxen.START, "se salvan dos")
	assert_eq(o.oxen.map(func(x): return x.nombre), ["Lucero", "Barroso"])
	for ox in o.oxen:
		assert_eq(int(ox.corral), -1, "atados a la estaca")
		assert_true(Vector2(ox.pos.x - 10, ox.pos.z - 10).length() < 2.5, "al lado de ella")
	assert_ne(o.oxen[0].pos, o.oxen[1].pos, "cada uno en su lugar")

func test_el_corral_y_la_mudanza() -> void:
	var o := Oxen.new()
	o.start(Vector3(0, 0, 0))
	var s := Sites.new()
	var building := _pen(s, Vector3(30, 0, 0), false)
	assert_eq(o.free_places(s.get_site(building)), 0, "en obra todavía no")
	assert_true(o.house(s).is_empty(), "sin corral terminado, se quedan en la estaca")
	var pen := _pen(s, Vector3(40, 0, 0))
	assert_eq(o.free_places(s.get_site(pen)), Oxen.PEN_PLACES)
	var moved := o.house(s)
	assert_eq(moved.size(), 2, "los dos se mudan")
	assert_eq(o.in_pen(pen).size(), 2)
	assert_eq(o.free_places(s.get_site(pen)), 0, "el corral lleno")
	var a := o.home_spot(o.oxen[0], s)
	var b := o.home_spot(o.oxen[1], s)
	assert_true(Vector2(a.x - 40, a.z).length() < 2.5 and Vector2(b.x - 40, b.z).length() < 2.5, "adentro del corral")
	assert_ne(a, b, "cada uno en su lugar")
	assert_true(o.house(s).is_empty(), "ya mudados, nada más")
	assert_eq(Oxen.moved_text(["Lucero", "Barroso"], "al corral"), "Los bueyes Lucero y Barroso se van a vivir al corral.")
	assert_eq(Oxen.moved_text(["Lucero"], "al corral"), "El buey Lucero se va a vivir al corral.")

func test_se_guarda() -> void:
	var o := Oxen.new()
	o.start(Vector3(5, 1, 6))
	o.oxen[1].corral = 7
	o.oxen[1].pos = Vector3(20, 1, 3)
	var q := Oxen.new()
	q.load_state(JSON.parse_string(JSON.stringify(o.save_state())))
	assert_eq(q.stake, Vector3(5, 1, 6))
	assert_eq(q.oxen.map(func(x): return [x.id, x.nombre, x.corral]), o.oxen.map(func(x): return [x.id, x.nombre, x.corral]))
	assert_almost_eq(Vector3(q.oxen[1].pos).distance_to(Vector3(20, 1, 3)), 0.0, 0.001)
	q.add("Pinto")
	assert_eq(int(q.oxen.back().id), 3, "los ids siguen")
	var empty := Oxen.new()
	empty.load_state({"bueyes": ["roto", {"nombre": "Moreno"}]})
	assert_eq(empty.oxen.size(), 1, "lo roto no entra")

func test_quietos() -> void:
	assert_eq(OxenView.idle_anim(1, 0.0, true, 22.0), "echado", "en el corral, de noche, echado")
	var seen := {}
	for k in 70: seen[OxenView.idle_anim(1, float(k), false, 12.0)] = true
	assert_true(seen.has("pastar") and seen.has("quieto"), "de día, pasta y mira")
	assert_false(seen.has("echado"), "en la estaca no se echa")
	assert_ne(OxenView.idle_anim(1, 10.0, false, 12.0) == OxenView.idle_anim(2, 10.0, false, 12.0) and OxenView.idle_anim(1, 40.0, false, 12.0) == OxenView.idle_anim(2, 40.0, false, 12.0), true, "cada uno a su tiempo")

func test_la_estaca_afuera_del_campamento() -> void:
	var camp := {"centro": Vector3(50, 0, 50), "obstacles": [[Vector3(59, 0, 50), 2.0, "una pila"]]}
	var p := OxenRun.stake_spot(null, camp)
	assert_true(Vector2(p.x - 50, p.z - 50).length() >= OxenRun.STAKE_FROM - 0.01, "afuera de las pilas y las carpas")
	assert_true(Vector2(p.x - 59, p.z - 50).length() >= 4.5, "lejos de lo que ya está")
	assert_true(Sites.BUILDINGS.has("corral") and Sites.BUILDINGS.corral.get("corral", false))
	assert_true(BuildTool.OPTIONS.any(func(o): return o[0] == "corral"), "se construye desde el menú")

# ── Parte b: arrastrar con su guía ───────────────────────────────────────────

func _stocks(center: Vector3, logs: int) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("madera", logs)
	st.harvested("madera", logs)
	return st

func _boyero(job: int) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	p.job = job
	return p

## Un corral con sus dos bueyes, una pila de troncos y una choza en obra.
func _yard(logs: int) -> Dictionary:
	var st := _stocks(Vector3.ZERO, logs)
	var s := Sites.new()
	var pen := _pen(s, Vector3(-20, 0, 0))
	var o := Oxen.new()
	o.start(Vector3(-10, 0, 0))
	o.house(s)
	for ox in o.oxen: ox.pos = o.home_spot(ox, s)   # ya en el corral
	var hut := s.place("choza", Vector3(30, 0, 20))
	return {"st": st, "s": s, "pen": pen, "o": o, "hut": hut}

func test_que_arrastra() -> void:
	var y := _yard(20)
	var pen: Dictionary = y.s.get_site(y.pen)
	var job := Oxen.drag_for(pen, y.s, y.st, 0.0)
	assert_eq([job.obra, job.que, job.n], [y.hut, "madera", 6], "a la choza le faltan seis troncos: el buey los lleva de una vez")
	assert_eq(job.pila, y.st.pile_of("madera", Vector3.ZERO))
	# Con lo que ya viene en camino, si faltan menos de seis, a mano
	y.s.reserve_haul(y.hut, "madera", 99)
	assert_true(Oxen.drag_for(pen, y.s, y.st, 0.0).is_empty(), "faltan cinco: no vale sacar al buey")
	y.s.release(99)
	# Una pila con menos de seis libres no sirve
	var short := _yard(5)
	assert_true(Oxen.drag_for(short.s.get_site(short.pen), short.s, short.st, 0.0).is_empty(), "cinco troncos en la pila: a mano")
	# Lo que ya se quedó otro equipo
	assert_true(Oxen.drag_for(pen, y.s, y.st, 0.0, {y.hut: {"madera": 6}}).is_empty())
	assert_eq(Oxen.load_words("madera", 8), "8 troncos")
	assert_eq(Oxen.load_words("piedra", 6), "6 piedras")

func test_quien_lo_lleva() -> void:
	var y := _yard(20)
	var o: Oxen = y.o
	var pen: Dictionary = y.s.get_site(y.pen)
	var a := int(o.oxen[0].id)
	assert_eq(o.free_in(pen).size(), 2)
	o.claim(a, 7)
	assert_eq(o.guide_of(a), 7)
	assert_eq(o.leader_of(a), -1, "reservado: todavía no lo lleva")
	assert_eq(o.free_in(pen).size(), 1)
	assert_false(o.take(a, 8), "otro no se lo lleva")
	assert_true(o.take(a, 7))
	assert_eq([o.leader_of(a), o.led_by(7), o.holding(7)], [7, a, a])
	o.claim(int(o.oxen[1].id), 7)
	assert_eq(o.guide_of(a), -1, "reservar otro suelta el que tenía")
	assert_eq(o.give_back(7), int(o.oxen[1].id))
	assert_eq(o.give_back(7), -1)
	assert_eq(o.free_in(pen).size(), 2)
	o.oxen[0].pos = pen.pos + Vector3(40, 0, 0)
	assert_eq(o.free_in(pen).size(), 1, "el que vuelve solo de lejos todavía no está libre: no se le pone el yugo a 40 m")

func test_los_peones_le_dejan_lo_pesado_al_buey() -> void:
	var y := _yard(20)
	var here := Vector3(-14, 0, 0)
	var held: Dictionary = y.o.hold(y.s, y.st, {y.pen: [here]}, 0.0)
	assert_eq(held, {y.hut: {"madera": 6}}, "un equipo libre: los seis troncos de la choza son del buey")
	assert_true(y.s.next_haul(Vector3.ZERO, y.st.free_all(), 0.0, held).is_empty() or y.s.next_haul(Vector3.ZERO, y.st.free_all(), 0.0, held)[1] != "madera", "los peones no los llevan a mano")
	assert_eq(y.o.hold(y.s, y.st, {}, 0.0), {}, "sin boyero, nada que esperar")
	# El boyero que no saldría (a la tarde no vuelve antes de acostarse) no reserva nada (el revisor)
	var st: Stocks = y.st
	var ss: Sites = y.s
	var late := func(from: Vector3, pen: Dictionary, job: Dictionary) -> bool: return Decider.drag_fits(17.8, from, pen, job, st, ss)
	var early := func(from: Vector3, pen: Dictionary, job: Dictionary) -> bool: return Decider.drag_fits(9.0, from, pen, job, st, ss)
	assert_eq(y.o.hold(y.s, y.st, {y.pen: [here]}, 0.0, late), {}, "a la tarde, a mano")
	assert_eq(y.o.hold(y.s, y.st, {y.pen: [here]}, 0.0, early), {y.hut: {"madera": 6}})
	y.o.claim(int(y.o.oxen[0].id), 1)
	y.o.claim(int(y.o.oxen[1].id), 2)
	assert_eq(y.o.hold(y.s, y.st, {y.pen: [here, here]}, 0.0), {}, "sin buey libre, tampoco")

func test_el_boyero_va_con_el_buey() -> void:
	var y := _yard(20)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": Vector3(-14, 0, 0), "stocks": y.st, "sites": y.s, "day": 1, "job": y.s.get_site(y.pen), "oxen": y.o}
	var d := Decider.choose(_boyero(y.pen), ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "buey", "ir", "tomar", "ir", "entregar", "ir", "buey"])
	assert_eq([d.plan[1].accion, d.plan[7].accion], ["tomar", "dejar"], "le pone el yugo y se lo saca")
	assert_eq(int(d.plan[3].n), 6, "carga los seis en la rastra")
	assert_eq(d.reserve_haul, [y.hut, "madera", 6])
	assert_eq(d.reserve_ox, int(y.o.oxen[0].id))
	assert_string_contains(String(d.plan[4].que), "arrastra 6 troncos")
	# Sin nada pesado que arrastrar, ayuda como peón (no espera parado)
	y.s.reserve_haul(y.hut, "madera", 99)
	var e := Decider.choose(_boyero(y.pen), ctx)
	assert_ne(e.why[0][0], "puesto", "no espera en el corral")
	assert_eq(e.reserve_ox, -1)
	# A la tarde, un viaje que no vuelve antes de acostarse no se empieza
	y.s.release(99)
	ctx.hour = 17.8
	assert_eq(Decider.choose(_boyero(y.pen), ctx).reserve_ox, -1, "a paso de buey no llega")

func test_el_rastro_y_la_rastra() -> void:
	var s := Sites.new()
	var pen := s.get_site(_pen(s, Vector3(0, 0, 0)))
	var inside := Vector3(-0.6, 0, 1.0)
	var tr := OxenRun.start_trail(inside, Vector3(0, 0, 5), pen)
	assert_eq(tr.pts.size(), 4, "del corral, por la tranquera")
	assert_true(Oxen.inside_pen(pen, inside) and not Oxen.inside_pen(pen, tr.pts[2]))
	var total := OxenRun.trail_length(tr.pts)
	assert_almost_eq(OxenRun.follow_step(0.0, total, 0.1), OxenRun.CATCH_UP * 0.1, 0.001, "lo alcanza de a poco")
	assert_almost_eq(OxenRun.follow_step(0.0, total, 100.0), total - OxenRun.LEAD_M, 0.001, "y queda atrás del boyero")
	assert_eq(OxenRun.follow_step(5.0, 6.0, 1.0), 5.0, "si el boyero vuelve hacia él, espera")
	assert_eq(OxenRun.point_at(PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 0)]), 1.0), Vector3(1, 0, 0))
	# La rastra: la punta se acerca hasta la soga y la cola la sigue a su largo
	var fb := OxenView.drag(Vector3(0, 0, 0), Vector3(0, 0, -2.1), Vector3(0, 0, 3), 0.3)
	assert_almost_eq(fb[0].distance_to(Vector3(0, 0, 2.7)), 0.0, 0.001)
	assert_almost_eq(Vector2(fb[1].x - fb[0].x, fb[1].z - fb[0].z).length(), OxenView.SLEDGE_L, 0.001)
	var slack := OxenView.drag(Vector3(0, 0, 0), Vector3(0, 0, -2.1), Vector3(0, 0, 3), 5.0)
	assert_eq(slack[0], Vector3.ZERO, "floja, no se mueve")
	var rest := OxenView.rest_of(pen, 0)
	assert_false(Oxen.inside_pen(pen, rest[0]) or Oxen.inside_pen(pen, rest[1]), "echada afuera del corral")

func test_el_plan_del_boyero_se_guarda() -> void:
	var plan := [Plan.ox(3, "tomar", Vector3(1, 0, 2), "le pone el yugo a Lucero"), Plan.ox(3, "dejar", Vector3(1, 0, 2), "le saca el yugo"), {"k": "buey", "accion": "otra"}]
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify(plan)))
	assert_eq(back.size(), 2, "lo roto no entra")
	assert_eq([back[0].buey, back[0].accion, back[1].accion], [3, "tomar", "dejar"])
	var p := Person.new()
	p.ox = 3
	var q := Person.new()
	q.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq(q.ox, 3)

func test_en_el_bucle_el_buey_lleva_los_seis() -> void:
	var y := _yard(12)
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = y.st
	sim.sites = y.s
	sim.oxen = y.o
	add_child_autofree(sim)
	var boy: Person = null
	# El peón primero: decide antes que el boyero, y sin lo que esperan los bueyes se llevaría los troncos
	# de a uno (el revisor: con el boyero primero, la prueba pasaba aunque no existiera la espera)
	for at in [Vector3(3, 0, 0), Vector3(-14, 0, 2)]:
		var p := pp.add(Person.new())
		p.born = Person.born_for(30.0, Clock.day)
		p.position = at
		p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
		if at.x < 0.0: boy = p
	y.s.get_site(y.pen).auto = false
	y.s.get_site(y.pen).cupo = 1
	Clock.hour = 8.0
	var before: int = y.st.amount("madera")
	var led_seen := false
	var by_hand := 0
	for f in 20000:
		sim.step(1.0 / 30.0)
		if boy.ox >= 0: led_seen = true
		for p in pp.all():
			if p != boy and p.carry == "madera": by_hand += 1
		if int(y.s.get_site(y.hut).llego.get("madera", 0)) >= 6 and boy.ox < 0 and y.o.holding(boy.id) < 0: break
	assert_eq(boy.job, y.pen, "el boyero tiene su puesto en el corral")
	assert_true(led_seen, "lo llevó con el yugo")
	assert_eq(int(y.s.get_site(y.hut).llego.get("madera", 0)), 6, "le llegaron los seis")
	assert_eq(int(sim.stats.oxen), 1, "en un solo viaje con el buey")
	assert_eq(by_hand, 0, "el peón no se los llevó de a uno")
	assert_eq(y.st.amount("madera") + 6, before, "ni se pierde ni se crea un tronco")
	assert_eq(y.o.holding(boy.id), -1, "y lo devolvió")

func _loop_sim(y: Dictionary, pp: People) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = y.st
	sim.sites = y.s
	sim.oxen = y.o
	add_child_autofree(sim)
	return sim

func _worker(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func test_si_lo_interrumpen_con_la_rastra_cargada_vuelve_todo() -> void:
	var y := _yard(12)
	var pp := People.new()
	var boy := _worker(pp, Vector3(-14, 0, 2))
	var sim := _loop_sim(y, pp)
	y.s.get_site(y.pen).auto = false
	y.s.get_site(y.pen).cupo = 1
	Clock.hour = 8.0
	var before: int = y.st.amount("madera")
	for f in 20000:
		sim.step(1.0 / 30.0)
		if boy.ox >= 0 and boy.carry == "madera": break
	assert_eq([boy.carry, boy.carry_n], ["madera", 6], "con la rastra cargada")
	sim.interrupt(boy)
	assert_eq(boy.ox, -1)
	assert_eq(y.o.holding(boy.id), -1, "el buey quedó suelto: vuelve solo")
	assert_eq(boy.carry, "")
	assert_eq(y.st.amount("madera"), before, "los troncos volvieron a la pila")
	assert_eq(y.s.missing(y.hut, "madera"), 6, "y la obra los vuelve a esperar")

func test_al_cargar_el_boyero_vuelve_a_tener_su_buey() -> void:
	var y := _yard(12)
	var pp := People.new()
	var boy := _worker(pp, Vector3(-14, 0, 2))
	var other := _worker(pp, Vector3(-15, 0, 2))
	boy.ox = int(y.o.oxen[0].id)          # lo que se guardó: Person.ox, a mitad del arrastre
	boy.plan = [Plan.go_to(Vector3(20, 0, 15), "arrastra 6 troncos a la choza"), Plan.ox(boy.ox, "dejar", Vector3.ZERO, "le saca el yugo")]
	other.ox = int(y.o.oxen[0].id)        # roto: dos con el mismo buey
	other.plan = boy.plan.duplicate(true)
	var sim := _loop_sim(y, pp)
	Clock.hour = 8.0
	sim.step(1.0 / 30.0)
	assert_eq(y.o.led_by(boy.id), int(y.o.oxen[0].id), "se vuelve a anotar en Oxen")
	assert_eq(other.ox, -1, "el segundo lo suelta")

# ── Parte c: el panel y el aviso ─────────────────────────────────────────────

func test_quien_guia_a_cada_uno() -> void:
	var y := _yard(12)
	var o: Oxen = y.o
	var a := int(o.oxen[0].id)
	var b := int(o.oxen[1].id)
	assert_eq(o.guides_in(y.pen, []), [-1, -1], "sin boyeros, los dos sin guía")
	assert_eq(o.guides_in(y.pen, [7]), [7, -1], "un boyero: el primero lo tiene, el segundo no")
	o.claim(b, 9)
	assert_eq(o.guides_in(y.pen, [7, 9]), [7, 9], "el que lo va a buscar es su guía")
	assert_eq(o.guides_in(y.pen, [9]), [-1, 9], "el que lo va a buscar no cuenta para el otro")
	o.take(a, 7)
	assert_eq(o.guides_in(y.pen, [7, 9]), [7, 9])

func test_lo_que_dice_cada_fila() -> void:
	assert_eq(Oxen.status_words(false, false, false, "", 0, 0), ["Sin guía", "aviso"])
	assert_eq(Oxen.status_words(true, true, false, "", 0, 0), ["Su guía lo va a buscar", ""])
	assert_eq(Oxen.status_words(true, false, true, "", 0, 2), ["Va a cargar la rastra", ""])
	assert_eq(Oxen.status_words(true, false, true, "madera", 6, 4), ["Arrastrando troncos", "ok"])
	assert_eq(Oxen.status_words(true, false, true, "piedra", 6, 4), ["Arrastrando piedras", "ok"])
	assert_eq(Oxen.status_words(true, false, true, "", 0, 6), ["Vuelve al corral", ""])
	assert_eq(Oxen.status_words(true, false, false, "", 0, 0), ["Listo para arrastrar", ""])
	assert_eq(SiteCard.ox_button_words(false), "Asignar guía")
	assert_eq(SiteCard.ox_button_words(true), "Liberar guía")
	assert_eq(SiteCard.ox_add_tip(true), "Un peón pasa a ser su boyero.")
	assert_string_contains(SiteCard.ox_add_tip(false), "un boyero por buey", "subir el cupo más allá de los bueyes no sirve: el botón lo dice")

func test_el_aviso_del_buey_sin_guia() -> void:
	var text := Oxen.no_guide_text("Barroso", "la choza", "madera")
	assert_eq(text, "El buey Barroso no tiene guía y la choza espera troncos: asigná un boyero en el corral.")
	assert_eq(Notices.icon_for(text, "warning").get_file(), "icon_ox_resource.png", "con el buey")
	assert_eq(Notices.badge_for(text).get_file(), "icon_warning_resource.png", "y el signo")
	assert_eq(Notices.badge_for("Se terminó el corral."), "")
