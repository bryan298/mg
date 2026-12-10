extends GutTest
## El paso 11e: el saladero (panel 5 de la referencia de la sal). El pescado fresco se sala y queda
## pescado salado; la sal se trae de a una bolsa y se guarda adentro; ni el pescado ni la sal se
## pierden ni se crean.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## Una pila de cada cosa (comida y cosas) cerca de `center`, todas vacías salvo lo que se pide.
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

func _saladero(s: Sites, st: Stocks, at: Vector3) -> int:
	var id := _built(s, "saladero", at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func test_por_que_espera() -> void:
	assert_eq(Decider.salt_wait(false, 6, true), "no hay pescado fresco para salar")
	assert_eq(Decider.salt_wait(true, 0, false), "no hay sal: que rastrillen en la salina")
	assert_eq(Decider.salt_wait(true, 0, true), "", "sin sal guardada pero con sal en las pilas: la va a buscar")
	assert_eq(Decider.salt_wait(true, 3, false), "", "con sal guardada alcanza")

func test_la_sal_guardada() -> void:
	var s := Sites.new()
	var id := _built(s, "saladero", Vector3(20, 0, 0))
	assert_eq(Sites.salt_for_fish(s.get_site(id)), 0)
	s.store_salt(id, 1)
	assert_eq(Sites.salt_for_fish(s.get_site(id)), PeopleBalance.SALT_FISH_PER_SACK, "una bolsa sala SALT_FISH_PER_SACK")
	assert_eq(s.use_salt(id, 4), 4)
	assert_eq(Sites.salt_for_fish(s.get_site(id)), PeopleBalance.SALT_FISH_PER_SACK - 4)
	assert_eq(s.use_salt(id, 4), PeopleBalance.SALT_FISH_PER_SACK - 4, "no sala más de lo que alcanza")
	assert_eq(Sites.salt_for_fish(s.get_site(id)), 0)
	assert_eq(s.use_salt(id, 4), 0)
	# Se guarda con la partida (en "sal", como los estanques)
	s.store_salt(id, 2)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.salt_for_fish(back.sites[0]), PeopleBalance.SALT_FISH_PER_SACK * 2)
	var plan := Plan.sanitize(JSON.parse_string(JSON.stringify([Plan.store_salt(id, Vector3.ZERO, "guarda"), Plan.salt_fish(id, Vector3.ZERO, "sala")])))
	assert_eq(plan.map(func(x): return x.k), ["guardar_sal", "salar"], "los pasos sobreviven a guardar y cargar")

## Salar no es comida nueva: un pescado fresco que se vuelve salado no suma a lo producido.
func test_salar_no_crea_comida() -> void:
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 5})
	var before := st.produced_food()
	st.converted("pescado_fresco", 3, "pescado", 3)
	assert_eq(st.produced_food(), before, "3 frescos que se vuelven 3 salados: la misma comida")
	st.harvested("pescado_fresco", 2)
	assert_eq(st.produced_food(), before + 2, "lo pescado sí es nuevo")

func test_en_el_decider() -> void:
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 8, "sal": 2})
	var s := Sites.new()
	var id := _saladero(s, st, Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "guardar_sal"], "sin sal guardada, primero una bolsa")
	assert_eq(st.piles[d.reserve].tipo, "sal")
	s.store_salt(id, 1)
	var e := Decider.choose(p, ctx)
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "salar"], "con sal, a salar")
	assert_eq(st.piles[e.reserve].tipo, "pescado_fresco")
	assert_eq(int(e.plan[1].n), PeopleBalance.SALT_BATCH)
	s.use_salt(id, PeopleBalance.SALT_FISH_PER_SACK - 2)
	assert_eq(int(Decider.choose(p, ctx).plan[1].n), 2, "no trae más pescado del que alcanza a salar")
	# Sin pescado fresco: espera y dice por qué
	for i in st.piles.size(): if st.piles[i].tipo == "pescado_fresco": st.piles[i].n = 0
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay pescado fresco para salar" in String(w.plan[1].que), String(w.plan[1].que))

## El bucle entero: el saladero trae sal, sala el pescado y ni el pescado ni la sal se pierden.
func test_en_el_bucle() -> void:
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 8, "sal": 2})
	var s := Sites.new()
	var id := _saladero(s, st, Vector3(25, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(22, 0, 2))
	p.job = id
	s.get_site(id)["cupo"] = 1
	s.get_site(id)["auto"] = false
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var food0 := st.total()
	var salted := func() -> int:
		for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id: return int(st.piles[i].n)
		return 0
	for f in 12000:   # unos 6 minutos de juego
		sim.step(1.0 / 30.0)
		if salted.call() >= PeopleBalance.SALT_BATCH * 2: break
	assert_eq(p.job, id, "sigue de saladero")
	assert_gte(salted.call(), PeopleBalance.SALT_BATCH * 2, "salo dos tandas")
	var hands_food := 0
	var hands_salt := 0
	for q in pp.all():
		if Stocks.is_food(q.carry): hands_food += q.carry_n
		if q.carry == "sal": hands_salt += q.carry_n
	assert_eq(st.total() + hands_food + st.eaten_total() + st.spoiled_total(), food0 + st.produced_food(), "el pescado ni se pierde ni se crea")
	assert_eq(st.amount("sal") + hands_salt + int(st.used.get("sal", 0)), 2, "la sal tampoco")
	assert_gte(int(sim.stats.get("salted", 0)), PeopleBalance.SALT_BATCH * 2)

func test_lo_que_dice_el_panel() -> void:
	assert_eq(SiteCard.salt_house_text(6, 5, ""), "Sal para 6 pescados. Pescado fresco para salar: 5.")
	assert_eq(SiteCard.salt_house_text(1, 2, ""), "Sal para un pescado. Pescado fresco para salar: 2.")
	assert_eq(SiteCard.salt_house_text(0, 0, "no hay pescado fresco para salar"), "Sin sal guardada. Espera: no hay pescado fresco para salar.")

## Lo del revisor: salar se anima con el golpe que se repite (no agachado quieto), y cuenta como
## moverse para el frío.
func test_lo_del_revisor() -> void:
	assert_eq(PeopleView.anim_for(false, {"k": "salar"}, 3.0), PeopleView.ANIM_TABLE)   # sobre la mesa (el gesto de Gemini, 10-dic)
	assert_eq(PeopleView.anim_for(false, {"k": "guardar_sal"}, 0.2), PeopleView.ANIM_TAKE)
	var pp := People.new()
	var p := _adult(pp, Vector3.ZERO)
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	sim.air_c = -5.0
	p.plan = [Plan.salt_fish(0, Vector3.ZERO, "sala")]
	var salting := sim.felt_of(p)
	p.plan = [Plan.wait(10.0, "espera")]
	assert_gt(salting, sim.felt_of(p), "salar abriga más que estar quieto")

## El tope por puesto (9-dic): con su pila de pescado salado llena (24), el saladero espera y dice por qué.
func test_con_su_pila_llena_espera() -> void:
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 8, "sal": 2})
	var s := Sites.new()
	var id := _saladero(s, st, Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	assert_eq(Decider.choose(p, ctx).why[0][0], "oficio", "con lugar, sala")
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == "pescado": st.deposit_at(i, "pescado", Crafts.FULL)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "puesto", "con la pila llena, espera")
	assert_true(d.plan.any(func(x): return "llena" in String(x.get("que", ""))), str(d.plan.map(func(x): return x.get("que", ""))))
