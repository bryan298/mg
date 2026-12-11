class_name Decider
extends RefCounted
## Qué hace una persona cuando termina lo que estaba haciendo (puro, con tests; ver
## docs/ALDEANOS.md, 3.3). Puntúa cada opción, se queda con la mejor y arma su plan. Guarda
## el porqué (las opciones con su puntaje) para la carta del aldeano.
##
## Las opciones (paso 8.1), cada una con su curva:
##   - comer, tomar agua: suben con el hambre y la sed (y a la hora de comer dan ganas);
##   - dormir: cansado, a cualquier hora; en su cama si la tiene cerca (o con frío), si no donde está;
##   - cosechar lo que marcó el jugador (paso 9.1): talar, picar o juntar bayas, y traerlo a su
##     pila. Lo hacen los peones (adultos y ancianos sin puesto);
##   - las obras que puso el jugador (paso 9.2): llevarles material de las pilas y, con todo
##     entregado, levantarlas. Van primero que cosechar (sin material no se termina nada);
##   - su puesto (paso 9.3): quien trabaja en un edificio de oficio (leñador, recolectora) junta
##     lo de la zona de su edificio y lo deja en su pila; no hace trabajos de peón. Si en su zona
##     no queda nada, espera en su puesto y lo dice (lo más criticado de Farthest Frontier es la
##     gente que no trabaja sin que el juego diga por qué);
##   - la plaza (paso 8.2, "atardecer: plaza" del día típico del GDD): al atardecer el trabajo pesa
##     menos (salvo al trabajador) y los que terminaron se juntan en ronda en el medio del
##     campamento; el sociable, antes y más rato;
##   - abastecer su casa (paso 11a): con poca leña en su choza, va a buscar a la pila y la guarda;
##     con frío afuera, antes;
##   - esperar en el campamento: lo que hace quien no tiene nada que hacer.
## Como en Manor Lords y Farthest Frontier, la gente sola solo cuida lo suyo (comer, tomar,
## dormir). Lo demás lo MANDA EL JUGADOR (obras, marcas, puestos: paso 9): nadie pasea ni
## deambula por su cuenta (el paseo del 7.1 se sacó el 3-dic, a pedido del usuario).
## Lo urgente gana solo por su puntaje: con mucha hambre o sed nada lo supera. Lo que no se
## puede (no queda comida, no hay carpa ni agua) no entra.
const OPTION_NAMES := {"comer": "comer", "beber": "tomar agua", "dormir": "dormir", "cosechar": "cosechar lo marcado",
	"acarrear": "llevar material a una obra", "construir": "construir una obra", "campamento": "esperar en el campamento",
	"oficio": "trabajar en su puesto", "puesto": "esperar en su puesto",
	"abrigarse": "calentarse adentro", "plaza": "juntarse en la plaza", "abastecer": "llevar leña a su casa",
	"despensa": "llenar la despensa de su casa", "agua": "traer agua a su casa", "casa": "esperar en su casa",
	"granero": "llevar comida al granero", "enterrar": "enterrar a un muerto", "tumba": "ir a la tumba", "guardar_cama": "hacer cama (está enfermo)", "apisonar": "apisonar un camino", "piedra_camino": "llevar piedra a un camino"}
const JOB_SCORE: float = 0.6       ## su puesto: antes que los trabajos de peón, después del hambre o la sed fuertes
const JOB_IDLE_SCORE: float = 0.42 ## sin nada en su zona: espera en su puesto (no se va a hacer de peón)
## Lo de peón que hace el que ayuda desde su puesto (10-dic, helper_below_needs)
const HELPER_TASKS := ["cosechar", "acarrear", "construir", "apisonar", "piedra_camino", "enterrar"]
const PLANT_SCORE: float = 0.43    ## replantar (6-dic): apenas antes que esperar; la leña, la despensa y el agua de su casa van antes (el revisor del 6-dic: con JOB_SCORE plantaba con la casa en dos atados y −3°)
const WATER_FIRST_M: float = 15.0  ## con sed fuerte, el agua va antes que la comida si queda tantos metros más cerca
const AT_HAND_M: float = 25.0      ## lo que queda tan cerca que comerlo o tomarlo son minutos (at_hand_first, 10-dic)
const WELL_SPOT_M: float = 2.5     ## del punto del agua al lugar donde se para a sacar el balde, como mucho (los de alrededor del pozo)
const HAUL_SCORE: float = 0.56     ## llevar material: un poco antes que cosechar
const BUILD_SCORE: float = 0.57    ## construir lo que ya tiene todo: antes que llevar más
const HARVEST_SCORE: float = 0.55  ## cosechar: por encima de esperar, por debajo del hambre o la sed fuertes
const ROAD_SCORE: float = 0.54     ## apisonar un camino (13a): lo pidió el jugador, pero después de cosechar, acarrear y construir
const ROAD_PRIORITY: float = 0.04  ## con prioridad (13d): antes que cosechar, acarrear y construir lo normal (0,58), pero no antes que una obra con prioridad (0,59 y 0,6: el revisor; las casas del invierno van primero)
const RESCUE_SCORE: float = 0.97   ## levantar a un caído (12c): le gana a todo, también a dormir, menos al hambre o la sed fuertes (la queja de Farthest Frontier: los heridos quedan en el suelo)
const RESCUE_MAX: float = 180.0    ## m: va a levantar a un caído hasta esta distancia
const RESCUE_CLEAR: float = 20.0   ## no va si hay un lobo despierto a menos de esto del caído (más que lo que ve un lobo de día)
const REST_SCORE: float = 0.8      ## herido, a la cama
const WEAR_SCORE: float = 0.5      ## ir a buscar un abrigo de piel (12e): antes que esperar, después de trabajar
const WEAR_SCORE_COLD: float = 0.65 ## en otoño e invierno, antes que trabajar
const REST_BELOW: float = 40.0     ## con menos vida que esto
const SICK_REST_SCORE: float = 0.6 ## enfermo (12f): a hacer cama; antes que todo lo demás, menos comer y tomar con hambre o sed, curarse y dormir
const SICK_REST_S: float = 60.0    ## s de juego en cama por vez (tres horas): después se levanta a ver si come o toma
const SICK_OPTIONS := ["comer", "beber", "dormir", "abrigarse", "abastecer", "casa", "campamento", "curarse", "reposar", "guardar_cama"]   ## lo único que hace un enfermo (la leña de su casa, solo vacía y con frío)

