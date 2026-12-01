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
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# Una hoja de pergamino (es la primera página de la Crónica) con tres placas de
	# madera, una por caja. Antes era un panel azul marino con botones planos.
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.parchment(14))
	panel.custom_minimum_size = Vector2(800, 0)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var title := UIStyle.title("El naufragio", 30)
	title.add_theme_color_override("font_color", UIStyle.INK)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	vb.add_child(title)

	var intro := Label.new()
	intro.text = "Noche de tormenta. El barco del Éxodo golpea el arrecife de Salmar y se parte. Ocho personas llegan a la playa y suben hasta el primer claro con lo poco que el mar devolvió. Solo hay tiempo de rescatar una caja más antes de que se lleve el resto."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_color_override("font_color", UIStyle.INK)
	intro.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	intro.add_theme_font_size_override("font_size", 15)
	intro.custom_minimum_size = Vector2(720, 0)
	vb.add_child(intro)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	for c in CHOICES:
		row.add_child(_crate_card(c))

	var hint := Label.new()
	hint.text = "Esta decisión no se puede deshacer."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UIStyle.INK_RED)
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	hint.add_theme_font_size_override("font_size", 12)
	vb.add_child(hint)

## Lo que trae cada caja, para la placa: [[recurso, texto]].
static func crate_items(c: Dictionary) -> Array:
	var items: Array = []
	for p in c.get("piles", []):
		items.append([String(p[1]), str(int(p[2]))])
	var seeds: Dictionary = c.get("seeds", {})
	if not seeds.is_empty():
		var wheat: int = int(seeds.get("wheat", 0))
		var veg := 0
		for k in seeds:
			if k != "wheat": veg += int(seeds[k])
		if wheat > 0: items.append(["wheat_grain", "%d de trigo" % wheat])
		if veg > 0: items.append(["vegetable", "%d de huerta" % veg])
	return items

## Una placa de madera por caja: título en Cinzel, qué se salva y lo que trae con
## los íconos pintados.
func _crate_card(c: Dictionary) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(248, 176)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_button(card)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14; box.offset_right = -14; box.offset_top = 12; box.offset_bottom = -12
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var t := UIStyle.title(UIStyle.plain(String(c.title)), 18)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(t)
	var txt := Label.new()
	txt.text = String(c.text)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.add_theme_font_size_override("font_size", 13)
	txt.add_theme_color_override("font_color", Color(0.92, 0.85, 0.68))
	txt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(txt)
	var items := crate_items(c)
	var amounts := UIStyle.amount_row(items, 20, 12)
	amounts.add_theme_constant_override("separation", 8)
	box.add_child(amounts)
	for n in [t, txt, amounts]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cid: String = c.id
	card.pressed.connect(func(): _apply(cid))
	return card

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
	_write_arrival(choice_id)
	crate_chosen.emit(choice_id)
	queue_free()

## Primera página de la Crónica: quiénes llegaron y qué caja se salvó.
func _write_arrival(choice_id: String) -> void:
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var names: Array = []
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v): names.append(v.villager_name)
	var caja := choice_id
	for c in CHOICES:
		if c.id == choice_id: caja = String(c.title).substr(String(c.title).find(" ") + 1).to_lower()
	var gente := "%d personas: %s" % [names.size(), Mourning._join(names)] if not names.is_empty() else "los supervivientes"
	Chronicle.write("llegada", "El barco del Éxodo se partió en el arrecife de Salmar. Llegaron a la playa %s. Se salvó la caja de %s." % [
		gente, caja], names)
	if not Presagios.active.is_empty():
		Chronicle.write("presagio", "Malos presagios para Salmar: %s." % Presagios.names(Presagios.active))
