extends GutTest
## Los animales de corral (7-dic, pedido del usuario; Livestock): el gallinero y el corral de cabras con su quesería.
## Las gallinas ponen y las cabras dan leche de la primavera al otoño; en invierno no dan y comen del comedero (grano y
## grano: 10-dic, antes ellas gavillas); sin comer se van muriendo de a una. Los animales vienen con el edificio (un solo lugar: initial_flock).
## La leche se vuelve queso con sal en la mesa del corral: lo que llega al invierno es el queso.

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

func _pen(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3], 0, Livestock.recipe_floor(tipo, e[0]))   # como main: con el piso de la receta (8-dic)
	return id

func _own(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == kind: return i
	return -1

func test_ponen_de_primavera_a_otono_y_en_invierno_comen() -> void:
	var g := {"tipo": "gallinero"}
	assert_eq(Livestock.count(g), 6, "vienen con el edificio")
	assert_eq(Livestock.initial_flock("corral_cabras"), 4)
	assert_true(PeopleBalance.FOODS.has("huevos") and PeopleBalance.FOODS.has("leche"), "los huevos y la leche se comen")
	Livestock.tick(g, 24.0, 0)
	assert_almost_eq(float(g.producto), 3.0, 0.001, "seis gallinas, medio huevo cada una por día")
	Livestock.tick(g, 24.0 * 10.0, 1)
	assert_almost_eq(float(g.producto), 12.0, 0.001, "sin recoger, hasta tres lotes y no más")
	g["producto"] = 0.0
	Livestock.tick(g, 24.0, 3)
	assert_almost_eq(float(g.get("producto", 0.0)), 0.0, 0.001, "en invierno casi no ponen")
	# En invierno comen del comedero; sin comida juntan hambre y se muere una cada dos días
	g["comedero"] = 3.0
	Livestock.tick(g, 24.0, 3)
	assert_almost_eq(float(g.comedero), 1.5, 0.001, "seis gallinas comen un cuarto de ración cada una por día")
	assert_eq(Livestock.count(g), 6)
	Livestock.tick(g, 24.0 * 2.0, 3)
	assert_eq(Livestock.count(g), 6, "con la mitad del día comido, todavía no se muere ninguna")
	var died := Livestock.tick(g, 24.0 * 2.0, 3)
	assert_eq(died, 1, "dos días sin comer: se muere una")
	assert_eq(Livestock.count(g), 5)
	g["comedero"] = 10.0
	Livestock.tick(g, 24.0 * 4.0, 3)
	assert_eq(Livestock.count(g), 5, "comiendo, no se muere ninguna")
	assert_almost_eq(float(g.hambre), 0.0, 0.001, "y el hambre se pasa")
	Livestock.tick(g, 24.0, 0)
	assert_almost_eq(float(g.hambre), 0.0, 0.001, "en primavera pastan solas")
	assert_eq(Livestock.feed_cap({"tipo": "gallinero"}), 5, "en el comedero entran tres días de comida")

func test_que_le_toca_al_que_los_atiende() -> void:
	var g := {"tipo": "gallinero", "producto": 4.0}
	assert_eq(Livestock.task(g, 0, 0, 0), "recoger", "con un lote, a juntarlo")
	assert_eq(Livestock.task(g, 0, Crafts.FULL, 0), "", "con su pila llena, no")
	assert_eq(Livestock.wait_why(g, 0, Crafts.FULL, 0), "su pila está llena")
	g["producto"] = 1.0
	assert_eq(Livestock.task(g, 0, 0, 10), "", "en primavera no se les da de comer")
	assert_eq(Livestock.wait_why(g, 0, 0, 10), "espera que pongan")
	assert_eq(Livestock.task(g, 2, 0, 10), "alimentar", "desde el otoño llena el comedero")
	assert_eq(Livestock.feed_trip(g, 10), 4, "de a cuatro")
	assert_eq(Livestock.task(g, 3, 0, 0), "", "en invierno, sin grano en las pilas, nada")
	assert_eq(Livestock.wait_why(g, 3, 0, 0), "no hay grano para las gallinas")
	var c := {"tipo": "corral_cabras", "producto": 0.0, "comedero": 12.0}   # las cabras comen grano (10-dic): 4 × 1 × 3 días
	assert_eq(Livestock.wait_why(c, 3, 0, 10), "en invierno las cabras no dan", "con el comedero lleno")
	assert_string_contains(Livestock.state_text(c, 3), "4 cabras")
	assert_string_contains(Livestock.state_text(c, 3), "Comedero: 12 de 12 (grano)")
	# En el Decider: el gallinero junta los huevos; en invierno, el grano al comedero
	var st := _stocks(Vector3.ZERO, {"grano": 10})
	var s := Sites.new()
	var id := _pen(s, st, "gallinero", Vector3(20, 0, 0))
	s.get_site(id)["producto"] = 5.0
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "corral"])
	assert_eq(String(d.plan[1].accion), "recoger")

