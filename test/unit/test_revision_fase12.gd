extends GutTest
## La fase 12 de la auditoría de Gemini (8-dic, revision_gemini_fase_12.md): ¿las pruebas prueban algo? Deshizo diez
## arreglos de las fases 1 a 10 y los de las fases 6 a 10 no hacían caer ninguna prueba. Estas pruebas miran lo que pasa
## en la aldea (no la forma del código) y cada una cae con su arreglo deshecho. Las de la fase 10 cambian las que solo
## miraban que existiera un índice o contaban llamadas (H12-01): comparan la grilla contra el recorrido completo.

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

func _sim(pp: People, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	return sim

# ── M6 (fase 6): no se cava en una fosa que se está demoliendo; lo nota al llegar, no después de cavar ────────────

func test_no_cava_en_una_fosa_que_se_demuele() -> void:
	var s := Sites.new()
	var pit := _built(s, "fosa", Vector3(20, 0, 0))
	var d := Deaths.new()
	var dead := Person.new()
	dead.id = 500
	dead.name = "Ilda"
	dead.born = Person.born_for(40.0, 10.0)
	d.add(dead, "vejez", 10.0, Vector3(15, 0, 0), 0.0)
	var pp := People.new()
	var g := _adult(pp, Vector3(20, 0, 4))   # en la boca de la fosa
	var sim := _sim(pp, s)
	sim.deaths = d
	sim.burials.claim(500, g.id, pit, -1)
	g.carry = "cuerpo"
	g.carry_n = 100
	d.carry(500, true)
	g.plan = [Plan.bury(500, pit, -1, Vector3(20, 0, 0), "echa a Ilda en la fosa")]
	g.step = 0
	assert_true(s.mark_demolish(pit, true))
	sim._run(g, 0.5)
	assert_false(g.plan.any(func(st): return st.get("k") == "enterrar"), "la deja al llegar: no se queda cavando hasta el final")
	assert_eq(g.step_t, 0.0)

# ── M7 (fase 7): demoler con alguien que lleva algo sin otra pila: se frena ANTES de despedirlo ───────────────────

func test_demoler_se_frena_antes_de_despedir() -> void:
	var s := Sites.new()
	var saw := _built(s, "aserradero", Vector3(20, 0, 20))
	s.mark_demolish(saw)
	s.get_site(saw).demoler = Sites.demolish_work(s.get_site(saw))
	var st := Stocks.new()
	st.setup([{"tipo": "madera", "uso": Vector3(0, 0, 0), "xf": Transform3D()}])
	var own_pile := st.add_pile("tablones", Transform3D(Basis(), Vector3(22, 0, 20)), Vector3(22, 0, 22), saw)
	var pp := People.new()
	var w := _adult(pp, Vector3(21, 0, 21))
	w.job = saw
	w.carry = "tablones"
	w.carry_n = 1
	w.plan = [Plan.drop(Vector3(22, 0, 20), "guarda tablones", own_pile)]
	w.step = 0
	var sim := _sim(pp, s)
	sim.stocks = st
	var main = load("res://src/main/main.gd").new()   # sin _ready: solo lo que usa demolish_site
	autofree(main)
	main.sites = s
	main.stocks = st
	main.people_sim = sim
	main.people = pp
	var why: String = main.demolish_site(saw)
	assert_string_contains(why, "tablones", "no hay otra pila de tablones: se frena")
	assert_eq(w.job, saw, "y el aserrador conserva su puesto (antes lo despedía y recién después se frenaba)")
	assert_eq(w.carry, "tablones", "con los tablones en la mano")
	assert_false(s.get_site(saw).is_empty(), "el aserradero sigue")

# ── M9 (fase 9): una obra sin tarjeta muestra su medallón ─────────────────────────────────────────────────────────

func test_sin_tarjeta_el_medallon() -> void:
	assert_false(ResourceLoader.exists(Toolbar.CARD_ICONS % "puesto"), "el caso de la prueba: el puesto no tiene tarjeta")
	assert_eq(Toolbar.card_icon_path("puesto"), Toolbar.BUILDING_ICONS % "puesto")
	assert_true(ResourceLoader.exists(Toolbar.card_icon_path("puesto")), "y su medallón existe")
	assert_eq(Toolbar.card_icon_path("choza"), Toolbar.CARD_ICONS % "choza", "con tarjeta, la tarjeta")
	for lvl in TownHall.LEVELS:   # todo lo que desbloquea el ayuntamiento tiene algo que mostrar
		for tipo in TownHall.LEVELS[lvl].desbloquea:
			assert_true(ResourceLoader.exists(Toolbar.card_icon_path(String(tipo))), "ícono de %s" % tipo)

# ── M10 (fase 10): las piedritas no se rearman por un cambio que no mueve la obra ───────────────────────────────────

func test_las_piedritas_no_se_rearman_por_un_cambio_de_trabajo() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var fv := FellingView.new()
	autofree(fv)
	fv.setup(Harvest.new(), null, People.new(), s, null)
	s.changed.emit(hut)
	fv._dirty = false
	s.store_fuel(hut, "leña", 2)   # entra leña: cambia la obra, no su lugar
	s.changed.emit(hut)
	assert_false(fv._dirty, "un cambio que no mueve la obra no rearma las piedritas")
	s.get_site(hut).pos = Vector3(30, 0, 0)
	s.changed.emit(hut)
	assert_true(fv._dirty, "si cambia su lugar, sí")

# ── H12-01: la fase 10, con resultados en vez de forma ────────────────────────────────────────────────────────────

func test_mudanzas_cambian_dos_que_viven_lejos_de_su_trabajo() -> void:
	var s := Sites.new()
	var h1 := _built(s, "choza", Vector3(0, 0, 0))
	var h2 := _built(s, "choza", Vector3(200, 0, 0))
	var w1 := _built(s, "aserradero", Vector3(205, 0, 10))
	var w2 := _built(s, "aserradero", Vector3(5, 0, 10))
	var pp := People.new()
	var a := _adult(pp)
	var b := _adult(pp)
	for q in [a, b]:
		for i in 3: _adult(pp).home = h1 if q == a else h2   # las dos chozas llenas: solo se puede cambiar
	a.home = h1
	a.job = w1
	b.home = h2
	b.job = w2
	Homes.plan(pp.all(), s, Vector3(100, 0, 0), [Vector3(100, 0, 0)], Callable(), INF)
	assert_eq(a.home, h2, "el que trabaja junto a la otra choza se muda allá")
	assert_eq(b.home, h1, "y el otro, a la suya")

func test_lugares_ocupados_la_grilla_da_lo_mismo_que_el_recorrido() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1208
	var diffs := 0
	for round in 10:
		var pp := People.new()
		for i in 60:
			var p := _adult(pp, Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150)))
			if rng.randf() < 0.5: p.plan = [Plan.go_to(Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150)), "va")]
		var sim := _sim(pp, Sites.new())
		for p in pp.all():
			sim.frame = 0   # sin grilla: recorre a todos
			var lin: Array = sim._taken_near(p)
			sim.frame = 10 + round   # con la grilla del cuadro
			var grid: Array = sim._taken_near(p)
			lin.sort()
			grid.sort()
			if lin != grid: diffs += 1
	assert_eq(diffs, 0)

