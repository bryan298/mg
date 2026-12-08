class_name Arrivals
extends RefCounted
## Los que llegan por mar (paso 11.5·2; decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.14:
## simple, sin escándalo): cuando la aldea tiene camas libres y comida guardada, a lo sumo una vez
## por estación, un aviso dice que se ve un bote; al día siguiente llega a la playa más cerca del
## campamento, baja una familia (una pareja y hasta dos hijos) y camina hasta la aldea. No se
## acepta ni se rechaza. El bote queda en la arena. (Como los grupos chicos de Farthest Frontier,
## que llegan solos por las casas y la comida.)
##
## Lo puro va en funciones estáticas; el estado (qué estación ya trajo a alguien, lo que viene en
## camino y los botes en la arena) se guarda en la sección "llegadas".

const FIRST_DAY: int = 8              ## no antes del verano del primer año
const CHANCE_PER_DAY: float = 0.35    ## con todo dado, la chance de cada día (llegan en unos días, no al instante)
## La comida que tiene que haber guardada para todos, con los que llegan: Families.food_days_needed (5 días; desde el
## otoño, hasta la primavera, 7-dic)
const ARRIVE_HOUR: float = 10.0       ## a qué hora del día siguiente toca la playa
const SAIL_S: float = 25.0            ## lo que tarda el bote de alta mar a la playa (s de juego)
const SEA_OUT: float = 45.0           ## de dónde arranca: tantos metros mar adentro
const FAMILY_MAX: int = 4             ## una pareja y hasta dos hijos

var last_season := -1                 ## la última estación (número corrido) que trajo una familia
var pending := {}                     ## lo que viene: {day, size, seed} o {}
var boats: Array = []                 ## los botes en la arena: [{pos: Vector3, yaw: float}]

## ¿Se anuncia hoy una familia? (puro) `season_n`: la estación corrida (día / días por estación);
## `free_beds`: camas libres en casas terminadas; `food_days`: para cuántos días alcanza lo guardado
## contando a los que llegarían; `roll`: la tirada del día (0 … 1).
## `mood_factor` (Mood.arrivals_factor, 11.5·6): con la aldea desanimada no viene nadie (0); contenta, antes.
static func should_announce(day: int, season_n: int, last: int, free_beds: int, food_days: float, roll: float, mood_factor: float = 1.0) -> bool:
	if day < FIRST_DAY or season_n == last: return false
	if free_beds < 2 or food_days < Families.food_days_needed(day) or mood_factor <= 0.0: return false
	return roll < CHANCE_PER_DAY * mood_factor

## Cuántos vienen (puro): la pareja y los hijos que entran en las camas libres (hasta dos), por la tirada.
static func family_size(free_beds: int, roll: float) -> int:
	var kids := clampi(int(floor(roll * 3.0)), 0, 2)
	return clampi(2 + kids, 2, mini(FAMILY_MAX, free_beds))

## El aviso de la víspera y el de la llegada (puros).
static func announce_text(size: int) -> String:
	return "Se ve un bote a lo lejos: mañana llega una familia de %d." % size

static func arrive_text(names: Array) -> String:
	var who := ", ".join(names.slice(0, names.size() - 1)) + " y " + String(names.back()) if names.size() > 1 else String(names[0])
	return "Llegó un bote con %s. Caminan hasta la aldea." % who

## ¿Pasa `path` por un lugar peligroso? (puro) `danger(pos)`: el territorio de los lobos o el revolcadero de un
## jabalí. Se prueba cada `step` m. Los que llegan caminan derecho de la playa a la aldea: si el camino cruza
## un revolcadero, el jabalí los carga (el año emulado del 6-dic, semilla 1234: trece familias llegaron por mar
## y el jabalí mató a casi todas en el camino). Esa playa no sirve: se busca otra.
static func path_crosses(path: PackedVector3Array, danger: Callable, step: float = 4.0) -> bool:
	if not danger.is_valid(): return false
	for i in path.size():
		if bool(danger.call(path[i])): return true
		if i == 0: continue
		var n := int(path[i - 1].distance_to(path[i]) / maxf(step, 0.5))
		for k in range(1, n):
			if bool(danger.call(path[i - 1].lerp(path[i], float(k) / float(n)))): return true
	return false

const BEACH_MAX_H: float = 1.2        ## una playa: a lo sumo esto sobre el mar (no un acantilado)

## La playa más cerca del campamento (puro con el terreno): un punto de tierra BAJO con mar (no
## lago) al lado y mar abierto hasta SEA_OUT, adentro del mapa (el borde cuenta como mar y el bote
## saldría de afuera del mundo). `reach(beach)`, si se pasa, dice si se llega caminando desde el
## campamento (una isla, un pedazo encerrado). {beach, sea, yaw} o {} si no hay.
static func landing(t: TerrainData, camp: Vector3, reach := Callable()) -> Dictionary:
	var edge := SEA_OUT + 10.0
	for ring in range(20, 600, 6):
		var n := maxi(24, int(ring / 3.0))
		for k in n:
			var a := k * TAU / n
			var p := camp + Vector3(cos(a), 0.0, sin(a)) * float(ring)
			if p.x < edge or p.z < edge or p.x > t.world_size() - edge or p.z > t.world_size() - edge: continue
			if t.is_water(p.x, p.z) or t.get_height(p.x, p.z) > t.sea_level + BEACH_MAX_H: continue
			for j in 12:   # ¿hay mar abierto de ese lado?
				var dir := Vector3(cos(j * TAU / 12.0), 0.0, sin(j * TAU / 12.0))
				if not _open_sea(t, p, dir): continue
				var beach := Vector3(p.x, t.ground_height(p.x, p.z), p.z)
				if reach.is_valid() and not bool(reach.call(beach)): break
				return {"beach": beach, "sea": p + dir * SEA_OUT, "yaw": atan2(-dir.x, -dir.z)}
	return {}

## ¿Es mar (no lago) desde 3 m de la orilla hasta SEA_OUT en esa dirección? (por donde viene el bote)
static func _open_sea(t: TerrainData, p: Vector3, dir: Vector3) -> bool:
	for d in [3.0, 6.0, 12.0, 20.0, 30.0, SEA_OUT]:
		var q := p + dir * float(d)
		if not t.is_water(q.x, q.z) or t.water_level_at(q.x, q.z) > t.sea_level + 0.05: return false
	return true

# ── Guardar y cargar (sección "llegadas") ───────────────────────────────────

func save_state() -> Dictionary:
	return {"ultima": last_season, "viene": pending.duplicate(), "botes": boats.map(func(b): return {"pos": [b.pos.x, b.pos.y, b.pos.z], "giro": b.yaw})}

func load_state(d: Dictionary) -> void:
	last_season = SaveGame.whole(d, "ultima", -1)
	pending = {}
	var v = d.get("viene", {})
	if v is Dictionary and not (v as Dictionary).is_empty():
		pending = {"day": SaveGame.whole(v, "day", 0), "size": clampi(SaveGame.whole(v, "size", 2), 2, FAMILY_MAX), "seed": SaveGame.whole(v, "seed", 1)}
	boats = []
	for b in d.get("botes", []):
		if not b is Dictionary: continue
		var p = b.get("pos", [])
		if not (p is Array and (p as Array).size() == 3): continue
		boats.append({"pos": Vector3(float(p[0]), float(p[1]), float(p[2])), "yaw": SaveGame.num(b, "giro")})
