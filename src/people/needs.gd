class_name Needs
extends RefCounted
## Las necesidades de una persona (paso 8.1 de docs/ALDEANOS.md; puro, con tests): saciedad
## (hambre), hidratación (sed), descanso y calor (paso 8.2, con el clima: Climate), de 0 a 100,
## en Person.needs. Acá solo están las cuentas; quién las corre es PeopleSim y quién decide con
## ellas, Decider. Los números, en PeopleBalance.
##
## Como en Farthest Frontier: bajan con las horas (más rápido caminando), sin comer o sin tomar
## se pierde vida y se puede morir, y la vida vuelve solo comido y tomado (más rápido
## durmiendo). La variedad de lo que se come suma ánimo.

const SATIETY := "saciedad"
const THIRST := "hidratacion"
const REST := "descanso"
const WARMTH := "calor"
const KEYS := [SATIETY, THIRST, REST, WARMTH]
const NAMES := {SATIETY: "Comida", THIRST: "Agua", REST: "Descanso", WARMTH: "Calor"}   ## en la carta: llena = bien

## El valor de una necesidad (sin dato: llena; así una persona recién creada no tiene hambre).
static func value(p: Person, key: String) -> float:
	return clampf(float(p.needs.get(key, PeopleBalance.NEED_MAX)), 0.0, PeopleBalance.NEED_MAX)

static func set_value(p: Person, key: String, v: float) -> void:
	p.needs[key] = snappedf(clampf(v, 0.0, PeopleBalance.NEED_MAX), 0.001)

## Las del arranque (recién salidos del mar).
static func start(p: Person) -> void:
	for k in PeopleBalance.START_NEEDS: set_value(p, k, PeopleBalance.START_NEEDS[k])

## Pasan `hours` horas de juego: bajan hambre y sed (más caminando, menos durmiendo) y el
## descanso baja despierto o sube durmiendo.
## `rest_factor`: lo que rinde el sueño (en el suelo, PeopleBalance.GROUND_REST; en una cama, 1).
static func tick(p: Person, hours: float, walking: bool, sleeping: bool, rest_factor: float = 1.0) -> void:
	if hours <= 0.0: return
	var f := PeopleBalance.SLEEP_NEED_FACTOR if sleeping else (PeopleBalance.WALK_NEED_FACTOR if walking else 1.0)
	var glut := 1.15 if "gloton" in p.traits else 1.0
	set_value(p, SATIETY, value(p, SATIETY) - PeopleBalance.SATIETY_PER_HOUR * f * glut * hours)
	set_value(p, THIRST, value(p, THIRST) - PeopleBalance.THIRST_PER_HOUR * f * hours)
	var tire := PeopleBalance.TIRE_PER_HOUR * (0.85 if "trabajador" in p.traits else 1.0)
	set_value(p, REST, value(p, REST) + (PeopleBalance.REST_PER_HOUR * rest_factor if sleeping else -tire) * hours)

## Pasan `hours` horas con `rate` (Climate.warmth_rate: lo que sube o baja el calor por hora
## con lo que siente).
static func warm(p: Person, hours: float, rate: float) -> void:
	if hours <= 0.0: return
	set_value(p, WARMTH, value(p, WARMTH) + rate * hours)

## La vida que se pierde en `hours` horas por hambre, por sed y por frío.
static func harm(p: Person, hours: float) -> Dictionary:
	var out := {}
	if value(p, SATIETY) <= 0.0: out["hambre"] = PeopleBalance.STARVE_PER_HOUR * hours
	if value(p, THIRST) <= 0.0: out["sed"] = PeopleBalance.DEHYDRATE_PER_HOUR * hours
	if value(p, WARMTH) <= 0.0: out["frío"] = PeopleBalance.FREEZE_PER_HOUR * hours * (1.3 if "friolento" in p.traits else 1.0)
	return out

## Cuánta vida vuelve por hora: nada si tiene hambre o sed; el doble durmiendo.
static func heal_per_hour(p: Person, sleeping: bool) -> float:
	if value(p, SATIETY) < PeopleBalance.HEAL_NEEDS_MIN or value(p, THIRST) < PeopleBalance.HEAL_NEEDS_MIN: return 0.0
	if value(p, WARMTH) < PeopleBalance.COLD: return 0.0   # helado (tiritando) no se cura
	var robust := 1.25 if "robusto" in p.traits else 1.0
	return PeopleBalance.HEAL_PER_HOUR * robust * (PeopleBalance.HEAL_SLEEP_FACTOR if sleeping else 1.0)

## Cansado camina más lento; con mucho frío, también (tirita).
static func speed_factor(p: Person) -> float:
	var f := PeopleBalance.TIRED_SPEED if value(p, REST) < PeopleBalance.TIRED else 1.0
	if value(p, WARMTH) < PeopleBalance.COLD: f *= PeopleBalance.COLD_SPEED
	if not p.grief.is_empty(): f *= Mourning.SPEED   # de luto, más despacio (11.5·4d)
	return f

