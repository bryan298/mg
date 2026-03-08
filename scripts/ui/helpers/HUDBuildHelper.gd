class_name HUDBuildHelper
extends RefCounted

var h: Variant  # Referencia al HUD3D

func _init(hud) -> void:
	h = hud

func build_top_bar() -> void:
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.5
	top_bar.anchor_right = 0.5
	top_bar.offset_left = -420
	top_bar.offset_right = 420
	top_bar.offset_bottom = 54
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.06, 0.92)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.border_width_bottom = 2
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_color = Color(0.55, 0.45, 0.2, 0.6)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	top_bar.add_theme_stylebox_override("panel", style)
	h.add_child(top_bar)
	
	var main_hbox := HBoxContainer.new()
	main_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	main_hbox.add_theme_constant_override("separation", 6)
	top_bar.add_child(main_hbox)
	
	var time_panel := _styled_section(main_hbox)
	var time_vbox := VBoxContainer.new()
	time_vbox.add_theme_constant_override("separation", 0)
	time_panel.add_child(time_vbox)
	h._lbl_season = h._lbl(time_vbox, "🌿 Primavera", 13, Color(0.5, 0.95, 0.5))
	h._lbl_season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._lbl_time = h._lbl(time_vbox, "☀️ Día 1  09:00", 11, Color(0.7, 0.7, 0.8))
	h._lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	_gold_sep(main_hbox)
	
	var res_panel := _styled_section(main_hbox)
	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 16)
	res_panel.add_child(res_hbox)
	h._lbl_wood = _res_icon_lbl("🪵", "0", "Madera", res_hbox)
	h._lbl_stone = _res_icon_lbl("🪨", "0", "Piedra", res_hbox)
	h._lbl_food = _res_icon_lbl("🍖", "0", "Comida", res_hbox)
	
	_gold_sep(main_hbox)
	
	var pop_panel := _styled_section(main_hbox)
	var pop_hbox := HBoxContainer.new()
	pop_hbox.add_theme_constant_override("separation", 14)
	pop_panel.add_child(pop_hbox)
	h._lbl_population = _res_icon_lbl("👥", "3", "Población", pop_hbox)
	h._lbl_morale = _res_icon_lbl("💖", "100", "Aprobación", pop_hbox)
	
	_gold_sep(main_hbox)
	
	var speed_panel := _styled_section(main_hbox)
	var speed_vbox := VBoxContainer.new()
	speed_vbox.add_theme_constant_override("separation", 1)
	speed_panel.add_child(speed_vbox)
	
	h._speed_label = h._lbl(speed_vbox, "▶ ×1", 10, Color(0.6, 0.85, 0.4))
	h._speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	var speed_hbox := HBoxContainer.new()
	speed_hbox.add_theme_constant_override("separation", 2)
	speed_vbox.add_child(speed_hbox)
	
	var speeds: Array = [
		{"label": "⏸", "speed": 0.0, "tip": "Pausa"},
		{"label": "▶", "speed": 1.0, "tip": "×1"},
		{"label": "▶▶", "speed": 2.0, "tip": "×2"},
		{"label": "▶▶▶", "speed": 3.0, "tip": "×3"},
		{"label": "⏩", "speed": 5.0, "tip": "×5"},
	]
	
	for sp in speeds:
		var btn := Button.new()
		btn.text = sp["label"]
		btn.tooltip_text = sp["tip"]
		btn.custom_minimum_size = Vector2(32, 22)
		btn.add_theme_font_size_override("font_size", 9)
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.15, 0.14, 0.10, 0.8)
		btn_style.set_corner_radius_all(4)
		btn_style.set_border_width_all(1)
		btn_style.border_color = Color(0.4, 0.35, 0.2, 0.5)
		btn_style.content_margin_left = 4
		btn_style.content_margin_right = 4
		btn.add_theme_stylebox_override("normal", btn_style)
		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.25, 0.22, 0.12, 0.9)
		hover_style.border_color = Color(0.7, 0.6, 0.3, 0.8)
		btn.add_theme_stylebox_override("hover", hover_style)
		var pressed_style := btn_style.duplicate()
		pressed_style.bg_color = Color(0.35, 0.30, 0.12, 1.0)
		pressed_style.border_color = Color(0.9, 0.75, 0.3, 1.0)
		btn.add_theme_stylebox_override("pressed", pressed_style)
		btn.pressed.connect(on_speed_pressed.bind(sp["speed"]))
		speed_hbox.add_child(btn)
		h._speed_buttons.append(btn)
	
	highlight_speed_button(1)

func on_speed_pressed(spd: float) -> void:
	var gm = h.get_node_or_null("/root/GameManager3D")
	if gm: gm.game_speed = spd
	
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001
	
	if spd <= 0.0:
		h._speed_label.text = "⏸ Pausa"
		h._speed_label.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	else:
		h._speed_label.text = "▶ ×%d" % int(spd)
		h._speed_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.4))
	
	highlight_speed_button(spd)

func highlight_speed_button(active_speed: float) -> void:
	var speed_values: Array = [0.0, 1.0, 2.0, 3.0, 5.0]
	for i in range(mini(h._speed_buttons.size(), speed_values.size())):
		var btn: Button = h._speed_buttons[i]
		if speed_values[i] == active_speed:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		else:
			btn.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5))

