extends GutTest
## Replantar (pedido del usuario, 6-dic; como el guardabosques de Farthest Frontier): la casilla de la
## cabaña del leñador y de la leñera. Dónde planta (el lugar talado más cerca, en su zona, sin retoño
## ni otro que vaya), cuándo crece (a los Harvest.SPROUT_GROW_DAYS días vuelve a ser un árbol para
## talar), el tamaño del retoño, el guardado, quién planta (solo con la casilla y sin qué talar) y el
## viaje entero en el bucle.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0}
	return p

func _piles(center: Vector3) -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

## Tres árboles en la zona del leñador (a 6, 10 y 14 m), uno afuera (a 60 m) y una roca adentro.
func _world(tipo: String = "lenador") -> Dictionary:
	var lodge := Vector3(100, 0, 100)
	var plan := {"pine_large": [Transform3D(Basis(), lodge + Vector3(6, 0, 0)), Transform3D(Basis(), lodge + Vector3(10, 0, 0)),
		Transform3D(Basis(), lodge + Vector3(14, 0, 0)), Transform3D(Basis(), lodge + Vector3(60, 0, 0))],
		"roca_a": [Transform3D(Basis(), lodge + Vector3(0, 0, 5))]}
	var h := Harvest.new()
	h.build(plan)
	var s := Sites.new()
	var id := s.place(tipo, lodge)
	s.get_site(id).estado = "lista"
	var st := Stocks.new()
	st.setup(_piles(lodge + Vector3(-20, 0, 0)))
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id)
	return {"h": h, "s": s, "id": id, "st": st, "lodge": lodge}

func _tree_at(h: Harvest, at: Vector3) -> int:
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol" and Vector2(h.nodes[i].pos.x - at.x, h.nodes[i].pos.z - at.z).length() < 0.1: return i
	return -1

func _ctx(w: Dictionary, p: Person) -> Dictionary:
	return {"hour": 10.0, "camp": w.lodge + Vector3(-20, 0, 0), "from": p.position, "stocks": w.st, "harvest": w.h,
		"sites": w.s, "day": Clock.day, "water": [], "job": w.s.get_site(p.job)}

func test_planta_en_el_lugar_talado_mas_cerca_de_su_zona() -> void:
	var w := _world()
	var h: Harvest = w.h
	var near := _tree_at(h, w.lodge + Vector3(6, 0, 0))
	var mid := _tree_at(h, w.lodge + Vector3(10, 0, 0))
	var outside := _tree_at(h, w.lodge + Vector3(60, 0, 0))
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge), -1, "sin nada talado no hay dónde")
	h.gone[mid] = true
	h.gone[outside] = true
	for i in h.nodes.size():
		if h.nodes[i].tipo == "roca": h.gone[i] = true   # una roca picada no se replanta
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge), mid, "el talado de su zona (el de afuera no, la roca tampoco)")
	h.gone[near] = true
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge), near, "el más cerca")
	assert_true(h.reserve(near, 7, true), "el que va lo reserva")
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge), mid, "al que va otro no se va")
	assert_true(h.plant(near, 10, 7))
	assert_eq(h.reserved_by(7), -1, "plantar suelta la reserva")
	assert_true(h.plant(mid, 10))
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge), -1, "con retoño no se planta otra vez")
	assert_false(h.plant(mid, 11), "ni a mano")
	assert_false(h.plant(_tree_at(h, w.lodge + Vector3(14, 0, 0)), 11), "un árbol en pie no se planta")
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge, func(q: Vector3) -> bool: return true), -1, "lo peligroso se salta")

func test_el_retono_crece_a_los_dias_y_vuelve_a_ser_un_arbol() -> void:
	var w := _world()
	var h: Harvest = w.h
	var id := _tree_at(h, w.lodge + Vector3(6, 0, 0))
	h.gone[id] = true
	var grown := []
	h.regrown.connect(func(i: int): grown.append(i))
	assert_true(h.plant(id, 20))
	assert_eq(int(h.sprouts[id]), 20 + Harvest.SPROUT_GROW_DAYS)
	assert_eq(Harvest.SPROUT_GROW_DAYS, 14, "medio año (4 × 7 días)")
	assert_false(h.ready(id, 25), "el retoño no se tala")
	assert_eq(h.nearest_in(w.lodge, 24.0, "arbol", w.lodge, 25), _tree_at(h, w.lodge + Vector3(10, 0, 0)), "el leñador sigue con los que están en pie")
	assert_eq(h.grow(20 + Harvest.SPROUT_GROW_DAYS - 1), [], "el día antes, todavía no")
	assert_true(h.gone.has(id))
	assert_eq(h.grow(20 + Harvest.SPROUT_GROW_DAYS), [id], "a los 14 días crece")
	assert_false(h.gone.has(id), "ya no está talado")
	assert_false(h.sprouts.has(id))
	assert_true(h.ready(id, 40), "se puede talar otra vez")
	assert_eq(grown, [id], "avisa para dibujarlo entero y devolverle el obstáculo")

