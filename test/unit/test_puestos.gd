extends GutTest
## El paso 9.3 (docs/ALDEANOS.md): los puestos. Los cupos que se llenan solos dejando peones
## libres, primero la comida; lo que fija el jugador no se toca; quién va (el adulto libre más
## cerca, nunca un chico ni un anciano); el que tiene puesto trabaja en su zona y no hace de
## peón; con la zona vacía espera y dice por qué; el leñador entero en el bucle; el guardado.

func _adult(pp: People, at: Vector3, years: float = 30.0) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(years, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0}
	return p

## Una obra ya terminada (como si la hubieran levantado).
func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _stocks_with(piles: Array) -> Stocks:
	var st := Stocks.new()
	st.setup(piles)
	return st

## Una pila de cada cosa cerca del campamento (como en las otras pruebas).
func _piles(center: Vector3) -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

# ── Los cupos ───────────────────────────────────────────────────────────────

func test_el_automatico_deja_peones_libres_y_la_comida_va_primero() -> void:
	var s := Sites.new()
	var wood := _built(s, "lenador", Vector3(10, 0, 10))
	var food := _built(s, "recolectora", Vector3(40, 0, 10))
	var places := Jobs.workplaces(s)
	assert_eq(places[0].id, food, "la recolectora primero, aunque la pusieron después")
	var c := Jobs.cupos(places, 4)   # 4 adultos: 2 quedan de peones, 2 van a la comida
	assert_eq(c[food], 2)
	assert_eq(c[wood], 0)
	c = Jobs.cupos(places, 8)
	assert_eq(c[food], 2)
	assert_eq(c[wood], 2, "con 8, los dos llenos y quedan 4 peones")
	c = Jobs.cupos(places, 2)
	assert_eq(c[food] + c[wood], 0, "con 2, todos de peones (los que construyen)")

func test_lo_que_fija_el_jugador_no_se_toca() -> void:
	var s := Sites.new()
	var wood := _built(s, "lenador", Vector3(10, 0, 10))
	var food := _built(s, "recolectora", Vector3(40, 0, 10))
	s.set_cupo(wood, 1)
	assert_false(s.get_site(wood).auto, "con + o − deja de ser automático")
	var c := Jobs.cupos(Jobs.workplaces(s), 8)
	assert_eq(c[wood], 1, "el leñador, lo que fijó")
	assert_eq(c[food], 2)
	s.set_cupo(wood, 9)
	assert_eq(s.get_site(wood).cupo, 2, "no más que sus puestos")
	s.set_auto(wood, true)
	assert_eq(Jobs.cupos(Jobs.workplaces(s), 8)[wood], 2, "vuelto a automático, se llena solo")

# ── Quién va ────────────────────────────────────────────────────────────────

## Los ancianos conservan su oficio (11.5·1, como Farthest Frontier: decidido con el usuario el 4-dic).
func test_va_el_adulto_libre_mas_cerca_y_nunca_un_chico() -> void:
	var s := Sites.new()
	var wood := _built(s, "lenador", Vector3(0, 0, 0))
	var pp := People.new()
	var near := _adult(pp, Vector3(5, 0, 0))
	var mid := _adult(pp, Vector3(20, 0, 0))
	var far := _adult(pp, Vector3(60, 0, 0))
	var farther := _adult(pp, Vector3(90, 0, 0))
	var kid := _adult(pp, Vector3(1, 0, 0), 8.0)
	var old := _adult(pp, Vector3(2, 0, 0), 70.0)
	var ch := Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(near.job, wood)
	assert_eq(old.job, wood, "los dos más cerca: un anciano también tiene oficio")
	assert_eq(mid.job, -1, "los demás, de peones")
	assert_eq(far.job, -1)
	assert_eq(farther.job, -1)
	assert_eq(kid.job, -1, "los chicos no trabajan")
	assert_eq(ch.size(), 2, "dos cambios")
	assert_eq(Jobs.title("lenador", "f"), "leñadora")
	# El jugador baja a uno: se va el más lejos
	s.set_cupo(wood, 1)
	Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(old.job, wood)
	assert_eq(near.job, -1, "bajó el cupo: el más lejos vuelve a peón")
	# Sin el edificio (cuando exista demoler), sin puesto
	s.sites.erase(s.get_site(wood))
	Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(old.job, -1)

func test_una_obra_sin_terminar_no_tiene_puestos() -> void:
	var s := Sites.new()
	s.place("lenador", Vector3.ZERO)
	var pp := People.new()
	for k in 6: _adult(pp, Vector3(k * 3, 0, 0))
	Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(pp.all().filter(func(p): return p.job >= 0).size(), 0)

