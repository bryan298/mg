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
var _site: Dictionary = {}
var _carrying_res: String = ""
var _build_timer: float = 0.0
var _walk_timer: float = 0.0
var _last_check_pos: Vector3 = Vector3.ZERO
var _bm: Node = null
var _registered: bool = false # Si ya se registró como hauler

const BUILD_TIME_PER_TICK: float = 2.0
const BUILD_PROGRESS_PER_TICK: float = 0.05
const STUCK_CHECK_INTERVAL: float = 10.0 # Cada 10s verificar si se mueve
const STUCK_MIN_DISTANCE: float = 1.0 # Debe moverse al menos 1u en ese tiempo


func _init(v: Villager3D, site: Dictionary = {}) -> void:
	super._init(v)
	_site = site
	_bm = (v.get_node_or_null("/root/Services").building_manager if v.get_node_or_null("/root/Services") else v.get_node_or_null("/root/Main/BuildingManager"))


func enter() -> void:
	if _site.is_empty() or not _bm:
		# VAL-5 fix: no dejar en limbo — forzar salida rápida via state_timer
		_site = {}
		villager.state_timer = 0.1  # physics_update retornará IdleState en el próximo frame
		return
	
	if _site_needs_resources():
		if not _start_resource_delivery():
			# No hay recurso — cooldown y salir
			villager.state_timer = 5.0
			# NO blanquear _site aquí — exit() necesita la referencia para limpiar hauler
	elif _site_needs_builders():
		phase = Phase.WALK_TO_BUILD
		villager._target_pos = _site["position"]
	else:
		# No hay nada que hacer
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
	# Desregistrar como constructor
	if not _site.is_empty() and _site.has("builders"):
		var builders: Array = _site["builders"]
		if villager in builders:
			builders.erase(villager)
	
	# Desregistrar como hauler y liberar reserva si llevaba algo
	if _bm and not _site.is_empty():
		if _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
		# Si estaba cargando un recurso que no entregó, liberar reserva
		if _carrying_res != "":
			if phase in [Phase.WALK_TO_PICKUP, Phase.PICKUP_RESOURCE]:
				# Aún no recogió del stockpile — solo liberar reserva
				if _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res)
			elif phase in [Phase.WALK_TO_SITE, Phase.DELIVER]:
				# Ya recogió del stockpile pero no entregó — devolver recurso
				if _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res)
				var gm = villager._gm
				if gm:
					gm.add_resource(_carrying_res, 1)
	# Bug #77 fix: limpiar estado interno para evitar datos residuales
	if _carrying_res != "" and villager.inventory.has(_carrying_res):
		villager.inventory.erase(_carrying_res)
	_carrying_res = ""
	_registered = false


