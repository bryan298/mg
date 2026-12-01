class_name RoadPlacement
extends Node3D

signal road_confirmed(points: Array)
signal road_cancelled

const MIN_POINT_DIST: float = 1.0
const ROAD_WIDTH: float = 1.0
const MESH_STEP: float = 0.4
const PREVIEW_STEP: float = 1.0
const SMOOTH_SUBDIVISIONS: int = 8
const ROAD_SNAP_DIST: float = 3.0

enum RoadState { IDLE, PLACING }
var state: RoadState = RoadState.IDLE

var _points: Array[Vector3] = []
var _mouse_pos: Vector3 = Vector3.ZERO
var _curve_amount: float = 0.0

var _world: Node3D = null
var _camera: Camera3D = null
var _gm: Node = null
var _bm: Node = null

var _preview_container: Node3D = null
var _cost_label: Label3D = null
var _preview_segments: Array = []
var _point_markers: Array[MeshInstance3D] = []
var _last_preview_mouse: Vector3 = Vector3.INF
var _snap_indicator: MeshInstance3D = null
var _cursor_indicator: Node3D = null
var _cursor_pulse: float = 0.0

var placed_roads: Array[Dictionary] = []

const ROAD_GRID_RES: float = 2.0
var _road_grid: PackedByteArray = PackedByteArray()
var _road_grid_w: int = 0
var _road_grid_h: int = 0
var _road_grid_min_x: float = 0.0
var _road_grid_min_z: float = 0.0
var _road_grid_ready: bool = false

var _mat_preview: StandardMaterial3D
var _mat_marker: StandardMaterial3D

func _ready() -> void:
	_mat_preview = StandardMaterial3D.new()
	_mat_preview.albedo_color = Color(0.25, 0.8, 0.35, 0.45)
	_mat_preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_preview.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_preview.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	_mat_marker = StandardMaterial3D.new()
	_mat_marker.albedo_color = Color(1.0, 0.9, 0.3, 0.8)
	_mat_marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	var svc: Node = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	_bm = get_node_or_null("/root/Main/BuildingManager")

func is_active() -> bool:
	return state != RoadState.IDLE

func start_road_placement() -> void:
	if state != RoadState.IDLE:
		cancel_road()
	
	state = RoadState.PLACING
	_points.clear()
	_curve_amount = 0.0
	_create_preview_container()
	
	if _gm:
		_gm.game_notification.emit(
			"🛤️ Click: añadir puntos — Derecho: deshacer — Enter/Doble-Click: confirmar — ESC: cancelar", "info")

func cancel_road() -> void:
	state = RoadState.IDLE
	_points.clear()
	_curve_amount = 0.0
	_cleanup_preview()
	_hide_snap_indicator()
	_destroy_cursor_indicator()
	road_cancelled.emit()

var _wet_timer: float = 0.0
var _wetness: float = 0.0

func _process(delta: float) -> void:
	_update_wetness(delta)
	if state == RoadState.IDLE: return
	
	_camera = get_viewport().get_camera_3d()
	if not _camera: return
	
	var hit: Vector3 = _get_mouse_terrain_pos()
	if hit == Vector3.INF: return
	
	_mouse_pos = hit
	
	var snap_pos: Vector3 = _snap_to_existing_road(_mouse_pos)
	if snap_pos != Vector3.INF:
		_mouse_pos = snap_pos
		_show_snap_indicator(snap_pos)
	else:
		_hide_snap_indicator()
	
	_update_cursor_indicator(delta)
	
	if _last_preview_mouse == Vector3.INF or _mouse_pos.distance_to(_last_preview_mouse) > 0.8:
		_last_preview_mouse = _mouse_pos
		_update_road_preview()

