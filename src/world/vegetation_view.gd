class_name VegetationView
extends Node3D
## Dibuja lo que reparte VegetationPlanner: un MultiMesh por modelo, por parte del
## modelo (tronco, copa…) y por trozo del mundo, para que Godot descarte lo que no está
## en cámara. Lo chico (flores, helechos, piedritas) desaparece de lejos.
## Los modelos salen de assets/trees/salmar y assets/ground/salmar (arte de bloques).

const TREE_DIR := "res://assets/trees/salmar/"
const GROUND_DIR := "res://assets/ground/salmar/"
## Trozos grandes: menos llamadas de dibujo (cada MultiMesh se dibuja también en cada
## capa de sombra). Medido: con trozos de 256/128 m eran ~1.100 llamadas por cuadro.
const CHUNK_BIG: float = 512.0      ## árboles y rocas
const CHUNK_SMALL: float = 256.0    ## flores, helechos, matas
## tipo (prefijo) → [distancia de visibilidad (0 = siempre), sombra]
const KINDS: Dictionary = {
	"pine": [0.0, true], "oak": [0.0, true], "birch": [0.0, true],
	"roca": [600.0, true], "piedra_grande": [600.0, true],
	"mata": [380.0, true], "helecho": [200.0, false], "flores": [170.0, false],
	"piedra_chica": [220.0, false], "tronco_deriva": [260.0, true],
	"tocon": [320.0, true], "tronco_caido": [360.0, true], "hongos": [90.0, false],
	"pasto_duna": [230.0, false], "pasto_alto": [210.0, false], "alga": [170.0, false],
	"brezo": [260.0, false], "menhir": [0.0, true], "columna": [0.0, true],
	"barril": [260.0, true], "caja": [260.0, true], "tabla": [220.0, true],
	"juncos": [240.0, true], "nenufares": [220.0, false], "muelle": [0.0, true],
}

## Color (sRGB) por material, tomado de las referencias de la fase 0: hojas oliva profundo
## y roca gris lila. Los modelos traen tonos más claros (con el sol bajo y cálido se
## quemaban); se pisan al cargarlos para poder ajustar sin rehacer los .glb.
const FOLIAGE: Dictionary = {
	"Hojas_Roble": Color(0.29, 0.40, 0.14), "Hojas_Roble_Claro": Color(0.37, 0.48, 0.17),
	"Hojas_Pino": Color(0.24, 0.35, 0.17), "Hojas_Pino_Claro": Color(0.31, 0.42, 0.20),
	"Hojas_Abedul": Color(0.43, 0.53, 0.19),
	"Hojas_Mata": Color(0.30, 0.44, 0.17), "Hojas_Mata_Clara": Color(0.40, 0.53, 0.21),
	"Roca_Columna": Color(0.48, 0.47, 0.51), "Roca_Columna_Sombra": Color(0.37, 0.36, 0.41),
	"Roca": Color(0.58, 0.57, 0.59), "Roca_Oscura": Color(0.45, 0.44, 0.47),
	# Brezo: lila suave (de lejos los violetas saturados parecían bultos)
	"Brezo_Flor": Color(0.60, 0.47, 0.58), "Brezo_Flor_Clara": Color(0.70, 0.58, 0.67),
}

## Viento por especie (prefijo) → [metros que se mueve la punta, temblor de las hojas].
## Lo que no está acá (rocas, columnas, troncos caídos, restos) no se mueve.
const WIND: Dictionary = {
	"pine": [0.22, 0.015], "oak": [0.24, 0.035], "birch": [0.32, 0.05],
	"mata": [0.07, 0.03], "helecho": [0.06, 0.02], "pasto_alto": [0.16, 0.03],
	"pasto_duna": [0.18, 0.03], "brezo": [0.03, 0.015], "flores": [0.05, 0.02],
	"juncos": [0.22, 0.04], "nenufares": [0.0, 0.004],
}
## Cómo cambia cada especie con las estaciones (prefijos; ver foliage.gdshader)
const DECIDUOUS := ["oak", "birch", "mata"]
const HERBS := ["pasto_alto", "pasto_duna", "juncos", "helecho"]
const ANNUALS := ["flores", "nenufares"]
const FOLIAGE_SHADER := preload("res://src/world/shaders/foliage.gdshader")

