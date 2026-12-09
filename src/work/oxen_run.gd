class_name OxenRun
extends Node
## Los bueyes en el juego (paso 10·3; los datos y lo que se guarda, en Oxen): en una partida nueva,
## la estaca al lado del campamento con los dos del naufragio; cuando se termina un corral, los de la
## estaca caminan solos hasta él (por la malla de caminos) y viven ahí. El dibujo, en OxenView.
##
## Con el yugo puesto (6b) el buey va detrás de su boyero por donde pasó él (un rastro de sus pasos,
## LEAD_M atrás): dobla donde dobló el boyero y no corta camino por una cerca. Al soltarlo vuelve
## solo a su lugar.
##
## Cómo camina (el pulido del buey; el usuario: "va como lagueado"): como un animal pesado, no como una
## ficha. Arranca y frena de a poco (ACCEL, DECEL), mira un poco adelante por su camino (LOOK_M) y dobla
## en curva hacia ahí, con el cuerpo siempre para donde camina; si tiene que darse vuelta, gira casi en
## el lugar. Detrás del boyero sigue su paso (suavizado) y se para a LEAD_M sin pasarse. Se echa y se
## levanta (la postura): mientras tanto no camina.

const OX_SPEED: float = 0.9      ## m/s de juego (al paso)
const STAKE_FROM: float = 9.0    ## la estaca, a tanto del centro del campamento (afuera de las pilas y las carpas)
const LEAD_SPEED: float = 0.85   ## con el buey, el boyero camina a este paso (m/s de juego)
const LEAD_M: float = 2.4        ## el buey se para tanto detrás del boyero, por el rastro (caminando, un poco más: lo que necesita para frenar)
const CATCH_UP: float = 1.4      ## lo más rápido que lo alcanza si quedó atrás (al salir del corral)
const ACCEL: float = 0.9         ## m/s²: de quieto al paso en un segundo
const DECEL: float = 1.4         ## m/s² al frenar
const FOLLOW_GAIN: float = 1.2   ## detrás del boyero: cuánto apura por cada metro que le falta
const GUIDE_SMOOTH: float = 0.3  ## s: el paso del boyero, suavizado (arranca y frena sin tirón)
const SAMPLE_M: float = 0.25     ## el rastro guarda un punto cada tanto; la punta sigue al boyero cuadro a cuadro
const LOOK_M: float = 0.9        ## mira tanto adelante por el camino: dobla en curva, no en ángulo
const TURN_MAX: float = 1.5      ## rad/s: lo más rápido que gira (unos 86°/s)
const TURN_GAIN: float = 2.4     ## rad/s por cada radián que le falta girar (más cerca, más suave)
const TURN_ACCEL: float = 5.0    ## rad/s²: el giro también arranca y frena de a poco
const ARRIVE_M: float = 0.12     ## a tanto de su lugar, llegó
const LIE_S: float = 80.0 / 24.0 ## s que tarda en echarse (la animación "echarse" de salmar_buey.py: 80 cuadros a 24)
const RISE_S: float = 68.0 / 24.0 ## y en levantarse ("levantarse": 68 cuadros)
const LIE_CYCLE: float = 150.0   ## s de juego: de día, en el corral, un rato se echa (el último tramo de cada ciclo)
const LIE_FROM: float = 0.7      ## desde qué parte del ciclo
const FETCH_M: float = 12.0      ## echado, se levanta cuando su boyero viene a buscarlo y está a tanto