func physics_update(delta: float) -> VillagerState:
	if _site.is_empty() or not _bm:
		return IdleState.new(villager)
	
	if _site.get("construction_state", "") in ["complete", "cancelled"]:
		return IdleState.new(villager)
	
	# Si no tenemos site o _start_resource_delivery falló, salir limpiamente
	if _site.is_empty() or (_carrying_res == "" and phase == Phase.WALK_TO_PICKUP):
		return IdleState.new(villager)
	
	# Si el jugador pausó la construcción (max_builders = 0), salir
	if _site.get("max_builders", 3) <= 0:
		return IdleState.new(villager)
	
	# ── Abandonar construcción si es hora de dormir ──
	# Solo abandonar si NO está cargando material (si carga, que entregue primero)
	# PERO si ya es muy tarde (>= 22h), abandonar SIN IMPORTAR qué
	if villager.is_bed_time():
		var gm_ref = villager._gm
		var current_hour: float = gm_ref.hour if gm_ref else 20.0
		# Después de las 22:00 → abandono forzado (soltar material si tiene)
		if current_hour >= 22.0 or current_hour < 5.0:
			if _carrying_res != "":
				# Devolver recurso reservado al pool
				if gm_ref:
					gm_ref.add_resource(_carrying_res, 1)
				_carrying_res = ""
			return IdleState.new(villager)
		# Antes de las 22:00 → solo abandonar si no está entregando
		elif _carrying_res == "" and phase not in [Phase.WALK_TO_SITE, Phase.DELIVER]:
			return IdleState.new(villager)
	
	match phase:
		Phase.WALK_TO_PICKUP:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			if _walk_timer >= STUCK_CHECK_INTERVAL:
				_walk_timer = 0.0
				if villager.global_position.distance_to(_last_check_pos) < STUCK_MIN_DISTANCE:
					return IdleState.new(villager) # Atascado
				_last_check_pos = villager.global_position
			if villager._arrived():
				phase = Phase.PICKUP_RESOURCE
				villager._state_time = 0.0
		
		Phase.PICKUP_RESOURCE:
			villager.velocity = Vector3.ZERO
			var gm = villager._gm
			if gm and _carrying_res != "":
				if gm.resources.get(_carrying_res, 0) > 0:
					gm.spend_resource(_carrying_res, 1)
					villager.inventory[_carrying_res] = villager.inventory.get(_carrying_res, 0) + 1
					phase = Phase.WALK_TO_SITE
					_walk_timer = 0.0
					villager._state_time = 0.0
					villager._target_pos = _site["position"]
				else:
					# No hay recurso, liberar reserva y volver a idle
					if _bm.has_method("unreserve_resource"):
						_bm.unreserve_resource(_site, _carrying_res)
					_carrying_res = ""
					return IdleState.new(villager)
			else:
				return IdleState.new(villager)
		
		Phase.WALK_TO_SITE:
			villager._move_toward_target(delta, villager.BASE_SPEED * 0.85)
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
			# BUG-M9 fix: verificar que la construcción aún necesita entregas
			var current_cs: String = _site.get("construction_state", "")
			if current_cs in ["complete", "cancelled", "building"]:
				# Ya no necesita más recursos — limpiar y salir
				if _carrying_res != "" and _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res)
				# Devolver recurso al pool global
				if _carrying_res != "" and villager.inventory.get(_carrying_res, 0) > 0:
					var gm_ref = villager._gm
					if gm_ref:
						gm_ref.add_resource(_carrying_res, 1)
					villager.inventory.erase(_carrying_res)
				_carrying_res = ""
				return IdleState.new(villager)
			if _carrying_res != "" and _bm.has_method("deliver_resource"):
				_bm.deliver_resource(_site, _carrying_res, 1)
				# Liberar reserva porque ya se "entregó"
				if _bm.has_method("unreserve_resource"):
					_bm.unreserve_resource(_site, _carrying_res)
				# Limpiar inventario visual
				if villager.inventory.get(_carrying_res, 0) > 0:
					villager.inventory[_carrying_res] -= 1
					if villager.inventory[_carrying_res] <= 0:
						villager.inventory.erase(_carrying_res)
			_carrying_res = ""
			
			# ¿Necesita más recursos?
			if _site_needs_resources():
				if not _start_resource_delivery():
					# No hay recurso disponible — cooldown largo para no reintentar inmediato
					villager.state_timer = 5.0
					return IdleState.new(villager)
				villager._state_time = 0.0
			elif _site_needs_builders():
				phase = Phase.WALK_TO_BUILD
				villager._target_pos = _site["position"]
				villager._state_time = 0.0
			else:
				return IdleState.new(villager)
		
		Phase.WALK_TO_BUILD:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				if not _site.has("builders"):
					_site["builders"] = []
				var builders: Array = _site["builders"]
				var max_b: int = _site.get("max_builders", 3)
				if builders.size() < max_b and villager not in builders:
					builders.append(villager)
					phase = Phase.BUILDING
					villager._state_time = 0.0
					_build_timer = 0.0
				else:
					return IdleState.new(villager)
		
		Phase.BUILDING:
			villager.velocity = Vector3.ZERO
			
			if _site.get("construction_state", "") != "building":
				if _site.get("construction_state", "") == "complete":
					return IdleState.new(villager)
				return null
			
			_build_timer += delta
			if _build_timer >= BUILD_TIME_PER_TICK:
				_build_timer = 0.0
				villager._state_time = 0.0 # Reset anti-stuck cada tick de progreso
				if _bm.has_method("add_build_progress"):
					_bm.add_build_progress(_site, BUILD_PROGRESS_PER_TICK)
				
				if _site.get("build_progress", 0.0) >= 0.99:
					return IdleState.new(villager)
	
	return null


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _site_needs_resources() -> bool:
	var needed: Dictionary = _site.get("resources_needed", {})
	var delivered: Dictionary = _site.get("resources_delivered", {})
	var reserved: Dictionary = _site.get("resources_reserved", {})
	for res in needed:
		var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still_needed > 0:
			return true
	return false


