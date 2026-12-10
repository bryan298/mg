extends GutTest
## La caza (paso 12b; docs/ALDEANOS.md 5.21; como Farthest Frontier, con el límite de Manor Lords):
## qué presa elige el cazador (de su zona, por encima del límite, sin pisarse con otro cazador), cuánto
## acierta, el plan que se guarda, y una caza entera en la simulación: se acerca, acecha agachado, tira,
## lo carga, lo carnea y queda carne en su pila y la piel apilada.

func _wild(n := 6, at := Vector3(40, 5, 0)) -> Wildlife:
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "ciervo", "centro": at, "radio": 8.0, "tope": 8, "inicial": n}], 1234, 10)
	return w

func test_acierta_mas_de_cerca() -> void:
	assert_almost_eq(Hunting.hit_chance(5.0), 0.95, 0.001)
	assert_gt(Hunting.hit_chance(8.0), Hunting.hit_chance(15.0), "más cerca, más fácil")
	assert_between(Hunting.hit_chance(Hunting.SHOOT_M), 0.6, 0.75, "desde donde tira, dos de cada tres")
	assert_almost_eq(Hunting.hit_chance(80.0), 0.45, 0.001, "nunca menos que esto")

func test_el_limite_deja_una_reserva() -> void:
	assert_false(Hunting.huntable("ciervo", 3, 0), "con 3, no: es la reserva")
	assert_true(Hunting.huntable("ciervo", 4, 0))
	assert_false(Hunting.huntable("ciervo", 4, 1), "4 con uno ya reservado por otro cazador: no")
	assert_false(Hunting.huntable("lobo", 9, 0), "lo que no está en el límite no se caza")

func test_que_presa_elige() -> void:
	var w := _wild(5)
	var calm := func(_id): return "pasta"
	var prey := Hunting.pick_prey(Vector3.ZERO, 55.0, Vector3.ZERO, w, {}, calm)
	assert_true(w.animals.has(prey), "una de su zona")
	var d0 := Vector2(w.animals[prey].pos.x, w.animals[prey].pos.z).length()
	for a in w.animals.values(): assert_true(Vector2(a.pos.x, a.pos.z).length() >= d0 - 0.001, "la más cerca")
	assert_eq(Hunting.pick_prey(Vector3(200, 0, 0), 55.0, Vector3.ZERO, w, {}, calm), -1, "fuera de la zona, no")
	assert_eq(Hunting.pick_prey(Vector3.ZERO, 55.0, Vector3.ZERO, w, {prey: 1, w.animals.keys()[1]: 2}, calm), -1, "5 con dos reservadas: quedan 3, no se caza más")
	var other := Hunting.pick_prey(Vector3.ZERO, 55.0, Vector3.ZERO, w, {prey: 1}, calm)
	assert_true(other >= 0 and other != prey, "otro cazador va por otra")
	assert_eq(Hunting.pick_prey(Vector3.ZERO, 55.0, Vector3.ZERO, w, {}, func(_id): return "huye"), -1, "a la que huye no se le va detrás")
	assert_string_contains(Hunting.wait_why(Vector3.ZERO, 55.0, _wild(3)), "deja 3 ciervos")
	assert_string_contains(Hunting.wait_why(Vector3(400, 0, 0), 55.0, w), "no hay ciervos en su zona")

func test_el_plan_se_guarda() -> void:
	var plan := [Plan.stalk(Vector3(10, 0, 0), 7, Vector3(20, 0, 0), true, "acecha al ciervo"), Plan.hunt(7, 3, Vector3(20, 0, 0), "caza un ciervo"),
		Plan.lift_prey(7, Vector3(20, 0, 0), "se carga el ciervo"), Plan.butcher(3, 7, Vector3(1, 0, 1), "carnea el ciervo")]
	plan[1]["tiros"] = 2
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify(plan)))
	assert_eq(back.map(func(st): return st.k), ["ir", "cazar", "cargar_presa", "carnear"])
	assert_eq([back[0].presa, back[0].lento, back[0].anim], [7, Hunting.STALK_SLOW, "acechar"], "el tramo agachado sigue agachado")
	assert_eq([back[1].presa, back[1].obra, back[1].tiros], [7, 3, 2])
	assert_eq([back[3].obra, back[3].presa], [3, 7])

func test_los_cuerpos_se_guardan() -> void:
	var w := _wild(5)
	var id: int = w.animals.keys()[0]
	w.kill(id)
	assert_false(w.animals.has(id))
	assert_true(w.carcasses.has(id), "queda el cuerpo, con su id")
	w.carcasses[id].mesa = 4
	var r := Wildlife.new()
	r.load_state(JSON.parse_string(JSON.stringify(w.save_state())))
	assert_eq([r.carcasses.size(), int(r.carcasses[id].mesa), r.count(0)], [1, 4, 4])
	assert_gt(r.next_id, id, "los ids no se repiten")

