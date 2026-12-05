class_name Mourning
extends RefCounted
## El luto (paso 11.5·4d; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.14 y 5.19; referencia
## docs/referencias/fase11/vida_7_cementerio.jpg, panel 5). Cuando alguien muere, su familia (la pareja,
## los hijos y los padres) queda de luto: 3 días si lo enterraron en una tumba, 6 si no. De luto, el
## ánimo baja y caminan más despacio; en la casa, la cinta negra en la puerta y la gota arriba; a veces
## van a sentarse un rato a la tumba. Sin cementerio, mientras haya cuerpos de la aldea sin enterrar,
## toda la aldea está más triste. Los números son PROPUESTOS y se miden con el año emulado.
##
## Puro: quién, hasta cuándo, qué se dice. Quién está de luto lo anota PeopleSim al morir alguien
## (Person.mourns, se guarda); si está de luto ahora y por quién, lo recalcula cada tanto (no se guarda).

const DAYS_TOMB: float = 3.0       ## con tumba
const DAYS_NONE: float = 6.0       ## sin tumba (o mientras no la tenga)
const MOOD: float = 15.0           ## lo que baja el ánimo de luto
const SPEED: float = 0.9           ## caminan un 10 % más lento
const GLOOM: float = 5.0           ## lo que baja el ánimo de toda la aldea con muertos sin enterrar y sin cementerio
const VISIT_SCORE: float = 0.62    ## ir a la tumba: por encima del puesto (0.6), así el que trabaja también va; por debajo del hambre o el frío fuertes
const VISIT_CHANCE: float = 0.45   ## cuántas veces, de las que puede, va
const VISIT_S: float = 40.0        ## s de juego junto a la tumba
const KIN_REMEMBERED: int = 6      ## los muertos que se recuerdan por persona (los más viejos se olvidan)

## Hasta cuándo dura el luto por `rec` (puro; días de juego con la hora). Con tumba, 3 días desde que
## murió, pero nunca antes de enterrarlo (el entierro cierra el luto si tardó); sin tumba, 6.
static func until(rec: Dictionary) -> float:
	var died := float(rec.get("murio", 0.0))
	if int(rec.get("tumba", -1)) >= 0:
		return minf(died + DAYS_NONE, maxf(died + DAYS_TOMB, float(rec.get("enterrado", died))))
	return died + DAYS_NONE

## Quiénes quedan de luto por `dead` (puro con la gente): su pareja, sus hijos y sus padres, vivos.
static func kin(dead: Person, people: Array) -> Array:
	var out: Array = []
	for q in people:
		if q == dead or q.id == dead.id: continue
		if q.id == dead.partner or dead.id in q.parents or q.id in dead.parents: out.append(q.id)
	return out

## Por quién está de luto ahora (puro): el registro del muerto cuyo luto termina más tarde, o {}.
static func active(mourns: Array, deaths: Deaths, now: float) -> Dictionary:
	var best := {}
	var best_t := now
	if deaths == null: return best
	for id in mourns:
		var rec := deaths.get_dead(int(id))
		if rec.is_empty() or bool(rec.get("enemigo", false)): continue
		var t := until(rec)
		if t > best_t:
			best_t = t
			best = rec
	return best

## Lo que dice la carta (puro): "de luto por Ilda Corvo (2 días más)"; "" sin luto.
static func card_text(rec: Dictionary, now: float) -> String:
	if rec.is_empty(): return ""
	var left := int(ceil(until(rec) - now - 0.001))
	if left <= 0: return ""
	return "de luto por %s (%s)" % [String(rec.get("nombre", "alguien")), "un día más" if left == 1 else "%d días más" % left]

## ¿Está triste toda la aldea? (puro) Hay cuerpos de la aldea sin enterrar y ningún cementerio terminado.
static func village_gloom(deaths: Deaths, sites: Sites) -> bool:
	if deaths == null: return false
	if not deaths.unburied().any(func(d): return not bool(d.get("enemigo", false))): return false
	if sites == null: return true
	return not sites.sites.any(func(s): return String(s.estado) == "lista" and bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)))

## Anota a quién llora (puro con la persona): sin repetir y sin pasar de KIN_REMEMBERED.
static func remember(p: Person, dead_id: int) -> void:
	if dead_id in p.mourns: return
	p.mourns.append(dead_id)
	while p.mourns.size() > KIN_REMEMBERED: p.mourns.pop_front()

## Dónde se sienta el que va a la tumba (puro): a los pies, del lado del paso, mirando la cruz.
static func visit_spot(s: Dictionary, plot: int) -> Vector3:
	return Cemetery.plot_world(s, plot) + Basis(Vector3.UP, float(s.get("yaw", 0.0))) * Vector3(0.0, 0.0, Cemetery.PLOT_D * 0.5 + 0.35)
