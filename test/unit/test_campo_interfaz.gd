extends GutTest
## La interfaz de la siembra (siembra, parte 3: docs/referencias/fase11/siembra_6_interfaz.jpg): trazar
## un campo, su panel (rotación, calendario, rinde con su porqué, "Cosechar ya") y los avisos.

func _field() -> Dictionary:
	return Farming.new_field(1, Vector3(0, 0, 0), 0.0, 4, 4)

# ── Cosechar ya ─────────────────────────────────────────────────────────────

func test_cosechar_ya_rinde_lo_que_alcanzo_a_crecer() -> void:
	var f := _field()
	assert_string_contains(Farming.why_not_harvest_now(f), "nada sembrado")
	f.crop = "nabo"
	f.stage = "creciendo"
	f.grown = 1.0   # 1 de 6 días: muy verde
	assert_string_contains(Farming.why_not_harvest_now(f), "verde")
	assert_false(Farming.harvest_now(f, 3.0))
	f.grown = 3.0
	var full := int(Farming.expected_yield(f, 1.0, 3.0).previsto)
	assert_true(Farming.harvest_now(f, 3.0))
	assert_eq(String(f.stage), "maduro")
	var y := Farming.expected_yield(f, 1.0, 3.0)
	assert_eq(int(y.previsto), int(round(full * 0.5)), "la mitad del crecimiento, la mitad del rinde")
	assert_true(y.razones.any(func(r): return r[0] == "temprano"))
	assert_string_contains(Farming.why_not_harvest_now(f), "maduro")
	Farming.finish_year(f, "nabo")
	assert_false(f.has("early"), "el año siguiente arranca entero")

func test_lo_temprano_se_guarda() -> void:
	var fl := Fields.new()
	var id := fl.add(Vector3(1, 0, 2), 0.0, 4, 4)
	var f := fl.get_field(id)
	f.crop = "nabo"
	f.stage = "creciendo"
	f.grown = 4.0
	Farming.harvest_now(f, 2.0)
	var back := Fields.new()
	back.load_state(fl.save_state())
	assert_almost_eq(float(back.get_field(id).get("early", 1.0)), float(f.early), 0.001)

# ── El calendario y la rotación ─────────────────────────────────────────────

func test_el_calendario_de_cada_cultivo() -> void:
	var nabo := Farming.calendar("nabo")   # primavera: se ara en la misma (el invierno está helado)
	assert_eq(int(nabo.arar), 0)
	assert_eq(int(nabo.sembrar), 0)
	assert_eq(int(nabo.cosechar), 6)
	var trigo := Farming.calendar("trigo")   # otoño; el invierno no cuenta: se cosecha al año siguiente
	assert_eq(int(trigo.arar), 7, "se ara en verano")
	assert_eq(int(trigo.sembrar), 14)
	assert_lt(int(trigo.cosechar), int(trigo.sembrar), "cae al año siguiente")
	assert_eq(int(trigo.cosechar), 3, "7 días de otoño, el invierno duerme, 3 de primavera")
	assert_true(Farming.calendar("barbecho").is_empty())
	assert_eq(Farming.day_of_year(1), 0)
	assert_eq(Farming.day_of_year(29), 0, "el primer día del segundo año")

func test_el_año_en_marcha_no_se_cambia() -> void:
	var f := _field()
	assert_eq(Farming.why_not_change_plan(f, 0), "", "sin arar todavía, sí")
	f.work = 0.25
	assert_ne(Farming.why_not_change_plan(f, 0), "", "a medio arar, no")
	assert_eq(Farming.why_not_change_plan(f, 1), "", "los años que siguen, sí")
	var fl := Fields.new()
	var id := fl.add(Vector3.ZERO, 0.0, 4, 4)
	assert_eq(fl.set_plan(id, 1, "trigo"), "")
	assert_eq(String(fl.get_field(id).plan[1]), "trigo")
	assert_ne(fl.set_plan(id, 1, "papas"), "", "un cultivo que no existe")
	fl.set_priority(id, 5)
	assert_eq(int(fl.get_field(id).prioridad), 1, "alta es 1")

func test_la_ronda_de_cultivos_del_medallon() -> void:
	var c := "nabo"
	var seen := [c]
	for k in FieldCard.ORDER.size() - 1:
		c = FieldCard.next_crop(c)
		seen.append(c)
	assert_eq(FieldCard.next_crop(c), "nabo", "vuelve al principio")
	assert_eq(seen.size(), 5)
	assert_true("barbecho" in seen)

# ── El panel del campo ──────────────────────────────────────────────────────

