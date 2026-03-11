extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingProgressUI.gd — Barras de progreso 3D sobre sitios
##  de construcción. Muestra recursos y progreso de build.
## ═══════════════════════════════════════════════════════════

var bm: Node3D # BuildingManager


func _init(building_manager: Node3D) -> void:
	bm = building_manager


func update_all() -> void:
	"""Actualizar barras de progreso de todos los sitios activos."""
	var camera: Camera3D = bm.get_viewport().get_camera_3d() if bm.get_viewport() else null
	for site in bm.construction_sites:
		var state: String = site.get("construction_state", "")
		if state in ["delivering", "building"]:
			_update_site_ui(site, camera)


func _update_site_ui(site: Dictionary, camera: Camera3D) -> void:
	var node: Node3D = site.get("node")
	if not node or not is_instance_valid(node): return
	
	# Buscar o crear el UI container
	var ui: Node3D = node.get_node_or_null("ProgressUI")
	if not ui:
		ui = _create_progress_ui(node, site)
	
	# Orientar el contenedor hacia la cámara (billboard manual)
	if camera and is_instance_valid(camera):
		var cam_pos: Vector3 = camera.global_position
		var ui_pos: Vector3 = ui.global_position
		var dir: Vector3 = cam_pos - ui_pos
		dir.y = 0 # Solo rotar en Y para que no se incline
		if dir.length_squared() > 0.01:
			ui.look_at(ui_pos - dir, Vector3.UP)
	
	_refresh_progress_ui(ui, site)


func _create_progress_ui(parent: Node3D, site: Dictionary) -> Node3D:
	var ui := Node3D.new()
	ui.name = "ProgressUI"
	
	# Si es parcela, posicionar sobre la casa (no sobre el Plot_House root)
	var site_pos: Vector3 = site.get("position", Vector3.ZERO)
	if parent.position.length() < 0.1 and site_pos.length() > 0.1:
		# Parent está en origen (parcela) — usar posición del sitio
		ui.position = site_pos + Vector3(0, 3.2, 0) - parent.global_position
	else:
		ui.position.y = 3.2
	
	# Fondo de la barra
	var bg := MeshInstance3D.new()
	bg.name = "BarBG"
	var bg_mesh := BoxMesh.new()
	bg_mesh.size = Vector3(2.0, 0.18, 0.02)
	bg.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.1, 0.1, 0.1, 0.75)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.no_depth_test = true
	bg.material_override = bg_mat
	ui.add_child(bg)
	
	# Barra de relleno
	var fill := MeshInstance3D.new()
	fill.name = "BarFill"
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(0.001, 0.14, 0.025)
	fill.mesh = fill_mesh
	fill.position.x = -0.98
	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(0.9, 0.65, 0.15, 0.9)
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.no_depth_test = true
	fill.material_override = fill_mat
	ui.add_child(fill)
	
	# Label de texto
	var lbl := Label3D.new()
	lbl.name = "StatusLabel"
	lbl.position.y = 0.18
	lbl.font_size = 18
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.outline_size = 6
	lbl.modulate = Color(1, 1, 1, 0.9)
	ui.add_child(lbl)
	
	# Label de fase
	var phase_lbl := Label3D.new()
	phase_lbl.name = "PhaseLabel"
	phase_lbl.position.y = -0.2
	phase_lbl.font_size = 14
	phase_lbl.pixel_size = 0.004
	phase_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	phase_lbl.no_depth_test = true
	phase_lbl.outline_size = 4
	phase_lbl.modulate = Color(0.8, 0.8, 0.7, 0.8)
	ui.add_child(phase_lbl)
	
	parent.add_child(ui)
	return ui


func _refresh_progress_ui(ui: Node3D, site: Dictionary) -> void:
	var fill: MeshInstance3D = ui.get_node_or_null("BarFill")
	var status_lbl: Label3D = ui.get_node_or_null("StatusLabel")
	var phase_lbl: Label3D = ui.get_node_or_null("PhaseLabel")
	var state: String = site.get("construction_state", "")
	
	var progress: float = 0.0
	var status_text: String = ""
	var phase_text: String = ""
	var bar_color: Color = Color(0.9, 0.65, 0.15)
	
	if state == "delivering":
		# Calcular progreso de recursos
		var needed: Dictionary = site.get("resources_needed", {})
		var delivered: Dictionary = site.get("resources_delivered", {})
		var total_n: int = 0
		var total_d: int = 0
		var res_parts: Array = []
		var icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
		for res in needed:
			var n: int = needed[res]
			var d: int = mini(delivered.get(res, 0), n)
			total_n += n
			total_d += d
			res_parts.append("%s %d/%d" % [icons.get(res, res), d, n])
		
		progress = float(total_d) / float(maxi(total_n, 1))
		status_text = " ".join(res_parts)
		var max_b: int = site.get("max_builders", 3)
		if max_b == 0:
			phase_text = "⏸️ Pausado"
			bar_color = Color(0.6, 0.5, 0.2)
		else:
			phase_text = "📦 Entregando recursos"
			bar_color = Color(0.9, 0.65, 0.15)
	
	elif state == "building":
		progress = site.get("build_progress", 0.0)
		var builders: Array = site.get("builders", [])
		var valid_count: int = 0
		for b in builders:
			if is_instance_valid(b):
				valid_count += 1
		var max_b: int = site.get("max_builders", 3)
		status_text = "%d%%" % int(progress * 100)
		if max_b == 0:
			phase_text = "⏸️ Pausado"
			bar_color = Color(0.6, 0.5, 0.2)
		else:
			phase_text = "🔨 Construyendo (%d/%d obreros)" % [valid_count, max_b]
			bar_color = Color(0.3, 0.8, 0.3)
	
	# Actualizar barra
	if fill:
		var fill_mesh: BoxMesh = fill.mesh as BoxMesh
		if fill_mesh:
			var width: float = progress * 1.96
			fill_mesh.size.x = maxf(width, 0.001)
			fill.position.x = -0.98 + width / 2.0
		var mat: StandardMaterial3D = fill.material_override
		if mat:
			mat.albedo_color = Color(bar_color.r, bar_color.g, bar_color.b, 0.9)
	
	if status_lbl:
		status_lbl.text = status_text
	if phase_lbl:
		phase_lbl.text = phase_text


func remove_ui(site: Dictionary) -> void:
	"""Quitar barra de progreso cuando se completa."""
	var node: Node3D = site.get("node")
	if not node or not is_instance_valid(node): return
	var ui = node.get_node_or_null("ProgressUI")
	if ui:
		ui.queue_free()
