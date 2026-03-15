extends Node
## ═══════════════════════════════════════════════════════════
##  UITheme.gd — Sistema de Theme Global (Autoload)
##  Centraliza TODOS los estilos visuales de la UI
##  Evita StyleBoxFlat dispersos y garantiza consistencia
## ═══════════════════════════════════════════════════════════

# ── Paleta Medieval ──────────────────────────────────────
const GOLD := Color(0.85, 0.70, 0.25)
const GOLD_DIM := Color(0.45, 0.38, 0.18, 0.6)
const GOLD_BRIGHT := Color(0.95, 0.80, 0.30)
const PARCHMENT := Color(0.92, 0.87, 0.75)
const DARK_BG := Color(0.10, 0.09, 0.07, 0.85)
const DARK_BG_HOVER := Color(0.18, 0.15, 0.08, 0.95)
const DARK_BG_SOLID := Color(0.08, 0.07, 0.05, 0.95)
const RED_DANGER := Color(0.9, 0.2, 0.15)
const GREEN_OK := Color(0.2, 0.75, 0.3)
const BLUE_INFO := Color(0.3, 0.6, 0.9)
const ORANGE_WARN := Color(0.9, 0.6, 0.1)

# ── Tipografía ───────────────────────────────────────────
const FONT_SIZE_SMALL: int = 12
const FONT_SIZE_NORMAL: int = 14
const FONT_SIZE_LARGE: int = 18
const FONT_SIZE_TITLE: int = 22
const FONT_SIZE_HEADER: int = 28

# ── Estilos pre-creados (reutilizables, no GC) ──────────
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

# ── Godot Theme completo ─────────────────────────────────
var theme: Theme


func _ready() -> void:
	_create_styleboxes()
	_create_theme()


func _create_styleboxes() -> void:
	# ── Panel Normal (cards, paneles laterales) ──
	panel_normal = StyleBoxFlat.new()
	panel_normal.bg_color = DARK_BG
	panel_normal.set_corner_radius_all(8)
	panel_normal.set_border_width_all(2)
	panel_normal.border_color = GOLD_DIM
	panel_normal.shadow_color = Color(0, 0, 0, 0.4)
	panel_normal.shadow_size = 4
	panel_normal.shadow_offset = Vector2(0, 2)
	panel_normal.set_content_margin_all(12)
	
	# ── Panel Hover ──
	panel_hover = StyleBoxFlat.new()
	panel_hover.bg_color = DARK_BG_HOVER
	panel_hover.set_corner_radius_all(8)
	panel_hover.set_border_width_all(2)
	panel_hover.border_color = Color(0.85, 0.70, 0.25, 0.9)
	panel_hover.shadow_color = Color(0.6, 0.45, 0.1, 0.3)
	panel_hover.shadow_size = 8
	panel_hover.shadow_offset = Vector2(0, 0)
	panel_hover.set_content_margin_all(12)
	
	# ── Panel Popup (modales, alertas) ──
	panel_popup = StyleBoxFlat.new()
	panel_popup.bg_color = Color(0.06, 0.05, 0.04, 0.97)
	panel_popup.set_corner_radius_all(12)
	panel_popup.set_border_width_all(3)
	panel_popup.border_color = GOLD
	panel_popup.shadow_color = Color(0, 0, 0, 0.7)
	panel_popup.shadow_size = 16
	panel_popup.shadow_offset = Vector2(0, 4)
	panel_popup.set_content_margin_all(16)
	
	# ── Panel Tooltip ──
	panel_tooltip = StyleBoxFlat.new()
	panel_tooltip.bg_color = Color(0.05, 0.04, 0.03, 0.95)
	panel_tooltip.set_corner_radius_all(6)
	panel_tooltip.set_border_width_all(1)
	panel_tooltip.border_color = GOLD_DIM
	panel_tooltip.set_content_margin_all(8)
	
	# ── Panel Header (barra superior) ──
	panel_header = StyleBoxFlat.new()
	panel_header.bg_color = Color(0.08, 0.07, 0.05, 0.92)
	panel_header.set_corner_radius_all(0)
	panel_header.set_border_width_all(0)
	panel_header.border_width_bottom = 2
	panel_header.border_color = GOLD_DIM
	panel_header.set_content_margin_all(6)
	
	# ── Panel Danger ──
	panel_danger = StyleBoxFlat.new()
	panel_danger.bg_color = Color(0.25, 0.05, 0.05, 0.9)
	panel_danger.set_corner_radius_all(8)
	panel_danger.set_border_width_all(2)
	panel_danger.border_color = RED_DANGER
	panel_danger.set_content_margin_all(12)
	
	# ── Botón Normal ──
	button_normal = StyleBoxFlat.new()
	button_normal.bg_color = Color(0.15, 0.13, 0.08, 0.9)
	button_normal.set_corner_radius_all(6)
	button_normal.set_border_width_all(2)
	button_normal.border_color = GOLD_DIM
	button_normal.set_content_margin_all(8)
	
	# ── Botón Hover ──
	button_hover = StyleBoxFlat.new()
	button_hover.bg_color = Color(0.22, 0.18, 0.10, 0.95)
	button_hover.set_corner_radius_all(6)
	button_hover.set_border_width_all(2)
	button_hover.border_color = GOLD
	button_hover.shadow_color = Color(0.6, 0.45, 0.1, 0.2)
	button_hover.shadow_size = 4
	button_hover.set_content_margin_all(8)
	
	# ── Botón Pressed ──
	button_pressed = StyleBoxFlat.new()
	button_pressed.bg_color = Color(0.30, 0.25, 0.10, 0.95)
	button_pressed.set_corner_radius_all(6)
	button_pressed.set_border_width_all(2)
	button_pressed.border_color = GOLD_BRIGHT
	button_pressed.set_content_margin_all(8)
	
	# ── Botón Danger ──
	button_danger = StyleBoxFlat.new()
	button_danger.bg_color = Color(0.35, 0.08, 0.05, 0.9)
	button_danger.set_corner_radius_all(6)
	button_danger.set_border_width_all(2)
	button_danger.border_color = RED_DANGER
	button_danger.set_content_margin_all(8)
	
	# ── Bar BG ──
	bar_bg = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.1, 0.1, 0.1, 0.5)
	bar_bg.set_corner_radius_all(4)
	
	# ── Separator ──
	separator = StyleBoxFlat.new()
	separator.bg_color = GOLD_DIM
	separator.set_content_margin_all(0)
	separator.content_margin_top = 1
	separator.content_margin_bottom = 1