func test_el_tamano_del_retono() -> void:
	var ready := 30
	var day0 := ready - Harvest.SPROUT_GROW_DAYS
	assert_almost_eq(Harvest.sapling_scale(ready, day0), Harvest.SPROUT_SCALE_MIN, 0.001, "recién plantado, chiquito")
	assert_true(Harvest.sapling_scale(ready, day0 + 7) > Harvest.sapling_scale(ready, day0 + 1), "crece con los días")
	assert_true(Harvest.sapling_scale(ready, ready - 1) <= Harvest.SPROUT_SCALE_MAX, "el día antes, todavía un arbolito")
	assert_eq(Harvest.sapling_scale(ready, ready), 1.0, "crecido, entero")
	assert_true(Harvest.sprout_grown(ready, ready + 3))
	assert_false(Harvest.sprout_grown(ready, ready - 1))

func test_con_retonos_la_zona_no_esta_agotada() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	assert_true(h.exhausted(w.lodge, 24.0, "arbol"))
	h.plant(_tree_at(h, w.lodge + Vector3(6, 0, 0)), 3)
	assert_false(h.exhausted(w.lodge, 24.0, "arbol"), "un retoño vuelve: no avisa que se agotó")
	assert_eq(h.sprouts_in(w.lodge, 24.0), 1)
	assert_eq(h.left_in(w.lodge, 24.0, "arbol", 3), 0, "pero no hay qué talar")

func test_los_retonos_se_guardan_con_su_dia() -> void:
	var w := _world()
	var h: Harvest = w.h
	var id := _tree_at(h, w.lodge + Vector3(10, 0, 0))
	h.gone[id] = true
	h.plant(id, 5)
	var q: Harvest = _world().h
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"c": h.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.c)
	assert_true(q.gone.has(id))
	assert_eq(int(q.sprouts.get(id, -1)), 5 + Harvest.SPROUT_GROW_DAYS, "cuánto le falta")
	q.load_state({"cosechadas": [], "retonos": {str(id): 9}})
	assert_false(q.sprouts.has(id), "un retoño en un lugar no talado no vale")

func test_la_casilla_se_guarda_con_la_obra() -> void:
	var s := Sites.new()
	var wood := s.place("lenador", Vector3(10, 0, 10))
	var axe := s.place("lenera", Vector3(40, 0, 10))
	var hunt := s.place("cazador", Vector3(70, 0, 10))
	s.set_replant(wood, true)
	s.set_replant(axe, true)
	s.set_replant(hunt, true)
	assert_false(bool(s.get_site(hunt).get("replantar", false)), "el cazador no tala")
	var q := Sites.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_true(bool(q.get_site(wood).get("replantar", false)), "la cabaña del leñador")
	assert_true(bool(q.get_site(axe).get("replantar", false)), "la leñera")
	assert_false(bool(q.get_site(hunt).get("replantar", false)))

func test_sin_que_talar_planta_solo_con_la_casilla() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var d := Decider.choose(p, _ctx(w, p))
	assert_eq(d.why[0][0], "puesto", "sin la casilla espera, como siempre")
	w.s.set_replant(w.id, true)
	d = Decider.choose(p, _ctx(w, p))
	assert_eq(d.why[0][0], "oficio", "con la casilla, planta")
	assert_eq(d.plan[1].k, "plantar")
	assert_eq(int(d.reserve_node), _tree_at(h, w.lodge + Vector3(6, 0, 0)), "en el talado más cerca")
	assert_true(d.reserve_job)
	# Con un árbol en pie, tala (planta cuando no hay qué talar)
	h.gone.erase(_tree_at(h, w.lodge + Vector3(14, 0, 0)))
	d = Decider.choose(p, _ctx(w, p))
	assert_eq(d.plan[1].k, "trabajar", "con qué talar, tala")

