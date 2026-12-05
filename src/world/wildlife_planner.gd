class_name WildlifePlanner
extends RefCounted
## Dónde vive la fauna (paso 12a; docs/ALDEANOS.md 5.21): los manchones de ciervos, y más adelante las
## guaridas de jabalíes y de lobos. Puro y determinista: sale de la semilla y del terreno con su propio
## azar (SALT; regla 13: no gasta el de nadie, así el bosque y la regresión no se mueven) y NO se guarda:
## al cargar se recalcula igual.
##
## Cada lugar: {i, especie, centro: Vector3, radio, tope, inicial}. El índice `i` es el orden de la lista
## (la población guardada en Wildlife va por ese índice).
##
## El ciervo vive en el borde del bosque: un claro (poco bosque justo ahí) con bosque alrededor (para
## esconderse), como el manchón de Farthest Frontier, cuyo tope depende de los árboles.

const SALT: int = 0x51CE7A   ## el azar de la fauna (cell_seed con la semilla mezclada con esto)
const STEP: float = 8.0      ## m entre los lugares que se prueban
const DEN_CLEAR: float = 9.0 ## la guarida va en un claro: ningún árbol a menos de esto (la cueva y la tierra pisada de adelante se ven)
const WALLOW_CLEAR: float = 3.2 ## el revolcadero del jabalí, entre los árboles: ninguno a menos de esto (el barro y la cama se ven)
const WALLOW_ROCK: float = 4.5  ## ni una roca de la isla a menos de esto (la sonda: una roca grande tapaba todo el barro)
const WALLOW_FLAT: float = 0.3  ## el suelo del revolcadero, casi plano: a lo sumo tanto de desnivel en 2,4 m (la mancha de barro es plana; en pendiente flotaba)

## Lo que vive en cada clase de lugar (los números son PROPUESTOS y se miden con el año emulado).
##  cuantos: lugares en la isla; desde / hasta: m del campamento del arranque; aparte: m entre dos
##  lugares de la misma especie; radio: lo que recorren; tope e inicial: animales.
const KINDS := {
	"ciervo": {"cuantos": 4, "desde": 60.0, "hasta": 230.0, "aparte": 70.0, "radio": 18.0, "tope": 8, "inicial": 5},
	## La guarida de lobos (12c): en lo hondo del bosque, más allá de donde trabaja hoy el jugador emulado
	## (el pescador llega a 160 m). `radio`: su territorio (al que entra, lo atacan).
	"lobo": {"cuantos": 2, "desde": 175.0, "hasta": 340.0, "aparte": 140.0, "radio": 26.0, "tope": 4, "inicial": 3},
	## La guarida del jabalí (12c-2): el revolcadero en el bosque espeso, como las de Farthest Frontier desde
	## la 0.9.6; más cerca que los lobos (no ataca de entrada). `radio`: por donde hoza (al que entra, le gruñe).
	"jabali": {"cuantos": 2, "desde": 110.0, "hasta": 300.0, "aparte": 110.0, "radio": 14.0, "tope": 6, "inicial": 3},
}

## Todos los lugares de la isla (puro). `spawn`: el centro del campamento del arranque. `tree_at(q, r)`: si
## hay un árbol a menos de `r` m de `q` (la guarida va en un hueco del bosque: no se tala nada para ponerla,
## así el bosque no cambia); sin él, no se mira.
static func places(t: TerrainData, seed: int, spawn: Vector3, tree_at: Callable = Callable(), rock_at: Callable = Callable()) -> Array:
	var out: Array = []
	for especie in KINDS:
		var k: Dictionary = KINDS[especie]
		var cands := _candidates(t, seed, spawn, especie, k)
		cands.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
		var taken: Array = []
		for c in cands:
			if taken.size() >= int(k.cuantos): break
			var p: Vector3 = c[1]
			if taken.any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < float(k.aparte)): continue
			if especie == "lobo" and tree_at.is_valid() and bool(tree_at.call(p, DEN_CLEAR)): continue   # la cueva, en un claro (sin árboles a menos de DEN_CLEAR)
			if especie == "jabali" and tree_at.is_valid() and bool(tree_at.call(p, WALLOW_CLEAR)): continue   # el revolcadero, en un hueco chico entre los árboles
			if especie == "jabali" and rock_at.is_valid() and bool(rock_at.call(p, WALLOW_ROCK)): continue   # y sin una roca encima
			if especie != "lobo" and taken_all(out).any(func(q): return Vector2(q.x - p.x, q.z - p.z).length() < 45.0): continue   # no encima de otro lugar (el jabalí junto a un manchón de ciervos)
			taken.append(p)
		for p in taken:
			var giro := atan2(spawn.x - p.x, spawn.z - p.z)   # la boca de la guarida, hacia el campamento
			out.append({"i": out.size(), "especie": especie, "centro": p, "radio": float(k.radio), "tope": int(k.tope), "inicial": int(k.inicial), "giro": giro})
	return out

static func taken_all(out: Array) -> Array:
	return out.map(func(pl): return pl.centro)

