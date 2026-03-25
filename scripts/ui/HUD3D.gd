extends CanvasLayer

const _SelectionMgrClass = preload("res://scripts/ui/SelectionManager.gd")
var _cinzel_font = preload("res://assets/fonts/Cinzel.ttf")

const STAT_ICON_DIR := "res://assets/ui/icons/stats/"
var _stat_icons: Dictionary = {}
var _gender_icons: Dictionary = {}

var _gm: Node = null
var _svc: Node = null

@onready var _lbl_wood: Label = $TopBar/MainHBox/ResourceSection/ResHBox/WoodVBox/WoodIconRow/WoodValue
@onready var _lbl_stone: Label = $TopBar/MainHBox/ResourceSection/ResHBox/StoneVBox/StoneIconRow/StoneValue
@onready var _lbl_food: Label = $TopBar/MainHBox/ResourceSection/ResHBox/FoodVBox/FoodIconRow/FoodValue
@onready var _lbl_population: Label = $TopBar/MainHBox/PopSection/PopHBox/PopVBox/PopIconRow/PopValue
@onready var _lbl_morale: Label = $TopBar/MainHBox/PopSection/PopHBox/MoraleVBox/MoraleIconRow/MoraleValue
@onready var _lbl_houses: Label = $TopBar/MainHBox/PopSection/PopHBox/HousesVBox/HousesIconRow/HousesValue
@onready var _lbl_defense: Label = $TopBar/MainHBox/PopSection/PopHBox/DefenseVBox/DefenseIconRow/DefenseValue
@onready var _lbl_time: Label = $TopBar/MainHBox/TimeSection/TimeVBox/TimeRow/TimeLabel
@onready var _lbl_season: Label = $TopBar/MainHBox/TimeSection/TimeVBox/SeasonRow/SeasonLabel
@onready var _lbl_fps: Label = $FPSLabel
var _speed_helper = null

@onready var _villager_panel: PanelContainer = $VillagerPanel
@onready var vp_scroll: ScrollContainer = $VillagerPanel/VPScroll
@onready var vp_vbox: VBoxContainer = $VillagerPanel/VPScroll/VPVBox
@onready var vp_name: Label = $VillagerPanel/VPScroll/VPVBox/NameLabel
@onready var vp_job: Label = $VillagerPanel/VPScroll/VPVBox/JobLabel
@onready var vp_trait: Label = $VillagerPanel/VPScroll/VPVBox/TraitLabel
@onready var vp_state: Label = $VillagerPanel/VPScroll/VPVBox/StateLabel
@onready var vp_sick: Label = $VillagerPanel/VPScroll/VPVBox/SickLabel
@onready var vp_pregnant: Label = $VillagerPanel/VPScroll/VPVBox/PregnantLabel
@onready var _bars_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/BarsContainer
@onready var buffs_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/BuffsContainer
@onready var _inv_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/InvContainer
@onready var _close_btn: Button = $VillagerPanel/VPScroll/VPVBox/CloseButton

@onready var _notif_container: VBoxContainer = $NotifContainer
var _build_helper = null

var _hovered_building: String = ""

var _combat_helper = null
var _alarm_system: Node = null
var _bandit_manager: Node = null

var _bars: Dictionary = {}

var _selected_villager: Node = null
var _selected_building = null
var _selected_site = null
var _panel_visible: bool = false
var _panel_helper: HUDPanelHelper = null
var _farm_panel: HUDFarmPanel = null
var _refresh_timer: float = 0.0
var _visuals_helper = null

var _card_style_normal: StyleBoxFlat = null
var _card_style_hover: StyleBoxFlat = null

var _pause_helper: HUDPauseMenu = null
var _notif_helper: HUDNotifications = null

