class_name LumberjackState
extends WorkerState
## ═══════════════════════════════════════════════════════════
##  LumberjackState — Leñador (extiende WorkerState)
##  Solo implementa la lógica específica: buscar árboles, talar, manejar madera
##  El ciclo genérico SEARCH→WALK→ACTION→CARRY→IDLE viene de WorkerState
## ═══════════════════════════════════════════════════════════

const CHOP_DURATION: float = 4.0  # Viene de Villager3D.CHOP_DURATION

## ── Configuración del worker ──
func _get_resource_key() -> String: return "wood"
func _get_emoji() -> String: return "🪵"
func _get_skill_id() -> String: return "lumberjack"
func _get_default_max() -> int: return 20
func _get_walk_timeout() -> float: return 30.0
func _get_work_radius() -> float: return 25.0
func _get_transport_threshold() -> int: return 10

## ── State enum mappings ──
func _get_search_enum() -> int: return villager.State.LUMBERJACK_SEARCH
func _get_walk_enum() -> int: return villager.State.LUMBERJACK_WALK
func _get_action_enum() -> int: return villager.State.LUMBERJACK_CHOP
func _get_return_enum() -> int: return villager.State.LUMBERJACK_RETURN

## ── State name mappings ──
func _get_search_name() -> String: return "LUMBERJACK_SEARCH"
func _get_walk_name() -> String: return "LUMBERJACK_WALK"
func _get_action_name() -> String: return "LUMBERJACK_CHOP"
func _get_return_name() -> String: return "LUMBERJACK_RETURN"

## ── Alertas ──
func _get_no_resource_alert() -> String: return "🌲 Sin árboles en la zona — reubica el área de trabajo (🎯)"
func _get_hut_full_alert() -> String: return "⚠️ Choza de leñador llena — construye un Almacén"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Almacén para guardar la madera"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s depositó 🪵×%d en el almacén" % [villager.villager_name, deposited]


## ── EXIT: liberar árbol reservado ──
func _worker_exit_cleanup() -> void:
	if villager._target_tree_idx >= 0:
		var tm = villager._tm
		if tm:
			if tm.has_method("unreserve_tree"):
				tm.unreserve_tree(villager._target_tree_idx)
			elif tm.has_method("release_tree"):
				tm.release_tree(villager._target_tree_idx)
		villager._target_tree_idx = -1


## ── ENTER: también quitar hacha al invalidar ──
func enter() -> void:
	super.enter()
	# Si entró sin workplace (edge case), limpiar visual
	if villager.workplace_ref == null or not villager.workplace_ref.active:
		if villager._visual:
			villager._visual.detach_axe()


## ── Override de physics_update para detach_axe on invalid workplace ──
func physics_update(delta: float) -> VillagerState:
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		if villager._visual:
			villager._visual.detach_axe()
	return super.physics_update(delta)


## ── SEARCH: buscar árbol cercano ──
func _search_resource() -> bool:
	var work_pos: Vector3 = _get_work_center()
	var tm = villager._tm
	if not tm:
		return false
	
	var tree_idx: int = tm.get_nearest_tree(work_pos, _get_work_radius())
	if tree_idx < 0:
		if OS.is_debug_build():
			print("[🪵 %s] Sin árboles en radio %.0f alrededor de %s" % [
				villager.villager_name, _get_work_radius(), work_pos])
		return false
	
	# ¡Árbol encontrado! Reservarlo para este leñador
	villager._target_tree_idx = tree_idx
	if tm.has_method("reserve_tree"):
		tm.reserve_tree(tree_idx)
	villager._target_pos = tm.get_tree_position(tree_idx)
	if villager._world:
		villager._target_pos.y = villager._world.get_height(
			villager._target_pos.x, villager._target_pos.z)
	if OS.is_debug_build():
		print("[🪵 %s] Árbol #%d encontrado en %s (dist=%.1f)" % [
			villager.villager_name, tree_idx, villager._target_pos,
			work_pos.distance_to(villager._target_pos)])
	return true


## ── WALK: validar que el árbol sigue vivo ──
func _validate_walk_target() -> bool:
	var tm = villager._tm
	if tm and villager._target_tree_idx >= 0:
		if not tm.is_harvestable(villager._target_tree_idx):
			villager._target_tree_idx = -1
			return false
	return true


## ── ACTION: talar el árbol ──
func _do_work_action(delta: float) -> Dictionary:
	villager._chop_timer += delta
	
	if villager._chop_timer >= villager.CHOP_DURATION:
		var amount: int = 1
		var extras := {}
		var tm = villager._tm
		if tm and villager._target_tree_idx >= 0:
			var yield_data: Dictionary = tm.harvest_tree(villager._target_tree_idx)
			amount = maxi(yield_data.get("logs", 1), 1)
			if yield_data.has("seed_type") and yield_data.has("seeds"):
				extras[yield_data["seed_type"]] = yield_data["seeds"]
				
		villager._target_tree_idx = -1
		
		var gm = villager._gm
		if gm: gm.game_notification.emit(
			"🪓 %s taló un árbol (+%d 🪵)" % [villager.villager_name, amount], "info")
		
		return {"amount": amount, "extras": extras}
	
	return {}  # Aún talando

## Resetear chop_timer cuando pasamos a fase ACTION
func _phase_walk(delta: float) -> VillagerState:
	var result = super._phase_walk(delta)
	# Si cambió a ACTION, resetear timer
	if phase == Phase.ACTION:
		villager._chop_timer = 0.0
	return result


## ── OVERFLOW: spawnear pila de madera en el suelo ──
func _handle_overflow(leftover: int) -> void:
	villager._spawn_wood_pile(villager.global_position, leftover)


## ── STORAGE: encontrar almacén más cercano ──
func _find_storage(pos: Vector3):
	var bm = get_bm()
	if not bm or not bm._construction:
		return {}
	return bm._construction.find_nearest_storehouse(pos)


## ── STORAGE: depositar madera en almacén ──
func _deposit_to_storage(storage, amount: int) -> int:
	var s_stored: Dictionary = storage.stored
	var s_max: int = storage.data.get("storage", {}).get("wood", 50)
	var can_fit: int = s_max - s_stored.get("wood", 0)
	var deposit: int = mini(amount, can_fit)
	if deposit > 0:
		s_stored["wood"] = s_stored.get("wood", 0) + deposit
		storage.stored = s_stored
	return deposit
