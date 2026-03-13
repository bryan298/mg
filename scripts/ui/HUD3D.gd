extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  HUD3D.gd — UI premium del juego 3D (basada en .tscn)
##  La estructura visual está definida en scenes/HUD.tscn
## ═══════════════════════════════════════════════════════════

var _gm: Node = null

# ── Barra superior ──────────────────────────────────────
@onready var _lbl_wood: Label = $TopBar/MainHBox/ResourceSection/ResHBox/WoodVBox/WoodValue
@onready var _lbl_stone: Label = $TopBar/MainHBox/ResourceSection/ResHBox/StoneVBox/StoneValue
@onready var _lbl_food: Label = $TopBar/MainHBox/ResourceSection/ResHBox/FoodVBox/FoodValue
@onready var _lbl_population: Label = $TopBar/MainHBox/PopSection/PopHBox/PopVBox/PopValue
@onready var _lbl_morale: Label = $TopBar/MainHBox/PopSection/PopHBox/MoraleVBox/MoraleValue
@onready var _lbl_time: Label = $TopBar/MainHBox/TimeSection/TimeVBox/TimeLabel
@onready var _lbl_season: Label = $TopBar/MainHBox/TimeSection/TimeVBox/SeasonLabel
@onready var _lbl_fps: Label = $FPSLabel
@onready var _speed_label: Label = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedLabel
@onready var _speed_hbox: HBoxContainer = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedHBox

# ── Panel aldeano ───────────────────────────────────────
@onready var _villager_panel: PanelContainer = $VillagerPanel
@onready var _vp_scroll: ScrollContainer = $VillagerPanel/VPScroll
@onready var _vp_vbox: VBoxContainer = $VillagerPanel/VPScroll/VPVBox
@onready var _vp_name: Label = $VillagerPanel/VPScroll/VPVBox/NameLabel
@onready var _vp_job: Label = $VillagerPanel/VPScroll/VPVBox/JobLabel
@onready var _vp_trait: Label = $VillagerPanel/VPScroll/VPVBox/TraitLabel
@onready var _vp_state: Label = $VillagerPanel/VPScroll/VPVBox/StateLabel
@onready var _vp_sick: Label = $VillagerPanel/VPScroll/VPVBox/SickLabel
@onready var _vp_pregnant: Label = $VillagerPanel/VPScroll/VPVBox/PregnantLabel
@onready var _bars_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/BarsContainer
@onready var _buffs_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/BuffsContainer
@onready var _inv_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/InvContainer
@onready var _close_btn: Button = $VillagerPanel/VPScroll/VPVBox/CloseButton

# ── Notificaciones y construcción ───────────────────────
@onready var _notif_container: VBoxContainer = $NotifContainer
@onready var _build_icons_hbox: HBoxContainer = $BuildPanel/BPVBox/BuildIconsHBox
@onready var _build_tooltip: PanelContainer = $BuildTooltip
@onready var _tooltip_title: Label = $BuildTooltip/TooltipVBox/BuildTitle
@onready var _tooltip_desc: Label = $BuildTooltip/TooltipVBox/BuildDesc
@onready var _tooltip_cost_hbox: HBoxContainer = $BuildTooltip/TooltipVBox/CostHBox
@onready var _tooltip_build_btn: Button = $BuildTooltip/TooltipVBox/BuildButton
var _hovered_building: String = ""
var _build_descriptions: Dictionary = {
	"house": "Vivienda para 4 aldeanos. Protege del frío y lluvia.",
	"lumberjack": "Taller de leñador. Asigna un trabajador para talar árboles.",
	"well": "Pozo de agua. Los aldeanos beben aquí para saciar su sed.",
	"storehouse": "Almacén central. Guarda madera y piedra extra.",
	"granary": "Granero. Almacena comida para los aldeanos.",
	"forager": "Choza de recolector. Recolecta bayas del bosque.",
	"farm": "Granja agrícola. Selecciona cultivos y asigna granjeros.",
	"road": "Camino de madera. Marca inicio y fin. Costo según distancia.",
}

# ── Estado interno ──────────────────────────────────────
var _bars: Dictionary = {}
var _speed_buttons: Array = []
var _selected_villager: Node = null
var _selected_building: Dictionary = {}
var _selected_site: Dictionary = {} # Sitio de construcción seleccionado
var _panel_visible: bool = false
var _panel_helper: HUDPanelHelper = null
var _refresh_timer: float = 0.0
var _relocating_work_zone: bool = false
var _relocate_building: Dictionary = {}
var _relocate_circle: MeshInstance3D = null
var _selection_circle: MeshInstance3D = null