## {plan, why, reserve}. `ctx`: {hour, camp, from (dónde está), taken (los lugares de los
## demás: donde están parados o adonde van), stocks (las pilas), water ([{uso, mira, nombre}]:
## el pozo y los lagos), tent (la entrada de su carpa), harvest (lo marcado para cosechar),
## day}. `reserve_node`: lo marcado que hay que reservarle (-1 si nada). `reserve`: la pila de la que hay que reservarle una ración (-1 si
## ninguna). El azar es el de la persona (se guarda).
static func choose(p: Person, ctx: Dictionary) -> Dictionary:
	var wood_first := false   # su casa sin leña no calienta y buscarla le gana a abrigarse (abajo: abrigarse no le vuelve a ganar tras el tope del hambre)
	var hour: float = ctx.get("hour", 12.0)
	# La noche es solo visual (decisión del usuario, 7-dic): se trabaja, se caza y se camina igual de día y de noche.
	# Lo que es de verdad de noche mira el reloj: la sal no se seca y los lobos rondan (`dark`).
	var dark := GameClock.is_night_hour(hour)
	var wolves_out := WildlifeRun.roams(hour)   # los lobos ya recorren su territorio (desde las 19: fase 6 de Gemini, 8-dic)
	var camp: Vector3 = ctx.get("camp", Vector3.ZERO)
	var from: Vector3 = ctx.get("from", camp)
	var taken: Array = ctx.get("taken", [])
	var stocks: Stocks = ctx.get("stocks")
	var water: Array = ctx.get("water", [])
	var tent: Vector3 = ctx.get("tent", Vector3.INF)
	# La comida al alcance (10a, como Farthest Frontier): primero DÓNDE (la despensa de su casa si
	# tiene y no queda mucho más lejos que la pila) y después QUÉ (lo que menos comió de lo que hay
	# ahí). Al revés iba a la pila por queso con la casa llena de galleta.
	var home: Dictionary = ctx.get("home", {})
	var ctx_s: Sites = ctx.get("sites")
	var pantry: Dictionary = ctx_s.pantry_free_all(int(home.id)) if ctx_s and Sites.is_home(home) else {}
	# Con frío, de las pilas cerca (near_foods): seis horas yendo por pescado con helada mataban (el reparto, 6-dic).
	# Con buen tiempo, de todas: la variedad y lo que antes se pudre (sonda_pudre: el pescado de la costa)
	var cold_out := float(ctx.get("air", 15.0)) < PeopleBalance.HOME_COLD_C
	var food := Needs.preferred_food(p.meals, near_foods(stocks, from, ctx) if cold_out else usable_foods(stocks, from, ctx), stocks.free_by_kind()) if stocks else ""
	# Lo de lejos (a más de MEAL_FAR_M), solo si se pudre pronto: si no, lo de cerca
	if stocks and food != "" and not cold_out:
		var fi := food_pile(stocks, food, from, ctx)
		var perishes: bool = fi >= 0 and Storage.urgency(stocks.piles[fi]) > 0.0   # lo que se pudre pronto sí se va a buscar (si no, se pierde: sonda_pudre)
		if fi >= 0 and from.distance_to(stocks.piles[fi].uso) > PeopleBalance.MEAL_FAR_M and not perishes:
			food = Needs.preferred_food(p.meals, near_foods(stocks, from, ctx), stocks.free_by_kind())
	# Con hambre fuerte, lo más CERCA y no lo más variado (las reglas vigiladas, 5-dic: una se murió de hambre
	# con 167 raciones en las pilas yendo cinco horas a buscar bayas, que eran lo que menos había comido)
	if stocks and Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT:
		var near := nearest_food(stocks, from, ctx)
		if near != "": food = near
	# Sin ninguna otra cosa, la reserva (el grano del molino, lo de los animales: FoodReserve) es lo último que se come, con
	# cualquier hambre (el revisor del 10-dic: solo con hambre fuerte, la gente oscilaba en 25 al lado del grano)
	food = last_resort_food(stocks, from, ctx, food)
	var eat_home := false
	if not pantry.is_empty():
		var pile_i := food_pile(stocks, food, from, ctx) if food != "" else -1
		if pile_i < 0 or eat_at_home(from, Sites.door_of(home), stocks.piles[pile_i].uso):
			eat_home = true
			food = Needs.preferred_food(p.meals, pantry.keys(), pantry)
	# Sin comida libre en las pilas ni en casa: de lo que guarda el puesto de mercado más cerca (10·4;
	# el pulido del mercado: si no, se pasaba hambre al lado del puesto lleno)
	var eat_stall := {}
	if food == "" and not eat_home and ctx_s:
		eat_stall = Market.stall_to_eat(ctx_s, from, float(ctx.get("now", 0.0)))
		if not eat_stall.is_empty():
			var there := ctx_s.pantry_free_all(int(eat_stall.id))
			food = Needs.preferred_food(p.meals, there.keys(), there)
	# El agua de la casa (10b): primero DÓNDE, como la comida
	var home_water := ctx_s.water_free(int(home.id)) if ctx_s and Sites.is_home(home) else 0
	var drink_home := false
	if home_water > 0:
		var w0: Dictionary = nearest_water(water, from) if not water.is_empty() else {}
		drink_home = w0.is_empty() or eat_at_home(from, Sites.door_of(home), w0.uso)
	# El que vive aparte (10c: su casa a más de NEIGHBOR_M del campamento, cerca de su trabajo lejos)
	# espera en su casa y no va a la plaza: si no, caminaba medio día para no hacer nada
	var apart := lives_apart(tent, camp) and Sites.is_home(home)
	# El frío lejos de casa (fase 15 de Gemini, R-08; el usuario eligió la opción B, 9-dic). `back`: su refugio, si calienta
	# (en la manta con helada volver no lo salva: como PeopleSim._urgent). Con el calor justo para volver, a calentarse
	# (`far_cold`, la emergencia del helado, que PeopleSim._freezing corta igual); y de lo que pidió el jugador no elige lo
	# que queda tan lejos que no le alcanzaría para ir y volver (`cant_return`): hace lo de más cerca, o se queda.
	var air0 := float(ctx.get("air", 15.0))
	var weather0: Dictionary = ctx.get("weather", {})
	var now_d0 := float(ctx.get("day", 1)) + hour / 24.0
	var back: Vector3 = tent if tent != Vector3.INF and warms_there(air0, home, weather0, p.traits) else Vector3.INF
	var far_cold := back != Vector3.INF and not returns_from(p, air0, weather0, now_d0, from, from, back)
	var cant_return := func(q: Vector3) -> bool: return back != Vector3.INF and not returns_from(p, air0, weather0, now_d0, from, q, back)
	var cant_route := func(pts: Array) -> bool: return back != Vector3.INF and not returns_via(p, air0, weather0, now_d0, [from] + pts, back)
	var job_cold := ""   # su puesto, si hoy no va por la helada (el aviso lo da PeopleSim)
	var scores := {
		"comer": eat_score(p, hour) if food != "" else 0.0,
		"beber": drink_score(p, hour) if not water.is_empty() or drink_home else 0.0,
		"dormir": sleep_score(p),   # (sin cama también: duerme donde esté)
		"abrigarse": shelter_score(p, float(ctx.get("air", 15.0)), home, ctx.get("weather", {}), far_cold) if tent != Vector3.INF else 0.0,
	}
	# Dónde comería y dónde tomaría: para el trago primero (abajo) y para lo de a mano antes de volver (at_hand_first). Solo
	# cuando hace falta: buscar la pila es caro y se decide a cada rato.
	var thirsty := Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT
	var hungry := Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT
	var water_first := float(scores.comer) > float(scores.beber) and float(scores.beber) > 0.0 and thirsty
	var hand_case := far_cold and Needs.value(p, Needs.WARMTH) >= PeopleBalance.FREEZING and (thirsty or hungry)
	var meal_food_at := Vector3.INF
	var meal_water_at := Vector3.INF
	if water_first or hand_case:
		if float(scores.comer) > 0.0:
			if eat_home: meal_food_at = Sites.door_of(home)
			elif not eat_stall.is_empty(): meal_food_at = eat_stall.pos
			elif stocks and food != "":
				var fp := food_pile(stocks, food, from, ctx)
				if fp >= 0: meal_food_at = stocks.piles[fp].uso
		if float(scores.beber) > 0.0: meal_water_at = Sites.door_of(home) if drink_home else nearest_water(water, from).uso
	# Con sed fuerte, si el agua queda bastante más cerca que la comida, primero el trago (las reglas vigiladas, 6-dic: una se
	# murió de sed yendo cuatro horas de juego a buscar pescado a la choza del pescador, con el pozo al lado: el hambre le
	# ganaba a la sed por poco y el viaje largo no se corta por la otra necesidad)
	if water_first and meal_food_at != Vector3.INF and from.distance_to(meal_water_at) + WATER_FIRST_M < from.distance_to(meal_food_at):
		scores["beber"] = float(scores.comer) + 0.01
	scores["casa" if apart else "campamento"] = 0.4
	var harvest: Harvest = ctx.get("harvest")
	var day: int = ctx.get("day", 1)
	var now: float = ctx.get("now", 0.0)   # horas de juego: lo que no se alcanza queda de lado un rato
	var node := -1
	var laborer := is_laborer(p, day) and p.sick == ""   # los que trabajan: adultos y ancianos; enfermos no (12f: conservan el puesto)
	var job_site: Dictionary = ctx.get("job", {})   # su puesto (un edificio de oficio terminado), o nada
	var peon := laborer and job_site.is_empty()       # los peones: los que trabajan y no tienen puesto
	var job_node := -1
	var plant_node := -1   # replantar: el lugar talado donde planta un retoño el que no tiene qué talar
	var job_rake := -1   # la salina (11d) donde hay sal para rastrillar
	var job_salt := -1   # el saladero (11e): la pila de donde traer una bolsa de sal
	var job_fish := -1   # el saladero (11e): la pila de donde traer pescado fresco para salar
	var salt_left := 0   # el saladero (11e): para cuántos pescados alcanza la sal guardada
	var job_hide := -1   # el curtidor (12e): la pila de pieles de donde traer una
	var job_craft := -2  # los talleres (Crafts): la pila de donde traer lo que pide la receta (-1: no pide nada; -2: no le toca)
	var coal_task := ""  # la carbonera (7-dic, Charcoal): "apilar", "prender", "vigilar" o "abrir"
	var pen_task := ""   # el gallinero y el corral de cabras (7-dic, Livestock): "recoger" o "alimentar"
	var pen_feed := -1   # y la pila de donde trae la comida del comedero
	var coal_wood := -1  # y la pila de leña de donde trae, para apilar
	var dry_task := ""   # el secadero (10-dic, Drying): "colgar" o "descolgar"
	var trap_job := {}   # las nasas del pescador (10-dic, Traps): {obra, tarea, lino (la pila), orilla (el lugar de pesca)}
	var dry_fish := -1   # y la pila de pescado fresco de donde trae, para colgar
	var job_recipe := {}  # y la receta que hace (el ahumadero tiene dos: la de lo que más se pudre, 7-dic)
	var job_fuel := -1   # y la de leña, si el horno no tiene para la próxima tanda
	var job_vats := false   # el curtidor (12e): un balde de agua para las tinas
	var farm_job := {}   # la granja (la siembra): {campo, tarea, celdas} de un campo de su área
	var thresh_pile := -1   # la granja: la pila de gavillas para trillar
	var idle_why := "no queda nada en su zona"   # por qué espera en su puesto (lo dice el plan)
	var wait_help := false   # 10-dic: espera porque su pila está llena o le falta lo que pide: ayuda como peón todo el año
	var ox_drag := {}    # el boyero (10·3b): {buey, obra, que, pila, n}, lo que arrastra con el buey
	var stall_fill := {}   # el mercader (10·4a): {que, tipo, pila | agua, n}, lo que lleva al puesto
	var hunt_prey := -1      # el cazador (12b): el animal que va a cazar
	var hunt_carcass := -1   # o el cazado que tiene que traer y carnear
	var hunt_unfed := false  # el cazador espera a comer antes de salir (la caza es larga)
	var hunt_skip := ""      # hay presa pero no sale: por qué (los lobos, la hora)
	var hunt_equip: Array = []   # 7-dic (Archery): antes de salir, [pila de arcos o -1, pila de flechas o -1, cuántas flechas]
	var guard_on := false        # 8-dic (Watchtower): el vigía sube a su torre (armado)
	var care_patient: Person = null   # la curandera (12d): a quién cura
	var care_garden := false          # o junta hierbas de su huerta
	var stall_deliver := {}   # el mercader (10·4b): {casa, que, tipo, n}, lo que lleva del puesto a una casa
	var store_haul := {}      # el almacén y el granero (5.35): {almacen, origen, destino, tipo, n, libres, lugar}
	var store_barrow := false # y si lo lleva con una de sus carretillas
	var ctx_sites: Sites = ctx.get("sites")
	if laborer and not job_site.is_empty() and stocks:
		var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
		var pen_why := ""
		if Livestock.is_pen(String(job_site.tipo)):   # los corrales (7-dic, Livestock): juntar lo que dan o llenar el comedero
			var sp := Livestock.info(String(job_site.tipo))
			var season_now := GameClock.season_of(day)
			var pen_own := 0
			for i in stocks.piles.size():
				if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and String(stocks.piles[i].tipo) == String(sp.da): pen_own = int(stocks.piles[i].n)
			pen_feed = near_pile(stocks, stocks.pile_of(String(sp.come), job_site.pos), job_site.pos)
			var feed_free := stocks.free_of(pen_feed) if pen_feed >= 0 else 0
			pen_task = Livestock.task(job_site, season_now, pen_own, feed_free)
			pen_why = Livestock.wait_why(job_site, season_now, pen_own, feed_free)
			if pen_task != "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now):
				pen_task = ""
				pen_why = "no llegan " + Sites.named(String(job_site.tipo), "a")
		if String(info.get("cosecha", "")) == "pesca" and ctx_sites and harvest:
			trap_job = trap_job_of(p, job_site, ctx, now)
		if not trap_job.is_empty():   # las nasas (10-dic, Traps): antes que la pila llena o la zona sin peces (lo de adentro se pudre)
			scores["oficio"] = JOB_SCORE
		elif Sites.stopped(job_site) and ctx_sites:   # parado por su meta (10·1): espera en su puesto hasta que baje del mínimo
			idle_why = Limits.wait_why(ctx_sites.product_total(Limits.product_of(String(job_site.tipo)), stocks), Limits.of(job_site), String(job_site.tipo))
			scores["puesto"] = JOB_IDLE_SCORE
		elif info.has("salina"):   # la salina (11d): rastrilla cuando los estanques tienen sal
			var why := full_pile_why(stocks, job_site) if stocks else ""   # su pila llena: espera (9-dic, el tope por puesto)
			if why != "": pass
			elif ctx_sites and ctx_sites.rake_free(int(job_site.id)) > 0:
				if ctx_sites.blocked(int(job_site.id), now): why = "no llegan a los estanques"
			else:
				why = PeopleBalance.salt_why_not(not dark, float(ctx.get("air", 15.0)), ctx.get("weather", {}))
				if why == "": why = "los estanques se están secando, la sal sale en un rato"
			idle_why = why
			wait_help = why != "" and why == full_pile_why(stocks, job_site)
			if why == "": job_rake = int(job_site.id)
			scores["oficio" if job_rake >= 0 else "puesto"] = JOB_SCORE if job_rake >= 0 else JOB_IDLE_SCORE
		elif info.get("granja", false):   # la granja (la siembra): los campos de su área; si no hay, trillar
			var fields: Fields = ctx.get("fields")
			var season := GameClock.season_of(day)
			if fields: farm_job = fields.next_job(job_site, from, season, stocks.seeds, now)
			if farm_job.is_empty():
				thresh_pile = stocks.pile_of("gavilla", job_site.pos)
				if thresh_pile >= 0 and ctx_sites and ctx_sites.blocked(int(job_site.id), now): thresh_pile = -1
			idle_why = "" if not farm_job.is_empty() or thresh_pile >= 0 else farm_wait(fields, job_site, season, stocks)
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.has("sala"):   # el saladero (11e): sala el pescado fresco con la sal que guarda adentro
			salt_left = Sites.salt_for_fish(job_site)
			var fish_far := stocks.pile_of(String(info.sala.de), job_site.pos)
			var salt_far := stocks.pile_of(String(info.sala.con), job_site.pos)
			var fish_pile := near_pile(stocks, fish_far, job_site.pos)
			var salt_pile := near_pile(stocks, salt_far, job_site.pos)
			idle_why = salt_wait(fish_pile >= 0, salt_left, salt_pile >= 0)
			if idle_why != "" and ((fish_pile < 0 and fish_far >= 0) or (salt_pile < 0 and salt_far >= 0 and salt_left <= 0)): idle_why = far_input_why()
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan al saladero"
			if idle_why == "" and stocks: idle_why = full_pile_why(stocks, job_site)   # su pila llena: espera (9-dic, el tope por puesto)
			wait_help = idle_why != "" and idle_why != "no llegan al saladero"   # sin pescado o sin sal, lejos o la pila llena
			if idle_why == "":
				if salt_left <= 0: job_salt = salt_pile   # primero, una bolsa de sal
				else: job_fish = fish_pile
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif pen_task != "":   # el gallinero y el corral de cabras (7-dic): lo de los animales va primero (la leche se corta)
			scores["oficio"] = JOB_SCORE
		elif Livestock.is_pen(String(job_site.tipo)) and not info.has("taller"):   # el gallinero sin nada que hacer: dice por qué
			idle_why = pen_why
			wait_help = pen_why.begins_with("su pila está llena") or pen_why.begins_with("no hay ")   # la pila llena o el comedero sin qué echarle
			scores["puesto"] = JOB_IDLE_SCORE
		elif info.get("carbonera", false):   # la carbonera (7-dic, Charcoal): apila la leña, la prende, la vigila mientras arde y la abre
			var own := -1
			if stocks:
				for i in stocks.piles.size():
					if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and String(stocks.piles[i].tipo) == "carbon": own = i
			var wood_far := stocks.pile_of("leña", job_site.pos) if stocks else -1
			var wood := near_pile(stocks, wood_far, job_site.pos)
			# Deja en la pila lo mismo que el mercader (Market.PILE_FLOOR_FIREWOOD; el revisor del 7-dic): si no, el carbonero
			# encerraba toda la leña en el montículo doce horas y las casas se quedaban sin
			var free := maxi(stocks.free_of(wood) - Market.PILE_FLOOR_FIREWOOD, 0) if wood >= 0 else 0
			var own_n := int(stocks.piles[own].n) if own >= 0 else 0
			coal_task = Charcoal.task(job_site, now, free, own_n)
			idle_why = Charcoal.wait_why(job_site, now, free, own_n)
			if idle_why != "" and wood < 0 and wood_far >= 0 and own_n < Crafts.FULL: idle_why = far_input_why()
			if coal_task != "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now):
				coal_task = ""
				idle_why = "no llegan a la carbonera"
			if coal_task == "apilar": coal_wood = wood
			wait_help = coal_task == "" and idle_why != "no llegan a la carbonera"   # sin leña (cerca o lejos) o la pila llena
			scores["oficio" if coal_task != "" else "puesto"] = JOB_SCORE if coal_task != "" else JOB_IDLE_SCORE
		elif info.get("secadero", false):   # el secadero (10-dic, Drying): cuelga el pescado fresco, el tiempo lo seca y lo descuelga
			var own := -1
			if stocks:
				for i in stocks.piles.size():
					if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and String(stocks.piles[i].tipo) == "pescado_seco": own = i
			var fish_far := stocks.pile_of("pescado_fresco", job_site.pos) if stocks else -1
			var fish := near_pile(stocks, fish_far, job_site.pos) if stocks else -1
			var fish_free := stocks.free_of(fish) if fish >= 0 else 0
			var own_n := int(stocks.piles[own].n) if own >= 0 else 0
			var w: Dictionary = ctx.get("weather", {})
			var air := float(ctx.get("air", 15.0))
			dry_task = Drying.task(job_site, fish_free, own_n, air, float(w.get("rain", 0.0)))
			idle_why = Drying.wait_why(job_site, fish_free, own_n, air, float(w.get("rain", 0.0)))
			if dry_task == "" and Drying.phase(job_site) == "cargando" and fish < 0 and fish_far >= 0: idle_why = far_input_why()
			if dry_task != "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now):
				dry_task = ""
				idle_why = "no llegan al secadero"
			if dry_task == "colgar": dry_fish = fish
			wait_help = dry_task == "" and idle_why != "no llegan al secadero"   # mientras se seca o sin pescado: ayuda como peón
			scores["oficio" if dry_task != "" else "puesto"] = JOB_SCORE if dry_task != "" else JOB_IDLE_SCORE
		elif info.has("taller"):   # los talleres (Crafts): trae lo que pide la receta, lo trabaja en su mesa, deja lo que sale en su pila
			# Con varias recetas (el ahumadero), la que anda y más pierde por día en la pila de lo que pide (lo que más se
			# pudre: Stocks.rot_rate); si ninguna anda, por qué (Crafts.combined_why)
			var pick := {}
			var whys: Array = []
			var short := true   # 10-dic: ¿lo que para a todas es la pila llena o que le falta lo que pide? (wait_help)
			var made: Array = Crafts.chosen(job_site)   # la que eligió el jugador en la ficha (10-dic); sin elegir, todas
			for rc in made:
				var c := craft_try(rc, job_site, stocks, ctx.get("pile_ok", Callable()), ctx_sites, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
				whys.append(String(c.why))
				if String(c.why) != "":
					if not bool(c.falta): short = false
					continue
				c["pierde"] = stocks.rot_rate(int(c.src), float(ctx.get("air", 15.0))) if stocks and int(c.src) >= 0 else 0.0
				if rc.has("meta") and stocks:   # la arquería (7-dic): lo que más falta contra su meta (arcos o flechas)
					var mine := 0
					for i in stocks.piles.size():
						if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and String(stocks.piles[i].tipo) == String(rc.a): mine = int(stocks.piles[i].n)
					c["pierde"] = 1.0 - float(mine) / maxf(float(rc.meta), 1.0)
				if pick.is_empty() or float(c.pierde) > float(pick.pierde): pick = c
			idle_why = ((pen_why if pen_why != "" else (Crafts.combined_why(whys) if not made.is_empty() else Crafts.MILK_ONLY_WHY))) if pick.is_empty() else ""   # lo del corral primero (H16-07): sin gavillas, no "en su ficha está la leche"
			wait_help = (pick.is_empty() and short and not made.is_empty()) or (made.is_empty() and pen_why.begins_with("su pila está llena"))   # el corral con "leche" elegida y la pila de leche llena, como el gallinero (el revisor)
			if idle_why == "" and info.has("yacimiento") and ctx_sites and ctx_sites.deposits.left_for(job_site) <= 0: idle_why = Deposits.empty_why(String(info.yacimiento))   # agotado (7-dic, Deposits)
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan al taller"
			if idle_why == "":
				job_craft = int(pick.src)
				job_recipe = pick.rc
				if Crafts.short_of_fuel(pick.rc, int(pick.stored)): job_fuel = int(pick.fuel)   # primero, leña para el horno
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.get("curte", false):   # el curtidor (12e): agua para las tinas; después, una piel de la pila del cazador
			var hide_pile := stocks.pile_of("piel", job_site.pos) if stocks else -1
			var coat_pile_own := stocks.drop_pile("abrigo", job_site.pos) if stocks else -1
			var coats: int = int(stocks.piles[coat_pile_own].n) if coat_pile_own >= 0 else 0
			var in_vats := int(job_site.get("agua_tinas", 0))
			idle_why = Clothing.tan_wait(stocks.free_of(hide_pile) if hide_pile >= 0 else 0, in_vats, coats, not water.is_empty())
			wait_help = idle_why != ""   # sin pieles, sin agua o los abrigos llenos (10-dic)
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan a la curtiduría"
			if idle_why == "":
				if in_vats < Clothing.WATER_PER_COAT: job_vats = true
				else: job_hide = hide_pile
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif Storage.is_store(job_site):   # el almacén y el granero (5.35, como Manor Lords): van a buscar a los talleres y lo traen
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)
			if ctx_sites and not cut_off:
				# Con una carretilla libre y a mano (el que trabaja ahí suele estar ahí), lo de cuatro viajes de una vez
				var park := Barrows.stand_point(job_site)
				var can_barrow: bool = ctx_sites.barrows.free_of(job_site) > 0 and Vector2(park.x - from.x, park.z - from.z).length() <= Barrows.PICKUP_M
				var load := Barrows.load_for(Storage.CARRY) if can_barrow else Storage.CARRY
				store_haul = Storage.next_haul(job_site, stocks, ctx_sites, load)
				store_barrow = can_barrow and not store_haul.is_empty() and Barrows.worth(float(store_haul.n) / Storage.CARRY)
				if not store_haul.is_empty() and not store_barrow: store_haul["n"] = mini(int(store_haul.n), Storage.CARRY)
			idle_why = ("no llegan " + Sites.named(String(job_site.tipo), "a")) if cut_off else ("" if not store_haul.is_empty() else Storage.wait_why(job_site, stocks, ctx_sites))
			if store_idle_helps(job_site, not store_haul.is_empty()): peon = laborer   # el depósito sin nada que traer: ayuda como peón, como el boyero (la tanda de almacenes)
			else: scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.get("mercado", false):   # el mercader (10·4a): llena el puesto desde las pilas; lleno, atiende
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # no se llega al mostrador (PeopleSim._unreachable_work): no va y viene con el canasto
			if ctx_sites and not cut_off:
				# Primero el reparto (10·4b): lo que le falta a una casa de su radio, desde el puesto; si no, llenarlo
				stall_deliver = Market.delivery_job(job_site, ctx_sites, now, float(ctx.get("air", 15.0)))
				if stall_deliver.is_empty(): stall_fill = Market.fill_job(job_site, ctx_sites, stocks, water)
			var busy := not stall_fill.is_empty() or not stall_deliver.is_empty()
			idle_why = "no llegan al puesto" if cut_off else ("" if busy else Market.wait_why(job_site, ctx_sites, stocks, water) if ctx_sites else "el puesto está lleno")
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("vigia", false):   # la torre de vigía (8-dic, Watchtower): primero el arco y las flechas; armado, sube a vigilar
			var torn: bool = Sites.demolishing(job_site)   # la marcaron para demoler: no sube (revisión de Gemini, 8-dic: re-decidía en cada cuadro)
			var cut_off: bool = torn or (ctx_sites != null and ctx_sites.blocked(int(job_site.id), now))
			var why_gear := ""
			if not cut_off and stocks:   # lo mismo que el cazador antes de salir (Archery)
				var need := Archery.needs(p)
				var bp := stocks.pile_of("arco", from) if bool(need.arco) else -1
				var ap := stocks.pile_of("flechas", from) if int(need.flechas) > 0 else -1
				why_gear = Archery.wait_why(p, stocks.free_of(bp) if bp >= 0 else 0, stocks.free_of(ap) if ap >= 0 else 0)
				if why_gear == "" and (bp >= 0 or ap >= 0): hunt_equip = [bp, ap, mini(int(need.flechas), stocks.free_of(ap)) if ap >= 0 else 0]
			guard_on = not cut_off and why_gear == "" and hunt_equip.is_empty() and Archery.armed(p)
			var threat: bool = guard_on and Watchtower.target(job_site, ctx.get("wildlife")) >= 0
			idle_why = ("la están desarmando" if torn else "no llegan a la torre") if cut_off else (why_gear if why_gear != "" else ("" if not hunt_equip.is_empty() or threat else "vigila"))
			# Armado, vigila siempre (como el mercader que atiende): con un lobo o un jabalí a tiro, como un oficio; si no,
			# como esperar en su puesto (así lo de su casa y la comida van antes)
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.get("caza", false):   # el cazador (12b): primero lo cazado que espera; si no, una presa de su zona por encima del límite
			var wild: Wildlife = ctx.get("wildlife")
			var hunts: Dictionary = ctx.get("hunts", {})
			var zc := Sites.zone_center(job_site)
			var zr := float(info.zona)
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)
			if wild and not cut_off:
				hunt_carcass = Hunting.carcass_for(job_site, zc, zr, wild, hunts)
				var wolf_danger_c: Callable = ctx.get("wolf_danger", ctx.get("danger", Callable()))
				if hunt_carcass >= 0 and int(wild.carcasses[hunt_carcass].get("mesa", -1)) != int(job_site.id) and wolf_danger_c.is_valid() and bool(wolf_danger_c.call(wild.carcasses[hunt_carcass].pos)): hunt_carcass = -1
				if hunt_carcass < 0 and stocks: hunt_skip = full_pile_why(stocks, job_site)   # la pila de la cabaña llena: no sale (9-dic, el tope por puesto); lo cazado que espera, sí lo carnea
				wait_help = hunt_carcass < 0 and hunt_skip != ""   # 10-dic: con la pila llena, ayuda como peón
				if hunt_carcass < 0 and stocks and hunt_skip == "":   # el arco y las flechas (7-dic, Archery): antes de salir, lo que le falta
					var need := Archery.needs(p)
					var bp := stocks.pile_of("arco", from) if bool(need.arco) else -1
					var ap := stocks.pile_of("flechas", from) if int(need.flechas) > 0 else -1
					var why_gear := Archery.wait_why(p, stocks.free_of(bp) if bp >= 0 else 0, stocks.free_of(ap) if ap >= 0 else 0)
					if why_gear != "": hunt_skip = why_gear
					elif bp >= 0 or ap >= 0: hunt_equip = [bp, ap, mini(int(need.flechas), stocks.free_of(ap)) if ap >= 0 else 0]
				if hunt_carcass < 0 and hunt_skip == "" and hunt_equip.is_empty():
					hunt_prey = Hunting.pick_prey(zc, zr, from, wild, hunts, ctx.get("wild_state", func(_id): return "pasta"), bool(job_site.get("jabali", false)))
					if hunt_prey >= 0:   # los lobos (12c): a cazar no se va a su territorio (al jabalí sí se va: es la presa)
						var prey_boar := String(wild.animals[hunt_prey].especie) == "jabali"
						var wolf_danger: Callable = ctx.get("wolf_danger", Callable())
						if (wolf_danger.is_valid() and bool(wolf_danger.call(wild.animals[hunt_prey].pos))) if prey_boar else _dangerous(ctx, wild.animals[hunt_prey].pos):
							hunt_prey = -1
							hunt_skip = "los animales de su zona están junto a los lobos"
						elif cant_return.call(wild.animals[hunt_prey].pos):   # con helada, la presa de la que no volvería (el revisor de R-08)
							hunt_prey = -1
							hunt_skip = "con esta helada, la presa le queda lejos para volver"
					# Sale comido y tomado (la traza del 5-dic: salía con la comida en 40, la caza duraba medio día y
					# el hambre la cortaba antes del tiro; antes de cortarla, se moría carneando de noche)
					if hunt_prey >= 0 and ((Needs.value(p, Needs.SATIETY) < Hunting.FED_TO_HUNT and food != "") or (Needs.value(p, Needs.THIRST) < Hunting.FED_TO_HUNT and (not water.is_empty() or drink_home))):
						hunt_prey = -1
						hunt_unfed = true
					# Y para una caza larga, que coma y tome antes si lo tiene cerca (la auditoría del 6-dic, noche: salía con
					# la comida en 50, la caza duraba medio día y volvía con el hambre en 0). Lejos, no: mandarlo a comer
					# lejos le costaba la mañana y no cazaba (medido); lejos sale igual y la presa al hombro lo cuida.
					if hunt_prey >= 0:
						var far_h: float = Vector2(wild.animals[hunt_prey].pos.x - from.x, wild.animals[hunt_prey].pos.z - from.z).length()
						var hh: float = Hunting.hunt_hours(far_h, p.speed, String(wild.animals[hunt_prey].especie))
						var food_at := Vector3.INF
						if eat_home: food_at = Sites.door_of(home)
						elif not eat_stall.is_empty(): food_at = eat_stall.pos
						elif stocks and food != "" and food_pile(stocks, food, from, ctx) >= 0: food_at = stocks.piles[food_pile(stocks, food, from, ctx)].uso
						var water_at: Vector3 = Sites.door_of(home) if drink_home else (nearest_water(water, from).uso if not water.is_empty() else Vector3.INF)
						var eat_first: bool = food_at != Vector3.INF and from.distance_to(food_at) <= Hunting.FED_NEAR_M and Needs.value(p, Needs.SATIETY) < Hunting.fed_needed(hh, PeopleBalance.SATIETY_PER_HOUR)
						var drink_first: bool = water_at != Vector3.INF and from.distance_to(water_at) <= Hunting.FED_NEAR_M and Needs.value(p, Needs.THIRST) < Hunting.fed_needed(hh, PeopleBalance.THIRST_PER_HOUR)
						if eat_first or drink_first:
							hunt_prey = -1
							hunt_unfed = true
							if eat_first: scores["comer"] = maxf(float(scores.comer), JOB_SCORE + 0.02)   # le gana a salir (con poca hambre comer pesaba 0,2)
							if drink_first: scores["beber"] = maxf(float(scores.beber), JOB_SCORE + 0.03)
			var busy := hunt_carcass >= 0 or hunt_prey >= 0 or not hunt_equip.is_empty()
			idle_why = "no llegan a la cabaña" if cut_off else ("" if busy else (("come antes de salir a cazar" if hunt_unfed else (hunt_skip if hunt_skip != "" else (Hunting.wait_why(zc, zr, wild, bool(job_site.get("jabali", false)), ctx.get("wild_state", Callable()), hunts) if wild else "no hay presas")))))
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("cura", false):   # la curandera (12d): primero el que espera que lo cure; si no, su huerta
			var patients: Array = ctx.get("patients_of", func(_h): return []).call(int(job_site.id))
			if not patients.is_empty(): care_patient = patients[0]
			var herbs := 0
			if stocks:
				var hp := stocks.drop_pile("hierbas", job_site.pos)
				if hp >= 0: herbs = int(stocks.piles[hp].n)
			var grows := Healing.herbs_grow(GameClock.season_of(day))
			if care_patient == null and grows and herbs < Healing.HERBS_CAP: care_garden = true
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # su choza del otro lado (fase 3 de Gemini, 8-dic: iba y volvía sin parar)
			if cut_off:
				care_patient = null
				care_garden = false
			var busy := care_patient != null or care_garden
			idle_why = "no llegan a la choza" if cut_off else ("" if busy else (("la huerta descansa en invierno" if not grows else "tiene todas las hierbas que entran (%d)" % Healing.HERBS_CAP)))
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("corral", false):   # el boyero (10·3b): con algo pesado que arrastrar, va a buscar al buey
			var ctx_oxen: Oxen = ctx.get("oxen")
			var free: Array = ctx_oxen.free_in(job_site) if ctx_oxen else []
			var pen_cut: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # corral encerrado (fase 7 de Gemini): ayuda como peón
			if not pen_cut and not free.is_empty() and ctx_sites:
				ox_drag = Oxen.drag_for(job_site, ctx_sites, stocks, now)
				if not ox_drag.is_empty(): ox_drag["buey"] = int(free[0].id)
			if ox_drag.is_empty(): peon = laborer   # sin nada que arrastrar, ayuda como peón (no espera parado)
			else: scores["oficio"] = JOB_SCORE
		elif harvest:
			# La leñera (paso 11): tala en su zona y parte ahí mismo, hasta su meta (como los límites de
			# Farthest Frontier: llegada la meta, espera; vuelve cuando la leña baja)
			idle_why = ""
			if info.has("convierte") and ctx_sites:
				idle_why = firewood_wait(ctx_sites.firewood_total(stocks), Sites.firewood_goal(job_site, ctx_sites.homes_count()))
			if idle_why == "" and stocks:
				idle_why = full_pile_why(stocks, job_site)   # su pila llena: espera que se la lleven (9-dic, el tope por puesto)
				wait_help = idle_why != ""   # y ayuda como peón (10-dic); si replanta, no (abajo)
			if idle_why == "":
				# Lo más cerca que no esté en el territorio de los lobos ni en el revolcadero del jabalí (12c; el
				# revisor: con el más cerca en peligro, toda la zona esperaba)
				job_node = harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now, func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q))   # con helada, lo de su zona de lo que no volvería (el revisor de R-08)
				if job_node < 0:
					if harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now, func(q: Vector3) -> bool: return _dangerous(ctx, q)) >= 0: idle_why = "con esta helada, lo que queda en su zona le queda lejos para volver"
					elif harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now) >= 0: idle_why = "lo que queda en su zona está junto a los lobos o al jabalí"
					else:
						idle_why = zone_why(harvest, job_site, info, day, now)
						# los peces de su zona se acabaron por un tiempo: ayuda como peón mientras se reponen (el revisor del 10-dic)
						wait_help = harvest.why_none(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), day, now) == "agotado"
			# Replantar (como el guardabosques de Farthest Frontier, si lo pidió el jugador): el que no tiene qué
			# talar (llegó a la meta o se acabó la zona) planta un retoño en un lugar talado de su zona
			if job_node < 0 and bool(job_site.get("replantar", false)) and String(info.cosecha) == "arbol":
				var under := {}   # lo talado para levantar una obra (su planta) no se replanta
				if ctx_sites:
					for os in ctx_sites.sites:
						for tid in os.get("talar", []): under[int(tid)] = true
				plant_node = harvest.replant_spot(Sites.zone_center(job_site), float(info.zona), from, func(q: Vector3) -> bool: return _dangerous(ctx, q) or not replant_free(q, ctx), under, now)
			var busy_job := job_node >= 0 or plant_node >= 0
			if plant_node >= 0: wait_help = false   # con la pila llena replanta: es su trabajo
			scores["oficio" if busy_job else "puesto"] = JOB_SCORE if job_node >= 0 else (PLANT_SCORE if plant_node >= 0 else JOB_IDLE_SCORE)
	# En invierno, el del puesto parado ayuda como peón: acarrea, construye y cosecha lo marcado (decisión del usuario,
	# 7-dic; lo que en Manor Lords hace el jugador a mano con las familias de los campos). Ver winter_helper
	# Y todo el año, el que espera porque su pila está llena o le falta lo que pide (10-dic, decisión del usuario; el parado
	# por su meta, no: ese espera como siempre)
	var helper := false
	if not peon and laborer and scores.has("puesto") and not scores.has("oficio") and (winter_helper(job_site, GameClock.season_of(day)) or wait_help):
		peon = true
		helper = true
	# Su casa (11a): con poca leña, a buscar
	var wood_pile := -1
	if is_laborer(p, day) and stocks and Sites.is_home(home):   # también el enfermo, ver abajo
		var air := float(ctx.get("air", 15.0))
		# Lo que ya traen los vecinos cuenta como si estuviera (si no, salían todos a la vez y lo
		# que no entraba volvía a la pila: lo encontró el revisor)
		var have := Sites.heat_of(home) + (ctx_sites.heat_coming(int(home.id)) if ctx_sites else 0.0)   # el calor: la leña y el carbón (7-dic)
		var a := firewood_score(have, air)
		# Enfermo (12f): solo con la casa sin leña y frío, que es para no morirse (el año emulado: cuatro de
		# una choza se resfriaron en la carpa, se mudaron a la choza sin leña y se helaron con 30 atados en
		# las pilas, porque el enfermo ni la buscaba)
		if p.sick != "" and not (have <= 0.0 and air < PeopleBalance.HOME_COLD_C): a = 0.0
		# Se la lleva el mercader (10·4b). La red de seguridad de la investigación (lo más criticado de
		# Farthest Frontier, gente que se congela con leña en el almacén): con frío y casi sin leña, va igual
		if a > 0.0 and Market.covers(ctx_sites, home, "leña", now, have, PeopleBalance.FIREWOOD_LOW) and not (have < PeopleBalance.MARKET_COLD_SELF and air < PeopleBalance.HOME_COLD_C): a = 0.0
		if a > 0.0:
			# Con frío, la más cerca de donde está (es lo que no deja morir); sin frío, la más cerca de la casa, que es la
			# que se trae (de más de HOME_STOCK_M no, abajo): si no, la de al lado de la persona, lejos de la casa, se
			# descartaba aunque hubiera otra a mano (la auditoría del 7-dic, el revisor)
			wood_pile = fuel_pile(stocks, from if air < PeopleBalance.HOME_COLD_C else Sites.door_of(home))
			# Sin frío, no de lejos (la auditoría del 7-dic: la saladera de la costa pasó un día entero llevando un atado
			# del campamento a su choza); con frío, sí: es lo que no deja morir (5.32)
			# Con frío, de lejos solo con la casa en cero (fase 15 de Gemini, R-05: con 3 o 4 atados caminaban 240 m, el corte por
			# frío los devolvía a mitad con las manos vacías y se helaban). En cero y no en "menos de uno": es lo único que
			# PeopleSim._urgent no corta en el camino (con medio atado lo cortaba igual: el revisor)
			if wood_pile >= 0 and (air >= PeopleBalance.HOME_COLD_C or have > 0.0) and Vector2(stocks.piles[wood_pile].uso.x - Sites.door_of(home).x, stocks.piles[wood_pile].uso.z - Sites.door_of(home).z).length() > PeopleBalance.HOME_STOCK_M: wood_pile = -1
			if wood_pile >= 0:
				scores["abastecer"] = a
				# Con la casa sin leña y frío, calentarse adentro no sirve (abriga como paredes solas):
				# primero la leña. Si no, con poco calor se encerraba en la casa fría una y otra vez
				# hasta morir con la pila llena (lo encontró el revisor, 3-dic).
				# Le gana a abrigarse con lo que abrigarse VALE ahí (su casa sin leña no calienta), no con la
				# emergencia del helado: con warm_score(p) valía 1,45 y le ganaba a tomar con la sed en cero;
				# salía a la pila (un viaje que no se corta) y se moría de sed o de hambre llevando leña
				# (el año emulado del 6-dic: 2 de las 23 muertes de sed o hambre de tres semillas, llevando leña).
				# Solo si la casa fría NO abriga (la revisión de Gemini, 8-dic: con el aire entre 3 y 8 °C abriga, y la leña con la
				# emergencia del helado valía 1,55 y le ganaba a comer y tomar en cero, en un viaje que no se corta)
				if have <= 0.0 and air < PeopleBalance.HOME_COLD_C and not warms_there(air, home, ctx.get("weather", {}), p.traits):
					scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))
					wood_first = true
	# La despensa (10a): con poca comida guardada, uno de la casa va a buscar a la pila más cerca
	var pantry_pile := -1
	var pantry_kind := ""
	if laborer and stocks and ctx_s and Sites.is_home(home):
		var have_food := Sites.pantry_total(home) + ctx_s.food_coming(int(home.id))
		# la casa más grande repone antes (5.23); desde el otoño, hasta el tope y de más (5.30)
		var ps := pantry_score(have_food, Sites.food_low_for(home, GameClock.season_of(day)))
		if ps > 0.0 and have_food > 0 and Market.covers(ctx_s, home, "comida", now, have_food, Sites.food_low_for(home, GameClock.season_of(day))): ps = 0.0   # se la lleva el mercader (10·4b; al del área, con la mitad de la marca: 5.51)
		if ps > 0.0:
			var door := Sites.door_of(home)
			var near := {}   # tipo → qué tan lejos está su pila más cerca, desde la casa (solo lo que se trae: HOME_STOCK_M)
			var near_free := {}
			var fbk := stocks.free_by_kind()
			for k in fbk:
				var pi := stocks.pile_of(k, door)
				if pi < 0: continue
				var dk := Vector2(stocks.piles[pi].uso.x - door.x, stocks.piles[pi].uso.z - door.z).length()
				# Lo de más de HOME_STOCK_M no entra en la elección (la auditoría del 7-dic): con la comida más cerca a 52 m,
				# elegía la pila grande de nabos a 75 m (dentro de la holgura de HOME_EAT_SLACK), la regla de abajo la
				# descartaba y la despensa de esa casa no se llenaba nunca
				if dk > PeopleBalance.HOME_STOCK_M: continue
				near[k] = dk
				near_free[k] = fbk[k]
			if not near.is_empty(): pantry_kind = pantry_pick(ctx_s.pantry_with_coming(int(home.id)), near_free, near)
			if pantry_kind != "": pantry_pile = stocks.pile_of(pantry_kind, door)
			# Ni de una pila lejos de la casa (la auditoría del 7-dic: la saladera de la costa pasaba los días llevando
			# comida del campamento a su choza, 15 horas por viaje, y no salaba nada): come donde la encuentra
			if pantry_pile >= 0 and Vector2(stocks.piles[pantry_pile].uso.x - door.x, stocks.piles[pantry_pile].uso.z - door.z).length() > PeopleBalance.HOME_STOCK_M: pantry_pile = -1
			if pantry_pile >= 0: scores["despensa"] = ps
	# El agua de la casa (10b): con poca, uno de la casa llena el balde en el agua más cerca
	if laborer and ctx_s and Sites.is_home(home) and not water.is_empty():
		var have_w := Sites.water_of(home) + ctx_s.water_coming(int(home.id))
		var ws := water_score(have_w, Sites.water_low_for(home, GameClock.season_of(day)))   # en el otoño, hasta el tope y de más (5.30); en el invierno, lo de siempre
		if ws > 0.0 and have_w > 0 and Market.covers(ctx_s, home, "agua", now, have_w, Sites.water_low_for(home, GameClock.season_of(day))): ws = 0.0   # se la lleva el mercader (10·4b; al del área, con la mitad de la marca: 5.51)
		var door_w := Sites.door_of(home)
		var w_at: Vector3 = nearest_water(water, door_w).uso
		if ws > 0.0 and Vector2(w_at.x - door_w.x, w_at.z - door_w.z).length() > PeopleBalance.HOME_STOCK_M: ws = 0.0   # el agua lejos de la casa, tampoco (7-dic): toma donde la encuentra
		if ws > 0.0: scores["agua"] = ws
	if harvest and stocks and peon and harvest.has_work(day, now):
		var danger := func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q)   # lo marcado junto a los lobos o al jabalí espera; lo demás no (el revisor); con helada, lo que no le deja volver (R-08)
		var for_obra := 0   # lo que tapa una obra va primero, y lo de una obra con prioridad, antes que todo (Sites.obra_clearing)
		if ctx_s:
			node = harvest.nearest_among(ctx_s.obra_clearing(harvest.gone, true), from, day, now, danger)
			if node >= 0: for_obra = 2
			else:
				node = harvest.nearest_among(ctx_s.obra_clearing(harvest.gone), from, day, now, danger)
				if node >= 0: for_obra = 1
		if node < 0: node = harvest.nearest_free(from, day, now, danger)
		if node >= 0: scores["cosechar"] = HARVEST_SCORE + (0.03 if for_obra == 2 else 0.0)   # la de prioridad, como su acarreo
	# Los caminos (13a): el peón libre apisona el tramo planeado más cerca que ya no tape ningún árbol
	var road_job: Array = []
	var roads: Roads = ctx.get("roads")
	if roads and peon:
		var gone: Dictionary = harvest.gone if harvest else {}
		if roads.has_work(gone):
			road_job = roads.next_tramo(from, gone, now, func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q))
			if not road_job.is_empty(): scores["apisonar"] = ROAD_SCORE + ROAD_PRIORITY * float(roads.get_road(int(road_job[0])).get("prioridad", 0))
	# La piedra para mejorar un camino (13c): la que sobra en las pilas después de lo que esperan las obras
	var road_stone: Array = []
	if roads and peon and stocks and roads.wants_stone() and road_stone_free(stocks, ctx.get("sites")) > 0:
		road_stone = roads.next_stone(from, now, func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q))
		if not road_stone.is_empty():   # y la pila de piedra (el revisor de R-08)
			var sp := stocks.pile_of("piedra", from)
			if sp >= 0 and cant_route.call([stocks.piles[sp].uso, Roads.mid_of(roads.get_road(int(road_stone[0])), int(road_stone[1]))]): road_stone = []
		if not road_stone.is_empty(): scores["piedra_camino"] = ROAD_SCORE + ROAD_PRIORITY * float(roads.get_road(int(road_stone[0])).get("prioridad", 0))
	var sites: Sites = ctx.get("sites")
	var haul: Array = []
	var site_build := -1
	# De lo que le falta a la obra, lo de la pila más cerca primero (`pile_m`: INF si no hay pila de eso)
	var pile_m := func(k: String, _at: Vector3) -> float:
		var pi := stocks.pile_of(k, from)
		if pi < 0: return INF
		return Vector2(stocks.piles[pi].uso.x - from.x, stocks.piles[pi].uso.z - from.z).length()
	if sites and stocks and peon:
		# La obra junto a los lobos o a un jabalí espera (6-dic)
		var risky := func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q)   # con helada, la obra de la que no volvería (R-08)
		haul = sites.next_haul(from, stocks.free_all(), now, ctx.get("ox_hold", {}), false, risky, pile_m)   # lo que esperan los bueyes no se lleva a mano (10·3b)
		if _haul_cold(haul, stocks, sites, from, cant_route): haul = []   # con helada, el camino entero: también la pila (el revisor de R-08)
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE + 0.03 * float(sites.get_site(haul[0]).get("prioridad", 0))
		site_build = sites.next_build(from, now, false, harvest.gone if harvest else {}, risky)   # con su lugar sin limpiar, no (6-dic)
		if site_build >= 0: scores["construir"] = BUILD_SCORE + 0.03 * float(sites.get_site(site_build).get("prioridad", 0))
	# Los del puesto parado ayudan a levantar las CASAS (las casas primero, 5-dic; el año emulado: con todos con puesto, las chozas
	# del invierno quedaban al 0 % mientras la leñera llegaba a su meta y la granja esperaba el invierno, y
	# el invierno los agarraba en la carpa). Solo casas y solo mientras alguien duerma sin cama: por
	# cualquier otra obra el puesto no se deja (eso es de los peones)
	if sites and stocks and laborer and not peon and scores.has("puesto") and not scores.has("oficio") and int(sites.homeless) > 0 and p.carry == "":
		# Solo las casas cerca de su puesto (la auditoría del 7-dic: el tejero, con el horno a 133 m del campamento y sin
		# arcilla al empezar, iba a levantar la choza del campamento y el horno no hizo ninguna teja)
		var risky2 := func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q) or Vector2(q.x - from.x, q.z - from.z).length() > PeopleBalance.IDLE_HELP_M
		haul = sites.next_haul(from, stocks.free_all(), now, ctx.get("ox_hold", {}), true, risky2, pile_m)
		if _haul_cold(haul, stocks, sites, from, cant_route): haul = []
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE
		site_build = sites.next_build(from, now, true, harvest.gone if harvest else {}, risky2)
		if site_build >= 0: scores["construir"] = BUILD_SCORE
		if site_build < 0 and harvest and node < 0:   # la casa tapada por árboles (6-dic): también la limpian (el revisor)
			node = harvest.nearest_among(sites.house_clearing(harvest.gone), from, day, now, func(q: Vector3) -> bool: return _dangerous(ctx, q) or cant_return.call(q))
			if node >= 0: scores["cosechar"] = HARVEST_SCORE
	# El granero ya no lo llenan los peones libres: tiene su gente (despenseros, 5.35, como Manor Lords; Storage)
	# El entierro (11.5·4c, como Farthest Frontier): el peón libre carga al muerto y lo lleva al
	# cementerio (el que no es de la aldea, a la fosa común). Recién muerto, lo último que hace; con las horas
	# que el cuerpo lleva en el suelo pasa adelante (Burials.score_for, 6-dic). Un muerto en el territorio de los
	# lobos o junto a un jabalí espera (12c)
	var burial := {}
	var burials: Burials = ctx.get("burials")
	var deaths: Deaths = ctx.get("deaths")
	if sites and peon and burials and deaths:
		burial = burials.next_job(deaths, sites, from, now, func(q: Vector3) -> bool: return (_dangerous(ctx, q) if wolves_out else _body_guarded(ctx, q)) or cant_return.call(q))   # con helada, el cuerpo del que no volvería (R-08)   # de día, solo si hay un lobo o un jabalí al lado del cuerpo (fase 6 de Gemini, 8-dic: en una guarida no se enterraba nunca)
		if not burial.is_empty(): scores["enterrar"] = Burials.score_for(float(burial.get("espera", 0.0)))
	# El rescate (12c): al caído lo levanta el más cerca que pueda (de día o de noche), si los lobos ya
	# no están encima; le gana a todo menos a lo urgente. Herido, a la cama a reponerse.
	var rescue_of: Person = null
	if not p.in_cradle and p.age(day) >= PeopleBalance.ADULT_AGE and p.carry == "" and p.health >= REST_BELOW and p.sick == "":
		var taken_r: Dictionary = ctx.get("rescues", {})
		var near_wolf: Callable = ctx.get("wolf_near", Callable())
		var best_r := RESCUE_MAX
		for q in ctx.get("fallen", []):
			if q.id == p.id or taken_r.has(q.id): continue
			if near_wolf.is_valid() and bool(near_wolf.call(q.position, RESCUE_CLEAR)): continue
			var wolf_d: Callable = ctx.get("wolf_danger", ctx.get("danger", Callable()))
			if wolves_out and wolf_d.is_valid() and bool(wolf_d.call(q.position)): continue   # de noche los lobos rondan su territorio: se espera a la mañana (el revisor: entraba, huía y volvía); el jabalí de noche duerme
			var dr := Vector2(q.position.x - from.x, q.position.z - from.z).length()
			if dr < best_r:
				best_r = dr
				rescue_of = q
		if rescue_of: scores["rescatar"] = RESCUE_SCORE
	# A la cama solo si ahí se cura: con hambre, sed o frío la vida no vuelve (Needs.heal_per_hour) y la cama
	# le ganaba a ir a comer (el año emulado del 5-dic: Leonor "reponía sus heridas" muriéndose de hambre)
	if p.health < REST_BELOW and not p.in_cradle and Needs.heal_per_hour(p, true) > 0.0: scores["reposar"] = REST_SCORE
	# La curandera (12d): el herido que camina va a su mesa a que le cure la herida (de día)
	var care_site: Dictionary = {}
	var now_days := float(day) + hour / 24.0
	# El abrigo de piel (12e): el que no tiene (o se le gasta) va a buscar uno a la pila de la curtiduría;
	# en otoño e invierno, antes que trabajar
	var coat_pile := -1
	if stocks and not p.in_cradle and p.carry == "" and p.age(day) >= 3.0 and Clothing.wants_coat(p.coat_until, now_days):
		coat_pile = stocks.pile_of("abrigo", from)
		if coat_pile >= 0:
			var far_c: float = Vector2(stocks.piles[coat_pile].uso.x - from.x, stocks.piles[coat_pile].uso.z - from.z).length()
			if far_c > Clothing.WEAR_REACH_M or _dangerous(ctx, stocks.piles[coat_pile].uso): coat_pile = -1
		if coat_pile >= 0:   # el reparto: primero los adultos sin abrigo; el chico y el que renueva, si sobran
			var free_c: int = stocks.free_of(coat_pile)
			var coatless: Array = ctx.get("coatless", [0, 0])
			if Clothing.wearing(p.coat_until, now_days):
				if free_c <= int(coatless[1]): coat_pile = -1
			elif p.age(day) < PeopleBalance.ADULT_AGE and free_c <= int(coatless[0]): coat_pile = -1
		if coat_pile >= 0:   # en otoño e invierno, antes que trabajar, pero solo si ya tiene frío
			scores["vestirse"] = WEAR_SCORE_COLD if GameClock.season_of(day) >= 2 and Needs.value(p, Needs.WARMTH) < 70.0 else WEAR_SCORE
	# La ropa de lino y los zapatos (los talleres, 5.23): el adulto que no tiene (o se le gastan) va a la pila
	# de la sastrería o de la zapatería; sin apuro, como el abrigo fuera del invierno
	var wear_kind := "abrigo"
	if coat_pile < 0 and stocks and not p.in_cradle and p.carry == "" and p.age(day) >= PeopleBalance.ADULT_AGE:
		for kind in ["ropa", "zapatos"]:
			var until := p.tunic_until if kind == "ropa" else p.shoes_until
			if not Clothing.wants(until, now_days): continue
			var gp := stocks.pile_of(kind, from)
			if gp < 0: continue
			var far_g: float = Vector2(stocks.piles[gp].uso.x - from.x, stocks.piles[gp].uso.z - from.z).length()
			if far_g > Clothing.WEAR_REACH_M or _dangerous(ctx, stocks.piles[gp].uso): continue
			coat_pile = gp
			wear_kind = kind
			scores["vestirse"] = WEAR_SCORE
			break
	if hour < Healing.CARE_UNTIL and not p.in_cradle and Healing.needs_care(p.wounded, p.health, p.treated_until, now_days, p.sick != "") and p.carry == "":
		care_site = ctx.get("care_hut", func(_x): return {}).call(p)
		# Resfriado, con frío y su casa que calienta: hace cama ahí si no le alcanza el calor para ir, esperar su rato a la mesa
		# y volver (fase 15 de Gemini, R-02: Elio, Olalla y Hortensia, con la casa llena, caminaron 201 m con helada a la
		# curandera y se helaron volviendo). El resfrío se cura solo haciendo cama; la herida sí va, siempre
		var air_c := float(ctx.get("air", 15.0))
		if not care_site.is_empty() and p.sick == Sickness.COLD and not (p.wounded and p.health < Healing.TREAT_BELOW) and air_c < PeopleBalance.HOME_COLD_C and Sites.is_home(home) and warms_there(air_c, home, ctx.get("weather", {}), p.traits) and not care_trip_fits(p, air_c, ctx.get("weather", {}), now_days, care_site.pos, from, Sites.door_of(home)): care_site = {}
		if not care_site.is_empty():
			scores["curarse"] = Healing.SCORE
			# Grave y sin cama libre de ella: a la mesa igual, antes que a su casa (el revisor: no se curaba nunca)
			if scores.has("reposar") and (ctx.get("care_bed", func(_x): return []).call(from) as Array).is_empty(): scores["curarse"] = REST_SCORE + 0.01
	# El luto (11.5·4d): a veces, de día, el que está de luto va a arrodillarse un rato a la tumba. Se
	# tira una vez por día (el día que no le toca, no va); la referencia, panel 5
	var visit := {}
	if not p.grief.is_empty() and sites and not p.in_cradle and not is_evening(hour) and p.visited_day != day:
		var rec: Dictionary = p.grief
		var gs: Dictionary = sites.get_site(int(rec.get("obra", -1))) if int(rec.get("tumba", -1)) >= 0 else {}
		if not gs.is_empty() and bool(Sites.BUILDINGS[gs.tipo].get("cementerio", false)):
			if p.visit_roll.x != day:   # una tirada por día; el día se gasta recién cuando va (el revisor: perdía contra el puesto y lo gastaba igual)
				p.visit_roll = Vector2i(day, 1 if p.rng.randf() < Mourning.VISIT_CHANCE else 0)
			if p.visit_roll.y == 1:
				visit = {"obra": gs, "lugar": int(rec.tumba), "nombre": String(rec.get("nombre", "alguien")).get_slice(" ", 0)}
				scores["tumba"] = Mourning.VISIT_SCORE
	# El atardecer (8.2): el trabajo pesa menos y la plaza llama, salvo al trabajador
	if is_evening(hour):   # también los chicos: no trabajan, pero se juntan
		if laborer and not "trabajador" in p.traits:
			for k in ["cosechar", "acarrear", "construir", "oficio", "puesto", "enterrar", "apisonar", "piedra_camino"]:
				if scores.has(k): scores[k] = float(scores[k]) * PeopleBalance.EVENING_WORK
		if not lives_apart(tent, camp):   # la plaza es de los vecinos (10c)
			scores["plaza"] = PeopleBalance.PLAZA_SCORE + (PeopleBalance.PLAZA_SOCIABLE if "sociable" in p.traits else 0.0)
	# Enfermo (12f): hace cama y se levanta a comer, a tomar y a que lo atienda la curandera; nada más
	if p.sick != "" and not p.in_cradle:
		for k in scores.keys():
			if not k in SICK_OPTIONS: scores.erase(k)
		scores["guardar_cama"] = SICK_REST_SCORE
	# Con hambre o sed fuertes (y con qué), lo que no se corta en el camino o tarda horas no le gana a comer ni a tomar: el
	# viaje de leña (_bringing_home), el rescate (URGENT_KEEP) y dormir (la revisión de Gemini, 8-dic: con la saciedad en 16
	# rescatar valía 0,97 y comer 0,95). Abrigarse helado sí les gana: es lo que no deja morir de frío.
	# Su puesto lejos con helada (R-08, opción B para los dos: el usuario, 9-dic): si no le alcanza el calor para ir y volver,
	# hoy no va (si va, da la vuelta a mitad de camino sin trabajar nada). El jugador lo ve en un aviso y decide: abrigos,
	# casas cerca del trabajo, u otro puesto.
	# Solo cuando decide si ir: más cerca de su casa que del puesto. Trabajando, el corte del frío lo manda a casa y no hay
	# aviso (el revisor de R-08: al terminar el turno por frío avisaba "no va" de uno que trabajó)
	var going: bool = back != Vector3.INF and Vector2(back.x - from.x, back.z - from.z).length() < Vector2(job_site.get("pos", from).x - from.x, job_site.get("pos", from).z - from.z).length()
	if going and not far_cold and (scores.has("oficio") or scores.has("puesto")) and cant_return.call(job_site.pos):
		scores.erase("oficio")
		scores.erase("puesto")
		job_cold = String(job_site.tipo)
	if helper: helper_below_needs(scores)
	var strong := strong_need_score(p, scores)
	if strong > 0.0:
		for k in ["abastecer", "rescatar", "dormir", "curarse", "reposar"]:   # curarse y reposar tampoco (fase 13 de Gemini: con la saciedad en 24,9 curarse valía 0,81 y comer 0,806)
			if scores.has(k) and float(scores[k]) >= strong: scores[k] = strong - 0.01
		# Abrigarse en la casa SIN FUEGO tampoco: entre 3 y 8 °C abriga, pero sube +2 por hora; con la emergencia del helado
		# (1,4) le ganaba a tomar con la sed en cero (máx. 1,38) y se encerraba siete horas a pasos del pozo (el revisor de
		# la fase 15, el caso de Nuño). Con fuego, sí le gana: es lo que no deja morir. PeopleSim._urgent no corta ese viaje.
		if scores.has("abrigarse") and Sites.is_home(home) and Sites.heat_of(home) <= 0.0 and float(scores.abrigarse) >= strong: scores["abrigarse"] = strong - 0.01
	# En su casa sin leña que no calienta, abrigarse no sirve (a los 3 s lo deja: _cold_home_with_wood_out): no le gana a ir
	# por la leña. Con el tope del hambre la leña bajaba y abrigarse ganaba cada 3 s, sin calentar ni comer (el revisor de la
	# fase 13); así, con hambre fuerte come primero (la regla del 8-dic) y si no, va por la leña.
	if wood_first and scores.has("abastecer") and float(scores.get("abrigarse", 0.0)) >= float(scores.abastecer):
		scores["abrigarse"] = float(scores.abastecer) - 0.01
	# Helado (bajo FREEZING), dormir no le gana a calentarse ni a buscar leña: en la casa fría y sin leña se helaba
	# dormido (fase 13 de Gemini: dormir 0,95 contra buscar leña 0,91, y nada lo despertaba por frío)
	if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and scores.has("dormir"):
		var warm_top := maxf(float(scores.get("abastecer", 0.0)), float(scores.get("abrigarse", 0.0)))
		if warm_top > 0.0 and float(scores.dormir) >= warm_top: scores["dormir"] = warm_top - 0.01
	# Lo de a mano antes de volver (at_hand_first): arriba de la emergencia de volver a tiempo, al final de todo
	var hand := at_hand_first(p, far_cold, from, meal_food_at, meal_water_at, camp, air0, weather0, now_d0)
	if not hand.is_empty() and scores.has("abrigarse"):
		for i in hand.size():
			if float(scores.get(hand[i], 0.0)) > 0.0: scores[hand[i]] = float(scores.abrigarse) + 0.02 - 0.01 * i
	var best := _best(scores, p.rng)
	var plan: Array = []
	var reserve := -1
	var reserve_node := -1
	var reserve_haul: Array = []
	var reserve_build := -1
	var reserve_burial: Array = []
	var reserve_road: Array = []     ## [camino, tramo] que va a apisonar (13a)
	var reserve_road_stone: Array = []   ## [camino, tramo, n]: la piedra que lleva a un camino (13c)
	var reserve_job := false
	var reserve_firewood: Array = []
	var reserve_rake := -1
	var reserve_pantry: Array = []
	var reserve_food: Array = []
	var reserve_drink := -1
	var reserve_water_home: Array = []
	var reserve_granary: Array = []
	var reserve_barrow := -1         ## la carretilla que va a buscar: el edificio (10·2)
	var reserve_n := 1               ## cuántas reserva de la pila `reserve` (con la carretilla, varias)
	var reserve_field: Array = []
	var reserve_ox := -1             ## el buey que va a buscar (10·3b)
	match best:
		"oficio" when not stall_deliver.is_empty():   # el mercader (10·4b): carga en el puesto y lo lleva a la despensa de la casa
			var house: Dictionary = ctx.get("sites").get_site(int(stall_deliver.casa))
			var n := int(stall_deliver.n)
			var kind := String(stall_deliver.tipo)
			var what := "agua" if kind == "agua" else ("leña" if kind == "leña" else ("carbón" if kind == "carbon" else String(PeopleBalance.FOODS[kind].get("varios", PeopleBalance.FOODS[kind].nombre))))
			match String(stall_deliver.que):
				"comida": reserve_food = [int(house.id), n, kind]
				"leña": reserve_firewood = [int(house.id), n, n * PeopleBalance.fuel_heat(kind)]   # leña o carbón (7-dic)
				"agua": reserve_water_home = [int(house.id), n]
			plan = [Plan.go_to(Market.counter_spot(job_site), "va al puesto a cargar " + what),
				Plan.take_home(int(job_site.id), kind, Market.look_point(job_site), ("carga %s en el canasto" % what) if String(stall_deliver.que) == "comida" else ("ata la leña" if kind == "leña" else ("carga el carbón" if kind == "carbon" else "llena el balde")), n, true),
				Plan.go_to(Sites.door_of(house), "le lleva %s a una casa" % what),
				Plan.store_home(int(house.id), house.pos, "deja %s en la casa" % what)]
		"oficio" when not store_haul.is_empty():   # el almacén y el granero (5.35): a la pila del taller, carga, y a la suya
			var src: Dictionary = stocks.piles[int(store_haul.origen)]
			var dst: Dictionary = stocks.piles[int(store_haul.destino)]
			var n := int(store_haul.n)
			var kind := String(store_haul.tipo)
			var c := Stocks.catalog(kind)
			var what: String = String(c.get("varios", c.get("nombre", kind)))
			var to: String = Sites.named(String(job_site.tipo), "a")
			reserve = int(store_haul.origen)
			reserve_n = n
			reserve_granary = [int(job_site.id), kind, n]   # lo que viene en camino: los demás ya lo cuentan (Sites.store_coming)
			if store_barrow:
				var park := Barrows.stand_point(job_site)
				reserve_barrow = int(job_site.id)
				plan = [Plan.go_to(free_spot(_beside_barrows(park), taken), "va a buscar la carretilla"),
					Plan.barrow(int(job_site.id), "tomar", job_site.pos, "saca la carretilla"),
					Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va con la carretilla a buscar " + what),
					Plan.take(int(store_haul.origen), src.centro, "carga %d %s" % [n, what], n),
					Plan.go_to(free_spot(beside(dst.uso, dst.centro), taken), "lleva %s %s" % [what, to]),
					Plan.drop(dst.centro, "descarga %s %s" % [what, to], int(store_haul.destino)),
					Plan.go_to(park, "devuelve la carretilla"),
					Plan.barrow(int(job_site.id), "dejar", job_site.pos, "deja la carretilla en su lugar")]
			else:
				plan = [Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va a buscar %s para llevar %s" % [what, to]),
					Plan.take(int(store_haul.origen), src.centro, "agarra %d %s" % [n, what], n),
					Plan.go_to(free_spot(beside(dst.uso, dst.centro), taken), "lleva %s %s" % [what, to]),
					Plan.drop(dst.centro, "deja %s %s" % [what, to], int(store_haul.destino))]
		"oficio" when not stall_fill.is_empty():   # el mercader (10·4a): a la pila (o al agua), y de vuelta al mostrador a acomodarlo
			var counter := Market.counter_spot(job_site)
			var n := int(stall_fill.n)
			match String(stall_fill.que):
				"ropa":   # el puesto de paños (5.51): de la pila de afuera a la suya, junto al mostrador
					var src: Dictionary = stocks.piles[int(stall_fill.pila)]
					var dst: Dictionary = stocks.piles[int(stall_fill.destino)]
					var item: String = Stocks.catalog(String(stall_fill.tipo)).get("varios", String(stall_fill.tipo))
					reserve = int(stall_fill.pila)
					reserve_n = n
					plan = [Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va a buscar %s para el puesto" % item),
						Plan.take(int(stall_fill.pila), src.centro, "agarra %s" % item, n),
						Plan.go_to(dst.uso, "lleva %s al puesto" % item),
						Plan.drop(dst.centro, "acomoda %s en el puesto" % item, int(stall_fill.destino))]
				"agua":
					var w: Dictionary = stall_fill.agua
					reserve_water_home = [int(job_site.id), n]
					var spots: Array = beside(w.uso, w.mira)
					if String(w.get("nombre", "")) == "del pozo":
						spots = around(w.mira, maxf(Vector2(w.uso.x - w.mira.x, w.uso.z - w.mira.z).length(), 1.1), w.uso, 8)
					plan = [Plan.go_to(free_spot(spots, taken), "va a buscar agua " + String(w.nombre) + " para el puesto"),
						Plan.fill(w.mira, "llena el balde", bool(w.get("lago", false))),
						Plan.go_to(counter, "lleva el agua al puesto"),
						Plan.store_home(int(job_site.id), Market.look_point(job_site), "acomoda el agua en el puesto")]
				_:
					var kind := String(stall_fill.tipo)
					var pile: Dictionary = stocks.piles[int(stall_fill.pila)]
					var item: String = Stocks.catalog(kind).get("nombre", kind)
					reserve = int(stall_fill.pila)
					reserve_n = n
					if PeopleBalance.is_fuel(kind): reserve_firewood = [int(job_site.id), n, n * PeopleBalance.fuel_heat(kind)]   # leña o carbón (7-dic)
					else: reserve_food = [int(job_site.id), n, kind]
					plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para el puesto" % item),
						Plan.take(int(stall_fill.pila), pile.centro, "ata la leña" if kind == "leña" else ("carga el carbón" if kind == "carbon" else "llena el canasto de %s" % item), n),
						Plan.go_to(counter, "lleva %s al puesto" % item),
						Plan.store_home(int(job_site.id), Market.look_point(job_site), "acomoda %s en el puesto" % item)]
		"puesto" when not job_site.is_empty() and Market.is_stall(job_site):   # el mercader con el puesto lleno: atiende detrás del mostrador
			var stay := p.rng.randf_range(20.0, 40.0)
			if idle_why == "no llegan al puesto":   # no va al mostrador al que no se llega: espera donde está (el revisor del pulido)
				plan = [Plan.wait(stay, "espera: no llegan al puesto")]
			else:
				plan = [Plan.go_to(Market.counter_spot(job_site), "va a su puesto"), Plan.wait(stay, "atiende el puesto: " + idle_why, Market.look_point(job_site))]
		"oficio" when not ox_drag.is_empty():   # el boyero (10·3b): al corral, el yugo, a la pila, carga la rastra, a la obra, y de vuelta
			var pen: Dictionary = job_site
			var ox: Dictionary = (ctx.get("oxen") as Oxen).get_ox(int(ox_drag.buey))
			var obra: Dictionary = ctx_sites.get_site(int(ox_drag.obra))
			var pile: Dictionary = stocks.piles[int(ox_drag.pila)]
			var n := int(ox_drag.n)
			var kind := String(ox_drag.que)
			var gate: Vector3 = Oxen.gate_points(pen)[0]
			var heavy := Oxen.load_words(kind, n)
			var bname := Sites.named(obra.tipo)
			reserve = int(ox_drag.pila)
			reserve_n = n
			reserve_haul = [int(ox_drag.obra), kind, n]
			reserve_ox = int(ox.id)
			plan = [Plan.go_to(gate, "va al corral a buscar a " + String(ox.nombre)),
				Plan.ox(int(ox.id), "tomar", ox.pos, "le pone el yugo a %s y le engancha la rastra" % String(ox.nombre)),
				Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva a %s a la pila" % String(ox.nombre)),
				Plan.take(int(ox_drag.pila), pile.centro, "carga %s en la rastra" % heavy, n),
				Plan.go_to(free_spot(_spots_around(ctx_sites, int(ox_drag.obra), pile.uso, p.rng), taken), "arrastra %s %s" % [heavy, Sites.named(obra.tipo, "a")]),
				Plan.hand_over(int(ox_drag.obra), obra.pos, "descarga %s en %s" % [heavy, bname]),
				Plan.go_to(gate, "devuelve a %s al corral" % String(ox.nombre)),
				Plan.ox(int(ox.id), "dejar", pen.pos, "le saca el yugo a " + String(ox.nombre))]
		"oficio" when job_rake >= 0:   # la salina (11d): al borde de un estanque, rastrilla un saco y a su pila
			reserve_rake = job_rake
			var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile("sal", job_site.pos), 0)]
			# Frente a la costra: los estanques se secan de adelante y de izquierda a derecha (SitesView.pond_state)
			var full := floori(Sites.salt_in(job_site) / (PeopleBalance.SALT_CAP / 6.0))
			var col := clampi(full - 1, 0, Sites.rake_count(job_site) - 1)
			var cols: Array = [col]   # si otro ya está ahí, la columna de al lado (lo encontró el revisor)
			for k in Sites.rake_count(job_site):
				if k != col: cols.append(k)
			var at := free_spot(cols.map(func(k): return Sites.rake_spot(job_site, k)), taken)
			for k in cols:
				if Sites.rake_spot(job_site, k).is_equal_approx(at): col = k
			plan = [Plan.go_to(at, "va a los estanques"),
				Plan.rake(job_rake, Sites.rake_look(job_site, col), "rastrilla sal"),
				Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva la sal a su pila"),
				Plan.drop(pile.centro, "deja un saco de sal en la pila")]
		"oficio" when not farm_job.is_empty():   # la granja: a su franja del campo; si es cosechar, lo lleva a la granja
			var fields: Fields = ctx.get("fields")
			var f: Dictionary = fields.get_field(int(farm_job.campo))
			var spot := fields.strip_spot(f, fields.taken(int(farm_job.campo), String(farm_job.tarea)))
			var task := String(farm_job.tarea)
			var crop := String(f.crop) if task == "cosechar" else Farming.planned(f)
			var name := String(PeopleBalance.CROPS[crop].nombre)
			var what: String = {"arar": "ara el campo para " + name, "sembrar": "siembra " + name, "cosechar": "cosecha " + name}[task]
			reserve_field = [int(farm_job.campo), task, int(farm_job.celdas)]
			plan = [Plan.go_to(free_spot(around(spot, 0.8, from, 6), taken), "va al campo"),
				Plan.farm(int(farm_job.campo), task, int(farm_job.celdas), spot + Vector3(0, 0, 1), what, crop)]
			if task == "cosechar":   # lo cosechado va a la pila de la granja (el trigo, en gavillas)
				var da := String(PeopleBalance.CROPS[crop].da)
				var to := stocks.drop_pile(da, job_site.pos)
				if to >= 0:
					var pile: Dictionary = stocks.piles[to]
					plan.append(Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva " + String(Stocks.catalog(da).get("nombre", da)) + " a la granja"))
					plan.append(Plan.drop(pile.centro, "deja la cosecha en la granja"))
		"oficio" when thresh_pile >= 0:   # la granja: una gavilla de la pila, a la era, a trillarla
			reserve = thresh_pile
			var pile: Dictionary = stocks.piles[thresh_pile]
			var era := Sites.floor_of(job_site)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar una gavilla para trillar"),
				Plan.take(thresh_pile, pile.centro, "agarra una gavilla"),
				Plan.go_to(free_spot(around(era, 0.9, from, 6), taken), "lleva la gavilla a la era"),
				Plan.thresh(int(job_site.id), era, "trilla el trigo")]
		"oficio" when job_salt >= 0:   # el saladero (11e): una bolsa de sal de la pila más cerca, a guardarla adentro
			reserve = job_salt
			var pile: Dictionary = stocks.piles[job_salt]
			var table := Sites.table_of(job_site)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar sal para el saladero"),
				Plan.take(job_salt, pile.centro, "agarra una bolsa de sal"),
				Plan.go_to(free_spot(around(table, 0.9, from, 6), taken), "lleva la sal al saladero"),
				Plan.store_salt(int(job_site.id), table, "guarda la sal en el saladero")]
		"oficio" when job_vats:   # el curtidor (12e): un balde de agua para las tinas
			var table := Sites.table_of(job_site)
			var w: Dictionary = nearest_water(water, table)
			var spots: Array = beside(w.uso, w.mira)
			if String(w.get("nombre", "")) == "del pozo":
				spots = around(w.mira, maxf(Vector2(w.uso.x - w.mira.x, w.uso.z - w.mira.z).length(), 1.1), w.uso, 8)
			plan = [Plan.go_to(free_spot(spots, taken), "va a buscar agua " + String(w.nombre) + " para las tinas"),
				Plan.fill(w.mira, "llena el balde", bool(w.get("lago", false))),
				Plan.go_to(free_spot(around(table, 1.2, from, 6), taken), "lleva el agua a la curtiduría"),
				Plan.pour_vats(int(job_site.id), table, "llena las tinas")]
		"oficio" when job_hide >= 0:   # el curtidor (12e): una piel de la pila del cazador, al caballete
			reserve = job_hide
			var pile: Dictionary = stocks.piles[job_hide]
			var table := Sites.table_of(job_site)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar una piel"),
				Plan.take(job_hide, pile.centro, "agarra una piel", 1),
				Plan.go_to(free_spot(around(table, 0.8, from, 6), taken), "lleva la piel a la curtiduría"),
				Plan.tan_hide(int(job_site.id), table, Clothing.TAN_S, "curte la piel y cose un abrigo")]
		"vestirse":   # a la pila de la curtiduría (12e), de la sastrería o de la zapatería (5.23), a buscar lo que le falta
			reserve = coat_pile
			var pile: Dictionary = stocks.piles[coat_pile]
			var words: Array = {"abrigo": ["un abrigo de piel", "agarra un abrigo", "se pone el abrigo de piel"], "ropa": ["ropa de lino", "agarra una túnica", "se pone la túnica de lino"],
				"zapatos": ["zapatos", "agarra un par de zapatos", "se pone los zapatos"]}[wear_kind]
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + String(words[0])),
				Plan.take(coat_pile, pile.centro, String(words[1]), 1),
				Plan.wear(String(words[2]))]
		"oficio" when not trap_job.is_empty():   # las nasas (10-dic, Traps): a revisarla o a repararla con lino
			var nasa: Dictionary = ctx_sites.get_site(int(trap_job.obra))
			var spot: Dictionary = harvest.nodes[int(trap_job.orilla)] if int(trap_job.orilla) >= 0 else {"pos": nasa.pos, "mira": nasa.pos}
			var stand: Vector3 = spot.pos
			if String(trap_job.tarea) == "revisar":
				plan = [Plan.go_to(stand, "va a revisar la nasa"), Plan.trap(int(nasa.id), spot.mira, "revisar", Traps.CHECK_S, "levanta la nasa y saca las anguilas")]
			else:
				var pile: Dictionary = stocks.piles[int(trap_job.lino)]
				reserve = int(trap_job.lino)
				reserve_n = Traps.REPAIR_LINO
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar lino para la nasa"),
					Plan.take(int(trap_job.lino), pile.centro, "agarra un atado de lino", Traps.REPAIR_LINO),
					Plan.go_to(stand, "lleva el lino a la nasa"),
					Plan.trap(int(nasa.id), spot.mira, "reparar", Traps.REPAIR_S, "remienda la nasa con el lino")]
		"oficio" when pen_task != "":   # los corrales (7-dic, Livestock): a juntar los huevos u ordeñar; o comida al comedero
			var sp := Livestock.info(String(job_site.tipo))
			var b := Basis(Vector3.UP, float(job_site.yaw))
			var sid := int(job_site.id)
			if pen_task == "recoger":
				var spot: Vector3 = job_site.pos + b * (sp.ordene as Vector3) if sp.has("ordene") else Sites.table_of(job_site)
				var verb := "va a ordeñar" if String(sp.da) == "leche" else "va a juntar los huevos"
				plan = [Plan.go_to(free_spot(around(spot, 0.7, from, 6), taken), verb), Plan.pen(sid, spot, "recoger", Livestock.COLLECT_S, String(sp.que))]
			else:
				var pile: Dictionary = stocks.piles[pen_feed]
				var n := maxi(Livestock.feed_trip(job_site, stocks.free_of(pen_feed)), 1)
				var feed: Dictionary = Stocks.catalog(String(sp.come))
				var trough: Vector3 = job_site.pos + b * (sp.comedero as Vector3)
				reserve = pen_feed
				reserve_n = n
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para las %ss" % [String(feed.get("nombre", sp.come)), String(sp.especie)]),
					Plan.take(pen_feed, pile.centro, "agarra %s" % (String(feed.get("uno", sp.come)) if n == 1 else "%d %s" % [n, String(feed.get("varios", feed.get("nombre", sp.come)))]), n),
					Plan.go_to(free_spot(around(trough, 0.8, from, 6), taken), "lo lleva al comedero"),
					Plan.pen(sid, trough, "alimentar", Livestock.FEED_S, "les echa %s en el comedero" % String(feed.get("nombre", sp.come)))]
		"oficio" when dry_task != "":   # el secadero (10-dic, Drying): a buscar pescado fresco y colgarlo, o a descolgar el seco
			var table := Sites.table_of(job_site)
			var work_at := free_spot(around(table, 0.9, from, 6), taken)
			var sid := int(job_site.id)
			if dry_task == "colgar":
				var pile: Dictionary = stocks.piles[dry_fish]
				var n := maxi(Drying.trip(job_site, stocks.free_of(dry_fish)), 1)
				reserve = dry_fish
				reserve_n = n
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar pescado fresco para el secadero"),
					Plan.take(dry_fish, pile.centro, "agarra %d pescados frescos" % n if n > 1 else "agarra un pescado fresco", n),
					Plan.go_to(work_at, "lleva el pescado al secadero"),
					Plan.drying(sid, table, "colgar", Drying.HANG_S, "cuelga el pescado en los palos")]
			else:
				plan = [Plan.go_to(work_at, "va a descolgar el pescado seco"), Plan.drying(sid, table, "descolgar", Drying.TAKE_S, "descuelga el pescado seco")]
		"oficio" when coal_task != "":   # la carbonera (7-dic, Charcoal): a buscar leña y apilarla, prenderla, vigilarla o abrirla
			var table := Sites.table_of(job_site)
			var work_at := free_spot(around(table, 0.9, from, 6), taken)
			var sid := int(job_site.id)
			match coal_task:
				"apilar":
					var pile: Dictionary = stocks.piles[coal_wood]
					var n := maxi(Charcoal.trip(job_site, stocks.free_of(coal_wood)), 1)
					reserve = coal_wood
					reserve_n = n
					plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar leña para la carbonera"),
						Plan.take(coal_wood, pile.centro, "agarra %d atados de leña" % n if n > 1 else "agarra un atado de leña", n),
						Plan.go_to(work_at, "lleva la leña a la carbonera"),
						Plan.charcoal(sid, table, "apilar", Charcoal.STACK_S, "apila la leña alrededor del palo")]
				"prender": plan = [Plan.go_to(work_at, "va a tapar la carbonera"), Plan.charcoal(sid, table, "prender", Charcoal.LIGHT_S, "la tapa con tierra y pasto y la prende")]
				"vigilar": plan = [Plan.go_to(work_at, "va a vigilar la carbonera"), Plan.charcoal(sid, table, "vigilar", Charcoal.WATCH_S, "vigila el humo y tapa los respiraderos")]
				_: plan = [Plan.go_to(work_at, "va a abrir la carbonera"), Plan.charcoal(sid, table, "abrir", Charcoal.OPEN_S, "abre la carbonera y rastrilla el carbón")]
		"oficio" when job_craft >= -1:   # un taller (Crafts): lo que pide de la pila más cerca, a la mesa, a trabajarlo
			var rc: Dictionary = job_recipe if not job_recipe.is_empty() else Sites.BUILDINGS[job_site.tipo].taller
			var table := Sites.table_of(job_site)
			var work_at := free_spot(around(table, 0.9, from, 6), taken)
			var fire := String(rc.get("fuego", "el horno"))   # el ahumadero: el fogón (7-dic)
			if job_fuel >= 0:   # el horno sin leña: primero, unos atados de la leñera
				reserve = job_fuel
				var fp: Dictionary = stocks.piles[job_fuel]
				var nf := mini(Crafts.FUEL_TRIP, mini(stocks.free_of(job_fuel), Crafts.FUEL_CAP - int(job_site.get("combustible", 0))))
				reserve_n = maxi(nf, 1)
				var fw := Crafts.fuel_word(rc)   # la leña de los hornos; la sal de la quesería (7-dic)
				var fuel_item := Stocks.catalog(String(rc.con))
				plan = [Plan.go_to(free_spot(beside(fp.uso, fp.centro), taken), "va a buscar %s para %s" % [fw, fire]),
					Plan.take(job_fuel, fp.centro, ("agarra %d atados de leña" % nf if nf > 1 else "agarra un atado de leña") if fw == "leña" else ("agarra %d %s" % [nf, String(fuel_item.get("varios", fw))] if nf > 1 else "agarra %s" % String(fuel_item.get("uno", fw))), maxi(nf, 1)),
					Plan.go_to(work_at, ("lleva %s a %s" % [Crafts.fuel_the(rc), fire]).replace(" a el ", " al ")),   # "al horno", no "a el horno"
					Plan.fuel(int(job_site.id), table, "carga leña en " + fire if fw == "leña" else "guarda %s en %s" % [Crafts.fuel_the(rc), fire])]
			elif job_craft >= 0:
				reserve = job_craft
				var pile: Dictionary = stocks.piles[job_craft]
				var n := int(rc.get("n_de", 1))
				reserve_n = n   # las n que va a buscar, no una (el revisor del 7-dic: con el ahumadero, alguien comía el segundo pescado y la tanda fallaba en la mesa)
				var item: Dictionary = PeopleBalance.FOODS.get(String(rc.de), PeopleBalance.ITEMS.get(String(rc.de), {}))
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), String(rc.get("va", "va a buscar lo que necesita"))),
					Plan.take(job_craft, pile.centro, "agarra %s" % (String(item.get("uno", rc.de)) if n == 1 else "%d %s" % [n, String(item.get("varios", item.get("nombre", rc.de)))]), n),
					Plan.go_to(work_at, "lo lleva a la mesa"),
					Plan.craft(int(job_site.id), table, float(rc.s), String(rc.que), String(rc.get("herramienta", "martillo")))]
			else:
				plan = [Plan.go_to(work_at, "va a trabajar"), Plan.craft(int(job_site.id), table, float(rc.s), String(rc.que), String(rc.get("herramienta", "martillo")))]
		"oficio" when job_fish >= 0:   # el saladero (11e): pescado fresco de la pila más cerca, a la mesa, a salarlo
			reserve = job_fish
			var pile: Dictionary = stocks.piles[job_fish]
			var table := Sites.table_of(job_site)
			var n := mini(PeopleBalance.SALT_BATCH, mini(maxi(stocks.free_of(job_fish), 1), salt_left))
			reserve_n = n   # las que va a buscar, no una (fase 5 de Gemini, 8-dic)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar pescado fresco para salar"),
				Plan.take(job_fish, pile.centro, "agarra pescado fresco", n),
				Plan.go_to(free_spot(around(table, 0.9, from, 6), taken), "lleva el pescado a la mesa del saladero"),
				Plan.salt_fish(int(job_site.id), table, "sala el pescado")]
		"abastecer":   # a la pila de leña (o de carbón, 7-dic), de a dos, y a guardarla en su casa
			reserve = wood_pile
			reserve_n = mini(PeopleBalance.FIREWOOD_CARRY, maxi(stocks.free_of(wood_pile), 1))   # los dos atados, no uno (fase 5 de Gemini, 8-dic: reservaba 1 y sacaba 2)
			var pile: Dictionary = stocks.piles[wood_pile]
			var fuel := String(pile.tipo)
			var word := "carbón" if fuel == "carbon" else "leña"
			reserve_firewood = [int(home.id), PeopleBalance.FIREWOOD_CARRY, PeopleBalance.FIREWOOD_CARRY * PeopleBalance.fuel_heat(fuel)]   # los demás vecinos ya la cuentan
			var bed: String = ctx.get("bed", "su choza")
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para %s" % [word, bed]),
				Plan.take(wood_pile, pile.centro, "agarra " + word, PeopleBalance.FIREWOOD_CARRY),
				Plan.go_to(Sites.door_of(home), "lleva %s a %s" % [word, bed]),
				Plan.store_home(int(home.id), home.pos, "guarda %s en %s" % [word, bed])]
			plan[3]["fuego"] = true   # el viaje de combustible (PeopleSim._urgent lo reconocía por "guarda leña" y cortaba el de carbón en bucle: revisión de Gemini, 8-dic)
		"rescatar":   # al caído (12c): lo levanta, se lo carga al hombro y lo lleva a su cama
			var q := rescue_of
			var bed: Array = ctx.get("care_bed", func(_x): return []).call(q.position)   # una cama de la curandera si hay y no queda mucho más lejos (12d)
			if bed.is_empty(): bed = ctx.get("bed_near", func(_x, _w): return [camp, -1]).call(q.position, q)   # si no, la cama más cerca: cargado se camina despacio
			var who := q.name.get_slice(" ", 0)
			plan = [Plan.go_to(Hunting.stalk_point(q.position, from, 0.9), "corre a levantar a " + who),
				Plan.rescue(q.id, q.position, "levanta a " + who),
				Plan.go_to(bed[0], ("lleva a %s a la choza de la curandera" if bed.size() > 2 else "lleva a %s a la cama más cerca") % who),
				Plan.lay_down(q.id, int(bed[1]), "acuesta a " + who, int(bed[2]) if bed.size() > 2 else -1)]
		"reposar":   # herido (12c): a una cama de la curandera si hay libre (12d); si no, a la suya
			var care: Array = ctx.get("care_bed", func(_x): return []).call(from) if p.wounded else []
			if not care.is_empty():
				plan = [Plan.go_to(care[0], "va a la choza de la curandera: está %s" % ("herida" if p.sex == "f" else "herido")), Plan.patient(int(care[1]), int(care[2]), PeopleSim.REST_S, "se repone en la choza de la curandera")]
			else:
				var bed: Array = ctx.get("bed_of", func(_x): return [camp, -1]).call(p)
				plan = [Plan.go_to(bed[0], "va a acostarse: está %s" % ("herida" if p.sex == "f" else "herido")), Plan.rest(PeopleSim.REST_S, "repone sus heridas en " + String(ctx.get("bed", "su cama")))]
				if int(bed[1]) < 0: plan[1]["raso"] = true   # sin casa: al raso, en su manta (8-dic)
		"curarse":   # a la mesa de la curandera, a que le cure la herida (12d) o lo atienda enfermo (12f)
			var seat := Healing.patient_spot(care_site)
			var ill := p.sick != "" and not (p.wounded and p.health < Healing.TREAT_BELOW)
			plan = [Plan.go_to(free_spot([seat, seat + Vector3(0.9, 0, 0.3), seat + Vector3(-0.9, 0, 0.3)], taken), ("va a que la curandera %s atienda" % ("la" if p.sex == "f" else "lo")) if ill else "va a que le curen la herida"),
				Plan.await_care(int(care_site.id), care_site.pos + Basis(Vector3.UP, float(care_site.yaw)) * Vector3(Sites.BUILDINGS[care_site.tipo].get("mesa", Vector3.ZERO)), Healing.WAIT_S, ("espera sentada que la atiendan" if p.sex == "f" else "espera sentado que lo atiendan") if ill else ("espera sentada que le curen la herida" if p.sex == "f" else "espera sentado que le curen la herida"))]
		"guardar_cama":   # enfermo (12f): a su cama (la casa o la carpa), un rato, y vuelve a decidir
			var bed: Array = ctx.get("bed_of", func(_x): return [camp, -1]).call(p)
			var what := String(Sickness.KINDS[p.sick].nombre)
			plan = [Plan.go_to(bed[0], "va a acostarse: tiene " + what), Plan.rest(SICK_REST_S, "hace cama en %s: tiene %s" % [String(ctx.get("bed", "su cama")), what])]
			if int(bed[1]) < 0: plan[1]["raso"] = true
		"oficio" when care_patient != null:   # la curandera (12d): le cura la herida, a su mesa o en la cama
			var in_bed := String(care_patient.current_step().get("k", "")) == "paciente"
			var who := care_patient.name.get_slice(" ", 0)
			plan = [Plan.go_to(Sites.door_of(job_site) if in_bed else Healing.healer_spot(job_site), "va a curar a " + who),
				Plan.treat(care_patient.id, int(job_site.id), job_site.pos if in_bed else care_patient.position, ("atiende a " + who) if care_patient.sick != "" and not care_patient.wounded else "le cura la herida a " + who)]   # al de la cama, mirando a la choza
		"oficio" when care_garden:   # la curandera (12d): un atado de hierbas de su huerta
			var g := Healing.garden_spot(job_site)
			plan = [Plan.go_to(g, "va a su huerta"), Plan.garden(int(job_site.id), g + Vector3(0.0, 0.0, 0.01), "junta hierbas en su huerta")]
		"oficio" when hunt_carcass >= 0:   # el cazador (12b): trae lo cazado y lo carnea en su mesa
			var wild: Wildlife = ctx.get("wildlife")
			var c: Dictionary = wild.carcasses[hunt_carcass]
			var table := Sites.table_of(job_site)
			var name: String = Hunting.prey_words(String(c.especie), bool(c.macho))[0]
			if int(c.get("mesa", -1)) == int(job_site.id):
				plan = [Plan.go_to(Hunting.butcher_spot(job_site), "va a la mesa de carnear"), Plan.butcher(int(job_site.id), hunt_carcass, table, "carnea " + name)]
			else:
				plan = [Plan.go_to(Hunting.stalk_point(c.pos, from, 1.1), "va a buscar " + name + " cazado"),
					Plan.lift_prey(hunt_carcass, c.pos, "se carga " + name + " al hombro"),
					Plan.go_to(Hunting.butcher_spot(job_site), "lleva " + name + " a la cabaña"),
					Plan.butcher(int(job_site.id), hunt_carcass, table, "carnea " + name)]
		"oficio" when guard_on:   # el vigía (8-dic, Watchtower): sube a la torre; arriba le tira a lo que se acerque
			plan = _watch_plan(job_site, p, "le tira a lo que se acerca a la torre")
		"puesto" when guard_on:
			plan = _watch_plan(job_site, p, "vigila desde la torre")
		"oficio" when not hunt_equip.is_empty():   # el cazador (7-dic, Archery): antes de salir, el arco y las flechas
			plan = []
			if int(hunt_equip[0]) >= 0:
				var bpile: Dictionary = stocks.piles[int(hunt_equip[0])]
				reserve = int(hunt_equip[0])
				plan += [Plan.go_to(free_spot(beside(bpile.uso, bpile.centro), taken), "va a buscar un arco"),
					Plan.take(int(hunt_equip[0]), bpile.centro, "agarra un arco", 1),
					Plan.equip("se cuelga el arco")]
			if int(hunt_equip[1]) >= 0 and int(hunt_equip[2]) > 0:
				var apile: Dictionary = stocks.piles[int(hunt_equip[1])]
				if reserve < 0:
					reserve = int(hunt_equip[1])
					reserve_n = int(hunt_equip[2])
				plan += [Plan.go_to(free_spot(beside(apile.uso, apile.centro), taken), "va a buscar flechas"),
					Plan.take(int(hunt_equip[1]), apile.centro, "agarra %d flechas" % int(hunt_equip[2]), int(hunt_equip[2])),
					Plan.equip("llena el carcaj")]
		"oficio" when hunt_prey >= 0:   # el cazador (12b): sale a cazar
			var wild: Wildlife = ctx.get("wildlife")
			var a: Dictionary = wild.animals[hunt_prey]
			var table := Sites.table_of(job_site)
			var words: Array = Hunting.prey_words(String(a.especie), bool(a.macho))   # (el revisor: "el ciervo" también a la cierva; 12c-2: y al jabalí)
			var la: String = words[0]
			plan = [Plan.hunt(hunt_prey, int(job_site.id), a.pos, "caza " + String(words[1])),
				Plan.lift_prey(hunt_prey, a.pos, "se carga %s al hombro" % la),
				Plan.go_to(Hunting.butcher_spot(job_site), "lleva %s a la cabaña" % la),
				Plan.butcher(int(job_site.id), hunt_prey, table, "carnea " + la)]
		"oficio":   # su puesto: lo más cerca de su zona, y a la pila de su edificio
			if plant_node >= 0:   # replantar: va al lugar talado y planta un retoño
				reserve_node = plant_node
				reserve_job = true
				var pn: Dictionary = harvest.nodes[plant_node]
				plan = [Plan.go_to(harvest.stand_point(plant_node, from), "va a plantar un retoño"),
					Plan.plant(plant_node, PeopleBalance.PLANT_S, pn.pos, "planta un retoño", int(job_site.id))]
			else:
				reserve_node = job_node
				reserve_job = true
				var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
				var n: Dictionary = harvest.nodes[job_node]
				var h: Dictionary = PeopleBalance.HARVEST[n.tipo]
				var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile(h.da, job_site.pos), 0)]
				var item: String = Stocks.catalog(h.da).get("nombre", h.da)
				var secs: float = h.s
				if n.tipo == "pesca":   # pescar: cuánto tarda en picar es de cada vez; en invierno, más (11b)
					secs *= p.rng.randf_range(0.75, 1.3)   # en invierno tarda lo mismo y saca menos (Harvest.take, FISH_WINTER_N)
				plan = [Plan.go_to(harvest.stand_point(job_node, from), "va a trabajar de " + Jobs.title(job_site.tipo, p.sex)),
					Plan.work(job_node, secs, h.anim, n.get("mira", n.get("c", n.pos)), h.que, int(job_site.id))]
				if info.has("convierte"):   # la leñera (paso 11): parte el tronco ahí mismo y lleva la leña a su pila
					var to := String(info.convierte.a)
					pile = stocks.piles[maxi(stocks.drop_pile(to, job_site.pos), 0)]
					item = Stocks.catalog(to).get("nombre", to)
					plan.append(Plan.split(int(job_site.id), n.get("c", n.pos), "parte el tronco en leña"))
				plan += [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva " + item + " " + Sites.named(job_site.tipo, "a")),
					Plan.drop(pile.centro, "deja " + item + " en la pila")]
		"puesto":   # en su zona no queda nada: espera en la puerta de su edificio
			var stay := p.rng.randf_range(20.0, 40.0)
			plan = [Plan.go_to(free_spot(_spots_around(sites, int(job_site.id), from, p.rng), taken), "va a su puesto"),
				Plan.wait(stay, "espera en su puesto: " + idle_why)]
		"campamento":   # sin nada que hacer: espera en el claro
			var stay := p.rng.randf_range(20.0, 45.0)
			plan = [Plan.go_to(free_spot(camp_spots(camp, p.rng), taken), "va al campamento"), Plan.wait(stay, "espera en el campamento")]
		"casa":   # vive aparte (10c): espera en la puerta de su casa
			var stay := p.rng.randf_range(20.0, 45.0)
			var door := Sites.door_of(home)
			var bed: String = ctx.get("bed", "su casa")
			plan = [Plan.go_to(free_spot(around(door, 1.6, from, 8), taken), "va a " + bed), Plan.wait(stay, "espera en " + bed)]
		"comer":
			var name: String = PeopleBalance.FOODS[food].nombre
			if eat_home:   # de la despensa de su casa (10a)
				var door := Sites.door_of(home)
				var at_pile := -1
				reserve_pantry = [int(home.id), food]
				var bed: String = ctx.get("bed", "su casa")
				plan = [Plan.go_to(free_spot(around(door, 1.4, from, 6), taken), "va a comer a " + bed),
					Plan.take_home(int(home.id), food, home.pos, "agarra " + name + " de la despensa"),
					Plan.eat("come " + name + " en " + bed)]
			elif not eat_stall.is_empty():   # de lo que guarda el puesto de mercado (con las pilas vacías)
				reserve_pantry = [int(eat_stall.id), food]
				plan = [Plan.go_to(free_spot(Market.front_spots(eat_stall), taken), "va a comer al puesto de mercado"),
					Plan.take_home(int(eat_stall.id), food, eat_stall.pos, "agarra " + name + " del puesto"),
					Plan.eat("come " + name + " junto al puesto")]
			else:
				reserve = food_pile(stocks, food, from, ctx)
				var pile: Dictionary = stocks.piles[reserve]
				# Se sienta en el campamento si la pila es de ahí; si es de un granero o de una choza
				# lejos (10c), al lado de la pila: si no, sacaba la comida a 8 m de su casa y caminaba
				# 276 m al campamento para comerla (lo encontró la sonda de la mudanza)
				var seats: Array = camp_spots(camp, p.rng) if eats_at_camp(pile.uso, camp) else around(pile.uso, 2.2, from, 8)
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + name),
					Plan.take(reserve, pile.centro, "agarra " + name),
					Plan.go_to(free_spot(seats, taken), "se sienta a comer"),
					Plan.eat("come " + name)]
		"despensa":   # a la pila, de a FOOD_CARRY raciones de lo que menos tiene la casa, a guardarlas (10a)
			reserve = pantry_pile
			reserve_n = mini(PeopleBalance.FOOD_CARRY, maxi(stocks.free_of(pantry_pile), 1))   # las que lleva, no una (fase 5 de Gemini, 8-dic: reservaba 1 y sacaba 4)
			reserve_food = [int(home.id), PeopleBalance.FOOD_CARRY, pantry_kind]   # los demás de la casa ya las cuentan (y qué trae)
			var pile: Dictionary = stocks.piles[pantry_pile]
			var bed: String = ctx.get("bed", "su casa")
			var what: String = String(PeopleBalance.FOODS[pantry_kind].nombre)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + what + " para " + bed),
				Plan.take(pantry_pile, pile.centro, "agarra " + what, PeopleBalance.FOOD_CARRY),
				Plan.go_to(Sites.door_of(home), "lleva " + what + " a " + bed),
				Plan.store_home(int(home.id), home.pos, "guarda comida en " + bed)]
		"beber" when drink_home:   # un trago del agua de su casa (10b)
			reserve_drink = int(home.id)
			var bed: String = ctx.get("bed", "su casa")
			var door := Sites.door_of(home)
			plan = [Plan.go_to(free_spot(around(door, 1.4, from, 6), taken), "va a tomar agua a " + bed),
				Plan.drink(home.pos, "toma agua en " + bed, int(home.id))]
		"agua":   # a llenar el balde en el agua más cerca y a la casa (10b)
			reserve_water_home = [int(home.id), PeopleBalance.WATER_CARRY]
			var w: Dictionary = nearest_water(water, Sites.door_of(home))
			var spots: Array = beside(w.uso, w.mira)
			if String(w.get("nombre", "")) == "del pozo":
				spots = around(w.mira, maxf(Vector2(w.uso.x - w.mira.x, w.uso.z - w.mira.z).length(), 1.1), w.uso, 8)
			var bed: String = ctx.get("bed", "su casa")
			plan = [Plan.go_to(free_spot(spots, taken), "va a buscar agua " + String(w.nombre) + " para " + bed),
				Plan.fill(w.mira, "llena el balde", bool(w.get("lago", false))),
				Plan.go_to(Sites.door_of(home), "lleva agua a " + bed),
				Plan.store_home(int(home.id), home.pos, "guarda el agua en " + bed)]
		"beber":
			var w: Dictionary = nearest_water(water, from)
			var spots: Array = beside(w.uso, w.mira)
			if String(w.get("nombre", "")) == "del pozo":
				spots = around(w.mira, maxf(Vector2(w.uso.x - w.mira.x, w.uso.z - w.mira.z).length(), 1.1), w.uso, 8)
			plan = [Plan.go_to(free_spot(spots, taken), "va a tomar agua " + String(w.nombre)),
				Plan.drink(w.mira, "toma agua " + String(w.nombre), -1, bool(w.get("lago", false)))]
		"dormir":   # en su cama si queda cerca (o con frío); si no, donde está (7-dic)
			var bed: String = ctx.get("bed", "su manta")
			if sleeps_in_bed(from, tent, float(ctx.get("air", 15.0))):
				var sleep := Plan.sleep("duerme al raso, sobre su manta" if bed == "su manta" else "duerme en " + bed)
				if bed == "su manta": sleep["raso"] = true   # a la vista (8-dic: sin carpas)
				plan = [Plan.go_to(tent, "va a " + bed), sleep]
			else:
				var nap := Plan.sleep("duerme donde está (" + bed + " queda lejos)" if tent != Vector3.INF else "duerme donde está")
				nap["suelo"] = true
				plan = [nap]
		"plaza":   # al atardecer, la ronda en el medio del campamento, mirando al medio
			var stay := p.rng.randf_range(25.0, 40.0) * (1.4 if "sociable" in p.traits else 1.0)
			# con más de diez, la ronda de afuera; los lugares son fijos (ring_start): girados hacia cada uno, la de adentro se llenaba con siete
			var ring := around(camp, PeopleBalance.PLAZA_RING, ring_start(camp, from, 10), 10) + around(camp, PeopleBalance.PLAZA_RING_OUT, ring_start(camp, from, 16), 16)
			plan = [Plan.go_to(free_spot(ring, taken), "va a la plaza"), Plan.wait(stay, "charla en la plaza", camp)]
		"abrigarse":   # con frío: a su choza o a su carpa, hasta entrar en calor (paso 8.2)
			var bed: String = ctx.get("bed", "su manta")
			plan = [Plan.go_to(tent, "tiene frío: va a " + bed), Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en " + bed)]
			if bed == "su manta": plan[1]["raso"] = true   # junto al fuego del campamento, a la vista (8-dic)
		"cosechar":
			reserve_node = node
			var n: Dictionary = harvest.nodes[node]
			var h: Dictionary = PeopleBalance.HARVEST[n.tipo]
			var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile(h.da, n.pos), 0)]   # la más cerca de lo cosechado (un depósito junto al bosque)
			var item: String = Stocks.catalog(h.da).get("nombre", h.da)
			plan = [Plan.go_to(harvest.stand_point(node, from), "va a cosechar"),
				Plan.work(node, h.s, h.anim, n.get("c", n.pos), h.que),
				Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva " + item + " a la pila"),
				Plan.drop(pile.centro, "deja " + item + " en la pila")]
		"acarrear":
			var kind: String = haul[1]
			reserve = stocks.pile_of(kind, from)
			reserve_haul = haul
			var pile: Dictionary = stocks.piles[reserve]
			var site: Dictionary = sites.get_site(haul[0])
			var item: String = Stocks.catalog(kind).get("nombre", kind)
			var bname: String = Sites.named(site.tipo)
			# Con una carretilla libre de un depósito cerca de la pila, lo de cuatro viajes de una vez (10·2)
			var loads: int = mini(sites.missing(haul[0], kind) - int(ctx.get("ox_hold", {}).get(int(haul[0]), {}).get(kind, 0)), stocks.free_of(reserve))
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso, Barrows.PICKUP_M, now) if Barrows.worth(float(loads)) else {}
			if not depot.is_empty():
				var n: int = mini(Barrows.load_for(1), loads)
				var park := free_spot(_beside_barrows(Barrows.stand_point(depot)), taken)   # dos que van a buscar las dos no se paran en el mismo lugar
				reserve_haul = [haul[0], kind, n]
				reserve_barrow = int(depot.id)
				reserve_n = n
				plan = [Plan.go_to(park, "va a buscar la carretilla del depósito"),
					Plan.barrow(int(depot.id), "tomar", depot.pos, "saca la carretilla"),
					Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va con la carretilla a buscar " + item + " para " + bname),
					Plan.take(reserve, pile.centro, "carga %d %s" % [n, item], n),
					Plan.go_to(free_spot(_spots_around(sites, haul[0], pile.uso, p.rng), taken), "lleva %d %s %s" % [n, item, Sites.named(site.tipo, "a")]),
					Plan.hand_over(haul[0], site.pos, "descarga " + item + " en " + bname),
					Plan.go_to(park, "devuelve la carretilla"),
					Plan.barrow(int(depot.id), "dejar", depot.pos, "deja la carretilla en su lugar")]
			else:
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + item + " para " + bname),
					Plan.take(reserve, pile.centro, "agarra " + item),
					Plan.go_to(free_spot(_spots_around(sites, haul[0], pile.uso, p.rng), taken), "lleva " + item + " " + Sites.named(site.tipo, "a")),
					Plan.hand_over(haul[0], site.pos, "deja " + item + " en " + bname)]
		"tumba":   # a arrodillarse un rato junto a la tumba de los suyos (11.5·4d)
			p.visited_day = day
			var gs: Dictionary = visit.obra
			var spot := Mourning.visit_spot(gs, int(visit.lugar))
			var side: Vector3 = Basis(Vector3.UP, float(gs.yaw)) * Vector3(0.45, 0.0, 0.0)
			var kneel := Plan.wait(Mourning.VISIT_S, "llora a %s junto a su tumba" % visit.nombre, Cemetery.plot_world(gs, int(visit.lugar)))
			kneel["duelo"] = true
			plan = [Plan.go_to(free_spot([spot, spot + side, spot - side], taken), "va a la tumba de " + visit.nombre), kneel]
		"enterrar":   # al cuerpo, al hombro, y al cementerio o a la fosa común (11.5·4c)
			var body: Dictionary = deaths.get_dead(int(burial.muerto))
			var site: Dictionary = sites.get_site(int(burial.obra))
			var plot := int(burial.lugar)
			var at: Vector3 = body.pos
			var side: Vector3 = Basis(Vector3.UP, float(body.giro)) * Vector3(0.75, 0.0, 0.0)
			var stranger := bool(body.get("enemigo", false))
			var who := "un forastero" if stranger else String(body.get("nombre", "alguien"))
			var him := "la" if String(body.get("sexo", "m")) == "f" and not stranger else "lo"
			reserve_burial = [int(burial.muerto), int(burial.obra), plot]
			plan = [Plan.go_to(free_spot([at + side, at - side], taken), "va a buscar el cuerpo de " + who),
				Plan.lift(int(burial.muerto), at, "levanta el cuerpo de " + who)]
			if plot >= 0:
				plan += [Plan.go_to(Burials.dig_spot(site, plot), "lleva a %s al cementerio" % who),
					Plan.bury(int(burial.muerto), int(burial.obra), plot, Cemetery.plot_world(site, plot), "cava la tumba de %s y %s entierra" % [who, him])]
			else:
				plan += [Plan.go_to(Burials.pit_spot(site), "lleva el cuerpo de %s a la fosa común" % who),
					Plan.bury(int(burial.muerto), int(burial.obra), -1, site.pos, "echa el cuerpo en la fosa común")]
		"apisonar":   # al medio del tramo, con la pala, mirando hacia adelante (13a); con la grava o el empedrado, igual (13c)
			reserve_road = road_job
			var road: Dictionary = roads.get_road(int(road_job[0]))
			var k := int(road_job[1])
			var tr: Dictionary = road.tramos[k]
			var mid := Roads.mid_of(road, k)
			var along := Roads.look_of(road, k) - mid
			along = along.normalized() if along.length() > 0.01 else Vector3.FORWARD
			var aside := along.cross(Vector3.UP) * 0.8
			var lvl := maxi(Roads.next_level(tr), 0)
			var words: Array = [["va a apisonar el camino", "apisona el camino"], ["va a echar la grava", "echa la grava en el camino"], ["va a empedrar el camino", "asienta el empedrado"]][lvl]
			plan = [Plan.go_to(free_spot([mid, mid + aside, mid - aside, mid - along * 1.5], taken), String(words[0])),
				Plan.tamp(int(road_job[0]), k, float(tr.a), Roads.seconds_of(tr), Roads.look_of(road, k), String(words[1]), lvl)]
		"piedra_camino":   # de la pila al borde del tramo que se mejora (13c); con la carretilla del depósito, si conviene (10·2)
			var rid := int(road_stone[0])
			var k := int(road_stone[1])
			var road: Dictionary = roads.get_road(rid)
			var tr: Dictionary = road.tramos[k]
			reserve = stocks.pile_of("piedra", from)
			var pile: Dictionary = stocks.piles[reserve]
			var mid := Roads.mid_of(road, k)
			var along := Roads.look_of(road, k) - mid
			along = along.normalized() if along.length() > 0.01 else Vector3.FORWARD
			var aside := along.cross(Vector3.UP) * (Roads.HALF + 0.5)   # al borde: la pila de piedras va al costado, como el panel UPGRADING
			var heap := Roads.heap_at(road, k)   # junto a la pila de ese tramo (RoadsView la dibuja ahí)
			var out := (heap - mid).normalized() if (heap - mid).length() > 0.01 else aside.normalized()
			var drop := free_spot([heap + out * 0.7, heap + along * 0.8 + out * 0.4, heap - along * 0.8 + out * 0.4, mid + aside, mid - aside], taken)
			var loads: int = mini(roads.stone_missing(rid, k), mini(stocks.free_of(reserve), road_stone_free(stocks, sites)))
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso, Barrows.PICKUP_M, now) if sites and Barrows.worth(float(loads)) else {}
			var n := 1
			if not depot.is_empty():
				n = mini(Barrows.load_for(1), loads)
				var park := free_spot(_beside_barrows(Barrows.stand_point(depot)), taken)
				reserve_barrow = int(depot.id)
				reserve_n = n
				plan = [Plan.go_to(park, "va a buscar la carretilla del depósito"),
					Plan.barrow(int(depot.id), "tomar", depot.pos, "saca la carretilla"),
					Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va con la carretilla a buscar piedra para el camino"),
					Plan.take(reserve, pile.centro, "carga %d piedras" % n, n),
					Plan.go_to(drop, "lleva %d piedras al camino" % n),
					Plan.road_stone(rid, k, float(tr.a), mid, "descarga la piedra junto al camino"),
					Plan.go_to(park, "devuelve la carretilla"),
					Plan.barrow(int(depot.id), "dejar", depot.pos, "deja la carretilla en su lugar")]
			else:
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar piedra para el camino"),
					Plan.take(reserve, pile.centro, "agarra una piedra"),
					Plan.go_to(drop, "lleva la piedra al camino"),
					Plan.road_stone(rid, k, float(tr.a), mid, "deja la piedra junto al camino")]
			reserve_road_stone = [rid, k, n]
		"construir":
			reserve_build = site_build
			var site: Dictionary = sites.get_site(site_build)
			plan = [Plan.go_to(free_spot(_spots_around(sites, site_build, from, p.rng), taken), "va a construir"),
				Plan.build(site_build, Sites.BUILD_CHUNK, site.pos, ("desarma " + Sites.named(site.tipo)) if Sites.demolishing(site) else ((("mejora el ayuntamiento (lo hace %s)" % TownHall.title(int(site.mejora.nivel)).to_lower()) if String(site.tipo) == TownHall.TIPO else ("mejora la casa (la hace %s)" % HouseLevels.title(int(site.mejora.nivel)).to_lower())) if site.has("mejora") else "construye " + Sites.named(site.tipo)))]
	# Lo eligió por estar a mano (at_hand_first): el paso lo dice, y el corte del frío exime solo ese (PeopleSim._meal_at_hand)
	if hand.has(best):
		for st in plan:
			if String(st.get("k", "")) == best: st["a_mano"] = true
	return {"plan": plan, "why": ranked(scores, best), "frio_puesto": job_cold, "reserve": reserve, "reserve_node": reserve_node, "reserve_haul": reserve_haul, "reserve_build": reserve_build, "reserve_job": reserve_job, "reserve_firewood": reserve_firewood, "reserve_rake": reserve_rake, "reserve_pantry": reserve_pantry, "reserve_food": reserve_food,
		"reserve_drink": reserve_drink, "reserve_water": reserve_water_home, "reserve_granary": reserve_granary, "reserve_field": reserve_field, "reserve_barrow": reserve_barrow, "reserve_n": reserve_n, "reserve_ox": reserve_ox, "reserve_burial": reserve_burial, "reserve_road": reserve_road, "reserve_road_stone": reserve_road_stone}

