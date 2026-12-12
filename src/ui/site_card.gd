class_name SiteCard
extends CanvasLayer
## El panel de una obra (paso 9.2), como el de un edificio en Farthest Frontier o Manor Lords:
## con un clic sobre la obra, qué es, el material que llegó y el que viene en camino, cuánto
## avanzó, cuántos la levantan, la prioridad (normal o alta: van primero) y cancelarla (lo que
## ya le llevaron vuelve a la pila). Un anillo la marca. Lee `Sites`; las órdenes van por ahí.
## Terminado un edificio de oficio (paso 9.3): quiénes trabajan (una carita por puesto, vacío en
## gris), "−" y "+" para el cupo, "automático" (el juego lo llena solo), cuánto queda en su zona
## (y si no queda nada, lo dice: lo más criticado de Farthest Frontier) y la zona en el suelo.

signal cancelled(back: Dictionary, at: Vector3)
signal opened

var sites: Sites = null
var terrain: TerrainData = null
var selected: int = -1
var _panel: Control = null
var _name: Label = null
var _status_line: Label = null   ## el cartel del edificio en palabras (10-dic, SiteStatus.words)
var _body_scroll: ScrollContainer = null   ## el cuerpo de la ficha, que se desliza si no entra (10-dic)
var _body: PanelContainer = null
const PANEL_TOP: float = 96.0   ## hasta dónde sube la ficha: debajo de la barra del día y la hora
var status_of: Callable = Callable()   ## id → estado del cartel (main: lo que se ve en SitesView)
var _state: Label = null
var _store: Label = null            ## el granero y el pozo (10c): qué viene o por qué no, a quién le sirve
var _barrow_row: HBoxContainer = null   ## las carretillas del depósito y el granero (10·2): en uso o estacionadas
var _store_rows := {}              ## el almacén y el granero (5.35; el granero, panel 7 de la referencia de 10c): tipo de obra → su lista de filas
var _store_n := {}                 ## tipo de obra → {cosa → el Label con lo guardado}
var _store_cells := {}             ## tipo de obra → {cosa → su casillero}: un clic lo prende o lo apaga (la tanda de almacenes)
var _store_total: Label = null     ## "Guardado: 86 / 200"
var _store_bar: ProgressBar = null  ## y su barra (docs/referencias/almacen/almacen_3_interfaz.jpg)
## El ícono de cada comida del granero (10c)
const STORE_ICON := {"leña": "firewood", "tablones": "planks", "tejas": "tiles", "piel": "hide", "abrigo": "leather", "tela": "cloth", "ropa": "clothes", "zapatos": "shoes", "pan": "bread", "carbon": "charcoal", "lingote": "iron_ingot",
	"madera": "wood", "piedra": "stone", "harina": "flour", "sal": "salt_sack", "arcilla": "clay", "mineral": "iron_ore", "arco": "bow", "flechas": "arrows"}   ## lo del almacén (como la barra de abajo); el depósito y lo nuevo (la tanda de almacenes)
const FOOD_ICON := {"galleta": "biscuit", "pescado": "salted_fish", "pescado_seco": "salted_fish", "queso": "cheese", "manzanas": "apple", "bayas": "berries", "pescado_fresco": "fish", "anguila": "fish", "nabo": "turnip", "habas": "bean_pod", "grano": "grain_sack", "gavilla": "sheaf", "lino": "flax", "carne": "raw_meat", "carne_ahumada": "smoked_meat", "pescado_ahumado": "smoked_fish", "piel": "hide", "hierbas": "herbs", "abrigo": "leather", "huevos": "eggs", "leche": "milk"}
## La granja (la siembra, panel 3 de docs/referencias/fase11/siembra_6_interfaz.jpg): las semillas
## guardadas, una fila por cultivo con su ícono; las gavillas que esperan la era; trazar un campo.
const SEED_ICON := {"trigo": "sheaf", "nabo": "turnip", "habas": "bean_pod", "lino": "flax"}
var _farm_box: VBoxContainer = null
var _seed_n := {}                  ## cultivo → el Label con lo que hay
var _sheaf_n: Label = null
var field_tool = null              ## la herramienta de trazar campos (FieldTool): la prende el botón
var fields: Fields = null          ## los campos (cuántos trabaja la granja)
var _mats: Label = null            ## lo mismo que los íconos, en texto (para las sondas)
var _mat_row: HBoxContainer = null
var _portrait: TextureRect = null
var _bar: ProgressBar = null
var _builders: Label = null
var _prio: CheckButton = null
var _cancel: Button = null
var _demolish: Button = null       ## demoler (8-dic; panel 5 de docs/referencias/demoler/demoler_1.jpg): el botón rojo de la maza y la barreta
var _demolish_box: VBoxContainer = null   ## y su confirmación: lo que vuelve, lo que se pierde, a quién le toca, con ✓ y ✕
var _demolish_text: Label = null
var _demolish_armed := false
var _ring: MeshInstance3D = null
var _lines: MeshInstance3D = null     ## las líneas a los que trabajan ahí (como Manor Lords): solo se ven
var _lines_mesh := ImmediateMesh.new()
var _lines_n := 0                    ## cuántas se dibujaron la última vez
var _tick := 0.0
var _rt := RealTime.new()
var people: People = null          ## para los puestos (paso 9.3)
var portraits: Portraits = null    ## las caras de los que trabajan
var air_now: Callable = Callable() ## la temperatura del aire (para cuánto le alcanza la leña a una casa)
var wet_now: Callable = Callable() ## qué tan mojado está todo (para lo que se pudre en su pila, 11c)
var weather_now: Callable = Callable() ## el clima en cuentas (Climate.weather_of): lo que dan las salinas (11d)
var harvest: Harvest = null
var roads: Roads = null            ## lo que marcó la obra y tapa a un camino, al cancelarla, pasa al camino (6-dic)
var wildlife: Wildlife = null      ## la fauna: las presas de la zona del cazador (12b)
var stocks: Stocks = null
var deaths: Deaths = null          ## los enterrados en un cementerio: sus lápidas (11.5·4c)
var oxen: Oxen = null              ## los bueyes del corral y sus guías (10·3c)
var _oxen_box: VBoxContainer = null   ## una fila por buey: el buey, su guía, qué hace y asignar o liberar
var _work: VBoxContainer = null    ## la sección de los puestos
var _slots: HBoxContainer = null
var _minus: Button = null
var _plus: Button = null
var _auto: CheckButton = null
var _zone_text: Label = null
var _pile_text: Label = null
var _rot_icon: Control = null      ## el pescado con moscas (11c): su pila se está pudriendo
var _zone: ZoneRing = null
var _reach2: ZoneRing = null       ## el segundo círculo del granero: hasta dónde va a buscar lo que se pudre (la tanda de almacenes)
var moving_zone := false           ## "mover zona": el próximo clic pone la zona de trabajo
var _zone_aim := Vector3.INF
var _marks_c := Vector3.INF          ## dónde se calcularon los medallones de la zona (se rehacen solo si se movió)
var _marks_cache: Array = []
var _move_btn: Button = null
var _goal_row: HBoxContainer = null   ## la meta de la leñera (paso 11): − la meta +, y volver a la sugerida
var _boar_btn: CheckButton = null     ## la cabaña del cazador (12c-2): si caza jabalíes
var _replant_btn: CheckButton = null  ## la cabaña del leñador y la leñera: si replantan lo talado de su zona
var _recipe_row: HFlowContainer = null  ## 10-dic: qué hace un taller de dos o más recetas (Crafts.choices), o automático
var _recipe_sig := ""                   ## el taller y lo elegido que muestran sus botones (se rearman solo si cambia)
var _bell_btn: Button = null          ## la campana (12c-3): tocarla y "Ya pasó"
var _goal_n: Label = null
var _goal_auto: Button = null
var _limit_box: VBoxContainer = null   ## la meta de un edificio que produce (10·1): parar en, volver bajo, la barra, automático
var _limit_top: Label = null
var _limit_low: Label = null
var _limit_bar: LimitBar = null
var _limit_on: CheckButton = null
var _limit_btns := {}   ## "tope-"/"tope+"/"min-"/"min+" → su botón (se apagan en el límite)
var _slots_key := ""
var _home: VBoxContainer = null      ## la casa (11a): quiénes viven, la leña, cuánto alcanza y el calor
var _grow: VBoxContainer = null      ## la casa que crece (5.23): el nivel, lo que le falta, el costo y el botón
var _grow_title: Label = null
var _grow_lines: Label = null
var _grow_cost: HBoxContainer = null
var _grow_cost_key := ""
var _grow_btn: Button = null
var _grow_bar: ProgressBar = null
var _grow_cancel: Button = null
var _grow_cancel_armed := 0.0
var _town_extra: VBoxContainer = null   ## el ayuntamiento (8-dic; panel 9 de docs/referencias/ayuntamiento/ayuntamiento_1.jpg): estrellas, torres y lo que desbloquea
var _town_stars: Control = null
var _town_towers: Label = null
var _town_unlocks: HFlowContainer = null
var _town_unlocks_key := ""
var _town_opens: Label = null
var _pantry_n: Label = null        ## la despensa (10a): "7 / 12" …
var _pantry_text: Label = null     ## … y qué hay
var _water_n: Label = null         ## el agua de la casa (10b): "3 / 6"
var _beds: HBoxContainer = null
var _beds_key := ""
var _wood_n: Label = null
var _lasts: Label = null
var _warm_icon: Control = null
var _warm_box: PanelContainer = null

func setup(p_sites: Sites, p_terrain: TerrainData, world: Node3D) -> void:
	sites = p_sites
	terrain = p_terrain
	layer = 40
	_build(world)
	_panel.visible = false
	sites.removed.connect(func(id: int): if id == selected: close())

## La obra que está bajo el clic (puro con los datos): la más cerca del punto del suelo, si cae
## adentro de su radio con un poco de margen. -1 si ninguna.
static func pick(list: Array, ground: Vector3) -> int:
	var best := -1
	var best_d := INF
	for s in list:
		var d := Vector2(s.pos.x - ground.x, s.pos.z - ground.z).length()
		var reach := Sites.radius_of(s) + 1.0
		if Walls.is_wall(String(s.tipo)) and s.has("a"):   # un muro (7-dic): cerca de su línea, no de un círculo de su largo
			d = Walls.dist_to(s.a, s.b, ground)
			reach = Walls.THICK * 0.5 + 1.0
		if d < reach and d < best_d:
			best_d = d
			best = s.id
	return best

func select(id: int) -> void:
	if sites.get_site(id).is_empty():
		close()
		return
	if id != selected and not _pages.is_empty(): _set_tab(0)   # otro edificio: arranca en General (10-dic)
	selected = id
	_grow_cancel_armed = 0.0   # el "¿Seguro?" era de la casa de antes (el revisor)
	_demolish_armed = false
	var was_hidden := not _panel.visible or (_anim != null and _anim.is_running())
	_panel.visible = true
	if was_hidden: _animate(true)
	_ring.visible = true
	opened.emit()
	_refresh()
	_show_same_buttons()

# ── ◀ ▶: pasar al siguiente edificio del mismo tipo (10-dic, pedido del usuario; UIInfo.next_same) ──────────
var go_to: Callable = Callable()   ## lleva la cámara a un lugar (Main)
var _prev_same: Button = null
var _next_same: Button = null

func _same_button(parent: Control, glyph: String, dir: int) -> Button:
	var b := Button.new()
	b.name = "Anterior" if dir < 0 else "Siguiente"
	b.text = glyph
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "El %s del mismo tipo" % ("anterior" if dir < 0 else "siguiente")
	b.add_theme_color_override("font_color", UIStyle.GOLD)
	b.add_theme_font_size_override("font_size", 16)
	b.visible = false
	b.pressed.connect(func(): step_same(dir))
	parent.add_child(b)
	return b

## Elige el siguiente (dir 1) o el anterior (-1) del mismo tipo y lleva la cámara.
func step_same(dir: int) -> void:
	var id := UIInfo.next_same(sites.sites, selected, dir)
	if id < 0 or id == selected: return
	select(id)
	if go_to.is_valid(): go_to.call(sites.get_site(id).pos)

func _show_same_buttons() -> void:
	var many := UIInfo.same_count(sites.sites, selected) > 1
	if _prev_same: _prev_same.visible = many
	if _next_same: _next_same.visible = many

func close() -> void:
	set_moving(false)
	_grow_cancel_armed = 0.0
	_demolish_armed = false
	selected = -1
	if _panel and _panel.visible: _animate(false)
	if _ring: _ring.visible = false
	if _lines: _lines.visible = false
	if _zone: _zone.hide_ring()
	if _reach2: _reach2.hide_ring()

## Un clic que nadie más tomó (la carta del aldeano lo deja pasar si no había nadie debajo).
## Con "mover zona" prendido, el clic pone la zona de trabajo ahí (y clic derecho o Esc sale).
func _unhandled_input(event: InputEvent) -> void:
	if moving_zone and selected >= 0:
		if event is InputEventMouseMotion:
			_zone_aim = _ground(event.position)
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var g := _ground(event.position)
				if g != Vector3.INF: move_zone_to(g)
			set_moving(false)
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			set_moving(false)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var g := _ground(event.position)
		var id := pick(sites.sites, g) if g != Vector3.INF else -1
		if id >= 0:
			select(id)
			get_viewport().set_input_as_handled()
		elif selected >= 0:
			close()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and selected >= 0:
		close()
		get_viewport().set_input_as_handled()

## "Mover zona" (el "retarget" de Farthest Frontier): prende o apaga; prendido, la zona sigue al
## mouse y el próximo clic la deja ahí.
func set_moving(on: bool) -> void:
	moving_zone = on and selected >= 0
	_zone_aim = Vector3.INF
	if _move_btn: _move_btn.set_pressed_no_signal(moving_zone)

## Lleva la zona de trabajo del edificio elegido a `pos` (lo usan el clic y las sondas).
func move_zone_to(pos: Vector3) -> void:
	if selected < 0: return
	var c := sites.set_zone(selected, pos)
	if c != Vector3.INF:
		Events.say("La zona de trabajo quedó en el lugar nuevo." if sites.get_site(selected).has("zona_c") else "La zona de trabajo volvió al edificio.", "info")

func _ground(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0))
	return hit.position if not hit.is_empty() else Vector3.INF

func _process(delta: float) -> void:
	if selected < 0: return
	_draw_worker_lines()   # cada cuadro: la gente camina
	if moving_zone and _zone_aim != Vector3.INF: _follow_aim()   # cada cuadro: la zona va pegada al mouse (12-dic)
	_fit_body()
	_tick -= _rt.step()   # tiempo de verdad: en pausa también se refresca
	if _tick > 0.0: return
	_tick = 0.25
	_refresh()

## El alto del cuerpo (10-dic): todo lo que pide, pero sin pasar de PANEL_TOP; lo demás se desliza.
func _fit_body() -> void:
	if _body_scroll == null or _body == null or _panel == null: return
	var head_h := 0.0
	for c in _panel.get_children():
		if c != _body_scroll and (c as Control).visible: head_h += (c as Control).get_combined_minimum_size().y
	var room := get_viewport().get_visible_rect().size.y - PANEL_TOP - 16.0 - head_h
	var want := _body.get_combined_minimum_size().y
	var h := minf(want, maxf(room, 120.0))
	if not is_equal_approx(_body_scroll.custom_minimum_size.y, h): _body_scroll.custom_minimum_size = Vector2(0.0, h)

func _refresh() -> void:
	var s := sites.get_site(selected)
	if s.is_empty():
		close()
		return
	var info: Dictionary = Sites.BUILDINGS[s.tipo]
	var done: bool = s.estado == "lista"
	_show_same_buttons()   # si se hizo o se demolió otro del mismo tipo con la ficha abierta (el revisor)
	var st_words := SiteStatus.words(String(status_of.call(selected)) if status_of.is_valid() else "", s)
	_status_line.text = "⚠ " + st_words if st_words != "" else ""
	_status_line.visible = st_words != ""
	_name.text = (HouseLevels.title(Sites.level_of(s)) if String(s.tipo) == "choza" and done else (TownHall.title(Sites.level_of(s)) if String(s.tipo) == TownHall.TIPO and done else String(info.nombre))).to_upper()   # la casa y el ayuntamiento, por su nivel
	_name.add_theme_font_size_override("font_size", 22 if _name.text.length() <= 14 else (19 if _name.text.length() <= 20 else 16))   # que no pise los adornos de la viga (10-dic)
	var path := Toolbar.BUILDING_ICONS % (Sites.model_for(s) if String(s.tipo) in ["choza", TownHall.TIPO] else String(Toolbar.ICON_STAND_IN.get(String(s.tipo), s.tipo)))   # la casa y el ayuntamiento, el de su nivel
	_portrait.texture = load(path) if ResourceLoader.exists(path) else null
	var scene := CardSkin.scene(String(s.tipo)) if done else null   # la escena pintada (10-dic, el diseño A): arriba, en lugar del medallón; en obra, el medallón y lo que falta
	_banner.texture = scene
	_banner_frame.visible = scene != null
	_portrait.visible = scene == null
	var items: Array = []
	var lines: PackedStringArray = []
	var pide := Sites.pide_of(s)   # el cementerio: lo que pide depende de su tamaño (11.5·4b)
	for k in pide:
		var got := int(s.llego.get(k, 0))
		var want := int(pide[k])
		items.append([Toolbar.ITEM_ICON.get(k, k), "%d/%d" % [got, want], got >= want or done])
		var coming := sites.incoming(selected, k)
		lines.append("%s %d de %d%s" % [UIStyle.first_upper(String(Stocks.catalog(k).get("nombre", k))), got, want, "" if coming == 0 or done else " · %d en camino" % coming])
	_mats.text = "\n".join(lines)
	for c in _mat_row.get_children(): c.queue_free()
	var row := UIStyle.amount_row(items, 34, 17)
	var cells := row.get_children()
	for i in cells.size():   # sobre pergamino, en tinta (lo que falta, en rojo)
		var c: Node = cells[i]
		row.remove_child(c)
		for l in c.get_children():
			if l is Label: l.add_theme_color_override("font_color", UIStyle.INK if items[i][2] else UIStyle.INK_RED)
		_mat_row.add_child(c)
	row.free()
	var coming_total := 0
	for k in pide: coming_total += sites.incoming(selected, k)
	var left := Sites.clearing_left(s, harvest.gone if harvest else {}, harvest.marked if harvest else {})   # su lugar, sin limpiar (6-dic)
	var clearing: bool = not done and int(left.en_pie) > 0
	if done: _state.text = "Terminado" + (" · %d camas" % Sites.beds_of(s) if info.has("camas") else "")
	elif sites.supplied(selected): _state.text = "Material listo" if clearing else "Levantándose"
	else: _state.text = "Juntando material" + (" · %d en camino" % coming_total if coming_total > 0 else "")
	if clearing: _state.text += " · " + Sites.clearing_text(int(left.en_pie), int(left.sin_marcar))
	if not done and people:   # nadie la construye (el aviso de la obra trabada sin peones)
		var day := float(Clock.day)
		var free := people.all().filter(func(p): return p.job < 0 and p.stage(day) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0).size()   # como los cuenta el aviso (PeopleSim._check_stalled; fase 2 de Gemini, 8-dic)
		var why := Sites.stalled_why(done, sites.builders_of(selected), coming_total, free, info.has("camas") and sites.homeless > 0)
		if why != "": _state.text += " · " + why
	_bar.value = sites.progress(selected) * 100.0
	_bar.visible = not done                # terminado, la obra ya no importa: importan sus puestos
	_mat_row.get_parent().get_child(0).visible = not done   # "MATERIALES"
	_mat_row.visible = not done
	_builders.text = "" if done else "Construyen: %d de %d" % [sites.builders_of(selected), int(info.constructores)]
	_builders.visible = not done
	_prio.get_parent().visible = not done or s.has("mejora") or Sites.demolishing(s)   # la mejora de la casa y la demolición también se pueden apurar (el revisor)
	_cancel.visible = not done
	_refresh_demolish(s, info, done)
	_prio.set_pressed_no_signal(int(s.get("prioridad", 0)) == 1)
	_refresh_work(s, info, done)
	_refresh_home(s, info, done)
	_refresh_grow(s, done)
	_refresh_store(s, info, done)
	_refresh_barrows(s)
	_refresh_oxen(s, info, done)
	_ring.position = Vector3(s.pos.x, (terrain.ground_height(s.pos.x, s.pos.z) if terrain else s.pos.y) + 0.06, s.pos.z)
	var r: float = Sites.radius_of(s) + 0.6
	_ring.scale = Vector3(r, 0.2, r)