# ── Pre-created StyleBox (evita GC allocations en hover) ──
var _card_style_normal: StyleBoxFlat = null
var _card_style_hover: StyleBoxFlat = null

# ── Menú Pausa (ESC) ────────────────────────────────
var _pause_menu: Control = null
var _pause_visible: bool = false
var _saved_time_scale: float = 1.0

# ── Event Log UI ────────────────────────────────────────
var _log_panel: PanelContainer = null
var _log_vbox: VBoxContainer = null
var _log_scroll: ScrollContainer = null
var _log_visible: bool = false
var _log_entry_count: int = 0


func _ready() -> void:
	_panel_helper = HUDPanelHelper.new(self )
	
	# Crear barras de stats dinámicamente (en el contenedor de la .tscn)
	_build_bar("health", "❤️ Salud", Color(0.9, 0.2, 0.2), Color(0.3, 0.1, 0.1))
	_build_bar("energy", "⚡ Energía", Color(0.2, 0.7, 0.9), Color(0.1, 0.15, 0.25))
	_build_bar("hunger", "🍗 Hambre", Color(0.8, 0.5, 0.2), Color(0.2, 0.15, 0.05))
	_build_bar("thirst", "💧 Sed", Color(0.1, 0.5, 0.8), Color(0.05, 0.15, 0.3))
	_build_bar("happiness", "😊 Felicidad", Color(0.9, 0.8, 0.2), Color(0.25, 0.2, 0.05))
	_build_bar("warmth", "🔥 Calor", Color(0.9, 0.4, 0.1), Color(0.25, 0.1, 0.05))
	
	# Botones de velocidad
	_build_speed_buttons()
	
	# Botones de construcción
	_build_construction_buttons()
	
	# Botón cerrar panel
	_close_btn.pressed.connect(func(): _villager_panel.visible = false; _panel_visible = false; _selected_villager = null; _selected_building = {}; _selected_site = {})
	
	await get_tree().process_frame
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_gm.connect("resources_changed", _on_resources_changed)
		_gm.connect("notification", _on_notification)
		_on_resources_changed(_gm.resources)
	
	# Event Log panel
	_build_log_panel()
	
	# Menú pausa (ESC)
	_build_pause_menu()
	
	# Pre-crear estilos de cards (evita allocaciones en hover)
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
	
	# Conectar EventLog para auto-refresh del panel
	var el = get_node_or_null("/root/EventLog")
	if el:
		el.event_logged.connect(_on_event_logged)


## ═══════════════════════════════════════════════════════════
##  CONSTRUCCIÓN DINÁMICA (lo que NO puede ir en .tscn)
## ═══════════════════════════════════════════════════════════

func _build_speed_buttons() -> void:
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
		_speed_hbox.add_child(btn)
		_speed_buttons.append(btn)
	
	_highlight_speed_button(1)


func _build_construction_buttons() -> void:
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	var types: Array = BD.get_buildable()
	for btype in types:
		var data: Dictionary = BD.get_building(btype)
		
		# ── Tarjeta de ícono estilo Manor Lords ──
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(60, 60)
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.10, 0.09, 0.07, 0.85)
		card_style.set_corner_radius_all(8)
		card_style.set_border_width_all(2)
		card_style.border_color = Color(0.45, 0.38, 0.18, 0.6)
		card_style.shadow_color = Color(0, 0, 0, 0.4)
		card_style.shadow_size = 4
		card_style.shadow_offset = Vector2(0, 2)
		card.add_theme_stylebox_override("panel", card_style)
		
		# Contenido: ícono grande centrado
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vbox)
		
		var icon_lbl := Label.new()
		icon_lbl.text = data.get("icon", "🏠")
		icon_lbl.add_theme_font_size_override("font_size", 24)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(icon_lbl)
		
		var name_lbl := Label.new()
		name_lbl.text = data.get("name", btype)
		name_lbl.add_theme_font_size_override("font_size", 8)
		name_lbl.add_theme_color_override("font_color", Color(0.75, 0.70, 0.50))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(name_lbl)
		
		# Hacer clickeable con un Button invisible encima
		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.anchors_preset = Control.PRESET_FULL_RECT
		click_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.pressed.connect(_on_build_pressed.bind(btype))
		click_btn.mouse_entered.connect(_on_build_hover.bind(btype, card))
		click_btn.mouse_exited.connect(_on_build_unhover.bind(card))
		card.add_child(click_btn)
		
		_build_icons_hbox.add_child(card)
	
	# Botón de construir del tooltip
	_tooltip_build_btn.pressed.connect(func(): if _hovered_building != "": _on_build_pressed(_hovered_building))


