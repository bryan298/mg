extends GutTest
## Los caminos (paso 13a): la curva, los tramos, dónde se puede trazar, los cruces, lo que lo tapa,
## el trabajo de apisonar y el guardado. Todo puro (sin el mundo).

func _flat_ground(_p: Vector3) -> String:
	return ""

func _road(r: Roads, pts: Array, ends: Array = [], trees: Array = [], before: Dictionary = {}) -> int:
	var path := Roads.curve(pts)
	var why := r.check(path, _flat_ground, [], [], ends)
	assert_eq(why, "", "se puede trazar")
	return int(r.add(path, ends, trees, before).id)

func test_la_recta_de_dos_puntos() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	assert_almost_eq(Roads.length_of(path), 20.0, 0.01)
	assert_eq(path.size(), 21, "una muestra por metro, con las dos puntas")
	assert_eq(path[0], Vector3(0, 0, 0))
	assert_eq(path[-1], Vector3(20, 0, 0))
	for q in path: assert_almost_eq(q.z, 0.0, 0.001, "derecho")

func test_los_puntos_pegados_son_uno() -> void:
	assert_eq(Roads.curve([Vector3(5, 0, 5), Vector3(5.2, 0, 5.1)]).size(), 0, "dos puntos casi iguales: no hay camino")
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(0.1, 0, 0), Vector3(12, 0, 0)])
	assert_almost_eq(Roads.length_of(path), 12.0, 0.05, "el punto repetido no hace un rulo")

func test_la_curva_pasa_por_los_puntos() -> void:
	var mid := Vector3(15, 0, 8)
	var path := Roads.curve([Vector3(0, 0, 0), mid, Vector3(30, 0, 0)])
	assert_lt(float(Roads.nearest_on(path, mid).d), 0.1, "pasa por el punto del medio")
	assert_gt(Roads.length_of(path), 32.0, "más larga que la recta")
	var steps: Array = []
	for i in range(1, path.size()): steps.append(Vector2(path[i].x, path[i].z).distance_to(Vector2(path[i - 1].x, path[i - 1].z)))
	assert_lt(absf(steps.max() - steps.min()), 0.05, "muestras parejas")

func test_los_tramos() -> void:
	assert_eq(Roads.split_tramos(48.0).size(), 5)
	assert_almost_eq(float(Roads.split_tramos(48.0)[0][1]), 9.6, 0.001)
	assert_eq(Roads.split_tramos(10.0).size(), 1, "diez metros justos: un tramo")
	assert_eq(Roads.split_tramos(4.0).size(), 1)
	assert_almost_eq(float(Roads.split_tramos(31.0)[-1][1]), 31.0, 0.001, "el último llega a la punta")

func test_las_formas_que_no_sirven() -> void:
	assert_string_contains(Roads.why_bad_shape(Roads.curve([Vector3.ZERO, Vector3(3, 0, 0)])), "corto")
	assert_string_contains(Roads.why_bad_shape(Roads.curve([Vector3.ZERO, Vector3(320, 0, 0)])), "largo")
	var hairpin := Roads.curve([Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(10.6, 0, 1.5), Vector3(0, 0, 2.5)])
	assert_ne(Roads.why_bad_shape(hairpin), "", "una horquilla de 2,5 m no se puede (el borde de adentro se dobla)")
	var loop := Roads.curve([Vector3(0, 0, 0), Vector3(40, 0, 0), Vector3(40, 0, 40), Vector3(20, 0, 40), Vector3(20, 0, -15)])
	assert_string_contains(Roads.why_bad_shape(loop), "cruza consigo", "se cruza consigo mismo")
	assert_eq(Roads.why_bad_shape(Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 10), Vector3(40, 0, 0)])), "", "una curva suave sí")

func test_lo_que_no_se_pisa() -> void:
	var r := Roads.new()
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(30, 0, 0)])
	var wet := func(p: Vector3) -> String: return "hay agua" if p.x > 20.0 else ""
	assert_eq(r.check(path, wet, [], []), "hay agua")
	assert_eq(r.check(path, _flat_ground, [[Vector3(10, 0, 3.0), 2.0, "una obra"]], []), "pisa una obra", "el borde del camino toca la obra (a 1,3 m del centro)")
	assert_eq(r.check(path, _flat_ground, [[Vector3(10, 0, 3.5), 2.0, "una obra"]], []), "", "a medio metro del borde, no")
	var field := FieldShape.rect(Vector3(15, 0, 6), 0.0, 3, 3)   # 12 × 12 m: llega hasta z = 0
	assert_eq(r.check(path, _flat_ground, [], [field]), "pisa un campo")

