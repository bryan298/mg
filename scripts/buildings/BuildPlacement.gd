class_name BuildPlacement
extends Node3D
## ═══════════════════════════════════════════════════════════
##  BuildPlacement.gd — Colocación estilo Manor Lords
##  Ghost preview + validación + rotación R + click
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

signal placement_confirmed(btype: String, position: Vector3)
signal placement_cancelled

# ── Estado ──────────────────────────────────────────────
var is_placing: bool = false
var current_type: String = ""
var _ghost: Node3D = null
var _ghost_valid: bool = false
var _ghost_rotation: float = 0.0  # Rotación actual del ghost
var _world: Node3D = null
var _camera: Camera3D = null
var _gm: Node = null
var _bm: Node = null
var _road_placer: Node = null

# ── Snap to road ──────────────────────────────────
var _snap_to_road: bool = true
var _is_snapped: bool = false
const ROAD_SNAP_DIST: float = 5.0    # Distancia máxima para snap al camino
const ROAD_OFFSET: float = 2.5       # Offset del edificio desde el centro del camino

# ── Materiales ──────────────────────────────────────────
var _mat_valid: StandardMaterial3D
var _mat_invalid: StandardMaterial3D

# ── Restricciones ───────────────────────────────────────
const MIN_DIST_BUILDINGS: float = 4.0
const MIN_DIST_WATER: float = 3.0
const MAX_SLOPE: float = 3.0
const MAX_BUILD_DIST: float = 45.0
const ROTATION_STEP: float = PI / 8.0  # 22.5° por paso

# ── Indicador de rango ──────────────────────────────────
var _range_circle: MeshInstance3D = null


func _ready() -> void:
	_mat_valid = StandardMaterial3D.new()
	_mat_valid.albedo_color = Color(0.2, 0.85, 0.3, 0.45)
	_mat_valid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_valid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_valid.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	_mat_invalid = StandardMaterial3D.new()
	_mat_invalid.albedo_color = Color(0.9, 0.15, 0.1, 0.45)
	_mat_invalid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_invalid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_invalid.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	var svc: Node = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	_bm = get_node_or_null("/root/Main/BuildingManager")
	_road_placer = get_node_or_null("/root/Main/RoadPlacement")


func _process(_delta: float) -> void:
	if not is_placing: return
	
	_camera = get_viewport().get_camera_3d()
	if not _camera: return
	
	var hit: Vector3 = _get_terrain_hit()
	if hit == Vector3.INF: return
	
	if not _ghost: return
	
	_ghost.global_position = hit
	_ghost.rotation.y = _ghost_rotation
	_ghost.visible = true
	
	# ── Snap to Road (Manor Lords style) ──
	_is_snapped = false
	if _snap_to_road and _road_placer and _road_placer.placed_roads.size() > 0:
		var snap_result: Dictionary = _find_nearest_road_point(hit)
		if snap_result.size() > 0:
			_is_snapped = true
			_ghost.global_position = snap_result["building_pos"]
			_ghost.rotation.y = snap_result["rotation"]
			hit = _ghost.global_position
	
	# ── Snap puerta a empalizada (magnetismo) ──
	if current_type == "palisade_gate" and _bm and not _is_snapped:
		var gate_snap: Dictionary = _find_gate_snap(hit)
		if gate_snap.size() > 0:
			_is_snapped = true
			_ghost.global_position = gate_snap["position"]
			_ghost.rotation.y = gate_snap["rotation"]
			hit = _ghost.global_position
	
	_ghost_valid = _validate_position(hit)
	BuildingVisuals.apply_material_to_meshes(_ghost, _mat_valid if _ghost_valid else _mat_invalid)


func _get_terrain_hit() -> Vector3:
	"""Obtener posición del mouse en el terreno con convergencia iterativa."""
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = _camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01: return Vector3.INF
	# Iteración convergente: el plano Y=0 da XZ incorrecto si el terreno está elevado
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


