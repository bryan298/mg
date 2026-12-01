class_name SaltCouncil
extends CanvasLayer
## ═══════════════════════════════════════════════════════════════════════════
##  El Consejo de Salmar y el dilema de la sal-de-luz (tecla K)
## ═══════════════════════════════════════════════════════════════════════════
##  La sal-de-luz no alcanza para todo. El jugador decide a qué se destina lo que
##  sale de las salinas (el cristal de Ilda siempre es para el primer faro):
##    · faros   — se reserva para encender faros: frena la Crecida (por defecto).
##    · acero   — con una herrería y 2 lingotes, cada cristal forja 3 de acero de
##                sal: la milicia recluta con la espada de sal (22 de daño).
##    · brasero — en otoño e invierno cada cristal mantiene encendido el brasero
##                de 3 casas durante 30 días: calor sin leña.
##  Ilda y Teodric reaccionan a cada decisión. Se guarda con la partida.
## ═══════════════════════════════════════════════════════════════════════════

signal policy_changed(policy: String)

const POLICIES: Array[Dictionary] = [
	{"id": "faros", "title": "🗼 Para los faros",
	 "text": "La sal se guarda para encender faros. El mar sube menos cada invierno.",
	 "voice": "Ilda: «Así empezó todo, al revés. Esta vez la luz va primero.»"},
	{"id": "acero", "title": "⚔️ Acero de sal",
	 "text": "La herrería funde cada cristal con 2 lingotes: 3 espadas que no se rompen para la milicia.",
	 "voice": "Teodric: «Un faro no detiene una flecha. Primero, que vivamos para verlo.»"},
	{"id": "brasero", "title": "🔥 Braseros",
	 "text": "En otoño e invierno, cada cristal calienta 3 casas durante 30 días sin gastar leña.",
	 "voice": "Ilda: «El calor de hoy... a costa del mar de mañana. Que no se nos olvide.»"},
]
const BRAZIER_DAYS: int = 30
const HOUSES_PER_CRYSTAL: int = 3
const STEEL_PER_CRYSTAL: int = 3
const INGOTS_PER_CRYSTAL: int = 2

var policy: String = "faros"
var steel_forged: int = 0   ## acero de sal forjado en toda la partida (final «La Sal»)
var _gm: Node = null
var _panel: Control = null
var _status: Label = null
var _buttons: Dictionary = {}
var _lost_box: VBoxContainer = null

func _ready() -> void:
	layer = 40
	add_to_group("salt_council")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

## ¿Puede un faro tomar sal-de-luz de los almacenes?
func allows_faros() -> bool:
	return policy == "faros"

func set_policy(p: String) -> void:
	if p == policy: return
	for pol in POLICIES:
		if pol.id == p:
			policy = p
			policy_changed.emit(p)
			if _gm:
				_gm.game_notification.emit("🧂 Decreto de la sal: %s. %s" % [pol.title, pol.voice], "info")
			var el = get_node_or_null("/root/EventLog")
			if el and el.has_method("log_event"):
				el.log_event("Decreto de la sal: %s" % pol.title, "info")
	_refresh()

func _bm():
	var svc = get_node_or_null("/root/Services")
	return svc.building_manager if svc else null

func _stored_total(res: String) -> int:
	var bm = _bm()
	if bm == null: return 0
	var n := 0
	for b in bm.placed_buildings:
		if b.active: n += int(b.stored.get(res, 0))
	return n

# ── Efecto diario ──────────────────────────────────────────────────────────

func _on_day_changed(_day: int) -> void:
	match policy:
		"acero": _forge_salt_steel()
		"brasero": _light_braziers()
	_tick_braziers()
	_refresh()

func _forge_salt_steel() -> void:
	var bm = _bm()
	if bm == null or not bm.has_method("get_buildings_of_type"): return
	if bm.get_buildings_of_type("blacksmith").is_empty(): return
	if _stored_total("sal_de_luz") < 1 or _stored_total("iron_ingot") < INGOTS_PER_CRYSTAL: return
	if _gm.spend_resource("sal_de_luz", 1) and _gm.spend_resource("iron_ingot", INGOTS_PER_CRYSTAL):
		var left: int = _gm.add_resource("salt_steel", STEEL_PER_CRYSTAL)
		steel_forged += STEEL_PER_CRYSTAL - left
		_gm.game_notification.emit("⚔️ La herrería forjó %d de acero de sal." % (STEEL_PER_CRYSTAL - left), "success")

func _light_braziers() -> void:
	if _gm == null or int(_gm.season) < 2: return   # solo otoño (2) e invierno (3)
	var bm = _bm()
	if bm == null: return
	var cold: Array = []
	for b in bm.placed_buildings:
		if b.active and b.type in ["hut", "house", "stone_house"] and int(b.get_meta("brasero_days", 0)) <= 0:
			cold.append(b)
	if cold.is_empty() or _stored_total("sal_de_luz") < 1: return
	if not _gm.spend_resource("sal_de_luz", 1): return
	var lit := 0
	for b in cold:
		if lit >= HOUSES_PER_CRYSTAL: break
		b.set_meta("brasero_days", BRAZIER_DAYS)
		lit += 1
	_gm.game_notification.emit("🔥 Un cristal de sal-de-luz calienta %d casas este invierno." % lit, "success")