var _selection_mgr: Control = null
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	_panel_helper = HUDPanelHelper.new(self)
	_farm_panel = HUDFarmPanel.new(self)
	_pause_helper = HUDPauseMenu.new(self )
	_notif_helper = HUDNotifications.new(self, _notif_container)
	
	_load_stat_icons()
	
	_build_bar("health", "Salud", Color(0.9, 0.2, 0.2), Color(0.3, 0.1, 0.1))
	_build_bar("energy", "Energía", Color(0.2, 0.7, 0.9), Color(0.1, 0.15, 0.25))
	_build_bar("hunger", "Hambre", Color(0.8, 0.5, 0.2), Color(0.2, 0.15, 0.05))
	_build_bar("thirst", "Sed", Color(0.1, 0.5, 0.8), Color(0.05, 0.15, 0.3))
	_build_bar("happiness", "Felicidad", Color(0.9, 0.8, 0.2), Color(0.25, 0.2, 0.05))
	_build_bar("warmth", "Calor", Color(0.9, 0.4, 0.1), Color(0.25, 0.1, 0.05))
	
	_speed_helper = preload("res://scripts/ui/helpers/HUDSpeedControls.gd").new(self)
	
	_build_helper = preload("res://scripts/ui/helpers/HUDBuildMenu.gd").new(self)
	_combat_helper = preload("res://scripts/ui/helpers/HUDCombatPanel.gd").new(self)
	_visuals_helper = preload("res://scripts/ui/helpers/HUDSelectionVisuals.gd").new(self)
	
	_close_btn.pressed.connect(func(): _villager_panel.visible = false; _panel_visible = false; _selected_villager = null; _selected_building = null; _selected_site = null)
	_close_btn.text = "Cerrar"
	_close_btn.custom_minimum_size = Vector2(0, 30)
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.08, 0.07, 0.05, 0.9)
	close_style.set_corner_radius_all(6)
	close_style.set_border_width_all(1)
	close_style.border_color = Color(0.45, 0.38, 0.18, 0.6)
	close_style.content_margin_left = 8
	close_style.content_margin_right = 8
	close_style.content_margin_top = 4
	close_style.content_margin_bottom = 4
	_close_btn.add_theme_stylebox_override("normal", close_style)
	var close_hover := close_style.duplicate()
	close_hover.bg_color = Color(0.15, 0.12, 0.06, 0.95)
	close_hover.border_color = Color(0.75, 0.60, 0.22, 0.8)
	_close_btn.add_theme_stylebox_override("hover", close_hover)
	_close_btn.add_theme_color_override("font_color", Color(0.70, 0.65, 0.48))
	_close_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.50))
	
	await get_tree().process_frame
	_svc = get_node_or_null("/root/Services")
	if _svc:
		_svc.ensure_ready()
		_gm = _svc.game_manager
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_gm.connect("resources_changed", _on_resources_changed)
		_gm.connect("game_notification", _on_notification)
		_on_resources_changed(_gm.resources)
	
	_pause_helper.build_log_panel()
	_pause_helper.build_pause_menu()
	
	_selection_mgr = _SelectionMgrClass.new()
	_selection_mgr.name = "SelectionManager"
	add_child(_selection_mgr)
	
	_panel_helper.cache_services()
	
	_alarm_system = get_node_or_null("/root/Main/AlarmSystem")
	_bandit_manager = get_node_or_null("/root/Main/BanditManager")
	
	var _arrow_script = load("res://scripts/ui/BanditArrowIndicator.gd")
	if _arrow_script:
		var arrows := Control.new()
		arrows.set_script(_arrow_script)
		arrows.name = "BanditArrows"
		add_child(arrows)
	
	var _ui = get_node_or_null("/root/UITheme")
	if _ui:
		_card_style_normal = _ui.panel_normal
		_card_style_hover = _ui.panel_hover
	else:
		_card_style_normal = StyleBoxFlat.new()
		_card_style_normal.bg_color = Color(0.10, 0.09, 0.07, 0.85)
		_card_style_normal.set_corner_radius_all(8)
		_card_style_normal.set_border_width_all(2)
		_card_style_normal.border_color = Color(0.45, 0.38, 0.18, 0.6)
		_card_style_normal.shadow_color = Color(0, 0, 0, 0.4)
		_card_style_normal.shadow_size = 4
		_card_style_normal.shadow_offset = Vector2(0, 2)
		
		_card_style_hover = StyleBoxFlat.new()
		_card_style_hover.bg_color = Color(0.18, 0.15, 0.08, 0.95)
		_card_style_hover.set_corner_radius_all(8)
		_card_style_hover.set_border_width_all(2)
		_card_style_hover.border_color = Color(0.85, 0.70, 0.25, 0.9)
		_card_style_hover.shadow_color = Color(0.6, 0.45, 0.1, 0.3)
		_card_style_hover.shadow_size = 8
		_card_style_hover.shadow_offset = Vector2(0, 0)
	
	var el = _svc.event_log if _svc else get_node_or_null("/root/EventLog")
	if el:
		el.event_logged.connect(_pause_helper.on_event_logged)



