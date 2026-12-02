class_name HUDDockPanel
extends RefCounted
## Panel del Muelle (Astillero) para el HUD.
## Sigue exactamente el patrón de HUDFarmPanel:
##   - show(building) → abre el panel
##   - hide()         → cierra
##   - refresh()      → actualiza sin redibujar
## Se instancia en HUD3D._ready() y se muestra cuando building.type == "dock".

# ── Referencias ────────────────────────────────────────────────────────────────
var h: Variant          ## Referencia al HUD3D (mismo patrón que HUDFarmPanel)
var _panel: PanelContainer = null
var _building = null    ## BuildingInstance del muelle activo
var _boat_mgr: Node = null

# ── Pestaña activa ─────────────────────────────────────────────────────────────
enum Tab { SHIPYARD, MY_BOATS, ISLANDS, LIVESTOCK }
var _active_tab: Tab = Tab.SHIPYARD

# ── Nodos internos de la UI ───────────────────────────────────────────────────
var _title_lbl: Label = null
var _tab_btns: Array[Button] = []
var _content_stack: Array[Control] = []   ## [shipyard_container, boats_container, islands_container]

# ── Pestaña Astillero ──────────────────────────────────────────────────────────
var _queue_container: VBoxContainer = null
var _materials_box: VBoxContainer = null
var _cost_merchant: VBoxContainer = null
var _cost_warship: VBoxContainer = null
var _btn_order_merchant: Button = null
var _btn_order_warship: Button = null

# ── Pestaña Mis Barcos ─────────────────────────────────────────────────────────
var _boats_container: VBoxContainer = null
var _selected_boat_card: HBoxContainer = null

# ── Pestaña Islas ──────────────────────────────────────────────────────────────
var _islands_container: VBoxContainer = null
## Venta abierta: la isla a la que se le vende y lo que se va a cargar (res → cantidad)
var _selling_island: int = -1
var _sell_cargo: Dictionary = {}

# ── Colores del tema ───────────────────────────────────────────────────────────
const C_GOLD  := Color(0.95, 0.82, 0.38)
const C_DIM   := Color(0.65, 0.60, 0.45)
const C_GREEN := Color(0.45, 0.90, 0.50)
const C_RED   := Color(1.00, 0.42, 0.38)
const C_BLUE  := Color(0.38, 0.72, 1.00)
const C_BG    := Color(0.05, 0.05, 0.06, 0.95)
const C_BORDER:= Color(0.38, 0.55, 0.75, 0.80)

func _init(hud) -> void:
	h = hud

# ── Ayudante para obtener BoatManager via Services ────────────────────────────
func _get_boat_manager() -> Node:
	if _boat_mgr and is_instance_valid(_boat_mgr):
		return _boat_mgr
	var svc = h.get_node_or_null("/root/Services") if h else null
	if svc and "boat_manager" in svc:
		_boat_mgr = svc.boat_manager
	else:
		_boat_mgr = h.get_node_or_null("/root/Main/BoatManager") if h else null
	return _boat_mgr

# ── API pública ────────────────────────────────────────────────────────────────

func show(building) -> void:
	_building = building
	if not _panel:
		_build_panel()
	# Las islas cambian solas (IA diaria, combate, incursiones): el panel abierto se
	# rehace cuando una cambia, no solo al abrirlo.
	var bm := _get_boat_manager()
	if bm and bm.has_signal("island_state_changed") and not bm.island_state_changed.is_connected(_on_island_changed):
		bm.island_state_changed.connect(_on_island_changed)
	_active_tab = Tab.SHIPYARD
	_switch_tab(Tab.SHIPYARD)
	_refresh()
	_panel.visible = true

func _on_island_changed(_id: int) -> void:
	if is_visible() and _active_tab == Tab.ISLANDS:
		_refresh()

func hide() -> void:
	if _panel:
		_panel.visible = false
	_building = null

func is_visible() -> bool:
	return _panel != null and _panel.visible

func refresh() -> void:
	if not is_visible() or not _building:
		return
	_refresh()

