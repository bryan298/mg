extends SceneTree
## El jugador emulado (regla 9 de docs/ARQUITECTURA.md): juega la partida sin ventana y
## acelerado, días enteros, y anota cada día en un registro lo que pasó. Crece con el juego:
## cada paso de docs/ALDEANOS.md le suma lo que haría una persona (hoy no hay nada que
## ordenar todavía: la gente come, toma y duerme en el campamento) y las reglas que tiene que vigilar.
##
## Desde el 9.1 hace lo que haría el jugador: el primer día marca para cosechar las matas de
## bayas y unos árboles cerca del campamento, y cada mañana vuelve a marcar las matas que ya
## dieron otra vez (lo hace por la herramienta, Harvest.mark: lo mismo que el recuadro). Y
## desde el 9.2, el primer día pone un depósito rumbo al bosque (BuildTool.place_at, lo mismo
## que el clic), como haría quien ve que los troncos viajan 50 m.
## Con `siembra=1` (docs/SIEMBRA.md) juega el año como un jugador que piensa en el invierno: el
## primer día pone la granja y, terminada, traza tres campos (nabos, habas y uno de trigo para el
## otoño), le da 3 labradores (la recolectora queda sin gente); en verano levanta dos chozas para el
## invierno. El registro suma cómo le fue a cada campo. Para ver si se pasa el primer invierno:
## `dias=28 siembra=1`. (La primera corrida ponía la granja el día 2 y los campos el 4: las habas
## perdían la primavera; y sin chozas, el invierno los mataba de frío.)
## Uso: Godot --headless --path . --audio-driver Dummy -s tools/sondas/partida_emulada.gd -- semilla=1234 dias=3 velocidad=30
## Registro: /tmp/salmar_sondas/reinicio/partida/registro.md (con SALMAR_SONDAS=x, en partida_x/)
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/partida%s/" % ("" if OS.get_environment("SALMAR_SONDAS") == "" else "_" + OS.get_environment("SALMAR_SONDAS"))   # con SALMAR_SONDAS, su propia carpeta: varias sesiones corren partidas a la vez y el registro de una pisaba el de otra
var days := 3
var speed := 30.0
var m = null
var clock = null
var t = null
var start_day := 1
var last_day := -1
var day_t0 := 0
var day_frames := 0
var fails: Array = []
var idle_since := {}          ## id → segundos de juego sin plan
var freezing_since := {}   ## persona → s de juego helada sin ir a calentarse (el invierno, 4-dic)
var log := PackedStringArray()
var real_t0 := 0
var start_food := 0
var prev_stats := {}
var deaths: Array = []        ## [día, nombre, causa, raciones que quedaban]
var last_seen := {}            ## id → cómo estaba la última vez que se lo vio (para explicar una muerte de frío)
var zone_news := false         ## llegó el aviso de una zona agotada: el jugador la mueve (paso 11)
var stalled_news := false      ## llegó un aviso de obra que no avanza
var builder_news := false      ## y era el de "nadie la construye": el jugador saca a alguien de un puesto
var dysentery_news := false    ## llegó el aviso de una disentería ("un pozo cerca de las casas lo evita"): el jugador pone un pozo
var wells: Array = []          ## los pozos que puso por eso (dos como mucho)
var freed: Array = []          ## [obra del puesto, el cupo que tenía] que el jugador bajó para tener un peón (los devuelve al terminar las obras)
var empty_day := -1           ## el día en que se acabó la comida
var site := -1                ## el depósito que pone el jugador el primer día
var jobs_sites := {}           ## paso 9.3: "recolectora" y "lenador" → la obra que puso el jugador
var farming := false           ## siembra=1: pone la granja y los campos
var farm_fields: Array = []    ## los campos que trazó (ids)
var houses: Array = []         ## las chozas que puso para el invierno (siembra=1)
var market := false            ## mercado=1 (10·4d): con las chozas terminadas, pone un puesto de mercado entre ellas
var merchants := false         ## mercaderes=1 (5.51): al abrir el área, un mercader fijo en cada puesto (el jugador que lo usa)
var merchants_set := false
var stall := -1
var trace_job := ""            ## oficio=<tipo> (p. ej. pescador): cada hora de juego, qué hace el que trabaja ahí y por qué
var _trace_job_hour := -1
var trace_far := false   ## lejos=1: cada 14 días, a qué distancia vive cada trabajador de su puesto, qué ahorraría cambiar puestos entre dos y si hay casa cerca del trabajo
var _far_day := -1
var trace_rot := false   ## podre=1: dónde se pudre lo fresco (carne y pescado fresco, por pila y su obra) y a qué distancia quedan la leña y el granero
var _rot_hour := -1
var rot_where := {}   ## "tipo · obra" → lo que se pudrió ahí (estimado hora a hora con Stocks.rot_rate)
var trace_homes := Vector2i(-1, -1)   ## casas=<desde>-<hasta>: cada 6 horas de juego, las camas de cada casa, quién duerme en carpa y cada mudanza
var _trace_homes_slot := -1
var _homes_hooked := false
var trace_poor := false       ## pobres=1: en invierno, cada hora, las casas sin leña, comida o agua: quién vive, qué hace y por qué (el reparto, 6-dic)
var _poor_hour := -1
var trace_who := ""           ## quien=<nombre>: cada media hora de juego, cómo está esa persona (calor, vida, dónde, qué hace)
var _who_slot := -1
var trace := false             ## traza=1: cada hora de juego, los que tienen hambre o sed por debajo de 20 y por qué hacen lo que hacen (las reglas vigiladas)
var _trace_hour := -1
var no_sickness := false       ## enfermedad=0 (12f): el mismo año sin enfermedad, para comparar las muertes
var hunt := false              ## caza=1 (12b): el día 3, la cabaña del cazador al borde del manchón de ciervos más cerca
var lodge := -1
var food_by_day: Array = []    ## [día, raciones en las pilas, en la granja]
var photos := false            ## fotos=1 (con pantalla): la granja y sus campos a mediodía, día por medio
var roads_on := false          ## caminos=1 (13d): traza caminos a las obras y mejora a grava el de la granja cuando sobra piedra
var road_to := {}              ## obra → el camino que le trazó el jugador
var road_tried := {}           ## obra → el día que probó y no hubo por dónde (vuelve a probar a los 4 días: la red creció)
var freed_day := -1            ## el día en que sacó a alguien de un puesto (los devuelve aunque quede camino, a los 4 días)
var upgraded: Array = []       ## los caminos que mandó a mejorar
var road_news := false         ## llegó el aviso de un camino parado sin peones libres: saca a uno de un puesto (como con las obras)
var road_prio_news := false    ## y el de "dale prioridad desde su ficha": se la da a los caminos que avisaron
var start_stone := 0
var last_photo := -1
## aldea=1 (docs/ALDEANOS.md 5.25): después del año de la siembra, arma la aldea entera como un jugador:
## una calle con lotes a los lados (las casas mirándola), otra que la cruza para los talleres, todos los
## edificios, la gente repartida cada mañana y las casas que crecen. Y mide que cada cosa funcione.
var village := false
var showcase := false          ## muestra=1: la aldea de muestra: arranca con más provisiones, más semillas y siete parejas que llegan en bote los primeros días (manos de sobra para armar todo)
var village_from := 29         ## desde qué día juega la aldea (el primer año queda como el de base; en la de muestra, desde el día 2)
var boats_sent := 0
var max_unburied := 0           ## lo más que hubo sin enterrar al cambiar el día (aldea=1 / muestra=1; 6-dic)
var fixed_step := false        ## corre con paso fijo (`--fixed-fps 30 … -- paso=fijo`): cada cuadro, lo mismo; sin esperar al reloj; repetible
var fisher_early := false      ## casapesca=1: en la partida orgánica, la casa del pescador ya el primer año (el día 8, con las chozas): para medir sola esa idea
## La casa del pescador, apagada por defecto (10-dic, decisión del usuario: "camino 2"). La levantaba al lado de la choza
## del pescador, lejos (96 a 217 m del granero); el pescador no se mudaba (en invierno no se muda a una casa sin leña) y
## la ocupaba una familia recién llegada que no pescaba: ahí salían casi todas las muertes de las 4 aldeas (sed, hambre o
## frío según el azar). Una casa así es problema del jugador, no del juego: el jugador emulado juega como uno que no la
## hace. `casapesca=aldea` la vuelve a hacer como hasta el 10-dic; `casapesca=1`, además el primer año.
var fisher_house_on := false
var street := {}               ## {a, dir, largo, c: el cruce, perp, ramal: largo de cada ramal}
var lots: Array = []           ## [{en: Vector3 sobre la calle, n: Vector3 hacia el lote, cruce: bool, usado: bool}]
var street_ids: Array = []     ## lo trazado: "principal", "ramal1", "ramal-1" (para no repetir)
var street_tries := {}         ## tramo → el día que se probó y no se pudo
var built := {}                ## tipo → [obra, …]: todo lo que puso el jugador (también lo del primer año)
var special: Array = []        ## las obras con lugar propio (la costa, las rocas, la orilla): les traza un camino
var staffed := {}              ## obra → días que amaneció con gente
var could := {}                ## obra → días con gente y con lo que pide a mano: a CRAFT_REACH m, con leña si es horno (o sin pedir nada)
var pile_max := {}             ## obra → lo más que tuvo en sus pilas
var plan_i := 0                ## hasta dónde llegó en VILLAGE_PLAN
var plan_skip := {}            ## paso del plan → el día que no hubo lugar (vuelve a probar a los 3 días)
var keep_bonus_until := -1     ## hasta qué día deja peones de más (el aviso de "nadie la construye")
var bell_until := -1.0         ## la campana: hasta qué hora corrida suena
var wolf_news := false         ## llegó el aviso de los lobos: el jugador toca la campana
var upgrades_asked := 0        ## las mejoras de casas que pidió
var gate_log: Array = []       ## por día: [día, gente, camas libres, días de comida]
var start_amt := {}            ## lo que había de cada bien al empezar (las cuentas)
var fields2: Array = []        ## los campos de la segunda granja y el de lino
var speed_now := 0.0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dias="): days = maxi(int(a.get_slice("=", 1)), 1)
		if a.begins_with("velocidad="): speed = maxf(float(a.get_slice("=", 1)), 1.0)
		if a == "siembra=1": farming = true
		if a == "mercado=1": market = true
		if a == "mercaderes=1": merchants = true
		if a == "caza=1": hunt = true
		if a == "enfermedad=0": no_sickness = true
		if a == "traza=1": trace = true
		if a == "pobres=1": trace_poor = true
		if a.begins_with("quien="): trace_who = a.get_slice("=", 1)
		if a.begins_with("oficio="): trace_job = a.get_slice("=", 1)
		if a == "podre=1": trace_rot = true
		if a == "lejos=1": trace_far = true
		if a.begins_with("casas="): trace_homes = Vector2i(int(a.get_slice("=", 1).get_slice("-", 0)), int(a.get_slice("=", 1).get_slice("-", 1)))
		if a == "fotos=1": photos = true
		if a == "caminos=1": roads_on = true
		if a == "casapesca=1":
			fisher_early = true
			fisher_house_on = true
		if a == "casapesca=aldea": fisher_house_on = true
		if a == "aldea=1" or a == "muestra=1":
			if a == "muestra=1":
				showcase = true
				village_from = 2
			village = true
			farming = true
			hunt = true
			market = true
			roads_on = true
	fixed_step = "paso=fijo" in OS.get_cmdline_user_args()   # (Godot se queda con `--fixed-fps`: no se ve desde acá)
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")

func _fail(what: String) -> void:
	if fails.size() < 30: fails.append("día %d %s: %s" % [clock.day, _hhmm(clock.hour), what])

## Del que nombra un aviso del jabalí o de los lobos: qué había decidido hacer antes (su último "porqué"), qué
## hace ahora y a cuánto está del revolcadero o de la guarida más cerca. Para saber por qué se metió ahí (6-dic:
## el registro decía a quién le gruñó el jabalí, no qué iba a hacer). Solo lee: no cambia la partida.
func _beast_context(text: String) -> String:
	var name := ""
	for key in ["le gruñó a ", "carga contra ", "Acechan a "]:
		var i := text.find(key)
		if i >= 0:
			name = text.substr(i + key.length()).get_slice(" ", 0).get_slice(":", 0).get_slice("!", 0).get_slice(".", 0).get_slice(",", 0)
			break
	if name == "": return ""
	for p in m.people.all():
		if String(p.name).get_slice(" ", 0) != name: continue
		var why := String(p.why[0][0]) if p.why.size() > 0 and p.why[0] is Array else "?"
		var st: Dictionary = p.current_step()
		var den := INF
		var kind := ""
		for pl in m.wildlife.places:
			if not String(pl.especie) in ["lobo", "jabali"]: continue
			var d := Vector2(p.position.x - pl.centro.x, p.position.z - pl.centro.z).length()
			if d < den:
				den = d
				kind = String(pl.especie)
		return " [había decidido: %s · ahora: %s · a %d m %s]" % [why, String(st.get("que", st.get("k", "?"))), int(den), "del revolcadero" if kind == "jabali" else "de la guarida"]
	return ""

func _hhmm(h: float) -> String:
	var mm := int(round(h * 60.0)) % (24 * 60)
	return "%02d:%02d" % [mm / 60, mm % 60]

