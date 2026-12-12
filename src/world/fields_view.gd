class_name FieldsView
extends Node3D
## Los campos dibujados (la siembra, parte 3: docs/referencias/fase11/siembra_2_campos.jpg,
## siembra_3_cultivos.jpg y siembra_5_clima.jpg). Por campo, tres capas:
## - el suelo: surcos de verdad (geometría facetada) a lo largo del frente del campo (sus dos primeras
##   esquinas: FieldShape) en las celdas que no son pasto, con el color
##   de lo que pasa en cada una (arada, sembrada, cosechada, tierra vieja, barbecho) y un borde que
##   baja al terreno, como el terrón de la referencia;
## - las matas: un MultiMesh por campo con la mata de su cultivo y su etapa, a lo largo de los
##   lomos; lo que cambia sin rehacerlas (cuánto creció dentro de la etapa, la salud, lo tardío, lo
##   que mató el invierno) va por instancia (shaders/crop.gdshader);
## - lo demás: las estacas y la soga del campo recién trazado, el rastrojo y las parvas de lo
##   cosechado, las flores del barbecho.
## Cada celda sale de `cell_states` (puro), en el orden en que se trabaja (Fields.strip_spot): así el
## campo a medio arar o a medio cosechar se ve tal cual. El pasto del terreno se saca de las celdas
## que dejan de ser pasto (contadas una vez por campo con GrassView.instances_in) y vuelve si se quita el campo.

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
var _grass := {}                       ## campo → {celda: [[MultiMesh, i, Transform3D]]}: sus matas, contadas una vez
var _hcache := {}                      ## campo (con su lugar y tamaño) → las alturas de su grilla
var _dead := {}                        ## campo → {crop, until}: lo que mató el invierno, tirado
var _t := 0.0
var _crop_mat: ShaderMaterial = null
var _ground_mat: ShaderMaterial = null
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
	_ground_mat = ShaderMaterial.new()   # la tierra arada: el color del vértice (sRGB), mate, y el área de trabajo encima (12-dic, ZoneRing)
	_ground_mat.shader = preload("res://src/world/shaders/ground_paint.gdshader")
	_ground_mat.set_shader_parameter("roughness", 0.95)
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

## Rehace lo que cambió y pone al día lo que va por instancia. El suelo (con el rastrojo, las parvas,
## las flores y las estacas) se rehace con cada franja; las matas, solo al cambiar el cultivo o su
## etapa: cosechar una franja nada más achica cuántas se muestran (las del campo van en orden inverso
## de celdas, así lo que queda en pie son las primeras; el revisor: rehacer 2.400 matas por franja
## costaba 44 ms).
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
		var e: Dictionary = _nodes.get(id, {})
		if e.is_empty():
			var root := Node3D.new()
			root.name = "Campo_%d" % id
			add_child(root)
			e = {"root": root, "gkey": "", "ckey": "", "ground": null, "crops": null, "count_ge": PackedInt32Array()}
			_nodes[id] = e
		var gkey := visual_key(f, not dead.is_empty())
		if String(e.gkey) != gkey:
			var states := cell_states(f)
			_rebuild_ground(f, states, e)
			e.gkey = gkey
			_clear_grass(f, states)
		var ckey := crop_key(f, String(dead.get("crop", "")))
		if String(e.ckey) != ckey:
			_rebuild_crops(f, e, String(dead.get("crop", "")))
			e.ckey = ckey
		var mmi: MultiMeshInstance3D = e.get("crops")
		if mmi and is_instance_valid(mmi):
			mmi.multimesh.visible_instance_count = visible_crops(f, e.count_ge, not dead.is_empty())
			var u := crop_uniforms(f, now, not dead.is_empty())
			for k in u: mmi.set_instance_shader_parameter(k, u[k])
	for id in _nodes.keys():
		if not alive.has(id):   # un campo quitado: su dibujo se va y su pasto vuelve (el revisor)
			(_nodes[id].root as Node).queue_free()
			_nodes.erase(id)
			for n in _cleared.get(id, {}): GrassView.hide_list(_grass.get(id, {}).get(n, []), true)
			_cleared.erase(id)
			_grass.erase(id)
			_dead.erase(id)
			for hk in _hcache.keys():
				if String(hk).begins_with("%d|" % id): _hcache.erase(hk)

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
	return "%s|%s|%d|%d|%s|%s|%d|%d|%s" % [f.stage, f.crop, k, int(crop_stage(f).x), str(f.get("rest", false)), Farming.planned(f), hist.size(), total, str(dead)]

