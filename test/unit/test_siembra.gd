extends GutTest
## La siembra y la cosecha, la lógica pura (docs/SIEMBRA.md): el calendario de cada cultivo, cuánto
## crece, la helada y la sequía, la gracia de lo maduro, el cansancio, el rinde con su porqué, la
## cosecha de a franjas, el suelo con su techo y tres años de rotación.

func _field(w := 4, h := 4) -> Dictionary:
	return Farming.new_field(1, Vector3(40, 0, 40), 0.0, w, h)

func test_un_campo_nuevo() -> void:
	var f := _field(2, 30)
	assert_eq(int(f.w), PeopleBalance.FIELD_MIN, "ni más chico que el mínimo")
	assert_eq(int(f.h), PeopleBalance.FIELD_MAX, "ni más grande que el máximo (la trampa de Manor Lords)")
	assert_eq(f.plan, PeopleBalance.FIELD_ROTATION, "trae la rotación buena de entrada")
	assert_eq(Farming.planned(f), "nabo")
	assert_eq(String(f.stage), "vacio")

func test_el_calendario() -> void:
	assert_true(Farming.can_plow("nabo", 0), "el nabo se ara en primavera")
	assert_false(Farming.can_plow("nabo", 3), "en invierno la tierra está helada")
	assert_false(Farming.can_plow("nabo", 1), "en verano ya es tarde")
	assert_true(Farming.can_plow("trigo", 1) and Farming.can_plow("trigo", 2), "el trigo se ara en verano o en otoño")
	assert_true(Farming.can_sow("trigo", 2) and not Farming.can_sow("trigo", 0), "el trigo se siembra en otoño")
	var f := _field()
	var need := Farming.seed_need(f, "nabo")
	assert_eq(Farming.next_task(f, 0, need), "arar")
	assert_eq(Farming.next_task(f, 1, need), "", "en verano el nabo espera al año que viene")
	f.stage = "arado"
	assert_eq(Farming.next_task(f, 0, need), "sembrar")
	assert_eq(Farming.next_task(f, 0, need - 1.0), "", "sin semilla no se siembra")
	f.plan = ["barbecho", "nabo", "habas"]
	f.stage = "vacio"
	assert_eq(Farming.next_task(f, 0, need), "", "en barbecho descansa")

func test_arar_y_sembrar_de_a_franjas() -> void:
	var f := _field()   # 16 celdas
	assert_false(Farming.work_on(f, "arar", 8))
	assert_almost_eq(float(f.work), 0.5, 0.001)
	assert_true(Farming.work_on(f, "arar", 8), "con la otra mitad, arado")
	assert_eq(String(f.stage), "arado")
	assert_true(Farming.work_on(f, "sembrar", 16))
	assert_eq(String(f.stage), "creciendo")
	assert_eq(String(f.crop), "nabo")

func test_crece_y_el_clima() -> void:
	var f := _field()
	f.stage = "creciendo"
	f.crop = "nabo"
	Farming.grow(f, 5.0, 0, 0.0, 0.0, 0.0, 5.0)
	assert_eq(String(f.stage), "creciendo")
	Farming.grow(f, 1.0, 0, 0.0, 0.0, 0.0, 6.0)
	assert_eq(String(f.stage), "maduro", "el nabo madura a los 6 días")
	assert_almost_eq(float(f.ripe_at), 6.0, 0.001)
	# La helada: a las habas les pega, al nabo no
	var h := _field()
	h.stage = "creciendo"
	h.crop = "habas"
	Farming.grow(h, 0.5, 0, 1.0, 0.0, 0.0, 0.5)
	assert_lt(float(h.health), 0.97, "medio día de helada fuerte: las habas pierden")
	var hh := _field()
	hh.stage = "creciendo"
	hh.crop = "habas"
	for d in 3: Farming.grow(hh, 1.0, 0, 1.0, 0.0, 0.0, float(d))
	assert_almost_eq(float(hh.health), pow(1.0 - 0.8 * PeopleBalance.CLIMATE_HIT, 3), 0.01, "tres días de helada: cerca de lo que dice su tolerancia, no todo")
	var n := _field()
	n.stage = "creciendo"
	n.crop = "nabo"
	Farming.grow(n, 0.5, 0, 1.0, 0.0, 0.0, 0.5)
	assert_almost_eq(float(n.health), 1.0, 0.001, "el nabo aguanta la helada")
	# La sequía, con y sin agua de abajo
	var dry := _field()
	dry.stage = "creciendo"
	dry.crop = "nabo"
	var wet := dry.duplicate(true)
	Farming.grow(dry, 1.0, 1, 0.0, 1.0, 0.0, 1.0)
	Farming.grow(wet, 1.0, 1, 0.0, 1.0, 1.0, 1.0)
	assert_gt(float(wet.health), float(dry.health), "con agua de abajo la sequía pega menos")
	# El trigo duerme en invierno
	var w := _field()
	w.stage = "creciendo"
	w.crop = "trigo"
	Farming.grow(w, 3.0, 3, 0.0, 0.0, 0.0, 3.0)
	assert_almost_eq(float(w.grown), 0.0, 0.001, "en invierno no crece")