func test_al_lado_de_la_puerta_sin_tocar_la_obra() -> void:
	var site := {"pos": Vector3(0, 0, 0), "yaw": 0.0, "radio": 3.0}
	var door: Vector3 = Vector3(site.pos) + Basis(Vector3.UP, 0.0) * Vector3(0, 0, 3.0 + 0.7)   # como Sites.door_of
	var r := Roads.new()
	var path := Roads.curve([door + Vector3(0, 0, 15), door])
	assert_eq(r.check(path, _flat_ground, [[site.pos, 3.0 + Roads.CLEAR, "una obra"]], []), "", "un camino que llega a la puerta no pisa la obra")

func test_cruzar_otro_camino_por_el_medio_no() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(40, 0, 0)])
	var across := Roads.curve([Vector3(20, 0, -15), Vector3(20, 0, 15)])
	assert_string_contains(r.check(across, _flat_ground, [], []), "cruza otro camino")
	var beside := Roads.curve([Vector3(5, 0, 1.5), Vector3(35, 0, 1.5)])
	assert_eq(r.check(beside, _flat_ground, [], []), "pisa otro camino", "encimado al otro")

func test_un_cruce_parte_el_camino() -> void:
	var r := Roads.new()
	var first := _road(r, [Vector3(0, 0, 0), Vector3(40, 0, 0)])
	assert_eq(r.nodes.size(), 2)
	var to := r.snap(Vector3(20, 0, 1.2))
	assert_eq(String(to.tipo), "medio", "se pega al medio")
	var path := Roads.curve([Vector3(20, 0, 25), to.pos])
	var ends := [{}, to]
	assert_eq(r.check(path, _flat_ground, [], [], ends), "", "llegar al medio sí se puede")
	r.add(path, ends)
	assert_eq(r.roads.size(), 3, "el primero quedó en dos")
	assert_eq(r.nodes.size(), 4, "el cruce nuevo, en el medio")
	var halves: Array = r.roads.filter(func(o): return Vector2(o.puntos[0].x, o.puntos[0].z).distance_to(Vector2(0, 0)) < 0.1 or Vector2(o.puntos[-1].x, o.puntos[-1].z).distance_to(Vector2(40, 0)) < 0.1)
	assert_eq(halves.size(), 2)
	var total := 0.0
	for h in halves: total += Roads.length_of(h.puntos)
	assert_almost_eq(total, 40.0, 0.1, "las dos mitades suman lo mismo")
	assert_false(r.get_road(first).is_empty(), "una mitad conserva el id")
	var cross: int = r.roads[2].b
	assert_eq(r.roads.filter(func(o): return int(o.a) == cross or int(o.b) == cross).size(), 3, "tres caminos en el cruce")

func test_pegarse_al_fin_de_otro() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var to := r.snap(Vector3(21.5, 0, 1.0))
	assert_eq(String(to.tipo), "nodo", "al fin de un camino se pega desde 3 m")
	var path := Roads.curve([to.pos, Vector3(25, 0, 18)])
	assert_eq(r.check(path, _flat_ground, [], [], [to, {}]), "")
	r.add(path, [to, {}])
	assert_eq(r.nodes.size(), 3, "comparten el cruce")
	var door := r.snap(Vector3(50, 0, 50), [[Vector3(51, 0, 51), 7]])
	assert_eq(String(door.tipo), "puerta")
	assert_eq(int(door.obra), 7)

func test_los_arboles_tapan_su_tramo() -> void:
	var r := Roads.new()
	var trees := [[100, Vector3(15, 0, 0.9), 0.4], [101, Vector3(15, 0, 2.2), 0.4], [102, Vector3(35, 0, -0.5), 0.6]]
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(40, 0, 0)])
	var out := r.add(path, [], trees, {102: true})
	var road := r.get_road(int(out.id))
	assert_eq(out.talar, [100, 102], "el que queda a 2,2 m del medio no tapa")
	assert_eq(road.tramos[1].tapan, [100])
	assert_eq(road.tramos[3].tapan, [102])
	assert_eq(road.marcados, [100], "el que ya estaba marcado lo marcó el jugador: no es del camino")
	assert_eq(r.next_tramo(Vector3(15, 0, 0), {}), [int(out.id), 0], "el tapado espera: va al de al lado")
	assert_eq(r.next_tramo(Vector3(15, 0, 0), {100: true}), [int(out.id), 1], "talado, sí")
	assert_eq(r.remove(int(out.id)), [100], "quitado, se desmarca lo que marcó él")
	assert_eq(r.nodes.size(), 0, "y sus cruces se van")

