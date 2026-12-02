class_name Bonds
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Parejas y peleas (biblia de diseño, pilar 4: vínculos)
## ═══════════════════════════════════════════════════════════════════════════
##  «Forman parejas, tienen hijos… Dos que pelearon no rinden juntos.»
##  · Parejas: cada día, un soltero adulto puede juntarse con una soltera adulta
##    que no sea de su familia (más fácil si viven o trabajan juntos). Solo una
##    mujer con pareja queda embarazada: antes cualquiera, sola, tenía hijos.
##    La pareja cuenta como familia para el duelo; si muere uno, el otro queda viudo.
##  · Peleas: dos que trabajan en el mismo lugar pueden pelearse (más si andan de
##    mal ánimo). Mientras sigan trabajando juntos rinden un 15 % menos. Se les
##    pasa en dos semanas, o con la fiesta de la cosecha.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Bonds = null

const ADULT_AGE: float = 16.0
const PAIR_CHANCE: float = 0.12              ## por día y soltero
const PAIR_CHANCE_CLOSE: float = 0.30        ## si viven o trabajan juntos
const QUARREL_BASE: float = 0.008            ## por día y par de compañeros
const QUARREL_UNHAPPY: float = 0.04          ## si alguno anda con ánimo bajo 40
const RIVALRY_DAYS: int = 14
const RIVAL_FACTOR: float = 0.85

var partners: Dictionary = {}     ## nombre → nombre (en los dos sentidos)
var rivals: Dictionary = {}       ## "a|b" (ordenado) → último día de la pelea
var _gm: Node = null
var _rng := RandomNumberGenerator.new()
var _alive_names: Dictionary = {}

func _ready() -> void:
	current = self
	add_to_group("bonds")
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

static func key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

## a, b: {name, gender, age, mother, partner}
static func can_pair(a: Dictionary, b: Dictionary) -> bool:
	if a.get("gender", "") == b.get("gender", ""): return false
	if float(a.get("age", 0)) < ADULT_AGE or float(b.get("age", 0)) < ADULT_AGE: return false
	if String(a.get("partner", "")) != "" or String(b.get("partner", "")) != "": return false
	var an: String = a.get("name", ""); var bn: String = b.get("name", "")
	var am: String = a.get("mother", ""); var bm: String = b.get("mother", "")
	if am == bn or bm == an: return false                 # madre e hijo
	if am != "" and am == bm: return false                # hermanos
	return true

static func quarrel_chance(happy_a: float, happy_b: float) -> float:
	return QUARREL_UNHAPPY if minf(happy_a, happy_b) < 40.0 else QUARREL_BASE

static func is_rival(rival_map: Dictionary, a: String, b: String, today: int) -> bool:
	return int(rival_map.get(key(a, b), -1)) >= today

# ── Lo que consultan los demás sistemas ─────────────────────────────────────

static func partner_of(name: String) -> String:
	return String(current.partners.get(name, "")) if current else ""

static func has_partner(v: Node) -> bool:
	if current == null: return true          # sin el sistema, como antes
	var p := partner_of(v.villager_name)
	return p != "" and current._alive(p) != null

## WorkEfficiency: 0,85 si trabaja en el mismo lugar que alguien con quien se peleó.
static func rival_factor(v: Node) -> float:
	if current == null or current._gm == null or v.workplace_ref == null: return 1.0
	var today := int(current._gm.day)
	for w in v.workplace_ref.workers:
		if is_instance_valid(w) and w != v and is_rival(current.rivals, v.villager_name, w.villager_name, today):
			return RIVAL_FACTOR
	return 1.0

static func rivals_of(name: String) -> Array:
	if current == null or current._gm == null: return []
	var today := int(current._gm.day)
	var out: Array = []
	for k in current.rivals:
		if int(current.rivals[k]) < today: continue
		var parts: PackedStringArray = String(k).split("|")
		if parts[0] == name: out.append(parts[1])
		elif parts[1] == name: out.append(parts[0])
	return out

# ── Cada día ────────────────────────────────────────────────────────────────

