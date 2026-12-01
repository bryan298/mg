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
enum Tab { SHIPYARD, MY_BOATS, ISLANDS }
var _active_tab: Tab = Tab.SHIPYARD

# ── Nodos internos de la UI ───────────────────────────────────────────────────
var _title_lbl: Label = null
var _tab_btns: Array[Button] = []
var _content_stack: Array[Control] = []   ## [shipyard_container, boats_container, islands_container]

# ── Pestaña Astillero ──────────────────────────────────────────────────────────
var _queue_container: VBoxContainer = null
var _materials_lbl: Label = null
var _btn_order_merchant: Button = null
var _btn_order_warship: Button = null

# ── Pestaña Mis Barcos ─────────────────────────────────────────────────────────
var _boats_container: VBoxContainer = null
var _selected_boat_card: HBoxContainer = null

# ── Pestaña Islas ──────────────────────────────────────────────────────────────
var _islands_container: VBoxContainer = null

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

	_panel.add_theme_stylebox_override("panel", _make_panel_style(C_BG, C_BORDER))

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(root_vbox)

	# ── Header ──────────────────────────────────────────────────────────────
	var header_hbox := HBoxContainer.new()
	root_vbox.add_child(header_hbox)

	_title_lbl = Label.new()
	_title_lbl.text = "⚓ Muelle / Astillero"
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", C_GOLD)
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
		{"icon": "🔨", "name": "Astillero", "tab": Tab.SHIPYARD},
		{"icon": "⛵", "name": "Mis Barcos", "tab": Tab.MY_BOATS},
		{"icon": "🗺️",  "name": "Islas",     "tab": Tab.ISLANDS},
	]
	for td in tab_defs:
		var tb := _make_tab_button(td["icon"] + " " + td["name"])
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

	h.add_child(_panel)
	_panel.visible = false

# ── Pestaña 1 — Astillero ──────────────────────────────────────────────────────

func _build_shipyard_tab() -> Control:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# Cola de construcción
	var col_lbl := Label.new()
	col_lbl.text = "📋 Cola de Construcción (máx 3)"
	col_lbl.add_theme_font_size_override("font_size", 12)
	col_lbl.add_theme_color_override("font_color", C_GOLD)
	vbox.add_child(col_lbl)

	_queue_container = VBoxContainer.new()
	_queue_container.add_theme_constant_override("separation", 4)
	vbox.add_child(_queue_container)

	vbox.add_child(_make_separator())

	# Materiales en muelle
	_materials_lbl = Label.new()
	_materials_lbl.add_theme_font_size_override("font_size", 11)
	_materials_lbl.add_theme_color_override("font_color", C_DIM)
	_materials_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_materials_lbl)

	vbox.add_child(_make_separator())

	# Botones de construcción
	var orders_lbl := Label.new()
	orders_lbl.text = "🛠️ Encargar Barco"
	orders_lbl.add_theme_font_size_override("font_size", 12)
	orders_lbl.add_theme_color_override("font_color", C_GOLD)
	vbox.add_child(orders_lbl)

	_btn_order_merchant = _make_order_button(
		"⛵  Barco Mercante",
		"Comercio entre islas. Capacidad: 150 carga.",
		Color(0.12, 0.25, 0.40), Color(0.28, 0.55, 0.80))
	_btn_order_merchant.pressed.connect(_on_order_merchant)
	vbox.add_child(_btn_order_merchant)

	_btn_order_warship = _make_order_button(
		"⚔️  Barco de Guerra",
		"Conquistar islas enemigas con cañones.",
		Color(0.28, 0.08, 0.06), Color(0.70, 0.22, 0.18))
	_btn_order_warship.pressed.connect(_on_order_warship)
	vbox.add_child(_btn_order_warship)

	# Salmar: mandar un barco de guerra a cañonear el campamento de bandidos más cercano.
	var btn_camp := _make_order_button(
		"🔥  Atacar campamento bandido",
		"Un barco de guerra libre cañonea el campamento de los Saqueadores más cercano (2 viajes lo destruyen).",
		Color(0.30, 0.10, 0.04), Color(0.85, 0.40, 0.15))
	btn_camp.pressed.connect(_on_attack_camp)
	vbox.add_child(btn_camp)

	# Costes informativos
	var cost_lbl := Label.new()
	cost_lbl.text = "⛵ Costo: 🪚×40  ⛏️×5  🔧×3   (⏱ 2 min)\n⚔️ Costo: 🪚×80  ⛏️×20  🔧×10  (⏱ 4 min)"
	cost_lbl.add_theme_font_size_override("font_size", 10)
	cost_lbl.add_theme_color_override("font_color", C_DIM)
	vbox.add_child(cost_lbl)

	return vbox

