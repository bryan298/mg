class_name Portraits
extends Node
## Los retratos de la gente (paso 9.3, como los del panel de la referencia del usuario,
## fase9/puestos_9.3.jpg): la cabeza y los hombros de cada uno, dibujados una vez desde su propio
## modelo (el mismo de PeopleView, con su pelo, su piel y su ropa) en un SubViewport aparte.
## Se guardan por aspecto: dos personas con el mismo modelo y los mismos colores comparten retrato.
## `get_for(p)` devuelve el retrato si ya está; si no, lo pide y devuelve null (el que lo usa
## vuelve a preguntar en el próximo refresco).

const SIZE := Vector2i(96, 96)

var _cache := {}                   ## "clave|aspecto" → ImageTexture
var _queue: Array = []             ## [clave, aspecto, "clave|aspecto"]
var _vp: SubViewport = null
var _cam: Camera3D = null
var _model: Node3D = null
var _model_key := ""
var _busy := 0                     ## cuadros que faltan para leer el dibujo pedido
var _current := ""
var _scenes := {}
var _tries := 0
## Los modelos ya armados (clave → [modelo, altura de los ojos]) y los materiales teñidos: se
## guardan en vez de liberarse. Cambiar de persona tiraba el modelo y los materiales del retrato
## anterior, y a veces el servidor de dibujo todavía los tenía anotados ("Parameter material is
## null" en la sonda de puestos). Son pocos: un modelo por cuerpo y un material por color.
var _models := {}
var _mats := {}
var _dark: StandardMaterial3D = null
var _retry := {}                   ## retrato → cuántas veces se volvió a pedir porque no salió
const RETRIES: int = 12            ## cuadros de espera para que un modelo recién cargado se dibuje
const REQUEUES: int = 5            ## y cuántas veces se vuelve a pedir si igual no salió

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.name = "Retratos"
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.7, 0.62)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()   # luz cálida de tres cuartos, como la del juego a media tarde
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.25
	sun.rotation = Vector3(deg_to_rad(-30), deg_to_rad(35), 0)
	_vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 26.0
	_vp.add_child(_cam)

## La silueta oscura de un puesto vacío (la de la referencia).
func silhouette() -> Texture2D:
	var ck := "m_adulto|-1"
	if _cache.has(ck): return _cache[ck]
	_ask(["m_adulto", -1, ck])
	return null

## Pide un retrato, una vez (no si ya está pedido o dibujándose, ni si ya se intentó REQUEUES veces
## sin que saliera: si no, el panel lo volvía a pedir cada 0,25 s para siempre; el revisor, 10b).
func _ask(q: Array) -> void:
	var ck: String = q[2]
	if int(_retry.get(ck, 0)) > REQUEUES or _current == ck or _queue.any(func(x): return x[2] == ck): return
	_queue.append(q)

## El retrato de `p` (o null si todavía se está dibujando).
func get_for(p: Person) -> Texture2D:
	var day := float(Clock.day)
	var key := PeopleView.model_key(p, day)
	var code := PeopleView.look_code(p.look_now(day))
	var ck := "%s|%d" % [key, code]
	if _cache.has(ck): return _cache[ck]
	_ask([key, code, ck])
	return null

func _process(_delta: float) -> void:
	if _busy > 0:
		_busy -= 1
		if _busy == 0:
			var img := _vp.get_texture().get_image()
			if img.is_invisible() and _tries < RETRIES:   # el modelo recién cargado a veces no llegó a dibujarse: otra vez
				_tries += 1
				_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_busy = 2
				return
			_tries = 0
			if img.is_invisible():   # no salió: no se guarda vacío (quedaba negro para siempre); se pide de nuevo más tarde
				var parts := _current.split("|")
				_retry[_current] = int(_retry.get(_current, 0)) + 1
				if int(_retry[_current]) <= REQUEUES: _queue.append([parts[0], int(parts[1]), _current])
			else:
				_cache[_current] = ImageTexture.create_from_image(img)
			_current = ""
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _queue.is_empty(): return
	var q: Array = _queue.pop_front()
	_pose(q[0], q[1])
	# La pose de los huesos, ya: si no, se arma recién con el juego andando y en pausa la piel quedaba
	# sin pose y el retrato salía vacío (con el juego en pausa nunca se dibujaba)
	for sk in _model.find_children("*", "Skeleton3D", true, false):
		(sk as Skeleton3D).force_update_all_bone_transforms()
	_current = q[2]
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_busy = 3   # se dibuja en el cuadro siguiente; se lee después

func _pose(key: String, code: int) -> void:
	if key != _model_key:
		if _model: _model.visible = false
		if not _models.has(key):
			if not _scenes.has(key): _scenes[key] = load(PeopleView.MODELS[key])
			var model := (_scenes[key] as PackedScene).instantiate() as Node3D
			_vp.add_child(model)
			var aps := model.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty() and (aps[0] as AnimationPlayer).has_animation(PeopleView.ANIM_IDLE):
				(aps[0] as AnimationPlayer).play(PeopleView.ANIM_IDLE)
				(aps[0] as AnimationPlayer).seek(0.2, true)
				(aps[0] as AnimationPlayer).pause()
			# La cabeza: arriba de todo del modelo; la cámara de frente, apenas de costado
			var top := 0.0
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				top = maxf(top, (mi as MeshInstance3D).get_aabb().end.y)
			_models[key] = [model, top * 0.82]
		_model = _models[key][0]
		_model.visible = true
		_model_key = key
		var look := Vector3(0.0, float(_models[key][1]), 0.0)
		_cam.position = look + Vector3(0.4, 0.1, 1.7)   # con la punta del pelo adentro
		_cam.look_at(look, Vector3.UP)
	if code < 0:   # la silueta: todo en un marrón casi negro, sin luz
		if _dark == null:
			_dark = StandardMaterial3D.new()
			_dark.albedo_color = Color(0.13, 0.09, 0.06)
			_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count(): (mi as MeshInstance3D).set_surface_override_material(i, _dark)
		return
	var hair: int = code / 64
	var skin: int = (code / 8) % 8
	var clothes: int = code % 8
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(i)
			var role := BoneBake.role_of(base.resource_name if base else "")
			if role == BoneBake.ROLE_KEEP or not base is BaseMaterial3D:
				m.set_surface_override_material(i, null)
				continue
			var color: Color = [Color.WHITE, PeopleBalance.SKIN[skin], PeopleBalance.HAIR[hair], PeopleBalance.CLOTHES[clothes]][role]
			var mk := "%d|%s" % [base.get_instance_id(), color.to_html()]
			if not _mats.has(mk):
				var mat: BaseMaterial3D = base.duplicate()
				mat.albedo_color = color
				_mats[mk] = mat
			m.set_surface_override_material(i, _mats[mk])
