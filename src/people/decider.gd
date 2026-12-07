class_name Decider
extends RefCounted
## Qué hace una persona cuando termina lo que estaba haciendo (puro, con tests; ver
## docs/ALDEANOS.md, 3.3). Puntúa cada opción, se queda con la mejor y arma su plan. Guarda
## el porqué (las opciones con su puntaje) para la carta del aldeano.
##
## Las opciones (paso 8.1), cada una con su curva:
##   - comer, tomar agua: suben con el hambre y la sed (y a la hora de comer dan ganas);
##   - dormir: de noche, en su carpa (el noctámbulo se acuesta tarde); de día solo agotado;
##   - cosechar lo que marcó el jugador (paso 9.1): talar, picar o juntar bayas, y traerlo a su
##     pila. Lo hacen los peones (adultos y ancianos sin puesto), de día;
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
const WATER_FIRST_M: float = 15.0  ## con sed fuerte, el agua va antes que la comida si queda tantos metros más cerca
const HAUL_SCORE: float = 0.56     ## llevar material: un poco antes que cosechar
const BUILD_SCORE: float = 0.57    ## construir lo que ya tiene todo: antes que llevar más
const HARVEST_SCORE: float = 0.55  ## cosechar: por encima de esperar, por debajo del hambre o la sed fuertes
const ROAD_SCORE: float = 0.54     ## apisonar un camino (13a): lo pidió el jugador, pero después de cosechar, acarrear y construir
const ROAD_PRIORITY: float = 0.04  ## con prioridad (13d): antes que cosechar, acarrear y construir lo normal (0,58), pero no antes que una obra con prioridad (0,59 y 0,6: el revisor; las casas del invierno van primero)
const GRANARY_SCORE: float = 0.53  ## llenar el granero (10c): lo que hace el peón libre, después de lo que pidió el jugador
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
	var hour: float = ctx.get("hour", 12.0)
	var night := GameClock.is_night_hour(hour)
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
	var food := Needs.preferred_food(p.meals, stocks.available(), stocks.free_by_kind()) if stocks else ""
	# Con hambre fuerte, lo más CERCA y no lo más variado (las reglas vigiladas, 5-dic: una se murió de hambre
	# con 167 raciones en las pilas yendo cinco horas a buscar bayas, que eran lo que menos había comido)
	if stocks and Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT:
		var near := nearest_food(stocks, from)
		if near != "": food = near
	var eat_home := false
	if not pantry.is_empty():
		var pile_i := stocks.pile_of(food, from) if food != "" else -1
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
	var scores := {
		"comer": eat_score(p, hour) if food != "" else 0.0,
		"beber": drink_score(p, hour) if not water.is_empty() or drink_home else 0.0,
		"dormir": sleep_score(p, hour) if tent != Vector3.INF else 0.0,
		"abrigarse": warm_score(p, warms_there(float(ctx.get("air", 15.0)), home, ctx.get("weather", {}), p.traits)) if tent != Vector3.INF else 0.0,
	}
	# Con sed fuerte, si el agua queda bastante más cerca que la comida, primero el trago (las reglas vigiladas, 6-dic: una se
	# murió de sed yendo cuatro horas de juego a buscar pescado a la choza del pescador, con el pozo al lado: el hambre le
	# ganaba a la sed por poco y el viaje largo no se corta por la otra necesidad)
	if float(scores.comer) > float(scores.beber) and float(scores.beber) > 0.0 and Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT:
		var food_at := Vector3.INF
		if eat_home: food_at = Sites.door_of(home)
		elif not eat_stall.is_empty(): food_at = eat_stall.pos
		elif stocks and food != "" and stocks.pile_of(food, from) >= 0: food_at = stocks.piles[stocks.pile_of(food, from)].uso
		var water_at: Vector3 = Sites.door_of(home) if drink_home else nearest_water(water, from).uso
		if food_at != Vector3.INF and from.distance_to(water_at) + WATER_FIRST_M < from.distance_to(food_at): scores["beber"] = float(scores.comer) + 0.01
	scores["casa" if apart else "campamento"] = 0.25 if night else 0.4
	var harvest: Harvest = ctx.get("harvest")
	var day: int = ctx.get("day", 1)
	var now: float = ctx.get("now", 0.0)   # horas de juego: lo que no se alcanza queda de lado un rato
	var node := -1
	var laborer := is_laborer(p, hour, day) and p.sick == ""   # los que trabajan: adultos y ancianos, de día; enfermos no (12f: conservan el puesto)
	var job_site: Dictionary = ctx.get("job", {})   # su puesto (un edificio de oficio terminado), o nada
	var peon := laborer and job_site.is_empty()       # los peones: los que trabajan y no tienen puesto
	var job_node := -1
	var job_rake := -1   # la salina (11d) donde hay sal para rastrillar
	var job_salt := -1   # el saladero (11e): la pila de donde traer una bolsa de sal
	var job_fish := -1   # el saladero (11e): la pila de donde traer pescado fresco para salar
	var salt_left := 0   # el saladero (11e): para cuántos pescados alcanza la sal guardada
	var job_hide := -1   # el curtidor (12e): la pila de pieles de donde traer una
	var job_craft := -2  # los talleres (Crafts): la pila de donde traer lo que pide la receta (-1: no pide nada; -2: no le toca)
	var job_fuel := -1   # y la de leña, si el horno no tiene para la próxima tanda
	var job_vats := false   # el curtidor (12e): un balde de agua para las tinas
	var farm_job := {}   # la granja (la siembra): {campo, tarea, celdas} de un campo de su área
	var thresh_pile := -1   # la granja: la pila de gavillas para trillar
	var idle_why := "no queda nada en su zona"   # por qué espera en su puesto (lo dice el plan)
	var ox_drag := {}    # el boyero (10·3b): {buey, obra, que, pila, n}, lo que arrastra con el buey
	var stall_fill := {}   # el mercader (10·4a): {que, tipo, pila | agua, n}, lo que lleva al puesto
	var hunt_prey := -1      # el cazador (12b): el animal que va a cazar
	var hunt_carcass := -1   # o el cazado que tiene que traer y carnear
	var hunt_unfed := false  # el cazador espera a comer antes de salir (la caza es larga)
	var care_patient: Person = null   # la curandera (12d): a quién cura
	var care_garden := false          # o junta hierbas de su huerta
	var stall_deliver := {}   # el mercader (10·4b): {casa, que, tipo, n}, lo que lleva del puesto a una casa
	var ctx_sites: Sites = ctx.get("sites")
	if laborer and not job_site.is_empty() and stocks:
		var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
		if Sites.stopped(job_site) and ctx_sites:   # parado por su meta (10·1): espera en su puesto hasta que baje del mínimo
			idle_why = Limits.wait_why(ctx_sites.product_total(Limits.product_of(String(job_site.tipo)), stocks), Limits.of(job_site), String(job_site.tipo))
			scores["puesto"] = JOB_IDLE_SCORE
		elif info.has("salina"):   # la salina (11d): rastrilla cuando los estanques tienen sal
			var why := ""
			if ctx_sites and ctx_sites.rake_free(int(job_site.id)) > 0:
				if ctx_sites.blocked(int(job_site.id), now): why = "no llegan a los estanques"
			else:
				why = PeopleBalance.salt_why_not(not night, float(ctx.get("air", 15.0)), ctx.get("weather", {}))
				if why == "": why = "los estanques se están secando, la sal sale en un rato"
			idle_why = why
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
			var fish_pile := stocks.pile_of(String(info.sala.de), job_site.pos)
			var salt_pile := stocks.pile_of(String(info.sala.con), job_site.pos)
			idle_why = salt_wait(fish_pile >= 0, salt_left, salt_pile >= 0)
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan al saladero"
			if idle_why == "":
				if salt_left <= 0: job_salt = salt_pile   # primero, una bolsa de sal
				else: job_fish = fish_pile
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.has("taller"):   # los talleres (Crafts): trae lo que pide la receta, lo trabaja en su mesa, deja lo que sale en su pila
			var rc: Dictionary = info.taller
			var src := stocks.pile_of(String(rc.de), job_site.pos) if Crafts.needs_input(rc) and stocks else -1
			var own_pile := -1
			if stocks:
				for i in stocks.piles.size():
					if int(stocks.piles[i].get("obra", -1)) == int(job_site.id) and stocks.piles[i].tipo == String(rc.a): own_pile = i
			var fuel_pile := stocks.pile_of(String(rc.con), job_site.pos) if Crafts.needs_fuel(rc) and stocks else -1
			var stored := int(job_site.get("combustible", 0))
			idle_why = Crafts.wait_why(rc, stocks.free_of(src) if src >= 0 else 0, int(stocks.piles[own_pile].n) if own_pile >= 0 else 0, stored, stocks.free_of(fuel_pile) if fuel_pile >= 0 else 0)
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan al taller"
			if idle_why == "": job_craft = src
			if idle_why == "" and Crafts.short_of_fuel(rc, stored): job_fuel = fuel_pile   # primero, leña para el horno
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.get("curte", false):   # el curtidor (12e): agua para las tinas; después, una piel de la pila del cazador
			var hide_pile := stocks.pile_of("piel", job_site.pos) if stocks else -1
			var coat_pile_own := stocks.drop_pile("abrigo", job_site.pos) if stocks else -1
			var coats: int = int(stocks.piles[coat_pile_own].n) if coat_pile_own >= 0 else 0
			var in_vats := int(job_site.get("agua_tinas", 0))
			idle_why = Clothing.tan_wait(stocks.free_of(hide_pile) if hide_pile >= 0 else 0, in_vats, coats, not water.is_empty())
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan a la curtiduría"
			if idle_why == "":
				if in_vats < Clothing.WATER_PER_COAT: job_vats = true
				else: job_hide = hide_pile
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
		elif info.get("mercado", false):   # el mercader (10·4a): llena el puesto desde las pilas; lleno, atiende
			var counter := Market.counter_spot(job_site)
			var speed := p.speed
			var fits := func(src: Vector3) -> bool: return not too_late(hour, _errand_m(from, src, counter), speed)   # que vuelva antes de acostarse
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # no se llega al mostrador (PeopleSim._unreachable_work): no va y viene con el canasto
			if ctx_sites and not cut_off:
				# Primero el reparto (10·4b): lo que le falta a una casa de su radio, desde el puesto; si no, llenarlo
				stall_deliver = Market.delivery_job(job_site, ctx_sites, now, float(ctx.get("air", 15.0)))
				if not stall_deliver.is_empty() and too_late(hour, _errand_m(from, counter, Sites.door_of(ctx_sites.get_site(int(stall_deliver.casa)))), speed): stall_deliver = {}
				if stall_deliver.is_empty(): stall_fill = Market.fill_job(job_site, ctx_sites, stocks, water, fits)
			var busy := not stall_fill.is_empty() or not stall_deliver.is_empty()
			idle_why = "no llegan al puesto" if cut_off else ("" if busy else Market.wait_why(job_site, ctx_sites, stocks, water, fits) if ctx_sites else "el puesto está lleno")
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("caza", false):   # el cazador (12b): primero lo cazado que espera; si no, una presa de su zona por encima del límite
			var wild: Wildlife = ctx.get("wildlife")
			var hunts: Dictionary = ctx.get("hunts", {})
			var zc := Sites.zone_center(job_site)
			var zr := float(info.zona)
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)
			if wild and not cut_off:
				hunt_carcass = Hunting.carcass_for(job_site, zc, zr, wild, hunts)
				var wolf_danger_c: Callable = ctx.get("wolf_danger", ctx.get("danger", Callable()))
				if hunt_carcass >= 0 and int(wild.carcasses[hunt_carcass].get("mesa", -1)) != int(job_site.id) and (night or (wolf_danger_c.is_valid() and bool(wolf_danger_c.call(wild.carcasses[hunt_carcass].pos)))): hunt_carcass = -1   # a buscar cuerpos, de día y fuera del territorio de los lobos (el revisor); el revolcadero del jabalí, sí (el jabalí avisa antes)
				if hunt_carcass < 0 and not night:
					hunt_prey = Hunting.pick_prey(zc, zr, from, wild, hunts, ctx.get("wild_state", func(_id): return "pasta"), bool(job_site.get("jabali", false)))
					if hunt_prey >= 0:   # los lobos (12c): a cazar no se va a su territorio (al jabalí sí se va: es la presa)
						var prey_boar := String(wild.animals[hunt_prey].especie) == "jabali"
						var wolf_danger: Callable = ctx.get("wolf_danger", Callable())
						if (wolf_danger.is_valid() and bool(wolf_danger.call(wild.animals[hunt_prey].pos))) if prey_boar else _dangerous(ctx, wild.animals[hunt_prey].pos): hunt_prey = -1
					if hunt_prey >= 0:   # que vuelva antes de acostarse: ir, acecharla y traerla a paso de cargado
						var far: float = Vector2(wild.animals[hunt_prey].pos.x - from.x, wild.animals[hunt_prey].pos.z - from.z).length()
						if too_late(hour, far + (far + 20.0) / Hunting.carry_slow(String(wild.animals[hunt_prey].especie)), p.speed, 30.0 + Hunting.BUTCHER_S): hunt_prey = -1
					# Sale comido y tomado (la traza del 5-dic: salía con la comida en 40, la caza duraba medio día y
					# el hambre la cortaba antes del tiro; antes de cortarla, se moría carneando de noche)
					if hunt_prey >= 0 and ((Needs.value(p, Needs.SATIETY) < Hunting.FED_TO_HUNT and food != "") or (Needs.value(p, Needs.THIRST) < Hunting.FED_TO_HUNT and (not water.is_empty() or drink_home))):
						hunt_prey = -1
						hunt_unfed = true
			var busy := hunt_carcass >= 0 or hunt_prey >= 0
			idle_why = "no llegan a la cabaña" if cut_off else ("" if busy else ("es de noche" if night else ("come antes de salir a cazar" if hunt_unfed else (Hunting.wait_why(zc, zr, wild, bool(job_site.get("jabali", false))) if wild else "no hay presas"))))
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("cura", false):   # la curandera (12d): primero el que espera que lo cure; si no, su huerta
			var patients: Array = ctx.get("patients_of", func(_h): return []).call(int(job_site.id))
			if not patients.is_empty(): care_patient = patients[0]
			var herbs := 0
			if stocks:
				var hp := stocks.drop_pile("hierbas", job_site.pos)
				if hp >= 0: herbs = int(stocks.piles[hp].n)
			var grows := Healing.herbs_grow(GameClock.season_of(day))
			if care_patient == null and grows and herbs < Healing.HERBS_CAP and not night: care_garden = true
			var busy := care_patient != null or care_garden
			idle_why = "" if busy else ("es de noche" if night else ("la huerta descansa en invierno" if not grows else "tiene todas las hierbas que entran (%d)" % Healing.HERBS_CAP))
			scores["oficio" if busy else "puesto"] = JOB_SCORE if busy else JOB_IDLE_SCORE
		elif info.get("corral", false):   # el boyero (10·3b): con algo pesado que arrastrar, va a buscar al buey
			var ctx_oxen: Oxen = ctx.get("oxen")
			var free: Array = ctx_oxen.free_in(job_site) if ctx_oxen else []
			if not free.is_empty() and ctx_sites:
				ox_drag = Oxen.drag_for(job_site, ctx_sites, stocks, now)
				if not ox_drag.is_empty(): ox_drag["buey"] = int(free[0].id)
			if not ox_drag.is_empty() and not drag_fits(hour, from, job_site, ox_drag, stocks, ctx_sites): ox_drag = {}
			if ox_drag.is_empty(): peon = laborer   # sin nada que arrastrar, ayuda como peón (no espera parado)
			else: scores["oficio"] = JOB_SCORE
		elif harvest:
			# La leñera (paso 11): tala en su zona y parte ahí mismo, hasta su meta (como los límites de
			# Farthest Frontier: llegada la meta, espera; vuelve cuando la leña baja)
			idle_why = ""
			if info.has("convierte") and ctx_sites:
				idle_why = firewood_wait(ctx_sites.firewood_total(stocks), Sites.firewood_goal(job_site, ctx_sites.homes_count()))
			if idle_why == "":
				# Lo más cerca que no esté en el territorio de los lobos ni en el revolcadero del jabalí (12c; el
				# revisor: con el más cerca en peligro, toda la zona esperaba)
				job_node = harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
				if job_node < 0:
					if harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now) >= 0: idle_why = "lo que queda en su zona está junto a los lobos o al jabalí"
					else: idle_why = zone_why(harvest, job_site, info, day, now)
			scores["oficio" if job_node >= 0 else "puesto"] = JOB_SCORE if job_node >= 0 else JOB_IDLE_SCORE
	# Su casa (11a): con poca leña, a buscar
	var wood_pile := -1
	if is_laborer(p, hour, day) and stocks and Sites.is_home(home):   # también el enfermo, ver abajo
		var air := float(ctx.get("air", 15.0))
		# Lo que ya traen los vecinos cuenta como si estuviera (si no, salían todos a la vez y lo
		# que no entraba volvía a la pila: lo encontró el revisor)
		var have := Sites.firewood_of(home) + float(ctx_sites.firewood_coming(int(home.id)) if ctx_sites else 0)
		var a := firewood_score(have, air)
		# Enfermo (12f): solo con la casa sin leña y frío, que es para no morirse (el año emulado: cuatro de
		# una choza se resfriaron en la carpa, se mudaron a la choza sin leña y se helaron con 30 atados en
		# las pilas, porque el enfermo ni la buscaba)
		if p.sick != "" and not (have <= 0.0 and air < PeopleBalance.HOME_COLD_C): a = 0.0
		# Se la lleva el mercader (10·4b). La red de seguridad de la investigación (lo más criticado de
		# Farthest Frontier, gente que se congela con leña en el almacén): con frío y casi sin leña, va igual
		if a > 0.0 and Market.covers(ctx_sites, home, "leña", now) and not (have < PeopleBalance.MARKET_COLD_SELF and air < PeopleBalance.HOME_COLD_C): a = 0.0
		if a > 0.0:
			wood_pile = stocks.pile_of("leña", from)
			if wood_pile >= 0 and have > 0.0 and too_late(hour, _errand_m(from, stocks.piles[wood_pile].uso, Sites.door_of(home)), p.speed): wood_pile = -1
			if wood_pile >= 0:
				scores["abastecer"] = a
				# Con la casa sin leña y frío, calentarse adentro no sirve (abriga como paredes solas):
				# primero la leña. Si no, con poco calor se encerraba en la casa fría una y otra vez
				# hasta morir con la pila llena (lo encontró el revisor, 3-dic).
				# Le gana a abrigarse con lo que abrigarse VALE ahí (su casa sin leña no calienta), no con la
				# emergencia del helado: con warm_score(p) valía 1,45 y le ganaba a tomar con la sed en cero;
				# salía a la pila (un viaje que no se corta) y se moría de sed o de hambre llevando leña
				# (el año emulado del 6-dic: 2 de las 23 muertes de sed o hambre de tres semillas, llevando leña).
				if have <= 0.0 and air < PeopleBalance.HOME_COLD_C:
					scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))
	# La despensa (10a): con poca comida guardada, uno de la casa va a buscar a la pila más cerca
	var pantry_pile := -1
	var pantry_kind := ""
	if laborer and stocks and ctx_s and Sites.is_home(home):
		var have_food := Sites.pantry_total(home) + ctx_s.food_coming(int(home.id))
		var ps := pantry_score(have_food, Sites.food_low_of(home))   # la casa más grande repone antes (5.23)
		if ps > 0.0 and have_food > 0 and Market.covers(ctx_s, home, "comida", now): ps = 0.0   # se la lleva el mercader (10·4b)
		if ps > 0.0:
			var door := Sites.door_of(home)
			var near := {}   # tipo → qué tan lejos está su pila más cerca, desde la casa
			for k in stocks.free_by_kind():
				var pi := stocks.pile_of(k, door)
				if pi >= 0: near[k] = Vector2(stocks.piles[pi].uso.x - door.x, stocks.piles[pi].uso.z - door.z).length()
			pantry_kind = pantry_pick(ctx_s.pantry_with_coming(int(home.id)), stocks.free_by_kind(), near)
			if pantry_kind != "": pantry_pile = stocks.pile_of(pantry_kind, door)
			# Un mandado largo (10c: el que vive aparte) no se empieza si no vuelve antes de acostarse;
			# con la despensa vacía, igual (lo encontró la sonda de la mudanza: salía a la tarde y caminaba de noche)
			if pantry_pile >= 0 and have_food > 0 and too_late(hour, _errand_m(from, stocks.piles[pantry_pile].uso, door), p.speed): pantry_pile = -1
			if pantry_pile >= 0: scores["despensa"] = ps
	# El agua de la casa (10b): con poca, uno de la casa llena el balde en el agua más cerca
	if laborer and ctx_s and Sites.is_home(home) and not water.is_empty():
		var have_w := Sites.water_of(home) + ctx_s.water_coming(int(home.id))
		var ws := water_score(have_w)
		if ws > 0.0 and have_w > 0 and Market.covers(ctx_s, home, "agua", now): ws = 0.0   # se la lleva el mercader (10·4b)
		var door_w := Sites.door_of(home)
		if ws > 0.0 and have_w > 0 and too_late(hour, _errand_m(from, nearest_water(water, door_w).uso, door_w), p.speed): ws = 0.0
		if ws > 0.0: scores["agua"] = ws
	if harvest and stocks and peon and harvest.has_work(day, now):
		var danger := func(q: Vector3) -> bool: return _dangerous(ctx, q)   # lo marcado junto a los lobos o al jabalí espera; lo demás no (el revisor)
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
			road_job = roads.next_tramo(from, gone, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
			if not road_job.is_empty(): scores["apisonar"] = ROAD_SCORE + ROAD_PRIORITY * float(roads.get_road(int(road_job[0])).get("prioridad", 0))
	# La piedra para mejorar un camino (13c): la que sobra en las pilas después de lo que esperan las obras
	var road_stone: Array = []
	if roads and peon and stocks and roads.wants_stone() and road_stone_free(stocks, ctx.get("sites")) > 0:
		road_stone = roads.next_stone(from, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
		if not road_stone.is_empty(): scores["piedra_camino"] = ROAD_SCORE + ROAD_PRIORITY * float(roads.get_road(int(road_stone[0])).get("prioridad", 0))
	var sites: Sites = ctx.get("sites")
	var haul: Array = []
	var site_build := -1
	if sites and stocks and peon:
		var risky := func(q: Vector3) -> bool: return _dangerous(ctx, q)   # la obra junto a los lobos o a un jabalí espera (6-dic)
		haul = sites.next_haul(from, stocks.free_all(), now, ctx.get("ox_hold", {}), false, risky)   # lo que esperan los bueyes no se lleva a mano (10·3b)
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE + 0.03 * float(sites.get_site(haul[0]).get("prioridad", 0))
		site_build = sites.next_build(from, now, false, harvest.gone if harvest else {}, risky)   # con su lugar sin limpiar, no (6-dic)
		if site_build >= 0: scores["construir"] = BUILD_SCORE + 0.03 * float(sites.get_site(site_build).get("prioridad", 0))
	# Los del puesto parado ayudan a levantar las CASAS (las casas primero, 5-dic; el año emulado: con todos con puesto, las chozas
	# del invierno quedaban al 0 % mientras la leñera llegaba a su meta y la granja esperaba el invierno, y
	# el invierno los agarraba en la carpa). Solo casas y solo mientras alguien duerma sin cama: por
	# cualquier otra obra el puesto no se deja (eso es de los peones)
	if sites and stocks and laborer and not peon and scores.has("puesto") and not scores.has("oficio") and int(sites.homeless) > 0 and p.carry == "":
		var risky2 := func(q: Vector3) -> bool: return _dangerous(ctx, q)
		haul = sites.next_haul(from, stocks.free_all(), now, ctx.get("ox_hold", {}), true, risky2)
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE
		site_build = sites.next_build(from, now, true, harvest.gone if harvest else {}, risky2)
		if site_build >= 0: scores["construir"] = BUILD_SCORE
		if site_build < 0 and harvest and node < 0:   # la casa tapada por árboles (6-dic): también la limpian (el revisor)
			node = harvest.nearest_among(sites.house_clearing(harvest.gone), from, day, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
			if node >= 0: scores["cosechar"] = HARVEST_SCORE
	# El granero (10c): el peón libre lleva comida del campamento al granero del barrio lejos; un
	# viaje que no vuelve antes de acostarse no se empieza
	var granary := {}
	if sites and stocks and peon:
		granary = Granary.next_haul(stocks, sites, from)
		if not granary.is_empty():
			var src: Vector3 = stocks.piles[granary.origen].uso
			var dst: Vector3 = stocks.piles[granary.destino].uso
			if too_late(hour, _errand_m(from, src, dst), p.speed): granary = {}
		if not granary.is_empty(): scores["granero"] = GRANARY_SCORE
	# El entierro (11.5·4c, como Farthest Frontier): el peón libre carga al muerto y lo lleva al
	# cementerio (el que no es de la aldea, a la fosa común). Recién muerto, lo último que hace; con las horas
	# que el cuerpo lleva en el suelo pasa adelante (Burials.score_for, 6-dic). Un viaje que no vuelve antes de
	# acostarse no se empieza; un muerto en el territorio de los lobos o junto a un jabalí espera (12c)
	var burial := {}
	var burials: Burials = ctx.get("burials")
	var deaths: Deaths = ctx.get("deaths")
	if sites and peon and burials and deaths:
		burial = burials.next_job(deaths, sites, from, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
		if not burial.is_empty():
			var body_at: Vector3 = deaths.get_dead(int(burial.muerto)).pos
			var work := Burials.LIFT_S + (Burials.DIG_S if int(burial.lugar) >= 0 else Burials.THROW_S)   # cavar es hora y media de juego (el revisor)
			if too_late(hour, _errand_m(from, body_at, sites.get_site(int(burial.obra)).pos), p.speed, work): burial = {}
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
			if night and wolf_d.is_valid() and bool(wolf_d.call(q.position)): continue   # de noche los lobos rondan su territorio: se espera a la mañana (el revisor: entraba, huía y volvía); el jabalí de noche duerme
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
	if stocks and not night and not p.in_cradle and p.carry == "" and p.age(day) >= 3.0 and Clothing.wants_coat(p.coat_until, now_days):
		coat_pile = stocks.pile_of("abrigo", from)
		if coat_pile >= 0:
			var far_c: float = Vector2(stocks.piles[coat_pile].uso.x - from.x, stocks.piles[coat_pile].uso.z - from.z).length()
			if far_c > Clothing.WEAR_REACH_M or _dangerous(ctx, stocks.piles[coat_pile].uso) or too_late(hour, 2.0 * far_c, p.speed): coat_pile = -1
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
	if coat_pile < 0 and stocks and not night and not p.in_cradle and p.carry == "" and p.age(day) >= PeopleBalance.ADULT_AGE:
		for kind in ["ropa", "zapatos"]:
			var until := p.tunic_until if kind == "ropa" else p.shoes_until
			if not Clothing.wants(until, now_days): continue
			var gp := stocks.pile_of(kind, from)
			if gp < 0: continue
			var far_g: float = Vector2(stocks.piles[gp].uso.x - from.x, stocks.piles[gp].uso.z - from.z).length()
			if far_g > Clothing.WEAR_REACH_M or _dangerous(ctx, stocks.piles[gp].uso) or too_late(hour, 2.0 * far_g, p.speed): continue
			coat_pile = gp
			wear_kind = kind
			scores["vestirse"] = WEAR_SCORE
			break
	if not night and hour < Healing.CARE_UNTIL and not p.in_cradle and Healing.needs_care(p.wounded, p.health, p.treated_until, now_days, p.sick != "") and p.carry == "":
		care_site = ctx.get("care_hut", func(_x): return {}).call(p)
		if not care_site.is_empty():
			scores["curarse"] = Healing.SCORE
			# Grave y sin cama libre de ella: a la mesa igual, antes que a su casa (el revisor: no se curaba nunca)
			if scores.has("reposar") and (ctx.get("care_bed", func(_x): return []).call(from) as Array).is_empty(): scores["curarse"] = REST_SCORE + 0.01
	# El luto (11.5·4d): a veces, de día, el que está de luto va a arrodillarse un rato a la tumba. Se
	# tira una vez por día (el día que no le toca, no va); la referencia, panel 5
	var visit := {}
	if not p.grief.is_empty() and sites and not p.in_cradle and not night and not is_evening(hour) and p.visited_day != day:
		var rec: Dictionary = p.grief
		var gs: Dictionary = sites.get_site(int(rec.get("obra", -1))) if int(rec.get("tumba", -1)) >= 0 else {}
		if not gs.is_empty() and bool(Sites.BUILDINGS[gs.tipo].get("cementerio", false)):
			if p.visit_roll.x != day:   # una tirada por día; el día se gasta recién cuando va (el revisor: perdía contra el puesto y lo gastaba igual)
				p.visit_roll = Vector2i(day, 1 if p.rng.randf() < Mourning.VISIT_CHANCE else 0)
			if p.visit_roll.y == 1:
				visit = {"obra": gs, "lugar": int(rec.tumba), "nombre": String(rec.get("nombre", "alguien")).get_slice(" ", 0)}
				scores["tumba"] = Mourning.VISIT_SCORE
	# El atardecer (8.2): el trabajo pesa menos y la plaza llama, salvo al trabajador
	if is_evening(hour) and not night:   # también los chicos: no trabajan, pero se juntan
		if laborer and not "trabajador" in p.traits:
			for k in ["cosechar", "acarrear", "construir", "oficio", "puesto", "enterrar", "apisonar", "piedra_camino"]:
				if scores.has(k): scores[k] = float(scores[k]) * PeopleBalance.EVENING_WORK
		if not lives_apart(tent, camp):   # la plaza es de los vecinos (10c)
			scores["plaza"] = PeopleBalance.PLAZA_SCORE + (PeopleBalance.PLAZA_SOCIABLE if "sociable" in p.traits else 0.0)
	# Enfermo (12f): hace cama y se levanta a comer, a tomar y a que lo atienda la curandera; nada más
	if p.sick != "" and not p.in_cradle:
		for k in scores.keys():
			if not k in SICK_OPTIONS: scores.erase(k)
		if not night: scores["guardar_cama"] = SICK_REST_SCORE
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
			var what := "agua" if kind == "agua" else ("leña" if kind == "leña" else String(PeopleBalance.FOODS[kind].get("varios", PeopleBalance.FOODS[kind].nombre)))
			match String(stall_deliver.que):
				"comida": reserve_food = [int(house.id), n, kind]
				"leña": reserve_firewood = [int(house.id), n]
				"agua": reserve_water_home = [int(house.id), n]
			plan = [Plan.go_to(Market.counter_spot(job_site), "va al puesto a cargar " + what),
				Plan.take_home(int(job_site.id), kind, Market.look_point(job_site), ("carga %s en el canasto" % what) if String(stall_deliver.que) == "comida" else ("ata la leña" if kind == "leña" else "llena el balde"), n, true),
				Plan.go_to(Sites.door_of(house), "le lleva %s a una casa" % what),
				Plan.store_home(int(house.id), house.pos, "deja %s en la casa" % what)]
		"oficio" when not stall_fill.is_empty():   # el mercader (10·4a): a la pila (o al agua), y de vuelta al mostrador a acomodarlo
			var counter := Market.counter_spot(job_site)
			var n := int(stall_fill.n)
			match String(stall_fill.que):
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
					if kind == "leña": reserve_firewood = [int(job_site.id), n]
					else: reserve_food = [int(job_site.id), n, kind]
					plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar %s para el puesto" % item),
						Plan.take(int(stall_fill.pila), pile.centro, ("llena el canasto de %s" % item) if kind != "leña" else "ata la leña", n),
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
		"oficio" when job_craft >= -1:   # un taller (Crafts): lo que pide de la pila más cerca, a la mesa, a trabajarlo
			var rc: Dictionary = Sites.BUILDINGS[job_site.tipo].taller
			var table := Sites.table_of(job_site)
			var work_at := free_spot(around(table, 0.9, from, 6), taken)
			if job_fuel >= 0:   # el horno sin leña: primero, unos atados de la leñera
				reserve = job_fuel
				var fp: Dictionary = stocks.piles[job_fuel]
				var nf := mini(Crafts.FUEL_TRIP, mini(stocks.free_of(job_fuel), Crafts.FUEL_CAP - int(job_site.get("combustible", 0))))
				plan = [Plan.go_to(free_spot(beside(fp.uso, fp.centro), taken), "va a buscar leña para el horno"),
					Plan.take(job_fuel, fp.centro, "agarra %d atados de leña" % nf if nf > 1 else "agarra un atado de leña", maxi(nf, 1)),
					Plan.go_to(work_at, "lleva la leña al horno"),
					Plan.fuel(int(job_site.id), table, "carga leña en el horno")]
			elif job_craft >= 0:
				reserve = job_craft
				var pile: Dictionary = stocks.piles[job_craft]
				var n := int(rc.get("n_de", 1))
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
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar pescado fresco para salar"),
				Plan.take(job_fish, pile.centro, "agarra pescado fresco", n),
				Plan.go_to(free_spot(around(table, 0.9, from, 6), taken), "lleva el pescado a la mesa del saladero"),
				Plan.salt_fish(int(job_site.id), table, "sala el pescado")]
		"abastecer":   # a la pila de leña, de a dos atados, y a guardarla en su casa
			reserve = wood_pile
			reserve_firewood = [int(home.id), PeopleBalance.FIREWOOD_CARRY]   # los demás vecinos ya la cuentan
			var pile: Dictionary = stocks.piles[wood_pile]
			var bed: String = ctx.get("bed", "su choza")
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar leña para " + bed),
				Plan.take(wood_pile, pile.centro, "agarra leña", PeopleBalance.FIREWOOD_CARRY),
				Plan.go_to(Sites.door_of(home), "lleva leña a " + bed),
				Plan.store_home(int(home.id), home.pos, "guarda leña en " + bed)]
		"rescatar":   # al caído (12c): lo levanta, se lo carga al hombro y lo lleva a su cama
			var q := rescue_of
			var bed: Array = ctx.get("care_bed", func(_x): return []).call(q.position)   # una cama de la curandera si hay y no queda mucho más lejos (12d)
			if bed.is_empty(): bed = ctx.get("bed_near", func(_x): return [camp, -1]).call(q.position)   # si no, la cama más cerca: cargado se camina despacio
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
		"curarse":   # a la mesa de la curandera, a que le cure la herida (12d) o lo atienda enfermo (12f)
			var seat := Healing.patient_spot(care_site)
			var ill := p.sick != "" and not (p.wounded and p.health < Healing.TREAT_BELOW)
			plan = [Plan.go_to(free_spot([seat, seat + Vector3(0.9, 0, 0.3), seat + Vector3(-0.9, 0, 0.3)], taken), ("va a que la curandera %s atienda" % ("la" if p.sex == "f" else "lo")) if ill else "va a que le curen la herida"),
				Plan.await_care(int(care_site.id), care_site.pos + Basis(Vector3.UP, float(care_site.yaw)) * Vector3(Sites.BUILDINGS[care_site.tipo].get("mesa", Vector3.ZERO)), Healing.WAIT_S, ("espera sentada que la atiendan" if p.sex == "f" else "espera sentado que lo atiendan") if ill else ("espera sentada que le curen la herida" if p.sex == "f" else "espera sentado que le curen la herida"))]
		"guardar_cama":   # enfermo (12f): a su cama (la casa o la carpa), un rato, y vuelve a decidir
			var bed: Array = ctx.get("bed_of", func(_x): return [camp, -1]).call(p)
			var what := String(Sickness.KINDS[p.sick].nombre)
			plan = [Plan.go_to(bed[0], "va a acostarse: tiene " + what), Plan.rest(SICK_REST_S, "hace cama en %s: tiene %s" % [String(ctx.get("bed", "su cama")), what])]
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
			reserve_node = job_node
			reserve_job = true
			var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
			var n: Dictionary = harvest.nodes[job_node]
			var h: Dictionary = PeopleBalance.HARVEST[n.tipo]
			var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile(h.da, job_site.pos), 0)]
			var item: String = Stocks.catalog(h.da).get("nombre", h.da)
			var secs: float = h.s
			if n.tipo == "pesca":   # pescar: cuánto tarda en picar es de cada vez; en invierno, más (11b)
				secs *= p.rng.randf_range(0.75, 1.3) * (PeopleBalance.FISH_WINTER if GameClock.season_of(day) == 3 else 1.0)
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
		"campamento":   # sin nada que hacer: espera en el claro. De noche, un rato corto (una hora de noche son 9 s y no 20)
			var stay := p.rng.randf_range(5.0, 10.0) if night else p.rng.randf_range(20.0, 45.0)
			plan = [Plan.go_to(free_spot(camp_spots(camp, p.rng), taken), "va al campamento"), Plan.wait(stay, "espera en el campamento")]
		"casa":   # vive aparte (10c): espera en la puerta de su casa
			var stay := p.rng.randf_range(5.0, 10.0) if night else p.rng.randf_range(20.0, 45.0)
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
				reserve = stocks.pile_of(food, from)
				var pile: Dictionary = stocks.piles[reserve]
				# Se sienta en el campamento si la pila es de ahí; si es de un granero o de una choza
				# lejos (10c), al lado de la pila: si no, sacaba la comida a 8 m de su casa y caminaba
				# 276 m al campamento para comerla (lo encontró la sonda de la mudanza)
				var seats: Array = camp_spots(camp, p.rng) if eats_at_camp(pile.uso, camp) else around(pile.uso, 2.2, from, 8)
				plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + name),
					Plan.take(reserve, pile.centro, "agarra " + name),
					Plan.go_to(free_spot(seats, taken), "se sienta a comer"),
					Plan.eat("come " + name)]
		"granero":   # a la pila del campamento, de a GRANARY_CARRY, y al granero (10c)
			reserve = int(granary.origen)
			var src: Dictionary = stocks.piles[granary.origen]
			var dst: Dictionary = stocks.piles[granary.destino]
			var what: String = String(PeopleBalance.FOODS[granary.tipo].get("varios", PeopleBalance.FOODS[granary.tipo].nombre))
			# Con una carretilla libre del granero, lo de cuatro viajes de una vez (10·2), si mueve por lo menos
			# dos y si el que decide está cerca de ellas (las carretillas están en el granero, que es adonde se
			# lleva: desde el campamento, ir a buscarla y volver costaba más que dos viajes a mano; de vuelta
			# de un viaje, en el granero, sí conviene)
			var gs: Dictionary = sites.get_site(int(granary.granero))
			var nb: int = mini(mini(Barrows.load_for(PeopleBalance.GRANARY_CARRY), int(granary.get("falta", 0))), int(granary.get("libres", 0)))
			var park := Barrows.stand_point(gs)
			# Con la carretilla el mandado pasa antes por ella y vuelve a dejarla: un viaje que no vuelve antes de acostarse no se empieza (el revisor)
			var long := _errand_m(from, park, src.uso) + _errand_m(src.uso, dst.uso, park)
			var near_barrows := Vector2(park.x - from.x, park.z - from.z).length() <= Barrows.PICKUP_M
			if near_barrows and sites.barrows.free_of(gs) > 0 and Barrows.worth(float(nb) / PeopleBalance.GRANARY_CARRY) and not too_late(hour, long, p.speed):
				park = free_spot(_beside_barrows(park), taken)
				reserve_barrow = int(gs.id)
				reserve_n = nb
				reserve_granary = [int(granary.granero), String(granary.tipo), nb]
				plan = [Plan.go_to(park, "va a buscar la carretilla del granero"),
					Plan.barrow(int(gs.id), "tomar", gs.pos, "saca la carretilla"),
					Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va con la carretilla a buscar " + what),
					Plan.take(int(granary.origen), src.centro, "carga %d %s" % [nb, what], nb),
					Plan.go_to(free_spot(beside(dst.uso, dst.centro), taken), "lleva " + what + " al granero"),
					Plan.drop(dst.centro, "descarga " + what + " en el granero"),
					Plan.go_to(park, "devuelve la carretilla"),
					Plan.barrow(int(gs.id), "dejar", gs.pos, "deja la carretilla en su lugar")]
			else:
				reserve_granary = [int(granary.granero), String(granary.tipo), int(granary.n)]   # los demás ya las cuentan
				plan = [Plan.go_to(free_spot(beside(src.uso, src.centro), taken), "va a buscar " + what + " para el granero"),
					Plan.take(int(granary.origen), src.centro, "agarra " + what, int(granary.n)),
					Plan.go_to(free_spot(beside(dst.uso, dst.centro), taken), "lleva " + what + " al granero"),
					Plan.drop(dst.centro, "deja " + what + " en el granero")]
		"despensa":   # a la pila, de a FOOD_CARRY raciones de lo que menos tiene la casa, a guardarlas (10a)
			reserve = pantry_pile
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
		"dormir":
			var bed: String = ctx.get("bed", "su carpa")
			plan = [Plan.go_to(tent, "va a " + bed), Plan.sleep("duerme en " + bed)]
		"plaza":   # al atardecer, la ronda en el medio del campamento, mirando al medio
			var stay := p.rng.randf_range(25.0, 40.0) * (1.4 if "sociable" in p.traits else 1.0)
			var ring := around(camp, PeopleBalance.PLAZA_RING, from, 10) + around(camp, PeopleBalance.PLAZA_RING_OUT, from, 16)   # con más de diez, la ronda de afuera
			plan = [Plan.go_to(free_spot(ring, taken), "va a la plaza"), Plan.wait(stay, "charla en la plaza", camp)]
		"abrigarse":   # con frío: a su choza o a su carpa, hasta entrar en calor (paso 8.2)
			var bed: String = ctx.get("bed", "su carpa")
			plan = [Plan.go_to(tent, "tiene frío: va a " + bed), Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en " + bed)]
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
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso) if Barrows.worth(float(loads)) else {}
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
			var depot: Dictionary = sites.barrows.near_free(sites, "deposito", pile.uso) if sites and Barrows.worth(float(loads)) else {}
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
				Plan.build(site_build, Sites.BUILD_CHUNK, site.pos, ("mejora la casa (la hace %s)" % HouseLevels.title(int(site.mejora.nivel)).to_lower()) if site.has("mejora") else "construye " + Sites.named(site.tipo))]
	return {"plan": plan, "why": ranked(scores), "reserve": reserve, "reserve_node": reserve_node, "reserve_haul": reserve_haul, "reserve_build": reserve_build, "reserve_job": reserve_job, "reserve_firewood": reserve_firewood, "reserve_rake": reserve_rake, "reserve_pantry": reserve_pantry, "reserve_food": reserve_food,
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

## ¿Trabaja a esta hora? (adultos y ancianos, de día): los que van a buscar leña, cosechan y
## construyen. Los niños, y todos de noche, no salen (por eso no se los saca de abrigarse: el revisor).
static func is_laborer(p: Person, hour: float, day: int) -> bool:
	return not GameClock.is_night_hour(hour) and p.stage(float(day)) != "nino"

## Por qué la leñera espera (puro, paso 11; "" si trabaja): llegó a su meta. Cuenta la leña de las
## pilas y la guardada en las casas: la que hay para el invierno.
static func firewood_wait(have: float, goal: int) -> String:
	if have >= float(goal): return "hay leña para el invierno (%d de %d)" % [int(floor(have)), goal]
	return ""

## Por qué un puesto con zona no tiene qué hacer, dicho como corresponde (puro con los datos, 11b).
static func zone_why(harvest: Harvest, site: Dictionary, info: Dictionary, day: int, now: float) -> String:
	var fishing := String(info.cosecha) == "pesca"
	return {"ocupado": "los demás ya están en lo que queda", "descansa": "los peces se espantaron: vuelven en un rato",
		"lejos": "no llegan a la orilla de su zona" if fishing else "no llegan a lo que queda en su zona",
		"helado": "el lago está helado: en invierno se pesca en el mar", "nada": "no queda nada en su zona"}.get(
		harvest.why_none(Sites.zone_center(site), float(info.zona), String(info.cosecha), day, now), "no queda nada en su zona")

## Las ganas de llevar leña a su casa (puro): con la mitad o más, nada; con menos, sube (0,4 …
## 0,55, por debajo del puesto); vacía y con frío, le gana a su puesto (0,67). Templada, una casa
## vacía no hace dejar el trabajo: esa leña no se quema hasta que refresque.
static func firewood_score(have: float, air_c: float) -> float:
	if have > PeopleBalance.FIREWOOD_LOW: return 0.0
	var v := 0.4 + (PeopleBalance.FIREWOOD_LOW - have) / PeopleBalance.FIREWOOD_LOW * 0.15
	if air_c < PeopleBalance.HOME_COLD_C: v += 0.12
	return v

## Las ganas de llenar la despensa (puro, 10a): nada con más de HOME_FOOD_LOW raciones (contando
## las que vienen en camino); vacía, le gana a su puesto (si no, nadie llenaba la del que trabaja lejos).
static func pantry_score(have: int, low: int = PeopleBalance.HOME_FOOD_LOW) -> float:
	if have > low: return 0.0
	return 0.42 + float(low - have) / float(maxi(low, 1)) * 0.2

## Las ganas de traer agua a la casa (puro, 10b): como la despensa, con su propio umbral.
static func water_score(have: int) -> float:
	if have > PeopleBalance.HOME_WATER_LOW: return 0.0
	return 0.42 + float(PeopleBalance.HOME_WATER_LOW - have) / float(maxi(PeopleBalance.HOME_WATER_LOW, 1)) * 0.2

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

## ¿Un mandado de `meters` m empezado a `hour` termina después de la hora de acostarse? (puro, 10c)
## A `speed` m/s, con las horas de día (20 s de juego): de noche caminar cuesta el doble de horas.
## ¿Se come en el campamento lo de esta pila? (puro, 10c) Si queda a NEIGHBOR_M m o menos de él;
## lo de una pila lejos (un granero, la choza de un oficio) se come al lado.
static func eats_at_camp(pile_use: Vector3, camp: Vector3) -> bool:
	return Vector2(pile_use.x - camp.x, pile_use.z - camp.z).length() <= PeopleBalance.NEIGHBOR_M

## ¿Sale el boyero a este arrastre? (puro con los datos, 10·3b) El viaje entero a paso de buey tiene
## que volver antes de acostarse. Lo usa también lo que esperan los bueyes (PeopleSim._ox_hold).
static func drag_fits(hour: float, from: Vector3, pen: Dictionary, job: Dictionary, stocks: Stocks, sites: Sites) -> bool:
	return not too_late(hour, Oxen.trip_m(from, pen, job, stocks, sites), OxenRun.LEAD_SPEED)

static func too_late(hour: float, meters: float, speed: float, work_s: float = 0.0) -> bool:
	var h := (meters / maxf(speed, 0.1) + work_s) / GameClock.SECONDS_PER_DAY_HOUR   # `work_s`: lo que se trabaja en el camino (cavar la tumba)
	return hour + h > PeopleBalance.BEDTIME

## Lo que se camina en un mandado: de donde está hasta donde se busca, y de ahí a la casa.
## Dónde pararse a buscar o dejar una carretilla (10·2): frente a las dos, o un poco al costado.
static func _beside_barrows(stand: Vector3) -> Array:
	return [stand, stand + Vector3(0.8, 0.0, 0.0), stand - Vector3(0.8, 0.0, 0.0), stand + Vector3(0.0, 0.0, 0.8)]

static func _errand_m(from: Vector3, source: Vector3, door: Vector3) -> float:
	return Vector2(source.x - from.x, source.z - from.z).length() + Vector2(door.x - source.x, door.z - source.z).length()

## ¿Vive aparte? (puro, 10c) Su cama (la puerta de su casa o su carpa) a más de NEIGHBOR_M m del
## campamento: no va a la plaza y espera en su casa.
static func lives_apart(bed: Vector3, camp: Vector3) -> bool:
	return bed != Vector3.INF and Vector2(bed.x - camp.x, bed.z - camp.z).length() > PeopleBalance.NEIGHBOR_M

## ¿Es la hora de la plaza? (el atardecer)
static func is_evening(hour: float) -> bool:
	return hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]

