class_name LandmarkPlanner
extends RefCounted
## Los hitos del mundo (puro, determinista, con tests): la ruina del faro en su colina,
## un barco naufragado en una playa y los círculos de piedras paradas de los que vivieron
## antes en la isla. Devuelve dónde va cada uno y las zonas donde la vegetación no crece,
## para que se lean desde lejos.
##
## {
##   "faro_ruina": Transform3D,            (si la isla tiene faro)
##   "naufragio": Transform3D,             (si encontró una playa)
##   "circulos": Array[Vector3],           centros de los círculos de piedras
##   "veg": {tipo: Array[Transform3D]},    piezas que dibuja VegetationView (menhires…)
##   "clear": Array[[Vector2, float]],     zonas sin vegetación (centro, radio)
##   "obstacles": Array[[Vector3, float]], obstáculos de navegación de los hitos grandes
## }

const CIRCLE_COUNT: int = 2
const CIRCLE_RADIUS: float = 6.5
const CIRCLE_STONES: int = 9
const CIRCLE_CLEAR: float = 10.0
const CIRCLE_MIN_CAMP: float = 190.0     ## lejos del campamento: se descubren explorando
const CIRCLE_MIN_FARO: float = 110.0
const CIRCLE_MIN_APART: float = 240.0
const CIRCLE_MAX_SLOPE: float = 9.0
const RUIN_CLEAR: float = 13.0
const WRECK_CLEAR: float = 16.0
const WRECK_MIN_CAMP: float = 150.0
## El galeón (tools/blender/salmar_hitos.py): 21 m de eslora, con la quilla 2.4 m bajo el
## origen del modelo (la línea de flotación). Se apoya en el punto más bajo de la arena
## bajo el casco, con la quilla enterrada WRECK_BURY: antes iba 0.35 m bajo el suelo en el
## centro y casi todo el casco quedaba enterrado.
const WRECK_LEN: float = 21.0
const WRECK_KEEL: float = 2.4
const WRECK_BURY: float = 0.8

static func plan(t: TerrainData, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 17
	var out := {"circulos": [], "veg": {}, "clear": [], "obstacles": []}
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro := Vector2(-99999, -99999)
	if t.landmarks.has("faro"):
		var f: Vector3 = t.landmarks["faro"]
		faro = Vector2(f.x, f.z)
		out["faro_ruina"] = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(f.x, t.ground_height(f.x, f.z) - 0.3, f.z))
		out["clear"].append([faro, RUIN_CLEAR])
		out["obstacles"].append([out["faro_ruina"].origin, 6.0])
	var wreck := _wreck(t, rng, camp)
	if wreck != Transform3D():
		out["naufragio"] = wreck
		out["clear"].append([Vector2(wreck.origin.x, wreck.origin.z), WRECK_CLEAR])
		_wreck_debris(t, rng, wreck, out["veg"])
		out["obstacles"].append_array(wreck_obstacles(wreck))
	for c in _circle_sites(t, rng, camp, faro):
		out["circulos"].append(c)
		out["clear"].append([Vector2(c.x, c.z), CIRCLE_CLEAR])
		_stone_circle(t, rng, c, out["veg"])
	return out

## Un galeón tirado de costado en una playa (no en acantilado), lejos del campamento:
## casi paralelo a la orilla, con el casco ENTERO sobre la arena (ningún extremo en el
## agua, donde la quilla flotaría a la vista), escorado y con la proa algo levantada.
static func _wreck(t: TerrainData, rng: RandomNumberGenerator, camp: Vector2) -> Transform3D:
	var c := Vector2(t.world_size() * 0.5, t.world_size() * 0.5)
	var spots: Array = []
	for a in 120:
		var dir := Vector2(cos(a * TAU / 120.0), sin(a * TAU / 120.0))
		for r in range(int(t.world_size() * 0.5), 0, -2):   # de afuera hacia adentro: la primera orilla
			var p := c + dir * r
			if t.get_height(p.x, p.y) < 0.35: continue
			var inland := p - dir * 14.0
			var ok := t.get_height(inland.x, inland.y) < 3.0 and t.layer_at("cliff", p.x, p.y) < 0.15 \
				and t.slope_deg(p.x, p.y) < 10.0 and p.distance_to(camp) > WRECK_MIN_CAMP
			if ok: spots.append([p, dir])
			break
	if spots.is_empty(): return Transform3D()
	var start := rng.randi() % spots.size()
	var fallback := Transform3D()
	for n in spots.size():
		var s: Array = spots[(start + n) % spots.size()]
		var p: Vector2 = s[0]
		var dir: Vector2 = s[1]
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var turn := rng.randf_range(1.15, 1.45)
		var roll := deg_to_rad(rng.randf_range(20.0, 26.0))   # tumbado de costado, como la referencia
		var pitch := deg_to_rad(rng.randf_range(3.0, 6.0))
		for k in 2:   # para un lado de la orilla y, si no entra, para el otro
			var yaw := atan2(dir.x, dir.y) + turn * side * (1.0 if k == 0 else -1.0)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, roll)
			var g := hull_ground(t, Vector3(p.x, 0.0, p.y), b)
			var xf := Transform3D(b, Vector3(p.x, g + WRECK_KEEL * b.y.y - WRECK_BURY, p.y))
			if g > t.sea_level + 0.05: return xf
			if fallback == Transform3D(): fallback = xf
	return fallback