## Demoler (8-dic): terminada, el botón de la maza y la barreta (apagado si no se puede, con el porqué) y, al
## tocarlo, la confirmación con lo que vuelve y lo que se pierde. Mientras la desarman: la barra, quiénes y el ✕ que
## cancela la demolición.
func _refresh_demolish(s: Dictionary, info: Dictionary, done: bool) -> void:
	var tearing := Sites.demolishing(s)
	if tearing:
		var free := 0
		if people: free = people.all().filter(func(p): return p.job < 0 and p.stage(float(Clock.day)) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0).size()   # como el aviso (fase 2 de Gemini, 8-dic)
		var stuck := String(s.get("demoler_trabado", ""))
		if stuck != "" and float(s.demoler) >= Sites.demolish_work(s) - 0.001: _state.text = "Desarmada, pero no se puede sacar: " + stuck
		else: _state.text = "Desarmándose" + ("" if sites.builders_of(selected) > 0 or free > 0 else " · no hay peones libres que la desarmen")
		_bar.value = float(s.demoler) / Sites.demolish_work(s) * 100.0
		_bar.visible = true
		_builders.text = "Desarman: %d de %d" % [sites.builders_of(selected), int(info.constructores)]
		_builders.visible = true
		_cancel.visible = true
		_cancel.tooltip_text = "Cancelar la demolición (queda en pie)"
	else:
		_cancel.tooltip_text = "Cancelar la obra (lo que le llevaron vuelve a la pila)"
	var why := Demolition.why_not(sites, stocks, selected) if done and not tearing else ""
	_demolish.visible = done and not tearing and not s.has("mercado_de")
	_demolish.disabled = why != ""
	_demolish.tooltip_text = "Demoler: los peones la desarman y lo que costó vuelve a la pila" if why == "" else "No se puede demoler: " + why
	if why != "": _demolish_armed = false
	_demolish_box.visible = _demolish_armed and done and not tearing
	if not _demolish_box.visible: return
	var y := Sites.demolish_yield(s)
	var back: Dictionary = (y.back as Dictionary).duplicate()
	var lost: Dictionary = y.lost
	var ids := Demolition.ids_of(sites, selected)
	for x in ids.slice(1):   # los puestos del mercado
		var yx := Sites.demolish_yield(sites.get_site(int(x)))
		for k in yx.back: back[k] = int(back.get(k, 0)) + int(yx.back[k])
		for k in yx.lost: lost[k] = int(lost.get(k, 0)) + int(yx.lost[k])
	if stocks:
		var held := Demolition.piles_hold(stocks, Demolition.own_piles(stocks, ids))
		for k in held: back[k] = int(back.get(k, 0)) + int(held[k])
	var living := 0
	var working := 0
	if people:
		for p in people.all():
			if ids.has(int(p.home)): living += 1
			if ids.has(int(p.job)): working += 1
	var lines: Array = ["¿Demoler %s? Los peones la desarman (unos %d s de trabajo)." % [Sites.named(s.tipo), int(round(Sites.demolish_work(s)))]]
	lines += Demolition.confirm_lines(back, lost, living, working)
	_demolish_text.text = "\n".join(lines)

## Como el panel de la referencia: el nombre en una viga de madera, el cuerpo de pergamino con
## el medallón del edificio y lo que pide (íconos y "4/6"), la barra verde, quiénes construyen,
## la prioridad con su llave y el botón rojo de cancelar.
func _build(world: Node3D) -> void:
	var holder := VBoxContainer.new()
	holder.name = "PanelObra"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(330, 0)
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 16.0
	holder.offset_bottom = -16.0
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = holder
	holder.add_to_group(Notices.BELOW)   # los avisos no bajan hasta acá (el título y la cruz a la vista)
	add_child(holder)
	var head := PanelContainer.new()
	var head_sb: StyleBox = CardSkin.header()   # la viga de Gemini (10-dic); si no está, la de antes
	head.add_theme_stylebox_override("panel", head_sb if head_sb else UIStyle.beam())
	head.z_index = 1
	holder.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	_prev_same = _same_button(hrow, "◀", -1)   # 10-dic: el anterior del mismo tipo
	_name = UIStyle.title("", 22)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(_name)
	_next_same = _same_button(hrow, "▶", 1)   # y el siguiente
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.flat = true
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(close)
	hrow.add_child(x)
	var body := PanelContainer.new()
	var body_sb: StyleBox = CardSkin.parchment()   # el pergamino de Gemini con sus cuatro esquinas (10-dic)
	body.add_theme_stylebox_override("panel", body_sb if body_sb else UIStyle.parchment(0.0))
	if body_sb: body.draw.connect(func(): _draw_corners(body))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# El cuerpo, en un scroll (10-dic, la auditoría de las fichas): las fichas altas (el ahumadero, el almacén, el
	# granero) crecían para arriba hasta meterse debajo de la barra del día y tapaban el título. Ahora llegan hasta
	# PANEL_TOP y lo demás se desliza con la rueda (_fit_body).
	_body_scroll = ScrollContainer.new()
	_body_scroll.name = "CuerpoFicha"
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_scroll.add_child(body)
	_body = body
	body.mouse_filter = Control.MOUSE_FILTER_PASS   # la rueda sobre el pergamino llega al scroll (el revisor)
	var vbar := _body_scroll.get_v_scroll_bar()   # la barra del scroll, de madera (la gris de Godot no casaba con el pergamino)
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = Color(0.30, 0.22, 0.14, 0.35)
	track_sb.set_corner_radius_all(3)
	track_sb.content_margin_left = 3
	track_sb.content_margin_right = 3
	vbar.add_theme_stylebox_override("scroll", track_sb)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(0.45, 0.31, 0.17) if st == "grabber" else Color(0.62, 0.44, 0.22)
		g.set_corner_radius_all(3)
		vbar.add_theme_stylebox_override(st, g)
	holder.add_child(_body_scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	body.add_child(box)
	_build_banner(holder, head)
	_status_line = Label.new()   # el porqué del cartel sobre el edificio (el revisor: el ícono solo no decía nada)
	_status_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_line.add_theme_color_override("font_color", UIStyle.INK_RED)
	_status_line.visible = false
	box.add_child(_status_line)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(92, 92)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(col)
	col.add_child(_label("MATERIALES", 13, UIStyle.INK_SOFT))
	_mat_row = HBoxContainer.new()
	_mat_row.add_theme_constant_override("separation", 12)
	col.add_child(_mat_row)
	_mats = _label("", 12, UIStyle.INK_SOFT)
	_mats.visible = false
	col.add_child(_mats)
	_state = _label("", 14, UIStyle.INK)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # "Juntando material · espera que talen 4 árboles…" ensanchaba la ficha hasta meter el ✕ bajo la barra de construir (sonda_obra_bosque, 10-dic)
	box.add_child(_state)
	_store_total = _label("", 16, UIStyle.INK)
	if UIStyle.title_font(): _store_total.add_theme_font_override("font", UIStyle.title_font())
	_store_total.visible = false
	box.add_child(_store_total)
	_store_bar = ProgressBar.new()
	_store_bar.show_percentage = false
	_store_bar.custom_minimum_size = Vector2(0, 12)
	_store_bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var sfill := StyleBoxFlat.new()
	sfill.bg_color = Color(0.78, 0.60, 0.26)   # la barra de bronce de la referencia
	sfill.set_corner_radius_all(2)
	_store_bar.add_theme_stylebox_override("fill", sfill)
	_store_bar.visible = false
	box.add_child(_store_bar)
	for st_tipo in ["granero", "almacen", "deposito"]:   # lo que guarda, como en la referencia: una grilla de íconos con la cantidad
		var grid := GridContainer.new()
		grid.name = "Guarda_" + st_tipo
		var many: bool = (Sites.BUILDINGS[st_tipo].almacena as Array).size() > 15   # la tanda de almacenes: 18 en el granero y 16 en el almacén
		grid.columns = 6 if many else 5   # cinco por fila: con diez casilleros el granero en cuatro llegaba a tapar su título con la barra de arriba; con más de quince, seis más chicos (tres filas)
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		grid.visible = false
		box.add_child(grid)
		_store_rows[st_tipo] = grid
		_store_n[st_tipo] = {}
		_store_cells[st_tipo] = {}
		for kind in Sites.BUILDINGS[st_tipo].almacena:
			var f := PanelContainer.new()
			f.add_theme_stylebox_override("panel", UIStyle.field(4.0))
			f.tooltip_text = UIStyle.first_upper(String(Stocks.catalog(kind).get("varios", Stocks.catalog(kind).get("nombre", kind))))
			f.mouse_filter = Control.MOUSE_FILTER_STOP
			var k_kind := String(kind)
			f.gui_input.connect(func(ev: InputEvent):   # un clic lo prende o lo apaga (la tanda de almacenes, como Manor Lords)
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					toggle_store_kind(k_kind))
			_store_cells[st_tipo][k_kind] = f
			grid.add_child(f)
			var cell := Control.new()
			cell.custom_minimum_size = Vector2(40, 38) if many else Vector2(48, 44)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.add_child(cell)
			var ic := UIStyle.resource_icon(String(STORE_ICON.get(kind, FOOD_ICON.get(kind, "food"))), 26 if many else 32)
			ic.position = Vector2(4, 2)
			cell.add_child(ic)
			var n := _label("", 15, UIStyle.INK)
			if UIStyle.title_font(): n.add_theme_font_override("font", UIStyle.title_font())
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			n.position = Vector2(10, 20) if many else Vector2(18, 25)   # anclado arriba a la izquierda: anclado abajo se corría afuera cuando el casillero tomaba tamaño
			n.size = Vector2(30, 19)
			cell.add_child(n)
			_store_n[st_tipo][kind] = n
	_build_farm(box)
	_store = _label("", 13, UIStyle.INK_SOFT)
	_store.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_store.custom_minimum_size = Vector2(290, 0)
	_store.visible = false
	box.add_child(_store)
	_bell_btn = Button.new()   # la campana (12c-3): todos adentro mientras suene
	_bell_btn.name = "TocarCampana"
	_bell_btn.focus_mode = Control.FOCUS_NONE
	_bell_btn.visible = false
	UIStyle.style_button(_bell_btn)
	_bell_btn.pressed.connect(func(): sites.set_ringing(selected, not sites.ringing(selected)))
	box.add_child(_bell_btn)
	_barrow_row = HBoxContainer.new()   # las carretillas (10·2, panel 3 de la referencia de la interfaz)
	_barrow_row.name = "Carretillas"
	_barrow_row.add_theme_constant_override("separation", 10)
	_barrow_row.visible = false
	box.add_child(_barrow_row)
	_oxen_box = VBoxContainer.new()   # los bueyes del corral (10·3c, panel 2 de la referencia de la interfaz)
	_oxen_box.name = "Bueyes"
	_oxen_box.add_theme_constant_override("separation", 8)
	_oxen_box.visible = false
	box.add_child(_oxen_box)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.36, 0.62, 0.25)
	fill.set_corner_radius_all(2)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
	_builders = _label("", 13, UIStyle.INK_SOFT)
	box.add_child(_builders)
	_build_work(box)
	_build_home(box)
	var prow := HBoxContainer.new()
	box.add_child(prow)
	prow.add_child(_label("PRIORIDAD ALTA", 13, UIStyle.INK))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(spacer)
	_prio = CheckButton.new()
	_prio.focus_mode = Control.FOCUS_NONE
	UIStyle.style_check_paper(_prio)
	_prio.toggled.connect(func(on: bool): sites.set_priority(selected, 1 if on else 0))
	prow.add_child(_prio)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(brow)
	_cancel = Toolbar.round_button("", Color(0.62, 0.16, 0.12), "Cancelar la obra (lo que le llevaron vuelve a la pila)")
	_cancel.toggle_mode = false
	_cancel.custom_minimum_size = Vector2(44, 44)
	var xl := Label.new()
	xl.text = "✕"
	xl.add_theme_font_size_override("font_size", 22)
	xl.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	xl.set_anchors_preset(Control.PRESET_FULL_RECT)
	xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	xl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cancel.add_child(xl)
	_cancel.pressed.connect(func():
		var s := sites.get_site(selected)
		if s.is_empty(): return
		if Sites.demolishing(s):   # la que se desarma (8-dic): se deja de desarmar y queda como estaba
			if sites.mark_demolish(selected, false): Events.say("Se canceló la demolición de %s: queda en pie." % Sites.named(s.tipo), "info")
			return
		var at: Vector3 = s.pos
		var unmark := sites.release_marks(selected)   # lo que marcó ella para limpiar su lugar (6-dic): lo que tapa a otra obra o a un camino pasa a ese
		if roads: unmark = roads.adopt_marks(unmark)
		var back := sites.cancel(selected)
		if harvest and not unmark.is_empty(): harvest.mark(unmark, false)
		cancelled.emit(back, at)
		Events.say("Obra cancelada: lo que le habían llevado vuelve a la pila.", "info"))
	brow.add_child(_cancel)
	_demolish = Toolbar.round_button("demolish", Color(0.62, 0.16, 0.12), "Demoler: los peones la desarman y lo que costó vuelve a la pila")
	_demolish.name = "Demoler"
	_demolish.toggle_mode = false
	_demolish.custom_minimum_size = Vector2(44, 44)
	CardSkin.dress_button(_demolish, "sello_demoler")   # el sello de cera con el martillo y el hacha (10-dic)
	_demolish.pressed.connect(func():
		_demolish_armed = not _demolish_armed
		_refresh())
	brow.add_child(_demolish)
	_demolish_box = VBoxContainer.new()
	_demolish_box.name = "ConfirmarDemoler"
	_demolish_box.visible = false
	box.add_child(_demolish_box)
	_demolish_text = _label("", 13, UIStyle.INK)
	_demolish_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_demolish_text.custom_minimum_size = Vector2(290, 0)
	_demolish_box.add_child(_demolish_text)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_END
	crow.add_theme_constant_override("separation", 8)
	_demolish_box.add_child(crow)
	var yes := _glyph_button("✓", Color(0.24, 0.47, 0.20), "Sí, demoler")
	yes.name = "DemolerSi"
	yes.pressed.connect(func():
		_demolish_armed = false
		var st := sites.get_site(selected)
		if sites.mark_demolish(selected): Events.say("Se va a demoler %s: los peones la desarman." % Sites.named(st.tipo), "info")
		_refresh())
	crow.add_child(yes)
	var no := _glyph_button("✕", Color(0.62, 0.16, 0.12), "No")
	no.name = "DemolerNo"
	no.pressed.connect(func():
		_demolish_armed = false
		_refresh())
	crow.add_child(no)
	_ring = MeshInstance3D.new()
	_ring.name = "AnilloObra"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	_ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.35)
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	world.add_child(_ring)
	_lines = MeshInstance3D.new()
	_lines.name = "LineasTrabajo"
	_lines.mesh = _lines_mesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.vertex_color_use_as_albedo = true   # el borde oscuro y la línea blanca, en la misma malla
	lm.no_depth_test = true   # se ven a través de las casas y las lomas: son para encontrar a la gente
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.render_priority = 10
	_lines.material_override = lm
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lines.visible = false
	world.add_child(_lines)
	_zone = ZoneRing.new()
	world.add_child(_zone)
	_reach2 = ZoneRing.new()
	world.add_child(_reach2)

# ── Las líneas a los que trabajan (como Manor Lords, pedido del usuario el 6-dic) ─────────────────────────
# Con una obra elegida, un arco blanco desde la obra hasta la cabeza de cada uno de los que trabajan ahí
# (`job`): sube y cae suave, como en Manor Lords ("curvada y bien bonita, no recta": el usuario). Solo se ve,
# para encontrarlos. Un núcleo blanco con un halo suave y un borde oscuro tenue (sobre la nieve no se perdía),
# más fino en las puntas que en el medio, que aparece de a poco desde la obra. Del mismo ancho en pantalla a
# cualquier distancia.
const LINE_PX: float = 2.2                         ## el núcleo, en píxeles (en el medio del arco)
const LINE_HALO_PX: float = 7.0                    ## el halo blanco suave
const LINE_EDGE_PX: float = 0.8                    ## el borde oscuro, de cada lado del núcleo
const LINE_CORE := Color(1.0, 1.0, 1.0, 0.95)
const LINE_HALO := Color(1.0, 1.0, 1.0, 0.13)
const LINE_EDGE := Color(0.08, 0.06, 0.04, 0.32)
const LINE_FROM_Y: float = 3.0   ## m sobre el suelo de la obra (y un poco más en las grandes)
const ARC_SEGMENTS: int = 28     ## tramos del arco
const ARC_RISE: float = 0.28     ## cuánto sube el medio del arco, por metro de distancia (con un mínimo y un tope)

## Los tramos [desde, hasta] de las líneas (puro): desde arriba de la obra `s` hasta la coronilla de cada
## uno de `workers`. `ground(x, z)`: la altura del suelo.
static func worker_segments(s: Dictionary, workers: Array, ground: Callable, day: float) -> Array:
	var from := Vector3(s.pos.x, float(ground.call(s.pos.x, s.pos.z)) + LINE_FROM_Y + Sites.radius_of(s) * 0.2, s.pos.z)
	var out: Array = []
	for p in workers:
		var up: Vector3 = p.perched_at()   # el vigía, arriba de la torre (revisión de Gemini, 8-dic)
		out.append([from, up + Vector3.UP * p.head_height(day) if up != Vector3.INF else Vector3(p.position.x, float(ground.call(p.position.x, p.position.z)) + p.head_height(day), p.position.z)])
	return out

