extends GutTest
## La arquería y el equipo del cazador (7-dic, pedido del usuario; Archery; docs/investigacion/defensa_ff.md): la
## arquería hace flechas (18 por tronco) y arcos (un tablón y lino), lo que más falta contra su meta; el cazador va a
## buscar el arco y 10 flechas antes de salir y gasta una por tiro; sin arco no caza; los del naufragio van a la
## primera cabaña del cazador.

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

func _built(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == kind: return i
	return -1

func _sim(pp: People, st: Stocks, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	return sim

func test_el_arco_y_las_flechas() -> void:
	var p := Person.new()
	assert_false(Archery.armed(p), "sin arco no tira")
	assert_eq(Archery.needs(p), {"arco": true, "flechas": Archery.QUIVER})
	assert_eq(Archery.wait_why(p, 0, 5), "no tiene arco: los hace la arquería")
	assert_eq(Archery.wait_why(p, 1, 5), "", "hay arcos: va a buscar")
	p.bow_shots = 3
	p.arrows = 5
	assert_eq(Archery.needs(p), {"arco": false, "flechas": 0}, "con 5 flechas sale como está")
	assert_true(Archery.shoot(p))
	assert_eq(p.arrows, 4, "cada tiro gasta una flecha")
	assert_eq(p.bow_shots, 2, "y un tiro del arco")
	Archery.shoot(p)
	Archery.shoot(p)
	assert_eq(p.bow_shots, 0, "el arco se rompió")
	assert_false(Archery.shoot(p), "sin arco no tira")
	p.bow_shots = 10
	p.arrows = 1
	assert_eq(int(Archery.needs(p).flechas), Archery.QUIVER - 1, "con menos de 2, va a buscar hasta llenar el carcaj")
	p.arrows = 0
	assert_eq(Archery.wait_why(p, 0, 0), "no le quedan flechas: las hace la arquería")
	assert_string_contains(Archery.gear_text(p), "le quedan 10 tiros")

## El cazador sin arco va a buscar uno y 10 flechas antes de salir; los lleva encima y salen de las pilas.
func test_el_cazador_se_equipa_antes_de_salir() -> void:
	var st := _stocks(Vector3.ZERO, {})
	var s := Sites.new()
	var cabin := _built(s, st, "cazador", Vector3(20, 0, 0))
	st.deposit_at(_own(st, cabin, "arco"), "arco", 2)
	st.deposit_at(_own(st, cabin, "flechas"), "flechas", 24)
	var pp := People.new()
	var p := _adult(pp, Vector3(17, 0, 3))
	p.job = cabin
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(cabin), "wildlife": Wildlife.new(), "hunts": {}}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "equipar", "ir", "tomar", "equipar"], "arco y flechas")
	var sim := _sim(pp, st, s)
	Clock.hour = 10.0
	p.plan = d.plan
	p.step = 0
	p.step_t = 0.0
	for f in 3000:
		sim._run(p, 1.0 / 30.0)
		if p.step >= p.plan.size(): break
	assert_eq(p.bow_shots, Archery.BOW_SHOTS, "se colgó el arco")
	assert_eq(p.arrows, Archery.QUIVER, "y llenó el carcaj")
	assert_eq(int(st.piles[_own(st, cabin, "arco")].n), 1, "salió un arco de la pila")
	assert_eq(int(st.piles[_own(st, cabin, "flechas")].n), 14, "y diez flechas")
	assert_eq(int(st.used.get("flechas", 0)), 10, "lo que lleva encima cuenta como usado")
	# Sin arco y sin pilas: no caza y dice por qué
	var q := _adult(pp, Vector3(17, 0, 3))
	q.job = cabin
	for i in st.piles.size(): if String(st.piles[i].tipo) in ["arco", "flechas"]: st.piles[i].n = 0
	var w := Decider.choose(q, ctx.merged({"from": q.position}, true))
	assert_eq(w.why[0][0], "puesto")
	assert_true("no tiene arco" in String(w.plan[-1].que), String(w.plan[-1].que))

## La arquería hace lo que más falta contra su meta: flechas de un tronco (18), arcos de un tablón y lino.
func test_la_arqueria() -> void:
	var st := _stocks(Vector3.ZERO, {"madera": 6, "tablones": 4, "lino": 4})
	var s := Sites.new()
	var shop := _built(s, st, "arqueria", Vector3(14, 0, 0))
	s.get_site(shop)["cupo"] = 1
	s.get_site(shop)["auto"] = false
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = shop
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	for f in 30000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, shop, "arco")].n) >= 1 and int(st.piles[_own(st, shop, "flechas")].n) >= 18: break
	assert_eq(int(st.piles[_own(st, shop, "flechas")].n) % 18, 0, "de a 18 flechas por tronco")
	assert_gte(int(st.piles[_own(st, shop, "flechas")].n), 18, "hizo flechas")
	assert_gte(int(st.piles[_own(st, shop, "arco")].n), 1, "e hizo un arco")
	assert_gte(int(st.used.get("lino", 0)), 1, "con lino para la cuerda")
	assert_eq(Crafts.fuel_the(Sites.BUILDINGS.arqueria.recetas[1]), "el lino")
	assert_eq(Crafts.wait_why(Sites.BUILDINGS.arqueria.recetas[1], 1, 0, 0, 0), "no hay lino para la arquería")

## Los arcos y las flechas del naufragio van a la primera cabaña del cazador, una vez.
func test_los_arcos_del_naufragio() -> void:
	var st := _stocks(Vector3.ZERO, {})
	assert_eq(st.gear_stash, {"arco": 2, "flechas": 24}, "en los baúles")
	assert_false(PeopleBalance.camp_kinds(PeopleBalance.ITEMS).has("arco"), "el campamento no cambia: sin pila de arcos")
	var s := Sites.new()
	var cabin := _built(s, st, "cazador", Vector3(20, 0, 0))
	assert_true(st.deliver_gear(cabin))
	assert_eq(int(st.piles[_own(st, cabin, "arco")].n), 2)
	assert_eq(int(st.piles[_own(st, cabin, "flechas")].n), 24)
	assert_false(st.deliver_gear(cabin), "una sola vez")
	var back := Stocks.new()
	back.setup([])
	back.load_state(st.save_state())
	assert_eq(int(back.gear_stash.arco), 0, "se guarda que ya se entregaron")
	var old := Stocks.new()
	old.setup([])
	old.load_state({})
	assert_eq(int(old.gear_stash.arco), 2, "una partida de antes los tiene en los baúles")