## Lugares al borde de una obra, del lado de `from` y un poco corridos (así dos que llegan
## juntos no quedan uno encima del otro: free_spot elige el libre).
static func _spots_around(sites: Sites, id: int, from: Vector3, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for k in 5: out.append(sites.stand_point(id, from + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))))
	return out

## Por qué espera la granja (la siembra): sin campos en su área, la estación que no es, o sin semilla.
static func farm_wait(fields: Fields, farm: Dictionary, season: int, stocks: Stocks) -> String:
	if fields == null: return "no hay campos en su área"
	var reach := float(Sites.BUILDINGS[farm.tipo].get("area", 40.0))
	var mine := fields.fields.filter(func(f): return Vector2(f.pos.x - farm.pos.x, f.pos.z - farm.pos.z).length() <= reach)
	if mine.is_empty(): return "no hay campos en su área: trazá uno cerca"
	for f in mine:
		var crop := Farming.planned(f)
		if crop != "barbecho" and not f.get("rest", false) and String(f.stage) == "arado" and Farming.can_sow(crop, season) and stocks.seed_of(crop) < Farming.seed_need(f, crop) * (1.0 - float(f.work)) - 0.001:
			return "falta semilla de " + String(PeopleBalance.CROPS[crop].nombre)
	if season == 3: return "es invierno: la tierra está helada"
	return "los campos esperan su estación"

