class_name VillagerMovement
extends RefCounted

var v: Villager3D
var _last_planned_target: Vector3 = Vector3.ZERO

func _init(villager: Villager3D) -> void:
	v = villager

func move_toward_target(delta: float, spd: float) -> void:
	if v._is_resting_in_place:
		v.velocity = Vector3.ZERO
		return
	
	var actual_speed: float = spd * (0.6 if v.needs.health < 30.0 else 1.0)
	
	if v._road_waypoints.is_empty():
		var xz_diff: float = Vector2(v._target_pos.x, v._target_pos.z).distance_to(
			Vector2(_last_planned_target.x, _last_planned_target.z))
		if xz_diff > 0.5:
			var dist_to_target: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
				Vector2(v._target_pos.x, v._target_pos.z))
			if dist_to_target >= v.MIN_ROAD_DIST:
				_last_planned_target = v._target_pos
				plan_road_route(v._target_pos)
	
	var current_target: Vector3 = v._target_pos
	if not v._road_waypoints.is_empty():
		current_target = v._road_waypoints[0]
		var wp_dist: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
			Vector2(current_target.x, current_target.z))
		if wp_dist < 1.0:
			v._road_waypoints.remove_at(0)
			if v._road_waypoints.is_empty():
				v._target_pos = v._final_target
				current_target = v._final_target
				_last_planned_target = v._final_target
				v._final_target = Vector3.ZERO
			else:
				current_target = v._road_waypoints[0]
	
	var dir: Vector3 = current_target - v.global_position
	dir.y = 0
	if dir.length() > v.ARRIVAL_DIST:
		dir = dir.normalized()
		v.velocity.x = dir.x * actual_speed
		v.velocity.z = dir.z * actual_speed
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
	if not v._road_waypoints.is_empty():
		return false
	var flat := Vector2(v.global_position.x, v.global_position.z)
	var flat_t := Vector2(v._target_pos.x, v._target_pos.z)
	return flat.distance_to(flat_t) < v.ARRIVAL_DIST

func plan_road_route(dest: Vector3) -> void:
	"""Planifica waypoints por camino si conviene. Llamar al asignar _target_pos."""
	v._road_waypoints.clear()
	v._final_target = Vector3.ZERO
	_last_planned_target = dest
	
	var direct_dist: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
		Vector2(dest.x, dest.z))
	if direct_dist < v.MIN_ROAD_DIST:
		if OS.is_debug_build() and v.villager_name == "Nora":
			pass # print("[Road] %s: dist %.1f < MIN_ROAD_DIST %.1f — skip" % [v.villager_name, direct_dist, v.MIN_ROAD_DIST])
		return
	
	var road_placer = v._road_placer
	if not road_placer:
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
			pass # print("[Road] %s: road_placer sin método get_nearest_road_point_to_target" % v.villager_name)
		return
	
	if OS.is_debug_build() and v.villager_name == "Nora":
		var roads_count: int = road_placer.placed_roads.size() if "placed_roads" in road_placer else -1
		pass # print("[Road] %s: buscando ruta, placed_roads=%d, dist=%.1f" % [v.villager_name, roads_count, direct_dist])
	
	var route: Array = road_placer.get_nearest_road_point_to_target(v.global_position, dest)
	if route.size() >= 2:
		v._road_waypoints = route.duplicate()
		v._final_target = dest
		v._target_pos = route[0]
	else:
		_insert_gate_waypoint(dest)

func _insert_gate_waypoint(dest: Vector3) -> void:
	"""Si la ruta directa cruza una empalizada, insertar la puerta como waypoint."""
	var bm = v._bm
	if not bm: return
	
	var from_2d := Vector2(v.global_position.x, v.global_position.z)
	var dest_2d := Vector2(dest.x, dest.z)
	
	var crosses_wall: bool = false
	for b in bm.placed_buildings:
		if not b.active: continue
		if b.type != "palisade": continue
		var half_w: float = 1.05
		var dx: float = cos(b.rotation_y) * half_w
		var dz: float = -sin(b.rotation_y) * half_w
		var wall_a := Vector2(b.position.x - dx, b.position.z - dz)
		var wall_b := Vector2(b.position.x + dx, b.position.z + dz)
		if _segments_intersect(from_2d, dest_2d, wall_a, wall_b):
			crosses_wall = true
			break
	
	if not crosses_wall: return
	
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
	
	for s in bm.construction_sites:
		if s.type != "palisade_gate": continue
		var d: float = Vector2(mid.x, mid.z).distance_to(Vector2(s.position.x, s.position.z))
		if d < best_dist:
			best_dist = d
			best_gate_pos = s.position
	
	if best_gate_pos == Vector3.ZERO: return
	
	var dist_to_gate: float = Vector2(v.global_position.x, v.global_position.z).distance_to(
		Vector2(best_gate_pos.x, best_gate_pos.z))
	if dist_to_gate < 3.0:
		return
	
	v._road_waypoints = [best_gate_pos]
	v._final_target = dest
	v._target_pos = best_gate_pos
	if OS.is_debug_build() and v.AI_DEBUG:
		pass # print("[AI] %s: 🚪 Ruta via puerta (%.0f,%.0f) para llegar a destino" % [
			# v.villager_name, best_gate_pos.x, best_gate_pos.z])

static func _segments_intersect(a1: Vector2, a2: Vector2, b1: Vector2, b2: Vector2) -> bool:
	"""Test si dos segmentos 2D se cruzan."""
	var d1 := a2 - a1
	var d2 := b2 - b1
	var cross: float = d1.x * d2.y - d1.y * d2.x
	if abs(cross) < 0.0001: return false
	var d := b1 - a1
	var t: float = (d.x * d2.y - d.y * d2.x) / cross
	var u: float = (d.x * d1.y - d.y * d1.x) / cross
	return t >= 0.0 and t <= 1.0 and u >= 0.0 and u <= 1.0

func check_road_proximity() -> void:
	"""Verificar si estamos sobre un camino para aplicar bonus de velocidad — O(1) grid lookup."""
	v._on_road = false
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
	var bm = v._bm
	if not bm:
		var svc = v.get_node_or_null("/root/Services")
		if svc and svc.building_manager:
			bm = svc.building_manager
		else:
			bm = v.get_node_or_null("/root/Main/BuildingManager")
	
	var best_well_pos: Vector3 = Vector3.ZERO
	var best_well_dist: float = INF
	if bm:
		var wells: Array = []
		if bm.has_method("get_buildings_of_type"):
			wells = bm.get_buildings_of_type("well")
		elif "placed_buildings" in bm:
			for b in bm.placed_buildings:
				if b.type == "well":
					wells.append(b)
		for b in wells:
			if not b.active: continue
			var d: float = v.global_position.distance_to(b.position)
			if d < best_well_dist:
				best_well_dist = d
				best_well_pos = b.position
	
	var water_pos: Vector3 = Vector3.ZERO
	if v._world and v._world.has_method("get_nearest_water"):
		water_pos = v._world.get_nearest_water(v.global_position)
	
	if best_well_pos != Vector3.ZERO:
		return best_well_pos
	
	if water_pos != Vector3.ZERO:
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
		if not vil.is_alive: continue
		if vil.state == v.State.IDLE or vil.state == v.State.WANDERING:
			if v.global_position.distance_to(vil.global_position) < 20.0:
				return vil.global_position
	return Vector3.ZERO
