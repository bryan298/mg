class_name Toolbar
extends CanvasLayer
## La barra de herramientas (paso 9.2, según la referencia del usuario: docs/referencias/fase9/
## obras_9.2.jpg): botones redondos con su ícono abajo a la derecha, como los de Farthest
## Frontier. El hacha (verde) prende Cosechar; el mazo abre el menú de construir: una hoja de
## pergamino con cada edificio (su medallón, su nombre, lo que pide y su tecla). Las
## herramientas siguen siendo HarvestTool y BuildTool: esto solo las prende.

const ICONS := "res://assets/ui/icons/resources/icon_%s_resource.png"
const BUILDING_ICONS := "res://assets/ui/buildings/%s.png"

const SIZE: float = 66.0
## Qué icono de recurso tiene cada cosa del juego (los íconos son del pipeline viejo)
const ITEM_ICON := {"madera": "wood", "piedra": "stone", "bayas": "berries", "leña": "firewood", "pescado_fresco": "fish", "sal": "salt_sack", "carne": "raw_meat", "piel": "hide", "hierbas": "herbs", "abrigo": "leather", "harina": "flour", "pan": "bread", "tela": "cloth", "ropa": "clothes", "zapatos": "shoes", "tablones": "planks", "tejas": "tiles", "arcilla": "clay"}

var harvest_tool: HarvestTool = null
var build_tool: BuildTool = null
var _harvest_btn: Button = null
var _build_btn: Button = null
var _menu: PanelContainer = null
var professions: ProfessionsWindow = null   ## la ventana de oficios (P), paso 9.3
var _jobs_btn: Button = null
var road_tool: RoadTool = null      ## trazar un camino (13a; R)
var _road_btn: Button = null

func setup(p_harvest: HarvestTool, p_build: BuildTool, p_prof: ProfessionsWindow = null, p_road: RoadTool = null) -> void:
	harvest_tool = p_harvest
	build_tool = p_build
	professions = p_prof
	road_tool = p_road
	var n := 2 + (1 if professions else 0) + (1 if road_tool else 0)
	layer = 42
	var row := HBoxContainer.new()
	row.name = "Herramientas"
	row.add_theme_constant_override("separation", 12)
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -(SIZE * n + 12 * (n - 1) + 20)
	row.offset_right = -20.0
	row.offset_top = -(SIZE + 20)
	row.offset_bottom = -20.0
	add_child(row)
	_build_btn = round_button("hammer", Color(0.42, 0.40, 0.37), "Construir")
	_build_btn.toggled.connect(func(on: bool): _menu.visible = on)
	row.add_child(_build_btn)
	_harvest_btn = round_button("axe", Color(0.24, 0.48, 0.22), "Cosechar (H)")
	_harvest_btn.toggled.connect(func(on: bool): if on != harvest_tool.active: harvest_tool.set_active(on))
	row.add_child(_harvest_btn)
	if road_tool:   # trazar caminos (13a), entre el hacha y la bolsa
		_road_btn = round_button("road_tool", Color(0.50, 0.38, 0.22), "Caminos (R)")
		_road_btn.toggled.connect(func(on: bool): if on != road_tool.active: road_tool.set_active(on))
		row.add_child(_road_btn)
	if professions:
		_jobs_btn = round_button("sack", Color(0.45, 0.34, 0.20), "Oficios (P)")
		_jobs_btn.toggled.connect(func(on: bool): if on != professions._panel.visible: professions.toggle())
		row.add_child(_jobs_btn)
	_build_menu()

func _process(_d: float) -> void:
	if harvest_tool: _harvest_btn.set_pressed_no_signal(harvest_tool.active)
	if road_tool and _road_btn: _road_btn.set_pressed_no_signal(road_tool.active)
	if professions and _jobs_btn: _jobs_btn.set_pressed_no_signal(professions._panel.visible)
	if build_tool and build_tool.active and _menu.visible:
		_menu.visible = false
		_build_btn.set_pressed_no_signal(false)

