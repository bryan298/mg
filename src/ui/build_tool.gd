class_name BuildTool
extends CanvasLayer
## Construir (paso 9.2 de docs/ALDEANOS.md), como poner una obra en Farthest Frontier o Manor
## Lords: el botón o la tecla B prende la herramienta; un fantasma del edificio sigue al mouse,
## verde donde se puede y rojo donde no (pendiente, agua, árboles o rocas encima, el
## campamento u otra obra); R lo gira; clic izquierdo pone la obra; clic derecho o Esc salen.
## Los peones le llevan el material y la levantan solos (Decider "acarrear" y "construir").

## Lo que se puede poner, con su botón y su tecla: el depósito (el Stockyard de Farthest Frontier)
## y la choza (la primera casa).
const OPTIONS := [["deposito", "Depósito (B)", KEY_B], ["choza", "Choza (V)", KEY_V],
	["lenador", "Cabaña del leñador (L)", KEY_L], ["recolectora", "Choza de la recolectora (G)", KEY_G],
	["lenera", "Leñera (F)", KEY_F], ["pescador", "Choza del pescador (K)", KEY_K], ["salina", "Salina (N)", KEY_N],
	["pozo", "Pozo (Z)", KEY_Z], ["granero", "Granero (O)", KEY_O], ["almacen", "Almacén", KEY_NONE], ["saladero", "Saladero (U)", KEY_U], ["secadero", "Secadero", KEY_NONE], ["nasa", "Nasa", KEY_NONE], ["ahumadero", "Ahumadero", KEY_NONE], ["carbonera", "Carbonera", KEY_NONE], ["gallinero", "Gallinero", KEY_NONE], ["corral_cabras", "Corral de cabras", KEY_NONE], ["mina_hierro", "Mina de hierro", KEY_NONE], ["horno_metales", "Horno de metales", KEY_NONE], ["arqueria", "Arquería", KEY_NONE], ["empalizada", "Empalizada", KEY_NONE], ["porton", "Portón", KEY_NONE],   # 11e · el ahumadero (7-dic)   # 10c: el barrio lejos se abastece cerca
	["granja", "Granja (J)", KEY_J], ["corral", "Corral (Y)", KEY_Y], ["mercado", "Mercado (M)", KEY_M],
	["cementerio", "Cementerio (X)", KEY_X], ["fosa", "Fosa común (T)", KEY_T], ["cazador", "Cabaña del cazador (I)", KEY_I], ["curandera", "Choza de la curandera (8)", KEY_8], ["campana", "Campana (9)", KEY_9], ["curtiduria", "Curtiduría (0)", KEY_0],
	# Los talleres (5.23): sin tecla (no quedan libres)
	["molino", "Molino", KEY_NONE], ["panaderia", "Panadería", KEY_NONE], ["tejedor", "Telar", KEY_NONE], ["sastre", "Sastrería", KEY_NONE], ["zapatero", "Zapatería", KEY_NONE],
	["aserradero", "Aserradero", KEY_NONE], ["barrero", "Barrero", KEY_NONE], ["horno_tejas", "Horno de tejas", KEY_NONE], ["cantera", "Cantera", KEY_NONE],
	["ayuntamiento", "Ayuntamiento", KEY_NONE], ["torre_vigia", "Torre de vigía", KEY_NONE]]   # 8-dic (TownHall): uno por aldea, sube de nivel desde su ficha   # 12b · 12d (las letras libres las usa la cámara)   # la siembra · los bueyes (10·3) · el mercado (10·4) · la muerte (11.5·4)
const MAX_SLOPE: float = 10.0
const DANGER_MARGIN: float = 8.0   ## una obra, a más de esto del territorio de los lobos o de un revolcadero
const GAP_SITES: float = 2.0       ## entre obras, además de los radios
## El giro libre y el imán a los caminos (6-dic, como Manor Lords): la rueda gira la obra de a 5° (R,
## de a 90°); con su BORDE (no su centro) a menos de SNAP_ROAD m del borde de un camino la obra se gira
## sola con la puerta hacia él y se corre hasta dejarla a DOOR_GAP m del borde. Con Ctrl (o Cmd) apretado
## no se imanta. Mientras se gira, el aviso dice el giro ("Giro 37°") y a menos de SNAP_ANGLE_TOL de un
## múltiplo de 45° se engancha en él (la guía que piden los jugadores de Manor Lords); con Alt o Ctrl, no.
const TURN_STEP: float = PI / 36.0
const CEMETERY_STEP: float = PI / 12.0  ## el cementerio gira de a 15° (la R y la rueda)
const SNAPPED_TEXT := "Pegada al camino · Ctrl la suelta"   ## el aviso con el imán mandando: ni la rueda ni la R la giran
const SNAP_ROAD: float = 5.0
const DOOR_GAP: float = 1.5
const YARD_GAP: float = 0.8    ## la casa con patio (10-dic, "puerta" en Sites): la cerca a esto del borde del camino, no la puerta
const SNAP_ANGLE: float = PI / 4.0      ## el enganche del giro: los múltiplos de 45°
const SNAP_ANGLE_TOL: float = PI / 60.0 ## a menos de 3° de uno, se engancha
const DRAG_PX: float = 6.0         ## el clic apretado: desde cuántos píxeles de arrastre gira (menos, es un clic)
const DRAG_RAD_PX: float = 0.0125  ## cuánto gira por píxel (125 px: 90°)

