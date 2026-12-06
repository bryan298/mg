extends GutTest
## Mejorar los caminos (13c): la piedra por tramo, el pedido de mejora, el acarreo, el trabajo que
## espera la piedra, y que la piedra no se pierda nunca (quitar, cancelar, partir, guardar). Puro.

func _flat_ground(_p: Vector3) -> String:
	return ""

func _road(r: Roads, pts: Array, ends: Array = []) -> int:
	var path := Roads.curve(pts)
	assert_eq(r.check(path, _flat_ground, [], [], ends), "", "se puede trazar")
	return int(r.add(path, ends).id)

## Un camino hecho de tierra entero.
func _dirt(r: Roads, pts: Array) -> int:
	var id := _road(r, pts)
	for k in (r.get_road(id).tramos as Array).size():
		assert_true(r.work(id, k, 1, {}), "apisonado")
	return id

## Le lleva y le pone toda la piedra a un tramo.
func _finish(r: Roads, id: int, k: int, who: int = 7) -> void:
	var need := r.stone_missing(id, k)
	if need > 0: assert_eq(r.deliver_stone(id, k, who, need), need, "toma lo que pide")
	assert_true(r.work(id, k, who, {}), "con toda su piedra, se trabaja")

func test_la_piedra_por_tramo() -> void:
	assert_eq(Roads.stone_for(1, 10.0), 2, "grava: 2 cada 10 m")
	assert_eq(Roads.stone_for(1, 9.6), 2)
	assert_eq(Roads.stone_for(1, 3.0), 1, "un pedazo corto pide al menos una")
	assert_eq(Roads.stone_for(2, 10.0), 5, "empedrado: 5 cada 10 m")
	assert_eq(Roads.stone_for(2, 3.0), 2, "1,5 para arriba")
	assert_eq(Roads.stone_for(0, 10.0), 0, "la tierra no pide piedra")
	assert_eq(Roads.stone_for(-1, 10.0), 0)

func test_que_se_puede_mejorar() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(0, 0, 0), Vector3(48, 0, 0)])
	assert_eq(Roads.can_upgrade(r.get_road(id)), -1, "sin apisonar todavía, no")
	assert_eq(r.upgrade(id), -1)
	for k in 5: r.work(id, k, 1, {})
	assert_eq(Roads.can_upgrade(r.get_road(id)), 1, "de tierra, a grava")
	assert_eq(r.upgrade(id), 1)
	assert_eq(Roads.can_upgrade(r.get_road(id)), -1, "mientras se mejora, no se pide otra")
	var up := Roads.upgrade_of(r.get_road(id))
	assert_eq(int(up.nivel), 1)
	assert_eq(int(up.tramos), 5)
	assert_eq(int(up.piedra_total), 10, "48 m de grava: 10 piedras (el panel 2 de la referencia)")
	assert_eq(int(up.piedra), 0)
	for k in 5: _finish(r, id, k)
	assert_true(Roads.upgrade_of(r.get_road(id)).is_empty(), "terminada, la mejora se olvida")
	assert_eq(Roads.title_of(r.get_road(id)), "Camino de grava")
	assert_eq(Roads.can_upgrade(r.get_road(id)), 2, "de grava, a empedrado")
	r.upgrade(id)
	for k in 5: _finish(r, id, k)
	assert_eq(Roads.title_of(r.get_road(id)), "Camino empedrado")
	assert_eq(Roads.can_upgrade(r.get_road(id)), -1, "empedrado es lo último")