func test_apisonar_un_tramo() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(25, 0, 0)])
	var road := r.get_road(id)
	assert_eq(road.tramos.size(), 3)
	assert_almost_eq(Roads.seconds_of(road.tramos[0]), 20.0 * (25.0 / 3.0) / 10.0, 0.01, "20 s cada 10 m de tierra")
	var job := r.next_tramo(Vector3(24, 0, 0), {})
	assert_eq(job, [id, 2], "el más cerca")
	r.reserve(id, 2, 5)
	assert_eq(r.next_tramo(Vector3(24, 0, 0), {}), [id, 1], "el reservado no se lo da a otro")
	assert_false(r.work(id, 2, 6, {}), "lo tiene otro: no")
	assert_false(r.work(id, 1, 5, {}), "otro tramo que el suyo: no")
	assert_true(r.work(id, 2, 5, {}, float(road.tramos[2].a)))
	assert_eq(int(road.tramos[2].nivel), 0, "quedó de tierra")
	assert_eq(Roads.next_level(road.tramos[2]), -1, "y llegó a su meta")
	assert_eq(Roads.title_of(road), "Camino a medio hacer")
	for k in [0, 1]:
		r.reserve(id, k, 5)
		r.work(id, k, 5, {})
	assert_eq(Roads.title_of(road), "Camino de tierra")
	assert_false(r.has_work({}), "no queda nada")
	assert_true(r.next_tramo(Vector3.ZERO, {}).is_empty())

func test_partido_mientras_lo_apisonan() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(40, 0, 0)])
	var road := r.get_road(id)
	r.reserve(id, 1, 9)
	r.reserve(id, 2, 8)
	var a1 := float(road.tramos[1].a)
	var a2 := float(road.tramos[2].a)
	r.split(id, 15.0)
	assert_true(r.reserved_by(9).is_empty(), "las reservas del camino partido se sueltan")
	assert_true(r.work(id, 1, 9, {}, a1), "el tramo 1 sigue empezando donde empezaba (ahora hasta el cruce): lo termina")
	assert_false(r.work(id, 2, 8, {}, a2), "el 2 quedó del otro lado del cruce, en otro camino: no apisona otra cosa")

func test_al_cargar_termina_lo_que_estaba_apisonando() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var a := float(r.get_road(id).tramos[1].a)
	var back := Roads.new()
	back.load_state(JSON.parse_string(JSON.stringify(r.save_state())))
	assert_true(back.work(id, 1, 3, {}, a), "sin reserva (no se guardan) lo termina igual")
	assert_eq(int(back.get_road(id).tramos[1].nivel), 0)

func test_lo_heredado_al_partir() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(40, 0, 0)])
	var road := r.get_road(id)
	for k in [0, 1]:
		r.reserve(id, k, 1)
		r.work(id, k, 1, {})
	r.split(id, 20.0)
	var left := r.get_road(id)
	assert_eq(left.tramos.map(func(t): return int(t.nivel)), [0, 0], "la mitad hecha sigue hecha")
	var right: Dictionary = r.roads.filter(func(o): return int(o.id) != id)[0]
	assert_eq(right.tramos.map(func(t): return int(t.nivel)), [-1, -1], "la otra, sin hacer")
	assert_eq(road.tramos.size(), 4)

