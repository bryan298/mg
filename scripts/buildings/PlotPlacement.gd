class_name PlotPlacement
extends Node3D
## ═══════════════════════════════════════════════════════════
##  PlotPlacement.gd — Parcelas con 4 puntos estilo Manor Lords
##  Click 1→2→3→4 define cualquier cuadrilátero
##  La casa va en el frente (puntos 1-2), el resto es patio
## ═══════════════════════════════════════════════════════════

signal plot_confirmed(plot_data: Dictionary)
signal plot_cancelled

enum Phase {IDLE, P1, P2, P3, P4}

var phase: Phase = Phase.IDLE
var _world: Node3D = null
var _camera: Camera3D = null
var _bm: Node = null
var _gm: Node = null
var _road_placer: Node = null

var _points: Array[Vector3] = [] # Puntos fijos colocados
var _last_mouse_pos: Vector3 = Vector3.INF  # O-03: Cache para evitar regenerar preview cada frame

# ── Visuales ────────────────────────────────────────────
var _preview: Node3D = null # Se limpia cada frame
var _fixed: Node3D = null # Estacas y líneas fijas
var _label: Label3D = null

const DOT_SPACING: float = 0.6
const DOT_SIZE: float = 0.06
const FENCE_COST_PER_M: float = 0.33

# Pre-created materials and mesh (reusable, avoid per-frame allocation)
var _dot_mat_solid: StandardMaterial3D = null
var _dot_mat_faint: StandardMaterial3D = null
var _dot_mesh: BoxMesh = null


func _ready() -> void:
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	_bm = get_node_or_null("/root/Main/BuildingManager")
	var svc: Node = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	_road_placer = get_node_or_null("/root/Main/RoadPlacement")
	
	# Pre-crear materiales y mesh reutilizables para los dots
	_dot_mat_solid = StandardMaterial3D.new()
	_dot_mat_solid.albedo_color = Color(0.95, 0.85, 0.4)
	_dot_mat_solid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	_dot_mat_faint = StandardMaterial3D.new()
	_dot_mat_faint.albedo_color = Color(0.7, 0.6, 0.3, 0.4)
	_dot_mat_faint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_mat_faint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	
	_dot_mesh = BoxMesh.new()
	_dot_mesh.size = Vector3(DOT_SIZE, DOT_SIZE, DOT_SIZE)


## ═══════════════════════════════════════════════════════════
##  API
## ═══════════════════════════════════════════════════════════

func start_plot_placement() -> void:
	cancel()
	phase = Phase.P1
	_points = []
	
	_preview = Node3D.new()
	_preview.name = "Preview"
	add_child(_preview)
	
	_fixed = Node3D.new()
	_fixed.name = "Fixed"
	add_child(_fixed)
	
	_label = Label3D.new()
	_label.font_size = 18
	_label.pixel_size = 0.004
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.modulate = Color(1, 1, 0.85, 0.95)
	_label.outline_size = 8
	_label.outline_modulate = Color(0, 0, 0, 0.7)
	_label.visible = false
	add_child(_label)
	
	_notify("🏠 Punto 1: Marca la esquina frontal izquierda")

func cancel() -> void:
	phase = Phase.IDLE
	_points = []
	_last_mouse_pos = Vector3.INF
	if _preview: _preview.queue_free(); _preview = null
	if _fixed: _fixed.queue_free(); _fixed = null
	if _label: _label.queue_free(); _label = null
	plot_cancelled.emit()

func is_active() -> bool:
	return phase != Phase.IDLE


