class_name SoilPlanner
extends RefCounted
## El suelo de la isla: qué tan fértil es la tierra y cuánta agua hay debajo (puro,
## determinista por semilla, con tests). Lo usa IslandGenerator al final; deja tres capas
## en TerrainData (0 … 1 por vértice, como "forest" o "cliff"):
##   - "salt": la sal del mar en el suelo y en el agua de abajo. Alta en la costa (el mar
##     y el viento salado), nula tierra adentro. Un pozo con sal da agua salobre.
##   - "groundwater": qué tan cerca está el agua de abajo (para los pozos). Más en lo bajo,
##     en las hondonadas y junto a los lagos; poca en las lomas, lo alto y la roca.
##   - "fertility": qué tan buena es la tierra para cultivar. Mejor en lo llano, lo bajo y
##     lo húmedo (las vegas junto a los lagos); mala en la costa salada, las laderas, la
##     roca y lo alto, donde el suelo es delgado.
## Las tres se calculan en una grilla gruesa (STEP_M metros) y se agrandan a la del
## terreno; bajo el agua la fertilidad y el agua de pozo son 0. Las mismas cuentas, sin la
## grilla, están en `salt_of`, `groundwater_of` y `fertility_of` (con tests).
##
## La fertilidad que se gasta al cultivar y la rotación son del juego (módulo de economía):
## esto es el suelo como lo encontraron los náufragos.

const STEP_M: float = 4.0          ## metros entre muestras de la grilla gruesa
const RELIEF_R: float = 40.0       ## radio (m) para saber si un lugar es hondonada o loma
const SALT_NEAR: float = 12.0      ## hasta acá del mar, sal plena
const SALT_FAR: float = 65.0       ## desde acá, sin sal
const LAKE_REACH: float = 130.0    ## hasta dónde el lago sube el agua de abajo
const BRACKISH: float = 0.35       ## con más sal que esto, el agua de un pozo es salobre

## Calcula las tres capas y las deja en `t.layers`.
static func plan(t: TerrainData, seed: int) -> void:
	var g := grid(t)
	var n: int = g.n
	var hs: PackedFloat32Array = g.h
	var sea := PackedByteArray()
	var lake := PackedByteArray()
	sea.resize(n * n)
	lake.resize(n * n)
	var wet := PackedByteArray()
	wet.resize(n * n)
	for i in n * n:
		var under: bool = hs[i] < g.wl[i]
		wet[i] = 1 if under else 0
		if under:
			if g.wl[i] > t.sea_level + 0.1: lake[i] = 1
			else: sea[i] = 1
	var ds := distance(sea, n, g.step)
	var dl := distance(lake, n, g.step)
	var avg := box_blur(hs, n, maxi(1, int(round(RELIEF_R / g.step))))
	var patches := _noise(seed + 41, 1.0 / 160.0)
	var aquifer := _noise(seed + 42, 1.0 / 260.0)
	var salt := PackedFloat32Array()
	var water := PackedFloat32Array()
	var fert := PackedFloat32Array()
	salt.resize(n * n)
	water.resize(n * n)
	fert.resize(n * n)
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var x: float = ix * g.step
			var z: float = iz * g.step
			var s := salt_of(ds[i], patches.get_noise_2d(x, z))
			if wet[i] == 1:
				salt[i] = 1.0 if sea[i] == 1 else 0.0
				continue
			var slope := _slope(hs, n, ix, iz, g.step)
			var cliff := t.layer_at("cliff", x, z)
			var gw := groundwater_of(hs[i] - t.sea_level, hs[i] - avg[i], dl[i], slope, cliff, aquifer.get_noise_2d(x, z))
			salt[i] = s
			water[i] = gw
			fert[i] = fertility_of(hs[i] - t.sea_level, hs[i] - avg[i], slope, cliff, gw, s, patches.get_noise_2d(x, z))
	t.layers["salt"] = _to_terrain(t, salt, n, false)
	t.layers["groundwater"] = _to_terrain(t, water, n, true)
	t.layers["fertility"] = _to_terrain(t, fert, n, true)