func _vm():
	if not is_inside_tree(): return null
	var svc = get_node_or_null("/root/Services")
	return svc.villager_manager if svc else null

func _alive(name: String):
	var vm = _vm()
	if vm == null: return null
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and v.villager_name == name: return v
	return null

func _info(v) -> Dictionary:
	var p := partner_of(v.villager_name)
	return {"name": v.villager_name, "gender": v.gender, "age": v.needs.age,
		"mother": v.mother_name, "partner": p if _alive_names.has(p) else ""}

func _on_day_changed(_day: int) -> void:
	var vm = _vm()
	if vm == null: return
	_alive_names = {}
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive: _alive_names[v.villager_name] = true
	_form_couples(vm)
	_quarrels(vm)

func _form_couples(vm) -> void:
	var singles: Array = []
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and v.needs.age >= ADULT_AGE and _info(v).partner == "":
			singles.append(v)
	singles.shuffle()
	for a in singles:
		if a.gender != "male" or _info(a).partner != "": continue
		for b in singles:
			if b == a or _info(b).partner != "": continue
			if not can_pair(_info(a), _info(b)): continue
			var close: bool = (a.home_ref != null and a.home_ref == b.home_ref) or (a.workplace_ref != null and a.workplace_ref == b.workplace_ref)
			if _rng.randf() < (PAIR_CHANCE_CLOSE if close else PAIR_CHANCE):
				pair(a.villager_name, b.villager_name)
			break

func pair(a: String, b: String) -> void:
	partners[a] = b
	partners[b] = a
	if _gm: _gm.game_notification.emit("💑 %s y %s se juntaron." % [a, b], "success")
	Chronicle.write("pareja", "%s y %s se juntaron." % [a, b], [a, b])

func _quarrels(vm) -> void:
	if _gm == null: return
	var today := int(_gm.day)
	for k in rivals.keys():
		if int(rivals[k]) < today: rivals.erase(k)
	var seen := {}
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive or v.workplace_ref == null: continue
		var wp = v.workplace_ref
		if seen.has(wp): continue
		seen[wp] = true
		var ws: Array = wp.workers.filter(func(w): return is_instance_valid(w) and w.is_alive)
		for i in ws.size():
			for j in range(i + 1, ws.size()):
				var a = ws[i]; var b = ws[j]
				if partner_of(a.villager_name) == b.villager_name: continue
				if is_rival(rivals, a.villager_name, b.villager_name, today): continue
				if _rng.randf() < quarrel_chance(a.needs.happiness, b.needs.happiness):
					quarrel(a.villager_name, b.villager_name, String(wp.data.get("name", wp.type)))

func quarrel(a: String, b: String, place: String = "") -> void:
	var today: int = int(_gm.day) if _gm else 0
	rivals[key(a, b)] = today + RIVALRY_DAYS
	# El nombre del edificio no sirve en la frase ("en leñador"): se dice "trabajando juntos".
	if _gm: _gm.game_notification.emit("⚡ %s y %s se pelearon trabajando juntos: mientras compartan el trabajo rinden menos." % [a, b], "warning")
	Chronicle.write("pelea", "%s y %s se pelearon trabajando juntos." % [a, b], [a, b])

## La fiesta de la cosecha (EdictSystem) reconcilia a todos.
func reconcile_all() -> int:
	var n := rivals.size()
	rivals.clear()
	if n == 1: Chronicle.write("pelea", "En la fiesta se arregló una pelea.")
	elif n > 1: Chronicle.write("pelea", "En la fiesta se arreglaron %d peleas." % n)
	return n

## Mourning: queda viudo/a. El vínculo no se borra (el panel muestra "Pareja: X †");
## como la pareja ya no está viva, puede volver a juntarse con otra persona.
func on_death(_name: String) -> void:
	pass

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"partners": partners.duplicate(), "rivals": rivals.duplicate()}

func deserialize(d: Dictionary) -> void:
	partners = {}
	for k in d.get("partners", {}): partners[String(k)] = String(d.partners[k])
	rivals = {}
	for k in d.get("rivals", {}): rivals[String(k)] = int(d.rivals[k])
