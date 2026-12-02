class_name HUDPauseMenu
extends RefCounted

var h: Variant

var pause_menu: Control = null
var pause_visible: bool = false
var slot_buttons: Array[Button] = []
var saved_time_scale: float = 1.0

var log_panel: PanelContainer = null
var log_vbox: VBoxContainer = null
var log_scroll: ScrollContainer = null
var log_visible: bool = false
var log_entry_count: int = 0

func _init(hud) -> void:
	h = hud

func build_log_panel() -> void:
	"""Registro de lo que pasa (tecla L): panel de madera, una línea por hecho."""
	log_panel = PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.visible = false
	# Pegado a la derecha: con solo el ancla derecha, el -380 se medía desde el borde
	# IZQUIERDO y el panel ocupaba la pantalla entera, saliéndose por la izquierda.
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_top = 0.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -380
	log_panel.offset_top = 86
	log_panel.offset_right = -10
	log_panel.offset_bottom = -110
	log_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(0))
	
	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 4)
	log_panel.add_child(main_vbox)
	
	var header_hbox := HBoxContainer.new()
	main_vbox.add_child(header_hbox)
	var title := UIStyle.title("Registro", 17)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title)
	var hint := Label.new()
	hint.text = "L para cerrar"
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.62, 0.54, 0.40))
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_hbox.add_child(hint)
	main_vbox.add_child(UIStyle.rule(0.5))
	
	log_scroll = ScrollContainer.new()
	UIStyle.style_scroll(log_scroll)
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(log_scroll)
	
	log_vbox = VBoxContainer.new()
	log_vbox.add_theme_constant_override("separation", 3)
	log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.add_child(log_vbox)
	
	h.add_child(log_panel)

func toggle_log_panel() -> void:
	if not log_panel: return
	log_visible = not log_visible
	log_panel.visible = log_visible
	if log_visible:
		refresh_log_panel()

## Color de la cinta de cada hecho: el mismo código que los avisos.
static func log_ribbon(category: String) -> Color:
	match category:
		"success", "build": return Color(0.40, 0.62, 0.30)
		"danger", "death": return Color(0.70, 0.20, 0.14)
		"warning": return Color(0.84, 0.60, 0.20)
		"season": return Color(0.55, 0.62, 0.30)
		_: return Color(0.30, 0.46, 0.66)

## "Día 3, 09:00"
static func log_when(entry: Dictionary) -> String:
	return "Día %d, %02d:00" % [int(entry.get("day", 1)), int(entry.get("hour", 9))]

