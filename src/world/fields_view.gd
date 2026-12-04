class_name FieldsView
extends Node3D
## Los campos dibujados (la siembra, parte 3: docs/referencias/fase11/siembra_2_campos.jpg,
## siembra_3_cultivos.jpg y siembra_5_clima.jpg). Por campo, tres capas:
## - el suelo: surcos de verdad (geometría facetada) en las celdas que no son pasto, con el color
##   de lo que pasa en cada una (arada, sembrada, cosechada, tierra vieja, barbecho) y un borde que
##   baja al terreno, como el terrón de la referencia;
## - las matas: un MultiMesh por campo con la mata de su cultivo y su etapa, a lo largo de los
##   lomos; lo que cambia sin rehacerlas (cuánto creció dentro de la etapa, la salud, lo tardío, lo
##   que mató el invierno) va por instancia (shaders/crop.gdshader);
## - lo demás: las estacas y la soga del campo recién trazado, el rastrojo y las parvas de lo
##   cosechado, las flores del barbecho.
## Cada celda sale de `cell_states` (puro), en el orden en que se trabaja (Fields.strip_spot): así el
## campo a medio arar o a medio cosechar se ve tal cual. El pasto del terreno se saca de las celdas
## que dejan de ser pasto (GrassView.clear_where).

const CROPS_SCENE := "res://assets/fields/cultivos.glb"
const CROP_SHADER := preload("res://src/world/shaders/crop.gdshader")
const RIDGES: int = 4               ## surcos por celda (uno por metro)
const RIDGE_H: float = 0.13         ## lo que sube el lomo de la tierra recién arada
const PLANT_STEP: float = 0.66      ## matas a lo largo del lomo (de 0,6 m de ancho: hacen alfombra)
const LIFT: float = 0.04            ## el suelo del campo, apenas arriba del terreno
const SKIRT: float = 0.14           ## el borde del terrón, que baja al terreno
const VIEW_DIST: float = 170.0
const TICK: float = 0.5
const DEAD_DAYS: float = 3.0        ## lo que mató el invierno queda tirado estos días
const YOUNG_UNTIL: float = 0.35     ## la parte del crecimiento con la mata joven (después, a medias)
const STUBBLE_CROPS := ["trigo", "lino"]   ## los que dejan rastrojo; nabos y habas dejan la tierra removida

## El suelo de cada estado de celda: [lomo, fondo] (sRGB) y cuánto sube el lomo.
const GROUND := {
	"arado": [Color(0.42, 0.27, 0.15), Color(0.23, 0.14, 0.08), 1.0],
	"sembrado": [Color(0.52, 0.37, 0.22), Color(0.26, 0.16, 0.09), 1.0],
	"cultivo": [Color(0.40, 0.26, 0.15), Color(0.23, 0.14, 0.08), 1.0],
	"cosechado": [Color(0.82, 0.72, 0.44), Color(0.62, 0.52, 0.30), 0.35],
	"rastrojo": [Color(0.76, 0.66, 0.40), Color(0.58, 0.48, 0.28), 0.35],
	"tierra": [Color(0.45, 0.31, 0.19), Color(0.33, 0.22, 0.13), 0.5],
	"barbecho": [Color(0.40, 0.55, 0.21), Color(0.35, 0.49, 0.19), 0.12],
}
const EDGE := Color(0.22, 0.14, 0.08)

var fields: Fields = null
var terrain: TerrainData = null
var grass: GrassView = null
var now_days: Callable = Callable()    ## el día corrido (día + hora/24), para lo maduro tardío
var _nodes := {}                       ## campo → {root, key, crops}
var _cleared := {}                     ## campo → {celda: true}: donde ya se sacó el pasto
var _dead := {}                        ## campo → {crop, until}: lo que mató el invierno, tirado
var _t := 0.0
var _crop_mat: ShaderMaterial = null
var _ground_mat: StandardMaterial3D = null
var _stake_mat: StandardMaterial3D = null
var _rope_mat: StandardMaterial3D = null
static var _meshes := {}

