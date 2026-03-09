class_name LumberjackState
extends VillagerState
## Encapsula LUMBERJACK_SEARCH, LUMBERJACK_WALK, LUMBERJACK_CHOP, LUMBERJACK_RETURN

enum Phase { SEARCH, WALK, CHOP, RETURN }
var phase: Phase = Phase.SEARCH
var _walk_timer: float = 0.0
const WALK_TIMEOUT: float = 30.0  # Máx 30s caminando antes de cancelar

func get_state_name() -> String:
	match phase:
		Phase.SEARCH: return "LUMBERJACK_SEARCH"
		Phase.WALK: return "LUMBERJACK_WALK"
		Phase.CHOP: return "LUMBERJACK_CHOP"
		Phase.RETURN: return "LUMBERJACK_RETURN"
	return "LUMBERJACK"

func exit() -> void:
	# Si somos interrumpidos (ej: lobo, hambre) y teníamos un árbol reservado, lo liberamos
	if villager._target_tree_idx >= 0:
		var tm = villager._tm
		if tm and tm.has_method("unreserve_tree"):
			tm.unreserve_tree(villager._target_tree_idx)
		villager._target_tree_idx = -1

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.SEARCH:
			villager._find_tree_to_chop()
			# _find_tree_to_chop cambia el state del enum antiguo
			# Necesitamos transicionar a WALK si encontró árbol
			if villager._target_tree_idx >= 0:
				phase = Phase.WALK
				_walk_timer = 0.0
			else:
				villager.state_timer = 1.0
				return IdleState.new(villager)
		
		Phase.WALK:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			# Timeout: si camina demasiado tiempo, cancelar
			if _walk_timer > WALK_TIMEOUT:
				villager._target_tree_idx = -1
				villager.state_timer = 1.0
				return IdleState.new(villager)
			# Validar que el árbol sigue vivo
			var tm = villager._tm
			if tm and villager._target_tree_idx >= 0:
				if not tm.is_harvestable(villager._target_tree_idx):
					villager._target_tree_idx = -1
					phase = Phase.SEARCH
					return null
			if villager._arrived():
				villager._chop_timer = 0.0
				phase = Phase.CHOP
		
		Phase.CHOP:
			villager.velocity = Vector3.ZERO
			villager._chop_timer += delta
			if villager._chop_timer >= villager.CHOP_DURATION:
				villager._fell_tree()
				# _fell_tree puede cambiar a LUMBERJACK_RETURN o LUMBERJACK_SEARCH
				# Revisamos si hay inventario para retornar
				if villager._has_inventory():
					villager._target_pos = villager._camp_pos
					phase = Phase.RETURN
				elif villager.job == "lumberjack":
					phase = Phase.SEARCH
				else:
					villager.state_timer = 1.0
					return IdleState.new(villager)
		
		Phase.RETURN:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				villager.state_timer = 1.6
				return DepositingState.new(villager)
	
	return null