# ── Construcción del panel (lazy) ──────────────────────────────────────────────

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "DockPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_panel.offset_left  = -420
	_panel.offset_right = -10
	_panel.offset_top   = -270
	_panel.offset_bottom = 270
	_panel.z_index = 10

	_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(2))

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(root_vbox)

	# ── Header ──────────────────────────────────────────────────────────────
	var header_hbox := HBoxContainer.new()
	root_vbox.add_child(header_hbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Muelle y astillero"
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
	var tf := UIStyle.title_font()
	if tf: _title_lbl.add_theme_font_override("font", tf)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(_title_lbl)

	var close_btn := _make_close_button()
	close_btn.pressed.connect(func(): hide(); h._panel_visible = false; h._selected_building = null)
	header_hbox.add_child(close_btn)

	root_vbox.add_child(_make_separator())

	# ── Pestañas ────────────────────────────────────────────────────────────
	var tab_hbox := HBoxContainer.new()
	tab_hbox.add_theme_constant_override("separation", 4)
	root_vbox.add_child(tab_hbox)

	var tab_defs: Array[Dictionary] = [
		{"name": "Astillero", "tab": Tab.SHIPYARD},
		{"name": "Barcos", "tab": Tab.MY_BOATS},
		{"name": "Islas", "tab": Tab.ISLANDS},
		{"name": "Ganado", "tab": Tab.LIVESTOCK},
	]
	for td in tab_defs:
		var tb := _make_tab_button(td["name"])
		tb.pressed.connect(_switch_tab.bind(td["tab"]))
		tab_hbox.add_child(tb)
		_tab_btns.append(tb)

	root_vbox.add_child(_make_separator())

	# ── Contenido por pestaña ───────────────────────────────────────────────
	var shipyard_panel := _build_shipyard_tab()
	root_vbox.add_child(shipyard_panel)
	_content_stack.append(shipyard_panel)

	var boats_panel := _build_my_boats_tab()
	root_vbox.add_child(boats_panel)
	_content_stack.append(boats_panel)

	var islands_panel := _build_islands_tab()
	root_vbox.add_child(islands_panel)
	_content_stack.append(islands_panel)

	var livestock_panel := _build_livestock_tab()
	root_vbox.add_child(livestock_panel)
	_content_stack.append(livestock_panel)

	h.add_child(_panel)
	_panel.visible = false

# ── Pestaña 1 — Astillero ──────────────────────────────────────────────────────

func _build_shipyard_tab() -> Control:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL

	vbox.add_child(_section("Barcos en obra (hasta 3)"))
	_queue_container = VBoxContainer.new()
	_queue_container.add_theme_constant_override("separation", 4)
	vbox.add_child(_queue_container)

	vbox.add_child(_make_separator())

	# Lo que hay en el muelle: de acá salen los materiales de los barcos.
	vbox.add_child(_section("Materiales en el muelle"))
	_materials_box = VBoxContainer.new()
	vbox.add_child(_materials_box)

	vbox.add_child(_make_separator())

	vbox.add_child(_section("Encargar un barco"))
	# Cada barco con su costo debajo, leído del catálogo (antes el costo era un texto
	# escrito a mano al pie, que podía no coincidir con lo que de verdad se cobra).
	_btn_order_merchant = _make_order_button("Barco mercante",
		String(BoatCatalog.get_boat("merchant_boat").get("description", "")),
		Color(0.12, 0.25, 0.40), Color(0.28, 0.55, 0.80))
	_btn_order_merchant.icon = load("res://assets/ui/icons/boats/icon_merchant_boat.png") if ResourceLoader.exists("res://assets/ui/icons/boats/icon_merchant_boat.png") else null
	_btn_order_merchant.add_theme_constant_override("icon_max_width", 40)
	_btn_order_merchant.pressed.connect(_on_order_merchant)
	vbox.add_child(_btn_order_merchant)
	_cost_merchant = VBoxContainer.new()
	vbox.add_child(_cost_merchant)

	_btn_order_warship = _make_order_button("Barco de guerra",
		String(BoatCatalog.get_boat("warship").get("description", "Conquistar islas enemigas con cañones.")),
		Color(0.28, 0.08, 0.06), Color(0.70, 0.22, 0.18))
	_btn_order_warship.icon = load("res://assets/ui/icons/boats/icon_warship.png") if ResourceLoader.exists("res://assets/ui/icons/boats/icon_warship.png") else null
	_btn_order_warship.add_theme_constant_override("icon_max_width", 40)
	_btn_order_warship.pressed.connect(_on_order_warship)
	vbox.add_child(_btn_order_warship)
	_cost_warship = VBoxContainer.new()
	vbox.add_child(_cost_warship)

	vbox.add_child(_make_separator())
	# Salmar: mandar un barco de guerra a cañonear el campamento de bandidos más cercano.
	var btn_camp := _make_order_button(
		"Cañonear el campamento de los Saqueadores",
		"Un barco de guerra libre cañonea el campamento de los Saqueadores más cercano (dos viajes lo destruyen).",
		Color(0.30, 0.10, 0.04), Color(0.85, 0.40, 0.15))
	btn_camp.pressed.connect(_on_attack_camp)
	vbox.add_child(btn_camp)

	return vbox

## Encabezado chico de un grupo, en Cinzel (como en el menú de pausa).
func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	var f := UIStyle.title_font()
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.78, 0.63, 0.38))
	return l

## Costo de un barco con los íconos pintados y el tiempo de obra; en rojo lo que
## falta en el muelle (los materiales salen de ahí, no del almacén).
func _fill_boat_cost(box: VBoxContainer, boat_type: String) -> void:
	for c in box.get_children(): c.queue_free()
	var info: Dictionary = BoatCatalog.get_boat(boat_type)
	var items: Array = []
	var cost: Dictionary = info.get("cost", {})
	for res in cost:
		var have: int = int(_building.stored.get(res, 0)) if _building else 0
		items.append([res, str(cost[res]), have >= int(cost[res])])
	var row := UIStyle.amount_row(items, 18, 12)
	var t := Label.new()
	t.text = "·  %d min de obra" % int(round(float(info.get("build_time", 120.0)) / 60.0))
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", C_DIM)
	row.add_child(t)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)

# ── Pestaña 2 — Mis Barcos ────────────────────────────────────────────────────

func _build_my_boats_tab() -> Control:
	var scroll := ScrollContainer.new()
	UIStyle.style_scroll(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 200

	_boats_container = VBoxContainer.new()
	_boats_container.add_theme_constant_override("separation", 6)
	_boats_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_boats_container)

	return scroll

# ── Pestaña 3 — Islas ─────────────────────────────────────────────────────────

func _build_islands_tab() -> Control:
	var scroll := ScrollContainer.new()
	UIStyle.style_scroll(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 200

	_islands_container = VBoxContainer.new()
	_islands_container.add_theme_constant_override("separation", 8)
	_islands_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_islands_container)

	return scroll

# ── Pestaña 4 — Ganado (Livestock) ────────────────────────────────────────────
# Como en Manor Lords y Farthest Frontier: se compra con oro y llega en barco, siempre
# que haya dónde tenerlo (granja, casas, cuartel, leñador).

var _livestock_container: VBoxContainer = null

func _build_livestock_tab() -> Control:
	var scroll := ScrollContainer.new()
	UIStyle.style_scroll(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 200
	_livestock_container = VBoxContainer.new()
	_livestock_container.add_theme_constant_override("separation", 6)
	_livestock_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_livestock_container)
	return scroll

