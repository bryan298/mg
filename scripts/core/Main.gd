extends Node3D

@onready var world_generator: Node3D = $WorldGenerator
@onready var camera_rig: Node3D = $RTSCamera

func _ready() -> void:
	var _main_start := Time.get_ticks_msec()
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
		var save_center: Vector3 = sm.get_save_center(sm._pending_load_slot)
		if save_center != Vector3.ZERO:
			world_generator._center = save_center
	if world_generator and world_generator.has_method("generate_world"):
		await world_generator.generate_world()
	
	if camera_rig and world_generator:
		var center: Vector3 = world_generator.get_center()
		camera_rig.position = Vector3(center.x, 0, center.z)
	
	if has_node("/root/Services"):
		Services.refresh()

	var _t_mgrs := Time.get_ticks_msec()
	var bpm = get_node_or_null("BerryPatchManager")
	if bpm and bpm.has_method("initialize"):
		bpm.initialize()
	var dm = get_node_or_null("DeerManager")
	if dm and dm.has_method("initialize"):
		dm.initialize()
	var rm = get_node_or_null("RockManager")
	if rm and rm.has_method("initialize"):
		rm.initialize()
	var farm_mgr = get_node_or_null("FarmManager")
	if farm_mgr and farm_mgr.has_method("initialize"):
		farm_mgr.initialize()
	if OS.is_debug_build():
		print("[PERF] 📦 Managers (berry/deer/rock/farm): %d ms" % (Time.get_ticks_msec() - _t_mgrs))
	
	var _t_weather := Time.get_ticks_msec()
	var weather = get_node_or_null("WeatherSystem")
	if not weather:
		var WeatherScript = load("res://scripts/world/Atmosfera/WeatherSystem.gd")
		if WeatherScript:
			weather = Node3D.new()
			weather.set_script(WeatherScript)
			weather.name = "WeatherSystem"
			add_child(weather)
	if OS.is_debug_build():
		print("[PERF] 🌤️ WeatherSystem: %d ms" % (Time.get_ticks_msec() - _t_weather))
	
	# ── OceanManager (después de WeatherSystem para integración de tormentas) ──
	var _t_ocean := Time.get_ticks_msec()
	var ocean_mgr = get_node_or_null("OceanManager")
	if not ocean_mgr:
		var OceanScript = load("res://scripts/ocean/OceanManager.gd")
		if OceanScript:
			ocean_mgr = Node3D.new()
			ocean_mgr.set_script(OceanScript)
			ocean_mgr.name = "OceanManager"
			add_child(ocean_mgr)
	if ocean_mgr and ocean_mgr.has_method("initialize"):
		ocean_mgr.initialize(world_generator)
	if OS.is_debug_build():
		print("[PERF] 🌊 OceanManager init: %d ms" % (Time.get_ticks_msec() - _t_ocean))
	
	var _t_season := Time.get_ticks_msec()
	var season_vis = get_node_or_null("SeasonVisuals")
	if not season_vis:
		var SeasonVisScript = load("res://scripts/world/Atmosfera/SeasonVisuals.gd")
		if SeasonVisScript:
			season_vis = Node.new()
			season_vis.set_script(SeasonVisScript)
			season_vis.name = "SeasonVisuals"
			add_child(season_vis)
		else:
			push_error("Main.gd: no se pudo cargar SeasonVisuals.gd")
	if OS.is_debug_build():
		print("[PERF] 🌿 SeasonVisuals: %d ms" % (Time.get_ticks_msec() - _t_season))
	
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
	else:
		var _t_village := Time.get_ticks_msec()
		if bm and bm.has_method("initialize"):
			bm.initialize()
		var vm = get_node_or_null("VillagerManager")
		if vm and vm.has_method("initialize"):
			vm.initialize()
		await get_tree().process_frame
		_spawn_starting_piles()
		_reset_global_resources()
		if OS.is_debug_build():
			print("[PERF] 🏘️ Village + Pilas: %d ms" % (Time.get_ticks_msec() - _t_village))
	
	var _t_nav := Time.get_ticks_msec()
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
	if OS.is_debug_build():
		print("[PERF] 🧭 NavMeshGenerator: %d ms" % (Time.get_ticks_msec() - _t_nav))

	# ── OceanNavMesh (capa 2) — rutas marítimas entre islas ────────
	var _t_ocean_nav := Time.get_ticks_msec()
	var ocean_nav = get_node_or_null("OceanNavMesh")
	if not ocean_nav:
		var OceanNavScript = load("res://scripts/ocean/OceanNavMeshGenerator.gd")
		if OceanNavScript:
			ocean_nav = Node3D.new()
			ocean_nav.set_script(OceanNavScript)
			ocean_nav.name = "OceanNavMesh"
			add_child(ocean_nav)
	if ocean_nav and ocean_nav.has_method("initialize"):
		await ocean_nav.initialize(world_generator)
	if OS.is_debug_build():
		print("[PERF] 🌊 OceanNavMesh: %d ms" % (Time.get_ticks_msec() - _t_ocean_nav))

	# ── Barco (Boat3D) — spawna en la costa de la isla principal ────
	var BoatScript = load("res://scripts/ocean/Boat3D.gd")
	if BoatScript and world_generator:
		var boat := CharacterBody3D.new()
		boat.set_script(BoatScript)
		boat.name = "PlayerBoat"
		add_child(boat)
		# Muelle: costa Este de la isla (+80m desde el centro, sobre el mar)
		var island_center: Vector3 = world_generator.get_center()
		var dock_x: float = island_center.x + 80.0
		var dock_z: float = island_center.z
		var dock_h: float = world_generator.sea_level if "sea_level" in world_generator else 0.0
		boat.global_position = Vector3(dock_x, dock_h, dock_z)
		if boat.has_method("set_dock_position"):
			boat.set_dock_position(Vector3(dock_x, dock_h, dock_z))
		if OS.is_debug_build():
			print("[Boat] 🚢 Barco spawneado en muelle (%.0f, %.1f, %.0f)" % [dock_x, dock_h, dock_z])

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
	
	var _t_clouds := Time.get_ticks_msec()
	var cloud_dec = get_node_or_null("CloudDecoration")
	if cloud_dec and cloud_dec.has_method("initialize"):
		cloud_dec.initialize(world_generator)
	if OS.is_debug_build():
		print("[PERF] ☁️ Nubes: %d ms" % (Time.get_ticks_msec() - _t_clouds))

	
	if world_generator and world_generator.has_method("generate_deferred_flora"):
		world_generator.generate_deferred_flora()
	
	# TreeManager DEBE inicializarse DESPUÉS de que TreeDecoration cree los MultiMeshes
	var tm = get_node_or_null("TreeManager")
	if tm and tm.has_method("initialize"):
		tm.initialize()

	print("═══════════════════════════════════════")
	print("  ⏱️ TOTAL ARRANQUE REAL: %.1f segundos" % (float(Time.get_ticks_msec() - _main_start) / 1000.0))
	print("═══════════════════════════════════════")

	# ── Conectar señal de edificios para integración del muelle ─────
	var bm_node = get_node_or_null("BuildingManager")
	if bm_node and bm_node.has_signal("building_placed"):
		bm_node.building_placed.connect(_on_building_placed)

