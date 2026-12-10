extends Node
## Bus de eventos del juego (autoload "Events").
##
## Lo que un módulo avisa a los demás sin conocerlos. Se agregan señales a medida
## que llegan los módulos; ninguna se emite "por si acaso".

## Un aviso para el jugador. kind: "info", "success", "warning", "danger".
signal notify(text: String, kind: String)

## El mundo terminó de armarse (terreno, agua, vegetación, navegación).
signal world_ready()

## Cambió el clima que domina (WeatherState.condition): "tormenta", "nevada", "lluvia",
## "vendaval", "niebla", "helada", "sequia" o "despejado". El estado entero está en Game.weather.
signal weather_changed(kind: String)

## Cayó un rayo (tormenta eléctrica). Lo dibuja LightningView; después, los incendios.
signal lightning_struck()

## Alguien de la aldea murió: quién y de qué ("lobos", "frío", "hambre"…). Lo escucharán la
## Crónica y los funerales (paso 11.5).
signal person_died(id: int, name: String, cause: String)

## Se guardó la partida en una ranura ("rapido", "auto", …). Ver SaveFlow.
signal game_saved(slot: String)

## Se cargó una partida: el mundo ya está armado y cada sistema con lo suyo.
signal game_loaded(slot: String)

## El mismo aviso con su lugar (Vector3.INF: sin lugar): un clic en el aviso o en el historial lleva la
## cámara ahí (la tanda del 10-dic). Lo escucha Notices; `notify` sigue igual para los que ya lo usan.
signal notify_at(text: String, kind: String, at: Vector3)

## `at`: dónde pasó (opcional), para que el aviso lleve la cámara al lugar.
func say(text: String, kind: String = "info", at: Vector3 = Vector3.INF) -> void:
	notify_at.emit(text, kind, at)
	notify.emit(text, kind)
