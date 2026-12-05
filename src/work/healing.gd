class_name Healing
extends RefCounted
## La curandera (paso 12d; docs/ALDEANOS.md 5.21; docs/referencias/fase12/salud_4_curandero.jpg; la
## investigación en docs/investigacion/amenazas_salud.md). Puro, con pruebas; los pasos los corre PeopleSim.
##
## Como Farthest Frontier, pero sin su queja ("los heridos quedan en el suelo; sin curandero, el de los
## primeros años está perdido"): sin curandera, el herido se repone en su cama (más despacio); con ella:
##   - el herido que camina va a su mesa, se sienta y ella le cura la herida (la venda se ve);
##   - al caído lo llevan a una de sus camas (si hay libre y no queda mucho más lejos que otra cama);
##   - ella junta hierbas de su huerta de primavera a otoño (en invierno la huerta descansa) y con hierbas
##     cura mejor; sin hierbas también cura, menos ("no alcanzan para casos graves", FF).
## Lo que cura es la RAPIDEZ con que se repone (Needs.heal_per_hour): con hambre, sed o frío no se repone
## nadie, curado o no. Los números son PROPUESTOS.

const TREAT_BELOW: float = 70.0     ## el herido con menos vida que esto va a la curandera
const TREAT_S: float = 12.0         ## s de juego que tarda en curar una herida
const TREATED_DAYS: float = 1.0     ## lo curado dura un día (después, si sigue mal, otra cura)
const HEAL_HERBS: float = 2.5       ## curado con hierbas se repone tanto más rápido
const HEAL_PLAIN: float = 1.6       ## curado sin hierbas
const HEAL_BED: float = 1.3         ## en una cama de la curandera (cuidado), además
const HERB_S: float = 45.0          ## s de juego que tarda en juntar un atado de su huerta
const HERBS_CAP: int = 12           ## no junta más que esto (la pila de la choza)
const HERB_SEASONS := [0, 1, 2]     ## primavera, verano y otoño; en invierno la huerta descansa
const WAIT_S: float = 90.0          ## el herido espera sentado a la mesa a lo sumo tanto
const REACH_M: float = 260.0        ## va a la curandera si la choza está a menos de esto
const BED_DETOUR_M: float = 60.0    ## al caído lo llevan a su cama si no queda más de esto más lejos que la cama más cerca
const SCORE: float = 0.74           ## ir a curarse: antes que trabajar, después del hambre o la sed fuertes
const CARE_UNTIL: float = 17.0      ## a la mesa se va hasta esta hora (después ella deja de atender: la tarde y la plaza)

## Cuánto más rápido se repone (puro): curado (con o sin hierbas, mientras dure) y en una cama de ella.
static func heal_factor(treated_until: float, herbs: bool, now: float, in_her_bed: bool) -> float:
	var f := 1.0
	if treated_until > now: f *= HEAL_HERBS if herbs else HEAL_PLAIN
	if in_her_bed: f *= HEAL_BED
	return f

## ¿Necesita que lo curen? (pura): herido (por una mordida o un golpe, no por hambre) con poca vida, o
## enfermo (12f), y sin una cura que todavía le dure.
static func needs_care(wounded: bool, health: float, treated_until: float, now: float, sick := false) -> bool:
	return ((wounded and health < TREAT_BELOW) or sick) and treated_until <= now

## ¿Crece la huerta en esta estación? (pura)
static func herbs_grow(season: int) -> bool:
	return season in HERB_SEASONS

## Una cama libre de la choza `site` (pura con lo ocupado): el índice, o -1. `taken`: índices ocupados o
## reservados.
static func free_bed(site: Dictionary, taken: Array) -> int:
	var n: int = int(Sites.BUILDINGS[site.tipo].get("camas_cura", 0))   # "camas" a secas es una casa (Sites.is_home)
	for i in n:
		if not i in taken: return i
	return -1

## Donde se sienta el herido (adelante de la mesa) y donde se para la curandera (al lado), en el mundo.
static func patient_spot(site: Dictionary) -> Vector3:
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * (Vector3(Sites.BUILDINGS[site.tipo].get("mesa", Vector3.ZERO)) + Vector3(0.0, 0.0, 0.75))

static func healer_spot(site: Dictionary) -> Vector3:
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * (Vector3(Sites.BUILDINGS[site.tipo].get("mesa", Vector3.ZERO)) + Vector3(1.05, 0.0, 0.85))   # al lado del herido, de frente (sin encimarse)

static func garden_spot(site: Dictionary) -> Vector3:
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * Vector3(Sites.BUILDINGS[site.tipo].get("huerta", Vector3.ZERO))