## Los puntos del arco de `a` a `b` (puro): una curva de Bézier cuadrática con el punto de control sobre el
## medio, que sube ARC_RISE por metro de distancia en planta (entre 1,5 y 14 m). `n` tramos: n + 1 puntos.
static func arc_points(a: Vector3, b: Vector3, n: int = ARC_SEGMENTS) -> PackedVector3Array:
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	var ctrl := (a + b) * 0.5 + Vector3(0.0, clampf(flat * ARC_RISE, 1.5, 14.0) * 2.0, 0.0)   # el medio del arco sube la mitad que el control
	var out := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / float(n)
		out.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	return out

## Los que trabajan en la obra `id` (puro con la gente).
static func workers_of(id: int, all: Array) -> Array:
	return all.filter(func(p): return int(p.job) == id)

func _draw_worker_lines() -> void:
	if _lines == null: return
	var s := sites.get_site(selected)
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var segs: Array = [] if s.is_empty() or people == null or cam == null else worker_segments(s, workers_of(selected, people.all()), _ground_at, float(Clock.day))
	_lines_mesh.clear_surfaces()
	var px_angle := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(get_viewport().get_visible_rect().size.y, 1.0) if cam else 0.0
	var eye := cam.global_position if cam else Vector3.ZERO
	var arcs: Array = []
	for seg in segs:
		if (seg[0] as Vector3).distance_to(seg[1]) >= 0.05: arcs.append(arc_points(seg[0], seg[1]))
	_lines_n = arcs.size()
	_lines.visible = not arcs.is_empty()
	if arcs.is_empty(): return
	# Sin prueba de profundidad se dibujan en este orden: el halo, el borde oscuro y el núcleo encima
	_lines_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for pts in arcs: _strip(pts, eye, LINE_HALO_PX * px_angle, LINE_HALO)
	for pts in arcs: _strip(pts, eye, (LINE_PX + LINE_EDGE_PX * 2.0) * px_angle, LINE_EDGE)
	for pts in arcs: _strip(pts, eye, LINE_PX * px_angle, LINE_CORE)
	_lines_mesh.surface_end()

## Una cinta por los puntos `pts`, de frente al ojo, de `ang` radianes de ancho en el medio: más fina en las
## puntas (como una pincelada) y que aparece de a poco desde la obra.
func _strip(pts: PackedVector3Array, eye: Vector3, ang: float, col: Color) -> void:
	var n := pts.size()
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var cols: Array = []
	for i in n:
		var t := float(i) / float(n - 1)
		var tangent := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tangent.cross(pts[i] - eye).normalized()
		var w := ang * pts[i].distance_to(eye) * 0.5 * (0.55 + 0.45 * pow(sin(PI * t), 0.6))
		left.append(pts[i] - side * w)
		right.append(pts[i] + side * w)
		cols.append(Color(col.r, col.g, col.b, col.a * smoothstep(0.0, 0.22, t)))
	for i in n - 1:
		for k in [[left, i], [right, i], [right, i + 1], [left, i], [right, i + 1], [left, i + 1]]:
			_lines_mesh.surface_set_color(cols[k[1]])
			_lines_mesh.surface_add_vertex((k[0] as PackedVector3Array)[k[1]])

## Cuántas líneas se dibujan ahora (para las sondas).
func worker_lines_count() -> int:
	return _lines_n if _lines and _lines.visible else 0

func _ground_at(x: float, z: float) -> float:
	return terrain.ground_height(x, z) if terrain else 0.0

## Los puestos de un edificio de oficio terminado (paso 9.3).
## Un medallón sobre cada presa de la zona (puro con la fauna, 12b).
static func prey_marks(wild: Wildlife, c: Vector3, r: float) -> Array:
	var out: Array = []
	for a in wild.animals.values():
		if Hunting.LIMIT.has(String(a.especie)) and Vector2(a.pos.x - c.x, a.pos.z - c.z).length() <= r: out.append([a.pos, "jabali" if String(a.especie) == "jabali" else "ciervo"])
	return out

## Lo que dice el panel de la cabaña del cazador (puro con la fauna, 12b): cada manchón de su zona con
## cuántos tiene, su tope y el límite (lo que deja para que la manada crezca).
static func hunt_text(wild: Wildlife, c: Vector3, r: float) -> String:
	var parts: PackedStringArray = []
	for pl in wild.places:
		if not String(pl.especie) in Hunting.ALWAYS: continue   # los manchones de ciervos (las guaridas de jabalí van aparte: el revisor)
		if Vector2(pl.centro.x - c.x, pl.centro.z - c.z).length() > r + float(pl.radio): continue
		parts.append("%d de %d" % [wild.count(int(pl.i)), int(pl.tope)])
	var boars: PackedStringArray = []   # las guaridas de jabalí de la zona (12c-2): las caza solo si se lo pide
	for pl in wild.places:
		if String(pl.especie) != "jabali" or Vector2(pl.centro.x - c.x, pl.centro.z - c.z).length() > r + float(pl.radio): continue
		boars.append("%d de %d" % [wild.count(int(pl.i)), int(pl.tope)])
	var boar_txt := "" if boars.is_empty() else " Jabalíes: %s (deja %d por guarida)." % [", ".join(boars), int(Hunting.LIMIT.jabali)]
	if parts.is_empty(): return "No hay ciervos en su zona: mové la zona hacia un manchón." + boar_txt
	# Cuántos pastan de verdad adentro del anillo (la auditoría del 6-dic: el manchón tocaba el borde de la zona,
	# el panel decía "6 de 8" y el cazador esperaba: sus ciervos pastaban afuera)
	var inside := 0
	for a in wild.animals.values():
		if String(a.especie) in Hunting.ALWAYS and Vector2(a.pos.x - c.x, a.pos.z - c.z).length() <= r: inside += 1
	var where := (" Adentro de la zona pasta%s %d." % ["" if inside == 1 else "n", inside]) if inside > 0 else " Pero pastan fuera de la zona: mové la zona hacia el manchón."
	return "En su zona: %s con ciervos (%s).%s Deja %d en cada uno para que la manada crezca.%s" % ["un manchón" if parts.size() == 1 else "%d manchones" % parts.size(), ", ".join(parts), where, int(Hunting.LIMIT.ciervo), boar_txt]

## Por qué nadie revisa una nasa (10-dic, Traps; "" si alguien la revisa): sin choza del pescador que la cubra, o con
## la choza sin pescador.
func trap_nobody(s: Dictionary) -> String:
	var huts: Array = sites.trap_huts(s) if sites else []
	if huts.is_empty(): return "Ningún pescador la revisa: tiene que quedar en la zona de una choza del pescador."
	if people == null: return ""
	for id in huts:
		if not Jobs.workers_of(people.all(), int(id)).is_empty(): return ""
	return "La choza del pescador que la cubre no tiene pescador: nadie la revisa."

## Lo que entra en la pila de una nasa (10-dic).
func trap_room(s: Dictionary) -> int:
	var n := 0
	if stocks:
		for p in stocks.piles:
			if int(p.get("obra", -1)) == int(s.id) and String(p.tipo) == "anguila": n += int(p.n)
	return Crafts.FULL - n

## Los medallones de la zona en `c`: una presa, un árbol, una mata… (se rehacen solo si la zona se movió: buscar en
## toda la cosecha cada cuadro no hace falta).
func _marks_for(info: Dictionary, c: Vector3) -> Array:
	if c == _marks_c: return _marks_cache
	_marks_c = c
	_marks_cache = []
	if info.get("caza", false):   # el cazador (12b): un medallón sobre cada presa de su zona
		if wildlife: _marks_cache = prey_marks(wildlife, c, float(info.zona))
	elif harvest:
		for id in harvest.ids_in(c, float(info.zona), String(info.cosecha), Clock.day, float(Clock.day) * 24.0 + Clock.hour): _marks_cache.append([harvest.mark_pos(id), harvest.nodes[id].tipo])   # sin lo agotado (H16-08)
	return _marks_cache

## Moviendo la zona: el círculo sigue al mouse cada cuadro (rojo si se pasa de lejos). Antes se movía con el resto de la
## ficha, cuatro veces por segundo, y quedaba casi 3 m atrás (12-dic).
func _follow_aim() -> void:
	var s := sites.get_site(selected)
	if s.is_empty(): return
	var info: Dictionary = Sites.BUILDINGS[s.tipo]
	if not info.has("zona") or _zone == null: return
	var c := _zone_aim.snapped(Vector3.ONE * 0.5)
	var ok := Vector2(c.x - s.pos.x, c.z - s.pos.z).length() <= Sites.ZONE_MOVE_MAX
	_zone.show_at(c, float(info.zona), terrain, ok, _marks_for(info, c))

func _refresh_work(s: Dictionary, info: Dictionary, done: bool) -> void:
	var has_jobs: bool = done and int(info.get("puestos", 0)) > 0
	if _reach2 and not Storage.is_store(s): _reach2.hide_ring()
	_work.visible = has_jobs
	if info.has("zona"):   # también a medio hacer: dónde va a trabajar, y lo que va a juntar
		if not moving_zone: _marks_c = Vector3.INF   # quieta, los medallones se rehacen con la ficha (lo talado se va)
		var c: Vector3 = Sites.zone_center(s)
		var ok := true
		if moving_zone and _zone_aim != Vector3.INF:   # moviéndola: sigue al mouse (roja si se pasa de lejos)
			c = _zone_aim.snapped(Vector3.ONE * 0.5)
			ok = Vector2(c.x - s.pos.x, c.z - s.pos.z).length() <= Sites.ZONE_MOVE_MAX
		_zone.show_at(c, float(info.zona), terrain, ok, _marks_for(info, c))
	elif Storage.is_store(s):   # hasta dónde va a buscar su gente (la tanda de almacenes); el granero, también lo que se pudre
		var reach := Storage.reach_of(String(s.tipo))
		_zone.show_at(s.pos, float(reach[0]), terrain, true)
		if reach.size() > 1: _reach2.show_at(s.pos, float(reach[1]), terrain, true)
		else: _reach2.hide_ring()
	elif info.get("mercado", false) and s.has("mercado_de"): _zone.hide_ring()   # el del área (5.51): sin rango, abastece a toda la aldea
	elif info.get("mercado", false):   # el puesto (10·4c): su radio, con un canasto sobre cada casa que abastece
		_zone.show_at(s.pos, Market.RADIUS, terrain, true, Market.homes_of(s, sites).map(func(h): return [h.pos, "casa"]) if done else Market.homes_near(sites, s.pos).map(func(h): return [h.pos, "casa"]))
	else: _zone.hide_ring()
	if not has_jobs: return
	var max_n: int = int(info.puestos)
	var workers: Array = Jobs.workers_of(people.all(), int(s.id)) if people else []
	var cupo: int = int(s.get("cupo", 0))
	# Una carita por puesto: los que trabajan con sus colores; los vacíos del cupo, en gris; los
	# que el cupo no pide, apenas marcados (se suben con "+")
	var ready: Array = workers.map(func(p): return portraits != null and portraits.get_for(p) != null)
	ready.append(portraits != null and portraits.silhouette() != null)
	var key := "%s|%d|%d|%s" % [str(workers.map(func(p): return p.id)), cupo, max_n, str(ready)]
	if key != _slots_key:
		_slots_key = key
		for c in _slots.get_children(): c.queue_free()
		for k in max_n:
			var p: Person = workers[k] if k < workers.size() else null
			_slots.add_child(_face(p, k < cupo, String(s.tipo)))
	var cap_n := mini(max_n, oxen.in_pen(int(s.id)).size()) if bool(info.get("corral", false)) and oxen != null else max_n
	_minus.disabled = cupo <= 0
	_plus.disabled = cupo >= cap_n
	_auto.set_pressed_no_signal(bool(s.get("auto", true)))
	_move_btn.get_parent().visible = info.has("zona")   # solo los oficios que trabajan en una zona
	if info.has("salina"):   # las salinas (11d): lo que hay en los estanques y lo que dan con este tiempo
		_zone_text.text = salt_text(Sites.salt_in(s), not GameClock.is_night_hour(Clock.hour), air_now.call() if air_now.is_valid() else 15.0,
			weather_now.call() if weather_now.is_valid() else {}, float(terrain.soil_at(s.pos.x, s.pos.z).get("salt", 1.0)) if terrain else 1.0)
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED if _zone_text.text.contains("no da") else UIStyle.INK_SOFT)
	elif info.has("sala"):   # el saladero (11e): la sal guardada y el pescado fresco que hay para salar
		var fresh: int = int(stocks.free_by_kind().get(String(info.sala.de), 0)) if stocks else 0
		var salt_piles: int = int(stocks.free_all().get(String(info.sala.con), 0)) if stocks else 0
		var left := Sites.salt_for_fish(s)
		_zone_text.text = salt_house_text(left, fresh, Decider.salt_wait(fresh > 0, left, salt_piles > 0))
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED if fresh <= 0 or (left <= 0 and salt_piles <= 0) else UIStyle.INK_SOFT)
	elif info.get("mercado", false):   # el puesto de mercado (10·4a): lo que guarda (solo los bienes de su rubro, incluida la ropa de paños: fase 9 de Gemini)
		var clothes := {}
		if String(s.get("rubro", "")) == "panos":
			var cp := Market.clothes_piles(s, stocks)
			for k in Marketplace.CLOTHES:
				clothes[k] = int(stocks.piles[cp[k]].n) if stocks != null and cp.has(k) else 0
		_zone_text.text = stall_text(Market.have(s), Market.caps(s), Market.homes_of(s, sites).size() if done else -1, s.has("mercado_de"), clothes)
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	elif info.get("caza", false):   # la cabaña del cazador (12b): las manadas de su zona, el límite y lo cazado
		_zone_text.text = hunt_text(wildlife, Sites.zone_center(s), float(info.zona)) if wildlife else ""
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED if _zone_text.text.begins_with("No hay") or _zone_text.text.contains("fuera de la zona") else UIStyle.INK_SOFT)
	elif Storage.is_store(s):   # el almacén y el granero (5.35): qué hacen los suyos (lo guardado y por qué esperan, más abajo)
		_zone_text.text = store_role_text(String(s.tipo))
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	elif info.get("corral", false):   # el corral (10·3b): qué hacen los boyeros (cada buey con su guía, en la parte c)
		_zone_text.text = "Arrastran troncos y piedras a las obras grandes. Sin nada que arrastrar, los boyeros ayudan como peones."
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	elif info.has("granja"):   # la granja (siembra): cuántos campos trabaja (las semillas van en sus filas)
		var n := 0
		if fields:
			for f in fields.fields:
				if Vector2(f.pos.x - s.pos.x, f.pos.z - s.pos.z).length() <= float(info.area): n += 1
		_zone_text.text = farm_fields_text(n)
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED if n == 0 else UIStyle.INK_SOFT)
	elif not info.has("cosecha"):   # los talleres (paso 11), la curtiduría y la curandera: sin zona que cosechar (antes caían abajo y la ficha se cortaba entera)
		var free: Dictionary = stocks.free_all(int(s.id)) if stocks else {}   # con su propio piso (la leche del corral de cabras: Stocks.keep_of, 8-dic)
		if info.has("taller"):
			var lines: PackedStringArray = []   # una por receta (el ahumadero: la carne y el pescado)
			for rc in Crafts.recipes(String(s.tipo)): lines.append(workshop_text(rc, int(free.get(String(rc.get("de", "")), 0)), int(free.get(String(rc.get("con", "")), 0))))
			if info.has("yacimiento") and String(s.estado) == "lista":   # la cantera, el barrero y la mina (7-dic, Deposits): cuánto le queda
				var yt := String(info.yacimiento)
				var yi := int(s.get("yac", -1))
				if yi < 0: yi = sites.deposits.pick(yt, s.pos)
				var ini := int(sites.deposits.list[yi].inicial) if yi >= 0 and yi < sites.deposits.list.size() else int(Deposits.KINDS[yt].inicial)
				lines.append(Deposits.left_text(yt, sites.deposits.left_for(s), ini))
			_zone_text.text = "\n".join(lines)
		elif info.get("secadero", false):   # el secadero (10-dic, Drying): en qué está la tanda y qué le hace el tiempo
			var wd: Dictionary = weather_now.call() if weather_now.is_valid() else {}
			_zone_text.text = Drying.state_text(s, air_now.call() if air_now.is_valid() else 10.0, float(wd.get("rain", 0.0))) if String(s.estado) == "lista" else "Seca el pescado al viento frío, sin sal ni leña: %d frescos dan %d secos en %d días de aire frío y seco. La lluvia y el calor lo arruinan en los palos." % [Drying.LOAD, Drying.yield_of({"colgado": Drying.LOAD}), roundi(Drying.DRY_H / 24.0)]
			if String(s.estado) == "lista" and Drying.phase(s) == "cargando" and int(free.get("pescado_fresco", 0)) <= 0: _zone_text.text += "\nNo hay pescado fresco en ninguna pila: espera que el pescador traiga."
		elif info.get("carbonera", false):   # la carbonera (7-dic): en qué está el montículo y si hay leña
			var state := Charcoal.state_text(s, float(Clock.day) * 24.0 + Clock.hour) if String(s.estado) == "lista" else "Hace carbón con leña: dos atados dan una bolsa, que calienta una casa como dos atados."
			_zone_text.text = state + ("" if int(free.get("leña", 0)) > 0 or int(s.get("carga", 0)) >= Charcoal.LOAD else "\nNo hay leña en ninguna pila: espera que la leñera traiga.")
		elif info.get("curte", false):
			_zone_text.text = "Curte las pieles y cose abrigos de piel." + ("" if int(free.get("piel", 0)) > 0 else "\nNo hay pieles en ninguna pila: espera que el cazador traiga.")
		elif info.get("vigia", false):   # la torre de vigía: qué hace el vigía (la revisión de Gemini, 8-dic: watch_text no se usaba)
			var guards: Array = Jobs.workers_of(people.all(), int(s.id)) if people else []
			if String(s.estado) != "lista" or guards.is_empty():
				_zone_text.text = "Un vigía con arco y flechas le tira a los lobos y jabalíes que se acerquen (hasta %d m)." % int(info.get("alcance", 30.0))
			else:
				var g: Person = guards[0]
				_zone_text.text = "El vigía: " + Watchtower.watch_text(Archery.armed(g), wildlife != null and Watchtower.target(s, wildlife) >= 0) + "."
		elif info.get("cura", false):   # la curandera (10-dic, la auditoría de las fichas: era la única que no decía qué hace)
			_zone_text.text = "Cura a los heridos y enfermos en su mesa o en sus %d camas, y junta hierbas de su huerta de la primavera al otoño." % int(info.get("camas_cura", 0))
		else: _zone_text.text = ""
		if Livestock.is_pen(String(s.tipo)):   # los corrales (7-dic): cuántos animales, lo que dan y el comedero; la quesería, abajo
			var pen := Livestock.state_text(s, GameClock.season_of(Clock.day)) if String(s.estado) == "lista" else "Viene con %d %ss." % [Livestock.initial_flock(String(s.tipo)), String(Livestock.info(String(s.tipo)).especie)]
			_zone_text.text = pen if _zone_text.text == "" else pen + "\n" + _zone_text.text
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED if _zone_text.text.count("No hay") >= maxi(Crafts.recipes(String(s.tipo)).size(), 1) or _zone_text.text.contains("hambre") or _zone_text.text.contains("Agotado") else UIStyle.INK_SOFT)   # con dos recetas (el ahumadero), rojo solo si a las dos les falta
	else:
		var tipo: String = String(info.cosecha)
		var now_h := float(Clock.day) * 24.0 + Clock.hour   # lo que descansa o se pescó de más no cuenta (H16-08)
		var left: int = harvest.left_in(Sites.zone_center(s), float(info.zona), tipo, Clock.day, now_h) if harvest else 0
		var what: Array = {"arbol": ["árbol", "árboles"], "bayas": ["mata con bayas", "matas con bayas"], "roca": ["roca", "rocas"], "pesca": ["lugar de pesca", "lugares de pesca"]}.get(tipo, [tipo, tipo])
		var sprouts: int = harvest.sprouts_in(Sites.zone_center(s), float(info.zona)) if harvest and tipo == "arbol" else 0
		var frozen: bool = left == 0 and tipo == "pesca" and harvest and harvest.why_none(Sites.zone_center(s), float(info.zona), "pesca", Clock.day, -1.0) == "helado"
		var rest_why: String = harvest.why_none(Sites.zone_center(s), float(info.zona), "pesca", Clock.day, now_h) if left == 0 and tipo == "pesca" and harvest and not frozen else ""
		if frozen:   # el lago, helado en invierno (11b): no es que no haya peces
			_zone_text.text = "El lago está helado: en invierno se pesca en el mar."
			_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED)
		elif rest_why == "agotado" or rest_why == "descansa":   # H16-08: no es que no haya lugares, es que se pescó de más
			_zone_text.text = "Se pescó de más: los peces de su zona vuelven de a poco." if rest_why == "agotado" else "Los lugares de pesca de su zona descansan unas horas."
			_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		elif left == 0 and (sprouts > 0 or (tipo == "arbol" and bool(s.get("replantar", false)))):   # replantar: no hay qué talar, pero crecen retoños
			_zone_text.text = ("No quedan árboles en su zona: crecen %d %s." % [sprouts, "retoño" if sprouts == 1 else "retoños"]) if sprouts > 0 else "No quedan árboles en su zona: replanta lo talado (crecen en %d días)." % Harvest.SPROUT_GROW_DAYS
			_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		elif left == 0:
			_zone_text.text = "No queda nada en su zona: ponela en otro lado o mové la zona."
			_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED)
		else:
			_zone_text.text = "En su zona: %d %s." % [left, what[0] if left == 1 else what[1]]
			if sprouts > 0: _zone_text.text += " Crecen %d %s." % [sprouts, "retoño" if sprouts == 1 else "retoños"]
			_zone_text.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	# Sus trabajadores duermen lejos (la auditoría del 7-dic: la pescadora caminaba toda la noche hasta su carpa)
	var far := far_beds_text(s, workers, sites, terrain.spawn if terrain else Vector3.INF)
	if far != "":
		_zone_text.text += ("\n" if _zone_text.text != "" else "") + far
		_zone_text.add_theme_color_override("font_color", UIStyle.INK_RED)
	# La cabaña del cazador (12c-2): si caza jabalíes
	_boar_btn.visible = done and info.get("caza", false)
	if _boar_btn.visible: _boar_btn.set_pressed_no_signal(bool(s.get("jabali", false)))
	_replant_btn.visible = done and Sites.can_replant(String(s.tipo))   # replantar su zona
	if _replant_btn.visible: _replant_btn.set_pressed_no_signal(bool(s.get("replantar", false)))
	_refresh_recipe(s, done)   # qué hace el taller de dos o más recetas (10-dic)
	# La leñera (paso 11): su meta, como los límites de Farthest Frontier
	_goal_row.visible = info.has("convierte")
	if info.has("convierte") and stocks:
		var homes := sites.homes_count()
		var goal := Sites.firewood_goal(s, homes)
		var fixed: bool = int(s.get("meta", -1)) >= 0
		_goal_n.text = str(goal)
		_goal_auto.visible = fixed
		_zone_text.text += "\n" + firewood_goal_text(sites.firewood_total(stocks), goal, homes, fixed)
	_refresh_limits(s)
	var parts: PackedStringArray = []
	var rotting := 0.0
	if stocks:
		var air: float = air_now.call() if air_now.is_valid() else 15.0
		var wet: float = wet_now.call() if wet_now.is_valid() else 0.0
		var capped := Decider.capped_outputs(s) if done else []   # lo que para al llenarse su pila (el tope por puesto, 9-dic)
		for i in stocks.piles.size():
			var pile: Dictionary = stocks.piles[i]
			if int(pile.get("obra", -1)) == int(s.id):
				parts.append(pile_words(String(pile.tipo), int(pile.n), String(pile.tipo) in capped))
				rotting += stocks.rot_rate(i, air, wet)
	_pile_text.text = "En su pila: " + (", ".join(parts) if not parts.is_empty() else "nada") + rot_note(rotting) + store_pickup_note(s)
	_pile_text.add_theme_color_override("font_color", UIStyle.INK_RED if rotting >= 3.0 else UIStyle.INK_SOFT)
	_pile_text.visible = not bool(info.get("corral", false)) and not bool(info.get("mercado", false)) and not bool(info.get("vigia", false)) and not Storage.is_store(s)   # el corral y el puesto no tienen pila (lo suyo es arrastrar o repartir); el almacén y el granero lo dicen en su grilla
	_rot_icon.visible = rotting >= 1.0
	_refresh_made(s)
	_refresh_piles(s, done)
	_refresh_crew(s)
	var adv: bool = _goal_row.visible or _limit_box.visible or _boar_btn.visible or _replant_btn.visible   # Avanzado, solo si tiene algo
	(_tab_btns[2] as Control).visible = adv
	if not adv and _tab == 2: _set_tab(0)

