class_name HUDSelectionVisuals
extends RefCounted

var _hud: CanvasLayer = null

var _hover_highlight: MeshInstance3D = null
var _selection_circle: MeshInstance3D = null
var _relocate_circle: MeshInstance3D = null
var _relocate_button: Button = null

var _tracking_threads: Node = null
var _relocate_radius: float = 12.0

var _is_relocating: bool = false
var _relocate_target = null
var _relocate_valid: bool = false

func _init(hud: CanvasLayer) -> void:
	_hud = hud

func process(delta: float) -> void:
	_update_tracking_threads()
	_process_relocate_mode()

func handle_input(event: InputEvent) -> bool:
	if _is_relocating and event.is_action_pressed("ui_cancel"):
		var world = _hud.get_tree().root.get_node_or_null("Main/World")
		if world:
			world.show_relocate_areas(false)
		_is_relocating = false
		_relocate_target = null
		if _relocate_circle: _relocate_circle.visible = false
		if _hud._panel_helper._build_info_vbox: _hud._panel_helper._build_info_vbox.show()
		return true
	if _is_relocating and event.is_action_pressed("interact"):
		if _relocate_valid:
			_confirm_relocate()
			return true
	return false

func _process_relocate_mode() -> void:
	if not _is_relocating or not _relocate_target:
		if _relocate_circle: _relocate_circle.visible = false
		return
		
	var cam = _hud.get_tree().root.get_viewport().get_camera_3d()
	if not cam: return
	
	var mouse_pos = _hud.get_viewport().get_mouse_position()
	var ray_origin = cam.project_ray_origin(mouse_pos)
	var ray_dir = cam.project_ray_normal(mouse_pos)
	
	var t = -ray_origin.y / ray_dir.y
	var hit_pos = ray_origin + ray_dir * t
	
	if not _relocate_circle:
		_relocate_circle = MeshInstance3D.new()
		_relocate_circle.mesh = _create_circle_mesh(2.0, Color(0.2, 0.8, 0.3, 0.5))
		_hud.add_child(_relocate_circle)
	
	_relocate_circle.global_position = hit_pos + Vector3(0, 0.1, 0)
	_relocate_circle.visible = true
	
	var allowed: bool = false
	if _hud.has_method("_check_relocation_valid"):
		allowed = _hud.call("_check_relocation_valid", hit_pos)
	else:
		allowed = true 
	
	_relocate_valid = allowed
	
	var mat = _relocate_circle.mesh.surface_get_material(0)
	if mat:
		if allowed:
			mat.albedo_color = Color(0.2, 0.8, 0.3, 0.5)
		else:
			mat.albedo_color = Color(0.9, 0.2, 0.2, 0.5)

func _confirm_relocate() -> void:
	var world = _hud.get_tree().root.get_node_or_null("Main/World")
	if world:
		world.show_relocate_areas(false)
	
	var final_pos = _relocate_circle.global_position
	final_pos.y = 0
	
	if _relocate_target.has_method("relocate"):
		var cost = 5
		var rm = _hud._gm
		if rm.remove_resource("wood", cost, final_pos):
			if _relocate_target.has_method("create_nav_obstacle"):
				_relocate_target.create_nav_obstacle(true)
			_relocate_target.relocate(final_pos)
			_hud._notifications.show_notification("Construcción reubicada (-5 madera)", Color(0.3, 0.8, 0.3))
		else:
			_hud._notifications.show_notification("Madera insuficiente para reubicar (5 req)", Color(0.9, 0.3, 0.2))
			
	_is_relocating = false
	_relocate_target = null
	if _relocate_circle: _relocate_circle.visible = false
	if _hud._panel_helper._build_info_vbox: _hud._panel_helper._build_info_vbox.show()

func start_relocate_mode(target) -> void:
	_is_relocating = true
	_relocate_target = target
	_hud._notifications.show_notification("Selecciona nueva posición (Solo áreas permitidas) [Click] Confirmar [ESC] Cancelar", Color(0.9, 0.8, 0.2))
	if _hud._panel_helper._build_info_vbox: _hud._panel_helper._build_info_vbox.hide()
	
	var world = _hud.get_tree().root.get_node_or_null("Main/World")
	if world:
		world.show_relocate_areas(true)