# ── Pestaña 2 — Mis Barcos ────────────────────────────────────────────────────

func _build_my_boats_tab() -> Control:
	var scroll := ScrollContainer.new()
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
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 200

	_islands_container = VBoxContainer.new()
	_islands_container.add_theme_constant_override("separation", 8)
	_islands_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_islands_container)

	return scroll

# ── Actualización de contenido ─────────────────────────────────────────────────

func _refresh() -> void:
	match _active_tab:
		Tab.SHIPYARD: _refresh_shipyard()
		Tab.MY_BOATS: _refresh_my_boats()
		Tab.ISLANDS:  _refresh_islands()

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
			empty_lbl.text = "  (Sin barcos en cola)"
			empty_lbl.add_theme_font_size_override("font_size", 11)
			empty_lbl.add_theme_color_override("font_color", C_DIM)
			_queue_container.add_child(empty_lbl)
		else:
			for i in queue_info.size():
				var entry: Dictionary = queue_info[i]
				var row := _build_queue_entry(entry, i, i == 0)
				_queue_container.add_child(row)
	else:
		var no_queue_lbl := Label.new()
		no_queue_lbl.text = "  ⚠️ Cola de astillero no inicializada"
		no_queue_lbl.add_theme_font_size_override("font_size", 10)
		no_queue_lbl.add_theme_color_override("font_color", C_RED)
		_queue_container.add_child(no_queue_lbl)

	# ── Materiales en muelle ──────────────────────────────────────────────
	var mat_parts: Array[String] = []
	var icons_map: Dictionary = {
		"planks": "🪚", "iron_ingot": "⛏️", "tools": "🔧",
		"wood": "🪵", "stone": "🪨",
	}
	if _building:
		for res in _building.stored:
			var amount: int = _building.stored.get(res, 0)
			var cap: int = _building.data.get("storage", {}).get(res, 0)
			mat_parts.append("%s %d/%d" % [icons_map.get(res, res), amount, cap])
	_materials_lbl.text = "📦 Materiales: %s" % ("  ".join(mat_parts) if not mat_parts.is_empty() else "(vacío)")

	# Deshabilitar botones si la cola está llena
	var is_full: bool = queue != null and queue.is_full()
	if _btn_order_merchant: _btn_order_merchant.disabled = is_full
	if _btn_order_warship:  _btn_order_warship.disabled  = is_full

