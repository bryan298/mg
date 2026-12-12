extends Node3D
## La partida: arma el mundo en orden y avisa cuando está listo.
## Una partida nueva sale de la semilla; una cargada (Game.pending_load, la deja SaveFlow)
## se arma con la semilla guardada y, ya armado todo, cada sistema toma lo suyo. Es el único
## camino de carga. (El menú y la cinemática del inicio llegan en sus módulos.)

@export var world_seed: int = 0   ## 0 = al azar

var terrain_view: TerrainView = null
var water: Water = null
var atmosphere: Atmosphere = null
var weather: Weather = null
var weather_fx: WeatherFx = null
var camera_rig: RtsCamera = null
var vegetation: VegetationView = null
var landmarks: LandmarksView = null
var grass: GrassView = null
var nav: NavBuilder = null
var partidas: SaveFlow = null
var people: People = null
var people_sim: PeopleSim = null
var people_view: PeopleView = null
var health_bars: HealthBars = null
var camp_view: CampView = null
var villager_card: VillagerCard = null
var harvest: Harvest = null
var harvest_tool: HarvestTool = null
var felling: FellingView = null
var professions: ProfessionsWindow = null
var villager_card_faces: Portraits = null
var top_bar: TopBar = null
var graphics: GraphicsSettings = null
var cold_fx: ColdFx = null
var notices: Notices = null
var sites: Sites = null
var fields: Fields = null          ## los campos de cultivo (la siembra)
var fields_view: FieldsView = null  ## y su dibujo (la siembra, parte 3)
var field_card: FieldCard = null    ## el panel de un campo (clic sobre él)
var field_tool: FieldTool = null    ## trazar un campo (C, o desde el panel de la granja)
var roads: Roads = null            ## los caminos (13a): trazados con la R, los apisonan los peones
var roads_view: RoadsView = null   ## y su dibujo
var road_tool: RoadTool = null     ## trazar un camino (R, o el botón de la barra)
var road_card: RoadCard = null     ## la ficha de un camino (clic sobre él)
var _seed_warned := {}              ## "cultivo|estación" ya avisados por falta de semilla
var _ox_warned := {}                ## corral → true: ya se avisó que un buey no tiene guía (10·3c)
var _zone_warned := {}              ## obra → true: ya se avisó que su zona se agotó (se borra al moverla o si vuelve a haber)
var sites_view: SitesView = null
var barrows_view: BarrowsView = null  ## las carretillas estacionadas (10·2)
var build_tool: BuildTool = null
var site_card: SiteCard = null
var toolbar: Toolbar = null
var _site_done := {}               ## obras terminadas a las que ya se les pusieron pilas y cerca
var _restoring := false            ## cargando una partida: lo que ya estaba no se anuncia
var _site_cleared := {}            ## obras a las que ya se les sacó el pasto de adentro
var stocks: Stocks = null
var arrivals: Arrivals = null        ## los que llegan por mar (11.5·2): lo que se guarda
var arrivals_run: ArrivalsRun = null ## y lo que pasa en el juego (el aviso, el bote, la familia)
var families_run: FamiliesRun = null ## las parejas y los hijos (11.5·3)
var cradles_view: CradlesView = null ## las cunas a la puerta de las casas con un bebé (11.5·3)
var oxen: Oxen = null                ## los bueyes (10·3): lo que se guarda
var oxen_run: OxenRun = null         ## la estaca, la mudanza al corral y el paso
var oxen_view: OxenView = null       ## y su dibujo
var pens_view: PensView = null       ## las gallinas y las cabras de los corrales (7-dic)
var veins_view: VeinsView = null     ## las vetas de hierro (7-dic)
var wildlife: Wildlife = null            ## la fauna (12a): los lugares, la población y cada animal
var wildlife_run: WildlifeRun = null
var wildlife_view: WildlifeView = null
var deaths: Deaths = null            ## los muertos (11.5·4): lo que se guarda
var ledger: Ledger = null            ## el libro de cuentas (8-dic, 5.56): un registro por día; lo lee la ventana de cuentas
var output: SiteOutput = null        ## cuánto produjo cada puesto, esta estación y la anterior (10-dic; sección "produccion")
var ledger_window: LedgerWindow = null
var bodies_view: BodiesView = null   ## los cuerpos sin enterrar
var cemetery_view: CemeteryView = null   ## los cementerios, armados por tramos (11.5·4b)
var walls_view: WallsView = null         ## la empalizada y el portón (7-dic)
var wall_tool: WallTool = null           ## trazar la empalizada y poner portones (7-dic)
var market_tool: MarketTool = null       ## trazar el mercado (7-dic)
var markets_view: MarketsView = null     ## los mercados por área (7-dic)
var grave_tip: GraveTip = null   ## lo que dice la lápida de la tumba bajo el mouse (11.5·4c)
var mourning_view: MourningView = null   ## la casa de luto (11.5·4d)
var _nav_baked := false            ## se horneó; falta que el mapa tenga la malla (ver _process)
var build_ms: Dictionary = {}

## "semilla=N" en los argumentos (después de "--"): reproduce una isla.
static func seed_from_args() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("semilla="): return int(a.get_slice("=", 1))
	return 0

