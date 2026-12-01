class_name IslandAI
extends RefCounted
## IA de las facciones de Salmar (Los del Segundo Barco, Hermanos de la Salina, Clan de
## Ceniza, Liga del Manglar). Lógica PURA sobre IslandState: no toca escena ni nodos,
## devuelve eventos que BoatManager convierte en barcos, avisos y diálogos. Así se
## prueba en GUT sin mundo.
##
## Cada día, por isla:
##   1. su economía produce riqueza (más si comercia con el jugador);
##   2. crece: la defensa máxima sube con la expansión, hasta un techo;
##   3. la defensa y la guarnición se regeneran (un asedio tiene que ser sostenido);
##   4. con riqueza construye barcos de guerra, más cuanto más agresiva;
##   5. la relación vuelve de a poco hacia su carácter (un faro encendido en su isla
##      lo mejora para siempre);
##   6. si es hostil y tiene flota, AVISA una incursión ("velas negras") y al día
##      siguiente zarpa; o exige tributo.
## La personalidad (aggression, economy_skill, expansion) viene de IslandGenerator.

const WARSHIP_COST: float = 120.0     ## riqueza por barco de guerra
const MAX_FLEET: int = 4
const FLEET_SHIP_HP: int = 120        ## daño que aguanta cada barco de la flota
const RAID_RELATION: float = -0.3     ## por debajo, considera incursiones
const RAID_COOLDOWN_DAYS: int = 4
const TRIBUTE_COOLDOWN_DAYS: int = 6
const GRACE_DAYS: int = 8             ## nadie ataca la primera semana de la colonia
const RELATION_DRIFT: float = 0.02    ## por día, hacia su carácter
const FARO_RELATION_BONUS: float = 0.25
const ALLY_RELATION: float = 0.6       ## por encima, la facción es aliada
const ALLY_GIFT_COST: float = 40.0
const UNREST_LOYALTY: float = 0.25

## ── Islas sometidas ────────────────────────────────────────────────────────
## La lealtad cae cada día (más rápido en las facciones agresivas).
static func loyalty_decay(s: IslandState) -> float:
	return 0.025 + s.aggression * 0.035

## Qué parte del tributo paga según su lealtad.
static func tribute_factor(s: IslandState) -> float:
	if not s.is_conquered: return 0.0
	if s.loyalty >= 0.5: return 1.0
	if s.loyalty >= UNREST_LOYALTY: return 0.5
	return 0.0

## Un barco de guerra del jugador pasa por la isla: la guarnición se endereza.
static func patrol(s: IslandState) -> void:
	s.loyalty = 1.0
	s.unrest_warned = false

static func gift_loyalty_gain(total_units: int) -> float:
	return clampf(float(total_units) / 300.0, 0.05, 0.5)

static func is_ally(s: IslandState) -> bool:
	return not s.is_conquered and s.relation > ALLY_RELATION

## Carácter: la relación hacia la que vuelve cada facción si nadie hace nada.
static func baseline_relation(s: IslandState) -> float:
	var b := lerpf(-0.5, 0.3, 1.0 - s.aggression)
	if s.faro_bonus_applied:
		b += FARO_RELATION_BONUS
	return clampf(b, -1.0, 1.0)

static func daily_income(s: IslandState) -> float:
	var income := 8.0 + s.economy_skill * 22.0 + s.expansion * 6.0
	if s.relation > 0.3:
		income += 4.0          # comercia con el jugador
	return income

static func defense_cap(s: IslandState) -> int:
	return int(lerpf(500.0, 1400.0, s.expansion))

static func garrison_cap(s: IslandState) -> int:
	return int(lerpf(10.0, 30.0, s.aggression)) + int(s.expansion * 10.0)

static func wanted_fleet(s: IslandState) -> int:
	var w := int(round(s.aggression * float(MAX_FLEET)))
	if s.is_hostile():
		w += 1
	return clampi(w, 0, MAX_FLEET)

## Tamaño de la partida que desembarca: crece con la agresión y con el tiempo.
static func raid_size(s: IslandState, day: int) -> int:
	return clampi(2 + int(s.aggression * 3.0) + int(day / 12), 2, 9)

## Lo que pide una facción fuerte a cambio de no atacar.
static func tribute_demand(s: IslandState, day: int) -> Dictionary:
	var scale := 1.0 + float(day) / 20.0
	match s.biome:
		"forest": return {"stone": int(30 * scale)}
		"arid": return {"wood": int(40 * scale)}
		"highland": return {"bread": int(25 * scale)}
		"swamp": return {"smoked_meat": int(25 * scale)}
	return {"wood": int(30 * scale)}

static func intent_of(s: IslandState) -> String:
	if s.is_conquered: return "sometida"
	if s.raid_prepared: return "incursion"
	if s.is_hostile(): return "hostil"
	if is_ally(s): return "aliada"
	if s.relation > 0.3: return "comercio"
	return "recelo"

static func intent_label(intent: String) -> String:
	match intent:
		"aliada": return "🤝 Aliada: envía cargamentos y te cubre en el mar"
		"sometida": return "🏳️ Sometida: paga tributo"
		"incursion": return "🏴 ¡Prepara una incursión!"
		"hostil": return "😠 Hostil: arma su flota"
		"comercio": return "🤝 Quiere comerciar"
	return "🤨 Recelosa"

## Un presente mejora la relación según lo que vale (recursos enviados).
static func gift_relation_gain(total_units: int) -> float:
	return clampf(float(total_units) / 400.0, 0.03, 0.25)

