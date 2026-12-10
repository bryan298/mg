extends GutTest
## La tanda de la interfaz de información (10-dic, pedido del usuario): el historial de avisos con su lugar,
## cuánto falta para el invierno, la insignia de pocos peones, el desglose del ánimo, los filtros de la lista
## de la gente, el siguiente edificio del mismo tipo y la ayuda de teclas (UIInfo, puro).

var _next_id := 900

func _person(name: String, years := 30.0) -> Person:
	var p := Person.new()
	p.id = _next_id
	_next_id += 1
	p.name = name
	p.born = Person.born_for(years, 10.0)
	p.home = 0
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

# ── 1 y 2. Los avisos con lugar y el historial ──────────────────────────────

func test_el_historial_guarda_los_ultimos_con_dia_hora_y_lugar() -> void:
	var h: Array = []
	UIInfo.log_push(h, "Uno", "info", Vector3.INF, 3, 8.5)
	UIInfo.log_push(h, "Dos", "warning", Vector3(10, 0, 20), 4, 14.25)
	assert_eq(h.size(), 2)
	assert_eq(String(h[0].text), "Dos", "el más nuevo primero")
	assert_eq(int(h[0].day), 4)
	assert_almost_eq(float(h[0].hour), 14.25, 0.001)
	assert_true(UIInfo.has_place(h[0].at), "el de la posición tiene lugar")
	assert_false(UIInfo.has_place(h[1].at), "el de dos parámetros, no")
	assert_eq(UIInfo.log_when(h[0]), "Día 4 de primavera · 14:15")
	UIInfo.log_push(h, "Dos", "warning", Vector3(30, 0, 5), 5, 9.0)
	assert_eq(h.size(), 2, "el mismo que el último no se repite")
	assert_eq(int(h[0].n), 2, "cuenta las veces")
	assert_eq(int(h[0].day), 5, "y se renueva el día")
	assert_eq((h[0].at as Vector3).x, 30.0, "y el lugar")
	UIInfo.log_push(h, "   ", "info", Vector3.INF, 5, 9.0)
	assert_eq(h.size(), 2, "uno vacío no se anota")
	for i in 100: UIInfo.log_push(h, "Aviso %d" % i, "info", Vector3.INF, 6, 10.0)
	assert_eq(h.size(), UIInfo.LOG_MAX, "a lo sumo los últimos 60")
	assert_eq(String(h[0].text), "Aviso 99", "el más nuevo arriba")
	assert_eq(String(h.back().text), "Aviso 40", "y se van los más viejos")

func test_los_avisos_en_pantalla_anotan_y_dicen_si_tienen_lugar() -> void:
	var nt := Notices.new()
	add_child_autofree(nt)
	var went: Array = []
	nt.go_to = func(at: Vector3): went.append(at)
	nt.add("Murió alguien (lobos).", "danger", Vector3(12, 0, 34))
	nt.add("Se terminó la choza.")
	assert_eq(nt.history.size(), 2, "los dos al historial")
	assert_true((nt.shown[1].go as Control).visible, "el de la muerte dice 'ver »'")
	assert_eq((nt.shown[1].node as Control).mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND, "y se ve que se puede clickear")
	assert_false((nt.shown[0].go as Control).visible, "el de la choza, no: no tiene lugar")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	(nt.shown[1].node as Control).gui_input.emit(click)
	assert_eq(went.size(), 1, "el clic lleva la cámara")
	assert_eq(went[0], Vector3(12, 0, 34), "al lugar del aviso")
	nt.show_history(true)
	assert_true(nt.history_open)
	assert_false(nt._box.visible, "con el historial abierto, los papelitos no se ven")
	nt.show_history(false)
	assert_true(nt._box.visible)