## Un terreno plano y andable, de 160 m de lado.
func _flat() -> TerrainData:
	var f := TerrainData.new(80, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-8.0, 0.0, -10.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

func test_una_caza_entera() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 8.0
	var flat := _flat()
	var s := Sites.new()
	var lodge_id := s.place("cazador", Vector3(20, 5, 80))
	var lodge := s.get_site(lodge_id)
	lodge.estado = "lista"
	lodge.auto = false
	lodge.cupo = 1
	var w := _wild(6, Vector3(62, 5, 80))
	var pp := People.new()
	var hunter := pp.add(Person.new())
	hunter.bow_shots = Archery.BOW_SHOTS   # 7-dic: con su arco y sus flechas (Archery)
	hunter.arrows = Archery.QUIVER
	hunter.born = Person.born_for(30.0, 10.0)
	hunter.position = lodge.pos + Vector3(0, 0, 3)
	hunter.job = lodge_id
	hunter.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(lodge.pos)
	sim.wildlife = w
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	var meat0: int = sim.stocks.amount("carne")
	var seen := {}
	var crouched_near := 0
	var warned_at := -1.0
	for f in 6000:
		sim.step(0.1)
		run.tick(0.1)
		var st: Dictionary = hunter.current_step()
		seen[String(st.get("k", ""))] = true
		if String(st.get("anim", "")) == "acechar": crouched_near += 1
		if sim.stocks.amount("carne") > meat0: break
	assert_true(seen.has("cazar") and seen.has("cargar_presa") and seen.has("carnear"), "cazó, cargó y carneó: %s" % str(seen.keys()))
	assert_lt(hunter.arrows, Archery.QUIVER, "cada tiro gastó una flecha del carcaj (7-dic, Archery)")
	assert_eq(hunter.bow_shots, Archery.BOW_SHOTS - (Archery.QUIVER - hunter.arrows), "y un tiro del arco por flecha")
	assert_gt(crouched_near, 0, "el último tramo, agachado")
	assert_eq(int(sim.stats.get("cazados", 0)), 1, "un ciervo")
	assert_eq(sim.stocks.amount("carne") - meat0, int(Hunting.YIELD.ciervo.carne), "la carne en su pila")
	assert_eq(sim.stocks.amount("piel"), int(Hunting.YIELD.ciervo.piel), "y la piel")
	assert_eq(w.count(0), 5, "la manada tiene uno menos")
	assert_true(w.carcasses.is_empty(), "no queda el cuerpo: se carneó")
	assert_eq(hunter.carry, "", "y ya no lo lleva")
	# Con la manada en el límite, no caza: espera y dice por qué. Comido y tomado: lo que se mira es el límite
	# de la manada, no el hambre que le quedó de la caza (que dura según el azar de los ciervos; dentro de la
	# tanda entera, con otras pruebas antes, a veces terminaba con hambre y se iba a comer)
	for id in w.animals.keys().slice(0, 2): w.remove(id)
	hunter.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	hunter.plan = []
	hunter.step = 0
	for f in 30: sim.step(0.1)
	assert_ne(String(hunter.current_step().get("k", "")), "cazar", "en el límite no caza")
	assert_string_contains(String(hunter.current_step().get("que", "")) + str(hunter.plan.map(func(x): return x.get("que", ""))), "deja 3 ciervos")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_interrumpido_con_el_ciervo_al_hombro() -> void:
	var w := _wild(5)
	var pp := People.new()
	var p := pp.add(Person.new())
	p.bow_shots = Archery.BOW_SHOTS   # 7-dic: con su arco y sus flechas (Archery)
	p.arrows = Archery.QUIVER
	p.born = Person.born_for(30.0, 10.0)
	p.position = Vector3(10, 5, 3)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, _flat(), RID(), Vector3.ZERO)
	sim.wildlife = w
	autofree(sim)
	var id: int = w.animals.keys()[0]
	w.kill(id)
	w.carcasses[id].por = p.id
	p.carry = "presa_ciervo"
	p.carry_n = 1
	sim.interrupt(p)
	assert_eq(p.carry, "", "lo suelta")
	assert_eq(int(w.carcasses[id].por), -1, "queda en el suelo, para volver a buscarlo")
	assert_almost_eq(Vector2(w.carcasses[id].pos.x, w.carcasses[id].pos.z).distance_to(Vector2(10, 3)), 0.0, 0.01, "donde estaba él")
	# Al cargar una partida, un cuerpo "al hombro" de alguien que no lo lleva queda en el suelo
	w.carcasses[id].por = p.id
	sim.restore_hunts()
	assert_eq(int(w.carcasses[id].por), -1)

