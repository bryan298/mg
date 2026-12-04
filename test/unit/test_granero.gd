extends GutTest
## El paso 10c, cerrado con el pozo y el granero (docs/ALDEANOS.md 5.10): dónde se puede cavar un
## pozo, que terminado da agua, qué le falta al granero y de dónde se trae, que bajo techo se
## pudre a la mitad, y el peón que lo llena en el bucle sin que se pierda ni se cree comida.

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

## Las pilas del campamento (una por comida y por cosa) alrededor de `center`, con `n` de comida.
func _stocks(center: Vector3, n: int = 30) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size(): if Stocks.is_food(st.piles[i].tipo): st.piles[i].n = n
	return st

## Un granero terminado con sus pilas, como lo arma main al terminarse.
func _granary(s: Sites, st: Stocks, at: Vector3) -> int:
	var id := _built(s, "granero", at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _pile_of(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id and st.piles[i].tipo == kind: return i
	return -1

# ── El pozo ─────────────────────────────────────────────────────────────────

func test_donde_se_puede_cavar_un_pozo() -> void:
	assert_eq(Sites.well_why_not({"groundwater": 0.7, "salt": 0.1}), "")
	assert_eq(Sites.well_why_not({"groundwater": 0.1, "salt": 0.0}), "no hay agua debajo")
	assert_eq(Sites.well_why_not({"groundwater": 0.9, "salt": 0.6}), "el agua sale salobre: más lejos del mar", "la sal manda: cerca del mar no sirve")
	assert_eq(Sites.well_why_not({"groundwater": PeopleBalance.WELL_MIN_WATER, "salt": SoilPlanner.BRACKISH}), "", "en el borde, sí")

func test_el_pozo_terminado_da_agua() -> void:
	var s := Sites.new()
	var well := s.place("pozo", Vector3(50, 0, 0))
	assert_true(s.water_points().is_empty(), "a medio hacer no da agua")
	s.get_site(well).estado = "lista"
	var w: Array = s.water_points()
	assert_eq(w.size(), 1)
	assert_eq(String(w[0].nombre), "del pozo", "el Decider lo trata como el pozo viejo (lugares alrededor)")
	assert_almost_eq(Vector2(w[0].uso.x - 50.0, w[0].uso.z).length(), float(Sites.BUILDINGS.pozo.radio) + 0.6, 0.01, "se toma al borde")
	_built(s, "choza", Vector3(-50, 0, 0))
	assert_eq(s.water_points().size(), 1, "solo los pozos")

## Lejos del campamento, el que vive al lado del pozo nuevo llena el balde ahí y no en el viejo.
func test_el_vecino_toma_del_pozo_nuevo() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(200, 0, 0))
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)   # la despensa llena: la prueba es del agua
	_built(s, "pozo", Vector3(208, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(198, 0, 0))
	p.home = hut
	var old := [{"uso": Vector3(-20, 0, 0), "mira": Vector3(-22, 0, 0), "nombre": "del pozo"}]
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza", "water": old + s.water_points()}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "agua")
	assert_eq(d.plan[1].k, "llenar")
	assert_lt(Vector2(float(d.plan[1].mx) - 208.0, float(d.plan[1].mz)).length(), 0.5, "llena en el pozo nuevo, a 8 m, y no en el viejo a 220")

# ── El granero ──────────────────────────────────────────────────────────────

func test_que_le_falta_al_granero_y_de_donde() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(120, 0, 0))
	var h := Granary.next_haul(st, s, Vector3(0, 0, 0))
	assert_false(h.is_empty())
	assert_eq(int(h.granero), g)
	assert_true(String(h.tipo) in ["galleta", "pescado", "queso", "manzanas"], "solo lo que dura")
	assert_eq(int(h.n), PeopleBalance.GRANARY_CARRY)
	assert_eq(int(st.piles[h.origen].get("obra", -1)), -1, "del campamento")
	assert_eq(int(h.destino), _pile_of(st, g, String(h.tipo)))
	# Lo que viene en camino cuenta: el siguiente lleva otra cosa
	s.expect_granary(g, String(h.tipo), int(h.n), 7)
	var h2 := Granary.next_haul(st, s, Vector3.ZERO)
	assert_ne(String(h2.tipo), String(h.tipo), "de lo otro falta más")
	s.release(7)
	assert_eq(s.granary_coming(g, String(h.tipo)), 0, "al soltarlo, ya no viene")
	# Lleno, no se lleva más
	for k in ["galleta", "pescado", "queso", "manzanas"]: st.piles[_pile_of(st, g, k)].n = PeopleBalance.GRANARY_KEEP
	assert_true(Granary.next_haul(st, s, Vector3.ZERO).is_empty(), "lleno")
	# Le falta poco: lleva lo que falta, no GRANARY_CARRY
	st.piles[_pile_of(st, g, "queso")].n = PeopleBalance.GRANARY_KEEP - 2
	assert_eq(int(Granary.next_haul(st, s, Vector3.ZERO).n), 2)

