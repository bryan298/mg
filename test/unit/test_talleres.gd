extends GutTest
## Los talleres (docs/ALDEANOS.md 5.23): el molino, la panadería, el telar, la sastrería, la zapatería, el
## aserradero, el horno de tejas, la cantera y el barrero. La receta, por qué espera, el plan del
## Decider y el bucle entero: lo que entra se vuelve lo que sale, sin perder ni crear nada.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Una pila de cada cosa cerca de `center`, todas vacías salvo lo que se pide.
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

## Un taller terminado, con su pila.
func _taller(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id: return i
	return -1

func test_las_recetas() -> void:
	assert_eq(Crafts.kinds().size(), 14, "catorce talleres (con el ahumadero, la quesería, la mina de hierro, el horno de metales y la arquería, 7-dic)")
	for t in ["molino", "panaderia", "tejedor", "sastre", "zapatero", "aserradero", "horno_tejas", "cantera", "barrero"]:
		var r := Crafts.recipe(t)
		assert_false(r.is_empty(), t)
		var out := String(r.a)
		assert_true(PeopleBalance.FOODS.has(out) or PeopleBalance.ITEMS.has(out), "%s da algo del catálogo (%s)" % [t, out])
		if Crafts.needs_input(r): assert_true(PeopleBalance.FOODS.has(String(r.de)) or PeopleBalance.ITEMS.has(String(r.de)), "%s pide algo del catálogo" % t)
		assert_true((Sites.BUILDINGS[t].pilas as Array).any(func(e): return String(e[0]) == out), "%s tiene la pila de lo que da" % t)
		assert_gt(float(r.s), 0.0)
	# Las cadenas: el grano del campo llega al pan; el lino a la ropa; la piel a los zapatos; la arcilla a las tejas
	assert_eq(String(Crafts.recipe("molino").a), String(Crafts.recipe("panaderia").de), "el molino le da a la panadería")
	assert_eq(String(Crafts.recipe("tejedor").a), String(Crafts.recipe("sastre").de), "el telar le da a la sastrería")
	assert_eq(String(Crafts.recipe("barrero").a), String(Crafts.recipe("horno_tejas").de), "el barrero le da al horno")
	assert_eq(String(Crafts.recipe("molino").de), "grano", "el grano de la trilla")
	assert_eq(String(Crafts.recipe("tejedor").de), "lino", "el lino de los campos")
	assert_false(Crafts.needs_input(Crafts.recipe("cantera")))
	assert_true(PeopleBalance.FOODS.has("pan"), "el pan se come")
	assert_false(Crafts.is_craft("choza"))

func test_por_que_espera() -> void:
	var r := Crafts.recipe("molino")
	assert_eq(Crafts.wait_why(r, 2, 0), "", "con grano, muele")
	assert_eq(Crafts.wait_why(r, 1, 0), "no hay grano en las pilas", "con menos de lo que pide la tanda, espera")
	assert_string_contains(Crafts.wait_why(r, 10, Crafts.FULL), "llena", "con su pila llena, para")
	assert_eq(Crafts.wait_why(Crafts.recipe("cantera"), 0, 3), "", "la cantera no pide nada")
	assert_eq(Crafts.batch(r), {"sale": {"harina": 2}, "entra": {"grano": 2}})

func test_en_el_decider() -> void:
	var st := _stocks(Vector3.ZERO, {"grano": 6})
	var s := Sites.new()
	var id := _taller(s, st, "molino", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "taller"], "grano de la pila, a la mesa, a moler")
	assert_eq(st.piles[d.reserve].tipo, "grano")
	assert_eq(int(d.plan[1].n), 2)
	assert_eq(String(d.plan[-1].que), "muele el grano")
	for i in st.piles.size(): if st.piles[i].tipo == "grano": st.piles[i].n = 0
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay grano" in String(w.plan[1].que), String(w.plan[1].que))
	# La cantera no pide nada: va a la mesa y corta piedra
	var q_id := _taller(s, st, "cantera", Vector3(-30, 0, 0))
	var q := _adult(pp, Vector3(-28, 0, 2))
	q.job = q_id
	var c := Decider.choose(q, ctx.merged({"from": q.position, "job": s.get_site(q_id)}, true))
	assert_eq(c.plan.map(func(x): return x.k), ["ir", "taller"])
	assert_eq(String(c.plan[-1].herramienta), "martillo")

