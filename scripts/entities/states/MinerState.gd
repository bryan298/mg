class_name MinerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  MinerState — Ciclo completo de minero vinculado a miner_hut
##  SEARCH → WALK → MINE → CARRY_TO_HUT → (CARRY_TO_STOREHOUSE)
## ═══════════════════════════════════════════════════════════

enum Phase {SEARCH, WALK, MINE, CARRY_TO_HUT, CARRY_TO_STOREHOUSE, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false
const WALK_TIMEOUT: float = 40.0
const WORK_RADIUS: float = 30.0
const MINE_DURATION: float = 5.0 # Segundos por ciclo de minería


func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "MINER_SEARCH"
		Phase.WALK: return "MINER_WALK"
		Phase.MINE: return "MINER_MINE"
		Phase.CARRY_TO_HUT: return "MINER_RETURN"
		Phase.CARRY_TO_STOREHOUSE: return "MINER_RETURN"
		Phase.IDLE_AT_HUT: return "MINER_SEARCH"
	return "MINER"

func get_state_enum() -> int:
	match phase:
		Phase.SEARCH: return villager.State.MINER_SEARCH
		Phase.WALK: return villager.State.MINER_WALK
		Phase.MINE: return villager.State.MINER_MINE
		Phase.CARRY_TO_HUT: return villager.State.MINER_RETURN
		Phase.CARRY_TO_STOREHOUSE: return villager.State.MINER_RETURN
		Phase.IDLE_AT_HUT: return villager.State.MINER_SEARCH
	return villager.State.MINER_SEARCH
func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return phase in [Phase.WALK, Phase.CARRY_TO_HUT, Phase.CARRY_TO_STOREHOUSE]


func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	
	# Si tiene piedra de un ciclo interrumpido, llevarla a la choza primero
	if villager.inventory.get("stone", 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = villager.State.MINER_RETURN
		if OS.is_debug_build():
			print("[⛏️ %s] Enter: tiene piedra, llevando a choza" % villager.villager_name)
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			print("[⛏️ %s] Enter: buscando depósito" % villager.villager_name)


func exit() -> void:
	villager._target_deposit_idx = -1


func _get_hut_pos() -> Vector3:
	if villager.workplace_ref != null:
		return villager.workplace_ref.position
	return villager._camp_pos


func _get_work_center() -> Vector3:
	"""Centro de trabajo (reubicable). Por defecto = posición de la choza."""
	if villager.workplace_ref != null:
		var wc: Vector3 = villager.workplace_ref.work_center
		if wc != Vector3.ZERO:
			return wc
		return villager.workplace_ref.position
	return _get_hut_pos()


func _get_hut_stored_stone() -> int:
	if (villager.workplace_ref == null): return 0
	return villager.workplace_ref.stored.get("stone", 0)


func _get_hut_max_stone() -> int:
	if (villager.workplace_ref == null): return 30
	return villager.workplace_ref.data.get("storage", {}).get("stone", 30)


func _deposit_stone_in_hut(amount: int) -> void:
	if (villager.workplace_ref == null): return
	var stored: Dictionary = villager.workplace_ref.stored
	stored["stone"] = stored.get("stone", 0) + amount
	villager.workplace_ref.stored = stored


func _should_transport_to_storehouse() -> bool:
	return _get_hut_stored_stone() >= 15


func physics_update(delta: float) -> VillagerState:
	# Validar que la choza sigue existiendo
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if OS.is_debug_build():
			print("[⛏️ %s] Choza minero inválida → Idle" % villager.villager_name)
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)
	
	var prev_phase: Phase = phase
	var result: VillagerState = null
	match phase:
		Phase.SEARCH:
			result = _phase_search()
		Phase.WALK:
			result = _phase_walk(delta)
		Phase.MINE:
			result = _phase_mine(delta)
		Phase.CARRY_TO_HUT:
			result = _phase_carry_to_hut(delta)
		Phase.CARRY_TO_STOREHOUSE:
			result = _phase_carry_to_storehouse(delta)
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
	"""Buscar depósito mineral dentro del radio de trabajo."""
	var work_pos: Vector3 = _get_work_center()
	
