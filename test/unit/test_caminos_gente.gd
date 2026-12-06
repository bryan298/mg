extends GutTest
## Los caminos con la gente (13a): el peón libre apisona lo planeado (después de cosechar, acarrear y
## construir), espera la tala de lo que lo tapa y deja el camino hecho; el que tiene puesto no va.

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

func _ctx(r: Roads, st: Stocks, from: Vector3) -> Dictionary:
	return {"hour": 10.0, "camp": Vector3.ZERO, "from": from, "stocks": st, "water": [], "tent": Vector3(2, 0, 2), "day": 10, "roads": r}

func test_el_peon_libre_va_a_apisonar() -> void:
	var r := Roads.new()
	var id := int(r.add(Roads.curve([Vector3(20, 0, 0), Vector3(40, 0, 0)]), []).id)
	var p := _person(Vector3(30, 0, 5))
	var d: Dictionary = Decider.choose(p, _ctx(r, _stocks(Vector3.ZERO), p.position))
	assert_eq(String(d.why[0][0]), "apisonar", "sin otra cosa, apisona: %s" % str(d.why.slice(0, 3)))
	assert_eq(d.reserve_road, [id, 0] if Vector2(30, 5).distance_to(Vector2(25, 0)) <= Vector2(30, 5).distance_to(Vector2(35, 0)) else [id, 1])
	assert_eq(String(d.plan[-1].k), "apisonar")
	assert_almost_eq(float(d.plan[-1].s), 20.0, 0.01, "diez metros de tierra: veinte segundos")

func test_lo_que_pidio_antes_va_primero() -> void:
	assert_lt(Decider.ROAD_SCORE, Decider.HARVEST_SCORE, "cosechar lo marcado (la tala del camino) va antes")
	assert_lt(Decider.ROAD_SCORE, Decider.HAUL_SCORE)
	assert_lt(Decider.ROAD_SCORE, Decider.BUILD_SCORE)
	assert_gt(Decider.ROAD_SCORE, Decider.GRANARY_SCORE, "pero antes que lo que hace el peón por su cuenta")

func test_tapado_por_un_arbol_no_va() -> void:
	var r := Roads.new()
	r.add(Roads.curve([Vector3(20, 0, 0), Vector3(30, 0, 0)]), [], [[4, Vector3(25, 0, 0), 0.4]])
	var p := _person(Vector3(30, 0, 5))
	var d: Dictionary = Decider.choose(p, _ctx(r, _stocks(Vector3.ZERO), p.position))
	assert_false(d.why.any(func(w): return w[0] == "apisonar"), "el árbol sigue en pie: espera la tala")

func test_el_enfermo_no_apisona() -> void:
	var r := Roads.new()
	r.add(Roads.curve([Vector3(20, 0, 0), Vector3(40, 0, 0)]), [])
	var p := _person(Vector3(30, 0, 5))
	p.sick = Sickness.COLD
	var d: Dictionary = Decider.choose(p, _ctx(r, _stocks(Vector3.ZERO), p.position))
	assert_false(d.why.any(func(w): return w[0] == "apisonar"))

func test_lo_apisonan_entero() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var r := Roads.new()
	var id := int(r.add(Roads.curve([Vector3(30, 5, 40), Vector3(60, 5, 40)]), []).id)
	var pp := People.new()
	var a := pp.add(_person(Vector3(40, 5, 46)))
	var b := pp.add(_person(Vector3(50, 5, 46)))
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.roads = r
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	sim.tents = [Vector3(50, 5, 30), Vector3(52, 5, 30)]
	add_child_autofree(sim)
	var both := false
	for i in 4000:
		sim.step(0.1)
		if a.current_step().get("k") == "apisonar" and b.current_step().get("k") == "apisonar": both = true
		if not r.has_work({}) and r.workers_of(id) == 0: break
	var road := r.get_road(id)
	assert_true(both, "los dos trabajan a la vez, cada uno su tramo")
	assert_eq(road.tramos.map(func(t): return int(t.nivel)), [0, 0, 0], "quedó entero de tierra")
	assert_eq(int(sim.stats.get("tamped", 0)), 3, "un tramo por vez, ninguno dos veces")
	assert_eq(Roads.title_of(road), "Camino de tierra")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