## El bucle entero: del grano al pan, con un molinero y un panadero. La comida no se pierde ni se crea:
## el grano que se muele sale de la comida y el pan que se hornea entra.
func test_del_grano_al_pan() -> void:
	var st := _stocks(Vector3.ZERO, {"grano": 8, "leña": 10})
	var s := Sites.new()
	var mill := _taller(s, st, "molino", Vector3(22, 0, 0))
	var bakery := _taller(s, st, "panaderia", Vector3(22, 0, 14))
	var pp := People.new()
	var miller := _adult(pp, Vector3(20, 0, 2))
	miller.job = mill
	var baker := _adult(pp, Vector3(20, 0, 12))
	baker.job = bakery
	for id in [mill, bakery]:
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
	for f in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, bakery)].n) >= 6: break
	assert_gte(int(st.piles[_own(st, bakery)].n), 6, "hubo pan (dos hornadas)")
	assert_gte(int(st.used.get("grano", 0)), 4, "se molió grano")
	var hands_food := 0
	var hands_flour := 0
	for q in pp.all():
		if Stocks.is_food(q.carry): hands_food += q.carry_n
		if q.carry == "harina": hands_flour += q.carry_n
	assert_eq(st.total() + hands_food + st.eaten_total() + st.spoiled_total(), food0 + st.produced_food(), "la comida cuadra (el grano molido sale, el pan entra)")
	assert_eq(st.amount("harina") + hands_flour + int(st.used.get("harina", 0)), int(st.produced.get("harina", 0)), "la harina cuadra")
	var hands_wood := 0
	for q in pp.all(): if q.carry == "leña": hands_wood += q.carry_n
	assert_almost_eq(float(st.amount("leña") + hands_wood) + s.burned, 10.0, 0.001, "la leña cuadra: la del horno cuenta como quemada")
	assert_gte(int(sim.stats.get("fuel", 0)), 1, "el panadero cargó el horno")

## La cantera saca piedra de la nada (es lo producido) hasta llenar su pila; el aserradero hace tablones.
func test_la_cantera_y_el_aserradero() -> void:
	var st := _stocks(Vector3.ZERO, {"madera": 3})
	var s := Sites.new()
	var quarry := _taller(s, st, "cantera", Vector3(-25, 0, 0))
	var saw := _taller(s, st, "aserradero", Vector3(25, 0, 0))
	var pp := People.new()
	var a := _adult(pp, Vector3(-22, 0, 3))
	a.job = quarry
	var b := _adult(pp, Vector3(22, 0, 3))
	b.job = saw
	for id in [quarry, saw]:
		s.get_site(id)["cupo"] = 1
		s.get_site(id)["auto"] = false
	var sim := PeopleSim.new()
	sim.query = func(p0: Vector3, p1: Vector3) -> PackedVector3Array: return PackedVector3Array([p0, Vector3(p1.x, p0.y, p1.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	for f in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, quarry)].n) >= 3 and int(st.piles[_own(st, saw)].n) >= 9: break
	assert_gte(int(st.piles[_own(st, quarry)].n), 3, "piedra de la cantera")
	assert_eq(int(st.produced.get("piedra", 0)), st.amount("piedra") + (1 if a.carry == "piedra" else 0), "la piedra de la cantera cuenta como picada")
	assert_eq(int(st.piles[_own(st, saw)].n), 9, "los tres troncos, nueve tablones")
	assert_eq(int(st.used.get("madera", 0)), 3, "los troncos se gastaron")
	assert_eq(st.amount("madera"), 0)

