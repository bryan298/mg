class_name Plan
extends RefCounted
## Los planes de la gente (puro, con tests; docs/ALDEANOS.md, 3.3): una lista de pasos
## simples que PeopleSim ejecuta en orden. Cada paso es un diccionario con datos puros, así
## un plan se guarda a mitad de camino y se retoma igual.
##
## Pasos (cada paso de la hoja de ruta suma los suyos, con su limpieza si se interrumpe en
## PeopleSim._drop: soltar reservas, devolver lo que lleva a la pila):
##   {"k": "ir", "x", "z", "que"}                  caminar hasta un punto
##   {"k": "esperar", "s", "que"}                  quedarse ahí `s` segundos de juego
##   {"k": "tomar", "pila", "s", "mx", "mz", "que"} agarrar una ración de una pila (8.1)
##   {"k": "comer", "s", "que"}                    comer la ración que lleva (8.1)
##   {"k": "beber", "s", "mx", "mz", "que"}        tomar agua del pozo o de un lago (8.1)
##   {"k": "dormir", "que"}                        dormir en su carpa hasta que sea de día (8.1)
##   {"k": "abrigarse", "s", "que"}                calentarse adentro de su choza o su carpa (8.2)
##   {"k": "partir", "obra", "s", "mx", "mz", "que"} partir ahí mismo el tronco que acaba de talar: la leña queda en la mano (11a; paso 11)
##   {"k": "guardar", "casa", "s", "mx", "mz", "que"} guardar en su casa la leña que trae (11a)
##   {"k": "rastrillar", "obra", "s", "mx", "mz", "que"} rastrillar un saco de sal de los estanques (11d)
##   {"k": "despensa", "casa", "tipo", "s", "mx", "mz", "que"} sacar una ración de la despensa de su casa (10a)
##   {"k": "llenar", "s", "mx", "mz", "que"}       llenar el balde en el pozo o el lago para la casa (10b)
##   ("beber" con "casa": un trago del agua de su casa, 10b)
## "tomar" puede llevar "n": cuántos saca de una vez (la leña, de a dos).
##   {"k": "plantar", "nodo", "s", "anim", "mx", "mz", "que", ["oficio"]}  planta un retoño en un lugar talado (replantar)
##   {"k": "trabajar", "nodo", "s", "anim", "mx", "mz", "que", ["oficio"]}  talar, picar o juntar lo
##                                                 marcado (9.1); con "oficio" (el id de su puesto,
##                                                 9.3), lo de la zona de su edificio, marcado o no
##   {"k": "dejar", "s", "mx", "mz", "que"}        dejar lo que trae en su pila (9.1)
##   {"k": "entregar", "obra", "s", "mx", "mz", "que"}  dejar el material en una obra (9.2)
##   {"k": "construir", "obra", "s", "mx", "mz", "que"} trabajar en una obra (9.2)
##   {"k": "carretilla", "obra", "accion", "s", "mx", "mz", "que"} sacar ("tomar") o dejar
##                                                 ("dejar") la carretilla del depósito o el granero (10·2)
##   {"k": "buey", "buey", "accion", "s", "mx", "mz", "que"} ponerle ("tomar") o sacarle ("dejar")
##                                                 el yugo a un buey del corral (10·3b)
##   {"k": "levantar", "muerto", "s", "mx", "mz", "que"} cargarse al hombro el cuerpo de un muerto (11.5·4c)
##   {"k": "enterrar", "muerto", "obra", "lugar", "s", "mx", "mz", "que"} cavar la tumba `lugar` del
##                                                 cementerio y enterrarlo; `lugar` -1: echarlo en la fosa común
## "ir" puede llevar "llegada": la caminata de los que llegan por mar, que no se corta (11.5·2).
## `que` es lo que se le cuenta al jugador ("pasea", "come queso"). `mx`/`mz`: hacia dónde
## mira mientras lo hace (la pila, el pozo).