var oxen: Oxen = null
var sites: Sites = null
var terrain: TerrainData = null
var people_sim: PeopleSim = null
var _walks := {}                  ## buey → {pts: PackedVector3Array, s: m del camino donde va}
## Los que tienen que caminar a su lugar esperan a que la malla esté (al cargar, `people_sim.running`) y
## a que se vuelva a hornear (un corral recién terminado: si no, el camino no conoce la cerca y la cruza;
## lo encontró el revisor).
var _home_pending := true
var _trails := {}                 ## buey con el yugo → {pts: el rastro del boyero (del más viejo a la punta, que es él), s: m del rastro donde va el buey, gone: m ya tirados del principio, last: el largo total del cuadro anterior, gv: el paso del boyero suavizado}
var _bodies := {}                 ## buey → {yaw, v: m/s, w: rad/s de giro, post: la postura, pt: s en ella}
var _t := 0.0                     ## s de juego (para cuándo se echa de día)
## La empalizada (fase 6 de Gemini, 8-dic): los tramos terminados, como los ve la gente (Sites.wall_lines: por el portón
## se pasa). El buey no los cruza: si la malla no llega a su lugar, camina hasta el muro y ahí se queda; y si un camino
## viejo (de antes de terminarse el muro) lo lleva derecho a él, se planta como la gente (PeopleSim._hits_wall).
var _lines: Array = []
var _on_wall := {}                ## buey → true: quedó parado sobre un tramo cuando se terminó (sale para el lado que le quede)

func setup(p_oxen: Oxen, p_sites: Sites, t: TerrainData, p_sim: PeopleSim, camp: Dictionary) -> void:
	oxen = p_oxen
	sites = p_sites
	terrain = t
	people_sim = p_sim
	if oxen.stake == Vector3.INF: oxen.start(stake_spot(t, camp))   # partida nueva (o una de antes de los bueyes): los del naufragio
	oxen.house(sites)   # un corral terminado con lugar los recibe también al cargar (Sites ya avisó antes de que esto escuchara)
	for ox in oxen.oxen: ox.pos = _on_ground(ox.pos)   # el que nunca caminó no pasó por el suelo
	sites.changed.connect(_on_site_changed)
	sites.removed.connect(_on_site_removed)
	_set_lines(sites.wall_lines())
	_home_pending = true   # el que quedó en el camino sigue hasta su lugar, con la malla lista

## Dónde va la estaca (puro con el terreno): en tierra seca y pareja, a STAKE_FROM del campamento,
## lejos de lo que ya armó el campamento (pilas, carpas, fogata, pozo).
static func stake_spot(t: TerrainData, camp: Dictionary) -> Vector3:
	var c: Vector3 = camp.get("centro", Vector3.ZERO)
	var obstacles: Array = camp.get("obstacles", [])
	for r in [STAKE_FROM, STAKE_FROM + 3.0, STAKE_FROM + 6.0, STAKE_FROM + 10.0]:
		for k in 16:
			var a := k * TAU / 16.0 + 0.3
			var p: Vector3 = c + Vector3(cos(a), 0.0, sin(a)) * float(r)
			if t and not stake_ground_ok(t, p): continue
			var free := true
			for o in obstacles:
				if Vector2(p.x - o[0].x, p.z - o[0].z).length() < float(o[1]) + 2.5: free = false
			if free: return Vector3(p.x, t.ground_height(p.x, p.z) if t else c.y, p.z)
	var last: Vector3 = c + Vector3(STAKE_FROM, 0.0, 0.0)
	return Vector3(last.x, t.ground_height(last.x, last.z) if t else c.y, last.z)

## ¿Sirve el suelo para la estaca y los dos bueyes alrededor? (con el terreno): seco, parejo, en el
## claro, como el pozo del campamento (CampPlanner.well_site).
static func stake_ground_ok(t: TerrainData, p: Vector3) -> bool:
	for off in [Vector3.ZERO] + Oxen.STAKE_SPOTS:
		var q: Vector3 = p + (off as Vector3)
		if q.x < 4.0 or q.z < 4.0 or q.x > t.world_size() - 4.0 or q.z > t.world_size() - 4.0: return false
		if t.is_water(q.x, q.z) or t.layer_at("lake", q.x, q.z) > 0.0: return false
		if t.slope_deg(q.x, q.z) > 10.0 or t.layer_at("cliff", q.x, q.z) > 0.15 or t.layer_at("forest", q.x, q.z) > 0.15: return false
	return true

