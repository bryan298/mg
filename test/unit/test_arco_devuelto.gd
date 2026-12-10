extends GutTest
## H16-01 de la fase 16 de Gemini (10-dic): el cazador que deja el puesto o se muere devuelve el arco y las flechas a
## las pilas; si no, la cabaña se quedaba sin arcos (en las cuatro aldeas, ni una presa en los años 2 y 3).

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

func _gear_stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([{"tipo": "arco", "uso": Vector3(5, 0, 0), "xf": Transform3D(Basis(), Vector3(5, 0, 0))},
		{"tipo": "flechas", "uso": Vector3(6, 0, 0), "xf": Transform3D(Basis(), Vector3(6, 0, 0))}])
	return st

func test_quien_usa_arco() -> void:
	assert_true(Archery.uses_bow("cazador"))
	assert_true(Archery.uses_bow("torre_vigia"), "el vigía también")
	assert_false(Archery.uses_bow("granja"))

func test_devuelve_flechas_y_el_arco_si_no_esta_gastado() -> void:
	var st := _gear_stocks()
	var p := Person.new()
	p.bow_shots = 111
	p.arrows = 7
	assert_eq(Archery.return_gear(p, st, Vector3.ZERO), [1, 7])
	assert_eq(int(st.piles[0].n), 1, "el arco, a la pila")
	assert_eq(int(st.piles[1].n), 7, "las flechas, a la pila")
	assert_eq([p.bow_shots, p.arrows], [0, 0], "y ya no los lleva")
	p.bow_shots = 20
	p.arrows = 2
	assert_eq(Archery.return_gear(p, st, Vector3.ZERO), [0, 2], "gastado (menos de la mitad): se tira; devolverlo era arreglarlo gratis")

func test_al_dejar_el_puesto_lo_devuelve() -> void:
	var pp := People.new()
	var st := _gear_stocks()
	var s := Sites.new()
	var hut := s.place("cazador", Vector3(20, 0, 0), 0.0)
	var sim := _sim(pp, st, s)
	var hunter := _adult(pp, Vector3(18, 0, 0))
	hunter.job = hut
	hunter.bow_shots = Archery.BOW_SHOTS
	hunter.arrows = 10
	sim.return_idle_gear()
	assert_eq(hunter.arrows, 10, "con su puesto de cazador, lo conserva")
	hunter.job = -1   # el reparto lo sacó (o se demolió la cabaña, o se enfermó)
	sim.return_idle_gear()
	assert_eq([hunter.bow_shots, hunter.arrows], [0, 0])
	assert_eq([int(st.piles[0].n), int(st.piles[1].n)], [1, 10], "la cabaña vuelve a tener con qué cazar")

func test_al_morir_lo_devuelve() -> void:
	var pp := People.new()
	var st := _gear_stocks()
	var sim := _sim(pp, st, Sites.new())
	var hunter := _adult(pp, Vector3(3, 0, 0))
	hunter.bow_shots = 90
	hunter.arrows = 4
	sim.die(hunter, "frío")
	assert_eq([int(st.piles[0].n), int(st.piles[1].n)], [1, 4])
