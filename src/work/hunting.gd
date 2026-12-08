class_name Hunting
extends RefCounted
## La caza (paso 12b; docs/ALDEANOS.md 5.21; investigación en docs/investigacion/caza_pieles_ropa.md;
## referencia docs/referencias/fase12/caza_1_cazador.jpg). Lo que decide, puro y con pruebas; el paso
## "cazar" lo corre PeopleSim.
##
## Como Farthest Frontier: el cazador sale de su cabaña a su zona, se acerca a una presa, el último tramo
## agachado (se deja ver mucho menos: WildlifeRun.reach), le tira con el arco desde unos SHOOT_M m
## (acierta más cuanto más cerca), y si cae se la carga al hombro, la lleva a su cabaña y la carnea en
## la mesa: carne a su pila y la piel apilada. Como Manor Lords: el LÍMITE de caza deja una reserva en
## cada manchón para que la manada se recupere, y cada cazador reserva su presa (así dos cazadores no
## vacían una manada: la queja de Manor Lords). Los números son PROPUESTOS.

const LIMIT := {"ciervo": 3, "jabali": 2}   ## cada manchón (o guarida) conserva tantos: no se caza por debajo
const STALK_FROM: float = 32.0     ## desde acá se agacha y va despacio
const SHOOT_M: float = 15.0        ## tira desde acá (o más cerca)
const SHOOT_M_BOAR: float = 22.0   ## al jabalí, desde más lejos: herido, carga, y así le entran unas cuatro flechas antes de que llegue (2,7 aciertos de promedio: ~80 de sus 90)
const SHOOT_MIN: float = 5.0       ## más cerca que esto, se aleja un poco antes de tirar
const STALK_SLOW: float = 0.4      ## agachado, va a tanto de su paso
const DRAW_S: float = 1.6          ## s de juego: tensar el arco, apuntar y soltar
const MAX_SHOTS: int = 3           ## erra tres veces y vuelve
const WAIT_S: float = 14.0         ## después de errar, agachado, espera que la manada se calme
const MAX_APPROACH: int = 10       ## tramos de acercarse sin llegar a tiro: la presa se le escapa, vuelve
const FED_NEAR_M: float = 45.0     ## para una caza larga come antes solo si la comida (o el agua) queda a menos de esto (la auditoría del 6-dic, noche). PROPUESTO
const FED_TOP: float = 70.0        ## lo más que se le pide para salir: con "hasta llenarse" (5.37) una sentada lo pasa
const CHASE_MARGIN: float = 15.0   ## si la presa se va más que esto fuera de su zona, no la sigue: vuelve (la auditoría del 6-dic: erraba, la manada huía de la zona y la perseguía el día entero). PROPUESTO
const LIFT_S: float = 3.0          ## cargarse el ciervo al hombro
const FED_TO_HUNT: float = 45.0   ## a cazar sale comido y tomado: una caza es medio día de juego, y con hambre la cortaba el hambre antes del tiro (las reglas vigiladas, 5-dic)
## Con la presa al hombro o carneándola, el hambre o la sed fuertes la cortan recién por debajo de esto (la
## auditoría del 6-dic: soltaba el ciervo a 10 m de la mesa para caminar cuatro horas hasta el pozo, y nunca
## carneaba). Al terminar tiene la carne en su pila, al lado. PROPUESTO.
const KEEP_CARRYING_TO: float = 8.0
const BUTCHER_S: float = 45.0      ## carnearlo en la mesa
const ARROW_V: float = 32.0        ## m/s de la flecha (para el dibujo y para cuándo cae la presa)
const CARRY_SLOW: float = 0.72     ## con el ciervo al hombro camina a tanto de su paso
const CARRY_SLOW_BOAR: float = 0.6 ## con el jabalí, que pesa más, a tanto
const YIELD := {"ciervo": {"carne": 24, "piel": 1}, "lobo": {"carne": 3, "piel": 1}, "jabali": {"carne": 50, "piel": 2}}   ## (5-dic, "como FF normal": un ciervo alimenta a uno unas dos semanas; eran 12 y 30, y el cazador no alimentaba ni a uno por año)   ## el lobo (12c): poca carne y la piel (5.21: no va a la fosa común; a confirmar con el usuario); el jabalí (12c-2): mucha carne y dos pieles, como en Farthest Frontier
## Lo que caza solo; el jabalí, solo si la cabaña lo tiene pedido (`jabali` en la obra), como Farthest Frontier
const ALWAYS := ["ciervo"]

## Cuánto más lento camina con esa presa al hombro.
static func carry_slow(especie: String) -> float:
	return CARRY_SLOW_BOAR if especie == "jabali" else CARRY_SLOW

