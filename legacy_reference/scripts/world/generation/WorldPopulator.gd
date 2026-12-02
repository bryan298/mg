class_name WorldPopulator
extends RefCounted
## Coloca recursos y entidades en el mundo: berries, ciervos, minerales, bandidos.
## También detecta celdas planas y la posición del campamento inicial.
## Extraído de WorldGenerator3D para responsabilidad única.

var _world = null  # WorldGenerator3D

var berry_patches: Array[Dictionary] = []
var deer_zones: Array[Dictionary] = []
var mineral_deposits: Array[Dictionary] = []
var flat_cells: Array[Vector2i] = []
var center: Vector3

## Nodos creados en thread, se insertan en SceneTree desde main thread
var _pending_bush_nodes: Array[Node3D] = []
var _pending_rock_nodes: Array[Node3D] = []
var _pending_camp_nodes: Array[Node3D] = []

const BANDIT_CAMP_SCRIPT = preload("res://scripts/enemies/BanditCamp3D.gd")

func _init(world) -> void:
	_world = world
	center = world._center

# ══════════════════════════════════════════════════════════════════════════════
# API principal — llamar en orden desde generate_world()
# ══════════════════════════════════════════════════════════════════════════════

func detect_flat_cells() -> void:
	flat_cells.clear()
	var gs: int = _world.grid_size
	var flat_threshold := 1.2
	var min_h: float = _world.sea_level + 0.3
	var hw: int = _world._hw
	var heights: PackedFloat32Array = _world._heights

	for island in _world._island_gen.islands:
		var cx: int = int(island.center.x * float(gs))
		var cz: int = int(island.center.y * float(gs))
		var r: int = 250
		var x0: int = maxi(0, cx - r)
		var x1: int = mini(gs - 2, cx + r)
		var z0: int = maxi(0, cz - r)
		var z1: int = mini(gs - 2, cz + r)
		# STEP=2: escanear cada 2 celdas (4× menos iteraciones)
		for z in range(z0, z1, 2):
			for x in range(x0, x1, 2):
				var h00: float = heights[z * hw + x]
				var h10: float = heights[z * hw + x + 1]
				var h01: float = heights[(z + 1) * hw + x]
				var h11: float = heights[(z + 1) * hw + x + 1]
				var min_corner := minf(minf(h00, h10), minf(h01, h11))
				var max_corner := maxf(maxf(h00, h10), maxf(h01, h11))
				if min_corner > min_h and (max_corner - min_corner) < flat_threshold:
					flat_cells.append(Vector2i(x, z))
					flat_cells.append(Vector2i(x + 1, z))
					flat_cells.append(Vector2i(x, z + 1))
					flat_cells.append(Vector2i(x + 1, z + 1))

func find_valid_camp_position() -> void:
	var default_center := Vector3(_world.world_size, 0, _world.world_size)
	if center.distance_to(default_center) > 1.0:
		return

	var gs: int = _world.grid_size
	var origin_x: float = _world._island_gen.islands[0].center.x * float(gs)
	var origin_z: float = _world._island_gen.islands[0].center.y * float(gs)
	var search_half: float = 120.0

	var rng := RandomNumberGenerator.new()
	rng.seed = _world._actual_seed + 314159

	var best_pos := Vector3(origin_x, 0, origin_z)
	var best_score: float = -1.0

	for _attempt in range(200):
		var cx_w: float = origin_x + rng.randf_range(-search_half, search_half)
		var cz_w: float = origin_z + rng.randf_range(-search_half, search_half)
		cx_w = clampf(cx_w, 5.0, float(gs) - 5.0)
		cz_w = clampf(cz_w, 5.0, float(gs) - 5.0)
		var h: float = _world.get_height(cx_w, cz_w)
		if h < _world.sea_level + 1.0 or h > _world.max_height * 0.25:
			continue

		var max_slope: float = 0.0
		var h_center: float = h
		for ang_step in range(8):
			var ang: float = ang_step * TAU / 8.0
			for r in [5.0, 10.0, 15.0]:
				var px: float = cx_w + cos(ang) * r
				var pz: float = cz_w + sin(ang) * r
				var h_sample: float = _world.get_height(px, pz)
				var slope: float = absf(h_sample - h_center) / r
				max_slope = maxf(max_slope, slope)
		if max_slope > 0.08:
			continue

		var too_close: bool = false
		for check_r in range(3, 30, 3):
			for ang_step in range(8):
				var ang: float = ang_step * TAU / 8.0
				var px: float = cx_w + cos(ang) * check_r
				var pz: float = cz_w + sin(ang) * check_r
				if _world.get_height(px, pz) < _world.sea_level:
					if check_r < 25:
						too_close = true
						break
			if too_close:
				break

		if too_close:
			continue

		var dist_center: float = Vector2(cx_w, cz_w).distance_to(Vector2(origin_x, origin_z))
		var flatness_bonus: float = 1.0 - max_slope * 10.0
		var score: float = flatness_bonus + (1.0 - h / _world.max_height) * 0.5 - dist_center / float(gs) * 0.3
		if score > best_score:
			best_score = score
			best_pos = Vector3(cx_w, 0, cz_w)

	center = best_pos
	_world._center = best_pos

