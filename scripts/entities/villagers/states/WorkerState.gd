class_name WorkerState
extends VillagerState

enum Phase {SEARCH, WALK, ACTION, CARRY_TO_HUT, CARRY_TO_STORAGE, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false

func _wlog(msg: String) -> void:
	if not villager.AI_DEBUG: return
	var key: String = _get_resource_key()
	var phase_name: String = Phase.keys()[phase] if phase < Phase.size() else "?"
	var inv_str: String = "%s:%d" % [key, villager.inventory.get(key, 0)] if key != "" else "∅"
	var hut_str: String = "hut:%d/%d" % [_get_hut_stored(), _get_hut_max()]
	villager._vlog("%s [%s] %s | fase:%s | inv:[%s] | %s" % [
		_get_emoji(), _get_resource_key(), msg, phase_name, inv_str, hut_str])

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

func _is_food_resource() -> bool:
	return _get_resource_key() in ResourceManager.FOOD_TYPES

func _find_storage(_hut_pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	if _is_food_resource():
		return bm._construction.find_nearest_granary(_hut_pos)
	return bm._construction.find_nearest_storehouse(_hut_pos, _get_resource_key())

func _deposit_to_storage(storage, amount: int) -> int:
	var key: String = _get_resource_key()
	var s_stored: Dictionary = storage.stored
	var s_max: int = storage.data.get("storage", {}).get(key, 50)
	var can_fit: int = s_max - s_stored.get(key, 0)
	var deposit: int = mini(amount, can_fit)
	if deposit > 0:
		s_stored[key] = s_stored.get(key, 0) + deposit
		storage.stored = s_stored
	return deposit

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
const _PILE_ICONS: Dictionary = {"wood": "🪵", "logs": "🪵", "stone": "🪨", "berries": "🫐", "raw_meat": "🥩",
	"hide": "🦌", "herbs": "🌿", "fish": "🐟", "iron_ore": "⛏️", "gold_ore": "✨", "vegetable": "🥕"}

## Lo que excede la carga (5) queda en el suelo como pila: antes se perdía (un roble
## grande da 6 troncos y uno desaparecía). Los acarreadores levantan las pilas.
func _drop_surplus(key: String, surplus: int) -> void:
	if surplus <= 0: return
	var main := villager.get_tree().current_scene
	if main and main.has_method("create_pile"):
		var p: Vector3 = villager.global_position + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		main.create_pile(_PILE_ICONS.get(key, "📦"), key, surplus, p)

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

## Hasta dónde se busca un área nueva cuando la de siempre se quedó sin recursos.
const AUTO_ZONE_RADIUS: float = 60.0

## El recurso más cercano a `from` dentro de `radius` (Vector3.ZERO si no hay). Lo
## implementan los oficios que pueden mudar su área (leñador, recolector).
func _nearest_resource_far(_from: Vector3, _radius: float) -> Vector3:
	return Vector3.ZERO

## Una vez por día y por edificio: mueve el área de trabajo al recurso más cercano.
func _try_move_work_zone() -> bool:
	var wp = villager.workplace_ref
	if wp == null: return false
	var day: int = int(villager._gm.day) if villager._gm else 0
	if wp.has_meta("zona_auto_dia") and int(wp.get_meta("zona_auto_dia")) == day: return false
	wp.set_meta("zona_auto_dia", day)
	var p: Vector3 = _nearest_resource_far(wp.position, AUTO_ZONE_RADIUS)
	if p == Vector3.ZERO: return false
	wp.work_center = p
	var dist := int(Vector2(p.x, p.z).distance_to(Vector2(wp.position.x, wp.position.z)))
	notify("🎯 %s: no quedaba nada cerca; el área de trabajo se movió a lo más cercano, a %d m." % [
		wp.data.get("name", wp.type), dist], "info")
	return true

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
		villager.state = (_get_return_enum()) as Villager3D.State
		_wlog("ENTER — ya tengo %s×%d en inv → CARRY_TO_HUT" % [key, villager.inventory.get(key, 0)])
	else:
		phase = Phase.SEARCH
		_wlog("ENTER → SEARCH")
func exit() -> void:
	_wlog("EXIT")
	_worker_exit_cleanup()
	# El inventario se PRESERVA — el aldeano conserva los recursos

func physics_update(delta: float) -> VillagerState:
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		_wlog("→ IDLE (workplace inválido)")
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
		_wlog("SEARCH → IDLE (fin de jornada)")
		villager.state_timer = 5.0
		return IdleState.new(villager)
	
	# ── Prevención: atender necesidades ANTES de ir a trabajar lejos ──
	if villager.needs.thirst < Villager3D.THIRST_URGENT + 5.0:
		_wlog("SEARCH → WATER (sed=%.0f)" % villager.needs.thirst)
		var water_pos: Vector3 = villager._find_water_pos()
		if villager.home_ref != null and villager.home_ref.stored.get("water", 0) > 0:
			water_pos = villager.home_ref.position
		villager._target_pos = water_pos
		return WaterState.new(villager)
	if villager.needs.hunger < Villager3D.HUNGER_CRITICAL + 5.0 and villager._eat_cooldown <= 0.0:
		var eat_st = villager._try_eat()
		if eat_st != null:
			_wlog("SEARCH → EATING (hambre=%.0f)" % villager.needs.hunger)
			return eat_st
	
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
				_wlog("SEARCH → TRANSPORT (hut llena, hay storage)")
				return _start_storage_transport(storage)
			elif not _alert_sent:
				_send_alert("⚠️ Almacenamiento lleno — construye más")
				_alert_sent = true
		else:
			if not _alert_sent:
				_send_alert(_get_no_storage_alert())
				_alert_sent = true
	if _get_hut_stored() >= _get_hut_max():
		if not _alert_sent:
			_send_alert(_get_hut_full_alert())
			_alert_sent = true
		_wlog("SEARCH → IDLE_AT_HUT (hut llena: %d/%d)" % [_get_hut_stored(), _get_hut_max()])
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = (villager.State.IDLE) as Villager3D.State

		return null
	
	if _search_resource():
		_wlog("SEARCH → WALK (encontró recurso dist=%.0fm)" % villager.global_position.distance_to(villager._target_pos))
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = (_get_walk_enum()) as Villager3D.State

		return null
	
	# Sin nada cerca: busca solo el bosque o los arbustos más cercanos y mueve ahí el
	# área de trabajo (antes solo avisaba "reubica el área" y quien no sabía hacerlo se
	# quedaba sin madera ni comida: partida emulada del 2-dic).
	if _try_move_work_zone() and _search_resource():
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = (_get_walk_enum()) as Villager3D.State
		return null
	_wlog("SEARCH → IDLE (sin recurso en radio)")
	if not _alert_sent:
		_send_alert(_get_no_resource_alert())
		_alert_sent = true
	villager.state_timer = 30.0
	return IdleState.new(villager)

func _phase_walk(delta: float) -> VillagerState:
	_walk_timer = walk_toward(delta, _walk_timer, _get_walk_timeout(),
		func():
			phase = Phase.ACTION
			villager.state = _get_action_enum() as Villager3D.State,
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
		_wlog("ACTION → SEARCH (acción sin resultado)")
		phase = Phase.SEARCH
		return null
	
	var key: String = _get_resource_key()
	var current_total: int = villager.inventory.get(key, 0)
	var can_take: int = maxi(villager.max_carry - current_total, 0)
	var actual_amount: int = mini(amount, can_take)
	if actual_amount > 0:
		villager.inventory[key] = current_total + actual_amount
	_drop_surplus(key, amount - actual_amount)
	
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
	
	_wlog("ACTION ✅ +%d %s → CARRY_TO_HUT (inv:%d)" % [actual_amount, key, villager.inventory.get(key, 0)])
	
	villager._target_pos = _get_hut_pos()
	phase = Phase.CARRY_TO_HUT
	villager.state = (_get_return_enum()) as Villager3D.State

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
				_wlog("📥 Depositó %s×%d en hut (sobrante:%d)" % [inv_key, deposited, leftover])
				if leftover > 0:
					if inv_key == _get_resource_key():
						_handle_overflow(leftover)
					else:
						var gm = villager._gm
						var no_cupo: int = gm.add_resource(inv_key, leftover) if gm else leftover
						if no_cupo > 0:
							_sin_lugar[inv_key] = _sin_lugar.get(inv_key, 0) + no_cupo
		villager.inventory.clear()
		_soltar_lo_que_no_cupo()
		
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
				_wlog("📦 Hut llena → TRANSPORT a storage")
				return _start_storage_transport(storage)
			else:
				if not _alert_sent:
					_send_alert(_get_no_storage_alert())
					_alert_sent = true
		_wlog("CARRY_TO_HUT → SEARCH")
		phase = Phase.SEARCH
		villager.state = (_get_search_enum()) as Villager3D.State

	return null

func _phase_carry_to_storage(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var total_deposited: int = 0
		var bm = get_bm()
		_sin_lugar.clear()
		
		# Depositar CADA recurso del inventario en su storage correcto
		# (ej: raw_meat → granary, hide → storehouse)
		for inv_key in villager.inventory.keys():
			var carried: int = villager.inventory.get(inv_key, 0)
			if carried <= 0: continue
			
			# Buscar el storage correcto para este tipo de recurso
			var storage = null
			if bm and bm._construction:
				if inv_key in ResourceManager.FOOD_TYPES:
					storage = bm._construction.find_nearest_granary(villager.global_position)
				else:
					storage = bm._construction.find_nearest_storehouse(villager.global_position, inv_key)
			
			var has_storage: bool = false
			if typeof(storage) == TYPE_DICTIONARY:
				has_storage = not storage.is_empty()
			else:
				has_storage = (storage != null)
			
			if not (has_storage and "stored" in storage):
				_sin_lugar[inv_key] = _sin_lugar.get(inv_key, 0) + carried
			if has_storage and "stored" in storage:
				var s_stored: Dictionary = storage.stored
				var s_max: int = storage.data.get("storage", {}).get(inv_key, 50)
				var can_fit: int = s_max - s_stored.get(inv_key, 0)
				var deposit: int = maxi(mini(carried, can_fit), 0)
				if carried - deposit > 0:
					_sin_lugar[inv_key] = _sin_lugar.get(inv_key, 0) + (carried - deposit)
				if deposit > 0:
					s_stored[inv_key] = s_stored.get(inv_key, 0) + deposit
					storage.stored = s_stored
					total_deposited += deposit
					var leftover: int = carried - deposit
					_wlog("📦 STORAGE — depositó %s×%d (sobrante:%d)" % [inv_key, deposit, leftover])
					if leftover > 0:
						_send_alert("⚠️ Almacenamiento lleno — construye más")
		
		var gm = villager._gm
		if gm and total_deposited > 0:
			gm.recalc_resources()
			gm.game_notification.emit(_get_storage_deposit_msg(total_deposited), "success")
		
		villager.inventory.clear()
		_soltar_lo_que_no_cupo()
		phase = Phase.SEARCH
		villager.state = (_get_search_enum()) as Villager3D.State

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
	return null

func _start_storage_transport(storage) -> VillagerState:
	# Tomar recursos de la hut: primero el primario, si no hay, buscar otros
	var stored: Dictionary = villager.workplace_ref.stored
	var key: String = _get_resource_key()
	var take: int = mini(stored.get(key, 0), villager.max_carry)
	
	# Si el recurso primario tiene 0, buscar otro recurso con stock (ej: hide)
	if take <= 0:
		for res_key in stored.keys():
			if res_key == key: continue
			var available: int = stored.get(res_key, 0)
			if available > 0:
				key = res_key
				take = mini(available, villager.max_carry)
				break
	
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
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
	villager.state = (_get_return_enum()) as Villager3D.State

	_alert_sent = false
	return null


# ── Lo que no cupo no se borra ──────────────────────────────────────────────
# Antes se hacía inventory.clear() aunque el almacén estuviera lleno o no aceptara
# el recurso (cuero, mineral de oro): se esfumaba sin aviso. Ahora se intenta en
# cualquier edificio y lo que sobra queda en el suelo como pila, como hace
# VillagerWork.deposit_inventory().
var _sin_lugar: Dictionary = {}

func _soltar_lo_que_no_cupo() -> void:
	if _sin_lugar.is_empty(): return
	villager.inventory = _sin_lugar.duplicate()
	_sin_lugar.clear()
	if villager._work:
		villager._work.deposit_inventory()