func _unhandled_input(event: InputEvent) -> void:
	if not is_placing: return
	
	# Click izquierdo = confirmar
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _ghost_valid and _ghost:
				_confirm_placement(_ghost.global_position)
			else:
				if _gm:
					_gm.game_notification.emit( "❌ No se puede construir aquí", "danger")
			get_viewport().set_input_as_handled()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placement()
			get_viewport().set_input_as_handled()
		
		# Scroll = rotar
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_ghost_rotation += ROTATION_STEP
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_ghost_rotation -= ROTATION_STEP
			get_viewport().set_input_as_handled()
	
	# Teclado
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE:
				cancel_placement()
				get_viewport().set_input_as_handled()
			KEY_R:
				_ghost_rotation += ROTATION_STEP
				get_viewport().set_input_as_handled()
			KEY_TAB:
				_snap_to_road = not _snap_to_road
				if _gm:
					var snap_text: String = "activado ✅" if _snap_to_road else "desactivado ❌"
					_gm.game_notification.emit( "🛤️ Snap al camino: %s" % snap_text, "info")
				get_viewport().set_input_as_handled()


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func start_placement(btype: String) -> void:
	if is_placing:
		cancel_placement()
	
	var data: Dictionary = BD.get_building(btype)
	if data.is_empty(): return
	
	current_type = btype
	is_placing = true
	_ghost_rotation = 0.0
	
	# Crear ghost usando BuildingVisuals
	_ghost = BuildingVisuals.create_ghost(btype, data)
	add_child(_ghost)
	BuildingVisuals.apply_material_to_meshes(_ghost, _mat_valid)
	
	_show_range_circle()
	
	if _gm:
		_gm.game_notification.emit(
			"🏗️ Click: colocar — R: rotar — Tab: snap camino — ESC: cancelar", "info")


func cancel_placement() -> void:
	is_placing = false
	_ghost_rotation = 0.0
	
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	
	if _range_circle:
		_range_circle.queue_free()
		_range_circle = null
	
	current_type = ""
	placement_cancelled.emit()


## ═══════════════════════════════════════════════════════════
##  VALIDACIÓN
## ═══════════════════════════════════════════════════════════

func _validate_position(pos: Vector3) -> bool:
	if not _world: return true
	
	var ws: float = _world.world_size * 2.0
	
	if pos.x < 5 or pos.x > ws - 5 or pos.z < 5 or pos.z > ws - 5:
		return false
	
	if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
		return false
	
	for offset in [Vector3(2,0,0), Vector3(-2,0,0), Vector3(0,0,2), Vector3(0,0,-2)]:
		var check: Vector3 = pos + offset
		if _world.has_method("is_water_at") and _world.is_water_at(check.x, check.z):
			return false
	
	var h_center: float = _world.get_height(pos.x, pos.z)
	for offset in [Vector3(1.5,0,0), Vector3(-1.5,0,0), Vector3(0,0,1.5), Vector3(0,0,-1.5)]:
		var h: float = _world.get_height(pos.x + offset.x, pos.z + offset.z)
		if abs(h - h_center) > MAX_SLOPE:
			return false
	
	if _bm:
		var camp: Vector3 = _bm.get_camp_pos()
		var dist_camp: float = Vector2(pos.x, pos.z).distance_to(Vector2(camp.x, camp.z))
		if dist_camp > MAX_BUILD_DIST:
			return false
	
	if _bm:
		# Distancia mínima reducida para puertas junto a empalizadas
		var is_gate: bool = current_type == "palisade_gate"
		for b in _bm.placed_buildings:
			if not b.active: continue
			if b.type == "road": continue  # Los caminos NO bloquean por distancia
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(b.position.x, b.position.z))
			# La puerta puede colocarse más cerca de muros
			var min_d: float = MIN_DIST_BUILDINGS
			if is_gate and b.data.get("is_wall", false):
				min_d = 1.0  # Puerta junto a empalizada OK
			elif b.type == "palisade_gate" and current_type in ["palisade", "palisade_post"]:
				min_d = 1.0  # Empalizada junto a puerta OK
			if d < min_d:
				return false
		# También verificar contra sitios en construcción
		for site in _bm.construction_sites:
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(site.position.x, site.position.z))
			if d < MIN_DIST_BUILDINGS:
				return false
	
	# ── No permitir construir SOBRE un camino ──
	if _road_placer and _is_position_on_road(pos):
		return false
	
	return true


