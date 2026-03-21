class_name WorkerState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  WorkerState.gd — Clase base para estados de trabajo con ciclo:
##  SEARCH → WALK → ACTION → CARRY_TO_HUT → (CARRY_TO_STORAGE) → IDLE_AT_HUT
##
##  Subclases: LumberjackState, MinerState, ForagerState
##  FarmerState NO hereda de aquí (tiene 12 fases, demasiado diferente)
##
##  Elimina ~400 líneas duplicadas entre los 3 estados
## ═══════════════════════════════════════════════════════════

enum Phase {SEARCH, WALK, ACTION, CARRY_TO_HUT, CARRY_TO_STORAGE, IDLE_AT_HUT}
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
var _idle_timer: float = 0.0
var _alert_sent: bool = false


# ═══════════════════════════════════════════════════════════
#  ABSTRACT — Las subclases DEBEN sobreescribir estos métodos
# ═══════════════════════════════════════════════════════════

## Clave del recurso: "wood", "stone", "food"
func _get_resource_key() -> String: return ""

## Emoji para debug prints: "🪵", "⛏️", "🫐"
func _get_emoji() -> String: return "🔧"

## Skill ID para XP: "lumberjack", "miner", "forager"
func _get_skill_id() -> String: return ""

## Capacidad default si workplace_ref.data no tiene "storage"
func _get_default_max() -> int: return 20

## ── Constantes de configuración (override para cambiar) ──
func _get_walk_timeout() -> float: return 30.0
func _get_work_radius() -> float: return 25.0
func _get_transport_threshold() -> int: return 10

## ── State enum mappings (DEBEN overridearse) ──
func _get_search_enum() -> int: return 0
func _get_walk_enum() -> int: return 0
func _get_action_enum() -> int: return 0
func _get_return_enum() -> int: return 0

## ── State name mappings ──
func _get_search_name() -> String: return "WORKER_SEARCH"
func _get_walk_name() -> String: return "WORKER_WALK"
func _get_action_name() -> String: return "WORKER_ACTION"
func _get_return_name() -> String: return "WORKER_RETURN"

## ── Fases específicas (DEBEN implementarse en subclases) ──

## Buscar recurso: set villager._target_pos, return true si encontró
func _search_resource() -> bool: return false

## Ejecutar la acción de trabajo. Retorna Dictionary con resultado cuando termina,
## o {} si aún no terminó. El Dictionary debe tener "amount" y opcionalmente "type".
func _do_work_action(_delta: float) -> Dictionary: return {}

## Limpieza al salir del estado (liberar reservas de árboles, depósitos, etc.)
func _worker_exit_cleanup() -> void: pass

## Manejar overflow cuando la choza está llena (spawn pile, add to global, etc.)
func _handle_overflow(leftover: int) -> void:
	# Default: agregar al recurso global (subclases deben overridear si necesitan algo mejor)
	var gm = villager._gm
	if gm: gm.add_resource(_get_resource_key(), leftover)

## Encontrar el edificio de almacenamiento (storehouse/granary) más cercano.
## Retorna el building reference o un diccionario vacío si no hay.
func _find_storage(_hut_pos: Vector3):
	return {}

## Depositar en el almacenamiento final (storehouse/granary).
## Retorna la cantidad efectivamente depositada.
func _deposit_to_storage(_storage, _amount: int) -> int:
	return 0

## Texto de notificación para depósito en almacenamiento
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó ×%d en almacenamiento" % [villager.villager_name, deposited]

## Alerta cuando no hay recursos en la zona
func _get_no_resource_alert() -> String:
	return "Sin recursos en la zona"

## Alerta cuando la choza está llena
func _get_hut_full_alert() -> String:
	return "⚠️ Choza llena — construye almacenamiento"

## Alerta cuando no hay almacén/granero
func _get_no_storage_alert() -> String:
	return "⚠️ Construye almacenamiento"

## Validar recurso durante fase WALK (ej: árbol sigue vivo)
## Retorna false si el recurso ya no es válido
func _validate_walk_target() -> bool: return true


# ═══════════════════════════════════════════════════════════
#  CONCRETO — Lógica compartida que NO se duplica
# ═══════════════════════════════════════════════════════════

func is_schedule_protected() -> bool: return false
func is_long_duration() -> bool: return true  # L-02: estados de trabajo son lógicamente largos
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


## ── Helpers compartidos ──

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
	var gm = villager._gm
	if gm:
		gm.game_notification.emit(msg, "warning")


## ── ENTER ──