## Por qué espera el saladero (puro, 11e): "" si puede trabajar. Sin pescado fresco no hay qué salar;
## sin sal guardada ni en las pilas, no hay con qué.
static func salt_wait(has_fish: bool, salt_left: int, has_salt_pile: bool) -> String:
	if not has_fish: return "no hay pescado fresco para salar"
	if salt_left <= 0 and not has_salt_pile: return "no hay sal: que rastrillen en la salina"
	return ""

## ¿Trabaja? (adultos y ancianos, a cualquier hora: la noche es solo visual, 7-dic): los que van a buscar
## leña, cosechan y construyen. Los niños no salen (por eso no se los saca de abrigarse: el revisor).
static func is_laborer(p: Person, day: int) -> bool:
	return p.stage(float(day)) != "nino"

## ¿Se puede plantar un retoño ahí? (replantar) Nunca en un camino, un campo ni la planta de una obra
## (lo talado para levantarla queda talado: Sites.set_clearing).
static func replant_free(q: Vector3, ctx: Dictionary) -> bool:
	var roads: Roads = ctx.get("roads")
	if roads and roads.near(q, 1.0): return false
	var fields: Fields = ctx.get("fields")
	if fields:
		for f in fields.fields:
			var poly := PackedVector2Array()
			for c in Fields.outline(f): poly.append(Vector2(c.x, c.z) if c is Vector3 else Vector2(c))
			if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), poly): return false
	var sites: Sites = ctx.get("sites")
	if sites:
		for s in sites.sites:
			if Walls.is_wall(String(s.tipo)):   # la empalizada (7-dic): a lo largo, no un círculo del tipo
				if Sites.edge_dist(s, q) < 1.5: return false
				continue
			# Toda la huella que se limpia (la de FellingView: planta, pilas, el cementerio del tamaño que se
			# trazó) y un metro para el tronco y el paso. Con el radio de la planta y 1,5 faltaban de 0,1 a
			# 1,7 m y el cementerio de 11×5 cuidaba 7,5 de sus 10,6 (el revisor del 6-dic)
			var r := maxf(Sites.cover_radius(String(s.tipo), s), Sites.clearing_radius(String(s.tipo))) + 1.0
			if Vector2(q.x - s.pos.x, q.z - s.pos.z).length() < r: return false
	return true

