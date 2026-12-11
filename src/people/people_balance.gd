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
	"carne_ahumada": {"nombre": "carne ahumada", "uno": "una tira de carne ahumada", "varios": "tiras de carne ahumada", "sacia": 50.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 60.0},   ## el ahumadero (7-dic): la carne que se pudría en días dura como el queso. PROPUESTO
	"pescado_ahumado": {"nombre": "pescado ahumado", "uno": "un pescado ahumado", "varios": "pescados ahumados", "sacia": 40.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 60.0},   ## el ahumadero (7-dic): sin sal, con leña. PROPUESTO
	"anguila": {"nombre": "anguila", "uno": "una anguila", "varios": "anguilas", "sacia": 45.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 2.5},   ## las nasas del lago (10-dic, Traps): grasa y buena, pero fresca se pudre en días (PROPUESTO)
	"pescado_seco": {"nombre": "pescado seco", "uno": "un pescado seco", "varios": "pescados secos", "sacia": 38.0, "inicial": 0, "sed": -6.0, "lleno": 24, "campamento": false, "vida": 180.0},   ## el secadero (10-dic, Drying): seco al viento, dura medio año (PROPUESTO)
	"pan": {"nombre": "pan", "uno": "un pan", "varios": "panes", "sacia": 45.0, "inicial": 0, "sed": 2.0, "lleno": 24, "campamento": false, "vida": 8.0},   ## los talleres: de la panadería (su pila es la de ella); dura una semana
	## Los animales de corral (7-dic, Livestock): los huevos del gallinero y la leche de las cabras (la quesería la
	## hace queso, que dura). PROPUESTOS.
	"huevos": {"nombre": "huevos", "uno": "un huevo", "varios": "huevos", "sacia": 15.0, "inicial": 0, "sed": 0.0, "lleno": 24, "campamento": false, "vida": 14.0},
	"leche": {"nombre": "leche", "uno": "un jarro de leche", "varios": "jarros de leche", "sacia": 20.0, "inicial": 0, "sed": 8.0, "lleno": 24, "campamento": false, "vida": 2.0},   ## se corta en días: la quesería la vuelve queso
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

## Lo que se arruina a la intemperie (10-dic, decisión del usuario; los "exposed goods" de Manor Lords): lo que no es
## comida y no aguanta el agua, en una pila SIN techo, se va perdiendo mientras llueve, está mojado o nieva (en seco,
## nada; el calor y el frío no cuentan). Con la pila del todo mojada se pierde la mitad cada EXPOSED_HALF_DAYS días
## mojados; con menos agua, en proporción. Lo de techo (el granero, el almacén, el puesto de paños) no; lo que dura
## afuera (madera, piedra, leña, arcilla, mineral, tejas, lingote), tampoco. No usa `vida`: eso lo pudriría también
## bajo techo y en seco, y la gente del almacén lo apuraría como comida (Storage.urgency). PROPUESTOS
const EXPOSED := ["tablones", "piel", "abrigo", "tela", "ropa", "zapatos", "lino", "harina", "sal", "hierbas", "arco", "flechas", "carbon"]
const EXPOSED_HALF_DAYS: float = 10.0

## ¿Se arruina a la intemperie? (puro)
static func is_exposed(kind: String) -> bool:
	return kind in EXPOSED

## El agua que le llega a lo que está a la intemperie (puro, 0 … 1): lo mayor entre lo que llueve, lo mojado y lo que
## nieva. `w`: Climate.weather_of; `wetness`: WeatherState.wetness, que sigue solo a la lluvia (nevando, la lluvia es 0).
static func exposed_wet(w: Dictionary, wetness: float) -> float:
	return clampf(maxf(maxf(float(w.get("rain", 0.0)), float(w.get("snowfall", 0.0))), wetness), 0.0, 1.0)

