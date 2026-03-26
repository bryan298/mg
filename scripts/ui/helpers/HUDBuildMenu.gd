class_name HUDBuildMenu
extends RefCounted

var _hud: CanvasLayer = null

var _build_icons_hbox: HBoxContainer = null
var _build_tooltip: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_desc: Label = null
var _tooltip_cost_hbox: HBoxContainer = null
var _tooltip_build_btn: Button = null

var _hovered_building: String = ""
var _active_category: String = ""
var _category_tray: PanelContainer = null
var _category_tray_hbox: HBoxContainer = null
var _category_buttons: Dictionary = {}

var _build_btn_style: StyleBoxFlat = null
var _build_btn_hover_style: StyleBoxFlat = null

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
	"smokehouse": "Ahumadero. Ahuma carne cruda con carbón (🥩×2 + 🛢×1 → 🥓×2). Máx 2.",
	"blacksmith": "Herrería. Forja herramientas (🔩×2 + 🛢×1 → 🔧×1). Máx 2.",
	"barracks": "Cuartel militar. Permite reclutar hasta 6 milicianos.",
	"watchtower": "Torre de vigilancia. Detección 25u. Activa guardia nocturna.",
	"palisade": "Empalizada defensiva (80 HP). Los bandidos deben destruirla.",
	"palisade_gate": "Puerta de empalizada (60 HP). Se abre/cierra automáticamente con la alarma.",
	"road": "Camino de madera. Marca inicio y fin. Costo según distancia.",
	"mill": "Molino. Muele grano de trigo en harina (🌾×3 → 🫗×2). Máx 2 trabajadores.",
	"bakery": "Panadería. Hornea pan con harina (🫗×2 → 🍞×3). Máx 2 trabajadores.",
	"tannery": "Curtiembre. Curte pieles en cuero (🐾×2 → 🧶×1). Máx 2 trabajadores.",
}

func _init(hud: CanvasLayer) -> void:
	_hud = hud
	_build_icons_hbox = _hud.get_node("BuildPanel/BPVBox/BuildIconsHBox")
	_build_tooltip = _hud.get_node("BuildTooltip")
	_tooltip_title = _hud.get_node("BuildTooltip/TooltipVBox/BuildTitle")
	_tooltip_desc = _hud.get_node("BuildTooltip/TooltipVBox/BuildDesc")
	_tooltip_cost_hbox = _hud.get_node("BuildTooltip/TooltipVBox/CostHBox")
	_tooltip_build_btn = _hud.get_node("BuildTooltip/TooltipVBox/BuildButton")
	
	_tooltip_build_btn.pressed.connect(func(): if _hovered_building != "": _on_build_pressed(_hovered_building))
	
	_build_construction_buttons()

func _build_construction_buttons() -> void:
	var categories: Array = [
		{"id": "housing", "icon": "🏠", "name": "Vivienda", "types": ["hut", "house", "stone_house"]},
		{"id": "resources", "icon": "⛏️", "name": "Recursos", "types": ["lumberjack", "miner_hut", "forager", "well"]},
		{"id": "storage", "icon": "📦", "name": "Almacén", "types": ["storehouse", "granary"]},
		{"id": "production", "icon": "🌾", "name": "Producción", "types": ["farm", "sawmill", "charcoal_kiln", "smokehouse", "mill", "bakery", "smelter", "blacksmith", "tannery"]},
		{"id": "defense", "icon": "⚔️", "name": "Defensa", "types": ["barracks", "watchtower", "palisade", "palisade_gate"]},
		{"id": "infra", "icon": "🛤️", "name": "Vías", "types": ["road"]},
	]
	
	for cat in categories:
		var btn := Button.new()
		btn.text = cat["icon"]
		btn.tooltip_text = cat["name"]
		btn.custom_minimum_size = Vector2(50, 50)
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
	
	_category_tray_hbox = HBoxContainer.new()
	_category_tray_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_category_tray_hbox.add_theme_constant_override("separation", 10)
	_category_tray.add_child(_category_tray_hbox)
	
	_hud.add_child(_category_tray)
	_category_tray.z_index = 5

