class_name PalisadePlacement
extends Node3D

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

signal palisade_confirmed(count: int)
signal palisade_cancelled

const MIN_POINT_DIST: float = 1.0
const PALISADE_SPACING: float = 1.7
const MAX_SECTIONS: int = 50
const MAX_BUILD_DIST: float = 120.0
const MAX_SLOPE: float = 4.0
const WALL_HEIGHT: float = 2.8
const WALL_THICKNESS: float = 0.35
const PREVIEW_STEP: float = 1.0
const SNAP_RADIUS: float = 1.5
const SECTION_HALF_W: float = 1.05

enum State { IDLE, PLACING }
var state: State = State.IDLE

var _points: Array[Vector3] = []
var _mouse_pos: Vector3 = Vector3.ZERO
var _last_preview_mouse: Vector3 = Vector3.INF
var _snap_pos: Vector3 = Vector3.INF
var _is_snapping: bool = false

var _world: Node3D = null
var _camera: Camera3D = null
var _gm: Node = null
var _bm: Node = null

var _preview_container: Node3D = null
var _preview_segments: Array = []
var _point_markers: Array[MeshInstance3D] = []
var _cost_label: Label3D = null
var _range_circle: MeshInstance3D = null
var _cursor_marker: Node3D = null
var _cursor_time: float = 0.0

var _mat_preview: StandardMaterial3D
var _mat_preview_red: StandardMaterial3D
var _mat_marker: StandardMaterial3D
var _preview_log_mesh: CylinderMesh
var _preview_beam_mesh: BoxMesh

func _ready() -> void:
	_mat_preview = StandardMaterial3D.new()
	_mat_preview.albedo_color = Color(0.3, 0.7, 0.25, 0.45)
	_mat_preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_preview.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat_preview.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_preview_red = StandardMaterial3D.new()
	_mat_preview_red.albedo_color = Color(0.8, 0.2, 0.15, 0.45)
	_mat_preview_red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_preview_red.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat_preview_red.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_marker = StandardMaterial3D.new()
	_mat_marker.albedo_color = Color(1.0, 0.9, 0.3, 0.8)
	_mat_marker.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_preview_log_mesh = CylinderMesh.new()
	_preview_log_mesh.top_radius = 0.0
	_preview_log_mesh.bottom_radius = 0.14
	_preview_log_mesh.height = 2.8
	_preview_log_mesh.radial_segments = 4

	_preview_beam_mesh = BoxMesh.new()
	_preview_beam_mesh.size = Vector3(2.2, 0.10, 0.10)

	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	var svc: Node = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	_bm = get_node_or_null("/root/Main/BuildingManager")

func is_active() -> bool:
	return state != State.IDLE

func start_palisade_placement() -> void:
	if state != State.IDLE:
		cancel_palisade()

	state = State.PLACING
	_points.clear()
	_last_preview_mouse = Vector3.INF
	_cursor_time = 0.0
	_create_preview_container()
	_create_cursor_marker()
	_show_range_circle()

	if _gm:
		_gm.game_notification.emit(
			"🪵 Click: marcar puntos de la muralla — Doble-Click/Enter: construir — ESC: cancelar", "info")

func cancel_palisade() -> void:
	state = State.IDLE
	_points.clear()
	_cleanup_preview()
	_hide_range_circle()
	palisade_cancelled.emit()

func _process(delta: float) -> void:
	if state == State.IDLE: return

	_camera = get_viewport().get_camera_3d()
	if not _camera: return

	var hit: Vector3 = _get_terrain_hit()
	if hit == Vector3.INF: return

	_snap_pos = _find_snap_point(hit)
	_is_snapping = _snap_pos != Vector3.INF

	_mouse_pos = _snap_pos if _is_snapping else hit

	_cursor_time += delta
	_update_cursor_marker(_mouse_pos)

	if _last_preview_mouse == Vector3.INF or _mouse_pos.distance_to(_last_preview_mouse) > 0.15:
		_last_preview_mouse = _mouse_pos
		_update_wall_preview()

