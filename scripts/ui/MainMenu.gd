extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  MainMenu.gd — Pantalla de inicio medieval premium
##  Menú principal: Nuevo Juego, Cargar Partida, Opciones, Salir
## ═══════════════════════════════════════════════════════════

const GAME_SCENE: String = "res://scenes/Main.tscn"

var _buttons: Array[Button] = []
var _load_slots_container: VBoxContainer = null
var _load_panel: PanelContainer = null
var _options_panel: PanelContainer = null


func _ready() -> void:
	_build_menu()


func _build_menu() -> void:
	# ── Fondo con gradiente medieval ──
	var bg := ColorRect.new()
	bg.anchors_preset = Control.PRESET_FULL_RECT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.03, 0.05, 1.0)
	add_child(bg)
	
	# Overlay con textura de ruido (simula pergamino oscuro)
	var overlay := ColorRect.new()
	overlay.anchors_preset = Control.PRESET_FULL_RECT
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.08, 0.06, 0.04, 0.4)
	add_child(overlay)
	
	# ── Contenedor central ──
	var center := CenterContainer.new()
	center.anchors_preset = Control.PRESET_FULL_RECT
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	
	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	main_vbox.custom_minimum_size = Vector2(400, 0)
	center.add_child(main_vbox)
	
	# ── Título ──
	var title_lbl := Label.new()
	title_lbl.text = "⚔️ Medieval Village"
	title_lbl.add_theme_font_size_override("font_size", 42)
	title_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(title_lbl)
	
	var subtitle_lbl := Label.new()
	subtitle_lbl.text = "Forja tu aldea. Sobrevive al invierno."
	subtitle_lbl.add_theme_font_size_override("font_size", 14)
	subtitle_lbl.add_theme_color_override("font_color", Color(0.6, 0.55, 0.4))
	subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_vbox.add_child(subtitle_lbl)
	
	# Separador
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 40
	main_vbox.add_child(spacer)
	
	# ── Botones del menú ──
	_add_menu_button(main_vbox, "🗡️  Nuevo Juego", _on_new_game)
	_add_menu_button(main_vbox, "📂  Cargar Partida", _on_load_game)
	_add_menu_button(main_vbox, "⚙️  Opciones", _on_options)
	_add_menu_button(main_vbox, "🚪  Salir", _on_quit)
	
	# ── Panel de carga (oculto) ──
	_build_load_panel(center)
	
	# ── Panel de opciones (oculto) ──
	_build_options_panel(center)
	
	# ── Versión ──
	var ver_lbl := Label.new()
	ver_lbl.text = "v0.1.0 — Pre-Alpha"
	ver_lbl.add_theme_font_size_override("font_size", 10)
	ver_lbl.add_theme_color_override("font_color", Color(0.4, 0.38, 0.3))
	ver_lbl.anchors_preset = Control.PRESET_BOTTOM_RIGHT
	ver_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver_lbl.offset_left = -120
	ver_lbl.offset_top = -25
	add_child(ver_lbl)


func _add_menu_button(parent: VBoxContainer, text: String, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(320, 50)
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.07, 0.85)
	style.set_corner_radius_all(8)
	style.set_border_width_all(2)
	style.border_color = Color(0.45, 0.38, 0.18, 0.6)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", style)
	
	var hover_style := style.duplicate()
	hover_style.bg_color = Color(0.18, 0.15, 0.08, 0.95)
	hover_style.border_color = Color(0.85, 0.70, 0.25, 0.9)
	hover_style.shadow_color = Color(0.6, 0.45, 0.1, 0.2)
	hover_style.shadow_size = 6
	btn.add_theme_stylebox_override("hover", hover_style)
	
	var pressed_style := style.duplicate()
	pressed_style.bg_color = Color(0.25, 0.20, 0.10, 1.0)
	pressed_style.border_color = Color(1.0, 0.85, 0.35, 1.0)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.85, 0.80, 0.55))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.55))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	btn.pressed.connect(callback)
	parent.add_child(btn)
	_buttons.append(btn)


func _build_load_panel(parent: Control) -> void:
	_load_panel = PanelContainer.new()
	_load_panel.visible = false
	_load_panel.custom_minimum_size = Vector2(500, 350)
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.08, 0.95)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.5, 0.4, 0.2, 0.7)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_load_panel.add_theme_stylebox_override("panel", style)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_load_panel.add_child(vbox)
	
	var title := Label.new()
	title.text = "📂 Cargar Partida"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	vbox.add_child(sep)
	
	_load_slots_container = VBoxContainer.new()
	_load_slots_container.add_theme_constant_override("separation", 6)
	vbox.add_child(_load_slots_container)
	
	var back_btn := Button.new()
	back_btn.text = "← Volver"
	back_btn.add_theme_font_size_override("font_size", 12)
	back_btn.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5))
	back_btn.pressed.connect(func(): _load_panel.visible = false)
	vbox.add_child(back_btn)
	
	parent.add_child(_load_panel)


