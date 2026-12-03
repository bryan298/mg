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
	if not _queue.any(func(q): return q[2] == ck) and _current != ck: _queue.append(["m_adulto", -1, ck])
	return null

## El retrato de `p` (o null si todavía se está dibujando).
func get_for(p: Person) -> Texture2D:
	var day := float(Clock.day)
	var key := PeopleView.model_key(p, day)
	var code := PeopleView.look_code(p.look_now(day))
	var ck := "%s|%d" % [key, code]
	if _cache.has(ck): return _cache[ck]
	if not _queue.any(func(q): return q[2] == ck) and _current != ck: _queue.append([key, code, ck])
	return null

func _process(_delta: float) -> void:
	if _busy > 0:
		_busy -= 1
		if _busy == 0:
			var img := _vp.get_texture().get_image()
			if img.is_invisible() and _tries < 4:   # el modelo recién cargado a veces no llegó a dibujarse: otra vez
				_tries += 1
				_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
				_busy = 2
				return
			_tries = 0
			_cache[_current] = ImageTexture.create_from_image(img)
			_current = ""
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _queue.is_empty(): return
	var q: Array = _queue.pop_front()
	_pose(q[0], q[1])
	_current = q[2]
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_busy = 3   # se dibuja en el cuadro siguiente; se lee después

func _pose(key: String, code: int) -> void:
	if key != _model_key:
		if _model: _model.queue_free()
		if not _scenes.has(key): _scenes[key] = load(PeopleView.MODELS[key])
		_model = (_scenes[key] as PackedScene).instantiate()
		_vp.add_child(_model)
		_model_key = key
		var aps := _model.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty() and (aps[0] as AnimationPlayer).has_animation(PeopleView.ANIM_IDLE):
			(aps[0] as AnimationPlayer).play(PeopleView.ANIM_IDLE)
			(aps[0] as AnimationPlayer).seek(0.2, true)
			(aps[0] as AnimationPlayer).pause()
		# La cabeza: arriba de todo del modelo; la cámara de frente, apenas de costado
		var top := 0.0
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			top = maxf(top, (mi as MeshInstance3D).get_aabb().end.y)
		var look := Vector3(0.0, top * 0.82, 0.0)
		_cam.position = look + Vector3(0.4, 0.1, 1.7)   # con la punta del pelo adentro
		_cam.look_at(look, Vector3.UP)
	if code < 0:   # la silueta: todo en un marrón casi negro, sin luz
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.13, 0.09, 0.06)
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for mi in _model.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count(): (mi as MeshInstance3D).set_surface_override_material(i, dark)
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
			var mat: BaseMaterial3D = base.duplicate()
			mat.albedo_color = [Color.WHITE, PeopleBalance.SKIN[skin], PeopleBalance.HAIR[hair], PeopleBalance.CLOTHES[clothes]][role]
			m.set_surface_override_material(i, mat)
