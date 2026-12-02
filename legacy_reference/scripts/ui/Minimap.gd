extends CanvasLayer

const MINIMAP_SIZE: int = 180
const BORDER_WIDTH: int = 12          ## lo que el marco de madera tapa del borde del mapa

var _world: Node3D = null
var _terrain_rect: TextureRect
var _fog_rect: TextureRect
var _regions_rect: TextureRect = null
var _cam_indicator: ColorRect
var _border: Panel
var _entity_canvas: Control
var _update_timer: float = 0.0
var _tracker: Node = null

func _ready() -> void:
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _world:
		return
	
	var svc = get_node_or_null("/root/Services")
	_tracker = svc.entity_tracker if svc and "entity_tracker" in svc else get_node_or_null("/root/EntityTracker")
	
	await get_tree().process_frame
	await get_tree().process_frame
	# El mapa se pinta en el hilo que genera el mundo: si el minimapa se arma antes,
	# su textura es null y quedaba negro para siempre. Se espera a que exista.
	var tries := 0
	while is_inside_tree() and _world.has_method("get_minimap_texture") and _world.get_minimap_texture() == null and tries < 240:
		await get_tree().create_timer(0.25, true, false, true).timeout
		tries += 1
	if not is_inside_tree(): return
	
	_build_ui()

func _build_ui() -> void:
	_border = Panel.new()
	_border.custom_minimum_size = Vector2(MINIMAP_SIZE + BORDER_WIDTH * 2, MINIMAP_SIZE + BORDER_WIDTH * 2)
	_border.size = _border.custom_minimum_size
	# Debajo de la barra de arriba (antes quedaba tapado en parte por ella).
	var top := 12.0
	var bar := get_node_or_null("/root/Main/HUD/TopBar") as Control
	if bar: top = bar.get_global_rect().end.y + 8.0
	_border.position = Vector2(
		get_viewport().get_visible_rect().size.x - MINIMAP_SIZE - BORDER_WIDTH * 2 - 12,
		top
	)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.07, 0.04, 0.95)
	_border.add_theme_stylebox_override("panel", style)
	add_child(_border)
	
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
	
	# Regiones de la isla: fronteras y el color de su dueño (IslandRegions).
	_regions_rect = TextureRect.new()
	_regions_rect.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_regions_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_regions_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_regions_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_regions_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_regions_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.add_child(_regions_rect)
	if IslandRegions.current:
		IslandRegions.current.owners_changed.connect(_paint_regions)
	_paint_regions()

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
		// Lo no explorado como pergamino de mapa viejo (antes, nubes grises).
		vec3 cloud_col = mix(vec3(0.36, 0.28, 0.17), vec3(0.55, 0.45, 0.30), clouds);
		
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
	
	_entity_canvas = Control.new()
	_entity_canvas.position = Vector2(BORDER_WIDTH, BORDER_WIDTH)
	_entity_canvas.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_entity_canvas.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_entity_canvas.connect("draw", _draw_entities)
	_border.add_child(_entity_canvas)
	
	_cam_indicator = ColorRect.new()
	_cam_indicator.size = Vector2(6, 6)
	_cam_indicator.color = Color(1, 0.95, 0.80, 0.95)
	_border.add_child(_cam_indicator)
	
	# Marco de madera con esquineras de bronce ENCIMA del mapa: tapa sus bordes como
	# el marco de un mapa colgado (sin dibujar el centro).
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = _border.size
	var fs := UIStyle.wood_panel(0)
	if fs is StyleBoxTexture:
		fs = fs.duplicate()
		(fs as StyleBoxTexture).draw_center = false
	frame.add_theme_stylebox_override("panel", fs)
	_border.add_child(frame)

func _process(delta: float) -> void:
	if not _world or not _cam_indicator: return
	
	if Engine.get_frames_drawn() % 3 != 0: return
	# Los paneles de la derecha (aldeano/edificio, registro, muelle) ocupan el mismo
	# lugar: mientras alguno está abierto el mapa se esconde en vez de asomar por arriba.
	if _border:
		_border.visible = not _right_panel_open()
	
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:
		var ws: float = _world.world_size * 2.0
		var cam_pos: Vector3 = cam.global_position
		var px: float = (cam_pos.x / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		var pz: float = (cam_pos.z / ws) * MINIMAP_SIZE + BORDER_WIDTH - 3
		_cam_indicator.position = Vector2(px, pz)
	
	_update_timer -= delta * 3.0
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
	
	for v in villagers:
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		var px: float = (v.global_position.x / ws) * MINIMAP_SIZE
		var pz: float = (v.global_position.z / ws) * MINIMAP_SIZE
		_entity_canvas.draw_circle(Vector2(px, pz), 2.5, Color(0, 0, 0, 0.8))
		_entity_canvas.draw_circle(Vector2(px, pz), 1.5, Color(0.2, 0.9, 0.95, 1.0))
	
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
		_entity_canvas.draw_circle(Vector2(px, pz), 3.0, Color(0, 0, 0, 0.8))
		_entity_canvas.draw_circle(Vector2(px, pz), 2.0, Color(1.0, 0.2, 0.2, 1.0))
	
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
		_entity_canvas.draw_circle(Vector2(px, pz), 2.5, Color(0, 0, 0, 0.6))
		_entity_canvas.draw_circle(Vector2(px, pz), 1.5, Color(0.3, 0.85, 0.3, 1.0))

func _right_panel_open() -> bool:
	var hud := get_node_or_null("/root/Main/HUD")
	if hud == null: return false
	for n in ["VillagerPanel", "LogPanel", "DockPanel"]:
		var c := hud.get_node_or_null(n) as CanvasItem
		if c and c.visible: return true
	return false

const REGION_TINT := {"player": Color(0.95, 0.75, 0.35, 0.22), "rival": Color(0.66, 0.20, 0.18, 0.38)}   ## el granate de su estandarte (RivalLord.COLOR)

## Una imagen del tamaño del minimapa: cada píxel de tierra lleva el tinte del dueño
## de su región, y donde cambia la región se dibuja la frontera.
func _paint_regions() -> void:
	if _regions_rect == null or _world == null: return
	var reg := IslandRegions.current
	if reg == null or reg.regions.is_empty(): return
	var n := MINIMAP_SIZE
	var ws: float = _world.world_size * 2.0
	var ids := PackedInt32Array(); ids.resize(n * n)
	var land := PackedByteArray(); land.resize(n * n)
	for y in n:
		for x in n:
			var wx := (float(x) + 0.5) / n * ws
			var wz := (float(y) + 0.5) / n * ws
			var k := y * n + x
			land[k] = 0 if _world.is_water_at(wx, wz) else 1
			ids[k] = IslandRegions.nearest(reg._seeds, Vector2(wx, wz)) if land[k] == 1 else -1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var k := y * n + x
			if land[k] == 0: continue
			var id := ids[k]
			var border := (x + 1 < n and land[k + 1] == 1 and ids[k + 1] != id) or (y + 1 < n and land[k + n] == 1 and ids[k + n] != id)
			if border:
				img.set_pixel(x, y, Color(0.12, 0.08, 0.04, 0.85))
			else:
				var owner: String = String(reg.regions[id].owner) if id >= 0 and id < reg.regions.size() else "libre"
				if REGION_TINT.has(owner):
					img.set_pixel(x, y, REGION_TINT[owner])
	_regions_rect.texture = ImageTexture.create_from_image(img)