func test_por_que_no_avanza() -> void:
	var r := Roads.new()
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(15, 0, 0)])
	var out := r.add(path, [], [[7, Vector3(3, 0, 0), 0.4], [8, Vector3(12, 0, 0), 0.4]])
	var road := r.get_road(int(out.id))
	var pr := Roads.progress_of(road, {}, {})
	assert_eq(int(pr.sin_marcar), 2)
	assert_string_contains(Roads.stalled_why(pr, 3, 0), "nadie marcó")
	pr = Roads.progress_of(road, {}, {7: true, 8: true})
	assert_string_contains(Roads.stalled_why(pr, 3, 0), "esperan que talen 2")
	pr = Roads.progress_of(road, {7: true, 8: true}, {})
	assert_string_contains(Roads.stalled_why(pr, 0, 0), "no hay peones libres")
	assert_string_contains(Roads.stalled_why(pr, 2, 0), "dale prioridad", "con peones libres que están con otras cosas, la prioridad (13d: si no, en el primer año no se hacía nunca)")
	assert_eq(Roads.stalled_why(pr, 2, 0, -1, true), "", "con prioridad, no hay más que decir")
	assert_eq(Roads.stalled_why(pr, 2, 1), "", "si alguien lo trabaja, tampoco")

func test_guardar_y_cargar() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 1, 0), Vector3(20, 1, 12), Vector3(44, 1, 3)], [], [[3, Vector3(20, 1, 12), 0.5]])
	var to := r.snap(Vector3(44, 1, 3))
	_road(r, [to.pos, Vector3(60, 1, 20)], [to, {}])
	r.reserve(id, 0, 4)
	r.work(id, 0, 4, {})
	var data: Dictionary = JSON.parse_string(JSON.stringify(r.save_state()))
	var back := Roads.new()
	back.load_state(data)
	assert_eq(back.roads.size(), 2)
	assert_eq(back.nodes.size(), 3)
	var a := back.get_road(id)
	assert_eq(int(a.tramos[0].nivel), 0, "lo apisonado sigue")
	assert_eq(a.tramos.map(func(t): return t.tapan.size()).reduce(func(x, y): return x + y), 1, "lo que lo tapa")
	assert_almost_eq(Roads.length_of(a.puntos), Roads.length_of(r.get_road(id).puntos), 0.05)
	assert_gt(back.next_id, id)

func test_una_partida_vieja_o_rota() -> void:
	var r := Roads.new()
	r.load_state({})
	assert_eq(r.roads.size(), 0, "de antes de los caminos: vacío")
	r.load_state({"cruces": {"1": [0, 0, 0], "2": [10, 0, 0]}, "caminos": [{"id": 1, "a": 1, "b": 9, "puntos": [[0, 0, 0], [10, 0, 0]], "tramos": [{"a": 0, "b": 10}]},
		{"id": 2, "a": 1, "b": 2, "puntos": [[0, 0, 0], [10, 0, 0]], "tramos": [{"a": 0, "b": 4}]}]})
	assert_eq(r.roads.size(), 0, "un cruce que no existe y tramos que no llegan a la punta: no se cargan")
	assert_eq(r.nodes.size(), 0, "ni quedan sus cruces sueltos")

## La máscara pintada en el terreno (la segunda vuelta de 13a: el borde que se difumina, el cruce que
## se funde y la punta que no termina recta).
func _painted(r: Roads, with_cross: bool = true) -> RoadMask:
	for road in r.roads:
		for k in (road.tramos as Array).size():
			road.tramos[k].nivel = 0
	var m := RoadMask.new(120.0)
	var info := RoadsView.ends_of(r.roads, r.nodes)
	var all := Rect2i(0, 0, m.n, m.n)
	for road in r.roads: m.paint_road(road, info.cruces, info.sin_salida[int(road.id)], all)
	if with_cross:
		for j in info.uniones: m.paint_join(j.pos, RoadMask.arms_of(r.roads, j.puntas, int(j.nivel)), all, int(j.nivel))
	return m

func test_la_tierra_y_su_borde() -> void:
	assert_almost_eq(RoadMask.coverage(0.0, Roads.HALF), 1.0, 0.001, "en el medio, tierra entera")
	assert_almost_eq(RoadMask.coverage(Roads.HALF + RoadMask.FRINGE_OUT, Roads.HALF), 0.0, 0.001, "pasando la orilla, nada")
	var mid := RoadMask.coverage(Roads.HALF, Roads.HALF)
	assert_true(mid > 0.2 and mid < 0.8, "en el borde, a medias: ahí entra el pasto con el ruido (%.2f)" % mid)
	var r := Roads.new()
	_road(r, [Vector3(20, 0, 60), Vector3(100, 0, 60)])
	var m := _painted(r)
	assert_gt(m.value_at(60, 60).r, 0.95, "el medio pintado")
	assert_lt(m.value_at(60, 60.25).g, 0.25, "cerca del medio, G chico")
	assert_gt(m.value_at(60, 60.25 + 0.55).g, 0.3, "las huellas van a medio metro del medio: G sube con la distancia")
	assert_gt(m.value_at(60, 60).b, 0.9, "lejos de cruces y puntas, huella entera")
	assert_eq(m.value_at(60, 64.0).r, 0.0, "a 4 m, pasto")
	assert_gt(m.value_at(60, 61.25).r, 0.3, "a 1,25 m del medio, la orilla")
	assert_eq(m.value_at(60, 58.75).r, m.value_at(60, 61.25).r, "pareja a los dos lados (los dos píxeles a 1,25 m)")

