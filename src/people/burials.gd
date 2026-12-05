class_name Burials
extends RefCounted
## El entierro (paso 11.5·4c; decidido con el usuario el 4-dic: llevan el cuerpo los peones, como Farthest
## Frontier; docs/ALDEANOS.md 5.14 y 5.19). Un peón libre va al cuerpo, lo carga al hombro, lo lleva al
## primer lugar libre del cementerio más cerca, cava la fosa y lo entierra; el que no es de la aldea va a
## la fosa común. Es la última tarea de los peones (después de acarrear y construir).
##
## Lo que vive acá es puro: qué cuerpo, adónde, y quién lo lleva o qué lugar está reservado (no se guarda:
## el que lo llevaba, al cargar, lo suelta donde está y se decide de nuevo).

const SCORE: float = 0.52          ## enterrar: lo último del peón, después de llenar el granero (Decider)
const LIFT_S: float = 2.5          ## cargarse el cuerpo al hombro (s de juego)
const DIG_S: float = 30.0          ## cavar la tumba y bajarlo
const THROW_S: float = 3.0         ## echarlo en la fosa común (no se cava)
const FOOT_M: float = 0.45         ## mientras cava, el cuerpo espera atravesado a los pies de la tumba

var _carriers := {}               ## muerto → quien lo lleva (o va a buscarlo)
var _plots := {}                  ## "obra:lugar" → muerto: el lugar que se está cavando; "obra:fosa:muerto": el cupo de la fosa común
var _blocked := {}                ## muerto → hasta cuándo (horas de juego) se lo deja de lado: no se llega al cuerpo

## ¿Lo lleva alguien?
func carrier_of(dead_id: int) -> int:
	return int(_carriers.get(dead_id, -1))

func claim(dead_id: int, who: int, site_id: int, plot: int) -> void:
	release(who)
	_carriers[dead_id] = who
	if plot >= 0: _plots["%d:%d" % [site_id, plot]] = dead_id
	else: _plots["%d:fosa:%d" % [site_id, dead_id]] = dead_id   # el cupo de la fosa común: dos no van a la última plaza (el revisor)

## Lo suelta todo lo de `who` (al interrumpirlo o al terminar).
func release(who: int) -> void:
	for d in _carriers.keys():
		if int(_carriers[d]) == who:
			_carriers.erase(d)
			for k in _plots.keys():
				if int(_plots[k]) == int(d): _plots.erase(k)

## El muerto que `who` va a buscar o lleva (-1 si ninguno).
func dead_of(who: int) -> int:
	for d in _carriers:
		if int(_carriers[d]) == who: return int(d)
	return -1

## No se llega al cuerpo (del otro lado del agua): se deja de lado hasta `until`. true la primera vez (para avisar una).
func mark_unreachable(dead_id: int, until: float) -> bool:
	var first: bool = not _blocked.has(dead_id)
	_blocked[dead_id] = until
	return first

func plot_held(site_id: int, plot: int) -> bool:
	return _plots.has("%d:%d" % [site_id, plot])

func clear() -> void:
	_carriers.clear()
	_plots.clear()
	_blocked.clear()

## El primer lugar libre de un cementerio terminado (ni ocupado ni reservado): -1 si está lleno.
func free_plot(s: Dictionary) -> int:
	var taken: Dictionary = s.get("tumbas", {})
	for i in Cemetery.capacity(int(s.get("columnas", Cemetery.COLS.x)), int(s.get("filas", Cemetery.ROWS.x))):
		if not taken.has(i) and not plot_held(int(s.id), i): return i
	return -1

## Adónde va un muerto (puro con los datos): {obra, lugar} (lugar -1: la fosa común), o {} si no hay
## dónde. El de la aldea, al cementerio terminado más cerca con lugar; el que no es de la aldea
## ("enemigo"), a la fosa común terminada más cerca que no esté llena. Nunca al revés.
func destination(d: Dictionary, sites: Sites, now: float = -1.0) -> Dictionary:
	var enemy := bool(d.get("enemigo", false))
	var best := {}
	var best_d := INF
	for s in sites.sites:
		if String(s.estado) != "lista": continue
		if now >= 0.0 and sites.blocked(int(s.id), now): continue   # no se llega (encerrado, del otro lado del agua)
		var info: Dictionary = Sites.BUILDINGS[s.tipo]
		var plot := -1
		if enemy:
			if not info.get("fosa", false) or int(s.get("cuerpos", 0)) + _going_to(int(s.id)) >= Sites.FOSA_CAP: continue
		else:
			if not info.get("cementerio", false): continue
			plot = free_plot(s)
			if plot < 0: continue
		var dist := Vector2(s.pos.x - d.pos.x, s.pos.z - d.pos.z).length()
		if dist < best_d:
			best_d = dist
			best = {"obra": int(s.id), "lugar": plot}
	return best

