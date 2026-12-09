extends GutTest
## Las fases 4, 5 y 6 de la auditoría de Gemini (8-dic, revision_gemini_fase_4.md, _5.md y _6.md): guardar y cargar,
## la economía y el cementerio. Cada prueba fija un hallazgo verificado y arreglado; las de la fase 4 hacen ida y vuelta
## por JSON, como una partida guardada.

func _round(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Las pilas del campamento (una por comida y por cosa) alrededor de `center`; `fill`: tipo → cuántas.
func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size():
		st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
		st.piles[i].inicial = int(st.piles[i].n)
	return st

func _camp_pile(st: Stocks, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) < 0 and String(st.piles[i].tipo) == kind: return i
	return -1

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

# ── Fase 4: guardar y cargar ─────────────────────────────────────────────────

## 1. Con la malla sin hornear (people_sim.running falso) el bote no se pierde; con la malla, sale de donde iba.
func test_la_familia_en_camino_espera_la_malla() -> void:
	var keep := [Clock.day, Clock.hour, Clock.running]
	Clock.day = 10
	Clock.hour = 9.5   # el bote salió a las 8:45: lleva 15 de sus 25 s
	Clock.running = true
	var run := ArrivalsRun.new()
	run.arrivals = Arrivals.new()
	run.arrivals.pending = {"day": 10, "size": 3, "seed": 7}
	run.terrain = TerrainData.new(40, 2.0)
	var sim := PeopleSim.new()
	sim.query = func(_a: Vector3, _b: Vector3) -> PackedVector3Array: return PackedVector3Array()   # la malla todavía no llega
	run.people_sim = sim
	run.boats_view = ArrivalBoatView.new()
	run.add_child(run.boats_view)
	add_child_autofree(run)
	run._process(0.016)
	assert_false(run.arrivals.pending.is_empty(), "sin la malla, la familia sigue en camino")
	assert_false(run.boats_view.sailing())
	sim.running = true
	run._landing = {"sea": Vector3(0, 0, -45), "beach": Vector3(0, 0, 0), "yaw": 0.0}
	run._landing_done = true
	run._process(0.016)
	assert_true(run.boats_view.sailing(), "con la malla, sale")
	assert_almost_eq(run.boats_view._dur, Arrivals.SAIL_S - 15.0, 0.01, "lo que le faltaba")
	assert_true(run.boats_view._from.distance_to(Vector3(0, 0, -45)) > 20.0, "de donde iba, no de mar adentro")
	sim.free()
	Clock.day = keep[0]
	Clock.hour = keep[1]
	Clock.running = keep[2]

## 5. Lo que venía en camino a una obra se rearma de los planes al cargar: no vuelven a faltar los que ya traían.
func test_lo_que_venia_a_la_obra_se_rearma() -> void:
	var s := Sites.new()
	var obra := s.place("choza", Vector3(20, 0, 0))
	var want := int(Sites.asks_of(s.get_site(obra)).madera)
	var st := _stocks(Vector3.ZERO, {"madera": 30})
	var wood := _camp_pile(st, "madera")
	var pp := People.new()
	var a := _adult(pp, Vector3(10, 0, 0))   # ya lo lleva en la mano
	a.carry = "madera"
	a.carry_n = 2
	a.plan = [Plan.go_to(Vector3(20, 0, 0), "lleva"), Plan.hand_over(obra, Vector3(20, 0, 0), "deja")]
	var b := _adult(pp, Vector3(0, 0, 0))   # va a buscarlo a la pila
	b.plan = [Plan.go_to(Vector3(4, 0, 0), "va"), Plan.take(wood, Vector3(5, 0, 0), "carga", 3), Plan.go_to(Vector3(20, 0, 0), "lleva"), Plan.hand_over(obra, Vector3(20, 0, 0), "deja")]
	for p in [a, b]:
		p.plan = Plan.sanitize(JSON.parse_string(JSON.stringify(p.plan)))
		p.step = 0
	var back := Sites.new()
	back.load_state(_round(s.save_state()))
	assert_eq(back.missing(obra, "madera"), want, "sin rearmar: vuelven a faltar todos (el hallazgo)")
	back.restore_hauls(pp, st)
	assert_eq(back.missing(obra, "madera"), want - 5, "los 2 en la mano y los 3 que va a cargar")
	back.release(a.id)
	assert_eq(back.missing(obra, "madera"), want - 3, "y se suelta como cualquier reserva")

## 8. La campana sonando: quién corría a tocarla y desde cuándo suena vuelven al cargar.
func test_la_campana_recuerda_al_que_la_toca() -> void:
	var s := Sites.new()
	var bell := _built(s, "campana", Vector3(5, 0, 5))
	s.set_ringing(bell, true)
	var since := float(s.get_site(bell).suena_desde)
	s.get_site(bell)["tocador"] = 7
	var back := Sites.new()
	back.load_state(_round(s.save_state()))
	assert_eq(int(back.get_site(bell).get("tocador", -1)), 7, "el que tira de la soga")
	assert_almost_eq(float(back.get_site(bell).get("suena_desde", -1.0)), since, 0.01, "desde cuándo suena")
	s.get_site(bell)["tocada"] = true
	var done := Sites.new()
	done.load_state(_round(s.save_state()))
	assert_eq(int(done.get_site(bell).get("tocador", -1)), -1, "ya tocada: nadie")

## 9. Las gavillas podridas del día siguen en el aviso de la noche después de cargar.
func test_las_gavillas_podridas_no_se_olvidan() -> void:
	var st := _stocks(Vector3.ZERO, {"gavilla": 40})
	st.rot(24.0 * 6.0, 25.0, 1.0)
	assert_true(st.spoiled_items.has("gavilla"), "se pudrieron algunas")
	var back := _stocks(Vector3.ZERO, {})
	back.load_state(_round(st.save_state()))
	var news := back.take_rot_news()
	assert_eq(int(news.get("gavilla", 0)), int(st.spoiled_items.gavilla), "las del aviso")

# ── Fase 5: la economía ──────────────────────────────────────────────────────

## 1. Lo que vuelve de la mano sin ninguna pila abierta de su tipo no se vuelve galleta: queda aparte, se guarda y entra
## en la primera pila de su tipo que se abra.
func test_los_huevos_no_se_vuelven_galletas() -> void:
	var st := _stocks(Vector3.ZERO, {"galleta": 85})
	var biscuit := _camp_pile(st, "galleta")
	var egg := st.add_pile("huevos", Transform3D(Basis(), Vector3(30, 0, 0)), Vector3(29, 0, 0), 40)
	st.piles[egg]["cerrada"] = true   # el gallinero demolido
	if _camp_pile(st, "huevos") >= 0: st.piles[_camp_pile(st, "huevos")]["cerrada"] = true
	st.put_back("huevos", 3, Vector3.ZERO)
	st.put_back("huevos", 1)
	assert_eq(int(st.piles[biscuit].n), 85, "las galletas no cambian")
	assert_eq(int(st.loose.get("huevos", 0)), 4, "los huevos, aparte")
	var back := _stocks(Vector3.ZERO, {"galleta": 85})
	back.piles[_camp_pile(back, "huevos")]["cerrada"] = true   # en el juego no hay pila de huevos en el campamento
	back.load_state(_round(st.save_state()))
	assert_eq(int(back.loose.get("huevos", 0)), 4, "se guardan")
	var again := back.add_pile("huevos", Transform3D(Basis(), Vector3(50, 0, 0)), Vector3(49, 0, 0), 41)
	assert_eq(int(back.piles[again].n), 4, "el gallinero nuevo los recibe")
	assert_true(back.loose.is_empty())
	st.put_back("galleta", 2, Vector3.ZERO)
	assert_eq(int(st.piles[biscuit].n), 87, "con pila de su tipo, a esa")

## 3. La ración y el trago que reservó otro de la casa no se los lleva el que saca sin reserva.
func test_la_racion_reservada_de_otro_no_se_toca() -> void:
	var s := Sites.new()
	var home := _built(s, "choza", Vector3(10, 0, 0))
	assert_eq(s.store_food(home, "nabo", 2), 2)
	assert_true(s.reserve_pantry(home, "nabo", 1))
	assert_true(s.reserve_pantry(home, "nabo", 2))
	assert_true(s.take_food(home, "nabo", 1), "la suya")
	assert_false(s.take_food(home, "nabo", 1), "la segunda era de otro")
	assert_true(s.take_food(home, "nabo", 2), "el otro encuentra la suya")
	assert_eq(s.store_water(home, 2), 2)
	assert_true(s.reserve_water(home, 1))
	assert_true(s.reserve_water(home, 2))
	assert_true(s.take_water_from(home, 1) >= 0)
	assert_eq(s.take_water_from(home, 1), -1, "el trago de otro, no")
	assert_true(s.take_water_from(home, 2) >= 0)
	assert_eq(s.store_food(home, "habas", 1), 1)
	assert_true(s.take_food(home, "habas", 3), "sin reservas de nadie, se saca igual")

## 4. Lo del campamento, hasta CAMP_FILL del granero contando lo que viene en camino.
func test_el_granero_no_se_llena_de_galletas() -> void:
	var s := Sites.new()
	var st := _stocks(Vector3.ZERO, {"galleta": 80})
	var g := _built(s, "granero", Vector3(2, 0, 2))
	for e in Sites.yard_piles(s.get_site(g)): st.add_pile(e[0], e[1], e[2], g, e[3], Storage.cap_of(s.get_site(g)))
	var limit := int(float(Storage.cap_of(s.get_site(g))) * Storage.CAMP_FILL)
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == g and String(st.piles[i].tipo) == "galleta": st.piles[i].n = limit - 2
	var h1 := Storage.next_haul(s.get_site(g), st, s, 24)
	assert_false(h1.is_empty())
	assert_eq(int(h1.n), 2, "hasta el límite del campamento")
	s.expect_granary(g, String(h1.tipo), int(h1.n), 1)
	assert_true(Storage.next_haul(s.get_site(g), st, s, 24).is_empty(), "con lo que viene, ya está: el segundo no trae más")

## 5. Sin reserva, la obra recibe lo que le falta y lo de más vuelve; lo que esperan otros, no.
func test_la_obra_recibe_lo_que_entra() -> void:
	var s := Sites.new()
	var obra := s.place("choza", Vector3(20, 0, 0))
	var want := int(Sites.asks_of(s.get_site(obra)).madera)
	assert_true(s.reserve_haul(obra, "madera", 1, want - 2))
	assert_true(s.deliver(obra, "madera", want - 2, 1))
	assert_true(s.deliver(obra, "madera", 4, 99), "sin reserva y con 2 de más")
	assert_eq(s.last_taken, 2, "deja los 2 que faltaban")
	var s2 := Sites.new()
	var o2 := s2.place("choza", Vector3(20, 0, 0))
	assert_true(s2.reserve_haul(o2, "madera", 1, want - 2))
	assert_true(s2.deliver(o2, "madera", want - 2, 1))
	assert_true(s2.reserve_haul(o2, "madera", 2, 2))   # otro trae los 2 que faltan
	assert_false(s2.deliver(o2, "madera", 4, 99), "lo que viene otro no se lo quita")

## 6. La ropa que el mercader de paños lleva (o va a buscar) cuenta para su puesto.
func test_la_ropa_en_camino_cuenta_para_el_puesto() -> void:
	var main_script := load("res://src/main/main.gd")
	var st := _stocks(Vector3.ZERO, {"abrigo": 5})
	var stall := {"id": 50, "rubro": "panos", "pos": Vector3(30, 0, 0)}
	var mine := st.add_pile("abrigo", Transform3D(Basis(), Vector3(30, 0, 0)), Vector3(29, 0, 0), 50)
	var pp := People.new()
	var a := _adult(pp, Vector3(20, 0, 0))
	a.job = 50
	a.carry = "abrigo"
	a.carry_n = 2
	a.plan = [Plan.go_to(Vector3(29, 0, 0), "lleva"), Plan.drop(Vector3(30, 0, 0), "acomoda", mine)]
	a.step = 0
	assert_eq(int(main_script.clothes_coming(stall, pp, st)), 2, "la que lleva en la mano")
	var b := _adult(pp, Vector3(0, 0, 0))
	b.job = 50
	b.plan = [Plan.go_to(Vector3(5, 0, 0), "va"), Plan.take(_camp_pile(st, "abrigo"), Vector3(6, 0, 0), "agarra", 3), Plan.go_to(Vector3(29, 0, 0), "lleva"), Plan.drop(Vector3(30, 0, 0), "acomoda", mine)]
	b.step = 0
	assert_eq(int(main_script.clothes_coming(stall, pp, st)), 5, "y la que va a buscar")
	b.job = 51
	assert_eq(int(main_script.clothes_coming(stall, pp, st)), 2, "la de otro puesto, no")
	stall.rubro = "verduras"
	assert_eq(int(main_script.clothes_coming(stall, pp, st)), 0)

## 8. Un campo con una franja de siembra tomada ya cuenta su semilla: el segundo labrador no empieza otro.
func test_la_semilla_de_la_franja_tomada_cuenta() -> void:
	var fs := Fields.new()
	var near := fs.add(Vector3(10, 0, 0), 0.0, 3, 3)
	var far := fs.add(Vector3(25, 0, 0), 0.0, 3, 3)
	for id in [near, far]: fs.get_field(id).stage = "arado"
	var season := int(PeopleBalance.CROPS["nabo"].siembra)
	var seeds := {"nabo": Farming.seed_need(fs.get_field(near), "nabo")}   # para uno solo
	var farm := {"id": 99, "tipo": "granja", "pos": Vector3.ZERO, "yaw": 0.0}
	var j1 := fs.next_job(farm, Vector3.ZERO, season, seeds)
	assert_eq(int(j1.campo), near)
	assert_eq(String(j1.tarea), "sembrar")
	fs.reserve(int(j1.campo), "sembrar", int(j1.celdas), 1)
	var j2 := fs.next_job(farm, Vector3(25, 0, 0), season, seeds)   # el segundo, al lado del otro campo
	assert_false(not j2.is_empty() and int(j2.campo) == far, "no empieza el otro campo")
	assert_eq(int(j2.get("campo", near)), near, "se suma al empezado")

## 9. Los avisos del almacén no cuentan la ropa de un puesto de paños (no se la lleva).
func test_el_almacen_no_pide_la_ropa_del_puesto() -> void:
	var s := Sites.new()
	var st := _stocks(Vector3(300, 0, 300), {})
	var store := _built(s, "almacen", Vector3.ZERO)
	for e in Sites.yard_piles(s.get_site(store)): st.add_pile(e[0], e[1], e[2], store, e[3], Storage.cap_of(s.get_site(store)))
	var stall := _built(s, "granja", Vector3(150, 0, 0))   # un sitio cualquiera hecho puesto de paños
	s.get_site(stall)["rubro"] = "panos"
	var coat := st.add_pile("abrigo", Transform3D(Basis(), Vector3(150, 0, 0)), Vector3(149, 0, 0), stall)
	st.piles[coat].n = 2
	assert_true(Storage.next_haul(s.get_site(store), st, s).is_empty())
	assert_eq(Storage.skip_why(s.get_site(store), st, s, coat), "otro almacén", "como next_haul")
	assert_false(Storage.wait_why(s.get_site(store), st, s).contains("lejos"), "no recomienda otro almacén por la ropa del puesto")

# ── Fase 6 ───────────────────────────────────────────────────────────────────

## 4. En un cementerio o una fosa marcados para demoler no se abre tumba ni se tira un cuerpo.
func test_no_se_entierra_en_lo_que_se_demuele() -> void:
	var s := Sites.new()
	var yard := _built(s, "cementerio", Vector3(10, 0, 10))
	var pit := _built(s, "fosa", Vector3(30, 0, 10))
	assert_true(s.mark_demolish(yard, true))
	assert_false(s.open_grave(yard, 0, 10), "no abre la tumba")
	assert_eq(Sites.demolish_why_not(s.get_site(yard)), "", "y la demolición no se traba")
	s.mark_demolish(yard, false)
	assert_true(s.open_grave(yard, 0, 10), "desmarcado, sí")
	assert_true(s.mark_demolish(pit, true))
	assert_false(s.throw_in_pit(pit), "ni en la fosa")
