class_name WorldVegetation
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldVegetation.gd — Árboles, Rocas, Campamento y Bayas
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia a WorldGenerator3D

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

		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue

		var fv: float = w._forest_noise.get_noise_2d(x, z)
		var biome = w._get_biome(x, z)

		# Probabilidades MÁS ALTAS para bosques densos
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST: prob = 0.92
			w.Biome.PINE_FOREST: prob = 0.95
			w.Biome.HIGHLANDS: prob = 0.40
			w.Biome.MEADOW: prob = 0.22
			w.Biome.WETLAND: prob = 0.35

		# Forest noise boost más agresivo
		if fv > 0.1: prob *= 2.0
		elif fv > 0.0: prob *= 1.3
		elif fv < -0.2: prob *= 0.15
		if randf() > prob: continue

		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.88: continue

		var use_pine: bool = (biome == w.Biome.PINE_FOREST or biome == w.Biome.HIGHLANDS) and not w._pine_scenes.is_empty()
		var pool: Array[PackedScene] = w._pine_scenes if use_pine else w._tree_scenes
		if pool.is_empty(): pool = all_scenes
		var scene_idx: int = all_scenes.find(pool[randi() % pool.size()])

		# Escala más variada y GRANDE
		var sc: float = randf_range(1.0, 2.5)
		if biome == w.Biome.FOREST: sc *= randf_range(1.0, 1.3) # Bosque: árboles más grandes
		if biome == w.Biome.PINE_FOREST: sc *= randf_range(0.9, 1.4) # Pinos: muy variados
		if fv > 0.15: sc *= 1.15 # Zona densa: un poco más grandes
		var sy: float = sc * randf_range(0.85, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1
		
		# Yield occasionally
		if placed % 250 == 0:
			await w.get_tree().process_frame
		
		# ═══ CLUMPING: 20% de chance de plantar grupo de árboles cercanos ═══
		if randf() < 0.20 and placed < w.tree_count:
			var clump_count: int = randi_range(2, 5)
			for _ci in range(clump_count):
				if placed >= w.tree_count: break
				var cx: float = x + randf_range(-4.0, 4.0)
				var cz: float = z + randf_range(-4.0, 4.0)
				if w._is_water(cx, cz): continue
				var ch: float = w.get_height(cx, cz)
				var csc: float = sc * randf_range(0.5, 0.9) # Más pequeños en el grupo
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
			spos.y = w.get_height(spos.x, spos.z)
			if not w._is_water(spos.x, spos.z):
				var stump: Node3D = w._pick(w._stump_scenes).instantiate()
				stump.position = spos
				stump.rotation.y = randf() * TAU
				w._disable_shadows(stump)
				w._forest_node.add_child(stump)

		if not w._log_scenes.is_empty() and randf() < 0.15 and fv > -0.1:
			var lpos := Vector3(x + randf_range(-4, 4), 0, z + randf_range(-4, 4))
			lpos.y = w.get_height(lpos.x, lpos.z)
			if not w._is_water(lpos.x, lpos.z):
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
	var groups: int = randi_range(18, 30)
	for _g in range(groups):
		var gx: float = randf_range(12, ws - 12)
		var gz: float = randf_range(12, ws - 12)
		if w._is_water(gx, gz): continue
		if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 18.0: continue

		var biome = w._get_biome(gx, gz)
		var base_scale: float = 1.8 if biome == w.Biome.HIGHLANDS else 1.0

		for _r in range(randi_range(3, 8)):
			var rx: float = gx + randf_range(-7, 7) if _r > 0 else gx
			var rz: float = gz + randf_range(-7, 7) if _r > 0 else gz
			if w._is_water(rx, rz): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.3, 1.0) * base_scale if _r > 0 else randf_range(1.2, 2.4) * base_scale
			var rsy: float = rs * randf_range(0.7, 1.0)
			var rot := Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))
			var basis := Basis.from_euler(rot).scaled(Vector3(rs, rsy, rs))
			var xform := Transform3D(basis, Vector3(rx, w.get_height(rx, rz), rz))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)
			
		# Yield occasionally per group
		if _g % 3 == 0:
			await w.get_tree().process_frame

	if w.river_enabled:
		for _i in range(35):
			var z: float = randf_range(8, ws - 8)
			var rw: float = w._get_river_width(z) * 0.5
			var side: float = [-1.0, 1.0][randi() % 2]
			var rx: float = w._get_river_x(z) + (rw + randf_range(0.5, 5.0)) * side
			if w._is_water(rx, z): continue

			var scene_idx: int = randi() % all_rocks.size()
			var rs: float = randf_range(0.25, 0.75)
			var basis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * rs)
			var xform := Transform3D(basis, Vector3(rx, w.get_height(rx, z), z))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)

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
		print("[World] 🪨 MultiMesh: %d tipos de roca, %d instancias" % [
		scene_transforms.size(), total_rocks])


