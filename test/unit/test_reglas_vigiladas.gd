extends GutTest
## Las reglas vigiladas del año emulado (nadie muere de hambre con raciones en las pilas ni de sed con el
## pozo a mano), con los casos que encontró la traza (`traza=1`) del 5 de diciembre.

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-10.0, 0.0, -12.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

## Construyendo una obra larga, con el hambre fuerte deja y va a comer (la traza: la cazadora cazó, cargó y
## carneó una cierva trece horas de juego con la comida y el agua bajando a cero; un plan de trabajo no lo
## cortaba el hambre, solo ir y esperar).
func test_con_hambre_fuerte_deja_el_trabajo_y_va_a_comer() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var id := s.place("granero", Vector3(40, 5, 40))
	var site := s.get_site(id)
	site.llego = s.pide_of(site).duplicate()   # tiene todo: solo falta trabajar
	var pp := People.new()
	var a := pp.add(_person(Vector3(40, 5, 44)))
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	sim.tents = [Vector3(50, 5, 30)]
	add_child_autofree(sim)
	s.reserve_build(id, a.id)
	a.plan = [Plan.build(id, 9999.0, site.pos, "construye el granero")]
	a.step = 0
	for i in 20: sim.step(0.1)
	assert_eq(String(a.current_step().get("k", "")), "construir", "construye")
	a.needs.saciedad = PeopleBalance.URGENT - 3.0
	var ate := false
	for i in 400:
		sim.step(0.1)
		if a.plan.any(func(x): return x.get("k") == "comer"): ate = true
		if ate: break
	assert_true(ate, "dejó la obra y va a comer: %s · por qué %s" % [str(a.current_step()), str(a.why.slice(0, 3))])
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Lo que no se suelta a mitad no lo corta el hambre: con un herido al hombro, sigue.
func test_con_un_herido_al_hombro_no_lo_suelta() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(40, 5, 44)))
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	add_child_autofree(sim)
	a.plan = [Plan.wait(5.0, "espera"), Plan.lay_down(99, -1, "acuesta a alguien")]   # el plan del que lleva un herido
	a.step = 0
	a.needs.saciedad = PeopleBalance.URGENT - 3.0
	assert_false(sim._urgent(a), "con un herido al hombro, el hambre no lo corta")
	a.plan = [Plan.wait(5.0, "espera"), Plan.build(1, 50.0, Vector3.ZERO, "construye")]
	assert_true(sim._urgent(a), "trabajando, sí")
	assert_false(sim._urgent(a), "y no dos veces en la misma hora")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Con hambre fuerte come lo más CERCA, no lo más variado (la traza: una se murió de hambre con 167
## raciones en las pilas yendo cinco horas a buscar bayas, lo que menos había comido).
func test_con_hambre_fuerte_come_lo_mas_cerca() -> void:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := Vector3(5.0 + (140.0 if kind == "bayas" else 0.0), 0.0, -10.0 + k * 1.5)   # las bayas, lejos
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for kind in ["nabo", "galleta", "queso", "pescado", "manzanas"]: st.piles[st.pile_of(kind, Vector3.ZERO)].n = 0
	st.deposit("nabo", 20)
	st.deposit("bayas", 20)
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.meals = ["nabo", "nabo", "nabo", "nabo"]   # comió nabos: la variedad pide bayas
	p.needs = {"saciedad": 50.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var ctx := {"hour": 12.0, "camp": Vector3.ZERO, "from": Vector3.ZERO, "stocks": st, "water": [], "tent": Vector3(2, 0, 2), "day": 10}
	assert_eq(Decider.nearest_food(st, Vector3.ZERO), "nabo")
	var calm: Dictionary = Decider.choose(p, ctx)
	p.needs.saciedad = PeopleBalance.URGENT - 5.0
	var starving: Dictionary = Decider.choose(p, ctx)
	assert_string_contains(str(starving.plan.map(func(x): return x.get("que", ""))), "nabo", "con hambre fuerte, el nabo de al lado: %s" % str(starving.plan.map(func(x): return x.get("que", ""))))
	assert_true(str(calm.plan.map(func(x): return x.get("que", ""))).contains("bayas") or calm.why[0][0] != "comer", "sin apuro, la variedad sigue mandando")

## Con hambre y sed fuertes, primero el trago si el agua queda bastante más cerca que la comida (el año
## emulado del 6-dic: Ilda se murió de sed dos veces yendo a buscar pescado a la choza del pescador, a
## 100 m, con el pozo al lado: el hambre le ganaba a la sed por poco).
func test_con_sed_fuerte_primero_el_agua_si_esta_mas_cerca() -> void:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := Vector3(120.0, 0.0, -10.0 + k * 1.5)   # toda la comida, lejos (la pila del pescador)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size(): st.piles[i].n = 0
	st.deposit("pescado_fresco", 6)
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.needs = {"saciedad": 4.0, "hidratacion": 12.0, "descanso": 100.0, "calor": 100.0}
	var well := {"uso": Vector3(6, 0, 0), "mira": Vector3(7, 0, 0), "nombre": "del pozo"}
	var ctx := {"hour": 12.0, "camp": Vector3.ZERO, "from": Vector3.ZERO, "stocks": st, "water": [well], "tent": Vector3(2, 0, 2), "day": 10}
	var d: Dictionary = Decider.choose(p, ctx)
	assert_eq(String(d.why[0][0]), "beber", "el pozo a 6 m antes que el pescado a 120 m: %s" % str(d.why.slice(0, 3)))
	p.needs.hidratacion = 60.0   # sin sed fuerte, come (el hambre manda)
	assert_eq(String(Decider.choose(p, ctx).why[0][0]), "comer")
	p.needs.hidratacion = 12.0
	ctx["water"] = [{"uso": Vector3(118, 0, 0), "mira": Vector3(119, 0, 0), "nombre": "del pozo"}]   # el agua, tan lejos como la comida: el orden de siempre
	assert_eq(String(Decider.choose(p, ctx).why[0][0]), "comer")
