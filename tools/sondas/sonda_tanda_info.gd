extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La tanda de la interfaz de información (10-dic): la barra con "el invierno llega en N días" y la insignia de
## pocos peones, un aviso con lugar que al clic lleva la cámara, el historial, la lista de la gente (con un
## filtro y un clic que elige y lleva), los ◀ ▶ de la ficha de un edificio y la ayuda de teclas de la pausa.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh tanda_info   (fotos en $SALMAR_FOTOS o /tmp/salmar_sondas/reinicio/tanda_info/)
var OUT := (OS.get_environment("SALMAR_FOTOS") if OS.get_environment("SALMAR_FOTOS") != "" else _fotos() + "/salmar_sondas/reinicio") + "/tanda_info/"
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var huts: Array = []
var far := Vector3.ZERO
var sub := 0
var e_go: Dictionary = {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _cam() -> Vector3: return m.camera_rig.position
func _click(c: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c.gui_input.emit(ev)

## El resto de la fase 1, unos cuadros después (la insignia ya acomodada en la barra).
func _phase1_rest() -> bool:
	sub += 1
	if sub < 5: return false
	_shot("01b_insignia.png")
	m.top_bar._tick = 0.0
	_click(e_go.node)
	_check("el clic en el aviso lleva la cámara", Vector2(_cam().x, _cam().z).distance_to(Vector2(far.x, far.z)) < 1.0, str(_cam()))
	m.top_bar.on_people.call()   # el botón "Gente" de la barra
	m.people_window._filter_btns["enfermos"].emit_signal("pressed")
	_next()
	return false

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 18   # otoño: el invierno llega en 4 días
			clock.hour = 10.0
			m.atmosphere.apply_hour(10.0)
			# Dos chozas terminadas cerca del campamento (para los ◀ ▶)
			m.build_tool.tipo = "choza"
			for r in range(14, 90, 3):
				for k in 24:
					if huts.size() >= 2: break
					var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(r)
					if m.build_tool.check(q) != "": continue
					var id: int = m.build_tool.place_at(q)
					var s = m.sites.get_site(id)
					s.llego = m.sites.BUILDINGS["choza"].pide.duplicate()
					s.trabajo = float(m.sites.BUILDINGS["choza"].trabajo)
					s.estado = "lista"
					m.sites.changed.emit(id)
					huts.append(id)
			# Alguien enfermo, para el filtro
			var first = m.people.all()[0]
			first.sick = "resfrio"
			first.sick_until = 999.0   # que no se cure antes de la foto
			# Un aviso con lugar, lejos de la cámara
			far = t.spawn + Vector3(60, 0, -40)
			root.get_node("/root/Events").say("%s murió (prueba de la sonda)." % "Nadie", "danger", far)
			root.get_node("/root/Events").say("Un aviso sin lugar.", "info")
			m.camera_rig.focus(Vector3(t.spawn.x, t.ground_height(t.spawn.x, t.spawn.z), t.spawn.z), 30.0)
			_next()
		1:
			if _wait(1500): return false
			if sub > 0: return _phase1_rest()
			_check("la barra dice cuánto falta para el invierno", String(m.top_bar._winter.text) == "El invierno llega en 4 días", m.top_bar._winter.text)
			var idle := int(m.professions.summary(m.people.all(), m.sites, 18.0).peones)
			_check("la insignia de pocos peones según los libres", m.top_bar._peons.visible == (idle < 2), "%d libres · %s" % [idle, "se ve" if m.top_bar._peons.visible else "no se ve"])
			_check("el ánimo de la aldea tiene su porqué", String((m.top_bar._mood.get_parent().get_parent() as Control).tooltip_text).contains("ánimo"))
			var e: Dictionary = {}
			var plain: Dictionary = {}
			for x in m.notices.shown:
				if String(x.text).contains("prueba de la sonda"): e = x
				if String(x.text) == "Un aviso sin lugar.": plain = x
			_check("el aviso con lugar dice 'ver »'", not e.is_empty() and not plain.is_empty() and (e.go as Control).visible and not (plain.go as Control).visible)
			if e.is_empty(): quit(); return false
			_shot("01_barra_y_avisos.png")
			e_go = e
			# La insignia, a la fuerza: todos con puesto (en el mismo cuadro, y se devuelve)
			var jobs := {}
			for p in m.people.all():
				jobs[p.id] = p.job
				p.job = huts[0] if not huts.is_empty() else 0
			m.top_bar._refresh()
			_check("sin peones libres, la insignia", m.top_bar._peons.visible and String(m.top_bar._peons.tooltip_text).contains("ningún peón"), m.top_bar._peons.tooltip_text)
			var bar := m.top_bar.find_child("BarraDeArriba", false, false) as Control
			print("ANCHO mínimo de la barra con la insignia: %.0f px (pantalla %.0f)" % [bar.get_combined_minimum_size().x + 20.0, root.get_visible_rect().size.x])
			for c in [m.top_bar._peons, m.top_bar._people_btn, m.top_bar._history_btn, m.top_bar._winter]: c.visible = false
			print("ANCHO mínimo sin lo de la tanda: %.0f px" % (bar.get_combined_minimum_size().x + 20.0))
			for c in [m.top_bar._people_btn, m.top_bar._history_btn, m.top_bar._winter]: c.visible = true
			for p in m.people.all(): p.job = jobs.get(p.id, -1)
			m.top_bar._tick = 1000.0   # para la foto: la barra no se refresca unos cuadros (si no, la vuelve a esconder)
			m.top_bar._peons.visible = true
			sub = 1
		2:
			if _wait(800): return false
			_check("la lista filtra a los enfermos", m.people_window.shown.size() == 1, str(m.people_window.shown))
			_check("con la lista abierta, Esc es de ella y no abre la pausa", bool(m.pause_menu.busy.call()))
			_shot("02_lista_enfermos.png")
			m.people_window.set_filter("todos")
			_next()
		3:
			if _wait(800): return false
			_check("con 'todos', toda la gente", m.people_window.shown.size() == m.people.count(), "%d de %d" % [m.people_window.shown.size(), m.people.count()])
			_shot("03_lista_gente.png")
			var id: int = m.people_window.shown[0]
			m.people_window._search.grab_focus()   # escribiendo en el buscador, la cámara no se mueve con WASD
			_check("el buscador traba las teclas de la cámara", m.camera_rig.keys_locked)
			_click(m.people_window._list.get_child(0))
			_check("el clic en la fila suelta el buscador", not m.people_window._search.has_focus() and not m.camera_rig.keys_locked)
			var p = m.people.get_person(id)
			_check("un clic elige a la persona", m.villager_card.selected == id)
			_check("y lleva la cámara", Vector2(_cam().x, _cam().z).distance_to(Vector2(p.position.x, p.position.z)) < 1.0)
			_next()
		4:
			if _wait(1500): return false
			_check("la ficha dice por qué está así", String(m.villager_card._mood_why.text).begins_with("Le suma:"), m.villager_card._mood_why.text)
			_shot("04_ficha_animo.png")
			m.people_window.show_window(false)
			m.villager_card.close()
			m.notices.toggle_history()
			_next()
		5:
			if _wait(800): return false
			_check("el historial tiene los avisos", m.notices.history.size() >= 2 and m.notices._history_list.get_child_count() == m.notices.history.size(), "%d" % m.notices.history.size())
			_shot("05_historial.png")
			m.notices.show_history(false)
			if huts.size() >= 2:
				m.site_card.select(huts[0])
				_check("◀ ▶ con dos del mismo tipo", m.site_card._next_same.visible)
				m.site_card._next_same.emit_signal("pressed")
				_check("▶ pasa al siguiente", m.site_card.selected != huts[0] and m.site_card.selected >= 0, "%d" % m.site_card.selected)
				var s = m.sites.get_site(m.site_card.selected)
				_check("y lleva la cámara", Vector2(_cam().x, _cam().z).distance_to(Vector2(s.pos.x, s.pos.z)) < 1.0)
			_next()
		6:
			if _wait(1200): return false
			_shot("06_ficha_obra.png")
			m.site_card.close()
			m.pause_menu.show_menu()
			m.pause_menu._open_keys()
			_next()
		7:
			if _wait(800): return false
			var grid = m.pause_menu._keys.find_child("ListaTeclas", true, false)
			_check("la ayuda de teclas en la pausa", grid != null and grid.get_child_count() >= 40, "%d" % (grid.get_child_count() if grid else 0))
			_shot("07_teclas.png")
			m.pause_menu.close()
			print("TANDA_INFO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false