func setup(p_fields: Fields, p_terrain: TerrainData, p_grass: GrassView, p_now: Callable) -> void:
	fields = p_fields
	terrain = p_terrain
	grass = p_grass
	now_days = p_now
	_crop_mat = ShaderMaterial.new()
	_crop_mat.shader = CROP_SHADER
	_ground_mat = StandardMaterial3D.new()
	_ground_mat.vertex_color_use_as_albedo = true
	_ground_mat.vertex_color_is_srgb = true
	_ground_mat.roughness = 0.95
	_ground_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_stake_mat = StandardMaterial3D.new()
	_stake_mat.albedo_color = Color(0.48, 0.32, 0.17)
	_rope_mat = StandardMaterial3D.new()
	_rope_mat.albedo_color = Color(0.70, 0.56, 0.34)
	if fields:
		fields.changed.connect(func(_id: int): _t = 0.0)
		fields.lost.connect(func(id: int, crop: String):
			_dead[id] = {"crop": crop, "until": _now() + DEAD_DAYS}
			_t = 0.0)
	refresh()

func _now() -> float:
	return float(now_days.call()) if now_days.is_valid() else 0.0

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0: return
	_t = TICK
	refresh()

## Rehace lo que cambió (un campo nuevo, una franja más trabajada, otra etapa) y pone al día lo que
## va por instancia (lo que creció, la salud, lo tardío).
func refresh() -> void:
	if fields == null: return
	var now := _now()
	var alive := {}
	for f in fields.fields:
		var id := int(f.id)
		alive[id] = true
		var dead: Dictionary = _dead.get(id, {})
		if not dead.is_empty() and now > float(dead.until):
			_dead.erase(id)
			dead = {}
		var key := visual_key(f, not dead.is_empty())
		var e: Dictionary = _nodes.get(id, {})
		if e.is_empty() or String(e.key) != key:
			_rebuild(f, key, dead)
			e = _nodes[id]
		var mmi: GeometryInstance3D = e.get("crops")
		if mmi and is_instance_valid(mmi):
			var u := crop_uniforms(f, now, not dead.is_empty())
			for k in u: mmi.set_instance_shader_parameter(k, u[k])
	for id in _nodes.keys():
		if not alive.has(id):
			(_nodes[id].root as Node).queue_free()
			_nodes.erase(id)

# ── Lo puro ─────────────────────────────────────────────────────────────────

## El estado de cada celda para dibujarla (puro), una por celda en el orden del trabajo (fila por
## fila, como Fields.strip_spot): "pasto" (nada: el terreno con su pasto), "arado", "sembrado",
## "cultivo", "cosechado" (con rastrojo), "rastrojo" (lo del año que cerró), "tierra" (removida, o
## surcos viejos) o "barbecho".
static func cell_states(f: Dictionary) -> Array:
	var total := Farming.cell_count(f)
	var k := clampi(int(round(float(f.work) * total)), 0, total)
	var hist: Array = f.get("history", [])
	var last := String(hist[hist.size() - 1]) if not hist.is_empty() else ""
	var base := "pasto"
	var done := ""
	match String(f.stage):
		"vacio":
			if f.get("rest", false):   # cerró su año: lo que dejó la cosecha, hasta la primavera
				base = "rastrojo" if last in STUBBLE_CROPS else ("barbecho" if last == "barbecho" else "tierra")
			elif Farming.planned(f) == "barbecho":   # el año de descanso
				base = "barbecho" if not hist.is_empty() else "pasto"
			else:   # espera el arado (o lo están arando: las franjas hechas, aradas)
				base = "pasto" if hist.is_empty() else "tierra"
				done = "arado"
		"arado":
			base = "arado"
			done = "sembrado"
		"creciendo":
			base = "cultivo"
		"maduro":
			base = "cultivo"
			done = "cosechado" if String(f.crop) in STUBBLE_CROPS else "tierra"
	var out: Array = []
	for i in total: out.append(done if done != "" and i < k else base)
	return out

## La etapa de la mata que se dibuja (puro): 0 joven, 1 a medias, 2 madura; y cuánto creció dentro
## de esa etapa (0 … 1, para el alto).
static func crop_stage(f: Dictionary) -> Vector2:
	if String(f.stage) == "maduro": return Vector2(2, 1.0)
	var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
	if c.is_empty(): return Vector2(0, 0.0)
	var p := clampf(float(f.grown) / maxf(float(c.dias), 0.001), 0.0, 1.0)
	if p < YOUNG_UNTIL: return Vector2(0, p / YOUNG_UNTIL)
	return Vector2(1, (p - YOUNG_UNTIL) / (1.0 - YOUNG_UNTIL))