func _refresh_livestock() -> void:
	if _livestock_container == null: return
	for c in _livestock_container.get_children(): c.queue_free()
	var fa: FarmAnimals = FarmAnimals.current
	if fa == null: return
	var gm = h.get_node_or_null("/root/GameManager3D")
	var gold: int = int(gm.resources.get("gold", 0)) if gm else 0
	var intro := Label.new()
	intro.text = "Los animales llegan en barco a los %d días y se pagan con oro (hay %d). Primero, dónde tenerlos." % [Livestock.ARRIVAL_DAYS, gold]
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_color_override("font_color", C_PARCH)
	intro.add_theme_font_size_override("font_size", 12)
	_livestock_container.add_child(intro)
	var cap := fa.capacity()
	var vis := Livestock.shown(fa.owned, cap)
	var pend := Livestock.pending(fa.orders, fa.today())
	for sp in Livestock.BUYABLE:
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		var row := HBoxContainer.new()
		var name_lbl := Label.new()
		var txt := "%s %s   %d / %d" % [Livestock.ICONS[sp], Livestock.NAMES[sp], int(vis.get(sp, 0)), int(cap.get(sp, 0))]
		if int(pend.get(sp, 0)) > 0: txt += "   (+%d en camino)" % int(pend[sp])
		name_lbl.text = txt
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
		row.add_child(name_lbl)
		var btn := _make_action_button("Comprar · %d oro" % int(Livestock.PRICE[sp]), C_BG, C_BORDER)
		var why := fa.why_not(sp)
		btn.disabled = why != ""
		btn.tooltip_text = why if why != "" else Livestock.USE[sp]
		btn.pressed.connect(func():
			var r := fa.buy(sp)
			if r != "" and gm: gm.game_notification.emit(r, "warning")
			_refresh_livestock())
		row.add_child(btn)
		card.add_child(row)
		var use_lbl := Label.new()
		use_lbl.text = Livestock.USE[sp] if why == "" else why
		use_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		use_lbl.add_theme_font_size_override("font_size", 11)
		use_lbl.add_theme_color_override("font_color", C_DIM if why == "" else C_RED)
		card.add_child(use_lbl)
		_livestock_container.add_child(card)
		_livestock_container.add_child(_make_separator())

# ── Actualización de contenido ─────────────────────────────────────────────────

func _refresh() -> void:
	match _active_tab:
		Tab.SHIPYARD: _refresh_shipyard()
		Tab.MY_BOATS: _refresh_my_boats()
		Tab.ISLANDS:  _refresh_islands()
		Tab.LIVESTOCK: _refresh_livestock()

func _refresh_shipyard() -> void:
	if not _building or not _queue_container:
		return

	var bm := _get_boat_manager()
	var queue: ShipyardQueue = bm.get_queue_for_dock(_building) if bm else null

	# ── Cola de construcción ──────────────────────────────────────────────
	for child in _queue_container.get_children():
		child.queue_free()

	if queue:
		var queue_info: Array[Dictionary] = queue.get_queue_info()
		if queue_info.is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "No hay barcos en obra."
			empty_lbl.add_theme_font_size_override("font_size", 11)
			empty_lbl.add_theme_color_override("font_color", C_DIM)
			_queue_container.add_child(empty_lbl)
		else:
			for i in queue_info.size():
				var entry: Dictionary = queue_info[i]
				var row := _build_queue_entry(entry, i, i == 0)
				_queue_container.add_child(row)
	else:
		# Antes decía "Cola de astillero no inicializada": un mensaje de programador.
		var no_queue_lbl := Label.new()
		no_queue_lbl.text = "El astillero todavía no está listo para empezar barcos."
		no_queue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		no_queue_lbl.add_theme_font_size_override("font_size", 11)
		no_queue_lbl.add_theme_color_override("font_color", C_DIM)
		_queue_container.add_child(no_queue_lbl)

	# ── Materiales en el muelle (íconos pintados) ─────────────────────────
	for c in _materials_box.get_children(): c.queue_free()
	var mats: Array = []
	if _building:
		for res in _building.stored:
			var amount: int = _building.stored.get(res, 0)
			var cap: int = _building.data.get("storage", {}).get(res, 0)
			mats.append([res, "%d/%d" % [amount, cap]])
	if mats.is_empty():
		var none := Label.new()
		none.text = "Vacío."
		none.add_theme_color_override("font_color", C_DIM)
		_materials_box.add_child(none)
	else:
		_materials_box.add_child(UIStyle.amount_row(mats, 18, 12))
	_fill_boat_cost(_cost_merchant, "merchant_boat")
	_fill_boat_cost(_cost_warship, "warship")

	# Deshabilitar botones si la cola está llena
	var is_full: bool = queue != null and queue.is_full()
	if _btn_order_merchant: _btn_order_merchant.disabled = is_full
	if _btn_order_warship:  _btn_order_warship.disabled  = is_full

func _build_queue_entry(entry: Dictionary, index: int, is_active: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var boat_type: String = String(entry.get("boat_type", ""))
	var boat_data := BoatCatalog.get_boat(boat_type)
	var status: String   = entry.get("status", "")
	row.add_child(_boat_icon(boat_type, 42))

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)
	row.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = _cap(String(boat_data.get("name", "Barco")))
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", C_GOLD if is_active else C_DIM)
	info_vbox.add_child(name_lbl)

	match status:
		"delivering":
			# Lo que ya llegó al muelle de lo que pide la obra; en rojo lo que falta.
			var needed: Dictionary = entry.get("resources_needed", {})
			var delivered: Dictionary = entry.get("resources_delivered", {})
			var items: Array = []
			for res in needed:
				var got: int = int(delivered.get(res, 0))
				items.append([res, "%d/%d" % [got, int(needed[res])], got >= int(needed[res])])
			var wait := Label.new()
			wait.text = "Esperando materiales"
			wait.add_theme_font_size_override("font_size", 10)
			wait.add_theme_color_override("font_color", Color(0.85, 0.70, 0.36))
			info_vbox.add_child(wait)
			info_vbox.add_child(UIStyle.amount_row(items, 16, 11))
		"building":
			var progress: float = entry.get("progress", 0.0)
			var prog_bar := ProgressBar.new()
			prog_bar.custom_minimum_size = Vector2(180, 14)
			prog_bar.min_value = 0; prog_bar.max_value = 1
			prog_bar.value = progress
			prog_bar.show_percentage = true
			prog_bar.add_theme_font_size_override("font_size", 9)
			prog_bar.add_theme_stylebox_override("background", _make_bar_bg(Color.BLACK))
			prog_bar.add_theme_stylebox_override("fill", _make_bar_fill(Color(0.60, 0.46, 0.24)))
			info_vbox.add_child(prog_bar)

	# Botón de cancelar (solo para el primer elemento de la cola)
	if is_active:
		var cancel_btn := _make_close_button()
		cancel_btn.tooltip_text = "Cancelar este barco"
		cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cancel_btn.pressed.connect(_on_cancel_order.bind(index))
		row.add_child(cancel_btn)

	return row