func test_el_cruce_se_funde() -> void:
	var r := Roads.new()
	_road(r, [Vector3(20, 0, 60), Vector3(100, 0, 60)])
	var to := r.snap(Vector3(60, 0, 61))
	_road(r, [Vector3(60, 0, 90), to.pos], [{}, to])
	var info := RoadsView.ends_of(r.roads.map(func(o): return _all_done(o)), r.nodes)
	assert_eq(info.cruces.size(), 1, "un cruce de tres")
	var m := _painted(r)
	assert_gt(m.value_at(60, 60).r, 0.95, "el cruce, tierra")
	assert_lt(m.value_at(60, 60).b, 0.05, "sin huellas en el medio del cruce: tierra lisa")
	var bare := _painted(r, false)
	assert_gt(m.value_at(61.75, 61.75).r, bare.value_at(61.75, 61.75).r + 0.15, "la esquina de adentro, redondeada: la unión suave de los brazos suma tierra donde los dos caminos solos no llegan")
	assert_almost_eq(m.value_at(60, 58.25).r, bare.value_at(60, 58.25).r, 0.02, "y del otro lado, donde no llega nadie, el camino no se hincha (el disco de antes sí)")
	assert_gt(m.value_at(30, 60).b, 0.9, "lejos del cruce, las huellas siguen")

func _all_done(o: Dictionary) -> Dictionary:
	var c := o.duplicate(true)
	for t in c.tramos: t.nivel = 0
	return c

func test_la_punta_se_angosta_y_termina_redonda() -> void:
	var r := Roads.new()
	_road(r, [Vector3(20, 0, 60), Vector3(80, 0, 60)])
	var m := _painted(r)
	var side := Roads.HALF * 0.85
	assert_lt(m.value_at(79.6, 60 + side).r, m.value_at(50, 60 + side).r - 0.2, "al final, el costado ya es pasto: se angosta")
	assert_gt(m.value_at(80.0, 60).r, 0.5, "pero el medio llega hasta la punta")
	assert_eq(m.value_at(82.5, 60).r, 0.0, "y termina redonda, no sigue")
	assert_lt(m.value_at(79.6, 60).b, 0.3, "las huellas se apagan antes de la punta")
	assert_almost_eq(RoadMask.taper(0.0, 1.0), RoadMask.TAPER_MIN, 0.001)
	assert_almost_eq(RoadMask.taper(10.0, 1.0), 1.0, 0.001)

func test_las_puntas_sin_salida() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	var to := r.snap(Vector3(30, 0, 0))
	_road(r, [to.pos, Vector3(30, 0, 30)], [to, {}])
	var info := RoadsView.ends_of(r.roads.map(func(o): return _all_done(o)), r.nodes)
	assert_eq(info.cruces.size(), 0, "dos caminos seguidos no son un cruce")
	assert_eq(info.sin_salida[int(r.roads[0].id)], [true, false], "el primero sigue en el segundo")
	assert_eq(info.sin_salida[int(r.roads[1].id)], [false, true])
	for t in r.roads[0].tramos: t.nivel = 0   # el primero hecho, el segundo planeado
	var half := RoadsView.ends_of(r.roads, r.nodes)
	assert_eq(half.sin_salida[int(r.roads[0].id)], [true, true], "sin hacer el segundo, el primero termina ahí")

