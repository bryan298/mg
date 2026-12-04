class_name FieldCard
extends CanvasLayer
## El panel de un campo (la siembra, parte 3: panel 2 de docs/referencias/fase11/siembra_6_interfaz.jpg),
## con un clic sobre el campo: la rotación (tres medallones, uno por año; clic cambia el cultivo de
## ese año), la línea del año con cuándo se ara, se siembra y se cosecha y una marca en hoy, la
## fertilidad con su techo y hacia dónde la lleva la rotación, el rinde previsto con su porqué (el
## suelo, el clima, el cansancio, lo tardío o lo verde), qué está pasando, quiénes lo trabajan
## ahora, la prioridad y "Cosechar ya". Lee `Fields`; las órdenes van por ahí.

signal opened

const ORDER := ["nabo", "habas", "trigo", "lino", "barbecho"]   ## el orden en que cambia un medallón
const ICON := {"trigo": "sheaf", "nabo": "turnip", "habas": "bean_pod", "lino": "flax", "barbecho": "fallow"}
const REASON_ICON := {"suelo": "plowed", "clima": "frost_leaf", "cansancio": "dry_soil", "tarde": "calendar", "temprano": "sickle"}
const REASON_TIP := {"suelo": "la fertilidad del suelo", "clima": "lo que se llevaron la helada y la sequía",
	"cansancio": "el mismo cultivo años seguidos cansa la tierra", "tarde": "maduro hace días: se pierde en el campo",
	"temprano": "cosechado antes de madurar"}
const SEASON_COL := [Color(0.55, 0.72, 0.35), Color(0.93, 0.80, 0.36), Color(0.86, 0.52, 0.22), Color(0.62, 0.76, 0.90)]

var fields: Fields = null
var people: People = null
var portraits: Portraits = null
var stocks: Stocks = null
var ceiling_of: Callable = Callable()
var now_days: Callable = Callable()
var selected: int = -1
var _panel: Control = null
var _name: Label = null
var _slots: Array = []             ## los tres medallones de la rotación
var _timeline: Control = null
var _fert: ProgressBar = null
var _notch: ColorRect = null
var _fert_text: Label = null
var _yield: Label = null
var _reasons: HBoxContainer = null
var _status: Label = null
var _faces: HBoxContainer = null
var _faces_key := ""
var _prio: CheckButton = null
var _now_btn: Button = null
var _remove_btn: Button = null
var _remove_armed := 0.0
var _tick := 0.0
var _rt := RealTime.new()

func setup(p_fields: Fields) -> void:
	fields = p_fields
	layer = 40
	_build()
	_panel.visible = false
	fields.changed.connect(func(id: int): if id == selected: _refresh())

func select(id: int) -> void:
	if fields.get_field(id).is_empty():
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

## El campo bajo el clic (puro con los datos): el que tiene ese punto adentro. -1 si ninguno.
static func pick(list: Array, ground: Vector3) -> int:
	for f in list:
		if FieldsView.cell_at(f, ground).x >= 0: return int(f.id)
	return -1

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var g := _ground(event.position)
		var id := pick(fields.fields, g) if g != Vector3.INF else -1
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

## El nombre del campo (puro): por lo que tiene o lo que le toca este año.
static func title_of(f: Dictionary) -> String:
	var crop := String(f.crop) if String(f.crop) != "" and String(f.stage) in ["creciendo", "maduro"] else Farming.planned(f)
	if crop == "barbecho": return "Campo en barbecho"
	return "Campo de %s" % String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop))