## Lo que hace rehacer el campo (puro): la etapa, el cultivo, las franjas hechas, la etapa de la mata
## y lo que mató el invierno. Lo que crece dentro de una etapa no lo rehace (va por instancia).
static func visual_key(f: Dictionary, dead: bool = false) -> String:
	var total := Farming.cell_count(f)
	var k := clampi(int(round(float(f.work) * total)), 0, total)
	var hist: Array = f.get("history", [])
	return "%s|%s|%d|%d|%s|%s|%d|%d|%d|%s" % [f.stage, f.crop, k, int(crop_stage(f).x), str(f.get("rest", false)), Farming.planned(f), hist.size(), int(f.w), int(f.h), str(dead)]

## Lo que va por instancia en las matas (puro): {grow, health, lodge, dead}.
static func crop_uniforms(f: Dictionary, now: float, dead: bool = false) -> Dictionary:
	if dead: return {"grow": 1.0, "health": 0.0, "lodge": 0.8, "dead": 1.0}
	var st := crop_stage(f)
	return {"grow": st.y, "health": float(f.get("health", 1.0)), "lodge": 1.0 - Farming.grace(f, now), "dead": 0.0}

## La celda del campo (i, j) donde cae `p` (puro), o Vector2i(-1, -1) si cae afuera.
static func cell_at(f: Dictionary, p: Vector3) -> Vector2i:
	var local := Basis(Vector3.UP, float(f.yaw)).inverse() * (p - Vector3(f.pos))
	var cm := PeopleBalance.CELL_M
	var i := int(floor(local.x / cm + int(f.w) * 0.5))
	var j := int(floor(local.z / cm + int(f.h) * 0.5))
	if i < 0 or j < 0 or i >= int(f.w) or j >= int(f.h): return Vector2i(-1, -1)
	return Vector2i(i, j)

# ── El dibujo ───────────────────────────────────────────────────────────────

static func mesh(name: String) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(CROPS_SCENE):
		var sc: Node = (load(CROPS_SCENE) as PackedScene).instantiate()
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = (mi as MeshInstance3D).mesh
		sc.free()
	return _meshes.get(name)

func _height(x: float, z: float) -> float:
	return terrain.ground_height(x, z) if terrain else 0.0

func _rebuild(f: Dictionary, key: String, dead: Dictionary) -> void:
	var id := int(f.id)
	if _nodes.has(id): (_nodes[id].root as Node).queue_free()
	var root := Node3D.new()
	root.name = "Campo_%d" % id
	add_child(root)
	var states := cell_states(f)
	var crops := _build_ground(f, states, root, dead)
	_nodes[id] = {"root": root, "key": key, "crops": crops}
	_clear_grass(f, states)

