extends GutTest
## El mercado, parte a (paso 10·4, como Farthest Frontier; docs/ALDEANOS.md 5.18): el puesto guarda
## comida, leña y agua como una despensa grande, y su mercader lo llena desde las pilas.
## (El modelo, los niveles a la vista y el mercader en el juego, en la sonda: sonda_mercado.gd.)

func _stocks(center: Vector3, food := {"nabo": 20, "queso": 8}, firewood := 10) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for kind in food:
		st.deposit(kind, int(food[kind]))
		st.harvested(kind, int(food[kind]))
	if firewood > 0:
		st.deposit("leña", firewood)
		st.harvested("leña", firewood)
	return st

func _stall(s: Sites, at := Vector3(20, 0, 0)) -> Dictionary:
	var id := s.place("puesto", at)
	s.get_site(id).estado = "lista"
	return s.get_site(id)

const WATER := [{"uso": Vector3(-10, 0, 0), "mira": Vector3(-11, 0, 0), "nombre": "del lago"}]

func test_el_puesto_guarda_como_una_despensa_grande() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	assert_true(Market.is_stall(stall))
	assert_true(BuildTool.OPTIONS.any(func(o): return o[0] == "puesto"), "se construye desde el menú (M)")
	assert_eq(s.store_food(int(stall.id), "nabo", 30), PeopleBalance.MARKET_FOOD, "hasta 24 raciones")
	assert_eq(s.store_firewood(int(stall.id), 20), PeopleBalance.MARKET_FIREWOOD, "hasta 12 atados")
	assert_eq(s.store_water(int(stall.id), 20), PeopleBalance.MARKET_WATER, "hasta 12 tragos")
	assert_eq(s.stored_food(), PeopleBalance.MARKET_FOOD, "cuenta en las raciones de la barra")
	var hut := s.place("choza", Vector3(0, 0, 0))
	s.get_site(hut).estado = "lista"
	s.store_firewood(hut, 4)
	s.burn(24.0, -10.0)
	assert_eq(Sites.firewood_of(s.get_site(int(stall.id))), float(PeopleBalance.MARKET_FIREWOOD), "la leña del puesto no se quema: no es una casa")
	assert_lt(Sites.firewood_of(s.get_site(hut)), 4.0, "y en la misma llamada la casa sí quema (si no, la prueba de arriba no decía nada: el pulido)")
	assert_eq(s.store_food(hut, "nabo", 30), PeopleBalance.HOME_FOOD, "la casa sigue con lo suyo")
	var obra := s.place("puesto", Vector3(40, 0, 0))
	assert_eq(s.store_food(obra, "nabo", 5), 0, "en obra todavía no guarda")

func test_casi_vacio_a_medias_o_lleno() -> void:
	assert_eq(Market.level(0, 24), 0)
	assert_eq(Market.level(3, 24), 1, "casi vacío")
	assert_eq(Market.level(12, 24), 2, "a medias")
	assert_eq(Market.level(24, 24), 3, "lleno")
	assert_eq(Market.level(20, 24), 3)

func test_lo_que_trae_primero() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	s.store_food(int(stall.id), "nabo", 24)
	s.store_water(int(stall.id), 12)
	var job := Market.fill_job(stall, s, st, WATER)
	assert_eq([job.que, job.n], ["leña", PeopleBalance.MARKET_FIREWOOD_CARRY], "le falta la leña: un atado de cuatro")
	assert_eq(job.pila, st.pile_of("leña", stall.pos))
	s.store_firewood(int(stall.id), 12)
	assert_true(Market.fill_job(stall, s, st, WATER).is_empty(), "lleno, nada")
	assert_eq(Market.wait_why(stall, s, st, WATER), "el puesto está lleno")
	# Sin leña en las pilas, lo dice
	var s2 := Sites.new()
	var stall2 := _stall(s2)
	s2.store_food(int(stall2.id), "nabo", 24)
	s2.store_water(int(stall2.id), 12)
	var none := _stocks(Vector3.ZERO, {"nabo": 20}, 0)
	assert_true(Market.fill_job(stall2, s2, none, WATER).is_empty())
	assert_eq(Market.wait_why(stall2, s2, none, WATER), "no hay leña para traer")
	# El agua, del agua más cerca, de a un balde
	var s3 := Sites.new()
	var stall3 := _stall(s3)
	s3.store_food(int(stall3.id), "nabo", 24)
	s3.store_firewood(int(stall3.id), 12)
	var w := Market.fill_job(stall3, s3, st, WATER)
	assert_eq([w.que, w.n, w.agua.nombre], ["agua", PeopleBalance.WATER_CARRY, "del lago"])

