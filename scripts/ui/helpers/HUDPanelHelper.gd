class_name HUDPanelHelper
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  HUDPanelHelper.gd — Lógica de paneles del HUD
##  Maneja: building info display y villager panel refresh
## ═══════════════════════════════════════════════════════════

var h: Variant # Referencia al HUD3D

func _init(hud) -> void:
	h = hud


func show_building_info(building: Dictionary) -> void:
	h._selected_villager = null
	h._selected_building = building
	h._panel_visible = true
	h._villager_panel.visible = true
	
	var data: Dictionary = building.get("data", {})
	var is_camp: bool = building.get("type", "") == "camp"
	
	h._vp_name.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", "Edificio")]
	h._vp_job.text = "Tipo: %s" % building.get("type", "?")
	h._vp_trait.text = data.get("description", "") if data.has("description") else ""
	
	var status_parts: Array[String] = []
	if building.get("active", false):
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
	if is_camp:
		_build_camp_status(status_parts, building)
	else:
		_build_other_status(status_parts, building, data)
	
	h._vp_state.text = "\n".join(status_parts)
	h._vp_sick.visible = false
	h._vp_pregnant.visible = false
	
	# Ocultar stats de aldeano (no aplica a edificios)
	h._bars_container.visible = false
	h._buffs_container.visible = false
	for child in h._inv_container.get_children():
		h._inv_container.remove_child(child)
		child.queue_free()
	
	# Agregar controles de trabajadores si el edificio los tiene
	if not is_camp:
		_build_worker_controls(building)
		# Panel de granja: selector de cultivo
		if building.get("type", "") == "farm":
			_build_farm_crop_selector(building)
		# Botón de guardia nocturna (solo torre vigía)
		if building.get("type", "") == "watchtower" and building.get("active", false):
			_build_night_guard_button(building)
		# Botón de demolición
		_build_demolish_button(building)


func refresh_building_info(building: Dictionary) -> void:
	"""Actualizar solo textos del panel, SIN recrear botones (evita parpadeo)."""
	if building.is_empty(): return
	
	var data: Dictionary = building.get("data", {})
	var is_camp: bool = building.get("type", "") == "camp"
	
	var status_parts: Array[String] = []
	if building.get("active", false):
		status_parts.append("✅ Activo")
	else:
		status_parts.append("❌ Inactivo")
	
	if is_camp:
		_build_camp_status(status_parts, building)
	else:
		_build_other_status(status_parts, building, data)
	
	h._vp_state.text = "\n".join(status_parts)
	
	# Actualizar controles de trabajadores existentes sin recrearlos
	if not is_camp:
		var max_w: int = data.get("max_workers", data.get("workers", 0))
		if max_w > 0:
			var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
			var current_max: int = max_w
			if bm_node and bm_node.has_method("get_max_workers"):
				current_max = bm_node.get_max_workers(building)
			var btn_m: Button = h._inv_container.get_node_or_null("WorkerControls/BtnWorkerMinus")
			var btn_p: Button = h._inv_container.get_node_or_null("WorkerControls/BtnWorkerPlus")
			var lbl_c: Label = h._inv_container.get_node_or_null("WorkerControls/LblWorkerCount")
			if btn_m: btn_m.disabled = current_max <= 0
			if btn_p: btn_p.disabled = current_max >= max_w
			if lbl_c: lbl_c.text = "🛠️ %d" % current_max