func test_las_estaciones() -> void:
	# Sembrado a medias al cerrarse la primavera: crece lo que se sembró
	var f := _field()
	f.stage = "arado"
	f.work = 0.5
	Farming.season_change(f, 1)
	assert_eq(String(f.stage), "creciendo")
	assert_almost_eq(float(f.health), 0.5, 0.001, "solo la mitad sembrada")
	# El invierno se lleva lo de primavera sin cosechar, y lo dice
	f.stage = "maduro"
	var out := Farming.season_change(f, 3)
	assert_eq(String(out.perdido), "nabo")
	assert_eq(String(f.stage), "vacio")
	assert_eq(int(f.slot), 1, "y la rotación pasa al año que viene")
	assert_eq(f.history, ["nabo"])
	# El trigo pasa el invierno
	var w := _field()
	w.plan = ["trigo", "habas", "barbecho"]
	w.stage = "creciendo"
	w.crop = "trigo"
	assert_eq(String(Farming.season_change(w, 3).perdido), "", "el trigo sigue")
	assert_eq(String(w.stage), "creciendo")
	# El barbecho termina al llegar la primavera
	var b := _field()
	b.plan = ["barbecho", "nabo", "habas"]
	assert_true(Farming.season_change(b, 0).barbecho)
	assert_eq(Farming.planned(b), "nabo")
	assert_false(b.rest, "y el nabo arranca en esta primavera")
	# Cosechado, descansa hasta la primavera que viene
	var r := _field()
	r.stage = "maduro"
	r.crop = "nabo"
	Farming.harvest_cells(r, 16, 1.0, 0.0)
	assert_true(r.rest)
	assert_eq(Farming.next_task(r, 0, 99.0), "", "las habas, el año que viene")
	Farming.season_change(r, 0)
	assert_eq(Farming.next_task(r, 0, 99.0), "arar")

func test_la_gracia_y_el_cansancio() -> void:
	var f := _field()
	f.stage = "maduro"
	f.ripe_at = 10.0
	assert_almost_eq(Farming.grace(f, 11.5), 1.0, 0.001, "dentro de la gracia, entero")
	assert_almost_eq(Farming.grace(f, 14.0), 0.5, 0.001, "dos días tarde: la mitad")
	assert_almost_eq(Farming.grace(f, 30.0), 0.0, 0.001, "nunca negativo")
	assert_almost_eq(Farming.tire(["nabo", "nabo"], "nabo"), 0.4, 0.001)
	assert_almost_eq(Farming.tire(["nabo", "habas"], "nabo"), 0.0, 0.001, "rotando no se cansa")
	assert_almost_eq(Farming.tire(["habas", "nabo"], "nabo"), 0.2, 0.001)
	assert_almost_eq(Farming.tire(["nabo", "nabo", "nabo", "nabo", "nabo"], "nabo"), PeopleBalance.TIRE_MAX, 0.001)

func test_el_rinde_con_su_porque() -> void:
	var f := _field()   # 16 celdas
	var r: float = float(PeopleBalance.CROPS.nabo.rinde)
	var y := Farming.expected_yield(f, 1.0, 0.0)
	assert_eq(int(y.base), int(round(16 * r)), "16 celdas de nabo")
	assert_eq(int(y.previsto), int(round(16 * r)))
	f.history = ["nabo"]
	f.stage = "creciendo"
	f.crop = "nabo"
	f.health = 0.5
	var z := Farming.expected_yield(f, 0.5, 0.0)
	assert_eq(int(z.previsto), int(round(16 * r * 0.5 * 0.8 * 0.5)))
	var whats: Array = z.razones.map(func(r): return r[0])
	assert_eq(whats, ["suelo", "cansancio", "clima"], "y dice por qué")

