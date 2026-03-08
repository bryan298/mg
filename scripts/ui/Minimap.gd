extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  Minimap.gd — Minimapa con fog of war
##  Muestra terreno, agua, campamento y cámara
## ═══════════════════════════════════════════════════════════

const MINIMAP_SIZE: int = 180  # Tamaño en pantalla (pixels)
const BORDER_WIDTH: int = 3

var _world: Node3D = null
var _terrain_rect: TextureRect
var _fog_rect: TextureRect
var _cam_indicator: ColorRect
var _border: Panel


func _ready() -> void:
	# Buscar el WorldGenerator
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		# Buscar por nombre
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _world:
		print("[Minimap] ⚠️ WorldGenerator no encontrado")
		return
	
	# Esperar un frame para que el mundo genere sus texturas
	await get_tree().process_frame
	
	_build_ui()


func _build_ui() -> void:
	# Contenedor con borde
	_border = Panel.new()
	_border.custom_minimum_size = Vector2(MINIMAP_SIZE + BORDER_WIDTH * 2, MINIMAP_SIZE + BORDER_WIDTH * 2)
	_border.size = _border.custom_minimum_size
	_border.position = Vector2(
		get_viewport().get_visible_rect().size.x - MINIMAP_SIZE - BORDER_WIDTH * 2 - 12,
		12
	)
	# Estilo del borde
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.8)
	style.border_color = Color(0.6, 0.5, 0.3)
	style.set_border_width_all(BORDER_WIDTH)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	_border.add_theme_stylebox_override("panel", style)
	add_child(_border)
	
	# Imagen del terreno
	_terrain_rect = TextureRect.new()
	_terrain_rect.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_terrain_rect.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_terrain_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_terrain_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_terrain_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_terrain_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _world.has_method("get_minimap_texture"):
		_terrain_rect.texture = _world.get_minimap_texture()
	_border.add_child(_terrain_rect)
	
	# Overlay de fog of war
	_fog_rect = TextureRect.new()
	_fog_rect.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_fog_rect.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_fog_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_fog_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_fog_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fog_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_fog_rect.modulate = Color(1, 1, 1, 0.85)
	if _world.has_method("get_fog_texture"):
		var fog_tex = _world.get_fog_texture()
		if fog_tex != null:
			# Crear fog overlay shader
			var fog_mat := ShaderMaterial.new()
			var fog_shader := Shader.new()
			fog_shader.code = """
shader_type canvas_item;
uniform sampler2D fog_map;
void fragment() {
	float revealed = texture(fog_map, UV).r;
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - revealed);
}
"""
			fog_mat.shader = fog_shader
			fog_mat.set_shader_parameter("fog_map", fog_tex)
			_fog_rect.material = fog_mat
	_border.add_child(_fog_rect)
	
	# Indicador de cámara (cuadro blanco pequeño)
	_cam_indicator = ColorRect.new()
	_cam_indicator.size = Vector2(6, 6)
	_cam_indicator.color = Color(1, 1, 1, 0.9)
	_border.add_child(_cam_indicator)


func _process(_delta: float) -> void:
	if not _world or not _cam_indicator: return
	
	# Actualizar posición del indicador de cámara
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		var ws: float = _world.world_size * 2.0
		var cam_pos: Vector3 = cam.global_position
		var px: float = (cam_pos.x / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		var pz: float = (cam_pos.z / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		_cam_indicator.position = Vector2(px, pz)
