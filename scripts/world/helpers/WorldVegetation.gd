class_name WorldVegetation
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldVegetation.gd — Árboles, Rocas, Campamento y Bayas
## ═══════════════════════════════════════════════════════════

var w: Variant

func _init(world) -> void:
	w = world


func plant_forests() -> void:
	var ws: float = w.world_size * 2.0
	var all_scenes: Array[PackedScene] = []
	all_scenes.append_array(w._tree_scenes)
	all_scenes.append_array(w._pine_scenes)
	if all_scenes.is_empty(): return

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var attempts: int = 0

	while placed < w.tree_count and attempts < w.tree_count * 8:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)

		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue

		var fv: float = w._forest_noise.get_noise_2d(x, z)
		var biome = w._get_biome(x, z)

		var prob: float = 0.0
		match biome:
			w.Biome.FOREST:      prob = 0.92
			w.Biome.PINE_FOREST: prob = 0.95
			w.Biome.HIGHLANDS:   prob = 0.40
			w.Biome.MEADOW:      prob = 0.22
			w.Biome.WETLAND:     prob = 0.35

		if fv > 0.1:  prob *= 2.0
		elif fv > 0.0: prob *= 1.3
		elif fv < -0.2: prob *= 0.15
		if randf() > prob: continue

		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.88: continue

		var use_pine: bool = (biome == w.Biome.PINE_FOREST or biome == w.Biome.HIGHLANDS) and not w._pine_scenes.is_empty()
		var pool: Array[PackedScene] = w._pine_scenes if use_pine else w._tree_scenes
		if pool.is_empty(): pool = all_scenes
		var scene_idx: int = all_scenes.find(pool[randi() % pool.size()])

		var sc: float = randf_range(1.0, 2.5)
		if biome == w.Biome.FOREST:      sc *= randf_range(1.0, 1.3)
		if biome == w.Biome.PINE_FOREST: sc *= randf_range(0.9, 1.4)
		if fv > 0.15: sc *= 1.15
		var sy: float = sc * randf_range(0.85, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		if placed % 500 == 0:
			await w.get_tree().process_frame

		# Clumping: 20% de chance de plantar grupo de árboles cercanos
		if randf() < 0.20 and placed < w.tree_count:
			var clump_count: int = randi_range(2, 5)
			for _ci in range(clump_count):
				if placed >= w.tree_count: break
				var cx: float = x + randf_range(-4.0, 4.0)
				var cz: float = z + randf_range(-4.0, 4.0)
				if w.is_water_at(cx, cz): continue
				var ch: float = w.get_height_cached(cx, cz)
				var csc: float = sc * randf_range(0.5, 0.9)
				var csy: float = csc * randf_range(0.85, 1.15)
				var cbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(csc, csy, csc))
				var cxform := Transform3D(cbasis, Vector3(cx, ch, cz))
				var c_idx: int = all_scenes.find(pool[randi() % pool.size()])
				if not scene_transforms.has(c_idx):
					scene_transforms[c_idx] = []
				scene_transforms[c_idx].append(cxform)
				placed += 1

		if not w._stump_scenes.is_empty() and randf() < 0.18:
			var spos := Vector3(x + randf_range(-3, 3), 0, z + randf_range(-3, 3))
			spos.y = w.get_height_cached(spos.x, spos.z)
			if not w.is_water_at(spos.x, spos.z):
				var stump: Node3D = w._pick(w._stump_scenes).instantiate()
				stump.position = spos
				stump.rotation.y = randf() * TAU
				w._disable_shadows(stump)
				w._forest_node.add_child(stump)

		if not w._log_scenes.is_empty() and randf() < 0.15 and fv > -0.1:
			var lpos := Vector3(x + randf_range(-4, 4), 0, z + randf_range(-4, 4))
			lpos.y = w.get_height_cached(lpos.x, lpos.z)
			if not w.is_water_at(lpos.x, lpos.z):
				var lg: Node3D = w._pick(w._log_scenes).instantiate()
				lg.position = lpos
				lg.rotation.y = randf() * TAU
				lg.scale = Vector3.ONE * randf_range(0.7, 1.3)
				w._disable_shadows(lg)
				w._forest_node.add_child(lg)

	for scene_idx in scene_transforms:
		var scene: PackedScene = all_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue

		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh

		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance
		w._forest_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌲 MultiMesh: %d tipos de árbol, %d instancias totales" % [
		scene_transforms.size(), placed])