func test_el_pasto_se_ralea_en_la_orilla() -> void:
	assert_true(RoadsView.grass_goes(0.5, 0.99), "adentro, siempre")
	assert_false(RoadsView.grass_goes(Roads.HALF + RoadsView.GRASS_THIN_M + 0.5, 0.0), "lejos, nunca")
	var at := Roads.HALF + 0.1 + RoadsView.GRASS_THIN_M * 0.5
	assert_true(RoadsView.grass_goes(at, 0.2) and not RoadsView.grass_goes(at, 0.8), "en la orilla, la mitad")

func test_obras_y_campos_no_van_encima() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	assert_true(r.near(Vector3(15, 0, 3.0), 2.0), "una obra de radio 2 a 3 m del medio pisa el borde")
	assert_false(r.near(Vector3(15, 0, 4.0), 2.0), "a 4 m, no")
	assert_true(r.touches_quad(FieldShape.rect(Vector3(15, 0, 5.5), 0.0, 2, 2)), "un campo (8 m de lado) que llega hasta 1,5 m del medio: a 0,2 m del borde")
	assert_false(r.touches_quad(FieldShape.rect(Vector3(15, 0, 6.0), 0.0, 2, 2)), "uno que llega a 2 m, no")

func test_avisa_cuando_termina() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(15, 0, 0)])
	var done: Array = []
	r.finished.connect(func(x: int): done.append(x))
	r.reserve(id, 0, 1)
	r.work(id, 0, 1, {})
	assert_eq(done, [], "falta un tramo")
	r.reserve(id, 1, 1)
	r.work(id, 1, 1, {})
	assert_eq(done, [id], "terminado, una vez")

func test_la_herramienta() -> void:
	assert_true(RoadTool.takes_r([false, false]), "sin otra prendida, la R es de los caminos")
	assert_false(RoadTool.takes_r([true, false]), "con construir prendida, la R gira la obra")
	var a := Vector3(0, 0, 0)
	assert_eq(RoadTool.preview_points([a], Vector3(0.2, 0, 0)), [a], "el mouse encima del último punto no suma")
	assert_eq(RoadTool.preview_points([a], Vector3(8, 0, 0)).size(), 2)
	assert_eq(RoadTool.preview_points([a], Vector3.INF), [a], "sin suelo bajo el mouse")
	assert_string_contains(RoadTool.hint_text(0, 0.0, ""), "empieza")
	assert_string_contains(RoadTool.hint_text(2, 31.4, "hay agua"), "NO: hay agua")
	assert_string_contains(RoadTool.hint_text(2, 31.4, ""), "31 m")

func test_lo_que_dice_la_ficha() -> void:
	var base := {"hechos": 0, "total": 3, "tapados": 0, "en_pie": 0, "sin_marcar": 0}
	assert_string_contains(RoadCard.status_of(base, 1), "Planeado")
	assert_string_contains(RoadCard.status_of(base.merged({"hechos": 1}, true), 1), "1 de 3")
	assert_string_contains(RoadCard.status_of(base.merged({"tapados": 3, "en_pie": 2}, true), 0), "talen 2")
	assert_string_contains(RoadCard.status_of(base.merged({"tapados": 3, "en_pie": 2, "sin_marcar": 1}, true), 0), "nadie marcó")
	assert_eq(RoadCard.status_of(base.merged({"hechos": 3}, true), 0), "Terminado: por él se camina un 25 % más rápido.", "de tierra, +25 % (13b)")
	assert_string_contains(RoadCard.status_of(base.merged({"hechos": 3}, true), 0, 2), "60 %", "empedrado")
	assert_string_contains(RoadCard.status_of(base.merged({"hechos": 1}, true), 1), "ya se camina un 25 %", "lo hecho ya rinde")
	var r := {"tramos": [{"nivel": -1}, {"nivel": 0}]}
	assert_eq(RoadCard.icon_of(r), "road_dirt")
	assert_eq(RoadCard.icon_of({"tramos": [{"nivel": -1}]}), "road_tool")

func test_el_cruce_no_deshace_lo_apisonado() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(50, 0, 0)])
	for k in [0, 1]:
		r.reserve(id, k, 1)
		r.work(id, k, 1, {})
	r.split(id, 25.0)
	var left := r.get_road(id)
	assert_eq(left.tramos.map(func(t): return [snappedf(float(t.a), 0.1), snappedf(float(t.b), 0.1), int(t.nivel)]), [[0.0, 10.0, 0], [10.0, 20.0, 0], [20.0, 25.0, -1]], "cortados en el cruce, no repartidos de nuevo")
	r.split(id, 21.0)
	left = r.get_road(id)
	assert_eq(left.tramos.map(func(t): return int(t.nivel)), [0, 0], "el pedacito de 1 m se junta con el de al lado y queda con su nivel")
	assert_almost_eq(float(left.tramos[-1].b), Roads.length_of(left.puntos), 0.05, "el último llega a la punta")

