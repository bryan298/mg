class_name PeopleSim
extends Node
## El bucle de la gente (docs/ALDEANOS.md, 3.1 y 3.3; regla 11 de ARQUITECTURA): UN recorrido
## por todas las personas, con el tiempo de juego del cuadro.
##   - Cada uno ejecuta su plan paso a paso (Plan); al terminarlo, decide otro (Decider).
##   - Caminar: el camino se pide con presupuesto (PathQueue) y se anda gastando distancia
##     (PathWalk). Sin física; la altura la pone quien dibuja.
##   - Lejos de la cámara PIENSA cada FAR_EVERY cuadros (decidir, esperar), con todo el tiempo
##     juntado (SimStep.Lod). CAMINAR, en cambio, avanza en todos los cuadros para todos: si
##     no, de lejos se veían a tirones (quietos 7 cuadros y un salto). Lo que sobra al llegar
##     se guarda para cuando piense: mismo resultado que cerca.
## Los caminos no se guardan: al cargar, quien estaba yendo a algún lado lo vuelve a pedir.
## Cada camino queda atado al plan y al paso que lo pidió (`_key`): uno que llega tarde de la
## fila, o el de un plan que ya cambió, se descarta. Cambiar el plan de alguien desde afuera
## pasa por `interrupt`, que limpia lo que estaba haciendo (docs/ALDEANOS.md, 3.3).

const PATH_BUDGET_US: int = 2000
## El rato que esperó su camino en la fila se le devuelve al plan cuando llega, hasta tanto (s de juego).
## Sin esto la espera se contaba en CUADROS: a ×30 un cuadro es 1 s de juego y a ×120 son 4, y con unos
## 40 caminos por día la gente quedaba parada el 8 % del día a ×30 y un tercio a ×120 (el mismo código dio
## 21 muertos a ×30 y 39 a ×120, 5-dic; la regla 11 dice que la velocidad no cambia nada)
const PATH_CREDIT_MAX: float = 12.0
const FAR_DIST: float = 90.0       ## más lejos que esto de la cámara, piensa menos seguido
const FAR_EVERY: int = 8           ## cada cuántos cuadros piensa lo lejano (GDD)
const ARRIVE_SLACK: float = 3.0    ## un camino que termina más lejos que esto del destino no llega
const NEED_STEP: float = 0.5       ## cada cuántos s de juego se aplican las necesidades
const JOBS_EVERY: float = 6.0      ## cada cuántos s de juego se revisan los puestos (y en el acto si algo cambió)
const HOMES_EVERY: float = 30.0    ## cada cuántos s de juego se revisa quién vive dónde (10c; y cuando cambian los puestos o la gente)

signal jobs_changed(changes: Array)   ## [[persona, puesto viejo, puesto nuevo]] (Jobs.assign)
signal homes_changed(changes: Array)  ## [[persona, casa vieja, casa nueva]] (Homes.plan; -1: la carpa)
signal arrow_shot(from: Vector3, to: Vector3, hit: bool, flight: float)   ## la flecha del cazador (12b), para el dibujo

var people: People = null
var terrain: TerrainData = null
var nav: NavBuilder = null         ## quien busca los caminos (find_path, por teselas)
var map := RID()
var camp := Vector3.ZERO
var running := false               ## arranca cuando la malla de navegación está lista
var queue := PathQueue.new()
## Cómo se piden los caminos: (desde, hasta) → puntos. Las pruebas ponen uno propio.
var query: Callable
var sync_paths := false            ## las pruebas: el camino llega en el acto (sin la fila)
var _sim_t: float = 0.0            ## los segundos de juego que lleva esta simulación (no se guarda: solo mide esperas)
var _asked_at := {}                ## id → _sim_t de cuando pidió su camino
var _path_credit := {}             ## id → s de juego que esperó su camino y se le devuelven al plan (PATH_CREDIT_MAX)
var camera: Node3D = null          ## para el LOD; sin cámara, todos cerca
## El campamento (paso 8.1): las pilas, el agua ([{uso, mira, nombre}]) y las entradas de las
## carpas. Sin campamento (las pruebas viejas), nadie come, toma ni duerme en carpa.
var stocks: Stocks = null
var water: Array = []
var tents: Array = []
var mantas: Array = []       ## sin carpas (8-dic): los lugares de las mantas (CampPlanner.mantas)
var _manta := {}             ## persona → índice en `mantas` (la primera libre, al pedirla; se suelta al tener casa)
var harvest: Harvest = null        ## lo que marcó el jugador para cosechar (paso 9.1)
var sites: Sites = null            ## las obras que puso el jugador (paso 9.2)
var fields: Fields = null          ## los campos de cultivo (la siembra, docs/SIEMBRA.md)
## Los caminos (13a: los peones apisonan lo planeado; 13b: se camina más rápido por ellos y cada
## viaje largo compara ir derecho con ir por la red, RoadRoutes)
var roads: Roads = null:
	set(v):
		if roads and roads.changed.is_connected(_on_roads_changed): roads.changed.disconnect(_on_roads_changed)
		roads = v
		_roads_any = -1
		if roads: roads.changed.connect(_on_roads_changed)
var _roads_any := -1               ## ¿hay algo hecho en la red? (-1: hay que mirar)
var _routes := {}                  ## id → {key, ruta, etapa, hasta, primero}: el viaje que va por los caminos (dos pedidos a la navegación)
const ROUTE_MIN_M: float = 25.0    ## un viaje más corto que esto va derecho (ni se mira la red)

func _on_roads_changed(_id: int) -> void:
	_roads_any = -1
var weather_state = null           ## el clima de verdad (WeatherState), para el frío (paso 8.2)
var air_c: float = 15.0            ## la temperatura del aire ahora (Climate.air), para la barra de arriba
var _weather := {}
var _cold_job_said := {}   ## edificio → el día que avisó que con la helada alguien no va a su puesto (R-08)
var frame: int = 0
const LIMIT_EVERY: float = 0.25    ## cada cuánto se revisan las metas por edificio (el margen tapa la demora)
var _limit_t := 0.0
var stats := {"decisions": 0, "paths": 0, "path_us": 0, "unreachable": 0, "wet": 0, "samples": 0, "step_us": 0, "steps": 0, "interrupts": 0, "stale": 0, "hurt": 0, "deaths": 0, "meals": 0, "drinks": 0, "sleeps": 0, "urgent": 0, "harvested": 0, "delivered": 0, "hauled": 0, "built": 0, "barrows": 0, "oxen": 0, "buried": 0}
var unreachable_log: Array = []    ## los últimos que no llegaron: {id, adonde, quedo} (para avisar)
var _walks := {}                   ## id → {key, walk}: el camino del paso "ir" de ahora
var wall_lines: Array = []         ## los tramos de empalizada terminados [[a, b], …] (7-dic, Walls): nadie los atraviesa
var _on_wall := {}                 ## persona → true: estaba sobre la línea cuando se terminó el muro (sale para cualquier lado)
var _wall_hits := {}               ## persona → [paso, cuántas veces seguidas chocó con un muro]
const WALL_HITS_MAX: int = 3       ## a la tercera, deja ese destino y decide otra cosa

## Los muros terminados cambiaron (7-dic): quien quedó parado sobre uno nuevo sale para el lado que le quede.
func set_wall_lines(lines: Array) -> void:
	var old := wall_lines.map(func(l): return str(l))
	var fresh := lines.filter(func(l): return not old.has(str(l)))   # solo los nuevos: el que estaba plantado junto a uno viejo no se suelta
	wall_lines = lines
	if people == null or fresh.is_empty(): return
	for p in people.all():
		if Walls.near(p.position, fresh, Walls.THICK * 0.5 + 0.3): _on_wall[p.id] = true
var _waiting := {}                 ## id → la clave del paso que pidió el camino que está en la fila
var _serial := {}                  ## id → cuántos planes lleva (la mitad de la clave)
var _lods := {}                    ## id → SimStep.Lod
var _speed_day: int = -1           ## el día en que se calcularon las velocidades
var _age_day: int = -1             ## el último día que tiró la vejez (aparte: `people.changed` reinicia el de arriba)
var _fails := {}                   ## id → destinos seguidos a los que el camino no llegaba
var jobs_dirty := true             ## algo cambió (una obra terminada, un cupo): repartir los puestos ya
var _jobs_t := 0.0
var _barrows_synced := false        ## las carretillas en la mano, anotadas en Sites (10·2): al cargar, o si cambia la gente
var oxen: Oxen = null              ## los bueyes (10·3b): quién lleva a cuál
var deaths: Deaths = null          ## los muertos (11.5·4): el cuerpo queda donde murió, hasta que lo entierran
var wildlife: Wildlife = null      ## la fauna (12a): las presas del cazador y sus cuerpos (12b)
var wildlife_run: WildlifeRun = null
var burials := Burials.new()       ## quién lleva a qué muerto y qué lugar del cementerio se está cavando (11.5·4c; no se guarda)
var _gloom := false                ## la aldea con muertos sin enterrar y sin cementerio (11.5·4d; Mourning.village_gloom)
var _gloom_t := 0.0
var _stall_t := 0.0
var _stall_warned := {}            ## "puesto:lo que falta" → el día que se avisó (una vez por día)
var _stall_primed := false         ## ya pasó la primera vuelta (la de cargar la partida, que no avisa)
var _last_left := -1.0             ## cuándo se fue la última familia (11.5·6; no se guarda: al cargar, la pausa arranca de nuevo)
var _woken := {}                   ## mercader → el plan con que se lo despertó (no se lo vuelve a cortar con el mismo plan)
const STALL_EVERY: float = 2.0     ## cada cuánto se mira si una casa de un puesto quedó baja (10·4b)
var _oxen_synced := false          ## los bueyes con el yugo puesto, anotados en Oxen: al cargar, o si cambia la gente
var _hold_frame := -1              ## lo que esperan los bueyes (Oxen.hold), calculado una vez por cuadro
var _hold := {}
var homes_dirty := true            ## cambiaron los puestos o la gente: revisar quién vive dónde ya (10c)
var _homes_t := 0.0
var world_version: int = 0         ## sube en world_changed() (para revalidar la playa de llegadas: fase 8 de Gemini)
var _water_frame: int = -1         ## cachés por cuadro para _decide (fase 10 de Gemini: evita O(N²) al amanecer)
var _water_cache: Array = []
var _fallen_frame: int = -1
var _fallen_cache: Array = []
var _rescues_frame: int = -1
var _rescues_cache := {}
var _taken_frame: int = -1
var _taken_grid := {}              ## Vector2i(x/40, z/40) → [[Person, Vector3], …]
var _taken_spots := {}             ## person_id → [Vector2i, Array] (entrada viva en _taken_grid)

func setup(p_people: People, p_terrain: TerrainData, p_map: RID, p_camp: Vector3) -> void:
	people = p_people
	terrain = p_terrain
	map = p_map
	camp = p_camp
	if not query.is_valid(): query = _nav_query
	people.changed.connect(_forget)
	people.changed.connect(_cradles_now)
	_cradles_now()
	people.changed.connect(func():
		_speed_day = -1
		homes_dirty = true
		_barrows_synced = false
		_oxen_synced = false)
	people.removed.connect(_forget_one)
	people.removed.connect(func(_id: int): homes_dirty = true)   # quedó una cama libre
	people.added.connect(func(_id: int):
		_speed_day = -1
		homes_dirty = true
		jobs_dirty = true)

func _process(delta: float) -> void:
	if running: step(delta)

## Avanza `delta` segundos de juego.
func step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	frame += 1
	_sim_t += delta
	if sites and int(now_hours()) != _stall_hour:   # una vez por hora de juego: la obra que nadie construye avisa
		_stall_hour = int(now_hours())
		_check_stalled()
		_check_cemetery_full()
	if not _barrows_synced and sites: _sync_barrows()
	if not _oxen_synced and oxen: _sync_oxen()
	for r in queue.process(PATH_BUDGET_US, _person_query, frame):
		var p := people.get_person(r[0])
		var asked: String = _waiting.get(r[0], "")
		_waiting.erase(r[0])
		var waited: float = _sim_t - float(_asked_at.get(r[0], _sim_t))
		_asked_at.erase(r[0])
		if p and asked == _key(p):
			_deliver(p, r[1])
			if _waiting.has(p.id): _asked_at[p.id] = _sim_t - waited   # pidió el segundo pedazo del viaje por el camino: la espera sigue contando
			elif waited > 0.0 and _walks.has(p.id): _path_credit[p.id] = minf(float(_path_credit.get(p.id, 0.0)) + waited, PATH_CREDIT_MAX)
		else:
			stats.stale += 1
			if p and _routes.has(p.id) and String(_routes[p.id].key) != _key(p): _routes.erase(p.id)   # el viaje por el camino de un plan viejo
	var cam := camera.global_position if camera else Vector3.INF
	_weather = Climate.weather_of(weather_state)
	air_c = Climate.air(Clock.day, Clock.hour, _weather)
	if sites:   # la leña de las casas (11a): solo queman las que tienen gente
		var lived := {}
		var homeless := 0
		var staffed := {}
		for p in people.all():
			if p.home >= 0: lived[p.home] = true
			else: homeless += 1
			if p.job >= 0 and Decider.is_laborer(p, Clock.day): staffed[p.job] = int(staffed.get(p.job, 0)) + 1   # quién puede trabajar cada puesto (el reparto, 10·4b)
		sites.occupied = lived
		sites.season = GameClock.season_of(Clock.day)   # desde el otoño las casas guardan para el invierno (5.30)
		sites.staffed = staffed
		sites.homeless = homeless
		sites.burn(delta / GameClock.SECONDS_PER_DAY_HOUR, air_c, Clock.day)
		for d in sites.tend(delta / GameClock.SECONDS_PER_DAY_HOUR, sites.season):   # los animales de corral (7-dic, Livestock)
			var pen := sites.get_site(int(d[0]))
			var animal := String(Livestock.info(String(pen.tipo)).get("especie", "animal"))
			stats["animales_muertos"] = int(stats.get("animales_muertos", 0)) + int(d[1])
			Events.say("Se %s de hambre %s %s %s: no hay %s en el comedero." % ["murió" if int(d[1]) == 1 else "murieron", "una" if int(d[1]) == 1 else str(d[1]), animal + ("" if int(d[1]) == 1 else "s"), Sites.named(String(pen.tipo), "de"), String(Stocks.catalog(String(Livestock.info(String(pen.tipo)).come)).get("nombre", "comida"))], "warning")
		_limit_t += delta
		if _limit_t >= LIMIT_EVERY:   # las metas por edificio (10·1): paran al llegar al tope, vuelven bajo el mínimo
			_limit_t = 0.0
			var hands := {}
			for p in people.all():
				if p.carry != "": hands[p.carry] = int(hands.get(p.carry, 0)) + p.carry_n
			for c in sites.check_limits(stocks, hands):
				if not c[1]: _back_to_work(int(c[0]))
	_bell_t += delta
	if _bell_t >= 0.25:   # la campana (12c-3), cuatro veces por segundo de juego
		_bell_t = 0.0
		_bell_tick()
	if sites:   # las salinas (11d): el sol seca los estanques; la lluvia disuelve la sal
		var day_now := not GameClock.is_night_hour(Clock.hour)
		var w: Dictionary = _weather
		var ter = terrain
		sites.evaporate(delta / GameClock.SECONDS_PER_DAY_HOUR,
			func(s: Dictionary) -> float: return PeopleBalance.salt_rate(day_now, air_c, w, float(ter.soil_at(s.pos.x, s.pos.z).get("salt", 1.0)) if ter else 1.0),
			maxf(float(w.get("rain", 0.0)), float(w.get("snowfall", 0.0))))
	if sites:   # el secadero (10-dic, Drying): el aire frío y seco seca lo colgado; la lluvia y el calor lo arruinan
		var lost := sites.dry_racks(delta / GameClock.SECONDS_PER_DAY_HOUR, air_c, float(_weather.get("rain", 0.0)), float(_weather.get("gale", 0.0)))
		if lost > 0 and stocks: stocks.spoil_elsewhere("pescado_fresco", lost)
		var eels := sites.tend_traps(delta / GameClock.SECONDS_PER_DAY_HOUR, GameClock.season_of(Clock.day), float(_weather.get("rain", 0.0)), now_hours())   # las nasas (10-dic, Traps)
		if eels > 0: stats["anguilas_podridas"] = int(stats.get("anguilas_podridas", 0)) + eels
	if stocks:   # la comida que se pudre (11c): con el calor y la lluvia; bajo techo, la mitad (10a)
		var rot_h := delta / GameClock.SECONDS_PER_DAY_HOUR
		stocks.rot(rot_h, air_c, float(weather_state.wetness) if weather_state else 0.0)
		# lo que no aguanta el agua, en las pilas sin techo (10-dic): con lluvia, mojado o nevando (la nieve no moja: wetness sigue solo a la lluvia)
		stocks.expose(rot_h, PeopleBalance.exposed_wet(_weather, float(weather_state.wetness) if weather_state else 0.0))
		if sites: sites.rot_pantries(rot_h, air_c, stocks.spoil_elsewhere)
	if fields:   # los campos (la siembra): crecen, la helada y la sequía, el cambio de estación
		var ter = terrain
		var ws = weather_state
		fields.tick(delta / GameClock.SECONDS_PER_DAY_HOUR / 24.0, Clock.day, GameClock.season_of(Clock.day),
			float(ws.frost) if ws else 0.0, float(ws.drought) if ws else 0.0,
			func(f: Dictionary) -> float: return float(ter.soil_at(f.pos.x, f.pos.z).get("groundwater", 0.0)) if ter else 0.0,
			soil_ceiling, now_hours() / 24.0)
	_jobs_t += delta
	if sites and (jobs_dirty or _jobs_t >= JOBS_EVERY):   # los puestos (paso 9.3): los cupos y quién va
		jobs_dirty = false
		_jobs_t = 0.0
		var ch := Jobs.assign(people.all(), sites, float(Clock.day))
		if not ch.is_empty():
			homes_dirty = true
			_rethink_idle(ch)
			jobs_changed.emit(ch)
		return_idle_gear()   # el arco y las flechas de quien ya no caza ni vigila (H16-01)
		# Una obra nueva (o una mejora): los que solo iban a esperar a algún lado deciden de nuevo, como con un puesto o una
		# casa nueva (la auditoría del 7-dic: el boyero que se acababa de ir a esperar al campamento se quedaba ahí una hora
		# con la choza nueva puesta, no apartaba el arrastre del buey y los peones se llevaban los troncos a mano)
		var works_now := {}
		for sd in sites.sites:
			if Sites.in_works(sd): works_now[int(sd.id)] = true
		var fresh: bool = works_now.keys().any(func(i): return not _works_seen.has(i))
		_works_seen = works_now
		if fresh: _rethink_idle(people.all().map(func(q): return [q.id]))
	_homes_t += delta
	_gloom_t += delta
	_stall_t += delta
	if sites and _stall_t >= STALL_EVERY:   # el mercader que atiende sale cuando una casa de su radio queda baja (10·4b): no espera a terminar de atender
		_stall_t = 0.0
		wake_merchants()
		check_moods()   # el que piensa irse y el que se va (11.5·6)
		for s in sites.sites:
			if not Market.is_stall(s): continue
			var short := Market.short_of(s, sites, stocks)   # al puesto le falta algo que no hay en las pilas: una vez por día (10·4c)
			var key := "%d:%s" % [int(s.id), short]
			if short != "" and int(_stall_warned.get(key, -1)) != Clock.day:
				_stall_warned[key] = Clock.day
				if _stall_primed: Events.say(Market.short_text(short), "warning")   # la primera vuelta (al cargar) solo anota: no avisa de golpe
		_stall_primed = true
	if _gloom_t >= 1.0:   # cada segundo: hay muertos de la aldea sin enterrar y ningún cementerio (11.5·4d)
		_gloom_t = 0.0
		var gloom := Mourning.village_gloom(deaths, sites)
		if gloom != _gloom:   # a todos, también al bebé en su cuna (no pasa por el paso de las necesidades)
			_gloom = gloom
			for q in people.all(): q.gloom = gloom
	if sites and (homes_dirty or _homes_t >= HOMES_EVERY): rehouse()   # quién vive dónde (10c)
	if Clock.day != _speed_day:   # la velocidad cambia con la edad: una vez por día alcanza
		_speed_day = Clock.day
		for p in people.all(): p.speed = _paced(p, p.walk_speed(Clock.day))
	if _age_day < 0: _age_day = Clock.day   # al arrancar o al cargar: desde hoy
	elif Clock.day != _age_day:   # la vejez (11.5·1): a cada anciano su tirada por los días que pasaron
		var days := clampi(Clock.day - _age_day, 1, GameClock.DAYS_PER_SEASON * 4)
		_age_day = Clock.day
		for p in people.all().duplicate():
			var c := Person.old_age_chance(p.age(float(Clock.day)), float(days))
			if c > 0.0 and p.rng.randf() < c: die(p, "vejez")   # solo tira el que puede (no corre el azar de los demás)
	for p in people.all().duplicate():   # una copia: alguien puede morir en el medio
		if p.health <= 0.0: continue
		var every := 1
		if cam != Vector3.INF and Vector2(p.position.x, p.position.z).distance_to(Vector2(cam.x, cam.z)) > FAR_DIST:
			every = FAR_EVERY
		var lod: SimStep.Lod = _lods.get(p.id)
		if lod == null:
			lod = SimStep.Lod.new(p.id)
			_lods[p.id] = lod
		if every == 1:
			var walked := lod.walked   # lo caminado mientras estaba lejos (si acaba de acercarse)
			lod.walked = 0.0
			think(p, lod.take(delta, frame, 1), walked)
		else:
			var went := _walk_only(p, delta)
			lod.acc += delta - went
			lod.walked += went   # el tiempo caminado cuenta para el hambre, la sed, el frío y el descanso (revisión de Gemini, 8-dic: lejos de la cámara no se gastaba)
			if SimStep.due(frame, lod.slot, every):
				var dt := lod.acc
				var walked := lod.walked
				lod.acc = 0.0
				lod.walked = 0.0
				think(p, dt, walked)
	stats.step_us += Time.get_ticks_usec() - t0
	stats.steps += 1

## Gasta el tiempo juntado de los que piensan cada tantos cuadros (las pruebas).
func flush() -> void:
	for p in people.all():
		var lod: SimStep.Lod = _lods.get(p.id)
		if lod:
			think(p, lod.acc, lod.walked)
			lod.acc = 0.0
			lod.walked = 0.0

## Solo caminar (los que piensan cada tantos cuadros): avanza su camino `delta` segundos y
## devuelve cuánto tiempo gastó en eso (lo que no gastó lo junta para cuando piense).
func _walk_only(p: Person, delta: float) -> float:
	if not p.walking or delta <= 0.0: return 0.0
	var w := _walk_of(p)
	if w == null or w.done(): return 0.0
	var before := p.position
	var st := p.current_step()
	if st.has("presa"): return 0.0   # la caza: la presa puede haberse ido (_prey_moved); lo camina cuando piensa
	var pace: float = p.speed * float(st.get("lento", 1.0)) * float(st.get("corre", 1.0))   # el que huye corre y el que acecha va despacio, también lejos (revisión de Gemini, 8-dic)
	var i0 := w.index
	var rest_t := w.advance_time(delta, pace)   # cada pedazo con su factor (13b: sobre el camino, más rápido)
	# El muro, tramo por tramo de lo que caminó (en un cuadro largo la cuerda cortaba la punta de un muro junto al portón:
	# fase 6 de Gemini, 8-dic)
	var a := before
	for k in range(i0, mini(w.index, w.points.size())):
		if _hits_wall(p, a, w.points[k]): return delta
		a = w.points[k]
	if _hits_wall(p, a, w.position): return delta
	p.position = w.position
	p.walking = not w.done()
	if p.walking: p.heading = w.heading()
	return delta - rest_t

## Cambió lo que tapa el paso y la malla ya está al día (main.gd, fases 3 y 10 de Gemini): el que estaba caminando
## pide de nuevo su camino (si `areas` viene con [[centro, radio], …], solo quienes caminaban cerca de la obra nueva o
## demolida; vacío, todos) y lo que había quedado de lado vuelve a probarse.
func world_changed(areas: Array = []) -> void:
	world_version += 1
	for p in people.all():
		if not _walks.has(p.id) and not _waiting.has(p.id): continue
		if not areas.is_empty() and not _walk_touches_areas(p, areas): continue
		p.walking = false
		_walks.erase(p.id)
		_routes.erase(p.id)
		if _waiting.has(p.id):
			_waiting.erase(p.id)
			queue.cancel(p.id)
	_veto.clear()
	if sites: sites.clear_unreachable()
	if harvest: harvest.clear_unreachable()
	if fields: fields.clear_unreachable()
	if roads: roads.clear_unreachable()   # estas dos habían quedado muertas, abajo del return de _walk_touches_areas (revisión de la fase 10)
	burials.clear_unreachable()

func _walk_touches_areas(p: Person, areas: Array) -> bool:
	var pts := PackedVector3Array()
	if _walks.has(p.id):
		pts = (_walks[p.id].walk as PathWalk).points
	else:
		var st := p.current_step()
		if st.get("k") == "ir":
			var tg := Plan.target(st)
			pts = PackedVector3Array([p.position, Vector3(tg.x, p.position.y, tg.y)])
		else:
			pts = PackedVector3Array([p.position])
	for ar in areas:
		var c: Vector3 = ar[0]
		var rad := float(ar[1])
		if Vector2(p.position.x - c.x, p.position.z - c.z).length_squared() <= rad * rad: return true
		for i in pts.size():
			var q := pts[i]
			if Vector2(q.x - c.x, q.z - c.z).length_squared() <= rad * rad: return true
			if i > 0 and Walls.dist_to(pts[i - 1], q, c) <= rad: return true
	return false

## La empalizada (7-dic): el paso de `from` a `to` atraviesa un muro terminado (Walls.person_blocked). Se queda donde
## estaba, sin ese camino, y pide otro (la malla ya lo rodea, o lo deja junto al muro si no hay salida). true si chocó.
func _hits_wall(p: Person, from: Vector3, to: Vector3) -> bool:
	if wall_lines.is_empty(): return false
	if _on_wall.has(p.id):   # quedó sobre la línea al terminarse: que salga
		if Walls.near(from, wall_lines, Walls.THICK * 0.5 + 0.3): return false
		_on_wall.erase(p.id)
	if not Walls.person_blocked(from, to, wall_lines):
		_wall_hits.erase(p.id)
		return false
	p.position = from
	var key := _key(p)   # el mismo paso choca una y otra vez (la malla le da el mismo camino): deja ese destino (el revisor: quedaba trabado para siempre)
	var n := int(_wall_hits.get(p.id, [key, 0])[1]) + 1 if String(_wall_hits.get(p.id, ["", 0])[0]) == key else 1
	if nav != null and not nav.idle(): n = mini(n, WALL_HITS_MAX - 1)   # la malla todavía no sabe del muro nuevo (se rehornea en 1,5 s): espera, no lo deja (fase 3 de Gemini, 8-dic)
	_wall_hits[p.id] = [key, n]
	if n >= WALL_HITS_MAX:
		_wall_hits.erase(p.id)
		stats["muro_deja"] = int(stats.get("muro_deja", 0)) + 1
		_fail(p)
		return true
	p.walking = false
	_walks.erase(p.id)
	_routes.erase(p.id)
	if _waiting.has(p.id):
		_waiting.erase(p.id)
		queue.cancel(p.id)
	stats["muro"] = int(stats.get("muro", 0)) + 1
	return true

## La persona gasta `dt` segundos de juego en su plan (y decide otro cuando lo termina).
## `walked`: lo que ya caminó lejos de la cámara (_walk_only): cuenta para las necesidades, no para el plan.
func think(p: Person, dt: float, walked: float = 0.0) -> void:
	if dt + walked <= 0.0 or p.health <= 0.0: return
	if p.combat_left > 0.0: p.combat_left = maxf(p.combat_left - dt - walked, 0.0)
	# El bebé (11.5·3): hasta los 2 años está en su cuna, en su casa; no camina ni necesita nada (lo
	# cuidan los suyos). Su plan es quedarse ahí (así nadie lo cuenta como ocioso). A los 2, camina.
	p.in_cradle = Families.is_baby(p, float(Clock.day) + Clock.hour / 24.0)
	if p.in_cradle:
		if not p.mourns.is_empty() or not p.grief.is_empty() or p.gloom != _gloom: refresh_grief(p)   # el luto del bebé también termina (el revisor: quedaba hasta los 2 años, con la cinta en la puerta)
		if p.current_step().get("k") != "esperar":
			var crib := Plan.wait(600.0, "duerme en su cuna")
			crib["cuna"] = true
			p.plan = [crib]
			p.step = 0
		p.step_t = 0.0
		p.walking = false
		var home := _home_of(p)   # con los suyos: si la familia se muda, la cuna y él van a la casa nueva
		if not home.is_empty(): p.position = Sites.door_of(home)
		elif p.home < 0 and sites != null:
			var m := manta_of(p)   # sin casa (la demolieron): junto a los suyos en el campamento (fase 8 de Gemini)
			p.position = m if m != Vector3.INF else camp
		return
	var was_crib := p.current_step()
	if was_crib.get("cuna", false) == true or String(was_crib.get("que", "")) == "duerme en su cuna":   # cumplió 2: deja la cuna y decide (revisión de Gemini, 8-dic: esperaba 30 horas afuera)
		p.plan = []
		p.step = 0
		p.step_t = 0.0
	if p.fallen >= 0.0:   # caído (12c): no hace nada; se desangra hasta que lo levanten
		_bleed(p, dt)
		return
	# Las necesidades (paso 8.1): pasan las horas; sin comer o sin tomar se pierde vida (sin
	# barrita: es hambre, no un enemigo) y la vida vuelve solo comido y tomado. Cambian despacio:
	# se aplican cada NEED_STEP s de juego con el tiempo juntado (el total es el mismo; hacerlo
	# en cada cuadro costaba ~1 ms por cuadro con 300 personas)
	p.need_t += dt + walked
	if p.need_t >= NEED_STEP:
		var hours := p.need_t / GameClock.SECONDS_PER_DAY_HOUR
		p.need_t = 0.0
		var st_now: Dictionary = p.current_step()
		var sleeping := p.resting() or String(st_now.get("k", "")) == "dormir"   # también el que duerme en el suelo (7-dic) y el que está en su manta (8-dic)
		refresh_grief(p)   # el luto de ahora (11.5·4d): baja el ánimo y el paso
		Needs.tick(p, hours, p.walking, sleeping, PeopleBalance.GROUND_REST if st_now.get("suelo", false) == true else 1.0)
		p.mood_avg = Mood.smooth(p.mood_avg, Needs.mood(p), hours)   # el ánimo de días (11.5·6)
		Needs.warm(p, hours, Climate.warmth_rate(felt_of(p)))   # el frío (paso 8.2)
		_sickness_tick(p, hours, sleeping)   # 12f: el frío juntado, el resfrío y que se le pase
		var harm := Needs.harm(p, hours)
		if not harm.is_empty():   # de una vez, con la causa que más daño hizo (fase 15 de Gemini, R-09: con el orden fijo hambre, sed, frío, el que pasó 8 h helado moría "de sed" con el pozo a mano)
			var total := 0.0
			var worst := ""
			for cause in harm:
				total += float(harm[cause])
				if worst == "" or float(harm[cause]) > float(harm[worst]): worst = cause
			hurt(p, total, worst)
			if p.health <= 0.0: return
		if p.health < PeopleBalance.HEALTH_MAX:
			var care := Healing.heal_factor(p.treated_until, p.treated_herbs, float(Clock.day) + Clock.hour / 24.0, String(p.current_step().get("k", "")) == "paciente")   # la curandera (12d)
			p.health = minf(p.health + Needs.heal_per_hour(p, sleeping) * hours * care, PeopleBalance.HEALTH_MAX)
		if p.wounded and p.health >= 95.0: p.wounded = false   # sanó
		p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))   # cansado, más lento (y enfermo: _paced)
		if _urgent(p):
			stats.urgent += 1
			interrupt(p)
	# Lo que esperó su camino en la fila, se lo devuelve al plan (no a las necesidades: esas ya corrieron)
	var credit: float = float(_path_credit.get(p.id, 0.0))
	if credit > 0.0: _path_credit.erase(p.id)
	for s in SimStep.split(dt + credit):
		var left := s
		var guard := 0
		while left > 0.0 and guard < 8 and p.health > 0.0:   # un paso puede terminar a mitad del tiempo: sigue con el próximo (un muerto no: el revisor)
			guard += 1
			var wf := work_factor(p)   # desanimado o desesperado, el trabajo va un poco más lento (11.5·6); caminar, no
			left = _run(p, left * wf) / wf
		if p.health <= 0.0: return
	if p.carry.begins_with("presa_") and wildlife:   # el cuerpo al hombro va con él (12b; al cargar la partida queda donde iba)
		for c in wildlife.carcasses.values():
			if int(c.por) == p.id: c.pos = p.position
	if (frame + p.id) % 8 == 0:   # el control de "nadie en el agua", cada 8 cuadros por persona
		stats.samples += 1
		if terrain and terrain.is_water(p.position.x, p.position.z): stats.wet += 1