func _ready() -> void:
	var pending := Game.take_pending_load()
	_from_save = not pending.is_empty()
	Game.reset()
	Game.world = self
	if pending.is_empty():
		Game.seed = world_seed if world_seed != 0 else seed_from_args()
		if Game.next_seed > 0: Game.seed = Game.next_seed   # la que eligió el jugador en la portada (8-dic)
		Game.next_seed = 0
		if Game.seed == 0: Game.seed = randi() % 1_000_000 + 1
		Clock.reset()
	else:
		Game.seed = SaveGame.seed_of(pending.data)
	# Guardar y cargar: cada sistema con estado se anota acá al armarse (ver SaveFlow)
	partidas = SaveFlow.new()
	partidas.name = "Partidas"
	add_child(partidas)
	partidas.add("reloj", Clock)
	var t0 := Time.get_ticks_msec()
	var t := IslandGenerator.generate(Game.seed)
	Game.terrain = t
	if SoilView.view == SoilView.WELL: SoilView.view = SoilView.NONE   # cargada con el pozo en la mano (el revisor, 10c)
	SoilView.publish(t)   # las capas del suelo, para pintarlas sobre el terreno (F8)
	build_ms["isla"] = Time.get_ticks_msec() - t0

	t.layers["forest"] = VegetationPlanner.forest_layer(t, Game.seed)
	var hitos := LandmarkPlanner.plan(t, Game.seed)
	# El campamento del arranque (paso 8.1): carpas, pilas de lo salvado y el pozo viejo. Sus
	# lugares quedan sin vegetación y la gente los rodea, como a los hitos.
	var camp := CampPlanner.plan(t, Game.seed)
	Game.camp = camp
	hitos["clear"] = hitos["clear"] + camp.clear
	VegetationPlanner.clear_forest_layer(t, hitos["clear"])
	for i in hitos["circulos"].size(): t.landmarks["circulo_%d" % i] = hitos["circulos"][i]
	if hitos.has("naufragio"): t.landmarks["naufragio"] = (hitos["naufragio"] as Transform3D).origin
	build_ms["capas"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	terrain_view = TerrainView.new()
	terrain_view.name = "Terreno"
	add_child(terrain_view)
	terrain_view.build(t, Game.seed)
	build_ms["terreno"] = Time.get_ticks_msec() - t0

	t0 = Time.get_ticks_msec()
	water = Water.new()
	water.name = "Agua"
	add_child(water)
	water.build(t)
	var lakes := LakeView.new()   # el agua de los lagos de agua dulce
	lakes.name = "Lagos"
	add_child(lakes)
	lakes.build(t)
	weather = Weather.new()   # el clima (Game.weather); corre antes que el cielo y los efectos
	weather.name = "Clima"
	add_child(weather)
	weather.setup(Game.seed)
	partidas.add("clima", weather.state)
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosfera"
	add_child(atmosphere)
	atmosphere.build()
	atmosphere.weather = weather.state
	atmosphere.terrain_material = terrain_view.material
	atmosphere.water_material = water.material
	atmosphere.lake_material = lakes.material
	build_ms["agua_cielo"] = Time.get_ticks_msec() - t0

	t0 = Time.get_ticks_msec()
	# Con las matas de pasto en manchones (referencia pradera_viento.jpg)
	# La versión del reparto: la de la partida guardada (sin el dato, la 1: de antes de los pedreros); si no, la de ahora
	var veg_version: int = VegetationPlanner.VERSION if pending.is_empty() else SaveGame.whole(pending.data.get("mundo", {}), "vegetacion", 1)
	var plan := VegetationPlanner.plan(t, Game.seed, true, hitos["clear"], veg_version)
	for k in hitos["veg"]:   # menhires y piedras de los círculos: se dibujan con la vegetación
		plan[k] = plan.get(k, []) + hitos["veg"][k]
	build_ms["reparto_vegetacion"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	vegetation = VegetationView.new()
	vegetation.name = "Vegetacion"
	add_child(vegetation)
	vegetation.build(plan)
	grass = GrassView.new()
	grass.name = "Pasto"
	add_child(grass)
	grass.build(plan.get("grass", {}), terrain_view.material.get_shader_parameter("noise_tex"))
	atmosphere.grass_material = grass.material
	# Lo que se puede cosechar (paso 9.1): sale del reparto; lo talado se esconde y se guarda
	harvest = Harvest.new()
	var rock_shapes := vegetation.footprints(plan)   # la forma de cada roca: dónde se para el que pica y por dónde se camina
	harvest.build(plan, rock_shapes)
	# Las mantas (8-dic): ninguna encima de un árbol o una roca. El claro de cada carpa vieja sigue siendo el de siempre:
	# agrandarlo saca árboles del reparto y corre los ids de lo talado y lo marcado en las partidas guardadas.
	camp["mantas"] = CampPlanner.off_nodes(camp.get("mantas", []), harvest.nodes.map(func(n): return n.pos))
	var t_fish := Time.get_ticks_msec()
	harvest.add_fishing(ShorePlanner.fishing_spots(t))   # los lugares de pesca (11b): al final, para no correr los ids guardados
	print("[Mundo] pesca: %d lugares en la orilla en %d ms" % [harvest.nodes.filter(func(n): return n.tipo == "pesca").size(), Time.get_ticks_msec() - t_fish])
	Game.harvest = harvest
	harvest.changed.connect(func(id: int):
		var hn: Dictionary = harvest.nodes[id]
		if harvest.sprouts.has(id):   # un retoño (replantar): chiquito, del tamaño de su edad
			vegetation.hide_instance(hn.kind, hn.idx)
			vegetation.show_scaled(hn.kind, hn.idx, Harvest.sapling_scale(int(harvest.sprouts[id]), Clock.day), hn.pos)
		elif harvest.gone.has(id): vegetation.hide_instance(hn.kind, hn.idx))
	harvest.regrown.connect(func(id: int):   # el retoño que creció: entero otra vez
		vegetation.show_scaled(harvest.nodes[id].kind, harvest.nodes[id].idx, 1.0, harvest.nodes[id].pos))
	Clock.day_changed.connect(func(d: int):   # los retoños crecen: los que llegaron vuelven a ser árboles, los demás se agrandan
		var built := {"roads": roads, "fields": fields, "sites": sites}   # el que quedó debajo de una obra, un camino o un campo se arranca
		for sid in harvest.sprouts.keys():
			if not Decider.replant_free(harvest.nodes[sid].pos, built): harvest.uproot(sid)
		harvest.grow(d)
		for sid in harvest.sprouts:
			var sn: Dictionary = harvest.nodes[sid]
			vegetation.show_scaled(sn.kind, sn.idx, Harvest.sapling_scale(int(harvest.sprouts[sid]), d), sn.pos))
	partidas.add("cosecha", harvest)
	landmarks = LandmarksView.new()
	landmarks.name = "Hitos"
	add_child(landmarks)
	landmarks.build(hitos)
	# Las obras (paso 9.2): se guardan ANTES que las provisiones, así al cargar ya existen las pilas
	# de los depósitos terminados cuando se leen sus cantidades
	sites = Sites.new()
	Game.sites = sites
	sites.now_days = func() -> float: return float(Clock.day) + Clock.hour / 24.0   # cuándo se termina cada obra (BuildingAge)
	# Las vetas de hierro (7-dic, Deposits): salen de la semilla, junto a las rocas y lejos del campamento. Una partida
	# guardada trae lo que le queda a cada una (Sites.load_state); una vieja, sin eso, las tiene enteras
	var mine_fits := func(q: Vector3) -> bool:   # al lado entra una mina: sin agua ni mucha pendiente (la regla de BuildTool.check)
		var r: float = float(Sites.BUILDINGS.mina_hierro.radio)
		var first: float = r + VeinsView.RADIUS + 0.5   # la veta es un obstáculo: más cerca, BuildTool no deja (el revisor, 7-dic)
		for ring in [first, first + 2.0, first + 4.0, first + 6.0]:   # y hasta ~12 m: la mina va a menos de Deposits.radius("hierro")
			for k in 12:
				var c: Vector3 = q + Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0)) * ring
				var fits := true
				for j in 9:
					var a := TAU * j / 8.0
					var e: Vector3 = c + (Vector3(cos(a), 0.0, sin(a)) * r if j < 8 else Vector3.ZERO)
					if t.is_water(e.x, e.z) or t.layer_at("lake", e.x, e.z) > 0.2 or t.slope_deg(e.x, e.z) > BuildTool.MAX_SLOPE: fits = false
				if fits: return true
		return false
	for v in Deposits.plan_veins(harvest.nodes.filter(func(n): return n.tipo == "roca").map(func(n): return n.pos), t.spawn, Game.seed, Deposits.VEINS, mine_fits):
		sites.deposits.add("hierro", Vector3((v[0] as Vector3).x, t.ground_height((v[0] as Vector3).x, (v[0] as Vector3).z), (v[0] as Vector3).z), int(v[1]))
	print("[Mundo] vetas de hierro: %d" % sites.deposits.list.size())
	partidas.add("obras", sites)
	stocks = Stocks.new()   # lo que hay para comer: se guarda en "provisiones"
	stocks.setup(camp.pilas)
	stocks.coming_of = sites.store_coming   # el tope del almacén y el granero cuenta lo que ya traen (5.36)
	stocks.drop_skip = func(owner: int) -> bool: return sites.get_site(owner).has("mercado_de")   # las pilas de un puesto las llena su mercader (5.51, el revisor)
	stocks.drop_refuse = func(owner: int, kind: String) -> bool:   # lo apagado en un almacén, granero o depósito (la tanda de almacenes)
		var o := sites.get_site(owner)
		return Storage.is_store(o) and not Storage.accepts(o, kind)
	Game.stocks = stocks
	partidas.add("provisiones", stocks)
	output = SiteOutput.new()   # cuánto produjo cada puesto, esta estación y la anterior (10-dic): lo que llega a su pila propia
	partidas.add("produccion", output)
	stocks.on_stored = func(pile: int, kind: String, n: int) -> void:
		if output and not _restoring and pile >= 0 and pile < stocks.piles.size(): output.stored(stocks.piles[pile], sites, kind, n, Clock.day)
	sites.removed.connect(func(id: int): output.forget(id))
	sites.demolished.connect(func(ds: Dictionary): output.forget(int(ds.get("id", -1))))
	# Los campos de cultivo (la siembra, docs/SIEMBRA.md): se guardan en "campos" con el suelo cultivado
	fields = Fields.new()
	partidas.add("campos", fields)
	# Los caminos (13a): se guardan en "caminos"; una partida de antes los carga vacíos
	roads = Roads.new()
	partidas.add("caminos", roads)
	roads.finished.connect(func(id: int):
		var r := roads.get_road(id)
		if not r.is_empty() and not _restoring: Events.say("Camino terminado: %d m de %s." % [int(round(Roads.length_of(r.puntos))), Roads.title_of(r).to_lower()], "info"))
	roads.returned.connect(func(n: int, at: Vector3):   # la piedra de un camino quitado, de una mejora cancelada o de un tramo partido vuelve a la pila o a loose (13c; fase 7 de Gemini)
		if stocks and n > 0: stocks.deposit_or_loose("piedra", n, at))
	fields.lost.connect(func(_id: int, crop: String):
		if not _restoring: Events.say("El invierno heló %s que no se cosecharon." % String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop)), "warning"))
	Clock.hour_changed.connect(func(_h: int): _check_zones())   # la zona agotada (paso 11), de hora en hora
	Clock.hour_changed.connect(func(_h: int): _check_oxen())   # el buey sin guía (10·3c), de hora en hora
	Clock.hour_changed.connect(func(_h: int): _check_stores())   # el almacén o el granero lleno o sin su gente (5.35), de hora en hora
	Clock.hour_changed.connect(func(_h: int): _check_full_jobs())   # un puesto con su pila llena (9-dic, el tope por puesto)
	Clock.hour_changed.connect(func(_h: int): update_status())   # el cartel de estado sobre cada edificio con un problema (10-dic)
	Events.world_ready.connect(func(): update_status())
	Clock.hour_changed.connect(func(_h: int): _check_waiting())   # los que esperan casa en la carpa (7-dic), de hora en hora
	Clock.hour_changed.connect(func(_h: int): _deliver_gear())   # los arcos del naufragio a la primera cabaña del cazador (7-dic)
	Clock.hour_changed.connect(func(_h: int): _update_reserve())   # la reserva de grano (FoodReserve, 10-dic): el comedero cambia lo que falta
	Events.world_ready.connect(func(): _update_reserve())
	sites.changed.connect(func(_id: int): _update_reserve())   # un molino, una panadería o un corral que se termina o se demuele (el revisor)
	Clock.day_changed.connect(func(_d: int): _rebalance_markets())   # el mercado por área (5.51): los puestos sin nada cambian de rubro
	Clock.day_changed.connect(func(_d: int): _finish_torn_down())   # una desarmada que no tenía dónde dejar lo suyo (8-dic): se vuelve a probar cada día
	Clock.day_changed.connect(func(d: int):   # el libro de cuentas: el día que terminó (no con la portada: el reloj quieto)
		if ledger and people and title_screen == null:
			ledger.record(d - 1, people.all(), deaths.dead if deaths else [], stocks, sites, roads)
			if ledger_window and ledger_window.open: ledger_window.refresh.call_deferred())
	Events.world_ready.connect(func():   # la foto de partida: lo de antes no cuenta como nacido ni hecho hoy (una partida vieja, sin cuentas, también)
		if ledger and not ledger.started() and people: ledger.start(people.all(), stocks, sites, deaths.dead if deaths else [], roads))
	Clock.hour_changed.connect(func(_h: int): _count_idle_stalls())
	Clock.day_changed.connect(func(_d: int):   # avisa cuando la comida se está por acabar
		var w := stocks.warning(people.count() if people else 0, sites.stored_food() if sites else 0)   # con lo de las despensas (10a)
		if w != "": Events.say(w, "warning")
		else:   # lo guardado es de cada casa: los que duermen en las carpas comen solo de las pilas (el revisor)
			var campers := 0
			if people:
				for p in people.all():
					if p.home < 0 or not Sites.is_home(sites.get_site(p.home)): campers += 1
			var cw := Stocks.camp_warning(stocks.days_left(campers), campers, sites.stored_food())
			if cw != "": Events.say(cw, "warning")
		var ww := Farming.winter_warning(fields.fields, Clock.day) if fields else ""   # lo que el invierno va a helar (la siembra)
		if ww != "" and not _restoring: Events.say(ww, "warning")
		if sites and not _restoring and Clock.day % 2 == 0:   # el otoño sin leña para el invierno (paso 11), día por medio
			var fw := Sites.winter_firewood_warning(sites.firewood_total(stocks), sites.homes_count(), GameClock.season_of(Clock.day),
				sites.firewood_advice_now(harvest, Clock.day, people_sim.now_hours() if people_sim else 0.0))
			if fw != "": Events.say(fw, "warning")
		if fields and not _restoring:   # la semilla que no alcanza para lo que toca sembrar (una vez por cultivo y estación)
			for e in Farming.seed_shortage(fields.fields, stocks.seeds, GameClock.season_of(Clock.day)):
				var wkey := "%s|%d" % [e[0], (Clock.day - 1) / GameClock.DAYS_PER_SEASON]
				if _seed_warned.has(wkey): continue
				_seed_warned[wkey] = true
				Events.say("Falta semilla de %s para sembrar: hay %d de %d. Se aparta una parte de cada cosecha." % [String(PeopleBalance.CROPS[e[0]].nombre), int(floor(float(e[1]))), int(ceil(float(e[2])))], "warning")
		var news := stocks.take_rot_news()   # y lo que se pudrió el día que pasó (11c)
		var r := Stocks.rot_words(news)
		var lost := 0
		for k in news: lost += int(news[k])
		if r != "" and not _restoring: Events.say(r, "warning" if lost >= 4 else "info"))
	Clock.day_changed.connect(func(_d: int):   # lo que se arruinó a la intemperie el día que pasó (10-dic): una vez por pila y por día; el almacén solo se promete si lo guarda
		for e in stocks.take_wet_news():
			var shelter := Stocks.wet_shelter(String(e[0]))   # sin prometer un granero para las hierbas (H16-10)
			if not _restoring: Events.say(Stocks.wet_words(String(e[0]), int(e[1]), shelter), "warning"))
	camp_view = CampView.new()
	camp_view.name = "Campamento"
	add_child(camp_view)
	camp_view.build(camp, stocks)
	sites_view = SitesView.new()
	sites_view.name = "Obras"
	add_child(sites_view)
	sites_view.harvest = harvest   # el muelle del pescador (11b): antes de cargar, así lo arma con las obras de la partida
	sites_view.terrain = t
	sites_view.setup(sites)
	sites.changed.connect(_on_site_changed)
	sites.upgraded.connect(func(id: int, lvl: int):   # la casa que crece (5.23): más camas, se acomodan; el ayuntamiento (8-dic): lo que desbloquea
		if Storage.can_grow(sites.get_site(id)):   # el granero o el almacén grande (la tanda de almacenes): sus pilas, con el tope nuevo
			stocks.set_owner_cap(id, Storage.cap_of(sites.get_site(id)))
			if not _restoring: Events.say("El %s terminó su mejora: ahora guarda hasta %d." % [String(Sites.BUILDINGS[String(sites.get_site(id).tipo)].nombre), Storage.cap_of(sites.get_site(id))], "success")
			return
		if String(sites.get_site(id).get("tipo", "")) == TownHall.TIPO:
			if not _restoring: Events.say(TownHall.upgraded_text(lvl), "success")
			if toolbar: toolbar._refresh_locks()
			return
		if people_sim: people_sim.rehouse()
		if not _restoring: Events.say("La casa terminó su mejora: ahora es %s, con %d camas." % [HouseLevels.title(lvl).to_lower(), HouseLevels.beds(lvl)], "info"))
	barrows_view = BarrowsView.new()   # las carretillas del depósito y el granero, estacionadas (10·2)
	barrows_view.name = "Carretillas"
	add_child(barrows_view)
	barrows_view.setup(sites, t)
	# Los campos dibujados (la siembra, parte 3): el suelo, las matas y lo que les hace el clima
	fields_view = FieldsView.new()
	fields_view.name = "Campos"
	add_child(fields_view)
	fields_view.setup(fields, t, grass, func() -> float: return float(Clock.day) + Clock.hour / 24.0)
	var marks := GroundMarks.new()   # las marcas del suelo (12-dic): la aldea, la tierra pisada y la orilla de los campos
	marks.name = "MarcasDelSuelo"
	marks.sites = sites
	marks.fields = fields
	marks.roads = roads
	add_child(marks)
	marks.setup(t.world_size())
	roads_view = RoadsView.new()   # los caminos dibujados (13a): la cinta, las estacas y el pasto que se saca
	roads_view.name = "Caminos"
	add_child(roads_view)
	roads_view.vegetation = vegetation   # lo que viste los caminos (10-dic): las matas de la orilla, sin pisar obras ni campos
	roads_view.sites = sites
	roads_view.fields = fields
	roads_view.night_now = func() -> float: return atmosphere.night_amount if atmosphere else 0.0
	roads_view.setup(roads, t, grass)
	build_ms["vegetacion"] = Time.get_ticks_msec() - t0
	print("[Mundo] vegetación: %d objetos en %d nodos, %d matas de pasto" % [vegetation.instance_count, vegetation.node_count, grass.instance_count])

	camera_rig = RtsCamera.new()
	camera_rig.name = "CamaraRTS"
	camera_rig.terrain = t
	camera_rig.atmosphere = atmosphere
	add_child(camera_rig)
	partidas.add("camara", camera_rig)
	# La gente (docs/ALDEANOS.md): datos en People, un bucle en PeopleSim, el dibujo en PeopleView
	people = People.new()
	Game.people = people
	if pending.is_empty(): people.create_survivors(Game.seed, t.spawn, t, Clock.day)
	partidas.add("gente", people)
	arrivals = Arrivals.new()   # los que llegan por mar (11.5·2): lo que viene y los botes en la arena
	partidas.add("llegadas", arrivals)
	oxen = Oxen.new()   # los bueyes (10·3): los del naufragio, la estaca y quién vive en qué corral
	partidas.add("bueyes", oxen)
	deaths = Deaths.new()   # los muertos (11.5·4): el cuerpo donde murió y lo que va a decir su lápida
	partidas.add("muertos", deaths)
	sites.unlock_all = GraphicsSettings.under_probe()   # las sondas arman edificios sin ayuntamiento (8-dic, TownHall): todo desbloqueado; la del ayuntamiento lo apaga
	sites.town_people = func() -> Array: return people.all() if people else []   # lo que pide la casa comunal (2 chozas con gente)
	ledger = Ledger.new()   # el libro de cuentas (8-dic, 5.56): al cambiar de día anota el que terminó
	partidas.add("cuentas", ledger)
	wildlife = Wildlife.new()   # la fauna (12a): los manchones de ciervos y quién vive en cada uno
	partidas.add("fauna", wildlife)
	weather_fx = WeatherFx.new()   # lluvia, nevada, hojas, rayos y líneas de viento
	weather_fx.name = "EfectosDelClima"
	add_child(weather_fx)
	weather_fx.setup(weather.state, atmosphere, camera_rig, t, VegetationView.deciduous_crowns(plan))
	var panel := DebugPanel.new()   # F8: el panel de pruebas (día, hora, clima)
	panel.name = "PanelDePruebas"
	add_child(panel)
	panel.setup(weather, t, camera_rig, partidas)
	camera_rig.focus(t.spawn, 55.0)
	partidas.set_world(SaveGame.world_info(Game.seed, t, plan, veg_version))
	if not pending.is_empty():
		_restoring = true
		var r := partidas.restore(pending)
		_restoring = false
		if ledger: ledger.rebase_works(stocks, sites, roads)   # un libro de antes de contar las obras (revisión de la fase 8)
		_finish_torn_down.call_deferred()   # una guardada justo al terminar de desarmar una obra (8-dic)
		_ox_warned.clear()   # los ids de corral se repiten entre partidas: lo avisado en otra no vale acá (el revisor)
		weather.publish()
		for w in r.warnings:
			push_warning(w)
			Events.say(w, "warning")
		print("[Partidas] cargada '%s' · %s%s" % [pending.slot, SaveGame.summary(pending.data),
			"" if r.missing.is_empty() else " · sin datos de: " + ", ".join(r.missing)])
		Events.game_loaded.emit(pending.slot)
	var clearings := Clearings.new()   # lo talado vuelve a ser pradera (12-dic): después de cargar, con lo talado de la partida
	clearings.name = "LoTalado"
	clearings.now_days = sites.now_days
	clearings.sites = sites
	add_child(clearings)
	clearings.setup(harvest, t.world_size(), t, Game.seed, grass, fields)
	people_sim = PeopleSim.new()
	people_sim.name = "Gente"
	add_child(people_sim)
	people_sim.setup(people, t, get_world_3d().navigation_map, t.spawn)
	people_sim.camera = camera_rig.camera
	people_sim.stocks = stocks
	people_sim.water = water_sources(camp)
	people_sim.tents = camp.carpas.map(func(c): return c.puerta)
	people_sim.mantas = camp.get("mantas", [])   # 8-dic: cada uno la suya
	people_sim.harvest = harvest
	people_sim.sites = sites
	people_sim.fields = fields
	people_sim.roads = roads
	people_sim.oxen = oxen   # quién lleva a cada buey (10·3b)
	people_sim.deaths = deaths
	people_sim.restore_burials()   # una partida cargada a mitad de un entierro (11.5·4c)
	people_sim.restore_mantas()   # de quién es cada manta no se guarda: sale de los planes (revisión de Gemini, 8-dic)
	sites.restore_hauls(people, stocks)   # lo que venía en camino a las obras, también (fase 4 de Gemini, 8-dic)
	people_sim.restore_works()   # y talar, plantar, rastrillar y los caminos (fase 14 de Gemini)
	people_sim.weather_state = weather.state   # el frío de verdad (paso 8.2)
	sites.changed.connect(func(id: int):
		var s := sites.get_site(id)
		var sig := Jobs.site_sig(s)
		if sig != String(_job_sigs.get(id, "__none__")):
			var had := _job_sigs.has(id)   # antes de borrarla (revisión de la fase 10: preguntaba después y siempre daba false)
			if sig == "": _job_sigs.erase(id)
			else: _job_sigs[id] = sig
			if sig != "" or had: people_sim.jobs_dirty = true)
	sites.removed.connect(func(id: int):
		_job_sigs.erase(id)
		people_sim.jobs_dirty = true
		_cover_fishing())   # una obra cancelada destapa los lugares de pesca que tapaba
	sites.demolish_ready.connect(func(id: int): demolish_site.call_deferred(id))   # al terminar de desarmarla (8-dic): después del paso de quien la desarmó
	people_sim.jobs_changed.connect(_on_jobs_changed)
	people_sim.homes_changed.connect(func(ch: Array):   # quién se mudó y adónde (10c)
		if _restoring: return
		for line in Homes.news(ch, people, sites, people_sim.camp, people_sim.tents): Events.say(line, "info"))
	people_view = PeopleView.new()
	people_view.name = "GenteDibujo"
	add_child(people_view)
	people_view.setup(people, people_sim, t)
	arrivals_run = ArrivalsRun.new()   # el aviso de la mañana, el bote y la familia que camina hasta la aldea
	arrivals_run.name = "Llegadas"
	add_child(arrivals_run)
	arrivals_run.setup(arrivals, people, people_sim, sites, stocks, t)
	families_run = FamiliesRun.new()   # cada mañana: la pareja que se junta y los hijos que nacen (11.5·3)
	families_run.name = "Familias"
	add_child(families_run)
	families_run.setup(people, people_sim, sites, stocks, t)
	cradles_view = CradlesView.new()
	cradles_view.name = "Cunas"
	add_child(cradles_view)
	cradles_view.setup(people, sites, t)
	oxen_run = OxenRun.new()   # los bueyes del naufragio en su estaca, y al corral cuando se termina (10·3)
	oxen_run.name = "Bueyes"
	add_child(oxen_run)
	oxen_run.setup(oxen, sites, t, people_sim, camp)
	oxen_view = OxenView.new()
	oxen_view.name = "BueyesDibujo"
	add_child(oxen_view)
	oxen_view.setup(oxen, oxen_run)
	pens_view = PensView.new()   # las gallinas y las cabras en sus corrales (7-dic, Livestock)
	pens_view.name = "Corrales"
	add_child(pens_view)
	pens_view.setup(sites, t)
	veins_view = VeinsView.new()   # las vetas de hierro (7-dic, Deposits): las rocas con herrumbre; agotadas, grises
	veins_view.name = "Vetas"
	add_child(veins_view)
	veins_view.setup(sites, t)
	var trees := WildlifePlanner.point_grid(harvest.nodes.filter(func(n): return n.tipo == "arbol").map(func(n): return n.pos))   # la guarida, en un hueco del bosque (no se tala nada)
	var rocks := WildlifePlanner.point_grid(harvest.nodes.filter(func(n): return n.tipo == "roca").map(func(n): return n.pos))   # el revolcadero, sin una roca encima (12c-2)
	var wild_places := WildlifePlanner.places(t, Game.seed, t.spawn, func(q: Vector3, r: float) -> bool: return WildlifePlanner.near_point(trees, q, r), func(q: Vector3, r: float) -> bool: return WildlifePlanner.near_point(rocks, q, r))
	if OS.get_environment("SALMAR_SIN_FAUNA") != "": wild_places = []   # para medir el año sin la fauna (la comparación A/B del 12)
	wildlife.setup(wild_places, Game.seed, Clock.day)   # partida nueva o vieja sin fauna: la población inicial
	wildlife_run = WildlifeRun.new()   # cómo anda la fauna: pastan, se alertan y huyen (12a)
	wildlife_run.name = "Fauna"
	add_child(wildlife_run)
	wildlife_run.setup(wildlife, t, people_sim)
	wildlife_run.barriers = sites.barrier_lines()   # los muros de la partida cargada (7-dic): los animales no los cruzan
	people_sim.set_wall_lines(sites.wall_lines())   # y la gente tampoco (por el portón sí)
	wildlife_run.camera = camera_rig.camera
	wildlife_view = WildlifeView.new()
	wildlife_view.name = "FaunaDibujo"
	add_child(wildlife_view)
	wildlife_view.setup(wildlife, wildlife_run, t)
	wildlife_view.camera = camera_rig.camera
	wildlife_view.people_view = people_view   # el ciervo al hombro del cazador (12b)
	wildlife_run.bit.connect(wildlife_view.on_bite)   # la mordida del lobo (12c)
	people_sim.wildlife = wildlife   # la caza (12b): las presas y sus cuerpos
	people_sim.wildlife_run = wildlife_run
	people_sim.restore_hunts()   # una partida cargada con un ciervo "al hombro" de alguien que ya no lo lleva
	sites_view.stocks = stocks
	stocks.changed.connect(func(i: int):   # la ropa del puesto de paños se ve según lo que tiene (5.51; el revisor: no se refrescaba)
		if i < 0 or i >= stocks.piles.size(): return
		var o := int(stocks.piles[i].get("obra", -1))
		if o >= 0 and String(sites.get_site(o).get("rubro", "")) == "panos": sites_view.refresh(o))
	for x in sites.sites:   # la partida cargada (fase 4 de Gemini, 8-dic): se dibujaron antes de tener las pilas y la conexión
		if String(x.get("rubro", "")) == "panos": sites_view.refresh(int(x.id))
	sites_view.pile_of = func(s: Dictionary, kind: String) -> int:   # el secadero del cazador (12b) y la huerta de la curandera (12d), según su pila
		var i := stocks.drop_pile(kind, s.pos)
		return int(stocks.piles[i].n) if i >= 0 else 0
	var arrows := ArrowsView.new()   # las flechas del cazador (12b)
	arrows.name = "Flechas"
	add_child(arrows)
	arrows.setup(people_sim)
	bodies_view = BodiesView.new()   # los cuerpos sin enterrar, en su mortaja (11.5·4a)
	bodies_view.name = "Cuerpos"
	add_child(bodies_view)
	bodies_view.setup(deaths, t)
	cemetery_view = CemeteryView.new()   # el cementerio trazado: el muro por tramos, la tranquera y las tumbas (11.5·4b)
	cemetery_view.name = "Cementerios"
	add_child(cemetery_view)
	cemetery_view.setup(sites, t, deaths)
	walls_view = WallsView.new()   # la empalizada y el portón (7-dic, Walls): módulos, postes y las hojas que se abren
	walls_view.name = "Empalizadas"
	add_child(walls_view)
	walls_view.setup(sites, t, people)
	markets_view = MarketsView.new()   # los mercados por área (7-dic): el piso, la cerca y los puestos
	markets_view.name = "Mercados"
	add_child(markets_view)
	markets_view.setup(sites, t)
	mourning_view = MourningView.new()   # la casa de luto: la cinta negra y la burbuja con la gota (11.5·4d)
	mourning_view.name = "Luto"
	add_child(mourning_view)
	mourning_view.setup(sites, people)
	felling = FellingView.new()   # el árbol que cae, la roca que se parte, piedritas y astillas
	felling.name = "LoQueSeCosecha"
	add_child(felling)
	felling.setup(harvest, vegetation, people, sites, t)
	felling.roads = roads   # el tocón no asoma en el medio de un camino (13a)
	people_view.hit.connect(felling.on_hit)
	cold_fx = ColdFx.new()   # el aliento que se ve con frío (paso 8.2)
	cold_fx.name = "Aliento"
	add_child(cold_fx)
	cold_fx.setup(people, people_view, people_sim)
	health_bars = HealthBars.new()   # la barrita de vida de los heridos (F3 cambia)
	health_bars.name = "BarrasDeVida"
	add_child(health_bars)
	health_bars.setup(people, t)
	panel.people_sim = people_sim
	road_card = RoadCard.new()   # la ficha de un camino (13a): va antes que el panel del campo, así recibe el clic que todos dejan pasar
	road_card.name = "FichaDeCamino"
	add_child(road_card)
	road_card.setup(roads, harvest)
	road_card.stocks = stocks   # la piedra libre para mejorar (13c)
	road_card.sites = sites
	field_card = FieldCard.new()   # el panel de un campo: va antes que el de la obra, así recibe el clic que la obra deja pasar
	field_card.name = "PanelDeCampo"
	add_child(field_card)
	field_card.setup(fields)
	field_card.people = people
	field_card.stocks = stocks
	field_card.ceiling_of = people_sim.soil_ceiling
	field_card.now_days = func() -> float: return float(Clock.day) + Clock.hour / 24.0
	site_card = SiteCard.new()   # el panel de una obra: va antes que la carta, así recibe el clic que la carta deja pasar
	site_card.name = "PanelDeObra"
	add_child(site_card)
	site_card.setup(sites, t, self)
	site_card.people = people
	site_card.harvest = harvest
	site_card.roads = roads
	site_card.wildlife = wildlife   # las manadas de la zona del cazador (12b)
	site_card.stocks = stocks
	site_card.output = output   # cuánto produjo esta estación y la anterior (10-dic)
	site_card.status_of = func(id: int) -> String: return String(sites_view.status_shown.get(id, "")) if sites_view else ""
	site_card.deaths = deaths   # las lápidas del cementerio (11.5·4c)
	site_card.oxen = oxen
	var faces := Portraits.new()   # las caras de la gente, para los paneles (paso 9.3)
	faces.name = "Retratos"
	add_child(faces)
	site_card.portraits = faces
	field_card.portraits = faces
	site_card.fields = fields
	site_card.air_now = func() -> float: return people_sim.air_c
	site_card.wet_now = func() -> float: return weather.state.wetness
	site_card.weather_now = func() -> Dictionary: return Climate.weather_of(weather.state)
	sites_view.air_now = func() -> float: return people_sim.air_c
	sites_view.night_now = func() -> float: return atmosphere.night_amount if atmosphere else 0.0
	sites_view.now_days = sites.now_days   # la edad de lo construido (BuildingAge)
	camp_view.air_now = func() -> float: return people_sim.air_c   # lo que se pudre en las pilas (11c)
	camp_view.wet_now = func() -> float: return weather.state.wetness
	camp_view.night_now = sites_view.night_now
	camp_view.used_mantas = people_sim.mantas_in_use   # las mantas tendidas (8-dic)
	sites.out_of_firewood.connect(_on_out_of_firewood)
	sites.limit_changed.connect(func(id: int, stopped: bool, have: float):   # las metas por edificio (10·1): solo al parar
		var sd := sites.get_site(id)
		if stopped and not sd.is_empty() and int(sd.get("cupo", 0)) > 0 and not _restoring: Events.say(Limits.stop_text(String(sd.tipo), have), "info"))   # sin nadie trabajando, nada paró (el revisor)
	villager_card_faces = faces
	site_card.cancelled.connect(_on_site_cancelled)
	var card := VillagerCard.new()   # la carta del aldeano: clic sobre alguien
	card.name = "CartaDelAldeano"
	add_child(card)
	card.setup(people, t, camera_rig)
	card.sites = sites
	card.portraits = villager_card_faces
	villager_card = card
	harvest_tool = HarvestTool.new()   # la herramienta Cosechar (H), como la de Farthest Frontier
	harvest_tool.name = "HerramientaCosechar"
	add_child(harvest_tool)
	harvest_tool.setup(harvest, t, self)
	build_tool = BuildTool.new()   # poner obras (B): el depósito
	build_tool.name = "HerramientaConstruir"
	add_child(build_tool)
	# Lo que no se pisa: lo del campamento, la plaza del medio, las ruinas y las vetas (fase 7 de Gemini: obras y campos tampoco sobre ruinas)
	var ruins: Array = hitos["obstacles"].map(func(o): return [o[0], float(o[1]), "las ruinas"])
	build_tool.setup(sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), self)   # ni sobre una veta de hierro ni ruinas
	build_tool.wildlife = wildlife   # las presas en la zona del cazador (12b)
	build_tool.fields = fields   # una obra no va encima de un campo (el revisor)
	grave_tip = GraveTip.new()   # el cartel de la tumba bajo el mouse (11.5·4c)
	grave_tip.name = "CartelDeTumba"
	add_child(grave_tip)
	grave_tip.setup(sites, deaths, build_tool)
	field_tool = FieldTool.new()   # trazar un campo (la siembra, parte 3)
	field_tool.name = "HerramientaCampo"
	add_child(field_tool)
	field_tool.setup(fields, sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), people_sim.soil_ceiling, self)
	site_card.field_tool = field_tool
	field_tool.roads = roads   # un campo no va encima de un camino (13a)
	build_tool.roads = roads   # ni una obra
	road_tool = RoadTool.new()   # trazar un camino (13a): la R, como Manor Lords
	road_tool.name = "HerramientaCamino"
	add_child(road_tool)
	road_tool.setup(roads, sites, harvest, fields, t, camp.obstacles + ruins + VeinsView.obstacles(sites.deposits), self)
	road_tool.rotating = [build_tool, field_tool]   # con una de esas prendida, la R gira lo que se pone
	wall_tool = WallTool.new()   # la empalizada y el portón (7-dic): desde el menú de construir
	wall_tool.name = "HerramientaMuro"
	add_child(wall_tool)
	wall_tool.setup(sites, harvest, fields, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), self)
	wall_tool.roads_ref = roads
	wall_tool.stocks = stocks
	wall_tool.water = people_sim.water
	wall_tool.refund.connect(_on_site_cancelled)   # lo de un tramo a medio hacer que cortó un portón, a las pilas
	build_tool.wall_tool = wall_tool
	market_tool = MarketTool.new()   # el mercado por área, como Manor Lords (7-dic): punto por punto, con los puestos que entran
	market_tool.name = "HerramientaMercado"
	add_child(market_tool)
	market_tool.setup(sites, harvest, fields, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]] + ruins + VeinsView.obstacles(sites.deposits), self)
	market_tool.roads = roads
	market_tool.wildlife = wildlife
	build_tool.market_tool = market_tool
	build_tool.others = [harvest_tool, field_tool, road_tool, wall_tool, market_tool]   # el mercado también (el revisor del 8-dic: quedaban dos prendidas)
	harvest_tool.others = [build_tool, field_tool, road_tool, wall_tool, market_tool]
	field_tool.others = [build_tool, harvest_tool, road_tool, wall_tool, market_tool]
	road_tool.others = [build_tool, harvest_tool, field_tool, wall_tool, market_tool]
	wall_tool.others = [build_tool, harvest_tool, field_tool, road_tool, market_tool]
	market_tool.others = [build_tool, harvest_tool, field_tool, road_tool, wall_tool]
	card.tools = [harvest_tool, build_tool, field_tool, road_tool, wall_tool, market_tool]
	toolbar = Toolbar.new()   # la barra de construir abajo al centro y los botones redondos de abajo a la derecha (hacha, caminos, oficios)
	toolbar.name = "BarraDeHerramientas"
	add_child(toolbar)
	top_bar = TopBar.new()   # la barra de arriba: fecha, clima y temperatura, lo que hay, la gente y la velocidad (paso 8.2)
	top_bar.name = "BarraDeArriba"
	add_child(top_bar)
	top_bar.setup(stocks, people, people_sim, weather.state)
	graphics = GraphicsSettings.new()   # calidad y tope de cuadros (que la placa no trabaje al 100 % de gusto)
	graphics.name = "AjustesGraficos"
	add_child(graphics)
	graphics.atmosphere = atmosphere
	graphics.camera_rig = camera_rig
	graphics.load_settings()
	graphics.apply()
	top_bar.settings = graphics
	notices = Notices.new()   # los avisos a la vista (antes solo en el panel F8)
	notices.name = "Avisos"
	add_child(notices)
	notices.go_to = go_to   # 10-dic: un clic en un aviso con lugar lleva la cámara ahí
	people_window = PeopleWindow.new()   # 10-dic: la lista de la gente (F2 o su botón de la barra)
	people_window.name = "VentanaGente"
	add_child(people_window)
	people_window.setup(people, sites)
	people_window.camera_rig = camera_rig
	people_window.on_pick = func(id: int):
		card.select(id)
		var who := people.get_person(id)
		if who: go_to(who.position)
	top_bar.on_people = people_window.toggle
	top_bar.on_history = notices.toggle_history
	site_card.go_to = go_to   # ◀ ▶ en la ficha de un edificio
	card.opened.connect(func(): notices.show_history(false))   # el historial no tapa la ficha que se abre
	site_card.opened.connect(func(): notices.show_history(false))
	professions = ProfessionsWindow.new()   # la ventana de oficios (P), paso 9.3
	professions.name = "VentanaOficios"
	add_child(professions)
	professions.oxen = oxen
	professions.setup(sites, people)
	top_bar.on_peons = professions.toggle   # la insignia de pocos peones abre los oficios (10-dic)
	ledger_window = LedgerWindow.new()   # la ventana de cuentas (8-dic, 5.56): el libro (su botón, Tab)
	ledger_window.name = "VentanaCuentas"
	add_child(ledger_window)
	ledger_window.ledger = ledger
	ledger_window.deaths = deaths
	toolbar.ledger_window = ledger_window
	toolbar.tools = [build_tool, harvest_tool, field_tool, road_tool, wall_tool, market_tool]   # tocar un medallón las suelta; prendida una, la hoja se cierra
	toolbar.setup(harvest_tool, build_tool, professions, road_tool)
	card.opened.connect(site_card.close)
	site_card.opened.connect(card.close)
	card.opened.connect(field_card.close)   # un panel a la vez: el del campo, el de la obra o la carta
	site_card.opened.connect(field_card.close)
	field_card.opened.connect(site_card.close)
	field_card.opened.connect(card.close)
	road_card.opened.connect(card.close)   # la ficha del camino (13a), también una a la vez
	road_card.opened.connect(site_card.close)
	road_card.opened.connect(field_card.close)
	card.opened.connect(road_card.close)
	site_card.opened.connect(road_card.close)
	field_card.opened.connect(road_card.close)
	print("[Mundo] semilla %d · %s · %d trozos, %d triángulos" % [Game.seed, str(build_ms), terrain_view.chunk_count, terrain_view.triangle_count])
	# La navegación se hornea en hilos aparte; el mundo está listo cuando termina.
	nav = NavBuilder.new()
	nav.footprints = rock_shapes
	nav.name = "Navegacion"
	add_child(nav)
	people_sim.nav = nav
	# El mundo está listo cuando el MAPA de navegación ya tiene la malla, no cuando terminó el
	# horneado: Godot arma el mapa y cada región en hilos aparte, y su primera iteración trae
	# las regiones vacías (un camino pedido ahí vuelve vacío). Lo mira _process.
	nav.baked.connect(func():
		print("[Mundo] navegación: %d teselas en %d ms · %d polígonos encimados fuera" % [nav.tiles, nav.bake_ms, nav.dropped])
		_nav_baked = true)
	# Lo talado de una partida cargada no se recorta; lo que se tale después se vuelve a hornear
	var felled: Array = harvest.gone.keys().map(func(id): return harvest.nodes[id].pos)
	var fences: Array = []
	for s in sites.sites:
		if s.estado == "lista": fences += Sites.fence_obstacles(s)
	nav.build(t, plan, hitos["obstacles"] + camp.obstacles + fences + VeinsView.obstacles(sites.deposits), felled)   # las vetas de hierro (7-dic): no se camina encima
	harvest.changed.connect(func(id: int):
		if harvest.gone.has(id): nav.remove_obstacles_at(harvest.nodes[id].pos))
	sites.wall_gone.connect(func(ob: Array):   # un portón cortó un tramo terminado (7-dic): su caja sale; las de los pedazos entran al terminar
		nav.remove_obstacle_entry(ob)
		_walls_changed())
	harvest.regrown.connect(func(id: int):   # el retoño que creció vuelve a tapar el paso (el radio de NavBuilder.obstacle_list)
		if not nav.has_obstacle_at(harvest.nodes[id].pos): nav.add_obstacle_entry([harvest.nodes[id].pos, 0.45]))
	_build_menus(card)

