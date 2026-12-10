extends GutTest
## El paso 10c, cerrado con el pozo y el granero (docs/ALDEANOS.md 5.10): dónde se puede cavar un
## pozo, que terminado da agua, qué le falta al granero y de dónde se trae, que bajo techo se
## pudre a la mitad, y el que lo llena en el bucle sin que se pierda ni se cree comida (desde 5.35, sus
## despenseros: Storage).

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
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3], Storage.cap_of(s.get_site(id)))   # como main (5.35: con su tope)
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

## Qué se trae al granero y de dónde (5.35, Storage): la comida de despensa, de la pila más cargada (hasta lo
## que se lleva) y, si empatan, la más cerca; lo que ya viene en camino cuenta para el tope (de todas las cosas).
func test_que_le_falta_al_granero_y_de_donde() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(22, 0, 0))   # junto al campamento: lo del campamento va solo a menos de Storage.CAMP_HAUL_M (7-dic)
	var gs := s.get_site(g)
	var h := Storage.next_haul(gs, st, s)
	assert_false(h.is_empty())
	assert_eq(int(h.almacen), g)
	assert_true(String(h.tipo) in Sites.BUILDINGS.granero.almacena, "solo lo que guarda")
	assert_eq(int(h.n), Storage.CARRY)
	assert_eq(int(st.piles[h.origen].get("obra", -1)), -1, "del campamento")
	assert_eq(int(h.destino), _pile_of(st, g, String(h.tipo)))
	assert_true(Sites.BUILDINGS.granero.almacena.has("nabo") and Sites.BUILDINGS.granero.almacena.has("carne"), "toda la comida de despensa, también la de la granja y el cazador")
	assert_true(Sites.BUILDINGS.granero.almacena.has("grano"), "el grano también (la tanda de almacenes); el que está junto al molino se queda (Storage.input_users)")
	# Lo que viene en camino cuenta para el tope
	assert_eq(Storage.room(gs, st, s), Storage.cap_of(gs))
	s.expect_granary(g, String(h.tipo), int(h.n), 7)
	assert_eq(Storage.room(gs, st, s), Storage.cap_of(gs) - int(h.n))
	s.release(7)
	assert_eq(s.store_coming(g), 0, "al soltarlo, ya no viene")
	# Lleno, no se trae más
	st.piles[_pile_of(st, g, "galleta")].n = Storage.cap_of(gs)
	assert_true(Storage.next_haul(gs, st, s).is_empty(), "lleno")
	assert_true(Storage.wait_why(gs, st, s).begins_with("está lleno"))
	# Le queda poco lugar: trae lo que entra (de lo que se produce: lo del campamento llena solo hasta CAMP_FILL)
	var rec := s.place("recolectora", Vector3(60, 0, 0))
	s.get_site(rec).estado = "lista"
	for e in Sites.yard_piles(s.get_site(rec)): st.add_pile(e[0], e[1], e[2], rec, e[3])
	st.piles[_pile_of(st, rec, "bayas")].n = 20
	st.piles[_pile_of(st, g, "galleta")].n = Storage.cap_of(gs) - 2
	assert_eq(int(Storage.next_haul(gs, st, s).n), 2)
	assert_eq(String(Storage.next_haul(gs, st, s).tipo), "bayas")

## Cerca de su pila no se trae (MIN_M): que vayan a la pila.
func test_cerca_del_campamento_no_vale_el_viaje() -> void:
	var st := _stocks(Vector3.ZERO, 0)
	st.piles[st.pile_for("galleta")].n = 30   # solo galleta, en (6, 0, -6): la usan desde (4,5, 0, -6)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(7, 0, -10))   # su pila de galleta se usa desde (4,3, 0, -5,6): al lado
	assert_lt(Vector2(st.piles[_pile_of(st, g, "galleta")].uso.x - 4.5, st.piles[_pile_of(st, g, "galleta")].uso.z + 6.0).length(), Storage.MIN_M)
	assert_true(Storage.next_haul(s.get_site(g), st, s).is_empty(), "al lado de la pila: que vayan a la pila")
	st.piles[st.pile_for("galleta")].n = 0
	st.piles[st.pile_for("pan")].n = 30   # el pan, en (6, 0, 12): a unos 26 m de la pila de pan del granero (atrás), sí
	assert_eq(String(Storage.next_haul(s.get_site(g), st, s).get("tipo", "")), "pan")