func _build_queue_entry(entry: Dictionary, index: int, is_active: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var boat_data := BoatCatalog.get_boat(entry.get("boat_type", ""))
	var icon_str: String = boat_data.get("icon", "⛵")
	var name_str: String = boat_data.get("name", "Barco")
	var status: String   = entry.get("status", "")

	var icon_lbl := Label.new()
	icon_lbl.text = icon_str
	icon_lbl.add_theme_font_size_override("font_size", 18)
	row.add_child(icon_lbl)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.add_theme_constant_override("separation", 2)
	row.add_child(info_vbox)

	var name_lbl := Label.new()
	name_lbl.text = name_str
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", C_GOLD if is_active else C_DIM)
	info_vbox.add_child(name_lbl)

	match status:
		"delivering":
			var needed: Dictionary = entry.get("resources_needed", {})
			var delivered: Dictionary = entry.get("resources_delivered", {})
			var parts: Array[String] = []
			var icons_map: Dictionary = {"planks": "🪚", "iron_ingot": "⛏️", "tools": "🔧"}
			for res in needed:
				parts.append("%s%d/%d" % [icons_map.get(res, res), delivered.get(res, 0), needed[res]])
			var del_lbl := Label.new()
			del_lbl.text = "📦 Esperando materiales: %s" % " ".join(parts)
			del_lbl.add_theme_font_size_override("font_size", 10)
			del_lbl.add_theme_color_override("font_color", Color(0.85, 0.70, 0.30))
			info_vbox.add_child(del_lbl)
		"building":
			var progress: float = entry.get("progress", 0.0)
			var prog_bar := ProgressBar.new()
			prog_bar.custom_minimum_size = Vector2(180, 14)
			prog_bar.min_value = 0; prog_bar.max_value = 1
			prog_bar.value = progress
			prog_bar.show_percentage = true
			prog_bar.add_theme_stylebox_override("background",
				_make_bar_bg(Color(0.08, 0.10, 0.14)))
			prog_bar.add_theme_stylebox_override("fill",
				_make_bar_fill(Color(0.28, 0.55, 0.85)))
			info_vbox.add_child(prog_bar)

	# Botón de cancelar (solo para el primer elemento de la cola)
	if is_active:
		var cancel_btn := Button.new()
		cancel_btn.text = "✕"
		cancel_btn.custom_minimum_size = Vector2(26, 26)
		cancel_btn.add_theme_font_size_override("font_size", 12)
		cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.25, 0.06, 0.06, 0.85)
		cs.set_corner_radius_all(5)
		cs.set_border_width_all(1)
		cs.border_color = Color(0.7, 0.2, 0.2, 0.6)
		cancel_btn.add_theme_stylebox_override("normal", cs)
		cancel_btn.add_theme_color_override("font_color", C_RED)
		cancel_btn.pressed.connect(_on_cancel_order.bind(index))
		row.add_child(cancel_btn)

	return row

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

	var type_icon: String = str(boat.data.get("icon", "⛵"))
	var name_lbl := Label.new()
	name_lbl.text = "%s %s" % [type_icon, boat.boat_name]
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", C_GOLD)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_hbox.add_child(name_lbl)

	# HP bar
	var hp_ratio: float = float(boat.hp) / float(maxi(boat.max_hp, 1))
	var hp_lbl := Label.new()
	hp_lbl.text = "❤️ %d/%d" % [boat.hp, boat.max_hp]
	hp_lbl.add_theme_font_size_override("font_size", 10)
	hp_lbl.add_theme_color_override("font_color", C_GREEN if hp_ratio > 0.5 else C_RED)
	name_hbox.add_child(hp_lbl)

	# Estado y misión
	var state_strs: Dictionary = {
		BoatInstance.State.DOCKED:    "⚓ Anclado",
		BoatInstance.State.SAILING:   "⛵ Navegando",
		BoatInstance.State.TRADING:   "🤝 Comerciando",
		BoatInstance.State.COMBAT:    "⚔️ En combate",
		BoatInstance.State.RETURNING: "↩️ Regresando",
		BoatInstance.State.SUNK:      "💀 Hundido",
	}
	var state_lbl := Label.new()
	state_lbl.text = state_strs.get(boat.state, "?")
	state_lbl.add_theme_font_size_override("font_size", 11)
	state_lbl.add_theme_color_override("font_color", C_DIM)
	vbox.add_child(state_lbl)

	# Tripulación
	var crew_lbl := Label.new()
	crew_lbl.text = "👥 Tripulación: %d/%d" % [boat.crew_count(), boat.max_crew()]
	crew_lbl.add_theme_font_size_override("font_size", 10)
	crew_lbl.add_theme_color_override("font_color", C_DIM)
	vbox.add_child(crew_lbl)

	# Cargo (si es mercante)
	if not boat.cargo.is_empty():
		var cargo_parts: Array[String] = []
		var icons_m: Dictionary = {"planks": "🪚", "iron_ingot": "⛏️", "tools": "🔧", "gold": "💰", "wood": "🪵"}
		for res in boat.cargo:
			cargo_parts.append("%s×%d" % [icons_m.get(res, res), boat.cargo[res]])
		var cargo_lbl := Label.new()
		cargo_lbl.text = "📦 Cargo: %s" % " ".join(cargo_parts)
		cargo_lbl.add_theme_font_size_override("font_size", 10)
		cargo_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(cargo_lbl)

	# Botón seleccionar (solo si anclado)
	if boat.state == BoatInstance.State.DOCKED:
		var select_btn := _make_action_button("🎯 Seleccionar en mapa",
			Color(0.10, 0.18, 0.30), Color(0.30, 0.55, 0.80))
		select_btn.pressed.connect(_on_select_boat.bind(boat))
		vbox.add_child(select_btn)

	return card