	# ¿La choza necesita transporte al almacén?
	if _should_transport_to_storehouse():
		var bm_check = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
		if bm_check and bm_check._construction:
			var storehouse = bm_check._construction.find_nearest_storehouse(_get_hut_pos(), "stone")
			if not storehouse.is_empty():
				return _start_storehouse_transport()
			else:
				if not _alert_sent:
					_send_alert("⚠️ Construye un Almacén para guardar la piedra")
					_alert_sent = true
	
	# ¿La choza está llena?
	if _get_hut_stored_stone() >= _get_hut_max_stone():
		if not _alert_sent:
			_send_alert("⚠️ Choza de minero llena — construye un Almacén")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE
		return null
	
	# Buscar depósito cercano
	var rm = villager._rm
	if not rm:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var deposit_idx: int = rm.get_nearest_deposit(work_pos, -1, WORK_RADIUS)
	if deposit_idx < 0:
		if OS.is_debug_build():
			print("[⛏️ %s] Sin depósitos en radio %.0f" % [villager.villager_name, WORK_RADIUS])
		if not _alert_sent:
			_send_alert("🪨 Sin depósitos minerales en la zona")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE
		return null
	
	# ¡Depósito encontrado!
	villager._target_deposit_idx = deposit_idx
	villager._target_pos = rm.deposits[deposit_idx].position
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	if OS.is_debug_build():
		print("[⛏️ %s] Depósito #%d encontrado en %s" % [
			villager.villager_name, deposit_idx, villager._target_pos])
	phase = Phase.WALK
	_walk_timer = 0.0
	villager.state = villager.State.MINER_WALK
	return null


func _phase_walk(delta: float) -> VillagerState:
	"""Caminar hacia el depósito."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_walk_timer += delta
	
	if _walk_timer > WALK_TIMEOUT:
		villager._target_deposit_idx = -1
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	# Validar que el depósito sigue activo
	var rm = villager._rm
	if rm and villager._target_deposit_idx >= 0:
		# BUG-B2 fix: separar bounds check del depleted check
		if villager._target_deposit_idx >= rm.deposits.size():
			villager._target_deposit_idx = -1
			phase = Phase.SEARCH
			return null
		elif rm.deposits[villager._target_deposit_idx].depleted:
			villager._target_deposit_idx = -1
			phase = Phase.SEARCH
			return null
	
	if villager._arrived():
		villager._mine_timer = 0.0
		phase = Phase.MINE
		villager.state = villager.State.MINER_MINE
	return null


func _phase_mine(delta: float) -> VillagerState:
	"""Minar el depósito."""
	villager.velocity = Vector3.ZERO
	villager._mine_timer += delta
	
	if villager._mine_timer >= MINE_DURATION:
		var rm = villager._rm
		var amount: int = 0
		var res_type: String = "stone"
		if rm and villager._target_deposit_idx >= 0:
			var result: Dictionary = rm.mine_deposit(villager._target_deposit_idx, 1)
			amount = result.get("amount", 0)
			res_type = result.get("type", "stone")
		villager._target_deposit_idx = -1
		
		if amount <= 0:
			# Depósito agotado durante minado
			phase = Phase.SEARCH
			return null
		
		# Guardar en inventario
		villager.inventory["stone"] = villager.inventory.get("stone", 0) + amount
		
		if OS.is_debug_build():
			print("[⛏️ %s] Minó +%d %s → llevando a choza" % [
				villager.villager_name, amount, res_type])
		
		var gm = villager._gm
		if gm: gm.game_notification.emit(
			"⛏️ %s minó +%d 🪨" % [villager.villager_name, amount], "info")
		
		# Llevar a la choza
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = villager.State.MINER_RETURN
	return null


func _phase_carry_to_hut(delta: float) -> VillagerState:
	"""Llevar piedra a la choza de minero."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var stone: int = villager.inventory.get("stone", 0)
		if stone > 0:
			var space: int = _get_hut_max_stone() - _get_hut_stored_stone()
			var deposit: int = mini(stone, space)
			if deposit > 0:
				_deposit_stone_in_hut(deposit)
				villager.inventory["stone"] = stone - deposit
				if OS.is_debug_build():
					print("[⛏️ %s] Depositó %d piedra en choza (total:%d/%d)" % [
						villager.villager_name, deposit, _get_hut_stored_stone(), _get_hut_max_stone()])
			
