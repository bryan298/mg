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
##   {"k": "trabajar", "nodo", "s", "anim", "mx", "mz", "que", ["oficio"]}  talar, picar o juntar lo
##                                                 marcado (9.1); con "oficio" (el id de su puesto,
##                                                 9.3), lo de la zona de su edificio, marcado o no
##   {"k": "dejar", "s", "mx", "mz", "que"}        dejar lo que trae en su pila (9.1)
##   {"k": "entregar", "obra", "s", "mx", "mz", "que"}  dejar el material en una obra (9.2)
##   {"k": "construir", "obra", "s", "mx", "mz", "que"} trabajar en una obra (9.2)
## `que` es lo que se le cuenta al jugador ("pasea", "come queso"). `mx`/`mz`: hacia dónde
## mira mientras lo hace (la pila, el pozo).

const KINDS := ["ir", "esperar", "tomar", "comer", "beber", "dormir", "trabajar", "dejar", "entregar", "construir", "abrigarse"]

static func go_to(p: Vector3, what: String) -> Dictionary:
	return {"k": "ir", "x": snappedf(p.x, 0.01), "z": snappedf(p.z, 0.01), "que": what}

static func wait(seconds: float, what: String) -> Dictionary:
	return {"k": "esperar", "s": snappedf(maxf(seconds, 0.0), 0.01), "que": what}

static func take(pile: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "tomar", "pila": pile, "s": PeopleBalance.TAKE_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func eat(what: String) -> Dictionary:
	return {"k": "comer", "s": PeopleBalance.EAT_S, "que": what}

static func drink(look_at: Vector3, what: String) -> Dictionary:
	return {"k": "beber", "s": PeopleBalance.PULL_S + PeopleBalance.SIP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func sleep(what: String) -> Dictionary:
	return {"k": "dormir", "que": what}

static func warm_up(seconds: float, what: String) -> Dictionary:
	return {"k": "abrigarse", "s": snappedf(maxf(seconds, 0.0), 0.01), "que": what}

static func work(node: int, seconds: float, anim: String, look_at: Vector3, what: String, job: int = -1) -> Dictionary:
	var st := {"k": "trabajar", "nodo": node, "s": snappedf(seconds, 0.01), "anim": anim, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}
	if job >= 0: st["oficio"] = job
	return st

static func drop(look_at: Vector3, what: String) -> Dictionary:
	return {"k": "dejar", "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func hand_over(site: int, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "entregar", "obra": site, "s": PeopleBalance.DROP_S, "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

static func build(site: int, seconds: float, look_at: Vector3, what: String) -> Dictionary:
	return {"k": "construir", "obra": site, "s": snappedf(seconds, 0.01), "mx": snappedf(look_at.x, 0.01), "mz": snappedf(look_at.z, 0.01), "que": what}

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
		match st.k:
			"ir": out.append(go_to(Vector3(SaveGame.num(st, "x"), 0.0, SaveGame.num(st, "z")), SaveGame.text(st, "que", "camina")))
			"esperar": out.append(wait(SaveGame.num(st, "s"), SaveGame.text(st, "que", "espera")))
			"tomar": out.append(take(SaveGame.whole(st, "pila", -1), face, SaveGame.text(st, "que", "agarra comida")))
			"comer": out.append(eat(SaveGame.text(st, "que", "come")))
			"beber": out.append(drink(face, SaveGame.text(st, "que", "toma agua")))
			"dormir": out.append(sleep(SaveGame.text(st, "que", "duerme")))
			"abrigarse": out.append(warm_up(SaveGame.num(st, "s", PeopleBalance.WARM_UP_MAX_S), SaveGame.text(st, "que", "se calienta")))
			"trabajar":
				var anim := SaveGame.text(st, "anim", "talar")
				out.append(work(SaveGame.whole(st, "nodo", -1), SaveGame.num(st, "s", 10.0), anim if anim in ["talar", "Take_2"] else "talar", face, SaveGame.text(st, "que", "trabaja"), SaveGame.whole(st, "oficio", -1)))
			"dejar": out.append(drop(face, SaveGame.text(st, "que", "deja lo que trae")))
			"entregar": out.append(hand_over(SaveGame.whole(st, "obra", -1), face, SaveGame.text(st, "que", "deja material en la obra")))
			"construir": out.append(build(SaveGame.whole(st, "obra", -1), SaveGame.num(st, "s", Sites.BUILD_CHUNK), face, SaveGame.text(st, "que", "construye")))
	return out
