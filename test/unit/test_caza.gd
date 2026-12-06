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
