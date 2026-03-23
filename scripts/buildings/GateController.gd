extends Node
## ═══════════════════════════════════════════════════════════
##  GateController.gd — Control MANUAL de puertas de empalizada
##  
##  - Las puertas empiezan ABIERTAS
##  - El jugador clickea una puerta → botón Abrir/Cerrar
##  - Animación por Tween — rotar DoorLeaf_Left y DoorLeaf_Right
## ═══════════════════════════════════════════════════════════

var _bm: Node = null
var _gm: Node = null

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		_bm = svc.building_manager if "building_manager" in svc else null
		_gm = svc.game_manager if "game_manager" in svc else null
	
	if not _bm:
		_bm = get_node_or_null("/root/Main/BuildingManager")
	if not _gm:
		_gm = get_node_or_null("/root/GameManager3D")
	
	# Las puertas empiezan abiertas
	call_deferred("_open_all_gates")


## ═══════════════════════════════════════════════════════════
##  API PÚBLICA
## ═══════════════════════════════════════════════════════════

func toggle_gate(building) -> void:
	var is_open: bool = building.get_meta("gate_open", true)
	if is_open:
		close_gate(building)
	else:
		open_gate(building)


func open_gate(building) -> void:
	_set_gate_state(building, true)
	if _gm:
		_gm.game_notification.emit("🚪🔓 Puerta abierta", "info")


func close_gate(building) -> void:
	_set_gate_state(building, false)
	if _gm:
		_gm.game_notification.emit("🚪🔒 Puerta cerrada", "warning")


func open_all_gates() -> void:
	_open_all_gates()


func close_all_gates() -> void:
	if not _bm: return
	for b in _bm.placed_buildings:
		if b.type == "palisade_gate" and b.active:
			_set_gate_state(b, false)


func is_gate_open(building) -> bool:
	return building.get_meta("gate_open", true)


## ═══════════════════════════════════════════════════════════
##  INTERNOS
## ═══════════════════════════════════════════════════════════

func _open_all_gates() -> void:
	if not _bm: return
	for b in _bm.placed_buildings:
		if b.type == "palisade_gate" and b.active:
			_set_gate_state(b, true)


func _set_gate_state(building, is_open: bool) -> void:
	"""Cambiar estado visual de la puerta — rota las hojas con Tween."""
	if building == null: return
	
	var visual: Node3D = building.node
	if not is_instance_valid(visual): return
	
	# Buscar las hojas de la puerta
	var door_left: Node3D = _find_node(visual, "DoorLeaf_Left")
	var door_right: Node3D = _find_node(visual, "DoorLeaf_Right")
	
	if door_left or door_right:
		# Ángulo: 90° para abrir (en Z, que es el eje vertical en Blender → Godot)
		var target_angle: float = deg_to_rad(90.0) if is_open else 0.0
		
		# Matar tween anterior
		if visual.has_meta("gate_tween"):
			var old: Tween = visual.get_meta("gate_tween")
			if old and old.is_valid():
				old.kill()
		
		var tween: Tween = visual.create_tween()
		tween.set_parallel(true)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.set_trans(Tween.TRANS_QUAD)
		
		if door_left:
			# Hoja izquierda: rota +90° en Y (gira hacia adentro, como puerta real)
			tween.tween_property(door_left, "rotation:y", target_angle, 0.8)
		if door_right:
			# Hoja derecha: rota -90° en Y (espejo, gira hacia adentro)
			tween.tween_property(door_right, "rotation:y", -target_angle, 0.8)
		
		visual.set_meta("gate_tween", tween)
		
		if OS.is_debug_build():
			var state: String = "ABRIENDO" if is_open else "CERRANDO"
			print("[GateCtrl] 🚪 %s (%.0f°)" % [state, rad_to_deg(target_angle)])
	else:
		if OS.is_debug_build():
			print("[GateCtrl] ⚠️ No se encontraron DoorLeaf en '%s'" % visual.name)
			_print_tree(visual, 0)
	
	# Colisión
	BuildingVisuals.set_gate_collision_enabled(visual, not is_open)
	# Metadata
	building.set_meta("gate_open", is_open)


func _find_node(node: Node, target_name: String) -> Node:
	"""Buscar un nodo por nombre, recursivamente."""
	if node.name == target_name:
		return node
	for child in node.get_children():
		var found: Node = _find_node(child, target_name)
		if found:
			return found
	return null


func _print_tree(node: Node, depth: int) -> void:
	print("[GateCtrl] %s%s (%s)" % ["  ".repeat(depth), node.name, node.get_class()])
	for child in node.get_children():
		_print_tree(child, depth + 1)


## ═══════════════════════════════════════════════════════════
##  SERIALIZACIÓN
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	var gate_states: Array = []
	if _bm:
		for i in range(_bm.placed_buildings.size()):
			var b = _bm.placed_buildings[i]
			if b.type == "palisade_gate" and b.active:
				gate_states.append({
					"idx": i,
					"open": b.get_meta("gate_open", true)
				})
	return {"gate_states": gate_states}


func deserialize(data: Dictionary) -> void:
	var states: Array = data.get("gate_states", [])
	if states.is_empty():
		var all_closed: bool = data.get("gates_closed", false)
		if all_closed:
			call_deferred("close_all_gates")
		else:
			call_deferred("_open_all_gates")
		return
	call_deferred("_restore_gate_states", states)


func _restore_gate_states(states: Array) -> void:
	if not _bm: return
	for entry in states:
		var idx: int = entry.get("idx", -1)
		if idx >= 0 and idx < _bm.placed_buildings.size():
			var b = _bm.placed_buildings[idx]
			if b.type == "palisade_gate" and b.active:
				_set_gate_state(b, entry.get("open", true))
