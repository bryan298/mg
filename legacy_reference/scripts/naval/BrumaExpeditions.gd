class_name BrumaExpeditions
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Expediciones a la Bruma (biblia de diseño, pilar 7)
## ═══════════════════════════════════════════════════════════════════════════
##  «Las expediciones a la Bruma son relatos cortos con decisiones: un barco sale,
##  pasan días y vuelve con botín, sobrevivientes, una historia... o no vuelve.»
##
##  Desde el muelle se manda un barco libre con provisiones:
##   · corta: 2 días, 8 comidas, riesgo base 8 %, un encuentro;
##   · larga: 4 días, 16 comidas, riesgo base 15 %, dos encuentros y más botín.
##  El barco navega hasta la niebla y desaparece. Cada encuentro es una escena con
##  dos o tres decisiones (DecisionDialog) que cambian el riesgo, el botín y si
##  vuelve con gente. Al final se tira el dado contra el riesgo acumulado: vuelve
##  (con lo que juntó, y los rescatados se suman a la aldea) o no vuelve.
##  Todo queda en la Crónica.
## ═══════════════════════════════════════════════════════════════════════════

static var current: BrumaExpeditions = null

const LENGTHS: Dictionary = {
	"corta": {"days": 2, "food": 8, "risk": 0.08, "encounters": [1], "loot": {"whale_oil": 6, "iron_ore": 8}},
	"larga": {"days": 4, "food": 16, "risk": 0.15, "encounters": [1, 3], "loot": {"whale_oil": 12, "iron_ore": 15, "gold": 25}},
}
const MAX_RISK: float = 0.85

## Las escenas. fx: risk (suma), loot {recurso: cantidad}, survivors (personas
## rescatadas), lore (una nota para la Crónica).
const ENCOUNTERS: Array = [
	{"id": "naufragos", "title": "Náufragos en la niebla",
		"text": "Entre la bruma aparece un bote con tres personas medio muertas de sed. Dicen venir de una aldea que el mar se tragó.",
		"options": [
			{"label": "Subirlos a bordo", "hint": "Vuelven con la tripulación y se quedan en Salmar. Más bocas a bordo: el viaje se complica.",
				"fx": {"survivors": 3, "risk": 0.05}, "lore": "rescató a tres náufragos"},
			{"label": "Darles agua y un rumbo", "hint": "Nadie se arriesga. Nadie lo sabrá.",
				"fx": {"risk": -0.02}, "lore": "dejó a unos náufragos con agua y un rumbo"},
		]},
	{"id": "faro_muerto", "title": "Un faro apagado",
		"text": "Una torre negra asoma sobre la niebla. Adentro, el cuarto del farero está intacto, con la lámpara fría. Algo se mueve en la escalera.",
		"options": [
			{"label": "Subir a buscar", "hint": "Puede haber sal-de-luz en la linterna. Puede haber otra cosa.",
				"fx": {"risk": 0.12, "loot": {"sal_de_luz": 1}, "fragment": 1}, "lore": "subió a un faro muerto y bajó con un cristal y un manual"},
			{"label": "Anotarlo en la carta y seguir", "hint": "Sin riesgo. El lugar queda marcado.",
				"fx": {}, "lore": "anotó en la carta un faro muerto"},
		]},
	{"id": "ballena", "title": "La ballena varada",
		"text": "En un banco de arena yace una ballena enorme. Las gaviotas ya empezaron.",
		"options": [
			{"label": "Faenarla", "hint": "Aceite para los faros. Un día de trabajo en un lugar expuesto.",
				"fx": {"risk": 0.06, "loot": {"whale_oil": 18}}, "lore": "faenó una ballena varada"},
			{"label": "Dejarla", "hint": "Se sigue viaje.", "fx": {}, "lore": ""},
		]},
	{"id": "velas_negras", "title": "Velas negras",
		"text": "Un barco de los Saqueadores corta el paso. Su capitán grita que el mar es suyo y pide peaje.",
		"options": [
			{"label": "Pelear", "hint": "Si sale bien, su bodega es nuestra. Si sale mal…",
				"fx": {"risk": 0.20, "loot": {"gold": 40, "tools": 4}}, "lore": "abordó un barco de los Saqueadores"},
			{"label": "Pagar el peaje", "hint": "Pierde la mitad de lo que lleva juntado.",
				"fx": {"halve_loot": true}, "lore": "pagó peaje a los Saqueadores"},
			{"label": "Esconderse en la niebla", "hint": "La bruma esconde, pero también desorienta.",
				"fx": {"risk": 0.07}, "lore": "se escondió de los Saqueadores en la niebla"},
		]},
	{"id": "canto", "title": "El canto en la niebla",
		"text": "Una voz canta desde la bruma, una canción de faro que nadie en Salmar debería conocer. La tripulación quiere seguirla.",
		"options": [
			{"label": "Seguir la voz", "hint": "Nadie sabe qué hay al final.",
				"fx": {"risk": 0.25, "loot": {"sal_de_luz": 2}, "survivors": 1}, "lore": "siguió un canto en la niebla"},
			{"label": "Taparse los oídos y virar", "hint": "La voz se queda atrás.",
				"fx": {"risk": -0.03}, "lore": ""},
		]},
	{"id": "cayo_hierro", "title": "Un cayo con hierro",
		"text": "La marea baja descubre un cayo con vetas rojizas en las rocas.",
		"options": [
			{"label": "Picar todo lo que se pueda", "hint": "Hierro para la herrería. La marea vuelve a subir.",
				"fx": {"risk": 0.05, "loot": {"iron_ore": 25}}, "lore": "picó hierro en un cayo"},
			{"label": "Llevar una muestra", "hint": "Poco, sin riesgo.", "fx": {"loot": {"iron_ore": 6}}, "lore": ""},
		]},
]

