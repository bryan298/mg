class_name SafeRoute
extends RefCounted
## El camino que rodea el revolcadero de un jabalí y el territorio de los lobos (6-dic; docs/ALDEANOS.md 5.27).
## El que decide ya no manda a nadie a un lugar peligroso (Decider._dangerous), pero la malla da el camino más
## corto y ese puede pasar por el medio: en la aldea de muestra, los primeros que voltearon los jabalíes iban a
## tomar agua, a comer, a su casa o a cosechar, y estaban a 5–17 m del centro del revolcadero.
##
## Si el camino entra a una zona, se prueba rodearla por los dos lados (tres puntos sobre un círculo más grande:
## antes, al costado y después) y queda el más corto que no entre en ninguna zona nueva; si ninguno sirve, o el
## rodeo es demasiado largo, el de siempre. El que está adentro (el que huye, el que lleva a un herido) sale por
## el lado más cerca, no por el medio; el que va adentro (a levantar a un caído, el cazador por su presa) llega
## hasta el borde del lado de adonde va, rodeando, y entra por ahí (el revisor del 6-dic: el que llevaba al
## herido a una cama del otro lado cruzaba el revolcadero y caían los dos).
##
## Las zonas: [centro, radio] o [centro, radio, por_su_lado]; con `por_su_lado` false no se sale ni se entra por
## el borde (la guarida de los lobos: el que va a levantar a un caído o a defender no da la vuelta; solo se
## midió con el jabalí).
## Puro: `query(desde, hasta) -> PackedVector3Array` es la malla (en las pruebas, una recta); `height(x, z)`,
## la altura del suelo para los puntos del rodeo. Las cuentas son de segmento contra círculo, sin muestrear:
## esto corre para cada camino de cada persona.

const CLEAR_M: float = 6.0       ## el rodeo pasa a tanto más afuera del borde de la zona
const MAX_ZONES: int = 3         ## rodea hasta tantas zonas en un mismo camino
const MAX_STRETCH: float = 2.5   ## un rodeo de más de tanto el camino derecho (más MAX_EXTRA_M) no se toma
const MAX_EXTRA_M: float = 40.0
const RIM_REACH_M: float = 2.0   ## el borde por donde se sale o se entra tiene que alcanzarse a tanto
const SIDE_MIN: float = 0.5      ## salir o entrar por su lado, solo desde más allá de esta parte del radio: cerca del
                                 ## centro ningún lado es mejor (iba a dar la vuelta hasta un borde cualquiera: la sonda)
const DIAG: float = 0.70710678   ## seno y coseno de 45°

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func inside(q: Vector3, zone: Array) -> bool:
	return _flat(q, zone[0]) <= float(zone[1])

## Lo más cerca que el camino pasa del centro (punto contra segmento, en el plano).
static func closest(path: PackedVector3Array, center: Vector3) -> float:
	if path.is_empty(): return INF
	var c := Vector2(center.x, center.z)
	var best := Vector2(path[0].x, path[0].z).distance_to(c)
	for i in range(1, path.size()):
		var a := Vector2(path[i - 1].x, path[i - 1].z)
		var d := Vector2(path[i].x, path[i].z) - a
		var t := 0.0 if d.length_squared() < 0.000001 else clampf((c - a).dot(d) / d.length_squared(), 0.0, 1.0)
		best = minf(best, (a + d * t).distance_to(c))
	return best

## ¿El camino entra a la zona? (pasa a menos del radio)
static func enters(path: PackedVector3Array, zone: Array) -> bool:
	return closest(path, zone[0]) < float(zone[1])

static func length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()): total += _flat(path[i - 1], path[i])
	return total

## Dónde corta el tramo a→b al círculo (en el plano): [t de entrada, t de salida] entre 0 y 1, o [] si no lo
## toca (rozarlo no cuenta).
static func _cut(a: Vector3, b: Vector3, zone: Array) -> Array:
	var p := Vector2(a.x, a.z)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var f := p - Vector2(zone[0].x, zone[0].z)
	var r := float(zone[1])
	var qa := d.dot(d)
	if qa < 0.000001: return [0.0, 0.0] if f.length() < r else []
	var qb := 2.0 * f.dot(d)
	var qc := f.dot(f) - r * r
	var disc := qb * qb - 4.0 * qa * qc
	if disc <= 0.0: return []
	var sq := sqrt(disc)
	var t0 := (-qb - sq) / (2.0 * qa)
	var t1 := (-qb + sq) / (2.0 * qa)
	if t1 <= 0.0 or t0 >= 1.0: return []
	return [maxf(t0, 0.0), minf(t1, 1.0)]

## Las zonas que cuentan para este viaje: las que no tienen adentro ni al que sale ni adonde va (índices).
static func _counted(zones: Array, from: Vector3, to: Vector3) -> Array:
	var out: Array = []
	for i in zones.size():
		if not inside(from, zones[i]) and not inside(to, zones[i]): out.append(i)
	return out

