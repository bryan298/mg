extends CanvasLayer

const _SelectionMgrClass = preload("res://scripts/ui/SelectionManager.gd")
var _cinzel_font = preload("res://assets/fonts/Cinzel.ttf")

const STAT_ICON_DIR := "res://assets/ui/icons/stats/"
const BAR_W := 116.0                        ## ancho útil del relleno de las barras de necesidades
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
@onready var _speed_label: Label = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedLabel
@onready var _speed_hbox: HBoxContainer = $TopBar/MainHBox/SpeedSection/SpeedVBox/SpeedHBox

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
@onready var _build_icons_hbox: HBoxContainer = $BuildPanel/BPVBox/BuildIconsHBox
@onready var _build_tooltip: PanelContainer = $BuildTooltip
@onready var _tooltip_title: Label = $BuildTooltip/TooltipVBox/BuildTitle
@onready var _tooltip_desc: Label = $BuildTooltip/TooltipVBox/BuildDesc
@onready var _tooltip_cost_hbox: HBoxContainer = $BuildTooltip/TooltipVBox/CostHBox
@onready var _tooltip_build_btn: Button = $BuildTooltip/TooltipVBox/BuildButton
var _hovered_building: String = ""
var _active_category: String = ""
var _category_tray: PanelContainer = null
var _category_tray_hbox: GridContainer = null   ## grilla: con >5 edificios, 2 filas (antes HBox: una sola fila apretada)
var _category_buttons: Dictionary = {}
var _build_descriptions: Dictionary = {
	"hut": "Choza básica para 2 aldeanos. Construcción rápida y económica.",
	"house": "Vivienda para 4 aldeanos. Protege del frío y lluvia.",
	"stone_house": "Casa de piedra para 4 aldeanos. Mejor aislamiento térmico.",
	"miner_hut": "Cabaña de minero. Asigna un trabajador para extraer piedra.",
	"lumberjack": "Taller de leñador. Asigna un trabajador para talar árboles.",
	"well": "Pozo de agua. Los aldeanos beben aquí para saciar su sed.",
	"herbalist": "Curandera. Prepara hierbas con bayas; cada enfermo gasta 1 por día y se cura más rápido.",
	"latrine": "Letrina. Cada casa necesita una a menos de 30 m o sus habitantes pueden enfermar de disentería.",
	"kitchen": "Cocina comunal. Hace guiso con verdura y carne o pescado, y leña para el fuego: la comida que más llena y más alegra. Comer variado sube el ánimo.",
	"fisher_hut": "Cabaña de pescador junto al agua. Pesca con caña en la orilla: más en verano, la mitad en invierno. El pescado fresco dura pocos días: el ahumadero lo convierte en ahumado, que dura dos meses.",
	"saltworks": "Salinas en la costa. Hierven agua de mar con leña: sal para conservar la comida y, a veces, un cristal de sal-de-luz.",
	"storehouse": "Almacén central. Guarda madera y piedra extra.",
	"granary": "Granero. Almacena comida para los aldeanos.",
	"forager": "Choza de recolector. Recolecta bayas del bosque.",
	"farm": "Granja agrícola. Selecciona cultivos y asigna granjeros.",
	"charcoal_kiln": "Horno de carbón. Convierte leña en carbón (🪵×3 → 🛢×1). Máx 2 trabajadores.",
	"sawmill": "Aserradero. Convierte leña en tablas (🪵×2 → 🪚×3). Máx 2 trabajadores.",
	"smelter": "Fundición. Funde hierro crudo con carbón (⚙️×2 + 🛢×1 → 🔩×1). Máx 2.",
	"smokehouse": "Ahumadero. Ahuma carne cruda con carbón (🥩×2 + 🛢×1 → 🥓×2). Máx 2.",
	"blacksmith": "Herrería. Forja herramientas (🔩×2 + 🛢×1 → 🔧×1). Máx 2.",
	"mill": "Molino. Muele grano de trigo en harina (🌾×3 → 🫗×2). Máx 2 trabajadores.",
	"bakery": "Panadería. Hornea pan con harina (🫗×2 → 🍞×3). Máx 2 trabajadores.",
	"tannery": "Curtiembre. Curte pieles en cuero (🐾×2 → 🧶×1). Máx 2 trabajadores.",
	"hunter_hut": "Cabaña del Cazador. Caza ciervos para obtener carne cruda y pieles. Máx 1 cazador.",
	"barracks": "Cuartel militar. Permite reclutar hasta 6 milicianos.",
	"watchtower": "Torre de vigilancia. Detección 25u. Activa guardia nocturna.",
	"tide_temple": "Templo de las mareas: hito para que Salmar sea un Pueblo. Mientras esté en pie, la aldea anda de mejor ánimo (+3).",
	"dike": "Dique de piedra contra la Crecida: va en la orilla y protege lo que está a menos de 24 m (1,5 m más alto para el mar).",
	"palisade": "Empalizada defensiva (80 HP). Los bandidos deben destruirla.",
	"palisade_gate": "Puerta de empalizada (60 HP). Se abre/cierra automáticamente con la alarma.",
	"road": "Camino de madera. Marca inicio y fin. Costo según distancia.",
	"dock": "Muelle / Astillero. Construye hasta 3 barcos (mercante o guerra). Gestiona expediciones comerciales y ataques navales.",
}

var _combat_panel: PanelContainer = null
var _combat_alarm_lbl: Label = null
var _combat_militia_lbl: Label = null
var _combat_bandits_lbl: Label = null
var _combat_wave_lbl: Label = null
var _combat_alarm_btn: Button = null
var _alarm_flash_timer: float = 0.0
var _alarm_system: Node = null
var _bandit_manager: Node = null

var _bars: Dictionary = {}
var _speed_buttons: Array = []
var _selected_villager: Node = null
var _selected_building = null
var _selected_site = null
var _panel_visible: bool = false
var _panel_helper: HUDPanelHelper = null
var _farm_panel: HUDFarmPanel = null
var _dock_panel: HUDDockPanel = null
var _refresh_timer: float = 0.0
var _relocating_work_zone: bool = false
var _relocate_building = {}
var _relocate_circle: MeshInstance3D = null
var _selection_circle: MeshInstance3D = null