## Ícono pintado del barco (salmar_iconos.py, modo barcos); el emoji si falta.
func _boat_icon(boat_type: String, px: int) -> Control:
	var path := "res://assets/ui/icons/boats/icon_%s.png" % boat_type
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(px, px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return tr
	var l := Label.new()
	l.text = String(BoatCatalog.get_boat(boat_type).get("icon", "⛵"))
	l.add_theme_font_size_override("font_size", 18)
	return l

## "Barco Mercante" → "Barco mercante" (en castellano solo va mayúscula al principio).
func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1).to_lower() if t != "" else t

func _refresh_my_boats() -> void:
	if not _boats_container:
		return
	for child in _boats_container.get_children():
		child.queue_free()

	var bm := _get_boat_manager()
	if not bm:
		var no_mgr := Label.new()
		no_mgr.text = "⚠️ BoatManager no encontrado"
		no_mgr.add_theme_color_override("font_color", C_RED)
		_boats_container.add_child(no_mgr)
		return

	var my_boats: Array[BoatInstance] = bm.get_boats_at_dock(_building) if _building else []

	if my_boats.is_empty():
		var no_lbl := Label.new()
		no_lbl.text = "  (Sin barcos construidos aún)"
		no_lbl.add_theme_font_size_override("font_size", 11)
		no_lbl.add_theme_color_override("font_color", C_DIM)
		_boats_container.add_child(no_lbl)
		return

	for boat in my_boats:
		var card := _build_boat_card(boat)
		_boats_container.add_child(card)