func _on_lord_mode_pressed() -> void:
	var lord = get_node_or_null("/root/Main/LordMode")
	if lord and lord.has_method("toggle"):
		lord.toggle()

func _load_stat_icons() -> void:
	"""Pre-load all stat icon textures."""
	var icon_map: Dictionary = {
		"health": "icon_health.png",
		"energy": "icon_energy.png",
		"hunger": "icon_hunger.png",
		"thirst": "icon_thirst.png",
		"happiness": "icon_happiness.png",
		"warmth": "icon_warmth.png",
	}
	for stat_key in icon_map:
		var path: String = STAT_ICON_DIR + icon_map[stat_key]
		if ResourceLoader.exists(path):
			_stat_icons[stat_key] = load(path)
	var male_path: String = STAT_ICON_DIR + "icon_male.png"
	var female_path: String = STAT_ICON_DIR + "icon_female.png"
	if ResourceLoader.exists(male_path):
		_gender_icons["male"] = load(male_path)
	if ResourceLoader.exists(female_path):
		_gender_icons["female"] = load(female_path)

func _build_bar(key: String, label_text: String, fill_color: Color, bg_color: Color) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_bars_container.add_child(hbox)
	
	var icon_tex: Texture2D = _stat_icons.get(key, null)
	if icon_tex:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(18, 18)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon_rect)
	else:
		var emoji_map: Dictionary = {"health": "❤️", "energy": "⚡", "hunger": "🍗", "thirst": "💧", "happiness": "😊", "warmth": "🔥"}
		var fallback_lbl := Label.new()
		fallback_lbl.text = emoji_map.get(key, "●")
		fallback_lbl.add_theme_font_size_override("font_size", 12)
		fallback_lbl.custom_minimum_size = Vector2(18, 18)
		hbox.add_child(fallback_lbl)
	
	var lbl_node := Label.new()
	lbl_node.text = label_text
	lbl_node.add_theme_font_size_override("font_size", 10)
	lbl_node.add_theme_color_override("font_color", Color(0.78, 0.74, 0.60))
	lbl_node.custom_minimum_size.x = 62
	hbox.add_child(lbl_node)
	
	var bar_panel := PanelContainer.new()
	bar_panel.custom_minimum_size = Vector2(120, 16)
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = bg_color.darkened(0.3)
	bar_style.set_corner_radius_all(4)
	bar_style.set_border_width_all(1)
	bar_style.border_color = Color(0.25, 0.22, 0.15, 0.6)
	bar_style.content_margin_left = 0
	bar_style.content_margin_right = 0
	bar_style.content_margin_top = 0
	bar_style.content_margin_bottom = 0
	bar_panel.add_theme_stylebox_override("panel", bar_style)
	hbox.add_child(bar_panel)
	
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(120, 16)
	bar_panel.add_child(inner)
	
	var bar_fill_panel := PanelContainer.new()
	bar_fill_panel.position = Vector2(2, 2)
	bar_fill_panel.size = Vector2(0, 12)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(3)
	fill_style.content_margin_left = 0
	fill_style.content_margin_right = 0
	fill_style.content_margin_top = 0
	fill_style.content_margin_bottom = 0
	bar_fill_panel.add_theme_stylebox_override("panel", fill_style)
	inner.add_child(bar_fill_panel)
	
	var val_lbl := Label.new()
	val_lbl.text = "0"
	val_lbl.add_theme_font_size_override("font_size", 9)
	val_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	val_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	val_lbl.add_theme_constant_override("shadow_offset_x", 1)
	val_lbl.add_theme_constant_override("shadow_offset_y", 1)
	val_lbl.position = Vector2(4, 0)
	inner.add_child(val_lbl)
	
	_bars[key] = {"fill": bar_fill_panel, "fill_style": fill_style, "val_lbl": val_lbl, "container": hbox, "base_color": fill_color}

