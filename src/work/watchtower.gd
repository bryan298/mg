class_name Watchtower
extends RefCounted
## La torre de vigía (8-dic; investigación en docs/investigacion/defensa_ff.md §2 y §7.3; el tope por nivel del
## ayuntamiento, TownHall.towers_allowed; el modelo, tools/blender/salmar_empalizada.py). Como la Lookout Tower de
## Farthest Frontier: un vigía con el arco y las flechas de la arquería (Archery) sube y le tira a todo lobo o jabalí
## que entre en su alcance (Farthest Frontier: una torre junto a una guarida de lobos da carne y pieles; acá lo cazado
## queda donde cae y lo junta el cazador de esa zona). No le tira a los ciervos: esos son del cazador y su límite.
## El alcance va en proporción a nuestro cazador (Farthest Frontier, 70 m; acá el cazador tira a 15–22 m): 30 m.
## Vigila de a turnos cortos, como el mercader en su puesto: al terminar vuelve a decidir, así el hambre, la sed, el
## frío y el sueño lo bajan (un turno largo en invierno es la muerte por frío que se arregló el 8-dic). Arriba no lo
## alcanzan (Person.out_of_reach). Los números son PROPUESTOS.

const RANGE_M: float = 30.0                 ## le tira a lo que entre a menos de esto (del pie de la torre)
const SHIFT_S := Vector2(25.0, 45.0)        ## s de juego de cada turno arriba
const HEIGHT_HIT: float = 0.05              ## desde arriba acierta un poco más (Farthest Frontier: la altura suma daño)
const TARGETS := ["lobo", "jabali"]

## Donde se para el arquero, en el mundo (el "Puesto" del modelo, a la altura del piso de la plataforma).
static func top(site: Dictionary) -> Vector3:
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * Vector3(Sites.BUILDINGS[site.tipo].get("puesto_arquero", Vector3(0.0, 4.0, 0.0)))

## El pie de la escalera, en el mundo: ahí llega caminando y desde ahí sube.
static func ladder(site: Dictionary) -> Vector3:
	return site.pos + Basis(Vector3.UP, float(site.yaw)) * Vector3(Sites.BUILDINGS[site.tipo].get("escalera", Vector3(0.0, 0.0, 2.0)))

## El lobo o el jabalí vivo más cerca de la torre dentro del alcance (puro con la fauna). -1 si no hay.
static func target(site: Dictionary, wild: Wildlife) -> int:
	if wild == null: return -1
	var range_m := float(Sites.BUILDINGS[site.tipo].get("alcance", RANGE_M))
	var best := -1
	var best_d := INF
	for id in wild.animals:
		var a: Dictionary = wild.animals[id]
		if not String(a.especie) in TARGETS: continue
		var d := Vector2(a.pos.x - site.pos.x, a.pos.z - site.pos.z).length()
		if d <= range_m and d < best_d:
			best_d = d
			best = int(id)
	return best

## La chance de acertar desde arriba a `d` m (pura): la del cazador, un poco mejor.
static func hit_chance(d: float) -> float:
	return minf(Hunting.hit_chance(d) + HEIGHT_HIT, 0.95)

## Lo que dice la ficha de la torre del que vigila (pura).
static func watch_text(armed: bool, threat: bool) -> String:
	if not armed: return "sin arco o sin flechas: los hace la arquería"
	return "le tira a lo que se acerca" if threat else "vigila"