func add_relocate_button(vbox: Node, target) -> void:
	if _relocate_button and is_instance_valid(_relocate_button):
		_relocate_button.queue_free()
	
	var can_relocate = target.btype in ["lumberjack", "miner_hut", "forager"]
	if not can_relocate: return
	
	_relocate_button = Button.new()
	_relocate_button.text = "⛺ Reubicar campamento (-5 🪵)"
	_relocate_button.add_theme_font_size_override("font_size", 10)
	
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.15, 0.12, 0.05, 0.9)
	btn_style.set_corner_radius_all(4)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.6, 0.5, 0.2, 0.5)
	btn_style.content_margin_left = 6
	btn_style.content_margin_right = 6
	btn_style.content_margin_top = 4
	btn_style.content_margin_bottom = 4
	
	var hover_style = btn_style.duplicate()
	hover_style.bg_color = Color(0.2, 0.15, 0.08, 1.0)
	hover_style.border_color = Color(0.8, 0.6, 0.2, 0.8)
	
	_relocate_button.add_theme_stylebox_override("normal", btn_style)
	_relocate_button.add_theme_stylebox_override("hover", hover_style)
	_relocate_button.pressed.connect(start_relocate_mode.bind(target))
	
	vbox.add_child(_relocate_button)

func _create_circle_mesh(radius: float, color: Color) -> ArrayMesh:
	var am = ArrayMesh.new()
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINE_STRIP)
	
	var segments = 32
	for i in range(segments + 1):
		var angle = (float(i) / segments) * TAU
		st.add_vertex(Vector3(cos(angle)*radius, 0, sin(angle)*radius))
		
	st.commit(am)
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	mat.no_depth_test = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	
	am.surface_set_material(0, mat)
	return am

func show_selection_circle(target_pos: Vector3, radius: float = 1.0, color: Color = Color(0.3, 0.8, 0.3, 0.8)) -> void:
	if not _selection_circle:
		_selection_circle = MeshInstance3D.new()
		_hud.add_child(_selection_circle)
	
	if not _selection_circle.mesh or not _selection_circle.mesh.has_meta("radius") or _selection_circle.mesh.get_meta("radius") != radius:
		_selection_circle.mesh = _create_circle_mesh(radius, color)
		_selection_circle.mesh.set_meta("radius", radius)
	else:
		var mat = _selection_circle.mesh.surface_get_material(0)
		if mat:
			mat.albedo_color = color
			mat.emission = color
	
	_selection_circle.global_position = target_pos + Vector3(0, 0.1, 0)
	_selection_circle.visible = true

func hide_selection_circle() -> void:
	if _selection_circle:
		_selection_circle.visible = false

const THREAD_SEGMENTS: int = 20
const THREAD_ARC_HEIGHT: float = 3.0

func create_tracking_threads(building) -> void:
	clear_tracking_threads()
	
	var building_pos: Vector3 = building.position
	var btype: String = building.type
	match btype:
		"watchtower": building_pos.y += 4.5
		"barracks": building_pos.y += 3.0
		_: building_pos.y += 2.5
	
	var main = _hud.get_tree().root.get_node_or_null("Main")
	if not main: return
	
	_tracking_threads = Node3D.new()
	_hud.add_child(_tracking_threads)
	
	var workers: Array = building.workers
	for w in workers:
		if not is_instance_valid(w) or not w.is_alive: continue
		var thread_node := _make_arc_mesh()
		main.add_child(thread_node)
		_tracking_threads_list.append({
			"mesh": thread_node,
			"villager": w,
			"building_pos": building_pos,
			"is_worker": true,
		})
	
	var occupants: Array = building.occupants
	for occ in occupants:
		if not is_instance_valid(occ) or not occ.is_alive: continue
		var already: bool = false
		for t in _tracking_threads_list:
			if t["villager"] == occ:
				already = true
				break
		if already: continue
		var thread_node := _make_arc_mesh()
		main.add_child(thread_node)
		_tracking_threads_list.append({
			"mesh": thread_node,
			"villager": occ,
			"building_pos": building_pos,
			"is_worker": false,
		})

