class_name Legacy
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Legado (biblia de diseño, progresión)
## ═══════════════════════════════════════════════════════════════════════════
##  «Si la aldea cae, los últimos huyen en un bote. La próxima partida empieza con
##  uno de ellos y un recuerdo (un Saber o un rasgo). Perder también avanza.»
##  Cómo se pierde (las tres, del GDD):
##  · Despoblación: queda uno solo (huye en el bote) o nadie.
##  · Ahogo: la Crecida cubre el campamento original y no hay otro hogar en seco.
##  · Pérdida de la llama: se apagó el último faro encendido y la Bruma cubre la
##    aldea tres noches seguidas.
##  Antes la única derrota era "población 0": el juego se congelaba con un aviso y
##  la partida no dejaba nada.
##  El recuerdo vive en user://legado.json, fuera de las ranuras de partida. El
##  menú lo ofrece al empezar; al usarlo queda marcado y no se repite.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Legacy = null
## Lo que el menú eligió llevar a la partida nueva ({} = nada).
static var pending: Dictionary = {}

const FILE := "user://legado.json"
## Las pruebas y las sondas usan otro archivo: nunca tocan el legado del jugador.
static var file_path: String = FILE
const DARK_NIGHTS_TO_FALL := 3
const ARM_DELAY := 20.0            ## segundos tras empezar o cargar antes de vigilar
const ADULT_AGE := 16.0

const REASON_TEXT := {
	"despoblacion": "Se quedó sin gente.",
	"ahogo": "La Crecida cubrió el campamento y no había otro hogar en seco.",
	"llama": "Se apagó el último faro y la Bruma cubrió la aldea tres noches seguidas.",
}
const TRAIT_NAMES := {1: "madrugador", 2: "noctámbulo", 3: "glotón", 4: "sociable", 5: "trabajador"}
const TRAIT_NAMES_F := {1: "madrugadora", 2: "noctámbula", 3: "glotona", 4: "sociable", 5: "trabajadora"}

var fallen: bool = false
var ever_lit: bool = false
var dark_nights: int = 0
var heir_name: String = ""          ## quién llegó a ESTA partida como heredero
var generation: int = 0             ## cuántas caídas hay detrás de esta partida
var _armed_at: float = 0.0
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("legacy")
	_gm = get_node_or_null("/root/GameManager3D")
	_armed_at = Time.get_ticks_msec() / 1000.0 + ARM_DELAY
	if _gm:
		if _gm.has_signal("population_changed"):
			_gm.population_changed.connect(func(_c): _check.call_deferred())
		if _gm.has_signal("day_changed"):
			_gm.day_changed.connect(_on_day)
	_hook_faros.call_deferred()
	if not pending.is_empty():
		_apply_pending.call_deferred()

func _exit_tree() -> void:
	if current == self:
		current = null

func _hook_faros() -> void:
	var ls := get_tree().get_first_node_in_group("lighthouse_system") if is_inside_tree() else null
	if ls and ls.has_signal("faro_lit") and not ls.faro_lit.is_connected(_on_faro_lit):
		ls.faro_lit.connect(_on_faro_lit)

func _on_faro_lit(_i: int, _fuel: String) -> void:
	ever_lit = true

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Por qué cae la aldea ("" si no cae). `s`: pop, died, camp_drowned, dry_homes,
## dark_nights.
static func fall_reason(s: Dictionary) -> String:
	var pop: int = int(s.get("pop", 0))
	if pop <= 1 and int(s.get("died", 0)) > 0:
		return "despoblacion"
	if bool(s.get("camp_drowned", false)) and int(s.get("dry_homes", 0)) == 0:
		return "ahogo"
	if int(s.get("dark_nights", 0)) >= DARK_NIGHTS_TO_FALL:
		return "llama"
	return ""

## Quién sube al bote: un adulto con la mejor salud (a igual salud, el más joven,
## que tiene más por delante). Si no hay adultos, el que haya. {} si no queda nadie.
## `alive`: [{name, gender, age, trait, health}]
static func pick_heir(alive: Array) -> Dictionary:
	var best: Dictionary = {}
	for p in alive:
		if best.is_empty():
			best = p; continue
		var pa: bool = float(p.get("age", 0)) >= ADULT_AGE
		var ba: bool = float(best.get("age", 0)) >= ADULT_AGE
		if pa != ba:
			if pa: best = p
			continue
		var ph: float = float(p.get("health", 0)); var bh: float = float(best.get("health", 0))
		if ph > bh or (is_equal_approx(ph, bh) and float(p.get("age", 0)) < float(best.get("age", 0))):
			best = p
	return best