func _tick_braziers() -> void:
	var bm = _bm()
	if bm == null: return
	for b in bm.placed_buildings:
		var d: int = int(b.get_meta("brasero_days", 0))
		if d <= 0: continue
		b.set_meta("brasero_days", d - 1)
		# El brasero cuenta como leña en la casa: los aldeanos tienen calor.
		if int(b.stored.get("wood", 0)) < 2:
			b.stored["wood"] = 2

# ── Panel del Consejo ──────────────────────────────────────────────────────

func toggle() -> void:
	if _panel == null:
		_build_ui()
	_panel.visible = not _panel.visible
	_refresh()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.position = Vector2(-460, -260)
	_panel.custom_minimum_size = Vector2(430, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.12, 0.95)
	sb.border_color = Color(0.95, 0.66, 0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 14; sb.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	var title := Label.new()
	title.text = "Consejo de Salmar"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vb.add_child(title)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.85, 0.9, 0.9))
	_status.add_theme_font_size_override("font_size", 13)
	vb.add_child(_status)

	var sub := Label.new()
	sub.text = "¿A qué se destina la sal-de-luz?"
	sub.add_theme_color_override("font_color", Color(0.95, 0.66, 0.23))
	vb.add_child(sub)

	for pol in POLICIES:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.text = "%s\n%s" % [pol.title, pol.text]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(390, 58)
		btn.add_theme_font_size_override("font_size", 13)
		var pid: String = pol.id
		btn.pressed.connect(func(): set_policy(pid))
		vb.add_child(btn)
		_buttons[pid] = btn

	_lost_box = VBoxContainer.new()
	_lost_box.add_theme_constant_override("separation", 6)
	vb.add_child(_lost_box)

	var close := Button.new()
	close.text = "Cerrar (K)"
	close.pressed.connect(func(): _panel.visible = false)
	vb.add_child(close)
	_panel.visible = false

func _refresh() -> void:
	if _panel == null: return
	for pid in _buttons:
		_buttons[pid].set_pressed_no_signal(pid == policy)
	if _status == null: return
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	var ts = get_tree().get_first_node_in_group("tide_system")
	var lines: Array[String] = []
	if ls:
		lines.append("🗼 Faros encendidos: %d de %d · protección contra la Crecida: %d %%" % [ls.lit_count(), LighthouseSystem.TOTAL_FAROS, int(round(ls.get_protection() * 100.0))])
	if ts:
		lines.append("🌊 El mar ya subió %.2f m. El próximo invierno subirá %.2f m más." % [ts.crecida, ts.next_crecida_estimate()])
	lines.append("✨ Sal-de-luz en almacenes: %d · ⚔️ acero de sal: %d" % [_stored_total("sal_de_luz"), _stored_total("salt_steel")])
	var braziers := 0
	var bm = _bm()
	if bm:
		for b in bm.placed_buildings:
			if int(b.get_meta("brasero_days", 0)) > 0: braziers += 1
	if braziers > 0:
		lines.append("🔥 Casas con brasero: %d" % braziers)
	_status.text = "\n".join(lines)
	_refresh_lost(ls)

func _refresh_lost(ls) -> void:
	if _lost_box == null: return
	for c in _lost_box.get_children():
		c.queue_free()
	if ls == null or not ls.has_method("lost_faros_ready"): return
	var ready: Array = ls.lost_faros_ready()
	if ready.is_empty(): return
	var head := Label.new()
	head.text = "Faros perdidos en la Bruma"
	head.add_theme_color_override("font_color", Color(0.95, 0.66, 0.23))
	_lost_box.add_child(head)
	for i in ready:
		var b := Button.new()
		b.text = "🗼 Expedición al %s (50 madera, 90 piedra, combustible)" % ls.faros[i].name
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var idx: int = i
		b.pressed.connect(func():
			ls.send_lost_faro_expedition(idx)
			_refresh())
		_lost_box.add_child(b)

# ── Guardado ───────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var braziers: Array = []
	var bm = _bm()
	if bm:
		for b in bm.placed_buildings:
			var d: int = int(b.get_meta("brasero_days", 0))
			if d > 0:
				braziers.append({"x": b.position.x, "z": b.position.z, "days": d})
	return {"policy": policy, "braziers": braziers, "steel_forged": steel_forged}

func deserialize(data: Dictionary) -> void:
	policy = str(data.get("policy", "faros"))
	steel_forged = int(data.get("steel_forged", 0))
	var bm = _bm()
	if bm:
		for e in data.get("braziers", []):
			for b in bm.placed_buildings:
				if Vector2(b.position.x, b.position.z).distance_to(Vector2(float(e.x), float(e.z))) < 1.0:
					b.set_meta("brasero_days", int(e.days))
	_refresh()