func place_berry_bushes() -> void:
	berry_patches.clear()
	var gs: int = _world.grid_size
	var bush_scene: PackedScene = null
	# Mata de bayas propia (frutos rojos a la vista): no se confunde con las matas
	# decorativas del borde del bosque (ground_detail.gd). Kenney queda de respaldo.
	if ResourceLoader.exists("res://assets/ground/salmar/mata_bayas.glb"):
		bush_scene = load("res://assets/ground/salmar/mata_bayas.glb")
	elif ResourceLoader.exists("res://assets/kenney/plant_bushDetailed.glb"):
		bush_scene = load("res://assets/kenney/plant_bushDetailed.glb")
	elif ResourceLoader.exists("res://assets/kenney/plant_bush.glb"):
		bush_scene = load("res://assets/kenney/plant_bush.glb")

	var rng := RandomNumberGenerator.new()
	rng.seed = _world._actual_seed + 888001

	# Seis arbustos (eran 2): con dos, el recolector vaciaba la isla en una estación y
	# la comida silvestre no alcanzaba ni para la primera primavera.
	var target_patches: int = 6
	var origin_x: float = _world._island_gen.islands[0].center.x * float(gs)
	var origin_z: float = _world._island_gen.islands[0].center.y * float(gs)
	var search_range: float = 160.0

	for _p in range(target_patches):
		for _a in range(60):
			var bx: float = rng.randf_range(origin_x - search_range, origin_x + search_range)
			var bz: float = rng.randf_range(origin_z - search_range, origin_z + search_range)
			bx = clampf(bx, 5.0, float(gs) - 5.0)
			bz = clampf(bz, 5.0, float(gs) - 5.0)
			var h: float = _world.get_height(bx, bz)
			if h < _world.sea_level + 1.5 or h > _world.max_height * 0.35:
				continue

			var dist_camp: float = Vector2(bx, bz).distance_to(Vector2(center.x, center.z))
			if dist_camp < 20.0 or dist_camp > search_range:
				continue

			var ok: bool = true
			for other in berry_patches:
				if Vector2(bx, bz).distance_to(Vector2(other.center.x, other.center.z)) < 35.0:
					ok = false
					break
			if not ok:
				continue

			var bushes: Array = []
			if bush_scene:
				for _b in range(rng.randi_range(3, 6)):
					var bush: Node3D = bush_scene.instantiate()
					var ox: float = rng.randf_range(-3.0, 3.0)
					var oz: float = rng.randf_range(-3.0, 3.0)
					var bh: float = _world.get_height(bx + ox, bz + oz)
					bush.position = Vector3(bx + ox, bh, bz + oz)
					bush.rotation.y = rng.randf() * TAU
					bush.scale = Vector3.ONE * rng.randf_range(0.8, 1.3)
					# No add_child aquí — se hace en main thread vía spawn_scene_nodes()
					_pending_bush_nodes.append(bush)
					bushes.append(bush)

			berry_patches.append({
				"center": Vector3(bx, h, bz),
				"bushes": bushes,
				"berries": rng.randi_range(80, 150)
			})
			break