func scatter_rocks() -> void:
	var ws: float = w.world_size * 2.0
	var all_rocks: Array[PackedScene] = []
	all_rocks.append_array(w._rock_scenes)
	all_rocks.append_array(w._stone_scenes)
	if all_rocks.is_empty(): return

	var scene_transforms: Dictionary = {}

	# ── 1. Grupos de rocas principales (clusters naturales) ──
	var groups: int = randi_range(28, 45)
	for _g in range(groups):
		var gx: float = randf_range(12, ws - 12)
		var gz: float = randf_range(12, ws - 12)
		if w.is_water_at(gx, gz): continue
		if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 18.0: continue

		var biome = w._get_biome(gx, gz)
		var base_scale: float = 1.8 if biome == w.Biome.HIGHLANDS else 1.0

		for _r in range(randi_range(3, 8)):
			var rx: float = gx + randf_range(-7, 7) if _r > 0 else gx
			var rz: float = gz + randf_range(-7, 7) if _r > 0 else gz
			if w.is_water_at(rx, rz): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.3, 1.0) * base_scale if _r > 0 else randf_range(1.2, 2.4) * base_scale
			var rsy: float = rs * randf_range(0.7, 1.0)
			var rot := Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))
			var basis := Basis.from_euler(rot).scaled(Vector3(rs, rsy, rs))
			var xform := Transform3D(basis, Vector3(rx, w.get_height_cached(rx, rz), rz))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)

		if _g % 3 == 0:
			await w.get_tree().process_frame

	# ── 2. Rocas sueltas esparcidas por el terreno ──
	# Pocas, pequeñas y en lugares lógicos: highlands, bordes de bosque, praderas
	var loose_count: int = randi_range(40, 70)
	for _lr in range(loose_count):
		var lx: float = randf_range(10, ws - 10)
		var lz: float = randf_range(10, ws - 10)
		if w.is_water_at(lx, lz): continue
		if Vector2(lx, lz).distance_to(Vector2(w._center.x, w._center.z)) < 12.0: continue

		var biome = w._get_biome(lx, lz)
		# Más probabilidad en highlands y bordes de bosque
		var chance: float = 0.0
		match biome:
			w.Biome.HIGHLANDS:   chance = 0.90
			w.Biome.FOREST:      chance = 0.35
			w.Biome.PINE_FOREST: chance = 0.40
			w.Biome.MEADOW:      chance = 0.20
			w.Biome.WETLAND:     chance = 0.10
		if randf() > chance: continue

		var scene_idx: int = randi() % all_rocks.size()
		var rs: float = randf_range(0.15, 0.55)
		var rot := Vector3(randf_range(-0.2, 0.2), randf() * TAU, randf_range(-0.2, 0.2))
		var basis := Basis.from_euler(rot).scaled(Vector3(rs, rs * randf_range(0.6, 1.0), rs))
		var xform := Transform3D(basis, Vector3(lx, w.get_height_cached(lx, lz), lz))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)

	# ── 3. Rocas del río ──
	if w.river_enabled:
		for _i in range(35):
			var z: float = randf_range(8, ws - 8)
			var rw: float = w._get_river_width(z) * 0.5
			var side: float = [-1.0, 1.0][randi() % 2]
			var rx: float = w._get_river_x(z) + (rw + randf_range(0.5, 5.0)) * side
			if w.is_water_at(rx, z): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.25, 0.75)
			var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * rs)
			var xform := Transform3D(basis, Vector3(rx, w.get_height_cached(rx, z), z))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)

	# ── 4. Rocas densas alrededor de depósitos minerales ──
	# Crea afloramientos rocosos visibles en cada yacimiento
	var rm = w.get_node_or_null("/root/Main/RockManager")
	if not rm:
		var svc = w.get_node_or_null("/root/Services")
		if svc and svc.has_method("get"):
			rm = svc.get("rock_manager") if "rock_manager" in svc else null
	if rm and rm.deposits.size() > 0:
		for dep in rm.deposits:
			var dep_pos: Vector3 = dep.position
			# Densidad proporcional a la capacidad del depósito
			var rock_count: int = randi_range(8, 20)
			var deposit_rocks: Array[int] = []  # Para tracking al minar
			
			for _dr in range(rock_count):
				# Distribuir en radio de 4-12u alrededor del centro
				var angle: float = randf() * TAU
				var dist: float = randf_range(1.0, 10.0)
				# Más rocas cerca del centro (distribución cuadrática inversa)
				dist = 1.0 + (dist - 1.0) * sqrt(randf())
				var drx: float = dep_pos.x + cos(angle) * dist
				var drz: float = dep_pos.z + sin(angle) * dist
				if w.is_water_at(drx, drz): continue
				
				var scene_idx: int = randi() % all_rocks.size()
				# Rocas más grandes cerca del centro
				var center_factor: float = 1.0 - (dist / 12.0)
				var rs: float = randf_range(0.4, 1.2) * (0.6 + center_factor * 0.8)
				var rot := Vector3(randf_range(-0.25, 0.25), randf() * TAU, randf_range(-0.25, 0.25))
				var basis := Basis.from_euler(rot).scaled(Vector3(rs, rs * randf_range(0.5, 1.0), rs))
				var drh: float = w.get_height_cached(drx, drz)
				var xform := Transform3D(basis, Vector3(drx, drh, drz))
				
				if not scene_transforms.has(scene_idx):
					scene_transforms[scene_idx] = []
				scene_transforms[scene_idx].append(xform)
				deposit_rocks.append(scene_transforms[scene_idx].size() - 1)
			
			dep["deposit_rock_count"] = deposit_rocks.size()
		
		if OS.is_debug_build():
			print("[World] 🪨 Rocas de yacimientos: %d depósitos con rocas densas" % rm.deposits.size())

	# ── Crear MultiMeshes ──
	var total_rocks: int = 0
	for scene_idx in scene_transforms:
		var scene: PackedScene = all_rocks[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue

		var transforms: Array = scene_transforms[scene_idx]
		total_rocks += transforms.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh

		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.7
		w._rocks_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🪨 MultiMesh: %d tipos de roca, %d instancias totales" % [
		scene_transforms.size(), total_rocks])