func test_la_comida_variada() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO, {"nabo": 160, "queso": 90})   # con lo salvado del naufragio (50 quesos, 5-dic): 160 nabos contra 140 quesos
	assert_eq(Market.food_to_bring(stall, st), "nabo", "la que más hay")
	s.store_food(int(stall.id), "nabo", 6)
	assert_eq(Market.food_to_bring(stall, st), "queso", "con nabo ya en el puesto, el queso")
	s.store_firewood(int(stall.id), 12)
	s.store_water(int(stall.id), 12)
	var job := Market.fill_job(stall, s, st, WATER)
	assert_eq([job.que, job.tipo], ["comida", "queso"], "el viaje de verdad trae el queso")

## El pulido del mercado: con la regla de antes (lo que más sobra menos 3 por cada una del puesto) y 200
## galletas contra 20 quesos, el puesto se llenaba de galletas y nunca traía queso.
func test_la_comida_variada_aunque_sobre_mucho_de_una() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO, {}, 0)
	for i in st.piles.size():
		if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 0
	st.deposit("galleta", 200)
	st.deposit("queso", 20)
	assert_eq(Market.food_to_bring(stall, st), "galleta", "vacío: la que más sobra")
	s.store_food(int(stall.id), "galleta", 6)
	assert_eq(Market.food_to_bring(stall, st), "queso", "con galletas en el puesto, el queso, aunque sobren muchas más galletas")
	s.store_food(int(stall.id), "queso", 6)
	assert_eq(Market.food_to_bring(stall, st), "galleta", "empatados: la que más sobra")
	st.piles[st.pile_of("queso", Vector3.ZERO)].n = 8   # dos arriba del mínimo: no vale el viaje
	s.store_food(int(stall.id), "galleta", 6)
	assert_eq(Market.food_to_bring(stall, st), "galleta", "lo que sobra por debajo de un viaje (FOOD_TRIP_MIN) no se trae")

## El pulido del mercado: la pila más cerca a secas mandaba a buscar una sola ración con otra llena al lado.
func test_la_pila_que_da_mas_por_lo_que_se_camina() -> void:
	var st := Stocks.new()
	st.setup([])
	var near := st.add_pile("queso", Transform3D(), Vector3(10, 0, 0))
	var close := st.add_pile("queso", Transform3D(), Vector3(14, 0, 0))
	var far := st.add_pile("queso", Transform3D(), Vector3(200, 0, 0))
	st.deposit_at(near, "queso", 7)    # da una
	st.deposit_at(close, "queso", 30)  # da las seis
	st.deposit_at(far, "queso", 90)
	assert_eq(Market.source_pile(st, "queso", Vector3.ZERO, Market.PILE_FLOOR_FOOD, {}, 6), close, "cuatro metros más por seis, no una")
	st.piles[close].n = 0
	assert_eq(Market.source_pile(st, "queso", Vector3.ZERO, Market.PILE_FLOOR_FOOD, {}, 6), near, "una cerca antes que seis a 200 m")
	st.piles[near].n = 6
	assert_eq(Market.source_pile(st, "queso", Vector3.ZERO, Market.PILE_FLOOR_FOOD, {}, 6), far, "la del mínimo no da")

