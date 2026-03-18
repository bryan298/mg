class_name PalisadePlacement
extends Node3D
## ═══════════════════════════════════════════════════════════
##  PalisadePlacement.gd — Construcción de empalizadas punto a punto
##  MISMA LÓGICA que RoadPlacement:
##  Click: añadir punto → Click: otro punto → Doble-Click/Enter: confirmar
##  Derecho: deshacer último punto — ESC: cancelar
##  Preview = malla ribbon ligera (1 solo mesh), NO ghosts individuales.
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

signal palisade_confirmed(count: int)
signal palisade_cancelled

# ── Config ──────────────────────────────────────────────
const MIN_POINT_DIST: float = 2.0       # Distancia mín entre puntos
const PALISADE_SPACING: float = 2.0     # Separación entre secciones al confirmar
const MAX_SECTIONS: int = 50            # Máximo secciones por trazo
const MAX_BUILD_DIST: float = 45.0      # Radio máximo de construcción
const MAX_SLOPE: float = 3.0            # Pendiente máxima
const WALL_HEIGHT: float = 2.8          # Altura visual del muro en preview
const WALL_THICKNESS: float = 0.35      # Grosor visual del muro en preview
const PREVIEW_STEP: float = 1.0         # Resolución del preview

# ── Estado ──────────────────────────────────────────────
enum State { IDLE, PLACING }
var state: State = State.IDLE

var _points: Array[Vector3] = []
var _mouse_pos: Vector3 = Vector3.ZERO
var _last_preview_mouse: Vector3 = Vector3.INF

# ── Nodos ───────────────────────────────────────────────
var _world: Node3D = null
var _camera: Camera3D = null
var _gm: Node = null
var _bm: Node = null

# ── Preview Visual ──────────────────────────────────────
var _preview_container: Node3D = null
var _preview_segments: Array = []         # Nodos de preview (mallas ribbon)
var _point_markers: Array[MeshInstance3D] = []
var _cost_label: Label3D = null
var _range_circle: MeshInstance3D = null

# ── Materiales ──────────────────────────────────────────
var _mat_preview: StandardMaterial3D
var _mat_marker: StandardMaterial3D


func _ready() -> void:
	# Material de preview del muro (verde semi-transparente con shading)
	_mat_preview = StandardMaterial3D.new()
	_mat_preview.albedo_color = Color(0.3, 0.7, 0.25, 0.5)
	_mat_preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_preview.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat_preview.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Material marcadores de punto (amarillo)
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
	return state != State.IDLE


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func start_palisade_placement() -> void:
	if state != State.IDLE:
		cancel_palisade()

	state = State.PLACING
	_points.clear()
	_last_preview_mouse = Vector3.INF
	_create_preview_container()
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


## ═══════════════════════════════════════════════════════════
##  PROCESS — Preview cada frame (igual que RoadPlacement)
## ═══════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if state == State.IDLE: return

	_camera = get_viewport().get_camera_3d()
	if not _camera: return

	var hit: Vector3 = _get_terrain_hit()
	if hit == Vector3.INF: return

	_mouse_pos = hit

	# Solo regenerar si el mouse se movió
	if _last_preview_mouse == Vector3.INF or _mouse_pos.distance_to(_last_preview_mouse) > 0.8:
		_last_preview_mouse = _mouse_pos
		_update_wall_preview()


## ═══════════════════════════════════════════════════════════
##  INPUT — Clicks, igual que RoadPlacement
## ═══════════════════════════════════════════════════════════

func _unhandled_input(event: InputEvent) -> void:
	if state == State.IDLE: return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.double_click:
				# Doble click = confirmar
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


## ═══════════════════════════════════════════════════════════
##  LÓGICA DE PUNTOS (copiada de RoadPlacement)
## ═══════════════════════════════════════════════════════════

func _add_point() -> void:
	var hit: Vector3 = _get_terrain_hit()
	if hit == Vector3.INF: return

	# No añadir si está muy cerca del último punto
	if _points.size() > 0:
		var last: Vector3 = _points[_points.size() - 1]
		if hit.distance_to(last) < MIN_POINT_DIST:
			return

	# Validar terreno básico
	if not _validate_terrain(hit):
		if _gm: _gm.game_notification.emit("❌ No se puede construir aquí", "danger")
		return

	_points.append(hit)
	_add_point_marker(hit)
	_last_preview_mouse = Vector3.INF  # forzar update
	_update_wall_preview()

	if _gm and _points.size() == 1:
		_gm.game_notification.emit(
			"🪵 Sigue poniendo puntos — Doble-Click/Enter: construir", "info")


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


## ═══════════════════════════════════════════════════════════
##  PREVIEW — UNA sola malla ribbon (como el camino)
## ═══════════════════════════════════════════════════════════

