class_name Saberes
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Saberes de los Fareros (biblia de diseño: progreso por conocimiento)
## ═══════════════════════════════════════════════════════════════════════════
##  «Fragmentos de manuales repartidos por las ruinas. Cada faro restaurado
##  devuelve uno: es la forma de avanzar en tecnología, en lugar de un árbol de
##  puntos. Se encuentran, no se compran. Tres ramas: Piedra y mar, Luz y Sal.»
##
##  Cada vez que se encuentra un fragmento (la primera vez que se enciende cada
##  faro, o subiendo a un faro muerto en una expedición a la Bruma) se ofrecen
##  tres Saberes que la aldea todavía no tiene, de ramas distintas, y se descifra
##  uno: los otros dos quedan para otro fragmento. Una partida no los junta todos.
##
##  La biblia pide 21. Acá hay 9 (tres por rama), cada uno con un efecto real en
##  los sistemas que ya existen; el catálogo crece agregando filas a CATALOG y su
##  efecto donde corresponda.
## ═══════════════════════════════════════════════════════════════════════════

static var current: Saberes = null

const BRANCHES: Dictionary = {"piedra": "Piedra y mar", "luz": "Luz", "sal": "Sal"}

const CATALOG: Array = [
	{"id": "muros_de_marea", "branch": "piedra", "name": "Muros de marea",
		"text": "Cómo levantar escolleras de piedra seca: la Crecida sube un 15 % menos cada invierno."},
	{"id": "cimientos", "branch": "piedra", "name": "Cimientos de los Fareros",
		"text": "Andamios y cuñas como los de las torres: se construye un 15 % más rápido."},
	{"id": "redes", "branch": "piedra", "name": "Redes de los Fareros",
		"text": "Dónde se juntan los cardúmenes según la marea: los pescadores rinden un 30 % más."},
	{"id": "lampara_frugal", "branch": "luz", "name": "Lámpara frugal",
		"text": "Un tiro de aire más fino: un faro a carbón o aceite gasta la mitad por día."},
	{"id": "faroles_de_sal", "branch": "luz", "name": "Faroles de sal",
		"text": "Faroles con una pizca de sal en la mecha: la fiebre de la Bruma baja a la mitad."},
	{"id": "haz_largo", "branch": "luz", "name": "Haz largo",
		"text": "Cómo pulir las lentes de la linterna: la luz de cada faro llega un 25 % más lejos."},
	{"id": "conservas", "branch": "sal", "name": "Conservas en salmuera",
		"text": "Tarros, salmuera y cera: la comida guardada se pudre a la mitad de velocidad."},
	{"id": "temple_de_sal", "branch": "sal", "name": "Temple de sal",
		"text": "Templar el hierro en agua de mar hervida: las herramientas duran el doble."},
	{"id": "salmuera", "branch": "sal", "name": "Salmuera fina",
		"text": "Cómo escalonar las piletas de las salinas: los salineros trabajan un 50 % más rápido."},
	# ── Los doce que faltaban (el GDD pide 21: siete por rama) ──
	{"id": "diques_de_cantera", "branch": "piedra", "name": "Diques de cantera",
		"text": "Bloques encastrados en vez de piedra suelta: cada dique protege un 30 % más de costa."},
	{"id": "pilotes_de_roble", "branch": "piedra", "name": "Pilotes de roble",
		"text": "Pilotes quemados en la punta que no se pudren: levantar una casa cuesta la mitad de madera."},
	{"id": "canteros", "branch": "piedra", "name": "Canteros de los Fareros",
		"text": "Dónde golpear la veta para que la roca se abra sola: los mineros rinden un 30 % más."},
	{"id": "gradas", "branch": "piedra", "name": "Gradas de los Fareros",
		"text": "Gradas de botadura con cuñas de roble: los barcos se terminan un 30 % más rápido."},
	{"id": "espejos_de_cobre", "branch": "luz", "name": "Espejos de cobre",
		"text": "Un espejo detrás de la llama: cada faro encendido frena la Crecida un 20 % más."},
	{"id": "carbon_de_faro", "branch": "luz", "name": "Carbón de faro",
		"text": "Carbón apisonado en panes: un faro a carbón frena la Crecida tres cuartos de lo que frena uno a sal (antes, la mitad)."},
	{"id": "cartas_de_la_bruma", "branch": "luz", "name": "Cartas de la Bruma",
		"text": "Rumbos marcados por los haces de los faros: el riesgo de no volver de la Bruma baja un 30 %."},
	{"id": "fanal_de_taller", "branch": "luz", "name": "Fanal de taller",
		"text": "Faroles de taller que no ahúman: panaderos y cocineros rinden un 25 % más."},
	{"id": "braseros_largos", "branch": "sal", "name": "Braseros largos",
		"text": "Braseros de barro con tapa: un cristal de sal-de-luz calienta cinco casas en vez de tres."},
	{"id": "forja_de_sal", "branch": "sal", "name": "Forja de sal",
		"text": "Cómo doblar el acero sobre la sal: cada cristal da cuatro armas de acero de sal en vez de tres."},
	{"id": "ahumado", "branch": "sal", "name": "Ahumado con sal",
		"text": "Frotar la carne con sal antes del humo: los ahumaderos trabajan un 40 % más rápido."},
	{"id": "curtido", "branch": "sal", "name": "Curtido en salmuera",
		"text": "Pieles en salmuera antes de curtir: los curtidores trabajan un 50 % más rápido."},
]