## Sale comido (las reglas vigiladas, 5-dic): con la comida en 40 primero come y después caza. Antes salía, la
## caza duraba medio día y el hambre la cortaba antes del tiro (o se moría carneando de noche).
func test_sale_a_cazar_comido() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 8.0
	var flat := _flat()
	var s := Sites.new()
	var lodge_id := s.place("cazador", Vector3(20, 5, 80))
	var lodge := s.get_site(lodge_id)
	lodge.estado = "lista"
	lodge.auto = false
	lodge.cupo = 1
	var w := _wild(6, Vector3(62, 5, 80))
	var pp := People.new()
	var hunter := pp.add(Person.new())
	hunter.bow_shots = Archery.BOW_SHOTS   # 7-dic: con su arco y sus flechas (Archery)
	hunter.arrows = Archery.QUIVER
	hunter.born = Person.born_for(30.0, 10.0)
	hunter.position = lodge.pos + Vector3(0, 0, 3)
	hunter.job = lodge_id
	hunter.needs = {"saciedad": 40.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(lodge.pos)
	sim.wildlife = w
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	var order: Array = []
	for f in 3000:
		sim.step(0.1)
		run.tick(0.1)
		var k := String(hunter.current_step().get("k", ""))
		if k in ["comer", "cazar"] and (order.is_empty() or order[-1] != k): order.append(k)
		if order.has("cazar"): break
	assert_eq(order.slice(0, 2), ["comer", "cazar"], "primero come, después caza: %s" % str(order))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Por qué no caza, cada razón por separado (la auditoría del 6-dic: todo decía "los animales se alejaron").
func test_dice_por_que_no_caza() -> void:
	# El manchón toca la zona (su centro a 62 m, radio 8, zona de 55) pero sus ciervos pastan afuera
	var w := _wild(6, Vector3(62, 5, 0))
	for a in w.animals.values(): a.pos = Vector3(64, 5, 0)
	assert_eq(Hunting.pick_prey(Vector3.ZERO, 55.0, Vector3.ZERO, w, {}, func(_id): return "pasta"), -1)
	assert_string_contains(Hunting.wait_why(Vector3.ZERO, 55.0, w), "pastan fuera de su zona")
	assert_string_contains(SiteCard.hunt_text(w, Vector3.ZERO, 55.0), "Pero pastan fuera de la zona")
	# Adentro, pero huyendo
	for a in w.animals.values(): a.pos = Vector3(50, 5, 0)
	assert_string_contains(Hunting.wait_why(Vector3.ZERO, 55.0, w, false, func(_id): return "huye"), "huyeron: espera que se calmen")
	assert_string_contains(SiteCard.hunt_text(w, Vector3.ZERO, 55.0), "Adentro de la zona pastan 6.")
	# Adentro y tranquilos, pero ya los van a cazar otros (los que no son la reserva)
	var taken := {}
	for id in w.animals.keys(): taken[id] = 99
	assert_string_contains(Hunting.wait_why(Vector3.ZERO, 55.0, w, false, func(_id): return "pasta", taken), "otro cazador ya va")

## Lo que cazó su cabaña lo busca donde haya caído (la auditoría del 6-dic: el ciervo huyó, cayó a 82 m con
## la zona de 55, el hambre le cortó el viaje y quedó tirado para siempre); lo de otro, solo en su zona.
func test_busca_lo_suyo_aunque_caiga_afuera() -> void:
	var w := _wild(6, Vector3(40, 5, 0))
	var site := {"id": 3, "tipo": "cazador", "pos": Vector3.ZERO, "yaw": 0.0}
	var ids: Array = w.animals.keys()
	w.kill(int(ids[0]), 3)
	w.carcasses[int(ids[0])].pos = Vector3(82, 5, 0)
	assert_eq(Hunting.carcass_for(site, Vector3.ZERO, 55.0, w, {}), int(ids[0]), "el suyo, a 82 m")
	w.kill(int(ids[1]))
	w.carcasses[int(ids[1])].pos = Vector3(90, 5, 0)
	assert_eq(Hunting.carcass_for(site, Vector3.ZERO, 55.0, w, {int(ids[0]): 1}), -1, "uno sin dueño fuera de la zona, no")
	# Se guarda de qué cabaña es
	var back := Wildlife.new()
	back.load_state(w.save_state())
	assert_eq(int(back.carcasses[int(ids[0])].cabana), 3)
	assert_eq(int(back.carcasses[int(ids[1])].cabana), -1)

## Para una caza larga sale comido (la auditoría del 6-dic, noche): lo que pide crece con lo lejos de la presa,
## entre FED_TO_HUNT y FED_TOP.
func test_para_una_caza_larga_sale_comido() -> void:
	var near := Hunting.hunt_hours(15.0, 1.5, "ciervo")
	var far := Hunting.hunt_hours(70.0, 1.5, "ciervo")
	assert_gt(far, near)
	assert_almost_eq(Hunting.fed_needed(0.0, PeopleBalance.SATIETY_PER_HOUR), Hunting.FED_TO_HUNT, 0.001, "cerca: lo de siempre")
	assert_gt(Hunting.fed_needed(far, PeopleBalance.SATIETY_PER_HOUR), Hunting.fed_needed(near, PeopleBalance.SATIETY_PER_HOUR))
	assert_lte(Hunting.fed_needed(48.0, PeopleBalance.SATIETY_PER_HOUR), Hunting.FED_TOP, "nunca más que una sentada")

## La zona de una cabaña nueva va sola sobre el manchón más cerca (la auditoría del 6-dic: el manchón tocaba el borde
## de la zona y sus ciervos pastaban afuera); si ya queda adentro, en la cabaña; sin manchón al alcance, también.
func test_la_zona_va_sola_sobre_el_manchon() -> void:
	var w := _wild(6, Vector3(64, 5, 0))   # radio 8
	var z := Hunting.auto_zone(Vector3.ZERO, 55.0, w, 60.0)
	assert_almost_eq(z.x, 60.0, 0.01, "hacia el manchón, hasta lo que se puede mover")
	assert_true(Hunting.wait_why(z, 55.0, w) == "" or not Hunting.wait_why(z, 55.0, w).contains("fuera de su zona"), "ya no pastan afuera")
	var near := _wild(6, Vector3(30, 5, 0))
	assert_eq(Hunting.auto_zone(Vector3.ZERO, 55.0, near, 60.0), Vector3.ZERO, "adentro: la zona queda en la cabaña")
	var faraway := _wild(6, Vector3(400, 5, 0))
	assert_eq(Hunting.auto_zone(Vector3.ZERO, 55.0, faraway, 60.0), Vector3.ZERO, "ni moviéndola llega: en la cabaña")

## El aviso de "queda lejos" (la auditoría del 6-dic): a más de FAR_WORK_M de donde vive la gente, con trabajadores.
func test_avisa_si_la_obra_queda_lejos() -> void:
	var lived := [Vector3.ZERO, Vector3(20, 0, 0)]
	assert_eq(BuildTool.far_text("cazador", Vector3(60, 0, 0), lived), "", "a 40 m de una casa: cerca")
	assert_string_contains(BuildTool.far_text("cazador", Vector3(150, 0, 0), lived), "LEJOS: a 130 m")
	assert_eq(BuildTool.far_text("choza", Vector3(150, 0, 0), lived), "", "una casa no tiene trabajadores")
	assert_eq(BuildTool.far_text("deposito", Vector3(150, 0, 0), lived), "", "el depósito tampoco")

## El tope por puesto (9-dic, el usuario): con la pila de carne de su cabaña llena (24) no sale a cazar y dice por qué.
func test_con_la_pila_llena_no_sale_a_cazar() -> void:
	var s := Sites.new()
	var lodge_id := s.place("cazador", Vector3(20, 5, 80))
	var lodge := s.get_site(lodge_id)
	lodge.estado = "lista"
	var w := _wild(6, Vector3(40, 5, 80))
	var pp := People.new()
	var hunter := pp.add(Person.new())
	hunter.bow_shots = Archery.BOW_SHOTS
	hunter.arrows = Archery.QUIVER
	hunter.born = Person.born_for(30.0, 10.0)
	hunter.position = lodge.pos + Vector3(0, 0, 3)
	hunter.job = lodge_id
	hunter.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var st := _stocks(lodge.pos)
	var meat := st.add_pile("carne", Transform3D(Basis(), lodge.pos + Vector3(3, 0, 0)), lodge.pos + Vector3(3, 0, 1), lodge_id)
	var ctx := {"hour": 8.0, "camp": Vector3.ZERO, "from": hunter.position, "stocks": st, "sites": s, "day": 10, "now": 248.0,
		"water": [], "job": lodge, "wildlife": w, "hunts": {}}
	assert_eq(Decider.choose(hunter, ctx).why[0][0], "oficio", "con lugar en la pila, sale a cazar")
	st.deposit_at(meat, "carne", 24)
	var d := Decider.choose(hunter, ctx)
	assert_eq(d.why[0][0], "puesto", "con la pila llena, espera")
	assert_true(d.plan.any(func(stp): return "llena" in String(stp.get("que", ""))), "y dice por qué: %s" % str(d.plan.map(func(stp): return stp.get("que", ""))))