## ¿El del depósito sin nada que traer ayuda como peón? (puro, la tanda de almacenes) Sí, como el boyero: su gente es la
## que sobra (Jobs.LAST) y con las pilas del leñador y la cantera vacías no deja a la aldea sin quien acarree y construya.
## El almacén y el granero no: esperan en su puesto (5.35).
static func store_idle_helps(job_site: Dictionary, has_haul: bool) -> bool:
	return not has_haul and String(job_site.get("tipo", "")) in Jobs.LAST

## ¿El del puesto parado ayuda como peón? (puro, 7-dic) En invierno: la tierra está helada, no hay bayas y la leñera
## llegó a su meta, y en Manor Lords el jugador pasa esas familias a otra cosa a mano. Los servicios no: la curandera
## (los enfermos del invierno la esperan), el mercader (reparte a las casas), el almacén y el granero (su gente es
## la que trae), ni el boyero, que ya ayuda todo el año cuando no tiene nada que arrastrar.
static func winter_helper(job_site: Dictionary, season: int) -> bool:
	if season != 3 or job_site.is_empty(): return false
	var info: Dictionary = Sites.BUILDINGS.get(String(job_site.get("tipo", "")), {})
	return not (info.get("cura", false) or info.get("mercado", false) or info.get("corral", false) or Storage.is_store(job_site))

