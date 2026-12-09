extends GutTest
## La fase 9 de la auditoría de Gemini (8-dic, revision_gemini_fase_9.md): interfaz (barra superior, ventana de
## oficios, ficha de obra, puesto de mercado, almacén, corrales de bueyes e íconos del libro de cuentas).

func _flat_terrain() -> TerrainData:
	var t := TerrainData.new(80, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 5.0
	return t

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

# ── F9-01: TopBar sincroniza botones de velocidad en _refresh() ──────────────

func test_f9_01_top_bar_sincroniza_botones_de_velocidad() -> void:
	var prev := Clock.speed
	var bar := TopBar.new()
	add_child_autofree(bar)
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	bar.setup(st, pp, null, null)
	(bar._speed_btns[1.0] as Button).button_pressed = true
	Clock.set_speed(2.0)
	bar._refresh()
	var p2 := (bar._speed_btns[2.0] as Button).button_pressed
	var p1 := (bar._speed_btns[1.0] as Button).button_pressed
	Clock.set_speed(prev)
	assert_true(p2, "el botón de velocidad ×2 debe quedar pulsado")
	assert_false(p1, "el botón de velocidad ×1 debe desmarcarse al pasar a ×2")

# ── F9-02: ProfessionsWindow usa ScrollContainer y no se desborda ────────────

func test_f9_02_professions_window_tiene_scroll_y_entra_en_pantalla() -> void:
	var s := Sites.new()
	var pp := People.new()
	var win := ProfessionsWindow.new()
	add_child_autofree(win)
	win.setup(s, pp)
	win.toggle()
	var scrolls := win._panel.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrolls.size(), 1, "la lista de 31 oficios debe ir dentro de un ScrollContainer")
	var holder: Control = win._panel
	assert_lte(win._panel.get_combined_minimum_size().y, 720.0 - 90.0 - 96.0, "entra entre la barra de arriba y la de abajo en 1280×720 (fase 12 de Gemini: antes pedía menos de 700)")
	assert_eq(holder.anchor_bottom, 1.0, "anclada abajo")
	assert_lt(holder.offset_bottom, 0.0, "con su tope sobre la barra de abajo")

# ── F9-03: SiteCard.stall_text muestra solo el rubro del puesto y la ropa de panos

func test_f9_03_stall_text_por_rubro_y_ropa_de_panos() -> void:
	var s := Sites.new()
	var poly := [Vector3(0, 0, 0), Vector3(26, 0, 0), Vector3(26, 0, 12), Vector3(0, 0, 12)]
	var mid := s.place_market(poly)
	s.get_site(mid).estado = "lista"
	var rubros := Marketplace.assign_rubros(Marketplace.slots(poly).size(), {"lena": 20, "panos": 20})
	s.open_market(mid, rubros)
	var panos := {}
	var lena := {}
	for x in s.stalls_of_market(mid):
		if String(x.rubro) == "panos" and panos.is_empty(): panos = x
		elif String(x.rubro) == "lena" and lena.is_empty(): lena = x
	var tx_lena: String = SiteCard.stall_text(Market.have(lena), Market.caps(lena), 3, true)
	assert_false(tx_lena.contains("0 de 0"), "un puesto de leña no debe mostrar '0 de 0' de raciones ni agua")
	var world := Node3D.new()
	add_child_autofree(world)
	var st := Stocks.new()
	st.setup([])
	for e in Sites.yard_piles(panos):
		var pi := st.add_pile(e[0], e[1], e[2], int(panos.id), e[3], Market.CLOTHES_CAP)
		if String(e[0]) == "abrigo": st.deposit_at(pi, "abrigo", 4)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, _flat_terrain(), world)
	card.stocks = st
	card.select(int(panos.id))
	assert_false(card._zone_text.text.contains("0 de 0 raciones"), "un puesto de paños no vende comida")
	assert_string_contains(card._zone_text.text, "4 de %d abrigos" % Market.CLOTHES_CAP, "la ficha del puesto de paños debe mostrar su inventario de ropa")

# ── F9-04: SiteCard.store_pickup_note no se frena en el primer almacén lejano

