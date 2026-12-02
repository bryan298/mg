extends Node

const GOLD := Color(0.85, 0.75, 0.45)
const GOLD_DIM := Color(0.60, 0.50, 0.30, 0.6)
const GOLD_ACCENT := Color(0.95, 0.85, 0.55)
const PARCHMENT := Color(0.92, 0.90, 0.85) # Más blanco roto/grisáceo
const TEXT_MUTED := Color(0.75, 0.72, 0.68)
const DARK_BG := Color(0.06, 0.06, 0.07, 0.85) # Muy oscuro, toque azulado/negro
const DARK_BG_HOVER := Color(0.12, 0.12, 0.13, 0.90)
const DARK_BG_SOLID := Color(0.04, 0.04, 0.05, 0.98)
const RED_DANGER := Color(0.8, 0.25, 0.2)
const GREEN_OK := Color(0.25, 0.7, 0.35)
const BLUE_INFO := Color(0.35, 0.6, 0.85)
const ORANGE_WARN := Color(0.85, 0.6, 0.2)
const BG_TRANSPARENT := Color(0, 0, 0, 0.5)

const FONT_SIZE_SMALL: int = 12
const FONT_SIZE_NORMAL: int = 14
const FONT_SIZE_LARGE: int = 18
const FONT_SIZE_TITLE: int = 22
const FONT_SIZE_HEADER: int = 28

var panel_normal: StyleBoxFlat
var panel_hover: StyleBoxFlat
var panel_popup: StyleBoxFlat
var panel_tooltip: StyleBoxFlat
var panel_header: StyleBoxFlat
var panel_danger: StyleBoxFlat
var button_normal: StyleBoxFlat
var button_hover: StyleBoxFlat
var button_pressed: StyleBoxFlat
var button_danger: StyleBoxFlat
var bar_bg: StyleBoxFlat
var separator: StyleBoxFlat

var theme: Theme

func _ready() -> void:
	_create_styleboxes()
	_create_theme()
	_apply_salmar_style()
	# El tema va a la ventana raíz: todo control sin estilo propio lo hereda (menú,
	# HUD, diálogos, carteles). Antes solo lo recibía el primer hijo del HUD y lo
	# demás caía en el gris de Godot.
	get_tree().root.theme = theme

## Madera, bronce y pergamino (UIStyle) para todo lo que no trae estilo propio:
## botones, paneles, separadores, barras, casillas, deslizadores, barras de
## desplazamiento y los carteles de ayuda (tooltips), que pasan a ser tiras de
## pergamino escritas en tinta, como en Farthest Frontier.
func _apply_salmar_style() -> void:
	theme.set_stylebox("normal", "Button", UIStyle.wood_button("normal"))
	theme.set_stylebox("hover", "Button", UIStyle.wood_button("hover"))
	theme.set_stylebox("pressed", "Button", UIStyle.wood_button("pressed"))
	theme.set_stylebox("hover_pressed", "Button", UIStyle.wood_button("pressed"))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	var dis := UIStyle.wood_button("normal").duplicate()
	if dis is StyleBoxTexture: (dis as StyleBoxTexture).modulate_color = Color(0.6, 0.6, 0.6, 0.7)
	theme.set_stylebox("disabled", "Button", dis)
	theme.set_color("font_color", "Button", Color(0.93, 0.86, 0.68))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.92, 0.70))
	theme.set_color("font_pressed_color", "Button", Color(1.0, 0.80, 0.45))
	theme.set_color("font_disabled_color", "Button", Color(0.62, 0.56, 0.46))
	for t in ["OptionButton", "MenuButton"]:
		for st in ["normal", "hover", "pressed"]:
			theme.set_stylebox(st, t, UIStyle.wood_button(st))
	theme.set_stylebox("panel", "PanelContainer", UIStyle.section_box(4))
	theme.set_stylebox("panel", "Panel", UIStyle.section_box(0))
	theme.set_stylebox("panel", "PopupPanel", UIStyle.wood_panel(0))
	theme.set_stylebox("panel", "PopupMenu", UIStyle.wood_panel(-8))
	theme.set_color("font_color", "PopupMenu", Color(0.93, 0.86, 0.68))
	theme.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.92, 0.70))
	theme.set_stylebox("hover", "PopupMenu", UIStyle.wood_button("hover"))
	var line := StyleBoxLine.new()
	line.color = Color(0.62, 0.46, 0.24, 0.55)
	line.thickness = 1
	theme.set_stylebox("separator", "HSeparator", line)
	var vline := StyleBoxLine.new()
	vline.color = line.color
	vline.vertical = true
	theme.set_stylebox("separator", "VSeparator", vline)
	# Barras de progreso: canal hundido y relleno de bronce.
	theme.set_stylebox("background", "ProgressBar", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.62, 0.47, 0.25)
	fill.set_corner_radius_all(1)
	theme.set_stylebox("fill", "ProgressBar", fill)
	theme.set_color("font_color", "ProgressBar", Color(1.0, 0.96, 0.86))
	# Casillas y llaves de bronce.
	for t in ["CheckBox", "CheckButton"]:
		theme.set_icon("checked", t, UIStyle._check_tex(true))
		theme.set_icon("unchecked", t, UIStyle._check_tex(false))
		theme.set_icon("checked_disabled", t, UIStyle._check_tex(true))
		theme.set_icon("unchecked_disabled", t, UIStyle._check_tex(false))
		theme.set_stylebox("focus", t, StyleBoxEmpty.new())
		theme.set_color("font_color", t, Color(0.90, 0.83, 0.66))
	# Deslizadores y barras de desplazamiento.
	var sl := HSlider.new()
	UIStyle.style_slider(sl)
	for item in ["slider", "grabber_area", "grabber_area_highlight"]:
		theme.set_stylebox(item, "HSlider", sl.get_theme_stylebox(item))
	theme.set_icon("grabber", "HSlider", UIStyle._knob_tex())
	theme.set_icon("grabber_highlight", "HSlider", UIStyle._knob_tex())
	sl.free()
	var sc := ScrollContainer.new()
	UIStyle.style_scroll(sc)
	for bar_t in ["VScrollBar", "HScrollBar"]:
		var bar: ScrollBar = sc.get_v_scroll_bar() if bar_t == "VScrollBar" else sc.get_h_scroll_bar()
		for item in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(item, bar_t, bar.get_theme_stylebox(item))
	sc.free()
	# Carteles de ayuda: tira de pergamino escrita en tinta.
	theme.set_stylebox("panel", "TooltipPanel", UIStyle.slip())
	theme.set_color("font_color", "TooltipLabel", UIStyle.INK)
	theme.set_color("font_shadow_color", "TooltipLabel", Color(0, 0, 0, 0))
	theme.set_font_size("font_size", "TooltipLabel", 12)
	# Ventanas (los diálogos de confirmar) en madera.
	theme.set_stylebox("panel", "AcceptDialog", UIStyle.wood_panel(2))
	theme.set_stylebox("embedded_border", "Window", UIStyle.wood_panel(-4))
	theme.set_color("title_color", "Window", UIStyle.GOLD)