func _unhandled_input(event: InputEvent) -> void:
	if state == RoadState.IDLE: return
	
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.double_click:
				if _points.size() >= 2:
					_confirm_road()
			else:
				_add_point()
			get_viewport().set_input_as_handled()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_undo_last_point()
			get_viewport().set_input_as_handled()
		
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.ctrl_pressed:
			_curve_amount = minf(_curve_amount + 0.1, 1.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.ctrl_pressed:
			_curve_amount = maxf(_curve_amount - 0.1, 0.0)
			get_viewport().set_input_as_handled()
	
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			cancel_road()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _points.size() >= 2:
				_confirm_road()
				get_viewport().set_input_as_handled()

func _add_point() -> void:
	var hit: Vector3 = _get_mouse_terrain_pos()
	if hit == Vector3.INF: return
	
	var snap_pos: Vector3 = _snap_to_existing_road(hit)
	if snap_pos != Vector3.INF:
		hit = snap_pos
	
	if _points.size() > 0:
		var last: Vector3 = _points[_points.size() - 1]
		if hit.distance_to(last) < MIN_POINT_DIST:
			if snap_pos != Vector3.INF and _points.size() >= 2:
				_points.append(hit)
				_add_point_marker(hit)
				_confirm_road()
			return
	
	if _is_point_on_building(hit):
		if _gm:
			_gm.game_notification.emit( "❌ No se puede trazar camino sobre un edificio", "danger")
		return
	
	_points.append(hit)
	_add_point_marker(hit)
	
	if snap_pos != Vector3.INF and _points.size() >= 2:
		if _gm:
			_gm.game_notification.emit( "🔗 Camino conectado a intersección", "success")
		_confirm_road()
		return
	
	if _gm and _points.size() == 1:
		_gm.game_notification.emit(
			"🛤️ Sigue añadiendo puntos — Enter o Doble-Click: confirmar", "info")

func _is_point_on_building(pos: Vector3) -> bool:
	"""Verificar si un punto cae sobre un edificio o sitio de construcción."""
	if not _bm: return false
	
	const MIN_DIST_ROAD_BUILDING: float = 2.0
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		if b.type == "road": continue
		var d: float = Vector2(pos.x, pos.z).distance_to(
			Vector2(b.position.x, b.position.z))
		if d < MIN_DIST_ROAD_BUILDING:
			return true
	
	for site in _bm.construction_sites:
		var d: float = Vector2(pos.x, pos.z).distance_to(
			Vector2(site.position.x, site.position.z))
		if d < MIN_DIST_ROAD_BUILDING:
			return true
	
	return false

func _undo_last_point() -> void:
	if _points.size() > 0:
		_points.pop_back()
		if _point_markers.size() > 0:
			var marker = _point_markers.pop_back()
			if is_instance_valid(marker):
				marker.queue_free()
	elif _points.size() == 0:
		cancel_road()

func _add_point_marker(pos: Vector3) -> void:
	if not _preview_container: return
	var marker := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.3
	mesh.bottom_radius = 0.3
	mesh.height = 0.08
	mesh.radial_segments = 12
	marker.mesh = mesh
	marker.material_override = _mat_marker
	marker.position = pos + Vector3(0, 0.1, 0)
	_preview_container.add_child(marker)
	_point_markers.append(marker)

func _snap_to_existing_road(pos: Vector3) -> Vector3:
	"""Buscar punto más cercano de un camino existente para crear intersección."""
	var best_pos: Vector3 = Vector3.INF
	var best_dist: float = ROAD_SNAP_DIST
	
	for road in placed_roads:
		var smooth: Array = road.get("smooth_points", [])
		if smooth.size() < 2: continue
		
		@warning_ignore("integer_division")
		var step_size: int = maxi(1, smooth.size() / 30)
		for i in range(0, smooth.size(), step_size):
			var rp: Vector3 = smooth[i]
			var d: float = Vector2(pos.x, pos.z).distance_to(Vector2(rp.x, rp.z))
			if d < best_dist:
				best_dist = d
				best_pos = rp
		
		var start_d: float = Vector2(pos.x, pos.z).distance_to(
			Vector2(smooth[0].x, smooth[0].z))
		if start_d < best_dist:
			best_dist = start_d
			best_pos = smooth[0]
		
		var end_pt: Vector3 = smooth[smooth.size() - 1]
		var end_d: float = Vector2(pos.x, pos.z).distance_to(
			Vector2(end_pt.x, end_pt.z))
		if end_d < best_dist:
			best_dist = end_d
			best_pos = end_pt
	
	return best_pos

func _show_snap_indicator(pos: Vector3) -> void:
	"""Mostrar indicador visual de snap (esfera azul brillante)."""
	if not _snap_indicator:
		_snap_indicator = MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.35
		mesh.height = 0.7
		mesh.radial_segments = 8
		mesh.rings = 4
		_snap_indicator.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.3, 0.7, 1.0, 0.8)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_snap_indicator.material_override = mat
		add_child(_snap_indicator)
	
	_snap_indicator.visible = true
	_snap_indicator.global_position = pos + Vector3(0, 0.3, 0)

func _hide_snap_indicator() -> void:
	if _snap_indicator:
		_snap_indicator.visible = false

func _create_cursor_indicator() -> void:
	"""Crear indicador visual que sigue al mouse — anillo dorado pulsante."""
	if _cursor_indicator: return
	
	_cursor_indicator = Node3D.new()
	_cursor_indicator.name = "CursorIndicator"
	
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.4
	torus.outer_radius = 0.55
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	ring.name = "Ring"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.2, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = mat
	_cursor_indicator.add_child(ring)
	
	var dot := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	dot.mesh = sphere
	dot.name = "Dot"
	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color(1.0, 1.0, 0.5, 0.9)
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.material_override = dot_mat
	_cursor_indicator.add_child(dot)
	
	add_child(_cursor_indicator)