func place_river_details() -> void:
	if not w.river_enabled: return
	var ws: float = w.world_size * 2.0

	if w._canoe_scene:
		var cz: float = randf_range(ws * 0.25, ws * 0.75)
		var canoe: Node3D = w._canoe_scene.instantiate()
		canoe.position = Vector3(w._get_river_x(cz), 0.06, cz)
		canoe.rotation.y = randf_range(-0.4, 0.4)
		canoe.scale = Vector3.ONE * 1.3
		w._water_node.add_child(canoe)

	if not w._bridge_scenes.is_empty():
		var bz: float = randf_range(ws * 0.3, ws * 0.7)
		var bx: float = w._get_river_x(bz)
		var bridge: Node3D = w._pick(w._bridge_scenes).instantiate()
		bridge.position = Vector3(bx, 0.0, bz)
		var nx: float = w._get_river_x(bz + 2.0)
		bridge.rotation.y = atan2(nx - bx, 2.0) + PI * 0.5
		bridge.scale = Vector3.ONE * 1.6
		w._water_node.add_child(bridge)


func build_camp() -> void:
	var camp_y: float = w.get_height_cached(w._center.x, w._center.z)

	if w._campfire_scene:
		var fire: Node3D = w._campfire_scene.instantiate()
		fire.position = Vector3(w._center.x, camp_y + 0.3, w._center.z)
		fire.scale = Vector3.ONE * 1.8
		w._camp_node.add_child(fire)

		var light := OmniLight3D.new()
		light.position = Vector3(w._center.x, camp_y + 1.8, w._center.z)
		light.light_color = Color(1.0, 0.62, 0.22)
		light.light_energy = 3.5
		light.omni_range = 18.0
		light.shadow_enabled = true
		w._camp_node.add_child(light)

	if w._tent_scene:
		var tx: float = w._center.x + 4
		var tz: float = w._center.z - 3
		var tent: Node3D = w._tent_scene.instantiate()
		tent.position = Vector3(tx, w.get_height_cached(tx, tz), tz)
		tent.rotation.y = atan2(w._center.x - tx, w._center.z - tz)
		tent.scale = Vector3.ONE * 1.6
		w._camp_node.add_child(tent)

	if not w._log_scenes.is_empty():
		for angle in [0.5, 1.7, 2.9, 4.1, 5.3]:
			var lx: float = w._center.x + cos(angle) * 3.5
			var lz: float = w._center.z + sin(angle) * 3.5
			var l: Node3D = w._log_scenes[0].instantiate()
			l.position = Vector3(lx, w.get_height_cached(lx, lz), lz)
			l.rotation.y = angle + PI * 0.5
			l.scale = Vector3.ONE * 0.7
			w._disable_shadows(l)
			w._camp_node.add_child(l)


func place_berry_bushes() -> void:
	if w._bush_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0
	var group_count: int = randi_range(12, 18)

	for _g in range(group_count):
		var gx: float = 0; var gz: float = 0
		var found: bool = false
		for _a in range(40):
			gx = randf_range(25, ws - 25)
			gz = randf_range(25, ws - 25)
			if w.is_water_at(gx, gz): continue
			if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 20.0: continue
			if w.get_height_cached(gx, gz) > w.hill_height * 0.75: continue
			var ok: bool = true
			for other in w.berry_patches:
				if Vector2(gx, gz).distance_to(Vector2(other.center.x, other.center.z)) < 30.0:
					ok = false; break
			if ok:
				found = true; break

		if not found: continue

		var bush_positions: Array[Vector3] = []
		var bush_nodes: Array[Node3D] = []
		var bush_count: int = randi_range(4, 7)
		for _b in range(bush_count):
			var bx: float = gx + randf_range(-4, 4)
			var bz: float = gz + randf_range(-4, 4)
			var by: float = w.get_height_cached(bx, bz)

			var scene: PackedScene = w._bush_scenes[randi() % w._bush_scenes.size()]
			var bush: Node3D = scene.instantiate()
			bush.position = Vector3(bx, by, bz)
			bush.rotation.y = randf() * TAU
			var s: float = randf_range(1.2, 1.8)
			bush.scale = Vector3(s, s, s)
			w._disable_shadows(bush)
			w._forest_node.add_child(bush)

			bush_positions.append(Vector3(bx, by, bz))
			bush_nodes.append(bush)

		w.berry_patches.append({
			"center": Vector3(gx, w.get_height_cached(gx, gz), gz),
			"bush_positions": bush_positions,
			"bushes": bush_nodes,
			"berries": randi_range(80, 120),
			"max_berries": 120,
			"regrow_timer": 0.0
		})

	if OS.is_debug_build():
		var total: int = 0
		for p in w.berry_patches: total += p["bushes"].size()
		print("[World] 🫐 Arbustos de bayas: %d individuales en %d parches" % [total, w.berry_patches.size()])


