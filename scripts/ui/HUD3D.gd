extends CanvasLayer
## ═══════════════════════════════════════════════════════════
##  HUD3D.gd — UI premium del juego 3D (basada en .tscn)
##  La estructura visual está definida en scenes/HUD.tscn
## ═══════════════════════════════════════════════════════════

# Preload de assets usados frecuentemente
const _SelectionMgrClass = preload("res://scripts/ui/SelectionManager.gd")
var _cinzel_font = preload("res://assets/fonts/Cinzel.ttf")

# ── Stat icon textures (for villager panel bars) ──
const STAT_ICON_DIR := "res://assets/ui/icons/stats/"
var _stat_icons: Dictionary = {}
var _gender_icons: Dictionary = {}

var _gm: Node = null
var _svc: Node = null  # Cache de Services autoload

# ── Barra superior ──────────────────────────────────────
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
@onready var _speed_label: Label = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedLabel
@onready var _speed_hbox: HBoxContainer = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedHBox

# ── Panel aldeano (accedidos por HUDPanelHelper) ──────────
@onready var _villager_panel: PanelContainer = $VillagerPanel
@warning_ignore("unused_private_class_variable")
@onready var _vp_scroll: ScrollContainer = $VillagerPanel/VPScroll
@warning_ignore("unused_private_class_variable")
@onready var _vp_vbox: VBoxContainer = $VillagerPanel/VPScroll/VPVBox
@warning_ignore("unused_private_class_variable")
@onready var _vp_name: Label = $VillagerPanel/VPScroll/VPVBox/NameLabel
@warning_ignore("unused_private_class_variable")
@onready var _vp_job: Label = $VillagerPanel/VPScroll/VPVBox/JobLabel
@warning_ignore("unused_private_class_variable")
@onready var _vp_trait: Label = $VillagerPanel/VPScroll/VPVBox/TraitLabel
@warning_ignore("unused_private_class_variable")
@onready var _vp_state: Label = $VillagerPanel/VPScroll/VPVBox/StateLabel
@warning_ignore("unused_private_class_variable")
@onready var _vp_sick: Label = $VillagerPanel/VPScroll/VPVBox/SickLabel
@warning_ignore("unused_private_class_variable")
@onready var _vp_pregnant: Label = $VillagerPanel/VPScroll/VPVBox/PregnantLabel
@onready var _bars_container: VBoxContainer = $VillagerPanel/VPScroll/VPVBox/BarsContainer
@warning_ignore("unused_private_class_variable")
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
var _active_category: String = ""  # Categoría activa del menú
var _category_tray: PanelContainer = null  # Bandeja de edificios
var _category_tray_hbox: HBoxContainer = null
var _category_buttons: Dictionary = {}  # cat_name -> Button
var _build_descriptions: Dictionary = {
	"hut": "Choza básica para 2 aldeanos. Construcción rápida y económica.",
	"house": "Vivienda para 4 aldeanos. Protege del frío y lluvia.",
	"stone_house": "Casa de piedra para 4 aldeanos. Mejor aislamiento térmico.",
	"miner_hut": "Cabaña de minero. Asigna un trabajador para extraer piedra.",
	"lumberjack": "Taller de leñador. Asigna un trabajador para talar árboles.",
	"well": "Pozo de agua. Los aldeanos beben aquí para saciar su sed.",
	"storehouse": "Almacén central. Guarda madera y piedra extra.",
	"granary": "Granero. Almacena comida para los aldeanos.",
	"forager": "Choza de recolector. Recolecta bayas del bosque.",
	"farm": "Granja agrícola. Selecciona cultivos y asigna granjeros.",
	"charcoal_kiln": "Horno de carbón. Convierte leña en carbón (🪵×3 → 🛢×1). Máx 2 trabajadores.",
	"sawmill": "Aserradero. Convierte leña en tablas (🪵×2 → 🪚×3). Máx 2 trabajadores.",
	"smelter": "Fundición. Funde hierro crudo con carbón (⚙️×2 + 🛢×1 → 🔩×1). Máx 2.",
	"barracks": "Cuartel militar. Permite reclutar hasta 6 milicianos.",
	"watchtower": "Torre de vigilancia. Detección 25u. Activa guardia nocturna.",
	"palisade": "Empalizada defensiva (80 HP). Los bandidos deben destruirla.",
	"palisade_gate": "Puerta de empalizada (60 HP). Se abre/cierra automáticamente con la alarma.",
	"road": "Camino de madera. Marca inicio y fin. Costo según distancia.",
}

# ── Panel de Combate ────────────────────────────────────
var _combat_panel: PanelContainer = null
var _combat_alarm_lbl: Label = null
var _combat_militia_lbl: Label = null
var _combat_bandits_lbl: Label = null
var _combat_wave_lbl: Label = null
var _combat_alarm_btn: Button = null
var _alarm_flash_timer: float = 0.0
# Cache de nodos de combate (no cambian)
var _alarm_system: Node = null
var _bandit_manager: Node = null

# ── Estado interno ──────────────────────────────────────
var _bars: Dictionary = {}
var _speed_buttons: Array = []
var _selected_villager: Node = null
var _selected_building = null
var _selected_site = null # Sitio de construcción seleccionado
var _panel_visible: bool = false
var _panel_helper: HUDPanelHelper = null
var _farm_panel: HUDFarmPanel = null
var _refresh_timer: float = 0.0
var _relocating_work_zone: bool = false
var _relocate_building = {}
var _relocate_circle: MeshInstance3D = null
var _selection_circle: MeshInstance3D = null

# ── Hilos de seguimiento (estilo Manor Lords) ──────────
var _tracking_threads: Array = []  # [{"mesh": MeshInstance3D, "villager": Node, "building_pos": Vector3}]

# ── Hover highlight para sitios de construcción ──────────
var _hovered_site = null           # Sitio de construcción bajo el cursor
var _hover_highlight: MeshInstance3D = null  # Anillo rojo que marca la selección
var _hover_timer: float = 0.0      # Throttle para no hacer raycast cada frame

# ── Pre-created StyleBox (evita GC allocations en hover) ──
var _card_style_normal: StyleBoxFlat = null
var _build_btn_style: StyleBoxFlat = null
var _build_btn_hover_style: StyleBoxFlat = null
var _card_style_hover: StyleBoxFlat = null

