extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  Minimap.gd — Minimapa con fog of war (nubes) y entidades
## ═══════════════════════════════════════════════════════════

const MINIMAP_SIZE: int = 180
const BORDER_WIDTH: int = 3

var _world: Node3D = null
var _terrain_rect: TextureRect
var _fog_rect: TextureRect
var _cam_indicator: ColorRect
var _border: Panel
var _entity_canvas: Control # Canvas para dibujar entidades
var _update_timer: float = 0.0
var _tracker: Node = null  # EntityTracker cache


func _ready() -> void:
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _world:
		if OS.is_debug_build():
			print("[Minimap] WorldGenerator no encontrado")
		return
	
	# Cache entity tracker
	var svc = get_node_or_null("/root/Services")
	_tracker = svc.entity_tracker if svc and "entity_tracker" in svc else get_node_or_null("/root/EntityTracker")
	
	await get_tree().process_frame
	await get_tree().process_frame # Esperar a que fog se inicialice
	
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
	
	# ── Overlay de fog of war (nubes en el minimapa) ──
	_fog_rect = TextureRect.new()
	_fog_rect.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_fog_rect.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_fog_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_fog_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_fog_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fog_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	
	if _world.has_method("get_fog_texture"):
		var fog_tex = _world.get_fog_texture()
		if fog_tex != null:
			var fog_mat := ShaderMaterial.new()
			var fog_shader := Shader.new()
			fog_shader.code = """
shader_type canvas_item;
uniform sampler2D fog_map;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
	           mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.0; a *= 0.5; }
	return v;
}

void fragment() {
	float revealed = texture(fog_map, UV).r;
	
	if (revealed > 0.9) {
		// Completamente revelado — transparente
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		// Nubes en el minimapa
		float clouds = fbm(UV * 6.0 + vec2(TIME * 0.01));
		vec3 cloud_col = mix(vec3(0.7, 0.72, 0.78), vec3(0.88, 0.88, 0.92), clouds);
		
		float alpha = 1.0;
		if (revealed > 0.05) {
			alpha = smoothstep(0.9, 0.05, revealed);
		}
		
		COLOR = vec4(cloud_col, alpha);
	}
}
"""
			fog_mat.shader = fog_shader
			fog_mat.set_shader_parameter("fog_map", fog_tex)
			_fog_rect.material = fog_mat
	_border.add_child(_fog_rect)
	
	# Canvas para entidades (aldeanos, lobos)
	_entity_canvas = Control.new()
	_entity_canvas.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_entity_canvas.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_entity_canvas.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_entity_canvas.connect("draw", _draw_entities)
	_border.add_child(_entity_canvas)
	
	# Indicador de cámara
	_cam_indicator = ColorRect.new()
	_cam_indicator.size = Vector2(6, 6)
	_cam_indicator.color = Color(1, 1, 1, 0.9)
	_border.add_child(_cam_indicator)


func _process(delta: float) -> void:
	if not _world or not _cam_indicator: return
	
	# Throttle: no necesita actualizar cada frame
	if Engine.get_frames_drawn() % 3 != 0: return
	
	# Actualizar posición de cámara
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		var ws: float = _world.world_size * 2.0
		var cam_pos: Vector3 = cam.global_position
		var px: float = (cam_pos.x / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		var pz: float = (cam_pos.z / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		_cam_indicator.position = Vector2(px, pz)
	
	# Redibujar entidades cada 0.5 segundos (no cada frame)
	_update_timer -= delta * 3.0  # Compensar por throttle
	if _update_timer <= 0.0:
		_update_timer = 0.5
		if _entity_canvas:
			_entity_canvas.queue_redraw()


func _draw_entities() -> void:
	if not _world or not _entity_canvas: return
	var ws: float = _world.world_size * 2.0
	
	var tracker = _tracker
	var villagers = tracker.villagers if tracker else get_tree().get_nodes_in_group("villagers")
	var wolves = tracker.wolves if tracker else get_tree().get_nodes_in_group("wolves")
	var deer_nodes = tracker.deer if tracker else get_tree().get_nodes_in_group("deer")
	
	# Dibujar aldeanos (puntos cyan con borde oscuro)
	for v in villagers:
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		var px: float = (v.global_position.x / ws) * MINIMAP_SIZE
		var pz: float = (v.global_position.z / ws) * MINIMAP_SIZE
		_entity_canvas.draw_circle(Vector2(px, pz), 2.5, Color(0, 0, 0, 0.8)) # Borde
		_entity_canvas.draw_circle(Vector2(px, pz), 1.5, Color(0.2, 0.9, 0.95, 1.0)) # Centro
	
	# Dibujar lobos (puntos rojos) — solo en zonas reveladas
	for wolf in wolves:
		if not is_instance_valid(wolf): continue
		if not wolf.is_alive: continue
		if _world.get("_fog_image") != null:
			var fog_x: int = int(wolf.global_position.x / ws * _world.FOG_RES)
			var fog_z: int = int(wolf.global_position.z / ws * _world.FOG_RES)
			fog_x = clampi(fog_x, 0, _world.FOG_RES - 1)
			fog_z = clampi(fog_z, 0, _world.FOG_RES - 1)
			if _world._fog_image.get_pixel(fog_x, fog_z).r < 0.5:
				continue
		var px: float = (wolf.global_position.x / ws) * MINIMAP_SIZE
		var pz: float = (wolf.global_position.z / ws) * MINIMAP_SIZE
		_entity_canvas.draw_circle(Vector2(px, pz), 3.0, Color(0, 0, 0, 0.8)) # Borde
		_entity_canvas.draw_circle(Vector2(px, pz), 2.0, Color(1.0, 0.2, 0.2, 1.0)) # Centro
	
	# Dibujar ciervos (puntos verdes) — solo en zonas reveladas
	for d in deer_nodes:
		if not is_instance_valid(d): continue
		if not d.is_alive: continue
		if _world.get("_fog_image") != null:
			var fog_x: int = int(d.global_position.x / ws * _world.FOG_RES)
			var fog_z: int = int(d.global_position.z / ws * _world.FOG_RES)
			fog_x = clampi(fog_x, 0, _world.FOG_RES - 1)
			fog_z = clampi(fog_z, 0, _world.FOG_RES - 1)
			if _world._fog_image.get_pixel(fog_x, fog_z).r < 0.5:
				continue
		var px: float = (d.global_position.x / ws) * MINIMAP_SIZE
		var pz: float = (d.global_position.z / ws) * MINIMAP_SIZE
		_entity_canvas.draw_circle(Vector2(px, pz), 2.5, Color(0, 0, 0, 0.6)) # Borde
		_entity_canvas.draw_circle(Vector2(px, pz), 1.5, Color(0.3, 0.85, 0.3, 1.0)) # Centro
