class_name Oxen
extends RefCounted
## Los bueyes (paso 10·3, como Manor Lords; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.13 y
## 5.17; referencia docs/referencias/fase10/logistica_1_bueyes.jpg). Del naufragio se salvan dos,
## atados a una estaca al lado del campamento; cuando se termina un corral (dos lugares) se mudan ahí.
## Quietos, pastan, se echan y miran (no comen de las pilas: el campo les alcanza).
##
## Arrastrar con su guía (6b): el corral tiene un puesto de boyero por buey. Cuando una obra necesita
## DRAG_MIN o más troncos o piedras, el boyero va al corral, le pone el yugo, lo lleva a la pila,
## carga la rastra (hasta DRAG_LOAD), la arrastra hasta la obra, descarga y lo devuelve. Mientras haya
## un buey y un boyero libres para una obra así, los peones no la llevan a mano (`hold`): si no, los
## peones, que deciden más seguido, se llevaban todo de a uno y el buey nunca salía.
##
## Lo que vive acá: cada buey (nombre, dónde vive, dónde está) y la estaca. Se guarda en "bueyes".
## Quién lleva a cada buey no se guarda: lo guarda la persona (`Person.ox`) y PeopleSim lo vuelve a
## anotar al cargar, como las carretillas.

const START: int = 2                  ## los que se salvan del naufragio
const PEN_PLACES: int = 2             ## lugares de un corral
const NAMES := ["Lucero", "Barroso", "Moreno", "Pinto", "Bravo", "Manso", "Rubio", "Castaño"]
## Dónde se echa cada uno adentro del corral (coordenadas del corral: +Z es el frente con la
## tranquera; el cobertizo está atrás). Y alrededor de la estaca.
const PEN_SPOTS := [Vector3(-0.6, 0.0, 1.0), Vector3(0.8, 0.0, 0.6)]
const STAKE_SPOTS := [Vector3(1.6, 0.0, 0.4), Vector3(-1.2, 0.0, 1.3)]
const GATE_OUT: float = 1.6           ## el punto de afuera de la tranquera, a tanto del frente
const GATE_IN: float = 1.0            ## y el de adentro
const DRAG_MIN: int = 6               ## el buey sale si a una obra le faltan por lo menos tantos troncos o piedras
const DRAG_LOAD: int = 8              ## lo que lleva la rastra
const DRAG_KINDS := ["madera", "piedra"]   ## lo pesado: lo demás se lleva a mano o con la carretilla

var oxen: Array = []                  ## [{id, nombre, corral: int (-1: la estaca), pos: Vector3}]
var stake := Vector3.INF              ## la estaca del campamento
var next_id: int = 1
var _guides := {}                     ## persona → {buey, en_mano}: reservado (va a buscarlo) o con el yugo puesto

signal changed                        ## se mudó alguno (el dibujo y el panel)

## Los dos del naufragio, atados a la estaca.
func start(at: Vector3) -> void:
	stake = at
	oxen.clear()
	for i in START: add(NAMES[i])

func add(name: String) -> Dictionary:
	var ox := {"id": next_id, "nombre": name, "corral": -1, "pos": stake}
	ox.pos = home_spot(ox, null)
	next_id += 1
	oxen.append(ox)
	return ox

func get_ox(id: int) -> Dictionary:
	for ox in oxen:
		if int(ox.id) == id: return ox
	return {}

# ── Quién lleva a cada buey (6b) ─────────────────────────────────────────────

## `who` va a buscar al buey `ox_id` (suelta el que tuviera).
func claim(ox_id: int, who: int) -> void:
	give_back(who)
	if guide_of(ox_id) < 0: _guides[who] = {"buey": ox_id, "en_mano": false}

## Le pone el yugo: false si el buey no está (o lo lleva otro).
func take(ox_id: int, who: int) -> bool:
	var g := guide_of(ox_id)
	if (g >= 0 and g != who) or get_ox(ox_id).is_empty(): return false
	_guides[who] = {"buey": ox_id, "en_mano": true}
	return true