# ── Menú Pausa / Log (delegado a helper) ───────────────
var _pause_helper: HUDPauseMenu = null
var _notif_helper: HUDNotifications = null

# ── Selección múltiple RTS ──────────────────────────
var _selection_mgr: Control = null
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_panel_helper = HUDPanelHelper.new(self)
	_farm_panel = HUDFarmPanel.new(self)
	_pause_helper = HUDPauseMenu.new(self )
	_notif_helper = HUDNotifications.new(self, _notif_container)
	
	# Pre-load stat icons
	_load_stat_icons()
	
	# Crear barras de stats dinámicamente (en el contenedor de la .tscn)
	_build_bar("health", "Salud", Color(0.9, 0.2, 0.2), Color(0.3, 0.1, 0.1))
	_build_bar("energy", "Energía", Color(0.2, 0.7, 0.9), Color(0.1, 0.15, 0.25))
	_build_bar("hunger", "Hambre", Color(0.8, 0.5, 0.2), Color(0.2, 0.15, 0.05))
	_build_bar("thirst", "Sed", Color(0.1, 0.5, 0.8), Color(0.05, 0.15, 0.3))
	_build_bar("happiness", "Felicidad", Color(0.9, 0.8, 0.2), Color(0.25, 0.2, 0.05))
	_build_bar("warmth", "Calor", Color(0.9, 0.4, 0.1), Color(0.25, 0.1, 0.05))
	
	# Botones de velocidad
	_build_speed_buttons()
	
	# Botones de construcción
	_build_construction_buttons()
	
	# Panel de combate (esquina superior izquierda)
	_build_combat_panel()
	
	# Botón cerrar panel (styled)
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
	
	# Event Log panel + Menú pausa (delegado a helper)
	_pause_helper.build_log_panel()
	_pause_helper.build_pause_menu()
	
	# SelectionManager (box select RTS)
	_selection_mgr = _SelectionMgrClass.new()
	_selection_mgr.name = "SelectionManager"
	add_child(_selection_mgr)
	
	# Cachear servicios en panel helper
	_panel_helper.cache_services()
	
	# Cachear nodos de combate
	_alarm_system = get_node_or_null("/root/Main/AlarmSystem")
	_bandit_manager = get_node_or_null("/root/Main/BanditManager")
	
	# Flechas indicadoras de bandidos fuera de pantalla
	var _arrow_script = load("res://scripts/ui/BanditArrowIndicator.gd")
	if _arrow_script:
		var arrows := Control.new()
		arrows.set_script(_arrow_script)
		arrows.name = "BanditArrows"
		add_child(arrows)
	
	# Pre-crear estilos de cards — usar UITheme si disponible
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
	
	# Conectar EventLog para auto-refresh del panel
	var el = _svc.event_log if _svc else get_node_or_null("/root/EventLog")
	if el:
		el.event_logged.connect(_pause_helper.on_event_logged)


## ═══════════════════════════════════════════════════════════
##  CONSTRUCCIÓN DINÁMICA (lo que NO puede ir en .tscn)
## ═══════════════════════════════════════════════════════════

func _build_speed_buttons() -> void:
	var _font = _cinzel_font
	var speeds: Array = [
		{"label": "❚❚", "speed": 0.0, "tip": "Pausa"},
		{"label": "▶", "speed": 1.0, "tip": "Normal ×1"},
		{"label": "▶▶", "speed": 2.0, "tip": "Rápido ×2"},
		{"label": "▶▶▶", "speed": 3.0, "tip": "Muy rápido ×3"},
		{"label": "⏩", "speed": 5.0, "tip": "Ultra ×5"},
	]
	
	for sp in speeds:
		var btn := Button.new()
		btn.text = sp["label"]
		btn.tooltip_text = sp["tip"]
		btn.custom_minimum_size = Vector2(36, 28)
		btn.add_theme_font_size_override("font_size", 10)
		if _font:
			btn.add_theme_font_override("font", _font)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
		# Estilo normal — oscuro elegante
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.08, 0.07, 0.05, 0.85)
		btn_style.set_corner_radius_all(4)
		btn_style.set_border_width_all(1)
		btn_style.border_color = Color(0.38, 0.32, 0.16, 0.5)
		btn_style.content_margin_left = 5
		btn_style.content_margin_right = 5
		btn_style.content_margin_top = 2
		btn_style.content_margin_bottom = 2
		btn.add_theme_stylebox_override("normal", btn_style)
		btn.add_theme_color_override("font_color", Color(0.65, 0.58, 0.40))
		
		# Hover — borde dorado sutil
		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.14, 0.12, 0.06, 0.92)
		hover_style.border_color = Color(0.70, 0.58, 0.25, 0.75)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.50))
		
		# Pressed — gold activo brillante
		var pressed_style := btn_style.duplicate()
		pressed_style.bg_color = Color(0.20, 0.16, 0.06, 1.0)
		pressed_style.border_color = Color(0.90, 0.75, 0.30, 0.95)
		pressed_style.shadow_color = Color(0.6, 0.45, 0.1, 0.3)
		pressed_style.shadow_size = 4
		btn.add_theme_stylebox_override("pressed", pressed_style)
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.50))
		
		btn.pressed.connect(_on_speed_pressed.bind(sp["speed"]))
		_speed_hbox.add_child(btn)
		_speed_buttons.append(btn)
	
	_highlight_speed_button(1)
	
	# ── Botón 👁️ Lord Mode (estilo Manor Lords) ──
	var lord_btn := Button.new()
	lord_btn.text = "👁️"
	lord_btn.tooltip_text = "Modo Lord — Camina por tu aldea"
	lord_btn.custom_minimum_size = Vector2(36, 28)
	lord_btn.add_theme_font_size_override("font_size", 14)
	lord_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	var lord_style := StyleBoxFlat.new()
	lord_style.bg_color = Color(0.06, 0.10, 0.15, 0.85)
	lord_style.set_corner_radius_all(4)
	lord_style.set_border_width_all(1)
	lord_style.border_color = Color(0.25, 0.45, 0.60, 0.5)
	lord_style.content_margin_left = 5
	lord_style.content_margin_right = 5
	lord_style.content_margin_top = 2
	lord_style.content_margin_bottom = 2
	lord_btn.add_theme_stylebox_override("normal", lord_style)
	lord_btn.add_theme_color_override("font_color", Color(0.50, 0.75, 0.90))
	
	var lord_hover := lord_style.duplicate()
	lord_hover.bg_color = Color(0.10, 0.18, 0.25, 0.95)
	lord_hover.border_color = Color(0.40, 0.70, 0.90, 0.8)
	lord_btn.add_theme_stylebox_override("hover", lord_hover)
	lord_btn.add_theme_color_override("font_hover_color", Color(0.70, 0.92, 1.0))
	
	lord_btn.pressed.connect(_on_lord_mode_pressed)
	_speed_hbox.add_child(lord_btn)


