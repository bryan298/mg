class_name Harvest
extends RefCounted
## Lo que se puede cosechar (paso 9.1 de docs/ALDEANOS.md, 5.2; datos con su guardado, sección
## "cosecha"): los árboles, las rocas grandes y las matas de bayas del reparto de la vegetación.
## Como la herramienta Cosechar de Farthest Frontier: el jugador MARCA (HarvestTool) y los
## peones libres van (Decider "cosechar"), trabajan y se llevan lo que da.
##   - Árboles y rocas desaparecen al cosecharlos (VegetationView.hide_instance).
##   - La mata de bayas queda: vuelve a dar a los BERRY_REGROW_DAYS días (BERRY_TENDED_DAYS si la juntó la recolectora).
##   - Lo marcado se RESERVA al decidir ir (nadie va a lo de otro); interrumpido, se suelta.
## Cada cosa tiene un id estable: su orden en el reparto (que sale de la semilla), así lo
## guardado vale al cargar la misma isla.

signal changed(id: int)            ## se marcó, se desmarcó o se cosechó (para los íconos y el dibujo)
signal regrown(id: int)            ## un retoño volvió a ser árbol (replantar): se dibuja entero y vuelve a la malla

const TREES := ["pine", "oak", "birch"]
const ROCKS := ["roca_a", "roca_b", "roca_c", "piedra_grande"]
const BERRIES := "mata_bayas"
const REACH: float = 0.75          ## a cuánto del borde se para a trabajar (árboles y matas)
## A cuánto del borde de una roca se para: el pico (0,8 m desde el puño) llega a la piedra. Es
## más que ROCK_PAD, lo que la navegación deja alrededor, así el lugar siempre es caminable.
const ROCK_REACH: float = 0.55
const ROCK_PAD: float = 0.3

## [{tipo: "arbol"|"roca"|"bayas", kind: String (del reparto), idx: int, pos: Vector3, r: float}]
## y las rocas con su huella (la forma del modelo, no un círculo): c (el centro, Vector3), hx y
## hz (los medios anchos ya escalados) y yaw (el giro del modelo).
var nodes: Array = []
var marked := {}                   ## id → true
var gone := {}                     ## id → true: talado o picado
## El día (con su hora) en que se taló cada árbol (12-dic, Clearings: lo talado vuelve a ser pradera con el tiempo; solo
## se ve). Una partida de antes no lo tiene: sus talados cargan como del primer día (ya sanaron).
var felled := {}
const FELLED_OLD: float = 1.0
var picked := {}                   ## id → día en que la mata vuelve a dar
var rested := {}                   ## id → hora de juego hasta la que el lugar de pesca descansa (11b)
var fish := {}                     ## id → [peces, hora de juego] del lugar de pesca pescado (10-dic; sin entrada: lleno)
var covered := {}                  ## id → true: un lugar de pesca que tapa una obra (no se guarda: sale de las obras)
var _first_fish := -1               ## el primer lugar de pesca (están todos al final)
var _held := {}                    ## id → persona que va
var _by_person := {}               ## persona → id
var _blocked := {}                 ## id → hora de juego hasta la que no se llega (no se guarda)
## Los retoños (replantar, como el guardabosques de Farthest Frontier): id de un árbol talado → el
## día en que vuelve a ser un árbol para talar. Mientras crece sigue en `gone` (no se tala ni se
## camina distinto: un retoño no tapa el paso) y se dibuja chiquito (sapling_scale).
var sprouts := {}

## Cuántos días tarda un retoño en ser árbol: medio año (el año son 4 × 7 días, GameClock).
const SPROUT_GROW_DAYS: int = 14
## El retoño recién plantado y el que está por crecer, en escala del modelo del árbol.
const SPROUT_SCALE_MIN: float = 0.12
const SPROUT_SCALE_MAX: float = 0.55

## Qué tipo de cosecha es una pieza del reparto ("" si no se cosecha).
static func type_of(kind: String) -> String:
	for t in TREES:
		if kind.begins_with(t): return "arbol"
	if kind in ROCKS: return "roca"
	if kind == BERRIES: return "bayas"
	return ""

