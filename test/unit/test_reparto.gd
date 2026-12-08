extends GutTest
## El reparto del mercado (paso 10·4b, como Farthest Frontier; docs/ALDEANOS.md 5.18): el puesto
## abastece las casas de su radio; el mercader les lleva desde el puesto lo que les falta, y esas casas
## no mandan a buscar mientras al puesto le quede. (En el juego, en la sonda: sonda_reparto.gd.)

const WATER := [{"uso": Vector3(-10, 0, 0), "mira": Vector3(-11, 0, 0), "nombre": "del lago"}]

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

func _hut(s: Sites, at: Vector3, food := 10, wood := 6.0, water := 4) -> Dictionary:
	var id := s.place("choza", at)
	var h := s.get_site(id)
	h.estado = "lista"
	s.store_food(id, "nabo", food)
	s.store_firewood(id, int(wood))
	s.store_water(id, water)
	return h

func _person(job := -1, home := -1) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	p.job = job
	p.home = home
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func test_que_casas_abastece_cada_puesto() -> void:
	var s := Sites.new()
	var a := _stall(s, Vector3(0, 0, 0))
	var b := _stall(s, Vector3(50, 0, 0))
	var near_a := _hut(s, Vector3(10, 0, 0))
	var near_b := _hut(s, Vector3(42, 0, 0))
	var far := _hut(s, Vector3(0, 0, 90))
	assert_eq(int(Market.stall_of_home(s, near_a).id), int(a.id), "el más cerca")
	assert_eq(int(Market.stall_of_home(s, near_b).id), int(b.id))
	assert_true(Market.stall_of_home(s, far).is_empty(), "fuera del radio de los dos: ninguno")
	assert_eq(Market.homes_of(a, s).map(func(h): return int(h.id)), [int(near_a.id)])
	s.mark_unreachable(int(a.id), 100.0)
	assert_true(Market.stall_of_home(s, near_a, 10.0).is_empty(), "al que no se llega no abastece (y el otro queda a más de 30 m)")
	var obra := s.place("puesto", Vector3(5, 0, 5))
	assert_false(Market.is_stall(s.get_site(obra)), "un puesto en obra no abastece")

func test_lo_cubre_solo_si_al_puesto_le_queda() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var h := _hut(s, Vector3(10, 0, 0))
	assert_false(Market.covers(s, h, "comida"), "puesto vacío: no cubre")
	s.store_food(int(stall.id), "queso", 3)
	s.store_firewood(int(stall.id), 2)
	assert_true(Market.covers(s, h, "comida"))
	assert_true(Market.covers(s, h, "leña"))
	assert_false(Market.covers(s, h, "agua"), "sin agua en el puesto, la casa va como siempre")
	s.staffed = {}
	assert_false(Market.covers(s, h, "comida"), "sin mercader que pueda trabajar, no cubre a nadie")
	s.staffed = {int(stall.id): 1}
	assert_true(Market.covers(s, h, "comida"))

func test_que_lleva_y_a_quien() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	s.store_food(int(stall.id), "queso", 10)
	s.store_food(int(stall.id), "nabo", 10)
	s.store_firewood(int(stall.id), 10)
	s.store_water(int(stall.id), 10)
	var full := _hut(s, Vector3(10, 0, 0))
	assert_true(Market.delivery_job(stall, s).is_empty(), "las casas tienen de todo: nada")
	var hungry := _hut(s, Vector3(0, 0, 10), 2)
	var job := Market.delivery_job(stall, s)
	assert_eq([int(job.casa), String(job.que)], [int(hungry.id), "comida"])
	assert_eq(String(job.tipo), "queso", "lo que menos tiene la casa (tiene nabo): come variado")
	assert_eq(int(job.n), PeopleBalance.MARKET_FOOD_CARRY, "un canasto")
	var cold := _hut(s, Vector3(10, 0, -10), 10, 0.0)
	job = Market.delivery_job(stall, s, -1.0, PeopleBalance.HOME_COLD_C - 4.0)
	assert_eq([int(job.casa), String(job.que)], [int(cold.id), "leña"], "con frío, la casa sin leña va primero")
	job = Market.delivery_job(stall, s, -1.0, 20.0)
	assert_eq([int(job.casa), String(job.que)], [int(hungry.id), "comida"], "templado, la casa con hambre va primero (sin leña no urge: el revisor)")
	s.expect_firewood(int(cold.id), 4, 99)
	assert_eq(int(Market.delivery_job(stall, s, -1.0, 0.0).casa), int(hungry.id), "lo que ya viene en camino cuenta")
	s.occupied = {int(full.id): true, int(cold.id): true}
	assert_ne(int(Market.delivery_job(stall, s).get("casa", -1)), int(hungry.id), "a una casa sin nadie no se le lleva")