func _unhandled_input(event: InputEvent) -> void:
	if state == State.IDLE: return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.double_click:
				if _points.size() >= 2:
					_confirm_palisade()
			else:
				_add_point()
			get_viewport().set_input_as_handled()

		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_undo_last_point()
			get_viewport().set_input_as_handled()

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			cancel_palisade()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _points.size() >= 2:
				_confirm_palisade()
				get_viewport().set_input_as_handled()

func _add_point() -> void:
	var hit: Vector3 = _get_terrain_hit()
	if hit == Vector3.INF: return

	var point: Vector3 = _snap_pos if _is_snapping else hit

	if _points.size() > 0:
		var last: Vector3 = _points[_points.size() - 1]
		if point.distance_to(last) < MIN_POINT_DIST:
			return

	if not _is_snapping and not _validate_terrain(point):
		if _gm: _gm.game_notification.emit("❌ No se puede construir aquí", "danger")
		return

	_points.append(point)
	_add_point_marker(point)
	_last_preview_mouse = Vector3.INF
	_update_wall_preview()

	if _gm and _points.size() == 1:
		var msg: String = "🪵 Sigue poniendo puntos — Doble-Click/Enter: construir"
		if _is_snapping:
			msg = "🔗 Conectado a empalizada existente — sigue la muralla"
		_gm.game_notification.emit(msg, "info")

func _undo_last_point() -> void:
	if _points.size() > 0:
		_points.pop_back()
		if _point_markers.size() > 0:
			var marker = _point_markers.pop_back()
			if is_instance_valid(marker):
				marker.queue_free()
		_last_preview_mouse = Vector3.INF
		_update_wall_preview()
	elif _points.size() == 0:
		cancel_palisade()

func _add_point_marker(pos: Vector3) -> void:
	if not _preview_container: return
	var marker := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.35
	mesh.bottom_radius = 0.35
	mesh.height = 0.08
	mesh.radial_segments = 12
	marker.mesh = mesh
	marker.material_override = _mat_marker
	marker.position = pos + Vector3(0, 0.1, 0)
	_preview_container.add_child(marker)
	_point_markers.append(marker)

func _find_snap_point(pos: Vector3) -> Vector3:
	"""Buscar punto de snap a empalizadas y puertas existentes.
	Prioridad: 1) Extremos de muro/puerta  2) Punto más cercano sobre el borde.
	Retorna Vector3.INF si no hay snap cercano."""
	if not _bm: return Vector3.INF
	
	var best_pos: Vector3 = Vector3.INF
	var best_dist: float = SNAP_RADIUS
	
	var endpoints: Array[Vector3] = []
	var wall_segments: Array = []
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		if b.type == "palisade":
			var ep: Dictionary = _get_section_endpoints(b.position, b.rotation_y)
			endpoints.append(ep.left)
			endpoints.append(ep.right)
			wall_segments.append({"from": ep.left, "to": ep.right})
		elif b.type == "palisade_gate":
			var gate_pts: Array[Vector3] = _get_gate_snap_points(b.position, b.rotation_y)
			for gp in gate_pts:
				endpoints.append(gp)
	
	for s in _bm.construction_sites:
		if s.type == "palisade":
			var ep: Dictionary = _get_section_endpoints(s.position, s.rotation_y)
			endpoints.append(ep.left)
			endpoints.append(ep.right)
			wall_segments.append({"from": ep.left, "to": ep.right})
		elif s.type == "palisade_gate":
			var gate_pts: Array[Vector3] = _get_gate_snap_points(s.position, s.rotation_y)
			for gp in gate_pts:
				endpoints.append(gp)
	
	for ep in endpoints:
		var d: float = Vector2(pos.x - ep.x, pos.z - ep.z).length()
		if d < best_dist:
			best_dist = d
			best_pos = ep
	
	if best_pos != Vector3.INF:
		return best_pos
	
	for seg in wall_segments:
		var closest: Vector3 = _closest_point_on_segment(pos, seg.from, seg.to)
		var d: float = Vector2(pos.x - closest.x, pos.z - closest.z).length()
		if d < best_dist:
			best_dist = d
			best_pos = closest
	
	return best_pos

const GATE_SNAP_OFFSET: float = 1.2

