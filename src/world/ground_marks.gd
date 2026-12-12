class_name GroundMarks
extends Node
## Las marcas del suelo alrededor de la gente (12-dic, el usuario: "es muy plano todo"; paso 2 del plan visual: el
## suelo). Una textura sobre toda la isla (M_PER_PX) que leen el shader del terreno y el del pasto
## (`global_marks_tex`, `global_marks_map`), como la de los caminos (RoadMask):
##   R: la aldea (cerca de las obras y los caminos): ahí el suelo se ve en facetas más chicas y suaves;
##   G: la tierra pisada: debajo de cada obra, la lengua que sale de su puerta y el anillo alrededor del pozo (el
##      pasto se achica ahí);
##   B: la orilla de los campos: pasto pisado y tierra removida que funden el campo con el prado.
## Acá se pinta suave; los bordes irregulares los hace el shader con ruido, como los de los caminos. Se repinta entera
## cuando cambian las obras, los campos o los caminos (una huella que se mira cada segundo). Lo que vale cada punto es
## puro (`site_values`, `field_value`), con pruebas. Los números son PROPUESTOS.
const M_PER_PX := 1.0
const VILLAGE_FULL := 4.0     ## m del borde de una obra: aldea entera
const VILLAGE_M := 18.0       ## m: hasta acá llega la aldea desde una obra
const VILLAGE_ROAD_M := 7.0   ## y desde un camino
const APRON_M := 1.8          ## la tierra pisada pasa este tanto del borde de la obra
const DOOR_LEN := 5.5         ## la lengua de tierra que sale de la puerta
const DOOR_HALF := 1.5        ## su medio ancho junto a la puerta (se angosta hacia la punta)
const WELL_M := 3.4           ## el anillo de tierra del pozo
const FIELD_BAND := 2.2       ## la orilla del campo, afuera
const FIELD_IN := 0.8         ## y lo que entra
const CHECK_S := 1.0          ## cada cuánto se mira si cambió algo

var sites: Sites = null
var fields: Fields = null
var roads: Roads = null
var n := 0
var img: Image = null
var _tex: ImageTexture = null
var _sig := ""
var _t := 0.0

func setup(world_size: float) -> void:
	n = int(ceil(world_size / M_PER_PX))
	img = Image.create(n, n, false, Image.FORMAT_RGBA8)
	_tex = ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_set("global_marks_tex", _tex)
	RenderingServer.global_shader_parameter_set("global_marks_map", Vector2(1.0 / (n * M_PER_PX), 0.0))

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or img == null: return
	_t = CHECK_S
	var sig := _signature()
	if sig == _sig: return
	_sig = sig
	repaint()

## Lo que tiene que cambiar para repintar: las obras (dónde, qué, su estado), los campos y los caminos.
func _signature() -> String:
	var parts := PackedStringArray()
	if sites: for s in sites.sites: parts.append("%d:%s:%s:%.1f:%.1f:%.2f" % [int(s.id), s.tipo, s.get("estado", ""), s.pos.x, s.pos.z, float(s.get("yaw", 0.0))])
	if fields: for f in fields.fields: parts.append("c%d:%s" % [int(f.id), str(f.pts)])
	if roads: for r in roads.roads: parts.append("r%d:%d" % [int(r.id), (r.puntos as PackedVector3Array).size()])
	return ";".join(parts)

## Todo de nuevo (nativo para borrar; por píxel donde hay algo).
func repaint() -> void:
	img.fill(Color(0, 0, 0, 0))
	if sites:
		for s in sites.sites:
			var info: Dictionary = Sites.BUILDINGS.get(String(s.tipo), {})
			if info.is_empty(): continue
			var reach := VILLAGE_M + maxf(_half_w(info), _half_d(info))
			_paint_box(Rect2(s.pos.x - reach, s.pos.z - reach, reach * 2.0, reach * 2.0), func(p: Vector2) -> Color:
				return site_values(p, s, info))
	if roads:
		for r in roads.roads:
			var pts: PackedVector3Array = r.puntos
			for k in range(pts.size() - 1):
				var a := Vector2(pts[k].x, pts[k].z)
				var b := Vector2(pts[k + 1].x, pts[k + 1].z)
				var box := Rect2(a, Vector2.ZERO).expand(b).grow(VILLAGE_ROAD_M)
				_paint_box(box, func(p: Vector2) -> Color:
					return Color(1.0 - smoothstep(VILLAGE_ROAD_M * 0.4, VILLAGE_ROAD_M, Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)), 0, 0, 0))
	if fields:
		for f in fields.fields:
			var poly := PackedVector2Array()
			for q in f.pts: poly.append(Vector2(q.x, q.z))
			var box := Rect2(poly[0], Vector2.ZERO)
			for q in poly: box = box.expand(q)
			_paint_box(box.grow(FIELD_BAND + 1.0), func(p: Vector2) -> Color:
				return Color(0, 0, field_value(p, poly), 0))
	_tex.update(img)

