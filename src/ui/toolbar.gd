class_name Toolbar
extends CanvasLayer
## La barra de herramientas (paso 9.2, según la referencia del usuario: docs/referencias/fase9/
## obras_9.2.jpg): botones redondos con su ícono abajo a la derecha, como los de Farthest
## Frontier (el hacha prende Cosechar, los caminos, los oficios), y la barra de construir abajo al
## centro, como Manor Lords (8-dic: sus medallones abren la hoja de cada pestaña; ver la sección del
## menú). Las herramientas siguen siendo HarvestTool, BuildTool…: esto solo las prende.

const ICONS := "res://assets/ui/icons/resources/icon_%s_resource.png"
const BUILDING_ICONS := "res://assets/ui/buildings/%s.png"

const SIZE: float = 66.0
## Qué icono de recurso tiene cada cosa del juego (los íconos son del pipeline viejo)
const ITEM_ICON := {"madera": "wood", "piedra": "stone", "bayas": "berries", "leña": "firewood", "pescado_fresco": "fish", "anguila": "fish", "pescado": "salted_fish", "pescado_seco": "salted_fish", "sal": "salt_sack", "carne": "raw_meat", "carne_ahumada": "smoked_meat", "pescado_ahumado": "smoked_fish", "piel": "hide", "hierbas": "herbs", "abrigo": "leather", "harina": "flour", "pan": "bread", "galleta": "biscuit", "queso": "cheese", "manzanas": "apple", "nabo": "turnip", "habas": "bean_pod", "grano": "grain_sack", "agua": "water", "gavilla": "sheaf", "lino": "flax", "tela": "cloth", "ropa": "clothes", "zapatos": "shoes", "tablones": "planks", "tejas": "tiles", "arcilla": "clay", "carbon": "charcoal", "huevos": "eggs", "leche": "milk", "mineral": "iron_ore", "lingote": "iron_ingot", "arco": "bow", "flechas": "arrows"}

var harvest_tool: HarvestTool = null
var build_tool: BuildTool = null
var _harvest_btn: Button = null
var _menu: Control = null          ## la hoja de la pestaña abierta del menú de construir (la barra de medallones es `_bar`)
var tools: Array = []              ## las herramientas (las pone Main): tocar un medallón las suelta; prendida una, la hoja se cierra
var professions: ProfessionsWindow = null   ## la ventana de oficios (P), paso 9.3
var _jobs_btn: Button = null
var ledger_window: LedgerWindow = null   ## la ventana de cuentas (8-dic): su botón, el libro (lo pone Main antes de setup)
var _ledger_btn: Button = null
var road_tool: RoadTool = null      ## trazar un camino (13a; R)
var _road_btn: Button = null

func setup(p_harvest: HarvestTool, p_build: BuildTool, p_prof: ProfessionsWindow = null, p_road: RoadTool = null) -> void:
	harvest_tool = p_harvest
	build_tool = p_build
	professions = p_prof
	road_tool = p_road
	var n := 1 + (1 if professions else 0) + (1 if road_tool else 0) + (1 if ledger_window else 0)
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
	# Construir ya no es un botón: es la barra de abajo al centro (8-dic, como Manor Lords y la referencia del usuario)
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
	if ledger_window:   # las cuentas de la aldea (8-dic): el libro
		_ledger_btn = round_button("ledger", Color(0.50, 0.22, 0.14), "Cuentas de la aldea (Tab)")
		_ledger_btn.name = "BotonCuentas"
		_ledger_btn.toggled.connect(func(on: bool): if on != ledger_window.open: ledger_window.toggle())
		row.add_child(_ledger_btn)
	_build_menu()

func _process(_d: float) -> void:
	if harvest_tool: _harvest_btn.set_pressed_no_signal(harvest_tool.active)
	if road_tool and _road_btn: _road_btn.set_pressed_no_signal(road_tool.active)
	if professions and _jobs_btn: _jobs_btn.set_pressed_no_signal(professions._panel.visible)
	if ledger_window and _ledger_btn: _ledger_btn.set_pressed_no_signal(ledger_window.open)
	if _menu.visible and tools.any(func(x): return x != null and x.active): close_menu()   # eligió qué construir u otra herramienta: la hoja se cierra, la barra queda
	if _tip and _tip.visible and not _menu.visible: _tip.visible = false
	_lock_t -= _d
	if _menu.visible and _lock_t <= 0.0:   # el candado, al día con la hoja abierta (la última veta que se agota)
		_lock_t = 0.5
		_refresh_locks()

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


