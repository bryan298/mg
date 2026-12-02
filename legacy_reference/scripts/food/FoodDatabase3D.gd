extends RefCounted
class_name FoodDatabase3D

const CATEGORY_RAW: String = "raw"
const CATEGORY_COOKED: String = "cooked"
const CATEGORY_PRESERVED: String = "preserved"
const CATEGORY_GRAIN: String = "grain"
const CATEGORY_FORAGED: String = "foraged"

const SEASON_SPOIL_MULT: Dictionary = {
	0: 1.0,
	1: 1.5,
	2: 0.9,
	3: 0.4,
}

const FOODS: Dictionary = {
	"raw_meat": {
		"name": "Carne Cruda", "icon": "🥩", "category": CATEGORY_RAW,
		"nutrition": 40, "energy_bonus": 20, "health_bonus": -5,
		"happiness_bonus": -2, "spoil_days": 3, "spoil_days_stored": 8,
		"servings": 2, "requires_cooking": true, "cooked_version": "smoked_meat", "quality": 1,
	},

	"stew": {
		"name": "Estofado", "icon": "🍲", "category": CATEGORY_COOKED,
		"nutrition": 85, "energy_bonus": 50, "health_bonus": 10,
		"happiness_bonus": 12, "spoil_days": 4, "spoil_days_stored": 8,
		"servings": 3, "requires_cooking": false, "cooked_version": "", "quality": 4,
	},
	"bread": {
		"name": "Pan", "icon": "🍞", "category": CATEGORY_COOKED,
		"nutrition": 50, "energy_bonus": 30, "health_bonus": 3,
		"happiness_bonus": 5, "spoil_days": 5, "spoil_days_stored": 12,
		"servings": 2, "requires_cooking": false, "cooked_version": "", "quality": 2,
	},
	"berries": {
		"name": "Bayas", "icon": "🫐", "category": CATEGORY_FORAGED,
		"nutrition": 20, "energy_bonus": 10, "health_bonus": 3,
		"happiness_bonus": 4, "spoil_days": 4, "spoil_days_stored": 10,
		"servings": 1, "requires_cooking": false, "cooked_version": "", "quality": 2,
	},
	"apple": {
		"name": "Manzana", "icon": "🍎", "category": CATEGORY_FORAGED,
		"nutrition": 25, "energy_bonus": 15, "health_bonus": 5,
		"happiness_bonus": 5, "spoil_days": 8, "spoil_days_stored": 20,
		"servings": 1, "requires_cooking": false, "cooked_version": "", "quality": 2,
	},
	"vegetable": {
		"name": "Vegetales", "icon": "🥕", "category": CATEGORY_FORAGED,
		"nutrition": 30, "energy_bonus": 15, "health_bonus": 8,
		"happiness_bonus": 3, "spoil_days": 6, "spoil_days_stored": 18,
		"servings": 1, "requires_cooking": false, "cooked_version": "", "quality": 2,
	},
	"smoked_meat": {
		"name": "Carne Ahumada", "icon": "🥓", "category": CATEGORY_PRESERVED,
		"nutrition": 60, "energy_bonus": 35, "health_bonus": 3,
		"happiness_bonus": 6, "spoil_days": 20, "spoil_days_stored": 60,
		"servings": 2, "requires_cooking": false, "cooked_version": "", "quality": 3,
	},
	"wheat_grain": {
		"name": "Grano de Trigo", "icon": "🌾", "category": CATEGORY_GRAIN,
		"nutrition": 35, "energy_bonus": 20, "health_bonus": 2,
		"happiness_bonus": 3, "spoil_days": 15, "spoil_days_stored": 60,
		"servings": 1, "requires_cooking": true, "cooked_version": "bread", "quality": 2,
	},
	# Pescado fresco del pescador (FisherState). Se echa a perder rápido: la sal o el
	# ahumadero lo conservan.
	"fish": {
		"name": "Pescado", "icon": "🐟", "category": CATEGORY_RAW,
		"nutrition": 32, "energy_bonus": 15, "health_bonus": 3,
		"happiness_bonus": 2, "spoil_days": 2, "spoil_days_stored": 6,
		"servings": 1, "requires_cooking": false, "cooked_version": "smoked_meat", "quality": 2,
	},
	"pumpkin_food": {
		"name": "Calabaza", "icon": "🎃", "category": CATEGORY_FORAGED,
		"nutrition": 40, "energy_bonus": 25, "health_bonus": 5,
		"happiness_bonus": 6, "spoil_days": 12, "spoil_days_stored": 30,
		"servings": 2, "requires_cooking": false, "cooked_version": "stew", "quality": 3,
	},
	# Del ganado (Livestock): huevos de las gallinas y leche de vacas y cabras. La leche
	# dura poco: hay que tomarla o perderla.
	"egg": {
		"name": "Huevos", "icon": "🥚", "category": CATEGORY_FORAGED,
		"nutrition": 24, "energy_bonus": 12, "health_bonus": 4,
		"happiness_bonus": 4, "spoil_days": 8, "spoil_days_stored": 20,
		"servings": 1, "requires_cooking": false, "cooked_version": "stew", "quality": 2,
	},
	"milk": {
		"name": "Leche", "icon": "🥛", "category": CATEGORY_FORAGED,
		"nutrition": 20, "energy_bonus": 10, "health_bonus": 5,
		"happiness_bonus": 5, "spoil_days": 2, "spoil_days_stored": 5,
		"servings": 1, "requires_cooking": false, "cooked_version": "", "quality": 2,
	},
}

static func get_food(food_id: String) -> Dictionary:
	return FOODS.get(food_id, {})

static func is_raw(food_id: String) -> bool:
	return FOODS.get(food_id, {}).get("category", "") == CATEGORY_RAW

static func is_cooked(food_id: String) -> bool:
	return FOODS.get(food_id, {}).get("category", "") in [CATEGORY_COOKED, CATEGORY_PRESERVED]

static func is_edible_raw(food_id: String) -> bool:
	return not FOODS.get(food_id, {}).get("requires_cooking", false)

static func get_quality(food_id: String) -> int:
	return FOODS.get(food_id, {}).get("quality", 0)

static func get_cooked_version(food_id: String) -> String:
	return FOODS.get(food_id, {}).get("cooked_version", "")

static func get_variety_count(food_ids: Array) -> int:
	var categories: Dictionary = {}
	for fid in food_ids:
		var f: Dictionary = FOODS.get(fid, {})
		if not f.is_empty():
			categories[f.get("category", "")] = true
	return categories.size()