func _is_position_on_road(pos: Vector3) -> bool:
	"""Verificar si una posición cae dentro del ancho de un camino existente."""
	if not _road_placer: return false
	if _road_placer.placed_roads.size() == 0: return false
	
	for road in _road_placer.placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 2: continue
		
		var road_half_w: float = _road_placer.ROAD_WIDTH * 0.5 + 0.3
		
		# Muestrear cada pocos segmentos para rendimiento
		var step: int = maxi(1, int(pts.size() / 20.0))
		for i in range(0, pts.size() - 1, step):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[mini(i + step, pts.size() - 1)]
			var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
			var seg_len: float = seg.length()
			if seg_len < 0.01: continue
			
			var to_pos: Vector2 = Vector2(pos.x - a.x, pos.z - a.z)
			var t: float = clampf(to_pos.dot(seg) / (seg_len * seg_len), 0.0, 1.0)
			var closest: Vector3 = a.lerp(b, t)
			var dist: float = Vector2(pos.x - closest.x, pos.z - closest.z).length()
			
			if dist < road_half_w:
				return true
	
	return false


## ═══════════════════════════════════════════════════════════
##  SNAP TO ROAD — Busca el punto más cercano de cualquier camino  
## ═══════════════════════════════════════════════════════════

func _find_nearest_road_point(mouse_hit: Vector3) -> Dictionary:
	"""Encontrar el punto de camino más cercano y calcular posición/rotación del edificio."""
	if not _road_placer: return {}
	
	var best_dist: float = ROAD_SNAP_DIST
	var best_road_pos: Vector3 = Vector3.ZERO
	var best_tangent: Vector2 = Vector2.ZERO
	var found: bool = false
	
	for road in _road_placer.placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 2: continue
		
		# Buscar segmento más cercano
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			
			# Proyectar mouse_hit sobre el segmento AB (en 2D horizontal)
			var seg: Vector2 = Vector2(b.x - a.x, b.z - a.z)
			var seg_len: float = seg.length()
			if seg_len < 0.01: continue
			
			var seg_to_mouse: Vector2 = Vector2(mouse_hit.x - a.x, mouse_hit.z - a.z)
			var t: float = clampf(seg_to_mouse.dot(seg) / (seg_len * seg_len), 0.0, 1.0)
			
			var closest: Vector3 = a.lerp(b, t)
			var dist: float = Vector2(mouse_hit.x - closest.x, mouse_hit.z - closest.z).length()
			
			if dist < best_dist:
				best_dist = dist
				best_road_pos = closest
				best_tangent = (seg / seg_len) # Dirección normalizada del camino
				found = true
	
	if not found: return {}
	
	# Calcular perpendicular del camino (hacia dónde está el mouse)
	var perp: Vector2 = Vector2(-best_tangent.y, best_tangent.x)
	
	# Determinar de qué lado del camino está el mouse
	var to_mouse: Vector2 = Vector2(mouse_hit.x - best_road_pos.x, mouse_hit.z - best_road_pos.z)
	var side: float = signf(to_mouse.dot(perp))
	if side == 0: side = 1.0
	
	# Posicionar el edificio con offset perpendicular al camino
	var building_pos: Vector3 = Vector3(
		best_road_pos.x + perp.x * ROAD_OFFSET * side,
		best_road_pos.y,
		best_road_pos.z + perp.y * ROAD_OFFSET * side
	)
	
	# Ajustar altura del terreno
	if _world:
		building_pos.y = _world.get_height(building_pos.x, building_pos.z)
	
	# Calcular rotación: el frente del edificio mira HACIA el camino
	# En Godot, el frente del modelo es -Z, así que sumamos PI
	var face_dir: Vector2 = Vector2(best_road_pos.x - building_pos.x, best_road_pos.z - building_pos.z).normalized()
	var rotation_y: float = atan2(face_dir.x, face_dir.y) + PI
	
	return {
		"building_pos": building_pos,
		"rotation": rotation_y,
		"road_pos": best_road_pos,
		"side": side,
	}


## ═══════════════════════════════════════════════════════════
##  SNAP PUERTA A EMPALIZADA — Magnetismo inteligente
## ═══════════════════════════════════════════════════════════

const GATE_SNAP_DIST: float = 4.0   # Radio de búsqueda para snap de puerta

