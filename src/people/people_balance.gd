class_name PeopleBalance
extends RefCounted
## Los números y catálogos de la gente (docs/ALDEANOS.md). Un solo lugar para balancear;
## lo que decide con ellos está en Person, Decider y PeopleSim.

## Edad (decisión B, aprobada el 2-dic): un año de juego (28 días) son 5 años de vida, así
## un chico se hace adulto dentro de una partida.
const LIFE_YEARS_PER_GAME_YEAR: float = 5.0
const ADULT_AGE: float = 16.0      ## desde acá trabaja, acarrea y puede ir a la milicia (como Farthest Frontier: el usuario, 4-dic)
const ELDER_AGE: float = 55.0      ## desde acá, el modelo de anciano
## La vejez (paso 11.5·1, como Farthest Frontier: los ancianos trabajan, pero se lastiman más y
## pueden morir de viejos): la chance de morir por año de vida desde OLD_AGE_FROM, que crece
## OLD_AGE_GROWTH por año (a los 65, 3 %; a los 75, ~12 %; a los 85, ~49 %; a los 90, casi todos).
const OLD_AGE_FROM: float = 65.0
const OLD_AGE_RATE: float = 0.03
const OLD_AGE_GROWTH: float = 1.15
const ELDER_HURT_CHANCE: float = 0.04   ## un anciano se lastima en una tarea pesada (talar, picar, construir) …
const ELDER_HURT: float = 25.0          ## … y pierde esto de vida (se repone comiendo y durmiendo)

const WALK_SPEED: float = 1.5      ## m/s al paso de un adulto
## Al paso según la edad: los chicos dan pasos más cortos; los ancianos van con bastón. Lo que
## cansa, lastima o enferma lo baja después (paso 8: necesidades).
const WALK_SPEED_CHILD: float = 1.3
const WALK_SPEED_ELDER: float = 1.1

## La vida (la "salud" del GDD). Se pierde con lo que lastima (lobos, saqueadores, desde el
## módulo 12; hambre y frío extremos desde el paso 8) y se recupera sola, despacio, mientras
## nada la lastime. En 0, muere.
const HEALTH_MAX: float = 100.0
const HEAL_PER_HOUR: float = 4.0   ## por hora de juego (un día entero repone casi todo)
const BODY_HEIGHT: float = 2.05    ## alto del modelo de bloques, en sus unidades (×0,88 ≈ 1,8 m)
const COMBAT_SHOW: float = 12.0    ## s de juego que se ve la barrita después del último golpe de un enemigo
const MODEL_SCALE: float = 0.88    ## los modelos de bloques miden ~2 m: así un adulto ~1,8 m

## Rasgos: clave → [masculino, femenino, qué hace]. Cada persona tiene dos distintos. Lo que
## hacen se suma al puntaje desde el paso 8 (necesidades y rutina).
const TRAITS := {
	"madrugador": ["madrugador", "madrugadora", "sale a trabajar antes del alba"],
	"noctambulo": ["noctámbulo", "noctámbula", "trasnocha; hace mejor guardia"],
	"gloton": ["glotón", "glotona", "come más y antes"],
	"sociable": ["sociable", "sociable", "busca el fogón y la plaza; se anima con gente"],
	"trabajador": ["trabajador", "trabajadora", "rinde más y descansa menos"],
	"friolento": ["friolento", "friolenta", "siente antes el frío"],
	"robusto": ["robusto", "robusta", "aguanta el frío y las heridas"],
	"curioso": ["curioso", "curiosa", "se aleja a mirar; buen explorador"],
	"grunon": ["gruñón", "gruñona", "se pelea más fácil"],
	"valiente": ["valiente", "valiente", "no huye tan rápido"],
}

## Nombres valdoreses (del juego viejo), separados por sexo para que concuerden.
const NAMES_F: Array[String] = [
	"Brisa", "Delfina", "Fermina", "Hortensia", "Jimena", "Marina", "Olalla",
	"Quiteria", "Sancha", "Urraca", "Ximena", "Zoila", "Benita", "Dorotea",
	"Guiomar", "Leonor", "Aldonza", "Mencía", "Elvira", "Teresa",
]
const NAMES_M: Array[String] = [
	"Aldo", "Caetano", "Elio", "Gaspar", "Íñigo", "Leandro", "Nuño",
	"Pelayo", "Rodrigo", "Tirso", "Velasco", "Yago", "Ciriaco", "Fabián",
	"Lope", "Bermudo", "Ordoño", "Sancho", "Martín", "Fruela",
]

