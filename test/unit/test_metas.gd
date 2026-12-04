extends GutTest
## Las metas por edificio (paso 10·1, como Farthest Frontier): parar en el tope, volver bajo el mínimo,
## lo que cuentan (pilas y despensas), el aviso, la espera en el puesto y el guardado.

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _stocks() -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for p in st.piles: p.n = 0
	return st

func _pile(st: Stocks, kind: String) -> int:
	for i in st.piles.size():
		if st.piles[i].tipo == kind and int(st.piles[i].get("obra", -1)) == -1: return i
	return -1

func test_lo_puro() -> void:
	assert_true(Limits.has_limit("pescador") and Limits.has_limit("saladero") and Limits.has_limit("lenador"))
	assert_false(Limits.has_limit("lenera"), "la leñera tiene su meta propia")
	assert_false(Limits.has_limit("granja"), "la granja sigue a la estación")
	assert_eq(Limits.product_of("pescador"), "pescado_fresco")
	assert_eq(Limits.product_of("saladero"), "pescado")
	assert_eq(Limits.product_of("salina"), "sal")
	assert_eq(Limits.clamp_pair(40, 60), [40, 40 - Limits.STEP], "el mínimo siempre debajo del tope, con margen")
	assert_eq(Limits.clamp_pair(0, 0), [1 + Limits.STEP, 1], "con 0 no volvería nunca: el mínimo es 1 (vuelve al vaciarse)")
	assert_eq(Limits.clamp_pair(900, 20), [Limits.MAX, 20])
	# El margen: trabaja hasta el tope y, parado, vuelve recién debajo del mínimo
	assert_false(Limits.stays_stopped(39, 40, 20, false))
	assert_true(Limits.stays_stopped(40, 40, 20, false), "llegó al tope: para")
	assert_true(Limits.stays_stopped(25, 40, 20, true), "bajó, pero no del mínimo: sigue parado")
	assert_false(Limits.stays_stopped(19, 40, 20, true), "debajo del mínimo: vuelve")
	assert_eq(Limits.of({"tipo": "pescador"}), {"on": false, "tope": 40, "minimo": 20}, "apagada, con lo sugerido")
	assert_eq(Limits.stop_text("pescador", 40), "La choza del pescador paró: hay 40 pescados frescos guardados.")
	assert_string_contains(Limits.wait_why(32, {"minimo": 20}, "salina"), "hay 32 sacos de sal: para hasta que baje de 20")

func test_para_y_vuelve_y_avisa() -> void:
	var st := _stocks()
	var s := Sites.new()
	var fisher := _built(s, "pescador", Vector3(50, 0, 0))
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var seen: Array = []
	s.limit_changed.connect(func(id: int, stopped: bool, have: float): seen.append([id, stopped, int(have)]))
	st.piles[_pile(st, "pescado_fresco")].n = 30
	s.check_limits(st)
	assert_false(Sites.stopped(s.get_site(fisher)), "sin meta prendida, trabaja siempre")
	s.set_limit(fisher, true, 40, 20)
	s.store_food(hut, "pescado_fresco", 10)   # lo de las despensas también cuenta
	assert_almost_eq(s.product_total("pescado_fresco", st), 40.0, 0.001)
	s.check_limits(st)
	assert_true(Sites.stopped(s.get_site(fisher)), "40 de 40: para")
	assert_eq(seen, [[fisher, true, 40]], "y avisa una vez")
	st.piles[_pile(st, "pescado_fresco")].n = 15
	s.check_limits(st)
	assert_true(Sites.stopped(s.get_site(fisher)), "25: sigue parado")
	st.piles[_pile(st, "pescado_fresco")].n = 9
	s.check_limits(st)
	assert_false(Sites.stopped(s.get_site(fisher)), "19: vuelve")
	assert_eq(seen.size(), 2)
	s.set_limit(fisher, true, 10, 5)
	s.check_limits(st)
	assert_true(Sites.stopped(s.get_site(fisher)))
	s.set_limit(fisher, false, 10, 5)
	assert_false(Sites.stopped(s.get_site(fisher)), "apagarla lo suelta")
	s.set_limit(hut, true, 10, 5)
	assert_false(s.get_site(hut).has("limite"), "una casa no tiene meta")

