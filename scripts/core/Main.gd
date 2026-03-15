extends Node3D
## ═══════════════════════════════════════════════════════════
##  Main.gd — Escena principal del juego 3D
##  Soporta: juego nuevo Y carga de partida
## ═══════════════════════════════════════════════════════════

@onready var world_generator: Node3D = $WorldGenerator
@onready var camera_rig: Node3D = $RTSCamera

func _ready() -> void:
	if OS.is_debug_build():
		print("═══════════════════════════════════════")
		print("  Medieval Village 3D — Iniciando...")
		print("═══════════════════════════════════════")
	
	# ── Detectar si hay una partida pendiente de cargar ──
	var sm = get_node_or_null("/root/SaveManager")
	var is_loading_save: bool = sm != null and sm._pending_load_slot >= 0
	
	# Si estamos cargando, usar el seed y center del save ANTES de generar mundo
	if is_loading_save and world_generator:
		var save_seed: int = sm.get_save_seed(sm._pending_load_slot)
		if save_seed > 0:
			world_generator.master_seed = save_seed
			seed(save_seed)
			if OS.is_debug_build():
				print("[Main] 🔄 Cargando partida — Seed restaurado: %d" % save_seed)
		# Bug #113 fix: restaurar posición del centro del campamento
		var save_center: Vector3 = sm.get_save_center(sm._pending_load_slot)
		if save_center != Vector3.ZERO:
			world_generator._center = save_center
			if OS.is_debug_build():
				print("[Main] 🏕️ Centro restaurado: (%.0f, %.0f)" % [save_center.x, save_center.z])
	
	# 1. Generar mundo PRIMERO (async con loading bar real)
	if world_generator and world_generator.has_method("generate_world"):
		await world_generator.generate_world()
	
	# 2. Posicionar cámara en el campamento (mundo ya existe)
	if camera_rig and world_generator:
		var center: Vector3 = world_generator.get_center()
		camera_rig.position = Vector3(center.x, 0, center.z)
	
	# 3. Inicializar managers que dependen del mundo YA GENERADO
	# Primero: refrescar ServiceLocator para que todos los managers lo usen
	if has_node("/root/Services"):
		Services.refresh()
	var tm = get_node_or_null("TreeManager")
	if tm and tm.has_method("initialize"):
		tm.initialize()
	var bpm = get_node_or_null("BerryPatchManager")
	if bpm and bpm.has_method("initialize"):
		bpm.initialize()
	var rm = get_node_or_null("RockManager")
	if rm and rm.has_method("initialize"):
		rm.initialize()
	var farm_mgr = get_node_or_null("FarmManager")
	if farm_mgr and farm_mgr.has_method("initialize"):
		farm_mgr.initialize()
	
	# 3.5. Inicializar sistema de clima (lluvia real)
	var weather = get_node_or_null("WeatherSystem")
	if not weather:
		var WeatherScript = load("res://scripts/world/WeatherSystem.gd")
		if WeatherScript:
			weather = Node3D.new()
			weather.set_script(WeatherScript)
			weather.name = "WeatherSystem"
			add_child(weather)
	
	# 4. Inicializar BuildingManager
	var bm = get_node_or_null("BuildingManager")
	
	if is_loading_save:
		# ── CARGA DE PARTIDA ──
		# Bug #113 fix: NO llamar bm.initialize() al cargar partida.
		# initialize() registra un campamento nuevo, causando duplicados y
		# desplazando todos los home_building_idx de los aldeanos.
		# Solo inicializar la referencia al mundo (necesaria para get_height).
		if bm and bm.has_method("initialize_world_ref"):
			bm.initialize_world_ref()
		
		var slot: int = sm._pending_load_slot
		sm._pending_load_slot = -1
		sm._pending_load_timer = -1.0
		if slot >= 0:
			await get_tree().process_frame
			await sm.load_game(slot)
			if OS.is_debug_build():
				print("[Main] ✅ Partida cargada inmediatamente (sin delay)")
		else:
			if OS.is_debug_build():
				print("[Main] ⚠️ No hay slot de carga pendiente, ignorando")
	else:
		# ── JUEGO NUEVO: registrar campamento + spawnar aldeanos ──
		if bm and bm.has_method("initialize"):
			bm.initialize()
		var vm = get_node_or_null("VillagerManager")
		if vm and vm.has_method("initialize"):
			vm.initialize()
		await get_tree().process_frame
		_spawn_starting_piles()
		_reset_global_resources()
	
	# 6. Generar NavigationMesh para pathfinding real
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
	
	# 6.5. Aplicar UITheme global al HUD
	var ui_theme = get_node_or_null("/root/UITheme")
	if ui_theme and ui_theme.theme:
		var hud = get_node_or_null("HUD")
		if hud:
			# CanvasLayer no tiene .theme — aplicar al primer Control hijo
			for child in hud.get_children():
				if child is Control:
					child.theme = ui_theme.theme
					break
	
	# 7. Inicializar AlarmSystem (después de que todo esté listo)
	var alarm = get_node_or_null("AlarmSystem")
	if alarm and alarm.has_method("initialize"):
		alarm.initialize()
	
	# 8. Ocultar pantalla de carga
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo:
		lo.hide_loading()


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
	
	# ═══ MATERIALES — lo que excede el cap del camp (460 de 500) ═══
	_create_pile("🪵", "wood", 120, camp_pos + Vector3(-5.0, 0, 2.0))
	_create_pile("🪵", "wood", 120, camp_pos + Vector3(-4.0, 0, 4.0))
	_create_pile("🪵", "wood", 120, camp_pos + Vector3(-6.0, 0, 4.5))
	_create_pile("🪵", "wood", 100, camp_pos + Vector3(-3.5, 0, 6.0))
	_create_pile("🪨", "stone", 120, camp_pos + Vector3(5.0, 0, 2.0))
	_create_pile("🪨", "stone", 120, camp_pos + Vector3(4.0, 0, 4.0))
	_create_pile("🪨", "stone", 120, camp_pos + Vector3(6.0, 0, 4.5))
	_create_pile("🪨", "stone", 100, camp_pos + Vector3(3.5, 0, 6.0))
	
	# ═══ COMIDA (~300 total) ═══
	_create_pile("🫐", "berries", 50, camp_pos + Vector3(-3.0, 0, -3.5))
	_create_pile("🍎", "apple", 50, camp_pos + Vector3(0.0, 0, -4.5))
	_create_pile("🍖", "cooked_meat", 60, camp_pos + Vector3(3.0, 0, -3.5))
	_create_pile("🥕", "vegetable", 70, camp_pos + Vector3(-2.0, 0, -5.5))
	_create_pile("🍞", "bread", 70, camp_pos + Vector3(2.0, 0, -5.5))
	
	if OS.is_debug_build():
		print("[Main] 📦 Pilas en suelo: 🪵460 🪨460 + comida ~300")


