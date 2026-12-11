class_name Mood
extends RefCounted
## Que el ánimo tenga consecuencias (paso 11.5·6, pedido del usuario el 4-dic a la noche; investigación
## en docs/investigacion/animo_mercado.md: la aprobación de Manor Lords y la felicidad de Farthest
## Frontier; referencia docs/referencias/fase12/interfaz_5_caza_salud_animo.jpg, panel "Village mood").
##
## Cada uno tiene su ánimo del momento (Needs.mood: el hambre, la sed, el cansancio, la variedad, la
## salud, el frío, el luto y los muertos sin enterrar) y su ánimo DE DÍAS (Person.mood_avg), que lo sigue
## despacio (MOOD_HOURS): las consecuencias leen el de días, así un mal rato no cambia nada (lo que en
## Manor Lords son "los recuerdos"). Las bandas están calibradas con el año emulado (un día normal da
## entre 40 y 58; el final del invierno, unos 30), no copiadas de la investigación (que arranca en 50).
##
## Las consecuencias, chicas y solo en los extremos (el ánimo ya está hecho de hambre y cansancio, que
## frenan y matan solos: penalizar fuerte el trabajo del que tiene hambre era un espiral de muerte):
##   - desanimado o desesperado trabaja un poco más lento (el ánimo alto no acelera: como Manor Lords);
##   - la aldea desanimada no atrae a nadie por mar; contenta, llegan antes;
##   - el que pasa DESPAIR_DAYS días desesperado avisa que piensa irse y, si sigue así, se va con su
##     familia; a lo sumo una familia cada PAUSE_DAYS días y nunca por debajo de MIN_PEOPLE.
## Los números son PROPUESTOS y se miden con el año emulado.

const MOOD_HOURS: float = 24.0      ## el ánimo de días sigue al del momento con esta constante (horas de juego)
const DESPAIR: float = 20.0         ## por debajo: desesperado
const LOW: float = 35.0             ## por debajo: desanimado
const CONTENT: float = 55.0         ## desde acá: contento
const LIVELY: float = 75.0          ## desde acá: animado
const WORK_DESPAIR: float = 0.85    ## el desesperado trabaja así de rápido
const WORK_LOW: float = 0.93        ## el desanimado
const ARRIVE_CONTENT: float = 1.5   ## con la aldea contenta, la chance diaria de que llegue un bote se multiplica
const DESPAIR_DAYS: float = 3.0     ## días desesperado hasta que avisa que piensa irse
const WARN_DAYS: float = 2.0        ## y los que pasan entre el aviso y la partida
const PAUSE_DAYS: float = 5.0       ## a lo sumo una familia cada tantos días
const MIN_PEOPLE: int = 6           ## nunca se va nadie si quedan menos

## Los pasos que son trabajo (los que el ánimo bajo hace un poco más lentos). No caminar, esperar, dormir
## ni comer: eso no es trabajo.
const WORK_KINDS := ["trabajar", "construir", "campo", "trillar", "partir", "rastrillar", "salar", "enterrar", "apisonar", "plantar",
	"taller", "corral", "carbonera", "secadero", "nasa", "cargar_horno", "curtir", "carnear", "huerta"]   # los oficios de después también (revisión de Gemini, 8-dic)

## El ánimo de días que sigue al del momento (puro): `hours` horas después.
static func smooth(avg: float, now: float, hours: float) -> float:
	if avg < 0.0: return now   # recién llegado o partida vieja: arranca en el de ahora
	return avg + (now - avg) * clampf(hours / MOOD_HOURS, 0.0, 1.0)

## La banda (puro): "desesperado", "desanimado", "tranquilo", "contento" o "animado".
static func band(v: float) -> String:
	if v < DESPAIR: return "desesperado"
	if v < LOW: return "desanimado"
	if v < CONTENT: return "tranquilo"
	if v < LIVELY: return "contento"
	return "animado"

## Lo rápido que trabaja con ese ánimo de días (puro).
static func work_factor(v: float) -> float:
	if v < DESPAIR: return WORK_DESPAIR
	if v < LOW: return WORK_LOW
	return 1.0

## El ánimo de la aldea (puro): el promedio del ánimo de días de los que no son bebés. -1 si no hay nadie.
static func village(people: Array, day: float) -> float:
	var sum := 0.0
	var n := 0
	for p in people:
		if Families.is_baby(p, day): continue
		sum += p.mood_avg if p.mood_avg >= 0.0 else Needs.mood(p)
		n += 1
	return sum / float(n) if n > 0 else -1.0