func test_el_nombre_y_lo_que_pasa() -> void:
	var f := _field()
	assert_eq(FieldCard.title_of(f), "Campo de nabos")
	assert_string_contains(FieldCard.status_text(f, 0, {}), "A arar")
	assert_string_contains(FieldCard.status_text(f, 1, {}), "Espera primavera")
	f.stage = "arado"
	assert_string_contains(FieldCard.status_text(f, 0, {"nabo": 0.0}), "Falta semilla")
	assert_string_contains(FieldCard.status_text(f, 0, {"nabo": 99.0}), "a sembrar")
	f.stage = "creciendo"
	f.crop = "trigo"
	assert_string_contains(FieldCard.status_text(f, 3, {}), "Duerme bajo la nieve")
	f.plan = ["barbecho", "nabo", "habas"]
	f.stage = "vacio"
	f.crop = ""
	assert_eq(FieldCard.title_of(f), "Campo en barbecho")
	assert_string_contains(FieldCard.status_text(f, 0, {}), "barbecho")

func test_hacia_donde_va_la_fertilidad() -> void:
	var f := _field()
	assert_eq(FieldCard.soil_trend(f), -1, "los nabos la bajan")
	f.plan = ["habas", "nabo", "barbecho"]
	assert_eq(FieldCard.soil_trend(f), 1, "las habas la suben")
	f.plan = ["barbecho", "nabo", "habas"]
	assert_eq(FieldCard.soil_trend(f), 1, "el barbecho la repone")

func test_el_porque_del_rinde() -> void:
	var chips := FieldCard.reason_chips([["suelo", 0.5], ["clima", 1.0], ["cansancio", 0.8]])
	assert_eq(chips.size(), 2, "lo que no resta no se muestra")
	assert_eq(chips[0][0], "plowed")
	assert_eq(chips[0][1], "−50 %")
	assert_eq(chips[1][1], "−20 %")

func test_quienes_trabajan_el_campo() -> void:
	var a := Person.new()
	a.id = 1
	a.plan = [{"k": "ir"}, {"k": "campo", "campo": 7}]
	var b := Person.new()
	b.id = 2
	b.plan = [{"k": "campo", "campo": 3}]
	var who := FieldCard.workers_on([a, b], 7)
	assert_eq(who.size(), 1)
	assert_eq(who[0].id, 1)

func test_el_clic_elige_el_campo_de_abajo() -> void:
	var f := Farming.new_field(4, Vector3(100, 0, 100), 0.3, 5, 5)
	assert_eq(FieldCard.pick([f], Vector3(101, 0, 99)), 4)
	assert_eq(FieldCard.pick([f], Vector3(140, 0, 100)), -1)

# ── Trazar ──────────────────────────────────────────────────────────────────

func test_el_arrastre_da_un_rectangulo_de_celdas() -> void:
	var r := FieldTool.rect_from(Vector3(0, 0, 0), Vector3(28, 0, 20), 0.0)
	assert_eq(int(r.w), 7)
	assert_eq(int(r.h), 5)
	assert_almost_eq(Vector3(r.c).x, 14.0, 0.001, "la esquina queda donde se apretó")
	var back := FieldTool.rect_from(Vector3(0, 0, 0), Vector3(-28, 0, -20), 0.0)
	assert_almost_eq(Vector3(back.c).x, -14.0, 0.001, "hacia el otro lado también")
	var tiny := FieldTool.rect_from(Vector3.ZERO, Vector3(2, 0, 2), 0.0)
	assert_eq(int(tiny.w), PeopleBalance.FIELD_MIN, "nunca más chico que el mínimo")
	var big := FieldTool.rect_from(Vector3.ZERO, Vector3(200, 0, 200), 0.0)
	assert_eq(int(big.w), PeopleBalance.FIELD_MAX, "ni más grande que el máximo")

func test_la_fertilidad_en_colores() -> void:
	assert_true(FieldTool.fertility_color(0.9).g > FieldTool.fertility_color(0.9).r, "buena: verde")
	var fair := FieldTool.fertility_color(0.5)
	assert_true(fair.r > 0.8 and fair.g > 0.7, "regular: amarilla")
	assert_true(FieldTool.fertility_color(0.2).r > FieldTool.fertility_color(0.2).g * 2.0, "pobre: roja")

