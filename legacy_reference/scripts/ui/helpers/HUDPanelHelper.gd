class_name HUDPanelHelper
extends RefCounted

const ICON_DIR := "res://assets/ui/icons/resources/"
static var _icon_cache: Dictionary = {}

static var RESOURCE_NAMES: Dictionary = {
	"wood": "Madera", "stone": "Piedra", "charcoal": "Carbón",
	"planks": "Tablas", "iron_ore": "Hierro crudo", "iron_ingot": "Lingote de hierro",
	"gold_ore": "Oro crudo", "gold_ingot": "Lingote de oro",
	"water": "Agua",
	"berries": "Bayas", "apple": "Manzanas",
	"raw_meat": "Carne cruda",
	"bread": "Pan", "vegetable": "Verduras", "fish": "Pescado",
	"smoked_meat": "Carne ahumada", "stew": "Estofado", "food": "Raciones",
	"pine_seed": "Semilla pino", "oak_seed": "Semilla roble", "birch_seed": "Semilla abedul",
	"hide": "Piel", "leather": "Cuero", "tools": "Herramientas",
	"flour": "Harina", "wheat_grain": "Trigo",
	"salt": "Sal", "sal_de_luz": "Sal-de-luz", "whale_oil": "Aceite de ballena",
	"herbs": "Hierbas", "gold": "Oro",
}

static var RESOURCE_ICON_FILES: Dictionary = {
	"wood": "icon_wood_resource.png", "stone": "icon_stone_resource.png",
	"charcoal": "icon_charcoal_resource.png", "planks": "icon_planks_resource.png",
	"iron_ore": "icon_iron_ore_resource.png", "iron_ingot": "icon_iron_ingot_resource.png",
	"water": "icon_water_resource.png",
	"berries": "icon_berries_resource.png", "apple": "icon_apple_resource.png",
	"smoked_meat": "icon_smoked_meat_resource.png", "raw_meat": "icon_raw_meat_resource.png",
	"bread": "icon_bread_resource.png",
	"vegetable": "icon_vegetable_resource.png", "fish": "icon_fish_resource.png",
	"stew": "icon_stew_resource.png",
	"food": "icon_food_resource.png",
	"pine_seed": "icon_pine_seed_resource.png", "oak_seed": "icon_oak_seed_resource.png", "birch_seed": "icon_birch_seed_resource.png",
	# Íconos pintados (tools/blender/salmar_iconos.py, modo «recursos»)
	"gold_ore": "icon_gold_ore_resource.png", "gold_ingot": "icon_gold_ingot_resource.png",
	"hide": "icon_hide_resource.png", "leather": "icon_leather_resource.png", "tools": "icon_tools_resource.png",
	"flour": "icon_flour_resource.png", "wheat_grain": "icon_wheat_grain_resource.png",
	"salt": "icon_salt_resource.png", "sal_de_luz": "icon_sal_de_luz_resource.png",
	"whale_oil": "icon_whale_oil_resource.png", "herbs": "icon_herbs_resource.png", "gold": "icon_gold_resource.png",
}

static var RESOURCE_EMOJI: Dictionary = {
	"wood": "🪵", "stone": "🪨", "charcoal": "🔥", "planks": "🪚",
	"iron_ore": "⚙️", "iron_ingot": "🔩", "gold_ore": "✨", "gold_ingot": "🪩", "water": "💧",
	"berries": "🫐", "apple": "🍎",
	"raw_meat": "🥩", "bread": "🍞",
	"vegetable": "🥕", "fish": "🐟", "smoked_meat": "🥓", "stew": "🍲",
	"food": "🍖",
	"pine_seed": "🌰", "oak_seed": "🌰", "birch_seed": "🌰",
	"hide": "🦌", "leather": "🧶", "tools": "🔧",
	"flour": "🌾", "wheat_grain": "🌾",
}

var h: Variant
var _gm: Node = null
var _bm: Node = null
var _vm: Node = null
var _fm: Node = null
var _farm_mgr_cache: Node = null

func _get_farm_manager() -> Node:
	"""Obtener FarmManager (NO confundir con _fm que es FoodManager)."""
	if _farm_mgr_cache and is_instance_valid(_farm_mgr_cache):
		return _farm_mgr_cache
	var svc = h.get_node_or_null("/root/Services") if h else null
	if svc and "farm_manager" in svc:
		_farm_mgr_cache = svc.farm_manager
	else:
		_farm_mgr_cache = h.get_node_or_null("/root/Main/FarmManager") if h else null
	return _farm_mgr_cache

static func _get_icon(res_key: String) -> Texture2D:
	"""Get cached icon texture for a resource key."""
	if _icon_cache.has(res_key):
		return _icon_cache[res_key]
	var file_name: String = RESOURCE_ICON_FILES.get(res_key, "")
	if file_name == "":
		_icon_cache[res_key] = null
		return null
	var path: String = ICON_DIR + file_name
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_icon_cache[res_key] = tex
		return tex
	_icon_cache[res_key] = null
	return null

func _init(hud) -> void:
	h = hud

func cache_services() -> void:
	"""Llamar después de _ready del HUD (los nodos ya existen)."""
	var svc = h.get_node_or_null("/root/Services")
	if svc:
		_gm = svc.game_manager
		_bm = svc.building_manager
		_vm = svc.villager_manager
		_fm = svc.food_manager if "food_manager" in svc else null
	if not _gm: _gm = h.get_node_or_null("/root/GameManager3D")
	if not _bm: _bm = h.get_node_or_null("/root/Main/BuildingManager")
	if not _vm: _vm = h.get_node_or_null("/root/Main/VillagerManager")
	if not _fm: _fm = h.get_node_or_null("/root/Main/FoodManager")

func show_building_info(building) -> void:
	_tidy_separators.call_deferred()
	h._selected_villager = null
	h._selected_building = building
	h._panel_visible = true
	h._villager_panel.visible = true
	
	var data: Dictionary = building.data
	var is_camp: bool = building.type == "camp"
	
	if OS.is_debug_build():
		print("[UI DEBUG] Abriendo ", building.type, " -> Inventory/Stored real: ", building.stored)
	
	_set_header(String(data.get("name", "Edificio")), h.building_icon(building.type), String(data.get("icon", "🏠")))
	# Antes decía "Tipo: storehouse" (la clave interna). Ahora, para qué sirve y
	# cuántos trabajan; la descripción es la misma del menú de construcción.
	var max_w: int = int(building.max_workers_override) if building.max_workers_override >= 0 else int(data.get("max_workers", data.get("workers", 0)))
	_set_line(h.vp_job, ("Trabajadores: %d de %d" % [building.workers.size(), max_w]) if max_w > 0 else "", null)
	var desc: String = String(data.get("description", ""))
	if desc == "" and "_build_descriptions" in h: desc = String(h._build_descriptions.get(building.type, ""))
	h.vp_trait.text = desc
	h.vp_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hide_empty_lines()
	
	var status_parts: Array[String] = []
	if building.active:
		status_parts.append("En uso")
	else:
		status_parts.append("Sin usar")
	
	if is_camp:
		_build_camp_status(status_parts, building)
	else:
		_build_other_status(status_parts, building, data)
	
	h.vp_state.text = "\n".join(status_parts)
	h.vp_sick.visible = false
	h.vp_pregnant.visible = false
	_set_family_visible(false)
	
	h._bars_container.visible = false
	h.buffs_container.visible = false
	for child in h._inv_container.get_children():
		h._inv_container.remove_child(child)
		child.queue_free()
	
	var btype: String = building.type
	# Mostrar inventario visual para edificios con storage
	var storage_data: Dictionary = data.get("storage", {})
	if not storage_data.is_empty():
		_add_visual_inventory(building, data)
	
	if not is_camp:
		_build_worker_controls(building)
		if building.type in ["miner_hut", "smelter"]:
			_build_resource_filter(building)
		if building.type == "farm":
			_build_farm_crop_selector(building)
		if building.type == "watchtower" and building.active:
			_build_night_guard_button(building)
		if building.type == "palisade_gate" and building.active:
			_build_gate_toggle_button(building)
		_build_demolish_button(building)

func refresh_building_info(building) -> void:
	"""Actualizar solo textos del panel, SIN recrear botones (evita parpadeo)."""
	if building.is_empty(): return
	
	var data: Dictionary = building.data
	var is_camp: bool = building.type == "camp"
	
	var status_parts: Array[String] = []
	if building.active:
		status_parts.append("En uso")
	else:
		status_parts.append("Sin usar")
	
	if is_camp:
		_build_camp_status(status_parts, building)
	else:
		_build_other_status(status_parts, building, data)
	
	h.vp_state.text = "\n".join(status_parts)
	
	var storage_data: Dictionary = data.get("storage", {})
	if not storage_data.is_empty():
		_refresh_visual_inventory(building, data)
	
	if not is_camp:
		var max_w: int = data.get("max_workers", data.workers)
		if max_w > 0:
			var bm_node = _bm
			var current_max: int = max_w
			if bm_node and bm_node.has_method("get_max_workers"):
				current_max = bm_node.get_max_workers(building)
			var btn_m: Button = h._inv_container.get_node_or_null("WorkerControls/BtnWorkerMinus")
			var btn_p: Button = h._inv_container.get_node_or_null("WorkerControls/BtnWorkerPlus")
			var lbl_c: Label = h._inv_container.get_node_or_null("WorkerControls/LblWorkerCount")
			if btn_m: btn_m.disabled = current_max <= 0
			if btn_p: btn_p.disabled = current_max >= max_w
			if lbl_c: lbl_c.text = "🛠️ %d" % current_max