func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, terrain.ground_height(p.x, p.z), p.z) if terrain and p != Vector3.INF else p

func _on_site_changed(id: int) -> void:
	var s := sites.get_site(id)
	if not s.is_empty() and s.estado == "lista" and Walls.is_wall(String(s.tipo)):   # un muro o un portón terminado: el que
		_set_lines(sites.wall_lines())                                              # quedó frenado (o iba por un camino viejo)
		_home_pending = true                                                        # pide el suyo con la malla nueva
		return
	if s.is_empty() or s.estado != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): return
	var moved := oxen.house(sites)
	if moved.is_empty(): return
	var names: Array = moved.map(func(e): return String(e[0].nombre))
	Events.say(Oxen.moved_text(names, Sites.named(s.tipo, "a")), "info")
	_home_pending = true   # caminan cuando la malla ya tiene la cerca

## Una obra que se fue (un muro demolido, uno que un portón cortó): las líneas de nuevo, y el que quedó frenado prueba.
func _on_site_removed(_id: int) -> void:
	var lines := sites.wall_lines()
	if str(lines) == str(_lines): return
	_set_lines(lines)
	_home_pending = true

## Las líneas que el buey no cruza. Como la gente (PeopleSim.set_wall_lines): el que quedó parado sobre un tramo nuevo
## sale para el lado que le quede.
func _set_lines(lines: Array) -> void:
	var old := _lines.map(func(l): return str(l))
	var fresh := lines.filter(func(l): return not old.has(str(l)))
	_lines = lines
	if fresh.is_empty() or oxen == null: return
	for ox in oxen.oxen:
		if Walls.near(ox.pos, fresh, Walls.THICK * 0.5 + 0.3): _on_wall[int(ox.id)] = true

## ¿El paso de `from` a `to` del buey `id` atraviesa un muro terminado? (el que quedó sobre uno nuevo, mientras sale, no)
func _through_wall(id: int, from: Vector3, to: Vector3) -> bool:
	if _lines.is_empty(): return false
	if _on_wall.has(id):
		if Walls.near(from, _lines, Walls.THICK * 0.5 + 0.3): return false
		_on_wall.erase(id)
	return Walls.person_blocked(from, to, _lines)

## Un corral demolido (8-dic): sus bueyes van a otro con lugar o, si no hay, a la estaca; y caminan hasta ahí.
func corral_gone() -> void:
	oxen.house(sites)
	_home_pending = true

## Cada buey que no está en su lugar camina hasta él.
func _send_home_all() -> void:
	for ox in oxen.oxen:
		if oxen.leader_of(int(ox.id)) >= 0: continue   # lo lleva su boyero
		var to := oxen.home_spot(ox, sites)
		if Vector2(to.x - ox.pos.x, to.z - ox.pos.z).length() > 0.8: walk(ox, to)

