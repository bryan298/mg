class_name Sites
extends RefCounted
## Las obras (paso 9.2 de docs/ALDEANOS.md; datos con su guardado, sección "obras"). Como en
## Farthest Frontier y Manor Lords: el JUGADOR pone la obra; los peones le llevan el material
## de las pilas (uno por viaje, reservado al decidir: nadie lleva de más) y, cuando tiene todo,
## la levantan entre varios (hasta `constructores` a la vez). Terminada, queda "lista".
## Lo entregado sale de las pilas y queda en la obra: la conservación lo cuenta.
## Las reservas no se guardan (al cargar, quien iba a una obra decide de nuevo).

signal finished(id: int)
signal changed(id: int)
signal removed(id: int)            ## se canceló la obra

## Lo que se puede construir: cómo se llama, qué pide, cuánto trabajo (s de juego de UNA persona),
## su radio (para la malla y para pararse al lado) y cuántos trabajan a la vez.
const BUILDINGS := {
	"deposito": {"nombre": "depósito", "fem": false, "pide": {"madera": 4}, "trabajo": 60.0, "radio": 2.6, "constructores": 3,
		"guarda": ["madera", "piedra"],   ## el Stockyard de Farthest Frontier: troncos y piedras al aire libre
		## sus pilas, adentro del corral (local: +Z es el frente abierto), y la cerca (atrás y a los
		## costados: 5,4 × 4,2 m) para recortarla de la malla
		"pilas": [["madera", Vector3(-1.3, 0.0, -0.6)], ["piedra", Vector3(1.4, 0.0, -0.6)]], "ancho": 5.4, "fondo": 4.2, "abierto": 2.1},
	## La choza: la primera casa, de troncos con techo de paja (tools/blender/salmar_obras.py,
	## según la referencia del usuario). Duermen ahí hasta `camas` personas en vez de en las
	## carpas. Mientras se levanta se ve su armazón con la escalera.
	## `solido`: las paredes (ancho × fondo, m) que se recortan de la malla al terminarla; el
	## círculo de 2,4 m dejaba afuera las esquinas de una casa de 5,6 × 4,5 m y se pasaba por ellas.
	"choza": {"nombre": "choza", "fem": true, "pide": {"madera": 6}, "trabajo": 90.0, "radio": 2.4, "constructores": 3, "camas": 4, "armazon": "armazon_choza",
		"solido": [5.5, 4.4]},
	## Los primeros oficios (paso 9.3), como la Woodcutter's Lodge y la Forager Shack de Farthest
	## Frontier: `puestos` (el máximo de trabajadores), `oficio` (cómo se llama el que trabaja: él y ella),
	## `zona` (el radio en m donde trabajan: no salen de ahí), `cosecha` (qué juntan: un tipo de
	## Harvest) y su pila al costado, donde dejan lo que juntan.
	"lenador": {"nombre": "cabaña del leñador", "fem": true, "pide": {"madera": 5}, "trabajo": 70.0, "radio": 2.2, "constructores": 3,
		"puestos": 2, "oficio": ["leñador", "leñadora"], "oficios": "leñadores", "zona": 24.0, "cosecha": "arbol",
		"pilas": [["madera", Vector3(3.0, 0.0, -0.4)]], "solido": [3.6, 3.0]},
	"recolectora": {"nombre": "choza de la recolectora", "fem": true, "pide": {"madera": 3}, "trabajo": 45.0, "radio": 1.9, "constructores": 2,
		"puestos": 2, "oficio": ["recolector", "recolectora"], "oficios": "recolectores", "zona": 30.0, "cosecha": "bayas",
		"pilas": [["bayas", Vector3(2.6, 0.0, -0.3)]], "solido": [3.0, 3.0]},
}
const UNREACHABLE_HOURS: float = 6.0   ## una obra a la que no se llega se deja de lado este rato
const BUILD_CHUNK: float = 10.0    ## cada cuánto el constructor vuelve a decidir (s de juego)
const REACH: float = 0.7
## Lo que se agranda la planta de una casa al recortarla: la malla redondea el contorno a celdas
## de 0,5 m y simplifica las esquinas (medido: hasta 0,5 m para adentro en la choza). Con esto
## el camino no roza la pared.
const SOLID_PAD: float = 0.5

