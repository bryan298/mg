extends GutTest
## La empalizada y el portón (7-dic, pedido del usuario: "que los muros funcionen y se adapten bien como quiera el jugador
## o se unan a otro"; Walls). Lo puro: partir el trazo en obras, pegarse a lo que hay, cruzar sin partir lo viejo, no ir
## encima, el portón que corta un tramo, la caja de la malla y la línea que frena a los animales.

func _v(x: float, z: float) -> Vector3:
	return Vector3(x, 0.0, z)

func test_un_trazo_largo_se_parte_en_obras_iguales() -> void:
	var parts := Walls.split_line(_v(0, 0), _v(30, 0))
	assert_eq(parts.size(), 3, "30 m: tres obras de 10")
	assert_almost_eq(Walls.length_of(parts[0][0], parts[0][1]), 10.0, 0.001)
	assert_eq(parts[2][1], _v(30, 0), "termina donde se marcó")
	assert_eq(Walls.split_line(_v(0, 0), _v(12, 0)).size(), 1, "12 m: una sola")
	var sp := Walls.spec("empalizada", _v(0, 0), _v(10, 0))
	assert_eq(int(sp.modulos), 5)
	assert_eq(sp.pide, {"madera": 15}, "3 troncos por módulo de 2 m (Farthest Frontier: 3 por casilla)")
	assert_eq(Walls.spec("porton", _v(0, 0), _v(3, 0)).pide, {"madera": 12})
	assert_almost_eq(Walls.yaw_of(_v(0, 0), _v(0, 5)), -PI / 2.0, 0.0001)
	assert_almost_eq((Basis(Vector3.UP, Walls.yaw_of(_v(1, 1), _v(4, 5))) * Vector3.RIGHT).normalized().distance_to(Vector3(3, 0, 4).normalized()), 0.0, 0.0001, "el eje del modelo va a lo largo")

func test_se_pega_a_las_puntas_y_al_medio() -> void:
	var walls := [[7, _v(0, 0), _v(10, 0), "empalizada"]]
	var s := Walls.snap(_v(10.8, 0.9), walls)
	assert_eq(String(s.tipo), "punta", "cerca de la punta, a la punta")
	assert_eq(s.pos, _v(10, 0))
	s = Walls.snap(_v(5, 0.7), walls)
	assert_eq(String(s.tipo), "tramo", "al medio: una T")
	assert_eq(int(s.obra), 7)
	assert_almost_eq(Vector3(s.pos).distance_to(_v(5, 0)), 0.0, 0.0001)
	assert_eq(String(Walls.snap(_v(5, 3), walls).tipo), "", "lejos, a nada")
	assert_eq(String(Walls.snap(_v(1.5, 0.8), [[3, _v(0, 0), _v(3, 0), "porton"]]).tipo), "", "a un portón no se pega al medio")
	assert_eq(String(Walls.snap(_v(0.6, 0.6), [], [_v(0, 0)]).tipo), "punta", "cierra el círculo sobre el primer punto")

## Un trazo que cruza un muro se parte en el cruce (el nuevo); el viejo queda entero.
func test_cruzar_parte_solo_el_nuevo() -> void:
	var walls := [[1, _v(0, -5), _v(0, 5), "empalizada"]]
	var parts := Walls.trace([_v(-6, 0), _v(6, 0)], walls)
	assert_eq(parts.size(), 2, "dos obras, una de cada lado")
	assert_almost_eq(Vector3(parts[0][1]).distance_to(_v(0, 0)), 0.0, 0.0001, "el cruce es una punta: lleva poste")
	assert_eq(Walls.crossings(_v(-6, 0), _v(6, 0), walls)[0][0], 1)
	parts = Walls.trace([_v(-0.5, 0), _v(6, 0)], walls)
	assert_eq(parts.size(), 1, "un palito de medio metro del otro lado no se parte")
	parts = Walls.trace([_v(0, 0), _v(6, 0), _v(6, 6)], walls)
	assert_eq(parts.size(), 2, "una T que dobla: dos obras")