## Cuántas de `n` de `kind` se arruinan por día a la intemperie con este `wet` (0 … 1: lo que llueve, lo mojado o lo
## que nieva, lo mayor). Puro; 0 si no se arruina o si está seco.
static func exposed_per_day(kind: String, n: int, wet: float) -> float:
	if n <= 0 or wet <= 0.0 or not is_exposed(kind): return 0.0
	return float(n) * log(2.0) / EXPOSED_HALF_DAYS * clampf(wet, 0.0, 1.0)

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
	"mineral": {"nombre": "mineral de hierro", "uno": "un trozo de mineral de hierro", "varios": "trozos de mineral de hierro", "lleno": 16, "campamento": false},   ## 7-dic: de la mina (su pila es la de ella); lo funde el horno de metales
	"lingote": {"nombre": "lingotes de hierro", "uno": "un lingote de hierro", "varios": "lingotes de hierro", "lleno": 12, "campamento": false},   ## 7-dic: del horno de metales; hoy no lo usa nadie (la herrería, después)
	"carbon": {"nombre": "carbón", "uno": "una bolsa de carbón", "varios": "bolsas de carbón", "lleno": 16, "campamento": false},   ## 7-dic: sale de la carbonera (su pila es la de ella) y se quema en las casas como CHARCOAL_HEAT atados de leña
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
	## La arquería (7-dic, Archery): sus pilas son las de ella y las de la cabaña del cazador. Sin pila en el campamento (el
	## campamento de las partidas guardadas no cambia): los 2 arcos y las 24 flechas del naufragio (SHIPWRECK_GEAR) quedan
	## en los baúles hasta que se termina la primera cabaña del cazador
	"arco": {"nombre": "arcos", "uno": "un arco", "varios": "arcos", "lleno": 6, "campamento": false},
	"flechas": {"nombre": "flechas", "uno": "una flecha", "varios": "flechas", "lleno": 60, "campamento": false},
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
## El carbón (7-dic, pedido del usuario; docs/referencias/prompt_carbonera.md): el realista. La carbonera saca una
## bolsa de cada dos atados (no gana calor) y una bolsa calienta como CHARCOAL_HEAT atados: el que lo lleva a su casa
## lleva el doble de calor por viaje, y la casa guarda el doble (el tope de la casa es de bultos: HOME_FIREWOOD entre
## atados y bolsas). En la casa se quema primero la leña. Lo que se cuenta para decidir (cuánto le queda, cuándo ir
## a buscar) es el CALOR (Sites.heat_of), en atados de leña. PROPUESTO.
const CHARCOAL_HEAT: float = 2.0
## Los arcos y las flechas que trajo el barco (7-dic, Archery): van a la primera cabaña del cazador que se termina.
const SHIPWRECK_GEAR := {"arco": 2, "flechas": 24}
## Cuánto calienta un bulto de `kind` ("leña" o "carbon"), en atados de leña.
static func fuel_heat(kind: String) -> float:
	return CHARCOAL_HEAT if kind == "carbon" else 1.0
