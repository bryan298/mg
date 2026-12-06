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
var wildlife: Wildlife = null            ## la fauna (12a): los lugares, la población y cada animal
var wildlife_run: WildlifeRun = null
var wildlife_view: WildlifeView = null
var deaths: Deaths = null            ## los muertos (11.5·4): lo que se guarda
var bodies_view: BodiesView = null   ## los cuerpos sin enterrar
var cemetery_view: CemeteryView = null   ## los cementerios, armados por tramos (11.5·4b)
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
	Game.reset()
	Game.world = self
	if pending.is_empty():
		Game.seed = world_seed if world_seed != 0 else seed_from_args()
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
	var plan := VegetationPlanner.plan(t, Game.seed, true, hitos["clear"])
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
	var t_fish := Time.get_ticks_msec()
	harvest.add_fishing(ShorePlanner.fishing_spots(t))   # los lugares de pesca (11b): al final, para no correr los ids guardados
	print("[Mundo] pesca: %d lugares en la orilla en %d ms" % [harvest.nodes.filter(func(n): return n.tipo == "pesca").size(), Time.get_ticks_msec() - t_fish])
	Game.harvest = harvest
	harvest.changed.connect(func(id: int):
		if harvest.gone.has(id): vegetation.hide_instance(harvest.nodes[id].kind, harvest.nodes[id].idx))
	partidas.add("cosecha", harvest)
	landmarks = LandmarksView.new()
	landmarks.name = "Hitos"
	add_child(landmarks)
	landmarks.build(hitos)
	# Las obras (paso 9.2): se guardan ANTES que las provisiones, así al cargar ya existen las pilas
	# de los depósitos terminados cuando se leen sus cantidades
	sites = Sites.new()
	Game.sites = sites
	partidas.add("obras", sites)
	stocks = Stocks.new()   # lo que hay para comer: se guarda en "provisiones"
	stocks.setup(camp.pilas)
	Game.stocks = stocks
	partidas.add("provisiones", stocks)
	# Los campos de cultivo (la siembra, docs/SIEMBRA.md): se guardan en "campos" con el suelo cultivado
	fields = Fields.new()
	partidas.add("campos", fields)
	# Los caminos (13a): se guardan en "caminos"; una partida de antes los carga vacíos
	roads = Roads.new()
	partidas.add("caminos", roads)
	roads.finished.connect(func(id: int):
		var r := roads.get_road(id)
		if not r.is_empty() and not _restoring: Events.say("Camino terminado: %d m de %s." % [int(round(Roads.length_of(r.puntos))), Roads.title_of(r).to_lower()], "info"))
	roads.returned.connect(func(n: int, at: Vector3):   # la piedra de un camino quitado, de una mejora cancelada o de un tramo partido vuelve a la pila (13c)
		if stocks and n > 0: stocks.deposit_at(stocks.drop_pile("piedra", at), "piedra", n))
	fields.lost.connect(func(_id: int, crop: String):
		if not _restoring: Events.say("El invierno heló %s que no se cosecharon." % String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop)), "warning"))
	Clock.hour_changed.connect(func(_h: int): _check_zones())   # la zona agotada (paso 11), de hora en hora
	Clock.hour_changed.connect(func(_h: int): _check_oxen())   # el buey sin guía (10·3c), de hora en hora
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
	sites.upgraded.connect(func(id: int, lvl: int):   # la casa que crece (5.23): más camas, se acomodan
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
	roads_view = RoadsView.new()   # los caminos dibujados (13a): la cinta, las estacas y el pasto que se saca
	roads_view.name = "Caminos"
	add_child(roads_view)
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
	partidas.set_world(SaveGame.world_info(Game.seed, t, plan))
	if not pending.is_empty():
		_restoring = true
		var r := partidas.restore(pending)
		_restoring = false
		_ox_warned.clear()   # los ids de corral se repiten entre partidas: lo avisado en otra no vale acá (el revisor)
		weather.publish()
		for w in r.warnings:
			push_warning(w)
			Events.say(w, "warning")
		print("[Partidas] cargada '%s' · %s%s" % [pending.slot, SaveGame.summary(pending.data),
			"" if r.missing.is_empty() else " · sin datos de: " + ", ".join(r.missing)])
		Events.game_loaded.emit(pending.slot)
	people_sim = PeopleSim.new()
	people_sim.name = "Gente"
	add_child(people_sim)
	people_sim.setup(people, t, get_world_3d().navigation_map, t.spawn)
	people_sim.camera = camera_rig.camera
	people_sim.stocks = stocks
	people_sim.water = water_sources(camp)
	people_sim.tents = camp.carpas.map(func(c): return c.puerta)
	people_sim.harvest = harvest
	people_sim.sites = sites
	people_sim.fields = fields
	people_sim.roads = roads
	people_sim.oxen = oxen   # quién lleva a cada buey (10·3b)
	people_sim.deaths = deaths
	people_sim.restore_burials()   # una partida cargada a mitad de un entierro (11.5·4c)
	people_sim.weather_state = weather.state   # el frío de verdad (paso 8.2)
	sites.changed.connect(func(_id: int): people_sim.jobs_dirty = true)
	sites.removed.connect(func(_id: int):
		people_sim.jobs_dirty = true
		_cover_fishing())   # una obra cancelada destapa los lugares de pesca que tapaba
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
	var trees := WildlifePlanner.point_grid(harvest.nodes.filter(func(n): return n.tipo == "arbol").map(func(n): return n.pos))   # la guarida, en un hueco del bosque (no se tala nada)
	var rocks := WildlifePlanner.point_grid(harvest.nodes.filter(func(n): return n.tipo == "roca").map(func(n): return n.pos))   # el revolcadero, sin una roca encima (12c-2)
	var wild_places := WildlifePlanner.places(t, Game.seed, t.spawn, func(q: Vector3, r: float) -> bool: return WildlifePlanner.near_point(trees, q, r), func(q: Vector3, r: float) -> bool: return WildlifePlanner.near_point(rocks, q, r))
	if OS.get_environment("SALMAR_SIN_FAUNA") != "": wild_places = []   # para medir el año sin la fauna (la comparación A/B del 12)
	wildlife.setup(wild_places, Game.seed, Clock.day)   # partida nueva o vieja sin fauna: la población inicial
	wildlife_run = WildlifeRun.new()   # cómo anda la fauna: pastan, se alertan y huyen (12a)
	wildlife_run.name = "Fauna"
	add_child(wildlife_run)
	wildlife_run.setup(wildlife, t, people_sim)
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
	mourning_view = MourningView.new()   # la casa de luto: la cinta negra y la burbuja con la gota (11.5·4d)
	mourning_view.name = "Luto"
	add_child(mourning_view)
	mourning_view.setup(sites, people)
	felling = FellingView.new()   # el árbol que cae, la roca que se parte, tocones y astillas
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
	camp_view.air_now = func() -> float: return people_sim.air_c   # lo que se pudre en las pilas (11c)
	camp_view.wet_now = func() -> float: return weather.state.wetness
	camp_view.night_now = sites_view.night_now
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
	# Lo que no se pisa: lo del campamento y la plaza del medio (al atardecer se juntan ahí; con una
	# choza encima la ronda quedaba adentro de las paredes: lo encontró el revisor)
	build_tool.setup(sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]], self)
	build_tool.wildlife = wildlife   # las presas en la zona del cazador (12b)
	build_tool.fields = fields   # una obra no va encima de un campo (el revisor)
	grave_tip = GraveTip.new()   # el cartel de la tumba bajo el mouse (11.5·4c)
	grave_tip.name = "CartelDeTumba"
	add_child(grave_tip)
	grave_tip.setup(sites, deaths, build_tool)
	field_tool = FieldTool.new()   # trazar un campo (la siembra, parte 3)
	field_tool.name = "HerramientaCampo"
	add_child(field_tool)
	field_tool.setup(fields, sites, harvest, t, camp.obstacles + [[camp.centro, PeopleBalance.PLAZA_FREE, "la plaza"]], people_sim.soil_ceiling, self)
	site_card.field_tool = field_tool
	field_tool.roads = roads   # un campo no va encima de un camino (13a)
	build_tool.roads = roads   # ni una obra
	road_tool = RoadTool.new()   # trazar un camino (13a): la R, como Manor Lords
	road_tool.name = "HerramientaCamino"
	add_child(road_tool)
	var ruins: Array = hitos["obstacles"].map(func(o): return [o[0], float(o[1]), "las ruinas"])
	road_tool.setup(roads, sites, harvest, fields, t, camp.obstacles + ruins, self)
	road_tool.rotating = [build_tool, field_tool]   # con una de esas prendida, la R gira lo que se pone
	build_tool.others = [harvest_tool, field_tool, road_tool]
	harvest_tool.others = [build_tool, field_tool, road_tool]
	field_tool.others = [build_tool, harvest_tool, road_tool]
	road_tool.others = [build_tool, harvest_tool, field_tool]
	card.tools = [harvest_tool, build_tool, field_tool, road_tool]
	toolbar = Toolbar.new()   # los botones redondos de abajo a la derecha (hacha, mazo y su menú)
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
	professions = ProfessionsWindow.new()   # la ventana de oficios (P), paso 9.3
	professions.name = "VentanaOficios"
	add_child(professions)
	professions.setup(sites, people)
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
	nav.build(t, plan, hitos["obstacles"] + camp.obstacles + fences, felled)
	harvest.changed.connect(func(id: int):
		if harvest.gone.has(id): nav.remove_obstacles_at(harvest.nodes[id].pos))

