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
	"food": "icon_smoked_meat_resource.png",
	"pine_seed": "icon_wood_resource.png", "oak_seed": "icon_wood_resource.png", "birch_seed": "icon_wood_resource.png",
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
	h._selected_villager = null
	h._selected_building = building
	h._panel_visible = true
	h._villager_panel.visible = true
	
	var data: Dictionary = building.data
	var is_camp: bool = building.type == "camp"
	
	if OS.is_debug_build():
		print("[UI DEBUG] Abriendo ", building.type, " -> Inventory/Stored real: ", building.stored)
	
	h.vp_name.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", "Edificio")]
	h.vp_job.text = "Tipo: %s" % building.type
	h.vp_trait.text = data.get("description", "") if data.has("description") else ""
	
	var status_parts: Array[String] = []
	if building.active:
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
	if is_camp:
		_build_camp_status(status_parts, building)
	else:
		_build_other_status(status_parts, building, data)
	
	h.vp_state.text = "\n".join(status_parts)
	h.vp_sick.visible = false
	h.vp_pregnant.visible = false
	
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
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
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
	parts.append("━━━ 🏘️ Aldea ━━━")
	var vm = _vm
	if vm:
		parts.append("  👥 Población: %d" % vm.get_population())
		var m_total: float = 0.0
		var m_count: int = 0
		for v in vm.villagers:
			if is_instance_valid(v) and v.needs:
				m_total += v.needs.happiness
				m_count += 1
		var avg_morale: float = m_total / maxf(m_count, 1)
		parts.append("  😊 Aprobación: %d%%" % int(avg_morale))
	var bm_node = _bm
	if bm_node: parts.append("  🏠 Viviendas: %d" % bm_node.get_housing_cap())

func _build_other_status(parts: Array[String], building, data: Dictionary) -> void:
	var occs: Array = building.occupants
	if not occs.is_empty():
		var provides: Dictionary = data.get("provides", {})
		var max_housing: int = provides.get("housing", 0)
		if max_housing > 0:
			parts.append("👥 %d/%d ocupantes" % [occs.size(), max_housing])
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
		var job_name: String = data.get("name", "Trabajador")
		parts.append("🛠️ %d/%d %s" % [valid_w, max_w, job_name])
		for w in workers:
			if is_instance_valid(w) and w.is_alive:
				parts.append("   🪓 %s" % w.villager_name)
	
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
						var ico: String = RESOURCE_EMOJI.get(res, "📦")
						var max_cap: int = storage_data.get(res, 99)
						parts.append("%s %s: %d/%d" % [ico, RESOURCE_NAMES.get(res, res), stored[res], max_cap])
	
	# ── Supply status para edificios de producción ────────────────────
	var supply_data: Dictionary = data.get("supply", {})
	if not supply_data.is_empty():
		var supply_status: String = data.get("supply_status", "empty")
		var status_icon: String = "🔴"
		var status_text: String = "VACÍO"
		if supply_status == "full":
			status_icon = "🟢"
			status_text = "COMPLETO"
		elif supply_status == "partial":
			status_icon = "🟡"
			status_text = "PARCIAL"
		elif supply_status == "paused":
			status_icon = "⏸"
			status_text = "EN PAUSA: la aldea tiene de sobra"
		parts.append("")
		parts.append("%s Abastecimiento: %s" % [status_icon, status_text])
		for res_key in supply_data:
			var target: int = supply_data[res_key]
			var current: int = stored.get(res_key, 0)
			var ico: String = RESOURCE_EMOJI.get(res_key, "📦")
			var res_name: String = RESOURCE_NAMES.get(res_key, res_key)
			parts.append("   %s %s: %d/%d" % [ico, res_name, current, target])
	
	if data.has("work_radius"):
		var radius: float = data.get("work_radius", 25.0)
		parts.append("")
		parts.append("🎯 Radio de trabajo: %.0f u" % radius)
		h._selected_building = building

func _add_visual_inventory(building, data: Dictionary) -> void:
	"""Build a rich visual inventory panel with icon textures."""
	var stored: Dictionary = building.stored
	var storage_data: Dictionary = data.get("storage", {})
	var food_types: Array[String] = ResourceManager.FOOD_TYPES
	_add_section_header("📦 Inventario")
	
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
		_add_section_header("🍽️ Alimentos — %d/%d" % [food_total, food_cap])
		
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
	"""Add a styled section header with separator to inv_container."""
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.45, 0.38, 0.18, 0.5))
	sep.add_theme_constant_override("separation", 4)
	h._inv_container.add_child(sep)
	
	var lbl := Label.new()
	if title.begins_with("🍽️ Alimentos"):
		lbl.name = "FoodSectionHeader"
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.80, 0.42))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(lbl)
	
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.45, 0.38, 0.18, 0.3)
	h._inv_container.add_child(line)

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
		food_header.text = "🍽️ Alimentos — %d/%d" % [food_total, food_cap]
	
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

