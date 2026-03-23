class_name VillagerMovement
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerMovement.gd — Movimiento, pathfinding, rutas por camino
##  Extraído de Villager3D.gd para reducir god object
## ═══════════════════════════════════════════════════════════

var v: Villager3D  # Referencia al villager
var _last_planned_target: Vector3 = Vector3.ZERO  # Cache para no re-planificar


func _init(villager: Villager3D) -> void:
	v = villager


func move_toward_target(delta: float, spd: float) -> void:
	# Si está descansando en el lugar, no moverse — el estado se mantiene intacto
	if v._is_resting_in_place:
		v.velocity = Vector3.ZERO
		return
	
	var actual_speed: float = spd * (0.6 if v.needs.health < 30.0 else 1.0)
	
	# Auto-planificar ruta por camino si el destino cambió y no hay waypoints
	# Comparar solo X,Z (la Y puede cambiar por get_height sin que el destino real cambie)
	if v._road_waypoints.is_empty():
		var xz_diff: float = Vector2(v._target_pos.x, v._target_pos.z).distance_to(
			Vector2(_last_planned_target.x, _last_planned_target.z))
		if xz_diff > 0.5:  # Destino XZ cambió significativamente
			var dist_to_target: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
				Vector2(v._target_pos.x, v._target_pos.z))
			if dist_to_target >= v.MIN_ROAD_DIST:
				_last_planned_target = v._target_pos
				plan_road_route(v._target_pos)
	
	# Si hay waypoints de camino, moverse hacia el waypoint actual
	var current_target: Vector3 = v._target_pos
	if not v._road_waypoints.is_empty():
		current_target = v._road_waypoints[0]
		# Verificar si llegamos al waypoint
		var wp_dist: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
			Vector2(current_target.x, current_target.z))
		if wp_dist < 1.0:  # Distancia ajustada para caminar SOBRE el camino
			v._road_waypoints.remove_at(0)
			if v._road_waypoints.is_empty():
				# Waypoints terminados, ahora ir al destino final
				v._target_pos = v._final_target
				current_target = v._final_target
				# Sincronizar cache para que auto-plan NO re-planifique
				_last_planned_target = v._final_target
				v._final_target = Vector3.ZERO  # Reset para que arrived() use _target_pos
			else:
				current_target = v._road_waypoints[0]
	
	# Movimiento directo hacia el objetivo actual
	var dir: Vector3 = current_target - v.global_position
	dir.y = 0
	if dir.length() > v.ARRIVAL_DIST:
		dir = dir.normalized()
		v.velocity.x = dir.x * actual_speed
		v.velocity.z = dir.z * actual_speed
		# Evitar agua (cada 10 frames para suavidad)
		if v._world and Engine.get_physics_frames() % 10 == 0:
			var next_x: float = v.global_position.x + dir.x * 3.0
			var next_z: float = v.global_position.z + dir.z * 3.0
			if v._world.has_method("is_water_at") and v._world.is_water_at(next_x, next_z):
				var old_vx: float = v.velocity.x
				v.velocity.x = v.velocity.z * 0.8
				v.velocity.z = -old_vx * 0.8
	else:
		v.velocity.x = 0
		v.velocity.z = 0


func arrived() -> bool:
	# Si todavía hay waypoints de camino por seguir, NO hemos llegado
	if not v._road_waypoints.is_empty():
		return false
	# Sin waypoints: verificar distancia al destino real (_target_pos)
	var flat := Vector2(v.global_position.x, v.global_position.z)
	var flat_t := Vector2(v._target_pos.x, v._target_pos.z)
	return flat.distance_to(flat_t) < v.ARRIVAL_DIST