## Lo que hace rehacer las matas (puro): el cultivo y su etapa (o lo que mató el invierno); "" si
## no hay matas. Las franjas cosechadas no la cambian (achican lo que se muestra: `visible_crops`).
static func crop_key(f: Dictionary, dead_crop: String = "") -> String:
	if dead_crop != "": return "muerto|%s|%d" % [dead_crop, Farming.cell_count(f)]
	if not String(f.stage) in ["creciendo", "maduro"] or String(f.crop) == "": return ""
	return "%s_%d|%d" % [String(f.crop), int(crop_stage(f).x), Farming.cell_count(f)]

## Cuántas matas se muestran (puro): todas, salvo lo cosechado del campo maduro. `count_ge[n]` = las
## matas de las celdas n en adelante (van en orden inverso: lo que queda en pie son las primeras).
static func visible_crops(f: Dictionary, count_ge: PackedInt32Array, dead: bool = false) -> int:
	if dead or String(f.stage) != "maduro" or count_ge.is_empty(): return -1
	var total := Farming.cell_count(f)
	var k := clampi(int(round(float(f.work) * total)), 0, total)
	return count_ge[mini(k, count_ge.size() - 1)]

## Lo que va por instancia en las matas (puro): {grow, health, lodge, dead}.
static func crop_uniforms(f: Dictionary, now: float, dead: bool = false) -> Dictionary:
	if dead: return {"grow": 1.0, "health": 0.0, "lodge": 0.8, "dead": 1.0}
	var st := crop_stage(f)
	return {"grow": st.y, "health": float(f.get("health", 1.0)), "lodge": 1.0 - Farming.grace(f, now), "dead": 0.0}

## La celda del campo donde cae `p` (puro): su lugar en el orden del trabajo (la que la dibuja, si
## cae en una punta del borde), o -1 si cae afuera de la figura.
static func cell_at(f: Dictionary, p: Vector3) -> int:
	var sh := Farming.shape(f)
	var l := Basis(sh.basis).inverse() * (p - Vector3(sh.origin))
	var at := Vector2(l.x, l.z)
	if not FieldShape.contains(sh.poly, at): return -1
	var cm := PeopleBalance.CELL_M
	return int((sh.owner as Dictionary).get(Vector2i(int(floor(at.x / cm)), int(floor(at.y / cm))), -1))

## Las celdas que toca la figura agrupadas por la que las dibuja (puro): dueña → [celda, …].
static func by_owner(f: Dictionary) -> Dictionary:
	var out := {}
	for e in Farming.shape(f).draw:
		if not out.has(int(e[1])): out[int(e[1])] = []
		out[int(e[1])].append(e[0])
	return out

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

## El suelo y lo que queda encima (rastrojo, parvas, flores, estacas): se rehace con cada franja.
func _rebuild_ground(f: Dictionary, states: Array, e: Dictionary) -> void:
	if e.ground and is_instance_valid(e.ground): (e.ground as Node).queue_free()
	var holder := Node3D.new()
	holder.name = "Suelo"
	(e.root as Node3D).add_child(holder)
	e.ground = holder
	_build_ground(f, states, holder)