# ════════════════════════════════════════════════════════════
#  FLORA — Grass, Flores, Hongos, Plantas decorativas
# ════════════════════════════════════════════════════════════

func scatter_flora() -> void:
	# Fase 1: Flora esencial (necesaria para gameplay — arbustos, palms, debris)
	await scatter_flora_essential()
	# Fase 2: Flora visual (puramente decorativa — césped, flores, hongos)
	await scatter_flora_deferred()


func scatter_flora_essential() -> void:
	"""Flora que afecta gameplay: palms (madera), bushes (cobertura), debris (pickup)."""
	_scatter_palms()
	await w.get_tree().process_frame
	_scatter_ground_bushes()
	await w.get_tree().process_frame
	_scatter_forest_debris()
	await w.get_tree().process_frame


func scatter_flora_deferred() -> void:
	"""Flora puramente visual — se puede generar después de 'Mundo listo'."""
	_scatter_grass()
	await w.get_tree().process_frame
	_scatter_flowers()
	await w.get_tree().process_frame
	_scatter_mushrooms()
	await w.get_tree().process_frame
	_scatter_ground_plants()


func _scatter_palms() -> void:
	if not w.get("_palm_scenes") or w._palm_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0
	var scene_transforms: Dictionary = {}
	var target_count: int = int(ws * ws * 0.0004)
	var placed: int = 0
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)
		var h: float = w.get_height_cached(x, z)
		if h <= 0.0 or h > 0.6: continue
		if w.is_water_at(x, z): continue
		if w.river_enabled and not w._river_points.is_empty():
			if w._get_river_dist(x, z) < 15.0: continue

		var scene_idx: int = randi() % w._palm_scenes.size()
		var sc: float = randf_range(0.8, 1.8)
		var sy: float = sc * randf_range(0.8, 1.2)
		var rot := Vector3(randf_range(-0.1, 0.1), randf() * TAU, randf_range(-0.1, 0.1))
		var basis := Basis.from_euler(rot).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		if randf() < 0.25 and placed < target_count:
			for _ci in range(randi_range(1, 3)):
				if placed >= target_count: break
				var cx: float = x + randf_range(-2.5, 2.5)
				var cz: float = z + randf_range(-2.5, 2.5)
				var ch: float = w.get_height_cached(cx, cz)
				if ch <= 0.0 or ch > 0.6 or w.is_water_at(cx, cz): continue
				var csc: float = sc * randf_range(0.6, 0.9)
				var csy: float = csc * randf_range(0.8, 1.2)
				var crot := Vector3(randf_range(-0.1, 0.1), randf() * TAU, randf_range(-0.1, 0.1))
				var cbasis := Basis.from_euler(crot).scaled(Vector3(csc, csy, csc))
				var cxform := Transform3D(cbasis, Vector3(cx, ch, cz))
				var c_idx: int = randi() % w._palm_scenes.size()
				if not scene_transforms.has(c_idx):
					scene_transforms[c_idx] = []
				scene_transforms[c_idx].append(cxform)
				placed += 1

	for scene_idx in scene_transforms:
		var scene: PackedScene = w._palm_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visibility_range_end = w.render_distance * 0.9
		w._forest_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌴 Palmeras: %d instancias en arena" % placed)