## Corre el paso de ahora con `t` segundos; devuelve lo que sobró si lo terminó.
## Los pasos que se pueden hacer donde quedó aunque el camino no haya llegado (los demás, _far_step). Rescatar,
## refugiarse, vigilar y cazar miran la distancia ellos mismos.
const FAR_OK := ["ir", "esperar", "comer", "partir", "ponerse", "equipar", "pelear", "caido", "cazar", "refugiarse", "rescatar", "vigilar"]

## El paso al que el camino no dejó llegar (fase 3 de Gemini, 8-dic: dormía "adentro" en medio del campo, tomaba de una
## pila del otro lado del agua, curtía desde la orilla). Dormir y reposar, en el suelo donde quedó, a la vista y sin el
## abrigo de la casa; abrigarse, nada; lo demás se deja (lo que lleva vuelve, _fail) y decide de nuevo.
func _far_step(p: Person, st: Dictionary, t: float) -> float:
	st.erase("lejos")
	stats["lejos"] = int(stats.get("lejos", 0)) + 1
	match String(st.k):
		"dormir", "reposar":
			st.erase("raso")
			st["suelo"] = true
			return t
		"abrigarse":
			_next(p)
			return t
		"tomar":   # la pila que no alcanza: por un rato, para él no existe (Decider.food_pile; fase 5 de Gemini)
			_veto_for(p.id, "p%d" % SaveGame.whole(st, "pila", -1))
	_fail(p)
	var pause := Plan.wait(FAR_PAUSE_S, "no llega: el camino no da")   # un rato antes de decidir de nuevo (el revisor: pedía caminos sin parar)
	pause["pausa"] = true
	_set_plan(p, [pause])
	return t

func _run(p: Person, t: float) -> float:
	if p.step >= p.plan.size():
		_decide(p)
		return t
	var st: Dictionary = p.plan[p.step]
	if st.get("lejos", false) == true and not String(st.k) in FAR_OK: return _far_step(p, st, t)
	match st.k:
		"ir":
			var w := _walk_of(p)
			if w == null:
				if _waiting.get(p.id, "") != _key(p): _ask_path(p, st)
				w = _walk_of(p)
				if w == null: return 0.0   # esperando el camino: el tiempo pasa parado
			if st.has("presa") and _prey_moved(st):   # la caza (12b): la presa huyó o se fue: el paso "cazar" vuelve a mirar
				_next(p)
				return t
			var pace: float = p.speed * float(st.get("lento", 1.0)) * float(st.get("corre", 1.0))
			var before := p.position
			var rest_t := w.advance_time(t, pace)   # cada pedazo con su factor (13b: sobre el camino, más rápido)
			if _hits_wall(p, before, w.position): return 0.0   # la empalizada (7-dic): ahí no se pasa; pide otro camino
			p.position = w.position
			p.walking = not w.done()
			if p.walking:
				p.heading = w.heading()
				return 0.0
			_walks.erase(p.id)
			if Vector2(p.position.x, p.position.z).distance_to(Plan.target(st)) > ARRIVE_SLACK:
				stats.unreachable += 1
				unreachable_log.append({"id": p.id, "adonde": Plan.target(st), "quedo": Vector2(p.position.x, p.position.z), "puntos": w.points.size()})
				if unreachable_log.size() > 20: unreachable_log.pop_front()
			_next(p)
			return rest_t
		"esperar":
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)
			return t - need
		"tomar":   # agarra la ración (la suya si la reservó; si no, una libre)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var pile := SaveGame.whole(st, "pila", -1)
			# Que sea la pila de cuando lo decidió (7-dic, el revisor): una partida guardada antes de que un edificio sumara pilas (el
			# granero con lo ahumado) corre los índices de las que se crearon después; si en ese índice hay otra pila, no se agarra
			# de ella: decide de nuevo. Plan.take siempre guarda el centro de la pila en mx/mz.
			if stocks and pile >= 0 and pile < stocks.piles.size() and st.has("mx") and Vector2(float(stocks.piles[pile].centro.x) - SaveGame.num(st, "mx"), float(stocks.piles[pile].centro.z) - SaveGame.num(st, "mz")).length() > 1.0:
				_fail(p)
				return t - need
			var want := SaveGame.whole(st, "n", 1)
			var kind: String = stocks.piles[pile].tipo if stocks and pile >= 0 and pile < stocks.piles.size() else ""
			if not st.has("n") and _eats_next(p): want = PeopleSim.meal_portions(Needs.value(p, Needs.SATIETY), kind)   # para comer: las que lo llenan, todas de una vez en la pila (6-dic)
			var got := stocks.take_n(pile, p.id, want) if kind != "" else 0
			if got <= 0:   # no quedaba: decide otra cosa
				_fail(p)
				return t - need
			p.carry = kind
			p.carry_n = got
			_next(p)
			return t - need
		"llenar":   # llena el balde en el pozo o en el lago para su casa (10b)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if p.carry != "":
				_fail(p)
				return t - need
			p.carry = "agua"
			p.carry_n = PeopleBalance.WATER_CARRY
			p.water_lake = bool(st.get("lago", false))   # 12f
			_next(p)
			return t - need
		"despensa":   # saca una ración de la despensa de su casa para comerla (10a)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var kind := SaveGame.text(st, "tipo")
			if st.has("n"):   # el mercader carga del puesto lo que lleva a una casa (10·4b)
				var lake0 := Sites.lake_water_of(sites.get_site(SaveGame.whole(st, "casa", -1))) if sites and kind == "agua" else 0
				var got := sites.withdraw(SaveGame.whole(st, "casa", -1), kind, SaveGame.whole(st, "n", 1)) if sites and p.carry == "" else 0
				if kind == "agua" and sites and got > 0:   # 12f: el balde es "del lago" si la mayor parte de lo que sacó era del lago (el revisor)
					p.water_lake = (lake0 - Sites.lake_water_of(sites.get_site(SaveGame.whole(st, "casa", -1)))) * 2 > got
				if got <= 0:
					_fail(p)   # al puesto ya no le quedaba: decide otra cosa
					return t - need
				p.carry = kind
				p.carry_n = got
				_next(p)
				return t - need
			if p.carry != "" or sites == null or not sites.take_food(SaveGame.whole(st, "casa", -1), kind, p.id):
				_fail(p)   # ya no quedaba: decide otra cosa
				return t - need
			p.carry = kind
			p.carry_n = 1
			if _eats_next(p):   # hasta llenarse (6-dic): las que hacen falta, de la misma despensa, si quedan
				var more := PeopleSim.meal_portions(Needs.value(p, Needs.SATIETY), kind) - 1
				while more > 0 and sites.take_food(SaveGame.whole(st, "casa", -1), kind, p.id):
					p.carry_n += 1
					more -= 1
			_next(p)
			return t - need
		"rastrillar":   # rastrilla un saco de sal de los estanques y lo lleva en la mano (11d)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if p.carry != "" or sites == null or not sites.rake(SaveGame.whole(st, "obra", -1), p.id):
				_fail(p)   # la lluvia la disolvió, o la salina ya no está
				return t - need
			stocks.harvested("sal", 1)
			p.carry = "sal"
			p.carry_n = 1
			_next(p)
			return t - need
		"partir":   # parte ahí mismo el tronco que acaba de talar: la leña queda en la mano y la lleva a su pila (paso 11)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			if p.carry != "madera" or sites == null or sites.get_site(site_id).is_empty():
				_fail(p)
				return t - need
			var logs := maxi(p.carry_n, 1)   # lo que trae en la mano (hoy un árbol da un tronco: el revisor)
			stocks.converted("madera", logs, "leña", PeopleBalance.SPLIT_GIVES * logs)
			p.carry = "leña"
			p.carry_n = PeopleBalance.SPLIT_GIVES * logs
			stats["split"] = stats.get("split", 0) + 1
			_next(p)
			return t - need
		"campo":   # trabaja su franja: arar, sembrar o cosechar (la siembra; lo cosechado queda en la mano)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var f: Dictionary = fields.get_field(SaveGame.whole(st, "campo", -1)) if fields else {}
			var task := SaveGame.text(st, "tarea")
			var cells := SaveGame.whole(st, "celdas", 1)
			if fields: fields.release(p.id)
			if f.is_empty() or Farming.next_task(f, GameClock.season_of(Clock.day), stocks.seed_of(Farming.planned(f)) if stocks else 0.0) != task:
				_fail(p)   # el campo ya no pide eso (lo terminó otro, cambió la estación, se acabó la semilla)
				return t - need
			if task == "sembrar" and stocks:
				stocks.take_seed(Farming.planned(f), Farming.seed_need(f, Farming.planned(f)) * float(cells) / float(Farming.cell_count(f)))
			if task == "cosechar":
				var soil: float = float(fields.soil_of(f, soil_ceiling).valor)
				var h := Farming.harvest_cells(f, cells, soil, now_hours() / 24.0)
				var keep: int = mini(int(h.semilla), int(h.n))
				if stocks: stocks.add_seed(String(h.cultivo), float(keep))
				if int(h.n) - keep > 0:
					p.carry = String(h.da)
					p.carry_n = int(h.n) - keep
					if stocks: stocks.harvested(p.carry, p.carry_n)
				if h.terminado: fields.soil_add(f, float(h.suelo), soil_ceiling)
				stats["harvested_field"] = stats.get("harvested_field", 0) + int(h.n)
			else:
				Farming.work_on(f, task, cells)
			fields.changed.emit(int(f.id))
			stats["field_" + task] = stats.get("field_" + task, 0) + cells
			_next(p)
			return t - need
		"trillar":   # trilla en la era la gavilla que trae: queda grano en la pila de la granja (la siembra)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			if p.carry != "gavilla" or sites == null or sites.get_site(site_id).is_empty():
				_fail(p)
				return t - need
			var own := -1
			for i in stocks.piles.size():
				if int(stocks.piles[i].get("obra", -1)) == site_id and stocks.piles[i].tipo == "grano": own = i
			stocks.converted("gavilla", p.carry_n, "grano", PeopleBalance.THRESH_GIVES * p.carry_n)
			stocks.deposit_at(own, "grano", PeopleBalance.THRESH_GIVES * p.carry_n)
			stats["threshed"] = stats.get("threshed", 0) + p.carry_n
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"taller":   # trabaja en la mesa del taller (Crafts): lo que trae se vuelve lo que da, en la pila del taller
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			var rc: Dictionary = Crafts.recipe_for(String(s.get("tipo", "")), p.carry) if not s.is_empty() else {}   # la de lo que trae (el ahumadero tiene dos)
			var n_de := int(rc.get("n_de", 1))
			if rc.is_empty() or String(s.get("estado", "")) != "lista" or (Crafts.needs_input(rc) and (p.carry != String(rc.de) or p.carry_n < n_de)):
				_fail(p)   # el taller ya no está, o no trae lo que pide: lo que lleva vuelve a la pila (en _drop)
				return t - need
			if Crafts.short_of_fuel(rc, int(s.get("combustible", 0))):   # alguien gastó la leña del horno en el medio: lo que trae vuelve
				_fail(p)
				return t - need
			if Crafts.needs_fuel(rc): s["combustible"] = int(s.get("combustible", 0)) - int(rc.get("n_con", 1))
			var out_kind := String(rc.a)
			var own := -1
			for i in stocks.piles.size():
				if int(stocks.piles[i].get("obra", -1)) == site_id and stocks.piles[i].tipo == out_kind: own = i
			if Crafts.needs_input(rc):
				stocks.converted(String(rc.de), n_de, out_kind, int(rc.n_a))
				if p.carry_n > n_de: stocks.put_back(p.carry, p.carry_n - n_de, p.position)   # lo que sobró vuelve
				p.carry = ""
				p.carry_n = 0
			var made := int(rc.n_a)
			if not Crafts.needs_input(rc):   # la cantera, el barrero y la mina sacan: es lo producido, de su yacimiento (7-dic, Deposits)
				if Deposits.kind_of(String(s.tipo)) != "":
					var yi := sites.deposits.bind(s)
					made = sites.deposits.take(yi, made)
					if made <= 0:
						_fail(p)   # se agotó en el medio: decide otra cosa (dice por qué)
						return t - need
					if yi >= 0 and int(sites.deposits.list[yi].queda) <= 0:   # se terminó ahora: un aviso, una vez
						stats["yacimientos_agotados"] = int(stats.get("yacimientos_agotados", 0)) + 1
						Events.say(Deposits.exhausted_text(Deposits.kind_of(String(s.tipo))), "warning")
						sites.changed.emit(site_id)   # la mina se ve agotada (SitesView._show_mine)
				stocks.harvested(out_kind, made)
			stocks.deposit_at(own, out_kind, made)
			stats["crafted"] = int(stats.get("crafted", 0)) + made
			stats["hecho_" + String(s.tipo)] = int(stats.get("hecho_" + String(s.tipo), 0)) + made   # por taller (el jugador emulado mide que cada uno funcione)
			_next(p)
			return t - need
		"vigilar":   # la torre de vigía (8-dic, Watchtower): arriba, mira alrededor y le tira al lobo o al jabalí que entre en su alcance
			var tower: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if tower.is_empty() or String(tower.estado) != "lista" or Sites.demolishing(tower):
				_next(p)
				return t
			if _flat(p.position, Watchtower.ladder(tower)) > ARRIVE_SLACK + 1.0:   # no llegó a la escalera: no sube de un salto (revisión de Gemini, 8-dic)
				_next(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			var used := minf(t, need)
			st["tiro"] = minf(float(st.get("tiro", 0.0)) + used, Hunting.DRAW_S)
			if float(st.tiro) >= Hunting.DRAW_S and wildlife:
				var prey := Watchtower.target(tower, wildlife)
				st["apunta"] = prey >= 0   # el dibujo: con algo a tiro, tensa el arco (PeopleView.hunt_pose)
				if prey >= 0:
					st.tiro = 0.0
					_tower_shot(p, tower, prey)
			if not Archery.armed(p):   # sin flechas o se le rompió el arco: baja a buscar más
				_next(p)
				return t - used
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)
			return t - need
		"equipar":   # el cazador se cuelga el arco o llena el carcaj con lo que trae en la mano (7-dic, Archery): sale de las pilas
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			match p.carry:
				"arco":
					p.bow_shots = Archery.BOW_SHOTS
					stocks.consumed("arco", 1)
					if p.carry_n > 1: stocks.put_back("arco", p.carry_n - 1, p.position)
				"flechas":
					var put := mini(p.carry_n, maxi(Archery.QUIVER - p.arrows, 0))
					p.arrows += put
					stocks.consumed("flechas", put)
					if p.carry_n - put > 0: stocks.put_back("flechas", p.carry_n - put, p.position)
				_:
					_fail(p)
					return t - need
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"corral":   # el gallinero y el corral de cabras (7-dic, Livestock): junta lo que dan o echa comida al comedero
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			if s.is_empty() or String(s.get("estado", "")) != "lista" or not Livestock.is_pen(String(s.tipo)):
				_fail(p)
				return t - need
			var sp := Livestock.info(String(s.tipo))
			match SaveGame.text(st, "accion"):
				"recoger":   # los huevos o la leche a su pila (es lo producido)
					var kind := String(sp.da)
					var own := -1
					for i in stocks.piles.size():
						if int(stocks.piles[i].get("obra", -1)) == site_id and String(stocks.piles[i].tipo) == kind: own = i
					var n := int(floor(float(s.get("producto", 0.0))))
					if own >= 0: n = mini(n, maxi(Crafts.FULL - int(stocks.piles[own].n), 0))
					if n <= 0:
						_fail(p)
						return t - need
					s["producto"] = float(s.get("producto", 0.0)) - float(n)
					stocks.harvested(kind, n)
					stocks.deposit_at(own, kind, n)
					stats["hecho_" + String(s.tipo)] = int(stats.get("hecho_" + String(s.tipo), 0)) + n
				"alimentar":   # lo que trae, al comedero (sale de las pilas: lo comen los animales)
					if p.carry != String(sp.come):
						_fail(p)
						return t - need
					s["comedero"] = float(s.get("comedero", 0.0)) + float(p.carry_n)
					stocks.consumed(p.carry, p.carry_n)
					stats["comida_animales"] = int(stats.get("comida_animales", 0)) + p.carry_n
					p.carry = ""
					p.carry_n = 0
			sites.changed.emit(site_id)
			_next(p)
			return t - need
		"nasa":   # las nasas (10-dic, Traps): saca las anguilas a su pila o la remienda con el lino que trae
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			if s.is_empty() or String(s.get("estado", "")) != "lista" or not bool(Sites.BUILDINGS[s.tipo].get("nasa", false)):
				_fail(p)
				return t - need
			match SaveGame.text(st, "accion"):
				"revisar":   # lo de adentro, a su pila: recién ahí es comida (como los huevos del gallinero)
					var own := -1
					for i in stocks.piles.size():
						if int(stocks.piles[i].get("obra", -1)) == site_id and String(stocks.piles[i].tipo) == "anguila": own = i
					var room := Crafts.FULL - (int(stocks.piles[own].n) if own >= 0 else 0)
					var n := Traps.collect(s, room)
					if n <= 0:
						_fail(p)
						return t - need
					stocks.harvested("anguila", n)
					stocks.deposit_at(own, "anguila", n)
					stats["hecho_nasa"] = int(stats.get("hecho_nasa", 0)) + n
				"reparar":   # el lino que trae se gasta en el mimbre
					if p.carry != "lino" or p.carry_n < Traps.REPAIR_LINO or not Traps.broken(s):
						_fail(p)   # lo que trae vuelve a la pila (en _drop)
						return t - need
					Traps.repair(s)
					stocks.consumed("lino", Traps.REPAIR_LINO)
					if p.carry_n > Traps.REPAIR_LINO: stocks.put_back("lino", p.carry_n - Traps.REPAIR_LINO, p.position)
					p.carry = ""
					p.carry_n = 0
			sites.changed.emit(site_id)
			_next(p)
			return t - need
		"secadero":   # el secadero (10-dic, Drying): cuelga el pescado fresco que trae o descuelga la tanda seca
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			if s.is_empty() or String(s.get("estado", "")) != "lista" or not bool(Sites.BUILDINGS[s.tipo].get("secadero", false)):
				_fail(p)
				return t - need
			match SaveGame.text(st, "accion"):
				"colgar":   # el pescado sale de la pila y queda en los palos (cuenta en `colgado`: Sites.stored_food)
					if p.carry != "pescado_fresco" or Drying.phase(s) != "cargando":
						_fail(p)   # lo que trae vuelve a la pila (en _drop)
						return t - need
					var put := mini(p.carry_n, Drying.LOAD - int(s.get("colgado", 0)))
					s["colgado"] = int(s.get("colgado", 0)) + put
					if p.carry_n - put > 0: stocks.put_back("pescado_fresco", p.carry_n - put, p.position)
					p.carry = ""
					p.carry_n = 0
				"descolgar":   # lo colgado se vuelve pescado seco, en su pila (la conservación: fresco usado, seco producido)
					if Drying.phase(s) != "seco":
						_fail(p)
						return t - need
					var hung := int(s.get("colgado", 0))
					var dried := Drying.yield_of(s)
					var own := -1
					for i in stocks.piles.size():
						if int(stocks.piles[i].get("obra", -1)) == site_id and String(stocks.piles[i].tipo) == "pescado_seco": own = i
					stocks.converted("pescado_fresco", hung, "pescado_seco", dried)
					stocks.deposit_at(own, "pescado_seco", dried)
					Drying.clear(s)
					stats["crafted"] = int(stats.get("crafted", 0)) + dried
					stats["hecho_secadero"] = int(stats.get("hecho_secadero", 0)) + dried
			sites.changed.emit(site_id)
			_next(p)
			return t - need
		"carbonera":   # la carbonera (7-dic, Charcoal): apila la leña que trae, la prende, la vigila o la abre
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			if s.is_empty() or String(s.get("estado", "")) != "lista" or not bool(Sites.BUILDINGS[s.tipo].get("carbonera", false)):
				_fail(p)
				return t - need
			var now := now_hours()
			match SaveGame.text(st, "accion"):
				"apilar":   # la leña sale de las pilas y queda en el montículo (cuenta en `carga` hasta que se abre)
					if p.carry != "leña" or Charcoal.phase(s, now) != "cargando":
						_fail(p)   # lo que trae vuelve a la pila (en _drop)
						return t - need
					var put := mini(p.carry_n, Charcoal.LOAD - int(s.get("carga", 0)))
					s["carga"] = int(s.get("carga", 0)) + put
					s.erase("abierta")
					if p.carry_n - put > 0: stocks.put_back("leña", p.carry_n - put, p.position)
					p.carry = ""
					p.carry_n = 0
				"prender":
					if Charcoal.phase(s, now) != "lista":
						_fail(p)
						return t - need
					s["arde_hasta"] = now + Charcoal.BURN_H
				"abrir":   # la leña del montículo se vuelve carbón, en su pila (la conservación: leña usada, carbón producido)
					if Charcoal.phase(s, now) != "hecha":
						_fail(p)
						return t - need
					var load := int(s.get("carga", 0))
					var bags := Charcoal.yield_of(load)
					var own := -1
					for i in stocks.piles.size():
						if int(stocks.piles[i].get("obra", -1)) == site_id and String(stocks.piles[i].tipo) == "carbon": own = i
					stocks.converted("leña", load, "carbon", bags)
					stocks.deposit_at(own, "carbon", bags)
					s["carga"] = 0
					s.erase("arde_hasta")
					s["abierta"] = true
					stats["crafted"] = int(stats.get("crafted", 0)) + bags
					stats["hecho_carbonera"] = int(stats.get("hecho_carbonera", 0)) + bags
			sites.changed.emit(site_id)
			_next(p)
			return t - need
		"cargar_horno":   # deja la leña adentro del horno del taller (5.23): cuenta como quemada (la leña cuadra)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			var rc: Dictionary = {}   # la receta que guarda lo que trae (7-dic: en la arquería, la del arco pide lino y la de las flechas nada)
			if not s.is_empty():
				for r in Crafts.recipes(String(s.get("tipo", ""))):
					if Crafts.needs_fuel(r) and String(r.con) == p.carry: rc = r
			if rc.is_empty() or not Crafts.needs_fuel(rc) or p.carry != String(rc.con):
				_fail(p)
				return t - need
			var put := mini(p.carry_n, Crafts.FUEL_CAP - int(s.get("combustible", 0)))
			s["combustible"] = int(s.get("combustible", 0)) + put
			if String(rc.con) == "leña": sites.burned += float(put)
			else: stocks.consumed(String(rc.con), put)   # la sal de la quesería (7-dic): sale de las pilas al guardarla
			if p.carry_n - put > 0: stocks.put_back(p.carry, p.carry_n - put, p.position)
			p.carry = ""
			p.carry_n = 0
			stats["fuel"] = int(stats.get("fuel", 0)) + put
			_next(p)
			return t - need
		"guardar_sal":   # deja la bolsa de sal adentro del saladero (11e)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			if p.carry != "sal" or sites == null or sites.get_site(site_id).is_empty():
				_fail(p)
				return t - need
			sites.store_salt(site_id, p.carry_n)
			stocks.consumed("sal", p.carry_n)
			stats["salt_stored"] = stats.get("salt_stored", 0) + p.carry_n
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"salar":   # sala en la mesa el pescado fresco que trae: queda pescado salado en la pila del saladero (11e)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var site_id := SaveGame.whole(st, "obra", -1)
			var s := sites.get_site(site_id) if sites else {}
			if p.carry != "pescado_fresco" or s.is_empty():
				_fail(p)
				return t - need
			var cfg: Dictionary = Sites.BUILDINGS[s.tipo].get("sala", {})
			var n := sites.use_salt(site_id, p.carry_n)
			if n > 0:
				var own := -1
				for i in stocks.piles.size():
					if int(stocks.piles[i].get("obra", -1)) == site_id and stocks.piles[i].tipo == String(cfg.get("a", "pescado")): own = i
				stocks.converted("pescado_fresco", n, String(cfg.get("a", "pescado")), n)
				stocks.deposit_at(own, String(cfg.get("a", "pescado")), n)
				stats["salted"] = stats.get("salted", 0) + n
			var left := p.carry_n - n
			p.carry = ""
			p.carry_n = 0
			if left > 0: stocks.put_back("pescado_fresco", left, p.position)   # si otro gastó la sal: lo que no se saló vuelve
			_next(p)
			return t - need
		"guardar":   # guarda en su casa la leña que trae; lo que no entra vuelve a la pila (11a)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if sites: sites.release(p.id)   # ya no viene en camino
			if PeopleBalance.is_fuel(p.carry) and sites:   # leña o carbón (7-dic)
				var put := sites.store_fuel(SaveGame.whole(st, "casa", -1), p.carry, p.carry_n)
				if put < p.carry_n: stocks.put_back(p.carry, p.carry_n - put, p.position)   # a la pila más cerca, no a la primera
				stats["stocked"] = stats.get("stocked", 0) + put
				p.carry = ""
				p.carry_n = 0
			elif p.carry == "agua" and sites:   # el agua (10b): lo que no entra se tira
				stats["water"] = stats.get("water", 0) + sites.store_water(SaveGame.whole(st, "casa", -1), p.carry_n, p.water_lake)
				p.water_lake = false
				p.carry = ""
				p.carry_n = 0
			elif stocks and stocks.is_food(p.carry) and sites:   # la despensa (10a): lo que no entra vuelve a la pila más cerca
				var put := sites.store_food(SaveGame.whole(st, "casa", -1), p.carry, p.carry_n)
				if put < p.carry_n: stocks.put_back(p.carry, p.carry_n - put, p.position)
				stats["pantry"] = stats.get("pantry", 0) + put
				p.carry = ""
				p.carry_n = 0
			_next(p)
			return t - need
		"comer":
			if p.carry == "":
				_next(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var ate: String = p.carry
			var seconds := SaveGame.whole(st, "mas", 0) > 0   # la segunda o tercera de la misma sentada
			Needs.eat(p, ate, not seconds)   # una sentada es una comida para la variedad (el revisor; H16-09)
			stats.meals += 1
			if stocks: stocks.mark_eaten(ate)
			if sites and p.home >= 0 and not seconds: sites.note_meal(p.home, ate, float(Clock.day) + Clock.hour / 24.0)   # la variedad de la casa (5.23)
			p.carry_n -= 1
			# Hasta llenarse (6-dic, decisión del usuario, como Farthest Frontier): la que sigue de las que agarró
			if p.carry_n > 0 and Needs.value(p, Needs.SATIETY) < PeopleBalance.MEAL_FULL:
				st["mas"] = SaveGame.whole(st, "mas", 0) + 1
				p.step_t = maxf(SaveGame.num(st, "s") - PeopleBalance.EAT_MORE_S, 0.0)   # la que sigue, más rápido
				return t - need
			if p.carry_n > 0 and stocks: stocks.put_back(ate, p.carry_n, p.position)   # ya lleno: la que sobró vuelve a la pila (no se pierde)
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"beber":
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var from_lake := bool(st.get("lago", false))
			if st.has("casa"):   # el agua de su casa (10b)
				var got_w: int = sites.take_water_from(SaveGame.whole(st, "casa", -1), p.id) if sites else -1
				if got_w < 0:   # ya no quedaba
					_fail(p)
					return t - need
				from_lake = got_w == 1
			Needs.drink(p)
			stats.drinks += 1
			var src := ("casa_" if st.has("casa") else "") + ("lago" if from_lake else "pozo")   # 12f: de dónde sale cada trago
			stats["tragos_" + src] = int(stats.get("tragos_" + src, 0)) + 1
			if sickness and from_lake and p.sick == "" and p.age(float(Clock.day)) >= Sickness.AGE_FROM and Sickness.catches_from_drink(true, Sickness.roll(Game.seed, p.id, "trago", int(now_hours() * 60.0) + SaveGame.whole(st, "mas", 0))):
				fall_sick(p, Sickness.DYSENTERY, "tomó agua de su casa, traída del lago" if st.has("casa") else "tomó agua del lago")
			# Hasta llenarse (6-dic, decisión del usuario): otro trago, si sigue con sed y queda agua (el balde ya está arriba)
			var sips := SaveGame.whole(st, "mas", 0)
			if sips + 1 < PeopleBalance.DRINK_MAX and Needs.value(p, Needs.THIRST) < PeopleBalance.DRINK_FULL and (not st.has("casa") or (sites and sites.water_free(SaveGame.whole(st, "casa", -1)) > 0)):   # el agua que reservó otro, no (fase 5 de Gemini, 8-dic)
				st["mas"] = sips + 1
				p.step_t = maxf(SaveGame.num(st, "s") - PeopleBalance.SIP_S, 0.0)
				return t - need
			_next(p)
			return t - need
		"trabajar":   # tala, pica o junta lo marcado (9.1); al terminar se lo lleva
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var got := harvest.take(SaveGame.whole(st, "nodo", -1), p.id, Clock.day, st.has("oficio"), now_hours()) if harvest else {}
			if got.is_empty():   # otro llegó antes o lo desmarcaron
				_fail(p)
				return t - need
			p.carry = got.da
			p.carry_n = got.n
			stocks.harvested(got.da, got.n)
			stats.harvested += 1
			_maybe_hurt(p, String(got.da))
			if p.health <= 0.0: return 0.0   # la herida lo mató: no sigue con su plan (el revisor)
			_next(p)
			return t - need
		"plantar":   # replantar: deja un retoño en el lugar talado (si otro ya plantó ahí, nada)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if harvest and harvest.plant(SaveGame.whole(st, "nodo", -1), Clock.day, p.id): stats["plantados"] = int(stats.get("plantados", 0)) + 1
			_next(p)
			return t - need
		"dejar":
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if sites: sites.release(p.id)   # lo que traía al granero (10c) ya llegó
			var to_pile := SaveGame.whole(st, "pila", -1)   # la del almacén o el granero (5.35); deposit_at cae en la más cerca si no es de lo que lleva
			var drop_i: int = to_pile if to_pile >= 0 and to_pile < stocks.piles.size() and String(stocks.piles[to_pile].tipo) == p.carry else (stocks.drop_pile(p.carry, p.position, false) if stocks and p.carry != "" else -1)
			# Cuenta como producción del puesto solo lo que deja SU gente (el revisor: el peón que cosechaba lo marcado y lo
			# dejaba en la pila del leñador sumaba como si lo hubiera talado el leñador)
			var own_drop: bool = drop_i >= 0 and int(stocks.piles[drop_i].get("obra", -2)) == p.job
			if p.carry != "" and stocks and stocks.deposit_at(drop_i, p.carry, p.carry_n, own_drop):   # deja donde llegó, aunque se haya llenado mientras caminaba
				stats.delivered += 1
				p.carry = ""
				p.carry_n = 0
			_next(p)
			return t - need
		"entregar":   # deja el material en la obra (9.2)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if p.carry != "" and sites and sites.deliver(SaveGame.whole(st, "obra", -1), p.carry, p.carry_n, p.id):
				stats.hauled += 1
				var left := p.carry_n - sites.last_taken   # con la carretilla puede sobrar (la obra ya tenía casi todo): vuelve a su pila
				if left > 0 and stocks: stocks.put_back(p.carry, left, p.position)
				p.carry = ""
				p.carry_n = 0
			else:   # la obra ya no lo necesitaba: vuelve a la pila (en _drop) y decide otra cosa
				_fail(p)
				return t - need
			_next(p)
			return t - need
		"cazar":   # se acerca, acecha y le tira con el arco (12b)
			return _hunt(p, st, t)
		"pelear":   # se defiende del lobo con lo que tiene en la mano (12c)
			return _fight(p, st, t)
		"refugiarse":   # adentro de la casa hasta que los lobos se vayan (12c)
			if p.step_t == 0.0 and st.has("x") and Vector2(p.position.x - SaveGame.num(st, "x"), p.position.z - SaveGame.num(st, "z")).length() > 4.0:
				if st.has("campana"): _bell_failed[p.id] = now_hours()   # no se le vuelve a mandar a esa puerta enseguida (el revisor)
				_fail(p)   # no llegó a la puerta: a la intemperie no se esconde (el revisor)
				return t
			if st.has("campana"):   # por la campana (12c-3): adentro mientras suene
				if sites and sites.ringing(SaveGame.whole(st, "campana", -1)):
					if Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT or Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT:
						_bell_out[p.id] = now_hours()   # con hambre o sed sale a comer y a tomar: un rato no se lo vuelve a mandar adentro (el revisor: se moría adentro)
						_next(p)
						return t
					p.step_t += t
					return 0.0
				_next(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if wildlife_run and (wildlife_run.hunted(p.id) or wildlife_run.danger_at(p.position, -8.0)):   # todavía hay lobos cerca de la puerta
				_eat_drink_inside(p)   # en su casa: de lo guardado, sin salir
				# Con hambre o sed fuertes sale igual (como con la campana; la revisión de Gemini, 8-dic: una casa al lado de
				# una guarida no se vaciaba nunca y el refugiado se moría de sed adentro)
				if not wildlife_run.hunted(p.id) and (Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT or Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT):   # con uno acechándolo, no (el revisor)
					_next(p)
					return t - need
				p.step_t = maxf(SaveGame.num(st, "s") - 6.0, 0.0)
				return 0.0
			if sites and sites.ringing_bell() >= 0:   # suena la campana: se queda (sin salir y volver a entrar: el revisor)
				st["campana"] = sites.ringing_bell()
				return 0.0
			_next(p)
			return t - need
		"llenar_tinas":   # vuelca el balde en las tinas de la curtiduría (12e)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var s: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if p.carry != "agua" or s.is_empty():
				_fail(p)
				return t - need
			s["agua_tinas"] = mini(int(s.get("agua_tinas", 0)) + 1, Clothing.WATER_CAP)   # un balde por viaje (sumaba los tragos: el abrigo costaba medio balde)
			p.water_lake = false
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"curtir":   # raspa la piel en el caballete, la remoja en las tinas y cose el abrigo (12e)
			var need: float = SaveGame.num(st, "s") - p.step_t
			var s: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if p.step_t == 0.0 and (s.is_empty() or p.carry != "piel" or int(s.get("agua_tinas", 0)) < Clothing.WATER_PER_COAT):
				if p.carry == "piel" and stocks: stocks.put_back("piel", p.carry_n, p.position)   # sin agua o sin la obra: la piel vuelve
				p.carry = ""
				p.carry_n = 0
				_fail(p)
				return t
			if t < need:
				p.step_t += t
				return 0.0
			s["agua_tinas"] = maxi(int(s.get("agua_tinas", 0)) - Clothing.WATER_PER_COAT, 0)
			var left := p.carry_n - 1
			p.carry = ""
			p.carry_n = 0
			if stocks:
				var own := -1
				for i in stocks.piles.size():
					if int(stocks.piles[i].get("obra", -1)) == int(s.id) and stocks.piles[i].tipo == "abrigo": own = i
				stocks.deposit_at(own if own >= 0 else stocks.drop_pile("abrigo", s.pos), "abrigo", 1)
				stocks.converted("piel", 1, "abrigo", 1)
				if left > 0: stocks.put_back("piel", left, p.position)
			stats["abrigos"] = int(stats.get("abrigos", 0)) + 1
			_next(p)
			return t - need
		"ponerse":   # se pone el abrigo que agarró de la pila (12e)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if not Clothing.GARMENTS.has(p.carry):
				_fail(p)
				return t - need
			var put_on := float(Clock.day) + Clock.hour / 24.0 + float(Clothing.GARMENTS[p.carry])
			match p.carry:   # el abrigo de piel (12e), la ropa de lino y los zapatos (5.23)
				"abrigo": p.coat_until = put_on
				"ropa": p.tunic_until = put_on
				"zapatos": p.shoes_until = put_on
			if stocks: stocks.consumed(p.carry, 1)   # sale de la cuenta del pueblo: lo tiene puesto
			if p.carry_n > 1 and stocks: stocks.put_back(p.carry, p.carry_n - 1, p.position)
			p.carry = ""
			p.carry_n = 0
			stats["vestidos"] = int(stats.get("vestidos", 0)) + 1
			_next(p)
			return t - need
		"tocar_campana":   # tira de la soga (12c-3): la campana se balancea mientras toca
			var bell := SaveGame.whole(st, "obra", -1)
			var s: Dictionary = sites.get_site(bell) if sites else {}
			if s.is_empty() or not sites.ringing(bell) or (p.step_t == 0.0 and Vector2(p.position.x - Sites.ring_spot(s).x, p.position.z - Sites.ring_spot(s).z).length() > 2.5):
				if not s.is_empty(): s["tocando"] = false
				_next(p)   # ya pasó, o no llegó a la soga
				return t
			s["tocando"] = true
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			s["tocando"] = false
			s["tocada"] = true   # recién ahora: si lo cortaban antes, la campana quedaba sonando y muda (el revisor)
			_next(p)   # tocó: ahora se mete él también (_bell_tick)
			return t - need
		"caido":   # tendido (12c): lo corre _bleed
			return 0.0
		"reposar":   # en cama, herido (12c): se repone más rápido (está adentro)
			if p.step_t == 0.0: _lie_around_camp(p, st)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)
			return t - need
		"curarse":   # sentado a la mesa de la curandera, espera que lo cure (12d)
			if p.treated_until > float(Clock.day) + Clock.hour / 24.0 or Clock.hour >= Healing.CARE_UNTIL + 1.5:   # ya lo curó, o se hace de noche y ella no viene (el revisor: quedaba sentado hasta la madrugada)
				_next(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)   # no vino: se va (y volverá a decidir)
			return t - need
		"paciente":   # en una cama de la curandera (12d): se repone cuidado; adentro
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			_next(p)
			return t - need
		"curar":   # la curandera cura la herida (12d): con una hierba si tiene
			var who := people.get_person(SaveGame.whole(st, "paciente", -1))
			var hut_id := SaveGame.whole(st, "obra", -1)
			var hut: Dictionary = sites.get_site(hut_id) if sites else {}
			if who == null or hut.is_empty() or not String(who.current_step().get("k", "")) in ["curarse", "paciente"] or SaveGame.whole(who.current_step(), "obra", -2) != hut_id:
				_fail(p)   # se fue o ya no está
				return t
			if p.step_t == 0.0 and Vector2(who.position.x - p.position.x, who.position.z - p.position.z).length() > 4.5:
				_fail(p)   # su camino no llegó: desde lejos no se cura (el revisor)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var herbs := 0
			if stocks:
				var pile := stocks.drop_pile("hierbas", hut.pos)
				if pile >= 0 and int(stocks.piles[pile].n) > 0:
					herbs = stocks.take_n(pile, p.id, 1)
					if herbs > 0: stocks.consumed("hierbas", herbs)
			who.treated_until = float(Clock.day) + Clock.hour / 24.0 + Healing.TREATED_DAYS
			who.treated_herbs = herbs > 0
			if who.sick != "":   # enfermo (12f): con la cura se le pasa antes (con hierbas, la mitad de lo que le quedaba)
				who.sick_until = Sickness.treated(who.sick_until, float(Clock.day) + Clock.hour / 24.0, herbs > 0)
				stats["atendidos"] = int(stats.get("atendidos", 0)) + 1
				Events.say("%s atiende a %s: %s%s." % [p.name.get_slice(" ", 0), who.name.get_slice(" ", 0), Sickness.KINDS[who.sick].nombre, " (con hierbas)" if herbs > 0 else ""], "info")
			stats["curados"] = int(stats.get("curados", 0)) + 1
			_next(p)
			return t - need
		"huerta":   # junta un atado de hierbas de su huerta (12d)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				# Si alguien se sienta a su mesa, deja la huerta (mira cada segundo: no recorre la gente en cada cuadro)
				if floorf(p.step_t + t) > floorf(p.step_t) and not _patients_of(SaveGame.whole(st, "obra", -1)).is_empty():
					_next(p)
					return t
				p.step_t += t
				return 0.0
			var hut: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if not hut.is_empty() and stocks:
				var pile := stocks.drop_pile("hierbas", hut.pos)
				if pile >= 0:
					stocks.deposit_at(pile, "hierbas", 1)
					stocks.harvested("hierbas", 1)
					stats["hierbas"] = int(stats.get("hierbas", 0)) + 1
			_next(p)
			return t - need
		"rescatar":   # levanta al caído y se lo carga al hombro (12c)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var who := people.get_person(SaveGame.whole(st, "herido", -1))
			if who == null or who.fallen < 0.0 or who.carried_by >= 0 or p.carry != "" or Vector2(who.position.x - p.position.x, who.position.z - p.position.z).length() > 3.0:   # desde lejos no (el camino no llegó: el revisor)
				if who != null and who.fallen >= 0.0 and who.carried_by < 0 and p.carry == "": _veto_for(p.id, "h%d" % who.id)   # este no llega: que vaya otro (fase 3 de Gemini, 8-dic: iba y volvía sin parar)
				_fail(p)
				return t - need
			who.carried_by = p.id
			p.carry = "herido"
			p.carry_n = 1
			p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
			Events.say("%s levantó a %s y %s lleva a la cama más cerca." % [p.name.get_slice(" ", 0), who.name.get_slice(" ", 0), "la" if who.sex == "f" else "lo"], "info")
			_next(p)
			return t - need
		"acostar":   # lo acuesta en su cama (12c): ya está a salvo, se repone
			var who := people.get_person(SaveGame.whole(st, "herido", -1))
			if who == null or who.carried_by != p.id or p.carry != "herido":
				_fail(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			who.carried_by = -1
			who.fallen = -1.0
			who.position = p.position
			var hut_id := SaveGame.whole(st, "casa", -1)
			var hut: Dictionary = sites.get_site(hut_id) if sites and hut_id >= 0 else {}
			if not hut.is_empty() and bool(Sites.BUILDINGS[hut.tipo].get("cura", false)) and SaveGame.whole(st, "cama", -1) >= 0:   # en una cama de la curandera (12d)
				_set_plan(who, [Plan.patient(hut_id, SaveGame.whole(st, "cama", 0), REST_S, "se repone en la choza de la curandera")])
			else:
				var lay := Plan.rest(REST_S, "repone sus heridas en " + (bed_name(who) if hut_id < 0 or hut_id == who.home or hut.is_empty() else Sites.named(String(hut.tipo))))
				if hut_id < 0: lay["raso"] = true   # sin casa: en su manta, a la vista (8-dic)
				else: lay["casa"] = hut_id   # la casa donde lo acostaron (shelter_of: su abrigo es el de esa)
				_set_plan(who, [lay])
			p.carry = ""
			p.carry_n = 0
			p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
			stats["rescatados"] = int(stats.get("rescatados", 0)) + 1
			_next(p)
			return t - need
		"cargar_presa":   # se carga al hombro la presa cazada (12b)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var cid := SaveGame.whole(st, "presa", -1)
			var c: Dictionary = wildlife.carcasses.get(cid, {}) if wildlife else {}
			if c.is_empty() or int(c.por) >= 0 or p.carry != "":
				_fail(p)
				return t - need
			if _flat(p.position, c.pos) > 2.5 and st.get("fue", false) != true:   # lo cazó desde lejos: primero va hasta la presa (fase 6 de Gemini, 8-dic: se la cargaba a 18 m y el cuerpo se le aparecía al lado)
				st["fue"] = true
				p.step_t = 0.0
				p.plan.insert(p.step, Plan.go_to(c.pos, "va hasta " + String(st.get("que", "la presa")).trim_prefix("se carga ").trim_suffix(" al hombro")))
				return t - need
			if _flat(p.position, c.pos) > 2.5:   # fue y no llegó (del otro lado del agua): la deja, y por un rato no la vuelve a elegir (el revisor: iba y volvía sin fin)
				_veto_for(p.id, "c%d" % cid)
				_fail(p)
				return t - need
			c.por = p.id
			c.mesa = -1
			p.carry = "presa_" + (("ciervo" if bool(c.macho) else "cierva") if String(c.especie) == "ciervo" else String(c.especie))
			p.carry_n = 1
			p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
			_next(p)
			return t - need
		"carnear":   # en la mesa de su cabaña: carne a la pila y la piel apilada (12b)
			var cid := SaveGame.whole(st, "presa", -1)
			var c: Dictionary = wildlife.carcasses.get(cid, {}) if wildlife else {}
			var site_id := SaveGame.whole(st, "obra", -1)
			var s: Dictionary = sites.get_site(site_id) if sites else {}
			if p.step_t == 0.0:   # recién llega: la deja en la mesa
				if c.is_empty() or s.is_empty() or not (int(c.por) == p.id or (int(c.por) < 0 and int(c.get("mesa", -1)) == site_id)):
					_fail(p)
					return t
				c.por = -1
				c.mesa = site_id
				c.pos = Sites.table_of(s)
				c.yaw = float(s.yaw) + PI * 0.5
				if p.carry.begins_with("presa_"):
					p.carry = ""
					p.carry_n = 0
					p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if not c.is_empty():
				var got := Hunting.yield_of(String(c.especie))
				wildlife.butchered(cid)
				if stocks:
					for kind in ["carne", "piel"]:
						var n := int(got.get(kind, 0))
						if n <= 0: continue
						var pile := stocks.drop_pile(kind, s.pos) if not s.is_empty() else -1
						stocks.deposit_at(pile, kind, n)   # sin pila en la cabaña, a la más cerca (no se pierde)
						stocks.harvested(kind, n)   # la carne es comida nueva: entra en la cuenta de las raciones (el año emulado: "no cuadran")
				stats["carneados"] = int(stats.get("carneados", 0)) + 1
			_next(p)
			return t - need
		"levantar":   # se carga al hombro el cuerpo de un muerto (11.5·4c)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var dead_id := SaveGame.whole(st, "muerto", -1)
			var rec: Dictionary = deaths.get_dead(dead_id) if deaths else {}
			if rec.is_empty() or int(rec.tumba) != -1 or Deaths.carried(rec) or burials.carrier_of(dead_id) != p.id or p.carry != "":
				_fail(p)   # ya lo enterraron, se lo llevó otro, o se cargó la partida a mitad de camino
				return t - need
			p.carry = "cuerpo"
			p.carry_n = int(round(Deaths.body_scale(rec) * 100.0))   # para el dibujo: el de un chico es más chico
			deaths.carry(dead_id, true)
			_next(p)
			return t - need
		"enterrar":   # cava la tumba y lo entierra, o lo echa en la fosa común (11.5·4c)
			var need: float = SaveGame.num(st, "s") - p.step_t
			var dead_id := SaveGame.whole(st, "muerto", -1)
			var site_id := SaveGame.whole(st, "obra", -1)
			var plot := SaveGame.whole(st, "lugar", -1)
			var rec: Dictionary = deaths.get_dead(dead_id) if deaths else {}
			var s: Dictionary = sites.get_site(site_id) if sites else {}
			if p.step_t == 0.0:   # recién llega: que se pueda todavía; deja el cuerpo atravesado a los pies y abre la fosa
				var ok: bool = p.carry == "cuerpo" and not rec.is_empty() and int(rec.tumba) == -1 and not s.is_empty() and String(s.estado) == "lista" and not Sites.demolishing(s) and burials.carrier_of(dead_id) == p.id   # lo que se desarma, no: lo nota al llegar, no después de cavar (fase 6 de Gemini, 8-dic)
				if ok and plot >= 0:
					ok = sites.open_grave(site_id, plot, dead_id)
					if ok:
						var laid := Burials.laid_spot(s, plot)
						deaths.carry(dead_id, false, laid[0], float(laid[1]))
						p.carry = ""
						p.carry_n = 0
				elif ok:
					ok = int(s.get("cuerpos", 0)) < Sites.FOSA_CAP
				if not ok:
					_fail(p)   # el lugar lo tomó otro, la fosa se llenó, o el cementerio ya no está: lo deja donde está
					return t
			if t < need:
				p.step_t += t
				return 0.0
			if rec.is_empty() or s.is_empty() or int(rec.tumba) != -1 or burials.carrier_of(dead_id) != p.id or (plot < 0 and not sites.throw_in_pit(site_id)):
				_fail(p)   # ya lo enterró otro, o se cargó la partida y no era suyo: nunca dos veces (el revisor)
				return t - need
			p.carry = ""
			p.carry_n = 0
			deaths.bury(dead_id, plot if plot >= 0 else Deaths.PIT, float(Clock.day) + Clock.hour / 24.0, site_id)
			if plot >= 0: sites.changed.emit(site_id)   # la fosa abierta pasa a tumba fresca
			burials.release(p.id)
			stats.buried += 1
			if not bool(rec.get("enemigo", false)): Events.say(Burials.buried_text(String(rec.get("nombre", "alguien"))), "info")
			_next(p)
			return t - need
		"carretilla":   # saca o deja la carretilla del depósito o el granero (10·2)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var bs: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if SaveGame.text(st, "accion") == "tomar":
				if bs.is_empty() or not sites.barrows.take(bs, p.id):   # no quedaba (se la llevó otro, o se canceló): decide otra cosa
					_fail(p)
					return t - need
				p.barrow = int(bs.id)
				stats.barrows += 1
			else:
				if sites: sites.barrows.give_back(p.id)
				p.barrow = -1
			_next(p)
			return t - need
		"buey":   # le pone o le saca el yugo a un buey del corral (10·3b)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var ox_id := SaveGame.whole(st, "buey", -1)
			if SaveGame.text(st, "accion") == "tomar":
				if oxen == null or not oxen.take(ox_id, p.id):   # ya no estaba (se lo llevó otro, se canceló): decide otra cosa
					_fail(p)
					return t - need
				p.ox = ox_id
				stats.oxen += 1
			else:
				if oxen: oxen.give_back(p.id)
				p.ox = -1
			p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))   # con el buey, a su paso
			_next(p)
			return t - need
		"apisonar":   # un tramo de camino (13a): el rato entero y queda apisonado
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if roads and roads.work(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), p.id, harvest.gone if harvest else {}, SaveGame.num(st, "a", -1.0)):
				stats["tamped"] = stats.get("tamped", 0) + 1
			_next(p)
			return t - need
		"piedra_camino":   # deja la piedra al borde del tramo que se mejora (13c)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var took := 0
			if p.carry == "piedra" and roads: took = roads.deliver_stone(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), p.id, p.carry_n, SaveGame.num(st, "a", -1.0))
			if took <= 0:   # el tramo ya no la pedía (se quitó, se canceló, se partió): vuelve a la pila (en _drop)
				_fail(p)
				return t - need
			stats["road_stone"] = int(stats.get("road_stone", 0)) + took
			if p.carry_n - took > 0 and stocks: stocks.put_back("piedra", p.carry_n - took, p.position)   # con la carretilla puede sobrar
			p.carry = ""
			p.carry_n = 0
			_next(p)
			return t - need
		"construir":
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			if sites and sites.work(SaveGame.whole(st, "obra", -1), SaveGame.num(st, "s"), p.id):
				stats.built += 1
				_maybe_hurt(p, "")   # solo si de verdad construyó (el revisor)
				if p.health <= 0.0: return 0.0
			_next(p)
			return t - need
		"abrigarse":   # adentro hasta entrar en calor (o el rato máximo: después decide de nuevo)
			p.step_t += t
			_eat_drink_inside(p)   # con hambre o sed fuertes, de lo guardado en la casa, sin salir
			# En su casa fría y sin leña abriga poco: si apareció leña en alguna pila, sale a buscarla
			# en vez de seguir el rato entero (paso 11: la leñera tala lejos y la leña llega a media tarde)
			var futile := p.step_t >= PeopleBalance.WARM_RECHECK_S and _cold_home_with_wood_out(p)
			if futile or warmed_up(p, p.step_t, SaveGame.num(st, "s", PeopleBalance.WARM_UP_MAX_S)):
				stats["warmed"] = stats.get("warmed", 0) + 1
				_next(p)
			return 0.0
		"dormir":   # en su cama, o en el suelo donde está, hasta que esté descansado (o la sed o el hambre lo despierten)
			if p.step_t == 0.0: _lie_around_camp(p, st)
			p.step_t += t
			if Decider.wakes(p, _food_left(p), has_water(p)) or (Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and _cold_home_with_wood_out(p)):   # helado en la casa sin fuego, con leña en alguna pila: a buscarla (fase 13 de Gemini: se helaba dormido)
				stats.sleeps += 1
				_next(p)
			return 0.0
	_next(p)   # un paso que no se entiende se saltea
	return t

