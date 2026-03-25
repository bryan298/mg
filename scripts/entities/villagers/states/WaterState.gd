class_name WaterState
extends VillagerState

enum Phase {FETCHING, CARRYING}
var phase: Phase = Phase.FETCHING
var _timeout: float = 30.0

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
				var home_stored: Dictionary = {}
				
				if villager.home_ref != null:
					home_stored = villager.home_ref.stored
				
				if villager.home_ref != null:
					var dist = villager.global_position.distance_to(villager.home_ref.position)
					if dist < 5.0:
						at_home = true
						if home_stored.get("water", 0) > 0:
							home_stored["water"] = home_stored.get("water", 0) - 1
							drank_from_home = true
				
				if not drank_from_home and not at_home:
					var bm_ref = get_bm()
					if bm_ref and bm_ref.has_method("has_well") and bm_ref.has_well():
						drank_from_well = true
				
				var _thirst_before: float = villager.needs.thirst
				var _source_str: String = "?"
				if drank_from_home:
					villager.needs.drink(95.0)
					_source_str = "casa (water stored)"
				elif drank_from_well:
					villager.needs.drink(70.0)
					_source_str = "pozo (+70)"
				else:
					villager.needs.drink(55.0)
					_source_str = "río (+55)"
				
				if not at_home and villager.home_ref != null:
					var home_type: String = villager.home_ref.type
					if home_type in ["hut", "house", "stone_house"]:
						var bm_carry = get_bm()
						var has_well: bool = bm_carry and bm_carry.has_method("has_well") and bm_carry.has_well()
						if has_well:
							var storage_cap: Dictionary = villager.home_ref.data.get("storage", {})
							var max_water: int = storage_cap.get("water", 10)
							if home_stored.get("water", 0) < max_water:
								phase = Phase.CARRYING
								_timeout = 15.0
								villager._target_pos = villager.home_pos
								villager.state = villager.State.CARRYING_WATER
								return null
							else:
								pass
				elif not at_home and villager.home_ref == null:
					pass
				villager.state_timer = 1.0
				return IdleState.new(villager)
		
		Phase.CARRYING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				if villager.home_ref != null:
					var bm = get_bm()
					if bm:
						bm.add_stored_resource(villager.home_ref, "water", 1)
				villager.state_timer = 1.0
				return IdleState.new(villager)
	
	return null