func _update_bar(key: String, value: float, max_val: float) -> void:
	if not _bars.has(key): return
	var data: Dictionary = _bars[key]
	var pct: float = clampf(value / maxf(max_val, 1.0), 0.0, 1.0)
	var bar_w: float = clampf(pct * 116.0, 0.0, 116.0)
	data["fill"].size = Vector2(bar_w, 12)
	data["val_lbl"].text = "%d" % int(value)
	


func _on_placement_done(_btype: String, _pos: Vector3) -> void:
	pass

func _on_plot_done(_plot_data: Dictionary) -> void:
	pass

func _on_road_done(_points) -> void:
	pass

func _on_palisade_done(_count: int) -> void:
	pass

func _on_placement_cancelled() -> void:
	pass

func _process(delta: float) -> void:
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
	
	_lbl_time.text = _gm.get_time_string()
	_lbl_season.text = _gm.get_season_name()
	match _gm.season:
		0: _lbl_season.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		1: _lbl_season.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		2: _lbl_season.add_theme_color_override("font_color", Color(0.9, 0.6, 0.2))
		3: _lbl_season.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.5
		
		var vm = _panel_helper._vm
		if vm:
			var pop: int = vm.get_population()
			var homeless: int = 0
			for v in vm.villagers:
				if is_instance_valid(v) and (v.home_ref == null):
					homeless += 1
			if homeless > 0:
				_lbl_population.text = "%d  🏚️%d" % [pop, homeless]
				_lbl_population.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
			else:
				_lbl_population.text = str(pop)
				_lbl_population.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
			var total_h: float = 0.0
			var count: int = 0
			for v in vm.villagers:
				if is_instance_valid(v) and v.needs:
					total_h += v.needs.happiness
					count += 1
			var morale: float = total_h / maxf(count, 1)
			_lbl_morale.text = "%d%%" % int(morale)
			if morale >= 70:
				_lbl_morale.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
			elif morale >= 40:
				_lbl_morale.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
			else:
				_lbl_morale.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		
		var bm = _panel_helper._bm
		if bm and bm.has_method("get_built_types"):
			var housing_count: int = 0
			var all_buildings = bm.get_buildings() if bm.has_method("get_buildings") else []
			for b in all_buildings:
				if is_instance_valid(b) and b.type in ["hut", "house", "stone_house"]:
					housing_count += 1
			_lbl_houses.text = str(housing_count)
		
		var alarm = _alarm_system
		if alarm:
			var militia_count: int = alarm.get_militia_count() if alarm.has_method("get_militia_count") else 0
			_lbl_defense.text = str(militia_count)
			if militia_count > 0:
				_lbl_defense.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
			else:
				_lbl_defense.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58))
		
		if _gm: _lbl_food.text = str(_gm.resources.get("food", 0))
		
		if _gm:
			_gm.recalc_resources()
			_lbl_wood.text = str(_gm.resources.get("wood", 0))
			_lbl_stone.text = str(_gm.resources.get("stone", 0))
		
		if _panel_visible:
			if _selected_villager:
				if not is_instance_valid(_selected_villager):
					_villager_panel.visible = false
					_panel_visible = false
				else:
					_refresh_villager_panel()
			elif _selected_site != null:
				_panel_helper.refresh_construction_info(_selected_site)
			elif _selected_building != null:
				if _farm_panel and _farm_panel.is_visible():
					_farm_panel.refresh()
				else:
					_panel_helper.refresh_building_info(_selected_building)
		
		_panel_helper.refresh_combat_panel(delta)
		if _combat_helper:
			_combat_helper.refresh(delta)
	
	_process_notifications()
	if _visuals_helper:
		_visuals_helper.process(delta)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and _relocating_work_zone:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var camera: Camera3D = get_viewport().get_camera_3d()
				if camera:
					var mouse_pos: Vector2 = get_viewport().get_mouse_position()
					var from: Vector3 = camera.project_ray_origin(mouse_pos)
					var dir_vec: Vector3 = camera.project_ray_normal(mouse_pos)
					if dir_vec.y < -0.01:
						var t: float = - from.y / dir_vec.y
						var hit: Vector3 = from + dir_vec * t
						_confirm_relocate(hit)
				get_viewport().set_input_as_handled()
				return
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_relocating_work_zone = false
				_relocate_building = {}
				if _relocate_circle and is_instance_valid(_relocate_circle):
					_relocate_circle.queue_free()
					_relocate_circle = null
				_hide_selection_circle()
				get_viewport().set_input_as_handled()
				return
		
		if event.pressed:
			var placer = get_node_or_null("/root/Main/BuildPlacement")
			if placer and placer.is_placing:
				return
			var plot_placer = get_node_or_null("/root/Main/PlotPlacement")
			if plot_placer and plot_placer.is_active():
				return
			var road_placer = get_node_or_null("/root/Main/RoadPlacement")
			if road_placer and road_placer.is_active():
				return
		
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var mouse: Vector2 = get_viewport().get_mouse_position()
				var build_panel: PanelContainer = $BuildPanel
				if build_panel and build_panel.get_global_rect().has_point(mouse):
					return
				if _category_tray and _category_tray.visible and _category_tray.get_global_rect().has_point(mouse):
					return
				if _build_tooltip.visible and _build_tooltip.get_global_rect().has_point(mouse):
					return
				if _build_helper:
					_build_helper.hide_panels()
				if _villager_panel.visible:
					if _villager_panel.get_global_rect().has_point(mouse):
						return
				if _farm_panel and _farm_panel.is_visible() and _farm_panel._panel.get_global_rect().has_point(mouse):
					return
				if _pause_helper.log_panel and _pause_helper.log_panel.visible and _pause_helper.log_panel.get_global_rect().has_point(mouse):
					return
				_left_pressed = true
				_left_press_pos = mouse
				if _selection_mgr:
					_selection_mgr.handle_left_pressed(mouse)
			else:
				if _left_pressed:
					_left_pressed = false
					var mouse: Vector2 = get_viewport().get_mouse_position()
					var was_box: bool = false
					if _selection_mgr:
						was_box = _selection_mgr.handle_left_released(mouse)
					if not was_box:
						_try_select()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var mouse: Vector2 = get_viewport().get_mouse_position()
			if _selection_mgr and _selection_mgr.handle_right_click(mouse):
				return
			_try_cancel_construction()
	
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if _selection_mgr and not _selection_mgr.selected_villagers.is_empty():
					_selection_mgr.deselect_all()
				else:
					_pause_helper.toggle_pause_menu()
			KEY_L:
				if not _pause_helper.pause_visible:
					_pause_helper.toggle_log_panel()
			KEY_F5:
				var sm = get_node_or_null("/root/SaveManager")
				if sm:
					if _gm: _gm.game_notification.emit("💾 Guardando partida...", "info")
					sm.save_game(0)
					if _gm: _gm.game_notification.emit("✅ Partida guardada (Slot 0)", "success")
			KEY_F9:
				var sm = get_node_or_null("/root/SaveManager")
				if sm: sm.reload_and_load_game(0)