func test_sin_su_piedra_no_se_trabaja() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	r.upgrade(id)
	assert_false(r.has_work({}), "nadie va a echar grava sin la piedra")
	assert_true(r.next_tramo(Vector3.ZERO, {}).is_empty())
	assert_false(r.work(id, 0, 3, {}), "ni aunque llegue: sin piedra no hay grava")
	assert_true(r.wants_stone())
	assert_eq(r.next_stone(Vector3(29, 0, 0)), [id, 2], "la piedra va primero al tramo más cerca")
	assert_eq(r.deliver_stone(id, 2, 3, 1), 1)
	assert_false(r.has_work({}), "con una de dos, todavía no")
	assert_eq(r.deliver_stone(id, 2, 3, 5), 1, "toma solo lo que le falta: lo demás lo devuelve el que lo trajo")
	assert_true(r.has_work({}))
	assert_eq(r.next_tramo(Vector3.ZERO, {}), [id, 2], "el único listo para trabajar")
	assert_eq(int(r.get_road(id).tramos[2].nivel), 0, "mientras tanto sigue de tierra: se camina como antes")
	assert_true(r.work(id, 2, 3, {}))
	assert_eq(int(r.get_road(id).tramos[2].nivel), 1, "quedó de grava")
	assert_eq(r.spent, 2, "la piedra quedó puesta")
	assert_eq(int(r.get_road(id).tramos[2].piedra), 0)
	assert_eq(Roads.title_of(r.get_road(id)), "Camino de tierra", "el nombre es el del tramo más bajo")

func test_las_reservas_de_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(10, 0, 0)])
	r.upgrade(id)
	r.upgrade(id)   # dos veces: no cambia nada
	assert_eq(r.stone_missing(id, 0), 2)
	assert_true(r.reserve_stone(id, 0, 4))
	assert_eq(r.stone_missing(id, 0), 1, "la que va en camino ya no se pide")
	assert_true(r.reserve_stone(id, 0, 5))
	assert_false(r.reserve_stone(id, 0, 6), "las dos ya van en camino: un tercero no")
	assert_true(r.next_stone(Vector3.ZERO).is_empty())
	r.release(5)
	assert_eq(r.stone_missing(id, 0), 1, "el que suelta (le cortaron el plan) deja libre la suya")
	assert_eq(r.deliver_stone(id, 0, 6, 1), 1, "sin reserva: lo que no van a traer otros")
	assert_eq(r.deliver_stone(id, 0, 6, 1), 0, "y nada más: la otra la trae el 4")
	assert_eq(r.deliver_stone(id, 0, 4, 1), 1, "el 4 llega con la suya")
	assert_true(r.reserve_stone(id, 0, 9) == false, "completo")

func test_la_carretilla_trae_varias() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(10, 0, 0)])
	r.upgrade(id)
	for k in 1: _finish(r, id, k)
	r.upgrade(id)   # a empedrado: 5
	assert_true(r.reserve_stone(id, 0, 4, 4))
	assert_eq(r.stone_missing(id, 0), 1)
	assert_eq(r.deliver_stone(id, 0, 4, 4), 4)
	assert_eq(r.stone_missing(id, 0), 1)

func test_el_avance_de_la_mejora() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(48, 0, 0)])
	r.upgrade(id)
	_finish(r, id, 0)
	_finish(r, id, 1)
	r.deliver_stone(id, 2, 3, 2)
	var up := Roads.upgrade_of(r.get_road(id))
	assert_eq(int(up.piedra), 6, "6 de 10 piedras (el panel 3 de la referencia): 4 puestas y 2 esperando")
	assert_eq(int(up.hechos), 2)
	var pr := Roads.progress_of(r.get_road(id), {}, {})
	assert_eq(int(pr.hechos), 2, "lo que todavía no llegó a su meta")
	assert_eq(int(pr.sin_piedra), 2, "dos tramos esperan piedra (el tercero ya la tiene)")