func _scatter_forest_debris() -> void:
	var ws: float = w.world_size * 2.0
	var placed: int = 0
	var target: int = int(ws * ws * 0.001)
	var attempts: int = 0

	while placed < target and attempts < target * 4:
		attempts += 1
		var x: float = randf_range(8, ws - 8)
		var z: float = randf_range(8, ws - 8)
		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue
		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.82: continue

		var biome = w._get_biome(x, z)
		var fv: float = w._forest_noise.get_noise_2d(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST:      prob = 0.70
			w.Biome.PINE_FOREST: prob = 0.60
			w.Biome.MEADOW:      prob = 0.10
			w.Biome.WETLAND:     prob = 0.25
			w.Biome.HIGHLANDS:   prob = 0.15

		if fv > 0.1: prob *= 1.5
		if randf() > prob: continue

		var is_stump: bool = randf() < 0.60
		var scenes: Array = w._stump_scenes if is_stump else w._log_scenes
		if scenes.is_empty(): continue

		var obj: Node3D = w._pick(scenes).instantiate()
		obj.position = Vector3(x, h, z)
		obj.rotation.y = randf() * TAU
		obj.scale = Vector3.ONE * randf_range(0.5, 1.4)
		w._disable_shadows(obj)
		w._forest_node.add_child(obj)
		placed += 1

	if OS.is_debug_build():
		print("[World] 🪵 Debris forestal: %d tocones/troncos" % placed)


func _scatter_ground_bushes() -> void:
	if w._bush_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.012)
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 3:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)
		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 10.0: continue
		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.85: continue

		var biome = w._get_biome(x, z)
		var fv: float = w._forest_noise.get_noise_2d(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST:      prob = 0.95
			w.Biome.PINE_FOREST: prob = 0.85
			w.Biome.MEADOW:      prob = 0.50
			w.Biome.WETLAND:     prob = 0.65
			w.Biome.HIGHLANDS:   prob = 0.30

		if fv > 0.1:   prob *= 1.8
		elif fv > 0.0: prob *= 1.3
		elif fv < -0.15: prob *= 0.3
		if randf() > prob: continue

		var scene_idx: int = randi() % w._bush_scenes.size()
		var sc: float = randf_range(0.5, 1.1)
		if biome == w.Biome.FOREST: sc *= randf_range(0.9, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc * randf_range(0.7, 1.2), sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.03, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		if randf() < 0.30 and placed < target_count:
			for _ci in range(randi_range(2, 4)):
				if placed >= target_count: break
				var bx: float = x + randf_range(-3.0, 3.0)
				var bz: float = z + randf_range(-3.0, 3.0)
				if w.is_water_at(bx, bz): continue
				var bh: float = w.get_height_cached(bx, bz)
				var bsc: float = sc * randf_range(0.4, 0.8)
				var bbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(bsc, bsc * randf_range(0.7, 1.1), bsc))
				var bxform := Transform3D(bbasis, Vector3(bx, bh - 0.03, bz))
				var b_idx: int = randi() % w._bush_scenes.size()
				if not scene_transforms.has(b_idx):
					scene_transforms[b_idx] = []
				scene_transforms[b_idx].append(bxform)
				placed += 1



	for scene_idx in scene_transforms:
		var scene: PackedScene = w._bush_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.85
		mmi.visibility_range_end_margin = w.render_distance * 0.10
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		# NO usar material_override — los modelos glTF ya traen sus materiales con colores
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌳 Arbustos de relleno: %d instancias" % placed)


# ════════════════════════════════════════════════════════════
#  CÉSPED — Clumps piramidales grandes, muy visibles desde RTS
#  Inspirado en la imagen de referencia: masas 3D de ~0.4–0.8u de alto
# ════════════════════════════════════════════════════════════

func _scatter_grass() -> void:
	var ws: float = w.world_size * 2.0

	# ── 3 variantes de mechones: compacto, medio, alto ──
	# Más blades por clump = menos instancias necesarias para misma cobertura visual
	var clump_meshes: Array[Mesh] = [
		_build_grass_clump(10, 0.24, 0.11, 0.32),  # Variante corta y ancha
		_build_grass_clump(14, 0.26, 0.10, 0.52),  # Variante media
		_build_grass_clump(16, 0.28, 0.09, 0.72),  # Variante alta
	]

	var mesh_transforms: Dictionary = {}
	for i in clump_meshes.size():
		mesh_transforms[i] = []

	var placed: int = 0
	# Menos instancias con clumps más grandes = misma cobertura, carga más rápida
	var target_count: int = 18000
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 3:
		attempts += 1
		var x: float = randf_range(3, ws - 3)
		var z: float = randf_range(3, ws - 3)
		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 5.0: continue
		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.92: continue
		if h < 0.03: continue

		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW:      prob = 0.95
			w.Biome.FOREST:      prob = 0.55
			w.Biome.PINE_FOREST: prob = 0.40
			w.Biome.WETLAND:     prob = 0.80
			w.Biome.HIGHLANDS:   prob = 0.30

		var fv: float = w._forest_noise.get_noise_2d(x, z)
		if fv > 0.25: prob *= 0.5
		if randf() > prob: continue

		# Elegir variante: praderas usan las altas, bosques las bajas
		var mesh_idx: int
		match biome:
			w.Biome.MEADOW:
				mesh_idx = [1, 1, 2, 2, 2][randi() % 5]  # Más altas en pradera
			w.Biome.FOREST, w.Biome.PINE_FOREST:
				mesh_idx = [0, 0, 1, 1][randi() % 4]      # Más cortas bajo árboles
			_:
				mesh_idx = [0, 1, 1, 2][randi() % 4]

		# Color por bioma — paleta extraída de la imagen de referencia
		var base_col: Color
		match biome:
			w.Biome.MEADOW:
				# Verde brillante como en la imagen
				base_col = [
					Color(0.42, 0.68, 0.18),
					Color(0.36, 0.62, 0.15),
					Color(0.50, 0.72, 0.22),
					Color(0.38, 0.58, 0.14),
				][randi() % 4]
			w.Biome.FOREST:
				base_col = [
					Color(0.25, 0.50, 0.14),
					Color(0.28, 0.46, 0.12),
					Color(0.32, 0.54, 0.16),
				][randi() % 3]
			w.Biome.PINE_FOREST:
				base_col = [
					Color(0.22, 0.42, 0.12),
					Color(0.20, 0.38, 0.10),
				][randi() % 2]
			w.Biome.WETLAND:
				base_col = [
					Color(0.30, 0.56, 0.20),
					Color(0.34, 0.60, 0.18),
				][randi() % 2]
			w.Biome.HIGHLANDS:
				base_col = Color(0.40, 0.52, 0.22)
			_:
				base_col = Color(0.36, 0.58, 0.18)

		# Variación individual
		base_col.r += randf_range(-0.04, 0.04)
		base_col.g += randf_range(-0.06, 0.06)
		base_col.b += randf_range(-0.02, 0.02)
		base_col = base_col.clamp()

		# Escala: los clumps altos usan escala 1.0, los bajos 0.8–1.2
		var sc: float = randf_range(0.8, 1.3)
		if biome == w.Biome.MEADOW: sc *= randf_range(1.0, 1.3)
		var sy: float = sc * randf_range(0.85, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))

		mesh_transforms[mesh_idx].append({"xform": xform, "color": base_col})
		placed += 1

		# Clumping: grupos de 4–10 mechones muy juntos
		if randf() < 0.70 and placed < target_count:
			var clump_count: int = randi_range(4, 10)
			for _ci in range(clump_count):
				if placed >= target_count: break
				var cx: float = x + randf_range(-1.5, 1.5)
				var cz: float = z + randf_range(-1.5, 1.5)
				if w.is_water_at(cx, cz): continue
				var ch: float = w.get_height_cached(cx, cz)
				if ch < 0.03: continue
				var csc: float = sc * randf_range(0.6, 1.1)
				var csy: float = csc * randf_range(0.8, 1.2)
				var cbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(csc, csy, csc))
				var cxform := Transform3D(cbasis, Vector3(cx, ch, cz))
				var c_idx: int = mesh_idx  # Misma variante en el grupo
				var ccol: Color = base_col
				ccol.r += randf_range(-0.03, 0.03)
				ccol.g += randf_range(-0.05, 0.05)
				ccol = ccol.clamp()
				mesh_transforms[c_idx].append({"xform": cxform, "color": ccol})
				placed += 1

		if placed % 2500 == 0:
			await w.get_tree().process_frame

	var wind_shader := _create_grass_wind_shader()

	for mesh_idx in mesh_transforms:
		var data: Array = mesh_transforms[mesh_idx]
		if data.is_empty(): continue

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = data.size()
		mm.mesh = clump_meshes[mesh_idx]

		for i in data.size():
			mm.set_instance_transform(i, data[i]["xform"])
			mm.set_instance_color(i, data[i]["color"])

		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Sin fade: aparece/desaparece limpiamente, sin línea de decolorado
		mmi.visibility_range_end = w.render_distance * 0.90
		mmi.visibility_range_end_margin = w.render_distance * 0.12
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌿 Césped: %d clumps (3 variantes, pirámides 3D)" % placed)


