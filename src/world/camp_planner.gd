class_name CampPlanner
extends RefCounted
## El campamento del arranque (paso 8.1 de docs/ALDEANOS.md; puro, determinista, con tests).
## Como en Manor Lords: los náufragos llegan sin casa, arman CARPAS en el claro y dejan lo que
## salvaron del barco en PILAS en el suelo; el agua sale de un POZO viejo de los Fareros, en el
## mejor lugar de agua subterránea DULCE cerca del claro (la capa "groundwater" de SoilPlanner,
## sin la sal del mar). Los lagos de agua dulce cercanos sirven de reserva; del mar no se toma.
##
## {
##   "centro": Vector3,                         donde se juntan (el claro, t.spawn)
##   "carpas": [{xf: Transform3D, puerta: Vector3}],
##   "pilas": [{tipo: String, xf: Transform3D, uso: Vector3}],   una por comida y por cosa (FOODS, ITEMS)
##   "pozo": {xf: Transform3D, uso: Vector3, agua: float, sal: float}  (vacío si no hay lugar)
##   "lagos": [{uso: Vector3, mira: Vector3}],   orillas de agua dulce para tomar (reserva)
##   "clear": [[Vector2, float]],               donde no crece nada (carpas, pilas, pozo)
##   "obstacles": [[Vector3, float]],           lo que la gente rodea al caminar
## }
## `uso` y `puerta` son adonde se para la persona: del lado del campamento, fuera del obstáculo.
## El modelo de cada pieza mira a +Z (tools/blender/salmar_campamento.py): la entrada de la
## carpa y el frente de la pila miran al centro.

const TENT_RING := Vector2(9.0, 12.0)     ## a cuántos metros del centro van las carpas
const TENT_CLEAR: float = 2.8
const TENT_OBSTACLE: float = 1.7
const TENT_DOOR: float = 2.9              ## la entrada, delante de la carpa
const MANTA_REACH: float = 3.7            ## hasta acá de cada carpa vieja van las mantas (el último anillo)
const MANTA_OFF_NODE: float = 1.4         ## y ninguna a menos de esto de un árbol o una roca (off_nodes)
const MANTA_RINGS := [[0.0, 1], [2.0, 6], [MANTA_REACH, 11]]   ## sin carpas (8-dic): las mantas alrededor de cada carpa vieja (radio, cuántas): 18 por lugar, a unos 2 m una de otra (un cuerpo acostado mide 1,7)
const PILE_RING: float = 6.5
const PILE_GAP: float = 2.3               ## m entre pila y pila
const PILE_CLEAR: float = 1.3
const PILE_OBSTACLE: float = 0.85
const PILE_USE: float = 1.6
## El pozo, ni pegado ni lejos: adentro del claro del campamento. Con el reloj del juego (una
## hora de día son 20 s) cada metro cuenta: a 68 m (la primera prueba, 2-dic) ir y volver a
## tomar costaba 4 horas de juego y la gente no llegaba ni a dormir.
const WELL_RING := Vector2(12.0, 32.0)
const WELL_NEAR: float = 0.6              ## cuánto pesa la distancia contra el agua de abajo
const WELL_STEP: float = 3.0
const WELL_CLEAR: float = 3.2
const WELL_OBSTACLE: float = 1.0
const WELL_USE: float = 1.9
const MAX_SLOPE: float = 12.0
const LAKE_REACH: float = 260.0           ## lagos más lejos que esto no cuentan de reserva