func _process(delta: float) -> bool:
	if m == null:
		var cs = current_scene
		if cs == null or not "people_sim" in cs or cs.people_sim == null or not cs.people_sim.running: return false
		m = cs
		clock = root.get_node("/root/Clock")
		t = root.get_node("/root/Game").terrain
		start_day = clock.day
		last_day = clock.day
		clock.set_speed(speed)   # más rápido que el ×5 del jugador: la regla 11 dice que da igual
		real_t0 = Time.get_ticks_msec()
		day_t0 = real_t0
		log.append("# Partida emulada · semilla %d · %d días a ×%d%s\n" % [root.get_node("/root/Game").seed, days, int(speed), " · paso fijo" if fixed_step else ""])
		if showcase: _showcase_start()
		start_food = m.stocks.total()
		start_stone = m.stocks.amount("piedra")
		if no_sickness: m.people_sim.sickness = false
		_play_harvest(true)
		if hunt: _play_hunt()   # la caza (12b): con o sin la siembra
		if farming: _play_farming()
		root.get_node("/root/Events").notify.connect(func(text, _k): if "en su zona" in String(text): zone_news = true)
		root.get_node("/root/Events").notify.connect(func(text, _k):
			if " no avanza" in String(text): stalled_news = true
			if "nadie la construye" in String(text): builder_news = true
			if "camino" in String(text) and "peones libres" in String(text): road_news = true
			if "camino" in String(text) and "dale prioridad" in String(text): road_prio_news = true)
		root.get_node("/root/Events").notify.connect(func(text, _k): if "se enfermó de disentería" in String(text): dysentery_news = true)
		root.get_node("/root/Events").notify.connect(func(text, _k): if String(text).begins_with("¡Lobos!"): wolf_news = true)
		root.get_node("/root/Events").notify.connect(func(text, _k):
			if String(text).begins_with("Nació "): born_n += 1
			if String(text).begins_with("Llegó un bote con"): boats_n += 1
			if village and (String(text).begins_with("Nació ") or String(text).begins_with("Llegó un bote") or " murió" in String(text) or "Se fueron de la isla" in String(text) or "puede crecer" in String(text) or "terminó su mejora" in String(text) or "jabalí" in String(text) or "obos" in String(text) or "no avanza: está" in String(text)): log.append("<!-- día %d %s: %s%s -->" % [clock.day, _hhmm(clock.hour), text, _beast_context(String(text))]))
		if village:
			for k in VILLAGE_GOODS: start_amt[k] = int(m.stocks.amount(k))
			speed_now = speed
		root.get_node("/root/Events").notify.connect(func(text, _k):   # la enfermedad (12f): cada caso al registro
			if "se enfermó de" in String(text) or " atiende a " in String(text) or " ya está repuest" in String(text):
				print("AVISO día %d %02d:%02d: %s" % [clock.day, int(clock.hour), int(fmod(clock.hour, 1.0) * 60.0), text])
				log.append("<!-- día %d: %s -->" % [clock.day, text]))
		root.get_node("/root/Events").person_died.connect(func(id, n, c):
			deaths.append([clock.day, n, c, m.stocks.total(), String(last_seen.get(id, ""))])
			if c in ["hambre", "sed"] and m.stocks.edible_total() > 0 and c == "hambre": _fail("%s murió de hambre con %d raciones en las pilas" % [n, m.stocks.edible_total()])   # sin la reserva del molino y las gallinas (FoodReserve)
			if c == "sed": _fail("%s murió de sed con el pozo a %s" % [n, "mano" if not m.people_sim.water.is_empty() else "ninguna parte"])
			var seen := String(last_seen.get(id, ""))   # "(leña adentro 0.0)" o, desde 5.30, "(leña adentro 0.0, despensa …)": el revisor del 6-dic
			if c == "frío" and "se calienta en su choza, adentro" in seen and not ("(leña adentro 0.0)" in seen or "(leña adentro 0.0," in seen): _fail("%s murió de frío adentro de su choza, con leña" % n))
		log.append("| Día | Gente | Qué hacen (al cambiar el día) | Raciones | Comidas | Tragos | Cosechado (bayas / troncos) | Comida / agua / descanso / calor (prom.) | Decisiones | Caminos (ms c/u) | No llegaron | En el agua | Cuadros/s | s de juego por s real | Leña: pilas / casas / quemada · alcanza (días) · sin casa |")
		log.append("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
		return false
	day_frames += 1
	_watch(delta)
	if zone_news:
		zone_news = false
		_move_zones()
	if photos and clock.hour >= 12.0 and clock.day != last_photo and clock.day % 2 == 1: _photo()
	if stalled_news:   # lee el aviso y hace lo que dice: un peón libre, o prioridad a la obra que no avanza
		stalled_news = false
		for st in m.sites.sites:
			if String(st.estado) != "obra": continue
			if bool(st.get("aviso_lento", false)) and int(st.get("prioridad", 0)) == 0:
				m.sites.set_priority(int(st.id), 1)
				log.append("<!-- día %d: %s no avanza: el jugador le da prioridad -->" % [clock.day, m.sites.BUILDINGS[st.tipo].nombre])
		if builder_news and village and clock.day >= village_from: keep_bonus_until = clock.day + 3   # en la aldea reparte él cada mañana: deja más peones unos días
		elif builder_news: _free_a_builder()   # solo con el aviso de "nadie la construye" (el revisor: liberaba uno por cada aviso)
		builder_news = false
	if dysentery_news:
		dysentery_news = false
		_play_well()
	if road_prio_news and village and clock.day >= village_from and m.sites.sites.any(func(x): return String(x.estado) == "obra"):
		road_prio_news = false   # en la aldea, con obras en marcha, los caminos esperan (el 6-dic, siete caminos con prioridad dejaron las chozas al 0 % y la gente se heló)
	if road_prio_news:   # el camino que no avanza porque los peones están con otras cosas (13d): le da prioridad, como a una obra
		road_prio_news = false
		for r in m.roads.roads:
			if bool(r.get("aviso", false)) and int(r.get("prioridad", 0)) == 0:
				m.roads.set_priority(int(r.id), 1)
				log.append("<!-- día %d: el camino de %d m no avanza: el jugador le da prioridad -->" % [clock.day, roundi(m.roads.length_of(r.puntos))])
	if road_news:   # el camino que no avanza porque no hay peones libres (13d): saca a uno de un puesto, uno solo para los caminos
		road_news = false
		if village and clock.day >= village_from: keep_bonus_until = clock.day + 3
		elif freed.size() < 2: _free_a_builder()
	if trace: _trace_needs()
	if trace_poor: _trace_poor()
	if trace_who != "": _trace_who()
	if trace_job != "": _trace_job()
	if trace_homes.x >= 0: _trace_homes()
	if trace_rot: _trace_rot()
	if trace_far: _trace_far()
	if clock.day != last_day:
		_write_day()
		last_day = clock.day
		if int(m.people.count()) == 0 and clock.day - start_day < days:   # no queda nadie: no hay nada más que medir
			log.append("\n**Se corta el día %d: no queda nadie.**\n" % clock.day)
			print("CORTE día %d: no queda nadie" % clock.day)
			days = clock.day - start_day
		if clock.day - start_day >= days: _finish()
		else:
			_play_harvest(false)
			_restore_builders()
			if hunt: _play_hunt()   # la caza (12b): con o sin la siembra
			if farming: _play_farming()
			if roads_on: _play_roads()
			if showcase: _showcase_boats()
			if village and fisher_early and clock.day >= 8 and clock.day < village_from: _fisher_house()
			if village: _play_village()
	if village: _village_bell()
	return false

## La traza (traza=1): una vez por hora de juego, quien tiene hambre o sed fuertes, qué hace y por qué
## (las reglas vigiladas: morir de hambre con raciones en las pilas o de sed con el pozo a mano).
var _trace_pos := {}   ## persona → dónde estaba la hora anterior (la traza)
## La traza de las casas pobres (pobres=1; 6-dic, el reparto): en invierno, una vez por hora de juego, cada casa
## con gente sin leña, sin comida o sin agua: qué le falta, a cuántos metros de su puerta está la pila más cerca
## de cada cosa (y cuánto hay libre), y de cada uno que vive ahí, cómo está, qué hace y sus porqués. Solo lee.
func _trace_who() -> void:
	var slot: int = int(clock.day) * 48 + int(clock.hour * 2.0)
	if slot == _who_slot: return
	_who_slot = slot
	for p in m.people.all():
		if not String(p.name).begins_with(trace_who): continue
		var home: Dictionary = m.people_sim._home_of(p)
		var st: Dictionary = p.current_step()
		var plan := PackedStringArray()
		for x in p.plan: plan.append(String(x.get("k", "?")))
		print("QUIEN d%d %05.2f %s · calor %.0f vida %.0f com %.0f sed %.0f desc %.0f · %s (%s) · %s · casa %s leña %.1f · siente %.1f aire %.1f · enfermo '%s' frio_h %.1f · abrigo %s · plan %s · pos %s" % [clock.day, clock.hour, p.name,
			Needs.value(p, Needs.WARMTH), p.health, Needs.value(p, Needs.SATIETY), Needs.value(p, Needs.THIRST), Needs.value(p, Needs.REST),
			String(st.get("que", "pensando")), String(st.get("k", "")), String(m.people_sim.shelter_of(p).lugar),
			str(int(home.get("id", -1))), Sites.firewood_of(home) if not home.is_empty() else -1.0, m.people_sim.felt_of(p), m.people_sim.air_c,
			p.sick, p.cold_h, str(Clothing.wearing(p.coat_until, float(clock.day) + clock.hour / 24.0)), ",".join(plan), str(Vector2i(p.position.x, p.position.z))])

func _trace_poor() -> void:
	if GameClock_season(clock.day) != 3: return
	var h: int = int(clock.day) * 24 + int(clock.hour)
	if h == _poor_hour: return
	_poor_hour = h
	var free: Dictionary = m.stocks.free_by_kind()
	for sd in m.sites.sites:
		if not Sites.is_home(sd) or String(sd.estado) != "lista" or not m.sites.lived(int(sd.id)): continue
		var wood: float = Sites.firewood_of(sd)
		var food: int = Sites.pantry_total(sd)
		var water: int = Sites.water_of(sd)
		if wood >= 0.5 and food > 0 and water > 0: continue
		var door: Vector3 = Sites.door_of(sd)
		var piles := PackedStringArray()
		var pw: int = m.stocks.pile_of("leña", door)
		piles.append(("leña a %.0f m (%d libres)" % [Vector2(m.stocks.piles[pw].uso.x - door.x, m.stocks.piles[pw].uso.z - door.z).length(), int(free.get("leña", 0))]) if pw >= 0 else "sin pila de leña")
		var best_f := INF
		var best_k := ""
		for k in PeopleBalance.FOODS:
			if int(free.get(k, 0)) <= 0: continue
			var pi: int = m.stocks.pile_of(k, door)
			if pi < 0: continue
			var d := Vector2(m.stocks.piles[pi].uso.x - door.x, m.stocks.piles[pi].uso.z - door.z).length()
			if d < best_f:
				best_f = d
				best_k = k
		piles.append(("comida (%s) a %.0f m" % [best_k, best_f]) if best_k != "" else "sin comida en las pilas")
		var who := PackedStringArray()
		for p in m.people.all():
			if p.home != int(sd.id): continue
			var st: Dictionary = p.current_step()
			who.append("%s (%s%s%s, comida %.0f agua %.0f calor %.0f vida %.0f) %s · por qué %s" % [p.name.get_slice(" ", 0), p.stage(float(clock.day)), " enfermo" if p.sick != "" else "", " herido" if p.wounded else "", float(p.needs.get("saciedad", 100.0)), float(p.needs.get("hidratacion", 100.0)), float(p.needs.get("calor", 100.0)), p.health, str(st.get("que", st.get("k", "?"))), str(p.why.slice(0, 4))])
		print("POBRE día %d %02d h · casa %d (leña %.1f, despensa %d, agua %d) · %s · %s" % [clock.day, int(clock.hour), int(sd.id), wood, food, water, ", ".join(piles), " | ".join(who)])

func _trace_needs() -> void:
	var h: int = int(clock.day) * 24 + int(clock.hour)
	if h == _trace_hour: return
	_trace_hour = h
	for p in m.people.all():
		var sat: float = float(p.needs.get("saciedad", 100.0))
		var hyd: float = float(p.needs.get("hidratacion", 100.0))
		var moved := Vector2(p.position.x, p.position.z).distance_to(_trace_pos.get(p.id, Vector2(p.position.x, p.position.z)))
		_trace_pos[p.id] = Vector2(p.position.x, p.position.z)
		if sat < 20.0 or hyd < 20.0:
			var st: Dictionary = p.current_step()
			var goal := ""   # adónde va y a qué distancia, y cuánto se movió en la hora (las caminatas de horas del invierno)
			if st.get("k", "") == "ir": goal = " · destino a %.0f m" % Vector2(float(st.get("x", 0.0)) - p.position.x, float(st.get("z", 0.0)) - p.position.z).length()
			print("TRAZA día %d %02d h · %s: comida %.0f agua %.0f calor %.0f vida %.0f · %s%s · por qué %s · en (%d, %d) movió %.0f m · vel %.2f%s%s" % [clock.day, int(clock.hour), p.name.get_slice(" ", 0), sat, hyd, float(p.needs.get("calor", 100.0)), p.health, str(st.get("que", "")), " (enfermo)" if p.sick != "" else "", str(p.why.slice(0, 5)), int(p.position.x), int(p.position.z), moved, p.speed, goal, " caminando" if p.walking else ""])

## El jugador lee el aviso de la obra que nadie construye ("sacá a alguien de un puesto") y hace eso: baja en
## uno el puesto que menos falta hace ahora (la recolectora, la leñera fuera del otoño, el cazador, el leñador),
## y lo devuelve cuando ya no quedan obras. Como haría cualquiera (el año del 5-dic: la choza del pescador,
## puesta el día 5, seguía al 0 % el día 18).
func _free_a_builder() -> void:
	var season: int = int(clock.day - 1) / 7 % 4
	var order: Array = ["recolectora"] + (["lenera"] if season != 2 else []) + ["cazador", "lenador"]
	for k in order:
		var id: int = lodge if k == "cazador" else int(jobs_sites.get(k, -1))
		if id < 0: continue
		var sd: Dictionary = m.sites.get_site(id)
		if sd.is_empty() or String(sd.estado) != "lista" or int(sd.get("cupo", 0)) <= 0: continue
		freed.append([id, int(sd.cupo)])
		freed_day = clock.day
		m.sites.set_cupo(id, int(sd.cupo) - 1)
		m.people_sim.jobs_dirty = true
		log.append("<!-- día %d: una obra no avanza: el jugador saca uno de %s -->" % [clock.day, m.sites.BUILDINGS[k].nombre])
		return

## El jugador lee el aviso de la disentería ("tomó agua del lago. Un pozo cerca de las casas lo evita") y pone
## un pozo cerca de donde estaba el que se enfermó (donde la gente toma del lago), con prioridad. Dos como
## mucho, y no a menos de 25 m de otro pozo (el año del 5-dic, semilla 314: un labrador con disentería en
## los días de arar y sembrar, y la granja sembró 109 de 147 celdas).
func _play_well() -> void:
	if wells.size() >= 2: return
	var at := Vector3.INF
	for p in m.people.all():
		if p.sick == "disenteria": at = p.position
	if at == Vector3.INF: return
	for w in m.people_sim.water + m.sites.water_points():
		if String(w.get("nombre", "")) == "del pozo" and Vector2(w.mira.x - at.x, w.mira.z - at.z).length() < 25.0: return   # ya hay uno ahí cerca
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = "pozo"
	var q := Vector3.INF
	for ring in range(4, 40, 3):
		for k in 16:
			var c: Vector3 = at + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * float(ring)
			if m.build_tool.check(c) == "":
				q = c
				break
		if q != Vector3.INF: break
	if q != Vector3.INF:
		var id: int = m.build_tool.place_at(q)
		if id >= 0:
			m.sites.set_priority(id, 1)
			wells.append(id)
			log.append("<!-- día %d: disentería por agua del lago: el jugador pone un pozo (obra %d) donde toman -->" % [clock.day, id])
	m.build_tool.tipo = keep

## Sin obras, el jugador devuelve los puestos que bajó.
func _restore_builders() -> void:
	if village and clock.day >= village_from: return   # reparte él cada mañana (_staff_village)
	if freed.is_empty() or m.sites.sites.any(func(x): return String(x.estado) == "obra"): return
	# Tampoco mientras quede camino por hacer (13d), pero solo si hay con qué (la piedra) y como mucho 4 días (el revisor: una
	# mejora sin piedra en las pilas dejaba los dos puestos sacados el resto del año)
	if roads_on and clock.day - freed_day < 4 and (m.roads.has_work(m.harvest.gone) or (m.roads.wants_stone() and _stone_spare() > 0)): return
	for e in freed:
		if not m.sites.get_site(int(e[0])).is_empty(): m.sites.set_cupo(int(e[0]), int(e[1]))
	log.append("<!-- día %d: ya no hay obras: el jugador devuelve %d puestos -->" % [clock.day, freed.size()])
	freed = []
	m.people_sim.jobs_dirty = true

## La traza de un oficio (oficio=<tipo>): una vez por hora de juego, qué hace cada uno de ese edificio, por
## qué, y lo que juntó el edificio.
func _trace_job() -> void:
	var h: int = int(clock.day) * 24 + int(clock.hour)
	if h == _trace_job_hour: return
	_trace_job_hour = h
	for s in m.sites.sites:
		if String(s.tipo) != trace_job: continue
		var who: Array = m.people.all().filter(func(p): return p.job == int(s.id))
		var line := "OFICIO día %d %02d h · %s %d (%s %.0f %%)" % [clock.day, int(clock.hour), trace_job, int(s.id), String(s.estado), m.sites.progress(int(s.id)) * 100.0]
		if who.is_empty(): line += " · sin nadie"
		for p in who:
			line += " · %s: %s · por qué %s" % [p.name.get_slice(" ", 0), str(p.current_step().get("que", "")), str(p.why.slice(0, 3))]
		print(line)

## A qué distancia vive cada uno de su trabajo (lejos=1): cada 14 días a mediodía, por trabajador con puesto, la distancia
## de donde duerme (la puerta de su casa o su carpa) a su puesto; cuántos a más de 45 m (BED_NEAR_M) y de 90; lo que se
## ahorraría cambiando puestos entre dos (de a pares, el mejor primero, como Homes.plan con las casas) y, de los lejos,
## si hay una casa terminada a menos de 45 m de su puesto (con o sin cama libre). Solo lee.
func _trace_far() -> void:
	if int(clock.day) == _far_day or int(clock.hour) != 12 or int(clock.day) % 14 != 0: return
	_far_day = int(clock.day)
	var ws: Array = []
	for p in m.people.all():
		if int(p.job) < 0: continue
		var js = m.sites.get_site(int(p.job))
		if js.is_empty() or String(js.estado) != "lista": continue
		var bed: Vector3 = Homes.bed_of(p, m.sites, m.people_sim.tents)
		if bed == Vector3.INF: bed = p.position
		ws.append({"p": p, "job": js, "bed": bed, "d": Vector2(bed.x - js.pos.x, bed.z - js.pos.z).length()})
	if ws.is_empty(): return
	var ds: Array = ws.map(func(w): return float(w.d))
	ds.sort()
	var far45 := ws.filter(func(w): return float(w.d) > 45.0)
	var far90 := ws.filter(func(w): return float(w.d) > 90.0)
	# Cambiar puestos de a pares: la ganancia más grande primero, cada uno una vez
	var used := {}
	var gain := 0.0
	var swaps := 0
	while true:
		var best := 0.0
		var pair: Array = []
		for i in ws.size():
			if used.has(i): continue
			for j in range(i + 1, ws.size()):
				if used.has(j) or int(ws[i].job.id) == int(ws[j].job.id): continue
				var a: Vector3 = ws[i].bed
				var b: Vector3 = ws[j].bed
				var ja: Vector3 = ws[i].job.pos
				var jb: Vector3 = ws[j].job.pos
				var g: float = float(ws[i].d) + float(ws[j].d) - Vector2(a.x - jb.x, a.z - jb.z).length() - Vector2(b.x - ja.x, b.z - ja.z).length()
				if g > best:
					best = g
					pair = [i, j]
		if pair.is_empty() or best < 20.0: break
		used[pair[0]] = true
		used[pair[1]] = true
		gain += best
		swaps += 1
	var house_near := 0
	var bed_near := 0
	for w in far45:
		var any := false
		var room := false
		for s in m.sites.sites:
			if not Sites.is_home(s): continue
			if Vector2(s.pos.x - w.job.pos.x, s.pos.z - w.job.pos.z).length() > 45.0: continue
			any = true
			var res: int = m.people.all().filter(func(q): return int(q.home) == int(s.id)).size()
			if res < int(Sites.beds_of(s)): room = true
		if any: house_near += 1
		if room: bed_near += 1
	var worst: Array = ws.duplicate()
	worst.sort_custom(func(x, y): return float(x.d) > float(y.d))
	print("LEJOS día %d · trabajadores %d · mediana %.0f m · a más de 45 m: %d · a más de 90 m: %d · cambiando puestos de a pares: %d cambios ahorran %.0f m por día de ida · de los lejos, con casa a 45 m de su puesto: %d (con cama libre: %d) · los más lejos: %s" % [clock.day, ws.size(), float(ds[ds.size() / 2]), far45.size(), far90.size(), swaps, gain, house_near, bed_near, ", ".join(worst.slice(0, 6).map(func(w): return "%s %.0f" % [String(w.job.tipo), float(w.d)]))])

## Dónde se pudre lo fresco (podre=1): cada hora de juego, lo que se pudre en cada pila de carne y de pescado fresco
## (Stocks.rot_rate), sumado por tipo y por la obra de la pila; cada 14 días, a qué distancia queda cada una de la
## leña más cerca, del granero más cerca y del saladero más cerca. Al final, PODRE_DONDE. Solo lee.
func _trace_rot() -> void:
	var h: int = int(clock.day) * 24 + int(clock.hour)
	if h == _rot_hour: return
	_rot_hour = h
	var st = m.stocks
	for i in st.piles.size():
		var pile: Dictionary = st.piles[i]
		if not String(pile.tipo) in ["carne", "pescado_fresco"]: continue
		var o := int(pile.get("obra", -1))
		var where := String(m.sites.get_site(o).get("tipo", "?")) if o >= 0 else "campamento"
		var key := "%s · %s" % [String(pile.tipo), where]
		rot_where[key] = float(rot_where.get(key, 0.0)) + st.rot_rate(i, m.people_sim.air_c) / 24.0
	if int(clock.hour) == 12 and int(clock.day) % 14 == 0:
		for i in st.piles.size():
			var pile: Dictionary = st.piles[i]
			if not String(pile.tipo) in ["carne", "pescado_fresco"] or int(pile.get("obra", -1)) < 0: continue
			var at: Vector3 = pile.uso
			var near := {"leña": INF, "granero": INF, "saladero": INF}
			for j in st.piles.size():
				if String(st.piles[j].tipo) == "leña" and st.piles[j].n > 0: near["leña"] = minf(near["leña"], Vector2(st.piles[j].uso.x - at.x, st.piles[j].uso.z - at.z).length())
			for s in m.sites.sites:
				if String(s.estado) != "lista": continue
				if String(s.tipo) in ["granero", "saladero"]: near[String(s.tipo)] = minf(near[String(s.tipo)], Vector2(s.pos.x - at.x, s.pos.z - at.z).length())
			print("PODRE_LUGAR día %d · %s de %s (%d) · leña a %.0f m · granero a %.0f m · saladero a %.0f m" % [clock.day, String(pile.tipo), String(m.sites.get_site(int(pile.obra)).tipo), int(pile.n), near["leña"], near["granero"], near["saladero"]])
	if int(clock.day) >= days and int(clock.hour) == 23:
		var keys := rot_where.keys()
		keys.sort()
		for k in keys: print("PODRE_DONDE %s · %.0f" % [k, float(rot_where[k])])

## La traza de las casas (casas=<desde>-<hasta>): cada 6 horas de juego, cada casa con sus camas y quién vive (con su
## familia), los que duermen en carpa, y cada mudanza que decide Homes.plan. Solo lee.
func _trace_homes() -> void:
	if not _homes_hooked:
		_homes_hooked = true
		m.people_sim.homes_changed.connect(func(ch: Array) -> void:
			if clock.day < trace_homes.x or clock.day > trace_homes.y: return
			for c in ch:
				var p = m.people.get_person(int(c[0]))
				print("MUDANZA día %d %05.2f · %s (fam %d) · %d → %d" % [clock.day, clock.hour, p.name.get_slice(" ", 0) if p else "?", p.family if p else -1, int(c[1]), int(c[2])]))
	if clock.day < trace_homes.x or clock.day > trace_homes.y: return
	var slot := int(clock.day) * 4 + int(clock.hour / 6.0)
	if slot == _trace_homes_slot: return
	_trace_homes_slot = slot
	var res := {}
	for p in m.people.all():
		if p.home >= 0: res[p.home] = (res.get(p.home, []) as Array) + [p]
	var line := "CASAS día %d %02d h ·" % [clock.day, int(clock.hour)]
	var free := 0
	for s in m.sites.sites:
		if not Sites.is_home(s): continue
		var who: Array = res.get(int(s.id), [])
		free += Sites.beds_of(s) - who.size()
		line += " %d %s %d/%d [%s]" % [int(s.id), String(s.tipo), who.size(), Sites.beds_of(s), ",".join(who.map(func(q): return "%s:f%d" % [q.name.get_slice(" ", 0), q.family]))]
	var tent: Array = m.people.all().filter(func(q): return Homes.home_of(q, m.sites).is_empty())
	print(line)
	print("CARPA día %d %02d h · camas libres %d · %s" % [clock.day, int(clock.hour), free, ", ".join(tent.map(func(q): return "%s:f%d:%s" % [q.name.get_slice(" ", 0), q.family, String(q.current_step().get("que", ""))]))])
	# Por qué no se muda (la misma cuenta que Homes.plan, paso 0 y 1): su lugar, su carpa y hasta dónde llega
	var reach_extra := Homes.reach_for(GameClock.season_of(clock.day))
	for q in tent:
		var a := Homes.anchor(q, m.sites, m.people_sim.camp)
		var tq := Homes.tent_for(q, m.people_sim.tents)
		var reach := Vector2(tq.x - a.x, tq.z - a.z).length() + reach_extra
		var opts: Array = []
		for s in m.sites.sites:
			if not Sites.is_home(s): continue
			var libres := Sites.beds_of(s) - (res.get(int(s.id), []) as Array).size()
			if libres <= 0: continue
			var dd := Sites.door_of(s)
			opts.append("%d: %d libres a %.0f m" % [int(s.id), libres, Vector2(dd.x - a.x, dd.z - a.z).length()])
		print("  ALCANCE %s:f%d · su lugar %s · llega hasta %.0f m (carpa a %.0f + %.0f) · %s" % [q.name.get_slice(" ", 0), q.family, "puesto" if q.job >= 0 else "campamento", reach, reach - reach_extra, reach_extra, "; ".join(opts)])

## La foto del día (fotos=1): la granja y sus campos desde arriba, a mediodía, para ver el año entero.
func _photo() -> void:
	last_photo = clock.day
	var pts: Array = []
	for st in m.sites.sites:
		if m.sites.BUILDINGS[st.tipo].get("granja", false): pts.append(st.pos)
	for id in farm_fields:
		var f: Dictionary = m.fields.get_field(id)
		if not f.is_empty(): pts.append(Vector3(f.pos))
	if pts.is_empty(): return
	var c := Vector3.ZERO
	for p in pts: c += p
	c /= float(pts.size())
	m.camera_rig.yaw = 0.4
	m.camera_rig.focus(Vector3(c.x, t.ground_height(c.x, c.z), c.z), 85.0)
	await process_frame
	await process_frame
	RenderingServer.force_draw(true, 0.0)
	DirAccess.make_dir_recursive_absolute(OUT + "anio/")
	root.get_viewport().get_texture().get_image().save_png(OUT + "anio/dia_%02d.png" % clock.day)

## Las reglas que se vigilan todo el tiempo.
func _watch(delta: float) -> void:
	var game_dt: float = delta   # el delta de este script también viene escalado
	var w: float = t.world_size()
	for p in m.people.all():
		# Helado, con un refugio que calienta, va a calentarse (abrigarse, dormir o la leña a su casa) en
		# poco tiempo; si no, la decisión o el corte fallaron (el invierno del año emulado, 4-dic)
		var frozen: bool = float(p.needs.get("calor", 100.0)) < 15.0 and not p.plan.any(func(x): return String(x.get("k", "")) in ["abrigarse", "dormir", "guardar"]) \
			and m.people_sim.tent_of(p) != Vector3.INF and load("res://src/people/decider.gd").warms_there(m.people_sim.air_c, m.people_sim._home_of(p), {}, p.traits)
		freezing_since[p.id] = (float(freezing_since.get(p.id, 0.0)) + game_dt) if frozen else 0.0
		if float(freezing_since[p.id]) > 15.0:
			_fail("%s lleva %.0f s de juego helado sin ir a calentarse (%s)" % [p.name, freezing_since[p.id], String(p.current_step().get("que", "pensando"))])
			freezing_since[p.id] = -100000.0
		if p.plan.is_empty():
			idle_since[p.id] = idle_since.get(p.id, 0.0) + game_dt
			# Lo lejano piensa cada FAR_EVERY cuadros con todo el tiempo juntado (no lo pierde): a ×30 eso son
			# 8 s de juego sin plan a la vista que se recuperan al pensar (5-dic: Zoila "6 s sin nada que hacer")
			if idle_since[p.id] > 5.0 + float(load("res://src/people/people_sim.gd").FAR_EVERY) * game_dt:
				_fail("%s lleva %.0f s de juego sin nada que hacer" % [p.name, idle_since[p.id]])
				idle_since[p.id] = -1000.0
		else:
			idle_since[p.id] = 0.0
		var home: Dictionary = m.people_sim._home_of(p)
		var st: Dictionary = p.current_step()
		# La despensa y el agua de su casa (lo que tenía al morir: 5.30)
		var guardado := "" if home.is_empty() else ", despensa %d/%d, agua %d/%d" % [m.sites.pantry_total(home), m.sites.food_cap_of(home), m.sites.water_of(home), m.sites.water_cap(String(home.tipo))]
		last_seen[p.id] = "%s, %s, en %s (leña adentro %.1f%s), calor %.0f, siente %.0f°, %.0f° afuera" % [String(st.get("que", "pensando")), "adentro" if p.hidden() else "afuera",
			"su carpa" if home.is_empty() else String(m.sites.BUILDINGS[home.tipo].nombre) + " " + str(home.id), m.sites.firewood_of(home) if not home.is_empty() else 0.0, guardado,
			p.needs.get("calor", 100.0), m.people_sim.felt_of(p), m.people_sim.air_c]
		var pos: Vector3 = p.position
		if pos.x < 0.0 or pos.z < 0.0 or pos.x > w or pos.z > w: _fail("%s salió de la isla" % p.name)

## Lo que marcaría el jugador: las matas de bayas a menos de BERRY_REACH m del campamento que
## ya dieron otra vez y, el primer día, los TREES árboles más cerca.
const BERRY_REACH: float = 160.0
const TREES: int = 12
func _play_harvest(first: bool) -> void:
	var h = m.harvest
	var c := Vector2(t.spawn.x, t.spawn.z)
	var bushes: Array = []
	var trees: Array = []
	for i in h.nodes.size():
		var d := Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(c)
		if h.nodes[i].tipo == "bayas" and d < BERRY_REACH and h.ready(i, clock.day): bushes.append(i)
		elif h.nodes[i].tipo == "arbol" and first: trees.append([d, i])
	trees.sort_custom(func(a, b): return a[0] < b[0])
	var n: int = h.mark(bushes, true)
	if first:
		n += h.mark(trees.slice(0, TREES).map(func(e): return e[1]), true)
		var tree: Vector3 = h.nodes[trees[0][1]].pos
		for k in 40:
			var q: Vector3 = t.spawn.lerp(tree, 0.62 - k * 0.012) + Vector3(sin(k) * 3.0, 0, cos(k) * 3.0)
			if m.build_tool.check(q) == "":
				site = m.build_tool.place_at(q)
				break
		log.append("<!-- día %d: el jugador puso un depósito (obra %d) -->" % [clock.day, site])
	log.append("<!-- día %d: el jugador marcó %d (%d matas listas a menos de %d m) -->" % [clock.day, n, bushes.size(), int(BERRY_REACH)])
	# Como cualquier jugador: si una obra espera troncos y en las pilas no hay, marca árboles cerca
	# del campamento (los 12 del primer día alcanzan justo para las primeras obras; el leñador solo
	# no llega a todo). Sin esto la partida dependía de la suerte del acarreo.
	if not first:
		var short := 0
		for st in m.sites.sites: short += maxi(m.sites.missing(int(st.id), "madera"), 0)
		var have: int = int(m.stocks.free_by_kind().get("madera", 0))
		var marked_trees := 0
		for id in h.marked: if h.nodes[id].tipo == "arbol": marked_trees += 1
		var want := short - have - marked_trees
		if want > 0:
			var near: Array = []
			for i in h.nodes.size():
				if h.nodes[i].tipo == "arbol" and not h.gone.has(i) and not h.marked.has(i):
					near.append([Vector2(h.nodes[i].pos.x, h.nodes[i].pos.z).distance_to(c), i])
			near.sort_custom(func(a, b): return a[0] < b[0])
			var got: int = h.mark(near.slice(0, want + 2).map(func(e): return e[1]), true)
			log.append("<!-- día %d: faltan %d troncos para las obras (hay %d libres): el jugador marcó %d árboles -->" % [clock.day, short, have, got])
	# Paso 9.3: el segundo día pone la choza de la recolectora junto a matas; el tercero, la
	# cabaña del leñador en el borde del bosque (los puestos se llenan solos); el cuarto, la
	# leñera (11a), cerca del campamento
	# (el pescador, cuando ya hay leñador: los 12 troncos de la tala del primer día alcanzan justo
	# para el depósito, la recolectora y el leñador; puesto antes, se los llevaba y no se hacía nada)
	for e in [[2, "recolectora", "bayas", 3], [3, "lenador", "arbol", 8], [4, "lenera", "arbol", 8], [5, "pescador", "pesca", 2]]:   # la leñera tala en su zona (paso 11): junto al bosque, como el leñador
		if clock.day >= int(e[0]) and not jobs_sites.has(e[1]):
			var at := _job_spot(String(e[1]), String(e[2]), int(e[3]))
			if at == Vector3.INF: continue
			var keep: String = m.build_tool.tipo
			m.build_tool.tipo = e[1]
			jobs_sites[e[1]] = m.build_tool.place_at(at)
			m.build_tool.tipo = keep
			# Con 6 adultos y cuatro oficios no alcanza para todos (el automático deja 2 peones): el
			# jugador pone uno en cada uno (fijo), como haría cualquiera
			if int(jobs_sites[e[1]]) >= 0 and e[1] in ["pescador", "lenera"]: m.sites.set_cupo(jobs_sites[e[1]], 1)
			# La choza del pescador, con prioridad (el botón de su ficha): es comida, y lejos los peones la
			# dejaban para el final (el año del 5-dic: puesta el día 5, se terminaba el 18 o el 19)
			if int(jobs_sites[e[1]]) >= 0 and e[1] == "pescador": m.sites.set_priority(jobs_sites[e[1]], 1)
			if e[1] == "pescador":
				for k in ["recolectora", "lenador"]:
					if jobs_sites.has(k) and int(jobs_sites[k]) >= 0: m.sites.set_cupo(jobs_sites[k], 1)
			log.append("<!-- día %d: el jugador puso la %s (obra %d) a %d m del campamento -->" % [clock.day, m.sites.BUILDINGS[e[1]].nombre, jobs_sites[e[1]], roundi(Vector2(at.x - t.spawn.x, at.z - t.spawn.z).length())])

## El jugador lee el aviso de la zona agotada (paso 11) y la lleva al lugar más cerca del edificio
## donde quede de lo suyo, como haría con el botón Mover zona.
func _move_zones() -> void:
	for sd in m.sites.sites:
		var info: Dictionary = m.sites.BUILDINGS[sd.tipo]
		if not info.has("zona") or not info.has("cosecha") or sd.estado != "lista" or int(sd.get("cupo", 0)) <= 0: continue   # la zona del cazador no se agota (12b: su presa es la fauna)
		var zc: Vector3 = sd.get("zona_c", sd.pos)
		if not m.harvest.exhausted(zc, float(info.zona), String(info.cosecha)): continue
		var best := Vector3.INF
		for ring in range(6, int(m.sites.ZONE_MOVE_MAX) + 1, 6):
			for k in 16:
				var q: Vector3 = sd.pos + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * float(ring)
				if m.harvest.left_in(q, float(info.zona) * 0.8, String(info.cosecha), clock.day) >= 4:
					best = q
					break
			if best != Vector3.INF: break
		if best == Vector3.INF:
			log.append("<!-- día %d: la zona de %s se agotó y no queda nada a menos de %d m -->" % [clock.day, m.sites.BUILDINGS[sd.tipo].nombre, int(m.sites.ZONE_MOVE_MAX)])
			continue
		m.sites.set_zone(int(sd.id), best)
		log.append("<!-- día %d %s: la zona de %s se agotó: el jugador la movió %d m -->" % [clock.day, _hhmm(clock.hour), m.sites.BUILDINGS[sd.tipo].nombre, roundi(Vector2(best.x - sd.pos.x, best.z - sd.pos.z).length())])

## La siembra (siembra=1): la granja el día 2 y, terminada, tres campos cerca; el jugador le pasa a la
## granja la gente de la recolectora (las bayas no alcanzan para un invierno).
func _play_farming() -> void:
	_play_autumn()
	if not jobs_sites.has("granja") and clock.day >= 1:
		var at := _job_spot("granja", "", 0)
		if at != Vector3.INF:
			var keep: String = m.build_tool.tipo
			m.build_tool.tipo = "granja"
			jobs_sites["granja"] = m.build_tool.place_at(at)
			m.build_tool.tipo = keep
			if showcase and int(jobs_sites.granja) >= 0: m.sites.set_priority(int(jobs_sites.granja), 1)   # lo primero: cada día sin granja es un día menos de siembra
			log.append("<!-- día %d: el jugador puso la granja (obra %d) a %d m del campamento -->" % [clock.day, jobs_sites.granja, roundi(Vector2(at.x - t.spawn.x, at.z - t.spawn.z).length())])
	if not jobs_sites.has("granja") or int(jobs_sites.granja) < 0: return
	var farm = m.sites.get_site(jobs_sites.granja)
	_play_houses()
	if market: _play_market()
	if farm.is_empty() or farm.estado != "lista" or farm_fields.size() >= (VILLAGE_FIELDS.size() if showcase else 3): return
	m.sites.set_cupo(int(farm.id), 4 if showcase else 3)   # en la de muestra, los cuatro a sembrar: la primavera es corta y lo sembrado es lo que se come el año
	if jobs_sites.has("recolectora") and int(jobs_sites.recolectora) >= 0: m.sites.set_cupo(jobs_sites.recolectora, 0)
	var plans := [["nabo", "habas", "barbecho"], ["habas", "nabo", "barbecho"], ["trigo", "barbecho", "nabo"]]
	if showcase: plans = VILLAGE_FIELDS
	for k in range(farm_fields.size(), plans.size()):
		var q := _field_spot(farm.pos, 7, 7)
		if q == Vector3.INF: break
		var id: int = m.fields.add(q, 0.0, 7, 7)
		m.fields.get_field(id).plan = plans[k]
		farm_fields.append(id)
		log.append("<!-- día %d: el jugador trazó un campo de %s (campo %d) a %d m de la granja -->" % [clock.day, plans[k][0], id, roundi(Vector2(q.x - farm.pos.x, q.z - farm.pos.z).length())])

## El otoño de un jugador que piensa en el invierno (siembra=1): con el trigo sembrado, la granja baja
## a un labrador (la trilla) y la leñera pasa a dos hacheros, que talan en su zona hasta la meta (paso
## 11). El leñador se queda con uno y no se marcan árboles: con 11a el jugador subía el leñador y
## marcaba árboles para partirlos, y así no quedaba ningún peón que llevara los troncos a las obras
## (la choza del pescador quedaba en el 20 % con 24 troncos en la pila del leñador: el año emulado).
func _play_autumn() -> void:
	if GameClock_season(clock.day) < 2: return
	var farm_id: int = int(jobs_sites.get("granja", -1))
	var trigo_sown := true
	for id in farm_fields:
		var f: Dictionary = m.fields.get_field(id)
		if Farming_planned(f) == "trigo" and String(f.stage) != "creciendo": trigo_sown = false
	if farm_id >= 0 and trigo_sown: m.sites.set_cupo(farm_id, 1)
	if jobs_sites.has("lenera") and int(jobs_sites.lenera) >= 0 and int(m.sites.get_site(jobs_sites.lenera).get("cupo", 0)) < 2:
		m.sites.set_cupo(jobs_sites.lenera, 2)
		log.append("<!-- día %d: otoño: la leñera pasa a dos hacheros (leña %d de %d) -->" % [clock.day, int(m.sites.firewood_total(m.stocks)), m.sites.suggested_firewood(m.sites.homes_count())])

## Sin tipos del juego (regla 8): la estación de un día y lo que toca sembrar en un campo.
static func GameClock_season(d: int) -> int:
	return int(load("res://src/core/clock.gd").season_of(d))
static func Farming_planned(f: Dictionary) -> String:
	return String(load("res://src/work/farming.gd").planned(f))

## Las chozas para el invierno (siembra=1): dos, en verano, cerca del campamento (8 camas para los 8).
func _play_houses() -> void:
	if clock.day < 8: return
	while houses.size() < 2:
		if village and clock.day >= village_from:   # en la aldea, sobre la calle (un lote), mirándola
			var hid := _place_on_lot("choza", false)
			if hid < 0: break
			houses.append(hid)
			log.append("<!-- día %d: el jugador puso una choza en un lote de la calle (obra %d) -->" % [clock.day, hid])
			continue
		var at := _job_spot("choza", "", 0)
		if at == Vector3.INF: break
		var keep: String = m.build_tool.tipo
		m.build_tool.tipo = "choza"
		var id: int = m.build_tool.place_at(at)
		m.build_tool.tipo = keep
		if id < 0: break
		houses.append(id)
		log.append("<!-- día %d: el jugador puso una choza para el invierno (obra %d) -->" % [clock.day, id])

## La cabaña del cazador (caza=1, 12b): el día 3, del lado del campamento del manchón de ciervos más cerca,
## a 35-55 m de él (su zona lo alcanza), donde no haya árboles encima; con un cazador.
func _play_hunt() -> void:
	if lodge >= 0 or clock.day < 3 or not "wildlife" in m or m.wildlife == null: return
	var best := INF
	var c := Vector3.INF
	for pl in m.wildlife.places:
		if pl.especie != "ciervo": continue
		var d: float = Vector2(pl.centro.x - t.spawn.x, pl.centro.z - t.spawn.z).length()
		if d < best:
			best = d
			c = pl.centro
	if c == Vector3.INF: return
	var dir := Vector3(t.spawn.x - c.x, 0, t.spawn.z - c.z).normalized()
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = "cazador"
	var why := {}
	for r in range(28, 70, 3):
		for k in 15:
			var q: Vector3 = c + dir.rotated(Vector3.UP, (k - 7) * 0.13) * float(r)
			if lodge >= 0: break
			var w: String = m.build_tool.check(q)
			if w == "" and not m.harvest.ids_in(q, 4.0, "arbol", clock.day).is_empty(): w = "árboles encima"
			if w == "": lodge = m.build_tool.place_at(q)
			else: why[w] = int(why.get(w, 0)) + 1
	if lodge < 0 and clock.day == 3 and not bool(get_meta("caza_dijo", false)):
		set_meta("caza_dijo", true)
		log.append("<!-- día %d: no hubo lugar para la cabaña del cazador: %s -->" % [clock.day, str(why)])
	m.build_tool.tipo = keep
	if lodge >= 0:
		m.sites.set_cupo(lodge, 1)
		log.append("<!-- día %d: el jugador puso la cabaña del cazador a %.0f m del manchón de ciervos más cerca (obra %d) -->" % [clock.day, Vector2(m.sites.get_site(lodge).pos.x - c.x, m.sites.get_site(lodge).pos.z - c.z).length(), lodge])

## El mercado (mercado=1; desde el 7-dic, por área como Manor Lords, 5.51): con las dos chozas terminadas, uno chico
## (15 × 11 m: dos o tres puestos; uno de 20 × 11 daba ocho, y ocho mercaderes con ocho personas crecía menos) entre ellas. `stall` guarda el área; sus puestos nacen al terminarla.
func _play_market() -> void:
	if merchants and not merchants_set and stall >= 0 and bool(m.sites.get_site(stall).get("abierto", false)):
		merchants_set = true   # en la aldea los pone el reparto de cada mañana (_staff_village); acá, fuera de ella
		if not village: for x in m.sites.stalls_of_market(stall): m.sites.set_cupo(int(x.id), 1)
		log.append("<!-- día %d: el jugador pone un mercader en cada puesto del mercado (%d) -->" % [clock.day, m.sites.stalls_of_market(stall).size()])
	if stall >= 0 or houses.size() < 2: return
	for h in houses:
		if String(m.sites.get_site(h).get("estado", "")) != "lista": return
	var a: Vector3 = m.sites.get_site(houses[0]).pos
	var b: Vector3 = m.sites.get_site(houses[1]).pos
	var mid := (a + b) * 0.5
	var shape: Array = [Vector3(-7.5, 0, -5.5), Vector3(7.5, 0, -5.5), Vector3(7.5, 0, 5.5), Vector3(-7.5, 0, 5.5)]   # 15 × 11: dos o tres puestos, como al empezar en Manor Lords
	# Como un jugador (5.51): en el medio de las casas y los lotes de la calle (sin rango, lo que cuesta es lo que camina el
	# mercader). Hasta 65 m: fuera de la calle planeada, con las chozas en los lotes, a veces no hay lugar más cerca (la 1234).
	var targets: Array = m.sites.sites.filter(func(x): return Sites.is_home(x)).map(func(x): return Sites.door_of(x))
	for l in lots: if not bool(l.usado): targets.append(l.en + l.n * 4.0)   # donde irá la puerta de la casa del lote (los usados ya están en las casas)
	var best: Array = []
	var best_d := INF
	for ring in range(8, 68, 3):
		for k in 16:
			var c: Vector3 = mid + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * float(ring)
			var yaw := float(k % 4) * PI * 0.25
			var poly: Array = shape.map(func(q): return c + Basis(Vector3.UP, yaw) * (q as Vector3))
			var d := Marketplace.mean_dist(poly, targets)
			if d >= best_d - 0.5: continue   # a igualdad, el de más adentro (el primero que se probó)
			if m.market_tool.check(poly) != "" or _on_planned_street(poly): continue
			best = poly
			best_d = d
	if not best.is_empty(): stall = m.market_tool.place(best)
	if stall >= 0: log.append("<!-- día %d: el jugador trazó un mercado de %d puestos entre las chozas (obra %d): las casas y los lotes, a %.0f m en promedio -->" % [clock.day, int(m.sites.get_site(stall).get("puestos_n", 0)), stall, best_d])

## ¿El área del mercado tapa la calle que el jugador ya planeó (la principal o un ramal, con STREET_CLEAR de margen)? Un
## jugador no pone el mercado sobre su propia calle: en la 4242 la tapó del día 22 al final y las chozas quedaron sueltas.
const STREET_CLEAR: float = 4.0
func _on_planned_street(poly: Array) -> bool:
	if street.is_empty() or street.has("nada"): return false
	var segs: Array = [[street.a, street.a + street.dir * STREET_LEN]]
	for side in [1.0, -1.0]: segs.append([street.c, street.c + street.perp * side * BRANCH_LEN])
	for sg in segs:
		var a: Vector3 = sg[0]
		var b: Vector3 = sg[1]
		var n := maxi(int(ceil(a.distance_to(b) / 1.5)), 1)
		for i in n + 1:
			var p: Vector3 = a.lerp(b, float(i) / float(n))
			if Marketplace.inside(poly, p): return true
			var q := Vector2(p.x, p.z)
			for j in poly.size():
				var e0: Vector3 = poly[j]
				var e1: Vector3 = poly[(j + 1) % poly.size()]
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(e0.x, e0.z), Vector2(e1.x, e1.z))) < STREET_CLEAR: return true
	return false