## Las ganas de calentarse (puro): nada abrigado; sube con el frío. Con 30 de calor ya le gana
## a su puesto (0,6). Helado (debajo de FREEZING), le gana también a comer y a tomar: el frío quita
## vida tres veces más rápido que el hambre y más que la sed, y afuera, con helada, el calor baja
## ~17 por hora. Sin esto, con todo apretando, salía al pozo con el calor en cero y moría en el camino
## con comida en las pilas y leña en su casa (el año emulado del 4-dic, en las dos sesiones).
## `warms`: si su refugio de verdad le sube el calor (warms_there). La emergencia es solo entonces: en
## una carpa con helada, o en su casa sin leña, abrigarse no sube el calor y le ganaba siempre a comer,
## tomar y dormir (el revisor).
static func warm_score(p: Person, warms: bool = true) -> float:
	var w := Needs.value(p, Needs.WARMTH)
	if w >= PeopleBalance.FIND_WARMTH: return 0.0
	var v := 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55
	if warms and w < PeopleBalance.FREEZING: v = PeopleBalance.FREEZING_SCORE + 0.1 * (1.0 - w / PeopleBalance.FREEZING)   # siempre arriba de comer y tomar: si no, PeopleSim._urgent lo cortaba y volvía a elegir comer, sin fin
	return v

