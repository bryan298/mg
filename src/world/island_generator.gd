class_name IslandGenerator
extends RefCounted
## Genera la isla de Salmar (lógica pura, determinista por semilla, con tests).
##
## La forma:
##   - una costa irregular (ruido sobre la distancia al centro) con playas suaves y
##     algunos tramos de acantilado;
##   - tierra adentro, llanuras onduladas y, en algunas regiones, colinas con crestas;
##   - la colina del faro cerca de la costa, con la cima aplanada para la torre;
##   - el claro del campamento del lado opuesto, llano, para las primeras obras;
##   - debajo del mar, una plataforma que baja hasta el fondo (el agua se ve celeste
##     en la orilla y azul profundo lejos).
## Todo sale de cuatro ruidos con la semilla de la partida: misma semilla, misma isla.

## Versión del generador: subirla cada vez que un cambio hace que la misma semilla dé otra
## isla (o otro suelo, otros lagos). Una partida guardada con otra versión avisa al cargar.
const VERSION: int = 1
const SIZE: int = 512             ## celdas por lado
const CELL: float = 2.0           ## metros por celda → mundo de 1024 m
const RADIUS: float = 0.40        ## radio de la isla, en fracción del mundo
const FARO_HEIGHT: float = 21.0   ## cima aplanada de la colina del faro
const FARO_TOP: float = 16.0      ## radio de la cima llana
const FARO_SKIRT: float = 80.0    ## radio de las faldas de la colina
const CLEARING_H: float = 3.6     ## altura del claro del campamento
const CLEARING_FLAT: float = 34.0 ## radio llano del claro
const CLEARING_SKIRT: float = 75.0
const SEA_FLOOR: float = -9.0
## Mar adentro el fondo sigue bajando: el agua se ve honda y pareja (sin el borde de los
## trozos del fondo que no se dibujan). El shader del agua toma este espesor como tope.
const DEEP_FLOOR: float = -22.0
const CLIFF_TOP_MIN: float = 9.0      ## altura del borde de un acantilado
const CLIFF_TOP_MAX: float = 19.0
const CLIFF_BASE: float = -5.5        ## el agua al pie del acantilado es honda