var _tracking_threads: Array = []

var _hovered_site = null
var _hover_highlight: MeshInstance3D = null
var _hover_timer: float = 0.0

var _card_style_normal: StyleBox = null
var _card_style_hover: StyleBox = null

var _pause_helper: HUDPauseMenu = null
var _notif_helper: HUDNotifications = null

var _selection_mgr: Control = null
var _left_pressed: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	_panel_helper = HUDPanelHelper.new(self)
	_farm_panel = HUDFarmPanel.new(self)
	_dock_panel = HUDDockPanel.new(self)
	_pause_helper = HUDPauseMenu.new(self )
	_notif_helper = HUDNotifications.new(self, _notif_container)
	
	_load_stat_icons()
	
	_build_bar("health", "Salud", Color(0.70, 0.20, 0.15), Color(0.3, 0.1, 0.1))
	_build_bar("energy", "Energía", Color(0.42, 0.58, 0.70), Color(0.1, 0.15, 0.25))
	_build_bar("hunger", "Comida", Color(0.76, 0.54, 0.24), Color(0.2, 0.15, 0.05))
	_build_bar("thirst", "Agua", Color(0.22, 0.48, 0.72), Color(0.05, 0.15, 0.3))
	_build_bar("happiness", "Felicidad", Color(0.78, 0.66, 0.26), Color(0.25, 0.2, 0.05))
	_build_bar("warmth", "Calor", Color(0.82, 0.44, 0.16), Color(0.25, 0.1, 0.05))
	
	_build_speed_buttons()
	
	_build_construction_buttons()
	_apply_painted_resource_icons()
	
	_build_combat_panel()
	
	_close_btn.pressed.connect(func(): _villager_panel.visible = false; _panel_visible = false; _selected_villager = null; _selected_building = null; _selected_site = null)
	_close_btn.text = "Cerrar"
	_close_btn.custom_minimum_size = Vector2(0, 30)
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_close_btn)
	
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
	
	# Madera y bronce (UIStyle): tarjetas del menú de construcción
	_card_style_normal = UIStyle.section_box(2)
	_card_style_hover = UIStyle.wood_button("hover")
	_apply_wood_theme()
	
	var el = _svc.event_log if _svc else get_node_or_null("/root/EventLog")
	if el:
		el.event_logged.connect(_pause_helper.on_event_logged)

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
		
		var hover_style := btn_style.duplicate()
		hover_style.bg_color = Color(0.14, 0.12, 0.06, 0.92)
		hover_style.border_color = Color(0.70, 0.58, 0.25, 0.75)
		btn.add_theme_stylebox_override("hover", hover_style)
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.50))
		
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
	
	var lord_btn := Button.new()
	lord_btn.text = "👁️"
	lord_btn.tooltip_text = "Caminar por la aldea en primera persona"
	lord_btn.custom_minimum_size = Vector2(36, 28)
	lord_btn.add_theme_font_size_override("font_size", 14)
	lord_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	# Igual que los botones de velocidad (era el único azul de la barra).
	if not _speed_buttons.is_empty():
		for st in ["normal", "hover", "pressed"]:
			lord_btn.add_theme_stylebox_override(st, _speed_buttons[0].get_theme_stylebox(st))
	lord_btn.add_theme_color_override("font_color", Color(0.90, 0.80, 0.58))
	lord_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.70))
	
	lord_btn.pressed.connect(_on_lord_mode_pressed)
	_speed_hbox.add_child(lord_btn)

## Paneles de madera con bronce (estilo Farthest Frontier / Manor Lords). Antes eran
## rectángulos azul marino con borde dorado finito, cada uno con su StyleBoxFlat.
var _homeless_icon: TextureRect = null
var _homeless_lbl: Label = null
func _update_homeless_badge(n: int) -> void:
	if _homeless_icon == null:
		var row := get_node_or_null("TopBar/MainHBox/PopSection/PopHBox/PopVBox/PopIconRow")
		if row == null: return
		_homeless_icon = TextureRect.new()
		var hp := "res://assets/ui/hud/icon_homeless.png"
		if ResourceLoader.exists(hp): _homeless_icon.texture = load(hp)
		_homeless_icon.custom_minimum_size = Vector2(20, 20)
		_homeless_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_homeless_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_homeless_icon.tooltip_text = "Sin hogar: duermen a la intemperie"
		_homeless_lbl = Label.new()
		_homeless_lbl.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
		_homeless_lbl.add_theme_font_size_override("font_size", _lbl_population.get_theme_font_size("font_size"))
		var f = _lbl_population.get_theme_font("font")
		if f: _homeless_lbl.add_theme_font_override("font", f)
		row.add_child(_homeless_icon)
		row.add_child(_homeless_lbl)
	_homeless_icon.visible = n > 0
	_homeless_lbl.visible = n > 0
	_homeless_lbl.text = str(n)