			# Si sobró piedra (choza llena), depositar directo al recurso global
			var leftover: int = villager.inventory.get("stone", 0)
			if leftover > 0:
				var gm_ovf = villager._gm
				if gm_ovf: gm_ovf.add_resource("stone", leftover)
				villager.inventory.erase("stone")
		
		villager.inventory.clear()
		
		# ¿Transportar al almacén?
		if _should_transport_to_storehouse():
			return _start_storehouse_transport()
		
		# Siguiente ciclo
		phase = Phase.SEARCH
		villager.state = villager.State.MINER_SEARCH
	return null


func _phase_carry_to_storehouse(delta: float) -> VillagerState:
	"""Llevar piedra de la choza al almacén."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var stone: int = villager.inventory.get("stone", 0)
		var deposited: int = 0
		if stone > 0:
			var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
			if bm and bm._construction:
				var storehouse = bm._construction.find_nearest_storehouse(villager.global_position, "stone")
				if not storehouse.is_empty():
					var s_stored: Dictionary = storehouse.stored
					var s_max: int = storehouse.data.get("storage", {}).get("stone", 50)
					var can_fit: int = s_max - s_stored.get("stone", 0)
					var deposit: int = mini(stone, can_fit)
					if deposit > 0:
						s_stored["stone"] = s_stored.get("stone", 0) + deposit
						storehouse.stored = s_stored
						deposited = deposit
			
			var gm = villager._gm
			# BUG-15 fix: NO llamar gm.add_resource() aquí — la piedra ya se depositó
			# en storehouse.stored. Antes se duplicaba: almacén + pool global.
			if gm and deposited > 0:
				gm.recalc_resources()
				gm.game_notification.emit(
					"📦 %s depositó 🪨×%d en el almacén" % [villager.villager_name, deposited], "success")
			
			var leftover: int = stone - deposited
			if leftover > 0:
				_deposit_stone_in_hut(leftover)
				_send_alert("⚠️ Almacén lleno — construye otro Almacén")
		
		villager.inventory.clear()
		phase = Phase.SEARCH
		villager.state = villager.State.MINER_SEARCH
	return null


func _phase_idle_at_hut(delta: float) -> VillagerState:
	"""Esperar en la choza (sin depósitos o choza llena)."""
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	villager.velocity = Vector3.ZERO if villager._arrived() else villager.velocity
	
	_idle_timer += delta
	if _idle_timer > 15.0:
		_idle_timer = 0.0
		_alert_sent = false
		villager._state_time = 0.0
		phase = Phase.SEARCH
	return null


# ═══════════════════════════════════════════════════════════
#  HELPERS
# ═══════════════════════════════════════════════════════════

func _start_storehouse_transport() -> VillagerState:
	var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
	if not bm or not bm._construction:
		phase = Phase.IDLE_AT_HUT
		return null
	
	var storehouse = bm._construction.find_nearest_storehouse(_get_hut_pos(), "stone")
	if storehouse.is_empty():
		if not _alert_sent:
			_send_alert("⚠️ Construye un Almacén para guardar la piedra")
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		_idle_timer = 0.0
		return null
	
	# Sacar piedra de la choza
	var hut_stone: int = _get_hut_stored_stone()
	var take: int = mini(hut_stone, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	var stored: Dictionary = villager.workplace_ref.stored
	stored["stone"] = stored.get("stone", 0) - take
	villager.workplace_ref.stored = stored
	
	villager.inventory["stone"] = take
	villager._target_pos = storehouse.position
	phase = Phase.CARRY_TO_STOREHOUSE
	villager.state = villager.State.MINER_RETURN
	_alert_sent = false
	return null


func _send_alert(msg: String) -> void:
	var gm = villager._gm
	if gm:
		gm.game_notification.emit( msg, "warning")
