class_name Deposits
extends RefCounted
## Los yacimientos (7-dic, pedido del usuario: "minas de arcilla, de piedra, que tienen una cantidad límite antes de
## agotarse", y las de hierro con "poquito metal"). Como en Manor Lords, donde una veta normal trae unas 200 unidades y
## se agota (la rica, con la mina profunda, no: eso es para después). Lo que queda vive en el SUELO, no en el edificio:
## una segunda cantera sobre las mismas rocas saca del mismo yacimiento (si viviera en el edificio, poner otra lo
## renovaba y nunca se agotaba nada).
##
## Un yacimiento es {tipo: "piedra"|"arcilla"|"hierro", pos, queda, inicial}. Las vetas de hierro salen de la semilla
## (plan_veins: junto a las rocas, lejos del campamento, separadas); los de piedra y arcilla nacen la primera vez que
## una cantera o un barrero saca algo ahí (`bind`), y los que se pongan después a menos de su radio sacan del mismo.
## Las partidas viejas: sus canteras y barreros arrancan con el yacimiento entero.
## Qué yacimiento usa cada edificio: `Sites.BUILDINGS[tipo].yacimiento`. Los números son PROPUESTOS (medido: una aldea
## de 84 días sacó 64 piedras y 54 de arcilla).

## El radio de la piedra y el de la arcilla son los mismos con que la cantera ve las rocas (Crafts.ROCKS_M) y el barrero la
## orilla (Crafts.SHORE_M): con uno más chico, una cantera a un metro de más veía las mismas rocas y arrancaba un yacimiento
## nuevo entero (el revisor, 7-dic).
const KINDS := {
	"piedra": {"inicial": 120, "radio": 35.0, "que": "las rocas de la cantera"},
	"arcilla": {"inicial": 100, "radio": 22.0, "que": "el barro del barrero"},
	"hierro": {"inicial": 0, "radio": 14.0, "que": "la veta de hierro"},
}
const VEINS: int = 5              ## las vetas de hierro de una isla
const VEIN_MIN: int = 40          ## lo que trae cada una (poquito: la mina se agota)
const VEIN_MAX: int = 60
const VEIN_FROM_CAMP: float = 70.0    ## no al lado del campamento: hay que ir a buscarlas
const VEIN_APART: float = 60.0        ## entre una y otra
const VEIN_NEIGHBORS: int = 2         ## junto a rocas: la roca elegida tiene por lo menos tantas otras a VEIN_CLUSTER_M
const VEIN_CLUSTER_M: float = 20.0
const VEIN_OFFSET: float = 4.0        ## la veta, al costado de su roca (hacia afuera del grupo): no encima
const VEIN_NEAR: Vector2 = Vector2(70.0, 180.0)   ## por lo menos VEIN_NEAR_N vetas a esta distancia del campamento (si hay rocas ahí):
const VEIN_NEAR_N: int = 2                        ## a 30 m por hora de juego, más lejos eran 8 a 16 horas de camino (verifica_vetas, 7-dic)

var list: Array = []              ## [{tipo, pos, queda, inicial}]

## El radio de un tipo de yacimiento: el que pone otro edificio a menos de esto saca del mismo.
static func radius(tipo: String) -> float:
	return float(KINDS.get(tipo, {}).get("radio", 20.0))

## Qué yacimiento usa un tipo de edificio ("" si ninguno).
static func kind_of(building: String) -> String:
	return String(Sites.BUILDINGS.get(building, {}).get("yacimiento", ""))

## El yacimiento de `tipo` más cerca de `pos` a menos de `r` (-1 si no hay). `with_left`: solo los que tienen algo.
func find(tipo: String, pos: Vector3, r: float, with_left: bool = false) -> int:
	var best := -1
	var best_d := INF
	for i in list.size():
		var d: Dictionary = list[i]
		if String(d.tipo) != tipo or (with_left and int(d.queda) <= 0): continue
		var dd := Vector2((d.pos as Vector3).x - pos.x, (d.pos as Vector3).z - pos.z).length()
		if dd <= r and dd < best_d:
			best = i
			best_d = dd
	return best

