class_name IslandState
extends RefCounted
## Estado runtime de una isla AI (una facción de Salmar).
## Inicializada desde IslandGenerator.ISLAND_PRESETS. La IA que la mueve día a día
## vive en IslandAI (lógica pura); acá solo están los datos.

# ── Identidad (desde IslandGenerator) ───────────────────────────────────────
var island_id: int = -1
var lord_name: String = ""         ## "Lord Aldric", "Lady Isolde", etc.
var biome: String = "temperate"    ## "forest" | "arid" | "highland" | "swamp"

## Parámetros de personalidad (0.0–1.0) — usados por la IA en la Fase 10.
var aggression: float = 0.5
var economy_skill: float = 0.5
var expansion: float = 0.5

# ── Descubrimiento ────────────────────────────────────────────────────────────
## El jugador solo ve las islas que ha visitado (o explorado con barco).
var is_discovered: bool = false
## Posición mundo del centro de la isla (calculada por BoatManager al init).
var world_center: Vector3 = Vector3.ZERO

# ── Relaciones con el jugador (−1.0 hostil ↔ +1.0 aliado) ───────────────────
var relation: float = 0.0   ## Neutro al inicio

# ── Defensa ──────────────────────────────────────────────────────────────────
var defense_hp: int = 500
var max_defense_hp: int = 500
var garrison_size: int = 20     ## Soldados de defensa (afecta daño de contraataque)

# ── IA (IslandAI.daily_tick) ─────────────────────────────────────────────────
## Riqueza acumulada por su economía: con ella construye barcos de guerra.
var wealth: float = 0.0
## Barcos de guerra propios: defienden la isla en combate y salen de incursión.
var fleet: int = 0
## Daño acumulado sobre el barco de la flota que está peleando (se hunde a FLEET_SHIP_HP).
var fleet_damage: int = 0
## "comercio" | "recelo" | "hostil" | "incursion" | "sometida" — lo que muestra el muelle.
var intent: String = "recelo"
## Avisó la incursión hoy: mañana zarpa.
var raid_prepared: bool = false
var raid_cooldown: int = 0
var tribute_demand_cooldown: int = 0
## El jugador restauró el faro de esta isla (una vez: +relación permanente).
var faro_bonus_applied: bool = false
## Sometida: lealtad 0..1. Baja cada día; una patrulla o un presente la restauran.
## Decide cuánto tributo paga y, en cero, se rebela.
var loyalty: float = 1.0
var unrest_warned: bool = false

# ── Conquista ─────────────────────────────────────────────────────────────────
var is_conquered: bool = false
## Recursos que la isla paga al jugador cada día al estar conquistada.
var tribute: Dictionary = {}

# ── Economía de comercio ──────────────────────────────────────────────────────
## Recursos que esta isla produce con ventaja (multiplicador de ganancia al recibir).
## Recursos que demanda (el jugador gana más al exportarlos aquí).
## Definidos por bioma — ver TRADE_PROFILES.
var trade_profile: Dictionary = {}

## Historial de rutas comerciales (para penalización dinámica de precios).
## { "wood": 3, "stone": 1 } = enviaste wood 3 veces, stone 1 vez
var trade_history: Dictionary = {}

# ── Perfiles de comercio por bioma ───────────────────────────────────────────
## "produces": recursos que da bien (el jugador recibe más al obtenerlos de aquí)
## "demands": recursos que el jugador puede vender con mejor precio
const TRADE_PROFILES: Dictionary = {
	"forest":    {
		"produces": {"wood": 1.0, "hide": 0.8},
		"demands":  {"stone": 1.5, "iron_ore": 1.4},
	},
	"arid":      {
		"produces": {"gold_ore": 1.5, "stone": 1.2},
		"demands":  {"food": 1.6, "wood": 1.3},
	},
	"highland":  {
		"produces": {"iron_ore": 1.4, "stone": 1.0},
		"demands":  {"bread": 1.5, "leather": 1.3},
	},
	"swamp":     {
		"produces": {"leather": 1.2, "tools": 1.3},
		"demands":  {"planks": 1.6, "smoked_meat": 1.4},
	},
	"temperate": {
		"produces": {},
		"demands":  {},
	},
}

