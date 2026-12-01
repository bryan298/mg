class_name Presagios
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Presagios (biblia de diseño, rejugabilidad)
## ═══════════════════════════════════════════════════════════════════════════
##  «Modificadores de partida que el jugador elige antes de empezar: Invierno
##  eterno, Mareas vivas, Peste de la Bruma, Sin faros. Más riesgo.»
##  Se eligen en el menú, al tocar Nueva partida, y quedan guardados con la partida.
##  `active` es estático: el menú lo llena antes de cargar la escena del juego y
##  el nodo de Main solo lo guarda y lo restaura.
## ═══════════════════════════════════════════════════════════════════════════

static var active: Array = []

const CATALOG: Array = [
	{"id": "invierno_eterno", "name": "Invierno eterno", "icon": "❄",
		"text": "El frío llega en otoño y el invierno pide el doble de leña. Las casas frías enferman antes."},
	{"id": "mareas_vivas", "name": "Mareas vivas", "icon": "🌊",
		"text": "La marea sube y baja el doble: la pleamar entra más tierra adentro todos los días."},
	{"id": "peste_bruma", "name": "Peste de la Bruma", "icon": "🌫",
		"text": "La fiebre de la Bruma es tres veces más común de noche fuera de la luz."},
	{"id": "sin_faros", "name": "Sin faros", "icon": "🕯",
		"text": "Los faros alumbran, pero ya no frenan la Crecida: el mar sube igual cada invierno."},
]

const AUTUMN: int = 2
const WINTER: int = 3

func _ready() -> void:
	add_to_group("presagios")

# ── Reglas (GUT) ────────────────────────────────────────────────────────────

static func info(id: String) -> Dictionary:
	for p in CATALOG:
		if p.id == id: return p
	return {}

static func has(id: String) -> bool:
	return id in active

static func names(ids: Array) -> String:
	return ", ".join(ids.map(func(id): return String(info(id).get("name", id))))

## Mareas vivas: la amplitud de la marea.
static func tide_amp_mult() -> float: return 2.0 if has("mareas_vivas") else 1.0
## Peste de la Bruma: la fiebre de noche.
static func fever_mult() -> float: return 3.0 if has("peste_bruma") else 1.0
## Sin faros: cuánto de la protección de los faros frena la Crecida.
static func faro_protection_mult() -> float: return 0.0 if has("sin_faros") else 1.0
## Invierno eterno: el otoño se vive como invierno (leña y resfríos).
static func cold_season(season: int) -> int:
	return WINTER if has("invierno_eterno") and season == AUTUMN else season
## Invierno eterno: en invierno la leña rinde la mitad (se quema el doble).
static func winter_wood_mult(season: int) -> int:
	return 2 if has("invierno_eterno") and season == WINTER else 1

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"active": active.duplicate()}

func deserialize(d: Dictionary) -> void:
	active = Array(d.get("active", [])).map(func(x): return String(x))