## Agrega uno (las vetas al armar la isla; los de piedra y arcilla en `bind`). Devuelve su índice.
func add(tipo: String, pos: Vector3, amount: int) -> int:
	list.append({"tipo": tipo, "pos": pos, "queda": amount, "inicial": amount})
	return list.size() - 1

## El yacimiento que le toca a una obra en `pos` sin haberse atado (puro): el más cerca de su tipo a menos del radio al
## que le quede algo; si todos los del radio están agotados, el más cerca (agotado); si no hay ninguno, -1. Primero los
## que tienen algo: con uno agotado a 10 m y otro entero a 25, se ataba al agotado y quedaba muerta (el revisor, 7-dic).
func pick(tipo: String, pos: Vector3) -> int:
	var i := find(tipo, pos, radius(tipo), true)
	return i if i >= 0 else find(tipo, pos, radius(tipo))

## El yacimiento del que saca la obra `s` (lo anota en `s.yac`): el que ya tenía, el que le toca (`pick`) o, para piedra
## y arcilla sin ninguno en el radio, uno nuevo entero. -1 si no hay (una mina sin veta: no se puede poner).
func bind(s: Dictionary) -> int:
	var tipo := kind_of(String(s.get("tipo", "")))
	if tipo == "": return -1
	var have := int(s.get("yac", -1))
	if have >= 0 and have < list.size() and String(list[have].tipo) == tipo: return have
	var i := pick(tipo, s.pos)
	if i < 0 and int(KINDS[tipo].inicial) > 0: i = add(tipo, s.pos, int(KINDS[tipo].inicial))
	if i >= 0: s["yac"] = i
	return i

## Lo que le queda a la obra `s` para sacar (sin anotar nada): la de su yacimiento o, si todavía no sacó nada, la del
## que va a usar (o uno entero de piedra o arcilla).
func left_for(s: Dictionary) -> int:
	var tipo := kind_of(String(s.get("tipo", "")))
	if tipo == "": return 0
	var have := int(s.get("yac", -1))
	if have >= 0 and have < list.size() and String(list[have].tipo) == tipo: return int(list[have].queda)
	var i := pick(tipo, s.pos)
	return int(list[i].queda) if i >= 0 else int(KINDS[tipo].inicial)

## Saca hasta `n` del yacimiento `i`. Devuelve cuánto sacó.
func take(i: int, n: int) -> int:
	if i < 0 or i >= list.size() or n <= 0: return 0
	var got := mini(n, int(list[i].queda))
	list[i].queda = int(list[i].queda) - got
	return got

## Por qué espera la obra con el yacimiento agotado (puro).
static func empty_why(tipo: String) -> String:
	match tipo:
		"piedra": return "se agotaron las rocas de la cantera: va junto a otras rocas"
		"arcilla": return "se agotó el barro: el barrero va en otra orilla"
		"hierro": return "se agotó la veta de hierro: la mina va junto a otra veta"
	return "se agotó el yacimiento"

## El aviso, una vez, cuando se agota (puro).
static func exhausted_text(tipo: String) -> String:
	match tipo:
		"piedra": return "Se agotaron las rocas de la cantera: ponela junto a otras rocas."
		"arcilla": return "Se agotó el barro del barrero: ponelo en otra orilla."
		"hierro": return "Se agotó la veta de hierro: la mina se quedó sin mineral. Buscá otra veta."
	return "Se agotó un yacimiento."

## Lo que dice la ficha (puro): cuánto le queda.
static func left_text(tipo: String, left: int, inicial: int) -> String:
	var item := String(Stocks.catalog({"piedra": "piedra", "arcilla": "arcilla", "hierro": "mineral"}.get(tipo, tipo)).get("nombre", tipo))
	if left <= 0: return "Agotado: no queda nada que sacar."
	return "Le queda %s para %d de %s (de %d)." % ["el yacimiento" if tipo != "hierro" else "la veta", left, item, inicial] if inicial > 0 else "Le quedan %d de %s." % [left, item]

