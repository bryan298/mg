extends GutTest
## Las fases 4, 5 y 6 de la auditoría de Gemini (8-dic), la parte de la gente y las decisiones: lo que se pierde al
## cargar un plan, las reservas que se quedaban cortas, la comida que no se alcanza, la presa cargada desde lejos, el
## cuerpo en una guarida y el alcance del rescate.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size():
		st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
		st.piles[i].inicial = int(st.piles[i].n)
	return st

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _sim(pp: People, st: Stocks, s: Sites, camp: Vector3) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), camp)
	sim.stocks = st
	sim.sites = s
	sim.water = [{"uso": camp + Vector3(-8, 0, 0), "mira": camp + Vector3(-10, 0, 0), "nombre": "del pozo"}]
	add_child_autofree(sim)
	return sim

## Fase 4 (#2, #3, #9): lo que un paso trae de más no se pierde al cargar (la casa del herido, la pila del mercader,
## el viaje de leña y las marcas de los arreglos de hoy).
func test_al_cargar_los_pasos_conservan_lo_suyo() -> void:
	var lay := Plan.rest(60.0, "repone sus heridas en la choza")
	lay["casa"] = 7
	var store := Plan.store_home(3, Vector3.ZERO, "guarda carbón en su choza")
	store["fuego"] = true
	var drop := Plan.drop(Vector3.ZERO, "deja paños en el puesto", 12)
	var far := Plan.sleep("duerme en su choza")
	far["lejos"] = true
	var pause := Plan.wait(15.0, "no llega: el camino no da")
	pause["pausa"] = true
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify([lay, store, drop, far, pause])))
	assert_eq(back.size(), 5)
	assert_eq(SaveGame.whole(back[0], "casa", -1), 7, "la casa del herido")
	assert_true(back[1].get("fuego", false) == true, "el viaje de combustible")
	assert_eq(SaveGame.whole(back[2], "pila", -1), 12, "la pila del puesto")
	assert_true(back[3].get("lejos", false) == true and back[4].get("pausa", false) == true, "las marcas")

## Fase 4 (#7): al cargar, el sin casa despierto también tiene su manta tendida.
func test_al_cargar_el_despierto_tiene_su_manta() -> void:
	var pp := People.new()
	var a := _adult(pp, Vector3(3, 0, 3))
	a.plan = [Plan.wait(60.0, "junta bayas")]
	a.step = 0
	var sim := _sim(pp, _stocks(Vector3.ZERO, {}), Sites.new(), Vector3.ZERO)
	sim.mantas = [Vector3(10, 0, 0), Vector3(12, 0, 0)]
	sim.restore_mantas()
	assert_eq(sim.mantas_in_use().size(), 1, "la suya, tendida")