func _get_gate_snap_points(pos: Vector3, rot_y: float) -> Array[Vector3]:
	"""Calcular los 2 puntos de snap (costados) de una puerta de empalizada.
	Son los puntos exteriores donde la empalizada se conecta a la puerta."""
	var dx: float = cos(rot_y) * GATE_SNAP_OFFSET
	var dz: float = -sin(rot_y) * GATE_SNAP_OFFSET
	var h: float = pos.y
	if _world:
		h = _world.get_height(pos.x - dx, pos.z - dz)
	var left: Vector3 = Vector3(pos.x - dx, h, pos.z - dz)
	if _world:
		h = _world.get_height(pos.x + dx, pos.z + dz)
	var right: Vector3 = Vector3(pos.x + dx, h, pos.z + dz)
	return [left, right]

func _get_section_endpoints(pos: Vector3, rot_y: float) -> Dictionary:
	"""Calcular los dos extremos de una sección de empalizada."""
	var dx: float = cos(rot_y) * SECTION_HALF_W
	var dz: float = -sin(rot_y) * SECTION_HALF_W
	return {
		"left": Vector3(pos.x - dx, pos.y, pos.z - dz),
		"right": Vector3(pos.x + dx, pos.y, pos.z + dz)
	}

func _closest_point_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	"""Punto más cercano de p sobre el segmento a→b (en 2D, XZ)."""
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.001: return a
	var t: float = clampf(ap.dot(ab) / ab_len_sq, 0.0, 1.0)
	var result := Vector3(a.x + ab.x * t, a.y, a.z + ab.y * t)
	if _world: result.y = _world.get_height(result.x, result.z)
	return result

func _update_wall_preview() -> void:
	"""Regenerar preview de la muralla. UNA sola malla ribbon."""
	if not _preview_container: return
	_clear_wall_segments()

	var preview_pts: Array[Vector3] = _points.duplicate()

	if preview_pts.size() > 0:
		var last: Vector3 = preview_pts[preview_pts.size() - 1]
		if _mouse_pos.distance_to(last) > MIN_POINT_DIST * 0.5:
			preview_pts.append(_mouse_pos)
	else:
		preview_pts.append(_mouse_pos)

	if preview_pts.size() < 2: return

	var smooth: Array[Vector3] = _interpolate_path(preview_pts)

	var wall_node: Node3D = _create_wall_ribbon(smooth)
	_preview_container.add_child(wall_node)
	_preview_segments.append(wall_node)

	var total_len: float = 0.0
	for i in range(1, smooth.size()):
		total_len += smooth[i].distance_to(smooth[i - 1])

	var num_sections: int = mini(int(total_len / PALISADE_SPACING), MAX_SECTIONS)
	var data: Dictionary = BD.get_building("palisade")
	var wood_per: int = data.get("cost", {}).get("wood", 8)
	var total_cost: int = num_sections * wood_per
	var available_wood: int = _gm.resources.get("wood", 0) if _gm else 0

	if _cost_label and total_len > 1.0:
		var mid_idx: int = int(smooth.size() / 2.0)
		var mid: Vector3 = smooth[mid_idx] if mid_idx < smooth.size() else smooth[0]
		_cost_label.position = mid + Vector3(0, WALL_HEIGHT + 1.0, 0)
		_cost_label.text = "🪵 %d/%d  (%d secciones)" % [total_cost, available_wood, num_sections]
		_cost_label.visible = true
		_cost_label.modulate = Color(0.3, 1.0, 0.4, 0.9) if total_cost <= available_wood else Color(1.0, 0.3, 0.2, 0.9)

func _interpolate_path(pts: Array[Vector3]) -> Array[Vector3]:
	"""Subdividir los segmentos a resolución uniforme."""
	if pts.size() < 2: return pts.duplicate()

	var result: Array[Vector3] = []
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var dist: float = a.distance_to(b)
		var steps: int = maxi(2, int(dist / PREVIEW_STEP))
		for s in range(steps):
			var t: float = float(s) / float(steps)
			var p: Vector3 = a.lerp(b, t)
			if _world: p.y = _world.get_height(p.x, p.z)
			result.append(p)
	var last_p: Vector3 = pts[-1]
	if _world: last_p.y = _world.get_height(last_p.x, last_p.z)
	result.append(last_p)
	return result

