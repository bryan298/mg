extends GutTest
## Los yacimientos (7-dic, pedido del usuario; Deposits): la cantera, el barrero y la mina de hierro sacan de un
## yacimiento que se agota, y lo que queda vive en el suelo (otra cantera sobre las mismas rocas no lo renueva). Las
## vetas de hierro salen de la semilla. El horno de metales funde el mineral con carbón y da lingotes.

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

func test_lo_que_queda_vive_en_el_suelo() -> void:
	var d := Deposits.new()
	var a := {"tipo": "cantera", "pos": Vector3(0, 0, 0)}
	assert_eq(d.left_for(a), 120, "una cantera nueva: el yacimiento entero")
	var i := d.bind(a)
	assert_eq(i, 0)
	assert_eq(int(a.yac), 0, "lo anota en la obra")
	assert_eq(d.take(i, 100), 100)
	var b := {"tipo": "cantera", "pos": Vector3(10, 0, 0)}
	assert_eq(d.left_for(b), 20, "otra cantera sobre las mismas rocas saca del mismo: no lo renueva")
	assert_eq(d.bind(b), 0)
	assert_eq(d.take(0, 50), 20, "se saca lo que queda")
	assert_eq(d.left_for(a), 0)
	assert_eq(Deposits.empty_why("piedra"), "se agotaron las rocas de la cantera: va junto a otras rocas")
	var c := {"tipo": "cantera", "pos": Vector3(80, 0, 0)}
	assert_eq(d.left_for(c), 120, "lejos, otras rocas: otro yacimiento")
	# Con uno agotado más cerca y otro con algo dentro del radio, saca del que tiene (el revisor, 7-dic)
	var d2 := Deposits.new()
	d2.add("piedra", Vector3(10, 0, 0), 0)
	d2.add("piedra", Vector3(-25, 0, 0), 50)
	var between := {"tipo": "cantera", "pos": Vector3(0, 0, 0)}
	assert_eq(d2.left_for(between), 50, "mira el que tiene algo")
	assert_eq(d2.bind(between), 1, "y se ata a ese, no al agotado de al lado")
	assert_eq(Deposits.radius("piedra"), Crafts.ROCKS_M, "el radio del yacimiento es el de las rocas que ve la cantera")
	assert_eq(Deposits.radius("arcilla"), Crafts.SHORE_M, "y el de la orilla del barrero")
	var clay := {"tipo": "barrero", "pos": Vector3(0, 0, 0)}
	assert_eq(d.left_for(clay), 100, "el barro es otro yacimiento aunque esté en el mismo lugar")
	# Una mina sin veta no saca nada; con veta, la de la veta
	var mine := {"tipo": "mina_hierro", "pos": Vector3(200, 0, 0)}
	assert_eq(d.left_for(mine), 0)
	assert_eq(d.bind(mine), -1)
	d.add("hierro", Vector3(205, 0, 0), 45)
	assert_eq(d.left_for(mine), 45)
	assert_eq(Deposits.left_text("hierro", 45, 45), "Le queda la veta para 45 de mineral de hierro (de 45).")
	assert_eq(Deposits.left_text("piedra", 0, 120), "Agotado: no queda nada que sacar.")
	# Se guarda y se lee
	var back := Deposits.new()
	back.load_from(SaveGame.parse(SaveGame.to_text(SaveGame.build({"y": {"l": d.save()}}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.y.l)
	assert_eq(back.list.size(), d.list.size())
	assert_eq(int(back.list[0].queda), 0)
	assert_eq(String(back.list[1].tipo), "hierro", "mirar no crea yacimientos: solo sacar (bind)")
	assert_eq(int(back.list[1].queda), 45)

func test_las_vetas_salen_de_la_semilla() -> void:
	var rocks: Array = []
	for k in 40:   # rocas de a grupos lejos y algunas sueltas cerca
		var ring := 90.0 if k < 6 else 300.0
		var a := float(k) * 0.9
		rocks.append(Vector3(cos(a) * ring + (k % 3) * 4.0, 0.0, sin(a) * ring + (k % 3) * 4.0))
	var v1 := Deposits.plan_veins(rocks, Vector3.ZERO, 77)
	var v2 := Deposits.plan_veins(rocks, Vector3.ZERO, 77)
	assert_eq(str(v1), str(v2), "la misma semilla, las mismas vetas")
	assert_gt(v1.size(), 0)
	assert_ne(str(v1), str(Deposits.plan_veins(rocks, Vector3.ZERO, 78)), "otra semilla, otras")
	var near := 0
	for v in v1:
		var dist := Vector2((v[0] as Vector3).x, (v[0] as Vector3).z).length()
		assert_gte(dist, Deposits.VEIN_FROM_CAMP - 0.01, "lejos del campamento")
		assert_between(int(v[1]), Deposits.VEIN_MIN, Deposits.VEIN_MAX, "poquito mineral")
		if dist <= Deposits.VEIN_NEAR.y + Deposits.VEIN_OFFSET: near += 1
	assert_gte(near, 1, "alguna a distancia de ir y volver")
	for i in v1.size():
		for j in range(i + 1, v1.size()):
			assert_gte((v1[i][0] as Vector3).distance_to(v1[j][0]), Deposits.VEIN_APART - 0.01, "separadas")
	assert_eq(Deposits.plan_veins(rocks, Vector3.ZERO, 77, 5, func(_q): return false).size(), 0, "donde no entra una mina, no hay veta")

## La cantera saca de su yacimiento hasta agotarlo; ahí avisa y el cantero queda sin qué hacer y dice por qué.
func test_la_cantera_se_agota() -> void:
	var st := _stocks(Vector3.ZERO, {})
	var s := Sites.new()
	var id := _built(s, st, "cantera", Vector3(14, 0, 0))
	s.get_site(id)["cupo"] = 1
	s.get_site(id)["auto"] = false
	var yi := s.deposits.bind(s.get_site(id))
	s.deposits.list[yi].queda = 3   # le quedan tres
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = id
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	watch_signals(Events)
	for f in 8000:
		sim.step(1.0 / 30.0)
		if int(s.deposits.list[yi].queda) <= 0 and p.current_step().get("k", "") != "taller": break
	assert_eq(int(st.piles[_own(st, id, "piedra")].n), 3, "sacó lo que quedaba y nada más")
	assert_eq(int(st.produced.get("piedra", 0)), 3)
	assert_eq(int(s.deposits.list[yi].queda), 0)
	assert_eq(int(sim.stats.get("yacimientos_agotados", 0)), 1, "avisó una vez")
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("se agotaron las rocas" in String(w.plan[-1].que), String(w.plan[-1].que))

## Del mineral al lingote: el minero saca de la veta, el fundidor funde 2 de mineral con 1 de carbón y da 1 lingote. Lo
## que entra cuadra con lo que sale.
func test_de_la_veta_al_lingote() -> void:
	var st := _stocks(Vector3.ZERO, {"carbon": 6})
	var s := Sites.new()
	s.deposits.add("hierro", Vector3(30, 0, 0), 4)
	var mine := _built(s, st, "mina_hierro", Vector3(26, 0, 0))
	var furnace := _built(s, st, "horno_metales", Vector3(26, 0, 12))
	for id in [mine, furnace]:
		s.get_site(id)["cupo"] = 1
		s.get_site(id)["auto"] = false
	var pp := People.new()
	var miner := _adult(pp, Vector3(24, 0, 2))
	miner.job = mine
	var smelter := _adult(pp, Vector3(24, 0, 10))
	smelter.job = furnace
	var sim := _sim(pp, st, s)
	Clock.hour = 9.0
	for f in 30000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, furnace, "lingote")].n) >= 2: break
	assert_eq(int(st.produced.get("mineral", 0)), 4, "la veta daba cuatro")
	assert_eq(int(st.piles[_own(st, furnace, "lingote")].n), 2, "dos lingotes")
	assert_eq(int(st.used.get("mineral", 0)), 4, "con el mineral")
	assert_gte(int(st.used.get("carbon", 0)), 2, "y con carbón (guardado en el horno)")
	assert_eq(s.deposits.left_for(s.get_site(mine)), 0, "la veta, agotada")
	assert_eq(Crafts.wait_why(Crafts.recipe("horno_metales"), 2, 0, 0, 0), "no hay carbón para el horno de metales")
	assert_eq(Crafts.fuel_the(Crafts.recipe("horno_metales")), "el carbón")