func test_el_horno_gasta_lena() -> void:
	var st := _stocks(Vector3.ZERO, {"harina": 6})
	var s := Sites.new()
	var id := _taller(s, st, "panaderia", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto", "sin leña, no hornea")
	assert_true("no hay leña para el horno" in String(w.plan[1].que), String(w.plan[1].que))
	for i in st.piles.size(): if st.piles[i].tipo == "leña": st.piles[i].n = 8
	var d := Decider.choose(p, ctx)
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "cargar_horno"], "primero, leña para el horno")
	assert_eq(int(d.plan[1].n), Crafts.FUEL_TRIP)
	s.get_site(id)["combustible"] = 2
	var e := Decider.choose(p, ctx)
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "taller"], "con leña adentro, a hornear")
	assert_false(Crafts.needs_fuel(Crafts.recipe("molino")), "el molino no quema leña")
	assert_true(Crafts.short_of_fuel(Crafts.recipe("horno_tejas"), 1), "el horno de tejas pide dos por tanda")
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(int(back.get_site(id).get("combustible", 0)), 2, "la leña del horno se guarda")

## La leña del horno lejos (la leñera a ~110 m, como en la aldea de muestra): a la tarde no sale, porque la
## noche corta el viaje y la leña vuelve a la pila (el horno quedaba en 0 y no salía pan); a la mañana sí.
func test_a_la_tarde_tambien_va_por_lo_del_horno() -> void:
	var st := _stocks(Vector3.ZERO, {"harina": 6, "leña": 8})
	var s := Sites.new()
	var id := _taller(s, st, "panaderia", Vector3(70, 0, 0))   # a 70 m: dentro de lo que un taller va a buscar (Storage.HAUL_MAX_M, 7-dic)
	var pp := People.new()
	var p := _adult(pp, Vector3(68, 0, 2))
	p.job = id
	var ctx := {"hour": 17.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var late := Decider.choose(p, ctx)
	assert_eq(late.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "cargar_horno"], "a las 17 también va por la leña (la noche es solo visual, 7-dic)")
	var d := Decider.choose(p, ctx.merged({"hour": 8.0}, true))
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "cargar_horno"], "a la mañana, a buscar la leña")
	s.get_site(id)["combustible"] = 3
	var e := Decider.choose(p, ctx.merged({"hour": 13.0}, true))
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "taller"], "con leña adentro, a las 13 va por la harina y hornea")
	var f := Decider.choose(p, ctx)
	assert_eq(f.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "taller"], "a las 17 también va por la harina")

func test_donde_se_ponen() -> void:
	assert_string_contains(Crafts.place_why("cantera", 0, false), "rocas")
	assert_eq(Crafts.place_why("cantera", 2, false), "", "con rocas cerca")
	assert_string_contains(Crafts.place_why("barrero", 0, false), "lago")
	assert_eq(Crafts.place_why("barrero", 0, true), "", "a la orilla de un lago")
	assert_eq(Crafts.place_why("molino", 0, false), "", "el molino va donde sea")

func test_la_ropa_de_lino_y_los_zapatos() -> void:
	var st := _stocks(Vector3.ZERO, {"ropa": 2, "zapatos": 2})
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 2))
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "day": Clock.day, "air": 15.0}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "vestirse", "sin nada que hacer, va a buscar ropa: %s" % str(d.why.slice(0, 3)))
	assert_eq(st.piles[d.reserve].tipo, "ropa", "primero la ropa")
	assert_eq(String(d.plan[-1].que), "se pone la túnica de lino")
	p.tunic_until = float(Clock.day) + 20.0
	var e := Decider.choose(p, ctx)
	assert_eq(st.piles[e.reserve].tipo, "zapatos", "con ropa, los zapatos")
	p.shoes_until = float(Clock.day) + 20.0
	assert_false(Decider.choose(p, ctx).why.any(func(x): return x[0] == "vestirse"), "con las dos, nada")
	assert_almost_eq(Clothing.warmth("afuera", false, true), Clothing.TUNIC_C, 0.001, "la túnica abriga afuera")
	assert_almost_eq(Clothing.warmth("afuera", true, true), Clothing.COAT_C, 0.001, "con abrigo, lo que abriga es el abrigo")
	assert_almost_eq(Clothing.warmth("casa", false, true), 0.0, 0.001, "adentro con fuego, nada")
	assert_eq(Clothing.garb_words(p.tunic_until, p.shoes_until, float(Clock.day)), "con ropa de lino y zapatos")
	var back := Person.new()
	back.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_almost_eq(back.tunic_until, p.tunic_until, 0.001, "se guarda")
	assert_almost_eq(back.shoes_until, p.shoes_until, 0.001)
	var kid := _adult(pp, Vector3(3, 0, 4))
	kid.born = Person.born_for(8.0, Clock.day)
	assert_false(Decider.choose(kid, ctx.merged({"from": kid.position}, true)).why.any(func(x): return x[0] == "vestirse"), "los chicos no (hay poca)")