func _build_construction_buttons() -> void:
	"""Menú de construcción estilo Manor Lords con categorías."""
	@warning_ignore("unused_variable")
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	
	# Definir categorías
	var categories: Array = [
		{"id": "housing", "icon": "🏠", "name": "Vivienda", "types": ["hut", "house", "stone_house"]},
		{"id": "resources", "icon": "⛏️", "name": "Recursos", "types": ["lumberjack", "miner_hut", "forager", "well"]},
		{"id": "storage", "icon": "📦", "name": "Almacén", "types": ["storehouse", "granary"]},
		{"id": "production", "icon": "🌾", "name": "Producción", "types": ["farm", "sawmill", "charcoal_kiln", "smelter"]},
		{"id": "defense", "icon": "⚔️", "name": "Defensa", "types": ["barracks", "watchtower", "palisade", "palisade_gate"]},
		{"id": "infra", "icon": "🛤️", "name": "Vías", "types": ["road"]},
	]
	
	# Crear botón de categoría para cada una
	for cat in categories:
		var btn := Button.new()
		btn.text = cat["icon"]
		btn.tooltip_text = cat["name"]
		btn.custom_minimum_size = Vector2(50, 50)
		btn.add_theme_font_size_override("font_size", 22)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
		# Estilo normal
		var btn_style := StyleBoxFlat.new()
		btn_style.bg_color = Color(0.10, 0.09, 0.07, 0.85)
		btn_style.set_corner_radius_all(10)
		btn_style.set_border_width_all(2)
		btn_style.border_color = Color(0.45, 0.38, 0.18, 0.6)
		btn_style.shadow_color = Color(0, 0, 0, 0.4)
		btn_style.shadow_size = 4
		btn_style.content_margin_left = 4
		btn_style.content_margin_right = 4
		btn_style.content_margin_top = 4
		btn_style.content_margin_bottom = 4
		btn.add_theme_stylebox_override("normal", btn_style)
		
		var btn_hover := btn_style.duplicate()
		btn_hover.bg_color = Color(0.18, 0.15, 0.08, 0.95)
		btn_hover.border_color = Color(0.85, 0.70, 0.25, 0.9)
		btn.add_theme_stylebox_override("hover", btn_hover)
		
		var btn_pressed_style := btn_style.duplicate()
		btn_pressed_style.bg_color = Color(0.22, 0.18, 0.06, 1.0)
		btn_pressed_style.border_color = Color(0.95, 0.80, 0.25, 1.0)
		btn_pressed_style.shadow_color = Color(0.6, 0.45, 0.1, 0.35)
		btn_pressed_style.shadow_size = 8
		btn.add_theme_stylebox_override("pressed", btn_pressed_style)
		
		btn.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.5))
		
		# Nombre pequeño debajo
		var cat_vbox := VBoxContainer.new()
		cat_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		cat_vbox.add_theme_constant_override("separation", 0)
		
		var spacer := Control.new()
		spacer.custom_minimum_size.y = 2
		
		var cat_label := Label.new()
		cat_label.text = cat["name"]
		cat_label.add_theme_font_size_override("font_size", 7)
		cat_label.add_theme_color_override("font_color", Color(0.6, 0.55, 0.38))
		cat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		
		_build_icons_hbox.add_child(cat_vbox)
		cat_vbox.add_child(btn)
		cat_vbox.add_child(spacer)
		cat_vbox.add_child(cat_label)
		
		btn.pressed.connect(_on_category_pressed.bind(cat["id"], cat["types"]))
		_category_buttons[cat["id"]] = btn
	
	# Crear la bandeja (tray) flotante para los edificios
	_category_tray = PanelContainer.new()
	_category_tray.name = "CategoryTray"
	_category_tray.visible = false
	_category_tray.anchors_preset = Control.PRESET_CENTER_BOTTOM
	_category_tray.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_category_tray.offset_top = -180
	_category_tray.offset_bottom = -90
	_category_tray.offset_left = -250
	_category_tray.offset_right = 250
	
	var tray_style := StyleBoxFlat.new()
	tray_style.bg_color = Color(0.06, 0.05, 0.04, 0.92)
	tray_style.set_corner_radius_all(12)
	tray_style.set_border_width_all(2)
	tray_style.border_color = Color(0.55, 0.45, 0.20, 0.7)
	tray_style.shadow_color = Color(0, 0, 0, 0.5)
	tray_style.shadow_size = 10
	tray_style.shadow_offset = Vector2(0, -4)
	tray_style.content_margin_left = 12
	tray_style.content_margin_right = 12
	tray_style.content_margin_top = 10
	tray_style.content_margin_bottom = 10
	_category_tray.add_theme_stylebox_override("panel", tray_style)
	
	_category_tray_hbox = HBoxContainer.new()
	_category_tray_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_category_tray_hbox.add_theme_constant_override("separation", 10)
	_category_tray.add_child(_category_tray_hbox)
	
	add_child(_category_tray)
	_category_tray.z_index = 5  # Encima de todo
	
	# Botón de construir del tooltip
	_tooltip_build_btn.pressed.connect(func(): if _hovered_building != "": _on_build_pressed(_hovered_building))


