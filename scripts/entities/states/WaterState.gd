class_name WaterState
extends VillagerState
## Encapsula FETCHING_WATER y CARRYING_WATER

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
		Phase.FETCHING: return 16 # State.FETCHING_WATER
		Phase.CARRYING: return 17 # State.CARRYING_WATER
	return 16

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.FETCHING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				# Bug #47 fix: consumir recurso global water si disponible
				var gm = villager._gm
				var drank_from_home: bool = false
				
				# Primero: intentar beber de la pantry de casa
				if not villager.home_ref.is_empty() and villager.home_ref.has("pantry"):
					var dist = villager.global_position.distance_to(villager.home_ref.get("position", Vector3.ZERO))
					if dist < 5.0: # Está en casa
						var pantry = villager.home_ref["pantry"]
						if pantry.get("water", 0) > 0:
							pantry["water"] -= 1
							drank_from_home = true
				
				# Si no bebió de casa, intentar consumir del recurso global (pozo)
				if not drank_from_home and gm:
					if gm.resources.get("water", 0) > 0:
						gm.spend_resource("water", 1)
						drank_from_home = true
				
				# Bug #87 fix: hidratación depende de si realmente consiguió agua
				if drank_from_home:
					villager.needs.drink(50.0) # Agua real: hidratación completa
				else:
					villager.needs.drink(15.0) # Sin fuente: beber de arroyo natural (poco)
				villager.state_timer = 1.0
				return IdleState.new(villager)
	
	return null