## Dónde va la zona de una cabaña nueva en `at` (pura con la fauna; la recomendación de la auditoría del 6-dic,
## decidida por el usuario: en su partida el manchón tocaba el borde de la zona y sus ciervos pastaban afuera).
## Si el manchón de ciervos más cerca ya queda adentro (su centro a menos del radio menos la mitad del suyo), en
## la cabaña; si no, sobre ese manchón, hasta `move_max` de la cabaña (lo mismo que se puede mover a mano). Sin
## un manchón al alcance, en la cabaña (la ficha dice que no hay ciervos).
static func auto_zone(at: Vector3, radius: float, wild: Wildlife, move_max: float) -> Vector3:
	if wild == null: return at
	var best := {}
	var best_d := INF
	for pl in wild.places:
		if not String(pl.especie) in ALWAYS: continue
		var d := Vector2(pl.centro.x - at.x, pl.centro.z - at.z).length()
		if d < best_d:
			best_d = d
			best = pl
	if best.is_empty() or best_d <= radius - float(best.radio) * 0.5: return at
	if best_d > move_max + radius: return at   # ni moviéndola llega
	var dir := Vector2(best.centro.x - at.x, best.centro.z - at.z)
	var q := Vector2(at.x, at.z) + dir.normalized() * minf(dir.length(), move_max)
	return Vector3(q.x, at.y, q.y)

## Las horas de juego que lleva una caza (pura, de día): ir hasta la presa a `far` m, traerla a paso de cargado
## (con un margen de 20 m por acecharla), tirar y carnear.
static func hunt_hours(far: float, speed: float, especie: String) -> float:
	return ((far + (far + 20.0) / carry_slow(especie)) / maxf(speed, 0.1) + 30.0 + BUTCHER_S) / GameClock.SECONDS_PER_DAY_HOUR

## Con cuánta comida o agua tiene que salir para terminar la caza sin que el hambre o la sed fuertes se la corten
## (pura): el umbral (PeopleBalance.URGENT) más lo que baja caminando esas horas, entre FED_TO_HUNT y FED_TOP.
static func fed_needed(hours: float, per_hour: float) -> float:
	return clampf(PeopleBalance.URGENT + per_hour * PeopleBalance.WALK_NEED_FACTOR * hours, FED_TO_HUNT, FED_TOP)

## Cómo se nombra a la presa en los textos (pura): [con "el/la", con "un/una"].
static func prey_words(especie: String, macho: bool) -> Array:
	match especie:
		"ciervo": return ["el ciervo", "un ciervo"] if macho else ["la cierva", "una cierva"]
		"jabali": return ["el jabalí", "un jabalí"]
		"lobo": return ["el lobo", "un lobo"]
	return ["el " + especie, "un " + especie]

## Con el jabalí encima (12c-2): retrocede y le sigue tirando de cerca, más lento y acertando menos. Con
## el cuchillo perdía (4 de daño por segundo contra 6 del jabalí: el cazador caía en 2 de cada 12 cazas);
## así hace ~9 por segundo y gana casi siempre, herido. Los números son PROPUESTOS.
const CLOSE_M: float = 3.0         ## más cerca que esto, tira de cerca
const CLOSE_DRAW_S: float = 2.4    ## s para tensar y soltar con el jabalí encima
const CLOSE_HIT: float = 0.7

## Desde dónde le tira a cada presa (pura).
static func shoot_m(especie: String) -> float:
	return SHOOT_M_BOAR if especie == "jabali" else SHOOT_M

## La chance de acertar desde `d` m (pura): casi siempre de cerca, menos a medida que se aleja.
static func hit_chance(d: float) -> float:
	return clampf(0.95 - maxf(d - 6.0, 0.0) * 0.03, 0.45, 0.95)

## ¿Se puede cazar en un manchón con `n` animales y `reserved` presas ya reservadas por cazadores? (pura)
static func huntable(especie: String, n: int, reserved: int) -> bool:
	return LIMIT.has(especie) and n - reserved > int(LIMIT[especie])

## La presa para un cazador (pura con la fauna): el animal más cerca de él dentro de la zona (centro y
## radio), de un manchón que quede por encima del límite contando las presas ya reservadas (`taken`:
## presa → cazador), que no esté huyendo (`state`: id → estado) y que nadie más esté cazando. -1 si no hay.
## `boar`: si caza jabalíes (lo pide el jugador en la cabaña). Con jabalíes pedidos, el ciervo sigue
## primero si hay uno más cerca: el jabalí es para cuando conviene, no una obsesión.
static func pick_prey(center: Vector3, radius: float, from: Vector3, wild: Wildlife, taken: Dictionary, state: Callable, boar := false) -> int:
	var reserved := {}
	for prey in taken:
		var a: Dictionary = wild.animals.get(int(prey), {})
		if not a.is_empty(): reserved[int(a.lugar)] = int(reserved.get(int(a.lugar), 0)) + 1
	var best := -1
	var best_d := INF
	for id in wild.animals:
		var a: Dictionary = wild.animals[id]
		if not LIMIT.has(String(a.especie)) or taken.has(id): continue
		if not String(a.especie) in ALWAYS and not (boar and String(a.especie) == "jabali"): continue
		if Vector2(a.pos.x - center.x, a.pos.z - center.z).length() > radius: continue
		if not huntable(String(a.especie), wild.count(int(a.lugar)), int(reserved.get(int(a.lugar), 0))): continue
		if String(state.call(id)) in ["huye", "carga"]: continue
		var d := Vector2(a.pos.x - from.x, a.pos.z - from.z).length()
		if d < best_d:
			best_d = d
			best = id
	return best