func _apply_wood_theme() -> void:
	# Panel lateral: rayas de bronce en vez de las grises de Godot, y las líneas de
	# rasgo/descripción en un tono de pergamino (eran celestes: no van con la madera).
	var vpbox := get_node_or_null("VillagerPanel/VPScroll/VPVBox")
	if vpbox:
		for c in vpbox.get_children():
			if c is HSeparator:
				var line := StyleBoxLine.new()
				line.color = Color(0.62, 0.46, 0.24, 0.55)
				line.thickness = 1
				(c as HSeparator).add_theme_stylebox_override("separator", line)
		var tl := vpbox.get_node_or_null("TraitLabel") as Label
		if tl: tl.add_theme_color_override("font_color", Color(0.82, 0.74, 0.56))
	var vps := get_node_or_null("VillagerPanel/VPScroll") as ScrollContainer
	if vps: UIStyle.style_scroll(vps)
	var top := get_node_or_null("TopBar") as PanelContainer
	if top:
		top.add_theme_stylebox_override("panel", UIStyle.beam())
		var mh := top.get_node_or_null("MainHBox")
		if mh:
			for c in mh.get_children():
				if c is PanelContainer:
					(c as PanelContainer).add_theme_stylebox_override("panel", UIStyle.section_box(2))
	var vp := get_node_or_null("VillagerPanel") as PanelContainer
	if vp: vp.add_theme_stylebox_override("panel", UIStyle.wood_panel(2))
	# La barra de construcción es baja: con el relleno de un panel se salía de la pantalla
	var bp := get_node_or_null("BuildPanel") as PanelContainer
	if bp: bp.add_theme_stylebox_override("panel", UIStyle.wood_panel(-10))
	if _category_tray: _category_tray.add_theme_stylebox_override("panel", UIStyle.wood_panel(0))
	if _build_tooltip: _build_tooltip.add_theme_stylebox_override("panel", UIStyle.wood_panel(0))
	if _combat_panel: _combat_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(0))

## Barra de arriba con los íconos pintados de los recursos (los mismos de los inventarios).
func _apply_painted_resource_icons() -> void:
	# Íconos de estado más grandes (a 20 px el dibujo quedaba en 14 y no se leía) y
	# las columnas un poco más juntas para que la barra no se desborde.
	for path in ["PopSection/PopHBox/PopVBox/PopIconRow/PopIcon", "PopSection/PopHBox/HousesVBox/HousesIconRow/HousesIcon",
			"PopSection/PopHBox/MoraleVBox/MoraleIconRow/MoraleIcon", "PopSection/PopHBox/DefenseVBox/DefenseIconRow/DefenseIcon",
			"TimeSection/TimeVBox/SeasonRow/SeasonIcon", "TimeSection/TimeVBox/TimeRow/ClockIcon"]:
		var ic := get_node_or_null("TopBar/MainHBox/" + path) as TextureRect
		if ic: ic.custom_minimum_size = Vector2(24, 24)
	var pop_hbox := get_node_or_null("TopBar/MainHBox/PopSection/PopHBox") as HBoxContainer
	if pop_hbox: pop_hbox.add_theme_constant_override("separation", 8)
	for pair in [["WoodVBox/WoodIconRow/WoodIcon", "wood"], ["StoneVBox/StoneIconRow/StoneIcon", "stone"], ["FoodVBox/FoodIconRow/FoodIcon", "food"]]:
		var tr := get_node_or_null("TopBar/MainHBox/ResourceSection/ResHBox/" + pair[0]) as TextureRect
		var tex: Texture2D = HUDPanelHelper._get_icon(pair[1])
		if tr and tex:
			tr.texture = tex
			tr.custom_minimum_size = Vector2(22, 22)

func _build_construction_buttons() -> void:
	"""Menú de construcción estilo Manor Lords con categorías."""
	@warning_ignore("unused_variable")
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	
	var categories: Array = [
		{"id": "housing", "icon": "🏠", "name": "Vivienda", "types": ["hut", "house", "stone_house", "latrine", "herbalist", "tide_temple"]},
		{"id": "resources", "icon": "⛏️", "name": "Recursos", "types": ["lumberjack", "miner_hut", "forager", "hunter_hut", "fisher_hut", "well"]},
		{"id": "storage", "icon": "📦", "name": "Almacén", "types": ["storehouse", "granary"]},
		{"id": "production", "icon": "🌾", "name": "Producción", "types": ["farm", "sawmill", "charcoal_kiln", "smokehouse", "kitchen", "mill", "bakery", "smelter", "blacksmith", "tannery", "saltworks"]},
		{"id": "defense", "icon": "⚔️", "name": "Defensa", "types": ["barracks", "watchtower", "palisade", "palisade_gate", "dike"]},
		{"id": "infra", "icon": "🛤️", "name": "Vías", "types": ["road"]},
		{"id": "naval", "icon": "⚓", "name": "Naval", "types": ["dock"]},
	]
	
	# Íconos pintados (tools/blender/salmar_iconos.py): cada categoría con un edificio suyo
	var cat_art := {"housing": "house", "resources": "cat_resources", "storage": "cat_storage",
		"production": "mill", "defense": "cat_defense", "infra": "road", "naval": "cat_naval"}
	for cat in categories:
		var btn := Button.new()
		var art: Texture2D = building_icon(String(cat_art.get(cat["id"], "")))
		if art:
			btn.icon = art
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			btn.text = cat["icon"]
		btn.tooltip_text = cat["name"]
		btn.custom_minimum_size = Vector2(54, 54)
		btn.add_theme_font_size_override("font_size", 22)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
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
	
	_category_tray_hbox = GridContainer.new()
	_category_tray_hbox.add_theme_constant_override("h_separation", 10)
	_category_tray_hbox.add_theme_constant_override("v_separation", 10)
	_category_tray.add_child(_category_tray_hbox)
	
	add_child(_category_tray)
	_category_tray.z_index = 5
	
	_tooltip_build_btn.pressed.connect(func(): if _hovered_building != "": _on_build_pressed(_hovered_building))
	_build_tooltip.mouse_filter = Control.MOUSE_FILTER_STOP
	_build_tooltip.mouse_exited.connect(func():
		if not _build_tooltip.get_global_rect().has_point(get_viewport().get_mouse_position()):
			_hovered_building = ""
			_build_tooltip.visible = false)

