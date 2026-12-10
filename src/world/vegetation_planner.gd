class_name VegetationPlanner
extends RefCounted
## Dónde va cada árbol, mata, roca, flor y mata de pasto (puro, determinista, con tests).
##
## Reglas (lo que hace que un bosque se lea como bosque y un claro como claro):
##   - bosques en manchones (ruido de baja frecuencia) con claros entre medio, y algún
##     árbol suelto en el pasto;
##   - pinos en las alturas, robles en el llano, abedules sueltos y en los bordes;
##   - matas en el borde del bosque; adentro helechos, tocones, troncos caídos y hongos;
##   - flores y pasto alto en manchones del prado, brezo en las cimas ventosas de los
##     acantilados y en las alturas, rocas en las laderas;
##   - en la playa piedras, troncos de deriva y alga varada en la línea del agua, y pasto
##     de duna donde la arena sube hacia el prado;
##   - nada en el claro del campamento, en la cima del faro, en el agua ni en las
##     pendientes fuertes, ni en las zonas de los hitos (`clear`, de LandmarkPlanner);
##     en la playa solo lo de playa.
## Devuelve {tipo: Array[Transform3D]} con el tipo = nombre del modelo
## ("pine_large", "mata_a"…) y "grass" para las matas de pasto.

const CLEAR_CAMP: float = 42.0        ## radio sin nada alto alrededor del campamento
const CLEAR_CAMP_SOFT: float = 70.0   ## hasta acá, el bosque se ralea
const CLEAR_FARO: float = 26.0
const MAX_SLOPE_TREE: float = 28.0
const BEACH_H: float = 1.6            ## por debajo es playa
const COLUMN_H: float = 10.0          ## alto de los modelos de columna de roca
const COLUMN_SINK: float = 3.0        ## las columnas arrancan así bajo el agua

const TREE_STEP: float = 5.0
const TREE_SCALE := Vector2(2.1, 3.0)   ## los modelos miden 2,5–4,7 m (como escalaba el juego viejo)
## La versión del reparto (9-dic): la 2 suma los pedreros. Una partida guardada con la 1 se rearma con la 1: si no, las
## rocas nuevas correrían la numeración de lo cosechado (Harvest) y caerían encima de sus obras.
const VERSION: int = 2
## Los pedreros (9-dic, el usuario: "falta poner más piedras juntas"; eligió 5 a 8 rocas, unos pocos por la isla y por lo
## menos uno a menos de 150 m del campamento, para la piedra de las primeras obras). Las rocas sueltas siguen.
const PEDREROS: int = 6                       ## cuántos en la isla. PROPUESTO
const PEDRERO_ROCKS := Vector2i(5, 8)          ## rocas por pedrero (el usuario)
const PEDRERO_NEAR_M: float = 150.0            ## el primero, a menos de esto del campamento (el usuario)
const PEDRERO_R: float = 5.0                   ## radio del grupo: lo que tiene adentro se despeja
const PEDRERO_APART_M: float = 120.0           ## entre un pedrero y otro, por lo menos. PROPUESTO
## Densidad del bosque (0 … 1) en cada vértice del terreno: el shader oscurece el suelo
## donde hay bosque. Mismo ruido y misma regla que los árboles de `plan`.
static func forest_layer(t: TerrainData, seed: int) -> PackedFloat32Array:
	var forest := _noise(seed + 11, 0.0055)
	var n := t.size + 1
	var out := PackedFloat32Array()
	out.resize(n * n)
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro_v: Vector3 = t.landmarks.get("faro", Vector3(-9999, 0, -9999))
	var faro := Vector2(faro_v.x, faro_v.z)
	var cliff: PackedFloat32Array = t.layers.get("cliff", PackedFloat32Array())
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x := ix * t.cell
			var z := iz * t.cell
			var h := t.heights[i]
			if h < BEACH_H:
				out[i] = 0.0
				continue
			var f := forest.get_noise_2d(x, z) * 0.5 + 0.5
			var thin := smoothstep(CLEAR_CAMP, CLEAR_CAMP_SOFT, Vector2(x, z).distance_to(camp))
			thin *= smoothstep(CLEAR_FARO, CLEAR_FARO + 25.0, Vector2(x, z).distance_to(faro))
			thin *= 1.0 - _windy(cliff[i] if cliff.size() > i else 0.0, h) * 0.75
			out[i] = smoothstep(0.5, 0.64, f) * thin
	return out