func test_cerca_del_campamento_no_vale_el_viaje() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	_granary(s, st, Vector3(PeopleBalance.GRANARY_MIN_M * 0.5, 0, 0))
	assert_true(Granary.next_haul(st, s, Vector3.ZERO).is_empty(), "a 20 m de las pilas, que vayan a las pilas")

func test_no_se_pasa_comida_de_un_granero_a_otro() -> void:
	var st := _stocks(Vector3.ZERO, 0)   # el campamento sin comida
	var s := Sites.new()
	var a := _granary(s, st, Vector3(150, 0, 0))
	_granary(s, st, Vector3(-150, 0, 0))
	st.piles[_pile_of(st, a, "queso")].n = PeopleBalance.GRANARY_KEEP
	assert_true(Granary.next_haul(st, s, Vector3.ZERO).is_empty(), "el queso del otro granero no se toca")
	assert_eq(Granary.source_for(st, s, "queso", Vector3(-150, 0, 0)), -1)

func test_bajo_techo_se_pudre_a_la_mitad() -> void:
	var st := _stocks(Vector3.ZERO, 10)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(120, 0, 0))
	var open := st.pile_for("queso")
	var roof := _pile_of(st, g, "queso")
	st.piles[roof].n = 10
	assert_true(st.piles[roof].techo)
	assert_almost_eq(st.rot_rate(roof, 25.0), st.rot_rate(open, 25.0) * PeopleBalance.HOME_ROT, 0.0001)
	assert_almost_eq(st.rot_rate(roof, 25.0, 1.0), st.rot_rate(open, 25.0) * PeopleBalance.HOME_ROT, 0.0001, "y la lluvia no le llega")

# ── En el Decider y en el bucle ─────────────────────────────────────────────

func test_el_peon_libre_lleva_comida_al_granero() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(120, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 0))
	var ctx := {"hour": 9.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "granero")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "dejar"], "desde el campamento, a mano: las carretillas están en el granero, lejos")
	assert_eq(int(d.plan[1].n), PeopleBalance.GRANARY_CARRY)
	assert_eq(int(d.reserve_granary[0]), g)
	assert_eq(d.reserve_barrow, -1)
	# De vuelta en el granero, con la carretilla (10·2): las 10 que faltan en un viaje, en vez de dos a mano
	var near := ctx.duplicate()
	near["from"] = Barrows.stand_point(s.get_site(g))
	d = Decider.choose(p, near)
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "carretilla", "ir", "tomar", "ir", "dejar", "ir", "carretilla"])
	assert_eq(int(d.plan[3].n), PeopleBalance.GRANARY_KEEP)
	assert_eq(int(d.reserve_granary[2]), PeopleBalance.GRANARY_KEEP)
	assert_eq(d.reserve_barrow, g)
	assert_eq(int(d.reserve_n), PeopleBalance.GRANARY_KEEP, "reserva las 10 de la pila")
	# Con las dos en uso, a mano, de a GRANARY_CARRY
	s.barrows.claim(s.get_site(g), 101)
	s.barrows.claim(s.get_site(g), 102)
	d = Decider.choose(p, near)
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "dejar"])
	assert_eq(int(d.plan[1].n), PeopleBalance.GRANARY_CARRY)
	s.barrows.clear()
	# Con algo marcado para construir, primero lo que pidió el jugador
	var hut := s.place("choza", Vector3(10, 0, 0))
	s.get_site(hut).llego = Sites.BUILDINGS.choza.pide.duplicate()
	assert_eq(Decider.choose(p, ctx).why[0][0], "construir")
	# El que tiene puesto no hace de peón
	var shed := _built(s, "lenera", Vector3(-30, 0, 0))
	p.job = shed
	ctx["job"] = s.get_site(shed)
	assert_ne(Decider.choose(p, ctx).why[0][0], "granero")

