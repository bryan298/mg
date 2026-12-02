extends CanvasLayer

const GAME_SCENE: String = "res://scenes/Main.tscn"
const BG_PATH: String = "res://assets/ui/menu_background.png"
const FONT_PATH: String = "res://assets/fonts/Cinzel.ttf"

const COLOR_TITLE: Color = Color(0.92, 0.88, 0.78, 1.0)
const COLOR_OPTION: Color = Color(0.82, 0.78, 0.68, 0.85)
const COLOR_HOVER: Color = Color(1.0, 0.95, 0.75, 1.0)
const COLOR_VERSION: Color = Color(0.5, 0.48, 0.42, 0.6)
const COLOR_SUBTITLE: Color = Color(0.65, 0.60, 0.48, 0.7)

const TITLE_SIZE_LINE1: int = 64
const TITLE_SIZE_LINE2: int = 24
const OPTION_SIZE: int = 22
const VERSION_SIZE: int = 11

var _font: Font = null
var _buttons: Array[Button] = []
var _load_slots_container: VBoxContainer = null
var _load_panel: PanelContainer = null
var _options_panel: PanelContainer = null
var _main_menu_container: Control = null
var _scene3d: Node3D = null
var _fade: ColorRect = null
var _credits_panel: PanelContainer = null
var _presage_panel: PanelContainer = null
var _presage_checks: Dictionary = {}
var _legacy_box: VBoxContainer = null
var _legacy_check: CheckButton = null

## Lo que dice Créditos. Solo lo que el juego usa de verdad; se edita acá.
const CREDITS: Array = [
	["Salmar: Los Faros de la Bruma", ""],
	["Motor", "Godot Engine 4 · licencia MIT"],
	["Tipografía", "Cinzel, de Natanael Gama · SIL Open Font License"],
	["Modelos, relieve y vestuario", "hechos para el juego con Blender (tools/blender)"],
	["Sonido", "sintetizado para el juego (tools/audio/salmar_sonidos.py)"],
	["Algunos detalles del suelo", "Kenney · CC0"],
	["Pruebas", "GUT (Godot Unit Test) · licencia MIT"],
]

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("Salmar: Los Faros de la Bruma")
	_load_font()
	_build_menu()
	_fade_in()

## Entra desde negro: el cabo aparece de a poco y el menú detrás.
func _fade_in() -> void:
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_fade.hide)
	_main_menu_container.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_interval(0.9)
	tw2.tween_property(_main_menu_container, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)

func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)