func _build_camp_status(parts: Array[String], _building) -> void:
	parts.append("")
	parts.append("LA ALDEA")
	var vm = _vm
	if vm:
		parts.append("Población: %d" % vm.get_population())
		var m_total: float = 0.0
		var m_count: int = 0
		for v in vm.villagers:
			if is_instance_valid(v) and v.needs:
				m_total += v.needs.happiness
				m_count += 1
		var avg_morale: float = m_total / maxf(m_count, 1)
		parts.append("Ánimo: %d %%" % int(avg_morale))
	var bm_node = _bm
	if bm_node: parts.append("Lugar en las casas: %d" % bm_node.get_housing_cap())

func _build_other_status(parts: Array[String], building, data: Dictionary) -> void:
	var occs: Array = building.occupants
	if not occs.is_empty():
		var provides: Dictionary = data.get("provides", {})
		var max_housing: int = provides.get("housing", 0)
		if max_housing > 0:
			parts.append("Viven %d de %d" % [occs.size(), max_housing])
		else:
			pass # Occupants en edificio sin housing — ignorar
	
	var workers: Array = building.workers
	var max_w: int = data.workers
	if max_w > 0:
		var valid_w: int = 0
		var worker_details: Array = []
		for w in workers:
			if is_instance_valid(w) and w.is_alive:
				valid_w += 1
				worker_details.append("%s(job=%s)" % [w.villager_name, w.job])
			else:
				worker_details.append("<inválido/muerto>")
		if valid_w > 0:
			var names: Array[String] = []
			for w in workers:
				if is_instance_valid(w) and w.is_alive:
					names.append(w.villager_name)
			parts.append("Trabajan: %s" % ", ".join(names))
	
	var btype: String = building.type
	if btype == "farm":
		_build_farm_status(parts, building, data)
		return
	
	var stored: Dictionary = building.stored
	if btype not in ["storehouse", "granary", "house", "stone_house", "hut"]:
		if not stored.is_empty():
			var storage_data: Dictionary = data.get("storage", {})
			var food_types: Array[String] = ResourceManager.FOOD_TYPES
			for res in stored:
				if res == "reserved_food": continue
				if res in food_types and not storage_data.has(res):
					continue
				else:
					if stored[res] > 0 or storage_data.has(res):
						# Lo que tiene lugar propio ya está en el inventario con íconos, abajo.
						if storage_data.has(res): continue
						parts.append("%s: %d" % [RESOURCE_NAMES.get(res, res), stored[res]])
	
	# ── Supply status para edificios de producción ────────────────────
	var supply_data: Dictionary = data.get("supply", {})
	if not supply_data.is_empty():
		var supply_status: String = data.get("supply_status", "empty")
		var status_text: String = "vacío"
		if supply_status == "full":
			status_text = "completo"
		elif supply_status == "partial":
			status_text = "a medias"
		elif supply_status == "paused":
			status_text = "en pausa, la aldea tiene de sobra"
		parts.append("")
		parts.append("Abastecimiento: %s" % status_text)
		for res_key in supply_data:
			var target: int = supply_data[res_key]
			var current: int = stored.get(res_key, 0)
			var res_name: String = RESOURCE_NAMES.get(res_key, res_key)
			parts.append("· %s: %d de %d" % [res_name, current, target])
	
	if data.has("work_radius"):
		var radius: float = data.get("work_radius", 25.0)
		parts.append("")
		parts.append("Trabaja hasta %.0f m alrededor" % radius)
		h._selected_building = building

func _add_visual_inventory(building, data: Dictionary) -> void:
	"""Build a rich visual inventory panel with icon textures."""
	var stored: Dictionary = building.stored
	var storage_data: Dictionary = data.get("storage", {})
	var food_types: Array[String] = ResourceManager.FOOD_TYPES
	# El título "Inventario" ya está en el panel (InvTitle): antes salía dos veces.
	
	var material_keys: Array[String] = []
	var food_keys: Array[String] = []
	var food_total: int = 0
	var food_cap: int = storage_data.get("food", 0)
	
	var all_keys: Array = []
	for k in storage_data:
		if k not in all_keys:
			all_keys.append(k)
	for k in stored:
		if k not in all_keys and k != "reserved_food":
			all_keys.append(k)
	
	for res in all_keys:
		if res == "reserved_food": continue
		if res == "food":
			food_cap = storage_data.get("food", food_cap)
			continue
		if res in food_types:
			if storage_data.has(res):
				material_keys.append(res)
			else:
				var qty: int = stored.get(res, 0)
				food_total += qty
				if qty > 0:
					food_keys.append(res)
		else:
			if res != "water":
				material_keys.append(res)
	
	for ft in food_types:
		var qty: int = stored.get(ft, 0)
		if qty > 0 and ft not in food_keys and not storage_data.has(ft):
			food_total += qty
			food_keys.append(ft)
	
	if material_keys.size() > 0:
		for res in material_keys:
			var qty: int = stored.get(res, 0)
			var cap: int = storage_data.get(res, 99)
			_add_resource_row(res, qty, cap)
	
	var water_qty: int = stored.get("water", 0)
	if water_qty > 0 or storage_data.has("water"):
		var water_cap: int = storage_data.get("water", 40)
		_add_resource_row("water", water_qty, water_cap)
	
	if food_cap > 0 or food_total > 0:
		_add_section_header("Alimentos  ·  %d de %d" % [food_total, food_cap])
		
		if food_keys.size() > 0:
			for ft in food_keys:
				var qty: int = stored.get(ft, 0)
				if qty > 0:
					_add_resource_row(ft, qty, -1)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "  (Sin alimentos)"
			empty_lbl.add_theme_font_size_override("font_size", 10)
			empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
			h._inv_container.add_child(empty_lbl)

func _add_section_header(title: String) -> void:
	"""Encabezado de un grupo del inventario: Cinzel chico y una raya de bronce."""
	h._inv_container.add_child(UIStyle.rule(0.4))
	var lbl := Label.new()
	if title.begins_with("Alimentos"):
		lbl.name = "FoodSectionHeader"
	lbl.text = title.to_upper()
	var f := UIStyle.title_font()
	if f: lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.80, 0.65, 0.38))
	h._inv_container.add_child(lbl)

func _add_resource_row(res_key: String, qty: int, cap: int) -> void:
	"""Add a resource row with icon texture, name, amount, and optional progress bar."""
	var row_panel := PanelContainer.new()
	row_panel.name = "ResRow_%s" % res_key
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.12, 0.10, 0.07, 0.4)
	row_style.set_corner_radius_all(4)
	row_style.content_margin_left = 6
	row_style.content_margin_right = 6
	row_style.content_margin_top = 2
	row_style.content_margin_bottom = 2
	row_panel.add_theme_stylebox_override("panel", row_style)
	
	var inner_row := HBoxContainer.new()
	inner_row.add_theme_constant_override("separation", 6)
	row_panel.add_child(inner_row)
	
	var tex: Texture2D = _get_icon(res_key)
	if tex:
		var icon_rect := TextureRect.new()
		icon_rect.texture = tex
		icon_rect.custom_minimum_size = Vector2(24, 24)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		inner_row.add_child(icon_rect)
	else:
		var emoji_lbl := Label.new()
		emoji_lbl.text = RESOURCE_EMOJI.get(res_key, "📦")
		emoji_lbl.add_theme_font_size_override("font_size", 16)
		emoji_lbl.custom_minimum_size = Vector2(24, 24)
		inner_row.add_child(emoji_lbl)
	
	var name_lbl := Label.new()
	name_lbl.text = RESOURCE_NAMES.get(res_key, res_key.replace("_", " ").capitalize())
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.65))
	name_lbl.custom_minimum_size.x = 70
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_row.add_child(name_lbl)
	
	if cap > 0:
		var bar_container := VBoxContainer.new()
		bar_container.custom_minimum_size.x = 80
		bar_container.add_theme_constant_override("separation", 1)
		
		var amount_lbl := Label.new()
		amount_lbl.name = "AmountLbl"
		amount_lbl.text = "%d / %d" % [qty, cap]
		amount_lbl.add_theme_font_size_override("font_size", 10)
		amount_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		
		var fill_pct: float = float(qty) / maxf(cap, 1)
		if fill_pct >= 0.9:
			amount_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
		elif fill_pct >= 0.5:
			amount_lbl.add_theme_color_override("font_color", Color(0.7, 0.85, 0.6))
		elif qty > 0:
			amount_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.65))
		else:
			amount_lbl.add_theme_color_override("font_color", Color(0.5, 0.45, 0.38))
		bar_container.add_child(amount_lbl)
		
		var bar_bg := ColorRect.new()
		bar_bg.custom_minimum_size = Vector2(80, 4)
		bar_bg.color = Color(0.15, 0.12, 0.08, 0.8)
		
		var bar_fill := ColorRect.new()
		bar_fill.name = "BarFill"
		var bar_w: float = clampf(fill_pct * 80.0, 0.0, 80.0)
		bar_fill.custom_minimum_size = Vector2(bar_w, 4)
		bar_fill.size = Vector2(bar_w, 4)
		
		if fill_pct >= 0.9:
			bar_fill.color = Color(0.95, 0.78, 0.25)
		elif fill_pct >= 0.5:
			bar_fill.color = Color(0.45, 0.75, 0.35)
		elif fill_pct > 0.15:
			bar_fill.color = Color(0.85, 0.6, 0.2)
		else:
			bar_fill.color = Color(0.7, 0.3, 0.2)
		
		bar_bg.add_child(bar_fill)
		bar_container.add_child(bar_bg)
		inner_row.add_child(bar_container)
	else:
		var amount_lbl := Label.new()
		amount_lbl.name = "AmountLbl"
		amount_lbl.text = "×%d" % qty
		amount_lbl.add_theme_font_size_override("font_size", 12)
		amount_lbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
		amount_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount_lbl.custom_minimum_size.x = 40
		inner_row.add_child(amount_lbl)
	
	h._inv_container.add_child(row_panel)

