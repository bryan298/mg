class_name WildlifeRun
extends Node
## Cómo anda la fauna (paso 12a; docs/ALDEANOS.md 5.21; los datos, en Wildlife; el dibujo, en
## WildlifeView). Hoy, el ciervo:
##   - pasta y camina dentro de su manchón (de día más, de noche casi quieto);
##   - cuando alguien se acerca a ALERTA m levanta la cabeza y lo mira (tieso);
##   - si se acerca a HUYE m, o lo sigue apurando, sale corriendo para el otro lado, y la manada con él
##     (el que ve correr a uno de los suyos cerca, corre también);
##   - lejos del susto, mira un rato y vuelve despacio a su manchón.
## Camina por la malla de caminos (su propia fila de pedidos con presupuesto, como la gente), con el
## cuerpo para donde va, arrancando, frenando y doblando de a poco, y las patas en el suelo que se ve.
##
## El tiempo (regla 11): todo avanza con el delta del cuadro, en sub-pasos (SimStep.split) y pensando
## cada THINK_S segundos de juego: a velocidad 30 no se saltea la alerta. Lejos de la cámara y de la
## gente, piensa cada LOD_EVERY cuadros con todo el tiempo juntado (SimStep.Lod).

const THINK_S: float = 0.4       ## s de juego entre una mirada alrededor y la siguiente
const PATH_BUDGET_US: int = 1500 ## µs por cuadro para buscar caminos
const LOOK_M: float = 1.2        ## mira tanto adelante por su camino (dobla en curva)
const ARRIVE_M: float = 0.4      ## a tanto del destino, llegó
const TURN_MAX: float = 3.2      ## rad/s: lo más rápido que gira caminando (corriendo, la mitad)
const ACCEL: float = 3.0         ## m/s² al arrancar
const DECEL: float = 4.0         ## y al frenar
const PANIC_M: float = 28.0      ## el que ve correr a uno de los suyos a menos de esto, corre también
const ALERT_MAX: float = 9.0     ## s de alerta con alguien que se sigue acercando: se aleja caminando
const CALM_S: float = 5.0        ## s que mira después de correr, antes de volver a pastar
const WANDER_MIN: float = 3.0    ## m de cada paseo dentro del manchón
const WANDER_MAX: float = 10.0
const GRAZE := Vector2(14.0, 40.0)   ## s que pasta entre un paseo y otro (de día)
const REST := Vector2(40.0, 120.0)   ## y de noche (casi quieto)
const HOME_PULL: float = 1.6     ## más allá de radio × esto, los paseos lo llevan de vuelta a su manchón
const LOD_NEAR: float = 90.0     ## m a la cámara o a una persona: piensa cada cuadro
const LOD_EVERY: int = 4

var wildlife: Wildlife = null
var terrain: TerrainData = null
var people_sim: PeopleSim = null
var camera: Camera3D = null
var queue := PathQueue.new()
var barriers: Array = []          ## [[a, b], …]: los muros y portones terminados (7-dic, Walls): ningún animal los cruza
var _bodies := {}                ## id → {yaw, v, w, estado, t, dest, pts, s, mira: id de la persona, think, lod, rng, de: Vector3 (de dónde huye)}
var _frame := 0
var stats := {"alertas": 0, "huidas": 0, "caminos": 0, "ataques": 0, "mordidas": 0, "lobos_muertos": 0, "grunidos": 0, "cargas": 0, "colmillazos": 0, "jabalies_muertos": 0}

## El lobo (12c; docs/ALDEANOS.md 5.21, Fight): de día echado junto a su guarida; al atardecer y de noche
## recorre su territorio. Al que entra lo ve (más lejos de noche), lo ACECHA despacio (da tiempo a correr
## a una casa) y, de cerca, la manada se le tira encima: muerde cada Fight.BITE_S. Lo suelta si se mete en
## una casa, si sale de su territorio más SUELTA m, o si cae (gana y se vuelve). Herido, huye a la guarida.
const ATTACK_FROM: float = 9.0   ## al acecho hasta acá; desde acá corre y muerde
const PACK_M: float = 50.0       ## los de la manada a menos de esto se suman
const DUSK: float = 19.0         ## desde esta hora recorre su territorio (y hasta DAWN_W). La gente decide el rescate y el entierro con esta misma hora (Decider.wolves_out; fase 6 de Gemini, 8-dic: el rescate usaba las 20 del reloj; no se corrió la de los lobos para no facilitar el juego)
const DAWN_W: float = 6.0

## ¿Los lobos recorren su territorio a esta hora? (puro: la misma hora para ellos y para la gente)
static func roams(hour: float) -> bool:
	return hour >= DUSK or hour < DAWN_W
const LAIR_M: float = 7.0        ## de día anda a menos de esto de la guarida
const WAKE_S: float = 1.6        ## el echado tarda tanto en levantarse antes de ir (le da ventaja al que corre)
const WOLF_HEAL: float = 0.004   ## de vida por s de juego (descansando, se repone en unos días de juego)
const SPEED_OF := {"camina": "camina", "ronda": "camina", "huye": "corre", "ataca": "corre", "acecha": "acecha", "vuelve": "trota", "carga": "corre"}
const MOVING := ["camina", "huye", "ronda", "ataca", "acecha", "vuelve", "carga"]
const FACING := ["alerta", "ataca", "acecha", "grune", "carga"]   ## quieto, se da vuelta para mirar a su persona
signal bit(wolf: int, person: int, damage: float)   ## la mordida o el colmillazo (para el dibujo: la animación de atacar)

func setup(p_wild: Wildlife, t: TerrainData, p_sim: PeopleSim) -> void:
	wildlife = p_wild
	terrain = t
	people_sim = p_sim
	wildlife.removed.connect(_on_removed)

func _on_removed(id: int) -> void:
	_bodies.erase(id)
	queue.cancel(id)

func _nav_ready() -> bool:
	if people_sim == null or not people_sim.running: return false
	return people_sim.nav == null or people_sim.nav.idle()

## El estado de un animal para el dibujo: "pasta", "quieto", "camina", "alerta", "huye"; el lobo además
## "echado", "ronda", "acecha", "ataca", "vuelve".
func state(id: int) -> String: return String(_body(id).estado)
func speed(id: int) -> float: return float(_body(id).v)
func turn_rate(id: int) -> float: return float(_body(id).w)
func yaw(id: int) -> float: return float(_body(id).yaw)