func _on_build_hover(btype: String, card: PanelContainer) -> void:
	_hovered_building = btype
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	var data: Dictionary = BD.get_building(btype)
	
	# Resaltar tarjeta (reutilizar StyleBox pre-creado)
	card.add_theme_stylebox_override("panel", _card_style_hover)
	
	# Actualizar tooltip
	_tooltip_title.text = data.get("name", btype)
	_tooltip_desc.text = _build_descriptions.get(btype, "")
	
	# Limpiar costos previos
	for child in _tooltip_cost_hbox.get_children():
		child.queue_free()
	
	# Agregar costos con íconos
	var cost: Dictionary = data.get("cost", {})
	if cost.is_empty() and btype == "road":
		# Costo dinámico para caminos
		var dyn_lbl := Label.new()
		dyn_lbl.text = "🪵 Costo según distancia (0.5/m)"
		dyn_lbl.add_theme_font_size_override("font_size", 11)
		dyn_lbl.add_theme_color_override("font_color", Color(0.75, 0.55, 0.25))
		_tooltip_cost_hbox.add_child(dyn_lbl)
	else:
		var res_icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
		var res_colors: Dictionary = {"wood": Color(0.75, 0.55, 0.25), "stone": Color(0.65, 0.65, 0.7)}
		for res_name in cost:
			var cost_item := HBoxContainer.new()
			cost_item.add_theme_constant_override("separation", 4)
			var icon := Label.new()
			icon.text = res_icons.get(res_name, res_name)
			icon.add_theme_font_size_override("font_size", 16)
			cost_item.add_child(icon)
			var val := Label.new()
			val.text = str(cost[res_name])
			val.add_theme_font_size_override("font_size", 14)
			val.add_theme_color_override("font_color", res_colors.get(res_name, Color(0.9, 0.9, 0.8)))
			cost_item.add_child(val)
			_tooltip_cost_hbox.add_child(cost_item)
	
	# Estilo del botón construir
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.15, 0.25, 0.10, 0.9)
	btn_style.set_corner_radius_all(6)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.4, 0.6, 0.2, 0.7)
	_tooltip_build_btn.add_theme_stylebox_override("normal", btn_style)
	var btn_hover := btn_style.duplicate()
	btn_hover.bg_color = Color(0.2, 0.35, 0.12, 1.0)
	btn_hover.border_color = Color(0.5, 0.8, 0.3, 1.0)
	_tooltip_build_btn.add_theme_stylebox_override("hover", btn_hover)
	_tooltip_build_btn.add_theme_color_override("font_color", Color(0.85, 0.95, 0.6))
	
	_build_tooltip.visible = true


func _on_build_unhover(card: PanelContainer) -> void:
	_hovered_building = ""
	# Restaurar estilo normal (reutilizar StyleBox pre-creado)
	card.add_theme_stylebox_override("panel", _card_style_normal)
	_build_tooltip.visible = false


func _build_bar(key: String, label_text: String, fill_color: Color, bg_color: Color) -> void:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_bars_container.add_child(hbox)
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
##  VELOCIDAD DEL JUEGO
## ═══════════════════════════════════════════════════════════

func _on_speed_pressed(spd: float) -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	if gm: gm.game_speed = spd
	
	# Escalar Engine.time_scale para que TODO el juego acelere
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001 # Pausa (near-zero, no 0 para evitar div/0)
	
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


## ═══════════════════════════════════════════════════════════
##  CONSTRUCCIÓN
## ═══════════════════════════════════════════════════════════