func _try_select() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera: return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var bm = _panel_helper._bm
	
	# 1) Intentar seleccionar sitio de construcción (PRIORIDAD MÁXIMA)
	if bm and bm.has_method("get_construction_sites"):
		var sites: Array = bm.get_construction_sites()
		var best_site = null
		var best_site_dist: float = 60.0
		for site in sites:
			var site_pos: Vector3 = site.position
			if camera.is_position_behind(site_pos): continue
			var screen: Vector2 = camera.unproject_position(site_pos)
			var d: float = screen.distance_to(mouse_pos)
			if d < best_site_dist:
				best_site = site
				best_site_dist = d
		if best_site != null:
			_selected_villager = null
			_selected_building = null
			_selected_site = best_site
			_panel_visible = true
			_villager_panel.visible = true
			_panel_helper.show_construction_info(best_site)
			_hide_selection_circle()
			return
	
	if bm and bm.has_method("get_all_buildings"):
		var buildings: Array = bm.get_all_buildings()
		var best_bld = null
		var best_bld_dist: float = 99999.0
		for building in buildings:
			var bld_pos: Vector3 = building.position
			if camera.is_position_behind(bld_pos): continue
			
			var screen: Vector2 = camera.unproject_position(bld_pos + Vector3(0, 1.5, 0))
			var d: float = screen.distance_to(mouse_pos)
			
			var max_dist: float = 60.0
			if building.type == "camp":
				max_dist = 140.0
				if not camera.is_position_behind(bld_pos + Vector3(-3.0, 1.5, 0)):
					var d_tent: float = camera.unproject_position(bld_pos + Vector3(-3.0, 1.5, 0)).distance_to(mouse_pos)
					d = minf(d, d_tent)
				if not camera.is_position_behind(bld_pos + Vector3(1.5, 0.5, 1.5)):
					var d_fire: float = camera.unproject_position(bld_pos + Vector3(1.5, 0.5, 1.5)).distance_to(mouse_pos)
					d = minf(d, d_fire)
			
			if d < max_dist and d < best_bld_dist:
				best_bld = building
				best_bld_dist = d
		if best_bld != null:
			_selected_villager = null
			_selected_site = null
			_show_building_info(best_bld)
			return
	
	var vm = _panel_helper._vm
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
		_selected_building = null
		_selected_site = null
		_villager_panel.visible = true
		_panel_visible = true
		_clear_tracking_threads()
		_refresh_villager_panel()
		return
	
	var deposit_markers = get_tree().get_nodes_in_group("deposit_markers")
	var best_deposit: Node = null
	var best_dep_dist: float = 80.0
	for dm in deposit_markers:
		if not is_instance_valid(dm): continue
		if not camera.is_position_behind(dm.global_position):
			var screen: Vector2 = camera.unproject_position(dm.global_position)
			var d: float = screen.distance_to(mouse_pos)
			if d < best_dep_dist:
				best_deposit = dm
				best_dep_dist = d
	
	if best_deposit:
		var dep_idx: int = best_deposit.get_meta("deposit_index", -1)
		var rm = get_node_or_null("/root/Main/RockManager")
		if rm and dep_idx >= 0:
			var info: Dictionary = rm.get_deposit_info(dep_idx)
			if not info.is_empty():
				_selected_villager = null
				_selected_building = null
				_selected_site = null
				_show_deposit_info(info, best_deposit.global_position)
				return
	
	var berry_markers_list = get_tree().get_nodes_in_group("berry_markers")
	var best_berry: Node = null
	var best_berry_dist: float = 80.0
	for bmarker in berry_markers_list:
		if not is_instance_valid(bmarker): continue
		if not camera.is_position_behind(bmarker.global_position):
			var screen: Vector2 = camera.unproject_position(bmarker.global_position)
			var d: float = screen.distance_to(mouse_pos)
			if d < best_berry_dist:
				best_berry = bmarker
				best_berry_dist = d
	
	if best_berry:
		var bpm = get_node_or_null("/root/Main/BerryPatchManager")
		if bpm:
			var patch_idx: int = bpm.get_nearest_patch(best_berry.global_position - Vector3(0, 3.0, 0))
			if patch_idx >= 0:
				var info: Dictionary = bpm.get_patch_info(patch_idx)
				if not info.is_empty():
					_selected_villager = null
					_selected_building = null
					_selected_site = null
					_show_berry_info(info, best_berry.global_position)
					return
	
	_villager_panel.visible = false
	if _farm_panel:
		_farm_panel.hide()
	_panel_visible = false
	_selected_villager = null
	_selected_building = null
	_selected_site = null
	if _visuals_helper:
		_visuals_helper.hide_selection_circle()
		_visuals_helper.clear_tracking_threads()

