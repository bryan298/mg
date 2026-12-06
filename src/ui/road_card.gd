class_name RoadCard
extends CanvasLayer
## La ficha de un camino (13a; paneles 2 y 3 de docs/referencias/fase13/caminos_2_interfaz.jpg), con
## un clic sobre el camino: el nombre por su nivel, el largo y la velocidad, cómo va (planeado, a medio
## apisonar, esperando la tala de lo que lo tapa, terminado), los tres niveles con el de ahora
## encendido, "Mejorar a grava / a empedrado" con la piedra y el trabajo que pide (13c), la mejora en
## curso con su barra de piedras y "Cancelar la mejora", cuántos lo trabajan y "Quitar". Va antes que
## la ficha del campo en el árbol: recibe el clic que las otras dejan pasar.

signal opened

var roads: Roads = null
var harvest: Harvest = null
var stocks: Stocks = null          ## para saber si hay piedra libre (13c; main lo pone)
var sites: Sites = null            ## lo que esperan las obras va primero (Decider.road_stone_free)
var selected: int = -1
var _panel: Control = null
var _name: Label = null
var _icon_holder: Control = null
var _icon_key := ""
var _length: Label = null
var _status: Label = null
var _workers: Label = null
var _remove_btn: Button = null
var _remove_armed := 0.0
var _speed: Label = null
var _levels: Array = []            ## [[medallón, rótulo], …] de tierra, grava y empedrado
var _up_box: VBoxContainer = null  ## pedir la mejora
var _up_title: Label = null
var _up_btn: Button = null
var _up_cost: HBoxContainer = null
var _up_cost_key := ""
var _prog_box: VBoxContainer = null   ## la mejora en curso
var _prog_title: Label = null
var _prog_bar: ProgressBar = null
var _prog_text: Label = null
var _cancel_btn: Button = null
var _cancel_armed := 0.0
var _prio: CheckButton = null      ## prioridad alta (13d), como la de una obra
var _prio_row: Control = null
var _tick := 0.0
var _rt := RealTime.new()

func setup(p_roads: Roads, p_harvest: Harvest) -> void:
	roads = p_roads
	harvest = p_harvest
	layer = 40
	_build()
	_panel.visible = false
	roads.changed.connect(func(id: int):
		if selected < 0: return
		if roads.get_road(selected).is_empty(): close()
		elif id == selected or id == -1: _refresh())

func select(id: int) -> void:
	if roads.get_road(id).is_empty():
		close()
		return
	selected = id
	_remove_armed = 0.0
	_cancel_armed = 0.0
	_panel.visible = true
	opened.emit()
	_refresh()

func close() -> void:
	selected = -1
	if _panel: _panel.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var g := _ground(event.position)
		var id := roads.pick(g) if g != Vector3.INF else -1
		if id >= 0:
			select(id)
			get_viewport().set_input_as_handled()
		elif selected >= 0:
			close()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and selected >= 0:
		close()
		get_viewport().set_input_as_handled()

func _ground(at: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0))
	return hit.position if not hit.is_empty() else Vector3.INF

func _process(_delta: float) -> void:
	if selected < 0: return
	var dt := _rt.step()
	_remove_armed = maxf(_remove_armed - dt, 0.0)
	_cancel_armed = maxf(_cancel_armed - dt, 0.0)
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.3
	_refresh()

# ── Lo puro ─────────────────────────────────────────────────────────────────