func _on_category_pressed(cat_id: String, types: Array) -> void:
	"""Abrir/cerrar bandeja de edificios de una categoría."""
	if _active_category == cat_id:
		_category_tray.visible = false
		_active_category = ""
		_build_tooltip.visible = false
		return
	
	_active_category = cat_id
	_build_tooltip.visible = false
	
	for child in _category_tray_hbox.get_children():
		_category_tray_hbox.remove_child(child)   # fuera YA: si no, cuentan en el tamaño mínimo
		child.queue_free()
	
	# Layout dinámico: 1 fila si ≤5 items, 2 filas si >5
	var count: int = types.size()
	var cols: int = count if count <= 5 else ceili(count / 2.0)
	var rows: int = ceili(float(count) / float(cols))
	# Ajustar tamaño del tray
	var card_sz: float = 74.0
	var sep: float = 8.0
	var margin: float = 28.0
	var tray_h: float = rows * card_sz + (rows - 1) * sep + margin
	_category_tray.offset_top = -(tray_h + 90.0)
	_category_tray.offset_bottom = -90.0
	_category_tray_hbox.columns = cols
	_category_tray_hbox.add_theme_constant_override("h_separation", int(sep))
	_category_tray_hbox.add_theme_constant_override("v_separation", int(sep))
	
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	for btype in types:
		var data: Dictionary = BD.get_building(btype)
		if data.is_empty(): continue
		
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(72, 72)
		card.add_theme_stylebox_override("panel", _card_style_normal.duplicate())
		
		var vbox := VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		card.add_child(vbox)
		
		var art: Texture2D = building_icon(btype)
		if art:
			var tr := TextureRect.new()
			tr.texture = art
			tr.custom_minimum_size = Vector2(56, 56)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_child(tr)
		else:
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
		
		var cost: Dictionary = data.get("cost", {})
		if not cost.is_empty():
			var cost_lbl := Label.new()
			var cost_parts: Array = []
			var icons_map: Dictionary = {"wood": "🪵", "stone": "🪨", "planks": "🪚", "iron": "⛓️",
				"iron_bar": "⛓️", "tools": "🔨", "gold": "🪙", "salt": "🧂", "hide": "🦌", "leather": "🟫"}
			for r in cost:
				cost_parts.append("%s%d" % [icons_map.get(r, r), cost[r]])
			cost_lbl.text = " ".join(cost_parts)
			cost_lbl.add_theme_font_size_override("font_size", 8)
			cost_lbl.add_theme_color_override("font_color", Color(0.6, 0.5, 0.3))
			cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vbox.add_child(cost_lbl)
		
		# Nivel del asentamiento (SettlementTiers): bloqueado se ve apagado con el nivel
		var locked: bool = not SettlementTiers.can_build(btype)
		if locked:
			card.modulate = Color(1, 1, 1, 0.5)
			var lock_lbl := Label.new()
			lock_lbl.text = "🔒 %s" % SettlementTiers.tier_name(SettlementTiers.tier_of_building(btype))
			lock_lbl.add_theme_font_size_override("font_size", 8)
			lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.66, 0.23))
			lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vbox.add_child(lock_lbl)
		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.anchors_preset = Control.PRESET_FULL_RECT
		click_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if locked:
			click_btn.pressed.connect(_on_locked_build.bind(btype))
		else:
			click_btn.pressed.connect(_on_build_pressed.bind(btype))
		click_btn.mouse_entered.connect(_on_build_hover.bind(btype, card))
		click_btn.mouse_exited.connect(_on_build_unhover.bind(card))
		card.add_child(click_btn)
		
		_category_tray_hbox.add_child(card)
	
	_category_tray.visible = true
	_fit_category_tray.call_deferred()

## La bandeja toma el tamaño REAL de sus tarjetas (los nombres largos y los costos las
## agrandan: con 74 px supuestos se encimaba sobre la barra de categorías) y se apoya
## justo encima de la barra.
## Medallón pintado del edificio (assets/ui/buildings/<tipo>.png), o null si no hay.
static var _icon_cache: Dictionary = {}
static func building_icon(btype: String) -> Texture2D:
	if btype == "": return null
	if _icon_cache.has(btype): return _icon_cache[btype]
	var path := "res://assets/ui/buildings/%s.png" % btype
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icon_cache[btype] = tex
	return tex

func _on_locked_build(btype: String) -> void:
	var t: int = SettlementTiers.tier_of_building(btype)
	var name: String = String(BuildingData3D.get_building(btype).get("name", btype))
	if _gm: _gm.game_notification.emit("🔒 %s se construye desde que Salmar sea %s. Pasá el mouse por el nombre de arriba para ver qué falta." % [name, SettlementTiers.tier_name(t).to_lower()], "warning")

func _fit_category_tray() -> void:
	if _category_tray == null or not _category_tray.visible: return
	var sz: Vector2 = _category_tray.get_combined_minimum_size()
	_category_tray.offset_bottom = -96.0
	_category_tray.offset_top = -96.0 - sz.y
	_category_tray.offset_left = -sz.x * 0.5
	_category_tray.offset_right = sz.x * 0.5