func _update_cursor_indicator(delta: float) -> void:
	"""Mover cursor al mouse y animar pulsación."""
	if not _cursor_indicator:
		_create_cursor_indicator()
	if not _cursor_indicator: return
	
	_cursor_indicator.global_position = _mouse_pos + Vector3(0, 0.15, 0)
	_cursor_indicator.visible = true
	
	_cursor_pulse += delta * 3.0
	var pulse: float = 0.9 + sin(_cursor_pulse) * 0.15
	_cursor_indicator.scale = Vector3(pulse, 1.0, pulse)
	
	_cursor_indicator.rotation.y += delta * 1.5

func _destroy_cursor_indicator() -> void:
	if _cursor_indicator and is_instance_valid(_cursor_indicator):
		_cursor_indicator.queue_free()
	_cursor_indicator = null
	_cursor_pulse = 0.0

func _confirm_road() -> void:
	if _points.size() < 2:
		if _gm:
			_gm.game_notification.emit( "❌ Necesitas al menos 2 puntos", "danger")
		return
	
	var smooth_pts: Array[Vector3] = _generate_smooth_path(_points)
	
	var road_node: Node3D = _create_road_mesh_from_path(smooth_pts, ROAD_WIDTH, false)
	
	if _bm:
		_bm.add_child(road_node)
	else:
		add_child(road_node)
	
	var road_entry: Dictionary = {
		"points": _points.duplicate(),
		"smooth_points": smooth_pts.duplicate(),
		"node": road_node,
	}
	placed_roads.append(road_entry)
	_rebuild_road_grid()
	
	if _bm:
		var mid_idx: int = int(smooth_pts.size() / 2.0)
		var mid_pos: Vector3 = smooth_pts[mid_idx] if mid_idx < smooth_pts.size() else smooth_pts[0]
		var road_data: Dictionary = {
			"name": "Camino", "icon": "🛤️", "cost": {},
			"provides": {}, "storage": {},
			"color": Color(0.55, 0.38, 0.18), "workers": 0,
		}
		var road_building := BuildingInstance.new()
		road_building.type = "road"
		road_building.position = mid_pos
		road_building.data = road_data
		road_building.node = road_node
		road_building.active = true
		_bm.placed_buildings.append(road_building)
	
	if _gm:
		_gm.game_notification.emit( "🛤️ ¡Camino trazado!", "info")
	
	road_confirmed.emit(_points.duplicate())
	
	_cleanup_preview()
	_hide_snap_indicator()
	_destroy_cursor_indicator()
	_points.clear()
	_curve_amount = 0.0
	state = RoadState.IDLE