func test_el_lenador_planta_en_el_bucle() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	w.s.set_replant(w.id, true)
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	w.s.set_cupo(w.id, 1)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), w.lodge + Vector3(-20, 0, 0))
	sim.stocks = w.st
	sim.harvest = h
	sim.sites = w.s
	add_child_autofree(sim)
	Clock.hour = 9.0
	for f in 3600:   # 2 minutos de juego
		sim.step(1.0 / 30.0)
		if h.sprouts.size() >= 2: break
	assert_eq(p.job, w.id)
	assert_true(h.sprouts.size() >= 2, "plantó retoños en los lugares talados de su zona")
	assert_false(h.sprouts.has(_tree_at(h, w.lodge + Vector3(60, 0, 0))), "no fuera de su zona")
	assert_true(int(sim.stats.get("plantados", 0)) >= 2)

## Nunca en la planta de una obra, en un camino ni en un campo (lo que investigó el coordinador: en
## Farthest Frontier critican que la zona pisa huertos).
func test_no_planta_en_la_planta_de_una_obra() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	w.s.set_replant(w.id, true)
	var near := _tree_at(h, w.lodge + Vector3(6, 0, 0))
	var mid := _tree_at(h, w.lodge + Vector3(10, 0, 0))
	var hut: int = w.s.place("choza", w.lodge + Vector3(6, 0, 0))   # una choza encima del talado más cerca
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var d := Decider.choose(p, _ctx(w, p))
	assert_eq(d.plan[1].k, "plantar")
	assert_ne(int(d.reserve_node), near, "no debajo de la choza")
	assert_true(Decider.replant_free(w.lodge + Vector3(14, 0, 0), _ctx(w, p)))
	assert_false(Decider.replant_free(w.lodge + Vector3(6, 0, 0), _ctx(w, p)), "la planta de la obra")
	w.s.get_site(hut).talar = [mid]   # lo talado para levantarla tampoco
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge, Callable(), {mid: true}), near, "lo excluido se salta")
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge, func(q: Vector3) -> bool: return not Decider.replant_free(q, _ctx(w, p)), {mid: true}), _tree_at(h, w.lodge + Vector3(14, 0, 0)))

func test_el_retono_debajo_de_una_obra_se_arranca() -> void:
	var w := _world()
	var h: Harvest = w.h
	var id := _tree_at(h, w.lodge + Vector3(14, 0, 0))
	h.gone[id] = true
	h.plant(id, 4)
	w.s.place("choza", w.lodge + Vector3(14, 0, 0))   # después se levanta una choza encima
	assert_false(Decider.replant_free(h.nodes[id].pos, {"sites": w.s}))
	h.uproot(id)
	assert_false(h.sprouts.has(id), "se arranca")
	assert_true(h.gone.has(id), "y el lugar queda talado: no crece un árbol adentro de la choza")
	assert_eq(h.grow(4 + Harvest.SPROUT_GROW_DAYS), [])

## Plantar vale apenas más que esperar: con su casa en dos atados y −3° va por leña, no planta (el revisor
## del 6-dic: con JOB_SCORE, 0,6, plantaba; la leña con frío valía 0,59). Con la casa bien, planta.
func test_la_lena_de_su_casa_va_antes_que_plantar() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	var st: Stocks = w.st
	for i in st.piles.size():
		if st.piles[i].tipo == "leña": st.deposit_at(i, "leña", 10)
	var s: Sites = w.s
	var hut := s.place("choza", w.lodge + Vector3(-12, 0, 0))
	s.get_site(hut).estado = "lista"
	s.season = 3
	s.store_food(hut, "nabo", 10)
	s.store_firewood(hut, 2)
	s.set_replant(w.id, true)
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.needs["calor"] = 100.0
	p.job = w.id
	p.home = hut
	var ctx := _ctx(w, p)
	ctx["day"] = 25
	ctx["air"] = -3.0
	ctx["home"] = s.get_site(hut)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "abastecer", "con la casa en dos atados y −3°, primero la leña: %s" % str(d.why.slice(0, 3)))
	s.store_firewood(hut, 8)
	ctx["air"] = 10.0
	d = Decider.choose(p, ctx)
	assert_eq(d.plan[1].k, "plantar", "con la casa bien, planta: %s" % str(d.why.slice(0, 3)))