## La ficha de un taller (5.35: antes caía en la rama de los que cosechan y se cortaba entera, con los textos de
## otro edificio): lo que hace con cada tanda y, si no hay su insumo o su leña en ninguna pila, que espera.
func test_la_ficha_del_taller_dice_su_receta() -> void:
	var mill: Dictionary = Sites.BUILDINGS.aserradero.taller
	assert_eq(SiteCard.workshop_text(mill, 5, 0), "Asierra el tronco en tablones: un tronco da 3 tablones.")
	assert_true(SiteCard.workshop_text(mill, 0, 0).ends_with("No hay troncos en ninguna pila: espera."))
	var bakery: Dictionary = Sites.BUILDINGS.panaderia.taller
	assert_true(SiteCard.workshop_text(bakery, 4, 3).contains(" y un atado de leña dan "), SiteCard.workshop_text(bakery, 4, 3))
	assert_true(SiteCard.workshop_text(bakery, 4, 0).ends_with("No hay atados de leña en ninguna pila para el fuego: espera."))
	assert_eq(SiteCard.workshop_text(Sites.BUILDINGS.cantera.taller, 0, 0), "Corta un bloque de piedra: cada vez saca 1 piedra.".replace("1 piedra", Stocks.count_words("piedra", 1)))
	for k in Sites.BUILDINGS:
		var info: Dictionary = Sites.BUILDINGS[k]
		if int(info.get("puestos", 0)) > 0 and not info.has("cosecha") and info.has("zona") and not info.get("caza", false):
			fail_test("%s tiene zona pero no cosecha: la ficha la trataría como un taller" % k)

## Un taller no va a buscar lo que necesita a más de Storage.HAUL_MAX_M (la auditoría del 7-dic: la saladera fue por
## sal a una pila del campamento a 236 m, 14 horas): espera, y dice dónde ponerlo.
func test_no_va_a_buscar_lejos_lo_que_necesita() -> void:
	var st := _stocks(Vector3.ZERO, {"harina": 6, "leña": 8})
	var s := Sites.new()
	var id := _taller(s, st, "panaderia", Vector3(200, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(198, 0, 2))
	p.job = id
	var d := Decider.choose(p, {"hour": 8.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)})
	assert_eq(d.why[0][0], "puesto")
	assert_string_contains(String(d.plan[1].que), "a más de 130 m: poné el taller junto a donde se hace")

