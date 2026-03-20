class_name VillagerVisual
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerVisual.gd — Visual, animación y UI del aldeano
## ═══════════════════════════════════════════════════════════

var v: Villager3D # Referencia al villager (tipado para autocompletado)

const _RESOURCE_ICONS: Dictionary = {"wood": "🪵", "stone": "🪨", "berries": "🫐", "food": "🍖"}

# Cache estático para no llamar load() por cada aldeano
static var _model_cache: Dictionary = {}

func _init(villager: Villager3D) -> void:
	v = villager


func set_visible(vis: bool) -> void:
	if v._model: v._model.visible = vis
	if v._name_label: v._name_label.visible = vis
	var col = v.get_node_or_null("CollisionShape3D")
	if col: col.disabled = not vis


func build_visual() -> void:
	# Limpiar modelo anterior si existe (para rebuilds en save/load)
	if v._model and is_instance_valid(v._model):
		v._model.queue_free()
		v._model = null
		v._anim_player = null
	if v._name_label and is_instance_valid(v._name_label):
		v._name_label.queue_free()
		v._name_label = null
	var old_col = v.get_node_or_null("CollisionShape3D")
	if old_col:
		old_col.queue_free()
	
	var model_path: String = v.VILLAGER_MODEL_FEMALE if v.gender == "female" else v.VILLAGER_MODEL_MALE
	# Usar cache estático
	if not _model_cache.has(model_path):
		_model_cache[model_path] = load(model_path)
	var packed = _model_cache[model_path]
	if packed:
		v._model = packed.instantiate()
		v._model.scale = Vector3.ONE * 0.5
		v._model.position.y = 0.0
		v.add_child(v._model)
		v._anim_player = _find_anim_player(v._model)
		if v._anim_player:
			var anim_lib: AnimationLibrary = null
			for lib_name in v._anim_player.get_animation_library_list():
				anim_lib = v._anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						if anim_name in ["Walk", "Idle", "Run", "Sit"]:
							anim.loop_mode = Animation.LOOP_LINEAR
						else:
							anim.loop_mode = Animation.LOOP_NONE
	
	else:
		push_warning("No se encontró el modelo del aldeano: " + model_path)
		v._model = Node3D.new()
		v.add_child(v._model)
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.5, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.25
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.28, 0.15)
		mesh_inst.material_override = mat
		v._model.add_child(mesh_inst)
	
	_add_label_and_collision()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found: return found
	return null


func _play_animation(anim_name: String) -> void:
	if not v._anim_player: return
	if v._current_anim == anim_name: return
	if v._anim_player.has_animation(anim_name):
		v._anim_player.play(anim_name)
		v._current_anim = anim_name


func _add_label_and_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.2
	shape.height = 0.6
	col.shape = shape
	col.position.y = 0.3
	v.add_child(col)
	
	# Crear Label3D para el nombre del aldeano
	var lbl := Label3D.new()
	lbl.name = "NameLabel"
	lbl.text = v.villager_name
	lbl.position.y = 0.75
	lbl.font_size = 18
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	lbl.outline_size = 4
	lbl.outline_modulate = Color(0, 0, 0, 0.6)
	v.add_child(lbl)
	v._name_label = lbl


func attach_axe() -> void:
	"""Crear hacha procedural y adjuntarla al modelo del leñador."""
	if not v._model: return
	# Evitar duplicar
	if v._model.get_node_or_null("LumberjackAxe"): return
	
	var axe := Node3D.new()
	axe.name = "LumberjackAxe"
	
	# Mango (cilindro delgado de madera)
	var handle := MeshInstance3D.new()
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 0.008
	h_mesh.bottom_radius = 0.01
	h_mesh.height = 0.35
	handle.mesh = h_mesh
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.5, 0.35, 0.2)
	handle.material_override = h_mat
	axe.add_child(handle)
	
	# Hoja del hacha (box plano metálico)
	var blade := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(0.1, 0.08, 0.02)
	blade.mesh = b_mesh
	blade.position.y = 0.15
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.65, 0.65, 0.7)
	b_mat.metallic = 0.6
	blade.material_override = b_mat
	axe.add_child(blade)
	
	# Posicionar en la mano derecha (offset aproximado del modelo)
	axe.position = Vector3(0.15, 0.35, 0.0)
	axe.rotation.z = -0.3 # Inclinada en la mano
	v._model.add_child(axe)


func detach_axe() -> void:
	"""Quitar el hacha si cambió de trabajo."""
	if not v._model: return
	var axe = v._model.get_node_or_null("LumberjackAxe")
	if axe:
		axe.queue_free()