static func generate(seed: int, size: int = SIZE, cell: float = CELL) -> TerrainData:
	var t := TerrainData.new(size, cell)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var W := size * cell
	var c := Vector2(W, W) * 0.5
	var R := W * RADIUS

	var coast := _noise(seed, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0035, 3)
	var relief := _noise(seed + 1, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.006, 4)
	var hills := _noise(seed + 2, FastNoiseLite.TYPE_PERLIN, 0.004, 4)
	hills.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var region := _noise(seed + 3, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0016, 2)
	var cliffs := _noise(seed + 4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.0045, 2)
	var cliff_h := _noise(seed + 5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 2)
	var cliff_layer := PackedFloat32Array()
	cliff_layer.resize((size + 1) * (size + 1))

	# El faro cerca de la costa; el campamento del lado opuesto, cerca del centro.
	var ang := rng.randf() * TAU
	var faro := c + Vector2(cos(ang), sin(ang)) * R * 0.64
	var camp_ang := ang + PI + rng.randf_range(-0.6, 0.6)
	var camp := c + Vector2(cos(camp_ang), sin(camp_ang)) * R * 0.24

	var n := size + 1
	# La altura que tendría cada celda si no fuera costa (sin playa hundida ni caída de
	# acantilado): con ella se rellenan los pozos de mar encerrados (ver fill_enclosed_sea)
	var inland := PackedFloat32Array()
	inland.resize(n * n)
	for iz in n:
		for ix in n:
			var p := Vector2(ix * cell, iz * cell)
			var df := p.distance_to(faro)
			var ds := p.distance_to(camp)
			# Distancia "de costa": 0 en el centro, ~1 en la orilla. El ruido la vuelve
			# irregular (bahías y cabos); cerca del faro y del claro se asegura tierra.
			var d := p.distance_to(c) / R + coast.get_noise_2d(p.x, p.y) * 0.24
			d -= 0.28 * (1.0 - smoothstep(40.0, 170.0, df))
			d -= 0.20 * (1.0 - smoothstep(60.0, 200.0, ds))
			var land := 1.0 - smoothstep(0.72, 0.98, d)

			# Relieve tierra adentro
			var r := relief.get_noise_2d(p.x, p.y)                           # -1 … 1
			var hmask := smoothstep(-0.05, 0.45, region.get_noise_2d(p.x, p.y))
			var hill := hills.get_noise_2d(p.x, p.y) * 0.5 + 0.5             # 0 … 1
			var h := 1.4 + 3.4 * land + r * 4.2 * land + hill * hill * 19.0 * hmask * land

			# La colina del faro, con la cima aplanada
			# Faldas irregulares (el ruido las corre): tramos empinados de roca
			var skirt := FARO_SKIRT * (0.75 + 0.35 * (relief.get_noise_2d(p.x * 3.0, p.y * 3.0) + 1.0) * 0.5)
			var bump := 1.0 - smoothstep(FARO_TOP, skirt, df)
			bump = bump * bump * (3.0 - 2.0 * bump)
			h = lerpf(h, FARO_HEIGHT, bump)

			# El claro del campamento: llano, apenas ondulado
			var flat := 1.0 - smoothstep(CLEARING_FLAT, CLEARING_SKIRT, ds)
			h = lerpf(h, CLEARING_H + r * 0.35, flat)

			# La costa, por tramos (lo decide el ruido, en tramos largos):
			#  - playa: baja suave hasta el fondo del mar;
			#  - acantilado: la tierra SUBE hacia el borde (una meseta de 9–19 m) y cae casi
			#    vertical al mar en ~12 m, con agua honda al pie.
			var cliff := smoothstep(0.02, 0.28, cliffs.get_noise_2d(p.x, p.y))
			cliff *= smoothstep(CLEARING_SKIRT + 40.0, CLEARING_SKIRT + 120.0, ds)   # el campamento baja a una playa
			var h_beach := lerpf(h, SEA_FLOOR, smoothstep(0.80, 1.12, d))
			var top := lerpf(CLIFF_TOP_MIN, CLIFF_TOP_MAX, cliff_h.get_noise_2d(p.x, p.y) * 0.5 + 0.5)
			var h_top := maxf(h, lerpf(h, top, smoothstep(0.64, 0.9, d)))
			var drop := smoothstep(0.92, 0.942, d)
			var h_cliff := lerpf(h_top, lerpf(CLIFF_BASE, SEA_FLOOR, smoothstep(0.95, 1.1, d)), drop)
			inland[iz * n + ix] = lerpf(h, h_top, cliff)
			h = lerpf(h_beach, h_cliff, cliff)
			h = lerpf(h, DEEP_FLOOR, smoothstep(1.1, 1.24, d))
			t.heights[iz * n + ix] = h
			cliff_layer[iz * n + ix] = cliff * smoothstep(0.6, 0.85, d)   # solo cerca de la costa

	t.layers["cliff"] = cliff_layer
	fill_enclosed_sea(t, inland)
	t.spawn = Vector3(camp.x, t.get_height(camp.x, camp.y), camp.y)
	t.landmarks["faro"] = Vector3(faro.x, t.get_height(faro.x, faro.y), faro.y)
	# Lagos de agua dulce en hondonadas de tierra adentro (formas propias, no círculos)
	LakePlanner.carve(t, LakePlanner.plan(t, seed))
	# El suelo: la sal, el agua de abajo y la fertilidad (después de los lagos: los usa)
	SoilPlanner.plan(t, seed)
	# El suelo como se ve (la malla facetada), con las alturas ya finales
	t.facets = TerrainFacets.build(t)
	return t

## Celdas bajo el mar que el mar abierto (el borde del mundo) alcanza por agua: 1 = sí.
static func open_sea(t: TerrainData) -> PackedByteArray:
	var n := t.size + 1
	var seen := PackedByteArray()
	seen.resize(n * n)
	var q := PackedInt32Array()
	for i in n:
		for k in [i, (n - 1) * n + i, i * n, i * n + n - 1]:
			if seen[k] == 0 and t.heights[k] < t.sea_level:
				seen[k] = 1
				q.append(k)
	var head := 0
	while head < q.size():
		var k := q[head]
		head += 1
		var x := k % n
		var z := k / n
		for nb in [k - 1 if x > 0 else -1, k + 1 if x < n - 1 else -1, k - n if z > 0 else -1, k + n if z < n - 1 else -1]:
			if nb >= 0 and seen[nb] == 0 and t.heights[nb] < t.sea_level:
				seen[nb] = 1
				q.append(nb)
	return seen

## Cuántas celdas quedan bajo el mar sin salida al mar abierto (con tests: tiene que ser 0).
## El fondo de un lago puede bajar del nivel del mar: esas celdas son lago, no mar.
static func enclosed_sea_cells(t: TerrainData) -> int:
	var open := open_sea(t)
	var lake: PackedFloat32Array = t.layers.get("water_level", PackedFloat32Array())
	var count := 0
	for k in t.heights.size():
		if t.heights[k] < t.sea_level and open[k] == 0:
			if lake.size() == t.heights.size() and lake[k] > t.sea_level + 0.1: continue
			count += 1
	return count

