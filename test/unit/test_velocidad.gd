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
