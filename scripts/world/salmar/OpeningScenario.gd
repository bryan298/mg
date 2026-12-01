class_name OpeningScenario
extends CanvasLayer
## ═══════════════════════════════════════════════════════════════════════════
##  El naufragio (Salmar, minuto 0): la primera decisión con consecuencias.
## ═══════════════════════════════════════════════════════════════════════════
##  El barco del Éxodo golpea el arrecife y solo se puede salvar una de tres
##  cajas. El juego queda en pausa hasta elegir. Sin pantalla (tests, sondas)
##  se elige sola la de herramientas.
## ═══════════════════════════════════════════════════════════════════════════

signal crate_chosen(choice: String)

const CHOICES: Array[Dictionary] = [
	{
		"id": "herramientas", "title": "🧰 Herramientas",
		"text": "Hachas, sierras y clavos del carpintero del barco. Se construye más rápido desde el primer día.",
		"piles": [["🪵", "wood", 60], ["🪨", "stone", 40], ["🛠️", "tools", 12], ["⛓️", "iron_ingot", 10]],
	},
	{
		"id": "comida", "title": "🍖 Comida",
		"text": "La despensa del capitán: carne ahumada y pan para pasar el primer invierno sin pasar hambre.",
		"piles": [["🍖", "smoked_meat", 45], ["🍞", "bread", 40]],
	},
	{
		"id": "semillas", "title": "🌱 Semillas",
		"text": "Los sacos de semillas de Valdoria. Las granjas rinden desde la primera primavera.",
		"seeds": {"wheat": 20, "carrot": 16, "cabbage": 12, "pumpkin": 10},
	},
]

var chosen: String = ""
var _camp: Vector3 = Vector3.ZERO
var _gm: Node = null
var _prev_speed: float = 1.0

func start(camp_pos: Vector3) -> void:
	_camp = camp_pos
	_gm = get_node_or_null("/root/GameManager3D")
	if DisplayServer.get_name() == "headless":
		_apply("herramientas")
		return
	layer = 50
	if _gm:
		_prev_speed = maxf(float(_gm.game_speed), 1.0)
		_gm.game_speed = 0.0
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.08, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.12, 0.96)
	sb.border_color = Color(0.95, 0.66, 0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 28; sb.content_margin_right = 28
	sb.content_margin_top = 22; sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "El naufragio"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48))
	vb.add_child(title)

	var intro := Label.new()
	intro.text = "Noche de tormenta. El barco del Éxodo golpea el arrecife de Salmar y se parte. Ocho personas llegan a la playa. Solo hay tiempo de salvar una caja más antes de que el mar se lleve el resto."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_color_override("font_color", Color(0.85, 0.9, 0.9))
	intro.custom_minimum_size = Vector2(700, 0)
	vb.add_child(intro)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	for c in CHOICES:
		var card := Button.new()
		card.custom_minimum_size = Vector2(228, 150)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.text = "%s\n\n%s" % [c.title, c.text]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.add_theme_font_size_override("font_size", 14)
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color(0.09, 0.15, 0.19)
		cs.border_color = Color(0.30, 0.45, 0.50)
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(6)
		cs.content_margin_left = 12; cs.content_margin_right = 12
		cs.content_margin_top = 10; cs.content_margin_bottom = 10
		card.add_theme_stylebox_override("normal", cs)
		var ch := cs.duplicate()
		ch.border_color = Color(0.95, 0.66, 0.23)
		ch.bg_color = Color(0.12, 0.19, 0.23)
		card.add_theme_stylebox_override("hover", ch)
		card.add_theme_stylebox_override("focus", ch)
		var cid: String = c.id
		card.pressed.connect(func(): _apply(cid))
		row.add_child(card)

	var hint := Label.new()
	hint.text = "Esta decisión no se puede deshacer."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.6, 0.68, 0.7))
	hint.add_theme_font_size_override("font_size", 12)
	vb.add_child(hint)

func _apply(choice_id: String) -> void:
	if chosen != "": return
	chosen = choice_id
	var main := get_tree().current_scene
	for c in CHOICES:
		if c.id != choice_id: continue
		var k := 0
		for p in c.get("piles", []):
			var ang := TAU * (0.15 + 0.11 * k)
			var pos := _camp + Vector3(cos(ang) * 7.5, 0.0, sin(ang) * 7.5)
			if main and main.has_method("create_pile"):
				main.create_pile(p[0], p[1], p[2], pos)
			k += 1
		var seeds: Dictionary = c.get("seeds", {})
		if not seeds.is_empty():
			var svc = get_node_or_null("/root/Services")
			var fm = svc.farm_manager if svc else null
			if fm and "seeds" in fm:
				for crop in seeds:
					fm.seeds[crop] = int(fm.seeds.get(crop, 0)) + int(seeds[crop])
		if _gm:
			_gm.game_speed = _prev_speed
			_gm.game_notification.emit("📦 Rescataron la caja de %s." % c.title, "success")
			if _gm.has_method("recalc_resources"):
				_gm.recalc_resources()
	var el = get_node_or_null("/root/EventLog")
	if el and el.has_method("log_event"):
		el.log_event("Naufragio en Salmar: se salvó la caja de %s." % choice_id, "info")
	crate_chosen.emit(choice_id)
	queue_free()