## El recuerdo: el primer Saber que la aldea aprendió (el más viejo); si no aprendió
## ninguno, el rasgo del heredero. {} si no hay nada que llevar.
static func pick_memory(saberes_owned: Array, heir: Dictionary) -> Dictionary:
	if not saberes_owned.is_empty():
		return {"type": "saber", "id": String(saberes_owned[0])}
	var t: int = int(heir.get("trait", 0))
	if TRAIT_NAMES.has(t):
		return {"type": "rasgo", "trait": t, "gender": String(heir.get("gender", ""))}
	return {}

## "el Saber de los Fareros «Muros de marea»" o "ser madrugador".
static func memory_label(m: Dictionary) -> String:
	match String(m.get("type", "")):
		"saber": return "el Saber de los Fareros «%s»" % String(Saberes.info(String(m.get("id", ""))).get("name", m.get("id", "")))
		"rasgo":
			var names: Dictionary = TRAIT_NAMES_F if String(m.get("gender", "")) == "female" else TRAIT_NAMES
			return "su costumbre de ser %s" % String(names.get(int(m.get("trait", 0)), ""))
	return ""

## El texto del cartel de la caída.
static func epitaph(reason: String, heir: Dictionary, memory: Dictionary, day: int) -> String:
	var lines: Array[String] = []
	lines.append("Salmar cayó el día %d. %s" % [day, String(REASON_TEXT.get(reason, ""))])
	if heir.is_empty():
		lines.append("No quedó nadie para subir al bote. Las olas devolvieron el diario de la aldea a otra playa.")
	else:
		var who: String = String(heir.get("name", ""))
		lines.append("%s subió al bote de los últimos y se fue mar adentro." % who)
	var mem := memory_label(memory)
	if mem != "":
		lines.append("Se lleva %s." % mem)
	lines.append("La próxima partida empieza con %s." % ("ese recuerdo" if heir.is_empty() else String(heir.get("name", ""))))
	return "\n\n".join(lines)

## Lo que dice el menú al ofrecer el legado.
static func offer_text(rec: Dictionary) -> String:
	var heir: Dictionary = rec.get("heir", {})
	var memory: Dictionary = rec.get("memory", {})
	var where: String = SettlementTiers.with_article(int(rec.get("tier", 0)))
	var head: String
	if heir.is_empty():
		head = "Del Salmar que cayó el día %d (era %s) solo volvió un diario." % [int(rec.get("day", 1)), where]
	else:
		head = "%s huyó de Salmar el día %d, cuando era %s. Llega con el naufragio." % [String(heir.get("name", "")), int(rec.get("day", 1)), where]
	var mem := memory_label(memory)
	if mem != "":
		head += " Trae %s." % mem
	return head

# ── El archivo del legado ───────────────────────────────────────────────────

static func load_record() -> Dictionary:
	if not FileAccess.file_exists(file_path): return {}
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null: return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

static func save_record(d: Dictionary) -> void:
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d, "\t"))

## Lo que el menú puede ofrecer: el último legado que todavía no se usó.
static func available() -> Dictionary:
	var d := load_record()
	return d if not d.is_empty() and not bool(d.get("used", false)) else {}

# ── Vigilar la caída ────────────────────────────────────────────────────────

func _on_day(_d: int) -> void:
	var ls := get_tree().get_first_node_in_group("lighthouse_system") if is_inside_tree() else null
	if ls and ls.has_method("lit_count"):
		if int(ls.lit_count()) > 0:
			ever_lit = true
			dark_nights = 0
		elif ever_lit:
			dark_nights += 1
	_check()

func _state() -> Dictionary:
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var bm = svc.building_manager if svc else null
	var pop := 0
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive: pop += 1
	var camp_drowned := false
	var dry_homes := 0
	var tide := get_tree().get_first_node_in_group("tide_system")
	if tide and bm and tide.has_method("base_sea_level"):
		var sea: float = tide.base_sea_level()
		var camp: Vector3 = bm.get_camp_pos()
		camp_drowned = tide._terrain_height(camp.x, camp.z) + tide.protection_at(camp.x, camp.z) < sea
		for b in bm.placed_buildings:
			if not b.active: continue
			if int(b.data.get("provides", {}).get("housing", 0)) <= 0: continue
			if tide._terrain_height(b.position.x, b.position.z) + tide.protection_at(b.position.x, b.position.z) >= sea:
				dry_homes += 1
	return {"pop": pop, "died": int(_gm.villagers_died) if _gm else 0,
		"camp_drowned": camp_drowned, "dry_homes": dry_homes, "dark_nights": dark_nights}

func _check() -> void:
	if fallen or not is_inside_tree(): return
	if Time.get_ticks_msec() / 1000.0 < _armed_at: return
	var sm = get_node_or_null("/root/SaveManager")
	if sm and "_pending_load_slot" in sm and int(sm._pending_load_slot) >= 0: return
	var reason := fall_reason(_state())
	if reason != "":
		fall(reason)

