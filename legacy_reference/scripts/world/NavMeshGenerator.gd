extends Node3D

var _world: Node3D = null
var _nav_region: NavigationRegion3D = null
var _initialized: bool = false

const NAV_CELL_SIZE: float = 3.0
const NAV_MAX_SLOPE: float = 35.0
const NAV_AGENT_RADIUS: float = 0.5
const NAV_AGENT_HEIGHT: float = 1.8
const NAV_CAMP_RADIUS: float = 150.0  ## Radio alrededor del camp para generar NavMesh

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
		return
	
	await get_tree().process_frame
	_generate_navmesh()

func _generate_navmesh() -> void:
	"""Generar NavigationRegion3D solo en zona del camp (radio NAV_CAMP_RADIUS)."""
	var start_time: float = Time.get_ticks_msec()
	
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "NavRegion"
	add_child(_nav_region)
	
	# ── Centrar NavMesh en el camp en vez de cubrir todo el mundo ──
	var camp_pos: Vector3 = _world.get_center() if _world.has_method("get_center") else Vector3.ZERO
	var min_wx: float = maxf(0.0, camp_pos.x - NAV_CAMP_RADIUS)
	var min_wz: float = maxf(0.0, camp_pos.z - NAV_CAMP_RADIUS)
	var ws: int = _world.world_size * 2
	var max_wx: float = minf(float(ws), camp_pos.x + NAV_CAMP_RADIUS)
	var max_wz: float = minf(float(ws), camp_pos.z + NAV_CAMP_RADIUS)
	
	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size = NAV_CELL_SIZE
	nav_mesh.cell_height = 0.5
	nav_mesh.agent_radius = NAV_AGENT_RADIUS
	nav_mesh.agent_height = NAV_AGENT_HEIGHT
	nav_mesh.agent_max_slope = NAV_MAX_SLOPE
	nav_mesh.agent_max_climb = 0.5
	
	var vertices := PackedVector3Array()
	var polygons: Array[PackedInt32Array] = []
	
	var grid_w: int = int((max_wx - min_wx) / NAV_CELL_SIZE)
	var grid_h: int = int((max_wz - min_wz) / NAV_CELL_SIZE)
	
	var depths: PackedFloat32Array = PackedFloat32Array()
	var walkable: PackedByteArray = PackedByteArray()
	depths.resize((grid_w + 1) * (grid_h + 1))
	walkable.resize((grid_w + 1) * (grid_h + 1))
	depths.fill(0.0)
	walkable.fill(0)
	
	for gz in range(grid_h + 1):
		for gx in range(grid_w + 1):
			var wx: float = min_wx + gx * NAV_CELL_SIZE
			var wz: float = min_wz + gz * NAV_CELL_SIZE
			var idx: int = gz * (grid_w + 1) + gx
			
			var h: float = _world.get_height(wx, wz) if _world.has_method("get_height") else 0.0
			depths[idx] = h
			
			var is_water: bool = false
			if _world.has_method("is_water_at"):
				is_water = _world.is_water_at(wx, wz)
			
			var too_steep: bool = false
			if gx > 0 and gz > 0:
				var h_left: float = depths[gz * (grid_w + 1) + (gx - 1)]
				var h_up: float = depths[(gz - 1) * (grid_w + 1) + gx]
				var slope_x: float = abs(h - h_left) / NAV_CELL_SIZE
				var slope_z: float = abs(h - h_up) / NAV_CELL_SIZE
				var max_slope_rad: float = deg_to_rad(NAV_MAX_SLOPE)
				too_steep = slope_x > tan(max_slope_rad) or slope_z > tan(max_slope_rad)
			
			walkable[idx] = 1 if (not is_water and not too_steep and h > -0.5) else 0
	
	for gz in range(grid_h):
		for gx in range(grid_w):
			var idx_tl: int = gz * (grid_w + 1) + gx
			var idx_tr: int = gz * (grid_w + 1) + (gx + 1)
			var idx_bl: int = (gz + 1) * (grid_w + 1) + gx
			var idx_br: int = (gz + 1) * (grid_w + 1) + (gx + 1)
			
			if not (walkable[idx_tl] == 1 and walkable[idx_tr] == 1 and walkable[idx_bl] == 1 and walkable[idx_br] == 1):
				continue
			
			var wx: float = min_wx + gx * NAV_CELL_SIZE
			var wz: float = min_wz + gz * NAV_CELL_SIZE
			
			var v_tl := Vector3(wx, depths[idx_tl], wz)
			var v_tr := Vector3(wx + NAV_CELL_SIZE, depths[idx_tr], wz)
			var v_bl := Vector3(wx, depths[idx_bl], wz + NAV_CELL_SIZE)
			var v_br := Vector3(wx + NAV_CELL_SIZE, depths[idx_br], wz + NAV_CELL_SIZE)
			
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


func invalidate_area(center: Vector3, radius: float) -> void:
	"""Corta un agujero en el NavMesh borrando los polígonos bajo un nuevo edificio."""
	if not is_instance_valid(_nav_region) or not _nav_region.navigation_mesh:
		return

	var nav_mesh: NavigationMesh = _nav_region.navigation_mesh
	var old_polygons_count: int = nav_mesh.get_polygon_count()
	if old_polygons_count == 0:
		return

	var r_sq: float = radius * radius
	var old_verts := nav_mesh.vertices
	var new_polygons: Array[PackedInt32Array] = []
	var removed: int = 0

	# Pre-compute AABB para rechazo rápido (~95% de polígonos se saltan sin distancia)
	var cx: float = center.x
	var cz: float = center.z
	var min_x: float = cx - radius
	var max_x: float = cx + radius
	var min_z: float = cz - radius
	var max_z: float = cz + radius

	for i in range(old_polygons_count):
		var poly := nav_mesh.get_polygon(i)
		var sum_x: float = 0.0
		var sum_z: float = 0.0
		var count: int = poly.size()
		for v_idx in poly:
			var v: Vector3 = old_verts[v_idx]
			sum_x += v.x
			sum_z += v.z
		var inv_c: float = 1.0 / float(count)
		var px: float = sum_x * inv_c
		var pz: float = sum_z * inv_c

		# AABB early reject — evita math de distancia para polígonos lejanos
		if px < min_x or px > max_x or pz < min_z or pz > max_z:
			new_polygons.append(poly)
			continue

		var dx: float = px - cx
		var dz: float = pz - cz
		if dx * dx + dz * dz > r_sq:
			new_polygons.append(poly)
		else:
			removed += 1

	if removed > 0:
		nav_mesh.clear_polygons()
		for poly in new_polygons:
			nav_mesh.add_polygon(poly)
		_nav_region.navigation_mesh = nav_mesh
		
