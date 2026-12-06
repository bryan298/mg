class_name RoadCard
extends CanvasLayer
## La ficha de un camino (13a; panel 2 de docs/referencias/fase13/caminos_2_interfaz.jpg), con un
## clic sobre el camino: el nombre por su nivel, el largo, cómo va (planeado, a medio apisonar,
## esperando la tala de lo que lo tapa, terminado), cuántos lo trabajan y "Quitar". La velocidad
## ("+25 %") y la mejora a grava y empedrado llegan con 13b y 13c: acá no se muestran hasta que
## existan. Va antes que la ficha del campo en el árbol: recibe el clic que las otras dejan pasar.

signal opened

var roads: Roads = null
var harvest: Harvest = null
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
	var working := roads.workers_of(selected)
	var lowest := 99
	for t in r.tramos:
		if int(t.nivel) >= 0: lowest = mini(lowest, int(t.nivel))
	_status.text = status_of(pr, working, lowest if lowest < 99 else -1)
	_workers.text = "Lo trabajan: %d" % working if working > 0 else ""
	_workers.visible = working > 0
	_remove_btn.text = "  ¿Seguro? Apretá otra vez  " if _remove_armed > 0.0 else "  Quitar el camino  "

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
	_status = _label("", 13, UIStyle.INK_SOFT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(240, 0)
	col.add_child(_status)
	_workers = _label("", 13, UIStyle.INK_SOFT)
	box.add_child(_workers)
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

## Quita un camino (el botón y las sondas): lo que marcó para talar y nadie más necesita se desmarca.
func remove(id: int) -> void:
	var unmark := roads.remove(id)
	if harvest and not unmark.is_empty(): harvest.mark(unmark, false)

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