func _on_category_pressed(cat_id: String, types: Array) -> void:
	"""Abrir/cerrar bandeja de edificios de una categoría."""
	if _active_category == cat_id:
		# Toggle: cerrar si ya está abierta
		_category_tray.visible = false
		_active_category = ""
		_build_tooltip.visible = false
		return
	
	_active_category = cat_id
	_build_tooltip.visible = false
	
	# Limpiar tray anterior
	for child in _category_tray_hbox.get_children():
		child.queue_free()
	
	# Poblar con los edificios de esta categoría
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	for btype in types:
		var data: Dictionary = BD.get_building(btype)
		if data.is_empty(): continue
		
		# Tarjeta de edificio
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(72, 72)
		card.add_theme_stylebox_override("panel", _card_style_normal.duplicate())
		
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		card.add_child(vbox)
		
		var icon_lbl := Label.new()
		icon_lbl.text = data.get("icon", "🏠")
		icon_lbl.add_theme_font_size_override("font_size", 28)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(icon_lbl)
		
		var name_lbl := Label.new()
		name_lbl.text = data.get("name", btype)
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_color_override("font_color", Color(0.80, 0.75, 0.55))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(name_lbl)
		
		# Costo pequeño debajo
		var cost: Dictionary = data.get("cost", {})
		if not cost.is_empty():
			var cost_lbl := Label.new()
			var cost_parts: Array = []
			var icons_map: Dictionary = {"wood": "🪵", "stone": "🪨"}
			for r in cost:
				cost_parts.append("%s%d" % [icons_map.get(r, r), cost[r]])
			cost_lbl.text = " ".join(cost_parts)
			cost_lbl.add_theme_font_size_override("font_size", 8)
			cost_lbl.add_theme_color_override("font_color", Color(0.6, 0.5, 0.3))
			cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vbox.add_child(cost_lbl)
		
		# Botón invisible para click y hover
		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.anchors_preset = Control.PRESET_FULL_RECT
		click_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.pressed.connect(_on_build_pressed.bind(btype))
		click_btn.mouse_entered.connect(_on_build_hover.bind(btype, card))
		click_btn.mouse_exited.connect(_on_build_unhover.bind(card))
		card.add_child(click_btn)
		
		_category_tray_hbox.add_child(card)
	
	# Ajustar tamaño del tray según cantidad de items
	var tray_width: float = types.size() * 82.0 + 24.0
	_category_tray.offset_left = -tray_width * 0.5
	_category_tray.offset_right = tray_width * 0.5
	
	_category_tray.visible = true


func _build_combat_panel() -> void:
	"""Panel de combate — esquina superior izquierda."""
	_combat_panel = PanelContainer.new()
	_combat_panel.name = "CombatPanel"
	# Posición: esquina superior izquierda
	_combat_panel.anchors_preset = Control.PRESET_TOP_LEFT
	_combat_panel.offset_left = 10
	_combat_panel.offset_top = 64
	_combat_panel.offset_right = 220
	_combat_panel.offset_bottom = 260
	
	# Estilo: glassmorphism oscuro
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.04, 0.02, 0.88)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.65, 0.45, 0.15, 0.7)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_combat_panel.add_theme_stylebox_override("panel", style)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_combat_panel.add_child(vbox)
	
	# Título
	var title := Label.new()
	title.text = "⚔️ DEFENSA"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.5, 0.4, 0.2, 0.5))
	vbox.add_child(sep)
	
	# Alarma
	_combat_alarm_lbl = Label.new()
	_combat_alarm_lbl.text = "🔕 Sin alarma"
	_combat_alarm_lbl.add_theme_font_size_override("font_size", 12)
	_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	vbox.add_child(_combat_alarm_lbl)
	
	# Milicia
	_combat_militia_lbl = Label.new()
	_combat_militia_lbl.text = "🛡️ Milicia: 0/0"
	_combat_militia_lbl.add_theme_font_size_override("font_size", 11)
	_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	vbox.add_child(_combat_militia_lbl)
	
	# Bandidos
	_combat_bandits_lbl = Label.new()
	_combat_bandits_lbl.text = "🏴 Bandidos: 0"
	_combat_bandits_lbl.add_theme_font_size_override("font_size", 11)
	_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.8, 0.5, 0.4))
	vbox.add_child(_combat_bandits_lbl)
	
	# Oleada
	_combat_wave_lbl = Label.new()
	_combat_wave_lbl.text = "📊 Oleada: 0"
	_combat_wave_lbl.add_theme_font_size_override("font_size", 11)
	_combat_wave_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(_combat_wave_lbl)
	
	var sep2 := HSeparator.new()
	sep2.add_theme_color_override("separator", Color(0.5, 0.4, 0.2, 0.3))
	vbox.add_child(sep2)
	
	# Botón alarma manual
	_combat_alarm_btn = Button.new()
	_combat_alarm_btn.text = "🔔 Alarma Manual [B]"
	_combat_alarm_btn.add_theme_font_size_override("font_size", 10)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.15, 0.12, 0.05, 0.9)
	btn_style.set_corner_radius_all(6)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.6, 0.5, 0.2, 0.5)
	btn_style.content_margin_left = 6
	btn_style.content_margin_right = 6
	btn_style.content_margin_top = 4
	btn_style.content_margin_bottom = 4
	_combat_alarm_btn.add_theme_stylebox_override("normal", btn_style)
	_combat_alarm_btn.pressed.connect(_on_alarm_btn_pressed)
	vbox.add_child(_combat_alarm_btn)
	
	add_child(_combat_panel)
	_combat_panel.visible = false  # Empieza oculto


func _refresh_combat_panel(_delta: float) -> void:
	"""Actualizar panel de combate cada 0.5s."""
	# Usar nodos cacheados para panel de combate
	var alarm = _alarm_system
	var bm = _panel_helper._bm
	var bdm = _bandit_manager
	
	# Mostrar panel solo si hay cuartel o bandidos activos
	var has_barracks: bool = false
	if bm and bm.has_method("get_built_types"):
		has_barracks = "barracks" in bm.get_built_types()
	var has_bandits: bool = bdm != null and bdm.get_bandit_count() > 0
	
	_combat_panel.visible = has_barracks or has_bandits
	if not _combat_panel.visible: return
	
	# Alarma
	var is_alarm: bool = alarm != null and alarm.is_alarm_active
	if is_alarm:
		_alarm_flash_timer += _delta
		var alpha: float = 0.7 + sin(_alarm_flash_timer * 6.0) * 0.3
		_combat_alarm_lbl.text = "🔔 ¡¡ALARMA ACTIVA!!"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.2, alpha))
		_combat_alarm_btn.text = "🔕 Desactivar Alarma [B]"
	else:
		_alarm_flash_timer = 0.0
		_combat_alarm_lbl.text = "🔕 Sin alarma"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		_combat_alarm_btn.text = "🔔 Alarma Manual [B]"
	
	# Milicia
	var militia_count: int = 0
	var militia_slots: int = 0
	if alarm:
		militia_count = alarm.get_militia_count()
		militia_slots = alarm.get_militia_slots()
	_combat_militia_lbl.text = "🛡️ Milicia: %d/%d" % [militia_count, militia_slots]
	if militia_count > 0:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
	else:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.7, 0.5))
	
	# Bandidos
	var bandit_count: int = bdm.get_bandit_count() if bdm else 0
	_combat_bandits_lbl.text = "🏴 Bandidos: %d" % bandit_count
	if bandit_count > 0:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	else:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	
	# Oleada
	var wave: int = bdm.wave_count if bdm else 0
	_combat_wave_lbl.text = "📊 Oleada: %d" % wave


