class_name Person
extends RefCounted
## Una persona de la aldea: DATOS, no un nodo (docs/ALDEANOS.md, 3.1 y 3.2). La simula
## PeopleSim, la dibuja PeopleView y la guarda People (save_state / load_state).
##
## Lo que todavía no usa nadie (necesidades, puesto, recuerdos, vínculos) ya tiene su lugar,
## así cada paso de la hoja de ruta agrega lógica sin cambiar la forma de los datos.

var id: int = 0                    ## estable: nunca se reusa
var name: String = ""
var sex: String = "m"              ## "m" o "f"
var born: float = 1.0              ## día de juego en que nació (puede ser negativo)
var role: String = ""              ## lo que era antes del naufragio ("cartógrafa"), si se sabe
var traits: Array[String] = []     ## dos claves de PeopleBalance.TRAITS
var family: int = -1               ## id de su familia (paso 11.5): la pareja y sus hijos comparten uno y viven juntos
var partner: int = -1              ## su pareja (11.5·3; -1: ninguna)
var parents: Array = []            ## los ids de su madre y su padre (11.5·3; los que nacieron en la isla)
var in_cradle := false             ## bebé en su cuna (11.5·3; lo pone PeopleSim según la edad: no se guarda)
var home: int = -1                 ## id de su casa (paso 10)
var build := Vector2.ONE           ## contextura: alto y ancho (fija, sale de la semilla)
var look := {"pelo": 1, "piel": 1, "ropa": 0}   ## índices de PeopleBalance.HAIR / SKIN / CLOTHES
var position := Vector3.ZERO       ## en la malla de navegación (la altura la pone quien dibuja)
var health: float = PeopleBalance.HEALTH_MAX   ## la vida (ver PeopleBalance); en 0, muere
var combat_left: float = 0.0       ## s de juego desde que lo atacó un enemigo (para la barrita; no se guarda)
var fallen: float = -1.0           ## 12c: cuándo cayó (día con la hora): no puede más, se desangra hasta que lo levanten (-1: de pie; se guarda)
var carried_by: int = -1           ## 12c: quién lo lleva al hombro (el rescate; -1 nadie; se guarda)
var wound_cause := ""              ## 12c-2: lo que lo lastimó (para la causa si se desangra; se guarda)
var sick := ""                     ## 12f: la enfermedad (Sickness: "disenteria", "resfrio"; "" sano; se guarda)
var sick_until: float = -1.0       ## 12f: hasta cuándo le dura (día con la hora; se guarda)
var sick_cause := ""               ## 12f: por qué se enfermó, para la carta ("tomó agua del lago"; se guarda)
var cold_h: float = 0.0            ## 12f: horas con frío juntadas (Sickness.exposure; se guarda)
var water_lake := false            ## 12f: el agua que lleva en el balde es del lago (se guarda)
var coat_until: float = -1.0       ## 12e: hasta qué día le dura el abrigo de piel (-1: no tiene; se guarda)
var bow_shots: int = 0              ## 7-dic (Archery): los tiros que le quedan a su arco (0: no tiene)
var arrows: int = 0                 ## y las flechas que lleva en el carcaj
var tunic_until: float = -1.0      ## los talleres (5.23): hasta qué día le dura la ropa de lino
var shoes_until: float = -1.0      ## y los zapatos
var wounded := false               ## 12d: herido de verdad (una mordida, un golpe), no por hambre o frío; se cura (se guarda)
var treated_until: float = -1.0    ## 12d: hasta cuándo le dura la cura de la curandera (día con la hora; se guarda)
var treated_herbs := false         ## 12d: si la curó con hierbas (se repone más rápido)
var needs := {}                    ## paso 8: saciedad, hidratacion, descanso (0 … 100; ver Needs)
var meals: Array[String] = []      ## las últimas comidas (tipos de PeopleBalance.FOODS), para la variedad
var carry: String = ""             ## lo que tiene en la mano: una ración que está por comer, o lo cosechado (FOODS o ITEMS)
var carry_n: int = 0               ## cuánto lleva (una ración: 1; bayas: las de una mata)
var barrow: int = -1               ## la carretilla que empuja: el edificio de donde es (10·2; -1: ninguna)
var ox: int = -1                   ## el buey que lleva con el yugo puesto (10·3b; -1: ninguno)
var job: int = -1                  ## paso 9.4: el edificio de su puesto
var memories: Array = []           ## paso 11.5: los últimos 10 hechos
var bonds := {}                    ## paso 11.5: id → valor
var mourns: Array = []             ## los muertos de su familia que llora (11.5·4d; Mourning: el luto dura según la tumba)
var grief := {}                    ## por quién está de luto AHORA (el registro del muerto; lo pone PeopleSim, no se guarda)
var gloom := false                 ## la aldea con muertos sin enterrar y sin cementerio (11.5·4d; lo pone PeopleSim)
var visited_day: int = -1          ## el último día que fue a la tumba (a lo sumo una vez por día; se guarda)
var mood_avg: float = -1.0         ## el ánimo de días (11.5·6, Mood): sigue despacio al del momento; -1: todavía no (se guarda)
var despair_since: float = -1.0    ## desde cuándo está desesperado (día con la hora; -1: no lo está) (se guarda)
var leave_warned := false          ## ya avisó que piensa irse (se guarda)
var visit_roll := Vector2i(-1, 0)  ## el día que tiró si va a la tumba y lo que salió (1 sí, 0 no): una tirada por día (se guarda)
## Lo que hace: un plan de pasos (ver Plan) y en cuál va. Datos puros: se guardan y se retoman.
var plan: Array = []
var step: int = 0
var step_t: float = 0.0            ## segundos de juego en el paso de ahora
var why: Array = []                ## el porqué de la última decisión: [[opción, puntaje], …]
var rng := _seeded_rng()   ## el azar de esta persona: el juego lo siembra al crearla (People) y lo guarda
## Lo que hace AHORA, para quien dibuja (lo pone PeopleSim; no se guarda: sale del plan)
var walking := false
var heading := Vector3.ZERO
var speed: float = PeopleBalance.WALK_SPEED   ## m/s de hoy (lo pone PeopleSim: la edad y el cansancio)
var need_t: float = 0.0            ## s de juego juntados para las necesidades (PeopleSim; no se guarda)