func _on_build_pressed(btype: String) -> void:
	"""Iniciar modo de colocación estilo Manor Lords."""
	# Ocultar tooltip
	_build_tooltip.visible = false
	
	# Casas usan PlotPlacement (parcelas con 3 clicks)
	if btype == "house":
		var plot_placer = get_node_or_null("/root/Main/PlotPlacement")
		if not plot_placer: return
		
		# Cancelar placement normal si estaba activo
		var placer = get_node_or_null("/root/Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		plot_placer.start_plot_placement()
		if not plot_placer.plot_confirmed.is_connected(_on_plot_done):
			plot_placer.plot_confirmed.connect(_on_plot_done)
		if not plot_placer.plot_cancelled.is_connected(_on_placement_cancelled):
			plot_placer.plot_cancelled.connect(_on_placement_cancelled)
		return
	
	# Caminos usan RoadPlacement (2 clicks: inicio → fin)
	if btype == "road":
		var road_placer = get_node_or_null("/root/Main/RoadPlacement")
		if not road_placer: return
		
		var placer = get_node_or_null("/root/Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		road_placer.start_road_placement()
		if not road_placer.road_confirmed.is_connected(_on_road_done):
			road_placer.road_confirmed.connect(_on_road_done)
		if not road_placer.road_cancelled.is_connected(_on_placement_cancelled):
			road_placer.road_cancelled.connect(_on_placement_cancelled)
		return
	
	# Otros edificios usan BuildPlacement normal
	var placer = get_node_or_null("/root/Main/BuildPlacement")
	if not placer: return
	
	placer.start_placement(btype)
	
	if not placer.placement_confirmed.is_connected(_on_placement_done):
		placer.placement_confirmed.connect(_on_placement_done)
	if not placer.placement_cancelled.is_connected(_on_placement_cancelled):
		placer.placement_cancelled.connect(_on_placement_cancelled)


func _on_placement_done(_btype: String, _pos: Vector3) -> void:
	pass # BuildPlacement ya llama a BuildingManager.place_blueprint


func _on_plot_done(_plot_data: Dictionary) -> void:
	pass # PlotPlacement ya llama a BuildingManager.place_house_plot


func _on_road_done(_points) -> void:
	pass # RoadPlacement ya maneja todo internamente


func _on_placement_cancelled() -> void:
	pass # Ghost ya se limpió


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
	
	# Tiempo (barato: solo strings, OK cada frame)
	var icon: String = "☀️" if _gm.is_daytime() else "🌙"
	_lbl_time.text = "%s %s" % [icon, _gm.get_time_string()]
	var season_icons: Dictionary = {0: "🌿", 1: "🌻", 2: "🍂", 3: "❄️"}
	_lbl_season.text = "%s %s" % [season_icons.get(_gm.season, "🌿"), _gm.get_season_name()]
	match _gm.season:
		0: _lbl_season.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		1: _lbl_season.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		2: _lbl_season.add_theme_color_override("font_color", Color(0.9, 0.6, 0.2))
		3: _lbl_season.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	# Refresh throttled cada 0.5s (población, moral, comida, panel)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.5
		
		# Población y Moral (movido aquí — antes era cada frame)
		var vm = get_node_or_null("/root/Main/VillagerManager")
		if vm:
			_lbl_population.text = str(vm.get_population())
			var total_h: float = 0.0
			var count: int = 0
			for v in vm.villagers:
				if is_instance_valid(v) and v.needs:
					total_h += v.needs.happiness
					count += 1
			var morale: float = total_h / maxf(count, 1)
			_lbl_morale.text = "%d" % int(morale)
			if morale >= 70:
				_lbl_morale.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
			elif morale >= 40:
				_lbl_morale.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
			else:
				_lbl_morale.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		var fm = get_node_or_null("/root/Main/FoodManager")
		if fm: _lbl_food.text = str(fm.get_total_food_count())
		
		if _panel_visible:
			if _selected_villager:
				if not is_instance_valid(_selected_villager):
					_villager_panel.visible = false
					_panel_visible = false
				else:
					_refresh_villager_panel()
			elif not _selected_site.is_empty():
				_panel_helper.refresh_construction_info(_selected_site)
			elif not _selected_building.is_empty():
				_panel_helper.refresh_building_info(_selected_building)
	
	_process_notifications()
	_process_relocate_mode()


## ═══════════════════════════════════════════════════════════
##  CLICK — Seleccionar aldeano
## ═══════════════════════════════════════════════════════════

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		# Modo de reubicación activo: interceptar click
		if _relocating_work_zone:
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
				# Cancelar reubicación
				_relocating_work_zone = false
				_relocate_building = {}
				if _relocate_circle and is_instance_valid(_relocate_circle):
					_relocate_circle.queue_free()
					_relocate_circle = null
				_hide_selection_circle()
				get_viewport().set_input_as_handled()
				return
		
		# No interferir con modo placement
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
			var mouse: Vector2 = get_viewport().get_mouse_position()
			var build_panel: PanelContainer = $BuildPanel
			if build_panel and build_panel.get_global_rect().has_point(mouse):
				return
			if _build_tooltip.visible and _build_tooltip.get_global_rect().has_point(mouse):
				return
			if _villager_panel.visible:
				if _villager_panel.get_global_rect().has_point(mouse):
					return
			if _log_panel and _log_panel.visible and _log_panel.get_global_rect().has_point(mouse):
				return
			_try_select()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			# Click derecho en sitio de construcción = cancelar
			_try_cancel_construction()
	
	# ── Hotkeys ──
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				_toggle_pause_menu()
			KEY_L:
				if not _pause_visible:
					_toggle_log_panel()
			KEY_F5:
				var sm = get_node_or_null("/root/SaveManager")
				if sm:
					if _gm: _gm.emit_signal("notification", "💾 Guardando partida...", "info")
					sm.save_game(0)
					if _gm: _gm.emit_signal("notification", "✅ Partida guardada (Slot 0)", "success")
			KEY_F9:
				var sm = get_node_or_null("/root/SaveManager")
				if sm: sm.reload_and_load_game(0)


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
		_selected_site = {}
		_villager_panel.visible = true
		_panel_visible = true
		_refresh_villager_panel()
		return
	
	# 2) Intentar seleccionar sitio de construcción
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if bm and bm.has_method("get_construction_at"):
		var from: Vector3 = camera.project_ray_origin(mouse_pos)
		var dir: Vector3 = camera.project_ray_normal(mouse_pos)
		if dir.y < -0.01:
			var t: float = - from.y / dir.y
			var hit: Vector3 = from + dir * t
			var site: Dictionary = bm.get_construction_at(hit, 5.0)
			if not site.is_empty():
				_selected_villager = null
				_selected_building = {}
				_selected_site = site
				_panel_visible = true
				_villager_panel.visible = true
				_panel_helper.show_construction_info(site)
				_hide_selection_circle()
				return
	
	# 3) Intentar seleccionar edificio
	if bm and bm.has_method("get_building_at"):
		var from2: Vector3 = camera.project_ray_origin(mouse_pos)
		var dir2: Vector3 = camera.project_ray_normal(mouse_pos)
		if dir2.y < -0.01:
			var t: float = - from2.y / dir2.y
			var hit: Vector3 = from2 + dir2 * t
			var building: Dictionary = bm.get_building_at(hit, 5.0)
			if not building.is_empty():
				_selected_site = {}
				_show_building_info(building)
				return
	
	# Nada seleccionado
	_villager_panel.visible = false
	_panel_visible = false
	_selected_villager = null
	_selected_building = {}
	_selected_site = {}
	_hide_selection_circle()


func _show_building_info(building: Dictionary) -> void:
	_panel_helper.show_building_info(building)
	_selected_building = building
	
	# Mostrar círculo de radio de trabajo si aplica
	var data: Dictionary = building.get("data", {})
	if data.has("work_radius") and building.get("active", false):
		var work_center: Vector3 = building.get("work_center", building.get("position", Vector3.ZERO))
		var radius: float = data.get("work_radius", 25.0)
		_show_selection_circle(work_center, radius)
		
		# Agregar botón de reubicación al panel
		_add_relocate_button(building)
	else:
		_hide_selection_circle()


func _refresh_villager_panel() -> void: _panel_helper.refresh_villager_panel()


func _try_cancel_construction() -> void:
	"""Click derecho en un sitio de construcción → cancelar y devolver recursos."""
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera: return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01: return
	var t: float = - from.y / dir.y
	var hit: Vector3 = from + dir * t
	
	var bm = get_node_or_null("/root/Main/BuildingManager")
	if not bm or not bm.has_method("get_construction_at"): return
	
	var site: Dictionary = bm.get_construction_at(hit, 5.0)
	if not site.is_empty():
		bm.cancel_construction(site)
		# Cerrar panel si mostraba este sitio
		if not _selected_site.is_empty():
			_selected_site = {}
			_villager_panel.visible = false
			_panel_visible = false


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
		"danger": notif_style.bg_color = Color(0.28, 0.06, 0.06, 0.92)
		"warning": notif_style.bg_color = Color(0.28, 0.22, 0.04, 0.92)
		_: notif_style.bg_color = Color(0.08, 0.08, 0.14, 0.92)
		
	notif_style.shadow_color = Color(0, 0, 0, 0.3)
	notif_style.shadow_size = 4
	notif_style.border_width_left = 4
	match type:
		"success": notif_style.border_color = Color(0.2, 0.8, 0.2)
		"danger": notif_style.border_color = Color(0.9, 0.2, 0.2)
		"warning": notif_style.border_color = Color(0.9, 0.6, 0.1)
		_: notif_style.border_color = Color(0.4, 0.5, 0.8)
		
	panel.add_theme_stylebox_override("panel", notif_style)
	
	var notif_lbl := Label.new()
	notif_lbl.text = message
	notif_lbl.add_theme_font_size_override("font_size", 12)
	notif_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.85))
	panel.add_child(notif_lbl)
	
	var expire_time: float = 6.0
	if type == "danger": expire_time = 12.0
	panel.set_meta("expire_time", Time.get_ticks_msec() + int(expire_time * 1000))
	_notif_container.add_child(panel)
	
	# Animación de entrada
	panel.modulate.a = 0.0
	panel.position.x = 20.0
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SPRING)
	tween.tween_property(panel, "modulate:a", 1.0, 0.3)
	tween.tween_property(panel, "position:x", 0.0, 0.4)
	
	# Controlar exceso
	while _notif_container.get_child_count() > 8:
		var old = _notif_container.get_child(0)
		_notif_container.remove_child(old)
		old.queue_free()

