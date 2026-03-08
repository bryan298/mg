extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  HUD3D.gd — UI premium completa del juego 3D
##  Portado con TODA la UI del 2D + mejoras 3D
## ═══════════════════════════════════════════════════════════

var _gm: Node = null

# ── Barra superior (usados por HUDBuildHelper) ──────────
var _lbl_wood: Label
var _lbl_stone: Label
var _lbl_food: Label
var _lbl_population: Label
var _lbl_time: Label
var _lbl_season: Label
var _lbl_morale: Label
@warning_ignore("unused_private_class_variable")
var _speed_buttons: Array = []
@warning_ignore("unused_private_class_variable")
var _speed_label: Label
var _lbl_fps: Label

# ── Panel aldeano (usados por HUDBuildHelper/HUDPanelHelper) ──
var _villager_panel: PanelContainer
@warning_ignore("unused_private_class_variable")
var _vp_scroll: ScrollContainer
@warning_ignore("unused_private_class_variable")
var _vp_vbox: VBoxContainer
@warning_ignore("unused_private_class_variable")
var _vp_name: Label
@warning_ignore("unused_private_class_variable")
var _vp_job: Label
@warning_ignore("unused_private_class_variable")
var _vp_trait: Label
@warning_ignore("unused_private_class_variable")
var _vp_state: Label
@warning_ignore("unused_private_class_variable")
var _vp_sick: Label
@warning_ignore("unused_private_class_variable")
var _vp_pregnant: Label
var _bars: Dictionary = {}
@warning_ignore("unused_private_class_variable")
var _buffs_container: VBoxContainer
@warning_ignore("unused_private_class_variable")
var _inv_container: VBoxContainer
var _selected_villager: Node = null
var _selected_building: Dictionary = {}
var _panel_visible: bool = false
var _panel_helper: HUDPanelHelper = null
var _build_helper: HUDBuildHelper = null
var _refresh_timer: float = 0.0

# ── Notificaciones ───────────────────────────────────────
var _notif_container: VBoxContainer


func _ready() -> void:
	layer = 10
	_panel_helper = HUDPanelHelper.new(self)
	_build_helper = HUDBuildHelper.new(self)
	_build_helper.build_top_bar()
	_build_helper.build_villager_panel()
	_build_notifications()
	
	await get_tree().process_frame
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_gm.connect("resources_changed", _on_resources_changed)
		_gm.connect("notification", _on_notification)
		_on_resources_changed(_gm.resources)
	
	# FPS counter (esquina inferior izquierda)
	_lbl_fps = Label.new()
	_lbl_fps.text = "FPS: --"
	_lbl_fps.add_theme_font_size_override("font_size", 12)
	_lbl_fps.add_theme_color_override("font_color", Color(0.5, 0.9, 0.4, 0.7))
	_lbl_fps.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_lbl_fps.add_theme_constant_override("shadow_offset_x", 1)
	_lbl_fps.add_theme_constant_override("shadow_offset_y", 1)
	_lbl_fps.anchor_top = 1.0
	_lbl_fps.anchor_left = 0.0
	_lbl_fps.offset_left = 8
	_lbl_fps.offset_top = -28
	_lbl_fps.offset_bottom = -8
	add_child(_lbl_fps)

## ═══════════════════════════════════════════════════════════
##  BARRA SUPERIOR — Estilo Manor Lords
## ═══════════════════════════════════════════════════════════
func _build_top_bar() -> void: pass # Moved to HUDBuildHelper

func _on_speed_pressed(spd: float) -> void: _build_helper.on_speed_pressed(spd)

func _highlight_speed_button(active_speed: float) -> void: _build_helper.highlight_speed_button(active_speed)

func _styled_section(parent: Node) -> PanelContainer: return _build_helper._styled_section(parent)

func _gold_sep(parent: Node) -> void: _build_helper._gold_sep(parent)

func _res_icon_lbl(icon: String, value: String, tooltip: String, parent: Node) -> Label:
	return _build_helper._res_icon_lbl(icon, value, tooltip, parent)

func _build_villager_panel() -> void: pass # Moved to HUDBuildHelper

func _build_bar(key: String, label_text: String, fill_color: Color, bg_color: Color) -> void:
	_build_helper.build_bar(key, label_text, fill_color, bg_color)


func _update_bar(key: String, value: float, max_val: float) -> void:
	if not _bars.has(key): return
	var data: Dictionary = _bars[key]
	data["fill"].size.x = clampf((value / max_val) * 126.0, 0.0, 126.0)
	data["val_lbl"].text = "%d" % int(value)


