class_name CombatData
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  CombatData.gd — Datos estáticos de armas, armaduras y combate
##  Fase 2, Paso 1: Fundamento del sistema de combate
## ═══════════════════════════════════════════════════════════


## ── ARMAS ──────────────────────────────────────────────────
## Cada arma define: damage, speed (ataques/seg), range (unidades),
## unlock (qué edificio se necesita), cost (recursos para fabricar)

const WEAPONS: Dictionary = {
	"fists": {
		"name": "Puños",
		"icon": "👊",
		"damage": 3.0,
		"attack_speed": 1.0,   # 1 golpe por segundo
		"range": 1.5,
		"knockback": 0.5,
		"unlock": "",          # Siempre disponible
		"cost": {},            # Gratis
	},
	"club": {
		"name": "Garrote",
		"icon": "🪵",
		"damage": 6.0,
		"attack_speed": 0.8,
		"range": 2.0,
		"knockback": 1.5,
		"unlock": "",          # Siempre disponible (madera básica)
		"cost": {"wood": 2},
	},

	"spear": {
		"name": "Lanza",
		"icon": "🔱",
		"damage": 10.0,
		"attack_speed": 0.7,
		"range": 3.5,          # Alcance largo
		"knockback": 2.0,
		"unlock": "barracks",  # Requiere cuartel
		"cost": {"wood": 3, "stone": 1},
	},
	"sword": {
		"name": "Espada",
		"icon": "⚔️",
		"damage": 14.0,
		"attack_speed": 0.9,
		"range": 2.0,
		"knockback": 1.0,
		"unlock": "blacksmith",  # Requiere herrería (Fase 3+)
		"cost": {"wood": 1, "stone": 5},
	},
	"bow": {
		"name": "Arco",
		"icon": "🏹",
		"damage": 12.0,
		"attack_speed": 0.5,
		"range": 18.0,         # Rango largo — proyectil
		"knockback": 0.3,
		"unlock": "barracks",  # Requiere cuartel
		"cost": {"wood": 4},
		"is_ranged": true,
		"projectile_speed": 25.0,
	},
}


## ── ARMADURAS ─────────────────────────────────────────────
## Cada armadura define: defense (daño reducido), speed_penalty (%)

const ARMORS: Dictionary = {
	"none": {
		"name": "Sin armadura",
		"icon": "👕",
		"defense": 0.0,
		"speed_penalty": 0.0,  # Sin penalización
		"unlock": "",
		"cost": {},
	},
	"leather": {
		"name": "Cuero",
		"icon": "🦺",
		"defense": 3.0,
		"speed_penalty": 0.05, # 5% más lento
		"unlock": "barracks",
		"cost": {"wood": 1},   # Simplificado (sin sistema de cuero aún)
	},
	"chainmail": {
		"name": "Cota de malla",
		"icon": "🛡️",
		"defense": 7.0,
		"speed_penalty": 0.15, # 15% más lento
		"unlock": "blacksmith",
		"cost": {"stone": 8},
	},
}


## ── CÁLCULOS DE COMBATE ───────────────────────────────────

static func calculate_damage(weapon_id: String, armor_id: String, is_critical: bool = false) -> float:
	"""Calcular daño final considerando arma del atacante y armadura del defensor."""
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	var armor: Dictionary = ARMORS.get(armor_id, ARMORS["none"])
	
	var base_damage: float = weapon["damage"]
	
	# Variación natural (±20%)
	base_damage *= randf_range(0.8, 1.2)
	
	# Crítico (doble daño)
	if is_critical:
		base_damage *= 2.0
	
	# Reducir por defensa
	var final_damage: float = maxf(base_damage - armor["defense"], 1.0)  # Mínimo 1 de daño
	
	return final_damage


static func get_attack_cooldown(weapon_id: String) -> float:
	"""Obtener el tiempo entre ataques para un arma."""
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	return 1.0 / weapon["attack_speed"]


static func get_weapon_range(weapon_id: String) -> float:
	"""Obtener el rango de un arma."""
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	return weapon["range"]


static func is_ranged(weapon_id: String) -> bool:
	"""¿El arma es a distancia (arco)?"""
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	return weapon.get("is_ranged", false)


static func get_speed_multiplier(armor_id: String) -> float:
	"""Obtener multiplicador de velocidad (armadura pesada = más lento)."""
	var armor: Dictionary = ARMORS.get(armor_id, ARMORS["none"])
	return 1.0 - armor["speed_penalty"]


static func get_weapon_name(weapon_id: String) -> String:
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	return weapon["name"]


static func get_armor_name(armor_id: String) -> String:
	var armor: Dictionary = ARMORS.get(armor_id, ARMORS["none"])
	return armor["name"]


## ── DESBLOQUEO ────────────────────────────────────────────

static func get_available_weapons(built_buildings: Array[String]) -> Array[String]:
	"""Obtener lista de armas disponibles según los edificios construidos."""
	var available: Array[String] = []
	for weapon_id in WEAPONS:
		var weapon: Dictionary = WEAPONS[weapon_id]
		var unlock: String = weapon["unlock"]
		if unlock.is_empty() or unlock in built_buildings:
			available.append(weapon_id)
	return available


static func get_available_armors(built_buildings: Array[String]) -> Array[String]:
	"""Obtener lista de armaduras disponibles según los edificios construidos."""
	var available: Array[String] = []
	for armor_id in ARMORS:
		var armor: Dictionary = ARMORS[armor_id]
		var unlock: String = armor["unlock"]
		if unlock.is_empty() or unlock in built_buildings:
			available.append(armor_id)
	return available


## ── BEST WEAPON (para auto-equipar) ──────────────────────

static func get_best_weapon(built_buildings: Array[String]) -> String:
	"""Obtener el arma más fuerte disponible."""
	var available := get_available_weapons(built_buildings)
	var best_id: String = "fists"
	var best_damage: float = 0.0
	for weapon_id in available:
		var dmg: float = WEAPONS[weapon_id]["damage"]
		if dmg > best_damage:
			best_damage = dmg
			best_id = weapon_id
	return best_id


static func get_best_armor(built_buildings: Array[String]) -> String:
	"""Obtener la mejor armadura disponible."""
	var available := get_available_armors(built_buildings)
	var best_id: String = "none"
	var best_def: float = -1.0
	for armor_id in available:
		var def: float = ARMORS[armor_id]["defense"]
		if def > best_def:
			best_def = def
			best_id = armor_id
	return best_id