## ═══════════════════════════════════════════════════════════
##  PROCESS — Preview dinámico
## ═══════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if phase == Phase.IDLE: return
	_camera = get_viewport().get_camera_3d()
	if not _camera: return
	var mouse: Vector3 = _mouse_pos()
	if mouse == Vector3.ZERO: return
	
	# O-03 FIX: Solo regenerar preview si el mouse se movió significativamente
	if _last_mouse_pos != Vector3.INF and mouse.distance_to(_last_mouse_pos) < 0.5:
		return
	_last_mouse_pos = mouse
	
	# Limpiar preview dinámico
	if _preview:
		for c in _preview.get_children(): c.queue_free()
	
	match phase:
		Phase.P1:
			# Solo estaca en el mouse
			_add_stake(_preview, mouse, Color(0.95, 0.85, 0.4))
		
		Phase.P2:
			# Línea punteada P1 → mouse + estaca
			_draw_dots(_preview, _points[0], mouse, Color(0.95, 0.85, 0.4))
			_add_stake(_preview, mouse, Color(0.95, 0.85, 0.4))
			_show_label((_points[0] + mouse) / 2.0, "%.1f m" % _points[0].distance_to(mouse))
		
		Phase.P3:
			# Líneas: P1→P2 fija, P2→mouse dinámica, mouse→P1 punteada tenue
			_draw_dots(_preview, _points[1], mouse, Color(0.95, 0.85, 0.4))
			_draw_dots(_preview, mouse, _points[0], Color(0.7, 0.6, 0.3, 0.4))
			_add_stake(_preview, mouse, Color(0.95, 0.85, 0.4))
			_add_fill_preview([_points[0], _points[1], mouse])
			_show_area_label([_points[0], _points[1], mouse], mouse)
		
		Phase.P4:
			# Líneas: P2→P3 fija, P3→mouse, mouse→P1 cierra
			_draw_dots(_preview, _points[2], mouse, Color(0.95, 0.85, 0.4))
			_draw_dots(_preview, mouse, _points[0], Color(0.95, 0.85, 0.4))
			_add_stake(_preview, mouse, Color(0.95, 0.85, 0.4))
			_add_fill_preview([_points[0], _points[1], _points[2], mouse])
			# Ghost de casa
			_add_house_ghost([_points[0], _points[1], _points[2], mouse])
			# Línea divisoria casa/patio
			_add_divider([_points[0], _points[1], _points[2], mouse])
			_show_cost_label([_points[0], _points[1], _points[2], mouse])


func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.IDLE: return
	
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit: Vector3 = _mouse_pos()
			if hit == Vector3.ZERO: return
			
			match phase:
				Phase.P1:
					# Snap punto 1 al borde del camino
					hit = _snap_to_road_edge(hit)
					_points.append(hit)
					_add_stake(_fixed, hit, Color(0.95, 0.85, 0.4))
					phase = Phase.P2
					_notify("🏠 Punto 2: Esquina frontal derecha")
				
				Phase.P2:
					# Snap punto 2 al borde del camino
					hit = _snap_to_road_edge(hit)
					_points.append(hit)
					_add_stake(_fixed, hit, Color(0.95, 0.85, 0.4))
					_draw_dots(_fixed, _points[0], _points[1], Color(0.95, 0.85, 0.4))
					phase = Phase.P3
					_notify("🏠 Punto 3: Esquina trasera derecha")
				
				Phase.P3:
					# No permitir sobre el camino
					if _is_on_road(hit):
						_notify("❌ No se puede poner sobre el camino")
						return
					_points.append(hit)
					_add_stake(_fixed, hit, Color(0.95, 0.85, 0.4))
					_draw_dots(_fixed, _points[1], _points[2], Color(0.95, 0.85, 0.4))
					phase = Phase.P4
					_notify("🏠 Punto 4: Esquina trasera izquierda (cierra)")
				
				Phase.P4:
					# No permitir sobre el camino
					if _is_on_road(hit):
						_notify("❌ No se puede poner sobre el camino")
						return
					_points.append(hit)
					_confirm_plot()
			
			get_viewport().set_input_as_handled()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			get_viewport().set_input_as_handled()
	
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()


## ═══════════════════════════════════════════════════════════
##  CONFIRMAR
## ═══════════════════════════════════════════════════════════

func _confirm_plot() -> void:
	if _points.size() < 4: return
	
	var corners: Array[Vector3] = []
	for p in _points:
		var c: Vector3 = p
		if _world: c.y = _world.get_height(c.x, c.z) + 0.05
		corners.append(c)
	
	var front_dir: Vector3 = (corners[1] - corners[0]).normalized()
	var house_pos: Vector3 = (corners[0] + corners[1]) / 2.0
	var perp: Vector3 = (corners[3] - corners[0]).normalized()
	house_pos += perp * 1.5
	if _world: house_pos.y = _world.get_height(house_pos.x, house_pos.z)
	
	var cost: Dictionary = _calc_cost(corners)
	var perim: float = _perimeter(corners)
	
	var plot_data: Dictionary = {
		"corners": corners,
		"house_pos": house_pos,
		"front_dir": front_dir,
		"depth": corners[0].distance_to(corners[3]),
		"front_width": corners[0].distance_to(corners[1]),
		"cost": cost,
		"perimeter": perim,
		"area": _area(corners),
	}
	
	if _bm and _bm.has_method("place_house_plot"):
		var site = _bm.place_house_plot(plot_data)
		if not site.is_empty():
			plot_confirmed.emit(plot_data)
	cancel()


## ═══════════════════════════════════════════════════════════
##  GEOMETRÍA
## ═══════════════════════════════════════════════════════════

func _perimeter(pts: Array) -> float:
	var p: float = 0.0
	for i in range(pts.size()):
		p += Vector3(pts[i]).distance_to(Vector3(pts[(i + 1) % pts.size()]))
	return p