func test_sacar_del_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var id := int(stall.id)
	s.store_food(id, "queso", 4)
	s.store_firewood(id, 3)
	s.store_water(id, 5)
	assert_eq(s.withdraw(id, "queso", 6), 4, "lo que hay")
	assert_eq(Sites.pantry_total(s.get_site(id)), 0)
	assert_eq(s.withdraw(id, "leña", 2), 2)
	assert_eq(s.withdraw(id, "agua", 9), 5)
	assert_eq(s.withdraw(id, "queso", 1), 0, "vacío: nada")
	s.store_food(id, "nabo", 2)
	assert_true(s.reserve_pantry(id, "nabo", 7))
	assert_eq(s.withdraw(id, "nabo", 5), 1, "la ración que otro reservó para comer no se toca")
	var st := Plan.take_home(id, "leña", Vector3.ZERO, "ata la leña", 4)
	assert_eq(int(Plan.sanitize(JSON.parse_string(JSON.stringify([st])))[0].get("n", 0)), 4, "se guarda a mitad de camino")
	var one := Plan.take_home(id, "queso", Vector3.ZERO, "carga queso", 1, true)
	assert_true(one.has("n"), "la carga del mercader lleva n aunque sea una: si no, tomaba la ración que otro reservó")
	assert_true(Plan.sanitize(JSON.parse_string(JSON.stringify([one])))[0].has("n"), "y la conserva al cargar la partida")
	assert_false(Plan.take_home(id, "queso", Vector3.ZERO, "agarra queso").has("n"), "el que come, sin n (como siempre)")

func test_el_mercader_reparte_y_los_vecinos_no_van() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	s.store_food(int(stall.id), "queso", 12)
	s.store_firewood(int(stall.id), 8)
	var st := _stocks(Vector3.ZERO)
	var hungry := _hut(s, Vector3(28, 0, 6), 1)
	var merchant := _person(int(stall.id))
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": Market.counter_spot(stall), "stocks": st, "sites": s, "day": 1, "job": stall, "water": WATER, "now": 10.0}
	var d := Decider.choose(merchant, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "despensa", "ir", "guardar"], "carga en el puesto, va a la casa, la guarda")
	assert_eq([int(d.plan[1].casa), int(d.plan[1].n)], [int(stall.id), PeopleBalance.MARKET_FOOD_CARRY])
	assert_eq(int(d.plan[3].casa), int(hungry.id))
	assert_eq(d.reserve_food, [int(hungry.id), PeopleBalance.MARKET_FOOD_CARRY, "queso"], "la casa ya la cuenta en camino")
	# Un vecino de esa casa: con la despensa baja, no sale a buscar (se la lleva el mercader)
	var pp := People.new()
	var neighbor := pp.add(_person(-1, int(hungry.id)))
	neighbor.position = Sites.door_of(hungry)
	var hctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": neighbor.position, "stocks": st, "sites": s, "day": 1, "water": WATER, "now": 10.0, "home": hungry, "air": 15.0}
	assert_false(Decider.choose(neighbor, hctx).why.any(func(w): return w[0] == "despensa"), "cubierta por el puesto: no va")
	# Con la casa vacía y nada en camino, va igual: nadie espera al mercader sin nada
	s.withdraw(int(hungry.id), "nabo", 5)
	assert_true(Decider.choose(neighbor, hctx).why.any(func(w): return w[0] == "despensa"), "vacía: va")
	# Al puesto se le acabó la comida: va como siempre
	s.store_food(int(hungry.id), "nabo", 2)
	s.withdraw(int(stall.id), "queso", 99)
	assert_true(Decider.choose(neighbor, hctx).why.any(func(w): return w[0] == "despensa"), "sin comida en el puesto, va")
	# Fuera del radio, como siempre
	var far := _hut(s, Vector3(0, 0, 55), 2)   # fuera del radio del puesto y a menos de HOME_STOCK_M de las pilas (7-dic)
	var other := pp.add(_person(-1, int(far.id)))
	other.position = Sites.door_of(far)
	var fctx := hctx.duplicate()
	fctx["home"] = far
	fctx["from"] = other.position
	s.store_food(int(stall.id), "queso", 12)
	assert_true(Decider.choose(other, fctx).why.any(func(w): return w[0] == "despensa"), "fuera del radio, va solo")