func test_say_con_dos_parametros_sigue_andando() -> void:
	var got: Array = []
	var on_two := func(text: String, kind: String): got.append([text, kind])
	var on_three := func(text: String, kind: String, at: Vector3): got.append([text, kind, at])
	Events.notify.connect(on_two)
	Events.notify_at.connect(on_three)
	Events.say("Prueba de la tanda", "info")
	Events.say("Prueba con lugar", "warning", Vector3(1, 2, 3))
	Events.notify.disconnect(on_two)
	Events.notify_at.disconnect(on_three)
	assert_eq(got.size(), 4, "cada aviso por las dos señales")
	assert_true(got.has(["Prueba de la tanda", "info"]), "el de siempre, con dos")
	assert_true(got.has(["Prueba con lugar", "warning", Vector3(1, 2, 3)]), "el nuevo, con su lugar")
	assert_true(got.has(["Prueba de la tanda", "info", Vector3.INF]), "sin lugar: INF")

# ── 3. Pocos peones ──────────────────────────────────────────────────────────

func test_la_insignia_de_pocos_peones() -> void:
	assert_ne(UIInfo.peon_badge(0, 10), "", "ninguno libre: la insignia")
	assert_ne(UIInfo.peon_badge(Jobs.KEEP_FREE - 1, 10), "", "menos de los que conviene dejar")
	assert_string_contains(UIInfo.peon_badge(1, 10), "un solo peón")
	assert_string_contains(UIInfo.peon_badge(0, 10), "Oficios (P)", "dice qué hacer")
	assert_eq(UIInfo.peon_badge(Jobs.KEEP_FREE, 10), "", "con los que hay que dejar, nada")
	assert_eq(UIInfo.peon_badge(5, 10), "")
	assert_eq(UIInfo.peon_badge(0, 0), "", "sin gente, nada")

# ── 4. El invierno ───────────────────────────────────────────────────────────

func test_cuanto_falta_para_el_invierno() -> void:
	var n := GameClock.DAYS_PER_SEASON
	assert_eq(UIInfo.winter_days(1), 3 * n, "el primer día de la primavera")
	assert_eq(UIInfo.winter_text(1), "El invierno llega en %d días" % (3 * n))
	assert_eq(UIInfo.winter_days(3 * n), 1, "el último del otoño")
	assert_eq(UIInfo.winter_text(3 * n), "El invierno llega mañana")
	assert_eq(GameClock.season_of(3 * n + 1), 3, "(el día siguiente es invierno)")
	assert_eq(UIInfo.winter_text(3 * n + 1), "El invierno termina en %d días" % n, "en invierno, lo que le queda")
	assert_eq(UIInfo.winter_text(4 * n), "El invierno termina mañana", "el último del invierno")
	assert_eq(UIInfo.winter_days(4 * n + 1), 3 * n, "el año siguiente, otra vez")
	assert_eq(UIInfo.winter_days(2 * n + 3), n - 2, "en el otoño")

# ── 5. El ánimo de cada uno ──────────────────────────────────────────────────

func test_el_desglose_del_animo() -> void:
	var p := _person("Ana")
	p.needs = {"saciedad": 40.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 20.0}
	p.meals.assign(["nabo", "queso", "pescado", "galleta"])
	var parts := Needs.mood_parts(p)
	var b := UIInfo.mood_breakdown(parts)
	assert_false(b.resta.is_empty(), "el hambre y el frío restan")
	assert_eq(String(b.resta[0][0]), "Hambre", "lo que más pesa primero")
	for e in b.resta: assert_lt(float(e[1]), 0.0, "lo que resta es negativo")
	for e in b.suma: assert_gt(float(e[1]), 0.0, "lo que suma es positivo")
	var shown := Needs.MOOD_BASE
	for e in b.suma + b.resta: shown += float(e[1])
	var all := Needs.MOOD_BASE
	for e in parts: all += float(e[2])
	assert_almost_eq(shown, all, float(parts.size()), "lo que muestra es su ánimo (salvo lo que mueve menos de 1)")
	var text := UIInfo.mood_lines(parts)
	assert_string_contains(text, "Le resta: hambre −")
	assert_string_contains(text, "frío −")
	var happy := _person("Beto")
	happy.meals.assign(["nabo", "queso", "pescado", "galleta"])
	var hb := UIInfo.mood_breakdown(Needs.mood_parts(happy))
	assert_true(hb.resta.is_empty(), "lleno, con casa y abrigado: nada resta")
	assert_string_contains(UIInfo.mood_lines(Needs.mood_parts(happy)), "Le resta: nada")

