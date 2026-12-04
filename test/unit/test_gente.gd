extends GutTest
## La gente, paso 7.1 de docs/ALDEANOS.md: Person, People, Plan, Decider y PeopleSim (con
## caminos en línea recta, sin malla de navegación).

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _people(seed: int = 1234) -> People:
	var pp := People.new()
	pp.create_survivors(seed, t.spawn, t, 1.0)
	return pp

## Un PeopleSim de prueba: caminos en línea recta que llegan en el acto.
func _sim(pp: People) -> PeopleSim:
	var s := PeopleSim.new()
	s.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	s.sync_paths = true
	s.setup(pp, null, RID(), t.spawn)
	add_child_autofree(s)
	return s

# ── La persona ───────────────────────────────────────────────────────────────

func test_la_edad_va_a_cinco_anos_por_ano_de_juego() -> void:
	var p := Person.new()
	p.born = Person.born_for(9.0, 1.0)
	assert_almost_eq(p.age(1.0), 9.0, 0.001, "nace con su edad")
	assert_almost_eq(p.age(1.0 + 28.0), 14.0, 0.001, "un año de juego (28 días) = 5 años de vida")
	assert_eq(p.stage(1.0), "nino")
	assert_eq(p.stage(29.0), "nino", "a los 14, todavía chico (como Farthest Frontier: se trabaja desde los 16)")
	assert_eq(p.stage(1.0 + 28.0 * 1.5), "adulto", "a los 16 y medio, adulto")
	p.born = Person.born_for(54.9, 1.0)
	assert_eq(p.stage(1.0), "adulto")
	assert_eq(p.stage(2.0), "anciano", "a los 55, anciano")

func test_los_rasgos_se_dicen_segun_el_sexo() -> void:
	var p := Person.new()
	p.traits = ["madrugador", "gloton"]
	p.sex = "f"
	assert_eq(p.trait_text(), "madrugadora, glotona")
	p.sex = "m"
	assert_eq(p.trait_text(), "madrugador, glotón")

