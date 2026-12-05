extends GutTest
## El cementerio y la fosa común (paso 11.5·4b; docs/ALDEANOS.md 5.19): el cementerio se traza del
## tamaño que quiera el jugador, ajustado a la grilla de tumbas; lo que pide y el trabajo salen de su
## muro; las tumbas quedan para siempre. La fosa común es para los que no son de la aldea.
## (Dibujado en el juego, en la sonda: sonda_cementerio.gd.)

func test_la_grilla_y_el_tamano() -> void:
	assert_eq(Cemetery.grid_for(10.0, 8.0), Vector2i(6, 2), "10 × 8 m: 6 columnas, 2 filas")
	assert_eq(Cemetery.grid_for(2.0, 1.0), Cemetery.COLS * 0 + Vector2i(Cemetery.COLS.x, Cemetery.ROWS.x), "uno chico: lo mínimo")
	assert_eq(Cemetery.grid_for(40.0, 40.0), Vector2i(Cemetery.COLS.y, Cemetery.ROWS.y), "uno enorme: lo máximo")
	var sz := Cemetery.size_of(6, 2)
	assert_eq(Cemetery.grid_for(sz.x, sz.y), Vector2i(6, 2), "el tamaño ajustado vuelve a la misma grilla")
	assert_eq(Cemetery.capacity(6, 2), 12)
	var big := Cemetery.spec(11, 5)
	var small := Cemetery.spec(3, 1)
	assert_gt(int(big.pide.piedra), int(small.pide.piedra), "más muro, más piedra")
	assert_gt(float(big.obra_trabajo), float(small.obra_trabajo))
	assert_eq(int(small.pide.madera), 2, "la tranquera")
	assert_string_contains(Cemetery.plan_text(6, 2), "12 tumbas")

func test_las_tumbas_quedan_adentro_del_muro() -> void:
	for grid in [Vector2i(3, 1), Vector2i(6, 2), Vector2i(11, 5)]:
		var sz := Cemetery.size_of(grid.x, grid.y)
		for i in Cemetery.capacity(grid.x, grid.y):
			var p := Cemetery.plot_local(grid.x, grid.y, i)
			assert_lt(absf(p.x) + Cemetery.PLOT_W * 0.5, sz.x * 0.5 - Cemetery.WALL_T + 0.001, "adentro por los costados")
			assert_lt(absf(p.z) + Cemetery.PLOT_D * 0.5, sz.y * 0.5 - Cemetery.WALL_T + 0.001, "adentro por el fondo y el frente")
			assert_lt(p.z + Cemetery.PLOT_D * 0.5, sz.y * 0.5 - Cemetery.PATH + 0.001, "el paso de la tranquera, libre")

func test_en_sites_con_su_tamano() -> void:
	var s := Sites.new()
	var id := s.place_cemetery(Vector3(10, 0, 10), 0.3, 6, 2)
	var c := s.get_site(id)
	var sp := Cemetery.spec(6, 2)
	assert_eq(Sites.pide_of(c), sp.pide, "lo que pide, el de su tamaño")
	assert_almost_eq(Sites.work_of(c), float(sp.obra_trabajo), 0.001)
	assert_almost_eq(Sites.radius_of(c), float(sp.radio), 0.001)
	assert_eq(s.missing(id, "piedra"), int(sp.pide.piedra), "los peones le llevan lo de su tamaño")
	assert_eq(Cemetery.free_plot(c), 0)
	c.tumbas[0] = 7
	assert_eq(Cemetery.free_plot(c), 1)
	var other := s.place("choza", Vector3(0, 0, 0))
	assert_eq(Sites.pide_of(s.get_site(other)), Sites.BUILDINGS.choza.pide, "los demás, lo de su tipo")

