class_name HUDSpeedControls
extends RefCounted

var _hud: CanvasLayer = null

var _speed_label: Label = null
var _speed_hbox: HBoxContainer = null
var _speed_buttons: Array = []
var _speed_active_style: StyleBoxFlat = null
var _speed_normal_style: StyleBoxFlat = null

func _init(hud: CanvasLayer) -> void:
	_hud = hud
	_speed_label = _hud.get_node("TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedLabel")
	_speed_hbox = _hud.get_node("TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedHBox")
	_build_speed_buttons()

func _build_speed_buttons() -> void:
	var _font = _hud._cinzel_font
	var speeds: Array = [
		{"label": "❚❚", "speed": 0.0, "tip": "Pausa"},
		{"label": "▶", "speed": 1.0, "tip": "Normal ×1"},
		{"label": "▶▶", "speed": 2.0, "tip": "Rápido ×2"},
		{"label": "▶▶▶", "speed": 3.0, "tip": "Muy rápido ×3"},
		{"label": "⏩", "speed": 5.0, "tip": "Ultra ×5"},
	]
	
	for sp in speeds:
		var btn := Button.new()
		btn.text = sp["label"]
		btn.tooltip_text = sp["tip"]
		btn.custom_minimum_size = Vector2(36, 28)
		btn.add_theme_font_size_override("font_size", 10)
		if _font:
			btn.add_theme_font_override("font", _font)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.08, 0.07, 0.05, 0.85)
		btn_style.set_corner_radius_all(4)
		btn_style.set_border_width_all(1)
		btn_style.border_color = Color(0.38, 0.32, 0.16, 0.5)
		btn_style.content_margin_left = 5
		btn_style.content_margin_right = 5
		btn_style.content_margin_top = 2
		btn_style.content_margin_bottom = 2
		btn.add_theme_stylebox_override("normal", btn_style)
		btn.add_theme_color_override("font_color", Color(0.65, 0.58, 0.40))
		
		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.14, 0.12, 0.06, 0.92)
		hover_style.border_color = Color(0.70, 0.58, 0.25, 0.75)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.50))
		
		var pressed_style := btn_style.duplicate()
		pressed_style.bg_color = Color(0.20, 0.16, 0.06, 1.0)
		pressed_style.border_color = Color(0.90, 0.75, 0.30, 0.95)
		pressed_style.shadow_color = Color(0.6, 0.45, 0.1, 0.3)
		pressed_style.shadow_size = 4
		btn.add_theme_stylebox_override("pressed", pressed_style)
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.50))
		
		btn.pressed.connect(_on_speed_pressed.bind(sp["speed"]))
		_speed_hbox.add_child(btn)
		_speed_buttons.append(btn)
	
	_highlight_speed_button(1)
	
	var lord_btn := Button.new()
	lord_btn.text = "👁️"
	lord_btn.tooltip_text = "Modo Lord — Camina por tu aldea"
	lord_btn.custom_minimum_size = Vector2(36, 28)
	lord_btn.add_theme_font_size_override("font_size", 14)
	lord_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	var lord_style := StyleBoxFlat.new()
	lord_style.bg_color = Color(0.06, 0.10, 0.15, 0.85)
	lord_style.set_corner_radius_all(4)
	lord_style.set_border_width_all(1)
	lord_style.border_color = Color(0.25, 0.45, 0.60, 0.5)
	lord_style.content_margin_left = 5
	lord_style.content_margin_right = 5
	lord_style.content_margin_top = 2
	lord_style.content_margin_bottom = 2
	lord_btn.add_theme_stylebox_override("normal", lord_style)
	lord_btn.add_theme_color_override("font_color", Color(0.50, 0.75, 0.90))
	
	var lord_hover := lord_style.duplicate()
	lord_hover.bg_color = Color(0.10, 0.18, 0.25, 0.95)
	lord_hover.border_color = Color(0.40, 0.70, 0.90, 0.8)
	lord_btn.add_theme_stylebox_override("hover", lord_hover)
	lord_btn.add_theme_color_override("font_hover_color", Color(0.70, 0.92, 1.0))
	
	lord_btn.pressed.connect(_hud._on_lord_mode_pressed)
	_speed_hbox.add_child(lord_btn)

func _get_speed_active_style() -> StyleBoxFlat:
	if _speed_active_style == null:
		_speed_active_style = StyleBoxFlat.new()
		_speed_active_style.bg_color = Color(0.22, 0.18, 0.06, 1.0)
		_speed_active_style.set_corner_radius_all(4)
		_speed_active_style.set_border_width_all(2)
		_speed_active_style.border_color = Color(0.90, 0.75, 0.30, 0.95)
		_speed_active_style.shadow_color = Color(0.6, 0.45, 0.1, 0.25)
		_speed_active_style.shadow_size = 4
		_speed_active_style.content_margin_left = 5
		_speed_active_style.content_margin_right = 5
		_speed_active_style.content_margin_top = 2
		_speed_active_style.content_margin_bottom = 2
	return _speed_active_style

func _get_speed_normal_style() -> StyleBoxFlat:
	if _speed_normal_style == null:
		_speed_normal_style = StyleBoxFlat.new()
		_speed_normal_style.bg_color = Color(0.08, 0.07, 0.05, 0.85)
		_speed_normal_style.set_corner_radius_all(4)
		_speed_normal_style.set_border_width_all(1)
		_speed_normal_style.border_color = Color(0.38, 0.32, 0.16, 0.5)
		_speed_normal_style.content_margin_left = 5
		_speed_normal_style.content_margin_right = 5
		_speed_normal_style.content_margin_top = 2
		_speed_normal_style.content_margin_bottom = 2
	return _speed_normal_style

func _highlight_speed_button(active_speed: float) -> void:
	var speed_values: Array = [0.0, 1.0, 2.0, 3.0, 5.0]
	var active_st: StyleBoxFlat = _get_speed_active_style()
	var normal_st: StyleBoxFlat = _get_speed_normal_style()
	for i in range(mini(_speed_buttons.size(), speed_values.size())):
		var btn: Button = _speed_buttons[i]
		if speed_values[i] == active_speed:
			btn.add_theme_stylebox_override("normal", active_st)
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
		else:
			btn.add_theme_stylebox_override("normal", normal_st)
			btn.add_theme_color_override("font_color", Color(0.65, 0.58, 0.40))

func _on_speed_pressed(spd: float) -> void:
	var gm = _hud._gm
	if gm: gm.game_speed = spd
	
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001
	
	if spd <= 0.0:
		_speed_label.text = "Pausa"
		_speed_label.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	else:
		_speed_label.text = "×%d" % int(spd)
		_speed_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.4))
	
	_highlight_speed_button(spd)
