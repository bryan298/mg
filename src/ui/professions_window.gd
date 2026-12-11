class_name ProfessionsWindow
extends CanvasLayer
## La ventana de oficios (paso 9.3; la de Farthest Frontier con la tecla P, y la de la referencia
## del usuario, fase9/puestos_9.3.jpg, panel 6): arriba, cuántos peones quedan libres; abajo, una
## fila por oficio con su ícono, cuántos trabajan de cuántos puestos hay y "+" y "−", que suben o
## bajan el cupo del edificio de ese oficio que tenga lugar (y lo fijan: dejan de ser automáticos).
## Lee la gente y las obras; las órdenes van por Sites.

const ROWS := [["lenador", "axe", "Leñadores"], ["recolectora", "basket", "Recolectores"], ["lenera", "firewood", "Hacheros"], ["pescador", "rod", "Pescadores"], ["salina", "rake", "Salineros"], ["saladero", "salted_fish", "Saladeros"], ["secadero", "salted_fish", "Secadores"], ["ahumadero", "smoked_fish", "Ahumadores"], ["carbonera", "charcoal", "Carboneros"], ["gallinero", "eggs", "Gallineros"], ["corral_cabras", "milk", "Cabreros"], ["mina_hierro", "iron_ore", "Mineros"], ["horno_metales", "iron_ingot", "Fundidores"], ["arqueria", "bow", "Flecheros"], ["torre_vigia", "arrows", "Vigías"], ["granja", "sickle", "Labradores"], ["corral", "ox", "Boyeros"], ["puesto", "food", "Mercaderes"], ["cazador", "raw_meat", "Cazadores"], ["curandera", "herbs", "Curanderos"], ["curtiduria", "leather", "Curtidores"],
	["molino", "flour", "Molineros"], ["panaderia", "bread", "Panaderos"], ["tejedor", "cloth", "Tejedores"], ["sastre", "clothes", "Sastres"], ["zapatero", "shoes", "Zapateros"],
	["aserradero", "planks", "Aserradores"], ["barrero", "clay", "Barreros"], ["horno_tejas", "tiles", "Tejeros"], ["cantera", "stone", "Canteros"],
	["granero", "sack", "Despenseros"], ["almacen", "barrow_full", "Almaceneros"], ["deposito", "wood", "Acopiadores"]]   # 5.35: los que traen al granero y al almacén; el depósito (la tanda de almacenes)   ## todo edificio con puestos (lo vigila test_lena)

var sites: Sites = null
var people: People = null
var oxen: Oxen = null              ## para no pedir más boyeros que bueyes en cada corral (fase 9 de Gemini)
var _panel: Control = null
var _idle: Label = null
var _rows := {}                    ## tipo → {count: Label, minus: Button, plus: Button}
var _busy: Label = null
var _tick := 0.0
var _rt := RealTime.new()

func setup(p_sites: Sites, p_people: People) -> void:
	sites = p_sites
	people = p_people
	layer = 43
	_build()
	_panel.visible = false

## El máximo de puestos útiles de `site` ahora: en un corral de bueyes no supera los bueyes que viven ahí.
static func max_cupo_of(site: Dictionary, p_oxen: Oxen = null) -> int:
	var top := int(Sites.BUILDINGS[site.tipo].puestos)
	if bool(Sites.BUILDINGS[site.tipo].get("corral", false)) and p_oxen != null:
		return mini(top, p_oxen.in_pen(int(site.id)).size())
	return top

