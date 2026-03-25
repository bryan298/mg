@warning_ignore_start("int_as_enum_without_cast")
class_name WorkerState
extends VillagerState

enum Phase {SEARCH, WALK, ACTION, CARRY_TO_HUT, CARRY_TO_STORAGE, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false

func _get_resource_key() -> String: return ""

func _get_emoji() -> String: return "🔧"

func _get_skill_id() -> String: return ""

func _get_default_max() -> int: return 20

func _get_walk_timeout() -> float: return 30.0
func _get_work_radius() -> float: return 25.0
func _get_transport_threshold() -> int: return 10

func _get_search_enum() -> int: return 0
func _get_walk_enum() -> int: return 0
func _get_action_enum() -> int: return 0
func _get_return_enum() -> int: return 0

func _get_search_name() -> String: return "WORKER_SEARCH"
func _get_walk_name() -> String: return "WORKER_WALK"
func _get_action_name() -> String: return "WORKER_ACTION"
func _get_return_name() -> String: return "WORKER_RETURN"

func _search_resource() -> bool: return false

func _do_work_action(_delta: float) -> Dictionary: return {}

func _worker_exit_cleanup() -> void: pass

func _handle_overflow(leftover: int) -> void:
	var gm = villager._gm
	if gm: gm.add_resource(_get_resource_key(), leftover)

func _find_storage(_hut_pos: Vector3):
	return {}

func _deposit_to_storage(_storage, _amount: int) -> int:
	return 0

func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó ×%d en almacenamiento" % [villager.villager_name, deposited]

func _get_no_resource_alert() -> String:
	return "Sin recursos en la zona"

func _get_hut_full_alert() -> String:
	return "⚠️ Choza llena — construye almacenamiento"

func _get_no_storage_alert() -> String:
	return "⚠️ Construye almacenamiento"

func _validate_walk_target() -> bool: return true

func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return phase in [Phase.WALK, Phase.CARRY_TO_HUT, Phase.CARRY_TO_STORAGE]

func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return _get_search_name()
		Phase.WALK: return _get_walk_name()
		Phase.ACTION: return _get_action_name()
		Phase.CARRY_TO_HUT: return _get_return_name()
		Phase.CARRY_TO_STORAGE: return _get_return_name()
		Phase.IDLE_AT_HUT: return _get_search_name()
	return "WORKER"

func get_state_enum() -> int:
	match phase:
		Phase.SEARCH: return _get_search_enum()
		Phase.WALK: return _get_walk_enum()
		Phase.ACTION: return _get_action_enum()
		Phase.CARRY_TO_HUT: return _get_return_enum()
		Phase.CARRY_TO_STORAGE: return _get_return_enum()
		Phase.IDLE_AT_HUT: return _get_search_enum()
	return _get_search_enum()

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

func _get_hut_stored() -> int:
	if villager.workplace_ref == null: return 0
	return villager.workplace_ref.stored.get(_get_resource_key(), 0)

func _get_hut_max() -> int:
	if villager.workplace_ref == null: return _get_default_max()
	return villager.workplace_ref.data.get("storage", {}).get(_get_resource_key(), _get_default_max())

func _deposit_in_hut(amount: int) -> int:
	"""Depositar en la choza vía add_stored_resource (con cap). Retorna cuánto sobró."""
	if villager.workplace_ref == null: return amount
	var bm = get_bm()
	if bm:
		return bm.add_stored_resource(villager.workplace_ref, _get_resource_key(), amount)
	return amount

func _should_transport() -> bool:
	return _get_hut_stored() >= _get_transport_threshold()

func _send_alert(msg: String) -> void:
	notify(msg, "warning")

func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	
	var key: String = _get_resource_key()
	