func _refresh_islands() -> void:
	if not _islands_container:
		return
	for child in _islands_container.get_children():
		child.queue_free()

	var bm := _get_boat_manager()
	if not bm:
		return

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
		unk_lbl.text = "🌊 Isla Desconocida #%d\n   Envía un barco a explorar" % island.island_id
		unk_lbl.add_theme_font_size_override("font_size", 11)
		unk_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(unk_lbl)
		return card

	# Isla descubierta
	var header_hbox := HBoxContainer.new()
	vbox.add_child(header_hbox)

	var biome_icons: Dictionary = {"forest": "🌲", "arid": "🏜️", "highland": "⛰️", "swamp": "🌿"}
	var biome_icon: String = biome_icons.get(island.biome, "🏝️")

	var name_lbl := Label.new()
	name_lbl.text = "%s %s" % [biome_icon, island.lord_name if island.lord_name != "" else "Isla #%d" % island.island_id]
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", C_GOLD)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(name_lbl)

	var rel_lbl := Label.new()
	rel_lbl.text = island.get_relation_label()
	rel_lbl.add_theme_font_size_override("font_size", 10)
	rel_lbl.add_theme_color_override("font_color", C_GOLD if island.is_conquered else (C_GREEN if island.is_friendly() else (C_RED if island.is_hostile() else C_DIM)))
	header_hbox.add_child(rel_lbl)

	# Lo que hace la facción (IslandAI): intención, flota, riqueza
	var ai_lbl := Label.new()
	var ai_txt := IslandAI.intent_label(IslandAI.intent_of(island))   # en vivo: la relación cambia entre días
	if not island.is_conquered:
		ai_txt += "\n⚓ Flota: %d barco%s de guerra" % [island.fleet, "" if island.fleet == 1 else "s"]
		if island.faro_bonus_applied:
			ai_txt += "  ·  🗼 su faro arde"
	ai_lbl.text = ai_txt
	ai_lbl.add_theme_font_size_override("font_size", 10)
	var ai_col: Color = C_RED if island.intent in ["incursion", "hostil"] else (C_GREEN if island.intent == "comercio" else C_DIM)
	ai_lbl.add_theme_color_override("font_color", ai_col)
	vbox.add_child(ai_lbl)

	# Economía
	if not island.trade_profile.is_empty():
		var produces: Dictionary = island.trade_profile.get("produces", {})
		var demands: Dictionary = island.trade_profile.get("demands", {})
		var econ_lbl := Label.new()
		var p_str: String = ", ".join(produces.keys()) if not produces.is_empty() else "−"
		var d_str: String = ", ".join(demands.keys()) if not demands.is_empty() else "−"
		econ_lbl.text = "📤 Produce: %s\n📥 Demanda: %s" % [p_str, d_str]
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
		trib_lbl.text = "🏆 Conquistada — Tributo: %s /día%s" % [" ".join(trib_parts), trib_estado]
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
		loy_lbl.text = "⚖️ Lealtad: %d%%  ·  baja cada día; una patrulla o un presente la restauran" % int(island.loyalty * 100)
		loy_lbl.add_theme_font_size_override("font_size", 10)
		loy_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(loy_lbl)
	else:
		# Defensa
		var def_ratio: float = float(island.defense_hp) / float(maxi(island.max_defense_hp, 1))
		var def_bar := ProgressBar.new()
		def_bar.custom_minimum_size = Vector2(180, 12)
		def_bar.min_value = 0; def_bar.max_value = island.max_defense_hp
		def_bar.value = island.defense_hp
		def_bar.show_percentage = false
		def_bar.add_theme_stylebox_override("background", _make_bar_bg(Color(0.12, 0.06, 0.06)))
		var def_color := C_GREEN.lerp(C_RED, 1.0 - def_ratio)
		def_bar.add_theme_stylebox_override("fill", _make_bar_fill(def_color))
		vbox.add_child(def_bar)

		var def_lbl := Label.new()
		def_lbl.text = "🛡️ Defensa: %d/%d  👥 Guarnición: %d" % [island.defense_hp, island.max_defense_hp, island.garrison_size]
		def_lbl.add_theme_font_size_override("font_size", 10)
		def_lbl.add_theme_color_override("font_color", C_DIM)
		vbox.add_child(def_lbl)

	# Botones de acción
	var btn_hbox := HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 6)
	vbox.add_child(btn_hbox)

	var btn_trade := _make_action_button("⛵ Comerciar",
		Color(0.08, 0.18, 0.30), Color(0.28, 0.55, 0.80))
	btn_trade.pressed.connect(_on_send_trade.bind(island.island_id))
	btn_hbox.add_child(btn_trade)

	if island.is_conquered:
		var btn_patrol := _make_action_button("⚓ Patrullar",
			Color(0.10, 0.14, 0.22), Color(0.35, 0.55, 0.85))
		btn_patrol.tooltip_text = "Un barco de guerra pasa por la isla: la lealtad vuelve al 100 %."
		btn_patrol.pressed.connect(_on_send_patrol.bind(island.island_id))
		btn_hbox.add_child(btn_patrol)
		var btn_gift_c := _make_action_button("🎁 Presente",
			Color(0.10, 0.18, 0.10), Color(0.40, 0.70, 0.35))
		btn_gift_c.tooltip_text = "Un mercante lleva recursos a la isla sometida: sube la lealtad."
		btn_gift_c.pressed.connect(_on_send_gift.bind(island.island_id))
		btn_hbox.add_child(btn_gift_c)
	if not island.is_conquered:
		var btn_gift := _make_action_button("🎁 Presente",
			Color(0.10, 0.18, 0.10), Color(0.40, 0.70, 0.35))
		btn_gift.tooltip_text = "Un mercante lleva madera, piedra o comida del muelle. Mejora la relación según lo que vale."
		btn_gift.pressed.connect(_on_send_gift.bind(island.island_id))
		btn_hbox.add_child(btn_gift)
		var btn_attack := _make_action_button("⚔️ Atacar",
			Color(0.25, 0.06, 0.04), Color(0.70, 0.20, 0.15))
		btn_attack.pressed.connect(_on_send_attack.bind(island.island_id))
		btn_hbox.add_child(btn_attack)

	# Salmar: el faro de esta isla
	var ls = h.get_tree().get_first_node_in_group("lighthouse_system") if h else null
	if ls and ls.has_method("faro_status_for_island"):
		var st: String = ls.faro_status_for_island(island.island_id)
		if st == "sin_ubicar":
			var btn_exp := _make_action_button("🔭 Explorar",
				Color(0.10, 0.16, 0.18), Color(0.40, 0.65, 0.65))
			btn_exp.tooltip_text = "Un barco recorre la isla y busca su faro de los Fareros."
			btn_exp.pressed.connect(_on_send_explore.bind(island.island_id))
			btn_hbox.add_child(btn_exp)
		elif st == "ruina" or st == "reparado":
			var btn_faro := _make_action_button("🗼 Restaurar faro",
				Color(0.22, 0.16, 0.06), Color(0.95, 0.66, 0.23))
			btn_faro.tooltip_text = "Un mercante lleva 50 de madera, 90 de piedra y combustible (sal-de-luz o 10 de carbón) y enciende el faro."
			btn_faro.pressed.connect(_on_send_faro.bind(island.island_id))
			btn_hbox.add_child(btn_faro)
		elif st == "encendido":
			var lit_lbl := Label.new()
			lit_lbl.text = "🗼 Faro encendido"
			lit_lbl.add_theme_font_size_override("font_size", 11)
			lit_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
			btn_hbox.add_child(lit_lbl)

	return card