## Tributo diario según bioma (al conquistar la isla).
const TRIBUTE_BY_BIOME: Dictionary = {
	"forest":    {"wood": 20},
	"arid":      {"gold_ore": 10},
	"highland":  {"iron_ore": 15},
	"swamp":     {"leather": 12, "tools": 5},
	"temperate": {"food": 10},
}

# ── Señales ───────────────────────────────────────────────────────────────────
signal relation_changed(island_id: int, new_relation: float)
signal island_conquered(island_id: int)
signal island_attacked(island_id: int, damage: int)
signal island_discovered(island_id: int)

# ── Inicialización ────────────────────────────────────────────────────────────

## Crear desde un preset del IslandGenerator.
static func from_preset(preset: Dictionary, grid_size: int) -> IslandState:
	var s := IslandState.new()
	s.island_id    = preset.get("id", -1)
	s.lord_name    = preset.get("lord", "")
	s.biome        = preset.get("biome", "temperate")
	s.aggression   = preset.get("aggression", 0.5)
	s.economy_skill = preset.get("economy", 0.5)
	s.expansion    = preset.get("expansion", 0.5)

	# Convertir posición normalizada → coordenadas mundo
	var center_norm: Vector2 = preset.get("center", Vector2(0.5, 0.5))
	s.world_center = Vector3(
		center_norm.x * float(grid_size),
		0.0,
		center_norm.y * float(grid_size)
	)

	# Perfil de comercio según bioma
	s.trade_profile = TRADE_PROFILES.get(s.biome, {}).duplicate(true)

	# Tributo al conquistar
	s.tribute = TRIBUTE_BY_BIOME.get(s.biome, {}).duplicate(true)

	# Defensa escalada por aggression (islas más agresivas se defienden mejor)
	s.max_defense_hp = int(lerp(300.0, 800.0, s.aggression))
	s.defense_hp     = s.max_defense_hp
	s.garrison_size  = int(lerp(10.0, 30.0, s.aggression))

	# Las islas agresivas empiezan hostiles
	s.relation = lerpf(-0.5, 0.3, 1.0 - s.aggression)

	return s

# ── Modificadores de relación ─────────────────────────────────────────────────

## Cambiar la relación (clampado −1..1). Emite señal.
func modify_relation(delta_rel: float) -> void:
	relation = clampf(relation + delta_rel, -1.0, 1.0)
	relation_changed.emit(island_id, relation)

## Aplicar daño de combate naval. Emite señal y verifica conquista.
func apply_combat_damage(damage: int) -> void:
	defense_hp = maxi(defense_hp - damage, 0)
	island_attacked.emit(island_id, damage)
	# La relación empeora al ser atacada
	modify_relation(-0.1)
	if defense_hp <= 0 and not is_conquered:
		_on_conquered()

func _on_conquered() -> void:
	is_conquered = true
	relation = -1.0
	fleet = 0
	raid_prepared = false
	intent = "sometida"
	loyalty = 0.8          # recién conquistada: leal, pero no del todo
	unrest_warned = false
	island_conquered.emit(island_id)

## El jugador llega por primera vez a esta isla.
func discover() -> void:
	if is_discovered:
		return
	is_discovered = true
	island_discovered.emit(island_id)

# ── Economía ──────────────────────────────────────────────────────────────────

## Calcula el multiplicador de precio para un recurso al venderlo aquí.
## >1.0 = ganancia extra. Penaliza repetición.
func get_demand_multiplier(res_type: String) -> float:
	var base: float = trade_profile.get("demands", {}).get(res_type, 1.0)
	# Penalización por saturación: −10% por cada envío previo, mín 0.5×
	var times_sent: int = trade_history.get(res_type, 0)
	var penalty: float = minf(float(times_sent) * 0.1, 0.5)
	return maxf(base - penalty, 0.5)