# ── La portada y el menú de pausa (8-dic, pedido del usuario; docs/referencias/inicio/inicio_1.jpg; ALDEANOS 5.53) ──
# La escena de arranque (src/main/inicio.gd) carga la última partida guardada (o ninguna) y pide la portada; las sondas
# abren esta escena directo y no la ven. Con la portada: el reloj quieto, sin autoguardado, sin la interfaz del juego,
# la cámara girando sobre la isla a la hora dorada (solo la luz). "Continuar" la saca y la partida de fondo sigue como
# estaba (la cámara, la hora y la velocidad de antes). Esc con nada abierto: la pausa.

var title_screen: TitleScreen = null
var pause_menu: PauseMenu = null
var people_window: PeopleWindow = null   ## la lista de la gente (10-dic)

## Lleva la cámara a un lugar (10-dic: los avisos, el historial, la lista de la gente y los ◀ ▶ de la ficha):
## deja de seguir a quien seguía y se para sobre el suelo de ahí, con el mismo acercamiento.
func go_to(at: Vector3) -> void:
	if camera_rig == null or not UIInfo.has_place(at): return
	camera_rig.stop_follow()
	var y: float = Game.terrain.ground_height(at.x, at.z) if Game.terrain else at.y
	camera_rig.focus(Vector3(at.x, y, at.z))