## La leña primero (puro): con la casa sin leña y frío, llevarla le gana a calentarse adentro por poco;
## nada más. Si la casa sin leña no calienta, abrigarse vale como mucho 1 y la sed o el hambre fuertes
## le ganan a los dos (el trago está más cerca que el viaje a la pila y el que se muere de sed no llega).
static func wood_first_score(a: float, warm_here: float) -> float:
	return maxf(a, warm_here + 0.05)

## ¿Su refugio le sube el calor? (puro) Su casa con leña, su casa sin leña (las paredes solas) o su
## carpa, con este aire y este tiempo.
static func warms_there(air: float, home: Dictionary, weather: Dictionary, traits: Array) -> bool:
	var shelter := "carpa" if home.is_empty() or not Sites.is_home(home) else ("casa" if Sites.firewood_of(home) > 0.0 else "casa_fria")
	return Climate.warmth_rate(Climate.felt(air, shelter, weather, traits, false)) > 0.0

## Las ganas de comer (puro): nada lleno; sube con el hambre; a la hora de comer, más. De
## noche, solo si es tanta que lo despertaría (si no, a dormir y se come de mañana).
static func eat_score(p: Person, hour: float) -> float:
	var s := Needs.value(p, Needs.SATIETY)
	if GameClock.is_night_hour(hour) and s >= PeopleBalance.WAKE_THIRST: return 0.0
	var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
	var v := 0.0
	if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
	if s < start + 15.0 and is_meal_hour(hour): v += 0.3
	return v

