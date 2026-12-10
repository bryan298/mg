extends GutTest
## El paso 11d: las salinas (docs/ALDEANOS.md 5.7).

const SUN := {"rain": 0.0, "snowfall": 0.0, "frost": 0.0, "gale": 0.0, "mist": 0.0}

func _salina(st: Stocks = null) -> Sites:
	var s := Sites.new()
	var id := s.place("salina", Vector3(0, 0, 0))
	var site := s.get_site(id)
	site.llego = Sites.BUILDINGS["salina"].pide.duplicate()
	site.trabajo = float(Sites.BUILDINGS["salina"].trabajo)
	site.estado = "lista"
	return s

## El sol y el calor secan los estanques; de noche, con frío, con lluvia o niebla, menos o nada.
func test_cuanto_da() -> void:
	assert_almost_eq(PeopleBalance.salt_rate(true, 20.0, SUN), PeopleBalance.SALT_PER_HOUR, 0.001, "a 20 °C despejado")
	assert_true(PeopleBalance.salt_rate(true, 28.0, SUN) > PeopleBalance.salt_rate(true, 20.0, SUN), "con calor, más")
	assert_eq(PeopleBalance.salt_rate(false, 25.0, SUN), 0.0, "de noche, nada")
	assert_eq(PeopleBalance.salt_rate(true, 3.0, SUN), 0.0, "con frío, nada")
	var rain := SUN.duplicate(); rain.rain = 0.6
	assert_eq(PeopleBalance.salt_rate(true, 25.0, rain), 0.0, "con lluvia, nada")
	var fog := SUN.duplicate(); fog.mist = 1.0
	assert_true(PeopleBalance.salt_rate(true, 20.0, fog) < PeopleBalance.salt_rate(true, 20.0, SUN) * 0.5, "la niebla tapa el sol")
	assert_true(PeopleBalance.salt_rate(true, 20.0, SUN, 0.0) < PeopleBalance.salt_rate(true, 20.0, SUN, 1.0), "con poca sal en el suelo, menos")
	assert_eq(PeopleBalance.salt_why_not(true, 20.0, SUN), "")
	assert_eq(PeopleBalance.salt_why_not(true, 20.0, rain), "con lluvia no se seca y la sal se disuelve")
	assert_eq(PeopleBalance.salt_why_not(true, 2.0, SUN), "con frío no evapora")

## Los estanques juntan sal hasta su tope; la lluvia la disuelve; solo la salina terminada.
func test_los_estanques() -> void:
	var s := _salina()
	var id: int = s.sites[0].id
	s.evaporate(10.0, func(_x): return 0.5)
	assert_almost_eq(Sites.salt_in(s.get_site(id)), 5.0, 0.001)
	s.evaporate(100.0, func(_x): return 0.5)
	assert_eq(Sites.salt_in(s.get_site(id)), PeopleBalance.SALT_CAP, "con un tope")
	s.evaporate(2.0, func(_x): return 0.0, 1.0)
	assert_true(Sites.salt_in(s.get_site(id)) < PeopleBalance.SALT_CAP * 0.5, "la lluvia la disuelve")
	var obra := Sites.new()
	obra.place("salina", Vector3(0, 0, 0))
	obra.evaporate(10.0, func(_x): return 0.5)
	assert_eq(Sites.salt_in(obra.sites[0]), 0.0, "a medio hacer no da")

## Rastrillar: de a un saco entero, reservado (dos no van por el mismo), y si la lluvia lo
## disolvió en el camino, no hay.
func test_rastrillar() -> void:
	var s := _salina()
	var id: int = s.sites[0].id
	s.get_site(id)["sal"] = 1.6
	assert_eq(s.rake_free(id), 1)
	assert_true(s.reserve_rake(id, 1))
	assert_false(s.reserve_rake(id, 2), "el único saco ya lo va a buscar otro")
	assert_true(s.rake(id, 1))
	assert_almost_eq(Sites.salt_in(s.get_site(id)), 0.6, 0.001)
	assert_false(s.rake(id, 1), "no queda un saco entero")
	s.get_site(id)["sal"] = 1.2
	assert_true(s.reserve_rake(id, 3))
	s.release(3)
	assert_eq(s.rake_free(id), 1, "soltar la reserva lo libera")

## Se guarda lo que hay en los estanques.
func test_se_guarda() -> void:
	var s := _salina()
	s.get_site(s.sites[0].id)["sal"] = 3.25
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_almost_eq(Sites.salt_in(back.sites[0]), 3.25, 0.01)

## El plan del salinero sobrevive a guardar y cargar.
func test_el_plan_se_guarda() -> void:
	var plan := Plan.sanitize(JSON.parse_string(JSON.stringify([Plan.rake(4, Vector3(1, 0, 2), "rastrilla sal")])))
	assert_eq(plan.size(), 1)
	assert_eq(plan[0].k, "rastrillar")
	assert_eq(int(plan[0].obra), 4)

