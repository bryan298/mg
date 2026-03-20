class_name GatheringState
extends VillagerState
## Encapsula GATHERING_WALK, GATHERING_PICKUP, GATHERING_RETURN

enum Phase {WALK, PICKUP, RETURN}
var phase: Phase = Phase.WALK
var _walk_timer: float = 0.0
const WALK_TIMEOUT: float = 30.0 # Máx 30s caminando antes de cancelar

func get_state_name() -> String:
	match phase:
		Phase.WALK: return "GATHERING_WALK"
		Phase.PICKUP: return "GATHERING_PICKUP"
		Phase.RETURN: return "GATHERING_RETURN"
	return "GATHERING"

func get_state_enum() -> int:
	match phase:
		Phase.WALK: return villager.State.GATHERING_WALK
		Phase.PICKUP: return villager.State.GATHERING_PICKUP
		Phase.RETURN: return villager.State.GATHERING_RETURN
	return villager.State.GATHERING_WALK
func is_schedule_protected() -> bool: return false
func needs_road_routing() -> bool: return phase in [Phase.WALK, Phase.RETURN]


func exit() -> void:
	# Liberar reserva de pila al salir del estado
	if villager._work:
		villager._work.unreserve_pile()


func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.WALK:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			if _walk_timer > WALK_TIMEOUT:
				villager.state_timer = 0.5
				return IdleState.new(villager)
			
			if villager._arrived():
				if villager._has_ground_resources_nearby():
					phase = Phase.PICKUP
					villager.state = villager.State.GATHERING_PICKUP
					villager.state_timer = 1.5
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.PICKUP:
			villager.velocity = Vector3.ZERO
			if villager.state_timer <= 0.0:
				# Liberar reserva antes de recoger (la pila dejará de existir)
				if villager._work:
					villager._work.unreserve_pile()
				villager._pickup_ground_resources()
				if villager._has_inventory():
					villager._target_pos = _find_deposit_target()
					_walk_timer = 0.0 # Resetear timer para RETURN
					phase = Phase.RETURN
					villager.state = villager.State.GATHERING_RETURN
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.RETURN:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			if _walk_timer > WALK_TIMEOUT:
				# Forzar depósito si lleva mucho tiempo caminando
				villager.state_timer = 0.5
				return DepositingState.new(villager)
			if villager._arrived():
				villager.state_timer = 1.6
				return DepositingState.new(villager)
	
	return null


func _find_deposit_target() -> Vector3:
	"""Encontrar el edificio más cercano con espacio para el recurso que lleva."""
	var bm = get_bm()  # H-04: usar helper centralizado en vez de villager._bm
	if not bm: return villager._camp_pos
	
	# ResourceManager es _res dentro de GameManager (no está en Services)
	var gm = villager._gm
	if not gm: return villager._camp_pos
	# acceder a ResourceManager de forma más robusta
	var rm = null
	if gm.has_method("get_resource_manager"):
		rm = gm.get_resource_manager()
	elif "_res" in gm and gm._res != null:
		rm = gm._res  # Fallback: acceso directo (temporal hasta agregar getter)
	if not rm: return villager._camp_pos
	
	# Determinar qué tipo de recurso lleva
	var carry_type: String = ""
	for key in villager.inventory:
		if villager.inventory[key] > 0:
			carry_type = key
			break
	if carry_type == "": return villager._camp_pos
	
	var best_pos: Vector3 = villager._camp_pos
	var best_dist_sq: float = INF  # usar distancia al cuadrado (evita sqrt)
	
	for b in bm.placed_buildings:
		if not rm._building_accepts(b, carry_type): continue
		
		# Verificar que tiene espacio
		var cap: int = rm._get_building_cap(b, carry_type)
		var current: int
		if gm and carry_type in gm.FOOD_TYPES:
			current = rm._get_building_food_total(b)
		else:
			current = b.stored.get(carry_type, 0)
		if current >= cap: continue  # Lleno, skip
		
		var b_pos: Vector3 = b.position
		var dist_sq: float = villager.global_position.distance_squared_to(b_pos)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_pos = b_pos
			# si ya encontramos uno muy cerca, no buscar más
			if dist_sq < 100.0:  # ~10m
				break
	
	return best_pos
