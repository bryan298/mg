class_name Mourning
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Duelo, funerales y recuerdos (biblia de diseño, pilar 4)
## ═══════════════════════════════════════════════════════════════════════════
##  «Cada muerte tiene un funeral que el jugador puede presidir o no.»
##  Cuando muere alguien, el juego pregunta:
##   · Presidir el funeral: ese día (o el siguiente, si murió tarde) la aldea deja
##     el trabajo a las 16 para despedirlo. Su familia lo llora un día (−6) y la
##     aldea queda en paz (+2).
##   · Que lo despida su familia: nadie deja de trabajar, pero su familia queda de
##     duelo tres días (−10) y la aldea, triste un día (−3).
##  La familia son la madre, los hijos, los hermanos (misma madre) y los que vivían
##  con él. Antes una muerte no movía el ánimo de nadie.
##
##  «Un aldeano que vio morir a su hermano en un ataque no quiere ser miliciano.»
##  Si la muerte fue violenta (lobo, ataque), sus familiares no aceptan las armas
##  durante dos años: la alarma no los recluta.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Mourning = null

const DAY_SECONDS: float = 370.0
const FUNERAL_END_HOUR: float = 16.0
## Si muere después de esta hora, el funeral es al día siguiente.
const FUNERAL_SAME_DAY_BEFORE: float = 14.0
const FEAR_DAYS: int = 56
const VIOLENT_CAUSES: Array[String] = ["lobo", "herida en un ataque"]

var funeral_day: int = -1
var fears: Dictionary = {}          ## nombre → último día en que no acepta las armas
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("mourning")
	_gm = get_node_or_null("/root/GameManager3D")

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## people: [{name, mother, home}] (home: un id cualquiera, o null si no tiene casa).
## Los deudos de `dead`: madre, hijos, hermanos de madre y quienes vivían con él.
static func kin_of(dead: Dictionary, people: Array) -> Array[String]:
	var out: Array[String] = []
	var dn: String = dead.get("name", "")
	var dm: String = dead.get("mother", "")
	var dh = dead.get("home", null)
	for p in people:
		var n: String = p.get("name", "")
		if n == "" or n == dn or n in out: continue
		var pm: String = p.get("mother", "")
		var related: bool = (n == dm) or (pm == dn) or (dm != "" and pm == dm)
		# La pareja (Bonds)
		if n == String(dead.get("partner", "")) or String(p.get("partner", "")) == dn: related = true
		if not related and dh != null and p.get("home", null) == dh:
			related = true
		if related: out.append(n)
	return out

static func funeral_day_for(day: int, hour: float) -> int:
	return day if hour < FUNERAL_SAME_DAY_BEFORE else day + 1

## {"kin": [ánimo, días], "village": [nombre del buff, ánimo, días]}
static func grief_plan(presided: bool) -> Dictionary:
	if presided:
		return {"kin": [-6.0, 1.0], "village": ["despedida", 2.0, 1.0]}
	return {"kin": [-10.0, 3.0], "village": ["luto", -3.0, 1.0]}

## Para el panel del aldeano: {mother, children, siblings} entre los vivos.
static func family_of(name: String, mother: String, people: Array) -> Dictionary:
	var children: Array[String] = []
	var siblings: Array[String] = []
	for p in people:
		var n: String = p.get("name", "")
		if n == name: continue
		var pm: String = p.get("mother", "")
		if pm == name: children.append(n)
		elif mother != "" and pm == mother: siblings.append(n)
	return {"mother": mother, "children": children, "siblings": siblings}

static func work_end_for(base: float, fday: int, today: int) -> float:
	return minf(base, FUNERAL_END_HOUR) if fday == today else base

## "Murió Ana a los 30 años, <esto>." con las causas que escriben el C++ y el combate.
const CAUSE_PHRASES: Dictionary = {
	"lobo": "por el ataque de un lobo",
	"herida en un ataque": "por las heridas de un ataque",
	"inanición": "de hambre", "hambre": "de hambre",
	"deshidratación": "de sed", "sed": "de sed",
	"hipotermia": "de frío", "vejez": "de vejez",
}

static func cause_phrase(cause: String) -> String:
	if CAUSE_PHRASES.has(cause): return CAUSE_PHRASES[cause]
	if cause == "" or cause == "desconocida": return "sin que se sepa de qué"
	return "de " + cause

static func is_violent(cause: String) -> bool:
	return cause in VIOLENT_CAUSES or cause.contains("ataque")

static func refuses_arms(name: String, fear_map: Dictionary, today: int) -> bool:
	return int(fear_map.get(name, -1)) >= today

# ── Atajos para los demás sistemas ──────────────────────────────────────────

