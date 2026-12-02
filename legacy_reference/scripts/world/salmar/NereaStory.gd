class_name NereaStory
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Nerea, «el futuro» (biblia de diseño, personajes)
## ═══════════════════════════════════════════════════════════════════════════
##  «Niña nacida en la cubierta durante la huida. Ve formas en la Bruma y las
##  dibuja. Sus dibujos son pistas reales de exploración: marcan ruinas,
##  naufragios y faros. Crece con la partida. Si llega a adulta, puede ser la
##  primera Farera nueva.»
##  Antes Nerea era solo un nombre en dos avisos. Ahora:
##  · Es una de los ocho del naufragio: una nena de nueve años que crece con los
##    días como cualquier chico de la aldea.
##  · Cada pocos días hace un dibujo que señala algo real: una isla que nadie vio
##    (queda descubierta y se despeja la niebla a su alrededor) o un faro apagado en
##    una isla conocida.
##  · Si llega a adulta, es la primera Farera nueva: los faros gastan un 20 % menos.
##  · Si muere, la Crónica lo dice y el final de La Luz no la nombra.
## ═══════════════════════════════════════════════════════════════════════════

static var current: NereaStory = null

const NAME := "Nerea"
const START_AGE := 9.0
const DRAW_EVERY_DAYS := 6
const FIRST_DRAWING_DAY := 3
const FARERA_FUEL_MULT := 0.8

var present: bool = false        ## hay una Nerea en esta partida
var farera: bool = false         ## ya es la primera Farera nueva
var dead: bool = false
var drawings: Array = []         ## lo que dibujó: [{day, kind, target}]
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("nerea")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day)
	var sm = get_node_or_null("/root/SaveManager")
	var loading: bool = sm != null and "_pending_load_slot" in sm and int(sm._pending_load_slot) >= 0
	if not loading:
		_choose.call_deferred()

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Qué dibuja: primero una isla que nadie vio; si no hay, un faro apagado en una isla
## conocida; si no, nada que descubrir (dibuja la aldea).
## islands: [{id, name, discovered}] · faros: [{index, name, state, island_discovered, home}]
static func pick_drawing(islands: Array, faros: Array) -> Dictionary:
	for i in islands:
		if not bool(i.get("discovered", false)):
			return {"kind": "isla", "id": int(i.get("id", -1)), "name": String(i.get("name", ""))}
	for f in faros:
		if bool(f.get("home", false)): continue
		if String(f.get("state", "")) == "ruina" and bool(f.get("island_discovered", false)):
			return {"kind": "faro", "index": int(f.get("index", -1)), "name": String(f.get("name", ""))}
	return {"kind": "aldea"}

## El texto del dibujo.
static func drawing_text(d: Dictionary) -> String:
	match String(d.get("kind", "")):
		"isla":
			return "Nerea dibujó una isla que nadie vio nunca, con palmeras torcidas y humo de cocina. Dice que la vio en la Bruma, al otro lado del agua. Los marineros la buscaron en el mapa: está ahí."
		"faro":
			return "Nerea dibujó una torre apagada con una escalera rota: «%s». Ilda reconoce la forma de las ventanas. Es uno de los faros de los Fareros, todavía en ruinas." % String(d.get("name", ""))
	return "Nerea dibujó la aldea desde la colina: las casas, el fuego y a cada uno con su nombre abajo. No le queda nada por descubrir: lo que ve en la Bruma ya está en el mapa."

static func is_due(day: int, last_day: int) -> bool:
	return day >= FIRST_DRAWING_DAY and day - last_day >= DRAW_EVERY_DAYS

## Lo que gastan los faros con la primera Farera nueva.
static func fuel_mult() -> float:
	return FARERA_FUEL_MULT if current and current.farera and not current.dead else 1.0

static func alive_now() -> bool:
	return current != null and current.present and not current.dead

# ── En la partida ───────────────────────────────────────────────────────────

func _vm():
	var svc = get_node_or_null("/root/Services")
	return svc.villager_manager if svc else null

func _nerea():
	var vm = _vm()
	if vm == null: return null
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and v.villager_name == NAME: return v
	return null

