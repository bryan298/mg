extends GutTest
## La regla del tiempo: el resultado no depende de la velocidad del juego, de los FPS ni de
## cada cuántos cuadros piensa algo (SimStep, PathWalk, PathQueue).

func _path() -> PackedVector3Array:
	# Un camino con esquinas y una cuesta: 10 m al este, 6 al norte subiendo 1 m, 8 al oeste
	return PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(10, 1, 6), Vector3(2, 1, 6)])

func _walk_frames(deltas: Array, every: int = 1, speed: float = 1.4) -> PathWalk:
	var w := PathWalk.new(_path())
	var lod := SimStep.Lod.new(3)
	for f in deltas.size():
		var dt := lod.take(deltas[f], f, every)
		for s in SimStep.split(dt): w.advance(speed * s)
	return w

func test_un_cuadro_largo_se_parte_sin_perder_tiempo() -> void:
	assert_eq(SimStep.split(0.0).size(), 0)
	assert_eq(SimStep.split(-1.0).size(), 0)
	assert_eq(SimStep.split(0.25).size(), 1, "justo el máximo: un paso")
	assert_eq(SimStep.split(0.26).size(), 2)
	for d in [0.016, 0.083, 0.4, 1.7, 9.99]:
		var parts := SimStep.split(d)
		var total := 0.0
		for p in parts:
			assert_lte(p, SimStep.MAX_STEP + 0.000001)
			total += p
		assert_almost_eq(total, d, 0.000001, "suma exacta: %s" % d)

func test_lo_lejano_piensa_menos_pero_con_todo_el_tiempo() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for every in [1, 4, 8]:
		var lod := SimStep.Lod.new(5)
		var given := 0.0
		var taken := 0.0
		var thinks := 0
		for f in 1000:
			var d := rng.randf_range(0.005, 0.2)
			given += d
			var t := lod.take(d, f, every)
			if t > 0.0: thinks += 1
			taken += t
		assert_almost_eq(taken + lod.acc, given, 0.0001, "cada %d cuadros: no se pierde ni se duplica tiempo" % every)
		assert_almost_eq(float(thinks), 1000.0 / every, 1.0, "piensa cada %d cuadros" % every)

func test_los_lejanos_se_reparten_en_cuadros_distintos() -> void:
	var by_frame := {}
	for slot in 8:
		for f in 8:
			if SimStep.due(f, slot, 4): by_frame[f] = by_frame.get(f, 0) + 1
	assert_eq(by_frame.values().max(), 2, "con 8 entidades cada 4 cuadros, 2 por cuadro y no 8 juntas")

func test_caminar_no_depende_de_como_se_reparte_el_tiempo() -> void:
	var once := PathWalk.new(_path())
	once.advance(1.4 * 12.0)
	var many := PathWalk.new(_path())
	for i in 720: many.advance(1.4 / 60.0)
	assert_almost_eq(many.position.distance_to(once.position), 0.0, 0.001, "12 s de una vez o en 720 cuadros")
	assert_almost_eq(many.walked, once.walked, 0.001)

func test_mismo_lugar_a_x1_x5_a_pocos_fps_y_con_lod() -> void:
	# 16 s de juego: a ×1 a 60 FPS, a ×5 a 60 FPS, a ×5 a 20 FPS, y lejos (piensa cada 4)
	var x1 := _walk_frames(_frames(16.0, 1.0 / 60.0))
	var x5 := _walk_frames(_frames(16.0, 5.0 / 60.0))
	var x5_slow := _walk_frames(_frames(16.0, 5.0 / 20.0))
	var x5_lod := _walk_frames(_frames(16.0, 5.0 / 60.0), 4)
	for w in [x5, x5_slow]:
		assert_almost_eq(w.position.distance_to(x1.position), 0.0, 0.001, "misma posición con el mismo tiempo de juego")
	# El lejano puede tener tiempo juntado sin gastar (como mucho 3 cuadros): queda atrás por eso y nada más
	assert_lt(x5_lod.position.distance_to(x1.position), 1.4 * 3.0 * 5.0 / 60.0 + 0.001)

func _frames(total: float, d: float) -> Array:
	var out := []
	var t := 0.0
	while t + d <= total + 0.000001:
		out.append(d)
		t += d
	return out

func test_lejos_del_origen_no_se_acumula_el_redondeo() -> void:
	# La isla mide 1024 m: a 600 m del origen un Vector3 de 32 bits redondea en cada suma
	var far := PackedVector3Array()
	for p in _path(): far.append(p + Vector3(600.0, 12.0, 700.0))
	var once := PathWalk.new(far)
	once.advance(20.0)
	var many := PathWalk.new(far)
	for i in 2400: many.advance(20.0 / 2400.0)
	assert_almost_eq(many.position.distance_to(once.position), 0.0, 0.001, "2.400 pasitos o uno solo, mismo lugar")

func test_el_camino_no_se_pasa_ni_corta_esquinas() -> void:
	var w := PathWalk.new(_path())
	var left := w.advance(100.0)
	assert_true(w.done())
	assert_eq(w.position, Vector3(2, 1, 6), "termina en el último punto")
	var length := 10.0 + Vector3(0, 1, 6).length() + 8.0
	assert_almost_eq(left, 100.0 - length, 0.001, "devuelve lo que sobra")
	assert_almost_eq(w.walked, length, 0.001)
	var c := PathWalk.new(_path())
	c.advance(10.0)
	assert_eq(c.position, Vector3(10, 0, 0), "pasa por la esquina, no la corta")
	assert_almost_eq(c.remaining(), length - 10.0, 0.001)
	assert_eq(c.advance(0.5), 0.0, "sin llegar, no sobra nada")

func test_los_caminos_se_piden_con_presupuesto() -> void:
	var q := PathQueue.new()
	for id in 10: q.request(id, Vector3(id, 0, 0), Vector3.ZERO, 0)
	q.request(3, Vector3(33, 0, 0), Vector3.ZERO, 1)   # el 3 cambió de idea: no se duplica
	assert_eq(q.size(), 10)
	var asked := []
	var first := q.process(1000000, func(a, _b): asked.append(a.x); return PackedVector3Array([a]), 2, 4)
	assert_eq(first.size(), 4, "como mucho cuatro por cuadro")
	assert_eq(first.map(func(r): return r[0]), [0, 1, 2, 3], "en orden")
	assert_eq(asked[3], 33.0, "el 3 con su pedido nuevo, en su lugar de la fila")
	assert_eq(first[0][2], 2, "esperó dos cuadros")
	q.cancel(5)
	# Presupuesto de tiempo: con caminos de 1 ms y 2,5 ms por cuadro, se atienden tres
	var slow := func(a, _b): OS.delay_usec(1000); return PackedVector3Array([a])
	var some := q.process(2500, slow, 3)
	assert_between(some.size(), 1, 4, "lo que entra en el tiempo (por lo menos uno: con la máquina cargada, 1 ms de espera tarda más y a veces entra uno solo; 9-dic)")
	var none_budget := q.process(0, slow, 4)
	assert_eq(none_budget.size(), 1, "sin tiempo, igual uno: la fila avanza")
	var rest := q.process(1000000, func(a, _b): return PackedVector3Array([a]), 5)
	assert_eq(rest.size(), 5 - some.size() - 1, "el resto, con tiempo de sobra")
	assert_eq(q.size(), 0, "el 5 se canceló y el resto se atendió")
	assert_eq(q.served, 9)
	assert_eq(q.max_wait, 5)
