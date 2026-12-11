class_name SitesView
extends Node3D
## Dibuja las obras (paso 9.2): mientras se junta el material, las estacas con la soga
## (`obra.glb`) y el material que ya llegó apilado al lado; cuando la levantan, se levanta de
## ABAJO HACIA ARRIBA (rise.gdshader): primero el armazón, pieza a pieza desde las soleras
## hasta la cumbrera, y en la segunda mitad la choza se va llenando adentro del armazón (las
## paredes, después el techo). Terminada, el edificio entero. Antes el armazón crecía
## aplastado (escala en y) y el techo aparecía chato en el suelo. Lee `Sites`; no decide nada.

const MODELS := "res://assets/buildings/salmar/%s.glb"
const RISE := preload("res://src/world/shaders/rise.gdshader")
const FRAME_UNTIL: float = 0.5     ## con armazón: hasta acá sube el armazón; después, el edificio adentro

var sites: Sites = null
var _nodes := {}                   ## id → {marker, building, stack}
var air_now: Callable = Callable() ## la temperatura del aire (PeopleSim), para el aviso de frío
var _cold: MultiMeshInstance3D = null   ## el medallón azul con el copo sobre la casa sin leña (GDD)
var _cold_t := 0.0
var cold_shown: Array = []          ## los ids que lo tienen (para las sondas)
var tear_shown: Array = []          ## las marcadas para demoler (8-dic): el medallón rojo de la maza y la barreta (para las sondas)
var _status: MultiMeshInstance3D = null   ## el cartel de estado (10-dic, SiteStatus): lleno, no llegan, sin gente, sin insumo, parado
var status := {}                    ## id → estado, lo que calculó Main la última hora (set_status)
var status_shown := {}              ## id → estado de los que se ven ahora (sin los que llevan el del frío o el de demoler; para las sondas)
var _status_top := {}               ## id → la altura de su cartel (arriba del techo; se rehace con refresh)
const COLD_BELOW: float = PeopleBalance.HOME_COLD_C   ## con el aire bajo esto, la casa sin leña lo muestra (el mismo umbral que el aviso y el panel)
const COLD_AT: float = 5.3          ## la altura del medallón: apenas arriba de la cumbrera (la línea de puntos baja al techo)
var night_now: Callable = Callable()   ## cuánto es de noche (0 … 1: Atmosphere.night_amount), para la ventana y su luz
var stocks: Stocks = null           ## las pilas (la ropa del puesto de paños, 5.51)
var pile_of: Callable = Callable()  ## (obra, tipo) → cuánto hay en su pila: el secadero del cazador (12b) se llena con la carne, la huerta de la curandera (12d) con las hierbas
var harvest: Harvest = null         ## los lugares de pesca (para el muelle de la choza del pescador, 11b)
var terrain: TerrainData = null
var _piers := {}                    ## choza del pescador → {node, spot}: su muelle (place_piers)
const WINDOW_LIGHT := Vector3(3.5, 0.95, 0.0)   ## la luz del fuego que sale por la ventana (la choza la tiene en +X): afuera y baja, para que caiga en la nieve (pegada a la pared solo encendía los troncos)
const FIRE_LIGHT: float = 3.2       ## su fuerza de noche: la noche azul (NightGrade) solo deja cálido lo brillante y saturado; con más, el centro se quemaba a blanco y quedaba un anillo
const FIRE_COLOR := Color(1.0, 0.45, 0.14)   ## naranja de fuego, saturado (uno pálido salía celeste de noche)
const GLOW_DAY: float = 0.5         ## el brillo de la ventana encendida de día …
const GLOW_NIGHT: float = 2.4       ## … y de noche: brillante y naranja (blanco quemado, la noche lo teñía de celeste)