## El pulido del mercado: hasta el reparto (parte b) lo del puesto no lo comía nadie; con las pilas vacías
## la gente pasaba hambre al lado del puesto lleno.
func test_con_las_pilas_vacias_se_come_del_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO, {}, 0)
	for i in st.piles.size():
		if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 0
	s.store_food(int(stall.id), "queso", 5)
	var p := _merchant(-1)
	p.needs = {"saciedad": 5.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var ctx := {"hour": 12.0, "camp": Vector3.ZERO, "from": Vector3.ZERO, "stocks": st, "sites": s, "day": 1, "water": WATER}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "comer", "con hambre y comida en el puesto, come")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "despensa", "comer"])
	assert_eq(int(d.plan[1].casa), int(stall.id), "del puesto")
	assert_eq(d.reserve_pantry, [int(stall.id), "queso"], "la ración queda apartada")
	assert_lt(Vector2(d.plan[0].x, d.plan[0].z).distance_to(Vector2(stall.pos.x, stall.pos.z + Market.FRONT[0].z)), 0.05, "adelante del mostrador")
	# Con comida en las pilas, no: lo del puesto sigue siendo para repartir
	st.deposit("galleta", 3)
	var e := Decider.choose(p, ctx)
	assert_eq(e.why[0][0], "comer")
	assert_eq(e.plan[1].k, "tomar", "de la pila")

func test_al_puesto_que_no_se_llega_no_le_lleva_nada() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	s.mark_unreachable(int(stall.id), 100.0)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": stall.pos, "stocks": st, "sites": s, "day": 1, "job": stall, "water": WATER, "now": 10.0}
	var d := Decider.choose(_merchant(int(stall.id)), ctx)
	assert_eq(d.why[0][0], "puesto", "espera: no va y viene con el canasto")
	assert_eq(d.plan.map(func(x): return x.k), ["esperar"], "espera donde está: no va al mostrador al que no se llega (el revisor)")
	assert_string_contains(String(d.plan[0].que), "no llegan al puesto")
	ctx["now"] = 200.0
	assert_eq(Decider.choose(_merchant(int(stall.id)), ctx).why[0][0], "oficio", "pasado el rato, vuelve a probar")

## En el bucle: el mostrador encerrado queda de lado (antes iba y volvía a la pila con el canasto para
## siempre: el camino fallaba, el canasto volvía a la pila y decidía lo mismo).
func test_en_el_bucle_el_mostrador_encerrado_queda_de_lado() -> void:
	var s := Sites.new()
	var stall := _stall(s, Vector3(12, 0, 4))
	var st := _stocks(Vector3.ZERO)
	var counter := Market.counter_spot(stall)
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:   # al mostrador no se llega: el camino termina a 6 m
		if Vector2(b.x, b.z).distance_to(Vector2(counter.x, counter.z)) < 0.5: return PackedVector3Array([a, Vector3(b.x - 6.0, a.y, b.z)])
		return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	var m := pp.add(Person.new())
	m.born = Person.born_for(30.0, Clock.day)
	m.position = Vector3(6, 0, 0)
	m.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	s.get_site(int(stall.id)).auto = false
	s.get_site(int(stall.id)).cupo = 1
	Clock.hour = 8.0
	var before := st.total()
	for f in 6000:
		sim.step(1.0 / 30.0)
		if s.blocked(int(stall.id), sim.now_hours()): break
	assert_true(s.blocked(int(stall.id), sim.now_hours()), "el puesto queda de lado")
	assert_eq(st.total() + (m.carry_n if PeopleBalance.FOODS.has(m.carry) else 0), before, "el canasto volvió a la pila")
	for f in 600: sim.step(1.0 / 30.0)
	assert_false(PeopleBalance.FOODS.has(m.carry), "y no vuelve a cargarlo")
	assert_eq(Market.have(s.get_site(int(stall.id))).comida, 0)