func test_lo_alcanza_una_granja() -> void:
	var farm := {"id": 1, "tipo": "granja", "pos": Vector3(0, 0, 0)}
	var area := float(Sites.BUILDINGS.granja.area)
	assert_true(FieldTool.farm_reaches([farm], Vector3(area - 1.0, 0, 0)))
	assert_false(FieldTool.farm_reaches([farm], Vector3(area + 5.0, 0, 0)))
	assert_false(FieldTool.farm_reaches([{"id": 2, "tipo": "choza", "pos": Vector3.ZERO}], Vector3(1, 0, 0)), "una choza no trabaja campos")
	assert_string_contains(FieldTool.hint_text(0, 0, ""), "primera esquina del frente")
	assert_string_contains(FieldTool.hint_text(2, 0, ""), "tercera esquina")
	assert_string_contains(FieldTool.hint_text(4, 35, ""), "Campo de 35 celdas (560 m²)")
	assert_string_contains(FieldTool.hint_text(4, 35, ""), "Enter o clic adentro")
	assert_string_contains(FieldTool.hint_text(4, 35, "hay agua"), "NO: hay agua")
	assert_string_contains(FieldTool.hint_text(-1, 35, ""), "soltá y después ajustá las esquinas", "arrastrando un rectángulo")

# ── Los cuatro puntos ───────────────────────────────────────────────────────

func test_lo_que_se_ve_mientras_se_marcan_las_esquinas() -> void:
	var a := Vector3(0, 0, 0)
	var b := Vector3(20, 0, 0)
	var m := Vector3(24, 0, 16)
	assert_eq(FieldTool.preview_of([], m), [], "sin esquinas, nada")
	assert_eq(FieldTool.preview_of([a], m), [a, m], "con una, el frente que se tira")
	assert_eq(FieldTool.preview_of([a, b], m), [a, b, m, a + (m - b)], "con dos, el paralelogramo hacia el mouse")
	assert_eq(FieldTool.preview_of([a, b, m], Vector3(-4, 0, 18)), [a, b, m, Vector3(-4, 0, 18)], "con tres, el mouse es la cuarta")

func test_las_esquinas_se_pegan_a_los_otros_campos() -> void:
	var other := [[Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(20, 0, 20), Vector3(0, 0, 20)]]
	assert_eq(FieldTool.snap(Vector3(21.5, 3, 1), other), Vector3(20, 3, 0), "a la esquina de al lado")
	assert_eq(FieldTool.snap(Vector3(21.5, 0, 10), other), Vector3(20, 0, 10), "al borde")
	assert_eq(FieldTool.snap(Vector3(30, 0, 10), other), Vector3(30, 0, 10), "lejos, donde está")

func test_un_campo_torcido_se_guarda_y_se_trabaja() -> void:
	var fs := Fields.new()
	var ok := func(_p: Vector3) -> String: return ""
	var quad := [Vector3(100, 0, 100), Vector3(128, 0, 96), Vector3(134, 0, 120), Vector3(98, 0, 124)]
	assert_eq(fs.check_quad(quad, ok, []), "", "un trapecio torcido se puede trazar")
	var id := fs.add_quad(quad)
	var f := fs.get_field(id)
	var n := Farming.cell_count(f)
	assert_true(n >= 40 and n <= 60, "las celdas siguen al área (%d)" % n)
	for k in n:
		f.work = float(k) / float(n)
		assert_eq(FieldsView.cell_at(f, fs.strip_spot(f)), k, "la franja %d cae en su celda" % k)
	assert_eq(fs.check_quad([Vector3(110, 0, 105), Vector3(140, 0, 105), Vector3(140, 0, 130), Vector3(110, 0, 130)], ok, []), "pisa otro campo")
	assert_eq(fs.check_quad([Vector3(128, 0, 96), Vector3(160, 0, 96), Vector3(160, 0, 120), Vector3(134, 0, 120)], ok, []), "", "pegado a su lado, sí")
	var back := Fields.new()
	back.load_state(JSON.parse_string(JSON.stringify(fs.save_state())))
	assert_eq(Farming.cell_count(back.get_field(id)), n, "se guarda con sus cuatro esquinas")
	assert_true(BuildTool.on_field([f], Vector3(115, 0, 110), 2.4), "no se construye encima")
	assert_false(BuildTool.on_field([f], Vector3(150, 0, 110), 2.4))

# ── Los avisos ──────────────────────────────────────────────────────────────

func test_la_semilla_que_no_alcanza() -> void:
	var f := _field()   # 16 celdas de nabos: 2,4 semillas
	var short := Farming.seed_shortage([f], {"nabo": 1.0}, 0)
	assert_eq(short.size(), 1)
	assert_eq(short[0][0], "nabo")
	assert_almost_eq(float(short[0][2]), Farming.seed_need(f, "nabo"), 0.001)
	assert_true(Farming.seed_shortage([f], {"nabo": 99.0}, 0).is_empty(), "alcanza")
	assert_true(Farming.seed_shortage([f], {"nabo": 0.0}, 1).is_empty(), "en verano no se siembran nabos")
	f.rest = true
	assert_true(Farming.seed_shortage([f], {"nabo": 0.0}, 0).is_empty(), "el que ya dio su cosecha no pide")