## Una de los ocho del naufragio pasa a ser Nerea (no la heredera del Legado).
func _choose() -> void:
	var tries := 0
	var vm = _vm()
	while is_inside_tree() and (vm == null or vm.villagers.size() < 8) and tries < 120:
		await get_tree().create_timer(0.25, true, false, true).timeout
		vm = _vm()
		tries += 1
	if vm == null or not is_inside_tree() or present: return
	await get_tree().create_timer(0.6, true, false, true).timeout   # que el Legado elija antes
	var heir: String = Legacy.current.heir_name if Legacy.current else ""
	var pick = null
	for v in vm.villagers:
		if is_instance_valid(v) and v.gender == "female" and v.villager_name != heir:
			pick = v; break
	if pick == null: return
	var old: String = pick.villager_name
	pick.villager_name = NAME
	pick.needs.age = START_AGE
	if pick.has_method("apply_body_scale"): pick.apply_body_scale()
	pick.job = "idle"
	if "_used_names" in vm:
		vm._used_names.erase(old)
		vm._used_names.append(NAME)
	present = true

var _last_drawing_day: int = -100

func _on_day(day: int) -> void:
	if not present or dead: return
	var v = _nerea()
	if v == null:
		dead = true
		Chronicle.write("nerea", "Nerea ya no está. Sus dibujos quedaron clavados en la pared del campamento.", [NAME])
		return
	if not farera and not v.is_child():
		_become_farera()
	if is_due(day, _last_drawing_day):
		_last_drawing_day = day
		draw_now()

## Un dibujo nuevo: elige qué señala, lo vuelve real en el mapa y lo muestra.
func draw_now() -> Dictionary:
	var islands: Array = []
	var bm := get_node_or_null("/root/Main/BoatManager")
	var by_id := {}
	if bm and bm.has_method("get_all_islands"):
		for i in bm.get_all_islands():
			islands.append({"id": i.island_id, "name": i.lord_name, "discovered": i.is_discovered})
			by_id[i.island_id] = i
	var faros: Array = []
	var ls := get_tree().get_first_node_in_group("lighthouse_system")
	if ls:
		for k in ls.faros.size():
			var f: Dictionary = ls.faros[k]
			var iid: int = int(f.get("island_id", -1))
			faros.append({"index": k, "name": f.name, "state": f.state, "home": bool(f.get("home", false)),
				"island_discovered": by_id.has(iid) and by_id[iid].is_discovered})
	var d := pick_drawing(islands, faros)
	if String(d.kind) == "isla" and by_id.has(int(d.id)):
		var isl = by_id[int(d.id)]
		isl.discover()
		var world := get_node_or_null("/root/Main/WorldGenerator")
		if world and world.has_method("reveal_at") and "world_center" in isl:
			world.reveal_at(isl.world_center.x, isl.world_center.z, 14)   # píxeles de niebla (200 en todo el mapa)
	d["day"] = int(_gm.day) if _gm else 0
	drawings.append(d)
	var text := drawing_text(d)
	Chronicle.write("dibujo", text, [NAME])
	DecisionDialog.ask(get_tree(), "Un dibujo de Nerea", text,
		[{"label": "Clavarlo en la pared del campamento", "action": func(): pass}], "Nerea, con carbón en los dedos")
	return d

func _become_farera() -> void:
	farera = true
	Chronicle.write("nerea", "Nerea ya es grande. Sube a la torre como subía Ilda: es la primera Farera nueva.", [NAME])
	DecisionDialog.ask(get_tree(), "La primera Farera nueva",
		"Nerea ya no es una nena. Lee los faros como los leía Ilda y sabe cuidar la llama: desde hoy los faros gastan un 20 % menos de combustible.",
		[{"label": "Que suba a la torre", "action": func(): pass}], StoryDirector.voice_name(get_tree()))

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"present": present, "farera": farera, "dead": dead, "drawings": drawings.duplicate(true), "last": _last_drawing_day}

func deserialize(d: Dictionary) -> void:
	present = bool(d.get("present", false))
	farera = bool(d.get("farera", false))
	dead = bool(d.get("dead", false))
	drawings = Array(d.get("drawings", []))
	_last_drawing_day = int(d.get("last", -100))