func _generate_smooth_path(pts: Array[Vector3], step_size: float = MESH_STEP) -> Array[Vector3]:
	"""Generar puntos suavizados usando Catmull-Rom spline."""
	if pts.size() < 2: return pts.duplicate()
	if pts.size() == 2:
		var line_pts: Array[Vector3] = []
		var dist: float = pts[0].distance_to(pts[1])
		var steps: int = maxi(3, int(dist / step_size))
		for i in range(steps + 1):
			var t: float = float(i) / float(steps)
			var p: Vector3 = pts[0].lerp(pts[1], t)
			if _world: p.y = _world.get_height(p.x, p.z)
			line_pts.append(p)
		return line_pts
	
	var smoothing: float = maxf(_curve_amount, 0.5)
	
	var extended: Array[Vector3] = []
	extended.append(pts[0] + (pts[0] - pts[1]))
	for p in pts:
		extended.append(p)
	extended.append(pts[pts.size() - 1] + (pts[pts.size() - 1] - pts[pts.size() - 2]))
	
	var result: Array[Vector3] = []
	
	for seg_idx in range(1, extended.size() - 2):
		var p0: Vector3 = extended[seg_idx - 1]
		var p1: Vector3 = extended[seg_idx]
		var p2: Vector3 = extended[seg_idx + 1]
		var p3: Vector3 = extended[seg_idx + 2]
		
		var seg_len: float = p1.distance_to(p2)
		var sub_steps: int = maxi(2, int(seg_len / step_size))
		
		var end_t: int = sub_steps if seg_idx < extended.size() - 3 else sub_steps + 1
		for i in range(end_t):
			var t: float = float(i) / float(sub_steps)
			
			var t2: float = t * t
			var t3: float = t2 * t
			var raw: Vector3 = 0.5 * (
				(2.0 * p1) +
				(-p0 + p2) * t +
				(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
				(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			var linear: Vector3 = p1.lerp(p2, t)
			var pos: Vector3 = linear.lerp(raw, smoothing)
			
			if _world: pos.y = _world.get_height(pos.x, pos.z)
			result.append(pos)
	
	return result

## Ancho que se VE (el lógico, ROAD_WIDTH, sigue mandando para colocar y enganchar).
const VISUAL_WIDTH: float = 2.6
const ROAD_SHADER := preload("res://assets/shaders/camino.gdshader")
static var _road_mat: ShaderMaterial = null

## Barro: los caminos se oscurecen y brillan con la lluvia y se secan despacio.
func _update_wetness(delta: float) -> void:
	if _road_mat == null: return
	_wet_timer -= delta
	if _wet_timer > 0.0: return
	_wet_timer = 0.5
	var w = get_node_or_null("/root/Main/WeatherSystem")
	var target := 0.0
	if w and "_rain_intensity" in w:
		target = clampf(float(w._rain_intensity), 0.0, 1.0)
	# moja rápido, seca lento
	_wetness = move_toward(_wetness, target, 0.25 if target > _wetness else 0.02)
	_road_mat.set_shader_parameter("wetness", _wetness)

func _create_road_mesh_from_path(path_pts: Array[Vector3], width: float, is_preview: bool) -> Node3D:
	"""Cinta continua a partir de los puntos del camino.
	Cada vértice toma la altura del terreno en SU punto (antes todos los de una fila
	tomaban la del centro: en las laderas un borde se enterraba y el otro flotaba)."""
	var road_parent := Node3D.new()
	road_parent.name = "Road_%d" % (randi() % 99999)
	if path_pts.size() < 2: return road_parent

	var mat: Material
	if is_preview:
		var pm := StandardMaterial3D.new()
		pm.vertex_color_use_as_albedo = true
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat = pm
	else:
		if _road_mat == null:
			_road_mat = ShaderMaterial.new()
			_road_mat.shader = ROAD_SHADER
		mat = _road_mat
		width = maxf(width, VISUAL_WIDTH)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width / 2.0
	const COLS := 7
	var cum_dist: Array[float] = [0.0]
	for i in range(1, path_pts.size()):
		cum_dist.append(cum_dist[i - 1] + path_pts[i].distance_to(path_pts[i - 1]))
	var path_total_len: float = cum_dist[cum_dist.size() - 1]
	var fade_dist: float = 1.2

	for i in range(path_pts.size()):
		var pos: Vector3 = path_pts[i]
		var dir: Vector2
		if i == 0:
			dir = Vector2(path_pts[1].x - pos.x, path_pts[1].z - pos.z).normalized()
		elif i == path_pts.size() - 1:
			dir = Vector2(pos.x - path_pts[i - 1].x, pos.z - path_pts[i - 1].z).normalized()
		else:
			var d1 = Vector2(pos.x - path_pts[i - 1].x, pos.z - path_pts[i - 1].z).normalized()
			var d2 = Vector2(path_pts[i + 1].x - pos.x, path_pts[i + 1].z - pos.z).normalized()
			dir = ((d1 + d2) / 2.0).normalized()
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var total_len: float = cum_dist[i]
		var fade: float = 1.0
		if total_len < fade_dist:
			fade = smoothstep(0.0, fade_dist, total_len)
		elif (path_total_len - total_len) < fade_dist:
			fade = smoothstep(0.0, fade_dist, path_total_len - total_len)
		for j in range(COLS):
			var u: float = float(j) / float(COLS - 1)
			var offset: float = lerpf(-hw, hw, u)
			var vx: float = pos.x + perp.x * offset
			var vz: float = pos.z + perp.y * offset
			var vy: float = (_world.get_height(vx, vz) if _world else pos.y) + 0.05
			var color: Color
			if is_preview:
				color = Color(0.25, 0.8, 0.35, 0.5 * fade)
				if j == 0 or j == COLS - 1: color.a = 0.0
			else:
				color = Color(1, 1, 1, fade)   # el shader pone el color; COLOR.a funde los extremos
			st.set_uv(Vector2(u, total_len))
			st.set_color(color)
			st.add_vertex(Vector3(vx, vy, vz))
		if i > 0:
			for j in range(COLS - 1):
				var curr: int = i * COLS + j
				var prev: int = (i - 1) * COLS + j
				st.add_index(prev); st.add_index(prev + 1); st.add_index(curr)
				st.add_index(curr); st.add_index(prev + 1); st.add_index(curr + 1)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_parent.add_child(mi)
	if not is_preview:
		_add_road_decorations(road_parent, path_pts, hw)
	return road_parent

func _get_path_pos_and_dir(path_pts: Array[Vector3], target_dist: float, _total_len: float) -> Array:
	"""Obtener posición y dirección perpendicular en un punto del camino."""
	var acc: float = 0.0
	var pos: Vector3 = path_pts[0]
	var dir: Vector2 = Vector2(1, 0)
	
	for k in range(1, path_pts.size()):
		var seg_len: float = path_pts[k].distance_to(path_pts[k - 1])
		if acc + seg_len >= target_dist:
			var local_t: float = (target_dist - acc) / maxf(seg_len, 0.001)
			pos = path_pts[k - 1].lerp(path_pts[k], local_t)
			dir = Vector2(path_pts[k].x - path_pts[k - 1].x, path_pts[k].z - path_pts[k - 1].z).normalized()
			break
		acc += seg_len
	
	return [pos, dir]

static var _deco_meshes: Dictionary = {}

static func _deco_mesh(path: String) -> Mesh:
	if not _deco_meshes.has(path):
		var m: Mesh = null
		if ResourceLoader.exists(path):
			var inst := (load(path) as PackedScene).instantiate()
			var found := inst.find_children("*", "MeshInstance3D", true, false)
			if not found.is_empty(): m = (found[0] as MeshInstance3D).mesh
			inst.free()
		_deco_meshes[path] = m
	return _deco_meshes[path]

func _add_road_decorations(parent: Node3D, path_pts: Array[Vector3], hw: float) -> void:
	"""Piedras chicas y alguna mata al borde, en DOS MultiMesh por camino. Antes era un
	nodo por guijarro y por hoja de pasto (~540 cada 100 m); los guijarros y el pasto
	del borde ahora los dibuja el shader del camino."""
	var total_len: float = 0.0
	for i in range(1, path_pts.size()):
		total_len += path_pts[i].distance_to(path_pts[i - 1])
	if total_len < 2.0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(path_pts[0].x * 10.0), int(path_pts[0].z * 10.0)))
	var kinds := [
		["res://assets/ground/salmar/piedra_chica_a.glb", 3.5, 0.9, 1.4, 0.75, 1.05],
		["res://assets/ground/salmar/mata_b.glb", 11.0, 0.45, 0.75, 1.0, 1.35],
	]
	for k in kinds:
		var mesh := _deco_mesh(k[0])
		if mesh == null: continue
		var count: int = int(total_len / float(k[1])) + 1
		var xs: Array[Transform3D] = []
		for n in count:
			var data: Array = _get_path_pos_and_dir(path_pts, rng.randf() * total_len, total_len)
			var pos: Vector3 = data[0]
			var dir: Vector2 = data[1]
			var perp := Vector2(-dir.y, dir.x)
			var side: float = hw * rng.randf_range(k[4], k[5]) * (1.0 if rng.randf() > 0.5 else -1.0)
			pos.x += perp.x * side
			pos.z += perp.y * side
			if _world: pos.y = _world.get_height(pos.x, pos.z) - 0.02
			var sc: float = rng.randf_range(k[2], k[3])
			xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), pos))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for n in xs.size(): mm.set_instance_transform(n, xs[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 220.0
		parent.add_child(mmi)

func _create_road_visual(start: Vector3, end: Vector3) -> Node3D:
	"""Compatibilidad: crear camino entre 2 puntos."""
	var pts: Array[Vector3] = [start, end]
	var smooth: Array[Vector3] = _generate_smooth_path(pts)
	return _create_road_mesh_from_path(smooth, ROAD_WIDTH, false)

func get_nearest_road(pos: Vector3, max_dist: float = 3.0) -> int:
	"""Retorna el índice del camino más cercano, o -1."""
	var best_idx: int = -1
	var best_dist: float = max_dist
	
	for idx in range(placed_roads.size()):
		var road: Dictionary = placed_roads[idx]
		var pts = road.get("smooth_points", [])
		for p in pts:
			var d: float = pos.distance_to(p)
			if d < best_dist:
				best_dist = d
				best_idx = idx
	
	return best_idx

func get_nearest_road_point(pos: Vector3, max_dist: float = 8.0) -> Vector3:
	"""Retorna el punto de camino más cercano a una posición, o Vector3.ZERO."""
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = max_dist
	for road in placed_roads:
		var pts: Array = road.get("smooth_points", [])
		@warning_ignore("integer_division")
		var step: int = maxi(1, pts.size() / 20)
		for i in range(0, pts.size(), step):
			var d: float = Vector2(pos.x, pos.z).distance_to(Vector2(pts[i].x, pts[i].z))
			if d < best_dist:
				best_dist = d
				best_pos = pts[i]
	return best_pos

func get_nearest_road_point_to_target(from: Vector3, target: Vector3, max_dist: float = 40.0) -> Array:
	"""Busca la RUTA COMPLETA por un camino entre origen y destino.
	Retorna array de waypoints a lo largo del camino, o [] si no conviene usar camino."""
	if placed_roads.is_empty(): return []
	
	var best_road: Dictionary = {}
	var best_entry_idx: int = -1
	var best_exit_idx: int = -1
	var best_total_cost: float = INF
	
	var direct_dist: float = Vector2(from.x, from.z).distance_to(Vector2(target.x, target.z))
	if direct_dist < 5.0: return []
	
	for road in placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 4: continue
		
		var entry_idx: int = -1
		var entry_dist: float = max_dist
		@warning_ignore("integer_division")
		var step: int = maxi(1, pts.size() / 40)
		for i in range(0, pts.size(), step):
			var d: float = Vector2(from.x, from.z).distance_to(Vector2(pts[i].x, pts[i].z))
			if d < entry_dist:
				entry_dist = d
				entry_idx = i
		if entry_idx < 0:
			continue
		
		# Refinar: buscar el verdadero punto más cercano en vecinos de entry_idx
		var refine_lo: int = maxi(0, entry_idx - step)
		var refine_hi: int = mini(pts.size() - 1, entry_idx + step)
		for i in range(refine_lo, refine_hi + 1):
			var d: float = Vector2(from.x, from.z).distance_to(Vector2(pts[i].x, pts[i].z))
			if d < entry_dist:
				entry_dist = d
				entry_idx = i
		
		var exit_idx: int = -1
		var exit_dist: float = max_dist
		for i in range(0, pts.size(), step):
			var d: float = Vector2(target.x, target.z).distance_to(Vector2(pts[i].x, pts[i].z))
			if d < exit_dist:
				exit_dist = d
				exit_idx = i
		if exit_idx < 0:
			continue
		
		# Refinar: buscar el verdadero punto más cercano en vecinos de exit_idx
		refine_lo = maxi(0, exit_idx - step)
		refine_hi = mini(pts.size() - 1, exit_idx + step)
		for i in range(refine_lo, refine_hi + 1):
			var d: float = Vector2(target.x, target.z).distance_to(Vector2(pts[i].x, pts[i].z))
			if d < exit_dist:
				exit_dist = d
				exit_idx = i
		
		var both_near_road: bool = entry_dist < ROAD_WIDTH * 2.0 and exit_dist < ROAD_WIDTH * 2.0
		
		if abs(entry_idx - exit_idx) < 2 and not both_near_road:
			continue
		
		var road_segment_dist: float = 0.0
		var lo: int = mini(entry_idx, exit_idx)
		var hi: int = maxi(entry_idx, exit_idx)
		var prev_p: Vector3 = pts[lo]
		for k in range(lo + 1, hi + 1):
			road_segment_dist += prev_p.distance_to(pts[k])
			prev_p = pts[k]
		
		var total_cost: float = entry_dist + road_segment_dist * 0.7 + exit_dist
		
		if total_cost > direct_dist * 3.0:
			continue
		
		if total_cost < best_total_cost:
			best_total_cost = total_cost
			best_road = road
			best_entry_idx = entry_idx
			best_exit_idx = exit_idx
	
	if best_road.is_empty(): return []
	
	var road_pts: Array = best_road.get("smooth_points", [])
	var waypoints: Array = []
	
	var start_idx: int = best_entry_idx
	var end_idx: int = best_exit_idx
	
	if abs(start_idx - end_idx) < 2:
		waypoints.append(road_pts[start_idx])
		if start_idx != end_idx:
			waypoints.append(road_pts[end_idx])
		else:
			if end_idx + 1 < road_pts.size():
				waypoints.append(road_pts[end_idx + 1])
			elif end_idx - 1 >= 0:
				waypoints.append(road_pts[end_idx - 1])
		return waypoints
	
	var direction: int = 1 if end_idx > start_idx else -1
	
	const SAMPLE_DIST: float = 2.0
	var accumulated: float = 0.0
	var prev_pt: Vector3 = road_pts[start_idx]
	waypoints.append(road_pts[start_idx])
	
	var i: int = start_idx + direction
	while (direction > 0 and i <= end_idx) or (direction < 0 and i >= end_idx):
		accumulated += prev_pt.distance_to(road_pts[i])
		if accumulated >= SAMPLE_DIST:
			waypoints.append(road_pts[i])
			accumulated = 0.0
		prev_pt = road_pts[i]
		i += direction
	
	if waypoints.size() < 2 or waypoints[waypoints.size() - 1].distance_to(road_pts[end_idx]) > 1.0:
		waypoints.append(road_pts[end_idx])
	
	return waypoints

func delete_road(road_idx: int) -> void:
	"""Eliminar un camino."""
	if road_idx < 0 or road_idx >= placed_roads.size(): return
	var road: Dictionary = placed_roads[road_idx]
	var road_node = road["node"]
	if road_node and is_instance_valid(road_node):
		road_node.queue_free()
	if _bm:
		var to_remove = null
		for b in _bm.placed_buildings:
			if b.type == "road" and b.node == road_node:
				to_remove = b
				break
		if to_remove:
			_bm.placed_buildings.erase(to_remove)
	placed_roads.remove_at(road_idx)
	_rebuild_road_grid()
	
	if _gm:
		_gm.game_notification.emit( "🗑️ Camino eliminado", "info")

func _create_preview_container() -> void:
	_cleanup_preview()
	_preview_container = Node3D.new()
	_preview_container.name = "RoadPreview"
	add_child(_preview_container)
	
	_cost_label = Label3D.new()
	_cost_label.text = ""
	_cost_label.font_size = 24
	_cost_label.pixel_size = 0.005
	_cost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cost_label.no_depth_test = true
	_cost_label.modulate = Color(1, 1, 0.8, 0.9)
	_cost_label.visible = false
	_preview_container.add_child(_cost_label)

func _update_road_preview() -> void:
	"""Regenerar preview del camino con todos los puntos + mouse."""
	_clear_road_segments()
	
	var preview_pts: Array[Vector3] = _points.duplicate()
	
	if preview_pts.size() > 0:
		var last: Vector3 = preview_pts[preview_pts.size() - 1]
		if _mouse_pos.distance_to(last) > MIN_POINT_DIST * 0.5:
			preview_pts.append(_mouse_pos)
	else:
		preview_pts.append(_mouse_pos)
	
	if preview_pts.size() < 2: return
	
	var smooth: Array[Vector3] = _generate_smooth_path(preview_pts, PREVIEW_STEP)
	
	var preview_node: Node3D = _create_road_mesh_from_path(smooth, ROAD_WIDTH, true)
	_preview_container.add_child(preview_node)
	_preview_segments.append(preview_node)
	
	var total_len: float = 0.0
	for i in range(1, smooth.size()):
		total_len += smooth[i].distance_to(smooth[i - 1])
	
	if _cost_label and total_len > 1.0:
		var mid_idx: int = int(smooth.size() / 2.0)
		var mid: Vector3 = smooth[mid_idx] if mid_idx < smooth.size() else smooth[0]
		_cost_label.position = mid + Vector3(0, 2.5, 0)
		_cost_label.text = "📏 %.0fm  |  %d puntos" % [total_len, _points.size()]
		_cost_label.visible = true
		_cost_label.modulate = Color(0.4, 1.0, 0.4, 0.9)

func _clear_road_segments() -> void:
	for seg in _preview_segments:
		if is_instance_valid(seg):
			seg.queue_free()
	_preview_segments.clear()

func _cleanup_preview() -> void:
	_clear_road_segments()
	for marker in _point_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_point_markers.clear()
	if _preview_container and is_instance_valid(_preview_container):
		_preview_container.queue_free()
	_preview_container = null
	_cost_label = null

func _get_mouse_terrain_pos() -> Vector3:
	"""Raycast del mouse al terreno con convergencia iterativa.
	El plano Y=0 da XZ incorrecto si el terreno está elevado.
	Iteramos 3 veces para converger al punto real del terreno."""
	if not _camera: return Vector3.INF
	
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = _camera.project_ray_normal(mouse_pos)
	
	if dir.y >= -0.01: return Vector3.INF
	
	var plane_y: float = 0.0
	var hit: Vector3 = Vector3.ZERO
	for _i in range(3):
		var t: float = (plane_y - from.y) / dir.y
		hit = from + dir * t
		if _world:
			plane_y = _world.get_height(hit.x, hit.z)
			hit.y = plane_y
		else:
			break
	
	return hit

func serialize() -> Array:
	"""Serializar todos los caminos colocados."""
	var result: Array = []
	for road in placed_roads:
		var pts: Array = road.get("points", [])
		var serialized_pts: Array = []
		for p in pts:
			serialized_pts.append({"x": p.x, "y": p.y, "z": p.z})
		result.append({
			"points": serialized_pts,
		})
	return result

func deserialize(data: Array) -> void:
	"""Restaurar caminos desde datos serializados."""
	for road in placed_roads:
		var node = road.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	placed_roads.clear()
	
	if _bm:
		var to_remove: Array = []
		for b in _bm.placed_buildings:
			if b.type == "road":
				var node = b.node
				if node and is_instance_valid(node):
					node.queue_free()
				to_remove.append(b)
		for b in to_remove:
			_bm.placed_buildings.erase(b)
	
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
		if not _world:
			_world = get_node_or_null("/root/Main/WorldGenerator")
	if not _bm:
		_bm = get_node_or_null("/root/Main/BuildingManager")
	
	for road_data in data:
		var serialized_pts: Array = road_data.get("points", [])
		if serialized_pts.size() < 2: continue
		
		var pts: Array[Vector3] = []
		for sp in serialized_pts:
			var p := Vector3(sp.get("x", 0), sp.get("y", 0), sp.get("z", 0))
			if _world:
				p.y = _world.get_height(p.x, p.z)
			pts.append(p)
		
		var smooth_pts: Array[Vector3] = _generate_smooth_path(pts)
		var road_node: Node3D = _create_road_mesh_from_path(smooth_pts, ROAD_WIDTH, false)
		
		if _bm:
			_bm.add_child(road_node)
		else:
			add_child(road_node)
		
		var road_entry: Dictionary = {
			"points": pts,
			"smooth_points": smooth_pts,
			"node": road_node,
		}
		placed_roads.append(road_entry)
		
		if _bm:
			var mid_idx: int = int(smooth_pts.size() / 2.0)
			var mid_pos: Vector3 = smooth_pts[mid_idx] if mid_idx < smooth_pts.size() else smooth_pts[0]
			var road_building_data: Dictionary = {
				"name": "Camino", "icon": "🛤️", "cost": {},
				"provides": {}, "storage": {},
				"color": Color(0.55, 0.38, 0.18), "workers": 0,
			}
			var road_building := BuildingInstance.new()
			road_building.type = "road"
			road_building.position = mid_pos
			road_building.data = road_building_data
			road_building.node = road_node
			road_building.active = true
			_bm.placed_buildings.append(road_building)
	
	_rebuild_road_grid()
	# Los caminos de una partida cargada llegan después del reparto del detalle del suelo.
	var gd = get_node_or_null("/root/Main/WorldGenerator/GroundDetail")
	if gd and gd.has_method("_clear_roads"):
		gd._clear_roads(self)

func _rebuild_road_grid() -> void:
	"""Reconstruir grid espacial de caminos. Llamar cuando se añade/quita un camino."""
	if placed_roads.is_empty():
		_road_grid_ready = false
		return
	
	var min_x: float = INF
	var min_z: float = INF
	var max_x: float = -INF
	var max_z: float = -INF
	for road in placed_roads:
		var pts: Array = road.get("smooth_points", [])
		for p in pts:
			if p.x < min_x: min_x = p.x
			if p.z < min_z: min_z = p.z
			if p.x > max_x: max_x = p.x
			if p.z > max_z: max_z = p.z
	
	min_x -= 3.0
	min_z -= 3.0
	max_x += 3.0
	max_z += 3.0
	
	_road_grid_min_x = min_x
	_road_grid_min_z = min_z
	_road_grid_w = int(ceil((max_x - min_x) / ROAD_GRID_RES)) + 1
	_road_grid_h = int(ceil((max_z - min_z) / ROAD_GRID_RES)) + 1
	
	_road_grid.resize(_road_grid_w * _road_grid_h)
	_road_grid.fill(0)
	
	var mark_radius: float = ROAD_WIDTH * 0.5 + 0.5
	var mark_cells: int = int(ceil(mark_radius / ROAD_GRID_RES)) + 1
	
	for road in placed_roads:
		var pts: Array = road.get("smooth_points", [])
		for p in pts:
			var cx: int = int((p.x - min_x) / ROAD_GRID_RES)
			var cz: int = int((p.z - min_z) / ROAD_GRID_RES)
			for dx in range(-mark_cells, mark_cells + 1):
				for dz in range(-mark_cells, mark_cells + 1):
					var gx: int = cx + dx
					var gz: int = cz + dz
					if gx >= 0 and gx < _road_grid_w and gz >= 0 and gz < _road_grid_h:
						_road_grid[gz * _road_grid_w + gx] = 1
	
	_road_grid_ready = true

func is_on_road(x: float, z: float) -> bool:
	"""O(1) check: ¿hay un camino en la posición (x, z)?"""
	if not _road_grid_ready: return false
	var gx: int = int((x - _road_grid_min_x) / ROAD_GRID_RES)
	var gz: int = int((z - _road_grid_min_z) / ROAD_GRID_RES)
	if gx < 0 or gx >= _road_grid_w or gz < 0 or gz >= _road_grid_h:
		return false
	return _road_grid[gz * _road_grid_w + gx] == 1
