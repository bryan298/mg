extends Control

var _vm: Node = null
var _tm: Node = null
var _bpm: Node = null
var _rm: Node = null
var _world: Node = null
var _gm: Node = null
var _camera: Camera3D = null

var selected_villagers: Array = []
var _box_selecting: bool = false
var _box_start: Vector2 = Vector2.ZERO
var _box_end: Vector2 = Vector2.ZERO
var _drag_threshold: float = 8.0

const PROTECTED_STATES: Array = [
	"FLEEING_WOLF", "HIDING",
	"MILITIA_RALLYING", "MILITIA_PATROLLING", "MILITIA_ENGAGING",
	"MILITIA_FIGHTING", "MILITIA_RETREATING",
	"WATCHMAN_CLIMBING", "WATCHMAN_GUARDING",
]

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_vm": "villager_manager", "_gm": "game_manager", "_world": "world_generator"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
	var main = get_node_or_null("/root/Main")
	if main:
		if not _vm: _vm = main.get_node_or_null("VillagerManager")
		if not _tm: _tm = main.get_node_or_null("TreeManager")
		if not _bpm: _bpm = main.get_node_or_null("BerryPatchManager")
		if not _rm: _rm = main.get_node_or_null("RockManager")

func _process(_delta: float) -> void:
	if _box_selecting:
		_box_end = get_viewport().get_mouse_position()
		queue_redraw()

func handle_left_pressed(mouse_pos: Vector2) -> void:
	"""Llamado desde HUD3D cuando se presiona click izquierdo."""
	_box_start = mouse_pos
	_box_end = mouse_pos
	_box_selecting = true

func handle_left_released(mouse_pos: Vector2) -> bool:
	"""Llamado desde HUD3D cuando se suelta click izquierdo.
	Retorna true si fue un box select (para que HUD3D no haga _try_select)."""
	if not _box_selecting:
		return false
	_box_selecting = false
	queue_redraw()
	
	var drag_dist: float = _box_start.distance_to(mouse_pos)
	if drag_dist < _drag_threshold:
		deselect_all()
		return false
	
	_do_box_select(mouse_pos)
	return true

func handle_right_click(mouse_pos: Vector2) -> bool:
	"""Llamado desde HUD3D cuando se hace click derecho.
	Retorna true si había aldeanos seleccionados (para que HUD3D no haga otro input)."""
	if selected_villagers.is_empty():
		return false
	
	_camera = get_viewport().get_camera_3d()
	if not _camera: return false
	
	var from: Vector3 = _camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = _camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01: return false
	
	var t: float = -from.y / dir.y
	var hit: Vector3 = from + dir * t
	if _world and _world.has_method("get_height"):
		hit.y = _world.get_height(hit.x, hit.z)
	
	var order: Dictionary = _detect_target_at(hit)
	_execute_order(order)
	
	_show_order_ping(hit)
	
	deselect_all()
	return true

func _do_box_select(mouse_pos: Vector2) -> void:
	_camera = get_viewport().get_camera_3d()
	if not _camera or not _vm: return
	
	_box_end = mouse_pos
	var rect: Rect2 = _get_selection_rect()
	
	deselect_all()
	
	for v in _vm.villagers:
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		if _camera.is_position_behind(v.global_position): continue
		
		var screen: Vector2 = _camera.unproject_position(v.global_position)
		if rect.has_point(screen):
			_select_villager(v)
	
	if not selected_villagers.is_empty() and _gm:
		_gm.game_notification.emit(
			"✅ %d aldeano(s) seleccionado(s) — click derecho para dar orden" % selected_villagers.size(),
			"info")

func _get_selection_rect() -> Rect2:
	var min_x: float = minf(_box_start.x, _box_end.x)
	var min_y: float = minf(_box_start.y, _box_end.y)
	var max_x: float = maxf(_box_start.x, _box_end.x)
	var max_y: float = maxf(_box_start.y, _box_end.y)
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)

func _select_villager(v: Node) -> void:
	if v in selected_villagers: return
	selected_villagers.append(v)
	v.set_meta("rts_selected", true)
	_add_selection_indicator(v)

func deselect_all() -> void:
	for v in selected_villagers:
		if is_instance_valid(v):
			v.set_meta("rts_selected", false)
			_remove_selection_indicator(v)
	selected_villagers.clear()
	queue_redraw()

func _add_selection_indicator(v: Node) -> void:
	if v.has_node("RTSSelectionCircle"): return
	var circle := MeshInstance3D.new()
	circle.name = "RTSSelectionCircle"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.35
	mesh.outer_radius = 0.5
	mesh.rings = 12
	mesh.ring_segments = 12
	circle.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 1.0, 0.3, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	circle.material_override = mat
	circle.position = Vector3(0, 0.05, 0)
	circle.rotation.x = 0
	v.add_child(circle)