## La sal del suelo (puro): plena hasta SALT_NEAR del mar y nada desde SALT_FAR; el ruido
## (-1 … 1) corre el borde ±20 m para que no sea una franja pareja.
static func salt_of(sea_dist: float, nz: float) -> float:
	return 1.0 - smoothstep(SALT_NEAR, SALT_FAR, sea_dist + nz * 20.0)

## El agua de abajo (puro, 0 … 1). `above`: altura sobre el mar; `relief`: altura menos el
## promedio de alrededor (negativa en una hondonada); `lake_dist`: metros al lago más
## cercano; `slope` en grados; `cliff` (0 … 1) la roca de la costa alta; `nz` (-1 … 1) las
## napas, que no son parejas.
static func groundwater_of(above: float, relief: float, lake_dist: float, slope: float, cliff: float, nz: float) -> float:
	var low := 1.0 - smoothstep(1.0, 20.0, above)                 # lo bajo tiene el agua cerca
	var by_lake := 1.0 - smoothstep(15.0, LAKE_REACH, lake_dist)  # el lago la sube alrededor
	var hollow := clampf(-relief / 5.0, -1.0, 1.0)                # hondonada +, loma −
	var w := 0.55 * low + 0.45 * by_lake + 0.25 * hollow + 0.18 * nz + 0.08
	w *= 1.0 - 0.7 * cliff
	w *= 1.0 - 0.6 * smoothstep(18.0, 35.0, slope)
	return clampf(w, 0.0, 1.0)

## La fertilidad (puro, 0 … 1). Además de lo de arriba: `water` (el agua de abajo, que la
## tierra húmeda aprovecha), `salt` (la sal la quema) y `nz` (-1 … 1, manchones de suelo).
static func fertility_of(above: float, relief: float, slope: float, cliff: float, water: float, salt: float, nz: float) -> float:
	var depth := 1.0 - smoothstep(6.0, 26.0, slope)               # en la ladera el suelo es delgado
	depth *= 1.0 - 0.55 * smoothstep(9.0, 24.0, above)            # y en lo alto también
	depth *= 1.0 - cliff                                          # en la roca, nada
	var moist := lerpf(0.45, 1.0, water)
	var vega := 0.18 * clampf(-relief / 4.0, 0.0, 1.0)            # lo que baja de las lomas
	var f := (depth * moist + vega) * (0.78 + 0.32 * nz)
	return clampf(f * (1.0 - salt), 0.0, 1.0)

## El suelo en palabras, para el panel de pruebas y la interfaz (puro): "Tierra buena ·
## agua cerca · dulce". `soil`: {fertility, groundwater, salt} (TerrainData.soil_at).
static func describe(soil: Dictionary) -> String:
	var f: float = soil.get("fertility", 0.0)
	var w: float = soil.get("groundwater", 0.0)
	var land := "Tierra pobre" if f < 0.2 else ("Tierra regular" if f < 0.45 else ("Tierra buena" if f < 0.7 else "Tierra muy buena"))
	var well := "sin agua de pozo" if w < 0.25 else ("agua honda" if w < 0.5 else ("agua cerca" if w < 0.75 else "agua a flor de tierra"))
	var taste := "salobre" if float(soil.get("salt", 0.0)) > BRACKISH else "dulce"
	return "%s (%d %%) · %s (%d %%)%s" % [land, roundi(f * 100.0), well, roundi(w * 100.0), "" if w < 0.25 else " · " + taste]

## La grilla gruesa: cada STEP_M metros, con la altura y el nivel del agua del terreno.
static func grid(t: TerrainData) -> Dictionary:
	var stride := maxi(1, int(round(STEP_M / t.cell)))
	var n := t.size / stride + 1
	var h := PackedFloat32Array()
	var wl := PackedFloat32Array()
	h.resize(n * n)
	wl.resize(n * n)
	for iz in n:
		for ix in n:
			h[iz * n + ix] = t.h_at(ix * stride, iz * stride)
			wl[iz * n + ix] = t.water_level_v(ix * stride, iz * stride)
	return {"n": n, "step": stride * t.cell, "h": h, "wl": wl}