func _find_gate_snap(mouse_hit: Vector3) -> Dictionary:
	"""Buscar la mejor posición para la puerta junto a empalizadas.
	Busca endpoints de empalizadas cercanos y posiciona la puerta
	alineada con la dirección del muro."""
	if not _bm: return {}
	
	# Recolectar endpoints de empalizadas (el extremo expuesto del muro)
	var endpoints: Array = []  # [{pos: V3, rot: float, dir: V2}]
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		if b.type != "palisade": continue
		var half_w: float = 1.05  # SECTION_HALF_W
		var dx: float = cos(b.rotation_y) * half_w
		var dz: float = -sin(b.rotation_y) * half_w
		var left := Vector3(b.position.x - dx, b.position.y, b.position.z - dz)
		var right := Vector3(b.position.x + dx, b.position.y, b.position.z + dz)
		# Dirección del muro (para alinear la puerta)
		var wall_dir := Vector2(dx, dz).normalized()
		endpoints.append({"pos": left, "rot": b.rotation_y, "dir": wall_dir})
		endpoints.append({"pos": right, "rot": b.rotation_y, "dir": wall_dir})
	
	for s in _bm.construction_sites:
		if s.type != "palisade": continue
		var half_w: float = 1.05
		var dx: float = cos(s.rotation_y) * half_w
		var dz: float = -sin(s.rotation_y) * half_w
		var left := Vector3(s.position.x - dx, s.position.y, s.position.z - dz)
		var right := Vector3(s.position.x + dx, s.position.y, s.position.z + dz)
		var wall_dir := Vector2(dx, dz).normalized()
		endpoints.append({"pos": left, "rot": s.rotation_y, "dir": wall_dir})
		endpoints.append({"pos": right, "rot": s.rotation_y, "dir": wall_dir})
	
	if endpoints.is_empty(): return {}
	
	# Buscar el endpoint más cercano al mouse
	var best_ep: Dictionary = {}
	var best_dist: float = GATE_SNAP_DIST
	
	for ep in endpoints:
		var d: float = Vector2(mouse_hit.x - ep.pos.x, mouse_hit.z - ep.pos.z).length()
		if d < best_dist:
			best_dist = d
			best_ep = ep
	
	if best_ep.is_empty(): return {}
	
	# Posicionar la puerta en el endpoint, alineada con el muro
	var gate_pos: Vector3 = best_ep.pos
	if _world:
		gate_pos.y = _world.get_height(gate_pos.x, gate_pos.z)
	
	# La puerta usa la misma rotación que la empalizada vecina
	return {
		"position": gate_pos,
		"rotation": best_ep.rot,
	}

## ═══════════════════════════════════════════════════════════
##  CONFIRMAR
## ═══════════════════════════════════════════════════════════

func _confirm_placement(pos: Vector3) -> void:
	var btype: String = current_type
	
	# Usar la rotación real del ghost (puede venir del snap al camino)
	var final_rotation: float = _ghost.rotation.y if _ghost else _ghost_rotation
	
	if _bm:
		var site = _bm.place_blueprint(btype, pos, final_rotation)
		# B-01 FIX: place_blueprint retorna null si max_count alcanzado
		if not site or site.is_empty():
			return
	
	placement_confirmed.emit(btype, pos)
	cancel_placement()


## ═══════════════════════════════════════════════════════════
##  INDICADOR DE RANGO
## ═══════════════════════════════════════════════════════════

func _show_range_circle() -> void:
	if _range_circle:
		_range_circle.queue_free()
	
	if not _bm: return
	var camp_pos: Vector3 = _bm.get_camp_pos()
	
	var mesh := TorusMesh.new()
	mesh.inner_radius = MAX_BUILD_DIST - 0.5
	mesh.outer_radius = MAX_BUILD_DIST + 0.5
	mesh.rings = 64
	mesh.ring_segments = 3
	
	_range_circle = MeshInstance3D.new()
	_range_circle.mesh = mesh
	_range_circle.name = "RangeCircle"
	_range_circle.position = Vector3(camp_pos.x, camp_pos.y + 0.3, camp_pos.z)
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.75, 0.2, 0.15)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_range_circle.material_override = mat
	

	add_child(_range_circle)