func _on_alarm_btn_pressed() -> void:
	var alarm = get_node_or_null("/root/Main/AlarmSystem")
	if alarm and alarm.has_method("toggle_alarm"):
		alarm.toggle_alarm()


func _on_lord_mode_pressed() -> void:
	var lord = get_node_or_null("/root/Main/LordMode")
	if lord and lord.has_method("toggle"):
		lord.toggle()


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
	
	# B-02 FIX: Reutilizar estilos pre-creados para botón construir
	if not _build_btn_style:
		_build_btn_style = StyleBoxFlat.new()
		_build_btn_style.bg_color = Color(0.15, 0.25, 0.10, 0.9)
		_build_btn_style.set_corner_radius_all(6)
		_build_btn_style.set_border_width_all(1)
		_build_btn_style.border_color = Color(0.4, 0.6, 0.2, 0.7)
		_build_btn_hover_style = _build_btn_style.duplicate()
		_build_btn_hover_style.bg_color = Color(0.2, 0.35, 0.12, 1.0)
		_build_btn_hover_style.border_color = Color(0.5, 0.8, 0.3, 1.0)
	_tooltip_build_btn.add_theme_stylebox_override("normal", _build_btn_style)
	_tooltip_build_btn.add_theme_stylebox_override("hover", _build_btn_hover_style)
	_tooltip_build_btn.add_theme_color_override("font_color", Color(0.85, 0.95, 0.6))
	
	_build_tooltip.visible = true


func _on_build_unhover(card: PanelContainer) -> void:
	_hovered_building = ""
	# Restaurar estilo normal (reutilizar StyleBox pre-creado)
	card.add_theme_stylebox_override("panel", _card_style_normal)
	_build_tooltip.visible = false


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
	# Gender icons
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
	
	# ── Icon texture (replaces emoji) ──
	var icon_tex: Texture2D = _stat_icons.get(key, null)
	if icon_tex:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.custom_minimum_size = Vector2(18, 18)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon_rect)
	else:
		# Fallback emoji map
		var emoji_map: Dictionary = {"health": "❤️", "energy": "⚡", "hunger": "🍗", "thirst": "💧", "happiness": "😊", "warmth": "🔥"}
		var fallback_lbl := Label.new()
		fallback_lbl.text = emoji_map.get(key, "●")
		fallback_lbl.add_theme_font_size_override("font_size", 12)
		fallback_lbl.custom_minimum_size = Vector2(18, 18)
		hbox.add_child(fallback_lbl)
	
	# ── Stat name label ──
	var lbl_node := Label.new()
	lbl_node.text = label_text
	lbl_node.add_theme_font_size_override("font_size", 10)
	lbl_node.add_theme_color_override("font_color", Color(0.78, 0.74, 0.60))
	lbl_node.custom_minimum_size.x = 62
	hbox.add_child(lbl_node)
	
	# ── Bar background (styled PanelContainer) ──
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
	
	# ── Inner container for bar fill ──
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(120, 16)
	bar_panel.add_child(inner)
	
	# ── Bar fill (ColorRect with manual rounded clip via StyleBoxFlat) ──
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
	
	# ── Value label (overlaid on bar) ──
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
	
	# Dynamic color: goes from base color when healthy to red when critical
	var base_color: Color = data.get("base_color", Color.WHITE)
	var fill_style: StyleBoxFlat = data.get("fill_style", null)
	if fill_style:
		if pct <= 0.2:
			# Critical — pulsing red
			fill_style.bg_color = Color(0.85, 0.2, 0.15)
		elif pct <= 0.4:
			# Low — orange-ish warning
			fill_style.bg_color = base_color.lerp(Color(0.9, 0.4, 0.15), 0.5)
		else:
			fill_style.bg_color = base_color


## ═══════════════════════════════════════════════════════════
##  VELOCIDAD DEL JUEGO
## ═══════════════════════════════════════════════════════════

func _on_speed_pressed(spd: float) -> void:
	# Usar _gm cacheado en vez de re-buscar Services
	var gm = _gm
	if gm: gm.game_speed = spd
	
	# Escalar Engine.time_scale para que TODO el juego acelere
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001 # Pausa (near-zero, no 0 para evitar div/0)
	
	if spd <= 0.0:
		_speed_label.text = "Pausa"
		_speed_label.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	else:
		_speed_label.text = "×%d" % int(spd)
		_speed_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.4))
	
	_highlight_speed_button(spd)


# B-01 FIX: Pre-crear estilos para evitar GC pressure (reutilizables)
var _speed_active_style: StyleBoxFlat = null
var _speed_normal_style: StyleBoxFlat = null

func _get_speed_active_style() -> StyleBoxFlat:
	if _speed_active_style == null:
		_speed_active_style = StyleBoxFlat.new()
		_speed_active_style.bg_color = Color(0.22, 0.18, 0.06, 1.0)
		_speed_active_style.set_corner_radius_all(4)
		_speed_active_style.set_border_width_all(2)
		_speed_active_style.border_color = Color(0.90, 0.75, 0.30, 0.95)
		_speed_active_style.shadow_color = Color(0.6, 0.45, 0.1, 0.25)
		_speed_active_style.shadow_size = 4
		_speed_active_style.content_margin_left = 5
		_speed_active_style.content_margin_right = 5
		_speed_active_style.content_margin_top = 2
		_speed_active_style.content_margin_bottom = 2
	return _speed_active_style

func _get_speed_normal_style() -> StyleBoxFlat:
	if _speed_normal_style == null:
		_speed_normal_style = StyleBoxFlat.new()
		_speed_normal_style.bg_color = Color(0.08, 0.07, 0.05, 0.85)
		_speed_normal_style.set_corner_radius_all(4)
		_speed_normal_style.set_border_width_all(1)
		_speed_normal_style.border_color = Color(0.38, 0.32, 0.16, 0.5)
		_speed_normal_style.content_margin_left = 5
		_speed_normal_style.content_margin_right = 5
		_speed_normal_style.content_margin_top = 2
		_speed_normal_style.content_margin_bottom = 2
	return _speed_normal_style

