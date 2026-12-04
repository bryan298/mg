class_name GrassView
extends Node3D
## Matas de pasto (referencia `docs/referencias/fase0/pradera_viento.jpg`): manojos de
## hojas anchas y curvas que se abren hacia afuera, en MultiMesh por trozo de 64 m, que se
## ven hasta VIEW_DIST y se desvanecen. Las reparte VegetationPlanner.grass_plan con el
## color del suelo donde nace cada una (va por instancia, en INSTANCE_CUSTOM): la base más
## oscura, la punta clara, y el viento las peina y las mece (shaders/grass.gdshader).

const SHADER := preload("res://src/world/shaders/grass.gdshader")
const CHUNK: float = 64.0
const VIEW_DIST: float = 100.0
const NEAR_DIST: float = 45.0   ## hasta acá la mata entera; más lejos, una de FAR_BLADES hojas
const FAR_BLADES: int = 9
const BLADES: int = 26
const CLUMP_R: float = 0.42   ## radio donde nacen las hojas: manojos anchos que se tocan y hacen alfombra

var material: ShaderMaterial = null
var _chunks := {}                  ## trozo → [MultiMesh de cerca, MultiMesh de lejos] (para sacar pasto)
var instance_count: int = 0

## plan: {"xf": [Transform3D], "col": PackedColorArray (sRGB; a = azar de la mata)}.
func build(plan: Dictionary, noise_tex: Texture2D = null) -> void:
	for c in get_children(): c.queue_free()
	instance_count = 0
	_chunks.clear()
	material = ShaderMaterial.new()
	material.shader = SHADER
	if noise_tex: material.set_shader_parameter("noise_tex", noise_tex)
	var xfs: Array = plan.get("xf", [])
	var cols: PackedColorArray = plan.get("col", PackedColorArray())
	if xfs.is_empty(): return
	var mesh := clump_mesh()
	mesh.surface_set_material(0, material)
	var far_mesh := clump_mesh(3, FAR_BLADES)
	far_mesh.surface_set_material(0, material)
	var groups := {}
	for i in xfs.size():
		var o: Vector3 = xfs[i].origin
		var key := Vector2i(int(o.x / CHUNK), int(o.z / CHUNK))
		if not groups.has(key): groups[key] = []
		groups[key].append(i)
	for key in groups:
		var idx: Array = groups[key]
		_chunks[key] = []
		# El mismo trozo dos veces: de cerca la mata entera, de lejos la de pocas hojas
		for lod in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh if lod == 0 else far_mesh
			mm.instance_count = idx.size()
			for n in idx.size():
				var i: int = idx[n]
				mm.set_instance_transform(n, xfs[i])
				var c: Color = cols[i] if i < cols.size() else Color(0.4, 0.5, 0.2, 0.5)
				var lin := Color(c.r, c.g, c.b).srgb_to_linear()
				mm.set_instance_custom_data(n, Color(lin.r, lin.g, lin.b, c.a))
			_chunks[key].append(mm)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lod == 0:
				mmi.visibility_range_end = NEAR_DIST
				mmi.visibility_range_end_margin = 8.0
			else:
				mmi.visibility_range_begin = NEAR_DIST
				mmi.visibility_range_begin_margin = 8.0
				mmi.visibility_range_end = VIEW_DIST
				mmi.visibility_range_end_margin = 20.0
			# Sin fundido: con FADE_SELF cada trozo en la franja de transición se dibuja como
			# transparente (sin pre-paso de profundidad) y con dos niveles siempre hay muchos
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			add_child(mmi)
		instance_count += idx.size()

## Saca el pasto de un círculo (una obra nueva: paso 9.2): sus matas quedan en escala cero.
## Devuelve cuántas sacó (las de cerca; las de lejos son las mismas).
func clear_circle(center: Vector2, r: float) -> int:
	var n := 0
	var k0 := Vector2i(int((center.x - r) / CHUNK), int((center.y - r) / CHUNK))
	var k1 := Vector2i(int((center.x + r) / CHUNK), int((center.y + r) / CHUNK))
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			var pair: Array = _chunks.get(Vector2i(kx, kz), [])
			for lod in pair.size():
				var mm: MultiMesh = pair[lod]
				for i in mm.instance_count:
					var xf := mm.get_instance_transform(i)
					if Vector2(xf.origin.x, xf.origin.z).distance_to(center) > r or xf.basis.get_scale().x < 0.001: continue
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))
					if lod == 0: n += 1
	return n