## Cómo se lleva lo del mercader (panel 3 de la referencia): el canasto en la mano con lo que trae (antes
## salía el saco al hombro, el de la comida que va al granero), el atado grande a la espalda y el balde.
func test_el_mercader_lleva_el_canasto_el_atado_y_el_balde() -> void:
	assert_eq(PeopleView.stall_carry("queso", PeopleBalance.MARKET_FOOD_CARRY), "canasto:queso")
	assert_eq(PeopleView.shoulder_kind("canasto:queso", PeopleBalance.MARKET_FOOD_CARRY), "", "en la mano, no el saco al hombro")
	assert_eq(PeopleView.carried_as("canasto:queso", PeopleBalance.MARKET_FOOD_CARRY), "canasto:queso")
	assert_eq(PeopleView.shoulder_kind("queso", PeopleBalance.MARKET_FOOD_CARRY), "saco", "el peón que lleva seis al granero, con el saco (como antes)")
	assert_eq(PeopleView.stall_carry("queso", 1), "queso", "la ración que va a comer, en la mano como cualquiera")
	assert_eq(PeopleView.shoulder_kind(PeopleView.stall_carry("leña", 4), 4), "atado_espalda", "el atado grande a la espalda")
	assert_eq(PeopleView.carried_as(PeopleView.stall_carry("agua", 4), 4), "balde")

func test_el_mercader_acomoda_la_mercaderia_cada_tanto() -> void:
	var st := Plan.wait(30.0, "atiende el puesto: el puesto está lleno", Vector3.ZERO)
	assert_eq(PeopleView.anim_for(false, st, 1.0), PeopleView.ANIM_IDLE, "llega y atiende")
	assert_eq(PeopleView.anim_for(false, st, PeopleView.STALL_TIDY_EVERY - 1.0), PeopleView.ANIM_TAKE, "se agacha a acomodar")
	assert_eq(PeopleView.anim_for(false, Plan.wait(30.0, "espera en su puesto", Vector3.ZERO), PeopleView.STALL_TIDY_EVERY - 1.0), PeopleView.ANIM_IDLE, "los demás que esperan, no")

func _merchant(job: int) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	p.job = job
	return p

func test_el_mercader_llena_su_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	s.store_firewood(int(stall.id), 12)
	s.store_water(int(stall.id), 12)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": stall.pos, "stocks": st, "sites": s, "day": 1, "job": stall, "water": WATER}
	var d := Decider.choose(_merchant(int(stall.id)), ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "guardar"])
	assert_eq(int(d.plan[1].n), PeopleBalance.MARKET_FOOD_CARRY, "un canasto de seis")
	assert_eq(d.reserve_n, PeopleBalance.MARKET_FOOD_CARRY)
	assert_eq(d.reserve_food[0], int(stall.id), "lo que viene en camino al puesto cuenta")
	assert_eq(Vector2(d.plan[2].x, d.plan[2].z).distance_to(Vector2(Market.counter_spot(stall).x, Market.counter_spot(stall).z)) < 0.05, true, "detrás del mostrador")
	# Lleno: atiende
	s.store_food(int(stall.id), "queso", 24)
	var e := Decider.choose(_merchant(int(stall.id)), ctx)
	assert_eq(e.why[0][0], "puesto")
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "esperar"])
	assert_string_contains(String(e.plan[1].que), "atiende el puesto")

func test_se_guarda() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	s.store_food(int(stall.id), "queso", 20)
	s.store_firewood(int(stall.id), 10)
	s.store_water(int(stall.id), 9)
	var q := Sites.new()
	q.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	var back := q.get_site(int(stall.id))
	assert_eq(Market.have(back), {"comida": 20, "leña": 10, "agua": 9}, "lo que guarda el puesto, con sus topes y no con los de la casa")

