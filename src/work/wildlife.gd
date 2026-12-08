class_name Wildlife
extends RefCounted
## La fauna (paso 12a; docs/ALDEANOS.md 5.21): cada lugar de la isla (WildlifePlanner: el manchón de
## ciervos, y más adelante las guaridas) con su población, y cada animal con dónde está. Lo que se
## guarda. Cómo andan, en WildlifeRun; el dibujo, en WildlifeView.
##
## La población es la verdad: crece sola una vez por día, como la manada de Manor Lords (crecimiento
## logístico: crías por día = r × N × (1 − N/tope); sin crías con menos de 2), con más crías en
## primavera y casi ninguna en invierno. Las crías se juntan en un acumulador (sin azar: el mismo año
## da lo mismo a cualquier velocidad) y nace una cuando llega a 1.
##
## Los lugares no se guardan (salen de la semilla y del terreno); la población y los animales sí, por
## el índice del lugar. Una partida vieja sin la sección arranca con la población inicial.

## Cada especie (los números son PROPUESTOS y se miden con el año emulado):
##   camina / corre: m/s de juego; alerta: m a los que levanta la cabeza ante una persona; huye: m a los
##   que sale corriendo; lejos: m que corre antes de volver a mirar; r: crías por día por animal (con
##   lugar de sobra); machos: cuántos de cada manchón son machos (los demás, hembras).
const SPECIES := {
	"ciervo": {"nombre": "ciervo", "plural": "ciervos", "camina": 1.0, "corre": 5.0, "alerta": 24.0, "huye": 13.0, "lejos": 38.0, "r": 0.0625, "machos": 0.3},
	## El lobo (12c): la guarida repone uno por estación mientras quede alguno (`repone`, como las
	## guaridas de Farthest Frontier); `ve_dia` / `ve_noche`: a cuántos m nota a alguien en su territorio
	## (de día está echado); `acecha`: m/s al acecho; `trota`: al volver; `suelta` / `suelta_dia`: m más
	## allá de su territorio que persigue antes de soltar (de día defiende la guarida y no va lejos).
	"lobo": {"nombre": "lobo", "plural": "lobos", "camina": 1.1, "trota": 2.4, "corre": 5.5, "acecha": 0.6, "ve_dia": 16.0, "ve_noche": 28.0,
		"suelta": 27.0, "suelta_dia": 12.0, "lejos": 30.0, "repone": 1.0, "machos": 0.5, "vida": 50.0},   # suelta 22 y 10 hasta el 6-dic: más peligrosos, un punto intermedio (5.24)
	## El jabalí (12c-2): la piara crece como la manada de ciervos (pare varias crías por año) en su guarida
	## del bosque espeso; `suelta`: m más allá de su territorio que carga antes de volverse (corto: defiende
	## su lugar, no caza); `lejos`: m que corre al huir.
	"jabali": {"nombre": "jabalí", "plural": "jabalíes", "camina": 0.8, "trota": 2.6, "corre": 4.0, "suelta": 6.0, "lejos": 26.0, "r": 0.05, "machos": 0.4, "vida": 90.0},
}

## Las crías según la estación (primavera, verano, otoño, invierno): en promedio, 1.
const SEASON_BIRTHS := [1.6, 1.2, 0.8, 0.4]

var places: Array = []          ## los lugares (WildlifePlanner.places), no se guardan
var herds := {}                 ## índice del lugar → {cria: acumulador, nacidos: cuántos nacieron (para el azar de dónde)}
var animals := {}               ## id → {id, especie, lugar, macho, pos: Vector3, yaw}
var carcasses := {}             ## los cazados (12b), con el id que tenían vivos → {id, especie, macho, pos, yaw, por: quién lo lleva (-1), mesa: la cabaña en cuya mesa está (-1)}
var next_id: int = 1
var seed: int = 0
var last_day: int = -1          ## el último día que se contaron las crías
var loaded := false             ## vino de una partida guardada (no se repuebla al empezar)

signal born(id: int)
signal removed(id: int)
signal killed(id: int)

## Al empezar (después de cargar, si había): los lugares y, en una partida nueva o vieja sin fauna,
## la población inicial de cada uno.
func setup(p_places: Array, p_seed: int, day: int) -> void:
	places = p_places
	seed = p_seed
	if loaded:
		# Lo guardado de un lugar que ya no existe (otra versión del planificador) se va
		for id in animals.keys():
			if int(animals[id].lugar) >= places.size() or String(places[int(animals[id].lugar)].especie) != String(animals[id].especie): animals.erase(id)
		# Un lugar nuevo (una especie que la partida guardada no tenía: el jabalí en una partida del 12c)
		# arranca con su población inicial
		for pl in places:
			if herds.has(int(pl.i)): continue
			herds[int(pl.i)] = {"cria": 0.0, "nacidos": 0}
			for k in int(pl.inicial): _spawn(pl)
		return
	animals.clear()
	herds.clear()
	for pl in places:
		herds[int(pl.i)] = {"cria": 0.0, "nacidos": 0}
		for k in int(pl.inicial): _spawn(pl)
	last_day = day