## Las matas del cultivo (o lo que mató el invierno, tirado), en orden inverso de celdas, con la cuenta
## de cuántas hay de cada celda en adelante (`count_ge`).
func _rebuild_crops(f: Dictionary, e: Dictionary, dead_crop: String) -> void:
	if e.crops and is_instance_valid(e.crops): (e.crops as Node).queue_free()
	e.crops = null
	e.count_ge = PackedInt32Array()
	var name := ""
	if dead_crop != "": name = "%s_1" % dead_crop
	elif String(f.stage) in ["creciendo", "maduro"] and String(f.crop) != "": name = "%s_%d" % [String(f.crop), int(crop_stage(f).x)]
	var m := mesh(name) if name != "" else null
	if m == null: return
	var total := Farming.cell_count(f)
	var cm := PeopleBalance.CELL_M
	var sh := Farming.shape(f)
	var b := Basis(sh.basis)
	var origin := Vector3(sh.origin)
	var poly: PackedVector2Array = sh.poly
	var owners := by_owner(f)
	var ridge := RIDGE_H * float(GROUND["cultivo"][2])
	var rng := RandomNumberGenerator.new()
	var placed := {}
	var count_ge := PackedInt32Array()
	count_ge.resize(total + 1)
	count_ge[total] = 0
	for n in range(total - 1, -1, -1):
		for cell in owners.get(n, []):   # la celda y las puntas del borde que dibuja
			var x0: float = cell.x * cm
			var z0: float = cell.y * cm
			var whole: bool = not (sh.partial as Dictionary).has(cell)
			rng.seed = hash(Vector3i(int(f.id), cell.x, cell.y)) + 7
			for r in RIDGES:   # a lo largo de cada lomo (paralelo al frente)
				var xx := x0 + rng.randf_range(0.05, 0.3)
				while xx < x0 + cm - 0.1:
					var lp := Vector2(xx, z0 + (r + 0.5) * cm / RIDGES + rng.randf_range(-0.08, 0.08))
					if whole or FieldShape.contains(poly, lp): _put(placed, name, origin + b * Vector3(lp.x, 0.0, lp.y), ridge, rng, b)
					xx += PLANT_STEP * rng.randf_range(0.85, 1.15)
		count_ge[n] = (placed.get(name, []) as Array).size()
	var xfs: Array = placed.get(name, [])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k][0])
		mm.set_instance_custom_data(k, Color(float(xfs[k][1]), 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Matas_" + name
	mmi.multimesh = mm
	mmi.material_override = _crop_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = VIEW_DIST
	(e.root as Node3D).add_child(mmi)
	e.crops = mmi
	e.count_ge = count_ge

## El suelo de las celdas que no son pasto y lo que queda encima (no las matas del cultivo). Cada
## celda que toca la figura se dibuja con el estado de su dueña, recortada al borde: así el borde se
## ve liso y no en escalones (los campos de cuatro puntos).
func _build_ground(f: Dictionary, states: Array, root: Node3D) -> void:
	var cm := PeopleBalance.CELL_M
	var sh := Farming.shape(f)
	var b := Basis(sh.basis)
	var origin := Vector3(sh.origin)
	var poly: PackedVector2Array = sh.poly
	var rng := RandomNumberGenerator.new()
	var ga := GroundArrays.new()
	var any_ground := false
	var placed := {}   # malla → [Transform3D]
	var step_cells := 2 * RIDGES   # medio surco de ancho: lomo y fondo
	var hg := _heights_of(f)   # las alturas del terreno en la grilla del campo, una vez por campo
	var state_of := {}   # celda → estado (el de su dueña)
	for e in sh.draw: state_of[e[0]] = String(states[int(e[1])])
	for e in sh.draw:
		var cell: Vector2i = e[0]
		var state := String(state_of[cell])
		if state == "pasto": continue
		any_ground = true
		var g: Array = GROUND[state]
		var top_c: Color = g[0]
		var low_c: Color = g[1]
		var ridge := RIDGE_H * float(g[2])
		var x0 := cell.x * cm
		var z0 := cell.y * cm
		var whole: bool = not (sh.partial as Dictionary).has(cell)   # ¿la celda entera adentro? (casi todas: van sin recortar)
		# La grilla de la celda: los surcos corren a lo largo del frente (la x local): z cada medio metro
		# (fondo, lomo, fondo…), x cada metro
		var grid := []
		var hs: PackedFloat32Array = hg.h
		var gw: int = (hg.box as Rect2i).size.x * RIDGES + 1
		var base: int = (cell.y - (hg.box as Rect2i).position.y) * step_cells * gw + (cell.x - (hg.box as Rect2i).position.x) * RIDGES
		var c0 := origin + b * Vector3(x0, 0.0, z0)
		var dx := b * Vector3(cm / RIDGES, 0.0, 0.0)
		var dz := b * Vector3(0.0, 0.0, cm / step_cells)
		for xi in RIDGES + 1:
			var col := []
			for zi in step_cells + 1:
				var wp := c0 + dx * xi + dz * zi
				col.append(Vector3(wp.x, hs[base + zi * gw + xi] + LIFT + (ridge if zi % 2 == 1 else 0.0), wp.z))
			grid.append(col)
		for xi in RIDGES:
			for zi in step_cells:
				var ca := top_c if zi % 2 == 1 else low_c
				var cb := top_c if (zi + 1) % 2 == 1 else low_c
				if whole:
					ga.quad(grid[xi][zi], grid[xi + 1][zi], grid[xi + 1][zi + 1], grid[xi][zi + 1], ca, ca, cb, cb)
					continue
				var lx0 := x0 + xi * cm / RIDGES
				var lx1 := x0 + (xi + 1) * cm / RIDGES
				var lz0 := z0 + zi * cm / step_cells
				var lz1 := z0 + (zi + 1) * cm / step_cells
				var sq := PackedVector2Array([Vector2(lx0, lz0), Vector2(lx1, lz0), Vector2(lx1, lz1), Vector2(lx0, lz1)])
				var inside := 0
				for v in sq:
					if FieldShape.contains(poly, v): inside += 1
				if inside == 4:   # el cuadrito entero adentro: sin recortar (el revisor: recortarlos todos costaba)
					ga.quad(grid[xi][zi], grid[xi + 1][zi], grid[xi + 1][zi + 1], grid[xi][zi + 1], ca, ca, cb, cb)
					continue
				var piece := FieldShape.clip(sq, poly)
				if piece.size() < 3: continue
				var verts: Array = []
				var cols: Array = []
				for v in piece:   # cada punto del recorte, en el plano del cuadrito (alto y color, interpolados)
					var u := clampf((v.x - lx0) / (lx1 - lx0), 0.0, 1.0)
					var t := clampf((v.y - lz0) / (lz1 - lz0), 0.0, 1.0)
					var a: Vector3 = grid[xi][zi]
					var bb: Vector3 = grid[xi + 1][zi]
					var c: Vector3 = grid[xi + 1][zi + 1]
					var d: Vector3 = grid[xi][zi + 1]
					var y := lerpf(lerpf(a.y, bb.y, u), lerpf(d.y, c.y, u), t)
					var wp := origin + b * Vector3(v.x, 0.0, v.y)
					verts.append(Vector3(wp.x, y, wp.z))
					cols.append(ca.lerp(cb, t))
				for k in range(1, verts.size() - 1):
					ga.tri(verts[0], verts[k], verts[k + 1], cols[0], cols[k], cols[k + 1])
		# El borde del terrón donde la celda da al pasto o termina el campo (también el lado recortado)
		var outline: PackedVector2Array = FieldShape.cell_poly(cell) if whole else sh.partial[cell]
		for k in outline.size():
			var p0: Vector2 = outline[k]
			var p1: Vector2 = outline[(k + 1) % outline.size()]
			if not _open_side(p0, p1, cell, state_of): continue
			var segs := maxi(1, int(ceil(p0.distance_to(p1) / (cm / step_cells))))
			for n in segs:
				var a2 := p0.lerp(p1, float(n) / segs)
				var b2 := p0.lerp(p1, float(n + 1) / segs)
				var pa := _surface(hg, cell, a2, ridge, origin, b)
				var pb := _surface(hg, cell, b2, ridge, origin, b)
				var qa := Vector3(pa.x, pa.y - LIFT - RIDGE_H - SKIRT, pa.z)   # abajo del terreno aunque el punto sea un lomo
				var qb := Vector3(pb.x, pb.y - LIFT - RIDGE_H - SKIRT, pb.z)
				ga.quad(pa, pb, qb, qa, EDGE, EDGE, EDGE, EDGE)
		# Lo que crece o queda encima, a lo largo de los lomos
		rng.seed = hash(Vector3i(int(f.id), cell.x, cell.y))
		var plants := ""
		var step := PLANT_STEP
		match state:
			"cosechado":
				plants = "rastrojo"
				step = 0.9
			"rastrojo":
				plants = "rastrojo"
				step = 1.3
		if plants != "":
			for r in RIDGES:
				var xx := x0 + rng.randf_range(0.05, 0.3)
				while xx < x0 + cm - 0.1:
					var lp := Vector2(xx, z0 + (r + 0.5) * cm / RIDGES + rng.randf_range(-0.08, 0.08))
					if whole or FieldShape.contains(poly, lp): _put(placed, plants, origin + b * Vector3(lp.x, 0.0, lp.y), ridge, rng, b)
					xx += step * rng.randf_range(0.85, 1.15)
		if state == "cosechado" and String(f.crop) == "trigo":   # las parvas que esperan que las lleven
			var lp := Vector2(x0 + cm * rng.randf_range(0.3, 0.7), z0 + cm * rng.randf_range(0.3, 0.7))
			if FieldShape.contains(poly, lp): _put(placed, "parva", origin + b * Vector3(lp.x, 0.0, lp.y), ridge * 0.5, rng, b)
		if state == "barbecho":   # el trébol con flores, salpicado
			for n in 12:
				var lp := Vector2(x0 + rng.randf_range(0.2, cm - 0.2), z0 + rng.randf_range(0.2, cm - 0.2))
				if FieldShape.contains(poly, lp): _put(placed, "flor_%d" % (n % 2), origin + b * Vector3(lp.x, 0.0, lp.y), ridge * 0.5, rng, b, 1.5)
	if any_ground:
		var gm := MeshInstance3D.new()
		gm.name = "Suelo"
		gm.mesh = ga.commit()   # con su normal por cara: la nieve y la luz saben qué cara mira al cielo
		gm.material_override = _ground_mat
		gm.visibility_range_end = VIEW_DIST * 1.6
		root.add_child(gm)
		SnowCover.dress(root)   # la nieve encima del campo en invierno (el trigo de invierno asoma)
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
	# Las estacas y la soga del campo recién trazado (panel 1 de la referencia)
	if String(f.stage) == "vacio" and (f.get("history", []) as Array).is_empty() and not f.get("rest", false):
		_stakes(f, root)

## ¿Ese lado del recorte de una celda da al pasto o al borde del campo? (puro) Un lado sobre el borde
## de la celda mira a la vecina: abierto si la vecina no se dibuja o es pasto; uno que no está sobre
## el borde de la celda es el borde del campo.
static func _open_side(p0: Vector2, p1: Vector2, cell: Vector2i, state_of: Dictionary) -> bool:
	var cm := PeopleBalance.CELL_M
	var x0 := cell.x * cm
	var z0 := cell.y * cm
	var e := 0.001
	var n := Vector2i(-99999, -99999)
	if absf(p0.y - z0) < e and absf(p1.y - z0) < e: n = Vector2i(cell.x, cell.y - 1)
	elif absf(p0.x - (x0 + cm)) < e and absf(p1.x - (x0 + cm)) < e: n = Vector2i(cell.x + 1, cell.y)
	elif absf(p0.y - (z0 + cm)) < e and absf(p1.y - (z0 + cm)) < e: n = Vector2i(cell.x, cell.y + 1)
	elif absf(p0.x - x0) < e and absf(p1.x - x0) < e: n = Vector2i(cell.x - 1, cell.y)
	else: return true
	return not state_of.has(n) or String(state_of[n]) == "pasto"

## La altura del terreno en un punto de la grilla de una celda (x cada metro, z cada medio surco).
func _grid_h(hg: Dictionary, cell: Vector2i, xi: int, zi: int) -> float:
	var box: Rect2i = hg.box
	var gw: int = box.size.x * RIDGES + 1
	return float((hg.h as PackedFloat32Array)[((cell.y - box.position.y) * 2 * RIDGES + zi) * gw + (cell.x - box.position.x) * RIDGES + xi])

## Un punto del suelo del campo (el plano local `p`, dentro de `cell`): con el alto del terreno y el
## lomo del surco, interpolados en la grilla.
func _surface(hg: Dictionary, cell: Vector2i, p: Vector2, ridge: float, origin: Vector3, b: Basis) -> Vector3:
	var cm := PeopleBalance.CELL_M
	var step_cells := 2 * RIDGES
	var gx := clampf((p.x - cell.x * cm) / (cm / RIDGES), 0.0, float(RIDGES))
	var gz := clampf((p.y - cell.y * cm) / (cm / step_cells), 0.0, float(step_cells))
	var xi := mini(int(floor(gx)), RIDGES - 1)
	var zi := mini(int(floor(gz)), step_cells - 1)
	var u := gx - xi
	var t := gz - zi
	var h := lerpf(lerpf(_grid_h(hg, cell, xi, zi), _grid_h(hg, cell, xi + 1, zi), u), lerpf(_grid_h(hg, cell, xi, zi + 1), _grid_h(hg, cell, xi + 1, zi + 1), u), t)
	var lomo := lerpf(ridge if zi % 2 == 1 else 0.0, ridge if (zi + 1) % 2 == 1 else 0.0, t)
	var wp := origin + b * Vector3(p.x, 0.0, p.y)
	return Vector3(wp.x, h + LIFT + lomo, wp.z)

func _put(placed: Dictionary, name: String, wp: Vector3, ridge: float, rng: RandomNumberGenerator, _b: Basis, k: float = 1.0) -> void:
	var y := _height(wp.x, wp.z) + LIFT + ridge
	var s := rng.randf_range(0.85, 1.15) * k
	var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s)), Vector3(wp.x, y, wp.z))
	if not placed.has(name): placed[name] = []
	placed[name].append([xf, rng.randf()])