## Camina a `to` por la malla. Si `to` queda adentro de un corral y el buey afuera, pasa por el medio
## de la tranquera (afuera, adentro y a su lugar, derecho); y al revés para salir.
func walk(ox: Dictionary, to: Vector3) -> void:
	var pen := _pen_at(to)
	var from_pen := _pen_at(ox.pos)
	var pts := PackedVector3Array()
	if not pen.is_empty() and not from_pen.is_empty() and int(pen.id) == int(from_pen.id):
		pts = PackedVector3Array([ox.pos, to])   # adentro del mismo corral: derecho
	else:
		var start: Vector3 = ox.pos
		if not from_pen.is_empty():   # sale de un corral: por la tranquera
			var g: Array = Oxen.gate_points(from_pen)
			pts.append(ox.pos)
			pts.append(g[1])
			start = g[0]
		var goal: Vector3 = to if pen.is_empty() else Oxen.gate_points(pen)[0]
		var leg: PackedVector3Array = people_sim.query.call(start, goal) if people_sim and people_sim.query.is_valid() else PackedVector3Array()
		if leg.is_empty(): leg = PackedVector3Array([start])
		var end: Vector3 = leg[leg.size() - 1]
		var short := Vector2(end.x - goal.x, end.z - goal.z).length() > 0.5   # la malla no llega justo: el último tramo, derecho
		if short and not _lines.is_empty() and Walls.person_blocked(end, goal, _lines):
			# ...salvo a través de la empalizada (fase 6 de Gemini, 8-dic: la cruzaba). Hasta el muro, y ahí se queda; ni la
			# tranquera ni su lugar, que están del otro lado
			pts.append_array(leg)
			pts.append_array(Walls.clip_path(PackedVector3Array([end, goal]), _lines).slice(1))
			_walks[int(ox.id)] = {"pts": pts, "s": 0.0}
			return
		if short: leg.append(goal)
		pts.append_array(leg)
		if not pen.is_empty():
			pts.append(Oxen.gate_points(pen)[1])
			pts.append(to)
	_walks[int(ox.id)] = {"pts": pts, "s": 0.0}

## El corral terminado donde queda `p` ({} si en ninguno).
func _pen_at(p: Vector3) -> Dictionary:
	for s in sites.sites:
		if String(s.get("estado", "")) == "lista" and Sites.BUILDINGS[s.tipo].get("corral", false) and Oxen.inside_pen(s, p): return s
	return {}

## ¿Está caminando? (con el yugo puesto, solo mientras se mueve: parado detrás del boyero, no)
func walking(id: int) -> bool:
	return _walks.has(id) or (_trails.has(id) and speed(id) > 0.05)

## ¿Lo lleva su boyero con el yugo puesto? (para el dibujo: la rastra y las sogas)
func led(id: int) -> bool:
	return _trails.has(id)

## Hacia dónde camina (para el dibujo y las sondas): para donde mira, o Vector3.ZERO si está quieto.
func heading(id: int) -> Vector3:
	if not walking(id): return Vector3.ZERO
	var y := yaw(id)
	return Vector3(sin(y), 0.0, cos(y))

## Para dónde mira el cuerpo (rad; 0 = +Z).
func yaw(id: int) -> float:
	return float(_body(id).yaw)

## A qué velocidad camina (m/s de juego) y gira (rad/s): el dibujo pone la caminata a ese paso.
func speed(id: int) -> float:
	return float(_body(id).v)

func turn_rate(id: int) -> float:
	return float(_body(id).w)

## "pie", "echandose", "echado" o "levantandose", y cuánto hace (s de juego).
func posture(id: int) -> String:
	return String(_body(id).post)

func posture_time(id: int) -> float:
	return float(_body(id).pt)

func _body(id: int) -> Dictionary:
	if not _bodies.has(id): _bodies[id] = {"yaw": float(id) * 1.7, "v": 0.0, "w": 0.0, "post": "pie", "pt": 0.0}
	return _bodies[id]

## ¿Se puede pedir un camino ya? La malla en el mapa y sin recortes pendientes.
func _nav_ready() -> bool:
	if people_sim == null or not people_sim.running: return false
	return people_sim.nav == null or people_sim.nav.idle()

func _process(delta: float) -> void:
	if people_sim != null and not people_sim.running: return   # el mundo todavía carga
	_t += delta
	_follow(delta)
	if _home_pending and _nav_ready():
		_home_pending = false
		_send_home_all()
	for ox in oxen.oxen:
		var id := int(ox.id)
		var b := _body(id)
		if _trails.has(id): continue   # ya caminó detrás de su boyero (_follow)
		if _walks.has(id):
			var w: Dictionary = _walks[id]
			var pts: PackedVector3Array = w.pts
			var left := trail_length(pts) - float(w.s)
			var to: Vector3 = pts[pts.size() - 1]
			var v := minf(OX_SPEED, sqrt(2.0 * DECEL * maxf(left, 0.0)))   # llega frenando
			var before: Vector3 = ox.pos
			w.s = _move(ox, b, pts, float(w.s), v, delta)
			if _through_wall(id, before, ox.pos):   # un camino viejo lo llevaba a través de un muro nuevo: se planta (cuando la
				ox.pos = before                     # malla esté al día pide otro: _on_site_changed)
				b.v = 0.0
				_walks.erase(id)
			elif Vector2(to.x - ox.pos.x, to.z - ox.pos.z).length() < ARRIVE_M or float(w.s) >= trail_length(pts) - 0.02: _walks.erase(id)
		else:
			_coast(ox, b, delta)
	_postures(delta)