func test_el_gallinero_entero() -> void:
	var st := _stocks(Vector3.ZERO, {"grano": 10})
	var s := Sites.new()
	var id := _pen(s, st, "gallinero", Vector3(14, 0, 0))
	s.get_site(id)["cupo"] = 1
	s.get_site(id)["auto"] = false
	s.get_site(id)["producto"] = 6.0
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = id
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	for f in 6000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, id, "huevos")].n) >= 6: break
	assert_eq(int(st.piles[_own(st, id, "huevos")].n), 6, "juntó los seis huevos")
	assert_eq(int(st.produced.get("huevos", 0)), 6, "es lo producido")
	assert_lt(float(s.get_site(id).producto), 1.0)
	# Se guarda y se lee
	s.get_site(id)["animales"] = 4
	s.get_site(id)["comedero"] = 2.5
	s.get_site(id)["hambre"] = 0.5
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_eq(Livestock.count(back.get_site(id)), 4)
	assert_almost_eq(float(back.get_site(id).comedero), 2.5, 0.01)
	assert_almost_eq(float(back.get_site(id).hambre), 0.5, 0.01)

## La cabrera ordeña y hace queso con sal: la leche que se ordeña sale como queso, sin perder ni crear nada.
func test_de_la_leche_al_queso() -> void:
	var st := _stocks(Vector3.ZERO, {"sal": 6})
	var s := Sites.new()
	var id := _pen(s, st, "corral_cabras", Vector3(14, 0, 0))
	s.get_site(id)["cupo"] = 1
	s.get_site(id)["auto"] = false
	s.get_site(id)["producto"] = 6.0
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = id
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	for f in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, id, "queso")].n) >= 2: break
	assert_eq(int(st.produced.get("leche", 0)), 6, "ordeñó dos lotes")
	assert_gte(int(st.piles[_own(st, id, "queso")].n), 2, "hizo queso")
	assert_gte(int(st.used.get("leche", 0)), 4, "con la leche")
	assert_gte(int(st.used.get("sal", 0)), 1, "y con sal (guardada en la quesería)")
	var hands := 0
	for q in pp.all(): if q.carry == "leche": hands += q.carry_n
	assert_eq(st.amount("leche") + hands + int(st.used.get("leche", 0)) + st.eaten.get("leche", 0) + st.spoiled.get("leche", 0), 6, "la leche cuadra")
	assert_eq(Crafts.wait_why(Crafts.recipe("corral_cabras"), 4, 0, 0, 0), "no hay sal para la quesería", "sin sal, lo dice")

