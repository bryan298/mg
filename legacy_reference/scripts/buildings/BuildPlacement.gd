class_name BuildPlacement
extends Node3D

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

signal placement_confirmed(btype: String, position: Vector3)
signal placement_cancelled

var is_placing: bool = false
var current_type: String = ""
var _ghost: Node3D = null
var _ghost_valid: bool = false
var _ghost_rotation: float = 0.0
var _world: Node3D = null
var _camera: Camera3D = null
var _gm: Node = null
var _bm: Node = null
var _road_placer: Node = null

var _snap_to_road: bool = true
var _is_snapped: bool = false
const ROAD_SNAP_DIST: float = 5.0
const ROAD_OFFSET: float = 2.5

var _mat_valid: StandardMaterial3D
var _mat_invalid: StandardMaterial3D

const MIN_DIST_BUILDINGS: float = 4.0
## Radio de huella por tipo (de las medidas de los modelos del kit). Dos edificios no
## se pisan si la distancia entre centros supera la suma de sus radios. Antes era 4 m
## fijos entre centros: dos cuarteles de 8 m se encimaban y una letrina no entraba
## junto a una casa.
const FOOTPRINT: Dictionary = {
	"hut": 2.6, "house": 3.0, "stone_house": 3.2, "storehouse": 3.8, "granary": 3.3,
	"well": 1.4, "lumberjack": 3.3, "smokehouse": 3.0, "blacksmith": 3.4, "miner_hut": 4.0,
	"forager": 3.0, "hunter_hut": 3.2, "tannery": 3.4, "mill": 2.8, "bakery": 3.8,
	"charcoal_kiln": 3.4, "smelter": 3.6, "sawmill": 4.2, "saltworks": 4.0, "latrine": 1.0,
	"herbalist": 3.5, "barracks": 4.8, "watchtower": 1.8, "dock": 2.0, "farm": 3.2,
	"lighthouse": 4.0, "camp": 4.0, "palisade": 1.2, "palisade_post": 0.6, "palisade_gate": 1.3,
}

static func footprint(btype: String) -> float:
	return float(FOOTPRINT.get(btype, 3.0))

## Distancia mínima entre dos edificios: la suma de sus huellas, con 0,4 m de holgura.
static func min_distance(a: String, b: String) -> float:
	return maxf(footprint(a) + footprint(b) - 0.4, 1.0)
const MIN_DIST_WATER: float = 3.0
const MAX_SLOPE: float = 3.0
# MAX_BUILD_DIST eliminado — se puede construir en toda la isla
const ROTATION_STEP: float = PI / 8.0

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
	
	_is_snapped = false
	if _snap_to_road and _road_placer and _road_placer.placed_roads.size() > 0:
		var snap_result: Dictionary = _find_nearest_road_point(hit)
		if snap_result.size() > 0:
			_is_snapped = true
			_ghost.global_position = snap_result["building_pos"]
			_ghost.rotation.y = snap_result["rotation"]
			hit = _ghost.global_position
	
	if current_type == "palisade_gate" and _bm and not _is_snapped:
		var gate_snap: Dictionary = _find_gate_snap(hit)
		if gate_snap.size() > 0:
			_is_snapped = true
			_ghost.global_position = gate_snap["position"]
			_ghost.rotation.y = gate_snap["rotation"]
			hit = _ghost.global_position
	
	# Lo costero (muelle, pescador, dique) mira solo al agua, salvo que se haya girado
	# con R. El frente de esos modelos es +Z (en Blender, −Y). Antes quedaban como
	# cayeran y un dique podía quedar perpendicular a la orilla.
	if not _is_snapped and _ghost_rotation == 0.0 and BuildingData3D.CATALOG.get(current_type, {}).get("is_coastal", false):
		var wd := water_direction(hit)
		if wd != Vector2.ZERO:
			_ghost.rotation.y = atan2(wd.x, wd.y)
	
	_ghost_valid = _validate_position(hit)
	BuildingVisuals.apply_material_to_meshes(_ghost, _mat_valid if _ghost_valid else _mat_invalid)

