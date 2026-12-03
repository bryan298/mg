class_name NavWalkers
extends Node3D
## El agente de prueba de la navegación (el que pedía el módulo 6) y el banco de la regla del
## tiempo (docs/ARQUITECTURA.md, "El tiempo"). N caminantes que:
##   - no usan física: avanzan por el camino de la malla gastando distancia (PathWalk), con la
##     altura del terreno;
##   - avanzan con el tiempo de juego (el delta de _process), partido en pasos (SimStep.split);
##   - si están "lejos" (lod_every > 1) piensan cada tantos cuadros, con todo el tiempo juntado;
##   - piden sus caminos con presupuesto por cuadro (PathQueue);
##   - se recorren en UN bucle y se dibujan con UN MultiMesh.
## Así va a funcionar la gente (módulo 7): esto es la base probada. Solo lo arman las sondas;
## no tiene estado de partida (no va al guardado).

const SPEED: float = 1.4             ## m/s al paso
const PATH_BUDGET_US: int = 2000     ## tiempo por cuadro para calcular caminos (2 ms)
const HEIGHT: float = 1.75

class Walker extends RefCounted:
	var id: int = 0
	var walk: PathWalk = null
	var lod: SimStep.Lod = null
	var rng := RandomNumberGenerator.new()

var terrain: TerrainData = null
var map := RID()
var nav: NavBuilder = null           ## si está, los caminos por teselas (find_path)
var walkers: Array = []
var queue := PathQueue.new()
var lod_every: int = 1               ## 1 = todos piensan cada cuadro
var wander: bool = true              ## al llegar, pide otro destino
var time_limit: float = -1.0         ## con ≥ 0, no avanza más que ese tiempo de juego
var origin := Vector3.ZERO
var radius: float = 150.0
var frame: int = 0
var game_time: float = 0.0
## Para las sondas: caminos pedidos y atendidos, su costo, llegadas y puntos mojados.
var stats := {"paths": 0, "path_us": 0, "arrivals": 0, "wet": 0, "samples": 0, "step_us": 0, "steps": 0, "step_us_max": 0}
var _mm: MultiMeshInstance3D = null

## Arma `count` caminantes alrededor de `p_origin`. Con `instant`, los primeros caminos se
## calculan ya (sin la fila): para comparar corridas exactamente iguales.
func setup(p_terrain: TerrainData, p_map: RID, count: int, seed: int, p_origin: Vector3, p_radius: float, instant: bool = false) -> void:
	terrain = p_terrain
	map = p_map
	origin = p_origin
	radius = p_radius
	for i in count:
		var w := Walker.new()
		w.id = i
		w.rng.seed = seed * 1000 + i
		w.lod = SimStep.Lod.new(i)
		var a := w.rng.randf() * TAU
		var start := NavigationServer3D.map_get_closest_point(map, origin + Vector3(cos(a), 0.0, sin(a)) * w.rng.randf_range(4.0, 30.0))
		w.walk = PathWalk.new(PackedVector3Array([start]))
		walkers.append(w)
		if instant: _give_path(w, _query(start, _destination(w)))
		else: queue.request(i, start, _destination(w), frame)
	_build_mesh(count)

func _process(delta: float) -> void:
	step(delta)

## Avanza `delta` segundos de juego.
func step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	if time_limit >= 0.0: delta = minf(delta, maxf(time_limit - game_time, 0.0))
	frame += 1
	game_time += delta
	for r in queue.process(PATH_BUDGET_US, _query, frame):
		_give_path(walkers[r[0]], r[1])
	for w in walkers:
		_advance(w, w.lod.take(delta, frame, lod_every))
	_draw()
	var us := Time.get_ticks_usec() - t0
	stats.step_us += us
	stats.steps += 1
	stats.step_us_max = maxi(stats.step_us_max, us)

## Gasta el tiempo juntado que les quedó a los que piensan cada tantos cuadros.
func flush() -> void:
	for w in walkers:
		_advance(w, w.lod.acc)
		w.lod.acc = 0.0
	_draw()

func _advance(w: Walker, dt: float) -> void:
	if dt <= 0.0 or w.walk == null: return
	for s in SimStep.split(dt):
		if w.walk.done(): break
		w.walk.advance(SPEED * s)
		if w.walk.done():
			stats.arrivals += 1
			if wander: queue.request(w.id, w.walk.position, _destination(w), frame)
	stats.samples += 1
	if terrain.is_water(w.walk.position.x, w.walk.position.z): stats.wet += 1

func _destination(w: Walker) -> Vector3:
	var a := w.rng.randf() * TAU
	var r := sqrt(w.rng.randf()) * radius
	return origin + Vector3(cos(a), 0.0, sin(a)) * r

func _query(from: Vector3, to: Vector3) -> PackedVector3Array:
	var t0 := Time.get_ticks_usec()
	var p := nav.find_path(from, to) if nav else NavigationServer3D.map_get_path(map, from, NavigationServer3D.map_get_closest_point(map, to), true)
	stats.path_us += Time.get_ticks_usec() - t0
	stats.paths += 1
	return p

func _give_path(w: Walker, path: PackedVector3Array) -> void:
	if path.size() < 2: path = PackedVector3Array([w.walk.position])
	else: path[0] = w.walk.position
	w.walk = PathWalk.new(path)

## Dónde está cada uno (la altura, la del terreno).
func positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for w in walkers:
		var p: Vector3 = w.walk.position
		out.append(Vector3(p.x, terrain.ground_height(p.x, p.z), p.z))
	return out

func _build_mesh(count: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = HEIGHT
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.55, 0.2)
	cap.material = mat
	mm.mesh = cap
	mm.instance_count = count
	_mm = MultiMeshInstance3D.new()
	_mm.multimesh = mm
	add_child(_mm)
	_draw()

func _draw() -> void:
	if _mm == null: return
	var ps := positions()
	for i in ps.size():
		_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, ps[i] + Vector3.UP * HEIGHT * 0.5))
