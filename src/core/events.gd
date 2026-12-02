extends Node
## Bus de eventos del juego (autoload "Events").
##
## Lo que un módulo avisa a los demás sin conocerlos. Se agregan señales a medida
## que llegan los módulos; ninguna se emite "por si acaso".

## Un aviso para el jugador. kind: "info", "success", "warning", "danger".
signal notify(text: String, kind: String)

## El mundo terminó de armarse (terreno, agua, vegetación, navegación).
signal world_ready()

func say(text: String, kind: String = "info") -> void:
	notify.emit(text, kind)
