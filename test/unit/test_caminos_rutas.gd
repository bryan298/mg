extends GutTest
## Usar los caminos (13b): la velocidad por tramo (PathWalk.advance_time con factores) y la ruta honesta
## por la red (RoadRoutes.best): por el camino solo si llega antes.

func _road(r: Roads, pts: Array, ends: Array = [], level: int = 0) -> int:
	var path := Roads.curve(pts)
	assert_eq(r.check(path, func(_p): return "", [], [], ends), "", "se puede trazar")
	var id := int(r.add(path, ends).id)
	for t in r.get_road(id).tramos: t.nivel = level
	return id

func test_caminar_por_tiempo_no_depende_del_cuadro() -> void:
	var pts := PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(20, 0, 0)])
	var fac := PackedFloat32Array([1.0, 1.0, 1.25])
	var once := PathWalk.new(pts, fac)
	once.advance_time(12.0, 1.0)
	var bits := PathWalk.new(pts, fac)
	for i in 120: bits.advance_time(0.1, 1.0)
	assert_almost_eq(once.position.x, bits.position.x, 0.001, "de una vez o de a pedacitos, el mismo lugar")
	assert_almost_eq(once.position.x, 12.5, 0.001, "10 m a 1 m/s y 2 s a 1,25 m/s")
	var plain := PathWalk.new(pts)
	assert_almost_eq(plain.advance_time(25.0, 1.0), 5.0, 0.001, "sin factores, 20 m en 20 s: sobran 5")
	var road := PathWalk.new(pts, fac)
	assert_almost_eq(road.advance_time(25.0, 1.0), 7.0, 0.001, "con el segundo pedazo de tierra, 18 s: sobran 7")

func test_por_el_camino_si_llega_antes() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(200, 0, 0)])
	var a := Vector3(5, 0, 3)
	var b := Vector3(195, 0, 3)
	var route := RoadRoutes.best(r, a, b, 1.0)
	assert_false(route.is_empty(), "190 m a lo largo del camino: por el camino")
	assert_lt(float(route.tiempo), float(route.directo) * 0.85, "y llega bastante antes (%.0f s contra %.0f)" % [float(route.tiempo), float(route.directo)])
	assert_lt(Vector2(route.entrada.x - 5, route.entrada.z).length(), 0.5, "entra frente a donde está")
	assert_lt(Vector2(route.salida.x - 195, route.salida.z).length(), 0.5, "y sale frente a donde va")
	var pts: PackedVector3Array = route.puntos
	var fac: PackedFloat32Array = route.factores
	assert_eq(pts.size(), fac.size())
	assert_almost_eq(fac[pts.size() / 2], RoadRoutes.factor(0), 0.001, "sobre la tierra, +25 %")

func test_planeado_no_sirve() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(200, 0, 0)], [], -1)
	assert_true(RoadRoutes.best(r, Vector3(5, 0, 3), Vector3(195, 0, 3), 1.0).is_empty(), "un camino sin apisonar es pasto: derecho")

func test_de_costado_va_derecho() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(200, 0, 0)])
	assert_true(RoadRoutes.best(r, Vector3(100, 0, 50), Vector3(100, 0, -50), 1.0).is_empty(), "cruzarlo no es ir por él")
	assert_true(RoadRoutes.best(r, Vector3(100, 0, 40), Vector3(140, 0, 40), 1.0).is_empty(), "a 40 m del camino, ir y volver no conviene")