## El granero y el pozo terminados (10c): lo que guarda y lo que viene; a quién le da agua.
func _refresh_store(s: Dictionary, info: Dictionary, done: bool) -> void:
	_farm_box.visible = done and info.get("granja", false)
	if _farm_box.visible:
		for crop in _seed_n: (_seed_n[crop] as Label).text = "%d" % int(floor(float(stocks.seeds.get(crop, 0.0)))) if stocks else "0"
		var sheaves := 0
		if stocks:
			for p in stocks.piles:
				if int(p.get("obra", -1)) == int(s.id) and String(p.tipo) == "gavilla": sheaves += int(p.n)
		_sheaf_n.text = "%d" % sheaves
	_bell_btn.visible = done and info.get("campana", false)
	if _bell_btn.visible:
		var on := sites.ringing(int(s.id))
		_bell_btn.text = "  Ya pasó: que vuelvan a lo suyo  " if on else "  Tocar la campana  "
		_bell_btn.tooltip_text = "Todos se quedan adentro mientras suene; el cazador vigila." if not on else "Apaga la campana: todos vuelven a lo suyo."
	var keeps := Storage.is_store(s)
	_store.visible = done and (keeps or info.get("pozo", false) or info.get("cementerio", false) or info.get("fosa", false) or info.get("campana", false) or info.get("nasa", false))
	_store_total.visible = done and keeps
	_store_bar.visible = done and keeps
	for st_tipo in _store_rows: (_store_rows[st_tipo] as Control).visible = done and keeps and String(s.tipo) == st_tipo
	if not _store.visible: return
	if info.get("cementerio", false) or info.get("fosa", false):   # 11.5·4b: cuántos lugares quedan
		_store.text = burial_text(s, deaths)
		_store.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		return
	if info.get("campana", false):
		_store.text = "Suena: todos adentro de las casas; el cazador vigila." if sites.ringing(int(s.id)) else "Si hay lobos o un jabalí cerca de la aldea, tocala: todos se meten en las casas y el cazador sale."
		_store.add_theme_color_override("font_color", UIStyle.INK_RED if sites.ringing(int(s.id)) else UIStyle.INK_SOFT)
		return
	if info.get("nasa", false):   # la nasa (10-dic, Traps): sin puesto; lo que pica, lo de adentro, el desgaste y si alguien la revisa
		var wt: Dictionary = weather_now.call() if weather_now.is_valid() else {}
		_store.text = Traps.state_text(s, GameClock.season_of(Clock.day), float(wt.get("rain", 0.0)), float(Clock.day) * 24.0 + Clock.hour, trap_nobody(s), trap_room(s))
		if Traps.broken(s) and stocks:
			if stocks.amount("lino") <= 0: _store.text += "\nNo hay lino en ninguna pila: hace falta un campo de lino."
			elif Decider.near_pile(stocks, stocks.pile_of("lino", s.pos), s.pos) < 0: _store.text += "\nEl lino está lejos: hace falta una pila de lino a menos de %d m de la nasa." % int(Storage.HAUL_MAX_M)
		_store.add_theme_color_override("font_color", UIStyle.INK_RED if trap_nobody(s) != "" or Traps.broken(s) else UIStyle.INK_SOFT)
		return
	if info.get("pozo", false):
		_store.text = "Agua dulce: acá toman y llenan el balde los que viven cerca."
		_store.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		return
	# El almacén y el granero (5.35): lo guardado, una fila por cosa, y lo que hace su gente o por qué espera
	var have := {}
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if int(pile.get("obra", -1)) == int(s.id): have[String(pile.tipo)] = int(pile.n)
	var total := 0
	for k in have: total += int(have[k])
	_store_total.text = "Guardado: %d / %d" % [total, Storage.cap_of(s)] if Storage.cap_of(s) > 0 else "Guardado: %d (sin tope)" % total   # el depósito, sin tope
	_store_bar.visible = Storage.cap_of(s) > 0
	_store_bar.max_value = maxf(float(Storage.cap_of(s)), 1.0)
	_store_bar.value = float(total)
	var labels: Dictionary = _store_n.get(String(s.tipo), {})
	for k in labels: (labels[k] as Label).text = "%d" % int(have.get(k, 0))
	var cells: Dictionary = _store_cells.get(String(s.tipo), {})
	for k in cells:   # lo apagado se ve apagado (la tanda de almacenes)
		var on := Storage.accepts(s, String(k))
		(cells[k] as Control).modulate = Color(1, 1, 1, 1) if on else STORE_OFF
		(cells[k] as Control).tooltip_text = store_cell_tip(String(k), on)
	var workers := 0
	if people:
		for p in people.all():
			if int(p.job) == int(s.id): workers += 1
	_store.text = store_note(String(s.tipo), workers, sites.store_coming(int(s.id)), Storage.wait_why(s, stocks, sites) if workers > 0 else "")
	_store.add_theme_color_override("font_color", UIStyle.INK_RED if workers == 0 or (Storage.cap_of(s) > 0 and total >= Storage.cap_of(s)) else UIStyle.INK_SOFT)

## Qué hace la gente de un almacén, granero o depósito (puro; el depósito, la tanda de almacenes).
static func store_role_text(tipo: String) -> String:
	match tipo:
		"almacen": return "Traen con la carretilla lo que hacen los talleres y lo guardan cerca de las casas."
		"deposito": return "Traen con la carretilla los troncos del leñador y la piedra de la cantera. Sin nada que traer, ayudan como peones."
	return "Traen con la carretilla la comida de las pilas y la guardan bajo techo: se pudre más despacio."

## Cómo se ve un casillero apagado (la tanda de almacenes): gris y transparente.
const STORE_OFF := Color(0.55, 0.55, 0.55, 0.45)

## Lo que dice un casillero al pasar el mouse (puro): qué es, si se guarda y qué hace el clic.
static func store_cell_tip(kind: String, on: bool) -> String:
	var what := UIStyle.first_upper(String(Stocks.catalog(kind).get("varios", Stocks.catalog(kind).get("nombre", kind))))
	return "%s: se guarda acá. Clic para no traerlo más." % what if on else "%s: apagado, no se trae (lo que ya hay se queda). Clic para volver a guardarlo." % what

## Prende o apaga una cosa del almacén, granero o depósito elegido (el clic en su casillero; también las sondas).
func toggle_store_kind(kind: String) -> void:
	if sites == null: return
	var s := sites.get_site(selected)
	if not Storage.is_store(s): return
	sites.set_store_kind(selected, kind, not Storage.accepts(s, kind))
	if _panel: _refresh()

## Si sus trabajadores duermen lejos de donde trabajan (puro con los datos; la auditoría del 7-dic): el que más lejos,
## a más de BuildTool.FAR_WORK_M, y el remedio que ya hace el juego solo (Homes: el que trabaja lejos se muda a la
## casa más cerca de su trabajo). "" si duermen cerca. `camp`: donde duermen los que no tienen casa.
static func far_beds_text(s: Dictionary, workers: Array, sites: Sites, camp: Vector3) -> String:
	if s.is_empty() or workers.is_empty() or sites == null: return ""
	var work: Vector3 = Sites.zone_center(s) if Sites.BUILDINGS[s.tipo].has("zona") else s.pos
	var worst := 0.0
	for p in workers:
		var h := Homes.home_of(p, sites)
		var bed: Vector3 = Sites.door_of(h) if not h.is_empty() else camp
		if bed == Vector3.INF: continue
		worst = maxf(worst, Vector2(bed.x - work.x, bed.z - work.z).length())
	if worst <= BuildTool.FAR_WORK_M: return ""
	return "Sus trabajadores duermen a %d m: hacé una choza al lado y se mudan solos." % roundi(worst)

## Lo que hace un taller con cada tanda (puro, paso 11) y, si en ninguna pila hay su insumo o su leña, que espera.
## `have_in`/`have_fuel`: lo libre de cada uno en todas las pilas.
static func workshop_text(t: Dictionary, have_in: int, have_fuel: int) -> String:
	var que := String(t.get("que", ""))
	var de := String(t.get("de", ""))
	var con := String(t.get("con", ""))
	var made := Stocks.count_words(String(t.get("a", "")), int(t.get("n_a", 1)))
	var out := que.substr(0, 1).to_upper() + que.substr(1)
	if de == "": out += ": cada vez saca %s." % made
	else:
		var n_de := int(t.get("n_de", 1))
		out += ": %s%s %s %s." % [Stocks.count_words(de, n_de), (" y " + Stocks.count_words(con, int(t.get("n_con", 1)))) if con != "" else "", "dan" if n_de > 1 or con != "" else "da", made]
		if have_in <= 0: out += "\nNo hay %s en ninguna pila: espera." % String(Stocks.catalog(de).get("nombre", de))
		elif con != "" and have_fuel <= 0: out += "\nNo hay %s en ninguna pila para el fuego: espera." % String(Stocks.catalog(con).get("nombre", con))
	return out

## Quién se lleva lo de las pilas de un taller (5.35, la nota de la referencia: "los almaceneros lo llevan al
## almacén"), cosa por cosa y con la misma regla que ellos (Storage.skip_why: 5.36, el revisor), o "" si nadie
## guarda lo que hace. Con una sola cosa, la frase corta; con varias (el cazador: carne y pieles), una por cosa.
func store_pickup_note(s: Dictionary) -> String:
	if Storage.is_store(s) or stocks == null or sites == null: return ""
	var own: Array = []
	for i in stocks.piles.size():
		if int(stocks.piles[i].get("obra", -1)) == int(s.id): own.append(i)
	var parts: PackedStringArray = []
	var short := ""
	var uses := Storage.inputs_of(s)
	for i in own:
		var kind := String(stocks.piles[i].tipo)
		if kind in uses: continue   # lo suyo para trabajar (los arcos del cazador, la gavilla de la granja): no es para llevar
		var what := String(Stocks.catalog(kind).get("nombre", kind))
		var best_rank := 0   # 4: insumo al lado; 3: almacén cerca y con gente; 2: cerca sin gente; 1: lejos (fase 9 de Gemini: no cortar en el primer almacén)
		var best_part := ""
		var best_short := ""
		var best_d := INF
		for st in sites.sites:
			if String(st.estado) != "lista" or not Storage.is_store(st): continue
			var why := Storage.skip_why(st, stocks, sites, i)
			if why == "no la guarda" or why == "otro almacén" or why == "apagado": continue
			var d := Vector2(st.pos.x - s.pos.x, st.pos.z - s.pos.z).length()
			if why == "insumo":
				best_rank = 4
				best_part = "%s quedan para el taller de al lado" % what if what.ends_with("s") else "%s queda para el taller de al lado" % what
				best_short = ""
				break
			elif why == "":
				var workers := 0
				if people:
					for p in people.all():
						if int(p.job) == int(st.id): workers += 1
				var who := "los " + keepers_of(String(st.tipo))
				var rnk := 3 if workers > 0 else 2
				if rnk > best_rank or (rnk == best_rank and d < best_d):
					best_rank = rnk
					best_d = d
					if workers > 0:
						best_part = "%s llevan %s %s" % [who, what, Sites.named(String(st.tipo), "a")]
						best_short = "%s lo llevan %s" % [who, Sites.named(String(st.tipo), "a")]
					else:
						best_part = "%s no tiene gente: nadie lleva %s" % [Sites.named(String(st.tipo)), what]
						best_short = "%s no tiene gente: nadie lo lleva" % Sites.named(String(st.tipo))   # sin capitalize: en Godot pone mayúscula a cada palabra
			elif why == "al lado" and 2 >= best_rank:   # ya tiene un almacén pegado (< MIN_M, lo que devuelve Storage._skip): no decir que otro queda lejos
				best_rank = 2
				best_d = d
				best_part = ""
				best_short = ""
			elif why == "lejos" and (1 > best_rank or (1 == best_rank and d < best_d)):
				best_rank = 1
				best_d = d
				best_part = "queda lejos %s (a más de %d m): hacé otro cerca" % [Sites.named(String(st.tipo), "de"), roundi(Storage.PERISH_HAUL_M if Storage.urgency(stocks.piles[i]) > 0.0 else Storage.HAUL_MAX_M)]
				best_short = best_part
		if best_rank > 0 and best_part != "":
			parts.append(best_part)
			short = best_short
	if parts.is_empty(): return ""
	if own.size() == 1: return " — %s." % short if short != "" else " — %s." % parts[0]
	return " — " + "; ".join(parts) + "."

## Cómo se llama la gente de un almacén, granero o depósito (puro): "almaceneros", "despenseros", "acopiadores".
static func keepers_of(tipo: String) -> String:
	return String(Sites.BUILDINGS.get(tipo, {}).get("oficios", "despenseros"))

## La línea de abajo de la ficha del almacén o el granero (puro, 5.35): quién lo llena o por qué no.
static func store_note(tipo: String, workers: int, coming: int, wait: String) -> String:
	var who := keepers_of(tipo)
	var from := {"almacen": "los talleres", "deposito": "las pilas del leñador y la cantera"}.get(tipo, "las pilas de comida") as String
	if workers == 0: return "Sin %s: nadie trae nada. Sumá gente con el +." % who
	if coming > 0: return "Los %s traen %d más desde %s." % [who, coming, from]
	if wait != "": return "Los %s esperan: %s." % [who, wait]
	return "Los %s van a buscar a %s; los vecinos y el mercader sacan de acá." % [who, from]

