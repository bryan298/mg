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

## Los edificios con puestos y terminados, en el orden en que el automático los llena: primero
## la comida, después por antigüedad (el id).
static func workplaces(sites: Sites) -> Array:
	var out: Array = []
	for s in sites.sites:
		if s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0: out.append(s)
	out.sort_custom(func(a, b):
		var fa: bool = a.tipo in FIRST
		var fb: bool = b.tipo in FIRST
		if fa != fb: return fa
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
	# Los que sobran en un edificio: se van los más lejos de él
	for s in places:
		var here := adults.filter(func(p): return p.job == s.id)
		var extra: int = here.size() - int(want[s.id])
		if extra <= 0: continue
		here.sort_custom(func(a, b): return _d2(a, s, sites) > _d2(b, s, sites))
		for k in extra:
			changes.append([here[k].id, s.id, -1])
			here[k].job = -1
	# Lo que falta: el adulto libre que vive más cerca (el empate, por llegada)
	for s in places:
		var missing: int = int(want[s.id]) - adults.filter(func(p): return p.job == s.id).size()
		if missing <= 0: continue
		var free := adults.filter(func(p): return p.job < 0)
		free.sort_custom(func(a, b):
			var da := _d2(a, s, sites)
			var db := _d2(b, s, sites)
			return da < db or (da == db and a.id < b.id))
		for k in mini(missing, free.size()):
			changes.append([free[k].id, -1, s.id])
			free[k].job = s.id
	return changes

## De dónde sale cada día (paso 10c): la puerta de su casa; sin casa, donde está.
static func base_of(p: Person, sites: Sites) -> Vector3:
	var h := Homes.home_of(p, sites)
	return Sites.door_of(h) if not h.is_empty() else p.position

static func _d2(p: Person, s: Dictionary, sites: Sites = null) -> float:
	var at := base_of(p, sites)
	return Vector2(at.x - s.pos.x, at.z - s.pos.z).length_squared()

## Cómo se llama su oficio ("leñadora"); "" si el edificio no tiene puestos.
static func title(tipo: String, sex: String) -> String:
	var o = Sites.BUILDINGS.get(tipo, {}).get("oficio", [])
	return String(o[1 if sex == "f" else 0]) if o is Array and o.size() == 2 else ""

## Cuántos trabajan en un edificio (para el panel y la ventana de oficios).
static func workers_of(people: Array, site_id: int) -> Array:
	return people.filter(func(p): return p.job == site_id)
