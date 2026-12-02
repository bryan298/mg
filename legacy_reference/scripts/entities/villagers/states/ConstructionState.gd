class_name ConstructionState
extends VillagerState

enum Phase {WALK_TO_PICKUP, PICKUP_RESOURCE, WALK_TO_SITE, DELIVER, WALK_TO_BUILD, BUILDING}
var phase: Phase = Phase.WALK_TO_PICKUP
var _site: ConstructionSite = null
var _carrying_res: String = ""
var _build_timer: float = 0.0
var _walk_timer: float = 0.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _bm: Node = null
var _registered: bool = false
var _picked_up: bool = false
var _carry_amount: int = 1

const BUILD_TIME_PER_TICK: float = 2.0
const BUILD_PROGRESS_PER_TICK: float = 0.05
const STUCK_CHECK_INTERVAL: float = 10.0
const STUCK_MIN_DISTANCE: float = 1.0
## El que camina pero no se acerca (va y viene por la orilla de un lago, contra un
## tronco): si en NO_PROGRESS_CHECKS controles seguidos no se acercó a la meta al menos
## un metro, deja el viaje. El control de arriba solo veía al que estaba quieto.
const NO_PROGRESS_CHECKS: int = 3
var _best_dist: float = INF
var _best_phase: int = -1
var _no_progress: int = 0

## Tres acarreadores que no llegan: la obra se saltea un día y se avisa una vez.
const UNREACHABLE_STRIKES: int = 3
func _mark_unreachable() -> void:
	if _site == null: return
	var n: int = int(_site.get_meta("sin_camino", 0)) + 1
	_site.set_meta("sin_camino", n)
	if n < UNREACHABLE_STRIKES: return
	_site.set_meta("sin_camino", 0)
	var gm = villager._gm
	var day: int = int(gm.day) if gm else 0
	_site.set_meta("sin_camino_hasta", day + 1)
	if not _site.has_meta("sin_camino_avisado") and gm:
		_site.set_meta("sin_camino_avisado", true)
		gm.game_notification.emit("🚧 Nadie llega a la obra de %s: puede estar sin camino o demasiado lejos. Movela o cancelala." % _site.data.get("name", _site.type), "warning")

## true si lleva demasiado sin acercarse a `_target_pos` (se llama en cada control).
func _not_getting_closer() -> bool:
	if _best_phase != phase:
		_best_phase = phase
		_best_dist = INF
		_no_progress = 0
	var d := Vector2(villager.global_position.x, villager.global_position.z).distance_to(
		Vector2(villager._target_pos.x, villager._target_pos.z))
	if d < _best_dist - 1.0:
		_best_dist = d
		_no_progress = 0
		return false
	_no_progress += 1
	return _no_progress >= NO_PROGRESS_CHECKS
const CARRY_MAX: int = 5


func _efficiency_skill() -> String:
	return "builder"

func _clog(msg: String) -> void:
	if not villager.AI_DEBUG: return
	var site_name: String = _site.type if (_site and not _site.is_empty()) else "?"
	var phase_name: String = Phase.keys()[phase] if phase < Phase.size() else "?"
	villager._vlog("🏗️ [%s] %s | fase:%s | lleva:%s×%d" % [
		site_name, msg, phase_name,
		_carrying_res if _carrying_res != "" else "∅", _carry_amount])

func _init(v: Villager3D, site: ConstructionSite = null) -> void:
	super._init(v)
	_site = site
	_bm = get_bm()