func test_no_va_encima_de_otro() -> void:
	var walls := [[1, _v(0, 0), _v(10, 0), "empalizada"]]
	var ok := func(_q): return ""
	var free := func(_q, _r): return ""
	assert_eq(Walls.check_segment(_v(2, 0.2), _v(8, 0.1), walls, ok, free), "va encima de otro muro")
	assert_eq(Walls.check_segment(_v(8, 0), _v(14, 0), walls, ok, free), "va encima de otro muro", "aunque sea en parte")
	assert_eq(Walls.check_segment(_v(5, -4), _v(5, 4), walls, ok, free), "", "cruzar sí")
	assert_eq(Walls.check_segment(_v(10, 0), _v(10, 6), walls, ok, free), "", "seguir en esquina sí")
	assert_eq(Walls.check_segment(_v(5, 0), _v(5, 6), walls, ok, free), "", "una T sí")
	assert_eq(Walls.check_segment(_v(0, 0), _v(0.6, 0), [], ok, free), "muy corto")
	var wet := func(q: Vector3): return "hay agua" if q.x > 3.0 else ""
	assert_eq(Walls.check_segment(_v(0, 5), _v(6, 5), [], wet, free), "hay agua")
	var camp := func(q: Vector3, _r): return "el campamento" if q.x < 1.0 else ""
	assert_eq(Walls.check_segment(_v(0, 5), _v(6, 5), [], ok, camp), "pasa por el campamento")
	assert_eq(Walls.check_segment(_v(1.5, -3), _v(1.5, 3), [[2, _v(0, 0), _v(3, 0), "porton"]], ok, free), "cruza un portón")

## El portón mide 3 m y corta el tramo en hasta tres; los pedazos son de nada o de por lo menos un metro.
func test_el_porton_corta_el_tramo() -> void:
	var cut := Walls.gate_cut(_v(0, 0), _v(10, 0), 0.5)
	assert_eq(cut.map(func(c): return c[0]), ["empalizada", "porton", "empalizada"])
	assert_almost_eq(Walls.length_of(cut[1][1], cut[1][2]), Walls.GATE_M, 0.001, "el portón, de 3 m")
	assert_almost_eq(Vector3(cut[1][1]).x, 3.5, 0.001, "centrado donde se pidió")
	assert_eq(cut[0][1], _v(0, 0))
	assert_eq(cut[2][2], _v(10, 0), "las puntas de siempre")
	cut = Walls.gate_cut(_v(0, 0), _v(10, 0), 0.12)   # quedaría 0,2 m a la izquierda: se corre a la punta
	assert_eq(cut.map(func(c): return c[0]), ["porton", "empalizada"])
	assert_eq(cut[0][1], _v(0, 0))
	assert_almost_eq(Walls.length_of(cut[0][1], cut[0][2]), Walls.GATE_M, 0.001, "sigue de 3 m, no se estira")
	cut = Walls.gate_cut(_v(0, 0), _v(10, 0), 0.92)
	assert_eq(cut.map(func(c): return c[0]), ["empalizada", "porton"])
	assert_eq(cut[1][2], _v(10, 0))
	for t in [0.0, 0.1, 0.17, 0.2, 0.3, 0.5, 0.8, 0.85, 0.9, 1.0]:   # ningún palito, siempre de 3 m
		for c in Walls.gate_cut(_v(0, 0), _v(7, 0), t):
			var l := Walls.length_of(c[1], c[2])
			if String(c[0]) == "porton": assert_almost_eq(l, Walls.GATE_M, 0.001)
			else: assert_gte(l, Walls.MIN_M - 0.001, "en t=%s" % t)
	assert_eq(Walls.gate_cut(_v(0, 0), _v(3.5, 0), 0.5).map(func(c): return c[0]), ["porton"], "en un tramo corto, el portón entero")
	assert_eq(Walls.gate_cut(_v(0, 0), _v(2, 0), 0.5), [], "no entra")

func test_la_caja_de_la_malla_y_los_postes() -> void:
	var ob := Walls.obstacle(Vector3(0, 2, 0), Vector3(8, 0.5, 0))
	assert_eq(String(ob[6]), "caja")
	assert_almost_eq(float(ob[3]), 4.0 + Walls.NAV_END, 0.001, "más allá de las puntas: la esquina cierra y la punta suelta no se recorta")
	assert_almost_eq(float(ob[4]), Walls.NAV_HALF, 0.001)
	assert_almost_eq(Vector3(ob[0]).y, 0.5, 0.001, "desde la punta más baja (en una ladera)")
	var posts := Walls.posts([[1, _v(0, 0), _v(5, 0)], [2, _v(5, 0), _v(5, 5)], [3, _v(5, 5), _v(0, 0)]])
	assert_eq(posts.size(), 3, "un poste por esquina, sin repetir")