func setup(p_sites: Sites) -> void:
	sites = p_sites
	sites.changed.connect(refresh)
	sites.pantry_changed.connect(func(id: int):   # lo que guarda el puesto de mercado se ve (10·4a)
		if _nodes.has(id) and Market.is_stall(sites.get_site(id)): refresh(id))
	sites.removed.connect(func(id: int):
		if _nodes.has(id):
			(_nodes[id].root as Node).queue_free()
			_nodes.erase(id))
	for s in sites.sites: refresh(s.id)
	_cold = MultiMeshInstance3D.new()
	_cold.name = "CasasSinLena"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 2.4)
	quad.center_offset = Vector3(0.0, -0.7, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://src/ui/harvest_mark.gdshader")
	if ResourceLoader.exists(Toolbar.ICONS % "cold"): sm.set_shader_parameter("tex_cold", load(Toolbar.ICONS % "cold"))   # el copo grueso de la referencia
	if ResourceLoader.exists(Toolbar.ICONS % "demolish"): sm.set_shader_parameter("tex_demolish", load(Toolbar.ICONS % "demolish"))   # demoler (8-dic)
	quad.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	_cold.multimesh = mm
	_cold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cold.custom_aabb = AABB(Vector3(-10, -50, -10), Vector3(4000, 300, 4000))
	add_child(_cold)
	_status = _make_status_marks()
	add_child(_status)

## A qué alto va el medallón de demoler: arriba del techo de lo que queda en pie (y nunca más bajo que el del frío).
func _tear_at(id: int) -> float:
	var e: Dictionary = _nodes.get(id, {})
	var b: Node3D = e.get("building")
	if b == null: return COLD_AT
	return maxf(_top_of(b.find_children("*", "MeshInstance3D", true, false)) + 0.9, COLD_AT)

## El aviso de frío sobre cada casa terminada sin leña, cuando hace frío (cada medio segundo).
func _process(delta: float) -> void:
	_swing_bells(delta)
	_cold_t -= delta
	if _cold_t > 0.0 or _cold == null: return
	_cold_t = 0.5
	var air: float = air_now.call() if air_now.is_valid() else 15.0
	cold_shown.clear()
	if air < COLD_BELOW:
		for s in sites.sites:
			if Sites.is_home(s) and Sites.heat_of(s) <= 0.0 and sites.lived(int(s.id)): cold_shown.append(s.id)
	tear_shown.clear()
	for s in sites.sites:
		if Sites.demolishing(s):
			tear_shown.append(s.id)
			cold_shown.erase(s.id)   # la que se demuele lleva su medallón, no el del frío
	var mm := _cold.multimesh
	var want_mm := cold_shown.size() + tear_shown.size()
	if mm.instance_count != want_mm: mm.instance_count = want_mm
	var all: Array = cold_shown + tear_shown
	for i in all.size():
		var s := sites.get_site(all[i])
		var tear := i >= cold_shown.size()
		mm.set_instance_transform(i, Transform3D(Basis(), s.pos + Vector3.UP * (_tear_at(int(s.id)) if tear else COLD_AT)))
		mm.set_instance_custom_data(i, Color(6.0 if tear else 3.0, 0, 0, 0))
	_show_status()
	# Cada casa (panel 4 de la referencia): la escarcha de la fría, la ventana y la luz de la que tiene fuego
	var night: float = night_now.call() if night_now.is_valid() else 0.0
	for id in _nodes:
		var e: Dictionary = _nodes[id]
		var s := sites.get_site(id)
		if e.has("ponds"): _show_ponds(e.ponds, s)   # las salinas (11d): cada estanque según la sal
		var info_s: Dictionary = Sites.BUILDINGS[s.tipo]
		var shown_kind := "carne" if bool(info_s.get("caza", false)) else ("hierbas" if bool(info_s.get("cura", false)) else "")
		if shown_kind != "" and e.get("building") != null:   # el secadero del cazador (12b) y la huerta de la curandera (12d), según su pila
			if not e.has("niveles"): e["niveles"] = stall_levels(e.building)
			var have: int = int(pile_of.call(s, shown_kind)) if pile_of.is_valid() and String(s.estado) == "lista" else 0
			var full: int = int(Stocks.catalog(shown_kind).get("lleno", 12))
			if shown_kind == "hierbas" and String(s.estado) == "lista": have = maxi(have, 1) if Healing.herbs_grow(GameClock.season_of(Clock.day)) else 0   # la huerta crece aunque la pila esté vacía; en invierno, pelada (aunque haya hierbas guardadas: el revisor)
			show_levels(e.niveles, {shown_kind: have}, {shown_kind: full})
		if e.has("smoke") and info_s.has("humo"): (e.smoke as CPUParticles3D).emitting = smokes(s, int(sites.staffed.get(int(id), 0)) > 0)   # el ahumadero y la carbonera (7-dic)
		if bool(info_s.get("secadero", false)) and e.get("building") != null and String(s.estado) == "lista": _show_drying(e, s)   # el secadero (10-dic): lo colgado
		if bool(info_s.get("nasa", false)) and e.get("building") != null and String(s.estado) == "lista": _show_trap(e, s)   # la nasa (10-dic): hundida o rota
		if bool(info_s.get("carbonera", false)) and e.get("building") != null and String(s.estado) == "lista": _show_charcoal(e, s)   # la carbonera (7-dic): la etapa del montículo
		if not Sites.is_home(s): continue
		var lived := sites.lived(int(id))
		var lit := Sites.heat_of(s) > 0.0 and lived   # una casa vacía no prende el fuego (tampoco quema)
		var c := SnowCover.cold_toward(float(e.get("cold", 0.0)), Sites.heat_of(s) <= 0.0 and lived, air, COLD_BELOW, 0.5)
		if c != float(e.get("cold", 0.0)):
			e["cold"] = c
			SnowCover.set_cold(e.get("snowed", []), c)
		if e.get("luz") != null:
			(e.luz as Node3D).visible = lit
			var mi := e.luz as MeshInstance3D
			var mat := mi.get_active_material(0) as BaseMaterial3D
			if mat:   # compartido: lo mismo en todas
				mat.emission = FIRE_COLOR
				mat.albedo_color = FIRE_COLOR
				mat.emission_energy_multiplier = lerpf(GLOW_DAY, GLOW_NIGHT, night)
		if e.get("light") != null:
			(e.light as OmniLight3D).visible = lit and night > 0.05
			(e.light as OmniLight3D).light_energy = FIRE_LIGHT * night
		if e.has("smoke"): (e.smoke as CPUParticles3D).emitting = lit

func refresh(id: int) -> void:
	_status_top.erase(id)   # cambió el edificio: su cartel vuelve a medir el techo
	var s := sites.get_site(id)
	if s.is_empty(): return
	if not _nodes.has(id):
		var root := Node3D.new()
		root.name = "Obra_%d" % id
		add_child(root)
		var frame_model: String = Sites.BUILDINGS[s.tipo].get("armazon", "")
		_nodes[id] = {"root": root, "marker": _load("obra", root), "building": _load(Sites.model_for(s), root), "stack": _load("pila_madera", root),
			"frame": _load(frame_model, root) if frame_model != "" else null, "dirt": _dirt(root, s.tipo), "modelo": Sites.model_for(s)}   # el modelo con que nació (si no, el puesto nuevo se cargaba dos veces: el revisor)
	var e: Dictionary = _nodes[id]
	if (String(s.tipo) in ["choza", TownHall.TIPO] or s.has("rubro")) and String(e.get("modelo", Sites.model_of(s.tipo))) != Sites.model_for(s):   # y el ayuntamiento que sube de nivel (8-dic)   # la casa que crece (5.23) o el puesto que cambió de rubro (5.51): su modelo nuevo
		if e.building: (e.building as Node).queue_free()
		e.building = _load(Sites.model_for(s), e.root)
		e["modelo"] = Sites.model_for(s)
		for k in ["luz", "snowed", "cold", "andamio", "rise_building", "rise_building_on", "niveles"]: e.erase(k)   # niveles: el puesto que cambió de rubro; cold: la escarcha vuelve a empezar sobre el modelo nuevo (los revisores)
	if not e.has("luz"):   # la ventana encendida (solo las casas la tienen): apagada desde el principio, también mientras se levanta
		e["luz"] = (e.building as Node3D).find_child("Luz", true, false) if e.building else null
		if e.luz != null: (e.luz as Node3D).visible = false
	var root: Node3D = e.root
	root.transform = Transform3D(Basis(Vector3.UP, float(s.yaw)), s.pos)
	var p := sites.progress(id)
	var done: bool = s.estado == "lista"
	(e.marker as Node3D).visible = not done
	# Levantándose, de abajo hacia arriba: con armazón, primero el armazón y después el edificio
	# adentro; sin armazón, el edificio solo. Terminado: el edificio, con sus materiales.
	var b: Node3D = e.building
	var f: Node3D = e.get("frame")
	if f:
		f.visible = not done and p > 0.0
		if f.visible: _cut(f, e, "rise_frame", rise_height(p / FRAME_UNTIL))
		b.visible = done or p > FRAME_UNTIL
		if b.visible: _cut(b, e, "rise_building", 1.0 if done else rise_height((p - FRAME_UNTIL) / (1.0 - FRAME_UNTIL)))
	else:
		b.visible = done or p > 0.0
		if b.visible: _cut(b, e, "rise_building", 1.0 if done else rise_height(p))
	if done and b and b.visible and Sites.demolishing(s):   # la desarman (8-dic): baja de arriba hacia abajo, al revés de como se levantó
		_cut(b, e, "rise_building", rise_height(1.0 - float(s.demoler) / Sites.demolish_work(s)))
	# El material que ya llegó, apilado adelante (se va gastando a medida que se levanta)
	var want: int = int(Sites.pide_of(s).get("madera", 0))
	var got: int = int(s.llego.get("madera", 0))
	var left := 0.0 if done or want == 0 else float(got) / float(want) * (1.0 - p)
	if s.has("mejora"):   # la mejora de una casa (5.23): lo que le llevan, apilado adelante, y se gasta a medida que se trabaja
		var asks := Sites.asks_of(s)
		var w := 0
		var g := 0
		for k in asks:
			w += int(asks[k])
			g += int(Sites.got_of(s).get(k, 0))
		left = 0.0 if w == 0 else float(g) / float(w) * (1.0 - p)
	if Sites.BUILDINGS[s.tipo].has("salina") and not e.has("ponds"):   # los estanques de la salina (11d)
		e["ponds"] = pond_faces(b)
	if e.has("ponds"): _show_ponds(e.ponds, s)
	if done and not e.has("snowed"):   # terminado: la nieve encima (11a), menos a la luz de la ventana
		e["snowed"] = SnowCover.dress(b, PackedStringArray(["Luz"]))
		for pond in e.get("ponds", []):   # los estanques se congelan, no se nievan (11d)
			for k in pond: (pond[k] as GeometryInstance3D).set_instance_shader_parameter("ice", 1.0)
	if done and Sites.BUILDINGS[s.tipo].has("camas") and not e.has("light"):   # la casa: la luz del fuego de noche
		var l := OmniLight3D.new()
		l.name = "LuzDelFuego"
		l.position = WINDOW_LIGHT
		l.light_color = FIRE_COLOR
		l.omni_range = 4.2
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.visible = false
		root.add_child(l)
		e["light"] = l
	if e.get("luz") != null: (e.luz as Node3D).visible = done and Sites.heat_of(s) > 0.0
	if done and Sites.BUILDINGS[s.tipo].has("camas") and not e.has("smoke"):
		e["smoke"] = _smoke(root)
	if done and Sites.BUILDINGS[s.tipo].has("humo") and not e.has("smoke"):   # el ahumadero (7-dic): su chimenea
		e["smoke"] = _smoke(root, Sites.BUILDINGS[s.tipo].humo)
	if e.has("smoke"):   # la chimenea humea solo si hay fuego: leña y gente (GDD: el estado de una casa se lee sin abrir un panel)
		if Sites.BUILDINGS[s.tipo].has("humo"): (e.smoke as CPUParticles3D).emitting = smokes(s, int(sites.staffed.get(int(id), 0)) > 0)   # el ahumadero y la carbonera (7-dic)
		else: (e.smoke as CPUParticles3D).emitting = Sites.heat_of(s) > 0.0 and sites.lived(int(id))
	if bool(Sites.BUILDINGS[s.tipo].get("carbonera", false)) and done and e.get("building") != null: _show_charcoal(e, s)   # la etapa del montículo, en cuanto cambia (7-dic)
	if bool(Sites.BUILDINGS[s.tipo].get("veta", false)) and e.get("building") != null: _show_mine(e, s, done)   # la mina agotada (7-dic)
	if bool(Sites.BUILDINGS[s.tipo].get("fosa", false)) and b:   # la fosa común (11.5·4b'): la tierra sube con los cuerpos; llena, tapada
		var lv := Market.level(int(s.get("cuerpos", 0)), Sites.FOSA_CAP) if done else 0
		var full: bool = done and int(s.get("cuerpos", 0)) >= Sites.FOSA_CAP
		for k in 3:
			var n: Node3D = b.find_child("Lleno_%d" % (k + 1), true, false)
			if n: n.visible = k < lv and not full
		var cover: Node3D = b.find_child("Tapada", true, false)
		if cover: cover.visible = full
	if bool(Sites.BUILDINGS[s.tipo].get("mercado", false)):   # el puesto: casi vacío, a medias o lleno, cada cosa (panel 1 de la referencia)
		if not e.has("niveles"): e["niveles"] = stall_levels(b)
		var shown: Dictionary = Market.have(s) if done else {}
		var caps: Dictionary = Market.caps(s)
		if s.has("rubro") and done:   # el mercado por área (5.51): la leña y el carbón por separado, y la ropa de sus pilas
			shown = {"comida": Sites.pantry_total(s), "leña": int(floor(Sites.firewood_of(s))), "carbon": int(floor(Sites.charcoal_of(s))), "ropa": 0}
			caps["carbon"] = caps.get("leña", 0)
			caps["ropa"] = Market.CLOTHES_CAP * Marketplace.CLOTHES.size()
			if stocks:   # sus pilas (el revisor: la pila más cerca de cada cosa podía ser otra)
				for i in Market.clothes_piles(s, stocks).values(): shown["ropa"] = int(shown["ropa"]) + int(stocks.piles[i].n)
		show_levels(e.niveles, shown, caps)   # en obra, sin nada (se levantaba con la mercadería puesta)
	if not e.has("andamio"): e["andamio"] = b.find_children("Andamio*", "Node3D", true, false) if b else []
	for n in e.andamio: (n as Node3D).visible = not done   # la escalera y las tablas sueltas, solo mientras se levanta (salmar_obras.py "Andamio": el paso 3 del panel 2 del puesto)
	var st: Node3D = e.stack
	st.visible = left > 0.01
	var stack_at := Vector3(0.0, 0.0, 3.4)
	if bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)):   # afuera, a los costados de la tranquera: adentro caían entre las tumbas
		var front := float(s.get("fondo", Sites.BUILDINGS.cementerio.fondo)) * 0.5 + 1.1
		stack_at = Vector3(Cemetery.GATE_W * 0.5 + 1.4, 0.0, front)
		(e.marker as Node3D).position = Vector3(-Cemetery.GATE_W * 0.5 - 1.2, 0.0, front)
	if bool(Sites.BUILDINGS[s.tipo].get("mercado_area", false)):   # el mercado (7-dic): sin el cartel de una casa (sus estacas marcan la obra)
		(e.marker as Node3D).visible = false
	if bool(Sites.BUILDINGS[s.tipo].get("muro", false)):   # la empalizada (7-dic): el material al costado; sin el cartel de soga de una casa (la zanja ya marca la obra)
		stack_at = Vector3(0.0, 0.0, 2.2)
		(e.marker as Node3D).visible = false
	st.transform = Transform3D(Basis.from_scale(Vector3(0.6, maxf(left, 0.05), 0.6)), stack_at)

