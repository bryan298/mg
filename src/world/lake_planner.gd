class_name LakePlanner
extends RefCounted
## Lagos de agua dulce (referencia docs/referencias/fase0/lago_arroyo.jpg; puro, con
## tests). Uno a tres por isla, en hondonadas de tierra adentro, lejos del campamento, del
## faro y de la costa, y nunca círculos (pedido del usuario: "que no sean los mismos
## círculos feos, con formas y bonitos"). La forma de cada uno sale de su semilla:
##   - un borde que ondula con ruido (bahías y puntas),
##   - un estiramiento con giro (alargado en cualquier dirección),
##   - una curvatura (medialuna o riñón),
##   - a veces un islote.
## El nivel del agua es el punto más bajo del borde de la orilla (así nunca hay que levantar
## un bordo: con el cuarto más bajo quedaban paredes de varios metros, pintadas de roca) y
## toda la franja de la orilla baja en rampa suave hasta el agua, como una hondonada
## (sin eso, del lado alto la orilla caía a pique). El fondo baja suave desde la orilla:
## una repisa baja y después lo hondo.
##
## Cada lago: {"center": Vector2, "radius": float, "stretch": float, "rot": float,
##             "bend": float, "seed": int, "level": float, "depth": float,
##             "islet": float (0 = sin islote)}

const MAX_LAKES: int = 3
const SITE_STEP: float = 20.0
const MIN_CAMP: float = 120.0
const MIN_FARO: float = 95.0
const MIN_APART: float = 190.0
const SHORE_BAND: float = 0.4     ## ancho de la orilla (en fracciones del radio) que se arregla
const RIM_LIFT: float = 0.25      ## la orilla queda al menos esto sobre el agua
const MIN_LEVEL: float = 1.5      ## el agua del lago, al menos esto sobre el mar
const ISLET_EDGE: float = -0.15   ## desde acá el islote ya es tierra (forma y terreno usan el mismo)
const MAX_RIM_SPREAD: float = 7.0 ## diferencia de altura máxima alrededor de la hondonada