static func work_end_now(base: float) -> float:
	if current == null or current._gm == null: return base
	return work_end_for(base, current.funeral_day, int(current._gm.day))

static func refuses_militia(v: Node) -> bool:
	if current == null or current._gm == null: return false
	return refuses_arms(v.villager_name, current.fears, int(current._gm.day))

# ── Una muerte ──────────────────────────────────────────────────────────────

func _vm():
	if not is_inside_tree(): return null
	var svc = get_node_or_null("/root/Services")
	return svc.villager_manager if svc else null

static func _person(v: Node) -> Dictionary:
	return {"name": v.villager_name, "mother": String(v.get("mother_name") if "mother_name" in v else ""),
		"partner": Bonds.partner_of(v.villager_name),
		"home": (v.home_ref.get_instance_id() if v.home_ref != null else null)}

## La llama VillagerManager3D antes de sacar al muerto de la lista.
func on_death(v: Node, cause: String) -> void:
	if not is_instance_valid(v) or _gm == null: return
	var vm = _vm()
	var people: Array = []
	if vm:
		for w in vm.villagers:
			if is_instance_valid(w) and w != v and w.is_alive:
				people.append(_person(w))
	var kin := kin_of(_person(v), people)
	var name: String = v.villager_name
	var age: int = int(v.needs.age) if v.needs else 0
	var job_txt: String = JobRegistry.job_name(v.job, v.gender == "female") if v.job != "idle" else ""
	var who_txt: String = "%s, %s," % [name, job_txt.to_lower()] if job_txt != "" else name
	var line := "Murió %s a los %d años, %s." % [who_txt, age, cause_phrase(cause)]
	if not kin.is_empty():
		var pl := kin.size() > 1
		line += " %s %s %s." % ["La" if v.gender == "female" else "Lo", "lloran" if pl else "llora", _join(kin)]
	Chronicle.write("muerte", line, [name] + kin)

	if is_violent(cause) and not kin.is_empty():
		for k in kin:
			fears[k] = int(_gm.day) + FEAR_DAYS
		var pl2 := kin.size() > 1
		Chronicle.write("memoria", "Desde que %s morir a %s, %s no %s tomar las armas." % [
			"vieron" if pl2 else "vio", name, _join(kin), "quieren" if pl2 else "quiere"], kin)

	if Bonds.current: Bonds.current.on_death(name)
	_ask_funeral(name, line, kin, v.gender == "female")

func _ask_funeral(name: String, line: String, kin: Array[String], female: bool = false) -> void:
	var lo := "la" if female else "lo"
	var day: int = int(_gm.day)
	var fday := funeral_day_for(day, float(_gm.hour))
	var shared := funeral_day == fday
	var when := "hoy" if fday == day else "mañana"
	var preside_hint := ("Ya hay un funeral %s: se %s despide con los demás, sin perder más trabajo." % [when, lo] if shared
		else "%s la aldea deja el trabajo a las 16 para despedir%s. Su familia %s llora un día (−6) y la aldea queda en paz (+2)." % [when.capitalize(), lo, lo])
	var opts: Array = [
		{"label": "Presidir el funeral", "hint": preside_hint, "action": func(): _resolve(name, kin, true, fday)},
		{"label": "Que lo despida su familia", "hint": "Nadie deja de trabajar. Su familia queda de duelo tres días (−10) y la aldea, triste un día (−3).",
			"action": func(): _resolve(name, kin, false, fday)},
	]
	DecisionDialog.ask(get_tree(), "Murió %s" % name, line, opts)

func _resolve(name: String, kin: Array[String], presided: bool, fday: int) -> void:
	var plan := grief_plan(presided)
	var vm = _vm()
	if vm:
		for w in vm.villagers:
			if not is_instance_valid(w) or not w.is_alive: continue
			if w.villager_name in kin:
				w.needs.add_mood_buff("duelo_" + name, plan.kin[0], plan.kin[1] * DAY_SECONDS)
			else:
				w.needs.add_mood_buff(plan.village[0], plan.village[1], plan.village[2] * DAY_SECONDS)
	if presided:
		funeral_day = fday
		Chronicle.write("funeral", "La aldea despidió a %s con un funeral: ese día se dejó el trabajo a las 16." % name, [name] + kin)
	elif _gm:
		_gm.game_notification.emit("🕯 Solo su familia despidió a %s." % name, "info")

static func _join(names: Array) -> String:
	if names.size() <= 1: return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " y " + String(names[-1])

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"funeral_day": funeral_day, "fears": fears.duplicate()}

func deserialize(d: Dictionary) -> void:
	funeral_day = int(d.get("funeral_day", -1))
	fears = {}
	var f: Dictionary = d.get("fears", {})
	for k in f:
		fears[String(k)] = int(f[k])