func _build_menu() -> void:
	# Fondo: el cabo del faro en 3D (MenuFaroScene). La imagen fija queda solo de
	# respaldo si la escena no se puede crear.
	var scene_script := load("res://scripts/ui/MenuFaroScene.gd") as GDScript
	if scene_script:
		_scene3d = scene_script.new()
		_scene3d.name = "FondoFaro"
		add_child(_scene3d)
	else:
		var bg_tex := TextureRect.new()
		bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(BG_PATH):
			bg_tex.texture = load(BG_PATH)
		add_child(bg_tex)

	var vignette := _create_left_vignette()
	add_child(vignette)

	_main_menu_container = Control.new()
	_main_menu_container.anchors_preset = Control.PRESET_FULL_RECT
	_main_menu_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_main_menu_container)

	var menu_vbox := VBoxContainer.new()
	menu_vbox.anchor_left = 0.0
	menu_vbox.anchor_top = 0.0
	menu_vbox.anchor_right = 0.0
	menu_vbox.anchor_bottom = 1.0
	menu_vbox.offset_left = 60
	menu_vbox.offset_top = 70
	menu_vbox.offset_right = 450
	menu_vbox.offset_bottom = -40
	menu_vbox.add_theme_constant_override("separation", 0)
	menu_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_menu_container.add_child(menu_vbox)

	var title_line1 := Label.new()
	title_line1.text = "SALMAR"
	title_line1.uppercase = true
	title_line1.add_theme_font_size_override("font_size", TITLE_SIZE_LINE1)
	title_line1.add_theme_color_override("font_color", COLOR_TITLE)
	if _font:
		title_line1.add_theme_font_override("font", _font)
	title_line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(title_line1)

	var title_line2 := Label.new()
	title_line2.text = "LOS FAROS DE LA BRUMA"
	title_line2.uppercase = true
	title_line2.add_theme_font_size_override("font_size", TITLE_SIZE_LINE2)
	title_line2.add_theme_color_override("font_color", COLOR_TITLE)
	if _font:
		title_line2.add_theme_font_override("font", _font)
	title_line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_line2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(title_line2)

	var deco_line := ColorRect.new()
	deco_line.custom_minimum_size = Vector2(180, 1)
	deco_line.color = Color(0.75, 0.65, 0.40, 0.5)
	deco_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(deco_line)

	var spacer1 := Control.new()
	spacer1.custom_minimum_size.y = 50
	spacer1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_vbox.add_child(spacer1)

	_add_menu_option(menu_vbox, "Nueva partida", _on_new_game)
	_add_menu_option(menu_vbox, "Cargar partida", _on_load_game)
	_add_menu_option(menu_vbox, "Ajustes", _on_options)
	_add_menu_option(menu_vbox, "Créditos", _on_credits)
	_add_menu_option(menu_vbox, "Salir del juego", _on_quit)

	_build_load_panel()

	_build_options_panel()

	var ver_lbl := Label.new()
	ver_lbl.text = "Salmar: Los Faros de la Bruma (versión 0.2.0)"
	ver_lbl.add_theme_font_size_override("font_size", VERSION_SIZE)
	ver_lbl.add_theme_color_override("font_color", COLOR_VERSION)
	if _font:
		ver_lbl.add_theme_font_override("font", _font)
	ver_lbl.anchor_left = 1.0
	ver_lbl.anchor_top = 1.0
	ver_lbl.anchor_right = 1.0
	ver_lbl.anchor_bottom = 1.0
	ver_lbl.offset_left = -280
	ver_lbl.offset_top = -28
	ver_lbl.offset_right = -15
	ver_lbl.offset_bottom = -8
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver_lbl)

func _create_left_vignette() -> TextureRect:
	var gradient := Gradient.new()
	# Lo justo para leer el menú: el cabo del fondo tiene que verse entero.
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.78))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	gradient.add_point(0.20, Color(0.0, 0.0, 0.0, 0.66))
	gradient.add_point(0.36, Color(0.0, 0.0, 0.0, 0.34))
	gradient.add_point(0.50, Color(0.0, 0.0, 0.0, 0.08))

	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = gradient
	grad_tex.width = 512
	grad_tex.height = 8
	grad_tex.fill = GradientTexture2D.FILL_LINEAR
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to = Vector2(1.0, 0.0)

	var tex_rect := TextureRect.new()
	tex_rect.texture = grad_tex
	tex_rect.anchors_preset = Control.PRESET_FULL_RECT
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return tex_rect

func _add_menu_option(parent: VBoxContainer, text: String, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.custom_minimum_size = Vector2(300, 40)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT

	var empty_style := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty_style)
	btn.add_theme_stylebox_override("hover", empty_style)
	btn.add_theme_stylebox_override("pressed", empty_style)
	btn.add_theme_stylebox_override("focus", empty_style)

	btn.add_theme_font_size_override("font_size", OPTION_SIZE)
	btn.add_theme_color_override("font_color", COLOR_OPTION)
	btn.add_theme_color_override("font_hover_color", COLOR_HOVER)
	btn.add_theme_color_override("font_pressed_color", COLOR_HOVER)
	btn.add_theme_color_override("font_focus_color", COLOR_OPTION)
	if _font:
		btn.add_theme_font_override("font", _font)

	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	btn.mouse_entered.connect(_on_button_hover.bind(btn, true))
	btn.mouse_exited.connect(_on_button_hover.bind(btn, false))
	btn.pressed.connect(callback)

	parent.add_child(btn)
	_buttons.append(btn)

func _on_button_hover(btn: Button, entered: bool) -> void:
	var target_x: float = 12.0 if entered else 0.0
	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(btn, "position:x", target_x, 0.2)

