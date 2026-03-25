extends Node3D

@onready var world_generator: Node3D = $WorldGenerator
@onready var camera_rig: Node3D = $RTSCamera

func _ready() -> void:
	if OS.is_debug_build():
		print("═══════════════════════════════════════")
		print("  Medieval Village 3D — Iniciando...")
		print("═══════════════════════════════════════")
	
	var sm = get_node_or_null("/root/SaveManager")
	var is_loading_save: bool = sm != null and sm._pending_load_slot >= 0
	
	if is_loading_save and world_generator:
		var save_seed: int = sm.get_save_seed(sm._pending_load_slot)
		if save_seed > 0:
			world_generator.master_seed = save_seed
			seed(save_seed)
			if OS.is_debug_build():
				pass # print("[Main] 🔄 Cargando partida — Seed restaurado: %d" % save_seed)
		var save_center: Vector3 = sm.get_save_center(sm._pending_load_slot)
		if save_center != Vector3.ZERO:
			world_generator._center = save_center
			if OS.is_debug_build():
				pass # print("[Main] 🏕️ Centro restaurado: (%.0f, %.0f)" % [save_center.x, save_center.z])
	
	if world_generator and world_generator.has_method("generate_world"):
		await world_generator.generate_world()
	
	if camera_rig and world_generator:
		var center: Vector3 = world_generator.get_center()
		camera_rig.position = Vector3(center.x, 0, center.z)
	
	if has_node("/root/Services"):
		Services.refresh()
	# TreeManager se inicializa más abajo, DESPUÉS de generate_deferred_flora()
	var bpm = get_node_or_null("BerryPatchManager")
	if bpm and bpm.has_method("initialize"):
		bpm.initialize()
	var rm = get_node_or_null("RockManager")
	if rm and rm.has_method("initialize"):
		rm.initialize()
	var farm_mgr = get_node_or_null("FarmManager")
	if farm_mgr and farm_mgr.has_method("initialize"):
		farm_mgr.initialize()
	
	var weather = get_node_or_null("WeatherSystem")
	if not weather:
		var WeatherScript = load("res://scripts/world/Atmosfera/WeatherSystem.gd")
		if WeatherScript:
			weather = Node3D.new()
			weather.set_script(WeatherScript)
			weather.name = "WeatherSystem"
			add_child(weather)
	
	var bm = get_node_or_null("BuildingManager")
	
	if is_loading_save:
		if bm and bm.has_method("initialize_world_ref"):
			bm.initialize_world_ref()
		
		var slot: int = sm._pending_load_slot
		sm._pending_load_slot = -1
		sm._pending_load_timer = -1.0
		if slot >= 0:
			await get_tree().process_frame
			await sm.load_game(slot)
			if OS.is_debug_build():
				pass # print("[Main] ✅ Partida cargada inmediatamente (sin delay)")
		else:
			if OS.is_debug_build():
				pass # print("[Main] ⚠️ No hay slot de carga pendiente, ignorando")
	else:
		if bm and bm.has_method("initialize"):
			bm.initialize()
		var vm = get_node_or_null("VillagerManager")
		if vm and vm.has_method("initialize"):
			vm.initialize()
		await get_tree().process_frame
		_spawn_starting_piles()
		_reset_global_resources()
	
	var nav_gen = get_node_or_null("NavMeshGenerator")
	if not nav_gen:
		var NavScript = load("res://scripts/world/NavMeshGenerator.gd")
		if NavScript:
			nav_gen = Node3D.new()
			nav_gen.set_script(NavScript)
			nav_gen.name = "NavMeshGenerator"
			add_child(nav_gen)
	if nav_gen and nav_gen.has_method("initialize"):
		await nav_gen.initialize()
	
	var ui_theme = get_node_or_null("/root/UITheme")
	if ui_theme and ui_theme.theme:
		var hud = get_node_or_null("HUD")
		if hud:
			for child in hud.get_children():
				if child is Control:
					child.theme = ui_theme.theme
					break
	
	var alarm = get_node_or_null("AlarmSystem")
	if alarm and alarm.has_method("initialize"):
		alarm.initialize()
	
	var gate_ctrl = get_node_or_null("GateController")
	if not gate_ctrl:
		var GateScript = load("res://scripts/buildings/GateController.gd")
		if GateScript:
			gate_ctrl = Node.new()
			gate_ctrl.set_script(GateScript)
			gate_ctrl.name = "GateController"
			add_child(gate_ctrl)
	
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo:
		lo.hide_loading()
	
	var gfx = get_node_or_null("/root/GraphicsConfig")
	if gfx:
		gfx.apply_to_environment()
	
	if world_generator and world_generator.has_method("generate_deferred_flora"):
		world_generator.generate_deferred_flora()
	
	# TreeManager DEBE inicializarse DESPUÉS de que TreeDecoration cree los MultiMeshes
	var tm = get_node_or_null("TreeManager")
	if tm and tm.has_method("initialize"):
		tm.initialize()