## Edad en años de vida el día `day` (decisión B: un año de juego = 5 años de vida).
func age(day: float) -> float:
	return age_between(born, day)

static func age_between(born_day: float, day: float) -> float:
	var game_years := (day - born_day) / float(GameClock.DAYS_PER_SEASON * 4)
	return maxf(game_years * PeopleBalance.LIFE_YEARS_PER_GAME_YEAR, 0.0)

## El día en que nació alguien que el día `day` tiene `years` años.
static func born_for(years: float, day: float) -> float:
	return day - years / PeopleBalance.LIFE_YEARS_PER_GAME_YEAR * float(GameClock.DAYS_PER_SEASON * 4)

## A qué velocidad camina el día `day` (m/s), según la edad.
func walk_speed(day: float) -> float:
	match stage(day):
		"nino": return PeopleBalance.WALK_SPEED_CHILD
		"anciano": return PeopleBalance.WALK_SPEED_ELDER
	return PeopleBalance.WALK_SPEED

## "nino", "adulto" o "anciano".
func stage(day: float) -> String:
	var a := age(day)
	if a < PeopleBalance.ADULT_AGE: return "nino"
	if a >= PeopleBalance.ELDER_AGE: return "anciano"
	return "adulto"

## Los rasgos como se dicen de esta persona ("madrugadora, curiosa").
func trait_text() -> String:
	var parts: PackedStringArray = []
	for t in traits:
		var names: Array = PeopleBalance.TRAITS.get(t, [t, t, ""])
		parts.append(names[1] if sex == "f" else names[0])
	return ", ".join(parts)

## Un aspecto al azar (con el azar de quien llega).
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	for w in PeopleBalance.HAIR_WEIGHTS: total += w
	var r := rng.randi() % total
	var hair := 0
	while r >= PeopleBalance.HAIR_WEIGHTS[hair]:
		r -= PeopleBalance.HAIR_WEIGHTS[hair]
		hair += 1
	return {"pelo": hair, "piel": rng.randi() % PeopleBalance.SKIN_COUNT, "ropa": rng.randi() % PeopleBalance.CLOTHES.size()}