## Las carretillas del depósito o el granero (10·2): una medalla por cada una, la que está en la
## mano de alguien cargada ("En uso") y la otra vacía ("Estacionada"). Se rehace solo si cambió.
func _refresh_barrows(s: Dictionary) -> void:
	var cap := Barrows.capacity_of(s)
	_barrow_row.visible = cap > 0
	if cap <= 0: return
	var used := sites.barrows.held(int(s.id))
	var want: Array = []
	for i in cap: want.append(i < used)
	if _barrow_row.get_meta("estado", []) == want: return
	_barrow_row.set_meta("estado", want)
	for c in _barrow_row.get_children(): c.queue_free()
	for in_use in want:
		var f := PanelContainer.new()
		f.add_theme_stylebox_override("panel", UIStyle.field(4.0))
		f.tooltip_text = barrow_tip(in_use)
		_barrow_row.add_child(f)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		f.add_child(v)
		var ic := UIStyle.resource_icon("barrow_full" if in_use else "barrow", 46)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := _label(barrow_words(in_use), 14, UIStyle.INK if in_use else UIStyle.INK_SOFT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)

## Los bueyes del corral (10·3c; panel 2 de la referencia de la interfaz): por cada uno, su medalla, la
## cara de su guía, qué hace ("Arrastrando troncos" o "Sin guía") y el botón para asignarle un boyero o
## liberarlo (sube o baja el cupo del corral). Se rehace solo si cambió.
func _refresh_oxen(s: Dictionary, info: Dictionary, done: bool) -> void:
	var on: bool = done and bool(info.get("corral", false)) and oxen != null and people != null
	_oxen_box.visible = on
	if not on: return
	var mine := oxen.in_pen(int(s.id))
	var workers: Array = Jobs.workers_of(people.all(), int(s.id)).map(func(p): return p.id)
	var guides := oxen.guides_in(int(s.id), workers)
	var rows: Array = []
	for i in mine.size():
		var ox: Dictionary = mine[i]
		var g: Person = people.get_person(int(guides[i])) if int(guides[i]) >= 0 else null
		var led := g != null and oxen.leader_of(int(ox.id)) == g.id
		var claimed := g != null and oxen.guide_of(int(ox.id)) == g.id and not led
		rows.append([int(ox.id), String(ox.nombre), g.id if g else -1, Oxen.status_words(g != null, claimed, led, g.carry if g else "", g.carry_n if g else 0, g.step if g else 0)])
	var cupo := int(s.get("cupo", 0))
	var top := int(info.get("puestos", 0))
	var can_add := cupo < mini(top, mine.size())   # más boyeros que bueyes no sirve (el revisor)
	# Las caras se piden y llegan después (Portraits): si no se cuenta si ya están, la fila quedaba con el marco vacío
	var faces: Array = rows.map(func(r): return portraits != null and (portraits.get_for(people.get_person(int(r[2]))) != null if int(r[2]) >= 0 else portraits.silhouette() != null))
	var key := "%d|%s|%d|%s|%s|%s" % [int(s.id), str(rows), cupo, str(faces), str(can_add), str(workers)]
	if _oxen_box.get_meta("estado", "") == key: return
	_oxen_box.set_meta("estado", key)
	for c in _oxen_box.get_children(): c.queue_free()
	var site_id := int(s.id)
	if rows.is_empty():   # un segundo corral, o uno recién terminado antes de que se muden
		var empty := _label("Sin bueyes: viven en el primer corral con lugar.", 13, UIStyle.INK_SOFT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(290, 0)
		_oxen_box.add_child(empty)
		return
	for r in rows:
		var g: Person = people.get_person(int(r[2])) if int(r[2]) >= 0 else null
		var f := PanelContainer.new()
		f.add_theme_stylebox_override("panel", UIStyle.field(4.0))
		_oxen_box.add_child(f)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		f.add_child(h)
		var medal := UIStyle.resource_icon("ox", 46)
		medal.tooltip_text = "El buey " + String(r[1])
		h.add_child(medal)
		h.add_child(_face(g, g != null, "corral", ("%s, su guía" % g.name) if g else "Sin guía: asigná un boyero"))
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(v)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		v.add_child(line)
		var tone := String(r[3][1])
		if tone == "aviso": line.add_child(UIStyle.resource_icon("warning", 18))
		line.add_child(_label("%s · %s" % [String(r[1]), String(r[3][0])], 14, UIStyle.INK_RED if tone == "aviso" else (OX_OK if tone == "ok" else UIStyle.INK)))
		var b := Button.new()
		b.text = ox_button_words(g != null)
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		if g == null:
			b.disabled = not can_add
			b.tooltip_text = ox_add_tip(can_add)
			b.pressed.connect(func(): sites.set_cupo(site_id, int(sites.get_site(site_id).get("cupo", 0)) + 1))
		else:
			var who := g.id
			b.disabled = not workers.has(who)   # lo lleva alguien que no es boyero de este corral: no se libera desde acá
			b.tooltip_text = "%s vuelve a ser peón. Si está arrastrando, termina el viaje." % g.name
			b.pressed.connect(func(): _release_guide(site_id, who))
		v.add_child(b)

const OX_OK := Color(0.20, 0.42, 0.13)   ## "Arrastrando troncos": verde, como la tilde de la referencia

## Libera al guía de ESA fila (no al que viva más lejos, que es a quién saca el "−" de los puestos): deja
## el puesto y el cupo baja uno. Si está arrastrando, termina el viaje con su plan (el revisor).
func _release_guide(site_id: int, who: int) -> void:
	var p: Person = people.get_person(who) if people else null
	if p == null or p.job != site_id: return
	p.job = -1
	sites.set_cupo(site_id, int(sites.get_site(site_id).get("cupo", 0)) - 1)

## Lo que dice "Asignar guía" (puro): sube el cupo, o por qué no sirve subirlo.
static func ox_add_tip(can_add: bool) -> String:
	return "Un peón pasa a ser su boyero." if can_add else "No hay peones libres para guiarlo: el corral ya pide un boyero por buey."

## Lo que dice el panel de un cementerio o una fosa común (puro, 11.5·4b). Con `deaths`, abajo, lo que
## dice la lápida de los últimos enterrados ahí (11.5·4c): "Ilda Corvo · 71 años · de vejez".
const EPITAPHS_SHOWN: int = 5
static func burial_text(s: Dictionary, deaths: Deaths = null) -> String:
	var head := _burial_head(s)
	if deaths == null or not bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)): return head
	var here: Array = []
	for plot in s.get("tumbas", {}):
		var rec := deaths.get_dead(int(s.tumbas[plot]))
		if not rec.is_empty() and int(rec.tumba) >= 0: here.append(rec)   # la que se está cavando todavía no tiene lápida
	if here.is_empty(): return head
	here.sort_custom(func(a, b): return float(a.get("enterrado", 0.0)) > float(b.get("enterrado", 0.0)))
	var lines: Array = [head, "Acá descansan:"]
	for rec in here.slice(0, EPITAPHS_SHOWN): lines.append("· " + Deaths.epitaph(rec))
	if here.size() > EPITAPHS_SHOWN: lines.append("y %d más." % (here.size() - EPITAPHS_SHOWN))
	return "\n".join(lines)

static func _burial_head(s: Dictionary) -> String:
	if bool(Sites.BUILDINGS[s.tipo].get("fosa", false)):
		var n := int(s.get("cuerpos", 0))
		if n >= Sites.FOSA_CAP: return "Llena y tapada: para seguir, cavá otra."
		return "Para los que no son de la aldea, sin nombre ni luto. %d de %d cuerpos." % [n, Sites.FOSA_CAP]
	var cap := Cemetery.capacity(int(s.get("columnas", Cemetery.COLS.x)), int(s.get("filas", Cemetery.ROWS.x)))
	var used := (s.get("tumbas", {}) as Dictionary).size()
	if used >= cap: return "Lleno: %d tumbas. Trazá otro para los que vengan." % cap
	return "%d de %d tumbas ocupadas." % [used, cap]

## Lo que guarda el puesto de mercado (puro, 10·4a) y, terminado, cuántas casas abastece (10·4c).
## En el mercado por área muestra solo los bienes de su rubro (y la ropa en el de paños: fase 9 de Gemini).
static func stall_text(have: Dictionary, caps: Dictionary, homes: int = -1, area := false, clothes: Dictionary = {}) -> String:
	var parts: PackedStringArray = []
	if int(caps.get("comida", 0)) > 0:
		parts.append("%d de %d raciones" % [int(have.get("comida", 0)), int(caps.comida)])
	if int(caps.get("leña", 0)) > 0:
		parts.append("%d de %d atados de leña (o bolsas de carbón)" % [int(have.get("leña", 0)), int(caps["leña"])])
	if int(caps.get("agua", 0)) > 0:
		parts.append("%d de %d tragos de agua" % [int(have.get("agua", 0)), int(caps.agua)])
	if not clothes.is_empty():
		var c_names := {"abrigo": "abrigos", "ropa": "túnicas", "zapatos": "pares de zapatos"}
		for k in Marketplace.CLOTHES:
			if clothes.has(k):
				parts.append("%d de %d %s" % [int(clothes[k]), Market.CLOTHES_CAP, String(c_names.get(k, k))])
	var joined := ""
	if parts.is_empty(): joined = "nada todavía"
	elif parts.size() == 1: joined = parts[0]
	else: joined = ", ".join(parts.slice(0, parts.size() - 1)) + " y " + parts[parts.size() - 1]
	var t := "Guarda %s." % joined
	if homes < 0: return t
	return t + "\n" + homes_words(homes, area)

## Cuántas casas abastece el puesto, en palabras (puro, 10·4c). `area`: el del mercado por área (5.51), sin rango: a toda
## la aldea, las más cerca primero.
static func homes_words(n: int, area := false) -> String:
	if area:
		if n <= 0: return "Todavía no hay casas en la aldea."
		return "Abastece a toda la aldea (%s), las más cerca primero." % ("una casa" if n == 1 else "%d casas" % n)
	if n <= 0: return "No abastece ninguna casa: no hay casas a menos de %d m." % int(Market.RADIUS)
	return "Abastece %s: les lleva comida, leña y agua." % ("una casa" if n == 1 else "%d casas" % n)

## El botón de cada buey (puro).
static func ox_button_words(has_guide: bool) -> String:
	return "Liberar guía" if has_guide else "Asignar guía"

## Lo que dice cada medalla de carretilla (puro).
static func barrow_words(in_use: bool) -> String:
	return "En uso" if in_use else "Estacionada"

static func barrow_tip(in_use: bool) -> String:
	return "Alguien la está usando: lleva lo de cuatro viajes a mano y la trae de vuelta." if in_use else "Lista para el próximo viaje largo: la saca el que tiene que llevar dos cargas o más."

## Lo que dice el panel del saladero (puro, 11e): para cuántos pescados alcanza la sal guardada, cuánto
## pescado fresco hay y, si espera, por qué.
static func salt_house_text(salt_left: int, fresh: int, wait: String) -> String:
	var salt := "Sal para %s." % ("un pescado" if salt_left == 1 else "%d pescados" % salt_left) if salt_left > 0 else "Sin sal guardada."
	if wait != "": return salt + " Espera: " + wait + "."
	return salt + " Pescado fresco para salar: %d." % fresh

const GOAL_STEP: int = 5   ## de a cuánto cambia la meta de la leñera

## Lo que dice el panel de la leñera de su meta (puro, paso 11): cuánta leña hay (en las pilas y en
## las casas), la meta y de dónde sale; llegada la meta, que espera.
static func firewood_goal_text(have: float, goal: int, homes: int, fixed: bool) -> String:
	var why := "la fijaste vos" if fixed else ("sugerida: la reserva" if homes <= 0 else "sugerida: lo que %s en invierno, más una reserva" % ("pide la casa" if homes == 1 else "piden las %d casas" % homes))
	if have >= float(goal): return "Hay %d atados: llegó a la meta (%d, %s). Espera a que baje." % [int(floor(have)), goal, why]
	return "Leña: %d de %d (%s)." % [int(floor(have)), goal, why]

## Lo que dice el panel de la granja de sus campos (puro, siembra): cuántos trabaja, o que trace uno.
static func farm_fields_text(n: int) -> String:
	var reach := int(Sites.BUILDINGS.granja.area)
	if n <= 0: return "Sin campos: trazá uno a menos de %d m (C)." % reach
	return "Trabaja %s a menos de %d m." % ["un campo" if n == 1 else "%d campos" % n, reach]

## Lo que hay en la despensa, dicho (puro, 10a): "3 galletas, 2 quesos y un pescado" o "Vacía".
## `food_m`: a cuántos m de la puerta queda la comida libre más cerca (0 si la trae el mercader). Vacía y con la
## comida a más de PeopleBalance.HOME_STOCK_M, nadie la va a traer (Decider: comen donde la encuentran) y lo dice
## (la auditoría del 7-dic: la casa del tejero, junto al horno, decía "que traigan" y nadie traía nada).
static func pantry_words(pantry: Dictionary, food_m: float = 0.0) -> String:
	var parts: PackedStringArray = []
	for k in pantry:
		if int(pantry[k]) > 0: parts.append(Stocks.count_words(k, int(pantry[k])))
	if parts.is_empty() and food_m > PeopleBalance.HOME_STOCK_M:
		if food_m == INF: return "Vacía: no hay comida libre en las pilas."
		return "Vacía: la comida más cerca queda a %d m y de más de %d m no la traen. Poné un granero o un puesto de mercado cerca." % [roundi(food_m), roundi(PeopleBalance.HOME_STOCK_M)]
	if parts.is_empty(): return "Vacía: que traigan de las pilas."
	var text := parts[0] if parts.size() == 1 else ", ".join(parts.slice(0, parts.size() - 1)) + " y " + parts[parts.size() - 1]
	return text.substr(0, 1).to_upper() + text.substr(1) + "."

## Lo que dicen los estanques de una salina (puro, 11d): cuánta sal hay para rastrillar y cuánto
## dan con este tiempo, o por qué ahora no dan.
static func salt_text(ready: float, day: bool, air_c: float, w: Dictionary, soil_salt: float) -> String:
	var n := floori(ready)
	var first := "En los estanques: %s para rastrillar." % Stocks.count_words("sal", n) if n >= 1 else "Los estanques se están secando."
	var why := PeopleBalance.salt_why_not(day, air_c, w)
	if why != "" and why != "de noche no evapora": return first + " Ahora no da sal: %s." % why
	var per_day := PeopleBalance.salt_rate(true, air_c, w, soil_salt) * PeopleBalance.SALT_DAY_HOURS
	if per_day < 0.5: return first + " Con este tiempo casi no da."
	if per_day < 1.5: return first + " Con este tiempo, un saco por día."
	return first + " Con este tiempo, unos %d sacos por día." % roundi(per_day)

## Lo que se pudre de una pila, dicho (puro, 11c): "" si casi nada; si no, cuánto por día.
static func rot_note(per_day: float) -> String:
	if per_day < 0.5: return ""
	if per_day < 1.5: return " · se pudre uno por día"
	return " · se pudren unos %d por día" % roundi(per_day)

## El retrato de un trabajador (como los de la referencia): su cara, dibujada desde su modelo
## (Portraits). Un puesto vacío que el cupo pide, la silueta oscura; uno que no pide, apagado.
func _face(p: Person, wanted: bool, tipo: String, tip: String = "") -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(46, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.21, 0.14) if p else Color(0.22, 0.16, 0.11)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.72, 0.53, 0.25) if (p or wanted) else Color(0.45, 0.36, 0.24)
	sb.set_corner_radius_all(23 if CardSkin.tex("aldeano") else 4)   # redondas, como los aldeanos del kit de Gemini (10-dic)
	sb.set_content_margin_all(3 if CardSkin.tex("aldeano") else 2)   # que la cara no tape el aro en las diagonales (el revisor)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # redonda aunque la fila sea más alta (los bueyes)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", sb)
	if CardSkin.tex("aldeano"): frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var tex: Texture2D = null
	if portraits: tex = portraits.get_for(p) if p else portraits.silhouette()
	if p == null and CardSkin.tex("aldeano_pedido"):   # el puesto libre: la silueta del kit, sin el marco de la cara
		frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		frame.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
		tex = CardSkin.tex("aldeano_pedido" if wanted else "aldeano_apagado")
		if tex == null: tex = CardSkin.tex("aldeano_pedido")
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(40, 40)
	frame.add_child(tr)
	if not p and not wanted: frame.modulate = Color(1, 1, 1, 0.45)
	frame.tooltip_text = tip if tip != "" else (("%s, %s" % [p.name, Jobs.title(tipo, p.sex)]) if p else ("Puesto libre" if wanted else "Puesto sin pedir: subilo con +"))
	return frame

## Lo que dice una casa de su leña (puro): la cantidad ("5 / 8", redondeada para arriba: con un
## resto ya hay fuego), cuánto alcanza con el aire de afuera, si hay fuego y si hay que avisar.
## `have` es el calor (Sites.heat_of, 7-dic); con carbón (`coal`, en bolsas) la cantidad son los bultos
## (atados más bolsas, contra el tope de la casa) y se dice cuánto es carbón: "5 / 8 · 3 de carbón".
static func home_firewood(have: float, air_c: float, lived: bool = true, coal: float = 0.0) -> Dictionary:
	var bundles := have - coal * (PeopleBalance.CHARCOAL_HEAT - 1.0)
	var amount := "%d / %d" % [int(ceil(bundles - 0.0001)), int(PeopleBalance.HOME_FIREWOOD)]
	if coal > 0.0: amount += " · %d de carbón" % int(ceil(coal - 0.0001))
	if not lived:   # sin gente no se prende el fuego: no quema ni hace falta avisar
		return {"cantidad": amount, "alcanza": "nadie vive acá", "fuego": false, "aviso": false}
	var days := Climate.burn_rate(air_c) * 24.0
	var lasts := INF if days <= 0.0 else have / days
	var text := "sin leña"
	if have > 0.0:
		if lasts == INF: text = "no hace falta: templado"
		elif lasts >= 1.0: text = "alcanza %d %s" % [int(floor(lasts)), "día" if int(floor(lasts)) == 1 else "días"]
		else: text = "alcanza menos de un día"
	return {"cantidad": amount, "alcanza": text, "fuego": have > 0.0, "aviso": have <= 0.0 and air_c < PeopleBalance.HOME_COLD_C}