## Cima de acantilado expuesta al viento (0 … 1): poco árbol, brezo y pasto alto.
static func _windy(cliff: float, h: float) -> float:
	return smoothstep(0.2, 0.5, cliff) * smoothstep(3.0, 6.0, h)

## Borra el suelo de bosque en las zonas de los hitos (ahí no crece nada alto).
static func clear_forest_layer(t: TerrainData, clear: Array) -> void:
	if clear.is_empty() or not t.layers.has("forest"): return
	var L: PackedFloat32Array = t.layers["forest"]
	var n := t.size + 1
	for z in clear:
		var c: Vector2 = z[0]
		var r: float = z[1] + 6.0
		for iz in range(maxi(0, int((c.y - r) / t.cell)), mini(n, int((c.y + r) / t.cell) + 1)):
			for ix in range(maxi(0, int((c.x - r) / t.cell)), mini(n, int((c.x + r) / t.cell) + 1)):
				var d := Vector2(ix * t.cell, iz * t.cell).distance_to(c)
				L[iz * n + ix] *= smoothstep(z[1], r, d)
	t.layers["forest"] = L

## `version`: la del reparto (VERSION en una partida nueva; la guardada, al cargar).
static func plan(t: TerrainData, seed: int, with_grass: bool = true, clear: Array = [], version: int = VERSION) -> Dictionary:
	var out := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7 + 3
	var forest := _noise(seed + 11, 0.0055)
	var species := _noise(seed + 12, 0.009)
	var flowers := _noise(seed + 13, 0.02)
	var meadow := _noise(seed + 14, 0.013)    ## manchones de pasto alto
	var dunes := _noise(seed + 15, 0.03)      ## matas de duna agrupadas
	var w := t.world_size()
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro_v: Vector3 = t.landmarks.get("faro", Vector3(-9999, 0, -9999))
	var faro := Vector2(faro_v.x, faro_v.z)

	var x := TREE_STEP * 0.5
	while x < w:
		var z := TREE_STEP * 0.5
		while z < w:
			# Cada celda con su propio azar, sacado de su lugar: así lo que cambia en un lugar (una
			# zona libre nueva, un lago) no corre el bosque del resto de la isla. Antes era una sola
			# secuencia y las carpas del 8.1 movían árboles a cientos de metros (la regresión del 3-dic).
			rng.seed = cell_seed(seed, int(x / TREE_STEP), int(z / TREE_STEP))
			var p := Vector2(x + rng.randf_range(-2.2, 2.2), z + rng.randf_range(-2.2, 2.2))
			z += TREE_STEP
			if not clear.is_empty() and LandmarkPlanner.in_clear(clear, p): continue
			var h := t.get_height(p.x, p.y)
			var cliff := t.layer_at("cliff", p.x, p.y)
			# Bloques caídos al pie de los acantilados, medio hundidos en el agua
			if cliff > 0.45 and h > -3.0 and h < 1.2:
				if rng.randf() < 0.32:
					var bk: String = ["roca_a", "roca_b", "roca_c"][rng.randi() % 3]
					var bx := _xf(t, p, rng, 2.2, 4.6, true)
					bx.origin.y = maxf(bx.origin.y, t.sea_level - 1.4)
					_add(out, bk, bx)
				continue
			var slope := t.slope_deg(p.x, p.y)
			# Pared del acantilado: columnas de roca prismáticas (referencias de la fase 0)
			# que van del agua al borde de arriba; el terreno facetado no puede hacer una
			# pared a pique, las columnas sí
			if cliff > 0.5 and h > 0.5 and slope > 42.0:
				if rng.randf() < 0.95:
					var top := _ring_max(t, p, 7.0)
					var base := t.sea_level - COLUMN_SINK
					var span := top + 0.4 - base
					if span > 5.0:
						var ck: String = ["columna_roca_a", "columna_roca_b", "columna_roca_c"][rng.randi() % 3]
						var sw := rng.randf_range(1.3, 1.9)   # anchas: tapan la cara facetada de atrás
						var cb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sw, span / COLUMN_H, sw))
						_add(out, ck, Transform3D(cb, Vector3(p.x, base, p.y)))
				continue
			# Agua (mar o lago): nada; la orilla de barro de un lago, solo juncos (más abajo)
			var wl := t.water_level_at(p.x, p.y)
			if h < wl + 0.2 and t.layer_at("lake", p.x, p.y) < 0.05: continue
			if t.layer_at("lake", p.x, p.y) > 0.3 and h < wl + 1.0:
				_lake_shore(out, t, p, h, wl, rng)
				continue
			var dc := p.distance_to(camp)
			var df := p.distance_to(faro)
			var f := forest.get_noise_2d(p.x, p.y) * 0.5 + 0.5          # 0 … 1
			var beach := h < BEACH_H
			# Playa: en la línea del agua alga varada, troncos y piedras; arriba, pasto de duna
			if beach:
				var r := rng.randf()
				var wet := h < t.sea_level + 0.6
				# El alga queda en matas sobre la línea de la marea (de a una se perdía)
				if wet and cliff < 0.3 and r < 0.05:
					for k in 2 + rng.randi() % 2:   # cada pieza del grupo, en la línea del agua
						var q := p + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
						if t.get_height(q.x, q.y) < t.sea_level + 0.8:
							_add(out, "alga_varada", _xf(t, q, rng, 0.9, 1.5))
				elif not wet and h > 0.9 and slope < 16.0 and dunes.get_noise_2d(p.x, p.y) > -0.1 and r < 0.4:
					_cluster(out, "pasto_duna", t, p, rng, 3, 1.8, 1.0, 1.5)
				elif r < 0.06: _add(out, "tronco_deriva", _xf(t, p, rng, 0.9, 1.3))
				elif r < 0.1: _add(out, "piedra_chica_" + ("a" if rng.randf() < 0.5 else "b"), _xf(t, p, rng, 0.8, 1.6))
				continue
			# Donde la arena sube al prado, la duna sigue un poco
			if h < BEACH_H + 1.3 and f < 0.5 and dunes.get_noise_2d(p.x, p.y) > 0.05 and rng.randf() < 0.35:
				_cluster(out, "pasto_duna", t, p, rng, 2, 1.6, 0.9, 1.4)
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
			# Cima de acantilado expuesta al viento: brezo y pasto alto, pocos árboles
			var windy := _windy(cliff, h)
			if windy > 0.3 and slope < 28.0 and dc > CLEAR_CAMP and rng.randf() < 0.55 * windy:
				if rng.randf() < 0.35: _cluster(out, "brezo_" + ("a" if rng.randf() < 0.5 else "b"), t, p, rng, 3, 2.0, 1.0, 1.8)
				else: _cluster(out, "pasto_alto", t, p, rng, 3, 1.8, 1.0, 1.4)
				continue
			var dens := smoothstep(0.52, 0.66, f) * camp_thin
			var tree_p := (dens * 0.85 + 0.012 * camp_thin) * (1.0 - windy * 0.75)
			if tall_ok and rng.randf() < tree_p:
				# Los modelos miden 2,5–4,7 m: escalados quedan árboles de 8–12 m
				_add(out, _tree_kind(h, species.get_noise_2d(p.x, p.y), rng), _xf(t, p, rng, TREE_SCALE.x, TREE_SCALE.y))
				continue
			# Borde del bosque: matas; adentro: helechos
			if tall_ok and f > 0.46 and f < 0.6 and rng.randf() < 0.22:
				var mk := "mata_bayas" if rng.randf() < 0.15 else ("mata_a" if rng.randf() < 0.5 else "mata_b")
				_add(out, mk, _xf(t, p, rng, 0.7, 1.3))
				continue
			# Suelo del bosque: tocones, troncos caídos con musgo y hongos; si no, helechos
			if f >= 0.58 and dc > CLEAR_CAMP:
				var r2 := rng.randf()
				if r2 < 0.03:
					_add(out, "tocon", _xf(t, p, rng, 0.8, 1.3))
					continue
				if r2 < 0.06 and slope < 15.0:
					_add(out, "tronco_caido", _xf(t, p, rng, 0.9, 1.3, true))
					continue
				if r2 < 0.14:
					_cluster(out, "hongos_" + ("rojos" if rng.randf() < 0.3 else "pardos"), t, p, rng, 2, 1.2, 1.6, 2.4)
					continue
			if f >= 0.6 and rng.randf() < 0.35 and dc > CLEAR_CAMP:
				_add(out, "helecho", _xf(t, p, rng, 0.8, 1.4))
				continue
			# Alturas abiertas: brezo suelto
			if h > 11.0 and f < 0.52 and dc > CLEAR_CAMP and rng.randf() < 0.05:
				_cluster(out, "brezo_" + ("a" if rng.randf() < 0.5 else "b"), t, p, rng, 2, 1.6, 1.0, 1.6)
				continue
			# Manchones de pasto alto en el prado
			# (poco: las matas de pasto de GrassView ya hacen el prado; con espigas por todos
			# lados se veían palitos amarillos)
			if f < 0.5 and dc > 30.0 and slope < 22.0 and meadow.get_noise_2d(p.x, p.y) > 0.18 and rng.randf() < 0.08:
				_cluster(out, "pasto_alto", t, p, rng, 3, 1.8, 1.0, 1.5)
				continue
			if f < 0.5 and rng.randf() < 0.015 and dc > 20.0:
				_add(out, "mata_b", _xf(t, p, rng, 0.6, 1.0))
				continue
			# Flores en manchones del pasto (también en el claro: es lindo): grupitos de
			# margaritas mezcladas, blancas, amarillas y rosadas, como la referencia
			var fl := flowers.get_noise_2d(p.x, p.y)
			if f < 0.55 and fl > 0.28 and rng.randf() < 0.5:
				for n in 2:
					var r3 := rng.randf()
					var fk := "flores_blancas" if r3 < 0.45 else ("flores_amarillas" if r3 < 0.8 else "flores_rosas")
					var q := p + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2))
					_add(out, fk, _xf(t, q, rng, 1.0, 1.4))
		x += TREE_STEP
	# Un muelle por lago: de la orilla del lado del campamento hacia el centro del agua
	for lake in t.lakes:
		var j := jetty_xf(t, lake)
		if j != Transform3D(): _add(out, "muelle", j)
	if version >= 2: pedreros(out, t, seed, clear)
	if with_grass:
		out["grass"] = grass_plan(t, seed, clear)
	return out