var instance_count: int = 0
var node_count: int = 0
var _parts_cache: Dictionary = {}
## Dónde quedó cada pieza del reparto: "kind" → índice en el reparto → [[MultiMesh, i], …] (una
## por parte del modelo). Para esconder lo que se taló o se picó (paso 9.1).
var _where := {}
var _orig := {}                    ## "id del MultiMesh:instancia" → su transformación antes de esconderla (replantar)
var _plan := {}

func build(plan: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	instance_count = 0
	node_count = 0
	_where.clear()
	_plan = plan
	for kind in plan:
		if kind == "grass": continue
		var parts := _parts(kind)
		if parts.is_empty(): continue
		var cfg: Array = _cfg(kind)
		var chunk: float = CHUNK_BIG if cfg[0] == 0.0 or kind.begins_with("roca") else CHUNK_SMALL
		var groups := {}
		var keep := Harvest.type_of(String(kind)) != ""   # solo lo cosechable necesita saber dónde quedó
		var where := {}
		var list: Array = plan[kind]
		for pi in list.size():
			var xf: Transform3D = list[pi]
			var key := Vector2i(int(xf.origin.x / chunk), int(xf.origin.z / chunk))
			if not groups.has(key): groups[key] = [[], []]
			groups[key][0].append(xf)
			groups[key][1].append(pi)
		for key in groups:
			var xfs: Array = groups[key][0]
			var ids: Array = groups[key][1]
			instance_count += xfs.size()
			for part in parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true   # el azar de cada planta (foliage.gdshader): su color de otoño, si florece
				mm.mesh = part[0]
				mm.instance_count = xfs.size()
				var local: Transform3D = part[1]
				for i in xfs.size():
					mm.set_instance_transform(i, xfs[i] * local)
					var h := plant_hash(xfs[i].origin)
					mm.set_instance_custom_data(i, Color(h.x, h.y, 0.0, 0.0))
					if keep:
						if not where.has(ids[i]): where[ids[i]] = []
						where[ids[i]].append([mm, i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cfg[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if cfg[0] > 0.0:
					mmi.visibility_range_end = cfg[0]
					mmi.visibility_range_end_margin = cfg[0] * 0.1
					mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED   # FADE_SELF dibuja transparente en la franja: caro
				add_child(mmi)
				node_count += 1
		if keep: _where[kind] = where

## Esconde una pieza del reparto (un árbol talado, una roca picada): la deja en escala cero en
## todas las partes de su modelo.
func hide_instance(kind: String, idx: int) -> void:
	var where: Dictionary = _where.get(kind, {})
	for e in where.get(idx, []):
		var mm: MultiMesh = e[0]
		var xf := mm.get_instance_transform(e[1])
		var key := "%d:%d" % [mm.get_instance_id(), int(e[1])]
		if not _orig.has(key) and xf.basis.determinant() != 0.0: _orig[key] = xf   # para volverlo a mostrar (replantar)
		mm.set_instance_transform(e[1], Transform3D(Basis.from_scale(Vector3.ZERO), xf.origin))

## Muestra una pieza escondida a una fracción de su tamaño, crecida desde su pie (`base`, el lugar
## del árbol): el retoño de un lugar talado (Harvest.sapling_scale) y, con 1, el árbol que volvió.
func show_scaled(kind: String, idx: int, f: float, base: Vector3) -> void:
	var where: Dictionary = _where.get(kind, {})
	var around := Transform3D(Basis.from_scale(Vector3.ONE * f), base * (1.0 - f))   # escala alrededor del pie
	for e in where.get(idx, []):
		var mm: MultiMesh = e[0]
		var key := "%d:%d" % [mm.get_instance_id(), int(e[1])]
		if not _orig.has(key): continue   # nunca se escondió: ya está entero
		mm.set_instance_transform(e[1], around * (_orig[key] as Transform3D))

## La huella de un modelo en el suelo, a escala 1: [centro x, centro z, medio ancho x, medio
## ancho z] (la caja de todas sus partes). La cosecha la usa para pararse al borde de una roca
## y la navegación para rodearla con su forma (no con un círculo grande).
func footprint(kind: String) -> Array:
	var box := AABB()
	var first := true
	for part in _parts(kind):
		var a: AABB = (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
		box = a if first else box.merge(a)
		first = false
	if first: return []
	var c := box.get_center()
	return [c.x, c.z, box.size.x * 0.5, box.size.z * 0.5]

## Las huellas de todo lo cosechable que tiene forma (las rocas): tipo → footprint().
func footprints(plan: Dictionary) -> Dictionary:
	var out := {}
	for kind in plan:
		if Harvest.type_of(String(kind)) == "roca":
			var f := footprint(String(kind))
			if not f.is_empty(): out[kind] = f
	return out

## Mueve una pieza del reparto sin rehacer nada (lo que se cosecha, pulido del 3-dic): `rot`
## la gira alrededor de su base (el árbol que se sacude con el hachazo) y `f` la achica (la
## roca que van picando). Con Basis() y 1 vuelve a como estaba.
func pose_instance(kind: String, idx: int, rot: Basis, f: float = 1.0) -> void:
	var where: Array = _where.get(kind, {}).get(idx, [])
	if where.is_empty() or not _plan.has(kind): return
	var base: Transform3D = _plan[kind][idx]
	var xf := Transform3D(rot * base.basis.scaled(Vector3.ONE * f), base.origin)
	var parts := _parts(kind)
	for k in where.size():
		(where[k][0] as MultiMesh).set_instance_transform(where[k][1], xf * (parts[k % parts.size()][1] as Transform3D))

## Con o sin frutos (la mata de bayas juntada, hasta que vuelve a dar: foliage.gdshader `fruit`).
func set_fruit(kind: String, idx: int, on: bool) -> void:
	var where: Array = _where.get(kind, {}).get(idx, [])
	if where.is_empty() or not _plan.has(kind): return
	var h := plant_hash((_plan[kind][idx] as Transform3D).origin)
	for e in where: (e[0] as MultiMesh).set_instance_custom_data(e[1], Color(h.x, h.y, 0.0 if on else 1.0, 0.0))

## ¿Tiene los frutos? (para las pruebas y las sondas)
func has_fruit(kind: String, idx: int) -> bool:
	var where: Array = _where.get(kind, {}).get(idx, [])
	return where.is_empty() or (where[0][0] as MultiMesh).get_instance_custom_data(where[0][1]).b < 0.5

## Las mallas de un modelo con su transform local (para dibujar una copia suelta: el árbol que cae).
func parts_of(kind: String) -> Array:
	return _parts(kind)

## Dónde estaba una pieza del reparto (su transform original).
func base_of(kind: String, idx: int) -> Transform3D:
	return _plan[kind][idx] if _plan.has(kind) and idx < _plan[kind].size() else Transform3D()

## ¿Se ve? (para las pruebas y las sondas)
func is_shown(kind: String, idx: int) -> bool:
	var where: Dictionary = _where.get(kind, {})
	for e in where.get(idx, []):
		if (e[0] as MultiMesh).get_instance_transform(e[1]).basis.get_scale().length() > 0.001: return true
	return false

func _cfg(kind: String) -> Array:
	for pre in KINDS:
		if kind.begins_with(pre): return KINDS[pre]
	return [300.0, true]

## Las mallas de un modelo con su transform local: [[Mesh, Transform3D], …].
func _parts(kind: String) -> Array:
	if _parts_cache.has(kind): return _parts_cache[kind]
	var path := TREE_DIR + kind + ".glb"
	if not ResourceLoader.exists(path): path = GROUND_DIR + kind + ".glb"
	var out: Array = []
	if ResourceLoader.exists(path):
		var root: Node3D = (load(path) as PackedScene).instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			# Lo que no se mueve (rocas, columnas, troncos, el muelle) va con el mismo shader
			# quieto: así se moja con la lluvia y junta nieve arriba como el resto
			var w := _wind_cfg(kind)
			out.append([_windify(m.mesh, w if not w.is_empty() else [0.0, 0.0], kind), _local_to(root, m)])
		root.free()
	else:
		push_warning("Vegetación: falta el modelo %s" % kind)
	_parts_cache[kind] = out
	return out

func _wind_cfg(kind: String) -> Array:
	for pre in WIND:
		if kind.begins_with(pre): return WIND[pre]
	return []

## Copia de la malla con cada material pasado al shader de la vegetación (el color, el de
## FOLIAGE si lo tiene, si no el del modelo): viento, lluvia, estaciones y nieve. Con
## `cfg` [0, 0] queda quieto. Un material con textura queda como está.
func _windify(mesh: Mesh, cfg: Array, kind: String = "") -> Mesh:
	var copy: Mesh = mesh.duplicate()
	var top := maxf(mesh.get_aabb().end.y, 0.2)
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s) as BaseMaterial3D
		if mat == null or mat.albedo_texture != null: continue
		var sm := ShaderMaterial.new()
		sm.shader = FOLIAGE_SHADER
		sm.set_shader_parameter("albedo", FOLIAGE.get(mat.resource_name, mat.albedo_color))
		sm.set_shader_parameter("roughness", mat.roughness)
		sm.set_shader_parameter("height", top)
		sm.set_shader_parameter("sway", cfg[0])
		sm.set_shader_parameter("flutter", cfg[1])
		# Cómo le llega la estación (foliage.gdshader)
		var n: String = mat.resource_name
		sm.set_shader_parameter("leaf", 1.0 if n.begins_with("Hojas") else 0.0)
		sm.set_shader_parameter("deciduous", 1.0 if _starts(kind, DECIDUOUS) else 0.0)
		sm.set_shader_parameter("herb", 1.0 if _starts(kind, HERBS) else 0.0)
		sm.set_shader_parameter("annual", 1.0 if _starts(kind, ANNUALS) else 0.0)
		sm.set_shader_parameter("fruit", 1.0 if n == "Baya" else 0.0)
		# Lo quieto (rocas, columnas, troncos caídos, el muelle) junta mucha nieve arriba
		sm.set_shader_parameter("snow_hold", 0.9 if cfg[0] == 0.0 and not _starts(kind, ANNUALS) else 0.55)
		if n.begins_with("Hojas_Pino"):   # los pisos del pino, inclinados, también la juntan
			sm.set_shader_parameter("snow_from", 0.22)
			sm.set_shader_parameter("snow_hold", 0.8)
			sm.set_shader_parameter("snow_patchy", 1.0)
		copy.surface_set_material(s, sm)
	return copy

## El azar de una planta (dos números 0 … 1) según dónde está: lo usan el shader (qué
## color toma en otoño, si florece en primavera, cuándo cambia) y las hojas y pétalos que
## caen (LeafView), así un árbol rosado suelta pétalos y uno verde no. En la CPU y no en
## el shader: sin() de números grandes da distinto en cada GPU.
const BLOSSOM_SHARE: float = 0.27   ## qué parte de los robles y abedules florece (rosados)
static func plant_hash(p: Vector3) -> Vector2:
	var h := hash(Vector2i(roundi(p.x * 8.0), roundi(p.z * 8.0)))
	return Vector2(float(h & 0xFFFF) / 65535.0, float((h >> 16) & 0xFFFF) / 65535.0)

## Los árboles que cambian de hoja (robles y abedules) del plan: [[posición de la copa, azar]].
static func deciduous_crowns(plan: Dictionary) -> Array:
	var out: Array = []
	for kind in plan:
		var k := String(kind)
		if not (k.begins_with("oak") or k.begins_with("birch")): continue
		# El borde de abajo de la copa, a la mitad del alto del modelo (los grandes miden ~3,9 m,
		# los medianos ~3,2 y los chicos ~2,5: tools/sondas/medir_modelos.gd): de más arriba
		# las hojas nacían adentro de la copa y no se veían
		var crown := 2.0 if k.contains("large") else (1.7 if k.contains("medium") else 1.3)
		for xf in plan[kind]:
			var t: Transform3D = xf
			out.append([t.origin + t.basis.y * crown, plant_hash(t.origin)])
	return out

static func _starts(kind: String, prefixes: Array) -> bool:
	for p in prefixes:
		if kind.begins_with(p): return true
	return false

func _local_to(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