func _show_building_info(building) -> void:
	if building.type == "farm" and building.active:
		_villager_panel.visible = false
		_farm_panel.show(building)
		_selected_building = building
		_panel_visible = true
	else:
		if _farm_panel:
			_farm_panel.hide()
		_panel_helper.show_building_info(building)
		_selected_building = building
	
	var data: Dictionary = building.data
	if data.has("work_radius") and building.active:
		var work_center: Vector3 = building.work_center
		if work_center == Vector3.ZERO:
			work_center = building.position
		var radius: float = data.get("work_radius", 25.0)
		if _visuals_helper:
			_visuals_helper.show_selection_circle(work_center, radius)
		
		var btype: String = building.type
		if btype != "watchtower":
			if _visuals_helper:
				_visuals_helper.add_relocate_button(_inv_container, building)
	else:
		if _visuals_helper:
			_visuals_helper.hide_selection_circle()

func _refresh_villager_panel() -> void: _panel_helper.refresh_villager_panel()

func _try_cancel_construction() -> void:
	"""Click derecho en un sitio de construcción → cancelar y devolver recursos."""
	var site = _hovered_site
	
	if site == null:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if not camera: return
		var mouse_pos: Vector2 = get_viewport().get_mouse_position()
		var from: Vector3 = camera.project_ray_origin(mouse_pos)
		var dir: Vector3 = camera.project_ray_normal(mouse_pos)
		if dir.y >= -0.01: return
		var t: float = - from.y / dir.y
		var hit: Vector3 = from + dir * t
		
		var bm = _panel_helper._bm
		if not bm or not bm.has_method("get_construction_at"): return
		site = bm.get_construction_at(hit, 5.0)
	
	if site:
		_clear_construction_hover()
		var bm = _panel_helper._bm
		if bm:
			bm.cancel_construction(site)
		if _selected_site != null:
			_selected_site = null
			_villager_panel.visible = false
			_panel_visible = false