func _on_building_placed(building) -> void:
	## Cuando se construye un dock, atraca el barco en su extremo.
	if not building or building.get("type", "") != "dock":
		return
	var dock_pos: Vector3 = building.position
	# El muelle se extiende 8m en +Z local → usar la rotación del node visual
	var boat = get_node_or_null("PlayerBoat")
	if not boat:
		return
	# Extremo del muelle = dock_pos + 8m en dirección frontal del edificio
	# Si el node tiene rotación, rotamos el offset; si no, solo +Z
	var dock_node: Node3D = building.get("node", null)
	var forward := Vector3.FORWARD  # -Z en Godot = dirección "frente"
	if dock_node and is_instance_valid(dock_node):
		forward = -dock_node.global_basis.z  ## dirección del muelle
	var boat_pos: Vector3 = dock_pos + forward * 9.0  ## 9m = extremo del muelle + 1m al agua
	boat_pos.y = dock_pos.y  # el barco se snapeará al océano en su _physics_process
	if boat.has_method("set_dock_position"):
		boat.set_dock_position(dock_pos)
	boat.global_position = boat_pos
	if OS.is_debug_build():
		print("[Dock] ⚓ Muelle construido — barco atrácado en (%.0f, %.1f, %.0f)" % [
			boat_pos.x, boat_pos.y, boat_pos.z])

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
	
	# ── TESTING: Almacén pre-construido con recursos ──────────────
	var bm = get_node_or_null("BuildingManager")
	if bm:
		var store_pos := camp_pos + Vector3(8.0, 0, 0)
		store_pos.y = world_generator.get_height(store_pos.x, store_pos.z)
		var store_building = bm._register_building("storehouse", store_pos)
		store_building.stored["wood"] = 300
		store_building.stored["stone"] = 300
		store_building.stored["iron_ore"] = 300
		store_building.stored["gold_ore"] = 100
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.recalc_resources()
		print("[Main] 🧪 TESTING — Almacén pre-construido: 🪵300 🪨300 ⛏️300 ✨100")
	# ── FIN TESTING ───────────────────────────────────────────────
	
	# Solo comida en el suelo para que la recojan
	create_pile("🍖", "smoked_meat", 20, camp_pos + Vector3(3.0, 0, -3.5))
	create_pile("🍞", "bread",       20, camp_pos + Vector3(2.0, 0, -5.5))
	
	if OS.is_debug_build():
		print("[Main] 📦 Pilas iniciales — 🍖20 🍞20 (materiales en almacén)")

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
