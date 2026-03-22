class_name WaterState
extends VillagerState
## Encapsula FETCHING_WATER y CARRYING_WATER
## fase CARRYING ahora implementada — lleva agua a casa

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
				if villager.AI_DEBUG:
					print("[💧 %s] FETCH timeout (T:%.0f) → IDLE" % [
						villager.villager_name, villager.needs.thirst])
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				var _gm = villager._gm
				var drank_from_home: bool = false
				var drank_from_well: bool = false
				var at_home: bool = false
				var home_stored: Dictionary = {}
				
				# Cachear el stored de casa UNA sola vez (H-02 DRY)
				if villager.home_ref != null:
					home_stored = villager.home_ref.stored
				
				# Primero: intentar beber del stored de casa
				if villager.home_ref != null:
					var dist = villager.global_position.distance_to(villager.home_ref.position)
					if dist < 5.0: # Está en casa
						at_home = true
						if home_stored.get("water", 0) > 0:
							home_stored["water"] = home_stored.get("water", 0) - 1
							drank_from_home = true
				
				# Si no bebió de casa, verificar si EXISTE un pozo activo
				if not drank_from_home and not at_home:
					var bm_ref = get_bm()
					if bm_ref and bm_ref.has_method("has_well") and bm_ref.has_well():
						drank_from_well = true
				
				# Hidratación según fuente: casa > pozo > río
				var thirst_before: float = villager.needs.thirst
				var source_str: String = "?"
				if drank_from_home:
					villager.needs.drink(95.0)  # Agua de casa: máxima calidad (almacenada y limpia)
					source_str = "casa (water stored)"
				elif drank_from_well:
					villager.needs.drink(70.0)  # Agua de pozo: buena calidad (fresca)
					source_str = "pozo (+70)"
				else:
					villager.needs.drink(55.0)  # Río/arroyo: agua natural sin tratar
					source_str = "río (+55)"
				
				if villager.AI_DEBUG:
					print("[💧 %s] Bebió de %s — T:%.0f→%.0f (at_home=%s)" % [
						villager.villager_name, source_str,
						thirst_before, villager.needs.thirst,
						"sí" if at_home else "no"])
				
				# Solo llevar agua a casa si:
				# 1. NO está en casa (fue a río o pozo)
				# 2. Tiene casa con stored
				# 3. Hay espacio para agua
				if not at_home and villager.home_ref != null:
					var home_type: String = villager.home_ref.type
					if home_type in ["hut", "house", "stone_house"]:
						# Solo llevar agua a casa si hay un POZO construido
						var bm_carry = get_bm()
						var has_well: bool = bm_carry and bm_carry.has_method("has_well") and bm_carry.has_well()
						if has_well:
							var storage_cap: Dictionary = villager.home_ref.data.get("storage", {})
							var max_water: int = storage_cap.get("water", 10)
							if home_stored.get("water", 0) < max_water:
								if villager.AI_DEBUG:
									print("[💧 %s] Lleva agua a casa (stored: %d/%d)" % [
										villager.villager_name, home_stored.get("water", 0), max_water])
								phase = Phase.CARRYING
								_timeout = 15.0
								villager._target_pos = villager.home_pos
								villager.state = villager.State.CARRYING_WATER
								return null
							else:
								if villager.AI_DEBUG:
									print("[💧 %s] Casa LLENA de agua (%d/%d) → no lleva" % [
										villager.villager_name, home_stored.get("water", 0), max_water])
				elif not at_home and villager.home_ref == null:
					if villager.AI_DEBUG:
						print("[💧 %s] Sin casa → no lleva agua (T:%.0f)" % [
							villager.villager_name, villager.needs.thirst])
				
				villager.state_timer = 1.0
				return IdleState.new(villager)
		
		Phase.CARRYING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				if villager.AI_DEBUG:
					print("[💧 %s] CARRY timeout → IDLE (T:%.0f)" % [
						villager.villager_name, villager.needs.thirst])
				villager.state_timer = 2.0
				return IdleState.new(villager)
			if villager._arrived():
				# Depositar 1 agua en el stored de casa
				if villager.home_ref != null:
					var bm = get_bm()
					if bm:
						bm.add_stored_resource(villager.home_ref, "water", 1)
						if villager.AI_DEBUG:
							print("[💧 %s] Depositó 1 agua en casa (total: %d)" % [
								villager.villager_name, villager.home_ref.stored.get("water", 0)])
				villager.state_timer = 1.0
				return IdleState.new(villager)
	
	return null