## Los ocho del naufragio: tres de la historia (GDD) y cinco que salen de la semilla.
const SURVIVORS := [
	{"name": "Ilda Corvo", "sex": "f", "age": 61.0, "role": "cartógrafa", "traits": ["madrugador", "curioso"]},
	{"name": "Teodric Vane", "sex": "m", "age": 46.0, "role": "contramaestre", "traits": ["trabajador", "grunon"]},
	{"name": "Nerea", "sex": "f", "age": 9.0, "role": "", "traits": ["curioso", "sociable"]},
]
const SURVIVOR_COUNT: int = 8

## El aspecto de cada uno (Person.look, fijo desde que llega): pelo, piel y ropa, en colores
## de época (sRGB). Los ancianos se ven canosos (HAIR_GREY) aunque guarden su color.
const HAIR := [Color("2a1f1a"), Color("4a2f1f"), Color("6b4527"), Color("8a4a24"), Color("9c7a46"), Color("c2a064"), Color("8a8378"), Color("cfcac2")]
const HAIR_WEIGHTS := [3, 4, 4, 2, 2, 1]   ## qué tan común es cada uno de los seis primeros
const HAIR_GREY: int = 7
const SKIN := [Color("e8c4a0"), Color("dca986"), Color("c08a62"), Color("9a6845"), Color("dca986"), Color("dca986"), Color("dca986"), Color("dca986")]
const SKIN_COUNT: int = 4
const CLOTHES := [Color("b7a98c"), Color("6e5236"), Color("a07a3c"), Color("6b6a3a"), Color("4f5f6e"), Color("7d3f33"), Color("77736b"), Color("4f6648")]

## Dónde esperan los que no tienen nada que hacer: en el claro del medio del campamento.
const CAMP_NIGHT_RING: float = 4.0  ## radio del claro donde esperan
const PERSONAL_SPACE: float = 1.3   ## m: nadie elige pararse más cerca que esto de otro
const TARGET_TRIES: int = 3         ## destinos que se prueban si el camino no llega

# ── Paso 8.1: el campamento y las necesidades (docs/ALDEANOS.md, 5.1) ───────────────
## Un día de juego dura ~6 min a ×1 (14 h de luz × 20 s + 10 h de noche × 9 s): una hora de
## día son 20 s, y caminar 30 m, una hora. Las cuentas: la saciedad baja 84 por día y una comida
## da ~37: dos o tres comidas por día; la hidratación baja 96 por día y un trago da 45: dos o
## tres tragos. Con el pozo cerca, comer, tomar y dormir llevan ~15 de las 24 horas y queda
## medio día para trabajar (paso 9). Lo salvado (255 raciones) alcanza a los ocho ~14 días, medio año de
## juego: como la dificultad normal de Farthest Frontier, que arranca con comida para 9 de 12 meses (la
## difícil, para 4); decisión del usuario el 5-dic ("como FF normal"). Con 150 (~8 días) se llegaba justo a
## la primera cosecha y, con la mejor jugada, la comida del año alcanzaba sin margen.

const CAMP_TENTS: int = 3          ## carpas del arranque (los ocho, de a tres por carpa)