## Los pozos de mar encerrados tierra adentro: donde el tramo de acantilado y el de playa
## se cruzan, el ruido de la costa deja a veces un manchón cavado hasta CLIFF_BASE (o una
## playa hundida) sin salida al mar, y el agua lo llena: un charco rodeado de columnas.
## Cada pozo se busca con un priority-flood local (de la celda más baja a la más alta hasta
## tocar el mar abierto): lo recorrido hasta ahí es el pozo.
##  - Con `inland` (la altura de cada celda si no fuera costa) se DESHACE lo que la costa
##    hundió: cada celda vuelve a su altura de tierra adentro y las que no se hundieron no
##    se tocan. Subir hasta el nivel de desborde aplanaba de más: un charco en una hondonada
##    con salida por una loma de 5,7 m dejaba chata toda la hondonada (60 × 30 m); y quedarse
##    en el desborde dejaba el pozo del acantilado en un cráter con paredes de 10 m.
##  - Sin `inland` (tests), sube hasta el nivel de desborde.
## Solo pozos con agua de mar: los huecos secos de tierra adentro quedan como están.
## Devuelve cuántos rellenó.
static func fill_enclosed_sea(t: TerrainData, inland := PackedFloat32Array()) -> int:
	var n := t.size + 1
	var open := open_sea(t)
	var done := PackedByteArray()
	done.resize(n * n)
	var filled := 0
	for start in n * n:
		if t.heights[start] >= t.sea_level or open[start] == 1 or done[start] == 1: continue
		# Priority-flood desde el fondo del pozo hasta encontrar la salida
		var heap: Array = []          # [altura, celda], montículo mínimo
		var inq := {}
		_heap_push(heap, [t.heights[start], start])
		inq[start] = true
		var popped: PackedInt32Array = []
		var level := -INF
		var spill := INF
		while not heap.is_empty():
			var top: Array = _heap_pop(heap)
			var k: int = top[1]
			level = maxf(level, top[0])
			if open[k] == 1:
				spill = level
				break
			popped.append(k)
			var x := k % n
			var z := k / n
			if x == 0 or z == 0 or x == n - 1 or z == n - 1:
				spill = level
				break
			for nb in [k - 1, k + 1, k - n, k + n]:
				if not inq.has(nb):
					inq[nb] = true
					_heap_push(heap, [t.heights[nb], nb])
		if spill == INF: continue
		var use_inland := inland.size() == t.heights.size()
		var changed := PackedInt32Array()
		for k in popped:
			done[k] = 1
			var target := inland[k] if use_inland else spill
			if t.heights[k] < target:
				t.heights[k] = target
				changed.append(k)
		if use_inland:
			_raise_sunk_walls(t, changed, inland, open)
		filled += 1
	return filled

## Con el fondo de vuelta en la meseta, las paredes del pozo (más bajas que la meseta)
## quedarían como un foso: se suben también las celdas vecinas que la costa hundió (más de
## medio metro bajo su altura de tierra adentro), hasta WALL_GROW celdas del pozo y sin
## tocar el mar abierto.
const WALL_GROW: int = 6
static func _raise_sunk_walls(t: TerrainData, pit: PackedInt32Array, inland: PackedFloat32Array, open: PackedByteArray) -> void:
	var n := t.size + 1
	var depth := {}
	var q := PackedInt32Array()
	for k in pit:
		depth[k] = 0
		q.append(k)
	var head := 0
	while head < q.size():
		var k := q[head]
		head += 1
		var dk: int = depth[k]
		if dk >= WALL_GROW: continue
		var x := k % n
		var z := k / n
		for nb in [k - 1 if x > 0 else -1, k + 1 if x < n - 1 else -1, k - n if z > 0 else -1, k + n if z < n - 1 else -1]:
			if nb < 0 or depth.has(nb) or open[nb] == 1: continue
			if t.heights[nb] >= inland[nb] - 0.5: continue
			depth[nb] = dk + 1
			t.heights[nb] = inland[nb]
			q.append(nb)

static func _heap_push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]: break
		var tmp: Array = h[p]
		h[p] = h[i]
		h[i] = tmp
		i = p

static func _heap_pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty(): return top
	h[0] = last
	var i := 0
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < h.size() and h[l][0] < h[m][0]: m = l
		if r < h.size() and h[r][0] < h[m][0]: m = r
		if m == i: break
		var tmp: Array = h[m]
		h[m] = h[i]
		h[i] = tmp
		i = m
	return top

static func _noise(s: int, type: int, freq: float, octaves: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = type
	nz.frequency = freq
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = octaves
	return nz