## Cuántos viven en el lugar `i`.
## ¿Cae `pos` (con `margin` m) en el territorio de los lobos o en el revolcadero de un jabalí que tengan
## animales? "" o la especie. Lo que no depende de dónde anda cada uno: para poner una obra, o para que
## nadie le lleve material (la aldea de muestra del 6-dic, semilla 314: una obra junto a un revolcadero y
## once muertos en tres días, uno detrás del otro, yendo a levantarla y a levantar a los caídos).
func danger_place(pos: Vector3, margin: float = 8.0) -> String:
	for pl in places:
		if not String(pl.especie) in ["lobo", "jabali"] or count(int(pl.i)) == 0: continue
		if Vector2(pos.x - pl.centro.x, pos.z - pl.centro.z).length() <= float(pl.radio) + margin: return String(pl.especie)
	return ""

const WOLF_WATCH_M: float = 6.0   ## el lobo acecha al que anda a menos de su territorio + esto (WildlifeRun)

## Las zonas donde un lobo o un jabalí sale al cruce del que pasa (6-dic): [[centro, radio, por_su_lado], …],
## solo de los lugares con animales (`por_su_lado`: al revolcadero se entra y se sale por el borde de su lado;
## a la guarida no, ver SafeRoute). El lobo acecha al que anda a menos de su territorio + WOLF_WATCH_M; el jabalí le
## gruñe y carga al que anda a menos de su revolcadero + `suelta`. Los caminos de la gente las rodean
## (SafeRoute).
func engage_zones() -> Array:
	var out: Array = []
	for pl in places:
		var sp := String(pl.especie)
		if not sp in ["lobo", "jabali"] or count(int(pl.i)) == 0: continue
		out.append([pl.centro, float(pl.radio) + (WOLF_WATCH_M if sp == "lobo" else float(SPECIES[sp].suelta)), sp == "jabali"])
	return out

func count(i: int) -> int:
	var n := 0
	for a in animals.values():
		if int(a.lugar) == i: n += 1
	return n

func of_place(i: int) -> Array:
	return animals.values().filter(func(a): return int(a.lugar) == i)

## Las crías de un día en un lugar (puro): r × N × (1 − N/tope) × la estación; nada con menos de 2 ni
## con el lugar lleno.
static func births(r: float, n: int, cap: int, season: int) -> float:
	if n < 2 or n >= cap: return 0.0
	return r * float(n) * (1.0 - float(n) / float(cap)) * float(SEASON_BIRTHS[clampi(season, 0, 3)])

## Pasa un día (o varios, si se saltearon): suma las crías de cada lugar y nacen las que completan 1.
func new_day(day: int) -> void:
	if last_day < 0:
		last_day = day
		return
	while last_day < day:
		last_day += 1
		var season := GameClock.season_of(last_day)
		for pl in places:
			var i := int(pl.i)
			var h: Dictionary = herds.get(i, {"cria": 0.0, "nacidos": 0})
			herds[i] = h
			var sp: Dictionary = SPECIES[pl.especie]
			var n := count(i)
			if sp.has("repone"):   # la guarida (12c): uno por estación mientras quede alguno
				if n > 0 and n < int(pl.tope): h.cria = float(h.cria) + float(sp.repone) / float(GameClock.DAYS_PER_SEASON)
			else:
				h.cria = float(h.cria) + births(float(sp.r), n, int(pl.tope), season)
			while float(h.cria) >= 1.0 - 0.000001 and count(i) < int(pl.tope):   # (siete séptimos suman 0,9999999)
				h.cria = maxf(float(h.cria) - 1.0, 0.0)
				born.emit(_spawn(pl))
			if count(i) >= int(pl.tope): h.cria = 0.0

## Un animal nuevo en el lugar `pl`, cerca del centro (dónde y si es macho salen del azar del lugar y
## de cuántos nacieron ahí: lo mismo en cada partida con la misma semilla).
func _spawn(pl: Dictionary) -> int:
	var i := int(pl.i)
	var h: Dictionary = herds.get(i, {"cria": 0.0, "nacidos": 0})
	herds[i] = h
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, WildlifePlanner.SALT, i, int(h.nacidos)])
	h.nacidos = int(h.nacidos) + 1
	var sp: Dictionary = SPECIES[pl.especie]
	var c: Vector3 = pl.centro
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf()) * float(pl.radio) * 0.6
	var males := of_place(i).filter(func(x): return bool(x.macho)).size()
	var id := next_id
	next_id += 1
	animals[id] = {"id": id, "especie": String(pl.especie), "lugar": i,
		"macho": males < maxi(1, roundi(float(pl.tope) * float(sp.machos))) and rng.randf() < 0.5,
		"pos": Vector3(c.x + cos(a) * r, c.y, c.z + sin(a) * r), "yaw": rng.randf() * TAU - PI}
	if sp.has("vida"): animals[id]["vida"] = float(sp.vida)   # el lobo (12c) y el jabalí se lastiman de a poco
	return id