func test_por_la_red_pasa_por_el_cruce() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(200, 0, 0)], [], 2)   # empedrado: +60 %
	var to := r.snap(Vector3(100, 0, 1))
	_road(r, [Vector3(100, 0, 150), to.pos], [{}, to], 2)
	var route := RoadRoutes.best(r, Vector3(5, 0, 2), Vector3(100, 0, 148), 1.0)
	assert_false(route.is_empty(), "por el camino empedrado y doblando en el cruce le gana a cortar campo")
	var pts: PackedVector3Array = route.puntos
	var passed := false
	for q in pts:
		if Vector2(q.x - 100, q.z).length() < 0.6: passed = true
	assert_true(passed, "pasa por el cruce")
	assert_gt(pts[pts.size() - 1].z, 140.0, "y sale arriba, cerca del destino")
	var dirt := Roads.new()
	_road(dirt, [Vector3(0, 0, 0), Vector3(200, 0, 0)])
	var to2 := dirt.snap(Vector3(100, 0, 1))
	_road(dirt, [Vector3(100, 0, 150), to2.pos], [{}, to2])
	assert_true(RoadRoutes.best(dirt, Vector3(5, 0, 2), Vector3(100, 0, 148), 1.0).is_empty(), "de tierra (+25 %), el rodeo por el cruce no conviene: corta campo")

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## En la simulación: el mismo viaje, con el camino hecho, llega antes (y lo cuenta como por el camino).
func test_llega_antes_por_el_camino() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var times: Array = []
	for with_road in [false, true]:
		var r := Roads.new()
		if with_road: _road(r, [Vector3(10, 0, 50), Vector3(190, 0, 50)])
		var pp := People.new()
		var a := pp.add(_person(Vector3(15, 0, 53)))
		var sim := PeopleSim.new()
		sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, y])
		sim.sync_paths = true
		sim.setup(pp, null, RID(), Vector3.ZERO)
		sim.roads = r
		add_child_autofree(sim)
		a.plan = [Plan.go_to(Vector3(185, 0, 53), "va lejos"), Plan.wait(50.0, "espera")]
		a.step = 0
		var t := 0.0
		for i in 3000:
			sim.step(0.1)
			t += 0.1
			if a.current_step().get("k") == "esperar": break
		times.append(t)
		if with_road: assert_eq(int(sim.stats.get("por_camino", 0)), 1, "fue por el camino")
	assert_lt(float(times[1]), float(times[0]) * 0.9, "por el camino llega antes: %.1f s contra %.1f (la tierra rinde 1,25: unos 0,8)" % [float(times[1]), float(times[0])])
	assert_lt(float(times[0]), 290.0, "y los dos llegaron (no cortó el tope)")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Con la fila de verdad (asíncrona, como en el juego): un viaje por el camino son dos pedidos; `query`
## decide qué devuelve la navegación para cada uno. Devuelve la persona, la simulación y los segundos.
func _async_trip(query: Callable, steps: int = 3000) -> Array:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var r := Roads.new()
	_road(r, [Vector3(10, 0, 50), Vector3(190, 0, 50)])
	var pp := People.new()
	var a := pp.add(_person(Vector3(15, 0, 58)))   # a 8 m del camino (y el destino también): un tramo cortado no cae en la tolerancia de llegar
	var sim := PeopleSim.new()
	sim.query = query
	sim.sync_paths = false
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.roads = r
	add_child_autofree(sim)
	a.plan = [Plan.go_to(Vector3(185, 0, 58), "va lejos"), Plan.wait(50.0, "espera")]
	a.step = 0
	var t := 0.0
	for i in steps:
		sim.step(0.1)
		t += 0.1
		if a.current_step().get("k") == "esperar": break
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return [a, sim, t]

func _straight(x: Vector3, y: Vector3) -> PackedVector3Array:
	return PackedVector3Array([x, y])

func test_en_la_fila_va_por_el_camino() -> void:
	var out := _async_trip(_straight)
	var sim: PeopleSim = out[1]
	assert_eq(String(out[0].current_step().get("k")), "esperar", "llegó")
	assert_eq(int(sim.stats.get("por_camino", 0)), 1, "por el camino, con los dos pedidos de la fila")
	assert_eq(int(sim.stats.get("camino_descartado", 0)), 0)
	assert_true(sim._routes.is_empty(), "no queda nada colgado")

func test_la_espera_de_los_dos_pedidos_se_cuenta_una_vez() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var r := Roads.new()
	_road(r, [Vector3(10, 0, 50), Vector3(190, 0, 50)])
	var pp := People.new()
	var a := pp.add(_person(Vector3(15, 0, 53)))
	var sim := PeopleSim.new()
	sim.query = _straight
	sim.sync_paths = false
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.roads = r
	add_child_autofree(sim)
	a.plan = [Plan.go_to(Vector3(185, 0, 53), "va lejos")]
	a.step = 0
	sim.step(0.1)   # pide el primero
	var asked: float = sim._asked_at.get(a.id, -1.0)
	assert_gt(asked, -1.0, "esperando el primero")
	sim.step(0.1)   # llegó el primero, pidió el segundo
	assert_eq(int(sim._routes.get(a.id, {}).get("etapa", 0)), 2, "esperando el segundo")
	assert_almost_eq(float(sim._asked_at.get(a.id, -1.0)), asked, 0.0001, "la espera sigue contando desde el primer pedido (el crédito, entero y una vez)")
	sim.step(0.1)
	assert_true(sim._walks.has(a.id), "camina")
	assert_false(sim._asked_at.has(a.id), "y la espera se cerró")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_si_la_entrada_no_se_alcanza_va_derecho() -> void:
	var q := func(x: Vector3, y: Vector3) -> PackedVector3Array:
		if absf(y.z - 50.0) < 0.1 and absf(x.z - 50.0) > 0.1: return PackedVector3Array([x, x.lerp(y, 0.3)])   # hasta la entrada (sobre el camino): no llega
		return PackedVector3Array([x, y])
	var out := _async_trip(q)
	var sim: PeopleSim = out[1]
	assert_eq(String(out[0].current_step().get("k")), "esperar", "llegó igual")
	assert_eq(int(sim.stats.get("por_camino", 0)), 0, "derecho")
	assert_eq(int(sim.stats.get("camino_descartado", 0)), 1, "y lo cuenta")