## Lo que se salvó del naufragio, una pila por comida: [nombre, cuánto sacia, raciones al llegar,
## cuánto cambia la sed (el pescado salado da sed; las manzanas tienen agua)].
const FOODS := {
	"galleta": {"nombre": "galleta de barco", "uno": "una galleta", "varios": "galletas de barco", "sacia": 35.0, "inicial": 85, "sed": 0.0, "vida": 240.0},
	"pescado": {"nombre": "pescado salado", "uno": "un pescado salado", "varios": "pescados salados", "sacia": 45.0, "inicial": 70, "sed": -8.0, "vida": 160.0},   ## la sal lo conserva
	"queso": {"nombre": "queso", "uno": "un queso", "varios": "quesos", "sacia": 40.0, "inicial": 50, "sed": 0.0, "vida": 60.0},
	"manzanas": {"nombre": "manzanas", "uno": "una manzana", "sacia": 25.0, "inicial": 50, "sed": 6.0, "vida": 24.0},
	"bayas": {"nombre": "bayas", "uno": "un puñado de bayas", "varios": "puñados de bayas", "sacia": 22.0, "inicial": 0, "sed": 4.0, "lleno": 24, "vida": 6.0},   ## las que se cosechan (9.1)
	"pescado_fresco": {"nombre": "pescado fresco", "uno": "un pescado", "varios": "pescados frescos", "sacia": 40.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 2.0},   ## paso 11b: de la choza del pescador (su pila es la de ella), todo el año
	## La siembra (docs/SIEMBRA.md): lo que dan los campos (sus pilas son las de la granja)
	"nabo": {"nombre": "nabos", "uno": "un nabo", "varios": "nabos", "sacia": 25.0, "inicial": 0, "sed": 2.0, "lleno": 24, "campamento": false, "vida": 30.0},   ## raíz rápida: salva el primer año
	"habas": {"nombre": "habas", "uno": "un puñado de habas", "varios": "puñados de habas", "sacia": 35.0, "inicial": 0, "sed": -2.0, "lleno": 24, "campamento": false, "vida": 120.0},   ## secas, duran
	"carne": {"nombre": "carne", "uno": "un trozo de carne", "varios": "trozos de carne", "sacia": 50.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 3.0},   ## 12b: la del cazador (su pila es la de la cabaña); fresca se pudre en días
	"pan": {"nombre": "pan", "uno": "un pan", "varios": "panes", "sacia": 45.0, "inicial": 0, "sed": 2.0, "lleno": 24, "campamento": false, "vida": 8.0},   ## los talleres: de la panadería (su pila es la de ella); dura una semana
	"grano": {"nombre": "grano", "uno": "una ración de grano", "varios": "raciones de grano", "sacia": 40.0, "inicial": 0, "sed": -4.0, "lleno": 24, "campamento": false, "vida": 200.0},   ## el trigo trillado, cocido en gachas (el pan, con el molino y la panadería, después)
}

## Lo que se pudre (paso 11c, como en Farthest Frontier): `vida` en FOODS = en cuántos días se
## pudre la mitad de una pila al aire a ROT_REF_C. Cada ROT_DOUBLE_C más de calor va el doble de
## rápido (y la mitad con menos), entre ROT_MIN y ROT_MAX; helado (≤ 0 °C) casi no se pudre
## (ROT_FROZEN), con un deshielo parejo hasta ROT_THAW_C; mojado por la lluvia, ROT_WET más.
## Lo salado y la galleta duran meses; el pescado fresco, un par de días: comerlo primero o salarlo.
const ROT_REF_C: float = 15.0
const ROT_DOUBLE_C: float = 10.0
const ROT_MIN: float = 0.25
const ROT_MAX: float = 3.0
const ROT_FROZEN: float = 0.08
const ROT_THAW_C: float = 3.0
const ROT_WET: float = 0.6

## Cuánto más rápido (o más lento) que a ROT_REF_C se pudre con este aire (puro). `wet`: 0 … 1.
static func rot_factor(air_c: float, wet: float = 0.0) -> float:
	var f: float
	if air_c <= 0.0: f = ROT_FROZEN
	elif air_c < ROT_THAW_C: f = lerpf(ROT_FROZEN, _rot_warm(ROT_THAW_C), air_c / ROT_THAW_C)
	else: f = _rot_warm(air_c)
	return f * (1.0 + ROT_WET * clampf(wet, 0.0, 1.0))

static func _rot_warm(t: float) -> float:
	return clampf(pow(2.0, (t - ROT_REF_C) / ROT_DOUBLE_C), ROT_MIN, ROT_MAX)

## Cuántas de `n` raciones de `kind` se pudren por día con este aire (puro; 0 si no se pudre).
static func rot_per_day(kind: String, n: int, air_c: float, wet: float = 0.0) -> float:
	var life: float = float(FOODS.get(kind, ITEMS.get(kind, {})).get("vida", 0.0))   # también las gavillas (la siembra)
	if life <= 0.0 or n <= 0: return 0.0
	return float(n) * log(2.0) / life * rot_factor(air_c, wet)

## Los tipos que tienen pila en el campamento (puro), en el orden de siempre.
static func camp_kinds(catalog: Dictionary) -> Array:
	return catalog.keys().filter(func(k): return bool(catalog[k].get("campamento", true)))

