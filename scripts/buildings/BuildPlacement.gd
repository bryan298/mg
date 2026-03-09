class_name BuildPlacement
extends Node3D
## ═══════════════════════════════════════════════════════════
##  BuildPlacement.gd — Colocación estilo Manor Lords
##  Ghost preview + validación + rotación Q/E + click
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
	_gm = get_node_or_null("/root/GameManager3D")
	_bm = get_node_or_null("/root/Main/BuildingManager")


func _process(_delta: float) -> void:
	if not is_placing: return
	
	_camera = get_viewport().get_camera_3d()
	if not _camera or not _ghost: return
	
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = _camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = _camera.project_ray_normal(mouse_pos)
	
	if dir.y >= -0.01:
		_ghost.visible = false
		return
	
	var t: float = -from.y / dir.y
	var hit: Vector3 = from + dir * t
	
	if _world:
		hit.y = _world.get_height(hit.x, hit.z)
	
	_ghost.global_position = hit
	_ghost.rotation.y = _ghost_rotation
	_ghost.visible = true
	
	_ghost_valid = _validate_position(hit)
	BuildingVisuals.apply_material_to_meshes(_ghost, _mat_valid if _ghost_valid else _mat_invalid)


func _unhandled_input(event: InputEvent) -> void:
	if not is_placing: return
	
	# Click izquierdo = confirmar
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _ghost_valid and _ghost:
				_confirm_placement(_ghost.global_position)
			else:
				if _gm:
					_gm.emit_signal("notification", "❌ No se puede construir aquí", "danger")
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
			KEY_Q:
				_ghost_rotation -= ROTATION_STEP
				get_viewport().set_input_as_handled()
			KEY_E:
				_ghost_rotation += ROTATION_STEP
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
		_gm.emit_signal("notification",
			"🏗️ Click: colocar — Q/E: rotar — Derecho/ESC: cancelar", "info")


func cancel_placement() -> void:
	is_placing = false
	current_type = ""
	_ghost_rotation = 0.0
	
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	
	if _range_circle:
		_range_circle.queue_free()
		_range_circle = null
	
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
		for b in _bm.placed_buildings:
			if not b["active"]: continue
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(b["position"].x, b["position"].z))
			if d < MIN_DIST_BUILDINGS:
				return false
		# También verificar contra sitios en construcción
		for site in _bm.construction_sites:
			var d: float = Vector2(pos.x, pos.z).distance_to(
				Vector2(site["position"].x, site["position"].z))
			if d < MIN_DIST_BUILDINGS:
				return false
	
	return true


## ═══════════════════════════════════════════════════════════
##  CONFIRMAR
## ═══════════════════════════════════════════════════════════

func _confirm_placement(pos: Vector3) -> void:
	var btype: String = current_type
	
	if _bm:
		var site: Dictionary = _bm.place_blueprint(btype, pos)
		if site.is_empty():
			return
		# Aplicar rotación al edificio colocado
		var node: Node3D = site.get("node")
		if node:
			node.rotation.y = _ghost_rotation
	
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