func refresh_log_panel() -> void:
	"""Rellenar el panel con los eventos recientes: fecha, cinta de color y el hecho."""
	if not log_vbox: return
	
	for child in log_vbox.get_children():
		child.queue_free()
	
	var el = (h.get_node_or_null("/root/Services").event_log if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/EventLog"))
	if not el: return
	
	var events: Array = el.get_recent(50)
	for e in events:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var rib := ColorRect.new()
		rib.color = log_ribbon(String(e.get("category", "info")))
		rib.custom_minimum_size = Vector2(3, 0)
		row.add_child(rib)
		var when := Label.new()
		when.text = log_when(e)
		when.custom_minimum_size.x = 74
		when.add_theme_font_size_override("font_size", 10)
		when.add_theme_color_override("font_color", Color(0.64, 0.56, 0.42))
		row.add_child(when)
		var lbl := Label.new()
		lbl.text = UIStyle.plain(String(e.get("message", "")))
		lbl.add_theme_font_size_override("font_size", 11)
		var danger: bool = String(e.get("category", "")) in ["danger", "death"]
		lbl.add_theme_color_override("font_color", Color(0.98, 0.70, 0.60) if danger else Color(0.92, 0.85, 0.68))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		log_vbox.add_child(row)
	
	log_entry_count = events.size()
	
	await h.get_tree().process_frame
	if log_scroll:
		log_scroll.scroll_vertical = int(log_scroll.get_v_scroll_bar().max_value)

func on_event_logged(_entry: Dictionary) -> void:
	"""Callback cuando EventLog registra un nuevo evento."""
	if log_visible:
		refresh_log_panel()

func build_pause_menu() -> void:
	"""Menú de pausa: panel de madera con esquineras de bronce (UIStyle)."""
	pause_menu = Control.new()
	pause_menu.name = "PauseMenu"
	pause_menu.visible = false
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.01, 0.62)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(bg)
	
	var center := PanelContainer.new()
	center.custom_minimum_size = Vector2(380, 0)
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -190
	center.offset_right = 190
	center.offset_top = -230
	center.offset_bottom = 230
	# Crece hacia los dos lados: con más filas sigue centrado y no se sale por abajo.
	center.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.add_theme_stylebox_override("panel", UIStyle.wood_panel(6))
	pause_menu.add_child(center)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	center.add_child(vbox)
	
	vbox.add_child(UIStyle.title("Pausa", 26))
	var sub := Label.new()
	sub.text = "El tiempo se detiene en Salmar"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.72, 0.62, 0.44))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(sub)
	vbox.add_child(UIStyle.rule())
	
	var cont := _make_btn(vbox, "Continuar", func(): toggle_pause_menu(), UIStyle.GOLD)
	cont.add_theme_font_size_override("font_size", 15)
	cont.custom_minimum_size.y = 40
	
	vbox.add_child(UIStyle.rule(0.4))
	vbox.add_child(_section("Guardar"))
	var gm = h._gm
	_make_btn(vbox, "Guardado rápido  ·  F5", func():
		var sm = h.get_node_or_null("/root/SaveManager")
		if sm:
			sm.save_game(sm.QUICKSAVE_SLOT)
			if gm: gm.game_notification.emit("💾 Guardado rápido.", "success")
			_refresh_slot_labels()
	)
	
	# Las cuatro ranuras en una grilla de 2×2; cada una dice qué tiene adentro (se
	# relee al abrir la pausa), para no pisar sin querer una partida que importa.
	var slots := GridContainer.new()
	slots.columns = 2
	slots.add_theme_constant_override("h_separation", 6)
	slots.add_theme_constant_override("v_separation", 6)
	vbox.add_child(slots)
	slot_buttons.clear()
	for i in range(1, 5):
		var b := _make_btn(slots, "Ranura %d" % i, func():
			var slot_idx: int = i
			var sm_s = h.get_node_or_null("/root/SaveManager")
			if sm_s:
				sm_s.save_game(slot_idx)
				if gm: gm.game_notification.emit("💾 Partida guardada en la ranura %d." % slot_idx, "success")
				_refresh_slot_labels()
		)
		b.add_theme_font_size_override("font_size", 12)
		slot_buttons.append(b)
	
	vbox.add_child(UIStyle.rule(0.4))
	vbox.add_child(_section("Cargar"))
	_make_btn(vbox, "Cargar el guardado rápido  ·  F9", func():
		var sm = h.get_node_or_null("/root/SaveManager")
		if sm:
			sm.reload_and_load_game(sm.QUICKSAVE_SLOT)
			toggle_pause_menu()
	)
	# Los slots que se guardan desde esta pausa también se cargan desde acá (antes solo
	# se podía cargar el guardado rápido). La lista se lee al abrirla: siempre al día.
	# Con muchas partidas la lista se desplaza: el menú no crece fuera de la pantalla.
	var load_scroll := ScrollContainer.new()
	UIStyle.style_scroll(load_scroll)
	load_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	load_scroll.visible = false
	var load_list := VBoxContainer.new()
	load_list.add_theme_constant_override("separation", 4)
	load_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_scroll.add_child(load_list)
	_make_btn(vbox, "Cargar otra partida…", func():
		load_scroll.visible = not load_scroll.visible
		if load_scroll.visible:
			var n := _fill_load_list(load_list)
			load_scroll.custom_minimum_size.y = minf(maxf(n, 1) * 34.0, 140.0)
	)
	vbox.add_child(load_scroll)
	
	vbox.add_child(UIStyle.rule(0.4))
	vbox.add_child(_section("Sonido"))
	_add_volume_sliders(vbox)
	vbox.add_child(UIStyle.rule())
	
	_make_btn(vbox, "Salir al menú principal", func():
		toggle_pause_menu()
		Engine.time_scale = 1.0
		h.get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	, Color(0.95, 0.62, 0.50))
	
	h.add_child(pause_menu)