var _from_save := false              ## el mundo salió de una partida guardada (la portada puede "Continuar")
var _title_cam := {}
var _title_speed := 1.0
const START_SCENE := "res://src/main/inicio.tscn"
const TITLE_HOUR: float = 17.7       ## la hora dorada de la portada (la referencia)
const TITLE_ZOOM: float = 34.0       ## de cerca la cámara se acuesta: se ve el cielo y el mar detrás

func _build_menus(card: VillagerCard) -> void:
	pause_menu = PauseMenu.new()
	pause_menu.name = "Pausa"
	add_child(pause_menu)
	pause_menu.busy = func() -> bool:   # lo que se cierra solo con Esc (las fichas y las herramientas lo atienden ellas)
		return title_screen != null or site_card.selected >= 0 or card.selected >= 0 or field_card.selected >= 0 or road_card.selected >= 0 \
			or build_tool.active or harvest_tool.active or road_tool.active or field_tool.active or wall_tool.active or market_tool.active \
			or professions._panel.visible or (ledger_window != null and ledger_window.open) \
			or (people_window != null and people_window.open) or (notices != null and notices.history_open)
	pause_menu.close_light = func() -> bool:   # lo que no atiende Esc: el menú de construir y los ajustes los cierra la pausa (el revisor)
		if toolbar._menu.visible:
			toolbar.close_menu()
			return true
		if top_bar._settings_panel.visible:
			top_bar.show_settings(false)
			return true
		return false
	pause_menu.camera_rig = camera_rig
	pause_menu.on_save = _save_from_pause
	pause_menu.on_load = func(slot: String): partidas.load_from(slot)
	pause_menu.on_settings = func(): top_bar.show_settings(not top_bar._settings_panel.visible)
	pause_menu.on_title = func():   # por la escena de arranque: con la última partida guardada de fondo y Continuar (el revisor)
		get_tree().change_scene_to_file(START_SCENE)
	pause_menu.on_close = func(): top_bar.show_settings(false)
	if not Game.show_title: return
	Game.show_title = false   # una vez: la partida que sigue (nueva o cargada) arranca sin portada
	title_screen = TitleScreen.new()
	title_screen.name = "Portada"
	add_child(title_screen)
	title_screen.camera_rig = camera_rig
	title_screen.can_continue = _from_save
	title_screen.on_new_game = func(seed: int):
		Game.next_seed = seed
		get_tree().change_scene_to_file(SaveFlow.MAIN_SCENE)
	title_screen.on_load = func(slot: String): partidas.load_from(slot)
	title_screen.on_settings = func(): top_bar.show_settings(not top_bar._settings_panel.visible)
	title_screen.continued.connect(_leave_title)
	title_screen.refresh()
	_title_cam = camera_rig.save_state()
	_title_speed = Clock.speed   # tal cual: una partida guardada en pausa sigue en pausa (el revisor)
	Clock.set_speed(0.0)
	camera_rig.keys_locked = true
	partidas.autosave_enabled = false
	partidas.locked = true
	_set_hud(false)
	# La vista de la referencia (panel 1): baja, desde el mar hacia el naufragio en la playa y la isla, con cielo arriba
	var t := Game.terrain
	var wreck: Vector3 = t.landmarks.get("naufragio", t.spawn + Vector3(40, 0, 0))
	var d := wreck - t.spawn
	camera_rig.yaw = atan2(d.x, d.z) + 0.35   # desde el mar hacia la isla (detrás del barco no hay árboles que tapen), un poco de costado
	camera_rig.focus(wreck, TITLE_ZOOM)
	atmosphere.hour_override = TITLE_HOUR