## Qué está pasando en el campo, dicho (puro).
static func status_text(f: Dictionary, season: int, seeds: Dictionary) -> String:
	var crop := Farming.planned(f)
	var name := String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop))
	var pct := int(round(float(f.work) * 100.0))
	match String(f.stage):
		"vacio":
			if f.get("rest", false): return "Ya dio su cosecha este año: descansa hasta la primavera."
			if crop == "barbecho": return "En barbecho todo el año: la tierra se repone."
			if pct > 0: return "Arando: %d %%." % pct
			if Farming.can_plow(crop, season): return "A arar para sembrar %s." % name
			return "Espera %s para arar (los %s se siembran en %s)." % [_season_name(_plow_season(crop)), name, _season_name(int(PeopleBalance.CROPS[crop].siembra))]
		"arado":
			if pct > 0: return "Sembrando %s: %d %%." % [name, pct]
			if Farming.can_sow(crop, season):
				var need := Farming.seed_need(f, crop)
				var have := float(seeds.get(crop, 0.0))
				if have < need - 0.001: return "Falta semilla de %s: hay %d de %d." % [name, int(floor(have)), int(ceil(need))]
				return "Arado: a sembrar %s." % name
			return "Arado: espera %s para sembrar." % _season_name(int(PeopleBalance.CROPS[crop].siembra))
		"creciendo":
			var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
			if season == 3 and c.get("invierno", false): return "Duerme bajo la nieve: sigue creciendo en primavera."
			return "Creciendo: %d de %d días." % [int(floor(float(f.grown))), int(c.get("dias", 0))]
		"maduro":
			if pct > 0: return "Cosechando: %d %%." % pct
			return "Maduro: a cosechar."
	return ""

static func _season_name(s: int) -> String:
	return String(GameClock.SEASON_NAMES[clampi(s, 0, 3)]).to_lower()

static func _plow_season(crop: String) -> int:
	return int(Farming.calendar(crop).get("arar", 0)) / GameClock.DAYS_PER_SEASON

## Hacia dónde lleva la rotación la fertilidad este año (puro): +1 la sube, −1 la baja, 0 nada.
static func soil_trend(f: Dictionary) -> int:
	var crop := Farming.planned(f)
	if crop == "barbecho": return 1
	var d := float(PeopleBalance.CROPS.get(crop, {}).get("suelo", 0.0))
	return 1 if d > 0.0 else (-1 if d < 0.0 else 0)

## Las razones del rinde para mostrarlas (puro): [[ícono, "−50 %", ayuda], …], sin las que no restan.
static func reason_chips(reasons: Array) -> Array:
	var out: Array = []
	for r in reasons:
		var k := float(r[1])
		if k >= 0.995: continue
		out.append([REASON_ICON.get(String(r[0]), "warning"), "−%d %%" % int(round((1.0 - k) * 100.0)), REASON_TIP.get(String(r[0]), String(r[0]))])
	return out

## El que sigue en la ronda de cultivos (puro).
static func next_crop(crop: String) -> String:
	var i := ORDER.find(crop)
	return ORDER[(i + 1) % ORDER.size()]

# ── El dibujo ───────────────────────────────────────────────────────────────