## Un cuadro de un buey por su camino `pts` (el de su lugar o el rastro del boyero), donde va por `s`
## (m desde el principio): gira hacia lo que mira adelante, avanza a lo sumo a `v` y devuelve dónde va
## ahora. Quieto mientras se echa o se levanta.
func _move(ox: Dictionary, b: Dictionary, pts: PackedVector3Array, s: float, v: float, delta: float) -> float:
	if String(b.post) != "pie":
		_coast(ox, b, delta)
		return s
	var carrot := point_at(pts, s + LOOK_M)
	var to := Vector2(carrot.x - ox.pos.x, carrot.z - ox.pos.z)
	var tw := turn_toward(float(b.yaw), float(b.w), atan2(to.x, to.y) if to.length() > 0.15 else float(b.yaw), delta)   # encima de su lugar, no gira por un centímetro
	b.yaw = tw[0]
	b.w = tw[1]
	# Lo que le falta girar lo frena: con media vuelta por delante, gira casi en el lugar
	var want := v * clampf(cos(float(tw[2])), 0.12, 1.0)
	b.v = approach(float(b.v), want, delta)
	var p: Vector3 = ox.pos + Vector3(sin(float(b.yaw)), 0.0, cos(float(b.yaw))) * float(b.v) * delta
	ox.pos = _on_ground(p)
	return maxf(s, project(pts, ox.pos, s - 0.2, s + LOOK_M + 0.6))

## Sin camino: frena lo que traía (unos centímetros) y deja de girar.
func _coast(ox: Dictionary, b: Dictionary, delta: float) -> void:
	b.w = move_toward(float(b.w), 0.0, TURN_ACCEL * delta)
	b.yaw = wrapf(float(b.yaw) + float(b.w) * delta, -PI, PI)
	if float(b.v) <= 0.0: return
	b.v = approach(float(b.v), 0.0, delta)
	ox.pos = _on_ground(ox.pos + Vector3(sin(float(b.yaw)), 0.0, cos(float(b.yaw))) * float(b.v) * delta)

## Echarse y levantarse: en su corral, de noche y un rato de día, se echa (si está quieto y nadie lo
## lleva); se levanta para caminar, o a la mañana.
func _postures(delta: float) -> void:
	for ox in oxen.oxen:
		var id := int(ox.id)
		var b := _body(id)
		b.pt = float(b.pt) + delta
		var must := _walks.has(id) or _trails.has(id) or _fetched(id, ox.pos)
		var pen: Dictionary = sites.get_site(int(ox.corral)) if int(ox.corral) >= 0 and sites else {}
		var home := not pen.is_empty() and Oxen.inside_pen(pen, ox.pos)
		var lie := wants_lie(id, _t, home, Clock.hour)
		var nxt := next_posture(String(b.post), float(b.pt), lie, must, float(b.v) < 0.05)
		if nxt != String(b.post):
			b.post = nxt
			b.pt = 0.0

## ¿Lo viene a buscar su boyero y ya está cerca? (se levanta para esperarlo)
func _fetched(id: int, at: Vector3) -> bool:
	var who := oxen.guide_of(id)
	if who < 0: return false
	var p: Person = people_sim.people.get_person(who) if people_sim and people_sim.people else null
	return p != null and Vector2(p.position.x - at.x, p.position.z - at.z).length() < FETCH_M   # (la reserva de uno que ya no está no lo tiene de pie)