## "🌸 Primavera" → "primavera" (el ícono sobra en una línea de texto).
func _season_word(s: String) -> String:
	var parts := s.strip_edges().split(" ")
	return parts[parts.size() - 1].to_lower() if parts.size() > 0 else s

## Encabezado chico de un grupo (Guardar, Cargar, Sonido).
func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	var f := UIStyle.title_font()
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.74, 0.60, 0.36))
	return l

## "Ranura 2 · día 14" o "Ranura 2 · vacía".
func _refresh_slot_labels() -> void:
	var sm = h.get_node_or_null("/root/SaveManager")
	if sm == null: return
	var by_slot := {}
	for info in sm.get_slots():
		by_slot[int(info.slot)] = info
	for k in slot_buttons.size():
		var n := k + 1
		var info: Dictionary = by_slot.get(n, {})
		if info.is_empty() or info.get("empty", false):
			slot_buttons[k].text = "Ranura %d  ·  vacía" % n
		else:
			slot_buttons[k].text = "Ranura %d  ·  día %d" % [n, int(info.day)]
		slot_buttons[k].tooltip_text = "Guardar en la ranura %d (pisa lo que haya)." % n

## Los mismos cuatro volúmenes que en Ajustes del menú principal, sin salir de la partida.
func _add_volume_sliders(parent: VBoxContainer) -> void:
	var cfg = h.get_node_or_null("/root/GraphicsConfig")
	if cfg == null: return
	for pair in [["General", "Master"], ["Música", "Musica"], ["Ambiente", "Ambiente"], ["Efectos", "Efectos"]]:
		var bus_name: String = pair[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lbl := Label.new()
		lbl.text = pair[0]
		lbl.custom_minimum_size.x = 86
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.80, 0.62))
		row.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = cfg.get_volume(bus_name)
		sl.custom_minimum_size = Vector2(170, 18)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UIStyle.style_slider(sl)
		sl.value_changed.connect(func(v: float): cfg.set_volume(bus_name, v))
		row.add_child(sl)
		parent.add_child(row)

func _make_btn(parent: Container, text: String, callback: Callable, font_color: Color = Color(0.93, 0.86, 0.68)) -> Button:
	"""Botón de placa de madera (UIStyle) para el menú de pausa."""
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size.y = 34
	UIStyle.style_button(btn, font_color)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

func toggle_pause_menu() -> void:
	"""Abrir/cerrar menú de pausa."""
	pause_visible = not pause_visible
	pause_menu.visible = pause_visible
	
	var gm = h._gm
	if pause_visible:
		_refresh_slot_labels()
		saved_time_scale = gm.game_speed if gm else 1.0
		Engine.time_scale = 0.0001
		if gm: gm.game_speed = 0.0
	else:
		var restored_speed: float = maxf(saved_time_scale, 1.0)
		Engine.time_scale = restored_speed
		if gm: gm.game_speed = restored_speed
		h._highlight_speed_button(restored_speed)

func _fill_load_list(list: VBoxContainer) -> int:
	for c in list.get_children():
		c.queue_free()
	var sm = h.get_node_or_null("/root/SaveManager")
	if sm == null: return 0
	var any := false
	var count := 0
	for info in sm.get_slots():
		if info.get("empty", false): continue
		any = true
		count += 1
		var slot: int = info.slot
		var name := "Guardado rápido" if slot == sm.QUICKSAVE_SLOT else ("Automático" if slot == 0 else "Ranura %d" % slot)
		var label := "%s  ·  día %d, %s  ·  %d habitantes" % [name, info.day, _season_word(String(info.season)), info.population]
		var b := _make_btn(list, label, func():
			var sm2 = h.get_node_or_null("/root/SaveManager")
			if sm2:
				sm2.reload_and_load_game(slot)
				toggle_pause_menu()
		)
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size.y = 30
	if not any:
		var lbl := Label.new()
		lbl.text = "No hay partidas guardadas."
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", Color(0.66, 0.58, 0.44))
		list.add_child(lbl)
	return count