## El suelo y lo que crece encima. Devuelve el MultiMesh de las matas (o null).
func _build_ground(f: Dictionary, states: Array, root: Node3D, dead: Dictionary) -> GeometryInstance3D:
	var w := int(f.w)
	var h := int(f.h)
	var cm := PeopleBalance.CELL_M
	var b := Basis(Vector3.UP, float(f.yaw))
	var pos := Vector3(f.pos)
	var rng := RandomNumberGenerator.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var any_ground := false
	var placed := {}   # malla → [Transform3D]
	var crop_name := ""
	var cs := crop_stage(f)
	if not dead.is_empty(): crop_name = "%s_1" % String(dead.crop)
	elif String(f.crop) != "": crop_name = "%s_%d" % [String(f.crop), int(cs.x)]
	var step_cells := 2 * RIDGES   # medio surco de ancho: lomo y fondo
	for j in h:
		for i in w:
			var state := String(states[j * w + i])
			if state == "pasto": continue
			any_ground = true
			var g: Array = GROUND[state]
			var top_c: Color = g[0]
			var low_c: Color = g[1]
			var ridge := RIDGE_H * float(g[2])
			var x0 := (i - w * 0.5) * cm
			var z0 := (j - h * 0.5) * cm
			# Los alturas de la grilla de la celda: x cada medio metro (fondo, lomo, fondo…), z cada metro
			var grid := []
			for xi in step_cells + 1:
				var col := []
				for zi in RIDGES + 1:
					var lp := Vector3(x0 + xi * cm / step_cells, 0.0, z0 + zi * cm / RIDGES)
					var wp := pos + b * lp
					col.append(Vector3(wp.x, _height(wp.x, wp.z) + LIFT + (ridge if xi % 2 == 1 else 0.0), wp.z))
				grid.append(col)
			for xi in step_cells:
				for zi in RIDGES:
					var a: Vector3 = grid[xi][zi]
					var bb: Vector3 = grid[xi + 1][zi]
					var c: Vector3 = grid[xi + 1][zi + 1]
					var d: Vector3 = grid[xi][zi + 1]
					var ca := top_c if xi % 2 == 1 else low_c
					var cb := top_c if (xi + 1) % 2 == 1 else low_c
					_quad(st, a, bb, c, d, ca, cb, cb, ca)
			# El borde del terrón donde la celda da al pasto o termina el campo
			for side in 4:
				var ni: int = i + [0, 1, 0, -1][side]
				var nj: int = j + [-1, 0, 1, 0][side]
				var open: bool = ni < 0 or nj < 0 or ni >= w or nj >= h or String(states[nj * w + ni]) == "pasto"
				if not open: continue
				var edge: Array = []
				match side:
					0: for xi in step_cells + 1: edge.append(grid[xi][0])
					1: for zi in RIDGES + 1: edge.append(grid[step_cells][zi])
					2: for xi in step_cells + 1: edge.append(grid[step_cells - xi][RIDGES])
					3: for zi in RIDGES + 1: edge.append(grid[0][RIDGES - zi])
				for n in edge.size() - 1:
					var p0: Vector3 = edge[n]
					var p1: Vector3 = edge[n + 1]
					var q0 := Vector3(p0.x, _height(p0.x, p0.z) - SKIRT, p0.z)
					var q1 := Vector3(p1.x, _height(p1.x, p1.z) - SKIRT, p1.z)
					_quad(st, p0, p1, q1, q0, EDGE, EDGE, EDGE, EDGE)
			# Lo que crece o queda encima, a lo largo de los lomos
			rng.seed = hash(Vector3i(int(f.id), i, j))
			var plants := ""
			var step := PLANT_STEP
			match state:
				"cultivo": plants = crop_name
				"tierra": if not dead.is_empty(): plants = crop_name
				"cosechado":
					plants = "rastrojo"
					step = 0.9
				"rastrojo":
					plants = "rastrojo"
					step = 1.3
			if plants != "":
				for r in RIDGES:
					var zz := z0 + rng.randf_range(0.05, 0.3)
					while zz < z0 + cm - 0.1:
						var lp := Vector3(x0 + (r + 0.5) * cm / RIDGES + rng.randf_range(-0.08, 0.08), 0.0, zz)
						_put(placed, plants, pos + b * lp, ridge, rng, b)
						zz += step * rng.randf_range(0.85, 1.15)
			if state == "cosechado" and String(f.crop) == "trigo":   # las parvas que esperan que las lleven
				_put(placed, "parva", pos + b * Vector3(x0 + cm * rng.randf_range(0.3, 0.7), 0.0, z0 + cm * rng.randf_range(0.3, 0.7)), ridge * 0.5, rng, b)
			if state == "barbecho":   # el trébol con flores, salpicado
				for n in 12:
					var lp := Vector3(x0 + rng.randf_range(0.2, cm - 0.2), 0.0, z0 + rng.randf_range(0.2, cm - 0.2))
					_put(placed, "flor_%d" % (n % 2), pos + b * lp, ridge * 0.5, rng, b, 1.5)
	if any_ground:
		var gm := MeshInstance3D.new()
		gm.name = "Suelo"
		st.generate_normals()   # facetadas (grupo -1): la nieve y la luz saben qué cara mira al cielo
		gm.mesh = st.commit()
		gm.material_override = _ground_mat
		gm.visibility_range_end = VIEW_DIST * 1.6
		root.add_child(gm)
		SnowCover.dress(root)   # la nieve encima del campo en invierno (el trigo de invierno asoma)
	var crops: GeometryInstance3D = null
	for name in placed:
		var m := mesh(String(name))
		if m == null: continue
		var xfs: Array = placed[name]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = m
		mm.instance_count = xfs.size()
		for n in xfs.size():
			mm.set_instance_transform(n, xfs[n][0])
			mm.set_instance_custom_data(n, Color(float(xfs[n][1]), 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Matas_" + String(name)
		mmi.multimesh = mm
		mmi.material_override = _crop_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = VIEW_DIST
		root.add_child(mmi)
		if String(name) == crop_name: crops = mmi
	# Las estacas y la soga del campo recién trazado (panel 1 de la referencia)
	if String(f.stage) == "vacio" and (f.get("history", []) as Array).is_empty() and not f.get("rest", false):
		_stakes(f, root)
	return crops

func _put(placed: Dictionary, name: String, wp: Vector3, ridge: float, rng: RandomNumberGenerator, _b: Basis, k: float = 1.0) -> void:
	var y := _height(wp.x, wp.z) + LIFT + ridge
	var s := rng.randf_range(0.85, 1.15) * k
	var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(wp.x, y, wp.z))
	if not placed.has(name): placed[name] = []
	placed[name].append([xf, rng.randf()])

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	for v in [[a, ca], [b, cb], [c, cc], [a, ca], [c, cc], [d, cd]]:
		st.set_color(v[1])
		st.add_vertex(v[0])

func _stakes(f: Dictionary, root: Node3D) -> void:
	var cs := Fields.corners(Vector3(f.pos), float(f.yaw), int(f.w), int(f.h))
	var stake := BoxMesh.new()
	stake.size = Vector3(0.1, 0.75, 0.1)
	for c in cs:
		var mi := MeshInstance3D.new()
		mi.mesh = stake
		mi.material_override = _stake_mat
		mi.position = Vector3(c.x, _height(c.x, c.z) + 0.3, c.z)
		root.add_child(mi)
	for k in 4:   # la soga entre estaca y estaca, un poco caída
		var a: Vector3 = cs[k]
		var bb: Vector3 = cs[(k + 1) % 4]
		var segs := maxi(2, int((bb - a).length() / 4.0))
		for n in segs:
			var t0 := float(n) / segs
			var t1 := float(n + 1) / segs
			var p0 := a.lerp(bb, t0)
			var p1 := a.lerp(bb, t1)
			var sag0 := 0.5 - 0.12 * sin(t0 * PI)
			var sag1 := 0.5 - 0.12 * sin(t1 * PI)
			var q0 := Vector3(p0.x, _height(p0.x, p0.z) + sag0, p0.z)
			var q1 := Vector3(p1.x, _height(p1.x, p1.z) + sag1, p1.z)
			var rope := BoxMesh.new()
			rope.size = Vector3(0.03, 0.03, q0.distance_to(q1))
			var mi := MeshInstance3D.new()
			mi.mesh = rope
			mi.material_override = _rope_mat
			root.add_child(mi)
			mi.global_transform = Transform3D(Basis.looking_at(q1 - q0, Vector3.UP), (q0 + q1) * 0.5)

## Saca el pasto del terreno de las celdas que dejaron de ser pasto (una vez por celda).
func _clear_grass(f: Dictionary, states: Array) -> void:
	if grass == null: return
	var id := int(f.id)
	var done: Dictionary = _cleared.get(id, {})
	var todo := {}
	var w := int(f.w)
	for n in states.size():
		if String(states[n]) != "pasto" and not done.has(n): todo[n] = true
	if todo.is_empty(): return
	for n in todo: done[n] = true
	_cleared[id] = done
	var cm := PeopleBalance.CELL_M
	var r := Vector2(int(f.w), int(f.h)).length() * cm * 0.5 + 1.0
	var pos := Vector3(f.pos)
	grass.clear_where(Vector2(pos.x, pos.z), r, func(p: Vector3) -> bool:
		var c := cell_at(f, p)
		return c.x >= 0 and todo.has(c.y * w + c.x))