## Los lugares de pesca (paso 11b, ShorePlanner.fishing_spots): se agregan AL FINAL, después de
## lo del reparto, para que los ids de lo talado de las partidas guardadas no se corran. Cada uno
## con `mira` (el agua a la que mira el que pesca) y `agua` (mar o lago).
func add_fishing(spots: Array) -> void:
	if _first_fish < 0: _first_fish = nodes.size()
	for k in spots.size():
		var s: Dictionary = spots[k]
		nodes.append({"tipo": "pesca", "kind": "pesca", "idx": k, "pos": s.pos, "r": 0.2, "mira": s.mira, "agua": s.agua})

## El lugar de pesca de LAGO más cerca de `pos`, a menos de `radius` (−1 si no hay): donde se para el que revisa una
## nasa (10-dic, Traps) y lo que pide para ponerla.
func lake_spot_near(pos: Vector3, radius: float) -> int:
	var best := -1
	var bd := radius
	for i in range(maxi(_first_fish, 0), nodes.size()):
		var n: Dictionary = nodes[i]
		if String(n.get("tipo", "")) != "pesca" or String(n.get("agua", "mar")) != "lago": continue
		var d := Vector2(float(n.pos.x) - pos.x, float(n.pos.z) - pos.z).length()
		if d <= bd:
			bd = d
			best = i
	return best

## Dónde va el medallón de algo (sobre el agua, el de un lugar de pesca).
func mark_pos(id: int) -> Vector3:
	return nodes[id].get("mira", nodes[id].pos)

## Los lugares de pesca que tapan las obras (cada una, su centro y su radio): se rehace entero
## cuando se pone o se cancela una obra, y al cargar.
func cover_with(circles: Array) -> void:
	covered.clear()
	if _first_fish < 0: return
	for id in range(_first_fish, nodes.size()):   # solo la pesca, que está al final (se llama al poner cada obra)
		var p: Vector3 = nodes[id].pos
		for c in circles:
			var at: Vector3 = c[0]
			if Vector2(p.x - at.x, p.z - at.z).length() < float(c[1]):
				covered[id] = true
				break

## Por qué un oficio no tiene nada para hacer en su zona ("" si tiene): "ocupado" (los demás ya
## están en lo que queda), "descansa" (los peces se espantaron), "agotado" (se pescó de más: 10-dic), "lejos" (no se llega), "helado"
## (el lago, en invierno) o "nada".
func why_none(center: Vector3, radius: float, tipo: String, day: int, now: float) -> String:
	var why := {}
	for id in nodes.size():
		var n: Dictionary = nodes[id]
		if n.tipo != tipo or gone.has(id) or covered.has(id): continue
		if Vector2(n.pos.x - center.x, n.pos.z - center.z).length() > radius: continue
		if tipo == "pesca" and n.get("agua", "mar") == "lago" and GameClock.season_of(day) == 3: why["helado"] = true
		elif tipo == "pesca" and now >= 0.0 and fish_left(id, now) < 1.0: why["agotado"] = true
		elif now >= 0.0 and rested.has(id) and now < float(rested[id]): why["descansa"] = true
		elif blocked(id, now): why["lejos"] = true
		elif _held.has(id): why["ocupado"] = true
		elif ready(id, day, now): return ""
	for k in ["ocupado", "descansa", "agotado", "lejos", "helado"]:
		if why.has(k): return k
	return "nada"

## Arma la lista desde el reparto de la vegetación (VegetationPlanner.plan). `footprints`:
## la huella de cada modelo de roca a escala 1 (VegetationView.footprints); sin ella, un
## círculo como antes.
func build(plan: Dictionary, footprints: Dictionary = {}) -> void:
	nodes.clear()
	_first_fish = -1
	marked.clear()
	gone.clear()
	sprouts.clear()
	picked.clear()
	rested.clear()
	fish.clear()
	_held.clear()
	_by_person.clear()
	var kinds: Array = plan.keys()
	kinds.sort()
	for kind in kinds:
		var tp := type_of(String(kind))
		if tp == "": continue
		var list: Array = plan[kind]
		for i in list.size():
			var xf: Transform3D = list[i]
			var r := 0.45 if tp == "arbol" else (1.1 * xf.basis.get_scale().x if tp == "roca" else 0.4)
			var node := {"tipo": tp, "kind": String(kind), "idx": i, "pos": xf.origin, "r": r}
			if tp == "roca" and footprints.has(kind): node.merge(rock_shape(xf, footprints[kind]), true)
			nodes.append(node)

