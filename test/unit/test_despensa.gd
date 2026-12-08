extends GutTest
## El paso 10a: la despensa de la casa (docs/ALDEANOS.md 5.8).

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	return st

## Guardar: solo en una casa terminada, hasta HOME_FOOD; lo que no entra se devuelve.
func test_guardar_en_la_despensa() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	assert_eq(s.store_food(hut, "queso", 5), 5)
	assert_eq(s.store_food(hut, "galleta", 20), PeopleBalance.HOME_FOOD - 5, "hasta llenarla")
	assert_eq(Sites.pantry_total(s.get_site(hut)), PeopleBalance.HOME_FOOD)
	assert_eq(s.store_food(hut, "queso", 1), 0, "llena, no entra más")
	var shed := _built(s, "lenera", Vector3(-20, 0, 0))
	assert_eq(s.store_food(shed, "queso", 3), 0, "la leñera no es una casa")
	assert_eq(s.store_food(hut, "madera", 1), 0, "solo comida")
	assert_eq(s.stored_food(), PeopleBalance.HOME_FOOD)

## Comer de la despensa: la ración se reserva (dos no van por la última) y se saca de a una.
func test_sacar_de_la_despensa() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "queso", 1)
	assert_true(s.reserve_pantry(hut, "queso", 1))
	assert_eq(s.pantry_free(hut, "queso"), 0)
	assert_false(s.reserve_pantry(hut, "queso", 2), "la última ya la va a buscar otro")
	assert_true(s.pantry_free_all(hut).is_empty())
	assert_true(s.take_food(hut, "queso", 1))
	assert_eq(Sites.pantry_total(s.get_site(hut)), 0)
	assert_false(s.take_food(hut, "queso", 1), "ya no queda")
	s.store_food(hut, "manzanas", 2)
	assert_true(s.reserve_pantry(hut, "manzanas", 3))
	s.release(3)
	assert_eq(s.pantry_free(hut, "manzanas"), 2, "soltar la reserva la libera")

## Lo que viene en camino cuenta (no salen todos los de la casa a la vez) y se suelta al llegar.
func test_lo_que_viene_en_camino() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.expect_food(hut, PeopleBalance.FOOD_CARRY, 7)
	assert_eq(s.food_coming(hut), PeopleBalance.FOOD_CARRY)
	s.release(7)
	assert_eq(s.food_coming(hut), 0)

## Bajo techo se pudre a la mitad, y lo pudrido se cuenta; lo reservado no se pudre.
func test_se_pudre_bajo_techo() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "pescado_fresco", 12)
	var lost := {"n": 0}
	for h in 48: s.rot_pantries(1.0, 15.0, func(_k, n): lost.n += n)
	var left := Sites.pantry_total(s.get_site(hut))
	assert_eq(left + int(lost.n), 12, "lo que queda + lo podrido = lo que había")
	assert_between(left, 7, 10, "a la mitad que al aire: en dos días se pierde un cuarto, no la mitad (%d)" % left)
	var s2 := Sites.new()
	var hut2 := _built(s2, "choza", Vector3(20, 0, 0))
	s2.store_food(hut2, "pescado_fresco", 1)
	assert_true(s2.reserve_pantry(hut2, "pescado_fresco", 1))
	for h in 240: s2.rot_pantries(1.0, 30.0, func(_k, _n): pass)
	assert_eq(Sites.pantry_total(s2.get_site(hut2)), 1, "la que va a comer no se pudre")

## Se guarda.
func test_se_guarda() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "queso", 3)
	s.store_food(hut, "bayas", 2)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.pantry_of(back.sites[0]), {"queso": 3, "bayas": 2})
	var plan := Plan.sanitize(JSON.parse_string(JSON.stringify([Plan.take_home(hut, "queso", Vector3.ZERO, "agarra queso")])))
	assert_eq(plan[0].k, "despensa")
	assert_eq(plan[0].tipo, "queso")