## La casa terminada (11a, panel 5 de la referencia): las caras de los que viven ahí (y las
## camas libres), la leña con su ícono, cuánto alcanza y el calor (la llama, gris sin fuego).
func _refresh_home(s: Dictionary, info: Dictionary, done: bool) -> void:
	var is_home: bool = done and info.has("camas")
	_home.visible = is_home
	if not is_home: return
	var residents: Array = people.all().filter(func(p): return p.home == int(s.id)) if people else []
	var beds := Sites.beds_of(s)
	var ready: Array = residents.map(func(p): return portraits != null and portraits.get_for(p) != null)
	ready.append(portraits != null and portraits.silhouette() != null)
	var key := "%s|%d|%s" % [str(residents.map(func(p): return p.id)), beds, str(ready)]
	if key != _beds_key:
		_beds_key = key
		for c in _beds.get_children(): c.queue_free()
		for k in beds:
			var p: Person = residents[k] if k < residents.size() else null
			_beds.add_child(_face(p, true, String(s.tipo), p.name if p else "Cama libre"))
	var air: float = air_now.call() if air_now.is_valid() else 15.0
	var w := home_firewood(Sites.heat_of(s), air, sites.lived(int(s.id)), Sites.charcoal_of(s))
	_wood_n.text = String(w.cantidad)
	_wood_n.add_theme_color_override("font_color", UIStyle.INK_RED if bool(w.aviso) else UIStyle.INK)
	_lasts.text = String(w.alcanza)
	_lasts.add_theme_color_override("font_color", UIStyle.INK_RED if bool(w.aviso) else UIStyle.INK)
	_warm_icon.modulate = Color.WHITE if bool(w.fuego) else Color(0.32, 0.30, 0.28, 0.55)
	_warm_box.tooltip_text = "El fuego prendido: adentro abriga mucho." if bool(w.fuego) else "Sin fuego: abrigan las paredes solas. Que traigan leña."
	var stored := Sites.pantry_total(s)
	_pantry_n.text = "%d / %d" % [stored, Sites.food_room_of(s, sites.season)]   # desde el otoño, con lo del invierno (5.30)
	_pantry_n.add_theme_color_override("font_color", UIStyle.INK_RED if stored <= 0 and sites.lived(int(s.id)) else UIStyle.INK)
	var food_m := 0.0   # vacía: ¿hay comida a mano para traer? (o se la trae el mercader)
	if stored <= 0 and stocks and not Market.covers(sites, s, "comida", -1.0, float(stored + sites.food_coming(int(s.id))), float(Sites.food_low_for(s, sites.season))):   # como el Decider (el revisor)
		food_m = INF
		var door := Sites.door_of(s)
		for k in stocks.free_by_kind():
			var fi := stocks.pile_of(k, door)
			if fi >= 0: food_m = minf(food_m, Vector2(stocks.piles[fi].uso.x - door.x, stocks.piles[fi].uso.z - door.z).length())
	_pantry_text.text = pantry_words(Sites.pantry_of(s), food_m)
	_water_n.text = "%d / %d" % [Sites.water_of(s), Sites.water_room_of(s, sites.season)]
	_water_n.add_theme_color_override("font_color", UIStyle.INK_RED if Sites.water_of(s) <= 0 and sites.lived(int(s.id)) else UIStyle.INK)

func _build_home(box: VBoxContainer) -> void:
	_home = VBoxContainer.new()
	_home.name = "Casa"
	_home.add_theme_constant_override("separation", 6)
	_home.visible = false
	box.add_child(_home)
	_build_grow(box)
	_home.add_child(_label("VIVEN", 13, UIStyle.INK_SOFT))
	_beds = HBoxContainer.new()
	_beds.add_theme_constant_override("separation", 4)
	_beds.alignment = BoxContainer.ALIGNMENT_CENTER
	_home.add_child(_beds)
	var wood := PanelContainer.new()   # "Leña  [atado] 5 / 8"
	wood.name = "Lena"
	wood.add_theme_stylebox_override("panel", UIStyle.field())
	_home.add_child(wood)
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 8)
	wood.add_child(wrow)
	var wi := UIStyle.resource_icon("firewood", 36)   # el ícono grande a la izquierda (panel 7 de la referencia)
	wi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrow.add_child(wi)
	var wl := _label("Leña", 16, UIStyle.INK)
	if UIStyle.title_font(): wl.add_theme_font_override("font", UIStyle.title_font())
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrow.add_child(wl)
	_wood_n = _label("", 18, UIStyle.INK)
	if UIStyle.title_font(): _wood_n.add_theme_font_override("font", UIStyle.title_font())
	wrow.add_child(_wood_n)
	var pantry := PanelContainer.new()   # "Despensa  [comida] 7 / 12" (10a)
	pantry.name = "Despensa"
	pantry.add_theme_stylebox_override("panel", UIStyle.field())
	pantry.tooltip_text = "La comida guardada en la casa: comen de acá y la llenan de las pilas más cerca"
	_home.add_child(pantry)
	var prow2 := HBoxContainer.new()
	prow2.add_theme_constant_override("separation", 8)
	pantry.add_child(prow2)
	var pi := UIStyle.resource_icon("food", 36)
	pi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow2.add_child(pi)
	var pl := _label("Despensa", 16, UIStyle.INK)
	if UIStyle.title_font(): pl.add_theme_font_override("font", UIStyle.title_font())
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow2.add_child(pl)
	_pantry_n = _label("", 18, UIStyle.INK)
	if UIStyle.title_font(): _pantry_n.add_theme_font_override("font", UIStyle.title_font())
	prow2.add_child(_pantry_n)
	_pantry_text = _label("", 13, UIStyle.INK_SOFT)
	_pantry_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pantry_text.custom_minimum_size = Vector2(290, 0)
	_home.add_child(_pantry_text)
	var water := PanelContainer.new()   # "Agua  [balde] 3 / 6" (10b)
	water.name = "Agua"
	water.add_theme_stylebox_override("panel", UIStyle.field())
	water.tooltip_text = "El agua de la casa: toman de acá y la traen en el balde del pozo o del lago"
	_home.add_child(water)
	var wr := HBoxContainer.new()
	wr.add_theme_constant_override("separation", 8)
	water.add_child(wr)
	var wic := UIStyle.resource_icon("water", 36)
	wic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wr.add_child(wic)
	var wlb := _label("Agua", 16, UIStyle.INK)
	if UIStyle.title_font(): wlb.add_theme_font_override("font", UIStyle.title_font())
	wlb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wr.add_child(wlb)
	_water_n = _label("", 18, UIStyle.INK)
	if UIStyle.title_font(): _water_n.add_theme_font_override("font", UIStyle.title_font())
	wr.add_child(_water_n)
	var two := HBoxContainer.new()   # "[reloj] alcanza 2 días"  y  "Calor [llama]"
	two.add_theme_constant_override("separation", 6)
	_home.add_child(two)
	var lb := PanelContainer.new()
	lb.add_theme_stylebox_override("panel", UIStyle.field(4.0))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	two.add_child(lb)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 5)
	lb.add_child(lrow)
	var clock := TextureRect.new()
	clock.texture = load("res://assets/ui/hud/icon_clock.png") if ResourceLoader.exists("res://assets/ui/hud/icon_clock.png") else null
	clock.custom_minimum_size = Vector2(22, 22)
	clock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lrow.add_child(clock)
	_lasts = _label("", 14, UIStyle.INK)
	lrow.add_child(_lasts)
	_warm_box = PanelContainer.new()
	_warm_box.add_theme_stylebox_override("panel", UIStyle.field(4.0))
	two.add_child(_warm_box)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 5)
	_warm_box.add_child(crow)
	crow.add_child(_label("Calor", 14, UIStyle.INK))
	_warm_icon = UIStyle.resource_icon("fire", 24)
	_warm_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crow.add_child(_warm_icon)

## La sección de los puestos: "TRABAJAN", las caritas entre "−" y "+", automático, lo que queda
## en la zona y lo que hay en su pila.
func _build_work(box: VBoxContainer) -> void:
	_work = VBoxContainer.new()
	_work.name = "Puestos"
	_work.add_theme_constant_override("separation", 5)
	_work.visible = false
	box.add_child(_work)
	_work.add_child(_section("TRABAJAN"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_work.add_child(row)
	_minus = _sign_button("−", "Uno menos (lo fija: deja de ser automático)")
	_minus.name = "Menos"
	_minus.pressed.connect(func(): sites.set_cupo(selected, int(sites.get_site(selected).get("cupo", 0)) - 1))
	row.add_child(_minus)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 4)
	row.add_child(_slots)
	_plus = _sign_button("+", "Uno más (lo fija: deja de ser automático)")
	_plus.name = "Mas"
	_plus.pressed.connect(func():
		var cur := sites.get_site(selected)
		if cur.is_empty(): return
		var top_n := int(Sites.BUILDINGS[cur.tipo].get("puestos", 0))
		if bool(Sites.BUILDINGS[cur.tipo].get("corral", false)) and oxen != null:
			top_n = mini(top_n, oxen.in_pen(selected).size())
		if int(cur.get("cupo", 0)) >= top_n: return
		sites.set_cupo(selected, int(cur.get("cupo", 0)) + 1))
	row.add_child(_plus)
	_piles_box = VBoxContainer.new()   # su pila con su tope, siempre a la vista (10-dic, lo de B: "12/24")
	_piles_box.name = "Pilas"
	_piles_box.add_theme_constant_override("separation", 2)
	_work.add_child(_piles_box)
	var arow := HBoxContainer.new()
	_work.add_child(arow)
	arow.add_child(_label("AUTOMÁTICO", 13, UIStyle.INK))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arow.add_child(sp)
	_auto = CheckButton.new()
	_auto.name = "Automatico"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.tooltip_text = "El juego lo llena solo con los peones, dejando siempre dos libres para construir"
	UIStyle.style_check_paper(_auto)
	_auto.toggled.connect(func(on: bool): sites.set_auto(selected, on))
	arow.add_child(_auto)
	_zone_text = _label("", 13, UIStyle.INK_SOFT)
	_zone_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_zone_text.custom_minimum_size = Vector2(290, 0)
	_work.add_child(_zone_text)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 4)
	_work.add_child(prow)
	_rot_icon = UIStyle.resource_icon("rot", 22)
	_rot_icon.tooltip_text = "Se está pudriendo: con calor y lluvia, más rápido"
	_rot_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	_rot_icon.visible = false
	prow.add_child(_rot_icon)
	_pile_text = _label("", 13, UIStyle.INK_SOFT)
	_pile_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # la nota de quién se lo lleva la alarga: sin cortar, estiraba la ficha a media pantalla (la auditoría del cazador)
	_pile_text.custom_minimum_size = Vector2(266, 0)
	_pile_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(_pile_text)
	# La meta de la leñera (paso 11): de a 5, y volver a la sugerida por las casas
	_goal_row = HBoxContainer.new()
	_goal_row.name = "MetaLena"
	_goal_row.add_theme_constant_override("separation", 8)
	_goal_row.visible = false
	_work.add_child(_goal_row)
	_goal_row.add_child(_label("META DE LEÑA", 13, UIStyle.INK))
	var gsp := Control.new()
	gsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_row.add_child(gsp)
	var gminus := _sign_button("−", "Menos leña guardada (la fija: deja de seguir a las casas)")
	gminus.name = "MetaMenos"
	gminus.pressed.connect(func(): sites.set_firewood_goal(selected, maxi(Sites.firewood_goal(sites.get_site(selected), sites.homes_count()) - GOAL_STEP, 0)))
	_goal_row.add_child(gminus)
	_goal_n = _label("", 17, UIStyle.INK)
	_goal_n.custom_minimum_size = Vector2(40, 0)
	_goal_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): _goal_n.add_theme_font_override("font", UIStyle.title_font())
	_goal_row.add_child(_goal_n)
	var gplus := _sign_button("+", "Más leña guardada (la fija: deja de seguir a las casas)")
	gplus.name = "MetaMas"
	gplus.pressed.connect(func(): sites.set_firewood_goal(selected, Sites.firewood_goal(sites.get_site(selected), sites.homes_count()) + GOAL_STEP))
	_goal_row.add_child(gplus)
	_goal_auto = Button.new()
	_goal_auto.name = "MetaSugerida"
	_goal_auto.text = " Sugerida "
	_goal_auto.focus_mode = Control.FOCUS_NONE
	_goal_auto.tooltip_text = "Que siga a las casas: lo que piden en invierno, más una reserva"
	UIStyle.style_button(_goal_auto)
	_goal_auto.pressed.connect(func(): sites.set_firewood_goal(selected, -1))
	_goal_row.add_child(_goal_auto)
	_build_limits()
	_boar_btn = CheckButton.new()   # el cazador (12c-2): el jabalí da más carne y dos pieles, pero se defiende
	_boar_btn.name = "CazarJabalies"
	_boar_btn.text = "Cazar jabalíes"
	_boar_btn.focus_mode = Control.FOCUS_NONE
	_boar_btn.tooltip_text = "El jabalí da mucha carne y dos pieles, pero herido carga contra el cazador"
	_boar_btn.add_theme_color_override("font_color", UIStyle.INK)
	_boar_btn.add_theme_color_override("font_pressed_color", UIStyle.INK)
	_boar_btn.add_theme_color_override("font_hover_color", UIStyle.INK)
	_boar_btn.visible = false
	_boar_btn.toggled.connect(func(on: bool): sites.set_boar_hunt(selected, on))
	_work.add_child(_boar_btn)
	_replant_btn = CheckButton.new()   # replantar (como el guardabosques de Farthest Frontier): la zona no se agota
	_replant_btn.name = "Replantar"
	_replant_btn.text = "Replantar"
	_replant_btn.focus_mode = Control.FOCUS_NONE
	_replant_btn.tooltip_text = "Cuando no hay qué talar, planta retoños donde taló: a los %d días son árboles otra vez" % Harvest.SPROUT_GROW_DAYS
	_replant_btn.add_theme_color_override("font_color", UIStyle.INK)
	_replant_btn.add_theme_color_override("font_pressed_color", UIStyle.INK)
	_replant_btn.add_theme_color_override("font_hover_color", UIStyle.INK)
	_replant_btn.visible = false
	_replant_btn.toggled.connect(func(on: bool): sites.set_replant(selected, on))
	_work.add_child(_replant_btn)
	_recipe_row = HFlowContainer.new()   # 10-dic, decisión del usuario: qué hace un taller de dos o más recetas
	_recipe_row.name = "Receta"
	_recipe_row.add_theme_constant_override("h_separation", 4)
	_recipe_row.visible = false
	_work.add_child(_recipe_row)
	var zrow := HBoxContainer.new()   # "zona de trabajo" (la de la referencia): moverla
	zrow.alignment = BoxContainer.ALIGNMENT_CENTER
	_work.add_child(zrow)
	_move_btn = Button.new()
	_move_btn.name = "MoverZona"
	_move_btn.text = "  Mover la zona de trabajo  "
	_move_btn.toggle_mode = true
	_move_btn.focus_mode = Control.FOCUS_NONE
	_move_btn.tooltip_text = "La zona sigue al mouse; clic la deja ahí (hasta %d m del edificio). Clic sobre el edificio la vuelve a poner alrededor." % int(Sites.ZONE_MOVE_MAX)
	UIStyle.style_button(_move_btn)
	_move_btn.toggled.connect(func(on: bool): set_moving(on))
	zrow.add_child(_move_btn)
	_made_text = _label("", 13, UIStyle.INK_SOFT)   # cuánto produjo (10-dic): al final de lo del puesto
	_made_text.name = "Produccion"
	_made_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_made_text.custom_minimum_size = Vector2(290, 0)
	_work.add_child(_made_text)
	# Las pestañas (10-dic, el diseño A con lo de B que eligió el usuario; docs/referencias/ficha_edificio/disenos_1.jpg):
	# los aldeanos y la pila quedan a la vista; lo demás, en General, Trabajadores y Avanzado. Se mueven los mismos nodos
	# (sus nombres siguen: las sondas y las pruebas los encuentran igual).
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Pestanas"
	_tab_bar.add_theme_constant_override("separation", 2)
	_work.add_child(_tab_bar)
	_work.move_child(_tab_bar, _piles_box.get_index() + 1)
	for i in TAB_TITLES.size():
		var b := Button.new()
		b.name = "Pestana_%d" % i
		b.text = String(TAB_TITLES[i])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(st, UIStyle.INK)
		b.pressed.connect(func(): _set_tab(i))
		_tab_bar.add_child(b)
		_tab_btns.append(b)
		var page := VBoxContainer.new()
		page.name = "Pagina_%d" % i
		page.add_theme_constant_override("separation", 5)
		_work.add_child(page)
		_pages.append(page)
	for n in [_zone_text, prow, _recipe_row, zrow, _made_text]: _move(n, _pages[0])
	_crew_text = _label("", 13, UIStyle.INK_SOFT)
	_crew_text.name = "Cuadrilla"
	_crew_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crew_text.custom_minimum_size = Vector2(290, 0)
	_pages[1].add_child(_crew_text)
	_move(arow, _pages[1])
	for n in [_goal_row, _limit_box, _boar_btn, _replant_btn]: _move(n, _pages[2])
	_set_tab(0)

const TAB_TITLES := ["General", "Trabajadores", "Avanzado"]
var _banner: TextureRect = null
var _banner_frame: PanelContainer = null
const BANNER_H := 124.0                          ## el alto de la escena (la ventana del marco)
const BANNER_WOOD := Color(0.27, 0.17, 0.09)     ## el marco: la madera oscura de la viga
const BANNER_GOLD := Color(0.80, 0.63, 0.34, 0.85)   ## el filete claro por dentro del marco

## La escena pintada del edificio (10-dic, el diseño A de Gemini). El usuario: "la pegaste encima sin gracia". En la
## referencia la escena es una ventana del marco de madera: va entre la viga del título y el pergamino, de borde a
## borde, enmarcada en madera con un filete claro, con la sombra de la viga arriba y los bordes oscurecidos, como un
## grabado en su marco. Queda fuera del scroll: es la cara de la ficha, no se desliza.
func _build_banner(holder: VBoxContainer, head: Control) -> void:
	_banner_frame = PanelContainer.new()
	_banner_frame.name = "MarcoEscena"
	var wood := StyleBoxFlat.new()
	wood.bg_color = BANNER_WOOD
	wood.content_margin_left = 6
	wood.content_margin_right = 6
	wood.content_margin_top = 10   # la viga se monta encima (separación −6 del holder y z_index 1)
	wood.content_margin_bottom = 11   # el pergamino se monta 6 px encima (la separación del holder): quedan 5 de madera
	wood.corner_radius_bottom_left = 4
	wood.corner_radius_bottom_right = 4
	wood.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	wood.shadow_size = 3
	wood.shadow_offset = Vector2(0, 2)
	_banner_frame.add_theme_stylebox_override("panel", wood)
	_banner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_frame.visible = false
	holder.add_child(_banner_frame)
	holder.move_child(_banner_frame, head.get_index() + 1)
	var win := Control.new()   # la ventana: recorta la escena y lo que se dibuja encima
	win.custom_minimum_size = Vector2(0, BANNER_H)
	win.clip_contents = true
	win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_frame.add_child(win)
	_banner = TextureRect.new()
	_banner.name = "Escena"
	_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner.modulate = Color(1.0, 0.96, 0.88)   # un poco más cálida: el papel blanco de la pintura contra el pergamino
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(_banner)
	win.add_child(_banner_shade(true))    # la sombra de la viga arriba y el borde de abajo
	win.add_child(_banner_shade(false))   # los costados, un poco más oscuros (viñeta)
	var line := Panel.new()   # el filete claro por dentro del marco
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = BANNER_GOLD
	sb.set_border_width_all(1)
	line.add_theme_stylebox_override("panel", sb)
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(line)