func test_la_red_de_seguridad_contra_el_frio() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	s.store_firewood(int(stall.id), 10)
	var st := _stocks(Vector3.ZERO)
	var h := _hut(s, Vector3(28, 0, 6), 10, 3.0)
	var pp := People.new()
	var p := pp.add(_person(-1, int(h.id)))
	p.position = Sites.door_of(h)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": 1, "water": WATER, "now": 10.0, "home": h, "air": PeopleBalance.HOME_COLD_C - 5.0}
	assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "abastecer"), "con 3 atados, la leña se la lleva el mercader")
	s.get_site(int(h.id))["lena"] = 0.5
	assert_true(Decider.choose(p, ctx).why.any(func(w): return w[0] == "abastecer"), "con frío y casi sin leña, va igual: nadie se congela esperando")
	ctx["air"] = 20.0
	assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "abastecer"), "sin frío, espera al mercader")

func test_lo_que_se_ve_y_se_avisa() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	_hut(s, Vector3(10, 0, 0))
	_hut(s, Vector3(0, 0, 12))
	_hut(s, Vector3(0, 0, 90))
	assert_eq(Market.homes_near(s, stall.pos).size(), 2, "el fantasma: las de su radio")
	assert_eq(Market.opened_text(2), "El mercado abastece 2 casas.")
	assert_eq(Market.opened_text(1), "El mercado abastece una casa.")
	assert_string_contains(Market.opened_text(0), "todavía no abastece a nadie")
	assert_string_contains(SiteCard.stall_text(Market.have(stall), Market.caps(stall), 2), "Abastece 2 casas")
	assert_false(SiteCard.stall_text(Market.have(stall), Market.caps(stall)).contains("Abastece"), "en obra no dice a cuántas")
	var empty := _stocks(Vector3.ZERO, {}, 0)
	assert_eq(Market.short_of(stall, s, empty), "leña", "vacío y sin leña en las pilas: avisa")
	assert_eq(Market.short_text("leña"), "Al puesto de mercado le falta leña: en las pilas no hay para llevarle.")
	var full := _stocks(Vector3.ZERO, {"nabo": 40}, 40)
	assert_eq(Market.short_of(stall, s, full), "", "con de dónde traer, no avisa")
	s.store_firewood(int(stall.id), 12)
	s.store_food(int(stall.id), "nabo", 24)
	assert_eq(Market.short_of(stall, s, empty), "", "lleno, no avisa")

