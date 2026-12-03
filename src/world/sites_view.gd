class_name SitesView
extends Node3D
## Dibuja las obras (paso 9.2): mientras se junta el material, las estacas con la soga
## (`obra.glb`) y el material que ya llegó apilado al lado; cuando la levantan, se levanta de
## ABAJO HACIA ARRIBA (rise.gdshader): primero el armazón, pieza a pieza desde las soleras
## hasta la cumbrera, y en la segunda mitad la choza se va llenando adentro del armazón (las
## paredes, después el techo). Terminada, el edificio entero. Antes el armazón crecía
## aplastado (escala en y) y el techo aparecía chato en el suelo. Lee `Sites`; no decide nada.

const MODELS := "res://assets/buildings/salmar/%s.glb"
const RISE := preload("res://src/world/shaders/rise.gdshader")
const FRAME_UNTIL: float = 0.5     ## con armazón: hasta acá sube el armazón; después, el edificio adentro

var sites: Sites = null
var _nodes := {}                   ## id → {marker, building, stack}

func setup(p_sites: Sites) -> void:
	sites = p_sites
	sites.changed.connect(refresh)
	sites.removed.connect(func(id: int):
		if _nodes.has(id):
			(_nodes[id].root as Node).queue_free()
			_nodes.erase(id))
	for s in sites.sites: refresh(s.id)

func refresh(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty(): return
	if not _nodes.has(id):
		var root := Node3D.new()
		root.name = "Obra_%d" % id
		add_child(root)
		var frame_model: String = Sites.BUILDINGS[s.tipo].get("armazon", "")
		_nodes[id] = {"root": root, "marker": _load("obra", root), "building": _load(Sites.model_of(s.tipo), root), "stack": _load("pila_madera", root),
			"frame": _load(frame_model, root) if frame_model != "" else null, "dirt": _dirt(root, s.tipo)}
	var e: Dictionary = _nodes[id]
	var root: Node3D = e.root
	root.transform = Transform3D(Basis(Vector3.UP, float(s.yaw)), s.pos)
	var p := sites.progress(id)
	var done: bool = s.estado == "lista"
	(e.marker as Node3D).visible = not done
	# Levantándose, de abajo hacia arriba: con armazón, primero el armazón y después el edificio
	# adentro; sin armazón, el edificio solo. Terminado: el edificio, con sus materiales.
	var b: Node3D = e.building
	var f: Node3D = e.get("frame")
	if f:
		f.visible = not done and p > 0.0
		if f.visible: _cut(f, e, "rise_frame", rise_height(p / FRAME_UNTIL))
		b.visible = done or p > FRAME_UNTIL
		if b.visible: _cut(b, e, "rise_building", 1.0 if done else rise_height((p - FRAME_UNTIL) / (1.0 - FRAME_UNTIL)))
	else:
		b.visible = done or p > 0.0
		if b.visible: _cut(b, e, "rise_building", 1.0 if done else rise_height(p))
	# El material que ya llegó, apilado adelante (se va gastando a medida que se levanta)
	var want: int = int(Sites.BUILDINGS[s.tipo].pide.get("madera", 0))
	var got: int = int(s.llego.get("madera", 0))
	var left := 0.0 if done or want == 0 else float(got) / float(want) * (1.0 - p)
	if done and Sites.BUILDINGS[s.tipo].has("camas") and not e.has("smoke"):
		e["smoke"] = _smoke(root)
	var st: Node3D = e.stack
	st.visible = left > 0.01
	st.transform = Transform3D(Basis.from_scale(Vector3(0.6, maxf(left, 0.05), 0.6)), Vector3(0.0, 0.0, 3.4))

## Qué parte del alto se ve (puro): con el primer golpe ya están las soleras (el 12 %) y llega
## entero al final de su tramo.
static func rise_height(k: float) -> float:
	return clampf(0.12 + 0.88 * clampf(k, 0.0, 1.0), 0.12, 1.0)

## Muestra el modelo hasta `frac` de su alto: con 1, sus materiales de siempre; si no, los del
## corte (uno por superficie, hechos una vez y guardados en la obra).
func _cut(model: Node3D, e: Dictionary, key: String, frac: float) -> void:
	var mis: Array = model.find_children("*", "MeshInstance3D", true, false)
	if frac >= 1.0:
		if e.get(key + "_on", false):
			e[key + "_on"] = false
			for mi in mis:
				for i in (mi as MeshInstance3D).mesh.get_surface_count(): (mi as MeshInstance3D).set_surface_override_material(i, null)
		return
	if not e.has(key):
		var mats := {}
		for mi in mis:
			var m := mi as MeshInstance3D
			var list: Array = []
			for i in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(i)
				var sm := ShaderMaterial.new()
				sm.shader = RISE
				sm.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else Color(0.6, 0.45, 0.26))
				sm.set_shader_parameter("roughness", (src as BaseMaterial3D).roughness if src is BaseMaterial3D else 0.85)
				list.append(sm)
			mats[m] = list
		e[key] = {"mats": mats, "top": _top_of(mis)}
	var info: Dictionary = e[key]
	var cut: float = float(info.top) * frac
	for m in info.mats:
		var list: Array = info.mats[m]
		for i in list.size():
			(list[i] as ShaderMaterial).set_shader_parameter("cut_y", cut)
			if not e.get(key + "_on", false): (m as MeshInstance3D).set_surface_override_material(i, list[i])
	e[key + "_on"] = true