## Una capa de sombra sobre la escena (puro de dibujo): `vertical` = la viga arriba y el pie abajo; si no, los costados.
static func _banner_shade(vertical: bool) -> TextureRect:
	var g := Gradient.new()
	if vertical:
		g.offsets = PackedFloat32Array([0.0, 0.22, 0.78, 1.0])
		g.colors = PackedColorArray([Color(0.10, 0.06, 0.02, 0.55), Color(0.10, 0.06, 0.02, 0.0), Color(0.10, 0.06, 0.02, 0.0), Color(0.10, 0.06, 0.02, 0.35)])
	else:
		g.offsets = PackedFloat32Array([0.0, 0.10, 0.90, 1.0])
		g.colors = PackedColorArray([Color(0.10, 0.06, 0.02, 0.35), Color(0.10, 0.06, 0.02, 0.0), Color(0.10, 0.06, 0.02, 0.0), Color(0.10, 0.06, 0.02, 0.35)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 8 if vertical else 64
	tex.height = 64 if vertical else 8
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
var _piles_box: VBoxContainer = null
var _piles_sig := ""
var _tab_bar: HBoxContainer = null
var _tab_btns: Array = []
var _pages: Array = []
var _tab := 0
var _crew_text: Label = null

## Se abre y se cierra con una animación corta (10-dic, el usuario): crece desde su esquina de abajo y aparece; al
## cerrar, se achica un poco y se esfuma. El estado (selected) cambia en el acto: solo el dibujo espera.
var _anim: Tween = null
const OPEN_S: float = 0.16
const CLOSE_S: float = 0.10
func _animate(opening: bool) -> void:
	if _anim: _anim.kill()
	_panel.pivot_offset = Vector2(0.0, _panel.size.y)
	if opening:
		_panel.modulate.a = 0.0
		_panel.scale = Vector2(0.96, 0.96)
	_anim = create_tween().set_ignore_time_scale(true).set_parallel(true).set_trans(Tween.TRANS_QUAD)   # tiempo de verdad: en pausa la velocidad es 0 y la ficha quedaba invisible (la sonda de las fichas).set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	_anim.tween_property(_panel, "modulate:a", 1.0 if opening else 0.0, OPEN_S if opening else CLOSE_S)
	_anim.tween_property(_panel, "scale", Vector2.ONE if opening else Vector2(0.97, 0.97), OPEN_S if opening else CLOSE_S)
	if not opening:
		_anim.chain().tween_callback(func():
			if selected < 0: _panel.visible = false
			_panel.modulate.a = 1.0
			_panel.scale = Vector2.ONE)

func _move(n: Node, to: Node) -> void:
	n.get_parent().remove_child(n)
	to.add_child(n)

## Abre una pestaña (10-dic): su página a la vista y su botón con la pieza "elegida" del kit.
func _set_tab(i: int) -> void:
	if moving_zone and i != _tab: set_moving(false)   # el botón queda en General: el modo no sigue escondido (el revisor)
	_tab = i
	for k in _pages.size():
		(_pages[k] as Control).visible = k == i
		var b: Button = _tab_btns[k]
		var on := CardSkin.tab(k == i)
		if on:
			for st in ["normal", "hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(st, on)
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		else:
			UIStyle.style_button(b)
			b.add_theme_color_override("font_color", UIStyle.GOLD if k != i else UIStyle.INK)

## Quién trabaja y qué está haciendo (10-dic, la pestaña Trabajadores, como la de Manor Lords).
func _refresh_crew(s: Dictionary) -> void:
	var lines: PackedStringArray = []
	for p in (Jobs.workers_of(people.all(), int(s.id)) if people else []):
		var what := String((p as Person).current_step().get("que", ""))
		lines.append("%s: %s" % [p.name, what if what != "" else "descansa"])
	_crew_text.text = "\n".join(lines) if not lines.is_empty() else "Nadie trabaja acá todavía: subí el cupo con +."

## La pila de lo que hace, con su tope, siempre a la vista (10-dic, lo de B): una barra por producto que para al llenarse.
func _refresh_piles(s: Dictionary, done: bool) -> void:
	var kinds: Array = Decider.capped_outputs(s) if done and stocks else []
	var sig := "%d|%s" % [int(s.get("id", -1)), ",".join(kinds)]
	if sig != _piles_sig:
		_piles_sig = sig
		for c in _piles_box.get_children():   # afuera ya: si no, las nuevas con el mismo nombre se renombran (el revisor)
			_piles_box.remove_child(c)
			c.queue_free()
		for kind in kinds:
			var r := HBoxContainer.new()
			r.name = "Pila_" + String(kind)
			r.set_meta("kind", String(kind))
			r.add_theme_constant_override("separation", 6)
			var ic_tex := CardSkin.icon(String(kind))
			var ic: Control
			if ic_tex:
				var tr := TextureRect.new()
				tr.texture = ic_tex
				tr.custom_minimum_size = Vector2(34, 28)   # los alargados (el pescado, la anguila) salían finitos en 26 × 26
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ic = tr
			else: ic = UIStyle.resource_icon(String(Toolbar.ITEM_ICON.get(String(kind), kind)), 26)
			ic.tooltip_text = UIStyle.first_upper(String(Stocks.catalog(String(kind)).get("nombre", kind)))
			ic.mouse_filter = Control.MOUSE_FILTER_PASS
			r.add_child(ic)
			var bar := PileBar.new()
			bar.name = "Barra"
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size = Vector2(0, 26)
			bar.tooltip_text = "Su pila: al llenarse (%d) dejan de trabajar hasta que los despenseros o los almaceneros se la lleven." % Crafts.FULL
			r.add_child(bar)
			var l := _label("", 14, UIStyle.INK)
			l.name = "Cuenta"
			l.custom_minimum_size = Vector2(52, 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.add_child(l)
			_piles_box.add_child(r)
	_piles_box.visible = not kinds.is_empty()
	for r in _piles_box.get_children():
		var kind := String(r.get_meta("kind", ""))
		var n := 0
		for pl in stocks.piles:
			if int(pl.get("obra", -1)) == int(s.id) and String(pl.tipo) == kind: n += int(pl.n)
		(r.get_node("Barra") as PileBar).show_value(n, Crafts.FULL)
		(r.get_node("Cuenta") as Label).text = "%d/%d" % [n, Crafts.FULL]

## La barra de la pila (puro de dibujo): la vaina de madera y el relleno ocre del kit; en rojo, llena.
class PileBar extends Control:
	var n := 0
	var cap := 24
	func show_value(p_n: int, p_cap: int) -> void:
		if p_n == n and p_cap == cap: return
		n = p_n
		cap = p_cap
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var y0 := size.y * 0.5 - 7.0
		var track := CardSkin.box("barra", [12, 6, 12, 6], [0, 0, 0, 0])
		var ochre := CardSkin.tex("barra_relleno")
		var fill := clampf(float(n) / float(maxi(cap, 1)), 0.0, 1.0) * (w - 8.0)
		var col := Color(0.95, 0.55, 0.45) if n >= cap else Color.WHITE
		if track and ochre:
			draw_style_box(track, Rect2(0, y0 - 2, w, 18))
			if fill > 1.0: draw_texture_rect(ochre, Rect2(4, y0 + 2, fill, 10), false, col)
		else:
			draw_rect(Rect2(0, y0, w, 14), Color(0.22, 0.15, 0.09))
			draw_rect(Rect2(1, y0 + 1, fill, 12), Color(0.80, 0.64, 0.40) * col)

# ── Qué hace un taller de dos o más recetas (10-dic, decisión del usuario) ──
## Un botón por receta (lo que sale) más "Automático" (la que más se pudre o más falta, como hasta el 10-dic).
func _refresh_recipe(s: Dictionary, done: bool) -> void:
	var opts: Array = Crafts.choices(String(s.tipo)) if done else []
	_recipe_row.visible = not opts.is_empty()
	if opts.is_empty():
		_recipe_sig = ""
		return
	var want := String(s.get("receta", ""))
	var sig := "%d|%s" % [int(s.id), want]
	if sig == _recipe_sig: return
	_recipe_sig = sig
	for c in _recipe_row.get_children():   # afuera ya, para que los nuevos conserven su nombre (el revisor)
		_recipe_row.remove_child(c)
		c.queue_free()
	_recipe_row.add_child(_label("HACE", 13, UIStyle.INK))
	for k in [""] + opts:
		var kind := String(k)
		var b := Button.new()
		b.name = "Receta_" + (kind if kind != "" else "auto")
		b.text = " %s " % recipe_choice_text(kind)
		b.toggle_mode = true
		b.set_pressed_no_signal(kind == want)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Hace la que más se pudre o más falta" if kind == "" else "Hace solo esto"
		UIStyle.style_button(b)
		b.pressed.connect(func(): _choose_recipe(kind))
		_recipe_row.add_child(b)

func _choose_recipe(kind: String) -> void:
	sites.set_recipe(selected, kind)
	Livestock.refloor(stocks, sites.get_site(selected))   # el corral de cabras con la leche: la leche queda libre
	_recipe_sig = ""

## El nombre del botón (puro): "Automático" o lo que sale ("Pescado ahumado", "Arcos", "Leche").
static func recipe_choice_text(kind: String) -> String:
	if kind == "": return "Automático"
	var info := Stocks.catalog(kind)
	var t := String(info.get("varios", info.get("nombre", kind)))
	return t.substr(0, 1).to_upper() + t.substr(1)

# ── La meta de un edificio que produce (10·1; panel 1 de docs/referencias/fase10/logistica_4_interfaz.jpg) ──

func _build_limits() -> void:
	_limit_box = VBoxContainer.new()
	_limit_box.name = "MetaEdificio"
	_limit_box.add_theme_constant_override("separation", 4)
	_limit_box.visible = false
	_work.add_child(_limit_box)
	_limit_top = _limit_row("PARAR EN", "limit_stop", "tope", "Cuánto guardar antes de parar", func(d: int):
		var lim := Limits.of(sites.get_site(selected))
		sites.set_limit(selected, bool(lim.on), int(lim.tope) + d, int(lim.minimo)))
	_limit_low = _limit_row("VOLVER BAJO", "limit_resume", "min", "Cuando lo guardado baja de esto, vuelven a trabajar", func(d: int):
		var lim := Limits.of(sites.get_site(selected))
		sites.set_limit(selected, bool(lim.on), int(lim.tope), int(lim.minimo) + d))
	_limit_bar = LimitBar.new()
	_limit_bar.name = "MetaBarra"
	_limit_bar.custom_minimum_size = Vector2(0, 34)
	_limit_box.add_child(_limit_bar)
	# Prendida o no, como la fila "AUTOMÁTICO" de los puestos (el nombre distinto: son cosas distintas)
	var arow := HBoxContainer.new()
	_limit_box.add_child(arow)
	_limit_box.move_child(arow, 0)
	arow.add_child(_label("PARAR Y VOLVER SOLO", 13, UIStyle.INK))
	var asp := Control.new()
	asp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arow.add_child(asp)
	_limit_on = CheckButton.new()
	_limit_on.name = "MetaAutomatica"
	_limit_on.focus_mode = Control.FOCUS_NONE
	_limit_on.tooltip_text = "Prendida: para al llegar a lo de \"Parar en\" y vuelve cuando baja de lo de \"Volver bajo\". Apagada: trabaja siempre."
	UIStyle.style_check_paper(_limit_on)
	_limit_on.toggled.connect(func(on: bool):
		var lim := Limits.of(sites.get_site(selected))
		sites.set_limit(selected, on, int(lim.tope), int(lim.minimo)))
	arow.add_child(_limit_on)

## Una fila "[ícono] QUÉ  −  N  +" de la meta (los íconos del panel 6 de la referencia: el aro tachado
## y las flechas); `change(±STEP)` la cambia; `key` nombra sus botones en `_limit_btns`.
func _limit_row(title: String, icon: String, key: String, tip: String, change: Callable) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_limit_box.add_child(row)
	var ic := TextureRect.new()
	var path := "res://assets/ui/icons/resources/icon_%s_resource.png" % icon
	if ResourceLoader.exists(path): ic.texture = load(path)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(20, 20)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	row.add_child(_label(title, 13, UIStyle.INK))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var minus := _sign_button("−", tip)
	minus.name = "Meta" + title.replace(" ", "").capitalize() + "Menos"
	minus.pressed.connect(func(): change.call(-Limits.STEP))
	row.add_child(minus)
	_limit_btns[key + "-"] = minus
	var n := _label("", 17, UIStyle.INK)
	n.custom_minimum_size = Vector2(40, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.title_font(): n.add_theme_font_override("font", UIStyle.title_font())
	row.add_child(n)
	var plus := _sign_button("+", tip)
	plus.name = "Meta" + title.replace(" ", "").capitalize() + "Mas"
	plus.pressed.connect(func(): change.call(Limits.STEP))
	row.add_child(plus)
	_limit_btns[key + "+"] = plus
	return n

func _refresh_limits(s: Dictionary) -> void:
	var tipo := String(s.get("tipo", ""))
	_limit_box.visible = Limits.has_limit(tipo) and String(s.get("estado", "")) == "lista"
	if not _limit_box.visible: return
	var lim := Limits.of(s)
	var kind := Limits.product_of(tipo)
	var hands := 0   # lo que llevan en la mano también cuenta, como en la regla que lo para (Sites.check_limits)
	if people:
		for p in people.all(): if p.carry == kind: hands += p.carry_n
	var have := sites.product_total(kind, stocks, {kind: hands}) if stocks else 0.0
	_limit_top.text = str(int(lim.tope))
	_limit_low.text = str(int(lim.minimo))
	_limit_on.set_pressed_no_signal(bool(lim.on))
	# En el límite, el botón no hace nada: apagado (el revisor)
	(_limit_btns["tope-"] as Button).disabled = int(lim.tope) <= 1 + Limits.STEP
	(_limit_btns["tope+"] as Button).disabled = int(lim.tope) >= Limits.MAX
	(_limit_btns["min-"] as Button).disabled = int(lim.minimo) <= 1
	(_limit_btns["min+"] as Button).disabled = int(lim.minimo) >= int(lim.tope) - Limits.STEP
	_limit_bar.show_values(have, int(lim.tope), int(lim.minimo), bool(lim.on))
	var line := limit_text(have, lim, Sites.stopped(s), tipo)
	if line != "":
		_zone_text.text += ("\n" if _zone_text.text != "" else "") + line
		if Sites.stopped(s): _zone_text.add_theme_color_override("font_color", UIStyle.INK_RED)

## Lo que dice el panel de la meta (puro): parado y hasta cuándo, o cuánto falta para parar.
static func limit_text(have: float, lim: Dictionary, stopped: bool, tipo: String) -> String:
	if not bool(lim.on): return ""
	if stopped: return "Parado: hay %d %s; vuelve cuando baje de %d." % [int(have), Limits.product_name(tipo), int(lim.minimo)]
	return "Para al llegar a %d (hay %d)." % [int(lim.tope), int(have)]

## Lo que hay en una pila, dicho (puro): "3 pescados frescos", o con su tope si para al llenarse ("3 de 24 pescados
## frescos": el tope por puesto del 9-dic, como Manor Lords; hasta el 10-dic no lo decía ninguna ficha).
static func pile_words(kind: String, n: int, capped: bool) -> String:
	if not capped: return Stocks.count_words(kind, n)
	var c := Stocks.catalog(kind)
	return "%d de %d %s" % [n, Crafts.FULL, String(c.get("varios", c.get("nombre", kind)))]

## La escala de la barra de la meta (puro): fija en LIMIT_SCALE mientras entren el tope y lo que hay, así las marcas
## se mueven al apretar − y + (hasta el 10-dic la escala seguía al tope y "parar en" quedaba siempre en el mismo
## lugar: parecía que la barra no se actualizaba); con más, crece para que entren.
const LIMIT_SCALE: float = 100.0
static func limit_span(have: float, top: int) -> float:
	return maxf(LIMIT_SCALE, maxf(float(top) * 1.25, have * 1.05))

## La barra de la meta (puro de dibujo): lo que hay, con las marcas de "volver bajo" y "parar en".
class LimitBar extends Control:
	var have := 0.0
	var top := 40
	var low := 20
	var on := false

	func show_values(p_have: float, p_top: int, p_low: int, p_on: bool) -> void:
		if is_equal_approx(p_have, have) and p_top == top and p_low == low and p_on == on: return
		have = p_have
		top = p_top
		low = p_low
		on = p_on
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var y0 := 4.0
		var h := 14.0
		var span := SiteCard.limit_span(have, top)
		var fill := clampf(have / span, 0.0, 1.0) * w
		var track := CardSkin.box("barra", [12, 6, 12, 6], [0, 0, 0, 0])   # la vaina de madera del kit (10-dic)
		var ochre := CardSkin.tex("barra_relleno")
		if track and ochre:
			draw_style_box(track, Rect2(-4, y0 - 3, w + 8, h + 6))
			if fill > 6.0: draw_texture_rect(ochre, Rect2(3, y0 + 2, fill - 6.0, h - 4), false, Color.WHITE if on else Color(0.7, 0.68, 0.64))
		else:
			draw_rect(Rect2(0, y0, w, h), Color(0.22, 0.15, 0.09))
			var col := Color(0.80, 0.64, 0.40) if on else Color(0.58, 0.53, 0.45)   # la madera clara de la referencia
			draw_rect(Rect2(1, y0 + 1, maxf(fill - 2.0, 0.0), h - 2), col)
		var font: Font = get_theme_default_font()   # la letra del juego (la del tema), no la de respaldo (el revisor)
		var xs: Array = []
		for e in [[low, false], [top, true]]:
			var x := clampf(float(e[0]) / span, 0.0, 1.0) * w
			xs.append(x)
			draw_line(Vector2(x, y0 - 2), Vector2(x, y0 + h + 2), UIStyle.INK, 2.0)
			var mark := CardSkin.tex("marca" if e[1] else "marca_redonda")   # las marcas del kit (10-dic): la punta, "parar en"; la bolita, "volver bajo"
			if mark: draw_texture_rect(mark, Rect2(x - 7, y0 - 12, 14, 14), false)
			elif e[1]:   # la punta de "parar en", como el triángulo de la referencia
				draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y0 - 4), Vector2(x + 5, y0 - 4), Vector2(x, y0 + 2)]), UIStyle.INK)
		# Los números debajo de las marcas, sin salirse ni pisarse (con las marcas juntas, cada uno a su lado)
		var lx: float = xs[0]
		var tx2: float = xs[1]
		var close := tx2 - lx < 30.0
		var low_at := clampf(lx - (24.0 if close else 12.0), 0.0, w - 24.0)
		var top_at := clampf(tx2 - (0.0 if close else 12.0), 0.0, w - 24.0)
		draw_string(font, Vector2(low_at, y0 + h + 14), str(low), HORIZONTAL_ALIGNMENT_CENTER, 24, 11, UIStyle.INK_SOFT)
		draw_string(font, Vector2(top_at, y0 + h + 14), str(top), HORIZONTAL_ALIGNMENT_CENTER, 24, 11, UIStyle.INK_SOFT)
		# Lo que hay, al final del relleno (adentro si entra; si no, a la derecha, en claro)
		var inside := fill > 30.0
		var tx := (fill - 28.0) if inside else (fill + 4.0)
		draw_string(font, Vector2(clampf(tx, 2.0, w - 26.0), y0 + h - 3), str(int(have)), HORIZONTAL_ALIGNMENT_CENTER, 24, 11, UIStyle.INK if inside else Color(0.96, 0.90, 0.76))

## La sección de la granja: las semillas guardadas (una fila por cultivo), las gavillas por
## trillar y el botón para trazar un campo.
func _build_farm(box: VBoxContainer) -> void:
	_farm_box = VBoxContainer.new()
	_farm_box.name = "Granja"
	_farm_box.add_theme_constant_override("separation", 4)
	_farm_box.visible = false
	box.add_child(_farm_box)
	_farm_box.add_child(_label("SEMILLAS GUARDADAS", 13, UIStyle.INK_SOFT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	_farm_box.add_child(grid)
	for crop in PeopleBalance.CROPS:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		r.custom_minimum_size = Vector2(150, 0)
		r.tooltip_text = "Semilla de %s: se aparta una parte de cada cosecha" % String(PeopleBalance.CROPS[crop].nombre)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(r)
		var ic := UIStyle.resource_icon(String(SEED_ICON.get(crop, "seed_bag")), 26)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(ic)
		var nm := _label(String(PeopleBalance.CROPS[crop].nombre), 14, UIStyle.INK)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(nm)
		var n := _label("", 15, UIStyle.INK)
		if UIStyle.title_font(): n.add_theme_font_override("font", UIStyle.title_font())
		r.add_child(n)
		_seed_n[crop] = n
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	_farm_box.add_child(srow)
	srow.add_child(_label("Gavillas esperando la era:", 14, UIStyle.INK))
	_sheaf_n = _label("", 15, UIStyle.INK)
	if UIStyle.title_font(): _sheaf_n.add_theme_font_override("font", UIStyle.title_font())
	srow.add_child(_sheaf_n)
	var ic2 := UIStyle.resource_icon("flail", 24)
	ic2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(ic2)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	_farm_box.add_child(brow)
	var b := Button.new()
	b.name = "TrazarCampo"
	b.text = "  Trazar un campo (C)  "
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "Arrastrá de esquina a esquina, a menos de %d m de la granja" % int(Sites.BUILDINGS.granja.area)
	UIStyle.style_button(b)
	b.pressed.connect(func():
		close()
		if field_tool: field_tool.set_active(true))
	brow.add_child(b)

## Un botón redondo chico con un signo (como los de la referencia).
func _sign_button(sign: String, tip: String) -> Button:
	var b := Toolbar.round_button("", Color(0.42, 0.30, 0.17), tip)
	b.toggle_mode = false
	b.custom_minimum_size = Vector2(34, 34)
	var l := Label.new()
	l.text = sign
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if sign in ["−", "+"]: CardSkin.dress_button(b, "menos" if sign == "−" else "mas")   # los de madera de Gemini (10-dic)
	return b

## Las esquinas del pergamino (10-dic): los ornamentos de manuscrito, debajo de lo que va encima.
func _draw_corners(c: Control) -> void:
	var sz := c.size
	for e in [["esquina_ai", Vector2(4, 4)], ["esquina_ad", Vector2(sz.x - 4, 4)], ["esquina_bi", Vector2(4, sz.y - 4)], ["esquina_bd", Vector2(sz.x - 4, sz.y - 4)]]:
		var t := CardSkin.tex(String(e[0]))
		if t == null: continue
		var at: Vector2 = e[1]
		var w := t.get_size() * 0.8
		var x := at.x if at.x < sz.x * 0.5 else at.x - w.x
		var y := at.y if at.y < sz.y * 0.5 else at.y - w.y
		c.draw_texture_rect(t, Rect2(Vector2(x, y), w), false, Color(1, 1, 1, 0.85))

## El título de una sección (10-dic): la cinta con su rombo dorado; sin la cinta, como antes.
func _section(text: String) -> Control:
	var sb := CardSkin.ribbon()
	if sb == null: return _label(text, 13, UIStyle.INK_SOFT)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(_label(text, 13, UIStyle.INK))
	return pc

# ── La casa que crece (5.23) ────────────────────────────────────────────────

## Lo que dice la ficha de la mejora (puro): {titulo, lineas, puede, siguiente}. `snap`: Sites.house_snapshot.
## `allowed`: hasta qué nivel deja crecer el ayuntamiento (TownHall.house_level_allowed; sin tope, 99).
static func grow_text(s: Dictionary, snap: Dictionary, allowed: int = 99) -> Dictionary:
	var lvl := Sites.level_of(s)
	var nx := HouseLevels.next_level(lvl)
	if s.has("mejora"):
		var parts: PackedStringArray = []
		var asks := Sites.asks_of(s)
		for k in asks: parts.append("%s %d/%d" % [String(Stocks.catalog(k).get("nombre", k)), int(Sites.got_of(s).get(k, 0)), int(asks[k])])
		return {"titulo": "MEJORANDO A %s" % HouseLevels.title(int(s.mejora.nivel)).to_upper(), "lineas": " · ".join(parts), "puede": false, "siguiente": int(s.mejora.nivel)}
	if nx < 0: return {"titulo": "%s · LA MÁS GRANDE" % HouseLevels.title(lvl).to_upper(), "lineas": "No puede crecer más.", "puede": false, "siguiente": -1}
	var c := HouseLevels.check(snap, nx)
	var lines: PackedStringArray = []
	for need in HouseLevels.needs_for(nx):
		if String(need.clave) in (c.cumple as Array): lines.append("✓ " + String(need.texto))
	for f in c.falta: lines.append("✗ " + String(f))
	var town_ok := nx <= allowed   # la casa crece hasta lo que deja el ayuntamiento (8-dic, el revisor: el botón se veía activo y no hacía nada)
	if not town_ok:
		var need := TownHall.level_for_house(nx)
		lines.append("✗ Pide el ayuntamiento de nivel %d (%s)" % [need, TownHall.title(need).to_lower()])
	return {"titulo": "PARA SER %s" % HouseLevels.title(nx).to_upper(), "lineas": "\n".join(lines), "puede": bool(c.puede) and town_ok, "siguiente": nx}

## Lo que dice la ficha del ayuntamiento (puro): {titulo, lineas, puede, siguiente, torres}. `town`: Sites.town_photo;
## `towers`: las torres que hay. Como la casa: lo que cumple con ✓ y lo que falta con ✗ (TownHall.requirements).
static func town_text(s: Dictionary, town: Dictionary, towers: int) -> Dictionary:
	var lvl := Sites.level_of(s)
	var tw := "Torres de vigía: %d de %d" % [towers, TownHall.towers_allowed(lvl)]
	if s.has("mejora"):
		var parts: PackedStringArray = []
		var asks := Sites.asks_of(s)
		for k in asks: parts.append("%s %d/%d" % [String(Stocks.catalog(k).get("nombre", k)), int(Sites.got_of(s).get(k, 0)), int(asks[k])])
		return {"titulo": "MEJORANDO A %s" % TownHall.title(int(s.mejora.nivel)).to_upper(), "lineas": " · ".join(parts), "puede": false, "siguiente": int(s.mejora.nivel), "torres": tw}
	var nx := lvl + 1
	if nx > TownHall.MAX_LEVEL: return {"titulo": "%s · EL MÁS GRANDE" % TownHall.title(lvl).to_upper(), "lineas": "No puede crecer más.", "puede": false, "siguiente": -1, "torres": tw}
	var lines: PackedStringArray = []
	for r in TownHall.requirements(town, nx): lines.append(("✓ " if bool(r[2]) else "✗ ") + String(r[1]))
	return {"titulo": "PARA SER %s" % TownHall.title(nx).to_upper(), "lineas": "\n".join(lines), "puede": TownHall.can_upgrade(town, nx), "siguiente": nx, "torres": tw}

## Las estrellas del nivel (panel 9 de la referencia): llenas hasta el nivel, apagadas hasta el cinco.
class Stars extends Control:
	var level := 0
	var top := 5
	func _init() -> void:
		custom_minimum_size = Vector2(5 * 22, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in top:
			var c := Vector2(11 + i * 22, 11)
			var pts := PackedVector2Array()
			for k in 10:
				var r := 9.5 if k % 2 == 0 else 4.0
				var a := -PI * 0.5 + k * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, Color(0.93, 0.70, 0.20) if i < level else Color(0.55, 0.47, 0.36, 0.55))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.36, 0.24, 0.12), 1.2, true)

func _build_grow(box: VBoxContainer) -> void:
	_grow = VBoxContainer.new()
	_grow.name = "Crecer"
	_grow.add_theme_constant_override("separation", 5)
	_grow.visible = false
	box.add_child(_grow)
	_grow.add_child(UIStyle.rule())
	_town_extra = VBoxContainer.new()
	_town_extra.name = "Ayuntamiento"
	_town_extra.add_theme_constant_override("separation", 4)
	_grow.add_child(_town_extra)
	_town_stars = Stars.new()
	_town_stars.name = "Estrellas"
	_town_extra.add_child(_town_stars)
	_town_towers = _label("", 13, UIStyle.INK_SOFT)
	_town_towers.name = "Torres"
	_town_extra.add_child(_town_towers)
	_grow_title = _label("", 15, UIStyle.INK)
	if UIStyle.title_font(): _grow_title.add_theme_font_override("font", UIStyle.title_font())
	_grow.add_child(_grow_title)
	_grow_lines = _label("", 13, UIStyle.INK_SOFT)
	_grow_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grow_lines.custom_minimum_size = Vector2(290, 0)
	_grow.add_child(_grow_lines)
	_grow_bar = ProgressBar.new()
	_grow_bar.show_percentage = false
	_grow_bar.custom_minimum_size = Vector2(0, 12)
	_grow_bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.62, 0.18)
	fill.set_corner_radius_all(2)
	_grow_bar.add_theme_stylebox_override("fill", fill)
	_grow.add_child(_grow_bar)
	_grow_btn = Button.new()
	_grow_btn.name = "Mejorar"
	_grow_btn.focus_mode = Control.FOCUS_NONE
	_grow_btn.custom_minimum_size = Vector2(0, 44)
	UIStyle.style_button(_grow_btn)
	var inner := HBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grow_btn.add_child(inner)
	inner.add_child(UIStyle.resource_icon("road_upgrade", 30))
	_grow_cost = HBoxContainer.new()
	_grow_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_grow_cost)
	_grow_btn.pressed.connect(func():
		var cur := sites.get_site(selected)
		if Storage.can_grow(cur):   # el granero y el almacén grandes (la tanda de almacenes)
			if sites.start_store_upgrade(selected):
				Events.say("Se va a mejorar %s: los peones traen el material y lo levantan." % Sites.named(String(cur.tipo)), "info")
			_refresh()
			return
		var is_town_now := String(cur.get("tipo", "")) == TownHall.TIPO
		var tx_now := _grow_tx_for(cur, is_town_now)   # revalida en el clic por la ventana de 0,25 s entre refrescos (fase 7 de Gemini)
		if not bool(tx_now.get("puede", false)):
			Events.say("El ayuntamiento todavía no puede crecer: mirá lo que le falta en su ficha." if is_town_now else "La casa todavía no puede crecer: mirá lo que le falta en su ficha.", "warning")
		elif is_town_now:
			if sites.start_town_upgrade(selected):
				Events.say("Se va a mejorar el ayuntamiento: los peones traen el material y lo levantan.", "info")
		elif sites.start_upgrade(selected):
			Events.say("Se va a mejorar la casa: los peones traen el material y la levantan, con la familia adentro.", "info")
		else:
			Events.say("La casa todavía no puede crecer: mirá lo que le falta en su ficha.", "warning")
		_refresh())
	_grow.add_child(_grow_btn)
	_grow_cancel = Button.new()
	_grow_cancel.name = "CancelarMejora"
	_grow_cancel.focus_mode = Control.FOCUS_NONE
	_grow_cancel.add_theme_font_size_override("font_size", 12)
	UIStyle.style_button(_grow_cancel)
	_grow_cancel.pressed.connect(func():
		if _grow_cancel_armed > 0.0:
			_grow_cancel_armed = 0.0
			var s := sites.get_site(selected)
			var back := sites.cancel_upgrade(selected)
			if not s.is_empty(): cancelled.emit(back, s.pos)   # lo que le habían llevado vuelve a la pila (main)
			Events.say("Mejora cancelada: lo que le habían llevado vuelve a la pila.", "info")
		else:
			_grow_cancel_armed = 3.0
		_refresh())
	_grow.add_child(_grow_cancel)
	_town_opens = _label("DESBLOQUEA", 12, UIStyle.INK_SOFT)
	_town_opens.name = "DesbloqueaTitulo"
	_grow.add_child(_town_opens)
	_town_unlocks = HFlowContainer.new()
	_town_unlocks.name = "Desbloquea"
	_town_unlocks.add_theme_constant_override("h_separation", 4)
	_town_unlocks.add_theme_constant_override("v_separation", 4)
	_town_unlocks.custom_minimum_size = Vector2(290, 0)
	_grow.add_child(_town_unlocks)

