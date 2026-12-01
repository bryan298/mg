class_name StoryDirector
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  La historia de Salmar (biblia de diseño, sección 1)
## ═══════════════════════════════════════════════════════════════════════════
##  Escenas que avanzan por HITOS, nunca por tiempo, con decisiones que cambian
##  la partida. Las del día 1 (Nerea y la torre, la primera luz) las dispara
##  LighthouseSystem.
##   Acto I  · El primer invierno: Teodric pide el acero de sal.
##   Acto II · La confesión de Ilda (20 habitantes o día 24): perdonarla o desterrarla.
##   Acto III· Morrow «Sinrostro» exige sal-de-luz cuando arden dos faros.
##   Finales · La Luz (7 faros), La Sal (acero e islas conquistadas),
##             La Marea (el mar subió 2 m: la aldea se sube a los barcos).
## ═══════════════════════════════════════════════════════════════════════════

var flags: Dictionary = {}
var _gm: Node = null

func _ready() -> void:
	add_to_group("story_director")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		if _gm.has_signal("day_changed"): _gm.day_changed.connect(_on_day)
		if _gm.has_signal("season_changed"): _gm.season_changed.connect(_on_season)

func _svc(): return get_node_or_null("/root/Services")
func _ls(): return get_tree().get_first_node_in_group("lighthouse_system")
func _council(): return get_tree().get_first_node_in_group("salt_council")
func _population() -> int:
	var svc = _svc()
	var vm = svc.villager_manager if svc else null
	return vm.villagers.size() if vm and "villagers" in vm else 0

func _ask(id: String, title: String, text: String, options: Array, speaker: String = "") -> void:
	flags[id] = true
	DecisionDialog.ask(get_tree(), title, text, options, speaker)

func _log(msg: String) -> void:
	var el = get_node_or_null("/root/EventLog")
	if el and el.has_method("log_event"):
		el.log_event(msg, "info")

# ── Acto I ─────────────────────────────────────────────────────────────────

func _on_season(new_season: int, _old: int) -> void:
	if new_season == 3 and not flags.has("acto1_invierno"):
		_ask("acto1_invierno", "El primer invierno",
			"El mar subió por primera vez. Teodric junta a los que saben pelear junto al fuego: «Si vienen los de las velas negras, un faro no detiene una flecha. Fundamos la sal con hierro y que cada miliciano tenga una espada que no se rompa.»\nIlda no levanta la vista de su bitácora: «Así empezó Valdoria.»",
			[
				{"label": "Escuchar a Ilda: la sal es para los faros", "hint": "Decreto de la sal: faros. Teodric se queda con la duda.",
				 "action": func(): _set_policy("faros", "Se eligió la luz.")},
				{"label": "Escuchar a Teodric: acero de sal", "hint": "Decreto de la sal: acero. La milicia será temible; el mar subirá más.",
				 "action": func(): _set_policy("acero", "Se eligió el acero.")},
			], "Teodric Vane, contramaestre")

func _set_policy(p: String, log_msg: String) -> void:
	var c = _council()
	if c: c.set_policy(p)
	_log(log_msg)

# ── Acto II ────────────────────────────────────────────────────────────────

func _on_day(day: int) -> void:
	if not flags.has("acto2_ilda") and (_population() >= 20 or day >= 24):
		_ask("acto2_ilda", "La confesión de Ilda",
			"Ilda pide hablar a solas. Tiene la bitácora abierta en una página vieja, con la letra temblorosa de cuando era aprendiz.\n«Yo subí al primer faro con los hombres del rey. Yo les enseñé a sacar el cristal sin que la torre se cayera. Cuarenta años cargué con eso. Ustedes merecen saberlo antes de seguir confiando en mí.»",
			[
				{"label": "Perdonarla", "hint": "Ilda sigue narrando. La aldea ve que acá se perdona: el ánimo sube.",
				 "action": func(): _forgive_ilda()},
				{"label": "Desterrarla", "hint": "Ilda se va en un bote con lo que sabe de los Fareros. La aldea queda dividida.",
				 "action": func(): _banish_ilda()},
			], "Ilda Corvo, cartógrafa")
	_check_act3()
	_check_endings()

func _forgive_ilda() -> void:
	flags["ilda"] = "perdonada"
	_change_happiness(8.0)
	_log("Ilda fue perdonada.")
	if _gm: _gm.game_notification.emit("📖 Ilda sigue con la aldea. «Esta vez la luz va primero.»", "success")

func _banish_ilda() -> void:
	flags["ilda"] = "desterrada"
	_change_happiness(-6.0)
	var ls = _ls()
	if ls: ls.sal_de_luz_reserve = 0
	_log("Ilda fue desterrada.")
	if _gm: _gm.game_notification.emit("🚣 Ilda se fue al amanecer. Desde hoy, Teodric lleva la bitácora.", "danger")

func _change_happiness(delta: float) -> void:
	var svc = _svc()
	var vm = svc.villager_manager if svc else null
	if vm == null: return
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive:
			v.needs.happiness = clampf(v.needs.happiness + delta, 0.0, 100.0)

# ── Acto III ───────────────────────────────────────────────────────────────

