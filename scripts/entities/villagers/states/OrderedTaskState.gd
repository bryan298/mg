class_name OrderedTaskState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  OrderedTaskState.gd — Estado para tareas ordenadas manualmente (RTS)
##  Fases: WALK → DO_ACTION → CARRY → DONE
##  Solo produce 1 recurso máximo por orden
## ═══════════════════════════════════════════════════════════

enum Phase { WALK_TO_TARGET, DO_ACTION, CARRY_TO_CAMP, DONE }

var _phase: Phase = Phase.WALK_TO_TARGET
var _order_type: String = "move"  # "move", "chop", "mine", "gather"
var _order_data: Dictionary = {}
var _action_timer: float = 0.0
var _resource_carried: String = ""
var _resource_amount: int = 0

# Tiempos de acción (en segundos de juego)
const CHOP_TIME: float = 4.0
const MINE_TIME: float = 5.0
const GATHER_TIME: float = 3.0


func _init(v: Villager3D, order_type: String = "move", order_data: Dictionary = {}) -> void:
	super._init(v)
	_order_type = order_type
	_order_data = order_data


func get_state_name() -> String:
	match _order_type:
		"chop": return "LUMBERJACK_WALK" if _phase == Phase.WALK_TO_TARGET else "LUMBERJACK_CHOP"
		"mine": return "MINER_WALK" if _phase == Phase.WALK_TO_TARGET else "MINER_MINE"
		"gather": return "FORAGER_WALK" if _phase == Phase.WALK_TO_TARGET else "FORAGER_GATHER"
		_: return "WANDERING"


func get_state_enum() -> int:
	match _order_type:
		"chop":
			if _phase == Phase.WALK_TO_TARGET: return villager.State.LUMBERJACK_WALK
			elif _phase == Phase.DO_ACTION: return villager.State.LUMBERJACK_CHOP
			elif _phase == Phase.CARRY_TO_CAMP: return villager.State.LUMBERJACK_RETURN
		"mine":
			if _phase == Phase.WALK_TO_TARGET: return villager.State.MINER_WALK
			elif _phase == Phase.DO_ACTION: return villager.State.MINER_MINE
			elif _phase == Phase.CARRY_TO_CAMP: return villager.State.MINER_RETURN
		"gather":
			if _phase == Phase.WALK_TO_TARGET: return villager.State.FORAGER_WALK
			elif _phase == Phase.DO_ACTION: return villager.State.FORAGER_GATHER
			elif _phase == Phase.CARRY_TO_CAMP: return villager.State.FORAGER_RETURN
	return villager.State.WANDERING


func enter() -> void:
	_phase = Phase.WALK_TO_TARGET
	var target_pos: Vector3 = _order_data.get("position", villager._camp_pos)  # safe access
	villager._target_pos = target_pos
	
	# Si la orden es solo "mover", ir directo
	if _order_type == "move":
		_phase = Phase.WALK_TO_TARGET


func exit() -> void:
	# M-12: Liberar reservas al salir del estado para evitar bloqueos permanentes
	var _v = villager
	match _order_type:
		"chop":
			var tree_idx: int = _order_data.get("tree_index", -1)
			if tree_idx >= 0:
				var tm = _v._tm
				if tm:
					if tm.has_method("unreserve_tree"):
						tm.unreserve_tree(tree_idx)
					elif tm.has_method("release_tree"):
						tm.release_tree(tree_idx)
		"mine":
			var deposit_idx: int = _order_data.get("deposit_index", -1)
			if deposit_idx >= 0:
				var rm = _v._rm
				if rm and rm.has_method("unreserve_deposit"):
					rm.unreserve_deposit(deposit_idx)


func physics_update(delta: float) -> VillagerState:
	var v = villager
	
	match _phase:
		Phase.WALK_TO_TARGET:
			v._move_toward_target(delta, v.BASE_SPEED * v.needs.get_speed_multiplier())
			
			if v._arrived():
				if _order_type == "move":
					# Solo mover → terminado
					return IdleState.new(v)
				else:
					# Llegó al recurso → iniciar acción
					_phase = Phase.DO_ACTION
					_action_timer = _get_action_time()
					v.velocity = Vector3.ZERO
					v.state = get_state_enum()
		
		Phase.DO_ACTION:
			v.velocity = Vector3.ZERO
			_action_timer -= delta
			
			if _action_timer <= 0.0:
				# Acción completada → recoger recurso
				_collect_resource()
				
				if _resource_amount > 0:
					# Llevar al campamento
					_phase = Phase.CARRY_TO_CAMP
					v._target_pos = v._camp_pos
					v.state = get_state_enum()
				else:
					# No pudo recolectar nada
					return IdleState.new(v)
		
		Phase.CARRY_TO_CAMP:
			v._move_toward_target(delta, v.BASE_SPEED * v.needs.get_speed_multiplier())
			
			if v._arrived():
				# Depositar recurso
				_deposit_resource()
				return IdleState.new(v)
		
		Phase.DONE:
			return IdleState.new(v)
	
	return null


func _get_action_time() -> float:
	match _order_type:
		"chop": return CHOP_TIME
		"mine": return MINE_TIME
		"gather": return GATHER_TIME
	return 2.0


func _collect_resource() -> void:
	var v = villager
	
	match _order_type:
		"chop":
			var tree_idx: int = _order_data.get("tree_index", -1)
			# usar cache del villager en vez de get_node_or_null
			var tm = v._tm
			if tm and tree_idx >= 0 and tm.is_harvestable(tree_idx):
				tm.harvest_tree(tree_idx)
				_resource_carried = "wood"
				_resource_amount = 1  # Solo 1 por orden
		
		"mine":
			var deposit_idx: int = _order_data.get("deposit_index", -1)
			# usar cache del villager
			var rm = v._rm
			if rm and rm.has_method("mine_deposit") and deposit_idx >= 0:
				var result: Dictionary = rm.mine_deposit(deposit_idx, 1)
				if result.get("amount", 0) > 0:
					_resource_carried = result.get("type", "stone")
					_resource_amount = 1
		
		"gather":
			var patch_idx: int = _order_data.get("patch_index", -1)
			# usar cache del villager
			var bpm = v._bpm
			if bpm and bpm.has_method("harvest_berries") and patch_idx >= 0:
				var harvested: int = bpm.harvest_berries(patch_idx, 1)
				if harvested > 0:
					_resource_carried = "berries"
					_resource_amount = 1


func _deposit_resource() -> void:
	if _resource_amount <= 0: return
	var v = villager
	
	# usar constante centralizada en vez de lista duplicada
	if _resource_carried in ResourceManager.FOOD_TYPES:
		var svc = v.get_node_or_null("/root/Services")
		var fm = svc.food_manager if svc else null
		if fm and fm.has_method("add_food_to_village"):
			fm.add_food_to_village(_resource_carried, _resource_amount)
		else:
			var gm = v._gm
			if gm: gm.add_resource(_resource_carried, _resource_amount)
	else:
		var gm = v._gm
		if gm: gm.add_resource(_resource_carried, _resource_amount)
	
	if OS.is_debug_build():
		print("[Orden] %s depositó %d %s en el campamento" % [
			v.villager_name, _resource_amount, _resource_carried])
	
	_resource_amount = 0