## Cuántos van en camino a una obra (a una fosa común: para no llenarla de más).
func _going_to(site_id: int) -> int:
	var n := 0
	for k in _plots:
		if String(k).begins_with("%d:" % site_id): n += 1
	return n

## El próximo entierro para un peón en `from` (puro con los datos): {muerto, obra, lugar} del cuerpo sin
## enterrar más cerca que nadie lleva y que tiene adónde ir; {} si no hay.
func next_job(deaths: Deaths, sites: Sites, from: Vector3, now: float = -1.0) -> Dictionary:
	if deaths == null or sites == null: return {}
	var best := {}
	var best_d := INF
	for d in deaths.unburied():
		if carrier_of(int(d.id)) >= 0 or Deaths.carried(d): continue
		if now >= 0.0 and _blocked.has(int(d.id)):
			if now < float(_blocked[int(d.id)]): continue
			_blocked.erase(int(d.id))
		var to := destination(d, sites, now)
		if to.is_empty(): continue
		var dist := Vector2(d.pos.x - from.x, d.pos.z - from.z).length()
		if dist < best_d:
			best_d = dist
			best = {"muerto": int(d.id), "obra": int(to.obra), "lugar": int(to.lugar)}
	return best

## Dónde se para el que cava: al costado de la tumba (puro), mirando la fosa.
static func dig_spot(s: Dictionary, plot: int) -> Vector3:
	var center := Cemetery.plot_world(s, plot)
	return center + Basis(Vector3.UP, float(s.get("yaw", 0.0))) * Vector3(Cemetery.PLOT_W * 0.5 + 0.35, 0.0, 0.0)

## Dónde espera el cuerpo mientras le cavan la tumba (puro): atravesado a los pies, del lado del
## paso (la fila de adelante todavía no tiene tumbas: se llenan de atrás para adelante). [pos, giro].
static func laid_spot(s: Dictionary, plot: int) -> Array:
	var y := float(s.get("yaw", 0.0))
	return [Cemetery.plot_world(s, plot) + Basis(Vector3.UP, y) * Vector3(0.0, 0.0, Cemetery.PLOT_D * 0.5 + FOOT_M), y + PI * 0.5]

## Dónde se para el que echa un cuerpo en la fosa común: en la boca (adelante, +Z).
static func pit_spot(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.get("yaw", 0.0))) * Vector3(0.0, 0.0, float(Sites.BUILDINGS[s.tipo].get("fondo", 3.0)) * 0.5 + 0.6)

## Al cargar una partida (puro con los datos): ¿el que estaba en este paso sigue? Solo el que estaba
## cavando una tumba (el cuerpo ya está en el suelo, a los pies) de un muerto todavía sin enterrar. El que
## iba a buscarlo, lo llevaba al hombro (la mortaja en la mano no se guarda) o iba a la fosa común,
## decide de nuevo.
static func keeps_digging(st: Dictionary, step_t: float, rec: Dictionary) -> bool:
	return String(st.get("k", "")) == "enterrar" and step_t > 0.0 and int(st.get("lugar", -1)) >= 0 \
		and not rec.is_empty() and int(rec.get("tumba", -2)) == -1 and int(st.get("muerto", -1)) == int(rec.get("id", -3))

## Las fosas abiertas de un cementerio que ya nadie cava (puro): los lugares tomados por un muerto
## todavía sin enterrar que no están reservados. Se tapan al cargar.
func orphan_graves(s: Dictionary, deaths: Deaths) -> Array:
	var out: Array = []
	var taken: Dictionary = s.get("tumbas", {})
	for plot in taken:
		var rec := deaths.get_dead(int(taken[plot]))
		if not rec.is_empty() and int(rec.tumba) == -1 and not plot_held(int(s.id), int(plot)): out.append(int(plot))
	return out

## El aviso (puro): "Enterraron a Ilda Corvo en el cementerio."
static func buried_text(name: String) -> String:
	return "Enterraron a %s en el cementerio." % name