func test_fauna_cerca_la_grilla_da_lo_mismo_que_el_recorrido() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var pp := People.new()
	for i in 80: _adult(pp, Vector3(rng.randf_range(-400, 400), 0, rng.randf_range(-400, 400)))
	var run := WildlifeRun.new()
	autofree(run)
	var folks := pp.all()
	run._build_folks_grid(folks)
	var diffs := 0
	for i in 2000:   # incluye los bordes de celda: puntos en múltiplos de LOD_NEAR
		var pos := Vector3(rng.randf_range(-450, 450), 0, rng.randf_range(-450, 450))
		if i % 4 == 0: pos = Vector3(roundf(pos.x / WildlifeRun.LOD_NEAR) * WildlifeRun.LOD_NEAR, 0, roundf(pos.z / WildlifeRun.LOD_NEAR) * WildlifeRun.LOD_NEAR)
		var grid := run._near(pos, Vector3.INF, folks)
		var lin := false   # la cuenta a mano, persona por persona (una copia de la lista no sirve: `==` compara el contenido y usa la grilla igual)
		for p in folks:
			if Vector2(p.position.x - pos.x, p.position.z - pos.z).length() < WildlifeRun.LOD_NEAR: lin = true
		if grid != lin: diffs += 1
	assert_eq(diffs, 0)

