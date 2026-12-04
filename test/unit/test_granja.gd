extends GutTest
## La siembra en la simulación (docs/SIEMBRA.md): la granja y sus labradores, el cupo que sigue a la
## estación, los campos de su área de a franjas, la semilla que se gasta y se aparta, la cosecha que
## va a la granja sin perder nada, y la trilla del trigo.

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
		if Stocks.catalog(kind).get("campamento", true) == false: continue
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	return st

func _farm(s: Sites, st: Stocks, at: Vector3) -> int:
	var id := _built(s, "granja", at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own_pile(st: Stocks, site: int, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == site and st.piles[i].tipo == kind: return i
	return -1

func test_el_cupo_sigue_a_la_estacion() -> void:
	var s := Sites.new()
	var farm := _built(s, "granja", Vector3(0, 0, 0))
	var places := Jobs.workplaces(s)
	assert_eq(int(Jobs.cupos(places, 8, 0)[farm]), 4, "en primavera, los cuatro")
	assert_eq(int(Jobs.cupos(places, 8, 3)[farm]), PeopleBalance.WINTER_FARMERS, "en invierno, solo la trilla")
	s.set_cupo(farm, 3)
	assert_eq(int(Jobs.cupos(Jobs.workplaces(s), 8, 3)[farm]), 3, "lo que fija el jugador no se toca")
	assert_eq(places[0].tipo, "granja", "es comida: va primero")

func test_en_el_decider() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var farm := _farm(s, st, Vector3(30, 0, 0))
	var fs := Fields.new()
	var pp := People.new()
	var p := _adult(pp, Vector3(28, 0, 2))
	p.job = farm
	Clock.day = 2   # primavera
	var ctx := {"hour": 9.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "fields": fs, "day": Clock.day, "air": 15.0, "job": s.get_site(farm)}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay campos en su área" in String(w.plan[1].que), String(w.plan[1].que))
	var id := fs.add(Vector3(45, 0, 0), 0.0, 3, 3)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "campo"])
	assert_eq(String(d.plan[1].tarea), "arar")
	assert_eq(d.reserve_field, [id, "arar", Fields.STRIP_CELLS])
	# Arado y sin semilla: espera y dice cuál falta
	fs.get_field(id).stage = "arado"
	st.seeds["nabo"] = 0.0
	var n := Decider.choose(p, ctx)
	assert_true("falta semilla de nabos" in String(n.plan[1].que), String(n.plan[1].que))
	# Maduro: cosecha y lo lleva a la granja
	var f := fs.get_field(id)
	f.stage = "maduro"
	f.crop = "nabo"
	var h := Decider.choose(p, ctx)
	assert_eq(h.plan.map(func(x): return x.k), ["ir", "campo", "ir", "dejar"])
	# Sin nada en los campos y con gavillas: trilla
	f.stage = "vacio"
	f.rest = true
	st.piles[_own_pile(st, farm, "gavilla")].n = 3
	var t := Decider.choose(p, ctx)
	assert_eq(t.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "trillar"])

func _sim(pp: People, st: Stocks, s: Sites, fs: Fields) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.fields = fs
	add_child_autofree(sim)
	return sim