## Las partes del puesto que se prenden según lo que guarda (salmar_obras.py: "Nivel_<cosa>_<1..3>"):
## {"comida": [n1, n2, n3], "lena": …, "agua": …}.
static func stall_levels(model: Node3D) -> Dictionary:
	var out := {}
	if model == null: return out
	for n in model.find_children("Nivel_*", "Node3D", true, false):
		var parts := String(n.name).split("_")
		if parts.size() < 3: continue
		var k := parts[1]
		var i := int(parts[2]) - 1
		if not out.has(k): out[k] = [null, null, null]
		if i >= 0 and i < 3: out[k][i] = n
	return out

## Prende las partes de cada cosa hasta su nivel (Market.level): la leña del puesto es "leña" en lo que
## guarda y "lena" en el modelo.
static func show_levels(levels: Dictionary, have: Dictionary, caps: Dictionary) -> void:
	for k in levels:
		var key: String = "leña" if k == "lena" else k
		var lv := Market.level(int(have.get(key, 0)), int(caps.get(key, 0)))
		for i in 3:
			var n: Node3D = levels[k][i]
			if n: n.visible = i < lv

## Las caras de los estanques de una salina (salmar_obras.py: "Estanque_<i>_Agua|Medio|Sal"):
## [{"Agua": nodo, "Medio": nodo, "Sal": nodo}] por estanque, en orden (los de adelante primero).
static func pond_faces(model: Node3D) -> Array:
	var out: Array = []
	if model == null: return out
	for n in model.find_children("Estanque_*", "Node3D", true, false):
		var parts := String(n.name).split("_")
		if parts.size() < 3: continue
		var i := int(parts[1])
		while out.size() <= i: out.append({})
		out[i][parts[2]] = n
	return out