func _build_combat_panel() -> void:
	"""Panel de combate — esquina superior izquierda."""
	_combat_panel = PanelContainer.new()
	_combat_panel.name = "CombatPanel"
	_combat_panel.anchors_preset = Control.PRESET_TOP_LEFT
	_combat_panel.offset_left = 10
	_combat_panel.offset_top = 88          ## debajo de la barra de arriba (a 64 quedaba tapado)
	_combat_panel.offset_right = 250
	_combat_panel.offset_bottom = 300
	
	_combat_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(0))
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_combat_panel.add_child(vbox)
	
	vbox.add_child(UIStyle.title("Defensa", 16))
	vbox.add_child(UIStyle.rule(0.5))
	
	_combat_alarm_lbl = Label.new()
	_combat_alarm_lbl.text = "Sin alarma"
	_combat_alarm_lbl.add_theme_font_size_override("font_size", 12)
	_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	vbox.add_child(_combat_alarm_lbl)
	
	_combat_militia_lbl = Label.new()
	_combat_militia_lbl.text = "Milicia: 0 de 0"
	_combat_militia_lbl.add_theme_font_size_override("font_size", 11)
	_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	vbox.add_child(_combat_militia_lbl)
	
	_combat_bandits_lbl = Label.new()
	_combat_bandits_lbl.text = "Saqueadores: 0"
	_combat_bandits_lbl.add_theme_font_size_override("font_size", 11)
	_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.8, 0.5, 0.4))
	vbox.add_child(_combat_bandits_lbl)
	
	_combat_wave_lbl = Label.new()
	_combat_wave_lbl.text = "Oleada 0"
	_combat_wave_lbl.add_theme_font_size_override("font_size", 11)
	_combat_wave_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(_combat_wave_lbl)
	
	vbox.add_child(UIStyle.rule(0.4))
	
	_combat_alarm_btn = Button.new()
	_combat_alarm_btn.text = "Tocar la alarma  ·  B"
	_combat_alarm_btn.add_theme_font_size_override("font_size", 10)
	UIStyle.style_button(_combat_alarm_btn)
	_combat_alarm_btn.custom_minimum_size.y = 28
	_combat_alarm_btn.pressed.connect(_on_alarm_btn_pressed)
	vbox.add_child(_combat_alarm_btn)
	
	var banner_btn := Button.new()
	banner_btn.text = "Estandarte de reunión  ·  G"
	banner_btn.tooltip_text = "Clavalo donde tiene que formar la milicia. Clic derecho cancela."
	banner_btn.add_theme_font_size_override("font_size", 10)
	UIStyle.style_button(banner_btn)
	banner_btn.custom_minimum_size.y = 28
	banner_btn.pressed.connect(_toggle_banner_placing)
	vbox.add_child(banner_btn)
	
	add_child(_combat_panel)
	_combat_panel.visible = false

func _refresh_combat_panel(_delta: float) -> void:
	"""Actualizar panel de combate cada 0.5s."""
	var alarm = _alarm_system
	var bm = _panel_helper._bm
	var bdm = _bandit_manager
	
	var has_barracks: bool = false
	if bm and bm.has_method("get_built_types"):
		has_barracks = "barracks" in bm.get_built_types()
	var has_bandits: bool = bdm != null and bdm.get_bandit_count() > 0
	
	_combat_panel.visible = has_barracks or has_bandits
	if not _combat_panel.visible: return
	
	var is_alarm: bool = alarm != null and alarm.is_alarm_active
	if is_alarm:
		_alarm_flash_timer += _delta
		var alpha: float = 0.7 + sin(_alarm_flash_timer * 6.0) * 0.3
		_combat_alarm_lbl.text = "¡Alarma! Todos al refugio"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.2, alpha))
		_combat_alarm_btn.text = "Levantar la alarma  ·  B"
	else:
		_alarm_flash_timer = 0.0
		_combat_alarm_lbl.text = "Sin alarma"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		_combat_alarm_btn.text = "Tocar la alarma  ·  B"
	
	var militia_count: int = 0
	var militia_slots: int = 0
	if alarm:
		militia_count = alarm.get_militia_count()
		militia_slots = alarm.get_militia_slots()
	_combat_militia_lbl.text = "Milicia: %d de %d" % [militia_count, militia_slots]
	var army := Army.current
	if army and not army.companies.is_empty():
		# Con compañías, el tope es el del ejército (panel J), no los lugares del cuartel.
		_combat_militia_lbl.text = "En armas: %d de %d  ·  J" % [militia_count, army.soldiers_of(false) + army.soldiers_of(true)]
	if militia_count > 0:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
	else:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.7, 0.5))
	
	var bandit_count: int = bdm.get_bandit_count() if bdm else 0
	_combat_bandits_lbl.text = "Saqueadores: %d" % bandit_count
	if bandit_count > 0:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	else:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	
	var wave: int = bdm.wave_count if bdm else 0
	_combat_wave_lbl.text = "Oleada %d" % wave

func _toggle_banner_placing() -> void:
	var rb = RallyBanner.current
	if rb == null: return
	if rb.placing: rb.cancel_placing()
	else: rb.start_placing()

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
	
	card.add_theme_stylebox_override("panel", _card_style_hover)
	
	_tooltip_title.text = data.get("name", btype)
	_tooltip_desc.text = _build_descriptions.get(btype, "")
	
	for child in _tooltip_cost_hbox.get_children():
		child.queue_free()
	
	# Costos con los íconos pintados; en rojo lo que no alcanza (antes el cartel no
	# decía si se podía pagar: se sabía recién al intentar colocarlo).
	var cost: Dictionary = data.get("cost", {})
	if cost.is_empty() and btype == "road":
		var dyn_lbl := Label.new()
		dyn_lbl.text = "Madera según el largo (0,5 por metro)"
		dyn_lbl.add_theme_font_size_override("font_size", 11)
		dyn_lbl.add_theme_color_override("font_color", Color(0.86, 0.74, 0.52))
		_tooltip_cost_hbox.add_child(_cost_icon("wood"))
		_tooltip_cost_hbox.add_child(dyn_lbl)
	else:
		for res_name in cost:
			var cost_item := HBoxContainer.new()
			cost_item.add_theme_constant_override("separation", 3)
			cost_item.add_child(_cost_icon(res_name))
			var val := Label.new()
			val.text = str(cost[res_name])
			val.add_theme_font_size_override("font_size", 14)
			var enough: bool = _gm == null or _gm.has_resources({res_name: cost[res_name]})
			val.add_theme_color_override("font_color", Color(0.93, 0.86, 0.68) if enough else Color(0.95, 0.42, 0.32))
			cost_item.add_child(val)
			_tooltip_cost_hbox.add_child(cost_item)
	
	UIStyle.style_button(_tooltip_build_btn, UIStyle.GOLD)
	_place_build_tooltip(card)
	_build_tooltip.visible = true

## Ícono pintado de un recurso para el cartel de costos (emoji si falta la imagen).
func _cost_icon(res_name: String) -> Control:
	return UIStyle.resource_icon(res_name, 22)

