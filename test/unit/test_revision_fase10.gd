extends GutTest
## La fase 10 de la auditoría de Gemini (8-dic, revision_gemini_fase_10.md): rendimiento a ×5 con aldeas grandes
## (100–300 personas), verificando equivalencia determinista e invariantes de trabajo acotado.

func _adult(pp: People, at: Vector3 = Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(28.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

# ── F10-01: Homes.plan paso 2 sin recalcular raíces cuadradas en O(N³) y simétrico

func test_f10_01_homes_plan_intercambios_sin_flat_en_bucle_y_simetrico() -> void:
	var s := Sites.new()
	var pp := People.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	var huts: Array = []
	var shops: Array = []
	for i in 30:
		var pos := Vector3(float(i % 6) * 45.0, 0.0, float(i / 6) * 45.0)
		huts.append(_built(s, "choza", pos))
		shops.append(_built(s, "lenador", pos + Vector3(3.0, 0.0, 0.0)))
	for i in 90:
		var p := _adult(pp, Vector3.ZERO)
		p.home = int(huts[i % huts.size()])
		p.job = int(shops[(i * 7 + 13) % shops.size()])
	Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3.ZERO], Callable(), INF)
	var hm := Homes.new()
	assert_true("last_flat_calls" in hm, "Homes debe exponer métrica de llamadas a distancia plana")
	var flats := int(hm.get("last_flat_calls")) if "last_flat_calls" in hm else 999999999
	# Con caché N×H + anclas, 90 personas y 30 casas requiere <= 90*31 (~2 800) distancias planas en vez de cientos de miles
	assert_lt(flats, 5000, "Homes.plan debe precalcular distancias persona-casa en O(N·H) sin repetirlas en cada iteración de intercambio")

# ── F10-02: world_changed con área local no borra caminos lejanos y encierro deduplica

func test_f10_02_world_changed_local_preserva_caminos_lejanos_y_deduplica_encierro() -> void:
	var pp := People.new()
	var near_p := _adult(pp, Vector3(10, 0, 0))
	var far_p := _adult(pp, Vector3(220, 0, 220))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	near_p.plan = [Plan.go_to(Vector3(30, 0, 0), "cerca")]
	near_p.step = 0
	far_p.plan = [Plan.go_to(Vector3(250, 0, 220), "lejos")]
	far_p.step = 0
	sim.think(near_p, 0.1)
	sim.think(far_p, 0.1)
	assert_true(sim._walks.has(near_p.id) and sim._walks.has(far_p.id))
	# Se termina una choza en (20, 0, 0): solo afecta cerca de ella
	sim.call("world_changed", [[Vector3(20, 0, 0), 6.0]])
	assert_false(sim._walks.has(near_p.id), "quien caminaba por encima de la obra nueva recalcula su camino")
	assert_true(sim._walks.has(far_p.id), "quien caminaba a 200 m conserva su camino sin saturar PathQueue")
	# Deduplicación de consultas en chequeo de encierro
	var crowd: Array = []
	for i in 40:
		crowd.append(_adult(pp, Vector3(1.0 + float(i % 3) * 0.4, 0.0, 1.0 + float(i / 3) * 0.1)))
	var path_calls := [0]
	var find_fn := func(a: Vector3, b: Vector3) -> PackedVector3Array:
		path_calls[0] += 1
		return PackedVector3Array([a, b])
	var wl := Walls.new()
	assert_true(wl.has_method("apart_from_camp"), "Walls debe ofrecer apart_from_camp deduplicado")
	var apart = wl.call("apart_from_camp", crowd, Vector3.ZERO, find_fn, []) if wl.has_method("apart_from_camp") else crowd
	assert_true(apart is Array and (apart as Array).is_empty(), "todos llegan al campamento")
	assert_lt(path_calls[0], 10, "40 personas agrupadas deben deduplicar consultas por celda en vez de pedir 40 find_path")

# ── F10-03: People.add_arrivals emite added sin vaciar caminatas activas ─────