func test_si_llegar_a_la_entrada_es_un_rodeo_va_derecho() -> void:
	var q := func(x: Vector3, y: Vector3) -> PackedVector3Array:
		if absf(y.z - 50.0) < 0.1 and absf(x.z - 50.0) > 0.1: return PackedVector3Array([x, x + Vector3(0, 0, -150), y + Vector3(0, 0, -150), y])   # un lago en el medio: 300 m de vuelta
		return PackedVector3Array([x, y])
	var out := _async_trip(q)
	var sim: PeopleSim = out[1]
	assert_eq(int(sim.stats.get("por_camino", 0)), 0, "la línea recta decía camino, el rodeo de verdad no: derecho")
	assert_eq(int(sim.stats.get("camino_descartado", 0)), 1)

func test_si_la_salida_no_llega_va_derecho() -> void:
	var q := func(x: Vector3, y: Vector3) -> PackedVector3Array:
		if absf(x.z - 50.0) < 0.1 and absf(y.z - 50.0) > 0.1: return PackedVector3Array([x, x.lerp(y, 0.5)])   # desde la salida: no llega
		return PackedVector3Array([x, y])
	var out := _async_trip(q)
	var sim: PeopleSim = out[1]
	assert_eq(String(out[0].current_step().get("k")), "esperar", "llegó derecho, sin contarlo como un destino al que no se llega")
	assert_eq(int(sim.stats.get("por_camino", 0)), 0)
	assert_eq(int(sim.stats.get("camino_descartado", 0)), 1)

func test_interrumpido_entre_los_dos_pedidos() -> void:
	var r := Roads.new()
	_road(r, [Vector3(10, 0, 50), Vector3(190, 0, 50)])
	var pp := People.new()
	var a := pp.add(_person(Vector3(15, 0, 53)))
	var sim := PeopleSim.new()
	sim.query = _straight
	sim.sync_paths = false
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.roads = r
	add_child_autofree(sim)
	a.plan = [Plan.go_to(Vector3(185, 0, 53), "va lejos")]
	a.step = 0
	sim.step(0.1)
	assert_true(sim._routes.has(a.id), "pidió el primero")
	sim.interrupt(a)
	assert_false(sim._routes.has(a.id), "interrumpido: no queda el viaje colgado")

func test_un_planeado_mas_cerca_no_tapa_al_hecho() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(200, 0, 0)], [], -1)   # planeado, a 3 m
	_road(r, [Vector3(0, 0, 20), Vector3(200, 0, 20)], [], 0)  # hecho, a 17 m
	var e := RoadRoutes.nearest_entry(r, Vector3(50, 0, 3))
	assert_almost_eq(float(e.pos.z), 20.0, 0.01, "entra por el hecho")

func test_todavia_conviene() -> void:
	assert_true(RoadRoutes.still_worth(2.0, 100.0, 2.0, 130.0, 1.0), "104 s contra 130: sí")
	assert_false(RoadRoutes.still_worth(40.0, 100.0, 2.0, 130.0, 1.0), "con un rodeo de 40 m para entrar, 142 contra 130: no")

func test_si_el_camino_mas_cerca_no_lleva_prueba_otro() -> void:
	# 13d: el jugador emulado trazaba caminos sueltos desde el borde del campamento; para cada viaje se miraba
	# solo el más cerca del origen y, si ese no llegaba al destino, la gente iba derecho (2 viajes en 16 días)
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 2), Vector3(0, 0, 60)])        # el más cerca de A, para otro lado
	var good := _road(r, [Vector3(4, 0, 0), Vector3(200, 0, 0)])   # un poco más lejos, y llega
	var a := Vector3(1, 0, 0)
	var b := Vector3(196, 0, 3)
	assert_eq(int(RoadRoutes.nearest_entry(r, a).camino), int(r.roads[0].id), "el más cerca de A es el que no lleva")
	var route := RoadRoutes.best(r, a, b, 1.0)
	assert_false(route.is_empty(), "igual va por el camino que llega")
	assert_lt(float(route.tiempo), float(route.directo), "y llega antes")
	assert_lt(Vector2(route.entrada.x - 4, route.entrada.z).length(), 1.0, "entra por el que llega")
	assert_eq(int(RoadRoutes.nearest_entries(r, a, 3).size()), 2)
	assert_gt(good, 0)