# ── Qué hace el que tiene puesto ────────────────────────────────────────────

func _zone_world() -> Dictionary:
	# Un árbol adentro de la zona del leñador, uno afuera y marcado por el jugador, y una mata
	var lodge := Vector3(100, 0, 100)
	var plan := {"pine_large": [Transform3D(Basis(), lodge + Vector3(8, 0, 0)), Transform3D(Basis(), lodge + Vector3(60, 0, 0))],
		"mata_bayas": [Transform3D(Basis(), lodge + Vector3(-6, 0, 0))]}
	var h := Harvest.new()
	h.build(plan)
	var s := Sites.new()
	var id := _built(s, "lenador", lodge)
	var st := _stocks_with(_piles(lodge + Vector3(-20, 0, 0)))
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id)
	return {"h": h, "s": s, "id": id, "st": st, "lodge": lodge}

func _ctx(w: Dictionary, p: Person) -> Dictionary:
	var job: Dictionary = w.s.get_site(p.job) if p.job >= 0 else {}
	return {"hour": 10.0, "camp": w.lodge + Vector3(-20, 0, 0), "from": p.position, "stocks": w.st, "harvest": w.h,
		"sites": w.s, "day": Clock.day, "water": [], "job": job}

func test_el_leñador_tala_en_su_zona_y_no_hace_de_peon() -> void:
	var w := _zone_world()
	var h: Harvest = w.h
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var outside := 1   # el árbol de afuera (el segundo del pino)
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol" and h.nodes[i].pos.x > w.lodge.x + 30: outside = i
	h.mark([outside], true)   # el jugador marcó uno lejos: eso es para los peones
	var d := Decider.choose(p, _ctx(w, p))
	assert_eq(d.why[0][0], "oficio", "trabaja en su puesto")
	var tree: int = d.reserve_node
	assert_true(h.nodes[tree].pos.x < w.lodge.x + 30, "el de su zona, no el marcado de afuera")
	assert_true(d.reserve_job, "lo reserva un oficio (no está marcado)")
	assert_eq(d.plan[1].get("oficio"), w.id)
	assert_true(h.reserve(tree, p.id, true), "se puede reservar sin marca")
	assert_false(h.reserve(tree, 99), "un peón no lo puede reservar: no está marcado")
	assert_false(d.why.any(func(x): return x[0] == "cosechar"), "no hace de peón aunque haya algo marcado")
	# Un peón sí va a lo marcado
	var q := _adult(pp, w.lodge + Vector3(0, 0, -4))
	assert_eq(Decider.choose(q, _ctx(w, q)).why[0][0], "cosechar")

func test_con_la_zona_vacia_espera_en_su_puesto_y_dice_por_que() -> void:
	var w := _zone_world()
	var h: Harvest = w.h
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol": h.gone[i] = true
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var d := Decider.choose(p, _ctx(w, p))
	assert_eq(d.why[0][0], "puesto")
	assert_string_contains(Plan.describe(d.plan[1]), "no queda nada en su zona")
	assert_eq(h.left_in(w.lodge, 24.0, "arbol", Clock.day), 0)

func test_el_leñador_entero_en_el_bucle_sin_perder_un_tronco() -> void:
	var w := _zone_world()
	var h: Harvest = w.h
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	w.s.set_cupo(w.id, 1)   # uno solo: con el automático no lo pondría (deja dos peones libres)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), w.lodge + Vector3(-20, 0, 0))
	sim.stocks = w.st
	sim.harvest = h
	sim.sites = w.s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var own: int = -1
	for i in w.st.piles.size():
		if int(w.st.piles[i].get("obra", -1)) == w.id: own = i
	for f in 3600:   # 2 minutos de juego
		sim.step(1.0 / 30.0)
		if w.st.piles[own].n >= 1: break
	assert_eq(p.job, w.id, "el reparto lo puso de leñador (el cupo fijado en 1)")
	assert_eq(int(w.st.piles[own].n), 1, "el tronco quedó en la pila de la cabaña")
	assert_eq(w.st.amount("madera"), 1, "y no apareció otro")
	assert_eq(sim.stats.harvested, 1)