func _highlight_speed_button(active_speed: float) -> void:
	var speed_values: Array = [0.0, 1.0, 2.0, 3.0, 5.0]
	var active_st: StyleBoxFlat = _get_speed_active_style()
	var normal_st: StyleBoxFlat = _get_speed_normal_style()
	for i in range(mini(_speed_buttons.size(), speed_values.size())):
		var btn: Button = _speed_buttons[i]
		if speed_values[i] == active_speed:
			btn.add_theme_stylebox_override("normal", active_st)
			btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
		else:
			btn.add_theme_stylebox_override("normal", normal_st)
			btn.add_theme_color_override("font_color", Color(0.65, 0.58, 0.40))


## ═══════════════════════════════════════════════════════════
##  CONSTRUCCIÓN
## ═══════════════════════════════════════════════════════════

func _on_build_pressed(btype: String) -> void:
	"""Iniciar modo de colocación estilo Manor Lords."""
	# Ocultar tooltip y bandeja de categoría
	_build_tooltip.visible = false
	if _category_tray:
		_category_tray.visible = false
	_active_category = ""
	
	# Casas usan PlotPlacement (parcelas con 3 clicks)
	if btype == "house":
		var plot_placer = get_node_or_null("/root/Main/PlotPlacement")
		if not plot_placer: return
		
		# Cancelar placement normal si estaba activo
		@warning_ignore("confusable_local_declaration")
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
		
		@warning_ignore("confusable_local_declaration")
		var placer = get_node_or_null("/root/Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		road_placer.start_road_placement()
		if not road_placer.road_confirmed.is_connected(_on_road_done):
			road_placer.road_confirmed.connect(_on_road_done)
		if not road_placer.road_cancelled.is_connected(_on_placement_cancelled):
			road_placer.road_cancelled.connect(_on_placement_cancelled)
		return
	
	# Empalizadas usan PalisadePlacement (dibujo libre)
	if btype == "palisade":
		var palisade_placer = get_node_or_null("/root/Main/PalisadePlacement")
		if not palisade_placer: return
		
		@warning_ignore("confusable_local_declaration")
		var placer = get_node_or_null("/root/Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		palisade_placer.start_palisade_placement()
		if not palisade_placer.palisade_confirmed.is_connected(_on_palisade_done):
			palisade_placer.palisade_confirmed.connect(_on_palisade_done)
		if not palisade_placer.palisade_cancelled.is_connected(_on_placement_cancelled):
			palisade_placer.palisade_cancelled.connect(_on_placement_cancelled)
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


func _on_palisade_done(_count: int) -> void:
	pass # PalisadePlacement ya maneja todo internamente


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
	
	# Tiempo — sin emojis (los iconos ahora son TextureRect)
	_lbl_time.text = _gm.get_time_string()
	_lbl_season.text = _gm.get_season_name()
	match _gm.season:
		0: _lbl_season.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
		1: _lbl_season.add_theme_color_override("font_color", Color(0.95, 0.85, 0.3))
		2: _lbl_season.add_theme_color_override("font_color", Color(0.9, 0.6, 0.2))
		3: _lbl_season.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	# Refresh throttled cada 0.5s (población, moral, comida, panel)
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.5
		
		# Población, Moral, Casas, Defensa
		var vm = _panel_helper._vm
		if vm:
			var pop: int = vm.get_population()
			# Contar aldeanos sin hogar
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
		
		# Casas
		var bm = _panel_helper._bm
		if bm and bm.has_method("get_built_types"):
			var housing_count: int = 0
			var all_buildings = bm.get_buildings() if bm.has_method("get_buildings") else []
			for b in all_buildings:
				if is_instance_valid(b) and b.type in ["hut", "house", "stone_house"]:
					housing_count += 1
			_lbl_houses.text = str(housing_count)
		
		# Defensa / Milicia
		var alarm = _alarm_system
		if alarm:
			var militia_count: int = alarm.get_militia_count() if alarm.has_method("get_militia_count") else 0
			_lbl_defense.text = str(militia_count)
			if militia_count > 0:
				_lbl_defense.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
			else:
				_lbl_defense.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58))
		
		# Comida: usar total de gm.resources que ya suma camp + granary
		if _gm: _lbl_food.text = str(_gm.resources.get("food", 0))
		
		# ── Recursos (campamento + almacenes) ──
		# recalc_resources() ya suma camp + storehouse + granary, solo usar el total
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
		
		# Actualizar panel de combate
		_refresh_combat_panel(delta)
	
	_process_notifications()
	_process_relocate_mode()
	_update_tracking_threads()
	_process_construction_hover(delta)


