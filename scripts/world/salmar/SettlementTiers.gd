class_name SettlementTiers
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Campamento → Aldea → Pueblo → Villa portuaria (biblia de diseño, progresión)
## ═══════════════════════════════════════════════════════════════════════════
##  «Campamento (8–20) → Aldea (20–60) → Pueblo (60–150) → Villa portuaria
##  (150–300). Cada salto exige un hito físico (un granero, un templo de las
##  mareas, un astillero) y desbloquea edificios y edictos.»
##  Antes todo se podía construir desde el primer día y la aldea no tenía nombre
##  de lo que era: no había metas intermedias entre el naufragio y el final.
##  El nivel nunca baja (una peste no te devuelve a campamento).
## ═══════════════════════════════════════════════════════════════════════════

static var current: SettlementTiers = null

const TIERS: Array = [
	{"id": "campamento", "name": "Campamento", "pop": 0, "milestone": "",
		"buildings": ["hut", "lumberjack", "miner_hut", "forager", "hunter_hut", "fisher_hut", "well",
			"storehouse", "granary", "farm", "saltworks", "barracks", "palisade", "palisade_gate", "road"],
		"edicts": ["raciones", "queda"], "perk": ""},
	{"id": "aldea", "name": "Aldea", "pop": 20, "milestone": "granary",
		"buildings": ["house", "smokehouse", "kitchen", "mill", "bakery", "sawmill", "charcoal_kiln",
			"watchtower", "herbalist", "latrine", "dock", "tide_temple"],
		"edicts": ["jornada", "fiesta", "leva"], "perk": ""},
	{"id": "pueblo", "name": "Pueblo", "pop": 60, "milestone": "tide_temple",
		"buildings": ["stone_house", "smelter", "blacksmith", "tannery", "dike"],
		"edicts": [], "perk": ""},
	{"id": "villa", "name": "Villa portuaria", "pop": 150, "milestone": "dock",
		"buildings": [], "edicts": [],
		"perk": "El puerto atrae gente: llegan recién venidos el doble de seguido."},
]
const MILESTONE_NAMES: Dictionary = {"granary": "un granero", "tide_temple": "un templo de las mareas", "dock": "un astillero"}

var tier: int = 0
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("settlement_tiers")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(func(_d): check())
	_hook_constructions.call_deferred()
	_refresh_hud.call_deferred()

func _exit_tree() -> void:
	if current == self:
		current = null

func _hook_constructions() -> void:
	await get_tree().create_timer(1.0).timeout
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else null
	if bm and bm.has_signal("building_placed") and not bm.building_placed.is_connected(_on_built):
		bm.building_placed.connect(_on_built)

func _on_built(_b) -> void:
	check.call_deferred()

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## El nivel más alto que se alcanza con esta población y estos edificios, sin
## bajar del que ya se tenía.
static func reachable(pop: int, built: Array, from_tier: int) -> int:
	var t := from_tier
	while t + 1 < TIERS.size():
		var nx: Dictionary = TIERS[t + 1]
		if pop < int(nx.pop): break
		if nx.milestone != "" and not nx.milestone in built: break
		t += 1
	return t

## Nivel desde el que se puede construir un tipo (0 si no está en la lista: lo
## que no se gradúa, como los caminos o lo especial, está siempre).
static func tier_of_building(type: String) -> int:
	for i in TIERS.size():
		if type in TIERS[i].buildings: return i
	return 0

static func tier_of_edict(id: String) -> int:
	for i in TIERS.size():
		if id in TIERS[i].edicts: return i
	return 0

## "Para ser Aldea: 20 habitantes (hay 8) y un granero."
static func next_goal(t: int, pop: int, built: Array) -> String:
	if t + 1 >= TIERS.size(): return "Salmar ya es una villa portuaria."
	var nx: Dictionary = TIERS[t + 1]
	var parts: Array[String] = []
	parts.append("%d habitantes (%s)" % [int(nx.pop), ("hay %d" % pop) if pop < int(nx.pop) else "listo"])
	if nx.milestone != "":
		parts.append("%s (%s)" % [MILESTONE_NAMES.get(nx.milestone, nx.milestone), "listo" if nx.milestone in built else "falta"])
	return "Para ser %s: %s." % [nx.name, " y ".join(parts)]

# ── Lo que consultan los demás ──────────────────────────────────────────────

