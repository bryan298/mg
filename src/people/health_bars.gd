class_name HealthBars
extends MultiMeshInstance3D
## Las barritas de vida sobre la cabeza, como en Farthest Frontier: por defecto solo de quien
## está en combate (lo atacó un enemigo hace menos de COMBAT_SHOW s: su opción "solo unidades en
## combate"); el hambre o el frío no la muestran (eso va en la carta). F3 pasa a todos y a
## ninguna. Un MultiMesh para todos (de cerca y de lejos), con health_bar.gdshader. Lee la
## gente; no decide nada.

enum { COMBAT, ALL, NONE }
const MODE_NAMES := {COMBAT: "solo en combate", ALL: "todos", NONE: "ninguna"}
const ABOVE_HEAD: float = 0.45     ## m sobre la coronilla

var people: People = null
var terrain: TerrainData = null
var mode := COMBAT
var shown: int = 0                 ## cuántas se ven ahora (para las sondas)
var _buf := PackedFloat32Array()
var _uploads: int = 0              ## cuántas veces se subió `multimesh.buffer` a GPU (fase 10 de Gemini)

func setup(p_people: People, p_terrain: TerrainData) -> void:
	people = p_people
	terrain = p_terrain
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/people/health_bar.gdshader")
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 64
	mm.visible_instance_count = 0
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Que no la recorte su caja: las barras van donde está la gente
	custom_aabb = AABB(Vector3(-10, -50, -10), Vector3(terrain.world_size() + 20, 200, terrain.world_size() + 20)) if terrain else AABB()

## ¿Se le ve la barrita? (puro): en combate, solo a quien atacó un enemigo hace poco.
static func visible_for(combat_left: float, p_mode: int) -> bool:
	match p_mode:
		ALL: return true
		NONE: return false
	return combat_left > 0.0

func next_mode() -> String:
	mode = (mode + 1) % 3
	return MODE_NAMES[mode]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		Events.say("Barras de vida: " + next_mode(), "info")
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if people == null: return
	var mm := multimesh
	if mode == NONE:
		if shown != 0 or mm.visible_instance_count != 0:
			mm.visible_instance_count = 0
			shown = 0
		return
	var list: Array = people.all()
	var n := 0
	for p in list:
		if visible_for(p.combat_left, mode) and not p.hidden(): n += 1
	if n == 0:   # sin barras visibles: no recorre por segunda vez ni reenvía 20 KB a la GPU cada cuadro (fase 10 de Gemini)
		if shown != 0 or mm.visible_instance_count != 0:
			mm.visible_instance_count = 0
			shown = 0
		return
	if mm.instance_count < n:
		mm.instance_count = ((n + 63) / 64) * 64
	if _buf.size() != mm.instance_count * 16: _buf.resize(mm.instance_count * 16)
	var o := 0
	var day := float(Clock.day)
	for p in list:
		if not visible_for(p.combat_left, mode) or p.hidden(): continue   # adentro de la carpa, no
		var top: float = p.head_height(day) + ABOVE_HEAD
		var at: Vector3 = p.perched_at()   # el vigía, arriba de la torre (fase 2 de Gemini, 8-dic)
		if at == Vector3.INF: at = Vector3(p.position.x, terrain.ground_height(p.position.x, p.position.z) if terrain else p.position.y, p.position.z)
		var y: float = at.y + top
		_buf[o] = 1.0; _buf[o + 1] = 0.0; _buf[o + 2] = 0.0; _buf[o + 3] = at.x
		_buf[o + 4] = 0.0; _buf[o + 5] = 1.0; _buf[o + 6] = 0.0; _buf[o + 7] = y
		_buf[o + 8] = 0.0; _buf[o + 9] = 0.0; _buf[o + 10] = 1.0; _buf[o + 11] = at.z
		_buf[o + 12] = p.health / PeopleBalance.HEALTH_MAX
		_buf[o + 13] = 0.0; _buf[o + 14] = 0.0; _buf[o + 15] = 0.0
		o += 16
	mm.buffer = _buf
	_uploads += 1
	mm.visible_instance_count = n
	shown = n