## ═══════════════════════════════════════════════════════════
##  CLICK — Seleccionar aldeano
## ═══════════════════════════════════════════════════════════

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		# Modo de reubicación activo: interceptar click (solo pressed)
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
				# Cancelar reubicación
				_relocating_work_zone = false
				_relocate_building = {}
				if _relocate_circle and is_instance_valid(_relocate_circle):
					_relocate_circle.queue_free()
					_relocate_circle = null
				_hide_selection_circle()
				get_viewport().set_input_as_handled()
				return
		
		# No interferir con modo placement (solo bloquear press, no release)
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
				# Cerrar bandeja si se clickea fuera
				if _category_tray and _category_tray.visible:
					_category_tray.visible = false
					_active_category = ""
					_build_tooltip.visible = false
				if _villager_panel.visible:
					if _villager_panel.get_global_rect().has_point(mouse):
						return
				if _farm_panel and _farm_panel.is_visible() and _farm_panel._panel.get_global_rect().has_point(mouse):
					return
				if _pause_helper.log_panel and _pause_helper.log_panel.visible and _pause_helper.log_panel.get_global_rect().has_point(mouse):
					return
				# Iniciar posible box select
				_left_pressed = true
				_left_press_pos = mouse
				if _selection_mgr:
					_selection_mgr.handle_left_pressed(mouse)
			else:
				# Soltó click izquierdo
				if _left_pressed:
					_left_pressed = false
					var mouse: Vector2 = get_viewport().get_mouse_position()
					var was_box: bool = false
					if _selection_mgr:
						was_box = _selection_mgr.handle_left_released(mouse)
					if not was_box:
						_try_select()
		
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			# Primero verificar si hay aldeanos seleccionados (RTS)
			var mouse: Vector2 = get_viewport().get_mouse_position()
			if _selection_mgr and _selection_mgr.handle_right_click(mouse):
				return  # SelectionManager manejó la orden
			# Si no, comportamiento original
			_try_cancel_construction()
	
	# ── Hotkeys ──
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
	
	# 2) Intentar seleccionar edificio (ANTES que aldeanos)
	if bm and bm.has_method("get_all_buildings"):
		var buildings: Array = bm.get_all_buildings()
		var best_bld = null
		var best_bld_dist: float = 60.0
		for building in buildings:
			var bld_pos: Vector3 = building.position
			if camera.is_position_behind(bld_pos): continue
			var screen: Vector2 = camera.unproject_position(bld_pos + Vector3(0, 1.5, 0))
			var d: float = screen.distance_to(mouse_pos)
			if d < best_bld_dist:
				best_bld = building
				best_bld_dist = d
		if best_bld != null:
			_selected_villager = null
			_selected_site = null
			_show_building_info(best_bld)
			return
	
	# 3) Intentar seleccionar aldeano (solo si no hay edificio cerca)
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
	
	# 4) Intentar seleccionar depósito mineral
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
	
	# 5) Intentar seleccionar parche de bayas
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
			# Buscar el parche más cercano a la posición del marcador
			var patch_idx: int = bpm.get_nearest_patch(best_berry.global_position - Vector3(0, 3.0, 0))
			if patch_idx >= 0:
				var info: Dictionary = bpm.get_patch_info(patch_idx)
				if not info.is_empty():
					_selected_villager = null
					_selected_building = null
					_selected_site = null
					_show_berry_info(info, best_berry.global_position)
					return
	
	# Nada seleccionado
	_villager_panel.visible = false
	if _farm_panel:
		_farm_panel.hide()
	_panel_visible = false
	_selected_villager = null
	_selected_building = null
	_selected_site = null
	_hide_selection_circle()
	_clear_tracking_threads()


func _show_building_info(building) -> void:
	# Granjas: panel ancho dedicado (estilo Farthest Frontier)
	if building.type == "farm" and building.active:
		_villager_panel.visible = false
		_farm_panel.show(building)
		_selected_building = building
		_panel_visible = true
	else:
		# Otros edificios: panel lateral regular
		if _farm_panel:
			_farm_panel.hide()
		_panel_helper.show_building_info(building)
		_selected_building = building
	
	# Mostrar círculo de radio de trabajo si aplica
	var data: Dictionary = building.data
	if data.has("work_radius") and building.active:
		var work_center: Vector3 = building.work_center
		# Fallback: si work_center nunca fue reubicado, usar posición del edificio
		if work_center == Vector3.ZERO:
			work_center = building.position
		var radius: float = data.get("work_radius", 25.0)
		_show_selection_circle(work_center, radius)
		
		# No mostrar botón de reubicación para torres de vigía (zona fija alrededor de la torre)
		var btype: String = building.type
		if btype != "watchtower":
			_add_relocate_button(building)
	else:
		_hide_selection_circle()
	
	# ── Hilos de seguimiento estilo Manor Lords ──
	_create_tracking_threads(building)


func _refresh_villager_panel() -> void: _panel_helper.refresh_villager_panel()


func _try_cancel_construction() -> void:
	"""Click derecho en un sitio de construcción → cancelar y devolver recursos."""
	# Preferir el sitio que ya está highlighted (hover) → exactitud visual
	var site = _hovered_site
	
	if site == null:
		# Fallback: raycast normal si no hay hover activo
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
		# Cerrar panel si mostraba este sitio
		if _selected_site != null:
			_selected_site = null
			_villager_panel.visible = false
			_panel_visible = false


## ═══════════════════════════════════════════════════════════
##  HOVER HIGHLIGHT — Marcar sitio de construcción bajo el cursor
## ═══════════════════════════════════════════════════════════

func _process_construction_hover(delta: float) -> void:
	"""Detectar sitio de construcción bajo el cursor y resaltarlo en rojo."""
	_hover_timer -= delta
	if _hover_timer > 0.0: return
	_hover_timer = 0.08  # ~12 Hz, suficiente para hover suave

	# No hacer hover si estamos en modo de placement o reubicación
	var placer = get_node_or_null("/root/Main/BuildPlacement")
	if placer and placer.is_placing: 
		_clear_construction_hover()
		return
	var palisade_placer = get_node_or_null("/root/Main/PalisadePlacement")
	if palisade_placer and palisade_placer.state != 0:  # 0 = IDLE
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
	
	# No hacer hover si el cursor está sobre la UI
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
		# Mismo sitio — solo actualizar pulso visual
		if _hover_highlight and is_instance_valid(_hover_highlight):
			var pulse: float = sin(Time.get_ticks_msec() * 0.006) * 0.15 + 0.85
			var mat: StandardMaterial3D = _hover_highlight.material_override
			if mat:
				mat.albedo_color = Color(1.0, 0.2, 0.1, 0.35 * pulse)
		return

	# Cambió de sitio — limpiar anterior
	_clear_construction_hover()

	if site == null: return

	# ── Nuevo sitio hovered ──
	_hovered_site = site

	# 1) Crear anillo rojo alrededor del sitio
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

	# 2) Tintear la malla del sitio de rojo translúcido
	if site.node and is_instance_valid(site.node):
		_apply_hover_tint(site.node)


func _apply_hover_tint(node: Node3D) -> void:
	"""Aplicar tinte rojo a todos los MeshInstance3D de un nodo (recursivo)."""
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			# Guardar material original como metadata
			if mi.material_override and not mi.has_meta("hover_orig_color"):
				mi.set_meta("hover_orig_color", mi.material_override.albedo_color)
				var c: Color = mi.material_override.albedo_color
				# Mezclar con rojo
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

## ═══════════════════════════════════════════════════════════
##  CALLBACKS
## ═══════════════════════════════════════════════════════════

func _on_resources_changed(res: Dictionary) -> void:
	# recalc_resources() ya suma camp + storehouse + granary, usar directamente
	_lbl_wood.text = str(res.get("wood", 0))
	_lbl_stone.text = str(res.get("stone", 0))