func _create_styleboxes() -> void:
	# Panel general: Muy minimalista, fondo oscuro casi negro traslúcido, borde superior sutil
	panel_normal = StyleBoxFlat.new()
	panel_normal.bg_color = DARK_BG
	panel_normal.set_corner_radius_all(2) # Bordes casi rectos
	panel_normal.set_border_width_all(0)
	panel_normal.border_width_top = 1
	panel_normal.border_color = Color(1, 1, 1, 0.1)
	panel_normal.shadow_color = Color(0, 0, 0, 0.5)
	panel_normal.shadow_size = 8
	panel_normal.set_content_margin_all(16)
	
	panel_hover = StyleBoxFlat.new()
	panel_hover.bg_color = DARK_BG_HOVER
	panel_hover.set_corner_radius_all(2)
	panel_hover.set_border_width_all(0)
	panel_hover.border_width_top = 1
	panel_hover.border_color = GOLD_DIM
	panel_hover.set_content_margin_all(16)
	
	# Popups (ej. menú de construcción, pausa): Oscuro sólido, sin bordes toscos, sombra amplia
	panel_popup = StyleBoxFlat.new()
	panel_popup.bg_color = DARK_BG_SOLID
	panel_popup.set_corner_radius_all(4)
	panel_popup.set_border_width_all(1)
	panel_popup.border_color = Color(0.2, 0.2, 0.22, 0.8)
	panel_popup.shadow_color = Color(0, 0, 0, 0.8)
	panel_popup.shadow_size = 24
	panel_popup.shadow_offset = Vector2(0, 8)
	panel_popup.set_content_margin_all(20)
	
	# Tooltips: Fondo oscuro total, texto contrastante, compacto
	panel_tooltip = StyleBoxFlat.new()
	panel_tooltip.bg_color = Color(0.02, 0.02, 0.02, 0.95)
	panel_tooltip.set_corner_radius_all(2)
	panel_tooltip.set_border_width_all(1)
	panel_tooltip.border_color = Color(0.3, 0.3, 0.3, 0.5)
	panel_tooltip.set_content_margin_all(8)
	
	# Headers (títulos de paneles): Línea dorada sutil abajo
	panel_header = StyleBoxFlat.new()
	panel_header.bg_color = Color(0, 0, 0, 0)
	panel_header.set_border_width_all(0)
	panel_header.border_width_bottom = 1
	panel_header.border_color = GOLD_DIM
	panel_header.set_content_margin_all(4)
	panel_header.content_margin_bottom = 8
	
	panel_danger = StyleBoxFlat.new()
	panel_danger.bg_color = Color(0.2, 0.05, 0.05, 0.8)
	panel_danger.set_corner_radius_all(2)
	panel_danger.set_border_width_all(1)
	panel_danger.border_color = Color(RED_DANGER, 0.5)
	panel_danger.set_content_margin_all(16)
	
	# Botones: Estilo Manor Lords (Fondo transparente/muy sutil, se ilumina claro al hover)
	button_normal = StyleBoxFlat.new()
	button_normal.bg_color = Color(1, 1, 1, 0.03) # Casi invisible
	button_normal.set_corner_radius_all(2)
	button_normal.set_border_width_all(1)
	button_normal.border_color = Color(1, 1, 1, 0.1)
	button_normal.set_content_margin_all(10)
	
	button_hover = StyleBoxFlat.new()
	button_hover.bg_color = Color(1, 1, 1, 0.1)
	button_hover.set_corner_radius_all(2)
	button_hover.set_border_width_all(1)
	button_hover.border_color = GOLD
	button_hover.set_content_margin_all(10)
	
	button_pressed = StyleBoxFlat.new()
	button_pressed.bg_color = Color(0, 0, 0, 0.3)
	button_pressed.set_corner_radius_all(2)
	button_pressed.set_border_width_all(1)
	button_pressed.border_color = GOLD_ACCENT
	button_pressed.set_content_margin_all(10)
	
	button_danger = button_normal.duplicate()
	button_danger.border_color = Color(RED_DANGER, 0.5)
	
	bar_bg = StyleBoxFlat.new()
	bar_bg.bg_color = BG_TRANSPARENT
	bar_bg.set_corner_radius_all(0)
	
	separator = StyleBoxFlat.new()
	separator.bg_color = Color(1, 1, 1, 0.1)
	separator.set_content_margin_all(0)
	separator.content_margin_top = 1
	separator.content_margin_bottom = 1

