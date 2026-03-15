class_name ForagerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  ForagerState — Ciclo completo de recolector vinculado a choza
##  SEARCH → WALK → GATHER → CARRY_TO_HUT → (CARRY_TO_GRANARY)
##  Recolecta bayas, hongos y recursos del suelo
##  Mismo patrón que LumberjackState pero para comida
## ═══════════════════════════════════════════════════════════

enum Phase {SEARCH, WALK, GATHER, CARRY_TO_HUT, CARRY_TO_GRANARY, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _gather_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false
const WALK_TIMEOUT: float = 35.0
const WORK_RADIUS: float = 20.0 # Radio de búsqueda alrededor de la choza
const GATHER_DURATION: float = 4.0 # Segundos para recolectar
const TRANSPORT_THRESHOLD: int = 10 # Cuándo transportar al granero


func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "FORAGER_SEARCH"
		Phase.WALK: return "FORAGER_WALK"
		Phase.GATHER: return "FORAGER_GATHER"
		Phase.CARRY_TO_HUT: return "FORAGER_RETURN"
		Phase.CARRY_TO_GRANARY: return "FORAGER_RETURN"
		Phase.IDLE_AT_HUT: return "FORAGER_SEARCH"
	return "FORAGER"

func get_state_enum() -> int:
	match phase:
		Phase.SEARCH: return villager.State.FORAGER_SEARCH
		Phase.WALK: return villager.State.FORAGER_WALK
		Phase.GATHER: return villager.State.FORAGER_GATHER
		Phase.CARRY_TO_HUT: return villager.State.FORAGER_RETURN
		Phase.CARRY_TO_GRANARY: return villager.State.FORAGER_RETURN
		Phase.IDLE_AT_HUT: return villager.State.FORAGER_SEARCH
	return villager.State.FORAGER_SEARCH
func is_schedule_protected() -> bool: return false
func needs_road_routing() -> bool: return phase in [Phase.WALK, Phase.CARRY_TO_HUT, Phase.CARRY_TO_GRANARY]


func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	
	# Si tiene comida de un ciclo interrumpido, llevarla a la choza primero
	if villager.inventory.get("food", 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = villager.State.FORAGER_RETURN
		if OS.is_debug_build():
			print("[🫐 %s] Enter: tiene comida, llevando a choza" % villager.villager_name)
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			print("[🫐 %s] Enter: buscando bayas (workplace=%s active=%s)" % [
				villager.villager_name,
				"Sí" if not villager.workplace_ref.is_empty() else "NO",
				str(villager.workplace_ref.get("active", "?"))])


func exit() -> void:
	# Si fue interrumpido con comida (lobo, hambre, etc.)
	# la comida se queda en el inventario y se depositará al retomar
	pass


func _get_hut_pos() -> Vector3:
	"""Posición de la choza de recolección asignada."""
	if not villager.workplace_ref.is_empty():
		return villager.workplace_ref.get("position", villager._camp_pos)
	return villager._camp_pos


func _get_work_center() -> Vector3:
	"""Centro de trabajo (reubicable). Por defecto = posición de la choza."""
	if not villager.workplace_ref.is_empty():
		return villager.workplace_ref.get("work_center", _get_hut_pos())
	return _get_hut_pos()


func _get_hut_stored_food() -> int:
	"""Comida almacenada en la choza."""
	if villager.workplace_ref.is_empty(): return 0
	return villager.workplace_ref.get("stored", {}).get("food", 0)


func _get_hut_max_food() -> int:
	"""Capacidad máxima de comida de la choza."""
	if villager.workplace_ref.is_empty(): return 30
	return villager.workplace_ref.get("data", {}).get("storage", {}).get("food", 30)


func _deposit_food_in_hut(amount: int) -> void:
	"""Depositar comida en la choza."""
	if villager.workplace_ref.is_empty(): return
	var stored: Dictionary = villager.workplace_ref.get("stored", {})
	stored["food"] = stored.get("food", 0) + amount
	villager.workplace_ref["stored"] = stored


func _should_transport_to_granary() -> bool:
	"""¿La choza tiene suficiente comida para transportar al granero?"""
	return _get_hut_stored_food() >= TRANSPORT_THRESHOLD


func physics_update(delta: float) -> VillagerState:
	# Validar que la choza sigue existiendo
	if villager.workplace_ref.is_empty() or not villager.workplace_ref.get("active", false):
		if OS.is_debug_build():
			print("[🪶 %s] Choza inválida → Idle" % villager.villager_name)
		villager.job = "idle"
		villager.workplace_ref = {}
		return IdleState.new(villager)
	
	var prev_phase: Phase = phase
	var result: VillagerState = null
	match phase:
		Phase.SEARCH:
			result = _phase_search()
		Phase.WALK:
			result = _phase_walk(delta)
		Phase.GATHER:
			result = _phase_gather(delta)
		Phase.CARRY_TO_HUT:
			result = _phase_carry_to_hut(delta)
		Phase.CARRY_TO_GRANARY:
			result = _phase_carry_to_granary(delta)
		Phase.IDLE_AT_HUT:
			result = _phase_idle_at_hut(delta)
	
	# BUG-N6 fix: resetear anti-stuck timer cuando cambiamos de fase interna
	if phase != prev_phase:
		villager._state_time = 0.0
	
	return result


# ═══════════════════════════════════════════════════════════
#  FASES
# ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	"""Buscar bayas/hongos dentro del radio de trabajo."""
	var work_pos: Vector3 = _get_work_center()
	
	# Primero: ¿la choza necesita transporte al granero?
	if _should_transport_to_granary():
		var bm_check = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
		if bm_check and bm_check._construction:
			var granary: Dictionary = bm_check._construction.find_nearest_granary(_get_hut_pos())
			if not granary.is_empty():
				return _start_granary_transport()
			else:
				if not _alert_sent:
					_send_alert("⚠️ Construye un Granero para guardar la comida recolectada")
					_alert_sent = true
				if OS.is_debug_build():
					print("[🫐 %s] Choza tiene %d/%d comida, sin granero" % [
						villager.villager_name, _get_hut_stored_food(), _get_hut_max_food()])
	
	# ¿La choza está llena?
	if _get_hut_stored_food() >= _get_hut_max_food():
		if not _alert_sent:
			_send_alert("⚠️ Choza de recolector llena — construye un Granero")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE
		return null
	
	# Buscar parche de bayas cercano al work_center
	# PERF-3 fix: usar villager._bpm cacheado en vez de get_node_or_null
	var bpm = villager._bpm
	if bpm:
		var patch_pos: Vector3 = bpm.get_nearest_patch_pos(work_pos, WORK_RADIUS)
		if patch_pos != Vector3.ZERO:
			villager._target_pos = patch_pos
			if villager._world:
				villager._target_pos.y = villager._world.get_height(
					villager._target_pos.x, villager._target_pos.z)
			if OS.is_debug_build():
				print("[🫐 %s] Parche de bayas encontrado en %s (dist=%.1f)" % [
					villager.villager_name, patch_pos, work_pos.distance_to(patch_pos)])
			phase = Phase.WALK
			_walk_timer = 0.0
			villager.state = villager.State.FORAGER_WALK
			return null
	
	# Sin bayas — intentar buscar pilas de comida en el suelo
	var pile_pos: Vector3 = villager._find_nearest_ground_pile()
	if pile_pos != Vector3.ZERO and pile_pos.distance_to(work_pos) < WORK_RADIUS:
		villager._target_pos = pile_pos
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = villager.State.FORAGER_WALK
		return null
	
	# Sin bayas ni pilas → idle en choza
	if not _alert_sent:
		_send_alert("🫐 Sin bayas en la zona — reubica el área de trabajo (🎯)")
		_alert_sent = true
	phase = Phase.IDLE_AT_HUT
	_idle_timer = 0.0
	villager._target_pos = _get_hut_pos()
	villager.state = villager.State.IDLE
	return null


func _phase_walk(delta: float) -> VillagerState:
	"""Caminar hacia la fuente de comida."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta
	
	if _walk_timer > WALK_TIMEOUT:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	if villager._arrived():
		_gather_timer = 0.0
		phase = Phase.GATHER
		villager.state = villager.State.FORAGER_GATHER
	return null


func _phase_gather(delta: float) -> VillagerState:
	"""Recolectar bayas/hongos."""
	villager.velocity = Vector3.ZERO
	_gather_timer += delta
	
	if _gather_timer >= GATHER_DURATION:
		var harvested: int = 0
		
		# Intentar recolectar bayas del parche más cercano
		# PERF-3 fix: usar villager._bpm cacheado en vez de get_node_or_null
		var bpm = villager._bpm
		if bpm:
			harvested = bpm.harvest_nearest(villager.global_position, 6.0)
			if harvested > 0:
				# harvest_nearest NO toca el inventario, lo hacemos nosotros
				villager.inventory["food"] = villager.inventory.get("food", 0) + harvested
		
		# Si no consiguió bayas, intentar recoger pilas del suelo
		if harvested <= 0 and villager._has_ground_resources_nearby():
			villager._pickup_ground_resources()
			# _pickup ya pone en inventory, verificar cuánto recogió
			harvested = villager.inventory.get("food", 0)
		
		if harvested > 0:
			if OS.is_debug_build():
				print("[🫐 %s] Recolectó +%d comida → llevando a choza" % [
					villager.villager_name, harvested])
			
			var gm = villager._gm
			if gm: gm.game_notification.emit(
				"🫐 %s recolectó +%d 🍇" % [villager.villager_name, harvested], "info")
			
			# Llevar a la choza
			villager._target_pos = _get_hut_pos()
			phase = Phase.CARRY_TO_HUT
			villager.state = villager.State.FORAGER_RETURN
		else:
			# No hay nada que recolectar aquí → buscar otro lugar
			if OS.is_debug_build():
				print("[🫐 %s] No hay bayas aquí → buscando otro parche" % villager.villager_name)
			phase = Phase.SEARCH
			_gather_timer = 0.0
			villager.state = villager.State.FORAGER_SEARCH
	return null


func _phase_carry_to_hut(delta: float) -> VillagerState:
	"""Llevar comida a la choza de recolección."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var food: int = villager.inventory.get("food", 0)
		if food > 0:
			var space: int = _get_hut_max_food() - _get_hut_stored_food()
			var deposit: int = mini(food, space)
			if deposit > 0:
				_deposit_food_in_hut(deposit)
				villager.inventory["food"] = food - deposit
				if OS.is_debug_build():
					print("[🫐 %s] Depositó %d comida en choza (total:%d/%d)" % [
						villager.villager_name, deposit, _get_hut_stored_food(), _get_hut_max_food()])
			
			# Si sobró comida (choza llena), agregarla a recursos globales
			var leftover: int = villager.inventory.get("food", 0)
			if leftover > 0:
				# Bug #89 fix: usar FoodManager, no gm.add_resource
				# Bug #110 fix: verificar retorno y spawnear sobrante en el suelo
				var fm = villager._fm
				if fm and fm.has_method("add_food_to_village"):
					var added: int = fm.add_food_to_village("berries", leftover)
					var overflow: int = leftover - added
					if overflow > 0 and villager._work:
						villager._work.spawn_food_pile(villager.global_position, "berries", overflow)
				else:
					var gm = villager._gm
					if gm: gm.add_resource("food", leftover)
		
		villager.inventory.clear()
		
		# ¿Transportar al granero?
		if _should_transport_to_granary():
			return _start_granary_transport()
		
		# Siguiente ciclo: buscar más bayas
		phase = Phase.SEARCH
		villager.state = villager.State.FORAGER_SEARCH
	return null


func _phase_carry_to_granary(delta: float) -> VillagerState:
	"""Llevar comida de la choza al granero."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var food: int = villager.inventory.get("food", 0)
		if food > 0:
			# Bug #89 fix: usar FoodManager para crear items reales
			var fm = villager._fm
			if fm and fm.has_method("add_food_to_village"):
				fm.add_food_to_village("berries", food)
			else:
				var gm = villager._gm
				if gm: gm.add_resource("food", food)
			var gm_n = villager._gm
			if gm_n:
				gm_n.game_notification.emit(
					"📦 %s depositó 🍇×%d en el granero" % [villager.villager_name, food], "success")
		
		villager.inventory.clear()
		
		# Volver a buscar bayas
		phase = Phase.SEARCH
		villager.state = villager.State.FORAGER_SEARCH
	return null


func _phase_idle_at_hut(delta: float) -> VillagerState:
	"""Esperar en la choza (sin bayas o choza llena sin granero)."""
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	villager.velocity = Vector3.ZERO if villager._arrived() else villager.velocity
	
	_idle_timer += delta
	if _idle_timer > 15.0:
		_idle_timer = 0.0
		_alert_sent = false
		villager._state_time = 0.0 # Bug #90 fix: resetear anti-stuck timer
		phase = Phase.SEARCH
	return null


# ═══════════════════════════════════════════════════════════
#  HELPERS
# ═══════════════════════════════════════════════════════════

func _start_granary_transport() -> VillagerState:
	"""Iniciar transporte de comida al granero."""
	var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
	if not bm or not bm._construction:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var granary: Dictionary = bm._construction.find_nearest_granary(_get_hut_pos())
	
	if granary.is_empty():
		if not _alert_sent:
			_send_alert("⚠️ Construye un Granero para guardar la comida")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		return null
	
	# Sacar comida de la choza
	var hut_food: int = _get_hut_stored_food()
	var take: int = mini(hut_food, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	# Restar de la choza
	var stored: Dictionary = villager.workplace_ref.get("stored", {})
	stored["food"] = stored.get("food", 0) - take
	villager.workplace_ref["stored"] = stored
	
	# Dar al aldeano
	villager.inventory["food"] = take
	villager._target_pos = granary["position"]
	phase = Phase.CARRY_TO_GRANARY
	villager.state = villager.State.FORAGER_RETURN
	_alert_sent = false
	return null


func _send_alert(msg: String) -> void:
	var gm = villager._gm
	if gm:
		gm.game_notification.emit( msg, "warning")
