extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  LoadingOverlay.gd — Pantalla de carga estilo Manor Lords
##  Fondo artístico aleatorio + barra ornamental + tips
## ═══════════════════════════════════════════════════════════

const FONT_PATH: String = "res://assets/fonts/Cinzel.ttf"

const BG_PATHS: Array[String] = [
	"res://assets/ui/loading_bg_1.png",
	"res://assets/ui/loading_bg_2.png",
	"res://assets/ui/loading_bg_3.png",
]

const TIPS: Array[String] = [
	"Asigna leñadores para recolectar madera automáticamente.",
	"Los aldeanos necesitan casas para dormir en invierno.",
	"Los lobos atacan más de noche. ¡Cuidado!",
	"Construye un pozo para que los aldeanos beban agua.",
	"Presiona L para ver el registro de eventos.",
	"Presiona F5 para guardar y F9 para cargar.",
	"Los aldeanos hambrientos buscan comida en las pilas del suelo.",
	"Construye un almacén para aumentar la capacidad de recursos.",
	"Las granjas producen más durante el verano.",
	"Construye una torre de vigía para detectar lobos a distancia.",
	"Los ciervos huyen al detectar aldeanos cerca.",
	"Los caminos permiten a los aldeanos moverse más rápido.",
]

# Colores
const COLOR_TITLE: Color = Color(0.92, 0.88, 0.78, 1.0)
const COLOR_TEXT: Color = Color(0.80, 0.76, 0.65, 0.9)
const COLOR_TIP: Color = Color(0.70, 0.66, 0.55, 0.7)
const COLOR_BAR_BG: Color = Color(0.12, 0.10, 0.07, 0.8)
const COLOR_BAR_BORDER: Color = Color(0.55, 0.45, 0.22, 0.6)
const COLOR_BAR_FILL: Color = Color(0.72, 0.58, 0.20, 1.0)
const COLOR_BAR_GLOW: Color = Color(0.95, 0.80, 0.30, 0.4)

var _font: Font = null
var _bg_texture: TextureRect = null
var _bar_bg: Control = null
var _bar_fill: ColorRect = null
var _bar_glow: ColorRect = null
var _phase_lbl: Label = null
var _percent_lbl: Label = null
var _tip_lbl: Label = null
var _is_active: bool = false
var _bar_max_width: float = 460.0
var _shimmer_offset: float = 0.0
var _bar_tween: Tween = null

# Ornamentos decorativos
var _left_ornament: Label = null
var _right_ornament: Label = null


func _ready() -> void:
	layer = 100
	_load_font()
	_build_ui()
	visible = false


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH)


func _process(delta: float) -> void:
	if not _is_active:
		return
	# Animación sutil del brillo de la barra
	_shimmer_offset += delta * 1.5
	if _bar_glow and _bar_fill:
		var pulse: float = (sin(_shimmer_offset * 3.0) + 1.0) * 0.5
		_bar_glow.color = Color(
			COLOR_BAR_GLOW.r,
			COLOR_BAR_GLOW.g,
			COLOR_BAR_GLOW.b,
			0.15 + pulse * 0.35
		)
		_bar_glow.size.x = _bar_fill.size.x
		_bar_glow.position.x = _bar_fill.position.x


func show_loading() -> void:
	_is_active = true
	visible = true
	_shimmer_offset = 0.0
	_update_progress("Preparando mundo...", 0.0)
	_tip_lbl.text = "« %s »" % TIPS[randi() % TIPS.size()]
	# Fondo aleatorio
	_randomize_background()


func hide_loading() -> void:
	_is_active = false
	visible = false


func update_phase(phase_name: String, percent: float) -> void:
	"""Llamado por WorldGenerator3D durante la generación."""
	if not _is_active: return
	_update_progress(phase_name, percent)


func _update_progress(phase: String, percent: float) -> void:
	if _phase_lbl: _phase_lbl.text = phase
	if _percent_lbl: _percent_lbl.text = "%d%%" % int(percent * 100)
	if _bar_fill:
		var target_w: float = clampf(percent, 0.0, 1.0) * _bar_max_width
		# Cancelar tween anterior para evitar acumulación
		if _bar_tween and _bar_tween.is_valid():
			_bar_tween.kill()
		_bar_tween = create_tween()
		_bar_tween.set_ease(Tween.EASE_OUT)
		_bar_tween.set_trans(Tween.TRANS_CUBIC)
		_bar_tween.tween_property(_bar_fill, "size:x", target_w, 0.3)


func _randomize_background() -> void:
	if not _bg_texture: return
	var path: String = BG_PATHS[randi() % BG_PATHS.size()]
	if ResourceLoader.exists(path):
		_bg_texture.texture = load(path)