## Lo que muestra (puro): [{tipo, trabajan, puestos, tope}] por oficio y los peones libres (`tope`: hasta dónde sube el "+").
static func summary(list: Array, s: Sites, day: float, p_oxen: Oxen = null) -> Dictionary:
	var rows := {}
	for r in ROWS:
		rows[r[0]] = {"trabajan": 0, "puestos": 0, "tope": 0, "edificios": 0}
	for site in s.sites:
		if site.estado != "lista" or not rows.has(site.tipo): continue
		rows[site.tipo].puestos += int(Sites.BUILDINGS[site.tipo].puestos)   # los que da la simulación (Jobs.cupos: en automático, un corral sin bueyes igual tiene 2; la revisión de la fase 9: decía 2/0)
		rows[site.tipo].tope += max_cupo_of(site, p_oxen)   # hasta dónde sube el "+" (en un corral, sus bueyes: fase 9 de Gemini)
		rows[site.tipo].edificios += 1
	for p in list:
		if p.job < 0: continue
		var site := s.get_site(p.job)
		if not site.is_empty() and rows.has(site.tipo): rows[site.tipo].trabajan += 1
	var idle := list.filter(func(p): return p.job < 0 and p.stage(day) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0).size()   # como SiteCard y _check_stalled (fase 9 de Gemini)
	return {"oficios": rows, "peones": idle}

## "+" de un oficio: el edificio de ese oficio con menos cupo y lugar sube uno. false si no hay.
static func raise(s: Sites, tipo: String, p_oxen: Oxen = null) -> bool:
	var best: Dictionary = {}
	for site in s.sites:
		if site.tipo != tipo or site.estado != "lista": continue
		if int(site.get("cupo", 0)) >= max_cupo_of(site, p_oxen): continue
		if best.is_empty() or int(site.get("cupo", 0)) < int(best.get("cupo", 0)): best = site
	if best.is_empty(): return false
	s.set_cupo(int(best.id), int(best.get("cupo", 0)) + 1)
	return true

## "−" de un oficio: el edificio de ese oficio con más cupo baja uno. false si no hay.
static func lower(s: Sites, tipo: String) -> bool:
	var best: Dictionary = {}
	for site in s.sites:
		if site.tipo != tipo or site.estado != "lista" or int(site.get("cupo", 0)) <= 0: continue
		if best.is_empty() or int(site.get("cupo", 0)) > int(best.get("cupo", 0)): best = site
	if best.is_empty(): return false
	s.set_cupo(int(best.id), int(best.get("cupo", 0)) - 1)
	return true

func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible: _refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P:
			toggle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _panel.visible:
			_panel.visible = false
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not _panel.visible: return
	_tick -= _rt.step()   # tiempo de verdad: en pausa también se refresca
	if _tick > 0.0: return
	_tick = 0.3
	_refresh()

func _refresh() -> void:
	var day := float(Clock.day)
	var sm := summary(people.all(), sites, day, oxen)
	_idle.text = "Peones libres: %d" % int(sm.peones)
	for tipo in _rows:
		var r: Dictionary = sm.oficios[tipo]
		var row: Dictionary = _rows[tipo]
		(row.count as Label).text = "%d/%d" % [int(r.trabajan), int(r.puestos)] if int(r.edificios) > 0 else "—"
		(row.count as Label).tooltip_text = "Sin edificio todavía" if int(r.edificios) == 0 else "%d edificio%s" % [int(r.edificios), "s" if int(r.edificios) > 1 else ""]
		var cupo := 0
		for site in sites.sites:
			if site.tipo == tipo and site.estado == "lista": cupo += int(site.get("cupo", 0))
		(row.plus as Button).disabled = cupo >= int(r.tope)
		(row.minus as Button).disabled = cupo <= 0
	var building := 0
	var demolishing := 0
	var hauling := 0
	for p in people.all():
		var tail: Array = p.plan.slice(maxi(p.step, 0))
		var builds := false
		var demos := false
		var hauls := false
		for st in tail:
			var k := String(st.get("k", ""))
			if k == "construir":
				var target_s := sites.get_site(int(st.get("obra", -1))) if sites else {}
				if Sites.demolishing(target_s): demos = true
				else: builds = true
			elif k == "apisonar":
				builds = true
			elif k in ["entregar", "piedra_camino"]:
				hauls = true
		if demos: demolishing += 1
		elif builds: building += 1
		elif hauls: hauling += 1
	if demolishing > 0:
		_busy.text = "Construyen ahora: %d · desarman: %d · acarrean: %d" % [building, demolishing, hauling]
	else:
		_busy.text = "Construyen ahora: %d · acarrean: %d" % [building, hauling]

