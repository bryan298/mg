class_name ShorePlanner
extends RefCounted
## Los lugares de pesca (paso 11b de docs/ALDEANOS.md): puntos de tierra firme al borde del agua,
## mar o lago, donde una persona se para con la caña mirando al agua. Puro (lee TerrainData),
## con tests: lo usan Harvest (son una cosa más para trabajar, como los árboles y las matas),
## la choza del pescador (su zona) y el BuildTool (la choza va en la costa).
##
## Un lugar: {pos (donde se para, en el suelo), mira (el punto del agua al que mira),
## agua ("mar" o "lago")}. Se busca en la grilla del terreno: un vértice seco, sin mucha
## pendiente ni acantilado, con agua al lado; se lo corre un poco tierra adentro (donde se puede
## caminar), mira al primer punto con agua honda de verdad (SHORE_DEPTH) hasta donde llega la
## línea (un charco no da peces) y se deja uno cada `spacing` metros.

const SHORE_DEPTH: float = 0.35    ## el agua tiene que tener esta hondura: un charco no da peces
const MAX_SLOPE: float = 22.0      ## en una barranca no se para nadie a pescar
const STAND_BACK: float = 0.9      ## cuánto tierra adentro se para (al borde exacto la malla de caminar no llega)
const LOOK_OUT: float = 6.0        ## hasta dónde llega la línea: el agua honda a la que mira (en una playa suave está más lejos)

## Los lugares de pesca de toda la isla, uno cada `spacing` metros como mínimo.
static func fishing_spots(t: TerrainData, spacing: float = 5.0) -> Array:
	var out: Array = []
	if t == null or t.size <= 0: return out
	var grid := {}   # celda de `spacing` → [índices en out], para dejar uno cada tanto
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
		Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071), Vector2(0.7071, -0.7071), Vector2(-0.7071, -0.7071)]
	# Un filtro barato primero, sobre las alturas de la grilla: un vértice seco con agua a uno o dos
	# vértices. Las cuentas caras (interpoladas) son solo para esos (recorrerlas en toda la isla
	# tardaba 1,5 s al armar el mundo).
	var H := t.heights
	var WL: PackedFloat32Array = t.layers.get("water_level", PackedFloat32Array())
	var has_wl := WL.size() == H.size()
	var n := t.size + 1
	var near := [1, -1, n, -n, n + 1, n - 1, -n + 1, -n - 1, 2, -2, 2 * n, -2 * n]
	for iz in range(2, t.size - 1):
		for ix in range(2, t.size - 1):
			var i := iz * n + ix
			if H[i] < (WL[i] if has_wl else t.sea_level): continue   # agua
			var shore := false
			for o in near:
				if H[i + o] < (WL[i + o] if has_wl else t.sea_level):
					shore = true
					break
			if not shore: continue
			var x := ix * t.cell
			var z := iz * t.cell
			if t.is_water(x, z): continue
			if t.slope_deg(x, z) > MAX_SLOPE or t.layer_at("cliff", x, z) > 0.3: continue
			var sea := Vector2.ZERO
			var wet := 0
			for d in dirs:
				var q: Vector2 = Vector2(x, z) + d * t.cell * 1.25
				if t.is_water(q.x, q.y):   # la orilla: agua al lado, de cualquier hondura (la honda se busca al tirar la línea)
					sea += d
					wet += 1
			if wet == 0 or sea.length() < 0.2: continue
			var out_dir := sea.normalized()
			var stand := Vector2(x, z) - out_dir * STAND_BACK
			if t.is_water(stand.x, stand.y): continue
			var key := Vector2i(floori(stand.x / spacing), floori(stand.y / spacing))
			if _near(grid, out, key, stand, spacing): continue
			# El punto al que mira: el primero con agua de verdad en esa dirección (a una distancia
			# fija podía caer en tierra, en una esquina)
			var look := Vector2.INF
			var d := 2.0   # la línea cae lejos de los pies: al menos a 2 m de la orilla (casi 3 de donde se para)
			while d <= LOOK_OUT:
				var q: Vector2 = Vector2(x, z) + out_dir * d
				if t.water_level_at(q.x, q.y) - t.get_height(q.x, q.y) >= SHORE_DEPTH:
					look = q
					break
				d += 0.5
			if look == Vector2.INF: continue
			var spot := {"pos": Vector3(stand.x, t.ground_height(stand.x, stand.y), stand.y),
				"mira": Vector3(look.x, t.water_level_at(look.x, look.y), look.y),
				"agua": "lago" if t.is_lake(look.x, look.y) else "mar"}
			if not grid.has(key): grid[key] = []
			grid[key].append(out.size())
			out.append(spot)
	return out

## ¿Hay otro lugar a menos de `spacing` (en la celda o las vecinas)?
static func _near(grid: Dictionary, out: Array, key: Vector2i, p: Vector2, spacing: float) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for i in grid.get(key + Vector2i(dx, dz), []):
				var q: Vector3 = out[i].pos
				if Vector2(q.x, q.z).distance_to(p) < spacing: return true
	return false

## ¿Se puede poner una salina en `pos`? (paso 11d, puro) "" si se puede; si no, por qué. Los
## estanques se llenan con agua de MAR (un lago no sirve), así que la salina va a menos de
## SALT_SEA_REACH m del mar, más allá de su planta (`radius`), y casi al nivel del agua.
static func salt_site(t: TerrainData, pos: Vector3, radius: float) -> String:
	var sea_level := INF
	var lake := false
	for ring: float in [radius + 1.0, radius + 2.5, radius + 4.0, radius + PeopleBalance.SALT_SEA_REACH]:
		for k in 16:
			var a := TAU * k / 16.0
			var q: Vector3 = pos + Vector3(cos(a), 0.0, sin(a)) * ring
			if not t.is_water(q.x, q.z): continue
			if t.is_lake(q.x, q.z):
				lake = true
				continue
			sea_level = minf(sea_level, t.water_level_at(q.x, q.z))
		if sea_level != INF: break
	if sea_level == INF: return "es un lago: la sal sale del agua de mar" if lake else "lejos del mar: va en la orilla del mar"
	if t.ground_height(pos.x, pos.z) - sea_level > PeopleBalance.SALT_MAX_ABOVE: return "muy alto: los estanques van casi al nivel del mar"
	return ""

## Hacia dónde está el mar desde `pos` (puro, normalizado; ZERO si no hay mar a SALT_SEA_REACH m
## de la planta): el promedio de las direcciones con agua de mar en el primer anillo que la tiene.
static func sea_dir(t: TerrainData, pos: Vector3, radius: float) -> Vector3:
	for ring: float in [radius + 1.0, radius + 2.5, radius + 4.0, radius + PeopleBalance.SALT_SEA_REACH]:
		var sum := Vector3.ZERO
		for k in 16:
			var a := TAU * k / 16.0
			var d := Vector3(cos(a), 0.0, sin(a))
			var q: Vector3 = pos + d * ring
			if t.is_water(q.x, q.z) and not t.is_lake(q.x, q.z): sum += d
		if sum.length() > 0.01: return sum.normalized()
	return Vector3.ZERO
