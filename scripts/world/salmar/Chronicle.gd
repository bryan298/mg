class_name Chronicle
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  La Crónica de Salmar (biblia de diseño, pilar 4: aldeanos con alma)
## ═══════════════════════════════════════════════════════════════════════════
##  Lo que le pasó a la aldea y a cada uno, con fecha: la llegada del naufragio,
##  los nacimientos (con su madre), las muertes y sus funerales, los edictos, los
##  faros encendidos y las Crecidas. Se guarda con la partida.
##  Tecla H abre el libro; el panel del aldeano muestra sus últimas entradas.
##
##  A diferencia de EventLog (avisos sueltos, 200, se pierden al cargar), esto es
##  la historia: pocas entradas, las que importan.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Chronicle = null

const MAX_ENTRIES: int = 800
const DAYS_PER_YEAR: int = 28
const DAYS_PER_SEASON: int = 7
const SEASON_NAMES: Array[String] = ["primavera", "verano", "otoño", "invierno"]
const ICONS: Dictionary = {
	"llegada": "⛵", "nacimiento": "👶", "muerte": "✝", "funeral": "🕯",
	"memoria": "💭", "ataque": "⚔", "expedicion": "🌫", "saber": "📖", "obra": "🪵", "pareja": "💑", "pelea": "⚡", "presagio": "☄", "hito": "🏘", "edicto": "📜", "fiesta": "🎉", "faro": "🗼", "crecida": "🌊",
}

## {day, kind, who: Array, text}
var entries: Array = []
var faros_lit: Array = []          ## nombres de los faros ya anotados
var _gm: Node = null
var _panel: PanelContainer = null
var _list: VBoxContainer = null
var _filter: String = ""
var _filter_label: Label = null

func _ready() -> void:
	current = self
	add_to_group("chronicle")
	_gm = get_node_or_null("/root/GameManager3D")
	_connect_world.call_deferred()

func _exit_tree() -> void:
	if current == self:
		current = null

## Faros y Crecida avisan por señal: la Crónica escucha en vez de que ellos la llamen.
func _connect_world() -> void:
	await get_tree().create_timer(2.0).timeout
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls and ls.has_signal("faro_lit") and not ls.faro_lit.is_connected(_on_faro_lit):
		ls.faro_lit.connect(_on_faro_lit)
	var ts = get_tree().get_first_node_in_group("tide_system")
	if ts and ts.has_signal("crecida_risen") and not ts.crecida_risen.is_connected(_on_crecida):
		ts.crecida_risen.connect(_on_crecida)

## Solo la primera vez: con carbón el faro se apaga y se vuelve a encender cada día.
func _on_faro_lit(index: int, fuel: String) -> void:
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	var nm := "faro %d" % index
	if ls and "faros" in ls and index >= 0 and index < ls.faros.size():
		nm = String(ls.faros[index].get("name", nm))
	if nm in faros_lit: return
	faros_lit.append(nm)
	var con := {"sal": "sal-de-luz", "carbon": "carbón o aceite"}
	add("faro", "Se encendió por primera vez el %s, con %s." % [nm, con.get(fuel, fuel)])

func _on_crecida(added: float, total: float) -> void:
	if added > 0.01:
		add("crecida", "La Crecida: el mar subió %.2f m (en total, %.2f m)." % [added, total])
	else:
		add("crecida", "Los faros contuvieron la Crecida: el mar no subió este invierno.")

# ── Escribir ────────────────────────────────────────────────────────────────

## Atajo para los demás sistemas; sin Crónica (pruebas, escenas sueltas) no hace nada.
static func write(kind: String, text: String, who: Array = []) -> void:
	if current: current.add(kind, text, who)

func add(kind: String, text: String, who: Array = []) -> void:
	var day: int = int(_gm.day) if _gm else 1
	entries.append({"day": day, "kind": kind, "who": who.duplicate(), "text": text})
	if entries.size() > MAX_ENTRIES:
		entries = entries.slice(entries.size() - MAX_ENTRIES)
	if _panel and _panel.visible:
		_refresh()

# ── Leer (lógica pura, GUT) ─────────────────────────────────────────────────

## "Año 1 · otoño, día 3". El día 1 es el primero de la primavera del año 1.
static func date_label(day: int) -> String:
	var d: int = maxi(day, 1) - 1
	var year: int = d / DAYS_PER_YEAR + 1
	var season: int = (d % DAYS_PER_YEAR) / DAYS_PER_SEASON
	return "Año %d · %s, día %d" % [year, SEASON_NAMES[season], d % DAYS_PER_SEASON + 1]