## En las comidas, `uno` y `varios` dicen una sola y varias contadas ("un pescado", "5 pescados
## frescos": Stocks.count_words); `nombre` es el de la pila ("pescado fresco").
## Lo que no se come (paso 9.1): lo que se cosecha y se guarda en su pila del campamento.
## `lleno`: con cuántas la pila se ve entera (las que arrancan vacías crecen hasta ese tamaño);
## `uno`: cómo se dice uno solo ("Lleva un tronco", no "Lleva troncos"); `campamento`: false si
## no tiene pila en el campamento (la leña: sumarla corría las demás pilas y cambiaba el
## campamento de las partidas ya guardadas).
const ITEMS := {
	"madera": {"nombre": "troncos", "uno": "un tronco", "lleno": 12},
	"piedra": {"nombre": "piedras", "uno": "una piedra", "lleno": 12},
	"leña": {"nombre": "atados de leña", "uno": "un atado de leña", "lleno": 18, "campamento": false},   ## paso 11a: sale de la leñera (su pila es la de ella) y se quema en las casas
	"sal": {"nombre": "sal", "uno": "un saco de sal", "varios": "sacos de sal", "lleno": 16, "campamento": false},
	"agua": {"nombre": "agua", "uno": "un balde de agua", "varios": "tragos de agua", "campamento": false, "sin_pila": true},
	"gavilla": {"nombre": "gavillas de trigo", "uno": "una gavilla", "varios": "gavillas de trigo", "lleno": 16, "campamento": false, "vida": 10.0},   ## la siembra: el trigo cosechado, sin trillar; al aire se pudre (la lluvia, el doble): trillarlo lo conserva
	"hierbas": {"nombre": "hierbas", "uno": "un atado de hierbas", "varios": "atados de hierbas", "lleno": 12, "campamento": false},   ## 12d: de la huerta de la curandera (su pila es la de la choza), secas: no se pudren
	"piel": {"nombre": "pieles", "uno": "una piel", "varios": "pieles", "lleno": 8, "campamento": false},
	"abrigo": {"nombre": "abrigos", "uno": "un abrigo", "varios": "abrigos", "lleno": 6, "campamento": false},   ## 12e: de la curtiduría (su pila es la de ella)   ## 12b: del cazador (su pila es la de la cabaña); la curtiduría la hace abrigo (12e)
	"lino": {"nombre": "lino", "uno": "un atado de lino", "varios": "atados de lino", "lleno": 16, "campamento": false},
	## Los talleres (Crafts): cada uno sale de su taller y su pila es la de él
	"harina": {"nombre": "harina", "uno": "un saco de harina", "varios": "sacos de harina", "lleno": 16, "campamento": false},
	"tela": {"nombre": "tela", "uno": "un rollo de tela", "varios": "rollos de tela", "lleno": 12, "campamento": false},
	"ropa": {"nombre": "ropa", "uno": "una túnica", "varios": "túnicas", "lleno": 10, "campamento": false},
	"zapatos": {"nombre": "zapatos", "uno": "un par de zapatos", "varios": "pares de zapatos", "lleno": 10, "campamento": false},
	"tablones": {"nombre": "tablones", "uno": "un tablón", "varios": "tablones", "lleno": 16, "campamento": false},
	"tejas": {"nombre": "tejas", "uno": "un atado de tejas", "varios": "atados de tejas", "lleno": 24, "campamento": false},
	"arcilla": {"nombre": "arcilla", "uno": "un bollo de arcilla", "varios": "bollos de arcilla", "lleno": 16, "campamento": false},   ## la siembra: no es comida (cuerda y redes, más adelante)   ## paso 10b: en el balde, del pozo a la casa (no tiene pila: interrumpido, se tira)   ## paso 11d: de las salinas (su pila es la de ellas); conserva la comida (11e)
}

## Las salinas (paso 11d; el GDD: "salinas en la franja de marea → sal común"): el sol y el
## calor secan el agua de mar de los estanques y dejan una costra de sal que el salinero
## rastrilla, de a un saco. Sale de día, con sol y calor: SALT_PER_HOUR sacos por hora a 20 °C
## despejado (con la sal del suelo plena); nada de noche, con menos de SALT_COLD_C ni con lluvia,
## nieve o helada. La lluvia además disuelve lo que había (SALT_WASH por hora con lluvia plena).
## Los estanques guardan hasta SALT_CAP sacos sin rastrillar.
const SALT_PER_HOUR: float = 0.45
const SALT_COLD_C: float = 4.0
const SALT_FULL_C: float = 20.0
const SALT_HOT_MAX: float = 1.4    ## con mucho calor, hasta esto más
const SALT_WASH: float = 0.35
const SALT_CAP: float = 8.0
const SALT_SOIL_MIN: float = 0.6   ## con poca sal en el suelo de la costa (SoilPlanner), da esto
const RAKE_S: float = 9.0          ## rastrillar un saco de sal
const SALT_SEA_REACH: float = 6.0  ## la salina va a esto del mar, como mucho
const SALT_DAY_HOURS: float = 12.0 ## las horas de sol de un día (para decir cuánto da por día)
const SALT_MAX_ABOVE: float = 1.8  ## y casi al nivel del agua: los estanques se llenan con la marea

