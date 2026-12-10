class_name VillagerCard
extends CanvasLayer
## La carta del aldeano (paso 8.1 de docs/ALDEANOS.md, 5.1): con un clic sobre alguien, quién es
## (nombre, edad, lo que era, rasgos), cómo está (hambre, sed, descanso, vida y ánimo), qué hace
## y POR QUÉ (las tres opciones con más puntaje del Decider) y lo último que comió. Un anillo
## marca al elegido y la cámara lo puede seguir. Esc o un clic en el vacío la cierran.
## Como en Farthest Frontier, la vida se ve acá y no en una barrita (esa es solo para el
## combate: HealthBars). Lee la gente; no decide nada.

const WIDTH: float = 340.0
const PICK_PX: float = 30.0                ## a cuántos píxeles del clic se elige a alguien
const PAPER := Color(0.93, 0.88, 0.76, 0.97)
const WOOD := Color(0.36, 0.24, 0.14)
const INK := Color(0.22, 0.15, 0.09)
const FADED := Color(0.42, 0.33, 0.24)
const NEED_COLORS := {"saciedad": Color(0.85, 0.55, 0.2), "hidratacion": Color(0.25, 0.55, 0.85), "descanso": Color(0.55, 0.45, 0.7),
	"calor": Color(0.9, 0.42, 0.18), "vida": Color(0.75, 0.2, 0.15), "animo": Color(0.85, 0.7, 0.2)}

var people: People = null
var terrain: TerrainData = null
var camera_rig: RtsCamera = null
var selected: int = -1
var tools: Array = []                      ## una herramienta prendida (Cosechar, Construir) se queda con los clics
signal opened
var _panel: PanelContainer = null
var _name: Label = null
var _who: Label = null
var _bars := {}                            ## clave → [ProgressBar, Label]
var _doing: Label = null
var _why: Label = null
var _ate: Label = null
var _follow: Button = null
var _ring: MeshInstance3D = null
var _tick := 0.0
var _rt := RealTime.new()
var sites: Sites = null                    ## para decir su oficio (paso 9.3)
var portraits: Portraits = null            ## su retrato
var _face: TextureRect = null
var _job: Label = null
var _home: Label = null                    ## dónde vive y a cuánto de su trabajo (paso 10c)
var _family: Label = null   ## su pareja, sus hijos y de quién es hijo (11.5·3)
var _mood_why: Label = null ## lo que le suma y le resta al ánimo ahora (10-dic)

func setup(p_people: People, p_terrain: TerrainData, p_rig: RtsCamera) -> void:
	people = p_people
	terrain = p_terrain
	camera_rig = p_rig
	layer = 40
	_build()
	_panel.visible = false
	people.removed.connect(func(id: int): if id == selected: close())
	people.changed.connect(close)
	camera_rig.follow_stopped.connect(func(): if _follow: _follow.set_pressed_no_signal(false))

## El más cercano al clic en pantalla, a menos de `max_px` (puro). `points`: [id, Vector2] de los
## que se ven. -1 si no hay nadie cerca.
static func pick(points: Array, at: Vector2, max_px: float) -> int:
	var best := -1
	var best_d := max_px
	for e in points:
		var d: float = (e[1] as Vector2).distance_to(at)
		if d < best_d:
			best_d = d
			best = e[0]
	return best

func select(id: int) -> void:
	var p := people.get_person(id)
	if p == null:
		close()
		return
	selected = id
	_panel.visible = true
	_ring.visible = true
	opened.emit()
	_refresh()

func close() -> void:
	selected = -1
	if _panel: _panel.visible = false
	if _ring: _ring.visible = false
	if camera_rig and camera_rig.follow.is_valid(): camera_rig.stop_follow()

func _unhandled_input(event: InputEvent) -> void:
	for tl in tools:
		if tl.get("active"): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var id := _pick_at(event.position)
		if id >= 0:
			select(id)
			get_viewport().set_input_as_handled()
		elif selected >= 0: close()   # sin nadie debajo: el clic sigue (puede ser una obra: SiteCard)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and selected >= 0:
		close()
		get_viewport().set_input_as_handled()

func _pick_at(at: Vector2) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return -1
	var pts: Array = []
	for p in people.all():
		if p.hidden(): continue
		var up: Vector3 = p.perched_at()   # el vigía, arriba de la torre (revisión de Gemini, 8-dic)
		var chest := up + Vector3.UP * 0.9 if up != Vector3.INF else Vector3(p.position.x, _ground(p.position) + 0.9, p.position.z)
		if cam.is_position_behind(chest): continue
		pts.append([p.id, cam.unproject_position(chest)])
	return pick(pts, at, PICK_PX)