## La interfaz del juego (la barra de arriba, los botones, los avisos), sin o con.
func _set_hud(on: bool) -> void:
	toolbar.visible = on
	top_bar.set_bar_visible(on)
	notices.visible = on

## "Continuar": la partida de fondo sigue como estaba.
func _leave_title() -> void:
	if title_screen == null: return
	title_screen.queue_free()
	title_screen = null
	top_bar.show_settings(false)
	atmosphere.hour_override = -1.0
	camera_rig.load_state(_title_cam)
	camera_rig.keys_locked = false
	partidas.autosave_enabled = true
	partidas.locked = false
	_set_hud(true)
	Clock.set_speed(_title_speed)

## Guardar desde la pausa: se cierra el menú y, con el cuadro siguiente ya sin él, se guarda (la foto chica de la fila
## sale de la aldea, no del menú).
func _save_from_pause(slot: String, name: String) -> void:
	pause_menu.close()
	await RenderingServer.frame_post_draw
	partidas.save_to(slot, name)

## El aviso de un mercado que abre (5.51): cuántos puestos de cada rubro.
func _market_text(ids: Array) -> String:
	var count := {}
	for i in ids:
		var r := String(sites.get_site(int(i)).get("rubro", ""))
		count[r] = int(count.get(r, 0)) + 1
	var parts: PackedStringArray = []
	for r in Marketplace.RUBROS: if count.has(r): parts.append("%d de %s" % [count[r], Marketplace.RUBRO_NAME[r]])
	return "Abrió el mercado: %d puestos (%s). Cada uno necesita su mercader." % [ids.size(), ", ".join(parts)]