## ═══════════════════════════════════════════════════════════
##  NOTIFICACIONES
## ═══════════════════════════════════════════════════════════
func _build_notifications() -> void:
	_notif_container = VBoxContainer.new()
	_notif_container.anchor_left = 0.0
	_notif_container.anchor_top = 1.0
	_notif_container.anchor_bottom = 1.0
	_notif_container.offset_left = 10
	_notif_container.offset_top = -200
	_notif_container.offset_bottom = -10
	_notif_container.offset_right = 400
	_notif_container.add_theme_constant_override("separation", 4)
	add_child(_notif_container)
	
	# ═══ PANEL DE CONSTRUCCIÓN (esquina inferior derecha) ═══
	var build_panel := PanelContainer.new()
	build_panel.anchor_left = 1.0
	build_panel.anchor_right = 1.0
	build_panel.anchor_top = 1.0
	build_panel.anchor_bottom = 1.0
	build_panel.offset_left = -280
	build_panel.offset_right = -8
	build_panel.offset_top = -220
	build_panel.offset_bottom = -8
	var bp_style := StyleBoxFlat.new()
	bp_style.bg_color = Color(0.06, 0.06, 0.1, 0.94)
	bp_style.set_border_width_all(2)
	bp_style.border_color = Color(0.6, 0.5, 0.2, 0.6)
	bp_style.set_corner_radius_all(8)
	bp_style.content_margin_left = 10
	bp_style.content_margin_right = 10
	bp_style.content_margin_top = 8
	bp_style.content_margin_bottom = 8
	build_panel.add_theme_stylebox_override("panel", bp_style)
	add_child(build_panel)
	
	var bp_vbox := VBoxContainer.new()
	bp_vbox.add_theme_constant_override("separation", 4)
	build_panel.add_child(bp_vbox)
	_lbl(bp_vbox, "🏗️ Construir", 14, Color(0.9, 0.8, 0.5))
	
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	var types: Array = BD.get_buildable()
	for btype in types:
		var data: Dictionary = BD.get_building(btype)
		var cost_str: String = ""
		for res in data.get("cost", {}):
			var icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
			cost_str += "%s%d " % [icons.get(res, res), data["cost"][res]]
		
		var btn := Button.new()
		btn.text = "%s %s — %s" % [data.get("icon", "🏠"), data.get("name", btype), cost_str]
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(_on_build_pressed.bind(btype))
		bp_vbox.add_child(btn)


func _on_build_pressed(btype: String) -> void:
	"""Construir edificio frente a la cámara (cerca del camp)."""
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if not bm: return
	
	# Posicionar cerca del camp con offset aleatorio
	var camp_pos: Vector3 = bm.get_camp_pos()
	var angle: float = randf() * TAU
	var dist: float = randf_range(6.0, 14.0)
	var pos := camp_pos + Vector3(cos(angle) * dist, 0, sin(angle) * dist)
	
	bm.place_building(btype, pos)


## ═══════════════════════════════════════════════════════════
##  PROCESS — Actualiza cada frame
## ═══════════════════════════════════════════════════════════
func _process(delta: float) -> void:
	# FPS (usar delta real, sin escalar por time_scale)
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	var fps: int = int(1.0 / maxf(real_delta, 0.0001))
	_lbl_fps.text = "FPS: %d" % fps
	if fps >= 55:
		_lbl_fps.add_theme_color_override("font_color", Color(0.5, 0.9, 0.4, 0.7))
	elif fps >= 30:
		_lbl_fps.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3, 0.8))
	else:
		_lbl_fps.add_theme_color_override("font_color", Color(0.95, 0.3, 0.3, 0.9))
	
	if not _gm: return
	
	# Tiempo
	var icon: String = "☀️" if _gm.is_daytime() else "🌙"
	_lbl_time.text = "%s %s" % [icon, _gm.get_time_string()]
	var season_icons: Dictionary = {0: "🌿", 1: "🌻", 2: "🍂", 3: "❄️"}
	_lbl_season.text = "%s %s" % [season_icons.get(_gm.season, "🌿"), _gm.get_season_name()]
	match _gm.season:
		0: _lbl_season.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		1: _lbl_season.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		2: _lbl_season.add_theme_color_override("font_color", Color(0.9, 0.6, 0.2))
		3: _lbl_season.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	# Población y Moral
	var vm = get_node_or_null("/root/Main/VillagerManager")
	if vm:
		_lbl_population.text = str(vm.get_population())
		# Calcular Moral global (promedio happiness)
		var total_h: float = 0.0
		var count: int = 0
		for v in vm.villagers:
			if is_instance_valid(v) and v.needs:
				total_h += v.needs.happiness
				count += 1
		var morale: float = total_h / maxf(count, 1)
		_lbl_morale.text = "%d" % int(morale)
		# Color según nivel
		if morale >= 70:
			_lbl_morale.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		elif morale >= 40:
			_lbl_morale.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		else:
			_lbl_morale.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
	var fm = get_node_or_null("/root/Main/FoodManager")
	if fm: _lbl_food.text = str(fm.get_total_food_count())
	
	# Refresh panel cada 0.5s (aldeano o edificio)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.5
		if _panel_visible:
			if _selected_villager:
				if not is_instance_valid(_selected_villager):
					_villager_panel.visible = false
					_panel_visible = false
				else:
					_refresh_villager_panel()
			elif not _selected_building.is_empty():
				_show_building_info(_selected_building)
	
	# Limpiar notifs expiradas (remove_child para efecto inmediato)
	for child in _notif_container.get_children():
		if child.has_meta("expire_time") and Time.get_ticks_msec() > child.get_meta("expire_time"):
			_notif_container.remove_child(child)
			child.queue_free()