func _on_demolish_building(building) -> void:
	"""Callback del botón de demoler."""
	var bm_node = _bm
	if not bm_node or not bm_node.has_method("demolish_building"): return
	
	bm_node.demolish_building(building)
	
	h._villager_panel.visible = false
	h._panel_visible = false
	h._selected_building = {}
	h._hide_selection_circle()

func refresh_villager_panel() -> void:
	var v = h._selected_villager
	if not v or not is_instance_valid(v): return
	
	if is_instance_valid(h._inv_container):
		for child in h._inv_container.get_children():
			h._inv_container.remove_child(child)
			child.queue_free()
	
	h._bars_container.visible = true
	h.buffs_container.visible = true
	
	var gender_tex: Texture2D = h._gender_icons.get(v.gender, null) if h._gender_icons else null
	if gender_tex:
		h.vp_name.text = "  %s" % v.villager_name
		var gender_symbol: String = "♂" if v.gender == "male" else "♀"
		h.vp_name.text = "%s %s" % [gender_symbol, v.villager_name]
	else:
		h.vp_name.text = "%s %s" % ["♂" if v.gender == "male" else "♀", v.villager_name]
	
	var job_icons: Dictionary = {"idle": "👤", "lumberjack": "🪓", "forager": "🫐", "farmer": "🌾", "miner": "⛏️", "gatherer": "🧺", "builder": "🔨", "watchman": "🗼", "charcoal_burner": "🔥", "sawyer": "🪚", "smelter_worker": "🫕", "hunter": "🏹", "blacksmith": "⚒️", "miller": "🏭", "baker": "🍞", "tanner": "🧶"}
	var job_names: Dictionary = {"idle": "Sin oficio", "lumberjack": "Leñador", "forager": "Recolector", "farmer": "Granjero", "miner": "Minero", "gatherer": "Recolector", "builder": "Constructor", "watchman": "Vigía", "charcoal_burner": "Carbonero", "sawyer": "Aserrador", "smelter_worker": "Fundidor", "hunter": "Cazador", "blacksmith": "Herrero", "miller": "Molinero", "baker": "Panadero", "tanner": "Curtidor"}
	h.vp_job.text = "%s %s" % [job_icons.get(v.job, "❓"), job_names.get(v.job, v.job.capitalize())]
	var trait_names: Dictionary = {0: "Normal", 1: "Madrugador 🌅", 2: "Noctámbulo 🦉", 3: "Glotón 🍖", 4: "Sociable 🗣️", 5: "Trabajador 💪"}
	h.vp_trait.text = "✨ %s | 🎂 %d años" % [trait_names.get(v.needs.villager_trait, "?"), int(v.needs.age)]
	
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
	}
	h.vp_state.text = state_names.get(v.state, "❓ Estado %d" % v.state)
	
	if v.needs.is_sick:
		var sick_names: Dictionary = {"cold": "Resfriado 🤧", "food_poisoning": "Intoxicación 🤢", "plague": "Peste 💀", "rabies": "Rabia 🦠"}
		h.vp_sick.text = "🩺 %s" % sick_names.get(v.needs.sickness_type, "Enfermo")
		h.vp_sick.visible = true
	else:
		h.vp_sick.visible = false
	
	h.vp_pregnant.visible = v.needs.is_pregnant
	if v.needs.is_pregnant:
		h.vp_pregnant.text = "🤰 Embarazada (%.0f días)" % v.needs.pregnancy_timer
	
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
			lbl.text = "  %s %s%+.0f" % [arrow, buff.get("name", "?"), amt]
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
		empty_lbl.text = "  (manos vacías)"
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
	"""Actualizar textos de nombre, fase, recursos, trabajadores."""
	var data: Dictionary = site.data
	var state: String = site.construction_state
	var max_builders: int = site.max_builders
	
	h.vp_name.text = "🏗️ %s (En construcción)" % data.get("name", site.type)
	
	var phase_text: String = ""
	match state:
		"delivering": phase_text = "📦 Entregando recursos"
		"building": phase_text = "🔨 Construyendo"
		_: phase_text = state
	if max_builders == 0:
		phase_text = "⏸️ Pausado"
	h.vp_job.text = phase_text
	h.vp_trait.text = ""
	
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
	h._bars_container.visible = false
	h.buffs_container.visible = false
	h.vp_name.text = ""
	h.vp_job.text = ""
	h.vp_state.text = ""
	h.vp_trait.text = ""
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