## La huella de una roca en el mundo (puro): el centro, los medios anchos y el giro, y el radio
## del círculo que la contiene (para lo que no necesita la forma: la obra, el ícono).
static func rock_shape(xf: Transform3D, fp: Array) -> Dictionary:
	var s: float = xf.basis.get_scale().x
	var c: Vector3 = xf * Vector3(float(fp[0]), 0.0, float(fp[1]))
	var bx := xf.basis.x
	var hx: float = float(fp[2]) * s
	var hz: float = float(fp[3]) * s
	c.y = xf.origin.y
	var off := Vector2(c.x - xf.origin.x, c.z - xf.origin.z).length()
	return {"c": c, "hx": hx, "hz": hz, "yaw": atan2(-bx.z, bx.x), "r": off + maxf(hx, hz)}

## Distancia del centro de la huella a su borde, en la dirección `dir` (puro): una elipse con
## los medios anchos de la roca. Sin huella, el radio.
static func edge(node: Dictionary, dir: Vector3) -> float:
	if not node.has("hx"): return float(node.r)
	var l := Basis(Vector3.UP, -float(node.yaw)) * Vector3(dir.x, 0.0, dir.z)
	var v := Vector2(l.x, l.z)
	if v.length() < 0.0001: return minf(node.hx, node.hz)
	v = v.normalized()
	return 1.0 / sqrt(pow(v.x / float(node.hx), 2.0) + pow(v.y / float(node.hz), 2.0))

## ¿Se puede cosechar hoy? (no se taló; la mata, si ya volvió a dar y no es invierno: las bayas
## son de estación, como en Farthest Frontier)
func ready(id: int, day: int, now: float = -1.0) -> bool:
	if id < 0 or id >= nodes.size() or gone.has(id): return false
	if nodes[id].tipo == "bayas" and GameClock.season_of(day) == 3: return false
	if nodes[id].tipo == "pesca":
		if covered.has(id): return false   # tapado por una obra
		if nodes[id].get("agua", "mar") == "lago" and GameClock.season_of(day) == 3: return false   # el lago, helado en invierno (el mar no)
	if now >= 0.0 and rested.has(id) and now < float(rested[id]): return false   # el lugar de pesca descansa
	if now >= 0.0 and nodes[id].tipo == "pesca" and fish_left(id, now) < 1.0: return false   # se pescó de más: vuelven de a poco (10-dic)
	return not picked.has(id) or day >= int(picked[id])

## Los peces que le quedan a un lugar de pesca a la hora `now` (puro con el estado; 10-dic): los de la última pesca más lo
## que se repuso desde entonces (FISH_REGEN_DAY por día, hasta FISH_STOCK). Se cuenta al preguntar, no con un reloj:
## sale lo mismo a cualquier velocidad. `now` < 0: lo de la última pesca, sin reponer.
func fish_left(id: int, now: float) -> float:
	if not fish.has(id): return PeopleBalance.FISH_STOCK
	var f: Array = fish[id]
	var grown := maxf(now - float(f[1]), 0.0) / 24.0 * PeopleBalance.FISH_REGEN_DAY if now >= 0.0 else 0.0
	return minf(float(f[0]) + grown, PeopleBalance.FISH_STOCK)

## Marca (o desmarca) estas cosas. Devuelve cuántas cambiaron.
func mark(ids: Array, on: bool) -> int:
	var n := 0
	for id in ids:
		if id < 0 or id >= nodes.size() or gone.has(id) or nodes[id].tipo == "pesca": continue   # la pesca es del pescador
		if on and not marked.has(id):
			marked[id] = true
			n += 1
			changed.emit(id)
		elif not on and marked.has(id):
			marked.erase(id)
			_drop_hold(id)
			n += 1
			changed.emit(id)
	return n

