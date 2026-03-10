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
	var groups: int = randi_range(8, 14)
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
	var group_count: int = randi_range(5, 9)
	
	# Recopilar todas las transformaciones para MultiMesh
	var all_bush_xforms: Dictionary = {} # scene_idx -> [Transform3D]
	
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
		var bush_count: int = randi_range(3, 4)
		for _b in range(bush_count):
			var bx: float = gx + randf_range(-3, 3)
			var bz: float = gz + randf_range(-3, 3)
			var by: float = w.get_height(bx, bz)
			
			var scene_idx: int = randi() % w._bush_scenes.size()
			var s: float = randf_range(1.0, 1.5)
			var rot_y: float = randf() * TAU
			var basis := Basis(Vector3.UP, rot_y) * Basis().scaled(Vector3(s, s, s))
			var xform := Transform3D(basis, Vector3(bx, by, bz))
			
			if not all_bush_xforms.has(scene_idx):
				all_bush_xforms[scene_idx] = []
			all_bush_xforms[scene_idx].append(xform)
			bush_positions.append(Vector3(bx, by, bz))
		
		w.berry_patches.append({
			"center": Vector3(gx, w.get_height(gx, gz), gz),
			"bush_positions": bush_positions,
			"bushes": [] as Array[Node3D], # Vacío — ya no son nodos individuales
			"berries": randi_range(80, 120),
			"max_berries": 120,
			"regrow_timer": 0.0
		})
	
	# Crear MultiMeshes por tipo de arbusto
	var total_bushes: int = 0
	for scene_idx in all_bush_xforms:
		var scene: PackedScene = w._bush_scenes[scene_idx]
		var mesh: Mesh = w._extract_mesh(scene)
		if not mesh: continue
		
		var transforms: Array = all_bush_xforms[scene_idx]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = transforms.size()
		for i in range(transforms.size()):
			mm.set_instance_transform(i, transforms[i])
		
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = w.render_distance * 0.6
		w._forest_node.add_child(mmi)
		total_bushes += transforms.size()
	
	if OS.is_debug_build():
		print("[World] 🫐 Berry MultiMesh: %d arbustos en %d parches" % [total_bushes, w.berry_patches.size()])


# ════════════════════════════════════════════════════════════
#  FLORA — Grass, Flores, Hongos, Plantas decorativas
# ════════════════════════════════════════════════════════════

func scatter_flora() -> void:
	_scatter_palms() # Palmeras en la arena
	_scatter_ground_bushes() # arbustos de relleno
	_scatter_forest_debris() # ramas, tocones, troncos en el suelo
	_scatter_grass()
	_scatter_flowers()
	_scatter_mushrooms()
	_scatter_ground_plants()


func _scatter_palms() -> void:
	"""Plantar palmeras usando el array _palm_scenes en las zonas de arena (alturas bajas)."""
	if not w.get("_palm_scenes") or w._palm_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0
	var scene_transforms: Dictionary = {}
	var target_count: int = int(ws * ws * 0.001) # Densidad modesta para la orilla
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
	var target: int = int(ws * ws * 0.003) # Reducción (~360 en mapa 350x350)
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
	var target_count: int = int(ws * ws * 0.035) # Reducción (~4300 en mapa 350x350)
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
		mmi.visibility_range_end = w.render_distance * 0.55
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)
	
	if OS.is_debug_build():
		print("[World] 🌳 Arbustos de relleno: %d instancias (6 tipos)" % placed)


func _scatter_grass() -> void:
	var ws: float = w.world_size * 2.0
	
	# ══ FASE 1: Césped procedural denso (briznas de hierba) ══
	_scatter_procedural_grass(ws)
	
	# ══ FASE 2: Modelos Kenney como acentos decorativos ══
	if not w._grass_scenes.is_empty():
		_scatter_kenney_grass(ws)