func _ground(pos: Vector3) -> float:
	return terrain.ground_height(pos.x, pos.z) if terrain else pos.y

func _process(delta: float) -> void:
	if selected < 0: return
	var p := people.get_person(selected)
	if p == null:
		close()
		return
	_ring.visible = not p.hidden()
	var up: Vector3 = p.perched_at()
	_ring.position = up + Vector3.UP * 0.05 if up != Vector3.INF else Vector3(p.position.x, _ground(p.position) + 0.05, p.position.z)
	_tick -= _rt.step()   # tiempo de verdad: en pausa también se refresca
	if _tick <= 0.0:
		_tick = 0.25
		_refresh()

func _refresh() -> void:
	var p := people.get_person(selected)
	if p == null: return
	var day := float(Clock.day)
	_name.text = p.name
	var who: PackedStringArray = ["%d años" % roundi(p.age(day))]
	if p.role != "": who.append(p.role)
	who.append(p.trait_text())
	_who.text = " · ".join(who)
	if portraits:
		var tex := portraits.get_for(p)
		if tex: _face.texture = tex
	_job.text = job_text(p, sites, day)
	_home.text = Homes.where_text(p, sites, terrain.spawn if terrain else Vector3.ZERO)
	_family.text = family_text(p, people, day + Clock.hour / 24.0)   # con la hora, como la cuna (PeopleSim)
	_family.visible = _family.text != ""
	for k in Needs.KEYS:
		var v := Needs.value(p, k)
		var words := Needs.describe(k, v)
		if k == Needs.WARMTH:   # el abrigo de piel (12e), la ropa de lino y los zapatos (5.23)
			var now_d := float(Clock.day) + Clock.hour / 24.0
			words += " · " + Clothing.words(p.coat_until, now_d, p.sex == "f")
			var garb := Clothing.garb_words(p.tunic_until, p.shoes_until, now_d)
			if garb != "": words += " · " + garb
		_set_bar(k, v, words)
	_set_bar("vida", p.health, health_words(p, float(Clock.day) + Clock.hour / 24.0))
	var mood := Needs.mood(p)
	_set_bar("animo", mood, mood_words(p, mood, day + Clock.hour / 24.0))
	_mood_why.text = UIInfo.mood_lines(Needs.mood_parts(p))   # 10-dic: lo que le suma y lo que le resta ahora (como la aprobación de Manor Lords)
	_doing.text = "Ahora: " + Plan.describe(p.current_step())
	var why: PackedStringArray = []
	for e in p.why.slice(0, 3):
		why.append("%s %d" % [Decider.OPTION_NAMES.get(e[0], e[0]), roundi(float(e[1]) * 100.0)])
	_why.text = "Por qué: " + (" · ".join(why) if not why.is_empty() else "—")
	var ate: PackedStringArray = []
	for i in range(p.meals.size() - 1, maxi(p.meals.size() - 4, 0) - 1, -1):
		ate.append(PeopleBalance.FOODS[p.meals[i]].nombre)
	_ate.text = ("Lleva %s. " % carry_words(p.carry, p.carry_n) if p.carry != "" else "") + \
		("Comió: " + ", ".join(ate) if not ate.is_empty() else "Todavía no comió en la isla.")

## Cómo está de ánimo, en palabras (puro): de luto lo dice por quién y cuánto le queda (11.5·4d);
## si no, contento, tranquilo o decaído, y si la aldea no enterró a sus muertos.
static func mood_words(p: Person, mood: float, now: float) -> String:
	var grief := Mourning.card_text(p.grief, now)
	if grief != "": return grief + (" · piensa en irse de la isla" if p.leave_warned else "")   # el de luto es el que más se desespera (el revisor)
	var base := Mood.band(p.mood_avg if p.mood_avg >= 0.0 else mood)   # la banda del ánimo de días (11.5·6)
	if p.leave_warned: base += ": piensa en irse de la isla"
	return base + (", con muertos sin enterrar" if p.gloom else "")