## Un botón redondo con un ícono adentro y el aro de madera oscura; apretado, el aro dorado.
static func round_button(icon: String, fill: Color, tip: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(SIZE, SIZE)
	b.tooltip_text = tip
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		var on: bool = state in ["pressed", "hover_pressed"]
		s.bg_color = fill.lightened(0.12 if state == "hover" or on else 0.0)
		s.set_corner_radius_all(int(SIZE / 2))
		s.set_border_width_all(4)
		s.border_color = Color(0.93, 0.74, 0.36) if on else Color(0.20, 0.13, 0.07)
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tr := TextureRect.new()
	var path := ICONS % icon
	if ResourceLoader.exists(path): tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 5
	tr.offset_top = 5
	tr.offset_right = -5
	tr.offset_bottom = -5
	tr.self_modulate = Color(1.25, 1.2, 1.12)   # los íconos vienen con el sepia del pipeline: un poco más de luz sobre el botón
	b.add_child(tr)
	return b

## Lo que pide un edificio, con los íconos del juego: [[icono, "6"], …].
static func cost_items(tipo: String) -> Array:
	var out: Array = []
	for k in Sites.BUILDINGS[tipo].pide:
		out.append([ITEM_ICON.get(k, k), str(Sites.BUILDINGS[tipo].pide[k])])
	return out

func _build_menu() -> void:
	_menu = PanelContainer.new()
	_menu.name = "MenuConstruir"
	_menu.add_theme_stylebox_override("panel", UIStyle.parchment(2.0))
	_menu.anchor_left = 1.0
	_menu.anchor_right = 1.0
	_menu.anchor_top = 1.0
	_menu.anchor_bottom = 1.0
	_menu.offset_right = -20.0
	_menu.offset_bottom = -(SIZE + 32)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu.visible = false
	add_child(_menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)
	var t := Label.new()
	t.text = "Construir"
	if UIStyle.title_font(): t.add_theme_font_override("font", UIStyle.title_font())
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", UIStyle.INK)
	box.add_child(t)
	# En dos columnas: con la granja (la siembra) eran 11 de 78 px y en una pantalla de 900 px el menú
	# se salía por arriba (lo encontró sonda_choza: la entrada de la choza quedaba afuera). Con los del
	# paso 12 son 19 y en dos columnas volvía a salirse: en tres pasa de 10 filas a 7
	var grid := GridContainer.new()
	grid.columns = 2 if BuildTool.OPTIONS.size() <= 14 else (3 if BuildTool.OPTIONS.size() <= 21 else 4)   # con los talleres (5.23) son 28: en cuatro, 7 filas
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for o in BuildTool.OPTIONS:
		var tipo: String = o[0]
		var b := Button.new()
		b.name = "Construir_" + tipo
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(330, 72)   # los nombres largos ("Choza de la recolectora") entran enteros
		UIStyle.style_button(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.add_theme_constant_override("separation", 10)
		b.add_child(row)
		var icon := TextureRect.new()
		var path := BUILDING_ICONS % tipo
		if ResourceLoader.exists(path): icon.texture = load(path)
		icon.custom_minimum_size = Vector2(60, 60)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(col)
		var name := Label.new()
		var nombre := String(Sites.BUILDINGS[tipo].nombre)
		name.text = nombre.left(1).to_upper() + nombre.substr(1)   # "Cabaña del leñador", no "Cabaña Del Leñador"
		if UIStyle.title_font(): name.add_theme_font_override("font", UIStyle.title_font())
		name.add_theme_font_size_override("font_size", 16)
		name.add_theme_color_override("font_color", UIStyle.GOLD)
		col.add_child(name)
		var cost := HBoxContainer.new()   # lo que cuesta y, al costado, su tecla
		cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost.add_theme_constant_override("separation", 14)
		cost.add_child(UIStyle.amount_row(cost_items(tipo), 20, 14))
		var key := Label.new()
		key.text = "tecla %s" % OS.get_keycode_string(o[2])
		key.add_theme_font_size_override("font_size", 13)
		key.add_theme_color_override("font_color", Color(0.80, 0.70, 0.50))
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cost.add_child(key)
		col.add_child(cost)
		b.pressed.connect(func():
			build_tool.set_active(true, tipo)
			_menu.visible = false
			_build_btn.set_pressed_no_signal(false))
		grid.add_child(b)