func _on_notification(message: String, type: String) -> void:
	if _notif_helper:
		_notif_helper.show_notification(message, type)

func _process_notifications() -> void:
	if _notif_helper:
		_notif_helper.process_expirations()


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


func _add_relocate_button(building) -> void:
	"""Agregar botón de reubicación al panel de inventario."""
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


func _start_relocate_mode(building) -> void:
	"""Entrar en modo de reubicación del radio de trabajo."""
	_relocating_work_zone = true
	_relocate_building = building
	
	# Cerrar panel
	_villager_panel.visible = false
	_panel_visible = false
	
	# Crear círculo que sigue al cursor
	var data: Dictionary = building.data
	var radius: float = data.get("work_radius", 25.0)
	_hide_selection_circle()
	_relocate_circle = _create_circle_mesh(radius, Color(0.3, 1.0, 0.4, 0.35))
	_relocate_circle.name = "RelocateCircle"
	var main = get_node_or_null("/root/Main")
	if main:
		main.add_child(_relocate_circle)
	
	if _gm:
		_gm.game_notification.emit("🎯 Click para ubicar la nueva zona de trabajo", "info")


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
	
	_relocate_building.work_center = pos
	_relocating_work_zone = false
	
	# Limpiar círculo
	if _relocate_circle and is_instance_valid(_relocate_circle):
		_relocate_circle.queue_free()
		_relocate_circle = null
	
	# Mostrar círculo fijo en la nueva posición
	var data: Dictionary = _relocate_building.data
	var radius: float = data.get("work_radius", 25.0)
	_show_selection_circle(pos, radius)
	
	if _gm:
		_gm.game_notification.emit("✅ Zona de trabajo reubicada", "success")
	
	_relocate_building = {}


## ═══════════════════════════════════════════════════════════
##  HILOS DE SEGUIMIENTO — Estilo Manor Lords
##  Arcos curvos blancos desde el edificio hasta cada aldeano
## ═══════════════════════════════════════════════════════════

const THREAD_SEGMENTS: int = 20  # Segmentos de la curva (suavidad)
const THREAD_ARC_HEIGHT: float = 3.0  # Altura del arco

func _create_tracking_threads(building) -> void:
	"""Crear hilos visuales desde el edificio a cada aldeano asignado."""
	_clear_tracking_threads()
	
	var building_pos: Vector3 = building.position
	# Punto de anclaje en el techo del edificio
	var btype: String = building.type
	match btype:
		"watchtower": building_pos.y += 4.5
		"barracks": building_pos.y += 3.0
		_: building_pos.y += 2.5
	
	var main = get_node_or_null("/root/Main")
	if not main: return
	
	# Workers (línea blanca brillante)
	var workers: Array = building.workers
	for w in workers:
		if not is_instance_valid(w) or not w.is_alive: continue
		var thread_node := _make_arc_mesh()
		main.add_child(thread_node)
		_tracking_threads.append({
			"mesh": thread_node,
			"villager": w,
			"building_pos": building_pos,
			"is_worker": true,
		})
	
	# Occupants / residents (línea blanca más tenue)
	var occupants: Array = building.occupants
	for occ in occupants:
		if not is_instance_valid(occ) or not occ.is_alive: continue
		var already: bool = false
		for t in _tracking_threads:
			if t["villager"] == occ:
				already = true
				break
		if already: continue
		var thread_node := _make_arc_mesh()
		main.add_child(thread_node)
		_tracking_threads.append({
			"mesh": thread_node,
			"villager": occ,
			"building_pos": building_pos,
			"is_worker": false,
		})


func _make_arc_mesh() -> MeshInstance3D:
	"""Crear MeshInstance con ImmediateMesh para arcos curvos."""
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


func _update_tracking_threads() -> void:
	"""Redibujar los arcos curvos cada frame para seguir a los aldeanos."""
	if _tracking_threads.is_empty(): return
	
	var time_pulse: float = sin(Time.get_ticks_msec() * 0.003) * 0.1 + 0.9
	
	# Filtrar y liberar threads huérfanos (aldeano muerto o mesh inválido)
	var valid_threads: Array = []
	for t in _tracking_threads:
		var mi: MeshInstance3D = t["mesh"]
		var villager = t["villager"]
		if not is_instance_valid(mi) or not is_instance_valid(villager) or not villager.is_alive:
			# Liberar la malla huérfana
			if is_instance_valid(mi):
				mi.queue_free()
			continue
		valid_threads.append(t)
	_tracking_threads = valid_threads
	
	for t in _tracking_threads:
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
		
		# Color: blanco para workers, blanco-azulado para occupants
		var line_color: Color
		if is_worker:
			line_color = Color(1.0, 1.0, 1.0, 0.65 * time_pulse)
		else:
			line_color = Color(0.7, 0.85, 1.0, 0.45 * time_pulse)
		
		# Redibujar el arco
		var im: ImmediateMesh = mi.mesh
		im.clear_surfaces()
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		
		# Altura del arco proporcional a la distancia
		var arc_h: float = minf(dist * 0.15, THREAD_ARC_HEIGHT)
		
		for i in range(THREAD_SEGMENTS + 1):
			var frac: float = float(i) / float(THREAD_SEGMENTS)
			
			# Posición interpolada linealmente
			var point: Vector3 = b_pos.lerp(v_pos, frac)
			
			# Agregar curvatura: parábola que sube al centro
			var arc_factor: float = 4.0 * frac * (1.0 - frac)  # 0 en extremos, 1 en centro
			point.y += arc_h * arc_factor
			
			# Alpha fade en los extremos para suavizar
			var edge_alpha: float = 1.0
			if frac < 0.05:
				edge_alpha = frac / 0.05
			elif frac > 0.95:
				edge_alpha = (1.0 - frac) / 0.05
			
			var seg_color := Color(line_color.r, line_color.g, line_color.b, line_color.a * edge_alpha)
			im.surface_set_color(seg_color)
			im.surface_add_vertex(point)
		
		im.surface_end()


func _clear_tracking_threads() -> void:
	"""Limpiar todos los hilos de seguimiento."""
	for t in _tracking_threads:
		var mesh = t.get("mesh")
		if mesh and is_instance_valid(mesh):
			mesh.queue_free()
	_tracking_threads.clear()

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
