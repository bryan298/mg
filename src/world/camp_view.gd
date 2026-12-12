class_name CampView
extends Node3D
## Dibuja el campamento del arranque (CampPlanner): las carpas, el pozo viejo y las pilas de
## lo que se salvó del naufragio (tools/blender/salmar_campamento.py). Las pilas se achican a
## medida que se comen (Stocks.changed) y desaparecen vacías, como en Manor Lords. No decide
## nada: lee el plano y las raciones.

const MODELS := "res://assets/buildings/salmar/%s.glb"
const MIN_HEIGHT: float = 0.35     ## casi vacía, la pila queda a este alto

## Lo que se pudre (paso 11c, docs/referencias/fase11/pudre_11c.jpg): las manchas de su color en
## la comida de la pila (el overlay de SnowCover, parámetro `rot`) y las moscas encima de las que
## se pudren rápido. Sale de cuánto se pudre por día con el aire y la lluvia de ahora, no de la
## edad de la pila: lo que se ve es "esto se está echando a perder", lo que dicen los paneles.
const ROT_COLOR := {"pan": Color(0.30, 0.34, 0.22), "carne": Color(0.36, 0.30, 0.12), "pescado_fresco": Color(0.42, 0.47, 0.13), "pescado": Color(0.46, 0.42, 0.18), "pescado_seco": Color(0.50, 0.45, 0.32), "anguila": Color(0.30, 0.32, 0.26), "carne_ahumada": Color(0.30, 0.26, 0.14), "pescado_ahumado": Color(0.44, 0.40, 0.16), "manzanas": Color(0.32, 0.15, 0.05),
	"bayas": Color(0.22, 0.09, 0.15), "queso": Color(0.30, 0.55, 0.48), "galleta": Color(0.44, 0.34, 0.16),
	"huevos": Color(0.36, 0.38, 0.22), "leche": Color(0.62, 0.60, 0.38),   # 7-dic: los huevos verdosos, la leche cortada
	"nabo": Color(0.36, 0.27, 0.20), "habas": Color(0.20, 0.24, 0.16), "grano": Color(0.38, 0.40, 0.30),   # la siembra: nabo pardo, habas con moho, grano húmedo
	"gavilla": Color(0.24, 0.25, 0.18)}   # las gavillas mojadas: gris verdoso de moho (siembra_5_clima.jpg, panel 3)
const ROT_LOOK_FULL: float = 0.5   ## con la mitad de la pila perdiéndose por día, se ve podrida del todo
const FLIES_FEW: float = 0.12      ## desde acá, unas moscas …
const FLIES_MANY: float = 0.45     ## … y desde acá, la nube (panel 1)
const ROT_TICK: float = 0.5

var stocks: Stocks = null
var air_now: Callable = Callable()    ## el aire (°C) y …
var wet_now: Callable = Callable()    ## … qué tan mojado está todo: cuánto se pudre (11c)
var night_now: Callable = Callable()  ## de noche las moscas no vuelan
var _piles: Array = []             ## pila → {node, xf, capas, comida, alto, look, flies, tier}
const MANTA_MODEL := "res://assets/props/jergon.glb"   ## el jergón de paja con su manta (salmar_curandera.py): la manta del que duerme al raso
var used_mantas: Callable = Callable()   ## → los índices de las mantas con alguien sin casa (PeopleSim.mantas_in_use)
var _mantas: Array = []             ## los lugares (CampPlanner.mantas)
var _manta_nodes := {}              ## índice → el jergón tendido
var _center := Vector3.ZERO
var _manta_t := 0.0
var _rot_t := 0.0
static var _fly_mesh: SphereMesh = null

func build(camp: Dictionary, p_stocks: Stocks) -> void:
	for c in get_children(): c.queue_free()
	_piles.clear()
	# Las carpas ya no (8-dic, decisión del usuario: lo primero es la choza; docs/AYUNTAMIENTO.md): los que no tienen
	# casa duermen al raso sobre su manta (refresh_mantas).
	_mantas = camp.get("mantas", [])
	_manta_nodes.clear()
	_center = camp.get("centro", Vector3.ZERO)
	if not camp.pozo.is_empty():   # el pozo viejo envejece como lo de antes de esta versión: desde el primer día (12-dic, BuildingAge)
		var well := _place("pozo", "PozoViejo", camp.pozo.xf)
		if well: BuildingAge.track("pozo_viejo", BuildingAge.dress(well), 1.0)
	for i in camp.pilas.size():
		var pl: Dictionary = camp.pilas[i]
		var node := _place("pila_" + model_key(String(pl.tipo)), "Pila_" + model_key(String(pl.tipo)), pl.xf)
		_piles.append(_entry(node, pl.xf, String(pl.tipo)))
	stocks = p_stocks
	if stocks:
		stocks.changed.connect(_refresh)
		for i in _piles.size(): _refresh(i)

## Cuánto se ve de una pila (puro): el alto según lo que queda; vacía, nada.
## El nombre del modelo de una pila (los archivos van sin eñe: "leña" → "lena").
static func model_key(kind: String) -> String:
	return String(PILE_STAND_IN.get(kind, kind)).replace("ñ", "n")

