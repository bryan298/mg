class_name BuildingData3D
## ═══════════════════════════════════════════════════════════
##  BuildingData3D.gd — Catálogo de edificios
## ═══════════════════════════════════════════════════════════

const CATALOG: Dictionary = {
	"camp": {
		"name": "Campamento", "icon": "⛺", "cost": {},
		"provides": {"housing": 5}, "storage": {"wood": 30, "stone": 10},
		"color": Color(0.6, 0.4, 0.2), "workers": 0,
	},
	"house": {
		"name": "Casa", "icon": "🏠", "cost": {"wood": 10, "stone": 5},
		"provides": {"housing": 4}, "storage": {"food": 20, "water": 20, "wood": 10},
		"color": Color(0.9, 0.7, 0.4), "workers": 0,
	},
	"lumberjack": {
		"name": "Leñador", "icon": "🪓", "cost": {"wood": 8},
		"provides": {}, "storage": {"wood": 20},
		"color": Color(0.5, 0.3, 0.1), "workers": 1, "max_workers": 2, "max_count": 2,
		"work_radius": 16.0, "job_type": "lumberjack",
	},
	"well": {
		"name": "Pozo", "icon": "🪣", "cost": {"wood": 5, "stone": 10},
		"provides": {"water": 100}, "storage": {},
		"color": Color(0.3, 0.6, 0.9), "workers": 0,
	},
	"storehouse": {
		"name": "Almacén", "icon": "🏪", "cost": {"wood": 18, "stone": 8},
		"provides": {"storage": 100}, "storage": {"wood": 1500, "stone": 1500},
		"color": Color(0.7, 0.5, 0.3), "workers": 1, "max_workers": 2, "max_count": 2,
	},
	"granary": {
		"name": "Granero", "icon": "🌾", "cost": {"wood": 15, "stone": 5},
		"provides": {"food_storage": 40}, "storage": {},
		"color": Color(0.8, 0.7, 0.3), "workers": 0,
	},
	"forager": {
		"name": "Recolector", "icon": "🫐", "cost": {"wood": 6, "stone": 2},
		"provides": {}, "storage": {"food": 30},
		"color": Color(0.35, 0.55, 0.25), "workers": 1, "max_workers": 2, "max_count": 2,
		"work_radius": 20.0, "job_type": "forager",
	},
	"farm": {
		"name": "Granja", "icon": "🌾", "cost": {"wood": 12, "stone": 4},
		"provides": {}, "storage": {"food": 40},
		"color": Color(0.55, 0.4, 0.15), "workers": 1, "max_workers": 3, "max_count": 3,
		"work_radius": 10.0, "job_type": "farmer",
		"farm_size_x": 4, "farm_size_z": 4,
	},
	"road": {
		"name": "Camino", "icon": "🛤️", "cost": {},
		"provides": {}, "storage": {},
		"color": Color(0.55, 0.38, 0.18), "workers": 0,
	},
}

static func get_building(btype: String) -> Dictionary:
	return CATALOG.get(btype, {})

static func get_buildable() -> Array:
	"""Edificios que el jugador puede construir (excluye camp)."""
	var result: Array = []
	for key in CATALOG:
		if key == "camp": continue
		result.append(key)
	return result
