class_name HUDFarmPanel
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  HUDFarmPanel.gd — Panel dedicado de granja (estilo Farthest Frontier)
##  Ventana ancha centrada con grilla de parcelas, stats, selector de cultivo
## ═══════════════════════════════════════════════════════════

var h: Variant  # HUD3D
var _panel: PanelContainer = null
var _building = null
var _farm_mgr: Node = null
var _farm_idx: int = -1
var _last_selected_crop: String = ""
var _last_seeds_hash: int = 0
var _worker_lbl_count: Label = null
var _worker_container: HBoxContainer = null

# ── Nodos internos ──
var _title_lbl: Label = null
var _grid: GridContainer = null
var _moisture_bar: ProgressBar = null
var _moisture_lbl: Label = null
var _fertility_bar: ProgressBar = null
var _fertility_lbl: Label = null
var _weather_lbl: Label = null
var _crop_name_lbl: Label = null
var _crop_info_lbl: Label = null
var _seeds_container: VBoxContainer = null
var _crop_buttons_container: VBoxContainer = null
var _workers_lbl: Label = null
var _plot_cells: Array = []  # Array de ColorRect

# Colores de estado de parcela
const PLOT_COLORS: Dictionary = {
	0: Color(0.35, 0.25, 0.15),     # FALLOW - marrón claro
	1: Color(0.25, 0.18, 0.10),     # TILLED - marrón oscuro
	2: Color(0.2, 0.45, 0.15),      # PLANTED - verde claro
	3: Color(0.15, 0.55, 0.1),      # GROWING - verde
	4: Color(0.85, 0.75, 0.25),     # READY - dorado
	5: Color(0.5, 0.15, 0.1),       # ROTTEN - rojo oscuro
}

const PLOT_STATE_NAMES: Array = ["Barbecho", "Arada", "Sembrada", "Creciendo", "¡Lista!", "Podrida"]
const PLOT_STATE_ICONS: Array = ["🟤", "🟫", "🌱", "🌿", "✨", "💀"]


func _init(hud) -> void:
	h = hud


func get_farm_manager() -> Node:
	if _farm_mgr and is_instance_valid(_farm_mgr):
		return _farm_mgr
	var svc = h.get_node_or_null("/root/Services") if h else null
	if svc and "farm_manager" in svc:
		_farm_mgr = svc.farm_manager
	else:
		_farm_mgr = h.get_node_or_null("/root/Main/FarmManager") if h else null
	return _farm_mgr


func show(building) -> void:
	"""Mostrar el panel de granja para un edificio farm."""
	_building = building
	var fm = get_farm_manager()
	if not fm:
		return
	_farm_idx = fm.get_farm_for_building(building)
	if _farm_idx < 0:
		return
	
	if not _panel:
		_build_panel()
	
	_refresh_content()
	_panel.visible = true


func hide() -> void:
	if _panel:
		_panel.visible = false
	_building = null


func is_visible() -> bool:
	return _panel != null and _panel.visible


func refresh() -> void:
	"""Actualizar datos sin redibujar toda la UI."""
	if not is_visible() or not _building:
		return
	_refresh_content()


## ═══ CONSTRUCCIÓN DEL PANEL ═══