## Pinta lo que devuelve `value(p)` en los píxeles de `box` (el mundo), quedándose con el mayor de cada canal.
func _paint_box(box: Rect2, value: Callable) -> void:
	var x0 := clampi(int(floor(box.position.x / M_PER_PX)), 0, n)
	var x1 := clampi(int(ceil(box.end.x / M_PER_PX)), 0, n)
	var z0 := clampi(int(floor(box.position.y / M_PER_PX)), 0, n)
	var z1 := clampi(int(ceil(box.end.y / M_PER_PX)), 0, n)
	for z in range(z0, z1):
		for x in range(x0, x1):
			var c: Color = value.call(Vector2((x + 0.5) * M_PER_PX, (z + 0.5) * M_PER_PX))
			if c.r <= 0.0 and c.g <= 0.0 and c.b <= 0.0: continue
			var o := img.get_pixel(x, z)
			img.set_pixel(x, z, Color(maxf(o.r, c.r), maxf(o.g, c.g), maxf(o.b, c.b), 1.0))

# ── Lo puro ─────────────────────────────────────────────────────────────────

static func _half_w(info: Dictionary) -> float:
	return float(info.get("ancho", info.get("solido", [float(info.get("radio", 2.0)) * 2.0])[0])) * 0.5

static func _half_d(info: Dictionary) -> float:
	var sol = info.get("solido", null)
	return float(info.get("fondo", sol[1] if sol is Array and sol.size() > 1 else float(info.get("radio", 2.0)) * 2.0)) * 0.5

## Lo que deja una obra en el punto `p` del plano (puro): R la aldea, G la tierra pisada.
static func site_values(p: Vector2, s: Dictionary, info: Dictionary) -> Color:
	var yaw := float(s.get("yaw", 0.0))
	var rel := Vector2(p.x - s.pos.x, p.y - s.pos.z)
	# Al plano de la obra: x a lo ancho, z hacia la puerta (Basis(UP, yaw) * (0, 0, d) es la puerta: Sites.door_of)
	var lx := rel.x * cos(yaw) - rel.y * sin(yaw)
	var lz := rel.x * sin(yaw) + rel.y * cos(yaw)
	var hw := _half_w(info)
	var hd := _half_d(info)
	var out := Vector2(maxf(absf(lx) - hw, 0.0), maxf(absf(lz) - hd, 0.0)).length()   # cuánto afuera de la obra
	var village := 1.0 - smoothstep(VILLAGE_FULL, VILLAGE_M, out)
	var trod := 0.0
	var bare: bool = info.get("cementerio", false) or info.get("muro", false) or info.get("mercado_area", false)
	if not bare:
		trod = 1.0 - smoothstep(APRON_M * 0.35, APRON_M, out)
		# La lengua de la puerta: de la puerta hacia afuera, angostándose
		var door := float(info.get("puerta", hd + 0.7)) if not (info.get("puerta") is Vector3) else hd + 0.7
		var t := (lz - door) / DOOR_LEN
		if t > -0.3 and t < 1.0:
			var half := DOOR_HALF * (1.0 - 0.55 * clampf(t, 0.0, 1.0))
			var side := 1.0 - smoothstep(half * 0.5, half, absf(lx))
			trod = maxf(trod, side * (1.0 - smoothstep(0.55, 1.0, t)))
		if info.get("pozo", false):   # el pozo: un anillo pisado alrededor (se viene a sacar agua de todos lados)
			trod = maxf(trod, 1.0 - smoothstep(WELL_M * 0.55, WELL_M, rel.length()))
	return Color(village, trod, 0, 0)

## La orilla de un campo en `p` (puro): 1 en el borde, baja hacia afuera (FIELD_BAND) y hacia adentro (FIELD_IN).
static func field_value(p: Vector2, poly: PackedVector2Array) -> float:
	var d := INF
	for k in poly.size():
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()]).distance_to(p))
	if Geometry2D.is_point_in_polygon(p, poly): return 1.0 - smoothstep(0.0, FIELD_IN, d)
	return 1.0 - smoothstep(FIELD_BAND * 0.3, FIELD_BAND, d)
