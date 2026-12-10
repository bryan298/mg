extends GutTest
## El paso 9.2 (docs/ALDEANOS.md): las obras que pone el jugador. Lo que piden, el material que
## se reserva sin pasarse, los constructores con tope, el guardado, quién va, y una obra entera
## en el bucle sin que se pierda un tronco.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _piles(center: Vector3) -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

func _stocks(center: Vector3, logs: int) -> Stocks:
	var st := Stocks.new()
	st.setup(_piles(center))
	st.deposit("madera", logs)
	st.harvested("madera", logs)
	return st

# ── La obra ─────────────────────────────────────────────────────────────────

func test_pide_material_y_no_se_reserva_de_mas() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(10, 0, 10))
	assert_eq(s.missing(id, "madera"), 4)
	for who in 4: assert_true(s.reserve_haul(id, "madera", who), "lleva el %d" % who)
	assert_eq(s.missing(id, "madera"), 0)
	assert_false(s.reserve_haul(id, "madera", 9), "el quinto no: ya vienen los cuatro")
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 10}), [], "nada más que llevar")
	s.release(2)
	assert_eq(s.missing(id, "madera"), 1, "soltó: vuelve a faltar")
	assert_eq(s.place("castillo", Vector3.ZERO), -1, "solo lo que existe")

func test_con_todo_se_levanta_entre_varios() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(10, 0, 10))
	assert_eq(s.next_build(Vector3.ZERO), -1, "sin material no se construye")
	for who in 4:
		s.reserve_haul(id, "madera", who)
		assert_true(s.deliver(id, "madera", 1, who))
	assert_true(s.supplied(id))
	for who in 3: assert_true(s.reserve_build(id, 10 + who))
	assert_false(s.reserve_build(id, 20), "hasta tres a la vez")
	var done := []
	var seen := []
	s.finished.connect(func(x): done.append(x))
	s.changed.connect(func(x): seen.append(s.get_site(x).estado))
	var total: float = Sites.BUILDINGS.deposito.trabajo
	assert_false(s.work(id, total * 0.5, 10))
	assert_almost_eq(s.progress(id), 0.5, 0.001)
	assert_true(s.work(id, total * 0.5, 11), "terminada")
	assert_eq(s.get_site(id).estado, "lista")
	assert_eq(done, [id])
	assert_eq(seen[seen.size() - 1], "lista", "el último aviso ya la ve terminada")
	assert_eq(s.delivered("madera"), 4)

func test_las_obras_se_guardan() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(10, 2, 10), 0.7)
	s.reserve_haul(id, "madera", 1)
	s.deliver(id, "madera", 1, 1)
	var q := Sites.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_eq(q.sites.size(), 1)
	assert_eq(q.get_site(id).llego, {"madera": 1})
	assert_almost_eq(float(q.get_site(id).yaw), 0.7, 0.001)
	assert_eq(q.place("deposito", Vector3.ZERO), id + 1, "los ids siguen")

# ── Quién va ────────────────────────────────────────────────────────────────

func test_los_peones_llevan_material_y_despues_construyen() -> void:
	var st := _stocks(t.spawn, 4)
	var s := Sites.new()
	var id := s.place("deposito", t.spawn + Vector3(15, 0, 0))
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	var ctx := {"hour": 10.0, "camp": t.spawn, "from": t.spawn, "stocks": st, "sites": s, "day": 1}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "acarrear")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "entregar"])
	assert_eq(d.reserve_haul, [id, "madera"])
	var kid := Person.new()
	kid.born = Person.born_for(8.0, 1.0)
	assert_ne(Decider.choose(kid, ctx).why[0][0], "acarrear", "los chicos no")
	for who in 4:
		s.reserve_haul(id, "madera", who)
		s.deliver(id, "madera", 1, who)
	assert_eq(Decider.choose(p, ctx).why[0][0], "construir")

# ── En el bucle ─────────────────────────────────────────────────────────────

func _sim(pp: People, st: Stocks, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), t.spawn)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	return sim