## El aspecto como se dibuja hoy: [pelo, piel, ropa] (de grande, canoso).
func look_now(day: float) -> Array:
	var hair: int = PeopleBalance.HAIR_GREY if stage(day) == "anciano" else clampi(int(look.get("pelo", 1)), 0, 7)
	return [hair, clampi(int(look.get("piel", 1)), 0, 7), clampi(int(look.get("ropa", 0)), 0, 7)]

## El tamaño por la edad (PeopleView iguala además la altura de cada modelo: el de chico es un 3,5 %
## más alto que el de adulto): un chico de 6 años, dos tercios de un adulto; uno de 12, el 85 %;
## adulto a los 16, sin saltos (docs/referencias/fase11/vida_5_edades.jpg; antes el de 6 años
## parecía de 10). Los bebés (0 a 2) van en brazos o en la cuna: 11.5·3.
static func age_scale(years: float) -> float:
	return lerpf(0.42, 1.0, clampf(years / PeopleBalance.ADULT_AGE, 0.0, 1.0))

## La chance de morir de viejo en `days` días de juego a esta edad (puro; paso 11.5·1).
static func old_age_chance(years: float, days: float) -> float:
	if years < PeopleBalance.OLD_AGE_FROM or days <= 0.0: return 0.0
	var q := minf(PeopleBalance.OLD_AGE_RATE * pow(PeopleBalance.OLD_AGE_GROWTH, years - PeopleBalance.OLD_AGE_FROM), 1.0)
	var life := days * PeopleBalance.LIFE_YEARS_PER_GAME_YEAR / float(GameClock.DAYS_PER_SEASON * 4)
	return 1.0 - pow(1.0 - q, life)

## ¿Se lastima haciendo esto? (puro) Solo los ancianos, en lo pesado: talar ("madera"), picar
## ("piedra") y construir (""): `roll` es su tirada de 0 a 1.
static func elder_hurts(stage_now: String, what: String, roll: float, robust: bool = false) -> bool:
	var chance := PeopleBalance.ELDER_HURT_CHANCE * (0.5 if robust else 1.0)   # el robusto "aguanta las heridas"
	return stage_now == "anciano" and what in ["madera", "piedra", ""] and roll < chance

func current_step() -> Dictionary:
	return plan[step] if step >= 0 and step < plan.size() else {}

## Hasta dónde llega la coronilla desde el suelo, en m (por la edad y la contextura): las barras de vida van
## arriba y las líneas del trabajo terminan ahí (SiteCard).
func head_height(day: float) -> float:
	return Person.age_scale(age(day)) * PeopleBalance.MODEL_SCALE * build.x * PeopleBalance.BODY_HEIGHT

## ¿Está adentro de su carpa durmiendo? (no se dibuja ni se puede elegir)
func hidden() -> bool:
	if in_cradle: return true   # el bebé, en su cuna (11.5·3: la cuna se ve a la puerta)
	if step >= 0 and step < plan.size() and plan[step].get("suelo", false) == true: return false   # el que duerme en el suelo, afuera, se ve (7-dic)
	if step >= 0 and step < plan.size() and plan[step].get("raso", false) == true: return false   # sin casa, al raso sobre su manta (8-dic: sin carpas): se ve
	return step >= 0 and step < plan.size() and plan[step].get("k") in ["dormir", "abrigarse", "refugiarse", "reposar", "paciente"]   # adentro: no se lo ve (12c: refugiado de los lobos o en cama, herido; 12d: en una cama de la curandera)

## ¿Lo pueden alcanzar los lobos y los jabalíes? Adentro, no; arriba de la torre de vigía, tampoco (8-dic, Watchtower).
func out_of_reach() -> bool:
	return hidden() or (not walking and step >= 0 and step < plan.size() and String(plan[step].get("k", "")) == "vigilar")

## Dónde se lo ve cuando no está en el piso (8-dic): arriba de la torre de vigía, en el puesto; si no, INF. Su
## `position` sigue al pie de la escalera (la revisión de Gemini: el clic, el anillo y la línea de la ficha iban ahí).
func perched_at() -> Vector3:
	if walking or step < 0 or step >= plan.size(): return Vector3.INF
	var st: Dictionary = plan[step]
	if String(st.get("k", "")) != "vigilar" or not st.has("ay"): return Vector3.INF
	return Vector3(float(st.ax), float(st.ay), float(st.az))