static func can_build(type: String) -> bool:
	return current == null or tier_of_building(type) <= current.tier

static func can_sign(edict_id: String) -> bool:
	return current == null or tier_of_edict(edict_id) <= current.tier

## "una aldea", "un pueblo", "una villa portuaria".
static func with_article(i: int) -> String:
	var n := tier_name(i).to_lower()
	return ("un " if n == "pueblo" or n == "campamento" else "una ") + n

static func tier_name(i: int) -> String:
	return String(TIERS[clampi(i, 0, TIERS.size() - 1)].name)

## Villa portuaria: el doble de recién llegados (SettlementSystem).
static func arrival_mult() -> float:
	return 2.0 if current and current.tier >= 3 else 1.0

# ── Subir de nivel ──────────────────────────────────────────────────────────

func _state() -> Dictionary:
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var bm = svc.building_manager if svc else null
	var built: Array = []
	if bm:
		for b in bm.placed_buildings:
			if b.active and not b.type in built: built.append(b.type)
	return {"pop": vm.villagers.size() if vm else 0, "built": built}

func check() -> void:
	if not is_inside_tree(): return
	var st := _state()
	var nt := reachable(int(st.pop), st.built, tier)
	while tier < nt:
		tier += 1
		_announce(tier)
	_refresh_hud()

func _announce(t: int) -> void:
	var info: Dictionary = TIERS[t]
	var names: Array[String] = []
	for b in info.buildings:
		names.append(String(BuildingData3D.get_building(b).get("name", b)))
	var lines: Array[String] = []
	if not names.is_empty(): lines.append("Se puede construir: %s." % ", ".join(names))
	var ed := {"jornada": "jornada larga", "fiesta": "fiesta de la cosecha", "leva": "leva", "queda": "toque de queda", "raciones": "raciones"}
	if not (info.edicts as Array).is_empty():
		lines.append("Edictos nuevos: %s." % ", ".join((info.edicts as Array).map(func(e): return ed.get(e, e))))
	if String(info.perk) != "": lines.append(info.perk)
	var que := with_article(t)
	IslandRegions.reward("nivel", "Salmar ya es %s" % que)
	Chronicle.write("hito", "Salmar ya es %s." % que)
	if _gm: _gm.game_notification.emit("🏘 Salmar ya es %s." % que, "success")
	DecisionDialog.ask(get_tree(), "Salmar ya es %s" % que,
		"\n".join(lines), [{"label": "Seguir", "action": func(): pass}], StoryDirector.voice_name(get_tree()))

## El nivel va en un renglón chico debajo de "Salmar" (en la misma línea ensanchaba
## la barra de arriba y empujaba los botones de velocidad fuera de la pantalla).
func _refresh_hud() -> void:
	var hbox := get_node_or_null("/root/Main/HUD/TopBar/MainHBox/CenterSection/CenterHBox")
	if hbox == null: return
	var stack := hbox.get_node_or_null("NameStack") as VBoxContainer
	var lbl: Label = null
	var tier_lbl: Label = null
	if stack == null:
		lbl = hbox.get_node_or_null("VillageName") as Label
		if lbl == null: return
		stack = VBoxContainer.new()
		stack.name = "NameStack"
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", -3)
		var idx := lbl.get_index()
		hbox.remove_child(lbl)
		hbox.add_child(stack)
		hbox.move_child(stack, idx)
		stack.add_child(lbl)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl = Label.new()
		tier_lbl.name = "TierLabel"
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl.add_theme_font_size_override("font_size", 10)
		tier_lbl.add_theme_color_override("font_color", Color(0.85, 0.66, 0.32))
		var f = lbl.get_theme_font("font")
		if f: tier_lbl.add_theme_font_override("font", f)
		stack.add_child(tier_lbl)
	else:
		lbl = stack.get_node("VillageName") as Label
		tier_lbl = stack.get_node("TierLabel") as Label
	lbl.text = "Salmar"
	tier_lbl.text = tier_name(tier)
	var st := _state()
	var goal := next_goal(tier, int(st.pop), st.built)
	for c in [lbl, tier_lbl, stack]:
		c.tooltip_text = goal
		c.mouse_filter = Control.MOUSE_FILTER_PASS

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"tier": tier}

func deserialize(d: Dictionary) -> void:
	tier = int(d.get("tier", 0))
	check.call_deferred()
