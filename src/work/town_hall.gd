class_name TownHall
extends RefCounted
## El ayuntamiento (8-dic, pedido del usuario: "como Farthest Frontier, que hasta cierto nivel de ayuntamiento podamos
## construir x cosas"; decisiones en docs/AYUNTAMIENTO.md). Un edificio, uno por aldea, que sube cinco niveles como la
## casa (una mejora con material, trabajo y requisitos). Cada nivel desbloquea edificios (antes de tenerlo, solo lo de
## sobrevivir), deja crecer las casas (la casa en el 3, la de piedra en el 4) y da una torre de arquero más (pedido del
## usuario: la casa comunal da una y cada nivel una más). Lo bloqueado se ve en el menú con su candado y el motivo.
## Las partidas de antes se cargan con estas reglas (decisión del usuario): lo construido sigue andando.
## Esto es puro (test_ayuntamiento): la foto de la aldea (`town`) la arma quien integra. Los números son PROPUESTOS.

const TIPO := "ayuntamiento"
const MAX_LEVEL: int = 5
const TOWER := "torre_vigia"

## Lo que se puede construir sin ayuntamiento: lo de sobrevivir (y el ayuntamiento).
const BASE := ["choza", "deposito", "recolectora", "lenador", "lenera", "pescador", "pozo", "fosa", "ayuntamiento"]

## Cada nivel: nombre, modelo, lo que pide la obra (el 1) o la mejora (2 a 5), el trabajo, los requisitos [clave, n
## (y nivel de casa)], las torres que permite, el nivel de casa que deja alcanzar y lo que desbloquea.
const LEVELS := {
	1: {"nombre": "casa comunal", "modelo": "ayuntamiento_1", "pide": {"madera": 10, "piedra": 4}, "trabajo": 90.0,
		"requisitos": [["casas_con_gente", 2]], "torres": 1, "casa": 1,
		"desbloquea": ["cazador", "granja", "granero", "almacen", "aserradero", "cantera", "barrero", "curandera", "cementerio", "campana", "torre_vigia", "arqueria"]},
	2: {"nombre": "salón del pueblo", "modelo": "ayuntamiento_2", "pide": {"tablones": 6, "piedra": 4, "madera": 4}, "trabajo": 100.0,
		"requisitos": [["casas_con_gente", 5], ["pozo", 1], ["comidas", 2]], "torres": 2, "casa": 1,
		"desbloquea": ["carbonera", "salina", "saladero", "secadero", "nasa", "molino", "panaderia", "gallinero", "corral_cabras", "corral", "mercado", "empalizada", "porton"]},
	3: {"nombre": "ayuntamiento", "modelo": "ayuntamiento_3", "pide": {"tablones": 8, "piedra": 8}, "trabajo": 120.0,
		"requisitos": [["casas_con_gente", 8], ["comidas", 3], ["hierbas", 1]], "torres": 3, "casa": 2,
		"desbloquea": ["horno_tejas", "tejedor", "sastre", "zapatero", "curtiduria", "ahumadero"]},
	4: {"nombre": "gran ayuntamiento", "modelo": "ayuntamiento_4", "pide": {"piedra": 12, "tejas": 8, "tablones": 6}, "trabajo": 150.0,
		"requisitos": [["casas_nivel", 6, 2], ["ropa_y_lena", 1]], "torres": 4, "casa": 3,
		"desbloquea": ["mina_hierro", "horno_metales"]},
	5: {"nombre": "salón del concejo", "modelo": "ayuntamiento_5", "pide": {"piedra": 16, "tejas": 10, "tablones": 8, "lingote": 4}, "trabajo": 180.0,
		"requisitos": [["casas_nivel", 6, 3], ["pan", 1]], "torres": 5, "casa": 3,
		"desbloquea": []},
}

## El nivel que pide un edificio (puro): 0 los de sobrevivir; el del nivel que lo desbloquea; 0 los que ninguno nombra
## (lo nuevo que todavía no se ubicó no queda trabado).
static func level_needed(tipo: String) -> int:
	if BASE.has(tipo): return 0
	for n in range(1, MAX_LEVEL + 1):
		if (LEVELS[n].desbloquea as Array).has(tipo): return n
	return 0

## ¿Se puede construir con el ayuntamiento en `level` (0: no hay)?
static func unlocked(tipo: String, level: int) -> bool:
	return level >= level_needed(tipo)

## Las torres de arquero que permite (puro).
static func towers_allowed(level: int) -> int:
	return int(LEVELS[level].torres) if LEVELS.has(level) else 0

## Hasta qué nivel puede crecer una casa (puro): la choza siempre; la casa con el 3; la de piedra con el 4.
static func house_level_allowed(level: int) -> int:
	return int(LEVELS[level].casa) if LEVELS.has(level) else 1

## El nivel del ayuntamiento que deja crecer una casa al nivel `house_level` (puro).
static func level_for_house(house_level: int) -> int:
	for n in range(1, MAX_LEVEL + 1):
		if int(LEVELS[n].casa) >= house_level: return n
	return MAX_LEVEL + 1