static func _top_of(mis: Array) -> float:
	var top := 0.1
	for mi in mis: top = maxf(top, (mi as MeshInstance3D).mesh.get_aabb().end.y)
	return top + 0.02

## La tierra pisada debajo del edificio (la referencia del usuario: cada edificio está sobre su
## parche de tierra). Un decal que se proyecta sobre el suelo, del tamaño de la obra con margen.
const DIRT_SEED: int = 31
static var _dirt_tex: ImageTexture = null
func _dirt(parent: Node3D, tipo: String) -> Decal:
	var info: Dictionary = Sites.BUILDINGS[tipo]
	var w: float = float(info.get("ancho", info.get("solido", [info.radio * 2.0])[0])) + 2.6
	var d: float = float(info.get("fondo", info.get("solido", [0.0, info.radio * 2.0])[1])) + 2.6
	var dc := Decal.new()
	dc.name = "TierraPisada"
	dc.size = Vector3(w, 6.0, d)
	dc.position = Vector3(0.0, 1.0, 0.0)
	dc.texture_albedo = dirt_texture()
	dc.albedo_mix = 0.85
	dc.upper_fade = 0.2
	dc.lower_fade = 0.2
	dc.cull_mask = TerrainView.GROUND_LAYER   # solo el suelo: ni la gente ni el edificio
	parent.add_child(dc)
	return dc

## La textura de la tierra pisada (hecha una vez, sin archivos): marrón claro con manchas y el borde
## desparejo que se desvanece en el pasto.
static func dirt_texture() -> ImageTexture:
	if _dirt_tex: return _dirt_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = DIRT_SEED
	noise.frequency = 0.06
	var edge := FastNoiseLite.new()
	edge.seed = DIRT_SEED + 7
	edge.frequency = 0.035
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			var r := pow(pow(absf(u), 2.6) + pow(absf(v), 2.6), 1.0 / 2.6)   # entre círculo y cuadrado
			r += edge.get_noise_2d(x, y) * 0.18
			var a := 1.0 - smoothstep(0.72, 0.98, r)
			var k := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var c := Color(0.50, 0.39, 0.25).lerp(Color(0.62, 0.50, 0.33), k)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * (0.82 + 0.18 * k)))
	_dirt_tex = ImageTexture.create_from_image(img)
	return _dirt_tex

## El humo de la chimenea (como en la referencia): bocanadas grises que suben, se agrandan y se
## desvanecen. La chimenea está atrás a la derecha (tools/blender/salmar_obras.py).
const CHIMNEY := Vector3(1.35, 4.6, -1.35)
func _smoke(parent: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Humo"
	p.position = CHIMNEY
	p.amount = 18
	p.lifetime = 5.5
	p.preprocess = 5.0
	p.local_coords = false
	p.direction = Vector3(0.15, 1.0, 0.0)
	p.spread = 12.0
	p.gravity = Vector3(0.25, 0.35, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.8
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.88, 0.86, 0.83, 0.8))
	grad.set_color(1, Color(0.80, 0.80, 0.80, 0.0))
	p.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var tex := GradientTexture2D.new()   # una bocanada redonda y blanda
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = tex
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

func _load(model: String, parent: Node3D) -> Node3D:
	var n: Node3D = (load(MODELS % model) as PackedScene).instantiate()
	parent.add_child(n)
	return n
