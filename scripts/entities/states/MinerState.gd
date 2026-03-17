class_name MinerState
extends WorkerState
## ═══════════════════════════════════════════════════════════
##  MinerState — Minero (extiende WorkerState)
##  Solo implementa la lógica específica: buscar depósitos, minar, manejar piedra
## ═══════════════════════════════════════════════════════════

const MINE_DURATION: float = 5.0

## Recurso actual que lleva el minero (cambia según depósito minado)
var _current_resource: String = "stone"

## ── Configuración del worker ──
func _get_resource_key() -> String: return _current_resource
func _get_emoji() -> String: return "⛏️"
func _get_skill_id() -> String: return "miner"
func _get_default_max() -> int: return 30
func _get_walk_timeout() -> float: return 40.0
func _get_work_radius() -> float: return 30.0
func _get_transport_threshold() -> int: return 15
func is_long_duration() -> bool: return true

## ── State enum mappings ──
func _get_search_enum() -> int: return villager.State.MINER_SEARCH
func _get_walk_enum() -> int: return villager.State.MINER_WALK
func _get_action_enum() -> int: return villager.State.MINER_MINE
func _get_return_enum() -> int: return villager.State.MINER_RETURN

## ── State name mappings ──
func _get_search_name() -> String: return "MINER_SEARCH"
func _get_walk_name() -> String: return "MINER_WALK"
func _get_action_name() -> String: return "MINER_MINE"
func _get_return_name() -> String: return "MINER_RETURN"

## ── Alertas ──
func _get_no_resource_alert() -> String: return "🪨 Sin depósitos minerales en la zona"
func _get_hut_full_alert() -> String: return "⚠️ Choza de minero llena — construye un Almacén"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Almacén para guardar la piedra"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🪨×%d en el almacén" % [villager.villager_name, deposited]


## ── EXIT: resetear depósito target ──
func _worker_exit_cleanup() -> void:
	villager._target_deposit_idx = -1


## ── SEARCH: buscar depósito mineral ──
func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	var rm = villager._rm
	if not rm:
		return false
	
	var deposit_idx: int = rm.get_nearest_deposit(work_pos, -1, _get_work_radius())
	if deposit_idx < 0:
		if OS.is_debug_build():
			print("[⛏️ %s] Sin depósitos en radio %.0f" % [villager.villager_name, _get_work_radius()])
		return false
	
	# ¡Depósito encontrado!
	villager._target_deposit_idx = deposit_idx
	villager._target_pos = rm.deposits[deposit_idx].position
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	if OS.is_debug_build():
		print("[⛏️ %s] Depósito #%d encontrado en %s" % [
			villager.villager_name, deposit_idx, villager._target_pos])
	return true


## ── WALK: validar que el depósito sigue activo ──
func _validate_walk_target() -> bool:
	var rm = villager._rm
	if rm and villager._target_deposit_idx >= 0:
		if villager._target_deposit_idx >= rm.deposits.size():
			villager._target_deposit_idx = -1
			return false
		elif rm.deposits[villager._target_deposit_idx].depleted:
			villager._target_deposit_idx = -1
			return false
	return true


## ── ACTION: minar el depósito ──
func _do_work_action(delta: float) -> Dictionary:
	villager._mine_timer += delta
	
	if villager._mine_timer >= MINE_DURATION:
		var rm = villager._rm
		var amount: int = 0
		var res_type: String = "stone"
		if rm and villager._target_deposit_idx >= 0:
			# Detectar tipo ANTES de minar
			var dep: Dictionary = rm.deposits[villager._target_deposit_idx]
			var mineral_t: int = int(dep.mineral_type)
			match mineral_t:
				rm.MineralType.IRON:
					res_type = "iron_ore"
				rm.MineralType.GOLD:
					res_type = "stone"  # Oro por ahora se trata como piedra
				_:
					res_type = "stone"
			
			var result: Dictionary = rm.mine_deposit(villager._target_deposit_idx, 1)
			amount = result.get("amount", 0)
		villager._target_deposit_idx = -1
		
		# Actualizar recurso actual del minero
		if amount > 0:
			_current_resource = res_type
			var emoji: String = "🪨" if res_type == "stone" else "⚙️"
			var gm = villager._gm
			if gm: gm.game_notification.emit(
				"⛏️ %s minó +%d %s" % [villager.villager_name, amount, emoji], "info")
		
		return {"amount": amount, "type": res_type}
	
	return {}  # Aún minando

## Resetear mine_timer cuando pasamos a fase ACTION
func _phase_walk(delta: float) -> VillagerState:
	var result = super._phase_walk(delta)
	if phase == Phase.ACTION:
		villager._mine_timer = 0.0
	return result


## ── OVERFLOW: depositar en almacén real overflow fix ──
func _handle_overflow(leftover: int) -> void:
	var bm_ovf = get_bm()
	var deposited_to_sh: int = 0
	var key: String = _current_resource
	if bm_ovf and bm_ovf._construction:
		var sh = bm_ovf._construction.find_nearest_storehouse(_get_hut_pos(), key)
		if not sh.is_empty():
			var sh_stored: Dictionary = sh.stored
			var sh_max: int = sh.data.get("storage", {}).get(key, 50)
			var can_fit: int = sh_max - sh_stored.get(key, 0)
			var to_dep: int = mini(leftover, can_fit)
			if to_dep > 0:
				sh_stored[key] = sh_stored.get(key, 0) + to_dep
				sh.stored = sh_stored
				deposited_to_sh = to_dep
	var remaining: int = leftover - deposited_to_sh
	if remaining > 0:
		_deposit_in_hut(remaining)
	var gm_ovf = villager._gm
	if gm_ovf: gm_ovf.recalc_resources()


## ── STORAGE: encontrar almacén más cercano ──
func _find_storage(pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	return bm._construction.find_nearest_storehouse(pos, _current_resource)


## ── STORAGE: depositar recurso en almacén ──
func _deposit_to_storage(storage, amount: int) -> int:
	var key: String = _current_resource
	var s_stored: Dictionary = storage.stored
	var s_max: int = storage.data.get("storage", {}).get(key, 50)
	var can_fit: int = s_max - s_stored.get(key, 0)
	var deposit: int = mini(amount, can_fit)
	if deposit > 0:
		s_stored[key] = s_stored.get(key, 0) + deposit
		storage.stored = s_stored
	return deposit