func enter() -> void:
	if _site == null or _site.is_empty() or not _bm:
		_clog("❌ ENTER fallido — site=%s bm=%s" % [
			"null" if _site == null else ("empty" if _site.is_empty() else "ok"),
			"null" if not _bm else "ok"])
		_site = null
		villager.state_timer = 0.1
		return
	
	if not villager.inventory.is_empty() and _site_needs_resources():
		var needed: Dictionary = _site.resources_needed
		var delivered: Dictionary = _site.resources_delivered
		var _reserved: Dictionary = _site.resources_reserved
		for res in villager.inventory:
			if res in needed:
				var still_needed: int = needed[res] - delivered.get(res, 0)
				if still_needed > 0:
					_carrying_res = res
					_carry_amount = mini(villager.inventory.get(res, 0), still_needed)
					phase = Phase.WALK_TO_SITE
					villager._target_pos = _site.position
					if _bm and _bm.has_method("register_hauler"):
						_bm.register_hauler(_site, villager)
						_registered = true
					if _bm and _bm.has_method("reserve_resource"):
						_bm.reserve_resource(_site, _carrying_res, _carry_amount)
					_clog("✅ ENTER — ya tengo %s×%d en inv → WALK_TO_SITE" % [_carrying_res, _carry_amount])
					return
	
	if _site_needs_resources():
		if not _start_resource_delivery():
			_clog("⚠️ ENTER — sitio necesita recursos pero no pude iniciar entrega")
			villager.state_timer = 5.0
		else:
			_clog("✅ ENTER — iniciando entrega de %s×%d" % [_carrying_res, _carry_amount])
	elif _site_needs_builders():
		phase = Phase.WALK_TO_BUILD
		villager._target_pos = _site.position
		if not _site.has("builders"):
			_site.builders = []
		if villager not in _site.builders:
			_site.builders.append(villager)
		_clog("✅ ENTER — sitio listo para construir → WALK_TO_BUILD")
	else:
		_clog("⚠️ ENTER — sitio no necesita nada (state=%s)" % _site.construction_state)
		villager.state_timer = 2.0

func get_state_name() -> String:
	match phase:
		Phase.WALK_TO_PICKUP: return "HAULING_TO_SITE"
		Phase.PICKUP_RESOURCE: return "HAULING_TO_SITE"
		Phase.WALK_TO_SITE: return "HAULING_TO_SITE"
		Phase.DELIVER: return "HAULING_TO_SITE"
		Phase.WALK_TO_BUILD: return "CONSTRUCTING"
		Phase.BUILDING: return "CONSTRUCTING"
	return "HAULING_TO_SITE"

func get_state_enum() -> int:
	match phase:
		Phase.WALK_TO_PICKUP: return villager.State.HAULING_TO_SITE
		Phase.PICKUP_RESOURCE: return villager.State.HAULING_TO_SITE
		Phase.WALK_TO_SITE: return villager.State.HAULING_TO_SITE
		Phase.DELIVER: return villager.State.HAULING_TO_SITE
		Phase.WALK_TO_BUILD: return villager.State.CONSTRUCTING
		Phase.BUILDING: return villager.State.CONSTRUCTING
	return villager.State.HAULING_TO_SITE

func exit() -> void:
	_clog("EXIT — fase:%s reg:%s" % [Phase.keys()[phase] if phase < Phase.size() else "?", _registered])
	if _site != null and not _site.is_empty() and _site.has("builders"):
		var builders: Array = _site.builders
		if villager in builders:
			builders.erase(villager)
	
	if _bm and _site != null and not _site.is_empty():
		if _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
	
	_abandon_delivery()
	_registered = false

