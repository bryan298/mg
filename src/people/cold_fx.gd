class_name ColdFx
extends Node3D
## El aliento que se ve con frío (paso 8.2, la referencia: "small white puffs of breath"): con el
## aire bajo BREATH_BELOW, cada uno de los que se ven de cerca suelta una bocanada blanca cada
## tanto, delante de la cara. Solo dibuja: lee la gente, su pose (PeopleView) y el aire (PeopleSim).

const BREATH_BELOW: float = 5.0    ## °C del aire
const EVERY_S: float = 1.9         ## cada cuánto respira cada uno (s reales)
const POOL: int = 16

var people: People = null
var view: PeopleView = null
var sim: PeopleSim = null
var _pool: Array = []
var _next := 0
var _clock := {}                   ## id → s hasta la próxima bocanada
var stats := {"puffs": 0}

func setup(p_people: People, p_view: PeopleView, p_sim: PeopleSim) -> void:
	people = p_people
	view = p_view
	sim = p_sim
	for i in POOL: _pool.append(_make())

func _process(delta: float) -> void:
	if sim == null or sim.air_c >= BREATH_BELOW:
		_clock.clear()
		return
	for id in view._near:
		var p := people.get_person(id)
		if p == null or p.hidden(): continue
		var left: float = _clock.get(id, fposmod(float(id) * 0.37, EVERY_S)) - delta
		if left > 0.0:
			_clock[id] = left
			continue
		_clock[id] = EVERY_S * (0.8 if p.walking else 1.0)
		var body: Dictionary = view._near[id]
		var node: Node3D = body.node
		var fwd := node.global_transform.basis.z.normalized()
		var top := node.global_transform.origin + Vector3.UP * (1.45 * node.global_transform.basis.y.length())
		_puff(top + fwd * 0.28, fwd)

func _puff(at: Vector3, dir: Vector3) -> void:
	var cp: CPUParticles3D = _pool[_next]
	_next = (_next + 1) % _pool.size()
	cp.global_position = at
	cp.direction = (dir + Vector3.UP * 0.4).normalized()
	cp.restart()
	cp.emitting = true
	stats.puffs += 1

func _make() -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.name = "Aliento"
	cp.one_shot = true
	cp.emitting = false
	cp.amount = 4
	cp.lifetime = 1.1
	cp.explosiveness = 0.7
	cp.local_coords = false
	cp.spread = 18.0
	cp.gravity = Vector3(0, 0.25, 0)
	cp.initial_velocity_min = 0.25
	cp.initial_velocity_max = 0.45
	cp.scale_amount_min = 0.5
	cp.scale_amount_max = 0.8
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.35))
	curve.add_point(Vector2(1.0, 1.3))
	cp.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.55))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	cp.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = tex
	quad.material = mat
	cp.mesh = quad
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cp)
	return cp