## Los caminos (caminos=1, 13d), como un jugador de Manor Lords: con las obras terminadas (la primera
## medición, trazándolos desde el día 2 y con prioridad, le sacaba los peones a las obras cuando más
## hacían falta: el año salía con menos comida), a la puerta de cada obra que puso (de la más cerca a la
## más lejos, dos por día), saliendo del borde del campamento o del camino más cerca (así arma una red,
## con sus cruces), y solo si no da un rodeo (un camino más largo que ir derecho no lo usa nadie).
## Desde el día 10, con piedra de sobra, manda a grava el camino de la granja (o del depósito), que es
## por donde más se camina. La gente decide sola si le conviene ir por ellos (13b).
func _play_roads() -> void:
	if clock.day < 2: return
	var obras := 0
	for x in m.sites.sites:
		if String(x.estado) == "obra": obras += 1
	var late: bool = village and clock.day >= village_from + STREETS_AFTER   # la aldea siempre tiene alguna obra: las calles, con pocas en marcha y sin prioridad
	if late and (obras <= 2 or clock.day >= village_from + STREETS_AFTER + 6): _trace_streets()
	if obras > (1 if late else 0): return
	var ids: Array = [site] + jobs_sites.values() + houses + wells + special
	if lodge >= 0: ids.append(lodge)
	if stall >= 0: ids.append(stall)
	var todo: Array = []
	for id in ids:
		if int(id) < 0 or road_to.has(int(id)) or clock.day - int(road_tried.get(int(id), -99)) < 4: continue
		var s: Dictionary = m.sites.get_site(int(id))
		if s.is_empty(): continue
		todo.append([Vector2(s.pos.x - t.spawn.x, s.pos.z - t.spawn.z).length(), int(id)])
	todo.sort_custom(func(a, b): return a[0] < b[0])
	var drawn := 0
	for e in todo:
		if drawn >= 2: break
		var s: Dictionary = m.sites.get_site(int(e[1]))
		var why := {}
		var rid := _draw_road_to(m.sites.door_of(s), Basis(Vector3.UP, float(s.get("yaw", 0.0))) * Vector3(0, 0, 1), why)
		if rid >= 0: road_to[int(e[1])] = rid
		elif why.has("pegada al campamento"): road_to[int(e[1])] = -1   # no hace falta nunca (el revisor: se volvía a probar cada 4 días)
		else: road_tried[int(e[1])] = clock.day
		if rid < 0:
			log.append("<!-- día %d: no hubo por dónde trazar un camino a la %s (obra %d): %s -->" % [clock.day, m.sites.BUILDINGS[s.tipo].nombre, int(e[1]), str(why)])
			continue
		drawn += 1
		log.append("<!-- día %d: el jugador trazó un camino de %d m a la %s (obra %d) -->" % [clock.day, roundi(m.roads.length_of(m.roads.get_road(rid).puntos)), m.sites.BUILDINGS[s.tipo].nombre, int(e[1])])
	if clock.day < 10: return
	for key in ["granja", "deposito"]:
		var oid: int = int(jobs_sites.get("granja", -1)) if key == "granja" else site
		var rid: int = int(road_to.get(oid, -1))
		if rid < 0 or rid in upgraded: continue
		var r: Dictionary = m.roads.get_road(rid)
		if r.is_empty() or m.roads.can_upgrade(r) != 1: continue
		var need := 0
		for tr in r.tramos: need += m.roads.stone_for(1, float(tr.b) - float(tr.a))
		var spare := _stone_spare()
		if spare < need + 6: continue
		m.roads.upgrade(rid)
		upgraded.append(rid)
		log.append("<!-- día %d: con %d piedras de sobra, el jugador mandó a grava el camino de la %s (%d piedras) -->" % [clock.day, spare, "granja" if key == "granja" else "depósito", need])
		break

