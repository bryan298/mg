extends GutTest
## La carretilla (paso 10·2, como Manor Lords): dos en el depósito y dos en el granero terminados;
## quien sale con una lleva lo de cuatro viajes a mano y la devuelve. Lo puro, la reserva, el acarreo
## de a varios (y lo que sobra), cuándo se va a buscar una y el guardado del plan.
## (Empujarla y estacionarla, en la sonda: sonda_carretilla.gd.)

func _piles(center: Vector3) -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

func _stocks(center: Vector3, logs: int) -> Stocks:
	var st := Stocks.new()
	st.setup(_piles(center))
	st.deposit("madera", logs)
	st.harvested("madera", logs)
	return st

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _peon() -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	return p

func test_lo_puro() -> void:
	assert_eq(Barrows.capacity_of({"tipo": "deposito", "estado": "lista"}), 2)
	assert_eq(Barrows.capacity_of({"tipo": "granero", "estado": "lista"}), 2)
	assert_eq(Barrows.capacity_of({"tipo": "deposito", "estado": "obra"}), 0, "en obra todavía no")
	assert_eq(Barrows.capacity_of({"tipo": "choza", "estado": "lista"}), 0)
	assert_eq(Barrows.load_for(1), 4, "cuatro troncos o piedras")
	assert_eq(Barrows.load_for(PeopleBalance.GRANARY_CARRY), 24, "lo de cuatro viajes al granero")
	assert_false(Barrows.worth(1.0), "un viaje a mano: no vale ir a buscarla")
	assert_true(Barrows.worth(10.0 / PeopleBalance.GRANARY_CARRY), "10 raciones al granero son dos viajes a mano")
	assert_true(Barrows.worth(2.0))
	# Estacionadas al costado del edificio, y quien va a buscarla se para afuera de ellas
	var s := {"id": 1, "tipo": "deposito", "estado": "lista", "pos": Vector3(10, 0, 10), "yaw": 0.0}
	var slot := Barrows.slot_of(s, 0)
	assert_true(slot.origin.x > 10.0 + 2.7, "afuera de la cerca derecha")
	assert_true(Barrows.stand_point(s).x > slot.origin.x, "y el que la busca, más afuera")
	var turned := s.duplicate()
	turned.yaw = PI
	assert_true(Barrows.slot_of(turned, 0).origin.x < 10.0 - 2.7, "gira con el edificio")

func test_reservar_sacar_y_devolver() -> void:
	var s := Sites.new()
	var depot := s.get_site(_built(s, "deposito", Vector3(10, 0, 10)))
	var b := s.barrows
	assert_eq(b.free_of(depot), 2)
	assert_true(b.claim(depot, 1))
	assert_true(b.claim(depot, 2))
	assert_false(b.claim(depot, 3), "las dos reservadas")
	assert_eq(b.held(int(depot.id)), 0, "reservadas todavía están estacionadas")
	assert_true(b.take(depot, 1), "la saca el que la reservó")
	assert_eq(b.holding(1), int(depot.id))
	assert_false(b.take(depot, 3), "sin reserva y sin libres, no")
	assert_eq(b.give_back(2), int(depot.id), "el que la reservó y no fue la suelta")
	assert_true(b.take(depot, 3), "ahora sí: una libre")
	assert_eq(b.held(int(depot.id)), 2)
	var back: Array = []
	b.changed.connect(func(id: int): back.append(id))
	b.give_back(1)
	assert_eq(back, [int(depot.id)], "devolver una en la mano avisa al dibujo")
	assert_eq(b.give_back(99), -1)
	s.load_state(s.save_state())
	assert_eq(s.barrows.held(int(depot.id)), 0, "no se guardan: la de la mano la guarda la persona")