func _build_panel() -> void:
	# ── Panel principal: centrado abajo, ancho ──
	_panel = PanelContainer.new()
	_panel.name = "FarmPanel"
	# Centrado en pantalla
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left = -320
	_panel.offset_right = 320
	_panel.offset_top = -175
	_panel.offset_bottom = 175
	_panel.z_index = 10
	
	# Estilo medieval oscuro
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.04, 0.94)
	style.set_corner_radius_all(12)
	style.set_border_width_all(2)
	style.border_color = Color(0.65, 0.50, 0.18, 0.85)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0, 4)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_panel.add_theme_stylebox_override("panel", style)
	
	# Layout principal: VBox > [título, separador, contenido HBox]
	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(main_vbox)
	
	# ── TÍTULO + CERRAR ──
	var title_hbox := HBoxContainer.new()
	main_vbox.add_child(title_hbox)
	
	_title_lbl = Label.new()
	_title_lbl.text = "🌾 Granja"
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.40))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_hbox.add_child(_title_lbl)
	
	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(28, 28)
	close_btn.add_theme_font_size_override("font_size", 14)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = Color(0.2, 0.08, 0.08, 0.8)
	cb_style.set_corner_radius_all(6)
	cb_style.set_border_width_all(1)
	cb_style.border_color = Color(0.7, 0.3, 0.2, 0.6)
	close_btn.add_theme_stylebox_override("normal", cb_style)
	close_btn.add_theme_color_override("font_color", Color(1, 0.5, 0.4))
	close_btn.pressed.connect(func(): hide(); h._panel_visible = false; h._selected_building = null)
	title_hbox.add_child(close_btn)
	
	# Separador dorado
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.65, 0.50, 0.18, 0.6))
	sep.add_theme_constant_override("separation", 4)
	main_vbox.add_child(sep)
	
	# ── CONTENIDO: 2 COLUMNAS ──
	var content_hbox := HBoxContainer.new()
	content_hbox.add_theme_constant_override("separation", 16)
	content_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(content_hbox)
	
	# ═══ COLUMNA IZQUIERDA: Grilla + Stats ═══
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size.x = 280
	left_col.add_theme_constant_override("separation", 6)
	content_hbox.add_child(left_col)
	
	_build_left_column(left_col)
	
	# Separador vertical
	var vsep := VSeparator.new()
	vsep.add_theme_color_override("separator", Color(0.5, 0.4, 0.18, 0.4))
	content_hbox.add_child(vsep)
	
	# ═══ COLUMNA DERECHA: Cultivo + Semillas ═══
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	content_hbox.add_child(right_col)
	
	_build_right_column(right_col)
	
	h.add_child(_panel)
	_panel.visible = false