## El piso de la receta (8-dic, decisión del usuario: "que la gente no saque de la pila del corral lo que necesita la receta,
## como ya se hace con la leña de los puestos"). En la pila de leche del corral quedan los 4 jarros de una tanda de queso:
## nadie se los toma ni se los lleva; lo que pasa de ahí, sí. La cabrera los saca para su receta. Se cortan igual. Los
## huevos no son insumo de ninguna receta del gallinero: son comida libre.
func test_la_leche_de_una_tanda_queda_para_el_queso() -> void:
	assert_eq(Livestock.recipe_floor("corral_cabras", "leche"), 4, "lo que pide una tanda de queso")
	assert_eq(Livestock.recipe_floor("corral_cabras", "queso"), 0, "lo que sale no tiene piso")
	assert_true(Crafts.recipes("gallinero").is_empty(), "el gallinero no tiene receta")
	assert_eq(Livestock.recipe_floor("gallinero", "huevos"), 0, "los huevos son comida libre")
	assert_eq(Livestock.recipe_floor("panaderia", "harina"), 0, "solo los corrales")
	var st := _stocks(Vector3.ZERO, {})
	var s := Sites.new()
	var id := _pen(s, st, "corral_cabras", Vector3(14, 0, 0))
	var hens := _pen(s, st, "gallinero", Vector3(-14, 0, 0))
	var milk := _own(st, id, "leche")
	var eggs := _own(st, hens, "huevos")
	var at: Vector3 = st.piles[milk].uso
	# Con una tanda justa (4): nadie la come ni se la lleva
	st.piles[milk].n = 4
	assert_eq(st.free_of(milk), 0, "con 4 jarros no queda nada libre")
	assert_false(st.available().has("leche"), "no se ofrece para comer")
	assert_eq(int(st.free_by_kind().get("leche", 0)), 0)
	assert_eq(int(st.free_all().get("leche", 0)), 0, "ni para llevar a una obra")
	assert_eq(st.pile_of("leche", at), -1, "nadie la elige")
	assert_eq(Market.source_pile(st, "leche", at, 0, {}), -1, "ni el mercader")
	assert_eq(st.take(milk, 50), "", "el que llega sin reservar no agarra")
	assert_eq(st.take_n(milk, 50, 3), 0)
	var pp := People.new()
	var p := _adult(pp, at + Vector3(1.5, 0, 0))
	p.needs["saciedad"] = 35.0
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0}
	assert_ne(int(Decider.choose(p, ctx).reserve), milk, "con hambre al lado de la pila, no se toma la leche del queso")
	# La cabrera sí: es su receta
	assert_eq(st.free_of(milk, id), 4, "para su corral no hay piso")
	assert_eq(int(st.free_all(id).get("leche", 0)), 4, "y su ficha ve los cuatro (no dice que no hay leche)")
	assert_eq(st.pile_of("leche", s.get_site(id).pos, id), milk)
	assert_eq(String(Decider.craft_try(Crafts.recipe("corral_cabras"), s.get_site(id), st).why), "no hay sal para la quesería", "lo que le falta es la sal, no la leche")
	# Lo que pasa del piso sí se come
	st.piles[milk].n = 6
	assert_eq(st.free_of(milk), 2, "con 6, dos libres")
	assert_true(st.available().has("leche"))
	assert_eq(int(Decider.choose(p, ctx).reserve), milk, "lo que sobra sí se toma")
	st.release(p.id)
	assert_true(st.reserve(milk, 51, 1))
	assert_eq(st.take_n(milk, 51, 5), 2, "el que come hasta llenarse se lleva solo lo de más")
	assert_eq(int(st.piles[milk].n), 4, "y la tanda queda")
	# La cabrera saca la tanda entera, aunque sea el piso
	assert_true(st.reserve(milk, 52, 4))
	assert_eq(st.take_n(milk, 52, 4), 4, "los cuatro de la tanda")
	assert_eq(int(st.piles[milk].n), 0)
	# El piso se corta igual: guardarlo para el queso no lo conserva
	st.piles[milk].n = 4
	st.rot(24.0 * 3.0, 20.0)
	assert_lt(int(st.piles[milk].n), 4, "la leche del piso se corta")
	assert_gt(int(st.spoiled.get("leche", 0)), 0)
	# Los huevos, sin piso
	st.piles[eggs].n = 4
	assert_eq(st.free_of(eggs), 4, "los huevos se comen todos")
	assert_eq(st.pile_of("huevos", st.piles[eggs].uso), eggs)