func _build_boat_card(boat: BoatInstance) -> PanelContainer:
	var card := PanelContainer.new()
	var card_style := _make_panel_style(Color(0.08, 0.08, 0.12, 0.88),
		C_BLUE if boat.state == BoatInstance.State.SAILING else Color(0.38, 0.50, 0.60, 0.5))
	card.add_theme_stylebox_override("panel", card_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(vbox)

	# Nombre y tipo
	var name_hbox := HBoxContainer.new()
	vbox.add_child(name_hbox)

	name_hbox.add_theme_constant_override("separation", 8)
	name_hbox.add_child(_boat_icon(boat.boat_type, 42))
	var name_lbl := Label.new()
	name_lbl.text = boat.boat_name
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", C_GOLD)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_hbox.add_child(name_lbl)

	# Casco
	var hp_ratio: float = float(boat.hp) / float(maxi(boat.max_hp, 1))
	var hp_lbl := Label.new()
	hp_lbl.text = "Casco %d/%d" % [boat.hp, boat.max_hp]
	hp_lbl.add_theme_font_size_override("font_size", 10)
	hp_lbl.add_theme_color_override("font_color", C_PARCH if hp_ratio > 0.5 else C_RED)
	name_hbox.add_child(hp_lbl)

	# Estado y misión
	var state_strs: Dictionary = {
		BoatInstance.State.DOCKED:    "Anclado en el muelle",
		BoatInstance.State.SAILING:   "Navegando",
		BoatInstance.State.TRADING:   "Comerciando",
		BoatInstance.State.COMBAT:    "En combate",
		BoatInstance.State.RETURNING: "Volviendo",
		BoatInstance.State.SUNK:      "Hundido",
	}
	var state_lbl := Label.new()
	state_lbl.text = state_strs.get(boat.state, "?")
	if boat.mission_type == "bruma" and BrumaExpeditions.current:
		var v: Dictionary = BrumaExpeditions.current.voyage_of(boat.boat_id)
		if not v.is_empty():
			state_lbl.text = ("Rumbo a la Bruma" if v.get("sailing", false) else
				"En la Bruma · día %d de %d" % [int(v.elapsed) + 1, int(BrumaExpeditions.LENGTHS[v.length].days)])
	elif boat.mission_type == "bruma_return":
		state_lbl.text = "Vuelve de la Bruma"
	state_lbl.add_theme_font_size_override("font_size", 11)
	state_lbl.add_theme_color_override("font_color", C_DIM)
	vbox.add_child(state_lbl)

	# Tripulación
	var crew_lbl := Label.new()
	crew_lbl.text = "Tripulación %d de %d" % [boat.crew_count(), boat.max_crew()]
	crew_lbl.add_theme_font_size_override("font_size", 10)
	crew_lbl.add_theme_color_override("font_color", C_DIM)
	vbox.add_child(crew_lbl)

	# Carga (íconos pintados)
	if not boat.cargo.is_empty():
		var items: Array = []
		for res in boat.cargo:
			items.append([res, str(boat.cargo[res])])
		vbox.add_child(UIStyle.amount_row(items, 16, 11))

	# Botón seleccionar (solo si anclado)
	if boat.state == BoatInstance.State.DOCKED:
		var select_btn := _make_action_button("Ver en el mapa",
			Color(0.10, 0.18, 0.30), Color(0.30, 0.55, 0.80))
		select_btn.pressed.connect(_on_select_boat.bind(boat))
		vbox.add_child(select_btn)
		# Expediciones a la Bruma (pilar 7): relatos cortos con decisiones
		for length in ["corta", "larga"]:
			var cfg: Dictionary = BrumaExpeditions.LENGTHS[length]
			var b := _make_action_button("Expedición %s a la Bruma · %d días · %d de comida" % [length, int(cfg.days), int(cfg.food)],
				Color(0.12, 0.14, 0.18), Color(0.55, 0.60, 0.70))
			b.tooltip_text = ("Un encuentro en la niebla. Riesgo de no volver: %d %%." if length == "corta"
				else "Dos encuentros y más botín. Riesgo de no volver: %d %%.") % int(float(cfg.risk) * 100.0)
			b.pressed.connect(_on_send_bruma.bind(boat, length))
			vbox.add_child(b)

	return card

func _refresh_islands() -> void:
	if not _islands_container:
		return
	for child in _islands_container.get_children():
		child.queue_free()

	var bm := _get_boat_manager()
	if not bm:
		return

	if _selling_island >= 0:
		var st: IslandState = bm.get_island(_selling_island)
		if st:
			_islands_container.add_child(_build_sell_editor(st, bm))
			return
		_selling_island = -1

	var all_islands: Array = bm.get_all_islands()
	if all_islands.is_empty():
		var empty := Label.new()
		empty.text = "  🗺️ No hay islas registradas.\n  Explora el océano con un barco."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", C_DIM)
		_islands_container.add_child(empty)
		return

	for island in all_islands:
		var card := _build_island_card(island)
		_islands_container.add_child(card)

func _build_island_card(island: IslandState) -> PanelContainer:
	var is_discovered: bool = island.is_discovered
	var card_border_color := C_RED.lerp(C_GREEN, (island.relation + 1.0) * 0.5) \
		if is_discovered else Color(0.35, 0.35, 0.40, 0.5)
	if is_discovered and island.is_conquered:
		card_border_color = C_GOLD

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(
		Color(0.06, 0.06, 0.09, 0.90), card_border_color))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(vbox)

	if not is_discovered:
		# Isla no descubierta
		var unk_lbl := Label.new()
		unk_lbl.text = "Isla desconocida %d\nEnvía un barco a explorarla." % island.island_id
		unk_lbl.add_theme_font_size_override("font_size", 11)
		unk_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(unk_lbl)
		return card

	# Isla descubierta
	var header_hbox := HBoxContainer.new()
	vbox.add_child(header_hbox)

	var biome_names: Dictionary = {"forest": "boscosa", "arid": "árida", "highland": "de montaña", "swamp": "de pantano"}

	var name_lbl := Label.new()
	name_lbl.text = island.lord_name if island.lord_name != "" else "Isla %d" % island.island_id
	name_lbl.tooltip_text = "Isla %s" % biome_names.get(island.biome, "")
	name_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", C_GOLD)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(name_lbl)

	var rel_lbl := Label.new()
	rel_lbl.text = UIStyle.plain(island.get_relation_label())
	rel_lbl.add_theme_font_size_override("font_size", 10)
	rel_lbl.add_theme_color_override("font_color", C_GOLD if island.is_conquered else (C_GREEN if island.is_friendly() else (C_RED if island.is_hostile() else C_DIM)))
	header_hbox.add_child(rel_lbl)

	# Lo que hace la facción (IslandAI): intención, flota, riqueza
	var ai_lbl := Label.new()
	var ai_txt := IslandAI.intent_label(IslandAI.intent_of(island))   # en vivo: la relación cambia entre días
	if not island.is_conquered:
		ai_txt += "\nFlota: %d barco%s de guerra" % [island.fleet, "" if island.fleet == 1 else "s"]
		if island.faro_bonus_applied:
			ai_txt += "  ·  su faro arde"
	ai_lbl.text = UIStyle.plain(ai_txt)
	ai_lbl.add_theme_font_size_override("font_size", 10)
	var ai_col: Color = C_RED if island.intent in ["incursion", "hostil"] else (C_GREEN if island.intent == "comercio" else C_DIM)
	ai_lbl.add_theme_color_override("font_color", ai_col)
	vbox.add_child(ai_lbl)

	# Economía
	if not island.trade_profile.is_empty():
		var produces: Dictionary = island.trade_profile.get("produces", {})
		var demands: Dictionary = island.trade_profile.get("demands", {})
		var econ_lbl := Label.new()
		var p_str: String = ", ".join(_nombres(produces.keys())) if not produces.is_empty() else "−"
		var d_str: String = ", ".join(_nombres(demands.keys())) if not demands.is_empty() else "−"
		econ_lbl.text = "Produce: %s\nPide: %s" % [p_str, d_str]
		econ_lbl.add_theme_font_size_override("font_size", 10)
		econ_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(econ_lbl)

	# Conquista / tributo
	if island.is_conquered:
		var trib_parts: Array[String] = []
		for res in island.tribute:
			trib_parts.append("%s×%d" % [res, island.tribute[res]])
		var trib_lbl := Label.new()
		var f := IslandAI.tribute_factor(island)
		var trib_estado: String = "" if f >= 1.0 else ("  (a la mitad)" if f > 0.0 else "  (no paga)")
		trib_lbl.text = "Conquistada · tributo por día: %s%s" % [" ".join(trib_parts), trib_estado]
		trib_lbl.add_theme_font_size_override("font_size", 11)
		trib_lbl.add_theme_color_override("font_color", C_GREEN if f >= 1.0 else C_GOLD)
		vbox.add_child(trib_lbl)
		# Lealtad de la guarnición
		var loy_bar := ProgressBar.new()
		loy_bar.custom_minimum_size = Vector2(180, 10)
		loy_bar.min_value = 0.0; loy_bar.max_value = 1.0
		loy_bar.value = island.loyalty
		loy_bar.show_percentage = false
		loy_bar.add_theme_stylebox_override("background", _make_bar_bg(Color(0.10, 0.08, 0.04)))
		loy_bar.add_theme_stylebox_override("fill", _make_bar_fill(C_RED.lerp(C_GOLD, island.loyalty)))
		vbox.add_child(loy_bar)
		var loy_lbl := Label.new()
		loy_lbl.text = "Lealtad %d %%  ·  baja cada día; una patrulla o un presente la restauran" % int(island.loyalty * 100)
		loy_lbl.add_theme_font_size_override("font_size", 10)
		loy_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(loy_lbl)
	else:
		# Defensa
		var def_ratio: float = float(island.defense_hp) / float(maxi(island.max_defense_hp, 1))
		var def_bar := ProgressBar.new()
		def_bar.custom_minimum_size = Vector2(180, 10)
		def_bar.min_value = 0; def_bar.max_value = island.max_defense_hp
		def_bar.value = island.defense_hp
		def_bar.show_percentage = false
		def_bar.add_theme_stylebox_override("background", _make_bar_bg(Color(0.12, 0.06, 0.06)))
		var def_color := Color(0.62, 0.58, 0.50).lerp(C_RED, 1.0 - def_ratio)
		def_bar.add_theme_stylebox_override("fill", _make_bar_fill(def_color))
		vbox.add_child(def_bar)

		var def_lbl := Label.new()
		def_lbl.text = "Defensa %d/%d  ·  guarnición de %d" % [island.defense_hp, island.max_defense_hp, island.garrison_size]
		def_lbl.add_theme_font_size_override("font_size", 10)
		def_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(def_lbl)

	# Botones de acción
	var btn_hbox := HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_hbox)

	var btn_trade := _make_action_button("Comerciar",
		Color(0.08, 0.18, 0.30), Color(0.28, 0.55, 0.80))
	btn_trade.pressed.connect(_on_send_trade.bind(island.island_id))
	btn_hbox.add_child(btn_trade)

	if island.is_conquered:
		var btn_patrol := _make_action_button("Patrullar",
			Color(0.10, 0.14, 0.22), Color(0.35, 0.55, 0.85))
		btn_patrol.tooltip_text = "Un barco de guerra pasa por la isla: la lealtad vuelve al 100 %."
		btn_patrol.pressed.connect(_on_send_patrol.bind(island.island_id))
		btn_hbox.add_child(btn_patrol)
		var btn_gift_c := _make_action_button("Presente",
			Color(0.10, 0.18, 0.10), Color(0.40, 0.70, 0.35))
		btn_gift_c.tooltip_text = "Un mercante lleva recursos a la isla sometida: sube la lealtad."
		btn_gift_c.pressed.connect(_on_send_gift.bind(island.island_id))
		btn_hbox.add_child(btn_gift_c)
	if not island.is_conquered:
		var btn_gift := _make_action_button("Presente",
			Color(0.10, 0.18, 0.10), Color(0.40, 0.70, 0.35))
		btn_gift.tooltip_text = "Un mercante lleva madera, piedra o comida del muelle. Mejora la relación según lo que vale."
		btn_gift.pressed.connect(_on_send_gift.bind(island.island_id))
		btn_hbox.add_child(btn_gift)
		var btn_attack := _make_action_button("Atacar",
			Color(0.25, 0.06, 0.04), Color(0.70, 0.20, 0.15))
		btn_attack.pressed.connect(_on_send_attack.bind(island.island_id))
		btn_hbox.add_child(btn_attack)

	# Comprar con oro lo que la isla produce (TradePricing)
	if TradePricing.can_buy_from(island.relation, island.is_hostile()):
		var offers: Array = TradePricing.offers(island.trade_profile.get("produces", {}), island.relation, IslandAI.is_ally(island))
		if not offers.is_empty():
			var gm = h.get_node_or_null("/root/GameManager3D") if h else null
			var gold: int = int(gm.resources.get("gold", 0)) if gm else 0
			var buy_box := HBoxContainer.new()
			buy_box.add_theme_constant_override("separation", 6)
			vbox.add_child(buy_box)
			var buy_lbl := Label.new()
			buy_lbl.text = "Comprar"
			buy_lbl.add_theme_font_size_override("font_size", 11)
			buy_lbl.add_theme_color_override("font_color", C_GOLD)
			buy_box.add_child(buy_lbl)
			for o in offers:
				var b := _make_action_button("%d  ·  %d de oro" % [o.amount, o.total],
					Color(0.16, 0.13, 0.05), Color(0.80, 0.65, 0.25))
				b.tooltip_text = "%d de %s a %d de oro cada uno. Se paga al zarpar." % [o.amount, HUDPanelHelper.RESOURCE_NAMES.get(o.res, o.res), o.price]
				var ic := "res://assets/ui/icons/resources/icon_%s_resource.png" % String(o.res)
				if ResourceLoader.exists(ic):
					b.icon = load(ic)
					b.add_theme_constant_override("icon_max_width", 18)
				b.disabled = gold < int(o.total)
				b.pressed.connect(_on_buy.bind(island.island_id, String(o.res)))
				buy_box.add_child(b)

	# Salmar: el faro de esta isla
	var ls = h.get_tree().get_first_node_in_group("lighthouse_system") if h else null
	if ls and ls.has_method("faro_status_for_island"):
		var st: String = ls.faro_status_for_island(island.island_id)
		if st == "sin_ubicar":
			var btn_exp := _make_action_button("Explorar",
				Color(0.10, 0.16, 0.18), Color(0.40, 0.65, 0.65))
			btn_exp.tooltip_text = "Un barco recorre la isla y busca su faro de los Fareros."
			btn_exp.pressed.connect(_on_send_explore.bind(island.island_id))
			btn_hbox.add_child(btn_exp)
		elif st == "ruina" or st == "reparado":
			var btn_faro := _make_action_button("Restaurar el faro",
				Color(0.22, 0.16, 0.06), Color(0.95, 0.66, 0.23))
			btn_faro.tooltip_text = "Un mercante lleva 50 de madera, 90 de piedra y combustible (sal-de-luz o 10 de carbón) y enciende el faro."
			btn_faro.pressed.connect(_on_send_faro.bind(island.island_id))
			btn_hbox.add_child(btn_faro)
		elif st == "encendido":
			var lit_lbl := Label.new()
			lit_lbl.text = "Faro encendido"
			lit_lbl.add_theme_font_size_override("font_size", 11)
			lit_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
			btn_hbox.add_child(lit_lbl)

	return card