func test_la_ruta_se_rehace_cuando_cambia_la_red() -> void:
	var r := Roads.new()   # dos tramos rectos de 0 a 400 por (200, 0), y un rodeo por (200, 150)
	var d1 := r.get_road(int(r.add(PackedVector3Array([Vector3(0, 0, 0), Vector3(200, 0, 0)]), [{}, {}]).id))
	var d2 := r.get_road(int(r.add(PackedVector3Array([Vector3(200, 0, 0), Vector3(400, 0, 0)]), [{"tipo": "nodo", "nodo": int(d1.b)}, {}]).id))
	r.add(PackedVector3Array([Vector3(0, 0, 0), Vector3(200, 0, 150), Vector3(400, 0, 0)]), [{"tipo": "nodo", "nodo": int(d1.a)}, {"tipo": "nodo", "nodo": int(d2.b)}])
	for rd in r.roads:
		for tr in rd.tramos: tr.nivel = 2
	r.changed.emit(-1)
	var straight := RoadRoutes.best(r, Vector3(-30, 0, 0), Vector3(430, 0, 0), 2.0)
	assert_false(straight.is_empty(), "por los caminos es más rápido")
	assert_false(Array(straight.puntos).any(func(q): return q.z > 100.0), "por los dos tramos rectos")
	r.remove(int(d2.id))   # se saca el tramo de la derecha: queda el rodeo
	var around := RoadRoutes.best(r, Vector3(-30, 0, 0), Vector3(430, 0, 0), 2.0)
	assert_true(around.is_empty() or Array(around.puntos).any(func(q): return q.z > 100.0), "no pasa por el tramo que ya no está (la caché de la red se rehizo)")

func test_las_barras_de_vida_se_apagan() -> void:
	var pp := People.new()
	for i in 5: _adult(pp)
	var hb := HealthBars.new()
	add_child_autofree(hb)
	hb.setup(pp, null)
	hb.mode = HealthBars.ALL
	hb._process(0.016)
	assert_eq(hb.multimesh.visible_instance_count, 5)
	hb.mode = HealthBars.NONE
	hb._process(0.016)
	assert_eq(hb.multimesh.visible_instance_count, 0, "apagadas: ninguna a la vista")
	hb.mode = HealthBars.ALL
	hb._process(0.016)
	for p in pp.all().duplicate(): pp.remove(p.id)
	hb._process(0.016)
	assert_eq(hb.multimesh.visible_instance_count, 0, "sin nadie: ninguna")

func test_dos_en_el_mismo_cuadro_un_solo_rescatador() -> void:
	for primed in [false, true]:
		var pp := People.new()
		var a := _adult(pp, Vector3(0, 0, 0))
		var b := _adult(pp, Vector3(2, 0, 0))
		var c := _adult(pp, Vector3(4, 0, 0))
		var victim := _adult(pp, Vector3(10, 0, 0))
		var sim := _sim(pp, Sites.new())
		sim.fall(victim)
		sim.frame = 50   # las cachés del cuadro andando
		if primed:   # alguien ya miró los rescates en este cuadro
			sim._rescues_for(c)
			sim.fallen_people()
		sim._decide(a)
		sim._decide(b)
		var n := pp.all().filter(func(q): return q.plan.any(func(st): return st.get("k") == "rescatar")).size()
		assert_eq(n, 1, "un solo rescatador para un caído (caché cargada: %s)" % primed)