func _body(id: int) -> Dictionary:
	if not _bodies.has(id):
		var a: Dictionary = wildlife.animals.get(id, {})
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([wildlife.seed, id, "cuerpo"])
		_bodies[id] = {"yaw": float(a.get("yaw", 0.0)), "v": 0.0, "w": 0.0, "estado": {"lobo": "echado", "jabali": "hoza"}.get(String(a.get("especie", "")), "pasta"), "t": 0.0,
			"wait": rng.randf_range(GRAZE.x, GRAZE.y) * 0.5, "dest": Vector3.INF, "pts": PackedVector3Array(), "s": 0.0,
			"mira": -1, "think": rng.randf() * THINK_S, "lod": SimStep.Lod.new(id), "rng": rng, "de": Vector3.INF}
	return _bodies[id]

func _process(delta: float) -> void:
	if wildlife == null or not _nav_ready(): return
	tick(delta)

var _folks_grid := {}              ## Vector2i(x/LOD_NEAR, z/LOD_NEAR) → [Person, …]: LOD de animales en O(1) (fase 10 de Gemini)
var _folks_grid_list: Array = []

## Un cuadro de `delta` segundos de juego (las pruebas lo llaman directo).
func tick(delta: float) -> void:
	_frame += 1
	wildlife.new_day(Clock.day)
	for r in queue.process(PATH_BUDGET_US, people_sim.query, _frame, 8):
		_give_path(int(r[0]), r[1])
	var cam := camera.global_position if camera else Vector3.INF
	var folks := _folks()
	_build_folks_grid(folks)
	for id in wildlife.animals.keys():
		var a: Dictionary = wildlife.animals[id]
		var b := _body(id)
		var near := _near(a.pos, cam, folks)
		var dt: float = b.lod.take(delta, _frame, 1 if near else LOD_EVERY)
		for s in SimStep.split(dt):
			_step(a, b, s, folks)

func _build_folks_grid(folks: Array) -> void:
	_folks_grid.clear()
	_folks_grid_list = folks
	for p in folks:
		var cell := Vector2i(int(floor(p.position.x / LOD_NEAR)), int(floor(p.position.z / LOD_NEAR)))
		if not _folks_grid.has(cell): _folks_grid[cell] = []
		(_folks_grid[cell] as Array).append(p)

## La gente que el animal puede ver: afuera (no adentro de una casa) y que no sea un bebé.
func _folks() -> Array:
	var out: Array = []
	var day := float(Clock.day) + Clock.hour / 24.0
	for p in people_sim.people.all():
		if p.out_of_reach() or Families.is_baby(p, day): continue
		out.append(p)
	return out

func _near(pos: Vector3, cam: Vector3, folks: Array) -> bool:
	var cam_r := LOD_NEAR * 1.5
	if cam != Vector3.INF and Vector2(cam.x - pos.x, cam.z - pos.z).length_squared() < cam_r * cam_r: return true
	var r2 := LOD_NEAR * LOD_NEAR
	if _folks_grid_list == folks and not _folks_grid.is_empty():
		var cx := int(floor(pos.x / LOD_NEAR))
		var cz := int(floor(pos.z / LOD_NEAR))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var cell := Vector2i(cx + dx, cz + dz)
				if not _folks_grid.has(cell): continue
				for p in _folks_grid[cell]:
					var ddx := absf(p.position.x - pos.x)
					var ddz := absf(p.position.z - pos.z)
					if ddx < LOD_NEAR and ddz < LOD_NEAR and ddx * ddx + ddz * ddz < r2: return true
		return false
	for p in folks:
		var ddx := absf(p.position.x - pos.x)
		var ddz := absf(p.position.z - pos.z)
		if ddx < LOD_NEAR and ddz < LOD_NEAR and ddx * ddx + ddz * ddz < r2: return true
	return false

## Un sub-paso de un animal: mira alrededor cada THINK_S y se mueve.
func _step(a: Dictionary, b: Dictionary, dt: float, folks: Array) -> void:
	b.t = float(b.t) + dt
	b.think = float(b.think) - dt
	if float(b.think) <= 0.0:
		b.think = float(b.think) + THINK_S
		match String(a.especie):
			"lobo": _think_wolf(a, b, folks)
			"jabali": _think_boar(a, b, folks)
			_: _think(a, b, folks)
	if not wildlife.animals.has(int(a.id)): return   # murió en esta vuelta
	match String(a.especie):
		"lobo": _bite_step(a, b, dt)
		"jabali": _tusk_step(a, b, dt)
	_move(a, b, dt)

## Lo que decide (cada THINK_S): según quién tiene cerca y qué estaba haciendo.
func _think(a: Dictionary, b: Dictionary, folks: Array) -> void:
	var sp: Dictionary = Wildlife.SPECIES[a.especie]
	var who := nearest(a.pos, folks, true)   # el caído no espanta (fase 2 de Gemini, 8-dic)
	var d: float = who[1]
	var p: Person = who[0]
	var est := String(b.estado)
	if est == "huye":
		if b.pts.is_empty() or float(b.s) >= OxenRun.trail_length(b.pts) - ARRIVE_M:
			_enter(b, "alerta")   # llegó lejos: mira un rato
			b.wait = CALM_S
		return
	if p != null and d < float(sp.huye) * reach(p):
		_flee(a, b, p.position)
		return
	var wolf := _wolf_near(a.pos, float(sp.alerta))   # un lobo cerca (12c): huye de él también
	if wolf != Vector3.INF:
		_flee(a, b, wolf)
		return
	if _panic(a, b): return
	if p != null and d < float(sp.alerta) * reach(p):
		if est == "camina" and bool(b.get("aleja", false)) and not b.pts.is_empty(): return   # ya se está alejando
		if est != "alerta":
			_enter(b, "alerta")
			stats.alertas += 1
			b.mira = p.id
			b.wait = 0.0
		# Alguien que se sigue acercando un buen rato: se aleja caminando para el otro lado
		if float(b.t) > ALERT_MAX:
			_walk_to(a, b, _away(a.pos, p.position, float(sp.alerta) * 0.6, b.rng), "camina")
			b.aleja = true
		return
	match est:
		"alerta":
			if float(b.t) >= float(b.wait): _enter(b, "pasta"); b.wait = _graze_time(b)
		"pasta", "quieto":
			if float(b.t) >= float(b.wait): _walk_to(a, b, _wander(a, b), "camina")
		"camina":
			if b.pts.is_empty() and b.dest == Vector3.INF: _enter(b, "pasta"); b.wait = _graze_time(b)