## Entre graneros (y almacenes) no se pasan cosas: si no, iban y venían.
func test_no_se_pasa_comida_de_un_granero_a_otro() -> void:
	var st := _stocks(Vector3.ZERO, 0)   # el campamento sin comida
	var s := Sites.new()
	var a := _granary(s, st, Vector3(150, 0, 0))
	var b := _granary(s, st, Vector3(-150, 0, 0))
	st.piles[_pile_of(st, a, "queso")].n = 30
	assert_true(Storage.next_haul(s.get_site(b), st, s).is_empty(), "el queso del otro granero no se toca")
	assert_true(Storage.next_haul(s.get_site(a), st, s).is_empty())

func test_bajo_techo_se_pudre_a_la_mitad() -> void:
	var st := _stocks(Vector3.ZERO, 10)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(22, 0, 0))   # junto al campamento: lo del campamento va solo a menos de Storage.CAMP_HAUL_M (7-dic)
	var open := st.pile_for("queso")
	var roof := _pile_of(st, g, "queso")
	st.piles[roof].n = 10
	assert_true(st.piles[roof].techo)
	assert_almost_eq(st.rot_rate(roof, 25.0), st.rot_rate(open, 25.0) * PeopleBalance.HOME_ROT, 0.0001)
	assert_almost_eq(st.rot_rate(roof, 25.0, 1.0), st.rot_rate(open, 25.0) * PeopleBalance.HOME_ROT, 0.0001, "y la lluvia no le llega")

# ── En el Decider y en el bucle ─────────────────────────────────────────────

## El granero lo llena su gente (5.35, como Manor Lords), no los peones libres: el despensero va a buscar a las
## pilas y lo trae; desde su granero, con la carretilla (lo de cuatro viajes a mano).
func test_el_despensero_lleva_comida_al_granero() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(22, 0, 0))   # junto al campamento: lo del campamento va solo a menos de Storage.CAMP_HAUL_M (7-dic)
	var pp := People.new()
	var p := _adult(pp, Vector3(-25, 0, 0))   # del otro lado del campamento: las carretillas quedan lejos
	var ctx := {"hour": 9.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0}
	assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "granero"), "el peón libre ya no lo llena")
	p.job = g
	ctx["job"] = s.get_site(g)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "dejar"], "desde el campamento, a mano: las carretillas están en el granero, lejos")
	assert_eq(int(d.plan[1].n), Storage.CARRY)
	assert_eq(int(d.reserve_granary[0]), g)
	assert_eq(int(d.plan[3].pila), int(st.piles[d.plan[1].pila].get("obra", -1)) if false else _pile_of(st, g, String(d.reserve_granary[1])), "deja en la pila del granero")
	assert_eq(d.reserve_barrow, -1)
	# En el granero, con la carretilla: lo de cuatro viajes de una vez
	var near := ctx.duplicate()
	near["from"] = Barrows.stand_point(s.get_site(g))
	d = Decider.choose(p, near)
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "carretilla", "ir", "tomar", "ir", "dejar", "ir", "carretilla"])
	assert_eq(int(d.plan[3].n), Barrows.load_for(Storage.CARRY))
	assert_eq(d.reserve_barrow, g)
	# Con las dos en uso, a mano
	s.barrows.claim(s.get_site(g), 101)
	s.barrows.claim(s.get_site(g), 102)
	d = Decider.choose(p, near)
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "dejar"])
	assert_eq(int(d.plan[1].n), Storage.CARRY)
	s.barrows.clear()
	# Sin nada que traer, espera en su puesto y dice por qué
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) != g: st.piles[i].n = 0
	d = Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "puesto")