func test_se_guarda() -> void:
	var s := Sites.new()
	var id := s.place_cemetery(Vector3(10, 0, 10), 0.3, 4, 3)
	s.get_site(id).tumbas = {0: 5, 3: 9}
	s.get_site(id).llego = {"piedra": 5}
	var f := s.place("fosa", Vector3(40, 0, 0))
	s.get_site(f).estado = "lista"
	s.get_site(f).cuerpos = 7
	var q := Sites.new()
	q.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	var c := q.get_site(id)
	assert_eq([int(c.columnas), int(c.filas)], [4, 3])
	assert_eq(Sites.pide_of(c), Cemetery.spec(4, 3).pide, "lo que pide se rehace con su tamaño")
	assert_eq(c.tumbas, {0: 5, 3: 9})
	assert_eq(int(c.llego.piedra), 5)
	assert_eq(int(q.get_site(f).cuerpos), 7)
	var data := s.save_state()
	for sd in data.obras:
		if sd.tipo == "cementerio": sd["tumbas"] = {"0": 1, "999": 2}
		if sd.tipo == "fosa": sd["cuerpos"] = 500
	var r := Sites.new()
	r.load_state(JSON.parse_string(JSON.stringify(data)))
	assert_eq(r.get_site(id).tumbas, {0: 1}, "un lugar fuera de la grilla no entra")
	assert_eq(int(r.get_site(f).cuerpos), Sites.FOSA_CAP)
	var old := s.save_state()   # una partida de antes del trazado: sin columnas, filas ni tumbas
	for sd in old.obras:
		if sd.tipo == "cementerio":
			for k in ["columnas", "filas", "tumbas"]: sd.erase(k)
	var o := Sites.new()
	o.load_state(JSON.parse_string(JSON.stringify(old)))
	var oc := o.get_site(id)
	assert_true(int(oc.columnas) >= Cemetery.COLS.x and int(oc.filas) >= Cemetery.ROWS.x, "carga con lo mínimo")
	assert_eq(oc.tumbas, {}, "sin tumbas")
	assert_eq(Sites.pide_of(oc), Cemetery.spec(int(oc.columnas), int(oc.filas)).pide)

func test_lo_del_menu_es_uno_de_6_por_2() -> void:
	var sp := Cemetery.spec(6, 2)
	var info: Dictionary = Sites.BUILDINGS.cementerio
	assert_eq(info.pide, sp.pide, "lo que dice el menú es lo que pide uno de 6 × 2")
	assert_almost_eq(float(info.trabajo), float(sp.obra_trabajo), 0.001)
	assert_almost_eq(float(info.radio), float(sp.radio), 0.01)
	assert_almost_eq(float(info.ancho), float(sp.ancho), 0.001)
	assert_almost_eq(float(info.fondo), float(sp.fondo), 0.001)

func test_la_obra_por_partes() -> void:
	var sz := Cemetery.size_of(6, 2)
	var pieces := CemeteryView.wall_pieces(sz.x, sz.y)
	var perimeter := 2.0 * (sz.x + sz.y) - Cemetery.GATE_W - 2.0 * CemeteryView.PILLAR
	var total := 0.0
	for pc in pieces: total += float(pc[2])
	assert_almost_eq(total, perimeter, 0.05, "el muro cierra justo, menos la tranquera")
	assert_eq(CemeteryView.stage(0.1, false, pieces.size()), {"estacas": true, "tramos": 0, "tranquera": false}, "primero las estacas")
	var mid := CemeteryView.stage(0.6, false, pieces.size())
	assert_true(int(mid.tramos) > 0 and int(mid.tramos) < pieces.size(), "el muro a medio levantar")
	assert_eq(CemeteryView.stage(1.0, true, pieces.size()), {"estacas": false, "tramos": pieces.size(), "tranquera": true})
	assert_eq(CemeteryView.walled_sides(pieces, 0), [false, false, false, false], "sin muro: las estacas en los cuatro lados")
	var left_side := pieces.filter(func(pc): return int(pc[3]) == 0).size()
	assert_eq(CemeteryView.walled_sides(pieces, left_side), [true, false, false, false], "el izquierdo cerrado: sus estacas se van")
	assert_eq(CemeteryView.walled_sides(pieces, pieces.size()), [true, true, true, true])
	assert_eq(CemeteryView.grave_look(10.0, 11.0), "Fresca")
	assert_eq(CemeteryView.grave_look(10.0, 20.0), "Asentada")
	assert_eq(CemeteryView.grave_look(10.9, 13.99), "Fresca", "por días enteros: el tercero, todavía fresca")
	assert_eq(CemeteryView.grave_look(10.9, 14.0), "Asentada", "y a la mañana del cuarto, asentada (la vista se rehace al cambiar el día)")