## Fase 5 (#2): la leña y la despensa reservan lo que se llevan, no una.
func test_la_leña_y_la_despensa_reservan_todo_lo_que_llevan() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp, {"leña": 10, "galleta": 20})
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_water(hut, PeopleBalance.HOME_WATER)
	var pp := People.new()
	var a := _adult(pp, Vector3(5, 0, 5))
	a.home = hut
	var ctx := {"hour": 9.0, "camp": camp, "from": a.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	var d := Decider.choose(a, ctx)
	assert_eq(String(d.why[0][0]), "abastecer", "con frío y la casa sin leña, la trae (fase 12 de Gemini: los if escondían los assert)")
	assert_eq(int(d.get("reserve_n", 1)), PeopleBalance.FIREWOOD_CARRY, "los dos atados")
	s.store_fuel(hut, "leña", 8)
	d = Decider.choose(a, ctx.merged({"air": 15.0, "hour": 14.0}, true))
	assert_eq(String(d.why[0][0]), "despensa")
	assert_eq(int(d.get("reserve_n", 1)), PeopleBalance.FOOD_CARRY, "las raciones que lleva")

## Fase 5 (#7): la pila que no alcanza (o en una guarida) no se elige; la otra, sí.
func test_la_pila_que_no_alcanza_no_se_elige() -> void:
	var st := _stocks(Vector3.ZERO, {"galleta": 10})
	var near := -1
	for i in st.piles.size():
		if st.piles[i].tipo == "galleta": near = i
	var far := st.add_pile("galleta", Transform3D(Basis(), Vector3(60, 0, 0)), Vector3(58, 0, 0))
	st.deposit_at(far, "galleta", 5)
	assert_eq(Decider.food_pile(st, "galleta", Vector3.ZERO, {}), near, "la de al lado")
	var ctx := {"pile_ok": func(i: int) -> bool: return i != near}
	assert_eq(Decider.food_pile(st, "galleta", Vector3.ZERO, ctx), far, "la de al lado no la alcanza: la otra")
	ctx = {"danger": func(q: Vector3) -> bool: return q.x < 30.0}
	assert_eq(Decider.food_pile(st, "galleta", Vector3.ZERO, ctx), far, "la de al lado está en la guarida: la otra")
	# Y el que no llegó a tomar de una pila la veta un rato
	var pp := People.new()
	var p := _adult(pp, Vector3(0, 0, 0))
	var sim := _sim(pp, st, Sites.new(), Vector3.ZERO)
	var take := Plan.take(near, Vector3.ZERO, "agarra galletas")
	take["lejos"] = true
	p.plan = [take]
	p.step = 0
	sim._run(p, 0.1)
	assert_true(sim.vetoed(p.id, "p%d" % near))

## Fase 6 (#7): la presa cazada desde lejos: va hasta ella antes de cargarla (antes se le aparecía al lado).
func test_la_presa_se_va_a_buscar() -> void:
	var pp := People.new()
	var h := _adult(pp, Vector3(0, 0, 0))
	var sim := _sim(pp, _stocks(Vector3.ZERO, {}), Sites.new(), Vector3.ZERO)
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.carcasses[5] = {"id": 5, "especie": "jabali", "macho": true, "pos": Vector3(18, 0, 0), "por": -1, "mesa": -1}
	sim.wildlife = w
	h.plan = [Plan.lift_prey(5, Vector3(18, 0, 0), "se carga el jabalí al hombro"), Plan.wait(60.0, "espera con el jabalí al hombro")]   # (en el juego, después lo lleva a la cabaña)
	h.step = 0
	for i in 200:
		sim.step(0.1)
		if h.carry != "": break
	assert_eq(h.carry, "presa_jabali", "se lo cargó: %s" % str(h.current_step()))
	assert_lt(Vector2(h.position.x - 18.0, h.position.z).length(), 3.0, "al lado de la presa, no a 18 m")

## Fase 6 (#6 y #5.2): de día, el cuerpo en una guarida se va a buscar si los animales no están al lado; y se manda a
## rescatar hasta donde se decide rescatar.
func test_el_cuerpo_en_la_guarida_y_el_alcance_del_rescate() -> void:
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.animals[1] = {"id": 1, "especie": "lobo", "lugar": 0, "macho": true, "pos": Vector3(0, 0, 0), "yaw": 0.0}
	var ctx := {"wildlife": w, "danger": func(_q: Vector3) -> bool: return true}
	assert_true(Decider._body_guarded(ctx, Vector3(10, 0, 0)), "con el lobo al lado, no")
	assert_false(Decider._body_guarded(ctx, Vector3(35, 0, 0)), "dentro de la guarida pero lejos del lobo, sí")
	assert_eq(PeopleSim.RESCUE_SEND_M, Decider.RESCUE_MAX)

## El revisor de las fases 4 a 6: si todas las pilas de un tipo están en una guarida, la más cerca igual (si no, nadie
## comía de ellas); y la presa que no se alcanza no se vuelve a elegir enseguida.
func test_la_pila_en_peligro_si_no_hay_otra_y_la_presa_vetada() -> void:
	var st := _stocks(Vector3.ZERO, {"galleta": 10})
	var near := -1
	for i in st.piles.size():
		if st.piles[i].tipo == "galleta": near = i
	var ctx := {"danger": func(_q: Vector3) -> bool: return true}
	assert_eq(Decider.food_pile(st, "galleta", Vector3.ZERO, ctx), near, "todas en peligro: la más cerca")
	var pp := People.new()
	var h := _adult(pp, Vector3(0, 0, 0))
	var sim := _sim(pp, st, Sites.new(), Vector3.ZERO)
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.carcasses[5] = {"id": 5, "especie": "ciervo", "macho": true, "pos": Vector3(18, 0, 0), "por": -1, "mesa": -1}
	sim.wildlife = w
	assert_false(sim._hunts_for(h).has(5))
	sim._veto_for(h.id, "c5")
	assert_true(sim._hunts_for(h).has(5), "la que no alcanzó, no la vuelve a elegir un rato")