## Una vez por día (5.51; Marketplace.rebalance, con lo que pasó en el día: el revisor, con una foto de medianoche no
## cambiaba nunca): el ocioso y vacío pasa al rubro que más falta; si a un rubro con de qué le faltan puestos, uno del
## que más sobra deja de traer y cambia al vaciarse. Al pasar a paños, sus pilas.
func _rebalance_markets() -> void:
	if sites == null or stocks == null: return
	var sup := Market.supply(stocks, sites)
	for m in sites.sites:
		if String(m.tipo) != "mercado" or not bool(m.get("abierto", false)): continue
		var stalls := sites.stalls_of_market(int(m.id))
		var info: Array = stalls.map(func(x): return {"id": int(x.id), "rubro": String(x.rubro), "stock": _stall_stock(x), "vacio": _stall_stock(x) <= 0, "ocioso": int(x.get("ocioso", 0)),
			"cambia_a": String(x.get("cambia_a", "")), "espera": Clock.day - int(x.get("cambia_dia", Clock.day)), "con_gente": Market.staffed(sites, x),
			"descansa": int(x.get("no_cambia_hasta", -1)) > Clock.day})
		for ch in Marketplace.rebalance(info, sup):
			var st := sites.get_site(int(ch[0]))
			var to := String(ch[1])
			var key := "rubro_abandonados" if to == Marketplace.GIVE_UP else ("rubro_pedidos" if to.begins_with("→") else "rubro_cambios")   # para el informe
			if people_sim: people_sim.stats[key] = int(people_sim.stats.get(key, 0)) + 1
			if to == Marketplace.GIVE_UP:   # no se vació a tiempo: vuelve a traer lo suyo, y unos días no lo vuelven a elegir
				st.erase("cambia_a")
				st.erase("cambia_dia")
				st["no_cambia_hasta"] = Clock.day + Marketplace.REST_DAYS
			elif to.begins_with("→"):
				st["cambia_a"] = to.substr(1)
				st["cambia_dia"] = Clock.day
			else:
				st["rubro"] = to
				st.erase("cambia_a")
				st.erase("cambia_dia")
				st["ocioso"] = 0
				if not Market.goods_of(st).has("agua"):   # el agua que le quedaba (no cuenta para "vacío": sale del pozo)
					st["agua"] = 0
					st.erase("agua_lago")
				_ensure_stall_piles(st)
			sites.changed.emit(int(st.id))
		for x in stalls: x["ocioso"] = 0   # el día que empieza

## Cada hora: los puestos del mercado que no tienen nada que traer ni repartir suman una hora de ocio (para el reacomodo).
func _count_idle_stalls() -> void:
	if sites == null or stocks == null: return
	for x in sites.sites:
		if not x.has("mercado_de") or not Market.is_stall(x): continue
		if clothes_coming(x, people, stocks) > 0: continue   # el de paños que va o vuelve con la ropa trabaja (fase 5 de Gemini, 8-dic)
		if Market.fill_job(x, sites, stocks, people_sim.water).is_empty() and Market.delivery_job(x, sites).is_empty(): x["ocioso"] = int(x.get("ocioso", 0)) + 1

## La ropa que el mercader del puesto de paños `st` le trae (puro con los datos): la que lleva en la mano, o la que va a
## agarrar, mientras su plan termine en dejarla en el puesto. El puesto no la registra en Sites (la reserva es de la
## pila de afuera): sin esto figuraba ocioso y vacío, y cambiaba de rubro con el mercader volviendo cargado.
static func clothes_coming(st: Dictionary, people: People, stocks: Stocks) -> int:
	if people == null or stocks == null or String(st.get("rubro", "")) != "panos": return 0
	var mine: Array = Market.clothes_piles(st, stocks, true).values()
	var n := 0
	for p in people.all():
		if p.job != int(st.id) or p.plan.is_empty(): continue
		var take := 0
		for j in range(maxi(p.step, 0), p.plan.size()):
			var step: Dictionary = p.plan[j]
			var k := String(step.get("k", ""))
			if k == "tomar":
				var i := SaveGame.whole(step, "pila", -1)
				if i >= 0 and i < stocks.piles.size() and not mine.has(i) and Marketplace.CLOTHES.has(String(stocks.piles[i].tipo)): take = maxi(SaveGame.whole(step, "n", 1), 1)
			elif k == "dejar":
				if step.has("pila") and not mine.has(SaveGame.whole(step, "pila", -1)): break
				if take > 0: n += take
				elif Marketplace.CLOTHES.has(p.carry): n += maxi(p.carry_n, 1)
				break
	return n

## Las pilas de ropa del puesto de paños (sin dibujar: la ropa la muestra el modelo), si no las tiene. El que deja de ser
## de paños las cierra (se vació para cambiar: no tienen nada; cerradas no reciben nada, y al cargar no se rearman); el que
## vuelve a serlo las reabre.
func _ensure_stall_piles(st: Dictionary) -> void:
	var mine := Market.clothes_piles(st, stocks, true)
	if String(st.get("rubro", "")) != "panos":
		for i in mine.values(): stocks.piles[i]["cerrada"] = true
		return
	if not mine.is_empty():
		for i in mine.values():
			stocks.piles[i].erase("cerrada")
			stocks.take_loose_into(i)   # la ropa que quedó sin pila mientras estaba cerrada (fase 5 de Gemini)
		return
	for e in Sites.yard_piles(st): stocks.add_pile(e[0], e[1], e[2], int(st.id), e[3], Market.CLOTHES_CAP)

## Lo que tiene un puesto, contando lo que ya le traen (el revisor: cambiaba de rubro con el mercader en camino y lo que
## traía quedaba en un puesto que no lo reparte). Sin el agua: sale del pozo y no se pierde nada si se tira (el asesor: el de
## verduras con agua sola no llegaba nunca a "vacío" y no podía cambiar).
func _stall_stock(st: Dictionary) -> int:
	var id := int(st.id)
	var n := Sites.pantry_total(st) + int(floor(Sites.fuel_bundles(st))) + sites.food_coming(id) + sites.firewood_coming(id)
	for i in Market.clothes_piles(st, stocks).values(): n += int(stocks.piles[i].n)
	return n + clothes_coming(st, people, stocks)

## La empalizada cambió (7-dic): las líneas que no cruzan los animales ni la gente, y mirar (cuando la malla esté al
## día) si alguien quedó encerrado.
var _walls_check := false
var _nav_world_dirty := false
var _nav_dirty_areas: Array = []   ## [[centro, radio], …] de obras no-muro recién recortadas o demolidas (fase 10 de Gemini)
var _job_sigs := {}                ## id → Jobs.site_sig(s): evita marcar jobs_dirty en ticks operativos
var _enclosed_key := ""
func _walls_changed() -> void:
	if wildlife_run: wildlife_run.barriers = sites.barrier_lines()
	if people_sim: people_sim.set_wall_lines(sites.wall_lines())
	_walls_check = true

## ¿Quedó alguien encerrado sin portón? (7-dic, pedido del usuario: "¿qué pasa si los encerramos sin puerta?") Se mira
## con la malla al día: el campamento tiene salida si llega a alguno de los puntos lejanos de alrededor; cada uno, si
## llega al campamento comparte su suerte, y si no, se mira él. Se avisa una vez por cada estado nuevo (y cuando se
## arregla). No se arregla solo: el portón lo pone el jugador.
func _check_enclosure() -> void:
	if people_sim == null or nav == null: return
	var lines := sites.wall_lines() if sites else []
	var alive := 0
	for p in people.all():
		if p.health > 0.0 and not p.in_cradle: alive += 1
	var camp: Vector3 = people_sim.camp
	var camp_out := true if lines.is_empty() else _has_exit(camp)
	var apart: Array = [] if lines.is_empty() else Walls.apart_from_camp(people.all(), camp, nav.find_path, lines)
	var trapped: Array = apart.filter(func(p): return not _has_exit(p.position)) if camp_out and not apart.is_empty() else []   # con el campamento cerrado, los de afuera son "los que quedaron afuera"
	var key := "%s|%s" % [str(camp_out), str(trapped.map(func(p): return p.id))]
	if not camp_out: key += "|" + str(apart.map(func(p): return p.id))
	if key == _enclosed_key: return
	var was_bad := _enclosed_key != "" and _enclosed_key != "true|[]"
	_enclosed_key = key
	var msg := Walls.enclosed_text(camp_out, alive - apart.size(), apart.map(func(p): return String(p.name).get_slice(" ", 0)), trapped.map(func(p): return String(p.name).get_slice(" ", 0)))
	if msg != "": Events.say(msg, "warning")
	elif was_bad: Events.say("Con el portón, ya se puede salir del cerco.", "info")

## ¿Desde `pos` se llega lejos? (a alguno de los puntos en tierra a 45 u 80 m de alrededor)
func _has_exit(pos: Vector3) -> bool:
	var t: TerrainData = Game.terrain
	for r in [45.0, 80.0]:
		for k in 12:
			var q: Vector3 = pos + Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0)) * float(r)
			if t.is_water(q.x, q.z) or t.layer_at("lake", q.x, q.z) > 0.2: continue
			q.y = t.ground_height(q.x, q.z)
			var path := nav.find_path(pos, q)
			if path.size() > 0 and Vector2(path[path.size() - 1].x - q.x, path[path.size() - 1].z - q.z).length() < 4.0: return true
	return false

var _status_ms := 0   ## el último recálculo del cartel de estado (tiempo real)
func _process(_delta: float) -> void:
	# El cartel de estado, cada segundo de tiempo real, también en pausa (el revisor: de hora en hora llegaba tarde: con la
	# pausa puesta se sumaba un pescador y "sin gente" seguía ahí)
	if Time.get_ticks_msec() - _status_ms >= 1000:
		_status_ms = Time.get_ticks_msec()
		update_status()
	if (_walls_check or _nav_world_dirty) and nav and nav.idle() and people_sim and people_sim.running:
		var check_walls := _walls_check
		var areas := _nav_dirty_areas.duplicate()
		_walls_check = false
		_nav_world_dirty = false
		_nav_dirty_areas.clear()
		_check_enclosure()   # también con una obra normal: una choza en el hueco de la empalizada encierra igual, y demolerla abre el paso (revisión de la fase 10); sin muros no pide caminos
		if check_walls:
			people_sim.world_changed()   # un muro nuevo puede cortar cualquier recorrido
		else:
			people_sim.world_changed(areas)   # una obra normal: solo recalcula los caminos que pasaban cerca (fase 10 de Gemini)
	if _nav_baked and nav_has_mesh_at(Game.terrain.spawn):
		_nav_baked = false
		people_sim.running = true   # la gente camina recién con la malla en el mapa
		Events.world_ready.emit()

