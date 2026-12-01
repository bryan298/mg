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
	{"id": "comercio", "title": "Comercio",
	 "text": "Los mercantes pueden llevar sal-de-luz a las islas: cada cristal se paga como ninguna otra cosa y acerca a quien lo recibe.",
	 "voice": "Teodric: «Un cristal compra lo que cien fanegas de trigo no compran: amigos.»"},
]
const BRAZIER_DAYS: int = 30
const HOUSES_PER_CRYSTAL: int = 3
const STEEL_PER_CRYSTAL: int = 3
const INGOTS_PER_CRYSTAL: int = 2

var policy: String = "faros"

# ── Adónde fue la sal (GDD: «Los personajes reaccionan a cada uso. El final depende
#    de cuánto pusiste en cada lado.») ───────────────────────────────────────────
static var current: SaltCouncil = null
var spent: Dictionary = {"faros": 0, "acero": 0, "brasero": 0, "comercio": 0}
const USE_NAMES := {"faros": "los faros", "acero": "el acero", "brasero": "los braseros", "comercio": "el comercio"}
## Cuando un uso llega a estas cantidades, alguien lo comenta (no en cada cristal).
const REACT_AT: Array[int] = [1, 3, 6, 10, 15]
const REACTIONS := {
	"faros": [["Ilda", "Otra luz. Así se empieza a pagar lo que Valdoria debe."],
		["Nerea", "Desde la torre se ve más lejos cada noche."],
		["Ilda", "Esta vez la luz va primero. Que no se nos olvide por qué."],
		["Teodric", "Mucha luz para un pueblo que todavía duerme con frío."]],
	"acero": [["Teodric", "Espadas que no se rompen. Ahora sí podemos dormir."],
		["Ilda", "Así empezó Valdoria: acero brillante y el mar subiendo."],
		["Teodric", "Un faro no detiene una flecha. Esto sí."],
		["Ilda", "Cada espada es una noche más de Bruma. Contalas."]],
	"brasero": [["Ilda", "Nadie se muere de frío este invierno. Pero el mar no se olvida."],
		["Teodric", "Mejor un brasero que una tumba."],
		["Ilda", "El calor de hoy, a costa del mar de mañana."]],
	"comercio": [["Teodric", "Un cristal y la isla nos abre el puerto."],
		["Ilda", "Vendemos la luz a otros. Ojalá la usen mejor que Valdoria."],
		["Teodric", "Con sal se compran amigos. Con amigos, el resto."]],
}
## Lo que dice el final según adónde fue la mayor parte de la sal.
const VERDICTS := {
	"faros": "Casi toda la sal se fue en luz. Ilda dice que esta vez se hizo al revés que en Valdoria.",
	"acero": "La mayor parte de la sal se volvió acero. Teodric dice que así se sobrevive; Ilda calla.",
	"brasero": "La sal se quemó en los braseros: nadie murió de frío, y el mar siguió subiendo.",
	"comercio": "La sal se vendió: Salmar tiene amigos en todas las islas y menos luz de la que podría.",
}

## Anota un uso de la sal-de-luz (desde los faros, la herrería, los braseros o el muelle).
static func record_use(use: String, n: int = 1) -> void:
	if current: current._record(use, n)

func _record(use: String, n: int) -> void:
	if not spent.has(use) or n <= 0: return
	var before: int = int(spent[use])
	spent[use] = before + n
	if before == 0:
		Chronicle.write("sal", "Por primera vez se usó sal-de-luz para %s." % String(USE_NAMES[use]))
	for i in REACT_AT.size():
		if before < REACT_AT[i] and int(spent[use]) >= REACT_AT[i]:
			var r: Array = reaction(use, i, StoryDirector.ilda_present(get_tree()))
			if _gm and not r.is_empty():
				_gm.game_notification.emit("%s: «%s»" % [r[0], r[1]], "info")
			break

## Qué dice alguien la i-ésima vez que un uso llega a un hito.
## Sin Ilda (desterrada), sus frases no se dicen: habla otro.
static func reaction(use: String, i: int, ilda_here: bool = true) -> Array:
	var pool: Array = REACTIONS.get(use, [])
	if not ilda_here:
		pool = pool.filter(func(r): return r[0] != "Ilda")
	return pool[i % pool.size()] if not pool.is_empty() else []