## Cómo va el camino, dicho (puro). `pr`: Roads.progress_of; `working`: cuántos lo trabajan ahora;
## `lowest`: el nivel más bajo de lo hecho (-1 sin nada hecho): lo que acelera (13b).
static func status_of(pr: Dictionary, working: int, lowest: int = 0) -> String:
	var done := int(pr.hechos)
	var total := int(pr.total)
	var gain := int(round((RoadRoutes.factor(lowest) - 1.0) * 100.0))
	if done >= total: return "Terminado: por él se camina un %d %% más rápido." % gain
	if int(pr.sin_marcar) > 0: return "Hay %d árboles o rocas en el camino que nadie marcó: marcalos para talar con el hacha." % int(pr.sin_marcar)
	var left := total - done
	if int(pr.tapados) >= left: return "Esperan que talen %d árboles o rocas que lo tapan." % int(pr.en_pie)
	var line := "Apisonado %d de %d tramos: lo hecho ya se camina un %d %% más rápido." % [done, total, gain] if done > 0 else "Planeado: lo apisonan los peones libres."
	if int(pr.tapados) > 0: line += " %d %s la tala." % [int(pr.tapados), "espera" if int(pr.tapados) == 1 else "esperan"]
	if working == 0 and done < total: line += " Ahora no lo trabaja nadie."
	return line

## Lo que dice la mejora en curso (puro): {titulo, barra (0 … 1), linea, aviso}. `up`: Roads.upgrade_of;
## `pr`: Roads.progress_of; `stone_free`: las piedras libres para los caminos (-1 si no se sabe).
static func upgrade_text(up: Dictionary, pr: Dictionary, working: int, stone_free: int) -> Dictionary:
	var lvl := int(up.nivel)
	var total := int(up.piedra_total)
	var line := "%d de %d piedras · %d de %d tramos" % [int(up.piedra), total, int(up.hechos), int(up.tramos)]
	var hint := ""
	if int(pr.get("sin_piedra", 0)) > 0 and stone_free == 0: hint = "No hay piedra libre en las pilas (mandá a picar rocas)."
	elif working == 0: hint = "Ahora no lo trabaja nadie."
	return {"titulo": "Mejorando a %s" % LEVEL_WORDS[lvl], "barra": float(up.piedra) / float(maxi(total, 1)), "linea": line, "aviso": hint}

const LEVEL_WORDS := ["tierra", "grava", "empedrado"]
const LEVEL_LABELS := ["Tierra", "Grava", "Empedrado"]
const LEVEL_ICONS := ["road_dirt", "road_gravel", "road_cobble"]

## Lo que pide mejorar un camino al nivel `lvl` (puro): {piedra, horas} (las horas de trabajo de una
## persona, de día: el reloj de la referencia).
static func upgrade_cost(r: Dictionary, lvl: int) -> Dictionary:
	var stone := 0
	var secs := 0.0
	for t in r.tramos:
		if int(t.nivel) >= lvl: continue
		var len_m := float(t.b) - float(t.a)
		stone += Roads.stone_for(lvl, len_m)
		secs += float(Roads.LEVEL_INFO[Roads.LEVELS[lvl]].s) * len_m / Roads.TRAMO_M
	return {"piedra": stone, "horas": secs / Clock.SECONDS_PER_DAY_HOUR}

## La velocidad, dicha (puro): `lowest` el nivel más bajo hecho (-1 sin nada hecho).
static func speed_of(lowest: int) -> String:
	if lowest < 0: return "Velocidad: todavía como el campo"
	return "Velocidad: +%d %%" % int(round((RoadRoutes.factor(lowest) - 1.0) * 100.0))

## El medallón del camino (puro): el del nivel más bajo hecho; sin nada hecho, la herramienta.
static func icon_of(r: Dictionary) -> String:
	var lo := 99
	for t in r.tramos: lo = mini(lo, int(t.nivel)) if int(t.nivel) >= 0 else lo
	if lo == 99: return "road_tool"
	return ["road_dirt", "road_gravel", "road_cobble"][clampi(lo, 0, 2)]

# ── El panel ────────────────────────────────────────────────────────────────