func _refresh() -> void:
	var f := fields.get_field(selected)
	if f.is_empty():
		close()
		return
	var day := int(Clock.day)
	var season := GameClock.season_of(day)
	var now := float(now_days.call()) if now_days.is_valid() else float(day)
	_name.text = title_of(f)
	# La rotación
	var plan: Array = f.plan
	for k in _slots.size():
		var b: Button = _slots[k]
		var crop := String(plan[k % plan.size()])
		(b.get_node("Icono") as TextureRect).texture = _icon_tex(ICON.get(crop, "fallow"))
		var here: bool = k == int(f.slot) and not f.get("rest", false)
		for state in ["normal", "hover", "pressed", "disabled"]:   # también el deshabilitado: el año en marcha no se cambia y es el que se resalta (el revisor)
			var sb := (b.get_theme_stylebox(state) as StyleBoxFlat)
			sb.border_color = UIStyle.GOLD if here else Color(0.55, 0.40, 0.22)
			sb.set_border_width_all(4 if here else 3)
		var why := Farming.why_not_change_plan(f, k)
		b.disabled = why != ""
		var cname := "barbecho" if crop == "barbecho" else String(PeopleBalance.CROPS.get(crop, {}).get("nombre", crop))
		b.tooltip_text = "Año %d: %s%s · %s" % [k + 1, cname, " (este año)" if k == int(f.slot) else "", why if why != "" else "clic cambia el cultivo"]
	# La línea del año
	_timeline.set("crop", Farming.planned(f))
	_timeline.set("today", Farming.day_of_year(day))
	_timeline.queue_redraw()
	# La fertilidad
	var soil := fields.soil_of(f, ceiling_of) if ceiling_of.is_valid() else {"valor": 1.0, "techo": 1.0}
	_fert.value = float(soil.valor) * 100.0
	_notch.position.x = _fert.size.x * clampf(float(soil.techo), 0.0, 1.0) - 2.0
	var trend := soil_trend(f)
	_fert_text.text = "Fertilidad %d %% (techo %d %%)%s" % [int(round(float(soil.valor) * 100.0)), int(round(float(soil.techo) * 100.0)), ["  ↘ la baja", "", "  ↗ la sube"][trend + 1]]
	# El rinde previsto y su porqué
	var y := Farming.expected_yield(f, float(soil.valor), now)
	var what := String(PeopleBalance.CROPS.get(String(y.get("cultivo", "")), {}).get("da", ""))
	_yield.text = "Previsto %d / %d" % [int(y.previsto), int(y.base)] if int(y.base) > 0 else "Descansa: no da nada este año"
	_yield.tooltip_text = "%s: lo que va a dar con lo que le pasó, de lo que daría con todo a favor" % (Stocks.catalog(what).get("nombre", what) if what != "" else "Nada")
	for c in _reasons.get_children(): c.queue_free()
	for chip in reason_chips(y.get("razones", [])):
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.tooltip_text = String(chip[2])
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_child(UIStyle.resource_icon(String(chip[0]), 24))
		cell.add_child(_label(String(chip[1]), 13, UIStyle.INK_RED))
		_reasons.add_child(cell)
	_status.text = status_text(f, season, stocks.seeds if stocks else {})
	# Quiénes lo trabajan ahora
	var who: Array = workers_on(people.all() if people else [], int(f.id))
	var ready: Array = who.map(func(p): return portraits != null and portraits.get_for(p) != null)
	var key := "%s|%s" % [str(who.map(func(p): return p.id)), str(ready)]
	if key != _faces_key:
		_faces_key = key
		for c in _faces.get_children(): c.queue_free()
		if who.is_empty(): _faces.add_child(_label("Nadie ahora", 13, UIStyle.INK_SOFT))
		for p in who: _faces.add_child(_face(p))
	_prio.set_pressed_no_signal(int(f.get("prioridad", 0)) > 0)
	var why_now := Farming.why_not_harvest_now(f)
	_now_btn.disabled = why_now != ""
	_now_btn.tooltip_text = why_now if why_now != "" else "Levantarlo ya: rinde lo que alcanzó a crecer (%d %%)" % int(round(float(f.grown) / maxf(float(PeopleBalance.CROPS.get(String(f.crop), {}).get("dias", 1.0)), 0.001) * 100.0))
	_remove_btn.text = "  ¿Seguro? Apretá otra vez  " if _remove_armed > 0.0 else "  Quitar el campo  "

## Los que trabajan ahora ese campo (puro con los datos): un paso "campo" de ese campo en su plan.
static func workers_on(all: Array, id: int) -> Array:
	var out: Array = []
	for p in all:
		for st in p.plan:
			if String(st.get("k", "")) == "campo" and int(st.get("campo", -1)) == id:
				out.append(p)
				break
	return out

func _icon_tex(name: String) -> Texture2D:
	var path := UIStyle.RES_ICON_DIR + "icon_%s_resource.png" % name
	return load(path) if ResourceLoader.exists(path) else null

func _face(p: Person) -> Control:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(46, 46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.21, 0.14)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.72, 0.53, 0.25)
	sb.set_corner_radius_all(23)
	sb.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", sb)
	var tr := TextureRect.new()
	tr.texture = portraits.get_for(p) if portraits else null
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(40, 40)
	frame.add_child(tr)
	frame.tooltip_text = "%s, %s" % [p.name, Jobs.title("granja", p.sex)]
	return frame