func _create_wall_ribbon(path_pts: Array[Vector3]) -> Node3D:
	"""Crear malla ribbon vertical (muro) — UN SOLO MESH LIGERO."""
	var wall_parent := Node3D.new()
	wall_parent.name = "WallPreview"
	if path_pts.size() < 2: return wall_parent

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hw: float = WALL_THICKNESS / 2.0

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

		var base_y: float = pos.y
		if _world: base_y = _world.get_height(pos.x, pos.z)

		var front_bot := Vector3(pos.x + perp.x * hw, base_y, pos.z + perp.y * hw)
		var front_top := Vector3(pos.x + perp.x * hw, base_y + WALL_HEIGHT, pos.z + perp.y * hw)
		var back_bot := Vector3(pos.x - perp.x * hw, base_y, pos.z - perp.y * hw)
		var back_top := Vector3(pos.x - perp.x * hw, base_y + WALL_HEIGHT, pos.z - perp.y * hw)

		var alpha: float = 0.5
		var color_bot := Color(0.3, 0.65, 0.2, alpha)
		var color_top := Color(0.35, 0.8, 0.25, alpha * 0.7)

		st.set_color(color_bot)
		st.add_vertex(front_bot)
		st.set_color(color_top)
		st.add_vertex(front_top)
		st.set_color(color_bot)
		st.add_vertex(back_bot)
		st.set_color(color_top)
		st.add_vertex(back_top)

		if i > 0:
			var c: int = i * 4
			var p: int = (i - 1) * 4
			st.add_index(p + 0); st.add_index(p + 1); st.add_index(c + 0)
			st.add_index(c + 0); st.add_index(p + 1); st.add_index(c + 1)
			st.add_index(p + 2); st.add_index(c + 2); st.add_index(p + 3)
			st.add_index(c + 2); st.add_index(c + 3); st.add_index(p + 3)
			st.add_index(p + 1); st.add_index(p + 3); st.add_index(c + 1)
			st.add_index(c + 1); st.add_index(p + 3); st.add_index(c + 3)

	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mi.material_override = mat

	wall_parent.add_child(mi)
	return wall_parent

func _confirm_palisade() -> void:
	"""Colocar postes en waypoints + segmentos rectos entre ellos."""
	if _points.size() < 2:
		if _gm: _gm.game_notification.emit("❌ Necesitas al menos 2 puntos", "danger")
		return
	if not _bm:
		cancel_palisade()
		return

	var data_wall: Dictionary = BD.get_building("palisade")
	var data_post: Dictionary = BD.get_building("palisade_post")
	var wood_per_wall: int = data_wall.get("cost", {}).get("wood", 8)
	var wood_per_post: int = data_post.get("cost", {}).get("wood", 4)
	var available_wood: int = _gm.resources.get("wood", 0) if _gm else 0
	var accumulated_cost: int = 0
	var placed: int = 0

	for pi in range(_points.size()):
		var pos: Vector3 = _points[pi]
		if _world: pos.y = _world.get_height(pos.x, pos.z)

		accumulated_cost += wood_per_post
		if accumulated_cost > available_wood:
			break

		if _validate_terrain(pos):
			var site = _bm.place_blueprint("palisade_post", pos, 0.0)
			if site and not site.is_empty():
				placed += 1

	var centroid := Vector3.ZERO
	for pt in _points:
		centroid += pt
	centroid /= float(_points.size())

	for pi in range(_points.size() - 1):
		var p_start: Vector3 = _points[pi]
		var p_end: Vector3 = _points[pi + 1]
		if _world:
			p_start.y = _world.get_height(p_start.x, p_start.z)
			p_end.y = _world.get_height(p_end.x, p_end.z)

		var seg_vec: Vector3 = p_end - p_start
		var seg_len: float = Vector2(seg_vec.x, seg_vec.z).length()
		if seg_len < PALISADE_SPACING * 0.5:
			continue

		var dir2d := Vector2(seg_vec.x, seg_vec.z).normalized()
		var rot: float = atan2(dir2d.x, dir2d.y) + PI * 0.5

		var seg_mid := (p_start + p_end) * 0.5
		var to_center := Vector2(centroid.x - seg_mid.x, centroid.z - seg_mid.z)
		var local_z_world := Vector2(sin(rot), cos(rot))
		if local_z_world.dot(to_center) < 0:
			rot += PI

		var post_gap: float = 0.3
		var usable_len: float = seg_len - post_gap * 2.0
		if usable_len < PALISADE_SPACING * 0.5:
			continue

		var num_walls: int = mini(int(usable_len / PALISADE_SPACING), MAX_SECTIONS)
		if num_walls < 1: num_walls = 1

		var wall_spacing: float = usable_len / float(num_walls)

		for wi in range(num_walls):
			var t: float = (post_gap + (float(wi) + 0.5) * wall_spacing) / maxf(seg_len, 0.001)
			var pos: Vector3 = p_start.lerp(p_end, t)
			if _world: pos.y = _world.get_height(pos.x, pos.z)

			accumulated_cost += wood_per_wall
			if accumulated_cost > available_wood:
				break

			if _validate_terrain(pos):
				var site = _bm.place_blueprint("palisade", pos, rot)
				if site and not site.is_empty():
					placed += 1

	if _gm and placed > 0:
		_gm.game_notification.emit(
			"🪵 ¡%d secciones de muralla programadas!" % placed, "success")

	palisade_confirmed.emit(placed)

	_cleanup_preview()
	_points.clear()
	_last_preview_mouse = Vector3.INF
	_create_preview_container()
	_create_cursor_marker()

	if _gm:
		_gm.game_notification.emit(
			"🪵 Sigue marcando puntos para más muralla — ESC: salir", "info")

