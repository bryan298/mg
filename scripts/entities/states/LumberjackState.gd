class_name LumberjackState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  LumberjackState — Ciclo completo de leñador vinculado a choza
##  SEARCH → WALK → CHOP → CARRY_TO_HUT → (CARRY_TO_STOREHOUSE)
## ═══════════════════════════════════════════════════════════

enum Phase {SEARCH, WALK, CHOP, CARRY_TO_HUT, CARRY_TO_STOREHOUSE, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false # Evitar spam de alertas
const WALK_TIMEOUT: float = 30.0
const WORK_RADIUS: float = 25.0 # Radio de búsqueda alrededor de la choza

func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "LUMBERJACK_SEARCH"
		Phase.WALK: return "LUMBERJACK_WALK"
		Phase.CHOP: return "LUMBERJACK_CHOP"
		Phase.CARRY_TO_HUT: return "LUMBERJACK_RETURN"
		Phase.CARRY_TO_STOREHOUSE: return "LUMBERJACK_RETURN"
		Phase.IDLE_AT_HUT: return "LUMBERJACK_SEARCH"
	return "LUMBERJACK"

func get_state_enum() -> int:
	match phase:
		Phase.SEARCH: return villager.State.LUMBERJACK_SEARCH
		Phase.WALK: return villager.State.LUMBERJACK_WALK
		Phase.CHOP: return villager.State.LUMBERJACK_CHOP
		Phase.CARRY_TO_HUT: return villager.State.LUMBERJACK_RETURN
		Phase.CARRY_TO_STOREHOUSE: return villager.State.LUMBERJACK_RETURN
		Phase.IDLE_AT_HUT: return villager.State.LUMBERJACK_SEARCH
	return villager.State.LUMBERJACK_SEARCH
func is_schedule_protected() -> bool: return false
func needs_road_routing() -> bool: return phase in [Phase.CARRY_TO_HUT, Phase.CARRY_TO_STOREHOUSE, Phase.WALK]


func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	
	# Si tiene madera de un ciclo interrumpido, llevarla a la choza primero
	if villager.inventory.get("wood", 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = villager.State.LUMBERJACK_RETURN
		if OS.is_debug_build():
			print("[🪵 %s] Enter: tiene madera, llevando a choza" % villager.villager_name)
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			print("[🪵 %s] Enter: buscando árbol (workplace=%s active=%s)" % [
				villager.villager_name,
				"Sí" if not villager.workplace_ref.is_empty() else "NO",
				str(villager.workplace_ref.get("active", "?"))])


func exit() -> void:
	# BUG-M5 fix: liberar árbol reservado con fallback de nombres de método
	if villager._target_tree_idx >= 0:
		var tm = villager._tm
		if tm:
			if tm.has_method("unreserve_tree"):
				tm.unreserve_tree(villager._target_tree_idx)
			elif tm.has_method("release_tree"):
				tm.release_tree(villager._target_tree_idx)
		# Siempre resetear el índice, incluso si tm falló
		villager._target_tree_idx = -1
	
	# Si fue interrumpido con madera (lobo, hambre, etc.)
	# la madera se queda en el inventario del aldeano y se depositará
	# cuando retome el trabajo (VillagerDecision lo re-iniciará)


func _get_hut_pos() -> Vector3:
	"""Posición de la choza de leñador asignada."""
	if not villager.workplace_ref.is_empty():
		return villager.workplace_ref.get("position", villager._camp_pos)
	return villager._camp_pos


func _get_work_center() -> Vector3:
	"""Centro de trabajo (reubicable). Por defecto = posición de la choza."""
	if not villager.workplace_ref.is_empty():
		return villager.workplace_ref.get("work_center", _get_hut_pos())
	return _get_hut_pos()


func _get_hut_stored_wood() -> int:
	"""Madera almacenada en la choza."""
	if villager.workplace_ref.is_empty(): return 0
	return villager.workplace_ref.get("stored", {}).get("wood", 0)


func _get_hut_max_wood() -> int:
	"""Capacidad máxima de madera de la choza."""
	if villager.workplace_ref.is_empty(): return 20
	return villager.workplace_ref.get("data", {}).get("storage", {}).get("wood", 20)


func _deposit_wood_in_hut(amount: int) -> void:
	"""Depositar madera en la choza."""
	if villager.workplace_ref.is_empty(): return
	var stored: Dictionary = villager.workplace_ref.get("stored", {})
	stored["wood"] = stored.get("wood", 0) + amount
	villager.workplace_ref["stored"] = stored


func _should_transport_to_storehouse() -> bool:
	"""¿La choza tiene suficiente madera para transportar al almacén?"""
	return _get_hut_stored_wood() >= 10


func physics_update(delta: float) -> VillagerState:
	# Validar que la choza sigue existiendo
	if villager.workplace_ref.is_empty() or not villager.workplace_ref.get("active", false):
		# Choza destruida o inválida → volver a idle
		if OS.is_debug_build():
			print("[🪵 %s] Choza inválida! empty=%s active=%s → Idle" % [
				villager.villager_name,
				str(villager.workplace_ref.is_empty()),
				str(villager.workplace_ref.get("active", "?"))])
		villager.job = "idle"
		villager.workplace_ref = {}
		if villager._visual:
			villager._visual.detach_axe()
		return IdleState.new(villager)
	
	match phase:
		# ── SEARCH: buscar árbol dentro del radio de la choza ──
		Phase.SEARCH:
			return _phase_search()
		
		# ── WALK: caminar al árbol ──
		Phase.WALK:
			return _phase_walk(delta)
		
		# ── CHOP: talar el árbol ──
		Phase.CHOP:
			return _phase_chop(delta)
		
		# ── CARRY_TO_HUT: llevar madera a la choza ──
		Phase.CARRY_TO_HUT:
			return _phase_carry_to_hut(delta)
		
		# ── CARRY_TO_STOREHOUSE: llevar madera al almacén ──
		Phase.CARRY_TO_STOREHOUSE:
			return _phase_carry_to_storehouse(delta)
		
		# ── IDLE_AT_HUT: esperar (sin árboles o choza llena) ──
		Phase.IDLE_AT_HUT:
			return _phase_idle_at_hut(delta)
	
	return null


# ═══════════════════════════════════════════════════════════
#  FASES
# ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	"""Buscar árbol dentro del radio de trabajo (reubicable)."""
	var work_pos: Vector3 = _get_work_center()
	
	# Primero: ¿la choza necesita transporte al almacén Y hay almacén?
	if _should_transport_to_storehouse():
		var bm_check = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
		if bm_check and bm_check._construction:
			var storehouse: Dictionary = bm_check._construction.find_nearest_storehouse(_get_hut_pos())
			if not storehouse.is_empty():
				return _start_storehouse_transport()
			else:
				# No hay almacén — seguir talando si hay espacio en la choza
				if not _alert_sent:
					_send_alert("⚠️ Construye un Almacén para guardar la madera")
					_alert_sent = true
				if OS.is_debug_build():
					print("[🪵 %s] Choza tiene %d/%d madera, sin almacén — seguirá talando" % [
						villager.villager_name, _get_hut_stored_wood(), _get_hut_max_wood()])
	
	# ¿La choza está llena? → idle
	if _get_hut_stored_wood() >= _get_hut_max_wood():
		if not _alert_sent:
			_send_alert("⚠️ Choza de leñador llena — construye un Almacén")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE # Mostrar "Inactivo" no "Buscando"
		return null
	
	# Buscar árbol cercano al work_center (no al aldeano ni a la choza)
	var tm = villager._tm
	if not tm:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var tree_idx: int = tm.get_nearest_tree(work_pos, WORK_RADIUS)
	if tree_idx < 0:
		# No hay árboles en el radio → idle con alerta
		if OS.is_debug_build():
			print("[🪵 %s] Sin árboles en radio %.0f alrededor de %s" % [
				villager.villager_name, WORK_RADIUS, work_pos])
		if not _alert_sent:
			_send_alert("🌲 Sin árboles en la zona — reubica el área de trabajo (🎯)")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE # Mostrar "Inactivo"
		return null
	
	# ¡Árbol encontrado!
	villager._target_tree_idx = tree_idx
	villager._target_pos = tm.get_tree_position(tree_idx)
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	if OS.is_debug_build():
		print("[🪵 %s] Árbol #%d encontrado en %s (dist=%.1f)" % [
			villager.villager_name, tree_idx, villager._target_pos,
			work_pos.distance_to(villager._target_pos)])
	phase = Phase.WALK
	_walk_timer = 0.0
	villager.state = villager.State.LUMBERJACK_WALK
	return null


func _phase_walk(delta: float) -> VillagerState:
	"""Caminar hacia el árbol."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta
	
	# Timeout
	if _walk_timer > WALK_TIMEOUT:
		villager._target_tree_idx = -1
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	# Validar que el árbol sigue vivo
	var tm = villager._tm
	if tm and villager._target_tree_idx >= 0:
		# BUG-B1 fix: is_harvestable() already includes bounds check internally
		if not tm.is_harvestable(villager._target_tree_idx):
			villager._target_tree_idx = -1
			phase = Phase.SEARCH
			return null
	
	# ¿Llegamos?
	if villager._arrived():
		villager._chop_timer = 0.0
		phase = Phase.CHOP
		villager.state = villager.State.LUMBERJACK_CHOP
	return null


func _phase_chop(delta: float) -> VillagerState:
	"""Talar el árbol."""
	villager.velocity = Vector3.ZERO
	villager._chop_timer += delta
	
	if villager._chop_timer >= villager.CHOP_DURATION:
		# Talar y obtener madera (yield según tipo y tamaño del árbol)
		var chopped_idx: int = villager._target_tree_idx
		var amount: int = 1 # fallback
		var tm = villager._tm
		if tm and villager._target_tree_idx >= 0:
			var yield_data: Dictionary = tm.harvest_tree(villager._target_tree_idx)
			amount = yield_data.get("logs", 1)
			amount = maxi(amount, 1) # Mínimo 1 tronco
		villager._target_tree_idx = -1
		
		# Guardar en inventario del aldeano
		villager.inventory["wood"] = villager.inventory.get("wood", 0) + amount
		
		if OS.is_debug_build():
			print("[🪵 %s] Taló árbol #%d (+%d madera) → llevando a choza" % [
				villager.villager_name, chopped_idx, amount])
		
		var gm = villager._gm
		if gm: gm.game_notification.emit(
			"🪓 %s taló un árbol (+%d 🪵)" % [villager.villager_name, amount], "info")
		
		# Llevar a la choza
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = villager.State.LUMBERJACK_RETURN
	return null


func _phase_carry_to_hut(delta: float) -> VillagerState:
	"""Llevar madera a la choza de leñador."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		# Depositar madera en la choza
		var wood: int = villager.inventory.get("wood", 0)
		if wood > 0:
			var space: int = _get_hut_max_wood() - _get_hut_stored_wood()
			var deposit: int = mini(wood, space)
			if deposit > 0:
				_deposit_wood_in_hut(deposit)
				villager.inventory["wood"] = wood - deposit
				if OS.is_debug_build():
					print("[🪵 %s] Depositó %d madera en choza (total:%d/%d)" % [
						villager.villager_name, deposit, _get_hut_stored_wood(), _get_hut_max_wood()])
			
			# Si sobró madera (choza llena), dejar en el suelo
			var leftover: int = villager.inventory.get("wood", 0)
			if leftover > 0:
				villager._spawn_wood_pile(villager.global_position, leftover)
				villager.inventory.erase("wood")
		
		# Limpiar inventario
		villager.inventory.clear()
		
		# ¿Transportar al almacén?
		if _should_transport_to_storehouse():
			return _start_storehouse_transport()
		
		# Siguiente ciclo: buscar otro árbol
		phase = Phase.SEARCH
		villager.state = villager.State.LUMBERJACK_SEARCH
	return null


func _phase_carry_to_storehouse(delta: float) -> VillagerState:
	"""Llevar madera de la choza al almacén."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var wood: int = villager.inventory.get("wood", 0)
		var deposited: int = 0
		if wood > 0:
			var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
			if bm and bm._construction:
				var storehouse: Dictionary = bm._construction.find_nearest_storehouse(villager.global_position)
				if not storehouse.is_empty():
					var s_stored: Dictionary = storehouse.get("stored", {})
					var s_max: int = storehouse.get("data", {}).get("storage", {}).get("wood", 50)
					var can_fit: int = s_max - s_stored.get("wood", 0)
					var deposit: int = mini(wood, can_fit)
					if deposit > 0:
						s_stored["wood"] = s_stored.get("wood", 0) + deposit
						storehouse["stored"] = s_stored
						deposited = deposit # Solo lo que cupo se contabiliza
					else:
						deposited = 0 # Almacén lleno
			
			var gm = villager._gm
			if gm and deposited > 0:
				# BUG-16 fix: NO llamar gm.add_resource() — la madera ya está en
				# storehouse["stored"]. Antes se duplicaba (mismo patrón que BUG-15).
				gm.recalc_resources()
				gm.game_notification.emit(
					"📦 %s depositó 🪵×%d en el almacén" % [villager.villager_name, deposited], "success")
			
			# Bug #109 fix: devolver solo lo que NO cupo en el almacén
			var leftover: int = wood - deposited
			if leftover > 0:
				_deposit_wood_in_hut(leftover)
				_send_alert("⚠️ Almacén lleno — construye otro Almacén")
		
		villager.inventory.clear()
		
		# Volver a buscar árboles
		phase = Phase.SEARCH
		villager.state = villager.State.LUMBERJACK_SEARCH
	return null


func _phase_idle_at_hut(delta: float) -> VillagerState:
	"""Esperar en la choza (sin árboles o choza llena sin almacén)."""
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	villager.velocity = Vector3.ZERO if villager._arrived() else villager.velocity
	
	_idle_timer += delta
	# Reintentar cada 15 segundos
	if _idle_timer > 15.0:
		_idle_timer = 0.0
		_alert_sent = false
		villager._state_time = 0.0 # Bug #90 fix: resetear anti-stuck timer
		phase = Phase.SEARCH
	return null


# ═══════════════════════════════════════════════════════════
#  HELPERS
# ═══════════════════════════════════════════════════════════

func _start_storehouse_transport() -> VillagerState:
	"""Iniciar transporte de madera al almacén."""
	var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
	if not bm or not bm._construction:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var storehouse: Dictionary = bm._construction.find_nearest_storehouse(_get_hut_pos())
	
	if storehouse.is_empty():
		# No hay almacén disponible
		if not _alert_sent:
			_send_alert("⚠️ Construye un Almacén para guardar la madera")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		return null
	
	# Sacar madera de la choza
	var hut_wood: int = _get_hut_stored_wood()
	var take: int = mini(hut_wood, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	# Restar de la choza
	var stored: Dictionary = villager.workplace_ref.get("stored", {})
	stored["wood"] = stored.get("wood", 0) - take
	villager.workplace_ref["stored"] = stored
	
	# Dar al aldeano
	villager.inventory["wood"] = take
	villager._target_pos = storehouse["position"]
	phase = Phase.CARRY_TO_STOREHOUSE
	villager.state = villager.State.LUMBERJACK_RETURN
	_alert_sent = false
	return null


func _send_alert(msg: String) -> void:
	var gm = villager._gm
	if gm:
		gm.game_notification.emit( msg, "warning")