func _refresh_visual_inventory(building, data: Dictionary) -> void:
	"""Update visual inventory rows in-place without recreating nodes.
	Finds existing ResRow_<key> nodes and updates their AmountLbl text/color
	and BarFill width/color. If structure changed (new food appeared), do full rebuild."""
	var stored: Dictionary = building.stored
	var storage_data: Dictionary = data.get("storage", {})
	var food_types: Array[String] = ResourceManager.FOOD_TYPES
	var needs_rebuild: bool = false
	
	var all_keys: Array = []
	for k in storage_data:
		if k not in all_keys: all_keys.append(k)
	for k in stored:
		if k not in all_keys and k != "reserved_food": all_keys.append(k)
	
	var food_total: int = 0
	var food_cap: int = storage_data.get("food", 0)
	
	for res in all_keys:
		if res == "reserved_food" or res == "food": continue
		if res in food_types and not storage_data.has(res):
			var qty: int = stored.get(res, 0)
			food_total += qty
			if qty > 0:
				var row: PanelContainer = h._inv_container.get_node_or_null("ResRow_%s" % res)
				if row:
					_update_row_values(row, qty, -1)
				else:
					needs_rebuild = true
		else:
			var qty: int = stored.get(res, 0)
			var cap: int = storage_data.get(res, 99)
			var row: PanelContainer = h._inv_container.get_node_or_null("ResRow_%s" % res)
			if row:
				_update_row_values(row, qty, cap)
	
	for ft in food_types:
		var qty: int = stored.get(ft, 0)
		if qty > 0 and ft not in all_keys and not storage_data.has(ft):
			food_total += qty
			var row: PanelContainer = h._inv_container.get_node_or_null("ResRow_%s" % ft)
			if row:
				_update_row_values(row, qty, -1)
			else:
				needs_rebuild = true
	
	var water_qty: int = stored.get("water", 0)
	var water_row: PanelContainer = h._inv_container.get_node_or_null("ResRow_water")
	if water_row:
		var water_cap: int = storage_data.get("water", 40)
		_update_row_values(water_row, water_qty, water_cap)
	
	var food_header: Label = h._inv_container.get_node_or_null("FoodSectionHeader")
	if food_header and (food_cap > 0 or food_total > 0):
		food_header.text = "ALIMENTOS  ·  %d DE %d" % [food_total, food_cap]
	
	for child in h._inv_container.get_children():
		if child.name.begins_with("ResRow_"):
			var key: String = child.name.substr(7)
			# Una comida que se acabó saca su fila (reconstruyendo el panel), salvo que el
			# edificio la declare en su almacenaje: esas filas existen aunque estén en 0 y
			# el panel se reconstruía entero cada medio segundo (parpadeo, y se borraba
			# "Reubicar zona").
			if key in food_types and stored.get(key, 0) <= 0 and not storage_data.has(key):
				needs_rebuild = true
				break
	
	if needs_rebuild:
		show_building_info(building)

func _update_row_values(row_panel: PanelContainer, qty: int, cap: int) -> void:
	"""Update amount label and progress bar of an existing resource row."""
	var amount_lbl: Label = _find_child_recursive(row_panel, "AmountLbl")
	if not amount_lbl: return
	
	if cap > 0:
		amount_lbl.text = "%d / %d" % [qty, cap]
		var fill_pct: float = float(qty) / maxf(cap, 1)
		
		if fill_pct >= 0.9:
			amount_lbl.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
		elif fill_pct >= 0.5:
			amount_lbl.add_theme_color_override("font_color", Color(0.7, 0.85, 0.6))
		elif qty > 0:
			amount_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.65))
		else:
			amount_lbl.add_theme_color_override("font_color", Color(0.5, 0.45, 0.38))
		
		var bar_fill: ColorRect = _find_child_recursive(row_panel, "BarFill")
		if bar_fill:
			var bar_w: float = clampf(fill_pct * 80.0, 0.0, 80.0)
			bar_fill.custom_minimum_size.x = bar_w
			bar_fill.size.x = bar_w
			if fill_pct >= 0.9:
				bar_fill.color = Color(0.95, 0.78, 0.25)
			elif fill_pct >= 0.5:
				bar_fill.color = Color(0.45, 0.75, 0.35)
			elif fill_pct > 0.15:
				bar_fill.color = Color(0.85, 0.6, 0.2)
			else:
				bar_fill.color = Color(0.7, 0.3, 0.2)
	else:
		amount_lbl.text = "×%d" % qty

func _find_child_recursive(node: Node, child_name: String) -> Node:
	"""Find a child node by name recursively."""
	for child in node.get_children():
		if child.name == child_name:
			return child
		var _found: Node = _find_child_recursive(child, child_name)
		if _found: return _found
	return null

func _build_farm_status(parts: Array[String], building, data: Dictionary) -> void:
	"""Mostrar info detallada de la granja estilo Farthest Frontier."""
	var farm_mgr = _get_farm_manager()
	if not farm_mgr:
		parts.append("❌ FarmManager no encontrado")
		return
	
	var farm_idx: int = farm_mgr.get_farm_for_building(building)
	if farm_idx < 0:
		parts.append("🌾 Granja sin campo asignado")
		parts.append("(Completa la construcción)")
		return
	
	var info: Dictionary = farm_mgr.get_farm_info(farm_idx)
	if info.is_empty(): return
	
	var stored: Dictionary = building.stored
	var food_stored: int = 0
	for ft in ResourceManager.FOOD_TYPES:
		food_stored += stored.get(ft, 0)
	var food_cap: int = data.get("storage", {}).get("food", 40)
	parts.append("🍖 Comida: %d/%d" % [food_stored, food_cap])
	
	parts.append("")
	parts.append("━━━ 🌾 Estado del Campo ━━━")
	parts.append("📐 %d parcelas totales" % info["total_plots"])
	
	var counts: Array[String] = []
	if info["fallow"] > 0: counts.append("🟤 Barbecho: %d" % info["fallow"])
	if info["tilled"] > 0: counts.append("🟫 Aradas: %d" % info["tilled"])
	if info["planted"] > 0: counts.append("🌱 Sembradas: %d" % info["planted"])
	if info["growing"] > 0: counts.append("🌿 Creciendo: %d" % info["growing"])
	if info["ready"] > 0: counts.append("✨ LISTAS: %d" % info["ready"])
	if info["rotten"] > 0: counts.append("💀 Podridas: %d" % info["rotten"])
	for c in counts: parts.append("  %s" % c)
	
	parts.append("")
	parts.append("💧 Humedad promedio: %d%%" % info["avg_moisture"])
	parts.append("🌿 Fertilidad promedio: %d%%" % info["avg_fertility"])
	if info["is_raining"]:
		parts.append("🌧️ ¡Está lloviendo!")
	else:
		var rain_hours: Dictionary = info.get("rain_hours", {})
		if not rain_hours.is_empty():
			parts.append("🌧️ Lluvia: %02d:00 — %02d:00" % [
				int(rain_hours.get("start", 0)), int(rain_hours.get("end", 0))])
		else:
			parts.append("☀️ Sin lluvia hoy")
	
	parts.append("")
	parts.append("━━━ 🌱 Cultivo Seleccionado ━━━")
	parts.append("  %s %s" % [info["selected_crop_icon"], info["selected_crop_name"]])
	
	parts.append("")
	parts.append("━━━ 🌰 Semillas ━━━")
	for ct in farm_mgr.seeds:
		var count: int = farm_mgr.seeds[ct]
		var crop: Dictionary = CropDatabase.get_crop(ct)
		if not crop.is_empty():
			parts.append("  %s %s: %d" % [crop.get("icon", "🌱"), crop.get("name", ct), count])

