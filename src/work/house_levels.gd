class_name HouseLevels
extends RefCounted
## La casa que crece (como Farthest Frontier: la vivienda sube de nivel cuando su gente tiene cubierto
## lo que necesita, y la mejora la paga el jugador con materiales y trabajo). Puro, con pruebas
## (test/unit/test_casa_crece.gd): no lee el mundo ni los autoloads, ni siquiera otras clases del
## juego, así un cambio en Sites, PeopleBalance o Climate no lo rompe. Lo que pasa en la partida se lo
## pasa el que integra en una FOTO de la casa (`hogar`, abajo).
##
## Los tres niveles: 1 choza (la de hoy, la que se construye como obra en Sites.BUILDINGS), 2 casa y
## 3 casa de piedra. Cada nivel tiene más camas, más calor con leña y una despensa más grande; a la
## choza no se llega por mejora (se construye), a los otros dos sí. Los números y los requisitos son
## PROPUESTOS hasta que el usuario los fije.
##
## Lo que pide cada nivel (como en Farthest Frontier, que el jugador lo vea venir en la carta):
##   - al 2: comida variada (COMIDA_VARIADA tipos distintos en los últimos WINDOW_DAYS días), leña
##     (ningún día sin leña en los últimos 3) y ropa (todos los adultos con ropa de lino o abrigo);
##   - al 3: lo del 2 más pan (comieron pan en los últimos 3 días), zapatos (todos los adultos) y la
##     comida variada sube a 3 tipos. Es UNA sola clave "comida_variada" con el umbral del nivel, no
##     dos requisitos de variedad; el pan cuenta también como un tipo más.
##
## ── La foto de la casa (`hogar`, lo que espera `check`) ─────────────────────────────────────────
## Un Dictionary que arma la simulación (PeopleSim o quien integre) cada vez que hace falta (la carta
## de la casa, el botón de mejorar). Una clave que falta o que no tiene un número NO cumple: una foto
## a medio armar no puede dejar subir una casa. La excepción es "nivel": sin él (o si no es un
## número) la casa es una choza, porque las chozas de hoy no lo tienen. Un float se redondea.
##   - "nivel" (int): el nivel de ahora. Hoy no existe: sería una clave nueva de la obra (`s["nivel"]`
##     en Sites, guardada con la obra); sin ella, 1 (las chozas de hoy).
##   - "comidas" (Dictionary {tipo: float}): por cada tipo de comida, cuántos DÍAS de juego pasaron
##     desde la última vez que alguien de la casa comió de eso (ahora − ese día, con la fracción). Los
##     tipos son las claves de PeopleBalance.FOODS, más BREAD ("pan") cuando exista la panadería.
##     Cuenta si pasaron menos de WINDOW_DAYS (0, 1 y 2,9 sí; 3 ya no); uno negativo cuenta como
##     recién comido, uno que no es número no cuenta. Hoy nadie lo anota: `Person.meals` guarda las
##     últimas comidas SIN el día. Hay que anotar en la casa (o en la persona) el día de cada comida
##     al terminar el paso de comer, con el tipo que tenía en la mano (`Person.carry`).
##   - "dias_sin_lena_3d" (int, 0 … 3): de los últimos 3 días, en cuántos la casa NECESITÓ leña (hacía
##     frío de verdad: el aire bajo PeopleBalance.HOME_COLD_C) y se quedó sin (Sites.firewood_of == 0) en
##     algún momento. Una noche de verano quema un poco (bajo Climate.BURN_FROM) pero no cuenta como sin
##     leña: si no, en verano ninguna casa subiría (la auditoría del 7-dic: pasaba). Hoy no se
##     anota: hace falta llevar por casa los días sin leña. Sin la clave, 3 (no cumple).
##   - "adultos" (int): los que viven ahí (`Person.home` == la casa) con 16 años o más
##     (`Person.stage(día) != "nino"`: adultos y ancianos). Sin adultos la casa no sube (ver `check`).
##   - "con_ropa" (int): de esos adultos, cuántos tienen ropa de lino o un abrigo que les dura. Hoy solo
##     existe el abrigo de piel (`Clothing.wearing(p.coat_until, ahora)`); la ropa de lino (el lino ya
##     se siembra) necesita un tejedor que todavía no existe. Se recorta a 0 … adultos.
##   - "con_zapatos" (int): de esos adultos, cuántos tienen zapatos. Hoy no existen (un zapatero, con
##     el cuero de la curtiduría). Se recorta a 0 … adultos.
## Los materiales de la mejora ("tablones", "tejas", "piedra") tampoco existen todos todavía: hoy hay
## "madera" y "piedra" (Harvest); los tablones (aserradero) y las tejas (tejería) son de la economía.

