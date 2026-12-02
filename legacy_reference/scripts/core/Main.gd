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
	if is_loading_save:
		# Main se hace cargo de la carga cuando el mundo esté generado: se apaga el
		# temporizador de respaldo de SaveManager, que a veces ganaba la carrera y
		# cargaba sobre un mundo sin alturas.
		sm._pending_load_timer = -1.0
	
	if is_loading_save and world_generator:
		var save_size: float = sm.get_save_world_size(sm._pending_load_slot)
		if save_size > 0.0 and "world_size" in world_generator:
			world_generator.world_size = int(save_size)
		if "home_island_scale" in world_generator:
			world_generator.home_island_scale = sm.get_save_island_scale(sm._pending_load_slot)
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
	
	var _svc := get_node_or_null("/root/Services")
	if _svc:
		_svc.refresh()

	# ── Actualizar barra: fase post-generación ──────────────────────
	var _lo_main = get_node_or_null("/root/LoadingOverlay")
	if _lo_main and _lo_main.has_method("update_phase"):
		_lo_main.update_phase("Inicializando gestores...", 0.96)
	await get_tree().process_frame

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
	var boat_mgr = get_node_or_null("BoatManager")
	if boat_mgr and boat_mgr.has_method("initialize"):
		boat_mgr.initialize()
	print("[PERF] Managers (berry/deer/rock/farm/boat): %d ms" % (Time.get_ticks_msec() - _t_mgrs))
	
	var tide = get_node_or_null("TideSystem")
	if not tide:
		tide = TideSystem.new()
		tide.name = "TideSystem"
		add_child(tide)
	if get_node_or_null("StoryDirector") == null:
		var story := StoryDirector.new()
		story.name = "StoryDirector"
		add_child(story)
	if get_node_or_null("WorldEvents") == null:
		var we := WorldEvents.new()
		we.name = "WorldEvents"
		add_child(we)
	if get_node_or_null("SettlementSystem") == null:
		var settle := SettlementSystem.new()
		settle.name = "SettlementSystem"
		add_child(settle)
	if get_node_or_null("SaltCouncil") == null:
		var council := SaltCouncil.new()
		council.name = "SaltCouncil"
		add_child(council)
	if get_node_or_null("HygieneSystem") == null:
		var hyg := HygieneSystem.new()
		hyg.name = "HygieneSystem"
		add_child(hyg)
	if get_node_or_null("ForestrySystem") == null:
		var forest := ForestrySystem.new()
		forest.name = "ForestrySystem"
		add_child(forest)
	if get_node_or_null("HeatingSystem") == null:
		var heat := HeatingSystem.new()
		heat.name = "HeatingSystem"
		add_child(heat)
	if get_node_or_null("EdictSystem") == null:
		var edicts := EdictSystem.new()
		edicts.name = "EdictSystem"
		add_child(edicts)
	if get_node_or_null("Chronicle") == null:
		var chron := Chronicle.new()
		chron.name = "Chronicle"
		add_child(chron)
	if get_node_or_null("Mourning") == null:
		var mourn := Mourning.new()
		mourn.name = "Mourning"
		add_child(mourn)
	if get_node_or_null("SettlementTiers") == null:
		var tiers := SettlementTiers.new()
		tiers.name = "SettlementTiers"
		add_child(tiers)
	if get_node_or_null("Presagios") == null:
		var pres := Presagios.new()
		pres.name = "Presagios"
		add_child(pres)
	if get_node_or_null("Legacy") == null:
		var leg := Legacy.new()
		leg.name = "Legacy"
		add_child(leg)
	if get_node_or_null("Endings") == null:
		var fin := Endings.new()
		fin.name = "Endings"
		add_child(fin)
	if get_node_or_null("NereaStory") == null:
		var ner := NereaStory.new()
		ner.name = "NereaStory"
		add_child(ner)
	if get_node_or_null("IslandRegions") == null:
		var reg := IslandRegions.new()
		reg.name = "IslandRegions"
		add_child(reg)
	if get_node_or_null("RegionsPanel") == null:
		var regp := RegionsPanel.new()
		regp.name = "RegionsPanel"
		add_child(regp)
	if get_node_or_null("ControlsPanel") == null:
		var ctl := ControlsPanel.new()
		ctl.name = "ControlsPanel"
		add_child(ctl)
	if get_node_or_null("FirstStepsPanel") == null:
		var fsp := FirstStepsPanel.new()
		fsp.name = "FirstStepsPanel"
		add_child(fsp)
	if get_node_or_null("Army") == null:
		var army := Army.new()
		army.name = "Army"
		add_child(army)
	if get_node_or_null("FarmAnimals") == null:
		var fa := FarmAnimals.new()
		fa.name = "FarmAnimals"
		add_child(fa)
	if get_node_or_null("RivalLord") == null:
		var rival := RivalLord.new()
		rival.name = "RivalLord"
		add_child(rival)
	if get_node_or_null("ArmyPanel") == null:
		var armp := ArmyPanel.new()
		armp.name = "ArmyPanel"
		add_child(armp)
	if get_node_or_null("Bonds") == null:
		var bonds := Bonds.new()
		bonds.name = "Bonds"
		add_child(bonds)
	if get_node_or_null("Saberes") == null:
		var sab := Saberes.new()
		sab.name = "Saberes"
		add_child(sab)
	if get_node_or_null("BrumaExpeditions") == null:
		var bex := BrumaExpeditions.new()
		bex.name = "BrumaExpeditions"
		add_child(bex)
	if get_node_or_null("RallyBanner") == null:
		var banner := RallyBanner.new()
		banner.name = "RallyBanner"
		add_child(banner)
	var lighthouses = get_node_or_null("LighthouseSystem")
	if not lighthouses:
		lighthouses = LighthouseSystem.new()
		lighthouses.name = "LighthouseSystem"
		add_child(lighthouses)

	var _t_weather := Time.get_ticks_msec()
	var weather = get_node_or_null("WeatherSystem")
	if not weather:
		var WeatherScript = load("res://scripts/world/Atmosfera/WeatherSystem.gd")
		if WeatherScript:
			weather = Node3D.new()
			weather.set_script(WeatherScript)
			weather.name = "WeatherSystem"
			add_child(weather)
	print("[PERF] WeatherSystem: %d ms" % (Time.get_ticks_msec() - _t_weather))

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
	print("[PERF] SeasonVisuals: %d ms" % (Time.get_ticks_msec() - _t_season))
	
	var bm = get_node_or_null("BuildingManager")
	
	# Regiones de la isla (SALMAR_GUERRA.md): se arman con el mundo ya generado y
	# antes de cargar una partida, que después pisa los dueños y la influencia.
	var _t_reg := Time.get_ticks_msec()
	var regions_node = get_node_or_null("IslandRegions")
	if regions_node and world_generator:
		regions_node.build(world_generator.get_center())
	print("[PERF] Regiones: %d ms" % (Time.get_ticks_msec() - _t_reg))
	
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
		print("[PERF] Village + Pilas: %d ms" % (Time.get_ticks_msec() - _t_village))
	
	var _faros = get_node_or_null("LighthouseSystem")
	if _faros and _faros.has_method("initialize"):
		_faros.initialize(is_loading_save)

	if _lo_main and _lo_main.has_method("update_phase"):
		_lo_main.update_phase("Generando malla de navegación...", 0.98)
	await get_tree().process_frame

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
	print("[PERF] NavMesh: %d ms" % (Time.get_ticks_msec() - _t_nav))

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
	print("[PERF] Clouds: %d ms" % (Time.get_ticks_msec() - _t_clouds))
	
	if world_generator and world_generator.has_method("generate_deferred_flora"):
		world_generator.generate_deferred_flora()
	
	# TreeManager DEBE inicializarse DESPUÉS de que TreeDecoration cree los MultiMeshes
	var _t_tm := Time.get_ticks_msec()
	var tm = get_node_or_null("TreeManager")
	if tm and tm.has_method("initialize"):
		tm.initialize()
	print("[PERF] TreeManager: %d ms" % (Time.get_ticks_msec() - _t_tm))

	# Paisaje sonoro (ambientes y efectos sintetizados: tools/audio/salmar_sonidos.py)
	if not has_node("SoundScape"):
		var ss := Node.new()
		ss.set_script(load("res://scripts/audio/SoundScape.gd"))
		ss.name = "SoundScape"
		add_child(ss)
	# Música: una pieza por estación con silencios largos entre medio, y el bucle de
	# velas negras cuando hay amenaza (tools/audio/salmar_musica.py)
	if not has_node("MusicManager"):
		var mm := Node.new()
		mm.set_script(load("res://scripts/audio/MusicManager.gd"))
		mm.name = "MusicManager"
		add_child(mm)

	# Detalle del suelo (matas, helechos, flores, rocas): después de los árboles,
	# porque se reparte según dónde hay bosque, borde o claro.
	if world_generator and not world_generator.has_node("GroundDetail"):
		var gd := Node3D.new()
		gd.set_script(load("res://scripts/world/terrain/ground_detail.gd"))
		gd.name = "GroundDetail"
		world_generator.add_child(gd)
		gd.initialize(world_generator)

	# Los del Segundo Barco (SALMAR_GUERRA.md, fase 3): con el mundo, las regiones, la
	# partida y el pasto listos, funda su aldea si todavía no existe y despeja el suelo.
	var rival_node = get_node_or_null("RivalLord")
	if rival_node and rival_node.has_method("ensure_founded"):
		rival_node.ensure_founded()
	# Los animales de la aldea salen de lo construido (no se guardan).
	var fa_node = get_node_or_null("FarmAnimals")
	if fa_node: fa_node.sync()

	print("[PERF] ══ TOTAL Main._ready(): %d ms ══" % (Time.get_ticks_msec() - _main_start))