## Cuántos sacos de sal por hora dan los estanques de una salina (puro). `day`: hay sol (no es de
## noche); `w`: Climate.weather_of (rain, snowfall, frost, gale, mist); `soil_salt`: 0 … 1.
static func salt_rate(day: bool, air_c: float, w: Dictionary, soil_salt: float = 1.0) -> float:
	if not day or air_c <= SALT_COLD_C: return 0.0
	var wet := maxf(float(w.get("rain", 0.0)), float(w.get("snowfall", 0.0)))
	if wet > 0.05 or float(w.get("frost", 0.0)) > 0.3: return 0.0
	var heat := clampf((air_c - SALT_COLD_C) / (SALT_FULL_C - SALT_COLD_C), 0.0, SALT_HOT_MAX)
	var sky := 1.0 - 0.7 * clampf(float(w.get("mist", 0.0)), 0.0, 1.0) + 0.15 * clampf(float(w.get("gale", 0.0)), 0.0, 1.0)   # la niebla tapa el sol; el viento ayuda a secar
	return SALT_PER_HOUR * heat * sky * lerpf(SALT_SOIL_MIN, 1.0, clampf(soil_salt, 0.0, 1.0))

## Por qué los estanques no dan sal ahora (puro): "" si dan; si no, lo que dice el panel y el salinero.
static func salt_why_not(day: bool, air_c: float, w: Dictionary) -> String:
	if maxf(float(w.get("rain", 0.0)), float(w.get("snowfall", 0.0))) > 0.05: return "con lluvia no se seca y la sal se disuelve"
	if air_c <= SALT_COLD_C or float(w.get("frost", 0.0)) > 0.3: return "con frío no evapora"
	if not day: return "de noche no evapora"
	return ""
