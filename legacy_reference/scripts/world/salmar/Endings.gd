class_name Endings
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Tres finales (biblia de diseño, rejugabilidad)
## ═══════════════════════════════════════════════════════════════════════════
##  «La Luz: los siete faros encendidos, el mar retrocede y la aldea es pobre pero
##  vive. La Sal: un imperio armado en islas que se achican. La Marea: la aldea se
##  sube a barcos y se vuelve una ciudad flotante.»
##  Se miden con lo que ya hay en el juego:
##  · La Luz: los siete faros encendidos a la vez.
##  · La Sal: todas las islas de las facciones sometidas.
##  · La Marea: al menos cuatro barcos y lugar en ellos para toda la gente, con la
##    aldea ya grande (veinte o más).
##  Al llegar a uno aparece su cartel: terminar ahí o seguir jugando. Cada final se
##  ofrece una sola vez y queda guardado con la partida (la tarjeta del menú lo dice).
##  Antes el juego no tenía cómo ganarse: no había meta más allá de durar.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Endings = null

const MAREA_MIN_BOATS := 4
const MAREA_MIN_POP := 20

## Cada final tiene dos voces: la de Ilda, si se la perdonó (o si nunca confesó), y la
## de Teodric, si se la desterró: él se quedó con la bitácora.
const INFO := {
	"luz": {"name": "La Luz",
		"how": "Los siete faros encendidos a la vez.",
		"ilda": "El séptimo faro se enciende y por primera vez en cuarenta años el mar retrocede un palmo. Salmar es pobre, pero vive, y la Bruma se quedó del otro lado del agua. Ilda le da la bitácora a Nerea: «Ya sabés leer los faros. Sos la primera Farera nueva.»",
		"teodric": "El séptimo faro se enciende y el mar retrocede un palmo. Teodric lo anota en la bitácora que dejó Ilda, con su letra de contramaestre: «Lo logramos sin ella.» Esa noche nadie dice su nombre, pero todos miran al horizonte por donde se fue."},
	"sal": {"name": "La Sal",
		"how": "Todas las islas sometidas, o dos islas y treinta de acero de sal forjado.",
		"ilda": "Las espadas de sal brillan en las islas y nadie en el archipiélago se atreve a desafiar a Salmar. Cada invierno el mar se come otra calle. Ilda cierra la bitácora: «Así terminó Valdoria. Yo ya lo vi una vez.»",
		"teodric": "Las espadas de sal brillan en las islas y nadie se atreve a desafiar a Salmar. Teodric gobierna un imperio que se achica, y lo sabe: «Un faro no detiene una flecha. Pero la flecha tampoco detiene al mar.»"},
	"marea": {"name": "La Marea",
		"how": "Cuatro barcos o más, con lugar para toda la gente (veinte o más).",
		"ilda": "Salmar dejó de pelearle al mar. Las casas se desarmaron para hacer cubiertas y la aldea entera se subió a los barcos. Ilda dibuja el primer mapa de una ciudad que se mueve: «Los Fareros cuidaban la costa. Nosotros vamos a cuidar el mar.»",
		"teodric": "Salmar dejó de pelearle al mar. Las casas se volvieron cubiertas y la aldea entera se subió a los barcos. Teodric vuelve a ser contramaestre de un barco, el más grande que vio nunca: una ciudad que va adonde la lleva la marea."},
}
const NARRATOR_NAME := {"ilda": "Ilda Corvo, en su bitácora", "teodric": "Teodric Vane, en la bitácora de Ilda"}
const SAL_STEEL := 30
const SAL_MIN_ISLANDS := 2

## El texto de un final según quién narra.
static func text_for(id: String, narrator: String, nerea_alive: bool = true) -> String:
	var info: Dictionary = INFO.get(id, {})
	var t := String(info.get(narrator, info.get("ilda", "")))
	if id == "luz" and narrator == "ilda" and not nerea_alive:
		# Sin Nerea no hay a quién darle la bitácora.
		t = "El séptimo faro se enciende y por primera vez en cuarenta años el mar retrocede un palmo. Salmar es pobre, pero vive. Ilda cierra la bitácora y la guarda: no queda nadie que sepa leer los faros después de ella."
	return t

const ORDER := ["luz", "sal", "marea"]