## Genera un mechón de césped como grupo de pirámides triangulares voluminosas.
## Cada "brizna" es una pirámide de 3 caras — visible desde cualquier ángulo,
## especialmente desde la cámara RTS isométrica de la imagen de referencia.
func _build_grass_clump(blade_count: int, radius: float, blade_width: float, blade_height: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rng := RandomNumberGenerator.new()
	rng.seed = blade_count * 7919 + int(blade_height * 1000)

	for i in range(blade_count):
		var angle: float = (float(i) / float(blade_count)) * TAU + rng.randf_range(-0.4, 0.4)
		var dist: float = rng.randf_range(0.0, radius)
		var bx: float = cos(angle) * dist
		var bz: float = sin(angle) * dist

		var center_factor: float = 1.0 - (dist / radius) * 0.25
		var bh: float  = blade_height * rng.randf_range(0.70, 1.15) * center_factor
		var bw: float  = blade_width  * rng.randf_range(0.75, 1.25)
		var bd: float  = bw * rng.randf_range(0.80, 1.20)  # Profundidad de la base

		# Inclinación natural hacia afuera
		var lean: float     = rng.randf_range(0.05, 0.20) * (dist / max(radius, 0.001))
		var lean_dir: float = angle + rng.randf_range(-0.3, 0.3)

		# Orientación de la brizna
		var blade_rot: float = lean_dir + PI * 0.5
		var cr: float = cos(blade_rot)
		var sr: float = sin(blade_rot)

		# Vértices de la base (triángulo acostado en XZ)
		var L_left  := Vector3(-bw, 0.0,  bd * 0.35)
		var L_right := Vector3( bw, 0.0,  bd * 0.35)
		var L_back  := Vector3(0.0, 0.0, -bd)

		# Rotar los vértices de base alrededor de Y
		var p_left  := Vector3(bx + L_left.x  * cr - L_left.z  * sr, 0.0, bz + L_left.x  * sr + L_left.z  * cr)
		var p_right := Vector3(bx + L_right.x * cr - L_right.z * sr, 0.0, bz + L_right.x * sr + L_right.z * cr)
		var p_back  := Vector3(bx + L_back.x  * cr - L_back.z  * sr, 0.0, bz + L_back.x  * sr + L_back.z  * cr)

		# Punta con inclinación
		var p_tip := Vector3(
			bx + sin(lean_dir) * lean * bh,
			bh,
			bz + cos(lean_dir) * lean * bh
		)

		var center := (p_left + p_right + p_back + p_tip) * 0.25

		# Color blanco puro — el instance color del MultiMesh lo tintará
		var col := Color(1.0, 1.0, 1.0, 1.0)

		# ── Cara 1: Frente (izq + der + punta) ──
		var n1 := (p_right - p_left).cross(p_tip - p_left).normalized()
		if n1.dot(p_left - center) < 0.0: n1 = -n1
		_add_tri(st, p_left,  p_right, p_tip,  n1, col)

		# ── Cara 2: Atrás-Derecha (der + atras + punta) ──
		var n2 := (p_back - p_right).cross(p_tip - p_right).normalized()
		if n2.dot(p_right - center) < 0.0: n2 = -n2
		_add_tri(st, p_right, p_back,  p_tip,  n2, col)

		# ── Cara 3: Atrás-Izquierda (atras + izq + punta) ──
		var n3 := (p_left - p_back).cross(p_tip - p_back).normalized()
		if n3.dot(p_back - center) < 0.0: n3 = -n3
		_add_tri(st, p_back,  p_left,  p_tip,  n3, col)

	return st.commit()


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	st.set_normal(n); st.set_color(col); st.add_vertex(a)
	st.set_normal(n); st.set_color(col); st.add_vertex(b)
	st.set_normal(n); st.set_color(col); st.add_vertex(c)


func _create_grass_wind_shader() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float wind_intensity : hint_range(0.0, 2.0) = 0.35;
uniform float wind_speed     : hint_range(0.0, 5.0) = 1.4;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// ═══ VARYING: pasar la altura LOCAL del vértice al fragment ═══
// VERTEX.y en fragment() es VIEW SPACE, NO la altura de la brizna.
// Sin esto, el gradiente base→punta depende de la cámara y crea
// una línea horizontal que parte los colores por la mitad.
varying float v_local_y;

void vertex() {
	// Guardar la Y local ANTES de cualquier transformación
	v_local_y = VERTEX.y;

	vec3 world_pos      = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 instance_origin = MODEL_MATRIX[3].xyz;
	float ihash         = hash(instance_origin.xz);

	// Solo las partes altas se doblan (altura > 0.05)
	float hf = smoothstep(0.02, 0.50, VERTEX.y);

	if (hf > 0.01) {
		float t = TIME * wind_speed;

		// Oleada global coherente
		float wave_global = sin(t * 0.35 + world_pos.x * 0.04 + world_pos.z * 0.03) * 0.5 + 0.5;
		// Variación media por zona
		float wave_med    = vnoise(world_pos.xz * 0.07 + vec2(t * 0.25, t * 0.18));
		// Micro-variación individual
		float wave_micro  = sin(t * 2.2 + ihash * 6.28) * 0.12;
		// Ráfagas ocasionales
		float gust = max(0.0, sin(t * 0.12 + world_pos.x * 0.015)
		           * sin(t * 0.19 + world_pos.z * 0.02)) * 1.3;

		float wx = (wave_global * 0.55 + wave_med * 0.30 + wave_micro + gust * 0.4) * wind_intensity;
		float wz = (wave_global * 0.40 + wave_med * 0.22 + wave_micro * 0.6)        * wind_intensity;

		float hf2 = hf * hf;
		VERTEX.x += wx * hf2;
		VERTEX.z += wz * hf2;
		// Comprimir ligeramente al doblarse (conservar longitud aproximada)
		VERTEX.y -= (abs(wx) + abs(wz)) * hf2 * 0.10;
	}
}

void fragment() {
	// COLOR = vertex_color(blanco) * instance_color = instance_color puro
	vec3 col = COLOR.rgb;

	// Guardia: si por algún motivo no hay color, usar verde pradera
	if (dot(col, vec3(1.0)) < 0.15) {
		col = vec3(0.38, 0.62, 0.18);
	}

	// Gradiente base→punta usando la Y LOCAL (v_local_y), NO view-space VERTEX.y
	float tip = smoothstep(0.0, 0.55, v_local_y);
	col = col * mix(0.85, 1.15, tip);

	// Micro-variación de color por posición para romper uniformidad
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float noise_v = hash(world_pos.xz * 6.0);
	col += (noise_v - 0.5) * 0.05;

	ALBEDO   = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.85;
	SPECULAR  = 0.10;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wind_intensity", 0.35)
	mat.set_shader_parameter("wind_speed", 1.4)
	return mat


func _scatter_flowers() -> void:
	if w._flower_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var groups: int = int(ws * ws * 0.0002) + randi_range(5, 10)

	for _g in range(groups):
		var gx: float = 0; var gz: float = 0
		var found: bool = false
		for _a in range(30):
			gx = randf_range(10, ws - 10)
			gz = randf_range(10, ws - 10)
			if w.is_water_at(gx, gz): continue
			if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue
			if w.get_height_cached(gx, gz) > w.hill_height * 0.75: continue
			var biome = w._get_biome(gx, gz)
			if biome == w.Biome.MEADOW and randf() < 0.75:
				found = true; break
			elif biome == w.Biome.WETLAND and randf() < 0.5:
				found = true; break
			elif biome == w.Biome.FOREST and randf() < 0.25:
				found = true; break

		if not found: continue

		var cluster_size: int = randi_range(4, 12)
		var spread: float = randf_range(2.0, 5.0)

		for _f in range(cluster_size):
			var fx: float = gx + randf_range(-spread, spread)
			var fz: float = gz + randf_range(-spread, spread)
			if w.is_water_at(fx, fz): continue

			var fh: float = w.get_height_cached(fx, fz)
			var scene_idx: int = randi() % w._flower_scenes.size()
			var sc: float = randf_range(0.6, 1.3)
			var rot_y: float = randf() * TAU
			var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc, sc))
			var xform := Transform3D(basis, Vector3(fx, fh - 0.01, fz))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)
			placed += 1

	var wind_shader := _create_wind_shader(0.25, 1.2)

	for scene_idx in scene_transforms:
		var scene: PackedScene = w._flower_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.50
		mmi.visibility_range_end_margin = w.render_distance * 0.08
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌸 Flores: %d tipos, %d instancias" % [scene_transforms.size(), placed])