## El bucle entero: el peón lleva, el granero recibe y la comida cuadra.
func test_en_el_bucle_sin_perder_una_racion() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(70, 0, 0))
	var pp := People.new()
	_adult(pp, Vector3(3, 0, 0))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var before := st.total()
	var in_granary := func() -> int:
		var n := 0
		for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == g: n += int(st.piles[i].n)
		return n
	for f in 9000:   # 5 minutos de juego
		sim.step(1.0 / 30.0)
		if in_granary.call() >= PeopleBalance.GRANARY_CARRY * 2: break
	assert_gte(in_granary.call(), PeopleBalance.GRANARY_CARRY * 2, "llevó dos viajes")
	var hands := 0
	for p in pp.all(): if Stocks.is_food(p.carry): hands += p.carry_n
	assert_eq(st.total() + hands + st.eaten_total() + st.spoiled_total(), before, "ni se pierde ni se crea")
	var coming := func() -> int:
		var n := 0
		for k in ["galleta", "pescado", "queso", "manzanas"]: n += s.granary_coming(g, k)
		return n
	assert_lte(coming.call(), PeopleBalance.GRANARY_KEEP, "en camino, a lo sumo su viaje (con la carretilla, lo que falta: hasta GRANARY_KEEP)")
	# Interrumpido (con lo que traiga en la mano), lo en camino se suelta y la comida vuelve a una pila
	for p in pp.all(): sim.interrupt(p)
	assert_eq(coming.call(), 0, "interrumpido, ya no viene")
	assert_eq(st.total() + st.eaten_total() + st.spoiled_total(), before, "y lo que traía volvió a una pila")

## El vecino del granero llena su despensa ahí, no en el campamento.
func test_el_vecino_llena_la_despensa_en_el_granero() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(200, 0, 0))
	for k in ["galleta", "pescado", "queso", "manzanas"]: st.piles[_pile_of(st, g, k)].n = PeopleBalance.GRANARY_KEEP
	var hut := _built(s, "choza", Vector3(210, 0, 12))
	var pp := People.new()
	var p := _adult(pp, Vector3(208, 0, 10))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza"}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "despensa")
	assert_eq(int(st.piles[d.plan[1].pila].get("obra", -1)), g, "del granero, a unos metros, y no del campamento a 200")

## Lo que dice el panel del granero (puro).
func test_lo_que_dice_el_panel() -> void:
	var t := SiteCard.granary_words({"galleta": 6, "queso": 0}, 6, true)
	assert_true(t.begins_with("Guarda 6 galletas de barco (hasta %d de cada una)." % PeopleBalance.GRANARY_KEEP), t)
	assert_true("Los peones le traen 6 más." in t)
	assert_true("Nadie le trae nada" in SiteCard.granary_words({"galleta": 0}, 0, false), "al lado de las pilas: que se sepa por qué")
	assert_true("Guarda nada todavía" in SiteCard.granary_words({}, 0, true))
	assert_true("6 galletas de barco, 2 quesos y 3 manzanas (" in SiteCard.granary_words({"galleta": 6, "queso": 2, "manzanas": 3}, 0, true), "con la y antes del último")
	assert_false("Nadie" in SiteCard.granary_words({"galleta": PeopleBalance.GRANARY_KEEP}, 0, false), "lleno no es un problema")