const KINDS := ["ir", "esperar", "vigilar", "tomar", "comer", "beber", "dormir", "trabajar", "dejar", "entregar", "construir", "abrigarse", "partir", "guardar", "rastrillar", "despensa", "llenar", "guardar_sal", "salar", "campo", "trillar", "carretilla", "buey", "levantar", "enterrar", "cazar", "cargar_presa", "carnear", "pelear", "refugiarse", "caido", "rescatar", "acostar", "reposar", "curarse", "curar", "huerta", "paciente", "tocar_campana", "llenar_tinas", "curtir", "ponerse", "apisonar", "piedra_camino", "taller", "cargar_horno", "plantar", "carbonera", "secadero", "nasa", "corral", "equipar"]   # "guardar_cama" del Decider es un "reposar"
const BARROW_S: float = 1.2   ## sacar o dejar la carretilla en su lugar (s de juego)
const OX_S: float = 3.0       ## ponerle o sacarle el yugo al buey y engancharle la rastra (s de juego)

static func go_to(p: Vector3, what: String) -> Dictionary:
	return {"k": "ir", "x": snappedf(p.x, 0.01), "z": snappedf(p.z, 0.01), "que": what}

## `look_at`: hacia dónde mira mientras espera (la ronda de la plaza mira al medio); INF, a ningún lado.
static func wait(seconds: float, what: String, look_at: Vector3 = Vector3.INF) -> Dictionary:
	var st := {"k": "esperar", "s": snappedf(maxf(seconds, 0.0), 0.01), "que": what}
	if look_at != Vector3.INF:
		st["mx"] = snappedf(look_at.x, 0.01)
		st["mz"] = snappedf(look_at.z, 0.01)
	return st