## ── Ciclo diario ────────────────────────────────────────────────────────────
## ctx: {"day": int}. Devuelve eventos: {"type": "fleet_built" | "raid_warning" |
## "raid_launch" (+ "size") | "tribute_demand" (+ "cost")}.
static func daily_tick(s: IslandState, ctx: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var day: int = int(ctx.get("day", 0))
	if s.is_conquered:
		s.intent = "sometida"
		s.loyalty = maxf(s.loyalty - loyalty_decay(s), 0.0)
		# Bajo el yugo reconstruye de a poco lo que tendría para levantarse.
		s.defense_hp = mini(s.defense_hp + int(float(s.max_defense_hp) * 0.03), int(float(s.max_defense_hp) * 0.4))
		if s.loyalty <= 0.0:
			# Rebelión: vuelve a ser una facción enemiga, con lo que reconstruyó.
			s.is_conquered = false
			s.relation = -0.8
			s.fleet = 0
			s.loyalty = 1.0
			s.unrest_warned = false
			s.raid_cooldown = RAID_COOLDOWN_DAYS
			s.intent = intent_of(s)
			events.append({"type": "rebellion"})
		elif s.loyalty < UNREST_LOYALTY and not s.unrest_warned:
			s.unrest_warned = true
			events.append({"type": "unrest"})
		return events

	# 1. Economía
	s.wealth += daily_income(s)

	# 2. Crecimiento
	var cap := defense_cap(s)
	if s.max_defense_hp < cap:
		s.max_defense_hp = mini(s.max_defense_hp + int(4.0 + s.expansion * 10.0), cap)

	# 3. Regeneración
	var regen := int(float(s.max_defense_hp) * (0.04 + s.economy_skill * 0.06))
	s.defense_hp = mini(s.defense_hp + regen, s.max_defense_hp)
	if s.garrison_size < garrison_cap(s):
		s.garrison_size += 1
	s.fleet_damage = maxi(s.fleet_damage - 30, 0)   # carpinteros de ribera

	# 4. Flota
	if s.fleet < wanted_fleet(s) and s.wealth >= WARSHIP_COST:
		s.wealth -= WARSHIP_COST
		s.fleet += 1
		events.append({"type": "fleet_built"})

	# 5. Relación
	s.relation = move_toward(s.relation, baseline_relation(s), RELATION_DRIFT)

	# 6. Intención
	s.raid_cooldown = maxi(s.raid_cooldown - 1, 0)
	s.tribute_demand_cooldown = maxi(s.tribute_demand_cooldown - 1, 0)
	if s.raid_prepared:
		# Avisó ayer: hoy zarpa (si todavía tiene con qué).
		s.raid_prepared = false
		if s.fleet > 0:
			s.fleet -= 1
			s.raid_cooldown = RAID_COOLDOWN_DAYS
			events.append({"type": "raid_launch", "size": raid_size(s, day)})
	elif day >= GRACE_DAYS and s.relation < RAID_RELATION and s.fleet > 0 and s.raid_cooldown == 0:
		var chance := 0.15 + s.aggression * 0.35 + (-s.relation - 0.3) * 0.5
		if rng.randf() < chance:
			s.raid_prepared = true
			events.append({"type": "raid_warning"})
	# Aliada: de vez en cuando manda un cargamento de lo que produce.
	if is_ally(s) and s.wealth >= ALLY_GIFT_COST and rng.randf() < 0.25:
		s.wealth -= ALLY_GIFT_COST
		var prod: Array = s.trade_profile.get("produces", {}).keys()
		var res: String = prod[rng.randi() % prod.size()] if not prod.is_empty() else "wood"
		events.append({"type": "ally_gift", "res": res, "amount": 30 + int(s.economy_skill * 30.0)})
	if not s.raid_prepared and day >= GRACE_DAYS and s.is_hostile() and s.fleet >= 2 \
			and s.tribute_demand_cooldown == 0 and rng.randf() < 0.3:
		s.tribute_demand_cooldown = TRIBUTE_COOLDOWN_DAYS
		events.append({"type": "tribute_demand", "cost": tribute_demand(s, day)})

	s.intent = intent_of(s)
	return events

## ── Combate naval ───────────────────────────────────────────────────────────
## Una salva del jugador contra la isla. La flota de la isla recibe primero; recién
## sin flota se daña la defensa. Devuelve {"fleet_sunk": bool, "to_defense": int,
## "conquered": bool}. La conquista exige flota en 0 y defensa en 0.
static func apply_volley(s: IslandState, damage: int) -> Dictionary:
	var out := {"fleet_sunk": false, "to_defense": 0, "conquered": false}
	if s.is_conquered: return out
	if s.fleet > 0:
		s.fleet_damage += damage
		if s.fleet_damage >= FLEET_SHIP_HP:
			s.fleet_damage = 0
			s.fleet -= 1
			out.fleet_sunk = true
		s.modify_relation(-0.03)
		return out
	var before := s.defense_hp
	s.apply_combat_damage(damage)      # emite señales y conquista si llega a 0
	out.to_defense = before - s.defense_hp
	out.conquered = s.is_conquered
	return out

## Lo que la isla devuelve en cada salva: la guarnición desde la costa y cada barco.
static func return_fire(s: IslandState) -> int:
	if s.is_conquered: return 0
	return maxi(int(float(s.garrison_size) * 0.9) + s.fleet * 18, 5)