func test_el_arbol_de_dos_caminos() -> void:
	var r := Roads.new()
	var tree := [[50, Vector3(10, 0, 0), 0.4]]
	var a := int(r.add(Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)]), [], tree).id)
	var b := int(r.add(Roads.curve([Vector3(10, 0, -12), Vector3(10, 0, 12)]), [], tree, {50: true}).id)   # ya estaba marcado (por el primero)
	assert_eq(r.remove(a), [], "el otro todavía lo necesita: no se desmarca")
	assert_eq(r.remove(b), [50], "y al quitar el otro, sí: no queda marcado sin dueño")

func test_pegar_cerca_de_una_punta_es_la_punta() -> void:
	var r := Roads.new()
	_road(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	var sn := r.snap(Vector3(2.5, 0, 1.9))   # a 3,1 m del cruce, pero el punto del camino cae a 2,5
	assert_eq(String(sn.tipo), "nodo", "se pega a la punta (partir tan cerca no parte: lo que se ve es lo que se traza)")
	assert_eq(Vector3(sn.pos), Vector3(0, 0, 0))

func test_la_roca_grande_tapa_desde_lejos() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var per := Roads.blockers_per_tramo(path, Roads.split_tramos(20.0), [[9, Vector3(10, 0, 5.5), 4.5]])
	assert_eq(per[0] + per[1], [9, 9] if per[0].size() > 0 and per[1].size() > 0 else [9], "una roca de 4,5 m de radio a 5,5 m del medio lo tapa")

## Repintar de a rectángulos (cada tramo apisonado, un cruce que aparece) da lo mismo que pintar todo de
## nuevo: nada queda borrado sin repintar (el revisor: el disco de un cruce quedaba cortado).
func test_repintar_por_partes_da_lo_mismo_que_todo() -> void:
	var r := Roads.new()
	_road(r, [Vector3(20, 0, 60), Vector3(100, 0, 60)])
	var to := r.snap(Vector3(60, 0, 61))
	_road(r, [Vector3(60, 0, 75), to.pos], [{}, to])
	_road(r, [Vector3(30, 0, 40), Vector3(30, 0, 56)])
	var v := RoadsView.new()
	add_child_autofree(v)
	v.setup(r, null, null)
	v.refresh(true)
	var who := 1
	for road in r.roads.duplicate():
		for k in (road.tramos as Array).size():
			r.reserve(int(road.id), k, who)
			assert_true(r.work(int(road.id), k, who, {}), "apisonado")
			v.refresh(true)
	var w := RoadsView.new()
	add_child_autofree(w)
	w.setup(r, null, null)
	w.refresh(true)
	assert_gt(w.mask.value_at(60, 60).r, 0.95, "pintado")
	var full := w.mask.image().get_data()
	assert_true(v.mask.image().get_data() == full, "de a partes, igual que todo de una")
	# Repintar el rectángulo de cualquier tramo, solo, no cambia nada (lo que borra lo vuelve a pintar entero)
	for road in r.roads:
		for k in (road.tramos as Array).size():
			w._repaint([RoadsView.tramo_box(road, k)])
			if w.mask.image().get_data() != full:
				fail_test("repintar el tramo %d del camino %d dejó algo distinto (un cruce cortado, una franja)" % [k, int(road.id)])
				return
	# Un rectángulo que toca la esquina del disco del cruce (60, 60) pero no su centro: el disco se repinta
	w._repaint([Rect2(55, 65.5, 10, 2)])   # con el margen de 5 m, va de z = 60,5 para arriba
	assert_true(w.mask.image().get_data() == full, "el disco del cruce no queda cortado")
	pass_test("cada tramo repintado solo deja todo igual")

func test_sin_caminos_al_arrancar_no_pinta() -> void:
	var v := RoadsView.new()
	add_child_autofree(v)
	v.setup(Roads.new(), null, null)
	v.refresh(true)
	assert_false(v._painted_once, "sin nada hecho, ni se borra ni se sube la textura")