func _validate_terrain(pos: Vector3) -> bool:
	if not _world: return true

	var ws: float = _world.world_size * 2.0
	if pos.x < 5 or pos.x > ws - 5 or pos.z < 5 or pos.z > ws - 5:
		return false
	if not PlacementRules.is_dry_land(get_tree(), _world, pos):
		return false
	if _bm:
		# No atravesar casas ni talleres, y no duplicar postes sobre una muralla existente.
		if PlacementRules.near_building(_bm, pos, 2.2, PlacementRules.WALL_TYPES):
			return false
		for b in _bm.placed_buildings:
			if b.active and b.type in PlacementRules.WALL_TYPES and Vector2(b.position.x, b.position.z).distance_to(Vector2(pos.x, pos.z)) < 0.8:
				return false
		# También sobre las murallas que todavía son obra: repetir un trazo encima de
		# uno sin terminar duplicaba los postes.
		for site in _bm.construction_sites:
			if site.type in PlacementRules.WALL_TYPES and Vector2(site.position.x, site.position.z).distance_to(Vector2(pos.x, pos.z)) < 0.8:
				return false

	var h_center: float = _world.get_height(pos.x, pos.z)
	for offset in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
		var h: float = _world.get_height(pos.x + offset.x, pos.z + offset.z)
		if abs(h - h_center) > MAX_SLOPE:
			return false

	if _bm:
		var camp: Vector3 = _bm.get_camp_pos()
		if Vector2(pos.x, pos.z).distance_to(Vector2(camp.x, camp.z)) > MAX_BUILD_DIST:
			return false

	return true

func _get_terrain_hit() -> Vector3:
	if not _camera: return Vector3.INF
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = _camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01: return Vector3.INF
	var t: float = -from.y / dir.y
	var hit: Vector3 = from + dir * t
	if _world: hit.y = _world.get_height(hit.x, hit.z)
	return hit

func _create_preview_container() -> void:
	_cleanup_preview()
	_preview_container = Node3D.new()
	_preview_container.name = "PalisadePreview"
	add_child(_preview_container)

	_cost_label = Label3D.new()
	_cost_label.text = ""
	_cost_label.font_size = 22
	_cost_label.pixel_size = 0.005
	_cost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_cost_label.no_depth_test = true
	_cost_label.modulate = Color(1, 1, 0.8, 0.9)
	_cost_label.visible = false
	_preview_container.add_child(_cost_label)

func _clear_wall_segments() -> void:
	for seg in _preview_segments:
		if is_instance_valid(seg):
			seg.queue_free()
	_preview_segments.clear()

func _cleanup_preview() -> void:
	_clear_wall_segments()
	for marker in _point_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_point_markers.clear()
	if _cursor_marker and is_instance_valid(_cursor_marker):
		_cursor_marker.queue_free()
		_cursor_marker = null
	if _preview_container and is_instance_valid(_preview_container):
		_preview_container.queue_free()
	_preview_container = null
	_cost_label = null

