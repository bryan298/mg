extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  HUD3D.gd — UI premium completa del juego 3D
##  Portado con TODA la UI del 2D + mejoras 3D
## ═══════════════════════════════════════════════════════════

var _gm: Node = null

# ── Barra superior ───────────────────────────────────────
var _lbl_wood: Label
var _lbl_stone: Label
var _lbl_food: Label
var _lbl_population: Label
var _lbl_time: Label
var _lbl_season: Label
var _lbl_wolves: Label
var _lbl_morale: Label
var _speed_buttons: Array = []
var _speed_label: Label
var _lbl_fps: Label

# ── Panel aldeano (derecha) ──────────────────────────────
var _villager_panel: PanelContainer
var _vp_scroll: ScrollContainer
var _vp_vbox: VBoxContainer
var _vp_name: Label
var _vp_job: Label
var _vp_trait: Label
var _vp_state: Label
var _vp_sick: Label
var _vp_pregnant: Label
var _bars: Dictionary = {}
var _buffs_container: VBoxContainer
var _inv_container: VBoxContainer
var _selected_villager: Node = null
var _selected_building: Dictionary = {}
var _panel_visible: bool = false
var _refresh_timer: float = 0.0

# ── Notificaciones ───────────────────────────────────────
var _notif_container: VBoxContainer


func _ready() -> void:
	layer = 10
	_build_top_bar()
	_build_villager_panel()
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
func _build_top_bar() -> void:
	# ═══ CONTENEDOR PRINCIPAL ═══
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.5
	top_bar.anchor_right = 0.5
	top_bar.offset_left = -420
	top_bar.offset_right = 420
	top_bar.offset_bottom = 54
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.04, 0.06, 0.92)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.border_width_bottom = 2
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_color = Color(0.55, 0.45, 0.2, 0.6)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	top_bar.add_theme_stylebox_override("panel", style)
	add_child(top_bar)
	
	var main_hbox := HBoxContainer.new()
	main_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	main_hbox.add_theme_constant_override("separation", 6)
	top_bar.add_child(main_hbox)
	
	# ─── SECCIÓN IZQUIERDA: Estación + Tiempo ───
	var time_panel := _styled_section(main_hbox)
	var time_vbox := VBoxContainer.new()
	time_vbox.add_theme_constant_override("separation", 0)
	time_panel.add_child(time_vbox)
	_lbl_season = _lbl(time_vbox, "🌿 Primavera", 13, Color(0.5, 0.95, 0.5))
	_lbl_season.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_time = _lbl(time_vbox, "☀️ Día 1  09:00", 11, Color(0.7, 0.7, 0.8))
	_lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	_gold_sep(main_hbox)
	
	# ─── SECCIÓN CENTRAL: Recursos ───
	var res_panel := _styled_section(main_hbox)
	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 16)
	res_panel.add_child(res_hbox)
	_lbl_wood = _res_icon_lbl("🪵", "0", "Madera", res_hbox)
	_lbl_stone = _res_icon_lbl("🪨", "0", "Piedra", res_hbox)
	_lbl_food = _res_icon_lbl("🍖", "0", "Comida", res_hbox)
	
	_gold_sep(main_hbox)
	
	# ─── SECCIÓN: Población + Lobos ───
	var pop_panel := _styled_section(main_hbox)
	var pop_hbox := HBoxContainer.new()
	pop_hbox.add_theme_constant_override("separation", 14)
	pop_panel.add_child(pop_hbox)
	_lbl_population = _res_icon_lbl("👥", "3", "Población", pop_hbox)
	_lbl_morale = _res_icon_lbl("�", "100", "Aprobación", pop_hbox)
	
	_gold_sep(main_hbox)
	
	# ─── SECCIÓN DERECHA: Velocidad ───
	var speed_panel := _styled_section(main_hbox)
	var speed_vbox := VBoxContainer.new()
	speed_vbox.add_theme_constant_override("separation", 1)
	speed_panel.add_child(speed_vbox)
	
	_speed_label = _lbl(speed_vbox, "▶ ×1", 10, Color(0.6, 0.85, 0.4))
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	
	var speed_hbox := HBoxContainer.new()
	speed_hbox.add_theme_constant_override("separation", 2)
	speed_vbox.add_child(speed_hbox)
	
	var speeds: Array = [
		{"label": "⏸", "speed": 0.0, "tip": "Pausa"},
		{"label": "▶", "speed": 1.0, "tip": "×1"},
		{"label": "▶▶", "speed": 2.0, "tip": "×2"},
		{"label": "▶▶▶", "speed": 3.0, "tip": "×3"},
		{"label": "⏩", "speed": 5.0, "tip": "×5"},
	]
	
	for sp in speeds:
		var btn := Button.new()
		btn.text = sp["label"]
		btn.tooltip_text = sp["tip"]
		btn.custom_minimum_size = Vector2(32, 22)
		btn.add_theme_font_size_override("font_size", 9)
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.15, 0.14, 0.10, 0.8)
		btn_style.set_corner_radius_all(4)
		btn_style.set_border_width_all(1)
		btn_style.border_color = Color(0.4, 0.35, 0.2, 0.5)
		btn_style.content_margin_left = 4
		btn_style.content_margin_right = 4
		btn.add_theme_stylebox_override("normal", btn_style)
		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.25, 0.22, 0.12, 0.9)
		hover_style.border_color = Color(0.7, 0.6, 0.3, 0.8)
		btn.add_theme_stylebox_override("hover", hover_style)
		var pressed_style := btn_style.duplicate()
		pressed_style.bg_color = Color(0.35, 0.30, 0.12, 1.0)
		pressed_style.border_color = Color(0.9, 0.75, 0.3, 1.0)
		btn.add_theme_stylebox_override("pressed", pressed_style)
		btn.pressed.connect(_on_speed_pressed.bind(sp["speed"]))
		speed_hbox.add_child(btn)
		_speed_buttons.append(btn)
	

	
	# Highlight velocidad ×1 por defecto
	_highlight_speed_button(1)