## El cartel va arriba de la bandeja de construcción, centrado sobre la tarjeta.
## Antes tenía una posición fija: cuando la bandeja creció a dos filas quedó debajo
## de ella (la bandeja dibuja con z_index 5) y no se veía nunca.
func _place_build_tooltip(card: Control) -> void:
	_build_tooltip.z_index = 6
	_build_tooltip.custom_minimum_size.x = 300.0
	# Anclas arriba-izquierda: la posición es absoluta.
	_build_tooltip.anchor_left = 0; _build_tooltip.anchor_right = 0
	_build_tooltip.anchor_top = 0; _build_tooltip.anchor_bottom = 0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var cx: float = vp.x * 0.5
	if card and card.is_inside_tree():
		cx = card.get_global_rect().get_center().x
	_build_tooltip.size = Vector2(300.0, 0.0)
	_build_tooltip.position = Vector2(clampf(cx - 150.0, 8.0, vp.x - 308.0), -2000.0)
	_build_tooltip.visible = true
	_fit_build_tooltip.call_deferred()

## El alto se mide un cuadro después: la descripción recién se parte en renglones
## cuando el cartel ya tiene su ancho (medido antes, salía con un hueco abajo).
func _fit_build_tooltip() -> void:
	await get_tree().process_frame
	if not _build_tooltip.visible: return
	_build_tooltip.reset_size()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var top: float = vp.y - 200.0
	if _category_tray and _category_tray.visible:
		top = _category_tray.get_global_rect().position.y
	_build_tooltip.position.y = maxf(top - _build_tooltip.size.y - 6.0, 60.0)

func _on_build_unhover(card: PanelContainer) -> void:
	card.add_theme_stylebox_override("panel", _card_style_normal)
	# Un respiro antes de esconder el cartel: si el mouse llega a él, su botón
	# "Construir" se puede usar (antes se escondía al salir de la tarjeta y nunca se
	# llegaba al botón). Al salir del cartel se esconde.
	var was: String = _hovered_building
	get_tree().create_timer(0.25, true, false, true).timeout.connect(func():
		if _hovered_building != was: return          # ya se pasó a otra tarjeta
		if _build_tooltip.visible and _build_tooltip.get_global_rect().has_point(get_viewport().get_mouse_position()):
			return
		_hovered_building = ""
		_build_tooltip.visible = false)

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
		icon_rect.custom_minimum_size = Vector2(20, 20)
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
	lbl_node.add_theme_color_override("font_color", Color(0.86, 0.78, 0.58))
	lbl_node.custom_minimum_size.x = 62
	hbox.add_child(lbl_node)
	
	var bar_panel := PanelContainer.new()
	bar_panel.custom_minimum_size = Vector2(BAR_W + 4, 14)
	bar_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_panel.add_theme_stylebox_override("panel", UIStyle.meter_track())
	hbox.add_child(bar_panel)
	
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(BAR_W + 4, 14)
	inner.clip_contents = true
	bar_panel.add_child(inner)
	
	# Relleno: un degradé blanco teñido con el color de la necesidad (claro arriba,
	# sombra abajo), como una barra pintada y no un rectángulo plano.
	var bar_fill := TextureRect.new()
	bar_fill.texture = UIStyle.meter_sheen()
	bar_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar_fill.stretch_mode = TextureRect.STRETCH_SCALE
	bar_fill.position = Vector2(2, 2)
	bar_fill.size = Vector2(0, 10)
	bar_fill.self_modulate = fill_color
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(bar_fill)
	# Marcas de cuarto: se lee "a la mitad" o "un cuarto" de un vistazo.
	for q in [0.25, 0.5, 0.75]:
		var tick := ColorRect.new()
		tick.color = Color(0, 0, 0, 0.38)
		tick.position = Vector2(2 + round(BAR_W * q), 2)
		tick.size = Vector2(1, 10)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(tick)
	
	var val_lbl := Label.new()
	val_lbl.text = "0"
	val_lbl.add_theme_font_size_override("font_size", 9)
	val_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88, 0.95))
	val_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	val_lbl.add_theme_constant_override("shadow_offset_x", 1)
	val_lbl.add_theme_constant_override("shadow_offset_y", 1)
	val_lbl.position = Vector2(5, -1)
	inner.add_child(val_lbl)
	
	_bars[key] = {"fill": bar_fill, "val_lbl": val_lbl, "container": hbox, "base_color": fill_color}

func _update_bar(key: String, value: float, max_val: float) -> void:
	if not _bars.has(key): return
	var data: Dictionary = _bars[key]
	var pct: float = clampf(value / maxf(max_val, 1.0), 0.0, 1.0)
	var fill: TextureRect = data["fill"]
	fill.size = Vector2(round(pct * BAR_W), 10)
	data["val_lbl"].text = "%d" % int(value)
	var base_color: Color = data.get("base_color", Color.WHITE)
	if pct <= 0.2:
		fill.self_modulate = Color(0.80, 0.18, 0.12)
	elif pct <= 0.4:
		fill.self_modulate = base_color.lerp(Color(0.86, 0.40, 0.14), 0.5)
	else:
		fill.self_modulate = base_color

func _on_speed_pressed(spd: float) -> void:
	var gm = _gm
	if gm: gm.game_speed = spd
	
	if spd > 0.0:
		Engine.time_scale = spd
	else:
		Engine.time_scale = 0.0001
	
	if spd <= 0.0:
		_speed_label.text = "Pausa"
		_speed_label.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	else:
		_speed_label.text = "×%d" % int(spd)
		_speed_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.4))
	
	_highlight_speed_button(spd)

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

func _on_build_pressed(btype: String) -> void:
	"""Iniciar modo de colocación estilo Manor Lords."""
	SoundScape.ui(self, "clic")
	_build_tooltip.visible = false
	if _category_tray:
		_category_tray.visible = false
	_active_category = ""
	
	if btype == "house":
		var plot_placer = get_node_or_null("/root/Main/PlotPlacement")
		if not plot_placer: return
		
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
	
	var placer = get_node_or_null("/root/Main/BuildPlacement")
	if not placer: return
	
	placer.start_placement(btype)
	
	if not placer.placement_confirmed.is_connected(_on_placement_done):
		placer.placement_confirmed.connect(_on_placement_done)
	if not placer.placement_cancelled.is_connected(_on_placement_cancelled):
		placer.placement_cancelled.connect(_on_placement_cancelled)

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