func enter() -> void:
	_walk_timer = 0.0
	_alert_sent = false
	
	var key: String = _get_resource_key()
	
	# Si tiene recurso de un ciclo interrumpido, llevar a la choza primero
	if villager.inventory.get(key, 0) > 0:
		villager._target_pos = _get_hut_pos()
		phase = Phase.CARRY_TO_HUT
		villager.state = _get_return_enum()
		if OS.is_debug_build():
			print("[%s %s] Enter: tiene %s, llevando a choza" % [
				_get_emoji(), villager.villager_name, key])
	else:
		phase = Phase.SEARCH
		if OS.is_debug_build():
			print("[%s %s] Enter: buscando recurso (workplace=%s)" % [
				_get_emoji(), villager.villager_name,
				"Sí" if villager.workplace_ref != null else "NO"])


## ── EXIT ──

func exit() -> void:
	_worker_exit_cleanup()
	# El inventario se PRESERVA — el aldeano conserva los recursos
	# Los depositará al volver a trabajar o ir a idle


## ── PHYSICS UPDATE — Router central ──

func physics_update(delta: float) -> VillagerState:
	# Validar que la choza sigue existiendo
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if OS.is_debug_build():
			print("[%s %s] Choza inválida! ref=%s → Idle" % [
				_get_emoji(), villager.villager_name,
				"null" if villager.workplace_ref == null else "inactive"])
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
	
	# Reset anti-stuck timer cuando cambiamos de fase interna
	if phase != prev_phase:
		villager._state_time = 0.0
	
	return result


# ═══════════════════════════════════════════════════════════
#  FASES CONCRETAS COMPARTIDAS
# ═══════════════════════════════════════════════════════════

func _phase_search() -> VillagerState:
	var _work_pos: Vector3 = _get_work_center()
	
	# Fin de jornada — no empezar nuevo ciclo, dejar que schedule lo mande a casa
	if villager.has_method("is_work_done_time") and villager.is_work_done_time():
		villager.state_timer = 5.0  # Cooldown para evitar loop SEARCH→IDLE→SEARCH
		return IdleState.new(villager)
	
	# ¿Hay que transportar al almacén?
	if _should_transport():
		var storage = _find_storage(_get_hut_pos())
		var has_storage: bool = false
		if typeof(storage) == TYPE_DICTIONARY:
			has_storage = not storage.is_empty()
		else:
			has_storage = (storage != null)
			
		if has_storage:
			# M-05: Verificar que el almacén tenga espacio antes de iniciar transporte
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
					print("[%s %s] Choza tiene %d/%d, sin almacén" % [
						_get_emoji(), villager.villager_name, _get_hut_stored(), _get_hut_max()])
	
	# ¿La choza está llena?
	if _get_hut_stored() >= _get_hut_max():
		if not _alert_sent:
			_send_alert(_get_hut_full_alert())
			_alert_sent = true
		phase = Phase.IDLE_AT_HUT
		villager._target_pos = _get_hut_pos()
		villager.state = villager.State.IDLE
		return null
	
	# Buscar recurso (implementación en subclase)
	if _search_resource():
		phase = Phase.WALK
		_walk_timer = 0.0
		villager.state = _get_walk_enum()
		return null
	
	# Sin recursos → salir a IDLE con cooldown real (30s)
	# state_timer bloquea decide_action, permitiendo comer/beber durante la espera
	if not _alert_sent:
		_send_alert(_get_no_resource_alert())
		_alert_sent = true
	if OS.is_debug_build():
		print("[%s %s] ⏳ Sin recursos — cooldown 30s" % [_get_emoji(), villager.villager_name])
	villager.state_timer = 30.0
	return IdleState.new(villager)