## La piedra de las pilas que no esperan las obras (Decider.road_stone_free, sin tipos del juego: regla 8).
func _stone_spare() -> int:
	var n: int = int(m.stocks.free_all().get("piedra", 0))
	for st in m.sites.sites:
		if String(st.estado) == "obra": n -= maxi(m.sites.missing(int(st.id), "piedra"), 0)
	return maxi(n, 0)

## Traza un camino hasta `door`: desde el borde del campamento hacia ella o desde el camino que pase más
## cerca; llega de frente a la puerta (`out`: hacia dónde mira; si no, pasaba por encima del edificio) y
## antes dobla hacia un lado o el otro si hace falta esquivar; el más corto que se pueda. Devuelve su id
## o -1 (y en `why`, por qué no se pudo).
func _draw_road_to(door: Vector3, out: Vector3, why: Dictionary) -> int:
	var tool = m.road_tool
	var dir := Vector3(door.x - t.spawn.x, 0, door.z - t.spawn.z)
	if dir.length() < 12.0:   # pegada al campamento: no hace falta
		why["pegada al campamento"] = 1
		return -1
	dir = dir.normalized()
	var starts: Array = []
	for r in [10.0, 14.0, 18.0, 22.0, 26.0, 30.0]: starts.append(t.spawn + dir * r)
	for o in m.roads.roads:   # del camino que pase más cerca (un ramal: la red)
		var near: Dictionary = m.roads.nearest_on(o.puntos, door)
		if float(near.d) > 6.0: starts.push_front(near.pos)
	var best: Array = []
	var best_len := INF
	for a in starts:
		var sa: Dictionary = tool.snap_at(a)
		var branch := String(sa.tipo) in ["nodo", "medio"]   # sale de un camino: un ramal (vale aunque sea un tercio más largo: la red)
		var sb: Dictionary = tool.snap_at(door)
		var a2: Vector3 = sa.pos
		var b2: Vector3 = sb.pos
		var front := b2 + out * 7.0   # el último tramo, derecho desde la puerta
		var side := Vector3(front.z - a2.z, 0, a2.x - front.x).normalized()
		var perp := out.cross(Vector3.UP).normalized()
		var tries: Array = [[a2, front, b2]]
		for bend in [8.0, -8.0, 16.0, -16.0]: tries.append([a2, (a2 + front) * 0.5 + side * bend, front, b2])
		for k in [1.0, -1.0]:   # rodeando el edificio por un costado: si la puerta mira para el otro lado, sin dar la vuelta en U frente a ella
			tries.append([a2, front + perp * k * 10.0 + out * 4.0, front, b2])
			tries.append([a2, b2 + perp * k * 12.0 - out * 2.0, front + perp * k * 7.0 + out * 2.0, front, b2])
		var walk := _nav_ctrl(a2, front + out * 3.0)   # por donde camina la gente: esquiva obras, campos y agua
		if not walk.is_empty(): tries.append(walk + [front, b2])
		for ctrl in tries:
			var ends: Array = [sa if String(sa.tipo) != "" else {}, sb if String(sb.tipo) != "" else {}]
			var path: PackedVector3Array = m.roads.curve(ctrl)
			if path.size() < 2: continue
			var raw: float = m.roads.length_of(path)
			if raw > Vector2(b2.x - a2.x, b2.z - a2.z).length() * 1.25 + 4.0:   # un rodeo: por ahí nadie gana tiempo
				why["da un rodeo"] = int(why.get("da un rodeo", 0)) + 1
				continue
			var l: float = raw * (0.75 if branch else 1.0)
			if l >= best_len: continue
			var w: String = tool.check(path, ends)
			if w != "":
				why[w] = int(why.get(w, 0)) + 1
				continue
			best = [ctrl, ends]
			best_len = l
	if best.is_empty(): return -1
	return int(tool.place(best[0], best[1]))

## Los puntos de la ruta de la navegación de `a` a `b`, uno cada 9 m (la curva del camino los suaviza).
func _nav_ctrl(a: Vector3, b: Vector3) -> Array:
	if not "nav" in m or m.nav == null: return []
	var path: PackedVector3Array = m.nav.find_path(Vector3(a.x, t.ground_height(a.x, a.z), a.z), Vector3(b.x, t.ground_height(b.x, b.z), b.z))
	if path.size() < 2: return []
	var out: Array = [a]
	var acc := 0.0
	for i in range(1, path.size()):
		acc += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
		if acc >= 9.0:
			out.append(path[i])
			acc = 0.0
	if Vector2(out[-1].x - b.x, out[-1].z - b.z).length() > 3.0: out.append(b)
	return out

## Un lugar para un campo de `w` × `h` celdas cerca de `near` (Fields.check, como la herramienta de trazar).
func _field_spot(near: Vector3, w: int, h: int) -> Vector3:
	var ground := func(p: Vector3) -> String:
		if t.is_water(p.x, p.z) or t.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
		if t.slope_deg(p.x, p.z) > 10.0: return "mucha pendiente"
		return ""
	var blockers: Array = [[t.spawn, 16.0, "el campamento"]]
	for lot in lots: blockers.append([lot.en + lot.n * 5.0, 7.5, "un lote de la calle"])   # la aldea (aldea=1): los campos, fuera de la calle
	for s in m.sites.sites: blockers.append([s.pos, float(m.sites.BUILDINGS[s.tipo].radio) + 1.5, "una obra"])
	for i in m.harvest.nodes.size():
		if m.harvest.gone.has(i) or m.harvest.nodes[i].tipo == "pesca": continue
		var hp: Vector3 = m.harvest.nodes[i].pos
		if Vector2(hp.x - near.x, hp.z - near.z).length() < 70.0: blockers.append([hp, float(m.harvest.nodes[i].get("r", 0.5)) + 0.5, "algo"])
	for ring in range(16, 45, 2):   # hasta donde llega la granja (su área, 45 m: más lejos nadie lo trabaja; el 6-dic, dos de cuatro campos quedaron afuera)
		for k in 24:
			var q := near + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
			if m.fields.check(q, 0.0, w, h, ground, blockers) == "": return q
	return Vector3.INF

## Los lugares de pesca EN EL MAR a menos de `r` m de `q` (el lago se hiela en invierno: el que sabe eso pone
## al pescador en la costa, la única comida que se saca todo el año; 5-dic).
func _sea_spots(q: Vector3, r: float) -> int:
	var n := 0
	for i in m.harvest.nodes.size():
		var nd: Dictionary = m.harvest.nodes[i]
		if String(nd.tipo) == "pesca" and String(nd.get("agua", "mar")) == "mar" and Vector2(nd.pos.x - q.x, nd.pos.z - q.z).length() <= r: n += 1
	return n

var sea_ok := true   ## el pescador va al mar si hay costa a menos de 160 m; si no, al lago (lo que haya)

## Un lugar para un edificio de oficio con al menos `need` cosas de `what` en su zona, lo más
## cerca del campamento.
## `center`: desde dónde se busca (Vector3.INF: el campamento; la leñera nueva, junto a la casa peor servida).
func _job_spot(tipo: String, what: String, need: int, far: int = 160, center: Vector3 = Vector3.INF) -> Vector3:
	var zona: float = float(m.sites.BUILDINGS[tipo].get("zona", 0.0))
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = tipo
	var out := Vector3.INF
	for ring in range(10, far, 3):   # hasta 160 m: la costa para el pescador puede estar lejos (la aldea, con su casa al lado, hasta más)
		for k in 32:
			var q: Vector3 = (t.spawn if center == Vector3.INF else center) + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * float(ring)
			if m.build_tool.check(q) == "" and not _on_village(q, float(m.sites.BUILDINGS[tipo].radio) + 5.0) and (need <= 0 or (_sea_spots(q, zona * 0.8) if what == "pesca" and sea_ok else m.harvest.left_in(q, zona * 0.8, what, clock.day)) >= need):
				out = q
				break
		if out != Vector3.INF: break
	m.build_tool.tipo = keep
	if out == Vector3.INF and what == "pesca" and sea_ok:   # sin costa cerca: al lago
		sea_ok = false
		out = _job_spot(tipo, what, need, far, center)
		sea_ok = true
	return out

## Lo que guardan las casas con gente al cambiar el día (6-dic, la revisión: para ver si llenan de más en el otoño
## y gastan en el invierno). Solo lee.
func _print_homes() -> void:
	var n := 0
	var food := 0
	var food_cap := 0
	var water := 0
	var water_cap := 0
	var no_food := 0
	var no_water := 0
	var wood_d := 0.0   # de cada casa a la leña libre más cerca (5.35: el almacén la trae cerca)
	var wood_n := 0
	for sd in m.sites.sites:
		if not Sites.is_home(sd) or String(sd.estado) != "lista" or not m.sites.lived(int(sd.id)): continue
		n += 1
		var f: int = Sites.pantry_total(sd)
		var w: int = Sites.water_of(sd)
		food += f
		water += w
		food_cap += Sites.food_cap_of(sd)
		water_cap += Sites.water_cap(String(sd.tipo))
		var wp: int = m.stocks.pile_of("leña", Sites.door_of(sd))
		if wp >= 0:
			wood_d += Vector2(m.stocks.piles[wp].uso.x - Sites.door_of(sd).x, m.stocks.piles[wp].uso.z - Sites.door_of(sd).z).length()
			wood_n += 1
		if f <= 0: no_food += 1
		if w <= 0: no_water += 1
	if n == 0: return
	print("CASAS día %d (estación %d): %d casas · despensa %.1f (de %.0f) · agua %.1f (de %.0f) · sin comida %d · sin agua %d · retoños plantados %d · leña más cerca %s" % [last_day, GameClock_season(last_day), n, float(food) / n, float(food_cap) / n, float(water) / n, float(water_cap) / n, no_food, no_water, int(m.people_sim.stats.get("plantados", 0)), ("%.0f m" % (wood_d / wood_n)) if wood_n > 0 else "sin leña"])

func _write_day() -> void:
	var s: Dictionary = m.people_sim.stats
	var doing := {}
	for p in m.people.all():
		var what: String = p.plan[p.step].que if p.step < p.plan.size() else "pensando"
		doing[what] = doing.get(what, 0) + 1
	var parts := PackedStringArray()
	for k in doing: parts.append("%s %d" % [k, doing[k]])
	var secs := (Time.get_ticks_msec() - day_t0) / 1000.0
	var avg := [0.0, 0.0, 0.0, 0.0]
	for p in m.people.all():
		avg[0] += p.needs.get("saciedad", 100.0)
		avg[1] += p.needs.get("hidratacion", 100.0)
		avg[2] += p.needs.get("descanso", 100.0)
		avg[3] += p.needs.get("calor", 100.0)
	var n := maxi(m.people.count(), 1)
	var carried := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): carried += p.carry_n
	var food: int = m.stocks.total()
	if food + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + carried != start_food + m.stocks.produced_food(): _fail("las raciones no cuadran: %d + %d en las despensas + %d comidas + %d podridas + %d en la mano ≠ %d + %d cosechadas" % [food, m.sites.stored_food(), m.stocks.eaten_total(), m.stocks.spoiled_total(), carried, start_food, m.stocks.produced_food()])
	if food == 0 and empty_day < 0: empty_day = last_day
	# Troncos y leña (11a): pilas + manos + lo partido + lo entregado a las obras = lo talado;
	# pilas + manos + lo guardado en las casas + lo quemado = lo partido
	var hands := {"madera": 0, "leña": 0, "carbon": 0}
	for p in m.people.all():
		if hands.has(p.carry): hands[p.carry] += p.carry_n
	var delivered := 0
	var homes := 0.0
	var mounds := 0.0       ## la leña apilada en las carboneras (7-dic)
	var homes_coal := 0.0   ## y el carbón guardado en las casas y el puesto
	for sd in m.sites.sites:
		delivered += int(sd.llego.get("madera", 0)) + (int(sd.mejora.llego.get("madera", 0)) if sd.has("mejora") else 0)
		homes += float(sd.get("lena", 0.0))
		homes_coal += float(sd.get("carbon", 0.0))
		mounds += float(sd.get("carga", 0)) if String(sd.tipo) == "carbonera" else 0.0
	var wood_now: int = m.stocks.amount("madera") + hands.madera + int(m.stocks.used.get("madera", 0)) + delivered
	if wood_now != int(m.stocks.produced.get("madera", 0)): _fail("los troncos no cuadran: %d contra %d talados" % [wood_now, int(m.stocks.produced.get("madera", 0))])
	# La piedra (13c): pilas + manos + lo entregado a las obras + lo que espera en los caminos + lo puesto en ellos = lo de al llegar + lo picado
	var stone_hands := 0
	for p in m.people.all(): if p.carry == "piedra": stone_hands += p.carry_n
	var stone_sites := 0
	for sd in m.sites.sites: stone_sites += int(sd.llego.get("piedra", 0)) + (int(sd.mejora.llego.get("piedra", 0)) if sd.has("mejora") else 0)
	var stone_now: int = m.stocks.amount("piedra") + stone_hands + stone_sites + m.roads.stone_waiting() + m.roads.spent + int(m.stocks.used.get("piedra", 0))
	if stone_now != start_stone + int(m.stocks.produced.get("piedra", 0)): _fail("la piedra no cuadra: %d (pilas %d, manos %d, obras %d, caminos %d esperando y %d puestas) contra %d al llegar + %d picadas" % [stone_now, m.stocks.amount("piedra"), stone_hands, stone_sites, m.roads.stone_waiting(), m.roads.spent, start_stone, int(m.stocks.produced.get("piedra", 0))])
	if not m.roads.roads.is_empty():   # los caminos (13d): cuántos, cuánto hecho y cuántos viajes fueron por ellos
		var done := 0
		var total := 0
		var gravel := 0
		for r in m.roads.roads:
			for tr in r.tramos:
				total += 1
				if int(tr.nivel) >= 0: done += 1
				if int(tr.nivel) >= 1: gravel += 1
		log.append("<!-- día %d: caminos %d, tramos hechos %d de %d (de grava %d), viajes por camino %d (ahorraron %.0f s; descartados al ver el rodeo %d), piedra puesta %d -->" % [last_day, m.roads.roads.size(), done, total, gravel, int(s.get("por_camino", 0)), float(s.get("ahorro_camino_s", 0.0)), int(s.get("camino_descartado", 0)), m.roads.spent])
	# La leña: pilas + manos + casas + quemada + apilada en las carboneras + la que ya se hizo carbón (7-dic)
	var fire_now: float = float(m.stocks.amount("leña") + hands["leña"]) + homes + m.sites.burned + mounds + float(m.stocks.used.get("leña", 0))
	if absf(fire_now - float(m.stocks.produced.get("leña", 0))) > 0.01: _fail("la leña no cuadra: %.2f contra %d partidos" % [fire_now, int(m.stocks.produced.get("leña", 0))])
	var coal_now: float = float(m.stocks.amount("carbon") + int(hands.get("carbon", 0))) + homes_coal + m.sites.burned_charcoal + float(m.stocks.used.get("carbon", 0)) + float(m.stocks.spoiled_items.get("carbon", 0))   # el carbón: lo hecho = pilas + manos + casas + quemado + lo guardado en el horno de metales + lo arruinado a la intemperie (10-dic)
	if absf(coal_now - float(m.stocks.produced.get("carbon", 0))) > 0.01: _fail("el carbón no cuadra: %.2f contra %d hechos" % [coal_now, int(m.stocks.produced.get("carbon", 0))])
	log.append("| %d (%.0f°) | %d | %s | %d | %d | %d | %d / %d | %.0f / %.0f / %.0f / %.0f | %d | %d (%.2f) | %d | %d de %d | %.0f | %.1f | %s |" % [last_day, m.people_sim.air_c, m.people.count(), ", ".join(parts),
		food, s.meals - prev_stats.get("meals", 0), s.drinks - prev_stats.get("drinks", 0), m.stocks.produced.get("bayas", 0), m.stocks.produced.get("madera", 0), avg[0] / n, avg[1] / n, avg[2] / n, avg[3] / n, s.decisions, s.paths,
		s.path_us / 1000.0 / maxf(s.paths, 1), s.unreachable, s.wet, s.samples, day_frames / maxf(secs, 0.001), 370.0 / maxf(secs, 0.001), _firewood_cell(homes)])
	var moods: Array = m.people.all().map(func(p): return p.mood_avg).filter(func(v): return v >= 0.0)
	if not moods.is_empty():   # el ánimo de días (11.5·6): para calibrar las bandas con datos
		var mood_sum := 0.0
		for v in moods: mood_sum += float(v)
		log.append("<!-- día %d: ánimo de días prom. %.0f, mín. %.0f -->" % [last_day, mood_sum / moods.size(), moods.min()])
	if "wildlife" in m and m.wildlife != null:   # la fauna (12a): cuántos hay y cuántas veces se asustaron
		var per: PackedStringArray = []
		for pl in m.wildlife.places: per.append("%d/%d" % [m.wildlife.count(int(pl.i)), int(pl.tope)])
		var ws: Dictionary = m.wildlife_run.stats
		var ps: Dictionary = m.people_sim.stats
		log.append("<!-- día %d: fauna %d (%s) · alertas %d, huidas %d · lobos: ataques %d, mordidas %d, muertos %d · caídos %d, rematados %d, rescatados %d · cazados %d · caminos que rodean una zona %d, sin rodeo posible %d -->" % [last_day, m.wildlife.animals.size(), ", ".join(per), int(ws.alertas), int(ws.huidas),
			int(ws.ataques), int(ws.mordidas), int(ws.lobos_muertos), int(ps.get("caidos", 0)), int(ps.get("rematados", 0)), int(ps.get("rescatados", 0)), int(ps.get("cazados", 0)), int(ps.get("rodeos", 0)), int(ps.get("sin_rodeo", 0))])
		for a in m.wildlife.animals.values():
			if t.is_water(a.pos.x, a.pos.z): _fail("un %s en el agua" % a.especie)
	# La salud (12f): de dónde salió cada trago y cuántas horas de gente con frío (adentro y afuera), por día
	var hp: PackedStringArray = []
	for k in ["tragos_pozo", "tragos_lago", "tragos_casa_pozo", "tragos_casa_lago"]: hp.append("%s %d" % [k.trim_prefix("tragos_"), int(s.get(k, 0)) - int(prev_stats.get(k, 0))])
	var cold_in := float(s.get("horas_frio_adentro", 0.0)) - float(prev_stats.get("horas_frio_adentro", 0.0))
	var cold_out := float(s.get("horas_frio_afuera", 0.0)) - float(prev_stats.get("horas_frio_afuera", 0.0))
	print("SALUD día %d (%.0f°): tragos %s · horas con frío adentro %.1f, afuera %.1f · gente %d" % [last_day, m.people_sim.air_c, ", ".join(hp), cold_in, cold_out, m.people.count()])
	log.append("<!-- día %d: tragos %s · horas con frío adentro %.1f, afuera %.1f -->" % [last_day, ", ".join(hp), cold_in, cold_out])
	prev_stats = {"meals": s.meals, "drinks": s.drinks}
	for k in ["tragos_pozo", "tragos_lago", "tragos_casa_pozo", "tragos_casa_lago", "horas_frio_adentro", "horas_frio_afuera"]: prev_stats[k] = s.get(k, 0)
	if s.wet > 0: _fail("%d muestras de gente en el agua" % s.wet)
	if s.unreachable > 0: _fail("%d caminos no llegaron" % s.unreachable)
	print("DÍA %d · %s" % [last_day, ", ".join(parts)])
	_print_homes()
	if village: _village_day()
	day_t0 = Time.get_ticks_msec()
	day_frames = 0

## La leña del día (paso 11): en las pilas, adentro de las casas, la quemada, para cuántos días de
## invierno alcanza (lo que dice la barra de arriba) y cuántos duermen sin casa.
func _firewood_cell(homes: float) -> String:
	var n_homes: int = m.sites.homes_count()
	var have: float = m.sites.firewood_total(m.stocks)
	var homeless := 0
	for p in m.people.all():
		if m.people_sim._home_of(p).is_empty(): homeless += 1
	return "%d / %.1f / %.1f · %s · %d" % [m.stocks.amount("leña"), homes, m.sites.burned, "%.0f" % m.sites.winter_days(have, n_homes) if n_homes > 0 else "-", homeless]