## Dónde no se planta: la huella entera de la obra (la de FellingView) y un metro, los caminos y los campos.
## El revisor del 6-dic: con el radio de la planta y 1,5 quedaba un retoño a 4 m de una choza (la puerta a
## 3,1) y entre las tumbas del cementerio de 11×5; las ramas de camino y campo no se probaban.
func test_no_planta_en_la_huella_ni_en_caminos_ni_campos() -> void:
	var s := Sites.new()
	var hut := s.place("choza", Vector3(0, 0, 0))
	var ctx := {"sites": s}
	var foot := maxf(Sites.cover_radius("choza", s.get_site(hut)), Sites.clearing_radius("choza"))
	assert_false(Decider.replant_free(Vector3(4, 0, 0), ctx), "a 4 m de la choza, no")
	assert_false(Decider.replant_free(Vector3(foot + 0.9, 0, 0), ctx), "pegado a la huella, no")
	assert_true(Decider.replant_free(Vector3(foot + 1.1, 0, 0), ctx), "pasando la huella y un metro, sí")
	var cem := s.place_cemetery(Vector3(100, 0, 0), 0.0, 11, 5)
	var r := Sites.radius_of(s.get_site(cem))
	assert_gt(r, float(Sites.BUILDINGS.cementerio.radio) + 1.5, "el trazado es más grande que el del tipo")
	assert_false(Decider.replant_free(Vector3(100.0 + r * 0.95, 0, 0), ctx), "entre las tumbas del trazado, no")
	# El camino y el campo
	var roads := Roads.new()
	var path := Roads.curve([Vector3(0, 0, 50), Vector3(40, 0, 50)])
	roads.add(path, [])
	assert_false(Decider.replant_free(Vector3(20, 0, 50.5), {"roads": roads}), "en el camino, no")
	assert_true(Decider.replant_free(Vector3(20, 0, 58), {"roads": roads}), "lejos del camino, sí")
	var fl := Fields.new()
	fl.add(Vector3(0, 0, -60), 0.0, 5, 4)
	assert_false(Decider.replant_free(Vector3(0, 0, -60), {"fields": fl}), "en el campo, no")
	assert_true(Decider.replant_free(Vector3(0, 0, -90), {"fields": fl}), "lejos del campo, sí")

## Lo que no se alcanza queda de lado un rato (el revisor del 6-dic: después de tres intentos plantaba
## desde donde quedó, del otro lado del agua). replant_spot lo salta mientras dure.
func test_donde_no_llegan_a_plantar_queda_de_lado() -> void:
	var w := _world()
	var h: Harvest = w.h
	var near := _tree_at(h, w.lodge + Vector3(6, 0, 0))
	var mid := _tree_at(h, w.lodge + Vector3(10, 0, 0))
	h.gone[near] = true
	h.gone[mid] = true
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), w.lodge)
	sim.sites = w.s
	sim.harvest = h
	add_child_autofree(sim)
	p.plan = [Plan.go_to(h.nodes[near].pos, "va a plantar"), Plan.plant(near, PeopleBalance.PLANT_S, h.nodes[near].pos, "planta un retoño", w.id)]
	p.step = 0
	assert_true(sim._unreachable_work(p), "plantar es trabajo que puede quedar de lado")
	var now := sim.now_hours()
	assert_true(h.blocked(near, now))
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge, Callable(), {}, now), mid, "el que no se alcanza, de lado: el que sigue")
	assert_eq(h.replant_spot(w.lodge, 24.0, w.lodge, Callable(), {}, now + Sites.UNREACHABLE_HOURS + 0.1), near, "pasado el rato, vuelve")

## La distancia antes que lo caro: el resultado es el mismo y `skip` solo se mira para lo que queda más cerca.
func test_replant_spot_mira_lo_caro_solo_para_lo_mas_cerca() -> void:
	var w := _world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	var calls := [0]
	var far := _tree_at(h, w.lodge + Vector3(14, 0, 0))
	var got := h.replant_spot(w.lodge, 24.0, w.lodge, func(q: Vector3) -> bool:
		calls[0] += 1
		return false)
	assert_eq(got, _tree_at(h, w.lodge + Vector3(6, 0, 0)))
	assert_eq(calls[0], 1, "los talados van del más cerca al más lejos: lo caro, solo para el primero (antes, para los tres)")
	got = h.replant_spot(w.lodge, 24.0, w.lodge, func(q: Vector3) -> bool: return q.x < w.lodge.x + 12.0)
	assert_eq(got, far, "salta los cercanos que no sirven")