## ¿Quiere estar echado? (puro): solo en su corral; de noche, sí; de día, el último tramo de cada ciclo
## (cada uno a su tiempo).
static func wants_lie(id: int, t: float, in_pen: bool, hour: float) -> bool:
	if not in_pen: return false
	if hour >= 20.0 or hour < 6.0: return true
	return fposmod(t + float(id) * 47.0, LIE_CYCLE) / LIE_CYCLE >= LIE_FROM

## La postura que sigue (pura): de pie, se echa si quiere y está quieto y nadie lo necesita; echándose,
## termina de echarse (LIE_S); echado, se levanta si tiene que caminar o ya no quiere estar echado;
## levantándose, termina (RISE_S). `t`: cuánto hace que está en la postura.
static func next_posture(post: String, t: float, lie: bool, must_walk: bool, still: bool) -> String:
	match post:
		"echandose": return "echado" if t >= LIE_S else post
		"levantandose": return "pie" if t >= RISE_S else post
		"echado": return "levantandose" if must_walk or not lie else post
	return "echandose" if lie and not must_walk and still else "pie"

## La velocidad hacia `want` (pura): sube a lo sumo ACCEL por segundo y baja a lo sumo DECEL.
static func approach(v: float, want: float, delta: float) -> float:
	return move_toward(v, want, (ACCEL if want > v else DECEL) * delta)

## Un cuadro de giro (puro): el rumbo `yaw` va hacia `target` (rad) con una velocidad de giro `w` que se
## achica al acercarse (TURN_GAIN, hasta TURN_MAX) y que cambia de a poco (TURN_ACCEL): dobla en curva,
## sin latigazos. Devuelve [rumbo, velocidad de giro, lo que le faltaba girar].
static func turn_toward(yaw: float, w: float, target: float, delta: float) -> Array:
	var err := wrapf(target - yaw, -PI, PI)
	var nw := move_toward(w, clampf(err * TURN_GAIN, -TURN_MAX, TURN_MAX), TURN_ACCEL * delta)
	if absf(nw * delta) > absf(err) and signf(nw) == signf(err): nw = err / delta   # no se pasa
	return [wrapf(yaw + nw * delta, -PI, PI), nw, err]

# ── Con el yugo puesto (6b) ─────────────────────────────────────────────────

## Los que lleva un boyero van detrás de él por su rastro; el que soltaron vuelve solo a su lugar.
func _follow(delta: float) -> void:
	for ox in oxen.oxen:
		var id := int(ox.id)
		var who := oxen.leader_of(id)
		var guide: Person = people_sim.people.get_person(who) if who >= 0 and people_sim and people_sim.people else null
		if guide == null:
			if _trails.has(id):   # lo soltaron (lo devolvió, o lo interrumpieron): vuelve solo
				_trails.erase(id)
				_home_pending = true
			continue
		_walks.erase(id)
		if not _trails.has(id): _trails[id] = start_trail(ox.pos, guide.position, _pen_at(ox.pos))
		var tr: Dictionary = _trails[id]
		tr.pts = track(tr.pts, guide.position)
		var total := trail_length(tr.pts)
		# El paso del boyero (lo que crece el rastro), suavizado: el buey arranca y frena con él, sin tirones
		var grown := maxf(total + float(tr.gone) - float(tr.last), 0.0) / maxf(delta, 0.0001)
		tr.last = total + float(tr.gone)
		tr.gv = lerpf(float(tr.gv), grown, 1.0 - exp(-delta / GUIDE_SMOOTH))
		var b := _body(id)
		var v := follow_speed(total - LEAD_M - float(tr.s), float(tr.gv))
		tr.s = _move(ox, b, tr.pts, float(tr.s), v, delta)
		_trim(tr)