func _finish() -> void:
	for tipo in keeper_hours:   # la gente del almacén y el granero (5.35)
		var kh: Dictionary = keeper_hours[tipo]
		print("ALMACENEROS %s: %d horas trayendo, %d esperando, %d en otra cosa · esperan por: %s" % [tipo, int(kh.trabaja), int(kh.espera), int(kh.get("otra cosa", 0)), str(kh.motivos)])
	var auto := FileAccess.file_exists("user://salmar/sondas/auto.json")
	if not auto: _fail("no hubo autoguardado al cambiar el día")
	log.append("\n**%d días en %.0f s reales.** Autoguardado: %s.\n" % [days, (Time.get_ticks_msec() - real_t0) / 1000.0, "sí" if auto else "NO"])
	log.append("## Lo salvado del naufragio\n%d raciones al llegar; %s.\n" % [start_food, "se acabaron el día %d" % empty_day if empty_day > 0 else "quedan %d" % m.stocks.total()])
	var sd = m.sites.get_site(site)
	log.append("## El depósito\n%s\n" % ("no se pudo poner" if sd.is_empty() else "%s (%.0f %%), %d troncos guardados en él" % [sd.estado, m.sites.progress(site) * 100.0,
		m.stocks.piles.filter(func(p): return int(p.get("obra", -1)) == site and p.tipo == "madera").reduce(func(a, p): return a + int(p.n), 0)]))
	if sd.is_empty() or sd.estado != "lista": _fail("el depósito no se terminó")
	# Los oficios (paso 9.3): las obras terminadas, quién trabaja y lo que juntaron en su pila
	var lines: PackedStringArray = []
	for tipo in jobs_sites:
		var js = m.sites.get_site(jobs_sites[tipo])
		if js.is_empty(): continue
		var who: Array = m.people.all().filter(func(p): return p.job == js.id).map(func(p): return p.name.get_slice(" ", 0))
		var got: int = m.stocks.piles.filter(func(pl): return int(pl.get("obra", -1)) == js.id).reduce(func(a, pl): return a + int(pl.n), 0)
		var parked := int(js.get("cupo", 0)) <= 0   # el jugador la dejó en cero a propósito (la recolectora al abrir la granja, el que sacó para construir)
		lines.append("- %s: %s (%.0f %%), trabajan %s, en su pila %d%s" % [m.sites.BUILDINGS[tipo].nombre, js.estado, m.sites.progress(js.id) * 100.0, ", ".join(who) if not who.is_empty() else "nadie", got, " (el jugador la dejó sin puestos)" if parked else ""])
		if days >= 5 and js.estado != "lista": _fail("la %s no se terminó" % m.sites.BUILDINGS[tipo].nombre)
		if days >= 5 and js.estado == "lista" and who.is_empty() and not parked and not village: _fail("la %s no tiene a nadie" % m.sites.BUILDINGS[tipo].nombre)
	log.append("## Los oficios\n" + ("ninguno" if lines.is_empty() else "\n".join(lines)) + "\n")
	if farming:   # la siembra: cómo le fue a cada campo y qué quedó para el invierno
		var fl: PackedStringArray = []
		for id in farm_fields:
			var f: Dictionary = m.fields.get_field(id)
			var so: Dictionary = m.fields.soil_of(f, m.people_sim.soil_ceiling)
			fl.append("- campo %d (%s): %s, año de la rotación %d, historia %s · suelo %.2f (techo %.2f) · salud %.2f" % [id, " → ".join(f.plan), f.stage, int(f.slot), str(f.history), float(so.valor), float(so.techo), float(f.health)])
		var st: Dictionary = m.people_sim.stats
		log.append("## La siembra\n%s\nArado %d celdas, sembrado %d, cosechado %d (%d en total), trilla %d gavillas · semillas %s · en las pilas de la granja: %s\n" % ["\n".join(fl) if not fl.is_empty() else "no se trazó ningún campo",
			int(st.get("field_arar", 0)), int(st.get("field_sembrar", 0)), int(st.get("field_cosechar", 0)), int(st.get("harvested_field", 0)), int(st.get("threshed", 0)), str(m.stocks.seeds),
			str(m.stocks.piles.filter(func(pl): return jobs_sites.has("granja") and int(pl.get("obra", -1)) == int(jobs_sites.granja)).map(func(pl): return "%s %d" % [pl.tipo, int(pl.n)]))])
		if farm_fields.is_empty(): _fail("no se trazó ningún campo")
		log.append("Chozas para el invierno: %s\n" % (", ".join(houses.map(func(h): return "%s (%.0f %%)" % [m.sites.get_site(h).get("estado", "?"), m.sites.progress(h) * 100.0])) if not houses.is_empty() else "ninguna"))
	log.append("## Los mandados de las casas (10·4d)\nMandados de la gente para su casa (despensa, leña, agua): %d · repartos del mercader: %d%s\n" % [int(m.people_sim.stats.get("errands", 0)), int(m.people_sim.stats.get("deliveries", 0)), (" · con puesto de mercado (obra %d)" % stall) if stall >= 0 else " · sin puesto de mercado"])
	if "wildlife" in m and m.wildlife != null: print("FAUNA: animales=%d alertas=%d huidas=%d" % [m.wildlife.animals.size(), int(m.wildlife_run.stats.alertas), int(m.wildlife_run.stats.huidas)])
	print("MERCADO: mandados=%d repartos=%d puesto=%d" % [int(m.people_sim.stats.get("errands", 0)), int(m.people_sim.stats.get("deliveries", 0)), stall])
	if roads_on:
		var done := 0
		var total := 0
		var meters := 0.0
		for r in m.roads.roads:
			meters += m.roads.length_of(r.puntos)
			for tr in r.tramos:
				total += 1
				if int(tr.nivel) >= 0: done += 1
		var traced := road_to.values().filter(func(v): return int(v) >= 0).size()
		var saved: float = float(m.people_sim.stats.get("ahorro_camino_s", 0.0))
		log.append("## Los caminos (13d)\nTrazó %d (%d m en %d caminos, con los partidos por los cruces); tramos hechos %d de %d; mandó a grava %d; piedra puesta %d · viajes por camino %d (ahorraron %.0f s de juego, %.1f horas de día), descartados al ver el rodeo %d.\n" % [traced, roundi(meters), m.roads.roads.size(), done, total, upgraded.size(), m.roads.spent, int(m.people_sim.stats.get("por_camino", 0)), saved, saved / 20.0, int(m.people_sim.stats.get("camino_descartado", 0))])
		print("CAMINOS: trazados=%d metros=%d tramos=%d/%d grava=%d piedra=%d viajes=%d ahorro=%.0fs descartados=%d" % [traced, roundi(meters), done, total, upgraded.size(), m.roads.spent, int(m.people_sim.stats.get("por_camino", 0)), saved, int(m.people_sim.stats.get("camino_descartado", 0))])
	if village: _village_report()
	log.append("## Lo cosechado, lo comido y lo podrido\nCosechado: %s · comido: %s · partido: %s · podrido (11c): %s\n" % [str(m.stocks.produced), str(m.stocks.eaten), str(m.stocks.used), str(m.stocks.spoiled)])
	log.append("## Muertes\n" + ("ninguna" if deaths.is_empty() else "\n".join(deaths.map(func(d): return ("- día %d: %s, de %s (quedaban %d raciones)" % d.slice(0, 4)) + ("" if String(d[4]) == "" else " · lo último: " + String(d[4]))))) + "\n")
	log.append("## Reglas vigiladas\nNadie en el agua · nadie más de 5 s de juego sin nada que hacer · nadie fuera de la isla · todos los caminos llegan · autoguardado cada día · las raciones cuadran · nadie muere de hambre con comida en las pilas ni de sed con el pozo ni de frío adentro de su choza con leña · nadie helado más de 15 s sin ir a calentarse teniendo dónde.\n")
	log.append("## Fallas\n" + ("ninguna" if fails.is_empty() else "\n".join(fails.map(func(f): return "- " + f))))
	var f := FileAccess.open(OUT + "registro.md", FileAccess.WRITE)
	f.store_string("\n".join(log) + "\n")
	f.close()
	print("PARTIDA: %d días · %s · registro en %sregistro.md" % [days, "todo bien" if fails.is_empty() else "%d fallas" % fails.size(), OUT])
	for x in fails: print("   ", x)
	clock.set_speed(1.0)
	quit()

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"

# ── La aldea entera (aldea=1; docs/ALDEANOS.md 5.25) ────────────────────────────────────────────
# El jugador, después de dejar encaminado el primer año (la siembra, la caza, el mercado, los caminos):
# una calle que sale del campamento con lotes a los dos lados (las casas mirándola) y otra que la cruza
# para los talleres; todos los edificios del juego en su orden; la gente repartida cada mañana (lo de
# comer primero, peones de sobra para las obras, y los talleres por turno); camas de más para que
# llegue gente; las casas que crecen cuando pueden. Al final dice de cada edificio si funcionó, si no
# le tocó (sin gente o sin lo que pide) o si falló (con gente y con lo que pide, y no dio nada).

const STREET_LEN: float = 96.0     ## la calle principal, desde el borde del campamento
const BRANCH_LEN: float = 54.0     ## cada ramal de la calle de los talleres
const LOT_STEP: float = 10.0       ## un lote cada tanto
const CROSS_AT: float = 34.0       ## a tanto del arranque, la calle de los talleres (entre dos lotes): cerca, que las distancias mandan
const STREETS_AFTER: int = 14      ## las calles, a los tantos días de arrancar la aldea y con pocas obras en marcha: trazadas enseguida les sacaban los peones a las obras (la cabaña del cazador tardó 35 días)
## Los campos del primer año: tres de comer en primavera (cada uno da una vez por año: unos 170 nabos o 120 habas,
## lo que comen dos o tres personas) y el de trigo para el otoño. Con uno de nabos y uno de habas (la partida
## de base) la aldea producía la mitad de lo que comía y se moría de hambre en la segunda primavera.
const VILLAGE_FIELDS := [["nabo", "habas"], ["habas", "nabo"], ["nabo", "habas"], ["trigo", "nabo", "habas"]]
const RATIONS_PER_HEAD: float = 62.0   ## lo que come una persona en un año (medido: 2,2 por día)
const RATIONS_PER_FIELD: float = 145.0 ## lo que da un campo de comer de 7 × 7 (medido: 171 de nabos, 123 de habas)
const VILLAGE_GOODS := ["harina", "tela", "ropa", "zapatos", "tablones", "tejas", "arcilla"]
## Lo que pone, en orden: [tipo, a los cuántos días de arrancar la aldea, con cuánta gente, dónde, qué tiene que estar terminado].
## Dónde: "lote" (sobre una calle), "lugar" (el suyo: la costa, las rocas, la orilla), "trazado" (el cementerio),
## "junto" (al lado de lo que le da el insumo), "entre" (entre lo que le da el insumo y el granero: _place_between).
const VILLAGE_PLAN := [
	["granja", 1, 13, "lugar", ""], ["pozo", 3, 0, "lote", ""], ["granero", 5, 0, "lote", ""], ["almacen", 6, 0, "lote", ""], ["curandera", 7, 0, "lote", ""],
	["cantera", 8, 0, "lugar", ""], ["aserradero", 9, 0, "lote", ""], ["curtiduria", 10, 0, "junto", "cazador"],
	["salina", 11, 0, "lugar", ""], ["saladero", 12, 0, "lote", "salina"], ["barrero", 13, 0, "lugar", ""],
	["horno_tejas", 14, 0, "junto", "barrero"], ["tejedor", 15, 0, "lote", ""], ["sastre", 16, 0, "lote", "tejedor"],
	["zapatero", 17, 0, "junto", "cazador"], ["molino", 18, 0, "lote", ""], ["panaderia", 19, 0, "lote", "molino"],
	["campana", 20, 0, "lote", ""], ["corral", 21, 0, "lote", ""], ["cementerio", 22, 0, "trazado", ""], ["fosa", 23, 0, "lote", ""],
	["pescador", 24, 13, "lugar", ""], ["granja", 25, 22, "lugar", ""], ["ahumadero", 26, 0, "entre", "pescador"],
	["carbonera", 27, 0, "junto", "lenera"],   # 7-dic: al lado de la leñera, que le da la leña
	["gallinero", 28, 0, "lote", ""], ["corral_cabras", 29, 0, "lote", "salina"],   # 7-dic: los corrales; la quesería pide sal
	["mina_hierro", 30, 0, "lugar", ""], ["horno_metales", 31, 0, "junto", "mina_hierro"],   # 7-dic: junto a la veta más cerca; el horno, al lado
	["arqueria", 32, 0, "lote", "aserradero"],   # 7-dic: los arcos (tablón y lino) y las flechas (troncos) de los cazadores
]
var plan_done := {}            ## paso del plan → la obra que puso
var born_n := 0                ## los que nacieron
var boats_n := 0               ## las familias que llegaron por mar
var bell_rings := 0
var _village_hour_n := -1
var lino_field := -1
var _farm_fail_said := false   ## ya dijo que no encuentra lugar para otra granja (no lo repite cada día)
var best_score := 0
var best_day := -1
var best_print := ""
var lived := {}                ## casa → tuvo gente algún día
var field_cells := {}          ## campo de comer → celdas (los que trazó la aldea)
var field_farm := {}           ## campo → la granja que lo trabaja
var field_wait: Array = []     ## los que esperan que talen su lugar: [{q, lado, plan, arboles, granja}]
var farm2_fields := 0
var _fields_day := -1
var fisher_house := -1         ## la casa del pescador, al lado de su choza
var lot_fails := {}            ## tipo → por qué no entró en ningún lote (la última vez)

func _play_village() -> void:
	if clock.day < village_from: return
	_plan_street()
	if not jobs_sites.has("pescador") and clock.day >= village_from + 4:   # sin costa a 160 m: más lejos, con su casa al lado
		var far_at := _job_spot("pescador", "pesca", 2, 280)
		if far_at != Vector3.INF:
			var keep_f: String = m.build_tool.tipo
			m.build_tool.tipo = "pescador"
			jobs_sites["pescador"] = int(m.build_tool.place_at(far_at))
			m.build_tool.tipo = keep_f
			log.append("<!-- día %d: aldea: el jugador puso la choza del pescador lejos, a %d m del campamento (obra %d) -->" % [clock.day, roundi(Vector2(far_at.x - t.spawn.x, far_at.z - t.spawn.z).length()), int(jobs_sites.pescador)])
	_fisher_house()
	_village_houses()
	_village_plan()
	_more_cemetery()
	_more_stores()
	_village_fields()
	_village_upgrades()
	_village_stone()
	_village_firewood()
	_staff_village()

## La cantera, el barrero o la mina que se agotaron (7-dic, Deposits): el jugador pone otra en otro lugar, una por día,
## si todas las de ese tipo están agotadas y no hay otra en obra (si no, la aldea se quedaba sin piedra ni arcilla el
## resto de la partida y la pasada medía un jugador roto). Devuelve si puso una.
func _replace_exhausted() -> bool:
	for tipo in ["cantera", "barrero", "mina_hierro"]:
		var built := _sites_of(tipo, true)
		if built.is_empty() or _sites_of(tipo).size() > built.size(): continue
		if built.any(func(sd): return int(m.sites.deposits.left_for(sd)) > 0): continue
		if clock.day - int(plan_skip.get("re_" + tipo, -99)) < 3: continue
		var id := _village_place(tipo, "lugar")
		if id < 0:
			plan_skip["re_" + tipo] = clock.day
			log.append("<!-- día %d: aldea: %s agotada y no hubo otro lugar -->" % [clock.day, m.sites.BUILDINGS[tipo].nombre])
			continue
		log.append("<!-- día %d: aldea: %s agotada: el jugador puso otra (obra %d) -->" % [clock.day, m.sites.BUILDINGS[tipo].nombre, id])
		return true
	return false

func _sites_of(tipo: String, done := false) -> Array:
	return m.sites.sites.filter(func(x): return String(x.tipo) == tipo and (not done or String(x.estado) == "lista"))

func _own(id: int) -> int:
	var n := 0
	for pl in m.stocks.piles:
		if int(pl.get("obra", -1)) == id: n += int(pl.n)
	return n

## Cuánto se aparta un edificio de la calle: su radio o lo que tenga adelante (sus pilas, su mesa), y el
## medio ancho del camino con su margen.
func _lot_off(tipo: String) -> float:
	var info: Dictionary = m.sites.BUILDINGS[tipo]
	var front: float = float(info.radio)
	for e in info.get("pilas", []): front = maxf(front, float((e[1] as Vector3).z) + 1.0)
	if info.has("mesa"): front = maxf(front, float((info.mesa as Vector3).z) + 0.8)
	if info.has("fondo"): front = maxf(front, float(info.fondo) * 0.5 + 0.3)
	return front + 1.3 + 0.3 + 1.2

func _lot_pos(lot: Dictionary, tipo: String) -> Vector3:
	var q: Vector3 = lot.en + lot.n * _lot_off(tipo)
	return Vector3(q.x, t.ground_height(q.x, q.z), q.z)

## La puerta (el +Z del modelo), hacia la calle.
func _lot_yaw(lot: Dictionary) -> float:
	return atan2(-float(lot.n.x), -float(lot.n.z))

func _lots_of(pl: Dictionary) -> Array:
	var out: Array = []
	var s := 9.0
	while s < float(pl.largo) - 3.0:
		for side in [1.0, -1.0]: out.append({"en": pl.a + pl.dir * s, "n": pl.perp * side, "cruce": false, "usado": false})
		s += LOT_STEP
	for side in [1.0, -1.0]:
		var s2 := 12.0
		while s2 < float(pl.ramal) - 3.0:
			for f in [1.0, -1.0]: out.append({"en": pl.c + pl.perp * side * s2, "n": pl.dir * f, "cruce": true, "usado": false})
			s2 += LOT_STEP
	return out

## ¿Cae `q` (con `r` de radio) sobre un lote de la aldea? Lo que tiene su lugar propio no los pisa.
func _on_village(q: Vector3, r: float) -> bool:
	for lot in lots:
		var c: Vector3 = lot.en + lot.n * 5.0
		if Vector2(c.x - q.x, c.z - q.z).length() < r + 4.0: return true
	return false

## La calle: la dirección desde el campamento donde entran más casas a los lados con menos árboles que
## talar, por donde se puede trazar un camino derecho. Queda planeada (nadie la pisa) y se traza después.
func _plan_street() -> void:
	if not street.is_empty(): return
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	var best := {}
	var best_score := -INF
	var best_lots: Array = []
	for k in 24:
		var dir := Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0))
		for r0 in [13.0, 17.0, 21.0]:
			var a: Vector3 = t.spawn + dir * float(r0)
			var perp := Vector3(-dir.z, 0, dir.x)
			var pl := {"a": a, "dir": dir, "largo": STREET_LEN, "perp": perp, "c": a + dir * CROSS_AT, "ramal": BRANCH_LEN}
			var path: PackedVector3Array = m.roads.curve([a, a + dir * STREET_LEN])
			if path.size() < 2 or String(m.road_tool.check(path, [{}, {}])) != "": continue
			var cand := _lots_of(pl)
			var ok := 0
			var trees := 0
			m.build_tool.tipo = "choza"
			for lot in cand:
				var q := _lot_pos(lot, "choza")
				m.build_tool.yaw = _lot_yaw(lot)
				if String(m.build_tool.check(q, true)) != "": continue
				ok += 1
				trees += int(m.build_tool.clearing_at(q).size())
			var score := float(ok) * 10.0 - float(trees) - float(r0) * 0.2
			if score > best_score:
				best_score = score
				best = pl
				best_lots = cand
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	if best.is_empty():
		street = {"nada": true}
		log.append("<!-- día %d: aldea: no hubo por dónde trazar una calle derecha desde el campamento -->" % clock.day)
		return
	street = best
	lots = best_lots
	var i := 0.0   # la calle planeada no se pisa (BuildTool.check: "pisa la calle")
	while i <= STREET_LEN:
		m.build_tool.blocked.append([best.a + best.dir * i, 1.5, "la calle"])
		i += 3.0
	for side in [1.0, -1.0]:
		i = 3.0
		while i <= BRANCH_LEN:
			m.build_tool.blocked.append([best.c + best.perp * float(side) * i, 1.5, "la calle"])
			i += 3.0
	log.append("<!-- día %d: aldea: el jugador planea la calle (%d m, con una que la cruza a los %d m): %d lotes, puntaje %.0f -->" % [clock.day, int(STREET_LEN), int(CROSS_AT), lots.size(), best_score])

## Pone `tipo` en un lote libre (los talleres, primero en la calle que cruza), mirando la calle. Como el
## clic: lo que tapa el lote queda marcado para talar y la obra espera a que lo limpien.
func _place_on_lot(tipo: String, cross_first: bool) -> int:
	_plan_street()
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	var out := -1
	var why := {}
	m.build_tool.tipo = tipo
	for pass_i in 2:
		for lot in lots:
			if out >= 0 or bool(lot.usado) or (bool(lot.cruce) == cross_first) != (pass_i == 0): continue
			m.build_tool.yaw = _lot_yaw(lot)
			var q := _lot_pos(lot, tipo)
			var w := String(m.build_tool.check(q, true))
			if w != "":
				why[w] = int(why.get(w, 0)) + 1
				continue
			out = int(m.build_tool.place_at(q, true))
			if out >= 0:
				lot.usado = true
				road_to[out] = -1   # está sobre la calle: no le hace falta un camino propio
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	if out < 0: lot_fails[tipo] = str(why)
	return out

## La casa del pescador (el día 10): al lado de su choza. El que trabaja lejos se muda solo a la casa más
## cerca de su trabajo (Homes); viviendo en el campamento, a 100 m, se le iba el día en ir y volver y pescaba
## una vez (medido: 54 pescados en 35 días).
func _fisher_house() -> void:
	if not fisher_house_on: return
	if fisher_house >= 0 or (clock.day < village_from + 3 and not fisher_early) or not jobs_sites.has("pescador") or int(jobs_sites.pescador) < 0: return
	var hut: Dictionary = m.sites.get_site(int(jobs_sites.pescador))
	if hut.is_empty() or Vector2(hut.pos.x - t.spawn.x, hut.pos.z - t.spawn.z).length() < 45.0:   # cerca del campamento no hace falta
		fisher_house = 0
		return
	var at := _spot_around("choza", hut.pos, 7, 40)
	if at == Vector3.INF: return
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = "choza"
	fisher_house = int(m.build_tool.place_at(at))
	m.build_tool.tipo = keep
	if fisher_house >= 0:
		houses.append(fisher_house)
		road_to[fisher_house] = -1
		log.append("<!-- día %d: aldea: el jugador puso la casa del pescador a %d m de su choza (obra %d) -->" % [clock.day, roundi(Vector2(at.x - hut.pos.x, at.z - hut.pos.z).length()), fisher_house])