func test_una_obra_entera_sin_perder_un_tronco() -> void:
	var st := _stocks(t.spawn, 6)
	var s := Sites.new()
	var id := s.place("deposito", t.spawn + Vector3(15, 0, 5))
	var pp := People.new()
	for k in 3:
		var p := pp.add(Person.new())
		p.born = Person.born_for(30.0, Clock.day)
		p.position = t.spawn + Vector3(k, 0, 0)
		p.needs = {}
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	for f in 3600:   # 2 minutos de juego
		sim.step(1.0 / 30.0)
		var carried := 0
		for p in pp.all(): carried += p.carry_n if p.carry == "madera" else 0
		assert_eq(st.amount("madera") + carried + s.delivered("madera"), 6, "ningún tronco se crea ni se pierde")
		if s.get_site(id).estado == "lista": break
	assert_eq(s.get_site(id).estado, "lista", "se terminó")
	assert_eq(st.amount("madera"), 2, "usó cuatro de los seis")
	for p in pp.all(): assert_false(p.plan.is_empty() and not p.walking, p.name + " no quedó trabado")

func test_interrumpido_con_el_material_vuelve_a_la_pila() -> void:
	var st := _stocks(t.spawn, 4)
	var s := Sites.new()
	var id := s.place("deposito", t.spawn + Vector3(40, 0, 0))
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = t.spawn
	p.needs = {}
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	for f in 900:
		sim.step(1.0 / 30.0)
		if p.carry == "madera": break
	assert_eq(p.carry, "madera")
	assert_eq(s.missing(id, "madera"), 3, "uno viene en camino")
	sim.interrupt(p)
	assert_eq(st.amount("madera"), 4, "volvió a la pila")
	assert_eq(s.missing(id, "madera"), 4, "y la obra lo vuelve a pedir")

# ── El depósito terminado ───────────────────────────────────────────────────

func test_el_deposito_trae_sus_pilas_y_su_cerca() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(50, 0, 50), PI * 0.5)
	var site := s.get_site(id)
	var piles := Sites.yard_piles(site)
	assert_eq(piles.map(func(e): return e[0]), ["madera", "piedra"])
	for e in piles:
		assert_lt(Vector2((e[1] as Transform3D).origin.x - 50, (e[1] as Transform3D).origin.z - 50).length(), 2.0, "adentro del corral")
	var fence := Sites.fence_obstacles(site)
	assert_eq(fence.size(), 5, "atrás, los costados y el frente a los dos lados del hueco")
	# Girado 90°: el frente mira a +X; el hueco del medio (abierto: 2,1 m) queda sin cerca y lo demás, cerrado
	var gap: float = float(Sites.BUILDINGS.deposito.abierto) * 0.5
	var inside := func(q: Vector3) -> bool:
		for ob in fence:
			var ring := NavBuilder.shape_of(ob)
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for v in ring:
				lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z))
				hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
			if q.x >= lo.x and q.x <= hi.x and q.z >= lo.y and q.z <= hi.y: return true
		return false
	var d: float = float(Sites.BUILDINGS.deposito.fondo) * 0.5
	var w: float = float(Sites.BUILDINGS.deposito.ancho) * 0.5
	assert_false(inside.call(Vector3(50 + d, 0, 50)), "el medio del frente, abierto")
	assert_false(inside.call(Vector3(50 + d, 0, 50 + gap - 0.05)), "todo el hueco")
	assert_true(inside.call(Vector3(50 + d, 0, 50 + gap + 0.3)), "al lado del hueco, cerca")
	assert_true(inside.call(Vector3(50 - d, 0, 50 + 1.0)), "atrás, cerca")
	assert_true(inside.call(Vector3(50, 0, 50 + w)), "el costado, cerca")
	assert_false(inside.call(Vector3(50, 0, 50)), "adentro, libre")

func test_al_cargar_cada_pila_vuelve_a_su_deposito() -> void:
	var st := Stocks.new()
	st.setup(_piles(t.spawn))
	var a := st.add_pile("madera", Transform3D(), Vector3(1, 0, 1), 7)   # el depósito 7 terminó primero
	var b := st.add_pile("madera", Transform3D(), Vector3(2, 0, 2), 3)
	st.piles[a].n = 5
	st.piles[b].n = 2
	var saved := st.save_state()
	var q := Stocks.new()
	q.setup(_piles(t.spawn))
	q.add_pile("madera", Transform3D(), Vector3(2, 0, 2), 3)   # al cargar, en el orden de la lista de obras
	q.add_pile("madera", Transform3D(), Vector3(1, 0, 1), 7)
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": saved}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_eq(q.piles[q.piles.size() - 1].n, 5, "la del 7")
	assert_eq(q.piles[q.piles.size() - 2].n, 2, "la del 3")