func _build_left_column(parent: VBoxContainer) -> void:
	# ── Sección: Campo ──
	var field_lbl := Label.new()
	field_lbl.text = "📐 Estado del Campo"
	field_lbl.add_theme_font_size_override("font_size", 13)
	field_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	parent.add_child(field_lbl)
	
	# Grilla de parcelas (4x4)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 3)
	_grid.add_theme_constant_override("v_separation", 3)
	parent.add_child(_grid)
	
	_plot_cells.clear()
	for i in 16:
		var cell := _create_plot_cell(i)
		_grid.add_child(cell)
		_plot_cells.append(cell)
	
	# ── Stats del suelo ──
	var stats_lbl := Label.new()
	stats_lbl.text = "🌍 Condiciones del Suelo"
	stats_lbl.add_theme_font_size_override("font_size", 12)
	stats_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	parent.add_child(stats_lbl)
	
	# Humedad
	var moist_hbox := HBoxContainer.new()
	moist_hbox.add_theme_constant_override("separation", 6)
	parent.add_child(moist_hbox)
	
	var moist_icon := Label.new()
	moist_icon.text = "💧"
	moist_icon.add_theme_font_size_override("font_size", 14)
	moist_hbox.add_child(moist_icon)
	
	_moisture_bar = _create_stat_bar(Color(0.2, 0.5, 0.85))
	moist_hbox.add_child(_moisture_bar)
	
	_moisture_lbl = Label.new()
	_moisture_lbl.text = "50%"
	_moisture_lbl.add_theme_font_size_override("font_size", 11)
	_moisture_lbl.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_moisture_lbl.custom_minimum_size.x = 35
	moist_hbox.add_child(_moisture_lbl)
	
	# Fertilidad
	var fert_hbox := HBoxContainer.new()
	fert_hbox.add_theme_constant_override("separation", 6)
	parent.add_child(fert_hbox)
	
	var fert_icon := Label.new()
	fert_icon.text = "🌿"
	fert_icon.add_theme_font_size_override("font_size", 14)
	fert_hbox.add_child(fert_icon)
	
	_fertility_bar = _create_stat_bar(Color(0.3, 0.7, 0.25))
	fert_hbox.add_child(_fertility_bar)
	
	_fertility_lbl = Label.new()
	_fertility_lbl.text = "100%"
	_fertility_lbl.add_theme_font_size_override("font_size", 11)
	_fertility_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 0.5))
	_fertility_lbl.custom_minimum_size.x = 35
	fert_hbox.add_child(_fertility_lbl)
	
	# Clima
	_weather_lbl = Label.new()
	_weather_lbl.text = "☀️ Sin lluvia hoy"
	_weather_lbl.add_theme_font_size_override("font_size", 11)
	_weather_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.8))
	parent.add_child(_weather_lbl)
	
	# Trabajadores
	_workers_lbl = Label.new()
	_workers_lbl.text = "👷 0/0 granjeros"
	_workers_lbl.add_theme_font_size_override("font_size", 11)
	_workers_lbl.add_theme_color_override("font_color", Color(0.85, 0.75, 0.55))
	parent.add_child(_workers_lbl)
	
	# Controles +/- trabajadores
	_worker_container = HBoxContainer.new()
	_worker_container.add_theme_constant_override("separation", 6)
	_worker_container.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(_worker_container)
	
	var btn_minus := Button.new()
	btn_minus.text = "−"
	btn_minus.custom_minimum_size = Vector2(30, 28)
	btn_minus.add_theme_font_size_override("font_size", 14)
	btn_minus.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(0.25, 0.08, 0.08, 0.9)
	ms.set_corner_radius_all(6)
	ms.set_border_width_all(1)
	ms.border_color = Color(0.8, 0.3, 0.3, 0.7)
	btn_minus.add_theme_stylebox_override("normal", ms)
	var msh := ms.duplicate()
	msh.bg_color = Color(0.35, 0.1, 0.1, 1.0)
	msh.border_color = Color(1.0, 0.4, 0.4, 1.0)
	btn_minus.add_theme_stylebox_override("hover", msh)
	btn_minus.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
	btn_minus.pressed.connect(_on_worker_change.bind(-1))
	_worker_container.add_child(btn_minus)
	
	_worker_lbl_count = Label.new()
	_worker_lbl_count.text = "🛠️ 1"
	_worker_lbl_count.add_theme_font_size_override("font_size", 14)
	_worker_lbl_count.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	_worker_lbl_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_worker_lbl_count.custom_minimum_size.x = 40
	_worker_container.add_child(_worker_lbl_count)
	
	var btn_plus := Button.new()
	btn_plus.text = "+"
	btn_plus.custom_minimum_size = Vector2(30, 28)
	btn_plus.add_theme_font_size_override("font_size", 14)
	btn_plus.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.2, 0.08, 0.9)
	ps.set_corner_radius_all(6)
	ps.set_border_width_all(1)
	ps.border_color = Color(0.3, 0.7, 0.3, 0.7)
	btn_plus.add_theme_stylebox_override("normal", ps)
	var psh := ps.duplicate()
	psh.bg_color = Color(0.1, 0.3, 0.1, 1.0)
	psh.border_color = Color(0.4, 0.9, 0.4, 1.0)
	btn_plus.add_theme_stylebox_override("hover", psh)
	btn_plus.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	btn_plus.pressed.connect(_on_worker_change.bind(1))
	_worker_container.add_child(btn_plus)