## Una receta de un taller, mirada ahora (puro con los datos): {rc, why, src, fuel, stored}. `why` "" si puede trabajarla:
## lo que pide, de la pila a mano (near_pile); la leña del horno; su pila no llena. Lo que hay pero queda lejos, far_input_why.
## `sites`: con las obras, lo que todavía esperan de lo que pide (madera, tablones, arcilla) no lo toma (works_left, 10-dic).
## `falta` (10-dic): espera por la pila llena o porque le falta lo que pide (cerca, lejos o lo esperan las obras): ayuda
## como peón; no por el veto de la pila (pile_ok).
## `now` y `risky`: para la reserva de las obras, las mismas que saltea Sites.next_haul (bloqueadas, junto a lobos).
static func craft_try(rc: Dictionary, job_site: Dictionary, stocks: Stocks, ok: Callable = Callable(), sites: Sites = null, now: float = -1.0, risky: Callable = Callable()) -> Dictionary:
	var src_far := stocks.pile_of(String(rc.de), job_site.pos, int(job_site.id)) if Crafts.needs_input(rc) and stocks else -1   # su pila sin el piso de su receta (la leche del corral: Stocks.keep_of, 8-dic)
	var src := near_pile(stocks, src_far, job_site.pos) if stocks else -1
	var own_pile := -1
	if stocks:
		for i in stocks.piles.size():
			if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and stocks.piles[i].tipo == String(rc.a): own_pile = i
	var fuel_far := stocks.pile_of(String(rc.con), job_site.pos) if Crafts.needs_fuel(rc) and stocks else -1
	var fuel_pile := near_pile(stocks, fuel_far, job_site.pos) if stocks else -1
	var stored := int(job_site.get("combustible", 0))
	var why := Crafts.wait_why(rc, stocks.free_of(src, int(job_site.id)) if src >= 0 else 0, int(stocks.piles[own_pile].n) if own_pile >= 0 else 0, stored, stocks.free_of(fuel_pile) if fuel_pile >= 0 else 0) if stocks else "no hay pilas"
	if why != "" and ((src < 0 and src_far >= 0) or (fuel_pile < 0 and fuel_far >= 0)): why = far_input_why()
	# Lo que esperan las obras no lo toma (10-dic, decisión del usuario: el aserradero se llevaba la madera de la choza a
	# medio hacer; solo cuenta lo que nadie reservó, así que el peón que la iba a buscar la encontraba en tablones)
	if why == "" and sites and Crafts.needs_input(rc) and works_need(sites, String(rc.de), now, risky) > 0 and works_left(stocks, sites, String(rc.de), int(job_site.id), now, risky) < int(rc.get("n_de", 1)): why = works_why(String(rc.de))
	# Lo de los animales para el invierno no lo usa (FoodReserve.feed, 10-dic): el molino no muele el grano de las gallinas y las cabras
	if why == "" and stocks and Crafts.needs_input(rc) and stocks.feed_back.has(String(rc.de)) and stocks.craft_spare(String(rc.de)) < int(rc.get("n_de", 1)):
		why = FEED_KEPT_WHY % String(Stocks.catalog(String(rc.de)).get("nombre", rc.de))
	var falta := why != "" and stocks != null
	# La pila que para esta persona quedó de lado (pile_ok, el veto por persona): no la manda ahí (fase 13 de Gemini, el
	# caso de Delfina: con la comida vetada, comer valía 0 y el oficio la mandaba igual a buscar grano a la pila vetada)
	if why == "" and ok.is_valid() and ((src >= 0 and not bool(ok.call(src))) or (fuel_pile >= 0 and not bool(ok.call(fuel_pile)))): why = "no llega a lo que necesita: espera"
	return {"rc": rc, "why": why, "src": src, "fuel": fuel_pile, "stored": stored, "falta": falta}