func _on_category_pressed(cat_id: String, types: Array) -> void:
	if _active_category == cat_id:
		_category_tray.visible = false
		_active_category = ""
		_build_tooltip.visible = false
		return
	
	_active_category = cat_id
	_build_tooltip.visible = false
	
	for child in _category_tray_hbox.get_children():
		child.queue_free()
	
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	for btype in types:
		var data: Dictionary = BD.get_building(btype)
		if data.is_empty(): continue
		
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(72, 72)
		card.add_theme_stylebox_override("panel", _hud._card_style_normal.duplicate())
		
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
	
	var tray_width: float = types.size() * 82.0 + 24.0
	_category_tray.offset_left = -tray_width * 0.5
	_category_tray.offset_right = tray_width * 0.5
	
	_category_tray.visible = true

func _on_build_hover(btype: String, card: PanelContainer) -> void:
	_hovered_building = btype
	var BD = preload("res://scripts/buildings/BuildingData3D.gd")
	var data: Dictionary = BD.get_building(btype)
	
	card.add_theme_stylebox_override("panel", _hud._card_style_hover)
	
	_tooltip_title.text = data.get("name", btype)
	_tooltip_desc.text = _build_descriptions.get(btype, "")
	
	for child in _tooltip_cost_hbox.get_children():
		child.queue_free()
	
	var cost: Dictionary = data.get("cost", {})
	if cost.is_empty() and btype == "road":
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
	card.add_theme_stylebox_override("panel", _hud._card_style_normal)
	_build_tooltip.visible = false

func _on_build_pressed(btype: String) -> void:
	"""Iniciar modo de colocación estilo Manor Lords."""
	_build_tooltip.visible = false
	if _category_tray:
		_category_tray.visible = false
	_active_category = ""
	
	if btype == "house":
		var plot_placer = _hud.get_tree().root.get_node_or_null("Main/PlotPlacement")
		if not plot_placer: return
		
		@warning_ignore("confusable_local_declaration")
		var placer = _hud.get_tree().root.get_node_or_null("Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		plot_placer.start_plot_placement()
		if not plot_placer.plot_confirmed.is_connected(_hud._on_plot_done):
			plot_placer.plot_confirmed.connect(_hud._on_plot_done)
		if not plot_placer.plot_cancelled.is_connected(_hud._on_placement_cancelled):
			plot_placer.plot_cancelled.connect(_hud._on_placement_cancelled)
		return
	
	if btype == "road":
		var road_placer = _hud.get_tree().root.get_node_or_null("Main/RoadPlacement")
		if not road_placer: return
		
		@warning_ignore("confusable_local_declaration")
		var placer = _hud.get_tree().root.get_node_or_null("Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		road_placer.start_road_placement()
		if not road_placer.road_confirmed.is_connected(_hud._on_road_done):
			road_placer.road_confirmed.connect(_hud._on_road_done)
		if not road_placer.road_cancelled.is_connected(_hud._on_placement_cancelled):
			road_placer.road_cancelled.connect(_hud._on_placement_cancelled)
		return
	
	if btype == "palisade":
		var palisade_placer = _hud.get_tree().root.get_node_or_null("Main/PalisadePlacement")
		if not palisade_placer: return
		
		@warning_ignore("confusable_local_declaration")
		var placer = _hud.get_tree().root.get_node_or_null("Main/BuildPlacement")
		if placer and placer.is_placing:
			placer.cancel_placement()
		
		palisade_placer.start_palisade_placement()
		if not palisade_placer.palisade_confirmed.is_connected(_hud._on_palisade_done):
			palisade_placer.palisade_confirmed.connect(_hud._on_palisade_done)
		if not palisade_placer.palisade_cancelled.is_connected(_hud._on_placement_cancelled):
			palisade_placer.palisade_cancelled.connect(_hud._on_placement_cancelled)
		return
	
	var placer = _hud.get_tree().root.get_node_or_null("Main/BuildPlacement")
	if not placer: return
	
	placer.start_placement(btype)
	
	if not placer.placement_confirmed.is_connected(_hud._on_placement_done):
		placer.placement_confirmed.connect(_hud._on_placement_done)
	if not placer.placement_cancelled.is_connected(_hud._on_placement_cancelled):
		placer.placement_cancelled.connect(_hud._on_placement_cancelled)

func hide_panels() -> void:
	if _category_tray:
		_category_tray.visible = false
	_build_tooltip.visible = false
	_active_category = ""