## Qué muestra el estanque `i` de `count` con `ready` sacos de sal sin rastrillar (puro): los
## primeros, la costra ("Sal"); el que sigue, a medio secar ("Medio") si ya pasó un tercio; el
## resto, agua ("Agua"). Sin terminar, nada (el fondo de barro).
static func pond_state(i: int, count: int, ready: float, done: bool) -> String:
	if not done: return ""
	var per := PeopleBalance.SALT_CAP / float(maxi(count, 1))
	var full := floori(ready / per + 0.0001)
	if i < full: return "Sal"
	if i == full and fmod(ready, per) / per >= 0.35: return "Medio"
	return "Agua"

func _show_ponds(ponds: Array, s: Dictionary) -> void:
	var done: bool = s.get("estado", "") == "lista"
	for i in ponds.size():
		var want := pond_state(i, ponds.size(), Sites.salt_in(s), done)
		for k in ponds[i]: (ponds[i][k] as Node3D).visible = k == want

## Los muelles de las chozas del pescador (11b, la referencia del usuario). Es solo de adorno:
## nadie camina por él; sale de la cosecha y del terreno, no se guarda. Se rearman todos juntos
## cada vez que cambia lo que tapan las obras (main llama acá después de `_cover_fishing` y al
## terminar una choza), así: al cargar una partida aparecen (las obras llegan antes que esto),
## una obra nueva encima de un muelle lo corre a otro lugar y dos chozas vecinas no comparten uno.
func place_piers() -> void:
	if harvest == null or sites == null: return
	var huts: Array = []
	for s in sites.sites:
		if s.estado == "lista" and Sites.BUILDINGS[s.tipo].get("cosecha", "") == "pesca": huts.append([int(s.id), s.pos])
	var now := {}
	for id in _piers: now[id] = int(_piers[id].spot)
	var want := assign_piers(harvest, huts, now, float(Sites.BUILDINGS["pescador"].zona))
	for id in _piers.keys():
		if want.get(id, -1) != int(_piers[id].spot):
			if is_instance_valid(_piers[id].node): (_piers[id].node as Node).queue_free()
			_piers.erase(id)
	for id in want:
		if _piers.has(id): continue
		var n := _make_pier(int(id), int(want[id]))
		if n: _piers[id] = {"node": n, "spot": int(want[id])}

