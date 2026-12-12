extends GutTest
## Lo talado vuelve a ser pradera (12-dic, Clearings): solo se ve. La cosecha anota el día en que se taló cada árbol (y lo
## guarda); alrededor de lo talado el suelo pasa del piso del bosque a tierra pelada y, con los días, a pradera. Un árbol
## talado entre muchos parados no aclara nada; el retoño que vuelve a ser árbol devuelve el bosque.

func _forest(spots: Array) -> Harvest:
	var plan := {"oak_large": spots.map(func(p): return Transform3D(Basis(), p))}
	var h := Harvest.new()
	h.build(plan)
	return h

func _fell(h: Harvest, id: int, day: float) -> void:
	h.marked[id] = true
	assert_false(h.take(id, 1, int(day), false, day * 24.0).is_empty(), "talado")

func _clearings(h: Harvest) -> Clearings:
	var c := Clearings.new()
	add_child_autofree(c)
	c.setup(h, 128.0)
	return c

func test_la_cosecha_anota_y_guarda_el_dia_de_la_tala() -> void:
	var h := _forest([Vector3(10, 0, 10), Vector3(20, 0, 10)])
	_fell(h, 0, 12.5)
	assert_almost_eq(float(h.felled[0]), 12.5, 0.001, "el día con su hora")
	assert_false(h.felled.has(1), "el que sigue en pie, no")
	var q := _forest([Vector3(10, 0, 10), Vector3(20, 0, 10)])
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"c": h.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.c)   # por el texto, como una partida de verdad
	assert_almost_eq(float(q.felled[0]), 12.5, 0.01, "vuelve con su día")
	var data := h.save_state()
	data.erase("taladas")   # una partida de antes
	var old := _forest([Vector3(10, 0, 10), Vector3(20, 0, 10)])
	old.load_state(data)
	assert_eq(float(old.felled[0]), Harvest.FELLED_OLD, "lo de una partida de antes, del primer día: ya sanó")

func test_el_retono_que_crece_devuelve_el_bosque() -> void:
	var h := _forest([Vector3(10, 0, 10)])
	_fell(h, 0, 3.0)
	assert_true(h.plant(0, 3))
	h.grow(3 + Harvest.SPROUT_GROW_DAYS)
	assert_false(h.gone.has(0))
	assert_false(h.felled.has(0), "volvió a ser árbol: su suelo, de bosque")

func test_un_arbol_talado_entre_muchos_no_aclara() -> void:
	var spots: Array = []
	for i in 5:
		for j in 5: spots.append(Vector3(40 + i * 3.0, 0, 40 + j * 3.0))
	var h := _forest(spots)
	_fell(h, 12, 5.0)   # el del medio
	var c := _clearings(h)
	assert_eq(c.clearing_at(Vector2(46, 46)).x, 0.0, "un claro de un árbol no es una mancha clara")
	for id in spots.size(): if not h.gone.has(id): _fell(h, id, 5.0)
	var v := c.clearing_at(Vector2(46, 46))
	assert_almost_eq(v.x, 1.0, 0.001, "talado todo, aclara del todo")
	assert_almost_eq(v.y, 5.0, 0.001, "desde el día en que se taló")
	assert_eq(c.clearing_at(Vector2(100, 100)), Vector2.ZERO, "lejos, nada")

func test_la_imagen_se_repinta_al_talar() -> void:
	var spots: Array = []
	for i in 3: spots.append(Vector3(20 + i * 2.0, 0, 20))
	var h := _forest(spots)
	var c := _clearings(h)
	var px := Vector2i(int(22.0 / Clearings.M_PER_PX), int(20.0 / Clearings.M_PER_PX))
	assert_eq(c.img.get_pixelv(px).r, 0.0)
	for id in 3: _fell(h, id, 8.0)
	assert_gt(c.img.get_pixelv(px).r, 0.9, "talados, el punto se aclara (Harvest.changed)")
	assert_almost_eq(c.img.get_pixelv(px).g, 8.0, 0.01)

func test_de_tierra_pelada_a_pradera() -> void:
	assert_eq(Clearings.regrowth(0.0), 0.0, "recién talado, tierra pelada")
	assert_eq(Clearings.regrowth(Clearings.BARE_DAYS), 0.0)
	assert_eq(Clearings.regrowth(Clearings.MEADOW_DAYS + 1.0), 1.0, "a las tres estaciones, pradera")
	var prev := 0.0
	for d in range(0, 30):
		var g := Clearings.regrowth(float(d))
		assert_true(g >= prev, "no vuelve atrás (%d días)" % d)
		prev = g

func test_debajo_de_una_obra_no_vuelve_el_pasto_salvo_en_el_cementerio() -> void:
	var c := _clearings(_forest([Vector3(10, 0, 10)]))
	var s := Sites.new()
	c.sites = s
	var dep := s.place("deposito", Vector3(30, 0, 30))
	var cem := s.place("cementerio", Vector3(60, 0, 60))
	var circles := c.built_circles()
	assert_eq(circles.size(), 1, "el depósito sí, el cementerio no (adentro queda el pasto, como en el prado)")
	assert_eq(circles[0][0], Vector2(30, 30))
	assert_almost_eq(float(circles[0][1]), Sites.radius_of(s.get_site(dep)) + 0.8, 0.001, "la misma huella que se le saca al pasto del prado")
	assert_true(cem >= 0)
