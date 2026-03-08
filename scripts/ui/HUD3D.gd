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


## ═══════════════════════════════════════════════════════════
##  BARRA SUPERIOR
## ═══════════════════════════════════════════════════════════
func _build_top_bar() -> void:
	var top_bar := PanelContainer.new()
	top_bar.anchor_right = 1.0
	top_bar.offset_bottom = 44
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.1, 0.94)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.border_width_bottom = 2
	style.border_color = Color(0.4, 0.55, 0.8, 0.5)
	top_bar.add_theme_stylebox_override("panel", style)
	add_child(top_bar)
	
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 22)
	top_bar.add_child(hbox)
	
	_lbl_season = _lbl(hbox, "☀️ Primavera", 15, Color(0.4, 0.9, 0.4))
	_lbl_time = _lbl(hbox, "Día 1  09:00", 13, Color(0.7, 0.7, 0.8))
	_sep_v(hbox)
	_lbl_wood = _res_lbl("🪵", "0", hbox)
	_lbl_stone = _res_lbl("🪨", "0", hbox)
	_lbl_food = _res_lbl("🍖", "0", hbox)
	_sep_v(hbox)
	_lbl_population = _res_lbl("👥", "3", hbox)
	_lbl_wolves = _res_lbl("🐺", "0", hbox)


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
	close_btn.pressed.connect(func(): _villager_panel.visible = false; _panel_visible = false; _selected_villager = null)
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
	if not _gm: return
	
	# Tiempo
	var icon: String = "☀️" if _gm.is_daytime() else "🌙"
	_lbl_time.text = "%s %s" % [icon, _gm.get_time_string()]
	_lbl_season.text = _gm.get_season_name()
	match _gm.season:
		0: _lbl_season.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		1: _lbl_season.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		2: _lbl_season.add_theme_color_override("font_color", Color(0.9, 0.6, 0.2))
		3: _lbl_season.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	# Población, lobos, comida
	var vm = get_node_or_null("/root/Main/VillagerManager")
	if vm: _lbl_population.text = str(vm.get_population())
	var wm = get_node_or_null("/root/Main/WolfManager")
	if wm: _lbl_wolves.text = str(wm.get_wolf_count())
	var fm = get_node_or_null("/root/Main/FoodManager")
	if fm: _lbl_food.text = str(fm.get_total_food_count())
	
	# Refresh panel aldeano cada 0.3s
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.3
		if _panel_visible and _selected_villager:
			if not is_instance_valid(_selected_villager):
				_villager_panel.visible = false
				_panel_visible = false
			else:
				_refresh_villager_panel()
	
	# Limpiar notifs
	for child in _notif_container.get_children():
		if child.has_meta("expire_time") and Time.get_ticks_msec() > child.get_meta("expire_time"):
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


func _show_building_info(building: Dictionary) -> void:
	"""Mostrar info de un edificio en el panel de aldeano (reutilizado)."""
	_selected_villager = null
	_panel_visible = true
	_villager_panel.visible = true
	
	var data: Dictionary = building.get("data", {})
	
	_vp_name.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", "Edificio")]
	_vp_job.text = "Tipo: %s" % building.get("type", "?")
	_vp_trait.text = data.get("description", "") if data.has("description") else ""
	
	# Estado
	var status_parts: Array[String] = []
	if building.get("active", false):
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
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
	
	# Almacenamiento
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
		3: "😴 Durmiendo", 4: "🍽️ Comiendo", 5: "💧 Bebiendo",
		6: "🗣️ Socializando", 7: "😵 Exhausto",
		8: "🚶 Yendo a pila", 9: "⬇️ Recogiendo", 10: "⛺ Llevando al camp",
		11: "🔍 Buscando árbol", 12: "🚶 Yendo al árbol",
		13: "🪓 Talando", 14: "📦 Llevando madera",
		15: "💧 Buscando agua", 16: "💧 Llevando agua",
		17: "🍖 Buscando comida",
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
	
	# Mood buffs
	for child in _buffs_container.get_children(): child.queue_free()
	for buff in v.needs.mood_buffs:
		var blbl := Label.new()
		var sign_str: String = "+" if buff["amount"] > 0 else ""
		blbl.text = "%s %s%.0f" % [buff["name"], sign_str, buff["amount"]]
		blbl.add_theme_font_size_override("font_size", 9)
		blbl.add_theme_color_override("font_color",
			Color(0.4, 0.9, 0.4) if buff["amount"] > 0 else Color(0.9, 0.4, 0.4))
		_buffs_container.add_child(blbl)
	
	# Inventario
	for child in _inv_container.get_children(): child.queue_free()
	var has_items: bool = false
	for key in v.inventory:
		if v.inventory[key] <= 0: continue
		has_items = true
		var row := Label.new()
		var res_icons: Dictionary = {"wood": "🪵", "stone": "🪨", "food": "🍖", "berries": "🫐", "gold": "💰"}
		row.text = "  %s %s ×%d" % [res_icons.get(key, "📦"), key.capitalize(), v.inventory[key]]
		row.add_theme_font_size_override("font_size", 9)
		row.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
		_inv_container.add_child(row)
	if not has_items:
		var empty := Label.new()
		empty.text = "  (manos vacías)"
		empty.add_theme_font_size_override("font_size", 9)
		empty.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
		_inv_container.add_child(empty)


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
	while _notif_container.get_child_count() > 6:
		_notif_container.get_child(0).queue_free()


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