func _build() -> void:
	var holder := VBoxContainer.new()
	holder.name = "PanelCampo"
	holder.add_theme_constant_override("separation", -6)
	holder.custom_minimum_size = Vector2(360, 0)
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
	# La rotación: tres medallones con flechitas
	box.add_child(_label("ROTACIÓN", 13, UIStyle.INK_SOFT))
	var rrow := HBoxContainer.new()
	rrow.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_theme_constant_override("separation", 8)
	box.add_child(rrow)
	for k in 3:
		if k > 0:
			var arrow := _label("›", 30, UIStyle.INK_SOFT)
			rrow.add_child(arrow)
		var b := Button.new()
		b.name = "Anio%d" % (k + 1)
		b.custom_minimum_size = Vector2(66, 66)
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.93, 0.86, 0.70) if st != "hover" else Color(0.98, 0.92, 0.78)
			sb.set_corner_radius_all(33)
			sb.set_border_width_all(3)
			sb.border_color = Color(0.55, 0.40, 0.22)
			b.add_theme_stylebox_override(st, sb if st == "normal" else sb.duplicate())
		var ic := TextureRect.new()
		ic.name = "Icono"
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 9; ic.offset_top = 9; ic.offset_right = -9; ic.offset_bottom = -9
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		var slot := k
		b.pressed.connect(func(): _change(slot))
		rrow.add_child(b)
		_slots.append(b)
	# La línea del año
	_timeline = YearLine.new()
	_timeline.custom_minimum_size = Vector2(320, 50)
	box.add_child(_timeline)
	# La fertilidad, con su techo
	_fert_text = _label("", 13, UIStyle.INK)
	box.add_child(_fert_text)
	_fert = ProgressBar.new()
	_fert.show_percentage = false
	_fert.custom_minimum_size = Vector2(0, 14)
	_fert.add_theme_stylebox_override("background", UIStyle.meter_track())
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.48, 0.62, 0.25)
	fill.set_corner_radius_all(2)
	_fert.add_theme_stylebox_override("fill", fill)
	box.add_child(_fert)
	_notch = ColorRect.new()
	_notch.color = Color(0.30, 0.20, 0.10)
	_notch.size = Vector2(4, 20)
	_notch.position = Vector2(0, -3)
	_notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notch.tooltip_text = "El techo: lo más que da esta tierra"
	_fert.add_child(_notch)
	# El rinde previsto y su porqué
	var yrow := HBoxContainer.new()
	yrow.add_theme_constant_override("separation", 10)
	box.add_child(yrow)
	_yield = _label("", 18, UIStyle.INK)
	_yield.mouse_filter = Control.MOUSE_FILTER_PASS
	if UIStyle.title_font(): _yield.add_theme_font_override("font", UIStyle.title_font())
	_yield.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yrow.add_child(_yield)
	_reasons = HBoxContainer.new()
	_reasons.add_theme_constant_override("separation", 8)
	yrow.add_child(_reasons)
	_status = _label("", 13, UIStyle.INK_SOFT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(320, 0)
	box.add_child(_status)
	box.add_child(_label("TRABAJAN AHORA", 13, UIStyle.INK_SOFT))
	_faces = HBoxContainer.new()
	_faces.add_theme_constant_override("separation", 6)
	box.add_child(_faces)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	box.add_child(prow)
	prow.add_child(_label("PRIORIDAD", 13, UIStyle.INK))
	_prio = CheckButton.new()
	_prio.focus_mode = Control.FOCUS_NONE
	_prio.tooltip_text = "Los labradores van primero a este campo"
	UIStyle.style_check_paper(_prio)
	_prio.toggled.connect(func(on: bool): fields.set_priority(selected, 1 if on else 0))
	prow.add_child(_prio)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(sp)
	_now_btn = Button.new()
	_now_btn.name = "CosecharYa"
	_now_btn.text = "  Cosechar ya  "
	_now_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(_now_btn)
	_now_btn.pressed.connect(func():
		var f := fields.get_field(selected)
		if not f.is_empty() and Farming.harvest_now(f, float(now_days.call()) if now_days.is_valid() else float(Clock.day)):
			fields.changed.emit(selected)
			Events.say("A cosechar ya el %s: rinde lo que alcanzó a crecer." % title_of(f).to_lower(), "info"))
	prow.add_child(_now_btn)
	var qrow := HBoxContainer.new()
	qrow.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(qrow)
	_remove_btn = Button.new()
	_remove_btn.name = "Quitar"
	_remove_btn.focus_mode = Control.FOCUS_NONE
	_remove_btn.add_theme_font_size_override("font_size", 12)
	UIStyle.style_button(_remove_btn)
	_remove_btn.tooltip_text = "Se pierde lo sembrado; la tierra guarda su fertilidad"
	_remove_btn.pressed.connect(func():
		if _remove_armed > 0.0:
			var id := selected
			close()
			fields.remove(id)
		else:
			_remove_armed = 3.0
			_refresh())
	qrow.add_child(_remove_btn)

func _change(slot: int) -> void:
	var f := fields.get_field(selected)
	if f.is_empty() or Farming.why_not_change_plan(f, slot) != "": return
	var plan: Array = f.plan
	fields.set_plan(selected, slot, next_crop(String(plan[slot % plan.size()])))
	_refresh()

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## La línea del año (panel 2 de la referencia): las cuatro estaciones en sus colores con su inicial,
## cuándo se ara, se siembra y se cosecha el cultivo del año (cada ícono sobre un disco oscuro; si dos
## caen el mismo día se corren) y una marca en hoy.
class YearLine extends Control:
	var crop := ""
	var today := 0
	const ICON_PX := 24.0
	## Las texturas, guardadas: un load() dentro de _draw se libera al salir y el lienzo dibuja blanco
	## (draw_texture_rect solo se queda con el RID)
	var _tex := {}

	func _icon(name: String) -> Texture2D:
		if not _tex.has(name):
			var path := UIStyle.RES_ICON_DIR + "icon_%s_resource.png" % name
			_tex[name] = load(path) if ResourceLoader.exists(path) else null
		return _tex[name]

	func _draw() -> void:
		var w := size.x
		var bar_y := 4.0
		var bar_h := 30.0
		var year := float(GameClock.DAYS_PER_SEASON * 4)
		var font := get_theme_default_font()
		for s in 4:
			var x0 := w * s / 4.0
			draw_rect(Rect2(x0, bar_y, w / 4.0, bar_h), FieldCard.SEASON_COL[s])
			draw_line(Vector2(x0, bar_y), Vector2(x0, bar_y + bar_h), Color(0.35, 0.25, 0.12, 0.6), 1.0)
			draw_string(font, Vector2(x0 + 4, bar_y + bar_h - 6), String(GameClock.SEASON_NAMES[s]).left(1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.25, 0.18, 0.10, 0.7))
		draw_rect(Rect2(0, bar_y, w, bar_h), Color(0.35, 0.25, 0.12), false, 2.0)
		var cal := Farming.calendar(crop)
		if cal.is_empty():
			draw_string(font, Vector2(0, bar_y + 20), "descansa todo el año", HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(0.25, 0.18, 0.10))
		else:
			var xs: Array = []
			for e in [["arar", "plow"], ["sembrar", "seed_bag"], ["cosechar", "sickle"]]:
				var x := clampf(w * (float(cal[e[0]]) + 0.5) / year, ICON_PX * 0.5 + 1.0, w - ICON_PX * 0.5 - 1.0)
				for prev in xs:   # el mismo día: uno al lado del otro
					if absf(x - float(prev)) < ICON_PX: x = float(prev) + ICON_PX + 2.0
				xs.append(x)
				var c := Vector2(x, bar_y + bar_h * 0.5)
				draw_circle(c, ICON_PX * 0.5 + 1.0, Color(0.30, 0.21, 0.12, 0.92))
				var tex := _icon(String(e[1]))
				if tex: draw_texture_rect(tex, Rect2(c - Vector2.ONE * ICON_PX * 0.42, Vector2.ONE * ICON_PX * 0.84), false)
		# Hoy: un triangulito abajo
		var tx := w * (float(today) + 0.5) / year
		draw_colored_polygon(PackedVector2Array([Vector2(tx, bar_y + bar_h + 1), Vector2(tx - 7, bar_y + bar_h + 12), Vector2(tx + 7, bar_y + bar_h + 12)]), Color(0.30, 0.45, 0.20))