func _build_load_panel() -> void:
	_load_panel = PanelContainer.new()
	_load_panel.visible = false
	_load_panel.anchors_preset = Control.PRESET_CENTER
	_load_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_load_panel.custom_minimum_size = Vector2(520, 380)
	_load_panel.offset_left = -260
	_load_panel.offset_top = -190
	_load_panel.offset_right = 260
	_load_panel.offset_bottom = 190

	_load_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(12))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_load_panel.add_child(vbox)

	var title := Label.new()
	title.text = "Cargar partida"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	if _font:
		title.add_theme_font_override("font", _font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	vbox.add_child(UIStyle.rule())

	_load_slots_container = VBoxContainer.new()
	_load_slots_container.add_theme_constant_override("separation", 6)
	vbox.add_child(_load_slots_container)

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(flex)

	var back_btn := Button.new()
	back_btn.text = "← Volver"
	back_btn.flat = true
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.add_theme_color_override("font_color", COLOR_OPTION)
	back_btn.add_theme_color_override("font_hover_color", COLOR_HOVER)
	if _font:
		back_btn.add_theme_font_override("font", _font)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): _load_panel.visible = false; _main_menu_container.visible = true)
	vbox.add_child(back_btn)

	add_child(_load_panel)

func _build_credits_panel() -> void:
	_credits_panel = PanelContainer.new()
	_credits_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_credits_panel.custom_minimum_size = Vector2(560, 0)
	_credits_panel.offset_left = -280
	_credits_panel.offset_right = 280
	_credits_panel.offset_top = -200
	_credits_panel.offset_bottom = 200
	_credits_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_credits_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_credits_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(12))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_credits_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Créditos"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	if _font: title.add_theme_font_override("font", _font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	_add_separator(vbox)
	for row in CREDITS:
		var head := Label.new()
		head.text = row[0]
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_size_override("font_size", 15 if row[1] != "" else 17)
		head.add_theme_color_override("font_color", Color(0.85, 0.74, 0.48) if row[1] != "" else COLOR_TITLE)
		if _font: head.add_theme_font_override("font", _font)
		vbox.add_child(head)
		if row[1] != "":
			var body := Label.new()
			body.text = row[1]
			body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_size_override("font_size", 13)
			body.add_theme_color_override("font_color", COLOR_OPTION)
			vbox.add_child(body)
	_add_separator(vbox)
	var back_btn := Button.new()
	back_btn.text = "← Volver"
	back_btn.flat = true
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.add_theme_color_override("font_color", COLOR_OPTION)
	back_btn.add_theme_color_override("font_hover_color", COLOR_HOVER)
	if _font: back_btn.add_theme_font_override("font", _font)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): _credits_panel.visible = false)
	vbox.add_child(back_btn)
	add_child(_credits_panel)

