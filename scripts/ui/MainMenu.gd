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

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.04, 0.92)
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.border_color = Color(0.55, 0.45, 0.25, 0.4)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 12
	_load_panel.add_theme_stylebox_override("panel", style)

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

	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.35, 0.20, 0.4))
	vbox.add_child(sep)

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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.04, 0.92)
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.border_color = Color(0.55, 0.45, 0.25, 0.4)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 22
	style.content_margin_bottom = 18
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 12
	_credits_panel.add_theme_stylebox_override("panel", style)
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

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.04, 0.92)
	style.set_corner_radius_all(4)
	style.set_border_width_all(1)
	style.border_color = Color(0.55, 0.45, 0.25, 0.4)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 12
	_options_panel.add_theme_stylebox_override("panel", style)

	var scroll := ScrollContainer.new()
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
	gfx_title.text = "⚙  GRÁFICOS"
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

		var normal_s := StyleBoxFlat.new()
		normal_s.bg_color = Color(0.08, 0.08, 0.06, 0.6)
		normal_s.set_corner_radius_all(3)
		normal_s.set_border_width_all(1)
		normal_s.border_color = Color(0.3, 0.28, 0.18, 0.4)
		normal_s.content_margin_left = 6
		normal_s.content_margin_right = 6
		pbtn.add_theme_stylebox_override("normal", normal_s)
		pbtn.add_theme_color_override("font_color", COLOR_OPTION)

		var pressed_s := normal_s.duplicate()
		pressed_s.bg_color = Color(0.25, 0.20, 0.10, 0.8)
		pressed_s.border_color = Color(0.65, 0.55, 0.25, 0.7)
		pbtn.add_theme_stylebox_override("pressed", pressed_s)
		pbtn.add_theme_color_override("font_pressed_color", COLOR_HOVER)

		var hover_s := normal_s.duplicate()
		hover_s.bg_color = Color(0.14, 0.12, 0.08, 0.7)
		hover_s.border_color = Color(0.5, 0.42, 0.22, 0.5)
		pbtn.add_theme_stylebox_override("hover", hover_s)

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
	shadow_option.custom_minimum_size.x = 140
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
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.35, 0.20, 0.4))
	parent.add_child(sep)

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
	slider.custom_minimum_size.x = 200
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

func _on_new_game() -> void:
	var gm := get_node_or_null("/root/GameManager3D")
	if gm and gm.has_method("reset_for_new_game"):
		gm.reset_for_new_game()
	_start_loading(GAME_SCENE)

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

func _refresh_load_slots() -> void:
	for child in _load_slots_container.get_children():
		child.queue_free()

	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if not sm: return

	var slots: Array = sm.get_slots()
	for slot_info in slots:
		var is_empty: bool = slot_info.has("empty") and slot_info["empty"]
		var slot_idx: int = slot_info["slot"]
		var slot_label: String = "Auto" if slot_idx == 0 else ("Rápido" if slot_idx == 5 else str(slot_idx))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		_load_slots_container.add_child(hbox)

		var slot_btn := Button.new()
		if is_empty:
			slot_btn.text = "  Slot %s — Vacío" % slot_label
			slot_btn.disabled = true
		else:
			var season_str: String = slot_info.get("season", "")
			var hour_str: String = "%02d:00" % slot_info.get("hour", 0)
			slot_btn.text = " [%s] Día %d  %s %s | Pop. %d | %s" % [
				slot_label,
				slot_info["day"],
				season_str,
				hour_str,
				slot_info["population"],
				slot_info["date"].substr(0, 10),
			]

		slot_btn.custom_minimum_size = Vector2(400, 36)
		slot_btn.add_theme_font_size_override("font_size", 12)
		if _font:
			slot_btn.add_theme_font_override("font", _font)

		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.10, 0.09, 0.07, 0.7) if not is_empty else Color(0.06, 0.06, 0.06, 0.4)
		slot_style.set_corner_radius_all(3)
		slot_style.set_border_width_all(1)
		slot_style.border_color = Color(0.4, 0.35, 0.20, 0.4)
		slot_style.content_margin_left = 10
		slot_style.content_margin_right = 10
		slot_btn.add_theme_stylebox_override("normal", slot_style)

		if not is_empty:
			slot_btn.add_theme_color_override("font_color", COLOR_OPTION)
			slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			slot_btn.pressed.connect(_on_slot_selected.bind(slot_idx))

			var hover_s := slot_style.duplicate()
			hover_s.bg_color = Color(0.16, 0.14, 0.10, 0.85)
			hover_s.border_color = Color(0.65, 0.55, 0.25, 0.7)
			slot_btn.add_theme_stylebox_override("hover", hover_s)
		else:
			slot_btn.add_theme_color_override("font_color", Color(0.4, 0.38, 0.32))

		hbox.add_child(slot_btn)

		if not is_empty:
			var del_btn := Button.new()
			del_btn.text = "✕"
			del_btn.custom_minimum_size = Vector2(36, 36)
			del_btn.add_theme_font_size_override("font_size", 14)
			del_btn.tooltip_text = "Borrar slot %s" % slot_label
			del_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

			var del_style := StyleBoxFlat.new()
			del_style.bg_color = Color(0.12, 0.04, 0.04, 0.7)
			del_style.set_corner_radius_all(3)
			del_style.set_border_width_all(1)
			del_style.border_color = Color(0.5, 0.2, 0.15, 0.5)
			del_btn.add_theme_stylebox_override("normal", del_style)
			del_btn.add_theme_color_override("font_color", Color(0.85, 0.35, 0.25))

			del_btn.pressed.connect(_on_delete_slot.bind(slot_idx))
			hbox.add_child(del_btn)