## La leña (paso 11a): cada choza guarda hasta HOME_FIREWOOD atados y quema según el frío
## (Climate.burn_rate); sin leña abriga como paredes solas. Los que viven ahí la van a buscar
## cuando les queda FIREWOOD_LOW o menos, de a FIREWOOD_CARRY.
const HOME_FIREWOOD: float = 8.0
const HOME_COLD_C: float = 8.0      ## con el aire por debajo, una casa sin leña es un problema: copo, escarcha, aviso, panel en rojo, y buscar leña le gana a calentarse adentro (un solo umbral para todo)
const FIREWOOD_LOW: float = 4.0
const FIREWOOD_CARRY: int = 2
## La despensa de la casa (paso 10a, como Farthest Frontier): cada casa guarda hasta HOME_FOOD
## raciones; con HOME_FOOD_LOW o menos, uno de la casa va a la pila más cerca y trae FOOD_CARRY.
## Se come de la despensa si la casa no queda más de HOME_EAT_SLACK m más lejos que la pila.
## Bajo techo se pudre a HOME_ROT de lo que se pudre al aire.
const HOME_FOOD: int = 12
const HOME_FOOD_LOW: int = 5
const FOOD_CARRY: int = 4
const HOME_EAT_SLACK: float = 25.0
## El puesto de mercado (paso 10·4, docs/ALDEANOS.md 5.18): guarda como una despensa grande (comida,
## leña y agua) y su mercader lo llena desde las pilas de a MARKET_*_CARRY. Números propuestos: se
## miden con el año emulado (parte d).
const MARKET_FOOD: int = 24
const MARKET_FIREWOOD: int = 12
const MARKET_WATER: int = 12
const MARKET_FOOD_CARRY: int = 6      ## un canasto
const MARKET_COLD_SELF: float = 1.0   ## con frío y menos de esta leña en casa, va a buscarla aunque la cubra el puesto (10·4b, la red de seguridad)
const MARKET_FIREWOOD_CARRY: int = 4  ## un atado a la espalda
const HOME_ROT: float = 0.5
## El granero del barrio (paso 10c, como el de Manor Lords y los depósitos de Farthest Frontier):
## guarda GRANARY_KEEP raciones de cada comida que dura (las bayas y el pescado fresco se pudrirían
## en el camino) y lo llenan los peones libres de a GRANARY_CARRY desde las pilas que quedan a
## GRANARY_MIN_M m o más (más cerca no vale el viaje). Bajo techo, como la despensa (HOME_ROT).
## La siembra y la cosecha (docs/SIEMBRA.md, decidido el 3-dic con la investigación de Manor Lords y
## Farthest Frontier). Cada cultivo: en qué estación se siembra (0 primavera … 3 invierno), cuántos
## días de crecer (el invierno no cuenta: duerme), qué da y cuánto por celda (de CELL_M m) con el
## suelo a 1, cuánto gasta (−) o repone (+) el suelo cada cosecha, cuánto le saca un día entero de
## helada o de sequía (la tolerancia de Farthest Frontier), cuánta semilla pide cada celda y si pasa
## el invierno sembrado (el trigo, como en Manor Lords).
const CROPS := {
	"trigo": {"nombre": "trigo", "siembra": 2, "dias": 10.0, "da": "gavilla", "rinde": 4.0, "suelo": -0.08, "helada": 0.2, "sequia": 0.4, "semilla": 0.2, "invierno": true},
	"nabo": {"nombre": "nabos", "siembra": 0, "dias": 6.0, "da": "nabo", "rinde": 6.0, "suelo": -0.03, "helada": 0.0, "sequia": 0.4, "semilla": 0.15},
	"habas": {"nombre": "habas", "siembra": 0, "dias": 8.0, "da": "habas", "rinde": 4.5, "suelo": 0.02, "helada": 0.8, "sequia": 0.3, "semilla": 0.15},
	"lino": {"nombre": "lino", "siembra": 0, "dias": 9.0, "da": "lino", "rinde": 3.0, "suelo": -0.05, "helada": 0.0, "sequia": 0.0, "semilla": 0.15},
}
const CELL_M: float = 4.0          ## el lado de una celda de campo (y de la grilla del suelo)
const FIELD_MIN: int = 3           ## celdas por lado de un campo: de 3 × 3 (12 m) …
const FIELD_MAX: int = 10          ## … a 10 × 10 (40 m): más grande no se termina a tiempo (la trampa de Manor Lords)
const EARLY_MIN: float = 0.3      ## "Cosechar ya" (el panel del campo): desde esta parte del crecimiento
const GRACE_DAYS: float = 2.0      ## maduro, el rinde espera entero estos días …
const LOSS_PER_DAY: float = 0.25   ## … y después se pierde esto por día (nada se borra de golpe)
const TIRE_PER_REPEAT: float = 0.2 ## el cansancio: cada año seguido con el mismo cultivo rinde esto menos …
const TIRE_MAX: float = 0.6        ## … hasta este tope
const FALLOW_GAIN: float = 0.08    ## un año de barbecho le devuelve esto a cada celda (sin pasar el techo)
const SEED_KEEP: float = 0.15      ## de cada cosecha, la granja aparta esto para sembrar el año que viene
const THRESH_GIVES: int = 2        ## una gavilla trillada da esto de grano
const DROUGHT_WATER: float = 0.6   ## con el agua de abajo a 1, la sequía pega esto menos
## Lo que le saca al cultivo un día entero de helada o sequía plena, por su tolerancia (`helada`,
## `sequia`: lo que pierde en un evento típico de unos días, como en Farthest Frontier). La primera
## partida emulada de un año lo aplicaba entero cada día: tres días de sequía se llevaban el 80 %.
const CLIMATE_HIT: float = 0.15
const FIELD_ROTATION := ["nabo", "habas", "barbecho"]   ## la plantilla que trae un campo nuevo (se cambia en su panel)
## Las semillas que salvaron del naufragio (el GDD: la caja de semillas; sin elegirla, lo de un bolsillo)
const SEEDS_START := {"trigo": 10.0, "nabo": 10.0, "habas": 10.0, "lino": 6.0}
## Cuánto tarda un labrador por celda (s de juego): arar, sembrar, cosechar; y trillar una gavilla
const FIELD_S := {"arar": 5.0, "sembrar": 3.0, "cosechar": 4.0}
const THRESH_S: float = 10.0
const WINTER_FARMERS: int = 1      ## en invierno el automático deja en la granja solo esto (la trilla); el resto va a otros puestos