## Lo que quedó de lado vuelve a probarse (fase 3 de Gemini, 8-dic): cambió lo que tapa el paso (un portón, una obra
## demolida) y la malla ya está al día.
func clear_unreachable() -> void:
	_blocked.clear()

## No se llega (del otro lado del agua, encerrado): se deja de lado hasta `until` (horas de
## juego). true la primera vez (para avisar una sola vez).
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

## De `ids`, lo marcado más cerca de `from` que nadie reservó y se puede cosechar hoy (-1 si nada): lo que
## tapa a una casa, para los que ayudan a levantarlas (6-dic). `skip(pos)`, como nearest_free.
func nearest_among(ids: Array, from: Vector3, day: int, now: float = 0.0, skip: Callable = Callable()) -> int:
	var best := -1
	var best_d := INF
	for raw in ids:
		var id := int(raw)
		if not marked.has(id) or _held.has(id) or not ready(id, day) or blocked(id, now): continue
		var d: float = from.distance_squared_to(nodes[id].pos)
		if d < best_d:
			if skip.is_valid() and bool(skip.call(nodes[id].pos)): continue
			best_d = d
			best = id
	return best

## Lo marcado más cerca de `from` que nadie reservó y se puede cosechar hoy (-1 si nada).
func nearest_free(from: Vector3, day: int, now: float = 0.0, skip: Callable = Callable()) -> int:
	var best := -1
	var best_d := INF
	for id in marked:
		if _held.has(id) or not ready(id, day) or blocked(id, now): continue
		var d: float = from.distance_squared_to(nodes[id].pos)
		if d < best_d:
			if skip.is_valid() and bool(skip.call(nodes[id].pos)): continue   # en peligro (12c-2), como nearest_in
			best_d = d
			best = id
	return best

## Lo más cerca de `from` de un tipo, adentro de la zona de un oficio (centro y radio), que
## nadie reservó y se puede cosechar hoy (paso 9.3: el leñador tala lo de su zona aunque no esté
## marcado, como en Farthest Frontier; no sale de ahí). -1 si no queda nada. `skip(pos)`: lo que no
## sirve aunque esté (12c-2: en el territorio de los lobos o el revolcadero del jabalí); se pregunta
## solo por el que va ganando, así cuesta poco.
func nearest_in(center: Vector3, radius: float, tipo: String, from: Vector3, day: int, now: float = 0.0, skip: Callable = Callable()) -> int:
	var best := -1
	var best_d := INF
	var r2 := radius * radius
	for id in nodes.size():
		var n: Dictionary = nodes[id]
		if n.tipo != tipo: continue
		var c: Vector3 = n.pos
		if absf(c.x - center.x) > radius or absf(c.z - center.z) > radius: continue
		if Vector2(c.x - center.x, c.z - center.z).length_squared() > r2: continue
		if _held.has(id) or not ready(id, day, now) or blocked(id, now): continue
		var d: float = from.distance_squared_to(c)
		if d < best_d:
			if skip.is_valid() and bool(skip.call(c)): continue
			best_d = d
			best = id
	return best

## Lo que hay para hacer hoy en una zona (los ids): lo que el oficio va a juntar (las hachitas
## sobre los árboles de la zona, como en la referencia).
## `now` (horas de juego): con ella, lo que descansa o se pescó de más no cuenta (la ficha del pescador, H16-08).
func ids_in(center: Vector3, radius: float, tipo: String, day: int, now: float = -1.0) -> Array:
	var out: Array = []
	for id in nodes.size():
		var node: Dictionary = nodes[id]
		if node.tipo != tipo: continue
		if absf(node.pos.x - center.x) > radius or absf(node.pos.z - center.z) > radius: continue
		if ready(id, day, now) and Vector2(node.pos.x - center.x, node.pos.z - center.z).length() <= radius: out.append(id)
	return out