var _fps_band: int = -1
var _season_shown: int = -1
var _tide_node: Node = null

func _process(delta: float) -> void:
	var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)
	var fps: int = int(1.0 / maxf(real_delta, 0.0001))
	_lbl_fps.text = "FPS: %d" % fps
	# Los colores se cambian solo cuando cambia el tramo (antes, un override por cuadro).
	var fps_band: int = 2 if fps >= 55 else (1 if fps >= 30 else 0)
	if fps_band != _fps_band:
		_fps_band = fps_band
		_lbl_fps.add_theme_color_override("font_color", [Color(0.95, 0.3, 0.3, 0.9), Color(0.95, 0.85, 0.3, 0.8), Color(0.5, 0.9, 0.4, 0.7)][fps_band])
	
	if not _gm: return
	
	_lbl_time.text = _gm.get_time_string()
	_lbl_season.text = _gm.get_season_name()
	if _tide_node == null or not is_instance_valid(_tide_node):
		_tide_node = get_tree().get_first_node_in_group("tide_system")
	if _tide_node:
		_lbl_season.text += "  ·  " + _tide_node.hud_text()
	if int(_gm.season) != _season_shown:
		_season_shown = int(_gm.season)
		var season_colors: Array[Color] = [Color(0.4, 0.9, 0.4), Color(0.95, 0.85, 0.3), Color(0.9, 0.6, 0.2), Color(0.6, 0.8, 1.0)]
		_lbl_season.add_theme_color_override("font_color", season_colors[clampi(_season_shown, 0, 3)])
		# Ícono pintado de la estación: flor, sol, hoja, copo de nieve
		var season_icon := get_node_or_null("TopBar/MainHBox/TimeSection/TimeVBox/SeasonRow/SeasonIcon") as TextureRect
		var sp := "res://assets/ui/hud/icon_season_%d.png" % clampi(_season_shown, 0, 3)
		if season_icon and ResourceLoader.exists(sp):
			season_icon.texture = load(sp)
	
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
			# Los sin hogar con su propio ícono (antes un emoji pegado al número)
			_lbl_population.text = str(pop)
			_lbl_population.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
			_update_homeless_badge(homeless)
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
			var all_buildings = bm.get_all_buildings() if bm.has_method("get_all_buildings") else []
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
				elif _dock_panel and _dock_panel.is_visible():
					_dock_panel.refresh()
				else:
					_panel_helper.refresh_building_info(_selected_building)
		
		_refresh_combat_panel(delta)
	
	_process_notifications()
	_process_relocate_mode()
	_update_tracking_threads()
	_process_construction_hover(delta)

func _is_any_placement_active() -> bool:
	var main := get_tree().current_scene
	if main == null: return false
	var bp = main.get_node_or_null("BuildPlacement")
	if bp and bp.get("is_placing"): return true
	for n in ["RoadPlacement", "PalisadePlacement"]:
		var tool = main.get_node_or_null(n)
		if tool and int(tool.get("state")) != 0: return true
	var pp = main.get_node_or_null("PlotPlacement")
	if pp and pp.get("phase") != null and int(pp.get("phase")) != 0: return true
	if RallyBanner.current and RallyBanner.current.placing: return true
	return false

func _input(event: InputEvent) -> void:
	# Con el menú de pausa abierto, los clics no llegan al mundo (antes un clic
	# derecho detrás del menú cancelaba una obra).
	if event is InputEventMouseButton and _pause_helper and _pause_helper.pause_visible:
		return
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
			# Clavando el estandarte: el clic es del estandarte, no de la selección.
			if RallyBanner.current and RallyBanner.current.placing:
				return
		
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var mouse: Vector2 = get_viewport().get_mouse_position()
				var build_panel: PanelContainer = $BuildPanel
				if build_panel and build_panel.get_global_rect().has_point(mouse):
					return
				# La barra de arriba (velocidad, recursos): un clic ahí no es un clic en el
				# mundo; antes deseleccionaba y cerraba el panel abierto.
				var top_bar: Control = get_node_or_null("TopBar")
				if top_bar and top_bar.get_global_rect().has_point(mouse):
					return
				if _category_tray and _category_tray.visible and _category_tray.get_global_rect().has_point(mouse):
					return
				if _build_tooltip.visible and _build_tooltip.get_global_rect().has_point(mouse):
					return
				if _category_tray and _category_tray.visible:
					_category_tray.visible = false
					_active_category = ""
					_build_tooltip.visible = false
				if _villager_panel.visible:
					if _villager_panel.get_global_rect().has_point(mouse):
						return
				if _farm_panel and _farm_panel.is_visible() and _farm_panel._panel.get_global_rect().has_point(mouse):
					return
				# El panel del muelle también: si no, el clic en sus botones lo cerraba
				# antes de que el botón actuara y la orden se perdía.
				if _dock_panel and _dock_panel.is_visible() and _dock_panel._panel and _dock_panel._panel.get_global_rect().has_point(mouse):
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
				# Esc cancela primero lo que está en curso; recién sin nada abre la pausa
				# (antes cancelar una colocación también abría el menú).
				if _relocating_work_zone:
					_relocating_work_zone = false
					return
				if _is_any_placement_active():
					return
				if _selection_mgr and not _selection_mgr.selected_villagers.is_empty():
					_selection_mgr.deselect_all()
				else:
					_pause_helper.toggle_pause_menu()
			KEY_L:
				if not _pause_helper.pause_visible:
					_pause_helper.toggle_log_panel()
			KEY_H:
				if Chronicle.current: Chronicle.current.toggle()
			KEY_G:
				_toggle_banner_placing()
			KEY_K:
				var _council = get_tree().get_first_node_in_group("salt_council")
				if _council and _council.has_method("toggle"):
					_council.toggle()
			KEY_F:
				var _tide_sys = get_tree().get_first_node_in_group("tide_system")
				if _tide_sys and _tide_sys.has_method("toggle_flood_overlay"):
					_tide_sys.toggle_flood_overlay()
			KEY_F5:
				var sm = get_node_or_null("/root/SaveManager")
				if sm:
					if _gm: _gm.game_notification.emit("💾 Guardando partida...", "info")
					sm.save_game(sm.QUICKSAVE_SLOT)
					if _gm: _gm.game_notification.emit("✅ Guardado rápido", "success")
			KEY_F9:
				var sm = get_node_or_null("/root/SaveManager")
				if sm: sm.reload_and_load_game(sm.QUICKSAVE_SLOT)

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
	if _dock_panel:
		_dock_panel.hide()
	_panel_visible = false
	_selected_villager = null
	_selected_building = null
	_selected_site = null
	_hide_selection_circle()
	_clear_tracking_threads()

