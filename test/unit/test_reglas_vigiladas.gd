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
