extends Node
## Registro de lo que está vivo en la partida (autoload "Game").
##
## Los módulos se registran acá al armarse y los demás los piden por nombre de
## variable, en vez de buscarlos por ruta de escena. Se limpia al salir de la partida.

var terrain: TerrainData = null      ## la isla (alturas, agua, pendientes)
var world: Node3D = null             ## la raíz del mundo 3D
var camera: Camera3D = null          ## la cámara del jugador
var seed: int = 0

func reset() -> void:
	terrain = null
	world = null
	camera = null