## El muelle de una choza (null si no tiene).
func pier_of(id: int) -> Node3D:
	return _piers[id].node if _piers.has(id) else null

## En el lugar de pesca `at`, saliendo hacia el agua que mira, con la cubierta apenas sobre el
## agua (o sobre la orilla, si es alta).
func _make_pier(id: int, at: int) -> Node3D:
	var n := _load("muelle", self)
	if n == null: return null
	n.name = "Muelle_%d" % id
	var p: Vector3 = harvest.nodes[at].pos
	var to: Vector3 = harvest.nodes[at].mira
	var deck: float = p.y
	if terrain: deck = maxf(terrain.ground_height(p.x, p.z), terrain.water_level_at(to.x, to.z) + 0.4)
	n.transform = Transform3D(Basis(Vector3.UP, atan2(to.x - p.x, to.z - p.z)), Vector3(p.x, deck, p.z))
	SnowCover.dress(n)
	return n

## A qué lugar de pesca va el muelle de cada choza (puro). `huts` = [[id, pos], …] de las chozas
## terminadas; `now` = id → lugar de los muelles que ya están. El que está se queda si su lugar
## sigue sin tapar y nadie más lo usa (no salta de un lado a otro cuando se construye algo lejos);
## los que faltan toman el lugar sin tapar más cerca de su choza que no tenga ya muelle, dentro
## de `reach` (la zona de la choza: no salta a otra costa). Una choza sin lugar libre a esa
## distancia no tiene muelle.
static func assign_piers(h: Harvest, huts: Array, now: Dictionary, reach: float = INF) -> Dictionary:
	var out := {}
	var taken := {}
	for hut in huts:
		var id: int = hut[0]
		var at: int = int(now.get(id, -1))
		if at >= 0 and at < h.nodes.size() and h.nodes[at].tipo == "pesca" and not h.covered.has(at) and not taken.has(at) \
				and Vector2(h.nodes[at].pos.x - hut[1].x, h.nodes[at].pos.z - hut[1].z).length() <= reach:
			out[id] = at
			taken[at] = true
	for hut in huts:
		var id: int = hut[0]
		if out.has(id): continue
		var best := -1
		var best_d := reach
		for i in h.nodes.size():
			if h.nodes[i].tipo != "pesca" or h.covered.has(i) or taken.has(i): continue
			var d: float = Vector2(h.nodes[i].pos.x - hut[1].x, h.nodes[i].pos.z - hut[1].z).length()
			if d < best_d or (best < 0 and d <= best_d):
				best_d = d
				best = i
		if best >= 0:
			out[id] = best
			taken[best] = true
	return out