func _create_cursor_marker() -> void:
	"""Crear marcador visual del cursor (círculo + poste) para feedback."""
	if _cursor_marker and is_instance_valid(_cursor_marker):
		_cursor_marker.queue_free()

	_cursor_marker = Node3D.new()
	_cursor_marker.name = "CursorMarker"

	var disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 1.2
	disc_mesh.bottom_radius = 1.2
	disc_mesh.height = 0.05
	disc_mesh.radial_segments = 16
	disc.mesh = disc_mesh
	disc.name = "Disc"
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(0.3, 0.8, 0.3, 0.35)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc.material_override = disc_mat
	disc.position.y = 0.05
	_cursor_marker.add_child(disc)

	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.04
	pole_mesh.bottom_radius = 0.06
	pole_mesh.height = 3.0
	pole_mesh.radial_segments = 6
	pole.mesh = pole_mesh
	pole.name = "Pole"
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.4, 0.9, 0.4, 0.6)
	pole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pole.material_override = pole_mat
	pole.position.y = 1.5
	_cursor_marker.add_child(pole)

	var icon := Label3D.new()
	icon.text = "🪵"
	icon.name = "Icon"
	icon.font_size = 32
	icon.pixel_size = 0.005
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.no_depth_test = true
	icon.modulate = Color(1, 1, 1, 0.9)
	icon.position.y = 3.3
	_cursor_marker.add_child(icon)

	add_child(_cursor_marker)

func _update_cursor_marker(pos: Vector3) -> void:
	"""Mover cursor marker al mouse y actualizar color según estado."""
	if not _cursor_marker or not is_instance_valid(_cursor_marker): return

	_cursor_marker.position = pos

	var speed: float = 5.0 if _is_snapping else 3.0
	var pulse: float = 0.9 + sin(_cursor_time * speed) * 0.15
	var scale_mult: float = 1.3 if _is_snapping else 1.0
	_cursor_marker.scale = Vector3(pulse * scale_mult, 1.0, pulse * scale_mult)

	var disc: MeshInstance3D = _cursor_marker.get_node_or_null("Disc")
	var pole: MeshInstance3D = _cursor_marker.get_node_or_null("Pole")
	var icon: Label3D = _cursor_marker.get_node_or_null("Icon")

	var alpha_pulse: float = 0.3 + sin(_cursor_time * speed) * 0.1

	if _is_snapping:
		if disc and disc.material_override:
			disc.material_override.albedo_color = Color(0.15, 0.7, 0.9, alpha_pulse + 0.1)
		if pole and pole.material_override:
			pole.material_override.albedo_color = Color(0.2, 0.8, 1.0, 0.7)
		if icon:
			icon.text = "🔗"
	else:
		var valid: bool = _validate_terrain(pos)
		if valid:
			if disc and disc.material_override:
				disc.material_override.albedo_color = Color(0.3, 0.8, 0.3, alpha_pulse)
			if pole and pole.material_override:
				pole.material_override.albedo_color = Color(0.4, 0.9, 0.4, 0.5)
		else:
			if disc and disc.material_override:
				disc.material_override.albedo_color = Color(0.8, 0.2, 0.15, alpha_pulse)
			if pole and pole.material_override:
				pole.material_override.albedo_color = Color(0.9, 0.3, 0.2, 0.5)
		if icon:
			icon.text = "🪵"

func _show_range_circle() -> void:
	if _range_circle: _range_circle.queue_free()
	if not _bm: return

	var mesh := TorusMesh.new()
	mesh.inner_radius = MAX_BUILD_DIST - 0.5
	mesh.outer_radius = MAX_BUILD_DIST + 0.5
	mesh.rings = 64
	mesh.ring_segments = 3

	_range_circle = MeshInstance3D.new()
	_range_circle.mesh = mesh
	_range_circle.position = _bm.get_camp_pos() + Vector3(0, 0.3, 0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.75, 0.2, 0.15)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_range_circle.material_override = mat

	add_child(_range_circle)

func _hide_range_circle() -> void:
	if _range_circle:
		_range_circle.queue_free()
		_range_circle = null