func attach_bow() -> void:
	"""Crear arco procedural y adjuntarlo al modelo del vigía."""
	if not v._model: return
	if v._model.get_node_or_null("WatchmanBow"): return
	
	var bow := Node3D.new()
	bow.name = "WatchmanBow"
	
	# Cuerpo del arco (cilindro curvado)
	var bow_body := MeshInstance3D.new()
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.008
	b_mesh.bottom_radius = 0.008
	b_mesh.height = 0.4
	b_mesh.radial_segments = 6
	bow_body.mesh = b_mesh
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.5, 0.35, 0.18)
	bow_body.material_override = b_mat
	bow_body.rotation.z = 0.15  # Ligeramente curvado
	bow.add_child(bow_body)
	
	# Cuerda (cilindro muy fino)
	var string := MeshInstance3D.new()
	var s_mesh := CylinderMesh.new()
	s_mesh.top_radius = 0.002
	s_mesh.bottom_radius = 0.002
	s_mesh.height = 0.38
	s_mesh.radial_segments = 3
	string.mesh = s_mesh
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.85, 0.8, 0.7)
	string.material_override = s_mat
	string.position.z = -0.02  # Ligeramente detrás del arco
	bow.add_child(string)
	
	# Posicionar en la mano izquierda
	bow.position = Vector3(-0.15, 0.4, 0.05)
	bow.rotation.z = 0.3
	v._model.add_child(bow)


func detach_bow() -> void:
	"""Quitar el arco."""
	if not v._model: return
	var bow = v._model.get_node_or_null("WatchmanBow")
	if bow:
		bow.queue_free()


func update_animation(delta: float) -> void:
	if not v._model: return
	var spd: float = Vector2(v.velocity.x, v.velocity.z).length()
	
	# Rotar hacia dirección de movimiento
	if spd > 0.1:
		var dir: Vector3 = v.velocity.normalized()
		if dir.length_squared() > 0.01:
			v.rotation.y = lerp_angle(v.rotation.y, atan2(dir.x, dir.z), delta * 6.0)
	
	v._model.rotation.z = 0
	v._model.position.y = 0.0
	
	# ── Carga de Inventario "Física" Dinámica ──
	var anim_speed: float = 1.0
	
	# Penalización si lleva carga o está herido
	if v.state == Villager3D.State.HAULING_TO_SITE:
		anim_speed = 0.7 # Animación más pesada
	elif v.state in [Villager3D.State.GATHERING_PICKUP, Villager3D.State.LUMBERJACK_CHOP, Villager3D.State.CONSTRUCTING]:
		anim_speed = 0.9
		
	# Afectar por cansancio/salud general
	anim_speed *= clampf(v.needs.get_speed_multiplier(), 0.5, 1.2)
	
	match v.state:
		v.State.SLEEPING:
			_play_animation("Idle")
		v.State.RESTING_SIT:
			_play_animation("Sit")
		v.State.EATING, v.State.DRINKING:
			_play_animation("Idle")
		v.State.GATHERING_PICKUP, v.State.DEPOSITING:
			_play_animation("Pickup")
		v.State.LUMBERJACK_CHOP, v.State.CONSTRUCTING:
			_play_animation("Chop") # Reutilizar animación de talar como martillar
		_:
			if spd > 0.1:
				if v.state == v.State.FLEEING_WOLF:
					_play_animation("Run")
					anim_speed = maxf(anim_speed, 1.2) # Adrenalina
				else:
					_play_animation("Walk")
			else:
				_play_animation("Idle")
				anim_speed = 1.0
				
	if v._anim_player:
		v._anim_player.speed_scale = anim_speed
	
	# Inventario label + indicadores de necesidades
	if v._name_label:
		var status_icons: String = ""
		# Mostrar iconos de necesidades urgentes
		if v.needs:
			if v.needs.hunger < 20.0: status_icons += "🍖"
			if v.needs.thirst < 15.0: status_icons += "💧"
			if v.needs.energy < 15.0: status_icons += "💤"
			if v.needs.health < 40.0: status_icons += "❤️‍🩹"
			if v.needs.warmth < 20.0: status_icons += "🥶"
			if v.needs.is_sick: status_icons += "🤒"
		
		if v._has_inventory():
			var items: String = ""
			for res in v.inventory:
				if v.inventory[res] > 0:
					items += "%s%d " % [_RESOURCE_ICONS.get(res, "📦"), v.inventory[res]]
			if status_icons != "":
				v._name_label.text = "%s %s\n%s" % [v.villager_name, status_icons, items]
			else:
				v._name_label.text = "%s\n%s" % [v.villager_name, items]
		else:
			if status_icons != "":
				v._name_label.text = "%s %s" % [v.villager_name, status_icons]
			else:
				v._name_label.text = v.villager_name