func _build_camp_status(parts: Array[String], building: Dictionary) -> void:
	var gm = (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/GameManager3D")))
	if gm:
		parts.append("")
		parts.append("━━━ 📦 Materias Primas ━━━")
		var stored: Dictionary = building.get("stored", {})
		var caps: Dictionary = building.get("data", {}).get("storage", {})
		parts.append("  🪵 Madera: %d/%d" % [stored.get("wood", 0), caps.get("wood", 40)])
		parts.append("  🪨 Piedra: %d/%d" % [stored.get("stone", 0), caps.get("stone", 40)])
	
	var fm = (h.get_node_or_null("/root/Services").food_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/FoodManager"))
	if fm and fm.has_method("get_food_summary"):
		parts.append("")
		parts.append("━━━ 🍽️ Alimentos ━━━")
		var food_summary: Dictionary = fm.get_food_summary()
		if food_summary.is_empty():
			parts.append("  (Sin alimentos)")
		else:
			var food_icons: Dictionary = {
				"berries": "🫐", "apple": "🍎", "cooked_meat": "🥩",
				"raw_meat": "🍖", "raw_wolf_meat": "🍖", "bread": "🍞",
				"vegetable": "🥕", "fish": "🐟", "water": "💧",
				"smoked_meat": "🥓", "stew": "🍲",
			}
			for food_type in food_summary:
				var count: int = food_summary[food_type]
				if count > 0:
					var ico: String = food_icons.get(food_type, "🍽️")
					var food_name: String = food_type.replace("_", " ").capitalize()
					parts.append("  %s %s: %d" % [ico, food_name, count])
		
		# Usar gm.resources para totales reales (suma camp + granary + todo)
		var total_food: int = gm.resources.get("food", 0) if gm else fm.get_total_food_count()
		var total_cap: int = gm.get_storage_cap("food") if gm else 50
		parts.append("")
		parts.append("🍴 Total comida: %d / %d" % [total_food, total_cap])
	elif fm:
		parts.append("")
		parts.append("━━━ 🍽️ Alimentos ━━━")
		var total_food: int = gm.resources.get("food", 0) if gm else fm.get_total_food_count()
		parts.append("  🍴 Total: %d" % total_food)
	
	var pantry: Dictionary = building.get("pantry", {})
	if not pantry.is_empty():
		if pantry.get("water", 0) > 0:
			parts.append("  💧 Agua: %d" % pantry["water"])
		if pantry.get("firewood", 0) > 0:
			parts.append("  🔥 Leña: %d" % pantry["firewood"])
	
	parts.append("")
	parts.append("━━━ 🏘️ Aldea ━━━")
	var vm = (h.get_node_or_null("/root/Services").villager_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/VillagerManager"))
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
	var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
	if bm_node: parts.append("  🏠 Viviendas: %d" % bm_node.get_housing_cap())


func _build_other_status(parts: Array[String], building: Dictionary, data: Dictionary) -> void:
	var occs: Array = building.get("occupants", [])
	if not occs.is_empty():
		var provides: Dictionary = data.get("provides", {})
		var max_housing: int = provides.get("housing", 0)
		parts.append("👥 %d/%d ocupantes" % [occs.size(), max_housing])
	
	# Trabajadores asignados
	var workers: Array = building.get("workers", [])
	var max_w: int = data.get("workers", 0)
	if max_w > 0:
		var valid_w: int = 0
		for w in workers:
			if is_instance_valid(w) and w.is_alive:
				valid_w += 1
		var job_name: String = data.get("name", "Trabajador")
		parts.append("🛠️ %d/%d %s" % [valid_w, max_w, job_name])
		for w in workers:
			if is_instance_valid(w) and w.is_alive:
				parts.append("   🪓 %s" % w.villager_name)
	
	# ═══ PANEL ESPECIAL DE GRANJA ═══
	var btype: String = building.get("type", "")
	if btype == "farm":
		_build_farm_status(parts, building, data)
		return
	
	var pantry: Dictionary = building.get("pantry", {})
	if btype in ["hut", "house", "stone_house"] and not pantry.is_empty():
		var cap: Dictionary = data.get("storage", {})
		parts.append("--- Alacena ---")
		parts.append("💧 Agua: %d/%d" % [pantry.get("water", 0), cap.get("water", 20)])
		parts.append("🍖 Comida: %d/%d" % [pantry.get("food", 0), cap.get("food", 20)])
		parts.append("🪵 Leña: %d/%d" % [pantry.get("wood", 0), cap.get("wood", 10)])
	elif not pantry.is_empty():
		# fallback para otros (ej. pozo)
		if pantry.get("water", 0) > 0: parts.append("💧 Agua: %d" % pantry["water"])
		if pantry.get("wood", 0) > 0: parts.append("🪵 Leña: %d" % pantry["wood"])
		if pantry.get("food", 0) > 0: parts.append("🍖 Comida: %d" % pantry["food"])
	
	var stored: Dictionary = building.get("stored", {})
	if not stored.is_empty() and btype not in ["house", "stone_house"]:
		var storage_data: Dictionary = data.get("storage", {})
		var FOOD_TYPES: Array[String] = [
			"food", "berries", "apple", "cooked_meat", "vegetable", "bread",
			"raw_meat", "fish", "raw_wolf_meat", "stew", "smoked_meat"
		]
		var food_icons: Dictionary = {
			"wood": "🪵", "stone": "🪨", "food": "🍖",
			"berries": "🫐", "apple": "🍎", "cooked_meat": "🥩",
			"raw_meat": "🍖", "raw_wolf_meat": "🍖", "bread": "🍞",
			"vegetable": "🥕", "fish": "🐟", "smoked_meat": "🥓", "stew": "🍲",
		}
		
		# Separar recursos normales de comida
		var food_total: int = 0
		var food_items: Array[Dictionary] = []
		var food_cap: int = storage_data.get("food", 0)
		
		for res in stored:
			if res in FOOD_TYPES:
				if stored[res] > 0:
					food_total += stored[res]
					food_items.append({"type": res, "amount": stored[res]})
			else:
				# Recursos normales (wood, stone, etc.)
				if stored[res] > 0 or storage_data.has(res):
					var ico: String = food_icons.get(res, "📦")
					var max_cap: int = storage_data.get(res, 99)
					parts.append("%s %s: %d/%d" % [ico, res, stored[res], max_cap])
		
		# Mostrar comida agrupada con total y desglose
		if food_cap > 0 or food_total > 0:
			if btype in ["granary", "camp", "forager", "farm"]:
				# Mostrar total de comida con capacidad
				parts.append("🍽️ Comida: %d/%d" % [food_total, food_cap])
			# Desglose por tipo de comida
			for fi in food_items:
				var ico: String = food_icons.get(fi["type"], "🍽️")
				var fname: String = fi["type"].replace("_", " ").capitalize()
				parts.append("  %s %s: %d" % [ico, fname, fi["amount"]])
	
	# Radio de trabajo (si tiene work_radius)
	if data.has("work_radius"):
		var radius: float = data.get("work_radius", 25.0)
		parts.append("")
		parts.append("🎯 Radio de trabajo: %.0f u" % radius)
		# Crear botón de reubicación (se hace aparte en el HUD)
		h._selected_building = building


func _build_farm_status(parts: Array[String], building: Dictionary, data: Dictionary) -> void:
	"""Mostrar info detallada de la granja estilo Farthest Frontier."""
	var farm_mgr = (h.get_node_or_null("/root/Services").farm_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/FarmManager"))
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
	
	# Almacén local
	var stored: Dictionary = building.get("stored", {})
	var food_stored: int = stored.get("food", 0)
	var food_cap: int = data.get("storage", {}).get("food", 40)
	parts.append("🍖 Comida: %d/%d" % [food_stored, food_cap])
	
	parts.append("")
	parts.append("━━━ 🌾 Estado del Campo ━━━")
	parts.append("📐 %d parcelas totales" % info["total_plots"])
	
	# Conteo por estado con colores emoji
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
	
	# Semillas disponibles
	parts.append("")
	parts.append("━━━ 🌰 Semillas ━━━")
	for ct in farm_mgr.seeds:
		var count: int = farm_mgr.seeds[ct]
		var crop: Dictionary = CropDatabase.get_crop(ct)
		if not crop.is_empty():
			parts.append("  %s %s: %d" % [crop.get("icon", "🌱"), crop.get("name", ct), count])


func _build_farm_crop_selector(building: Dictionary) -> void:
	"""Crear botones para seleccionar cultivo (se agrega al inv_container)."""
	var farm_mgr = (h.get_node_or_null("/root/Services").farm_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/FarmManager"))
	if not farm_mgr: return
	
	var farm_idx: int = farm_mgr.get_farm_for_building(building)
	if farm_idx < 0: return
	
	# Separador
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	# Label sección
	var section_lbl := Label.new()
	section_lbl.text = "🌱 Elegir Cultivo"
	section_lbl.add_theme_font_size_override("font_size", 11)
	section_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	section_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(section_lbl)
	
	# Obtener temporada actual para marcar cuáles son válidos
	var gm = (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/GameManager3D")))
	var current_season: int = gm.season if gm else 0
	
	# Botones de cultivo
	for crop_type in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_type]
		var valid: bool = CropDatabase.is_valid_season(crop_type, current_season)
		var seeds_count: int = farm_mgr.seeds.get(crop_type, 0)
		var selected: bool = farm_mgr.farms[farm_idx].get("selected_crop", "") == crop_type
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 28)
		var icon: String = crop.get("icon", "🌱")
		var name: String = crop.get("name", crop_type)
		var season_mark: String = "✅" if valid else "❌"
		btn.text = "%s %s %s — 🌰%d" % [icon, name, season_mark, seeds_count]
		btn.add_theme_font_size_override("font_size", 10)
		
		# Estilo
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
	
	# Botón "Sin cultivo" (desactivar siembra)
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
	var farm_mgr = (h.get_node_or_null("/root/Services").farm_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/FarmManager"))
	if not farm_mgr: return
	farm_mgr.set_farm_crop(farm_idx, crop_type)
	
	# Notificación
	var gm = (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/GameManager3D")))
	if gm:
		if crop_type == "":
			gm.game_notification.emit("🌾 Granja en barbecho (sin cultivo)", "info")
		else:
			var crop: Dictionary = CropDatabase.get_crop(crop_type)
			gm.game_notification.emit(
				"%s Cultivo seleccionado: %s" % [crop.get("icon", "🌱"), crop.get("name", "")], "success")
	
	# Refrescar panel
	if not h._selected_building.is_empty():
		show_building_info(h._selected_building)


func _build_worker_controls(building: Dictionary) -> void:
	"""Crear botones +/- trabajadores para edificios productivos."""
	var data: Dictionary = building.get("data", {})
	var absolute_max: int = data.get("max_workers", data.get("workers", 0))
	if absolute_max <= 0: return # No tiene trabajadores
	
	var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
	var current_max: int = absolute_max
	if bm_node and bm_node.has_method("get_max_workers"):
		current_max = bm_node.get_max_workers(building)
	
	var current_workers: Array = building.get("workers", [])
	var valid_count: int = 0
	for w in current_workers:
		if is_instance_valid(w) and w.is_alive:
			valid_count += 1
	
	# Separador
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	# Label de sección
	var section_lbl := Label.new()
	section_lbl.text = "🛠️ Trabajadores (%d/%d)" % [valid_count, current_max]
	section_lbl.add_theme_font_size_override("font_size", 11)
	section_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	section_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(section_lbl)
	
	# ── Controles +/- ──
	var controls_hbox := HBoxContainer.new()
	controls_hbox.name = "WorkerControls"
	controls_hbox.add_theme_constant_override("separation", 6)
	controls_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	
	# Botón -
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
	
	# Número actual
	var lbl_count := Label.new()
	lbl_count.name = "LblWorkerCount"
	lbl_count.text = "🛠️ %d" % current_max
	lbl_count.add_theme_font_size_override("font_size", 16)
	lbl_count.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	lbl_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_count.custom_minimum_size.x = 50
	controls_hbox.add_child(lbl_count)
	
	# Botón +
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
	
	# Hint
	var hint_lbl := Label.new()
	hint_lbl.add_theme_font_size_override("font_size", 8)
	hint_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if current_max == 0:
		hint_lbl.text = "Ponlo en 1+ para reanudar"
	else:
		hint_lbl.text = "Máximo %d trabajadores  |  0 = pausar" % absolute_max
	h._inv_container.add_child(hint_lbl)


func _on_worker_change(building: Dictionary, delta: int) -> void:
	"""Callback de botones +/- trabajadores."""
	var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
	if not bm_node or not bm_node.has_method("set_max_workers"): return
	if building.is_empty(): return
	
	var current: int = bm_node.get_max_workers(building)
	bm_node.set_max_workers(building, current + delta)
	
	# Refrescar textos sin recrear botones
	refresh_building_info(building)


func _build_night_guard_button(building: Dictionary) -> void:
	"""Agregar botón de guardia nocturna para torres de vigía."""
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.2, 0.3, 0.5, 0.4))
	h._inv_container.add_child(sep)
	
	var is_night_guard: bool = building.get("night_guard", false)
	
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
	
	# Info text
	var info := Label.new()
	info.text = "El vigía permanece en la torre durante la noche" if is_night_guard else "El vigía descansa de noche"
	info.add_theme_font_size_override("font_size", 8)
	info.add_theme_color_override("font_color", Color(0.5, 0.6, 0.8) if is_night_guard else Color(0.4, 0.4, 0.4))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(info)


func _on_toggle_night_guard(building: Dictionary) -> void:
	"""Toggle guardia nocturna en la torre."""
	building["night_guard"] = not building.get("night_guard", false)
	var is_on: bool = building["night_guard"]
	
	var gm = (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else (h.get_node_or_null("/root/Services").game_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/GameManager3D")))
	if gm:
		if is_on:
			gm.game_notification.emit("🌙 Guardia nocturna activada", "info")
		else:
			gm.game_notification.emit("😴 Guardia nocturna desactivada", "info")
	
	# Refrescar panel completo para actualizar el botón
	show_building_info(building)
	h._show_building_info(building)


func _build_demolish_button(building: Dictionary) -> void:
	"""Agregar botón de demolición al panel del edificio."""
	if building.get("type", "") == "camp": return
	if not building.get("active", false): return
	
	# Separador
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.15, 0.1, 0.4))
	h._inv_container.add_child(sep)
	
	# Info de refund
	var data: Dictionary = building.get("data", {})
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
	
	# Botón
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


func _on_demolish_building(building: Dictionary) -> void:
	"""Callback del botón de demoler."""
	var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
	if not bm_node or not bm_node.has_method("demolish_building"): return
	
	bm_node.demolish_building(building)
	
	# Cerrar panel
	h._villager_panel.visible = false
	h._panel_visible = false
	h._selected_building = {}
	h._hide_selection_circle()


func refresh_villager_panel() -> void:
	var v = h._selected_villager
	if not v or not is_instance_valid(v): return
	
	# Limpiar inv_container completamente (puede tener controles de construcción previos)
	if is_instance_valid(h._inv_container):
		for child in h._inv_container.get_children():
			h._inv_container.remove_child(child)
			child.queue_free()
	
	# Restaurar visibilidad de stats (ocultas por building/construction/deposit)
	h._bars_container.visible = true
	h._buffs_container.visible = true
	
	h._vp_name.text = "%s %s" % ["♂" if v.gender == "male" else "♀", v.villager_name]
	var job_icons: Dictionary = {"idle": "😴", "lumberjack": "🪓", "forager": "🫐", "farmer": "🌾", "miner": "⛏️", "gatherer": "🧺", "builder": "🔨", "watchman": "🏹"}
	var job_names: Dictionary = {"idle": "Inactivo", "lumberjack": "Leñador", "forager": "Recolector", "farmer": "Granjero", "miner": "Minero", "gatherer": "Recolector", "builder": "Constructor", "watchman": "Vigía"}
	h._vp_job.text = "%s %s" % [job_icons.get(v.job, "❓"), job_names.get(v.job, v.job.capitalize())]
	var trait_names: Dictionary = {0: "Normal", 1: "Madrugador 🌅", 2: "Noctámbulo 🦉", 3: "Glotón 🍖", 4: "Sociable 🗣️", 5: "Trabajador 💪"}
	h._vp_trait.text = "✨ %s | 🎂 %d años" % [trait_names.get(v.needs.villager_trait, "?"), int(v.needs.age)]
	
	h._update_bar("health", v.needs.health, 100.0)
	h._update_bar("hunger", v.needs.hunger, 100.0)
	h._update_bar("energy", v.needs.energy, 100.0)
	h._update_bar("happiness", v.needs.happiness, 100.0)
	h._update_bar("thirst", v.needs.thirst, 100.0)
	h._update_bar("warmth", v.needs.warmth, 100.0)
	
	# State
	var state_names: Dictionary = {
		0: "⏳ Inactivo", 1: "🚶 Caminando", 2: "🏠 Volviendo a casa",
		3: "😴 Durmiendo", 4: "🍖 Comiendo", 5: "💧 Bebiendo",
		6: "🗣️ Socializando", 7: "😵 Exhausto", 8: "💺 Descansando",
		9: "🔍 Buscando recurso", 10: "📦 Recogiendo", 11: "📦 Llevando al almacén",
		12: "🔍 Buscando árbol", 13: "🚶 Yendo al árbol",
		14: "🪓 Talando", 15: "📦 Llevando madera",
		16: "💧 Buscando agua", 17: "💧 Llevando agua",
		18: "🍖 Buscando comida", 19: "📦 Depositando",
		20: "🐺🏃 ¡Huyendo de lobo!", 21: "🏕️ Escondido en el campamento",
		22: "📦 Llevando materiales", 23: "🔨 Construyendo",
		24: "🏠 Abasteciendo hogar",
		25: "🔍 Buscando bayas", 26: "🚶 Yendo al parche",
		27: "🫐 Recolectando", 28: "📦 Llevando comida",
		29: "🌾 Buscando tarea", 30: "🚶 Yendo a parcela",
		31: "🌾 Trabajando parcela", 32: "📦 Llevando cosecha",
		33: "🔍 Buscando depósito", 34: "🚶 Yendo a mina",
		35: "⛏️ Minando", 36: "📦 Llevando piedra",
		37: "🏰 Yendo al punto de reunión", 38: "🛡️ Patrullando", 39: "⚔️ Atacando enemigo",
		40: "⚔️ ¡En combate!", 41: "🏃 Retirándose",
		42: "🪜 Subiendo a la torre", 43: "🏹 Vigilando desde la torre",
	}
	h._vp_state.text = state_names.get(v.state, "❓ Estado %d" % v.state)
	
	# Enfermedad
	if v.needs.is_sick:
		var sick_names: Dictionary = {"cold": "Resfriado 🤧", "food_poisoning": "Intoxicación 🤢", "plague": "Peste 💀", "rabies": "Rabia 🦠"}
		h._vp_sick.text = "🩺 %s" % sick_names.get(v.needs.sickness_type, "Enfermo")
		h._vp_sick.visible = true
	else:
		h._vp_sick.visible = false
	
	# Embarazo
	h._vp_pregnant.visible = v.needs.is_pregnant
	if v.needs.is_pregnant:
		h._vp_pregnant.text = "🤰 Embarazada (%.0f días)" % v.needs.pregnancy_timer
	
	# Buffs/debuffs
	var buffs: Array = v.needs.mood_buffs
	while h._buffs_container.get_child_count() < buffs.size():
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 9)
		h._buffs_container.add_child(lbl)
	
	for i in range(h._buffs_container.get_child_count()):
		var lbl = h._buffs_container.get_child(i) as Label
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
	
	# Inventario
	var valid_inv_keys: Array = []
	for key in v.inventory:
		if v.inventory[key] > 0: valid_inv_keys.append(key)
	var needed_labels: int = maxi(valid_inv_keys.size(), 1)
	while h._inv_container.get_child_count() < needed_labels + 5: # +5 para bolsillo
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 9)
		h._inv_container.add_child(lbl)
	
	var lbl_idx: int = 0
	for i in range(valid_inv_keys.size()):
		var lbl = h._inv_container.get_child(lbl_idx) as Label
		var key = valid_inv_keys[i]
		var inv_icons: Dictionary = {"wood": "🪵", "stone": "🪨", "berries": "🫐", "food": "🍖"}
		lbl.text = "  %s %s: %d" % [inv_icons.get(key, "📦"), key, v.inventory[key]]
		lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.7))
		lbl.visible = true
		lbl_idx += 1
	
	if valid_inv_keys.is_empty():
		var lbl = h._inv_container.get_child(lbl_idx) as Label
		lbl.text = "  (manos vacías)"
		lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.4))
		lbl.visible = true
		lbl_idx += 1
	
	# Bolsillo (raciones personales)
	var pocket_food: Array = v.pocket.get("food", [])
	if pocket_food.size() > 0:
		var pocket_lbl = h._inv_container.get_child(lbl_idx) as Label
		pocket_lbl.text = "🎒 Bolsillo:"
		pocket_lbl.add_theme_color_override("font_color", Color(0.9, 0.75, 0.4))
		pocket_lbl.visible = true
		lbl_idx += 1
		for ration in pocket_food:
			if lbl_idx >= h._inv_container.get_child_count(): break
			var r_lbl = h._inv_container.get_child(lbl_idx) as Label
			r_lbl.text = "  %s %s" % [ration.get("icon", "🍖"), ration.get("name", "ración")]
			r_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.6))
			r_lbl.visible = true
			lbl_idx += 1
	
	# Ocultar labels sobrantes
	for i in range(lbl_idx, h._inv_container.get_child_count()):
		h._inv_container.get_child(i).visible = false