var sites: Sites = null
var harvest: Harvest = null
var wildlife: Wildlife = null      ## las presas, para la zona del cazador (12b)
var terrain: TerrainData = null
var blocked: Array = []            ## [centro, radio, (qué es)] que no se pueden pisar: el campamento y la plaza
var active := false
var yaw: float = 0.0               ## el giro con el que se pone (el del imán mientras el imán manda)
var _press_at := Vector3.INF       ## dónde se apretó el clic (se pone al soltar; arrastrar en horizontal gira)
var _press_x := 0.0
var _press_yaw := 0.0
var _dragging := false
var _press_snapped := false        ## ¿estaba imantada al apretar? (el clic derecho, a mitad del arrastre, vuelve a eso)
var _swallow_up := false           ## el clic izquierdo que se suelta después de cancelar con el derecho: no pone nada
var snapped_road := false          ## ¿el imán está mandando? (el giro del jugador queda en _free_yaw)
var _free_yaw: float = 0.0
var valid := false
var ghost_pos := Vector3.INF
var why_not := ""
var tipo := "deposito"
var _buttons := {}
var _ghosts := {}
var _soil_before := -1              ## la capa del suelo que se veía antes de poner un pozo (10c; -1: no la cambiamos)
var _hint: Label = null
var _ghost: Node3D = null
var _ok_mat: StandardMaterial3D = null
var _bad_mat: StandardMaterial3D = null
var others: Array = []             ## las otras herramientas (se apagan al prender esta)
var fields: Fields = null          ## los campos (la siembra): una obra no va encima de uno (el revisor)
var roads: Roads = null            ## los caminos (13a): una obra no va encima de uno
var _footprint: MeshInstance3D = null   ## la huella en el suelo (como en la referencia)
var _foot_ok: StandardMaterial3D = null
var _foot_bad: StandardMaterial3D = null
var _zone: ZoneRing = null         ## la zona de trabajo de un edificio de oficio, al ubicarlo (paso 9.3)
var _reach2: ZoneRing = null       ## el segundo círculo del granero al ponerlo: hasta dónde busca lo que se pudre (la tanda de almacenes)
var _marks_c := Vector3.INF        ## dónde se buscaron los medallones de la zona del fantasma (se rehacen si se movió)
var _marks_tipo := ""
var _marks_cache: Array = []
## El cementerio (11.5·4b) se traza: se aprieta en una esquina, se arrastra y se suelta (como el
## rectángulo de un campo); R lo gira. Se ajusta a la grilla de tumbas (Cemetery.grid_for).
var trace_anchor := Vector3.INF
var trace := {}                    ## {centro, columnas, filas, ancho, fondo}: lo que se trazó hasta ahora
var _trace_key := ""               ## lo último que se revisó (check_trace se repite solo si cambia)
var _plots: MeshInstance3D = null   ## los lugares de tumba, dibujados en el suelo

func setup(p_sites: Sites, p_harvest: Harvest, p_terrain: TerrainData, p_blocked: Array, world: Node3D) -> void:
	sites = p_sites
	harvest = p_harvest
	terrain = p_terrain
	blocked = p_blocked
	layer = 41
	_build()
	_ok_mat = _ghost_mat(Color(0.45, 0.95, 0.45, 0.42))
	_bad_mat = _ghost_mat(Color(0.95, 0.35, 0.3, 0.42))
	_foot_ok = _foot_mat(Color(0.45, 0.95, 0.45))
	_foot_bad = _foot_mat(Color(0.95, 0.35, 0.3))
	_footprint = MeshInstance3D.new()
	_footprint.name = "HuellaObra"
	_footprint.mesh = PlaneMesh.new()
	_footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_footprint.visible = false
	world.add_child(_footprint)
	_zone = ZoneRing.new()
	world.add_child(_zone)
	_reach2 = ZoneRing.new()
	world.add_child(_reach2)
	_plots = MeshInstance3D.new()
	_plots.name = "LugaresDeTumba"
	_plots.mesh = ImmediateMesh.new()
	_plots.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plots.visible = false
	world.add_child(_plots)
	for o in OPTIONS:
		var model := Sites.model_for({"tipo": o[0]})   # el del primer nivel (revisión de Gemini, 8-dic: el ayuntamiento no tiene ayuntamiento.glb y su fantasma salía vacío)
		if model == "" or not ResourceLoader.exists(SitesView.MODELS % model):   # el cementerio se traza: su fantasma es el rectángulo (trace); y un modelo que falta no rompe la partida
			var none := Node3D.new()
			world.add_child(none)
			_ghosts[o[0]] = none
			continue
		var g: Node3D = (load(SitesView.MODELS % model) as PackedScene).instantiate()
		g.name = "Fantasma_" + String(o[0])
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		world.add_child(g)
		_ghosts[o[0]] = g
	_ghost = _ghosts[tipo]

## El material del fantasma: transparente, con un contorno que brilla del mismo color (una
## segunda pasada inflada y de caras de atrás: el "borde de luz" de la referencia).
func _ghost_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(c.r * 1.2, c.g * 1.2, c.b * 1.2, 0.95)
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	edge.cull_mode = BaseMaterial3D.CULL_FRONT
	edge.grow = true
	edge.grow_amount = 0.05
	m.next_pass = edge
	return m

func _foot_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

var wall_tool = null               ## la empalizada y el portón se trazan con su herramienta (7-dic, WallTool)
var market_tool = null             ## y el mercado (7-dic, MarketTool)

func set_active(on: bool, what: String = "") -> void:
	_marks_c = Vector3.INF   # los medallones de la zona se vuelven a buscar
	if on and sites and sites.build_locked(what if what != "" else tipo) != "":   # el ayuntamiento no lo deja todavía (8-dic): lo dice y no se prende
		Events.say(sites.build_locked(what if what != "" else tipo), "warning")
		return
	if on and Walls.is_wall(what) and wall_tool:
		wall_tool.set_active(true, what)
		return
	if on and what == "mercado" and market_tool:   # el mercado por área (7-dic): se traza punto por punto
		market_tool.set_active(true)
		return
	if what != "": tipo = what
	active = on
	for k in _buttons: (_buttons[k] as Button).set_pressed_no_signal(on and k == tipo)
	_hint.visible = on
	for k in _ghosts: (_ghosts[k] as Node3D).visible = false
	_ghost = _ghosts.get(tipo)
	if _footprint: _footprint.visible = false
	if _zone: _zone.hide_ring()
	if _reach2: _reach2.hide_ring()
	if _plots: _plots.visible = false
	trace_anchor = Vector3.INF
	trace = {}
	if _press_at != Vector3.INF:   # Esc o la tecla de otra obra a mitad del arrastre: vuelve el giro de antes
		yaw = _press_yaw
		snapped_road = _press_snapped
	_press_at = Vector3.INF
	_dragging = false
	_swallow_up = false
	_release_snap()
	if on:
		for t in others:
			if t.get("active"): t.set_active(false)
	_sync_soil(on)

