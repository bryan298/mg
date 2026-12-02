class_name FirstStepsPanel
extends CanvasLayer
## El pergamino de los primeros pasos (FirstSteps), arriba a la izquierda, debajo de
## la barra de recursos: las próximas tres metas y, al cumplir una, la tacha un rato
## y avisa. Con todas cumplidas muestra la meta del nivel siguiente. Se pliega con el
## botón de la esquina. Se guarda lo cumplido (`serialize`).

const REFRESH_S: float = 1.0
const FADE_S: float = 6.0

var completed: Array = []
var _collapsed := false
var _just_done := {}          ## id → segundos que le quedan tachada a la vista
var _timer := 0.0
var _panel: PanelContainer = null
var _list: VBoxContainer = null
var _toggle: Button = null
var _title: Label = null

func _ready() -> void:
	layer = 35
	_build()
	_refresh()

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.parchment(10))
	_panel.position = Vector2(12, 92)
	_panel.custom_minimum_size = Vector2(300, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	_title = Label.new()
	_title.text = "Primeros pasos"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_color_override("font_color", UIStyle.INK)
	_title.add_theme_font_size_override("font_size", 16)
	var tf := UIStyle.title_font()
	if tf: _title.add_theme_font_override("font", tf)
	head.add_child(_title)
	_toggle = Button.new()
	_toggle.flat = true
	_toggle.text = "–"
	_toggle.tooltip_text = "Plegar o desplegar"
	_toggle.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	_toggle.pressed.connect(func():
		_collapsed = not _collapsed
		_refresh())
	head.add_child(_toggle)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	vb.add_child(_list)

func _process(delta: float) -> void:
	_timer += delta
	for id in _just_done.keys():
		_just_done[id] = float(_just_done[id]) - delta
		if float(_just_done[id]) <= 0.0: _just_done.erase(id)
	if _timer < REFRESH_S: return
	_timer = 0.0
	_check()
	_refresh()

func _state() -> Dictionary:
	var svc = get_node_or_null("/root/Services")
	var gm = get_node_or_null("/root/GameManager3D")
	var vm = svc.villager_manager if svc else null
	var bm = svc.building_manager if svc else null
	var built: Array = []
	var pop := 0
	if bm:
		for b in bm.placed_buildings:
			if b and b.active and not b.type in built: built.append(b.type)
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive: pop += 1
	var food := 0
	if gm:
		for f in ResourceManager.FOOD_TYPES: food += int(gm.resources.get(f, 0))
	return {"pop": pop, "housing": bm.get_housing_cap() if bm else 0, "built": built, "food": food}

func _check() -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	for id in FirstSteps.done(_state()):
		if id in completed: continue
		completed.append(id)
		_just_done[id] = FADE_S
		if gm: gm.game_notification.emit("✔ Primer paso: %s." % FirstSteps.text_of(id), "success")
		if FirstSteps.all_done(completed) and gm:
			gm.game_notification.emit("📜 Los primeros pasos están dados. Lo que sigue lo dice el nombre de la aldea, arriba.", "info")

func _refresh() -> void:
	if _list == null: return
	for c in _list.get_children(): c.queue_free()
	_toggle.text = "+" if _collapsed else "–"
	if _collapsed: return
	for id in _just_done:
		_list.add_child(_line("☑ " + FirstSteps.text_of(id), "", true))
	if FirstSteps.all_done(completed):
		var st := SettlementTiers.current
		var goal := SettlementTiers.next_goal(st.tier, int(_state().pop), _state().built) if st else ""
		_title.text = "Lo que sigue"
		if goal != "": _list.add_child(_line(goal, "", false))
		return
	for g in FirstSteps.next(completed):
		_list.add_child(_line("☐ " + g.text, g.hint, false))

func _line(text: String, hint: String, crossed: bool) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 280
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", UIStyle.INK_SOFT if crossed else UIStyle.INK)
	vb.add_child(l)
	if hint != "":
		var h := Label.new()
		h.text = hint
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size.x = 280
		h.add_theme_font_size_override("font_size", 11)
		h.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		vb.add_child(h)
	return vb

func serialize() -> Dictionary:
	return {"completed": completed.duplicate(), "collapsed": _collapsed}

func deserialize(d: Dictionary) -> void:
	completed = (d.get("completed", []) as Array).duplicate()
	_collapsed = bool(d.get("collapsed", false))
	_just_done.clear()
	_refresh()