## La vida en palabras (puro; 12c-f): caído con lo que le queda, enfermo (de qué, por qué y cuánto le falta),
## herido y si lo curó la curandera, golpeado, débil de hambre o frío (la vida baja sin herida) o sano.
static func health_words(p: Person, now: float) -> String:
	var f := p.sex == "f"
	if p.fallen >= 0.0: return "%s: le quedan unas %d horas si no %s levantan" % ["tendida" if f else "tendido", int(ceil(p.health / PeopleSim.BLEED_PER_HOUR)), "la" if f else "lo"]
	if Sickness.is_sick(p.sick, p.sick_until, now):   # enfermo (12f): qué tiene, por qué y cuánto le falta
		var ill := Sickness.words(p.sick, p.sick_cause, p.sick_until, now)
		if p.treated_until > now: ill += " · %s atendió la curandera%s" % ["la" if f else "lo", " con hierbas" if p.treated_herbs else ""]
		if p.wounded and p.health < 95.0: ill += " · y " + ("herida" if f else "herido")
		return ill
	if p.wounded and p.health < 95.0:
		var w := "herida" if f else "herido"
		if p.treated_until > now: return "%s: %s curaron%s" % [w, "la" if f else "lo", " con hierbas" if p.treated_herbs else ""]
		return w + (": tiene que curarse" if p.health < Healing.TREAT_BELOW else "")
	if p.health < 60.0: return "débil"   # la vida baja sin herida: hambre, sed o frío
	return "golpead" + ("a" if f else "o") if p.health < 95.0 else ("sana" if f else "sano")

## Su familia en palabras (puro, 11.5·3): "Pareja de Bruno · hijos: Lucía (en la cuna) y Tomás (5 años)"
## y, si nació en la isla o llegó con sus padres, "Hija de Ana y Bruno". "" si nada.
static func family_text(p: Person, ppl: People, day: float) -> String:
	var parts: PackedStringArray = []
	var partner := ppl.get_person(p.partner) if p.partner >= 0 else null
	if partner: parts.append("Pareja de " + partner.name.get_slice(" ", 0))
	var kids: PackedStringArray = []
	for q in ppl.all():
		if p.id in q.parents:
			kids.append("%s (%s)" % [q.name.get_slice(" ", 0), "en la cuna" if Families.is_baby(q, day) else "%d años" % int(q.age(day))])
	if not kids.is_empty():
		var listed := kids[0] if kids.size() == 1 else ", ".join(kids.slice(0, kids.size() - 1)) + " y " + kids[kids.size() - 1]
		parts.append(("hijos: " if parts.size() > 0 else "Hijos: ") + listed)
	var names: PackedStringArray = []
	for id in p.parents:
		var q := ppl.get_person(int(id))
		if q: names.append(q.name.get_slice(" ", 0))
	if not names.is_empty():
		parts.append(("hija de " if p.sex == "f" else "hijo de ") + " y ".join(names) if parts.size() > 0 else ("Hija de " if p.sex == "f" else "Hijo de ") + " y ".join(names))
	return " · ".join(parts)

## Su oficio en palabras (puro): el puesto y dónde, o peón, o que es chico.
static func job_text(p: Person, s: Sites, day: float) -> String:
	if p.stage(day) == "nino": return "Es chico: todavía no trabaja."
	if s and p.job >= 0:
		var site := s.get_site(p.job)
		if not site.is_empty(): return "Oficio: %s, en %s." % [Jobs.title(site.tipo, p.sex), Sites.named(site.tipo)]
	return "Peón: acarrea, construye y junta lo que marcás."

func _set_bar(key: String, v: float, words: String) -> void:
	var pair: Array = _bars[key]
	(pair[0] as ProgressBar).value = v
	(pair[1] as Label).text = words

# ── Armado ───────────────────────────────────────────────────────────────────

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Carta"
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.anchor_left = 0.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 16.0
	_panel.offset_bottom = -16.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UIStyle.parchment(0.0))   # el mismo pergamino que el panel de la obra
	_panel.add_to_group(Notices.BELOW)   # los avisos no bajan hasta acá (el título y la cruz a la vista)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(_portrait_medal(PORTRAIT))   # su retrato en una medalla redonda (paso 8.2, panel 6 de la referencia)
	_name = _label("", 22, INK)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		_name.add_theme_font_override("font", load("res://assets/fonts/Cinzel.ttf"))
	head.add_child(_name)
	_follow = _button("Seguir", true)
	_follow.toggled.connect(_on_follow)
	head.add_child(_follow)
	var x := _button("✕", false)
	x.pressed.connect(close)
	head.add_child(x)
	_who = _label("", 13, FADED)
	_who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_who)
	_job = _label("", 14, INK)
	_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_job)
	_home = _label("", 13, FADED)
	_home.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_home)
	_family = _label("", 13, INK)
	_family.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_family)
	box.add_child(_rule())
	for k in ["saciedad", "hidratacion", "descanso", "calor", "vida", "animo"]:
		box.add_child(_bar_row(k, {"saciedad": "Comida", "hidratacion": "Agua", "descanso": "Descanso", "calor": "Calor", "vida": "Vida", "animo": "Ánimo"}[k]))
	_mood_why = _label("", 12, FADED)   # debajo del ánimo: por qué está así (10-dic)
	_mood_why.name = "PorQueAnimo"
	_mood_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mood_why.tooltip_text = "Lo que le suma y le resta al ánimo ahora. La cara de la barra es el ánimo de días: sigue a este despacio."
	_mood_why.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_mood_why)
	box.add_child(_rule())
	_doing = _label("", 15, INK)
	_doing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_doing)
	_why = _label("", 12, FADED)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_why)
	_ate = _label("", 12, FADED)
	_ate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_ate)
	# El anillo a los pies del elegido
	_ring = MeshInstance3D.new()
	_ring.name = "AnilloElegido"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.58
	tm.rings = 32
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.2, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.82, 0.35)
	_ring.material_override = mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	camera_rig.get_parent().add_child.call_deferred(_ring)