## [la primera zona (de las que cuentan) que el camino toca, en el orden en que la toca, dónde entra, dónde sale
## por última vez, el tramo del camino (i: de path[i] a path[i + 1]) donde entra]; [] si no toca ninguna.
static func _first_hit(path: PackedVector3Array, zones: Array, counted: Array) -> Array:
	for i in range(1, path.size()):
		var best_t := INF
		var best_z := -1
		for zi in counted:
			var c := _cut(path[i - 1], path[i], zones[zi])
			if not c.is_empty() and float(c[0]) < best_t:
				best_t = float(c[0])
				best_z = zi
		if best_z < 0: continue
		var entry := path[i - 1].lerp(path[i], best_t)
		var exit_ := entry
		for j in range(path.size() - 1, i - 1, -1):   # la última vez que sale, mirando de atrás
			var c2 := _cut(path[j - 1], path[j], zones[best_z])
			if not c2.is_empty():
				exit_ = path[j - 1].lerp(path[j], float(c2[1]))
				break
		return [best_z, entry, exit_, i - 1]
	return []

## Los tres puntos del rodeo por un lado (`side`: 1 a la izquierda de hacia dónde iba, -1 a la derecha), sobre
## un círculo de `radius + CLEAR_M`: antes de la zona, al costado y después.
static func waypoints(entry: Vector3, exit_: Vector3, center: Vector3, radius: float, side: float, from := Vector3.INF, to := Vector3.INF) -> Array:
	var u := Vector2(exit_.x - entry.x, exit_.z - entry.z)
	if u.length() < 1.0 and from != Vector3.INF and to != Vector3.INF: u = Vector2(to.x - from.x, to.z - from.z)
	if u.length() < 0.01: u = Vector2(1, 0)
	u = u.normalized()
	var n := Vector2(-u.y, u.x) * side
	var r := radius + CLEAR_M
	var out: Array = []
	for d in [-u * DIAG + n * DIAG, n, u * DIAG + n * DIAG]:
		out.append(Vector3(center.x + (d as Vector2).x * r, center.y, center.z + (d as Vector2).y * r))
	return out

## El punto del borde de afuera (radio + CLEAR_M) del lado de `q` (puro): por ahí se sale o se entra.
static func rim(zone: Array, q: Vector3) -> Vector3:
	return _rim_at(zone, q, 0.0)

static func _rim_at(zone: Array, q: Vector3, turn: float) -> Vector3:
	var c: Vector3 = zone[0]
	var d := Vector2(q.x - c.x, q.z - c.z)
	if d.length() < 0.01: d = Vector2(1, 0)
	d = d.normalized().rotated(turn) * (float(zone[1]) + CLEAR_M)
	return Vector3(c.x + d.x, q.y, c.z + d.y)

## El borde más del lado de `q` que no cae adentro de otra zona (dos zonas que se pisan: la guarida de los lobos
## a 45 m de un revolcadero; la prueba al azar del revisor). Vector3.INF si ninguno.
static func _free_rim(zone: Array, q: Vector3, zones: Array) -> Vector3:
	for k in 19:
		var turn := deg_to_rad(20.0 * float((k + 1) / 2)) * (1.0 if k % 2 == 1 else -1.0)
		var e := _rim_at(zone, q, turn)
		if not zones.any(func(z): return z != zone and inside(e, z)): return e
	return Vector3.INF

## Un camino que pasa por `points` en orden, pidiéndolo de a tramos (cada tramo sale de donde llegó el
## anterior). {path, ends: el índice en `path` donde termina cada tramo}; path vacío si un tramo no sale.
static func _through(from: Vector3, points: Array, to: Vector3, query: Callable, height: Callable) -> Dictionary:
	var out := PackedVector3Array()
	var ends := PackedInt32Array()
	var start := from
	var targets: Array = points.duplicate()
	targets.append(to)
	for j in targets.size():
		var target: Vector3 = targets[j]
		if j < targets.size() - 1 and height.is_valid(): target.y = float(height.call(target.x, target.z))
		var leg: PackedVector3Array = query.call(start, target)
		if leg.is_empty(): return {"path": PackedVector3Array(), "ends": ends}
		_append(out, leg)
		ends.append(out.size() - 1)
		start = leg[leg.size() - 1]
	return {"path": out, "ends": ends}

static func _append(out: PackedVector3Array, leg: PackedVector3Array) -> void:
	for q in leg:
		if not out.is_empty() and out[out.size() - 1].distance_to(q) < 0.01: continue
		out.append(q)

