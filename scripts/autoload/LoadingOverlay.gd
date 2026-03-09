extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  LoadingOverlay.gd — Autoload: pantalla de carga REAL
##  Persiste entre escenas. Escucha señales de WorldGenerator.
## ═══════════════════════════════════════════════════════════

var _bg: ColorRect = null
var _bar_fill: ColorRect = null
var _phase_lbl: Label = null
var _percent_lbl: Label = null
var _tip_lbl: Label = null
var _is_active: bool = false

const TIPS: Array[String] = [
	"💡 Asigna leñadores para recolectar madera automáticamente.",
	"💡 Los aldeanos necesitan casas para dormir en invierno.",
	"💡 Los lobos atacan más de noche. ¡Cuidado!",
	"💡 Construye un pozo para que los aldeanos beban agua.",
	"💡 Presiona L para ver el registro de eventos.",
	"💡 Presiona F5 para guardar y F9 para cargar.",
	"💡 Los aldeanos hambrientos buscan comida en las pilas del suelo.",
	"💡 Construye un almacén para aumentar la capacidad de recursos.",
]


func _ready() -> void:
	layer = 100 # Siempre encima de todo
	_build_ui()
	visible = false


func show_loading() -> void:
	_is_active = true
	visible = true
	_update_progress("Preparando...", 0.0)
	_tip_lbl.text = TIPS[randi() % TIPS.size()]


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
	if _bar_fill: _bar_fill.size.x = percent * 396.0


func _build_ui() -> void:
	# ── Fondo negro ──
	_bg = ColorRect.new()
	_bg.anchors_preset = Control.PRESET_FULL_RECT
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.03, 0.03, 0.05, 1.0)
	add_child(_bg)
	
	var center := CenterContainer.new()
	center.anchors_preset = Control.PRESET_FULL_RECT
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	vbox.custom_minimum_size = Vector2(500, 0)
	center.add_child(vbox)
	
	# Título
	var title := Label.new()
	title.text = "⚔️ Medieval Village"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	# Fase actual
	_phase_lbl = Label.new()
	_phase_lbl.text = "Preparando..."
	_phase_lbl.add_theme_font_size_override("font_size", 14)
	_phase_lbl.add_theme_color_override("font_color", Color(0.6, 0.55, 0.4))
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_phase_lbl)
	
	# Contenedor de barra
	var bar_hbox := HBoxContainer.new()
	bar_hbox.add_theme_constant_override("separation", 10)
	bar_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(bar_hbox)
	
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(400, 16)
	bar_bg.color = Color(0.08, 0.08, 0.06)
	bar_hbox.add_child(bar_bg)
	
	_bar_fill = ColorRect.new()
	_bar_fill.size = Vector2(0, 12)
	_bar_fill.position = Vector2(2, 2)
	_bar_fill.color = Color(0.7, 0.55, 0.2)
	bar_bg.add_child(_bar_fill)
	
	_percent_lbl = Label.new()
	_percent_lbl.text = "0%"
	_percent_lbl.add_theme_font_size_override("font_size", 13)
	_percent_lbl.add_theme_color_override("font_color", Color(0.7, 0.6, 0.35))
	_percent_lbl.custom_minimum_size.x = 40
	bar_hbox.add_child(_percent_lbl)
	
	# Tip
	_tip_lbl = Label.new()
	_tip_lbl.text = ""
	_tip_lbl.add_theme_font_size_override("font_size", 11)
	_tip_lbl.add_theme_color_override("font_color", Color(0.5, 0.48, 0.38))
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_tip_lbl)