## Dónde van las vetas de hierro (puro, con la semilla): junto a rocas que tengan por lo menos VEIN_NEIGHBORS otras a
## VEIN_CLUSTER_M, a más de VEIN_FROM_CAMP del campamento, separadas VEIN_APART entre sí; la veta, VEIN_OFFSET al costado
## de su roca, hacia afuera del grupo. Primero VEIN_NEAR_N a la distancia VEIN_NEAR (las primeras vetas no pueden quedar a
## medio día de camino); después, de cualquier lado. `can_mine` (pos → bool): si al lado entra una mina (el que arma la
## isla mira el agua y la pendiente: las rocas suelen estar en laderas). Devuelve [[pos, cantidad], …].
static func plan_veins(rocks: Array, camp: Vector3, seed: int, count: int = VEINS, can_mine: Callable = Callable()) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, "vetas_hierro"])
	var near: Array = []    ## a la distancia VEIN_NEAR: alcanza con una roca (cerca del campamento casi no hay grupos)
	var cands: Array = []   ## de cualquier lado: junto a un grupo de rocas
	for r in rocks:
		var p: Vector3 = r
		var dist := Vector2(p.x - camp.x, p.z - camp.z).length()
		if dist < VEIN_FROM_CAMP: continue
		var around: Array = rocks.filter(func(q): return q != p and Vector2((q as Vector3).x - p.x, (q as Vector3).z - p.z).length() <= VEIN_CLUSTER_M)
		var away := Vector3(p.x - camp.x, 0.0, p.z - camp.z)   # sin grupo: hacia afuera del campamento
		if not around.is_empty():
			var c := Vector3.ZERO
			for q in around: c += q
			c /= float(around.size())
			away = Vector3(p.x - c.x, 0.0, p.z - c.z)
		if away.length() < 0.01: away = Vector3(1, 0, 0)
		var at := p + away.normalized() * VEIN_OFFSET
		if dist >= VEIN_NEAR.x and dist <= VEIN_NEAR.y: near.append(at)
		if around.size() >= VEIN_NEIGHBORS: cands.append(at)
	# Un orden de la semilla, y se eligen separadas
	for list_i in [near, cands]:
		for i in range(list_i.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = list_i[i]
			list_i[i] = list_i[j]
			list_i[j] = tmp
	var out: Array = []
	for pass_i in 2:
		for c in (near if pass_i == 0 else cands):
			if out.size() >= (mini(VEIN_NEAR_N, count) if pass_i == 0 else count): break
			var ok := true
			for o in out:
				if Vector2((o[0] as Vector3).x - (c as Vector3).x, (o[0] as Vector3).z - (c as Vector3).z).length() < VEIN_APART: ok = false
			if ok and can_mine.is_valid() and not bool(can_mine.call(c)): ok = false
			if ok: out.append([c, rng.randi_range(VEIN_MIN, VEIN_MAX)])
	return out

func save() -> Array:
	return list.map(func(d): return {"tipo": d.tipo, "pos": [snappedf((d.pos as Vector3).x, 0.01), snappedf((d.pos as Vector3).y, 0.01), snappedf((d.pos as Vector3).z, 0.01)], "queda": int(d.queda), "inicial": int(d.inicial)})

## Lee lo guardado. Lo que no sirve se saltea.
func load_from(arr) -> void:
	list.clear()
	if not (arr is Array): return
	for d in arr:
		if not (d is Dictionary) or not KINDS.has(String(d.get("tipo", ""))): continue
		var p = d.get("pos", [])
		if not (p is Array) or p.size() < 3: continue
		var ini := maxi(int(d.get("inicial", 0)), 0)
		list.append({"tipo": String(d.tipo), "pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "queda": clampi(int(d.get("queda", 0)), 0, maxi(ini, 0)), "inicial": ini})