func _build_options_panel() -> void:
	_options_panel = PanelContainer.new()
	_options_panel.visible = false
	_options_panel.anchors_preset = Control.PRESET_CENTER
	_options_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_options_panel.custom_minimum_size = Vector2(520, 560)
	_options_panel.offset_left = -260
	_options_panel.offset_top = -280
	_options_panel.offset_right = 260
	_options_panel.offset_bottom = 280

	_options_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(12))

	var scroll := ScrollContainer.new()
	UIStyle.style_scroll(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = "Ajustes"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	if _font:
		title.add_theme_font_override("font", _font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_add_separator(vbox)

	# Volumen por bus, guardado en GraphicsConfig (antes no se recordaba).
	var audio_cfg = get_node_or_null("/root/GraphicsConfig")
	for pair in [["Volumen general", "Master"], ["Música", "Musica"], ["Ambiente", "Ambiente"], ["Efectos", "Efectos"]]:
		var bus_name: String = pair[1]
		var start: float = audio_cfg.get_volume(bus_name) if audio_cfg else 0.8
		_add_option_slider(vbox, pair[0], 0.0, 1.0, 0.05, start, func(val: float):
			if audio_cfg: audio_cfg.set_volume(bus_name, val)
			else: AudioServer.set_bus_volume_db(0, linear_to_db(val))
		)

	_add_option_toggle(vbox, "Pantalla completa",
		DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
		func(pressed: bool):
			if pressed:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	)

	_add_separator(vbox)

	var gfx_title := Label.new()
	gfx_title.text = "GRÁFICOS"
	gfx_title.add_theme_font_size_override("font_size", 14)
	gfx_title.add_theme_color_override("font_color", Color(0.75, 0.65, 0.40, 0.9))
	if _font:
		gfx_title.add_theme_font_override("font", _font)
	vbox.add_child(gfx_title)

	var gfx = get_node_or_null("/root/GraphicsConfig")

	var preset_hbox := HBoxContainer.new()
	preset_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_hbox)
	var preset_lbl := Label.new()
	preset_lbl.text = "Calidad"
	preset_lbl.add_theme_font_size_override("font_size", 14)
	preset_lbl.add_theme_color_override("font_color", COLOR_OPTION)
	if _font:
		preset_lbl.add_theme_font_override("font", _font)
	preset_lbl.custom_minimum_size.x = 160
	preset_hbox.add_child(preset_lbl)

	var preset_btn_group := ButtonGroup.new()
	var preset_names: Array[String] = ["Bajo", "Medio", "Alto", "Ultra"]
	var current_preset: int = gfx.get_current_preset() if gfx else 2

	for i in preset_names.size():
		var pbtn := Button.new()
		pbtn.text = preset_names[i]
		pbtn.toggle_mode = true
		pbtn.button_group = preset_btn_group
		pbtn.button_pressed = (i == current_preset)
		pbtn.custom_minimum_size = Vector2(60, 28)
		pbtn.add_theme_font_size_override("font_size", 11)
		if _font:
			pbtn.add_theme_font_override("font", _font)
		pbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		UIStyle.style_toggle(pbtn)
		pbtn.add_theme_color_override("font_color", COLOR_OPTION)

		var preset_idx: int = i
		pbtn.pressed.connect(func():
			if gfx:
				gfx.apply_preset(preset_idx)
				_refresh_graphics_toggles()
		)
		preset_hbox.add_child(pbtn)

	var ssao_check := _add_option_toggle(vbox, "Oclusión ambiental (SSAO)",
		gfx.ssao_enabled if gfx else true,
		func(pressed: bool):
			if gfx: gfx.ssao_enabled = pressed; gfx.apply_to_environment(); gfx.save_config()
	)

	var ssil_check := _add_option_toggle(vbox, "Iluminación indirecta (SSIL)",
		gfx.ssil_enabled if gfx else true,
		func(pressed: bool):
			if gfx: gfx.ssil_enabled = pressed; gfx.apply_to_environment(); gfx.save_config()
	)

	var glow_check := _add_option_toggle(vbox, "Resplandor (Glow)",
		gfx.glow_enabled if gfx else true,
		func(pressed: bool):
			if gfx: gfx.glow_enabled = pressed; gfx.apply_to_environment(); gfx.save_config()
	)

	var vfog_check := _add_option_toggle(vbox, "Niebla volumétrica",
		gfx.volumetric_fog_enabled if gfx else true,
		func(pressed: bool):
			if gfx: gfx.volumetric_fog_enabled = pressed; gfx.apply_to_environment(); gfx.save_config()
	)

	var adj_check := _add_option_toggle(vbox, "Ajuste de color",
		gfx.adjustment_enabled if gfx else true,
		func(pressed: bool):
			if gfx: gfx.adjustment_enabled = pressed; gfx.apply_to_environment(); gfx.save_config()
	)

	var shadow_hbox := HBoxContainer.new()
	shadow_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(shadow_hbox)
	var shadow_lbl := Label.new()
	shadow_lbl.text = "Sombras"
	shadow_lbl.add_theme_font_size_override("font_size", 14)
	shadow_lbl.add_theme_color_override("font_color", COLOR_OPTION)
	if _font:
		shadow_lbl.add_theme_font_override("font", _font)
	shadow_lbl.custom_minimum_size.x = 160
	shadow_hbox.add_child(shadow_lbl)

	var shadow_option := OptionButton.new()
	shadow_option.add_item("Desactivadas", 0)
	shadow_option.add_item("Bajas", 1)
	shadow_option.add_item("Altas", 2)
	shadow_option.selected = gfx.shadow_quality if gfx else 2
	shadow_option.custom_minimum_size = Vector2(140, 30)
	UIStyle.style_button(shadow_option)
	shadow_option.add_theme_font_size_override("font_size", 12)
	if _font:
		shadow_option.add_theme_font_override("font", _font)
	shadow_option.item_selected.connect(func(idx: int):
		if gfx: gfx.shadow_quality = idx; gfx.apply_to_environment(); gfx.save_config()
	)
	shadow_hbox.add_child(shadow_option)

	_gfx_toggles = {
		"ssao": ssao_check,
		"ssil": ssil_check,
		"glow": glow_check,
		"vfog": vfog_check,
		"adj": adj_check,
		"shadow": shadow_option,
	}

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flex.custom_minimum_size.y = 10
	vbox.add_child(flex)

	var back_btn := Button.new()
	back_btn.text = "← Volver"
	back_btn.flat = true
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.add_theme_color_override("font_color", COLOR_OPTION)
	back_btn.add_theme_color_override("font_hover_color", COLOR_HOVER)
	if _font:
		back_btn.add_theme_font_override("font", _font)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.pressed.connect(func(): _options_panel.visible = false; _main_menu_container.visible = true)
	vbox.add_child(back_btn)

	add_child(_options_panel)

var _gfx_toggles: Dictionary = {}

func _add_separator(parent: VBoxContainer) -> void:
	parent.add_child(UIStyle.rule())

func _add_option_slider(parent: VBoxContainer, label_text: String,
		min_val: float, max_val: float, step: float, default: float,
		callback: Callable) -> HSlider:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	parent.add_child(hbox)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", COLOR_OPTION)
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.custom_minimum_size.x = 160
	hbox.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step
	slider.value = default
	slider.custom_minimum_size = Vector2(200, 18)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.style_slider(slider)
	slider.value_changed.connect(callback)
	hbox.add_child(slider)
	return slider

func _add_option_toggle(parent: VBoxContainer, label_text: String,
		default: bool, callback: Callable) -> CheckBox:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	parent.add_child(hbox)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", COLOR_OPTION)
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.custom_minimum_size.x = 260
	hbox.add_child(lbl)
	var check := CheckBox.new()
	UIStyle.style_check(check)
	check.button_pressed = default
	check.toggled.connect(callback)
	hbox.add_child(check)
	return check

func _refresh_graphics_toggles() -> void:
	"""Sincronizar toggles individuales con el preset seleccionado."""
	var gfx = get_node_or_null("/root/GraphicsConfig")
	if not gfx or _gfx_toggles.is_empty(): return
	if _gfx_toggles.has("ssao") and _gfx_toggles["ssao"]:
		_gfx_toggles["ssao"].set_pressed_no_signal(gfx.ssao_enabled)
	if _gfx_toggles.has("ssil") and _gfx_toggles["ssil"]:
		_gfx_toggles["ssil"].set_pressed_no_signal(gfx.ssil_enabled)
	if _gfx_toggles.has("glow") and _gfx_toggles["glow"]:
		_gfx_toggles["glow"].set_pressed_no_signal(gfx.glow_enabled)
	if _gfx_toggles.has("vfog") and _gfx_toggles["vfog"]:
		_gfx_toggles["vfog"].set_pressed_no_signal(gfx.volumetric_fog_enabled)
	if _gfx_toggles.has("adj") and _gfx_toggles["adj"]:
		_gfx_toggles["adj"].set_pressed_no_signal(gfx.adjustment_enabled)
	if _gfx_toggles.has("shadow") and _gfx_toggles["shadow"]:
		_gfx_toggles["shadow"].selected = gfx.shadow_quality

## Nueva partida: antes se eligen los Presagios (pueden ser ninguno).
func _on_new_game() -> void:
	if _presage_panel == null:
		_build_presage_panel()
	_refresh_legacy_box()
	_presage_panel.visible = true
	_load_panel.visible = false
	_options_panel.visible = false
	if _credits_panel: _credits_panel.visible = false

func _begin_new_game() -> void:
	var chosen: Array = []
	for id in _presage_checks:
		if (_presage_checks[id] as CheckButton).button_pressed: chosen.append(id)
	var gm := get_node_or_null("/root/GameManager3D")
	if gm and gm.has_method("reset_for_new_game"):
		gm.reset_for_new_game()
	Presagios.active = chosen
	Legacy.pending = Legacy.available() if _legacy_check != null and _legacy_check.button_pressed else {}
	_presage_panel.visible = false
	_start_loading(GAME_SCENE)

func _build_presage_panel() -> void:
	_presage_panel = PanelContainer.new()
	_presage_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_presage_panel.custom_minimum_size = Vector2(600, 0)
	# Corrido a la derecha: centrado tapaba el subtítulo del juego
	_presage_panel.offset_left = -170
	_presage_panel.offset_right = 430
	_presage_panel.offset_top = -230
	_presage_panel.offset_bottom = 230
	_presage_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_presage_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_presage_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(12))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_presage_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Presagios"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", COLOR_TITLE)
	if _font: title.add_theme_font_override("font", _font)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "Antes de zarpar, las viejas leen las señales. Elegí los presagios de esta partida: ninguno es la travesía de siempre; cada uno la hace más dura y vale más puntaje."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", COLOR_SUBTITLE)
	vbox.add_child(sub)
	_add_separator(vbox)
	_presage_checks.clear()
	for p in Presagios.CATALOG:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var chk := CheckButton.new()
		chk.text = p.name
		UIStyle.style_check(chk)
		chk.add_theme_font_size_override("font_size", 15)
		chk.add_theme_color_override("font_color", COLOR_OPTION)
		chk.add_theme_color_override("font_hover_color", COLOR_HOVER)
		chk.add_theme_color_override("font_pressed_color", Color(0.95, 0.66, 0.23))
		if _font: chk.add_theme_font_override("font", _font)
		chk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_child(chk)
		var desc := Label.new()
		desc.text = "%s  Suma un %d %% al puntaje." % [p.text, int(round(float(Score.PRESAGE_WEIGHT.get(p.id, 0.0)) * 100.0))]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.7, 0.67, 0.6, 0.85))
		row.add_child(desc)
		vbox.add_child(row)
		_presage_checks[p.id] = chk
	# Legado: si la última aldea cayó, uno de los que huyeron puede venir en este barco.
	_legacy_box = VBoxContainer.new()
	_legacy_box.add_theme_constant_override("separation", 2)
	vbox.add_child(_legacy_box)
	_add_separator(vbox)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 40)
	vbox.add_child(buttons)
	for spec in [["← Volver", func(): _presage_panel.visible = false], ["Zarpar →", _begin_new_game]]:
		var b := Button.new()
		b.text = spec[0]
		b.flat = true
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", COLOR_OPTION if spec[0].begins_with("←") else Color(0.95, 0.78, 0.48))
		b.add_theme_color_override("font_hover_color", COLOR_HOVER)
		if _font: b.add_theme_font_override("font", _font)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(spec[1])
		buttons.add_child(b)
	add_child(_presage_panel)