## Lo suelta (vuelve solo a su lugar). Devuelve el buey, o -1 si no tenía.
func give_back(who: int) -> int:
	if not _guides.has(who): return -1
	var id := int(_guides[who].buey)
	_guides.erase(who)
	return id

## Quién va a buscarlo o lo lleva (-1: nadie).
func guide_of(ox_id: int) -> int:
	for who in _guides:
		if int(_guides[who].buey) == ox_id: return int(who)
	return -1

## Quién lo lleva con el yugo puesto (-1: nadie).
func leader_of(ox_id: int) -> int:
	var g := guide_of(ox_id)
	return g if g >= 0 and bool(_guides[g].en_mano) else -1

## El buey que lleva `who` con el yugo puesto (-1: ninguno).
func led_by(who: int) -> int:
	return int(_guides[who].buey) if _guides.has(who) and bool(_guides[who].en_mano) else -1

## El buey que `who` reservó o lleva (-1: ninguno).
func holding(who: int) -> int:
	return int(_guides[who].buey) if _guides.has(who) else -1

func clear_guides() -> void:
	_guides.clear()

## Los bueyes de un corral que nadie lleva ni va a buscar, y que están adentro (el que vuelve solo
## de un arrastre interrumpido todavía no: si no, se le ponía el yugo a 40 m de la tranquera; el revisor).
func free_in(pen: Dictionary) -> Array:
	if pen.is_empty(): return []
	return in_pen(int(pen.id)).filter(func(ox): return guide_of(int(ox.id)) < 0 and inside_pen(pen, ox.pos))

# ── Qué arrastrar (6b) ───────────────────────────────────────────────────────

## El arrastre que toca para un buey del corral `pen` (puro con los datos): la obra a la que le
## faltan DRAG_MIN o más de algo pesado y una pila con tanto libre; las de prioridad alta primero,
## después el viaje más corto (corral → pila → obra). `held`: lo que ya se quedó otro equipo
## ({obra: {kind: n}}). {obra, que, pila, n} o {} si no hay.
static func drag_for(pen: Dictionary, sites: Sites, stocks: Stocks, now: float, held: Dictionary = {}) -> Dictionary:
	var best := {}
	var best_d := INF
	for s in sites.sites:
		if not Sites.in_works(s) or sites.blocked(int(s.id), now): continue   # la mejora de una casa también (5.23)
		for k in Sites.asks_of(s):
			if not k in DRAG_KINDS: continue
			var miss: int = sites.missing(int(s.id), k) - int(held.get(int(s.id), {}).get(k, 0))
			if miss < DRAG_MIN: continue
			var pile := -1
			var pile_d := INF
			for i in stocks.piles.size():
				if stocks.piles[i].tipo != k or stocks.free_of(i) < DRAG_MIN: continue
				var d: float = (stocks.piles[i].uso as Vector3).distance_to(s.pos)
				if d < pile_d:
					pile_d = d
					pile = i
			if pile < 0: continue
			var trip: float = (pen.pos as Vector3).distance_to(stocks.piles[pile].uso) + pile_d - float(s.get("prioridad", 0)) * 1.0e6
			if trip < best_d:
				best_d = trip
				best = {"obra": int(s.id), "que": k, "pila": pile, "n": mini(DRAG_LOAD, mini(miss, stocks.free_of(pile)))}
	return best

## Lo que esperan los bueyes (puro con los datos): cada equipo libre de cada corral (un buey sin guía
## y un boyero de ese corral que puede trabajar ahora, `boyeros`: {corral: cuántos}) se queda con el
## arrastre que le tocaría. Los peones no llevan eso a mano mientras tanto. {obra: {kind: n}}.
##
## `boyeros`: {corral: [dónde está cada boyero libre]}. `fits(desde, corral, arrastre) -> bool` dice si
## ese boyero saldría a hacerlo (el mismo `too_late` del Decider): un boyero que no va a salir no
## reserva nada (si no, a la tarde la obra se quedaba sin que nadie le llevara los troncos; el revisor).
func hold(sites: Sites, stocks: Stocks, boyeros: Dictionary, now: float, fits: Callable = Callable()) -> Dictionary:
	var held := {}
	for pen_id in boyeros:
		var pen := sites.get_site(int(pen_id))
		if pen.is_empty(): continue
		var oxen_left := free_in(pen).size()
		for from in boyeros[pen_id]:
			if oxen_left <= 0: break
			var job := drag_for(pen, sites, stocks, now, held)
			if job.is_empty(): break
			if fits.is_valid() and not bool(fits.call(from, pen, job)): continue
			oxen_left -= 1
			if not held.has(job.obra): held[job.obra] = {}
			held[job.obra][job.que] = int(held[job.obra].get(job.que, 0)) + int(job.n)
	return held