func _build_farm_crop_selector(building) -> void:
	"""Crear botones para seleccionar cultivo (se agrega al inv_container)."""
	var farm_mgr = _get_farm_manager()
	if not farm_mgr: return
	
	var farm_idx: int = farm_mgr.get_farm_for_building(building)
	if farm_idx < 0: return
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	var section_lbl := Label.new()
	section_lbl.text = "🌱 Elegir Cultivo"
	section_lbl.add_theme_font_size_override("font_size", 11)
	section_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	section_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(section_lbl)
	
	var gm = _gm
	var current_season: int = gm.season if gm else 0
	
	for crop_type in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_type]
		var valid: bool = CropDatabase.is_valid_season(crop_type, current_season)
		var seeds_count: int = farm_mgr.seeds.get(crop_type, 0)
		var selected: bool = farm_mgr.farms[farm_idx].selected_crop == crop_type
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 28)
		var icon: String = crop.get("icon", "🌱")
		var name: String = crop.get("name", crop_type)
		var season_mark: String = "✅" if valid else "❌"
		btn.text = "%s %s %s — 🌰%d" % [icon, name, season_mark, seeds_count]
		btn.add_theme_font_size_override("font_size", 10)
		
		var btn_style := StyleBoxFlat.new()
		btn_style.set_corner_radius_all(6)
		btn_style.set_border_width_all(1)
		if selected:
			btn_style.bg_color = Color(0.15, 0.3, 0.10, 0.95)
			btn_style.border_color = Color(0.5, 0.9, 0.3, 0.9)
			btn.add_theme_color_override("font_color", Color(0.7, 1.0, 0.5))
		elif valid and seeds_count > 0:
			btn_style.bg_color = Color(0.12, 0.15, 0.08, 0.85)
			btn_style.border_color = Color(0.4, 0.5, 0.2, 0.6)
			btn.add_theme_color_override("font_color", Color(0.85, 0.85, 0.7))
		else:
			btn_style.bg_color = Color(0.1, 0.08, 0.06, 0.7)
			btn_style.border_color = Color(0.3, 0.25, 0.15, 0.4)
			btn.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
		
		btn.add_theme_stylebox_override("normal", btn_style)
		var hover := btn_style.duplicate()
		hover.bg_color = btn_style.bg_color.lightened(0.1)
		hover.border_color = btn_style.border_color.lightened(0.2)
		btn.add_theme_stylebox_override("hover", hover)
		
		btn.disabled = not valid or seeds_count <= 0
		btn.pressed.connect(_on_crop_selected.bind(farm_idx, crop_type))
		h._inv_container.add_child(btn)
	
	var btn_none := Button.new()
	btn_none.text = "🚫 Sin cultivo (barbecho)"
	btn_none.custom_minimum_size = Vector2(0, 26)
	btn_none.add_theme_font_size_override("font_size", 9)
	var none_style := StyleBoxFlat.new()
	none_style.bg_color = Color(0.15, 0.10, 0.08, 0.7)
	none_style.set_corner_radius_all(6)
	none_style.set_border_width_all(1)
	none_style.border_color = Color(0.4, 0.3, 0.2, 0.5)
	btn_none.add_theme_stylebox_override("normal", none_style)
	btn_none.add_theme_color_override("font_color", Color(0.7, 0.5, 0.4))
	btn_none.pressed.connect(_on_crop_selected.bind(farm_idx, ""))
	h._inv_container.add_child(btn_none)

func _on_crop_selected(farm_idx: int, crop_type: String) -> void:
	"""Callback: jugador eligió un cultivo."""
	var farm_mgr = _get_farm_manager()
	if not farm_mgr: return
	farm_mgr.set_farm_crop(farm_idx, crop_type)
	
	var gm = _gm
	if gm:
		if crop_type == "":
			gm.game_notification.emit("🌾 Granja en barbecho (sin cultivo)", "info")
		else:
			var crop: Dictionary = CropDatabase.get_crop(crop_type)
			gm.game_notification.emit(
				"%s Cultivo seleccionado: %s" % [crop.get("icon", "🌱"), crop.get("name", "")], "success")
	
	if h._selected_building != null:
		show_building_info(h._selected_building)

func _build_worker_controls(building) -> void:
	"""Crear botones +/- trabajadores para edificios productivos."""
	var data: Dictionary = building.data
	var absolute_max: int = data.get("max_workers", data.workers)
	if absolute_max <= 0: return
	
	var bm_node = _bm
	var current_max: int = absolute_max
	if bm_node and bm_node.has_method("get_max_workers"):
		current_max = bm_node.get_max_workers(building)
	
	var current_workers: Array = building.workers
	var valid_count: int = 0
	for w in current_workers:
		if is_instance_valid(w) and w.is_alive:
			valid_count += 1
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	var section_lbl := Label.new()
	section_lbl.text = "🛠️ Trabajadores (%d/%d)" % [valid_count, current_max]
	section_lbl.add_theme_font_size_override("font_size", 11)
	section_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	section_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(section_lbl)
	
	var controls_hbox := HBoxContainer.new()
	controls_hbox.name = "WorkerControls"
	controls_hbox.add_theme_constant_override("separation", 6)
	controls_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	
	var btn_minus := Button.new()
	btn_minus.name = "BtnWorkerMinus"
	btn_minus.text = "−"
	btn_minus.custom_minimum_size = Vector2(32, 32)
	btn_minus.add_theme_font_size_override("font_size", 16)
	btn_minus.disabled = current_max <= 0
	var minus_style := StyleBoxFlat.new()
	minus_style.bg_color = Color(0.25, 0.08, 0.08, 0.9)
	minus_style.set_corner_radius_all(8)
	minus_style.set_border_width_all(1)
	minus_style.border_color = Color(0.8, 0.3, 0.3, 0.7)
	btn_minus.add_theme_stylebox_override("normal", minus_style)
	var minus_hover := minus_style.duplicate()
	minus_hover.bg_color = Color(0.35, 0.1, 0.1, 1.0)
	minus_hover.border_color = Color(1.0, 0.4, 0.4, 1.0)
	btn_minus.add_theme_stylebox_override("hover", minus_hover)
	btn_minus.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
	btn_minus.pressed.connect(_on_worker_change.bind(building, -1))
	controls_hbox.add_child(btn_minus)
	
	var lbl_count := Label.new()
	lbl_count.name = "LblWorkerCount"
	lbl_count.text = "🛠️ %d" % current_max
	lbl_count.add_theme_font_size_override("font_size", 16)
	lbl_count.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	lbl_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_count.custom_minimum_size.x = 50
	controls_hbox.add_child(lbl_count)
	
	var btn_plus := Button.new()
	btn_plus.name = "BtnWorkerPlus"
	btn_plus.text = "+"
	btn_plus.custom_minimum_size = Vector2(32, 32)
	btn_plus.add_theme_font_size_override("font_size", 16)
	btn_plus.disabled = current_max >= absolute_max
	var plus_style := StyleBoxFlat.new()
	plus_style.bg_color = Color(0.08, 0.2, 0.08, 0.9)
	plus_style.set_corner_radius_all(8)
	plus_style.set_border_width_all(1)
	plus_style.border_color = Color(0.3, 0.7, 0.3, 0.7)
	btn_plus.add_theme_stylebox_override("normal", plus_style)
	var plus_hover := plus_style.duplicate()
	plus_hover.bg_color = Color(0.1, 0.3, 0.1, 1.0)
	plus_hover.border_color = Color(0.4, 0.9, 0.4, 1.0)
	btn_plus.add_theme_stylebox_override("hover", plus_hover)
	btn_plus.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	btn_plus.pressed.connect(_on_worker_change.bind(building, 1))
	controls_hbox.add_child(btn_plus)
	
	h._inv_container.add_child(controls_hbox)
	
	var hint_lbl := Label.new()
	hint_lbl.add_theme_font_size_override("font_size", 8)
	hint_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if current_max == 0:
		hint_lbl.text = "Ponlo en 1+ para reanudar"
	else:
		hint_lbl.text = "Máximo %d trabajadores  |  0 = pausar" % absolute_max
	h._inv_container.add_child(hint_lbl)

func _on_worker_change(building, delta: int) -> void:
	"""Callback de botones +/- trabajadores."""
	var bm_node = _bm
	if not bm_node or not bm_node.has_method("set_max_workers"): return
	if building.is_empty(): return
	
	var current: int = bm_node.get_max_workers(building)
	bm_node.set_max_workers(building, current + delta)
	
	refresh_building_info(building)

func _build_night_guard_button(building) -> void:
	"""Agregar botón de guardia nocturna para torres de vigía."""
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.2, 0.3, 0.5, 0.4))
	h._inv_container.add_child(sep)
	
	var is_night_guard: bool = building.night_guard
	
	var btn := Button.new()
	btn.name = "NightGuardBtn"
	btn.text = "🌙 Guardia Nocturna: %s" % ("ON ✅" if is_night_guard else "OFF")
	btn.custom_minimum_size = Vector2(0, 32)
	btn.add_theme_font_size_override("font_size", 11)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	var btn_style := StyleBoxFlat.new()
	if is_night_guard:
		btn_style.bg_color = Color(0.1, 0.15, 0.3, 0.9)
		btn_style.border_color = Color(0.3, 0.5, 0.9, 0.8)
	else:
		btn_style.bg_color = Color(0.1, 0.1, 0.15, 0.9)
		btn_style.border_color = Color(0.3, 0.3, 0.4, 0.5)
	btn_style.set_corner_radius_all(8)
	btn_style.set_border_width_all(1)
	btn_style.content_margin_left = 8
	btn_style.content_margin_right = 8
	btn.add_theme_stylebox_override("normal", btn_style)
	
	var hover_style := btn_style.duplicate()
	hover_style.bg_color = Color(0.15, 0.2, 0.4, 1.0)
	hover_style.border_color = Color(0.4, 0.6, 1.0, 1.0)
	btn.add_theme_stylebox_override("hover", hover_style)
	
	btn.add_theme_color_override("font_color", Color(0.7, 0.8, 1.0) if is_night_guard else Color(0.5, 0.5, 0.6))
	
	btn.pressed.connect(_on_toggle_night_guard.bind(building))
	h._inv_container.add_child(btn)
	
	var info := Label.new()
	info.text = "El vigía permanece en la torre durante la noche" if is_night_guard else "El vigía descansa de noche"
	info.add_theme_font_size_override("font_size", 8)
	info.add_theme_color_override("font_color", Color(0.5, 0.6, 0.8) if is_night_guard else Color(0.4, 0.4, 0.4))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(info)

