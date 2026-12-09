class_name Barrows
extends RefCounted
## Las carretillas (paso 10·2, como Manor Lords; decidido con el usuario el 4-dic, docs/ALDEANOS.md
## 5.13; referencia docs/referencias/fase10/logistica_2_carretilla.jpg): el depósito y el granero
## terminados tienen dos cada uno. Quien sale con una lleva lo de cuatro viajes a mano (cuatro troncos
## o piedras a una obra; al granero, lo que le falta de una comida, que son hasta 10: un viaje en vez
## de dos) y la devuelve a su lugar.
##
## Lo que vive acá es quién tiene cada una: reservada (va a buscarla) o en la mano (la empuja). No se
## guarda: la que está en la mano la guarda la persona (`Person.barrow`) y PeopleSim la vuelve a
## anotar al cargar; una reservada se pierde y el que iba a buscarla decide de nuevo.

const PER_BUILDING := {"deposito": 2, "granero": 2, "almacen": 2}   ## cuántas tiene cada edificio terminado
const LOAD_FACTOR: int = 4        ## lleva lo de cuatro viajes a mano
const MIN_TRIPS: int = 2          ## se va a buscar una si a mano serían por lo menos dos viajes
const PICKUP_M: float = 40.0      ## y si el edificio queda a lo sumo a tanto de donde se carga (el depósito) o del que decide (el granero)

## Dónde se estacionan, en coordenadas del edificio (+Z es el frente): apoyadas por fuera de la
## cerca derecha del depósito (5,4 × 4,2 m) y contra la pared derecha del granero (3,6 × 3,0 m),
## como en el panel 4 de la referencia. Quien va a buscar una se para STAND m más afuera.
const SLOTS := {"deposito": [Vector3(3.25, 0.0, 0.9), Vector3(3.25, 0.0, -0.4)], "granero": [Vector3(2.35, 0.0, 0.5), Vector3(2.35, 0.0, -0.7)],
	"almacen": [Vector3(3.95, 0.0, -0.45), Vector3(3.95, 0.0, -1.65)]}   # el almacén: bajo su cobertizo de la derecha (salmar_talleres_b.py)
const STAND: float = 1.1

var _users := {}                  ## persona → {obra, en_mano}

signal changed(site_id: int)      ## una se sacó o se devolvió (para el dibujo y el panel)

## Cuántas tiene un edificio (puro): las del depósito y el granero, terminados.
static func capacity_of(s: Dictionary) -> int:
	if s.is_empty() or String(s.get("estado", "")) != "lista": return 0
	return int(PER_BUILDING.get(String(s.get("tipo", "")), 0))

## Dónde está estacionada la `i`-ésima de un edificio, en el mundo (puro): posición y giro (el
## mismo del edificio: las manijas hacia el frente).
static func slot_of(s: Dictionary, i: int) -> Transform3D:
	var slots: Array = SLOTS.get(String(s.get("tipo", "")), [])
	if slots.is_empty(): return Transform3D(Basis(), s.get("pos", Vector3.ZERO))
	var b := Basis(Vector3.UP, float(s.get("yaw", 0.0)))
	return Transform3D(b, s.pos + b * (slots[clampi(i, 0, slots.size() - 1)] as Vector3))

## Dónde se para quien va a buscar o a dejar una (puro): afuera, frente a las dos.
static func stand_point(s: Dictionary) -> Vector3:
	var slots: Array = SLOTS.get(String(s.get("tipo", "")), [])
	if slots.is_empty(): return s.get("pos", Vector3.ZERO)
	var mid: Vector3 = ((slots[0] as Vector3) + (slots[slots.size() - 1] as Vector3)) * 0.5
	return s.pos + Basis(Vector3.UP, float(s.get("yaw", 0.0))) * (mid + Vector3(STAND, 0.0, 0.0))

## Cuánto lleva una carretilla, si a mano se lleva `hand` (puro).
static func load_for(hand: int) -> int:
	return hand * LOAD_FACTOR

## ¿Vale la pena ir a buscar una? (puro) `loads`: cuántas cargas a mano mueve el viaje (1,7: dos
## viajes a mano, uno lleno y otro no; el granero guarda 10 de cada comida y a mano se llevan 6).
static func worth(loads: float) -> bool:
	return int(ceil(loads - 0.0001)) >= MIN_TRIPS

## Las de un edificio que alguien tiene (reservadas o en la mano), y las que están en la mano.
func used(site_id: int) -> int:
	var n := 0
	for who in _users:
		if int(_users[who].obra) == site_id: n += 1
	return n

func held(site_id: int) -> int:
	var n := 0
	for who in _users:
		if int(_users[who].obra) == site_id and bool(_users[who].en_mano): n += 1
	return n

## Las libres de un edificio.
func free_of(s: Dictionary) -> int:
	return maxi(capacity_of(s) - used(int(s.get("id", -1))), 0)

## El edificio de `tipo` con una libre más cerca de `at`, a lo sumo a `max_m` ({} si no hay).
## Con `now >= 0`, saltea los depósitos inalcanzables (fase 7 de Gemini: si no, bucle de acarreo).
func near_free(sites: Sites, tipo: String, at: Vector3, max_m: float = PICKUP_M, now: float = -1.0) -> Dictionary:
	var best := {}
	var best_d := max_m
	for s in sites.sites:
		if String(s.tipo) != tipo or free_of(s) <= 0: continue
		if now >= 0.0 and sites.blocked(int(s.id), now): continue
		var d := Vector2(s.pos.x - at.x, s.pos.z - at.z).length()
		if d <= best_d:
			best_d = d
			best = s
	return best

## Reserva una para ir a buscarla. false si no queda.
func claim(s: Dictionary, who: int) -> bool:
	give_back(who)
	if free_of(s) <= 0: return false
	_users[who] = {"obra": int(s.id), "en_mano": false}
	return true

## La saca: la que reservó o, si no, una libre. false si no queda ninguna.
func take(s: Dictionary, who: int) -> bool:
	var mine: Dictionary = _users.get(who, {})
	if mine.is_empty() or int(mine.obra) != int(s.get("id", -1)):
		give_back(who)
		if free_of(s) <= 0: return false
	_users[who] = {"obra": int(s.id), "en_mano": true}
	changed.emit(int(s.id))
	return true

## La devuelve a su lugar (reservada o en la mano). El edificio de donde era, o -1.
func give_back(who: int) -> int:
	if not _users.has(who): return -1
	var u: Dictionary = _users[who]
	_users.erase(who)
	if bool(u.en_mano): changed.emit(int(u.obra))
	return int(u.obra)

## De qué edificio es la que tiene en la mano (-1 si ninguna).
func holding(who: int) -> int:
	var u: Dictionary = _users.get(who, {})
	return int(u.obra) if not u.is_empty() and bool(u.en_mano) else -1

func clear() -> void:
	_users.clear()
