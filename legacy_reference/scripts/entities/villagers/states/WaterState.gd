class_name WaterState
extends VillagerState

# ══════════════════════════════════════════════════════════════════════════════
# REGLA DE ORO: NUNCA dar recursos magicos (agua, comida, materiales)
# Si no hay fuente de agua, el aldeano SUFRE. El jugador debe construir pozos.
# ══════════════════════════════════════════════════════════════════════════════

enum Phase {FETCHING, CARRYING}
var phase: Phase = Phase.FETCHING
var _timeout: float = 0.0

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

func enter() -> void:
	var dist: float = villager.global_position.distance_to(villager._target_pos)
	# Multiplicador alto (5x) porque los aldeanos no caminan en línea recta
	# (carreteras, terreno, desvíos). Agua a 75m = timeout ~190s real.
	_timeout = maxf(dist / villager.BASE_SPEED * 5.0, 60.0)
	if villager.AI_DEBUG:
		villager._vlog("💧 WaterState ENTER | dist=%.0fm timeout=%.0fs fase=%s" % [
			dist, _timeout, "FETCHING" if phase == Phase.FETCHING else "CARRYING"])

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.FETCHING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				if villager.AI_DEBUG:
					var dist_to_target: float = villager.global_position.distance_to(villager._target_pos)
					villager._vlog("💧 TIMEOUT en FETCHING | dist_restante=%.0fm sed=%.0f → IDLE" % [
						dist_to_target, villager.needs.thirst])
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
					# Beber del lago/rio - NUNCA del oceano (agua salada)
					var near_water: bool = false
					var _fw_method: String = "is_freshwater_at"
					var has_fw: bool = villager._world and villager._world.has_method(_fw_method)
					if has_fw:
						for dx in [-6, -3, 0, 3, 6]:
							for dz_off in [-6, -3, 0, 3, 6]:
								if villager._world.is_freshwater_at(
									villager.global_position.x + dx,
									villager.global_position.z + dz_off):
									near_water = true
									break
							if near_water:
								break
						if not near_water:
							for dx in [-4, -2, 0, 2, 4]:
								for dz_off in [-4, -2, 0, 2, 4]:
									if villager._world.is_freshwater_at(
										villager._target_pos.x + dx,
										villager._target_pos.z + dz_off):
										near_water = true
										break
								if near_water:
									break
					if near_water:
						villager.needs.drink(55.0)
						_source_str = "lago (+55)"
					else:
						# REGLA DE ORO: NO dar recursos magicos
						# Solo cooldown para evitar loop infinito de estados
						# El aldeano sufrira sed hasta que el jugador construya un pozo
						villager._drink_cooldown = 30.0
						villager.state_timer = 5.0
						if villager.AI_DEBUG:
							villager._vlog("Sin agua dulce cerca - cooldown 30s (construye un pozo)")
						return IdleState.new(villager)
				
				if villager.AI_DEBUG and _source_str != "?":
					villager._vlog("💧 Bebio de %s | sed: %.0f -> %.0f" % [_source_str, _thirst_before, villager.needs.thirst])
				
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
								var home_dist: float = villager.global_position.distance_to(villager.home_pos)
								_timeout = maxf(home_dist / villager.BASE_SPEED * 2.0, 15.0)
								villager._target_pos = villager.home_pos
								villager.state = (villager.State.CARRYING_WATER) as Villager3D.State
								return null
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