## Distancia en metros (chaflán de dos pasadas, 8 vecinos) a la celda marcada más cercana.
## Sin ninguna marcada, todo queda lejísimos.
static func distance(mark: PackedByteArray, n: int, step: float) -> PackedFloat32Array:
	const FAR := 1.0e9
	var d := PackedFloat32Array()
	d.resize(n * n)
	for i in n * n: d[i] = 0.0 if mark[i] == 1 else FAR
	var diag := step * 1.41421
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var v := d[i]
			if ix > 0: v = minf(v, d[i - 1] + step)
			if iz > 0:
				v = minf(v, d[i - n] + step)
				if ix > 0: v = minf(v, d[i - n - 1] + diag)
				if ix < n - 1: v = minf(v, d[i - n + 1] + diag)
			d[i] = v
	for iz in range(n - 1, -1, -1):
		for ix in range(n - 1, -1, -1):
			var i := iz * n + ix
			var v := d[i]
			if ix < n - 1: v = minf(v, d[i + 1] + step)
			if iz < n - 1:
				v = minf(v, d[i + n] + step)
				if ix < n - 1: v = minf(v, d[i + n + 1] + diag)
				if ix > 0: v = minf(v, d[i + n - 1] + diag)
			d[i] = v
	return d

## Promedio en un cuadrado de (2r + 1)² celdas (sumas corridas, dos pasadas).
static func box_blur(src: PackedFloat32Array, n: int, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	var out := PackedFloat32Array()
	tmp.resize(n * n)
	out.resize(n * n)
	for iz in n:
		var acc := 0.0
		var row := iz * n
		for k in range(-r, r + 1): acc += src[row + clampi(k, 0, n - 1)]
		for ix in n:
			tmp[row + ix] = acc / (2 * r + 1)
			acc += src[row + clampi(ix + r + 1, 0, n - 1)] - src[row + clampi(ix - r, 0, n - 1)]
	for ix in n:
		var acc := 0.0
		for k in range(-r, r + 1): acc += tmp[clampi(k, 0, n - 1) * n + ix]
		for iz in n:
			out[iz * n + ix] = acc / (2 * r + 1)
			acc += tmp[clampi(iz + r + 1, 0, n - 1) * n + ix] - tmp[clampi(iz - r, 0, n - 1) * n + ix]
	return out

static func _slope(h: PackedFloat32Array, n: int, ix: int, iz: int, step: float) -> float:
	var dx := h[iz * n + mini(ix + 1, n - 1)] - h[iz * n + maxi(ix - 1, 0)]
	var dz := h[mini(iz + 1, n - 1) * n + ix] - h[maxi(iz - 1, 0) * n + ix]
	return rad_to_deg(atan(Vector2(dx, dz).length() / (2.0 * step)))

## De la grilla gruesa a la del terreno (bilineal, en C++ con Image). Con `dry_only`, lo
## que queda bajo el agua (mar o lago) vale 0.
static func _to_terrain(t: TerrainData, src: PackedFloat32Array, n: int, dry_only: bool) -> PackedFloat32Array:
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RF, src.to_byte_array())
	var m := t.size + 1
	if n != m: img.resize(m, m, Image.INTERPOLATE_BILINEAR)
	var out := img.get_data().to_float32_array()
	if dry_only:
		var wl: PackedFloat32Array = t.layers.get("water_level", PackedFloat32Array())
		for i in out.size():
			var level: float = wl[i] if wl.size() == out.size() else t.sea_level
			if t.heights[i] < level: out[i] = 0.0
	return out

static func _noise(s: int, freq: float) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 3
	return nz