## Los pedreros (versión 2): grupos de PEDRERO_ROCKS rocas en el pasto, con su propio azar (así el resto de la isla queda
## igual: cada celda tiene el suyo). El primero entre el claro del campamento y PEDRERO_NEAR_M; los demás donde haya lugar,
## separados. Lo que había adentro del grupo (árboles, matas, flores) se saca: las rocas no se encajan en un tronco.
## Devuelve los centros (para las pruebas).
static func pedreros(out: Dictionary, t: TerrainData, seed: int, clear: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 977
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var faro_v: Vector3 = t.landmarks.get("faro", Vector3(-9999, 0, -9999))
	var faro := Vector2(faro_v.x, faro_v.z)
	var w := t.world_size()
	var centers: Array = []
	for i in PEDREROS:
		for tries in 3000:
			var c: Vector2
			if i == 0:   # el de cerca: en el anillo entre el claro y PEDRERO_NEAR_M
				var ang := rng.randf() * TAU
				var d := rng.randf_range(CLEAR_CAMP + PEDRERO_R + 3.0, PEDRERO_NEAR_M - PEDRERO_R)
				c = camp + Vector2(cos(ang), sin(ang)) * d
			else:
				c = Vector2(rng.randf_range(0.0, w), rng.randf_range(0.0, w))
			if not _pedrero_ok(t, c, camp, faro, clear): continue
			if centers.any(func(o): return (o as Vector2).distance_to(c) < PEDRERO_APART_M): continue
			centers.append(c)
			break
	for c in centers:
		for kind in out.keys():   # despejar el lugar
			var list: Array = out[kind]
			out[kind] = list.filter(func(xf): return Vector2((xf as Transform3D).origin.x, (xf as Transform3D).origin.z).distance_to(c) > PEDRERO_R + 1.5)
		var n := rng.randi_range(PEDRERO_ROCKS.x, PEDRERO_ROCKS.y)
		var put: Array = []
		for tries in 80:
			if put.size() >= n: break
			var q: Vector2 = c + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * PEDRERO_R
			if q.distance_to(c) > PEDRERO_R or put.any(func(o): return (o as Vector2).distance_to(q) < 2.4): continue
			if t.is_water(q.x, q.y) or t.is_lake(q.x, q.y): continue
			put.append(q)
			_add(out, ["roca_a", "roca_b", "roca_c"][rng.randi() % 3], _xf(t, q, rng, 1.3, 2.4, true))
	return centers

## ¿Va un pedrero ahí? (puro) En tierra firme y no en la playa, sin pendiente fuerte ni acantilado, fuera del claro del
## campamento, de la cima del faro y de las zonas de los hitos.
static func _pedrero_ok(t: TerrainData, c: Vector2, camp: Vector2, faro: Vector2, clear: Array) -> bool:
	var w := t.world_size()
	if c.x < PEDRERO_R or c.y < PEDRERO_R or c.x > w - PEDRERO_R or c.y > w - PEDRERO_R: return false
	if c.distance_to(camp) < CLEAR_CAMP + PEDRERO_R + 3.0 or c.distance_to(faro) < CLEAR_FARO + 10.0: return false
	if not clear.is_empty() and LandmarkPlanner.in_clear(clear, c): return false
	for k in 9:   # el centro y ocho puntos del borde
		var q := c if k == 0 else c + Vector2.from_angle(float(k) * TAU / 8.0) * PEDRERO_R
		if t.is_water(q.x, q.y) or t.is_lake(q.x, q.y): return false
		if t.get_height(q.x, q.y) < BEACH_H + 0.5 or t.slope_deg(q.x, q.y) > 22.0 or t.layer_at("cliff", q.x, q.y) > 0.3: return false
		if not clear.is_empty() and LandmarkPlanner.in_clear(clear, q): return false
	return true

## El azar de una celda del bosque (puro): sale de la semilla y del lugar, no de lo que se
## repartió antes.
static func cell_seed(seed: int, i: int, j: int) -> int:
	var h := seed * 0x9E3779B1 + i * 0x85EBCA77 + j * 0xC2B2AE3D
	h = (h ^ (h >> 15)) * 0x2C1B3C6D
	return h ^ (h >> 12)

## Matas de pasto: densas en el prado, ralas bajo el bosque, nada en playa ni roca.
## Las matas de pasto (referencia `docs/referencias/fase0/pradera_viento.jpg`): en
## manchones, con facetas peladas entre ellos; ni en la arena, ni en la roca, ni bajo el
## bosque (ahí van helechos), ni en las zonas libres de los hitos. Cada mata lleva el color
## del suelo donde nace (`TerrainPalette.ground_color`): oliva en el pasto, dorada en las
## manchas secas. Devuelve {"xf": [Transform3D], "col": PackedColorArray (sRGB, a = azar)}.
const GRASS_STEP: float = 1.1    ## dentro de los manchones, una mata cada ~1,2 m²: manojos que se tocan
static func grass_plan(t: TerrainData, seed: int, clear: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 13 + 5
	var patches := _noise(seed + 17, 0.028)
	var nz := TerrainPalette.noises(seed)
	var forest_noise := _noise(seed + 11, 0.0055)
	var xfs: Array = []
	var cols := PackedColorArray()
	var w := t.world_size()
	var x := GRASS_STEP * 0.5
	while x < w:
		var z := GRASS_STEP * 0.5
		while z < w:
			var p := Vector2(x + rng.randf_range(-0.9, 0.9), z + rng.randf_range(-0.9, 0.9))
			z += GRASS_STEP
			var keep := rng.randf()
			var h := t.get_height(p.x, p.y)
			if h < BEACH_H + 0.3: continue
			var free := clear.is_empty() or not LandmarkPlanner.in_clear(clear, p)
			if h < t.water_level_at(p.x, p.y) + 0.4: continue
			if t.layer_at("lake", p.x, p.y) > 0.3 and h < t.water_level_at(p.x, p.y) + 1.0: continue   # barro
			var slope := t.slope_deg(p.x, p.y)
			if slope > 28.0: continue
			if t.layer_at("cliff", p.x, p.y) > 0.5 and slope > 20.0: continue
			var f: float = t.layer_at("forest", p.x, p.y) if t.layers.has("forest") else forest_noise.get_noise_2d(p.x, p.y) * 0.5 + 0.5
			if f > 0.55: continue
			# Manchones: alfombra donde el ruido es alto, casi pelado donde es bajo (como la
			# referencia: tiras de pasto alto con facetas desnudas entre ellas)
			var dens := smoothstep(0.0, 0.22, patches.get_noise_2d(p.x, p.y)) * 0.95 + 0.02
			if keep > dens: continue
			# En una zona libre se gasta el mismo azar y se tira: así no corre las matas de toda
			# la isla (pasaba con cada zona nueva)
			var gx := _xf(t, p, rng, 0.85, 1.4)
			var shade := rng.randf()
			if not free: continue
			xfs.append(gx)
			var c := TerrainPalette.ground_color(t, p.x, p.y, nz, BEACH_H)
			cols.append(Color(c.r, c.g, c.b, shade))
		x += GRASS_STEP
	return {"xf": xfs, "col": cols}

## Dónde va el muelle de un lago: en la orilla que mira al campamento, entrando al agua
## (el modelo crece por su −Z local desde la orilla).
static func jetty_xf(t: TerrainData, lake: Dictionary) -> Transform3D:
	var c: Vector2 = lake.center
	var to_camp := (Vector2(t.spawn.x, t.spawn.z) - c).normalized()
	var nz := LakePlanner._edge_noise(lake)
	# La orilla de afuera: el último punto con agua en esa dirección (desde el centro se
	# topaba primero con el islote y el muelle quedaba ahí)
	var last := 0.0
	var r := 0.0
	while r < 240.0:
		if LakePlanner.u_at(lake, c + to_camp * r, nz) > 0.0: last = r
		r += 0.5
	var p := c + to_camp * (last + 3.0)   # en tierra firme: justo en el borde la celda mezcla fondo y orilla
	var h := t.get_height(p.x, p.y)
	if h < float(lake.level) + 0.15: return Transform3D()
	return Transform3D(Basis.looking_at(Vector3(-to_camp.x, 0.0, -to_camp.y), Vector3.UP), Vector3(p.x, t.ground_height(p.x, p.y) - 0.05, p.y))

## La orilla de un lago (referencia lago_arroyo.jpg): juncos y totoras donde el agua es
## baja o la orilla es barro, y nenúfares flotando un poco más adentro.
static func _lake_shore(out: Dictionary, t: TerrainData, p: Vector2, h: float, wl: float, rng: RandomNumberGenerator) -> void:
	var depth := wl - h
	var r := rng.randf()
	if depth > -0.5 and depth < 0.7 and r < 0.75:
		_cluster(out, "juncos", t, p, rng, 3 + rng.randi() % 2, 1.8, 0.8, 1.35)
	elif depth > 0.6 and depth < 2.2 and r < 0.3:
		var q := p + Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
		if not t.is_lake(q.x, q.y): return   # corrido al azar puede caer en la orilla
		var wq := t.water_level_at(q.x, q.y)
		_add(out, "nenufares", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(q.x, wq + 0.02, q.y)))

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
	var y := t.ground_height(p.x, p.y)   # el suelo que se ve (TerrainFacets), no la grilla lisa
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	if tilt:   # las rocas se asientan inclinadas según la cara del suelo
		var n := t.ground_normal(p.x, p.y)
		var axis := Vector3.UP.cross(n)
		if axis.length() > 0.001:
			b = Basis(axis.normalized(), Vector3.UP.angle_to(n) * 0.7) * b
	return Transform3D(b.scaled(Vector3.ONE * rng.randf_range(smin, smax)), Vector3(p.x, y - 0.05, p.y))

## La altura más alta alrededor de un punto (el borde de arriba de un acantilado).
static func _ring_max(t: TerrainData, p: Vector2, r: float) -> float:
	var m := t.ground_height(p.x, p.y)
	for i in 8:
		var q := p + Vector2(cos(i * TAU / 8.0), sin(i * TAU / 8.0)) * r
		m = maxf(m, t.ground_height(q.x, q.y))
	return m

## Varias piezas del mismo tipo juntas (las matas sueltas de a una se leen como ruido).
static func _cluster(out: Dictionary, kind: String, t: TerrainData, p: Vector2, rng: RandomNumberGenerator, n: int, spread: float, smin: float, smax: float) -> void:
	for i in n:
		var q := p + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		_add(out, kind, _xf(t, q, rng, smin, smax))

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