## Lo de una pila lejos del campamento se come al lado de la pila, no en el campamento (la sonda de
## la mudanza: sacaba la comida del granero a 8 m de su casa y caminaba 276 m para comerla).
func test_se_come_al_lado_del_granero() -> void:
	var st := _stocks(Vector3.ZERO, 0)   # el campamento sin comida
	var s := Sites.new()
	var g := _granary(s, st, Vector3(200, 0, 0))
	st.piles[_pile_of(st, g, "queso")].n = 5
	var pp := People.new()
	var p := _adult(pp, Vector3(205, 0, 6))
	p.needs["saciedad"] = 20.0
	var d := Decider.choose(p, {"hour": 12.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0})
	assert_eq(d.why[0][0], "comer")
	var seat := Vector3(float(d.plan[2].x), 0.0, float(d.plan[2].z)) if d.plan[2].has("x") else Vector3.INF
	assert_true(Decider.eats_at_camp(Vector3(10, 0, 0), Vector3.ZERO), "lo del campamento, en el campamento")
	assert_false(Decider.eats_at_camp(Vector3(200, 0, 0), Vector3.ZERO))
	assert_ne(seat, Vector3.INF, "el paso de sentarse tiene adónde")
	assert_lt(Vector2(seat.x - 200.0, seat.z - 2.7).length(), 8.0, "se sienta al lado del granero: %s" % str(seat))

## Lo del revisor: cargar suelta lo que venía al granero, y un pozo nuevo alcanza para que la sed
## despierte y corte el ocio aunque el mapa no tenga pozo viejo ni lagos.
func test_lo_del_revisor() -> void:
	var s := Sites.new()
	var g := _built(s, "granero", Vector3(100, 0, 0))
	s.expect_granary(g, "queso", 6, 3)
	s.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(s.granary_coming(int(s.sites[0].id), "queso"), 0, "al cargar, nadie viene en camino")
	var sim := PeopleSim.new()
	sim.setup(People.new(), null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	assert_false(sim.has_water(), "sin pozo viejo, lagos ni pozos")
	sim.sites = Sites.new()
	assert_false(sim.has_water())
	_built(sim.sites, "pozo", Vector3(30, 0, 0))
	assert_true(sim.has_water(), "con el pozo que puso el jugador, sí")

## Al granero va un saco al hombro (10c, panel 6 de la referencia); lo de siempre, como siempre.
func test_el_saco_al_hombro() -> void:
	assert_eq(PeopleView.shoulder_kind("galleta", PeopleBalance.GRANARY_CARRY), "saco")
	assert_eq(PeopleView.shoulder_kind("queso", PeopleBalance.FOOD_CARRY), "", "lo de la despensa, en la mano")
	assert_eq(PeopleView.shoulder_kind("manzanas", PeopleBalance.GRANARY_CARRY), "", "las manzanas, en canasta")
	assert_eq(PeopleView.shoulder_kind("madera", 1), "madera")
	assert_eq(PeopleView.shoulder_kind("leña", 2), "leña")
	assert_eq(PeopleView.shoulder_kind("", 0), "")
	assert_eq(PeopleView.shoulder_kind("sal", 1), "saco", "la bolsa de sal, al hombro (11e)")

## Lo del revisor del arte: la herramienta no deja el suelo pintado y respeta lo que eligieron en F8.
func test_la_capa_del_pozo_vuelve() -> void:
	var before := SoilView.view
	SoilView.show(SoilView.NONE)
	var bt := BuildTool.new()
	bt.tipo = "pozo"
	bt._sync_soil(true)
	assert_eq(SoilView.view, SoilView.WELL, "con el pozo, el agua de abajo")
	bt.tipo = "choza"
	bt._sync_soil(true)
	assert_eq(SoilView.view, SoilView.NONE, "a otra obra: vuelve")
	bt.tipo = "pozo"
	bt._sync_soil(true)
	SoilView.show(SoilView.FERTILITY)   # en F8, mientras tanto
	bt._sync_soil(false)
	assert_eq(SoilView.view, SoilView.FERTILITY, "lo que eligieron en F8 queda")
	SoilView.show(SoilView.NONE)
	add_child(bt)
	bt._sync_soil(true)
	remove_child(bt)   # como si se cargara otra partida con el pozo en la mano
	assert_eq(SoilView.view, SoilView.NONE, "al irse, vuelve a la de antes")
	bt.free()
	SoilView.show(before)
