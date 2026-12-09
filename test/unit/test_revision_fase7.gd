extends GutTest
## La fase 7 de la auditoría de Gemini (8-dic, revision_gemini_fase_7.md): obras (construir, mejorar, demoler,
## caminos, bueyes, carretillas y herramientas de colocación). Cada prueba fija un hallazgo verificado.

func _flat_terrain() -> TerrainData:
	var t := TerrainData.new(120, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 5.0
	return t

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

# ── F7-01: Barrows.near_free ignora sites.blocked ────────────────────────────

func test_f7_01_barrows_near_free_saltea_deposito_bloqueado() -> void:
	var s := Sites.new()
	var d1 := _built(s, "deposito", Vector3(8, 0, 0))
	s.mark_unreachable(d1, 200.0)
	var hut := s.place("choza", Vector3(25, 0, 0))
	var st := _stocks(Vector3.ZERO, {"madera": 20, "piedra": 20, "galleta": 20})
	var pp := People.new()
	var peon := _adult(pp, Vector3(0, 0, 0))
	var chosen := Decider.choose(peon, {"hour": 10.0, "camp": Vector3.ZERO, "from": peon.position, "taken": [],
		"stocks": st, "water": [{"uso": Vector3(-5, 0, 0), "mira": Vector3(-7, 0, 0), "nombre": "del pozo"}],
		"tent": Vector3.ZERO, "bed": "su manta", "sites": s, "now": 10.0, "day": float(Clock.day), "air_c": 16.0})
	assert_eq(int(chosen.get("reserve_barrow", -1)), -1, "depósito inalcanzable no debe ofrecer carretilla al peón")
	assert_eq(int(chosen.get("reserve_haul", [-1])[0]), hut, "el peón igual acarrea a mano a la obra alcanzable")

# ── F7-02 (resto): piedra devuelta por caminos sin pila abierta va a loose ──

func test_f7_02_piedra_de_camino_sin_pila_abierta_va_a_loose() -> void:
	var st := Stocks.new()
	st.setup([{"tipo": "piedra", "uso": Vector3.ZERO, "xf": Transform3D()}])
	st.piles[0]["cerrada"] = true
	assert_true(st.has_method("deposit_or_loose"), "Stocks debe ofrecer deposit_or_loose para caminos y cancelaciones")
	if st.has_method("deposit_or_loose"):
		st.call("deposit_or_loose", "piedra", 4, Vector3.ZERO)
	assert_eq(int(st.loose.get("piedra", 0)), 4, "sin pila abierta, la piedra queda en loose en vez de perderse")

# ── F7-03: demoler no desaloja ni despide si alguien lleva un bien sin otra pila ──

func test_f7_03_demoler_comprueba_carga_antes_de_forget_sites() -> void:
	var s := Sites.new()
	var saw := _built(s, "aserradero", Vector3(20, 0, 20))
	s.mark_demolish(saw)
	s.get_site(saw).demoler = Sites.demolish_work(s.get_site(saw))
	var st := Stocks.new()
	st.setup([{"tipo": "madera", "uso": Vector3(0, 0, 0), "xf": Transform3D()},
		{"tipo": "piedra", "uso": Vector3(2, 0, 0), "xf": Transform3D()}])
	var own_pile := st.add_pile("tablones", Transform3D(Basis(), Vector3(22, 0, 20)), Vector3(22, 0, 22), saw)
	var pp := People.new()
	var w := _adult(pp, Vector3(21, 0, 21))
	w.job = saw
	w.carry = "tablones"
	w.carry_n = 1
	w.plan = [Plan.drop(Vector3(22, 0, 20), "guarda tablones", own_pile)]
	w.step = 0
	var sim := PeopleSim.new()
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	assert_true(sim.has_method("carried_by_affected"), "PeopleSim debe calcular las cargas afectadas antes de forget_sites")
	if not sim.has_method("carried_by_affected"): return
	var ids := Demolition.ids_of(s, saw)
	var own := Demolition.own_piles(st, ids)
	var carried: Array = sim.call("carried_by_affected", ids, own)
	var why: String = Demolition.new().call("why_not", s, st, saw, carried)
	assert_ne(why, "", "debe frenar antes de forget_sites cuando el trabajador lleva el único bien sin otra pila")
	# que conserva el puesto lo prueba test_revision_fase12 (con Main.demolish_site): acá nadie llamaba a forget_sites

# ── F7-04: boyero y corral inalcanzable ──────────────────────────────────────

func test_f7_04_corral_inalcanzable_bloquea_buey_y_suelta_ox_hold() -> void:
	var s := Sites.new()
	var pen_id := _built(s, "corral", Vector3(20, 0, 20))
	var pen := s.get_site(pen_id)
	s.place("choza", Vector3(40, 0, 20))
	var st := _stocks(Vector3.ZERO, {"madera": 30, "piedra": 30, "galleta": 20})
	var oxen := Oxen.new()
	var ox := oxen.add("Pinto")
	ox["corral"] = pen_id
	ox["pos"] = pen.pos
	var pp := People.new()
	var boyero := _adult(pp, Vector3(5, 0, 5))
	boyero.job = pen_id
	var gate: Vector3 = Oxen.gate_points(pen)[0]
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		if Vector2(b.x - gate.x, b.z - gate.z).length() < 3.0:
			return PackedVector3Array([a, a])
		return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.oxen = oxen
	sim.water = [{"uso": Vector3(-5, 0, 0), "mira": Vector3(-7, 0, 0), "nombre": "del pozo"}]
	add_child_autofree(sim)
	boyero.plan = [Plan.go_to(gate, "va al corral"), Plan.ox(int(ox.id), "tomar", ox.pos, "pone el yugo")]
	boyero.step = 0
	assert_true(sim._unreachable_work(boyero), "_unreachable_work debe reconocer el paso 'buey'")
	assert_true(s.blocked(pen_id, sim.now_hours()), "el corral queda marcado inalcanzable")
	var held := oxen.hold(s, st, {pen_id: [boyero.position]}, sim.now_hours())
	assert_true(held.is_empty(), "Oxen.hold no debe retener material para un corral inalcanzable")
	var chosen := Decider.choose(boyero, {"hour": 10.0, "camp": Vector3.ZERO, "from": boyero.position, "taken": [],
		"stocks": st, "water": sim.water, "tent": Vector3.ZERO, "bed": "su manta", "sites": s, "oxen": oxen,
		"now": sim.now_hours(), "day": float(Clock.day), "air_c": 16.0})
	assert_ne(int(chosen.get("reserve_ox", -1)), int(ox.id), "el boyero no vuelve a elegir el corral bloqueado")

# ── F7-05: validaciones en MarketTool, BuildTool.check_trace y WallTool ──────

func test_f7_05_market_tool_cruce_caminos_fauna_y_candado() -> void:
	var t := _flat_terrain()
	var s := Sites.new()
	s.unlock_all = false
	var fields := Fields.new()
	fields.add_quad([Vector3(22, 5, 28), Vector3(38, 5, 28), Vector3(38, 5, 32), Vector3(22, 5, 32)])
	var roads := Roads.new()
	roads.add(PackedVector3Array([Vector3(50, 5, 10), Vector3(50, 5, 60)]), [{}, {}])
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(80, 5, 80), "radio": 12.0, "tope": 4, "inicial": 2}], 1, 1)
	var mt := MarketTool.new()
	mt.sites = s
	mt.fields = fields
	mt.set("roads", roads)
	mt.set("wildlife", w)
	mt.terrain = t
	add_child_autofree(mt)
	var cross_field := [Vector3(26, 5, 18), Vector3(34, 5, 18), Vector3(34, 5, 42), Vector3(26, 5, 42)]
	assert_ne(mt.check(cross_field), "", "sin ayuntamiento, el mercado debe quedar bloqueado")
	s.unlock_all = true
	assert_eq(mt.check(cross_field), "pisa un campo", "debe detectar cruce de aristas con un campo")
	var on_road := [Vector3(44, 5, 25), Vector3(56, 5, 25), Vector3(56, 5, 39), Vector3(44, 5, 39)]
	assert_eq(mt.check(on_road), "pisa un camino", "debe rechazar trazar mercado sobre un camino")
	var on_wolves := [Vector3(74, 5, 74), Vector3(86, 5, 74), Vector3(86, 5, 86), Vector3(74, 5, 86)]
	assert_string_contains(mt.check(on_wolves), "lobos", "debe rechazar trazar mercado en territorio de lobos")

