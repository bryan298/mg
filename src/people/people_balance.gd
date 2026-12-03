class_name PeopleBalance
extends RefCounted
## Los números y catálogos de la gente (docs/ALDEANOS.md). Un solo lugar para balancear;
## lo que decide con ellos está en Person, Decider y PeopleSim.

## Edad (decisión B, aprobada el 2-dic): un año de juego (28 días) son 5 años de vida, así
## un chico se hace adulto dentro de una partida.
const LIFE_YEARS_PER_GAME_YEAR: float = 5.0
const ADULT_AGE: float = 14.0      ## desde acá trabaja, acarrea y puede ir a la milicia
const ELDER_AGE: float = 55.0      ## desde acá, el modelo de anciano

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
## medio día para trabajar (paso 9). Lo salvado (150 raciones) alcanza a los ocho ~9 días.

const CAMP_TENTS: int = 3          ## carpas del arranque (los ocho, de a tres por carpa)

## Lo que se salvó del naufragio, una pila por comida: [nombre, cuánto sacia, raciones al llegar,
## cuánto cambia la sed (el pescado salado da sed; las manzanas tienen agua)].
const FOODS := {
	"galleta": {"nombre": "galleta de barco", "sacia": 35.0, "inicial": 50, "sed": 0.0},
	"pescado": {"nombre": "pescado salado", "sacia": 45.0, "inicial": 40, "sed": -8.0},
	"queso": {"nombre": "queso", "sacia": 40.0, "inicial": 30, "sed": 0.0},
	"manzanas": {"nombre": "manzanas", "sacia": 25.0, "inicial": 30, "sed": 6.0},
	"bayas": {"nombre": "bayas", "sacia": 22.0, "inicial": 0, "sed": 4.0, "lleno": 24},   ## las que se cosechan (9.1)
}

## Lo que no se come (paso 9.1): lo que se cosecha y se guarda en su pila del campamento.
## `lleno`: con cuántas la pila se ve entera (las que arrancan vacías crecen hasta ese tamaño).
const ITEMS := {
	"madera": {"nombre": "troncos", "lleno": 12},
	"piedra": {"nombre": "piedras", "lleno": 12},
}

## Cosechar (paso 9.1, la herramienta de Farthest Frontier): qué da cada cosa marcada, cuánto
## tarda (s de juego), con qué animación y cómo se dice. Los árboles y las rocas desaparecen;
## la mata de bayas queda y vuelve a dar en REGROW_DAYS días.
const HARVEST := {
	"arbol": {"da": "madera", "n": 1, "s": 14.0, "anim": "talar", "que": "tala un árbol"},
	"roca": {"da": "piedra", "n": 1, "s": 12.0, "anim": "talar", "que": "pica una roca"},
	"bayas": {"da": "bayas", "n": 4, "s": 4.8, "anim": "Take_2", "que": "junta bayas"},
}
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
const WARM_ENOUGH: float = 85.0    ## se queda adentro hasta tener esto (o hasta WARM_UP_MAX_S)
const WARM_UP_MAX_S: float = 50.0  ## s de juego como mucho adentro calentándose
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
const EVENING := [17.5, 19.5]           ## antes de acostarse, también toman agua
const BEDTIME: float = 19.5             ## a la carpa con la última luz (caminar de noche cuesta el doble de horas)
const BEDTIME_LATE: float = 22.0        ## el noctámbulo