func _refresh() -> void:
	var r := roads.get_road(selected)
	if r.is_empty():
		close()
		return
	_name.text = Roads.title_of(r)
	var icon := icon_of(r)
	if icon != _icon_key:
		_icon_key = icon
		for c in _icon_holder.get_children(): c.queue_free()
		_icon_holder.add_child(UIStyle.resource_icon(icon, 54))
	var tramos: int = (r.tramos as Array).size()
	_length.text = "%d m · %d %s" % [int(round(Roads.length_of(r.puntos))), tramos, "tramo" if tramos == 1 else "tramos"]
	var pr := Roads.progress_of(r, harvest.gone if harvest else {}, harvest.marked if harvest else {})
	pr["sin_piedra"] = roads.stone_short(selected)   # la que ya va en camino no falta (el revisor)
	var working := roads.workers_of(selected)
	var lowest := 99
	for t in r.tramos:
		if int(t.nivel) >= 0: lowest = mini(lowest, int(t.nivel))
	var low := lowest if lowest < 99 else -1
	_speed.text = speed_of(low)
	var up := Roads.upgrade_of(r)
	for i in _levels.size():   # el nivel de ahora encendido; el que se está haciendo, a medias
		var med: Control = _levels[i][0]
		var lab: Label = _levels[i][1]
		var now := i == low
		var coming := not up.is_empty() and i == int(up.nivel)
		med.modulate = Color(1, 1, 1, 1) if now else (Color(1, 1, 1, 0.8) if coming else Color(0.72, 0.68, 0.62, 0.55))
		(med as PanelContainer).add_theme_stylebox_override("panel", _ring(now, coming))
		lab.add_theme_color_override("font_color", UIStyle.INK if now or coming else UIStyle.INK_SOFT)
	var target := Roads.can_upgrade(r)
	_up_box.visible = target >= 0
	if target >= 0:
		var cost := upgrade_cost(r, target)
		_up_title.text = "Mejorar a %s" % LEVEL_WORDS[target]
		_up_btn.tooltip_text = "Los peones libres traen la piedra de las pilas y la ponen tramo por tramo: cada tramo acelera apenas se termina (+%d %%)." % int(round((RoadRoutes.factor(target) - 1.0) * 100.0))
		var key := "%d|%d|%d" % [target, int(cost.piedra), int(ceil(float(cost.horas)))]
		if key != _up_cost_key:
			_up_cost_key = key
			for c in _up_cost.get_children(): c.queue_free()
			_up_cost.add_child(UIStyle.amount_row([["stone", "× %d" % int(cost.piedra)]], 30, 18))
			var hrs := _label("·  unas %d h de trabajo" % maxi(int(ceil(float(cost.horas))), 1), 14, Color(0.90, 0.83, 0.66))
			_up_cost.add_child(hrs)
	_prog_box.visible = not up.is_empty()
	if not up.is_empty():
		var stone_free := Decider.road_stone_free(stocks, sites) if stocks else -1
		var tx := upgrade_text(up, pr, working, stone_free)
		_prog_title.text = String(tx.titulo)
		_prog_bar.value = float(tx.barra) * 100.0
		_prog_text.text = String(tx.linea) + ("\n" + String(tx.aviso) if String(tx.aviso) != "" else "")
		_status.text = ""
		_status.visible = false
		_cancel_btn.text = "  ¿Seguro? La piedra vuelve a la pila  " if _cancel_armed > 0.0 else "  Cancelar la mejora  "
	else:
		_status.text = status_of(pr, working, low)
		_status.visible = int(pr.hechos) < int(pr.total)   # terminado, la velocidad ya lo dice (el panel 2 de la referencia)
	_workers.text = "Lo trabajan: %d" % working if working > 0 else ""
	_workers.visible = working > 0
	_prio_row.visible = int(pr.hechos) < int(pr.total)   # mientras quede algo por hacer
	_prio.set_pressed_no_signal(int(r.get("prioridad", 0)) == 1)
	_remove_btn.text = "  ¿Seguro? Apretá otra vez  " if _remove_armed > 0.0 else "  Quitar el camino  "