## Hacia dónde está el agua desde `pos` (promedio de las direcciones con agua a 3–8 m).
func water_direction(pos: Vector3) -> Vector2:
	if _world == null or not _world.has_method("is_water_at"): return Vector2.ZERO
	var acc := Vector2.ZERO
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		var d := Vector2(cos(a), sin(a))
		for r in [3.0, 5.5, 8.0]:
			if _world.is_water_at(pos.x + d.x * r, pos.z + d.y * r):
				acc += d / r
				break
	return acc.normalized() if acc.length() > 0.001 else Vector2.ZERO

func _get_terrain_hit() -> Vector3:
	"""Obtener posición del mouse en el terreno con convergencia iterativa."""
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

func _unhandled_input(event: InputEvent) -> void:
	if not is_placing: return
	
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
		
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_ghost_rotation += ROTATION_STEP
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_ghost_rotation -= ROTATION_STEP
			get_viewport().set_input_as_handled()
	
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

func start_placement(btype: String) -> void:
	if is_placing:
		cancel_placement()
	
	var data: Dictionary = BD.get_building(btype)
	if data.is_empty(): return
	
	current_type = btype
	is_placing = true
	_ghost_rotation = 0.0
	
	_ghost = BuildingVisuals.create_ghost(btype, data)
	add_child(_ghost)
	BuildingVisuals.apply_material_to_meshes(_ghost, _mat_valid)
	
	# _show_range_circle() — desactivado, sin límite de distancia
	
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

func _validate_position(pos: Vector3) -> bool:
	if not _world: return true
	
	var ws: float = _world.world_size * 2.0
	
	if pos.x < 5 or pos.x > ws - 5 or pos.z < 5 or pos.z > ws - 5:
		return false
	
	if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
		return false
	# Solo en regiones de Salmar (los caminos, en cualquiera): IslandRegions.
	if not IslandRegions.can_build_at(current_type, pos):
		return false
	
	var is_coastal: bool = BuildingData3D.CATALOG.get(current_type, {}).get("is_coastal", false)
	var tide = get_tree().get_first_node_in_group("tide_system")
	if is_coastal:
		# El muelle va EN la costa: exige agua a menos de 6 m (antes se prohibía
		# cualquier agua a 2 m y el muelle no se podía construir en ningún lado).
		var near_water := false
		for i in range(8):
			var ang: float = TAU * i / 8.0
			for r in [3.0, 6.0]:
				var cx: float = pos.x + cos(ang) * r
				var cz: float = pos.z + sin(ang) * r
				if _world.is_water_at(cx, cz):
					near_water = true
					break
			if near_water: break
		if not near_water:
			return false
	else:
		for offset in [Vector3(2,0,0), Vector3(-2,0,0), Vector3(0,0,2), Vector3(0,0,-2)]:
			var check: Vector3 = pos + offset
			if _world.has_method("is_water_at") and _world.is_water_at(check.x, check.z):
				return false
		# Marea: nada que no sea costero se construye donde llega la pleamar.
		if tide and not tide.is_buildable_height(pos.x, pos.z):
			return false
	
	var h_center: float = _world.get_height(pos.x, pos.z)
	for offset in [Vector3(1.5,0,0), Vector3(-1.5,0,0), Vector3(0,0,1.5), Vector3(0,0,-1.5)]:
		var h: float = _world.get_height(pos.x + offset.x, pos.z + offset.z)
		if abs(h - h_center) > MAX_SLOPE:
			return false
	

	
	if _bm:
		var is_gate: bool = current_type == "palisade_gate"
		for b in _bm.placed_buildings:
			if not b.active: continue
			if b.type == "road": continue
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(b.position.x, b.position.z))
			var min_d: float = min_distance(current_type, b.type)
			if is_gate and b.data.get("is_wall", false):
				min_d = 1.0
			elif b.type == "palisade_gate" and current_type in ["palisade", "palisade_post"]:
				min_d = 1.0
			if d < min_d:
				return false
		for site in _bm.construction_sites:
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(site.position.x, site.position.z))
			if d < min_distance(current_type, site.type):
				return false
	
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

