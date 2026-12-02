class_name FloodDefense
extends RefCounted
## Defensas contra la Crecida (biblia de diseño, pilar 1: «diques, casas sobre
## pilotes, terrazas, mover la aldea tierra adentro»). Lógica pura, probada en GUT.
##
##  · Pilotes: un edificio levantado queda STILT_HEIGHT más alto para el mar. Se
##    hace desde su panel, por madera.
##  · Dique: un muro de piedra en la orilla. Lo que está a menos de DIKE_RADIUS de
##    él queda DIKE_HEIGHT más alto para el mar (el agua tiene que pasar por
##    encima del muro). Detrás de un dique también se puede construir donde antes
##    llegaba la pleamar.
## Antes la única respuesta era no construir en la costa: la Crecida mojaba y
## pudría la comida de lo que estuviera abajo y no había nada que hacer.

const STILT_HEIGHT: float = 1.2
const STILT_COST: Dictionary = {"wood": 12}

## Lo que cuestan los pilotes hoy (Pilotes de roble: la mitad).
static func stilt_cost() -> Dictionary:
	var out := {}
	for r in STILT_COST:
		out[r] = maxi(int(ceil(float(STILT_COST[r]) * Saberes.stilt_cost_mult())), 1)
	return out
const DIKE_HEIGHT: float = 1.5
const DIKE_RADIUS: float = 24.0
## Lo que no se levanta sobre pilotes: lo que ya es del agua, caminos y cercos.
const NO_STILTS: Array[String] = ["road", "dock", "fisher_hut", "dike", "palisade", "palisade_gate", "farm", "lighthouse"]

## Cuánto más alto queda un punto por los diques cercanos (no se suman: manda uno).
static func dike_bonus(pos: Vector3, dikes: Array) -> float:
	for d in dikes:
		var dp: Vector3 = d
		if Vector2(pos.x, pos.z).distance_to(Vector2(dp.x, dp.z)) <= DIKE_RADIUS * Saberes.dike_mult():
			return DIKE_HEIGHT
	return 0.0

## Altura que "ve" el mar: terreno + pilotes + dique.
static func effective_height(terrain_h: float, stilts: float, bonus: float) -> float:
	return terrain_h + stilts + bonus

static func can_have_stilts(type: String, coastal: bool) -> bool:
	return not coastal and not type in NO_STILTS