## El que iba a esperar al campamento y en el camino le dan un puesto va a trabajar, no a esperar
## (sonda_puestos: el recolector caminó y esperó en el campamento de 9 a 15).
func test_con_puesto_nuevo_deja_de_ir_a_esperar() -> void:
	var w := _zone_world()
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	w.s.set_cupo(w.id, 1)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), w.lodge + Vector3(-60, 0, 0))
	sim.stocks = w.st
	sim.harvest = w.h
	sim.sites = w.s
	add_child_autofree(sim)
	Clock.hour = 9.0
	p.plan = [Plan.go_to(w.lodge + Vector3(-60, 0, 0), "va al campamento"), Plan.wait(40.0, "espera en el campamento")]
	sim.jobs_dirty = true
	for f in 10: sim.step(1.0 / 30.0)
	assert_eq(p.job, w.id, "le dieron el puesto")
	assert_true(p.plan.any(func(st): return st.get("k") == "trabajar"), "y va a trabajar: %s" % str(p.plan.map(func(x): return x.get("que"))))
	assert_eq(sim.stats.interrupts, 1, "cortó la espera una vez")

# ── Guardar ─────────────────────────────────────────────────────────────────

func test_los_cupos_y_los_puestos_se_guardan() -> void:
	var s := Sites.new()
	var wood := _built(s, "lenador", Vector3(10, 0, 10))
	s.set_cupo(wood, 1)
	var q := Sites.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_eq(q.get_site(wood).cupo, 1)
	assert_false(q.get_site(wood).auto)
	var p := Person.new()
	p.job = wood
	var r := Person.new()
	r.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": p.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	assert_eq(r.job, wood)

func test_la_recolectora_entera_en_el_bucle() -> void:
	var hut_at := Vector3(200, 0, 200)
	var plan := {"mata_bayas": [Transform3D(Basis(), hut_at + Vector3(-7, 0, 3))]}
	var h := Harvest.new()
	h.build(plan)
	var s := Sites.new()
	var id := _built(s, "recolectora", hut_at)
	s.set_cupo(id, 1)
	var st := _stocks_with(_piles(hut_at + Vector3(-20, 0, 0)))
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id)
	var pp := People.new()
	var p := _adult(pp, hut_at + Vector3(0, 0, 4))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), hut_at + Vector3(-20, 0, 0))
	sim.stocks = st
	sim.harvest = h
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var own := -1
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id: own = i
	var seen: Array = []
	for f in 3600:
		sim.step(1.0 / 30.0)
		var w := "%s:%s" % [p.current_step().get("k", "?"), p.current_step().get("que", "")]
		if seen.is_empty() or seen[seen.size() - 1] != w: seen.append(w)
		if int(st.piles[own].n) >= 1: break
	assert_eq(p.job, id)
	assert_eq(int(st.piles[own].n), PeopleBalance.HARVEST.bayas.n, "las bayas de la mata, en la pila de la choza · %s" % str(seen.slice(0, 12)))

## Mover la zona (el "retarget" de Farthest Frontier): el oficio trabaja donde la puso el jugador,
## no alrededor del edificio; no más lejos que ZONE_MOVE_MAX; y se guarda.
func test_la_zona_se_mueve_y_trabaja_ahi() -> void:
	var w := _zone_world()
	var h: Harvest = w.h
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var far_tree := -1
	for i in h.nodes.size():
		if h.nodes[i].tipo == "arbol" and h.nodes[i].pos.x > w.lodge.x + 30: far_tree = i
	var c: Vector3 = w.s.set_zone(w.id, h.nodes[far_tree].pos)
	assert_almost_eq(c.x, h.nodes[far_tree].pos.x, 0.01, "la zona quedó sobre el árbol lejano (a 60 m)")
	var d := Decider.choose(p, _ctx(w, p))
	assert_eq(d.reserve_node, far_tree, "trabaja en la zona nueva, no alrededor del edificio")
	var too_far: Vector3 = w.s.set_zone(w.id, w.lodge + Vector3(500, 0, 0))
	assert_almost_eq(Vector2(too_far.x - w.lodge.x, too_far.z - w.lodge.z).length(), Sites.ZONE_MOVE_MAX, 0.01, "no más lejos que el tope")
	var q := Sites.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": w.s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_almost_eq(Sites.zone_center(q.get_site(w.id)).x, too_far.x, 0.01, "se guarda")
	w.s.set_zone(w.id, w.lodge)
	assert_false(w.s.get_site(w.id).has("zona_c"), "clic sobre el edificio: vuelve alrededor")