func _on_toggle_night_guard(building) -> void:
	"""Toggle guardia nocturna en la torre."""
	building.night_guard = not building.night_guard
	var is_on: bool = building.night_guard
	
	var gm = _gm
	if gm:
		if is_on:
			gm.game_notification.emit("🌙 Guardia nocturna activada", "info")
		else:
			gm.game_notification.emit("😴 Guardia nocturna desactivada", "info")
	
	h._show_building_info(building)

func _build_resource_filter(building) -> void:
	"""Agregar checkboxes para filtrar qué recursos procesar."""
	var btype: String = building.type

	# Definir opciones según tipo de edificio
	var options: Array[Dictionary] = []
	if btype == "miner_hut":
		options = [
			{"key": "stone", "label": "🪨 Piedra", "default": true},
			{"key": "iron_ore", "label": "⚙️ Hierro crudo", "default": true},
			{"key": "gold_ore", "label": "✨ Oro crudo", "default": true},
		]
	elif btype == "smelter":
		options = [
			{"key": "iron_ingot", "label": "🔩 Lingote de hierro", "default": true},
			{"key": "gold_ingot", "label": "🪩 Lingote de oro", "default": true},
		]

	if options.is_empty(): return

	# Inicializar filtro si está vacío
	if building.resource_filter.is_empty():
		for opt in options:
			building.resource_filter[opt.key] = opt.default

	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)

	var title_lbl := Label.new()
	title_lbl.text = "⚙️ Filtro de recursos"
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(title_lbl)

	for opt in options:
		var key: String = opt.key
		var is_enabled: bool = building.resource_filter.get(key, opt.default)

		var check := CheckBox.new()
		check.text = opt.label
		check.button_pressed = is_enabled
		check.add_theme_font_size_override("font_size", 11)
		check.add_theme_color_override("font_color", Color(0.85, 0.82, 0.70) if is_enabled else Color(0.5, 0.45, 0.38))

		# Estilo del checkbox
		var check_style := StyleBoxFlat.new()
		check_style.bg_color = Color(0.12, 0.14, 0.08, 0.6) if is_enabled else Color(0.10, 0.08, 0.06, 0.4)
		check_style.set_corner_radius_all(4)
		check_style.content_margin_left = 6
		check_style.content_margin_right = 6
		check_style.content_margin_top = 3
		check_style.content_margin_bottom = 3
		check.add_theme_stylebox_override("normal", check_style)

		check.toggled.connect(_on_resource_filter_changed.bind(building, key))
		h._inv_container.add_child(check)

func _on_resource_filter_changed(enabled: bool, building, key: String) -> void:
	"""Callback cuando el jugador cambia un filtro de recurso."""
	building.resource_filter[key] = enabled

	# Asegurar que al menos 1 opción esté marcada
	var any_enabled: bool = false
	for k in building.resource_filter:
		if building.resource_filter[k]:
			any_enabled = true
			break

	if not any_enabled:
		# Si desmarcó todo, forzar esta de vuelta
		building.resource_filter[key] = true
		var gm = _gm
		if gm:
			gm.game_notification.emit("⚠️ Debes tener al menos un recurso activado", "warning")
	else:
		var gm = _gm
		if gm:
			var res_name: String = RESOURCE_NAMES.get(key, key)
			if enabled:
				gm.game_notification.emit("✅ %s activado" % res_name, "info")
			else:
				gm.game_notification.emit("❌ %s desactivado" % res_name, "info")

	# Refrescar panel
	if h._selected_building != null:
		show_building_info(h._selected_building)

func _build_demolish_button(building) -> void:
	"""Agregar botón de demolición al panel del edificio."""
	if building.type == "camp": return
	if not building.active: return
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.15, 0.1, 0.4))
	h._inv_container.add_child(sep)
	
	var data: Dictionary = building.data
	var cost: Dictionary = data.get("cost", {})
	var refund_parts: Array[String] = []
	for res in cost:
		var refund: int = int(cost[res] * 0.5)
		if refund > 0:
			var icons_d: Dictionary = {"wood": "🪵", "stone": "🪨"}
			refund_parts.append("%s×%d" % [icons_d.get(res, res), refund])
	
	var hint_text: String = "Recuperarás 50%: " + ", ".join(refund_parts) if refund_parts.size() > 0 else ""
	if hint_text != "":
		var hint_lbl := Label.new()
		hint_lbl.text = hint_text
		hint_lbl.add_theme_font_size_override("font_size", 8)
		hint_lbl.add_theme_color_override("font_color", Color(0.6, 0.5, 0.4))
		hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h._inv_container.add_child(hint_lbl)
	
	var btn := Button.new()
	btn.text = "🗑️ Demoler"
	btn.custom_minimum_size = Vector2(0, 32)
	btn.add_theme_font_size_override("font_size", 12)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.25, 0.06, 0.06, 0.9)
	btn_style.set_corner_radius_all(8)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.7, 0.2, 0.15, 0.7)
	btn.add_theme_stylebox_override("normal", btn_style)
	
	var hover_style := btn_style.duplicate()
	hover_style.bg_color = Color(0.4, 0.08, 0.08, 1.0)
	hover_style.border_color = Color(1.0, 0.3, 0.2, 1.0)
	btn.add_theme_stylebox_override("hover", hover_style)
	
	btn.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.7, 0.6))
	
	btn.pressed.connect(_on_demolish_building.bind(building))
	h._inv_container.add_child(btn)
	_add_stilts_button(building)

func _on_demolish_building(building) -> void:
	"""Callback del botón de demoler."""
	var bm_node = _bm
	if not bm_node or not bm_node.has_method("demolish_building"): return
	
	bm_node.demolish_building(building)
	
	h._villager_panel.visible = false
	h._panel_visible = false
	h._selected_building = {}
	h._hide_selection_circle()

## Encabezado del panel: la imagen pintada (medallón del edificio, figura del
## aldeano) a la izquierda del nombre; sin imagen, el emoji delante como antes.
func _set_header(text: String, tex: Texture2D, emoji: String) -> void:
	var icon := _gender_icon_rect()
	icon.texture = tex
	icon.visible = tex != null
	h.vp_name.text = text if tex != null or emoji == "" else "%s %s" % [emoji, text]

## Sin barras ni ánimos (un edificio) quedaban tres rayas seguidas: se esconde la
## raya que no separa nada (al principio, o pegada a otra).
func _tidy_separators() -> void:
	var box: Container = h.vp_vbox
	if box == null: return
	var prev_sep := true
	for c in box.get_children():
		if c is HSeparator:
			(c as HSeparator).visible = not prev_sep
			if (c as HSeparator).visible: prev_sep = true
			continue
		if not (c as CanvasItem).visible: continue
		if c is Container and not (c is ScrollContainer):
			var any := false
			for k in c.get_children():
				if k is CanvasItem and (k as CanvasItem).visible: any = true; break
			if not any: continue
		prev_sep = false

## Una línea vacía dejaba un hueco entre el nombre y el estado (el campamento no
## tiene trabajadores; una obra no tiene descripción).
func _hide_empty_lines() -> void:
	for l in [h.vp_job, h.vp_trait]:
		l.visible = l.text != ""
		if l.get_parent().name == l.name + "Row":
			l.get_parent().visible = l.visible

## La primera vez mete el nombre del aldeano en una fila con su figura (hombre o
## mujer) a la izquierda. Devuelve el TextureRect de la figura.
func _gender_icon_rect() -> TextureRect:
	return _label_icon(h.vp_name, 28.0)

## Mete una línea del panel en una fila con un ícono a la izquierda (una sola vez) y
## devuelve el TextureRect del ícono.
func _label_icon(lbl: Label, px: float) -> TextureRect:
	var row := lbl.get_parent()
	if row.name == lbl.name + "Row":
		return row.get_node("Icon") as TextureRect
	var box := row
	var idx := lbl.get_index()
	var new_row := HBoxContainer.new()
	new_row.name = lbl.name + "Row"
	new_row.add_theme_constant_override("separation", 5)
	box.add_child(new_row)
	box.move_child(new_row, idx)
	box.remove_child(lbl)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	new_row.add_child(icon)
	new_row.add_child(lbl)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return icon

## Texto de una línea con su ícono pintado (o sin ícono si `tex` es null).
func _set_line(lbl: Label, text: String, tex: Texture2D, px: float = 20.0) -> void:
	var icon := _label_icon(lbl, px)
	icon.texture = tex
	icon.visible = tex != null
	lbl.text = text
	lbl.visible = text != ""
	lbl.get_parent().visible = text != ""

