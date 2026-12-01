class_name ResourceMarker3D
extends Node3D

## Marcador de recurso con tamaño constante en pantalla (Estilo Manor Lords).
## v5: Diseño estático y sobrio. Fade basado en tamaño aparente.
## Tooltip 3D: El texto solo aparece suavemente al hacer hover.

signal marker_clicked(marker: ResourceMarker3D)
signal marker_hovered(marker: ResourceMarker3D, is_hovering: bool)

# ── Configuración ─────────────────────────────────────────────────────────────

const REF_DIST: float = 30.0
const BASE_PIXEL_SIZE: float = 0.0024  ## antes 0.004: tapaban el paisaje

## El ícono empieza a desvanecerse cuando mide menos de estos píxeles en pantalla
const FADE_START_PX: float = 32.0
## El ícono es invisible cuando mide menos de estos píxeles en pantalla
const FADE_END_PX: float = 14.0

const HOVER_BRIGHTNESS: float = 1.15
const HOVER_SCALE: float = 1.1
const HOVER_LERP_SPEED: float = 15.0

const QUALITY_SCALE: Array[float] = [0.0, 0.80, 1.0, 1.25]
const QUALITY_COLOR: Array[Color] = [
	Color.WHITE,
	Color(0.85, 0.85, 0.85, 1.0),   # Calidad 1: Ahora con Alfa 1.0 pleno
	Color(1.00, 1.00, 1.00, 1.0),   # Calidad 2: Blanco puro y sólido
	Color(1.10, 1.05, 0.70, 1.0),   # Calidad 3: Dorado HDR para que resalte
]

# ── Estado interno ────────────────────────────────────────────────────────────

var _sprite: Sprite3D = null
var _label: Label3D = null
var _camera: Camera3D = null
var _base_color: Color = Color.WHITE
var _base_pixel_size: float = BASE_PIXEL_SIZE
var _hover_t: float = 0.0
var _is_hovered: bool = false

# ── Factory ───────────────────────────────────────────────────────────────────

static func build(
		texture: Texture2D,
		quality: int,
		label_text: String,
		world_pos: Vector3,
		height_offset: float = 5.0
) -> ResourceMarker3D:
	var m := ResourceMarker3D.new()
	m._build_internal(texture, quality, label_text)
	m.position = world_pos + Vector3(0, height_offset, 0)
	return m

# ── Construcción interna ──────────────────────────────────────────────────────

func _build_internal(texture: Texture2D, quality: int, label_text: String) -> void:
	var q: int = clampi(quality, 1, 3)
	_base_pixel_size = BASE_PIXEL_SIZE * QUALITY_SCALE[q]
	_base_color = QUALITY_COLOR[q]

	_sprite = Sprite3D.new()
	_sprite.name = "Icon"
	_sprite.texture = texture
	_sprite.pixel_size = _base_pixel_size
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.no_depth_test = true
	_sprite.render_priority = 127
	_sprite.sorting_offset = 100.0
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.modulate = _base_color
	add_child(_sprite)

	if label_text.length() > 0:
		_label = Label3D.new()
		_label.name = "Quality"
		_label.text = label_text
		_label.font_size = 28
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.render_priority = 127
		_label.sorting_offset = 100.0
		_label.pixel_size = _base_pixel_size * 1.6
		_label.position = Vector3(0, -0.5, 0)
		# Iniciamos el texto transparente por defecto
		_label.modulate = Color(1, 1, 1, 0.0)
		_label.outline_size = 6
		_label.outline_modulate = Color(0, 0, 0, 0.7)
		add_child(_label)