func _process_construction_hover(delta: float) -> void:
	"""Detectar sitio de construcción bajo el cursor y resaltarlo en rojo."""
	_hover_timer -= delta
	if _hover_timer > 0.0: return
	_hover_timer = 0.08

	var placer = get_node_or_null("/root/Main/BuildPlacement")
	if placer and placer.is_placing: 
		_clear_construction_hover()
		return
	var palisade_placer = get_node_or_null("/root/Main/PalisadePlacement")
	if palisade_placer and palisade_placer.state != 0:
		_clear_construction_hover()
		return
	if _relocating_work_zone:
		_clear_construction_hover()
		return

	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera:
		_clear_construction_hover()
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	
	var build_panel: PanelContainer = $BuildPanel
	if build_panel and build_panel.get_global_rect().has_point(mouse_pos):
		_clear_construction_hover()
		return
	if _villager_panel.visible and _villager_panel.get_global_rect().has_point(mouse_pos):
		_clear_construction_hover()
		return

	var from: Vector3 = camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01:
		_clear_construction_hover()
		return
	var t: float = -from.y / dir.y
	var hit: Vector3 = from + dir * t

	var bm = _panel_helper._bm
	if not bm or not bm.has_method("get_construction_at"):
		_clear_construction_hover()
		return

	var site = bm.get_construction_at(hit, 4.0)

	if site == _hovered_site:
		if _hover_highlight and is_instance_valid(_hover_highlight):
			var pulse: float = sin(Time.get_ticks_msec() * 0.006) * 0.15 + 0.85
			var mat: StandardMaterial3D = _hover_highlight.material_override
			if mat:
				mat.albedo_color = Color(1.0, 0.2, 0.1, 0.35 * pulse)
		return

	_clear_construction_hover()

	if site == null: return

	_hovered_site = site

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.3
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	ring.position = site.position + Vector3(0, 0.2, 0)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.2, 0.1, 0.35)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.no_depth_test = true
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	ring.name = "HoverRing"
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var main = get_node_or_null("/root/Main")
	if main:
		main.add_child(ring)
	_hover_highlight = ring

	if site.node and is_instance_valid(site.node):
		_apply_hover_tint(site.node)