## Pilas que usan el modelo de otra mientras llega el suyo (10-dic: el lote 12 de Gemini, docs/CONTRATO_GEMINI.md).
const PILE_STAND_IN := {"pescado_seco": "pescado", "anguila": "pescado_fresco"}

static func pile_scale(n: int, full: int) -> float:
	if n <= 0 or full <= 0: return 0.0
	return lerpf(MIN_HEIGHT, 1.0, clampf(float(n) / float(full), 0.0, 1.0))

## Cuántas capas se ven de una pila que viene en capas (puro): una por cada parte de lo lleno,
## redondeando para arriba (con un atado ya se ve la primera); vacía, ninguna.
static func layers_shown(n: int, full: int, count: int) -> int:
	if n <= 0 or full <= 0 or count <= 0: return 0
	return clampi(ceili(float(n) / float(full) * float(count) - 0.0001), 1, count)

func _refresh(i: int) -> void:
	if i < 0 or i >= _piles.size() or stocks == null or i >= stocks.piles.size(): return
	var node: Node3D = _piles[i].node
	if node == null: return
	var xf: Transform3D = _piles[i].xf
	var layers: Array = _piles[i].get("capas", [])
	if not layers.is_empty():   # la leña (11a): capas enteras que se suman, como la referencia; vacía, quedan los travesaños
		var k := layers_shown(int(stocks.piles[i].n), int(stocks.piles[i].lleno), layers.size())
		for j in layers.size(): (layers[j] as Node3D).visible = j < k
		node.visible = true
		node.transform = xf
		return
	var s := pile_scale(int(stocks.piles[i].n), int(stocks.piles[i].lleno))
	node.visible = s > 0.0
	node.transform = Transform3D(xf.basis * Basis.from_scale(Vector3(lerpf(0.85, 1.0, s), maxf(s, 0.01), lerpf(0.85, 1.0, s))), xf.origin)

## Las capas de un modelo de pila (nodos "Capa_00", "Capa_01"…, en orden), o [] si no tiene.
static func layers_of(node: Node3D) -> Array:
	if node == null: return []
	var out: Array = node.find_children("Capa_*", "Node3D", true, false)
	out.sort_custom(func(a, b): return String(a.name) < String(b.name))
	return out

## Saca el dibujo de la pila `i` de una obra demolida (8-dic): en Stocks queda cerrada y vacía (los índices no se
## mueven: los usan las reservas y este mismo dibujo).
func remove_pile(i: int) -> void:
	if i < 0 or i >= _piles.size(): return
	var e: Dictionary = _piles[i]
	for k in ["node", "flies"]:
		if e.get(k) != null and is_instance_valid(e[k]): (e[k] as Node).queue_free()
		e[k] = null
	e["capas"] = []
	e["comida"] = []

## Dibuja una pila que se agregó después (la de un depósito terminado).
func add_pile(i: int, kind: String, xf: Transform3D) -> void:
	while _piles.size() < i: _piles.append({"node": null, "xf": Transform3D()})
	var node := _place("pila_" + model_key(kind), "Pila_%s_%d" % [model_key(kind), i], xf)
	_piles.append(_entry(node, xf, kind))
	_refresh(i)

func _entry(node: Node3D, xf: Transform3D, kind: String) -> Dictionary:
	var food: Array = []
	if node and rots(kind):   # las mallas de lo que se pudre: "Comida", o las capas (pescado, gavillas)
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name) == "Comida" or String(mi.name).begins_with("Capa_"): food.append(mi)
	var top := 0.6
	if node:
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (mi as MeshInstance3D).get_aabb()
			top = maxf(top, (node.global_transform.affine_inverse() * (mi as Node3D).global_transform * (bb.position + bb.size)).y if node.is_inside_tree() else (bb.position + bb.size).y)
	return {"node": node, "xf": xf, "capas": layers_of(node), "comida": food, "alto": top, "look": 0.0, "flies": null, "tier": 0}

# ── Lo que se pudre (11c) ────────────────────────────────────────────────────

## Cuánto se ve podrida una pila de `kind` con este aire y esta lluvia (puro, 0 … 1).
static func rot_look(kind: String, air_c: float, wet: float) -> float:
	return clampf(PeopleBalance.rot_per_day(kind, 1, air_c, wet) / ROT_LOOK_FULL, 0.0, 1.0)

## ¿Se pudre lo de esta pila? (puro): la comida y lo que tiene `vida` (las gavillas, la siembra).
static func rots(kind: String) -> bool:
	return Stocks.is_food(kind) or Stocks.catalog(kind).has("vida")

## Cuántas moscas (puro): ninguna de noche, con poco podrido o la pila vacía; unas pocas o la nube.
static func flies_for(look: float, night: float, n: int) -> int:
	if n <= 0 or night > 0.6 or look < FLIES_FEW: return 0
	return 4 if look < FLIES_MANY else 10