## ¿Es algo que se quema en las casas?
static func is_fuel(kind: String) -> bool:
	return kind == "leña" or kind == "carbon"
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
## El granero (paso 10c; desde 5.35 con sus despenseros, como el almacén: src/work/storage.gd): lo traen
## de a GRANARY_CARRY a mano (una bolsa al hombro: people_view lo dibuja en saco). Bajo techo, como la
## despensa (HOME_ROT).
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
const GRANARY_CARRY: int = 6
## El pozo que pone el jugador (paso 10c): solo donde el agua de abajo (SoilPlanner, "groundwater")
## llega a WELL_MIN_WATER y no es salobre (SoilPlanner.BRACKISH).
const WELL_MIN_WATER: float = 0.3
## El agua de la casa (paso 10b): hasta HOME_WATER tragos; con HOME_WATER_LOW o menos, uno de la
## casa trae un balde (WATER_CARRY tragos) del pozo o de un lago dulce; llenarlo tarda FILL_S.
const HOME_WATER: int = 6
const HOME_WATER_LOW: int = 2
const WATER_CARRY: int = 4
## Guardar para el invierno (5.30, pedido del usuario): desde STOCK_UP_SEASON (el otoño) la casa llena la
## despensa y el agua hasta el tope (sale con lugar para una carga entera, no recién con HOME_*_LOW) y
## guarda de más: la despensa por WINTER_FOOD_MULT y las tinas por WINTER_WATER_MULT. Así llega al frío con
## comida y agua adentro y no tiene que salir a buscarlas helada. No cambia lo que rinde ni lo que se come.
const STOCK_UP_SEASON: int = 2        ## otoño (0 primavera … 3 invierno); vale también en invierno
const WINTER_FOOD_MULT: float = 1.5   ## la choza: 12 → 18 raciones
const WINTER_WATER_MULT: float = 2.0  ## 6 → 12 tragos
const FILL_S: float = 5.4
## Vivir cerca del trabajo (paso 10c; Homes): de casa en casa se muda solo si le ahorra MOVE_GAIN m
## de camino a su lugar de todos los días (o si, cambiando con otro, entre los dos ahorran eso); de
## la carpa a una casa, en primavera y verano si la casa no le suma más de HOME_REACH_WARM m comparado con su carpa (30 m
## son una hora de camino), y en otoño e invierno a cualquiera (Homes.reach_for, 7-dic). HOME_REACH es el límite de
## Homes.plan cuando no se le da la estación (las pruebas). El que duerme a más de NEIGHBOR_M m del campamento vive aparte: no va a
## la plaza y espera en su casa.
const MOVE_GAIN: float = 40.0
## El del puesto parado ayuda a levantar las casas (5-dic) solo hasta tanto de donde está (su puesto): más lejos no
## vuelve a dormir ni a trabajar (la auditoría del 7-dic). PROPUESTO.
const IDLE_HELP_M: float = 70.0
const HOME_REACH: float = 60.0
const HOME_REACH_WARM: float = 25.0   ## en primavera y verano (Homes.reach_for, la auditoría del 7-dic). PROPUESTO
const NEIGHBOR_M: float = 60.0
## Lo de una pila a menos de esto del campamento se come sentado en el campamento; más lejos, al lado de la pila (la
## auditoría del 7-dic: con NEIGHBOR_M, el cazador agarró la carne en su cabaña a 57 m y caminó cuatro horas y media
## de noche para sentarse a comerla en el campamento, y llegó con el hambre en 0).
const CAMP_TABLE_M: float = 25.0
## Por variedad no se va a comer lo que dura más lejos que esto; lo que se pudre pronto, sí (si no, se pierde:
## sonda_pudre). PROPUESTO
const MEAL_FAR_M: float = 70.0
## La despensa y el agua de la casa se llenan solo de lo que queda a menos de esto de la puerta (la auditoría del
## 7-dic: desde una choza en la costa eran viajes de 8 a 15 horas y la saladera no trabajaba). PROPUESTO
const HOME_STOCK_M: float = 70.0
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
## Los puestos con tope (9-dic, el usuario, como Manor Lords): con su pila llena (Crafts.FULL, 24: el mismo de los
## talleres, la carbonera y los corrales, que ya lo tenían) dejan de juntar hasta que se la lleven (Decider.full_pile_why).
## Su pila es la primera de su edificio. La granja no: la cosecha no espera. La curandera tiene el suyo (Healing.HERBS_CAP).
## La leñera no: su meta de leña para el invierno (Sites.firewood_goal, 13 por casa más 6) ya la para, y con 24 en su pila
## no llegaba a la reserva del invierno (el revisor del 9-dic).
const CAPPED_JOBS := ["pescador", "recolectora", "cazador", "lenador", "salina", "saladero"]
## En invierno sale un tercio del pescado (el usuario, 9-dic: "en invierno se produce mucho menos"): cada pesca da esto
## en vez de HARVEST.pesca.n (3), y tarda lo mismo que en verano. Antes era tardar 1,35 veces más; con el triple de
## tiempo el pescador pasaba 3 a 5 horas sentado al frío por pesca y el corte del frío lo cortaba (el revisor del 9-dic).
const FISH_WINTER_N: int = 1
## La pesca se agota (10-dic, decisión del usuario; Farthest Frontier: pescar de más en el mismo lugar deja sin peces).
## Cada lugar de pesca tiene estos peces; cada pesca resta lo que da y se reponen de a poco, todos los días. En cero no se
## pesca ahí hasta que vuelvan (Harvest.fish_left). Números PROPUESTOS (los decide el usuario).
const FISH_STOCK: float = 20.0
const FISH_REGEN_DAY: float = 2.0
const BERRY_REGROW_DAYS: int = 7   ## una estación
const BERRY_TENDED_DAYS: int = 3   ## la que junta la recolectora en su oficio (la cuida y la poda): la auditoría del 7-dic, cerca del pueblo hay de 5 a 12 matas y con 7 días dos recolectores sacaban 2 a 4 bayas por día. PROPUESTO
const DROP_S: float = 2.4          ## dejar lo que trae en la pila
const PLANT_S: float = 8.0         ## plantar un retoño en un lugar talado (replantar, Harvest.plant)
const MEALS_REMEMBERED: int = 6    ## las últimas comidas que cuentan para la variedad