## Registrar que el jugador envió este recurso (para penalización dinámica).
func record_trade(res_type: String) -> void:
	trade_history[res_type] = trade_history.get(res_type, 0) + 1

## El mercado se recupera: cada llamada descuenta un envío de saturación por recurso.
## Antes la penalización solo subía y vender a una isla dejaba de convenir para siempre.
func recover_demand() -> void:
	for k in trade_history.keys():
		trade_history[k] = maxi(int(trade_history[k]) - 1, 0)
		if trade_history[k] == 0:
			trade_history.erase(k)

# ── Serialización ─────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {
		"island_id":      island_id,
		"lord_name":      lord_name,
		"biome":          biome,
		"aggression":     aggression,
		"economy_skill":  economy_skill,
		"expansion":      expansion,
		"is_discovered":  is_discovered,
		"relation":       relation,
		"defense_hp":     defense_hp,
		"max_defense_hp": max_defense_hp,
		"garrison_size":  garrison_size,
		"is_conquered":   is_conquered,
		"tribute":        tribute.duplicate(),
		"trade_history":  trade_history.duplicate(),
		"wealth":         wealth,
		"fleet":          fleet,
		"fleet_damage":   fleet_damage,
		"intent":         intent,
		"raid_prepared":  raid_prepared,
		"raid_cooldown":  raid_cooldown,
		"tribute_demand_cooldown": tribute_demand_cooldown,
		"faro_bonus_applied": faro_bonus_applied,
		"loyalty":        loyalty,
		"unrest_warned":  unrest_warned,
		"world_center":   {"x": world_center.x, "y": world_center.y, "z": world_center.z},
	}

static func deserialize(d: Dictionary) -> IslandState:
	var s := IslandState.new()
	s.island_id      = d.get("island_id", -1)
	s.lord_name      = d.get("lord_name", "")
	s.biome          = d.get("biome", "temperate")
	s.aggression     = d.get("aggression", 0.5)
	s.economy_skill  = d.get("economy_skill", 0.5)
	s.expansion      = d.get("expansion", 0.5)
	s.is_discovered  = d.get("is_discovered", false)
	s.relation       = d.get("relation", 0.0)
	s.defense_hp     = d.get("defense_hp", 500)
	s.max_defense_hp = d.get("max_defense_hp", 500)
	s.garrison_size  = d.get("garrison_size", 20)
	s.is_conquered   = d.get("is_conquered", false)
	s.tribute        = d.get("tribute", {}).duplicate()
	s.trade_history  = d.get("trade_history", {}).duplicate()
	s.trade_profile  = IslandState.TRADE_PROFILES.get(s.biome, {}).duplicate(true)
	s.wealth         = float(d.get("wealth", 0.0))
	s.fleet          = int(d.get("fleet", 0))
	s.fleet_damage   = int(d.get("fleet_damage", 0))
	s.intent         = str(d.get("intent", "recelo"))
	s.raid_prepared  = bool(d.get("raid_prepared", false))
	s.raid_cooldown  = int(d.get("raid_cooldown", 0))
	s.tribute_demand_cooldown = int(d.get("tribute_demand_cooldown", 0))
	s.faro_bonus_applied = bool(d.get("faro_bonus_applied", false))
	s.loyalty        = float(d.get("loyalty", 1.0))
	s.unrest_warned  = bool(d.get("unrest_warned", false))
	var wc: Dictionary = d.get("world_center", {})
	s.world_center   = Vector3(wc.get("x", 0), wc.get("y", 0), wc.get("z", 0))
	return s

func is_hostile() -> bool:
	return relation < -0.2

func is_friendly() -> bool:
	return relation > 0.3

func get_relation_label() -> String:
	if is_conquered: return "Sometida 🏳️"   # la relación queda en −1 al conquistarla: no es "enemiga"
	if relation > 0.6: return "Aliado 🤝"
	if relation > 0.3: return "Amigable 😊"
	if relation > -0.2: return "Neutral 😐"
	if relation > -0.6: return "Hostil 😠"
	return "Enemigo ⚔️"