## La altura más baja del suelo bajo el casco de un naufragio con esa orientación (a lo
## largo de la quilla y a los costados del centro). Si queda bajo el mar, algo cae al agua.
static func hull_ground(t: TerrainData, center: Vector3, b: Basis) -> float:
	var bow := -b.z
	var axis := Vector2(bow.x, bow.z).normalized()
	var across := Vector2(-axis.y, axis.x)
	var lo := INF
	var pts: Array = []
	for o in [-0.46, -0.23, 0.0, 0.23, 0.46]:
		pts.append(Vector2(center.x, center.z) + axis * (o * WRECK_LEN))
	pts.append(Vector2(center.x, center.z) + across * 2.6)
	pts.append(Vector2(center.x, center.z) - across * 2.6)
	for q in pts:
		lo = minf(lo, t.ground_height(q.x, q.y))
	return lo

## Barriles, cajas y tablas que el mar desparramó alrededor del casco (no debajo).
static func _wreck_debris(t: TerrainData, rng: RandomNumberGenerator, w: Transform3D, veg: Dictionary) -> void:
	var c := w.origin
	var bow := -w.basis.z
	var axis := Vector2(bow.x, bow.z).normalized()
	for i in 10:
		var a := rng.randf() * TAU
		var r := rng.randf_range(7.0, 16.0)
		var p := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
		var rel := p - Vector2(c.x, c.z)
		var along := clampf(rel.dot(axis), -WRECK_LEN * 0.5, WRECK_LEN * 0.5)
		if rel.distance_to(axis * along) < 4.6: continue   # debajo del casco
		if t.get_height(p.x, p.y) < t.sea_level + 0.1: continue
		var kind: String = ["barril", "caja", "tabla", "tabla", "barril", "caja", "piedra_chica_a", "tabla", "barril", "caja"][i]
		var s := rng.randf_range(0.9, 1.2)
		_add(veg, kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, t.ground_height(p.x, p.y) - 0.05, p.y)))

## Los obstáculos de navegación del casco: tres círculos a lo largo de la quilla.
static func wreck_obstacles(w: Transform3D) -> Array:
	var bow := -w.basis.z
	var axis := Vector3(bow.x, 0.0, bow.z).normalized()
	var out: Array = []
	for o in [-7.0, 0.0, 7.0]:
		out.append([w.origin + axis * o, 4.2])
	return out

## Lugares llanos en lo alto, lejos del campamento, del faro y entre sí; se prefieren
## los que no tienen bosque encima.
static func _circle_sites(t: TerrainData, rng: RandomNumberGenerator, camp: Vector2, faro: Vector2) -> Array:
	var cands: Array = []
	var step := 24.0
	var x := step
	while x < t.world_size() - step:
		var z := step
		while z < t.world_size() - step:
			var p := Vector2(x, z)
			z += step
			var h := t.get_height(p.x, p.y)
			if h < 5.0 or h > 17.0: continue
			if p.distance_to(camp) < CIRCLE_MIN_CAMP or p.distance_to(faro) < CIRCLE_MIN_FARO: continue
			if t.layer_at("cliff", p.x, p.y) > 0.15: continue
			if not _flat_disc(t, p, CIRCLE_RADIUS + 2.0): continue
			cands.append([p, -t.layer_at("forest", p.x, p.y) + rng.randf() * 0.3])
		x += step
	cands.sort_custom(func(a, b): return a[1] > b[1])
	var out: Array = []
	for c in cands:
		var p: Vector2 = c[0]
		var far := true
		for o in out:
			if p.distance_to(Vector2(o.x, o.z)) < CIRCLE_MIN_APART: far = false
		if not far: continue
		out.append(Vector3(p.x, t.get_height(p.x, p.y), p.y))
		if out.size() >= CIRCLE_COUNT: break
	return out

static func _flat_disc(t: TerrainData, p: Vector2, r: float) -> bool:
	if t.slope_deg(p.x, p.y) > CIRCLE_MAX_SLOPE: return false
	var h0 := t.get_height(p.x, p.y)
	for i in 8:
		var q := p + Vector2(cos(i * TAU / 8.0), sin(i * TAU / 8.0)) * r
		if t.slope_deg(q.x, q.y) > CIRCLE_MAX_SLOPE or absf(t.get_height(q.x, q.y) - h0) > 1.6: return false
	return true

## Nueve menhires mirando al centro (uno caído) y una piedra chata en el medio.
static func _stone_circle(t: TerrainData, rng: RandomNumberGenerator, c: Vector3, veg: Dictionary) -> void:
	var fallen := rng.randi() % CIRCLE_STONES
	for i in CIRCLE_STONES:
		var a := i * TAU / CIRCLE_STONES + rng.randf_range(-0.1, 0.1)
		var r := CIRCLE_RADIUS + rng.randf_range(-0.4, 0.4)
		var p := Vector2(c.x + cos(a) * r, c.z + sin(a) * r)
		var b := Basis(Vector3.UP, -a + PI * 0.5)   # la cara ancha hacia el centro
		var s := rng.randf_range(0.85, 1.2)
		var y := t.get_height(p.x, p.y)
		if i == fallen:   # tumbado hacia afuera, apoyado en el pasto
			b = b * Basis(Vector3.RIGHT, deg_to_rad(84.0))
			y += 0.15
		_add(veg, "menhir", Transform3D(b.scaled(Vector3.ONE * s), Vector3(p.x, y, p.y)))
	_add(veg, "piedra_grande", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(2.6, 1.6, 2.6)), Vector3(c.x, t.get_height(c.x, c.z) - 0.1, c.z)))

static func _add(d: Dictionary, kind: String, xf: Transform3D) -> void:
	if not d.has(kind): d[kind] = []
	(d[kind] as Array).append(xf)

## ¿El punto cae en alguna zona sin vegetación?
static func in_clear(clear: Array, p: Vector2) -> bool:
	for z in clear:
		if p.distance_to(z[0]) < z[1]: return true
	return false