func _find_nearest_road_point(mouse_hit: Vector3) -> Dictionary:
	"""Encontrar el punto de camino más cercano y calcular posición/rotación del edificio."""
	if not _road_placer: return {}
	
	var best_dist: float = ROAD_SNAP_DIST
	var best_road_pos: Vector3 = Vector3.ZERO
	var best_tangent: Vector2 = Vector2.ZERO
	var _found: bool = false
	
	for road in _road_placer.placed_roads:
		var pts: Array = road.get("smooth_points", [])
		if pts.size() < 2: continue
		
		for i in range(pts.size() - 1):
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			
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
				best_tangent = (seg / seg_len)
				_found = true
	
	if not _found: return {}
	
	var perp: Vector2 = Vector2(-best_tangent.y, best_tangent.x)
	
	var to_mouse: Vector2 = Vector2(mouse_hit.x - best_road_pos.x, mouse_hit.z - best_road_pos.z)
	var side: float = signf(to_mouse.dot(perp))
	if side == 0: side = 1.0
	
	var building_pos: Vector3 = Vector3(
		best_road_pos.x + perp.x * ROAD_OFFSET * side,
		best_road_pos.y,
		best_road_pos.z + perp.y * ROAD_OFFSET * side
	)
	
	if _world:
		building_pos.y = _world.get_height(building_pos.x, building_pos.z)
	
	var face_dir: Vector2 = Vector2(best_road_pos.x - building_pos.x, best_road_pos.z - building_pos.z).normalized()
	var rotation_y: float = atan2(face_dir.x, face_dir.y) + PI
	
	return {
		"building_pos": building_pos,
		"rotation": rotation_y,
		"road_pos": best_road_pos,
		"side": side,
	}

const GATE_SNAP_DIST: float = 4.0

func _find_gate_snap(mouse_hit: Vector3) -> Dictionary:
	"""Buscar la mejor posición para la puerta junto a empalizadas.
	Busca endpoints de empalizadas cercanos y posiciona la puerta
	alineada con la dirección del muro."""
	if not _bm: return {}
	
	var endpoints: Array = []
	
	for b in _bm.placed_buildings:
		if not b.active: continue
		if b.type != "palisade": continue
		var half_w: float = 1.05
		var dx: float = cos(b.rotation_y) * half_w
		var dz: float = -sin(b.rotation_y) * half_w
		var left := Vector3(b.position.x - dx, b.position.y, b.position.z - dz)
		var right := Vector3(b.position.x + dx, b.position.y, b.position.z + dz)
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
	
	var best_ep: Dictionary = {}
	var best_dist: float = GATE_SNAP_DIST
	
	for ep in endpoints:
		var d: float = Vector2(mouse_hit.x - ep.pos.x, mouse_hit.z - ep.pos.z).length()
		if d < best_dist:
			best_dist = d
			best_ep = ep
	
	if best_ep.is_empty(): return {}
	
	var gate_pos: Vector3 = best_ep.pos
	if _world:
		gate_pos.y = _world.get_height(gate_pos.x, gate_pos.z)
	
	return {
		"position": gate_pos,
		"rotation": best_ep.rot,
	}

func _confirm_placement(pos: Vector3) -> void:
	var btype: String = current_type
	
	var final_rotation: float = _ghost.rotation.y if _ghost else _ghost_rotation
	
	if _bm:
		var site = _bm.place_blueprint(btype, pos, final_rotation)
		if not site or site.is_empty():
			return
	
	placement_confirmed.emit(btype, pos)
	cancel_placement()