## El pozo (10c, panel 3 de docs/referencias/fase10): mientras se pone, el agua de abajo pintada en
## el suelo, como la fertilidad de Manor Lords (azul: hay agua; violeta: salobre). Al salir, vuelve
## lo que se veía.
func _sync_soil(on: bool) -> void:
	var water_view: bool = on and bool(Sites.BUILDINGS[tipo].get("pozo", false))
	if water_view and _soil_before < 0:
		_soil_before = SoilView.view
		SoilView.show(SoilView.WELL)
	elif not water_view and _soil_before >= 0:
		if SoilView.view == SoilView.WELL: SoilView.show(_soil_before)   # si eligieron otra en F8, queda esa
		_soil_before = -1

## Al irse (se carga otra partida con el pozo en la mano): el suelo no queda pintado (el revisor).
func _exit_tree() -> void:
	if _soil_before >= 0 and SoilView.view == SoilView.WELL: SoilView.show(_soil_before)
	_soil_before = -1

## ¿Se puede poner la obra ahí? (puro con los datos del mundo) "" si se puede; si no, por qué.
## `clearing`: el jugador (el clic y el fantasma): los árboles y las rocas de su lugar no la frenan, se
## marcan para talar al ponerla (6-dic, como Farthest Frontier). Sin él (las sondas y el jugador emulado),
## como siempre: un tronco adentro de su radio no deja.
func check(pos: Vector3, clearing := false) -> String:
	if sites:
		var locked := sites.build_locked(tipo)   # el ayuntamiento (8-dic): una segunda torre o el ayuntamiento repetido, aunque la herramienta ya esté prendida
		if locked != "": return locked
	var r: float = Sites.BUILDINGS[tipo].radio
	if Sites.BUILDINGS[tipo].get("nasa", false):   # la nasa (10-dic): en la orilla misma, con la trampa en el agua; solo el centro en seco
		if terrain.is_water(pos.x, pos.z): return "hay agua"
		if terrain.slope_deg(pos.x, pos.z) > MAX_SLOPE: return "mucha pendiente"
	else:
		for k in 9:
			var a := TAU * k / 8.0
			var q := pos + (Vector3(cos(a), 0.0, sin(a)) * r if k < 8 else Vector3.ZERO)
			if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
			if terrain.slope_deg(q.x, q.z) > MAX_SLOPE: return "mucha pendiente"
	for b in blocked:
		var c: Vector3 = b[0]
		if Vector2(c.x - pos.x, c.z - pos.z).length() < r + float(b[1]) + 0.5: return "pisa " + (String(b[2]) if b.size() > 2 else "el campamento")
	for s in sites.sites:
		if Sites.edge_dist(s, pos) < r + GAP_SITES: return "pisa un muro" if Walls.is_wall(String(s.tipo)) else "pisa otra obra"   # un muro, por su costado (7-dic)
	if fields and on_field(fields.fields, pos, r): return "pisa un campo"
	if roads and roads.near(pos, r + Roads.CLEAR): return "pisa un camino"
	if Sites.piles_on_water({"tipo": tipo, "pos": pos, "yaw": yaw}, terrain): return "su pila cae en el agua"
	if wildlife:   # ni en el territorio de los lobos ni junto a un revolcadero: nadie iría a levantarla (6-dic)
		var beast := wildlife.danger_place(pos, r + DANGER_MARGIN)
		if beast != "": return "es el territorio de los lobos: nadie iría" if beast == "lobo" else "hay un revolcadero de jabalí: nadie iría"
	var info: Dictionary = Sites.BUILDINGS[tipo]
	if info.get("nasa", false):   # la nasa (10-dic, Traps): en la orilla de un lago
		if harvest == null or harvest.lake_spot_near(pos, Traps.SHORE_M) < 0: return "lejos de un lago: la nasa va en la orilla de un lago"
	if info.has("costa") and harvest:   # la choza del pescador: su zona tiene que tener orilla (sin contar lo que ella misma tapa)
		var cover := Sites.cover_radius(tipo)
		var usable := harvest.ids_in(pos, float(info.zona), "pesca", Clock.day).filter(func(id): return Vector2(harvest.nodes[id].pos.x - pos.x, harvest.nodes[id].pos.z - pos.z).length() >= cover)
		if usable.size() < int(info.costa): return "lejos del agua: va en la costa"
	if info.get("rocas", false) or info.get("orilla", false):   # la cantera junto a las rocas; el barrero a la orilla de un lago (5.23)
		var rocks: int = harvest.ids_in(pos, Crafts.ROCKS_M, "roca", Clock.day).size() if harvest else 0
		var shore := false
		if info.get("orilla", false):
			for k in 24:
				var rr: float = [8.0, 15.0, Crafts.SHORE_M][k % 3]
				var a := float(k) * TAU / 24.0
				var q := pos + Vector3(cos(a), 0, sin(a)) * rr
				if terrain.layer_at("lake", q.x, q.z) > 0.2: shore = true
		var why := Crafts.place_why(tipo, rocks, shore)
		if why != "": return why
	if info.has("yacimiento") and not info.get("veta", false) and sites:   # la cantera y el barrero (7-dic, Deposits): no sobre un yacimiento agotado
		var yt := String(info.yacimiento)
		if sites.deposits.find(yt, pos, Deposits.radius(yt)) >= 0 and sites.deposits.find(yt, pos, Deposits.radius(yt), true) < 0:
			return "las rocas de acá ya se agotaron" if yt == "piedra" else "el barro de acá ya se agotó"
	if info.get("veta", false):   # la mina de hierro (7-dic, Deposits): junto a una veta a la que le quede algo
		if sites == null or sites.deposits.find("hierro", pos, Deposits.radius("hierro"), true) < 0: return "lejos de una veta de hierro: va junto a la roca con herrumbre"
	if info.get("pozo", false):   # el pozo (10c): donde hay agua dulce debajo
		var why := Sites.well_why_not(terrain.soil_at(pos.x, pos.z))
		if why != "": return why
	if info.get("mar", false):   # la salina (11d): en la orilla del mar, casi al nivel del agua
		var sea := ShorePlanner.salt_site(terrain, pos, r)
		if sea != "": return sea
		if ShorePlanner.sea_dir(terrain, pos, r) == Vector3.ZERO: return "con el mar de los dos lados: va en una orilla"   # no se sabe adónde va la compuerta
	if harvest and not clearing:
		for i in harvest.nodes.size():
			if harvest.gone.has(i) or harvest.nodes[i].tipo in ["bayas", "pesca"]: continue
			var c: Vector3 = harvest.nodes[i].pos
			if absf(c.x - pos.x) > r + 2.0 or absf(c.z - pos.z) > r + 2.0: continue
			if Vector2(c.x - pos.x, c.z - pos.z).length() < r + float(harvest.nodes[i].r): return "hay árboles o rocas: cosechalos primero"
	return ""