func _apply_hover_tint(node: Node3D) -> void:
	"""Aplicar tinte rojo a todos los MeshInstance3D de un nodo (recursivo)."""
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			if mi.material_override and not mi.has_meta("hover_orig_color"):
				mi.set_meta("hover_orig_color", mi.material_override.albedo_color)
				var c: Color = mi.material_override.albedo_color
				mi.material_override.albedo_color = c.lerp(Color(1.0, 0.15, 0.1), 0.4)
		if child.get_child_count() > 0:
			_apply_hover_tint(child)

func _remove_hover_tint(node: Node3D) -> void:
	"""Restaurar colores originales después del hover."""
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			if mi.has_meta("hover_orig_color") and mi.material_override:
				mi.material_override.albedo_color = mi.get_meta("hover_orig_color")
				mi.remove_meta("hover_orig_color")
		if child.get_child_count() > 0:
			_remove_hover_tint(child)

func _clear_construction_hover() -> void:
	"""Limpiar highlight del sitio hovered."""
	if _hovered_site != null:
		if _hovered_site.node and is_instance_valid(_hovered_site.node):
			_remove_hover_tint(_hovered_site.node)
		_hovered_site = null
	if _hover_highlight and is_instance_valid(_hover_highlight):
		_hover_highlight.queue_free()
		_hover_highlight = null

func _on_resources_changed(res: Dictionary) -> void:
	_lbl_wood.text = str(res.get("wood", 0))
	_lbl_stone.text = str(res.get("stone", 0))

func _on_notification(message: String, type: String) -> void:
	if _notif_helper:
		_notif_helper.show_notification(message, type)

func _process_notifications() -> void:
	if _notif_helper:
		_notif_helper.process_expirations()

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




func _show_deposit_info(info: Dictionary, _world_pos: Vector3) -> void:
	_panel_visible = true
	_villager_panel.visible = true
	var type_name: String = info.get("type_name", "Desconocido")
	var icon: String = info.get("icon", "")
	var quality: int = info.get("quality", 1)
	var remaining: int = info.get("remaining", 0)
	var max_cap: int = info.get("max_capacity", 1)
	var quality_name: String = info.get("quality_name", "")
	var pct: int = int(float(remaining) / float(maxi(max_cap, 1)) * 100.0)
	var stars: String = ""
	for _s in quality: stars += "*"
	var text: String = icon + " Yacimiento de " + type_name + "\n"
	text += stars + " " + quality_name + "\n\n"
	text += "Recursos: " + str(remaining) + " / " + str(max_cap) + " (" + str(pct) + "%%)\n"
	text += "\nConstruye una Mina cerca\npara extraer recursos"
	if _panel_helper and _panel_helper.has_method("show_generic_info"):
		_panel_helper.show_generic_info(text)

func _show_berry_info(info: Dictionary, _world_pos: Vector3) -> void:
	_panel_visible = true
	_villager_panel.visible = true
	var _quality: int = info.get("quality", 1)
	var berries: int = info.get("berries", 0)
	var max_b: int = info.get("max_berries", 1)
	var fill: int = info.get("fill_percent", 0)
	var season: String = info.get("season", "")
	var season_yield: int = info.get("season_yield", 0)
	var stars: String = info.get("quality_stars", "⭐")
	
	var text: String = "🫐 Parche de Bayas\n"
	text += stars + "\n\n"
	text += "Bayas: " + str(berries) + " / " + str(max_b) + " (" + str(fill) + "%%)\n"
	text += "Estación: " + season + " (" + str(season_yield) + "%% producción)\n"
	text += "\nConstruye una Choza de Recolector\ncerca para recolectar"
	if _panel_helper and _panel_helper.has_method("show_generic_info"):
		_panel_helper.show_generic_info(text)