## El legado que hay para ofrecer (se relee cada vez que se abre Nueva partida).
func _refresh_legacy_box() -> void:
	if _legacy_box == null: return
	for c in _legacy_box.get_children(): c.queue_free()
	_legacy_check = null
	var rec := Legacy.available()
	_legacy_box.visible = not rec.is_empty()
	if rec.is_empty(): return
	_legacy_box.add_child(UIStyle.rule(0.5))
	var chk := CheckButton.new()
	chk.text = "El bote de los últimos"
	UIStyle.style_check(chk)
	chk.button_pressed = true
	chk.add_theme_font_size_override("font_size", 15)
	chk.add_theme_color_override("font_color", UIStyle.GOLD)
	chk.add_theme_color_override("font_pressed_color", UIStyle.GOLD)
	if _font: chk.add_theme_font_override("font", _font)
	chk.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_legacy_box.add_child(chk)
	var desc := Label.new()
	desc.text = Legacy.offer_text(rec)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.86, 0.78, 0.60))
	_legacy_box.add_child(desc)
	_legacy_check = chk

func _on_load_game() -> void:
	_load_panel.visible = true
	_options_panel.visible = false
	_refresh_load_slots()

func _on_options() -> void:
	_options_panel.visible = true
	_load_panel.visible = false