func _process(delta: float) -> void:
	_manta_t -= delta
	if _manta_t <= 0.0:
		_manta_t = 1.0
		refresh_mantas()
	_rot_t -= delta
	if _rot_t > 0.0 or stocks == null: return
	_rot_t = ROT_TICK
	var air: float = air_now.call() if air_now.is_valid() else 15.0
	var wet: float = wet_now.call() if wet_now.is_valid() else 0.0
	var night: float = night_now.call() if night_now.is_valid() else 0.0
	for i in mini(_piles.size(), stocks.piles.size()):
		var e: Dictionary = _piles[i]
		if e.node == null or not rots(stocks.piles[i].tipo): continue
		var kind: String = stocks.piles[i].tipo
		var n := int(stocks.piles[i].n)
		var want := rot_look(kind, air, wet) if n > 0 else 0.0
		var look := move_toward(float(e.look), want, 0.1)
		if absf(look - float(e.look)) > 0.0001 or e.get("painted", false) == false:
			e.look = look
			e.painted = true
			var c: Color = ROT_COLOR.get(kind, Color(0.4, 0.4, 0.2))
			for mi in e.comida:
				if is_instance_valid(mi): (mi as GeometryInstance3D).set_instance_shader_parameter("rot", Color(c.r, c.g, c.b, look))
		var tier := flies_for(look, night, n) if Stocks.is_food(kind) else 0   # sobre la paja podrida no van moscas
		if tier != int(e.tier):
			e.tier = tier
			_set_flies(e, tier)
		if e.flies:   # sobre lo que queda de la pila (se achica al comerla)
			var h: float = float(e.alto) * (1.0 if not (e.capas as Array).is_empty() else pile_scale(n, int(stocks.piles[i].lleno)))
			(e.flies as Node3D).position = (e.xf as Transform3D).origin + Vector3(0, h + 0.15, 0)

## Las moscas de una pila: `count` (0 las apaga).
func _set_flies(e: Dictionary, count: int) -> void:
	if count <= 0:
		if e.flies: (e.flies as CPUParticles3D).emitting = false
		return
	if e.flies == null:
		var f := CPUParticles3D.new()
		f.name = "Moscas"
		f.lifetime = 2.6
		f.preprocess = 2.6
		f.local_coords = true
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		f.emission_sphere_radius = 0.6
		f.direction = Vector3.UP
		f.spread = 180.0
		f.gravity = Vector3.ZERO
		f.initial_velocity_min = 0.5
		f.initial_velocity_max = 1.1
		f.radial_accel_min = -1.3   # vuelven hacia la pila …
		f.radial_accel_max = -0.7
		f.tangential_accel_min = 1.6   # … dando vueltas
		f.tangential_accel_max = 3.2
		f.damping_min = 0.3
		f.damping_max = 0.8
		f.mesh = fly_mesh()
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f)
		e.flies = f
	var fl: CPUParticles3D = e.flies
	if fl.amount != count: fl.amount = count
	fl.emitting = true

## Una mosca: un puntito negro, redondo desde cualquier lado (uno para todas).
static func fly_mesh() -> SphereMesh:
	if _fly_mesh == null:
		_fly_mesh = SphereMesh.new()
		_fly_mesh.radius = 0.022
		_fly_mesh.height = 0.034
		_fly_mesh.radial_segments = 6
		_fly_mesh.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.05, 0.05, 0.06)
		_fly_mesh.material = m
	return _fly_mesh

## Las mantas tendidas (8-dic, sin carpas; referencia docs/referencias/ayuntamiento/ayuntamiento_1.jpg, panel 8): una en cada
## lugar con alguien sin casa, y se va cuando nadie la usa. A lo largo del cuerpo del que duerme: él se acuesta en ronda
## alrededor del centro del campamento mirando para afuera (PeopleSim._lie_around_camp) y el dibujo lo tiende a lo ancho de donde mira,
## con la cabeza a su izquierda; el jergón tiene la cabecera en +Z.
func refresh_mantas() -> void:
	var want: Array = used_mantas.call() if used_mantas.is_valid() else []
	for i in _manta_nodes.keys():
		if not i in want:
			if is_instance_valid(_manta_nodes[i]): _manta_nodes[i].queue_free()
			_manta_nodes.erase(i)
	for i in want:
		if _manta_nodes.has(i) or int(i) < 0 or int(i) >= _mantas.size() or not ResourceLoader.exists(MANTA_MODEL): continue
		_manta_nodes[i] = _place_path(MANTA_MODEL, "Manta_%d" % int(i), manta_xf(_mantas[int(i)], _center))

## Dónde y hacia dónde queda tendida una manta (puro).
static func manta_xf(at: Vector3, center: Vector3) -> Transform3D:
	var away := Vector2(at.x - center.x, at.z - center.z)
	var yaw := atan2(away.x, away.y) if away.length() > 0.1 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw - PI * 0.5), at)

func _place(model: String, node_name: String, xf: Transform3D) -> Node3D:
	return _place_path(MODELS % model, node_name, xf)

func _place_path(path: String, node_name: String, xf: Transform3D) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("Campamento: falta el modelo %s" % path)
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.name = node_name
	n.transform = xf
	add_child(n)
	SnowCover.dress(n)   # la nieve encima en invierno, como los edificios (11a)
	return n