func _create_theme() -> void:
	"""Crear Theme de Godot completo para aplicar a toda la UI."""
	theme = Theme.new()
	
	theme.set_stylebox("panel", "PanelContainer", panel_normal)
	
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("hover", "Button", button_hover)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("focus", "Button", button_hover)
	
	theme.set_color("font_color", "Button", PARCHMENT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD_ACCENT)
	theme.set_font_size("font_size", "Button", FONT_SIZE_NORMAL)
	
	theme.set_color("font_color", "Label", PARCHMENT)
	# Sombra muy sutil para asegurar lectura sin oscurecer
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.8))
	theme.set_font_size("font_size", "Label", FONT_SIZE_NORMAL)
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_constant("shadow_outline_size", "Label", 2)
	
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	
	theme.set_stylebox("panel", "TooltipPanel", panel_tooltip)
	
	theme.set_stylebox("separator", "HSeparator", separator)
	theme.set_constant("separation", "HSeparator", 12)

func make_label(text: String, size: int = FONT_SIZE_NORMAL, color: Color = PARCHMENT) -> Label:
	"""Crear un Label con estilo elegante sutil."""
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.add_theme_constant_override("shadow_outline_size", 2)
	return lbl

func make_panel(style: StyleBoxFlat = panel_normal) -> PanelContainer:
	"""Crear un PanelContainer con estilo de fondo negro traslúcido."""
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	return p

func make_button(text: String, callable: Callable = Callable()) -> Button:
	"""Crear un Button minimalista."""
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal", button_normal)
	btn.add_theme_stylebox_override("hover", button_hover)
	btn.add_theme_stylebox_override("pressed", button_pressed)
	btn.add_theme_color_override("font_color", PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", GOLD_ACCENT)
	btn.add_theme_font_size_override("font_size", FONT_SIZE_NORMAL)
	if callable.is_valid():
		btn.pressed.connect(callable)
	return btn

func make_progress_bar(fill_color: Color, bg_color: Color = BG_TRANSPARENT) -> ProgressBar:
	"""Crear una ProgressBar delgada y moderna."""
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8 # Más delgada
	
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_corner_radius_all(1)
	bg.set_border_width_all(1)
	bg.border_color = Color(1, 1, 1, 0.1)
	bar.add_theme_stylebox_override("background", bg)
	
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("fill", fill)
	
	return bar

func get_notif_color(type: String) -> Color:
	"""Color por tipo de notificación, versión más apagada/elegante."""
	match type:
		"warning": return ORANGE_WARN
		"danger", "error": return RED_DANGER
		"success": return GREEN_OK
		"info": return TEXT_MUTED
		_: return PARCHMENT