## Las ganas de tomar agua (puro): un poco por encima de las de comer (la sed aprieta antes);
## antes de acostarse, un trago aunque no apriete. De noche, como comer: solo si despertaría.
static func drink_score(p: Person, hour: float = 12.0) -> float:
	var h := Needs.value(p, Needs.THIRST)
	if GameClock.is_night_hour(hour) and h >= PeopleBalance.WAKE_THIRST: return 0.0
	var v := 0.0
	if h < 70.0: v = 0.18 + 0.9 * clampf((70.0 - h) / 55.0, 0.0, 1.0)
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
	return v

## Las ganas de dormir (puro): desde la hora de acostarse (con la última luz; el noctámbulo a
## las 22) hasta el alba, a la carpa; de día, solo agotado. Nunca si ya está para levantarse
## (`rested`): la MISMA regla que lo despierta, así no se acuesta y se levanta en el acto (al
## madrugador le pasaba entre las 5 y las 6, la sonda del 2-dic).
static func sleep_score(p: Person, hour: float) -> float:
	if rested(p, hour): return 0.0
	var r := Needs.value(p, Needs.REST)
	var bed := PeopleBalance.BEDTIME_LATE if "noctambulo" in p.traits else PeopleBalance.BEDTIME
	if hour >= bed or hour < GameClock.DAWN: return 0.95 if r < 98.0 else 0.4
	if GameClock.is_night_hour(hour): return 0.2   # el noctámbulo, antes de su hora
	return 0.85 if r < 15.0 else 0.0