func _scatter_mushrooms() -> void:
	if w._mushroom_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.0004) + randi_range(15, 30)
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 8:
		attempts += 1
		var x: float = randf_range(8, ws - 8)
		var z: float = randf_range(8, ws - 8)
		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue
		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.75: continue

		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST:      prob = 0.35
			w.Biome.PINE_FOREST: prob = 0.30
			w.Biome.WETLAND:     prob = 0.40
			w.Biome.MEADOW:      prob = 0.08
			w.Biome.HIGHLANDS:   prob = 0.05
		if randf() > prob: continue

		var scene_idx: int = randi() % w._mushroom_scenes.size()
		var sc: float = randf_range(0.5, 1.2)
		var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc, sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.01, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		if randf() < 0.35:
			for _extra in range(randi_range(1, 3)):
				var mx: float = x + randf_range(-1.5, 1.5)
				var mz: float = z + randf_range(-1.5, 1.5)
				if w.is_water_at(mx, mz): continue
				var mh: float = w.get_height_cached(mx, mz)
				var msc: float = randf_range(0.3, 0.8)
				var mbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(msc, msc, msc))
				var mxform := Transform3D(mbasis, Vector3(mx, mh - 0.01, mz))
				var msidx: int = randi() % w._mushroom_scenes.size()
				if not scene_transforms.has(msidx):
					scene_transforms[msidx] = []
				scene_transforms[msidx].append(mxform)
				placed += 1

	for scene_idx in scene_transforms:
		var scene: PackedScene = w._mushroom_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.4
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🍄 Hongos: %d tipos, %d instancias" % [scene_transforms.size(), placed])