func test_en_el_bucle_lo_llena_sin_perder_nada() -> void:
	var s := Sites.new()
	var stall := _stall(s, Vector3(12, 0, 4))
	var st := _stocks(Vector3.ZERO)
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.water = WATER.duplicate()
	add_child_autofree(sim)
	var m := pp.add(Person.new())
	m.born = Person.born_for(30.0, Clock.day)
	m.position = stall.pos
	m.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	s.get_site(int(stall.id)).auto = false
	s.get_site(int(stall.id)).cupo = 1
	Clock.hour = 8.0
	var food_before := st.total() + s.stored_food()
	for f in 30000:
		sim.step(1.0 / 30.0)
		var h := Market.have(s.get_site(int(stall.id)))
		if int(h.comida) >= 12 and int(h["leña"]) >= 4 and int(h.agua) >= 4: break
	var h := Market.have(s.get_site(int(stall.id)))
	assert_eq(m.job, int(stall.id), "es el mercader")
	assert_true(int(h.comida) >= 12 and int(h["leña"]) >= 4 and int(h.agua) >= 4, "lo fue llenando: %s" % str(h))
	var carried := m.carry_n if PeopleBalance.FOODS.has(m.carry) else 0
	assert_eq(st.total() + s.stored_food() + carried + st.eaten_total(), food_before, "ni se pierde ni se crea comida (lo comido aparte)")

# ── Lo que encontró el revisor ───────────────────────────────────────────────

func test_no_lleva_lo_que_se_pudre_ni_lo_del_granero_y_deja_en_las_pilas() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO, {}, 0)
	for i in st.piles.size():
		if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 0   # sin lo del naufragio
	st.deposit("bayas", 40)
	assert_eq(Market.food_to_bring(stall, st), "", "las bayas se pudren: no van al puesto")
	st.deposit("queso", 6)
	assert_eq(Market.food_to_bring(stall, st), "", "seis quesos: quedan en la pila para los que van solos")
	assert_eq(Market.wait_why(stall, s, st, []), "no hay comida ni leña ni agua para traer")
	st.deposit("queso", 4)
	assert_eq(Market.food_to_bring(stall, st), "queso")
	assert_eq(int(Market.fill_job(stall, s, st, WATER).n), 4, "solo lo que sobra arriba de seis")
	# La pila de un granero, no
	var g := s.place("granero", Vector3(-20, 0, 0))
	s.get_site(g).estado = "lista"
	var gp := st.add_pile("galleta", Transform3D(), Vector3(-18, 0, 0), g)
	st.deposit_at(gp, "galleta", 30)
	assert_ne(Market.source_pile(st, "galleta", stall.pos, Market.PILE_FLOOR_FOOD, Granary.ids_of(s)), gp, "lo del granero es del barrio")
	assert_eq(Market.food_to_bring(stall, st, Granary.ids_of(s)), "queso")

func test_si_lo_que_falta_queda_lejos_trae_otra_cosa() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	s.store_food(int(stall.id), "nabo", 24)   # le faltan la leña y el agua; el agua, del lago lejos
	var near_only := func(src: Vector3) -> bool: return src.distance_to(stall.pos) < 45.0   # las pilas de la prueba van en fila, una cada 2 m: con los bienes de los talleres (5.23) la de leña quedó más lejos; el lago, a 200 m, sigue lejos
	var job := Market.fill_job(stall, s, st, [{"uso": Vector3(200, 0, 0), "mira": Vector3(201, 0, 0), "nombre": "del lago"}], near_only)
	assert_eq(job.que, "leña", "el agua queda lejos para la hora: la leña")
	var none := func(_src: Vector3) -> bool: return false
	assert_true(Market.fill_job(stall, s, st, WATER, none).is_empty())
	assert_eq(Market.wait_why(stall, s, st, WATER, none), "ya es tarde para ir a buscar")

func test_la_meta_cuenta_lo_del_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	var before := s.product_total("queso", st)
	s.store_food(int(stall.id), "queso", 5)
	assert_eq(s.product_total("queso", st), before + 5.0, "lo que pasa al puesto sigue contando para la meta del que lo produce")