## "La sal-de-luz se fue en: 4 a los faros, 2 al acero."
static func ledger_line(sp: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["faros", "acero", "brasero", "comercio"]:
		var n: int = int(sp.get(k, 0))
		if n > 0:
			var art := "a los" if k in ["faros", "brasero"] else "al"
			parts.append("%d %s %s" % [n, art, String(USE_NAMES[k]).split(" ")[1]])
	if parts.is_empty(): return "Todavía no se usó sal-de-luz."
	return "La sal-de-luz se fue en: %s." % ", ".join(parts)

## El uso con más cristales ("" si no se usó ninguno; a igual cantidad, el primero).
static func dominant(sp: Dictionary) -> String:
	var best := ""
	var most := 0
	for k in ["faros", "acero", "brasero", "comercio"]:
		if int(sp.get(k, 0)) > most:
			most = int(sp[k]); best = k
	return best

static func verdict(sp: Dictionary) -> String:
	return String(VERDICTS.get(dominant(sp), ""))
var steel_forged: int = 0   ## acero de sal forjado en toda la partida (final «La Sal»)
var _gm: Node = null
var _panel: Control = null
var _status: Label = null
var _buttons: Dictionary = {}
var _lost_box: VBoxContainer = null
var _edict_box: VBoxContainer = null
var _endings_lbl: Label = null
var _saberes_lbl: Label = null
var _scroll: ScrollContainer = null
const PANEL_TOP: float = 84.0

func _ready() -> void:
	current = self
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
				var voice: String = pol.voice
				if voice.begins_with("Ilda") and not StoryDirector.ilda_present(get_tree()): voice = ""
				_gm.game_notification.emit("Decreto de la sal: %s. %s" % [UIStyle.plain(String(pol.title)), voice], "info")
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
		var per: int = Saberes.steel_per_crystal(STEEL_PER_CRYSTAL)
		var left: int = _gm.add_resource("salt_steel", per)
		steel_forged += per - left
		record_use("acero")
		_gm.game_notification.emit("La herrería forjó %d de acero de sal." % (per - left), "success")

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
	record_use("brasero")
	var lit := 0
	for b in cold:
		if lit >= Saberes.brazier_houses(HOUSES_PER_CRYSTAL): break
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
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.position = Vector2(-460, PANEL_TOP)
	_panel.custom_minimum_size = Vector2(430, 0)
	_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(4))
	add_child(_panel)

	# Con los edictos el panel ya no entra en una pantalla de 900 px: el contenido va
	# en un scroll y el botón de cerrar queda siempre a la vista, abajo.
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)
	_scroll = ScrollContainer.new()
	UIStyle.style_scroll(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(vb)

	var title := UIStyle.title("Consejo de Salmar", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(title)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.90, 0.84, 0.68))
	_status.add_theme_font_size_override("font_size", 13)
	vb.add_child(_status)

	var sub := Label.new()
	sub.text = "¿A qué se destina la sal-de-luz?"
	sub.add_theme_color_override("font_color", Color(0.95, 0.66, 0.23))
	vb.add_child(sub)

	for pol in POLICIES:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.text = "%s\n%s" % [UIStyle.plain(String(pol.title)), pol.text]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(390, 58)
		btn.add_theme_font_size_override("font_size", 13)
		var pid: String = pol.id
		UIStyle.style_toggle(btn)
		btn.pressed.connect(func(): set_policy(pid))
		vb.add_child(btn)
		_buttons[pid] = btn

	_lost_box = VBoxContainer.new()
	_lost_box.add_theme_constant_override("separation", 6)
	vb.add_child(_lost_box)

	# Edictos (EdictSystem): se arma la primera vez que se abre el panel, porque el
	# sistema de edictos nace después del Consejo en Main.gd.
	vb.add_child(UIStyle.rule(0.5))
	_edict_box = VBoxContainer.new()
	_edict_box.add_theme_constant_override("separation", 6)
	vb.add_child(_edict_box)

	# Los tres caminos (Endings): cuánto falta para cada final.
	vb.add_child(UIStyle.rule(0.5))
	vb.add_child(_head("Los tres caminos"))
	_endings_lbl = Label.new()
	_endings_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_endings_lbl.custom_minimum_size.x = 390
	_endings_lbl.add_theme_font_size_override("font_size", 12)
	_endings_lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.68))
	vb.add_child(_endings_lbl)

	# Saberes de los Fareros encontrados (Saberes)
	vb.add_child(UIStyle.rule(0.5))
	vb.add_child(_head("Saberes de los Fareros"))
	_saberes_lbl = Label.new()
	_saberes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_saberes_lbl.custom_minimum_size.x = 390
	_saberes_lbl.add_theme_font_size_override("font_size", 12)
	_saberes_lbl.add_theme_color_override("font_color", Color(0.90, 0.84, 0.68))
	vb.add_child(_saberes_lbl)

	var close := Button.new()
	close.text = "Cerrar (K)"
	UIStyle.style_button(close)
	close.pressed.connect(func(): _panel.visible = false)
	outer.add_child(close)
	_panel.visible = false

