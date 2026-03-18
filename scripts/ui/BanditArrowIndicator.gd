extends Control
## ═══════════════════════════════════════════════════════════
##  BanditArrowIndicator.gd — Flechas en pantalla indicando
##  dirección de bandidos fuera de la vista de la cámara.
##  Se añade como hijo del HUD (CanvasLayer).
## ═══════════════════════════════════════════════════════════

var _bandit_manager: Node = null
var _bm: Node = null
var _arrow_pool: Array[Dictionary] = []  # [{label: Label, tween: Tween}]
const MAX_ARROWS: int = 8
const ARROW_SIZE: float = 28.0
const EDGE_MARGIN: float = 60.0  # Margen del borde de pantalla
const PULSE_SPEED: float = 4.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	_bandit_manager = get_node_or_null("/root/Main/BanditManager")
	_bm = get_node_or_null("/root/Main/BuildingManager")
	
	# Pre-crear pool de labels para flechas
	for i in MAX_ARROWS:
		var lbl := Label.new()
		lbl.text = "⚔️"
		lbl.add_theme_font_size_override("font_size", int(ARROW_SIZE))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = MOUSE_FILTER_IGNORE
		lbl.visible = false
		lbl.pivot_offset = Vector2(ARROW_SIZE * 0.5, ARROW_SIZE * 0.5)
		add_child(lbl)
		_arrow_pool.append({"label": lbl})


func _process(_delta: float) -> void:
	if not _bandit_manager: return
	
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera: return
	
	var viewport_size: Vector2 = get_viewport_rect().size
	var bandits: Array = _bandit_manager.active_bandits
	
	# Ocultar todas las flechas primero
	for entry in _arrow_pool:
		entry["label"].visible = false
	
	var arrow_idx: int = 0
	var pulse: float = sin(Time.get_ticks_msec() / 1000.0 * PULSE_SPEED) * 0.15 + 0.85
	
	for b in bandits:
		if arrow_idx >= MAX_ARROWS: break
		if not is_instance_valid(b) or not b.is_alive: continue
		
		var world_pos: Vector3 = b.global_position + Vector3(0, 0.5, 0)
		
		# ¿El bandido está visible en pantalla? Si sí, no mostrar flecha
		if camera.is_position_behind(world_pos):
			# Detrás de la cámara → mostrar flecha
			pass
		else:
			var screen_pos: Vector2 = camera.unproject_position(world_pos)
			if screen_pos.x >= 0 and screen_pos.x <= viewport_size.x \
				and screen_pos.y >= 0 and screen_pos.y <= viewport_size.y:
				continue  # Visible en pantalla, no necesita flecha
		
		# Calcular posición en borde de pantalla
		var screen_center: Vector2 = viewport_size * 0.5
		var projected: Vector2
		
		if camera.is_position_behind(world_pos):
			# Detrás: invertir dirección
			var front_pos: Vector2 = camera.unproject_position(world_pos)
			projected = screen_center + (screen_center - front_pos).normalized() * 1000.0
		else:
			projected = camera.unproject_position(world_pos)
		
		var dir: Vector2 = (projected - screen_center).normalized()
		
		# Calcular punto en el borde de la pantalla
		var edge_pos: Vector2 = _get_edge_pos(screen_center, dir, viewport_size)
		
		# Calcular ángulo para rotar el emoji
		var angle: float = dir.angle()
		
		# Determinar color y emoji según estado del bandido
		var lbl: Label = _arrow_pool[arrow_idx]["label"]
		var bandit_state: int = b.state
		
		# 0=APPROACHING, 1=RAIDING, 2=FIGHTING, 3=FLEEING
		match bandit_state:
			0:  # Approaching
				lbl.text = "🏴➤"
				lbl.modulate = Color(1.0, 0.4, 0.3, pulse)
			1:  # Raiding
				lbl.text = "⚔️"
				lbl.modulate = Color(1.0, 0.2, 0.1, pulse)
			2:  # Fighting
				lbl.text = "⚔️"
				lbl.modulate = Color(1.0, 0.1, 0.1, 1.0)
			3:  # Fleeing
				lbl.text = "🏴💨"
				lbl.modulate = Color(0.8, 0.6, 0.3, pulse * 0.7)
			_:
				continue
		
		lbl.position = edge_pos - Vector2(ARROW_SIZE * 0.5, ARROW_SIZE * 0.5)
		lbl.rotation = angle  # Rotar para apuntar en la dirección
		lbl.visible = true
		
		arrow_idx += 1


func _get_edge_pos(center: Vector2, dir: Vector2, viewport: Vector2) -> Vector2:
	"""Calcular dónde intersecta la línea desde el centro con el borde de la pantalla."""
	var half_w: float = viewport.x * 0.5 - EDGE_MARGIN
	var half_h: float = viewport.y * 0.5 - EDGE_MARGIN
	
	# Evitar división por cero
	if absf(dir.x) < 0.001 and absf(dir.y) < 0.001:
		return center
	
	# Calcular escala para llegar al borde
	var scale_x: float = INF
	var scale_y: float = INF
	
	if absf(dir.x) > 0.001:
		scale_x = half_w / absf(dir.x)
	if absf(dir.y) > 0.001:
		scale_y = half_h / absf(dir.y)
	
	var s: float = minf(scale_x, scale_y)
	return center + dir * s