func _scatter_ground_plants() -> void:
	if w._plant_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.001) + randi_range(25, 50)
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(6, ws - 6)
		var z: float = randf_range(6, ws - 6)
		if w.is_water_at(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 13.0: continue
		var h: float = w.get_height_cached(x, z)
		if h > w.hill_height * 0.80: continue

		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW:      prob = 0.25
			w.Biome.FOREST:      prob = 0.40
			w.Biome.PINE_FOREST: prob = 0.30
			w.Biome.WETLAND:     prob = 0.45
			w.Biome.HIGHLANDS:   prob = 0.10
		if randf() > prob: continue

		var scene_idx: int = randi() % w._plant_scenes.size()
		var sc: float = randf_range(0.5, 1.3)
		var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc * randf_range(0.85, 1.2), sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.01, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

	for scene_idx in scene_transforms:
		var scene: PackedScene = w._plant_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		var transforms: Array = scene_transforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = transforms.size()
		mm.mesh = mesh
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.45
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌱 Plantas: %d tipos, %d instancias" % [scene_transforms.size(), placed])


# ════════════════════════════════════════════════════════════
#  SHADER DE VIENTO GENÉRICO — para arbustos y flores
# ════════════════════════════════════════════════════════════

func _create_wind_shader(intensity: float = 0.3, speed: float = 1.5) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform float wind_intensity : hint_range(0.0, 2.0) = 0.3;
uniform float wind_speed     : hint_range(0.0, 5.0) = 1.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 world_pos       = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 instance_origin = MODEL_MATRIX[3].xyz;
	float ihash          = hash(instance_origin.xz);
	float height_factor  = smoothstep(0.05, 0.4, VERTEX.y);

	if (height_factor > 0.01) {
		float t     = TIME * wind_speed;
		float wave1 = sin(t       + world_pos.x * 0.8  + world_pos.z * 0.6) * 0.6;
		float wave2 = sin(t * 1.7 + world_pos.x * 1.5  + ihash * 6.28)      * 0.3;
		float wave3 = sin(t * 3.2 + ihash * 12.0)                            * 0.1;
		float wind  = (wave1 + wave2 + wave3) * wind_intensity * height_factor;
		VERTEX.x += wind;
		VERTEX.z += wind * 0.6;
		VERTEX.y -= abs(wind) * 0.15;
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	if (dot(col, vec3(1.0)) < 0.1) col = vec3(0.38, 0.56, 0.20);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col += hash(world_pos.xz * 10.0) * 0.04 - 0.02;
	ALBEDO    = col;
	ROUGHNESS = 0.9;
	SPECULAR  = 0.1;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wind_intensity", intensity)
	mat.set_shader_parameter("wind_speed", speed)
	return mat