func _refresh() -> void:
	if _panel == null: return
	_refresh_edicts()
	_refresh_saberes()
	_refresh_endings()
	_fit_height.call_deferred()
	for pid in _buttons:
		_buttons[pid].set_pressed_no_signal(pid == policy)
	if _status == null: return
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	var ts = get_tree().get_first_node_in_group("tide_system")
	var lines: Array[String] = []
	if ls:
		lines.append("Faros encendidos: %d de %d · frenan la Crecida un %d %%" % [ls.lit_count(), LighthouseSystem.TOTAL_FAROS, int(round(ls.get_protection() * 100.0))])
	if ts:
		lines.append("El mar ya subió %.2f m. El próximo invierno subirá %.2f m más." % [ts.crecida, ts.next_crecida_estimate()])
	lines.append("Sal-de-luz en los almacenes: %d · acero de sal: %d" % [_stored_total("sal_de_luz"), _stored_total("salt_steel")])
	var braziers := 0
	var bm = _bm()
	if bm:
		for b in bm.placed_buildings:
			if int(b.get_meta("brasero_days", 0)) > 0: braziers += 1
	if braziers > 0:
		lines.append("Casas con brasero: %d" % braziers)
	if not Presagios.active.is_empty():
		lines.append("Presagios: %s" % Presagios.names(Presagios.active))
	lines.append(ledger_line(spent))
	lines.append(Score.line(Score.current_state(get_tree())))
	_status.text = "\n".join(lines)
	_refresh_lost(ls)

## Alto del scroll: todo el contenido si entra; si no, lo que deja la pantalla
## entre la barra de arriba y la de construcción.
func _fit_height() -> void:
	if _scroll == null or _scroll.get_child_count() == 0: return
	var inner: Control = _scroll.get_child(0)
	var room: float = get_viewport().get_visible_rect().size.y - PANEL_TOP - 200.0
	_scroll.custom_minimum_size.y = clampf(inner.get_combined_minimum_size().y, 160.0, maxf(room, 160.0))
	_panel.reset_size()

func _head(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	var f := UIStyle.title_font()
	if f: l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.86, 0.68, 0.38))
	return l

## Los tres finales y cuánto falta (o "alcanzado").
func _refresh_endings() -> void:
	if _endings_lbl == null: return
	var fin = Endings.current
	if fin == null:
		_endings_lbl.text = ""
		return
	var p := Endings.progress(fin.state())
	var lines: Array[String] = []
	for id in Endings.ORDER:
		var mark: String = "Alcanzado." if id in fin.reached else "Van %s." % (p[id].line as String)
		lines.append("%s: %s %s" % [Endings.ending_name(id), String(Endings.INFO[id].how), mark])
	_endings_lbl.text = "\n\n".join(lines)

func _refresh_saberes() -> void:
	if _saberes_lbl == null: return
	var sab = Saberes.current
	if sab == null or sab.owned.is_empty():
		_saberes_lbl.text = "Todavía ninguno. Cada faro que se enciende por primera vez devuelve un fragmento de sus manuales; también se encuentran en la Bruma."
		return
	var lines: Array[String] = []
	for id in sab.owned:
		var s := Saberes.info(id)
		lines.append("%s (%s): %s" % [s.name, UIStyle.plain(String(Saberes.BRANCHES[s.branch])).to_lower(), s.text])
	_saberes_lbl.text = "\n".join(lines)

func _refresh_edicts() -> void:
	if _edict_box == null or EdictSystem.current == null: return
	if _edict_box.get_child_count() == 0:
		EdictSystem.current.build_ui(_edict_box)
	else:
		EdictSystem.current.refresh_ui()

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
	return {"policy": policy, "braziers": braziers, "steel_forged": steel_forged, "spent": spent.duplicate()}

func deserialize(data: Dictionary) -> void:
	policy = str(data.get("policy", "faros"))
	steel_forged = int(data.get("steel_forged", 0))
	var sp: Dictionary = data.get("spent", {})
	for k in spent:
		spent[k] = int(sp.get(k, 0))
	var bm = _bm()
	if bm:
		for e in data.get("braziers", []):
			for b in bm.placed_buildings:
				if Vector2(b.position.x, b.position.z).distance_to(Vector2(float(e.x), float(e.z))) < 1.0:
					b.set_meta("brasero_days", int(e.days))
	_refresh()