## Cuánto queda para hacer hoy en una zona (para el panel: "quedan 14 árboles").
func left_in(center: Vector3, radius: float, tipo: String, day: int, now: float = -1.0) -> int:
	var n := 0
	for id in nodes.size():
		var node: Dictionary = nodes[id]
		if node.tipo != tipo or not ready(id, day, now): continue
		if Vector2(node.pos.x - center.x, node.pos.z - center.z).length() <= radius: n += 1
	return n

## ¿Se acabó lo de ese tipo en la zona? (paso 11: el aviso de la zona agotada) Solo cuenta lo que no
## vuelve: un árbol talado; una mata recogida o un pez espantado vuelven, no la agotan.
func exhausted(center: Vector3, radius: float, tipo: String) -> bool:
	for id in nodes.size():
		var node: Dictionary = nodes[id]
		if node.tipo != tipo or (gone.has(id) and not sprouts.has(id)) or covered.has(id): continue   # un retoño vuelve: no la agota
		if Vector2(node.pos.x - center.x, node.pos.z - center.z).length() <= radius: return false
	return true

## ¿Hay algo marcado para hacer hoy?
func has_work(day: int, now: float = 0.0) -> bool:
	for id in marked:
		if not _held.has(id) and ready(id, day) and not blocked(id, now): return true
	return false

## `job`: lo reserva un oficio (no hace falta que esté marcado: es de su zona).
func reserve(id: int, who: int, job: bool = false) -> bool:
	release(who)
	if id < 0 or id >= nodes.size() or _held.has(id) or (not job and not marked.has(id)): return false
	_held[id] = who
	_by_person[who] = id
	return true

func release(who: int) -> void:
	if not _by_person.has(who): return
	_held.erase(_by_person[who])
	_by_person.erase(who)

func reserved_by(who: int) -> int:
	return _by_person.get(who, -1)

func _drop_hold(id: int) -> void:
	if _held.has(id):
		_by_person.erase(_held[id])
		_held.erase(id)

## `who` termina de trabajar `id`: lo cosecha. Devuelve {da, n} (lo que da) o {} si ya no se
## podía (otro llegó antes, se desmarcó, la mata no volvió a dar).
func take(id: int, who: int, day: int, job: bool = false, now: float = -1.0) -> Dictionary:
	if not ready(id, day, now) or (not job and not marked.has(id)): return {}
	if _held.has(id) and _held[id] != who: return {}
	release(who)
	_drop_hold(id)
	marked.erase(id)
	var tp: String = nodes[id].tipo
	if tp == "bayas": picked[id] = day + (PeopleBalance.BERRY_TENDED_DAYS if job else PeopleBalance.BERRY_REGROW_DAYS)   # la recolectora la cuida: vuelve antes (7-dic)
	elif tp == "pesca": rested[id] = maxf(now, 0.0) + PeopleBalance.FISH_REST_H   # el lugar queda; descansa unas horas
	else:
		gone[id] = true
		if tp == "arbol": felled[id] = now / 24.0 if now >= 0.0 else float(day)
	changed.emit(id)
	var h: Dictionary = PeopleBalance.HARVEST[tp]
	if tp == "pesca":   # en invierno, un tercio (9-dic); y lo que da se lo saca al lugar (10-dic): no más de lo que le queda
		var at := maxf(now, 0.0)
		var left := fish_left(id, at)
		var got := mini(PeopleBalance.FISH_WINTER_N if GameClock.season_of(day) == 3 else int(h.n), int(floor(left + 0.0001)))
		fish[id] = [left - float(got), at]
		return {"da": h.da, "n": got}
	return {"da": h.da, "n": int(h.n)}