## [{id, tipo, pos: Vector3, yaw: float, llego: {kind: n}, trabajo: float, estado: "obra"|"lista"}]
var sites: Array = []
var next_id: int = 1
var _incoming := {}                ## id → {kind: n} reservado en camino
var _haulers := {}                 ## persona → [id, kind]
var _builders := {}                ## id → {persona: true}
var _building := {}                ## persona → id
var _blocked := {}                 ## id → hora de juego (día × 24 + hora) hasta la que no se llega

func get_site(id: int) -> Dictionary:
	for s in sites:
		if s.id == id: return s
	return {}

## El jugador pone una obra. Devuelve su id.
func place(tipo: String, pos: Vector3, yaw: float = 0.0) -> int:
	if not BUILDINGS.has(tipo): return -1
	var id := next_id
	next_id += 1
	sites.append({"id": id, "tipo": tipo, "pos": pos, "yaw": yaw, "llego": {}, "trabajo": 0.0, "estado": "obra", "prioridad": 0,
		"cupo": 0, "auto": true})
	changed.emit(id)
	return id

## El jugador fija cuántos trabajan (los "+" y "−" del panel): deja de ser automático.
func set_cupo(id: int, n: int) -> void:
	var s := get_site(id)
	if s.is_empty() or int(BUILDINGS[s.tipo].get("puestos", 0)) <= 0: return
	s.cupo = clampi(n, 0, int(BUILDINGS[s.tipo].puestos))
	s.auto = false
	changed.emit(id)

## Hasta dónde se puede llevar la zona de trabajo de un edificio (paso 9.3, el "retarget" de
## Farthest Frontier: cuando se agota lo de alrededor, se lleva la zona sin mover el edificio).
const ZONE_MOVE_MAX: float = 60.0

## El centro de la zona de trabajo: donde la puso el jugador, o el edificio.
static func zone_center(s: Dictionary) -> Vector3:
	return s.get("zona_c", s.pos)

## El jugador lleva la zona de trabajo a `pos` (hasta ZONE_MOVE_MAX del edificio). Devuelve
## dónde quedó.
func set_zone(id: int, pos: Vector3) -> Vector3:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].has("zona"): return Vector3.INF
	var d := Vector3(pos.x - s.pos.x, 0.0, pos.z - s.pos.z)
	if d.length() > ZONE_MOVE_MAX: d = d.normalized() * ZONE_MOVE_MAX
	var c: Vector3 = s.pos + d
	c.y = pos.y
	if d.length() < 1.0: s.erase("zona_c")   # de vuelta al edificio
	else: s["zona_c"] = c
	changed.emit(id)
	return zone_center(s)

## Vuelve a automático (el juego lo llena solo: Jobs).
func set_auto(id: int, on: bool) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	s.auto = on
	changed.emit(id)

## El nombre con su artículo, para los textos (puro): "el depósito", "la choza"; con `prep` "a"
## o "de", contraído como corresponde ("al depósito", "de la choza").
static func named(tipo: String, prep: String = "") -> String:
	var info: Dictionary = BUILDINGS[tipo]
	var fem: bool = info.get("fem", false)
	var art := "la" if fem else "el"
	if prep == "a": art = "a la" if fem else "al"
	elif prep == "de": art = "de la" if fem else "del"
	return "%s %s" % [art, info.nombre]

## El modelo que la dibuja (el nombre del .glb).
static func model_of(tipo: String) -> String:
	return BUILDINGS[tipo].get("modelo", tipo)

