class_name ConstructionState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  ConstructionState.gd — Llevar recursos y construir edificios
##  Fase 1: Ir al stockpile/camp → recoger recurso
##  Fase 2: Llevar recurso al sitio de construcción
##  Fase 3: Martillar (si todos los recursos fueron entregados)
##  Máximo 3 trabajadores totales por sitio (haulers + builders)
## ═══════════════════════════════════════════════════════════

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
var _carry_amount: int = 1  # Cuántos del recurso está llevando

const BUILD_TIME_PER_TICK: float = 2.0
const BUILD_PROGRESS_PER_TICK: float = 0.05
const STUCK_CHECK_INTERVAL: float = 10.0
const STUCK_MIN_DISTANCE: float = 1.0
const CARRY_MAX: int = 5  # Recursos por viaje (antes era 1)


func _init(v: Villager3D, site: ConstructionSite = null) -> void:
	super._init(v)
	_site = site
	_bm = get_bm()  # Usar helper centralizado


func enter() -> void:
	if _site == null or _site.is_empty() or not _bm:
		if villager.AI_DEBUG:
			print("[🏗️ %s] enter() → site nulo o sin BM, saliendo" % villager.villager_name)
		_site = null
		villager.state_timer = 0.1
		return
	
	if villager.AI_DEBUG:
		var needed_str: String = str(_site.resources_needed)
		var delivered_str: String = str(_site.resources_delivered)
		var reserved_str: String = str(_site.resources_reserved)
		var haulers_n: int = _site.haulers.size()
		var builders_n: int = _site.builders.size() if _site.has("builders") else 0
		print("[🏗️ %s] enter() → tipo:%s estado:%s need:%s delivered:%s reserved:%s workers:%d/%d(h:%d b:%d)" % [
			villager.villager_name, _site.type, _site.construction_state,
			needed_str, delivered_str, reserved_str,
			haulers_n + builders_n, _site.max_builders, haulers_n, builders_n])
	
	# Si el aldeano YA tiene recurso del sitio en inventario (interrumpido por descanso/etc),
	# ir DIRECTO a entregar sin volver al almacén
	if not villager.inventory.is_empty() and _site_needs_resources():
		var needed: Dictionary = _site.resources_needed
		var delivered: Dictionary = _site.resources_delivered
		var reserved: Dictionary = _site.resources_reserved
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
					if villager.AI_DEBUG:
						print("[🏗️ %s] Re-entry con %d×%s en inv → WALK_TO_SITE" % [
							villager.villager_name, _carry_amount, res])
					return
	
	if _site_needs_resources():
		if not _start_resource_delivery():
			if villager.AI_DEBUG:
				print("[🏗️ %s] No hay recursos para llevar → cooldown" % villager.villager_name)
			villager.state_timer = 5.0
	elif _site_needs_builders():
		phase = Phase.WALK_TO_BUILD
		villager._target_pos = _site.position
		if not _site.has("builders"):
			_site.builders = []
		if villager not in _site.builders:
			_site.builders.append(villager)
		if villager.AI_DEBUG:
			print("[🏗️ %s] → WALK_TO_BUILD (builders:%d/%d)" % [
				villager.villager_name, _site.builders.size(), _site.max_builders])
	else:
		if villager.AI_DEBUG:
			print("[🏗️ %s] Nada que hacer en sitio → idle" % villager.villager_name)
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
	if villager.AI_DEBUG and _site != null and not _site.is_empty():
		print("[🏗️ %s] exit() — phase:%s carrying:%s progress:%.0f%%" % [
			villager.villager_name, Phase.keys()[phase] if phase < Phase.size() else "?",
			_carrying_res if _carrying_res != "" else "nada",
			_site.build_progress * 100.0 if _site.has("build_progress") else 0])
	# Desregistrar como constructor
	if _site != null and not _site.is_empty() and _site.has("builders"):
		var builders: Array = _site.builders
		if villager in builders:
			builders.erase(villager)
	
	# Desregistrar como hauler
	if _bm and _site != null and not _site.is_empty():
		if _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
	
	_abandon_delivery()
	_registered = false