func test_f7_05_cementerio_check_trace_fauna_y_candado() -> void:
	var t := _flat_terrain()
	var s := Sites.new()
	s.unlock_all = false
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(40, 5, 40), "radio": 12.0, "tope": 4, "inicial": 2}], 1, 1)
	var bt := BuildTool.new()
	bt.sites = s
	bt.terrain = t
	bt.wildlife = w
	bt.tipo = "cementerio"
	add_child_autofree(bt)
	var tr := BuildTool.trace_from(Vector3(40, 5, 40), Vector3(40, 5, 40), 0.0)
	assert_ne(bt.check_trace(tr), "", "cementerio bloqueado sin ayuntamiento nivel requerido")
	s.unlock_all = true
	assert_string_contains(bt.check_trace(tr), "lobos", "check_trace debe rechazar territorio de lobos")

# ── F7-06: WallTool ignora pilas cerradas y filtra muros en demolición ───────

func test_f7_06_wall_tool_pilas_cerradas_y_muro_en_demolicion() -> void:
	var t := _flat_terrain()
	var s := Sites.new()
	s.unlock_all = true
	var st := Stocks.new()
	st.setup([{"tipo": "madera", "uso": Vector3(20, 5, 20), "xf": Transform3D(Basis(), Vector3(20, 5, 20))}])
	st.piles[0]["cerrada"] = true
	var wt := WallTool.new()
	wt.sites = s
	wt.stocks = st
	wt.terrain = t
	add_child_autofree(wt)
	assert_eq(wt._blocked_why(Vector3(20, 5, 20), 0.5), "", "una pila cerrada no debe bloquear empalizadas")
	var wid := s.place_wall("empalizada", Vector3(30, 5, 30), Vector3(42, 5, 30), 1)
	s.get_site(wid).estado = "lista"
	s.mark_demolish(wid)
	var g := wt.gate_spot(Vector3(36, 5, 30))
	assert_true(g.is_empty(), "no se puede poner portón sobre empalizada en demolición")
	assert_string_contains(wt.why_not, "desarmando", "el aviso debe decir que la empalizada se está desarmando")