func _on_speed_pressed(spd: float) -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	if gm: gm.game_speed = spd
	
	# ═══ GLOBAL: Engine.time_scale escala TODO el juego ═══
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001  # Cuasi-pausa (delta ≈ 0)
	
	if spd <= 0.0:
		_speed_label.text = "⏸ Pausa"
		_speed_label.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	else:
		_speed_label.text = "▶ ×%d" % int(spd)
		_speed_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.4))
	
	_highlight_speed_button(spd)


func _highlight_speed_button(active_speed: float) -> void:
	var speed_values: Array = [0.0, 1.0, 2.0, 3.0, 5.0]
	for i in range(mini(_speed_buttons.size(), speed_values.size())):
		var btn: Button = _speed_buttons[i]
		if speed_values[i] == active_speed:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
		else:
			btn.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5))





func _styled_section(parent: Node) -> PanelContainer:
	"""Crea una sub-sección con borde sutil."""
	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.07, 0.06, 0.4)
	s.set_corner_radius_all(6)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", s)
	parent.add_child(panel)
	return panel


func _gold_sep(parent: Node) -> void:
	"""Separador vertical dorado premium."""
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1, 36)
	sep.color = Color(0.55, 0.45, 0.2, 0.5)
	parent.add_child(sep)


func _res_icon_lbl(icon: String, value: String, tooltip: String, parent: Node) -> Label:
	"""Recurso con icono arriba y valor abajo."""
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", -2)
	parent.add_child(vbox)
	var icon_lbl := Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_size_override("font_size", 14)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.tooltip_text = tooltip
	vbox.add_child(icon_lbl)
	var val_lbl := Label.new()
	val_lbl.text = value
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.75))
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.tooltip_text = tooltip
	vbox.add_child(val_lbl)
	return val_lbl