## Los animales no pasan: el paso que cruza un muro o un portón se frena, también justo en la esquina.
func test_los_animales_no_cruzan() -> void:
	var lines := [[_v(0, 0), _v(10, 0)], [_v(10, 0), _v(10, 10)]]
	assert_true(Walls.blocks_step(_v(5, -0.2), _v(5, 0.2), lines))
	assert_false(Walls.blocks_step(_v(5, 1), _v(6, 2), lines))
	assert_true(Walls.blocks_step(_v(10.2, -0.2), _v(9.8, 0.2), lines), "por la esquina, no")
	assert_true(Walls.blocks_step(_v(-0.15, -0.1), _v(-0.1, 0.3), lines), "ni por el poste de la punta suelta")
	var path := Walls.clip_path(PackedVector3Array([_v(5, -6), _v(5, 6)]), lines)
	assert_eq(path.size(), 2)
	assert_almost_eq(path[1].z, -Walls.ANIMAL_BACK, 0.001, "llega hasta antes del muro")
	path = Walls.clip_path(PackedVector3Array([_v(5, -0.5), _v(5, 6)]), lines)
	assert_eq(path.size(), 1, "pegado al muro: se queda")
	path = Walls.clip_path(PackedVector3Array([_v(2, 2), _v(8, 2), _v(8, 8)]), lines)
	assert_eq(path.size(), 3, "adentro, nada que cortar")

## Las obras (Sites): el tramo guarda sus puntas y lo que pide por su largo; el que construye se para al costado,
## frente al punto más cerca; el portón sobre un tramo terminado deja los pedazos terminados y saca su caja; sobre uno
## a medio hacer devuelve lo que le llevaron; guardar y cargar deja lo mismo.
func test_las_obras_de_muro() -> void:
	var s := Sites.new()
	var id := s.place_wall("empalizada", _v(0, 0), _v(10, 0), s.next_trace())
	var w := s.get_site(id)
	assert_eq(Sites.pide_of(w), {"madera": 15})
	assert_almost_eq(Sites.work_of(w), 60.0, 0.001)
	var at := s.stand_point(id, _v(8, 6))
	assert_almost_eq(at.x, 8.0, 0.001, "frente al punto del muro más cerca, no a 6 m del medio")
	assert_almost_eq(at.z, Walls.THICK * 0.5 + Sites.REACH, 0.001, "del lado de donde viene")
	assert_lt(Sites.edge_dist(w, _v(5, 3)), 3.0, "una casa a 3 m del costado pisa el muro: mide del costado")
	assert_gt(Sites.edge_dist(w, _v(5, 3)), 2.0)
	assert_eq(Sites.fence_obstacles(w).size(), 1, "terminado, una caja a lo largo")
	# Portón sobre el tramo terminado: los pedazos quedan terminados, la caja vieja sale
	w.estado = "lista"
	var gone: Array = []
	s.wall_gone.connect(func(c): gone.append(c))
	var out := s.cut_for_gate(id, 0.5)
	assert_eq((out.ids as Array).size(), 3)
	assert_eq(out.back, {"madera": 3}, "los troncos del pedazo que ocupa el portón vuelven (15 − 6 − 6)")
	assert_eq(gone.size(), 1, "la caja del tramo cortado sale de la malla")
	assert_true(s.get_site(id).is_empty(), "el tramo viejo ya no está")
	var kinds: Array = (out.ids as Array).map(func(i): return [String(s.get_site(i).tipo), String(s.get_site(i).estado)])
	assert_eq(kinds, [["empalizada", "lista"], ["porton", "obra"], ["empalizada", "lista"]])
	assert_eq(Sites.fence_obstacles(s.get_site(out.ids[1])), [], "el portón no tapa la malla")
	assert_eq(s.barrier_lines().size(), 2, "los animales: los dos pedazos (el portón, al terminarse)")
	# Sobre uno a medio hacer: se devuelve lo que le llevaron
	var id2 := s.place_wall("empalizada", _v(0, 20), _v(8, 20), s.next_trace())
	s.get_site(id2).llego = {"madera": 7}
	var out2 := s.cut_for_gate(id2, 0.5)
	assert_eq(out2.back, {"madera": 7}, "vuelve a la pila")
	# Guardar y cargar
	var back := Sites.new()
	back.load_state(s.save_state())
	assert_eq(str(Sites.wall_list(back.sites)), str(Sites.wall_list(s.sites)))
	assert_eq(back.barrier_lines().size(), s.barrier_lines().size())
	assert_gt(back.next_trace(), 2, "el número de trazo sigue")
	assert_eq(int(back.get_site(out.ids[0]).modulos), int(s.get_site(out.ids[0]).modulos))