## Qué parte del alto se ve (puro): con el primer golpe ya están las soleras (el 12 %) y llega
## entero al final de su tramo.
static func rise_height(k: float) -> float:
	return clampf(0.12 + 0.88 * clampf(k, 0.0, 1.0), 0.12, 1.0)

## Muestra el modelo hasta `frac` de su alto: con 1, sus materiales de siempre; si no, los del
## corte (uno por superficie, hechos una vez y guardados en la obra).
func _cut(model: Node3D, e: Dictionary, key: String, frac: float) -> void:
	var mis: Array = model.find_children("*", "MeshInstance3D", true, false)
	if frac >= 1.0:
		if e.get(key + "_on", false):
			e[key + "_on"] = false
			for mi in mis:
				for i in (mi as MeshInstance3D).mesh.get_surface_count(): (mi as MeshInstance3D).set_surface_override_material(i, null)
		return
	if not e.has(key):
		var mats := {}
		for mi in mis:
			var m := mi as MeshInstance3D
			var list: Array = []
			for i in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(i)
				var sm := ShaderMaterial.new()
				sm.shader = RISE
				sm.set_shader_parameter("albedo", (src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else Color(0.6, 0.45, 0.26))
				sm.set_shader_parameter("roughness", (src as BaseMaterial3D).roughness if src is BaseMaterial3D else 0.85)
				if src is BaseMaterial3D:   # el color del vértice (ColorMerge lo pone ahí; Gemini, la sombra horneada)
					sm.set_shader_parameter("vertex_color", (src as BaseMaterial3D).vertex_color_use_as_albedo)
					sm.set_shader_parameter("vertex_srgb", (src as BaseMaterial3D).vertex_color_is_srgb)
				list.append(sm)
			mats[m] = list
		e[key] = {"mats": mats, "top": _top_of(mis)}
	var info: Dictionary = e[key]
	var cut: float = float(info.top) * frac
	for m in info.mats:
		var list: Array = info.mats[m]
		for i in list.size():
			(list[i] as ShaderMaterial).set_shader_parameter("cut_y", cut)
			if not e.get(key + "_on", false): (m as MeshInstance3D).set_surface_override_material(i, list[i])
	e[key + "_on"] = true

static func _top_of(mis: Array) -> float:
	var top := 0.1
	for mi in mis: top = maxf(top, (mi as MeshInstance3D).mesh.get_aabb().end.y)
	return top + 0.02

## La tierra pisada debajo del edificio (la referencia del usuario: cada edificio está sobre su
## parche de tierra). Un decal que se proyecta sobre el suelo, del tamaño de la obra con margen.
const DIRT_SEED: int = 31
static var _dirt_tex: ImageTexture = null
func _dirt(parent: Node3D, tipo: String) -> Decal:
	var info: Dictionary = Sites.BUILDINGS[tipo]
	if info.get("cementerio", false): return null   # el cementerio es pasto adentro (la referencia), sin tierra pisada
	if info.get("muro", false): return null   # la empalizada (7-dic): WallsView, sin tierra pisada alrededor
	if info.get("mercado_area", false): return null   # el mercado (7-dic): MarketsView dibuja su piso
	var w: float = float(info.get("ancho", info.get("solido", [info.radio * 2.0])[0])) + 2.6
	var d: float = float(info.get("fondo", info.get("solido", [0.0, info.radio * 2.0])[1])) + 2.6
	var dc := Decal.new()
	dc.name = "TierraPisada"
	dc.size = Vector3(w, 6.0, d)
	dc.position = Vector3(0.0, 1.0, 0.0)
	dc.texture_albedo = dirt_texture()
	dc.albedo_mix = 0.85
	dc.upper_fade = 0.2
	dc.lower_fade = 0.2
	dc.cull_mask = TerrainView.GROUND_LAYER   # solo el suelo: ni la gente ni el edificio
	parent.add_child(dc)
	return dc

## La textura de la tierra pisada (hecha una vez, sin archivos): marrón claro con manchas y el borde
## desparejo que se desvanece en el pasto.
static func dirt_texture() -> ImageTexture:
	if _dirt_tex: return _dirt_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = DIRT_SEED
	noise.frequency = 0.06
	var edge := FastNoiseLite.new()
	edge.seed = DIRT_SEED + 7
	edge.frequency = 0.035
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			var r := pow(pow(absf(u), 2.6) + pow(absf(v), 2.6), 1.0 / 2.6)   # entre círculo y cuadrado
			r += edge.get_noise_2d(x, y) * 0.18
			var a := 1.0 - smoothstep(0.72, 0.98, r)
			var k := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var c := Color(0.50, 0.39, 0.25).lerp(Color(0.62, 0.50, 0.33), k)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * (0.82 + 0.18 * k)))
	_dirt_tex = ImageTexture.create_from_image(img)
	return _dirt_tex

