class_name CropDatabase
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  CropDatabase.gd — Catálogo data-driven de cultivos
##  Para agregar un nuevo cultivo: solo agregar una entrada aquí.
##  NO se necesita tocar ningún otro archivo.
##
##  Diseño: Farthest Frontier style — cada cultivo tiene temporadas
##  válidas, tiempos de crecimiento, y rendimiento base.
## ═══════════════════════════════════════════════════════════

## Categorías de rotación (alternar categorías da bonus)
const ROTATION_GRAIN: String = "grain"
const ROTATION_ROOT: String = "root"
const ROTATION_LEAFY: String = "leafy"
const ROTATION_FRUIT: String = "fruit"

## Bonus de rotación: si el cultivo anterior era de categoría diferente
const ROTATION_BONUS: float = 0.15  # +15% rendimiento

## Penalización de monocultivo: si se repite la misma categoría
const MONOCULTURE_PENALTY: float = 0.20  # -20% rendimiento

## ═══ CATÁLOGO DE CULTIVOS ═══
## Temporadas: 0=SPRING, 1=SUMMER, 2=AUTUMN, 3=WINTER (mapea a GameManager3D.Season)
## grow_days es INT — NUNCA float (previene off-by-one en ticks diarios)
## food_type mapea a FoodDatabase3D keys existentes

const CROPS: Dictionary = {
	"wheat": {
		"name": "Trigo",
		"icon": "🌾",
		"rotation_category": ROTATION_GRAIN,
		"seasons": [0, 1],             # SPRING, SUMMER
		"grow_days": 8,                # Días para crecer
		"yield_min": 4,                # Rendimiento mínimo
		"yield_max": 8,                # Rendimiento máximo
		"food_type": "wheat_grain",    # Key de FoodDatabase3D
		"water_need": 40,              # Umbral mínimo de humedad [0-100]
		"rot_days": 3,                 # Días después de "listo" antes de pudrirse
		"fertility_cost": 8,           # Fertilidad que consume del suelo
		"seed_cost": 1,                # Semillas para plantar
		"description": "Cereal básico. Se convierte en pan.",
		# Colores visuales por fase
		"color_seedling": Color(0.3, 0.55, 0.2),
		"color_growing":  Color(0.25, 0.6, 0.15),
		"color_ready":    Color(0.85, 0.75, 0.25),
		"color_rotten":   Color(0.35, 0.25, 0.15),
		# Escala visual del cultivo al estar listo (Y=altura)
		"visual_height": 0.5,
	},
	"carrot": {
		"name": "Zanahoria",
		"icon": "🥕",
		"rotation_category": ROTATION_ROOT,
		"seasons": [0, 1, 2],          # SPRING, SUMMER, AUTUMN
		"grow_days": 5,
		"yield_min": 3,
		"yield_max": 6,
		"food_type": "vegetable",
		"water_need": 50,
		"rot_days": 4,
		"fertility_cost": 5,
		"seed_cost": 1,
		"description": "Raíz nutritiva. Crece rápido.",
		"color_seedling": Color(0.2, 0.5, 0.15),
		"color_growing":  Color(0.15, 0.55, 0.1),
		"color_ready":    Color(0.9, 0.5, 0.15),
		"color_rotten":   Color(0.3, 0.2, 0.1),
		"visual_height": 0.25,
	},
	"cabbage": {
		"name": "Repollo",
		"icon": "🥬",
		"rotation_category": ROTATION_LEAFY,
		"seasons": [0, 2],             # SPRING, AUTUMN
		"grow_days": 6,
		"yield_min": 2,
		"yield_max": 5,
		"food_type": "vegetable",
		"water_need": 55,
		"rot_days": 5,
		"fertility_cost": 6,
		"seed_cost": 1,
		"description": "Hortaliza de hoja. Ideal para estofado.",
		"color_seedling": Color(0.25, 0.5, 0.2),
		"color_growing":  Color(0.2, 0.6, 0.25),
		"color_ready":    Color(0.3, 0.7, 0.3),
		"color_rotten":   Color(0.25, 0.2, 0.1),
		"visual_height": 0.3,
	},
	"pumpkin": {
		"name": "Calabaza",
		"icon": "🎃",
		"rotation_category": ROTATION_FRUIT,
		"seasons": [1, 2],             # SUMMER, AUTUMN
		"grow_days": 10,
		"yield_min": 1,
		"yield_max": 3,
		"food_type": "pumpkin_food",
		"water_need": 60,
		"rot_days": 6,
		"fertility_cost": 10,
		"seed_cost": 1,
		"description": "Fruto grande. Tarda en crecer pero rinde mucho.",
		"color_seedling": Color(0.2, 0.45, 0.15),
		"color_growing":  Color(0.3, 0.55, 0.1),
		"color_ready":    Color(0.9, 0.55, 0.1),
		"color_rotten":   Color(0.35, 0.2, 0.1),
		"visual_height": 0.35,
	},
}

## Inventario inicial de semillas (al empezar una nueva partida)
const STARTING_SEEDS: Dictionary = {
	"wheat": 8,
	"carrot": 6,
	"cabbage": 4,
	"pumpkin": 2,
}


## ═══ API PÚBLICA ═══

static func get_crop(crop_id: String) -> Dictionary:
	return CROPS.get(crop_id, {})

static func get_all_crop_ids() -> Array:
	return CROPS.keys()

static func get_plantable_crops(season: int) -> Array:
	"""Cultivos que se pueden plantar en la temporada actual."""
	var result: Array = []
	for key in CROPS:
		var crop: Dictionary = CROPS[key]
		if season in crop["seasons"]:
			result.append(key)
	return result

static func get_crop_name(crop_id: String) -> String:
	return CROPS.get(crop_id, {}).get("name", crop_id)

static func get_crop_icon(crop_id: String) -> String:
	return CROPS.get(crop_id, {}).get("icon", "🌱")

static func get_grow_days(crop_id: String) -> int:
	return CROPS.get(crop_id, {}).get("grow_days", 5)

static func get_rotation_category(crop_id: String) -> String:
	return CROPS.get(crop_id, {}).get("rotation_category", "")

static func calculate_rotation_bonus(current_category: String, previous_category: String) -> float:
	"""Calcular multiplicador de rendimiento por rotación.
	Retorna: 1.0 (sin bonus), 1.15 (rotación), 0.80 (monocultivo)."""
	if previous_category.is_empty():
		return 1.0  # Primera siembra, sin bonus ni penalización
	if current_category != previous_category:
		return 1.0 + ROTATION_BONUS
	return 1.0 - MONOCULTURE_PENALTY

static func is_valid_season(crop_id: String, season: int) -> bool:
	var crop: Dictionary = CROPS.get(crop_id, {})
	if crop.is_empty(): return false
	return season in crop.get("seasons", [])