func spawn_bandit_camps() -> void:
	if not _world._island_gen or _world._island_gen.cay_islands.is_empty():
		return

	var gs: int = _world.grid_size
	var spawned: int = 0

	for cay in _world._island_gen.cay_islands:
		var wx: float = cay.center.x * float(gs)
		var wz: float = cay.center.y * float(gs)

		var cay_r_world: float = cay.get("radius", 0.15) * float(gs)
		var sample_r: float = clampf(cay_r_world * 0.35, 8.0, 25.0)
		var step: float = sample_r / 2.0

		var best_h: float = -999.0
		var best_x: float = wx
		var best_z: float = wz
		var dz_val: float = - sample_r
		while dz_val <= sample_r + 0.01:
			var dx_val: float = - sample_r
			while dx_val <= sample_r + 0.01:
				var sh: float = _world.get_height(wx + dx_val, wz + dz_val)
				if sh > best_h:
					best_h = sh
					best_x = wx + dx_val
					best_z = wz + dz_val
				dx_val += step
			dz_val += step

		if best_h < _world.sea_level + 0.2:
			continue

		var camp := Node3D.new()
		camp.set_script(BANDIT_CAMP_SCRIPT)
		camp.set("cay_id", cay.get("id", spawned))
		camp.set("aggression", cay.get("aggression", 0.6))
		camp.name = "BanditCamp_%d" % cay.get("id", spawned)
		camp.position = Vector3(best_x, best_h, best_z)
		# No add_child aquí — se hace en main thread vía spawn_scene_nodes()
		_pending_camp_nodes.append(camp)

		spawned += 1

func place_deer_zones() -> void:
	deer_zones.clear()
	var gs: int = _world.grid_size
	var zones_per_island: int = 1

	var rng := RandomNumberGenerator.new()
	rng.seed = _world._actual_seed + 777777

	for island in _world._island_gen.islands:
		var origin_x: float = island.center.x * float(gs)
		var origin_z: float = island.center.y * float(gs)
		var search_range: float = 140.0

		for _z in range(zones_per_island):
			for _a in range(80):
				var dx: float = rng.randf_range(origin_x - search_range, origin_x + search_range)
				var dz: float = rng.randf_range(origin_z - search_range, origin_z + search_range)
				dx = clampf(dx, 5.0, float(gs) - 5.0)
				dz = clampf(dz, 5.0, float(gs) - 5.0)
				var h: float = _world.get_height(dx, dz)

				if h < _world.sea_level + 2.0 or h > _world.max_height * 0.30:
					continue

				var dist_camp: float = Vector2(dx, dz).distance_to(Vector2(center.x, center.z))
				if dist_camp < 40.0 or dist_camp > search_range:
					continue

				var too_close_berry: bool = false
				for bp in berry_patches:
					if Vector2(dx, dz).distance_to(Vector2(bp.center.x, bp.center.z)) < 25.0:
						too_close_berry = true
						break
				if too_close_berry:
					continue

				var too_close_deer: bool = false
				for dz_existing in deer_zones:
					if Vector2(dx, dz).distance_to(Vector2(dz_existing.center.x, dz_existing.center.z)) < 60.0:
						too_close_deer = true
						break
				if too_close_deer:
					continue

				var valid_area: bool = true
				for check_i in range(8):
					var ang: float = check_i * TAU / 8.0
					var cx: float = dx + cos(ang) * 12.0
					var cz_check: float = dz + sin(ang) * 12.0
					if _world.is_water_at(cx, cz_check):
						valid_area = false
						break
				if not valid_area:
					continue

				var quality: int = 1
				if dist_camp > 80.0:
					quality = 3
				elif dist_camp > 55.0:
					quality = 2

				deer_zones.append({
					"center": Vector3(dx, h, dz),
					"quality": quality,
					"island_id": island.get("id", 0),
				})
				break