func _process_notifications() -> void:
	var msec = Time.get_ticks_msec()
	for child in _notif_container.get_children():
		if child.has_meta("expire_time") and msec > child.get_meta("expire_time"):
			if not child.has_meta("fading"):
				child.set_meta("fading", true)
				var tween = create_tween()
				tween.tween_property(child, "modulate:a", 0.0, 0.5)
				tween.tween_callback(child.queue_free)


## ═══════════════════════════════════════════════════════════
##  EVENT LOG PANEL
## ═══════════════════════════════════════════════════════════

func _build_log_panel() -> void:
	"""Construir panel lateral de historial de eventos."""
	_log_panel = PanelContainer.new()
	_log_panel.name = "LogPanel"
	_log_panel.visible = false
	_log_panel.anchor_right = 1.0
	_log_panel.anchor_bottom = 1.0
	_log_panel.offset_left = -360
	_log_panel.offset_top = 60
	_log_panel.offset_right = -10
	_log_panel.offset_bottom = -10
	
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.05, 0.08, 0.92)
	panel_style.set_corner_radius_all(8)
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color(0.3, 0.25, 0.15, 0.6)
	panel_style.content_margin_left = 8
	panel_style.content_margin_right = 8
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8
	_log_panel.add_theme_stylebox_override("panel", panel_style)
	
	var main_vbox := VBoxContainer.new()
	_log_panel.add_child(main_vbox)
	
	# Header
	var header_hbox := HBoxContainer.new()
	main_vbox.add_child(header_hbox)
	var title := Label.new()
	title.text = "📜 Registro de Eventos"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.85, 0.80, 0.55))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(title)
	
	var hint := Label.new()
	hint.text = "[L] cerrar  |  [F5] guardar  [F9] cargar"
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.5, 0.5, 0.45))
	header_hbox.add_child(hint)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	main_vbox.add_child(sep)
	
	# Scroll
	_log_scroll = ScrollContainer.new()
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(_log_scroll)
	
	_log_vbox = VBoxContainer.new()
	_log_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_scroll.add_child(_log_vbox)
	
	add_child(_log_panel)