## Los árboles y las rocas que caen en la huella de la obra puesta acá (con el giro de ahora): lo que se
## marca para talar al ponerla (Sites.clearing_hit: la tierra pisada y sus pilas).
func clearing_at(pos: Vector3) -> Array:
	var out: Array = []
	if harvest == null: return out
	var reach: float = Sites.cover_radius(tipo) + Sites.CLEAR_MARGIN + 4.0   # lo que puede caer adentro (las pilas van afuera de la planta)
	for i in harvest.nodes.size():
		var n: Dictionary = harvest.nodes[i]
		if harvest.gone.has(i) or not n.tipo in ["arbol", "roca"]: continue
		var c: Vector3 = n.get("c", n.pos)
		if absf(c.x - pos.x) > reach or absf(c.z - pos.z) > reach: continue
		if Sites.clearing_hit(tipo, pos, yaw, c, float(n.get("r", 0.5))): out.append(i)
	return out

# ── El cementerio, trazado (11.5·4b) ──────────────────────────────────────────

func _tracing_kind() -> bool:
	return bool(Sites.BUILDINGS.get(tipo, {}).get("cementerio", false))

## El rectángulo de `a` a `b` girado `p_yaw` (puro), ajustado a la grilla de tumbas: {centro, columnas,
## filas, ancho, fondo}. Sin arrastrar (`a` y `b` casi iguales), uno de 6 × 2 con centro en `a`. El
## frente (la tranquera) mira a +Z del giro.
static func trace_from(a: Vector3, b: Vector3, p_yaw: float) -> Dictionary:
	var basis := Basis(Vector3.UP, p_yaw)
	var local := basis.inverse() * (b - a)
	var grid := Cemetery.grid_for(absf(local.x), absf(local.z)) if Vector2(local.x, local.z).length() > 1.5 else Vector2i(6, 2)
	var size := Cemetery.size_of(grid.x, grid.y)
	var center := a
	if Vector2(local.x, local.z).length() > 1.5:
		center = a + basis * Vector3(signf(local.x if local.x != 0.0 else 1.0) * size.x * 0.5, 0.0, signf(local.z if local.z != 0.0 else 1.0) * size.y * 0.5)
	return {"centro": center, "columnas": grid.x, "filas": grid.y, "ancho": size.x, "fondo": size.y}

## ¿Se puede trazar ahí? "" si se puede; si no, por qué. Se revisan puntos cada 1,5 m adentro y en el borde.
func check_trace(t: Dictionary) -> String:
	if sites:
		var locked := sites.build_locked(tipo)
		if locked != "": return locked
	if t.is_empty(): return "falta trazarlo"
	var c: Vector3 = t.centro
	var basis := Basis(Vector3.UP, yaw)
	var hw: float = float(t.ancho) * 0.5
	var hd: float = float(t.fondo) * 0.5
	var pts: Array = []
	var nx := int(ceil(float(t.ancho) / 1.5))
	var nz := int(ceil(float(t.fondo) / 1.5))
	for i in nx + 1:
		for j in nz + 1:
			pts.append(c + basis * Vector3(-hw + float(t.ancho) * i / nx, 0.0, -hd + float(t.fondo) * j / nz))
	for q in pts:
		if terrain.is_water(q.x, q.z) or terrain.layer_at("lake", q.x, q.z) > 0.2: return "hay agua"
		if terrain.slope_deg(q.x, q.z) > MAX_SLOPE: return "mucha pendiente"
		for bl in blocked:
			var bc: Vector3 = bl[0]
			if Vector2(bc.x - q.x, bc.z - q.z).length() < float(bl[1]) + 0.5: return "pisa " + (String(bl[2]) if bl.size() > 2 else "el campamento")
		for st in sites.sites:
			if Sites.edge_dist(st, q) < 1.0: return "pisa otra obra"
		if fields and on_field(fields.fields, q, 0.5): return "pisa un campo"
		if roads and roads.near(q, 0.75): return "pisa un camino"   # el cementerio tampoco (el revisor); los puntos van cada 1,5 m: ninguno queda a más de 1,1 m de otro
		if wildlife:   # tampoco el cementerio en guaridas o revolcaderos (fase 7 de Gemini)
			var beast := wildlife.danger_place(q, DANGER_MARGIN)
			if beast != "": return "es el territorio de los lobos: nadie iría" if beast == "lobo" else "hay un revolcadero de jabalí: nadie iría"
	if harvest:
		var inv := basis.inverse()
		var reach := Vector2(hw, hd).length()
		for i in harvest.nodes.size():
			var np: Vector3 = harvest.nodes[i].pos
			if absf(np.x - c.x) > reach + 2.0 or absf(np.z - c.z) > reach + 2.0: continue   # lejos: ni se gira (son miles, en cada cuadro)
			if harvest.gone.has(i) or harvest.nodes[i].tipo in ["bayas", "pesca"]: continue
			var loc: Vector3 = inv * (np - c)
			var r := float(harvest.nodes[i].r)
			if absf(loc.x) < hw + r and absf(loc.z) < hd + r: return "hay árboles o rocas: cosechalos primero"
	return ""

## Pone el cementerio trazado (lo usan el mouse y las sondas). Devuelve su id o -1.
func place_trace() -> int:
	why_not = check_trace(trace)
	if why_not != "": return -1
	var c: Vector3 = trace.centro
	var id := sites.place_cemetery(Vector3(c.x, terrain.ground_height(c.x, c.z), c.z), yaw, int(trace.columnas), int(trace.filas))
	var pide := Sites.pide_of(sites.get_site(id))
	Events.say("Obra puesta: cementerio de %d tumbas. Los peones le van a llevar %d piedras y %d de madera." % [Cemetery.capacity(int(trace.columnas), int(trace.filas)), int(pide.piedra), int(pide.madera)], "info")
	return id