## La ventana de oficios: cuántos trabajan de cuántos puestos, los peones libres, y "+" y "−"
## que suben o bajan el cupo del edificio de ese oficio que tenga lugar.
func test_la_ventana_de_oficios() -> void:
	var s := Sites.new()
	var a := _built(s, "lenador", Vector3(0, 0, 0))
	var b := _built(s, "lenador", Vector3(60, 0, 0))
	var pp := People.new()
	for k in 6: _adult(pp, Vector3(k * 5, 0, 0))
	_adult(pp, Vector3(3, 0, 0), 8.0)   # un chico: no es peón
	Jobs.assign(pp.all(), s, float(Clock.day))
	var sm := ProfessionsWindow.summary(pp.all(), s, float(Clock.day))
	assert_eq(sm.oficios.lenador.puestos, 4, "dos cabañas de dos")
	assert_eq(sm.oficios.lenador.trabajan, 4, "6 adultos: 4 leñadores y 2 libres")
	assert_eq(sm.peones, 2)
	assert_eq(sm.oficios.recolectora.puestos, 0, "sin choza, sin puestos")
	assert_true(ProfessionsWindow.lower(s, "lenador"))
	assert_eq(s.get_site(a).cupo + s.get_site(b).cupo, 3, "uno menos")
	assert_true(ProfessionsWindow.raise(s, "lenador"))
	assert_eq(s.get_site(a).cupo + s.get_site(b).cupo, 4)
	assert_false(ProfessionsWindow.raise(s, "lenador"), "llenos: no hay dónde")
	assert_false(ProfessionsWindow.raise(s, "recolectora"), "sin edificio no hay dónde")

## Otro viaje solo si le da para volver a su cama antes de la noche (la auditoría del 7-dic: el recolector que vive lejos
## juntaba hasta las 19.54 y caminaba cinco horas de noche; se levantaba con hambre y la comida a dos horas).
func test_sigue_trabajando_aunque_la_cama_quede_lejos() -> void:
	var w := _zone_world()
	var pp := People.new()
	var p := _adult(pp, w.lodge + Vector3(0, 0, 4))
	p.job = w.id
	var ctx := _ctx(w, p)
	ctx["tent"] = w.lodge + Vector3(0, 0, 150)   # su cama, a 150 m: 5 h de camino
	ctx["hour"] = 10.0
	assert_eq(Decider.choose(p, ctx).why[0][0], "oficio", "a las 10, tala")
	ctx["hour"] = 15.0
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio", "a las 15 también: ya no hay hora de acostarse (7-dic)")
	ctx["tent"] = w.lodge + Vector3(0, 0, 6)   # con la cama al lado, sí
	assert_eq(Decider.choose(p, ctx).why[0][0], "oficio", "con la cama al lado, a las 15 sigue")

# ── Los avisos (la partida jugada del 10-dic) ───────────────────────────────

func test_quien_pasa_de_un_edificio_a_otro_no_vuelve_a_peon() -> void:
	# Ilda (1) y Teodric (2) salen del leñador (5) y entran al granero (9); Teresa (3) queda sin puesto
	var said := Jobs.notices([[1, 5, -1], [2, 5, -1], [3, 7, -1], [1, -1, 9], [2, -1, 9]])
	assert_eq(said.started, {9: [1, 2]}, "los dos empiezan en el granero")
	assert_eq(said.back, [3], "solo Teresa vuelve a peón")

func test_los_avisos_sin_cambios_de_edificio() -> void:
	var said := Jobs.notices([[4, -1, 2], [6, 2, -1]])
	assert_eq(said.started, {2: [4]})
	assert_eq(said.back, [6])
	assert_eq(Jobs.notices([]), {"started": {}, "back": []}, "sin cambios no se avisa nada")

func test_el_aviso_con_el_reparto_de_verdad() -> void:
	# El leñador fijado en 0 suelta a su gente y el depósito (automático) la toma: nadie "vuelve a peón"
	var pp := People.new()
	var s := Sites.new()
	var wood := _built(s, "lenador", Vector3(10, 0, 10))
	var a := _adult(pp, Vector3(12, 0, 10))
	var b := _adult(pp, Vector3(13, 0, 10))
	for i in 3: _adult(pp, Vector3(50 + i, 0, 50))
	s.set_cupo(wood, 2)
	Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(a.job, wood)
	assert_eq(b.job, wood)
	s.set_cupo(wood, 0)
	var store := _built(s, "deposito", Vector3(14, 0, 10))
	var ch := Jobs.assign(pp.all(), s, float(Clock.day))
	var said := Jobs.notices(ch)
	assert_true(said.started.has(store), "el depósito toma gente: %s" % [ch])
	for pid in said.started.get(store, []): assert_false(said.back.has(pid), "quien entró al depósito no vuelve a peón")