## Las alturas del terreno en la grilla del campo (x cada metro, z cada medio metro) sobre las celdas
## que toca la figura, calculadas una vez por campo: el suelo se rehace con cada franja y el terreno no
## cambia (el revisor: 33 ms por franja). {box, h}
func _heights_of(f: Dictionary) -> Dictionary:
	var key := "%d|%s" % [int(f.id), str(f.pts)]
	if _hcache.has(key): return _hcache[key]
	var sh := Farming.shape(f)
	var box: Rect2i = sh.box
	var w := box.size.x * RIDGES
	var h := box.size.y * 2 * RIDGES
	var cm := PeopleBalance.CELL_M
	var b := Basis(sh.basis)
	var origin := Vector3(sh.origin)
	var out := PackedFloat32Array()
	out.resize((w + 1) * (h + 1))
	for zi in h + 1:
		for xi in w + 1:
			var wp := origin + b * Vector3(box.position.x * cm + xi * cm / RIDGES, 0.0, box.position.y * cm + zi * cm / (2 * RIDGES))
			out[zi * (w + 1) + xi] = _height(wp.x, wp.z)
	var hg := {"box": box, "h": out}
	_hcache[key] = hg
	return hg

## Los arreglos del suelo, armados de a cuadrado con su normal por cara (facetado), sin SurfaceTool.
class GroundArrays:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var n := PackedVector3Array()

	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, ca: Color, cb: Color, ccc: Color, cd: Color) -> void:
		tri(a, b, cc, ca, cb, ccc)
		tri(a, cc, d, ca, ccc, cd)

	func tri(a: Vector3, b: Vector3, cc: Vector3, ca: Color, cb: Color, ccc: Color) -> void:
		var nn := (b - a).cross(cc - a)
		if nn.length_squared() < 1e-12: return
		nn = nn.normalized()
		if nn.y < 0.0: nn = -nn   # mirando al cielo (o, en el borde del terrón, para afuera)
		v.append_array([a, b, cc])   # el mismo orden que daba SurfaceTool: de frente vista desde arriba (la capa de la nieve, cull_back, solo dibuja esas)
		c.append_array([ca, cb, ccc])
		n.append_array([nn, nn, nn])

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_NORMAL] = n
		var m := ArrayMesh.new()
		if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