static func plan(t: TerrainData, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 53 + 11
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro_v: Vector3 = t.landmarks.get("faro", Vector3(-9999, 0, -9999))
	var faro := Vector2(faro_v.x, faro_v.z)
	var cands: Array = []
	var w := t.world_size()
	var x := SITE_STEP
	while x < w - SITE_STEP:
		var z := SITE_STEP
		while z < w - SITE_STEP:
			var p := Vector2(x, z)
			z += SITE_STEP
			var h := t.get_height(p.x, p.y)
			if h < 2.5 or h > 13.0: continue
			if t.slope_deg(p.x, p.y) > 10.0: continue
			if t.layer_at("cliff", p.x, p.y) > 0.25: continue
			if p.distance_to(camp) < MIN_CAMP or p.distance_to(faro) < MIN_FARO: continue
			# Lejos del mar: nada de agua salada en 75 m a la redonda
			var dry := true
			var ring := 0.0
			var rmin := INF
			var rmax := -INF
			for a in 12:
				var q := p + Vector2(cos(a * TAU / 12.0), sin(a * TAU / 12.0)) * 75.0
				if t.get_height(q.x, q.y) < t.sea_level + 0.5:
					dry = false
					break
				var rh := t.get_height(p.x + cos(a * TAU / 12.0) * 40.0, p.y + sin(a * TAU / 12.0) * 40.0)
				ring += rh
				rmin = minf(rmin, rh)
				rmax = maxf(rmax, rh)
			if not dry: continue
			# Una hondonada pareja: con un lado mucho más alto la orilla queda empinada
			if rmax - rmin > MAX_RIM_SPREAD: continue
			var hollow := ring / 12.0 - h - (rmax - rmin) * 0.35
			cands.append([p, hollow + rng.randf() * 1.5])
		x += SITE_STEP
	cands.sort_custom(func(a, b): return a[1] > b[1])
	var out: Array = []
	for c in cands:
		var p: Vector2 = c[0]
		var far := true
		for o in out:
			if p.distance_to(o.center) < MIN_APART: far = false
		if not far: continue
		var big := out.is_empty()
		var lake := {
			"center": p,
			"radius": rng.randf_range(26.0, 36.0) if big else rng.randf_range(15.0, 24.0),
			"stretch": rng.randf_range(1.15, 1.75),
			"rot": rng.randf() * PI,
			"bend": rng.randf_range(-0.45, 0.45),
			"seed": seed * 7 + out.size() * 101,
			"depth": rng.randf_range(2.4, 3.6),
			"islet": rng.randf_range(0.18, 0.26) if big and rng.randf() < 0.5 else 0.0,
		}
		lake["level"] = _level(t, lake)
		# Muy cerca del nivel del mar no: el fondo quedaría bajo el mar y el mar (un plano
		# bajo toda la isla) asomaba en el medio del lago con su espuma
		if float(lake.level) < t.sea_level + MIN_LEVEL: continue
		out.append(lake)
		if out.size() >= MAX_LAKES: break
	return out

## El ruido del borde de un lago (periódico en el ángulo: se muestrea sobre un círculo).
static func _edge_noise(lake: Dictionary) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = lake.seed
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.9
	nz.fractal_octaves = 2
	return nz

## Dónde cae un punto respecto del lago: u = 1 − distancia / radio del borde en esa
## dirección (1 en el centro, 0 en la orilla, negativo afuera). En el espacio del lago:
## sin giro, sin estiramiento y con la curvatura enderezada.
static func u_at(lake: Dictionary, p: Vector2, nz: FastNoiseLite = null) -> float:
	if nz == null: nz = _edge_noise(lake)
	var R: float = lake.radius
	var q := (p - (lake.center as Vector2)).rotated(-float(lake.rot))
	q.x /= float(lake.stretch)
	q.y -= float(lake.bend) * q.x * q.x / R          # medialuna / riñón
	var ang := atan2(q.y, q.x)
	var edge := R * (1.0 + 0.28 * nz.get_noise_2d(cos(ang) * 1.6, sin(ang) * 1.6)
		+ 0.12 * nz.get_noise_2d(cos(ang) * 3.4 + 7.0, sin(ang) * 3.4))
	var u := 1.0 - q.length() / maxf(edge, 1.0)
	var iu := _islet(lake, q)
	if iu > ISLET_EDGE: u = minf(u, -(iu - ISLET_EDGE) * 0.6 - 0.01)   # el islote es tierra
	return u

## El islote (si el lago lo tiene): 1 en su centro, 0 en su orilla, negativo afuera. `q` en
## el espacio del lago.
static func _islet(lake: Dictionary, q: Vector2) -> float:
	var islet: float = lake.islet
	if islet <= 0.0: return -1.0
	var R: float = lake.radius
	return 1.0 - (q - Vector2(R * 0.18, -R * 0.1)).length() / (R * islet)

## El islote en un punto del mundo.
static func islet_at(lake: Dictionary, p: Vector2) -> float:
	var q := (p - (lake.center as Vector2)).rotated(-float(lake.rot))
	q.x /= float(lake.stretch)
	q.y -= float(lake.bend) * q.x * q.x / float(lake.radius)
	return _islet(lake, q)

## El nivel del agua: el punto más bajo del borde exterior de la orilla, menos un poco.
static func _level(t: TerrainData, lake: Dictionary) -> float:
	var nz := _edge_noise(lake)
	var lo := INF
	var c: Vector2 = lake.center
	var R: float = lake.radius * float(lake.stretch) * (1.6 + absf(lake.bend))
	for i in 96:
		var dir := Vector2(cos(i * TAU / 96.0), sin(i * TAU / 96.0))
		# Avanza hasta el borde exterior de la orilla en esa dirección
		var r := 1.0
		while r < R * 1.8 and u_at(lake, c + dir * r, nz) > -SHORE_BAND * 0.9: r += 1.0
		var q := c + dir * r
		lo = minf(lo, t.get_height(q.x, q.y))
	return lo - 0.4

## Cava los lagos en el terreno y llena las capas: "water_level" (el nivel del agua sobre
## cada vértice: el del mar o el del lago) y "lake" (1 en el lago y su orilla, para el
## barro y los juncos). Guarda los lagos en t.lakes.
static func carve(t: TerrainData, lakes: Array) -> void:
	var n := t.size + 1
	var wl := PackedFloat32Array()
	wl.resize(n * n)
	wl.fill(t.sea_level)
	var lk := PackedFloat32Array()
	lk.resize(n * n)
	for lake in lakes:
		var nz := _edge_noise(lake)
		var L: float = lake.level
		var D: float = lake.depth
		var reach: float = lake.radius * float(lake.stretch) * (1.6 + absf(lake.bend)) + 6.0
		var c: Vector2 = lake.center
		var i0 := maxi(int((c.x - reach) / t.cell), 0)
		var i1 := mini(int((c.x + reach) / t.cell) + 1, t.size)
		var j0 := maxi(int((c.y - reach) / t.cell), 0)
		var j1 := mini(int((c.y + reach) / t.cell) + 1, t.size)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := Vector2(i * t.cell, j * t.cell)
				var k := j * n + i
				var h := t.heights[k]
				# El islote: un montículo que asoma del agua (sin esto quedaba un pozo seco)
				var iu := islet_at(lake, p)
				if iu > ISLET_EDGE:
					t.heights[k] = L + 0.15 + smoothstep(ISLET_EDGE, 1.0, iu) * 1.8
					wl[k] = L   # el nivel del lago (su tierra queda arriba): si no, junto al islote el agua dejaba de contar
					lk[k] = 1.0
					continue
				var u := u_at(lake, p, nz)
				if u < -SHORE_BAND: continue
				if u > 0.0:
					# El fondo: repisa baja junto a la orilla y después lo hondo
					var bed := maxf(L - 0.35 - D * smoothstep(0.0, 0.55, u), t.sea_level + 0.3)
					t.heights[k] = minf(h, bed)
					wl[k] = L
				else:
					# La orilla: rampa suave desde el terreno hasta el agua, nunca bajo el agua
					# (adentro de la franja el terreno puede estar más bajo que en su borde)
					t.heights[k] = maxf(lerpf(L + RIM_LIFT, h, smoothstep(0.0, SHORE_BAND, -u)), L + RIM_LIFT)
					if u > -0.08: wl[k] = L
				lk[k] = maxf(lk[k], clampf(1.0 + u / SHORE_BAND, 0.0, 1.0))
	t.layers["water_level"] = wl
	t.layers["lake"] = lk
	t.lakes = lakes