func _reset_global_resources() -> void:
	"""Todo en cero — los recursos están en pilas en el suelo."""
	var gm = get_node_or_null("/root/GameManager3D")
	if not gm: return
	gm.resources["wood"] = 0
	gm.resources["stone"] = 0
	gm.resources["food"] = 0
	gm.resources["gold"] = 0
	gm.resources["berries"] = 0
	gm.resources["water"] = 0
	gm.resources_changed.emit(gm.resources)
	if OS.is_debug_build():
		print("[Main] 💰 Camp vacío — todo en pilas en el suelo")

func _spawn_starting_piles() -> void:
	"""Pilas iniciales: materiales y comida en el suelo cerca del camp."""
	if not world_generator: return
	var camp_pos: Vector3 = world_generator.get_center()
	camp_pos.y = world_generator.get_height(camp_pos.x, camp_pos.z)
	
	create_pile("🪵", "wood", 50, camp_pos + Vector3(-5.0, 0, 2.0))
	create_pile("🪵", "wood", 50, camp_pos + Vector3(-4.0, 0, 4.0))
	create_pile("🪵", "wood", 50, camp_pos + Vector3(-6.0, 0, 3.0))
	create_pile("🪨", "stone", 50, camp_pos + Vector3(5.0, 0, 2.0))
	create_pile("🪨", "stone", 50, camp_pos + Vector3(4.0, 0, 4.0))
	create_pile("🪨", "stone", 50, camp_pos + Vector3(6.0, 0, 3.0))
	
	create_pile("🍖", "smoked_meat", 25, camp_pos + Vector3(3.0, 0, -3.5))
	create_pile("🍞", "bread", 25, camp_pos + Vector3(2.0, 0, -5.5))
	create_pile("🍖", "smoked_meat", 25, camp_pos + Vector3(1.0, 0, -4.5))
	create_pile("🍞", "bread", 25, camp_pos + Vector3(0.0, 0, -3.0))
	
	if OS.is_debug_build():
		print("[Main] 📦 DEBUG: Pilas Prueba 10+11 — 🪵150 🪨150 🍖🍞100 | 6 aldeanos")
		# _debug_test_smokehouse()  # DEV: desactivado

func create_pile(icon: String, res_type: String, amount: int, pos: Vector3) -> void:
	"""Crear una pila de recursos visible en el mundo. Usado por Main y SaveManager."""
	var pile := Node3D.new()
	pile.name = "Pile_%s" % res_type
	if world_generator:
		pos.y = world_generator.get_height(pos.x, pos.z)
	pile.position = pos
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
	
	const MODEL_PATHS: Dictionary = {
		"wood": "res://assets/resources/wood_pile.glb",
		"stone": "res://assets/resources/stone_pile.glb",
		"berries": "res://assets/resources/berries_pile.glb",
		"apple": "res://assets/resources/apple_pile.glb",
		"smoked_meat": "res://assets/resources/meat_pile.glb",
		"raw_meat": "res://assets/resources/meat_pile.glb",
		"vegetable": "res://assets/resources/vegetable_pile.glb",
		"bread": "res://assets/resources/bread_pile.glb",
	}
	const SCALE_MAP: Dictionary = {"wood": 1.5, "stone": 1.3}
	const FALLBACK_COLORS: Dictionary = {
		"wood": Color(0.45, 0.3, 0.15),
		"stone": Color(0.5, 0.5, 0.52),
		"berries": Color(0.4, 0.15, 0.5),
		"apple": Color(0.8, 0.2, 0.15),
		"smoked_meat": Color(0.6, 0.3, 0.15),
		"vegetable": Color(0.3, 0.6, 0.2),
		"bread": Color(0.7, 0.55, 0.3),
	}
	
	var model_path: String = MODEL_PATHS.get(res_type, "")
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * SCALE_MAP.get(res_type, 1.2)
			pile.add_child(model)
	else:
		var item := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.1
		item.mesh = mesh
		item.position.y = 0.1
		var mat := StandardMaterial3D.new()
		mat.albedo_color = FALLBACK_COLORS.get(res_type, Color(0.5, 0.4, 0.3))
		item.material_override = mat
		pile.add_child(item)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
	lbl.position.y = 0.6
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	add_child(pile)