## El edificio de cada oficio, para mostrar su medallón al lado del oficio.
const JOB_BUILDING := {
	"lumberjack": "lumberjack", "forager": "forager", "gatherer": "forager", "farmer": "farm",
	"miner": "miner_hut", "watchman": "watchtower", "charcoal_burner": "charcoal_kiln",
	"sawyer": "sawmill", "smelter_worker": "smelter", "hunter": "hunter_hut",
	"blacksmith": "blacksmith", "miller": "mill", "baker": "bakery", "tanner": "tannery",
	"fisher": "fisher_hut", "cook": "kitchen", "builder": "house",
}

func refresh_villager_panel() -> void:
	_tidy_separators.call_deferred()
	var v = h._selected_villager
	if not v or not is_instance_valid(v): return
	
	if is_instance_valid(h._inv_container):
		for child in h._inv_container.get_children():
			h._inv_container.remove_child(child)
			child.queue_free()
	
	h._bars_container.visible = true
	h.buffs_container.visible = true
	
	# El nombre va con la figura pintada (hombre o mujer); el símbolo ♂/♀ queda solo
	# si falta la imagen.
	var gender_tex: Texture2D = h._gender_icons.get(v.gender, null) if h._gender_icons else null
	_set_header(v.villager_name, gender_tex, "♂" if v.gender == "male" else "♀")
	
	var job_names: Dictionary = {"idle": "Sin oficio", "lumberjack": "Leñador", "forager": "Recolector", "farmer": "Granjero", "miner": "Minero", "gatherer": "Recolector", "builder": "Constructor", "watchman": "Vigía", "charcoal_burner": "Carbonero", "sawyer": "Aserrador", "smelter_worker": "Fundidor", "hunter": "Cazador", "blacksmith": "Herrero", "miller": "Molinero", "baker": "Panadero", "tanner": "Curtidor", "fisher": "Pescador", "cook": "Cocinero"}
	# El oficio con el medallón de su lugar de trabajo (antes, un emoji por oficio).
	var job_text: String = String(job_names.get(v.job, v.job.capitalize()))
	var wp_type: String = ""
	if v.workplace_ref != null and is_instance_valid(v.workplace_ref):
		wp_type = String(v.workplace_ref.type)
	elif JOB_BUILDING.has(v.job):
		wp_type = String(JOB_BUILDING[v.job])
	# Eficiencia de trabajo (WorkEfficiency): el número en la línea, el detalle al pasar el mouse
	if v.is_child():
		job_text = "%s · todavía no trabaja" % ("Niña" if v.gender == "female" else "Niño")
		wp_type = ""
	if v.job != "idle":
		job_text += "  ·  rinde %d %%" % int(round(WorkEfficiency.of(v, v.job) * 100.0))
		h.vp_job.tooltip_text = WorkEfficiency.describe(v, v.job)
		h.vp_job.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		h.vp_job.tooltip_text = ""
	_set_line(h.vp_job, job_text, h.building_icon(wp_type) if wp_type != "" else null, 22.0)
	var trait_names: Dictionary = {0: "", 1: "Madrugador", 2: "Noctámbulo", 3: "Glotón", 4: "Sociable", 5: "Trabajador"}
	if v.gender == "female":
		trait_names = {0: "", 1: "Madrugadora", 2: "Noctámbula", 3: "Glotona", 4: "Sociable", 5: "Trabajadora"}
	var trait_name: String = trait_names.get(v.needs.villager_trait, "")
	h.vp_trait.text = ("%s · %d años" % [trait_name, int(v.needs.age)]) if trait_name != "" else "%d años" % int(v.needs.age)
	_hide_empty_lines()
	_update_family(v)
	
	h._update_bar("health", v.needs.health, 100.0)
	h._update_bar("hunger", v.needs.hunger, 100.0)
	h._update_bar("energy", v.needs.energy, 100.0)
	h._update_bar("happiness", v.needs.happiness, 100.0)
	h._update_bar("thirst", v.needs.thirst, 100.0)
	h._update_bar("warmth", v.needs.warmth, 100.0)
	
	var state_names: Dictionary = {
		0: "⏳ Desocupado", 1: "🚶 Caminando", 2: "🏠 Volviendo a casa",
		3: "😴 Durmiendo", 4: "🍖 Comiendo", 5: "💧 Bebiendo",
		6: "🗣️ Socializando", 7: "😵 Exhausto", 8: "💺 Descansando",
		9: "🏚️ Sin hogar — descansando junto a la fogata",
		10: "🔍 Buscando recurso", 11: "📦 Recogiendo", 12: "📦 Llevando al almacén",
		13: "🔍 Buscando árbol", 14: "🚶 Yendo al árbol",
		15: "🪓 Talando", 16: "📦 Llevando madera",
		17: "💧 Buscando agua", 18: "💧 Llevando agua",
		19: "🍖 Buscando comida",
		20: "📦 Depositando",
		21: "🐺🏃 ¡Huyendo de lobo!", 22: "🏕️ Escondido en el campamento",
		23: "📦 Llevando materiales", 24: "🔨 Construyendo",
		25: "🏠 Abasteciendo hogar",
		26: "🔍 Buscando bayas", 27: "🚶 Yendo al parche",
		28: "🫐 Recolectando", 29: "📦 Llevando comida",
		30: "🌾 Buscando tarea", 31: "🚶 Yendo a parcela",
		32: "🌾 Trabajando parcela", 33: "📦 Llevando cosecha",
		34: "🔍 Buscando depósito", 35: "🚶 Yendo a mina",
		36: "⛏️ Minando", 37: "📦 Llevando piedra",
		38: "🏰 Yendo al punto de reunión", 39: "🛡️ Patrullando", 40: "⚔️ Atacando enemigo",
		41: "⚔️ ¡En combate!", 42: "🏃 Retirándose",
		43: "🪜 Subiendo a la torre", 44: "🏹 Vigilando desde la torre",
		45: "📦 Abasteciendo taller", 46: "🔥 Produciendo", 47: "🚚 Entregando producto",
		48: "🔍 Rastreando presas", 49: "🚶 Acechando presa", 
		50: "🏹 Cazando", 51: "📦 Llevando carne",
		52: "🔍 Buscando orilla", 53: "🚶 Yendo a pescar", 54: "🎣 Pescando", 55: "📦 Llevando pescado",
	}
	h.vp_state.text = UIStyle.plain(state_names.get(v.state, "Estado %d" % v.state))
	
	if v.needs.is_sick:
		var sick_names: Dictionary = {"cold": "resfriado", "food_poisoning": "intoxicado", "plague": "con peste", "rabies": "con rabia"}
		h.vp_sick.text = "Enfermo: %s" % sick_names.get(v.needs.sickness_type, "sin saber de qué")
		h.vp_sick.visible = true
	else:
		h.vp_sick.visible = false
	
	h.vp_pregnant.visible = v.needs.is_pregnant
	if v.needs.is_pregnant:
		h.vp_pregnant.text = "Embarazada · faltan %.0f días" % v.needs.pregnancy_timer
	
	var buffs: Array = v.needs.mood_buffs
	while h.buffs_container.get_child_count() < buffs.size():
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 9)
		h.buffs_container.add_child(lbl)
	
	for i in range(h.buffs_container.get_child_count()):
		var lbl = h.buffs_container.get_child(i) as Label
		if i < buffs.size():
			lbl.visible = true
			var buff: Dictionary = buffs[i]
			var amt: float = buff.get("amount", 0)
			var is_positive: bool = amt >= 0.0
			var buff_color: Color = Color(0.4, 0.9, 0.4) if is_positive else Color(0.9, 0.4, 0.4)
			lbl.add_theme_color_override("font_color", buff_color)
			var arrow: String = "▲" if is_positive else "▼"
			lbl.text = "  %s %s %+.0f" % [arrow, MoodLabels.label(String(buff.get("name", "?"))), amt]
		else:
			lbl.visible = false
	
	var valid_inv_keys: Array = []
	for key in v.inventory:
		if v.inventory[key] > 0: valid_inv_keys.append(key)
	
	if valid_inv_keys.size() > 0:
		for key in valid_inv_keys:
			_add_villager_inv_row(key, v.inventory[key])
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "Manos vacías."
		empty_lbl.add_theme_font_size_override("font_size", 10)
		empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.42, 0.35))
		h._inv_container.add_child(empty_lbl)

