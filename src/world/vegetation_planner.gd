class_name VegetationPlanner
extends RefCounted
## Dónde va cada árbol, mata, roca, flor y mata de pasto (puro, determinista, con tests).
##
## Reglas (lo que hace que un bosque se lea como bosque y un claro como claro):
##   - bosques en manchones (ruido de baja frecuencia) con claros entre medio, y algún
##     árbol suelto en el pasto;
##   - pinos en las alturas, robles en el llano, abedules sueltos y en los bordes;
##   - matas en el borde del bosque, helechos adentro, flores en manchones del pasto,
##     rocas en las laderas y piedras y troncos de deriva en la playa;
##   - nada en el claro del campamento, en la cima del faro, en el agua ni en las
##     pendientes fuertes; en la playa solo lo de playa.
## Devuelve {tipo: Array[Transform3D]} con el tipo = nombre del modelo
## ("pine_large", "mata_a"…) y "grass" para las matas de pasto.

const CLEAR_CAMP: float = 42.0        ## radio sin nada alto alrededor del campamento
const CLEAR_CAMP_SOFT: float = 70.0   ## hasta acá, el bosque se ralea
const CLEAR_FARO: float = 26.0
const MAX_SLOPE_TREE: float = 28.0
const BEACH_H: float = 1.6            ## por debajo es playa

const TREE_STEP: float = 5.0
const TREE_SCALE := Vector2(2.1, 3.0)   ## los modelos miden 2,5–4,7 m (como escalaba el juego viejo)
const SIZES: Array[String] = ["small", "medium", "large"]

static func plan(t: TerrainData, seed: int, with_grass: bool = true) -> Dictionary:
	var out := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7 + 3
	var forest := _noise(seed + 11, 0.0055)
	var species := _noise(seed + 12, 0.009)
	var flowers := _noise(seed + 13, 0.02)
	var w := t.world_size()
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro_v: Vector3 = t.landmarks.get("faro", Vector3(-9999, 0, -9999))
	var faro := Vector2(faro_v.x, faro_v.z)

	var x := TREE_STEP * 0.5
	while x < w:
		var z := TREE_STEP * 0.5
		while z < w:
			var p := Vector2(x + rng.randf_range(-2.2, 2.2), z + rng.randf_range(-2.2, 2.2))
			z += TREE_STEP
			var h := t.get_height(p.x, p.y)
			if h < t.sea_level + 0.2: continue
			var slope := t.slope_deg(p.x, p.y)
			var dc := p.distance_to(camp)
			var df := p.distance_to(faro)
			var f := forest.get_noise_2d(p.x, p.y) * 0.5 + 0.5          # 0 … 1
			var beach := h < BEACH_H
			# Playa: piedras chicas y troncos de deriva, nada más
			if beach:
				var r := rng.randf()
				if r < 0.012: _add(out, "tronco_deriva", _xf(t, p, rng, 0.9, 1.3))
				elif r < 0.04: _add(out, "piedra_chica_" + ("a" if rng.randf() < 0.5 else "b"), _xf(t, p, rng, 0.8, 1.6))
				continue
			# Cerca del campamento y en la cima del faro, solo flores y pasto
			var camp_thin := smoothstep(CLEAR_CAMP, CLEAR_CAMP_SOFT, dc)   # 0 adentro … 1 afuera
			var tall_ok := dc > CLEAR_CAMP and df > CLEAR_FARO and slope < MAX_SLOPE_TREE
			# Rocas en laderas
			if slope > 16.0 and rng.randf() < 0.05 + smoothstep(16.0, 40.0, slope) * 0.25 and dc > CLEAR_CAMP:
				var rk: String = ["roca_a", "roca_b", "roca_c"][rng.randi() % 3]
				_add(out, rk, _xf(t, p, rng, 1.3, 3.0, true))
				continue
			if rng.randf() < 0.004 and dc > CLEAR_CAMP:
				_add(out, "piedra_grande", _xf(t, p, rng, 2.0, 3.6, true))
				continue
			# Árboles: bosque denso donde el ruido es alto, alguno suelto en el pasto
			var dens := smoothstep(0.52, 0.66, f) * camp_thin
			var tree_p := dens * 0.85 + 0.012 * camp_thin
			if tall_ok and rng.randf() < tree_p:
				# Los modelos miden 2,5–4,7 m: escalados quedan árboles de 8–12 m
				_add(out, _tree_kind(h, species.get_noise_2d(p.x, p.y), rng), _xf(t, p, rng, TREE_SCALE.x, TREE_SCALE.y))
				continue
			# Borde del bosque: matas; adentro: helechos
			if tall_ok and f > 0.46 and f < 0.6 and rng.randf() < 0.22:
				var mk := "mata_bayas" if rng.randf() < 0.15 else ("mata_a" if rng.randf() < 0.5 else "mata_b")
				_add(out, mk, _xf(t, p, rng, 0.7, 1.3))
				continue
			if f >= 0.6 and rng.randf() < 0.35 and dc > CLEAR_CAMP:
				_add(out, "helecho", _xf(t, p, rng, 0.8, 1.4))
				continue
			if f < 0.5 and rng.randf() < 0.015 and dc > 20.0:
				_add(out, "mata_b", _xf(t, p, rng, 0.6, 1.0))
				continue
			# Flores en manchones del pasto (también en el claro: es lindo)
			var fl := flowers.get_noise_2d(p.x, p.y)
			if f < 0.55 and fl > 0.28 and rng.randf() < 0.5:
				var fk := "flores_amarillas" if fl > 0.5 else ("flores_blancas" if int(p.x * 0.05) % 2 == 0 else "flores_violetas")
				_add(out, fk, _xf(t, p, rng, 1.4, 2.2))
		x += TREE_STEP
	if with_grass:
		out["grass"] = grass_plan(t, seed, forest)
	return out