func _area(pts: Array) -> float:
	# Shoelace en XZ
	if pts.size() < 3: return 0.0
	var a: float = 0.0
	for i in range(pts.size()):
		var j: int = (i + 1) % pts.size()
		a += Vector3(pts[i]).x * Vector3(pts[j]).z
		a -= Vector3(pts[j]).x * Vector3(pts[i]).z
	return absf(a) / 2.0

func _calc_cost(pts: Array) -> Dictionary:
	var perim: float = _perimeter(pts)
	var fence_w: int = ceili(perim * FENCE_COST_PER_M)
	var ar: float = _area(pts)
	var bonus: int = 0
	if ar > 60.0: bonus = 3
	elif ar > 40.0: bonus = 2
	elif ar > 25.0: bonus = 1
	return {"wood": 10 + fence_w + bonus, "stone": 5, "housing_bonus": bonus}

func _mouse_pos() -> Vector3:
	if not _camera: return Vector3.ZERO
	var m: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(m)
	var dir: Vector3 = _camera.project_ray_normal(m)
	if dir.y >= -0.01: return Vector3.ZERO
	var t: float = - from.y / dir.y
	var hit: Vector3 = from + dir * t
	if _world: hit.y = _world.get_height(hit.x, hit.z)
	return hit


const PLOT_ROAD_SNAP_DIST: float = 5.0  # Distancia máxima para snap al camino

func _snap_to_road_edge(pos: Vector3) -> Vector3:
	"""Si hay un camino cercano, mover el punto al borde del camino."""
	if not _road_placer: return pos
	if _road_placer.placed_roads.size() == 0: return pos
	
	var best_dist: float = PLOT_ROAD_SNAP_DIST
	var best_road_pos: Vector3 = Vector3.ZERO
	var best_tangent: Vector2 = Vector2.ZERO
	var found: bool = false
	
	for road in _road_placer.placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 2: continue
		
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			
			var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
			var seg_len: float = seg.length()
			if seg_len < 0.01: continue
			
			var seg_to_pos: Vector2 = Vector2(pos.x - a.x, pos.z - a.z)
			var t: float = clampf(seg_to_pos.dot(seg) / (seg_len * seg_len), 0.0, 1.0)
			
			var closest: Vector3 = a.lerp(b, t)
			var dist: float = Vector2(pos.x - closest.x, pos.z - closest.z).length()
			
			if dist < best_dist:
				best_dist = dist
				best_road_pos = closest
				best_tangent = seg / seg_len
				found = true
	
	if not found: return pos
	
	# Calcular perpendicular y detectar lado del mouse
	var perp: Vector2 = Vector2(-best_tangent.y, best_tangent.x)
	var to_pos: Vector2 = Vector2(pos.x - best_road_pos.x, pos.z - best_road_pos.z)
	var side: float = signf(to_pos.dot(perp))
	if side == 0: side = 1.0
	
	# Colocar en el borde del camino (ancho/2 + pequeño offset)
	var road_half_width: float = _road_placer.ROAD_WIDTH * 0.5 + 0.15
	var snap_pos: Vector3 = Vector3(
		best_road_pos.x + perp.x * road_half_width * side,
		best_road_pos.y,
		best_road_pos.z + perp.y * road_half_width * side
	)
	if _world: snap_pos.y = _world.get_height(snap_pos.x, snap_pos.z)
	return snap_pos


func _is_on_road(pos: Vector3) -> bool:
	"""Verificar si una posición cae dentro de un camino existente."""
	if not _road_placer: return false
	if _road_placer.placed_roads.size() == 0: return false
	
	for road in _road_placer.placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 2: continue
		
		var road_half_w: float = _road_placer.ROAD_WIDTH * 0.5 + 0.2
		
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
			var seg_len: float = seg.length()
			if seg_len < 0.01: continue
			
			var tp: Vector2 = Vector2(pos.x - a.x, pos.z - a.z)
			var t: float = clampf(tp.dot(seg) / (seg_len * seg_len), 0.0, 1.0)
			var closest: Vector3 = a.lerp(b, t)
			var dist: float = Vector2(pos.x - closest.x, pos.z - closest.z).length()
			
			if dist < road_half_w:
				return true
	
	return false

func _center(pts: Array) -> Vector3:
	var c: Vector3 = Vector3.ZERO
	for p in pts: c += Vector3(p)
	return c / float(pts.size())


## ═══════════════════════════════════════════════════════════
##  DIBUJO
## ═══════════════════════════════════════════════════════════