func physics_update(delta: float) -> VillagerState:
	if _site == null or _site.is_empty() or not _bm:
		_clog("→ IDLE (site null/empty o bm null)")
		return IdleState.new(villager)
	
	if _site.construction_state in ["complete", "cancelled"]:
		_clog("→ IDLE (construction_state=%s)" % _site.construction_state)
		return IdleState.new(villager)
	
	if _site == null or _site.is_empty() or (_carrying_res == "" and phase == Phase.WALK_TO_PICKUP):
		_clog("→ IDLE (sin recurso en fase WALK_TO_PICKUP)")
		return IdleState.new(villager)
	
	if _site.max_builders <= 0:
		_clog("→ IDLE (max_builders=0)")
		return IdleState.new(villager)
	
	if villager.is_bed_time():
		var gm_ref = villager._gm
		var current_hour: float = gm_ref.hour if gm_ref else 20.0
		if current_hour >= 22.0 or current_hour < 5.0:
			_clog("→ IDLE (hora de dormir: %.1f)" % current_hour)
			_abandon_delivery()
			return IdleState.new(villager)
		elif _carrying_res == "" and phase not in [Phase.WALK_TO_SITE, Phase.DELIVER]:
			_clog("→ IDLE (hora de dormir y sin carga)")
			return IdleState.new(villager)
	
	match phase:
		Phase.WALK_TO_PICKUP:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if not villager._is_resting_in_place:
				_walk_timer += delta
			if _walk_timer >= STUCK_CHECK_INTERVAL:
				_walk_timer = 0.0
				if villager.global_position.distance_to(_last_check_pos) < STUCK_MIN_DISTANCE or _not_getting_closer():
					_clog("→ IDLE (stuck en WALK_TO_PICKUP)")
					_abandon_delivery()
					return IdleState.new(villager)
				_last_check_pos = villager.global_position
			if villager._arrived():
				_clog("📍 Llegó a punto de recogida → PICKUP_RESOURCE")
				phase = Phase.PICKUP_RESOURCE
				villager._state_time = 0.0
		Phase.PICKUP_RESOURCE:
			villager.velocity = Vector3.ZERO
			var gm = villager._gm
			if gm and _carrying_res != "":
				var available: int = gm.resources.get(_carrying_res, 0)
				if available > 0:
					var actual: int = mini(_carry_amount, available)
					gm.spend_resource(_carrying_res, actual)
					villager.inventory[_carrying_res] = villager.inventory.get(_carrying_res, 0) + actual
					if actual < _carry_amount and _bm.has_method("unreserve_resource"):
						_bm.unreserve_resource(_site, _carrying_res, _carry_amount - actual)
					_carry_amount = actual
					phase = Phase.WALK_TO_SITE
					_picked_up = true
					_walk_timer = 0.0
					villager._state_time = 0.0
					villager._target_pos = _site.position
					_clog("✅ PICKUP — tomó %s×%d (disponible:%d) → WALK_TO_SITE" % [_carrying_res, actual, available])
				else:
					_clog("❌ PICKUP — sin %s disponible (0/%d) → IDLE" % [_carrying_res, _carry_amount])
					if _bm.has_method("unreserve_resource"):
						_bm.unreserve_resource(_site, _carrying_res, _carry_amount)
					_carrying_res = ""
					_carry_amount = 0
					return IdleState.new(villager)
			else:
				_clog("❌ PICKUP — gm=%s res='%s' → IDLE" % [
					"null" if not gm else "ok", _carrying_res])
				return IdleState.new(villager)
		
		Phase.WALK_TO_SITE:
			villager._move_toward_target(delta, villager.BASE_SPEED * 0.85)
			if not villager._is_resting_in_place:
				_walk_timer += delta
			if _walk_timer >= STUCK_CHECK_INTERVAL:
				_walk_timer = 0.0
				if villager.global_position.distance_to(_last_check_pos) < STUCK_MIN_DISTANCE or _not_getting_closer():
					_clog("→ IDLE (stuck en WALK_TO_SITE)")
					_abandon_delivery()
					_mark_unreachable()
					return IdleState.new(villager)
				_last_check_pos = villager.global_position
			if villager._arrived():
				_clog("📍 Llegó al sitio de construcción → DELIVER")
				phase = Phase.DELIVER
				villager._state_time = 0.0
		
		Phase.DELIVER:
			villager.velocity = Vector3.ZERO
			var current_cs: String = _site.construction_state
			if current_cs in ["complete", "cancelled", "building"]:
				_clog("⚠️ DELIVER — sitio ya en '%s' → devolviendo recursos → IDLE" % current_cs)
				if _carrying_res != "" and _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res, _carry_amount)
				if _carrying_res != "" and villager.inventory.get(_carrying_res, 0) > 0:
					var gm_ref = villager._gm
					if gm_ref:
						gm_ref.add_resource(_carrying_res, villager.inventory[_carrying_res])
					villager.inventory.erase(_carrying_res)
				_carrying_res = ""
				_carry_amount = 0
				return IdleState.new(villager)
			if _carrying_res != "" and _bm.has_method("deliver_resource"):
				_bm.deliver_resource(_site, _carrying_res, _carry_amount)
				if _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res, _carry_amount)
				var inv_count: int = villager.inventory.get(_carrying_res, 0)
				if inv_count > 0:
					villager.inventory[_carrying_res] = inv_count - _carry_amount
					if villager.inventory[_carrying_res] <= 0:
						villager.inventory.erase(_carrying_res)
				_clog("✅ DELIVER — entregó %s×%d al sitio" % [_carrying_res, _carry_amount])
			_carrying_res = ""
			_carry_amount = 0			
			if _site_needs_resources():
				if not _start_resource_delivery():
					_clog("⚠️ DELIVER → no hay más recursos para entregar → IDLE")
					villager.state_timer = 5.0
					return IdleState.new(villager)
				_clog("🔄 DELIVER → más recursos necesarios: %s×%d" % [_carrying_res, _carry_amount])
				villager._state_time = 0.0
			elif _site_needs_builders():
				phase = Phase.WALK_TO_BUILD
				villager._target_pos = _site.position
				villager._state_time = 0.0
				if not _site.has("builders"):
					_site.builders = []
				if villager not in _site.builders:
					_site.builders.append(villager)
				_clog("🔨 DELIVER → todos los recursos listos → WALK_TO_BUILD (prog:%.0f%%)" % [_site.build_progress * 100.0])
			else:
				_clog("⚠️ DELIVER → sitio no necesita nada más → IDLE")
				return IdleState.new(villager)
		
		Phase.WALK_TO_BUILD:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				var builders: Array = _site.builders
				var max_b: int = _site.max_builders
				if villager in builders and builders.size() <= max_b:
					phase = Phase.BUILDING
					villager._state_time = 0.0
					_build_timer = 0.0
					_clog("🔨 Llegó al sitio → BUILDING (builders:%d/%d prog:%.0f%%)" % [
						builders.size(), max_b, _site.build_progress * 100.0])
				else:
					_clog("⚠️ No entra como builder (enLista:%s builders:%d/%d) → IDLE" % [
						villager in builders, builders.size(), max_b])
					return IdleState.new(villager)
		
		Phase.BUILDING:
			villager.velocity = Vector3.ZERO
			
			if _site.construction_state != "building":
				if _site.construction_state == "complete":
					_clog("🏠 ¡Construcción COMPLETADA! → IDLE")
					return IdleState.new(villager)
				return null
			
			_build_timer += delta * get_efficiency()
			if _build_timer >= BUILD_TIME_PER_TICK:
				_build_timer = 0.0
				villager._state_time = 0.0
				if _bm.has_method("add_build_progress"):
					_bm.add_build_progress(_site, BUILD_PROGRESS_PER_TICK)
				# El martillo de la obra (se oye desde donde está el constructor)
				SoundScape.at(villager, "martillo", villager.global_position + Vector3(0, 1.0, 0), -6.0)
				villager.gain_skill_xp("builder", 0.5)
				_clog("🔨 Progreso: %.0f%%" % (_site.build_progress * 100.0))
				if _site.build_progress >= 0.99:
					_clog("🏠 ¡Construcción COMPLETADA (100%%)! → IDLE")
					return IdleState.new(villager)
	
	return null