# ── F7-07: Sites.fence_obstacles del mercado abierto no duplica ni tapa COUNTER

func test_f7_07_mercado_fence_obstacles_no_tapa_mostrador() -> void:
	var s := Sites.new()
	var rect := [Vector3(0, 0, 0), Vector3(26, 0, 0), Vector3(26, 0, 12), Vector3(0, 0, 12)]
	var mid := s.place_market(rect)
	var m := s.get_site(mid)
	m.estado = "lista"
	var before := Sites.fence_obstacles(m)
	assert_gt(before.size(), 0, "antes de abrir todavía describe sus puestos")
	var slots := Sites.market_slots(m)
	var sl0: Array = slots[0]
	var yaw0 := Marketplace.yaw_of(sl0[1])
	var counter := (sl0[0] as Vector3) + Basis(Vector3.UP, yaw0) * Market.COUNTER
	var box0: Array = before[0]
	var loc := Basis(Vector3.UP, -float(box0[5])) * (counter - (box0[2] as Vector3))
	assert_true(absf(loc.x) > float(box0[3]) or absf(loc.z) > float(box0[4]), "Market.COUNTER debe quedar fuera de la caja del puesto")
	s.open_market(mid, Marketplace.assign_rubros(slots.size(), {"verduras": 10}))
	assert_eq(Sites.fence_obstacles(m).size(), 0, "una vez abierto el mercado, los obstáculos los ponen sus puestos sin duplicar")

# ── F7-08: SiteCard revalida requisitos al pulsar Mejorar ────────────────────

func test_f7_08_site_card_revalida_al_pulsar_mejorar() -> void:
	var s := Sites.new()
	s.unlock_all = true
	var hid := _built(s, "choza", Vector3(10, 0, 10))
	var h := s.get_site(hid)
	var pp := People.new()
	var p := _adult(pp, Vector3(10, 0, 10))
	p.home = hid
	p.tunic_until = float(Clock.day) + 30.0
	h["comidas"] = {"galleta": float(Clock.day), "pescado": float(Clock.day)}
	h["sin_lena"] = []
	var world := Node3D.new()
	add_child_autofree(world)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, _flat_terrain(), world)
	card.people = pp
	card.select(hid)
	assert_false(card._grow_btn.disabled, "con requisitos cumplidos el botón queda habilitado")
	# Cambia el estado en la ventana de 0,25 s antes del próximo _refresh()
	p.home = -1
	card._grow_btn.pressed.emit()
	assert_false(h.has("mejora"), "no debe iniciar mejora si al hacer clic ya no cumple requisitos")

# ── F7-09: BuildTool._unhandled_input ignora KEY_NONE ────────────────────────

func test_f7_09_build_tool_ignora_key_none() -> void:
	var s := Sites.new()
	s.unlock_all = true
	var bt := BuildTool.new()
	bt.sites = s
	add_child_autofree(bt)
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_NONE
	bt._unhandled_input(ev)
	assert_false(bt.active, "KEY_NONE (0) no debe activar ninguna obra")

# ── F7-10: Roads._merge_small y cancel_upgrade no dejan piedra atrapada ──────

func test_f7_10_roads_merge_small_y_cancel_upgrade_no_atrapan_piedra() -> void:
	var pieces := [
		{"a": 0.0, "b": 10.0, "nivel": 1, "meta": 1, "trabajo": 0.0, "tapan": [], "piedra": 0, "mejora": true},
		{"a": 10.0, "b": 12.0, "nivel": 0, "meta": 1, "trabajo": 0.0, "tapan": [], "piedra": 2, "mejora": true},
	]
	var merged := Roads._merge_small(pieces)
	assert_eq(merged.size(), 1)
	assert_false(bool(merged[0].mejora), "un tramo fusionado que ya alcanzó su meta no debe quedar marcado mejora=true")
	var r := Roads.new()
	var rid := int(r.add(PackedVector3Array([Vector3(0, 0, 0), Vector3(12, 0, 0)]), [{}, {}]).id)
	var tr: Dictionary = r.get_road(rid).tramos[0]
	tr.nivel = 1
	tr.meta = 1
	tr.mejora = true
	tr.piedra = 2
	var back := r.cancel_upgrade(rid)
	assert_eq(back, 2, "cancel_upgrade debe devolver piedra sobrante aunque meta <= nivel")
	assert_eq(int(tr.piedra), 0)