func _scatter_procedural_grass(ws: float) -> void:
	"""Generar miles de briznas de césped procedural con MultiMesh."""
	# Crear mesh de brizna: un quad estrecho (triángulo)
	var blade_mesh := _create_grass_blade_mesh()
	
	var transforms: Array = []
	var colors: Array[Color] = []
	var target_count: int = int(ws * ws * 0.065) # ~8000 en mapa 350x350
	var placed: int = 0
	var attempts: int = 0
	
	while placed < target_count and attempts < target_count * 3:
		attempts += 1
		var x: float = randf_range(3, ws - 3)
		var z: float = randf_range(3, ws - 3)
		
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 10.0: continue
		
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.85: continue
		
		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW: prob = 0.80
			w.Biome.FOREST: prob = 0.40
			w.Biome.PINE_FOREST: prob = 0.25
			w.Biome.WETLAND: prob = 0.60
			w.Biome.HIGHLANDS: prob = 0.20
		
		if randf() > prob: continue
		
		# Variación de tamaño y rotación
		var sc: float = randf_range(0.3, 0.9)
		var sy: float = sc * randf_range(0.8, 1.6)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sy, sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.01, z))
		transforms.append(xform)
		
		# Color varía por bioma
		var base_green: Color
		match biome:
			w.Biome.MEADOW: base_green = Color(0.35, 0.55, 0.18)
			w.Biome.FOREST: base_green = Color(0.25, 0.45, 0.15)
			w.Biome.PINE_FOREST: base_green = Color(0.20, 0.38, 0.12)
			w.Biome.WETLAND: base_green = Color(0.30, 0.50, 0.22)
			w.Biome.HIGHLANDS: base_green = Color(0.38, 0.48, 0.20)
			_: base_green = Color(0.32, 0.50, 0.18)
		# Variación individual
		base_green.r += randf_range(-0.05, 0.05)
		base_green.g += randf_range(-0.08, 0.08)
		base_green.b += randf_range(-0.03, 0.03)
		colors.append(base_green)
		placed += 1
	
	if transforms.is_empty(): return
	
	# Crear MultiMesh con colores por instancia
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = transforms.size()
	mm.mesh = blade_mesh
	
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	
	var wind_mat := _create_wind_shader(0.35, 1.5)
	
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = w.render_distance * 0.3
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.material_override = wind_mat
	w._flora_node.add_child(mmi)
	
	if OS.is_debug_build():
		print("[World] 🌿 Césped procedural: %d briznas con viento" % placed)


func _scatter_kenney_grass(ws: float) -> void:
	"""Modelos Kenney de grass como acentos decorativos (más grandes, menos densos)."""
	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var target_count: int = int(ws * ws * 0.008)
	var attempts: int = 0

	while placed < target_count and attempts < target_count * 6:
		attempts += 1
		var x: float = randf_range(4, ws - 4)
		var z: float = randf_range(4, ws - 4)
		if w._is_water(x, z): continue
		if Vector2(x, z).distance_to(Vector2(w._center.x, w._center.z)) < 12.0: continue
		var h: float = w.get_height(x, z)
		if h > w.hill_height * 0.82: continue
		var biome = w._get_biome(x, z)
		var prob: float = 0.0
		match biome:
			w.Biome.MEADOW: prob = 0.45
			w.Biome.FOREST: prob = 0.25
			w.Biome.PINE_FOREST: prob = 0.15
			w.Biome.WETLAND: prob = 0.35
			w.Biome.HIGHLANDS: prob = 0.10
		if randf() > prob: continue
		var scene_idx: int = randi() % w._grass_scenes.size()
		var sc: float = randf_range(0.5, 1.3)
		var rot_y: float = randf() * TAU
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc, sc * randf_range(0.8, 1.3), sc))
		var xform := Transform3D(basis, Vector3(x, h - 0.02, z))
		if not scene_transforms.has(scene_idx):
			scene_transforms[scene_idx] = []
		scene_transforms[scene_idx].append(xform)
		placed += 1

	var wind_shader := _create_wind_shader(0.4, 1.8)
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
		mmi.visibility_range_end = w.render_distance * 0.35
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.material_override = wind_shader
		w._flora_node.add_child(mmi)
	if OS.is_debug_build():
		print("[World] 🌿 Kenney grass: %d acentos decorativos" % placed)


func _create_grass_blade_mesh() -> Mesh:
	"""Crear mesh de una brizna de césped (2 tris cruzados)."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var blade_w: float = 0.06 # Ancho de la brizna
	var blade_h: float = 0.35 # Alto de la brizna
	
	# Quad 1: frente-atrás
	st.set_color(Color(0.3, 0.5, 0.15))
	st.set_normal(Vector3(1, 0, 0))
	st.add_vertex(Vector3(-blade_w, 0.0, 0.0))
	st.add_vertex(Vector3(blade_w, 0.0, 0.0))
	st.add_vertex(Vector3(0.0, blade_h, 0.0))
	
	# Quad 2: perpendicular (forma de X)
	st.set_color(Color(0.28, 0.48, 0.14))
	st.set_normal(Vector3(0, 0, 1))
	st.add_vertex(Vector3(0.0, 0.0, -blade_w))
	st.add_vertex(Vector3(0.0, 0.0, blade_w))
	st.add_vertex(Vector3(0.0, blade_h, 0.0))
	
	return st.commit()


func _scatter_flowers() -> void:
	if w._flower_scenes.is_empty(): return
	var ws: float = w.world_size * 2.0

	var scene_transforms: Dictionary = {}
	var placed: int = 0
	var groups: int = int(ws * ws * 0.0004) + randi_range(10, 20) # Escalar con mapa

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
	var target_count: int = int(ws * ws * 0.001) + randi_range(30, 60) # Escalar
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
	var target_count: int = int(ws * ws * 0.003) + randi_range(50, 100) # Escalar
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
		col = vec3(0.3, 0.5, 0.17);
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