func test_f9_04_store_pickup_note_elige_almacen_cercano_con_gente() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var st1 := _built(s, "almacen", Vector3(300, 0, 0))   # st1: lejos
	var st2 := _built(s, "almacen", Vector3(35, 0, 0))    # st2: en rango y con almacenero
	var yard := _built(s, "aserradero", Vector3(0, 0, 0))
	for id in [st1, st2, yard]:
		for e in Sites.yard_piles(s.get_site(id)):
			st.add_pile(e[0], e[1], e[2], id, e[3], Storage.cap_of(s.get_site(id)))
	var pp := People.new()
	var keeper := _adult(pp, Vector3(12, 0, 0))
	keeper.job = st2
	var world := Node3D.new()
	add_child_autofree(world)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, _flat_terrain(), world)
	card.stocks = st
	card.people = pp
	var note := card.store_pickup_note(s.get_site(yard))
	assert_string_contains(note, "los almaceneros", "con un segundo almacén cerca y con gente, no debe decir que queda lejos")

# ── F9-05: SiteCard y ProfessionsWindow no asignan más boyeros que bueyes ────

func test_f9_05_botones_mas_no_superan_bueyes_del_corral() -> void:
	var s := Sites.new()
	var pen := _built(s, "corral", Vector3(10, 0, 10))
	s.set_cupo(pen, 0)
	var oxen := Oxen.new()   # 0 bueyes en este corral
	var pp := People.new()
	_adult(pp)
	var world := Node3D.new()
	add_child_autofree(world)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, _flat_terrain(), world)
	card.oxen = oxen
	card.people = pp
	card.select(pen)
	assert_true(card._plus.disabled, "sin bueyes en el corral, el botón '+' de SiteCard debe estar deshabilitado")
	card._plus.pressed.emit()
	assert_eq(int(s.get_site(pen).get("cupo", 0)), 0, "pulsar '+' en corral vacío no debe subir el cupo")
	var win := ProfessionsWindow.new()
	add_child_autofree(win)
	win.set("oxen", oxen)
	win.setup(s, pp)
	win.toggle()
	var row_plus: Button = win._rows["corral"].plus
	assert_true(row_plus.disabled, "sin bueyes, el '+' de Boyeros en ProfessionsWindow debe estar deshabilitado")
	row_plus.pressed.emit()
	assert_eq(int(s.get_site(pen).get("cupo", 0)), 0, "ProfessionsWindow tampoco debe subir boyeros sin bueyes")

# ── F9-06: Toolbar.ITEM_ICON cubre los 37 bienes y todos sus PNG existen ─────

func test_f9_06_toolbar_item_icon_cubre_todos_los_bienes() -> void:
	for k in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		assert_true(Toolbar.ITEM_ICON.has(k), "falta '%s' en Toolbar.ITEM_ICON" % k)
		if Toolbar.ITEM_ICON.has(k):
			var path := Toolbar.ICONS % String(Toolbar.ITEM_ICON[k])
			assert_true(ResourceLoader.exists(path), "no existe el ícono %s para '%s'" % [path, k])

# ── F9-07: ProfessionsWindow no cuenta enfermos/caídos como peones libres ni demoliciones como construir

func test_f9_07_professions_window_peones_libres_y_demolicion() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 10))
	s.mark_demolish(hut)
	var pp := People.new()
	var sick := _adult(pp)
	sick.sick = "resfrio"
	var fallen := _adult(pp)
	fallen.fallen = 1.0
	var demo := _adult(pp)
	demo.plan = [Plan.build(hut, 10.0, Vector3(10, 0, 10), "desarma la choza")]
	demo.step = 0
	var sm := ProfessionsWindow.summary(pp.all(), s, float(Clock.day))
	assert_eq(int(sm.peones), 1, "enfermos y caídos no deben contarse como peones libres disponibles")
	var win := ProfessionsWindow.new()
	add_child_autofree(win)
	win.setup(s, pp)
	win.toggle()
	assert_string_contains(win._busy.text, "Construyen ahora: 0", "quien desarma una obra en demolición no debe contarse en 'Construyen ahora'")
	assert_string_contains(win._busy.text, "desarman: 1", "debe informar aparte quién está desarmando")