func _add_villager_inv_row(res_key: String, qty: int) -> void:
	"""Add a styled inventory row with icon for villager panel."""
	var row_panel := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.10, 0.09, 0.06, 0.5)
	row_style.set_corner_radius_all(4)
	row_style.content_margin_left = 6
	row_style.content_margin_right = 6
	row_style.content_margin_top = 2
	row_style.content_margin_bottom = 2
	row_panel.add_theme_stylebox_override("panel", row_style)
	
	var inner_row := HBoxContainer.new()
	inner_row.add_theme_constant_override("separation", 6)
	row_panel.add_child(inner_row)
	
	var tex: Texture2D = _get_icon(res_key)
	if tex:
		var icon_rect := TextureRect.new()
		icon_rect.texture = tex
		icon_rect.custom_minimum_size = Vector2(20, 20)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		inner_row.add_child(icon_rect)
	else:
		var emoji_lbl := Label.new()
		emoji_lbl.text = RESOURCE_EMOJI.get(res_key, "📦")
		emoji_lbl.add_theme_font_size_override("font_size", 14)
		emoji_lbl.custom_minimum_size = Vector2(20, 20)
		inner_row.add_child(emoji_lbl)
	
	var name_lbl := Label.new()
	name_lbl.text = RESOURCE_NAMES.get(res_key, res_key.replace("_", " ").capitalize())
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.65))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_row.add_child(name_lbl)
	
	var amount_lbl := Label.new()
	amount_lbl.text = "×%d" % qty
	amount_lbl.add_theme_font_size_override("font_size", 12)
	amount_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.55))
	amount_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	amount_lbl.add_theme_constant_override("shadow_offset_x", 1)
	amount_lbl.add_theme_constant_override("shadow_offset_y", 1)
	amount_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount_lbl.custom_minimum_size.x = 40
	inner_row.add_child(amount_lbl)
	
	h._inv_container.add_child(row_panel)

func show_construction_info(site) -> void:
	"""Mostrar panel de información de un sitio de construcción con controles de constructores."""
	h._selected_villager = null
	h._selected_building = {}
	h._panel_visible = true
	h._villager_panel.visible = true
	_set_family_visible(false)
	
	h._bars_container.visible = false
	h.buffs_container.visible = false
	for child in h._inv_container.get_children():
		h._inv_container.remove_child(child)
		child.queue_free()
	
	_build_construction_controls(site)
	_update_construction_texts(site)

func refresh_construction_info(site) -> void:
	"""Actualizar solo los textos del panel de construcción (NO recrea botones)."""
	if site.is_empty(): return
	
	if site.construction_state in ["complete", "cancelled"]:
		h._villager_panel.visible = false
		h._panel_visible = false
		h._selected_site = {}
		return
	
	_update_construction_texts(site)
	
	var max_builders: int = site.max_builders
	var btn_m: Button = h._inv_container.get_node_or_null("BuilderControls/BtnMinus")
	var btn_p: Button = h._inv_container.get_node_or_null("BuilderControls/BtnPlus")
	var lbl_c: Label = h._inv_container.get_node_or_null("BuilderControls/LblCount")
	
	if btn_m: btn_m.disabled = max_builders <= 0
	if btn_p: btn_p.disabled = max_builders >= 3
	if lbl_c: lbl_c.text = "👷 %d" % max_builders
	
	var hint: Label = h._inv_container.get_node_or_null("HintLabel")
	if hint:
		if max_builders == 0:
			hint.text = "Ponlo en 1+ para reanudar"
		else:
			hint.text = "Máximo 3 constructores  |  0 = pausar"

func _update_construction_texts(site) -> void:
	_tidy_separators.call_deferred()
	"""Actualizar textos de nombre, fase, recursos, trabajadores."""
	var data: Dictionary = site.data
	var state: String = site.construction_state
	var max_builders: int = site.max_builders
	
	_set_header("%s (en obra)" % data.get("name", site.type), h.building_icon(site.type), "🏗️")
	
	var phase_text: String = ""
	match state:
		"delivering": phase_text = "📦 Entregando recursos"
		"building": phase_text = "🔨 Construyendo"
		_: phase_text = state
	if max_builders == 0:
		phase_text = "⏸️ Pausado"
	_set_line(h.vp_job, phase_text, null)
	h.vp_trait.text = ""
	_hide_empty_lines()
	
	var status_parts: Array[String] = []
	
	var needed: Dictionary = site.resources_needed
	var delivered: Dictionary = site.resources_delivered
	var icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
	
	if state == "delivering":
		status_parts.append("")
		status_parts.append("━━━ 📦 Recursos ━━━")
		for res in needed:
			var n: int = needed[res]
			var d: int = mini(delivered.get(res, 0), n)
			var ico: String = icons.get(res, res)
			var check: String = "✅" if d >= n else "⬜"
			status_parts.append("  %s %s %d/%d" % [check, ico, d, n])
	elif state == "building":
		var progress: float = site.build_progress
		status_parts.append("")
		status_parts.append("━━━ 🔨 Progreso ━━━")
		status_parts.append("  📊 %d%% completado" % int(progress * 100))
	
	status_parts.append("")
	status_parts.append("━━━ 👷 Constructores ━━━")
	
	var haulers: Array = site.haulers
	var builders: Array = site.builders
	var active_workers: Array = []
	for w in haulers:
		if is_instance_valid(w) and w.is_alive:
			active_workers.append(w)
	for w in builders:
		if is_instance_valid(w) and w.is_alive and w not in active_workers:
			active_workers.append(w)
	
	if max_builders == 0:
		status_parts.append("  ⏸️ Construcción pausada")
	else:
		status_parts.append("  👷 %d/%d trabajadores activos" % [active_workers.size(), max_builders])
	
	for w in active_workers:
		var w_state: String = "📦" if w in haulers else "🔨"
		status_parts.append("   %s %s" % [w_state, w.villager_name])
	
	h.vp_state.text = "\n".join(status_parts)
	h.vp_sick.visible = false
	h.vp_pregnant.visible = false
	_set_family_visible(false)

func _build_construction_controls(site) -> void:
	"""Crear botones +/- constructores (solo se llama una vez al seleccionar)."""
	var max_builders: int = site.max_builders
	
	var controls_hbox := HBoxContainer.new()
	controls_hbox.name = "BuilderControls"
	controls_hbox.add_theme_constant_override("separation", 6)
	controls_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	
	var btn_minus := Button.new()
	btn_minus.name = "BtnMinus"
	btn_minus.text = "−"
	btn_minus.custom_minimum_size = Vector2(32, 32)
	btn_minus.add_theme_font_size_override("font_size", 16)
	btn_minus.disabled = max_builders <= 0
	var minus_style := StyleBoxFlat.new()
	minus_style.bg_color = Color(0.25, 0.08, 0.08, 0.9)
	minus_style.set_corner_radius_all(8)
	minus_style.set_border_width_all(1)
	minus_style.border_color = Color(0.8, 0.3, 0.3, 0.7)
	btn_minus.add_theme_stylebox_override("normal", minus_style)
	var minus_hover := minus_style.duplicate()
	minus_hover.bg_color = Color(0.35, 0.1, 0.1, 1.0)
	minus_hover.border_color = Color(1.0, 0.4, 0.4, 1.0)
	btn_minus.add_theme_stylebox_override("hover", minus_hover)
	btn_minus.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
	btn_minus.pressed.connect(_on_builder_change.bind(site, -1))
	controls_hbox.add_child(btn_minus)
	
	var lbl_count := Label.new()
	lbl_count.name = "LblCount"
	lbl_count.text = "👷 %d" % max_builders
	lbl_count.add_theme_font_size_override("font_size", 16)
	lbl_count.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	lbl_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_count.custom_minimum_size.x = 50
	controls_hbox.add_child(lbl_count)
	
	var btn_plus := Button.new()
	btn_plus.name = "BtnPlus"
	btn_plus.text = "+"
	btn_plus.custom_minimum_size = Vector2(32, 32)
	btn_plus.add_theme_font_size_override("font_size", 16)
	btn_plus.disabled = max_builders >= 3
	var plus_style := StyleBoxFlat.new()
	plus_style.bg_color = Color(0.08, 0.2, 0.08, 0.9)
	plus_style.set_corner_radius_all(8)
	plus_style.set_border_width_all(1)
	plus_style.border_color = Color(0.3, 0.7, 0.3, 0.7)
	btn_plus.add_theme_stylebox_override("normal", plus_style)
	var plus_hover := plus_style.duplicate()
	plus_hover.bg_color = Color(0.1, 0.3, 0.1, 1.0)
	plus_hover.border_color = Color(0.4, 0.9, 0.4, 1.0)
	btn_plus.add_theme_stylebox_override("hover", plus_hover)
	btn_plus.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	btn_plus.pressed.connect(_on_builder_change.bind(site, 1))
	controls_hbox.add_child(btn_plus)
	
	h._inv_container.add_child(controls_hbox)
	
	var hint_lbl := Label.new()
	hint_lbl.name = "HintLabel"
	hint_lbl.add_theme_font_size_override("font_size", 8)
	hint_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if max_builders == 0:
		hint_lbl.text = "Ponlo en 1+ para reanudar"
	else:
		hint_lbl.text = "Máximo 3 constructores  |  0 = pausar"
	h._inv_container.add_child(hint_lbl)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	var hint2 := Label.new()
	hint2.text = "Click derecho para cancelar construcción"
	hint2.add_theme_font_size_override("font_size", 8)
	hint2.add_theme_color_override("font_color", Color(0.7, 0.4, 0.3))
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(hint2)

func _on_builder_change(site, delta: int) -> void:
	"""Callback de botones +/- constructores."""
	var bm_node = _bm
	if not bm_node: return
	if site.is_empty(): return
	
	var current: int = site.max_builders
	bm_node.set_max_builders(site, current + delta)
	
	refresh_construction_info(site)