func test_f10_03_add_arrivals_emite_added_sin_borrar_caminos() -> void:
	var pp := People.new()
	var w := _adult(pp, Vector3(0, 0, 0))
	var changed_n := [0]
	var added_n := [0]
	pp.changed.connect(func(): changed_n[0] += 1)
	pp.added.connect(func(_id: int): added_n[0] += 1)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	w.plan = [Plan.go_to(Vector3(25, 0, 0), "camina")]
	w.step = 0
	sim.think(w, 0.2)
	assert_true(sim._walks.has(w.id))
	pp.add_arrivals(2, 42, Vector3(10, 0, 10), 5.0, null, 1.0)
	assert_eq(changed_n[0], 0, "add_arrivals no debe emitir changed")
	assert_eq(added_n[0], 2, "add_arrivals emite added por cada llegado")
	assert_true(sim._walks.has(w.id), "conserva las caminatas activas")

# ── F10-04: Sites.get_site O(1), Jobs.relevant_sig y FellingView con break y huella

func test_f10_04_sites_index_jobs_sig_y_felling_huella() -> void:
	var s := Sites.new()
	var a := _built(s, "lenador", Vector3(10, 0, 0))
	var b := s.place("choza", Vector3(30, 0, 0))
	assert_true("_by_id" in s, "Sites debe mantener índice _by_id para get_site en O(1)")
	if "_by_id" in s:
		assert_eq(s.get_site(a).pos, Vector3(10, 0, 0))
		s.cancel(b)
		assert_true(s.get_site(b).is_empty(), "cancelar obra limpia el índice _by_id")
	var jb := Jobs.new()
	assert_true(jb.has_method("site_sig"), "Jobs debe exponer firma relevante site_sig para ignorar ticks operativos")
	if jb.has_method("site_sig"):
		var hut := _built(s, "choza", Vector3(40, 0, 0))
		var sig0: String = jb.call("site_sig", s.get_site(hut))
		s.store_fuel(hut, "leña", 3)
		var sig1: String = jb.call("site_sig", s.get_site(hut))
		assert_eq(sig0, sig1, "guardar o quemar leña en una casa no cambia los puestos de trabajo")
		var sig_w0: String = jb.call("site_sig", s.get_site(a))
		s.set_cupo(a, 1)
		var sig_w1: String = jb.call("site_sig", s.get_site(a))
		assert_ne(sig_w0, sig_w1, "cambiar el cupo de un edificio con puestos sí cambia site_sig")

# ── F10-05: PeopleSim cachea por cuadro agua, caídos, rescates y grilla de _taken_near

func test_f10_05_people_sim_cachea_contexto_de_decide_por_cuadro() -> void:
	var s := Sites.new()
	_built(s, "pozo", Vector3(12, 0, 0))
	var pp := People.new()
	for i in 12:
		_adult(pp, Vector3(float(i) * 3.0, 0.0, 0.0))
	var victim := _adult(pp, Vector3(15, 0, 5))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	sim.fall(victim)
	sim.frame = 77
	assert_true("_taken_frame" in sim and "_water_frame" in sim and "_fallen_frame" in sim, "PeopleSim debe tener cachés por cuadro para _decide")
	for p in pp.all():
		if p != victim: sim._decide(p)
	if "_water_frame" in sim:
		assert_eq(int(sim.get("_water_frame")), 77)
		assert_eq(int(sim.get("_fallen_frame")), 77)
		assert_eq(int(sim.get("_taken_frame")), 77)

# ── F10-06: WildlifeRun._near usa grilla espacial por cuadro ─────────────────

