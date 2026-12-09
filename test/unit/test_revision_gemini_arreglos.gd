extends GutTest
## La revisión de los arreglos de Gemini, fases 7 a 10 (8-dic, rama gemini/arreglos-fases-7-10): cinco revisores
## independientes encontraron seis errores que esos arreglos metieron. Cada prueba fija uno y cae sin su arreglo.

func _adult(pp: People, at: Vector3 = Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _flat_terrain() -> TerrainData:
	var t := TerrainData.new(120, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 5.0
	return t

func _sim(pp: People, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	return sim

# ── Fase 10: world_changed volvía a probar obras, cosecha y campos, pero ya no caminos ni tumbas ──────────────────
# (Gemini metió _walk_touches_areas en medio de la función y esas dos líneas quedaron abajo de su return.)

func test_world_changed_vuelve_a_probar_caminos_y_tumbas() -> void:
	var s := Sites.new()
	var pp := People.new()
	_adult(pp)
	var sim := _sim(pp, s)
	var r := Roads.new()
	var d := r.add(PackedVector3Array([Vector3(0, 0, 0), Vector3(40, 0, 0)]), [{}, {}])
	sim.roads = r
	r.mark_unreachable(int(d.id), 0, 1.0e9)
	sim.burials.mark_unreachable(7, 1.0e9)
	assert_true(r.blocked(int(d.id), 0, 0.0))
	sim.world_changed([[Vector3(500, 0, 500), 6.0]])   # una obra lejos: igual se vuelve a probar lo que quedó de lado
	assert_false(r.blocked(int(d.id), 0, 0.0), "el tramo de camino que no se alcanzaba vuelve a probarse")
	assert_true(sim.burials._blocked.is_empty(), "y el muerto que no se alcanzaba, también")

# ── Fase 7: demoler se frenaba por una presa o un cuerpo en la mano (el filtro nombraba "muerto") ─────────────────

func test_demoler_no_se_frena_por_lo_que_queda_en_el_suelo() -> void:
	var s := Sites.new()
	var saw := _built(s, "aserradero", Vector3(20, 0, 20))
	var st := Stocks.new()
	st.setup([{"tipo": "madera", "uso": Vector3(0, 0, 0), "xf": Transform3D()}])
	var own_pile := st.add_pile("tablones", Transform3D(Basis(), Vector3(22, 0, 20)), Vector3(22, 0, 22), saw)
	var pp := People.new()
	var w := _adult(pp, Vector3(21, 0, 21))
	w.job = saw
	w.plan = [Plan.go_to(Vector3(22, 0, 20), "vuelve al aserradero")]
	w.step = 0
	var sim := _sim(pp, s)
	sim.stocks = st
	var ids := Demolition.ids_of(s, saw)
	var own := Demolition.own_piles(st, ids)
	for load in ["presa_ciervo", "cuerpo", "herido", "agua"]:   # _drop las deja en el suelo o las tira: no buscan pila
		w.carry = load
		w.carry_n = 1
		assert_eq(sim.carried_by_affected(ids, own), [], "%s no vuelve a una pila" % load)
	w.carry = "tablones"   # lo que sí vuelve a su pila (y la única es la del aserradero): frena
	assert_eq(sim.carried_by_affected(ids, own), ["tablones"])
	assert_ne(Demolition.why_not(s, st, saw, ["tablones"]), "")

func test_demoler_lo_del_puesto_vuelve_al_puesto() -> void:
	var s := Sites.new()
	var stall := _built(s, "puesto", Vector3(20, 0, 20))
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var w := _adult(pp, Vector3(21, 0, 21))
	w.job = stall
	w.carry = "pan"
	w.carry_n = 2
	w.plan = [{"k": "despensa", "n": 2, "casa": stall}, Plan.go_to(Vector3(30, 0, 20), "lleva al puesto")]
	w.step = 1   # ya lo sacó de su puesto: _drop lo devuelve ahí, no a una pila
	var sim := _sim(pp, s)
	sim.stocks = st
	var ids := Demolition.ids_of(s, stall)
	assert_eq(sim.carried_by_affected(ids, Demolition.own_piles(st, ids)), [], "no pide pila para lo que vuelve al puesto")

# ── Fase 9: la nota del almacén decía "queda lejos" con uno al lado (comparaba contra "cerca") ────────────────────

func test_nota_del_almacen_con_uno_al_lado() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var far := _built(s, "almacen", Vector3(300, 0, 0))
	var near := _built(s, "almacen", Vector3(3, 0, 0))
	var yard := _built(s, "aserradero", Vector3(0, 0, 0))
	for id in [far, near, yard]:
		for e in Sites.yard_piles(s.get_site(id)):
			st.add_pile(e[0], e[1], e[2], id, e[3], Storage.cap_of(s.get_site(id)))
	var tab := -1
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == yard: tab = i
	assert_eq(Storage.skip_why(s.get_site(near), st, s, tab), "al lado", "el caso de la prueba: uno pegado")
	var world := Node3D.new()
	add_child_autofree(world)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, _flat_terrain(), world)
	card.stocks = st
	card.people = People.new()
	assert_eq(card.store_pickup_note(s.get_site(yard)), "", "con un almacén al lado no dice que otro queda lejos")

# ── Fase 9: la ventana de oficios decía "Boyeros 2/0" en un corral sin bueyes (la simulación igual pone 2) ─────────

func test_boyeros_la_ventana_dice_lo_que_pone_la_simulacion() -> void:
	var s := Sites.new()
	var pen := _built(s, "corral", Vector3(10, 0, 10))   # automático, sin bueyes
	var pp := People.new()
	for i in 4: _adult(pp, Vector3(i, 0, 0))
	Jobs.assign(pp.all(), s, float(Clock.day))
	var working := pp.all().filter(func(p): return p.job == pen).size()
	var sm := ProfessionsWindow.summary(pp.all(), s, float(Clock.day), Oxen.new())
	assert_eq(int(sm.oficios.corral.trabajan), working)
	assert_true(int(sm.oficios.corral.puestos) >= working, "no muestra más trabajando que puestos (antes, 2/0)")
	assert_eq(int(sm.oficios.corral.tope), 0, "el + sigue topado por los bueyes (fase 9 de Gemini)")

# ── Fase 8: las reglas de población volvieron a como estaban (el usuario, 8-dic) ──────────────────────────────────

func _family_world() -> Array:
	var s := Sites.new()
	var h1 := _built(s, "choza", Vector3(10, 0, 0))
	s.get_site(h1)["nivel"] = 2   # 6 camas
	var pp := People.new()
	var mom := _adult(pp)
	mom.sex = "f"
	var dad := _adult(pp)
	dad.sex = "m"
	mom.family = 1
	dad.family = 1
	mom.partner = dad.id
	dad.partner = mom.id
	mom.home = h1
	dad.home = h1
	var sim := _sim(pp, s)
	var fr := FamiliesRun.new()
	add_child_autofree(fr)
	fr.setup(pp, sim, s, Stocks.new(), null)
	return [s, h1, pp, fr, mom, dad]

func test_el_hijo_adulto_se_junta_en_la_casa_de_sus_padres() -> void:
	var w := _family_world()
	var pp: People = w[2]
	var fr: FamiliesRun = w[3]
	var kid := _adult(pp)
	kid.sex = "m"
	kid.family = 1
	kid.parents = [w[4].id, w[5].id]
	kid.home = w[1]
	var bride := _adult(pp)
	bride.sex = "f"
	assert_eq(fr.home_for(kid, bride), w[1], "ALDEANOS 5.16: la de uno de ellos con lugar (con Gemini, -1)")

func test_el_que_vive_en_una_casa_que_se_demuele_espera_otra() -> void:
	var w := _family_world()
	var s: Sites = w[0]
	var pp: People = w[2]
	var fr: FamiliesRun = w[3]
	var old := _built(s, "choza", Vector3(60, 0, 0))   # otra familia vive en una choza que se va a demoler
	var a := _adult(pp)
	var b := _adult(pp)
	for p in [a, b]:
		p.family = 2
		p.home = old
	assert_eq(fr.waiting_groups(), [], "con su casa en pie, no esperan")
	s.mark_demolish(old)
	assert_eq(fr.waiting_groups(), [2], "con la casa marcada para demoler, esperan otra (Homes.plan ya no la cuenta)")
	assert_true(Families.room_for_waiting(fr.free_by_house(), fr.waiting_groups()), "y la choza de 6 de la otra familia les alcanza")

# ── Fase 8: el libro de cuentas ──────────────────────────────────────────────────────────────────────────────────

func _ledger_world() -> Array:
	var pp := People.new()
	_adult(pp)
	var st := Stocks.new()
	st.setup([])
	var pw := st.add_pile("madera", Transform3D(), Vector3.ZERO)
	st.deposit_at(pw, "madera", 10)
	var s := Sites.new()
	var r := Roads.new()
	var led := Ledger.new()
	led.start(pp.all(), st, s, [], r)
	return [pp, st, s, r, led, pw]

func test_libro_cancelar_una_obra_no_tapa_lo_usado() -> void:
	var w := _ledger_world()
	var pp: People = w[0]
	var st: Stocks = w[1]
	var s: Sites = w[2]
	var r: Roads = w[3]
	var led: Ledger = w[4]
	var obra := s.place("choza", Vector3(25, 0, 0))
	st.piles[w[5]].n -= 6
	s.deliver(obra, "madera", 6, 1)
	var r1 := led.record(1, pp.all(), [], st, s, r)
	assert_eq(int(r1.usado.get("madera", 0)), 6, "lo entregado a la obra cuenta como usado")
	s.cancel(obra)   # día 2: se cancela y vuelven los 6; un taller gasta 4
	st.deposit_at(w[5], "madera", 6)
	st.consumed("madera", 4)
	var r2 := led.record(2, pp.all(), [], st, s, r)
	assert_eq(int(r2.usado.get("madera", 0)), 4, "lo que vuelve de la obra no tapa lo que se usó ese día")

func test_libro_lo_que_va_y_vuelve_no_se_cuenta_dos_veces() -> void:
	var w := _ledger_world()
	var pp: People = w[0]
	var st: Stocks = w[1]
	var s: Sites = w[2]
	var r: Roads = w[3]
	var led: Ledger = w[4]
	var a := s.place("choza", Vector3(25, 0, 0))
	s.deliver(a, "madera", 6, 1)
	assert_eq(int(led.record(1, pp.all(), [], st, s, r).usado.get("madera", 0)), 6)
	s.cancel(a)   # se cancela (o se pone un portón sobre la empalizada a medio hacer): vuelven los 6…
	var b := s.place("choza", Vector3(40, 0, 0))
	s.deliver(b, "madera", 6, 2)   # …y van a otra obra: la madera en obras es la misma
	assert_eq(int(led.record(2, pp.all(), [], st, s, r).usado.get("madera", 0)), 0, "con un contador de entregas, 6 de más")
	var c := s.place("choza", Vector3(55, 0, 0))
	s.deliver(c, "madera", 6, 3)
	assert_eq(int(led.record(3, pp.all(), [], st, s, r).usado.get("madera", 0)), 6, "lo nuevo, sí")

func test_libro_lo_perdido_al_demoler_no_se_cuenta_dos_veces() -> void:
	var w := _ledger_world()
	var pp: People = w[0]
	var st: Stocks = w[1]
	var s: Sites = w[2]
	var r: Roads = w[3]
	var led: Ledger = w[4]
	var obra := s.place("choza", Vector3(25, 0, 0))
	s.deliver(obra, "madera", 6, 1)
	led.record(1, pp.all(), [], st, s, r)
	s.cancel(obra)   # se va de las obras: 3 vuelven a la pila y 3 se pierden (Main.demolish_site con DEMOLISH_REFUND < 1)
	st.consumed_in_works("madera", 3)
	st.deposit_at(w[5], "madera", 3)
	var r2 := led.record(2, pp.all(), [], st, s, r)
	assert_eq(int(r2.usado.get("madera", 0)), 0, "lo perdido ya se contó al entrar a la obra")
	assert_eq(int(st.used.get("madera", 0)), 3, "pero sigue gastado en Stocks (la cuenta de la partida emulada)")

func test_libro_la_piedra_del_camino_cuenta_al_quedar_puesta() -> void:
	var w := _ledger_world()
	var r: Roads = w[3]
	var led: Ledger = w[4]
	r.spent += 5
	var r1 := led.record(1, (w[0] as People).all(), [], w[1], w[2], r)
	assert_eq(int(r1.usado.get("piedra", 0)), 5)

func test_libro_de_una_partida_vieja_no_salta_al_cargar() -> void:
	var w := _ledger_world()
	var st: Stocks = w[1]
	var s: Sites = w[2]
	var r: Roads = w[3]
	var led: Ledger = w[4]
	var d := led.save_state()
	assert_eq(int(d.version), Ledger.VERSION)
	d.erase("version")   # un libro guardado antes de contar las obras y la piedra puesta
	d.erase("obras_max")
	r.spent = 40         # la partida vieja ya tenía 40 piedras puestas en caminos (Roads guardaba `spent` desde 13c)
	var obra := s.place("choza", Vector3(25, 0, 0))
	s.deliver(obra, "madera", 6, 1)   # y 6 troncos en una obra
	var back := Ledger.new()
	back.load_state(JSON.parse_string(JSON.stringify(d)))
	back.rebase_works(st, s, r)   # lo que hace Main apenas termina de cargar
	var r1 := back.record(5, (w[0] as People).all(), [], st, s, r)
	assert_eq(int(r1.usado.get("piedra", 0)), 0, "las 40 de antes no entran todas como usadas esa noche")
	assert_eq(int(r1.usado.get("madera", 0)), 0, "ni los troncos que ya estaban en la obra")
	r.spent += 2
	var r2 := back.record(6, (w[0] as People).all(), [], st, s, r)
	assert_eq(int(r2.usado.get("piedra", 0)), 2, "lo de después sí")

func test_la_marca_y_lo_perdido_se_guardan() -> void:
	var w := _ledger_world()
	var st: Stocks = w[1]
	var s: Sites = w[2]
	var led: Ledger = w[4]
	var obra := s.place("choza", Vector3(25, 0, 0))
	s.deliver(obra, "madera", 4, 1)
	led.record(1, (w[0] as People).all(), [], st, s, w[3])
	var lost := Stocks.new()   # lo perdido al demoler se guarda (aparte: acá la obra sigue entera)
	lost.setup([])
	lost.consumed_in_works("madera", 2)
	var st2 := Stocks.new()
	st2.setup([])
	st2.load_state(JSON.parse_string(JSON.stringify(lost.save_state())))
	assert_eq(int(st2.works_lost.get("madera", 0)), 2)
	var back := Ledger.new()
	back.load_state(JSON.parse_string(JSON.stringify(led.save_state())))
	s.cancel(obra)   # después de cargar: lo que vuelve no se cuenta, y volver a entregarlo tampoco
	var o2 := s.place("choza", Vector3(40, 0, 0))
	s.deliver(o2, "madera", 4, 2)
	assert_eq(int(back.record(2, (w[0] as People).all(), [], st, s, w[3]).usado.get("madera", 0)), 0, "la marca sobrevive al guardado")