## Prioridad: 0 normal, 1 alta (van primero, como en Farthest Frontier).
func set_priority(id: int, p: int) -> void:
	var s := get_site(id)
	if s.is_empty(): return
	s.prioridad = clampi(p, 0, 1)
	changed.emit(id)

## Cancela una obra que no se terminó. Devuelve lo que ya le habían llevado ({kind: n}) para
## que vuelva a las pilas; quien iba en camino, al llegar, no la encuentra y lo devuelve él.
func cancel(id: int) -> Dictionary:
	var s := get_site(id)
	if s.is_empty() or s.estado == "lista": return {}
	var back: Dictionary = s.llego.duplicate()
	sites.erase(s)
	_incoming.erase(id)
	_builders.erase(id)
	_blocked.erase(id)
	for who in _haulers.keys():
		if _haulers[who][0] == id: _haulers.erase(who)
	for who in _building.keys():
		if _building[who] == id: _building.erase(who)
	removed.emit(id)
	return back

## No se llega (encerrada, del otro lado del agua): se deja de lado hasta `until` (horas de
## juego). Devuelve true la primera vez (para avisar una sola vez).
func mark_unreachable(id: int, until: float) -> bool:
	var first: bool = not _blocked.has(id)
	_blocked[id] = until
	return first

func blocked(id: int, now: float) -> bool:
	if not _blocked.has(id): return false
	if now >= float(_blocked[id]):
		_blocked.erase(id)
		return false
	return true

## Cuánto le falta de `kind` contando lo que ya viene en camino.
func missing(id: int, kind: String) -> int:
	var s := get_site(id)
	if s.is_empty() or s.estado != "obra": return 0
	var want: int = int(BUILDINGS[s.tipo].pide.get(kind, 0))
	return want - int(s.llego.get(kind, 0)) - int(_incoming.get(id, {}).get(kind, 0))