func show_construction_info(site: Dictionary) -> void:
	"""Mostrar panel de información de un sitio de construcción con controles de constructores."""
	h._selected_villager = null
	h._selected_building = {}
	h._panel_visible = true
	h._villager_panel.visible = true
	
	# Ocultar stats de aldeano
	h._bars_container.visible = false
	h._buffs_container.visible = false
	for child in h._inv_container.get_children():
		h._inv_container.remove_child(child)
		child.queue_free()
	
	_build_construction_controls(site)
	_update_construction_texts(site)


func refresh_construction_info(site: Dictionary) -> void:
	"""Actualizar solo los textos del panel de construcción (NO recrea botones)."""
	if site.is_empty(): return
	
	# Si la construcción se completó, cerrar panel
	if site.get("construction_state", "") in ["complete", "cancelled"]:
		h._villager_panel.visible = false
		h._panel_visible = false
		h._selected_site = {}
		return
	
	_update_construction_texts(site)
	
	# Actualizar estado de botones +/- sin recrearlos
	var max_builders: int = site.get("max_builders", 3)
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


func _update_construction_texts(site: Dictionary) -> void:
	"""Actualizar textos de nombre, fase, recursos, trabajadores."""
	var data: Dictionary = site.get("data", {})
	var state: String = site.get("construction_state", "delivering")
	var max_builders: int = site.get("max_builders", 3)
	
	# Nombre del edificio
	h._vp_name.text = "🏗️ %s (En construcción)" % data.get("name", site.get("type", "?"))
	
	# Fase
	var phase_text: String = ""
	match state:
		"delivering": phase_text = "📦 Entregando recursos"
		"building": phase_text = "🔨 Construyendo"
		_: phase_text = state
	if max_builders == 0:
		phase_text = "⏸️ Pausado"
	h._vp_job.text = phase_text
	h._vp_trait.text = ""
	
	# Estado detallado
	var status_parts: Array[String] = []
	
	# Recursos
	var needed: Dictionary = site.get("resources_needed", {})
	var delivered: Dictionary = site.get("resources_delivered", {})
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
		var progress: float = site.get("build_progress", 0.0)
		status_parts.append("")
		status_parts.append("━━━ 🔨 Progreso ━━━")
		status_parts.append("  📊 %d%% completado" % int(progress * 100))
	
	# Trabajadores activos
	status_parts.append("")
	status_parts.append("━━━ 👷 Constructores ━━━")
	
	# Contar válidos
	var haulers: Array = site.get("haulers", [])
	var builders: Array = site.get("builders", [])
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
	
	h._vp_state.text = "\n".join(status_parts)
	h._vp_sick.visible = false
	h._vp_pregnant.visible = false