## ¿Ya está para levantarse? (puro) De día y descansado; el madrugador, desde una hora antes del
## alba y con un poco menos.
static func rested(p: Person, hour: float) -> bool:
	var early := "madrugador" in p.traits
	var day := not GameClock.is_night_hour(hour) or (early and hour >= GameClock.DAWN - 1.0 and hour < 12.0)
	return day and Needs.value(p, Needs.REST) >= PeopleBalance.WAKE_REST * (0.9 if early else 1.0)

## ¿Se despierta? (puro) Con sed o hambre fuerte (si hay con qué), o ya descansado (`rested`).
static func wakes(p: Person, hour: float, food: bool, water: bool) -> bool:
	if water and Needs.value(p, Needs.THIRST) < PeopleBalance.WAKE_THIRST: return true
	if food and Needs.value(p, Needs.SATIETY) < PeopleBalance.WAKE_THIRST: return true
	return rested(p, hour)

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

## El agua más cerca (el pozo cuenta un poco más cerca: es lo de siempre).
## La comida libre más cerca de `from` (puro con las pilas): el tipo, o "" si no queda.
static func nearest_food(stocks: Stocks, from: Vector3) -> String:
	var best := ""
	var best_d := INF
	for kind in stocks.available():
		var i := stocks.pile_of(kind, from)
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
static func ranked(scores: Dictionary) -> Array:
	var out: Array = []
	for k in scores: out.append([k, snappedf(float(scores[k]), 0.01)])
	out.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[0] < b[0]))
	return out

## La de mayor puntaje; un empate lo decide el azar de la persona (así la partida se repite).
## ¿Es peligroso ir a `pos`? (12c): adentro del territorio de una guarida con lobos (ctx "danger").
## Las piedras de las pilas que pueden ir a los caminos (13c): las libres menos las que todavía esperan
## las obras (PROPUESTO: las obras van primero; un pozo o un granero valen más que un camino más rápido).
static func road_stone_free(stocks: Stocks, sites: Sites) -> int:
	if stocks == null: return 0
	var n := int(stocks.free_all().get("piedra", 0))
	if sites:
		for s in sites.sites:
			if Sites.in_works(s): n -= maxi(sites.missing(int(s.id), "piedra"), 0)   # la mejora de una casa también es obra (el revisor)
	return maxi(n, 0)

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