func _build_right_column(parent: VBoxContainer) -> void:
	# ── Cultivo seleccionado ──
	_crop_name_lbl = Label.new()
	_crop_name_lbl.text = "🌱 Ningún cultivo seleccionado"
	_crop_name_lbl.add_theme_font_size_override("font_size", 14)
	_crop_name_lbl.add_theme_color_override("font_color", Color(0.95, 0.88, 0.50))
	parent.add_child(_crop_name_lbl)
	
	_crop_info_lbl = Label.new()
	_crop_info_lbl.text = ""
	_crop_info_lbl.add_theme_font_size_override("font_size", 10)
	_crop_info_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.6))
	parent.add_child(_crop_info_lbl)
	
	# Separador
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.4, 0.35, 0.18, 0.4))
	parent.add_child(sep)
	
	# ── Semillas disponibles ──
	var seeds_title := Label.new()
	seeds_title.text = "🌰 Semillas Disponibles"
	seeds_title.add_theme_font_size_override("font_size", 12)
	seeds_title.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	parent.add_child(seeds_title)
	
	_seeds_container = VBoxContainer.new()
	_seeds_container.add_theme_constant_override("separation", 2)
	parent.add_child(_seeds_container)
	
	# Separador
	var sep2 := HSeparator.new()
	sep2.add_theme_color_override("separator", Color(0.4, 0.35, 0.18, 0.4))
	parent.add_child(sep2)
	
	# ── Selector de cultivo (scroll) ──
	var crop_title := Label.new()
	crop_title.text = "🌱 Elegir Cultivo"
	crop_title.add_theme_font_size_override("font_size", 12)
	crop_title.add_theme_color_override("font_color", Color(0.85, 0.75, 0.45))
	parent.add_child(crop_title)
	
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = 80
	parent.add_child(scroll)
	
	_crop_buttons_container = VBoxContainer.new()
	_crop_buttons_container.add_theme_constant_override("separation", 3)
	_crop_buttons_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_crop_buttons_container)


## ═══ COMPONENTES UI ═══

func _create_plot_cell(idx: int) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(56, 36)
	
	var cell_style := StyleBoxFlat.new()
	cell_style.bg_color = PLOT_COLORS[0]
	cell_style.set_corner_radius_all(4)
	cell_style.set_border_width_all(1)
	cell_style.border_color = Color(0.3, 0.25, 0.15, 0.5)
	cell_style.content_margin_left = 2
	cell_style.content_margin_right = 2
	cell_style.content_margin_top = 1
	cell_style.content_margin_bottom = 1
	cell.add_theme_stylebox_override("panel", cell_style)
	
	var lbl := Label.new()
	lbl.name = "CellLabel"
	lbl.text = ""
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.add_child(lbl)
	
	return cell


func _create_stat_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(140, 14)
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 50
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.1, 0.08, 0.06, 0.9)
	bg_style.set_corner_radius_all(4)
	bg_style.set_border_width_all(1)
	bg_style.border_color = Color(0.3, 0.25, 0.15, 0.5)
	bar.add_theme_stylebox_override("background", bg_style)
	
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill_style)
	
	return bar


## ═══ ACTUALIZACIÓN DE CONTENIDO ═══