var reached: Array = []          ## finales a los que llegó esta partida (en orden)
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("endings")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(func(_d): check())

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Cuánto falta para cada final. `s`: lit, total_faros, conquered, islands, pop,
## boats, boat_capacity. → {id: {have, need, done, line}}
static func progress(s: Dictionary) -> Dictionary:
	var lit: int = int(s.get("lit", 0)); var total: int = int(s.get("total_faros", 7))
	var conq: int = int(s.get("conquered", 0)); var isl: int = int(s.get("islands", 0))
	var pop: int = int(s.get("pop", 0)); var boats: int = int(s.get("boats", 0))
	var cap: int = int(s.get("boat_capacity", 0))
	var steel: int = int(s.get("steel", 0))
	var marea_done: bool = boats >= MAREA_MIN_BOATS and pop >= MAREA_MIN_POP and cap >= pop
	return {
		"luz": {"done": lit >= total, "line": "%d de %d faros encendidos" % [lit, total]},
		"sal": {"done": (isl > 0 and conq >= isl) or (conq >= SAL_MIN_ISLANDS and steel >= SAL_STEEL),
			"line": "%d de %d islas sometidas, %d de %d de acero de sal" % [conq, isl, steel, SAL_STEEL]},
		"marea": {"done": marea_done,
			"line": "%d de %d barcos, con lugar para %d de %d personas" % [boats, MAREA_MIN_BOATS, cap, maxi(pop, MAREA_MIN_POP)]},
	}

## Los finales cumplidos que todavía no se ofrecieron.
static func newly_reached(s: Dictionary, already: Array) -> Array:
	var p := progress(s)
	var out: Array = []
	for id in ORDER:
		if bool(p[id].done) and not id in already:
			out.append(id)
	return out

static func ending_name(id: String) -> String:
	return String(INFO.get(id, {}).get("name", id))

# ── Medir la partida ────────────────────────────────────────────────────────

func state() -> Dictionary:
	var s := {"total_faros": LighthouseSystem.TOTAL_FAROS}
	var ls := get_tree().get_first_node_in_group("lighthouse_system") if is_inside_tree() else null
	s["lit"] = int(ls.lit_count()) if ls and ls.has_method("lit_count") else 0
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	var pop := 0
	if vm:
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_alive: pop += 1
	s["pop"] = pop
	var bm := get_node_or_null("/root/Main/BoatManager")
	var conq := 0; var isl := 0; var boats := 0; var cap := 0
	if bm:
		if bm.has_method("get_all_islands"):
			for i in bm.get_all_islands():
				isl += 1
				if i.is_conquered: conq += 1
		if "boats" in bm:
			for b in bm.boats:
				if b.enemy or not b.is_alive(): continue
				boats += 1
				cap += int(b.max_crew())
	s["conquered"] = conq; s["islands"] = isl; s["boats"] = boats; s["boat_capacity"] = cap
	s["steel"] = int(SaltCouncil.current.steel_forged) if SaltCouncil.current else 0
	return s

func check() -> void:
	if not is_inside_tree(): return
	if _gm and _gm.is_game_over: return
	var ids := newly_reached(state(), reached)
	if ids.is_empty(): return
	reach(String(ids[0]))       # uno por día: dos carteles juntos no se leen

## Llegar a un final: su efecto, la Crónica y el cartel (terminar o seguir).
func reach(id: String) -> void:
	if id in reached: return
	reached.append(id)
	var info: Dictionary = INFO.get(id, {})
	if id == "luz":
		# El mar retrocede: la Crecida acumulada baja a la mitad.
		var tide := get_tree().get_first_node_in_group("tide_system")
		if tide and "crecida" in tide:
			tide.crecida *= 0.5
	var who := StoryDirector.narrator_now(get_tree())
	var text := text_for(id, who, not NereaStory.current or not NereaStory.current.present or NereaStory.alive_now())
	Chronicle.write("final", "%s. %s" % [String(info.get("name", id)), text])
	if _gm: _gm.game_notification.emit("Salmar llegó a un final: %s." % String(info.get("name", id)), "success")
	var prev_scale := Engine.time_scale
	Engine.time_scale = 0.0001
	var score_line := Score.line(Score.current_state(get_tree()))
	if SaltCouncil.current and SaltCouncil.dominant(SaltCouncil.current.spent) != "":
		var v := SaltCouncil.verdict(SaltCouncil.current.spent)
		score_line = SaltCouncil.ledger_line(SaltCouncil.current.spent) + ((" " + v) if v != "" else "") + "\n\n" + score_line
	DecisionDialog.ask(get_tree(), String(info.get("name", id)), text + "\n\n" + score_line + "\n\nSalmar puede terminar acá, o seguir: los otros caminos siguen abiertos.", [
		{"label": "Terminar la partida", "action": func():
			Engine.time_scale = 1.0
			var sm = get_node_or_null("/root/SaveManager")
			if sm and sm.has_method("save_game"): sm.save_game(0)
			get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")},
		{"label": "Seguir jugando", "action": func(): Engine.time_scale = maxf(prev_scale, 1.0)},
	], String(NARRATOR_NAME.get(who, "La Crónica")))

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	# El puntaje va con la partida para que la tarjeta del menú lo muestre sin cargarla.
	var sc: int = int(Score.current_state(get_tree()).total) if is_inside_tree() else 0
	return {"reached": reached.duplicate(), "score": sc}

func deserialize(d: Dictionary) -> void:
	reached = Array(d.get("reached", [])).map(func(x): return String(x))