func place_river_details() -> void:
	if not w.river_enabled: return
	var ws: float = w.world_size * 2.0

	# Canoa
	if w._canoe_scene:
		var cz: float = randf_range(ws * 0.25, ws * 0.75)
		var canoe: Node3D = w._canoe_scene.instantiate()
		canoe.position = Vector3(w._get_river_x(cz), 0.06, cz)
		canoe.rotation.y = randf_range(-0.4, 0.4)
		canoe.scale = Vector3.ONE * 1.3
		w._water_node.add_child(canoe)

	# Puente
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
	var camp_y: float = w.get_height(w._center.x, w._center.z)
	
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
		tent.position = Vector3(tx, w.get_height(tx, tz), tz)
		tent.rotation.y = atan2(w._center.x - tx, w._center.z - tz)
		tent.scale = Vector3.ONE * 1.6
		w._camp_node.add_child(tent)
	
	if not w._log_scenes.is_empty():
		for angle in [0.5, 1.7, 2.9, 4.1, 5.3]:
			var lx: float = w._center.x + cos(angle) * 3.5
			var lz: float = w._center.z + sin(angle) * 3.5
			var l: Node3D = w._log_scenes[0].instantiate()
			l.position = Vector3(lx, w.get_height(lx, lz), lz)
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
			if w._is_water(gx, gz): continue
			if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 20.0: continue
			if w.get_height(gx, gz) > w.hill_height * 0.75: continue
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
			var by: float = w.get_height(bx, bz)
			
			# Instanciar como nodo individual (NO MultiMesh)
			# para que BerryPatchManager pueda agregar bolitas de baya
			var scene: PackedScene = w._bush_scenes[randi() % w._bush_scenes.size()]
			var bush: Node3D = scene.instantiate()
			bush.position = Vector3(bx, by, bz)
			bush.rotation.y = randf() * TAU
			var s: float = randf_range(1.2, 1.8)  # Más grandes que arbustos normales
			bush.scale = Vector3(s, s, s)
			w._disable_shadows(bush)
			w._forest_node.add_child(bush)
			
			bush_positions.append(Vector3(bx, by, bz))
			bush_nodes.append(bush)
		
		w.berry_patches.append({
			"center": Vector3(gx, w.get_height(gx, gz), gz),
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
	_scatter_palms() # Palmeras en la arena
	await w.get_tree().process_frame # Ceder frame para evitar freeze
	_scatter_ground_bushes() # arbustos de relleno
	await w.get_tree().process_frame
	_scatter_forest_debris() # ramas, tocones, troncos en el suelo
	await w.get_tree().process_frame
	_scatter_grass()
	await w.get_tree().process_frame
	_scatter_flowers()
	await w.get_tree().process_frame
	_scatter_mushrooms()
	await w.get_tree().process_frame
	_scatter_ground_plants()


func _scatter_palms() -> void:
	"""Plantar palmeras usando el array _palm_scenes en las zonas de arena (alturas bajas)."""
	if not w.get("_palm_scenes") or w._palm_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0
	var scene_transforms: Dictionary = {}
	var target_count: int = int(ws * ws * 0.0004) # Dev mode: pocas palmeras
	var placed: int = 0
	var attempts: int = 0
	
	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)
		
		var h: float = w.get_height(x, z)
		# Solo plantar palmeras cerca del agua (0.0 a 0.6)
		if h <= 0.0 or h > 0.6: continue
		if w._is_water(x, z): continue
		
		# Evitar plantar exactamente en ríos (las palmeras van en la costa del océano)
		if w.river_enabled and not w._river_points.is_empty():
			if w._get_river_dist(x, z) < 15.0: continue
			
		var scene_idx: int = randi() % w._palm_scenes.size()
		# Palmeras inclinadas o rectas
		var sc: float = randf_range(0.8, 1.8)
		var sy: float = sc * randf_range(0.8, 1.2)
		var rot := Vector3(randf_range(-0.1, 0.1), randf() * TAU, randf_range(-0.1, 0.1))
		var basis := Basis.from_euler(rot).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h, z))
		
		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1
		
		# Agrupación ocasional (clumps)
		if randf() < 0.25 and placed < target_count:
			for _ci in range(randi_range(1, 3)):
				if placed >= target_count: break
				var cx: float = x + randf_range(-2.5, 2.5)
				var cz: float = z + randf_range(-2.5, 2.5)
				var ch: float = w.get_height(cx, cz)
				if ch <= 0.0 or ch > 0.6 or w._is_water(cx, cz): continue
				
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
	
	# Instanciar multimesh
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
	"""Dispersar tocones y troncos por zonas boscosas para llenar el suelo."""
	var ws: float = w.world_size * 2.0
	var placed: int = 0
	var target: int = int(ws * ws * 0.001) # Dev mode: ~120 tocones/troncos
	var attempts: int = 0
	
	while placed < target and attempts < target * 4:
		attempts += 1
		var x: float = randf_range(8, ws - 8)
		var z: float = randf_range(8, ws - 8)
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue
		
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.82: continue
		
		var biome = w._get_biome(x, z)
		var fv: float = w._forest_noise.get_noise_2d(x, z)
		
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST: prob = 0.70
			w.Biome.PINE_FOREST: prob = 0.60
			w.Biome.MEADOW: prob = 0.10
			w.Biome.WETLAND: prob = 0.25
			w.Biome.HIGHLANDS: prob = 0.15
		
		if fv > 0.1: prob *= 1.5
		if randf() > prob: continue
		
		# Elegir: 60% tocón, 40% tronco
		var is_stump: bool = randf() < 0.60
		var scenes: Array = w._stump_scenes if is_stump else w._log_scenes
		if scenes.is_empty(): continue
		
		var obj: Node3D = w._pick(scenes).instantiate()
		obj.position = Vector3(x, h, z)
		obj.rotation.y = randf() * TAU
		var sc: float = randf_range(0.5, 1.4)
		obj.scale = Vector3.ONE * sc
		w._disable_shadows(obj)
		w._forest_node.add_child(obj)
		placed += 1
	
	if OS.is_debug_build():
		print("[World] 🪵 Debris forestal: %d tocones/troncos" % placed)