func _trace_process() -> void:
	var t: Dictionary = trace
	if t.is_empty() and ghost_pos != Vector3.INF: t = trace_from(ghost_pos, ghost_pos, yaw)   # sin apretar: uno chico bajo el mouse
	if t.is_empty():
		_footprint.visible = false
		_plots.visible = false
		return
	var key := "%s|%.2f|%.2f|%.3f|%d" % [str(t.centro), float(t.ancho), float(t.fondo), yaw, sites.sites.size()]
	if key != _trace_key:   # revisarlo en cada cuadro costaba milisegundos con el mouse quieto
		_trace_key = key
		why_not = check_trace(t)
	valid = why_not == ""
	var c: Vector3 = t.centro
	var y := terrain.ground_height(c.x, c.z)
	(_footprint.mesh as PlaneMesh).size = Vector2(float(t.ancho), float(t.fondo))
	_footprint.material_override = _foot_ok if valid else _foot_bad
	_footprint.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, y + 0.05, c.z))
	_footprint.visible = true
	# Los lugares de tumba: un rectángulo por cada uno
	var im := _plots.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES, _foot_ok if valid else _foot_bad)
	var basis := Basis(Vector3.UP, yaw)
	for i in Cemetery.capacity(int(t.columnas), int(t.filas)):
		var pc := Cemetery.plot_local(int(t.columnas), int(t.filas), i)
		var hw := Cemetery.PLOT_W * 0.4
		var hd := Cemetery.PLOT_D * 0.42
		var corners := [Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, 0, hd), Vector3(-hw, 0, hd)]
		for k in 4:
			for q in [corners[k], corners[(k + 1) % 4]]:
				var w: Vector3 = c + basis * (pc + q)
				im.surface_add_vertex(Vector3(w.x, terrain.ground_height(w.x, w.z) + 0.08, w.z))
	im.surface_end()
	_plots.visible = true
	_hint.text = "%s · arrastrá para el tamaño · R gira · soltá para trazarlo · clic derecho sale%s" % [Cemetery.plan_text(int(t.columnas), int(t.filas)), "" if valid else " · NO: " + why_not]

## ¿Una obra de radio `r` en `pos` pisa algún campo? (puro; el revisor: se construía encima) La
## figura de cada campo contra el círculo de la obra, como Fields.check_quad con lo que estorba.
static func on_field(list: Array, pos: Vector3, r: float) -> bool:
	for f in list:
		if FieldShape.distance_to(Fields.outline(f), pos) < r + 0.5: return true
	return false

## La salina (11d) se gira sola: la compuerta (atrás, −Z local) hacia el mar más cerca, como en
## la referencia; la casilla y el rastrillo quedan del lado de tierra.
func _face_sea(pos: Vector3) -> void:
	if Sites.BUILDINGS[tipo].get("nasa", false) and harvest:   # la nasa (10-dic): de frente al lago, con su pila en tierra
		var i := harvest.lake_spot_near(pos, Traps.SHORE_M)
		if i >= 0:
			var d: Vector3 = (harvest.nodes[i].mira as Vector3) - pos
			if Vector2(d.x, d.z).length() > 0.01: yaw = atan2(d.x, d.z)
		return
	if not Sites.BUILDINGS[tipo].get("mar", false): return
	var to_sea := ShorePlanner.sea_dir(terrain, pos, float(Sites.BUILDINGS[tipo].radio))
	if to_sea != Vector3.ZERO: yaw = atan2(-to_sea.x, -to_sea.z)

## El imán a los caminos (puro): si el BORDE de la obra de radio `radius` puesta en `pos` queda a menos
## de `reach` m del borde de alguno de los `paths` (los puntos de cada camino; medido desde el centro,
## una obra de radio 5–6 m pisaba el camino antes de imantarse), devuelve {pos, yaw, punto, d}: dónde
## va la obra y con qué giro para que su puerta (el frente +Z, a radio + 0,7 del centro: Sites.door_of)
## mire al camino a `gap` m de su borde; `punto` es lo del camino más cerca de `pos` y `d`, la
## distancia de `pos` a su borde. {} si no hay camino tan cerca.
static func road_snap(pos: Vector3, radius: float, paths: Array, reach := SNAP_ROAD, gap := DOOR_GAP, yard := false) -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	var best_d := INF
	var best_q := Vector3.INF
	var side := Vector2.ZERO          # del camino hacia `pos`
	for path in paths:
		for i in range(1, path.size()):
			var a3: Vector3 = path[i - 1]
			var b3: Vector3 = path[i]
			var a := Vector2(a3.x, a3.z)
			var ab := Vector2(b3.x, b3.z) - a
			var l2 := ab.length_squared()
			if l2 < 1e-9: continue
			var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
			var q := a + ab * t
			var d := q.distance_to(p)
			if d >= best_d: continue
			best_d = d
			best_q = a3.lerp(b3, t)
			# Pasada la punta (o en un codo), el lado es hacia el mouse: con la normal del tramo la obra iba al
			# costado de la punta y, con el mouse sobre el eje, saltaba 11,8 m de un lado al otro (el revisor del 6-dic)
			if (t <= 0.0 or t >= 1.0) and d > 1e-4:
				side = (p - q) / d
			else:
				side = Vector2(-ab.y, ab.x).normalized()
				if side.dot(p - q) < 0.0: side = -side
	if best_q == Vector3.INF or best_d - Roads.HALF - radius > reach: return {}
	var to_road := Vector3(-side.x, 0.0, -side.y)
	var off := Roads.HALF + (radius + YARD_GAP if yard else gap + radius + 0.7)   # la casa con patio, con la cerca cerca del camino
	var at := Vector3(best_q.x, pos.y, best_q.z) - to_road * off
	return {"pos": at, "yaw": fposmod(atan2(to_road.x, to_road.z), TAU), "punto": best_q, "d": maxf(best_d - Roads.HALF, 0.0)}