## Lo que camina el boyero en un arrastre (puro con los datos): de donde está a la tranquera, a la pila,
## a la obra y de vuelta a la tranquera.
static func trip_m(from: Vector3, pen: Dictionary, job: Dictionary, stocks: Stocks, sites: Sites) -> float:
	var gate: Vector3 = gate_points(pen)[0]
	var pile: Vector3 = stocks.piles[int(job.pila)].uso
	var obra: Vector3 = sites.get_site(int(job.obra)).pos
	return _flat(from, gate) + _flat(gate, pile) + _flat(pile, obra) + _flat(obra, gate)

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ── El panel y el aviso (6c) ─────────────────────────────────────────────────

## El guía de cada buey de un corral, en el orden de `in_pen` (puro con el estado): el que lo lleva o
## lo va a buscar; si no, uno de los boyeros del corral (`workers`: ids) que esté libre; -1 si no le
## alcanza ninguno. Los boyeros no tienen un buey fijo: cualquiera saca a cualquiera.
func guides_in(pen_id: int, workers: Array) -> Array:
	var out: Array = []
	var busy := {}
	for ox in in_pen(pen_id):
		var g := guide_of(int(ox.id))
		out.append(g)
		if g >= 0: busy[g] = true
	var idle: Array = workers.filter(func(w): return not busy.has(int(w)))
	for i in out.size():
		if int(out[i]) < 0 and not idle.is_empty(): out[i] = int(idle.pop_front())
	return out

## Lo que dice la fila de un buey en el panel del corral (puro): [texto, tono] ("ok", "aviso" o "").
## `step` es el paso del plan de su guía (el arrastre: 0-3 va a cargar, 4-5 arrastra, 6-7 vuelve).
static func status_words(has_guide: bool, claimed: bool, led: bool, carry: String, carry_n: int, step: int) -> Array:
	if not has_guide: return ["Sin guía", "aviso"]
	if claimed: return ["Su guía lo va a buscar", ""]
	if led:
		if carry_n > 0 and carry in DRAG_KINDS: return ["Arrastrando " + ("troncos" if carry == "madera" else "piedras"), "ok"]
		return ["Vuelve al corral", ""] if step >= 5 else ["Va a cargar la rastra", ""]
	return ["Listo para arrastrar", ""]

## El aviso del buey sin guía (puro; panel 5 de la referencia de la interfaz).
static func no_guide_text(ox_name: String, obra: String, kind: String) -> String:
	return "El buey %s no tiene guía y %s espera %s: asigná un boyero en el corral." % [ox_name, obra, "troncos" if kind == "madera" else "piedras"]

## El aviso de lo que arrastra (puro): "arrastra 8 troncos" / "arrastra 6 piedras".
static func load_words(kind: String, n: int) -> String:
	var name: String = {"madera": "troncos", "piedra": "piedras"}.get(kind, kind)
	return "%d %s" % [n, name]

## Los que viven en un corral.
func in_pen(pen_id: int) -> Array:
	return oxen.filter(func(ox): return int(ox.corral) == pen_id)

## Lugares libres de un corral terminado (puro con el estado).
func free_places(s: Dictionary) -> int:
	if s.is_empty() or String(s.get("estado", "")) != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): return 0
	return maxi(PEN_PLACES - in_pen(int(s.id)).size(), 0)