func _unhandled_input(event: InputEvent) -> void:
	var lord_mode = get_node_or_null("LordMode")
	var lord_active: bool = lord_mode and lord_mode.get("is_active") == true
	if lord_active: return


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
	# Los recursos globales se calculan de lo guardado en edificios: sin recalcular,
	# el HUD mostraba 0 aunque el almacén inicial tuviera 300 de madera y piedra.
	if gm.has_method("recalc_resources"):
		gm.recalc_resources()
	gm.resources_changed.emit(gm.resources)
	if OS.is_debug_build():
		print("[Main] 💰 Camp vacío — todo en pilas en el suelo")

func _spawn_starting_piles() -> void:
	"""Pilas iniciales: materiales y comida en el suelo cerca del camp."""
	if not world_generator: return
	var camp_pos: Vector3 = world_generator.get_center()
	camp_pos.y = world_generator.get_height(camp_pos.x, camp_pos.z)
	
	var bm = get_node_or_null("BuildingManager")
	var gm = get_node_or_null("/root/GameManager3D")
	# Atajo de desarrollo (antes siempre activo): almacén con 300 de todo y muelle.
	if ProjectSettings.get_setting("game/debug/testing_start", false) and bm:
		var store_pos := camp_pos + Vector3(8.0, 0, 0)
		store_pos.y = world_generator.get_height(store_pos.x, store_pos.z)
		var store_building = bm._register_building("storehouse", store_pos)
		store_building.stored["wood"] = 300
		store_building.stored["stone"] = 300
		store_building.stored["iron_ore"] = 300
		store_building.stored["gold_ore"] = 100
		var dock_pos := _find_nearest_beach(camp_pos)
		if dock_pos != Vector3.ZERO:
			var dock_building = bm._register_building("dock", dock_pos)
			dock_building.stored["planks"] = 100
			dock_building.stored["iron_ingot"] = 30
			dock_building.stored["tools"] = 15
		if gm:
			gm.recalc_resources()

	# Salmar: lo que se rescató del naufragio, en el suelo junto a la fogata.
	create_pile("🪵", "wood",        60, camp_pos + Vector3(4.0, 0, 3.0))
	create_pile("🪨", "stone",       40, camp_pos + Vector3(-4.0, 0, 3.5))
	create_pile("🍖", "smoked_meat", 25, camp_pos + Vector3(3.0, 0, -3.5))
	create_pile("🍞", "bread",       25, camp_pos + Vector3(2.0, 0, -5.5))

	# La caja que el jugador elige salvar (OpeningScenario).
	var opening := OpeningScenario.new()
	opening.name = "OpeningScenario"
	add_child(opening)
	opening.start(camp_pos)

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