func _scatter_ground_bushes() -> void:
	"""Dispersar arbustos de relleno masivos — el secreto del look denso low-poly."""
	if w._bush_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0
	
	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.012) # Dev mode: ~1500 arbustos (era 4300)
	var attempts: int = 0
	
	while placed < target_count and attempts < target_count * 3:
		attempts += 1
		var x: float = randf_range(5, ws - 5)
		var z: float = randf_range(5, ws - 5)
		
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 10.0: continue
		
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.85: continue
		
		var biome = w._get_biome(x, z)
		var fv: float = w._forest_noise.get_noise_2d(x, z)
		
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST: prob = 0.95
			w.Biome.PINE_FOREST: prob = 0.85
			w.Biome.MEADOW: prob = 0.50
			w.Biome.WETLAND: prob = 0.65
			w.Biome.HIGHLANDS: prob = 0.30
		
		if fv > 0.1: prob *= 1.8
		elif fv > 0.0: prob *= 1.3
		elif fv < -0.15: prob *= 0.3
		if randf() > prob: continue
		
		var scene_idx: int = randi() % w._bush_scenes.size()
		var sc: float = randf_range(0.3, 1.4)
		if biome == w.Biome.FOREST: sc *= randf_range(0.9, 1.4)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc * randf_range(0.7, 1.2), sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.03, z))
		
		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1
		
		# Clumping: 30% de plantar 2-4 arbustos cercanos
		if randf() < 0.30 and placed < target_count:
			for _ci in range(randi_range(2, 4)):
				if placed >= target_count: break
				var bx: float = x + randf_range(-3.0, 3.0)
				var bz: float = z + randf_range(-3.0, 3.0)
				if w._is_water(bx, bz): continue
				var bh: float = w.get_height(bx, bz)
				var bsc: float = sc * randf_range(0.4, 0.8)
				var bbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(bsc, bsc * randf_range(0.7, 1.1), bsc))
				var bxform := Transform3D(bbasis, Vector3(bx, bh - 0.03, bz))
				var b_idx: int = randi() % w._bush_scenes.size()
				if not scene_transforms.has(b_idx):
					scene_transforms[b_idx] = []
				scene_transforms[b_idx].append(bxform)
				placed += 1
	
	
	var wind_shader := _create_wind_shader(0.15, 1.0) # Viento muy sutil en arbustos
	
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
		mmi.visibility_range_end = w.render_distance * 0.70
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)
	
	if OS.is_debug_build():
		print("[World] 🌳 Arbustos de relleno: %d instancias (6 tipos)" % placed)


func _scatter_grass() -> void:
	"""Césped low-poly procedural — 100K+ mechones para cobertura total como la referencia."""
	var ws: float = w.world_size * 2.0
	
	# ════════════════════════════════════════════════════════════
	#  PASO 1: 4 variantes de mesh — visibles desde cámara RTS
	# ════════════════════════════════════════════════════════════
	var clump_meshes: Array[Mesh] = []
	# Variante 0: Alfombra base corta (densa, muchas briznas)
	clump_meshes.append(_create_grass_clump_mesh(12, 0.15, 0.08, 0.15))
	# Variante 1: Parche medio
	clump_meshes.append(_create_grass_clump_mesh(16, 0.20, 0.09, 0.25))
	# Variante 2: Parche visible (el que más se nota)
	clump_meshes.append(_create_grass_clump_mesh(20, 0.25, 0.10, 0.35))
	# Variante 3: Parche alto (acentos en praderas)
	clump_meshes.append(_create_grass_clump_mesh(24, 0.30, 0.12, 0.45))
	
	# ════════════════════════════════════════════════════════════
	#  PASO 2: Dispersar 100K parches — COBERTURA TOTAL
	# ════════════════════════════════════════════════════════════
	var mesh_transforms: Dictionary = {}
	for i in clump_meshes.size():
		mesh_transforms[i] = []
	
	var placed: int = 0
	# 50K procedurales — el terreno verde hace el resto del trabajo visual
	var target_count: int = 50000
	var attempts: int = 0
	
	while placed < target_count and attempts < target_count * 3:
		attempts += 1
		var x: float = randf_range(2, ws - 2)
		var z: float = randf_range(2, ws - 2)
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 5.0: continue
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.95: continue
		if h < 0.02: continue
		
		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW: prob = 0.98
			w.Biome.FOREST: prob = 0.65
			w.Biome.PINE_FOREST: prob = 0.50
			w.Biome.WETLAND: prob = 0.85
			w.Biome.HIGHLANDS: prob = 0.55
		
		var fv: float = w._forest_noise.get_noise_2d(x, z)
		if fv > 0.3: prob *= 0.6
		elif fv > 0.15: prob *= 0.85
		if randf() > prob: continue
		
		# Variante según bioma
		var mesh_idx: int
		if biome == w.Biome.MEADOW:
			mesh_idx = [0, 1, 1, 2, 2, 2, 3, 3][randi() % 8]
		elif biome == w.Biome.FOREST or biome == w.Biome.PINE_FOREST:
			mesh_idx = [0, 0, 0, 1, 1, 2][randi() % 6]
		else:
			mesh_idx = [0, 1, 1, 2, 2, 3][randi() % 6]
		
		# Color por bioma
		var base_col: Color
		match biome:
			w.Biome.MEADOW: base_col = Color(0.35, 0.62, 0.18)
			w.Biome.FOREST: base_col = Color(0.25, 0.50, 0.14)
			w.Biome.PINE_FOREST: base_col = Color(0.22, 0.44, 0.12)
			w.Biome.WETLAND: base_col = Color(0.30, 0.55, 0.20)
			w.Biome.HIGHLANDS: base_col = Color(0.40, 0.52, 0.22)
			_: base_col = Color(0.32, 0.56, 0.18)
		base_col.r += randf_range(-0.04, 0.04)
		base_col.g += randf_range(-0.06, 0.06)
		base_col.b += randf_range(-0.03, 0.03)
		
		# Escala visible pero no gigante
		var sc: float = randf_range(0.5, 1.2)
		if biome == w.Biome.MEADOW: sc *= randf_range(1.0, 1.3)
		var sy: float = sc * randf_range(0.8, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.01, z))
		
		mesh_transforms[mesh_idx].append({"xform": xform, "color": base_col})
		placed += 1
		
		# ── CLUMPING EXTREMO: 70% chance, grupos de 4-10 ──
		if randf() < 0.70 and placed < target_count:
			var clump_count: int = randi_range(4, 10)
			for _ci in range(clump_count):
				if placed >= target_count: break
				var cx: float = x + randf_range(-1.5, 1.5)
				var cz: float = z + randf_range(-1.5, 1.5)
				if w._is_water(cx, cz): continue
				var ch: float = w.get_height(cx, cz)
				if ch < 0.02: continue
				var csc: float = sc * randf_range(0.5, 1.1)
				var csy: float = csc * randf_range(0.7, 1.2)
				var cbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(csc, csy, csc))
				var cxform := Transform3D(cbasis, Vector3(cx, ch - 0.01, cz))
				var c_idx: int = [0, 0, 1, 1, 2, mesh_idx][randi() % 6]
				var ccol: Color = base_col
				ccol.r += randf_range(-0.03, 0.03)
				ccol.g += randf_range(-0.04, 0.04)
				mesh_transforms[c_idx].append({"xform": cxform, "color": ccol})
				placed += 1
		
		if placed % 5000 == 0:
			await w.get_tree().process_frame
	
	# ════════════════════════════════════════════════════════════
	#  PASO 3: Crear MultiMesh por variante
	# ════════════════════════════════════════════════════════════
	var wind_shader := _create_grass_clump_wind_shader()
	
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
		mmi.visibility_range_end = w.render_distance * 0.75
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)
	
	# ════════════════════════════════════════════════════════════
	#  PASO 4: Kenney grass complementario (también masivo)
	# ════════════════════════════════════════════════════════════
	if not w._grass_scenes.is_empty():
		var kenney_placed: int = 0
		var kenney_target: int = 20000
		var kenney_transforms: Dictionary = {}
		var k_attempts: int = 0
		
		while kenney_placed < kenney_target and k_attempts < kenney_target * 3:
			k_attempts += 1
			var x2: float = randf_range(3, ws - 3)
			var z2: float = randf_range(3, ws - 3)
			if w._is_water(x2, z2): continue
			if Vector2(x2, z2).distance_to(Vector2(w._center.x, w._center.z)) < 6.0: continue
			var h2: float = w.get_height(x2, z2)
			if h2 > w.hill_height * 0.92 or h2 < 0.03: continue
			
			var biome2 = w._get_biome(x2, z2)
			var prob2: float = 0.0
			match biome2:
				w.Biome.MEADOW: prob2 = 0.95
				w.Biome.FOREST: prob2 = 0.55
				w.Biome.PINE_FOREST: prob2 = 0.40
				w.Biome.WETLAND: prob2 = 0.75
				w.Biome.HIGHLANDS: prob2 = 0.35
			if randf() > prob2: continue
			
			var scene_idx: int = randi() % w._grass_scenes.size()
			var ksc: float = randf_range(0.5, 1.3)
			if biome2 == w.Biome.MEADOW: ksc *= randf_range(1.0, 1.3)
			var ksy: float = ksc * randf_range(0.7, 1.2)
			var kbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(ksc, ksy, ksc))
			var kxform := Transform3D(kbasis, Vector3(x2, h2 - 0.02, z2))
			
			if not kenney_transforms.has(scene_idx):
				kenney_transforms[scene_idx] = []
			kenney_transforms[scene_idx].append(kxform)
			kenney_placed += 1
			
			# Clumping de Kenney grass
			if randf() < 0.60 and kenney_placed < kenney_target:
				for _kci in range(randi_range(3, 6)):
					if kenney_placed >= kenney_target: break
					var kx2: float = x2 + randf_range(-1.5, 1.5)
					var kz2: float = z2 + randf_range(-1.5, 1.5)
					if w._is_water(kx2, kz2): continue
					var kh2: float = w.get_height(kx2, kz2)
					if kh2 < 0.03: continue
					var ksc2: float = ksc * randf_range(0.5, 1.0)
					var kbasis2 := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(ksc2, ksc2 * randf_range(0.7, 1.1), ksc2))
					var kxform2 := Transform3D(kbasis2, Vector3(kx2, kh2 - 0.02, kz2))
					var k_idx: int = randi() % w._grass_scenes.size()
					if not kenney_transforms.has(k_idx):
						kenney_transforms[k_idx] = []
					kenney_transforms[k_idx].append(kxform2)
					kenney_placed += 1
			
			if kenney_placed % 1500 == 0:
				await w.get_tree().process_frame
		
		for scene_idx in kenney_transforms:
			var scene: PackedScene = w._grass_scenes[scene_idx]
			var mesh: Mesh = w._extract_mesh(scene)
			if not mesh: continue
			var transforms: Array = kenney_transforms[scene_idx]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = transforms.size()
			mm.mesh = mesh
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i])
			var kmmi := MultiMeshInstance3D.new()
			kmmi.multimesh = mm
			kmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			kmmi.visibility_range_end = w.render_distance * 0.65
			kmmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			# NO usar material_override — los modelos Kenney tienen su propio color verde
			w._flora_node.add_child(kmmi)
		
		if OS.is_debug_build():
			print("[World] 🌿 Kenney grass: %d instancias" % kenney_placed)
	
	if OS.is_debug_build():
		print("[World] 🌿 Césped procedural: %d parches (4 variantes, alfombra densa)" % placed)