## Come una ración de `kind` (PeopleBalance.FOODS): sacia, cambia la sed y queda en sus
## últimas comidas (para la variedad).
## `remember`: si cuenta como una comida para la variedad. La segunda o tercera ración de la misma sentada, no (antes
## se anotaba y después se sacaba, pero al anotarla ya se había borrado la más vieja: H16-09, 10-dic).
static func eat(p: Person, kind: String, remember: bool = true) -> void:
	var f: Dictionary = PeopleBalance.FOODS.get(kind, {})
	if f.is_empty(): return
	set_value(p, SATIETY, value(p, SATIETY) + float(f.sacia))
	set_value(p, THIRST, value(p, THIRST) + float(f.sed))
	if not remember: return
	p.meals.append(kind)
	while p.meals.size() > PeopleBalance.MEALS_REMEMBERED: p.meals.pop_front()

static func drink(p: Person, amount: float = PeopleBalance.DRINK) -> void:
	set_value(p, THIRST, value(p, THIRST) + amount)

## Qué tan variado comió (0 … 1): cuántas comidas distintas entre las últimas, contra cuántas
## podría haber tenido (con una sola comida en la memoria todavía no se sabe: 0.5).
static func variety(meals: Array) -> float:
	if meals.size() < 2: return 0.5
	var kinds := {}
	for m in meals: kinds[m] = true
	var could := mini(meals.size(), PeopleBalance.FOODS.size())
	return clampf(float(kinds.size() - 1) / float(maxi(could - 1, 1)), 0.0, 1.0)

## La comida que le toca (puro): de las que hay, la que menos comió últimamente; si empatan, la
## que antes se pudre (11c: el pescado fresco antes que la galleta), y si siguen empatadas, la de
## la pila más llena (así no comen todos lo mismo y las pilas bajan parejas). `available`: los
## tipos con raciones libres; `amounts`: tipo → raciones libres. "" si no hay ninguna.
static func preferred_food(meals: Array, available: Array, amounts: Dictionary = {}) -> String:
	var best := ""
	var best_n := 1 << 30
	var best_life := INF
	var best_left := -1
	for k in available:
		var n := 0
		for i in meals.size():
			if meals[i] == k: n += 1 + (1 if i >= meals.size() - 2 else 0)   # lo último cuenta doble
		var life: float = float(PeopleBalance.FOODS.get(k, {}).get("vida", INF))
		var left: int = int(amounts.get(k, 0))
		if n < best_n or (n == best_n and (life < best_life or (life == best_life and left > best_left))):
			best_n = n
			best_life = life
			best_left = left
			best = k
	return best

## El ánimo (0 … 100): sale de las necesidades y de la variedad. Hoy solo se muestra en la
## carta; el trabajo y la lealtad lo usan desde el paso 9.
static func mood(p: Person) -> float:
	var sum := MOOD_BASE
	for e in mood_parts(p): sum += float(e[2])
	return clampf(sum, 0.0, 100.0)

## El ánimo con las necesidades llenas y sin nada más (puro): de acá se suma y se resta.
const MOOD_BASE: float = 85.0
const HOMELESS_MOOD: float = 10.0   ## lo que baja dormir al raso, sin casa (8-dic, PROPUESTO: docs/AYUNTAMIENTO.md)

## De qué está hecho el ánimo (puro): [clave, texto, cuánto suma o resta] sobre MOOD_BASE. Es lo que dice
## el medallón de la aldea (11.5·6): sumado da exactamente `mood` (una prueba lo cuida).
static func mood_parts(p: Person) -> Array:
	var out: Array = [
		["hambre", "Hambre", (value(p, SATIETY) - 100.0) * 0.35],
		["sed", "Sed", (value(p, THIRST) - 100.0) * 0.35],
		["cansancio", "Cansancio", (value(p, REST) - 100.0) * 0.15],
		["variedad", "Comida variada", variety(p.meals) * 15.0],
		["salud", "Heridas y enfermedad", -(100.0 - p.health) * 0.2],
		["frio", "Frío", -maxf(50.0 - value(p, WARMTH), 0.0) * 0.3],   # pasar frío baja el ánimo
		["luto", "Luto", -Mourning.MOOD if not p.grief.is_empty() else 0.0],   # el luto (11.5·4d)
		["sin_enterrar", "Muertos sin enterrar", -Mourning.GLOOM if p.gloom else 0.0],   # la aldea sin enterrar a sus muertos
		["sin_casa", "Duerme al raso", -HOMELESS_MOOD if p.home < 0 else 0.0]]   # sin casa (8-dic, como la aprobación de Manor Lords: las carpas de "sin techo")
	return out

## Cómo se dice una necesidad para la carta ("con hambre", "muerto de sed").
static func describe(key: String, v: float) -> String:
	match key:
		SATIETY:
			if v <= 0.0: return "muriéndose de hambre"
			if v < 25.0: return "con mucha hambre"
			if v < 55.0: return "con hambre"
			return "satisfecho"
		THIRST:
			if v <= 0.0: return "muriéndose de sed"
			if v < 25.0: return "con mucha sed"
			if v < 55.0: return "con sed"
			return "tomó agua"
		REST:
			if v < PeopleBalance.TIRED: return "agotado"
			if v < 55.0: return "cansado"
			return "descansado"
		WARMTH:
			if v <= 0.0: return "congelándose"
			if v < PeopleBalance.COLD: return "helado, tirita"
			if v < 55.0: return "con frío"
			if v < 80.0: return "fresco"
			return "abrigado"
	return ""