func plan_road_route(dest: Vector3) -> void:
	"""Planifica waypoints por camino si conviene. Llamar al asignar _target_pos."""
	v._road_waypoints.clear()
	v._final_target = Vector3.ZERO
	# Sincronizar cache — evitar que auto-plan re-planifique lo mismo
	_last_planned_target = dest
	
	# Solo planificar para distancias largas
	var direct_dist: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
		Vector2(dest.x, dest.z))
	if direct_dist < v.MIN_ROAD_DIST:
		if OS.is_debug_build() and v.villager_name == "Nora":
			print("[Road] %s: dist %.1f < MIN_ROAD_DIST %.1f — skip" % [v.villager_name, direct_dist, v.MIN_ROAD_DIST])
		return
	
	# Usar _road_placer cacheado — lazy-init si no fue inyectado
	var road_placer = v._road_placer
	if not road_placer:
		# Lazy-init: buscar RoadPlacement si inject falló por timing
		var svc = v.get_node_or_null("/root/Services")
		if svc and svc.road_placement:
			v._road_placer = svc.road_placement
			road_placer = v._road_placer
		elif v._main:
			v._road_placer = v._main.get_node_or_null("RoadPlacement")
			road_placer = v._road_placer
	if not road_placer:
		return
	if not road_placer.has_method("get_nearest_road_point_to_target"):
		if OS.is_debug_build() and v.villager_name == "Nora":
			print("[Road] %s: road_placer sin método get_nearest_road_point_to_target" % v.villager_name)
		return
	
	if OS.is_debug_build() and v.villager_name == "Nora":
		# Validar que placed_roads exista antes de acceder
		var roads_count: int = road_placer.placed_roads.size() if "placed_roads" in road_placer else -1
		print("[Road] %s: buscando ruta, placed_roads=%d, dist=%.1f" % [v.villager_name, roads_count, direct_dist])
	
	var route: Array = road_placer.get_nearest_road_point_to_target(v.global_position, dest)
	if route.size() >= 2:
		v._road_waypoints = route.duplicate()
		v._final_target = dest  # Solo setear cuando HAY ruta
		# _target_pos apunta al primer waypoint, el destino real se guarda
		v._target_pos = route[0]
	else:
		# Sin ruta por camino: verificar si necesitamos pasar por una puerta
		_insert_gate_waypoint(dest)


func _insert_gate_waypoint(dest: Vector3) -> void:
	"""Si la ruta directa cruza una empalizada, insertar la puerta como waypoint."""
	var bm = v._bm
	if not bm: return
	
	var from_2d := Vector2(v.global_position.x, v.global_position.z)
	var dest_2d := Vector2(dest.x, dest.z)
	
	# Verificar si alguna empalizada bloquea el camino directo
	var crosses_wall: bool = false
	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "palisade": continue
		# Extremos del muro
		var half_w: float = 1.05
		var dx: float = cos(b.rotation_y) * half_w
		var dz: float = -sin(b.rotation_y) * half_w
		var wall_a := Vector2(b.position.x - dx, b.position.z - dz)
		var wall_b := Vector2(b.position.x + dx, b.position.z + dz)
		if _segments_intersect(from_2d, dest_2d, wall_a, wall_b):
			crosses_wall = true
			break
	
	if not crosses_wall: return
	
	# Buscar la puerta más cercana al punto medio del trayecto
	var mid := Vector3((v.global_position.x + dest.x) * 0.5, 0, (v.global_position.z + dest.z) * 0.5)
	var best_gate_pos := Vector3.ZERO
	var best_dist: float = 999.0
	
	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "palisade_gate": continue
		var d: float = Vector2(mid.x, mid.z).distance_to(Vector2(b.position.x, b.position.z))
		if d < best_dist:
			best_dist = d
			best_gate_pos = b.position
	
	# También buscar puertas en construcción
	for s in bm.construction_sites:
		if s.type != "palisade_gate": continue
		var d: float = Vector2(mid.x, mid.z).distance_to(Vector2(s.position.x, s.position.z))
		if d < best_dist:
			best_dist = d
			best_gate_pos = s.position
	
	if best_gate_pos == Vector3.ZERO: return  # No hay puerta
	
	# ── Anti-loop: si ya estamos CERCA de la puerta (< 3m), ir directo al destino ──
	# Esto evita el ciclo: llegar a puerta → re-planificar → detectar muro → volver a puerta
	var dist_to_gate: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
		Vector2(best_gate_pos.x, best_gate_pos.z))
	if dist_to_gate < 3.0:
		return  # Ya estamos en la puerta, ir directo
	
	# Insertar puerta como waypoint
	v._road_waypoints = [best_gate_pos]
	v._final_target = dest
	v._target_pos = best_gate_pos
	if OS.is_debug_build() and v.AI_DEBUG:
		print("[AI] %s: 🚪 Ruta via puerta (%.0f,%.0f) para llegar a destino" % [
			v.villager_name, best_gate_pos.x, best_gate_pos.z])


