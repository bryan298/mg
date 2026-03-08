extends Node3D
## ═══════════════════════════════════════════════════════════
##  Main.gd — Escena principal del juego 3D
##  Recursos iniciales EXACTOS del proyecto 2D
## ═══════════════════════════════════════════════════════════

@onready var world_generator: Node3D = $WorldGenerator
@onready var camera_rig: Node3D = $RTSCamera

func _ready() -> void:
	print("═══════════════════════════════════════")
	print("  Medieval Village 3D — Iniciando...")
	print("═══════════════════════════════════════")
	
	# Posicionar cámara en el campamento real
	if camera_rig and world_generator:
		var center: Vector3 = world_generator.get_center()
		camera_rig.position = Vector3(center.x, 0, center.z)
	
	# Recursos iniciales
	await get_tree().process_frame
	await get_tree().process_frame
	_spawn_starting_piles()
	_reset_global_resources()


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
	print("[Main] 💰 Recursos globales = 0 (todo en pilas del suelo)")


func _spawn_starting_piles() -> void:
	"""Pilas iniciales EXACTAS del proyecto 2D en el suelo cerca del camp."""
	if not world_generator: return
	var camp_pos: Vector3 = world_generator.get_center()
	camp_pos.y = world_generator.get_height(camp_pos.x, camp_pos.z)
	
	# ═══ MATERIALES (igual que 2D: 🪵30 🪨10) ═══
	_create_pile("🪵", "wood",  30, camp_pos + Vector3(-5.0, 0, 2.5))
	_create_pile("🪨", "stone", 10, camp_pos + Vector3(4.5, 0, 3.0))
	
	# ═══ COMIDA (igual que 2D: 🫐15 🍎10 🍖10 🥕8 🍞7 = 50 total) ═══
	_create_pile("🫐", "berries",     15, camp_pos + Vector3(-3.0, 0, -3.5))
	_create_pile("🍎", "apple",       10, camp_pos + Vector3(0.0, 0, -4.5))
	_create_pile("🍖", "cooked_meat", 10, camp_pos + Vector3(3.0, 0, -3.5))
	_create_pile("🥕", "vegetable",    8, camp_pos + Vector3(-2.0, 0, -5.5))
	_create_pile("🍞", "bread",        7, camp_pos + Vector3(2.0, 0, -5.5))
	
	print("[Main] 📦 Pilas en el suelo: 🪵30, 🪨10, 🫐15, 🍎10, 🍖10, 🥕8, 🍞7")


func _create_pile(icon: String, res_type: String, amount: int, pos: Vector3) -> void:
	var pile := Node3D.new()
	pile.name = "Pile_%s" % res_type
	if world_generator:
		pos.y = world_generator.get_height(pos.x, pos.z)
	pile.position = pos
	
	# Metadata para que los aldeanos la encuentren
	pile.set_meta("resource_pile", true)
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	
	# Visual según tipo
	match res_type:
		"wood":
			for j in range(mini(amount / 5, 6)):
				var log := MeshInstance3D.new()
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.08
				mesh.bottom_radius = 0.1
				mesh.height = 0.7
				log.mesh = mesh
				log.rotation.z = PI * 0.5 + randf_range(-0.1, 0.1)
				log.position = Vector3(randf_range(-0.2, 0.2), j * 0.1, randf_range(-0.2, 0.2))
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.45, 0.3, 0.15)
				log.material_override = mat
				pile.add_child(log)
		"stone":
			for j in range(mini(amount / 2, 5)):
				var stone := MeshInstance3D.new()
				var mesh := SphereMesh.new()
				mesh.radius = randf_range(0.08, 0.14)
				stone.mesh = mesh
				stone.position = Vector3(randf_range(-0.2, 0.2), mesh.radius + j * 0.06, randf_range(-0.2, 0.2))
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.5, 0.5, 0.52)
				stone.material_override = mat
				pile.add_child(stone)
		_:
			# Comida: bolitas de color
			var food_colors: Dictionary = {
				"berries": Color(0.4, 0.15, 0.5),
				"apple": Color(0.8, 0.2, 0.15),
				"cooked_meat": Color(0.6, 0.3, 0.15),
				"vegetable": Color(0.3, 0.6, 0.2),
				"bread": Color(0.7, 0.55, 0.3),
			}
			var color: Color = food_colors.get(res_type, Color(0.5, 0.4, 0.3))
			for j in range(mini(amount / 2, 5)):
				var item := MeshInstance3D.new()
				var mesh := SphereMesh.new()
				mesh.radius = 0.06
				item.mesh = mesh
				item.position = Vector3(
					randf_range(-0.15, 0.15),
					0.06 + j * 0.04,
					randf_range(-0.15, 0.15))
				var mat := StandardMaterial3D.new()
				mat.albedo_color = color
				item.material_override = mat
				pile.add_child(item)
	
	# Etiqueta con icono y cantidad
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
	lbl.position.y = 0.8
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	# Hint "suelo"
	var hint := Label3D.new()
	hint.text = "⬇ suelo"
	hint.position.y = 0.55
	hint.font_size = 14
	hint.pixel_size = 0.004
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.no_depth_test = true
	hint.modulate = Color(1.0, 0.8, 0.3, 0.7)
	pile.add_child(hint)
	
	add_child(pile)