func test_acarreo_de_a_varios_y_lo_que_sobra() -> void:
	var s := Sites.new()
	var hut := s.place("choza", Vector3(30, 0, 0))   # pide 6 troncos
	assert_true(s.reserve_haul(hut, "madera", 1, 4))
	assert_eq(s.missing(hut, "madera"), 2, "cuatro en camino")
	assert_true(s.reserve_haul(hut, "madera", 2, 4))
	assert_eq(s.missing(hut, "madera"), 0, "el segundo reserva solo los dos que faltan")
	s.release(2)
	assert_eq(s.missing(hut, "madera"), 2, "soltar devuelve lo reservado, no uno solo")
	assert_true(s.deliver(hut, "madera", 4, 1))
	assert_eq(s.last_taken, 4)
	assert_eq(int(s.get_site(hut).llego.madera), 4)
	assert_true(s.reserve_haul(hut, "madera", 3, 4))
	assert_true(s.deliver(hut, "madera", 4, 3), "trae cuatro y faltaban dos")
	assert_eq(s.last_taken, 2, "recibe dos: los otros dos vuelven a la pila (PeopleSim)")
	assert_eq(int(s.get_site(hut).llego.madera), 6)

func test_va_a_buscar_la_carretilla_si_conviene() -> void:
	var camp := Vector3(0, 0, 0)
	var st := _stocks(camp, 10)
	var s := Sites.new()
	var log_pile := st.pile_of("madera", camp)
	var depot := _built(s, "deposito", st.piles[log_pile].uso + Vector3(12, 0, 0))   # cerca de la pila de troncos
	var hut := s.place("choza", camp + Vector3(30, 0, 20))
	var ctx := {"hour": 10.0, "camp": camp, "from": camp, "stocks": st, "sites": s, "day": 1}
	var d := Decider.choose(_peon(), ctx)
	assert_eq(d.why[0][0], "acarrear")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "carretilla", "ir", "tomar", "ir", "entregar", "ir", "carretilla"])
	assert_eq(d.reserve_haul, [hut, "madera", 4], "cuatro troncos de una vez")
	assert_eq(d.reserve_barrow, depot)
	assert_eq(int(d.plan[3].n), 4)
	assert_eq([d.plan[1].accion, d.plan[7].accion], ["tomar", "dejar"], "la saca y la devuelve")
	# Con las dos en uso, a mano
	s.barrows.claim(s.get_site(depot), 101)
	s.barrows.claim(s.get_site(depot), 102)
	assert_eq(Decider.choose(_peon(), ctx).plan.map(func(x): return x.k), ["ir", "tomar", "ir", "entregar"], "sin carretilla libre, a mano")
	s.barrows.clear()
	# Si falta uno solo, a mano (no vale ir a buscarla)
	for who in 5:
		s.reserve_haul(hut, "madera", 200 + who)
	assert_eq(s.missing(hut, "madera"), 1)
	assert_eq(Decider.choose(_peon(), ctx).plan.size(), 4, "un solo tronco: a mano")

func test_un_deposito_lejos_no_sirve() -> void:
	var camp := Vector3(0, 0, 0)
	var st := _stocks(camp, 10)
	var s := Sites.new()
	_built(s, "deposito", camp + Vector3(120, 0, 0))   # lejos de la pila
	s.place("choza", camp + Vector3(30, 0, 20))
	var d := Decider.choose(_peon(), {"hour": 10.0, "camp": camp, "from": camp, "stocks": st, "sites": s, "day": 1})
	assert_eq(d.plan.size(), 4, "a mano: el depósito queda lejos de donde se carga")
	assert_eq(d.reserve_barrow, -1)

func test_el_plan_se_guarda() -> void:
	var p := _peon()
	p.barrow = 7
	p.plan = [Plan.barrow(7, "tomar", Vector3(1, 0, 2), "saca la carretilla"), Plan.take(3, Vector3.ZERO, "carga", 24), Plan.barrow(7, "dejar", Vector3(1, 0, 2), "la deja")]
	var q := Person.new()
	q.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq(q.barrow, 7, "la que empuja se guarda")
	assert_eq(q.plan.map(func(x): return x.k), ["carretilla", "tomar", "carretilla"])
	assert_eq(int(q.plan[1].n), 24, "24 raciones se cargan también después de cargar la partida")
	assert_eq(q.plan[2].accion, "dejar")
	var bad := Plan.sanitize([{"k": "carretilla", "obra": 7, "accion": "romper"}])
	assert_true(bad.is_empty(), "una acción rara no entra")
	var walk := Plan.go_to(Vector3(5, 0, 5), "camina hasta la aldea")
	walk["llegada"] = true
	assert_true(Plan.sanitize([walk])[0].get("llegada", false), "la caminata de los que llegan por mar se guarda marcada")