func _show_building_info(building) -> void:
	if building.type == "farm" and building.active:
		_villager_panel.visible = false
		if _dock_panel: _dock_panel.hide()
		_farm_panel.show(building)
		_selected_building = building
		_panel_visible = true
	elif building.type == "dock" and building.active:
		_villager_panel.visible = false
		if _farm_panel: _farm_panel.hide()
		_dock_panel.show(building)
		_selected_building = building
		_panel_visible = true
	else:
		if _farm_panel: _farm_panel.hide()
		if _dock_panel: _dock_panel.hide()
		_panel_helper.show_building_info(building)
		_selected_building = building
	
	var data: Dictionary = building.data
	if data.has("work_radius") and building.active:
		var work_center: Vector3 = building.work_center
		if work_center == Vector3.ZERO:
			work_center = building.position
		var radius: float = data.get("work_radius", 25.0)
		_show_selection_circle(work_center, radius)
		
		var btype: String = building.type
		if btype != "watchtower":
			_add_relocate_button(building)
	else:
		_hide_selection_circle()
	
	_create_tracking_threads(building)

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

## Tinte rojo con material_overlay (una capa encima): no toca los materiales, que
## están compartidos entre edificios. Antes el rojo quedaba pegado en otros edificios.
static var _hover_overlay: StandardMaterial3D = null

func _apply_hover_tint(node: Node3D) -> void:
	if _hover_overlay == null:
		_hover_overlay = StandardMaterial3D.new()
		_hover_overlay.albedo_color = Color(1.0, 0.15, 0.1, 0.35)
		_hover_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hover_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).material_overlay = _hover_overlay
		if child.get_child_count() > 0:
			_apply_hover_tint(child)

func _remove_hover_tint(node: Node3D) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D and (child as GeometryInstance3D).material_overlay == _hover_overlay:
			(child as GeometryInstance3D).material_overlay = null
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

func _create_circle_mesh(radius: float, color: Color) -> MeshInstance3D:
	"""Crear un anillo 3D para mostrar el radio de trabajo."""
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.15
	mesh.outer_radius = radius + 0.15
	mesh.rings = 48
	mesh.ring_segments = 6
	mi.mesh = mesh
	mi.rotation.x = 0
	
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
	
	_villager_panel.visible = false
	_panel_visible = false
	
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
	
	if _relocate_circle and is_instance_valid(_relocate_circle):
		_relocate_circle.queue_free()
		_relocate_circle = null
	
	var data: Dictionary = _relocate_building.data
	var radius: float = data.get("work_radius", 25.0)
	_show_selection_circle(pos, radius)
	
	if _gm:
		_gm.game_notification.emit("✅ Zona de trabajo reubicada", "success")
	
	_relocate_building = {}

const THREAD_SEGMENTS: int = 20
const THREAD_ARC_HEIGHT: float = 3.0

func _create_tracking_threads(building) -> void:
	"""Crear hilos visuales desde el edificio a cada aldeano asignado."""
	_clear_tracking_threads()
	
	var building_pos: Vector3 = building.position
	var btype: String = building.type
	match btype:
		"watchtower": building_pos.y += 4.5
		"barracks": building_pos.y += 3.0
		_: building_pos.y += 2.5
	
	var main = get_node_or_null("/root/Main")
	if not main: return
	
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
	
	var occupants: Array = building.occupants
	var btype_is_housing: bool = building.type in ["camp", "hut", "house", "stone_house"]
	if btype_is_housing:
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
	
	var valid_threads: Array = []
	for t in _tracking_threads:
		var mi: MeshInstance3D = t["mesh"]
		var villager = t["villager"]
		if not is_instance_valid(mi) or not is_instance_valid(villager) or not villager.is_alive:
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
	text += "Recursos: " + str(remaining) + " / " + str(max_cap) + " (" + str(pct) + "%)\n"
	text += "\nConstruye una Mina cerca\npara extraer recursos"
	if _panel_helper and _panel_helper.has_method("show_generic_info"):
		_panel_helper.show_generic_info(text)

func _show_berry_info(info: Dictionary, _world_pos: Vector3) -> void:
	_panel_visible = true
	_villager_panel.visible = true
	var _quality: int = info.get("quality", 1)
	var berries: int = info.get("berries", 0)
	var season_max: int = info.get("season_max", 0)
	var fill: int = info.get("fill_percent", 0)
	var season: String = info.get("season", "")
	var season_yield: int = info.get("season_yield", 0)
	var stars: String = info.get("quality_stars", "⭐")
	
	var text: String = "🫐 Parche de Bayas\n"
	text += stars + "\n\n"
	if season_max <= 0:
		text += "Bayas: 0 / 0 — sin producción ❄️\n"
	else:
		text += "Bayas: " + str(berries) + " / " + str(season_max) + " (" + str(fill) + "%)\n"
	text += "Estación: " + season + " (" + str(season_yield) + "% producción)\n"
	text += "\nConstruye una Choza de Recolector\ncerca para recolectar"
	if _panel_helper and _panel_helper.has_method("show_generic_info"):
		_panel_helper.show_generic_info(text)
