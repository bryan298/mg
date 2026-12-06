extends GutTest
## La velocidad no cambia lo que pasa (regla 11 de docs/ARQUITECTURA.md). El 5-dic el mismo código dio 21
## muertos a ×30 y 39 a ×120: el camino que se pide en un cuadro llega en el siguiente, y esa espera se
## contaba en CUADROS (a ×120 un cuadro son 4 s de juego). Ahora lo que esperó se le devuelve al plan.

## Diez idas y vueltas con la fila de caminos de verdad (sin sync_paths), con cuadros de `frame_s`
## segundos de juego. Devuelve los segundos de juego que tardó.
func _trips(frame_s: float) -> float:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var pp := People.new()
	var a := pp.add(Person.new())
	a.born = Person.born_for(30.0, 10.0)
	a.position = Vector3(20, 5, 20)
	a.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = false   # la fila de verdad
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	var plan: Array = []
	for k in 10:
		plan.append(Plan.go_to(Vector3(20 + (12 if k % 2 == 0 else 0), 5, 20), "va"))
		plan.append(Plan.wait(0.5, "espera"))
	plan.append(Plan.wait(9999.0, "fin"))
	a.plan = plan
	a.step = 0
	var t := 0.0
	while t < 600.0 and String(a.current_step().get("que", "")) != "fin":
		sim.step(frame_s)
		Clock.hour = 9.0 + t / 3600.0   # que no pase el día
		t += frame_s
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return t

func test_la_velocidad_no_cambia_lo_que_tarda() -> void:
	var slow := _trips(0.1)    # ×3 a 30 cuadros por segundo
	var fast := _trips(4.0)    # ×120
	assert_lt(slow, 600.0, "terminó")
	assert_almost_eq(fast, slow, 8.0, "a ×120 tarda lo mismo que despacio (%.1f s contra %.1f s)" % [fast, slow])

## Agotado a la medianoche, con cuadros largos (×120): se despierta de mañana, descansado, como con cuadros
## cortos (en el lote del 5-dic, con cuatro sondas a la vez, dos recolectores seguían durmiendo a las 15).
func _wake_hour(frame_s: float) -> float:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 0.0
	var flat := TerrainData.new(40, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var pp := People.new()
	var a := pp.add(Person.new())
	a.born = Person.born_for(30.0, 10.0)
	a.position = Vector3(20, 5, 20)
	a.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 0.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = false
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.tents = [Vector3(20, 5, 20)]
	sim.water = [{"uso": Vector3(24, 5, 20), "mira": Vector3(25, 5, 20), "nombre": "del pozo"}]
	add_child_autofree(sim)
	a.plan = [Plan.sleep("duerme en su carpa")]
	a.step = 0
	var woke := -1.0
	var guard := 0
	while guard < 20000 and Clock.hour < 20.0:
		guard += 1
		sim.step(frame_s)
		Clock.hour += frame_s / GameClock.seconds_per_hour(Clock.hour)
		if String(a.current_step().get("k", "")) != "dormir":
			woke = Clock.hour
			break
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return woke

func test_agotado_se_despierta_igual_con_cuadros_largos() -> void:
	var slow := _wake_hour(0.1)
	var fast := _wake_hour(4.0)
	assert_between(slow, 6.0, 11.0, "despacio se levanta de mañana (%.1f h)" % slow)
	assert_almost_eq(fast, slow, 1.0, "con cuadros largos, igual (%.1f h contra %.1f h)" % [fast, slow])


## Interrumpido mientras esperaba su camino, la espera se olvida: un pedido nuevo horas después no cobra
## tiempo regalado (el revisor: el sello viejo quedaba y regalaba hasta 12 s de plan en cada interrupción).
func test_interrumpido_mientras_espera_no_cobra_tiempo_viejo() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var pp := People.new()
	var a := pp.add(Person.new())
	a.born = Person.born_for(30.0, 10.0)
	a.position = Vector3(20, 5, 20)
	a.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = false
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	a.plan = [Plan.go_to(Vector3(40, 5, 20), "va"), Plan.wait(9999.0, "fin")]
	a.step = 0
	sim._ask_path(a, a.current_step())
	assert_true(sim._asked_at.has(a.id), "pidió su camino")
	sim.interrupt(a)
	assert_false(sim._asked_at.has(a.id), "interrumpido: la espera se olvida")
	assert_false(sim._path_credit.has(a.id), "y no le queda tiempo por cobrar")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