## PRESERVA inventario — solo resetea estado de acarreo, nunca borra inventory
func _abandon_delivery() -> void:
	if _carrying_res == "": return
	if _bm and _bm.has_method("unreserve_resource"):
		_bm.unreserve_resource(_site, _carrying_res, _carry_amount)
	# PRESERVA: inventario se mantiene intacto para re-entrega posterior
	_carrying_res = ""
	_carry_amount = 0
	_picked_up = false

func _site_needs_resources() -> bool:
	var needed: Dictionary = _site.resources_needed
	var delivered: Dictionary = _site.resources_delivered
	var reserved: Dictionary = _site.resources_reserved
	for res in needed:
		var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still_needed > 0:
			return true
	return false

func _site_needs_builders() -> bool:
	if _site.construction_state != "building":
		return false
	var max_b: int = _site.max_builders
	if max_b <= 0: return false
	_cleanup_site_workers(_site, "builders")
	return _site.builders.size() < max_b

func _cleanup_site_workers(site: ConstructionSite, key: String) -> void:
	var workers: Array = site.builders if key == "builders" else site.haulers
	var valid: Array = []
	for w in workers:
		if is_instance_valid(w) and w.is_alive:
			valid.append(w)
	if key == "builders":
		site.builders = valid
	else:
		site.haulers = valid