## Dónde y con qué giro va la obra si el mouse está en `p`: el imán a los caminos (si hay uno cerca,
## no es la salina ni el cementerio y no se aprieta Ctrl/Cmd) cambia `yaw` y el lugar; al salir del
## imán vuelve el giro que eligió el jugador.
func _aim(p: Vector3) -> Vector3:
	var snap := {}
	if roads and not roads.roads.is_empty() and not _tracing_kind() and not Sites.BUILDINGS[tipo].get("mar", false) \
			and not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)):
		snap = road_snap(p, Sites.radius_of({"tipo": tipo}), roads.roads.map(func(r): return r.puntos), SNAP_ROAD, DOOR_GAP, Sites.BUILDINGS[tipo].has("puerta"))
	if not snap.is_empty() and terrain and sites:   # el imán suelta si su lugar no sirve y el del mouse sí
		var keep := yaw
		var fits := func(at: Vector3, a: float) -> bool:
			self.yaw = a   # check mira el giro (las pilas)
			return check(at, true) == ""
		if not snap_wins(p, snap, _free_yaw if snapped_road else yaw, fits): snap = {}
		yaw = keep   # el giro, como estaba: lo deja como corresponde lo de abajo
	if snap.is_empty():
		_release_snap()
		return p
	if not snapped_road:
		_free_yaw = yaw
		snapped_road = true
	yaw = float(snap.yaw)
	return snap.pos

## ¿Manda el imán? (puro): sí, salvo que su lugar no sirva y el del mouse sí (el revisor del 6-dic: entre
## dos caminos paralelos a 9 m la choza del medio entraba, pero imantada pisaba el otro camino de los dos
## lados y solo se ponía con Ctrl). Si no sirve ninguno, el imán, como antes. `fits(lugar, giro)`: ¿la obra
## entra ahí con ese giro? El del imán va con su giro; el del mouse, con el del jugador (`free_yaw`).
static func snap_wins(p: Vector3, snap: Dictionary, free_yaw: float, fits: Callable) -> bool:
	if snap.is_empty(): return false
	if bool(fits.call(snap.pos, float(snap.yaw))): return true
	return not bool(fits.call(p, free_yaw))

func _release_snap() -> void:
	if not snapped_road: return
	yaw = _free_yaw
	snapped_road = false

## El enganche del giro (puro): a menos de SNAP_ANGLE_TOL de un múltiplo de 45°, el giro queda justo
## en él; `free` (Alt o Ctrl apretado) no engancha. Devuelve el giro entre 0 y TAU.
static func hook_angle(a: float, free := false) -> float:
	a = fposmod(a, TAU)
	if free: return a
	var k := roundf(a / SNAP_ANGLE) * SNAP_ANGLE
	return fposmod(k, TAU) if absf(a - k) < SNAP_ANGLE_TOL else a

## El giro como lo dice el aviso (puro): "Giro 37°".
static func angle_text(a: float) -> String:
	return "Giro %d°" % (roundi(rad_to_deg(fposmod(a, TAU))) % 360)

## ¿Gira libre, sin el enganche a 45°? (Alt, Ctrl o Cmd apretados)
func _free_turn() -> bool:
	return Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)

## El ángulo recto que sigue a `a` (puro): R, después de girar libre, vuelve a la grilla de 90°.
static func next_right(a: float) -> float:
	return fposmod((floorf(fposmod(a, TAU) / (PI * 0.5) + 0.001) + 1.0) * PI * 0.5, TAU)

## Gira la obra `delta` (R: al ángulo recto que sigue; la rueda: 5°, con el enganche a 45° si `hook`). Con
## el imán mandando no se llama: ni la rueda ni la R la giran (el revisor del 6-dic).
func _turn(delta: float, hook := false) -> void:
	yaw = hook_angle(yaw + delta, not hook or _free_turn())

## Pone la obra en `pos` si se puede (lo usan el mouse y las sondas). Devuelve su id o -1.
## `clear`: la pone el jugador: lo que tapa su lugar queda marcado para talar y la obra espera (6-dic).
## Lejos de donde vive la gente (la recomendación de la auditoría del cazador, 6-dic, decidida por el usuario): donde
## se trabaja (el edificio, o el centro de su zona: el cazador caza ahí) a más de FAR_WORK_M del campamento y de toda
## casa terminada, y sus trabajadores pierden
## horas caminando a comer, tomar y dormir (el cazador con la cabaña a 130 m cazaba un ciervo en tres días). Avisa,
## no prohíbe. "" si está cerca o no tiene trabajadores (puro).
const FAR_WORK_M: float = 70.0
static func far_text(tipo: String, at: Vector3, lived: Array) -> String:
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	if int(info.get("puestos", 0)) <= 0 or lived.is_empty() or tipo in Jobs.LAST: return ""   # el depósito: su gente es lo último que se pone (la tanda de almacenes); lo cosechado llega igual
	var best := INF
	for q in lived: best = minf(best, Vector2((q as Vector3).x - at.x, (q as Vector3).z - at.z).length())
	if best <= FAR_WORK_M: return ""
	return " · LEJOS: a %d m de donde vive la gente; sus trabajadores van a perder horas caminando a comer, tomar y dormir: poné una choza al lado, el que trabaja lejos se muda solo a la casa más cerca de su trabajo" % roundi(best)

## Donde vive la gente: el campamento y las casas terminadas.
func _where_people_live() -> Array:
	var out: Array = []
	if terrain: out.append(terrain.spawn)
	if sites:
		for s in sites.sites:
			if Sites.is_home(s) and String(s.estado) == "lista": out.append(s.pos)
	return out