func _process(_delta: float) -> void:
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
		if not bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)): grass.clear_circle(Vector2(s.pos.x, s.pos.z), Sites.radius_of(s) + 0.8)   # adentro del cementerio queda el pasto (la referencia)
		_cover_fishing()
	if s.estado != "lista" or _site_done.has(id): return
	_site_done[id] = true
	if Sites.BUILDINGS[s.tipo].get("cosecha", "") == "pesca": sites_view.place_piers()   # su muelle (11b)
	for e in Sites.yard_piles(s):
		var i := stocks.add_pile(e[0], e[1], e[2], id, e[3])
		camp_view.add_pile(i, e[0], e[1])
	if nav and nav.tiles > 0:
		for ob in Sites.fence_obstacles(s): nav.add_obstacle_entry(ob)
	if _restoring: return   # lo que ya estaba (sus vecinos vienen en la sección de la gente)
	var nb := Barrows.capacity_of(s)   # el depósito y el granero vienen con sus carretillas (10·2)
	Events.say("Se terminó %s%s." % [Sites.named(s.tipo), "" if nb <= 0 else (", con una carretilla" if nb == 1 else ", con %s carretillas" % ("dos" if nb == 2 else str(nb)))], "info")
	if bool(Sites.BUILDINGS[s.tipo].get("mercado", false)):   # el reparto (10·4c): a cuántas casas les va a llevar
		Events.say(Market.opened_text(Market.homes_of(s, sites).size()), "info")
	# Una casa: se mudan en el acto los de las carpas a los que les sirve, y el que trabaja lejos se
	# acerca a su trabajo (10c, Homes; el aviso sale de homes_changed)
	if int(Sites.BUILDINGS[s.tipo].get("camas", 0)) > 0 and people_sim: people_sim.rehouse()