const FIRST_LEVEL: int = 1         ## la choza: la primera casa, la que se construye como obra
const LAST_LEVEL: int = 3          ## la casa de piedra: de ahí no se sube más
## Por nivel: el nombre (para los textos, en minúscula como Sites), el modelo que dibuja la vista, las
## camas, el calor que suma con leña (°C sobre Climate.SHELTER_C "casa"), la despensa (raciones, como
## PeopleBalance.HOME_FOOD: la choza guarda 12), lo que pide la mejora PARA LLEGAR a ese nivel ("pide",
## como en Sites.BUILDINGS) y los segundos de juego de trabajo de esa mejora. "variedad": los tipos de
## comida distintos que pide, y "requisitos": las claves de lo que tiene que tener cubierto para subir.
const LEVELS := {
	1: {"nombre": "choza", "modelo": "choza", "camas": 4, "calor": 0.0, "despensa": 12,
		"pide": {}, "trabajo": 0.0, "variedad": 0, "requisitos": []},
	2: {"nombre": "casa", "modelo": "casa", "camas": 6, "calor": 2.0, "despensa": 16,
		"pide": {"tablones": 6, "tejas": 8, "piedra": 2}, "trabajo": 80.0, "variedad": 2,
		"requisitos": ["comida_variada", "lena", "ropa"]},
	3: {"nombre": "casa de piedra", "modelo": "casa_piedra", "camas": 8, "calor": 4.0, "despensa": 20,
		"pide": {"piedra": 10, "tejas": 10, "tablones": 4}, "trabajo": 120.0, "variedad": 3,
		"requisitos": ["comida_variada", "lena", "ropa", "pan", "zapatos"]},
}
## "En los últimos 3 días": cuenta lo que pasó hace menos de esto. Los textos (NEED_TEXT y los de
## `_missing`) dicen "3 días" escrito: si se cambia, cambiarlos también.
const WINDOW_DAYS: float = 3.0
const BREAD := "pan"               ## el tipo de comida del pan (todavía no existe: molino y panadería)
## Lo que dice la carta de cada requisito (`needs_for`); el de la comida variada lleva los tipos.
const NEED_TEXT := {
	"comida_variada": "Comida variada: %d tipos en 3 días",
	"lena": "Leña todos los días",
	"ropa": "Ropa de lino o abrigo para los adultos",
	"pan": "Pan en los últimos 3 días",
	"zapatos": "Zapatos para los adultos",
}

# ── El nivel ───────────────────────────────────────────────────────────────

## ¿Existe ese nivel? (puro)
static func valid(nivel: int) -> bool:
	return LEVELS.has(nivel)

## El nivel que sigue (puro): -1 en el último o si el nivel no existe.
static func next_level(nivel: int) -> int:
	if not valid(nivel) or nivel >= LAST_LEVEL: return -1
	return nivel + 1

## Lo de un nivel para las cuentas de la casa (camas, calor, despensa, modelo, nombre). Una casa siempre
## es alguna: un nivel roto (una partida de otra versión) se lleva al más cercano que existe, así una
## familia no se queda sin camas ni sin despensa por un número mal guardado. Lo de la MEJORA (costo,
## trabajo, requisitos) no se recorta: a un nivel que no existe no se sube.
static func _house(nivel: int) -> Dictionary:
	return LEVELS[clampi(nivel, FIRST_LEVEL, LAST_LEVEL)]

## Las camas de la casa (puro).
static func beds(nivel: int) -> int:
	return int(_house(nivel).camas)

## Los °C que suma con leña sobre lo que abriga una casa (puro): la choza nada, la de piedra 4.
static func warmth(nivel: int) -> float:
	return float(_house(nivel).calor)

## Las raciones que entran en la despensa (puro).
static func pantry(nivel: int) -> int:
	return int(_house(nivel).despensa)

## El modelo que dibuja la vista (puro): "choza", "casa" o "casa_piedra".
static func model(nivel: int) -> String:
	return String(_house(nivel).modelo)

## El nombre para la carta, con mayúscula (puro): "Choza", "Casa", "Casa de piedra". No se usa
## `capitalize()`: pondría "Casa De Piedra".
static func title(nivel: int) -> String:
	var n := String(_house(nivel).nombre)
	return n.substr(0, 1).to_upper() + n.substr(1)

## Lo que pide la mejora para llegar a ese nivel (puro): {material: cantidad}. Una copia: el que la
## usa puede descontar sin tocar LEVELS. Vacío para la choza (se construye) y para un nivel que no existe.
static func upgrade_cost(nivel_destino: int) -> Dictionary:
	if not valid(nivel_destino) or nivel_destino <= FIRST_LEVEL: return {}
	var pide: Dictionary = LEVELS[nivel_destino].pide
	return pide.duplicate(true)

## Los segundos de juego de trabajo de esa mejora (puro): 0 si no hay mejora para llegar ahí.
static func upgrade_seconds(nivel_destino: int) -> float:
	if not valid(nivel_destino) or nivel_destino <= FIRST_LEVEL: return 0.0
	return float(LEVELS[nivel_destino].trabajo)

# ── Lo que pide para subir ────────────────────────────────────────────────