func test_cancelar_la_mejora_devuelve_la_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	var back := [0]
	r.returned.connect(func(n: int, _at: Vector3): back[0] += n)
	r.upgrade(id)
	_finish(r, id, 0)
	r.deliver_stone(id, 1, 3, 2)
	r.deliver_stone(id, 2, 3, 1)
	r.reserve_stone(id, 2, 8)
	assert_eq(r.cancel_upgrade(id), 3, "las tres que esperaban")
	assert_eq(back[0], 3, "vuelven a las pilas")
	var road := r.get_road(id)
	assert_eq(int(road.tramos[0].nivel), 1, "lo ya mejorado queda mejorado")
	assert_eq(int(road.tramos[1].nivel), 0)
	assert_false(r.wants_stone())
	assert_false(r.has_work({}))
	assert_true(Roads.upgrade_of(road).is_empty())
	assert_eq(r.deliver_stone(id, 2, 8, 1), 0, "el que venía con la piedra la devuelve él")
	assert_eq(Roads.can_upgrade(road), 1, "se puede volver a pedir: lo más bajo es tierra")

func test_quitar_el_camino_devuelve_la_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	var back := [0, Vector3.INF]
	r.returned.connect(func(n: int, at: Vector3):
		back[0] += n
		back[1] = at)
	r.upgrade(id)
	r.deliver_stone(id, 1, 3, 2)
	r.remove(id)
	assert_eq(back[0], 2)
	assert_lt(Vector2(back[1].x, back[1].z).distance_to(Vector2(15, 0)), 1.0, "vuelve desde donde estaba (el medio del tramo 1)")

func test_partir_un_tramo_que_espera_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(40, 0, 0)])
	var back := [0]
	r.returned.connect(func(n: int, _at: Vector3): back[0] += n)
	r.upgrade(id)
	r.upgrade(id)
	for k in 4: r.deliver_stone(id, k, 3, 2)
	var before := r.stone_waiting()
	assert_eq(before, 8)
	var nid := r.split(id, 15.0)   # parte el tramo 1 (10 … 20)
	assert_gt(nid, 0)
	assert_eq(back[0], 2, "la del tramo partido vuelve a la pila: cada mitad pide la suya")
	assert_eq(r.stone_waiting() + back[0], before, "ninguna piedra se pierde")
	for o in r.roads:
		for t in o.tramos: assert_true(bool(t.mejora), "las dos mitades siguen en mejora")
	for o in r.roads:
		for t in o.tramos: assert_lte(int(t.piedra), Roads.stone_need(t), "ninguno queda con más de lo que pide")