func _toggle_log_panel() -> void:
	if not _log_panel: return
	_log_visible = not _log_visible
	_log_panel.visible = _log_visible
	if _log_visible:
		_refresh_log_panel()


func _refresh_log_panel() -> void:
	"""Rellenar el panel con los eventos recientes."""
	if not _log_vbox: return
	
	# Limpiar
	for child in _log_vbox.get_children():
		child.queue_free()
	
	var el = get_node_or_null("/root/EventLog")
	if not el: return
	
	var events: Array = el.get_recent(50)
	for e in events:
		var lbl := Label.new()
		lbl.text = el.format_entry(e)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", el.category_color(e.get("category", "info")))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log_vbox.add_child(lbl)
	
	_log_entry_count = events.size()
	
	# Auto-scroll al fondo
	await get_tree().process_frame
	if _log_scroll:
		_log_scroll.scroll_vertical = int(_log_scroll.get_v_scroll_bar().max_value)


func _on_event_logged(_entry: Dictionary) -> void:
	"""Callback cuando EventLog registra un nuevo evento."""
	if _log_visible:
		_refresh_log_panel()


## ═══════════════════════════════════════════════════════════
##  MENÚ PAUSA (ESC)
## ═══════════════════════════════════════════════════════════

func _build_pause_menu() -> void:
	"""Construir menú de pausa estilo medieval."""
	_pause_menu = Control.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.visible = false
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Fondo oscuro semitransparente
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(bg)
	
	# Panel central
	var center := PanelContainer.new()
	center.custom_minimum_size = Vector2(340, 0)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -170
	center.offset_right = 170
	center.offset_top = -220
	center.offset_bottom = 220
	
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.06, 0.08, 0.95)
	panel_style.set_corner_radius_all(12)
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color(0.55, 0.45, 0.2, 0.7)
	panel_style.shadow_color = Color(0, 0, 0, 0.5)
	panel_style.shadow_size = 12
	panel_style.content_margin_left = 20
	panel_style.content_margin_right = 20
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	center.add_theme_stylebox_override("panel", panel_style)
	_pause_menu.add_child(center)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	center.add_child(vbox)
	
	# Título
	var title := Label.new()
	title.text = "⚔️ PAUSA"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.9, 0.8, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var sep1 := HSeparator.new()
	sep1.add_theme_color_override("separator", Color(0.4, 0.35, 0.2, 0.5))
	vbox.add_child(sep1)
	
	# Botones
	_pause_btn(vbox, "▶  Continuar", Color(0.15, 0.25, 0.1), Color(0.4, 0.7, 0.3), func(): _toggle_pause_menu())
	
	var sep2 := HSeparator.new()
	sep2.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep2)
	
	# Guardado rápido
	_pause_btn(vbox, "💾  Guardado Rápido (F5)", Color(0.12, 0.15, 0.2), Color(0.3, 0.5, 0.8), func():
		var sm = get_node_or_null("/root/SaveManager")
		if sm:
			if _gm: _gm.emit_signal("notification", "💾 Guardando partida...", "info")
			sm.save_game(0)
			if _gm: _gm.emit_signal("notification", "✅ Partida guardada (Slot 0)", "success")
	)
	
	# Guardar en slots
	for i in range(1, 5):
		_pause_btn(vbox, "📁  Guardar en Slot %d" % i, Color(0.1, 0.12, 0.15), Color(0.35, 0.45, 0.6), func():
			var slot_idx: int = i
			var sm_s = get_node_or_null("/root/SaveManager")
			if sm_s:
				if _gm: _gm.emit_signal("notification", "💾 Guardando en Slot %d..." % slot_idx, "info")
				sm_s.save_game(slot_idx)
				if _gm: _gm.emit_signal("notification", "✅ Partida guardada (Slot %d)" % slot_idx, "success")
		)
	
	var sep3 := HSeparator.new()
	sep3.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep3)
	
	# Cargar partida
	_pause_btn(vbox, "📂  Cargar Partida (F9)", Color(0.15, 0.12, 0.08), Color(0.6, 0.5, 0.3), func():
		var sm = get_node_or_null("/root/SaveManager")
		if sm:
			sm.reload_and_load_game(0)
			_toggle_pause_menu()
	)
	
	var sep4 := HSeparator.new()
	sep4.add_theme_color_override("separator", Color(0.3, 0.25, 0.15, 0.3))
	vbox.add_child(sep4)
	
	# Salir al menú
	_pause_btn(vbox, "🚪  Salir al Menú Principal", Color(0.2, 0.08, 0.08), Color(0.8, 0.3, 0.3), func():
		_toggle_pause_menu()
		Engine.time_scale = 1.0 # Restaurar velocidad normal para el menú
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)
	
	add_child(_pause_menu)


