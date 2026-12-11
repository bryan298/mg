class_name Jobs
extends RefCounted
## Los puestos (paso 9.3 de docs/ALDEANOS.md; decisiones A y C de la sección 6): quién trabaja
## en cada edificio de oficio (la cabaña del leñador, la choza de la recolectora).
##   - Cada edificio tiene un máximo de puestos (`Sites.BUILDINGS[tipo].puestos`) y un CUPO: cuántos
##     quiere el jugador ahí. En automático (lo de entrada), el juego lo llena solo con los
##     peones, primero la comida y dejando siempre KEEP_FREE libres para acarrear y construir
##     (los guías de Manor Lords aconsejan dejar una o dos familias libres).
##   - Con "+" o "−" el jugador lo fija y el juego no lo vuelve a tocar (decisión C: lo que fija el
##     jugador no se toca). Puede volverlo a automático.
##   - Quién ocupa un puesto: el adulto sin puesto que VIVE más cerca del edificio (paso 10c, como
##     Manor Lords: la puerta de su casa; el que duerme en carpa, desde donde está). Después pesarán
##     la experiencia, los rasgos y los recuerdos (11.5). Los chicos no tienen puesto; los ancianos conservan el suyo (can_work).
## Puro: lee personas y obras y devuelve los cambios; no camina ni dibuja nada.

const KEEP_FREE: int = 2
## Qué oficios van primero cuando el automático reparte (la comida, como en Farthest Frontier).
const FIRST := ["recolectora", "pescador", "granja", "granero", "almacen"]   # y los que lo llevan adonde se usa (5.35): sin ellos, en una aldea chica no se movía nada

## Los que el automático llena al final (la tanda de almacenes, 10-dic): el depósito recibe solo lo cosechado y su gente
## (que vacía las pilas del leñador y la cantera) va con los adultos que sobran, sin sacarle peones al arranque.
const LAST := ["deposito"]

## Los edificios con puestos y terminados, en el orden en que el automático los llena: primero
## la comida, después por antigüedad (el id), y el depósito al final (LAST).
static func workplaces(sites: Sites) -> Array:
	var out: Array = []
	for s in sites.sites:
		if s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0: out.append(s)
	out.sort_custom(func(a, b):
		var fa: bool = a.tipo in FIRST
		var fb: bool = b.tipo in FIRST
		if fa != fb: return fa
		var la: bool = a.tipo in LAST
		var lb: bool = b.tipo in LAST
		if la != lb: return lb
		return int(a.id) < int(b.id))
	return out

## Cuántos quiere cada edificio (puro): los fijados, lo que fijó el jugador; los automáticos, lo
## que alcance de los `adults` dejando KEEP_FREE libres, en el orden de `workplaces`.
static func cupos(places: Array, adults: int, season: int = -1) -> Dictionary:
	var out := {}
	var budget := adults - KEEP_FREE
	for s in places:
		if not bool(s.get("auto", true)):
			var c := clampi(int(s.get("cupo", 0)), 0, int(Sites.BUILDINGS[s.tipo].puestos))
			out[s.id] = c
			budget -= c
	for s in places:
		if bool(s.get("auto", true)):
			var top := int(Sites.BUILDINGS[s.tipo].puestos)
			if season == 3 and Sites.BUILDINGS[s.tipo].get("granja", false): top = mini(top, PeopleBalance.WINTER_FARMERS)   # en invierno, solo la trilla (decisión 3)
			var c := clampi(budget, 0, top)
			out[s.id] = c
			budget -= c
	return out

## ¿Puede tener un puesto? Los adultos y los ancianos (los chicos no trabajan hasta los 16).
static func can_work(p: Person, day: float) -> bool:
	return p.stage(day) in ["adulto", "anciano"]   # los ancianos conservan su oficio (como Farthest Frontier: el usuario, 4-dic)

## La firma de una obra que afecta a `Jobs.assign` (fase 10 de Gemini): solo cambia cuando una obra con puestos
## cambia de estado, cupo, automático o posición (ignora entregas, trabajo en obra, fuego o salinas).
static func site_sig(s: Dictionary) -> String:
	if s.is_empty() or int(Sites.BUILDINGS.get(String(s.get("tipo", "")), {}).get("puestos", 0)) <= 0: return ""
	var auto_on := bool(s.get("auto", true))
	return "%s|%s|%d|%s" % [String(s.get("estado", "")), str(auto_on), -1 if auto_on else int(s.get("cupo", 0)), str(s.get("pos", Vector3.ZERO))]