func _on_slot_selected(slot_idx: int) -> void:
	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if sm:
		sm.queue_load_after_scene(slot_idx)
	_start_loading(GAME_SCENE)

## Borrar una partida pide confirmación: no hay papelera ni copia (antes un clic en
## la ✕ la borraba sin más).
func _on_delete_slot(slot_idx: int) -> void:
	var sm = (get_node_or_null("/root/Services").save_manager if get_node_or_null("/root/Services") else get_node_or_null("/root/SaveManager"))
	if sm == null: return
	var detail := ""
	for info in sm.get_slots():
		if int(info.get("slot", -1)) == slot_idx and not info.get("empty", false):
			detail = "\nDía %d · población %d · %s" % [int(info.get("day", 0)), int(info.get("population", 0)), String(info.get("date", "")).substr(0, 10)]
	var label: String = "Auto" if slot_idx == 0 else ("Rápido" if slot_idx == 5 else str(slot_idx))
	var dlg := ConfirmationDialog.new()
	dlg.title = "Borrar partida"
	dlg.dialog_text = "¿Borrar la partida del slot %s?%s\n\nNo se puede deshacer." % [label, detail]
	dlg.ok_button_text = "Borrar"
	dlg.cancel_button_text = "Cancelar"
	# Mismo estilo que los paneles del menú (fondo oscuro, borde dorado)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.04, 0.05, 0.97)
	st.set_border_width_all(1)
	st.border_color = Color(0.55, 0.45, 0.25, 0.6)
	st.set_content_margin_all(14)
	dlg.add_theme_stylebox_override("panel", st)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.07, 0.06, 0.05, 1.0)
	frame.set_border_width_all(1)
	frame.border_color = Color(0.55, 0.45, 0.25, 0.6)
	frame.expand_margin_top = 28
	dlg.add_theme_stylebox_override("embedded_border", frame)
	dlg.add_theme_color_override("title_color", COLOR_TITLE)
	add_child(dlg)
	dlg.get_label().add_theme_color_override("font_color", COLOR_OPTION)
	for b in [dlg.get_ok_button(), dlg.get_cancel_button()]:
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.10, 0.09, 0.07, 0.9)
		bs.set_border_width_all(1)
		bs.border_color = Color(0.55, 0.45, 0.25, 0.5)
		bs.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", bs)
		var bh := bs.duplicate()
		bh.border_color = Color(0.85, 0.7, 0.35, 0.9)
		b.add_theme_stylebox_override("hover", bh)
		b.add_theme_color_override("font_color", COLOR_OPTION)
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