## Lo que se ve: la costra en los primeros estanques, el que sigue a medio secar, el resto agua;
## a medio hacer, ninguno.
func test_los_estanques_se_ven() -> void:
	var per := PeopleBalance.SALT_CAP / 6.0
	assert_eq(SitesView.pond_state(0, 6, 0.0, true), "Agua")
	assert_eq(SitesView.pond_state(0, 6, per * 0.5, true), "Medio")
	assert_eq(SitesView.pond_state(0, 6, per * 2.2, true), "Sal")
	assert_eq(SitesView.pond_state(1, 6, per * 2.2, true), "Sal")
	assert_eq(SitesView.pond_state(2, 6, per * 2.2, true), "Agua", "un poco no alcanza para el tercero")
	assert_eq(SitesView.pond_state(5, 6, PeopleBalance.SALT_CAP, true), "Sal", "llena, todos")
	assert_eq(SitesView.pond_state(0, 6, 5.0, false), "", "a medio hacer, nada")

## El panel dice lo que hay y lo que da, o por qué no da.
func test_el_panel() -> void:
	assert_eq(SiteCard.salt_text(3.4, true, 20.0, SUN, 1.0), "En los estanques: 3 sacos de sal para rastrillar. Con este tiempo, unos 5 sacos por día.")
	var rain := SUN.duplicate(); rain.rain = 0.7
	assert_eq(SiteCard.salt_text(0.2, true, 20.0, rain, 1.0), "Los estanques se están secando. Ahora no da sal: con lluvia no se seca y la sal se disuelve.")
	assert_eq(SiteCard.salt_text(1.0, true, 6.0, SUN, 1.0), "En los estanques: un saco de sal para rastrillar. Con este tiempo, un saco por día.")
	assert_eq(SiteCard.salt_text(0.0, true, 4.5, SUN, 1.0), "Los estanques se están secando. Con este tiempo casi no da.")
	assert_eq(Stocks.count_words("sal", 4), "4 sacos de sal")

## La salina va en la orilla del MAR, casi al nivel del agua (un lago no sirve).
func test_va_en_la_orilla_del_mar() -> void:
	var t := TerrainData.new(40, 1.0)
	t.sea_level = 0.0
	# Tierra baja a la izquierda, mar a la derecha (desde x = 24), y una loma alta al fondo (z > 30)
	for iz in 41:
		for ix in 41:
			t.heights[t.idx(ix, iz)] = (0.6 if ix < 24 else -2.0) if iz <= 30 else (5.0 if ix < 24 else -2.0)
	assert_eq(ShorePlanner.salt_site(t, Vector3(18, 0, 15), 3.3), "", "a 3 m del mar, al nivel del agua")
	assert_eq(ShorePlanner.salt_site(t, Vector3(12, 0, 15), 3.3), "lejos del mar: va en la orilla del mar", "tierra adentro, no")
	assert_eq(ShorePlanner.salt_site(t, Vector3(18, 0, 36), 3.3), "muy alto: los estanques van casi al nivel del mar", "en la loma, no")
	var d := ShorePlanner.sea_dir(t, Vector3(18, 0, 15), 3.3)
	assert_true(d.x > 0.9, "el mar está a la derecha: %s" % str(d))

## En un istmo (el mar de los dos lados) no se sabe adónde va la compuerta: sin dirección al mar
## (el revisor: la salina quedaba girada como la obra anterior y sin poder rastrillar).
func test_con_el_mar_de_los_dos_lados() -> void:
	var t := TerrainData.new(40, 1.0)
	t.sea_level = 0.0
	for iz in 41:
		for ix in 41:
			t.heights[t.idx(ix, iz)] = 0.6 if (ix >= 16 and ix <= 24) else -2.0
	assert_eq(ShorePlanner.sea_dir(t, Vector3(20, 0, 20), 3.3), Vector3.ZERO)

## El tope por puesto (9-dic): con la pila de sal llena (24), la salina no rastrilla y dice por qué.
func test_con_su_pila_llena_no_rastrilla() -> void:
	var s := Sites.new()
	var id := s.place("salina", Vector3(0, 0, 0))
	s.get_site(id).estado = "lista"
	var st := Stocks.new()
	st.setup([])
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id)
	for i in st.piles.size():
		if String(st.piles[i].tipo) == "sal": st.deposit_at(i, "sal", Crafts.FULL)
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = Vector3(3, 0, 3)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.job = id
	var d := Decider.choose(p, {"hour": 12.0, "camp": Vector3(-30, 0, 0), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 20.0, "job": s.get_site(id)})
	assert_eq(d.why[0][0], "puesto", "con la pila llena, espera")
	assert_true(d.plan.any(func(x): return "llena" in String(x.get("que", ""))), str(d.plan.map(func(x): return x.get("que", ""))))