func test_los_avisos_de_la_siembra_con_su_icono() -> void:
	assert_string_contains(Notices.icon_for("Mañana entra el invierno: habas sin cosechar se van a helar.", "warning"), "frost_leaf")
	assert_string_contains(Notices.icon_for("El invierno heló habas que no se cosecharon.", "warning"), "frost_leaf")
	assert_string_contains(Notices.icon_for("Falta semilla de nabos para sembrar: hay 2 de 7.", "warning"), "seed_bag")
	assert_string_contains(Notices.icon_for("No llegan al campo (cerca de 1, 2): queda de lado un rato.", "warning"), "plowed")
	assert_string_contains(Notices.icon_for("No llegan a la era de la granja: está encerrada.", "warning"), "flail")
	assert_string_contains(Notices.icon_for("Marcadas 3 para cosechar.", "info"), "basket", "lo de cosechar de siempre no cambia")

# ── El trabajo del campo, a la vista ────────────────────────────────────────

func test_cada_tarea_con_su_gesto_y_su_herramienta() -> void:
	var at := Vector3(0, 0, 4)
	var arar := Plan.farm(1, "arar", 4, at, "ara", "nabo")
	var sembrar := Plan.farm(1, "sembrar", 4, at, "siembra", "nabo")
	var hoz := Plan.farm(1, "cosechar", 4, at, "cosecha", "trigo")
	var arrancar := Plan.farm(1, "cosechar", 4, at, "cosecha", "habas")
	assert_eq(PeopleView.anim_for(false, arar, 0.0), PeopleView.ANIM_DIG)
	assert_eq(PeopleView.anim_for(false, sembrar, 0.0), PeopleView.ANIM_SOW)
	assert_eq(PeopleView.anim_for(false, hoz, 0.0), PeopleView.ANIM_REAP)
	assert_eq(PeopleView.anim_for(false, arrancar, 0.0), PeopleView.ANIM_PULL)
	assert_eq(PeopleView.anim_for(true, arar, 0.0), PeopleView.ANIM_WALK, "caminando, camina")
	assert_eq(PeopleView.farm_tool(arar), "azada")
	assert_eq(PeopleView.farm_tool(hoz), "hoz")
	assert_eq(PeopleView.farm_tool(arrancar), "", "se arranca con las manos")
	assert_eq(PeopleView.farm_tool(Plan.thresh(1, at, "trilla")), "mayal")
	for a in [PeopleView.ANIM_DIG, PeopleView.ANIM_SOW, PeopleView.ANIM_REAP, PeopleView.ANIM_PULL]:
		assert_true(a in PeopleView.ANIMS, "%s se hornea" % a)

func test_el_cultivo_del_paso_sobrevive_al_guardar() -> void:
	var st := Plan.farm(3, "cosechar", 4, Vector3(1, 0, 2), "cosecha trigo", "trigo")
	var back: Array = Plan.sanitize(JSON.parse_string(JSON.stringify([st])))
	assert_eq(back.size(), 1)
	assert_eq(String(back[0].cultivo), "trigo")

func test_lo_que_se_lleva_al_hombro() -> void:
	assert_eq(PeopleView.shoulder_kind("gavilla", 1), "gavilla")
	assert_eq(PeopleView.shoulder_kind("lino", 3), "lino")
	assert_eq(PeopleView.shoulder_kind("grano", 2), "saco", "el grano va en su bolsa, aunque sea poco")
	assert_eq(PeopleView.shoulder_kind("semillas", 1), "semillas")

# ── Lo del revisor ──────────────────────────────────────────────────────────

func test_una_obra_no_va_encima_de_un_campo() -> void:
	var f := Farming.new_field(1, Vector3(100, 0, 100), 0.5, 6, 6)   # 24 × 24 m, girado
	assert_true(BuildTool.on_field([f], Vector3(100, 0, 100), 2.4), "en el medio")
	assert_true(BuildTool.on_field([f], Vector3(100, 0, 100) + Basis(Vector3.UP, 0.5) * Vector3(13.5, 0, 0), 2.4), "pegada al borde")
	assert_false(BuildTool.on_field([f], Vector3(100, 0, 100) + Basis(Vector3.UP, 0.5) * Vector3(17.0, 0, 0), 2.4), "afuera")

func test_quitar_un_campo_suelta_sus_franjas() -> void:
	var fl := Fields.new()
	var id := fl.add(Vector3.ZERO, 0.0, 4, 4)
	fl.reserve(id, "arar", 4, 7)
	fl.mark_unreachable(id, 99.0)
	fl.remove(id)
	assert_eq(fl.taken(id, "arar"), 0)
	assert_false(fl.blocked(id, 1.0))