## Bonos de trabajo por oficio (WorkEfficiency los multiplica).
const WORK_BONUS: Dictionary = {"cimientos": ["builder", 1.15], "redes": ["fisher", 1.3], "salmuera": ["salter", 1.5],
	"canteros": ["miner", 1.3], "fanal_de_taller": [["baker", "cook"], 1.25], "ahumado": ["smoker", 1.4], "curtido": ["tanner", 1.5]}

var owned: Array = []
var _gm: Node = null

func _ready() -> void:
	current = self
	add_to_group("saberes")
	_gm = get_node_or_null("/root/GameManager3D")
	_connect_faros.call_deferred()

func _exit_tree() -> void:
	if current == self:
		current = null

func _connect_faros() -> void:
	await get_tree().create_timer(2.0).timeout
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls and ls.has_signal("faro_lit") and not ls.faro_lit.is_connected(_on_faro_lit):
		ls.faro_lit.connect(_on_faro_lit)

var _faros_rewarded: Array = []

func _on_faro_lit(index: int, _fuel: String) -> void:
	if index in _faros_rewarded: return
	_faros_rewarded.append(index)
	find_fragment("En el cuarto del farero, detrás de la lámpara, había un manual envuelto en hule.")

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

static func info(id: String) -> Dictionary:
	for s in CATALOG:
		if s.id == id: return s
	return {}

## Hasta n Saberes que no se tienen, de ramas distintas mientras se pueda.
static func offer(have: Array, n: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = CATALOG.filter(func(s): return not s.id in have)
	# Mezclar con la semilla
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = pool[i]; pool[i] = pool[j]; pool[j] = tmp
	var out: Array = []
	var used_branches: Array = []
	for s in pool:
		if out.size() >= n: break
		if s.branch in used_branches: continue
		out.append(s.id)
		used_branches.append(s.branch)
	for s in pool:
		if out.size() >= n: break
		if not s.id in out: out.append(s.id)
	return out

# ── Lo que consultan los demás sistemas ─────────────────────────────────────

static func has(id: String) -> bool:
	return current != null and id in current.owned

static func work_bonus(skill: String) -> float:
	if current == null: return 1.0
	var m := 1.0
	for id in WORK_BONUS:
		var who = WORK_BONUS[id][0]
		if id in current.owned and (skill in who if who is Array else who == skill):
			m *= float(WORK_BONUS[id][1])
	return m

static func crecida_mult() -> float: return 0.85 if has("muros_de_marea") else 1.0
static func fuel_mult() -> float: return 0.5 if has("lampara_frugal") else 1.0
static func fever_mult() -> float: return 0.5 if has("faroles_de_sal") else 1.0
static func light_mult() -> float: return 1.25 if has("haz_largo") else 1.0
static func spoil_mult() -> float: return 0.5 if has("conservas") else 1.0
static func tool_wear_mult() -> float: return 0.5 if has("temple_de_sal") else 1.0
static func dike_mult() -> float: return 1.3 if has("diques_de_cantera") else 1.0
static func stilt_cost_mult() -> float: return 0.5 if has("pilotes_de_roble") else 1.0
static func shipyard_time_mult() -> float: return 0.7 if has("gradas") else 1.0
static func faro_protection_mult() -> float: return 1.2 if has("espejos_de_cobre") else 1.0
static func charcoal_faro_protection() -> float: return 0.75 if has("carbon_de_faro") else 0.5
static func bruma_risk_mult() -> float: return 0.7 if has("cartas_de_la_bruma") else 1.0
static func brazier_houses(base: int) -> int: return 5 if has("braseros_largos") else base
static func steel_per_crystal(base: int) -> int: return base + 1 if has("forja_de_sal") else base

# ── Encontrar y descifrar ───────────────────────────────────────────────────

## Se encontró un fragmento: se ofrecen tres Saberes y se descifra uno.
func find_fragment(context: String) -> void:
	var options := offer(owned, 3, randi())
	if options.is_empty():
		if _gm: _gm.game_notification.emit("📖 Otro fragmento de los Fareros, pero ya sabemos todo lo que dice.", "info")
		return
	var opts: Array = []
	for id in options:
		var s := info(id)
		var sid: String = id
		opts.append({"label": "%s — %s" % [BRANCHES[s.branch], s.name], "hint": s.text, "action": func(): learn(sid)})
	DecisionDialog.ask(get_tree(), "Un fragmento de los Fareros",
		context + " Las hojas están gastadas: solo se puede descifrar una parte.", opts, StoryDirector.voice_name(get_tree()))

func learn(id: String) -> void:
	if id in owned or info(id).is_empty(): return
	owned.append(id)
	var s := info(id)
	if _gm: _gm.game_notification.emit("📖 Saber de los Fareros: %s. %s" % [s.name, s.text], "success")
	Chronicle.write("saber", "Se descifró un Saber de los Fareros: %s." % s.name)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"owned": owned.duplicate(), "faros": _faros_rewarded.duplicate()}

func deserialize(d: Dictionary) -> void:
	owned = Array(d.get("owned", [])).map(func(x): return String(x))
	_faros_rewarded = Array(d.get("faros", [])).map(func(x): return int(x))
