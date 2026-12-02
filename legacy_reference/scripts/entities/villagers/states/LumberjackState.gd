class_name LumberjackState
extends WorkerState

const CHOP_DURATION: float = 4.0

func _get_resource_key() -> String: return "wood"
func _get_emoji() -> String: return "🪵"
func _get_skill_id() -> String: return "lumberjack"
func _get_default_max() -> int: return 20
func _get_walk_timeout() -> float: return 30.0
func _get_work_radius() -> float: return 25.0
func _get_transport_threshold() -> int: return 10

func _get_search_enum() -> int: return villager.State.LUMBERJACK_SEARCH
func _get_walk_enum() -> int: return villager.State.LUMBERJACK_WALK
func _get_action_enum() -> int: return villager.State.LUMBERJACK_CHOP
func _get_return_enum() -> int: return villager.State.LUMBERJACK_RETURN

func _get_search_name() -> String: return "LUMBERJACK_SEARCH"
func _get_walk_name() -> String: return "LUMBERJACK_WALK"
func _get_action_name() -> String: return "LUMBERJACK_CHOP"
func _get_return_name() -> String: return "LUMBERJACK_RETURN"

func _get_no_resource_alert() -> String: return "🌲 Sin árboles en la zona — reubica el área de trabajo (🎯)"
func _get_hut_full_alert() -> String: return "⚠️ Choza de leñador llena — construye un Almacén"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Almacén para guardar la madera"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🪵×%d en el almacén" % [villager.villager_name, deposited]

func _worker_exit_cleanup() -> void:
	if villager.target_tree_idx >= 0:
		var tm = villager.tm
		if tm:
			if tm.has_method("unreserve_tree"):
				tm.unreserve_tree(villager.target_tree_idx)
			elif tm.has_method("release_tree"):
				tm.release_tree(villager.target_tree_idx)
		villager.target_tree_idx = -1

func enter() -> void:
	super.enter()
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		if villager._visual:
			villager._visual.detach_axe()

func physics_update(delta: float) -> VillagerState:
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if villager._visual:
			villager._visual.detach_axe()
	return super.physics_update(delta)

func _nearest_resource_far(from: Vector3, radius: float) -> Vector3:
	var tm = villager.tm
	if not tm: return Vector3.ZERO
	var idx: int = tm.get_nearest_tree(from, radius)
	return tm.get_tree_position(idx) if idx >= 0 else Vector3.ZERO

func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	var tm = villager.tm
	if not tm:
		return false
	
	var tree_idx: int = tm.get_nearest_tree(work_pos, _get_work_radius())
	if tree_idx < 0:
		return false
	
	villager.target_tree_idx = tree_idx
	if tm.has_method("reserve_tree"):
		tm.reserve_tree(tree_idx)
	villager._target_pos = tm.get_tree_position(tree_idx)
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	return true

func _validate_walk_target() -> bool:
	var tm = villager.tm
	if tm and villager.target_tree_idx >= 0:
		if not tm.is_harvestable(villager.target_tree_idx):
			villager.target_tree_idx = -1
			return false
	return true

const STROKE_EVERY: float = 0.9   ## un hachazo cada tanto mientras tala

func _do_work_action(delta: float) -> Dictionary:
	var before: float = villager.chop_timer
	villager.chop_timer += delta * get_efficiency()
	if int(before / STROKE_EVERY) != int(villager.chop_timer / STROKE_EVERY):
		SoundScape.at(villager, "hacha", villager.global_position + Vector3(0, 1.0, 0), -9.0)
	
	if villager.chop_timer >= villager.CHOP_DURATION:
		var amount: int = 1
		var extras := {}
		var tm = villager.tm
		if tm and villager.target_tree_idx >= 0:
			var yield_data: Dictionary = tm.harvest_tree(villager.target_tree_idx)
			SoundScape.at(villager, "arbol_cae", villager.global_position + Vector3(0, 1.5, 0), -4.0)
			amount = maxi(yield_data.get("logs", 1), 1)
			if yield_data.has("seed_type") and yield_data.has("seeds"):
				extras[yield_data["seed_type"]] = yield_data["seeds"]
				
		villager.target_tree_idx = -1
		
		var gm = villager._gm
		if gm: gm.game_notification.emit(
			"🪓 %s taló un árbol (+%d 🪵)" % [villager.villager_name, amount], "info")
		
		return {"amount": amount, "extras": extras}
	
	return {}

func _phase_walk(delta: float) -> VillagerState:
	var result = super._phase_walk(delta)
	if phase == Phase.ACTION:
		villager.chop_timer = 0.0
	return result

func _handle_overflow(leftover: int) -> void:
	villager._spawn_wood_pile(villager.global_position, leftover)