func _stakes(f: Dictionary, root: Node3D) -> void:
	var cs := Fields.outline(f)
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

## Saca el pasto del terreno de las celdas que dejaron de ser pasto (una vez por celda). Las matas
## del campo se cuentan una sola vez, por celda (recorrer los trozos del pasto en cada franja costaba;
## el revisor), y quedan anotadas para devolverlas si se quita el campo.
func _clear_grass(f: Dictionary, states: Array) -> void:
	if grass == null: return
	var id := int(f.id)
	var done: Dictionary = _cleared.get(id, {})
	var todo: Array = []
	for n in states.size():
		if String(states[n]) != "pasto" and not done.has(n): todo.append(n)
	if todo.is_empty(): return
	if not _grass.has(id):
		var by_cell := {}
		var pos := Vector3(f.pos)
		var reach := 0.0
		for q in Fields.outline(f): reach = maxf(reach, Vector2(q.x - pos.x, q.z - pos.z).length())
		for e in grass.instances_in(Vector2(pos.x, pos.z), reach + 1.0):
			var n := cell_at(f, (e[2] as Transform3D).origin)
			if n < 0: continue
			if not by_cell.has(n): by_cell[n] = []
			by_cell[n].append(e)
		_grass[id] = by_cell
	for n in todo:
		done[n] = true
		GrassView.hide_list(_grass[id].get(n, []))
	_cleared[id] = done