## El camino de `from` a `to` que rodea las zonas (puro con `query`). {path, rodeos: cuántas zonas rodeó,
## sin_rodeo: true si quedó cruzando alguna}. Con más de una zona, los puntos de cada rodeo se meten en el
## tramo donde el camino la cruzaba (no se pierde el rodeo anterior). `by_side` false: no sale ni entra por el
## borde de su lado (el cazador va derecho a su presa; las demás zonas las rodea igual).
static func route(from: Vector3, to: Vector3, zones: Array, query: Callable, height: Callable = Callable(), by_side: bool = true) -> Dictionary:
	if zones.is_empty(): return {"path": query.call(from, to), "rodeos": 0, "sin_rodeo": false}
	if not by_side: return _around(from, to, zones, query, height)
	# Adentro de una zona y yendo afuera: primero, al borde más cerca; yendo adentro desde afuera: hasta el borde
	# del lado de adonde va, y de ahí adentro. Lo del medio se rodea como cualquier camino.
	var head := PackedVector3Array()
	var tail_from := Vector3.INF
	var a := from
	var b := to
	for z in zones:
		if z.size() > 2 and not bool(z[2]): continue   # esa zona no se entra ni se sale por su lado (la de los lobos: Wildlife.engage_zones)
		if head.is_empty() and inside(from, z) and not inside(to, z) and _flat(from, z[0]) > float(z[1]) * SIDE_MIN:
			var e := _free_rim(z, from, zones)
			if e != Vector3.INF:
				if height.is_valid(): e.y = float(height.call(e.x, e.z))
				var leg: PackedVector3Array = query.call(from, e)
				if leg.size() >= 2 and _flat(leg[leg.size() - 1], e) <= RIM_REACH_M:
					head = leg
					a = leg[leg.size() - 1]
		if tail_from == Vector3.INF and inside(to, z) and not inside(from, z) and _flat(to, z[0]) > float(z[1]) * SIDE_MIN:
			var e2 := _free_rim(z, to, zones)
			if e2 != Vector3.INF and height.is_valid(): e2.y = float(height.call(e2.x, e2.z))
			tail_from = e2
	if tail_from != Vector3.INF:
		var tail: PackedVector3Array = query.call(tail_from, to)
		if tail.size() >= 2 and _flat(tail[0], tail_from) <= RIM_REACH_M and _flat(tail[tail.size() - 1], to) <= RIM_REACH_M: b = tail_from
		else: tail_from = Vector3.INF
	var mid := _around(a, b, zones, query, height)
	if head.is_empty() and tail_from == Vector3.INF: return mid
	var path := PackedVector3Array()
	_append(path, head)
	_append(path, mid.path)
	if tail_from != Vector3.INF: _append(path, query.call((mid.path as PackedVector3Array)[(mid.path as PackedVector3Array).size() - 1] if (mid.path as PackedVector3Array).size() > 0 else b, to))
	# Con zonas que se pisan, salir o entrar por el borde puede meterlo en una que el camino derecho no tocaba:
	# entonces, el rodeo de siempre (la prueba al azar del revisor: 2 de 3.000)
	var plain: PackedVector3Array = query.call(from, to)
	for zi in _counted(zones, from, to):
		if enters(path, zones[zi]) and not enters(plain, zones[zi]): return _around(from, to, zones, query, height)
	return {"path": path, "rodeos": int(mid.rodeos), "sin_rodeo": bool(mid.sin_rodeo)}

## El rodeo de las zonas que cruza el camino de `from` a `to` (ni uno ni otro adentro de esas).
static func _around(from: Vector3, to: Vector3, zones: Array, query: Callable, height: Callable) -> Dictionary:
	var path: PackedVector3Array = query.call(from, to)
	var out := {"path": path, "rodeos": 0, "sin_rodeo": false}
	if path.size() < 2: return out
	var counted := _counted(zones, from, to)
	if counted.is_empty(): return out
	var straight := length(path)
	var end_gap := _flat(path[path.size() - 1], to)
	var wps: Array = []                          # los puntos de los rodeos ya tomados, en orden
	var ends := PackedInt32Array([path.size() - 1])
	for _k in MAX_ZONES:
		var hit := _first_hit(path, zones, counted)
		if hit.is_empty(): return out
		var zi_hit := int(hit[0])
		var zone: Array = zones[zi_hit]
		var leg := 0   # en qué tramo (entre dos puntos de rodeo) lo cruza: ahí van los nuevos
		for e in range(ends.size() - 1):
			if int(ends[e]) <= int(hit[3]): leg = e + 1
		var crossed_now := counted.filter(func(zi): return enters(path, zones[zi]))
		var best := {}
		var best_len := INF
		for side in [1.0, -1.0]:
			var new_wps: Array = wps.slice(0, leg) + waypoints(hit[1], hit[2], zone[0], float(zone[1]), side, from, to) + wps.slice(leg)
			var cand: Dictionary = _through(from, new_wps, to, query, height)
			var cp: PackedVector3Array = cand.path
			if cp.size() < 2: continue
			if _flat(cp[cp.size() - 1], to) > end_gap + 0.5: continue   # no llega como llegaba
			var bad := false
			for zi in counted:
				if enters(cp, zones[zi]) and (zi == zi_hit or not zi in crossed_now):
					bad = true   # la sigue cruzando, o cruza una que antes no
					break
			if bad: continue
			var l := length(cp)
			if l > straight * MAX_STRETCH + MAX_EXTRA_M: continue
			if l < best_len:
				best_len = l
				best = {"wps": new_wps, "path": cp, "ends": cand.ends}
		if best.is_empty():
			out.sin_rodeo = true
			return out
		wps = best.wps
		path = best.path
		ends = best.ends
		out.path = path
		out.rodeos = int(out.rodeos) + 1
	if not _first_hit(path, zones, counted).is_empty(): out.sin_rodeo = true   # más zonas que MAX_ZONES (el revisor)
	return out