# ── Update por frame ──────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not is_instance_valid(_camera):
		var vp := get_viewport()
		if not vp: return
		_camera = vp.get_camera_3d()
		if not _camera: return

	var dist: float = _camera.global_position.distance_to(global_position)
	if dist < 0.1:
		return

	# ── Frustum culling ───────────────────────────────────────────────────────
	if not _camera.is_position_in_frustum(global_position):
		if _sprite: _sprite.modulate.a = 0.0
		if _label: _label.modulate.a = 0.0
		return

	# ── Tamaño aparente en pantalla ───────────────────────────────────────────
	var apparent_px: float = _apparent_size_px(dist)

	var alpha_factor: float = smoothstep(FADE_END_PX, FADE_START_PX, apparent_px)
	if alpha_factor <= 0.01:
		if _sprite: _sprite.modulate.a = 0.0
		if _label: _label.modulate.a = 0.0
		return

	# ── Pixel size escalado con distancia (con tope) ──────────────────────────
	var scale_factor: float = minf(dist / REF_DIST, 1.8)
	var scaled_ps: float = _base_pixel_size * scale_factor

	# ── Hover interpolado ─────────────────────────────────────────────────────
	var target_hover: float = 1.0 if _is_hovered else 0.0
	_hover_t = move_toward(_hover_t, target_hover, delta * HOVER_LERP_SPEED)
	
	var final_scale: float = lerp(1.0, HOVER_SCALE, _hover_t)

	if _sprite:
		_sprite.pixel_size = scaled_ps * final_scale

		var hover_color := Color(
			minf(_base_color.r * HOVER_BRIGHTNESS, 1.5),
			minf(_base_color.g * HOVER_BRIGHTNESS, 1.5),
			minf(_base_color.b * HOVER_BRIGHTNESS, 1.5),
			_base_color.a
		)
		var current_color: Color = lerp(_base_color, hover_color, _hover_t)
		_sprite.modulate = Color(
			current_color.r,
			current_color.g,
			current_color.b,
			current_color.a * alpha_factor
		)

	# ── Tooltip Fade ──────────────────────────────────────────────────────────
	if _label:
		_label.pixel_size = scaled_ps * final_scale * 1.6
		# Multiplicamos la transparencia máxima deseada (0.92) por _hover_t
		# y también por alpha_factor para respetar el fade de distancia general.
		_label.modulate.a = 0.92 * _hover_t * alpha_factor

# ── Tamaño aparente en pantalla ───────────────────────────────────────────────

func _apparent_size_px(dist: float) -> float:
	if not is_instance_valid(_camera): return 0.0
	var vp := get_viewport()
	if not vp: return 0.0

	var vp_h: float = vp.get_visible_rect().size.y
	if vp_h <= 0.0: return 0.0

	var world_size: float = _base_pixel_size * REF_DIST
	if _sprite and _sprite.texture:
		world_size = _sprite.pixel_size * _sprite.texture.get_height()

	var fov_rad: float = deg_to_rad(_camera.fov)
	return (world_size / maxf(dist, 0.1)) * (vp_h * 0.5) / tan(fov_rad * 0.5)

# ── Input: hover y click ──────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_sprite):
		return

	if event is InputEventMouseMotion:
		_check_hover((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _hit_test(mb.position):
				marker_clicked.emit(self )
				get_viewport().set_input_as_handled()

func _check_hover(mouse_pos: Vector2) -> void:
	var hit := _hit_test(mouse_pos)
	if hit != _is_hovered:
		_is_hovered = hit
		marker_hovered.emit(self , _is_hovered)

func _hit_test(mouse_pos: Vector2) -> bool:
	if not is_instance_valid(_camera): return false
	var dist_3d: float = _camera.global_position.distance_to(global_position)
	var screen_pos: Vector2 = _camera.unproject_position(global_position)
	var hit_radius_px: float = _apparent_size_px(dist_3d) * 0.6
	return mouse_pos.distance_to(screen_pos) <= maxf(hit_radius_px, 12.0)

# ── API pública ───────────────────────────────────────────────────────────────

func set_texture(texture: Texture2D) -> void:
	if _sprite: _sprite.texture = texture

func set_hover(active: bool) -> void:
	_is_hovered = active