func place_at(pos: Vector3, clear := false) -> int:
	_face_sea(pos)
	why_not = check(pos, clear)
	if why_not != "": return -1
	var cut: Array = clearing_at(pos) if clear else []
	var id := sites.place(tipo, Vector3(pos.x, terrain.ground_height(pos.x, pos.z), pos.z), yaw)
	var msg := "Obra puesta: %s. Los peones le van a llevar %s." % [Sites.BUILDINGS[tipo].nombre, _needs_text()]
	if Sites.BUILDINGS[tipo].get("caza", false) and wildlife:   # la zona del cazador, sobre el manchón más cerca (la auditoría del 6-dic)
		var z := Hunting.auto_zone(pos, float(Sites.BUILDINGS[tipo].zona), wildlife, Sites.ZONE_MOVE_MAX)
		if Vector2(z.x - pos.x, z.z - pos.z).length() > 1.0:
			sites.set_zone(id, z)
			msg += " Su zona de caza va sobre el manchón de ciervos más cerca (se mueve con «Mover la zona de trabajo»)."
	if not cut.is_empty():
		var mine: Array = cut.filter(func(i): return not harvest.marked.has(i))
		harvest.mark(cut, true)
		sites.set_clearing(id, cut, mine)
		msg += " %s en su lugar: %s para talar; se levanta cuando esté limpio." % ["Un árbol o roca" if cut.size() == 1 else "%d árboles o rocas" % cut.size(), "queda marcado" if cut.size() == 1 else "quedan marcados"]
	Events.say(msg, "info")
	var site_now: Dictionary = sites.get_site(id)
	var far := far_text(tipo, Sites.zone_center(site_now) if Sites.BUILDINGS[tipo].has("zona") else pos, _where_people_live())
	if far != "":
		var who := Sites.named(tipo)
		Events.say("%s queda lejos%s." % [who.substr(0, 1).to_upper() + who.substr(1), far.substr(far.find(":"))], "warning")   # sin capitalize: en Godot pone mayúscula a cada palabra
	return id

func _needs_text() -> String:
	var parts: PackedStringArray = []
	for k in Sites.BUILDINGS[tipo].pide:
		parts.append("%d %s" % [Sites.BUILDINGS[tipo].pide[k], Stocks.catalog(k).get("nombre", k)])
	return ", ".join(parts)