func test_f10_06_wildlife_run_near_usa_grilla_espacial() -> void:
	var pp := People.new()
	for i in 30:
		_adult(pp, Vector3(float(i % 5), 0.0, float(i / 5)))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "ciervo", "centro": Vector3(400, 0, 400), "radio": 10.0, "tope": 4, "inicial": 2}], 123, 5)
	var wr := WildlifeRun.new()
	wr.process_mode = Node.PROCESS_MODE_DISABLED   # solo el tick de la prueba: sin terreno, el del motor rompía al mover un animal (1 de cada ~10 corridas, 9-dic)
	add_child_autofree(wr)
	wr.wildlife = w
	wr.people_sim = sim
	wr.terrain = TerrainData.new(60, 10.0)   # plano: el tick de la prueba también mueve a un animal a veces (10-dic: 1 de ~10 en la suite)
	wr.tick(0.05)
	assert_true("_folks_grid" in wr, "WildlifeRun debe indexar folks en _folks_grid una vez por cuadro")
	var folks := wr._folks()
	assert_true(wr._near(Vector3(10, 0, 10), Vector3.INF, folks), "animal a 10 m detecta gente cerca")
	assert_false(wr._near(Vector3(400, 0, 400), Vector3.INF, folks), "animal a 400 m queda en LOD lejano en O(1)")

# ── F10-07: Roads.get_road O(1) y RoadRoutes cachea grafo por roads.version ──

func test_f10_07_roads_index_y_road_routes_grafo_cacheado() -> void:
	var r := Roads.new()
	var d1 := r.add(PackedVector3Array([Vector3(0, 0, 0), Vector3(40, 0, 0)]), [{}, {}])
	var id1 := int(d1.id)
	for tr in r.get_road(id1).tramos: tr.nivel = 1
	r.split(id1, 20.0)
	assert_true("_by_id" in r, "Roads debe mantener índice _by_id para get_road en O(1)")
	var route := RoadRoutes.best(r, Vector3(0, 0, 2), Vector3(40, 0, 2), 3.0)
	assert_false(route.is_empty(), "encuentra ruta rápida por los dos tramos partidos")
	var rr := RoadRoutes.new()
	assert_eq(int(rr.get("_graph_ver")) if "_graph_ver" in rr else -999, r.version, "RoadRoutes debe cachear la red por roads.version")

# ── F10-08: MourningView.mourning_houses lineal O(N + S) ─────────────────────

func test_f10_08_mourning_houses_indexado_y_exacto() -> void:
	var s := Sites.new()
	var h1 := _built(s, "choza", Vector3(10, 0, 0))
	var h2 := _built(s, "choza", Vector3(25, 0, 0))
	_built(s, "deposito", Vector3(40, 0, 0))
	var pp := People.new()
	var a := _adult(pp)
	a.home = h2
	a.grief = {"quien": "Ilda"}
	var b := _adult(pp)
	b.home = h1
	assert_eq(MourningView.mourning_houses(s.sites, pp.all()), [h2])
	var bell := _built(s, "campana", Vector3(0, 0, 0))
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	var pre_homes := [s.get_site(h1), s.get_site(h2)]
	assert_eq(sim.get_method_argument_count("_shelter_from_bell"), 3, "_shelter_from_bell debe aceptar lista prefiltrada de casas para no re-escanear sites por persona")
	if sim.get_method_argument_count("_shelter_from_bell") == 3:
		sim.call("_shelter_from_bell", a, bell, pre_homes)
		assert_false(a.plan.is_empty())

# ── F10-09: HealthBars._process no sube buffer a GPU cuando n == 0 ───────────

func test_f10_09_health_bars_no_sube_buffer_cuando_esta_vacio() -> void:
	var pp := People.new()
	for i in 20: _adult(pp)
	var hb := HealthBars.new()
	add_child_autofree(hb)
	hb.setup(pp, null)
	hb.mode = HealthBars.ALL
	hb._process(0.016)
	assert_eq(hb.shown, 20)
	hb.mode = HealthBars.COMBAT   # nadie en combate: n == 0
	hb._process(0.016)
	assert_eq(hb.shown, 0)
	assert_true("_uploads" in hb, "HealthBars debe registrar subidas de buffer para evitar subidas redundantes en vacío")
	var u0 := int(hb.get("_uploads")) if "_uploads" in hb else -1
	hb._process(0.016)
	hb._process(0.016)
	var u1 := int(hb.get("_uploads")) if "_uploads" in hb else -2
	assert_eq(u0, u1, "sin barras visibles no debe volver a reasignar multimesh.buffer en cada cuadro")