func place_mineral_deposits() -> void:
	mineral_deposits.clear()
	var gs: int = _world.grid_size

	const TYPES: Array[String] = ["stone", "iron", "gold"]
	const TYPE_COLORS: Array[Color] = [
		Color(0.55, 0.55, 0.58),
		Color(0.50, 0.32, 0.22),
		Color(0.82, 0.72, 0.28),
	]
	const TYPE_DIST_MIN: Array[float] = [25.0, 45.0, 70.0]
	const TYPE_DIST_MAX: Array[float] = [80.0, 130.0, 160.0]

	var rng := RandomNumberGenerator.new()
	rng.seed = _world._actual_seed + 555333

	var base_angle: float = rng.randf() * TAU

	for island in _world._island_gen.islands:
		var origin_x: float = island.center.x * float(gs)
		var origin_z: float = island.center.y * float(gs)

		for type_idx in range(TYPES.size()):
			var sector_center: float = base_angle + type_idx * (TAU / 3.0)
			var sector_half: float = TAU / 6.0

			var placed: bool = false
			for _attempt in range(120):
				var angle: float = sector_center + rng.randf_range(-sector_half, sector_half)
				var dist: float = rng.randf_range(TYPE_DIST_MIN[type_idx], TYPE_DIST_MAX[type_idx])
				var dx: float = origin_x + cos(angle) * dist
				var dz: float = origin_z + sin(angle) * dist
				dx = clampf(dx, 5.0, float(gs) - 5.0)
				dz = clampf(dz, 5.0, float(gs) - 5.0)
				var h: float = _world.get_height(dx, dz)

				if h < _world.sea_level + 2.0 or h > _world.max_height * 0.55:
					continue

				var dist_camp: float = Vector2(dx, dz).distance_to(
					Vector2(center.x, center.z))
				if dist_camp < TYPE_DIST_MIN[type_idx]:
					continue

				var too_close: bool = false
				for existing in mineral_deposits:
					if Vector2(dx, dz).distance_to(
						Vector2(existing.center.x, existing.center.z)) < 60.0:
						too_close = true
						break
				if too_close:
					continue

				var valid_area: bool = true
				for check_i in range(6):
					var ang: float = check_i * TAU / 6.0
					if _world.is_water_at(dx + cos(ang) * 8.0, dz + sin(ang) * 8.0):
						valid_area = false
						break
				if not valid_area:
					continue

				var quality: int = 1
				if dist_camp > 100.0:
					quality = 3
				elif dist_camp > 60.0:
					quality = 2

				# ── Crear rocas visuales procedurales ──
				var rock_nodes: Array = []
				var num_rocks: int = rng.randi_range(3, 6)
				for _r in range(num_rocks):
					var rock := MeshInstance3D.new()
					var mesh := BoxMesh.new()
					var sx: float = rng.randf_range(0.4, 1.2)
					var sy: float = rng.randf_range(0.3, 0.8)
					var sz: float = rng.randf_range(0.4, 1.0)
					mesh.size = Vector3(sx, sy, sz)
					rock.mesh = mesh
					var mat := StandardMaterial3D.new()
					var base_c: Color = TYPE_COLORS[type_idx]
					mat.albedo_color = base_c.darkened(rng.randf_range(-0.1, 0.15))
					mat.roughness = 0.9
					rock.material_override = mat
					rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					var ox: float = rng.randf_range(-3.0, 3.0)
					var oz: float = rng.randf_range(-3.0, 3.0)
					var rh: float = _world.get_height(dx + ox, dz + oz)
					rock.position = Vector3(dx + ox, rh + sy * 0.3, dz + oz)
					rock.rotation.y = rng.randf() * TAU
					rock.rotation.x = rng.randf_range(-0.15, 0.15)
					# No add_child aquí — se hace en main thread vía spawn_scene_nodes()
					_pending_rock_nodes.append(rock)
					rock_nodes.append(rock)

				mineral_deposits.append({
					"center": Vector3(dx, h, dz),
					"mineral_type": type_idx,
					"quality": quality,
					"island_id": island.get("id", 0),
					"rocks": rock_nodes,
				})
				placed = true
				break

			if not placed and OS.is_debug_build():
				push_warning("[World] ⚠️ No se pudo colocar yacimiento de %s en isla %d" % [
					TYPES[type_idx], island.get("id", 0)])

func spawn_scene_nodes() -> void:
	"""SOLO llamar desde el main thread (después de wait_to_finish del Thread).
	Inserta en la SceneTree todos los nodos creados durante la generación."""
	for bush in _pending_bush_nodes:
		_world._forest_node.add_child(bush)
	_pending_bush_nodes.clear()

	for rock in _pending_rock_nodes:
		_world._forest_node.add_child(rock)
	_pending_rock_nodes.clear()

	for camp in _pending_camp_nodes:
		_world.add_child(camp)
	_pending_camp_nodes.clear()