func _site_needs_builders() -> bool:
	if _site.get("construction_state", "") != "building":
		return false
	var max_b: int = _site.get("max_builders", 3)
	if max_b <= 0: return false # Pausado por el jugador
	var builders: Array = _site.get("builders", [])
	var valid_builders: Array = []
	for b in builders:
		if is_instance_valid(b) and b.is_alive:
			valid_builders.append(b)
	_site["builders"] = valid_builders
	return valid_builders.size() < max_b


func _start_resource_delivery() -> bool:
	_walk_timer = 0.0 # Reset timeout
	_last_check_pos = villager.global_position # Punto de referencia para stuck detection
	
	# Bug #78 fix: verificar que no haya demasiados workers ya en este sitio
	# Bug #117 fix: limpiar workers muertos/inválidos antes de contar
	var haulers: Array = _site.get("haulers", [])
	var valid_haulers: Array = []
	for h in haulers:
		if is_instance_valid(h) and h.is_alive:
			valid_haulers.append(h)
	_site["haulers"] = valid_haulers
	
	var builders: Array = _site.get("builders", [])
	var valid_builders: Array = []
	for b in builders:
		if is_instance_valid(b) and b.is_alive:
			valid_builders.append(b)
	_site["builders"] = valid_builders
	
	var max_workers: int = _site.get("max_builders", 3)
	var total_workers: int = valid_haulers.size() + valid_builders.size()
	if total_workers >= max_workers and villager not in valid_haulers:
		return false # BUG-A4 fix: Ya hay suficientes trabajadores
	
	# Registrarse como hauler
	if _bm and _bm.has_method("register_hauler"):
		_bm.register_hauler(_site, villager)
		_registered = true
	
	# Encontrar qué recurso falta (considerando reservas)
	var needed: Dictionary = _site.get("resources_needed", {})
	var delivered: Dictionary = _site.get("resources_delivered", {})
	var reserved: Dictionary = _site.get("resources_reserved", {})
	_carrying_res = ""
	
	for res in needed:
		var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
		if still_needed > 0:
			# Verificar que hay disponible en el stockpile
			var gm = villager._gm
			if gm and gm.resources.get(res, 0) > 0:
				_carrying_res = res
				break
	
	if _carrying_res == "":
		# CRITICAL FIX: desregistrar hauler que no pudo encontrar recurso
		# Sin esto, el hauler queda "fantasma" bloqueando plazas de construcción
		if _bm and _bm.has_method("unregister_hauler"):
			_bm.unregister_hauler(_site, villager)
		_registered = false
		return false
	
	# Reservar este recurso para que otro hauler no lo tome
	if _bm and _bm.has_method("reserve_resource"):
		_bm.reserve_resource(_site, _carrying_res)
	
	# Buscar el almacén MÁS CERCANO que tenga el recurso (estilo Manor Lords)
	phase = Phase.WALK_TO_PICKUP
	villager._target_pos = _find_nearest_storage(_carrying_res)
	return true


func _find_nearest_storage(res_type: String) -> Vector3:
	"""Encontrar el punto de recogida más cercano al aldeano que tenga el recurso."""
	var best_pos: Vector3 = villager._camp_pos
	var best_dist: float = villager.global_position.distance_to(villager._camp_pos)
	
	# Revisar almacenes, graneros y camp
	if _bm:
		for b in _bm.placed_buildings:
			var btype: String = b.get("type", "")
			if btype in ["camp", "storehouse", "granary"]:
				var stored: Dictionary = b.get("stored", {})
				if stored.get(res_type, 0) > 0:
					var pos: Vector3 = b.get("position", Vector3.ZERO)
					var d: float = villager.global_position.distance_to(pos)
					if d < best_dist:
						best_dist = d
						best_pos = pos
	return best_pos