func _find_nearest_beach(from: Vector3) -> Vector3:
	"""Busca la playa más cercana caminando desde 'from' en 8 direcciones radiales.
	Retorna un punto en la orilla (tierra firme, justo antes del agua)."""
	if not world_generator:
		return Vector3.ZERO
	var sl: float = world_generator.sea_level
	var best_pos := Vector3.ZERO
	var best_dist: float = INF
	# 8 direcciones: N, NE, E, SE, S, SW, W, NW
	var dirs: Array[Vector2] = [
		Vector2(0, -1), Vector2(0.7, -0.7), Vector2(1, 0), Vector2(0.7, 0.7),
		Vector2(0, 1),  Vector2(-0.7, 0.7), Vector2(-1, 0), Vector2(-0.7, -0.7),
	]
	for dir in dirs:
		var d3 := Vector3(dir.x, 0, dir.y).normalized()
		# Caminar en pasos de 3m hasta 200m
		for step in range(5, 200, 3):
			var test_pos := from + d3 * float(step)
			var h: float = world_generator.get_height(test_pos.x, test_pos.z)
			# Zona de playa: altura entre sea_level y sea_level + 2.5m 
			if h >= sl and h <= sl + 2.5:
				# Verificar que un poco más adelante sea agua (confirmar que es costa)
				var water_check := test_pos + d3 * 8.0
				var wh: float = world_generator.get_height(water_check.x, water_check.z)
				if wh < sl:
					# Retroceder un poco para quedar en tierra firme
					var shore_pos := test_pos - d3 * 2.0
					shore_pos.y = world_generator.get_height(shore_pos.x, shore_pos.z)
					var dist_sq: float = from.distance_squared_to(shore_pos)
					if dist_sq < best_dist:
						best_dist = dist_sq
						best_pos = shore_pos
					break  # No seguir en esta dirección
	return best_pos