## Matas de pasto: densas en el prado, ralas bajo el bosque, nada en playa ni roca.
static func grass_plan(t: TerrainData, seed: int, forest: FastNoiseLite = null) -> Array:
	if forest == null: forest = _noise(seed + 11, 0.0055)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 13 + 5
	var res: Array = []
	var step := 1.3
	var w := t.world_size()
	var x := step * 0.5
	while x < w:
		var z := step * 0.5
		while z < w:
			var p := Vector2(x + rng.randf_range(-0.8, 0.8), z + rng.randf_range(-0.8, 0.8))
			z += step
			var h := t.get_height(p.x, p.y)
			if h < BEACH_H + 0.2: continue
			var f := forest.get_noise_2d(p.x, p.y) * 0.5 + 0.5
			var keep := 0.85 - smoothstep(0.55, 0.7, f) * 0.6
			if rng.randf() > keep: continue
			if t.slope_deg(p.x, p.y) > 26.0: continue
			res.append(_xf(t, p, rng, 0.7, 1.35))
		x += step
	return res

static func _tree_kind(h: float, sp: float, rng: RandomNumberGenerator) -> String:
	var kind: String
	if h > 13.0: kind = "pine" if rng.randf() < 0.85 else "birch"
	elif sp > 0.25: kind = "pine"
	elif sp < -0.3: kind = "birch"
	else: kind = "oak" if rng.randf() < 0.8 else "birch"
	var r := rng.randf()
	var size := "small" if r < 0.25 else ("medium" if r < 0.7 else "large")
	return "%s_%s" % [kind, size]

static func _xf(t: TerrainData, p: Vector2, rng: RandomNumberGenerator, smin: float, smax: float, tilt: bool = false) -> Transform3D:
	var y := t.get_height(p.x, p.y)
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	if tilt:   # las rocas se asientan inclinadas según la ladera
		var n := t.normal_at(p.x, p.y)
		var axis := Vector3.UP.cross(n)
		if axis.length() > 0.001:
			b = Basis(axis.normalized(), Vector3.UP.angle_to(n) * 0.7) * b
	return Transform3D(b.scaled(Vector3.ONE * rng.randf_range(smin, smax)), Vector3(p.x, y - 0.05, p.y))

static func _add(out: Dictionary, kind: String, xf: Transform3D) -> void:
	if not out.has(kind): out[kind] = []
	(out[kind] as Array).append(xf)

static func _noise(s: int, freq: float) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 3
	return nz

static func count(plan_out: Dictionary, prefix: String) -> int:
	var n := 0
	for k in plan_out:
		if String(k).begins_with(prefix): n += (plan_out[k] as Array).size()
	return n