# ── Callbacks de botones ───────────────────────────────────────────────────────

func _switch_tab(tab: Tab) -> void:
	_active_tab = tab
	for i in _content_stack.size():
		_content_stack[i].visible = (i == int(tab))
	# La pestaña elegida: placa clara con el borde de bronce encendido y letras doradas.
	for i in _tab_btns.size():
		var tb: Button = _tab_btns[i]
		var on: bool = (i == int(tab))
		tb.add_theme_stylebox_override("normal", UIStyle.wood_button("hover" if on else "normal"))
		tb.add_theme_color_override("font_color", UIStyle.GOLD if on else C_DIM)
	_refresh()

func _on_order_merchant() -> void:
	_send_boat_order("merchant_boat")

func _on_order_warship() -> void:
	_send_boat_order("warship")

func _send_boat_order(boat_type: String) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building:
		return
	bm.order_boat(boat_type, _building)
	_refresh_shipyard()

func _on_cancel_order(index: int) -> void:
	var bm := _get_boat_manager()
	if bm and _building:
		bm.cancel_boat_order(_building, index)
		_refresh_shipyard()

func _on_select_boat(boat: BoatInstance) -> void:
	var bm := _get_boat_manager()
	if bm:
		bm.select_boat(boat)

## "Comerciar" abre el selector de carga (antes zarpaba con lo que hubiera en el muelle).
func _on_send_trade(island_id: int) -> void:
	_selling_island = island_id
	_sell_cargo = {}
	_refresh()

