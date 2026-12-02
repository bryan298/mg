class_name TradePricing
extends RefCounted
## Comprar a las islas con oro (lógica pura, probada en GUT).
##
## El oro se ganaba vendiendo y no se gastaba en nada. Ahora un mercante lleva oro a
## una isla que no sea hostil y vuelve con algo de lo que esa isla produce:
##   precio por unidad = valor base ÷ cuánto produce la isla (su fuerte sale barato)
##                       × 0,85 si es aliada · × 1,25 si nos tiene recelo
## Se paga al zarpar: si el barco se hunde, el oro se pierde.

const BASE_VALUE: Dictionary = {
	"wood": 1.0, "stone": 1.0, "hide": 2.0, "leather": 4.0, "iron_ore": 3.0,
	"gold_ore": 4.0, "tools": 9.0, "planks": 2.0, "iron_ingot": 6.0,
	"vegetable": 1.5, "smoked_meat": 2.5, "bread": 2.0, "fish": 1.5,
	"gold_ingot": 14.0, "charcoal": 1.5, "salt": 1.5, "flour": 1.5, "herbs": 2.0,
	"raw_meat": 1.5, "berries": 1.0, "wheat_grain": 1.0, "pumpkin_food": 1.5,
	"egg": 1.5, "milk": 1.2,
	# La moneda más fuerte del archipiélago (GDD: el cuarto uso de la sal-de-luz). Solo
	# se vende con el decreto de Comercio del Consejo (`can_sell`).
	"sal_de_luz": 120.0,
}
## Cada cristal entregado acerca a la isla: con sal se compran alianzas.
const SALT_RELATION_PER_CRYSTAL: float = 0.12

## ¿Se puede cargar esto para vender? La sal-de-luz, solo con el decreto de Comercio:
## con los otros decretos está reservada (faros, acero o braseros).
static func can_sell(res: String, salt_policy: String) -> bool:
	return res != "sal_de_luz" or salt_policy == "comercio"
## La isla te compra por menos de lo que te vende (es un mercader).
const SELL_SPREAD: float = 0.7
const FOOD_KEYS: Array[String] = ["raw_meat", "fish", "stew", "smoked_meat", "bread", "berries",
	"apple", "vegetable", "wheat_grain", "pumpkin_food", "egg", "milk"]
## Cuánto se compra por viaje (lo caro, de a poco).
const LOT_SIZE: Dictionary = {"tools": 10, "iron_ingot": 15, "leather": 20}
const DEFAULT_LOT: int = 30

static func can_buy_from(relation: float, hostile: bool) -> bool:
	return not hostile and relation > -0.3

## Oro por unidad (entero, al menos 1).
static func unit_price(res: String, produce_factor: float, relation: float, ally: bool) -> int:
	var base: float = float(BASE_VALUE.get(res, 2.0))
	var p := base / maxf(produce_factor, 0.5)
	if ally: p *= 0.85
	elif relation < 0.0: p *= 1.25
	return maxi(int(ceil(p)), 1)

## Oro que paga una isla por `amount` de `res`. `demands` es el perfil de la isla y
## `demand_mult` lo que ya calculó IslandState (con la saturación por envíos). Antes
## se pagaba 1 de oro por unidad de cualquier cosa: una herramienta valía lo que una tabla.
static func sell_total(res: String, amount: int, demand_mult: float) -> int:
	var base: float = float(BASE_VALUE.get(res, 1.0))
	return maxi(int(round(float(amount) * base * SELL_SPREAD * demand_mult)), 1 if amount > 0 else 0)

## Demanda de una comida concreta: si la isla pide "comida" en general, cuenta.
static func demand_key(res: String, demands: Dictionary) -> String:
	if demands.has(res): return res
	if res in FOOD_KEYS and demands.has("food"): return "food"
	return res

## Lo que de verdad sube al barco: lo pedido, sin pasar de lo que hay de cada cosa
## ni de la capacidad total (en el orden en que se pidió).
static func clamp_cargo(requested: Dictionary, stock: Dictionary, capacity: int) -> Dictionary:
	var out: Dictionary = {}
	var room := capacity
	for res in requested:
		var take: int = mini(int(requested[res]), mini(int(stock.get(res, 0)), room))
		if take > 0:
			out[res] = take
			room -= take
	return out

## Lugares de donde sale una carga: el muelle primero y después los almacenes.
## Nunca las casas: no se vende la comida ni la leña de las familias.
const CARGO_SOURCES: Array[String] = ["dock", "storehouse", "granary", "camp"]

static func lot_size(res: String) -> int:
	return int(LOT_SIZE.get(res, DEFAULT_LOT))

## Lo que vende una isla: [{res, amount, price, total}], solo lo que produce.
static func offers(produces: Dictionary, relation: float, ally: bool) -> Array:
	var out: Array = []
	for res in produces:
		var price := unit_price(res, float(produces[res]), relation, ally)
		var amount := lot_size(res)
		out.append({"res": res, "amount": amount, "price": price, "total": price * amount})
	return out
