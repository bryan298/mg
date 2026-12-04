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
const MIN_FOOD_DAYS: float = 5.0      ## comida guardada para tantos días, contando al que nace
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
## la comida contando al que nace; `roll`: la tirada del día.
static func birth_today(mother: Person, father: Person, day: float, same_home: bool, free_beds: int, kids: int, last_birth: float, food_days: float, roll: float) -> bool:
	if not same_home or free_beds < 1 or kids >= MAX_KIDS: return false
	var age := mother.age(day)
	if age < MOTHER_MIN_AGE or age > MOTHER_MAX_AGE: return false
	if day - last_birth < BIRTH_GAP_DAYS: return false
	if food_days < MIN_FOOD_DAYS: return false
	if Needs.mood(mother) < MIN_MOOD or Needs.mood(father) < MIN_MOOD: return false
	return roll < BIRTH_CHANCE

## ¿Está en la cuna? (puro)
static func is_baby(p: Person, day: float) -> bool:
	return p.age(day) < BABY_AGE

## Los avisos (puros).
static func couple_text(a: String, b: String, where: String) -> String:
	return "%s y %s se juntaron: viven en %s." % [a, b, where]

static func birth_text(baby: String, sex: String, mother: String, father: String) -> String:
	return "Nació %s, %s de %s y %s." % [baby, "hija" if sex == "f" else "hijo", mother, father]