## Lo que tiene que tener cubierto una casa para llegar a ese nivel (puro): [{clave, texto}], en el
## orden en que lo muestra la carta. Vacío para la choza y para un nivel que no existe. Copias nuevas.
static func needs_for(level: int) -> Array:
	var out: Array = []
	if not valid(level): return out
	var info: Dictionary = LEVELS[level]
	for clave in info.requisitos:
		var texto := String(NEED_TEXT.get(clave, clave))
		if clave == "comida_variada": texto = texto % int(info.variedad)
		out.append({"clave": String(clave), "texto": texto})
	return out

## ¿Puede esta casa subir a `target`? (puro). `hogar`: la foto de arriba. Devuelve
## {puede, cumple: [claves de los requisitos cubiertos], falta: [textos cortos para el jugador]}.
##   - Solo se sube de a un nivel: si `target` no es el que sigue al de la casa, no puede, sin mirar
##     los requisitos, y `falta` dice por qué ("ya es casa", "primero tiene que ser casa").
##   - Si no, cada requisito de `needs_for(target)` va a `cumple` (su clave) o a `falta` (su texto):
##     entre las dos están todos, en el mismo orden.
##   - Sin adultos, la ropa y los zapatos no se cumplen ("no vive ningún adulto"): una casa vacía o
##     solo con chicos no la mantiene nadie, y "0 de 0 con ropa" no tiene sentido para el jugador.
## Los materiales y el trabajo no se miran acá: los pone la obra de la mejora (upgrade_cost).
static func check(hogar: Dictionary, target: int) -> Dictionary:
	var out := {"puede": false, "cumple": [], "falta": []}
	var nivel := _whole(hogar, "nivel", FIRST_LEVEL)
	if not valid(nivel):
		out.falta.append("la casa tiene un nivel que no existe (%d)" % nivel)
		return out
	if not valid(target):
		out.falta.append("no existe el nivel %d" % target)
		return out
	if target <= nivel:
		out.falta.append("ya es %s" % String(LEVELS[nivel].nombre))
		return out
	if target > nivel + 1:
		out.falta.append("primero tiene que ser %s" % String(LEVELS[target - 1].nombre))
		return out
	var adultos := maxi(_whole(hogar, "adultos", 0), 0)
	var comidas: Dictionary = hogar.get("comidas", {}) if hogar.get("comidas", {}) is Dictionary else {}
	for need in needs_for(target):
		var clave := String(need.clave)
		var falta := _missing(clave, hogar, comidas, adultos, int(LEVELS[target].variedad))
		if falta == "": out.cumple.append(clave)
		else: out.falta.append(falta)
	out.puede = (out.falta as Array).is_empty()
	return out

## Lo que falta de un requisito, dicho para el jugador (puro): "" si está cubierto.
static func _missing(clave: String, hogar: Dictionary, comidas: Dictionary, adultos: int, variedad: int) -> String:
	match clave:
		"comida_variada":
			var tipos := eaten_kinds(comidas).size()
			if tipos >= variedad: return ""
			return "falta comida variada: %d de %d tipos en 3 días" % [tipos, variedad]
		"lena":
			var sin := clampi(_whole(hogar, "dias_sin_lena_3d", 3), 0, 3)
			if sin == 0: return ""
			return "falta leña: %d %s sin leña en los últimos 3" % [sin, "día" if sin == 1 else "días"]
		"ropa":
			return _dressed("falta ropa", "con ropa", _whole(hogar, "con_ropa", 0), adultos)
		"zapatos":
			return _dressed("faltan zapatos", "con zapatos", _whole(hogar, "con_zapatos", 0), adultos)
		"pan":
			if BREAD in eaten_kinds(comidas): return ""
			return "falta pan: no comieron pan en 3 días"
	return "falta %s" % clave

## Lo que falta para que todos los adultos tengan algo (ropa, zapatos), o "" (puro).
static func _dressed(head: String, tail: String, have: int, adultos: int) -> String:
	if adultos <= 0: return "%s: no vive ningún adulto" % head
	var n := clampi(have, 0, adultos)
	if n >= adultos: return ""
	return "%s: %d de %d %s %s" % [head, n, adultos, "adulto" if adultos == 1 else "adultos", tail]

## Los tipos de comida que comieron en los últimos WINDOW_DAYS días (puro), ordenados. `comidas`:
## {tipo: días desde la última vez}; uno negativo es recién comido, uno que no es un número finito
## no cuenta.
static func eaten_kinds(comidas: Dictionary) -> Array:
	var out: Array = []
	for tipo in comidas:
		var v = comidas[tipo]
		if not (v is int or v is float): continue
		var d := float(v)
		if not is_finite(d): continue
		if maxf(d, 0.0) < WINDOW_DAYS: out.append(str(tipo))
	out.sort()
	return out

## Un entero de la foto (puro): el valor por defecto si falta o no es un número (un float se redondea).
static func _whole(d: Dictionary, key: String, default: int) -> int:
	var v = d.get(key, default)
	if v is int: return v
	if v is float and is_finite(v): return int(round(v))
	return default
