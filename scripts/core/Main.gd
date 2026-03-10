extends Node3D
## ═══════════════════════════════════════════════════════════
##  Main.gd — Escena principal del juego 3D
##  Recursos iniciales EXACTOS del proyecto 2D
## ═══════════════════════════════════════════════════════════

@onready var world_generator: Node3D = $WorldGenerator
@onready var camera_rig: Node3D = $RTSCamera

func _ready() -> void:
	if OS.is_debug_build():
		print("═══════════════════════════════════════")
		print("  Medieval Village 3D — Iniciando...")
		print("═══════════════════════════════════════")
	
	# 1. Generar mundo PRIMERO (async con loading bar real)
	if world_generator and world_generator.has_method("generate_world"):
		await world_generator.generate_world()
	
	# 2. Posicionar cámara en el campamento (mundo ya existe)
	if camera_rig and world_generator:
		var center: Vector3 = world_generator.get_center()
		camera_rig.position = Vector3(center.x, 0, center.z)
	
	# 3. Inicializar managers que dependen del mundo YA GENERADO
	var tm = get_node_or_null("TreeManager")
	if tm and tm.has_method("initialize"):
		tm.initialize()
	var bpm = get_node_or_null("BerryPatchManager")
	if bpm and bpm.has_method("initialize"):
		bpm.initialize()
	var rm = get_node_or_null("RockManager")
	if rm and rm.has_method("initialize"):
		rm.initialize()
	
	# 4. Inicializar BuildingManager (registrar campamento con posición real)
	var bm = get_node_or_null("BuildingManager")
	if bm and bm.has_method("initialize"):
		bm.initialize()
	
	# 5. Inicializar aldeanos DESPUÉS (necesitan el campamento registrado)
	var vm = get_node_or_null("VillagerManager")
	if vm and vm.has_method("initialize"):
		vm.initialize()
	
	# 6. Recursos iniciales
	await get_tree().process_frame
	_spawn_starting_piles()
	_reset_global_resources()
	
	# 7. Ocultar pantalla de carga
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo:
		lo.hide_loading()


func _reset_global_resources() -> void:
	"""Recursos globales empiezan en 0 — todo está en pilas del suelo."""
	var gm = get_node_or_null("/root/GameManager3D")
	if not gm: return
	gm.resources["wood"] = 0
	gm.resources["stone"] = 0
	gm.resources["food"] = 0
	gm.resources["gold"] = 0
	gm.resources["berries"] = 0
	gm.emit_signal("resources_changed", gm.resources)
	if OS.is_debug_build():
		print("[Main] 💰 Recursos globales = 0 (todo en pilas del suelo)")


func _spawn_starting_piles() -> void:
	"""Pilas iniciales EXACTAS del proyecto 2D en el suelo cerca del camp."""
	if not world_generator: return
	var camp_pos: Vector3 = world_generator.get_center()
	camp_pos.y = world_generator.get_height(camp_pos.x, camp_pos.z)
	
	# ═══ MATERIALES (igual que 2D: 🪵30 🪨10) ═══
	_create_pile("🪵", "wood", 30, camp_pos + Vector3(-5.0, 0, 2.5))
	_create_pile("🪨", "stone", 10, camp_pos + Vector3(4.5, 0, 3.0))
	

	# ═══ COMIDA (🫐12 🍎8 🍖8 🥕6 🍞6 = 40 total) ═══
	_create_pile("🫐", "berries", 12, camp_pos + Vector3(-3.0, 0, -3.5))
	_create_pile("🍎", "apple", 8, camp_pos + Vector3(0.0, 0, -4.5))
	_create_pile("🍖", "cooked_meat", 8, camp_pos + Vector3(3.0, 0, -3.5))
	_create_pile("🥕", "vegetable", 6, camp_pos + Vector3(-2.0, 0, -5.5))
	_create_pile("🍞", "bread", 6, camp_pos + Vector3(2.0, 0, -5.5))
	
	if OS.is_debug_build():
		print("[Main] 📦 Pilas en el suelo: 🪵30, 🪨10, 🫐12, 🍎8, 🍖8, 🥕6, 🍞6")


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