static func _segments_intersect(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> bool:
	"""Test si dos segmentos 2D se cruzan."""
	var d1 := a2 - a1
	var d2 := b2 - b1
	var cross: float = d1.x * d2.y - d1.y * d2.x
	if abs(cross) < 0.0001: return false  # Paralelos
	var d := b1 - a1
	var t: float = (d.x * d2.y - d.y * d2.x) / cross
	var u: float = (d.x * d1.y - d.y * d1.x) / cross
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0


func check_road_proximity() -> void:
	"""Verificar si estamos sobre un camino para aplicar bonus de velocidad — O(1) grid lookup."""
	v._on_road = false
	# Lazy-init si no fue inyectado
	if not v._road_placer:
		var svc = v.get_node_or_null("/root/Services")
		if svc and svc.road_placement:
			v._road_placer = svc.road_placement
		elif v._main:
			v._road_placer = v._main.get_node_or_null("RoadPlacement")
	if not v._road_placer: return
	if v._road_placer.has_method("is_on_road"):
		v._on_road = v._road_placer.is_on_road(v.global_position.x, v.global_position.z)


func find_water_pos() -> Vector3:
	# 1. Buscar el pozo MÁS CERCANO al aldeano
	var bm = v._bm
	if not bm:
		# Fallback robusto si _bm no fue inyectado a tiempo
		var svc = v.get_node_or_null("/root/Services")
		if svc and svc.building_manager:
			bm = svc.building_manager
		else:
			bm = v.get_node_or_null("/root/Main/BuildingManager")
	
	var best_well_pos: Vector3 = Vector3.ZERO
	var best_well_dist: float = INF
	if bm:
		# Usar get_buildings_of_type() si existe (O(1) vs O(n))
		var wells: Array = []
		if bm.has_method("get_buildings_of_type"):
			wells = bm.get_buildings_of_type("well")
		elif "placed_buildings" in bm:
			# Fallback: filtrar del array completo
			for b in bm.placed_buildings:
				if b.type == "well":
					wells.append(b)
		for b in wells:
			if not b.active: continue
			var d: float = v.global_position.distance_to(b.position)
			if d < best_well_dist:
				best_well_dist = d
				best_well_pos = b.position
	
	# 2. Buscar agua natural (río/lago)
	var water_pos: Vector3 = Vector3.ZERO
	if v._world and v._world.has_method("get_nearest_water"):
		water_pos = v._world.get_nearest_water(v.global_position)
	
	# 3. Pozo SIEMPRE gana sobre agua natural (inversión del jugador)
	if best_well_pos != Vector3.ZERO:
		return best_well_pos
	
	# 4. Sin pozo → ir al agua natural
	if water_pos != Vector3.ZERO:
		# Quedarse en la ORILLA, no en el agua
		var dir: Vector3 = (water_pos - v.global_position).normalized()
		for step in range(3, 8):
			var edge_pos: Vector3 = water_pos - dir * float(step)
			if v._world.has_method("is_water_at") and v._world.is_water_at(edge_pos.x, edge_pos.z):
				continue
			if v._world.has_method("get_height"):
				edge_pos.y = v._world.get_height(edge_pos.x, edge_pos.z)
			return edge_pos
		var fallback: Vector3 = v.global_position.lerp(water_pos, 0.3)
		if v._world.has_method("get_height"):
			fallback.y = v._world.get_height(fallback.x, fallback.z)
		return fallback
	
	return v._camp_pos


func find_idle_villager_pos() -> Vector3:
	var vm = v._vm
	if not vm: return Vector3.ZERO
	for vil in vm.villagers:
		if vil == v: continue
		if not is_instance_valid(vil): continue
		# No socializar con aldeanos muertos
		if not vil.is_alive: continue
		if vil.state == v.State.IDLE or vil.state == v.State.WANDERING:
			if v.global_position.distance_to(vil.global_position) < 20.0:
				return vil.global_position
	return Vector3.ZERO
