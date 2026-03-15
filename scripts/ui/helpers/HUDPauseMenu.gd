class_name HUDPauseMenu
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  HUDPauseMenu.gd — Menú de pausa (ESC) y Event Log
##  Extraído de HUD3D.gd para mantener archivos < 800 líneas
## ═══════════════════════════════════════════════════════════

var h: Variant # Referencia a HUD3D (CanvasLayer)

# ── Menú Pausa ────────────────────────────────────────
var pause_menu: Control = null
var pause_visible: bool = false
var saved_time_scale: float = 1.0

# ── Event Log ──────────────────────────────────────────
var log_panel: PanelContainer = null
var log_vbox: VBoxContainer = null
var log_scroll: ScrollContainer = null
var log_visible: bool = false
var log_entry_count: int = 0


func _init(hud) -> void:
	h = hud


## ═══════════════════════════════════════════════════════════
##  EVENT LOG
## ═══════════════════════════════════════════════════════════

func build_log_panel() -> void:
	"""Construir panel lateral de historial de eventos."""
	log_panel = PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.visible = false
	log_panel.anchor_right = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -360
	log_panel.offset_top = 60
	log_panel.offset_right = -10
	log_panel.offset_bottom = -10
	
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.05, 0.08, 0.92)
	panel_style.set_corner_radius_all(8)
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color(0.3, 0.25, 0.15, 0.6)
	panel_style.content_margin_left = 8
	panel_style.content_margin_right = 8
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8
	log_panel.add_theme_stylebox_override("panel", panel_style)
	
	var main_vbox := VBoxContainer.new()
	log_panel.add_child(main_vbox)
	
	# Header
	var header_hbox := HBoxContainer.new()
	main_vbox.add_child(header_hbox)
	var title := Label.new()
	title.text = "📜 Registro de Eventos"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.85, 0.80, 0.55))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title)
	
	var hint := Label.new()
	hint.text = "[L] cerrar  |  [F5] guardar  [F9] cargar"
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.5, 0.5, 0.45))
	header_hbox.add_child(hint)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	main_vbox.add_child(sep)
	
	# Scroll
	log_scroll = ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(log_scroll)
	
	log_vbox = VBoxContainer.new()
	log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.add_child(log_vbox)
	
	h.add_child(log_panel)


func toggle_log_panel() -> void:
	if not log_panel: return
	log_visible = not log_visible
	log_panel.visible = log_visible
	if log_visible:
		refresh_log_panel()