## El lobo más cerca a menos de `r` m (que no esté echado: el que duerme no espanta), o INF.
func _wolf_near(pos: Vector3, r: float) -> Vector3:
	for id in wildlife.animals:
		var o: Dictionary = wildlife.animals[id]
		if String(o.especie) != "lobo": continue
		if Vector2(o.pos.x - pos.x, o.pos.z - pos.z).length() < r and String(_body(id).estado) != "echado": return o.pos
	return Vector3.INF

## Cuánto alcanza la vista del animal con esa persona (puro): 1 normal; el cazador que acecha agachado
## se deja ver mucho menos (12b).
static func reach(p: Person) -> float:
	var st: Dictionary = p.current_step()
	return 0.45 if String(st.get("anim", "")) == "acechar" or String(st.get("k", "")) == "cazar" else 1.0

## La persona más cerca de `pos` (pura): [persona o null, distancia].
static func nearest(pos: Vector3, folks: Array, skip_fallen: bool = false) -> Array:
	var best: Person = null
	var best_d := INF
	for p in folks:
		if skip_fallen and p.fallen >= 0.0: continue
		var d := Vector2(p.position.x - pos.x, p.position.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = p
	return [best, best_d]

## Uno de los suyos sale corriendo cerca: corre también, para el mismo lado.
func _panic(a: Dictionary, b: Dictionary) -> bool:
	for id in wildlife.animals:
		if id == a.id: continue
		var o: Dictionary = wildlife.animals[id]
		if int(o.lugar) != int(a.lugar): continue
		var ob: Dictionary = _bodies.get(id, {})
		if ob.is_empty() or String(ob.estado) != "huye" or float(ob.t) > 3.0 or ob.de == Vector3.INF: continue
		if Vector2(o.pos.x - a.pos.x, o.pos.z - a.pos.z).length() < PANIC_M:
			_flee(a, b, ob.de)
			return true
	return false

## La caza (12b): una flecha que pasa cerca espanta a la presa (y, con ella, a su manada).
func scare(id: int, from: Vector3) -> void:
	if not wildlife.animals.has(id): return
	_flee(wildlife.animals[id], _body(id), from)

## Cae uno: la manada que estaba cerca sale corriendo, lejos de `from`.
func scare_place(i: int, from: Vector3) -> void:
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		if int(a.lugar) == i and Vector2(a.pos.x - from.x, a.pos.z - from.z).length() < PANIC_M * 2.0: _flee(a, _body(id), from)

## Sale corriendo, lejos de `from`.
func _flee(a: Dictionary, b: Dictionary, from: Vector3) -> void:
	var sp: Dictionary = Wildlife.SPECIES[a.especie]
	if String(b.estado) != "huye": stats.huidas += 1
	b.de = from
	_walk_to(a, b, _away(a.pos, from, float(sp.lejos), b.rng), "huye")

## Un punto a `dist` m de `pos`, para el otro lado de `from`, donde se pueda andar (prueba girando de a
## poco si ese lado es agua o barranca).
func _away(pos: Vector3, from: Vector3, dist: float, rng: RandomNumberGenerator) -> Vector3:
	var dir := Vector2(pos.x - from.x, pos.z - from.z)
	if dir.length() < 0.01: dir = Vector2(1, 0).rotated(rng.randf() * TAU)
	dir = dir.normalized().rotated(rng.randf_range(-0.35, 0.35))
	for k in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var q := dir.rotated(k) * dist
		var x: float = pos.x + q.x
		var z: float = pos.z + q.y
		if WildlifePlanner.ground_ok(terrain, x, z): return Vector3(x, terrain.ground_height(x, z), z)
	return pos

## Un paseo dentro del manchón (si se alejó mucho, de vuelta hacia el medio).
func _wander(a: Dictionary, b: Dictionary) -> Vector3:
	var pl: Dictionary = wildlife.places[int(a.lugar)]
	var c: Vector3 = pl.centro
	var rng: RandomNumberGenerator = b.rng
	var off := Vector2(a.pos.x - c.x, a.pos.z - c.z)
	for tries in 6:
		var q: Vector2
		if off.length() > float(pl.radio) * HOME_PULL:
			q = Vector2(a.pos.x, a.pos.z) + (-off).normalized() * minf(off.length() - float(pl.radio) * 0.5, 25.0)
		else:
			q = Vector2(a.pos.x, a.pos.z) + Vector2(1, 0).rotated(rng.randf() * TAU) * rng.randf_range(WANDER_MIN, WANDER_MAX)
			if Vector2(q.x - c.x, q.y - c.z).length() > float(pl.radio): q = Vector2(c.x, c.z) + (q - Vector2(c.x, c.z)).normalized() * float(pl.radio) * rng.randf()
		if WildlifePlanner.ground_ok(terrain, q.x, q.y): return Vector3(q.x, terrain.ground_height(q.x, q.y), q.y)
	return Vector3.INF

func _graze_time(b: Dictionary) -> float:
	var r: Vector2 = REST if Clock.is_night_hour(Clock.hour) else GRAZE
	return (b.rng as RandomNumberGenerator).randf_range(r.x, r.y)

func _enter(b: Dictionary, est: String) -> void:
	b.estado = est
	b.t = 0.0

## Camina (o corre) hasta `to`: pide el camino y, mientras llega, va derecho.
func _walk_to(a: Dictionary, b: Dictionary, to: Vector3, est: String) -> void:
	if to == Vector3.INF:
		_enter(b, "hoza" if String(a.especie) == "jabali" else "pasta")
		b.wait = _graze_time(b)
		return
	_enter(b, est)
	b.aleja = false
	b.dest = to
	b.pts = PackedVector3Array([a.pos, to])
	b.s = 0.0
	queue.request(int(a.id), a.pos, to, _frame)
	stats.caminos += 1

func _give_path(id: int, path: PackedVector3Array) -> void:
	if not _bodies.has(id) or not wildlife.animals.has(id): return
	var b: Dictionary = _bodies[id]
	if b.dest == Vector3.INF: return
	var a: Dictionary = wildlife.animals[id]
	if path.size() < 2: path = PackedVector3Array([a.pos, b.dest])
	path[0] = a.pos
	if not barriers.is_empty(): path = Walls.clip_path(path, barriers)   # hasta el muro o el portón, no más (7-dic)
	b.pts = path
	b.s = 0.0

## Un sub-paso del cuerpo: por su camino, con el cuerpo para donde va; sin camino, frena.
func _move(a: Dictionary, b: Dictionary, dt: float) -> void:
	var sp: Dictionary = Wildlife.SPECIES[a.especie]
	var est := String(b.estado)
	var moving: bool = est in MOVING and not b.pts.is_empty()
	var want := 0.0
	if moving:
		var total := OxenRun.trail_length(b.pts)
		var left := total - float(b.s)
		if left <= ARRIVE_M:
			b.pts = PackedVector3Array()
			b.dest = Vector3.INF
			moving = false
		else:
			var top: float = float(sp.get(String(SPEED_OF.get(est, "camina")), sp.camina))
			want = minf(top, sqrt(2.0 * DECEL * left))   # llega frenando
			var carrot := OxenRun.point_at(b.pts, float(b.s) + LOOK_M)
			var to := Vector2(carrot.x - a.pos.x, carrot.z - a.pos.z)
			if to.length() > 0.1:
				var tw := turn(float(b.yaw), atan2(to.x, to.y), TURN_MAX * (0.6 if est in ["huye", "ataca", "carga"] else 1.0), dt)
				b.w = (wrapf(tw - float(b.yaw), -PI, PI)) / maxf(dt, 0.0001)
				b.yaw = tw
				want *= clampf(cos(wrapf(atan2(to.x, to.y) - tw, -PI, PI)), 0.15, 1.0)   # con mucho para girar, gira casi en el lugar
	if not moving:
		b.w = 0.0
		var p: Person = people_sim.people.get_person(int(b.mira)) if String(b.estado) in FACING else null
		if p != null:   # alerta: se da vuelta para mirarlo
			var to := Vector2(p.position.x - a.pos.x, p.position.z - a.pos.z)
			var tw := turn(float(b.yaw), atan2(to.x, to.y), TURN_MAX * 0.5, dt)
			b.w = (wrapf(tw - float(b.yaw), -PI, PI)) / maxf(dt, 0.0001)
			b.yaw = tw
	var v := float(b.v)
	v = move_toward(v, want, (ACCEL if want > v else DECEL) * dt)
	b.v = v
	if v > 0.0:
		var np: Vector3 = a.pos + Vector3(sin(float(b.yaw)), 0.0, cos(float(b.yaw))) * v * dt
		if not barriers.is_empty() and Walls.blocks_step(a.pos, np, barriers):   # un muro o un portón (7-dic): ahí se planta. Lo que
			b.v = 0.0                                                            # iba derecho (perseguir, el camino de mientras) también
			b.pts = PackedVector3Array()
			stats["muros"] = int(stats.get("muros", 0)) + 1
			if b.dest != Vector3.INF and int(b.get("repide", 0)) <= _frame:   # que la malla le diga hasta dónde llega (vuelve cortado: Walls.clip_path)
				b.repide = _frame + 20
				queue.request(int(a.id), a.pos, b.dest, _frame)
			elif not String(b.estado) in ["ataca", "carga", "acecha"]:   # chocó otra vez enseguida: llegó hasta ahí (el revisor: con el destino puesto y sin camino, el ciervo quedaba quieto para siempre)
				b.dest = Vector3.INF
		else:
			a.pos = Vector3(np.x, terrain.ground_height(np.x, np.z), np.z)
			if moving: b.s = maxf(float(b.s), OxenRun.project(b.pts, a.pos, float(b.s) - 0.2, float(b.s) + LOOK_M + 0.8))
	elif not b.get("apoyado", false):   # recién nacido o cargado: al suelo que se ve (Wildlife no conoce el terreno)
		a.pos = Vector3(a.pos.x, terrain.ground_height(a.pos.x, a.pos.z), a.pos.z)
		b.apoyado = true
	a.yaw = float(b.yaw)

## El rumbo `yaw` girado hacia `target` a lo sumo `rate` rad/s durante `dt` (pura).
static func turn(yaw: float, target: float, rate: float, dt: float) -> float:
	var diff := wrapf(target - yaw, -PI, PI)
	return wrapf(yaw + clampf(diff, -rate * dt, rate * dt), -PI, PI)


# ── El lobo (12c) ──────────────────────────────────────────────────────────

func _think_wolf(a: Dictionary, b: Dictionary, folks: Array) -> void:
	var sp: Dictionary = Wildlife.SPECIES.lobo
	var pl: Dictionary = wildlife.place(int(a.lugar))
	if pl.is_empty(): return
	var den: Vector3 = pl.centro
	var terr := float(pl.radio)
	var est := String(b.estado)
	var night := Clock.hour >= DUSK or Clock.hour < DAWN_W
	if float(a.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE and est in ["acecha", "ataca", "ronda"]:
		_walk_to(a, b, _lair_spot(den, b.rng), "huye")   # herido: a la guarida (y ahí se echa a reponerse: el revisor, se levantaba cada 0,4 s)
		return
	if float(a.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE and est in ["echado", "quieto"]:
		if float(b.t) >= float(b.wait):
			# Lejos de la guarida (al cargar, el que huía se echaba donde lo agarró el guardado: fase 4 de Gemini, 8-dic):
			# vuelve. Cada `wait` y no cada pensamiento: si un muro no lo deja llegar, se echa un rato antes de probar
			if _flat(a.pos, den) > LAIR_M * 2.0: _walk_to(a, b, _lair_spot(den, b.rng), "huye")
			elif est == "quieto": _enter(b, "echado")
		return   # herido, descansa junto a la guarida: ni ronda ni ataca hasta reponerse
	match est:
		"huye":
			if b.pts.is_empty():
				_enter(b, "echado")
				b.wait = 120.0
			return
		"acecha", "ataca":
			var p: Person = people_sim.people.get_person(int(b.mira))
			if p == null or p.out_of_reach() or p.fallen >= 0.0 or _wolf_lets_go(a, p):
				_walk_to(a, b, _lair_spot(den, b.rng), "vuelve")   # lo suelta: se metió en una casa, salió de su territorio o cayó
				return
			if float(b.get("despierta", 0.0)) > 0.0:   # se está levantando (el tiempo lo descuenta _bite_step)
				b.pts = PackedVector3Array()
				b.mira = p.id
				return
			var d := _flat(p.position, a.pos)
			if est == "acecha" and d <= ATTACK_FROM:
				_enter(b, "ataca")
				b.mira = p.id
				_pack(a, p, "ataca")
			b.dest = p.position
			if d <= Fight.REACH * 0.8:
				b.pts = PackedVector3Array()
			elif _clear_line(a.pos, p.position):
				b.pts = PackedVector3Array([a.pos, p.position])
				b.s = 0.0
			elif int(b.get("repide", 0)) <= _frame:   # por la malla (el revisor: en línea recta cruzaba el agua y las casas)
				b.repide = _frame + 20
				queue.request(int(a.id), a.pos, p.position, _frame)
			return
		"vuelve":
			if b.pts.is_empty():
				_enter(b, "echado" if not night else "quieto")
				b.wait = b.rng.randf_range(20.0, 60.0)
			return
	# Echado, quieto o recorriendo: ¿alguien en su territorio?
	var see: float = float(sp.ve_noche) if night else float(sp.ve_dia)
	for p in folks:
		if p.fallen >= 0.0 or p.out_of_reach() or people_sim.people.get_person(p.id) == null: continue   # el que murió o se metió a cubierto en este mismo cuadro (el revisor; fase 2 de Gemini, 8-dic)
		if _flat(p.position, a.pos) < see and _flat(p.position, den) <= terr + Wildlife.WOLF_WATCH_M:
			_pack(a, p, "acecha")
			return
	if night:
		if est != "ronda" or b.pts.is_empty(): _walk_to(a, b, _patrol_spot(den, terr, b.rng), "ronda")
	elif est == "ronda" or _flat(a.pos, den) > LAIR_M * 2.0:
		_walk_to(a, b, _lair_spot(den, b.rng), "vuelve")
	elif float(b.t) >= float(b.wait):
		if est == "echado":
			_enter(b, "quieto")
			b.wait = b.rng.randf_range(8.0, 25.0)
		else:
			_enter(b, "echado")
			b.wait = b.rng.randf_range(60.0, 180.0)

## La manada (los de la misma guarida, cerca) se suma: acecha o ataca a `p`.
func _pack(a: Dictionary, p: Person, est: String) -> void:
	var first := true
	for id in wildlife.animals:
		var o: Dictionary = wildlife.animals[id]
		if int(o.lugar) != int(a.lugar) or String(o.especie) != "lobo": continue
		var ob := _body(id)
		if String(ob.estado) == "huye" or String(ob.estado) == est: continue
		if float(o.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE: continue   # el herido no se suma: se repone (fase 6 de Gemini, 8-dic: pasaba a atacar y contaba en la manada)
		if id != a.id and _flat(o.pos, a.pos) > PACK_M: continue
		if String(ob.estado) == "acecha" and est == "acecha": continue
		if String(ob.estado) == "echado": ob.despierta = WAKE_S   # primero se levanta
		_enter(ob, est)
		ob.mira = p.id
		ob.aleja = false
		ob.bite_t = ob.rng.randf_range(0.0, Fight.BITE_S)   # no muerden todos a la vez
		if first and est == "ataca":
			stats.ataques += 1
			first = false
	if est == "acecha" and people_sim: people_sim.wolves_spotted(p, int(a.lugar))

## La mordida: pegado a su presa, cada Fight.BITE_S.
func _bite_step(a: Dictionary, b: Dictionary, dt: float) -> void:
	if float(a.get("vida", Fight.WOLF_HP)) < Fight.WOLF_HP and not String(b.estado) in ["ataca", "acecha"]:
		a.vida = minf(float(a.vida) + WOLF_HEAL * dt, Fight.WOLF_HP)
	if float(b.get("despierta", 0.0)) > 0.0:   # se está levantando: hasta que termina, no muerde (fase 6 de Gemini, 8-dic: mordía desde el suelo)
		b.despierta = maxf(float(b.despierta) - dt, 0.0)
		return
	if String(b.estado) != "ataca": return
	var p: Person = people_sim.people.get_person(int(b.mira))
	if p == null or p.fallen >= 0.0 or p.out_of_reach(): return   # ya adentro de la casa, no (el revisor: lo mordían hasta que el lobo volvía a pensar)
	var running: bool = p.current_step().get("huye", false) == true
	if _flat(p.position, a.pos) > (Fight.LUNGE if running else Fight.REACH): return   # al que huye, de un salto (6-dic)
	if not barriers.is_empty() and Walls.blocks_step(a.pos, p.position, barriers): return   # del otro lado de la empalizada, no (el revisor, 7-dic)
	if _wolf_lets_go(a, p): return   # ya salió de su territorio: lo suelta al volver a pensar, y hasta entonces no lo muerde (fase 6 de Gemini, 8-dic)
	b.bite_t = float(b.get("bite_t", 0.0)) - dt
	if float(b.bite_t) > 0.0: return
	b.bite_t = float(b.bite_t) + Fight.BITE_S
	var dmg := Fight.bite(b.rng, running)
	stats.mordidas += 1
	bit.emit(int(a.id), p.id, dmg)
	if people_sim: people_sim.wolf_bite(p, int(a.id), dmg)

## ¿El lobo `a` suelta a `p` porque salió de su territorio más `suelta` (de día, `suelta_dia`)? La correa: la miran el
## pensamiento (lo suelta y vuelve) y la mordida (entre un pensamiento y otro no lo muerde afuera).
func _wolf_lets_go(a: Dictionary, p: Person) -> bool:
	var pl: Dictionary = wildlife.place(int(a.lugar))
	if pl.is_empty(): return true
	var sp: Dictionary = Wildlife.SPECIES.lobo
	var night := Clock.hour >= DUSK or Clock.hour < DAWN_W
	return _flat(p.position, pl.centro) > float(pl.radio) + (float(sp.suelta) if night else float(sp.suelta_dia))

## Un golpe o una flecha al lobo `id` desde `from` (PeopleSim): pierde vida; con poca, huye; sin, muere
## y queda su cuerpo (para el cazador). Al que lo ataca descansando, la manada lo ataca.
func damage(id: int, amount: float, from: Vector3, by: int = -1) -> void:
	if not wildlife.animals.has(id) or amount <= 0.0: return
	var a: Dictionary = wildlife.animals[id]
	var boar := String(a.especie) == "jabali"
	a.vida = float(a.get("vida", Fight.hp_of(String(a.especie)))) - amount
	if float(a.vida) <= 0.0:
		if boar:
			stats.jabalies_muertos += 1
			scare_place(int(a.lugar), from)   # la piara sale corriendo
		else: stats.lobos_muertos += 1
		wildlife.kill(id)
		return
	var b := _body(id)
	var den: Vector3 = wildlife.place(int(a.lugar)).centro
	if float(a.vida) <= Fight.flee_hp(String(a.especie)):
		if String(b.estado) != "huye": _walk_to(a, b, _wallow_spot(den, b.rng) if boar else _lair_spot(den, b.rng), "huye")
		return
	var p: Person = people_sim.people.get_person(by) if people_sim and by >= 0 else null
	if boar:   # herido, carga contra el que lo hirió (lo provocaron); los de su piara corren para el otro lado
		if p != null and String(b.estado) != "carga": _charge(a, b, p)
		if p != null: b.provocado = true
		for oid in wildlife.animals:
			var o: Dictionary = wildlife.animals[oid]
			if oid == id or int(o.lugar) != int(a.lugar) or String(_body(oid).estado) in ["huye", "carga"]: continue
			if _flat(o.pos, a.pos) < PANIC_M: _flee(o, _body(oid), from)
		return
	if p != null and String(b.estado) in ["echado", "quieto", "ronda", "vuelve"]: _pack(a, p, "ataca")

## ¿Es peligroso andar por `pos`? (12c): adentro del territorio de una guarida con lobos (más `margin`), o
## cerca de un lobo que está atacando. Lo usa el Decider para no mandar a nadie ahí.
## El jabalí (12c-2) también: su lugar (por donde hoza) y el que está cargando. `kinds`: de qué especies
## (el cazador que va por un jabalí solo mira los lobos).
func danger_at(pos: Vector3, margin: float = 8.0, kinds: Array = ["lobo", "jabali"]) -> bool:
	for pl in wildlife.places:
		if not String(pl.especie) in kinds or not String(pl.especie) in ["lobo", "jabali"] or wildlife.count(int(pl.i)) == 0: continue
		if _flat(pos, pl.centro) <= float(pl.radio) + margin: return true
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		if not String(a.especie) in kinds: continue
		if String(a.especie) == "lobo" and String(_body(id).estado) in ["ataca", "acecha"] and _flat(pos, a.pos) < 20.0: return true
		if String(a.especie) == "jabali" and String(_body(id).estado) == "carga" and _flat(pos, a.pos) < 20.0: return true
	return false

## ¿Hay un jabalí que defendería `pos`? (6-dic: el rescate espera) Uno de los que pueden gruñir o cargar (no el
## que huye ni el herido que se repone echado) a menos de `r` m, y `pos` adentro de lo que defiende (su
## revolcadero + `suelta`). En la aldea de muestra, los que iban a levantar a un caído del revolcadero caían uno
## detrás del otro: el jabalí seguía ahí, hozando, y solo contaba el que ya estaba gruñendo o cargando.
func boar_guarding(pos: Vector3, r: float) -> bool:
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		if String(a.especie) != "jabali" or _flat(pos, a.pos) >= r: continue
		var est := state(int(id))
		if est == "huye" or (est == "echado" and float(a.get("vida", Fight.BOAR_HP)) < Fight.BOAR_HP * 0.6): continue
		var pl: Dictionary = wildlife.place(int(a.lugar))
		if pl.is_empty(): continue
		if _flat(pos, pl.centro) <= float(pl.radio) + float(Wildlife.SPECIES.jabali.suelta): return true
	return false

## Cuántos lobos atacan ahora a `person` (la manada que lo voltea: cuantos más, más chance de que lo
## rematen, Fight.finish_chance; 6-dic).
func attackers(person: int) -> int:
	var n := 0
	for id in wildlife.animals:
		if String(wildlife.animals[id].especie) != "lobo": continue
		var b: Dictionary = _bodies.get(id, {})
		if not b.is_empty() and int(b.get("mira", -1)) == person and String(b.estado) == "ataca": n += 1
	return n

## ¿Lo están atacando o acechando los lobos, o cargando un jabalí, ahora? (para el aviso y el rescate)
func hunted(person: int) -> bool:
	for id in wildlife.animals:
		var b: Dictionary = _bodies.get(id, {})
		if not b.is_empty() and int(b.get("mira", -1)) == person and String(b.estado) in ["ataca", "acecha", "carga"]: return true
	return false

## Un lugar para echarse: adelante de la boca de la guarida (las rocas ocupan el medio y atrás).
func _lair_spot(den: Vector3, rng: RandomNumberGenerator, giro: float = INF) -> Vector3:
	if giro == INF:
		for pl in wildlife.places:
			if (pl.centro as Vector3).is_equal_approx(den): giro = float(pl.get("giro", 0.0))
	if giro == INF: giro = 0.0
	var front := Vector2(sin(giro), cos(giro))
	for tries in 6:
		var q := Vector2(den.x, den.z) + front * 3.6 + Vector2(1, 0).rotated(rng.randf() * TAU) * rng.randf_range(0.5, LAIR_M * 0.5)
		if WildlifePlanner.ground_ok(terrain, q.x, q.y): return Vector3(q.x, terrain.ground_height(q.x, q.y), q.y)
	return den

func _patrol_spot(den: Vector3, terr: float, rng: RandomNumberGenerator) -> Vector3:
	for tries in 6:
		var q := Vector2(den.x, den.z) + Vector2(1, 0).rotated(rng.randf() * TAU) * rng.randf_range(terr * 0.4, terr)
		if WildlifePlanner.ground_ok(terrain, q.x, q.y): return Vector3(q.x, terrain.ground_height(q.x, q.y), q.y)
	return den

## ¿Se puede ir derecho de `a` a `b`? (sin agua ni barranca en el medio)
func _clear_line(a: Vector3, b: Vector3) -> bool:
	if not barriers.is_empty() and Walls.blocks_step(a, b, barriers): return false   # un muro en el medio (7-dic): por la malla
	var n := maxi(int(_flat(a, b) / 2.0), 1)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / float(n))
		if not WildlifePlanner.ground_ok(terrain, q.x, q.z): return false
	return true

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ── El jabalí (12c-2; docs/ALDEANOS.md 5.21, Fight) ─────────────────────────
## De día hoza por su lugar, de a uno o dos metros, y pasea cerca; de noche se echa en el revolcadero.
## No ataca de entrada: al que se le acerca a Fight.GRUNT_M le GRUÑE (se planta mirándolo, la crin
## erizada) y lo avisa a PeopleSim (el que lo oye se aleja); carga solo si el otro se le sigue acercando
## (Fight.CHARGE_M) o se queda (Fight.GRUNT_S). Cargando corre detrás hasta el borde de su lugar más
## `suelta` y da colmillazos (Fight.TUSK_S); suelta al caído. Herido por una flecha, carga contra el que
## tiró y la piara corre para el otro lado; con poca vida, huye al revolcadero a reponerse.
const BOAR_NIGHT_FROM: float = 20.5   ## desde esta hora se echa en su revolcadero (hasta BOAR_NIGHT_TO)
const BOAR_NIGHT_TO: float = 5.5
const ROOT := Vector2(18.0, 50.0)     ## s que hoza en un lugar antes de moverse un poco
const BOAR_HEAL: float = 0.006        ## de vida por s de juego, sin pelear (se repone en unos días de juego)
const WALLOW_M: float = 3.0           ## de noche, a tanto del medio del revolcadero
const PROVOKED_M: float = 20.0        ## al que lo hirió lo persigue hasta tanto más allá de su lugar (medido con el jabalí)

func _think_boar(a: Dictionary, b: Dictionary, folks: Array) -> void:
	var sp: Dictionary = Wildlife.SPECIES.jabali
	var pl: Dictionary = wildlife.place(int(a.lugar))
	if pl.is_empty(): return
	var den: Vector3 = pl.centro
	var reach_m: float = float(pl.radio) + float(sp.suelta)   ## hasta acá defiende su lugar
	var est := String(b.estado)
	var vida := float(a.get("vida", Fight.BOAR_HP))
	var night := Clock.hour >= BOAR_NIGHT_FROM or Clock.hour < BOAR_NIGHT_TO
	if vida <= Fight.BOAR_FLEE and est in ["carga", "grune", "hoza", "camina", "vuelve", "quieto"]:
		_walk_to(a, b, _wallow_spot(den, b.rng), "huye")   # malherido: al revolcadero, a reponerse
		return
	if vida < Fight.BOAR_HP * 0.6 and est == "echado":
		return   # herido, se repone echado en el revolcadero: ni hoza ni gruñe hasta curarse (como el lobo; el revisor: se levantaba y volvía a huir sin fin)
	match est:
		"huye":
			if b.pts.is_empty():
				if vida < Fight.BOAR_HP * 0.6:
					_enter(b, "echado")
					b.wait = 160.0
				else:
					_enter(b, "hoza")
					b.wait = _root_time(b)
			return
		"carga":
			var p: Person = people_sim.people.get_person(int(b.mira))
			# Lo suelta: se metió en una casa, cayó, o se fue de su lugar (_boar_lets_go)
			if p == null or p.out_of_reach() or p.fallen >= 0.0 or _boar_lets_go(a, b, p):
				b.provocado = false
				_walk_to(a, b, _wallow_spot(den, b.rng), "vuelve")
				return
			var d := _flat(p.position, a.pos)
			# Apunta adonde va a estar (lo que corre en una mirada más): apuntando adonde estaba, frenaba al
			# llegar ahí y nunca lo alcanzaba (quedaba a 1,44 m de alcance 1,4: la sonda del 5-dic)
			var lead: Vector3 = p.position + (p.heading * p.speed * float(p.current_step().get("corre", 1.0)) * THINK_S if p.walking else Vector3.ZERO)
			b.dest = lead
			if d <= Fight.REACH * 0.8:
				b.pts = PackedVector3Array()
			elif _clear_line(a.pos, lead):
				b.pts = PackedVector3Array([a.pos, lead])
				b.s = 0.0
			elif int(b.get("repide", 0)) <= _frame:
				b.repide = _frame + 20
				queue.request(int(a.id), a.pos, lead, _frame)
			return
		"grune":
			var p: Person = people_sim.people.get_person(int(b.mira))
			if p == null or p.out_of_reach() or p.fallen >= 0.0:
				_enter(b, "hoza")
				b.wait = _root_time(b)
				return
			var d := _flat(p.position, a.pos)
			if d > Fight.GRUNT_M * reach(p) + 3.0 or _flat(p.position, den) > reach_m:   # se fue: se calma
				_enter(b, "hoza")
				b.wait = _root_time(b)
				return
			if d < Fight.CHARGE_M * reach(p) or float(b.t) >= Fight.GRUNT_S:
				_charge(a, b, p)
			return   # se planta y gruñe, mirándolo (_move lo da vuelta)
		"vuelve":
			if b.pts.is_empty():
				_enter(b, "echado" if night else "hoza")
				b.wait = _root_time(b)
			return
	# ¿Alguien se le acerca en su lugar? (el que duerme también se despierta)
	var who: Person = null
	var best := INF
	for p in folks:
		if p.fallen >= 0.0 or p.carried_by >= 0 or p.out_of_reach() or people_sim.people.get_person(p.id) == null: continue   # muerto o a cubierto en este mismo cuadro (fase 2 de Gemini, 8-dic)
		var d := _flat(p.position, a.pos)
		if d < Fight.GRUNT_M * reach(p) and d < best and _flat(p.position, den) <= reach_m:
			best = d
			who = p
	if who != null:
		_grunt(a, b, who)
		return
	if night:
		if est != "echado":
			if _flat(a.pos, den) > WALLOW_M * 2.0: _walk_to(a, b, _wallow_spot(den, b.rng), "vuelve")
			else: _enter(b, "echado")
		return
	match est:
		"echado", "quieto":   # amanece
			_enter(b, "hoza")
			b.wait = _root_time(b)
		"hoza", "pasta":
			if float(b.t) >= float(b.wait): _walk_to(a, b, _wander(a, b), "camina")
		"camina":
			if b.pts.is_empty() and b.dest == Vector3.INF:
				_enter(b, "hoza")
				b.wait = _root_time(b)

## Gruñe a `p` (y los de su piara que estén cerca, también: se plantan mirándolo). Un aviso por persona.
func _grunt(a: Dictionary, b: Dictionary, p: Person) -> void:
	_enter(b, "grune")
	b.mira = p.id
	b.pts = PackedVector3Array()
	b.dest = Vector3.INF
	stats.grunidos += 1
	for oid in wildlife.animals:
		var o: Dictionary = wildlife.animals[oid]
		if oid == a.id or int(o.lugar) != int(a.lugar): continue
		var ob := _body(oid)
		if not String(ob.estado) in ["hoza", "camina", "quieto", "echado"] or _flat(o.pos, a.pos) > 12.0: continue
		if float(o.get("vida", Fight.BOAR_HP)) < Fight.BOAR_HP * 0.6: continue   # el herido que se repone no se levanta (el revisor)
		_enter(ob, "grune")
		ob.mira = p.id
		ob.pts = PackedVector3Array()
		ob.dest = Vector3.INF
	if people_sim and people_sim.has_method("boar_grunt"): people_sim.boar_grunt(p, int(a.id))

## Carga contra `p`.
func _charge(a: Dictionary, b: Dictionary, p: Person) -> void:
	if not barriers.is_empty() and Walls.blocks_step(a.pos, p.position, barriers): return   # detrás de la empalizada no carga: gruñe (el revisor, 7-dic)
	_enter(b, "carga")
	b.mira = p.id
	b.aleja = false
	b.bite_t = 0.25   # al llegar, el primer colmillazo enseguida
	b.dest = p.position
	b.pts = PackedVector3Array([a.pos, p.position])
	b.s = 0.0
	stats.cargas += 1
	if people_sim and people_sim.has_method("boar_charge"): people_sim.boar_charge(p, int(a.id))

## El colmillazo: pegado al que carga, cada Fight.TUSK_S; sin pelear, se repone de a poco.
func _tusk_step(a: Dictionary, b: Dictionary, dt: float) -> void:
	if float(a.get("vida", Fight.BOAR_HP)) < Fight.BOAR_HP and not String(b.estado) in ["carga", "grune"]:
		a.vida = minf(float(a.vida) + BOAR_HEAL * dt, Fight.BOAR_HP)
	if String(b.estado) != "carga": return
	var p: Person = people_sim.people.get_person(int(b.mira))
	if p == null or p.fallen >= 0.0 or p.out_of_reach(): return   # ya adentro o arriba de la torre, no: el jabalí lo deja al volver a pensar (como el lobo; revisión de Gemini, 8-dic)
	if _flat(p.position, a.pos) > Fight.REACH: return
	if not barriers.is_empty() and Walls.blocks_step(a.pos, p.position, barriers): return   # del otro lado de la empalizada, no (el revisor, 7-dic)
	if _boar_lets_go(a, b, p): return   # ya se fue de lo que defiende: lo suelta al volver a pensar, y hasta entonces no lo corta (fase 6 de Gemini, 8-dic)
	b.bite_t = float(b.get("bite_t", 0.0)) - dt
	if float(b.bite_t) > 0.0: return
	b.bite_t = float(b.bite_t) + Fight.TUSK_S
	var dmg := Fight.tusk(b.rng, p.current_step().get("huye", false) == true)
	stats.colmillazos += 1
	bit.emit(int(a.id), p.id, dmg)
	if people_sim and people_sim.has_method("boar_gore"): people_sim.boar_gore(p, int(a.id), dmg)

## ¿El jabalí `a` (que carga) suelta a `p` porque se fue de su lugar? Hasta su lugar más `suelta`, medido con la
## persona; al que lo hirió (el cazador, que le tira desde 22 m) lo persigue más lejos, medido con el jabalí (medido con
## la persona, lo soltaba enseguida: el revisor). La miran el pensamiento y el colmillazo.
func _boar_lets_go(a: Dictionary, b: Dictionary, p: Person) -> bool:
	var pl: Dictionary = wildlife.place(int(a.lugar))
	if pl.is_empty(): return true
	var reach_m: float = float(pl.radio) + float(Wildlife.SPECIES.jabali.suelta)
	if bool(b.get("provocado", false)): return _flat(a.pos, pl.centro) > reach_m + PROVOKED_M
	return _flat(p.position, pl.centro) > reach_m

func _root_time(b: Dictionary) -> float:
	return (b.rng as RandomNumberGenerator).randf_range(ROOT.x, ROOT.y)

## Un lugar en el revolcadero (el medio de su guarida), donde se pueda andar.
func _wallow_spot(den: Vector3, rng: RandomNumberGenerator) -> Vector3:
	for tries in 6:
		var q := Vector2(den.x, den.z) + Vector2(1, 0).rotated(rng.randf() * TAU) * rng.randf_range(0.0, WALLOW_M)
		if WildlifePlanner.ground_ok(terrain, q.x, q.y): return Vector3(q.x, terrain.ground_height(q.x, q.y), q.y)
	return den

## El jabalí que carga contra `person`, o -1.
func boar_after(person: int) -> int:
	for id in wildlife.animals:
		if String(wildlife.animals[id].especie) != "jabali": continue
		var b: Dictionary = _bodies.get(id, {})
		if not b.is_empty() and int(b.get("mira", -1)) == person and String(b.estado) == "carga": return id
	return -1