## Camas de más para que llegue gente (Arrivals: hacen falta dos libres y comida): una choza más cuando
## quedan menos de cuatro libres, de a una; en invierno, solo si alguien duerme sin casa. Y como un jugador que lee el
## aviso de la carpa (Families.waiting_text, 7-dic): también cuando una familia que espera no entra junta en ninguna
## casa, aunque haya camas sueltas (en la semilla 77 eran 63 de 84 días sin casa para una familia).
func _village_houses() -> void:
	if clock.day < village_from + 1: return
	var beds := 0
	var pending := 0
	for sd in m.sites.sites:
		if String(sd.tipo) != "choza": continue
		if String(sd.estado) == "lista": beds += int(m.sites.beds_of(sd))
		else:
			beds += 4
			pending += 1
	var free: int = beds - int(m.people.count())
	var no_room := Families.waiting_text(m.families_run.free_by_house(), m.families_run.waiting_groups()) != ""
	if pending >= (2 if showcase else 1) or (free >= 4 and not no_room): return
	# Hasta acá, para que la despensa de la muestra alcance los tres años; pero no deja a una familia en la carpa sin casa
	# (7-dic: los nacimientos y las llegadas ya piden comida hasta la primavera, 5.41, y un jugador que lee el aviso de la
	# carpa levanta la casa)
	if showcase and int(m.people.count()) >= 30 and not no_room: return
	if GameClock_season(clock.day) == 3 and free >= 0 and not no_room: return
	var hid := _place_on_lot("choza", false)
	if hid < 0: return
	houses.append(hid)
	log.append("<!-- día %d: aldea: quedan %d camas libres%s: el jugador pone otra choza en la calle (obra %d) -->" % [clock.day, free, " y una familia en la carpa no entra en ninguna casa" if no_room else "", hid])

## El aviso "El granero está lleno: hacé otro." (5.35, el de la referencia de la interfaz): el jugador pone otro
## en la calle, de a uno (con uno en obra, espera). Medido sin esto: el granero llegaba a 200 de 200 en dos de
## tres semillas y sus despenseros esperaban con la comida en las pilas de los talleres.
func _more_stores() -> void:
	for tipo in ["granero", "almacen"]:
		var done: Array = _sites_of(tipo, true)
		if done.is_empty() or _sites_of(tipo).size() > done.size(): continue
		if not done.all(func(sd): return m.stocks.owner_full(int(sd.id))): continue
		var id := _place_on_lot(tipo, true)
		if id >= 0: log.append("<!-- día %d: aldea: %s lleno: el jugador pone otro en la calle (obra %d) -->" % [clock.day, m.sites.named(tipo), id])

## El aviso "El cementerio está lleno: trazá otro." (6-dic): el jugador traza otro, como con el mouse, también
## en invierno (es cuando más hace falta). De a uno: con uno en obra, espera a que se termine. Y no espera a
## que se llene (6-dic, pedido del usuario: el segundo no llegaba a terminarse y quedaban 25 cuerpos sin
## enterrar; como en Farthest Frontier, donde se traza otro antes de llenar el primero): lo traza cuando las
## tumbas y los cuerpos que esperan llegan al 75 % de los lugares.
const CEMETERY_NEXT_AT: float = 0.75   ## ocupación (tumbas + cuerpos que esperan ÷ lugares) con la que traza el que sigue
func _more_cemetery() -> void:
	var cems := _sites_of("cementerio")
	if cems.is_empty() or cems.any(func(sd): return String(sd.estado) != "lista"): return   # el primero lo pone el plan
	var places := 0
	for sd in cems: places += Cemetery.capacity(int(sd.get("columnas", Cemetery.COLS.x)), int(sd.get("filas", Cemetery.ROWS.x)))
	var used := places - _cemetery_free() + _cemetery_waiting()
	if float(used) < CEMETERY_NEXT_AT * float(places): return   # corre una vez por día: si no hubo lugar, prueba mañana
	var free_before := _cemetery_free()
	var id := _village_place("cementerio", "trazado")
	if id >= 0: log.append("<!-- día %d: aldea: el cementerio va por %d de %d lugares (%d cuerpos esperando, %d libres): el jugador traza otro (obra %d) -->" % [clock.day, used, places, _cemetery_waiting(), free_before, id])
	else:
		log.append("<!-- día %d: aldea: el cementerio va por %d de %d lugares y no hubo lugar para trazar otro -->" % [clock.day, used, places])

## Los lugares de tumba libres en los cementerios terminados y en obra.
func _cemetery_free() -> int:
	var n := 0
	for sd in _sites_of("cementerio"):
		n += Cemetery.capacity(int(sd.get("columnas", Cemetery.COLS.x)), int(sd.get("filas", Cemetery.ROWS.x))) - (sd.get("tumbas", {}) as Dictionary).size()
	return n

## Los cuerpos de la aldea que esperan tumba y todavía no tienen lugar (los enemigos van a la fosa; al que
## le están cavando ya tiene el suyo en `tumbas`).
func _cemetery_waiting() -> int:
	var has_plot := {}
	for sd in _sites_of("cementerio"):
		for dead_id in (sd.get("tumbas", {}) as Dictionary).values(): has_plot[int(dead_id)] = true
	return m.people_sim.deaths.unburied().filter(func(d): return not bool(d.get("enemigo", false)) and not has_plot.has(int(d.id))).size()

## Del tamaño más grande que deja Cemetery (6-dic, pedido del usuario: "el cementerio se puede hacer más
## grande"; antes trazaba siempre uno de 9,4 × 7,8 m, 12 tumbas, que se llenaba antes del día 84 en la aldea de
## 30): 11 columnas × 5 filas = 55 tumbas, 15,2 × 14,8 m, 30 piedras (el de 12 pedía 17). Como en Farthest
## Frontier, donde el que juega lo traza grande de entrada porque no se puede agrandar después. Si no entra en
## ningún lado, de a un escalón más chico (11 × 4, 9 × 4, 8 × 3) hasta el de siempre (6 × 2).
const CEMETERY_GRIDS := [Vector2i(11, 5), Vector2i(11, 4), Vector2i(9, 4), Vector2i(8, 3), Vector2i(6, 2)]
const CEMETERY_NEAR_M := 60   ## el cementerio, el más grande que entre a menos de esto del campamento (6-dic, el usuario)

## Lo que sigue del plan: de a una obra por día y con no más de tres en marcha (los peones no dan para más).
func _village_plan() -> void:
	var pending := 0
	for sd in m.sites.sites:
		if String(sd.estado) == "obra": pending += 1
	if _replace_exhausted(): return
	if pending >= 3 + int(m.people.count()) / 12 or GameClock_season(clock.day) == 3: return   # en invierno no se empieza nada
	for i in VILLAGE_PLAN.size():
		var e: Array = VILLAGE_PLAN[i]
		if plan_done.has(i) or clock.day < village_from + int(e[1]) or int(m.people.count()) < int(e[2]): continue
		if String(e[4]) != "" and _sites_of(String(e[4]), true).is_empty(): continue
		if clock.day - int(plan_skip.get(i, -99)) < 3: continue
		var id := _village_place(String(e[0]), String(e[3]))
		if id < 0:
			plan_skip[i] = clock.day
			log.append("<!-- día %d: aldea: no hubo lugar para %s (%s) -->" % [clock.day, m.sites.BUILDINGS[e[0]].nombre, String(lot_fails.get(String(e[0]), "ningún lugar sirve"))])
			continue
		plan_done[i] = id
		log.append("<!-- día %d: aldea: el jugador puso %s (obra %d, %s) -->" % [clock.day, m.sites.BUILDINGS[e[0]].nombre, id, String(e[3])])
		return

func _village_place(tipo: String, where: String) -> int:
	if where == "lote": return _place_on_lot(tipo, true)
	if where == "junto": return _place_near_input(tipo)
	if where == "entre": return _place_between(tipo)
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	var id := -1
	if where == "trazado":   # el cementerio: se traza (lo mismo que arrastrar con el mouse)
		m.build_tool.tipo = tipo
		m.build_tool.yaw = 0.0
		var want: Vector2i = CEMETERY_GRIDS[0]
		# El más grande que entre CERCA (a menos de CEMETERY_NEAR_M del campamento); recién si ninguno entra, más
		# lejos. Decidido por el usuario el 6-dic: buscando el más grande hasta 120 m, en la 77 quedó a 117 m.
		for pass_i in 2:
			if id >= 0: break
			for g in CEMETERY_GRIDS:
				if id >= 0: break
				var sz := Cemetery.size_of(g.x, g.y) + Vector2(0.05, 0.05)   # lo que se arrastra con el mouse: un poco más que la grilla
				for ring in (range(28, CEMETERY_NEAR_M, 4) if pass_i == 0 else range(CEMETERY_NEAR_M, 120, 4)):
					if id >= 0: break
					for k in 20:
						if id >= 0: break
						var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 20.0), 0, sin(k * TAU / 20.0)) * float(ring)
						if _on_village(q + Vector3(sz.x, 0.0, sz.y) * 0.5, 6.0 + sz.length() * 0.5): continue
						var tr: Dictionary = m.build_tool.trace_from(q, q + Vector3(sz.x, 0.0, sz.y), 0.0)
						if tr.is_empty() or String(m.build_tool.check_trace(tr)) != "": continue
						m.build_tool.trace = tr
						id = int(m.build_tool.place_trace())
						if id >= 0: log.append("<!-- día %d: aldea: el cementerio se traza de %d × %d m: %d tumbas (%d personas, %d cuerpos esperando, %d lugares libres; quería %d) -->" % [clock.day, roundi(float(tr.ancho)), roundi(float(tr.fondo)), Cemetery.capacity(int(tr.columnas), int(tr.filas)), int(m.people.count()), _cemetery_waiting(), _cemetery_free() - Cemetery.capacity(int(tr.columnas), int(tr.filas)), Cemetery.capacity(want.x, want.y)])
		m.build_tool.trace = {}
	else:
		var at := Vector3.INF
		match tipo:
			"salina":   # en la costa: cerca del pescador si lo hay
				var fishers := _sites_of("pescador")
				if not fishers.is_empty(): at = _spot_around(tipo, fishers[0].pos, 6, 90)
				if at == Vector3.INF: at = _job_spot(tipo, "", 0)
			"granja":   # la segunda: lejos de la primera (sus campos)
				var farms := _sites_of("granja")
				at = _spot_away(tipo, farms, 75.0)
			"pescador": at = _job_spot(tipo, "pesca", 2, 280)
			"mina_hierro": at = _job_spot(tipo, "", 0, 240)   # 7-dic: junto a la veta más cerca (lo dice BuildTool.check)
			_: at = _job_spot(tipo, "", 0)   # la cantera (junto a las rocas) y el barrero (a la orilla): lo dice BuildTool.check
		if at != Vector3.INF:
			m.build_tool.tipo = tipo
			id = int(m.build_tool.place_at(at))
		else: lot_fails[tipo] = "ningún lugar sirve a menos de 160 m"
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	if id >= 0: special.append(id)
	return id

## De dónde sale lo que pide cada taller (src/work/sites.gd, `taller.de`; la curtiduría, la piel): la obra
## que deja esa pila. El jugador pone el taller al lado (docs/ALDEANOS.md 5.28: con el barrero a 123 m el
## tejero cocía una vez en 9 días; la piel del cazador a 60 m). La panadería no: va a la calle, después del
## molino (junto al molino, el pan bajó de 21 a 0 en la aldea de muestra: 5.30).
const INPUT_FROM := {"horno_tejas": "barrero", "curtiduria": "cazador", "zapatero": "cazador", "ahumadero": "pescador", "carbonera": "lenera", "horno_metales": "mina_hierro"}
const NEAR_LOT_M: float = 25.0   ## un lote de la calle sirve si queda a tanto de la obra que da el insumo
const NEAR_SPOT_M: int = 40      ## si no, un lugar propio alrededor de ella, hasta tantos metros

## Entre lo que le da el insumo y el granero (7-dic, el ahumadero): lo que se pudre solo se acarrea hasta 80 m
## (Storage.PERISH_HAUL_M) y lo que dura, hasta 130 (HAUL_MAX_M); medido con podre=1, en la semilla 77 el pescador
## quedaba a 166 m del granero y su pescado se pudría ahí (275 de 304). Así: si el granero queda a BETWEEN_GRANARY_M
## o menos de la obra del insumo, al lado de ella (como "junto"); si no, sobre la línea hacia el granero, a
## BETWEEN_GRANARY_M de él (lo fresco a mano lo más posible y lo ahumado llega al granero). Sin granero, "junto".
const BETWEEN_GRANARY_M: float = 110.0
func _place_between(tipo: String) -> int:
	var from_t: String = String(INPUT_FROM.get(tipo, ""))
	var deps: Array = _sites_of(from_t, true) if from_t != "" else []
	var grans: Array = _sites_of("granero", true)
	if deps.is_empty() or grans.is_empty(): return _place_near_input(tipo)
	var src: Vector3 = deps[0].pos
	var g: Vector3 = grans[0].pos
	for gs in grans:
		if Vector2(gs.pos.x - src.x, gs.pos.z - src.z).length() < Vector2(g.x - src.x, g.z - src.z).length(): g = gs.pos
	var d := Vector2(g.x - src.x, g.z - src.z).length()
	if d <= BETWEEN_GRANARY_M: return _place_near_input(tipo)
	var aim: Vector3 = src + (g - src) * ((d - BETWEEN_GRANARY_M) / d)
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	m.build_tool.tipo = tipo
	var r: float = float(m.sites.BUILDINGS[tipo].radio)
	var id := -1
	for pass_i in 2:   # primero sin talar; después, marcando los árboles que tapan (como el clic)
		for ring in range(0, 30, 2):
			for k in (1 if ring == 0 else 24):
				if id >= 0: break
				var q: Vector3 = aim + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
				q.y = t.ground_height(q.x, q.z)
				m.build_tool.yaw = atan2(src.x - q.x, src.z - q.z)   # la puerta (+Z) hacia lo que le da el insumo
				if _on_village(q, r + 5.0) or String(m.build_tool.check(q, pass_i == 1)) != "": continue
				id = int(m.build_tool.place_at(q, pass_i == 1))
			if id >= 0: break
		if id >= 0: break
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	if id < 0: return _place_near_input(tipo)
	special.append(id)
	var at: Vector3 = m.sites.get_site(id).pos
	log.append("<!-- día %d: aldea: %s entre %s (a %d m) y el granero (a %d m) -->" % [clock.day, String(m.sites.BUILDINGS[tipo].nombre), String(m.sites.BUILDINGS[from_t].nombre), roundi(Vector2(at.x - src.x, at.z - src.z).length()), roundi(Vector2(at.x - g.x, at.z - g.z).length())])
	return id

## Pone el taller junto a la obra que da lo que pide: el lote libre más cerca de ella si está sobre la calle,
## si no un lugar propio a su alrededor con la puerta hacia ella (el barrero, el cazador), y si
## nada sirve, en la calle como antes.
func _place_near_input(tipo: String) -> int:
	var from_t: String = String(INPUT_FROM.get(tipo, ""))
	var deps: Array = _sites_of(from_t, true) if from_t != "" else []
	if deps.is_empty(): deps = _sites_of(from_t) if from_t != "" else []
	if deps.is_empty(): return _place_on_lot(tipo, true)
	var c: Vector3 = deps[0].pos
	var id := _place_on_lot_near(tipo, c, NEAR_LOT_M)
	if id >= 0:
		log.append("<!-- día %d: aldea: %s en el lote más cerca de %s (%d m) -->" % [clock.day, String(m.sites.BUILDINGS[tipo].nombre), String(m.sites.BUILDINGS[from_t].nombre), roundi(Vector2(m.sites.get_site(id).pos.x - c.x, m.sites.get_site(id).pos.z - c.z).length())])
		return id
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	m.build_tool.tipo = tipo
	var r: float = float(m.sites.BUILDINGS[tipo].radio)
	for pass_i in 2:   # primero sin talar; después, marcando los árboles que tapan (como el clic)
		for ring in range(5, NEAR_SPOT_M, 2):
			for k in 24:
				if id >= 0: break
				var q: Vector3 = c + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
				q.y = t.ground_height(q.x, q.z)
				m.build_tool.yaw = atan2(c.x - q.x, c.z - q.z)   # la puerta (+Z) hacia la obra del insumo
				if _on_village(q, r + 5.0) or String(m.build_tool.check(q, pass_i == 1)) != "": continue
				id = int(m.build_tool.place_at(q, pass_i == 1))
			if id >= 0: break
		if id >= 0: break
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	if id >= 0:
		special.append(id)
		log.append("<!-- día %d: aldea: %s junto a %s (%d m) -->" % [clock.day, String(m.sites.BUILDINGS[tipo].nombre), String(m.sites.BUILDINGS[from_t].nombre), roundi(Vector2(m.sites.get_site(id).pos.x - c.x, m.sites.get_site(id).pos.z - c.z).length())])
		return id
	return _place_on_lot(tipo, true)

## Como _place_on_lot, pero el lote libre más cerca de `c`, si queda a menos de `max_d` m.
func _place_on_lot_near(tipo: String, c: Vector3, max_d: float) -> int:
	_plan_street()
	var cand: Array = lots.filter(func(l): return not bool(l.usado) and Vector2(float(l.en.x) - c.x, float(l.en.z) - c.z).length() < max_d)
	cand.sort_custom(func(a, b): return Vector2(float(a.en.x) - c.x, float(a.en.z) - c.z).length() < Vector2(float(b.en.x) - c.x, float(b.en.z) - c.z).length())
	var keep_t: String = m.build_tool.tipo
	var keep_y: float = m.build_tool.yaw
	var out := -1
	m.build_tool.tipo = tipo
	for lot in cand:
		if out >= 0: break
		m.build_tool.yaw = _lot_yaw(lot)
		var q := _lot_pos(lot, tipo)
		if String(m.build_tool.check(q, true)) != "": continue
		out = int(m.build_tool.place_at(q, true))
		if out >= 0:
			lot.usado = true
			road_to[out] = -1
	m.build_tool.tipo = keep_t
	m.build_tool.yaw = keep_y
	return out

## Un lugar para `tipo` alrededor de `c` (de `r0` a `r1` m), que no pise la aldea.
func _spot_around(tipo: String, c: Vector3, r0: int, r1: int) -> Vector3:
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = tipo
	var out := Vector3.INF
	for ring in range(r0, r1, 3):
		for k in 24:
			var q: Vector3 = c + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(ring)
			if out == Vector3.INF and String(m.build_tool.check(q)) == "" and not _on_village(q, float(m.sites.BUILDINGS[tipo].radio) + 5.0): out = q
		if out != Vector3.INF: break
	m.build_tool.tipo = keep
	return out

## Un lugar para `tipo` lo más cerca del campamento que quede a más de `far` m de cada uno de `others` (las otras granjas: sus campos).
func _spot_away(tipo: String, others: Array, far: float) -> Vector3:
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = tipo
	var out := Vector3.INF
	for ring in range(20, 170, 4):
		for k in 32:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * float(ring)
			if out != Vector3.INF or others.any(func(o): return Vector2(q.x - o.pos.x, q.z - o.pos.z).length() < far): continue
			if String(m.build_tool.check(q)) == "" and not _on_village(q, float(m.sites.BUILDINGS[tipo].radio) + 5.0): out = q
		if out != Vector3.INF: break
	m.build_tool.tipo = keep
	return out

const RATIONS_PER_CELL: float = 3.0   ## lo que da una celda de campo de comer por año (medido: 3,5 de nabos, 2,5 de habas)
const FARM_CELLS: int = 196           ## lo que trabajan cuatro labradores: cuatro campos de 7 × 7
const FIELD_TREES: int = 10           ## hasta tantos árboles se talan para hacerle lugar a un campo