var voyages: Array = []        ## {boat_id, boat_name, length, elapsed, risk, loot, survivors, encounters, log, point}
var _gm: Node = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	current = self
	add_to_group("bruma_expeditions")
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Una expedición recién salida.
static func new_voyage(boat_id: int, boat_name: String, length: String, encounter_ids: Array) -> Dictionary:
	var cfg: Dictionary = LENGTHS.get(length, LENGTHS["corta"])
	return {"boat_id": boat_id, "boat_name": boat_name, "length": length, "elapsed": 0,
		"risk": float(cfg.risk) * Saberes.bruma_risk_mult(), "loot": (cfg.loot as Dictionary).duplicate(), "survivors": 0,
		"encounters": encounter_ids.duplicate(), "log": [], "point": [0.0, 0.0, 0.0], "fragments": 0}

## n escenas distintas al azar (con semilla, para que se pueda probar).
static func pick_encounters(n: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ids: Array = ENCOUNTERS.map(func(e): return e.id)
	var out: Array = []
	while out.size() < mini(n, ids.size()):
		var id = ids[rng.randi() % ids.size()]
		if not id in out: out.append(id)
	return out

static func encounter(id: String) -> Dictionary:
	for e in ENCOUNTERS:
		if e.id == id: return e
	return {}

## Aplica una decisión al viaje (lo modifica y lo devuelve).
static func apply_choice(v: Dictionary, option: Dictionary) -> Dictionary:
	var fx: Dictionary = option.get("fx", {})
	v.risk = clampf(float(v.risk) + float(fx.get("risk", 0.0)), 0.0, MAX_RISK)
	if fx.get("halve_loot", false):
		for k in v.loot.keys():
			v.loot[k] = int(v.loot[k]) / 2
	var add: Dictionary = fx.get("loot", {})
	for k in add:
		v.loot[k] = int(v.loot.get(k, 0)) + int(add[k])
	v.survivors = int(v.survivors) + int(fx.get("survivors", 0))
	v.fragments = int(v.get("fragments", 0)) + int(fx.get("fragment", 0))
	var lore: String = option.get("lore", "")
	if lore != "": v.log.append(lore)
	return v

## ¿Vuelve? Con roll en [0, 1): vuelve si roll >= riesgo.
static func returns(risk: float, roll: float) -> bool:
	return roll >= risk

## El día del viaje en que toca la escena número i (corta: día 1; larga: 1 y 3).
static func encounter_days(length: String) -> Array:
	return (LENGTHS.get(length, LENGTHS["corta"]) as Dictionary).encounters

static func story(v: Dictionary) -> String:
	if v.log.is_empty(): return ""
	return ", ".join(v.log)

# ── Viajes ──────────────────────────────────────────────────────────────────

func voyage_of(boat_id: int) -> Dictionary:
	for v in voyages:
		if int(v.boat_id) == boat_id: return v
	return {}

## La llama BoatManager al zarpar.
func begin(boat: BoatInstance, length: String) -> void:
	var cfg: Dictionary = LENGTHS[length]
	var v := new_voyage(boat.boat_id, boat.boat_name, length,
		pick_encounters((cfg.encounters as Array).size(), _rng.randi()))
	v["sailing"] = true
	voyages.append(v)
	Chronicle.write("expedicion", "%s zarpó hacia la Bruma en una expedición %s, con %d comidas." % [boat.boat_name, length, int(cfg.food)])

## La llama BoatManager cuando el barco llega a la niebla: desaparece.
func enter_bruma(boat: BoatInstance) -> void:
	var v := voyage_of(boat.boat_id)
	if v.is_empty(): return
	v["sailing"] = false
	if is_instance_valid(boat.node):
		v.point = [boat.node.global_position.x, boat.node.global_position.y, boat.node.global_position.z]
		boat.node.visible = false
	if _gm:
		_gm.game_notification.emit("🌫 %s entró en la Bruma." % boat.boat_name, "info")

func _bm():
	var svc = get_node_or_null("/root/Services")
	return svc.boat_manager if svc and "boat_manager" in svc else get_node_or_null("/root/Main/BoatManager")

func _boat(boat_id: int) -> BoatInstance:
	var bman = _bm()
	if bman == null: return null
	for b in bman.boats:
		if b.boat_id == boat_id: return b
	return null

func _on_day_changed(_day: int) -> void:
	for v in voyages.duplicate():
		if v.get("sailing", false): continue
		v.elapsed = int(v.elapsed) + 1
		var days: Array = encounter_days(v.length)
		var idx: int = days.find(int(v.elapsed))
		if idx >= 0 and idx < v.encounters.size():
			_ask(v, encounter(v.encounters[idx]))
		if int(v.elapsed) >= int(LENGTHS[v.length].days):
			_finish(v)

func _ask(v: Dictionary, e: Dictionary) -> void:
	if e.is_empty(): return
	var opts: Array = []
	for o in e.options:
		var oo: Dictionary = o
		opts.append({"label": oo.label, "hint": oo.get("hint", ""), "action": func(): apply_choice(v, oo)})
	DecisionDialog.ask(get_tree(), "%s · %s" % [v.boat_name, e.title], e.text, opts, "Diario de a bordo")

func _finish(v: Dictionary) -> void:
	voyages.erase(v)
	var boat := _boat(int(v.boat_id))
	if boat == null: return
	var tale := story(v)
	if not returns(float(v.risk), _rng.randf()):
		var bman = _bm()
		if bman and bman.has_method("_sink_boat"):
			bman._sink_boat(boat)
		if _gm:
			_gm.game_notification.emit("🌫 %s no volvió de la Bruma." % v.boat_name, "danger")
		Chronicle.write("expedicion", "%s no volvió de la Bruma.%s" % [v.boat_name,
			(" Lo último que se supo: %s." % tale) if tale != "" else ""])
		return
	# Vuelve: reaparece donde entró y navega al muelle con el botín
	if is_instance_valid(boat.node):
		boat.node.visible = true
	boat.mission_reward = (v.loot as Dictionary).duplicate()
	boat.mission_type = "bruma_return"
	boat.set_meta("bruma_survivors", int(v.survivors))
	boat.set_meta("bruma_tale", tale)
	boat.set_meta("bruma_fragments", int(v.get("fragments", 0)))
	boat.state = BoatInstance.State.RETURNING
	var bman = _bm()
	if bman and boat.home_dock:
		bman._sail_to(boat, boat.home_dock.position)
	if _gm:
		_gm.game_notification.emit("⛵ ¡%s salió de la Bruma y vuelve a puerto!" % v.boat_name, "success")

## La llama BoatManager cuando el barco amarra: los rescatados bajan a tierra.
func on_returned(boat: BoatInstance) -> void:
	var n: int = int(boat.get_meta("bruma_survivors", 0))
	var tale: String = String(boat.get_meta("bruma_tale", ""))
	var frags: int = int(boat.get_meta("bruma_fragments", 0))
	boat.remove_meta("bruma_survivors")
	boat.remove_meta("bruma_tale")
	if boat.has_meta("bruma_fragments"): boat.remove_meta("bruma_fragments")
	var names: Array = []
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	if vm and n > 0 and boat.home_dock:
		for i in n:
			var pos: Vector3 = boat.home_dock.position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			var w = get_tree().get_first_node_in_group("world")
			if w: pos.y = w.get_height(pos.x, pos.z)
			var nv = vm.spawn_villager(pos)
			if nv: names.append(nv.villager_name)
	var line := "%s volvió de la Bruma" % boat.boat_name
	if tale != "": line += ": " + tale
	line += "."
	if not names.is_empty():
		line += " Bajaron a tierra %s." % Mourning._join(names)
		if _gm: _gm.game_notification.emit("🌫 Con %s llegaron %s, rescatados de la Bruma." % [boat.boat_name, Mourning._join(names)], "success")
	Chronicle.write("expedicion", line, names)
	if frags > 0 and Saberes.current:
		for i in frags:
			Saberes.current.find_fragment("Entre lo que trajo %s del faro muerto venía un manual de los Fareros." % boat.boat_name)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"voyages": voyages.duplicate(true)}

func deserialize(d: Dictionary) -> void:
	voyages = []
	for v in d.get("voyages", []):
		if v is Dictionary:
			var vv: Dictionary = v.duplicate(true)
			vv.boat_id = int(vv.get("boat_id", -1))
			vv.elapsed = int(vv.get("elapsed", 0))
			vv.survivors = int(vv.get("survivors", 0))
			voyages.append(vv)
	# Los barcos que estaban dentro de la niebla siguen invisibles
	(func():
		for v in voyages:
			if v.get("sailing", false): continue
			var b := _boat(int(v.boat_id))
			if b and is_instance_valid(b.node): b.node.visible = false).call_deferred()