## ¿Humea su chimenea? (puro, 7-dic) El ahumadero, con leña en el fogón y su ahumador; la carbonera, mientras está
## tapada (arde sola: no hace falta que esté el carbonero).
static func smokes(s: Dictionary, staffed: bool) -> bool:
	if bool(Sites.BUILDINGS.get(String(s.get("tipo", "")), {}).get("carbonera", false)): return String(s.get("estado", "")) == "lista" and Charcoal.smoking(s)
	return int(s.get("combustible", 0)) > 0 and staffed

## El secadero (10-dic, Drying): el pescado fresco o el seco colgado en los palos (los nodos Pescado_Fresco y Pescado_Seco
## del modelo del lote 12 de Gemini). Si el modelo no los tiene (el de muestra), no toca nada.
func _show_drying(e: Dictionary, s: Dictionary) -> void:
	if not e.has("colgados"):
		var found := {}
		for k in ["fresco", "seco"]:
			var n: Node3D = (e.building as Node3D).find_child("Pescado_" + k.capitalize(), true, false)
			if n: found[k] = n
		e["colgados"] = found
	var want := Drying.stage(s)
	if String(e.get("colgado", "")) == want: return
	e["colgado"] = want
	for k in e.colgados: (e.colgados[k] as Node3D).visible = k == want

## La nasa (10-dic, Traps): hundida o rota (los nodos Sumergida y Rota del nasa.glb del lote 12 de Gemini; Levantada
## queda para cuando el que la revisa la tiene en la mano). Si el modelo no los tiene (el de muestra), no toca nada.
func _show_trap(e: Dictionary, s: Dictionary) -> void:
	if not e.has("nasa_nodos"):
		var found := {}
		for k in ["Sumergida", "Levantada", "Rota"]:
			var n: Node3D = (e.building as Node3D).find_child(k, true, false)
			if n: found[k] = n
		e["nasa_nodos"] = found
	var want := "Rota" if Traps.broken(s) else "Sumergida"
	if String(e.get("nasa_estado", "")) == want: return
	e["nasa_estado"] = want
	for k in e.nasa_nodos: (e.nasa_nodos[k] as Node3D).visible = k == want

## La carbonera (7-dic): muestra la etapa del montículo (Charcoal.stage: Etapa_vacia, _cono, _tapada, _abierta del
## modelo) y esconde las otras. Si el modelo no las tiene, no toca nada.
func _show_charcoal(e: Dictionary, s: Dictionary) -> void:
	if not e.has("etapas"):
		var found := {}
		for k in ["vacia", "cono", "tapada", "abierta"]:
			var n: Node3D = (e.building as Node3D).find_child("Etapa_" + k, true, false)
			if n: found[k] = n
		e["etapas"] = found
	var want := Charcoal.stage(s)
	if String(e.get("etapa", "")) == want: return
	e["etapa"] = want
	for k in e.etapas: (e.etapas[k] as Node3D).visible = k == want

## La mina de hierro (7-dic, panel "Exhausted vein" de docs/referencias/hierro/mina_1.jpg): con la veta agotada, sin la
## herrumbre ni la soga del torno, con yuyos; si no, al revés. Si el modelo no tiene esos nodos, no toca nada.
func _show_mine(e: Dictionary, s: Dictionary, done: bool) -> void:
	var empty: bool = done and sites.deposits.left_for(s) <= 0
	if e.has("agotada") and bool(e.agotada) == empty: return
	e["agotada"] = empty
	for k in ["Herrumbre", "Soga"]:
		var n: Node3D = (e.building as Node3D).find_child(k, true, false)
		if n: n.visible = not empty
	var weeds: Node3D = (e.building as Node3D).find_child("Yuyos", true, false)
	if weeds: weeds.visible = empty

## El humo de la chimenea (como en la referencia): bocanadas grises que suben, se agrandan y se
## desvanecen. La chimenea está atrás a la derecha (tools/blender/salmar_obras.py).
const CHIMNEY := Vector3(1.35, 4.6, -1.35)
func _smoke(parent: Node3D, at: Vector3 = CHIMNEY) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Humo"
	p.position = at
	p.amount = 18
	p.lifetime = 5.5
	p.preprocess = 5.0
	p.local_coords = false
	p.direction = Vector3(0.15, 1.0, 0.0)
	p.spread = 12.0
	p.gravity = Vector3(0.25, 0.35, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.8
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.88, 0.86, 0.83, 0.8))
	grad.set_color(1, Color(0.80, 0.80, 0.80, 0.0))
	p.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var tex := GradientTexture2D.new()   # una bocanada redonda y blanda
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = tex
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p