## Por qué no caza (puro con la fauna), para el panel y la carta: "" si hay presa. Cada razón por separado
## (la auditoría del 6-dic: todo caía en "los animales se alejaron", y era que el manchón tocaba la zona
## pero sus ciervos pastaban afuera). `state`: id → estado (huye, carga, alerta…); `taken`: las presas que
## ya van a cazar otros (presa → cazador).
static func wait_why(center: Vector3, radius: float, wild: Wildlife, boar := false, state: Callable = Callable(), taken: Dictionary = {}) -> String:
	var seen := 0
	var spare := {}
	for pl in wild.places:
		if not LIMIT.has(String(pl.especie)): continue
		if not String(pl.especie) in ALWAYS and not (boar and String(pl.especie) == "jabali"): continue
		if Vector2(pl.centro.x - center.x, pl.centro.z - center.z).length() > radius + float(pl.radio): continue
		seen += 1
		if wild.count(int(pl.i)) > int(LIMIT[pl.especie]): spare[int(pl.i)] = true
	var what := "ciervos ni jabalíes" if boar else "ciervos"
	if seen == 0: return "no hay %s en su zona: moverla hacia un manchón" % what
	if spare.is_empty(): return "deja %d ciervos por manchón%s para que crezcan" % [int(LIMIT.ciervo), (" y %d jabalíes por guarida" % int(LIMIT.jabali)) if boar else ""]
	var inside := 0
	var free := 0
	var calm := 0
	for id in wild.animals:
		var a: Dictionary = wild.animals[id]
		if not spare.has(int(a.lugar)) or Vector2(a.pos.x - center.x, a.pos.z - center.z).length() > radius: continue
		inside += 1
		if taken.has(id): continue
		free += 1
		if not state.is_valid() or not String(state.call(id)) in ["huye", "carga"]: calm += 1
	if inside == 0: return "los %s del manchón pastan fuera de su zona: acercala al manchón" % ("animales" if boar else "ciervos")
	if free == 0: return "otro cazador ya va por los de su zona"
	if calm == 0: return "los %s huyeron: espera que se calmen" % ("animales" if boar else "ciervos")
	return "los animales se alejaron: espera que vuelvan"

## Dónde pararse para tirarle a una presa en `prey` estando en `from` (puro): sobre la línea entre los
## dos, a `at_m` de la presa.
static func stalk_point(prey: Vector3, from: Vector3, at_m: float) -> Vector3:
	var dir := Vector2(from.x - prey.x, from.z - prey.z)
	if dir.length() < 0.01: dir = Vector2(1, 0)
	var q := Vector2(prey.x, prey.z) + dir.normalized() * at_m
	return Vector3(q.x, prey.y, q.y)

## Un cadáver para el cazador de la cabaña `site` (puro con la fauna): primero el que está en su mesa,
## después el más cerca de la cabaña dentro de su zona, que nadie lleve ni vaya a buscar (`taken`). Lo que
## cazó esta cabaña, donde esté (la auditoría del 6-dic: el ciervo huyó, cayó a 82 m con la zona de 55, el
## hambre le cortó el viaje y quedó tirado para siempre).
static func carcass_for(site: Dictionary, center: Vector3, radius: float, wild: Wildlife, taken: Dictionary) -> int:
	var best := -1
	var best_d := INF
	for id in wild.carcasses:
		var c: Dictionary = wild.carcasses[id]
		if taken.has(id) or int(c.por) >= 0: continue
		if int(c.get("mesa", -1)) == int(site.id): return id
		if int(c.get("mesa", -1)) >= 0: continue   # en la mesa de otra cabaña: es de ese cazador (el revisor)
		var mine := int(c.get("cabana", -1)) == int(site.id)
		if not mine and Vector2(c.pos.x - center.x, c.pos.z - center.z).length() > radius: continue
		var d := Vector2(c.pos.x - site.pos.x, c.pos.z - site.pos.z).length()
		if d < best_d:
			best_d = d
			best = id
	return best

## Dónde se para a carnear (puro): adelante de la mesa de su cabaña.
static func butcher_spot(site: Dictionary) -> Vector3:
	var info: Dictionary = Sites.BUILDINGS[site.tipo]
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * (Vector3(info.get("mesa", Vector3.ZERO)) + Vector3(0.0, 0.0, 0.6))   # afuera del alero, mirando a la mesa

## Cuánta carne y cuántas pieles da (puro).
static func yield_of(especie: String) -> Dictionary:
	return YIELD.get(especie, {"carne": 0, "piel": 0})