## ¿Está acostado o abrigándose, adentro o al raso sobre su manta? Es lo que antes era "adentro de la carpa": descansa
## como dormido (8-dic). La alarma y la campana sí despiertan al de la manta (lo ven: usan `out_of_reach`).
func resting() -> bool:
	return hidden() or (step >= 0 and step < plan.size() and plan[step].get("raso", false) == true)

# ── Guardar y cargar ───────────────────────────────────────────────────────

func save_state() -> Dictionary:
	return {"id": id, "nombre": name, "sexo": sex, "nacio": born, "rol": role, "rasgos": traits.duplicate(),
		"familia": family, "pareja": partner, "padres": parents.duplicate(), "casa": home, "contextura": [build.x, build.y], "aspecto": look.duplicate(), "pos": [position.x, position.y, position.z],
		"salud": snappedf(health, 0.01), "necesidades": needs.duplicate(true), "comidas": meals.duplicate(), "lleva": carry, "lleva_n": carry_n, "carretilla": barrow, "buey": ox, "puesto": job, "recuerdos": memories.duplicate(true), "vinculos": bonds.duplicate(true), "luto": mourns.duplicate(), "caido": snappedf(fallen, 0.0001), "lo_lleva": carried_by, "herida_de": wound_cause, "abrigo_hasta": snappedf(coat_until, 0.0001), "arco_tiros": bow_shots, "flechas": arrows, "ropa_hasta": snappedf(tunic_until, 0.0001), "zapatos_hasta": snappedf(shoes_until, 0.0001), "agua_de_lago": water_lake, "enfermo": sick, "enfermo_hasta": snappedf(sick_until, 0.0001), "enfermo_de": sick_cause, "horas_frio": snappedf(cold_h, 0.001), "herido": wounded, "curado_hasta": snappedf(treated_until, 0.0001), "con_hierbas": treated_herbs, "tumba_dia": visited_day, "tumba_tirada": [visit_roll.x, visit_roll.y],
		"animo_dias": snappedf(mood_avg, 0.01), "desesperado_desde": snappedf(despair_since, 0.001), "aviso_irse": leave_warned,
		"plan": plan.duplicate(true), "paso": step, "paso_t": step_t, "azar": SaveGame.big(rng.state)}

