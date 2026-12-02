class_name VillagerVisual
extends RefCounted

const FEMALE_MODEL_RIGGED: bool = true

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
## Animaciones nuevas de los modelos de bloques (tools/blender/salmar_personaje_bloques.py).
const ANIM_TALAR := "talar"         ## leñador y minero
const ANIM_CAVAR := "cavar"         ## campesino
const ANIM_COMER := "comer"         ## comer y beber
const ANIM_SENTADO := "sentado"     ## descansar
const ANIM_TAJO := "tajo"           ## espada y garrote
const ANIM_ESTOCADA := "estocada"   ## lanza
const LOOPED := [ANIM_IDLE, ANIM_WALK, ANIM_RUN, ANIM_BUILDING, ANIM_TALAR, ANIM_CAVAR, ANIM_COMER, ANIM_SENTADO, ANIM_TAJO, ANIM_ESTOCADA]

## Qué animación de pelea según el arma (el arco dispara aparte, con shot_arrow).
static func melee_anim(weapon: String) -> String:
	if weapon == "spear": return ANIM_ESTOCADA
	if weapon == "bow": return ANIM_IDLE
	return ANIM_TAJO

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
	
	# Aldeanas y aldeanos comparten esqueleto y animaciones; cambia la malla.
	var model_path: String = v.model_path()
	v._model_path_used = model_path
	if not _model_cache.has(model_path):
		_model_cache[model_path] = load(model_path)
	var packed = _model_cache[model_path]
	if packed:
		v._model = packed.instantiate()
		v._model.scale = v.body_scale_vec()
		v._model.position.y = 0.0
		
		v.add_child(v._model)
		refresh_outfit()
		v.anim_player = _find_anim_player(v._model)
		if v.anim_player:
			var anim_lib: AnimationLibrary = null
			for lib_name in v.anim_player.get_animation_library_list():
				anim_lib = v.anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						# Animaciones que deben repetirse en loop
						if anim_name in LOOPED:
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

## Ropa por oficio y género (VillagerOutfit). Se vuelve a llamar al cambiar de
## oficio o al entrar/salir de la milicia.
func refresh_outfit() -> void:
	# Ponerse o sacarse la armadura cambia el modelo (milicia: cuero, cota o placas).
	if v._model and v._model_path_used != "" and v.model_path() != v._model_path_used:
		build_visual()
		return
	if v._model and is_instance_valid(v._model):
		VillagerOutfit.apply(v._model, v.job, v.gender, v.villager_name, v.is_militia, "", v.needs.age if v.needs else 30.0)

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
	shape.radius = 0.32
	shape.height = 1.6
	col.shape = shape
	col.position.y = 0.8
	v.add_child(col)
	
	var lbl := Label3D.new()
	lbl.name = "NameLabel"
	lbl.text = v.villager_name
	lbl.position.y = 1.95
	lbl.font_size = 18
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	lbl.outline_size = 4
	lbl.outline_modulate = Color(0, 0, 0, 0.6)
	v.add_child(lbl)
	v.name_label = lbl

## Herramientas en la mano: cuelgan del hueso con BoneAttachment3D y siguen cada
## animación. Medido en Idle_3: en las manos de este rig el eje Y va por los dedos,
## X es la normal de la palma y Z cruza los nudillos, que es por donde pasa un mango
## agarrado. Unidades del modelo (antes de MODEL_SCALE). Antes colgaban del modelo a
## la altura de la rodilla.
const BONE_RIGHT_HAND := "mixamorigRightHand"
const BONE_LEFT_HAND := "mixamorigLeftHand"

static var _tool_mats: Dictionary = {}