func _build_options_panel(parent: Control) -> void:
	_options_panel = PanelContainer.new()
	_options_panel.visible = false
	_options_panel.custom_minimum_size = Vector2(400, 250)
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.08, 0.95)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.5, 0.4, 0.2, 0.7)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	_options_panel.add_theme_stylebox_override("panel", style)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_options_panel.add_child(vbox)
	
	var title := Label.new()
	title.text = "⚙️ Opciones"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Volumen master
	var vol_hbox := HBoxContainer.new()
	vol_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(vol_hbox)
	var vol_lbl := Label.new()
	vol_lbl.text = "🔊 Volumen"
	vol_lbl.add_theme_font_size_override("font_size", 13)
	vol_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.55))
	vol_lbl.custom_minimum_size.x = 100
	vol_hbox.add_child(vol_lbl)
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = 0.8
	vol_slider.custom_minimum_size.x = 200
	vol_hbox.add_child(vol_slider)
	
	# Fullscreen toggle
	var fs_hbox := HBoxContainer.new()
	fs_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(fs_hbox)
	var fs_lbl := Label.new()
	fs_lbl.text = "🖥️ Pantalla completa"
	fs_lbl.add_theme_font_size_override("font_size", 13)
	fs_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.55))
	fs_lbl.custom_minimum_size.x = 160
	fs_hbox.add_child(fs_lbl)
	var fs_check := CheckBox.new()
	fs_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs_check.toggled.connect(func(pressed: bool):
		if pressed:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	)
	fs_hbox.add_child(fs_check)
	
	var back_btn := Button.new()
	back_btn.text = "← Volver"
	back_btn.add_theme_font_size_override("font_size", 12)
	back_btn.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5))
	back_btn.pressed.connect(func(): _options_panel.visible = false)
	vbox.add_child(back_btn)
	
	parent.add_child(_options_panel)


# ═══ CALLBACKS ═══

func _on_new_game() -> void:
	_start_loading(GAME_SCENE)


func _on_load_game() -> void:
	# Mostrar panel de slots
	_load_panel.visible = true
	_options_panel.visible = false
	_refresh_load_slots()


func _on_options() -> void:
	_options_panel.visible = true
	_load_panel.visible = false


func _on_quit() -> void:
	get_tree().quit()


func _refresh_load_slots() -> void:
	# Limpiar
	for child in _load_slots_container.get_children():
		child.queue_free()
	
	var sm = get_node_or_null("/root/SaveManager")
	if not sm: return
	
	var slots: Array = sm.get_slots()
	for slot_info in slots:
		var is_empty: bool = slot_info.has("empty") and slot_info["empty"]
		var slot_idx: int = slot_info["slot"]
		var slot_label: String = "Auto" if slot_idx == 0 else str(slot_idx)
		
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		_load_slots_container.add_child(hbox)
		
		var slot_btn := Button.new()
		if is_empty:
			slot_btn.text = "  Slot %s — Vacío" % slot_label
			slot_btn.disabled = true
		else:
			var season_str: String = slot_info.get("season", "")
			var hour_str: String = "%02d:00" % slot_info.get("hour", 0)
			slot_btn.text = " [%s] Día %d  %s %s | 👤×%d | %s" % [
				slot_label,
				slot_info["day"],
				season_str,
				hour_str,
				slot_info["population"],
				slot_info["date"].substr(0, 10), # Solo la fecha, sin hora
			]
		
		slot_btn.custom_minimum_size = Vector2(380, 36)
		slot_btn.add_theme_font_size_override("font_size", 11)
		
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.12, 0.11, 0.08, 0.85) if not is_empty else Color(0.08, 0.08, 0.07, 0.5)
		slot_style.set_corner_radius_all(6)
		slot_style.set_border_width_all(1)
		slot_style.border_color = Color(0.4, 0.35, 0.2, 0.5)
		slot_btn.add_theme_stylebox_override("normal", slot_style)
		
		if not is_empty:
			slot_btn.add_theme_color_override("font_color", Color(0.85, 0.80, 0.55))
			slot_btn.pressed.connect(_on_slot_selected.bind(slot_idx))
			
			var hover_s := slot_style.duplicate()
			hover_s.bg_color = Color(0.18, 0.16, 0.10, 0.95)
			hover_s.border_color = Color(0.7, 0.6, 0.25, 0.8)
			slot_btn.add_theme_stylebox_override("hover", hover_s)
		else:
			slot_btn.add_theme_color_override("font_color", Color(0.45, 0.42, 0.35))
		
		hbox.add_child(slot_btn)
		
		# Botón de borrar (solo si NO está vacío)
		if not is_empty:
			var del_btn := Button.new()
			del_btn.text = "🗑️"
			del_btn.custom_minimum_size = Vector2(36, 36)
			del_btn.add_theme_font_size_override("font_size", 14)
			del_btn.tooltip_text = "Borrar slot %s" % slot_label
			del_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			
			var del_style := StyleBoxFlat.new()
			del_style.bg_color = Color(0.15, 0.05, 0.05, 0.8)
			del_style.set_corner_radius_all(6)
			del_style.set_border_width_all(1)
			del_style.border_color = Color(0.5, 0.2, 0.15, 0.6)
			del_btn.add_theme_stylebox_override("normal", del_style)
			del_btn.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
			
			del_btn.pressed.connect(_on_delete_slot.bind(slot_idx))
			hbox.add_child(del_btn)


func _on_slot_selected(slot_idx: int) -> void:
	# Programar carga de partida después de que Main.tscn se inicialice
	var sm = get_node_or_null("/root/SaveManager")
	if sm:
		sm.queue_load_after_scene(slot_idx)
	_start_loading(GAME_SCENE)


func _on_delete_slot(slot_idx: int) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm:
		sm.delete_slot(slot_idx)
	_refresh_load_slots()


# ═══ LOADING SCREEN ═══

func _start_loading(scene_path: String) -> void:
	# Activar el overlay persistente (autoload — sobrevive al cambio de escena)
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo:
		lo.show_loading()
	
	# Ocultar menú
	for child in get_children():
		if child is Control:
			child.visible = false
	
	# Cambiar escena directamente — el LoadingOverlay se actualiza durante _ready()
	# del WorldGenerator3D con progreso real (fase por fase)
	var tree: SceneTree = get_tree()
	if tree:
		# Esperar un frame para que el overlay se muestre
		await tree.process_frame
		tree.change_scene_to_file(scene_path)
