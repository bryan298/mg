extends GutTest
## El invierno del enfermo (5-dic, después de caminos 13a): el que está adentro de su casa (calentándose
## o guardando la leña que trajo) come y toma de lo guardado ahí sin salir. En el año emulado (semilla 7)
## uno se calentaba en su choza hasta morir de sed con agua adentro y otra llevaba leña con la sed en cero.
## Lo que NO se hace: mandar al helado a comer o tomar afuera (se probó y se congelaban en el camino).

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks() -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	st.deposit("leña", 10)
	return st

func _sim(pp: People, s: Sites, well: Vector3) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = _stocks()
	sim.sites = s
	sim.water = [{"uso": well, "mira": well + Vector3(1, 0, 0), "nombre": "del pozo"}]
	add_child_autofree(sim)
	return sim

func _winter_night() -> Array:
	var keep := [Clock.day, Clock.hour]
	Clock.day = GameClock.DAYS_PER_SEASON * 3 + 3
	Clock.hour = 23.0
	return keep

func _restore(keep: Array) -> void:
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## El caso de Lope: calentándose en su choza con la sed y el hambre en cero, y agua y comida guardadas.
func test_calentandose_en_su_casa_come_y_toma_de_lo_guardado() -> void:
	var keep := _winter_night()
	var s := Sites.new()
	var hut := s.place("choza", Vector3(20, 0, 0))
	s.get_site(hut).estado = "lista"
	s.store_water(hut, 3)
	s.store_firewood(hut, 4)
	s.store_food(hut, "galleta", 2)
	var pp := People.new()
	var a := pp.add(_person(Sites.door_of(s.get_site(hut))))
	a.home = hut
	var sim := _sim(pp, s, Vector3(-80, 0, 0))
	a.needs.hidratacion = 2.0
	a.needs.saciedad = 2.0
	a.needs.calor = 20.0
	a.plan = [Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en su choza")]
	a.step = 0
	sim.step(0.1)
	assert_gt(float(a.needs.hidratacion), 20.0, "tomó del agua de la casa")
	assert_gt(float(a.needs.saciedad), 20.0, "y comió de la despensa")
	assert_eq(String(a.current_step().get("k", "")), "abrigarse", "sin dejar de calentarse")
	assert_eq(Sites.water_of(s.get_site(hut)), 2, "un trago")
	assert_eq(int(Sites.pantry_of(s.get_site(hut)).get("galleta", 0)), 1, "una ración")
	assert_eq(int(sim.stats.get("tragos_adentro", 0)), 1, "contado como trago de adentro")
	assert_eq(int(sim.stats.get("comidas_adentro", 0)), 1, "y como comida de adentro")
	for i in 10: sim.step(0.1)
	assert_eq(Sites.water_of(s.get_site(hut)), 2, "con la sed ya arriba, no sigue tomando")
	_restore(keep)

## Lejos de la puerta de su casa, o sin casa, no hay nada guardado a mano: no come ni toma.
func test_lejos_de_su_casa_no() -> void:
	var keep := _winter_night()
	var s := Sites.new()
	var hut := s.place("choza", Vector3(20, 0, 0))
	s.get_site(hut).estado = "lista"
	s.store_water(hut, 3)
	var pp := People.new()
	var a := pp.add(_person(Vector3(60, 0, 40)))
	a.home = hut
	var sim := _sim(pp, s, Vector3(-80, 0, 0))
	a.needs.hidratacion = 2.0
	a.needs.calor = 20.0
	a.plan = [Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta")]
	a.step = 0
	sim.step(0.1)
	assert_eq(Sites.water_of(s.get_site(hut)), 3, "el agua de la casa sigue ahí")
	a.home = -1   # sin casa: en la carpa no hay nada guardado
	a.position = Sites.door_of(s.get_site(hut))
	sim.step(0.1)
	assert_eq(int(sim.stats.get("tragos_adentro", 0)), 0, "sin casa, nada")
	_restore(keep)

## El caso de Brisa: enferma, helada, en su choza fría sin leña y con la sed en cero: toma del agua de la
## casa y va a buscar la leña (el arreglo del 3-dic, para no helarse en la casa fría), y la guarda.
func test_brisa_lleva_la_leña_y_adentro_toma() -> void:
	var keep := _winter_night()
	Clock.hour = 11.0
	var s := Sites.new()
	var hut := s.place("choza", Vector3(20, 0, 0))
	s.get_site(hut).estado = "lista"
	s.store_water(hut, 2)
	var pp := People.new()
	var a := pp.add(_person(Vector3(20, 0, 3)))
	a.home = hut
	var sim := _sim(pp, s, Vector3(-80, 0, 0))   # el pozo, lejos
	sim.fall_sick(a, Sickness.COLD, "pasó frío en la carpa")
	a.needs.hidratacion = 1.0
	a.needs.calor = 10.0   # helada, como Brisa: con la casa sin leña, la leña le gana a tomar
	a.plan = []
	var stored := false
	for i in 1500:
		sim.step(0.1)
		if Sites.firewood_of(s.get_site(hut)) > 0.0: stored = true
		if stored: break
	for i in 20: sim.step(0.1)   # unos cuadros más: que no dependa de lo que pasó en el mismo paso
	assert_true(stored, "fue a buscar la leña y la guardó: %s" % str(a.why.slice(0, 3)))
	# Desde el 6-dic (Decider.wood_first_score) la leña ya no le gana a la sed en cero: primero toma del agua
	# de su casa, a tres metros y adentro, y después trae la leña (antes salía a la pila con la sed en cero y
	# en el año emulado se morían de sed llevándola, con el pozo a mano)
	assert_true(Sites.water_of(s.get_site(hut)) < 2, "tomó del agua de la casa, no del pozo lejos")
	assert_gt(float(a.needs.hidratacion), 20.0, "y ya no tiene sed")
	_restore(keep)

## La prioridad del frío no cambia: helado y con la sed en cero, con el pozo a 10 m, primero se calienta
## (una regla que lo mandaba a tomar afuera hizo morir de frío a gente en cinco semillas).
func test_helado_primero_se_calienta() -> void:
	var keep := _winter_night()
	Clock.hour = 11.0
	var s := Sites.new()
	var hut := s.place("choza", Vector3(40, 0, 40))
	s.get_site(hut).estado = "lista"
	s.store_firewood(hut, 4)   # su choza con leña: ahí sí se calienta
	var pp := People.new()
	var a := pp.add(_person(Vector3(20, 0, 2)))
	a.home = hut
	var sim := _sim(pp, s, Vector3(20, 0, 12))
	a.needs.hidratacion = 0.0
	a.needs.calor = 3.0
	a.plan = []
	for i in 3: sim.step(0.1)
	assert_eq(String(a.why[0][0]), "abrigarse", "helado, primero calentarse: %s" % str(a.why.slice(0, 3)))
	_restore(keep)

## El caso de Ilda (semilla 7, 13b): helada, enferma y con la casa sin leña, llevaba leña a su choza a 47 m
## (cuatro horas, a 0,64 m/s) y la sed la cortaba cada hora: la leña volvía a la pila, decidía lo mismo y
## empezaba de nuevo. Ocho horas así, sin tomar nunca. Lo que lleva a SU casa no se corta a mitad.
func test_lo_que_lleva_a_su_casa_no_se_corta() -> void:
	var keep := _winter_night()
	Clock.hour = 11.0
	var s := Sites.new()
	var hut := s.place("choza", Vector3(60, 0, 0))
	s.get_site(hut).estado = "lista"
	var other := s.place("choza", Vector3(-60, 0, 0))
	s.get_site(other).estado = "lista"
	var pp := People.new()
	var a := pp.add(_person(Vector3(10, 0, 0)))
	a.home = hut
	var sim := _sim(pp, s, Vector3(-80, 0, 0))
	a.needs.hidratacion = 3.0
	a.carry = "leña"
	a.carry_n = 2
	a.plan = [Plan.go_to(Sites.door_of(s.get_site(hut)), "lleva leña a su choza"), Plan.store_home(hut, s.get_site(hut).pos, "guarda leña")]
	a.step = 0
	assert_false(sim._urgent(a), "llevando leña a su casa, la sed no lo corta")
	a.plan = [Plan.go_to(Sites.door_of(s.get_site(other)), "lleva leña"), Plan.store_home(other, s.get_site(other).pos, "deja leña en la casa")]
	a.step = 0
	assert_true(sim._urgent(a), "a otra casa (el mercader, su trabajo) sí")
	_restore(keep)

## Calentarse junto a su fuego hasta estar caliente de verdad (8-dic, decidido por el usuario; Aldonza, friolenta, salía
## con el calor a 20–30 y se helaba antes de llegar al pozo): pasado el rato de siempre, con fuego se queda; en la carpa
## o sin fuego, sale; con sed fuerte y sin agua adentro, sale cuando tiene calor para ir y volver; nunca más que el tope.
func test_junto_al_fuego_hasta_entrar_en_calor() -> void:
	var keep := _winter_night()
	var s := Sites.new()
	var hut := s.place("choza", Vector3(20, 0, 0))
	s.get_site(hut).estado = "lista"
	s.store_firewood(hut, 4)
	s.store_water(hut, 2)
	s.store_food(hut, "galleta", 2)
	var pp := People.new()
	var a := pp.add(_person(Sites.door_of(s.get_site(hut))))
	a.home = hut
	var sim := _sim(pp, s, Vector3(40, 0, 0))
	var cap := PeopleBalance.WARM_UP_MAX_S
	a.needs.calor = 30.0
	assert_false(sim.warmed_up(a, cap * 0.5, cap), "antes del rato, nadie sale")
	assert_false(sim.warmed_up(a, cap * 1.5, cap), "pasado el rato, con fuego y el calor a 30: se queda")
	a.needs.calor = PeopleBalance.WARM_ENOUGH
	assert_true(sim.warmed_up(a, cap * 0.2, cap), "caliente de verdad: sale")
	a.needs.calor = 30.0
	assert_true(sim.warmed_up(a, cap * PeopleBalance.WARM_HEARTH_MAX, cap), "el tope de seguridad")
	s.get_site(hut)["agua"] = 0
	a.needs.hidratacion = 10.0
	# El calor para salir es el del viaje al pozo y de vuelta, con 55 de techo (10-dic: Fermina se murió de sed junto al
	# fuego con el pozo a 8 m de su puerta, esperando el 55)
	var need := sim._warmth_to_go_out(a)
	assert_lt(need, PeopleBalance.WARM_TO_GO_OUT, "el pozo a ~20 m: menos que 55 (%.1f)" % need)
	a.needs.calor = need - 1.0
	assert_false(sim.warmed_up(a, cap * 1.5, cap), "con sed y sin agua adentro, pero sin calor para ir y volver: todavía no")
	a.needs.calor = need
	assert_true(sim.warmed_up(a, cap * 1.5, cap), "con calor para ir y volver, sale a buscar agua")
	assert_true(sim.warmed_up(a, cap * 0.3, cap), "aunque no haya pasado el rato (H16-02): la sed no espera")
	a.needs.hidratacion = 100.0
	s.get_site(hut)["despensa"] = {}
	a.needs.saciedad = 10.0
	a.needs.calor = PeopleBalance.WARM_TO_GO_OUT
	assert_true(sim.warmed_up(a, cap * 0.3, cap), "con hambre fuerte, la despensa vacía y calor para salir: sale (H16-02, Nuño)")
	a.needs.calor = PeopleBalance.WARM_TO_GO_OUT - 1.0
	assert_false(sim.warmed_up(a, cap * 0.3, cap), "sin calor para salir, todavía no")
	var food_n: Array = []
	for pl in sim.stocks.piles:
		food_n.append(int(pl.n))
		if Stocks.is_food(String(pl.tipo)): pl.n = 0
	a.needs.calor = PeopleBalance.WARM_TO_GO_OUT
	assert_false(sim.warmed_up(a, cap * 0.3, cap), "sin comida en ningún lado: no sale al frío en vano (el revisor)")
	for i in sim.stocks.piles.size(): sim.stocks.piles[i].n = food_n[i]
	a.needs.saciedad = 100.0
	a.needs.hidratacion = 100.0
	a.needs.calor = 30.0
	s.get_site(hut)["lena"] = 0.0
	assert_true(sim.warmed_up(a, cap * 1.5, cap), "sin fuego, el rato de siempre (lo de antes)")
	a.home = -1
	assert_true(sim.warmed_up(a, cap * 1.5, cap), "en la carpa, también")
	_restore(keep)