func _create_theme() -> void:
	"""Crear Theme de Godot completo para aplicar a toda la UI."""
	theme = Theme.new()
	
	# ── PanelContainer ──
	theme.set_stylebox("panel", "PanelContainer", panel_normal)
	
	# ── Button ──
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("hover", "Button", button_hover)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("focus", "Button", button_hover)
	theme.set_color("font_color", "Button", PARCHMENT)
	theme.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_font_size("font_size", "Button", FONT_SIZE_NORMAL)
	
	# ── Label ──
	theme.set_color("font_color", "Label", PARCHMENT)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
	theme.set_font_size("font_size", "Label", FONT_SIZE_NORMAL)
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)
	
	# ── ScrollContainer ──
	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	
	# ── TooltipPanel ──
	theme.set_stylebox("panel", "TooltipPanel", panel_tooltip)
	
	# ── HSeparator ──
	theme.set_stylebox("separator", "HSeparator", separator)
	theme.set_constant("separation", "HSeparator", 4)


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA — Helpers para crear UI consistente
## ═══════════════════════════════════════════════════════════

func make_label(text: String, size: int = FONT_SIZE_NORMAL, color: Color = PARCHMENT) -> Label:
	"""Crear un Label con estilo medieval consistente."""
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	return lbl

func make_panel(style: StyleBoxFlat = panel_normal) -> PanelContainer:
	"""Crear un PanelContainer con estilo consistente."""
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	return p

func make_button(text: String, callable: Callable = Callable()) -> Button:
	"""Crear un Button medieval."""
	var btn := Button.new()
	btn.text = text
	btn.add_theme_stylebox_override("normal", button_normal)
	btn.add_theme_stylebox_override("hover", button_hover)
	btn.add_theme_stylebox_override("pressed", button_pressed)
	btn.add_theme_color_override("font_color", PARCHMENT)
	btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	btn.add_theme_font_size_override("font_size", FONT_SIZE_NORMAL)
	if callable.is_valid():
		btn.pressed.connect(callable)
	return btn

func make_progress_bar(fill_color: Color, bg_color: Color = Color(0.1, 0.1, 0.1, 0.5)) -> ProgressBar:
	"""Crear una ProgressBar medieval."""
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	
	return bar

func get_notif_color(type: String) -> Color:
	"""Color por tipo de notificación."""
	match type:
		"warning": return ORANGE_WARN
		"danger", "error": return RED_DANGER
		"success": return GREEN_OK
		"info": return BLUE_INFO
		_: return PARCHMENT