func _scatter_procedural_grass(ws: float) -> void:
	"""Generar césped ultra-denso estilo Manor Lords con 3 capas y chunking."""
	
	# ── 3 CAPAS DE CÉSPED ──
	# Capa 1: Corto y denso (la alfombra base)
	# Capa 2: Medio (variedad visual)
	# Capa 3: Alto y disperso (acentos dramáticos)
	# ══ MODO DE DENSIDAD ══
	# false = desarrollo (rápido, ~15K briznas)
	# true  = release (ultra-denso, ~200K+ briznas estilo Manor Lords)
	var ULTRA_GRASS: bool = false  # ⭐ Cambiar a true para build final
	
	var density_mult: float = 0.55 if ULTRA_GRASS else 0.12  # 0.55 = 200K, 0.12 = ~15K
	var vis_short: float = 80.0 if ULTRA_GRASS else 45.0
	var vis_med: float = 120.0 if ULTRA_GRASS else 65.0
	var vis_tall: float = 160.0 if ULTRA_GRASS else 90.0
	
	var layers: Array[Dictionary] = [
		{
			"name": "short", "blade_w": 0.10, "blade_h": 0.18,
			"segments": 1, "density": 0.40,
			"scale_min": 0.4, "scale_max": 0.8,
			"sy_min": 0.6, "sy_max": 1.1,
			"wind_intensity": 0.15, "wind_speed": 2.0,
			"vis_range": vis_short,
		},
		{
			"name": "medium", "blade_w": 0.12, "blade_h": 0.30,
			"segments": 2, "density": 0.38,
			"scale_min": 0.5, "scale_max": 1.0,
			"sy_min": 0.8, "sy_max": 1.5,
			"wind_intensity": 0.30, "wind_speed": 1.5,
			"vis_range": vis_med,
		},
		{
			"name": "tall", "blade_w": 0.14, "blade_h": 0.45,
			"segments": 2, "density": 0.22,
			"scale_min": 0.6, "scale_max": 1.2,
			"sy_min": 1.0, "sy_max": 2.0,
			"wind_intensity": 0.45, "wind_speed": 1.2,
			"vis_range": vis_tall,
		},
	]
	
	var total_target: int = int(ws * ws * density_mult)
	if total_target > 500000: total_target = 500000
	
	var grand_total: int = 0
	
	for layer in layers:
		var layer_target: int = int(total_target * layer["density"])
		var blade_mesh: Mesh = _create_segmented_blade(
			layer["blade_w"], layer["blade_h"], layer["segments"]
		)
		var wind_mat: ShaderMaterial = _create_wind_shader_v2(
			layer["wind_intensity"], layer["wind_speed"]
		)
		
		# ── CHUNKING: dividir en tiles para culling eficiente ──
		var chunk_size: float = 50.0
		var _chunks_x: int = int(ceil(ws / chunk_size))
		var _chunks_z: int = int(ceil(ws / chunk_size))
		var chunk_data: Dictionary = {}  # "cx_cz" -> {transforms: [], colors: []}
		
		var placed: int = 0
		var attempts: int = 0
		var max_attempts: int = layer_target * 5
		
		while placed < layer_target and attempts < max_attempts:
			attempts += 1
			var x: float = randf_range(3, ws - 3)
			var z: float = randf_range(3, ws - 3)
			
			if w._is_water(x, z): continue
			if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 8.0: continue
			
			var h: float = w.get_height(x, z)
			if h > w.hill_height * 0.85: continue  # No en cimas
			if h < 0.05: continue  # Solo evitar bajo el agua
			
			var biome = w._get_biome(x, z)
			var prob: float = 0.0
			match biome:
				w.Biome.MEADOW: prob = 0.98    # Casi siempre — praderas LLENAS
				w.Biome.FOREST: prob = 0.65    # Bastante césped bajo los árboles
				w.Biome.PINE_FOREST: prob = 0.50
				w.Biome.WETLAND: prob = 0.85   # Humedales llenos de hierba
				w.Biome.HIGHLANDS: prob = 0.45
			
			# Ligeramente menos en bosque muy denso
			var fv: float = w._forest_noise.get_noise_2d(x, z)
			if fv > 0.2 and biome != w.Biome.MEADOW:
				prob *= 0.75
			
			if randf() > prob: continue
			
			# Variación de tamaño
			var sc: float = randf_range(layer["scale_min"], layer["scale_max"])
			var sy: float = sc * randf_range(layer["sy_min"], layer["sy_max"])
			var rot_y: float = randf() * TAU
			var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
			var xform := Transform3D(basis, Vector3(x, h - 0.01, z))
			
			# Color por bioma con variación
			var base_green: Color
			match biome:
				w.Biome.MEADOW: base_green = Color(0.42, 0.64, 0.22)
				w.Biome.FOREST: base_green = Color(0.28, 0.48, 0.16)
				w.Biome.PINE_FOREST: base_green = Color(0.22, 0.40, 0.14)
				w.Biome.WETLAND: base_green = Color(0.32, 0.54, 0.22)
				w.Biome.HIGHLANDS: base_green = Color(0.46, 0.54, 0.26)
				_: base_green = Color(0.38, 0.56, 0.20)
			# Variación individual más agresiva
			base_green.r += randf_range(-0.06, 0.06)
			base_green.g += randf_range(-0.10, 0.10)
			base_green.b += randf_range(-0.04, 0.04)
			# Puntas más amarillentas (realismo)
			if layer["name"] == "tall":
				base_green.r += 0.06
				base_green.g += 0.02
			
			# Asignar a chunk
			var cx: int = int(x / chunk_size)
			var cz: int = int(z / chunk_size)
			var key: String = "%d_%d" % [cx, cz]
			if not chunk_data.has(key):
				chunk_data[key] = {"transforms": [], "colors": [], "cx": cx, "cz": cz}
			chunk_data[key]["transforms"].append(xform)
			chunk_data[key]["colors"].append(base_green)
			placed += 1
			
			# Ceder frame cada 2000 briznas para evitar freeze
			if placed % 2000 == 0:
				await w.get_tree().process_frame
		
		# ── Crear MultiMesh por chunk ──
		for key in chunk_data:
			var cd: Dictionary = chunk_data[key]
			var transforms: Array = cd["transforms"]
			var colors: Array = cd["colors"]
			if transforms.is_empty(): continue
			
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.instance_count = transforms.size()
			mm.mesh = blade_mesh
			
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i])
				mm.set_instance_color(i, colors[i])
			
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = layer["vis_range"]
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.material_override = wind_mat
			# Posicionar en el centro del chunk para mejor culling
			w._flora_node.add_child(mmi)
		
		grand_total += placed
		if OS.is_debug_build():
			print("[World] 🌿 Césped [%s]: %d briznas en %d chunks" % [
				layer["name"], placed, chunk_data.size()])
	
	if OS.is_debug_build():
		print("[World] 🌿 TOTAL CÉSPED: %d briznas (Manor Lords style)" % grand_total)


