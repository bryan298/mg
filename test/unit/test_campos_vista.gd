extends GutTest
## El dibujo de los campos (FieldsView; siembra, parte 3): qué se ve en cada celda según lo que la
## simulación dejó en el campo, cuándo se rehace el dibujo y qué va por instancia.

func _field(w: int = 3, h: int = 3) -> Dictionary:
	return Farming.new_field(1, Vector3(10, 0, 20), 0.4, w, h)

func _count(states: Array, what: String) -> int:
	return states.filter(func(s): return s == what).size()

func test_un_campo_recien_trazado_es_pasto() -> void:
	var f := _field()
	var st := FieldsView.cell_states(f)
	assert_eq(st.size(), 9)
	assert_eq(_count(st, "pasto"), 9)

func test_a_medio_arar_se_ven_las_franjas_hechas() -> void:
	var f := _field()
	f.work = 4.0 / 9.0
	var st := FieldsView.cell_states(f)
	assert_eq(st.slice(0, 4), ["arado", "arado", "arado", "arado"], "las primeras, en el orden del trabajo")
	assert_eq(_count(st, "pasto"), 5)

func test_sembrando_y_creciendo() -> void:
	var f := _field()
	f.stage = "arado"
	f.work = 3.0 / 9.0
	var st := FieldsView.cell_states(f)
	assert_eq(_count(st, "sembrado"), 3)
	assert_eq(_count(st, "arado"), 6)
	f.stage = "creciendo"
	f.crop = "nabo"
	f.work = 0.0
	assert_eq(_count(FieldsView.cell_states(f), "cultivo"), 9)

func test_lo_cosechado_deja_rastrojo_o_tierra_segun_el_cultivo() -> void:
	var f := _field()
	f.stage = "maduro"
	f.crop = "trigo"
	f.work = 5.0 / 9.0
	var st := FieldsView.cell_states(f)
	assert_eq(_count(st, "cosechado"), 5, "el trigo deja rastrojo (y parvas)")
	assert_eq(_count(st, "cultivo"), 4)
	f.crop = "nabo"
	assert_eq(_count(FieldsView.cell_states(f), "tierra"), 5, "los nabos dejan la tierra removida")

func test_el_año_cerrado_y_el_barbecho() -> void:
	var f := _field()
	Farming.finish_year(f, "trigo")
	assert_eq(_count(FieldsView.cell_states(f), "rastrojo"), 9, "espera la primavera con el rastrojo")
	f.rest = false
	assert_eq(_count(FieldsView.cell_states(f), "tierra"), 9, "ya no es pasto: son surcos viejos")
	var g := _field()
	g.plan = ["barbecho", "nabo", "habas"]
	assert_eq(_count(FieldsView.cell_states(g), "pasto"), 9, "el barbecho de un campo nuevo es el pasto de siempre")
	g.history = ["habas"]
	assert_eq(_count(FieldsView.cell_states(g), "barbecho"), 9)

func test_la_etapa_de_la_mata() -> void:
	var f := _field()
	f.crop = "trigo"
	f.stage = "creciendo"
	f.grown = 1.0   # 10 días: el 10 %
	var st := FieldsView.crop_stage(f)
	assert_eq(int(st.x), 0)
	assert_almost_eq(st.y, 0.1 / FieldsView.YOUNG_UNTIL, 0.001)
	f.grown = 6.0
	assert_eq(int(FieldsView.crop_stage(f).x), 1)
	f.stage = "maduro"
	assert_eq(FieldsView.crop_stage(f), Vector2(2, 1.0))