## La mina solo va junto a una veta a la que le quede algo.
func test_la_mina_va_junto_a_una_veta() -> void:
	var s := Sites.new()
	s.deposits.add("hierro", Vector3(30, 0, 0), 40)
	assert_true(s.deposits.find("hierro", Vector3(25, 0, 0), Deposits.radius("hierro"), true) >= 0, "a 5 m, sí")
	assert_eq(s.deposits.find("hierro", Vector3(0, 0, 0), Deposits.radius("hierro"), true), -1, "a 30 m, no")
	s.deposits.list[0].queda = 0
	assert_eq(s.deposits.find("hierro", Vector3(25, 0, 0), Deposits.radius("hierro"), true), -1, "agotada, no")
	assert_true(Sites.BUILDINGS.mina_hierro.get("veta", false) and String(Sites.BUILDINGS.mina_hierro.yacimiento) == "hierro")
	assert_eq(String(Sites.BUILDINGS.cantera.yacimiento), "piedra")
	assert_eq(String(Sites.BUILDINGS.barrero.yacimiento), "arcilla")
	# Se guarda con las obras (y una partida vieja, sin yacimientos, conserva las vetas de la semilla)
	var id := s.place("mina_hierro", Vector3(25, 0, 0))
	s.get_site(id).estado = "lista"
	s.deposits.bind(s.get_site(id))
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_eq(back.deposits.list.size(), 1)
	assert_eq(int(back.get_site(id).yac), 0)
	var old := Sites.new()
	old.deposits.add("hierro", Vector3(1, 0, 1), 50)
	var saved := s.save_state()
	saved.erase("yacimientos")
	old.load_state(saved)
	assert_eq(old.deposits.list.size(), 1, "sin yacimientos guardados, quedan las vetas que había")
	assert_eq(int(old.deposits.list[0].queda), 50)