func _build_construction_controls(site: Dictionary) -> void:
	"""Crear botones +/- constructores (solo se llama una vez al seleccionar)."""
	var max_builders: int = site.get("max_builders", 3)
	
	# ── Controles +/- constructores ──
	var controls_hbox := HBoxContainer.new()
	controls_hbox.name = "BuilderControls"
	controls_hbox.add_theme_constant_override("separation", 6)
	controls_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	
	# Botón -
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
	
	# Número actual
	var lbl_count := Label.new()
	lbl_count.name = "LblCount"
	lbl_count.text = "👷 %d" % max_builders
	lbl_count.add_theme_font_size_override("font_size", 16)
	lbl_count.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	lbl_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_count.custom_minimum_size.x = 50
	controls_hbox.add_child(lbl_count)
	
	# Botón +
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
	
	# Label explicativo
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
	
	# Separador
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.3, 0.25, 0.15))
	h._inv_container.add_child(sep)
	
	# Hint cancelar
	var hint2 := Label.new()
	hint2.text = "Click derecho para cancelar construcción"
	hint2.add_theme_font_size_override("font_size", 8)
	hint2.add_theme_color_override("font_color", Color(0.7, 0.4, 0.3))
	hint2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h._inv_container.add_child(hint2)


func _on_builder_change(site: Dictionary, delta: int) -> void:
	"""Callback de botones +/- constructores."""
	var bm_node = (h.get_node_or_null("/root/Services").building_manager if h.get_node_or_null("/root/Services") else h.get_node_or_null("/root/Main/BuildingManager"))
	if not bm_node: return
	if site.is_empty(): return
	
	var current: int = site.get("max_builders", 3)
	bm_node.set_max_builders(site, current + delta)
	
	# Actualizar textos y estado de botones inmediatamente
	refresh_construction_info(site)


func show_generic_info(text: String) -> void:
	h._selected_villager = null
	h._selected_building = {}
	h._panel_visible = true
	h._villager_panel.visible = true
	# Ocultar stats de aldeano
	h._bars_container.visible = false
	h._buffs_container.visible = false
	h._vp_name.text = ""
	h._vp_job.text = ""
	h._vp_state.text = ""
	h._vp_trait.text = ""
	h._vp_sick.visible = false
	h._vp_pregnant.visible = false
	# Usar inv_container para mostrar la info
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