func _on_follow(on: bool) -> void:
	if on: camera_rig.follow = _followed
	else: camera_rig.stop_follow()

## Dónde está el elegido (para la cámara); Vector3.INF si ya no hay nadie elegido.
func _followed() -> Vector3:
	var q := people.get_person(selected)
	return q.position if q else Vector3.INF

## El retrato en una medalla: un disco que recorta la cara (clip_children) y el aro de bronce encima.
func _portrait_medal(size: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(size, size)
	var disk := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.21, 0.14)
	sb.set_corner_radius_all(int(size * 0.5))
	disk.add_theme_stylebox_override("panel", sb)
	disk.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var inset := size * 0.08
	disk.position = Vector2(inset, inset)
	disk.size = Vector2(size - 2.0 * inset, size - 2.0 * inset)
	disk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(disk)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.position = Vector2(0, size * 0.02)
	_face.size = disk.size
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disk.add_child(_face)
	var ring := TextureRect.new()
	ring.texture = UIStyle.theme_tex("ui_aro_liso.png")
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.stretch_mode = TextureRect.STRETCH_SCALE
	ring.size = Vector2(size, size)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(ring)
	return box

## El ícono de cada necesidad (paso 8.2, panel 6): la comida, el agua, la cama, la llama, el corazón y el ánimo.
const NEED_ICONS := {"saciedad": "res://assets/ui/icons/resources/icon_food_resource.png", "hidratacion": "res://assets/ui/icons/resources/icon_water_resource.png",
	"descanso": "res://assets/ui/icons/resources/icon_bed_resource.png", "calor": "res://assets/ui/icons/resources/icon_fire_resource.png",
	"vida": "res://assets/ui/icons/resources/icon_heart_resource.png", "animo": "res://assets/ui/hud/icon_morale.png"}
const PORTRAIT: float = 66.0

func _bar_row(key: String, title: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var ic := TextureRect.new()
	if ResourceLoader.exists(NEED_ICONS.get(key, "")): ic.texture = load(NEED_ICONS[key])
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(22, 22)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var t := _label(title, 13, INK)
	t.custom_minimum_size = Vector2(62, 0)
	row.add_child(t)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(120, 12)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := UIStyle.meter_track()
	var fill := StyleBoxFlat.new()
	fill.bg_color = NEED_COLORS[key]
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	var words := _label("", 12, FADED)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_bars[key] = [bar, words]
	return row

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(WOOD, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	return r

func _button(text: String, toggle: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = WOOD if state.begins_with("pressed") or state == "hover_pressed" else Color(WOOD, 0.75 if state == "hover" else 0.55)
		s.set_corner_radius_all(3)
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 2
		s.content_margin_bottom = 2
		b.add_theme_stylebox_override(state, s)
	b.add_theme_color_override("font_color", Color(0.97, 0.93, 0.84))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.45))
	b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.85, 0.45))
	return b

## Cómo se dice lo que lleva (puro): "un tronco", "2 atados de leña", "galleta de barco".
static func carry_words(kind: String, n: int) -> String:
	if kind == "cuerpo": return "un cuerpo en su mortaja"   # el entierro (11.5·4c): `n` es el tamaño, no cuántos
	var info: Dictionary = Stocks.catalog(kind)
	if n <= 1: return String(info.get("uno", info.get("nombre", kind)))
	return Stocks.count_words(kind, n)