## Una obra cambió: al aparecer, se saca el pasto de adentro; si quedó terminada (o se cargó
## terminada), sus pilas y su cerca, una vez.
func _on_site_changed(id: int) -> void:
	var s := sites.get_site(id)
	if s.is_empty(): return
	var cleared_key := "%.2f" % Sites.radius_of(s)   # el cementerio cambia de tamaño después de place() (place_cemetery)
	if String(_site_cleared.get(id, "")) != cleared_key:
		_site_cleared[id] = cleared_key
		if Walls.is_wall(String(s.tipo)):   # la empalizada (7-dic): el pasto, solo a lo largo
			for c in Sites.blockers_of(s, 0.5, ""): grass.clear_circle(Vector2(c[0].x, c[0].z), float(c[1]))
		elif not bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)): grass.clear_circle(Vector2(s.pos.x, s.pos.z), Sites.radius_of(s) + 0.8)   # adentro del cementerio queda el pasto (la referencia)
		_cover_fishing()
	if s.estado != "lista" or _site_done.has(id): return
	_site_done[id] = true
	if Sites.BUILDINGS[s.tipo].get("cosecha", "") == "pesca": sites_view.place_piers()   # su muelle (11b)
	for e in Sites.yard_piles(s):
		var stall_pile: bool = s.has("rubro")   # el puesto de paños (5.51): su tope y sin dibujar (la ropa la muestra el modelo)
		var i := stocks.add_pile(e[0], e[1], e[2], id, e[3], Market.CLOTHES_CAP if stall_pile else Storage.cap_of(s), Livestock.recipe_floor(String(s.tipo), e[0], String(s.get("receta", ""))))   # el almacén y el granero: su tope (5.35); la leche del corral, su piso (8-dic)
		if not stall_pile: camp_view.add_pile(i, e[0], e[1])
	if String(s.tipo) == "mercado" and not bool(s.get("abierto", false)):   # el mercado por área (5.51): abre sus puestos
		var n := Sites.market_slots(s).size()
		var heights: Array = Sites.market_slots(s).map(func(sl): return Game.terrain.ground_height(sl[0].x, sl[0].z))
		var ids := sites.open_market(id, Marketplace.assign_rubros(n, Market.supply(stocks, sites)), heights)
		if not _restoring and not ids.is_empty(): Events.say(_market_text(ids), "info")
	if nav and nav.tiles > 0:
		var obs := Sites.fence_obstacles(s)
		for ob in obs: nav.add_obstacle_entry(ob)
		if not obs.is_empty() and not Walls.is_wall(String(s.tipo)):
			_nav_world_dirty = true
			_nav_dirty_areas.append([s.pos, Sites.cover_radius(String(s.tipo), s) + 6.0])
	if Walls.is_wall(String(s.tipo)):   # la empalizada y el portón (7-dic): los animales ya no pasan; un aviso por trazo
		_walls_changed()
		if _restoring or s.has("sin_aviso"):
			s.erase("sin_aviso")
			return
		if String(s.tipo) == "porton": Events.say("Se terminó el portón: la gente pasa, los animales no.", "info")
		elif sites.trace_left(int(s.get("traza", 0))) == 0: Events.say("Se terminó la empalizada (%d m)." % int(round(sites.trace_length(int(s.get("traza", 0))))), "info")
		return
	if _restoring or s.has("mercado_de"): return   # lo que ya estaba; y los puestos del mercado: el aviso es uno, el de abrir (el revisor)
	var nb := Barrows.capacity_of(s)   # el depósito y el granero vienen con sus carretillas (10·2)
	Events.say("Se terminó %s%s." % [Sites.named(s.tipo), "" if nb <= 0 else (", con una carretilla" if nb == 1 else ", con %s carretillas" % ("dos" if nb == 2 else str(nb)))], "info")
	if String(s.tipo) == TownHall.TIPO:   # la casa comunal (8-dic, el revisor): lo que desbloquea, como al subir de nivel
		Events.say(TownHall.upgraded_text(1), "info")
		if toolbar: toolbar._refresh_locks()
	if bool(Sites.BUILDINGS[s.tipo].get("mercado", false)):   # el reparto (10·4c): a cuántas casas les va a llevar
		Events.say(Market.opened_text(Market.homes_of(s, sites).size()), "info")
	# Una casa: se mudan en el acto los de las carpas a los que les sirve, y el que trabaja lejos se
	# acerca a su trabajo (10c, Homes; el aviso sale de homes_changed)
	if int(Sites.BUILDINGS[s.tipo].get("camas", 0)) > 0 and people_sim: people_sim.rehouse()

## Los arcos y las flechas del naufragio (7-dic, Archery): a la primera cabaña del cazador terminada, a sus pilas; si no
## hay, a la arquería (8-dic: la torre de vigía y la arquería vienen juntas con la casa comunal, y el vigía los busca ahí).
## De hora en hora (así también la reciben las partidas de antes de la arquería, que ya tenían la cabaña).
## La reserva de la aldea (FoodReserve, 10-dic): lo que no se come (con molino, todo el grano) y el invierno de los
## animales de corral, que tampoco muele el molino. Cada hora, con las obras de ahora.
func _update_reserve() -> void:
	if stocks and sites:
		stocks.held_back = FoodReserve.held(sites.sites)
		stocks.feed_back = FoodReserve.feed(sites.sites)

func _deliver_gear() -> void:
	if stocks == null or sites == null: return
	if stocks.gear_stash.values().all(func(n): return int(n) <= 0): return
	for want in ["cazador", "arqueria"]:
		for s in sites.sites:
			if String(s.estado) != "lista" or String(s.tipo) != want: continue
			if stocks.deliver_gear(int(s.id)):   # si esa no tiene dónde dejarlos, prueba la que sigue (el revisor)
				Events.say("Los arcos y las flechas que se salvaron del barco quedaron en %s." % Sites.named(want), "info")
				return

## Los puestos cambiaron (paso 9.3): se avisa quién empieza en cada edificio y quién vuelve a peón.
func _on_jobs_changed(changes: Array) -> void:
	if _restoring: return
	var said := Jobs.notices(changes)   # quien pasó de un edificio a otro no "vuelve a peón" (la partida jugada del 10-dic)
	var started := {}   # obra → ["Ciriaco (leñador)", …]
	var back: PackedStringArray = []
	for id in said.started:
		var s := sites.get_site(int(id))
		if s.is_empty(): continue
		for pid in said.started[id]:
			var p := people.get_person(int(pid))
			if p == null: continue
			if not started.has(s.id): started[s.id] = []
			started[s.id].append("%s (%s)" % [p.name.get_slice(" ", 0), Jobs.title(s.tipo, p.sex)])
	for pid in said.back:
		var p := people.get_person(int(pid))
		if p != null: back.append(p.name.get_slice(" ", 0))
	for id in started:
		Events.say("Nuevo puesto en %s: %s." % [Sites.named(sites.get_site(id).tipo), ", ".join(started[id])], "info")
	if not back.is_empty():
		Events.say("%s %s a peón." % [", ".join(back), "vuelven" if back.size() > 1 else "vuelve"], "info")

## Los lugares de pesca que tapan las obras (11b): nadie pesca adentro de una choza.
func _cover_fishing() -> void:
	var cover: Array = []
	for s in sites.sites:
		if bool(Sites.BUILDINGS[s.tipo].get("nasa", false)): continue   # la nasa (10-dic): una estaca en el borde; el pescador se para ahí a revisarla
		if Walls.is_wall(String(s.tipo)): cover.append_array(Sites.blockers_of(s, 0.6, "").map(func(c): return [c[0], c[1]]))   # la empalizada (7-dic): a lo largo
		else: cover.append([s.pos, Sites.cover_radius(s.tipo, s)])
	harvest.cover_with(cover)
	sites_view.place_piers()   # un muelle que quedó tapado se corre a otro lugar

## Una casa se quedó sin leña (11a): si hace frío, se avisa quiénes viven ahí.
func _on_out_of_firewood(id: int) -> void:
	if _restoring or people_sim.air_c >= PeopleBalance.HOME_COLD_C: return
	var who: PackedStringArray = []
	for p in people.all():
		if p.home == id: who.append(p.name.get_slice(" ", 0))
	if who.is_empty(): return   # una casa sin gente no avisa (tampoco quema: Sites.occupied)
	Events.say("Se terminó la leña en %s%s: adentro hace frío." % [Sites.named(sites.get_site(id).tipo), (" de " + ", ".join(who)) if not who.is_empty() else ""], "warning")

## Una obra cancelada: lo que ya le habían llevado vuelve a la pila más cerca.
func _on_site_cancelled(back: Dictionary, at: Vector3) -> void:
	for k in back:   # sin pila abierta de su tipo (el aserradero demolido), aparte: antes se perdía (fase 5 de Gemini, 8-dic)
		stocks.deposit_or_loose(k, int(back[k]), at)

