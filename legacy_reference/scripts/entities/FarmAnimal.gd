class_name FarmAnimal
extends Node3D
## Un animal de la aldea (arte nuevo, tools/blender/salmar_animales.py): pasea cerca
## de su lugar (su edificio), come, se echa o se sienta, y huye de lobos y bandidos.
## Los modelos miran a +Z como los aldeanos.

const DIR := "res://assets/animales/"
const ANIM_LOOP := ["quieto", "caminar", "correr", "comer", "rodar"]
## Velocidad al pasear y radio del paseo, por especie.
const WALK := {"gallina": 0.7, "perro": 1.3, "gato": 0.9, "oveja": 0.7, "cabra": 0.8, "cerdo": 0.6,
	"vaca": 0.6, "caballo": 1.0, "buey": 0.55}
const ROAM := {"gallina": 6.0, "perro": 14.0, "gato": 8.0, "oveja": 11.0, "cabra": 11.0, "cerdo": 7.0,
	"vaca": 10.0, "caballo": 9.0, "buey": 7.0}
const FLEE_RADIUS := 12.0
const FAR_HIDE := 150.0

static var _packed := {}

var species := "gallina"
var anchor := Vector3.ZERO
var _model: Node3D = null
var _anim: AnimationPlayer = null
var _world: Node = null
var _goal := Vector3.INF
var _wait := 0.0
var _scan := 0.0
var _lod := 0.0
var _hidden := false
var _threat: Node3D = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("farm_animals")
	_world = get_node_or_null("/root/Main/WorldGenerator")
	_rng.seed = hash(str(get_instance_id()))
	_scan = _rng.randf() * 0.5
	_wait = _rng.randf_range(0.0, 4.0)
	_build()
	_snap()
	rotation.y = _rng.randf() * TAU

func _build() -> void:
	var path := DIR + species + ".glb"
	if not _packed.has(path):
		_packed[path] = load(path) if ResourceLoader.exists(path) else null
	var packed: PackedScene = _packed[path]
	if packed == null: return
	_model = packed.instantiate()
	add_child(_model)
	_anim = RivalUnit._find_anim(_model)
	if _anim:
		for lib_name in _anim.get_animation_library_list():
			var lib := _anim.get_animation_library(lib_name)
			for an in lib.get_animation_list():
				lib.get_animation(an).loop_mode = Animation.LOOP_LINEAR if an in ANIM_LOOP else Animation.LOOP_NONE
	_play("quieto")

func _play(n: String) -> void:
	if _anim == null or _hidden: return
	for lib_name in _anim.get_animation_library_list():
		var full: String = n if lib_name == "" else "%s/%s" % [lib_name, n]
		if _anim.has_animation(full):
			if _anim.current_animation != full: _anim.play(full, 0.25)
			return

func _snap() -> void:
	if _world and _world.has_method("get_height"):
		position.y = _world.get_height(global_position.x, global_position.z)

func _physics_process(delta: float) -> void:
	_lod -= delta
	if _lod <= 0.0:
		_lod = 0.5
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam and _model:
			var far := cam.global_position.distance_to(global_position) > FAR_HIDE
			if far != _hidden:
				_hidden = far
				_model.visible = not far
				if _anim:
					if far: _anim.pause()
					else: _anim.play()
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		_threat = _find_threat()
	if _threat:
		var away := global_position - _threat.global_position
		away.y = 0
		if away.length() < 0.1: away = Vector3(1, 0, 0)
		_walk(global_position + away.normalized() * 4.0, delta, float(WALK.get(species, 0.8)) * 3.0, "correr")
		_goal = Vector3.INF
		return
	if _wait > 0.0:
		_wait -= delta
		return
	if _goal == Vector3.INF:
		var r: float = float(ROAM.get(species, 8.0))
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * r
		_goal = anchor + Vector3(cos(a) * d, 0, sin(a) * d)
	if _walk(_goal, delta, float(WALK.get(species, 0.8)), "caminar"):
		_goal = Vector3.INF
		_wait = _rng.randf_range(4.0, 12.0)
		var roll := _rng.randf()
		if species in ["perro", "gato"] and roll < 0.35:
			_play("sentarse")
		elif roll < 0.65:
			_play("comer")
		else:
			_play("quieto")

func _walk(to: Vector3, delta: float, speed: float, anim: String) -> bool:
	var d := Vector3(to.x - global_position.x, 0, to.z - global_position.z)
	var dist := d.length()
	if dist < 0.3: return true
	if _world and _world.has_method("is_water_at") and _world.is_water_at(to.x, to.z):
		_goal = Vector3.INF          # no se mete al agua
		return false
	global_position += d / dist * minf(speed * delta, dist)
	_snap()
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 6.0 * delta)
	_play(anim)
	return false

func _find_threat() -> Node3D:
	for g in ["wolves", "bandits"]:
		for e in get_tree().get_nodes_in_group(g):
			if e is Node3D and is_instance_valid(e) and (not ("is_alive" in e) or e.is_alive):
				if (e as Node3D).global_position.distance_to(global_position) < FLEE_RADIUS:
					return e
	return null