## Los puestos cambiaron (paso 9.3): se avisa quién empieza en cada edificio y quién vuelve a peón.
func _on_jobs_changed(changes: Array) -> void:
	if _restoring: return
	var started := {}   # obra → ["Ciriaco (leñador)", …]
	var back: PackedStringArray = []
	for c in changes:
		var p := people.get_person(c[0])
		if p == null: continue
		var first: String = p.name.get_slice(" ", 0)
		if int(c[2]) >= 0:
			var s := sites.get_site(c[2])
			if s.is_empty(): continue
			if not started.has(s.id): started[s.id] = []
			started[s.id].append("%s (%s)" % [first, Jobs.title(s.tipo, p.sex)])
		elif int(c[1]) >= 0:
			back.append(first)
	for id in started:
		Events.say("Nuevo puesto en %s: %s." % [Sites.named(sites.get_site(id).tipo), ", ".join(started[id])], "info")
	if not back.is_empty():
		Events.say("%s %s a peón." % [", ".join(back), "vuelven" if back.size() > 1 else "vuelve"], "info")

## Los lugares de pesca que tapan las obras (11b): nadie pesca adentro de una choza.
func _cover_fishing() -> void:
	harvest.cover_with(sites.sites.map(func(s): return [s.pos, Sites.cover_radius(s.tipo, s)]))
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
	for k in back:
		stocks.deposit_at(stocks.drop_pile(k, at), k, int(back[k]))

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
		Events.say(Sites.zone_empty_warning(String(s.tipo)), "warning")