	if villager.inventory.get(key, 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = _get_return_enum()
		if OS.is_debug_build():
			pass # print("[%s %s] Enter: tiene %s, llevando a choza" % [
				# _get_emoji(), villager.villager_name, key])
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			pass # print("[%s %s] Enter: buscando recurso (workplace=%s)" % [
				# _get_emoji(), villager.villager_name,
				# "Sí" if villager.workplace_ref != null else "NO"])

func exit() -> void:
	_worker_exit_cleanup()
	# El inventario se PRESERVA — el aldeano conserva los recursos

func physics_update(delta: float) -> VillagerState:
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if OS.is_debug_build():
			pass # print("[%s %s] Choza inválida! ref=%s → Idle" % [
				# _get_emoji(), villager.villager_name,
				# "null" if villager.workplace_ref == null else "inactive"])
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
		Phase.ACTION:
			result = _phase_action(delta)
		Phase.CARRY_TO_HUT:
			result = _phase_carry_to_hut(delta)
		Phase.CARRY_TO_STORAGE:
			result = _phase_carry_to_storage(delta)
		Phase.IDLE_AT_HUT:
			result = _phase_idle_at_hut(delta)
	
	if phase != prev_phase:
		villager._state_time = 0.0
	
	return result

func _phase_search() -> VillagerState:
	var _work_pos: Vector3 = _get_work_center()
	
	if villager.has_method("is_work_done_time") and villager.is_work_done_time():
		villager.state_timer = 5.0
		return IdleState.new(villager)
	
	if _should_transport():
		var storage = _find_storage(_get_hut_pos())
		var has_storage: bool = false
		if typeof(storage) == TYPE_DICTIONARY:
			has_storage = not storage.is_empty()
		else:
			has_storage = (storage != null)
			
		if has_storage:
			var has_space: bool = true
			if "stored" in storage:
				var key: String = _get_resource_key()
				var s_data: Dictionary = storage.data if "data" in storage else {}
				var cap: int = s_data.get("storage", {}).get(key, 999)
				if storage.stored.get(key, 0) >= cap:
					has_space = false
			if has_space:
				return _start_storage_transport(storage)
			elif not _alert_sent:
				_send_alert("⚠️ Almacenamiento lleno — construye más")
				_alert_sent = true
		else:
			if not _alert_sent:
				_send_alert(_get_no_storage_alert())
				_alert_sent = true
				if OS.is_debug_build():
					pass # print("[%s %s] Choza tiene %d/%d, sin almacén" % [
						# _get_emoji(), villager.villager_name, _get_hut_stored(), _get_hut_max()])
	
	if _get_hut_stored() >= _get_hut_max():
		if not _alert_sent:
			_send_alert(_get_hut_full_alert())
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE
		return null
	
	if _search_resource():
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = _get_walk_enum()
		return null
	
	if not _alert_sent:
		_send_alert(_get_no_resource_alert())
		_alert_sent = true
	if OS.is_debug_build():
		pass # print("[%s %s] ⏳ Sin recursos — cooldown 30s" % [_get_emoji(), villager.villager_name])
	villager.state_timer = 30.0
	return IdleState.new(villager)

func _phase_walk(delta: float) -> VillagerState:
	_walk_timer = walk_toward(delta, _walk_timer, _get_walk_timeout(),
		func():
			phase = Phase.ACTION
			villager.state = _get_action_enum(),
		func():
			villager.state_timer = 1.0
			# timeout — el state actual retorna null; WorkerState volverá a SEARCH en la siguiente actualización
			phase = Phase.SEARCH)

	if not _validate_walk_target():
		phase = Phase.SEARCH
	return null

func _phase_action(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	var result: Dictionary = _do_work_action(delta)
	if result.is_empty():
		return null
	
	var amount: int = result.get("amount", 0)
	if amount <= 0:
		phase = Phase.SEARCH
		return null
	
	var key: String = _get_resource_key()
	var current_total: int = villager.inventory.get(key, 0)
	var can_take: int = maxi(villager.max_carry - current_total, 0)
	var actual_amount: int = mini(amount, can_take)
	if actual_amount > 0:
		villager.inventory[key] = current_total + actual_amount
	
	var extras: Dictionary = result.get("extras", {})
	for e_key in extras:
		var e_current: int = villager.inventory.get(e_key, 0)
		var e_can: int = maxi(villager.max_carry - e_current, 0)
		var e_actual: int = mini(extras[e_key], e_can)
		if e_actual > 0:
			villager.inventory[e_key] = e_current + e_actual
	
	var skill: String = _get_skill_id()
	if skill != "":
		villager.gain_skill_xp(skill, float(amount))
	
	if OS.is_debug_build():
		var _extras_str: String = ""
		for ek in extras:
			_extras_str += " y +%d %s" % [extras[ek], ek]
		pass # print("[%s %s] Obtuvo +%d %s%s → llevando a base" % [
			# _get_emoji(), villager.villager_name, amount, key, extras_str])
	
	villager._target_pos = _get_hut_pos()
	phase = Phase.CARRY_TO_HUT
	villager.state = _get_return_enum()
	return null

func _phase_carry_to_hut(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var bm = get_bm()
		for inv_key in villager.inventory.keys():
			var carried: int = villager.inventory.get(inv_key, 0)
			if carried > 0:
				var leftover: int = carried
				if villager.workplace_ref != null and bm:
					leftover = bm.add_stored_resource(villager.workplace_ref, inv_key, carried)
				
				var deposited: int = carried - leftover
				if deposited > 0 and OS.is_debug_build():
					pass # print("[%s %s] Depositó %d %s" % [
						# _get_emoji(), villager.villager_name, deposited, inv_key])
				
		villager.inventory.clear()
		
		if OS.is_debug_build() and villager.workplace_ref != null:
			var stored_dict: Dictionary = villager.workplace_ref.stored
			var content_str: String = ""
			for r_key in stored_dict:
				if stored_dict[r_key] > 0:
					content_str += "%s:%d " % [r_key, stored_dict[r_key]]
			if content_str != "":
				pass # print("[%s %s] 🛖 Choza ahora almacena: %s" % [_get_emoji(), villager.villager_name, content_str.strip_edges()])
		
		var gm_ref = villager._gm
		if gm_ref:
			gm_ref.recalc_resources()
		
		if _should_transport():
			var storage = _find_storage(_get_hut_pos())
			var has_storage: bool = false
			if typeof(storage) == TYPE_DICTIONARY:
				has_storage = not storage.is_empty()
			else:
				has_storage = (storage != null)
				
			if has_storage:
				return _start_storage_transport(storage)
			else:
				if not _alert_sent:
					_send_alert(_get_no_storage_alert())
					_alert_sent = true
				if OS.is_debug_build():
					pass # print("[%s %s] Choza tiene %d/%d, sin almacén" % [
						# _get_emoji(), villager.villager_name,
						# _get_hut_stored(), _get_hut_max()])
		
		phase = Phase.SEARCH
		villager.state = _get_search_enum()
	return null

func _phase_carry_to_storage(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var key: String = _get_resource_key()
		var carried: int = villager.inventory.get(key, 0)
		var deposited: int = 0
		if carried > 0:
			var storage = _find_storage(villager.global_position)
			var has_storage: bool = false
			if typeof(storage) == TYPE_DICTIONARY:
				has_storage = not storage.is_empty()
			else:
				has_storage = (storage != null)
				
			if has_storage:
				deposited = _deposit_to_storage(storage, carried)
			
			var gm = villager._gm
			if gm and deposited > 0:
				gm.recalc_resources()
				gm.game_notification.emit(_get_storage_deposit_msg(deposited), "success")
			
			var leftover: int = carried - deposited
			if leftover > 0:
				var hut_left: int = _deposit_in_hut(leftover)
				if hut_left > 0:
					pass
				_send_alert("⚠️ Almacenamiento lleno — construye más")
			
			if villager.AI_DEBUG:
				var _storage_total: int = 0
				if has_storage and "stored" in storage:
					_storage_total = storage.stored.get(key, 0)
				pass # print("[%s %s] 📦 Depositó %d×%s en almacén (total almacén:%d, sobrante:%d)" % [
					# _get_emoji(), villager.villager_name, deposited, key,
					# storage_total, carried - deposited])
		
		villager.inventory.clear()
		phase = Phase.SEARCH
		villager.state = _get_search_enum()
	return null

func _phase_idle_at_hut(delta: float) -> VillagerState:
	"""Esperar en la choza (sin recursos o choza llena)."""
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	villager.velocity = Vector3.ZERO if villager._arrived() else villager.velocity
	
	_idle_timer += delta
	if _idle_timer > 3.0:
		_idle_timer = 0.0
		var can_transport: bool = false
		if _should_transport():
			var storage = _find_storage(_get_hut_pos())
			can_transport = (typeof(storage) == TYPE_DICTIONARY and not storage.is_empty()) or (typeof(storage) == TYPE_OBJECT and storage != null)
			
		if _get_hut_stored() < _get_hut_max() or can_transport:
			_alert_sent = false
			villager._state_time = 0.0
			phase = Phase.SEARCH
			if villager.AI_DEBUG:
				pass # print("[%s %s] ♻️ Reanuda trabajo (hut:%d/%d, transport:%s)" % [
					# _get_emoji(), villager.villager_name,
					# _get_hut_stored(), _get_hut_max(),
					# "sí" if can_transport else "no"])
		else:
			if OS.is_debug_build() and Engine.get_frames_drawn() % 120 == 0:
				pass # print("[%s %s] 💤 Standby (Huelga Logística) — Esperando espacio" % [_get_emoji(), villager.villager_name])
	return null

func _start_storage_transport(storage) -> VillagerState:
	var hut_stored: int = _get_hut_stored()
	var take: int = mini(hut_stored, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	var stored: Dictionary = villager.workplace_ref.stored
	var key: String = _get_resource_key()
	stored[key] = stored.get(key, 0) - take
	villager.workplace_ref.stored = stored
	
	villager.inventory[key] = take
	if "position" in storage:
		villager._target_pos = storage.position
	elif storage is Dictionary and storage.has("position"):
		villager._target_pos = storage["position"]
	else:
		stored[key] = stored.get(key, 0) + take
		villager.workplace_ref.stored = stored
		villager.inventory.erase(key)
		phase = Phase.SEARCH
		return null
	phase = Phase.CARRY_TO_STORAGE
	villager.state = _get_return_enum()
	_alert_sent = false
	if villager.AI_DEBUG:
		pass # print("[%s %s] 🚚 TRANSPORTE hut→almacén: %d×%s (hut restante:%d)" % [
			# _get_emoji(), villager.villager_name, take, key,
			# stored.get(key, 0)])
	return null
