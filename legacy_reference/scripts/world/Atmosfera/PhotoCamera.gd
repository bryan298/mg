extends Node3D

## ═══════════════════════════════════════════════════════════
##  PhotoCamera — Cámara de referencia para comparar el juego
##
##  F7  → Activar / desactivar modo foto
##  F10 → Capturar screenshot (cuando modo foto está activo)
##  R   → Resetear al ángulo exacto de la imagen de referencia
##
##  Ángulo de referencia: vista aérea isométrica lateral
##  (igual que la imagen de isla low-poly)
##
##  Controles en modo foto:
##    WASD    → Mover cámara
##    Q / E   → Subir / bajar
##    Shift   → Velocidad x3
##    Clic derecho + arrastrar → Rotar
##    Scroll  → Zoom
## ═══════════════════════════════════════════════════════════

# ── Ángulo exacto de la imagen de referencia ─────────────────
# La imagen muestra: vista desde arriba-lateral ~45° down, ~30° de lado
const REF_PITCH : float = -42.0   # grados X: inclinación hacia abajo
const REF_YAW   : float = 225.0   # grados Y: rotación lateral
const REF_FOV   : float = 52.0    # campo de visión (más angosto = más "dron")
const REF_HEIGHT_OFFSET : float = 120.0  # altura sobre el centro de la isla
const REF_DIST  : float = 80.0    # distancia horizontal desde el centro

# ── Configuración ─────────────────────────────────────────────
const MOVE_SPEED  : float = 35.0
const MOUSE_SENS  : float = 0.18
const ZOOM_SPEED  : float = 5.0
const MIN_FOV     : float = 20.0
const MAX_FOV     : float = 90.0
const SCREENSHOTS_DIR : String = "user://screenshots"

# ── Estado ────────────────────────────────────────────────────
var _photo_cam   : Camera3D
var _original_cam: Camera3D
var _active      : bool = false
var _mouse_captured : bool = false
var _yaw   : float = REF_YAW
var _pitch : float = REF_PITCH

# ── UI Overlay ────────────────────────────────────────────────
var _overlay     : CanvasLayer
var _status_label: Label
var _hint_label  : Label
var _flash_rect  : ColorRect
var _flash_timer : float = 0.0

# ══════════════════════════════════════════════════════════════
#  Init
# ══════════════════════════════════════════════════════════════

func _ready() -> void:
	_create_photo_camera()
	_create_ui()
	_reset_to_reference_angle()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOTS_DIR))

func _create_photo_camera() -> void:
	_photo_cam = Camera3D.new()
	_photo_cam.name = "PhotoCam"
	_photo_cam.fov   = REF_FOV
	_photo_cam.near  = 0.5
	_photo_cam.far   = 2000.0
	add_child(_photo_cam)

func _create_ui() -> void:
	_overlay = CanvasLayer.new()
	_overlay.name = "PhotoOverlay"
	_overlay.visible = false
	add_child(_overlay)

	# ── Panel superior ──────────────────────────────────────────
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(12, 12)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.72)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Título
	var title := Label.new()
	title.text = "📸  MODO FOTO"
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	# Separador
	var sep := HSeparator.new()
	var sep_style := StyleBoxFlat.new()
	sep_style.bg_color = Color(1.0, 1.0, 1.0, 0.2)
	sep.add_theme_stylebox_override("separator", sep_style)
	sep.custom_minimum_size.y = 1
	vbox.add_child(sep)

	# Status
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.add_theme_color_override("font_color", Color(0.8, 1.0, 0.8))
	_status_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_status_label)

	# Hints
	_hint_label = Label.new()
	_hint_label.text = (
		"WASD → Mover   |   Q/E → Subir/Bajar\n" +
		"Click Der + Arrastrar → Rotar\n" +
		"Scroll → Zoom   |   Shift → Rápido\n" +
		"R → Ángulo de referencia\n" +
		"F10 → 📷 Capturar foto   |   F7 → Salir"
	)
	_hint_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_hint_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_hint_label)

	# ── Flash de captura ──────────────────────────────────────────
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_flash_rect)

# ══════════════════════════════════════════════════════════════
#  Posición de referencia (igual ángulo que la imagen)
# ══════════════════════════════════════════════════════════════

func _reset_to_reference_angle() -> void:
	var world = get_tree().get_first_node_in_group("world")
	var island_center := Vector3(350.0, 0.0, 350.0)  # default center
	if world and world.has_method("get_center"):
		island_center = world.get_center()
		island_center.y = 0.0

	_yaw   = REF_YAW
	_pitch = REF_PITCH

	# Calcula posición: ángulo REF_YAW, alejado REF_DIST en horizontal, a REF_HEIGHT_OFFSET arriba
	var yaw_rad := deg_to_rad(REF_YAW)
	var offset := Vector3(sin(yaw_rad) * REF_DIST, REF_HEIGHT_OFFSET, cos(yaw_rad) * REF_DIST)
	_photo_cam.global_position = island_center + offset
	_photo_cam.rotation_degrees = Vector3(REF_PITCH, REF_YAW, 0.0)
	_photo_cam.fov = REF_FOV
	_update_status()