# ── Callbacks de botones ───────────────────────────────────────────────────────

func _switch_tab(tab: Tab) -> void:
	_active_tab = tab
	for i in _content_stack.size():
		_content_stack[i].visible = (i == int(tab))
	for i in _tab_btns.size():
		var is_active_tab: bool = (i == int(tab))
		var tb: Button = _tab_btns[i]
		var ts := StyleBoxFlat.new()
		ts.set_corner_radius_all(6)
		ts.set_border_width_all(1)
		ts.content_margin_left = 10; ts.content_margin_right = 10
		ts.content_margin_top = 4; ts.content_margin_bottom = 4
		if is_active_tab:
			ts.bg_color = Color(0.12, 0.22, 0.38, 0.95)
			ts.border_color = C_BLUE
			tb.add_theme_color_override("font_color", C_BLUE)
		else:
			ts.bg_color = Color(0.08, 0.08, 0.10, 0.80)
			ts.border_color = Color(0.35, 0.35, 0.40, 0.5)
			tb.add_theme_color_override("font_color", C_DIM)
		tb.add_theme_stylebox_override("normal", ts)
		tb.add_theme_stylebox_override("hover", ts)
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

func _on_send_trade(island_id: int) -> void:
	var bm := _get_boat_manager()
	if not bm or not _building:
		return
	# Tomar el primer barco mercante disponible en el muelle
	var my_boats: Array[BoatInstance] = bm.get_boats_at_dock(_building)
	var merchant: BoatInstance = null
	for b in my_boats:
		if b.data.get("can_trade", false) and b.is_available():
			merchant = b
			break
	if not merchant:
		var gm = h.get_node_or_null("/root/GameManager3D") if h else null
		if gm: gm.game_notification.emit("⛵ No hay barcos mercantes disponibles", "warning")
		return
	# Cargo por defecto: usar lo que hay en el muelle
	var cargo: Dictionary = {}
	if _building and _building.stored:
		for res in ["planks", "wood", "stone", "iron_ingot"]:
			var amt: int = _building.stored.get(res, 0)
			if amt > 0:
				cargo[res] = mini(amt, 30)
	bm.order_trade_expedition(merchant, island_id, cargo)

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

