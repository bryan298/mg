class_name Families
extends RefCounted
## Las parejas y los hijos (paso 11.5·3; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.14 y
## 5.16; referencia docs/referencias/fase11/vida_6_familias.jpg): como en Banished, dos adultos sin
## pareja se juntan apenas hay una casa con lugar para los dos; con lugar en la casa, comida y ánimo,
## tienen hijos. Puro: PeopleSim lo mira cada mañana y escribe el resultado.

const COUPLE_MIN_AGE: float = 18.0    ## de qué edad se juntan…
const COUPLE_MAX_AGE: float = 50.0    ## …hasta cuál
const MAX_GAP: float = 15.0           ## a lo sumo tantos años de diferencia (con 12, de los ocho náufragos de la semilla 1234 no se juntaba nadie: 12,2 era la más chica; Banished no tiene tope)
const MOTHER_MIN_AGE: float = 18.0    ## la madre, de 18…
const MOTHER_MAX_AGE: float = 42.0    ## …a 42
const BIRTH_CHANCE: float = 0.12      ## cada mañana, con todo dado (PROPUESTO: se mide con el año emulado)
const BIRTH_GAP_DAYS: float = 7.0     ## como mucho uno por estación
const MAX_KIDS: int = 4               ## hijos viviendo en la casa
const MIN_MOOD: float = 50.0          ## el ánimo de los dos
const MIN_FOOD_DAYS: float = 5.0      ## comida guardada para tantos días, contando al que nace (desde el otoño, hasta la primavera: food_days_needed)
const BABY_AGE: float = 2.0           ## hasta acá está en la cuna (años de vida: unos 11 días de juego)

## ¿Son de la misma familia? (puro) Padres e hijos, hermanos (un padre en común) o el mismo número
## de familia.
static func related(a: Person, b: Person) -> bool:
	if a.family >= 0 and a.family == b.family: return true
	if a.id in b.parents or b.id in a.parents: return true
	for x in a.parents:
		if x in b.parents: return true
	return false

## ¿Pueden juntarse? (puro) Un hombre y una mujer adultos sin pareja, en edad, con poca diferencia y
## que no sean de la misma familia.
static func can_pair(a: Person, b: Person, day: float) -> bool:
	if a.partner >= 0 or b.partner >= 0 or a.sex == b.sex: return false
	var ya := a.age(day)
	var yb := b.age(day)
	if ya < COUPLE_MIN_AGE or yb < COUPLE_MIN_AGE or ya > COUPLE_MAX_AGE or yb > COUPLE_MAX_AGE: return false
	if absf(ya - yb) > MAX_GAP: return false
	return not related(a, b)

## La pareja que se junta hoy (puro): [mujer, hombre, casa] o []. `home_for(a, b)` dice en qué casa
## caben los dos (-1 si en ninguna). Primero la de menos diferencia de edad; a lo sumo una por día.
static func pick_couple(people: Array, day: float, home_for: Callable) -> Array:
	var best: Array = []
	var best_gap := INF
	for w in people:
		if w.sex != "f" or w.partner >= 0: continue
		for m in people:
			if m.sex != "m" or not can_pair(w, m, day): continue
			var gap := absf(w.age(day) - m.age(day))
			if gap >= best_gap: continue
			var h: int = home_for.call(w, m)
			if h < 0: continue
			best_gap = gap
			best = [w, m, h]
	return best

## ¿Tienen un hijo hoy? (puro) `free_beds`: camas libres en su casa; `kids`: hijos que viven con
## ellos; `last_birth`: el día del último (-INF si ninguno); `food_days`: para cuántos días alcanza
## la comida contando al que nace (food_days_needed); `roll`: la tirada del día. `room_left`: si, con el que nace, a
## los que esperan en la carpa todavía les queda una casa donde entrar juntos (room_for_waiting, 7-dic).
static func birth_today(mother: Person, father: Person, day: float, same_home: bool, free_beds: int, kids: int, last_birth: float, food_days: float, roll: float, room_left: bool = true) -> bool:
	if not same_home or free_beds < 1 or not room_left or kids >= MAX_KIDS: return false
	var age := mother.age(day)
	if age < MOTHER_MIN_AGE or age > MOTHER_MAX_AGE: return false
	if day - last_birth < BIRTH_GAP_DAYS: return false
	if food_days < food_days_needed(int(day)): return false
	if Needs.mood(mother) < MIN_MOOD or Needs.mood(father) < MIN_MOOD: return false
	return roll < BIRTH_CHANCE