func physics_update(delta: float) -> VillagerState:
	if _site == null or _site.is_empty() or not _bm:
		return IdleState.new(villager)
	
	if _site.construction_state in ["complete", "cancelled"]:
		return IdleState.new(villager)
	
	# Si no tenemos site o _start_resource_delivery falló, salir limpiamente
	if _site == null or _site.is_empty() or (_carrying_res == "" and phase == Phase.WALK_TO_PICKUP):
		return IdleState.new(villager)
	
	# Si el jugador pausó la construcción (max_builders = 0), salir
	if _site.max_builders <= 0:
		return IdleState.new(villager)
	
	# ── Abandonar construcción si es hora de dormir ──
	if villager.is_bed_time():
		var gm_ref = villager._gm
		var current_hour: float = gm_ref.hour if gm_ref else 20.0
		if current_hour >= 22.0 or current_hour < 5.0:
			if villager.AI_DEBUG:
				print("[🏗️ %s] ⏰ Abandono forzado (h:%.0f) carrying:%s" % [
					villager.villager_name, current_hour, _carrying_res])
			_abandon_delivery()
			return IdleState.new(villager)
		elif _carrying_res == "" and phase not in [Phase.WALK_TO_SITE, Phase.DELIVER]:
			if villager.AI_DEBUG:
				print("[🏗️ %s] ⏰ Bed_time, dejando obra (no carga)" % villager.villager_name)
			return IdleState.new(villager)
	
	match phase:
		Phase.WALK_TO_PICKUP:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if not villager._is_resting_in_place:
				_walk_timer += delta
			if _walk_timer >= STUCK_CHECK_INTERVAL:
				_walk_timer = 0.0
				if villager.global_position.distance_to(_last_check_pos) < STUCK_MIN_DISTANCE:
					return IdleState.new(villager) # Atascado
				_last_check_pos = villager.global_position
			if villager._arrived():
				phase = Phase.PICKUP_RESOURCE
				villager._state_time = 0.0
				if villager.AI_DEBUG:
					print("[🏗️ %s] Llegó al almacén → PICKUP %s" % [
						villager.villager_name, _carrying_res])
		
		Phase.PICKUP_RESOURCE:
			villager.velocity = Vector3.ZERO
			var gm = villager._gm
			if gm and _carrying_res != "":
				var available: int = gm.resources.get(_carrying_res, 0)
				if available > 0:
					# Ajustar si hay menos de lo planeado
					var actual: int = mini(_carry_amount, available)
					gm.spend_resource(_carrying_res, actual)
					villager.inventory[_carrying_res] = villager.inventory.get(_carrying_res, 0) + actual
					# Si tomamos menos de lo reservado, liberar la diferencia
					if actual < _carry_amount and _bm.has_method("unreserve_resource"):
						_bm.unreserve_resource(_site, _carrying_res, _carry_amount - actual)
					_carry_amount = actual
					phase = Phase.WALK_TO_SITE
					_picked_up = true
					_walk_timer = 0.0
					villager._state_time = 0.0
					villager._target_pos = _site.position
					if villager.AI_DEBUG:
						print("[🏗️ %s] Recogió %d×%s → WALK_TO_SITE (global:%d restante)" % [
							villager.villager_name, actual, _carrying_res, gm.resources.get(_carrying_res, 0)])
				else:
					if _bm.has_method("unreserve_resource"):
						_bm.unreserve_resource(_site, _carrying_res, _carry_amount)
					_carrying_res = ""
					_carry_amount = 0
					return IdleState.new(villager)
			else:
				return IdleState.new(villager)
		
		Phase.WALK_TO_SITE:
			villager._move_toward_target(delta, villager.BASE_SPEED * 0.85)
			if not villager._is_resting_in_place:
				_walk_timer += delta
			if _walk_timer >= STUCK_CHECK_INTERVAL:
				_walk_timer = 0.0
				if villager.global_position.distance_to(_last_check_pos) < STUCK_MIN_DISTANCE:
					return IdleState.new(villager) # Atascado
				_last_check_pos = villager.global_position
			if villager._arrived():
				phase = Phase.DELIVER
				villager._state_time = 0.0
		
		Phase.DELIVER:
			villager.velocity = Vector3.ZERO
			var current_cs: String = _site.construction_state
			if current_cs in ["complete", "cancelled", "building"]:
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
				if villager.AI_DEBUG:
					var d = _site.resources_delivered
					var n = _site.resources_needed
					print("[🏗️ %s] ✅ Entregó %d×%s → delivered:%s / needed:%s" % [
						villager.villager_name, _carry_amount, _carrying_res, str(d), str(n)])
				var inv_count: int = villager.inventory.get(_carrying_res, 0)
				if inv_count > 0:
					villager.inventory[_carrying_res] = inv_count - _carry_amount
					if villager.inventory[_carrying_res] <= 0:
						villager.inventory.erase(_carrying_res)
			_carrying_res = ""
			_carry_amount = 0			
			# ¿Necesita más recursos?
			if _site_needs_resources():
				if not _start_resource_delivery():
					# No hay recurso disponible — cooldown largo para no reintentar inmediato
					villager.state_timer = 5.0
					return IdleState.new(villager)
				villager._state_time = 0.0
			elif _site_needs_builders():
				phase = Phase.WALK_TO_BUILD
				villager._target_pos = _site.position
				villager._state_time = 0.0
				# Registrar como builder inmediatamente
				if not _site.has("builders"):
					_site.builders = []
				if villager not in _site.builders:
					_site.builders.append(villager)
			else:
				return IdleState.new(villager)
		
		Phase.WALK_TO_BUILD:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				# Ya registrado como builder en enter(), solo verificar que sigue válido
				var builders: Array = _site.builders
				var max_b: int = _site.max_builders
				if villager in builders and builders.size() <= max_b:
					phase = Phase.BUILDING
					villager._state_time = 0.0
					_build_timer = 0.0
				else:
					return IdleState.new(villager)
		
		Phase.BUILDING:
			villager.velocity = Vector3.ZERO
			
			if _site.construction_state != "building":
				if _site.construction_state == "complete":
					return IdleState.new(villager)
				return null
			
			_build_timer += delta
			if _build_timer >= BUILD_TIME_PER_TICK:
				_build_timer = 0.0
				villager._state_time = 0.0
				if _bm.has_method("add_build_progress"):
					_bm.add_build_progress(_site, BUILD_PROGRESS_PER_TICK)
					if villager.AI_DEBUG:
						print("[🏗️ %s] 🔨 +%.0f%% → %.0f%% (builders:%d)" % [
							villager.villager_name, BUILD_PROGRESS_PER_TICK * 100,
							_site.build_progress * 100.0,
							_site.builders.size() if _site.has("builders") else 0])
				
				if _site.build_progress >= 0.99:
					return IdleState.new(villager)
	
	return null


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

## H-09 FIX: Método centralizado para abandonar entrega de recurso
## Usado por: abandono por horario y exit()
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
	if max_b <= 0: return false # Pausado por el jugador
	# Limpieza explícita separada de la lectura
	_cleanup_site_workers(_site, "builders")
	return _site.builders.size() < max_b


## Limpia workers inválidos de una lista del sitio (builders o haulers)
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
	
	if _carrying_res == "" or _carry_amount <= 0:
		if _bm and _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
		_registered = false
		return false
	
	# Reservar N unidades
	if _bm and _bm.has_method("reserve_resource"):
		_bm.reserve_resource(_site, _carrying_res, _carry_amount)
	
	phase = Phase.WALK_TO_PICKUP
	villager._target_pos = _find_nearest_storage(_carrying_res)
	return true


func _find_nearest_storage(res_type: String) -> Vector3:
	"""Encontrar el punto de recogida más cercano al aldeano que tenga el recurso."""
	var best_pos: Vector3 = villager._camp_pos
	var best_dist_sq: float = villager.global_position.distance_squared_to(villager._camp_pos)
	
	if _bm:
		# Usar búsqueda optimizada si está disponible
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
				if d_sq < 225.0:  # ~15m, suficientemente cerca
					break
	return best_pos