func _build() -> void:
	var holder := VBoxContainer.new()
	holder.name = "VentanaOficios"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(346, 0)
	holder.anchor_left = 1.0
	holder.anchor_right = 1.0
	holder.anchor_top = 0.0
	holder.anchor_bottom = 1.0
	holder.offset_left = -366.0
	holder.offset_right = -20.0
	holder.offset_top = 90.0
	holder.offset_bottom = -96.0   # con tope inferior y ScrollContainer: los 31 oficios entran en cualquier pantalla (fase 9 de Gemini)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = holder
	add_child(holder)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	head.z_index = 1
	holder.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	var title := UIStyle.title("OFICIOS", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title)
	var x := Button.new()
	x.text = "✕"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(func(): _panel.visible = false)
	hrow.add_child(x)
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(box)
	# Arriba, los peones libres (con su bolsa)
	var irow := HBoxContainer.new()
	irow.alignment = BoxContainer.ALIGNMENT_CENTER
	irow.add_theme_constant_override("separation", 8)
	box.add_child(irow)
	irow.add_child(_icon("sack", 30))
	_idle = _label("", 18, UIStyle.INK)
	if UIStyle.title_font(): _idle.add_theme_font_override("font", UIStyle.title_font())
	irow.add_child(_idle)
	box.add_child(UIStyle.rule())
	var scroll := ScrollContainer.new()
	scroll.name = "ListaOficios"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 220)
	box.add_child(scroll)
	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)
	for r in ROWS:
		var row := HBoxContainer.new()
		row.name = "Oficio_" + String(r[0])
		row.add_theme_constant_override("separation", 10)
		list_box.add_child(row)
		row.add_child(_medallion(r[1]))
		var name := _label(r[2], 15, UIStyle.INK)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var count := _label("", 18, UIStyle.INK)
		count.custom_minimum_size = Vector2(48, 0)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.mouse_filter = Control.MOUSE_FILTER_PASS
		if UIStyle.title_font(): count.add_theme_font_override("font", UIStyle.title_font())
		row.add_child(count)
		var tipo: String = r[0]
		var plus := _sign("+", "Uno más (en el edificio con lugar)")
		plus.name = "Mas"
		plus.pressed.connect(func():
			raise(sites, tipo, oxen)
			_refresh())
		row.add_child(plus)
		var minus := _sign("−", "Uno menos")
		minus.name = "Menos"
		minus.pressed.connect(func():
			lower(sites, tipo)
			_refresh())
		row.add_child(minus)
		_rows[tipo] = {"count": count, "plus": plus, "minus": minus}
	box.add_child(UIStyle.rule())
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	box.add_child(brow)
	brow.add_child(_icon("hammer", 22))
	_busy = _label("", 13, UIStyle.INK_SOFT)
	brow.add_child(_busy)

## El ícono en un medallón redondo de madera (como en la referencia).
func _medallion(icon: String) -> Control:
	var b := Toolbar.round_button(icon, Color(0.42, 0.30, 0.17), "")
	b.toggle_mode = false
	b.disabled = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 46)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _icon(icon: String, px: int) -> TextureRect:
	var tr := TextureRect.new()
	var path := Toolbar.ICONS % icon
	if ResourceLoader.exists(path): tr.texture = load(path)
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _sign(sign: String, tip: String) -> Button:
	var b := Toolbar.round_button("", Color(0.42, 0.30, 0.17), tip)
	b.toggle_mode = false
	b.custom_minimum_size = Vector2(32, 32)
	var l := Label.new()
	l.text = sign
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", UIStyle.GOLD)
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