func _refresh_content() -> void:
	var fm = get_farm_manager()
	if not fm or _farm_idx < 0:
		return
	
	var info: Dictionary = fm.get_farm_info(_farm_idx)
	if info.is_empty():
		return
	
	# ── Título ──
	_title_lbl.text = "🌾 Granja — Día %d" % _get_day()
	
	# ── Grilla de parcelas ──
	var farm = fm.farms[_farm_idx]
	var plots: Array = farm.plots
	var grid_size: int = mini(plots.size(), _plot_cells.size())
	
	# Ajustar columnas según tamaño de granja
	var cols: int = farm.size_x if "size_x" in farm else 4
	if _grid.columns != cols:
		_grid.columns = cols
	
	for i in grid_size:
		var plot = plots[i]
		var cell: PanelContainer = _plot_cells[i]
		var state: int = plot.state
		
		# Color de fondo según estado
		var color: Color = PLOT_COLORS.get(state, PLOT_COLORS[0])
		var cell_style: StyleBoxFlat = cell.get_theme_stylebox("panel").duplicate()
		cell_style.bg_color = color
		
		# Borde especial para parcelas listas (dorado brillante)
		if state == 4:  # READY
			cell_style.border_color = Color(1.0, 0.85, 0.2, 0.9)
			cell_style.set_border_width_all(2)
		elif state == 5:  # ROTTEN
			cell_style.border_color = Color(0.8, 0.2, 0.1, 0.7)
			cell_style.set_border_width_all(2)
		else:
			cell_style.border_color = Color(0.3, 0.25, 0.15, 0.5)
			cell_style.set_border_width_all(1)
		
		cell.add_theme_stylebox_override("panel", cell_style)
		
		# Texto en la celda
		var lbl: Label = cell.get_node("CellLabel")
		if state in [2, 3]:  # PLANTED/GROWING
			var crop_data: Dictionary = CropDatabase.get_crop(plot.crop_type)
			var grow_days: int = crop_data.get("grow_days", 0) if not crop_data.is_empty() else 0
			var icon: String = crop_data.get("icon", "🌱") if not crop_data.is_empty() else "🌱"
			lbl.text = "%s %d/%d" % [icon, plot.growth_day, grow_days]
		elif state == 4:  # READY
			var crop_data: Dictionary = CropDatabase.get_crop(plot.crop_type)
			var icon: String = crop_data.get("icon", "✨") if not crop_data.is_empty() else "✨"
			lbl.text = "%s ¡Lista!" % icon
			lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.5))
		elif state == 5:  # ROTTEN
			lbl.text = "💀"
			lbl.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
		elif state == 1:  # TILLED
			lbl.text = "Arada"
			lbl.add_theme_color_override("font_color", Color(0.7, 0.6, 0.4))
		else:
			lbl.text = ""
			lbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	
	# Ocultar celdas extra si hay menos de 16 parcelas
	for i in range(grid_size, _plot_cells.size()):
		_plot_cells[i].visible = false
	for i in range(0, grid_size):
		_plot_cells[i].visible = true
	
	# ── Humedad y fertilidad promedio ──
	_moisture_bar.value = info["avg_moisture"]
	_moisture_lbl.text = "%d%%" % info["avg_moisture"]
	
	_fertility_bar.value = info["avg_fertility"]
	_fertility_lbl.text = "%d%%" % info["avg_fertility"]
	
	# Colores dinámicos
	if info["avg_moisture"] < 30:
		_moisture_lbl.add_theme_color_override("font_color", Color(1.0, 0.5, 0.3))
	elif info["avg_moisture"] < 50:
		_moisture_lbl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	else:
		_moisture_lbl.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	
	if info["avg_fertility"] < 30:
		_fertility_lbl.add_theme_color_override("font_color", Color(1.0, 0.5, 0.3))
	elif info["avg_fertility"] < 60:
		_fertility_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	else:
		_fertility_lbl.add_theme_color_override("font_color", Color(0.6, 0.9, 0.5))
	
	# ── Clima ──
	if info["is_raining"]:
		_weather_lbl.text = "🌧️ ¡Está lloviendo! (+humedad)"
		_weather_lbl.add_theme_color_override("font_color", Color(0.5, 0.7, 1.0))
	else:
		var rain_hours: Dictionary = info.get("rain_hours", {})
		if not rain_hours.is_empty():
			_weather_lbl.text = "🌧️ Lluvia: %02d:00 — %02d:00" % [
				int(rain_hours.get("start", 0)), int(rain_hours.get("end", 0))]
			_weather_lbl.add_theme_color_override("font_color", Color(0.6, 0.7, 0.9))
		else:
			_weather_lbl.text = "☀️ Sin lluvia hoy"
			_weather_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.5))
	
	# ── Trabajadores ──
	if _building:
		var workers: Array = _building.workers
		var data: Dictionary = _building.data
		var max_w: int = data.workers
		var valid: int = 0
		var names: Array[String] = []
		for w in workers:
			if is_instance_valid(w) and w.is_alive:
				valid += 1
				names.append(w.villager_name)
		_workers_lbl.text = "👷 %d/%d — %s" % [valid, max_w, ", ".join(names) if names.size() > 0 else "Sin asignar"]
		if _worker_lbl_count:
			var bm_node = h._panel_helper._bm if h._panel_helper else null
			var cur_max: int = max_w
			if bm_node and bm_node.has_method("get_max_workers"):
				cur_max = bm_node.get_max_workers(_building)
			_worker_lbl_count.text = "🛠️ %d" % cur_max
	
	# ── Cultivo seleccionado ──
	var selected_crop: String = farm.selected_crop
	if selected_crop != "":
		var crop: Dictionary = CropDatabase.get_crop(selected_crop)
		var icon: String = crop.get("icon", "🌱")
		var cname: String = crop.get("name", selected_crop)
		_crop_name_lbl.text = "%s %s" % [icon, cname]
		
		var grow_d: int = crop.get("grow_days", 0)
		var yield_min: int = crop.get("yield_min", 0)
		var yield_max: int = crop.get("yield_max", 0)
		var water_need: int = crop.get("water_need", 0)
		var fert_cost: int = crop.get("fertility_cost", 0)
		var seasons: Array = crop.get("seasons", [])
		var season_names: Array = []
		var s_map: Dictionary = {0: "🌸Prim", 1: "☀️Ver", 2: "🍂Oto", 3: "❄️Inv"}
		for s in seasons:
			season_names.append(s_map.get(s, "?"))
		
		_crop_info_lbl.text = "⏱️ %d días | 🌾 %d-%d | 💧 %d%% | 🌿 -%d\n📅 %s" % [
			grow_d, yield_min, yield_max, water_need, fert_cost,
			" ".join(season_names)]
	else:
		_crop_name_lbl.text = "🚫 Sin cultivo seleccionado"
		_crop_info_lbl.text = "Elige un cultivo abajo para empezar"
	
	# ── Semillas ──
	for child in _seeds_container.get_children():
		child.queue_free()
	
	var has_seeds: bool = false
	for ct in fm.seeds:
		var count: int = fm.seeds[ct]
		if count <= 0: continue
		has_seeds = true
		var crop: Dictionary = CropDatabase.get_crop(ct)
		var seed_lbl := Label.new()
		seed_lbl.text = "  %s %s: %d" % [crop.get("icon", "🌰"), crop.get("name", ct), count]
		seed_lbl.add_theme_font_size_override("font_size", 11)
		seed_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.55))
		_seeds_container.add_child(seed_lbl)
	
	if not has_seeds:
		var empty_lbl := Label.new()
		empty_lbl.text = "  (Sin semillas)"
		empty_lbl.add_theme_font_size_override("font_size", 10)
		empty_lbl.add_theme_color_override("font_color", Color(0.5, 0.4, 0.3))
		_seeds_container.add_child(empty_lbl)
	
	# ── Botones de cultivo (solo recrear si cambió la selección o semillas) ──
	var seeds_hash: int = 0
	for k in fm.seeds:
		seeds_hash += fm.seeds[k] * hash(k)
	var cur_crop: String = farm.selected_crop
	if cur_crop != _last_selected_crop or seeds_hash != _last_seeds_hash:
		_last_selected_crop = cur_crop
		_last_seeds_hash = seeds_hash
		_refresh_crop_buttons()