## Los campos de la aldea: el de lino (para el telar) y los de comer que hacen falta para la gente que hay,
## repartidos entre las granjas (hasta lo que trabajan cuatro labradores cada una). Uno por día. Donde no
## entra uno de 7 × 7 prueba más chico y, si no, despeja: marca los árboles y lo traza cuando ya no están.
func _village_fields() -> void:
	if clock.day < village_from: return
	var farms := _sites_of("granja", true)
	if farms.is_empty(): return
	for w in field_wait.duplicate():   # los que esperaban que talen
		if (w.arboles as Array).any(func(i): return not m.harvest.gone.has(int(i))): continue
		field_wait.erase(w)
		if _field_ok(w.q, int(w.lado)):
			var wid := int(m.fields.add(w.q, 0.0, int(w.lado), int(w.lado)))
			m.fields.get_field(wid).plan = w.plan
			fields2.append(wid)
			field_cells[wid] = int(w.lado) * int(w.lado)
			field_farm[wid] = int(w.granja)
			log.append("<!-- día %d: aldea: despejado el lugar: el jugador trazó el campo de %s (campo %d, %d × %d) -->" % [clock.day, String(w.plan[0]), wid, int(w.lado), int(w.lado)])
	if clock.day == _fields_day: return
	_fields_day = clock.day
	if lino_field < 0 and GameClock_season(clock.day) == 0:
		for side in [6, 5]:
			var ql := _field_spot(farms[0].pos, side, side)
			if ql == Vector3.INF or lino_field >= 0: continue
			lino_field = int(m.fields.add(ql, 0.0, side, side))
			m.fields.get_field(lino_field).plan = ["lino", "habas"]
			fields2.append(lino_field)
			log.append("<!-- día %d: aldea: el jugador trazó un campo de lino (campo %d, %d × %d) -->" % [clock.day, lino_field, side, side])
		if lino_field >= 0: return
	if not m.fields.fields.any(func(f): return "trigo" in f.plan) and GameClock_season(clock.day) != 3:   # el trigo, para el molino y la panadería
		for side in [7, 6, 5]:
			var qt := _field_spot(farms[0].pos, side, side)
			if qt == Vector3.INF: continue
			var tid := int(m.fields.add(qt, 0.0, side, side))
			m.fields.get_field(tid).plan = ["trigo", "nabo", "habas"]
			fields2.append(tid)
			log.append("<!-- día %d: aldea: el jugador trazó un campo de trigo de %d × %d (campo %d) -->" % [clock.day, side, side, tid])
			return
	# Los de comer: lo que hace falta para la gente y lo que ya hay (con los que esperan), granja por granja
	var per_farm := {}
	var have := 0
	for f in m.fields.fields:
		if "trigo" in f.plan or "lino" in f.plan: continue
		var cells: int = int(field_cells.get(int(f.id), 49))
		var owner_id: int = int(field_farm.get(int(f.id), int(farms[0].id)))
		per_farm[owner_id] = int(per_farm.get(owner_id, 0)) + cells
		have += cells
	for w in field_wait:
		per_farm[int(w.granja)] = int(per_farm.get(int(w.granja), 0)) + int(w.lado) * int(w.lado)
		have += int(w.lado) * int(w.lado)
	var want: float = float(m.people.count()) * RATIONS_PER_HEAD * 1.15 / RATIONS_PER_CELL
	if float(have) >= want: return
	# Las granjas con lugar, de la que menos celdas tiene a la que más (empate: la de antes). Si alrededor de una no entra
	# un campo, la siguiente (fase 15 de Gemini, E-01: se clavaba en la primera sin lugar y la 77 se quedó con 99 celdas
	# de comida desde el día 17, contra 307 a 415 en las otras semillas: la hambruna del tercer invierno)
	var cands: Array = []
	for i in farms.size():
		if int(per_farm.get(int(farms[i].id), 0)) < FARM_CELLS - 20: cands.append([int(per_farm.get(int(farms[i].id), 0)), i, farms[i]])
	if cands.is_empty():   # todas con sus campos: para más comida, otra granja
		_another_farm(farms, per_farm)
		return
	cands.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var n_food := 0
	for f in m.fields.fields:
		if not ("trigo" in f.plan or "lino" in f.plan): n_food += 1
	var plan: Array = ["nabo", "habas"] if (n_food + field_wait.size()) % 2 == 0 else ["habas", "nabo"]
	for cand in cands:
		var target: Dictionary = cand[2]
		for side in [7, 6, 5]:   # limpio, del más grande al más chico
			var q := _field_spot(target.pos, side, side)
			if q == Vector3.INF: continue
			var fid := int(m.fields.add(q, 0.0, side, side))
			m.fields.get_field(fid).plan = plan
			fields2.append(fid)
			field_cells[fid] = side * side
			field_farm[fid] = int(target.id)
			log.append("<!-- día %d: aldea: %d celdas de comer para %d personas (hacen falta %d): el jugador trazó un campo de %s de %d × %d (campo %d) -->" % [clock.day, have, int(m.people.count()), int(want), String(plan[0]), side, side, fid])
			return
		for side in [7, 6, 5]:   # despejando (también el chico: la 77 no tenía lugar ni para 7 × 7 ni para 6 × 6)
			var c := _field_spot_clearing(target.pos, side)
			if c.is_empty(): continue
			m.harvest.mark(c.arboles, true)
			field_wait.append({"q": c.q, "lado": side, "plan": plan, "arboles": c.arboles, "granja": int(target.id)})
			log.append("<!-- día %d: aldea: no entra un campo limpio cerca de la granja %d: el jugador marca %d árboles para despejar uno de %d × %d -->" % [clock.day, int(target.id), (c.arboles as Array).size(), side, side])
			return
	_another_farm(farms, per_farm)   # ni despejando entra un campo cerca de ninguna

## Falta comida y no entra un campo cerca de ninguna granja (o todas tienen los suyos): otra granja, lejos de las que hay,
## como haría el jugador (fase 15 de Gemini, E-01: la 77 se quedó con 99 celdas de comer desde el día 17 y pasó el tercer
## invierno con hambre). Una a la vez: con una en obra, espera a que la terminen. Con las reglas del plan (el segundo
## revisor): nada en invierno ni con muchas obras en marcha; cuenta como la granja que el plan pone después (si no, ponía
## otra igual); y si una terminada quedó sin campos (ni ahí entró uno), otra no arregla nada: no pone más.
func _another_farm(farms: Array, per_farm: Dictionary) -> void:
	if _sites_of("granja").size() > farms.size(): return
	if farms.any(func(f): return int(per_farm.get(int(f.id), 0)) == 0): return
	var pending := 0
	for sd in m.sites.sites:
		if String(sd.estado) == "obra": pending += 1
	if pending >= 3 + int(m.people.count()) / 12 or GameClock_season(clock.day) == 3: return
	var id := _village_place("granja", "lugar")
	if id >= 0:
		for i in VILLAGE_PLAN.size():
			if String(VILLAGE_PLAN[i][0]) == "granja" and not plan_done.has(i):
				plan_done[i] = id
				break
		log.append("<!-- día %d: aldea: no entra un campo cerca de ninguna granja: el jugador pone otra granja (obra %d) -->" % [clock.day, id])
		_farm_fail_said = false
	elif not _farm_fail_said:
		log.append("<!-- día %d: aldea: no entra un campo cerca de ninguna granja y no encuentra lugar para otra -->" % clock.day)
		_farm_fail_said = true

## Lo que no deja trazar un campo (el suelo y lo que pisa), como la herramienta de trazar. `trees`: si los
## árboles cuentan (despejando, no).
func _field_blockers(near: Vector3, trees: bool) -> Array:
	var blockers: Array = [[t.spawn, 16.0, "el campamento"]]
	for lot in lots: blockers.append([lot.en + lot.n * 5.0, 7.5, "un lote de la calle"])
	for sd in m.sites.sites: blockers.append([sd.pos, float(m.sites.BUILDINGS[sd.tipo].radio) + 1.5, "una obra"])
	for w in field_wait: blockers.append([w.q, float(w.lado) * 2.0 * 1.42, "un campo que espera"])
	for i in m.harvest.nodes.size():
		var nd: Dictionary = m.harvest.nodes[i]
		if m.harvest.gone.has(i) or nd.tipo == "pesca" or (nd.tipo == "arbol" and not trees): continue
		var hp: Vector3 = nd.pos
		if Vector2(hp.x - near.x, hp.z - near.z).length() < 70.0: blockers.append([hp, float(nd.get("r", 0.5)) + 0.5, "algo"])
	return blockers

func _field_ground(p: Vector3) -> String:
	if t.is_water(p.x, p.z) or t.layer_at("lake", p.x, p.z) > 0.2: return "hay agua"
	if t.slope_deg(p.x, p.z) > 10.0: return "mucha pendiente"
	return ""

func _field_ok(q: Vector3, side: int) -> bool:
	return String(m.fields.check(q, 0.0, side, side, _field_ground, _field_blockers(q, true))) == ""

## El lugar para un campo de `side` × `side` cerca de `near` (en su área) con menos árboles adentro (hasta
## FIELD_TREES): {q, arboles} o {}.
func _field_spot_clearing(near: Vector3, side: int) -> Dictionary:
	var blockers := _field_blockers(near, false)
	var half: float = float(side) * 2.0 + 0.8   # CELL_M / 2 por celda, y un margen
	var best := {}
	for ring in range(16, 45, 3):
		for k in 20:
			var q := near + Vector3(cos(k * TAU / 20.0), 0, sin(k * TAU / 20.0)) * float(ring)
			if String(m.fields.check(q, 0.0, side, side, _field_ground, blockers)) != "": continue
			var inside: Array = []
			for i in m.harvest.nodes.size():
				var nd: Dictionary = m.harvest.nodes[i]
				if nd.tipo != "arbol" or m.harvest.gone.has(i): continue
				if absf(nd.pos.x - q.x) < half and absf(nd.pos.z - q.z) < half: inside.append(i)
			if inside.is_empty() or inside.size() > FIELD_TREES: continue
			if best.is_empty() or inside.size() < (best.arboles as Array).size(): best = {"q": q, "arboles": inside}
	return best

## Las casas que pueden crecer (HouseLevels.check, lo que mira la ficha): de a una y con el material ya en las pilas.
func _village_upgrades() -> void:
	if m.sites.sites.any(func(x): return x.has("mejora")): return
	var hl = load("res://src/work/house_levels.gd")
	var now_d: float = float(clock.day) + clock.hour / 24.0
	var free: Dictionary = m.stocks.free_all()
	for sd in m.sites.sites:
		if String(sd.tipo) != "choza" or String(sd.estado) != "lista": continue
		var nx: int = int(hl.next_level(int(m.sites.level_of(sd))))
		if nx < 0: continue
		var hid := int(sd.id)
		var res: Array = m.people.all().filter(func(p): return p.home == hid)
		if res.is_empty(): continue
		if not bool(hl.check(m.sites.house_snapshot(sd, res, now_d), nx).puede): continue
		var cost: Dictionary = hl.upgrade_cost(nx)
		var have := true
		for k in cost:
			if int(free.get(k, 0)) < int(cost[k]): have = false
		if not have: continue
		if m.sites.start_upgrade(hid):
			upgrades_asked += 1
			log.append("<!-- día %d: aldea: la casa %d puede crecer y hay material: el jugador la manda a nivel %d -->" % [clock.day, hid, nx])
			return

## Si las obras esperan piedra y en las pilas no hay, marca las rocas más cerca (como con los troncos).
func _village_stone() -> void:
	var short := 0
	for sd in m.sites.sites:
		if m.sites.in_works(sd): short += maxi(int(m.sites.missing(int(sd.id), "piedra")), 0)
	if short <= int(m.stocks.free_all().get("piedra", 0)): return
	var marked_rocks := 0
	for id in m.harvest.marked:
		if m.harvest.nodes[id].tipo == "roca": marked_rocks += 1
	if marked_rocks >= 2: return
	var near: Array = []
	var c := Vector2(t.spawn.x, t.spawn.z)
	for i in m.harvest.nodes.size():
		if m.harvest.nodes[i].tipo == "roca" and not m.harvest.gone.has(i) and not m.harvest.marked.has(i):
			near.append([Vector2(m.harvest.nodes[i].pos.x, m.harvest.nodes[i].pos.z).distance_to(c), i])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var got: int = m.harvest.mark(near.slice(0, 2).map(func(e): return e[1]), true)
	if got > 0: log.append("<!-- día %d: aldea: faltan %d piedras para las obras: el jugador marcó %d rocas -->" % [clock.day, short, got])

## ¿Tiene con qué trabajar el taller y hace falta lo que da? (lo que miraría el jugador en su ficha)
func _craft_ready(id: int, tipo: String, free: Dictionary) -> bool:
	var rc: Dictionary = m.sites.BUILDINGS[tipo].get("taller", {})
	if rc.is_empty() or _own(id) >= 20: return false
	if String(rc.get("de", "")) != "" and int(free.get(String(rc.de), 0)) < int(rc.get("n_de", 1)): return false
	if String(rc.get("con", "")) != "" and int(free.get(String(rc.con), 0)) < int(rc.get("n_con", 1)) + 1: return false
	var cap := {"cantera": 30, "barrero": 10, "aserradero": 14, "horno_tejas": 20, "molino": 10, "panaderia": 12, "tejedor": 6, "sastre": 6, "zapatero": 6}
	return int(free.get(String(rc.a), 0)) < int(cap.get(tipo, 12))

## La leña como un buen jugador (el frío era lo que más mataba en la aldea de muestra: una leñera para
## ocho casas y la leña de las casas en cero en invierno): una leñera cada LENERA_HOMES casas que van a
## quemar leña (homes_count), puesta junto al bosque, de a una y con prioridad.
const LENERA_HOMES := 3
var _firewood_day := -1
## La casa con gente que tiene la leñera más lejos (su posición), o Vector3.INF si no hay casas.
func _worst_served_home(leneras: Array) -> Vector3:
	var out := Vector3.INF
	var worst := -1.0
	for sd in m.sites.sites:
		if not Sites.is_home(sd) or String(sd.estado) != "lista": continue
		var best := INF
		for l in leneras: best = minf(best, Vector2(sd.pos.x - l.pos.x, sd.pos.z - l.pos.z).length())
		if best > worst:
			worst = best
			out = sd.pos
	return out

func _village_firewood() -> void:
	if _firewood_day == clock.day: return
	_firewood_day = clock.day
	# Replantar (6-dic): el jugador prende la casilla en cada leñera y cabaña del leñador, así la zona no se agota
	for sd in _sites_of("lenera") + _sites_of("lenador"):
		if not bool(sd.get("replantar", false)):
			m.sites.set_replant(int(sd.id), true)
			log.append("<!-- día %d: aldea: leña: el jugador prende Replantar en la obra %d -->" % [clock.day, int(sd.id)])
	# La primera leñera la pone _play_harvest (el día 4, con su cupo); recién después, una cada LENERA_HOMES
	# casas. El revisor del 6-dic: en la de muestra (aldea desde el día 2), con 0 casas, maxi(1, …) ponía una
	# el día 2 y _play_harvest otra el 4, sin saber de la primera
	if not jobs_sites.has("lenera"): return
	var homes: int = m.sites.homes_count()
	var leneras := _sites_of("lenera")
	var want_n: int = maxi(1, ceili(float(homes) / float(LENERA_HOMES)))
	if leneras.size() >= want_n: return
	if leneras.any(func(sd): return String(sd.estado) != "lista"): return   # de a una
	# Junto a la casa que tiene la leña más lejos (la investigación del reparto, 6-dic: a unos 30 m por hora de
	# juego, una casa a 97 m de la leñera tardaba seis horas por dos atados; alejarlas de las otras leñeras, como
	# se probó antes, las llevaba lejos de las casas). Con Replantar, compartir árboles con otra no la agota.
	var at := _job_spot("lenera", "arbol", 8, 160, _worst_served_home(leneras))
	if at == Vector3.INF: return
	var keep: String = m.build_tool.tipo
	m.build_tool.tipo = "lenera"
	var id := int(m.build_tool.place_at(at))
	m.build_tool.tipo = keep
	if id < 0: return
	m.sites.set_priority(id, 1)
	log.append("<!-- día %d: aldea: leña: %d casas para %d leñeras: el jugador pone otra (obra %d; leña %d de %d) -->" % [clock.day, homes, leneras.size(), id, int(m.sites.firewood_total(m.stocks)), m.sites.suggested_firewood(homes)])

## ¿Lo guardado no alcanza para un invierno entero con las casas que hay?
func _firewood_short() -> bool:
	var homes: int = m.sites.homes_count()
	if homes <= 0: return false
	return m.sites.winter_days(m.sites.firewood_total(m.stocks), homes) < float(load("res://src/core/clock.gd").DAYS_PER_SEASON)

## La gente, cada mañana (desde el segundo año): lo de comer y la leña primero; peones de sobra para
## las obras; y con lo que queda, los demás por turno (el que menos días tuvo gente, primero), solo los
## que tienen con qué trabajar. Lo que no entra queda sin gente ese día.
func _staff_village() -> void:
	if clock.day < village_from: return
	var day_f: float = float(clock.day)
	var adults: int = m.people.all().filter(func(p): return p.stage(day_f) in ["adulto", "anciano"] and not p.in_cradle).size()
	var season := GameClock_season(clock.day)
	var pending := 0
	for sd in m.sites.sites:
		if m.sites.in_works(sd): pending += 1
	var keep: int = (3 if adults < 10 else clampi(adults / 4, 3, 6)) + (1 if pending >= 3 else 0) + (2 if clock.day <= keep_bonus_until else 0)
	if season == 0 and adults < 10: keep = 2   # la primavera es de la siembra: las obras esperan
	var budget: int = maxi(adults - keep, 0)
	var free: Dictionary = m.stocks.free_all()
	var want: Array = []   # [obra, cupo], lo primero primero
	var k := 0
	var farm_extra: Array = []   # el cuarto labrador de la primavera, después del pescador y la leña
	for sd in _sites_of("granja", true):
		if k == 0 or adults >= 12:
			want.append([int(sd.id), [3, 2, 2, 1][season]])
			if season == 0: farm_extra.append([int(sd.id), 1])
		k += 1
	k = 0
	for sd in _sites_of("pescador", true):
		if k == 0 or adults >= 13: want.append([int(sd.id), 1])
		k += 1
	# El granero y el almacén (5.35): su gente trae la comida y la leña cerca de las casas. Uno en cada uno;
	# dos con 12 adultos o más. Sin esto el reparto los dejaba en 0 (pone en 0 todo puesto que no nombra)
	for tipo in ["granero", "almacen"]:
		for sd in _sites_of(tipo, true): want.append([int(sd.id), 2 if adults >= 12 else 1])
	# La leña (como un buen jugador): desde el verano, o cuando lo guardado no alcanza para un invierno,
	# cada leñera con sus dos hacheros; y si falta, antes que todo, también la granja y el pescador (5.29:
	# así se midió el frío 14 → 2 y 23 → 4; el revisor del 6-dic vio el riesgo de dejar la granja sin gente)
	var wood_short: bool = _firewood_short()
	var wood: Array = []
	for sd in _sites_of("lenera", true): wood.append([int(sd.id), 2 if (season >= 1 or wood_short) and adults >= 6 else 1])
	if wood_short and season >= 1: want = wood + want
	else: want.append_array(wood)
	want.append_array(farm_extra)
	var hurt: bool = m.people.all().any(func(p): return p.sick != "" or p.wounded or p.fallen >= 0.0)
	if hurt:
		for sd in _sites_of("curandera", true): want.append([int(sd.id), 1])
	# Los demás, por turno
	if merchants:   # mercaderes=1 (5.51): el jugador que usa el mercado le pone un mercader a cada puesto, antes que a los oficios de abajo
		for sd in _sites_of("puesto", true):
			if sd.has("mercado_de"): want.append([int(sd.id), 1])
	var pool: Array = []
	for tipo in ["cazador", "lenador", "puesto", "salina", "saladero", "ahumadero", "carbonera", "gallinero", "corral_cabras", "mina_hierro", "horno_metales", "arqueria", "molino", "panaderia", "cantera", "aserradero", "barrero", "horno_tejas", "tejedor", "sastre", "zapatero", "curtiduria", "recolectora", "corral", "curandera"]:
		for sd in _sites_of(tipo, true):
			var id := int(sd.id)
			var ok := true
			match tipo:
				"salina": ok = season != 3 and int(free.get("sal", 0)) < 12
				"saladero": ok = int(free.get("pescado_fresco", 0)) >= 2 and int(free.get("sal", 0)) >= 1
				"curtiduria": ok = int(free.get("piel", 0)) >= 1 and _own(id) < 8
				"ahumadero": ok = int(free.get("carne", 0)) >= 2 or int(free.get("pescado_fresco", 0)) >= 2   # 7-dic: con algo fresco que ahumar
				"gallinero", "corral_cabras": ok = float(sd.get("producto", 0.0)) >= 1.0 or season >= 2 or _own(id) >= 4   # 7-dic: con algo que juntar, desde el otoño el comedero, o leche para el queso
				"carbonera": ok = sd.has("arde_hasta") or int(sd.get("carga", 0)) > 0 or (int(free.get("leña", 0)) >= 4 and _own(id) < 24)   # 7-dic: ardiendo (hay que vigilarla y abrirla), a medio apilar, o con leña libre
				"recolectora": ok = season != 3
				"curandera": ok = not hurt
				"cazador", "lenador", "corral": ok = true
				"puesto": ok = not (merchants and sd.has("mercado_de"))   # ya los puso arriba
				_: ok = _craft_ready(id, tipo, free) and (m.sites.BUILDINGS[tipo].get("yacimiento", "") == "" or int(m.sites.deposits.left_for(sd)) > 0)   # 7-dic: lo agotado, sin gente
			if ok: pool.append([int(staffed.get(id, 0)), pool.size(), id])
	pool.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for e in pool: want.append([int(e[2]), 1])
	var set_to := {}
	for e in want:
		var c: int = mini(int(e[1]), budget)
		budget -= c
		set_to[int(e[0])] = int(set_to.get(int(e[0]), 0)) + c
	var changed := false
	for sd in m.sites.sites:
		if String(sd.estado) != "lista" or int(m.sites.BUILDINGS[sd.tipo].get("puestos", 0)) <= 0: continue
		var c: int = int(set_to.get(int(sd.id), 0))
		if int(sd.get("cupo", 0)) != c or bool(sd.get("auto", true)):
			m.sites.set_cupo(int(sd.id), c)
			changed = true
	if changed: m.people_sim.jobs_dirty = true

## La gente del almacén y el granero (5.35), hora a hora: cuánto trabaja (trae) y cuánto espera, y por qué
## (lo que dice su plan). Solo lee; sale al final (ALMACENEROS).
var keeper_hours := {}   ## tipo → {trabaja, espera, motivos: {texto → horas}}
func _count_keepers() -> void:   # a toda hora: de noche también trabajan (la noche es solo visual, 7-dic)
	for p in m.people.all():
		if int(p.job) < 0: continue
		var sd: Dictionary = m.sites.get_site(int(p.job))
		if sd.is_empty() or not Storage.is_store(sd): continue
		var tipo := String(sd.tipo)
		if not keeper_hours.has(tipo): keeper_hours[tipo] = {"trabaja": 0, "espera": 0, "motivos": {}}
		var why := String(p.why[0][0]) if p.why.size() > 0 and p.why[0] is Array else "?"
		if why == "oficio": keeper_hours[tipo].trabaja += 1
		elif why == "puesto":
			keeper_hours[tipo].espera += 1
			var st: Dictionary = p.current_step()
			var txt := String(st.get("que", "?")).get_slice(":", 1).strip_edges() if ":" in String(st.get("que", "")) else String(st.get("que", "?"))
			keeper_hours[tipo].motivos[txt] = int(keeper_hours[tipo].motivos.get(txt, 0)) + 1
		else: keeper_hours[tipo]["otra cosa"] = int(keeper_hours[tipo].get("otra cosa", 0)) + 1