## La caída: se elige quién sube al bote y qué recuerdo lleva, se guarda el legado y
## se muestra el cartel.
func fall(reason: String) -> void:
	if fallen: return
	fallen = true
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var alive: Array = []
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive:
				alive.append({"name": v.villager_name, "gender": v.gender, "age": v.needs.age,
					"trait": int(v.needs.villager_trait), "health": v.needs.health})
	var heir := pick_heir(alive)
	var owned: Array = Saberes.current.owned if Saberes.current else []
	var memory := pick_memory(owned, heir)
	var day: int = int(_gm.day) if _gm else 1
	var tier: int = SettlementTiers.current.tier if SettlementTiers.current else 0
	save_record({"heir": heir, "memory": memory, "reason": reason, "day": day, "tier": tier,
		"generation": generation + 1, "used": false})
	var text := epitaph(reason, heir, memory, day) + "\n\n" + Score.line(Score.current_state(get_tree()))
	if SaltCouncil.current and SaltCouncil.dominant(SaltCouncil.current.spent) != "":
		text += "\n" + SaltCouncil.ledger_line(SaltCouncil.current.spent)
	Chronicle.write("caida", text.split("\n\n")[0] + " " + (("%s huyó en el bote." % heir.name) if not heir.is_empty() else ""))
	if _gm:
		_gm.is_game_over = true
		_gm.game_speed = 0.0
		_gm.game_notification.emit("Salmar cayó.", "danger")
	Engine.time_scale = 0.0001
	DecisionDialog.ask(get_tree(), "Salmar cayó", text, [
		{"label": "Volver al menú", "action": func():
			Engine.time_scale = 1.0
			get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")},
		{"label": "Mirar la aldea", "action": func(): pass},
	], "La Crónica")

# ── La partida nueva con el heredero ────────────────────────────────────────

## Uno de los del naufragio (del mismo sexo, si hay) pasa a ser el heredero: su
## nombre, su edad (un año más) y su rasgo. El Saber se trae ya aprendido.
func _apply_pending() -> void:
	var rec: Dictionary = pending.duplicate(true)
	pending = {}
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var tries := 0
	while is_inside_tree() and (vm == null or vm.villagers.size() < 1) and tries < 120:
		await get_tree().create_timer(0.25, true, false, true).timeout
		vm = svc.villager_manager if svc else null
		tries += 1
	if vm == null or not is_inside_tree(): return
	generation = int(rec.get("generation", 1))
	var heir: Dictionary = rec.get("heir", {})
	var memory: Dictionary = rec.get("memory", {})
	var lines: Array[String] = []
	if not heir.is_empty():
		var target = null
		for v in vm.villagers:
			if is_instance_valid(v) and v.gender == String(heir.get("gender", "")):
				target = v; break
		if target == null and not vm.villagers.is_empty(): target = vm.villagers[0]
		if target:
			var old: String = target.villager_name
			target.villager_name = String(heir.get("name", old))
			target.needs.age = float(heir.get("age", target.needs.age)) + 1.0
			if int(heir.get("trait", -1)) >= 0:
				target.needs.villager_trait = int(heir.trait)
			if "_used_names" in vm:
				vm._used_names.erase(old)
				vm._used_names.append(target.villager_name)
			heir_name = target.villager_name
			lines.append("%s llegó con el naufragio. Ya había visto caer a Salmar una vez: huyó en el bote de los últimos." % heir_name)
	if String(memory.get("type", "")) == "saber" and Saberes.current:
		var id := String(memory.get("id", ""))
		if not id in Saberes.current.owned:
			Saberes.current.owned.append(id)
		lines.append("Trajo en la memoria %s." % memory_label(memory))
	elif String(memory.get("type", "")) == "rasgo" and heir_name != "":
		lines.append("Trajo %s." % memory_label(memory))
	for l in lines:
		Chronicle.write("legado", l, [heir_name] if heir_name != "" else [])
	if _gm and not lines.is_empty():
		_gm.game_notification.emit("Legado: %s" % lines[0], "info")
	# No se repite: queda marcado como usado.
	var on_disk := load_record()
	if not on_disk.is_empty():
		on_disk["used"] = true
		save_record(on_disk)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"ever_lit": ever_lit, "dark_nights": dark_nights, "heir": heir_name, "generation": generation, "fallen": fallen}

func deserialize(d: Dictionary) -> void:
	ever_lit = bool(d.get("ever_lit", false))
	dark_nights = int(d.get("dark_nights", 0))
	heir_name = String(d.get("heir", ""))
	generation = int(d.get("generation", 0))
	fallen = bool(d.get("fallen", false))
	_armed_at = Time.get_ticks_msec() / 1000.0 + ARM_DELAY