func test_ninguna_piedra_se_pierde() -> void:
	# Las pilas, lo que espera en los caminos y lo puesto suman siempre lo mismo, pase lo que pase
	var r := Roads.new()
	var piles := [200]
	r.returned.connect(func(n: int, _at: Vector3): piles[0] += n)
	var a := _dirt(r, [Vector3(0, 0, 0), Vector3(60, 0, 0)])
	var b := _dirt(r, [Vector3(0, 0, 20), Vector3(50, 0, 20)])
	r.upgrade(a)
	r.upgrade(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for step in 400:
		var ids: Array = r.roads.map(func(o): return int(o.id))
		if ids.is_empty(): break
		var id: int = ids[rng.randi() % ids.size()]
		var road := r.get_road(id)
		var k := rng.randi() % (road.tramos as Array).size()
		match rng.randi() % 10:
			0, 1, 2, 3:
				var n := 1 + rng.randi() % 4
				if piles[0] >= n:
					piles[0] -= n
					piles[0] += n - r.deliver_stone(id, k, 100 + step, n)   # lo que sobra lo devuelve el que lo trajo
			4, 5, 6: r.work(id, k, 100 + step, {})
			7:
				if Roads.can_upgrade(road) >= 0: r.upgrade(id)
				else: r.cancel_upgrade(id)
			8:
				var total := Roads.length_of(road.puntos)
				if total > 12.0: r.split(id, rng.randf_range(4.0, total - 4.0))
			9:
				if step > 300: r.remove(id)
		assert_eq(piles[0] + r.stone_waiting() + r.spent, 200, "la piedra cuadra (paso %d)" % step)
		for o in r.roads:
			for t in o.tramos: assert_lte(int(t.piedra), Roads.stone_need(t), "nadie guarda más de lo que pide")

func test_guardar_y_cargar_la_mejora() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	r.upgrade(id)
	_finish(r, id, 0)
	r.deliver_stone(id, 1, 3, 1)
	var back := Roads.new()
	back.load_state(JSON.parse_string(JSON.stringify(r.save_state())))
	var road := back.get_road(id)
	assert_eq(back.spent, 2)
	assert_eq(int(road.tramos[0].nivel), 1)
	assert_eq(int(road.tramos[1].piedra), 1)
	assert_true(bool(road.tramos[2].mejora))
	assert_eq(Roads.upgrade_of(road), Roads.upgrade_of(r.get_road(id)))
	assert_eq(back.deliver_stone(id, 1, 3, 1, float(road.tramos[1].a)), 1, "el que la traía al guardar la entrega igual")
	var old := r.save_state()   # una partida de antes de 13c, sin piedra ni mejora
	old.erase("piedra_puesta")
	for rd in old.caminos:
		for td in rd.tramos:
			td.erase("piedra")
			td.erase("mejora")
	var older := Roads.new()
	older.load_state(JSON.parse_string(JSON.stringify(old)))
	assert_eq(older.spent, 0)
	assert_eq(int(older.get_road(id).tramos[1].piedra), 0)
	assert_false(bool(older.get_road(id).tramos[1].mejora))

func test_por_que_no_avanza_la_mejora() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(20, 0, 0)])
	r.upgrade(id)
	var pr := Roads.progress_of(r.get_road(id), {}, {})
	assert_string_contains(Roads.stalled_why(pr, 3, 0, 0), "no hay piedra")
	assert_eq(Roads.stalled_why(pr, 3, 0, 5, true), "", "con piedra libre, peones y prioridad, nada que decir")
	assert_eq(Roads.stalled_why(pr, 3, 0, -1, true), "", "sin saber la piedra, no se inventa")
	assert_string_contains(Roads.stalled_why(pr, 0, 0, 5), "peones libres")
	var p1 := int(pr.avance)
	r.deliver_stone(id, 0, 3, 1)
	assert_gt(int(Roads.progress_of(r.get_road(id), {}, {}).avance), p1, "la piedra que llega cuenta como que avanza")

## La máscara de un juego de caminos, con el nivel que tiene cada tramo y las esquinas de los cruces.
func _mask(r: Roads) -> RoadMask:
	var m := RoadMask.new(120.0)
	var info := RoadsView.ends_of(r.roads, r.nodes)
	var all := Rect2i(0, 0, m.n, m.n)
	for road in r.roads: m.paint_road(road, info.cruces, info.sin_salida[int(road.id)], all)
	for j in info.uniones: m.paint_join(j.pos, RoadMask.arms_of(r.roads, j.puntas, int(j.nivel)), all, int(j.nivel))
	return m

func _level_all(r: Roads, id: int, lvl: int) -> void:
	for t in r.get_road(id).tramos:
		t.nivel = lvl
		t.meta = lvl

func test_la_tierra_que_llega_al_empedrado_termina_en_su_borde() -> void:
	var r := Roads.new()
	var main := _road(r, [Vector3(20, 0, 60), Vector3(100, 0, 60)])
	var to := r.snap(Vector3(60, 0, 61))
	var branch := _road(r, [Vector3(60, 0, 90), to.pos], [{}, to])
	for o in r.roads: _level_all(r, int(o.id), 2)
	_level_all(r, branch, 0)
	var m := _mask(r)
	assert_eq(RoadMask.level_of(m.value_at(60, 60)), 2, "el medio del cruce, empedrado")
	assert_eq(RoadMask.level_of(m.value_at(60, 60.9)), 2, "el empedrado sigue entero aunque la tierra llegue hasta su medio")
	assert_eq(RoadMask.level_of(m.value_at(60, 64)), 0, "afuera, la tierra del que llega")
	var info := RoadsView.ends_of(r.roads, r.nodes)
	assert_eq((info.uniones as Array).size(), 1)
	assert_eq(int(info.uniones[0].nivel), 2, "la esquina se redondea con el nivel más alto")
	assert_eq((info.uniones[0].puntas as Array).size(), 2, "solo con las dos mitades del empedrado: la tierra no entra en la unión")
	assert_eq(main, int(r.roads[0].id))