## El ahumadero (7-dic, docs/ALDEANOS.md 5.45): dos recetas, carne y pescado fresco, con leña; lo ahumado es comida que
## dura como el queso y va al granero. Los demás talleres siguen con una sola.
func test_el_ahumadero_tiene_dos_recetas() -> void:
	var rs := Crafts.recipes("ahumadero")
	assert_eq(rs.size(), 2)
	assert_eq(rs.map(func(r): return String(r.de)), ["carne", "pescado_fresco"])
	assert_eq(Crafts.recipe("ahumadero"), rs[0], "`taller` es la primera de `recetas` (están escritas dos veces en sites.gd)")
	assert_eq(Crafts.wait_why(rs[0], int(rs[0].n_de), 0, 0, 0), "no hay leña para el fogón", "en el ahumadero es el fogón, no el horno")
	assert_eq(String(Crafts.recipe_for("ahumadero", "pescado_fresco").a), "pescado_ahumado", "con pescado en la mano, la del pescado")
	assert_eq(String(Crafts.recipe_for("ahumadero", "carne").a), "carne_ahumada")
	assert_eq(Crafts.recipe_for("ahumadero", ""), Crafts.recipe("ahumadero"), "sin nada en la mano, la primera")
	for r in rs:
		assert_true(Crafts.needs_fuel(r), "las dos con leña")
		assert_true((Sites.BUILDINGS.ahumadero.pilas as Array).any(func(e): return String(e[0]) == String(r.a)), "su pila de %s" % r.a)
		assert_true(PeopleBalance.FOODS.has(String(r.a)), "lo ahumado es comida")
		assert_gt(float(PeopleBalance.FOODS[String(r.a)].vida), float(PeopleBalance.FOODS[String(r.de)].vida) * 10.0, "y dura mucho más que lo fresco")
		assert_true(String(r.a) in Sites.BUILDINGS.granero.almacena, "va al granero")
	assert_eq(Crafts.recipes("molino").size(), 1, "los demás, una sola")
	assert_eq(Crafts.recipes("choza"), [], "lo que no es taller, ninguna")
	# Por qué espera, con las dos
	assert_eq(Crafts.combined_why(["no hay carne en las pilas", "no hay pescado fresco en las pilas"]), "no hay carne ni pescado fresco en las pilas")
	assert_eq(Crafts.combined_why(["no hay carne en las pilas", "su pila está llena (24): espera que se lleven"]), "su pila está llena (24): espera que se lleven", "la razón que no es falta de insumo")
	assert_eq(Crafts.combined_why(["no hay arcilla en las pilas"]), "no hay arcilla en las pilas", "con una sola receta, la misma de siempre")
	# Lo que pide el ahumadero se queda al lado de él (los despenseros no se lo llevan): Storage.input_users
	var s := Sites.new()
	var id := s.place("ahumadero", Vector3(10, 0, 0))
	s.get_site(id).estado = "lista"
	var users := Storage.input_users(s)
	assert_true(users.has("carne") and users.has("pescado_fresco") and users.has("leña"), str(users.keys()))

## Una partida guardada antes de que el granero sumara las pilas de lo ahumado (7-dic, el revisor): los índices de las pilas
## de después se corren. El que iba a agarrar de una pila no agarra de la que quedó en ese índice si es otra: decide de nuevo.
func test_no_agarra_de_otra_pila_si_se_corrio_el_indice() -> void:
	var st := _stocks(Vector3.ZERO, {"tablones": 5, "pan": 5})
	var pp := People.new()
	var p := _adult(pp, Vector3(6, 0, 0))
	var tablones := -1
	var pan := -1
	for i in st.piles.size():
		if st.piles[i].tipo == "tablones": tablones = i
		if st.piles[i].tipo == "pan": pan = i
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = Sites.new()
	add_child_autofree(sim)
	# El plan decía "agarrá de la pila de tablones" (su centro), pero en ese índice ahora está el pan. Se corre el paso
	# solo (`_run`): en `step` la gente vuelve a decidir apenas arranca y no llegaba a agarrar
	p.plan = [Plan.take(pan, st.piles[tablones].centro, "agarra tablones", 2), Plan.wait(30.0, "espera con lo que agarró")]
	p.step = 0
	p.step_t = 0.0
	sim._run(p, PeopleBalance.TAKE_S + 0.1)
	assert_eq(p.carry, "", "no agarró pan creyendo que eran tablones")
	assert_eq(int(st.piles[pan].n), 5, "el pan quedó en su pila")
	# Con el índice bien, agarra
	p.plan = [Plan.take(tablones, st.piles[tablones].centro, "agarra tablones", 2), Plan.wait(30.0, "espera con lo que agarró")]
	p.step = 0
	p.step_t = 0.0
	sim._run(p, PeopleBalance.TAKE_S + 0.1)
	assert_eq(p.carry, "tablones", "con el índice bien, agarra")
	assert_eq(int(st.piles[tablones].n), 3)