static func take(pile: int, look_at: Vector3, what: String, n: int = 1) -> Dictionary:
	var st := {"k": "tomar", "pila": pile, "s": PeopleBalance.TAKE_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if n > 1: st["n"] = n
	return st

static func split(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "partir", "obra": site, "s": PeopleBalance.SPLIT_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## La siembra (docs/SIEMBRA.md): trabajar una franja de un campo (arar, sembrar o cosechar `cells`
## celdas), y trillar en la era una gavilla que trae.
static func farm(field: int, task: String, cells: int, look_at: Vector3, what: String, crop: String = "") -> Dictionary:
	return {"k": "campo", "campo": field, "tarea": task, "celdas": cells, "s": snappedf(float(PeopleBalance.FIELD_S.get(task, 4.0)) * cells, 0.01),
		"mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what, "cultivo": crop}   # el cultivo: qué gesto (la hoz o arrancar) y qué herramienta

static func thresh(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "trillar", "obra": site, "s": PeopleBalance.THRESH_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## El saladero (11e): deja la bolsa de sal adentro, y sala en la mesa el pescado fresco que trae.
static func store_salt(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "guardar_sal", "obra": site, "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func salt_fish(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "salar", "obra": site, "s": PeopleBalance.SALT_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func rake(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "rastrillar", "obra": site, "s": PeopleBalance.RAKE_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## `n` > 1 (o `kind` "leña" o "agua"): el mercader carga del puesto lo que lleva a una casa (10·4b).
## `load`: es la carga del mercader (lleva "n" aunque sea una; así no toma la ración que otro reservó).
static func take_home(home: int, kind: String, look_at: Vector3, what: String, n: int = 1, load: bool = false) -> Dictionary:
	var st := {"k": "despensa", "casa": home, "tipo": kind, "s": PeopleBalance.TAKE_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if load or n > 1 or kind in ["leña", "carbon", "agua"]: st["n"] = maxi(n, 1)
	return st

static func store_home(home: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "guardar", "casa": home, "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func eat(what: String) -> Dictionary:
	return {"k": "comer", "s": PeopleBalance.EAT_S, "que": what}

## `home` >= 0: toma un trago del agua de su casa (10b; solo tomar, no hay balde que subir).
static func drink(look_at: Vector3, what: String, home: int = -1, lake := false) -> Dictionary:
	var st := {"k": "beber", "s": PeopleBalance.PULL_S + PeopleBalance.SIP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if lake: st["lago"] = true   # del lago (12f)
	if home >= 0:
		st["casa"] = home
		st["s"] = PeopleBalance.SIP_S
	return st

## Llenar el balde en el pozo o en el lago para la casa (10b).
static func fill(look_at: Vector3, what: String, lake := false) -> Dictionary:
	var st := {"k": "llenar", "s": PeopleBalance.FILL_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if lake: st["lago"] = true   # el balde, del lago (12f)
	return st

static func sleep(what: String) -> Dictionary:
	return {"k": "dormir", "que": what}

static func warm_up(seconds: float, what: String) -> Dictionary:
	return {"k": "abrigarse", "s": snappedf(maxf(seconds, 0.0), 0.01), "que": what}

static func work(node: int, seconds: float, anim: String, look_at: Vector3, what: String, job: int = -1) -> Dictionary:
	var st := {"k": "trabajar", "nodo": node, "s": snappedf(seconds, 0.01), "anim": anim, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if job >= 0: st["oficio"] = job
	return st

## Planta un retoño en el lugar talado `node` (replantar): agachado, `seconds`.
static func plant(node: int, seconds: float, look_at: Vector3, what: String, job: int = -1) -> Dictionary:
	var st := {"k": "plantar", "nodo": node, "s": snappedf(seconds, 0.01), "anim": PeopleBalance.HARVEST.bayas.anim, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if job >= 0: st["oficio"] = job
	return st

## `pile` >= 0: en esa pila (la del almacén o el granero, 5.35); si no, en la más cerca de lo que lleva.
static func drop(look_at: Vector3, what: String, pile: int = -1) -> Dictionary:
	var st := {"k": "dejar", "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if pile >= 0: st["pila"] = pile
	return st

static func hand_over(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "entregar", "obra": site, "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Sacar ("tomar") o dejar ("dejar") la carretilla del edificio `site` (10·2).
static func barrow(site: int, action: String, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "carretilla", "obra": site, "accion": action, "s": BARROW_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Ponerle ("tomar") o sacarle ("dejar") el yugo al buey `ox` (10·3b).
static func ox(ox_id: int, action: String, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "buey", "buey": ox_id, "accion": action, "s": OX_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Cargarse al hombro el cuerpo del muerto `dead` (11.5·4c).
static func lift(dead: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "levantar", "muerto": dead, "s": Burials.LIFT_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Cavar la tumba `plot` del cementerio `site` y enterrar a `dead`; `plot` -1: echarlo en la fosa común `site`.
static func bury(dead: int, site: int, plot: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "enterrar", "muerto": dead, "obra": site, "lugar": plot, "s": Burials.DIG_S if plot >= 0 else Burials.THROW_S,
		"mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Cazar (12b): acercarse a la presa `prey` (un animal de Wildlife), acecharla y tirarle con el arco;
## `site`: su cabaña. Los tramos de acercarse se meten antes de este paso (`stalk`), así caminan por la malla.
static func hunt(prey: int, site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "cazar", "presa": prey, "obra": site, "fase": "", "tiros": 0, "tramos": 0, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Un tramo hacia la presa `prey` (que estaba en `prey_at`): agachado y despacio (`crouch`) o al paso.
## PeopleSim lo corta si la presa huye o se movió.
static func stalk(to: Vector3, prey: int, prey_at: Vector3, crouch: bool, what: String) -> Dictionary:
	var g := go_to(to, what)
	g["presa"] = prey
	g["ax"] = snappedf(prey_at.x, 0.01)
	g["az"] = snappedf(prey_at.z, 0.01)
	if crouch:
		g["lento"] = Hunting.STALK_SLOW
		g["anim"] = "acechar"
	return g

## Los lobos (12c). Huir corriendo a `door` (la puerta de una casa o de una carpa): un "ir" más rápido
## que no se corta.
const FLEE_PACE: float = 1.75   ## corre a tanto de su paso
static func flee(door: Vector3, what: String) -> Dictionary:
	var g := go_to(door, what)
	g["corre"] = FLEE_PACE
	g["huye"] = true
	return g

## Se aleja a paso ligero de un jabalí que le gruñe (12c-2): no corre (no es una huida), pero no se queda.
const BACK_OFF_PACE: float = 1.3
static func back_off(to: Vector3, what: String) -> Dictionary:
	var g := go_to(to, what)
	g["corre"] = BACK_OFF_PACE
	g["aleja"] = true
	return g

## Adentro de la casa `home` (-1: su carpa) hasta que los lobos se vayan: no se lo ve. `door`: la puerta
## (si no llegó hasta ahí, no se esconde).
static func shelter(home: int, seconds: float, what: String, door: Vector3 = Vector3.INF, bell: int = -1) -> Dictionary:
	var st := {"k": "refugiarse", "casa": home, "s": snappedf(seconds, 0.01), "que": what}
	if bell >= 0: st["campana"] = bell   # por la campana (12c-3): adentro mientras suene
	if door != Vector3.INF:
		st["x"] = snappedf(door.x, 0.01)
		st["z"] = snappedf(door.z, 0.01)
	return st

## La curtiduría (12e): vuelca el balde en las tinas; curte la piel que trae (raspar, remojar y coser el
## abrigo); y el que agarró un abrigo de la pila se lo pone.
static func pour_vats(obra: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "llenar_tinas", "obra": obra, "s": 2.5, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
static func tan_hide(obra: int, look_at: Vector3, seconds: float, what: String) -> Dictionary:
	return {"k": "curtir", "obra": obra, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
static func wear(what: String) -> Dictionary:
	return {"k": "ponerse", "s": 3.0, "que": what}

## Toca la campana `obra` desde la soga (12c-3), mirando a `look_at`, durante `seconds`.
static func ring_bell(obra: int, look_at: Vector3, seconds: float, what: String) -> Dictionary:
	return {"k": "tocar_campana", "obra": obra, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Defenderse del lobo `wolf` con lo que tiene en la mano (el hacha, el pico, la pala, el martillo).
static func fight(wolf: int, tool: String, what: String) -> Dictionary:
	return {"k": "pelear", "lobo": wolf, "herramienta": tool, "que": what}

## Tendido en el suelo, malherido: no puede más (PeopleSim lo desangra hasta que lo levanten).
static func fallen(what: String) -> Dictionary:
	return {"k": "caido", "que": what}

## Levantar al caído `who` y cargarlo al hombro.
static func rescue(who: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "rescatar", "herido": who, "s": 3.0, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Acostarlo en la casa `home` (-1: la carpa) para que se reponga.
static func lay_down(who: int, home: int, what: String, bed: int = -1) -> Dictionary:
	var st := {"k": "acostar", "herido": who, "casa": home, "s": 3.0, "que": what}
	if bed >= 0: st["cama"] = bed   # una cama de la curandera (12d)
	return st

## La curandera (12d). El herido, sentado a la mesa de la choza `site`, espera que lo curen (a lo sumo `seconds`).
static func await_care(site: int, look_at: Vector3, seconds: float, what: String) -> Dictionary:
	return {"k": "curarse", "obra": site, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## La curandera le cura la herida a `who` (sentado a su mesa o en una de sus camas).
static func treat(who: int, site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "curar", "paciente": who, "obra": site, "s": Healing.TREAT_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Junta un atado de hierbas de la huerta de su choza.
static func garden(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "huerta", "obra": site, "s": Healing.HERB_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## En la cama `bed` de la choza de la curandera: se repone cuidado (adentro: no se lo ve).
static func patient(site: int, bed: int, seconds: float, what: String) -> Dictionary:
	return {"k": "paciente", "obra": site, "cama": bed, "s": snappedf(seconds, 0.01), "que": what}

## En cama, herido: se repone más rápido que caminando (no se lo ve).
## Vigilar desde la torre `site` (8-dic, Watchtower): arriba (`top`, donde se lo dibuja), `seconds`; le tira al
## lobo o al jabalí que entre en su alcance.
static func watch(site: int, top: Vector3, seconds: float, what: String) -> Dictionary:
	return {"k": "vigilar", "obra": site, "s": snappedf(maxf(seconds, 0.0), 0.01), "ax": snappedf(top.x, 0.01), "ay": snappedf(top.y, 0.01), "az": snappedf(top.z, 0.01), "que": what}

static func rest(seconds: float, what: String) -> Dictionary:
	return {"k": "reposar", "s": snappedf(seconds, 0.01), "que": what}

## Cargarse al hombro la presa cazada `prey` (12b).
static func lift_prey(prey: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "cargar_presa", "presa": prey, "s": Hunting.LIFT_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Carnear la presa `prey` en la mesa de la cabaña `site` (12b): carne a su pila y la piel apilada.
static func butcher(site: int, prey: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "carnear", "obra": site, "presa": prey, "s": Hunting.BUTCHER_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func build(site: int, seconds: float, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "construir", "obra": site, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Apisona un tramo de camino (13a): `a`, dónde empieza el tramo (si un cruce partió el camino
## mientras tanto, no apisona otro pedazo: Roads.work).
## `level`: el nivel al que se lleva el tramo (13c: 0 apisona con la pala, 1 echa la grava, 2 asienta el
## empedrado con el martillo).
static func tamp(road: int, tramo: int, a: float, seconds: float, look_at: Vector3, what: String, level: int = 0) -> Dictionary:
	return {"k": "apisonar", "camino": road, "tramo": tramo, "a": snappedf(a, 0.001), "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what, "nivel": level}

## Carga en el horno de un taller (Crafts) la leña que trae.
static func fuel(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "cargar_horno", "obra": site, "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Trabaja en la mesa de un taller (Crafts): con lo que trae en la mano (o sin nada: la cantera, el
## barrero), `seconds` segundos, y deja lo que sale en la pila del taller.
static func craft(site: int, look_at: Vector3, seconds: float, what: String, tool: String = "martillo") -> Dictionary:
	return {"k": "taller", "obra": site, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what, "herramienta": tool}

## Se cuelga el arco o llena el carcaj con lo que trae en la mano (7-dic, Archery).
static func equip(what: String) -> Dictionary:
	return {"k": "equipar", "s": 2.0, "que": what}

## El gallinero y el corral de cabras (7-dic, Livestock): `action` es "recoger" (los huevos o la leche) o "alimentar"
## (echa lo que trae en el comedero).
static func pen(site: int, look_at: Vector3, action: String, seconds: float, what: String) -> Dictionary:
	return {"k": "corral", "obra": site, "accion": action, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## La carbonera (7-dic, Charcoal): `action` es "apilar" (la leña que trae), "prender", "vigilar" o "abrir".
## Revisa una nasa (saca las anguilas) o la repara con lino (10-dic, Traps).
static func trap(site: int, look_at: Vector3, action: String, seconds: float, what: String) -> Dictionary:
	return {"k": "nasa", "obra": site, "accion": action, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Cuelga el pescado fresco o descuelga el seco en el secadero (10-dic, Drying).
static func drying(site: int, look_at: Vector3, action: String, seconds: float, what: String) -> Dictionary:
	return {"k": "secadero", "obra": site, "accion": action, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func charcoal(site: int, look_at: Vector3, action: String, seconds: float, what: String) -> Dictionary:
	return {"k": "carbonera", "obra": site, "accion": action, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

## Deja la piedra que lleva al borde de un tramo de camino que se mejora (13c). `a`: dónde empezaba el
## tramo al elegirlo (si un cruce lo partió, no la deja en otro pedazo).
static func road_stone(road: int, tramo: int, a: float, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "piedra_camino", "camino": road, "tramo": tramo, "a": snappedf(a, 0.001), "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func target(st: Dictionary) -> Vector2:
	return Vector2(SaveGame.num(st, "x"), SaveGame.num(st, "z"))

## Hacia dónde mira mientras hace el paso (Vector2.INF si no importa).
static func facing(st: Dictionary) -> Vector2:
	if not st.has("mx"): return Vector2.INF
	return Vector2(SaveGame.num(st, "mx"), SaveGame.num(st, "mz"))

## Lo que está haciendo, en palabras.
static func describe(st: Dictionary) -> String:
	if st.is_empty(): return "pensando qué hacer"
	return SaveGame.text(st, "que", "?")

## Un plan leído de una partida: solo los pasos que se entienden, con sus números.
static func sanitize(raw) -> Array:
	var out: Array = []
	if not raw is Array: return out
	for st in raw:
		if not st is Dictionary or not SaveGame.text(st, "k") in KINDS: continue
		var face := Vector3(SaveGame.num(st, "mx"), 0.0, SaveGame.num(st, "mz"))
		var before := out.size()
		_sanitize_step(st, face, out)
		if out.size() > before: _keep_extras(st, out[out.size() - 1])
	return out

## Lo que un paso guardado puede traer de más y su constructora no pone (8-dic, la fase 4 de Gemini: se perdía al
## cargar, y con eso el abrigo del herido en una casa ajena, la pila del mercader y las marcas de los arreglos de hoy).
const EXTRA_FLAGS := ["lejos", "pausa", "cuna", "fuego", "apunta", "suelo", "raso"]
const EXTRA_IDS := ["casa", "pila"]
static func _keep_extras(raw: Dictionary, st: Dictionary) -> void:
	for f in EXTRA_FLAGS:
		if raw.get(f, false) == true: st[f] = true
	for f in EXTRA_IDS:
		if raw.has(f) and not st.has(f):
			var v := SaveGame.whole(raw, f, -1)
			if v >= 0: st[f] = v

## Un paso guardado, con su constructora (lo de cada tipo; _keep_extras suma lo de más).
static func _sanitize_step(st: Dictionary, face: Vector3, out: Array) -> void:
	match st.k:
		"ir":
			var g := go_to(Vector3(SaveGame.num(st, "x"), 0.0, SaveGame.num(st, "z")), SaveGame.text(st, "que", "camina"))
			if st.get("llegada", false) == true: g["llegada"] = true   # la caminata de los que llegan por mar (11.5·2)
			if st.get("huye", false) == true: g = flee(Vector3(g.x, 0.0, g.z), String(g.que))   # huyendo de los lobos (12c)
			elif st.get("aleja", false) == true: g = back_off(Vector3(g.x, 0.0, g.z), String(g.que))   # alejándose de un jabalí (12c-2)
			elif st.has("corre"): g["corre"] = clampf(SaveGame.num(st, "corre", 1.0), 0.5, 2.0)   # a paso ligero (la campana, 12c-3)
			if st.has("presa"):   # un tramo de la caza (12b)
				g = stalk(Vector3(g.x, 0.0, g.z), SaveGame.whole(st, "presa", -1), Vector3(SaveGame.num(st, "ax"), 0.0, SaveGame.num(st, "az")), st.has("lento"), String(g.que))
			out.append(g)
		"esperar":
			var w := wait(SaveGame.num(st, "s"), SaveGame.text(st, "que", "espera"), face if st.has("mx") else Vector3.INF)
			if st.get("duelo", false) == true: w["duelo"] = true   # junto a la tumba, arrodillado (11.5·4d)
			if st.get("vigila", false) == true: w["vigila"] = true   # el cazador junto a la campana (12c-3)
			out.append(w)
		"tomar": out.append(take(SaveGame.whole(st, "pila", -1), face, SaveGame.text(st, "que", "agarra comida"), clampi(SaveGame.whole(st, "n", 1), 1, 40)))   # con la carretilla, hasta 24
		"apisonar": out.append(tamp(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), SaveGame.num(st, "a", -1.0), clampf(SaveGame.num(st, "s"), 0.0, 600.0), face, SaveGame.text(st, "que", "apisona el camino"), clampi(SaveGame.whole(st, "nivel", 0), 0, 2)))
		"cargar_horno": out.append(fuel(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "carga leña en el horno")))
		"equipar": out.append(equip(SaveGame.text(st, "que", "se cuelga el arco")))
		"vigilar":
			var post := watch(SaveGame.whole(st, "obra", -1), Vector3(SaveGame.num(st, "ax"), SaveGame.num(st, "ay"), SaveGame.num(st, "az")), clampf(SaveGame.num(st, "s", 30.0), 0.0, 600.0), SaveGame.text(st, "que", "vigila desde la torre"))
			if st.has("tiro"): post["tiro"] = clampf(SaveGame.num(st, "tiro"), 0.0, Hunting.DRAW_S)
			out.append(post)
		"corral":
			var pact := SaveGame.text(st, "accion")
			if pact in ["recoger", "alimentar"]: out.append(pen(SaveGame.whole(st, "obra", -1), face, pact, clampf(SaveGame.num(st, "s"), 0.0, 600.0), SaveGame.text(st, "que", "atiende a los animales")))
		"nasa":   # 10-dic, Traps
			var tact := SaveGame.text(st, "accion")
			if tact in ["revisar", "reparar"]: out.append(trap(SaveGame.whole(st, "obra", -1), face, tact, clampf(SaveGame.num(st, "s"), 0.0, 600.0), SaveGame.text(st, "que", "revisa la nasa")))
		"secadero":   # 10-dic, Drying
			var dact := SaveGame.text(st, "accion")
			if dact in ["colgar", "descolgar"]: out.append(drying(SaveGame.whole(st, "obra", -1), face, dact, clampf(SaveGame.num(st, "s"), 0.0, 600.0), SaveGame.text(st, "que", "trabaja en el secadero")))
		"carbonera":
			var act := SaveGame.text(st, "accion")
			if act in ["apilar", "prender", "vigilar", "abrir"]: out.append(charcoal(SaveGame.whole(st, "obra", -1), face, act, clampf(SaveGame.num(st, "s"), 0.0, 600.0), SaveGame.text(st, "que", "trabaja en la carbonera")))
		"taller": out.append(craft(SaveGame.whole(st, "obra", -1), face, clampf(SaveGame.num(st, "s"), 0.0, 600.0), SaveGame.text(st, "que", "trabaja en el taller"), SaveGame.text(st, "herramienta", "martillo")))
		"piedra_camino": out.append(road_stone(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), SaveGame.num(st, "a", -1.0), face, SaveGame.text(st, "que", "deja la piedra junto al camino")))
		"partir": out.append(split(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "parte leña")))
		"rastrillar": out.append(rake(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "rastrilla sal")))
		"guardar_sal": out.append(store_salt(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "guarda la sal")))
		"salar": out.append(salt_fish(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "sala el pescado")))
		"campo":
			var task := SaveGame.text(st, "tarea")
			if task in PeopleBalance.FIELD_S: out.append(farm(SaveGame.whole(st, "campo", -1), task, clampi(SaveGame.whole(st, "celdas", 1), 1, 100), face, SaveGame.text(st, "que", "trabaja el campo"), SaveGame.text(st, "cultivo", "")))
		"trillar": out.append(thresh(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "trilla")))
		"despensa":
			var kind := SaveGame.text(st, "tipo")
			if PeopleBalance.FOODS.has(kind) or kind in ["leña", "carbon", "agua"]:
				out.append(take_home(SaveGame.whole(st, "casa", -1), kind, face, SaveGame.text(st, "que", "agarra comida de la despensa"), clampi(SaveGame.whole(st, "n", 1), 1, 24), st.has("n")))
		"guardar": out.append(store_home(SaveGame.whole(st, "casa", -1), face, SaveGame.text(st, "que", "guarda leña")))
		"comer": out.append(eat(SaveGame.text(st, "que", "come")))
		"beber": out.append(drink(face, SaveGame.text(st, "que", "toma agua"), SaveGame.whole(st, "casa", -1), st.get("lago", false) == true))
		"llenar": out.append(fill(face, SaveGame.text(st, "que", "llena el balde"), st.get("lago", false) == true))
		"dormir":
			var nap := sleep(SaveGame.text(st, "que", "duerme"))
			if st.get("suelo", false) == true: nap["suelo"] = true   # el que duerme donde está (7-dic)
			if st.get("raso", false) == true: nap["raso"] = true   # al raso, en su manta (8-dic)
			if st.has("mx"):   # hacia dónde mira, acostado en ronda (el revisor: al cargar se perdía)
				nap["mx"] = face.x
				nap["mz"] = face.z
			out.append(nap)
		"abrigarse":
			var warm := warm_up(SaveGame.num(st, "s", PeopleBalance.WARM_UP_MAX_S), SaveGame.text(st, "que", "se calienta"))
			if st.get("raso", false) == true: warm["raso"] = true
			out.append(warm)
		"trabajar":
			var anim := SaveGame.text(st, "anim", "talar")
			var known: Array = PeopleBalance.HARVEST.values().map(func(h): return String(h.anim))   # talar, juntar, pescar…: lo que se cosecha
			out.append(work(SaveGame.whole(st, "nodo", -1), SaveGame.num(st, "s", 10.0), anim if anim in known else "talar", face, SaveGame.text(st, "que", "trabaja"), SaveGame.whole(st, "oficio", -1)))
		"plantar": out.append(plant(SaveGame.whole(st, "nodo", -1), SaveGame.num(st, "s", PeopleBalance.PLANT_S), face, SaveGame.text(st, "que", "planta un retoño"), SaveGame.whole(st, "oficio", -1)))
		"dejar": out.append(drop(face, SaveGame.text(st, "que", "deja lo que trae")))
		"entregar": out.append(hand_over(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "deja material en la obra")))
		"levantar": out.append(lift(SaveGame.whole(st, "muerto", -1), face, SaveGame.text(st, "que", "levanta un cuerpo")))
		"enterrar": out.append(bury(SaveGame.whole(st, "muerto", -1), SaveGame.whole(st, "obra", -1), clampi(SaveGame.whole(st, "lugar", -1), -1, 999), face, SaveGame.text(st, "que", "entierra a un muerto")))
		"cazar":
			var h := hunt(SaveGame.whole(st, "presa", -1), SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "caza"))
			h["tiros"] = clampi(SaveGame.whole(st, "tiros", 0), 0, Hunting.MAX_SHOTS)
			h["tramos"] = clampi(SaveGame.whole(st, "tramos", 0), 0, Hunting.MAX_APPROACH)
			if st.get("mato", false) == true: h["mato"] = true
			if st.get("defensa", false) == true: h["defensa"] = true   # el cazador que defiende (el revisor: se perdía al cargar)
			out.append(h)
		"refugiarse":
			var hide := shelter(SaveGame.whole(st, "casa", -1), SaveGame.num(st, "s", 30.0), SaveGame.text(st, "que", "se refugia"), Vector3(SaveGame.num(st, "x"), 0.0, SaveGame.num(st, "z")) if st.has("x") else Vector3.INF, SaveGame.whole(st, "campana", -1))
			if st.get("raso", false) == true: hide["raso"] = true   # sin casa, en el campamento a la vista (8-dic)
			out.append(hide)
		"llenar_tinas": out.append(pour_vats(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "llena las tinas")))
		"curtir": out.append(tan_hide(SaveGame.whole(st, "obra", -1), face, SaveGame.num(st, "s", 90.0), SaveGame.text(st, "que", "curte una piel")))
		"ponerse": out.append(wear(SaveGame.text(st, "que", "se pone el abrigo")))
		"tocar_campana": out.append(ring_bell(SaveGame.whole(st, "obra", -1), face, SaveGame.num(st, "s", 12.0), SaveGame.text(st, "que", "toca la campana")))
		"pelear": out.append(fight(SaveGame.whole(st, "lobo", -1), SaveGame.text(st, "herramienta", "hacha"), SaveGame.text(st, "que", "se defiende")))
		"caido": out.append(fallen(SaveGame.text(st, "que", "está tendido, malherido")))
		"rescatar": out.append(rescue(SaveGame.whole(st, "herido", -1), face, SaveGame.text(st, "que", "levanta a un herido")))
		"acostar": out.append(lay_down(SaveGame.whole(st, "herido", -1), SaveGame.whole(st, "casa", -1), SaveGame.text(st, "que", "lo acuesta"), SaveGame.whole(st, "cama", -1)))
		"reposar":
			var lay := rest(SaveGame.num(st, "s", 60.0), SaveGame.text(st, "que", "repone sus heridas"))
			if st.get("raso", false) == true: lay["raso"] = true
			if st.has("mx"):
				lay["mx"] = face.x
				lay["mz"] = face.z
			out.append(lay)
		"curarse": out.append(await_care(SaveGame.whole(st, "obra", -1), face, SaveGame.num(st, "s", Healing.WAIT_S), SaveGame.text(st, "que", "espera a la curandera")))
		"curar": out.append(treat(SaveGame.whole(st, "paciente", -1), SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "cura una herida")))
		"huerta": out.append(garden(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "junta hierbas")))
		"paciente": out.append(patient(SaveGame.whole(st, "obra", -1), clampi(SaveGame.whole(st, "cama", 0), 0, 9), SaveGame.num(st, "s", 60.0), SaveGame.text(st, "que", "se repone en la choza de la curandera")))
		"cargar_presa": out.append(lift_prey(SaveGame.whole(st, "presa", -1), face, SaveGame.text(st, "que", "carga la presa")))
		"carnear": out.append(butcher(SaveGame.whole(st, "obra", -1), SaveGame.whole(st, "presa", -1), face, SaveGame.text(st, "que", "carnea")))
		"construir": out.append(build(SaveGame.whole(st, "obra", -1), SaveGame.num(st, "s", Sites.BUILD_CHUNK), face, SaveGame.text(st, "que", "construye")))
		"carretilla":
			var action := SaveGame.text(st, "accion")
			if action in ["tomar", "dejar"]: out.append(barrow(SaveGame.whole(st, "obra", -1), action, face, SaveGame.text(st, "que", "la carretilla")))
		"buey":
			var action := SaveGame.text(st, "accion")
			if action in ["tomar", "dejar"]: out.append(ox(SaveGame.whole(st, "buey", -1), action, face, SaveGame.text(st, "que", "el buey")))
