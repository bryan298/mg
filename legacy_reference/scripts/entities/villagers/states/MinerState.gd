class_name MinerState
extends WorkerState

var _current_resource: String = "stone"

func _get_mine_duration() -> float:
	"""Duración de minado según el tipo de mineral del depósito actual."""
	var rm = villager.rm
	if rm and villager.target_deposit_idx >= 0 and villager.target_deposit_idx < rm.deposits.size():
		var mt: int = int(rm.deposits[villager.target_deposit_idx].mineral_type)
		return rm.MINE_DURATION.get(mt, 20.0)
	return 20.0

func _get_resource_key() -> String: return _current_resource
func _get_emoji() -> String: return "⛏️"
func _get_skill_id() -> String: return "miner"
func _get_default_max() -> int: return 30
func _get_walk_timeout() -> float: return 40.0
func _get_work_radius() -> float: return 30.0
func _get_transport_threshold() -> int: return 15
func is_long_duration() -> bool: return true

func _get_search_enum() -> int: return villager.State.MINER_SEARCH
func _get_walk_enum() -> int: return villager.State.MINER_WALK
func _get_action_enum() -> int: return villager.State.MINER_MINE
func _get_return_enum() -> int: return villager.State.MINER_RETURN

func _get_search_name() -> String: return "MINER_SEARCH"
func _get_walk_name() -> String: return "MINER_WALK"
func _get_action_name() -> String: return "MINER_MINE"
func _get_return_name() -> String: return "MINER_RETURN"

func _get_no_resource_alert() -> String: return "🪨 Sin depósitos minerales en la zona"
func _get_hut_full_alert() -> String: return "⚠️ Choza de minero llena — construye un Almacén"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Almacén para guardar la piedra"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🪨×%d en el almacén" % [villager.villager_name, deposited]

func _worker_exit_cleanup() -> void:
	villager.target_deposit_idx = -1

func _nearest_resource_far(from: Vector3, radius: float) -> Vector3:
	var rm = villager.rm
	if not rm: return Vector3.ZERO
	var idx: int = rm.get_nearest_deposit(from, rm.MineralType.STONE, radius)
	return rm.deposits[idx].position if idx >= 0 else Vector3.ZERO

func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	var rm = villager.rm
	if not rm:
		return false

	# Leer filtro del edificio (si existe)
	var filter: Dictionary = {}
	if villager.workplace_ref and "resource_filter" in villager.workplace_ref:
		filter = villager.workplace_ref.resource_filter

	# Mapeo: key del filtro → MineralType
	var key_to_mineral: Dictionary = {
		"stone": rm.MineralType.STONE,
		"iron_ore": rm.MineralType.IRON,
		"gold_ore": rm.MineralType.GOLD,
	}

	# Buscar el depósito más cercano entre los tipos habilitados
	var best_idx: int = -1
	var best_dist: float = _get_work_radius()

	for fkey in key_to_mineral:
		# Si hay filtro y este tipo está desactivado, saltar
		if not filter.is_empty() and not filter.get(fkey, true):
			continue
		var mt: int = key_to_mineral[fkey]
		var idx: int = rm.get_nearest_deposit(work_pos, mt, best_dist)
		if idx >= 0:
			var d: float = rm.deposits[idx].position.distance_to(work_pos)
			if d < best_dist:
				best_dist = d
				best_idx = idx

	if best_idx < 0:
		_wlog("SEARCH — sin depósito mineral en radio %.0fm" % _get_work_radius())
		return false

	var dep: Dictionary = rm.deposits[best_idx]
	var mt_name: String = ["stone", "iron", "gold"][int(dep.mineral_type)] if int(dep.mineral_type) < 3 else "?"
	_wlog("SEARCH → depósito #%d (%s) dist=%.0fm" % [best_idx, mt_name, best_dist])
	villager.target_deposit_idx = best_idx
	villager._target_pos = rm.deposits[best_idx].position
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	return true

func _validate_walk_target() -> bool:
	var rm = villager.rm
	if rm and villager.target_deposit_idx >= 0:
		if villager.target_deposit_idx >= rm.deposits.size():
			villager.target_deposit_idx = -1
			return false
		elif rm.deposits[villager.target_deposit_idx].depleted:
			villager.target_deposit_idx = -1
			return false
	return true

const STROKE_EVERY: float = 1.1   ## un golpe de pico cada tanto mientras pica

func _do_work_action(delta: float) -> Dictionary:
	var before: float = villager.mine_timer
	villager.mine_timer += delta * get_efficiency()
	if int(before / STROKE_EVERY) != int(villager.mine_timer / STROKE_EVERY):
		SoundScape.at(villager, "pico", villager.global_position + Vector3(0, 0.8, 0), -10.0)
	
	if villager.mine_timer >= _get_mine_duration():
		var rm = villager.rm
		var amount: int = 0
		var res_type: String = "stone"
		if rm and villager.target_deposit_idx >= 0:
			var dep: Dictionary = rm.deposits[villager.target_deposit_idx]
			var mineral_t: int = int(dep.mineral_type)
			match mineral_t:
				rm.MineralType.IRON:
					res_type = "iron_ore"
				rm.MineralType.GOLD:
					res_type = "gold_ore"
				_:
					res_type = "stone"
			
			var result: Dictionary = rm.mine_deposit(villager.target_deposit_idx, 1)
			amount = result.get("amount", 0)
		villager.target_deposit_idx = -1
		
		if amount > 0:
			_current_resource = res_type
			var emoji: String = "🪨"
			if res_type == "iron_ore": emoji = "⚙️"
			elif res_type == "gold_ore": emoji = "✨"
			_wlog("⛏️ Minó +%d %s%s" % [amount, res_type, emoji])
			var gm = villager._gm
			if gm: gm.game_notification.emit(
				"⛏️ %s minó +%d %s" % [villager.villager_name, amount, emoji], "info")
		else:
			_wlog("❌ Minó pero amount=0")
		
		return {"amount": amount, "type": res_type}
	
	return {}

func _phase_walk(delta: float) -> VillagerState:
	var result = super._phase_walk(delta)
	if phase == Phase.ACTION:
		villager.mine_timer = 0.0
	return result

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