## La gente no atraviesa un muro terminado aunque su camino lo cruce (un camino viejo, el de la aldea, uno pedido con
## la malla sin rehacer): se planta antes y pide otro. Quien quedó parado sobre la línea sale para cualquier lado.
func test_la_gente_no_atraviesa_el_muro() -> void:
	var lines := [[_v(0, -10), _v(0, 10)]]
	assert_true(Walls.person_blocked(_v(-1.2, 0), _v(-0.2, 0.1), [[_v(-0.5, -10), _v(-0.5, 10)]]), "de afuera de la franja hacia el otro lado: no")
	assert_true(Walls.person_blocked(_v(-0.2, 0), _v(0.6, 0), lines), "de a centímetros tampoco")
	assert_false(Walls.person_blocked(_v(-2, 0), _v(-1, 3), lines))
	assert_true(Walls.path_crosses(PackedVector3Array([_v(-5, 2), _v(-3, 2), _v(4, 3)]), lines), "el camino de la aldea que cruza")
	assert_false(Walls.path_crosses(PackedVector3Array([_v(-5, 2), _v(-3, 12), _v(4, 12)]), lines), "el que rodea por la punta")
	# En la simulación, con un camino recto (como uno viejo) que cruza el muro
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = _v(-6, 0)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	sim.wall_lines = lines
	p.plan = [Plan.go_to(_v(6, 0), "va del otro lado")]
	p.step = 0
	var closest := -INF
	for f in 600:
		sim._run(p, 1.0 / 30.0)
		closest = maxf(closest, p.position.x)
	assert_lt(closest, 0.0, "nunca pasó del otro lado")
	assert_gt(closest, -1.0, "llegó hasta el muro")
	assert_gt(int(sim.stats.get("muro", 0)), 0)
	assert_gt(int(sim.stats.get("muro_deja", 0)), 0, "a la tercera deja ese destino (no queda trabado)")
	# Quien estaba parado sobre la línea cuando se terminó, sale (para el lado que le toque)
	var q := pp.add(Person.new())
	q.born = Person.born_for(30.0, Clock.day)
	q.position = _v(-0.2, 5)
	q.needs = p.needs.duplicate()
	sim.set_wall_lines([])
	sim.set_wall_lines(lines)   # el muro "se termina" con Q encima y P plantado al lado
	assert_true(sim._on_wall.has(q.id))
	q.plan = [Plan.go_to(_v(6, 5), "sale del muro")]
	q.step = 0
	var far := -INF
	for f in 300:
		sim._run(q, 1.0 / 30.0)
		far = maxf(far, q.position.x)
	assert_gt(far, 5.0, "salió del otro lado: estaba sobre la línea")
	assert_gt(q.position.x, 0.0, "y de vuelta, el muro ya lo frena")
	sim.set_wall_lines(lines + [[_v(20, 0), _v(30, 0)]])
	assert_false(sim._on_wall.has(p.id) and Walls.near(p.position, [[_v(20, 0), _v(30, 0)]], 0.8), "un muro nuevo lejos no suelta a nadie")

func test_el_aviso_del_encierro() -> void:
	assert_eq(Walls.enclosed_text(true, 8, [], []), "", "nadie encerrado: nada")
	assert_string_contains(Walls.enclosed_text(false, 8, [], []), "cerró el campamento sin portón: los 8 de adentro no pueden salir")
	assert_string_contains(Walls.enclosed_text(false, 6, ["Ana", "Ciriaco"], []), "Ana, Ciriaco quedaron afuera sin poder volver")
	assert_string_contains(Walls.enclosed_text(true, 6, ["Ana"], ["Ana"]), "Ana quedó adentro de la empalizada, sin salida")
	assert_string_contains(Walls.enclosed_text(true, 2, ["A", "B", "C", "D", "E"], ["A", "B", "C", "D", "E"]), "A, B y 3 más")
	assert_string_contains(Walls.enclosed_text(false, 1, [], []), "Poné un portón")

## Un muro que llega al medio de un portón lo tapa: no se traza (el revisor del 7-dic).
func test_no_se_tapa_un_porton() -> void:
	var gate := [[1, _v(0, 0), _v(3, 0), "porton"]]
	var ok := func(_q): return ""
	var free := func(_q, _r): return ""
	assert_eq(Walls.check_segment(_v(1.5, 0.2), _v(1.5, 6), gate, ok, free), "llega a un portón")
	assert_eq(Walls.check_segment(_v(3, 0), _v(3, 6), gate, ok, free), "", "en la punta del portón sí (sigue el muro)")