## La campana: con el aviso de los lobos, el jugador la toca; a la hora y media dice "ya pasó".
func _village_bell() -> void:
	var hour_n: int = int(clock.day) * 24 + int(clock.hour)
	if hour_n != _village_hour_n:   # de hora en hora: lo más que tuvo cada edificio en sus pilas
		_village_hour_n = hour_n
		for sd in m.sites.sites:
			if String(sd.estado) == "lista": pile_max[int(sd.id)] = maxi(int(pile_max.get(int(sd.id), 0)), _own(int(sd.id)))
		_count_keepers()
	if not wolf_news and bell_until < 0.0: return
	var now_h: float = float(clock.day) * 24.0 + clock.hour
	var bells := _sites_of("campana", true)
	if bells.is_empty():
		wolf_news = false
		return
	var bid := int(bells[0].id)
	if wolf_news:
		wolf_news = false
		if not m.sites.ringing(bid):
			m.sites.set_ringing(bid, true)
			bell_until = now_h + 1.5
			bell_rings += 1
			log.append("<!-- día %d %s: aldea: lobos a la vista: el jugador toca la campana -->" % [clock.day, _hhmm(clock.hour)])
	elif now_h >= bell_until:
		bell_until = -1.0
		if m.sites.ringing(bid): m.sites.set_ringing(bid, false)

## Las calles: la principal y, hecha esa, los dos ramales de la que cruza. Una por día.
func _trace_streets() -> void:
	if street.is_empty() or street.has("nada"): return
	var tool = m.road_tool
	var todo: Array = [["principal", street.a, street.a + street.dir * STREET_LEN]]
	if "principal" in street_ids:
		for side in [1.0, -1.0]: todo.append(["ramal%d" % int(side), street.c, street.c + street.perp * float(side) * BRANCH_LEN])
	for e in todo:
		if String(e[0]) in street_ids or clock.day - int(street_tries.get(String(e[0]), -99)) < 2: continue
		var a0: Vector3 = e[1]
		var b0: Vector3 = e[2]
		var dir0 := (b0 - a0).normalized()
		var w := ""
		var rid := -1
		for trim in [[0.0, 0.0], [5.0, 0.0], [10.0, 0.0], [0.0, 10.0], [10.0, 10.0], [16.0, 0.0], [0.0, 22.0], [16.0, 22.0]]:   # entera o recortando las puntas
			if rid >= 0: break
			var a1: Vector3 = a0 + dir0 * float(trim[0])
			var b1: Vector3 = b0 - dir0 * float(trim[1])
			var sa: Dictionary = tool.snap_at(a1) if String(e[0]) != "principal" and float(trim[0]) == 0.0 else {"tipo": "", "pos": a1}   # los ramales salen de la principal (un cruce)
			var ctrl: Array = [sa.pos, b1]
			var ends: Array = [sa if String(sa.tipo) != "" else {}, {}]
			var path: PackedVector3Array = m.roads.curve(ctrl)
			w = String(tool.check(path, ends)) if path.size() >= 2 else "muy corta"
			if w != "": continue
			rid = int(tool.place(ctrl, ends))
			if rid >= 0:
				street_ids.append(String(e[0]))
				log.append("<!-- día %d: aldea: el jugador trazó la calle (%s), %d m -->" % [clock.day, String(e[0]), roundi(m.roads.length_of(path))])
		if rid < 0:
			street_tries[String(e[0])] = clock.day
			var near: PackedStringArray = []   # qué la pisa: lo que queda a menos de su radio más el medio ancho del camino
			for sd in m.sites.sites:
				var ab := Vector2(b0.x - a0.x, b0.z - a0.z)
				var ap := Vector2(sd.pos.x - a0.x, sd.pos.z - a0.z)
				var u := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
				var d := (ap - ab * u).length()
				if d < float(m.sites.radius_of(sd)) + 1.8: near.append("%s %d a %.1f m (radio %.1f)" % [String(sd.tipo), int(sd.id), d, float(m.sites.radius_of(sd))])
			log.append("<!-- día %d: aldea: la calle (%s) no se pudo trazar: %s · cerca: %s -->" % [clock.day, String(e[0]), w, ", ".join(near) if not near.is_empty() else "nada"])
		return

const CRAFT_REACH: float = 40.0   ## "a mano": la pila de lo que pide a no más de tantos metros del taller

## ¿Pudo trabajar hoy el taller? Lo que mira el que trabaja ahí (Decider, Crafts.wait_why; acá a mano, sin
## tipos del juego: regla 8): lo que pide, libre en la pila más cerca, y la leña del horno (la guardada o
## libre en una pila); además, que lo que pide esté a mano (a CRAFT_REACH m). Antes contaba la arcilla del
## barrero a 123 m como "a mano" y no miraba la leña. La pila llena no cuenta acá (no es "sin lo que pide").
func _could_work(sd: Dictionary) -> bool:
	var info: Dictionary = m.sites.BUILDINGS[sd.tipo]
	if bool(info.get("curte", false)):   # la curtiduría: una piel de la pila del cazador
		var hp: int = m.stocks.pile_of("piel", sd.pos)
		return hp >= 0 and sd.pos.distance_to(m.stocks.piles[hp].uso) <= CRAFT_REACH
	if not info.has("taller"): return true
	for rc in info.get("recetas", [info.taller]):   # con varias (el ahumadero: carne y pescado), alcanza con que ande una
		if _could_craft(sd, rc): return true
	return false

func _could_craft(sd: Dictionary, rc: Dictionary) -> bool:
	if rc.is_empty() or String(rc.get("de", "")) == "": return true   # la cantera y el barrero: no piden nada
	var src: int = m.stocks.pile_of(String(rc.de), sd.pos)
	if src < 0 or m.stocks.free_of(src) < int(rc.get("n_de", 1)) or sd.pos.distance_to(m.stocks.piles[src].uso) > CRAFT_REACH: return false
	if String(rc.get("con", "")) != "" and int(sd.get("combustible", 0)) < int(rc.get("n_con", 1)):   # el horno sin leña adentro: leña libre en alguna pila
		var fp: int = m.stocks.pile_of(String(rc.con), sd.pos)
		if fp < 0 or m.stocks.free_of(fp) <= 0: return false
	return true

## Lo de cada día de la aldea: quién amaneció con gente y con qué trabajar, por qué llega o no llega
## gente, las cuentas de los bienes nuevos y la velocidad (que la corrida siga siendo fiel).
func _village_day() -> void:
	var day_f: float = float(last_day)
	for sd in m.sites.sites:
		var id := int(sd.id)
		if String(sd.estado) != "lista" or not m.people.all().any(func(p): return p.job == id): continue
		staffed[id] = int(staffed.get(id, 0)) + 1
		if _could_work(sd): could[id] = int(could.get(id, 0)) + 1
	for p in m.people.all():
		if p.home >= 0: lived[p.home] = true
	var adults: int = m.people.all().filter(func(p): return p.stage(day_f) in ["adulto", "anciano"] and not p.in_cradle).size()
	var beds: int = int(m.arrivals_run.free_beds()) if "arrivals_run" in m and m.arrivals_run != null else -1
	var food_d: float = float(m.arrivals_run.food_days(3)) if beds >= -1 and "arrivals_run" in m and m.arrivals_run != null else -1.0
	var pending := 0
	for sd in m.sites.sites:
		if m.sites.in_works(sd): pending += 1
	gate_log.append([last_day, int(m.people.count()), adults, beds, food_d])
	var unburied: int = m.people_sim.deaths.unburied().size() if m.people_sim.deaths else 0
	max_unburied = maxi(max_unburied, unburied)
	log.append("<!-- día %d: aldea: gente %d (adultos %d) · camas libres %d · comida para %.1f días con una familia más · obras en marcha %d · edificios %d · sin enterrar %d · a ×%d -->" % [last_day, int(m.people.count()), adults, beds, food_d, pending, m.sites.sites.size(), unburied, int(speed_now)])
	# Las cuentas de los bienes nuevos: pilas + manos + lo entregado a las obras + lo gastado = lo que había + lo hecho
	for kind in VILLAGE_GOODS:
		var hands := 0
		for p in m.people.all():
			if p.carry == kind: hands += p.carry_n
		var now_n: int = int(m.stocks.amount(kind)) + hands + int(m.sites.delivered(kind)) + int(m.stocks.used.get(kind, 0)) + int(m.stocks.spoiled_items.get(kind, 0))   # lo arruinado a la intemperie también (10-dic)
		var made: int = int(start_amt.get(kind, 0)) + int(m.stocks.produced.get(kind, 0))
		if now_n != made: _fail("%s no cuadra: %d (pilas %d, manos %d, obras %d, gastado %d, arruinado %d) contra %d hechos" % [kind, now_n, int(m.stocks.amount(kind)), hands, int(m.sites.delivered(kind)), int(m.stocks.used.get(kind, 0)), int(m.stocks.spoiled_items.get(kind, 0)), made])
	# La velocidad: con más gente cada cuadro tarda más; por debajo de 24 cuadros por segundo a ×30 cada
	# cuadro salta más de 1,2 s de juego y la simulación deja de ser fiel (medido: ×120 daba otras muertes)
	var secs := (Time.get_ticks_msec() - day_t0) / 1000.0
	var fps := day_frames / maxf(secs, 0.001)
	var fit := clampf(fps * 1.05, 8.0, speed)   # la que mantiene ~1 s de juego por cuadro (como la partida de base: ×30 a 28 cuadros por segundo)
	if not fixed_step and absf(fit - speed_now) > 2.0:   # con paso fijo cada cuadro avanza lo mismo: no hace falta
		log.append("<!-- día %d: aldea: %.0f cuadros por segundo a ×%d: la velocidad pasa a ×%d -->" % [last_day, fps, int(speed_now), int(fit)])
		speed_now = fit
		clock.set_speed(speed_now)
	var built_n: int = m.sites.sites.filter(func(x): return String(x.estado) == "lista").size()   # la partida, guardada en su mejor momento (la gente y lo construido): para las fotos
	if int(m.people.count()) * 3 + built_n >= best_score:
		best_score = int(m.people.count()) * 3 + built_n
		best_day = last_day
		m.partidas.save_to("aldea")
		var types := {}
		for sd in m.sites.sites: types[String(sd.tipo)] = true
		best_print = "gente=%d edificios=%d caminos=%d raciones=%d tipos=%d" % [int(m.people.count()), m.sites.sites.size(), m.roads.roads.size(), int(m.stocks.total()), types.size()]
	var f := FileAccess.open(OUT + "registro.md", FileAccess.WRITE)   # cada día: una corrida larga que se corta no pierde todo
	if f:
		f.store_string("\n".join(log) + "\n\n(en curso: día %d)\n" % last_day)
		f.close()

## El informe de la aldea: de cada edificio, si funcionó, si no le tocó o si falló.
func _village_report() -> void:
	var st: Dictionary = m.people_sim.stats
	var rows: PackedStringArray = []
	var summary := {"funcionó": 0, "no le tocó": 0, "FALLÓ": 0, "sin terminar": 0, "no se puso": 0, "no aplica": 0}
	for tipo in m.sites.BUILDINGS.keys():
		var all := _sites_of(String(tipo))
		var done := _sites_of(String(tipo), true)
		var info: Dictionary = m.sites.BUILDINGS[tipo]
		var state := ""
		var detail := ""
		var days_staffed := 0
		var days_could := 0
		var piles := 0
		for sd in done:
			days_staffed += int(staffed.get(int(sd.id), 0))
			days_could += int(could.get(int(sd.id), 0))
			piles += int(pile_max.get(int(sd.id), 0))
		var made: int = int(st.get("hecho_" + String(tipo), 0))
		if all.is_empty():
			state = "no se puso"
			detail = String(lot_fails.get(String(tipo), "no llegó su turno en el plan"))
		elif done.is_empty():
			state = "sin terminar"
			detail = "%.0f %%" % (float(m.sites.progress(int(all[0].id))) * 100.0)
		else:
			match String(tipo):
				"fosa":
					state = "no aplica"
					detail = "es para los asaltantes, que todavía no existen; se levantó"
				"choza":
					var lived_n := 0
					var lived_any: Dictionary = lived
					var levels := {1: 0, 2: 0, 3: 0}
					for sd in done:
						var hid := int(sd.id)
						if lived_any.has(hid): lived_n += 1
						levels[int(m.sites.level_of(sd))] = int(levels[int(m.sites.level_of(sd))]) + 1
					state = "funcionó" if lived_n > 0 else "no le tocó"
					detail = "%d tuvieron gente · chozas %d, casas %d, de piedra %d · mejoras pedidas %d" % [lived_n, levels[1], levels[2], levels[3], upgrades_asked]
				"pozo":
					var sips: int = int(st.get("tragos_pozo", 0)) + int(st.get("tragos_casa_pozo", 0))
					state = "funcionó" if sips > 0 else "no le tocó"
					detail = "%d tragos de agua de pozo" % sips
				"puesto":
					state = "funcionó" if int(st.get("deliveries", 0)) > 0 else ("no le tocó" if days_staffed == 0 else "FALLÓ")
					detail = "%d repartos a las casas · %d días con mercader" % [int(st.get("deliveries", 0)), days_staffed]
					var by_r: PackedStringArray = []   # los del área (5.51): cuántos repartió cada rubro
					for r in Marketplace.RUBROS:
						var k: int = int(m.people_sim.stats.get("repartos_" + r, 0))
						var n_r := done.filter(func(x): return String(x.get("rubro", "")) == r).size()
						if n_r > 0 or k > 0: by_r.append("%s %d (%d repartos)" % [Marketplace.RUBRO_NAME.get(r, r), n_r, k])
					if not by_r.is_empty(): detail += " · por rubro: " + ", ".join(by_r)
				"mercado":   # el área (5.51): no tiene gente propia; trabaja por sus puestos
					var opened := done.filter(func(x): return bool(x.get("abierto", false)))
					var n_st := 0
					for mk in opened: n_st += m.sites.stalls_of_market(int(mk.id)).size()
					state = "funcionó" if not opened.is_empty() and int(st.get("deliveries", 0)) > 0 else ("no le tocó" if opened.is_empty() else "FALLÓ")
					var ps: Dictionary = m.people_sim.stats
					detail = "%d área%s abierta%s con %d puestos (la gente y los repartos van en la fila del puesto) · cambios de rubro %d, pedidos %d, abandonados %d" % [opened.size(), "" if opened.size() == 1 else "s", "" if opened.size() == 1 else "s", n_st,
						int(ps.get("rubro_cambios", 0)), int(ps.get("rubro_pedidos", 0)), int(ps.get("rubro_abandonados", 0))]
				"campana":
					state = "funcionó" if bell_rings > 0 else "no le tocó"
					detail = "sonó %d veces" % bell_rings if bell_rings > 0 else "no hubo lobos a la vista"
				"cementerio":
					var graves := 0
					for sd in done: graves += int((sd.get("tumbas", {}) as Dictionary).size())
					state = "funcionó" if graves > 0 else "no le tocó"
					detail = "%d tumbas con alguien en %d cementerio%s (%d muertes en la partida; lo más que hubo sin enterrar: %d)" % [graves, done.size(), "" if done.size() == 1 else "s", deaths.size(), max_unburied]
				"curandera":
					var seen: int = int(st.get("atendidos", 0)) + int(st.get("curados", 0)) + int(st.get("sanados", 0))
					state = "funcionó" if seen > 0 or int(st.get("hierbas", 0)) > 0 else ("no le tocó" if days_staffed < 3 else "FALLÓ")
					detail = "atendidos %d, curados %d, sanados %d, hierbas juntadas %d · %d días con gente" % [int(st.get("atendidos", 0)), int(st.get("curados", 0)), int(st.get("sanados", 0)), int(st.get("hierbas", 0)), days_staffed]
				"corral":
					var housed := 0
					if "oxen" in m and m.oxen != null:
						for ox in m.oxen.oxen:
							if int(ox.get("corral", -1)) >= 0: housed += 1
					state = "funcionó" if int(st.get("oxen", 0)) > 0 or housed > 0 else "no le tocó"
					detail = "%d bueyes viven en él · %d arrastres (salen cuando a una obra le faltan 6 troncos o piedras) · %d días con boyero" % [housed, int(st.get("oxen", 0)), days_staffed]
				"deposito", "granero":
					state = "funcionó" if piles > 0 else "no le tocó"
					detail = "lo más que guardó: %d" % piles
				_:
					var crafted := info.has("taller")
					if piles > 0 or made > 0: state = "funcionó"
					elif days_staffed == 0: state = "no le tocó"
					elif crafted and days_could < 2: state = "no le tocó"
					elif days_staffed >= (14 if String(tipo) == "granja" else 3): state = "FALLÓ"   # la granja tarda: lo sembrado crece seis días o más
					else: state = "no le tocó"
					detail = "%d días con gente%s · lo más que tuvo en su pila: %d%s" % [days_staffed, (" (%d con lo que pide a mano)" % days_could) if crafted else "", piles, (" · hizo %d" % made) if crafted else ""]
					if state == "no le tocó": detail += " · " + ("nunca tuvo gente" if days_staffed == 0 else ("sin lo que pide" if crafted and days_could < 2 else "pocos días"))
		summary[state] = int(summary.get(state, 0)) + 1
		if state == "FALLÓ": _fail("%s: con gente %d días y no dio nada (%s)" % [info.nombre, days_staffed, detail])
		rows.append("| %s | %d | %d | %s | %s |" % [info.nombre, all.size(), done.size(), state, detail])
	log.append("## La aldea, edificio por edificio\n| Edificio | Puestos | Terminados | Estado | Detalle |\n|---|---|---|---|---|\n" + "\n".join(rows) + "\n")
	var parts: PackedStringArray = []
	for k in summary:
		if int(summary[k]) > 0: parts.append("%s %d" % [k, int(summary[k])])
	log.append("**De %d tipos de edificio: %s.**\n" % [m.sites.BUILDINGS.size(), ", ".join(parts)])
	# La gente y lo que la deja crecer
	var first: Array = gate_log[0] if not gate_log.is_empty() else [0, 0, 0, 0, 0.0]
	var top := 0
	for g in gate_log: top = maxi(top, int(g[1]))
	var no_beds := 0
	var no_food := 0
	for g in gate_log:
		if int(g[3]) < 2: no_beds += 1
		elif float(g[4]) < 5.0: no_food += 1
	log.append("## La gente\nEmpezaron %d; lo más que hubo, %d; al final %d. Días sin camas libres para una familia: %d; con camas pero sin comida para cinco días: %d (de %d días medidos). Nacidos %d, familias llegadas por mar %d, muertos %d, se fueron %d.\n" % [int(first[1]), top, int(m.people.count()), no_beds, no_food, gate_log.size(),
		born_n, boats_n, deaths.size(), int(st.get("left", 0))])
	var made_all: PackedStringArray = []
	for k in m.stocks.produced: made_all.append("%s %d" % [k, int(m.stocks.produced[k])])
	log.append("## Lo que se hizo en toda la partida\n%s\nVestidos (se pusieron algo): %d · abrigos curtidos: %d · salado: %d · leña al horno: %d · piedra a los caminos: %d\n" % [", ".join(made_all), int(st.get("vestidos", 0)), int(st.get("abrigos", 0)), int(st.get("salted", 0)), int(st.get("fuel", 0)), int(st.get("road_stone", 0))])
	log.append("## Las calles\nPlaneada: %s. Trazadas: %s. Lotes usados: %d de %d.\n" % ["sí" if not street.is_empty() and not street.has("nada") else "no hubo por dónde", ", ".join(street_ids) if not street_ids.is_empty() else "ninguna", lots.filter(func(l): return bool(l.usado)).size(), lots.size()])
	# La huella, para comparar con la partida cargada (la sonda de las fotos)
	var by_type := {}
	for sd in m.sites.sites: by_type[String(sd.tipo)] = int(by_type.get(String(sd.tipo), 0)) + 1
	print("ALDEA_HUELLA gente=%d edificios=%d caminos=%d raciones=%d tipos=%d" % [int(m.people.count()), m.sites.sites.size(), m.roads.roads.size(), int(m.stocks.total()), by_type.size()])
	print("ALDEA: %s" % ", ".join(parts))
	log.append("Partida guardada en la ranura «aldea» de las sondas en su mejor momento: el día %d.\n" % best_day)
	print("ALDEA_MEJOR_DIA %d · ALDEA_HUELLA_GUARDADA %s" % [best_day, best_print])

## La aldea de muestra (muestra=1): lo que le da al jugador manos y tiempo para armar todo. No es la
## partida de supervivencia (esa es aldea=1, que arranca como siempre): más provisiones que duran, troncos
## y piedra para las primeras obras, semilla para varios campos de cada cosa y siete parejas que llegan en
## bote, una por día (por el camino de siempre: el aviso, el bote, la playa).
func _showcase_start() -> void:
	for e in [["galleta", 1900], ["pescado", 900], ["queso", 300]]: m.stocks.deposit(String(e[0]), int(e[1]))   # la despensa llena: lo que se mide acá es que cada cosa funcione, no si la aldea se alimenta sola (eso lo mide aldea=1, y no llega: 5.25)
	m.stocks.deposit("piedra", 40)
	m.stocks.deposit("madera", 60)
	m.stocks.harvested("madera", 60)   # los troncos se cuentan desde lo talado
	for k in ["nabo", "habas", "trigo"]: m.stocks.seeds[k] = float(m.stocks.seeds.get(k, 0.0)) + 40.0
	log.append("<!-- día %d: muestra: el jugador arranca con 3.100 raciones de más, 60 troncos, 40 piedras y semilla para varios campos; llegan siete parejas en bote -->" % clock.day)
	_showcase_boats()

func _showcase_boats() -> void:
	if boats_sent >= 7 or not "arrivals_run" in m or m.arrivals_run == null: return
	var ar = m.arrivals_run.arrivals
	if ar == null or not (ar.pending as Dictionary).is_empty(): return
	if (m.arrivals_run.landing() as Dictionary).is_empty():
		if boats_sent == 0: log.append("<!-- día %d: muestra: no hay playa a la que llegar: nadie viene por mar -->" % clock.day)
		boats_sent = 99
		return
	boats_sent += 1
	ar.pending = {"day": int(clock.day) + 1, "size": 2, "seed": 7000 + boats_sent * 131 + int(root.get_node("/root/Game").seed)}