## Calentándose adentro de su casa, con hambre o sed fuertes: come o toma de lo guardado ahí, sin salir
## y sin dejar de calentarse (el invierno del enfermo, 5-dic: se
## calentaba en su choza hasta morir de sed con agua adentro, y otra llevaba leña ocho horas con la sed
## en cero). Que el helado salga a comer o tomar NO sirve: afuera se termina de congelar (se probó: con
## esa regla murieron de frío en cinco semillas que no tenían muertos).
const INSIDE_M: float = 4.0        ## a cuánto de la puerta cuenta como adentro de la casa

## ¿Ya se calentó lo que hacía falta? (8-dic, decidido por el usuario) Con WARM_ENOUGH, sí. Pasado el rato de siempre
## (`cap`): en la carpa o en una casa sin fuego, sí (lo de antes); junto a su fuego se queda hasta WARM_ENOUGH, salvo que
## tenga sed o hambre fuertes y adentro no haya qué (sale con WARM_TO_GO_OUT, calor para ir y volver), o el tope.
func warmed_up(p: Person, spent: float, cap: float) -> bool:
	var warmth := Needs.value(p, Needs.WARMTH)
	if warmth >= PeopleBalance.WARM_ENOUGH: return true
	# Con sed o hambre fuertes y nada adentro, sale apenas tiene calor para ir y volver, aunque no haya pasado el rato
	# (H16-02 de la fase 16 de Gemini, 10-dic: el rato iba primero y Nuño se murió de hambre adentro, con calor 75 y
	# 1.518 raciones en las pilas)
	if _by_own_fire(p) and _needs_outside(p) and warmth >= _warmth_to_go_out(p): return true
	if spent < cap: return false
	if not _by_own_fire(p) or spent >= cap * PeopleBalance.WARM_HEARTH_MAX: return true
	if _needs_outside(p): return warmth >= _warmth_to_go_out(p)
	return false

## El calor para salir de su casa a buscar lo que falta: WARM_TO_GO_OUT, o menos si es agua y el agua queda cerca (le alcanza
## con volver a la puerta con FREEZING: ir, sacar el balde, tomar y volver). 10-dic, las aldeas de la tanda: Fermina (4242)
## se murió de sed junto al fuego, con el pozo a 8 m de su puerta, porque salía recién con 55 y llegó con 0.
func _warmth_to_go_out(p: Person) -> float:
	var need := PeopleBalance.WARM_TO_GO_OUT
	if sites == null or Needs.value(p, Needs.THIRST) >= PeopleBalance.URGENT or sites.water_free(p.home) > 0: return need
	var home := sites.get_site(p.home)
	var ws := _water_sources()
	if home.is_empty() or ws.is_empty(): return need
	var door := Sites.door_of(home)
	var w: Vector3 = Decider.nearest_water(ws, door).uso
	var now_d := float(Clock.day) + Clock.hour / 24.0
	var walk := minf(Decider.outdoor_rate(p, air_c, _weather, now_d, true), 0.0)
	var still := minf(Decider.outdoor_rate(p, air_c, _weather, now_d, false), 0.0)
	var meters := 2.0 * Vector2(w.x - door.x, w.z - door.z).length()
	var cost := -walk * GameClock.hours_for(meters / maxf(p.speed, 0.1)) - still * GameClock.hours_for(PeopleBalance.PULL_S + PeopleBalance.SIP_S)
	return minf(need, PeopleBalance.FREEZING + cost)

## Adentro de su casa y con fuego.
func _by_own_fire(p: Person) -> bool:
	if sites == null or p.home < 0: return false
	var home := sites.get_site(p.home)
	if home.is_empty() or not Sites.is_home(home) or Sites.heat_of(home) <= 0.0: return false
	var door := Sites.door_of(home)
	return Vector2(p.position.x - door.x, p.position.z - door.z).length() <= INSIDE_M

## Con sed o hambre fuertes y nada adentro para eso.
func _needs_outside(p: Person) -> bool:
	# y que haya afuera lo que le falta (el revisor del 10-dic: con H16-02 salía al frío a buscar lo que no hay)
	if Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT and sites.water_free(p.home) <= 0 and has_water(): return true
	return Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and sites.pantry_free_all(p.home).is_empty() and _food_left()

func _eat_drink_inside(p: Person) -> void:
	if sites == null or p.home < 0: return
	var home := sites.get_site(p.home)
	if home.is_empty() or not Sites.is_home(home): return
	var door := Sites.door_of(home)
	if Vector2(p.position.x - door.x, p.position.z - door.z).length() > INSIDE_M: return
	if Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT and sites.water_free(p.home) > 0:
		var got := sites.take_water_from(p.home, p.id)
		if got >= 0:
			Needs.drink(p)
			stats.drinks += 1
			stats["tragos_adentro"] = int(stats.get("tragos_adentro", 0)) + 1
			var src := "casa_" + ("lago" if got == 1 else "pozo")
			stats["tragos_" + src] = int(stats.get("tragos_" + src, 0)) + 1
			if sickness and got == 1 and p.sick == "" and p.age(float(Clock.day)) >= Sickness.AGE_FROM and Sickness.catches_from_drink(true, Sickness.roll(Game.seed, p.id, "trago", int(now_hours() * 60.0))):
				fall_sick(p, Sickness.DYSENTERY, "tomó agua de su casa, traída del lago")
	if Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT:
		var free: Dictionary = sites.pantry_free_all(p.home)
		if not free.is_empty():
			var kind := Needs.preferred_food(p.meals, free.keys(), free)
			if kind != "" and sites.take_food(p.home, kind, p.id):
				Needs.eat(p, kind)
				stats.meals += 1
				stats["comidas_adentro"] = int(stats.get("comidas_adentro", 0)) + 1
				if stocks: stocks.mark_eaten(kind)
				sites.note_meal(p.home, kind, float(Clock.day) + Clock.hour / 24.0)

## ¿Se calienta en su casa sin leña, con frío, mientras hay leña libre en alguna pila y puede salir a
## buscarla? (paso 11)
func _cold_home_with_wood_out(p: Person) -> bool:
	if sites == null or stocks == null or p.home < 0 or air_c >= PeopleBalance.HOME_COLD_C: return false
	if not Decider.is_laborer(p, Clock.day): return false   # el niño no sale a buscarla
	var s := sites.get_site(p.home)
	if not Sites.is_home(s) or Sites.heat_of(s) + sites.heat_coming(p.home) > 0.0: return false
	if Decider.warms_there(air_c, s, _weather, p.traits): return false   # entre 3 y 8 °C la casa fría calienta: abrigarse sí sirve (fase 15 de Gemini, R-03: lo echaba a la puerta cada 3 s y volvía a entrar, 7,7 h, y murió de sed con el pozo a 7 m)
	return Decider.fuel_pile(stocks, p.position) >= 0   # leña o carbón (7-dic)

## El paso no se pudo hacer (la pila se vació): deja el plan y decide de nuevo.
func _fail(p: Person) -> void:
	_drop(p)
	p.plan = []
	p.step = 0
	p.step_t = 0.0

## Helado para lo que está haciendo: bajo FREEZING, o lejos de su refugio con el calor justo para volver llegando con
## FREEZING (fase 15 de Gemini, R-08; la misma cuenta que el Decider, Decider.returns_from: si no, cortaba y volvía a elegir
## lo mismo). En la 77, 13 de las 15 muertes de frío eran "tiene frío: va a su choza" con el calor en 0, de vuelta de
## trabajar a 150–330 m: el corte llegaba con 15, cuando ya no alcanzaba para volver.
func _freezing(p: Person) -> bool:
	if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING: return true
	var door := tent_of(p)
	return door != Vector3.INF and not Decider.returns_from(p, air_c, _weather, float(Clock.day) + Clock.hour / 24.0, p.position, p.position, door)

## Lo que falta del viaje a comer o a tomar: {"k": "comer"|"beber", "m": metros por caminar, "s": segundos quieto (agarrar,
## esperar, comer o tomar, lo que queda del paso en curso)}; {} si el plan no es eso (antes hay otra cosa).
func _meal_ahead(p: Person) -> Dictionary:
	var at := Vector2(p.position.x, p.position.z)
	var walk_m := 0.0
	var still_s := 0.0
	for j in range(maxi(p.step, 0), p.plan.size()):
		var st: Dictionary = p.plan[j]
		var k := String(st.get("k", ""))
		var left := maxf(SaveGame.num(st, "s", 0.0) - (p.step_t if j == p.step else 0.0), 0.0)
		if k == "ir":
			var to := Plan.target(st)
			walk_m += at.distance_to(to)   # el camino entero: a la pila, y de ahí al asiento (el revisor)
			at = to
		elif k in ["tomar", "despensa", "esperar"]: still_s += left   # la despensa de su casa y el puesto también (el revisor)
		elif k in ["comer", "beber"]: return {"k": k, "m": walk_m, "s": still_s + left, "at": at, "a_mano": st.get("a_mano", false) == true}
		else: return {}
	return {}