## Demoler una obra terminada (8-dic, pedido del usuario; docs/ALDEANOS.md 5.52): la terminaron de desarmar (o la
## sonda la pide). Primero lo que no puede pasar: lo que deja tiene que tener dónde ir (si no, se perdería) y nada se
## toca. Después, en este orden: la gente suelta lo que tenía que ver con ella (lo que llevaba en la mano vuelve a una
## pila, quizás una de las suyas), la obra sale de la lista, sus pilas se vacían a las de al lado y se cierran (los
## índices no se mueven), lo que deja va a la pila más cerca, sale de la malla, y los bueyes y la empalizada se
## reacomodan. Devuelve "" o por qué no.
func demolish_site(id: int) -> String:
	var s := sites.get_site(id)
	var ids := Demolition.ids_of(sites, id)
	var own := Demolition.own_piles(stocks, ids)
	var carried: Array = people_sim.carried_by_affected(ids, own) if people_sim else []   # comprobar antes de desalojar o despedir (fase 7 de Gemini)
	var why := Demolition.why_not(sites, stocks, id, carried)
	if why != "": return _demolish_stuck(s, why)   # la ficha no la deja marcar así, pero mientras la desarmaban pudo cambiar
	var name := Sites.named(s.tipo)
	var at: Vector3 = s.pos
	var wall := Walls.is_wall(String(s.tipo))
	var pen := bool(Sites.BUILDINGS[s.tipo].get("corral", false))
	var fences: Array = []
	for x in ids: fences += Sites.fence_obstacles(sites.get_site(int(x)))
	if people_sim: people_sim.forget_sites(ids, own)
	why = Demolition.why_not(sites, stocks, id)   # doble guardia por si apareció algo más al soltar
	if why != "": return _demolish_stuck(s, why)
	var r := sites.demolish(id)
	if r.is_empty(): return "no se pudo"
	var moved := {}
	for i in own: stocks.piles[i]["cerrada"] = true   # primero cerradas: lo suyo no vuelve a ellas
	for i in own:   # lo de sus pilas, a la pila más cerca de ese tipo
		var n := int(stocks.piles[i].n)
		var kind: String = stocks.piles[i].tipo
		if n > 0:
			var to := stocks.drop_pile(kind, stocks.piles[i].uso, false)
			if to < 0 or not stocks.deposit_at(to, kind, n, false):   # se mueve, no se hizo: no cuenta como producción (SiteOutput)
				push_warning("[Demoler] %d de %s sin pila donde ir: quedan aparte (Stocks.loose)" % [n, kind])
				stocks.keep_loose(kind, n)   # la pila cerrada no se rearma al cargar: ahí se perdía (fase 5 de Gemini)
			else: moved[kind] = int(moved.get(kind, 0)) + n
		stocks.piles[i].n = 0
		stocks.changed.emit(i)
		if camp_view: camp_view.remove_pile(i)
	for k in r.back.keys():   # una copia de las claves: se borra adentro (el revisor de las fases 4 a 6)
		var to := stocks.drop_pile(k, at, false)
		if to < 0 or not stocks.deposit_at(to, k, int(r.back[k]), false):
			push_warning("[Demoler] %d de %s sin pila donde ir: quedan aparte (Stocks.loose)" % [int(r.back[k]), k])
			stocks.keep_loose(k, int(r.back[k]))
			r.back.erase(k)
	for k in r.lost:   # lo que costó y no vuelve (DEMOLISH_REFUND < 1) sale de la cuenta como gastado
		if not Stocks.catalog(k).is_empty() and not (k in ["sal"]): stocks.consumed_in_works(k, int(r.lost[k]))
	sites.burned += float(r.resto["leña"])   # lo que no llega a un atado entero: se cuenta quemado
	sites.burned_charcoal += float(r.resto["carbon"])
	for x in ids:
		_site_done.erase(int(x))
		_site_cleared.erase(int(x))
	if nav and nav.tiles > 0:
		for ob in fences: nav.remove_obstacle_entry(ob)
		if not wall:
			_nav_world_dirty = true
			_nav_dirty_areas.append([at, Sites.cover_radius(String((r.sites[0] as Dictionary).tipo), r.sites[0]) + 6.0])
	if wall: _walls_changed()
	if pen and oxen_run: oxen_run.corral_gone()
	if String(Sites.BUILDINGS[(r.sites[0] as Dictionary).tipo].get("cosecha", "")) == "pesca" and sites_view: sites_view.place_piers()   # su muelle (11b)
	var all_back: Dictionary = (r.back as Dictionary).duplicate()
	for k in moved: all_back[k] = int(all_back.get(k, 0)) + int(moved[k])
	if not _restoring: Events.say(Demolition.done_text(name, all_back, r.lost), "info")
	return ""

## No se puede terminar de demoler: el porqué queda en la obra (la ficha lo dice) y se avisa una vez por marca.
func _demolish_stuck(s: Dictionary, why: String) -> String:
	if Sites.demolishing(s):
		s["demoler_trabado"] = why
		if not s.has("aviso_demoler"):
			s["aviso_demoler"] = true
			Events.say("No se puede terminar de demoler %s: %s." % [Sites.named(s.tipo), why], "warning")
	return why

## Las que quedaron desarmadas del todo en una partida cargada (se guardó entre el último golpe y la demolición).
func _finish_torn_down() -> void:
	for s in sites.sites.duplicate():
		if Sites.demolishing(s) and float(s.demoler) >= Sites.demolish_work(s) - 0.001: demolish_site(int(s.id))

## De dónde se toma agua (paso 8.1): el pozo viejo y, de reserva, las orillas de los lagos de
## agua dulce. Del mar no (es salado).
static func water_sources(camp: Dictionary) -> Array:
	var out: Array = []
	if not camp.get("pozo", {}).is_empty():
		out.append({"uso": camp.pozo.uso, "mira": camp.pozo.xf.origin, "nombre": "del pozo"})
	for l in camp.get("lagos", []):
		out.append({"uso": l.uso, "mira": l.mira, "nombre": "del lago", "lago": true})   # agua sin hervir (12f: la disentería)
	return out

## ¿El mapa de navegación ya tiene malla en ese punto? (lo que de verdad hace falta)
func nav_has_mesh_at(p: Vector3) -> bool:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0: return false   # sin sincronizar, ni preguntar
	var c := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(c.x, c.z).distance_to(Vector2(p.x, p.z)) < 3.0

## F7 fuerza una tormenta (lluvia, o nevada en invierno) o la corta; otro F7 vuelve al
## clima automático (WeatherPlanner).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		if weather:
			weather.state.toggle_storm()
			print("[Clima] ", "automático" if weather.state.forced == "" else weather.state.forced + " forzado")

## Avisa una vez por corral cuando una obra espera troncos o piedras que podría arrastrar un buey y
## ese buey no tiene guía (10·3c; panel 5 de la referencia de la interfaz). Se vuelve a avisar recién
## cuando todos sus bueyes tuvieron guía (no cuando la pila bajó un rato de seis: si no, volvía a
## avisar por lo mismo; el revisor).
func _check_oxen() -> void:
	if sites == null or oxen == null or stocks == null or people == null or _restoring: return
	if people_sim and not people_sim.oxen_synced(): return   # recién cargada: quién lleva a cada buey se anota en el primer paso
	for s in sites.sites:
		if String(s.estado) != "lista" or not Sites.BUILDINGS[s.tipo].get("corral", false): continue
		var guides := oxen.guides_in(int(s.id), Jobs.workers_of(people.all(), int(s.id)).map(func(p): return p.id))
		var lonely := guides.find(-1)
		if lonely < 0:
			_ox_warned.erase(int(s.id))
			continue
		if _ox_warned.has(int(s.id)): continue
		var job := Oxen.drag_for(s, sites, stocks, people_sim.now_hours() if people_sim else 0.0)
		if job.is_empty(): continue
		_ox_warned[int(s.id)] = true
		var ox: Dictionary = oxen.in_pen(int(s.id))[lonely]
		Events.say(Oxen.no_guide_text(String(ox.nombre), Sites.named(sites.get_site(int(job.obra)).tipo), String(job.que)), "warning")

## Avisa una vez cuando a un oficio con gente se le agota la zona (paso 11; Farthest Frontier avisa "no
## hay árboles en el área"): sin el aviso, el leñador se quedaba en su puesto sin talar y las chozas
## del invierno no se terminaban (el año emulado). La leñera que llegó a su meta no avisa: espera.
## El almacén o el granero lleno (una vez, hasta que baje del 90 %) o sin su gente (una vez, hasta que tenga),
## como los avisos de la referencia de la interfaz (docs/referencias/almacen/almacen_3_interfaz.jpg).
var _store_alerted := {}   ## obra → {"lleno": true, "sin_gente": true}
func _check_stores() -> void:
	if _restoring or sites == null or stocks == null or people == null: return
	for s in sites.sites:
		if String(s.estado) != "lista" or not Storage.is_store(s): continue
		var id := int(s.id)
		var said: Dictionary = _store_alerted.get(id, {})
		var have := Storage.stored(stocks, id)
		if Storage.cap_of(s) <= 0: continue   # el depósito (la tanda de almacenes): sin tope, y lo cosechado llega solo aunque no tenga gente
		if have >= Storage.cap_of(s):
			if not said.has("lleno"): Events.say(Storage.full_text(s), "warning", s.pos)
			said["lleno"] = true
		elif have < int(Storage.cap_of(s) * 0.9): said.erase("lleno")
		var workers := people.all().filter(func(p): return int(p.job) == id).size()
		if workers == 0:
			if not said.has("sin_gente"): Events.say(Storage.no_keepers_text(s), "warning", s.pos)
			said["sin_gente"] = true
		elif workers > 0: said.erase("sin_gente")
		_store_alerted[id] = said

## El cartel de estado sobre cada edificio con un problema (10-dic, como Manor Lords): uno por edificio, por prioridad
## (SiteStatus). De hora en hora y al quedar el mundo listo; lo dibuja SitesView.
func update_status() -> void:
	if sites == null or sites_view == null or stocks == null: return
	sites_view.set_status(SiteStatus.all(sites, stocks, people.all() if people else [], people_sim.now_hours() if people_sim else 0.0))

## Avisa una vez cuando un puesto con gente se llena y deja de hacer más (9-dic, el tope por puesto, como el "Generic
## Storage Full" de Manor Lords), y otra vez si se vacía hasta la mitad y se vuelve a llenar. Dice quién lo vacía.
var _job_full_said := {}   ## obra → true mientras está llena y ya se avisó
func _check_full_jobs() -> void:
	if _restoring or sites == null or stocks == null or people == null: return
	for s in sites.sites:
		if String(s.estado) != "lista": continue
		var id := int(s.id)
		var full := Decider.full_output(stocks, s)
		var half := full.is_empty() and Decider.full_output(stocks, s, int(Crafts.FULL * 0.5)).is_empty()
		if Decider.full_alert(_job_full_said, id, not full.is_empty(), half, people.all().any(func(p): return int(p.job) == id)):
			Events.say(Decider.full_job_text(s, String(full.tipo), int(full.n)), "warning", s.pos)

## Avisa una vez cuando alguien duerme en la carpa sin una casa donde entrar con los suyos (Families.waiting_text,
## 7-dic), y otra vez si después de resolverse vuelve a pasar. Desde la primera casa: antes, la carpa es lo esperado.
var _waiting_said := false
func _check_waiting() -> void:
	if _restoring or sites == null or families_run == null: return
	var free := families_run.free_by_house()
	if free.is_empty(): return
	var text := Families.waiting_text(free, families_run.waiting_groups())
	if text != "" and not _waiting_said: Events.say(text, "warning")
	_waiting_said = text != ""

func _check_zones() -> void:
	if sites == null or harvest == null or _restoring: return
	for s in sites.sites:
		var info: Dictionary = Sites.BUILDINGS[s.tipo]
		if not info.has("zona") or info.get("caza", false) or String(s.estado) != "lista" or int(s.get("cupo", 0)) <= 0:   # el cazador (12b) no cosecha nodos: su panel dice las manadas
			_zone_warned.erase(int(s.id))
			continue
		var empty := harvest.exhausted(Sites.zone_center(s), float(info.zona), String(info.cosecha))
		if not empty:
			_zone_warned.erase(int(s.id))
			continue
		if info.has("convierte") and Decider.firewood_wait(sites.firewood_total(stocks), Sites.firewood_goal(s, sites.homes_count())) != "": continue
		if Sites.stopped(s): continue   # parado por su meta (10·1): espera, no busca
		if _zone_warned.has(int(s.id)): continue
		_zone_warned[int(s.id)] = true
		Events.say(Sites.zone_empty_warning(String(s.tipo)), "warning", Sites.zone_center(s))