func refresh_log_panel() -> void:
	"""Rellenar el panel con los eventos recientes."""
	if not log_vbox: return
	
	# Limpiar
	for child in log_vbox.get_children():
		child.queue_free()
	
	var el = (h.get_node_or_null("/root/Services").event_log if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/EventLog"))
	if not el: return
	
	var events: Array = el.get_recent(50)
	for e in events:
		var lbl := Label.new()
		lbl.text = el.format_entry(e)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", el.category_color(e.get("category", "info")))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		log_vbox.add_child(lbl)
	
	log_entry_count = events.size()
	
	# Auto-scroll al fondo
	await h.get_tree().process_frame
	if log_scroll:
		log_scroll.scroll_vertical = int(log_scroll.get_v_scroll_bar().max_value)


func on_event_logged(_entry: Dictionary) -> void:
	"""Callback cuando EventLog registra un nuevo evento."""
	if log_visible:
		refresh_log_panel()


## ═══════════════════════════════════════════════════════════
##  MENÚ PAUSA
## ═══════════════════════════════════════════════════════════

func build_pause_menu() -> void:
	"""Construir menú de pausa estilo medieval."""
	pause_menu = Control.new()
	pause_menu.name = "PauseMenu"
	pause_menu.visible = false
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Fondo oscuro semitransparente
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(bg)
	
	# Panel central
	var center := PanelContainer.new()
	center.custom_minimum_size = Vector2(340, 0)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -170
	center.offset_right = 170
	center.offset_top = -220
	center.offset_bottom = 220
	
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.06, 0.08, 0.95)
	panel_style.set_corner_radius_all(12)
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(0.55, 0.45, 0.2, 0.7)
	panel_style.shadow_color = Color(0, 0, 0, 0.5)
	panel_style.shadow_size = 12
	panel_style.content_margin_left = 20
	panel_style.content_margin_right = 20
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	center.add_theme_stylebox_override("panel", panel_style)
	pause_menu.add_child(center)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)
	
	# Título
	var title := Label.new()
	title.text = "⚔️ PAUSA"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var sep1 := HSeparator.new()
	sep1.add_theme_color_override("separator", Color(0.4, 0.35, 0.2, 0.5))
	vbox.add_child(sep1)
	
	# Botones
	_make_btn(vbox, "▶  Continuar", Color(0.15, 0.25, 0.1), Color(0.4, 0.7, 0.3), func(): toggle_pause_menu())
	
	var sep2 := HSeparator.new()
	sep2.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep2)
	
	# Guardado rápido
	var gm = h._gm
	_make_btn(vbox, "💾  Guardado Rápido (F5)", Color(0.12, 0.15, 0.2), Color(0.3, 0.5, 0.8), func():
		var sm = h.get_node_or_null("/root/SaveManager")
		if sm:
			if gm: gm.game_notification.emit("💾 Guardando partida...", "info")
			sm.save_game(0)
			if gm: gm.game_notification.emit("✅ Partida guardada (Slot 0)", "success")
	)
	
	# Guardar en slots
	for i in range(1, 5):
		_make_btn(vbox, "📁  Guardar en Slot %d" % i, Color(0.1, 0.12, 0.15), Color(0.35, 0.45, 0.6), func():
			var slot_idx: int = i
			var sm_s = h.get_node_or_null("/root/SaveManager")
			if sm_s:
				if gm: gm.game_notification.emit("💾 Guardando en Slot %d..." % slot_idx, "info")
				sm_s.save_game(slot_idx)
				if gm: gm.game_notification.emit("✅ Partida guardada (Slot %d)" % slot_idx, "success")
		)
	
	var sep3 := HSeparator.new()
	sep3.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep3)
	
	# Cargar partida
	_make_btn(vbox, "📂  Cargar Partida (F9)", Color(0.15, 0.12, 0.08), Color(0.6, 0.5, 0.3), func():
		var sm = h.get_node_or_null("/root/SaveManager")
		if sm:
			sm.reload_and_load_game(0)
			toggle_pause_menu()
	)
	
	var sep4 := HSeparator.new()
	sep4.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep4)
	
	# Salir al menú
	_make_btn(vbox, "🚪  Salir al Menú Principal", Color(0.2, 0.08, 0.08), Color(0.8, 0.3, 0.3), func():
		toggle_pause_menu()
		Engine.time_scale = 1.0
		h.get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)
	
	h.add_child(pause_menu)


func _make_btn(parent: VBoxContainer, text: String, bg_col: Color, border_col: Color, callback: Callable) -> void:
	"""Crear botón estilizado para el menú de pausa."""
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size.y = 36
	
	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.bg_color.a = 0.9
	style.set_corner_radius_all(6)
	style.set_border_width_all(1)
	style.border_color = border_col
	style.border_color.a = 0.5
	style.content_margin_left = 12
	style.content_margin_right = 12
	btn.add_theme_stylebox_override("normal", style)
	
	var hover := style.duplicate()
	hover.bg_color = bg_col * 1.4
	hover.bg_color.a = 1.0
	hover.border_color = border_col
	hover.border_color.a = 1.0
	btn.add_theme_stylebox_override("hover", hover)
	
	var pressed_s := style.duplicate()
	pressed_s.bg_color = border_col * 0.5
	btn.add_theme_stylebox_override("pressed", pressed_s)
	
	btn.add_theme_color_override("font_color", Color(0.9, 0.88, 0.75))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.8))
	btn.pressed.connect(callback)
	parent.add_child(btn)


func toggle_pause_menu() -> void:
	"""Abrir/cerrar menú de pausa."""
	pause_visible = not pause_visible
	pause_menu.visible = pause_visible
	
	var gm = h._gm
	if pause_visible:
		# Pausar — guardar game_speed actual
		saved_time_scale = gm.game_speed if gm else 1.0
		Engine.time_scale = 0.0001
		if gm: gm.game_speed = 0.0
	else:
		# Despausar — restaurar game_speed y Engine.time_scale
		var restored_speed: float = maxf(saved_time_scale, 1.0)
		Engine.time_scale = restored_speed
		if gm: gm.game_speed = restored_speed
		h._highlight_speed_button(restored_speed)