## Las cuentas puras: cuándo llenarla, qué traer y dónde comer.
func test_las_cuentas() -> void:
	assert_eq(Decider.pantry_score(PeopleBalance.HOME_FOOD_LOW + 1), 0.0, "con bastante, no")
	assert_true(Decider.pantry_score(0) > Decider.JOB_SCORE, "vacía le gana a su puesto")
	assert_true(Decider.pantry_score(4) < Decider.JOB_SCORE)
	assert_eq(Decider.pantry_pick({"queso": 3}, {"queso": 10, "galleta": 2}), "galleta", "lo que menos tiene la casa")
	assert_eq(Decider.pantry_pick({}, {"queso": 10, "galleta": 2}), "queso", "si empatan, lo que más sobra")
	assert_eq(Decider.pantry_pick({}, {"madera": 10}), "", "solo comida")
	assert_true(Decider.eat_at_home(Vector3.ZERO, Vector3(20, 0, 0), Vector3(10, 0, 0)), "un poco más lejos, en casa igual")
	assert_false(Decider.eat_at_home(Vector3.ZERO, Vector3(80, 0, 0), Vector3(10, 0, 0)), "mucho más lejos, de la pila")
	assert_eq(SiteCard.pantry_words({}), "Vacía: que traigan de las pilas.")
	assert_eq(SiteCard.pantry_words({}, 40.0), "Vacía: que traigan de las pilas.", "con comida a 40 m, la traen")
	assert_eq(SiteCard.pantry_words({}, 128.0), "Vacía: la comida más cerca queda a 128 m y de más de 70 m no la traen. Poné un granero o un puesto de mercado cerca.", "lejos: nadie la trae (7-dic)")
	assert_eq(SiteCard.pantry_words({}, INF), "Vacía: no hay comida libre en las pilas.")
	assert_eq(SiteCard.pantry_words({"queso": 2}, 500.0), "2 quesos.", "con algo guardado, lo de siempre")
	assert_eq(SiteCard.pantry_words({"galleta": 3, "queso": 2, "pescado_fresco": 1}), "3 galletas de barco, 2 quesos y un pescado.")

## En el Decider: con la despensa vacía, uno de la casa va a llenarla; con hambre y comida en casa,
## come en casa aunque la pila esté un poco más cerca.
func test_en_el_decider() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp)
	for i in st.piles.size(): if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = 10
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(25, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(15, 0, 0))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": camp, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza"}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "despensa")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "guardar"])
	assert_eq(int(d.plan[1].n), PeopleBalance.FOOD_CARRY)
	assert_eq(d.reserve_food[0], hut)
	assert_eq(int(d.reserve_food[1]), PeopleBalance.FOOD_CARRY)
	# Lo que ya viene en camino cuenta para qué traer: el otro trae otra cosa
	s.expect_food(hut, PeopleBalance.FOOD_CARRY, 99, String(d.reserve_food[2]))
	assert_ne(Decider.pantry_pick(s.pantry_with_coming(hut), st.free_by_kind()), String(d.reserve_food[2]))
	s.release(99)
	# Con hambre y solo galleta en casa (aunque lo que menos comió sea otra cosa): come en casa
	s.store_food(hut, "galleta", 8)
	p.needs["saciedad"] = 30.0
	p.meals.assign(["galleta", "galleta", "pescado"])
	var e := Decider.choose(p, ctx)
	assert_eq(e.why[0][0], "comer")
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "despensa", "comer"])
	assert_eq(e.reserve_pantry, [hut, "galleta"], "primero dónde, después qué")
	# Lejos de casa (y la pila cerca), de la pila
	var far := Decider.choose(p, {"hour": 10.0, "camp": camp, "from": Vector3(2, 0, 0), "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(s.place("choza", Vector3(200, 0, 0))) , "air": 15.0})
	assert_eq(far.why[0][0], "comer")

## Lo que revisó el revisor: la despensa no manda a buscar a una pila lejísimos, el aviso de los
## de las carpas, y lo que se venía pudriendo en casa se guarda.
func test_lo_del_revisor() -> void:
	# El pescado fresco solo está en la choza del pescador, a 200 m: no se trae aunque falte
	var near := {"galleta": 12.0, "queso": 14.0, "pescado_fresco": 200.0}
	assert_eq(Decider.pantry_pick({"galleta": 3, "queso": 3}, {"galleta": 20, "queso": 20, "pescado_fresco": 8}, near), "galleta",
		"de lo cerca, lo que menos tiene (empatan: lo que más sobra)")
	assert_ne(Decider.pantry_pick({"galleta": 3, "queso": 3}, {"galleta": 20, "queso": 20, "pescado_fresco": 8}, near), "pescado_fresco")
	# El aviso: con las pilas por acabarse y comida guardada en las casas, los de las carpas
	assert_eq(Stocks.camp_warning(0.8, 4, 30), "Las pilas se están acabando: los 4 que duermen al raso no comen de las despensas de las casas.")
	assert_eq(Stocks.camp_warning(3.0, 4, 30), "", "con las pilas bien, nada")
	assert_eq(Stocks.camp_warning(0.8, 0, 30), "", "sin nadie en carpas, nada")
	# El acumulador de lo podrido se guarda
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "pescado_fresco", 6)
	s.rot_pantries(0.3, 15.0, func(_k, _n): pass)
	var acc: float = float(s.get_site(hut).get("podre", {}).get("pescado_fresco", 0.0))
	assert_true(acc > 0.0)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_almost_eq(float(back.sites[0].get("podre", {}).get("pescado_fresco", 0.0)), acc, 0.001)

## Lo de más de HOME_STOCK_M no entra en la elección de qué traer (la auditoría del 7-dic): con queso a 50 m (poco) y nabos
## a 75 m (muchos), elegía los nabos, la regla de los 70 m los descartaba y la despensa no se llenaba nunca.
func test_elige_entre_lo_que_se_trae() -> void:
	var piles: Array = [{"tipo": "queso", "uso": Vector3(50, 0, 0), "xf": Transform3D(Basis(), Vector3(51, 0, 0))},
		{"tipo": "nabo", "uso": Vector3(-75, 0, 0), "xf": Transform3D(Basis(), Vector3(-76, 0, 0))}]
	var st := Stocks.new()
	st.setup(piles)
	st.piles[0].n = 3
	st.piles[1].n = 60
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3.ZERO)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": Vector3(0, 0, 200), "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza"}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "despensa", "la despensa vacía se llena: %s" % str(d.why.slice(0, 3)))
	assert_eq(String(d.reserve_food[2]), "queso", "con lo de a 50 m, no con lo de a 75")