# ── En el bucle (PeopleSim) ─────────────────────────────────────────────────

func _sim(pp: People, st: Stocks, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	return sim

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Los troncos: en las pilas, en la obra y en la mano.
func _logs(st: Stocks, s: Sites, pp: People, hut: int) -> int:
	var n := st.amount("madera") + int(s.get_site(hut).llego.get("madera", 0))
	for p in pp.all(): if p.carry == "madera": n += p.carry_n
	return n

func test_en_el_bucle_seis_troncos_en_dos_viajes() -> void:
	var st := _stocks(Vector3.ZERO, 10)
	var s := Sites.new()
	var log_pile := st.pile_of("madera", Vector3.ZERO)
	var depot := _built(s, "deposito", st.piles[log_pile].uso + Vector3(10, 0, 0))
	var hut := s.place("choza", Vector3(30, 0, 20))
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 0))
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	var before := _logs(st, s, pp, hut)
	var max_held := 0
	for f in 12000:
		sim.step(1.0 / 30.0)
		max_held = maxi(max_held, s.barrows.held(depot))
		assert_lte(s.barrows.used(depot), 2, "nunca más de dos")
		if int(s.get_site(hut).llego.get("madera", 0)) >= 6 and p.barrow < 0: break
	assert_eq(int(s.get_site(hut).llego.get("madera", 0)), 6, "le llegaron los seis")
	assert_eq(int(sim.stats.hauled), 2, "en dos viajes (4 y 2), no seis")
	assert_eq(max_held, 1, "con una carretilla")
	assert_eq(_logs(st, s, pp, hut), before, "ni se pierde ni se crea un tronco")
	assert_eq(s.barrows.held(depot), 0, "y la devolvió")

func test_si_muere_empujandola_vuelve_todo() -> void:
	var st := _stocks(Vector3.ZERO, 10)
	var s := Sites.new()
	var log_pile := st.pile_of("madera", Vector3.ZERO)
	var depot := _built(s, "deposito", st.piles[log_pile].uso + Vector3(10, 0, 0))
	var hut := s.place("choza", Vector3(30, 0, 20))
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 0))
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	var before := _logs(st, s, pp, hut)
	for f in 6000:
		sim.step(1.0 / 30.0)
		if p.barrow >= 0 and p.carry == "madera": break
	assert_true(p.barrow >= 0 and p.carry_n == 4, "la empuja cargada")
	sim.die(p, "frío")
	assert_eq(s.barrows.held(depot) + s.barrows.used(depot), 0, "la carretilla vuelve a su lugar")
	assert_eq(_logs(st, s, pp, hut), before, "los troncos vuelven a la pila")
	assert_eq(s.missing(hut, "madera"), 6, "y la obra los vuelve a pedir")

func test_al_cargar_vuelve_a_anotarse() -> void:
	var st := _stocks(Vector3.ZERO, 0)
	var s := Sites.new()
	var depot := _built(s, "deposito", Vector3(10, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 0))
	var q := _adult(pp, Vector3(4, 0, 0))
	p.barrow = depot   # la empujaba al guardar, a mitad de su plan
	p.plan = [Plan.go_to(Vector3(40, 0, 0), "lleva troncos"), Plan.barrow(depot, "dejar", Vector3(10, 0, 0), "la deja")]
	q.barrow = 99      # de un edificio que ya no está
	q.plan = [Plan.go_to(Vector3(40, 0, 0), "lleva troncos")]
	var sim := _sim(pp, st, s)
	sim.step(1.0 / 30.0)
	assert_eq(s.barrows.holding(p.id), depot, "la de la mano se anota en el depósito")
	assert_eq(s.barrows.free_of(s.get_site(depot)), 1)
	assert_eq(q.barrow, -1, "la de un edificio que no está se suelta")