func _check_act3() -> void:
	var ls = _ls()
	if ls == null or flags.has("acto3_morrow") or ls.lit_count() < 2: return
	var can_pay: bool = _gm and _gm.has_resources({"sal_de_luz": 2})
	var options: Array = []
	if can_pay:
		options.append({"label": "Pagar 2 cristales de sal-de-luz", "hint": "Morrow se lleva la sal y deja en paz a la aldea por un tiempo.",
			"action": func(): _pay_morrow()})
	options.append({"label": "Negarse", "hint": "Los Saqueadores atacan esta misma noche.",
		"action": func(): _refuse_morrow()})
	options.append({"label": "Proponerle un pacto", "hint": "Que vuelva a ser almirante: la aldea le ofrece un muelle si sus barcos vigilan la Bruma.",
		"action": func(): _pact_morrow()})
	_ask("acto3_morrow", "Velas negras",
		"Un bote con una bandera hecha jirones llega a la playa. Lo manda el almirante Morrow, al que en los cayos llaman «Sinrostro». La carta dice: «Dos faros encendidos se ven desde muy lejos. La sal que los alimenta me pertenece por derecho de la flota que abandonó Valdoria. Dos cristales, o vamos por ellos.»",
		options, "Almirante Morrow, «Sinrostro»")

func _pay_morrow() -> void:
	_gm.spend_resource("sal_de_luz", 2)
	flags["morrow"] = "pagado"
	_log("Se le pagó a Morrow.")

func _refuse_morrow() -> void:
	flags["morrow"] = "enemigo"
	var svc = _svc()
	var bandits = svc.bandit_manager if svc else null
	if bandits and bandits.has_method("_spawn_wave"):
		bandits._spawn_wave()
	_log("Se rechazó a Morrow: los Saqueadores atacan.")

func _pact_morrow() -> void:
	# El pacto se acepta si la aldea es fuerte: milicia o acero de sal en reserva.
	var strong: bool = _gm and (_gm.has_resources({"salt_steel": 3}))
	var svc = _svc()
	var vm = svc.villager_manager if svc else null
	if vm:
		var militia := 0
		for v in vm.villagers:
			if is_instance_valid(v) and v.is_militia: militia += 1
		strong = strong or militia >= 4
	if strong:
		flags["morrow"] = "aliado"
		_log("Morrow aceptó el pacto.")
		_gm.game_notification.emit("🤝 Morrow acepta: «Hace mucho que nadie me ofrecía un muelle en vez de una horca.» Sus barcos vigilan la Bruma.", "success")
	else:
		_refuse_morrow()
		_gm.game_notification.emit("⚔️ Morrow se ríe del pacto: «Primero muéstrenme que pueden defenderse.» Atacan esta noche.", "danger")

# ── Finales ────────────────────────────────────────────────────────────────

func _check_endings() -> void:
	if flags.has("final"): return
	var ls = _ls()
	var tide = get_tree().get_first_node_in_group("tide_system")
	if ls and ls.lit_count() >= LighthouseSystem.TOTAL_FAROS:
		_ending("luz", "La Luz",
			"El séptimo faro se enciende y por primera vez en cuarenta años el mar retrocede un palmo. La aldea es pobre y está cansada, pero vive. Nerea sube a la torre de la Llegada con la bitácora bajo el brazo: es la primera Farera nueva.")
		return
	var council = _council()
	var conquered := 0
	var svc = _svc()
	var boats = svc.boat_manager if svc else null
	if boats and boats.has_method("get_all_islands"):
		for isl in boats.get_all_islands():
			if isl.is_conquered: conquered += 1
	if council and int(council.get("steel_forged")) >= 30 and conquered >= 2:
		_ending("sal", "La Sal",
			"Las espadas de sal brillan en tres islas y nadie en el archipiélago se atreve a desafiar a la aldea. Cada invierno el mar se come otra calle. Teodric gobierna un imperio que se achica, y lo sabe.")
		return
	if tide and tide.crecida >= 2.0 and not flags.has("oferta_marea"):
		flags["oferta_marea"] = true
		DecisionDialog.ask(get_tree(), "El mar ya no se detiene",
			"El agua subió dos metros desde la llegada. Media aldea vive con los pies mojados. Alguien propone lo impensable: atar los barcos unos con otros y vivir sobre el mar.",
			[
				{"label": "Subir a los barcos", "hint": "Final: La Marea.",
				 "action": func(): _ending("marea", "La Marea", "La aldea se vuelve una ciudad flotante. Ya no hay faros que defender ni tierra que perder: solo el mar, que por fin deja de ser un enemigo.")},
				{"label": "Resistir en tierra", "hint": "Seguir luchando contra la Crecida.", "action": func(): pass},
			], "El consejo de la aldea")

func _ending(id: String, title: String, text: String) -> void:
	flags["final"] = id
	_log("Final alcanzado: %s" % title)
	DecisionDialog.ask(get_tree(), "Final: %s" % title, text + "\n\nPodés seguir jugando.",
		[{"label": "Seguir jugando", "action": func(): pass}], "")

# ── Guardado ───────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"flags": flags}

func deserialize(data: Dictionary) -> void:
	flags = data.get("flags", {})