func _pause_btn(parent: VBoxContainer, text: String, bg_col: Color, border_col: Color, callback: Callable) -> void:
	"""Crear botón estilizado para el menú de pausa."""
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 13)
	btn.custom_minimum_size.y = 36
	
	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.bg_color.a = 0.9
	style.set_corner_radius_all(6)
	style.set_border_width_all(1)
	style.border_color = border_col
	style.border_color.a = 0.5
	style.content_margin_left = 12
	style.content_margin_right = 12
	btn.add_theme_stylebox_override("normal", style)
	
	var hover := style.duplicate()
	hover.bg_color = bg_col * 1.4
	hover.bg_color.a = 1.0
	hover.border_color = border_col
	hover.border_color.a = 1.0
	btn.add_theme_stylebox_override("hover", hover)
	
	var pressed_s := style.duplicate()
	pressed_s.bg_color = border_col * 0.5
	btn.add_theme_stylebox_override("pressed", pressed_s)
	
	btn.add_theme_color_override("font_color", Color(0.9, 0.88, 0.75))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.8))
	btn.pressed.connect(callback)
	parent.add_child(btn)


func _toggle_pause_menu() -> void:
	"""Abrir/cerrar menú de pausa."""
	_pause_visible = not _pause_visible
	_pause_menu.visible = _pause_visible
	
	if _pause_visible:
		# Pausar — guardar game_speed actual
		_saved_time_scale = _gm.game_speed if _gm else 1.0
		Engine.time_scale = 0.0001
		if _gm: _gm.game_speed = 0.0
	else:
		# Despausar — restaurar game_speed y Engine.time_scale
		var restored_speed: float = maxf(_saved_time_scale, 1.0)
		Engine.time_scale = restored_speed
		if _gm: _gm.game_speed = restored_speed
		_highlight_speed_button(restored_speed)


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