func _make_arc_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ImmediateMesh.new()
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	mi.name = "TrackingArc"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func clear_tracking_threads() -> void:
	if _tracking_threads and is_instance_valid(_tracking_threads):
		_tracking_threads.queue_free()
		_tracking_threads = null
	for t in _tracking_threads_list:
		var mesh = t.get("mesh")
		if mesh and is_instance_valid(mesh):
			mesh.queue_free()
	_tracking_threads_list.clear()

var _tracking_threads_list: Array = []

func _update_tracking_threads() -> void:
	if _tracking_threads_list.is_empty(): return
	
	var time_pulse: float = sin(Time.get_ticks_msec() * 0.003) * 0.1 + 0.9
	
	var valid_threads: Array = []
	for t in _tracking_threads_list:
		var mi: MeshInstance3D = t["mesh"]
		var villager = t["villager"]
		if not is_instance_valid(mi) or not is_instance_valid(villager) or not villager.is_alive:
			if is_instance_valid(mi):
				mi.queue_free()
			continue
		valid_threads.append(t)
	_tracking_threads_list = valid_threads
	
	for t in _tracking_threads_list:
		var mi: MeshInstance3D = t["mesh"]
		var villager = t["villager"]
		var b_pos: Vector3 = t["building_pos"]
		var is_worker: bool = t["is_worker"]
		
		var v_pos: Vector3 = villager.global_position + Vector3(0, 0.75, 0)
		var dist: float = b_pos.distance_to(v_pos)
		
		if dist < 1.0:
			mi.visible = false
			continue
		
		mi.visible = true
		
		var line_color: Color
		if is_worker:
			line_color = Color(1.0, 1.0, 1.0, 0.65 * time_pulse)
		else:
			line_color = Color(0.7, 0.85, 1.0, 0.45 * time_pulse)
		
		var im: ImmediateMesh = mi.mesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		
		var arc_h: float = minf(dist * 0.15, THREAD_ARC_HEIGHT)
		
		for i in range(THREAD_SEGMENTS + 1):
			var frac: float = float(i) / float(THREAD_SEGMENTS)
			
			var point: Vector3 = b_pos.lerp(v_pos, frac)
			
			var arc_factor: float = 4.0 * frac * (1.0 - frac)
			point.y += arc_h * arc_factor
			
			var edge_alpha: float = 1.0
			if frac < 0.05:
				edge_alpha = frac / 0.05
			elif frac > 0.95:
				edge_alpha = (1.0 - frac) / 0.05
			
			var seg_color := Color(line_color.r, line_color.g, line_color.b, line_color.a * edge_alpha)
			im.surface_set_color(seg_color)
			im.surface_add_vertex(point)
		
		im.surface_end()

func apply_hover_tint(node: Node3D, color: Color = Color(1.5, 1.5, 1.2)) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			for i in range(child.get_surface_override_material_count()):
				var mat = child.get_surface_override_material(i)
				if not mat: mat = child.mesh.surface_get_material(i)
				if mat and mat is StandardMaterial3D:
					if not mat.has_meta("original_albedo"):
						mat.set_meta("original_albedo", mat.albedo_color)
					mat.albedo_color = mat.albedo_color * color
		else:
			apply_hover_tint(child, color)

func remove_hover_tint(node: Node3D) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			for i in range(child.get_surface_override_material_count()):
				var mat = child.get_surface_override_material(i)
				if not mat: mat = child.mesh.surface_get_material(i)
				if mat and mat is StandardMaterial3D and mat.has_meta("original_albedo"):
					mat.albedo_color = mat.get_meta("original_albedo")
					mat.remove_meta("original_albedo")
		else:
			remove_hover_tint(child)