## El carbón de una sola pila: el horno de metales y una casa con frío lo usan los dos (sin prioridad automática).
## La casa vacía con frío va a buscar (abastecer) y el fundidor carga su horno: se reparten lo que hay.
func test_el_carbon_lo_comparten_el_horno_y_las_casas() -> void:
	var st := _stocks(Vector3.ZERO, {"carbon": 4, "mineral": 6})
	var s := Sites.new()
	var furnace := _built(s, st, "horno_metales", Vector3(20, 0, 0))
	var hut := s.place("choza", Vector3(0, 0, 20))
	s.get_site(hut).estado = "lista"
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)
	s.store_water(hut, PeopleBalance.HOME_WATER)
	var pp := People.new()
	var smelter := _adult(pp, Vector3(18, 0, 2))
	smelter.job = furnace
	var neighbor := _adult(pp, Vector3(2, 0, 18))
	neighbor.home = hut
	var ctx_f := {"hour": 10.0, "camp": Vector3.ZERO, "from": smelter.position, "stocks": st, "sites": s, "day": Clock.day, "air": -3.0, "job": s.get_site(furnace)}
	var ctx_h := {"hour": 10.0, "camp": Vector3.ZERO, "from": neighbor.position, "stocks": st, "sites": s, "day": Clock.day, "air": -3.0, "home": s.get_site(hut), "bed": "su choza"}
	var df := Decider.choose(smelter, ctx_f)
	var dh := Decider.choose(neighbor, ctx_h)
	assert_eq(df.why[0][0], "oficio", "el fundidor va por carbón para el horno")
	assert_eq(String(st.piles[df.reserve].tipo), "carbon")
	assert_eq(dh.why[0][0], "abastecer", "y la casa helada también")
	assert_eq(String(st.piles[dh.reserve].tipo), "carbon")