func _start_resource_delivery() -> bool:
	_walk_timer = 0.0
	_last_check_pos = villager.global_position
	
	_cleanup_site_workers(_site, "haulers")
	_cleanup_site_workers(_site, "builders")
	
	var max_workers: int = _site.max_builders
	var total_workers: int = _site.haulers.size() + _site.builders.size()
	if total_workers >= max_workers and villager not in _site.haulers:
		_clog("❌ _start_delivery — máx workers alcanzado (%d/%d)" % [total_workers, max_workers])
		return false
	
	if _bm and _bm.has_method("register_hauler"):
		_bm.register_hauler(_site, villager)
		_registered = true
	
	var needed: Dictionary = _site.resources_needed
	var delivered: Dictionary = _site.resources_delivered
	var reserved: Dictionary = _site.resources_reserved
	_carrying_res = ""
	_carry_amount = 0
	
	for res in needed:
		var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still_needed > 0:
			var gm = villager._gm
			var available: int = gm.resources.get(res, 0) if gm else 0
			if available > 0:
				_carrying_res = res
				_carry_amount = mini(mini(still_needed, available), CARRY_MAX)
				break
			else:
				_clog("⚠️ _start_delivery — necesita %s×%d pero hay 0 disponible" % [res, still_needed])
	
	if _carrying_res == "" or _carry_amount <= 0:
		if _bm and _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
		_registered = false
		_clog("❌ _start_delivery — no encontró recursos para llevar")
		return false
	
	if _bm and _bm.has_method("reserve_resource"):
		_bm.reserve_resource(_site, _carrying_res, _carry_amount)
	
	phase = Phase.WALK_TO_PICKUP
	villager._target_pos = _find_nearest_storage(_carrying_res)
	_clog("✅ _start_delivery — %s×%d → WALK_TO_PICKUP" % [_carrying_res, _carry_amount])
	return true

func _find_nearest_storage(res_type: String) -> Vector3:
	"""Encontrar el punto de recogida más cercano al aldeano que tenga el recurso."""
	var best_pos: Vector3 = villager._camp_pos
	var best_dist_sq: float = villager.global_position.distance_squared_to(villager._camp_pos)
	
	if _bm:
		var storage_buildings: Array = []
		if _bm.has_method("get_buildings_of_type"):
			storage_buildings.append_array(_bm.get_buildings_of_type("camp"))
			storage_buildings.append_array(_bm.get_buildings_of_type("storehouse"))
			storage_buildings.append_array(_bm.get_buildings_of_type("granary"))
		else:
			for b in _bm.placed_buildings:
				if b.type in ["camp", "storehouse", "granary"]:
					storage_buildings.append(b)
		
		for b in storage_buildings:
			var stored: Dictionary = b.stored
			if stored.get(res_type, 0) <= 0: continue
			
			var pos: Vector3 = b.position
			var d_sq: float = villager.global_position.distance_squared_to(pos)
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_pos = pos
				if d_sq < 225.0:
					break
	return best_pos