func _sim(pp: People, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(Vector3.ZERO)
	return autofree(sim)

func test_despertar_al_mercader_sin_cortarlo_de_mas() -> void:
	Clock.hour = 10.0
	var s := Sites.new()
	var stall := _stall(s)
	s.store_food(int(stall.id), "queso", 12)
	_hut(s, Vector3(28, 0, 6), 1)
	var pp := People.new()
	var m := pp.add(_person(int(stall.id)))
	m.position = Market.counter_spot(stall)
	var sim := _sim(pp, s)
	m.plan = [Plan.wait(30.0, "atiende el puesto: está lleno", Market.look_point(stall))]
	s.mark_unreachable(int(stall.id), sim.now_hours() + 10.0)
	var before: int = sim.stats.interrupts
	sim.wake_merchants()
	sim.wake_merchants()
	assert_eq(sim.stats.interrupts, before, "al puesto que quedó de lado no se lo despierta (si no, se cortaba cada 2 s)")
	s._blocked.clear()
	sim.wake_merchants()
	assert_eq(sim.stats.interrupts, before + 1, "una casa baja: lo despierta")
	m.plan = [Plan.wait(30.0, "atiende el puesto: está lleno", Market.look_point(stall))]
	sim.wake_merchants()
	assert_eq(sim.stats.interrupts, before + 1, "con el mismo plan, no otra vez")
	m.plan = [Plan.go_to(Vector3(5, 0, 5), "va a la plaza")]
	sim._serial[m.id] = 99
	sim.wake_merchants()
	assert_eq(sim.stats.interrupts, before + 1, "el que va a la plaza no se corta: solo el que atiende")

func test_interrumpido_con_la_carga_vuelve_al_puesto() -> void:
	var s := Sites.new()
	var stall := _stall(s)
	var h := _hut(s, Vector3(28, 0, 6), 1)
	var pp := People.new()
	var m := pp.add(_person(int(stall.id)))
	var sim := _sim(pp, s)
	m.plan = [Plan.go_to(Market.counter_spot(stall), "va al puesto a cargar agua"), Plan.take_home(int(stall.id), "agua", Vector3.ZERO, "llena el balde", 4, true),
		Plan.go_to(Sites.door_of(h), "le lleva agua a una casa"), Plan.store_home(int(h.id), h.pos, "deja agua en la casa")]
	m.step = 2
	m.carry = "agua"
	m.carry_n = 4
	sim.interrupt(m)
	assert_eq(Sites.water_of(s.get_site(int(stall.id))), 4, "el agua vuelve al puesto (antes se tiraba)")
	assert_eq(m.carry, "")
	m.plan = [Plan.go_to(Vector3.ZERO, "va a buscar queso para el puesto"), Plan.take(0, Vector3.ZERO, "llena el canasto de queso", 6), Plan.go_to(Market.counter_spot(stall), "lleva queso al puesto")]
	m.step = 2
	m.carry = "queso"
	m.carry_n = 3
	sim.interrupt(m)
	assert_eq(Sites.pantry_total(s.get_site(int(stall.id))), 0, "lo que venía de una pila vuelve a la pila, no al puesto")

func test_el_aviso_solo_con_a_quien_repartir() -> void:
	var s := Sites.new()
	var stall := _stall(s, Vector3(200, 0, 200))
	var empty := _stocks(Vector3.ZERO, {}, 0)
	assert_eq(Market.short_of(stall, s, empty), "", "sin casas en su radio no avisa (recién terminado y vacío)")
	_hut(s, Vector3(210, 0, 200))
	assert_eq(Market.short_of(stall, s, empty), "leña", "con casas, sí")
	s.staffed = {}
	assert_eq(Market.short_of(stall, s, empty), "", "sin mercader, tampoco")

## La despensa y el agua de la casa se llenan solo de lo que queda cerca (la auditoría del 7-dic: desde una choza en
## la costa eran viajes de 8 a 15 horas y la saladera no trabajaba).
func test_la_casa_lejos_no_se_abastece_de_lejos() -> void:
	var s := Sites.new()
	var st := _stocks(Vector3.ZERO)
	var pp := People.new()
	var far := _hut(s, Vector3(0, 0, 150), 2)
	var other := pp.add(_person(-1, int(far.id)))
	other.position = Sites.door_of(far)
	var ctx := {"hour": 9.0, "camp": Vector3.ZERO, "from": other.position, "stocks": st, "sites": s, "day": 3, "air": 15.0, "home": far}
	assert_false(Decider.choose(other, ctx).why.any(func(w): return w[0] == "despensa"), "las pilas a 150 m: no va a llenar la despensa")