static func _tool_mat(col: Color, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.1f" % [col.to_html(false), metal]
	if not _tool_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = metal
		m.roughness = 0.45 if metal > 0.0 else 0.85
		_tool_mats[key] = m
	return _tool_mats[key]

func _hand_attachment(bone: String, node_name: String) -> BoneAttachment3D:
	if not v._model: return null
	if v._model.find_child(node_name, true, false): return null
	var sks := v._model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return null
	var sk: Skeleton3D = sks[0]
	if sk.find_bone(bone) < 0: return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone
	sk.add_child(ba)
	return ba

func _remove_tool(node_name: String) -> void:
	if not v._model: return
	var n := v._model.find_child(node_name, true, false)
	if n:
		n.get_parent().remove_child(n)
		n.queue_free()

func attach_axe() -> void:
	"""Hacha de leñador en la mano derecha: cabo de madera y cuña de hierro."""
	var ba := _hand_attachment(BONE_RIGHT_HAND, "LumberjackAxe")
	if ba == null: return
	var grip := Node3D.new()
	grip.position = Vector3(0.0, 0.07, 0.0)     # el puño, no la muñeca
	ba.add_child(grip)
	var haft := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.022
	hm.bottom_radius = 0.026
	hm.height = 0.78
	hm.radial_segments = 7
	haft.mesh = hm
	haft.material_override = _tool_mat(Color(0.47, 0.33, 0.19))
	haft.rotation.x = PI / 2                     # el cilindro va en Y: se acuesta sobre Z
	haft.position.z = -0.22                      # el puño agarra el tercio de abajo
	grip.add_child(haft)
	var head := MeshInstance3D.new()
	var bm := PrismMesh.new()                    # cuña: filo afuera
	bm.size = Vector3(0.05, 0.2, 0.16)
	head.mesh = bm
	head.material_override = _tool_mat(Color(0.55, 0.56, 0.58), 0.7)
	head.position = Vector3(0.0, -0.1, -0.56)
	head.rotation.x = PI
	grip.add_child(head)

func detach_axe() -> void:
	"""Quitar el hacha si cambió de trabajo."""
	_remove_tool("LumberjackAxe")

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

	_bow_to(true)
	var tween: Tween = v.create_tween()
	tween.tween_interval(fire_delay)
	tween.tween_callback(on_fire)
	tween.tween_interval(maxf(duration - fire_delay, 0.05))
	tween.tween_callback(_bow_to.bind(false))
	# _ONE_SHOT_ANIMS limpia current_anim automáticamente al terminar la animación

## El arco viaja cruzado en la espalda y pasa a la mano izquierda solo mientras dura
## shot_arrow. Medido: con el brazo colgando, el eje del puño izquierdo queda horizontal
## (al caminar apunta hacia adelante) y el arco se veía como un palito; al disparar
## sube (0,78 en Y) y el arco queda en su lugar. En Spine2, Y sube por la columna y Z
## mira al frente.
const BONE_BACK := "mixamorigSpine2"
const BOW_ON_BACK := Transform3D(Basis(Vector3(0, 0, 1), 0.55) * Basis(Vector3(1, 0, 0), -PI / 2), Vector3(0.0, 0.08, -0.2))
const BOW_IN_HAND := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.07, 0.0))

func attach_bow() -> void:
	"""Arco largo: dos palas curvadas y la cuerda, cruzado en la espalda."""
	var back := _hand_attachment(BONE_BACK, "WatchmanBow")
	if back == null: return
	_hand_attachment(BONE_LEFT_HAND, "WatchmanBowHand")
	var rig := Node3D.new()
	rig.name = "BowRig"
	rig.transform = BOW_ON_BACK
	back.add_child(rig)
	var wood := _tool_mat(Color(0.42, 0.28, 0.15))
	for side in [-1.0, 1.0]:
		var limb := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.016
		lm.bottom_radius = 0.026
		lm.height = 0.62
		lm.radial_segments = 6
		limb.mesh = lm
		limb.material_override = wood
		# Cada pala sale del puño hacia un extremo y se curva hacia atrás (−X)
		limb.rotation.x = PI / 2 if side > 0.0 else -PI / 2
		limb.rotation.y = 0.18 * side
		limb.position = Vector3(-0.03, 0.0, 0.3 * side)
		rig.add_child(limb)
	var string := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.005
	sm.bottom_radius = 0.005
	sm.height = 1.22
	sm.radial_segments = 3
	string.mesh = sm
	string.material_override = _tool_mat(Color(0.86, 0.82, 0.72))
	string.rotation.x = PI / 2
	string.position.x = -0.13
	rig.add_child(string)

## Pasa el arco de la espalda a la mano (o al revés).
func _bow_to(in_hand: bool) -> void:
	if not v._model: return
	var rig := v._model.find_child("BowRig", true, false) as Node3D
	var dest := v._model.find_child("WatchmanBowHand" if in_hand else "WatchmanBow", true, false)
	if rig == null or dest == null or rig.get_parent() == dest: return
	rig.get_parent().remove_child(rig)
	dest.add_child(rig)
	rig.transform = BOW_IN_HAND if in_hand else BOW_ON_BACK

func detach_bow() -> void:
	"""Quitar el arco."""
	_remove_tool("WatchmanBow")
	_remove_tool("WatchmanBowHand")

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
			_play_animation(ANIM_SENTADO)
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
				_play_animation(ANIM_SENTADO)
		v.State.EATING, v.State.DRINKING:
			_play_animation(ANIM_COMER)
		v.State.FISHER_FISH:
			_play_animation(ANIM_IDLE)
		v.State.GATHERING_PICKUP, v.State.DEPOSITING, v.State.FORAGER_GATHER:
			_play_animation(ANIM_TAKE)  # "Take_2" — recoger/depositar/forrajear
		v.State.LUMBERJACK_CHOP, v.State.MINER_MINE:
			_play_animation(ANIM_TALAR)     # hachazo o pico a dos manos
		v.State.FARMER_WORK:
			_play_animation(ANIM_CAVAR)
		v.State.CRAFT_WORKING:
			_play_animation(ANIM_BUILDING)  # "Building_6" — martillar en el taller
		v.State.CONSTRUCTING:
			# Solo construir cuando está quieto en el sitio; caminar si aún se desplaza
			if spd > 0.1:
				_play_animation(ANIM_WALK)
			else:
				_play_animation(ANIM_BUILDING)
		v.State.MILITIA_ENGAGING:
			_play_animation(ANIM_RUN)  # "Run_5" — a la carga
			anim_speed = 1.2
		v.State.MILITIA_FIGHTING:
			if spd > 0.1:
				_play_animation(ANIM_RUN)
			else:
				_play_animation(melee_anim(v.weapon))   # tajo o estocada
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