# ── El menú de construir, como Manor Lords (8-dic; docs/referencias/menu_construir/menu_construir_1.jpg) ─────────────
# La barra de madera con sus siete medallones, abajo al centro y siempre a la vista (panel 1): es la de construir. Al
# tocar uno se abre arriba la hoja de esa pestaña (panel 3): marco de madera con esquinas de hierro, la viga con el
# nombre y las flechas a la pestaña de al lado, y una tarjeta cuadrada por edificio con su retrato, su nombre y lo que
# pide (panel 4: señalada, el borde dorado; no disponible, oscura con el candado). Al señalar una, la nota al costado con
# lo que hace, lo que pide y lo que avisa (panel 5). Tocar el medallón abierto, Esc o elegir un edificio la cierran.
# `_menu` es la hoja (las sondas la buscan ahí). Las pestañas, las notas y el candado salen de BuildMenu.
const CARD_ICONS := "res://assets/ui/buildings/cards/%s.png"   ## el retrato cuadrado (salmar_iconos.py, grupo tarjetas)

## El retrato cuadrado de una obra o, si todavía no tiene, su medallón (puro; la barra y la ficha del ayuntamiento).
static func card_icon_path(tipo: String) -> String:
	tipo = String(ICON_STAND_IN.get(tipo, tipo))
	var path := CARD_ICONS % tipo
	return path if ResourceLoader.exists(path) else BUILDING_ICONS % tipo

## Edificios que muestran el ícono de otro mientras llega el suyo (10-dic: el lote 12 de Gemini, docs/CONTRATO_GEMINI.md).
const ICON_STAND_IN := {"secadero": "saladero", "nasa": "pescador"}
const CARD := Vector2(118, 164)
const CARD_COLS: int = 4
const CAT_SIZE: float = 62.0

var _bar: PanelContainer = null     ## la barra de los medallones
var _cat_open := "vivienda"
var _cat_btns := {}                 ## pestaña → su medallón
var _cat_grids := {}                ## pestaña → la grilla de sus tarjetas
var _cards := {}                    ## edificio → su tarjeta
var _cat_title: Label = null
var _tip: PanelContainer = null     ## la nota del edificio señalado (panel 5)
var _tip_icon: TextureRect = null
var _tip_name: Label = null
var _tip_text: Label = null
var _tip_warn: Label = null
var _tip_cost: HBoxContainer = null
var _tip_card: Button = null        ## la tarjeta de la nota
var _tip_key: Label = null
var _lock_t := 0.0
var _keys := {}                     ## edificio → su tecla (la dice la nota)

func _build_menu() -> void:
	_bar = PanelContainer.new()
	_bar.name = "BarraConstruir"
	_bar.add_theme_stylebox_override("panel", UIStyle.bar_box())
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_top = -12.0
	_bar.offset_bottom = -12.0
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_bar.add_child(row)
	for c in BuildMenu.CATEGORIES:
		var key := String(c[0])
		var b := _cat_button(key, String(c[1]))
		b.pressed.connect(func():
			if _menu.visible and _cat_open == key:
				close_menu()
				return
			for x in tools:   # con una obra en la mano (u otra herramienta), tocar un medallón la suelta, como Manor Lords (el revisor)
				if x != null and x.active: x.set_active(false)
			show_category(key))
		row.add_child(b)
		_cat_btns[key] = b
	_menu = PanelContainer.new()   # la hoja, con su marco de madera y hierro
	_menu.name = "MenuConstruir"
	_menu.add_theme_stylebox_override("panel", UIStyle.bar_box())
	_menu.anchor_left = 0.5
	_menu.anchor_right = 0.5
	_menu.anchor_top = 1.0
	_menu.anchor_bottom = 1.0
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_menu.offset_bottom = -(CAT_SIZE + 40.0)
	_menu.visible = false
	add_child(_menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)
	var head := PanelContainer.new()   # la viga con el nombre y las flechas
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	box.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	hrow.add_child(_arrow("‹", -1))
	_cat_title = Label.new()
	_cat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cat_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if UIStyle.title_font(): _cat_title.add_theme_font_override("font", UIStyle.title_font())
	_cat_title.add_theme_font_size_override("font_size", 19)
	_cat_title.add_theme_color_override("font_color", UIStyle.GOLD)
	hrow.add_child(_cat_title)
	hrow.add_child(_arrow("›", 1))
	var sheet := PanelContainer.new()
	sheet.name = "Hoja"
	sheet.add_theme_stylebox_override("panel", UIStyle.parchment(-14.0))
	box.add_child(sheet)
	var grids := VBoxContainer.new()
	sheet.add_child(grids)
	var keys := {}
	for o in BuildTool.OPTIONS: keys[String(o[0])] = int(o[2])
	for c in BuildMenu.CATEGORIES:
		var grid := GridContainer.new()
		grid.name = "Pestana_" + String(c[0])
		grid.columns = mini(CARD_COLS, (c[2] as Array).size())
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		grid.visible = false
		grids.add_child(grid)
		_cat_grids[String(c[0])] = grid
		for tipo in c[2]:
			if not keys.has(tipo): continue
			var card := _card(String(tipo), int(keys[tipo]))
			grid.add_child(card)
			_cards[String(tipo)] = card
	_build_tip()
	show_category(_cat_open)
	_menu.visible = false
	_press_cat("")