func test_entre_tierra_y_empedrado_no_hay_franja_de_grava() -> void:
	var r := Roads.new()
	var id := _road(r, [Vector3(20, 0, 60), Vector3(60, 0, 60)])
	var road := r.get_road(id)
	for k in (road.tramos as Array).size():
		road.tramos[k].nivel = 0 if k < 2 else 2
	var m := _mask(r)
	var x := 20.0
	while x < 60.0:
		var c := m.value_at(x, 60.0)
		assert_ne(RoadMask.level_of(c), 1, "a %.1f m no hay grava" % x)
		x += 0.5
	# Y lo que lee el shader con la textura filtrada: entre dos píxeles vecinos de tierra y de empedrado
	var dirt := m.value_at(39.75, 60.0)
	var cob := m.value_at(40.25, 60.0)
	if RoadMask.level_of(dirt) == 0 and RoadMask.level_of(cob) == 2:
		var halfway := dirt.lerp(cob, 0.5)
		var w_cob := halfway.a * smoothstep(0.35, 0.65, halfway.b)
		assert_lt(halfway.a - w_cob, 0.35, "en el medio del filtro, la grava pesa poco (%.2f)" % (halfway.a - w_cob))

func test_las_pilas_y_las_piedras_de_la_orilla() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 30, 0), Vector3(30, 30, 0)])   # a 30 m de altura: la pila no suma la altura del camino
	r.upgrade(id)
	r.deliver_stone(id, 1, 3, 2)
	var road := r.get_road(id)
	var heap := RoadsView.heap_stones(road, 1)
	assert_eq(heap.size(), 2, "una piedra por piedra que espera")
	for st in heap:
		assert_lt(absf(float(st[0].y)), 0.5, "la altura de la pila es solo la de su capa (la del suelo la pone la vista)")
		var d := float(Roads.nearest_on(road.puntos, st[0]).d)
		assert_between(d, Roads.HALF - 0.3, Roads.HALF + 1.4, "al costado del camino, en la orilla")
	assert_true(RoadsView.heap_stones(road, 0).is_empty(), "sin piedra, sin pila")
	_finish(r, id, 1)
	assert_true(RoadsView.edge_stones(road, 0).is_empty() == false, "las piedras de la orilla se calculan por tramo")
	assert_eq(RoadsView.edge_stones(road, 1), RoadsView.edge_stones(road, 1), "siempre las mismas (el azar sale del camino y el tramo)")
	for st in RoadsView.edge_stones(road, 1):
		var d := float(Roads.nearest_on(road.puntos, st[0]).d)
		assert_between(d, Roads.HALF - 0.2, Roads.HALF + 1.0, "en la orilla de la grava")

# ── Con la gente: el peón libre lleva la piedra; las obras van primero ──────

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3, stone: int) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-10.0, 0.0, -12.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	if stone > 0: st.deposit("piedra", stone)
	return st

