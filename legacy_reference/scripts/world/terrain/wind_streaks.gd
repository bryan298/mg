extends Node3D
## WindStreaks — Rayas de viento estilo Valheim
##
## Un plano grande sobre el terreno con un shader que genera rayas
## orgánicas usando la posición mundial. No usa partículas.
## ════════════════════════════════════════════════════════════════

@export_group("Zoom")
@export var zoom_show_at: float = 40.0 ## Empieza a aparecer bajo este zoom
@export var zoom_full_at: float = 20.0 ## Alpha máximo bajo este zoom

@export_group("Intensidad")
@export var max_alpha: float = 0.20 ## Alpha máximo del efecto (blend_add: sutil sobre agua)
@export var fade_speed: float = 1.8 ## Velocidad de fade in/out

@export_group("Plano")
@export var plane_size: float = 260.0 ## Cubre toda la vista de cámara
@export var altitude: float = 7.0 ## Altura sobre terreno

# ─── Internos ────────────────────────────────────────────────────
var _mesh: MeshInstance3D = null
var _mat: ShaderMaterial = null
var _camera: Camera3D = null
var _weather: Node = null

var _cur_alpha: float = 0.0
var _tgt_alpha: float = 0.0

var _dir_timer: float = 0.0

# ════════════════════════════════════════════════════════════════
func _ready() -> void:
	_build()
	# Buscar nodos de dependencia una sola vez al inicio
	_find_camera()
	_find_weather()

func _build() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(plane_size, plane_size)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0

	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/wind_streaks.gdshader")
	_mat.set_shader_parameter("master_alpha", 0.0)
	plane.material = _mat

	_mesh = MeshInstance3D.new()
	_mesh.name = "WindPlane"
	_mesh.mesh = plane
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# AABB calculado desde plane_size para ser consistente
	var half := plane_size * 0.6
	_mesh.custom_aabb = AABB(
		Vector3(-half, -4.0, -half),
		Vector3(half * 2.0, 8.0, half * 2.0)
	)

	add_child(_mesh)

# ════════════════════════════════════════════════════════════════
func _process(delta: float) -> void:
	# Revalidar cámara si fue invalidada (cambio de escena, etc.)
	if not is_instance_valid(_camera):
		_find_camera()
	if not _camera:
		return

	# ── Seguir cámara XZ ────────────────────────────────────────
	var cp := _camera.global_position
	global_position = Vector3(cp.x, altitude, cp.z)

	# ── Alpha por zoom (funciona con cualquier tipo de cámara) ───
	# Usa la distancia real entre cámara y el plano en lugar de position.z
	var zoom := cp.y # Para cámaras isométricas/RTS, Y es la altura real
	_tgt_alpha = clampf(
		remap(zoom, zoom_show_at, zoom_full_at, 0.0, max_alpha),
		0.0, max_alpha
	)
	_cur_alpha = lerpf(_cur_alpha, _tgt_alpha, delta * fade_speed)

	if _mat:
		_mat.set_shader_parameter("master_alpha", _cur_alpha)

	# ── Actualizar dirección de viento ────────────────────────────
	_dir_timer -= delta
	if _dir_timer <= 0.0:
		_dir_timer = 3.0
		_refresh_wind_dir()

# ────────────────────────────────────────────────────────────────
func _find_camera() -> void:
	_camera = get_viewport().get_camera_3d()

func _find_weather() -> void:
	# Prioridad: ruta directa → nodo en grupo
	var main := get_node_or_null("/root/Main")
	if main:
		_weather = main.get_node_or_null("WeatherSystem")
	if not _weather:
		_weather = get_tree().get_first_node_in_group("weather_system")
	
	if not _weather:
		push_warning("WindStreaks: WeatherSystem no encontrado. La dirección del viento usará el valor por defecto.")

func _refresh_wind_dir() -> void:
	# Revalidar la referencia si fue invalidada
	if not is_instance_valid(_weather):
		_find_weather()
		return

	if "_wind_dir" in _weather:
		var v: Vector3 = _weather._wind_dir
		if v.length_squared() > 0.001:
			# El shader lee global_wind_dir que WeatherSystem pushea al RenderingServer
			pass # No hay nada que hacer aquí si el shader lo lee globalmente