## Una primavera entera en el bucle: aran, siembran (gastan la semilla), crece, cosechan de a franjas,
## lo llevan a la granja y apartan semilla; ni un nabo se pierde.
func test_una_primavera_en_el_bucle() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var farm := _farm(s, st, Vector3(20, 0, 0))
	s.set_cupo(farm, 2)
	var fs := Fields.new()
	var id := fs.add(Vector3(34, 0, 0), 0.0, 3, 3)
	var f := fs.get_field(id)
	var pp := People.new()
	_adult(pp, Vector3(18, 0, 2))
	_adult(pp, Vector3(19, 0, 3))
	var sim := _sim(pp, st, s, fs)
	Clock.day = 2
	Clock.hour = 8.0
	var seeds0 := st.seed_of("nabo")
	var food0 := st.total()
	for frame in 20000:
		sim.step(1.0 / 30.0)
		if String(f.stage) == "creciendo": break
	assert_eq(String(f.stage), "creciendo", "araron y sembraron")
	assert_almost_eq(st.seed_of("nabo"), seeds0 - Farming.seed_need(f, "nabo"), 0.01, "gastaron la semilla justa")
	# Que crezca (sin esperar seis días de juego)
	f.grown = float(PeopleBalance.CROPS.nabo.dias)
	Farming.grow(f, 0.01, 0, 0.0, 0.0, 0.0, 3.0)
	assert_eq(String(f.stage), "maduro")
	var expected := int(Farming.expected_yield(f, 1.0, 3.0).previsto)
	var seeds1 := st.seed_of("nabo")
	for frame in 30000:
		sim.step(1.0 / 30.0)
		if String(f.stage) == "vacio" and st.piles[_own_pile(st, farm, "nabo")].n > 0:
			var busy := false
			for q in pp.all(): if q.carry == "nabo": busy = true
			if not busy: break
	var in_farm := int(st.piles[_own_pile(st, farm, "nabo")].n)
	var kept := st.seed_of("nabo") - seeds1
	var hands := 0
	for q in pp.all(): if Stocks.is_food(q.carry): hands += q.carry_n
	assert_eq(in_farm + int(round(kept)) + int(st.eaten.get("nabo", 0)) + int(st.spoiled.get("nabo", 0)) + hands, expected, "la cosecha entera: en la granja, apartada y comida")
	assert_gt(kept, 0.0, "apartaron semilla")
	assert_true(f.rest, "el año de este campo terminó: descansa hasta la primavera")
	assert_eq(Farming.planned(f), "habas")
	assert_eq(st.total() + hands + st.eaten_total() + st.spoiled_total(), food0 + st.produced_food(), "nada se crea ni se pierde")

## En invierno, la trilla: la gavilla se vuelve grano en la granja.
func test_la_trilla() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var farm := _farm(s, st, Vector3(20, 0, 0))
	st.piles[_own_pile(st, farm, "gavilla")].n = 3
	s.set_cupo(farm, 1)   # con un adulto solo, el automático lo deja de peón
	var pp := People.new()
	_adult(pp, Vector3(18, 0, 2))
	var sim := _sim(pp, st, s, Fields.new())
	Clock.day = 23   # invierno
	Clock.hour = 9.0
	for frame in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own_pile(st, farm, "grano")].n) >= 2 * PeopleBalance.THRESH_GIVES: break
	assert_gte(int(st.piles[_own_pile(st, farm, "grano")].n), 2 * PeopleBalance.THRESH_GIVES, "trillaron dos gavillas")
	assert_eq(int(st.used.get("gavilla", 0)) * PeopleBalance.THRESH_GIVES, int(st.produced.get("grano", 0)), "cada gavilla, su grano")
	Clock.day = 1

func test_la_semilla_se_guarda() -> void:
	var st := _stocks(Vector3.ZERO)
	assert_almost_eq(st.seed_of("trigo"), float(PeopleBalance.SEEDS_START.trigo), 0.001, "las del naufragio")
	st.take_seed("trigo", 4.0)
	st.add_seed("habas", 2.5)
	assert_almost_eq(st.take_seed("lino", 99.0), float(PeopleBalance.SEEDS_START.lino), 0.001, "no se gasta lo que no hay")
	var back := Stocks.new()
	back.setup([])
	back.load_state(JSON.parse_string(JSON.stringify(st.save_state())))
	assert_almost_eq(back.seed_of("trigo"), float(PeopleBalance.SEEDS_START.trigo) - 4.0, 0.001)
	assert_almost_eq(back.seed_of("habas"), float(PeopleBalance.SEEDS_START.habas) + 2.5, 0.001)
	assert_almost_eq(back.seed_of("lino"), 0.0, 0.001)