func _load(model: String, parent: Node3D) -> Node3D:
	if model == "":   # sin modelo propio: lo dibuja otro (el cementerio, CemeteryView, por tramos)
		var none := Node3D.new()
		parent.add_child(none)
		return none
	# Un edificio cuyo modelo todavía no existe (su arte espera la referencia del usuario) no rompe la
	# partida: se avisa en el registro y queda vacío (el revisor, la siembra)
	if not ResourceLoader.exists(MODELS % model):
		push_warning("[Obras] falta el modelo %s" % (MODELS % model))
		var empty := Node3D.new()
		empty.name = "SinModelo_" + model
		parent.add_child(empty)
		return empty
	var n: Node3D = (load(MODELS % model) as PackedScene).instantiate()
	parent.add_child(n)
	return n

## La campana (12c-3): se balancea mientras alguien tira de la soga, y se queda quieta de a poco. El
## nodo "Campana" y la "Soga" (salmar_campana.py) tienen el origen en el eje: girar en X la balancea.
const BELL_SWING: float = 0.55   ## rad de un lado y del otro
const BELL_HZ: float = 0.87      ## idas y vueltas por segundo
var _bells := {}                 ## obra → {nodes: [Campana, Soga], fase, amp}
var _bell_scan := 0.0
var _any_bell := false
func _swing_bells(delta: float) -> void:
	_bell_scan -= delta
	if _bell_scan <= 0.0:   # ¿hay alguna campana? una vez por segundo (recorre las obras)
		_bell_scan = 1.0
		_any_bell = sites.has_bell()
	if not _any_bell: return   # sin campana, nada que recorrer cada cuadro (el revisor)
	for id in _nodes:
		var e: Dictionary = _nodes[id]
		if not e.has("es_campana"):
			var s0 := sites.get_site(id)
			e["es_campana"] = not s0.is_empty() and bool(Sites.BUILDINGS[s0.tipo].get("campana", false))
		if not bool(e.es_campana): continue
		var s := sites.get_site(id)
		if s.is_empty(): continue
		var model = e.get("building")
		if model == null: continue
		if not _bells.has(id):
			var ns: Array = []
			for n in ["Campana", "Soga"]:
				var found = (model as Node).find_child(n, true, false)
				if found: ns.append(found)
			_bells[id] = {"nodes": ns, "fase": 0.0, "amp": 0.0}
		var b: Dictionary = _bells[id]
		var ringing: bool = bool(s.get("tocando", false))
		b.amp = move_toward(float(b.amp), BELL_SWING if ringing else 0.0, delta * (1.2 if ringing else 0.35))
		b.fase = fmod(float(b.fase) + delta * TAU * BELL_HZ, TAU)
		for n in b.nodes: (n as Node3D).rotation.x = sin(float(b.fase)) * float(b.amp)
	for id in _bells.keys():
		if not _nodes.has(id): _bells.erase(id)

# ── El cartel de estado (10-dic, SiteStatus; como los de Manor Lords) ──────────

## Los estados de esta hora (Main.update_status): id → estado. Se dibujan en el próximo repaso (cada medio segundo).
func set_status(d: Dictionary) -> void:
	status = d.duplicate()
	_cold_t = 0.0

## El medallón del estado: el mismo quad que el del frío, con su shader (status_mark.gdshader) y un ícono por estado.
func _make_status_marks() -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CartelesDeEstado"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 2.4)
	quad.center_offset = Vector3(0.0, -0.7, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://src/ui/status_mark.gdshader")
	for st in SiteStatus.KIND:
		var path := String(SiteStatus.ICON[st])
		if ResourceLoader.exists(path): sm.set_shader_parameter("tex_%d" % int(SiteStatus.KIND[st]), load(path))
	quad.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-10, -50, -10), Vector3(4000, 300, 4000))
	return mmi

## Un cartel por edificio con estado, salvo el que ya lleva el del frío o el de demoler (va ese: no se tapan).
func _show_status() -> void:
	if _status == null: return
	status_shown.clear()
	for id in status:
		if cold_shown.has(id) or tear_shown.has(id): continue
		var s := sites.get_site(int(id))
		if s.is_empty(): continue   # una que se quitó en el medio de la hora
		status_shown[int(id)] = String(status[id])
	var mm := _status.multimesh
	if mm.instance_count != status_shown.size(): mm.instance_count = status_shown.size()
	var i := 0
	for id in status_shown:
		var s := sites.get_site(id)
		if not _status_top.has(id): _status_top[id] = _tear_at(id)
		mm.set_instance_transform(i, Transform3D(Basis(), s.pos + Vector3.UP * float(_status_top[id])))
		mm.set_instance_custom_data(i, Color(float(SiteStatus.KIND.get(status_shown[id], 0)), 0, 0, 0))
		i += 1
