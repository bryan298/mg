extends Node
## Registro de lo que está vivo en la partida (autoload "Game").
##
## Los módulos se registran acá al armarse y los demás los piden por nombre de
## variable, en vez de buscarlos por ruta de escena. Se limpia al salir de la partida.

var terrain: TerrainData = null      ## la isla (alturas, agua, pendientes)
var world: Node3D = null             ## la raíz del mundo 3D
var camera: Camera3D = null          ## la cámara del jugador
var weather: WeatherState = null     ## el clima de ahora (lo avanza el nodo Weather)
var people: People = null            ## la gente (datos; la simula PeopleSim)
var camp: Dictionary = {}            ## el campamento del arranque (CampPlanner.plan)
var stocks: Stocks = null            ## las pilas de comida (paso 8.1)
var harvest: Harvest = null          ## lo que se puede cosechar y lo marcado (paso 9.1)
var sites: Sites = null              ## las obras que puso el jugador (paso 9.2)
var seed: int = 0
## La partida a cargar cuando arranque la escena principal: {data, slot}. La deja SaveFlow
## antes de recargar la escena y la toma main.gd (`take_pending_load`) al armar el mundo:
## ese es el ÚNICO camino de carga (en el juego viejo había dos que competían).
var pending_load: Dictionary = {}
## La portada (8-dic, docs/referencias/inicio/inicio_1.jpg): la pone la escena de arranque (src/main/inicio.gd) y la
## mira main.gd al armar el mundo. Las sondas abren main.tscn directo: sin portada.
var show_title := false
## La semilla de la partida nueva que eligió el jugador en la portada (0: al azar o la de los argumentos).
var next_seed: int = 0

func take_pending_load() -> Dictionary:
	var p := pending_load
	pending_load = {}
	return p

func reset() -> void:
	terrain = null
	world = null
	camera = null
	weather = null
	people = null
	camp = {}
	stocks = null
	harvest = null
	sites = null