func test_las_reservas_de_la_lena_y_el_agua() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO)
	s.store_food(int(stall.id), "nabo", 24)
	s.store_water(int(stall.id), 12)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": stall.pos, "stocks": st, "sites": s, "day": 1, "job": stall, "water": WATER}
	var d := Decider.choose(_merchant(int(stall.id)), ctx)
	assert_eq(d.reserve_firewood, [int(stall.id), PeopleBalance.MARKET_FIREWOOD_CARRY], "la leña que viene en camino al puesto cuenta")
	s.store_firewood(int(stall.id), 12)
	s.get_site(int(stall.id)).agua = 0
	var e := Decider.choose(_merchant(int(stall.id)), ctx)
	assert_eq(e.reserve_water, [int(stall.id), PeopleBalance.WATER_CARRY])
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "llenar", "ir", "guardar"])

func test_los_topes_al_cargar() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var hut := s.place("choza", Vector3(0, 0, 0))
	s.get_site(hut).estado = "lista"
	var data := s.save_state()
	for sd in data.obras:
		sd["lena"] = 50.0
		sd["agua"] = 50
		sd["despensa"] = {"queso": 50}
	var q := Sites.new()
	q.load_state(JSON.parse_string(JSON.stringify(data)))
	assert_eq(Market.have(q.get_site(int(stall.id))), {"comida": PeopleBalance.MARKET_FOOD, "leña": PeopleBalance.MARKET_FIREWOOD, "agua": PeopleBalance.MARKET_WATER}, "el puesto, con sus topes")
	var h := q.get_site(hut)
	assert_eq([Sites.pantry_total(h), Sites.firewood_of(h), Sites.water_of(h)], [PeopleBalance.HOME_FOOD, PeopleBalance.HOME_FIREWOOD, PeopleBalance.HOME_WATER], "la casa, con los suyos")

func test_interrumpido_con_el_canasto_vuelve_todo() -> void:
	var s := Sites.new()
	var stall := _stall(s, Vector3(12, 0, 4))
	var st := _stocks(Vector3.ZERO)
	s.store_firewood(int(stall.id), 12)
	s.store_water(int(stall.id), 12)
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	var m := pp.add(Person.new())
	m.born = Person.born_for(30.0, Clock.day)
	m.position = stall.pos
	m.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	s.get_site(int(stall.id)).auto = false
	s.get_site(int(stall.id)).cupo = 1
	Clock.hour = 8.0
	var before := st.total()
	for f in 20000:
		sim.step(1.0 / 30.0)
		if PeopleBalance.FOODS.has(m.carry) and m.carry_n > 0: break
	assert_eq(m.carry_n, PeopleBalance.MARKET_FOOD_CARRY, "con el canasto")
	assert_eq(s.food_coming(int(stall.id)), PeopleBalance.MARKET_FOOD_CARRY)
	sim.interrupt(m)
	assert_eq(m.carry, "")
	assert_eq(st.total(), before, "las raciones volvieron a la pila")
	assert_eq(s.food_coming(int(stall.id)), 0, "y ya no vienen en camino")

# ── Lo que encontró el revisor del pulido ────────────────────────────────────