## Abre la hoja en la pestaña `key`.
func show_category(key: String) -> void:
	if not _cat_grids.has(key): return
	_cat_open = key
	for k in _cat_grids: (_cat_grids[k] as Control).visible = k == key
	_press_cat(key)
	_cat_title.text = BuildMenu.category_name(key)
	_tip.visible = false
	_refresh_locks()
	_menu.visible = true
	_fit_menu()

## La hoja, del tamaño de su pestaña, centrada sobre la barra y creciendo hacia arriba: los bordes en el punto de anclaje
## y que la crezca el contenido (reset_size la crecía hacia abajo, fuera de la pantalla).
func _fit_menu() -> void:
	_menu.offset_left = 0.0
	_menu.offset_right = 0.0
	_menu.offset_top = -(CAT_SIZE + 40.0)
	_menu.offset_bottom = -(CAT_SIZE + 40.0)

## La pestaña de un edificio (las sondas abren la suya antes de buscar su tarjeta).
func show_category_of(tipo: String) -> void:
	show_category(BuildMenu.category_of(tipo))

## El medallón de la pestaña de un edificio (las sondas lo tocan con el mouse).
func cat_button_of(tipo: String) -> Button:
	return _cat_btns.get(BuildMenu.category_of(tipo))

## Cierra la hoja (la barra queda).
func close_menu() -> void:
	_menu.visible = false
	_tip.visible = false
	_press_cat("")

func _press_cat(key: String) -> void:
	for k in _cat_btns: (_cat_btns[k] as Button).set_pressed_no_signal(k == key)

## Las flechas de la viga: la pestaña de al lado.
func _arrow(glyph: String, step: int) -> Button:
	var b := Button.new()
	b.name = "Flecha_%d" % step
	b.text = glyph
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 26)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", UIStyle.GOLD)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.6))
	b.pressed.connect(func():
		var keys: Array = BuildMenu.CATEGORIES.map(func(c): return String(c[0]))
		show_category(keys[posmod(keys.find(_cat_open) + step, keys.size())]))
	return b

## Un medallón de la barra: el aro ya viene en el dibujo; señalado, un filo dorado; el abierto, el resplandor.
func _cat_button(key: String, title: String) -> Button:
	var b := Button.new()
	b.name = "Pestana_" + key
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CAT_SIZE, CAT_SIZE)
	b.tooltip_text = title
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0, 0, 0, 0)
		s.set_corner_radius_all(int(CAT_SIZE / 2))
		var on: bool = state in ["pressed", "hover_pressed"]
		s.set_border_width_all(3 if on else (2 if state == "hover" else 0))
		s.border_color = Color(1.0, 0.80, 0.38) if on else Color(0.93, 0.74, 0.36, 0.7)
		if on:
			s.shadow_color = Color(1.0, 0.72, 0.25, 0.55)
			s.shadow_size = 8
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var tr := TextureRect.new()
	var path := BUILDING_ICONS % ("cat_" + key)
	if ResourceLoader.exists(path): tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(tr)
	return b