func test_lo_cosechado_va_a_la_pila_mas_cerca() -> void:
	var st := Stocks.new()
	st.setup(_piles(t.spawn))
	var far := st.drop_pile("madera", t.spawn)
	var near := st.add_pile("madera", Transform3D(Basis(), t.spawn + Vector3(80, 0, 0)), t.spawn + Vector3(80, 0, 2), 1)
	assert_eq(st.drop_pile("madera", t.spawn + Vector3(75, 0, 0)), near, "la del depósito junto al bosque")
	assert_eq(st.drop_pile("madera", t.spawn), far)

# ── Prioridad, cancelar, inalcanzable y la choza ────────────────────────────

func test_la_prioridad_alta_va_primero() -> void:
	var s := Sites.new()
	var near := s.place("deposito", Vector3(10, 0, 0))
	var far := s.place("deposito", Vector3(200, 0, 0))
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 9})[0], near, "sin prioridad, la más cerca")
	s.set_priority(far, 1)
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 9})[0], far, "con prioridad alta, esa primero")

## De lo que le falta a una obra, lo de la pila más cerca primero (la auditoría del 7-dic: en el orden de lo que
## pide, las tejas de un horno lejos, siempre con alguna libre, le quitaban el turno a la piedra y la mejora de la
## casa no terminaba nunca).
func test_de_lo_que_falta_va_primero_lo_de_la_pila_mas_cerca() -> void:
	var s := Sites.new()
	var id := s.place("choza", Vector3(10, 0, 0))
	var sd := s.get_site(id)
	sd.llego = s.pide_of(sd).duplicate()
	sd.trabajo = s.work_of(sd)
	sd.estado = "lista"
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_true(s.start_upgrade(id))
	var lejos := {"tablones": 120.0, "tejas": 130.0, "piedra": 20.0}
	var have := {"tablones": 9, "tejas": 4, "piedra": 9}
	assert_eq(s.next_haul(Vector3.ZERO, have)[1], "tablones", "sin las distancias, en el orden de lo que pide")
	var by_m := func(k: String, _at: Vector3) -> float: return float(lejos[k])
	assert_eq(s.next_haul(Vector3.ZERO, have, 0.0, {}, false, Callable(), by_m)[1], "piedra", "la piedra, que está a 20 m")
	s.reserve_haul(id, "piedra", 1)
	s.reserve_haul(id, "piedra", 2)
	assert_eq(s.next_haul(Vector3.ZERO, have, 0.0, {}, false, Callable(), by_m)[1], "tablones", "con la piedra en camino, lo que sigue más cerca")
	# Lo que no da antes de la noche (INF) no se lleva: si no queda otra cosa, otra obra
	lejos["tablones"] = INF
	assert_eq(s.next_haul(Vector3.ZERO, have, 0.0, {}, false, Callable(), by_m)[1], "tejas", "los tablones no dan: las tejas")
	var other := s.place("deposito", Vector3(60, 0, 0))
	lejos["tejas"] = INF
	lejos["madera"] = 30.0
	var h: Array = s.next_haul(Vector3.ZERO, have.merged({"madera": 9}), 0.0, {}, false, Callable(), by_m)
	assert_eq(h, [other, "madera"], "a la casa no le da nada antes de la noche: el depósito, más lejos")

func test_cancelar_devuelve_lo_que_le_llevaron() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(10, 0, 0))
	s.reserve_haul(id, "madera", 1)
	s.deliver(id, "madera", 1, 1)
	s.reserve_haul(id, "madera", 2)   # uno más en camino
	var gone := []
	s.removed.connect(func(x): gone.append(x))
	assert_eq(s.cancel(id), {"madera": 1})
	assert_true(s.get_site(id).is_empty())
	assert_eq(gone, [id])
	assert_false(s.deliver(id, "madera", 1, 2), "el que venía en camino no la encuentra (y lo devuelve él)")

func test_lo_que_no_se_alcanza_queda_de_lado_un_rato() -> void:
	var s := Sites.new()
	var id := s.place("deposito", Vector3(10, 0, 0))
	assert_true(s.mark_unreachable(id, 30.0), "la primera vez avisa")
	assert_false(s.mark_unreachable(id, 30.0), "la segunda no")
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 9}, 29.0), [], "mientras tanto, nadie va")
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 9}, 31.0)[0], id, "pasado el rato, se vuelve a intentar")