func _refresh_crop_buttons() -> void:
	for child in _crop_buttons_container.get_children():
		child.queue_free()
	
	var fm = get_farm_manager()
	if not fm: return
	
	var gm = h.get_node_or_null("/root/GameManager3D")
	if not gm: gm = h._gm
	var current_season: int = gm.season if gm else 0
	var selected_crop: String = fm.farms[_farm_idx].selected_crop
	
	for crop_type in CropDatabase.CROPS:
		var crop: Dictionary = CropDatabase.CROPS[crop_type]
		var valid: bool = CropDatabase.is_valid_season(crop_type, current_season)
		var seeds_count: int = fm.seeds.get(crop_type, 0)
		var is_selected: bool = selected_crop == crop_type
		
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 30)
		var icon: String = crop.get("icon", "🌱")
		var cname: String = crop.get("name", crop_type)
		var season_mark: String = "✅" if valid else "❌"
		btn.text = "%s %s %s — 🌰×%d" % [icon, cname, season_mark, seeds_count]
		btn.add_theme_font_size_override("font_size", 11)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		
		var btn_style := StyleBoxFlat.new()
		btn_style.set_corner_radius_all(6)
		btn_style.set_border_width_all(1)
		btn_style.content_margin_left = 8
		btn_style.content_margin_right = 8
		btn_style.content_margin_top = 3
		btn_style.content_margin_bottom = 3
		
		if is_selected:
			btn_style.bg_color = Color(0.12, 0.28, 0.08, 0.95)
			btn_style.border_color = Color(0.5, 0.9, 0.3, 0.9)
			btn.add_theme_color_override("font_color", Color(0.7, 1.0, 0.5))
		elif valid and seeds_count > 0:
			btn_style.bg_color = Color(0.10, 0.12, 0.06, 0.85)
			btn_style.border_color = Color(0.4, 0.5, 0.2, 0.6)
			btn.add_theme_color_override("font_color", Color(0.85, 0.85, 0.7))
		else:
			btn_style.bg_color = Color(0.08, 0.06, 0.04, 0.7)
			btn_style.border_color = Color(0.3, 0.25, 0.15, 0.4)
			btn.add_theme_color_override("font_color", Color(0.5, 0.45, 0.35))
		
		btn.add_theme_stylebox_override("normal", btn_style)
		var hover := btn_style.duplicate()
		hover.bg_color = btn_style.bg_color.lightened(0.12)
		hover.border_color = btn_style.border_color.lightened(0.2)
		btn.add_theme_stylebox_override("hover", hover)
		
		btn.disabled = not valid or seeds_count <= 0
		btn.pressed.connect(_on_crop_selected.bind(crop_type))
		_crop_buttons_container.add_child(btn)
	
	# Botón "Sin cultivo"
	var btn_none := Button.new()
	btn_none.text = "🚫 Barbecho (sin cultivo)"
	btn_none.custom_minimum_size = Vector2(0, 26)
	btn_none.add_theme_font_size_override("font_size", 10)
	btn_none.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var none_style := StyleBoxFlat.new()
	none_style.bg_color = Color(0.12, 0.08, 0.06, 0.7)
	none_style.set_corner_radius_all(6)
	none_style.set_border_width_all(1)
	none_style.border_color = Color(0.4, 0.3, 0.2, 0.5)
	none_style.content_margin_left = 8
	none_style.content_margin_right = 8
	btn_none.add_theme_stylebox_override("normal", none_style)
	btn_none.add_theme_color_override("font_color", Color(0.7, 0.5, 0.4))
	btn_none.pressed.connect(_on_crop_selected.bind(""))
	_crop_buttons_container.add_child(btn_none)


func _on_crop_selected(crop_type: String) -> void:
	var fm = get_farm_manager()
	if not fm: return
	fm.set_farm_crop(_farm_idx, crop_type)
	
	var gm = h._gm
	if gm:
		if crop_type == "":
			gm.game_notification.emit("🌾 Granja en barbecho (sin cultivo)", "info")
		else:
			var crop: Dictionary = CropDatabase.get_crop(crop_type)
			gm.game_notification.emit(
				"%s Cultivo seleccionado: %s" % [crop.get("icon", "🌱"), crop.get("name", "")], "success")
	
	# Forzar recreación de botones al cambiar crop
	_last_selected_crop = ""
	_last_seeds_hash = 0
	# Diferir refresh para evitar add_child durante señal
	(func(): _refresh_content()).call_deferred()


func _on_worker_change(delta: int) -> void:
	if not _building: return
	var bm_node = h._panel_helper._bm if h._panel_helper else null
	if not bm_node or not bm_node.has_method("set_max_workers"): return
	
	var current: int = bm_node.get_max_workers(_building)
	bm_node.set_max_workers(_building, current + delta)
	_refresh_content()


func _get_day() -> int:
	var gm = h._gm
	if gm: return gm.day
	return 0
