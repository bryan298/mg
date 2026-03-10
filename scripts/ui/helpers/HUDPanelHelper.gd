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
	
	for key in h._bars:
		h._bars[key]["container"].visible = false
	for child in h._buffs_container.get_children(): child.queue_free()
	for child in h._inv_container.get_children(): child.queue_free()


func _build_camp_status(parts: Array[String], building: Dictionary) -> void:
	var gm = h.get_node_or_null("/root/GameManager3D")
	if gm:
		parts.append("")
		parts.append("━━━ 📦 Materias Primas ━━━")
		var res: Dictionary = gm.resources
		parts.append("  🪵 Madera: %d" % res.get("wood", 0))
		parts.append("  🪨 Piedra: %d" % res.get("stone", 0))
	
	var fm = h.get_node_or_null("/root/Main/FoodManager")
	if fm and fm.has_method("get_food_summary"):
		parts.append("")
		parts.append("━━━ 🍽️ Alimentos ━━━")
		var food_summary: Dictionary = fm.get_food_summary()
		if food_summary.is_empty():
			parts.append("  (Sin alimentos)")
		else:
			var food_icons: Dictionary = {
				"berries": "🫐", "apple": "🍎", "cooked_meat": "🥩",
				"raw_meat": "🍖", "bread": "🍞", "vegetable": "🥕",
				"fish": "🐟", "water": "💧",
			}
			for food_type in food_summary:
				var count: int = food_summary[food_type]
				if count > 0:
					var ico: String = food_icons.get(food_type, "🍽️")
					var food_name: String = food_type.replace("_", " ").capitalize()
					parts.append("  %s %s: %d" % [ico, food_name, count])
		
		parts.append("")
		parts.append("🍴 Total comida: %d" % fm.get_total_food_count())
	elif fm:
		parts.append("")
		parts.append("━━━ 🍽️ Alimentos ━━━")
		parts.append("  🍴 Total: %d" % fm.get_total_food_count())
	
	var pantry: Dictionary = building.get("pantry", {})
	if not pantry.is_empty():
		if pantry.get("water", 0) > 0:
			parts.append("  💧 Agua: %d" % pantry["water"])
		if pantry.get("firewood", 0) > 0:
			parts.append("  🔥 Leña: %d" % pantry["firewood"])
	
	parts.append("")
	parts.append("━━━ 🏘️ Aldea ━━━")
	var vm = h.get_node_or_null("/root/Main/VillagerManager")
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
	var bm_node = h.get_node_or_null("/root/Main/BuildingManager")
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
	
	var pantry: Dictionary = building.get("pantry", {})
	if not pantry.is_empty():
		if pantry.get("water", 0) > 0:
			parts.append("💧 Agua: %d" % pantry["water"])
		if pantry.get("firewood", 0) > 0:
			parts.append("🪵 Leña: %d" % pantry["firewood"])
	
	var stored: Dictionary = building.get("stored", {})
	if not stored.is_empty():
		var storage_data: Dictionary = data.get("storage", {})
		for res in stored:
			if stored[res] > 0 or storage_data.has(res):
				var icons_d: Dictionary = {"wood": "🪵", "stone": "🪨"}
				var max_cap: int = storage_data.get(res, 99)
				parts.append("%s %s: %d/%d" % [icons_d.get(res, "📦"), res, stored[res], max_cap])
	
	# Radio de trabajo (si tiene work_radius)
	if data.has("work_radius"):
		var radius: float = data.get("work_radius", 25.0)
		parts.append("")
		parts.append("🎯 Radio de trabajo: %.0f u" % radius)
		# Crear botón de reubicación (se hace aparte en el HUD)
		h._selected_building = building


func refresh_villager_panel() -> void:
	var v = h._selected_villager
	if not v or not is_instance_valid(v): return
	
	# Limpiar cualquier cosa que no sea Label (ej. el botón de reubicar de la choza)
	for child in h._inv_container.get_children():
		if not child is Label:
			h._inv_container.remove_child(child)
			child.queue_free()
	
	for key in h._bars:
		h._bars[key]["container"].visible = true
	
	h._vp_name.text = "%s %s" % ["♂" if v.gender == "male" else "♀", v.villager_name]
	var job_icons: Dictionary = {"idle": "😴", "lumberjack": "🪓", "gatherer": "🧺", "builder": "🔨"}
	h._vp_job.text = "%s %s" % [job_icons.get(v.job, "❓"), v.job.capitalize()]
	var trait_names: Dictionary = {0: "Normal", 1: "Glotón 🍖", 2: "Trabajador 💪", 3: "Sociable 🗣️", 4: "Madrugador 🌅", 5: "Noctámbulo 🦉"}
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