func show_generic_info(text: String) -> void:
	h._selected_villager = null
	h._selected_building = {}
	h._panel_visible = true
	h._villager_panel.visible = true
	_set_family_visible(false)
	h._bars_container.visible = false
	h.buffs_container.visible = false
	_set_header("", null, "")
	_set_line(h.vp_job, "", null)
	h.vp_state.text = ""
	h.vp_trait.text = ""
	_hide_empty_lines()
	h.vp_sick.visible = false
	h.vp_pregnant.visible = false
	if is_instance_valid(h._inv_container):
		for child in h._inv_container.get_children():
			h._inv_container.remove_child(child)
			child.queue_free()
		var lbl := Label.new()
		lbl.text = text
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.custom_minimum_size = Vector2(250, 0)
		h._inv_container.add_child(lbl)
		var close_btn := Button.new()
		close_btn.text = "✕ Cerrar"
		close_btn.pressed.connect(func(): h._villager_panel.visible = false; h._panel_visible = false)
		h._inv_container.add_child(close_btn)

func _build_gate_toggle_button(building) -> void:
	"""Crear botón para abrir/cerrar la puerta manualmente."""
	var gate_ctrl = h.get_node_or_null("/root/Main/GateController")
	if not gate_ctrl: return
	
	var is_open: bool = gate_ctrl.is_gate_open(building)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.35, 0.2, 0.5))
	h._inv_container.add_child(sep)
	
	var state_lbl := Label.new()
	state_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_lbl.add_theme_font_size_override("font_size", 12)
	if is_open:
		state_lbl.text = "🚪 Estado: ABIERTA"
		state_lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
	else:
		state_lbl.text = "🚪 Estado: CERRADA"
		state_lbl.add_theme_color_override("font_color", Color(0.95, 0.45, 0.3))
	h._inv_container.add_child(state_lbl)
	
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 36)
	btn.add_theme_font_size_override("font_size", 13)
	
	var btn_style := StyleBoxFlat.new()
	btn_style.set_corner_radius_all(8)
	btn_style.set_border_width_all(2)
	btn_style.content_margin_left = 10
	btn_style.content_margin_right = 10
	btn_style.content_margin_top = 6
	btn_style.content_margin_bottom = 6
	
	var hover_style := btn_style.duplicate()
	
	if is_open:
		btn.text = "🔒 Cerrar Puerta"
		btn_style.bg_color = Color(0.25, 0.08, 0.05, 0.95)
		btn_style.border_color = Color(0.8, 0.3, 0.2, 0.8)
		btn.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
		hover_style.bg_color = Color(0.35, 0.12, 0.08, 1.0)
		hover_style.border_color = Color(1.0, 0.4, 0.3, 1.0)
	else:
		btn.text = "🔓 Abrir Puerta"
		btn_style.bg_color = Color(0.08, 0.20, 0.05, 0.95)
		btn_style.border_color = Color(0.3, 0.7, 0.2, 0.8)
		btn.add_theme_color_override("font_color", Color(0.6, 1.0, 0.5))
		hover_style.bg_color = Color(0.12, 0.30, 0.08, 1.0)
		hover_style.border_color = Color(0.4, 0.9, 0.3, 1.0)
	
	btn.add_theme_stylebox_override("normal", btn_style)
	btn.add_theme_stylebox_override("hover", hover_style)
	
	btn.pressed.connect(_on_gate_toggle.bind(building))
	h._inv_container.add_child(btn)

func _on_gate_toggle(building) -> void:
	"""Callback: jugador quiere abrir/cerrar la puerta."""
	var gate_ctrl = h.get_node_or_null("/root/Main/GateController")
	if not gate_ctrl: return
	
	gate_ctrl.toggle_gate(building)
	
	if h._selected_building != null:
		show_building_info(h._selected_building)

# ── Familia e historia del aldeano (Mourning, Chronicle) ───────────────────

var _family_box: VBoxContainer = null
var _family_lbl: Label = null
var _history_btn: Button = null
var _history_for: String = ""

func _ensure_family_box() -> void:
	if _family_box != null and is_instance_valid(_family_box): return
	_family_box = VBoxContainer.new()
	_family_box.add_theme_constant_override("separation", 2)
	_family_lbl = Label.new()
	_family_lbl.add_theme_font_size_override("font_size", 11)
	_family_lbl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.68))
	_family_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_family_box.add_child(_family_lbl)
	_history_btn = Button.new()
	_history_btn.add_theme_font_size_override("font_size", 11)
	_history_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_history_btn.pressed.connect(func():
		if Chronicle.current and _history_for != "": Chronicle.current.toggle(_history_for))
	_family_box.add_child(_history_btn)
	h.vp_vbox.add_child(_family_box)
	h.vp_vbox.move_child(_family_box, h.vp_trait.get_index() + 1)

func _set_family_visible(on: bool) -> void:
	if _family_box != null and is_instance_valid(_family_box):
		_family_box.visible = on

func _update_family(v) -> void:
	_ensure_family_box()
	_family_box.visible = true
	var people: Array = []
	var svc = h.get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	if vm:
		for w in vm.villagers:
			if is_instance_valid(w) and w.is_alive:
				people.append({"name": w.villager_name, "mother": w.mother_name})
	var fam := Mourning.family_of(v.villager_name, v.mother_name, people)
	var lines: Array[String] = []
	var mother_alive := false
	for p in people:
		if p.name == fam.mother: mother_alive = true
	if fam.mother != "": lines.append("Madre: %s%s" % [fam.mother, "" if mother_alive else " †"])
	elif Legacy.current and Legacy.current.heir_name == v.villager_name:
		lines.append("Viene de la Salmar que cayó: huyó en el bote de los últimos")
	else: lines.append("Llegó con el naufragio")
	if not fam.children.is_empty(): lines.append("Hijos: %s" % ", ".join(fam.children))
	if not fam.siblings.is_empty(): lines.append("Hermanos: %s" % ", ".join(fam.siblings))
	var pareja := Bonds.partner_of(v.villager_name)
	if pareja != "":
		var viva := false
		for p in people:
			if p.name == pareja: viva = true
		lines.append("Pareja: %s%s" % [pareja, "" if viva else " †"])
	var peleas := Bonds.rivals_of(v.villager_name)
	if not peleas.is_empty():
		lines.append("Peleado con %s" % ", ".join(peleas))
	if Mourning.refuses_militia(v):
		lines.append("No quiere tomar las armas: vio morir a alguien de su familia")
	_family_lbl.text = "\n".join(lines)
	_history_for = v.villager_name
	var n := 0
	if Chronicle.current:
		n = Chronicle.entries_of(Chronicle.current.entries, v.villager_name).size()
	_history_btn.text = "Su historia en la Crónica (%d)" % n
	_history_btn.disabled = n == 0


# ── Pilotes contra la Crecida (FloodDefense) ───────────────────────────────

func _add_stilts_button(building) -> void:
	if building.stilts > 0.0:
		var done := Label.new()
		done.text = "🪵 Sobre pilotes (%.1f m)" % building.stilts
		done.add_theme_font_size_override("font_size", 11)
		done.add_theme_color_override("font_color", Color(0.75, 0.7, 0.55))
		h._inv_container.add_child(done)
		return
	if not FloodDefense.can_have_stilts(building.type, building.data.get("is_coastal", false)): return
	var tide = h.get_tree().get_first_node_in_group("tide_system")
	if tide == null or not tide.has_method("building_floor"): return
	var floor_h: float = tide.building_floor(building)
	var next_high: float = tide.get_next_winter_high_level() + TideSystem.SAFE_MARGIN
	if floor_h >= next_high: return     # el agua no llega: no hace falta
	var wet_now: bool = floor_h < tide.get_high_tide_level()
	var warn := Label.new()
	warn.text = ("🌊 La pleamar ya lo moja: se le pudre la comida." if wet_now
		else "🌊 La Crecida del próximo invierno lo va a alcanzar.")
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.add_theme_font_size_override("font_size", 11)
	warn.add_theme_color_override("font_color", Color(0.55, 0.75, 0.95))
	h._inv_container.add_child(warn)
	var b := Button.new()
	b.text = "🪵 Levantar sobre pilotes (+%.1f m · madera %d)" % [FloodDefense.STILT_HEIGHT, int(FloodDefense.stilt_cost().wood)]
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(_on_raise_stilts.bind(building))
	h._inv_container.add_child(b)

func _on_raise_stilts(building) -> void:
	var gm = h.get_node_or_null("/root/GameManager3D")
	if gm == null: return
	if not gm.has_resources(FloodDefense.stilt_cost()):
		gm.game_notification.emit("🪵 Hacen falta %d de madera para los pilotes." % int(FloodDefense.stilt_cost().wood), "warning")
		return
	for r in FloodDefense.stilt_cost():
		gm.spend_resource(r, int(FloodDefense.stilt_cost()[r]))
	building.stilts = FloodDefense.STILT_HEIGHT
	StiltsVisual.apply(building)
	gm.game_notification.emit("🪵 %s quedó sobre pilotes: %.1f m más alto para el mar." % [building.data.get("name", building.type), building.stilts], "success")
	Chronicle.write("obra", "Se levantó %s sobre pilotes contra la Crecida." % String(building.data.get("name", building.type)).to_lower())
	refresh_building_panel_if(building)

func refresh_building_panel_if(building) -> void:
	show_building_info(building)
