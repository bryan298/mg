class_name WaterState
extends VillagerState
## Encapsula FETCHING_WATER y CARRYING_WATER
## fase CARRYING ahora implementada — lleva agua a casa

enum Phase {FETCHING, CARRYING}
var phase: Phase = Phase.FETCHING
var _timeout: float = 15.0

func get_state_name() -> String:
	match phase:
		Phase.FETCHING: return "FETCHING_WATER"
		Phase.CARRYING: return "CARRYING_WATER"
	return "WATER"

func get_state_enum() -> int:
	match phase:
		Phase.FETCHING: return villager.State.FETCHING_WATER
		Phase.CARRYING: return villager.State.CARRYING_WATER
	return villager.State.FETCHING_WATER
func needs_road_routing() -> bool: return phase == Phase.FETCHING

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.FETCHING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				var _gm = villager._gm
				var drank_from_home: bool = false
				var drank_from_well: bool = false
				var at_home: bool = false
				var home_pantry: Dictionary = {}
				
				# Cachear la pantry de casa UNA sola vez (H-02 DRY)
				if villager.home_ref != null:
					home_pantry = villager.home_ref.pantry
				
				# Primero: intentar beber de la pantry de casa
				if villager.home_ref != null:
					var dist = villager.global_position.distance_to(villager.home_ref.position)
					if dist < 5.0: # Está en casa
						at_home = true
						if home_pantry.get("water", 0) > 0:
							var bm = get_bm()
							if bm and bm.has_method("consume_pantry_resource"):
								bm.consume_pantry_resource(villager.home_ref, "water", 1)
							else:
								home_pantry["water"] -= 1
							drank_from_home = true
				
				# Si no bebió de casa, verificar si EXISTE un pozo activo
				if not drank_from_home and not at_home:
					var bm_ref = get_bm()
					if bm_ref and bm_ref.has_method("has_well") and bm_ref.has_well():
						drank_from_well = true
				
				# Hidratación según fuente: casa > pozo > río
				if drank_from_home:
					villager.needs.drink(60.0)  # Agua de casa: máxima hidratación
				elif drank_from_well:
					villager.needs.drink(45.0)  # Agua de pozo: buena hidratación
				else:
					villager.needs.drink(30.0)  # Río/arroyo: hidratación básica
				
				# Solo llevar agua a casa si:
				# 1. NO está en casa (fue a río o pozo)
				# 2. Tiene casa con pantry
				# 3. Hay espacio para agua
				if not at_home and villager.home_ref != null:
					var home_type: String = villager.home_ref.type
					if home_type in ["hut", "house", "stone_house"]:
						var storage_cap: Dictionary = villager.home_ref.data.get("storage", {})
						var max_water: int = storage_cap.get("water", 10)
						if home_pantry.get("water", 0) < max_water:
							phase = Phase.CARRYING
							_timeout = 15.0
							villager._target_pos = villager.home_pos
							villager.state = villager.State.CARRYING_WATER
							return null
				
				villager.state_timer = 1.0
				return IdleState.new(villager)
		
		Phase.CARRYING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				# Depositar 1 agua en la pantry de casa (no 2 — la trajo del río/pozo)
				if villager.home_ref != null:
					var bm = get_bm()  # usar helper centralizado
					if bm and bm.has_method("add_pantry_resource"):
						bm.add_pantry_resource(villager.home_ref, "water", 1)
					else:
						var pantry = villager.home_ref.pantry
						pantry["water"] = pantry.get("water", 0) + 1
				villager.state_timer = 1.0
				return IdleState.new(villager)
	
	return null
