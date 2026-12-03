class_name LeafView
extends CPUParticles3D
## Lo que se vuela de los árboles: hojas doradas, naranjas y rojizas en otoño, y pétalos
## rosados en primavera (solo de los robles y abedules en flor). Nacen en las copas de los
## árboles cercanos a la cámara (puntos de emisión que se rearman cuando la cámara se
## mueve), bajan despacio dando vueltas y el viento las lleva: con ráfagas, más.
## Los cálculos (qué árboles, cuánto) son puros, con tests.
## En la CPU y no en la GPU: un GPUParticles3D cuesta ~0,5 ms fijos por sí solo (aun oculto
## o con 100 partículas: 88 → 84 FPS frente al bosque), y 400 hojas en la CPU no se notan.

const MAX_LEAVES: int = 400
const NEAR: float = 75.0          ## m alrededor de la cámara de donde salen
const MAX_TREES: int = 45         ## copas que emiten a la vez (las más cercanas: con muchas, cada una soltaba tres hojas)
const CROWN_R: float = 1.1        ## m: cada copa suelta desde varios puntos alrededor (de uno solo salían en racimo)
const PER_CROWN: int = 5
const REBUILD_MOVE: float = 12.0  ## m que se mueve la cámara para rearmar los puntos
const FALL_TIME: float = 2.8      ## s que tarda en caer una hoja (del borde de abajo de la copa al suelo)

var weather: WeatherState = null
var rig: Node3D = null
var _crowns: Array = []           ## [[posición de la copa, azar]] (VegetationView.deciduous_crowns)
var _at := Vector3(INF, 0, INF)
var _mode := ""                   ## "hojas", "petalos" o "" (nada)
var _level := -1                  ## cuánto se vuela, en pasos (cambiar `amount` reinicia: solo al cambiar de paso)
var _leaf_ramp: Gradient = null
var _petal_ramp: Gradient = null

func setup(p_weather: WeatherState, p_rig: Node3D, crowns: Array) -> void:
	weather = p_weather
	rig = p_rig
	_crowns = crowns
	amount = MAX_LEAVES
	lifetime = FALL_TIME
	local_coords = false
	visibility_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 150, 4000))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	direction = Vector3(0, -1, 0)
	initial_velocity_min = 0.6
	initial_velocity_max = 0.95
	gravity = Vector3.ZERO
	# El vaivén de la hoja sale de la dirección al azar y del giro
	spread = 55.0
	angle_min = 0.0
	angle_max = 360.0
	angular_velocity_min = -220.0
	angular_velocity_max = 220.0
	scale_amount_min = 1.0
	scale_amount_max = 1.5
	# Al final de su vida se achica: llega al suelo y desaparece sin cortar en seco
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(0.85, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = fade
	_leaf_ramp = _ramp([Color(0.86, 0.62, 0.16), Color(0.82, 0.42, 0.14), Color(0.66, 0.24, 0.12), Color(0.9, 0.72, 0.25)])
	_petal_ramp = _ramp([Color(0.96, 0.74, 0.8), Color(0.98, 0.86, 0.9), Color(0.92, 0.64, 0.72)])
	mesh = leaf_mesh()
	emitting = false
	visible = false

## Los colores posibles (cada hoja toma uno al azar), en franjas: sin degradé, para que
## no salgan colores intermedios barrosos
static func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / cols.size())
		cs.append((cols[i] as Color).srgb_to_linear())   # el color de la partícula llega lineal al shader: en sRGB salían casi blancas
	g.offsets = offs
	g.colors = cs
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	return g

## Una hoja: un rombo alargado de 24 × 14 cm con su nervio (dos triángulos de cada lado,
## uno más oscuro), de frente a la cámara, con luz. El doble de una hoja de verdad: del
## tamaño real no se veía con el zoom de juego (como los copos).
static func leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, 0.12, 0)
	var base := Vector3(0, -0.12, 0)
	var l := Vector3(-0.07, 0.01, 0)
	var r := Vector3(0.07, -0.01, 0)
	for tri in [[tip, l, base, 1.0], [tip, base, r, 0.82]]:
		st.set_color(Color(tri[3], tri[3], tri[3]))
		st.set_normal(Vector3(0, 0, 1))
		for k in 3: st.add_vertex(tri[k])
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	m.surface_set_material(0, mat)
	return m

## Qué se vuela con esta estación (puro): "petalos" con los árboles en flor, "hojas" en
## otoño, "" si nada; y cuánto (0 … 1), más con viento.
static func mode_for(look: Dictionary, wind_strength: float) -> Dictionary:
	var gust := clampf(0.35 + wind_strength * 2.2, 0.0, 1.0)
	if float(look.get("bloom", 0.0)) > 0.3:
		return {"mode": "petalos", "amount": float(look.bloom) * gust * 0.6}
	var fall := float(look.get("autumn", 0.0)) * (1.0 - float(look.get("winter", 0.0)))
	if fall > 0.25:
		return {"mode": "hojas", "amount": fall * gust}
	return {"mode": "", "amount": 0.0}

## Los puntos de donde salen (puro): las copas más cercanas a `at`, hasta MAX_TREES, cada
## una con PER_CROWN puntos repartidos en su borde de abajo; con pétalos, solo las de los
## árboles en flor (el mismo azar que el shader).
static func emitters(crowns: Array, at: Vector3, mode: String) -> PackedVector3Array:
	var near: Array = []
	for c in crowns:
		var p: Vector3 = c[0]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d > NEAR: continue
		if mode == "petalos" and float((c[1] as Vector2).x) >= VegetationView.BLOSSOM_SHARE: continue
		near.append([d, p])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var out := PackedVector3Array()
	for i in mini(near.size(), MAX_TREES):
		var c: Vector3 = near[i][1]
		for k in PER_CROWN:
			var a := (k + 0.37 * i) * TAU / PER_CROWN
			out.append(c + Vector3(cos(a), 0.0, sin(a)) * CROWN_R * (0.5 + 0.5 * fposmod(k * 0.618 + i * 0.31, 1.0)))
	return out

func _process(_delta: float) -> void:
	if weather == null or rig == null: return
	var m := mode_for(weather.season_look, float(weather.wind.get("strength", 0.12)))
	# Con lluvia o nieve no se vuelan (pegadas al suelo mojado)
	var amt: float = float(m.amount) * (1.0 - weather.precipitation())
	var level := clampi(roundi(amt * 4.0), 0, 4)
	var at := rig.global_position
	if m.mode != _mode or Vector2(at.x - _at.x, at.z - _at.z).length() > REBUILD_MOVE:
		_mode = m.mode
		_at = at
		_rebuild()
	if level != _level and level > 0:
		amount = maxi(MAX_LEAVES * level / 4, 1)
	_level = level
	var on := level > 0 and not emission_points.is_empty()
	visible = on
	emitting = on
	if not on: return
	# El viento las lleva de costado (con ráfagas, más lejos)
	var w: Dictionary = weather.wind
	var d: Vector3 = w.get("dir", Vector3(0.8, 0, 0.6))
	var s: float = w.get("strength", 0.2)
	gravity = Vector3(d.x * s * 6.0, -0.15, d.z * s * 6.0)

func _rebuild() -> void:
	emission_points = emitters(_crowns, _at, _mode) if _mode != "" else PackedVector3Array()
	color_initial_ramp = _petal_ramp if _mode == "petalos" else _leaf_ramp