func test_como_se_ve_cada_tumba() -> void:
	var v: CemeteryView = autofree(CemeteryView.new())
	v.deaths = Deaths.new()
	var p := Person.new()
	p.id = 41
	p.name = "Ilda"
	var rec := v.deaths.add(p, "vejez", 10.0, Vector3.ZERO, 0.0)
	var s := {"tumbas": {0: -1, 1: 41, 2: 999}}
	assert_eq(v._graves_state(s), [[0, "Fosa"], [1, "Fosa"], [2, "Asentada"]], "cavando (o el muerto sin enterrar todavía): la fosa; un muerto que no está (partida vieja): asentada")
	v.deaths.bury(41, 1, float(Clock.day))
	assert_eq(v._graves_state(s)[1], [1, "Fresca"], "recién enterrado")

func test_girado() -> void:
	var yaw := PI / 2.0
	var b := Basis(Vector3.UP, yaw)
	var t := BuildTool.trace_from(Vector3.ZERO, b * Vector3(11, 0, 9), yaw)
	assert_eq([int(t.columnas), int(t.filas)], [Cemetery.grid_for(11.0, 9.0).x, Cemetery.grid_for(11.0, 9.0).y], "girado, la misma grilla")
	var sz := Cemetery.size_of(int(t.columnas), int(t.filas))
	assert_almost_eq(Vector3(t.centro).distance_to(b * Vector3(sz.x * 0.5, 0, sz.y * 0.5)), 0.0, 0.001, "el centro, girado con él")
	var click := BuildTool.trace_from(Vector3(5, 0, 5), Vector3(5, 0, 5) + b * Vector3(0.3, 0, 0.2), yaw)
	assert_eq([int(click.columnas), int(click.filas), click.centro], [6, 2, Vector3(5, 0, 5)], "un clic girado: igual, 6 × 2 ahí")
	var s := Sites.new()
	var id := s.place_cemetery(Vector3(20, 0, -4), yaw, 5, 2)
	var c := s.get_site(id)
	for i in Cemetery.capacity(5, 2):
		var back: Vector3 = b.inverse() * (Cemetery.plot_world(c, i) - c.pos)
		assert_almost_eq(back.distance_to(Cemetery.plot_local(5, 2, i)), 0.0, 0.001, "la tumba %d, girada con el cementerio" % i)
	assert_almost_eq(Sites.cover_radius("cementerio", c), Sites.radius_of(c) + 0.6, 0.001, "tapa la pesca de su tamaño")
	assert_gt(Sites.cover_radius("cementerio", c), Sites.cover_radius("cementerio", s.get_site(s.place_cemetery(Vector3(60, 0, 0), 0.0, 3, 1))), "uno más grande tapa más")

func test_el_trazado() -> void:
	var t := BuildTool.trace_from(Vector3(0, 0, 0), Vector3(11, 0, 9), 0.0)
	assert_eq([int(t.columnas), int(t.filas)], [Cemetery.grid_for(11.0, 9.0).x, Cemetery.grid_for(11.0, 9.0).y])
	var sz := Cemetery.size_of(int(t.columnas), int(t.filas))
	assert_almost_eq(Vector3(t.centro).distance_to(Vector3(sz.x * 0.5, 0, sz.y * 0.5)), 0.0, 0.001, "la esquina donde se apretó")
	var click := BuildTool.trace_from(Vector3(5, 0, 5), Vector3(5.2, 0, 5.1), 0.0)
	assert_eq([int(click.columnas), int(click.filas), click.centro], [6, 2, Vector3(5, 0, 5)], "un clic: uno de 6 × 2 ahí")
	var left := BuildTool.trace_from(Vector3(0, 0, 0), Vector3(-11, 0, -9), 0.0)
	assert_lt(Vector3(left.centro).x, 0.0, "arrastrar para el otro lado también")

func test_lo_que_dice_el_panel() -> void:
	var s := Sites.new()
	var id := s.place_cemetery(Vector3.ZERO, 0.0, 3, 1)
	var c := s.get_site(id)
	assert_eq(SiteCard.burial_text(c), "0 de 3 tumbas ocupadas.")
	c.tumbas = {0: 1, 1: 2, 2: 3}
	assert_string_contains(SiteCard.burial_text(c), "Lleno")
	var f := s.get_site(s.place("fosa", Vector3(20, 0, 0)))
	f["cuerpos"] = 5
	assert_string_contains(SiteCard.burial_text(f), "5 de %d" % Sites.FOSA_CAP)
	f["cuerpos"] = Sites.FOSA_CAP
	assert_string_contains(SiteCard.burial_text(f), "tapada")
	assert_true(BuildTool.OPTIONS.any(func(o): return o[0] == "cementerio") and BuildTool.OPTIONS.any(func(o): return o[0] == "fosa"), "en el menú")