## Selector de venta: lo que la aldea tiene en el muelle y los almacenes, cuánto paga
## esta isla por cada cosa, la carga contra la capacidad del barco y el oro estimado.
func _build_sell_editor(island: IslandState, bm: Node) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "Vender a %s" % island.lord_name
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", C_GOLD)
	box.add_child(title)
	var merchant := _first_free_boat(true)
	var capacity: int = int(merchant.data.get("cargo_capacity", 150)) if merchant else 0
	var demands: Dictionary = island.trade_profile.get("demands", {})
	var stock: Dictionary = bm.cargo_stock()
	var used := 0
	var gold_total := 0
	for k in _sell_cargo: used += int(_sell_cargo[k])
	var keys: Array = []
	var council = h.get_tree().get_first_node_in_group("salt_council") if h else null
	var salt_policy: String = String(council.policy) if council and "policy" in council else ""
	for res in TradePricing.BASE_VALUE:
		if int(stock.get(res, 0)) > 0 and TradePricing.can_sell(res, salt_policy): keys.append(res)
	# Lo que la isla pide, primero
	keys.sort_custom(func(a, b):
		var da := demands.has(TradePricing.demand_key(a, demands))
		var db := demands.has(TradePricing.demand_key(b, demands))
		if da != db: return da
		return TradePricing.BASE_VALUE[a] > TradePricing.BASE_VALUE[b])
	if keys.is_empty():
		var none := Label.new()
		none.text = "No hay nada para vender en el muelle ni en los almacenes."
		none.add_theme_color_override("font_color", C_DIM)
		box.add_child(none)
	for res in keys:
		var dkey := TradePricing.demand_key(res, demands)
		var mult: float = island.get_demand_multiplier(dkey)
		var amount: int = int(_sell_cargo.get(res, 0))
		gold_total += TradePricing.sell_total(res, amount, mult) if amount > 0 else 0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(UIStyle.resource_icon(String(res), 18))
		var name_lbl := Label.new()
		var star := " ★" if demands.has(dkey) else ""
		name_lbl.text = "%s%s" % [HUDPanelHelper.RESOURCE_NAMES.get(res, res), star]
		name_lbl.custom_minimum_size.x = 126
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", C_GOLD if star != "" else Color(0.88, 0.86, 0.78))
		name_lbl.tooltip_text = ("La isla lo pide: paga más. " if star != "" else "") + "Hay %d." % int(stock[res])
		name_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_lbl)
		var price_lbl := Label.new()
		# La sal se vende por cristal; lo demás, por tanda de diez.
		price_lbl.text = ("%d de oro c/u" % TradePricing.sell_total(res, 1, mult)) if res == "sal_de_luz" else "%d de oro x10" % TradePricing.sell_total(res, 10, mult)
		price_lbl.custom_minimum_size.x = 64
		price_lbl.add_theme_font_size_override("font_size", 10)
		price_lbl.add_theme_color_override("font_color", C_DIM)
		row.add_child(price_lbl)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = mini(int(stock[res]), capacity)
		spin.step = 1 if res == "sal_de_luz" else 5
		spin.value = amount
		spin.custom_minimum_size.x = 92
		spin.tooltip_text = "Hay %d" % int(stock[res])
		spin.value_changed.connect(func(v: float):
			_sell_cargo[res] = int(v)
			if _sell_cargo[res] <= 0: _sell_cargo.erase(res)
			_refresh())
		row.add_child(spin)
		box.add_child(row)
	box.add_child(_make_separator())
	var summary := Label.new()
	var over := used > capacity
	summary.text = "Carga %d/%d  ·  oro estimado: %d" % [used, capacity, gold_total] if merchant else "No hay un mercante libre en este muelle."
	summary.add_theme_font_size_override("font_size", 12)
	summary.add_theme_color_override("font_color", C_RED if over else C_GOLD)
	box.add_child(summary)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	var go := _make_action_button("Zarpar", Color(0.08, 0.18, 0.30), Color(0.28, 0.55, 0.80))
	go.disabled = merchant == null or used <= 0 or over
	go.pressed.connect(_confirm_sell)
	btns.add_child(go)
	var back := _make_action_button("← Volver", Color(0.10, 0.10, 0.12), Color(0.45, 0.45, 0.50))
	back.pressed.connect(func():
		_selling_island = -1
		_sell_cargo = {}
		_refresh())
	btns.add_child(back)
	box.add_child(btns)
	return box

func _confirm_sell() -> void:
	var bm := _get_boat_manager()
	var merchant := _first_free_boat(true)
	if bm == null or merchant == null or _sell_cargo.is_empty(): return
	if bm.order_trade_expedition(merchant, _selling_island, _sell_cargo.duplicate()):
		_selling_island = -1
		_sell_cargo = {}
	_refresh()