func _styled_section(parent: Node) -> PanelContainer:
	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.06, 0.4)
	s.set_corner_radius_all(6)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", s)
	parent.add_child(panel)
	return panel

func _gold_sep(parent: Node) -> void:
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1, 36)
	sep.color = Color(0.55, 0.45, 0.2, 0.5)
	parent.add_child(sep)

func _res_icon_lbl(icon: String, value: String, tooltip: String, parent: Node) -> Label:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", -2)
	parent.add_child(vbox)
	var icon_lbl := Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_size_override("font_size", 14)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.tooltip_text = tooltip
	vbox.add_child(icon_lbl)
	var val_lbl := Label.new()
	val_lbl.text = value
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.75))
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.tooltip_text = tooltip
	vbox.add_child(val_lbl)
	return val_lbl

func build_villager_panel() -> void:
	h._villager_panel = PanelContainer.new()
	h._villager_panel.anchor_left = 1.0
	h._villager_panel.anchor_right = 1.0
	h._villager_panel.anchor_top = 0.08
	h._villager_panel.offset_left = -310
	h._villager_panel.offset_right = -8
	h._villager_panel.offset_top = 0
	h._villager_panel.offset_bottom = 530
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.96)
	style.border_color = Color(0.5, 0.4, 0.2, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	h._villager_panel.add_theme_stylebox_override("panel", style)
	h._villager_panel.visible = false
	h.add_child(h._villager_panel)
	
	h._vp_scroll = ScrollContainer.new()
	h._vp_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	h._vp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h._villager_panel.add_child(h._vp_scroll)
	
	h._vp_vbox = VBoxContainer.new()
	h._vp_vbox.add_theme_constant_override("separation", 5)
	h._vp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h._vp_scroll.add_child(h._vp_vbox)
	
	h._vp_name = h._lbl(h._vp_vbox, "🧑 Aldeano", 17, Color(1.0, 0.85, 0.5))
	h._vp_job = h._lbl(h._vp_vbox, "Sin trabajo", 11, Color(0.7, 0.7, 0.7))
	h._vp_trait = h._lbl(h._vp_vbox, "", 10, Color(0.5, 0.8, 1.0))
	h._sep_h(h._vp_vbox)
	
	h._vp_state = h._lbl(h._vp_vbox, "💤 Esperando", 11, Color(0.9, 0.9, 0.6))
	h._vp_sick = h._lbl(h._vp_vbox, "", 10, Color(1.0, 0.4, 0.3))
	h._vp_pregnant = h._lbl(h._vp_vbox, "", 10, Color(1.0, 0.7, 0.9))
	h._sep_h(h._vp_vbox)
	
	build_bar("health",    "❤️ Salud",      Color(0.9, 0.2, 0.2), Color(0.3, 0.1, 0.1))
	build_bar("energy",    "⚡ Energía",    Color(0.2, 0.7, 0.9), Color(0.1, 0.15, 0.25))
	build_bar("hunger",    "🍗 Hambre",     Color(0.8, 0.5, 0.2), Color(0.2, 0.15, 0.05))
	build_bar("thirst",    "💧 Sed",        Color(0.1, 0.5, 0.8), Color(0.05, 0.15, 0.3))
	build_bar("happiness", "😊 Felicidad",  Color(0.9, 0.8, 0.2), Color(0.25, 0.2, 0.05))
	build_bar("warmth",    "🔥 Calor",      Color(0.9, 0.4, 0.1), Color(0.25, 0.1, 0.05))
	
	h._sep_h(h._vp_vbox)
	h._buffs_container = VBoxContainer.new()
	h._buffs_container.add_theme_constant_override("separation", 2)
	h._vp_vbox.add_child(h._buffs_container)
	
	h._sep_h(h._vp_vbox)
	h._lbl(h._vp_vbox, "📦 Inventario", 11, Color(0.7, 0.8, 0.5))
	h._inv_container = VBoxContainer.new()
	h._inv_container.add_theme_constant_override("separation", 2)
	h._vp_vbox.add_child(h._inv_container)
	
	h._sep_h(h._vp_vbox)
	var close_btn := Button.new()
	close_btn.text = "✖ Cerrar"
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(func(): h._villager_panel.visible = false; h._panel_visible = false; h._selected_villager = null; h._selected_building = {})
	h._vp_vbox.add_child(close_btn)

func build_bar(key: String, label_text: String, fill_color: Color, bg_color: Color) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	h._vp_vbox.add_child(hbox)
	var lbl_node := Label.new()
	lbl_node.text = label_text
	lbl_node.add_theme_font_size_override("font_size", 10)
	lbl_node.custom_minimum_size.x = 90
	hbox.add_child(lbl_node)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(130, 14)
	bar_bg.color = bg_color
	hbox.add_child(bar_bg)
	var bar_fill := ColorRect.new()
	bar_fill.size = Vector2(0, 10)
	bar_fill.position = Vector2(2, 2)
	bar_fill.color = fill_color
	bar_bg.add_child(bar_fill)
	var val_lbl := Label.new()
	val_lbl.text = "0"
	val_lbl.add_theme_font_size_override("font_size", 9)
	val_lbl.position = Vector2(4, -1)
	bar_bg.add_child(val_lbl)
	h._bars[key] = {"fill": bar_fill, "val_lbl": val_lbl, "container": hbox}
