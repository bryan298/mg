extends Node3D

var _world: Node3D = null
var _nav_region: NavigationRegion3D = null
var _initialized: bool = false

const NAV_CELL_SIZE: float = 2.0
const NAV_MAX_SLOPE: float = 35.0
const NAV_AGENT_RADIUS: float = 0.5
const NAV_AGENT_HEIGHT: float = 1.8
const NAV_MARGIN: float = 8.0

func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado."""
	if _initialized: return
	_initialized = true
	
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	if not _world:
		if OS.is_debug_build():
			pass # print("[NavMesh] ⚠️ No se encontró WorldGenerator")
		return
	
	await get_tree().process_frame
	_generate_navmesh()

func _generate_navmesh() -> void:
	"""Generar NavigationRegion3D con mesh del terreno caminable."""
	var start_time: float = Time.get_ticks_msec()
	
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "NavRegion"
	add_child(_nav_region)
	
	var ws: int = _world.world_size * 2
	
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.1
	nav_mesh.agent_radius = NAV_AGENT_RADIUS
	nav_mesh.agent_height = NAV_AGENT_HEIGHT
	nav_mesh.agent_max_slope = NAV_MAX_SLOPE
	nav_mesh.agent_max_climb = 0.5
	
	var vertices := PackedVector3Array()
	var polygons: Array[PackedInt32Array] = []
	
	var grid_w: int = int((ws - NAV_MARGIN * 2) / NAV_CELL_SIZE)
	var grid_h: int = int((ws - NAV_MARGIN * 2) / NAV_CELL_SIZE)
	
	var heights: Array[float] = []
	var walkable: Array[bool] = []
	heights.resize((grid_w + 1) * (grid_h + 1))
	walkable.resize((grid_w + 1) * (grid_h + 1))
	
	for gz in range(grid_h + 1):
		for gx in range(grid_w + 1):
			var wx: float = NAV_MARGIN + gx * NAV_CELL_SIZE
			var wz: float = NAV_MARGIN + gz * NAV_CELL_SIZE
			var idx: int = gz * (grid_w + 1) + gx
			
			var h: float = _world.get_height(wx, wz) if _world.has_method("get_height") else 0.0
			heights[idx] = h
			
			var is_water: bool = false
			if _world.has_method("is_water_at"):
				is_water = _world.is_water_at(wx, wz)
			
			var too_steep: bool = false
			if gx > 0 and gz > 0:
				var h_left: float = heights[gz * (grid_w + 1) + (gx - 1)]
				var h_up: float = heights[(gz - 1) * (grid_w + 1) + gx]
				var slope_x: float = abs(h - h_left) / NAV_CELL_SIZE
				var slope_z: float = abs(h - h_up) / NAV_CELL_SIZE
				var max_slope_rad: float = deg_to_rad(NAV_MAX_SLOPE)
				too_steep = slope_x > tan(max_slope_rad) or slope_z > tan(max_slope_rad)
			
			walkable[idx] = not is_water and not too_steep and h > -0.5
	
	for gz in range(grid_h):
		for gx in range(grid_w):
			var idx_tl: int = gz * (grid_w + 1) + gx
			var idx_tr: int = gz * (grid_w + 1) + (gx + 1)
			var idx_bl: int = (gz + 1) * (grid_w + 1) + gx
			var idx_br: int = (gz + 1) * (grid_w + 1) + (gx + 1)
			
			if not (walkable[idx_tl] and walkable[idx_tr] and walkable[idx_bl] and walkable[idx_br]):
				continue
			
			var wx: float = NAV_MARGIN + gx * NAV_CELL_SIZE
			var wz: float = NAV_MARGIN + gz * NAV_CELL_SIZE
			
			var v_tl := Vector3(wx, heights[idx_tl], wz)
			var v_tr := Vector3(wx + NAV_CELL_SIZE, heights[idx_tr], wz)
			var v_bl := Vector3(wx, heights[idx_bl], wz + NAV_CELL_SIZE)
			var v_br := Vector3(wx + NAV_CELL_SIZE, heights[idx_br], wz + NAV_CELL_SIZE)
			
			var base_idx: int = vertices.size()
			vertices.append(v_tl)
			vertices.append(v_tr)
			vertices.append(v_bl)
			vertices.append(v_br)
			
			var tri1 := PackedInt32Array([base_idx, base_idx + 2, base_idx + 1])
			var tri2 := PackedInt32Array([base_idx + 1, base_idx + 2, base_idx + 3])
			polygons.append(tri1)
			polygons.append(tri2)
	
	if vertices.size() > 0:
		nav_mesh.vertices = vertices
		for poly in polygons:
			nav_mesh.add_polygon(poly)
		
		_nav_region.navigation_mesh = nav_mesh
		
		var elapsed: float = Time.get_ticks_msec() - start_time
		if OS.is_debug_build():
			print("[NavMesh] ✅ Generado: %d vértices, %d polígonos (%.0fms)" % [
				vertices.size(), polygons.size(), elapsed])
	else:
		if OS.is_debug_build():
			pass # print("[NavMesh] ⚠️ No se generaron polígonos caminables")

func invalidate_area(center: Vector3, radius: float) -> void:
	"""Corta un agujero en el NavMesh borrando los polígonos bajo un nuevo edificio."""
	if not is_instance_valid(_nav_region) or not _nav_region.navigation_mesh:
		return
		
	var _start_time: float = Time.get_ticks_msec()
	var nav_mesh: NavigationMesh = _nav_region.navigation_mesh
	
	var r_sq: float = radius * radius
	var old_polygons_count: int = nav_mesh.get_polygon_count()
	
	var old_verts := nav_mesh.vertices
	var new_polygons: Array[PackedInt32Array] = []
	var removed: int = 0
	
	for i in range(old_polygons_count):
		var poly := nav_mesh.get_polygon(i)
		var center_poly := Vector3.ZERO
		for v_idx in poly:
			center_poly += old_verts[v_idx]
		center_poly /= poly.size()
		
		var dist_sq: float = Vector2(center_poly.x, center_poly.z).distance_squared_to(Vector2(center.x, center.z))
		
		if dist_sq > r_sq:
			new_polygons.append(poly)
		else:
			removed += 1
			
	if removed > 0:
		nav_mesh.clear_polygons()
		for poly in new_polygons:
			nav_mesh.add_polygon(poly)
			
		_nav_region.navigation_mesh = nav_mesh
		
		if OS.is_debug_build():
			pass # print("[NavMesh] 🚧 Re-bake parcial: Removidos %d polígonos en R:%.1f (%.0fms)" % [
				# removed, radius, Time.get_ticks_msec() - start_time])