# ══════════════════════════════════════════════════════════════
#  Input
# ══════════════════════════════════════════════════════════════

func _unhandled_input(event: InputEvent) -> void:
	# F7 — toggle modo foto (F8=editor stop, F9=reload game en HUD)
	if event is InputEventKey and event.pressed and event.keycode == KEY_F7:
		_toggle_photo_mode()
		get_viewport().set_input_as_handled()
		return

	if not _active:
		return

	# F10 — capturar screenshot
	if event is InputEventKey and event.pressed and event.keycode == KEY_F10:
		_capture_screenshot()
		get_viewport().set_input_as_handled()
		return

	# R — resetear al ángulo de referencia
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		_reset_to_reference_angle()
		get_viewport().set_input_as_handled()
		return

	# Clic derecho — activar rotación con mouse
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_captured = event.pressed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE
		return

	# Scroll — zoom (FOV)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_photo_cam.fov = clampf(_photo_cam.fov - ZOOM_SPEED, MIN_FOV, MAX_FOV)
			_update_status()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_photo_cam.fov = clampf(_photo_cam.fov + ZOOM_SPEED, MIN_FOV, MAX_FOV)
			_update_status()

	# Mouse motion — rotar cámara
	if event is InputEventMouseMotion and _mouse_captured:
		_yaw   -= event.relative.x * MOUSE_SENS
		_pitch -= event.relative.y * MOUSE_SENS
		_pitch  = clampf(_pitch, -89.0, 0.0)  # nunca mira hacia arriba
		_photo_cam.rotation_degrees = Vector3(_pitch, _yaw, 0.0)
		_update_status()

# ══════════════════════════════════════════════════════════════
#  Process
# ══════════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	# Flash fade out
	if _flash_timer > 0.0:
		_flash_timer -= delta * 3.5
		_flash_rect.color.a = clampf(_flash_timer, 0.0, 1.0)

	if not _active:
		return

	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= _photo_cam.global_basis.z
	if Input.is_key_pressed(KEY_S): dir += _photo_cam.global_basis.z
	if Input.is_key_pressed(KEY_A): dir -= _photo_cam.global_basis.x
	if Input.is_key_pressed(KEY_D): dir += _photo_cam.global_basis.x
	if Input.is_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q): dir -= Vector3.UP

	if dir.length() > 0.001:
		var speed := MOVE_SPEED * (3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		_photo_cam.global_position += dir.normalized() * speed * delta
		_update_status()

# ══════════════════════════════════════════════════════════════
#  Toggle modo foto
# ══════════════════════════════════════════════════════════════

func _toggle_photo_mode() -> void:
	_active = not _active
	if _active:
		_original_cam = get_viewport().get_camera_3d()
		_reset_to_reference_angle()
		_photo_cam.make_current()
		_overlay.visible = true
		print("📸 Modo FOTO ON — F10 para capturar, R para ángulo referencia, F7 para salir")
	else:
		if _original_cam and is_instance_valid(_original_cam):
			_original_cam.make_current()
		_mouse_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_overlay.visible = false
		print("📸 Modo FOTO OFF")

# ══════════════════════════════════════════════════════════════
#  Captura de screenshot
# ══════════════════════════════════════════════════════════════

func _capture_screenshot() -> void:
	# Esperar un frame para asegurarse que todo esté renderizado
	await get_tree().process_frame
	await get_tree().process_frame

	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("[📸 PhotoCam] No se pudo obtener imagen del viewport")
		return

	# Nombre con timestamp
	var dt := Time.get_datetime_dict_from_system()
	var filename := "screenshot_%04d%02d%02d_%02d%02d%02d.png" % [
		dt["year"], dt["month"], dt["day"],
		dt["hour"], dt["minute"], dt["second"]
	]
	var path := SCREENSHOTS_DIR + "/" + filename
	var err := img.save_png(path)

	if err == OK:
		var abs_path := ProjectSettings.globalize_path(path)
		print("📸 Screenshot guardado: %s" % abs_path)
		_status_label.text = "✅ Foto guardada: %s" % filename
		# Flash blanco
		_flash_rect.color = Color(1, 1, 1, 0.85)
		_flash_timer = 1.0
		# Mostrar en el explorador de archivos (Windows)
		if OS.get_name() == "Windows":
			OS.shell_open(ProjectSettings.globalize_path(SCREENSHOTS_DIR))
	else:
		push_error("[📸 PhotoCam] Error al guardar: %s (código %d)" % [path, err])
		_status_label.text = "❌ Error al guardar foto"

# ══════════════════════════════════════════════════════════════
#  UI Update
# ══════════════════════════════════════════════════════════════

func _update_status() -> void:
	var pos := _photo_cam.global_position
	_status_label.text = (
		"Pos: (%.0f, %.0f, %.0f)  Pitch: %.1f°  Yaw: %.1f°  FOV: %.0f°" % [
			pos.x, pos.y, pos.z, _pitch, _yaw, _photo_cam.fov
		]
	)