func _debug_test_smokehouse() -> void:
	"""TEST: Granero(20 raw_meat) + Almacén(30 carbón) + Ahumadero
	Verifica el ciclo completo: fetch → ahuma → entrega smoked_meat al granero."""
	print("")
	print("████████████████████████████████████████████")
	print("  🧪 TEST AHUMADERO — CICLO COMPLETO")
	print("████████████████████████████████████████████")

	var bm = get_node_or_null("BuildingManager")
	var vm = get_node_or_null("VillagerManager")
	var gm = get_node_or_null("/root/GameManager3D")
	if not bm or not vm or not gm:
		print("[🧪] ❌ Faltan managers — abortando")
		return

	var camp: Vector3 = world_generator.get_center() if world_generator else Vector3.ZERO
	camp.y = world_generator.get_height(camp.x, camp.z) if world_generator else 0

	# ── 1. GRANERO con 20 raw_meat ───────────────────────────────────────
	var gran_pos := camp + Vector3(8, 0, 0)
	if world_generator: gran_pos.y = world_generator.get_height(gran_pos.x, gran_pos.z)
	var granary = bm._register_building("granary", gran_pos)
	granary.stored["raw_meat"] = 20
	gm.recalc_resources()
	print("[🧪] ✅ GRANERO → 🥩×20 raw_meat  en (%.0f, %.0f)" % [gran_pos.x, gran_pos.z])
	print("[🧪]    (aquí depositan los cazadores — y aquí entregará el ahumador)")

	# ── 2. ALMACÉN con 30 carbón ─────────────────────────────────────────
	var store_pos := camp + Vector3(10, 0, -4)
	if world_generator: store_pos.y = world_generator.get_height(store_pos.x, store_pos.z)
	var storehouse = bm._register_building("storehouse", store_pos)
	storehouse.stored["charcoal"] = 30
	gm.recalc_resources()
	print("[🧪] ✅ ALMACÉN → 🔥×30 carbón  en (%.0f, %.0f)" % [store_pos.x, store_pos.z])
	print("[🧪]    (aquí deposita el horno de carbón)")

	# ── 3. AHUMADERO ─────────────────────────────────────────────────────
	var smoke_pos := camp + Vector3(4, 0, 5)
	if world_generator: smoke_pos.y = world_generator.get_height(smoke_pos.x, smoke_pos.z)
	var smokehouse = bm._register_building("smokehouse", smoke_pos)
	print("[🧪] ✅ AHUMADERO → vacío  en (%.0f, %.0f)" % [smoke_pos.x, smoke_pos.z])

	# ── 4. Asignar aldeano ────────────────────────────────────────────────
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var assigned: bool = false
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.job != "idle": continue
		v.job = "smoker"
		v.workplace_ref = smokehouse
		print("[🧪] ✅ '%s' asignado como smoker" % v.villager_name)
		assigned = true
		break

	if not assigned:
		print("[🧪] ⚠️  Sin aldeano idle — prueba luego")

	print("")
	print("  📋 ESTADO INICIAL:")
	print("  granary:    %s" % str(granary.stored))
	print("  storehouse: %s" % str(storehouse.stored))
	print("  smokehouse: %s" % str(smokehouse.stored))
	print("")
	print("  ▶ FLUJO ESPERADO:")
	print("  1) Va al granero  → recoge 🥩×2 raw_meat")
	print("  2) Va al almacén  → recoge 🔥×1 carbón")
	print("  3) Deposita en el ahumadero")
	print("  4) Ahuma durante 20s ⏱")
	print("  5) Produce 🥓×2 smoked_meat")
	print("  6) Recoge la carne ahumada")
	print("  7) La lleva al granero y la deposita")
	print("  8) Repite el ciclo")
	print("████████████████████████████████████████████")
	print("")