## Dónde se para a trabajar: al borde, del lado de donde viene (en una roca, al borde de SU
## forma: antes era un círculo de 1,1 × escala y quedaba a casi 2 m de la piedra, picando el aire).
func stand_point(id: int, from: Vector3) -> Vector3:
	var node: Dictionary = nodes[id]
	if node.tipo == "pesca": return node.pos   # el lugar de pesca ya es donde se para, en la orilla
	var c: Vector3 = node.get("c", node.pos)
	var d := Vector3(from.x - c.x, 0.0, from.z - c.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.BACK
	if node.has("hx"): return c + d * (edge(node, d) + ROCK_REACH)
	return c + d * (float(node.r) + REACH)

## Las que están dentro de un rectángulo de la pantalla (para la herramienta). `project`:
## Vector3 → Vector2 (o Vector2.INF si no se ve).
func in_rect(rect: Rect2, project: Callable) -> Array:
	var out: Array = []
	for id in nodes.size():
		if gone.has(id) or nodes[id].tipo == "pesca": continue   # la pesca no se marca: es del pescador
		var sp: Vector2 = project.call(nodes[id].pos)
		if sp != Vector2.INF and rect.has_point(sp): out.append(id)
	return out

# ── Guardar y cargar (sección "cosecha") ────────────────────────────────────

func save_state() -> Dictionary:
	var pk := {}
	for id in picked: pk[str(id)] = picked[id]
	var rs := {}
	for id in rested: rs[str(id)] = snappedf(float(rested[id]), 0.01)
	var sp := {}
	for id in sprouts: sp[str(id)] = int(sprouts[id])
	var fs := {}   # los peces de cada lugar pescado (10-dic): [peces, hora]
	for id in fish: fs[str(id)] = [snappedf(float(fish[id][0]), 0.001), snappedf(float(fish[id][1]), 0.001)]
	var fl := {}   # el día en que se taló cada árbol (12-dic, Clearings)
	for id in felled: fl[str(id)] = snappedf(float(felled[id]), 0.01)
	return {"marcadas": marked.keys(), "cosechadas": gone.keys(), "matas": pk, "pesca": rs, "retonos": sp, "peces": fs, "taladas": fl}

func load_state(d: Dictionary) -> void:
	marked.clear()
	gone.clear()
	felled.clear()
	sprouts.clear()
	picked.clear()
	rested.clear()
	fish.clear()
	_held.clear()
	_by_person.clear()
	for id in d.get("cosechadas", []):
		var i := int(id)
		if i >= 0 and i < nodes.size(): gone[i] = true
	var fl = d.get("taladas", {})   # cuándo se taló cada árbol; los de una partida de antes, del primer día (ya sanaron)
	for i in gone:
		if nodes[i].tipo != "arbol": continue
		felled[i] = SaveGame.num(fl, str(i), FELLED_OLD) if fl is Dictionary else FELLED_OLD
	for id in d.get("marcadas", []):
		var i := int(id)
		if i >= 0 and i < nodes.size() and not gone.has(i): marked[i] = true
	var pk = d.get("matas", {})
	if pk is Dictionary:
		for k in pk:
			var i := int(k)
			if i >= 0 and i < nodes.size(): picked[i] = int(pk[k])
	var rs = d.get("pesca", {})
	if rs is Dictionary:
		for k in rs:
			var i := int(k)
			if i >= 0 and i < nodes.size() and nodes[i].tipo == "pesca": rested[i] = float(rs[k])
	var fs = d.get("peces", {})   # los peces de cada lugar pescado (10-dic); las partidas de antes no lo tienen: todos llenos
	if fs is Dictionary:
		for k in fs:
			var i := int(k)
			var v = fs[k]
			if i >= 0 and i < nodes.size() and nodes[i].tipo == "pesca" and v is Array and v.size() == 2: fish[i] = [clampf(float(v[0]), 0.0, PeopleBalance.FISH_STOCK), float(v[1])]
	var sp = d.get("retonos", {})   # los retoños (replantar) y el día en que crecen
	if sp is Dictionary:
		for k in sp:
			var i := int(k)
			if i >= 0 and i < nodes.size() and gone.has(i) and nodes[i].tipo == "arbol": sprouts[i] = int(sp[k])
	for i in nodes.size():
		if gone.has(i) or marked.has(i): changed.emit(i)

# ── Replantar (como el guardabosques de Farthest Frontier) ───────────────────────────────────

## Dónde planta un retoño el de esa zona (puro con el estado): el lugar talado más cerca de `from`
## dentro del círculo, que no tenga ya un retoño, ni lo tape una obra, ni vaya otro. -1 si no hay.
## `exclude`: ids que no se replantan (lo talado para levantar una obra: su planta).
## `now` >= 0: lo que no se alcanzó hace poco (mark_unreachable) queda de lado, como en nearest_free.
func replant_spot(center: Vector3, radius: float, from: Vector3, skip: Callable = Callable(), exclude: Dictionary = {}, now: float = -1.0) -> int:
	var cands: Array = []   # [distancia², id] de lo que pasa lo barato
	for raw in gone:
		var id := int(raw)
		var n: Dictionary = nodes[id]
		if n.tipo != "arbol" or sprouts.has(id) or covered.has(id) or _held.has(id) or exclude.has(id): continue
		if Vector2(n.pos.x - center.x, n.pos.z - center.z).length() > radius: continue
		if now >= 0.0 and blocked(id, now): continue
		cands.append([from.distance_squared_to(n.pos), id])
	# Del más cerca al más lejos, y lo caro (los lobos, las obras, los caminos, los campos) solo hasta el primero
	# que sirve: el revisor del 6-dic midió 10 ms por decisión con 299 talados mirándolo en todos (1,3 ms
	# mirándolo solo en los que mejoraban), y cada plantada vuelve a decidir
	cands.sort_custom(func(a, b): return a[0] < b[0])
	for c in cands:
		if skip.is_valid() and skip.call(nodes[int(c[1])].pos): continue
		return int(c[1])
	return -1

## Planta un retoño en un lugar talado: crece en SPROUT_GROW_DAYS días. `who` suelta lo que tenía
## reservado. false si ya no se podía (no estaba talado, ya tenía un retoño, no es un árbol).
func plant(id: int, day: int, who: int = -1) -> bool:
	if who >= 0: release(who)
	_drop_hold(id)
	if id < 0 or id >= nodes.size() or not gone.has(id) or sprouts.has(id) or nodes[id].tipo != "arbol": return false
	sprouts[id] = day + SPROUT_GROW_DAYS
	changed.emit(id)
	return true

## Arranca un retoño (se levantó una obra, un camino o un campo encima): el lugar queda talado.
func uproot(id: int) -> void:
	if not sprouts.has(id): return
	sprouts.erase(id)
	changed.emit(id)

## ¿Ya creció? (puro) El día en que le toca, vuelve a ser árbol.
static func sprout_grown(ready_day: int, day: int) -> bool:
	return day >= ready_day

## El tamaño del retoño ese día (puro): de SPROUT_SCALE_MIN recién plantado a SPROUT_SCALE_MAX el
## día antes de crecer; 1 cuando ya es árbol.
static func sapling_scale(ready_day: int, day: int) -> float:
	if sprout_grown(ready_day, day): return 1.0
	var t := clampf(1.0 - float(ready_day - day) / float(SPROUT_GROW_DAYS), 0.0, 1.0)
	return lerpf(SPROUT_SCALE_MIN, SPROUT_SCALE_MAX, t)

## Pasa el día: los retoños que llegaron a su día vuelven a ser árboles para talar (salen de `gone`;
## el que escucha `changed` lo vuelve a dibujar entero y le devuelve el obstáculo a la malla).
## Devuelve los ids que crecieron.
func grow(day: int) -> Array:
	var out: Array = []
	for raw in sprouts.keys():
		var id := int(raw)
		if not sprout_grown(int(sprouts[id]), day): continue
		sprouts.erase(id)
		gone.erase(id)
		felled.erase(id)   # volvió a ser árbol: su suelo vuelve a ser de bosque (Clearings)
		out.append(id)
		regrown.emit(id)
		changed.emit(id)
	return out

## Cuántos retoños hay en una zona (para el panel).
func sprouts_in(center: Vector3, radius: float) -> int:
	var n := 0
	for raw in sprouts:
		var p: Vector3 = nodes[int(raw)].pos
		if Vector2(p.x - center.x, p.z - center.z).length() <= radius: n += 1
	return n