func _remove_selection_indicator(v: Node) -> void:
	var circle = v.get_node_or_null("RTSSelectionCircle")
	if circle and is_instance_valid(circle):
		circle.queue_free()

func _detect_target_at(world_pos: Vector3) -> Dictionary:
	if _tm and _tm.has_method("get_nearest_tree"):
		var tree_idx: int = _tm.get_nearest_tree(world_pos, 5.0)
		if tree_idx >= 0 and _tm.is_harvestable(tree_idx):
			var tree_pos: Vector3 = _tm.get_tree_position(tree_idx)
			return {"type": "chop", "tree_index": tree_idx, "position": tree_pos}
	
	if _rm and _rm.has_method("get_nearest_deposit"):
		var deposit_idx: int = _rm.get_nearest_deposit(world_pos, -1, 5.0)
		if deposit_idx >= 0:
			var dep_pos: Vector3 = _rm.deposits[deposit_idx].position
			return {"type": "mine", "deposit_index": deposit_idx, "position": dep_pos}
	
	if _bpm and _bpm.has_method("get_nearest_patch"):
		var patch_idx: int = _bpm.get_nearest_patch(world_pos)
		if patch_idx >= 0:
			var patch_center: Vector3 = _bpm._patches[patch_idx]["center"]
			var patch_dist: float = patch_center.distance_to(world_pos)
			if patch_dist < 5.0 and _bpm._patches[patch_idx]["berries"] > 0:
				return {"type": "gather", "patch_index": patch_idx, "position": patch_center}
	
	return {"type": "move", "position": world_pos}

func _execute_order(order: Dictionary) -> void:
	var order_type: String = order.get("type", "move")
	var target_pos: Vector3 = order.position
	var count: int = 0
	
	for i in selected_villagers.size():
		var v = selected_villagers[i]
		if not is_instance_valid(v): continue
		if not v.is_alive: continue
		if not _can_receive_order(v): continue
		
		var offset := Vector3(
			randf_range(-2.0, 2.0),
			0,
			randf_range(-2.0, 2.0)
		)
		
		match order_type:
			"move":
				v._target_pos = target_pos + offset
				v._road_waypoints.clear()
				v._change_state(WanderingState.new(v))
				count += 1
			
			"chop":
				var tree_idx: int = order.get("tree_index", -1)
				if tree_idx >= 0:
					v._target_pos = target_pos + offset
					v._road_waypoints.clear()
					v._change_state(OrderedTaskState.new(v, "chop", {
						"tree_index": tree_idx,
						"position": target_pos,
					}))
					count += 1
			
			"mine":
				var deposit_idx: int = order.get("deposit_index", -1)
				if deposit_idx >= 0:
					v._target_pos = target_pos + offset
					v._road_waypoints.clear()
					v._change_state(OrderedTaskState.new(v, "mine", {
						"deposit_index": deposit_idx,
						"position": target_pos,
					}))
					count += 1
			
			"gather":
				var patch_idx: int = order.get("patch_index", -1)
				if patch_idx >= 0:
					v._target_pos = target_pos + offset
					v._road_waypoints.clear()
					v._change_state(OrderedTaskState.new(v, "gather", {
						"patch_index": patch_idx,
						"position": target_pos,
					}))
					count += 1
	
	if _gm and count > 0:
		var action_names: Dictionary = {
			"move": "🚶 Mover",
			"chop": "🪓 Talar",
			"mine": "⛏️ Minar",
			"gather": "🫐 Recolectar",
		}
		_gm.game_notification.emit(
			"%s — %d aldeano(s)" % [action_names.get(order_type, "Orden"), count],
			"info")

func _can_receive_order(v: Node) -> bool:
	"""Verificar si el aldeano puede recibir una orden manual."""
	if not v.is_alive: return false
	if v.needs.energy < 5.0: return false
	if v.current_state and v.current_state.get_state_name() in PROTECTED_STATES:
		return false
	return true

func _draw() -> void:
	if not _box_selecting: return
	var rect: Rect2 = _get_selection_rect()
	if rect.size.length() < _drag_threshold: return
	
	draw_rect(rect, Color(0.2, 0.9, 0.3, 0.12), true)
	draw_rect(rect, Color(0.3, 1.0, 0.4, 0.7), false, 2.0)

func _show_order_ping(world_pos: Vector3) -> void:
	var main = get_node_or_null("/root/Main")
	if not main: return
	
	var ping := MeshInstance3D.new()
	ping.name = "OrderPing"
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.3
	mesh.outer_radius = 0.6
	mesh.rings = 12
	mesh.ring_segments = 16
	ping.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 1.0, 0.4, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	ping.material_override = mat
	ping.global_position = world_pos + Vector3(0, 0.15, 0)
	main.add_child(ping)
	
	var tween: Tween = ping.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ping, "scale", Vector3.ONE * 3.0, 0.6).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD)
	tween.set_parallel(false)
	tween.tween_callback(ping.queue_free)