## El aro de un medallón de nivel: dorado el de ahora (el panel 2), más tenue el que se está haciendo.
static func _ring(now: bool, coming: bool) -> StyleBox:
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0, 0, 0, 0)
	f.set_corner_radius_all(40)
	f.set_border_width_all(3 if now else 2)
	f.border_color = Color(0.98, 0.78, 0.30) if now else (Color(0.85, 0.66, 0.30, 0.8) if coming else Color(0.42, 0.30, 0.17, 0.7))
	if now:
		f.shadow_color = Color(1.0, 0.78, 0.25, 0.55)
		f.shadow_size = 6
	f.content_margin_left = 3; f.content_margin_right = 3; f.content_margin_top = 3; f.content_margin_bottom = 3
	return f

func _build() -> void:
	var holder := VBoxContainer.new()
	holder.name = "PanelCamino"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(340, 0)
	holder.anchor_top = 1.0
	holder.anchor_bottom = 1.0
	holder.offset_left = 16.0
	holder.offset_bottom = -16.0
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = holder
	holder.add_to_group(Notices.BELOW)
	add_child(holder)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.beam())
	head.z_index = 1
	holder.add_child(head)
	var hrow := HBoxContainer.new()
	head.add_child(hrow)
	_name = UIStyle.title("", 22)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(_name)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.flat = true
	x.add_theme_color_override("font_color", UIStyle.GOLD)
	x.pressed.connect(close)
	hrow.add_child(x)
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))
	holder.add_child(body)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	body.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_icon_holder = CenterContainer.new()
	_icon_holder.custom_minimum_size = Vector2(58, 58)
	row.add_child(_icon_holder)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_length = _label("", 17, UIStyle.INK)
	col.add_child(_length)
	_speed = _label("", 15, UIStyle.INK)
	_speed.name = "Velocidad"
	col.add_child(_speed)
	_status = _label("", 13, UIStyle.INK_SOFT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(240, 0)
	col.add_child(_status)
	_build_levels(box)
	_build_upgrade(box)
	_workers = _label("", 13, UIStyle.INK_SOFT)
	box.add_child(_workers)
	var prow := HBoxContainer.new()
	prow.name = "Prioridad"
	box.add_child(prow)
	prow.add_child(_label("PRIORIDAD ALTA", 13, UIStyle.INK))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(spacer)
	_prio = CheckButton.new()
	_prio.focus_mode = Control.FOCUS_NONE
	_prio.tooltip_text = "Los peones lo apisonan y le traen piedra antes que cosechar, acarrear o construir"
	UIStyle.style_check_paper(_prio)
	_prio.toggled.connect(func(on: bool): roads.set_priority(selected, 1 if on else 0))
	prow.add_child(_prio)
	_prio_row = prow
	var qrow := HBoxContainer.new()
	qrow.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(qrow)
	_remove_btn = Button.new()
	_remove_btn.name = "Quitar"
	_remove_btn.focus_mode = Control.FOCUS_NONE
	_remove_btn.add_theme_font_size_override("font_size", 12)
	UIStyle.style_button(_remove_btn)
	_remove_btn.tooltip_text = "Lo que el camino marcó para talar se desmarca"
	_remove_btn.pressed.connect(func():
		if _remove_armed > 0.0:
			var id := selected
			close()
			remove(id)
		else:
			_remove_armed = 3.0
			_refresh())
	qrow.add_child(_remove_btn)

## Los tres niveles en fila, con su nombre abajo (el panel 2 de la referencia).
func _build_levels(box: VBoxContainer) -> void:
	var lrow := HBoxContainer.new()
	lrow.name = "Niveles"
	lrow.alignment = BoxContainer.ALIGNMENT_CENTER
	lrow.add_theme_constant_override("separation", 22)
	box.add_child(lrow)
	for i in 3:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		lrow.add_child(cell)
		var med := PanelContainer.new()
		med.add_theme_stylebox_override("panel", _ring(false, false))
		med.add_child(UIStyle.resource_icon(LEVEL_ICONS[i], 50))
		cell.add_child(med)
		var lab := _label(LEVEL_LABELS[i], 13, UIStyle.INK_SOFT)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(lab)
		_levels.append([med, lab])

## Pedir la mejora y, mientras se hace, su avance (paneles 2 y 3 de la referencia).
func _build_upgrade(box: VBoxContainer) -> void:
	_up_box = VBoxContainer.new()
	_up_box.name = "Mejorar"
	_up_box.add_theme_constant_override("separation", 4)
	box.add_child(_up_box)
	_up_title = UIStyle.title("", 15)
	_up_title.add_theme_color_override("font_color", UIStyle.INK)
	_up_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_up_box.add_child(_up_title)
	_up_btn = Button.new()
	_up_btn.name = "BotonMejorar"
	_up_btn.focus_mode = Control.FOCUS_NONE
	_up_btn.custom_minimum_size = Vector2(0, 46)
	UIStyle.style_button(_up_btn)
	_up_btn.pressed.connect(func(): upgrade(selected))
	var inner := HBoxContainer.new()
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_theme_constant_override("separation", 6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.add_child(UIStyle.resource_icon("road_upgrade", 34))
	_up_cost = HBoxContainer.new()
	_up_cost.add_theme_constant_override("separation", 6)
	_up_cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(_up_cost)
	_up_btn.add_child(inner)
	_up_box.add_child(_up_btn)
	_prog_box = VBoxContainer.new()
	_prog_box.name = "MejoraEnCurso"
	_prog_box.add_theme_constant_override("separation", 4)
	box.add_child(_prog_box)
	_prog_title = UIStyle.title("", 15)
	_prog_title.add_theme_color_override("font_color", UIStyle.INK)
	_prog_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_box.add_child(_prog_title)
	_prog_bar = ProgressBar.new()
	_prog_bar.show_percentage = false
	_prog_bar.custom_minimum_size = Vector2(0, 14)
	_prog_bar.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.62, 0.18)   # la barra dorada del panel 3
	fill.set_corner_radius_all(2)
	_prog_bar.add_theme_stylebox_override("fill", fill)
	_prog_box.add_child(_prog_bar)
	_prog_text = _label("", 13, UIStyle.INK_SOFT)
	_prog_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prog_box.add_child(_prog_text)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	_prog_box.add_child(crow)
	_cancel_btn = Button.new()
	_cancel_btn.name = "CancelarMejora"
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.add_theme_font_size_override("font_size", 12)
	UIStyle.style_button(_cancel_btn)
	_cancel_btn.tooltip_text = "Los tramos ya mejorados quedan; la piedra que esperaba vuelve a la pila"
	_cancel_btn.pressed.connect(func():
		if _cancel_armed > 0.0:
			_cancel_armed = 0.0
			roads.cancel_upgrade(selected)
			Events.say("Mejora cancelada: la piedra que esperaba vuelve a la pila.", "info")
		else:
			_cancel_armed = 3.0
		_refresh())
	crow.add_child(_cancel_btn)

## Pide la mejora al nivel que sigue (el botón y las sondas).
func upgrade(id: int) -> int:
	var lvl := roads.upgrade(id)
	if lvl >= 0:
		Events.say("Se va a mejorar a %s: los peones libres traen la piedra de las pilas." % LEVEL_WORDS[lvl], "info")
		_refresh()
	return lvl

## Quita un camino (el botón y las sondas): lo que marcó para talar y nadie más necesita se desmarca.
func remove(id: int) -> void:
	var unmark := roads.remove(id)
	if sites: unmark = sites.adopt_marks(unmark)   # lo que tapa a una obra puesta en el bosque pasa a ella (6-dic)
	if harvest and not unmark.is_empty(): harvest.mark(unmark, false)

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