func _create_segmented_blade(blade_w: float, blade_h: float, segments: int) -> Mesh:
	"""Crear mesh de brizna con múltiples segmentos para mejor deformación del viento."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var seg_h: float = blade_h / float(segments)
	
	# Generar 2 quads perpendiculares (forma de X) con N segmentos cada uno
	for axis in [0, 1]:  # 0 = X-axis quad, 1 = Z-axis quad
		for seg in range(segments):
			var y_bottom: float = seg_h * float(seg)
			var y_top: float = seg_h * float(seg + 1)
			
			# El ancho se reduce hacia la punta
			var t_bottom: float = float(seg) / float(segments)
			var t_top: float = float(seg + 1) / float(segments)
			var w_bottom: float = blade_w * (1.0 - t_bottom * 0.7)
			var w_top: float = blade_w * (1.0 - t_top * 0.7)
			
			# Color gradiente: base oscuro → punta claro
			var col_bottom := Color(0.30, 0.48, 0.15).lerp(Color(0.45, 0.64, 0.24), t_bottom)
			var col_top := Color(0.30, 0.48, 0.15).lerp(Color(0.50, 0.68, 0.28), t_top)
			
			if axis == 0:
				# Quad en plano XY
				st.set_color(col_bottom)
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(Vector3(-w_bottom, y_bottom, 0.0))
				st.set_color(col_bottom)
				st.add_vertex(Vector3(w_bottom, y_bottom, 0.0))
				st.set_color(col_top)
				st.add_vertex(Vector3(w_top, y_top, 0.0))
				
				st.set_color(col_bottom)
				st.add_vertex(Vector3(-w_bottom, y_bottom, 0.0))
				st.set_color(col_top)
				st.add_vertex(Vector3(w_top, y_top, 0.0))
				st.set_color(col_top)
				st.add_vertex(Vector3(-w_top, y_top, 0.0))
			else:
				# Quad en plano ZY (perpendicular)
				st.set_color(col_bottom)
				st.set_normal(Vector3(1, 0, 0))
				st.add_vertex(Vector3(0.0, y_bottom, -w_bottom))
				st.set_color(col_bottom)
				st.add_vertex(Vector3(0.0, y_bottom, w_bottom))
				st.set_color(col_top)
				st.add_vertex(Vector3(0.0, y_top, w_top))
				
				st.set_color(col_bottom)
				st.add_vertex(Vector3(0.0, y_bottom, -w_bottom))
				st.set_color(col_top)
				st.add_vertex(Vector3(0.0, y_top, w_top))
				st.set_color(col_top)
				st.add_vertex(Vector3(0.0, y_top, -w_top))
	
	return st.commit()


func _create_wind_shader_v2(intensity: float = 0.3, speed: float = 1.5) -> ShaderMaterial:
	"""Shader de viento estilo Manor Lords con oleadas coherentes."""
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float wind_intensity : hint_range(0.0, 2.0) = 0.3;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Noise suave para oleadas coherentes
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f); // smoothstep
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 instance_origin = MODEL_MATRIX[3].xyz;
	float instance_hash = hash(instance_origin.xz);
	
	// Factor de altura: solo la parte superior se mueve
	float height_factor = smoothstep(0.02, 0.25, VERTEX.y);
	
	if (height_factor > 0.01) {
		float t = TIME * wind_speed;
		
		// ── OLEADA COHERENTE (el secreto de Manor Lords) ──
		// Una ola grande que recorre el mundo entero
		float wave_global = sin(t * 0.4 + world_pos.x * 0.05 + world_pos.z * 0.03) * 0.5 + 0.5;
		
		// Ondas medias que crean variación local
		float wave_medium = value_noise(world_pos.xz * 0.08 + vec2(t * 0.3, t * 0.2));
		
		// Micro-variación por instancia (cada brizna ligeramente diferente)
		float wave_micro = sin(t * 2.5 + instance_hash * 6.28) * 0.15;
		
		// Ráfagas ocasionales (gust)
		float gust = max(0.0, sin(t * 0.15 + world_pos.x * 0.02) * 
		              sin(t * 0.23 + world_pos.z * 0.03)) * 1.5;
		
		// Combinar todo
		float wind_x = (wave_global * 0.6 + wave_medium * 0.3 + wave_micro) * wind_intensity;
		float wind_z = (wave_global * 0.4 + wave_medium * 0.2 + wave_micro * 0.7) * wind_intensity;
		
		// Aplicar ráfaga
		wind_x += gust * wind_intensity * 0.5;
		
		// Aplicar con height factor (puntas se mueven más)
		float hf2 = height_factor * height_factor; // Cuadrático = más dramático en puntas
		VERTEX.x += wind_x * hf2;
		VERTEX.z += wind_z * hf2;
		// Bajar un poco cuando se dobla (conservar longitud)
		VERTEX.y -= (abs(wind_x) + abs(wind_z)) * hf2 * 0.12;
	}
}

void fragment() {
	vec3 col = COLOR.rgb;
	
	// Si no tiene color asignado, usar verde por defecto
	if (dot(col, vec3(1.0)) < 0.1) {
		col = vec3(0.38, 0.58, 0.20);
	}
	
	// Variación sutil con posición para romper uniformidad
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col += (hash(world_pos.xz * 8.0) - 0.5) * 0.06;
	
	// Puntas ligeramente más claras (translucencia fake)
	float tip_factor = smoothstep(0.15, 0.4, VERTEX.y);
	col += tip_factor * vec3(0.05, 0.08, 0.02);
	
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	// Sutil brillo en las puntas cuando el sol las ilumina de lado
	METALLIC = tip_factor * 0.05;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wind_intensity", intensity)
	mat.set_shader_parameter("wind_speed", speed)
	return mat


func _scatter_kenney_grass(ws: float) -> void:
	"""Modelos Kenney de grass como parches densos low-poly (clave para el look)."""
	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.010) # 3x más denso: parches low-poly visibles
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(4, ws - 4)
		var z: float = randf_range(4, ws - 4)
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 12.0: continue
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.85: continue
		if h < 0.05: continue  # No en el agua/playa
		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW: prob = 0.80    # Praderas LLENAS de césped low-poly
			w.Biome.FOREST: prob = 0.45
			w.Biome.PINE_FOREST: prob = 0.30
			w.Biome.WETLAND: prob = 0.60
			w.Biome.HIGHLANDS: prob = 0.20
		if randf() > prob: continue
		var scene_idx: int = randi() % w._grass_scenes.size()
		var sc: float = randf_range(0.6, 1.8)  # Más grandes
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc * randf_range(0.7, 1.4), sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.02, z))
		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1
		
		# Clumping: 35% de probabilidad de plantar 2-4 parches cercanos
		if randf() < 0.35 and placed < target_count:
			for _ci in range(randi_range(2, 4)):
				if placed >= target_count: break
				var cx: float = x + randf_range(-2.5, 2.5)
				var cz: float = z + randf_range(-2.5, 2.5)
				if w._is_water(cx, cz): continue
				var ch: float = w.get_height(cx, cz)
				if ch < 0.05: continue
				var csc: float = sc * randf_range(0.5, 0.9)
				var cbasis := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(csc, csc * randf_range(0.7, 1.3), csc))
				var cxform := Transform3D(cbasis, Vector3(cx, ch - 0.02, cz))
				var c_idx: int = randi() % w._grass_scenes.size()
				if not scene_transforms.has(c_idx):
					scene_transforms[c_idx] = []
				scene_transforms[c_idx].append(cxform)
				placed += 1

	var wind_shader := _create_wind_shader(0.35, 1.8)
	for scene_idx in scene_transforms:
		var scene: PackedScene = w._grass_scenes[scene_idx]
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
		mmi.visibility_range_end = w.render_distance * 0.65  # Visible de más lejos
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)
	if OS.is_debug_build():
		print("[World] 🌿 Kenney grass: %d parches low-poly densos" % placed)




func _scatter_flowers() -> void:
	if w._flower_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var groups: int = int(ws * ws * 0.0002) + randi_range(5, 10) # Dev mode: menos flores

	for _g in range(groups):
		var gx: float = 0; var gz: float = 0
		var found: bool = false
		for _a in range(30):
			gx = randf_range(10, ws - 10)
			gz = randf_range(10, ws - 10)
			if w._is_water(gx, gz): continue
			if Vector2(gx, gz).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue
			if w.get_height(gx, gz) > w.hill_height * 0.75: continue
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
			if w._is_water(fx, fz): continue

			var fh: float = w.get_height(fx, fz)
			var scene_idx: int = randi() % w._flower_scenes.size()

			var sc: float = randf_range(0.6, 1.3)
			var rot_y: float = randf() * TAU
			var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc, sc))
			var xform := Transform3D(basis, Vector3(fx, fh - 0.01, fz))

			if not scene_transforms.has(scene_idx):
				scene_transforms[scene_idx] = []
			scene_transforms[scene_idx].append(xform)
			placed += 1

	# ── Shader de viento para flores (más sutil) ──
	var wind_shader := _create_wind_shader(0.25, 1.2) # Menos intenso que césped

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
		mmi.visibility_range_end = w.render_distance * 0.4
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)

	if OS.is_debug_build():
		print("[World] 🌸 Flores+Wind: %d tipos, %d instancias (animadas)" % [scene_transforms.size(), placed])


func _scatter_mushrooms() -> void:
	if w._mushroom_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.0004) + randi_range(15, 30) # Dev mode: menos hongos
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 8:
		attempts += 1
		var x: float = randf_range(8, ws - 8)
		var z: float = randf_range(8, ws - 8)

		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 14.0: continue

		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.75: continue

		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.FOREST: prob = 0.35
			w.Biome.PINE_FOREST: prob = 0.30
			w.Biome.WETLAND: prob = 0.40
			w.Biome.MEADOW: prob = 0.08
			w.Biome.HIGHLANDS: prob = 0.05

		if randf() > prob: continue

		var scene_idx: int = randi() % w._mushroom_scenes.size()
		var sc: float = randf_range(0.5, 1.2)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc, sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.01, z))

		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

		# Micro-cluster cerca
		if randf() < 0.35:
			for _extra in range(randi_range(1, 3)):
				var mx: float = x + randf_range(-1.5, 1.5)
				var mz: float = z + randf_range(-1.5, 1.5)
				if w._is_water(mx, mz): continue
				var mh: float = w.get_height(mx, mz)
				var msc: float = randf_range(0.3, 0.8)
				var mrot: float = randf() * TAU
				var mbasis := Basis(Vector3.UP, mrot).scaled(Vector3(msc, msc, msc))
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
	var target_count: int = int(ws * ws * 0.001) + randi_range(25, 50) # Dev mode: menos plantas
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(6, ws - 6)
		var z: float = randf_range(6, ws - 6)

		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 13.0: continue

		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.80: continue

		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW: prob = 0.25
			w.Biome.FOREST: prob = 0.40
			w.Biome.PINE_FOREST: prob = 0.30
			w.Biome.WETLAND: prob = 0.45
			w.Biome.HIGHLANDS: prob = 0.10

		if randf() > prob: continue

		var scene_idx: int = randi() % w._plant_scenes.size()
		var sc: float = randf_range(0.5, 1.3)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc * randf_range(0.85, 1.2), sc))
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
#  SHADER DE VIENTO — para césped y flores
# ════════════════════════════════════════════════════════════

func _create_wind_shader(intensity: float = 0.3, speed: float = 1.5) -> ShaderMaterial:
	"""Crear material con vertex shader de viento para MultiMesh flora."""
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;

uniform float wind_intensity : hint_range(0.0, 2.0) = 0.3;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 instance_origin = MODEL_MATRIX[3].xyz;
	float instance_hash = hash(instance_origin.xz);
	
	float height_factor = smoothstep(0.05, 0.4, VERTEX.y);
	
	if (height_factor > 0.01) {
		float t = TIME * wind_speed;
		
		float wave1 = sin(t + world_pos.x * 0.8 + world_pos.z * 0.6) * 0.6;
		float wave2 = sin(t * 1.7 + world_pos.x * 1.5 + instance_hash * 6.28) * 0.3;
		float wave3 = sin(t * 3.2 + instance_hash * 12.0) * 0.1;
		
		float wind = (wave1 + wave2 + wave3) * wind_intensity * height_factor;
		
		VERTEX.x += wind;
		VERTEX.z += wind * 0.6;
		VERTEX.y -= abs(wind) * 0.15;
	}
}

void fragment() {
	// COLOR contiene el instance color del MultiMesh (o vertex color)
	vec3 col = COLOR.rgb;
	
	// Si el color es muy oscuro (no asignado), usar un verde por defecto
	if (dot(col, vec3(1.0)) < 0.1) {
		col = vec3(0.38, 0.56, 0.20);
	}
	
	// Variación sutil con posición
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	col += hash(world_pos.xz * 10.0) * 0.04 - 0.02;
	
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wind_intensity", intensity)
	mat.set_shader_parameter("wind_speed", speed)
	return mat


# ════════════════════════════════════════════════════════════
#  MESH DE PARCHE DE CÉSPED LOW-POLY PROCEDURAL
#  Genera mechones de briznas triangulares como en la imagen
# ════════════════════════════════════════════════════════════

func _create_grass_clump_mesh(blade_count: int, radius: float, blade_width: float, blade_height: float) -> Mesh:
	"""Parche de césped low-poly: briznas FINAS y VERTICALES como en la referencia.
	Vertex colors son BLANCOS para que el instance color los tinte directamente."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var rng := RandomNumberGenerator.new()
	rng.seed = blade_count * 1000 + int(radius * 100)
	
	for i in range(blade_count):
		# Posición radial dentro del parche
		var angle: float = (float(i) / float(blade_count)) * TAU + rng.randf_range(-0.4, 0.4)
		var dist: float = rng.randf_range(0.02, radius)
		var bx: float = cos(angle) * dist
		var bz: float = sin(angle) * dist
		
		# Altura: centro más alto, bordes más corto
		var center_factor: float = 1.0 - (dist / radius) * 0.4
		var bh: float = blade_height * rng.randf_range(0.5, 1.0) * center_factor
		# Ancho FINO — la clave del look de la referencia
		var bw: float = blade_width * rng.randf_range(0.3, 0.7)
		
		# Inclinación MUY SUTIL — casi verticales como en la referencia
		var lean: float = rng.randf_range(-0.08, 0.08)
		var lean_dir: float = angle + rng.randf_range(-0.3, 0.3)
		var tip_x: float = bx + sin(lean_dir) * lean * bh
		var tip_z: float = bz + cos(lean_dir) * lean * bh
		
		# Orientación de la base (perpendicular al suelo)
		var blade_rot: float = rng.randf_range(0.0, TAU)
		var cr: float = cos(blade_rot)
		var sr: float = sin(blade_rot)
		
		# ── VERTEX COLORS BLANCOS — el shader usa instance color ──
		# Usamos blanco para base y un verde claro para la punta
		# Esto se multiplica con instance color en el shader
		var col_white := Color(1.0, 1.0, 1.0, 1.0)
		
		# Triángulo = 1 brizna fina puntiaguda
		var bl := Vector3(bx - bw * cr, 0.0, bz - bw * sr)
		var br := Vector3(bx + bw * cr, 0.0, bz + bw * sr)
		var tp := Vector3(tip_x, bh, tip_z)
		
		var e1: Vector3 = br - bl
		var e2: Vector3 = tp - bl
		var n: Vector3 = e1.cross(e2).normalized()
		if n.y < 0: n = -n
		
		# Cara frontal
		st.set_normal(n); st.set_color(col_white); st.add_vertex(bl)
		st.set_normal(n); st.set_color(col_white); st.add_vertex(br)
		st.set_normal(n); st.set_color(col_white); st.add_vertex(tp)
		
		# Cara trasera
		var bn: Vector3 = -n
		st.set_normal(bn); st.set_color(col_white); st.add_vertex(br)
		st.set_normal(bn); st.set_color(col_white); st.add_vertex(bl)
		st.set_normal(bn); st.set_color(col_white); st.add_vertex(tp)
	
	return st.commit()