func _create_pile(icon: String, res_type: String, amount: int, pos: Vector3) -> void:
	var pile := Node3D.new()
	pile.name = "Pile_%s" % res_type
	if world_generator:
		pos.y = world_generator.get_height(pos.x, pos.z)
	pile.position = pos
	
	# Metadata para que los aldeanos la encuentren
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	
	# Modelos GLB para cada tipo de recurso
	var model_paths: Dictionary = {
		"wood": "res://assets/resources/wood_pile.glb",
		"stone": "res://assets/resources/stone_pile.glb",
		"berries": "res://assets/resources/berries_pile.glb",
		"apple": "res://assets/resources/apple_pile.glb",
		"cooked_meat": "res://assets/resources/meat_pile.glb",
		"raw_meat": "res://assets/resources/meat_pile.glb",
		"vegetable": "res://assets/resources/vegetable_pile.glb",
		"bread": "res://assets/resources/bread_pile.glb",
	}
	
	var model_path: String = model_paths.get(res_type, "")
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			# Escala según tipo
			var scale_val: float = 1.2
			match res_type:
				"wood": scale_val = 1.5
				"stone": scale_val = 1.3
				_: scale_val = 1.2 # Comida
			model.scale = Vector3.ONE * scale_val
			pile.add_child(model)
	else:
		# Fallback: primitiva simple
		var item := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.1
		item.mesh = mesh
		item.position.y = 0.1
		var mat := StandardMaterial3D.new()
		var food_colors: Dictionary = {
			"berries": Color(0.4, 0.15, 0.5),
			"apple": Color(0.8, 0.2, 0.15),
			"cooked_meat": Color(0.6, 0.3, 0.15),
			"vegetable": Color(0.3, 0.6, 0.2),
			"bread": Color(0.7, 0.55, 0.3),
			"wood": Color(0.45, 0.3, 0.15),
			"stone": Color(0.5, 0.5, 0.52),
		}
		mat.albedo_color = food_colors.get(res_type, Color(0.5, 0.4, 0.3))
		item.material_override = mat
		pile.add_child(item)
	
	# Etiqueta con icono y cantidad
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
