class_name HUDNotifications
## ═══════════════════════════════════════════════════════════
##  HUDNotifications.gd — Sistema de notificaciones extraído de HUD3D
##  Maneja: creación, estilos, animaciones y expiración de notificaciones
## ═══════════════════════════════════════════════════════════

var _hud: CanvasLayer
var _container: VBoxContainer

const MAX_VISIBLE: int = 8
const DEFAULT_EXPIRE: float = 6.0
const DANGER_EXPIRE: float = 12.0

## Colores pre-definidos para cada tipo (evita alocaciones repetidas)
const BG_COLORS: Dictionary = {
	"success": Color(0.08, 0.22, 0.08, 0.92),
	"danger": Color(0.28, 0.06, 0.06, 0.92),
	"warning": Color(0.28, 0.22, 0.04, 0.92),
	"info": Color(0.08, 0.08, 0.14, 0.92),
}

const BORDER_COLORS: Dictionary = {
	"success": Color(0.2, 0.8, 0.2),
	"danger": Color(0.9, 0.2, 0.2),
	"warning": Color(0.9, 0.6, 0.1),
	"info": Color(0.4, 0.5, 0.8),
}


func _init(hud: CanvasLayer, container: VBoxContainer) -> void:
	_hud = hud
	_container = container


func show_notification(message: String, type: String) -> void:
	"""Crear y mostrar una notificación con animación."""
	var panel := PanelContainer.new()
	var style := _create_style(type)
	panel.add_theme_stylebox_override("panel", style)
	
	var lbl := Label.new()
	lbl.text = message
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.85))
	panel.add_child(lbl)
	
	var expire_time: float = DANGER_EXPIRE if type == "danger" else DEFAULT_EXPIRE
	panel.set_meta("expire_time", Time.get_ticks_msec() + int(expire_time * 1000))
	_container.add_child(panel)
	
	# Animación de entrada
	panel.modulate.a = 0.0
	panel.position.x = 20.0
	var tween = _hud.create_tween().set_parallel(true).set_trans(Tween.TRANS_SPRING)
	tween.tween_property(panel, "modulate:a", 1.0, 0.3)
	tween.tween_property(panel, "position:x", 0.0, 0.4)
	
	# Controlar exceso
	_trim_old()


func process_expirations() -> void:
	"""Llamar desde _process del HUD para limpiar notificaciones expiradas."""
	var msec: int = Time.get_ticks_msec()
	for child in _container.get_children():
		if child.has_meta("expire_time") and msec > child.get_meta("expire_time"):
			if not child.has_meta("fading"):
				child.set_meta("fading", true)
				var tween = _hud.create_tween()
				tween.tween_property(child, "modulate:a", 0.0, 0.5)
				tween.tween_callback(child.queue_free)


func _create_style(type: String) -> StyleBoxFlat:
	"""Crear StyleBox para un tipo de notificación."""
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(6)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.bg_color = BG_COLORS.get(type, BG_COLORS["info"])
	style.shadow_color = Color(0, 0, 0, 0.3)
	style.shadow_size = 4
	style.border_width_left = 4
	style.border_color = BORDER_COLORS.get(type, BORDER_COLORS["info"])
	return style


func _trim_old() -> void:
	"""Remover notificaciones antiguas si hay demasiadas."""
	while _container.get_child_count() > MAX_VISIBLE:
		var old = _container.get_child(0)
		_container.remove_child(old)
		old.queue_free()
