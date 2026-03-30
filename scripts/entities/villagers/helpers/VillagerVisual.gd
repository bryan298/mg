class_name VillagerVisual
extends RefCounted

var v: Villager3D

const _RESOURCE_ICONS: Dictionary = {"wood": "🪵", "stone": "🪨", "berries": "🫐", "food": "🍖"}

# Nombres exactos de las animaciones del medieval_villager.glb
const ANIM_IDLE       := "Idle_3"
const ANIM_WALK       := "Walking_4"
const ANIM_RUN        := "Run_5"
const ANIM_TAKE       := "Take_2"
const ANIM_BUILDING   := "Building_6"
const ANIM_DEAD       := "Dead_1"
const ANIM_SHOT_ARROW := "shot_arrow"

static var _model_cache: Dictionary = {}

func _init(villager: Villager3D) -> void:
	v = villager

func set_visible(vis: bool) -> void:
	if v._model: v._model.visible = vis
	if v.name_label: v.name_label.visible = vis
	var col = v.get_node_or_null("CollisionShape3D")
	if col: col.disabled = not vis

func build_visual() -> void:
	if v._model and is_instance_valid(v._model):
		v._model.queue_free()
		v._model = null
		v.anim_player = null
	if v.name_label and is_instance_valid(v.name_label):
		v.name_label.queue_free()
		v.name_label = null
	var old_col = v.get_node_or_null("CollisionShape3D")
	if old_col:
		old_col.queue_free()
	
	var model_path: String = v.VILLAGER_MODEL_FEMALE if v.gender == "female" else v.VILLAGER_MODEL_MALE
	if not _model_cache.has(model_path):
		_model_cache[model_path] = load(model_path)
	var packed = _model_cache[model_path]
	if packed:
		v._model = packed.instantiate()
		v._model.scale = Vector3.ONE * 0.5
		v._model.position.y = 0.0
		
		# Activar Vertex Colors para female (por si no se exportó desde Blender)
		if v.gender == "female":
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 1.0
			mat.metallic = 0.0
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			_enable_vertex_colors(v._model, mat)
		
		v.add_child(v._model)
		v.anim_player = _find_anim_player(v._model)
		if v.anim_player:
			var anim_lib: AnimationLibrary = null
			for lib_name in v.anim_player.get_animation_library_list():
				anim_lib = v.anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						# Animaciones que deben repetirse en loop
						if anim_name in [ANIM_IDLE, ANIM_WALK, ANIM_RUN, ANIM_BUILDING]:
							anim.loop_mode = Animation.LOOP_LINEAR
						else:
							# Dead, Take, shot_arrow — se reproducen una sola vez
							anim.loop_mode = Animation.LOOP_NONE
						# Eliminar root motion residual del hueso Hips
						# Necesario aunque sea "In Place" — Mixamo deja micro-desplazamientos
						_strip_root_motion(anim)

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