## El saladero (paso 11e, panel 5 de la referencia de la sal): el pescado fresco (dura 2 días) se
## sala y queda pescado salado (dura 160). Un pescado fresco da uno salado; una bolsa de sal sala
## SALT_FISH_PER_SACK pescados. El saladero lleva la sal adentro de a una bolsa y sala de a
## SALT_BATCH pescados, SALT_S cada tanda (frotarlos con sal gruesa y apilarlos en la mesa).
const SALT_FISH_PER_SACK: int = 6
const SALT_BATCH: int = 4
const SALT_S: float = 14.0
const GRANARY_KEEP: int = 10
const GRANARY_CARRY: int = 6
const GRANARY_MIN_M: float = 40.0
## El pozo que pone el jugador (paso 10c): solo donde el agua de abajo (SoilPlanner, "groundwater")
## llega a WELL_MIN_WATER y no es salobre (SoilPlanner.BRACKISH).
const WELL_MIN_WATER: float = 0.3
## El agua de la casa (paso 10b): hasta HOME_WATER tragos; con HOME_WATER_LOW o menos, uno de la
## casa trae un balde (WATER_CARRY tragos) del pozo o de un lago dulce; llenarlo tarda FILL_S.
const HOME_WATER: int = 6
const HOME_WATER_LOW: int = 2
const WATER_CARRY: int = 4
const FILL_S: float = 5.4
## Vivir cerca del trabajo (paso 10c; Homes): de casa en casa se muda solo si le ahorra MOVE_GAIN m
## de camino a su lugar de todos los días (o si, cambiando con otro, entre los dos ahorran eso); de
## la carpa a una casa, si la casa no le suma más de HOME_REACH m comparado con su carpa (30 m son una
## hora de camino de día). El que duerme a más de NEIGHBOR_M m del campamento vive aparte: no va a
## la plaza y espera en su casa.
const MOVE_GAIN: float = 40.0
const HOME_REACH: float = 60.0
const NEIGHBOR_M: float = 60.0
const SPLIT_S: float = 12.0        ## lo que tarda en partir un tronco
const SPLIT_GIVES: int = 3         ## los atados de leña que da un tronco
## La meta de la leñera (paso 11): lo que pide un invierno por casa. Con Climate.burn_rate, 7 días a
## −2 °C son ~10 atados y el final del otoño ~3 más.
const FIREWOOD_WINTER_PER_HOME: int = 13
const FIREWOOD_RESERVE: int = 6
const FIREWOOD_GOAL_MAX: int = 400

## Cosechar (paso 9.1, la herramienta de Farthest Frontier): qué da cada cosa marcada, cuánto
## tarda (s de juego), con qué animación y cómo se dice. Los árboles y las rocas desaparecen;
## la mata de bayas queda y vuelve a dar en REGROW_DAYS días.
const HARVEST := {
	"arbol": {"da": "madera", "n": 1, "s": 14.0, "anim": "talar", "que": "tala un árbol"},
	"roca": {"da": "piedra", "n": 1, "s": 12.0, "anim": "talar", "que": "pica una roca"},
	"bayas": {"da": "bayas", "n": 4, "s": 4.8, "anim": "Take_2", "que": "junta bayas"},
	"pesca": {"da": "pescado_fresco", "n": 3, "s": 26.0, "anim": "pescar", "que": "pesca"},   ## paso 11b: con la caña, mirando al agua. Tres por rato (5-dic, "como FF normal"): con uno, el pescador sacaba 8 a 15 en dos estaciones y por segundo de trabajo rendía doce veces menos que las bayas
}
const FISH_REST_H: float = 3.0      ## el lugar de pesca descansa estas horas después de pescar ahí (se espantan; eran 4, 5-dic)
const FISH_WINTER: float = 1.35     ## en invierno pican menos: se espera más
const BERRY_REGROW_DAYS: int = 7   ## una estación
const DROP_S: float = 2.4          ## dejar lo que trae en la pila
const MEALS_REMEMBERED: int = 6    ## las últimas comidas que cuentan para la variedad