## El nombre de un nivel, con mayúscula ("Salón del pueblo").
static func title(level: int) -> String:
	if not LEVELS.has(level): return "Sin ayuntamiento"
	var n := String(LEVELS[level].nombre)
	return n.left(1).to_upper() + n.substr(1)

## El modelo de un nivel.
static func model(level: int) -> String:
	return String(LEVELS[clampi(level, 1, MAX_LEVEL)].modelo)

## Lo que pide la mejora al nivel `target` (2 a 5; el 1 es la obra: Sites.BUILDINGS).
static func upgrade_cost(target: int) -> Dictionary:
	return (LEVELS[target].pide as Dictionary).duplicate() if LEVELS.has(target) and target > 1 else {}

static func upgrade_seconds(target: int) -> float:
	return float(LEVELS[target].trabajo) if LEVELS.has(target) and target > 1 else 0.0

## Por qué no se puede construir (puro; "" si se puede): el candado del menú y la tecla.
static func locked_text(tipo: String, level: int, towers: int = 0) -> String:
	var need := level_needed(tipo)
	if level < need:
		return "Pide el ayuntamiento de nivel %d (%s)." % [need, String(LEVELS[need].nombre)] if need > 1 else "Pide la casa comunal (el ayuntamiento)."
	if tipo == TOWER and towers >= towers_allowed(level):
		var lvl_name := String(LEVELS[level].nombre)
		return "Ya hay %d %s: %s %s da %d. Mejorá el ayuntamiento para tener más." % [towers, "torre" if towers == 1 else "torres", "la" if lvl_name.begins_with("casa") else "el", lvl_name, towers_allowed(level)]
	return ""

## Lo que falta para subir al nivel `target` (puro). `town` es la foto de la aldea:
##   - "casas_con_gente" (int): casas terminadas donde vive alguien;
##   - "casas_por_nivel" ({nivel: n}): esas casas, por su nivel (la de nivel 3 cuenta también para el 2);
##   - "pozo" (bool): hay un pozo terminado;
##   - "comidas" (int): tipos de comida distintos que se comieron en la aldea en los últimos 3 días;
##   - "hierbas" (int): hierbas en las pilas;
##   - "ropa_y_lena" (bool): en todas las casas con gente, los adultos con ropa y leña todos los días;
##   - "pan" (bool): se comió pan en los últimos 3 días.
## Devuelve [[clave, texto, cumple]] en el orden de LEVELS (lo que la ficha muestra con tildes).
static func requirements(town: Dictionary, target: int) -> Array:
	var out: Array = []
	if not LEVELS.has(target): return out
	for r in LEVELS[target].requisitos:
		var key := String(r[0])
		var n := int(r[1])
		match key:
			"casas_con_gente":
				var have := int(town.get("casas_con_gente", 0))
				out.append([key, "%d casas con gente (hay %d)" % [n, have], have >= n])
			"casas_nivel":
				var lvl := int(r[2])
				var have := 0
				var by: Dictionary = town.get("casas_por_nivel", {})
				for k in by: if int(k) >= lvl: have += int(by[k])
				out.append([key, "%d casas de nivel %d o más (hay %d)" % [n, lvl, have], have >= n])
			"pozo": out.append([key, "Un pozo", bool(town.get("pozo", false))])
			"comidas":
				var have := int(town.get("comidas", 0))
				out.append([key, "%d tipos de comida en 3 días (hubo %d)" % [n, have], have >= n])
			"hierbas":
				var have := int(town.get("hierbas", 0))
				out.append([key, "Hierbas en las pilas (hay %d)" % have, have >= n])
			"ropa_y_lena": out.append([key, "Ropa y leña en todas las casas", bool(town.get("ropa_y_lena", false))])
			"pan": out.append([key, "Pan en los últimos 3 días", bool(town.get("pan", false))])
	return out

## El aviso al subir de nivel (puro): "La aldea ya tiene su salón del pueblo: se puede construir el molino, … y una
## torre de arquero más."
static func upgraded_text(level: int) -> String:
	if not LEVELS.has(level): return ""
	var names: PackedStringArray = []
	for t in LEVELS[level].desbloquea:
		if Sites.BUILDINGS.has(t): names.append(String(Sites.BUILDINGS[t].nombre))
	var out := "La aldea ya tiene su %s" % String(LEVELS[level].nombre)
	if not names.is_empty(): out += ": se puede construir %s" % (", ".join(names.slice(0, names.size() - 1)) + " y " + names[names.size() - 1] if names.size() > 1 else names[0])
	out += "; y hay lugar para %d %s de arquero." % [towers_allowed(level), "torre" if towers_allowed(level) == 1 else "torres"]
	if int(LEVELS[level].casa) > int(LEVELS.get(level - 1, {"casa": 1}).casa): out += " Las casas ya pueden crecer a %s." % ("casa" if int(LEVELS[level].casa) == 2 else "casa de piedra")
	return out

## ¿Cumple todo para subir a `target`?
static func can_upgrade(town: Dictionary, target: int) -> bool:
	return LEVELS.has(target) and requirements(town, target).all(func(r): return bool(r[2]))