## Lo que hace el ánimo de la aldea con las llegadas por mar (puro): 0 nadie viene, 1 normal, ARRIVE_CONTENT antes.
static func arrivals_factor(v: float) -> float:
	if v >= 0.0 and v < LOW: return 0.0
	return ARRIVE_CONTENT if v >= CONTENT else 1.0

## Qué toca con el desesperado (puro): "" nada, "avisa" (piensa en irse), "se va". `since`: desde
## cuándo está desesperado (día con la hora, -1 si no); `warned`: si ya avisó.
static func leave_step(v: float, since: float, warned: bool, now: float) -> String:
	if v >= DESPAIR or since < 0.0: return ""
	var days := now - since
	if not warned and days >= DESPAIR_DAYS: return "avisa"
	if warned and days >= DESPAIR_DAYS + WARN_DAYS: return "se va"
	return ""

## ¿Puede irse una familia de `size` hoy? (puro) Nunca por debajo de MIN_PEOPLE, y no antes de PAUSE_DAYS
## de la última que se fue.
static func can_leave(count: int, size: int, now: float, last_left: float) -> bool:
	if count - size < MIN_PEOPLE: return false
	return last_left < 0.0 or now - last_left >= PAUSE_DAYS

## Quiénes se van con `p` (puro con la gente): su pareja y los hijos chicos de los dos (los de uno o del
## otro). Un hijo ya adulto se queda: es su propia familia (si no, se iba sin su pareja ni sus hijos).
static func family_of(p: Person, people: Array, now: float) -> Array:
	var out: Array = [p]
	for q in people:
		if q == p: continue
		var kid: bool = (p.id in q.parents or (p.partner >= 0 and p.partner in q.parents)) and q.age(now) < PeopleBalance.ADULT_AGE
		if q.id == p.partner or kid: out.append(q)
	return out

## Los avisos (puros).
static func warn_text(p: Person, reasons: Array) -> String:
	return "%s piensa en irse de la isla%s. Si sigue así, en dos días se va con los suyos." % [p.name.get_slice(" ", 0), (": " + " y ".join(reasons.slice(0, 2))) if not reasons.is_empty() else ""]

static func left_text(names: Array) -> String:
	var who := ", ".join(names.slice(0, names.size() - 1)) + " y " + String(names.back()) if names.size() > 1 else String(names[0])
	return "Se fueron de la isla: %s. No aguantaban más." % who

## Las dos peores razones de su ánimo, en palabras (puro con la persona): ["el hambre", "el frío"].
static func worst_reasons(p: Person) -> Array:
	var parts := Needs.mood_parts(p)
	parts.sort_custom(func(a, b): return float(a[2]) < float(b[2]))
	var out: Array = []
	for e in parts:
		if float(e[2]) < -3.0 and out.size() < 2: out.append(String(REASON_WORDS.get(e[0], e[1])))
	return out

const REASON_WORDS := {"hambre": "el hambre", "sed": "la sed", "cansancio": "el cansancio", "salud": "las heridas", "frio": "el frío", "luto": "el luto", "sin_enterrar": "los muertos sin enterrar", "sin_casa": "dormir al raso"}

## Lo que dice el medallón de la aldea (puro): las razones con su signo (el promedio de todos) y lo que
## causa. `parts`: [clave, texto, promedio] (Needs.mood_parts promediado).
static func village_lines(v: float, parts: Array) -> PackedStringArray:
	var lines: PackedStringArray = ["El ánimo de la aldea: %s (%d)" % [band(v), roundi(v)]]
	var sorted := parts.duplicate()
	sorted.sort_custom(func(a, b): return absf(float(a[2])) > absf(float(b[2])))
	for e in sorted:
		var x := float(e[2])
		if absf(x) < 1.0: continue
		lines.append("%s %s (%d)" % ["+" if x > 0.0 else "−", String(e[1]), roundi(absf(x))])
	if arrivals_factor(v) == 0.0: lines.append("− Así nadie quiere venir: no llegan botes")
	elif arrivals_factor(v) > 1.0: lines.append("+ Llegan náufragos por mar antes")
	else: lines.append("+ Pueden llegar náufragos por mar")
	if v < LOW: lines.append("− Los desanimados trabajan más lento")
	if v < DESPAIR + 10.0: lines.append("− Una familia puede irse")
	return lines