func test_la_persona_vuelve_igual() -> void:
	var p: Person = _people().all()[2]
	p.plan = [Plan.go_to(Vector3(10, 0, 20), "pasea"), Plan.wait(5.0, "mira")]
	p.step = 1
	p.step_t = 2.5
	p.memories = [{"que": "vio un lobo", "dia": 3}]
	var text := SaveGame.to_text(SaveGame.build({"p": p.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))
	var q := Person.new()
	q.load_state(SaveGame.parse(text).data.secciones.p)
	for k in ["id", "name", "sex", "born", "role", "family", "home", "step", "step_t"]:
		assert_eq(q.get(k), p.get(k), k)
	assert_eq(q.traits, p.traits)
	assert_almost_eq(q.position.distance_to(p.position), 0.0, 0.01)
	assert_eq(q.plan, p.plan)
	assert_eq(q.memories.size(), 1)
	assert_eq(q.rng.randi(), p.rng.randi(), "el mismo azar")

func test_una_persona_rota_no_rompe_nada() -> void:
	var q := Person.new()
	q.load_state({"id": 7, "rasgos": ["madrugador", "inventado", 3], "plan": [{"k": "volar"}, {"k": "esperar", "s": "x"}], "paso": 99, "pos": [1, 2]})
	assert_eq(q.traits, ["madrugador"], "solo los rasgos que existen")
	assert_eq(q.plan.size(), 1, "solo los pasos que se entienden")
	assert_lte(q.step, q.plan.size(), "el paso, dentro del plan")

# ── Los ocho del naufragio ───────────────────────────────────────────────────

func test_los_ocho_del_naufragio() -> void:
	var pp := _people()
	assert_eq(pp.count(), 8)
	var all := pp.all()
	assert_eq(all[0].name, "Ilda Corvo")
	assert_eq(all[0].stage(1.0), "anciano", "61 años")
	assert_eq(all[1].name, "Teodric Vane")
	assert_eq(all[2].name, "Nerea")
	assert_eq(all[2].stage(1.0), "nino", "9 años")
	var names := {}
	for p in all:
		names[p.name] = true
		assert_eq(p.traits.size(), 2, p.name + ": dos rasgos")
		assert_ne(p.traits[0], p.traits[1], p.name + ": distintos")
		assert_false(t.is_water(p.position.x, p.position.z), p.name + " no arranca en el agua")
		assert_lt(Vector2(p.position.x, p.position.z).distance_to(Vector2(t.spawn.x, t.spawn.z)), 25.0, p.name + " en el campamento")
	assert_eq(names.size(), 8, "nombres sin repetir")
	assert_eq(all.map(func(p): return p.id), [1, 2, 3, 4, 5, 6, 7, 8])

func test_misma_semilla_mismos_naufragos() -> void:
	var a := _people(77).all().map(func(p): return [p.name, p.traits, p.position])
	var b := _people(77).all().map(func(p): return [p.name, p.traits, p.position])
	assert_eq(a, b)
	var c := _people(78).all().map(func(p): return p.name)
	assert_ne(a.map(func(x): return x[0]), c, "otra semilla, otros cinco")

func test_el_registro_vuelve_igual_y_los_ids_no_se_reusan() -> void:
	var pp := _people()
	var text := SaveGame.to_text(SaveGame.build({"gente": pp.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))
	var qq := People.new()
	qq.load_state(SaveGame.parse(text).data.secciones.gente)
	assert_eq(qq.count(), 8)
	assert_eq(qq.all().map(func(p): return p.name), pp.all().map(func(p): return p.name))
	var nuevo := qq.add(Person.new())
	assert_eq(nuevo.id, 9, "el próximo id sigue después de los guardados")
	var broken := People.new()
	broken.load_state({"siguiente_id": 3, "personas": [{"id": 5, "nombre": "A"}, {"id": 5, "nombre": "B"}, {"id": -1}, "x"]})
	assert_eq(broken.count(), 1, "ids repetidos o rotos no entran")
	assert_eq(broken.next_id, 6)

# ── Las decisiones y el plan ─────────────────────────────────────────────────

func test_sin_nada_que_hacer_esperan_en_el_campamento() -> void:
	# Como en Manor Lords y Farthest Frontier: nadie pasea solo; lo demás lo manda el jugador
	var p: Person = _people().all()[3]
	p.needs = {}
	var day := Decider.choose(p, {"hour": 10.0, "camp": t.spawn})
	assert_eq(day.why[0][0], "campamento")
	var d := Plan.target(day.plan[0]).distance_to(Vector2(t.spawn.x, t.spawn.z))
	assert_lt(d, PeopleBalance.CAMP_NIGHT_RING * 1.3, "en el claro del campamento")
	assert_false(day.why.any(func(e): return e[0] == "pasear"), "no hay paseo")
	var night := Decider.choose(p, {"hour": 23.0, "camp": t.spawn})
	assert_eq(night.why[0][0], "campamento", "sin carpa, de noche también ahí")

func test_todos_hacen_algo_y_nadie_se_traba() -> void:
	var pp := _people()
	var s := _sim(pp)
	Clock.hour = 10.0
	for f in 1800: s.step(1.0 / 30.0)   # 60 s de juego: esperar en el campamento dura 20–45 s
	for p in pp.all():
		assert_false(p.plan.is_empty(), p.name + " tiene un plan")
	assert_gt(s.stats.decisions, 8, "decidieron más de una vez")
	assert_eq(s.stats.unreachable, 0)

func test_lejos_de_la_camara_mismo_resultado() -> void:
	# Con la cámara a 1 km, piensa cada 8 cuadros; con el tiempo juntado, termina igual. Es la
	# regla del tiempo para UNA persona: entre varias, cada uno decide mirando dónde están los
	# demás (el espacio propio), y quien piensa unos cuadros después los ve en otro lugar.
	Clock.hour = 10.0
	for k in [0, 2, 5]:
		var near := People.new()
		var far := People.new()
		near.add(_people(5).all()[k])
		far.add(_people(5).all()[k])
		var s1 := _sim(near)
		var s2 := _sim(far)
		var cam := Node3D.new()
		add_child_autofree(cam)
		cam.position = t.spawn + Vector3(1000, 0, 0)
		s2.camera = cam
		for f in 480:
			s1.step(1.0 / 60.0)
			s2.step(1.0 / 60.0)
		s1.flush()
		s2.flush()
		assert_almost_eq(near.all()[0].position.distance_to(far.all()[0].position), 0.0, 0.01, near.all()[0].name)

func test_interrumpir_limpia_y_un_camino_viejo_no_se_usa() -> void:
	var pp := _people()
	var s := _sim(pp)
	s.sync_paths = false   # con la fila: el camino llega en el cuadro siguiente
	Clock.hour = 10.0
	s.step(0.1)            # todos deciden y piden su camino
	var p: Person = pp.all()[0]
	var first_target := Plan.target(p.plan[0])
	s.interrupt(p)
	assert_true(p.plan.is_empty(), "sin plan: decide en el próximo cuadro")
	assert_false(s.is_walking(p.id))
	for f in 60: s.step(1.0 / 30.0)
	assert_false(p.plan.is_empty())
	# Si hubiera usado el camino viejo, iría a `first_target` con el plan nuevo
	var now_target := Plan.target(p.plan[0]) if p.plan[0].k == "ir" else first_target
	if now_target != first_target and s.is_walking(p.id):
		var h := s.heading(p.id)
		var want := (Vector3(now_target.x, 0, now_target.y) - Vector3(p.position.x, 0, p.position.z)).normalized()
		assert_gt(h.dot(want), 0.9, "camina hacia el destino de su plan nuevo")
	assert_eq(s.stats.interrupts, 1)

func test_de_lejos_caminan_en_todos_los_cuadros() -> void:
	# Lejos de la cámara piensan cada 8 cuadros, pero caminar avanza siempre (si no, a tirones)
	var pp := _people(11)
	var s := _sim(pp)
	var cam := Node3D.new()
	add_child_autofree(cam)
	cam.position = t.spawn + Vector3(1000, 0, 0)
	s.camera = cam
	Clock.hour = 10.0
	for f in 30: s.step(1.0 / 60.0)
	var stalls := 0
	var walking_frames := 0
	var last := {}
	for f in 240:
		for p in pp.all(): last[p.id] = [p.position, p.walking]
		s.step(1.0 / 60.0)
		for p in pp.all():
			if last[p.id][1] and p.walking:
				walking_frames += 1
				if p.position.distance_to(last[p.id][0]) < 0.001: stalls += 1
	assert_gt(walking_frames, 300)
	assert_eq(stalls, 0, "ningún cuadro quieto en medio de una caminata")