func _on_credits() -> void:
	if _credits_panel == null:
		_build_credits_panel()
	_credits_panel.visible = true
	_load_panel.visible = false
	_options_panel.visible = false

func _on_quit() -> void:
	get_tree().quit()

## Cada partida es una tarjeta: la estación pintada, el nombre de la ranura, qué es
## Salmar (campamento, aldea…), el día y la gente, los presagios y la fecha en que
## se guardó. Antes era una línea apretada: "[1] Día 2 🌸 Primavera 06:00 | Pop. 3".
func _refresh_load_slots() -> void:
	for child in _load_slots_container.get_children():
		child.queue_free()

	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if not sm: return

	var slots: Array = sm.get_slots()
	for slot_info in slots:
		var is_empty: bool = slot_info.has("empty") and slot_info["empty"]
		var slot_idx: int = slot_info["slot"]

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_load_slots_container.add_child(hbox)

		var slot_btn := Button.new()
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.style_button(slot_btn)
		hbox.add_child(slot_btn)
		if is_empty:
			slot_btn.text = "%s  ·  vacía" % slot_name(slot_idx)
			slot_btn.disabled = true
			slot_btn.custom_minimum_size.y = 32
			slot_btn.add_theme_font_size_override("font_size", 12)
			slot_btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.48, 0.38))
			continue

		slot_btn.custom_minimum_size.y = 58
		slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_btn.pressed.connect(_on_slot_selected.bind(slot_idx))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10; row.offset_right = -12
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(row)
		var season_path := "res://assets/ui/hud/icon_season_%d.png" % int(slot_info.get("season_index", 0))
		if ResourceLoader.exists(season_path):
			var ic := TextureRect.new()
			ic.texture = load(season_path)
			ic.custom_minimum_size = Vector2(38, 38)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ic)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)
		var name_lbl := Label.new()
		name_lbl.text = slot_title(slot_info)
		if _font: name_lbl.add_theme_font_override("font", _font)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
		col.add_child(name_lbl)
		var det := Label.new()
		det.text = slot_detail(slot_info)
		det.add_theme_font_size_override("font_size", 12)
		det.add_theme_color_override("font_color", Color(0.90, 0.83, 0.66))
		col.add_child(det)
		for l in [name_lbl, det]: l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var date_lbl := Label.new()
		date_lbl.text = slot_date(String(slot_info.get("date", "")))
		date_lbl.add_theme_font_size_override("font_size", 11)
		date_lbl.add_theme_color_override("font_color", Color(0.68, 0.60, 0.46))
		date_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		date_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(date_lbl)

		var del_btn := Button.new()
		del_btn.text = "✕"
		del_btn.custom_minimum_size = Vector2(38, 58)
		del_btn.add_theme_font_size_override("font_size", 14)
		del_btn.tooltip_text = "Borrar %s" % slot_name(slot_idx).to_lower()
		del_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		UIStyle.style_button(del_btn, Color(0.95, 0.55, 0.42))
		del_btn.pressed.connect(_on_delete_slot.bind(slot_idx))
		hbox.add_child(del_btn)