func _ground_under_mouse(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		for o in OPTIONS:
			if int(o[2]) != KEY_NONE and event.keycode == o[2]:
				set_active(not (active and tipo == o[0]), o[0])
				get_viewport().set_input_as_handled()
				return
		if active and event.keycode == KEY_R:
			if snapped_road: pass   # pegada al camino no gira: el giro es el del imán y no se veía nada (el revisor del 6-dic); Ctrl la suelta
			elif _tracing_kind(): _turn(CEMETERY_STEP)   # el cementerio, de a 15°
			else: _turn(next_right(yaw) - yaw)   # R deja ángulos rectos (37° → 90°)
			get_viewport().set_input_as_handled()
		elif active and event.keycode == KEY_ESCAPE:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if not active: return
	if _tracing_kind() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:   # el cementerio: apretar, arrastrar, soltar
		var p := _ground_under_mouse(event.position)
		if event.pressed:
			trace_anchor = p
			trace = trace_from(trace_anchor, p, yaw) if p != Vector3.INF else {}
		elif trace_anchor != Vector3.INF:
			if p != Vector3.INF: trace = trace_from(trace_anchor, p, yaw)
			if place_trace() >= 0: set_active(false)
			else: Events.say("Acá no se puede: " + why_not + ".", "warning")
			trace_anchor = Vector3.INF
			trace = {}   # el rectángulo vuelve a seguir al mouse (quedaba clavado donde se soltó: el revisor)
			_trace_key = ""
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _press_at != Vector3.INF:   # el clic apretado y arrastrar en horizontal: gira libre donde se apretó (Manor Lords)
			var dx: float = event.position.x - _press_x
			if _dragging or absf(dx) > DRAG_PX:
				_dragging = true
				snapped_road = false   # girar a mano suelta el imán (la obra queda donde estaba)
				yaw = hook_angle(_press_yaw + dx * DRAG_RAD_PX, _free_turn())   # cerca de 45°, 90°… se engancha
			return
		ghost_pos = _ground_under_mouse(event.position)
		if trace_anchor != Vector3.INF and ghost_pos != Vector3.INF: trace = trace_from(trace_anchor, ghost_pos, yaw)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _press_at != Vector3.INF:
		var at := _press_at   # se suelta: la obra va donde se apretó, con el giro que quedó (el clic simple, como antes)
		_press_at = Vector3.INF
		_dragging = false
		if place_at(at, true) >= 0: set_active(false)   # el jugador: lo que tapa su lugar se marca para talar (6-dic)
		else: Events.say("Acá no se puede: " + why_not + ".", "warning")
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _swallow_up:
		_swallow_up = false   # el izquierdo que quedó apretado al cancelar: soltarlo no pone ni selecciona nada
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:   # la rueda: _input (gira la obra)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if _press_at != Vector3.INF:   # apretado: el derecho cancela el giro a mano (vuelve el giro y el imán de antes)
				_press_at = Vector3.INF
				_dragging = false
				yaw = _press_yaw
				snapped_road = _press_snapped
				_swallow_up = true
			else: set_active(false)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var p := _ground_under_mouse(event.position)
			if p != Vector3.INF:
				_press_at = _aim(p)   # el imán, como el fantasma
				_press_x = event.position.x
				_press_yaw = yaw
				_press_snapped = snapped_road
				_swallow_up = false
				_dragging = false
		get_viewport().set_input_as_handled()

## La rueda, mientras se pone una obra, la gira de a 5° y no hace zoom (se toma en _input, antes que la
## cámara, que la escucha en _unhandled_input). La salina se gira sola: ahí la rueda sigue siendo zoom.
## Pegada al camino tampoco gira y es zoom: el giro es el del imán, y girar el del jugador sin que se viera
## nada parecía la rueda muerta (el revisor del 6-dic). El cementerio, de a 15° como la R (su aviso lo dice).
func _input(event: InputEvent) -> void:
	if not active or not (event is InputEventMouseButton) or not event.pressed: return
	if event.button_index != MOUSE_BUTTON_WHEEL_UP and event.button_index != MOUSE_BUTTON_WHEEL_DOWN: return
	if Sites.BUILDINGS[tipo].get("mar", false) or snapped_road: return
	var dir := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
	if _tracing_kind(): _turn(CEMETERY_STEP * dir)
	else: _turn(TURN_STEP * dir, true)
	get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if active and _tracing_kind():
		_trace_process()
		return
	if not active or _ghost == null: return
	if ghost_pos == Vector3.INF:
		_ghost.visible = false
		_footprint.visible = false
		_zone.hide_ring()
		_reach2.hide_ring()
		return
	var at := _press_at if _press_at != Vector3.INF else _aim(ghost_pos)   # el imán a los caminos: el fantasma va donde iría la obra
	_face_sea(at)
	why_not = check(at, true)
	valid = why_not == ""
	var cut_n: int = clearing_at(at).size() if valid else 0
	_ghost.visible = true
	_ghost.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, terrain.ground_height(at.x, at.z) + 0.02, at.z))
	for mi in _ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _ok_mat if valid else _bad_mat
	# La huella: el rectángulo que ocupa (el del corral, o el del radio)
	var info: Dictionary = Sites.BUILDINGS[tipo]
	var size := Vector2(float(info.get("ancho", info.radio * 2.0)) + 0.4, float(info.get("fondo", info.radio * 2.0)) + 0.4)
	(_footprint.mesh as PlaneMesh).size = size
	_footprint.material_override = _foot_ok if valid else _foot_bad
	_footprint.visible = true
	_footprint.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, terrain.ground_height(at.x, at.z) + 0.05, at.z))
	var work_at := at   # donde trabajan: la zona, si tiene (para el aviso de lejos)
	if info.has("zona"):   # la zona y lo que va a juntar (como el fantasma de Farthest Frontier)
		var c := at.snapped(Vector3.ONE * 0.5)
		var marks: Array = []
		if info.get("caza", false):   # el cazador (12b): las presas que va a tener, con la zona donde va a quedar (sobre el manchón más cerca)
			c = Hunting.auto_zone(c, float(info.zona), wildlife, Sites.ZONE_MOVE_MAX).snapped(Vector3.ONE * 0.5)
			work_at = c
			if wildlife: marks = SiteCard.prey_marks(wildlife, c, float(info.zona))
		elif harvest:
			if c != _marks_c or tipo != _marks_tipo:   # los medallones, solo si la zona se movió (12-dic: buscar cada cuadro no hace falta)
				_marks_c = c
				_marks_tipo = tipo
				_marks_cache = []
				for id in harvest.ids_in(c, float(info.zona), String(info.cosecha), Clock.day): _marks_cache.append([harvest.mark_pos(id), harvest.nodes[id].tipo])
			marks = _marks_cache
		_zone.show_at(c, float(info.zona), terrain, valid, marks)
	elif info.get("mercado", false):   # el puesto (10·4c): su radio y un canasto sobre cada casa que va a abastecer
		var c := at.snapped(Vector3.ONE * 0.5)
		_zone.show_at(c, Market.RADIUS, terrain, valid, Market.homes_near(sites, c).map(func(h): return [h.pos, "casa"]))
	elif not Storage.reach_of(tipo).is_empty():   # el almacén, el granero y el depósito (la tanda de almacenes): hasta dónde va a buscar su gente
		var c := at.snapped(Vector3.ONE * 0.5)
		var reach := Storage.reach_of(tipo)
		_zone.show_at(c, float(reach[0]), terrain, valid)
		if reach.size() > 1: _reach2.show_at(c, float(reach[1]), terrain, valid)
	else: _zone.hide_ring()
	if Storage.reach_of(tipo).size() < 2: _reach2.hide_ring()
	var turn := "se gira sola hacia el mar" if Sites.BUILDINGS[tipo].get("mar", false) else (SNAPPED_TEXT if snapped_road else "%s · rueda 5° · R 90° · clic apretado y arrastrar gira" % angle_text(yaw))   # corto: con "NO: …" y lo de talar se salía de la pantalla   # la salina (11d): la compuerta, siempre al agua
	if _dragging and not Sites.BUILDINGS[tipo].get("mar", false): turn = "%s · soltá para ponerla · clic derecho cancela el giro (Alt: sin enganche a 45°)" % angle_text(yaw)   # la guía del giro (Manor Lords)
	if Sites.BUILDINGS[tipo].get("pozo", false): turn = "azul: hay agua debajo · violeta: salobre · " + turn   # 10c
	var warns: Array = []   # abajo, en su renglón: lo que importa no se va por el borde (la partida jugada del 10-dic)
	if not valid: warns.append("NO: " + why_not)
	if cut_n > 0: warns.append("%s para talar" % ("1 árbol o roca" if cut_n == 1 else "%d árboles o rocas" % cut_n))
	warns.append(far_text(tipo, work_at, _where_people_live()))
	_hint.text = hint_text("%s (pide %s) · %s%s" % [UIStyle.first_upper(String(Sites.BUILDINGS[tipo].nombre)), _needs_text(), turn, "" if _dragging else " · clic pone la obra · clic derecho sale"], warns)   # arrastrando, el derecho cancela el giro (no sale)

## La ayuda de construir (puro): los controles arriba y, en un renglón aparte, lo que el jugador tiene que leer ("NO:
## …", lo que hay que talar, "LEJOS: …"). Todo en una línea se salía de la pantalla y se perdía justo el aviso: "…clic
## derecho sale · LEJOS: a 71 m de donde vive la ge" (la partida jugada del 10-dic).
static func hint_text(controls: String, warns: Array) -> String:
	var shown: PackedStringArray = []
	for w in warns:
		var t := String(w).trim_prefix(" · ").strip_edges()
		if t != "": shown.append(t)
	return controls if shown.is_empty() else controls + "\n" + " · ".join(shown)

func _build() -> void:
	# Los botones los pone la barra de herramientas (Toolbar: la barra de construir y su hoja); acá, la ayuda
	_hint = Label.new()
	_hint.name = "AyudaConstruir"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -380.0
	_hint.offset_right = 380.0
	_hint.offset_top = TopBar.BAR_H + 18.0   # debajo de la barra de arriba (la tapaba: el revisor, 8.2)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # el "LEJOS" largo baja de renglón en vez de salirse (10-dic)
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", VillagerCard.INK)
	var hb := StyleBoxFlat.new()
	hb.bg_color = VillagerCard.PAPER
	hb.border_color = VillagerCard.WOOD
	hb.set_border_width_all(2)
	hb.set_corner_radius_all(4)
	hb.set_content_margin_all(8)
	_hint.add_theme_stylebox_override("normal", hb)
	_hint.visible = false
	add_child(_hint)