## La leña y la despensa de la casa, como todo mandado: que vuelva antes de acostarse. Sin leña en verano no apura; con
## la despensa vacía tampoco (comen en las pilas). Con frío, la leña va igual: es lo que no deja morir (la auditoría del
## 7-dic: el cazador salió a las 16:43 por leña en pleno verano, volvió a medianoche y no carneó la cierva).
func test_los_mandados_de_la_casa_a_cualquier_hora() -> void:
	var piles: Array = [{"tipo": "queso", "uso": Vector3(55, 0, 0), "xf": Transform3D(Basis(), Vector3(56, 0, 0))},
		{"tipo": "leña", "uso": Vector3(55, 0, 4), "xf": Transform3D(Basis(), Vector3(56, 0, 4))}]
	var st := Stocks.new()
	st.setup(piles)
	st.piles[0].n = 10
	st.piles[1].n = 10
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3.ZERO)
	var pp := People.new()
	var p := _adult(pp, Vector3(-60, 0, 0))   # lejos de la casa y de las pilas: 115 m de ida, 55 de vuelta
	p.home = hut
	var base := {"camp": Vector3(0, 0, 200), "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "bed": "su choza"}
	var morning := Decider.choose(p, base.merged({"hour": 8.0, "air": 15.0}))
	assert_true(morning.why.any(func(x): return x[0] in ["despensa", "abastecer"]), "a la mañana, sí: %s" % str(morning.why.slice(0, 3)))
	var late := Decider.choose(p, base.merged({"hour": 16.0, "air": 15.0}))
	assert_true(late.why.any(func(x): return x[0] in ["despensa", "abastecer"]), "a las 16 también: ya no hay hora de acostarse (7-dic): %s" % str(late.why.slice(0, 3)))
	var cold := Decider.choose(p, base.merged({"hour": 16.0, "air": PeopleBalance.HOME_COLD_C - 3.0}))
	assert_true(cold.why.any(func(x): return x[0] == "abastecer"), "con frío y la casa sin leña, va igual: %s" % str(cold.why.slice(0, 3)))