## ═══════════════════════════════════════════════════════════
##  PANEL ALDEANO — Click para seleccionar
## ═══════════════════════════════════════════════════════════
func _build_villager_panel() -> void:
	_villager_panel = PanelContainer.new()
	_villager_panel.anchor_left = 1.0
	_villager_panel.anchor_right = 1.0
	_villager_panel.anchor_top = 0.08
	_villager_panel.offset_left = -310
	_villager_panel.offset_right = -8
	_villager_panel.offset_top = 0
	_villager_panel.offset_bottom = 530
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.96)
	style.border_color = Color(0.5, 0.4, 0.2, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_villager_panel.add_theme_stylebox_override("panel", style)
	_villager_panel.visible = false
	add_child(_villager_panel)
	
	_vp_scroll = ScrollContainer.new()
	_vp_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_villager_panel.add_child(_vp_scroll)
	
	_vp_vbox = VBoxContainer.new()
	_vp_vbox.add_theme_constant_override("separation", 5)
	_vp_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vp_scroll.add_child(_vp_vbox)
	
	# Header
	_vp_name = _lbl(_vp_vbox, "🧑 Aldeano", 17, Color(1.0, 0.85, 0.5))
	_vp_job = _lbl(_vp_vbox, "Sin trabajo", 11, Color(0.7, 0.7, 0.7))
	_vp_trait = _lbl(_vp_vbox, "", 10, Color(0.5, 0.8, 1.0))
	_sep_h(_vp_vbox)
	
	# Estado
	_vp_state = _lbl(_vp_vbox, "💤 Esperando", 11, Color(0.9, 0.9, 0.6))
	_vp_sick = _lbl(_vp_vbox, "", 10, Color(1.0, 0.4, 0.3))
	_vp_pregnant = _lbl(_vp_vbox, "", 10, Color(1.0, 0.7, 0.9))
	_sep_h(_vp_vbox)
	
	# Barras — TODAS las del 2D
	_build_bar("health",    "❤️ Salud",      Color(0.9, 0.2, 0.2), Color(0.3, 0.1, 0.1))
	_build_bar("energy",    "⚡ Energía",    Color(0.2, 0.7, 0.9), Color(0.1, 0.15, 0.25))
	_build_bar("hunger",    "🍗 Hambre",     Color(0.8, 0.5, 0.2), Color(0.2, 0.15, 0.05))
	_build_bar("thirst",    "💧 Sed",        Color(0.1, 0.5, 0.8), Color(0.05, 0.15, 0.3))
	_build_bar("happiness", "😊 Felicidad",  Color(0.9, 0.8, 0.2), Color(0.25, 0.2, 0.05))
	_build_bar("warmth",    "🔥 Calor",      Color(0.9, 0.4, 0.1), Color(0.25, 0.1, 0.05))
	
	# Mood buffs
	_sep_h(_vp_vbox)
	_buffs_container = VBoxContainer.new()
	_buffs_container.add_theme_constant_override("separation", 2)
	_vp_vbox.add_child(_buffs_container)
	
	# Inventario
	_sep_h(_vp_vbox)
	_lbl(_vp_vbox, "📦 Inventario", 11, Color(0.7, 0.8, 0.5))
	_inv_container = VBoxContainer.new()
	_inv_container.add_theme_constant_override("separation", 2)
	_vp_vbox.add_child(_inv_container)
	
	_sep_h(_vp_vbox)
	var close_btn := Button.new()
	close_btn.text = "✖ Cerrar"
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(func(): _villager_panel.visible = false; _panel_visible = false; _selected_villager = null; _selected_building = {})
	_vp_vbox.add_child(close_btn)


func _build_bar(key: String, label_text: String, fill_color: Color, bg_color: Color) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_vp_vbox.add_child(hbox)
	var lbl_node := Label.new()
	lbl_node.text = label_text
	lbl_node.add_theme_font_size_override("font_size", 10)
	lbl_node.custom_minimum_size.x = 90
	hbox.add_child(lbl_node)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(130, 14)
	bar_bg.color = bg_color
	hbox.add_child(bar_bg)
	var bar_fill := ColorRect.new()
	bar_fill.size = Vector2(0, 10)
	bar_fill.position = Vector2(2, 2)
	bar_fill.color = fill_color
	bar_bg.add_child(bar_fill)
	var val_lbl := Label.new()
	val_lbl.text = "0"
	val_lbl.add_theme_font_size_override("font_size", 9)
	val_lbl.position = Vector2(4, -1)
	bar_bg.add_child(val_lbl)
	_bars[key] = {"fill": bar_fill, "val_lbl": val_lbl, "container": hbox}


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


func _show_building_info(building: Dictionary) -> void:
	"""Mostrar info de un edificio en el panel de aldeano (reutilizado)."""
	_selected_villager = null
	_selected_building = building
	_panel_visible = true
	_villager_panel.visible = true
	
	var data: Dictionary = building.get("data", {})
	var is_camp: bool = building.get("type", "") == "camp"
	
	_vp_name.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", "Edificio")]
	_vp_job.text = "Tipo: %s" % building.get("type", "?")
	_vp_trait.text = data.get("description", "") if data.has("description") else ""
	
	# Estado
	var status_parts: Array[String] = []
	if building.get("active", false):
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
	# ═══ RECURSOS GLOBALES (para campamento) ═══
	if is_camp:
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			status_parts.append("")
			status_parts.append("━━━ 📦 Materias Primas ━━━")
			var res: Dictionary = gm.resources
			status_parts.append("  🪵 Madera: %d" % res.get("wood", 0))
			status_parts.append("  🪨 Piedra: %d" % res.get("stone", 0))
		
		# Comida del FoodManager
		var fm = get_node_or_null("/root/Main/FoodManager")
		if fm and fm.has_method("get_food_summary"):
			status_parts.append("")
			status_parts.append("━━━ 🍽️ Alimentos ━━━")
			var food_summary: Dictionary = fm.get_food_summary()
			if food_summary.is_empty():
				status_parts.append("  (Sin alimentos)")
			else:
				var food_icons: Dictionary = {
					"berries": "🫐", "apple": "🍎", "cooked_meat": "🥩",
					"raw_meat": "🍖", "bread": "🍞", "vegetable": "🥕",
					"fish": "🐟", "water": "💧",
				}
				for food_type in food_summary:
					var count: int = food_summary[food_type]
					if count > 0:
						var ico: String = food_icons.get(food_type, "🍽️")
						var name: String = food_type.replace("_", " ").capitalize()
						status_parts.append("  %s %s: %d" % [ico, name, count])
			
			status_parts.append("")
			status_parts.append("🍴 Total comida: %d" % fm.get_total_food_count())
		elif fm:
			# Fallback si no tiene get_food_summary
			status_parts.append("")
			status_parts.append("━━━ 🍽️ Alimentos ━━━")
			status_parts.append("  🍴 Total: %d" % fm.get_total_food_count())
		
		# Pantry
		var pantry: Dictionary = building.get("pantry", {})
		if not pantry.is_empty():
			if pantry.get("water", 0) > 0:
				status_parts.append("  💧 Agua: %d" % pantry["water"])
			if pantry.get("firewood", 0) > 0:
				status_parts.append("  🔥 Leña: %d" % pantry["firewood"])
		
		# Info de la aldea
		status_parts.append("")
		status_parts.append("━━━ 🏘️ Aldea ━━━")
		var vm = get_node_or_null("/root/Main/VillagerManager")
		if vm:
			status_parts.append("  👥 Población: %d" % vm.get_population())
			# Moral promedio
			var m_total: float = 0.0
			var m_count: int = 0
			for v in vm.villagers:
				if is_instance_valid(v) and v.needs:
					m_total += v.needs.happiness
					m_count += 1
			var avg_morale: float = m_total / maxf(m_count, 1)
			status_parts.append("  � Aprobación: %d%%" % int(avg_morale))
		var bm_node = get_node_or_null("/root/Main/BuildingManager")
		if bm_node: status_parts.append("  🏠 Viviendas: %d" % bm_node.get_housing_cap())
	else:
		# Para otros edificios
		# Ocupantes
		var occs: Array = building.get("occupants", [])
		if not occs.is_empty():
			var provides: Dictionary = data.get("provides", {})
			var max_housing: int = provides.get("housing", 0)
			status_parts.append("👥 %d/%d ocupantes" % [occs.size(), max_housing])
		
		# Pantry
		var pantry: Dictionary = building.get("pantry", {})
		if not pantry.is_empty():
			if pantry.get("water", 0) > 0:
				status_parts.append("💧 Agua: %d" % pantry["water"])
			if pantry.get("firewood", 0) > 0:
				status_parts.append("🪵 Leña: %d" % pantry["firewood"])
		
		# Almacenamiento del edificio
		var stored: Dictionary = building.get("stored", {})
		if not stored.is_empty():
			for res in stored:
				if stored[res] > 0:
					var icons_d: Dictionary = {"wood": "🪵", "stone": "🪨"}
					status_parts.append("%s %s: %d" % [icons_d.get(res, "📦"), res, stored[res]])
	
	_vp_state.text = "\n".join(status_parts)
	_vp_sick.visible = false
	_vp_pregnant.visible = false
	
	# Ocultar barras
	for key in _bars:
		_bars[key]["container"].visible = false
	
	# Limpiar buffs e inventario
	for child in _buffs_container.get_children(): child.queue_free()
	for child in _inv_container.get_children(): child.queue_free()


func _refresh_villager_panel() -> void:
	var v = _selected_villager
	if not v or not is_instance_valid(v): return
	
	# Asegurar que las barras estén visibles (pudieron ocultarse al seleccionar edificio)
	for key in _bars:
		_bars[key]["container"].visible = true
	
	_vp_name.text = "🧑 %s" % v.villager_name
	
	# Job
	var job_names: Dictionary = {"idle": "Sin trabajo", "lumberjack": "Leñador", "storehouse": "Almacenero"}
	_vp_job.text = "%s  ·  %d años (%s)" % [
		job_names.get(v.job, "Aldeano"), int(v.needs.age), v.needs.age_category]
	
	# Trait
	var trait_names: Dictionary = {
		0: "👤 Normal", 1: "🌅 Madrugador", 2: "🌙 Noctámbulo",
		3: "🍖 Glotón", 4: "🗣️ Sociable", 5: "⚒️ Trabajador",
	}
	_vp_trait.text = trait_names.get(v.needs.villager_trait, "👤 Normal")
	
	# Estado
	var state_names: Dictionary = {
		0: "💤 Inactivo", 1: "🚶 Vagando", 2: "🏠 Yendo a casa",
		3: "😴 Durmiendo dentro", 4: "🍽️ Comiendo", 5: "💧 Bebiendo",
		6: "🗣️ Socializando", 7: "😵 Exhausto", 8: "🪑 Descansando",
		9: "🚶 Yendo a pila", 10: "⬇️ Recogiendo", 11: "⛺ Llevando al camp",
		12: "🔍 Buscando árbol", 13: "🚶 Yendo al árbol",
		14: "🪓 Talando", 15: "📦 Llevando madera",
		16: "💧 Buscando agua", 17: "💧 Llevando agua",
		18: "🍖 Buscando comida", 19: "📦 Depositando",
	}
	_vp_state.text = state_names.get(v.state, "❓ Estado %d" % v.state)
	
	# Enfermedad
	if v.needs.is_sick:
		var sick_names: Dictionary = {"cold": "Resfriado 🤧", "food_poisoning": "Intoxicación 🤢", "plague": "Peste 💀", "rabies": "Rabia 🦠"}
		_vp_sick.text = "🩺 %s" % sick_names.get(v.needs.sickness_type, "Enfermo")
		_vp_sick.visible = true
	else:
		_vp_sick.visible = false
	
	# Embarazo
	if v.needs.is_pregnant:
		_vp_pregnant.text = "🤰 Embarazada (%d días)" % int(v.needs.pregnancy_timer)
		_vp_pregnant.visible = true
	else:
		_vp_pregnant.visible = false
	
	# Barras
	_update_bar("health", v.needs.health, 100.0)
	_update_bar("energy", v.needs.energy, 100.0)
	_update_bar("hunger", v.needs.hunger, 100.0)
	_update_bar("thirst", v.needs.thirst, 100.0)
	_update_bar("happiness", v.needs.happiness, 100.0)
	_update_bar("warmth", v.needs.warmth, 100.0)
	
	# Mood buffs (Reutilizar labels en vez de queue_free!)
	var buffs: Array = v.needs.mood_buffs
	while _buffs_container.get_child_count() < buffs.size():
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 9)
		_buffs_container.add_child(lbl)
	for i in range(_buffs_container.get_child_count()):
		var lbl = _buffs_container.get_child(i) as Label
		if i < buffs.size():
			lbl.visible = true
			var buff: Dictionary = buffs[i]
			lbl.text = "%s %s%.0f" % [buff["name"], "+" if buff["amount"] > 0 else "", buff["amount"]]
			lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4) if buff["amount"] > 0 else Color(0.9, 0.4, 0.4))
		else:
			lbl.visible = false
	
	# Inventario (Reutilizar labels)
	var valid_inv_keys = []
	for key in v.inventory:
		if v.inventory[key] > 0: valid_inv_keys.append(key)
	
	var needed_labels: int = max(1, valid_inv_keys.size()) # 1 para el mensaje "manos vacías"
	while _inv_container.get_child_count() < needed_labels:
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 9)
		_inv_container.add_child(lbl)
		
	for i in range(_inv_container.get_child_count()):
		var lbl = _inv_container.get_child(i) as Label
		if i < valid_inv_keys.size():
			lbl.visible = true
			var key = valid_inv_keys[i]
			var res_icons: Dictionary = {"wood": "🪵", "stone": "🪨", "food": "🍖", "berries": "🫐", "gold": "💰"}
			lbl.text = "  %s %s ×%d" % [res_icons.get(key, "📦"), key.capitalize(), v.inventory[key]]
			lbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
		elif valid_inv_keys.is_empty() and i == 0:
			lbl.visible = true
			lbl.text = "  (manos vacías)"
			lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
		else:
			lbl.visible = false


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

func _res_lbl(icon: String, value: String, parent: Node) -> Label:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	parent.add_child(hbox)
	var icon_lbl := Label.new()
	icon_lbl.text = icon
	icon_lbl.add_theme_font_size_override("font_size", 16)
	hbox.add_child(icon_lbl)
	var val_lbl := Label.new()
	val_lbl.text = value
	val_lbl.add_theme_font_size_override("font_size", 14)
	val_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.72))
	hbox.add_child(val_lbl)
	return val_lbl

func _sep_v(parent: Node) -> void:
	var sep := VSeparator.new()
	sep.custom_minimum_size.x = 2
	parent.add_child(sep)

func _sep_h(parent: Node) -> void:
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	parent.add_child(sep)