## Por qué la leñera espera (puro, paso 11; "" si trabaja): llegó a su meta. Cuenta la leña de las
## pilas y la guardada en las casas: la que hay para el invierno.
static func firewood_wait(have: float, goal: int) -> String:
	if have >= float(goal): return "hay leña para el invierno (%d de %d)" % [int(floor(have)), goal]
	return ""

## Por qué un puesto con zona no tiene qué hacer, dicho como corresponde (puro con los datos, 11b).
static func zone_why(harvest: Harvest, site: Dictionary, info: Dictionary, day: int, now: float) -> String:
	var fishing := String(info.cosecha) == "pesca"
	return {"ocupado": "los demás ya están en lo que queda", "descansa": "los peces se espantaron: vuelven en un rato",
		"agotado": "los peces de su zona se acabaron por un tiempo",
		"lejos": "no llegan a la orilla de su zona" if fishing else "no llegan a lo que queda en su zona",
		"helado": "el lago está helado: en invierno se pesca en el mar", "nada": "no queda nada en su zona"}.get(
		harvest.why_none(Sites.zone_center(site), float(info.zona), String(info.cosecha), day, now), "no queda nada en su zona")

## De qué pila trae combustible para su casa desde `at` (-1 si no hay; 7-dic): la de carbón, salvo que la de leña
## quede a menos de la mitad de camino (una bolsa calienta como CHARCOAL_HEAT atados: por metro, rinde el doble).
static func fuel_pile(stocks: Stocks, at: Vector3) -> int:
	var coal := stocks.pile_of("carbon", at)
	var wood := stocks.pile_of("leña", at)
	if coal < 0 or wood < 0: return coal if coal >= 0 else wood
	return coal if at.distance_to(stocks.piles[coal].uso) <= at.distance_to(stocks.piles[wood].uso) * PeopleBalance.CHARCOAL_HEAT else wood

## Las ganas de llevar leña a su casa (puro): con la mitad o más, nada; con menos, sube (0,4 …
## 0,55, por debajo del puesto); vacía y con frío, le gana a su puesto (0,67). Templada, una casa
## vacía no hace dejar el trabajo: esa leña no se quema hasta que refresque.
static func firewood_score(have: float, air_c: float) -> float:
	if have > PeopleBalance.FIREWOOD_LOW: return 0.0
	var v := 0.4 + (PeopleBalance.FIREWOOD_LOW - have) / PeopleBalance.FIREWOOD_LOW * 0.15
	if air_c < PeopleBalance.HOME_COLD_C: v += 0.12
	return v

## Las ganas de llenar la despensa (puro, 10a): nada con más de `low` raciones (contando las que vienen
## en camino); vacía, le gana a su puesto (si no, nadie llenaba la del que trabaja lejos). En el otoño `low`
## es el de llenar de más (Sites.food_low_for) y las ganas suben con él: es lo que hace que se llene (medido el
## 6-dic: con las ganas de siempre el agua llegaba al invierno con 3,7 de 6 en vez de 5,8).
static func pantry_score(have: int, low: int = PeopleBalance.HOME_FOOD_LOW) -> float:
	if have > low: return 0.0
	return 0.42 + float(low - have) / float(maxi(low, 1)) * 0.2

## Las ganas de traer agua a la casa (puro, 10b): como la despensa, con su propio umbral.
static func water_score(have: int, low: int = PeopleBalance.HOME_WATER_LOW) -> float:
	if have > low: return 0.0
	return 0.42 + float(low - have) / float(maxi(low, 1)) * 0.2

## Qué traer para la despensa (puro): de lo que hay libre en las pilas CERCA (`near`: tipo → distancia
## de su pila más cerca a la casa; solo cuentan las que no quedan más de HOME_EAT_SLACK m más lejos
## que la más cerca de todas: el revisor encontró a la casa mandando a buscar pescado a la costa),
## lo que menos tiene la casa (así hay variedad); si empatan, lo que más sobra en las pilas.
static func pantry_pick(pantry: Dictionary, free: Dictionary, near: Dictionary = {}) -> String:
	var best := ""
	var best_have := 1 << 30
	var best_free := -1
	var closest := INF
	for k in near: closest = minf(closest, float(near[k]))
	for k in free:
		if not PeopleBalance.FOODS.has(k) or int(free[k]) <= 0: continue
		if not near.is_empty() and (not near.has(k) or float(near[k]) > closest + PeopleBalance.HOME_EAT_SLACK): continue
		var have := int(pantry.get(k, 0))
		if have < best_have or (have == best_have and int(free[k]) > best_free):
			best = k
			best_have = have
			best_free = int(free[k])
	return best

## ¿Come en casa o en la pila? (puro, 10a) En casa si no queda más de HOME_EAT_SLACK m más lejos.
static func eat_at_home(from: Vector3, door: Vector3, pile_at: Vector3) -> bool:
	if door == Vector3.INF: return false
	var d_home := Vector2(door.x - from.x, door.z - from.z).length()
	var d_pile := Vector2(pile_at.x - from.x, pile_at.z - from.z).length()
	return d_home <= d_pile + PeopleBalance.HOME_EAT_SLACK

## ¿Se come en el campamento lo de esta pila? (puro, 10c) Si queda a CAMP_TABLE_M m o menos de él;
## lo de una pila lejos (un granero, la choza de un oficio) se come al lado.
static func eats_at_camp(pile_use: Vector3, camp: Vector3) -> bool:
	return Vector2(pile_use.x - camp.x, pile_use.z - camp.z).length() <= PeopleBalance.CAMP_TABLE_M

## Dónde pararse a buscar o dejar una carretilla (10·2): frente a las dos, o un poco al costado.
static func _beside_barrows(stand: Vector3) -> Array:
	return [stand, stand + Vector3(0.8, 0.0, 0.0), stand - Vector3(0.8, 0.0, 0.0), stand + Vector3(0.0, 0.0, 0.8)]

## ¿Vive aparte? (puro, 10c) Su cama (la puerta de su casa o su carpa) a más de NEIGHBOR_M m del
## campamento: no va a la plaza y espera en su casa.
static func lives_apart(bed: Vector3, camp: Vector3) -> bool:
	return bed != Vector3.INF and Vector2(bed.x - camp.x, bed.z - camp.z).length() > PeopleBalance.NEIGHBOR_M

## ¿Es la hora de la plaza? (el atardecer)
static func is_evening(hour: float) -> bool:
	return hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]

## Las ganas de calentarse (puro): nada abrigado; sube con el frío. Desde 29,1 de calor le gana a su puesto (0,6;
## con 30 vale 0,5875: la fase 13 de Gemini, H13-03; el usuario, 9-dic: se corrige el comentario, no el número). Helado (debajo de FREEZING), le gana también a comer y a tomar: el frío quita
## vida tres veces más rápido que el hambre y más que la sed, y afuera, con helada, el calor baja
## ~17 por hora. Sin esto, con todo apretando, salía al pozo con el calor en cero y moría en el camino
## con comida en las pilas y leña en su casa (el año emulado del 4-dic, en las dos sesiones).
## `warms`: si su refugio de verdad le sube el calor (warms_there). La emergencia es solo entonces: en
## una carpa con helada, o en su casa sin leña, abrigarse no sube el calor y le ganaba siempre a comer,
## tomar y dormir (el revisor).
## Lo que le cambia el calor por hora de juego afuera, caminando o trabajando (`active`) o quieto, con lo que lleva puesto
## (puro). Para las cuentas de "¿llega antes de helarse?" (fase 15 de Gemini): no la de donde está ahora.
static func outdoor_rate(p: Person, air: float, weather: Dictionary, now_d: float, active: bool) -> float:
	var dress := Clothing.warmth("afuera", Clothing.wearing(p.coat_until, now_d), Clothing.wearing(p.tunic_until, now_d))
	return Climate.warmth_rate(Climate.felt(air, "afuera", weather, p.traits, active) + dress)

## El tope por puesto (9-dic, el usuario: "como Manor Lords, los puestos tienen un límite de lo que guardan"; eligió la
## pila llena, 24: Crafts.FULL, el de los talleres). Los que juntan, el cazador, la salina y el saladero
## (PeopleBalance.CAPPED_JOBS): con su pila llena, su gente deja de trabajar y espera en el puesto hasta que se la lleven
## (el granero, el almacén, la despensa, el mercado, los peones que la llevan a una obra, el que come ahí). Devuelve por
## qué espera, o "".
## Lo que tiene lleno un puesto, para el aviso (puro): {tipo, n} de la pila que lo para, o {}. Los de CAPPED_JOBS, su
## primera pila; los talleres, cuando TODO lo que hacen está lleno (el ahumadero con el pescado ahumado lleno todavía
## puede ahumar carne: ese no avisa).
## `at`: desde cuánto cuenta como lleno (el aviso vuelve a armarse recién bajo el 90 %).
static func full_output(stocks: Stocks, site: Dictionary, at: int = Crafts.FULL) -> Dictionary:
	var outs := capped_outputs(site)
	if outs.is_empty(): return {}
	var full := {}
	for kind in outs:
		var n := 0
		for i in stocks.piles.size():
			var pl: Dictionary = stocks.piles[i]
			if int(pl.get("obra", -1)) == int(site.get("id", -2)) and String(pl.tipo) == kind: n += int(pl.n)
		if n < at: return {}
		full = {"tipo": kind, "n": n}
	return full

## Lo que hace un puesto y para al llenarse su pila (Crafts.FULL; el tope por puesto del 9-dic, como Manor Lords).
## Los de CAPPED_JOBS, su primera pila; los talleres, lo que hacen (la receta elegida o todas); el secadero, la carbonera
## y lo que dan los animales. La granja no (la cosecha no espera) ni la leñera (tiene su meta de leña).
static func capped_outputs(site: Dictionary) -> Array:
	var tipo := String(site.get("tipo", ""))
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	var outs: Array = []
	if tipo in PeopleBalance.CAPPED_JOBS:
		var piles: Array = info.get("pilas", [])
		if not piles.is_empty(): outs = [String(piles[0][0])]
	elif info.has("taller") or info.has("recetas"):
		for rc in Crafts.chosen(site):   # las que hace: la elegida en la ficha (10-dic) o todas
			if not (rc as Dictionary).is_empty() and not outs.has(String(rc.a)): outs.append(String(rc.a))
	if info.get("secadero", false): outs = ["pescado_seco"]   # el secadero (10-dic): para al llenarse su pila
	if info.get("carbonera", false): outs = ["carbon"]   # la carbonera no abre el montículo con su pila llena
	if Livestock.is_pen(tipo):   # lo que dan los animales (H16-07): el gallinero y el corral con la leche elegida paran al llenarse
		var da := String(Livestock.info(tipo).get("da", ""))
		if da != "" and not outs.has(da): outs.append(da)
	return outs

## El aviso del puesto lleno (puro): qué está lleno y quién lo vacía. "Lleno" o "llena" según el edificio (el revisor:
## salía "el saladero está llena"); "no hace más", no "no trabaja": el cazador carnea lo cazado, la cabrera ordeña.
static func full_job_text(site: Dictionary, kind: String, n: int) -> String:
	var info := Stocks.catalog(kind)
	var what := String(info.get("varios", info.get("nombre", kind)))
	var fem: bool = Sites.BUILDINGS.get(String(site.tipo), {}).get("fem", false)
	var who := "se vacía cuando alguien la usa"
	for st in ["granero", "almacen", "deposito"]:   # quién la guarda (la tanda de almacenes: el depósito vacía al leñador y la cantera)
		if (Sites.BUILDINGS[st].get("almacena", []) as Array).has(kind):
			who = "%s cerca la vacía" % ("un " + String(Sites.BUILDINGS[st].nombre))
			break
	if PeopleBalance.FOODS.has(kind): who = "un granero cerca la vacía"
	return "%s está %s (%d %s): no hace más hasta que se la lleven; %s." % [_cap(Sites.named(String(site.tipo))), "llena" if fem else "lleno", n, what, who]

## ¿Avisar que este puesto se llenó? (puro; PeopleSim/Main guarda `said`, obra → true). Una vez; vuelve a avisar recién
## si la pila bajó a la mitad (el revisor: con el 90 % cada viaje del granero, que se lleva 6 de 24, lo rearmaba).
static func full_alert(said: Dictionary, id: int, full_now: bool, below_half: bool, has_workers: bool) -> bool:
	if not full_now:
		if below_half: said.erase(id)
		return false
	if said.has(id) or not has_workers: return false
	said[id] = true
	return true

static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t

static func full_pile_why(stocks: Stocks, job_site: Dictionary) -> String:
	var tipo := String(job_site.get("tipo", ""))
	if not tipo in PeopleBalance.CAPPED_JOBS: return ""
	var piles: Array = Sites.BUILDINGS[tipo].get("pilas", [])
	if piles.is_empty(): return ""
	var kind := String(piles[0][0])
	var cap := Crafts.FULL
	for i in stocks.piles.size():
		var pl: Dictionary = stocks.piles[i]
		if int(pl.get("obra", -1)) == int(job_site.get("id", -2)) and String(pl.tipo) == kind and int(pl.n) >= cap:
			return "su pila está llena (%d %s): espera que se la lleven" % [int(pl.n), Stocks.catalog(kind).get("varios", Stocks.catalog(kind).get("nombre", kind))]
	return ""

## ¿Le alcanza el calor para ir de `from` a la curandera, esperar a la mesa todo su rato (Healing.WAIT_S, al raso y quieto)
## y volver a la puerta de su casa con por lo menos FREEZING? (puro; fase 15 de Gemini, R-02) Con el frío que siente
## afuera, con el abrigo que lleva; la distancia en línea recta.
static func care_trip_fits(p: Person, air: float, weather: Dictionary, now_d: float, care_pos: Vector3, from: Vector3, door: Vector3) -> bool:
	var walk := minf(outdoor_rate(p, air, weather, now_d, true), 0.0)
	var sit := minf(outdoor_rate(p, air, weather, now_d, false), 0.0)
	var meters := Vector2(care_pos.x - from.x, care_pos.z - from.z).length() + Vector2(door.x - care_pos.x, door.z - care_pos.z).length()
	var hours := GameClock.hours_for(meters / maxf(p.speed, 0.1))
	return Needs.value(p, Needs.WARMTH) + walk * hours + sit * GameClock.hours_for(Healing.WAIT_S) >= PeopleBalance.FREEZING

## Lo de a mano antes de volver (puro; 10-dic, las aldeas de la tanda): lejos de su refugio con el calor justo para volver
## (`far_cold`) y todavía sin estar helado, lo que le falta con hambre o sed fuertes y queda a AT_HAND_M o menos le gana a
## volver: "beber" y "comer", primero lo que más falta. Son minutos contra horas de camino. Fermina (4242, día 25): sentada
## a comer al lado de la pila, con el agua en 9 y a 160 m de su casa, la emergencia (1,4) le ganaba a comer y a tomar;
## volvió nueve horas con el hambre y la sed en cero y se murió adentro. Helado (bajo FREEZING), no: ahí manda calentarse.
## Además tiene que llegar y terminar con FREEZING (meal_fits; el revisor: a −10 °C con 17 a 40 de calor iba a la pila, se
## helaba antes de comer, la cortaban y volvía más lejos y más fría). El asiento se cuenta por lo más lejos que puede quedar
## (seat_slack) y el tiempo quieto por lo más que puede tardar: así, si acá le alcanza, el corte (PeopleSim._meal_at_hand,
## con lo que de verdad le queda del plan) también dice que sí, y no se corta y vuelve a elegir.
static func at_hand_first(p: Person, far_cold: bool, from: Vector3, food_at: Vector3, water_at: Vector3, camp: Vector3 = Vector3.ZERO,
		air: float = 15.0, weather: Dictionary = {}, now_d: float = 1.0) -> Array:
	if not far_cold or Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING: return []
	var thirst := Needs.value(p, Needs.THIRST)
	var hunger := Needs.value(p, Needs.SATIETY)
	var out: Array = []
	if water_at != Vector3.INF and thirst < PeopleBalance.URGENT:
		var wm := Vector2(water_at.x - from.x, water_at.z - from.z).length()
		if wm <= AT_HAND_M and meal_fits(p, air, weather, now_d, wm + WELL_SPOT_M, (PeopleBalance.PULL_S + PeopleBalance.SIP_S) * PeopleBalance.DRINK_MAX): out.append("beber")
	if food_at != Vector3.INF and hunger < PeopleBalance.URGENT:
		var fm := Vector2(food_at.x - from.x, food_at.z - from.z).length()
		if fm <= AT_HAND_M and meal_fits(p, air, weather, now_d, fm + seat_slack(food_at, camp), PeopleBalance.TAKE_S + PeopleBalance.EAT_S): out.append("comer")
	if out.size() == 2 and hunger < thirst: out.reverse()
	return out

## ¿Llega y termina con FREEZING? (puro) `walk_m` metros a la tasa de afuera caminando y `still_s` segundos quieto afuera
## (agarrar y comer, o el balde y el trago), con lo que lleva puesto. La misma cuenta en el Decider y en el corte. Con 30 o
## más de calor cuenta ya la velocidad con frío (COLD_SPEED): la puede cruzar en el camino, y el corte, recalculando con la
## velocidad nueva, decía que ya no llegaba (el segundo revisor: a −3 °C con 35,3 elegía comer y la cortaban a 8 m de la pila).
static func meal_fits(p: Person, air: float, weather: Dictionary, now_d: float, walk_m: float, still_s: float) -> bool:
	var walk := minf(outdoor_rate(p, air, weather, now_d, true), 0.0)
	var still := minf(outdoor_rate(p, air, weather, now_d, false), 0.0)
	var speed := p.speed * (PeopleBalance.COLD_SPEED if Needs.value(p, Needs.WARMTH) >= PeopleBalance.COLD else 1.0)
	return Needs.value(p, Needs.WARMTH) + walk * GameClock.hours_for(walk_m / maxf(speed, 0.1)) + still * GameClock.hours_for(still_s) >= PeopleBalance.FREEZING

## Lo más lejos que puede quedar el asiento de la pila donde agarra (puro): si la pila es del campamento (eats_at_camp), en
## la ronda del campamento (camp_spots: hasta 1,25 veces CAMP_NIGHT_RING del medio); si no, al lado (around, 2,2 m).
static func seat_slack(food_at: Vector3, camp: Vector3) -> float:
	if eats_at_camp(food_at, camp): return Vector2(food_at.x - camp.x, food_at.z - camp.z).length() + PeopleBalance.CAMP_NIGHT_RING * 1.25
	return 2.2 + 1.0

## `far`: lejos de su refugio con el calor justo para volver (R-08): la emergencia del helado, como bajo FREEZING.
static func warm_score(p: Person, warms: bool = true, far: bool = false) -> float:
	var w := Needs.value(p, Needs.WARMTH)
	if warms and (w < PeopleBalance.FREEZING or far): return PeopleBalance.FREEZING_SCORE + 0.1 * clampf(1.0 - w / PeopleBalance.FREEZING, 0.0, 1.0)   # siempre arriba de comer y tomar: si no, PeopleSim._urgent lo cortaba y volvía a elegir comer, sin fin
	if w >= PeopleBalance.FIND_WARMTH: return 0.0
	return 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55

## ¿Le alcanza el calor para ir de `from` a `to` y de ahí a `door` (su refugio) llegando con por lo menos FREEZING? (puro;
## fase 15 de Gemini, R-08) A la tasa de afuera caminando, con lo que lleva puesto, en línea recta. Con `to` = `from`, es
## "¿le alcanza para volver desde acá?": lo que usan el corte del frío (PeopleSim._freezing) y la emergencia (warm_score).
static func returns_from(p: Person, air: float, weather: Dictionary, now_d: float, from: Vector3, to: Vector3, door: Vector3) -> bool:
	return returns_via(p, air, weather, now_d, [from, to], door)

## ¿El acarreo (`haul`: [obra, material]) pasa por una pila de la que, con helada, no volvería? (`cant_route` del Decider)
static func _haul_cold(haul: Array, stocks: Stocks, sites: Sites, from: Vector3, cant_route: Callable) -> bool:
	if haul.is_empty(): return false
	var hp := stocks.pile_of(String(haul[1]), from)
	return hp >= 0 and bool(cant_route.call([stocks.piles[hp].uso, sites.get_site(int(haul[0])).pos]))

## Lo mismo por un camino con paradas (`pts`: desde donde está, por cada parada, y de la última a `door`). El acarreo pasa
## por la pila (el revisor de R-08: con la obra a 15 m de su casa y la madera a 160 m iba y volvía sin traer nada).
static func returns_via(p: Person, air: float, weather: Dictionary, now_d: float, pts: Array, door: Vector3) -> bool:
	var walk := minf(outdoor_rate(p, air, weather, now_d, true), 0.0)
	if walk >= 0.0: return Needs.value(p, Needs.WARMTH) >= PeopleBalance.FREEZING
	var meters := 0.0
	var all: Array = pts + [door]
	for i in range(1, all.size()):
		var a: Vector3 = all[i - 1]
		var b: Vector3 = all[i]
		meters += Vector2(b.x - a.x, b.z - a.z).length()
	return Needs.value(p, Needs.WARMTH) + walk * GameClock.hours_for(meters / maxf(p.speed, 0.1)) >= PeopleBalance.FREEZING