## Las matas que hay en un círculo (las dos capas de detalle), para sacarlas y devolverlas después
## (los campos, FieldsView): [[MultiMesh, índice, Transform3D], …]. Las ya sacadas no cuentan.
func instances_in(center: Vector2, r: float) -> Array:
	var out: Array = []
	var k0 := Vector2i(int((center.x - r) / CHUNK), int((center.y - r) / CHUNK))
	var k1 := Vector2i(int((center.x + r) / CHUNK), int((center.y + r) / CHUNK))
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			for mm in _chunks.get(Vector2i(kx, kz), []):
				for i in (mm as MultiMesh).instance_count:
					var xf := (mm as MultiMesh).get_instance_transform(i)
					if Vector2(xf.origin.x, xf.origin.z).distance_to(center) > r or xf.basis.get_scale().x < 0.001: continue
					out.append([mm, i, xf])
	return out

## Esconde (o devuelve, con `back`) las matas de `list` (de `instances_in`).
static func hide_list(list: Array, back: bool = false) -> void:
	for e in list:
		var xf: Transform3D = e[2]
		(e[0] as MultiMesh).set_instance_transform(int(e[1]), xf if back else Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))

## ¿Queda pasto en ese círculo? (para las pruebas y las sondas)
func grass_in(center: Vector2, r: float) -> int:
	var n := 0
	var key := Vector2i(int(center.x / CHUNK), int(center.y / CHUNK))
	for mm in _chunks.get(key, []).slice(0, 1):
		for i in (mm as MultiMesh).instance_count:
			var xf := (mm as MultiMesh).get_instance_transform(i)
			if Vector2(xf.origin.x, xf.origin.z).distance_to(center) <= r and xf.basis.get_scale().x > 0.001: n += 1
	return n

## Un manojo de BLADES hojas: cada una es una cinta ancha que se afina hasta la punta y se
## curva hacia afuera (un tramo y la punta: 3 triángulos). Las de afuera, más bajas y más
## abiertas: el manojo se ve redondo, como en la referencia. Determinista. UV.y es la
## altura relativa (0 en la raíz, 1 en la punta): el shader la usa para el color y el viento.
static func clump_mesh(seed: int = 3, blades: int = BLADES) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := sqrt(float(BLADES) / blades)   # con menos hojas, más anchas: de lejos tapa igual
	for b in blades:
		var ang := b * TAU / blades + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var r := sqrt(rng.randf()) * CLUMP_R              # raíz dentro del manojo
		var root := out * r
		var outer := r / CLUMP_R
		var h := rng.randf_range(0.6, 0.95) * (1.0 - 0.35 * outer)
		var wdt := rng.randf_range(0.08, 0.12) * wide
		var curl := rng.randf_range(0.2, 0.35) * h * (0.6 + outer)   # las de afuera se abren más
		# Tres alturas: raíz, quiebre y punta
		var pts: Array = []
		for k in 3:
			var t := [0.0, 0.55, 1.0][k] as float
			var centre := root + out * (curl * t * t) + Vector3(0.0, h * (t - 0.2 * t * t), 0.0)
			var half := wdt * pow(1.0 - t, 0.7) * 0.5
			pts.append([centre - side * half, centre + side * half, t])
		var a0: Vector3 = pts[0][0]
		var a1: Vector3 = pts[0][1]
		var b0: Vector3 = pts[1][0]
		var b1: Vector3 = pts[1][1]
		_tri(st, a0, a1, b1, 0.0, 0.0, pts[1][2])
		_tri(st, a0, b1, b0, 0.0, pts[1][2], pts[1][2])
		var tip: Vector3 = (pts[2][0] + pts[2][1]) * 0.5
		_tri(st, b0, b1, tip, pts[1][2], pts[1][2], 1.0)
	return st.commit()

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ha: float, hb: float, hc: float) -> void:
	var n := (b - a).cross(c - a).normalized()
	for v in [[a, ha], [b, hb], [c, hc]]:
		st.set_normal(n)
		st.set_uv(Vector2(0.0, v[1]))
		st.add_vertex(v[0])