## ¿Tiene todo lo que pide? (ya se puede levantar)
func supplied(id: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or s.estado != "obra": return false
	for k in BUILDINGS[s.tipo].pide:
		if int(s.llego.get(k, 0)) < int(BUILDINGS[s.tipo].pide[k]): return false
	return true

## El viaje de material que toca: [obra, kind] de una obra a la que le falte algo que hay libre
## en las pilas (`available`: kind → libres); las de prioridad alta primero, después la más
## cerca de `from`. Las que no se alcanzan (`now`: horas de juego) quedan de lado. [] si no hay.
func next_haul(from: Vector3, available: Dictionary, now: float = 0.0) -> Array:
	var best: Array = []
	var best_d := INF
	for s in sites:
		if s.estado != "obra" or blocked(s.id, now): continue
		for k in BUILDINGS[s.tipo].pide:
			if missing(s.id, k) <= 0 or int(available.get(k, 0)) <= 0: continue
			var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
			if d < best_d:
				best_d = d
				best = [s.id, k]
	return best

func reserve_haul(id: int, kind: String, who: int) -> bool:
	release(who)
	if missing(id, kind) <= 0: return false
	if not _incoming.has(id): _incoming[id] = {}
	_incoming[id][kind] = int(_incoming[id].get(kind, 0)) + 1
	_haulers[who] = [id, kind]
	return true

## Llega el material a la obra. false si ya no lo necesitaba (se canceló, se completó).
func deliver(id: int, kind: String, n: int, who: int) -> bool:
	var had: Array = _haulers.get(who, [])
	release(who)
	var s := get_site(id)
	if s.is_empty() or s.estado != "obra": return false
	var want: int = int(BUILDINGS[s.tipo].pide.get(kind, 0))
	if int(s.llego.get(kind, 0)) + n > want and not (had.size() == 2 and had[0] == id): return false
	s.llego[kind] = mini(int(s.llego.get(kind, 0)) + n, want)
	changed.emit(id)
	return true

## La obra lista para levantar que toca (prioridad alta primero, después la más cerca), con
## lugar para otro constructor (-1 si ninguna).
func next_build(from: Vector3, now: float = 0.0) -> int:
	var best := -1
	var best_d := INF
	for s in sites:
		if not supplied(s.id) or blocked(s.id, now): continue
		if _builders.get(s.id, {}).size() >= int(BUILDINGS[s.tipo].constructores): continue
		var d: float = from.distance_squared_to(s.pos) - float(s.get("prioridad", 0)) * 1.0e8
		if d < best_d:
			best_d = d
			best = s.id
	return best

func reserve_build(id: int, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if s.is_empty() or not supplied(id): return false
	if not _builders.has(id): _builders[id] = {}
	if _builders[id].size() >= int(BUILDINGS[s.tipo].constructores): return false
	_builders[id][who] = true
	_building[who] = id
	return true

## `who` trabajó `seconds` en la obra. Devuelve true si con eso quedó terminada.
func work(id: int, seconds: float, who: int) -> bool:
	release(who)
	var s := get_site(id)
	if s.is_empty() or not supplied(id): return false
	s.trabajo = minf(float(s.trabajo) + seconds, float(BUILDINGS[s.tipo].trabajo))
	var done: bool = s.trabajo >= float(BUILDINGS[s.tipo].trabajo) - 0.001
	if done:   # primero el estado y después el aviso: quien escucha ve la obra ya lista
		s.estado = "lista"
		_builders.erase(id)
	changed.emit(id)
	if done: finished.emit(id)
	return done

## Qué tan avanzada está (0 … 1).
func progress(id: int) -> float:
	var s := get_site(id)
	if s.is_empty(): return 0.0
	return clampf(float(s.trabajo) / float(BUILDINGS[s.tipo].trabajo), 0.0, 1.0)

func release(who: int) -> void:
	if _haulers.has(who):
		var h: Array = _haulers[who]
		_haulers.erase(who)
		var inc: Dictionary = _incoming.get(h[0], {})
		inc[h[1]] = maxi(int(inc.get(h[1], 0)) - 1, 0)
	if _building.has(who):
		var id: int = _building[who]
		_building.erase(who)
		if _builders.has(id): _builders[id].erase(who)

## Dónde se para quien lleva o construye: al borde, del lado de donde viene.
func stand_point(id: int, from: Vector3) -> Vector3:
	var s := get_site(id)
	var c: Vector3 = s.pos
	var d := Vector3(from.x - c.x, 0.0, from.z - c.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.BACK
	return c + d * (float(BUILDINGS[s.tipo].radio) + REACH)

## Las pilas que agrega un edificio terminado: [[kind, xf, uso]] (el uso, adelante de cada pila).
static func yard_piles(s: Dictionary) -> Array:
	var out: Array = []
	var b := Basis(Vector3.UP, float(s.yaw))
	for e in BUILDINGS[s.tipo].get("pilas", []):
		var local: Vector3 = e[1]
		var c: Vector3 = s.pos + b * local
		var use: Vector3 = s.pos + b * (local + Vector3(0.0, 0.0, 1.7))
		out.append([e[0], Transform3D(b, c), use])
	return out

## La cerca de un edificio terminado, en círculos para recortarla de la malla: atrás y a los
## costados (el frente queda abierto para entrar a las pilas).
static func fence_obstacles(s: Dictionary) -> Array:
	var info: Dictionary = BUILDINGS[s.tipo]
	if info.has("solido"):   # una casa: su planta, girada como el edificio (NavBuilder.shape_of, "caja")
		var hx: float = float(info.solido[0]) * 0.5 + SOLID_PAD
		var hz: float = float(info.solido[1]) * 0.5 + SOLID_PAD
		return [[s.pos, Vector2(hx, hz).length(), s.pos, hx, hz, float(s.yaw), "caja"]]
	if not info.has("ancho"): return [[s.pos, float(info.radio)]]
	var b := Basis(Vector3.UP, float(s.yaw))
	var w: float = info.ancho * 0.5
	var d: float = info.fondo * 0.5
	var pts: Array = []
	var x := -w
	while x <= w + 0.01:
		pts.append(Vector3(x, 0.0, -d))
		x += 0.9
	var z := -d + 0.9
	while z <= d + 0.01:
		pts.append(Vector3(-w, 0.0, z))
		pts.append(Vector3(w, 0.0, z))
		z += 0.9
	var gap: float = info.get("abierto", 0.0) * 0.5   # el frente, con el hueco del medio para entrar
	x = -w + 0.9
	while x <= w - 0.9 + 0.01:
		if absf(x) > gap + 0.45: pts.append(Vector3(x, 0.0, d))
		x += 0.9
	return pts.map(func(q): return [s.pos + b * q, 0.45])   # como un tronco: con menos de una celda (0,5 m) la malla no lo recorta

## Cuántos trabajan ahora en la obra (para el panel).
func builders_of(id: int) -> int:
	return _builders.get(id, {}).size()

## Cuánto viene en camino de `kind` (para el panel).
func incoming(id: int, kind: String) -> int:
	return int(_incoming.get(id, {}).get(kind, 0))

## Dónde se duerme en una casa terminada: la puerta (adelante, +Z del modelo).
static func door_of(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(0.0, 0.0, float(BUILDINGS[s.tipo].radio) + 0.7)

## Lo que quedó entregado en las obras (para la conservación).
func delivered(kind: String) -> int:
	var n := 0
	for s in sites: n += int(s.llego.get(kind, 0))
	return n

# ── Guardar y cargar (sección "obras") ──────────────────────────────────────

func save_state() -> Dictionary:
	return {"siguiente": next_id, "obras": sites.map(func(s): return {"id": s.id, "tipo": s.tipo, "pos": [s.pos.x, s.pos.y, s.pos.z],
		"giro": s.yaw, "llego": s.llego.duplicate(), "trabajo": s.trabajo, "estado": s.estado, "prioridad": s.get("prioridad", 0),
		"cupo": s.get("cupo", 0), "auto": s.get("auto", true), "zona": ([s.zona_c.x, s.zona_c.y, s.zona_c.z] if s.has("zona_c") else null)})}

func load_state(d: Dictionary) -> void:
	sites.clear()
	_incoming.clear()
	_haulers.clear()
	_builders.clear()
	_building.clear()
	_blocked.clear()
	next_id = maxi(SaveGame.whole(d, "siguiente", 1), 1)
	for sd in d.get("obras", []):
		if not sd is Dictionary or not BUILDINGS.has(SaveGame.text(sd, "tipo")): continue
		var p = sd.get("pos")
		if not (p is Array and p.size() == 3): continue
		var tipo := SaveGame.text(sd, "tipo")
		var llego := {}
		var l = sd.get("llego", {})
		if l is Dictionary:
			for k in l:
				if BUILDINGS[tipo].pide.has(k): llego[k] = clampi(int(l[k]), 0, int(BUILDINGS[tipo].pide[k]))
		var id := SaveGame.whole(sd, "id", next_id)
		sites.append({"id": id, "tipo": tipo, "pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "yaw": SaveGame.num(sd, "giro"),
			"llego": llego, "trabajo": clampf(SaveGame.num(sd, "trabajo"), 0.0, float(BUILDINGS[tipo].trabajo)),
			"estado": "lista" if SaveGame.text(sd, "estado") == "lista" else "obra", "prioridad": clampi(SaveGame.whole(sd, "prioridad", 0), 0, 1),
			"cupo": clampi(SaveGame.whole(sd, "cupo", 0), 0, int(BUILDINGS[tipo].get("puestos", 0))), "auto": sd.get("auto", true) != false})
		var zc = sd.get("zona")
		if zc is Array and zc.size() == 3 and BUILDINGS[tipo].has("zona"): sites[sites.size() - 1]["zona_c"] = Vector3(float(zc[0]), float(zc[1]), float(zc[2]))
		next_id = maxi(next_id, id + 1)
	for s in sites: changed.emit(s.id)