func _phase_walk(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	# NO contar tiempo de caminata si está descansando in-place (evita false anti-stuck)
	if not villager._is_resting_in_place:
		_walk_timer += delta
	
	if _walk_timer > _get_walk_timeout():
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	# Validar que el recurso sigue disponible
	if not _validate_walk_target():
		phase = Phase.SEARCH
		return null
	
	if villager._arrived():
		phase = Phase.ACTION
		villager.state = _get_action_enum()
	return null


func _phase_action(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	var result: Dictionary = _do_work_action(delta)
	if result.is_empty():
		return null  # Acción aún en progreso
	
	var amount: int = result.get("amount", 0)
	if amount <= 0:
		# La acción no produjo nada → buscar otro recurso
		phase = Phase.SEARCH
		return null
	
	var key: String = _get_resource_key()
	villager.inventory[key] = villager.inventory.get(key, 0) + amount
	
	# Soportar recolección de items adicionales (ej: semillas)
	var extras: Dictionary = result.get("extras", {})
	for e_key in extras:
		villager.inventory[e_key] = villager.inventory.get(e_key, 0) + extras[e_key]
	
	# Ganar XP
	var skill: String = _get_skill_id()
	if skill != "":
		villager.gain_skill_xp(skill, float(amount))
	
	if OS.is_debug_build():
		var extras_str: String = ""
		for ek in extras:
			extras_str += " y +%d %s" % [extras[ek], ek]
		print("[%s %s] Obtuvo +%d %s%s → llevando a base" % [
			_get_emoji(), villager.villager_name, amount, key, extras_str])
	
	# Llevar a la choza
	villager._target_pos = _get_hut_pos()
	phase = Phase.CARRY_TO_HUT
	villager.state = _get_return_enum()
	return null


func _phase_carry_to_hut(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	if villager._arrived():
		var bm = get_bm()
		# Iterar sobre todo lo recolectado (madera principal + extras como semillas)
		for inv_key in villager.inventory.keys():
			var carried: int = villager.inventory.get(inv_key, 0)
			if carried > 0:
				var leftover: int = carried
				# Depositar en choza
				if villager.workplace_ref != null and bm:
					leftover = bm.add_stored_resource(villager.workplace_ref, inv_key, carried)
				
				var deposited: int = carried - leftover
				if deposited > 0 and OS.is_debug_build():
					print("[%s %s] Depositó %d %s" % [
						_get_emoji(), villager.villager_name, deposited, inv_key])
				
				# MODO STANDBY: Se desecha el sobrante para evitar llenar el mapa de meshes
				# if leftover > 0 and inv_key == _get_resource_key():
				# 	_handle_overflow(leftover)
		
		# Limpiar inventario SIEMPRE al final
		villager.inventory.clear()
		
		if OS.is_debug_build() and villager.workplace_ref != null:
			var stored_dict: Dictionary = villager.workplace_ref.stored
			var content_str: String = ""
			for r_key in stored_dict:
				if stored_dict[r_key] > 0:
					content_str += "%s:%d " % [r_key, stored_dict[r_key]]
			if content_str != "":
				print("[%s %s] 🛖 Choza ahora almacena: %s" % [_get_emoji(), villager.villager_name, content_str.strip_edges()])
		
		# Recalcular totales
		var gm_ref = villager._gm
		if gm_ref:
			gm_ref.recalc_resources()
		
		# ¿Transportar al almacén?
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
				# Sin almacén/granero — alertar al jugador
				if not _alert_sent:
					_send_alert(_get_no_storage_alert())
					_alert_sent = true
				if OS.is_debug_build():
					print("[%s %s] Choza tiene %d/%d, sin almacén" % [
						_get_emoji(), villager.villager_name,
						_get_hut_stored(), _get_hut_max()])
		
		# Siguiente ciclo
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
				var storage_total: int = 0
				if has_storage and "stored" in storage:
					storage_total = storage.stored.get(key, 0)
				print("[%s %s] 📦 Depositó %d×%s en almacén (total almacén:%d, sobrante:%d)" % [
					_get_emoji(), villager.villager_name, deposited, key,
					storage_total, carried - deposited])
		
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
				print("[%s %s] ♻️ Reanuda trabajo (hut:%d/%d, transport:%s)" % [
					_get_emoji(), villager.villager_name,
					_get_hut_stored(), _get_hut_max(),
					"sí" if can_transport else "no"])
		else:
			if OS.is_debug_build() and Engine.get_frames_drawn() % 120 == 0:
				print("[%s %s] 💤 Standby (Huelga Logística) — Esperando espacio" % [_get_emoji(), villager.villager_name])
	return null


# ═══════════════════════════════════════════════════════════
#  TRANSPORTE — Iniciar transporte a almacén/granero
# ═══════════════════════════════════════════════════════════

func _start_storage_transport(storage) -> VillagerState:
	var hut_stored: int = _get_hut_stored()
	var take: int = mini(hut_stored, villager.max_carry)
	if take <= 0:
		phase = Phase.SEARCH
		return null
	
	# Restar de la choza
	var stored: Dictionary = villager.workplace_ref.stored
	var key: String = _get_resource_key()
	stored[key] = stored.get(key, 0) - take
	villager.workplace_ref.stored = stored
	
	# Dar al aldeano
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
		print("[%s %s] 🚚 TRANSPORTE hut→almacén: %d×%s (hut restante:%d)" % [
			_get_emoji(), villager.villager_name, take, key,
			stored.get(key, 0)])
	return null