## La caja de una tarjeta (panel 4): pergamino claro con canto marrón; señalada, el borde dorado que brilla; no
## disponible, oscura.
static func _card_box(state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.86, 0.69)
	sb.set_corner_radius_all(6)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.55, 0.40, 0.20)
	sb.shadow_color = Color(0.2, 0.12, 0.05, 0.35)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(1, 2)
	if state == "hover":
		sb.bg_color = Color(0.99, 0.92, 0.70)
		sb.border_color = Color(0.98, 0.78, 0.32)
		sb.set_border_width_all(3)
		sb.shadow_color = Color(1.0, 0.75, 0.28, 0.6)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2.ZERO
	elif state == "locked":
		sb.bg_color = Color(0.50, 0.43, 0.33)
		sb.border_color = Color(0.32, 0.24, 0.14)
	return sb

## Una tarjeta (panel 4): el retrato cuadrado, el nombre y lo que pide; la tecla, en el tooltip.
func _card(tipo: String, key: int) -> Button:
	var b := Button.new()
	b.name = "Construir_" + tipo
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = CARD
	b.add_theme_stylebox_override("normal", _card_box("normal"))
	for st in ["hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, _card_box("hover"))
	b.add_theme_stylebox_override("disabled", _card_box("locked"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var col := VBoxContainer.new()
	col.name = "Contenido"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 5
	col.offset_right = -5
	col.offset_top = 5
	col.offset_bottom = -4
	col.add_theme_constant_override("separation", 2)
	b.add_child(col)
	var pic := Control.new()   # el retrato, con el candado encima si no se puede
	pic.custom_minimum_size = Vector2(96, 92)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pic)
	var icon := TextureRect.new()
	var path := card_icon_path(tipo)   # sin retrato todavía: el medallón
	if ResourceLoader.exists(path): icon.texture = load(path)
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(icon)
	var lock := TextureRect.new()
	lock.name = "Candado"
	if ResourceLoader.exists(ICONS % "padlock"): lock.texture = load(ICONS % "padlock")
	lock.set_anchors_preset(Control.PRESET_CENTER)
	lock.custom_minimum_size = Vector2(46, 46)
	lock.offset_left = -23
	lock.offset_top = -23
	lock.offset_right = 23
	lock.offset_bottom = 23
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.visible = false
	pic.add_child(lock)
	var badge := PanelContainer.new()   # el nivel del ayuntamiento que pide (8-dic; panel 10 de docs/referencias/ayuntamiento/ayuntamiento_1.jpg)
	badge.name = "NivelPedido"
	var disc := StyleBoxFlat.new()
	disc.bg_color = Color(0.29, 0.20, 0.12, 0.95)
	disc.border_color = Color(0.86, 0.72, 0.45)
	disc.set_border_width_all(2)
	disc.set_corner_radius_all(14)
	badge.add_theme_stylebox_override("panel", disc)
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -28
	badge.offset_top = -28
	badge.offset_right = 0
	badge.offset_bottom = 0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	var num := Label.new()
	num.name = "Numero"
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.add_theme_font_size_override("font_size", 16)
	num.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78))
	if UIStyle.title_font(): num.add_theme_font_override("font", UIStyle.title_font())
	badge.add_child(num)
	pic.add_child(badge)
	var name := Label.new()
	name.text = _title(tipo)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(CARD.x - 12, 0)
	name.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): name.add_theme_font_override("font", UIStyle.title_font())
	name.add_theme_font_size_override("font_size", 12)
	name.add_theme_color_override("font_color", UIStyle.INK)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(name)
	var cost := UIStyle.amount_row(cost_items(tipo), 18, 13)
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in cost.get_children():
		if c is Control: (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		for l in c.get_children():
			if l is Label: l.add_theme_color_override("font_color", UIStyle.INK)
			if l is Control: (l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(cost)
	if key != KEY_NONE: _keys[tipo] = key   # la tecla la dice la nota (el tooltip del sistema se le encimaba: el revisor)
	b.mouse_entered.connect(func(): _show_tip(tipo, b))
	b.mouse_exited.connect(func(): if _tip_card == b: _tip.visible = false)
	b.pressed.connect(func():
		build_tool.set_active(true, tipo)
		close_menu())
	return b

static func _title(tipo: String) -> String:
	var nombre := String(Sites.BUILDINGS[tipo].nombre)
	return nombre.left(1).to_upper() + nombre.substr(1)   # "Cabaña del leñador", no "Cabaña Del Leñador"

## Las tarjetas de lo que no se puede construir (la mina sin hierro): oscuras, con el candado y sin poder tocarse; la
## nota dice por qué.
func _refresh_locks() -> void:
	var sites = build_tool.sites if build_tool else null
	for tipo in _cards:
		var why := BuildMenu.locked_why(String(tipo), sites)
		var b: Button = _cards[tipo]
		b.disabled = why != ""
		(b.find_child("Candado", true, false) as Control).visible = why != ""
		var need := TownHall.level_needed(String(tipo))
		var by_level: bool = why != "" and sites != null and not sites.unlock_all and need > sites.town_level()
		var badge := b.find_child("NivelPedido", true, false) as Control
		badge.visible = by_level
		if by_level: (badge.get_node("Numero") as Label).text = str(need)
		b.modulate = Color(0.85, 0.82, 0.78) if why != "" else Color.WHITE

## La nota (panel 5): al costado de la tarjeta señalada, el retrato, el nombre, lo que hace, lo que avisa y lo que pide.
func _build_tip() -> void:
	_tip = PanelContainer.new()
	_tip.name = "Nota"
	_tip.top_level = true
	_tip.add_theme_stylebox_override("panel", UIStyle.parchment(-14.0))
	_tip.visible = false
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(_tip)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(240, 0)
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	_tip_icon = TextureRect.new()
	_tip_icon.custom_minimum_size = Vector2(56, 56)
	_tip_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tip_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_tip_icon)
	_tip_name = Label.new()
	_tip_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_name.custom_minimum_size = Vector2(170, 0)
	_tip_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if UIStyle.title_font(): _tip_name.add_theme_font_override("font", UIStyle.title_font())
	_tip_name.add_theme_font_size_override("font_size", 16)
	_tip_name.add_theme_color_override("font_color", UIStyle.INK)
	row.add_child(_tip_name)
	_tip_text = Label.new()
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_text.custom_minimum_size = Vector2(240, 0)
	_tip_text.add_theme_font_size_override("font_size", 13)
	_tip_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	col.add_child(_tip_text)
	_tip_warn = Label.new()
	_tip_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_warn.custom_minimum_size = Vector2(240, 0)
	_tip_warn.add_theme_font_size_override("font_size", 13)
	_tip_warn.add_theme_color_override("font_color", UIStyle.INK_RED)
	col.add_child(_tip_warn)
	_tip_cost = HBoxContainer.new()
	col.add_child(_tip_cost)
	_tip_key = Label.new()
	_tip_key.add_theme_font_size_override("font_size", 12)
	_tip_key.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	col.add_child(_tip_key)
	for c in _tip.find_children("*", "Control", true, false): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE   # la nota no se queda con el mouse

func _show_tip(tipo: String, card: Button) -> void:
	_tip_card = card
	var path := card_icon_path(tipo)
	_tip_icon.texture = load(path) if ResourceLoader.exists(path) else null
	_tip_name.text = _title(tipo)
	_tip_text.text = BuildMenu.blurb(tipo)
	_tip_key.text = "Tecla %s" % OS.get_keycode_string(_keys[tipo]) if _keys.has(tipo) else ""
	_tip_key.visible = _keys.has(tipo)
	_refresh_locks()
	var sites = build_tool.sites if build_tool else null
	var warn := BuildMenu.locked_why(tipo, sites)
	if warn == "": warn = BuildMenu.waits_for(tipo, sites, Game.stocks)
	_tip_warn.text = warn
	_tip_warn.visible = warn != ""
	for c in _tip_cost.get_children(): c.queue_free()
	var cost := UIStyle.amount_row(cost_items(tipo), 18, 13)
	for c in cost.get_children():
		for l in c.get_children():
			if l is Label: l.add_theme_color_override("font_color", UIStyle.INK)
	for c in cost.find_children("*", "Control", true, false): (c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_cost.add_child(cost)
	_tip.visible = true
	_tip.reset_size()
	# Al costado de la HOJA (a la derecha; si no entra, a la izquierda), a la altura de la tarjeta: no tapa a las vecinas
	# (el revisor). Abajo, sin pisar la barra.
	var r: Rect2 = card.get_global_rect()
	var sheet: Rect2 = _menu.get_global_rect()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var w: float = maxf(_tip.size.x, 240.0)
	var x := sheet.end.x + 8.0 if sheet.end.x + 8.0 + w < vp.x - 8.0 else sheet.position.x - 8.0 - w
	var y := minf(r.position.y, _bar.get_global_rect().position.y - _tip.size.y - 6.0)
	_tip.global_position = Vector2(x, maxf(y, 8.0))