func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(10)
	s.set_border_width_all(2)
	s.border_color = border
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.35, 0.45, 0.60, 0.45))
	sep.add_theme_constant_override("separation", 3)
	return sep

func _make_close_button() -> Button:
	var btn := Button.new()
	btn.text = "✕"
	btn.custom_minimum_size = Vector2(28, 28)
	btn.add_theme_font_size_override("font_size", 14)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.22, 0.07, 0.07, 0.85)
	s.set_corner_radius_all(6)
	s.set_border_width_all(1)
	s.border_color = Color(0.7, 0.3, 0.2, 0.6)
	btn.add_theme_stylebox_override("normal", s)
	var sh := s.duplicate()
	sh.bg_color = Color(0.35, 0.10, 0.10, 1.0)
	sh.border_color = Color(1.0, 0.4, 0.3, 1.0)
	btn.add_theme_stylebox_override("hover", sh)
	btn.add_theme_color_override("font_color", C_RED)
	return btn

func _make_tab_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 11)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.08, 0.10, 0.80)
	s.set_corner_radius_all(6)
	s.set_border_width_all(1)
	s.border_color = Color(0.35, 0.35, 0.40, 0.5)
	s.content_margin_left = 10; s.content_margin_right = 10
	s.content_margin_top = 4; s.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", s)
	btn.add_theme_stylebox_override("hover", s)
	btn.add_theme_color_override("font_color", C_DIM)
	return btn

func _make_order_button(label: String, desc: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.tooltip_text = desc
	btn.custom_minimum_size = Vector2(0, 36)
	btn.add_theme_font_size_override("font_size", 13)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(8)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 12; s.content_margin_right = 12
	s.content_margin_top = 6; s.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", s)
	var sh := s.duplicate()
	sh.bg_color = bg.lightened(0.15)
	sh.border_color = border.lightened(0.2)
	btn.add_theme_stylebox_override("hover", sh)
	btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.78))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.90))
	return btn

func _make_action_button(label: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.add_theme_font_size_override("font_size", 11)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.set_border_width_all(1)
	s.border_color = border
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 4; s.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", s)
	var sh := s.duplicate()
	sh.bg_color = bg.lightened(0.12)
	sh.border_color = border.lightened(0.15)
	btn.add_theme_stylebox_override("hover", sh)
	btn.add_theme_color_override("font_color", Color(0.90, 0.90, 0.80))
	return btn

func _make_bar_bg(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(4)
	s.set_border_width_all(1)
	s.border_color = Color(0.25, 0.25, 0.30, 0.5)
	return s

func _make_bar_fill(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(3)
	return s