## Lo que vale comer o tomar si el hambre o la sed son fuertes (por debajo de URGENT), o 0 (puro).
static func strong_need_score(p: Person, scores: Dictionary) -> float:
	var v := 0.0
	if Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT: v = maxf(v, float(scores.get("comer", 0.0)))
	if Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT: v = maxf(v, float(scores.get("beber", 0.0)))
	return v

## Las ganas de abrigarse en su refugio (puro): las de warm_score, pero nada si ahí no se está mejor que trabajando
## afuera (la manta al raso: sin carpas, con el viento y la lluvia, abriga lo mismo que moverse; la revisión de Gemini,
## 8-dic: los sin casa dejaban la obra de su choza para helarse igual sobre la manta).
static func shelter_score(p: Person, air: float, home: Dictionary, weather: Dictionary, far: bool = false) -> float:
	var warms := warms_there(air, home, weather, p.traits)
	if not warms and not shelter_helps(air, home, weather, p.traits): return 0.0
	return warm_score(p, warms, far)

## ¿Su refugio abriga más que estar afuera moviéndose? (puro) La casa, con o sin leña, sí (paredes, sin viento ni lluvia);
## la manta al raso, no.
static func shelter_helps(air: float, home: Dictionary, weather: Dictionary, traits: Array) -> bool:
	var shelter := "carpa" if home.is_empty() or not Sites.is_home(home) else ("casa" if Sites.heat_of(home) > 0.0 else "casa_fria")
	return Climate.felt(air, shelter, weather, traits, false) > Climate.felt(air, "afuera", weather, traits, true) + 0.5

## La leña primero (puro): con la casa sin leña y frío, llevarla le gana a calentarse adentro por poco;
## nada más. Si la casa sin leña no calienta, abrigarse vale como mucho 1 y la sed o el hambre fuertes
## le ganan a los dos (el trago está más cerca que el viaje a la pila y el que se muere de sed no llega).
static func wood_first_score(a: float, warm_here: float) -> float:
	return maxf(a, warm_here + 0.05)

## ¿Su refugio le sube el calor? (puro) Su casa con leña, su casa sin leña (las paredes solas) o su
## carpa, con este aire y este tiempo.
static func warms_there(air: float, home: Dictionary, weather: Dictionary, traits: Array) -> bool:
	var shelter := "carpa" if home.is_empty() or not Sites.is_home(home) else ("casa" if Sites.heat_of(home) > 0.0 else "casa_fria")
	return Climate.warmth_rate(Climate.felt(air, shelter, weather, traits, false)) > 0.0

## Las ganas de comer (puro): nada lleno; sube con el hambre; a la hora de comer, más.
static func eat_score(p: Person, hour: float) -> float:
	var s := Needs.value(p, Needs.SATIETY)
	var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
	var v := 0.0
	if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
	if s < start + 15.0 and is_meal_hour(hour): v += 0.3
	return v

## Las ganas de tomar agua (puro): un poco por encima de las de comer (la sed aprieta antes);
## al atardecer, un trago aunque no apriete.
static func drink_score(p: Person, hour: float = 12.0) -> float:
	var h := Needs.value(p, Needs.THIRST)
	var v := 0.0
	if h < 70.0: v = 0.18 + 0.9 * clampf((70.0 - h) / 55.0, 0.0, 1.0)
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
	return v

## Las ganas de dormir (puro): solo por el descanso, a cualquier hora (la noche es solo visual, 7-dic, como en Manor
## Lords y Farthest Frontier: nadie se va a dormir porque oscurezca). Con el descanso bajo SLEEP_AT, a dormir; el
## noctámbulo aguanta un poco más y el madrugador se levanta un poco antes (`rested`).
static func sleep_score(p: Person) -> float:
	var r := Needs.value(p, Needs.REST)
	var at := PeopleBalance.SLEEP_AT * (0.8 if "noctambulo" in p.traits else 1.0)
	if r >= at: return 0.0
	return 0.95

## ¿Ya está para levantarse? (puro) Descansado, a cualquier hora; el madrugador, con un poco menos.
static func rested(p: Person) -> bool:
	var early := "madrugador" in p.traits
	return Needs.value(p, Needs.REST) >= PeopleBalance.WAKE_REST * (0.9 if early else 1.0)

## ¿Duerme en su cama o donde está? (puro) En su cama si la tiene a BED_NEAR_M o menos, o si hace frío (dormir afuera
## con frío mata: ahí va a su cama aunque quede lejos); si no, se echa a dormir donde está.
static func sleeps_in_bed(from: Vector3, bed: Vector3, air_c: float) -> bool:
	if bed == Vector3.INF: return false
	if air_c < PeopleBalance.HOME_COLD_C: return true
	return Vector2(bed.x - from.x, bed.z - from.z).length() <= PeopleBalance.BED_NEAR_M

## ¿Se despierta? (puro) Con sed o hambre fuerte (si hay con qué), o ya descansado (`rested`).
static func wakes(p: Person, food: bool, water: bool) -> bool:
	if water and Needs.value(p, Needs.THIRST) < PeopleBalance.WAKE_THIRST: return true
	if food and Needs.value(p, Needs.SATIETY) < PeopleBalance.WAKE_THIRST: return true
	return rested(p)

static func is_meal_hour(hour: float) -> bool:
	for m in PeopleBalance.MEAL_HOURS:
		if hour >= m[0] and hour < m[1]: return true
	return false

## Lugares para quedarse en el campamento (en ronda, alrededor del claro del medio).
static func camp_spots(camp: Vector3, rng: RandomNumberGenerator) -> Array:
	var cands: Array = []
	for k in 6:
		var a := rng.randf() * TAU
		var r := PeopleBalance.CAMP_NIGHT_RING * rng.randf_range(0.6, 1.25)
		cands.append(camp + Vector3(cos(a), 0.0, sin(a)) * r)
	return cands

## Al lado de un lugar de uso (la pila, el pozo): el lugar mismo, a los costados y un paso más
## atrás, mirando a `look`; así si hay alguien se pone al lado y no encima. Nunca más de 0,9 m
## de costado: las pilas están a 2,3 m una de otra y más se metía en la de al lado.
static func beside(use: Vector3, look: Vector3) -> Array:
	var d := Vector3(use.x - look.x, 0.0, use.z - look.z)
	var away := d.normalized() if d.length() > 0.01 else Vector3.BACK
	var side := Vector3(-away.z, 0.0, away.x)
	# Dos filas (pulido del 3-dic): a la hora de comer van varios juntos a la misma pila, y con
	# cinco lugares el sexto quedaba encima de otro
	var out: Array = [use]
	for k in [1, -1, 2, -2]: out.append(use + side * (0.8 * k))
	for k in [0.5, -0.5, 1.5, -1.5]: out.append(use + away * 1.1 + side * (1.0 * k))
	return out

## Lugares en ronda alrededor de `center`, a `r` m, empezando por el lado de `first` y
## abriéndose hacia los dos costados (puro). El pozo: a la mañana van varios juntos y con un
## solo lado se encimaban; en ronda caben ocho (a 1,9 m, a 1,45 m uno de otro).
static func around(center: Vector3, r: float, first: Vector3, n: int) -> Array:
	var a0 := atan2(first.z - center.z, first.x - center.x)
	var step := TAU / float(n)
	var out: Array = []
	for k in n:
		var j := (k + 1) / 2 * (1 if k % 2 == 1 else -1)
		var a := a0 + step * float(j)
		out.append(Vector3(center.x + cos(a) * r, first.y, center.z + sin(a) * r))
	return out

## Desde dónde arranca una ronda de `n` lugares FIJOS alrededor de `center` (puro, para `around`): el lugar
## de esa grilla más cerca de `from`. `around` gira la ronda hacia `first`; en la plaza `first` era quien
## llega, y cada uno la giraba distinto: los lugares de uno no coincidían con los de los otros, quedaban a
## menos de PERSONAL_SPACE de alguno y la ronda de adentro (10 lugares) se daba por llena con siete
## (sonda_plaza, 8-dic: la octava fue a la de afuera, que es "con más de diez").
static func ring_start(center: Vector3, from: Vector3, n: int) -> Vector3:
	var a := snappedf(atan2(from.z - center.z, from.x - center.x), TAU / float(n))
	return Vector3(center.x + cos(a), from.y, center.z + sin(a))

## El agua más cerca (el pozo cuenta un poco más cerca: es lo de siempre).
## La comida libre más cerca de `from` (puro con las pilas): el tipo, o "" si no queda.
## La comida de las pilas que no quedan más de HOME_EAT_SLACK m más lejos que la más cerca (puro): con frío, de
## ahí se elige lo más variado, como la despensa (pantry_pick). Lo más variado de TODAS las pilas mandaba lejos:
## con nabos a 36 m, seis horas de juego yendo a buscar pescado fresco en pleno invierno, con la casa helándose
## (la investigación del reparto, 6-dic: a 30 m por hora de juego, la distancia es lo que más cuesta). Con buen
## tiempo no se usa: la gente va a la costa a comer el pescado antes de que se pudra (sonda_pudre).
## La pila `i` si queda a menos de Storage.HAUL_MAX_M de `at` (el taller), si no -1 (la auditoría del 7-dic: la
## saladera, sin sal en la salina de al lado, fue a buscarla a una pila del campamento a 236 m: 14 horas). Puro.
static func near_pile(stocks: Stocks, i: int, at: Vector3) -> int:
	if i < 0 or stocks == null: return -1
	var u: Vector3 = stocks.piles[i].uso
	return i if Vector2(u.x - at.x, u.z - at.z).length() <= Storage.HAUL_MAX_M else -1

## La nasa que le toca al pescador (10-dic, Traps): de las de la zona de su choza, la que no va a revisar otro
## (`ctx.nasas`: obra → quién va), que no esté cortada, con algo que hacer. Lo de adentro va primero, la que se pudre
## antes; después, reparar la rota más cerca (con lino libre cerca de ella). {} si no hay nada.
static func trap_job_of(p: Person, job_site: Dictionary, ctx: Dictionary, now: float) -> Dictionary:
	var ctx_sites: Sites = ctx.get("sites")
	var harvest: Harvest = ctx.get("harvest")
	var stocks: Stocks = ctx.get("stocks")
	if ctx_sites == null or harvest == null or stocks == null: return {}
	var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
	var center := Sites.zone_center(job_site)
	var claims: Dictionary = ctx.get("nasas", {})
	var best := {}
	var best_key := INF
	for s in ctx_sites.sites:
		if String(s.estado) != "lista" or not bool(Sites.BUILDINGS[s.tipo].get("nasa", false)): continue
		if Vector2(float(s.pos.x) - center.x, float(s.pos.z) - center.z).length() > float(info.zona): continue
		if claims.has(int(s.id)) and int(claims[int(s.id)]) != p.id: continue
		if ctx_sites.blocked(int(s.id), now) or _dangerous(ctx, s.pos): continue
		var own := -1
		for i in stocks.piles.size():
			if int(stocks.piles[i].get("obra", -1)) == int(s.id) and String(stocks.piles[i].tipo) == "anguila": own = i
		var room := Crafts.FULL - (int(stocks.piles[own].n) if own >= 0 else 0)
		var lino := near_pile(stocks, stocks.pile_of("lino", s.pos), s.pos)
		var task := Traps.task(s, now, room, stocks.free_of(lino) if lino >= 0 else 0)
		if task == "": continue
		var key: float = Traps.hours_left(s, now) if task == "revisar" else 1000.0 + Vector2(float(s.pos.x) - p.position.x, float(s.pos.z) - p.position.z).length()
		if key < best_key:
			best_key = key
			best = {"obra": int(s.id), "tarea": task, "lino": lino, "orilla": harvest.lake_spot_near(s.pos, Traps.SHORE_M)}
	return best

## Por qué espera un taller cuando lo que necesita está, pero lejos (puro).
static func far_input_why() -> String:
	return "lo que necesita queda a más de %d m: poné el taller junto a donde se hace" % roundi(Storage.HAUL_MAX_M)

static func near_foods(stocks: Stocks, from: Vector3, ctx: Dictionary = {}) -> Array:
	var dist := {}
	var closest := INF
	for kind in stocks.available():
		var i := food_pile(stocks, kind, from, ctx)
		if i < 0: continue
		var d: float = from.distance_to(stocks.piles[i].uso)
		dist[kind] = d
		closest = minf(closest, d)
	return dist.keys().filter(func(k): return float(dist[k]) <= closest + PeopleBalance.HOME_EAT_SLACK)

static func nearest_food(stocks: Stocks, from: Vector3, ctx: Dictionary = {}, famine: bool = false) -> String:
	var best := ""
	var best_d := INF
	for kind in stocks.available(famine):
		var i := food_pile(stocks, kind, from, ctx)
		if i < 0: continue
		var d: float = from.distance_squared_to(stocks.piles[i].uso)
		if d < best_d:
			best_d = d
			best = kind
	return best

static func nearest_water(water: Array, from: Vector3) -> Dictionary:
	var best: Dictionary = water[0]
	var best_d := INF
	for w in water:
		var d: float = from.distance_to(w.uso) * (0.85 if String(w.get("nombre", "")) == "del pozo" else 1.0)
		if d < best_d:
			best_d = d
			best = w
	return best

## El primer lugar de `cands` sin nadie a menos de PERSONAL_SPACE (puro); si todos están
## ocupados, el más libre. Así nadie se para metido en otro.
static func free_spot(cands: Array, taken: Array) -> Vector3:
	var best: Vector3 = cands[0]
	var best_gap := -1.0
	for c in cands:
		var gap := INF
		for o in taken:
			gap = minf(gap, Vector2((c as Vector3).x - (o as Vector3).x, (c as Vector3).z - (o as Vector3).z).length())
		if gap >= PeopleBalance.PERSONAL_SPACE: return c
		if gap > best_gap:
			best_gap = gap
			best = c
	return best

## Las opciones de mayor a menor puntaje, como [[opción, puntaje], …].
static func ranked(scores: Dictionary, first: String = "") -> Array:
	var keys: Array = scores.keys()
	keys.sort_custom(func(a, b): return float(scores[a]) > float(scores[b]) or (float(scores[a]) == float(scores[b]) and String(a) < String(b)))   # por el puntaje exacto: redondeado primero, 0,806 y 0,81 empataban y el orden alfabético ponía otro adelante (fase 13 de Gemini)
	if first != "" and keys.has(first):   # lo elegido, primero (el azar de _best desempata lo que ranked no ve)
		keys.erase(first)
		keys.push_front(first)
	return keys.map(func(k): return [k, snappedf(float(scores[k]), 0.01)])

## La de mayor puntaje; un empate lo decide el azar de la persona (así la partida se repite).
## ¿Es peligroso ir a `pos`? (12c): adentro del territorio de una guarida con lobos (ctx "danger").
## Las piedras de las pilas que pueden ir a los caminos (13c): las libres menos las que todavía esperan
## las obras (PROPUESTO: las obras van primero; un pozo o un granero valen más que un camino más rápido).
static func road_stone_free(stocks: Stocks, sites: Sites) -> int:
	return works_left(stocks, sites, "piedra")

## Lo libre de `kind` en las pilas menos lo que todavía esperan las obras (puro con los datos; 13c para la piedra de los
## caminos, 10-dic para los talleres: el aserradero, el horno de tejas, la arquería). Las obras van primero; lo que sobra,
## sí. `missing` ya descuenta lo que viene en camino, que también está reservado en la pila: no se cuenta dos veces.
## `owner`: como en Stocks.free_all (lo que ve el taller, con su propio piso).
static func works_left(stocks: Stocks, sites: Sites, kind: String, owner: int = -1, now: float = -1.0, risky: Callable = Callable()) -> int:
	if stocks == null: return 0
	return maxi(int(stocks.free_all(owner).get(kind, 0)) - works_need(sites, kind, now, risky), 0)

## Lo que todavía esperan de `kind` las obras, sumado (puro con los datos; descuenta lo que ya viene en camino).
## Sin contar las obras que nadie va a abastecer, como Sites.next_haul: la bloqueada (con `now`) y la que está junto a lobos
## (`risky`). Si no, una obra junto a una guarida dejaba parado al aserradero mientras hubiera lobos (el revisor del 10-dic).
static func works_need(sites: Sites, kind: String, now: float = -1.0, risky: Callable = Callable()) -> int:
	var n := 0
	if sites:
		for s in sites.sites:
			if not Sites.in_works(s): continue
			if now >= 0.0 and sites.blocked(int(s.id), now): continue
			if risky.is_valid() and bool(risky.call(s.pos)): continue
			n += maxi(sites.missing(int(s.id), kind), 0)   # la mejora de una casa también es obra (el revisor)
	return n

## Por qué espera un taller al que lo que pide se lo llevan las obras (puro).
static func works_why(kind: String) -> String:
	return "lo que hay de %s en las pilas lo esperan las obras" % String(Stocks.catalog(kind).get("nombre", kind))

## Lo de peón del que ayuda desde su puesto (10-dic) no le gana a lo que le ganaba esperar en el puesto: la leña de su casa,
## comer y tomar. Acarrear (0,56) y construir (0,57) le ganaban a la leña con frío y 3 atados (firewood_score 0,557) y a
## comer con la saciedad entre 39 y 48, que a esperar (0,42) sí le ganan (puro, cambia `scores`).
static func helper_below_needs(scores: Dictionary) -> void:
	var wait := float(scores.get("puesto", JOB_IDLE_SCORE))
	var top := INF
	for k in ["abastecer", "comer", "beber"]:
		if float(scores.get(k, 0.0)) > wait: top = minf(top, float(scores[k]))
	if top == INF: return
	for k in HELPER_TASKS:
		if scores.has(k) and float(scores[k]) >= top: scores[k] = top - 0.01

## ¿Hay un lobo o un jabalí al lado de este cuerpo? (puro con la fauna) De día se lo va a buscar aunque esté en su
## guarida o su revolcadero, si los animales no están cerca (la regla del rescate, RESCUE_CLEAR); sin la fauna, la zona.
static func _body_guarded(ctx: Dictionary, pos: Vector3) -> bool:
	var w: Wildlife = ctx.get("wildlife")
	if w == null: return _dangerous(ctx, pos)
	for a in w.animals.values():
		if String(a.especie) in ["lobo", "jabali"] and Vector2(a.pos.x - pos.x, a.pos.z - pos.z).length() < RESCUE_CLEAR: return true
	return false

## La pila de `kind` más cerca de `from` que esta persona puede usar (puro): con raciones libres, fuera de una guarida o
## un revolcadero y que no le quedó lejos hace un rato (el veto por persona, `pile_ok`; la fase 5 de Gemini, 8-dic: el
## hambriento iba siempre a la misma pila del otro lado del agua o en la guarida). -1 si no hay.
static func food_pile(stocks: Stocks, kind: String, from: Vector3, ctx: Dictionary = {}) -> int:
	var ok: Callable = ctx.get("pile_ok", Callable())
	var best := -1
	var best_d := INF
	var risky := -1   # si todas las de este tipo están en una guarida, la más cerca igual (el revisor: si no, nadie comía de ellas)
	var risky_d := INF
	for i in stocks.piles.size():
		if String(stocks.piles[i].tipo) != kind or stocks.free_of(i) <= 0: continue
		if ok.is_valid() and not bool(ok.call(i)): continue
		var d: float = from.distance_to(stocks.piles[i].uso)
		if _dangerous(ctx, stocks.piles[i].uso):
			if d < risky_d:
				risky_d = d
				risky = i
			continue
		if d < best_d:
			best_d = d
			best = i
	return best if best >= 0 else risky

## Lo que esta persona puede ir a comer (puro): los tipos con alguna pila que le sirva (food_pile).
static func usable_foods(stocks: Stocks, from: Vector3, ctx: Dictionary = {}) -> Array:
	return stocks.available().filter(func(k): return food_pile(stocks, String(k), from, ctx) >= 0)

static func _dangerous(ctx: Dictionary, pos: Vector3) -> bool:
	var danger: Callable = ctx.get("danger", Callable())
	return danger.is_valid() and bool(danger.call(pos))

static func _best(scores: Dictionary, rng: RandomNumberGenerator) -> String:
	var top := -INF
	var tied: Array = []
	var keys := scores.keys()
	keys.sort()
	for k in keys:
		var v: float = scores[k]
		if v > top + 0.0001:
			top = v
			tied = [k]
		elif absf(v - top) <= 0.0001:
			tied.append(k)
	return tied[0] if tied.size() == 1 else tied[rng.randi() % tied.size()]

## El turno del vigía (8-dic, Watchtower): al pie de la escalera y arriba un rato.
static func _watch_plan(site: Dictionary, p: Person, what: String) -> Array:
	return [Plan.go_to(Watchtower.ladder(site), "va a la torre de vigía"), Plan.watch(int(site.id), Watchtower.top(site), p.rng.randf_range(Watchtower.SHIFT_S.x, Watchtower.SHIFT_S.y), what)]

## Por qué el molino no muele (FoodReserve.feed): lo que queda es de los animales para el invierno.
const FEED_KEPT_WHY := "el %s que queda es de los animales para el invierno"

## Lo último que se come (puro con las pilas): sin ninguna otra cosa (`food` vacío), la reserva de la aldea (el grano del
## molino, lo de los animales: FoodReserve), con cualquier hambre. Si hay otra cosa, esa (`food`).
static func last_resort_food(stocks: Stocks, from: Vector3, ctx: Dictionary, food: String) -> String:
	if stocks == null or food != "": return food
	return nearest_food(stocks, from, ctx, true)