func test_no_se_come_de_un_puesto_al_que_no_se_llega() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := _stocks(Vector3.ZERO, {}, 0)
	for i in st.piles.size():
		if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 0
	s.store_food(int(stall.id), "queso", 5)
	s.mark_unreachable(int(stall.id), 100.0)
	var p := _merchant(-1)
	p.needs = {"saciedad": 5.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var ctx := {"hour": 12.0, "camp": Vector3.ZERO, "from": Vector3.ZERO, "stocks": st, "sites": s, "day": 1, "water": WATER, "now": 10.0}
	assert_ne(Decider.choose(p, ctx).why[0][0], "comer", "del puesto encerrado no (se lo vaciaba desde la otra orilla)")
	ctx["now"] = 200.0
	assert_eq(Decider.choose(p, ctx).why[0][0], "comer", "pasado el rato, vuelve a probar")

func test_si_la_comida_que_falta_queda_lejos_trae_otra() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := Stocks.new()
	st.setup([])
	var far := st.add_pile("pescado", Transform3D(), stall.pos + Vector3(150, 0, 0))
	var near := st.add_pile("queso", Transform3D(), stall.pos + Vector3(5, 0, 0))
	st.deposit_at(far, "pescado", 30)
	st.deposit_at(near, "queso", 30)
	s.store_food(int(stall.id), "queso", 10)
	s.store_firewood(int(stall.id), 12)
	s.store_water(int(stall.id), 12)
	var no_far := func(src: Vector3) -> bool: return src.distance_to(stall.pos) < 50.0
	assert_eq(Market.food_choices(stall, st), ["queso"], "el pescado a 150 m, con el queso a 5, ni se mira (como la despensa de la casa)")
	var st2 := Stocks.new()
	st2.setup([])
	var a := st2.add_pile("pescado", Transform3D(), stall.pos + Vector3(20, 0, 0))
	var b := st2.add_pile("queso", Transform3D(), stall.pos + Vector3(5, 0, 0))
	st2.deposit_at(a, "pescado", 30)
	st2.deposit_at(b, "queso", 30)
	var near_only := func(src: Vector3) -> bool: return src.distance_to(stall.pos) < 10.0
	assert_eq(Market.food_to_bring(stall, st2), "pescado", "el que no tiene el puesto")
	var job := Market.fill_job(stall, s, st2, WATER, near_only)
	assert_eq([job.que, job.tipo], ["comida", "queso"], "a la tarde, el pescado queda lejos para la hora: trae queso (antes no traía nada)")

func test_el_viaje_de_una_racion_no_sale() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var st := Stocks.new()
	st.setup([])
	for k in 3:   # tres pilas de queso, cada una con UNA arriba del mínimo: suman tres pero ningún viaje da tres
		var i := st.add_pile("queso", Transform3D(), stall.pos + Vector3(4 + k * 2, 0, 0))
		st.deposit_at(i, "queso", Market.PILE_FLOOR_FOOD + 1)
	assert_eq(Market.food_to_bring(stall, st), "", "no sale a buscar una sola ración")
	assert_eq(Market.wait_why(stall, s, st, []), "no hay comida ni leña ni agua para traer")

## En el bucle: con las pilas vacías y hambre, va al puesto, saca una ración y la come; nada se pierde.
func test_en_el_bucle_se_come_del_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s, Vector3(12, 0, 4))
	var st := _stocks(Vector3.ZERO, {}, 0)
	for i in st.piles.size():
		if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 0
	s.store_food(int(stall.id), "queso", 5)
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.water = WATER.duplicate()
	add_child_autofree(sim)
	var h := pp.add(Person.new())
	h.born = Person.born_for(30.0, Clock.day)
	h.position = Vector3(2, 0, 0)
	h.needs = {"saciedad": 8.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	Clock.hour = 11.0
	var before := s.stored_food() + st.total() + st.eaten_total()
	for f in 9000:
		sim.step(1.0 / 30.0)
		if st.eaten_total() > 0: break
	assert_eq(st.eaten_total(), 1, "comió")
	assert_eq(Sites.pantry_total(s.get_site(int(stall.id))), 4, "del puesto")
	assert_eq(s.stored_food() + st.total() + st.eaten_total() + (h.carry_n if PeopleBalance.FOODS.has(h.carry) else 0), before, "nada se pierde ni se crea")

func test_el_pescado_fresco_del_mercader_va_en_su_canasta() -> void:
	assert_eq(PeopleView.carried_as(PeopleView.stall_carry("pescado_fresco", 4), 4), "canasta_pescado", "no el canasto con granos")
	assert_eq(PeopleView.stall_carry("bayas", 4), "canasto:bayas")