## Las necesidades: 0 (nada) … 100 (lleno, tomado, descansado).
const NEED_MAX: float = 100.0
const SATIETY_PER_HOUR: float = 3.5     ## lo que baja la saciedad por hora de juego
const THIRST_PER_HOUR: float = 3.0      ## lo que baja la hidratación (era 4; 6-dic, decisión del usuario: un trago lleno a la mañana alcanza para el día de trabajo; el agua no toca el equilibrio de la comida)
const TIRE_PER_HOUR: float = 5.0        ## lo que baja el descanso despierto
const REST_PER_HOUR: float = 10.0       ## lo que sube durmiendo
const WALK_NEED_FACTOR: float = 1.3     ## caminando, hambre y sed bajan más rápido
const SLEEP_NEED_FACTOR: float = 0.5    ## durmiendo, más despacio
const DRINK: float = 45.0               ## lo que da un trago del pozo o del lago
## Comer y tomar hasta llenarse de una vez (6-dic, decisión del usuario, como Farthest Frontier: comer no corta el
## trabajo). Antes comían de a una ración (22 a 50) y quedaban entre 45 y 60: cuatro viajes por día y el cazador
## salía con el hambre a medio camino. Se come lo mismo, con la mitad de los viajes.
const MEAL_FULL: float = 75.0           ## después de una ración, si sigue por debajo, otra de donde la sacó
const MEAL_MAX: int = 3                 ## raciones de una sentada
const DRINK_FULL: float = 60.0          ## después de un trago, si sigue por debajo, otro
const DRINK_MAX: int = 2                ## tragos de una vez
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
const WARM_UP_MAX_S: float = 50.0  ## s de juego como mucho adentro calentándose (la carpa, la casa sin fuego)
## En su casa con fuego (8-dic, decidido por el usuario: "sí, aplicalo"): se queda hasta WARM_ENOUGH, no el rato fijo
## (Aldonza, friolenta, salía a −11 °C con el calor a 20–30 y se helaba antes de llegar al pozo, una y otra vez). Con sed
## o hambre fuertes y nada adentro, sale cuando tiene calor para ir y volver; nunca más de WARM_HEARTH_MAX ratos.
const WARM_TO_GO_OUT: float = 55.0   ## el calor para salir a buscar lo que falta (PROPUESTO)
const WARM_HEARTH_MAX: float = 4.0   ## ratos de WARM_UP_MAX_S como mucho junto al fuego (tope de seguridad)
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
const WAKE_REST: float = 85.0           ## se levanta con el descanso por encima de esto, a cualquier hora

## Cuánto tarda cada cosa (s de juego; 20 s son una hora de día).
const TAKE_S: float = 2.4               ## agarrar una ración de la pila
const EAT_S: float = 14.0               ## comerla
const EAT_MORE_S: float = 3.5           ## la segunda o tercera de la misma sentada (6-dic): ya sentado y con la comida en la mano; a 14 cada una, dos manzanas de noche eran dos horas y media (sonda de la choza)
const PULL_S: float = 4.8               ## subir el balde del pozo (la animación entera)
const SIP_S: float = 3.0                ## tomar
## Las horas de comer: dan ganas. La cena termina antes de que oscurezca: de noche una hora de
## juego son 9 s y no 20, así que todo lo que se hace de noche dura el doble de horas (una cena
## que empezaba a las 20 terminaba a las 23; la sonda del 2-dic).
const MEAL_HOURS := [[6.5, 8.0], [12.0, 13.5], [17.5, 19.0]]
const EVENING := [17.5, 19.5]           ## al atardecer también toman agua; y es la hora de la plaza (8.2)
const PLAZA_RING: float = 2.4           ## la ronda de la plaza, alrededor del centro del campamento
const PLAZA_RING_OUT: float = 3.8       ## la segunda ronda (de 16), cuando son más de diez
const PLAZA_FREE: float = 4.8           ## hasta acá no se construye: la plaza queda libre
const PLAZA_SCORE: float = 0.45         ## juntarse al atardecer: le gana a esperar
const PLAZA_SOCIABLE: float = 0.14      ## el sociable, más
const EVENING_WORK: float = 0.7         ## al atardecer el trabajo pesa menos (salvo al trabajador)
## El descanso sin cama obligatoria (decisión del usuario, 7-dic, como Manor Lords y Farthest Frontier: nadie se va a
## dormir porque sea de noche). Se duerme cuando el descanso baja de SLEEP_AT, a cualquier hora: en su cama si le queda
## a BED_NEAR_M o menos (o si hace frío: dormir afuera con frío mata), si no donde esté, y en el suelo el descanso sube
## GROUND_REST de lo que sube en una cama. PROPUESTOS.
const SLEEP_AT: float = 25.0
const BED_NEAR_M: float = 45.0
const GROUND_REST: float = 0.8
