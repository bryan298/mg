class_name ForagerState
extends WorkerState

const GATHER_DURATION: float = 4.0
var _gather_timer: float = 0.0

func _get_resource_key() -> String: return "berries"
func _get_emoji() -> String: return "🫐"
func _get_skill_id() -> String: return "forager"
func _get_default_max() -> int: return 30
func _get_walk_timeout() -> float: return 60.0
func _get_work_radius() -> float: return 20.0
func _get_transport_threshold() -> int: return 10

func _get_search_enum() -> int: return villager.State.FORAGER_SEARCH
func _get_walk_enum() -> int: return villager.State.FORAGER_WALK
func _get_action_enum() -> int: return villager.State.FORAGER_GATHER
func _get_return_enum() -> int: return villager.State.FORAGER_RETURN

func _get_search_name() -> String: return "FORAGER_SEARCH"
func _get_walk_name() -> String: return "FORAGER_WALK"
func _get_action_name() -> String: return "FORAGER_GATHER"
func _get_return_name() -> String: return "FORAGER_RETURN"

func _get_no_resource_alert() -> String: return "🫐 Sin bayas en la zona — reubica el área de trabajo (🎯)"
func _get_hut_full_alert() -> String: return "⚠️ Choza de recolector llena — construye un Granero"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Granero para guardar la comida recolectada"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🍇×%d en el granero" % [villager.villager_name, deposited]

func _worker_exit_cleanup() -> void:
	pass

func _nearest_resource_far(from: Vector3, radius: float) -> Vector3:
	var bpm = villager.bpm
	if not bpm: return Vector3.ZERO
	return bpm.get_nearest_patch_pos(from, radius)

func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	
	var bpm = villager.bpm
	if bpm:
		var patch_pos: Vector3 = bpm.get_nearest_patch_pos(work_pos, _get_work_radius())
		if patch_pos != Vector3.ZERO:
			villager._target_pos = patch_pos
			if villager._world:
				villager._target_pos.y = villager._world.get_height(
					villager._target_pos.x, villager._target_pos.z)
			if OS.is_debug_build():
				print("[🫐 %s] Parche de bayas encontrado en %s (dist=%.1f)" % [
					villager.villager_name, patch_pos, work_pos.distance_to(patch_pos)])
			return true
	
	var pile_pos: Vector3 = villager._find_nearest_ground_pile()
	if pile_pos != Vector3.ZERO and pile_pos.distance_to(work_pos) < _get_work_radius():
		villager._target_pos = pile_pos
		return true
	
	if OS.is_debug_build():
		print("[🫐 %s] Sin bayas ni pilas en radio %.0f" % [villager.villager_name, _get_work_radius()])
	return false

func _do_work_action(delta: float) -> Dictionary:
	_gather_timer += delta * get_efficiency()
	
	if _gather_timer >= GATHER_DURATION:
		var harvested: int = 0
		
		var bpm = villager.bpm
		if bpm:
			harvested = bpm.harvest_nearest(villager.global_position, 6.0)
		
		if harvested <= 0 and villager._has_ground_resources_nearby():
			var food_before: int = villager.inventory.get("berries", 0)
			villager._pickup_ground_resources()
			harvested = villager.inventory.get("berries", 0) - food_before
			villager.inventory["berries"] = food_before
		
		if harvested > 0:
			var gm = villager._gm
			if gm: gm.game_notification.emit(
				"🫐 %s recolectó +%d 🍇" % [villager.villager_name, harvested], "info")
			if villager.AI_DEBUG:
				print("[🫐 %s] Cosechó +%d bayas (inv:%d)" % [
					villager.villager_name, harvested,
					villager.inventory.get("berries", 0) + harvested])
		else:
			if villager.AI_DEBUG:
				print("[🫐 %s] Recolección vacía (sin bayas ni pilas)" % villager.villager_name)
		
		_gather_timer = 0.0
		return {"amount": harvested}
	
	return {}

func _phase_walk(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if not villager._is_resting_in_place:
		_walk_timer += delta
	
	if _walk_timer > _get_walk_timeout():
		if villager.AI_DEBUG:
			print("[🫐 %s] ⏰ Walk timeout (%.0fs) — buscar de nuevo" % [
				villager.villager_name, _walk_timer])
		villager.state_timer = 5.0
		return IdleState.new(villager)
	
	if not _validate_walk_target():
		phase = Phase.SEARCH
		return null
	
	var flat := Vector2(villager.global_position.x, villager.global_position.z)
	var flat_t := Vector2(villager._target_pos.x, villager._target_pos.z)
	var arrived_berry: bool = flat.distance_to(flat_t) < 3.0 and villager._road_waypoints.is_empty()
	
	if arrived_berry:
		phase = Phase.ACTION
		villager.state = (_get_action_enum()) as Villager3D.State

		_gather_timer = 0.0
	return null

func _handle_overflow(leftover: int) -> void:
	var fm = villager.fm
	if fm and fm.has_method("add_food_to_village"):
		var added: int = fm.add_food_to_village("berries", leftover)
		var overflow: int = leftover - added
		if overflow > 0:
			if villager._work:
				villager._work.spawn_food_pile(villager.global_position, "berries", overflow)
			else:
				var gm = villager._gm
				if gm: gm.add_resource("berries", overflow)
	else:
		var gm = villager._gm
		if gm: gm.add_resource("berries", leftover)

func _find_storage(pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	return bm._construction.find_nearest_granary(pos)

func _deposit_to_storage(_storage, amount: int) -> int:
	var fm = villager.fm
	var deposited: int = 0
	if fm and fm.has_method("add_food_to_village"):
		deposited = fm.add_food_to_village("berries", amount)
	else:
		var gm = villager._gm
		if gm: gm.add_resource("berries", amount)
		deposited = amount
	if villager.AI_DEBUG:
		print("[🫐 %s] 🏛️ Depositó %d bayas en granero (pedido:%d)" % [
			villager.villager_name, deposited, amount])
	return deposited