## "Automático", "Guardado rápido" o "Ranura 2" (los mismos nombres que la pausa).
static func slot_name(slot_idx: int) -> String:
	if slot_idx == 0: return "Automático"
	if slot_idx == 5: return "Guardado rápido"
	return "Ranura %d" % slot_idx

## "Ranura 1  ·  Aldea", y el final si llegó a uno: "Ranura 1  ·  Villa portuaria  ·  La Luz".
static func slot_title(info: Dictionary) -> String:
	var t := "%s  ·  %s" % [slot_name(int(info.get("slot", 1))), SettlementTiers.tier_name(int(info.get("tier", 0)))]
	var fins: Array = info.get("endings", [])
	if not fins.is_empty():
		t += "  ·  " + " y ".join(fins.map(func(e): return Endings.ending_name(String(e))))
	return t

## "Día 2, primavera, 06:00  ·  3 habitantes  ·  Mareas vivas"
static func slot_detail(info: Dictionary) -> String:
	var season: String = UIStyle.plain(String(info.get("season", ""))).to_lower()
	var parts: Array[String] = ["Día %d, %s, %02d:00" % [int(info.get("day", 0)), season, int(info.get("hour", 0))]]
	var pop := int(info.get("population", 0))
	parts.append("%d habitante%s" % [pop, "" if pop == 1 else "s"])
	var pres: Array = info.get("presages", [])
	if not pres.is_empty():
		parts.append(Presagios.names(pres))
	if int(info.get("score", 0)) > 0:
		parts.append("%s puntos" % Score.fmt(int(info.score)))
	return "  ·  ".join(parts)