## Los lugares que sirven para `especie`, con su puntaje: [puntaje, Vector3].
static func _candidates(t: TerrainData, seed: int, spawn: Vector3, especie: String, k: Dictionary) -> Array:
	var out: Array = []
	var size := t.world_size()
	var lo: float = float(k.desde)
	var hi: float = float(k.hasta)
	var n := int(size / STEP)
	for j in n:
		for i in n:
			var x := (float(i) + 0.5) * STEP
			var z := (float(j) + 0.5) * STEP
			var d := Vector2(x - spawn.x, z - spawn.z).length()
			if d < lo or d > hi: continue
			var score := _score(t, x, z, especie)
			if score <= 0.0: continue
			if especie == "ciervo": score += 0.25 * (1.0 - (d - lo) / (hi - lo))   # mejor más cerca: que el cazador tenga a quién ir (sin pisar el campamento)
			# El azar del lugar, chico: desempata sin mandar (un buen borde de bosque gana igual)
			var h := VegetationPlanner.cell_seed(seed ^ SALT, i, j)
			score += float(posmod(h, 1000)) / 1000.0 * 0.15
			out.append([score, Vector3(x, t.ground_height(x, z), z)])
	return out

## Qué tan bueno es el lugar para la especie (puro; 0 si no sirve).
static func _score(t: TerrainData, x: float, z: float, especie: String) -> float:
	if not ground_ok(t, x, z): return 0.0
	match especie:
		"ciervo":
			# Un claro con bosque alrededor: poco bosque en el medio, bastante a 14-22 m
			var here := t.layer_at("forest", x, z)
			if here > 0.25: return 0.0
			var ring := 0.0
			var ok := 0
			for a in 8:
				var ang := a * TAU / 8.0
				for r in [14.0, 22.0]:
					var px: float = x + cos(ang) * r
					var pz: float = z + sin(ang) * r
					ring += t.layer_at("forest", px, pz)
					if ground_ok(t, px, pz): ok += 1
			ring /= 16.0
			if ring < 0.3 or ok < 12: return 0.0   # sin bosque alrededor, o casi todo agua y barranca
			return ring - here * 0.5
		"lobo":
			# Un claro chico en lo hondo del bosque (panel WOLF DEN de la referencia 3): bosque cerrado
			# alrededor, a 16-26 m; el claro mismo lo asegura `tree_at` (sin árboles cerca: así se ve)
			var around := 0.0
			for a in 8:
				var ang := a * TAU / 8.0
				for r in [16.0, 26.0]:
					around += t.layer_at("forest", x + cos(ang) * r, z + sin(ang) * r)
			around /= 16.0
			if around < 0.45: return 0.0
			return around
		"jabali":
			# El bosque espeso (panel BOAR de la referencia 3): bosque ahí mismo y alrededor, a 8-16 m; el
			# hueco del revolcadero lo asegura `tree_at`
			var here := t.layer_at("forest", x, z)
			if here < 0.4: return 0.0
			var h0 := t.ground_height(x, z)
			for a in 8:   # casi plano (la mancha de barro no se dobla con el suelo)
				var ang := a * TAU / 8.0
				if absf(t.ground_height(x + cos(ang) * 2.4, z + sin(ang) * 2.4) - h0) > WALLOW_FLAT: return 0.0
			var around := 0.0
			var ok := 0
			for a in 8:
				var ang := a * TAU / 8.0
				for r in [8.0, 16.0]:
					var px: float = x + cos(ang) * r
					var pz: float = z + sin(ang) * r
					around += t.layer_at("forest", px, pz)
					if ground_ok(t, px, pz): ok += 1
			around /= 16.0
			if around < 0.5 or ok < 13: return 0.0   # espeso, y que se pueda andar alrededor (hoza por ahí)
			return around + here * 0.5
	return 0.0

## Una grilla de puntos (los árboles) para preguntar rápido si hay uno cerca (pura).
const GRID: float = 5.0
static func point_grid(points: Array) -> Dictionary:
	var g := {}
	for q in points:
		var k := Vector2i(floori(q.x / GRID), floori(q.z / GRID))
		if not g.has(k): g[k] = []
		g[k].append(q)
	return g

## ¿Hay un punto de la grilla a menos de `r` m de `q`? (pura)
static func near_point(g: Dictionary, q: Vector3, r: float) -> bool:
	var c := Vector2i(floori(q.x / GRID), floori(q.z / GRID))
	var k := int(ceil(r / GRID))
	for dj in range(-k, k + 1):
		for di in range(-k, k + 1):
			for p in g.get(c + Vector2i(di, dj), []):
				if Vector2(p.x - q.x, p.z - q.z).length() < r: return true
	return false

## ¿Se puede andar ahí? (puro): ni agua ni lago, ni playa, ni barranca, ni pendiente fuerte.
static func ground_ok(t: TerrainData, x: float, z: float) -> bool:
	if t.is_water(x, z) or t.layer_at("lake", x, z) > 0.0: return false
	if t.get_height(x, z) < VegetationPlanner.BEACH_H: return false
	return t.slope_deg(x, z) < 16.0 and t.layer_at("cliff", x, z) < 0.15