## ¿Queda casa para todos los que esperan en la carpa? (puro, 7-dic) `free`: las camas libres de cada casa; `waiting`:
## cuántos son los de cada familia que espera junta (1, el que está solo). Como en Homes.plan, una familia entra solo a
## una casa donde quepan todos: se reparten de la más grande a la más chica, cada una en la casa más justa donde entra.
## Lo usa el nacimiento: el que nace no puede ocupar la cama que le falta a una familia que espera. La emulación de 84
## días (semilla 77): una pareja esperaba en la carpa con dos camas libres en una choza, nació un bebé ahí, las dos camas
## libres quedaron en casas distintas y él murió de frío en la carpa en el invierno. Contar camas sueltas no alcanzaba
## (había 3 libres para 2): lo que se necesita son camas juntas. No mira que a la casa de una familia no entran
## solteros (Homes.plan): es una cuenta de lugar, no de quién va adónde.
static func room_for_waiting(free: Array, waiting: Array) -> bool:
	var beds: Array = free.duplicate()
	var groups: Array = waiting.duplicate()
	groups.sort()
	groups.reverse()
	for g in groups:
		var best := -1
		for i in beds.size():
			if int(beds[i]) >= int(g) and (best < 0 or int(beds[i]) < int(beds[best])): best = i
		if best < 0: return false
		beds[best] = int(beds[best]) - int(g)
	return true

## El aviso de los que esperan casa en la carpa (puro, 7-dic; "" si no hace falta): cuando a alguno no le queda una casa
## donde entrar junto con los suyos (room_for_waiting), cuántos son y cuántas camas juntas pide la familia más grande que
## espera. Como Farthest Frontier, que muestra a los sin casa: con la regla del nacimiento (5.42) la aldea dejaba de
## crecer por falta de casas y nadie decía por qué. Las mismas cuentas que `free` y `waiting` de room_for_waiting.
static func waiting_text(free: Array, waiting: Array) -> String:
	if waiting.is_empty() or room_for_waiting(free, waiting): return ""
	var n := 0
	var biggest := 0
	for g in waiting:
		n += int(g)
		biggest = maxi(biggest, int(g))
	var who := "Una persona duerme" if n == 1 else "%d personas duermen" % n
	if biggest >= 2: return "%s al raso: falta una casa con %d camas libres juntas para una familia. Hacé otra choza." % [who, biggest]
	return "%s al raso, sin casa. Hacé otra choza." % who

## La comida guardada, en días, que pide un nacimiento o una familia que llega (puro, 7-dic): MIN_FOOD_DAYS, y desde el
## otoño hasta la primavera la que falta hasta la primavera (en invierno no crece nada). Antes pedían 5 días todo el año
## y la aldea crecía en el otoño hasta quedarse sin comida en el invierno (la emulación de 84 días, semilla 314; en Manor
## Lords la comida del invierno se duplica).
static func food_days_needed(day: int) -> float:
	if GameClock.season_of(day) < 2: return MIN_FOOD_DAYS
	var year := GameClock.DAYS_PER_SEASON * 4
	return maxf(MIN_FOOD_DAYS, float(year - (maxi(day, 1) - 1) % year))

## ¿Está en la cuna? (puro)
static func is_baby(p: Person, day: float) -> bool:
	return p.age(day) < BABY_AGE

## Los avisos (puros).
static func couple_text(a: String, b: String, where: String) -> String:
	return "%s y %s se juntaron: viven en %s." % [a, b, where]

static func birth_text(baby: String, sex: String, mother: String, father: String) -> String:
	return "Nació %s, %s de %s y %s." % [baby, "hija" if sex == "f" else "hijo", mother, father]