## Las necesidades: 0 (nada) … 100 (lleno, tomado, descansado).
const NEED_MAX: float = 100.0
const SATIETY_PER_HOUR: float = 3.5     ## lo que baja la saciedad por hora de juego
const THIRST_PER_HOUR: float = 4.0      ## lo que baja la hidratación
const TIRE_PER_HOUR: float = 5.0        ## lo que baja el descanso despierto
const REST_PER_HOUR: float = 10.0       ## lo que sube durmiendo
const WALK_NEED_FACTOR: float = 1.3     ## caminando, hambre y sed bajan más rápido
const SLEEP_NEED_FACTOR: float = 0.5    ## durmiendo, más despacio
const DRINK: float = 45.0               ## lo que da un trago del pozo o del lago
## Al llegar a la isla: recién salidos del mar, con sed y cansados.
const START_NEEDS := {"saciedad": 70.0, "hidratacion": 55.0, "descanso": 80.0, "calor": 75.0}
## El calor (paso 8.2): lo cambia lo que siente cada uno (Climate); con mucho frío tirita y camina
## más lento, y en cero se pierde vida (como el hambre). Con FIND_WARMTH va a calentarse.
const COLD: float = 30.0
const COLD_SPEED: float = 0.85
const FREEZE_PER_HOUR: float = 6.0
const FIND_WARMTH: float = 40.0    ## por debajo, calentarse empieza a pesar en el puntaje
const FREEZING: float = 15.0       ## por debajo, helado: calentarse le gana a comer y a tomar, y corta lo que esté haciendo…
const FREEZING_SCORE: float = 1.4  ## …valiendo por lo menos esto (en 0: 1,5; comer llega a 1,35 y tomar a 1,38)
const WARM_ENOUGH: float = 85.0    ## se queda adentro hasta tener esto (o hasta WARM_UP_MAX_S)
const WARM_UP_MAX_S: float = 50.0  ## s de juego como mucho adentro calentándose
const WARM_RECHECK_S: float = 3.0  ## en su casa fría sin leña, desde acá deja de calentarse si apareció leña (paso 11)
## Sin comer o sin tomar se pierde vida por hora (sin barrita: se ve en la carta). Con ~0 de
## hidratación se muere en un día; con 0 de saciedad, en dos.
const STARVE_PER_HOUR: float = 2.0
const DEHYDRATE_PER_HOUR: float = 4.0
const HEAL_NEEDS_MIN: float = 20.0      ## la vida vuelve solo comido y tomado por encima de esto
const HEAL_SLEEP_FACTOR: float = 2.0    ## y durmiendo, el doble
const TIRED: float = 25.0               ## por debajo, camina más lento…
const TIRED_SPEED: float = 0.85         ## …a este tanto
const URGENT: float = 25.0              ## con hambre o sed por debajo, deja lo que no importa
const WAKE_THIRST: float = 12.0         ## con la sed por debajo, se despierta
const WAKE_REST: float = 85.0           ## de día se levanta con el descanso por encima de esto

## Cuánto tarda cada cosa (s de juego; 20 s son una hora de día).
const TAKE_S: float = 2.4               ## agarrar una ración de la pila
const EAT_S: float = 14.0               ## comerla
const PULL_S: float = 4.8               ## subir el balde del pozo (la animación entera)
const SIP_S: float = 3.0                ## tomar
## Las horas de comer: dan ganas. La cena termina antes de que oscurezca: de noche una hora de
## juego son 9 s y no 20, así que todo lo que se hace de noche dura el doble de horas (una cena
## que empezaba a las 20 terminaba a las 23; la sonda del 2-dic).
const MEAL_HOURS := [[6.5, 8.0], [12.0, 13.5], [17.5, 19.0]]
const EVENING := [17.5, 19.5]           ## antes de acostarse, también toman agua; y es la hora de la plaza (8.2)
const PLAZA_RING: float = 2.4           ## la ronda de la plaza, alrededor del centro del campamento
const PLAZA_RING_OUT: float = 3.8       ## la segunda ronda (de 16), cuando son más de diez
const PLAZA_FREE: float = 4.8           ## hasta acá no se construye: la plaza queda libre
const PLAZA_SCORE: float = 0.45         ## juntarse al atardecer: le gana a esperar
const PLAZA_SOCIABLE: float = 0.14      ## el sociable, más
const EVENING_WORK: float = 0.7         ## al atardecer el trabajo pesa menos (salvo al trabajador)
const BEDTIME: float = 19.5             ## a la carpa con la última luz (caminar de noche cuesta el doble de horas)
const BEDTIME_LATE: float = 22.0        ## el noctámbulo