func _build_ui() -> void:
	# ══════════════════════════════════════════════
	# FONDO — Imagen artística a pantalla completa
	# ══════════════════════════════════════════════
	_bg_texture = TextureRect.new()
	_bg_texture.anchors_preset = Control.PRESET_FULL_RECT
	_bg_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_texture)

	# ══════════════════════════════════════════════
	# OVERLAY OSCURO — para legibilidad del texto
	# ══════════════════════════════════════════════
	var dark_overlay := ColorRect.new()
	dark_overlay.anchors_preset = Control.PRESET_FULL_RECT
	dark_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark_overlay.color = Color(0.0, 0.0, 0.0, 0.45)
	dark_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark_overlay)

	# Viñeta en bordes (más oscuro en los bordes)
	_add_edge_vignette()

	# ══════════════════════════════════════════════
	# CONTENIDO — centrado en la parte inferior
	# ══════════════════════════════════════════════
	var bottom_container := Control.new()
	bottom_container.anchors_preset = Control.PRESET_FULL_RECT
	bottom_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_container)

	# VBox principal centrado abajo
	var vbox := VBoxContainer.new()
	vbox.anchor_left = 0.5
	vbox.anchor_top = 1.0
	vbox.anchor_right = 0.5
	vbox.anchor_bottom = 1.0
	vbox.offset_left = -280
	vbox.offset_top = -200
	vbox.offset_right = 280
	vbox.offset_bottom = -30
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_container.add_child(vbox)

	# ── Fase actual ──
	_phase_lbl = Label.new()
	_phase_lbl.text = "Preparando mundo..."
	_phase_lbl.add_theme_font_size_override("font_size", 16)
	_phase_lbl.add_theme_color_override("font_color", COLOR_TEXT)
	if _font:
		_phase_lbl.add_theme_font_override("font", _font)
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_phase_lbl)

	# ── Barra de progreso ornamental ──
	var bar_container := Control.new()
	bar_container.custom_minimum_size = Vector2(500, 28)
	bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bar_container)

	# Ornamento izquierdo
	_left_ornament = Label.new()
	_left_ornament.text = "◆"
	_left_ornament.add_theme_font_size_override("font_size", 12)
	_left_ornament.add_theme_color_override("font_color", COLOR_BAR_BORDER)
	_left_ornament.position = Vector2(4, 5)
	_left_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_left_ornament)

	# Fondo de la barra
	_bar_bg = PanelContainer.new()
	_bar_bg.position = Vector2(20, 4)
	_bar_bg.size = Vector2(_bar_max_width + 8, 20)
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = COLOR_BAR_BG
	bar_style.set_corner_radius_all(2)
	bar_style.set_border_width_all(1)
	bar_style.border_color = COLOR_BAR_BORDER
	_bar_bg.add_theme_stylebox_override("panel", bar_style)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_bar_bg)

	# Relleno de la barra
	_bar_fill = ColorRect.new()
	_bar_fill.position = Vector2(4, 4)
	_bar_fill.size = Vector2(0, 12)
	_bar_fill.color = COLOR_BAR_FILL
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar_fill)

	# Brillo animado de la barra
	_bar_glow = ColorRect.new()
	_bar_glow.position = Vector2(4, 2)
	_bar_glow.size = Vector2(0, 4)
	_bar_glow.color = COLOR_BAR_GLOW
	_bar_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bg.add_child(_bar_glow)

	# Ornamento derecho
	_right_ornament = Label.new()
	_right_ornament.text = "◆"
	_right_ornament.add_theme_font_size_override("font_size", 12)
	_right_ornament.add_theme_color_override("font_color", COLOR_BAR_BORDER)
	_right_ornament.position = Vector2(_bar_max_width + 30, 5)
	_right_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_right_ornament)

	# Porcentaje
	_percent_lbl = Label.new()
	_percent_lbl.text = "0%"
	_percent_lbl.add_theme_font_size_override("font_size", 13)
	_percent_lbl.add_theme_color_override("font_color", COLOR_TEXT)
	if _font:
		_percent_lbl.add_theme_font_override("font", _font)
	_percent_lbl.position = Vector2(_bar_max_width + 46, 5)
	_percent_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_container.add_child(_percent_lbl)

	# ── Tip ──
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	_tip_lbl = Label.new()
	_tip_lbl.text = ""
	_tip_lbl.add_theme_font_size_override("font_size", 12)
	_tip_lbl.add_theme_color_override("font_color", COLOR_TIP)
	if _font:
		_tip_lbl.add_theme_font_override("font", _font)
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_tip_lbl)

	# ══════════════════════════════════════════════
	# TÍTULO arriba al centro
	# ══════════════════════════════════════════════
	var title_container := VBoxContainer.new()
	title_container.anchor_left = 0.5
	title_container.anchor_top = 0.0
	title_container.anchor_right = 0.5
	title_container.anchor_bottom = 0.0
	title_container.offset_left = -200
	title_container.offset_top = 40
	title_container.offset_right = 200
	title_container.offset_bottom = 140
	title_container.add_theme_constant_override("separation", 2)
	title_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_container.add_child(title_container)

	var title_lbl := Label.new()
	title_lbl.text = "MEDIEVAL VILLAGE"
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", COLOR_TITLE)
	if _font:
		title_lbl.add_theme_font_override("font", _font)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_container.add_child(title_lbl)

	# Línea decorativa
	var deco_container := CenterContainer.new()
	deco_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_container.add_child(deco_container)
	var deco_line := ColorRect.new()
	deco_line.custom_minimum_size = Vector2(120, 1)
	deco_line.color = Color(0.75, 0.65, 0.40, 0.4)
	deco_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco_container.add_child(deco_line)


func _add_edge_vignette() -> void:
	# Gradiente oscuro en la parte inferior para legibilidad de la barra
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.7))
	gradient.add_point(0.5, Color(0.0, 0.0, 0.0, 0.1))
	gradient.add_point(0.8, Color(0.0, 0.0, 0.0, 0.4))

	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = gradient
	grad_tex.width = 8
	grad_tex.height = 256
	grad_tex.fill = GradientTexture2D.FILL_LINEAR
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to = Vector2(0.0, 1.0)

	var tex_rect := TextureRect.new()
	tex_rect.texture = grad_tex
	tex_rect.anchors_preset = Control.PRESET_FULL_RECT
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex_rect)
