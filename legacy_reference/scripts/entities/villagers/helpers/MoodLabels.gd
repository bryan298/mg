class_name MoodLabels
extends RefCounted
## Nombre legible de cada efecto de ánimo para el panel del aldeano. Antes se
## mostraba la clave interna ("edicto_raciones_escasas", "favorite_food").

const FIXED: Dictionary = {
	"favorite_food": "Su comida favorita",
	"good_variety": "Comida variada",
	"hambriento": "Hambre",
	"fiesta_cosecha": "Fiesta de la cosecha",
	"edicto_raciones_escasas": "Raciones escasas",
	"edicto_raciones_abundantes": "Raciones abundantes",
	"edicto_jornada_larga": "Jornada larga",
	"edicto_toque_de_queda": "Toque de queda",
	"edicto_leva": "Leva",
	"luto": "Luto en la aldea",
	"templo": "Templo de las mareas",
	"despedida": "Despedida en paz",
}

static func label(key: String) -> String:
	if FIXED.has(key): return FIXED[key]
	if key.begins_with("duelo_"): return "Duelo por " + key.substr(6)
	return key.replace("_", " ").capitalize()