func test_el_peon_libre_lleva_la_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(20, 0, 0), Vector3(40, 0, 0)])
	r.upgrade(id)
	var p := _person(Vector3(30, 0, 5))
	var st := _stocks(Vector3.ZERO, 10)
	var d: Dictionary = Decider.choose(p, {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "water": [], "tent": Vector3(2, 0, 2), "day": 10, "roads": r})
	assert_eq(String(d.why[0][0]), "piedra_camino", "sin otra cosa, lleva piedra: %s" % str(d.why.slice(0, 3)))
	assert_eq(String(d.plan[1].k), "tomar", "de la pila de piedra")
	assert_eq(String(d.plan[-1].k), "piedra_camino")
	assert_eq(int(d.reserve_road_stone[0]), id)
	var heap := Roads.heap_at(r.get_road(id), int(d.reserve_road_stone[1]))
	var at := Vector3(float(d.plan[-2].x), 0, float(d.plan[-2].z))
	assert_lt(Vector2(at.x, at.z).distance_to(Vector2(heap.x, heap.z)), 1.6, "la deja junto a la pila de su tramo")
	var none: Dictionary = Decider.choose(p, {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": _stocks(Vector3.ZERO, 0), "water": [], "tent": Vector3(2, 0, 2), "day": 10, "roads": r})
	assert_false(none.why.any(func(w): return w[0] == "piedra_camino" or w[0] == "apisonar"), "sin piedra en las pilas, ni la lleva ni echa grava")

func test_las_obras_van_primero() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(20, 0, 0), Vector3(40, 0, 0)])
	r.upgrade(id)
	var s := Sites.new()
	var well := s.place("pozo", Vector3(60, 0, 30))
	var st := _stocks(Vector3.ZERO, int(Sites.BUILDINGS.pozo.pide.piedra))
	assert_eq(Decider.road_stone_free(st, s), 0, "toda la piedra la espera el pozo")
	var p := _person(Vector3(30, 0, 5))
	var d: Dictionary = Decider.choose(p, {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "water": [], "tent": Vector3(2, 0, 2), "day": 10, "roads": r, "sites": s})
	assert_false(d.why.any(func(w): return w[0] == "piedra_camino"), "la piedra va al pozo, no al camino")
	st.deposit("piedra", 3)
	assert_eq(Decider.road_stone_free(st, s), 3, "la que sobra, sí")
	assert_gt(well, 0)

func test_la_ficha_cuenta_a_los_que_traen_piedra() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(30, 0, 0)])
	r.upgrade(id)
	r.reserve_stone(id, 0, 4)
	r.reserve_stone(id, 1, 5)
	assert_eq(r.workers_of(id), 2, "los dos que traen piedra lo trabajan")
	var up := Roads.upgrade_of(r.get_road(id))
	var tx := RoadCard.upgrade_text(up, Roads.progress_of(r.get_road(id), {}, {}), r.workers_of(id), 10)
	assert_eq(String(tx.titulo), "Mejorando a grava")
	assert_eq(String(tx.aviso), "", "con gente trabajando y piedra en las pilas, nada que avisar")
	assert_string_contains(String(RoadCard.upgrade_text(up, Roads.progress_of(r.get_road(id), {}, {}), 0, 0).aviso), "No hay piedra")
	assert_eq(RoadCard.speed_of(-1), "Velocidad: todavía como el campo")
	assert_eq(RoadCard.speed_of(2), "Velocidad: +60 %")
	assert_eq(int(RoadCard.upgrade_cost(r.get_road(id), 1).piedra), 6, "30 m de grava: 6 piedras")

# ── Lo que encontró el revisor ────────────────────────────────────────────

func test_la_piedra_que_va_en_camino_no_falta() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(20, 0, 0)])
	r.upgrade(id)
	assert_eq(r.stone_short(id), 2, "los dos tramos esperan piedra")
	r.reserve_stone(id, 0, 4, 2)
	assert_eq(r.stone_short(id), 1, "a uno ya se la traen: no falta")
	r.reserve_stone(id, 1, 5, 2)
	assert_eq(r.stone_short(id), 0, "con toda en camino, la ficha no dice que no hay piedra")
	var pr := Roads.progress_of(r.get_road(id), {}, {})
	pr["sin_piedra"] = r.stone_short(id)
	assert_eq(Roads.stalled_why(pr, 3, r.workers_of(id), 0, true), "", "aunque las pilas queden en cero (la tiene en la mano)")