func _update_wall_preview() -> void:
	"""Regenerar preview de la muralla. UNA sola malla, no ghosts."""
	if not _preview_container: return
	_clear_wall_segments()

	# Lista de puntos: confirmados + mouse
	var preview_pts: Array[Vector3] = _points.duplicate()

	if preview_pts.size() > 0:
		var last: Vector3 = preview_pts[preview_pts.size() - 1]
		if _mouse_pos.distance_to(last) > MIN_POINT_DIST * 0.5:
			preview_pts.append(_mouse_pos)
	else:
		preview_pts.append(_mouse_pos)

	if preview_pts.size() < 2: return

	# Generar puntos interpolados a lo largo del trazado
	var smooth: Array[Vector3] = _interpolate_path(preview_pts)

	# Crear malla ribbon de muro
	var wall_node: Node3D = _create_wall_ribbon(smooth)
	_preview_container.add_child(wall_node)
	_preview_segments.append(wall_node)

	# Calcular info de costo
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

		# Dirección del muro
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

		# 4 vértices por fila: 2 abajo (front/back), 2 arriba (front/back)
		# Cara frontal
		var front_bot := Vector3(pos.x + perp.x * hw, base_y, pos.z + perp.y * hw)
		var front_top := Vector3(pos.x + perp.x * hw, base_y + WALL_HEIGHT, pos.z + perp.y * hw)
		# Cara trasera
		var back_bot := Vector3(pos.x - perp.x * hw, base_y, pos.z - perp.y * hw)
		var back_top := Vector3(pos.x - perp.x * hw, base_y + WALL_HEIGHT, pos.z - perp.y * hw)

		# Color con fade y puntas tipo afilado
		var alpha: float = 0.5
		var color_bot := Color(0.3, 0.65, 0.2, alpha)
		var color_top := Color(0.35, 0.8, 0.25, alpha * 0.7)

		# 4 vértices: idx = i*4 + 0..3
		st.set_color(color_bot)
		st.add_vertex(front_bot)  # i*4 + 0
		st.set_color(color_top)
		st.add_vertex(front_top)  # i*4 + 1
		st.set_color(color_bot)
		st.add_vertex(back_bot)   # i*4 + 2
		st.set_color(color_top)
		st.add_vertex(back_top)   # i*4 + 3

		# Conectar con fila anterior
		if i > 0:
			var c: int = i * 4
			var p: int = (i - 1) * 4
			# Cara frontal
			st.add_index(p + 0); st.add_index(p + 1); st.add_index(c + 0)
			st.add_index(c + 0); st.add_index(p + 1); st.add_index(c + 1)
			# Cara trasera
			st.add_index(p + 2); st.add_index(c + 2); st.add_index(p + 3)
			st.add_index(c + 2); st.add_index(c + 3); st.add_index(p + 3)
			# Tapa superior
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


## ═══════════════════════════════════════════════════════════
##  CONFIRMAR — Calcular posiciones y colocar blueprints
## ═══════════════════════════════════════════════════════════

func _confirm_palisade() -> void:
	"""Colocar empalizadas individuales en las posiciones calculadas."""
	if _points.size() < 2:
		if _gm: _gm.game_notification.emit("❌ Necesitas al menos 2 puntos", "danger")
		return
	if not _bm:
		cancel_palisade()
		return

	# Interpolar la ruta final
	var smooth: Array[Vector3] = _interpolate_path(_points)

	# Calcular longitud total
	var total_len: float = 0.0
	for i in range(1, smooth.size()):
		total_len += smooth[i].distance_to(smooth[i - 1])

	var num_sections: int = mini(int(total_len / PALISADE_SPACING), MAX_SECTIONS)
	if num_sections < 1: num_sections = 1

	var data: Dictionary = BD.get_building("palisade")
	var wood_per: int = data.get("cost", {}).get("wood", 8)
	var available_wood: int = _gm.resources.get("wood", 0) if _gm else 0
	var accumulated_cost: int = 0

	var placed: int = 0

	# Recorrer la curva a distancias equidistantes
	var spacing: float = total_len / float(num_sections)
	var acc_dist: float = 0.0
	var seg_idx: int = 0

	for i in range(num_sections):
		var target_dist: float = (float(i) + 0.5) * spacing

		while seg_idx < smooth.size() - 1:
			var p1: Vector3 = smooth[seg_idx]
			var p2: Vector3 = smooth[seg_idx + 1]
			var seg_len: float = p1.distance_to(p2)

			if acc_dist + seg_len >= target_dist:
				var t: float = (target_dist - acc_dist) / maxf(seg_len, 0.001)
				var pos: Vector3 = p1.lerp(p2, t)
				if _world: pos.y = _world.get_height(pos.x, pos.z)

				var dir2d := Vector2(p2.x - p1.x, p2.z - p1.z).normalized()
				var rot: float = atan2(dir2d.x, dir2d.y)

				accumulated_cost += wood_per
				if accumulated_cost > available_wood:
					break

				if _validate_terrain(pos):
					var site = _bm.place_blueprint("palisade", pos, rot)
					if site and not site.is_empty():
						placed += 1
				break

			acc_dist += seg_len
			seg_idx += 1

	if _gm and placed > 0:
		_gm.game_notification.emit(
			"🪵 ¡%d secciones de muralla programadas!" % placed, "success")

	palisade_confirmed.emit(placed)

	# Limpiar y reiniciar para seguir construyendo
	_cleanup_preview()
	_points.clear()
	_last_preview_mouse = Vector3.INF
	_create_preview_container()

	if _gm:
		_gm.game_notification.emit(
			"🪵 Sigue marcando puntos para más muralla — ESC: salir", "info")


## ═══════════════════════════════════════════════════════════
##  VALIDACIÓN
## ═══════════════════════════════════════════════════════════

func _validate_terrain(pos: Vector3) -> bool:
	if not _world: return true

	var ws: float = _world.world_size * 2.0
	if pos.x < 5 or pos.x > ws - 5 or pos.z < 5 or pos.z > ws - 5:
		return false
	if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
		return false

	# Pendiente
	var h_center: float = _world.get_height(pos.x, pos.z)
	for offset in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
		var h: float = _world.get_height(pos.x + offset.x, pos.z + offset.z)
		if abs(h - h_center) > MAX_SLOPE:
			return false

	# Radio de construcción
	if _bm:
		var camp: Vector3 = _bm.get_camp_pos()
		if Vector2(pos.x, pos.z).distance_to(Vector2(camp.x, camp.z)) > MAX_BUILD_DIST:
			return false

	return true


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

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
	if _preview_container and is_instance_valid(_preview_container):
		_preview_container.queue_free()
	_preview_container = null
	_cost_label = null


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