## Claves internas ("iron_ore") → nombres para el jugador ("mineral de hierro")
func _nombres(keys: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for k in keys:
		out.append(String(HUDPanelHelper.RESOURCE_NAMES.get(k, "comida" if k == "food" else k)).to_lower())
	return out

func _on_buy(island_id: int, res: String) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building: return
	var merchant := _first_free_boat(true)
	if merchant == null:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⛵ No hay barcos mercantes disponibles", "warning")
		return
	bm.order_purchase(merchant, island_id, res)
	_refresh()

## Presente diplomático: lo que haya en el muelle de lo que esa isla demanda, si no,
## madera, piedra y comida (hasta 120 en total).
func _on_send_gift(island_id: int) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building: return
	var merchant := _first_free_boat(true)
	var gm = h.get_node_or_null("/root/GameManager3D") if h else null
	if merchant == null:
		if gm: gm.game_notification.emit("⛵ No hay barcos mercantes disponibles para el presente", "warning")
		return
	var island = bm.get_island(island_id)
	var wanted: Array = []
	if island:
		wanted.append_array(island.trade_profile.get("demands", {}).keys())
	wanted.append_array(["wood", "stone", "smoked_meat", "bread", "planks"])
	var cargo: Dictionary = {}
	var total := 0
	for res in wanted:
		if total >= 120: break
		var amt: int = int(_building.stored.get(res, 0))
		if amt > 0 and not cargo.has(res):
			var take := mini(amt, 120 - total)
			cargo[res] = take
			total += take
	if cargo.is_empty():
		if gm: gm.game_notification.emit("🎁 El muelle no tiene nada para regalar: llevá madera, piedra o comida al muelle.", "warning")
		return
	bm.order_gift(merchant, island_id, cargo)

func _on_send_patrol(island_id: int) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building: return
	var warship: BoatInstance = null
	for b in bm.get_boats_at_dock(_building):
		if b.is_available() and b.data.get("can_fight", false):
			warship = b
			break
	if warship == null:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⚓ No hay barcos de guerra disponibles para patrullar", "warning")
		return
	bm.order_patrol(warship, island_id)

func _on_send_bruma(boat: BoatInstance, length: String) -> void:
	var bm := _get_boat_manager()
	if bm and bm.has_method("order_bruma_expedition"):
		bm.order_bruma_expedition(boat, length)
	refresh()

func _first_free_boat(need_cargo: bool) -> BoatInstance:
	var bm := _get_boat_manager()
	if not bm or not _building: return null
	for b in bm.get_boats_at_dock(_building):
		if b.is_available() and (not need_cargo or b.data.get("can_trade", false)):
			return b
	return null

func _on_attack_camp() -> void:
	var bm := _get_boat_manager()
	if not bm or not _building: return
	var warship: BoatInstance = null
	for b in bm.get_boats_at_dock(_building):
		if b.is_available() and b.data.get("can_fight", false):
			warship = b
			break
	if not warship:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⚔️ No hay barcos de guerra libres en este muelle", "warning")
		return
	bm.order_attack_nearest_camp(warship)
	refresh()

func _on_send_explore(island_id: int) -> void:
	var boat := _first_free_boat(false)
	if not boat:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⛵ No hay barcos libres en este muelle", "warning")
		return
	_get_boat_manager().order_explore(boat, island_id)
	refresh()

func _on_send_faro(island_id: int) -> void:
	var boat := _first_free_boat(true)
	if not boat:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⛵ Hace falta un barco mercante libre para llevar los materiales", "warning")
		return
	_get_boat_manager().order_faro_expedition(boat, island_id)
	refresh()

func _on_send_attack(island_id: int) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building:
		return
	var my_boats: Array[BoatInstance] = bm.get_boats_at_dock(_building)
	var warship: BoatInstance = null
	for b in my_boats:
		if b.data.get("can_fight", false) and b.is_available():
			warship = b
			break
	if not warship:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⚔️ No hay barcos de guerra disponibles", "warning")
		return
	bm.order_attack_island(warship, island_id)

# ── Helpers de estilos (reutilizables internamente) ───────────────────────────

# ── Estilos: madera y bronce (UIStyle) ─────────────────────────────────────────
# Antes el muelle tenía su propio estilo (azul marino con bordes de neón) y era
# la única pantalla que no se parecía al resto. Las tarjetas conservan el color
# de su estado en el borde, pero apagado hacia el bronce.
const C_PARCH := Color(0.93, 0.86, 0.68)

func _make_panel_style(_bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.085, 0.055, 0.032, 0.92)
	s.set_corner_radius_all(3)
	s.set_border_width_all(1)
	s.border_color = Color(0.58, 0.43, 0.22).lerp(Color(border.r, border.g, border.b), 0.45)
	s.border_color.a = 0.85
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _make_separator() -> HSeparator:
	return UIStyle.rule(0.5)

func _make_close_button() -> Button:
	var btn := Button.new()
	btn.text = "✕"
	btn.custom_minimum_size = Vector2(30, 28)
	btn.add_theme_font_size_override("font_size", 13)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, Color(0.95, 0.60, 0.48))
	return btn

func _make_tab_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 12)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(btn, C_DIM)
	return btn

## El color del borde de antes dice qué clase de orden es (rojo atacar, verde
## comerciar, azul explorar): queda como un tinte en las letras.
func _order_font(border: Color) -> Color:
	return C_PARCH.lerp(Color(border.r, border.g, border.b).lightened(0.35), 0.45)

func _make_order_button(label: String, desc: String, _bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = desc
	btn.custom_minimum_size = Vector2(0, 36)
	btn.add_theme_font_size_override("font_size", 13)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(btn, _order_font(border))
	return btn

func _make_action_button(label: String, _bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 11)
	btn.custom_minimum_size.y = 28
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(btn, _order_font(border))
	return btn

func _make_bar_bg(_color: Color) -> StyleBox:
	var t := UIStyle.meter_track() as StyleBoxFlat
	t.content_margin_top = 2; t.content_margin_bottom = 2
	t.content_margin_left = 2; t.content_margin_right = 2
	return t

func _make_bar_fill(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color.lerp(Color(0.6, 0.48, 0.3), 0.25)
	s.set_corner_radius_all(1)
	return s