## El bucle entero: el despensero lleva, el granero recibe y la comida cuadra.
func test_en_el_bucle_sin_perder_una_racion() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(22, 0, 0))   # junto al campamento (Storage.CAMP_HAUL_M, 7-dic)
	var pp := People.new()
	var keeper := _adult(pp, Vector3(3, 0, 0))
	keeper.job = g
	s.get_site(g)["auto"] = false   # el puesto, fijado por el jugador (el automático deja KEEP_FREE peones: con un solo adulto, ninguno)
	s.get_site(g)["cupo"] = 1
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var before := st.total()
	for f in 9000:   # 5 minutos de juego
		sim.step(1.0 / 30.0)
		if Storage.stored(st, g) >= Storage.CARRY * 2: break
	assert_gte(Storage.stored(st, g), Storage.CARRY * 2, "llevó dos viajes")
	var hands := 0
	for p in pp.all(): if Stocks.is_food(p.carry): hands += p.carry_n
	assert_eq(st.total() + hands + st.eaten_total() + st.spoiled_total(), before, "ni se pierde ni se crea")
	assert_lte(s.store_coming(g), Barrows.load_for(Storage.CARRY), "en camino, a lo sumo su viaje")
	# Interrumpido (con lo que traiga en la mano), lo en camino se suelta y la comida vuelve a una pila
	for p in pp.all(): sim.interrupt(p)
	assert_eq(s.store_coming(g), 0, "interrumpido, ya no viene")
	assert_eq(st.total() + st.eaten_total() + st.spoiled_total(), before, "y lo que traía volvió a una pila")

## El vecino del granero llena su despensa ahí, no en el campamento.
func test_el_vecino_llena_la_despensa_en_el_granero() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var g := _granary(s, st, Vector3(200, 0, 0))
	for k in ["galleta", "pescado", "queso", "manzanas"]: st.piles[_pile_of(st, g, k)].n = 10
	var hut := _built(s, "choza", Vector3(210, 0, 12))
	var pp := People.new()
	var p := _adult(pp, Vector3(208, 0, 10))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza"}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "despensa")
	assert_eq(int(st.piles[d.plan[1].pila].get("obra", -1)), g, "del granero, a unos metros, y no del campamento a 200")

## Lo que dice la ficha del granero y del almacén (puro, 5.35).
func test_lo_que_dice_el_panel() -> void:
	assert_true(SiteCard.store_note("granero", 0, 0, "").begins_with("Sin despenseros"), "sin gente: que se sepa")
	assert_true(SiteCard.store_note("almacen", 0, 0, "").begins_with("Sin almaceneros"))
	assert_eq(SiteCard.store_note("almacen", 2, 6, ""), "Los almaceneros traen 6 más desde los talleres.")
	assert_eq(SiteCard.store_note("granero", 2, 0, "está lleno (200 de 200)"), "Los despenseros esperan: está lleno (200 de 200).")
	assert_true(SiteCard.store_note("granero", 1, 0, "").contains("van a buscar"))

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

## La carne de la cabaña a 57 m se come al lado de la cabaña, no caminando al campamento (la auditoría del 7-dic).
func test_lo_de_una_pila_lejos_se_come_al_lado() -> void:
	assert_false(Decider.eats_at_camp(Vector3(57, 0, 0), Vector3.ZERO), "a 57 m: al lado de la pila")
	assert_true(Decider.eats_at_camp(Vector3(20, 0, 0), Vector3.ZERO), "las del campamento, en el campamento")

## En primavera y verano nadie se muda a una casa mucho más lejos de su trabajo que su carpa; en otoño e invierno,
## a cualquiera (el calor salva vidas; sin límite desde el 7-dic). La auditoría del 7-dic: los recolectores se mudaban a la choza del pescador, a 100 m.
func test_en_verano_la_casa_lejos_no() -> void:
	assert_eq(Homes.reach_for(0), PeopleBalance.HOME_REACH_WARM)
	assert_eq(Homes.reach_for(1), PeopleBalance.HOME_REACH_WARM)
	assert_eq(Homes.reach_for(2), INF, "en otoño, cualquier casa es mejor que la carpa")
	assert_eq(Homes.reach_for(3), INF, "en invierno, también")