## ═══════════════════════════════════════════════════════════
##  CLICK  — Seleccionar aldeano
## ═══════════════════════════════════════════════════════════
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# No procesar si hicimos click dentro del panel
		if _villager_panel.visible:
			var mouse: Vector2 = get_viewport().get_mouse_position()
			if _villager_panel.get_global_rect().has_point(mouse):
				return
		_try_select()


func _try_select() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera: return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	
	# 1) Intentar seleccionar aldeano
	var vm = get_node_or_null("/root/Main/VillagerManager")
	var best: Node = null
	var best_screen_dist: float = 60.0
	
	if vm:
		for v in vm.villagers:
			if not is_instance_valid(v): continue
			if not camera.is_position_behind(v.global_position):
				var screen: Vector2 = camera.unproject_position(v.global_position)
				var d: float = screen.distance_to(mouse_pos)
				if d < best_screen_dist:
					best = v
					best_screen_dist = d
	
	if best:
		_selected_villager = best
		_selected_building = {}
		_villager_panel.visible = true
		_panel_visible = true
		_refresh_villager_panel()
		return
	
	# 2) Intentar seleccionar edificio (raycast al mundo)
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if bm and bm.has_method("get_building_at"):
		var from: Vector3 = camera.project_ray_origin(mouse_pos)
		var dir: Vector3 = camera.project_ray_normal(mouse_pos)
		# Intersectar con plano Y=0 (aproximación)
		if dir.y < -0.01:
			var t: float = -from.y / dir.y
			var hit: Vector3 = from + dir * t
			var building: Dictionary = bm.get_building_at(hit, 5.0)
			if not building.is_empty():
				_show_building_info(building)
				return
	
	# Nada seleccionado
	_villager_panel.visible = false
	_panel_visible = false
	_selected_villager = null
	_selected_building = {}


func _show_building_info(building: Dictionary) -> void: _panel_helper.show_building_info(building)
func _refresh_villager_panel() -> void: _panel_helper.refresh_villager_panel()


## ═══════════════════════════════════════════════════════════
##  CALLBACKS
## ═══════════════════════════════════════════════════════════
func _on_resources_changed(res: Dictionary) -> void:
	_lbl_wood.text = str(res.get("wood", 0))
	_lbl_stone.text = str(res.get("stone", 0))


func _on_notification(message: String, type: String) -> void:
	var panel := PanelContainer.new()
	var notif_style := StyleBoxFlat.new()
	notif_style.set_corner_radius_all(6)
	notif_style.content_margin_left = 10
	notif_style.content_margin_right = 10
	notif_style.content_margin_top = 4
	notif_style.content_margin_bottom = 4
	match type:
		"success": notif_style.bg_color = Color(0.08, 0.22, 0.08, 0.92)
		"danger":  notif_style.bg_color = Color(0.28, 0.06, 0.06, 0.92)
		"warning": notif_style.bg_color = Color(0.28, 0.22, 0.04, 0.92)
		_:         notif_style.bg_color = Color(0.08, 0.08, 0.14, 0.92)
	panel.add_theme_stylebox_override("panel", notif_style)
	var notif_lbl := Label.new()
	notif_lbl.text = message
	notif_lbl.add_theme_font_size_override("font_size", 12)
	notif_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.85))
	panel.add_child(notif_lbl)
	panel.set_meta("expire_time", Time.get_ticks_msec() + 5000)
	_notif_container.add_child(panel)
	# remove_child + queue_free para que get_child_count() baje inmediatamente
	while _notif_container.get_child_count() > 6:
		var old = _notif_container.get_child(0)
		_notif_container.remove_child(old)
		old.queue_free()


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════
func _lbl(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _sep_h(parent: Node) -> void:
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	parent.add_child(sep)