static func plan(t: TerrainData, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 53 + 29
	var c := t.spawn
	var out := {"centro": c, "carpas": [], "pilas": [], "pozo": {}, "lagos": [], "clear": [], "obstacles": [], "mantas": []}
	var tents: int = PeopleBalance.CAMP_TENTS
	var a0 := rng.randf() * TAU
	# Las carpas, repartidas alrededor del centro (si un lugar no sirve, se corre un poco)
	for k in tents:
		var a := a0 + TAU * k / tents + rng.randf_range(-0.25, 0.25)
		var p := _good_spot(t, c, a, rng.randf_range(TENT_RING.x, TENT_RING.y), TENT_OBSTACLE + 0.6)
		var xf := _facing(t, p, c, 0.6)
		var to_c := _dir(p, c)
		var door := p + to_c * TENT_DOOR
		out.carpas.append({"xf": xf, "puerta": Vector3(door.x, t.ground_height(door.x, door.z), door.z)})
		out.clear.append([Vector2(p.x, p.z), TENT_CLEAR])   # el claro de siempre: agrandarlo corre los ids de los árboles guardados
		# sin carpas (8-dic): el lugar de las mantas no es un obstáculo (las que caen sobre un árbol las saca off_nodes)
	# Las pilas de comida, juntas en un arco entre la primera y la segunda carpa (como lo que se
	# baja de un bote: todo en un mismo lugar); las de lo cosechado (troncos, piedras), del otro
	# lado, entre la segunda y la tercera (paso 9.1)
	var step_a := PILE_GAP / PILE_RING
	var groups := [[PeopleBalance.camp_kinds(PeopleBalance.FOODS), a0 + TAU * 0.5 / tents], [PeopleBalance.camp_kinds(PeopleBalance.ITEMS), a0 + TAU * 1.5 / tents]]
	for g in groups:
		var kinds: Array = g[0]
		for k in kinds.size():
			var a: float = float(g[1]) + (k - (kinds.size() - 1) * 0.5) * step_a
			var p := _good_spot(t, c, a, PILE_RING, PILE_OBSTACLE + 0.5)
			var xf := _facing(t, p, c, 0.8)
			var use := p + _dir(p, c) * PILE_USE
			out.pilas.append({"tipo": kinds[k], "xf": xf, "uso": Vector3(use.x, t.ground_height(use.x, use.z), use.z)})
			out.clear.append([Vector2(p.x, p.z), PILE_CLEAR])
			out.obstacles.append([xf.origin, PILE_OBSTACLE])
	var well := well_site(t, c)
	if not well.is_empty():
		var p: Vector3 = well.pos
		var xf := Transform3D(Basis(Vector3.UP, atan2(c.x - p.x, c.z - p.z)), Vector3(p.x, _lowest(t, p, 0.8) - 0.05, p.z))
		var use := p + _dir(p, c) * WELL_USE
		out.pozo = {"xf": xf, "uso": Vector3(use.x, t.ground_height(use.x, use.z), use.z), "agua": well.agua, "sal": well.sal}
		out.clear.append([Vector2(p.x, p.z), WELL_CLEAR])
		out.obstacles.append([xf.origin, WELL_OBSTACLE])
	out.lagos = lake_shores(t, c)
	out.mantas = mantas(t, out.carpas.map(func(cp): return (cp.xf as Transform3D).origin), out.obstacles.map(func(o): return o[0]) + [c])
	return out

## Las mantas sin las que caen sobre un árbol o una roca (puro): `nodes`, sus lugares (Harvest.nodes, ya armado). El orden
## de las que quedan no cambia (el reparto de PeopleSim es por índice).
static func off_nodes(spots: Array, nodes: Array, gap: float = MANTA_OFF_NODE) -> Array:
	var near := {}
	for q in nodes:
		near[Vector2i(floori(q.x / gap), floori(q.z / gap))] = (near.get(Vector2i(floori(q.x / gap), floori(q.z / gap)), []) as Array) + [q]
	return spots.filter(func(m):
		var c := Vector2i(floori(m.x / gap), floori(m.z / gap))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for q in near.get(c + Vector2i(dx, dz), []):
					if Vector2(q.x - m.x, q.z - m.z).length() < gap: return false
		return true)

## Dónde tiende cada uno su manta (8-dic, sin carpas): alrededor de cada carpa vieja, el centro y dos
## anillos; repartidas de a una por lugar (la primera de cada uno, después la segunda…) para que los primeros
## no queden todos juntos. Sin agua debajo ni a menos de 2 m de `keep_off` (las pilas, el pozo, el centro del campamento).
## Cada persona sin casa usa una sola (PeopleSim.manta_of).
static func mantas(t: TerrainData, spots: Array, keep_off: Array = []) -> Array:
	var out: Array = []
	var slots: Array = []
	for ring in MANTA_RINGS:
		for k in int(ring[1]):
			slots.append(Vector2.from_angle(TAU * k / int(ring[1]) + 0.3 * slots.size()) * float(ring[0]))
	for off in slots:
		for sp in spots:
			var q: Vector3 = sp + Vector3(off.x, 0.0, off.y)
			if t.is_water(q.x, q.z): continue
			if keep_off.any(func(o): return Vector2(o.x - q.x, o.z - q.z).length() < 2.0): continue   # ni encima de una pila, del pozo o del centro
			out.append(Vector3(q.x, t.ground_height(q.x, q.z), q.z))
	return out

## El lugar del pozo (puro): entre WELL_RING.x y WELL_RING.y m del centro, el que tenga más agua
## subterránea DULCE (la sal resta, y con más que SoilPlanner.BRACKISH no sirve) sin alejarse
## de más (WELL_NEAR), en tierra firme, sin pendiente, acantilado ni bosque. {} si no hay.
static func well_site(t: TerrainData, c: Vector3) -> Dictionary:
	var best := {}
	var best_score := -INF
	var r := WELL_RING.x
	while r <= WELL_RING.y:
		var n := maxi(int(TAU * r / WELL_STEP), 8)
		for i in n:
			var a := TAU * i / n
			var x := c.x + cos(a) * r
			var z := c.z + sin(a) * r
			if x < 4.0 or z < 4.0 or x > t.world_size() - 4.0 or z > t.world_size() - 4.0: continue
			if t.is_water(x, z) or t.layer_at("lake", x, z) > 0.0: continue
			if t.slope_deg(x, z) > 10.0 or t.layer_at("cliff", x, z) > 0.15: continue
			if t.layer_at("forest", x, z) > 0.15: continue   # en el claro, no entre los árboles
			var soil := t.soil_at(x, z)
			if float(soil.salt) > SoilPlanner.BRACKISH * 0.8: continue
			var score: float = float(soil.groundwater) - float(soil.salt) * 1.5 - r / WELL_RING.y * WELL_NEAR
			if score > best_score:
				best_score = score
				best = {"pos": Vector3(x, t.ground_height(x, z), z), "agua": float(soil.groundwater), "sal": float(soil.salt)}
		r += WELL_STEP
	return best

## Las orillas de los lagos de agua dulce cercanos (puro): desde el centro de cada lago hacia el
## campamento, el primer punto seco. La reserva de agua si el pozo queda lejos.
static func lake_shores(t: TerrainData, c: Vector3) -> Array:
	var out: Array = []
	for lake in t.lakes:
		var lc: Vector2 = lake.center
		var cc := Vector2(c.x, c.z)
		if lc.distance_to(cc) > LAKE_REACH or float(lake.level) <= t.sea_level + 0.1: continue
		var dir := (cc - lc).normalized()
		var d := 0.0
		while d < lc.distance_to(cc):
			var p := lc + dir * d
			d += 1.0
			if t.is_water(p.x, p.y) or t.layer_at("lake", p.x, p.y) > 0.6: continue
			var q := p + dir * 1.5   # un paso más afuera, ya en tierra firme
			out.append({"uso": Vector3(q.x, t.ground_height(q.x, q.y), q.y), "mira": Vector3(p.x, 0.0, p.y)})
			break
	return out

## Un lugar en tierra firme y sin mucha pendiente cerca del ángulo y la distancia pedidos.
static func _good_spot(t: TerrainData, c: Vector3, a: float, r: float, room: float) -> Vector3:
	for k in 24:
		var aa := a + (0.0 if k == 0 else (0.12 * ((k + 1) / 2)) * (1.0 if k % 2 == 1 else -1.0))
		var rr := r + (k / 8) * 1.5
		var x := c.x + cos(aa) * rr
		var z := c.z + sin(aa) * rr
		if _ok(t, x, z, room): return Vector3(x, t.ground_height(x, z), z)
	var x0 := c.x + cos(a) * r
	var z0 := c.z + sin(a) * r
	return Vector3(x0, t.ground_height(x0, z0), z0)

static func _ok(t: TerrainData, x: float, z: float, room: float) -> bool:
	for p in [Vector2(x, z), Vector2(x + room, z), Vector2(x - room, z), Vector2(x, z + room), Vector2(x, z - room)]:
		if t.is_water(p.x, p.y) or t.layer_at("lake", p.x, p.y) > 0.0: return false
	return t.slope_deg(x, z) < MAX_SLOPE and t.layer_at("cliff", x, z) < 0.2

## Mirando a `to` (su +Z), apoyado en el suelo que se ve e inclinado `tilt` con la pendiente.
static func _facing(t: TerrainData, p: Vector3, to: Vector3, tilt: float) -> Transform3D:
	var yaw := atan2(to.x - p.x, to.z - p.z)
	var up := Vector3.UP.lerp(t.ground_normal(p.x, p.z), tilt).normalized()
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := up.cross(fwd).normalized()
	fwd = right.cross(up).normalized()
	return Transform3D(Basis(right, up, fwd), Vector3(p.x, t.ground_height(p.x, p.z) - 0.04, p.z))

static func _dir(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD

## El suelo más bajo en un círculo de radio `r` (el pozo no puede quedar flotando de un lado).
static func _lowest(t: TerrainData, p: Vector3, r: float) -> float:
	var lo := t.ground_height(p.x, p.z)
	for i in 8:
		var a := TAU * i / 8.0
		lo = minf(lo, t.ground_height(p.x + cos(a) * r, p.z + sin(a) * r))
	return lo