## El lugar `i` (la guarida o el manchón).
func place(i: int) -> Dictionary:
	return places[i] if i >= 0 and i < places.size() else {}

## Un animal que ya no está (sin cuerpo).
func remove(id: int) -> void:
	if animals.erase(id): removed.emit(id)

## Cae cazado (12b): deja de estar vivo y queda su cuerpo donde cayó, con el mismo id. `by`: la cabaña del
## cazador que lo mató (la auditoría del 6-dic: el ciervo que huyó fuera de la zona y cayó afuera quedaba
## tirado para siempre, porque el cazador solo buscaba cuerpos dentro de su zona).
func kill(id: int, by: int = -1) -> void:
	if not animals.has(id): return
	var a: Dictionary = animals[id]
	carcasses[id] = {"id": id, "especie": a.especie, "macho": a.macho, "pos": a.pos, "yaw": a.yaw, "por": -1, "mesa": -1, "cabana": by}
	animals.erase(id)
	removed.emit(id)
	killed.emit(id)

## El cuerpo ya carneado: no queda nada.
func butchered(id: int) -> void:
	carcasses.erase(id)

func save_state() -> Dictionary:
	var list: Array = []
	for a in animals.values():
		list.append({"id": a.id, "especie": a.especie, "lugar": a.lugar, "macho": a.macho,
			"pos": [snappedf(a.pos.x, 0.01), snappedf(a.pos.y, 0.01), snappedf(a.pos.z, 0.01)], "yaw": snappedf(a.yaw, 0.001), "vida": snappedf(float(a.get("vida", -1.0)), 0.1)})
	var hs := {}
	for i in herds: hs[str(i)] = {"cria": snappedf(float(herds[i].cria), 0.0001), "nacidos": int(herds[i].nacidos)}
	var dead: Array = []
	for c in carcasses.values():
		dead.append({"id": c.id, "especie": c.especie, "macho": c.macho, "pos": [snappedf(c.pos.x, 0.01), snappedf(c.pos.y, 0.01), snappedf(c.pos.z, 0.01)],
			"yaw": snappedf(c.yaw, 0.001), "por": c.por, "mesa": c.mesa, "cabana": int(c.get("cabana", -1))})
	return {"animales": list, "lugares": hs, "proximo": next_id, "dia": last_day, "cadaveres": dead}

func load_state(d: Dictionary) -> void:
	animals.clear()
	herds.clear()
	for e in d.get("animales", []):
		if not e is Dictionary or not SPECIES.has(String(e.get("especie", ""))): continue
		var p: Array = e.get("pos", [0, 0, 0])
		var id := int(e.get("id", 0))
		if id <= 0: continue
		animals[id] = {"id": id, "especie": String(e.especie), "lugar": int(e.get("lugar", 0)), "macho": bool(e.get("macho", false)),
			"pos": Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else Vector3.ZERO, "yaw": float(e.get("yaw", 0.0))}
		var sp: Dictionary = SPECIES[String(e.especie)]
		if sp.has("vida"): animals[id]["vida"] = clampf(float(e.get("vida", sp.vida)), 1.0, float(sp.vida))
	carcasses.clear()
	for e in d.get("cadaveres", []):
		if not e is Dictionary or not SPECIES.has(String(e.get("especie", ""))): continue
		var p: Array = e.get("pos", [0, 0, 0])
		var id := int(e.get("id", 0))
		if id <= 0 or animals.has(id): continue
		carcasses[id] = {"id": id, "especie": String(e.especie), "macho": bool(e.get("macho", false)),
			"pos": Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else Vector3.ZERO, "yaw": float(e.get("yaw", 0.0)),
			"por": int(e.get("por", -1)), "mesa": int(e.get("mesa", -1)), "cabana": int(e.get("cabana", -1))}
	var hs: Dictionary = d.get("lugares", {})
	for k in hs: herds[int(k)] = {"cria": float(hs[k].get("cria", 0.0)), "nacidos": int(hs[k].get("nacidos", 0))}
	var ids: Array = animals.keys() + carcasses.keys()
	next_id = maxi(int(d.get("proximo", 1)), (ids.max() + 1) if not ids.is_empty() else 1)
	last_day = int(d.get("dia", -1))
	loaded = true