## Los retratos de lo que desbloquea el nivel `lvl` (con su nombre al pasar el mouse).
func _fill_unlocks(lvl: int) -> void:
	var key := str(lvl)
	if key == _town_unlocks_key: return
	_town_unlocks_key = key
	for c in _town_unlocks.get_children(): c.queue_free()
	if not TownHall.LEVELS.has(lvl): return
	for tipo in TownHall.LEVELS[lvl].desbloquea:
		var path := Toolbar.card_icon_path(String(tipo))   # sin tarjeta, el medallón (fase 9 de Gemini)
		var tr := TextureRect.new()
		tr.texture = load(path) if ResourceLoader.exists(path) else null
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.tooltip_text = UIStyle.first_upper(String(Sites.BUILDINGS.get(tipo, {}).get("nombre", tipo)))
		_town_unlocks.add_child(tr)

func _refresh_grow(s: Dictionary, done: bool) -> void:
	var is_house: bool = done and String(s.tipo) == "choza"
	var is_town: bool = done and String(s.tipo) == TownHall.TIPO
	var is_store: bool = done and Storage.can_grow(s)   # el granero y el almacén grandes (la tanda de almacenes)
	_grow.visible = is_house or is_town or is_store
	_town_extra.visible = is_town
	_town_unlocks.visible = is_town
	_town_opens.visible = is_town
	if not (is_house or is_town or is_store): return
	_grow_cancel_armed = maxf(_grow_cancel_armed - 0.3, 0.0)
	var tx := store_grow_text(s) if is_store else _grow_tx_for(s, is_town)
	if is_town:
		(_town_stars as Stars).level = Sites.level_of(s)
		_town_stars.queue_redraw()
		_town_towers.text = String(tx.torres)
		_fill_unlocks(int(tx.siguiente))
		_town_opens.visible = int(tx.siguiente) > 0
	_grow_title.text = String(tx.titulo)
	_grow_lines.text = String(tx.lineas)
	var upgrading := s.has("mejora")
	_grow_bar.visible = upgrading
	if upgrading:
		var asks := Sites.asks_of(s)
		var w := 0
		var g := 0
		for k in asks:
			w += int(asks[k])
			g += int(Sites.got_of(s).get(k, 0))
		_grow_bar.value = (0.6 * float(g) / float(maxi(w, 1)) + 0.4 * sites.progress(int(s.id))) * 100.0   # el material y después el trabajo
	_grow_cancel.visible = upgrading
	_grow_cancel.text = "  ¿Seguro? El material vuelve a la pila  " if _grow_cancel_armed > 0.0 else "  Cancelar la mejora  "
	var nx := int(tx.siguiente)
	_grow_btn.visible = not upgrading and nx > 0 and not Sites.demolishing(s)   # la que se desarma no se mejora
	_grow_btn.disabled = not bool(tx.puede)
	if is_store: _grow_btn.tooltip_text = "Mejorar: guarda hasta %d en vez de %d" % [Storage.BIG_CAP, int(Sites.BUILDINGS[s.tipo].get("tope", Storage.CAP))] if nx > 0 else ""
	elif is_town: _grow_btn.tooltip_text = "Mejorar a %s: desbloquea construcciones nuevas y una torre de vigía más" % TownHall.title(nx).to_lower() if nx > 0 else ""
	else: _grow_btn.tooltip_text = "Mejorar a %s: más camas (%d), más abrigo y más despensa" % [HouseLevels.title(nx).to_lower(), HouseLevels.beds(nx)] if nx > 0 else ""
	var key := "%s%d" % [("s" + String(s.tipo)) if is_store else ("t" if is_town else "c"), nx]
	if nx > 0 and key != _grow_cost_key:
		_grow_cost_key = key
		for c in _grow_cost.get_children(): c.queue_free()
		var items: Array = []
		var cost: Dictionary = (Storage.UPGRADE_COST[String(s.tipo)] as Dictionary) if is_store else (TownHall.upgrade_cost(nx) if is_town else HouseLevels.upgrade_cost(nx))
		for k in cost: items.append([Toolbar.ITEM_ICON.get(k, k), "× %d" % int(cost[k])])
		_grow_cost.add_child(UIStyle.amount_row(items, 24, 15))

## La mejora del granero o el almacén (puro, la tanda de almacenes): lo mismo que grow_text de la casa, para la ficha.
static func store_grow_text(s: Dictionary) -> Dictionary:
	var nombre := String(Sites.BUILDINGS.get(String(s.get("tipo", "")), {}).get("nombre", ""))
	var base := int(Sites.BUILDINGS.get(String(s.get("tipo", "")), {}).get("tope", Storage.CAP))
	if Storage.is_big(s):
		return {"puede": false, "siguiente": -1, "titulo": "%s GRANDE" % nombre.to_upper(), "lineas": "Guarda hasta %d." % Storage.BIG_CAP, "torres": ""}
	var lines := "Guarda hasta %d en vez de %d." % [Storage.BIG_CAP, base]
	return {"puede": true, "siguiente": 2, "titulo": "PARA SER UN %s GRANDE" % nombre.to_upper(), "lineas": lines, "torres": ""}

func _grow_tx_for(s: Dictionary, is_town: bool) -> Dictionary:
	if s.is_empty(): return {"puede": false, "siguiente": -1, "titulo": "", "lineas": "", "torres": ""}
	var now_days := float(Clock.day) + Clock.hour / 24.0
	if is_town:
		var herbs := 0
		if stocks:
			for pl in stocks.piles:
				if not bool(pl.get("cerrada", false)) and String(pl.tipo) == "hierbas": herbs += int(pl.n)
		return town_text(s, sites.town_photo(people.all() if people else [], herbs, now_days), sites.towers_count())
	var residents: Array = people.all().filter(func(p): return p.home == int(s.id)) if people else []
	return grow_text(s, Sites.house_snapshot(s, residents, now_days), 99 if sites.unlock_all else TownHall.house_level_allowed(sites.town_level()))

## Un botón redondo chico con un signo (✓, ✕), como el de cancelar.
func _glyph_button(glyph: String, fill: Color, tip: String) -> Button:
	var b := Toolbar.round_button("", fill, tip)
	b.toggle_mode = false
	b.custom_minimum_size = Vector2(36, 36)
	var l := Label.new()
	l.text = glyph
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

# ── Cuánto produjo (10-dic, SiteOutput): esta estación y la anterior, al final de lo del puesto ──
var output: SiteOutput = null   ## lo que dejó cada puesto en su pila propia (Main)
var _made_text: Label = null

func _refresh_made(s: Dictionary) -> void:
	var makes := not SiteOutput.makes(String(s.tipo)).is_empty()
	_made_text.visible = makes and output != null
	if _made_text.visible: _made_text.text = SiteOutput.line(output.of(int(s.id), Clock.day))
