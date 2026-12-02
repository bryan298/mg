class_name BoatCatalog
## Catálogo estático de tipos de barco.
## Análogo a BuildingData3D pero para embarcaciones.
## Toda la data es inmutable — se copia antes de modificar (duplicate()).

const CATALOG: Dictionary = {
	"merchant_boat": {
		"name": "Barco Mercante",
		"icon": "⛵",
		## Materiales requeridos al muelle para construir
		"cost": {"planks": 40, "iron_ingot": 5, "tools": 3},
		## Segundos de trabajo en el astillero (reducible con más trabajadores)
		"build_time": 120.0,
		"max_crew": 20,
		## Unidades de cargo total (suma de todos los recursos)
		"cargo_capacity": 150,
		## Unidades/segundo navegando en el mapa
		"speed": 10.0,
		"hp": 150,
		"max_hp": 150,
		"can_trade": true,
		"can_fight": false,
		"description": "Transporta mercancías entre islas. Capacidad de carga elevada.",
	},
	"warship": {
		"name": "Barco de Guerra",
		"icon": "⚔️",
		"cost": {"planks": 80, "iron_ingot": 20, "tools": 10},
		"build_time": 240.0,
		"max_crew": 20,
		## Poco espacio de carga — lleva soldados, no mercancía
		"cargo_capacity": 20,
		"speed": 8.0,
		"hp": 350,
		"max_hp": 350,
		## Daño por salva de cañones
		"cannon_damage": 40,
		## Segundos entre disparos
		"cannon_reload_time": 8.0,
		"can_trade": false,
		"can_fight": true,
		"description": "Armado con cañones. Puede conquistar islas enemigas.",
	},
}

## Devuelve los datos de un tipo de barco. Retorna vacío si no existe.
static func get_boat(boat_type: String) -> Dictionary:
	return CATALOG.get(boat_type, {})

## Devuelve una copia segura de los datos (para modificar sin mutar el catálogo).
static func get_boat_copy(boat_type: String) -> Dictionary:
	return CATALOG.get(boat_type, {}).duplicate(true)

## Todos los tipos registrados.
static func get_all_types() -> Array[String]:
	var result: Array[String] = []
	for key in CATALOG:
		result.append(key)
	return result

## Verifica que un tipo sea válido.
static func is_valid(boat_type: String) -> bool:
	return CATALOG.has(boat_type)