func _enable_vertex_colors(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for child in node.get_children():
		_enable_vertex_colors(child, mat)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found: return found
	return null

func _strip_root_motion(anim: Animation) -> void:
	"""Simula 'In Place' de Mixamo en runtime.
	El hueso raíz del modelo es 'mixamorigHips'.
	Elimina el movimiento XZ de su track de posición para que
	Godot no aplique root motion encima del movimiento del código."""
	for i in range(anim.get_track_count()):
		if anim.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		var path: String = str(anim.track_get_path(i)).to_lower()
		# Hueso raíz de Mixamo — contiene "hips"
		if not "hips" in path:
			continue
		# Fijar X=0, Z=0 en cada keyframe (mantenemos Y para gravedad)
		for k in range(anim.track_get_key_count(i)):
			var val: Vector3 = anim.track_get_key_value(i, k)
			val.x = 0.0
			val.z = 0.0
			anim.track_set_key_value(i, k, val)

## Animaciones no-loop que no deben interrumpirse hasta terminar
## shot_arrow: bloquea movimiento (el arquero debe estar quieto para disparar)
const _ONE_SHOT_ANIMS: Array[String] = [ANIM_TAKE, ANIM_DEAD, ANIM_SHOT_ARROW]

func _play_animation(anim_name: String) -> void:
	if not v.anim_player: return
	if v.current_anim == anim_name: return

	# Si hay una animación one-shot en curso, no la interrumpas con loop (Idle/Walk/Run)
	# Solo otra animación one-shot (ej. Dead) puede tomar el control inmediatamente
	if v.current_anim in _ONE_SHOT_ANIMS and v.anim_player.is_playing():
		if anim_name not in _ONE_SHOT_ANIMS:
			return  # Dejar que la animación one-shot termine sola

	if v.anim_player.has_animation(anim_name):
		v.anim_player.play(anim_name)
		v.current_anim = anim_name
	else:
		var lst := v.anim_player.get_animation_list()
		if lst.size() > 0:
			var target_anim = lst[0]
			for a in lst:
				if a.to_lower().contains(anim_name.to_lower()):
					target_anim = a
					break
			if v.current_anim != target_anim:
				v.anim_player.play(target_anim)
				v.current_anim = target_anim

func _add_label_and_collision() -> void:
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.2
	shape.height = 0.6
	col.shape = shape
	col.position.y = 0.3
	v.add_child(col)
	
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
	v.name_label = lbl

func attach_axe() -> void:
	"""Crear hacha procedural y adjuntarla al modelo del leñador."""
	if not v._model: return
	if v._model.get_node_or_null("LumberjackAxe"): return
	
	var axe := Node3D.new()
	axe.name = "LumberjackAxe"
	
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
	
	axe.position = Vector3(0.15, 0.35, 0.0)
	axe.rotation.z = -0.3
	v._model.add_child(axe)

func detach_axe() -> void:
	"""Quitar el hacha si cambió de trabajo."""
	if not v._model: return
	var axe = v._model.get_node_or_null("LumberjackAxe")
	if axe:
		axe.queue_free()

func play_shot_arrow(on_fire: Callable) -> void:
	"""Reproduce la animación shot_arrow y llama on_fire() en el momento del disparo.
	Busca la animación en todas las librerías del AnimationPlayer (compatible con GLB/Godot 4).
	Si no existe, llama on_fire() inmediatamente como fallback seguro."""
	if not v.anim_player:
		on_fire.call()
		return

	# Buscar la animación en todas las librerías — en Godot 4 los GLB pueden usar prefijo
	var anim_key: String = ""
	for lib_name in v.anim_player.get_animation_library_list():
		var lib: AnimationLibrary = v.anim_player.get_animation_library(lib_name)
		if lib and lib.has_animation(ANIM_SHOT_ARROW):
			anim_key = ANIM_SHOT_ARROW if lib_name == "" else lib_name + "/" + ANIM_SHOT_ARROW
			break

	if anim_key == "":
		# Animación no encontrada — disparar igualmente sin animación
		on_fire.call()
		return

	# Quedar quieto inmediatamente (no micro-tirones mientras carga el arco)
	v.velocity = Vector3.ZERO

	# Reproducir shot_arrow — _ONE_SHOT_ANIMS se encargará de bloquearlo
	v.anim_player.stop()
	v.anim_player.play(anim_key)
	v.current_anim = ANIM_SHOT_ARROW  # constante para que _ONE_SHOT_ANIMS lo reconozca

	var anim: Animation = v.anim_player.get_animation(anim_key)
	var duration: float = anim.length if anim else 0.6
	# Disparar la flecha al 85% de la animación (momento en que la mano suelta la cuerda)
	var fire_delay: float = duration * 0.85

	var tween: Tween = v.create_tween()
	tween.tween_interval(fire_delay)
	tween.tween_callback(on_fire)
	# _ONE_SHOT_ANIMS limpia current_anim automáticamente al terminar la animación

func attach_bow() -> void:
	"""Crear arco procedural y adjuntarlo al modelo del vigía."""
	if not v._model: return
	if v._model.get_node_or_null("WatchmanBow"): return
	
	var bow := Node3D.new()
	bow.name = "WatchmanBow"
	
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
	bow_body.rotation.z = 0.15
	bow.add_child(bow_body)
	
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
	string.position.z = -0.02
	bow.add_child(string)
	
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
	# Muerte — reproducir Dead_1 y no hacer nada más
	if not v.is_alive:
		_play_animation(ANIM_DEAD)
		v.velocity = Vector3.ZERO
		return

	# Cuando una animación one-shot termina, limpiar current_anim
	# para que el próximo frame pueda transicionar libremente
	if v.current_anim in _ONE_SHOT_ANIMS and v.anim_player and not v.anim_player.is_playing():
		v.current_anim = ""

	# ── Bloqueo de movimiento durante one-shots ──────────────────────
	# Mientras Take o Dead se reproducen, el personaje debe estar quieto.
	# La IA puede cambiar de estado internamente, pero visualmente no se mueve
	# hasta que la animación termina. Solución profesional estándar en juegos.
	if v.current_anim in _ONE_SHOT_ANIMS and v.anim_player and v.anim_player.is_playing():
		v.velocity.x = 0.0
		v.velocity.z = 0.0
		v._model.rotation.z = 0.0
		v._model.position.y = 0.0
		v.anim_player.speed_scale = 1.0  # Bug fix: resetear speed_scale durante one-shot
		return

	var spd: float = Vector2(v.velocity.x, v.velocity.z).length()
	
	if spd > 0.1:
		var dir: Vector3 = v.velocity.normalized()
		if dir.length_squared() > 0.01:
			v.rotation.y = lerp_angle(v.rotation.y, atan2(dir.x, dir.z), delta * 6.0)
	
	v._model.rotation.z = 0
	v._model.position.y = 0.0
	
	var anim_speed: float = 1.0
	
	if v.state == Villager3D.State.HAULING_TO_SITE:
		anim_speed = 0.7
	elif v.state in [Villager3D.State.GATHERING_PICKUP, Villager3D.State.LUMBERJACK_CHOP, Villager3D.State.CONSTRUCTING]:
		anim_speed = 0.9
		
	anim_speed *= clampf(v.needs.get_speed_multiplier(), 0.5, 1.2)
	
	match v.state:
		v.State.SLEEPING:
			_play_animation(ANIM_IDLE)
		v.State.RESTING_SIT:
			_play_animation(ANIM_IDLE)
		v.State.EXHAUSTED:
			# Camina lentamente a casa/camp, luego descansa
			if spd > 0.1:
				_play_animation(ANIM_WALK)
			else:
				_play_animation(ANIM_IDLE)
		v.State.HOMELESS_RESTING:
			# Caminar hasta el punto de descanso, luego idle sentado
			if spd > 0.1:
				_play_animation(ANIM_WALK)
			else:
				_play_animation(ANIM_IDLE)
		v.State.EATING, v.State.DRINKING:
			_play_animation(ANIM_IDLE)
		v.State.GATHERING_PICKUP, v.State.DEPOSITING, v.State.FORAGER_GATHER:
			_play_animation(ANIM_TAKE)  # "Take_2" — recoger/depositar/forrajear
		v.State.LUMBERJACK_CHOP, v.State.MINER_MINE, v.State.FARMER_WORK, v.State.CRAFT_WORKING:
			_play_animation(ANIM_BUILDING)  # "Building_6" — picar/construir/cosechar/craftear
		v.State.CONSTRUCTING:
			# Solo construir cuando está quieto en el sitio; caminar si aún se desplaza
			if spd > 0.1:
				_play_animation(ANIM_WALK)
			else:
				_play_animation(ANIM_BUILDING)
		v.State.MILITIA_ENGAGING, v.State.MILITIA_FIGHTING:
			_play_animation(ANIM_RUN)  # "Run_5" — combat dash/fight
			anim_speed = 1.2
		_:
			if spd > 0.1:
				if v.state in [v.State.FLEEING_WOLF, v.State.HIDING, v.State.MILITIA_RETREATING]:
					_play_animation(ANIM_RUN)  # "Run_5"
					anim_speed = maxf(anim_speed, 1.3)
				else:
					_play_animation(ANIM_WALK)  # "Walking_4"
			else:
				_play_animation(ANIM_IDLE)  # "Idle_3"
				anim_speed = 1.0
				
	if v.anim_player:
		v.anim_player.speed_scale = anim_speed
	
	if v.name_label:
		var status_icons: String = ""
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
				v.name_label.text = "%s %s\n%s" % [v.villager_name, status_icons, items]
			else:
				v.name_label.text = "%s\n%s" % [v.villager_name, items]
		else:
			if status_icons != "":
				v.name_label.text = "%s %s" % [v.villager_name, status_icons]
			else:
				v.name_label.text = v.villager_name