## Dónde se queda: su lugar en el corral, o al lado de la estaca.
func home_spot(ox: Dictionary, sites: Sites) -> Vector3:
	var i := oxen.find(ox)
	if i < 0: i = oxen.size()
	if int(ox.corral) >= 0 and sites:
		var s := sites.get_site(int(ox.corral))
		if not s.is_empty():
			var mates := in_pen(int(ox.corral))
			var k := clampi(mates.find(ox), 0, PEN_SPOTS.size() - 1)
			return s.pos + Basis(Vector3.UP, float(s.yaw)) * (PEN_SPOTS[k] as Vector3)
	return stake + (STAKE_SPOTS[i % STAKE_SPOTS.size()] as Vector3)

## La tranquera de un corral (puro): un punto afuera, frente al medio del hueco, y uno adentro. Para
## que el buey entre por el medio y no rozando el poste (la malla recorta la cerca sin margen).
static func gate_points(s: Dictionary) -> Array:
	var b := Basis(Vector3.UP, float(s.get("yaw", 0.0)))
	var d: float = float(Sites.BUILDINGS[s.tipo].get("fondo", 4.0)) * 0.5
	return [s.pos + b * Vector3(0.0, 0.0, d + GATE_OUT), s.pos + b * Vector3(0.0, 0.0, d - GATE_IN)]

## ¿`p` está dentro de la cerca del corral? (puro)
static func inside_pen(s: Dictionary, p: Vector3) -> bool:
	var loc := Basis(Vector3.UP, float(s.get("yaw", 0.0))).inverse() * (p - (s.pos as Vector3))
	return absf(loc.x) < float(Sites.BUILDINGS[s.tipo].get("ancho", 0.0)) * 0.5 and absf(loc.z) < float(Sites.BUILDINGS[s.tipo].get("fondo", 0.0)) * 0.5

## Los que viven en la estaca se mudan a un corral con lugar (el más cerca). Devuelve los que se
## mudaron: [[buey, corral], …].
func house(sites: Sites) -> Array:
	var moved: Array = []
	for ox in oxen:
		if int(ox.corral) >= 0 and not sites.get_site(int(ox.corral)).is_empty(): continue
		var best := {}
		var best_d := INF
		for s in sites.sites:
			if free_places(s) <= 0: continue
			var d := Vector2(s.pos.x - ox.pos.x, s.pos.z - ox.pos.z).length()
			if d < best_d:
				best_d = d
				best = s
		if best.is_empty():
			ox.corral = -1
			continue
		ox.corral = int(best.id)
		moved.append([ox, int(best.id)])
	if not moved.is_empty(): changed.emit()
	return moved

## El aviso (puro).
static func moved_text(names: Array, where: String) -> String:
	if names.size() == 1: return "El buey %s se va a vivir %s." % [names[0], where]
	return "Los bueyes %s y %s se van a vivir %s." % [", ".join(names.slice(0, names.size() - 1)), names.back(), where]

# ── Guardar y cargar (sección "bueyes") ─────────────────────────────────────

func save_state() -> Dictionary:
	return {"siguiente": next_id, "estaca": [stake.x, stake.y, stake.z] if stake != Vector3.INF else null,
		"bueyes": oxen.map(func(ox): return {"id": ox.id, "nombre": ox.nombre, "corral": ox.corral, "pos": [ox.pos.x, ox.pos.y, ox.pos.z]})}

func load_state(d: Dictionary) -> void:
	next_id = maxi(SaveGame.whole(d, "siguiente", 1), 1)
	_guides.clear()   # quién los lleva lo vuelve a anotar PeopleSim (Person.ox)
	var e = d.get("estaca")
	if e is Array and (e as Array).size() == 3: stake = Vector3(float(e[0]), float(e[1]), float(e[2]))
	oxen.clear()
	for o in d.get("bueyes", []):
		if not o is Dictionary: continue
		var p = o.get("pos", [])
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2])) if p is Array and (p as Array).size() == 3 else (stake if stake != Vector3.INF else Vector3.ZERO)
		oxen.append({"id": SaveGame.whole(o, "id", next_id), "nombre": SaveGame.text(o, "nombre", "Buey"), "corral": SaveGame.whole(o, "corral", -1), "pos": pos})
		next_id = maxi(next_id, int(oxen.back().id) + 1)
	changed.emit()