func test_lo_que_crece_dentro_de_la_etapa_no_rehace_el_dibujo() -> void:
	var f := _field()
	f.crop = "habas"
	f.stage = "creciendo"
	f.grown = 3.5
	var k1 := FieldsView.visual_key(f)
	f.grown = 4.5
	assert_eq(FieldsView.visual_key(f), k1, "va por instancia (grow)")
	f.grown = 7.9
	assert_eq(FieldsView.visual_key(f), k1)
	f.stage = "maduro"
	assert_ne(FieldsView.visual_key(f), k1, "madura: otra mata")
	var k2 := FieldsView.visual_key(f)
	f.work = 1.0 / 9.0
	assert_ne(FieldsView.visual_key(f), k2, "una franja cosechada se ve")
	assert_ne(FieldsView.visual_key(f, true), FieldsView.visual_key(f), "lo que mató el invierno, también")

func test_lo_que_va_por_instancia() -> void:
	var f := _field()
	f.crop = "trigo"
	f.stage = "maduro"
	f.ripe_at = 10.0
	f.health = 0.6
	var u := FieldsView.crop_uniforms(f, 10.0 + PeopleBalance.GRACE_DAYS)
	assert_almost_eq(float(u.lodge), 0.0, 0.001, "dentro de la gracia, parado")
	assert_almost_eq(float(u.health), 0.6, 0.001)
	u = FieldsView.crop_uniforms(f, 10.0 + PeopleBalance.GRACE_DAYS + 2.0)
	assert_almost_eq(float(u.lodge), 2.0 * PeopleBalance.LOSS_PER_DAY, 0.001, "tarde: se vence")
	u = FieldsView.crop_uniforms(f, 10.0, true)
	assert_eq(float(u.dead), 1.0)

func test_la_celda_de_un_punto_sigue_el_orden_del_trabajo() -> void:
	var f := _field(4, 3)
	var fl := Fields.new()
	for n in 12:
		f.work = float(n) / 12.0
		var p := fl.strip_spot(f)
		var c := FieldsView.cell_at(f, p)
		assert_eq(c.y * 4 + c.x, n, "la franja %d" % n)
	assert_eq(FieldsView.cell_at(f, Vector3(f.pos) + Vector3(100, 0, 0)), Vector2i(-1, -1))

func test_las_gavillas_se_pudren_a_la_vista_y_sin_moscas() -> void:
	assert_true(CampView.rots("gavilla"))
	assert_true(CampView.rots("nabo"))
	assert_false(CampView.rots("madera"))
	assert_true(CampView.ROT_COLOR.has("gavilla"))

# El pasto que se saca y vuelve (GrassView.instances_in / hide_list) lo mira sonda_campos.gd: sin pantalla, el MultiMesh no
# guarda las posiciones de las matas y no hay qué contar.

func test_las_mallas_de_los_cultivos_existen() -> void:
	for crop in PeopleBalance.CROPS:
		for st in 3:
			assert_not_null(FieldsView.mesh("%s_%d" % [crop, st]), "%s_%d" % [crop, st])
	for extra in ["rastrojo", "parva", "flor_0", "flor_1"]:
		assert_not_null(FieldsView.mesh(extra), extra)

func test_cosechar_una_franja_no_rehace_las_matas() -> void:
	var f := _field()
	f.crop = "trigo"
	f.stage = "maduro"
	var ck := FieldsView.crop_key(f)
	var gk := FieldsView.visual_key(f)
	f.work = 3.0 / 9.0
	assert_eq(FieldsView.crop_key(f), ck, "las matas quedan (el revisor: rehacerlas costaba 44 ms por franja)")
	assert_ne(FieldsView.visual_key(f), gk, "el suelo sí: el rastrojo de lo cosechado")
	# 9 celdas, 10 matas cada una, en orden inverso: count_ge[n] = las matas de la celda n en adelante
	var count_ge := PackedInt32Array()
	for n in 10: count_ge.append((9 - n) * 10)
	assert_eq(FieldsView.visible_crops(f, count_ge), 60, "quedan en pie las de las 6 celdas sin cosechar")
	f.stage = "creciendo"
	assert_eq(FieldsView.visible_crops(f, count_ge), -1, "creciendo, todas")
	assert_eq(FieldsView.crop_key(f, "habas").begins_with("muerto"), true)
	f.stage = "arado"
	assert_eq(FieldsView.crop_key(f), "", "sin matas")