static func entries_of(list: Array, name: String) -> Array:
	return list.filter(func(e): return name in e.get("who", []))

static func icon_of(kind: String) -> String:
	return String(ICONS.get(kind, "•"))

## Las últimas `n` entradas de una persona, la más nueva primero ("Año 1 · …: texto").
static func last_lines(list: Array, name: String, n: int) -> Array[String]:
	var mine := entries_of(list, name)
	var out: Array[String] = []
	for i in range(mine.size() - 1, maxi(mine.size() - 1 - n, -1), -1):
		var e: Dictionary = mine[i]
		out.append("%s %s — %s" % [icon_of(e.kind), date_label(int(e.day)), e.text])
	return out

# ── Libro (tecla H) ─────────────────────────────────────────────────────────

func toggle(filter_name: String = "") -> void:
	if _panel == null:
		_build_ui()
	if filter_name != "":
		_filter = filter_name
		_panel.visible = true
	else:
		_panel.visible = not _panel.visible
		if not _panel.visible: _filter = ""
	_refresh()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.position = Vector2(-310, -300)
	# Un libro de pergamino escrito en tinta (UIStyle)
	_panel.add_theme_stylebox_override("panel", UIStyle.parchment(10))
	layer.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)
	var title := Label.new()
	title.text = "Crónica de Salmar"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UIStyle.INK)
	var cinzel = load("res://assets/fonts/Cinzel.ttf")
	if cinzel: title.add_theme_font_override("font", cinzel)
	vb.add_child(title)
	_filter_label = Label.new()
	_filter_label.add_theme_font_size_override("font_size", 12)
	_filter_label.add_theme_color_override("font_color", UIStyle.INK_SOFT)
	vb.add_child(_filter_label)

	var scroll := ScrollContainer.new()
	UIStyle.style_scroll(scroll)
	scroll.custom_minimum_size = Vector2(576, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	var all := Button.new()
	UIStyle.style_button(all)
	all.text = "Toda la aldea"
	all.pressed.connect(func(): _filter = ""; _refresh())
	row.add_child(all)
	var close := Button.new()
	UIStyle.style_button(close)
	close.text = "Cerrar (H)"
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(func(): _panel.visible = false; _filter = "")
	row.add_child(close)
	_panel.visible = false

func _refresh() -> void:
	if _list == null: return
	for c in _list.get_children():
		c.queue_free()
	var shown: Array = entries if _filter == "" else entries_of(entries, _filter)
	_filter_label.text = ("Lo que pasó en la aldea, del más reciente al más viejo." if _filter == ""
		else "La historia de %s." % _filter)
	if shown.is_empty():
		var empty := Label.new()
		empty.text = "Todavía no hay nada escrito."
		empty.add_theme_color_override("font_color", UIStyle.INK_SOFT)
		_list.add_child(empty)
		return
	var last_year := -1
	var title_font = load("res://assets/fonts/Cinzel.ttf")
	for i in range(shown.size() - 1, -1, -1):
		var e: Dictionary = shown[i]
		var y: int = (maxi(int(e.day), 1) - 1) / DAYS_PER_YEAR + 1
		if y != last_year:
			last_year = y
			var yl := Label.new()
			yl.text = "Año %d" % y
			yl.add_theme_font_size_override("font_size", 15)
			yl.add_theme_color_override("font_color", UIStyle.INK_RED)
			if title_font: yl.add_theme_font_override("font", title_font)
			_list.add_child(yl)
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 560
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", UIStyle.INK)
		var d: int = maxi(int(e.day), 1) - 1
		l.text = "%s  %s, día %d — %s" % [icon_of(e.kind), SEASON_NAMES[(d % DAYS_PER_YEAR) / DAYS_PER_SEASON].capitalize(),
			d % DAYS_PER_SEASON + 1, e.text]
		_list.add_child(l)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"entries": entries.duplicate(true), "faros_lit": faros_lit.duplicate()}

func deserialize(d: Dictionary) -> void:
	faros_lit = Array(d.get("faros_lit", []))
	entries = []
	for e in d.get("entries", []):
		if e is Dictionary:
			entries.append({"day": int(e.get("day", 1)), "kind": String(e.get("kind", "")),
				"who": Array(e.get("who", [])), "text": String(e.get("text", ""))})
	if _panel and _panel.visible:
		_refresh()