func test_su_gente_espera_en_el_puesto() -> void:
	var st := _stocks()
	var s := Sites.new()
	var salt := _built(s, "salina", Vector3(50, 0, 0))
	s.set_limit(salt, true, 10, 5)
	st.piles[_pile(st, "sal")].n = 12
	s.check_limits(st)
	var pp := People.new()
	var q := pp.add(Person.new())
	q.born = Person.born_for(30.0, Clock.day)
	q.position = Vector3(45, 0, 0)
	q.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	q.job = salt
	var d := Decider.choose(q, {"hour": 10.0, "camp": Vector3.ZERO, "from": q.position, "stocks": st, "sites": s, "day": Clock.day,
		"job": s.get_site(salt), "air": 20.0, "weather": {}})
	assert_eq(d.why[0][0], "puesto", "parada: espera en su puesto")
	assert_string_contains(String((d.plan as Array).back().que), "hay 12 sacos de sal: para hasta que baje de 5", "y dice por qué")

func test_se_guarda() -> void:
	var s := Sites.new()
	var fisher := _built(s, "pescador", Vector3(50, 0, 0))
	s.set_limit(fisher, true, 35, 12)
	s.get_site(fisher)["parado"] = true
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Limits.of(back.get_site(fisher)), {"on": true, "tope": 35, "minimo": 12})
	assert_true(Sites.stopped(back.get_site(fisher)))
	var odd := s.save_state()
	odd.obras[0]["limite"] = {"on": true, "tope": 9999, "minimo": 50000}
	var b2 := Sites.new()
	b2.load_state(odd)
	assert_eq(Limits.of(b2.get_site(fisher)), {"on": true, "tope": Limits.MAX, "minimo": Limits.MAX - Limits.STEP}, "lo raro se ordena al cargar")

func test_lo_del_revisor() -> void:
	var st := _stocks()
	var s := Sites.new()
	var fisher := _built(s, "pescador", Vector3(50, 0, 0))
	var empty_hut := _built(s, "choza", Vector3(20, 0, 0))
	s.set_limit(fisher, true, 40, 20)
	st.piles[_pile(st, "pescado_fresco")].n = 40
	s.check_limits(st)
	assert_true(Sites.stopped(s.get_site(fisher)))
	s.set_limit(fisher, true, 60, 20)
	assert_false(Sites.stopped(s.get_site(fisher)), "subir el tope de uno parado lo hace volver")
	s.check_limits(st)
	assert_false(Sites.stopped(s.get_site(fisher)), "y no para: 40 de 60")
	# Lo que va en la mano cuenta: sacar para la despensa no lo hace arrancar
	s.set_limit(fisher, true, 40, 35)
	s.check_limits(st)
	assert_true(Sites.stopped(s.get_site(fisher)))
	st.piles[_pile(st, "pescado_fresco")].n = 30
	var changes := s.check_limits(st, {"pescado_fresco": 10})
	assert_true(Sites.stopped(s.get_site(fisher)), "30 en la pila y 10 en la mano: sigue parado")
	assert_eq(changes, [])
	changes = s.check_limits(st)
	assert_eq(changes, [[fisher, false]], "sin contar la mano, volvía (y lo devuelve para que su gente deje la espera)")
	# Las despensas de una casa vacía no cuentan
	s.occupied = {}
	s.store_food(empty_hut, "pescado_fresco", 10)
	assert_almost_eq(s.product_total("pescado_fresco", st), 30.0, 0.001, "una casa vacía no come")
	s.occupied = {empty_hut: true}
	assert_almost_eq(s.product_total("pescado_fresco", st), 40.0, 0.001)
	# Al cargar sin valores, los sugeridos de cada edificio
	var salt := _built(s, "salina", Vector3(80, 0, 0))
	var data := s.save_state()
	for o in data.obras:
		if int(o.id) == salt: o["limite"] = {"on": true}
	var back := Sites.new()
	back.load_state(data)
	assert_eq(Limits.of(back.get_site(salt)), {"on": true, "tope": 30, "minimo": 15})