## El rastro al ponerle el yugo (puro): desde donde está el buey hasta el boyero; si está adentro del
## corral, por el medio de la tranquera.
static func start_trail(at: Vector3, guide: Vector3, pen: Dictionary) -> Dictionary:
	var pts := PackedVector3Array([at])
	if not pen.is_empty():
		var g: Array = Oxen.gate_points(pen)
		pts.append(g[1])
		pts.append(g[0])
	pts.append(guide)
	return {"pts": pts, "s": 0.0, "gone": 0.0, "last": trail_length(pts), "gv": 0.0}

## El rastro con el boyero donde está ahora (puro): la punta lo sigue cuadro a cuadro (así el rastro no
## crece a saltos) y cada SAMPLE_M queda fijo un punto.
static func track(pts: PackedVector3Array, guide: Vector3) -> PackedVector3Array:
	var n := pts.size()
	if n >= 2 and Vector2(pts[n - 1].x - pts[n - 2].x, pts[n - 1].z - pts[n - 2].z).length() < SAMPLE_M:
		pts[n - 1] = guide
	elif Vector2(guide.x - pts[n - 1].x, guide.z - pts[n - 1].z).length() > 0.001:
		pts.append(guide)
	return pts

## La velocidad que quiere el buey detrás de su boyero (pura). `gap`: los metros de rastro que le faltan
## para quedar a LEAD_M de él (negativo si ya está encima); `guide_v`: el paso del boyero. Va a su paso
## más lo que le falta (FOLLOW_GAIN), a lo sumo CATCH_UP, y nunca más rápido de lo que puede frenar antes
## de pasarse.
static func follow_speed(gap: float, guide_v: float) -> float:
	if gap <= 0.0: return 0.0
	return minf(minf(guide_v + gap * FOLLOW_GAIN, CATCH_UP), sqrt(2.0 * DECEL * gap))

static func trail_length(pts: PackedVector3Array) -> float:
	var n := 0.0
	for i in range(1, pts.size()): n += Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
	return n

## El punto a `m` metros del principio del rastro (puro).
static func point_at(pts: PackedVector3Array, m: float) -> Vector3:
	var left := maxf(m, 0.0)
	for i in range(1, pts.size()):
		var seg := Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
		if left <= seg and seg > 0.0: return pts[i - 1].lerp(pts[i], left / seg)
		left -= seg
	return pts[pts.size() - 1]

## Dónde queda `p` en el camino (puro): los metros desde el principio del punto del camino más cerca de
## él, buscando solo entre `from` y `to` (para no saltar a otra parte de un camino que da la vuelta).
static func project(pts: PackedVector3Array, p: Vector3, from: float, to: float) -> float:
	var best := maxf(from, 0.0)
	var best_d := INF
	var at := 0.0
	for i in range(1, pts.size()):
		var a := Vector2(pts[i - 1].x, pts[i - 1].z)
		var ab := Vector2(pts[i].x, pts[i].z) - a
		var seg := ab.length()
		if at + seg >= from and at <= to and seg > 0.0:
			var k := clampf((Vector2(p.x, p.z) - a).dot(ab) / (seg * seg), 0.0, 1.0)
			var m := clampf(at + k * seg, from, to)
			var q := a + ab * ((m - at) / seg)
			var d := q.distance_squared_to(Vector2(p.x, p.z))
			if d < best_d:
				best_d = d
				best = m
		at += seg
	return best

## Lo de atrás del rastro que ya no hace falta (más de 3 m detrás del buey) se tira.
func _trim(tr: Dictionary) -> void:
	var pts: PackedVector3Array = tr.pts
	while pts.size() > 2:
		var seg := Vector2(pts[1].x - pts[0].x, pts[1].z - pts[0].z).length()
		if float(tr.s) - seg < 3.0: break
		pts.remove_at(0)
		tr.s = float(tr.s) - seg
		tr.gone = float(tr.gone) + seg
	tr.pts = pts