## "2026-03-30T18:22:10" → "30/03/2026".
static func slot_date(iso: String) -> String:
	var d := iso.substr(0, 10).split("-")
	if d.size() != 3: return iso.substr(0, 10)
	return "%s/%s/%s" % [d[2], d[1], d[0]]

func _on_slot_selected(slot_idx: int) -> void:
	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if sm:
		sm.queue_load_after_scene(slot_idx)
	Legacy.pending = {}          # una partida cargada no recibe al heredero
	_start_loading(GAME_SCENE)

## Borrar una partida pide confirmación: no hay papelera ni copia (antes un clic en
## la ✕ la borraba sin más).
func _on_delete_slot(slot_idx: int) -> void:
	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if sm == null: return
	var detail := ""
	for info in sm.get_slots():
		if int(info.get("slot", -1)) == slot_idx and not info.get("empty", false):
			detail = "\n%s · guardada el %s" % [slot_detail(info), slot_date(String(info.get("date", "")))]
	var label: String = slot_name(slot_idx).to_lower()
	var dlg := ConfirmationDialog.new()
	dlg.title = "Borrar partida"
	dlg.dialog_text = "¿Borrar la partida de la %s?%s\n\nNo se puede deshacer." % [label, detail] if slot_idx not in [0, 5] else "¿Borrar el %s?%s\n\nNo se puede deshacer." % [label, detail]
	dlg.ok_button_text = "Borrar"
	dlg.cancel_button_text = "Cancelar"
	# Mismo estilo que los paneles del menú: madera con esquineras de bronce
	dlg.add_theme_stylebox_override("panel", UIStyle.wood_panel(2))
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.10, 0.065, 0.035, 1.0)
	frame.set_border_width_all(1)
	frame.border_color = Color(0.58, 0.43, 0.22, 0.8)
	frame.expand_margin_top = 28
	dlg.add_theme_stylebox_override("embedded_border", frame)
	dlg.add_theme_color_override("title_color", UIStyle.GOLD)
	add_child(dlg)
	dlg.get_label().add_theme_color_override("font_color", Color(0.90, 0.83, 0.66))
	for b in [dlg.get_ok_button(), dlg.get_cancel_button()]:
		UIStyle.style_button(b)
		b.custom_minimum_size = Vector2(110, 32)
	dlg.get_ok_button().add_theme_color_override("font_color", Color(0.95, 0.5, 0.4))
	dlg.confirmed.connect(func():
		sm.delete_slot(slot_idx)
		_refresh_load_slots())
	dlg.visibility_changed.connect(func(): if not dlg.visible: dlg.queue_free())
	dlg.popup_centered()

func _start_loading(scene_path: String) -> void:
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo:
		lo.show_loading()

	for child in get_children():
		if child is Control:
			child.visible = false

	var tree: SceneTree = get_tree()
	if tree:
		await tree.process_frame
		tree.change_scene_to_file(scene_path)