## Lo del revisor: un campo al que no se llega (del otro lado del agua) avisa una vez, queda de lado
## y nadie lo trabaja desde la orilla ni se traba.
func test_un_campo_al_que_no_se_llega() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var farm := _farm(s, st, Vector3(10, 0, 0))
	s.set_cupo(farm, 1)
	var fs := Fields.new()
	var id := fs.add(Vector3(50, 0, 0), 0.0, 3, 3)
	var pp := People.new()
	var p := _adult(pp, Vector3(10, 0, 4))
	var sim := _sim(pp, st, s, fs)
	# Un camino que llega a la granja (cerca) pero no al campo (lejos)
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		var to := Vector3(b.x, a.y, b.z)
		return PackedVector3Array([a, to if to.x < 30.0 else a.lerp(to, 0.3)])
	var said := []
	var cb := func(text: String, _kind: String): said.append(text)
	Events.notify.connect(cb)
	Clock.day = 2
	Clock.hour = 9.0
	for f in 2400: sim.step(1.0 / 30.0)
	Events.notify.disconnect(cb)
	assert_eq(said.filter(func(x): return "No llegan al campo" in x).size(), 1, "avisa una sola vez")
	assert_true(fs.blocked(id, sim.now_hours()), "queda de lado")
	assert_almost_eq(float(fs.get_field(id).work), 0.0, 0.001, "nadie lo aró desde la orilla")
	assert_false(p.plan.is_empty() and not p.walking, "no quedó trabado")

## Las gavillas al aire se pudren (más con lluvia); bajo techo, la mitad y sin lluvia. Van en su propia
## cuenta: la de la comida no se toca. Trillarlas las conserva.
func test_las_gavillas_se_pudren() -> void:
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var farm := _farm(s, st, Vector3(20, 0, 0))
	var pile := _own_pile(st, farm, "gavilla")
	st.piles[pile].n = 20
	var dry := st.rot_rate(pile, 15.0, 0.0)
	assert_gt(dry, 0.0, "al aire se pudren")
	assert_gt(st.rot_rate(pile, 15.0, 1.0), dry, "con lluvia, más")
	st.rot(24.0 * 3.0, 15.0, 1.0)   # tres días de lluvia
	assert_lt(int(st.piles[pile].n), 20)
	assert_eq(int(st.spoiled_items.get("gavilla", 0)), 20 - int(st.piles[pile].n), "en su cuenta")
	assert_false(st.spoiled.has("gavilla"), "la de la comida no las cuenta")
	var back := Stocks.new()
	back.setup([])
	back.load_state(JSON.parse_string(JSON.stringify(st.save_state())))
	assert_eq(int(back.spoiled_items.get("gavilla", 0)), int(st.spoiled_items.get("gavilla", 0)), "se guarda")

## Lo del revisor: un edificio sin su modelo todavía (la granja, hasta su arte) no rompe el dibujo.
func test_sin_modelo_no_se_rompe() -> void:
	var view := SitesView.new()
	add_child_autofree(view)
	var holder := Node3D.new()
	view.add_child(holder)
	var n := view._load("no_existe_todavia", holder)
	assert_not_null(n)
	assert_eq(n.get_parent(), holder)
	assert_true(String(n.name).begins_with("SinModelo"))

func test_el_panel_de_la_granja_dice_semillas_y_gavillas() -> void:
	var text := SiteCard.farm_text({"trigo": 3.7, "nabo": 10.0}, 0)
	assert_string_contains(text, "trigo 3")   # se cuenta lo entero: 3,7 semillas no siembran 4
	assert_string_contains(text, "lino 0")    # el cultivo sin semilla también sale
	assert_false(text.contains("Gavillas"), "sin gavillas no se nombran")
	assert_string_contains(SiteCard.farm_text({}, 12), "Gavillas por trillar: 12")

func test_las_pilas_de_la_granja_caen_fuera_de_la_casa() -> void:
	# El modelo (siembra, parte 3): la casa ocupa `solido` centrada; las pilas van afuera, y la era
	# bajo el alero, a la izquierda de la casa.
	var info: Dictionary = Sites.BUILDINGS["granja"]
	var hx: float = float(info.solido[0]) * 0.5
	var hz: float = float(info.solido[1]) * 0.5
	for e in info.pilas:
		var p: Vector3 = e[1]
		assert_true(absf(p.x) > hx or absf(p.z) > hz, "la pila de %s cae dentro de la casa" % e[0])
	assert_true(float(info.era.x) < -hx, "la era va bajo el alero, a la izquierda")
	var models := ["granja", "armazon_granja"]
	for e in info.pilas: models.append("pila_" + String(e[0]))
	for mdl in models:
		assert_true(ResourceLoader.exists(SitesView.MODELS % mdl), "falta el modelo %s" % mdl)