func _create_grass_clump_wind_shader() -> ShaderMaterial:
	"""Shader para césped procedural. Usa instance color como COLOR BASE verde.
	Añade gradiente oscuro→claro de base a punta + viento."""
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float wind_intensity : hint_range(0.0, 2.0) = 0.3;
uniform float wind_speed : hint_range(0.0, 3.0) = 1.2;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 instance_origin = MODEL_MATRIX[3].xyz;
	float instance_hash = hash(instance_origin.xz);
	
	float height_factor = smoothstep(0.02, 0.35, VERTEX.y);
	
	if (height_factor > 0.01) {
		float t = TIME * wind_speed;
		float wave_global = sin(t * 0.35 + world_pos.x * 0.04 + world_pos.z * 0.03) * 0.5 + 0.5;
		float wave_medium = value_noise(world_pos.xz * 0.06 + vec2(t * 0.25, t * 0.18));
		float wave_micro = sin(t * 2.0 + instance_hash * 6.28) * 0.12;
		float gust = max(0.0, sin(t * 0.12 + world_pos.x * 0.015) * 
		              sin(t * 0.19 + world_pos.z * 0.02)) * 1.2;
		
		float wind_x = (wave_global * 0.5 + wave_medium * 0.3 + wave_micro) * wind_intensity;
		float wind_z = (wave_global * 0.35 + wave_medium * 0.2 + wave_micro * 0.6) * wind_intensity;
		wind_x += gust * wind_intensity * 0.4;
		
		float hf2 = height_factor * height_factor;
		VERTEX.x += wind_x * hf2;
		VERTEX.z += wind_z * hf2;
		VERTEX.y -= (abs(wind_x) + abs(wind_z)) * hf2 * 0.1;
	}
}

void fragment() {
	// COLOR = vertex_color (blanco) × instance_color = instance_color puro
	vec3 base_green = COLOR.rgb;
	
	// Si no hay instance color, usar verde por defecto
	if (base_green.r > 0.9 && base_green.g > 0.9 && base_green.b > 0.9) {
		base_green = vec3(0.35, 0.58, 0.18);
	}
	
	// Gradiente base→punta: la base es 30% más oscura, la punta más brillante
	float tip_factor = smoothstep(0.0, 0.4, VERTEX.y);
	vec3 col = base_green * mix(0.7, 1.15, tip_factor);
	
	// Variación sutil por posición mundial
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float noise_val = hash(world_pos.xz * 5.0);
	col += (noise_val - 0.5) * 0.04;
	
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wind_intensity", 0.3)
	mat.set_shader_parameter("wind_speed", 1.2)
	return mat