## ═══════════════════════════════════════════════════════════
##  RADIO DE TRABAJO — Círculo visual y reubicación
## ═══════════════════════════════════════════════════════════

func _create_circle_mesh(radius: float, color: Color) -> MeshInstance3D:
	"""Crear un anillo 3D para mostrar el radio de trabajo."""
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.15
	mesh.outer_radius = radius + 0.15
	mesh.rings = 48
	mesh.ring_segments = 6
	mi.mesh = mesh
	mi.rotation.x = 0 # TorusMesh ya está horizontal
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	return mi


func _show_selection_circle(center: Vector3, radius: float) -> void:
	"""Mostrar círculo verde alrededor del work_center seleccionado."""
	_hide_selection_circle()
	
	_selection_circle = _create_circle_mesh(radius, Color(0.2, 0.9, 0.3, 0.25))
	_selection_circle.position = center + Vector3(0, 0.3, 0)
	_selection_circle.name = "WorkRadiusCircle"
	
	var main = get_node_or_null("/root/Main")
	if main:
		main.add_child(_selection_circle)


func _hide_selection_circle() -> void:
	if _selection_circle and is_instance_valid(_selection_circle):
		_selection_circle.queue_free()
		_selection_circle = null


func _add_relocate_button(building: Dictionary) -> void:
	"""Agregar botón de reubicación al panel de inventario."""
	# Crear botón en el inv_container del panel
	var btn := Button.new()
	btn.text = "🎯 Reubicar zona de trabajo"
	btn.name = "RelocateBtn"
	btn.add_theme_font_size_override("font_size", 11)
	
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.12, 0.18, 0.08, 0.9)
	btn_style.set_corner_radius_all(6)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.3, 0.7, 0.2, 0.7)
	btn_style.content_margin_left = 8
	btn_style.content_margin_right = 8
	btn_style.content_margin_top = 4
	btn_style.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", btn_style)
	
	var hover_style := btn_style.duplicate()
	hover_style.bg_color = Color(0.18, 0.28, 0.10, 1.0)
	hover_style.border_color = Color(0.4, 0.9, 0.3, 1.0)
	btn.add_theme_stylebox_override("hover", hover_style)
	btn.add_theme_color_override("font_color", Color(0.7, 0.95, 0.5))
	
	btn.pressed.connect(_start_relocate_mode.bind(building))
	_inv_container.add_child(btn)


func _start_relocate_mode(building: Dictionary) -> void:
	"""Entrar en modo de reubicación del radio de trabajo."""
	_relocating_work_zone = true
	_relocate_building = building
	
	# Cerrar panel
	_villager_panel.visible = false
	_panel_visible = false
	
	# Crear círculo que sigue al cursor
	var data: Dictionary = building.get("data", {})
	var radius: float = data.get("work_radius", 25.0)
	_hide_selection_circle()
	_relocate_circle = _create_circle_mesh(radius, Color(0.3, 1.0, 0.4, 0.35))
	_relocate_circle.name = "RelocateCircle"
	var main = get_node_or_null("/root/Main")
	if main:
		main.add_child(_relocate_circle)
	
	var gm_node = get_node_or_null("/root/GameManager3D")
	if gm_node:
		gm_node.emit_signal("notification", "🎯 Click para ubicar la nueva zona de trabajo", "info")


func _process_relocate_mode() -> void:
	"""Actualizar el círculo de reubicación para seguir el cursor."""
	if not _relocating_work_zone or not _relocate_circle: return
	
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera: return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = camera.project_ray_origin(mouse_pos)
	var dir: Vector3 = camera.project_ray_normal(mouse_pos)
	if dir.y >= -0.01: return
	var t: float = - from.y / dir.y
	var hit: Vector3 = from + dir * t
	
	_relocate_circle.position = hit + Vector3(0, 0.3, 0)


func _confirm_relocate(pos: Vector3) -> void:
	"""Confirmar reubicación del radio de trabajo."""
	if _relocate_building.is_empty(): return
	
	_relocate_building["work_center"] = pos
	_relocating_work_zone = false
	
	# Limpiar círculo
	if _relocate_circle and is_instance_valid(_relocate_circle):
		_relocate_circle.queue_free()
		_relocate_circle = null
	
	# Mostrar círculo fijo en la nueva posición
	var data: Dictionary = _relocate_building.get("data", {})
	var radius: float = data.get("work_radius", 25.0)
	_show_selection_circle(pos, radius)
	
	var gm_node = get_node_or_null("/root/GameManager3D")
	if gm_node:
		gm_node.emit_signal("notification", "✅ Zona de trabajo reubicada", "success")
	
	_relocate_building = {}