func load_state(d: Dictionary) -> void:
	id = SaveGame.whole(d, "id", id)
	name = SaveGame.text(d, "nombre", name)
	sex = "f" if SaveGame.text(d, "sexo") == "f" else "m"
	born = SaveGame.num(d, "nacio", born)
	role = SaveGame.text(d, "rol")
	traits.clear()
	for t in d.get("rasgos", []):
		if t is String and PeopleBalance.TRAITS.has(t): traits.append(t)
	family = SaveGame.whole(d, "familia", -1)
	partner = SaveGame.whole(d, "pareja", -1)
	parents = []
	var ps = d.get("padres", [])
	if ps is Array:
		for x in ps:
			if (x is int or x is float) and int(x) >= 0 and parents.size() < 2: parents.append(int(x))
	home = SaveGame.whole(d, "casa", -1)
	build = SaveGame.vec2(d, "contextura", Vector2.ONE)
	var lk = d.get("aspecto", {})
	look = {"pelo": clampi(SaveGame.whole(lk, "pelo", 1), 0, 7), "piel": clampi(SaveGame.whole(lk, "piel", 1), 0, 7), "ropa": clampi(SaveGame.whole(lk, "ropa", 0), 0, 7)}
	var p = d.get("pos")
	if p is Array and p.size() == 3: position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	health = clampf(SaveGame.num(d, "salud", PeopleBalance.HEALTH_MAX), 0.01, PeopleBalance.HEALTH_MAX)
	needs = {}
	var nd = d.get("necesidades", {})
	if nd is Dictionary:
		for k in nd:
			if k is String and (nd[k] is float or nd[k] is int): needs[k] = clampf(float(nd[k]), 0.0, PeopleBalance.NEED_MAX)
	meals.clear()
	for m in d.get("comidas", []):
		if m is String and PeopleBalance.FOODS.has(m): meals.append(m)
	while meals.size() > PeopleBalance.MEALS_REMEMBERED: meals.pop_front()
	carry = SaveGame.text(d, "lleva")
	carry_n = clampi(SaveGame.whole(d, "lleva_n", 1), 1, 100)
	if not PeopleBalance.FOODS.has(carry) and not PeopleBalance.ITEMS.has(carry) and carry != "herido" and not carry.begins_with("presa_"): carry = ""   # 12b–c: el ciervo y el herido al hombro también (el revisor: se perdían al cargar)
	if carry == "": carry_n = 0
	barrow = SaveGame.whole(d, "carretilla", -1)
	ox = SaveGame.whole(d, "buey", -1)
	job = SaveGame.whole(d, "puesto", -1)
	memories = d.get("recuerdos", []) if d.get("recuerdos") is Array else []
	bonds = d.get("vinculos", {}) if d.get("vinculos") is Dictionary else {}
	mourns = []
	var ml = d.get("luto", [])
	if ml is Array:
		for x in ml:
			if (x is int or x is float) and int(x) >= 0 and not int(x) in mourns: mourns.append(int(x))
	while mourns.size() > Mourning.KIN_REMEMBERED: mourns.pop_front()
	visited_day = SaveGame.whole(d, "tumba_dia", -1)
	mood_avg = clampf(SaveGame.num(d, "animo_dias", -1.0), -1.0, 100.0)
	despair_since = SaveGame.num(d, "desesperado_desde", -1.0)
	leave_warned = d.get("aviso_irse", false) == true
	fallen = SaveGame.num(d, "caido", -1.0)   # 12c: caído, esperando que lo levanten
	wound_cause = SaveGame.text(d, "herida_de", "")
	coat_until = SaveGame.num(d, "abrigo_hasta", -1.0)
	bow_shots = clampi(SaveGame.whole(d, "arco_tiros", 0), 0, Archery.BOW_SHOTS)   # 7-dic: las viejas, sin arco (lo va a buscar)
	arrows = clampi(SaveGame.whole(d, "flechas", 0), 0, Archery.QUIVER)
	tunic_until = SaveGame.num(d, "ropa_hasta", -1.0)   # una partida de antes de los talleres: sin ropa ni zapatos
	shoes_until = SaveGame.num(d, "zapatos_hasta", -1.0)
	water_lake = bool(d.get("agua_de_lago", false))
	sick = SaveGame.text(d, "enfermo", "")
	if not sick in Sickness.KINDS: sick = ""
	sick_until = SaveGame.num(d, "enfermo_hasta", -1.0)
	sick_cause = SaveGame.text(d, "enfermo_de", "")
	cold_h = clampf(SaveGame.num(d, "horas_frio", 0.0), 0.0, Sickness.COLD_CAP_H)
	carried_by = SaveGame.whole(d, "lo_lleva", -1)
	wounded = d.get("herido", false) == true   # 12d
	treated_until = SaveGame.num(d, "curado_hasta", -1.0)
	treated_herbs = d.get("con_hierbas", false) == true
	var vr = d.get("tumba_tirada", [-1, 0])
	visit_roll = Vector2i(int(vr[0]), clampi(int(vr[1]), 0, 1)) if vr is Array and vr.size() == 2 and (vr[0] is int or vr[0] is float) and (vr[1] is int or vr[1] is float) else Vector2i(-1, 0)
	plan = Plan.sanitize(d.get("plan", []))
	step = clampi(SaveGame.whole(d, "paso", 0), 0, maxi(plan.size(), 0))
	step_t = maxf(SaveGame.num(d, "paso_t", 0.0), 0.0)
	var st := SaveGame.text(d, "azar")
	if st.is_valid_int(): rng.state = st.to_int()

## Un azar con semilla fija de arranque. People siembra el de cada uno al crearlo (náufragos, llegadas, familias,
## bebés) y la partida guarda su estado; sin semilla, quien se arma con `Person.new()` (las pruebas) tiraba otros tiros
## en cada corrida: test_caza y test_muros fallaban 3 de cada 10 (la fase 12 de Gemini, 8-dic).
static func _seeded_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 1
	return r