func _draw_dots(parent: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	var length: float = from.distance_to(to)
	if length < 0.1: return
	var count: int = maxi(2, int(length / DOT_SPACING))
	
	# Reutilizar material pre-creado según transparencia
	var mat: StandardMaterial3D
	if color.a < 0.99:
		mat = _dot_mat_faint
	else:
		mat = _dot_mat_solid
	
	for i in range(count + 1):
		var pos: Vector3 = from.lerp(to, float(i) / float(count))
		if _world: pos.y = _world.get_height(pos.x, pos.z) + 0.08
		var dot := MeshInstance3D.new()
		dot.mesh = _dot_mesh # Reutilizar mesh compartido
		dot.position = pos
		dot.material_override = mat # Reutilizar material
		parent.add_child(dot)


func _add_stake(parent: Node3D, pos: Vector3, color: Color) -> void:
	var y: float = pos.y
	if _world: y = _world.get_height(pos.x, pos.z)
	
	var stake := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03
	mesh.bottom_radius = 0.04
	mesh.height = 0.5
	stake.mesh = mesh
	stake.position = Vector3(pos.x, y + 0.25, pos.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stake.material_override = mat
	parent.add_child(stake)
	
	var tip := MeshInstance3D.new()
	var tip_m := SphereMesh.new()
	tip_m.radius = 0.04
	tip_m.height = 0.08
	tip.mesh = tip_m
	tip.position = Vector3(pos.x, y + 0.52, pos.z)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(1, 0.95, 0.6)
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip.material_override = tm
	parent.add_child(tip)


func _add_fill_preview(pts: Array) -> void:
	if pts.size() < 3: return
	# Triángulo/quad fill usando triángulos
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.4, 0.65, 0.2, 0.06)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	# Fan desde punto 0
	for i in range(1, pts.size() - 1):
		var a: Vector3 = Vector3(pts[0]) + Vector3(0, 0.02, 0)
		var b: Vector3 = Vector3(pts[i]) + Vector3(0, 0.02, 0)
		var c: Vector3 = Vector3(pts[i + 1]) + Vector3(0, 0.02, 0)
		mesh.surface_add_vertex(a)
		mesh.surface_add_vertex(b)
		mesh.surface_add_vertex(c)
	mesh.surface_end()
	
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	_preview.add_child(inst)


func _add_house_ghost(pts: Array) -> void:
	if pts.size() < 4: return
	var house_pos: Vector3 = (Vector3(pts[0]) + Vector3(pts[1])) / 2.0
	var perp: Vector3 = (Vector3(pts[3]) - Vector3(pts[0])).normalized()
	house_pos += perp * 1.5
	if _world: house_pos.y = _world.get_height(house_pos.x, house_pos.z)
	
	var ghost := Node3D.new()
	ghost.position = house_pos
	# front_dir (P0→P1) — el modelo .glb tiene la puerta en -Z (forward)
	var fd: Vector3 = (Vector3(pts[1]) - Vector3(pts[0])).normalized()
	ghost.rotation.y = atan2(fd.x, fd.z)
	
	BuildingVisuals.make_house(ghost, Color(0.85, 0.7, 0.4))
	for child in ghost.get_children():
		if child is MeshInstance3D:
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.85, 0.7, 0.4, 0.3)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			child.material_override = m
	_preview.add_child(ghost)


func _add_divider(pts: Array) -> void:
	if pts.size() < 4: return
	# Línea a ~30% entre frente y fondo
	var t: float = 0.3
	var left: Vector3 = Vector3(pts[0]).lerp(Vector3(pts[3]), t)
	var right: Vector3 = Vector3(pts[1]).lerp(Vector3(pts[2]), t)
	_draw_dots(_preview, left, right, Color(0.8, 0.7, 0.3, 0.4))


## ═══════════════════════════════════════════════════════════
##  LABELS
## ═══════════════════════════════════════════════════════════

func _show_label(pos: Vector3, text: String) -> void:
	_label.position = pos + Vector3(0, 1.2, 0)
	_label.text = text
	_label.visible = true

func _show_area_label(pts: Array, _mouse: Vector3) -> void:
	var c: Vector3 = _center(pts)
	_label.position = c + Vector3(0, 1.5, 0)
	_label.text = "Área: %.0f m²" % _area(pts)
	_label.visible = true

func _show_cost_label(pts: Array) -> void:
	var c: Vector3 = _center(pts)
	var cost: Dictionary = _calc_cost(pts)
	var ar: float = _area(pts)
	_label.position = c + Vector3(0, 2.0, 0)
	_label.text = "%.0f m²  |  🪵%d 🪨%d  |  🏠%d" % [
		ar, cost.get("wood", 0), cost.get("stone", 0),
		4 + cost.get("housing_bonus", 0)]
	_label.visible = true

func _notify(msg: String) -> void:
	if _gm: _gm.game_notification.emit(msg, "info")