# ── 6. La lista de la gente ──────────────────────────────────────────────────

func test_los_filtros_de_la_lista() -> void:
	var day := 10.0
	var ana := _person("Ana Ruiz")
	var maria := _person("María Paz")
	maria.sick = "resfrio"
	var beto := _person("Beto Gil")
	beto.home = -1
	beto.job = 5
	var chico := _person("Chico Sol", 6.0)
	chico.job = -1
	var lena := _person("Lena Mar")
	lena.job = 7
	var all := [lena, beto, maria, chico, ana]
	var tipos := {5: "lenador", 7: "pescador"}
	var names := func(list: Array) -> Array: return list.map(func(p): return p.name)
	assert_eq(names.call(UIInfo.filter_people(all, "", "todos", "", tipos, day)), ["Ana Ruiz", "Beto Gil", "Chico Sol", "Lena Mar", "María Paz"], "todos, por nombre")
	assert_eq(names.call(UIInfo.filter_people(all, "maria", "todos", "", tipos, day)), ["María Paz"], "sin tildes ni mayúsculas")
	assert_eq(names.call(UIInfo.filter_people(all, "  GIL ", "todos", "", tipos, day)), ["Beto Gil"])
	assert_eq(names.call(UIInfo.filter_people(all, "", "enfermos", "", tipos, day)), ["María Paz"])
	assert_eq(names.call(UIInfo.filter_people(all, "", "sin_casa", "", tipos, day)), ["Beto Gil"])
	assert_eq(names.call(UIInfo.filter_people(all, "", "sin_puesto", "", tipos, day)), ["Ana Ruiz", "María Paz"], "sin puesto: no los chicos")
	assert_eq(names.call(UIInfo.filter_people(all, "", "oficio", "pescador", tipos, day)), ["Lena Mar"])
	assert_eq(names.call(UIInfo.filter_people(all, "a", "oficio", "lenador", tipos, day)), [], "el nombre y el filtro juntos")

# ── 7. El siguiente del mismo tipo ───────────────────────────────────────────

func test_el_siguiente_del_mismo_tipo() -> void:
	var list := [{"id": 4, "tipo": "choza"}, {"id": 2, "tipo": "lenador"}, {"id": 9, "tipo": "choza"}, {"id": 1, "tipo": "choza"}, {"id": 7, "tipo": "pozo"}]
	assert_eq(UIInfo.next_same(list, 1, 1), 4, "el siguiente por id")
	assert_eq(UIInfo.next_same(list, 4, 1), 9)
	assert_eq(UIInfo.next_same(list, 9, 1), 1, "da la vuelta")
	assert_eq(UIInfo.next_same(list, 1, -1), 9, "el anterior, también")
	assert_eq(UIInfo.next_same(list, 9, -1), 4)
	assert_eq(UIInfo.next_same(list, 2, 1), 2, "el único de su tipo: él mismo")
	assert_eq(UIInfo.next_same(list, 99, 1), -1, "uno que no está")
	assert_eq(UIInfo.same_count(list, 4), 3)
	assert_eq(UIInfo.same_count(list, 7), 1, "uno solo: sin ◀ ▶")

# ── 8. La ayuda de teclas ────────────────────────────────────────────────────

func test_la_ayuda_tiene_todas_las_teclas() -> void:
	var help := UIInfo.key_help(BuildTool.OPTIONS)
	var keys := help.map(func(e): return String(e[0]))
	var built := 0
	for o in BuildTool.OPTIONS:
		if int(o[2]) == KEY_NONE: continue
		built += 1
		assert_true(keys.has(OS.get_keycode_string(int(o[2]))), "la de construir %s" % o[0])
	assert_eq(help.size(), built + UIInfo.FIXED_KEYS.size(), "las de construir y las fijas")
	assert_true(help.has(["B", "Construir: depósito"]), "con su nombre sin la letra")
	for k in ["W A S D", "H", "C", "P", "Tab", "F2", "F3", "F5", "F8", "F9", "Esc"]:
		assert_true(keys.has(k), "la tecla " + k)
	assert_eq(PeopleWindow.KEY, KEY_F2, "la de la gente es la que dice la ayuda")