func test_la_cosecha_de_a_franjas() -> void:
	var f := _field()
	f.stage = "maduro"
	f.crop = "nabo"
	f.ripe_at = 0.0
	var total := int(Farming.expected_yield(f, 1.0, 0.0).previsto)
	var got := 0
	var seed := 0
	var last := {}
	for k in 4:
		last = Farming.harvest_cells(f, 4, 1.0, 0.0)
		got += int(last.n)
		seed += int(last.semilla)
	assert_eq(got, total, "las franjas suman el total justo")
	assert_true(last.terminado)
	assert_eq(String(last.da), "nabo")
	assert_almost_eq(float(seed), total * PeopleBalance.SEED_KEEP, 2.0, "aparta la semilla")
	assert_eq(String(f.stage), "vacio")
	assert_eq(Farming.planned(f), "habas", "el año que viene, habas")

func test_el_suelo() -> void:
	var s := FieldSoil.new()
	var c := Vector2i(3, 4)
	assert_almost_eq(s.value(c, 0.7), 0.7, 0.001, "arranca en su techo")
	s.add(c, -0.1, 0.7)
	assert_almost_eq(s.value(c, 0.7), 0.6, 0.001)
	s.add(c, 0.5, 0.7)
	assert_almost_eq(s.value(c, 0.7), 0.7, 0.001, "nunca pasa el techo")
	s.add(c, -5.0, 0.7)
	assert_almost_eq(s.value(c, 0.7), 0.0, 0.001, "ni baja de cero")
	s.add(c, 0.2, 0.7)
	var back := FieldSoil.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_almost_eq(back.value(c, 0.7), 0.2, 0.001, "se guarda")
	assert_eq(Farming.world_cells(_field(4, 5)).size(), 20, "una celda del mundo por celda del campo")

## Tres años de un campo, sin escena: el suelo baja con las cosechas y se repone en barbecho, y
## repetir el mismo cultivo rinde menos.
func test_tres_anos() -> void:
	var ceiling := 0.8
	var run := func(plan: Array, soil: FieldSoil) -> Array:
		var f := _field()
		f.plan = plan
		var cells := Farming.world_cells(f)
		var yields: Array = []
		var season := 0
		for day in range(1, 3 * 28 + 1):
			var s := GameClock.season_of(day)
			if s != season:
				season = s
				Farming.season_change(f, s)
			var mean := 0.0
			for c in cells: mean += soil.value(c, ceiling)
			mean /= cells.size()
			var task := Farming.next_task(f, s, 999.0)
			if task == "arar" or task == "sembrar": Farming.work_on(f, task, Farming.cell_count(f))
			elif task == "cosechar":
				var h := Farming.harvest_cells(f, Farming.cell_count(f), mean, float(day))
				yields.append(int(h.n))
				for c in cells: soil.add(c, float(h.suelo), ceiling)
			Farming.grow(f, 1.0, s, 0.0, 0.0, 0.0, float(day))
		return yields
	var same: Array = run.call(["nabo", "nabo", "nabo"], FieldSoil.new())
	assert_eq(same.size(), 3, "un nabo por año, no dos en la misma primavera")
	assert_gt(int(same[0]), int(same[2]), "repetir cansa y gasta el suelo")
	var rot: Array = run.call(["nabo", "habas", "barbecho"], FieldSoil.new())
	assert_eq(rot.size(), 2, "dos cosechas y un año de barbecho")
	assert_true(int(rot[1]) > 0)

## El aviso del día antes del invierno (decisión 6).
func test_el_aviso_antes_del_invierno() -> void:
	var a := _field()
	a.stage = "maduro"
	a.crop = "habas"
	var b := _field()
	b.stage = "creciendo"
	b.crop = "nabo"
	var w := _field()
	w.stage = "creciendo"
	w.crop = "trigo"
	var last_autumn := 3 * GameClock.DAYS_PER_SEASON
	assert_eq(Farming.winter_warning([a, b, w], last_autumn), "Mañana entra el invierno: habas y nabos sin cosechar se van a helar.", "el trigo pasa el invierno: no se nombra")
	assert_eq(Farming.winter_warning([a], last_autumn - 1), "", "solo el día antes")
	assert_eq(Farming.winter_warning([w], last_autumn), "", "si solo hay trigo, nada")