## ¿Va a comer o a tomar y le alcanza el calor para llegar y terminar? (fase 15 de Gemini, R-01, y H13-08 de la fase 13:
## el corte por frío lo mandaba a su casa a mitad de camino a la pila o al pozo, o sentado a comer; sin comida ni agua en
## la casa salía con 55 de calor, se volvía a helar en el camino y volvía, hasta morir de sed con el pozo a mano). Cuenta
## el camino entero, a la tasa de afuera caminando, y lo que tarda en agarrar, comer o tomar, a la de quieto (el revisor:
## sin eso, llegaba con 5 y lo cortaba sentado, sin haber comido). Si no le alcanza, primero a calentarse, como siempre.
func _meal_before_freezing(p: Person) -> bool:
	var m := _meal_ahead(p)
	if m.is_empty(): return false
	var now_d := float(Clock.day) + Clock.hour / 24.0
	var walk := minf(Decider.outdoor_rate(p, air_c, _weather, now_d, true), 0.0)
	var still := minf(Decider.outdoor_rate(p, air_c, _weather, now_d, false), 0.0)
	var door := tent_of(p)
	var back_m := (m.at as Vector2).distance_to(Vector2(door.x, door.z)) if door != Vector3.INF else 0.0   # y volver a su refugio (el segundo revisor: terminaba de comer con 2 a 150 m de su casa)
	var hours := GameClock.hours_for((float(m.m) + back_m) / maxf(p.speed, 0.1))
	return Needs.value(p, Needs.WARMTH) + walk * hours + still * GameClock.hours_for(float(m.s)) > 0.0

## ¿Va a comer o a tomar lo que el Decider eligió por tenerlo a mano (el paso marcado `a_mano`, Decider.at_hand_first), con
## hambre o sed fuertes, y le alcanza el calor para llegar y terminar con FREEZING (Decider.meal_fits, con lo que de verdad
## le queda del plan)? Entonces volver a tiempo no lo corta aunque después no le alcance para volver: si no, cortaba y volvía
## a elegir lo mismo. Un plan de comer que no eligió así se corta como siempre (el revisor: eximía cualquiera). 10-dic.
func _meal_at_hand(p: Person) -> bool:
	var m := _meal_ahead(p)
	if m.is_empty() or not bool(m.get("a_mano", false)): return false
	if Needs.value(p, Needs.SATIETY if String(m.k) == "comer" else Needs.THIRST) >= PeopleBalance.URGENT: return false
	return Decider.meal_fits(p, air_c, _weather, float(Clock.day) + Clock.hour / 24.0, float(m.m), float(m.s))

## ¿Va a comer o a tomar con hambre o sed fuertes y su casa no tiene fuego? Entonces el frío no lo corta: el Decider ahí no
## pone abrigarse arriba de comer ni de tomar (el revisor de la fase 15: cortado, decidía lo mismo y no paraba nunca).
## Cualquiera de las dos, como el tope del Decider: con la sed fuerte, abrigarse queda debajo de tomar, y comer (con
## más ganas que tomar) le gana a los dos (el segundo revisor: con la saciedad en 26 lo cortaba y volvía a elegir comer).
func _strong_meal_cold_home(p: Person) -> bool:
	var home := _home_of(p)
	if not Sites.is_home(home) or Sites.heat_of(home) > 0.0: return false
	if _meal_ahead(p).is_empty(): return false
	return Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT or Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT

## ¿Tiene que dejar lo que hace? Si lo que hace no importa (esperar en el campamento): con mucha hambre
## o sed (y con qué remediarlo). Lo importante corta lo que no importa.
func _urgent(p: Person) -> bool:
	if p.plan.is_empty(): return false
	# Helado corta cualquier trabajo (no solo la espera): el frío quita vida rápido y afuera, con helada,
	# el calor baja ~17 por hora (el año emulado del 4-dic: se moría llevando troncos con el calor en
	# cero). No corta lo que ya calienta (abrigarse, dormir) ni el viaje de leña a su casa fría
	# (guardar); con FREEZING_SCORE, al decidir de nuevo gana abrigarse y no vuelve a cortarse. Solo si
	# su refugio de verdad calienta: en la carpa con helada no sirve y no trabajaría nunca (el revisor).
	if _freezing(p) and tent_of(p) != Vector3.INF and Decider.warms_there(air_c, _home_of(p), _weather, p.traits):
		var warming := false
		var mine := int(_home_of(p).get("id", -1))
		for st in p.plan:
			if st.get("k") in ["abrigarse", "dormir"] and st.get("suelo", false) != true: warming = true   # dormir en el suelo no calienta (7-dic)
			# La leña a SU casa FRÍA (la del mercader al puesto no: el revisor del 10·4a). Con fuego en su casa, helado
			# vuelve a calentarse y la leña la busca después (8-dic, el agente del frío: Ximena, semilla 4242, salió a
			# una pila a 220 m con 3 atados en su casa, llegó helada y se murió en su puerta; la regla del 7-dic: el
			# frío que mata es el de la casa sin leña). La comida y el agua a su casa, solo de vuelta, ya cargadas: a
			# buscarlas, helado, no (el revisor del 6-dic: guardar para el invierno las sumó al viaje que no se corta)
			elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((_fuel_trip(st) and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
		if not warming and not _meal_before_freezing(p) and not _strong_meal_cold_home(p) and not _meal_at_hand(p): return true
	# Con hambre o sed fuertes corta también el TRABAJO (el año emulado: la cazadora cazó, cargó y carneó una
	# cierva trece horas de juego con la comida y el agua bajando hasta cero, y se murió con raciones en las
	# pilas). No corta lo que ya come o toma ni lo que no se suelta (URGENT_KEEP); una vez por hora de juego
	# como mucho, por si lo que hay para comer no se alcanza (si no, cortaba y volvía al trabajo cada paso)
	# Tampoco lo que lleva a SU casa (leña, agua, comida): cortado a mitad, lo cargado vuelve a la pila, decide
	# lo mismo y vuelve a empezar (el año emulado del 5-dic: una enferma helada con la casa sin leña fue y vino
	# ocho horas entre la pila y dos metros más allá, sin tomar nunca, y se murió de sed con el pozo a mano)
	if p.current_step().get("pausa", false) == true: return false   # el que no llegó espera su rato (_far_step); el frío sí lo corta, arriba
	if _starving(p) and not _keeps(p) and not _bringing_home(p) and not _hunt_to_finish(p) and now_hours() - float(_urgent_cut.get(p.id, -99.0)) >= 1.0:
		_urgent_cut[p.id] = now_hours()
		return true
	# En cama (enfermo, 12f, o herido): con hambre o sed fuertes se levanta. Solo eso: el frío o el sueño no
	# lo sacan de la cama (ya está acostado). El año emulado: uno se resfrió la primera noche, con la sed del
	# naufragio, y se secó en la carpa (no cortaba más que ir y esperar)
	var resting := false
	for st in p.plan:
		if st.get("k") in ["reposar", "paciente"]: resting = true   # también en la cama de la curandera (revisión de Gemini, 8-dic: se moría de sed acostado)
		elif st.get("k") != "ir" and st.get("k") != "esperar": return false
	if resting:   # una vez por hora como mucho, como el corte del trabajo (el revisor de la fase 1: sin comida que le sirva, iba y volvía de la cama)
		var up := (has_water(p) and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT) or (Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and _food_left(p))
		if not up or now_hours() - float(_urgent_cut.get(p.id, -99.0)) < 1.0: return false
		_urgent_cut[p.id] = now_hours()
		return true
	if not tents.is_empty() and Decider.sleep_score(p) >= 0.9: return true
	if has_water(p) and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT: return true
	if not tents.is_empty() and Needs.value(p, Needs.WARMTH) < PeopleBalance.COLD and Decider.shelter_helps(air_c, _home_of(p), _weather, p.traits): return true   # helado: deja de esperar y va a calentarse (si su refugio abriga: la manta no; revisión de Gemini, 8-dic)
	return Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and _food_left(p)

## ¿Le queda en el plan algo que no se corta por hambre o sed (URGENT_KEEP)? Solo lo que le QUEDA; y "despensa" solo la
## de su casa (la del puesto es el reparto del mercader, un trabajo: la revisión de Gemini, 8-dic, no se cortaba nunca).
func _keeps(p: Person) -> bool:
	var with_dead := p.carry == "cuerpo" or String(p.current_step().get("k", "")) == "enterrar"   # lo lleva o ya cava
	for i in range(maxi(p.step, 0), p.plan.size()):
		var st: Dictionary = p.plan[i]
		var k := String(st.get("k", ""))
		if k == "despensa" and SaveGame.whole(st, "casa", -1) != p.home: continue
		if k in ["levantar", "enterrar"] and not with_dead: continue   # ir a buscar un muerto se corta: el muerto espera (fase 13 de Gemini)
		if k in URGENT_KEEP: return true
	return false

## ¿Es el paso que guarda leña o carbón en su casa? (la marca `fuego`; el texto, para las partidas de antes)
static func _fuel_trip(st: Dictionary) -> bool:
	if st.get("fuego", false) == true: return true
	var que := String(st.get("que", ""))
	return que.begins_with("guarda leña") or que.begins_with("guarda carbón")

## ¿Lo que agarra es para comerlo? (en lo que le queda del plan viene "comer" antes de dejarlo en otro lado)
func _eats_next(p: Person) -> bool:
	for i in range(p.step + 1, p.plan.size()):
		var k := String(p.plan[i].get("k", ""))
		if k == "comer": return true
		if k in ["dejar", "guardar", "despensa", "tomar"]: return false
	return false

## Cuántas raciones de `kind` lo llenan de una sentada (puro, 6-dic): las que lo llevan a PeopleBalance.MEAL_FULL
## o más, entre 1 y MEAL_MAX.
static func meal_portions(satiety: float, kind: String) -> int:
	var each := float(PeopleBalance.FOODS.get(kind, {}).get("sacia", 30.0))
	var n := 1
	while n < PeopleBalance.MEAL_MAX and satiety + each * n < PeopleBalance.MEAL_FULL: n += 1
	return n

## ¿Lleva la presa al hombro o la está carneando, y le alcanzan el hambre y la sed para terminar? (la auditoría
## del 6-dic: el hambre o la sed fuertes le cortaban el viaje a la mesa, soltaba el ciervo a 10 m y no carneaba
## nunca. Pero si la mesa queda lejos, seguir con la presa lo dejaba sin comida a medio camino y de noche: con
## el ciervo cazado a 82 m llegó a comer con el hambre en 0 y perdió vida). Sigue solo si llega a la mesa y la
## carnea con todo por encima de Hunting.KEEP_CARRYING_TO; si no, la suelta ahora y la vuelve a buscar después.
func _hunt_to_finish(p: Person) -> bool:
	var carrying := p.carry.begins_with("presa_")
	var cur: Dictionary = p.current_step()
	if not carrying and String(cur.get("k", "")) != "carnear": return false
	var secs := 0.0
	if carrying:
		for i in range(p.step, p.plan.size()):
			var st: Dictionary = p.plan[i]
			if String(st.get("k", "")) != "carnear": continue
			var s: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if s.is_empty(): return false
			var to: Vector3 = Hunting.butcher_spot(s)
			secs = Vector2(to.x - p.position.x, to.z - p.position.z).length() / maxf(p.speed, 0.1) + Hunting.BUTCHER_S   # p.speed ya va a paso de cargado
			break
		if secs <= 0.0: return false
	else:
		secs = maxf(SaveGame.num(cur, "s") - p.step_t, 0.0)
	var hours := GameClock.hours_for(secs)
	return Needs.value(p, Needs.SATIETY) - PeopleBalance.SATIETY_PER_HOUR * PeopleBalance.WALK_NEED_FACTOR * hours >= Hunting.KEEP_CARRYING_TO \
		and Needs.value(p, Needs.THIRST) - PeopleBalance.THIRST_PER_HOUR * PeopleBalance.WALK_NEED_FACTOR * hours >= Hunting.KEEP_CARRYING_TO

## ¿Lleva algo a SU casa? (un paso "guardar" a su casa en lo que le queda del plan; lo del mercader a
## otras casas, no: es su trabajo). Solo con lo cargado en la mano, como el corte por frío.
func _bringing_home(p: Person) -> bool:
	var mine := int(_home_of(p).get("id", -1))
	if mine < 0: return false
	for i in range(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		# Lo cargado no se suelta; la ida con las manos vacías se corta y va a comer o a tomar (fase 13 de Gemini: iba hasta
		# una pila a 180 m con el hambre en cero)
		if st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine: return p.carry != ""
	return false

## Las presas de una cabaña que ya no está (se demuele: `gone`; o una partida de antes de este arreglo): quedan en el suelo
## (donde estaba la mesa) y pasan a la cabaña de cazador más cerca, cuyo cazador las va a buscar aunque estén fuera de
## su zona (Hunting.carcass_for: lo "suyo"). Sin otra cabaña, de nadie: la toma la próxima que se haga cerca (fase 14 de
## Gemini; su revisor: con solo soltarla de la mesa seguía siendo de la cabaña demolida y nadie la buscaba, sin pudrirse).
func _adopt_carcasses(gone: Dictionary = {}) -> void:
	if wildlife == null or sites == null: return
	for c in wildlife.carcasses.values():
		if int(c.get("por", -1)) >= 0: continue
		var m := int(c.get("mesa", -1))
		var cab := int(c.get("cabana", -1))
		var lost_table := m >= 0 and (gone.has(m) or sites.get_site(m).is_empty())
		var lost_lodge := cab >= 0 and (gone.has(cab) or sites.get_site(cab).is_empty())
		if not lost_table and not lost_lodge: continue
		if lost_table: c["mesa"] = -1
		var best := -1
		var best_d := INF
		for s in sites.sites:
			if String(s.tipo) != "cazador" or String(s.estado) != "lista" or gone.has(int(s.id)) or Sites.demolishing(s): continue
			var d := Vector2(s.pos.x - c.pos.x, s.pos.z - c.pos.z).length()
			if d < best_d:
				best_d = d
				best = int(s.id)
		c["cabana"] = best

## Al cargar una partida (fase 14 de Gemini): las reservas que no se guardan y salen de los planes, como restore_hauls
## y restore_burials. Sin esto, el que estaba talando, plantando, rastrillando o en un camino perdía su lugar y otro se
## lo tomaba. Solo el primer paso de cada clase que le queda.
func restore_works() -> void:
	_adopt_carcasses()   # una partida de antes del arreglo: la presa atada a una cabaña que ya no está
	for p in people.all():
		var node_done := false
		var rake_done := false
		var road_done := false
		var stone_done := false
		var stone_n := 0
		for j in range(maxi(p.step, 0), p.plan.size()):
			var st: Dictionary = p.plan[j]
			var k := String(st.get("k", ""))
			if k == "tomar" and stocks:
				var i := SaveGame.whole(st, "pila", -1)
				if i >= 0 and i < stocks.piles.size() and String(stocks.piles[i].tipo) == "piedra": stone_n = maxi(SaveGame.whole(st, "n", 1), 1)
			elif k in ["trabajar", "plantar"] and not node_done and harvest and SaveGame.whole(st, "nodo", -1) >= 0:
				harvest.reserve(SaveGame.whole(st, "nodo", -1), p.id, k == "plantar" or st.has("oficio"))   # como al decidir: el peón, solo lo marcado (el revisor: un árbol desmarcado antes de guardar quedaba reservado)
				node_done = true
			elif k == "rastrillar" and not rake_done and sites:
				sites.reserve_rake(SaveGame.whole(st, "obra", -1), p.id)
				rake_done = true
			elif k == "apisonar" and not road_done and roads:
				if _same_stretch(st): roads.reserve(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), p.id)
				road_done = true
			elif k == "piedra_camino" and not stone_done and roads:
				var n: int = p.carry_n if p.carry == "piedra" else stone_n
				if _same_stretch(st): roads.reserve_stone(SaveGame.whole(st, "camino", -1), SaveGame.whole(st, "tramo", -1), p.id, maxi(n, 1))
				stone_done = true

## ¿El tramo del paso es el mismo de antes? (el que empieza en `a`): partido el camino antes de guardar, el índice es
## otro pedazo y no se reserva (el revisor de la fase 14: lo tomaban dos)
func _same_stretch(st: Dictionary) -> bool:
	var r := roads.get_road(SaveGame.whole(st, "camino", -1))
	var k := SaveGame.whole(st, "tramo", -1)
	if r.is_empty() or k < 0 or k >= (r.tramos as Array).size(): return false
	var a := SaveGame.num(st, "a", -1.0)
	return a < 0.0 or absf(float(r.tramos[k].a) - a) <= 0.05

## Lo que el hambre o la sed fuertes no cortan: lo que ya come o toma, el sueño, el calor, la cama (la corta
## su propia regla), y lo que no se suelta a mitad (un herido al hombro, una pelea, el refugio, la campana,
## la curandera curando o el que espera que lo curen, un muerto que se lleva a enterrar).
const URGENT_KEEP := ["comer", "beber", "despensa", "dormir", "abrigarse", "reposar", "paciente", "curarse", "curar", "rescatar", "acostar", "caido",
	"pelear", "refugiarse", "tocar_campana", "levantar", "enterrar"]
var _urgent_cut := {}   ## id → cuándo lo cortó el hambre o la sed por última vez (horas de juego; no se guarda)
var _works_seen := {}   ## las obras (y mejoras) que ya había: una nueva despierta a los que esperan (no se guarda)

## ¿Tiene hambre o sed fuertes, con qué comer o tomar? (lo que corta el trabajo)
func _starving(p: Person) -> bool:
	return (has_water(p) and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT) or (Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT and _food_left(p))

## ¿Hay comida para ir a comer? En las pilas o, si no, en un puesto de mercado al que se llega (10·4: el
## revisor del pulido; si no, el hambre no cortaba la espera ni despertaba con el puesto lleno).
func _food_left(p: Person = null) -> bool:
	if stocks != null and not stocks.available(true).is_empty(): return true   # con la reserva: en el hambre se come (FoodReserve)
	if p != null and sites != null and p.home >= 0 and not sites.pantry_free_all(p.home).is_empty(): return true   # la despensa de su casa (revisión de Gemini, 8-dic: con las pilas vacías no se despertaba con la despensa llena)
	return sites != null and not Market.stall_to_eat(sites, Vector3.ZERO, now_hours()).is_empty()

## ¿Hay de dónde tomar agua? El pozo viejo y los lagos, o un pozo que puso el jugador (10c; el
## revisor: sin esto, en un mapa sin pozo viejo la sed no despertaba ni cortaba el ocio). Con `p`, también el agua de
## su casa (8-dic).
func has_water(p: Person = null) -> bool:
	if not water.is_empty() or (sites != null and not sites.water_points().is_empty()): return true
	return p != null and sites != null and p.home >= 0 and sites.water_free(p.home) > 0

func _next(p: Person) -> void:
	_walks.erase(p.id)
	p.walking = false
	p.step += 1
	p.step_t = 0.0

func _water_sources() -> Array:
	if frame > 0 and _water_frame == frame: return _water_cache
	var out: Array = water + sites.water_points() if sites else water
	if frame > 0:
		_water_frame = frame
		_water_cache = out
	return out

func _decide(p: Person) -> void:
	if people.get_person(p.id) == null: return   # ya no está (murió en este cuadro): no decide ni reserva nada
	_drop(p)
	# El agua: el pozo viejo, los lagos y los pozos que puso el jugador (10c)
	var fallen := fallen_people()   # los caídos (12c): el rescate (y lo demás de la caza, solo para el cazador: el revisor)
	var d := Decider.choose(p, {"hour": Clock.hour, "camp": camp, "from": p.position, "taken": _taken_near(p),
		"stocks": stocks, "water": _water_sources(), "tent": tent_of(p), "bed": bed_name(p), "harvest": harvest, "sites": sites, "fields": fields, "roads": roads, "oxen": oxen, "ox_hold": _ox_hold() if Decider.is_laborer(p, Clock.day) else {},
		"day": Clock.day, "now": now_hours(), "job": job_site(p), "home": _home_of(p), "air": air_c, "weather": _weather, "deaths": deaths, "burials": burials, "wildlife": wildlife, "hunts": _hunts_for(p) if _is_hunter(p) else {}, "wild_state": _wild_state,
		"coatless": _coatless(), "danger": _danger, "wolf_danger": func(pos: Vector3) -> bool: return wildlife_run != null and wildlife_run.danger_at(pos, 8.0, ["lobo"]), "fallen": fallen, "rescues": _rescues_for(p) if not fallen.is_empty() else {}, "nasas": _trap_claims() if _fishes(p) else {}, "pile_ok": func(i: int) -> bool: return not vetoed(p.id, "p%d" % i), "wolf_near": _wolf_near, "bed_of": _bed_of, "bed_near": _bed_near,
		"care_hut": _care_hut, "care_bed": func(pos: Vector3) -> Array: return _care_bed(pos, p), "patients_of": _patients_of})
	_serial[p.id] = _serial.get(p.id, 0) + 1
	p.plan = d.plan
	p.why = d.why
	# Su puesto lejos con helada (R-08): hoy no va, y el jugador se entera una vez por día y por edificio
	var cold_job := String(d.get("frio_puesto", ""))
	if cold_job != "" and int(_cold_job_said.get(p.job, -1)) != Clock.day:
		_cold_job_said[p.job] = Clock.day
		Events.say("%s no va %s: con esta helada no llegaría a volver a su casa." % [p.name, Sites.named(cold_job, "a")], "warning", sites.get_site(p.job).get("pos", p.position) if sites else p.position)
	if not d.why.is_empty() and d.why[0][0] in ["despensa", "abastecer", "agua"] and not d.plan.is_empty(): stats["errands"] = stats.get("errands", 0) + 1   # los mandados de las casas (10·4d)
	if not d.plan.is_empty() and String(d.plan[0].get("que", "")).begins_with("va al puesto a cargar"):
		stats["deliveries"] = stats.get("deliveries", 0) + 1
		var rub := String(job_site(p).get("rubro", ""))   # por rubro, para el informe (5.51)
		if rub != "": stats["repartos_" + rub] = stats.get("repartos_" + rub, 0) + 1
	p.step = 0
	p.step_t = 0.0
	_sync_taken_person(p)
	if not fallen.is_empty() and _plan_has(p, ["rescatar", "acostar"]): _rescues_frame = -1
	if d.reserve >= 0 and stocks: stocks.reserve(d.reserve, p.id, int(d.get("reserve_n", 1)))
	if d.get("reserve_node", -1) >= 0 and harvest: harvest.reserve(d.reserve_node, p.id, d.get("reserve_job", false))
	if sites and not d.get("reserve_haul", []).is_empty(): sites.reserve_haul(d.reserve_haul[0], d.reserve_haul[1], p.id, int(d.reserve_haul[2]) if d.reserve_haul.size() > 2 else 1)
	if sites and d.get("reserve_build", -1) >= 0: sites.reserve_build(d.reserve_build, p.id)
	if sites and not d.get("reserve_firewood", []).is_empty(): sites.expect_firewood(d.reserve_firewood[0], d.reserve_firewood[1], p.id, float(d.reserve_firewood[2]) if d.reserve_firewood.size() > 2 else -1.0)
	if sites and d.get("reserve_rake", -1) >= 0: sites.reserve_rake(d.reserve_rake, p.id)
	if sites and not d.get("reserve_pantry", []).is_empty(): sites.reserve_pantry(d.reserve_pantry[0], d.reserve_pantry[1], p.id)
	if sites and d.get("reserve_drink", -1) >= 0: sites.reserve_water(d.reserve_drink, p.id)
	if sites and not d.get("reserve_water", []).is_empty(): sites.expect_water(d.reserve_water[0], d.reserve_water[1], p.id)
	if sites and not d.get("reserve_food", []).is_empty(): sites.expect_food(d.reserve_food[0], d.reserve_food[1], p.id, String(d.reserve_food[2]) if d.reserve_food.size() > 2 else "")
	if sites and not d.get("reserve_granary", []).is_empty(): sites.expect_granary(d.reserve_granary[0], d.reserve_granary[1], d.reserve_granary[2], p.id)
	if fields and not d.get("reserve_field", []).is_empty(): fields.reserve(d.reserve_field[0], d.reserve_field[1], d.reserve_field[2], p.id)
	if roads and not d.get("reserve_road", []).is_empty(): roads.reserve(int(d.reserve_road[0]), int(d.reserve_road[1]), p.id)
	if roads and not d.get("reserve_road_stone", []).is_empty(): roads.reserve_stone(int(d.reserve_road_stone[0]), int(d.reserve_road_stone[1]), p.id, int(d.reserve_road_stone[2]))
	if sites and d.get("reserve_barrow", -1) >= 0: sites.barrows.claim(sites.get_site(d.reserve_barrow), p.id)   # al final: las otras reservas sueltan lo suyo
	if oxen and d.get("reserve_ox", -1) >= 0: oxen.claim(int(d.reserve_ox), p.id)
	if not d.get("reserve_burial", []).is_empty(): burials.claim(int(d.reserve_burial[0]), p.id, int(d.reserve_burial[1]), int(d.reserve_burial[2]))
	var rh: Array = d.get("reserve_haul", [])
	if oxen != null and (d.get("reserve_ox", -1) >= 0 or (not rh.is_empty() and String(rh[1]) in Oxen.DRAG_KINDS)):
		_hold_frame = -1   # solo si hay bueyes y cambió un buey o un material que arrastran los bueyes (fase 10 de Gemini)
	stats.decisions += 1

## ¿Lo que lleva lo cargó en su puesto? (el plan del reparto: un paso "despensa" con "n" sobre su puesto, ya hecho)
func _from_stall(p: Person) -> bool:
	if p.job < 0: return false
	for i in mini(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		if st.get("k") == "despensa" and st.has("n") and SaveGame.whole(st, "casa", -1) == p.job: return true
	return false

## El mercader que atiende detrás del mostrador sale cuando una casa de su radio queda baja (10·4b),
## con las mismas compuertas que el Decider: no al puesto al que no se llega ni al atardecer.
## Solo al que está atendiendo (el que va a la
## plaza, no), y una vez por plan: si el Decider igual no se lo da, no queda cortándose cada 2 s (el revisor).
func wake_merchants() -> void:
	if sites == null or Decider.is_evening(Clock.hour): return
	var now := now_hours()
	for s in sites.sites:
		if not Market.is_stall(s) or sites.blocked(int(s.id), now): continue
		if not people.all().any(func(q): return q.job == int(s.id) and String(q.current_step().get("que", "")).begins_with("atiende el puesto")): continue   # nadie atendiendo: ni se calcula (el revisor)
		var job := Market.delivery_job(s, sites, now, air_c)
		if job.is_empty(): continue
		for p in people.all():
			if p.job != int(s.id) or not String(p.current_step().get("que", "")).begins_with("atiende el puesto"): continue
			if int(_woken.get(p.id, -1)) == int(_serial.get(p.id, 0)): continue
			_woken[p.id] = int(_serial.get(p.id, 0))
			interrupt(p)

## Lo rápido que trabaja `p` en el paso de ahora (11.5·6): con el ánimo de días bajo, un poco menos;
## fuera del trabajo (caminar, esperar, dormir, comer), igual.
func work_factor(p: Person) -> float:
	if p.mood_avg < 0.0 or not String(p.current_step().get("k", "")) in Mood.WORK_KINDS: return 1.0
	return Mood.work_factor(p.mood_avg)

## El desesperado (11.5·6): DESPAIR_DAYS días así y avisa que piensa irse; si sigue, se va con su familia
## (a lo sumo una cada PAUSE_DAYS y nunca bajando de MIN_PEOPLE). Se repone con un margen (no se
## desespera y se repone de un minuto a otro).
func check_moods() -> void:
	var now := float(Clock.day) + Clock.hour / 24.0
	for p in people.all().duplicate():
		if people.get_person(p.id) == null: continue   # se fue con su familia en esta misma vuelta (el revisor)
		if p.age(now) < PeopleBalance.ADULT_AGE or p.mood_avg < 0.0: continue   # avisa y decide un adulto: los chicos se van con él
		if p.mood_avg >= Mood.DESPAIR + 5.0:
			p.despair_since = -1.0
			p.leave_warned = false
			continue
		if p.mood_avg < Mood.DESPAIR and p.despair_since < 0.0: p.despair_since = now
		match Mood.leave_step(p.mood_avg, p.despair_since, p.leave_warned, now):
			"avisa":
				p.leave_warned = true
				Events.say(Mood.warn_text(p, Mood.worst_reasons(p)), "warning")
			"se va":
				var fam := Mood.family_of(p, people.all(), now)
				if Mood.can_leave(people.count(), fam.size(), now, _last_left): leave(fam)

## Una familia se va de la isla (11.5·6): como morir, pero sin cuerpo ni luto. Suelta lo suyo, quien
## queda sin pareja, y las camas y los puestos se reacomodan solos (people.removed).
func leave(fam: Array) -> void:
	var names: Array = []
	var ids: Array = fam.map(func(q): return q.id)
	for q in fam:
		names.append(q.name)
		_release_rescuers_of(q)   # si se va mientras un rescatador lo llevaba al hombro o iba a buscarlo, lo libera (fases 8 y 14 de Gemini)
		_drop(q)
		q.health = 0.0   # como al morir: quien guarde la referencia vieja ya no lo ve en la isla (el revisor)
		for o in people.all():
			if o.partner == q.id and not o.id in ids: o.partner = -1
	for q in fam: people.remove(q.id)
	_fallen_frame = -1
	_rescues_frame = -1
	_taken_frame = -1
	_last_left = float(Clock.day) + Clock.hour / 24.0
	jobs_dirty = true
	stats["left"] = stats.get("left", 0) + fam.size()
	Events.say(Mood.left_text(names), "danger")

## El luto de `p` ahora (11.5·4d): por quién (el que termina más tarde) y si la aldea está triste.
func refresh_grief(p: Person) -> void:
	p.grief = Mourning.active(p.mourns, deaths, float(Clock.day) + Clock.hour / 24.0) if not p.mourns.is_empty() else {}
	p.gloom = _gloom

## Al cargar una partida (11.5·4c): quién lleva a cada muerto no se guarda. El que estaba cavando
## sigue (se le vuelve a anotar el muerto y el lugar); el que iba a buscarlo o lo llevaba al hombro
## decide de nuevo, y el cuerpo queda en el suelo donde estaba él. Las fosas abiertas de nadie se tapan.
## Sin esto, otro peón volvía a llevar al que se estaba enterrando y quedaba en dos tumbas (el revisor).
## La caza (12b): las presas y los cuerpos que tiene en su plan cada cazador (presa → cazador), así
## dos no van por la misma y el límite cuenta las ya reservadas.
func hunts() -> Dictionary:
	var out := {}
	for p in people.all():
		for i in range(p.step, p.plan.size()):
			var st: Dictionary = p.plan[i]
			if String(st.get("k", "")) in ["cazar", "cargar_presa", "carnear"]:
				out[SaveGame.whole(st, "presa", -1)] = p.id
	return out

func _danger(pos: Vector3) -> bool:
	return wildlife_run != null and wildlife_run.danger_at(pos)

## ¿Hay un lobo despierto, o un jabalí enojado o que defendería ese lugar, a menos de `r` m? (12c: el rescate
## espera que se vayan; el jabalí que hoza junto al caído en su revolcadero también cuenta, 6-dic)
func _wolf_near(pos: Vector3, r: float) -> bool:
	return _rescue_blocker(pos, r) != ""

## Qué no deja ir a levantar a un caído en `pos`: "lobos", "jabali" o "" (nada).
func _rescue_blocker(pos: Vector3, r: float) -> String:
	if wildlife == null or wildlife_run == null: return ""
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		var angry := (String(a.especie) == "lobo" and wildlife_run.state(id) != "echado") or (String(a.especie) == "jabali" and wildlife_run.state(id) in ["carga", "grune"])
		if angry and Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length() < r: return "lobos" if String(a.especie) == "lobo" else "jabali"
	return "jabali" if wildlife_run.boar_guarding(pos, r) else ""

## El aviso de por qué nadie va a levantar a un caído (6-dic, pedido del usuario: el rescate espera al animal
## y no se sabía por qué nadie iba). Puro. `blocker`: "lobos", "jabali" o "grunido" (al que iba, `who`, le gruñó
## el jabalí); `hint`: lo que puede hacer el jugador.
static func rescue_blocked_text(name: String, blocker: String, hours: int, hint: String = "", who: String = "") -> String:
	var left := ("le quedan unas %d horas" % hours) if hours > 1 else "le queda menos de una hora"
	var text := ""
	match blocker:
		"lobos": text = "Nadie se acerca a levantar a %s: los lobos siguen cerca. Esperan a que se vayan (%s)." % [name, left]
		"lobos_noche": text = "Nadie se acerca a levantar a %s: es de noche y está en el territorio de los lobos. Esperan a que amanezca (%s)." % [name, left]
		"lejos": text = "Nadie puede ir a levantar a %s: no hay nadie libre cerca (%s)." % [name, left]
		"encerrado": text = "Nadie llega a levantar a %s: está encerrado o del otro lado del agua. Lo vuelven a intentar en un rato (%s)." % [name, left]
		"grunido": text = "%s iba a levantar a %s y un jabalí le gruñó: esperan un rato a que se aparte (%s)." % [who, name, left]
		_: text = "Nadie se acerca a levantar a %s: hay un jabalí al lado. Esperan a que se aparte (%s)." % [name, left]
	return text + (" " + hint if hint != "" else "")

## Cuántas horas le quedan al caído en el suelo (puro): pierde BLEED_PER_HOUR por hora; todas las horas duran
## lo mismo desde que la noche es solo visual (7-dic).
static func bleed_hours_left(health: float) -> float:
	return maxf(health, 0.0) / BLEED_PER_HOUR

## La cama más cerca de `pos` (12c: al caído lo llevan ahí, no a la suya si queda lejos): [la puerta, la
## casa (-1: al raso)]. Cualquier casa terminada; sin ninguna, la manta de `who` en el campamento (8-dic: ya no
## hay carpas; la revisión de Gemini: lo dejaban en la puerta de una carpa que no existe).
func _bed_near(pos: Vector3, who: Person = null) -> Array:
	var best: Array = []
	var best_d := INF
	if sites:
		for s in sites.sites:
			if not Sites.is_home(s) or String(s.estado) != "lista" or (who != null and vetoed(who.id, "o%d" % int(s.id))): continue   # la que no se alcanza con este herido, no (fase 3 de Gemini)
			var door := Sites.door_of(s)
			var d := Vector2(door.x - pos.x, door.z - pos.z).length()
			if d < best_d:
				best_d = d
				best = [door, int(s.id)]
	if best.is_empty():   # la manta, solo si no hay casa (pedirla la reserva); sin ninguna libre, el centro del campamento (como _flee_home)
		var m: Vector3 = manta_of(who) if who != null and not mantas.is_empty() else Vector3.INF
		best = [m if m != Vector3.INF else camp, -1]
	return best

# ── La curandera (12d) ──────────────────────────────────────────────────────

## Las chozas de la curandera terminadas y con una curandera que pueda atender: adulta, de pie, sin estar
## ella misma en cama (el revisor: contaba la que estaba tendida o reponiéndose en su propia choza).
func _healer_huts() -> Array:
	if sites == null: return []
	var ok := {}
	for q in people.all():
		if q.job < 0 or q.fallen >= 0.0 or q.health < Decider.REST_BELOW or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE or q.sick != "": continue   # la curandera enferma no atiende (12f, el revisor)
		if String(q.current_step().get("k", "")) in ["paciente", "reposar", "curarse"]: continue
		ok[q.job] = true
	return sites.sites.filter(func(s): return bool(Sites.BUILDINGS[s.tipo].get("cura", false)) and String(s.estado) == "lista" and ok.has(int(s.id)))

## Las camas ocupadas o reservadas de la choza `hut`: las de los pacientes y las de los que traen a alguien.
func _care_taken(hut: int) -> Array:
	var out: Array = []
	for q in people.all():
		for i in range(q.step, q.plan.size()):
			var st: Dictionary = q.plan[i]
			if (String(st.get("k", "")) == "paciente" and SaveGame.whole(st, "obra", -1) == hut) or (String(st.get("k", "")) == "acostar" and SaveGame.whole(st, "casa", -1) == hut and st.has("cama")):
				out.append(SaveGame.whole(st, "cama", -1))
	return out

## La choza de la curandera para el herido que camina (la más cerca, a menos de Healing.REACH_M), o {}.
## No la suya, si es la curandera.
func _care_hut(q: Person) -> Dictionary:
	var best: Dictionary = {}
	var best_d := Healing.REACH_M
	for s in _healer_huts():
		if int(s.id) == q.job or vetoed(q.id, "o%d" % int(s.id)): continue   # desde donde está no llega (fase 3)
		var d := Vector2(s.pos.x - q.position.x, s.pos.z - q.position.z).length()
		if d < best_d:
			best_d = d
			best = s
	return best

## Una cama libre de la curandera para el caído en `pos`, si no queda mucho más lejos que la cama más cerca:
## [la puerta, la choza, la cama], o [].
func _care_bed(pos: Vector3, who: Person = null) -> Array:
	var near: Array = _bed_near(pos)   # sin `who`: acá solo se mide la distancia (y `who` es el que decide, no el caído)
	var near_d := Vector2(near[0].x - pos.x, near[0].z - pos.z).length()
	var best: Array = []
	var best_d := INF
	for s in _healer_huts():
		if who != null and (int(s.id) == who.job or vetoed(who.id, "o%d" % int(s.id))): continue   # la curandera no se acuesta en su propia choza; ni la que no se alcanza (fase 3)
		var door := Sites.door_of(s)
		var d := Vector2(door.x - pos.x, door.z - pos.z).length()
		if d > near_d + Healing.BED_DETOUR_M or d >= best_d: continue
		var bed := Healing.free_bed(s, _care_taken(int(s.id)))
		if bed >= 0:
			best = [door, int(s.id), bed]
			best_d = d
	return best

## A quién tiene que curar la curandera de la choza `hut` (12d): los que esperan sentados a su mesa y los
## de sus camas que no tienen una cura que les dure, el que espera hace más primero.
func _patients_of(hut: int) -> Array:
	var now := float(Clock.day) + Clock.hour / 24.0
	var out: Array = []
	for q in people.all():
		var st: Dictionary = q.current_step()
		if not String(st.get("k", "")) in ["curarse", "paciente"] or SaveGame.whole(st, "obra", -1) != hut: continue
		if q.job == hut: continue   # la curandera no se cura a sí misma
		if String(st.k) == "curarse" and (q.walking or Vector2(q.position.x - SaveGame.num(st, "mx"), q.position.z - SaveGame.num(st, "mz")).length() > 4.5): continue   # todavía llegando (el asiento está a 1,4 m de la mesa)
		if q.treated_until > now: continue
		out.append(q)
	out.sort_custom(func(a, b): return a.step_t > b.step_t)
	return out

## Dónde se acuesta `q` (12c): [la puerta, la casa (-1: su carpa)].
func _bed_of(q: Person) -> Array:
	var home := _home_of(q)
	if Sites.is_home(home) and String(home.estado) == "lista": return [Sites.door_of(home), int(home.id)]
	var tent := tent_of(q)
	return [tent if tent != Vector3.INF else camp, -1]

## Un tiro desde la torre de vigía (8-dic, Watchtower): gasta la flecha (Archery), acierta un poco más que el cazador y
## le pega como su flecha. Sin dueño del tiro (`by` −1): el lobo no se le tira encima ni el jabalí lo carga (está arriba).
func _tower_shot(p: Person, tower: Dictionary, prey: int) -> void:
	var a: Dictionary = wildlife.animals[prey]
	var top := Watchtower.top(tower)
	var d := Vector2(a.pos.x - top.x, a.pos.z - top.z).length()
	p.heading = Vector3(a.pos.x - top.x, 0.0, a.pos.z - top.z).normalized()
	var st := p.current_step()   # quieto arriba, el dibujo lo gira hacia lo que mira el paso (Plan.facing; revisión de Gemini, 8-dic)
	st["mx"] = snappedf(a.pos.x, 0.01)
	st["mz"] = snappedf(a.pos.z, 0.01)
	if not Archery.shoot(p): return
	var hit: bool = p.rng.randf() < Watchtower.hit_chance(d)
	var head := top + Vector3.UP * 1.45
	var aim: Vector3 = a.pos + Vector3.UP * 0.9
	if not hit:   # pasa cerca y se clava en el suelo, más allá
		var off := Vector3(p.rng.randf_range(-1.0, 1.0), 0.0, p.rng.randf_range(-1.0, 1.0)).normalized() * p.rng.randf_range(0.8, 2.2)
		aim = a.pos + off + Vector3(a.pos.x - top.x, 0.0, a.pos.z - top.z).normalized() * 2.5
		aim.y = terrain.ground_height(aim.x, aim.z) if terrain else a.pos.y
	arrow_shot.emit(head, aim, hit, head.distance_to(aim) / Hunting.ARROW_V)
	stats["flechas_torre"] = int(stats.get("flechas_torre", 0)) + 1
	if not hit or wildlife_run == null: return
	var what: Array = Hunting.prey_words(String(a.especie), bool(a.macho))
	wildlife_run.damage(prey, Fight.ARROW_DMG, top, -1)
	if not wildlife.animals.has(prey):
		stats["torre_mato"] = int(stats.get("torre_mato", 0)) + 1
		var lodge := _nearest_lodge(top)   # lo cazado es de la cabaña del cazador más cerca, que lo va a buscar aunque caiga fuera de su zona (Farthest Frontier: la torre junto a la guarida da carne y pieles)
		if lodge >= 0 and wildlife.carcasses.has(prey): wildlife.carcasses[prey]["cabana"] = lodge
		Events.say("%s mató %s desde la torre de vigía." % [p.name.get_slice(" ", 0), String(what[1])], "info")

## Al raso (8-dic): se acuesta en ronda alrededor del centro del campamento, mirando para afuera (el dibujo
## lo tiende a lo ancho de donde mira: _fallen_transform), así los de mantas vecinas quedan parejos y no se pisan.
func _lie_around_camp(p: Person, st: Dictionary) -> void:
	if st.get("raso", false) != true: return
	var away := Vector3(p.position.x - camp.x, 0.0, p.position.z - camp.z)
	if away.length() < 0.1: return
	p.heading = away.normalized()
	st["mx"] = snappedf(p.position.x + p.heading.x * 2.0, 0.01)   # quieto, el dibujo mira hacia acá (Plan.facing)
	st["mz"] = snappedf(p.position.z + p.heading.z * 2.0, 0.01)

## La cabaña del cazador terminada más cerca de `pos` (-1 si no hay).
func _nearest_lodge(pos: Vector3) -> int:
	var best := -1
	var best_d := INF
	if sites == null: return best
	for sd in sites.sites:
		if String(sd.estado) != "lista" or not bool(Sites.BUILDINGS[sd.tipo].get("caza", false)): continue
		var d := Vector2(sd.pos.x - pos.x, sd.pos.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = int(sd.id)
	return best

func _wild_state(id: int) -> String:
	return wildlife_run.state(id) if wildlife_run else "pasta"

## ¿La presa del tramo de caza `st` huyó, se murió o se movió lejos de donde estaba?
func _prey_moved(st: Dictionary) -> bool:
	var id := SaveGame.whole(st, "presa", -1)
	if wildlife == null or not wildlife.animals.has(id): return true
	if _wild_state(id) == "huye": return true
	var a: Dictionary = wildlife.animals[id]
	return Vector2(a.pos.x - SaveGame.num(st, "ax"), a.pos.z - SaveGame.num(st, "az")).length() > 6.0

## El paso "cazar" (12b). Fases: acercarse (mete un tramo de camino antes de este paso: al paso hasta
## STALK_FROM m y agachado hasta SHOOT_M), "apuntar" (quieto, tensa el arco DRAW_S s y suelta), "esperar"
## (erró: agachado, hasta que la manada se calme). La flecha acierta según la distancia; si cae, sigue el
## plan (cargarla); si erra tres veces, o la presa se le escapa, vuelve.
func _hunt(p: Person, st: Dictionary, t: float) -> float:
	var id := SaveGame.whole(st, "presa", -1)
	if wildlife == null or not wildlife.animals.has(id):
		if st.get("mato", false) == true and wildlife and wildlife.carcasses.has(id):
			_next(p)
			return t
		_fail(p)
		return t
	var a: Dictionary = wildlife.animals[id]
	var d := Vector2(a.pos.x - p.position.x, a.pos.z - p.position.z).length()
	# El jabalí herido carga contra él (12c-2): encima, retrocede y le sigue tirando de cerca
	var close: bool = String(a.especie) == "jabali" and d < Hunting.CLOSE_M and wildlife_run != null and wildlife_run.state(id) == "carga"
	if close and String(st.get("fase", "")) != "apuntar":
		st.fase = "apuntar"
		p.step_t = 0.0
		p.walking = false
	match String(st.get("fase", "")):
		"apuntar":
			p.heading = Vector3(a.pos.x - p.position.x, 0.0, a.pos.z - p.position.z).normalized()
			st["mx"] = snappedf(a.pos.x, 0.01)
			st["mz"] = snappedf(a.pos.z, 0.01)
			if _wild_state(id) == "huye":   # se espantó antes del tiro
				st.fase = "esperar"
				p.step_t = 0.0
				return t
			var need: float = (Hunting.CLOSE_DRAW_S if close else Hunting.DRAW_S) - p.step_t
			if t < need:
				if close:   # retrocede de a poco mientras tensa (sin salir corriendo: le daría la espalda)
					var back := Vector3(p.position.x - a.pos.x, 0.0, p.position.z - a.pos.z).normalized() * 0.6 * t
					var np := p.position + back
					if (terrain == null or WildlifePlanner.ground_ok(terrain, np.x, np.z)) and (wall_lines.is_empty() or not Walls.person_blocked(p.position, np, wall_lines)): p.position = Vector3(np.x, terrain.ground_height(np.x, np.z) if terrain else p.position.y, np.z)   # contra la empalizada no retrocede (fase 6 de Gemini, 8-dic)
				p.step_t += t
				return 0.0
			if not Archery.shoot(p):   # 7-dic (Archery): sin flechas, o se le rompió el arco: vuelve
				_next(p)
				return t - need
			st.tiros = int(st.get("tiros", 0)) + 1
			var hit: bool = p.rng.randf() < (Hunting.CLOSE_HIT if close else Hunting.hit_chance(d))
			var head := p.position + Vector3.UP * 1.45
			var aim: Vector3 = a.pos + Vector3.UP * 0.9
			if not hit:   # la flecha pasa cerca y se clava en el suelo, más allá
				var off := Vector3(p.rng.randf_range(-1.0, 1.0), 0.0, p.rng.randf_range(-1.0, 1.0)).normalized() * p.rng.randf_range(0.8, 2.2)
				aim = a.pos + off + (a.pos - p.position).normalized() * 2.5
				aim.y = terrain.ground_height(aim.x, aim.z) if terrain else a.pos.y
			arrow_shot.emit(head, aim, hit, d / Hunting.ARROW_V)
			stats["flechas"] = int(stats.get("flechas", 0)) + 1
			if hit and String(a.especie) in ["lobo", "jabali"] and wildlife_run:   # el lobo (12c) y el jabalí (12c-2): una flecha no alcanza
				wildlife_run.damage(id, Fight.ARROW_DMG, p.position, p.id)
				if wildlife.animals.has(id):
					if wildlife_run.state(id) == "huye":   # herido, se va a su guarida: no lo sigue
						_next(p)
						return t - need
					p.step_t = 0.0   # tensa otra vez (el jabalí viene cargando: otra flecha antes de que llegue)
					return t - need
				st.mato = true
				if wildlife.carcasses.has(id): wildlife.carcasses[id]["cabana"] = SaveGame.whole(st, "obra", -1)   # de qué cabaña es (lo busca aunque haya caído fuera de la zona)
				if String(a.especie) == "jabali":
					stats["cazados"] = int(stats.get("cazados", 0)) + 1
					Events.say("%s cazó un jabalí." % p.name.get_slice(" ", 0), "info")
				_next(p)
				return t - need
			if hit:
				wildlife.kill(id, SaveGame.whole(st, "obra", -1))   # de qué cabaña es: lo busca aunque haya caído fuera de su zona
				st.mato = true
				stats["cazados"] = int(stats.get("cazados", 0)) + 1
				var c: Dictionary = wildlife.carcasses[id]
				if wildlife_run: wildlife_run.scare_place(int(a.lugar), p.position)
				p.plan.insert(p.step + 1, Plan.go_to(Hunting.stalk_point(c.pos, p.position, 1.1), "va a buscar " + String(Hunting.prey_words(String(c.especie), bool(c.macho))[0])))
				_next(p)
				return t - need
			if wildlife_run and not String(a.especie) in ["lobo", "jabali"]: wildlife_run.scare(id, p.position)   # al lobo la flecha no lo espanta (el revisor: rompía); el jabalí ni se mueve (no sabe de dónde vino)
			st.fase = "esperar"
			p.step_t = 0.0
			return t - need
		"esperar":
			p.step_t += t
			if p.step_t < Hunting.WAIT_S or _wild_state(id) == "huye": return 0.0
			var spare := minf(p.step_t - Hunting.WAIT_S, t)
			if int(st.get("tiros", 0)) >= Hunting.MAX_SHOTS:
				_fail(p)
				return spare
			st.fase = ""
			p.step_t = 0.0
			return spare
	# Acercarse
	if _wild_state(id) == "huye":
		st.fase = "esperar"
		p.step_t = 0.0
		return t
	var shoot_m := Hunting.shoot_m(String(a.especie))
	if d <= shoot_m and d >= Hunting.SHOOT_MIN:
		st.fase = "apuntar"
		p.step_t = 0.0
		p.walking = false
		return t
	# Se fue de su zona (la manada huyó al errar): no la persigue afuera, vuelve (la auditoría del cazador, 6-dic)
	if st.get("defensa", false) != true and sites:
		var hs: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1))
		if not hs.is_empty():
			var zc := Sites.zone_center(hs)
			if Vector2(a.pos.x - zc.x, a.pos.z - zc.z).length() > float(Sites.BUILDINGS[hs.tipo].get("zona", 0.0)) + Hunting.CHASE_MARGIN:
				_fail(p)
				return t
	st.tramos = int(st.get("tramos", 0)) + 1
	if int(st.tramos) > Hunting.MAX_APPROACH * (4 if st.get("defensa", false) == true else 1):   # se le escapa: vuelve
		_fail(p)
		return t
	var crouch: bool = d <= Hunting.STALK_FROM + 4.0 and st.get("defensa", false) != true   # defendiendo, va derecho
	var defending: bool = st.get("defensa", false) == true
	var to := Hunting.stalk_point(a.pos, p.position, shoot_m - 2.5 if crouch or defending or d < Hunting.SHOOT_MIN else maxf(Hunting.STALK_FROM, shoot_m + 6.0))   # defendiendo, derecho a tiro (el revisor: se paraba a 32 m)
	p.plan.insert(p.step, Plan.stalk(to, id, a.pos, crouch, ("acecha a " + String(Hunting.prey_words(String(a.especie), bool(a.macho))[0])).replace("a el ", "al ") if crouch else "va a cazar"))
	p.step_t = 0.0
	return t

# ── Los lobos (12c; docs/ALDEANOS.md 5.21, Fight) ───────────────────────────
const BLEED_PER_HOUR: float = 2.2   ## el caído en el suelo pierde tanta vida por hora de DÍA (de noche las horas duran menos: se mide en horas de día, si no se desangraba el doble de rápido)
const BLEED_CARRIED: float = 0.3    ## al hombro, apretándole la herida, pierde esta parte
const ALARM_M: float = 22.0         ## los que ven el ataque a menos de esto huyen también (los que tienen el hacha, no)
const SHELTER_S: float = 40.0       ## adentro, al menos tanto (s de juego); sigue mientras haya lobos cerca
const DEFEND_M: float = 70.0        ## el cazador a menos de esto sale a defender
const REST_S: float = 160.0         ## el rescatado, en cama, al menos tanto (unas 8 horas de juego de día)
const RESCUE_SEND_M: float = Decider.RESCUE_MAX   ## (fase 6 de Gemini, 8-dic: era 140 y se decidía hasta 180: entre medio no se despertaba a nadie)  ## al que cae se lo manda a levantar el libre más cerca a menos de esto
var _attack_said := {}              ## guarida → cuándo se avisó (horas de juego): un aviso por ataque
var _rescue_sent := {}              ## persona → cuándo se la mandó a levantar a un caído (horas de juego)
var _fallen_said := {}              ## caído → cuándo se recordó que sigue tendido (horas de juego)

func _set_plan(p: Person, plan: Array) -> void:
	_drop(p)
	_serial[p.id] = _serial.get(p.id, 0) + 1   # sus caminos pedidos ya no valen
	p.plan = plan
	p.step = 0
	_rescues_frame = -1
	_sync_taken_person(p)
	p.step_t = 0.0
	p.walking = false

## Una mordida del lobo `wolf` (WildlifeRun): duele; con poca vida, cae; si no, huye o se defiende, y los
## de alrededor huyen y el cazador sale.
func wolf_bite(p: Person, wolf: int, dmg: float) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0: return
	var armed := p.age(float(Clock.day)) >= PeopleBalance.ADULT_AGE and (Fight.armed_step(p.current_step()) or _plan_has_flag(p, "defensa"))   # con qué peleaba, antes de caer: la herramienta, o el arco del cazador que salió a defender (el que caza ciervos y se topa con los lobos, huye: no pelea)
	if dmg > 0.0: hurt(p, dmg, "las mordidas de los lobos", true)
	if p.health <= 0.0: return
	if p.health <= Fight.FALLEN:   # cae: la manada lo remata o lo deja a punto de morir (decisión del usuario, 6-dic)
		var pack := maxi(wildlife_run.attackers(p.id) if wildlife_run else 1, 1)
		stats["manada_al_caer"] = pack   # para las sondas: cuántos lo atacaban (la chance de que lo rematen)
		if Fight.finishes(p.rng, pack, armed):
			stats["rematados"] = int(stats.get("rematados", 0)) + 1
			hurt(p, p.health, "la manada de lobos", true)   # la lápida dice "de la manada de lobos" (el revisor)
			return
		p.health = minf(p.health, Fight.NEAR_DEATH)
		fall(p)
		return
	_react(p, wolf)
	_alarm(p.position, p.id)
	_call_hunters(wolf, p)

## La manada empezó a acechar a `p` (WildlifeRun): el aviso, y el desarmado corre ya a una casa (si los
## ve a tiempo, se salva: Fight).
func wolves_spotted(p: Person, den: int) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0 or p.out_of_reach(): return   # ya a cubierto en este cuadro (fase 2 de Gemini, 8-dic)
	var now := now_hours()
	if now - float(_attack_said.get(den, -100.0)) > 2.0:
		_attack_said[den] = now
		Events.say("¡Lobos! Acechan a %s cerca de su guarida.%s" % [p.name.get_slice(" ", 0), " Tocá la campana." if sites and sites.has_bell() and sites.ringing_bell() < 0 else ""], "danger")
	if not Fight.armed_step(p.current_step()) or p.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: _flee_home(p)
	_alarm(p.position, p.id)
	var wolf := _wolf_after(p.id)
	if wolf >= 0: _call_hunters(wolf, p)

## El lobo que va por `person`, o -1.
func _wolf_after(person: int) -> int:
	if wildlife == null or wildlife_run == null: return -1
	for id in wildlife.animals:
		if String(wildlife.animals[id].especie) == "lobo" and int(wildlife_run._body(id).get("mira", -1)) == person and wildlife_run.state(id) in ["acecha", "ataca"]: return id
	return -1

## El mordido: con el hacha (o el pico, la pala, el martillo) en la mano, se planta y pelea; si no,
## corre a la casa más cerca.
func _react(p: Person, wolf: int) -> void:
	var st := p.current_step()
	if String(st.get("k", "")) in ["pelear", "refugiarse", "caido"] or st.get("huye", false) == true: return
	if _plan_has_flag(p, "defensa") and _hunting(p, wolf): return   # el cazador que salió a defender sigue tirando (6-dic, el revisor: huía a la primera mordida y lo podían rematar)
	if p.age(float(Clock.day)) >= PeopleBalance.ADULT_AGE and Fight.armed_step(st):
		_set_plan(p, [Plan.fight(wolf, _tool_of(st), "se defiende del lobo")])
	else:
		_flee_home(p)

static func _tool_of(st: Dictionary) -> String:
	match String(st.get("k", "")):
		"construir": return "martillo"
		"taller": return String(st.get("herramienta", "martillo"))
		"enterrar": return "pala"
		"carbonera": return "pala"   # 7-dic: la pala de tapar la carbonera
		"secadero": return ""   # 10-dic: cuelga con las manos
		"nasa": return ""   # 10-dic: levanta la nasa con las manos
		"apisonar": return "martillo" if int(st.get("nivel", 0)) >= 2 else "pala"   # el empedrado se asienta con el martillo (13c)
		"pelear": return String(st.get("herramienta", "hacha"))
	return "hacha"

## Corre a la puerta más cerca (su casa, otra casa terminada o una carpa) y se mete adentro.
func _flee_home(p: Person) -> void:
	var st := p.current_step()
	if st.get("huye", false) == true or String(st.get("k", "")) in ["refugiarse", "caido", "pelear"]: return
	var best := Vector3.INF
	var best_home := -1
	var best_d := INF
	if sites:
		for s in sites.sites:
			if not Sites.is_home(s) or String(s.estado) != "lista": continue
			var door := Sites.door_of(s)
			var d := Vector2(door.x - p.position.x, door.z - p.position.z).length()
			if d < best_d:
				best_d = d
				best = door
				best_home = int(s.id)
	var open_air := best == Vector3.INF   # sin carpas (8-dic): sin ninguna casa, junto a su manta y a la vista (los lobos no salen de su territorio, y el campamento queda lejos)
	if open_air:
		best = manta_of(p)
		if best == Vector3.INF: best = camp
	stats["huidas"] = int(stats.get("huidas", 0)) + 1
	var hide := Plan.shelter(best_home, SHELTER_S, "se refugia de los lobos" if not open_air else "se junta en el campamento, lejos de los lobos", best)
	if open_air: hide["raso"] = true
	_set_plan(p, [Plan.flee(best, "huye de los lobos"), hide])

## Los que ven el ataque a menos de ALARM_M huyen (menos los que tienen la herramienta en la mano: esos
## pelean si los muerden).
func _alarm(at: Vector3, except: int) -> void:
	for q in people.all():
		if q.id == except or q.fallen >= 0.0 or q.out_of_reach() or q.in_cradle: continue   # el de la manta sí se despierta (8-dic: lo ven); el de la torre se queda
		if Vector2(q.position.x - at.x, q.position.z - at.z).length() > ALARM_M: continue
		if q.age(float(Clock.day)) >= PeopleBalance.ADULT_AGE and Fight.armed_step(q.current_step()): continue
		if _is_hunter(q) and Archery.armed(q): continue   # el cazador sin arco huye como los demás (7-dic)
		_flee_home(q)

## El cazador cerca sale a defender: va derecho y le tira al lobo hasta voltearlo o espantarlo.
func _call_hunters(wolf: int, victim: Person) -> void:
	if wildlife == null or not wildlife.animals.has(wolf): return
	var wpos: Vector3 = wildlife.animals[wolf].pos
	for h in people.all():
		if h.id == victim.id or h.fallen >= 0.0 or not _is_hunter(h) or h.carry != "" or not Archery.armed(h): continue   # sin arco o sin flechas no sale a defender (7-dic)
		if h.hidden() or h.health < Decider.REST_BELOW or h.sick != "": continue   # acostado, herido o enfermo, tampoco (fase 2 de Gemini, 8-dic: lo sacaban de la cama de la curandera con 14 de vida)
		if h.plan.slice(h.step).any(func(x): return x.get("defensa", false) == true): continue
		if Vector2(h.position.x - wpos.x, h.position.z - wpos.z).length() > DEFEND_M: continue
		var plan := Plan.hunt(wolf, h.job, wpos, "defiende a %s del lobo" % victim.name.get_slice(" ", 0))
		plan["defensa"] = true
		_set_plan(h, [plan])

func _is_hunter(q: Person) -> bool:
	if q.job < 0 or sites == null or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: return false
	var s := sites.get_site(q.job)
	return not s.is_empty() and bool(Sites.BUILDINGS.get(String(s.tipo), {}).get("caza", false))

# ── La campana (12c-3; docs/ALDEANOS.md 5.21) ───────────────────────────────
const RING_S: float = 14.0          ## s que la toca el que corre a la soga
const BELL_SEND_M: float = 160.0    ## lo oye y se mete a lo sumo el que está a tanto de la campana (la isla es chica: casi todos)
const BELL_MAX_H: float = 4.0       ## horas de juego que suena como mucho: después se calla sola (si el jugador se olvidó, nadie se queda encerrado)
const BELL_OUT_H: float = 1.0       ## el que salió a comer o tomar, o no llegó a la puerta, no vuelve a mandarse adentro por tanto
var _bell_seen := -2                ## la campana que sonaba en el cuadro anterior (para el aviso); -2: recién cargada (sin aviso)
var _bell_t := 0.0
var _bell_since := -1.0             ## desde cuándo suena (horas de juego)
var _bell_out := {}                 ## persona → cuándo salió con hambre o sed
var _bell_failed := {}              ## persona → cuándo no llegó a la puerta

## Cada cuadro: con una campana sonando, que alguien la toque y que todos se metan adentro (el cazador
## no: vigila junto a la campana y sale si los lobos o un jabalí atacan, _call_hunters). Al callarse,
## los que se refugiaron por ella vuelven solos (el paso "refugiarse" la mira).
func _bell_tick() -> void:
	if sites == null: return
	var bell := sites.ringing_bell()
	var now := now_hours()
	if bell != _bell_seen:
		if _bell_seen != -2:   # recién cargada la partida: sin aviso (el revisor)
			if bell >= 0: Events.say("Suena la campana: todos a las casas.", "warning")
			elif _bell_seen >= 0: Events.say("Ya pasó: vuelven a lo suyo.", "info")
		_bell_seen = bell
		_bell_since = float(sites.get_site(bell).get("suena_desde", now)) if bell >= 0 and sites else now   # al cargar, desde cuándo suena de verdad (el tope de 4 h no vuelve a empezar: fase 4 de Gemini, 8-dic)
		_bell_out.clear()
		_bell_failed.clear()
	if bell < 0: return
	if now - _bell_since > BELL_MAX_H:   # se calla sola: nadie se queda encerrado si el jugador se olvidó (el revisor)
		Events.say("La campana sonó %d horas y se calló: vuelven a lo suyo." % int(BELL_MAX_H), "info")
		sites.set_ringing(bell, false)
		return
	var s := sites.get_site(bell)
	var spot := Sites.ring_spot(s)
	var ringer: Person = people.get_person(int(s.get("tocador", -1)))
	if ringer != null and not _plan_has(ringer, ["tocar_campana"]): ringer = null
	if ringer == null and not bool(s.get("tocada", false)):   # el adulto libre más cerca corre a la soga (otro, si al de antes lo cortaron)
		var best: Person = null
		var best_d := INF
		for q in people.all():
			if not _can_ring(q) or vetoed(q.id, "o%d" % int(s.id)): continue   # el que no llegó a la soga, no: otro (fase 3)
			var d := Vector2(q.position.x - spot.x, q.position.z - spot.z).length()
			if d < best_d:
				best_d = d
				best = q
		if best != null:
			s["tocador"] = best.id
			_set_plan(best, [Plan.flee(spot, "corre a tocar la campana"), Plan.ring_bell(bell, s.pos, RING_S, "toca la campana")])
			ringer = best
	var bell_homes: Array = []
	for hs in sites.sites:
		if Sites.is_home(hs) and String(hs.estado) == "lista": bell_homes.append(hs)
	for q in people.all():
		if q == ringer or q.out_of_reach() or q.fallen >= 0.0 or q.carried_by >= 0 or q.in_cradle: continue   # el vigía sigue arriba
		if Vector2(q.position.x - s.pos.x, q.position.z - s.pos.z).length() > BELL_SEND_M: continue
		var st: Dictionary = q.current_step()
		if String(st.get("k", "")) in ["pelear", "caido", "rescatar", "acostar", "tocar_campana", "curar", "curarse"] or st.get("huye", false) == true or st.get("llegada", false) == true: continue   # la cura sigue; la caminata del que llega por mar no se corta
		if q.carry == "herido" or _plan_has(q, ["refugiarse", "rescatar", "acostar"]): continue
		# El que salió a comer o tomar sigue afuera solo mientras come o toma: después, adentro (la auditoría del 7-dic: en
		# esa hora, ya comido, salía a llenar la despensa o con la carretilla, con la campana sonando)
		if now - float(_bell_out.get(q.id, -100.0)) < BELL_OUT_H and _plan_has(q, ["comer", "beber"]): continue   # ("tomar" es agarrar de una pila: también la carretilla y la despensa)
		if now - float(_bell_failed.get(q.id, -100.0)) < BELL_OUT_H: continue
		var hungry := Needs.value(q, Needs.SATIETY) < PeopleBalance.URGENT or Needs.value(q, Needs.THIRST) < PeopleBalance.URGENT
		if _is_hunter(q) and not hungry:   # el cazador vigila junto a la campana, de día y de noche (y sale si atacan: _call_hunters); con hambre, como todos
			if not _plan_has_flag(q, "vigila") and not _plan_has_flag(q, "defensa"):
				var w := Plan.wait(60.0, "vigila con el arco junto a la campana", s.pos)
				w["vigila"] = true
				_set_plan(q, [Plan.go_to(spot + (spot - s.pos).normalized() * 2.5, "va a vigilar junto a la campana"), w])
			continue
		if hungry:
			_bell_out[q.id] = now   # primero come y toma
			continue
		_shelter_from_bell(q, bell, bell_homes)

## La enfermedad (12f), cada NEED_STEP: junta las horas con frío (o las suelta al calor), lo puede resfriar
## y se le pasa cuando se cumple. El azar es suyo (Sickness.roll: la semilla, la persona y la hora).
func _sickness_tick(p: Person, hours: float, sleeping: bool) -> void:
	var cold := Needs.value(p, Needs.WARMTH) < PeopleBalance.COLD
	if cold:
		var ck := "horas_frio_adentro" if sleeping else "horas_frio_afuera"
		stats[ck] = float(stats.get(ck, 0.0)) + hours
	if not sickness: return
	# Adentro de una casa con fuego no se resfría, y el frío juntado afuera se le va rápido al calentarse (7-dic:
	# Sickness.exposed y decay_at; como Farthest Frontier, docs/investigacion/invierno.md)
	var shelter := String(shelter_of(p).lugar)
	var exposed := Sickness.exposed(cold, shelter)
	p.cold_h = Sickness.exposure(p.cold_h, hours, exposed, Sickness.decay_at(shelter))
	var now := float(Clock.day) + Clock.hour / 24.0
	if p.sick != "" and p.sick_until <= now:   # se le pasó
		var was := "del resfrío" if p.sick == Sickness.COLD else "de la " + String(Sickness.KINDS[p.sick].nombre)
		p.sick = ""
		p.sick_cause = ""
		p.cold_h = 0.0   # repuesto, arranca de cero (el revisor: si seguía al frío, recaía en el mismo paso)
		stats["sanados"] = int(stats.get("sanados", 0)) + 1
		Events.say("%s ya está %s %s." % [p.name, "repuesta" if p.sex == "f" else "repuesto", was], "info")
	# Una tirada por paso, con la chance de ESE rato (el revisor: con una tirada por hora y la chance de cada
	# paso, el 15 % por hora quedaba en 0,4 %): el lugar del azar es la décima de minuto de juego
	if p.sick == "" and not p.in_cradle and p.age(float(Clock.day)) >= Sickness.AGE_FROM and Sickness.catches_cold(p.cold_h, hours, exposed, Sickness.roll(Game.seed, p.id, "frio", int(now_hours() * 600.0)), Clock.day):
		fall_sick(p, Sickness.COLD, _cold_cause(p))

## Por qué pasó frío, para la carta y el aviso (12f): donde estaba.
func _cold_cause(p: Person) -> String:
	var coat := Clothing.wearing(p.coat_until, float(Clock.day) + Clock.hour / 24.0)
	match String(shelter_of(p).lugar):
		"carpa": return "pasó frío al raso" + ("" if coat else ", sin abrigo")
		"casa_fria": return "pasó frío en su casa sin leña"
		"casa": return "pasó frío"   # en la casa con fuego ya no se resfría (Sickness.exposed, 7-dic): queda por las dudas
	return "pasó frío afuera" + ("" if coat else ", sin abrigo")

## Se enferma (12f): de qué y por qué. No deja lo que tiene en las manos: al decidir otra vez, hace cama.
func fall_sick(p: Person, kind: String, cause: String) -> void:
	p.sick = kind
	p.sick_cause = cause
	p.sick_until = Sickness.ends_at(kind, float(Clock.day) + Clock.hour / 24.0)
	p.cold_h = 0.0
	stats["enfermos"] = int(stats.get("enfermos", 0)) + 1
	stats["enfermos_" + kind] = int(stats.get("enfermos_" + kind, 0)) + 1
	Events.say(Sickness.alert(p.name, kind, cause), "warning", p.position)

## La obra que nadie va a construir (no hay peones libres) avisa una vez, con su nombre y el porqué; vuelve a
## poder avisar cuando se destraba (Sites.stalled_why; el año emulado del 5-dic: la choza del pescador
## seguía al 0 % el día 18 y nadie lo sabía).
var _stall_hour := -1
var _cemetery_full_said := false   ## ya se avisó que el cementerio está lleno (vuelve a poder cuando hay lugar o nadie espera)
var _cemetery_primed := false

## El cementerio lleno con cuerpos esperando avisa una vez (5.19 7b: "El cementerio está lleno: trazá otro.";
## decidido el 4-dic y no estaba hecho: en la aldea de muestra 23 cuerpos esperaban a 12 lugares sin que se
## supiera).
func _check_cemetery_full() -> void:
	var full := burials.cemetery_full(deaths, sites)
	if full and not _cemetery_full_said and _cemetery_primed: Events.say(Burials.full_text(), "warning")
	_cemetery_full_said = full
	_cemetery_primed = true   # la primera vuelta (al cargar la partida) solo anota: no repite el aviso (como las obras)
var _stalled_primed := false   ## ya pasó la primera vuelta del aviso de obras (la de cargar la partida, que no avisa)
var _obra_still := {}   ## id de la obra → [lo que tenía (material y trabajo), desde cuándo está igual en horas de juego] (no se guarda)
func _check_stalled() -> void:
	var day := float(Clock.day)
	var free := 0
	for p in people.all():   # los que pueden construir: sin puesto, ni niños, ni enfermos, ni caídos (el revisor)
		if p.job < 0 and p.stage(day) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0: free += 1
	var avail: Dictionary = stocks.free_all() if stocks else {}
	var quiet := not _stalled_primed   # la primera vuelta (al cargar) solo anota: no repite de golpe los avisos (el revisor)
	_stalled_primed = true
	for id in _obra_still.keys():   # las obras terminadas o quitadas
		if not Sites.in_works(sites.get_site(int(id))): _obra_still.erase(id)
	for st in sites.sites:
		if not Sites.in_works(st): continue   # la mejora de una casa también avisa si se traba (el revisor: sin aserradero quedaba parada en silencio)
		var coming := 0
		for k in Sites.asks_of(st): coming += sites.incoming(int(st.id), k)
		var upgrading: bool = st.has("mejora")
		var beast: String = wildlife.danger_place(st.pos) if wildlife else ""   # junto a los lobos o a un jabalí nadie le lleva nada ni la levanta (6-dic): que se sepa por qué
		if beast != "":
			if not bool(st.get("aviso_peligro", false)):
				st["aviso_peligro"] = true
				if not quiet: Events.say("%s no avanza: está %s. Nadie va a ir mientras sigan ahí." % [_upgrade_label(st) if upgrading else UIStyle.first_upper(Sites.named(String(st.tipo))), "en el territorio de los lobos" if beast == "lobo" else "junto al revolcadero de un jabalí"], "warning")
			continue
		st.erase("aviso_peligro")
		var why := Sites.stalled_why(false, sites.builders_of(int(st.id)), coming, free, not upgrading and Sites.BUILDINGS[st.tipo].has("camas") and sites.homeless > 0)
		var label := _upgrade_label(st) if upgrading else Sites.named(String(st.tipo))
		label = label.left(1).to_upper() + label.substr(1)
		if why == "":
			st.erase("aviso_peones")
		elif not bool(st.get("aviso_peones", false)):
			st["aviso_peones"] = true
			if not quiet: Events.say("%s no avanza: %s. Sacá a alguien de un puesto." % [label, why], "warning")
		# Lleva días sin avanzar aunque haya peones (están con otras obras): que el jugador sepa a qué darle prioridad
		var sig := Sites.work_done(st)
		var got: Dictionary = Sites.got_of(st)
		for k in got: sig += float(got[k]) * 1000.0
		sig += float(Sites.clearing_left(st, harvest.gone if harvest else {}, {}).en_pie) * 1.0e6   # talar lo que tapa su lugar también es avanzar (6-dic)
		var rec: Array = _obra_still.get(int(st.id), [])
		if rec.is_empty() or float(rec[0]) != sig:
			_obra_still[int(st.id)] = [sig, now_hours()]
			st.erase("aviso_lento")
			continue
		var lacking := ""   # un material que le falta y que no queda libre en ninguna pila: la prioridad no la destraba (el revisor)
		for k in Sites.asks_of(st):
			if sites.missing(int(st.id), k) > 0 and int(avail.get(k, 0)) <= 0: lacking = String(Stocks.catalog(k).get("nombre", k))
		var left := Sites.clearing_left(st, harvest.gone if harvest else {}, harvest.marked if harvest else {})   # su lugar sin limpiar (6-dic)
		var stuck := 0   # de lo que sigue en pie, lo que nadie va a talar ahora: junto a los lobos o el jabalí, o donde no se llega
		if harvest and int(left.en_pie) > 0:
			for tid in st.get("talar", []):
				if harvest.gone.has(int(tid)): continue
				if harvest.blocked(int(tid), now_hours()) or (wildlife_run != null and wildlife_run.danger_at(harvest.nodes[int(tid)].pos, 8.0)): stuck += 1
		var slow := Sites.slow_why(now_hours() - float(rec[1]), free, int(st.get("prioridad", 0)) > 0, lacking, int(left.en_pie), int(left.sin_marcar), stuck)
		if slow != "" and not bool(st.get("aviso_lento", false)):
			st["aviso_lento"] = true
			if not quiet: Events.say("%s no avanza hace %d días: %s." % [label, int((now_hours() - float(rec[1])) / 24.0), slow], "warning")
	_check_roads(free, quiet)
	_check_houses(quiet)

## "La mejora de la casa" o "La mejora del ayuntamiento" (8-dic).
static func _upgrade_label(st: Dictionary) -> String:
	return "La mejora del ayuntamiento" if String(st.get("tipo", "")) == TownHall.TIPO else "La mejora de la casa"

## Las casas que ya pueden crecer (5.23): un aviso por casa y por nivel, la primera vez que tienen todo
## cubierto (la mejora la pide el jugador desde la ficha, como en Farthest Frontier).
func _check_houses(quiet: bool) -> void:
	if sites == null or people == null: return
	var now_d := float(Clock.day) + Clock.hour / 24.0
	for s in sites.sites:
		if not Sites.is_home(s) or String(s.tipo) != "choza" or s.has("mejora"): continue
		var nx := HouseLevels.next_level(Sites.level_of(s))
		if nx < 0 or int(s.get("aviso_nivel", 0)) >= nx: continue
		if not sites.unlock_all and nx > TownHall.house_level_allowed(sites.town_level()): continue   # el ayuntamiento todavía no la deja (8-dic): avisa cuando sí
		var residents: Array = people.all().filter(func(p): return p.home == int(s.id))
		if residents.is_empty(): continue
		if not bool(HouseLevels.check(Sites.house_snapshot(s, residents, now_d), nx).puede): continue
		s["aviso_nivel"] = nx
		var who: String = residents[0].name.get_slice(" ", 0)
		if not quiet: Events.say("La casa de %s puede crecer a %s: tiene lo que pide (mirá su ficha)." % [who, HouseLevels.title(nx).to_lower()], "info")

const ROAD_STILL_H: float = 24.0   ## un camino sin avanzar un día entero: se avisa por qué (13a)

## Los caminos que no avanzan (13a): un aviso por camino, no por tramo, cuando pasa un día sin
## apisonar nada y hay un porqué que el jugador puede arreglar (los árboles sin marcar, enseguida).
func _check_roads(free: int, quiet: bool) -> void:
	if roads == null: return
	var gone: Dictionary = harvest.gone if harvest else {}
	var marked: Dictionary = harvest.marked if harvest else {}
	var stone_free := -1   # la piedra libre para los caminos (13c), una vez por chequeo y solo si alguno la espera
	for r in roads.roads:
		var pr := Roads.progress_of(r, gone, marked)
		pr["sin_piedra"] = roads.stone_short(int(r.id))   # la que ya va en camino no falta (el revisor)
		if int(pr.hechos) >= int(pr.total):
			r.erase("quieto")
			r.erase("aviso")
			continue
		var rec: Array = r.get("quieto", [])
		if rec.is_empty() or int(rec[0]) != int(pr.avance):   # la piedra que llega también es avanzar (13c)
			r["quieto"] = [int(pr.avance), now_hours()]
			r.erase("aviso")
			continue
		if int(pr.sin_piedra) > 0 and stone_free < 0: stone_free = Decider.road_stone_free(stocks, sites)
		var why := Roads.stalled_why(pr, free, roads.workers_of(int(r.id)), stone_free if int(pr.sin_piedra) > 0 else -1, int(r.get("prioridad", 0)) == 1)
		var due := now_hours() - float(rec[1]) >= ROAD_STILL_H or int(pr.sin_marcar) > 0 or (int(pr.sin_piedra) > 0 and stone_free == 0)
		if why != "" and due and not bool(r.get("aviso", false)):
			r["aviso"] = true
			var up := Roads.upgrade_of(r)
			var what := "La mejora a %s del camino de %d m" % [Roads.LEVELS[int(up.nivel)], int(round(Roads.length_of(r.puntos)))] if not up.is_empty() else "El camino de %d m" % int(round(Roads.length_of(r.puntos)))
			if not quiet: Events.say("%s no avanza: %s." % [what, why], "warning")

## ¿Hay enfermedad? (12f) Solo para medir: el año emulado con `enfermedad=0` la apaga para comparar.
var sickness := true

## Cuántos no tienen abrigo (12e), para repartir la pila: [adultos, todos]. Una vez por cuadro.
var _coatless_frame := -1
var _coatless_cache: Array = [0, 0]
func _coatless() -> Array:
	if _coatless_frame == frame: return _coatless_cache
	_coatless_frame = frame
	var now := float(Clock.day) + Clock.hour / 24.0
	var adults := 0
	var all := 0
	for q in people.all():
		if q.in_cradle or Clothing.wearing(q.coat_until, now): continue
		all += 1
		if q.age(float(Clock.day)) >= PeopleBalance.ADULT_AGE: adults += 1
	_coatless_cache = [adults, all]
	return _coatless_cache

## ¿Tiene en lo que le queda del plan un paso de estos? (sin copiar el plan: corre seguido)
func _plan_has(q: Person, kinds: Array) -> bool:
	for i in range(q.step, q.plan.size()):
		if String(q.plan[i].get("k", "")) in kinds: return true
	return false

func _plan_has_flag(q: Person, flag: String) -> bool:
	for i in range(q.step, q.plan.size()):
		if q.plan[i].get(flag, false) == true: return true
	return false

func _can_ring(q: Person) -> bool:
	if q.fallen >= 0.0 or q.carried_by >= 0 or q.carry == "herido" or q.resting() or q.out_of_reach() or String(q.current_step().get("k", "")) == "dormir" or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: return false   # durmiendo en el suelo, como en su manta (fase 2 de Gemini, 8-dic)
	if q.health < Decider.REST_BELOW or _is_hunter(q) or q.sick != "": return false   # ni el herido ni el enfermo (12f)
	if wildlife_run and (wildlife_run.hunted(q.id) or wildlife_run.danger_at(q.position, 0.0)): return false   # no se manda al poste al que tienen los lobos encima (el revisor)
	return not String(q.current_step().get("k", "")) in ["pelear", "caido", "rescatar", "acostar", "curar", "curarse", "refugiarse"] and q.current_step().get("huye", false) != true

## Se mete en la casa más cerca, a paso ligero, y se queda mientras suene (sin ninguna casa, en su manta, a la vista).
func _shelter_from_bell(q: Person, bell: int, pre_homes: Variant = null) -> void:
	var best := Vector3.INF
	var best_home := -1
	var best_d := INF
	var homes_list: Array = pre_homes if pre_homes is Array else (sites.sites if sites else [])
	for h in homes_list:
		if not Sites.is_home(h) or String(h.estado) != "lista": continue
		var door := Sites.door_of(h)
		var d := Vector2(door.x - q.position.x, door.z - q.position.z).length()
		if d < best_d:
			best_d = d
			best = door
			best_home = int(h.id)
	var open_air := best == Vector3.INF   # sin carpas (8-dic): sin ninguna casa, a su manta, a la vista
	if open_air:
		best = manta_of(q)
		if best == Vector3.INF: best = camp
	var go := Plan.go_to(best, "va a la casa: suena la campana" if not open_air else "va al campamento: suena la campana")
	go["corre"] = Plan.BACK_OFF_PACE
	var hide := Plan.shelter(best_home, 1.0, "se refugia: suena la campana" if not open_air else "espera en el campamento: suena la campana", best, bell)
	if open_air: hide["raso"] = true
	_set_plan(q, [go, hide])

# ── El jabalí (12c-2; Fight, WildlifeRun._think_boar) ───────────────────────
var _veto := {}   ## "persona|lugar" → hasta qué hora no lo intenta: desde donde está no llega ("o<obra>", "h<caído>"; fase 3 de Gemini, el revisor: el fallo de uno no tiene que dejar de lado la campana, la curandera o una casa para todos; no se guarda)
const VETO_H := 1.0
const FAR_PAUSE_S := 15.0   ## el que no llega a lo que eligió espera un rato antes de decidir de nuevo (si no, pedía caminos sin parar)
var _rescue_wait := {}   ## caído → hasta cuándo (horas de juego) nadie va: al que iba le gruñó el jabalí (6-dic; no se guarda)
var _rescue_said := {}   ## caído → [el motivo que se avisó, cuándo] (6-dic; no se guarda)
const RESCUE_WAIT_H: float = 1.5   ## lo que tarda el jabalí en volver a moverse por su lugar (hoza de 18 a 50 s: una hora de juego son 15)
var _boar_said := {}   ## guarida → cuándo se avisó (horas de juego)

## Un jabalí le gruñe a `p`: se aleja a paso ligero para el otro lado (no es una huida: el jabalí avisa).
## El cazador que lo está cazando no; el que lleva a un herido o una presa al hombro sigue (ya se aleja
## despacio, y soltarlo sería peor). El que IBA a levantar a un caído también se aleja (6-dic): seguir era
## caer al lado (en la aldea de muestra, cadenas de nueve, uno detrás del otro); el rescate vuelve a salir
## cuando el jabalí se aparta del caído (_wolf_near).
func boar_grunt(p: Person, boar: int) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0 or p.out_of_reach() or wildlife == null or not wildlife.animals.has(boar): return   # el que duerme al raso sí lo oye: el jabalí lo ve (revisión de Gemini, 8-dic)
	var st := p.current_step()
	if st.get("aleja", false) == true or st.get("huye", false) == true or String(st.get("k", "")) in ["pelear", "caido", "refugiarse"]: return
	if p.carry == "herido" or p.carry.begins_with("presa_") or _hunting(p, boar): return
	for i in range(p.step, p.plan.size()):   # iba a levantar a un caído: ese espera un rato (si no, va y vuelve sin parar: el revisor)
		if String(p.plan[i].get("k", "")) == "rescatar":
			var fallen_id := SaveGame.whole(p.plan[i], "herido", -1)
			_rescue_wait[fallen_id] = now_hours() + RESCUE_WAIT_H
			var fallen := people.get_person(fallen_id)
			if fallen: _say_rescue_blocked(fallen, "grunido", p.name.get_slice(" ", 0))
			break
	var a: Dictionary = wildlife.animals[boar]
	_set_plan(p, [Plan.back_off(_away_from(a.pos, p.position, Fight.GRUNT_M + 8.0), "se aleja: un jabalí le gruñe")])
	stats["alejados"] = int(stats.get("alejados", 0)) + 1
	_say_boar(int(a.lugar), "Un jabalí le gruñó a %s: se aleja de su revolcadero." % p.name.get_slice(" ", 0), "warning")

## Un jabalí carga contra `p`: corre para afuera de su lugar (el jabalí no lo sigue más allá). El cazador
## que lo hirió no corre: le sigue tirando y, si lo alcanza, saca el cuchillo (PeopleSim._hunt).
func boar_charge(p: Person, boar: int) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0 or p.out_of_reach() or wildlife == null or not wildlife.animals.has(boar): return   # a cubierto, no (como el gruñido; fase 2 de Gemini, 8-dic)
	var a: Dictionary = wildlife.animals[boar]
	_say_boar(int(a.lugar), "¡Un jabalí carga contra %s!" % p.name.get_slice(" ", 0), "danger")   # (sin "tocá la campana": la carga dura segundos)
	if _hunting(p, boar) or String(p.current_step().get("k", "")) == "pelear": return
	if p.carry == "herido" or p.carry.begins_with("presa_"): return   # con un herido o una presa al hombro sigue a su paso: soltarlos en el revolcadero sería peor (el revisor)
	_boar_flee(p, a)

## Un colmillazo: duele; con poca vida, cae (y el jabalí lo suelta); si no, sigue corriendo.
func boar_gore(p: Person, boar: int, dmg: float) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0: return
	if dmg > 0.0: hurt(p, dmg, "los colmillos de un jabalí", true)
	if p.health <= 0.0: return
	if p.health <= Fight.FALLEN:
		fall(p)
		return
	if wildlife and wildlife.animals.has(boar) and not _hunting(p, boar) and String(p.current_step().get("k", "")) != "pelear" and p.current_step().get("huye", false) != true and p.carry != "herido" and not p.carry.begins_with("presa_"):
		_boar_flee(p, wildlife.animals[boar])

func _boar_flee(p: Person, a: Dictionary) -> void:
	var pl: Dictionary = wildlife.place(int(a.lugar))
	var den: Vector3 = pl.get("centro", a.pos)
	var out_m: float = float(pl.get("radio", 14.0)) + float(Wildlife.SPECIES.jabali.suelta) + 6.0
	var from: Vector3 = den if Vector2(p.position.x - den.x, p.position.z - den.z).length() > 1.0 else a.pos
	stats["huidas"] = int(stats.get("huidas", 0)) + 1
	_set_plan(p, [Plan.flee(_away_from(from, p.position, out_m - Vector2(p.position.x - from.x, p.position.z - from.z).length() + 2.0), "huye del jabalí")])

## ¿Está cazando al animal `id`? (su plan lo nombra)
func _hunting(p: Person, id: int) -> bool:
	for i in range(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		if SaveGame.whole(st, "presa", -1) == id or (String(st.get("k", "")) == "pelear" and SaveGame.whole(st, "lobo", -1) == id): return true
	return false

## Un punto `dist` m más allá de `pos`, para el lado contrario de `from`, donde se pueda caminar.
func _away_from(from: Vector3, pos: Vector3, dist: float) -> Vector3:
	var dir := Vector2(pos.x - from.x, pos.z - from.z)
	if dir.length() < 0.01: dir = Vector2(1, 0)
	dir = dir.normalized()
	for k in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var q := Vector2(pos.x, pos.z) + dir.rotated(k) * maxf(dist, 3.0)
		if terrain == null or WildlifePlanner.ground_ok(terrain, q.x, q.y): return Vector3(q.x, terrain.ground_height(q.x, q.y) if terrain else pos.y, q.y)
	return pos

func _say_boar(den: int, text: String, level: String) -> void:
	var now := now_hours()
	var key := "%d·%s" % [den, level]
	if now - float(_boar_said.get(key, -100.0)) < 1.0: return
	_boar_said[key] = now
	Events.say(text, level)

## Cae (12c): tendido, malherido; se desangra hasta que lo levanten. Se manda a levantarlo al libre más
## cerca que no esté en peligro.
func fall(p: Person) -> void:
	p.fallen = float(Clock.day) + Clock.hour / 24.0
	_fallen_frame = -1
	_rescues_frame = -1
	_set_plan(p, [Plan.fallen("está tendida: no puede más" if p.sex == "f" else "está tendido: no puede más")])
	stats["caidos"] = int(stats.get("caidos", 0)) + 1
	var hours := int(ceil(bleed_hours_left(p.health)))
	var f := p.sex == "f"
	Events.say("%s quedó %s, malherid%s. Hay que %s: le quedan unas %d horas." % [p.name.get_slice(" ", 0), "tendida" if f else "tendido", "a" if f else "o", "levantarla" if f else "levantarlo", hours], "danger")
	_send_rescuer(p)

## El más cerca que pueda (adulto, libre de lo urgente, fuera de peligro) deja lo que hace y decide: el
## rescate le gana a todo menos a lo urgente (Decider). Si los lobos todavía están, espera.
func _send_rescuer(p: Person) -> void:
	if wildlife_run and wildlife_run.hunted(p.id): return   # lo están atacando: eso ya lo dice el aviso del ataque
	var blocker := _rescue_blocker(p.position, Decider.RESCUE_CLEAR)   # la misma compuerta que el que decide (el revisor del 6-dic: por acá se salteaba la espera del jabalí)
	if blocker == "" and wildlife_run and wildlife_run.danger_at(p.position, -4.0):   # en lo hondo del territorio o del revolcadero
		blocker = "lobos" if wildlife.danger_place(p.position, -4.0) == "lobo" else "jabali"
	if blocker == "" and wildlife_run and GameClock.is_night_hour(Clock.hour) and wildlife_run.danger_at(p.position, 8.0, ["lobo"]):   # de noche el Decider no entra al territorio de los lobos (+8 m) hasta que amanece: no se despierta a nadie para nada, y se dice por qué (6-dic, sonda_lobos_aldea: al caído del borde lo dejaban sin aviso)
		blocker = "lobos_noche"   # esperan la mañana, no que se vayan (el revisor del 6-dic: el aviso decía "a que se vayan")
	if blocker != "":
		_say_rescue_blocked(p, blocker)
		return
	var now := now_hours()
	if float(_rescue_wait.get(p.id, -1.0)) > now: return   # al último que iba le gruñó el jabalí: se espera un rato
	var best: Person = null
	var best_d := INF
	var anyone := false   # alguien que podría ir (aunque se lo haya mandado hace poco y eligió otra cosa)
	for q in people.all():
		if q.id == p.id or q.fallen >= 0.0 or q.in_cradle or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: continue
		if q.health < Decider.REST_BELOW or q.sick != "": continue   # herido él también, o enfermo (12f)
		var st: Dictionary = q.current_step()
		if String(st.get("k", "")) in ["pelear", "rescatar", "acostar", "reposar", "paciente"] or st.get("huye", false) == true or st.get("aleja", false) == true or q.carry == "herido" or q.carry == "cuerpo": continue   # ni al que se aleja del jabalí ni al que lleva un muerto (el revisor)
		if String(st.get("k", "")) == "refugiarse" and not st.has("campana"): continue   # de los lobos no sale; de la campana sí, a levantar a un caído (el revisor: nadie lo levantaba)
		if String(st.get("k", "")) == "vigilar": continue   # el vigía sigue arriba, como con la alarma y la campana (fase 2 de Gemini, 8-dic)
		if vetoed(q.id, "h%d" % p.id): continue   # desde donde está no llega (fase 3)
		var d := Vector2(q.position.x - p.position.x, q.position.z - p.position.z).length()
		if d < RESCUE_SEND_M: anyone = true
		if now - float(_rescue_sent.get(q.id, -100.0)) < 0.5: continue   # ya se lo mandó hace poco y eligió otra cosa (el revisor: lo despertaba toda la noche)
		if d < best_d and d < RESCUE_SEND_M:
			best_d = d
			best = q
	if best:
		_rescue_sent[best.id] = now
		interrupt(best)   # también al que duerme: lo despiertan los gritos (el rescate le gana a dormir)
	elif not anyone:
		_say_rescue_blocked(p, "lejos")   # nadie que pueda a RESCUE_SEND_M (el revisor del 6-dic: no se avisaba nada)

## Avisa una vez por qué nadie va a levantar a `p` (6-dic, pedido del usuario), con lo que puede hacer el
## jugador: el cazador contra el jabalí, la campana contra los lobos.
func _say_rescue_blocked(p: Person, blocker: String, who: String = "") -> void:
	if people.get_person(p.id) == null: return
	# Una vez por motivo; el mismo, recién a las dos horas (el revisor del 6-dic: se borraba al mandar a alguien
	# aunque no fuera, y con un lobo en el borde de los 20 m se repetía; después del gruñido ya no avisaba de los lobos)
	# (los lobos de cerca y los de noche son el mismo motivo: en una partida de verdad se alternaban y salían
	# cinco avisos en cinco horas)
	var now := now_hours()
	var why := "lobos" if blocker.begins_with("lobos") else blocker
	var last: Array = _rescue_said.get(p.id, ["", -100.0])
	if String(last[0]) == why and now - float(last[1]) < 2.0: return
	_rescue_said[p.id] = [why, now]
	var hint := ""
	if blocker in ["lobos", "lobos_noche"]:
		if sites and sites.has_bell() and sites.ringing_bell() < 0: hint = "Tocá la campana: todos adentro y el cazador sale."
	elif sites:
		var lodges: Array = sites.sites.filter(func(sd): return String(sd.estado) == "lista" and bool(Sites.BUILDINGS[sd.tipo].get("caza", false)))
		if not lodges.is_empty() and not lodges.any(func(sd): return bool(sd.get("jabali", false))): hint = "El cazador puede ir por él: «Cazar jabalíes», en su cabaña."
	Events.say(rescue_blocked_text(p.name.get_slice(" ", 0), blocker, int(ceil(bleed_hours_left(p.health))), hint, who), "warning")

## Los caídos y quién va a levantar a cada uno (para el Decider): caído → rescatador. El caído que espera que
## el jabalí se aparte (al que iba le gruñó: _rescue_wait) también figura, con -1: por ahora nadie va.
## `pid` no lo intenta un rato: desde donde está no llega a `target`. true si es nuevo (para avisar una vez).
func _veto_for(pid: int, target: String) -> bool:
	var first := not vetoed(pid, target)
	_veto["%d|%s" % [pid, target]] = now_hours() + VETO_H
	return first

func vetoed(pid: int, target: String) -> bool:
	var k := "%d|%s" % [pid, target]
	if not _veto.has(k): return false
	if now_hours() >= float(_veto[k]):
		_veto.erase(k)
		return false
	return true

## Los caídos que `p` no tiene que ir a levantar: los de rescues() y los que desde donde está no alcanza (fase 3).
## Las nasas que alguien ya va a revisar o reparar (10-dic, Traps): obra → quién. Sale de los planes, como los
## rescates: se suelta solo cuando el plan se termina, falla, se interrumpe o la persona se muere. Sin caché por
## cuadro: dos pescadores que deciden en el mismo cuadro tienen que ver el plan del primero (solo la piden ellos).
func _trap_claims() -> Dictionary:
	var out := {}
	for q in people.all():
		for i in range(q.step, q.plan.size()):
			var st: Dictionary = q.plan[i]
			if String(st.get("k", "")) == "nasa": out[SaveGame.whole(st, "obra", -1)] = q.id
	return out

## ¿Trabaja en una choza del pescador? (las nasas de su zona son suyas)
func _fishes(p: Person) -> bool:
	var js := job_site(p)
	return not js.is_empty() and String(Sites.BUILDINGS.get(String(js.get("tipo", "")), {}).get("cosecha", "")) == "pesca"

func _rescues_for(p: Person) -> Dictionary:
	var base: Dictionary
	if frame > 0 and _rescues_frame == frame:
		base = _rescues_cache
	else:
		base = rescues()
		if frame > 0:
			_rescues_frame = frame
			_rescues_cache = base
	var out := base.duplicate()
	for q in fallen_people():
		if vetoed(p.id, "h%d" % q.id): out[q.id] = -1
	return out

## Lo cazado que `p` no tiene que ir a buscar: lo de hunts() y lo que desde donde está no alcanza (el veto "c<id>").
func _hunts_for(p: Person) -> Dictionary:
	var out := hunts()
	if wildlife:
		for id in wildlife.carcasses:
			if vetoed(p.id, "c%d" % int(id)): out[int(id)] = -1
	return out

func rescues() -> Dictionary:
	var out := {}
	var now := now_hours()
	for id in _rescue_wait.keys():
		if float(_rescue_wait[id]) > now: out[int(id)] = -1
		else: _rescue_wait.erase(id)
	for q in people.all():
		for i in range(q.step, q.plan.size()):
			var st: Dictionary = q.plan[i]
			if String(st.get("k", "")) in ["rescatar", "acostar"]: out[SaveGame.whole(st, "herido", -1)] = q.id
	return out

func fallen_people() -> Array:
	if frame > 0 and _fallen_frame == frame:
		var ok := true
		for q in _fallen_cache:
			if (q as Person).fallen < 0.0 or (q as Person).carried_by >= 0:
				ok = false
				break
		if ok: return _fallen_cache
	var list := people.all().filter(func(q): return q.fallen >= 0.0 and q.carried_by < 0)
	if frame > 0:
		_fallen_frame = frame
		_fallen_cache = list
	return list

## El caído: pierde vida (en el suelo, BLEED_PER_HOUR; al hombro, la mitad); al hombro, va donde va el
## que lo lleva. Sin vida, muere de sus heridas.
func _bleed(p: Person, dt: float) -> void:
	p.walking = false
	if p.current_step().get("k") != "caido": _set_plan(p, [Plan.fallen("está tendido: no puede más")])
	var carrier := people.get_person(p.carried_by) if p.carried_by >= 0 else null
	if p.carried_by >= 0 and (carrier == null or carrier.carry != "herido"):   # el que lo llevaba ya no: queda donde estaba
		p.carried_by = -1
		carrier = null
	if carrier: p.position = carrier.position
	var hours := dt / GameClock.SECONDS_PER_DAY_HOUR
	p.health -= BLEED_PER_HOUR * hours * (BLEED_CARRIED if carrier else 1.0)
	p.combat_left = PeopleBalance.COMBAT_SHOW   # la barrita a la vista mientras se desangra
	var f := p.sex == "f"
	p.plan[0]["que"] = (("la" if f else "lo") + " llevan a una cama") if carrier else "está %s, malherid%s: le quedan %d horas si nadie %s levanta" % ["tendida" if f else "tendido", "a" if f else "o", int(ceil(bleed_hours_left(p.health))), "la" if f else "lo"]
	if p.health <= 0.0:
		p.health = 0.01
		die(p, "sus heridas" if p.wound_cause == "" else "las heridas: " + p.wound_cause)
		return
	# Mientras nadie va: cada tanto se manda al libre más cerca (si los lobos ya se fueron) y, cada dos
	# horas, se recuerda que sigue tendido
	p.need_t += dt
	if p.need_t >= 6.0:
		p.need_t = 0.0
		if not rescues().has(p.id) and carrier == null:
			_send_rescuer(p)
			var now := now_hours()
			if now - float(_fallen_said.get(p.id, now)) >= 2.0:
				Events.say("%s sigue %s: le quedan unas %d horas." % [p.name.get_slice(" ", 0), "tendida" if p.sex == "f" else "tendido", int(ceil(bleed_hours_left(p.health)))], "danger")
				_fallen_said[p.id] = now
			elif not _fallen_said.has(p.id): _fallen_said[p.id] = now

## El paso "pelear" (12c): de frente al lobo, un golpe cada Fight.SWING_S si lo alcanza. Termina cuando
## ya ningún lobo lo ataca (se fue, huyó o murió); si el suyo murió y otro lo ataca, sigue con ese.
func _fight(p: Person, st: Dictionary, t: float) -> float:
	var wolf := SaveGame.whole(st, "lobo", -1)   # el animal (lobo o jabalí: la clave quedó del 12c)
	if wildlife == null or not wildlife.animals.has(wolf):
		wolf = _wolf_after(p.id)
		if wolf < 0 and wildlife_run: wolf = wildlife_run.boar_after(p.id)
		if wolf < 0:
			_next(p)
			return t
		st.lobo = wolf
	var a: Dictionary = wildlife.animals[wolf]
	var dir := Vector3(a.pos.x - p.position.x, 0.0, a.pos.z - p.position.z)
	if dir.length() > 0.01: p.heading = dir.normalized()
	st["mx"] = snappedf(a.pos.x, 0.01)
	st["mz"] = snappedf(a.pos.z, 0.01)
	p.step_t += t
	if p.step_t > 4.0 and not (wildlife_run and wildlife_run.hunted(p.id)):   # ya no lo atacan: vuelve a lo suyo
		_next(p)
		return 0.0
	st["golpe"] = float(st.get("golpe", Fight.SWING_S * 0.5)) - t
	if float(st.golpe) <= 0.0:
		st.golpe = float(st.golpe) + Fight.SWING_S
		if dir.length() <= Fight.REACH + 0.6 and wildlife_run:
			var tool := String(st.get("herramienta", "hacha"))
			var dmg := Fight.swing(p.rng)
			var kind := String(a.especie)
			stats["golpes"] = int(stats.get("golpes", 0)) + 1
			wildlife_run.damage(wolf, dmg, p.position, p.id)
			if not wildlife.animals.has(wolf):
				Events.say("%s mató %s %s." % [p.name.get_slice(" ", 0), "un jabalí" if kind == "jabali" else "un lobo", {"pico": "a golpes de pico", "pala": "a palazos", "martillo": "a martillazos"}.get(tool, "a hachazos")], "info")
				if kind == "jabali": stats["cazados"] = int(stats.get("cazados", 0)) + 1
	if p.step_t > 60.0: _next(p)
	return 0.0

## Al cargar (12b): un cuerpo que alguien llevaba al hombro sin estar ya en su plan queda en el suelo.
func restore_hunts() -> void:
	if wildlife == null: return
	var carried := {}
	for c in wildlife.carcasses.values():
		if int(c.por) < 0: continue
		var q := people.get_person(int(c.por))
		if q == null or not q.carry.begins_with("presa_") or carried.has(q.id):
			c.por = -1
			if terrain: c.pos = Vector3(c.pos.x, terrain.ground_height(c.pos.x, c.pos.z), c.pos.z)
		else: carried[q.id] = true
	for q in people.all():   # lleva un ciervo que ya no existe: suelta
		if q.carry.begins_with("presa_") and not carried.has(q.id):
			q.carry = ""
			q.carry_n = 0
	for q in people.all():   # el herido al hombro (12c): el que lo lleva y el llevado, de acuerdo
		if q.carry == "herido" and not people.all().any(func(o): return o.carried_by == q.id):
			q.carry = ""
			q.carry_n = 0
		if q.carried_by >= 0:
			var c := people.get_person(q.carried_by)
			if c == null or c.carry != "herido": q.carried_by = -1

## Una partida cargada (8-dic; la revisión de Gemini: los acostados quedaban sin manta debajo y dos podían terminar
## en la misma): de quién es cada manta no se guarda, se rearma de los planes. Primero los acostados al raso (la que
## tienen debajo), después los que iban caminando hacia la suya.
func restore_mantas() -> void:
	_manta.clear()
	if mantas.is_empty(): return
	for q in people.all():   # el acostado: la que tiene debajo (si no hay ninguna debajo, ninguna: no se dibuja una vacía en otro lado)
		if not bool(q.current_step().get("raso", false)): continue
		for k in mantas.size():
			if _flat(q.position, mantas[k]) < 0.8 and not _manta.values().has(k):
				_manta[q.id] = k
				break
	for q in people.all():
		if _manta.has(q.id) or q.step < 0: continue
		var to := Vector3.INF
		var lies := false
		for i in range(q.step, q.plan.size()):
			var st: Dictionary = q.plan[i]
			if String(st.get("k", "")) == "ir": to = Vector3(SaveGame.num(st, "x"), 0.0, SaveGame.num(st, "z"))
			elif bool(st.get("raso", false)):
				lies = true
				break
			else: to = Vector3.INF
		if not lies or to == Vector3.INF: continue
		for k in mantas.size():
			if _flat(to, mantas[k]) < 0.5 and not _manta.values().has(k):
				_manta[q.id] = k
				break
	for q in people.all():   # los sin casa despiertos: la suya, tendida (fase 4 de Gemini, 8-dic: no se dibujaba hasta que decidían)
		if q.home < 0 and not q.in_cradle and not _manta.has(q.id) and not bool(q.current_step().get("raso", false)): manta_of(q)   # el acostado ya se miró arriba (debajo, o ninguna)

func restore_burials() -> void:
	burials.clear()
	if deaths == null or sites == null: return
	for p in people.all():
		var rest: Array = p.plan.slice(p.step)
		if not rest.any(func(x): return x.get("k") in ["levantar", "enterrar"]): continue
		var st: Dictionary = p.current_step()
		var dead_id := SaveGame.whole(st, "muerto", -1) if st.has("muerto") else -1
		var rec: Dictionary = deaths.get_dead(dead_id) if dead_id >= 0 else {}
		if Burials.keeps_digging(st, p.step_t, rec) and burials.carrier_of(dead_id) < 0:
			burials.claim(dead_id, p.id, SaveGame.whole(st, "obra", -1), SaveGame.whole(st, "lugar", -1))
			continue
		var lifted := -1   # ¿ya lo había levantado? el cuerpo va adonde estaba él
		for i in p.step:
			if p.plan[i].get("k") == "levantar": lifted = SaveGame.whole(p.plan[i], "muerto", -1)
		var lrec: Dictionary = deaths.get_dead(lifted) if lifted >= 0 else {}
		var laid: bool = String(st.get("k", "")) == "enterrar" and SaveGame.whole(st, "lugar", -1) >= 0 and p.step_t > 0.0   # ya estaba a los pies de la tumba
		if not lrec.is_empty() and int(lrec.tumba) == -1 and not laid:
			deaths.carry(lifted, false, body_spot(p.position, _body_obstacles(), _on_dry_land), float(lrec.giro))
		interrupt(p)
	for s in sites.sites:
		for plot in burials.orphan_graves(s, deaths):
			s.tumbas.erase(plot)
			sites.changed.emit(int(s.id))

## Dónde duerme: la puerta de su casa (una choza terminada, paso 9.2) o, si no tiene, la entrada
## de su carpa (de a tres por carpa, por llegada). Vector3.INF si no hay ni una ni otra.
func tent_of(p: Person) -> Vector3:
	var home := _home_of(p)
	if not home.is_empty(): return Sites.door_of(home)
	return manta_of(p)

## Las mantas tendidas ahora (8-dic, CampView): las de los que no tienen casa, o siguen acostados en ella.
func mantas_in_use() -> Array:
	var out: Array = []
	for id in _manta:
		var q := people.get_person(int(id))
		if q != null and (q.home < 0 or bool(q.current_step().get("raso", false))): out.append(int(_manta[id]))
	return out

## Su manta en el campamento (8-dic: sin carpas, cada uno la suya, para que no duerman unos encima de otros):
## la que ya tiene o la primera libre. La suelta al tener casa (salvo que siga acostado en ella) o al morir.
## Con más gente que lugares, la entrada de una carpa vieja (como antes).
func manta_of(p: Person) -> Vector3:
	if mantas.is_empty(): return Homes.tent_for(p, tents)
	if _manta.has(p.id) and int(_manta[p.id]) < mantas.size(): return mantas[int(_manta[p.id])]
	var used := {}
	for id in _manta.keys():
		var q := people.get_person(int(id))
		if q == null or (q.home >= 0 and not bool(q.current_step().get("raso", false))): _manta.erase(id)
		else: used[int(_manta[id])] = true
	# El reparto no se guarda: al cargar, el que ya está acostado en una se queda con esa, y a los demás no se les da una
	# con alguien acostado encima (el revisor: si no, el primero que pedía se acostaba sobre el que dormía)
	var lying: Array = []
	for q in people.all():
		if q != p and bool(q.current_step().get("raso", false)): lying.append(q.position)
	if bool(p.current_step().get("raso", false)):
		for i in mantas.size():
			if not used.has(i) and _flat(p.position, mantas[i]) < 0.8:
				_manta[p.id] = i
				return mantas[i]
	for i in mantas.size():
		if used.has(i) or lying.any(func(at): return _flat(at, mantas[i]) < 0.8): continue
		_manta[p.id] = i
		return mantas[i]
	return Homes.tent_for(p, tents)

## Revisa quién vive dónde (paso 10c, Homes): el que trabaja lejos se muda cerca de su trabajo.
## Lo llama el bucle (cuando cambian los puestos o la gente, y cada HOMES_EVERY s) y main al
## terminarse una casa (en el acto). Devuelve los cambios (y los avisa por `homes_changed`).
func rehouse() -> Array:
	homes_dirty = false
	_homes_t = 0.0
	if sites == null: return []
	var ch := Homes.plan(people.all(), sites, camp, tents, _movable, Homes.reach_for(GameClock.season_of(Clock.day)), air_c < PeopleBalance.HOME_COLD_C)
	if ch.is_empty(): return ch
	_rethink_idle(ch)   # desde su casa nueva
	homes_changed.emit(ch)
	return ch

## ¿Se puede mudar ahora? El que está adentro de su casa (durmiendo o calentándose) no: se muda al
## salir. El que duerme en una carpa sí (al despertarse va a la casa nueva).
func _movable(p: Person) -> bool:
	return _home_of(p).is_empty() or not p.hidden() or p.in_cradle   # el bebé se muda con los suyos

## Dónde pasa el frío ahora (paso 8.2): {lugar: "afuera" | "carpa" | "casa" (con leña) | "casa_fria", casa: la suya si
## está adentro de ella}. Lo usan lo que siente (felt_of), el resfrío (Sickness.exposed: en la casa con fuego no se
## resfría, 7-dic) y la causa que dice el aviso (_cold_cause).
func shelter_of(p: Person) -> Dictionary:
	# En la choza de la curandera: ella tiene el fuego prendido (el revisor: se helaba en la cama), y el abrigo es el de
	# esa choza, no el de su casa (el revisor, 5.23)
	if String(p.current_step().get("k", "")) == "paciente": return {"lugar": "casa", "casa": {}}
	if bool(p.current_step().get("raso", false)) and _at_camp(p): return {"lugar": "carpa", "casa": {}}   # al raso, sobre su manta (8-dic)
	if not p.hidden(): return {"lugar": "afuera", "casa": {}}
	# Adentro de la casa donde entró (refugiado o acostado por el rescate: la suya o la de otro), si el paso la dice; si
	# no, la suya (la revisión de Gemini, 8-dic: en una casa ajena con fuego contaba como la manta al raso; y la regla de
	# la carpa más cerca, sin carpas, ya no va)
	var cur := p.current_step()
	var here: Dictionary = sites.get_site(SaveGame.whole(cur, "casa", -1)) if sites and cur.has("casa") else {}
	var home: Dictionary = here if not here.is_empty() and Sites.is_home(here) else _home_of(p)
	return {"lugar": "carpa" if home.is_empty() else ("casa" if Sites.heat_of(home) > 0.0 else "casa_fria"), "casa": home}

## ¿Está en el campamento, junto a su manta? (sin casa, 8-dic)
func _at_camp(p: Person) -> bool:
	if _manta.has(p.id) and int(_manta[p.id]) < mantas.size() and _flat(p.position, mantas[int(_manta[p.id])]) <= 2.0: return true
	return Vector2(p.position.x - camp.x, p.position.z - camp.z).length() <= CampPlanner.TENT_RING.y + CampPlanner.MANTA_REACH + 2.0

## Lo que siente ahora (paso 8.2): el aire, adentro de su choza o su carpa o afuera, el
## viento y la lluvia, sus rasgos y si se mueve. Durmiendo, además, las mantas.
func felt_of(p: Person) -> float:
	var where := shelter_of(p)
	var shelter: String = where.lugar
	var home: Dictionary = where.casa
	var level_warm := HouseLevels.warmth(Sites.level_of(home)) if shelter == "casa" and not home.is_empty() else 0.0   # la casa que crece (5.23): más paredes, más abrigo
	var st := p.current_step()
	var active: bool = p.walking or st.get("k") in ["trabajar", "construir", "entregar", "dejar", "tomar", "partir", "guardar", "rastrillar", "despensa", "llenar", "secadero", "nasa", "salar", "guardar_sal", "campo", "trillar", "curtir", "llenar_tinas", "apisonar", "piedra_camino", "taller", "cargar_horno", "plantar", "carbonera", "corral"]
	var t := level_warm + Climate.felt(air_c, shelter, _weather, p.traits, active)
	var now_d := float(Clock.day) + Clock.hour / 24.0
	t += Clothing.warmth(shelter, Clothing.wearing(p.coat_until, now_d), Clothing.wearing(p.tunic_until, now_d))   # el abrigo de piel (12e) o la ropa de lino (5.23)
	if st.get("k") == "dormir": t += Climate.BLANKETS_C
	return t

## Su puesto: el edificio de oficio terminado donde trabaja (paso 9.3), o {} si es peón.
func job_site(p: Person) -> Dictionary:
	if p.job < 0 or sites == null: return {}
	var s := sites.get_site(p.job)
	return s if not s.is_empty() and s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0 else {}

func bed_name(p: Person) -> String:
	return "su " + String(Sites.BUILDINGS[_home_of(p).tipo].nombre) if not _home_of(p).is_empty() else "su manta"

func _home_of(p: Person) -> Dictionary:
	return Homes.home_of(p, sites)

## El techo de la fertilidad de una celda del mundo (la siembra): el mapa de SoilPlanner ahí.
func soil_ceiling(c: Vector2i) -> float:
	if terrain == null: return 1.0
	var p := FieldSoil.center_of(c)
	return float(terrain.soil_at(p.x, p.z).get("fertility", 1.0))

## La hora de juego en horas corridas (día × 24 + hora): para lo que se deja de lado un rato.
func now_hours() -> float:
	return float(Clock.day) * 24.0 + Clock.hour

## Los lugares de los demás cerca de `p` (a menos de 40 m): adonde van los que caminan y
## donde están los que no. Para que nadie elija pararse metido en otro.
## Con `frame > 0`, usa una grilla espacial de 40 m por cuadro para evitar O(N²) en picos de decisiones (fase 10 de Gemini).
const TAKEN_CELL: float = 40.0

static func _taken_spot_of(o: Person) -> Vector3:
	var st: Dictionary = o.current_step()
	if st.get("k") == "ir":
		var tg := Plan.target(st)
		return Vector3(tg.x, 0.0, tg.y)
	return o.position

func _ensure_taken_grid() -> void:
	if _taken_frame == frame: return
	_taken_frame = frame
	_taken_grid.clear()
	_taken_spots.clear()
	for o in people.all():
		if o.out_of_reach() or o.carried_by >= 0: continue
		var cell := Vector2i(int(floor(o.position.x / TAKEN_CELL)), int(floor(o.position.z / TAKEN_CELL)))
		var entry := [o, _taken_spot_of(o)]
		if not _taken_grid.has(cell): _taken_grid[cell] = []
		(_taken_grid[cell] as Array).append(entry)
		_taken_spots[o.id] = [cell, entry]

func _sync_taken_person(p: Person) -> void:
	if frame <= 0 or _taken_frame != frame: return
	var valid := not p.out_of_reach() and p.carried_by < 0
	if _taken_spots.has(p.id):
		var old_pair: Array = _taken_spots[p.id]
		var old_cell: Vector2i = old_pair[0]
		var entry: Array = old_pair[1]
		if not valid:
			if _taken_grid.has(old_cell): (_taken_grid[old_cell] as Array).erase(entry)
			_taken_spots.erase(p.id)
			return
		entry[1] = _taken_spot_of(p)
		var new_cell := Vector2i(int(floor(p.position.x / TAKEN_CELL)), int(floor(p.position.z / TAKEN_CELL)))
		if new_cell != old_cell:
			if _taken_grid.has(old_cell): (_taken_grid[old_cell] as Array).erase(entry)
			if not _taken_grid.has(new_cell): _taken_grid[new_cell] = []
			(_taken_grid[new_cell] as Array).append(entry)
			old_pair[0] = new_cell
	elif valid:
		var cell := Vector2i(int(floor(p.position.x / TAKEN_CELL)), int(floor(p.position.z / TAKEN_CELL)))
		var entry := [p, _taken_spot_of(p)]
		if not _taken_grid.has(cell): _taken_grid[cell] = []
		(_taken_grid[cell] as Array).append(entry)
		_taken_spots[p.id] = [cell, entry]

func _taken_near(p: Person) -> Array:
	var out: Array = []
	if frame > 0:
		_ensure_taken_grid()
		var cx := int(floor(p.position.x / TAKEN_CELL))
		var cz := int(floor(p.position.z / TAKEN_CELL))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var cell := Vector2i(cx + dx, cz + dz)
				if not _taken_grid.has(cell): continue
				for entry in _taken_grid[cell]:
					var o: Person = entry[0]
					if o == p or absf(o.position.x - p.position.x) > 40.0 or absf(o.position.z - p.position.z) > 40.0: continue
					out.append(entry[1])
		return out
	for o in people.all():
		if o == p or o.out_of_reach() or o.carried_by >= 0 or absf(o.position.x - p.position.x) > 40.0 or absf(o.position.z - p.position.z) > 40.0: continue   # el vigía está arriba y el que va al hombro no ocupa otro lugar (fase 2 de Gemini, 8-dic)
		out.append(_taken_spot_of(o))
	return out

## Corta lo que está haciendo (una urgencia, un ataque, la campana, una prueba): limpia su
## paso y en el próximo cuadro decide de nuevo. Lo que se agregue después (soltar reservas,
## dejar la carga en una pila) va en `_drop`.
## Los de `changes` ([[persona, …]]) que solo iban a esperar a algún lado (el campamento, la plaza,
## la puerta de su puesto) deciden de nuevo. Con un puesto nuevo, a trabajar: si no, el que
## eligió el campamento un minuto antes de que le dieran el puesto caminaba hasta allá y esperaba
## horas (lo encontró sonda_puestos: el recolector, de 9 a 15). Con una casa nueva, desde ella (10c).
## Los que recién llegan por mar caminan hasta la aldea primero (la caminata va marcada "llegada",
## ArrivalsRun; si no, el puesto o la casa que les tocaba al bajar del bote la cortaba: el revisor).
func _rethink_idle(changes: Array) -> void:
	for c in changes:
		var p := people.get_person(c[0])
		if p and not p.hidden() and not p.plan.is_empty() and p.plan.all(func(st): return st.get("k") in ["ir", "esperar"] and not st.get("llegada", false)): interrupt(p)

## Un edificio que vuelve a trabajar por su meta (10·1): los suyos que esperaban en su puesto dejan
## la espera ya (si no, la cumplían entera: 20 a 40 s; el revisor).
func _back_to_work(site_id: int) -> void:
	for p in people.all():
		if int(p.job) == site_id and not p.hidden() and not p.plan.is_empty() and p.plan.all(func(st): return st.get("k") in ["ir", "esperar"]): interrupt(p)

## Los tipos de carga que devolverían a pila quienes serán interrumpidos por `forget_sites` (fase 7 de Gemini:
## así Main.demolish_site comprueba si hay otra pila antes de desalojar o despedir).
func carried_by_affected(ids: Array, piles: Array = []) -> Array:
	var gone := {}
	var spots: Array = []
	for i in ids:
		gone[int(i)] = true
		var s := sites.get_site(int(i)) if sites else {}
		if not s.is_empty(): spots.append([Vector2(s.pos.x, s.pos.z), Sites.radius_of(s) + 1.5])
	var own := {}
	for i in piles: own[int(i)] = true
	var out: Array = []
	for p in people.all():
		if p.carry_n <= 0 or not _drops_to_pile(p) or p.plan.is_empty(): continue
		if _hits_sites(p, gone, own, spots) and not out.has(p.carry): out.append(p.carry)
	return out

## ¿Lo que lleva en la mano vuelve a una pila si lo interrumpen? Lo mismo que decide `_drop`: el cuerpo, el herido y la
## presa quedan en el suelo, lo que el mercader sacó de su puesto vuelve al puesto, y lo que no tiene pila (el balde de
## agua) se tira (revisión de la fase 7: la lista vieja nombraba "muerto", que no es una carga, y frenaba la demolición
## por una presa o un cuerpo).
func _drops_to_pile(p: Person) -> bool:
	var carry := p.carry
	if carry == "" or carry in ["cuerpo", "herido"] or carry.begins_with("presa_"): return false
	if sites and _from_stall(p): return false
	return not bool(Stocks.catalog(carry).get("sin_pila", false))

func _hits_sites(p: Person, gone: Dictionary, own: Dictionary, spots: Array) -> bool:
	if gone.has(int(p.barrow)): return true
	if p.hidden() and _near_any(Vector2(p.position.x, p.position.z), spots): return true
	for j in range(maxi(p.step, 0), p.plan.size()):
		var st: Dictionary = p.plan[j]
		for key in SITE_KEYS:
			if st.has(key) and gone.has(int(st[key])): return true
		if st.has("pila") and own.has(int(st.pila)): return true
		if st.has("x") and _near_any(Plan.target(st), spots): return true   # el pozo, la mesa: "beber" y "llenar" no nombran la obra
	return false

## Las obras `ids` se demuelen (8-dic, Main.demolish_site): los que vivían ahí se quedan sin casa y los que trabajaban,
## sin puesto (el reparto de camas y de puestos los reacomoda ya). Deja lo que hacía (con lo que tenía en la mano de
## vuelta a una pila) solo el que estaba ADENTRO (durmiendo, abrigándose, en cama, refugiado: en su casa o en otra) o el
## que en lo que le QUEDA del plan iba a ella o a una de sus pilas (`piles`), o tenía su carretilla. El que ya sacó lo
## suyo y se va, sigue (el revisor del 8-dic: cortarlo devolvía la harina a la pila del molino que se cerraba); el que
## vivía ahí y está rescatando a un caído o peleando, también.
## Devuelve cuántos se quedaron sin casa y cuántos sin puesto.
func forget_sites(ids: Array, piles: Array = []) -> Dictionary:
	var gone := {}
	var spots: Array = []   # [centro, radio] de cada obra: lo que pasa ahí adentro o va ahí
	for i in ids:
		gone[int(i)] = true
		var s := sites.get_site(int(i)) if sites else {}
		if not s.is_empty(): spots.append([Vector2(s.pos.x, s.pos.z), Sites.radius_of(s) + 1.5])
	_adopt_carcasses(gone)   # la presa de la cabaña que se demuele, a la más cerca (fase 14 de Gemini)
	var own := {}
	for i in piles: own[int(i)] = true
	var out := {"casa": 0, "puesto": 0}
	for p in people.all():
		var hit := _hits_sites(p, gone, own, spots)
		if gone.has(int(p.home)):
			p.home = -1
			out.casa += 1
		if gone.has(int(p.job)):
			p.job = -1
			out.puesto += 1
		if hit and not p.plan.is_empty(): interrupt(p)
	homes_dirty = true
	jobs_dirty = true
	return out

## La distancia en el suelo (sin la altura).
static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func _near_any(q: Vector2, spots: Array) -> bool:
	for sp in spots:
		if q.distance_to(sp[0]) <= float(sp[1]): return true
	return false

## Las claves de un paso del plan que nombran una obra (Plan: la obra, la casa, el puesto, la campana).
const SITE_KEYS := ["obra", "casa", "oficio", "campana"]

func interrupt(p: Person) -> void:
	_drop(p)
	p.plan = []
	p.step = 0
	p.step_t = 0.0
	_rescues_frame = -1
	_sync_taken_person(p)
	stats.interrupts += 1

## Algo lastima a alguien (`cause`: "lobos", "hambre", "frío"…). Si es un ENEMIGO (lobos,
## saqueadores), aparece su barrita de vida, como en Farthest Frontier; el hambre o el frío no
## la muestran (se ven en la carta del aldeano). En 0, muere.
func hurt(p: Person, amount: float, cause: String, by_enemy: bool = false) -> void:
	if amount <= 0.0 or people.get_person(p.id) == null: return
	p.health = maxf(p.health - amount, 0.0)
	if by_enemy: p.combat_left = PeopleBalance.COMBAT_SHOW
	if by_enemy or cause == "una herida": p.wounded = true   # una herida que se cura (12d): no el hambre ni el frío
	if by_enemy: p.wound_cause = cause   # de qué se desangra si cae (el revisor: decía "los lobos" también del jabalí)
	stats.hurt += 1
	if p.health <= 0.0: die(p, cause)

## Un anciano que terminó algo pesado puede lastimarse (11.5·1; `what`: lo que juntó, "" al construir).
func _maybe_hurt(p: Person, what: String) -> void:
	var stage_now := p.stage(float(Clock.day))
	if not Person.elder_hurts(stage_now, what, 0.0): return   # ni anciano ni pesado: no gasta el azar (el revisor)
	if not Person.elder_hurts(stage_now, what, p.rng.randf(), "robusto" in p.traits): return
	hurt(p, PeopleBalance.ELDER_HURT, "una herida")
	if p.health > 0.0:   # si la herida lo mató, el aviso es el de su muerte (el revisor)
		Events.say("%s se lastimó %s: le duele, pero sigue." % [p.name, {"madera": "talando", "piedra": "picando piedra"}.get(what, "construyendo")], "warning")

## Muere: sale del registro (y de quien simula y dibuja), con su aviso. La Crónica y el
## funeral lo escuchan por Events.person_died (paso 11.5).
## Quien lleva a `p` al hombro, o va a buscarlo para acostarlo, lo suelta y decide de nuevo: `p` se murió o se fue
## (fase 14 de Gemini: seguía hasta la cama, a paso de cargado y con la cama de la curandera tomada, sin nadie; su
## revisor: también el que todavía iba en camino a levantarlo).
func _release_rescuers_of(p: Person) -> void:
	for q in people.all():
		if q == p: continue
		var carrying: bool = p.carried_by == q.id and q.carry == "herido"
		var going := false
		for j in range(maxi(q.step, 0), q.plan.size()):
			if String(q.plan[j].get("k", "")) in ["rescatar", "acostar"] and SaveGame.whole(q.plan[j], "herido", -1) == p.id: going = true
		if not carrying and not going: continue
		if carrying:
			q.carry = ""
			q.carry_n = 0
			q.speed = _paced(q, q.walk_speed(Clock.day) * Needs.speed_factor(q))   # ya sin el peso (el revisor)
		if not q.plan.is_empty(): interrupt(q)
	p.carried_by = -1

func die(p: Person, cause: String) -> void:
	if people.get_person(p.id) == null: return
	_drop(p)   # suelta lo reservado y devuelve lo que tenía en la mano
	if int(p.bow_shots) > 0 or int(p.arrows) > 0: Archery.return_gear(p, stocks, p.position)   # su arco y sus flechas vuelven a las pilas (H16-01)
	_release_rescuers_of(p)   # quien lo llevaba al hombro o iba a buscarlo (fase 14 de Gemini)
	_fallen_frame = -1
	_rescues_frame = -1
	_taken_frame = -1
	stats.deaths += 1
	var who := p.name
	var id := p.id
	var years := int(p.age(float(Clock.day)))
	var old := "vieja" if p.sex == "f" else "viejo"
	p.health = 0.0   # muerto también para quien tenga una referencia vieja (la Crónica, el funeral: el revisor)
	for q in people.all():   # quien enviuda queda sin pareja (11.5·3: si no, nunca volvía a juntarse; el revisor)
		if q.partner == id: q.partner = -1
	if deaths:   # el cuerpo queda donde murió, en su mortaja (11.5·4a)
		var face := heading(id)
		var yaw := atan2(face.x, face.z) if face.length() > 0.01 else p.rng.randf() * TAU
		deaths.add(p, cause, float(Clock.day) + Clock.hour / 24.0, body_spot(p.position, _body_obstacles(), _on_dry_land), yaw)
		for kin_id in Mourning.kin(p, people.all()):   # la familia queda de luto (11.5·4d)
			var q := people.get_person(kin_id)
			if q == null: continue
			Mourning.remember(q, id)
			refresh_grief(q)
	people.remove(id)
	Events.person_died.emit(id, who, cause)
	if cause == "vejez":   # como Farthest Frontier 1.0: el de vejez va aparte, menos alarmante (11.5·1)
		Events.say("%s murió de %s, a los %d años." % [who, old, years], "info", p.position)
	else:
		Events.say("%s murió (%s)." % [who, cause], "danger", p.position)

## El arco y las flechas de quien ya no tiene un puesto que los use vuelven a las pilas (H16-01 de la fase 16 de
## Gemini, 10-dic). Se mira con cada reparto de puestos: así cubre todo lo que deja a alguien sin su puesto (otro
## reparto, la obra demolida, la enfermedad), no solo Jobs.assign. Lo hace cerca de donde estaba su puesto.
func return_idle_gear() -> void:
	if stocks == null or people == null: return
	for p in people.all():
		if int(p.bow_shots) <= 0 and int(p.arrows) <= 0: continue
		var s: Dictionary = sites.get_site(int(p.job)) if sites and int(p.job) >= 0 else {}
		if not s.is_empty() and Archery.uses_bow(String(s.tipo)): continue
		Archery.return_gear(p, stocks, p.position)

## Le da un plan ya armado (un evento, una huida, una prueba): corta lo que hacía y sigue este.
func assign(p: Person, plan: Array, why: Array = []) -> void:
	interrupt(p)
	_serial[p.id] = _serial.get(p.id, 0) + 1
	p.plan = Plan.sanitize(plan)
	p.why = why

func _drop(p: Person) -> void:
	_walks.erase(p.id)
	p.walking = false
	if harvest: harvest.release(p.id)
	if sites:
		sites.release(p.id)
		sites.barrows.give_back(p.id)   # la carretilla vuelve a su lugar (10·2)
	p.barrow = -1
	if oxen: oxen.give_back(p.id)   # el buey vuelve solo a su corral (10·3b)
	if p.ox >= 0:
		p.ox = -1
		p.speed = _paced(p, p.walk_speed(Clock.day) * Needs.speed_factor(p))
	if fields: fields.release(p.id)
	if roads: roads.release(p.id)
	var dead_id := burials.dead_of(p.id)   # el entierro (11.5·4c): lo deja donde está; la fosa empezada se tapa
	if dead_id >= 0:
		var rec: Dictionary = deaths.get_dead(dead_id) if deaths else {}
		if not rec.is_empty() and int(rec.tumba) == -1:
			if Deaths.carried(rec): deaths.carry(dead_id, false, body_spot(p.position, _body_obstacles(), _on_dry_land), float(rec.giro))
			if sites: sites.close_grave(dead_id)
		burials.release(p.id)
	if p.carry == "cuerpo":
		p.carry = ""
		p.carry_n = 0
	if p.carry == "herido":   # interrumpido con el herido al hombro (12c): queda en el suelo, donde estaba, y otro lo levanta
		for q in people.all():
			if q.carried_by == p.id:
				q.carried_by = -1
				q.position = p.position
		p.carry = ""
		p.carry_n = 0
	if p.carry.begins_with("presa_"):   # interrumpido con la presa al hombro (12b): queda en el suelo, para volver a buscarla
		if wildlife:
			for c in wildlife.carcasses.values():
				if int(c.por) == p.id:
					c.por = -1
					c.pos = Vector3(p.position.x, terrain.ground_height(p.position.x, p.position.z) if terrain else p.position.y, p.position.z)
		p.carry = ""
		p.carry_n = 0
	if p.carry != "" and sites and _from_stall(p):   # lo que el mercader cargó en su puesto vuelve al puesto, no a una pila (10·4b)
		var back := 0
		match p.carry:
			"leña", "carbon": back = sites.store_fuel(p.job, p.carry, p.carry_n)
			"agua": back = sites.store_water(p.job, p.carry_n, p.water_lake)
			_: back = sites.store_food(p.job, p.carry, p.carry_n)
		p.carry_n -= back
		if p.carry_n <= 0:
			p.carry = ""
			p.carry_n = 0
	if stocks:
		stocks.release(p.id)
		if p.carry != "":   # interrumpido con algo en la mano (una ración, lo cosechado): vuelve a su pila
			if not bool(Stocks.catalog(p.carry).get("sin_pila", false)):   # el balde de agua (10b) se tira: no tiene pila
				stocks.put_back(p.carry, maxi(p.carry_n, 1), p.position)
			p.carry = ""
			p.carry_n = 0
	if _waiting.has(p.id):
		_waiting.erase(p.id)
		queue.cancel(p.id)
	_routes.erase(p.id)
	_asked_at.erase(p.id)   # la espera terminó sin camino: un pedido nuevo cuenta desde cero (el revisor: regalaba hasta 12 s)
	_path_credit.erase(p.id)   # y lo que esperó no es de su plan nuevo

## La clave del paso de ahora: a qué plan y a qué paso pertenece un camino.
func _key(p: Person) -> String:
	return "%d:%d" % [_serial.get(p.id, 0), p.step]

func _walk_of(p: Person) -> PathWalk:
	var e: Dictionary = _walks.get(p.id, {})
	if e.is_empty(): return null
	if e.key != _key(p):
		_walks.erase(p.id)
		stats.stale += 1
		return null
	return e.walk

func _ask_path(p: Person, st: Dictionary) -> void:
	var tg := Plan.target(st)
	var to := Vector3(tg.x, terrain.get_height(tg.x, tg.y) if terrain else 0.0, tg.y)
	_routes.erase(p.id)
	var ruta := _road_route(p, st, to)
	if not ruta.is_empty():   # por el camino (13b): primero hasta la entrada; la salida, cuando llegue ese
		_routes[p.id] = {"key": _key(p), "ruta": ruta, "etapa": 1, "hasta": to}
		_request(p, p.position, ruta.entrada)
	else:
		_request(p, p.position, to)

## Pide un camino a la navegación (en la fila, o en el acto en las pruebas). Rodeando las zonas de los lobos y
## los jabalíes, salvo el que huye o se aparta de un animal: ese va derecho para donde lo mandaron, lejos del
## animal (salir por el borde más cerca de la zona podía mandarlo para el lado del lobo: la sonda del 6-dic).
func _request(p: Person, from: Vector3, to: Vector3) -> void:
	var st := p.current_step()
	var q: Callable = query if st.get("huye", false) == true or st.get("aleja", false) == true else _person_query
	if st.has("presa"): q = _person_query.bind(false)   # el cazador, derecho a su presa (aunque esté en su revolcadero); las demás zonas, rodeándolas
	if sync_paths:
		_deliver(p, q.call(from, to))
	else:
		_waiting[p.id] = _key(p)
		if not _asked_at.has(p.id): _asked_at[p.id] = _sim_t   # el primer pedido: uno que lo reemplaza conserva su lugar en la fila (PathQueue) y su espera
		queue.request(p.id, from, to, frame, q)

## ¿Va por los caminos? (13b) La ruta de RoadRoutes si conviene; {} si va derecho. La caza y la huida
## van por el campo; un viaje corto ni mira la red.
func _road_route(p: Person, st: Dictionary, to: Vector3) -> Dictionary:
	if roads == null or st.has("presa") or st.get("huye", false) == true or st.get("aleja", false) == true: return {}
	if Vector2(p.position.x - to.x, p.position.z - to.z).length() < ROUTE_MIN_M: return {}
	if _roads_any < 0: _roads_any = 1 if RoadRoutes.any_done(roads) else 0
	if _roads_any == 0: return {}
	var pace: float = p.speed * float(st.get("lento", 1.0)) * float(st.get("corre", 1.0))
	var ruta := RoadRoutes.best(roads, p.position, to, pace)
	if not ruta.is_empty() and not wall_lines.is_empty() and Walls.path_crosses(ruta.puntos, wall_lines): return {}   # el camino cruza una empalizada sin portón (7-dic): por la malla, que rodea
	if not ruta.is_empty():   # el camino de la aldea pasa por un revolcadero o por la guarida: va por el campo, rodeándolo (6-dic)
		for z in _path_zones():
			if not SafeRoute.inside(p.position, z) and not SafeRoute.inside(to, z) and SafeRoute.closest(ruta.puntos, z[0]) < float(z[1]): return {}
	return ruta

## Llegó un camino de la navegación. Si el viaje va por los caminos, son dos pedidos: hasta la entrada y
## desde la salida; con los dos, el recorrido entero es [hasta la entrada] + [el camino] + [desde la
## salida]. Si la entrada no se alcanza, va derecho.
func _deliver(p: Person, path: PackedVector3Array) -> void:
	var rt: Dictionary = _routes.get(p.id, {})
	if rt.is_empty() or String(rt.key) != _key(p):
		_routes.erase(p.id)
		_on_path(p, path)
		return
	var ruta: Dictionary = rt.ruta
	var pace: float = p.speed * float(p.current_step().get("lento", 1.0)) * float(p.current_step().get("corre", 1.0))
	var straight := Vector2(p.position.x - rt.hasta.x, p.position.z - rt.hasta.z).length()
	if int(rt.etapa) == 1:
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else p.position
		# La entrada no se alcanza, o llegar a ella es un rodeo (un lago en el medio): derecho, sin pedir lo demás
		if Vector2(end.x - ruta.entrada.x, end.z - ruta.entrada.z).length() > ARRIVE_SLACK or not RoadRoutes.still_worth(RoadRoutes.length_xz(path), float(ruta.tiempo_camino), 0.0, straight, pace):
			_route_off(p, rt)
			return
		rt.primero = path
		rt.etapa = 2
		_request(p, ruta.salida, rt.hasta)
		return
	# El tramo de la salida: tiene que empezar en la salida y llegar; y todo junto, ganarle a ir derecho
	var start: Vector3 = path[0] if path.size() > 0 else Vector3.INF
	var arrives := path.size() > 0 and Vector2(path[path.size() - 1].x - rt.hasta.x, path[path.size() - 1].z - rt.hasta.z).length() <= ARRIVE_SLACK
	if start == Vector3.INF or Vector2(start.x - ruta.salida.x, start.z - ruta.salida.z).length() > ARRIVE_SLACK or not arrives \
			or not RoadRoutes.still_worth(RoadRoutes.length_xz(rt.primero), float(ruta.tiempo_camino), RoadRoutes.length_xz(path), straight, pace):
		_route_off(p, rt)
		return
	_routes.erase(p.id)
	var full := PackedVector3Array()
	var fac := PackedFloat32Array()
	for q in (rt.primero as PackedVector3Array):
		full.append(q)
		fac.append(1.0)
	var road_pts: PackedVector3Array = ruta.puntos
	var road_fac: PackedFloat32Array = ruta.factores
	for i in road_pts.size():
		if not full.is_empty() and full[-1].distance_to(road_pts[i]) < 0.01: continue
		full.append(road_pts[i])
		fac.append(road_fac[i] if i > 0 else 1.0)
	for q in path:
		if not full.is_empty() and full[-1].distance_to(q) < 0.01: continue
		full.append(q)
		fac.append(1.0)
	stats["por_camino"] = int(stats.get("por_camino", 0)) + 1
	if pace > 0.0:   # lo que ganó contra ir derecho en línea recta (13d: la medida directa; ir derecho de verdad rodea más, así que es lo menos que ganó)
		var by_road := (RoadRoutes.length_xz(rt.primero) + RoadRoutes.length_xz(path)) / pace + float(ruta.tiempo_camino)
		stats["ahorro_camino_s"] = float(stats.get("ahorro_camino_s", 0.0)) + maxf(straight / pace - by_road, 0.0)
	_on_path(p, full, fac)

## El viaje por el camino no sirvió (la entrada o la salida no se alcanzan, o el rodeo real tarda más):
## derecho, como si nunca se hubiera mirado la red.
func _route_off(p: Person, rt: Dictionary) -> void:
	_routes.erase(p.id)
	stats["camino_descartado"] = int(stats.get("camino_descartado", 0)) + 1
	_request(p, p.position, rt.hasta)

func _on_path(p: Person, path: PackedVector3Array, factors: PackedFloat32Array = PackedFloat32Array()) -> void:
	var st := p.current_step()
	if st.get("k") != "ir": return   # ya no iba a ningún lado
	# ¿Llega? Un destino en el agua o encerrado no se camina "hasta donde dé": se elige otro
	# (hasta TARGET_TRIES seguidos; después va lo más cerca que puede y queda anotado)
	var tg := Plan.target(st)
	var end: Vector3 = path[path.size() - 1] if path.size() > 0 else p.position
	var reached := Vector2(end.x, end.z).distance_to(tg) <= ARRIVE_SLACK
	if not reached and _unreachable_work(p):   # una obra o algo marcado al que no se llega: de lado un rato
		_fail(p)
		return
	if not reached and _fails.get(p.id, 0) < PeopleBalance.TARGET_TRIES:
		_fails[p.id] = _fails.get(p.id, 0) + 1
		stats.retargets = stats.get("retargets", 0) + 1
		_drop(p)
		p.plan = []
		p.step = 0
		p.step_t = 0.0
		return
	_fails.erase(p.id)
	for i in range(p.step + 1, p.plan.size()):   # al cuarto intento camina hasta donde da; lo que sigue, si hay que hacerlo AHÍ, no se hace desde lejos (_far_step); si ahora llega (un portón nuevo), la marca vieja se va (el revisor)
		if String(p.plan[i].get("k", "")) != "ir":
			if reached: p.plan[i].erase("lejos")
			else: p.plan[i]["lejos"] = true
			break
	if path.size() < 2:
		path = PackedVector3Array([p.position, p.position])
		factors = PackedFloat32Array()
	else: path[0] = p.position
	_walks[p.id] = {"key": _key(p), "walk": PathWalk.new(path, factors)}

## El camino a una obra o a algo marcado no llega: eso se deja de lado UNREACHABLE_HOURS y se
## avisa al marcarlo (y otra vez si, vencido el rato, sigue sin llegarse), con dónde está (lo que más se critica de Farthest Frontier: la gente que
## no hace algo sin que se sepa por qué). true si era eso.
func _unreachable_work(p: Person) -> bool:
	var until := now_hours() + Sites.UNREACHABLE_HOURS
	for i in range(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		match st.get("k"):
			"trabajar":
				var id := SaveGame.whole(st, "nodo", -1)
				if harvest and harvest.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var where := "a un lugar de pesca" if harvest.nodes[id].tipo == "pesca" else "a algo marcado para cosechar"
					Events.say("No llegan %s (cerca de %d, %d): queda de lado un rato." % [where, int(harvest.nodes[id].pos.x), int(harvest.nodes[id].pos.z)], "warning")
				return true
			"plantar":   # un lugar talado del otro lado del agua (replantar; el revisor del 6-dic: plantaba desde la orilla)
				var id := SaveGame.whole(st, "nodo", -1)
				if harvest and id >= 0 and id < harvest.nodes.size() and harvest.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					Events.say("No llegan a donde iban a plantar (cerca de %d, %d): queda de lado un rato." % [int(harvest.nodes[id].pos.x), int(harvest.nodes[id].pos.z)], "warning")
				return true
			"apisonar", "piedra_camino":   # un tramo de camino del otro lado del agua (13a; 13c, la piedra)
				var rid := SaveGame.whole(st, "camino", -1)
				var k := SaveGame.whole(st, "tramo", -1)
				if roads and roads.mark_unreachable(rid, k, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var rr := roads.get_road(rid)
					Events.say("No llegan a un tramo de camino%s: queda de lado un rato." % ("" if rr.is_empty() or k < 0 or k >= rr.tramos.size() else " (cerca de %d, %d)" % [int(Roads.mid_of(rr, k).x), int(Roads.mid_of(rr, k).z)]), "warning")
				return true
			"campo":   # un campo del otro lado del agua (la siembra; el revisor: se trabajaba desde la orilla)
				var id := SaveGame.whole(st, "campo", -1)
				if fields and fields.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var f := fields.get_field(id)
					Events.say("No llegan al campo%s: queda de lado un rato." % ("" if f.is_empty() else " (cerca de %d, %d)" % [int(f.pos.x), int(f.pos.z)]), "warning")
				return true
			# Los de la segunda línea son los que faltaban (fase 3 de Gemini, 8-dic: se hacían desde la otra orilla)
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "secadero", "nasa", "corral", "vigilar", "llenar_tinas", "curtir", "carnear", "huerta", "carretilla", "curar":   # rastrillar: no llegan a los estanques; salar: a la mesa del saladero (partir es al lado del árbol recién talado: paso 11)
				var id := SaveGame.whole(st, "obra", -1)
				if sites and sites.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var s := sites.get_site(id)
					if st.get("k") == "rastrillar":
						Events.say("No llegan a los estanques %s: están encerrados o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "?"), "warning")
					elif st.get("k") == "trillar":   # la era de la granja (la siembra)
						Events.say("No llegan a la era %s: está encerrada o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "?"), "warning")
					elif st.get("k") == "vigilar":   # la torre de vigía (revisión de Gemini, 8-dic: subía igual desde lejos)
						Events.say("No llegan a la escalera %s: está encerrada o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "?"), "warning")
					elif st.get("k") in ["salar", "guardar_sal", "taller", "cargar_horno", "carbonera", "secadero", "nasa", "corral"]:   # el saladero (11e; el revisor: no quedaba de lado nunca) y los talleres
						Events.say("No llegan a la mesa %s: está encerrada o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "?"), "warning")
					else:
						Events.say("No llegan a la obra %s: está encerrada o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "?"), "warning")
				return true
			"buey":   # la tranquera del corral encerrada (fase 7 de Gemini): el corral queda de lado y el boyero ayuda como peón
				var ox_id := SaveGame.whole(st, "buey", -1)
				var ox: Dictionary = oxen.get_ox(ox_id) if oxen else {}
				var pen_id := int(ox.get("corral", -1))
				if sites and pen_id >= 0 and sites.mark_unreachable(pen_id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var s := sites.get_site(pen_id)
					Events.say("No llegan a la tranquera %s: está encerrada o del otro lado del agua." % (Sites.named(s.tipo, "de") if not s.is_empty() else "del corral"), "warning")
				return true
			"curarse", "paciente", "tocar_campana":   # la choza de la curandera o la soga: de lado solo para él (otro llega: el revisor de la fase 3)
				var id := SaveGame.whole(st, "obra", -1)
				if id < 0: return false
				_veto_for(p.id, "o%d" % id)
				return true
			"acostar":   # la cama del herido del otro lado: para este rescate y este herido, otra (fase 3 de Gemini, 8-dic: lo soltaban tres veces y al cuarto lo acostaban en el campo)
				var id := SaveGame.whole(st, "casa", -1)
				if sites == null or id < 0: return false
				_veto_for(p.id, "o%d" % id)
				if _veto_for(SaveGame.whole(st, "herido", -1), "o%d" % id):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var s := sites.get_site(id)
					Events.say("No pueden llevar al herido %s: está encerrada o del otro lado del agua; lo llevan a otra." % (Sites.named(s.tipo, "a") if not s.is_empty() else "a esa casa"), "warning")
				return true
			"rescatar":   # el caído al que este no llega: que vaya otro (fase 3 de Gemini, 8-dic: el rescatador iba y volvía sin parar)
				var who := people.get_person(SaveGame.whole(st, "herido", -1))
				if who == null: return false
				if _veto_for(p.id, "h%d" % who.id) and not people.all().any(func(q): return q.id != p.id and q.id != who.id and q.fallen < 0.0 and q.age(float(Clock.day)) >= PeopleBalance.ADULT_AGE and not vetoed(q.id, "h%d" % who.id)):
					_say_rescue_blocked(who, "encerrado")   # ya no queda quién pruebe: se avisa
				return true
			"levantar":   # el cuerpo del otro lado del agua (11.5·4c)
				var id := SaveGame.whole(st, "muerto", -1)
				if burials.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var rec: Dictionary = deaths.get_dead(id) if deaths else {}
					Events.say("No llegan al cuerpo de %s: queda de lado un rato." % String(rec.get("nombre", "alguien")), "warning")
				return true
			"enterrar":
				var id := SaveGame.whole(st, "obra", -1)
				if sites and sites.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					var s := sites.get_site(id)
					Events.say("No llegan %s: está encerrado o del otro lado del agua." % (Sites.named(s.tipo, "a") if not s.is_empty() else "al cementerio"), "warning")
				return true
			"guardar", "despensa":   # el puesto de mercado al que no se llega: el mercader con el canasto (iba y volvía para siempre) o quien va a comer ahí (lo vaciaba desde la otra orilla); el pulido del mercado. La casa, no
				var id := SaveGame.whole(st, "casa", -1)
				if sites == null or not Market.is_stall(sites.get_site(id)): return false
				if sites.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					Events.say("No llegan al puesto de mercado: está encerrado o del otro lado del agua.", "warning")
				return true
			"ir": continue
		return false
	return false

func _nav_query(from: Vector3, to: Vector3) -> PackedVector3Array:
	var t0 := Time.get_ticks_usec()
	var p := _mesh_path(from, to)
	stats.path_us += Time.get_ticks_usec() - t0
	stats.paths += 1
	return p

func _mesh_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return nav.find_path(from, to) if nav else NavigationServer3D.map_get_path(map, from, to, true)

## El camino de una PERSONA: el de `query`, rodeando los revolcaderos y el territorio de los lobos (6-dic;
## SafeRoute). `query` (la malla derecha) lo usan también los animales, los bueyes y el bote: esos no rodean
## nada (un lobo no rodea su guarida; el revisor).
func _person_query(from: Vector3, to: Vector3, by_side: bool = true) -> PackedVector3Array:
	var zones := _path_zones()
	if zones.is_empty(): return query.call(from, to)
	var r := SafeRoute.route(from, to, zones, query, _ground_y, by_side)
	if int(r.rodeos) > 0: stats["rodeos"] = int(stats.get("rodeos", 0)) + 1
	if bool(r.sin_rodeo): stats["sin_rodeo"] = int(stats.get("sin_rodeo", 0)) + 1
	return r.path

func _ground_y(x: float, z: float) -> float:
	return terrain.get_height(x, z) if terrain else 0.0

var _zones: Array = []
var _zones_frame := -1
## Las zonas de los lobos y los jabalíes que rodean los caminos (Wildlife.engage_zones), una vez por cuadro.
func _path_zones() -> Array:
	if _zones_frame != frame:
		_zones_frame = frame
		_zones = wildlife.engage_zones() if wildlife else []
	return _zones

## ¿Está caminando ahora? (para la animación; lo mismo que Person.walking)
func is_walking(id: int) -> bool:
	var p := people.get_person(id)
	return p != null and p.walking

## Hacia dónde mira (para el dibujo); Vector3.ZERO si no camina.
func heading(id: int) -> Vector3:
	var p := people.get_person(id)
	return p.heading if p and p.walking else Vector3.ZERO

func _forget_one(id: int) -> void:
	_fails.erase(id)
	_rescue_said.erase(id)
	_rescue_wait.erase(id)
	_walks.erase(id)
	if _waiting.has(id):
		_waiting.erase(id)
		queue.cancel(id)
	_serial.erase(id)
	_lods.erase(id)
	_asked_at.erase(id)
	_path_credit.erase(id)
	_urgent_cut.erase(id)
	_routes.erase(id)
	if roads: roads.release(id)

## Las carretillas que la gente tiene en la mano (Person.barrow, que se guarda) se anotan en Sites,
## que no las guarda (10·2): al cargar una partida o si cambia la gente. Una de un edificio que ya no
## está (o lleno: no debería) se suelta.
func _sync_barrows() -> void:
	_barrows_synced = true
	for p in people.all():
		if p.barrow < 0 or sites.barrows.holding(p.id) == p.barrow: continue
		var bs := sites.get_site(p.barrow)
		if bs.is_empty() or not sites.barrows.take(bs, p.id): p.barrow = -1

## Los bueyes con el yugo puesto (Person.ox, que se guarda) se anotan en Oxen, que no lo guarda
## (10·3b): al cargar una partida o si cambia la gente. Uno que ya no está (o lo lleva otro) se suelta.
func _sync_oxen() -> void:
	_oxen_synced = true
	for p in people.all():
		if p.ox < 0 or oxen.led_by(p.id) == p.ox: continue
		if not oxen.take(p.ox, p.id): p.ox = -1

## ¿Ya se anotó quién lleva a cada buey? (al cargar, en el primer paso; el aviso lo espera)
func oxen_synced() -> bool:
	return _oxen_synced

## Dónde queda el cuerpo (puro): donde murió, salvo que haya caído encima de algo (`obstacles`:
## [[centro, radio], …]: las pilas, las obras, las puertas de las casas, los otros cuerpos) o en el agua
## (`dry(q) -> bool`): ahí, el lugar más cerca que quede libre. El que muere de hambre se cae junto a la
## comida (las pilas del campamento están pegadas: correrlo de una lo dejaba encima de la de al lado),
## el pescador en el agua (y la mortaja quedaba bajo el agua, el revisor), el bebé en la puerta.
static func body_spot(at: Vector3, obstacles: Array, dry: Callable = Callable()) -> Vector3:
	if _body_fits(at, obstacles, dry): return at
	for r in [0.8, 1.4, 2.0, 2.6, 3.2, 4.0, 5.0, 6.5, 8.0, 10.0]:
		for k in 12:
			var a := k * TAU / 12.0
			var q := at + Vector3(cos(a), 0.0, sin(a)) * float(r)
			if _body_fits(q, obstacles, dry): return q
	return at

static func _body_fits(q: Vector3, obstacles: Array, dry: Callable) -> bool:
	if dry.is_valid() and not bool(dry.call(q)): return false
	for o in obstacles:
		var c: Vector3 = o[0]
		if Vector2(q.x - c.x, q.z - c.z).length() < float(o[1]): return false
	return true

## Lo que un cuerpo no pisa: las pilas, las obras (por su radio), las puertas de las casas y los otros
## cuerpos sin enterrar.
func _body_obstacles() -> Array:
	var out: Array = []
	if stocks:
		for pile in stocks.piles: out.append([pile.get("centro", pile.uso), BODY_CLEAR_M])
	if sites:
		for s in sites.sites:
			out.append_array(Sites.blockers_of(s, 0.4, ""))   # un muro, a lo largo (7-dic)
			if Sites.is_home(s): out.append([Sites.door_of(s), 1.0])
	if deaths:
		for d in deaths.unburied(): out.append([d.pos, BODY_APART_M])
	return out

func _on_dry_land(q: Vector3) -> bool:
	return terrain == null or not terrain.is_water(q.x, q.z)

const BODY_APART_M: float = 0.9   ## dos cuerpos, por lo menos a tanto (si no, quedaban encimados)
const BODY_CLEAR_M: float = 1.9   ## a tanto del centro de una pila (la de la comida mide ~1,5 m)

## A qué paso camina: con el buey, al del buey (10·3b).
static func _paced(p: Person, speed: float) -> float:
	if p.sick != "": speed *= Sickness.SPEED   # enfermo (12f): acá, porque la velocidad se pone en varios lugares (el revisor)
	if p.carry.begins_with("presa_") or p.carry == "herido": speed *= Hunting.carry_slow(p.carry.trim_prefix("presa_"))   # con el ciervo (12b), el jabalí (12c-2) o un herido (12c) al hombro
	return minf(speed, OxenRun.LEAD_SPEED) if p.ox >= 0 else speed

## Lo que esperan los bueyes (Oxen.hold, 10·3b): una vez por cuadro (y otra si alguien reservó un
## acarreo o un buey). Cuenta, por corral, los boyeros que pueden trabajar ahora y no llevan ni van a
## buscar un buey. A la tarde, nada: el
## boyero prefiere la plaza y lo pesado lo llevan los peones.
func _ox_hold() -> Dictionary:
	if oxen == null or sites == null or stocks == null: return {}
	if _hold_frame == frame: return _hold
	_hold_frame = frame
	_hold = {}
	if Decider.is_evening(Clock.hour) or not oxen.oxen.any(func(ox): return int(ox.corral) >= 0): return _hold
	var boyeros := {}
	for p in people.all():
		if p.job < 0 or oxen.holding(p.id) >= 0 or not Decider.is_laborer(p, Clock.day): continue
		var s := sites.get_site(p.job)
		if s.is_empty() or String(s.estado) != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): continue
		if not boyeros.has(p.job): boyeros[p.job] = []
		boyeros[p.job].append(p.position)
	if boyeros.is_empty(): return _hold
	_hold = oxen.hold(sites, stocks, boyeros, now_hours())
	return _hold

## Los bebés en su cuna (11.5·3): `in_cradle` no se guarda; al cargar (o si cambia la gente) se
## recalcula ya, antes del primer paso (si no, se veían caminando hasta pensar; el revisor).
func _cradles_now() -> void:
	var day := float(Clock.day) + Clock.hour / 24.0
	for p in people.all(): p.in_cradle = Families.is_baby(p, day)

func _forget() -> void:
	_fails.clear()
	_walks.clear()
	_routes.clear()
	_waiting.clear()
	_asked_at.clear()
	_path_credit.clear()
	_serial.clear()
	_lods.clear()
	queue = PathQueue.new()