func test_la_esquina_no_pinta_el_tramo_de_al_lado() -> void:
	var r := Roads.new()
	var main := _road(r, [Vector3(20, 0, 60), Vector3(100, 0, 60)])
	var to := r.snap(Vector3(60, 0, 61))
	var branch := _road(r, [Vector3(60, 0, 72), to.pos], [{}, to])
	for o in r.roads: _level_all(r, int(o.id), 2)
	var b := r.get_road(branch)
	# El tramo de la punta del cruce, corto (3,5 m, como queda después de un cruce): empedrado; el de afuera, sin hacer
	b.tramos = [{"a": 0.0, "b": 8.5, "nivel": -1, "meta": 0, "trabajo": 0.0, "tapan": [], "piedra": 0, "mejora": false},
		{"a": 8.5, "b": 12.0, "nivel": 2, "meta": 2, "trabajo": 0.0, "tapan": [], "piedra": 0, "mejora": false}]
	var m := _mask(r)
	assert_lt(m.value_at(60, 66.5).r, 0.1, "a 6,5 m del cruce (3 pasando lo empedrado) no hay camino pintado: la esquina no sigue por el tramo sin hacer")
	assert_gt(m.value_at(60, 62.5).r, 0.9, "lo empedrado sí")
	assert_eq(main, int(r.roads[0].id))
	b.tramos[0].nivel = 0   # y si es de tierra: el empedrado no se le mete más allá de su tramo
	m = _mask(r)
	assert_eq(RoadMask.level_of(m.value_at(60, 66.5)), 0, "a 6,5 m, tierra")

func test_una_partida_con_piedra_de_mas() -> void:
	var r := Roads.new()
	var id := _dirt(r, [Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var d := r.save_state()
	d.caminos[0].tramos[0].piedra = 7   # un tramo de tierra terminado no pide piedra
	var back := Roads.new()
	back.load_state(JSON.parse_string(JSON.stringify(d)))
	assert_eq(int(back.get_road(id).tramos[0].piedra), 0, "no queda atrapada en el tramo")
	assert_eq(back.spent, 7, "la cuenta de la piedra sigue cerrando")

# ── 13d: la prioridad ───────────────────────────────────────────────────────

func test_la_prioridad_del_camino() -> void:
	var r := Roads.new()
	var near_id := _road(r, [Vector3(30, 0, 0), Vector3(50, 0, 0)])
	var far_id := _road(r, [Vector3(100, 0, 0), Vector3(120, 0, 0)])
	var p := _person(Vector3(30, 0, 5))
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": _stocks(Vector3.ZERO, 0), "water": [], "tent": Vector3(2, 0, 2), "day": 10, "roads": r}
	var d: Dictionary = Decider.choose(p, ctx)
	assert_eq(int(d.reserve_road[0]), near_id, "sin prioridad, el más cerca")
	assert_almost_eq(float(d.why[0][1]), Decider.ROAD_SCORE, 0.001)
	r.set_priority(far_id, 1)
	d = Decider.choose(p, ctx)
	assert_eq(int(d.reserve_road[0]), far_id, "con prioridad, ese primero aunque esté lejos")
	assert_gt(Decider.ROAD_SCORE + Decider.ROAD_PRIORITY, Decider.BUILD_SCORE, "y le gana a construir, como una obra con prioridad")
	assert_gt(Decider.ROAD_SCORE + Decider.ROAD_PRIORITY, Decider.HARVEST_SCORE)
	var back := Roads.new()
	back.load_state(JSON.parse_string(JSON.stringify(r.save_state())))
	assert_eq(int(back.get_road(far_id).prioridad), 1, "se guarda")
	var nid := r.split(far_id, 10.0)
	assert_gt(nid, 0)
	for o in r.roads:
		if int(o.id) != near_id: assert_eq(int(o.get("prioridad", 0)), 1, "las dos mitades la conservan")