## Reparte los puestos (puro con los datos): saca a los que sobran y a los de un edificio que ya
## no está, y llena lo que falta con el adulto libre más cerca. Escribe `p.job` y el cupo de
## los automáticos (para el panel); devuelve los cambios [[persona, puesto viejo, puesto nuevo]].
static func assign(people: Array, sites: Sites, day: float) -> Array:
	var changes: Array = []
	var places := workplaces(sites)
	var valid := {}
	for s in places: valid[s.id] = s
	var adults := people.filter(func(p): return can_work(p, day))
	# Lo que ya no vale: un edificio que no está o no está terminado, o quien ya no puede
	for p in people:
		if p.job >= 0 and (not valid.has(p.job) or not can_work(p, day)):
			changes.append([p.id, p.job, -1])
			p.job = -1
	var want := cupos(places, adults.size(), GameClock.season_of(int(day)))
	for s in places:
		s["cupo"] = int(want[s.id])
	# Precalcula la base de cada adulto y agrupa en 1 pasada para no llamar get_site dentro de sort_custom (fase 10 de Gemini)
	var bases := {}
	var by_job := {}
	var free: Array = []
	for p in adults:
		bases[p.id] = base_of(p, sites)
		if p.job >= 0:
			if not by_job.has(p.job): by_job[p.job] = []
			(by_job[p.job] as Array).append(p)
		else:
			free.append(p)
	# Los que sobran en un edificio: se van los más lejos de él
	for s in places:
		var here: Array = by_job.get(s.id, [])
		var extra: int = here.size() - int(want[s.id])
		if extra <= 0: continue
		var spos: Vector3 = s.pos
		here.sort_custom(func(a, b):
			var ba: Vector3 = bases[a.id]
			var bb: Vector3 = bases[b.id]
			return Vector2(ba.x - spos.x, ba.z - spos.z).length_squared() > Vector2(bb.x - spos.x, bb.z - spos.z).length_squared())
		for k in extra:
			changes.append([here[k].id, s.id, -1])
			here[k].job = -1
			free.append(here[k])
		by_job[s.id] = here.slice(extra)
	# Lo que falta: el adulto libre que vive más cerca (el empate, por llegada)
	for s in places:
		var cur_n: int = (by_job.get(s.id, []) as Array).size()
		var missing: int = int(want[s.id]) - cur_n
		if missing <= 0 or free.is_empty(): continue
		var spos: Vector3 = s.pos
		free.sort_custom(func(a, b):
			var ba: Vector3 = bases[a.id]
			var bb: Vector3 = bases[b.id]
			var da := Vector2(ba.x - spos.x, ba.z - spos.z).length_squared()
			var db := Vector2(bb.x - spos.x, bb.z - spos.z).length_squared()
			return da < db or (da == db and a.id < b.id))
		var take := mini(missing, free.size())
		for k in take:
			changes.append([free[k].id, -1, s.id])
			free[k].job = s.id
		free = free.slice(take)
	return changes

## De dónde sale cada día (paso 10c): la puerta de su casa; sin casa, donde está.
static func base_of(p: Person, sites: Sites) -> Vector3:
	var h := Homes.home_of(p, sites)
	return Sites.door_of(h) if not h.is_empty() else p.position

static func _d2(p: Person, s: Dictionary, sites: Sites = null) -> float:
	var at := base_of(p, sites)
	return Vector2(at.x - s.pos.x, at.z - s.pos.z).length_squared()

## Qué se avisa de unos cambios de puesto (puro): {"started": {obra: [persona, …]}, "back": [persona, …]}. `assign` da
## dos cambios por quien pasa de un edificio a otro (sale del viejo → −1, entra al nuevo) y el primero no es "vuelve a
## peón": de ahí salía "Ilda, Teodric vuelven a peón" con los dos ya en el granero (la partida jugada del 10-dic).
static func notices(changes: Array) -> Dictionary:
	var started := {}
	var placed := {}
	for c in changes:
		if int(c[2]) < 0: continue
		if not started.has(int(c[2])): started[int(c[2])] = []
		(started[int(c[2])] as Array).append(int(c[0]))
		placed[int(c[0])] = true
	var back: Array = []
	for c in changes:
		if int(c[2]) < 0 and int(c[1]) >= 0 and not placed.has(int(c[0])) and not back.has(int(c[0])): back.append(int(c[0]))
	return {"started": started, "back": back}

## Cómo se llama su oficio ("leñadora"); "" si el edificio no tiene puestos.
static func title(tipo: String, sex: String) -> String:
	var o = Sites.BUILDINGS.get(tipo, {}).get("oficio", [])
	return String(o[1 if sex == "f" else 0]) if o is Array and o.size() == 2 else ""

## Cuántos trabajan en un edificio (para el panel y la ventana de oficios).
static func workers_of(people: Array, site_id: int) -> Array:
	return people.filter(func(p): return p.job == site_id)