func test_si_el_camino_no_llega_avisa_y_nadie_se_traba() -> void:
	var st := _stocks(t.spawn, 4)
	var s := Sites.new()
	var id := s.place("deposito", t.spawn + Vector3(40, 0, 0))
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = t.spawn
	p.needs = {}
	var sim := _sim(pp, st, s)
	# Un camino que llega a la pila (cerca) pero no a la obra (lejos): como si estuviera del otro lado del agua
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		var to := Vector3(b.x, a.y, b.z)
		return PackedVector3Array([a, to if a.distance_to(to) < 20.0 else a.lerp(to, 0.4)])
	var said := []
	var cb := func(text: String, _kind: String): said.append(text)
	Events.notify.connect(cb)
	Clock.hour = 9.0
	for f in 1200: sim.step(1.0 / 30.0)
	Events.notify.disconnect(cb)
	assert_eq(said.filter(func(x): return "No llegan a la obra" in x).size(), 1, "avisa una sola vez")
	assert_true(s.blocked(id, sim.now_hours()))
	assert_eq(st.amount("madera") + (1 if p.carry == "madera" else 0), 4, "el tronco no se pierde")
	assert_false(p.plan.is_empty() and not p.walking, "no quedó trabado")

func test_en_la_choza_duermen_los_suyos() -> void:
	var s := Sites.new()
	var id := s.place("choza", t.spawn + Vector3(20, 0, 0), 0.0)
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	var sim := _sim(pp, _stocks(t.spawn, 0), s)
	sim.tents = [t.spawn + Vector3(0, 0, 9)]
	p.home = id
	assert_eq(sim.tent_of(p), sim.tents[0], "la choza en obra todavía no sirve: la carpa")
	for who in 6:
		s.reserve_haul(id, "madera", who)
		s.deliver(id, "madera", 1, who)
	s.reserve_build(id, 9)
	s.work(id, 999.0, 9)
	assert_eq(sim.tent_of(p), Sites.door_of(s.get_site(id)), "terminada, duerme en la choza")
	assert_eq(sim.bed_name(p), "su choza")
	# la puerta, afuera de la cabaña (su planta): con el patio (10-dic) queda adentro del radio, en la cabaña
	assert_gt(Sites.door_of(s.get_site(id)).distance_to(s.get_site(id).pos), float(Sites.BUILDINGS.choza.solido[1]) * 0.5 + Sites.SOLID_PAD, "la puerta, afuera de la cabaña")
	assert_lt(Sites.door_of(s.get_site(id)).distance_to(s.get_site(id).pos), Sites.BUILDINGS.choza.radio, "y adentro del patio")

## La choza terminada se recorta con su planta (un rectángulo girado como la casa), no con un
## círculo de 2,4 m que dejaba las esquinas afuera (pulido del 3-dic).
func test_la_choza_se_recorta_con_su_planta() -> void:
	var s := {"tipo": "choza", "pos": Vector3(100, 0, 100), "yaw": PI * 0.5}
	var obs := Sites.fence_obstacles(s)
	assert_eq(obs.size(), 1)
	var ring := NavBuilder.shape_of(obs[0])
	assert_eq(ring.size(), 4, "un rectángulo")
	var hx: float = float(Sites.BUILDINGS.choza.solido[0]) * 0.5
	var hz: float = float(Sites.BUILDINGS.choza.solido[1]) * 0.5
	# Girada 90°: el ancho de la casa queda sobre z del mundo
	var span_x := 0.0
	var span_z := 0.0
	for q in ring:
		span_x = maxf(span_x, absf(q.x - 100.0))
		span_z = maxf(span_z, absf(q.z - 100.0))
	assert_almost_eq(span_z, hx + Sites.SOLID_PAD, 0.01)
	assert_almost_eq(span_x, hz + Sites.SOLID_PAD, 0.01)
	# La puerta (donde se duerme) queda afuera de lo recortado
	var door := Sites.door_of(s)
	assert_true(Vector2(door.x - 100.0, door.z - 100.0).length() > hz + Sites.SOLID_PAD + 0.3, "se llega a la puerta")
