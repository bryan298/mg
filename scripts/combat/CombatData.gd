class_name CombatData
extends RefCounted

const WEAPONS: Dictionary = {
	"fists": {
		"name": "Puños",
		"icon": "👊",
		"damage": 3.0,
		"attack_speed": 1.0,
		"range": 1.5,
		"knockback": 0.5,
		"unlock": "",
		"cost": {},
	},
	"club": {
		"name": "Garrote",
		"icon": "🪵",
		"damage": 6.0,
		"attack_speed": 0.8,
		"range": 2.0,
		"knockback": 1.5,
		"unlock": "",
		"cost": {"wood": 2},
	},

	"spear": {
		"name": "Lanza",
		"icon": "🔱",
		"damage": 10.0,
		"attack_speed": 0.7,
		"range": 3.5,
		"knockback": 2.0,
		"unlock": "barracks",
		"cost": {"wood": 3, "iron_ingot": 1},
	},
	"sword": {
		"name": "Espada",
		"icon": "⚔️",
		"damage": 14.0,
		"attack_speed": 0.9,
		"range": 2.0,
		"knockback": 1.0,
		"unlock": "blacksmith",
		"cost": {"iron_ingot": 2, "wood": 1},
	},
	## Salmar: acero de sal-de-luz (decreto "Acero de sal" del Consejo).
	"salt_sword": {
		"name": "Espada de sal",
		"icon": "✨",
		"damage": 22.0,
		"attack_speed": 1.0,
		"range": 2.0,
		"knockback": 1.4,
		"unlock": "salt_steel",
		"cost": {"salt_steel": 1},
	},
	"bow": {
		"name": "Arco",
		"icon": "🏹",
		"damage": 12.0,
		"attack_speed": 0.5,
		"range": 18.0,
		"knockback": 0.3,
		"unlock": "barracks",
		"cost": {"wood": 4},
		"is_ranged": true,
		"projectile_speed": 25.0,
	},
}

const ARMORS: Dictionary = {
	"none": {
		"name": "Sin armadura",
		"icon": "👕",
		"defense": 0.0,
		"speed_penalty": 0.0,
		"unlock": "",
		"cost": {},
	},
	"leather": {
		"name": "Cuero",
		"icon": "🦺",
		"defense": 3.0,
		"speed_penalty": 0.05,
		"unlock": "barracks",
		"cost": {"leather": 2},
	},
	"chainmail": {
		"name": "Cota de malla",
		"icon": "🛡️",
		"defense": 7.0,
		"speed_penalty": 0.15,
		"unlock": "blacksmith",
		"cost": {"iron_ingot": 4},
	},
	## Como en Farthest Frontier: el tercer escalón, para el séquito.
	"plate": {
		"name": "Armadura de placas",
		"icon": "⚔️",
		"defense": 12.0,
		"speed_penalty": 0.25,
		"unlock": "blacksmith",
		"cost": {"iron_ingot": 8},
	},
}

static func calculate_damage(weapon_id: String, armor_id: String, is_critical: bool = false) -> float:
	"""Daño BRUTO del arma. La armadura del defensor la resta su take_damage() una sola vez
	(restarla también acá dejaba casi todo golpe en 1)."""
	var weapon: Dictionary = WEAPONS.get(weapon_id, WEAPONS["fists"])
	var _armor_id_unused: String = armor_id
	
	var base_damage: float = weapon["damage"]
	
	base_damage *= randf_range(0.8, 1.2)
	
	if is_critical:
		base_damage *= 2.0
	
	var final_damage: float = maxf(base_damage, 1.0)
	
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


## ── Equipar pagando ─────────────────────────────────────────────────────────
## Antes el mejor equipo desbloqueado salía gratis: el costo de cada pieza no se
## cobraba nunca (salvo el acero de sal) y el cuero o los lingotes no servían para
## defenderse. Ahora el miliciano lleva lo mejor que la aldea PUEDE PAGAR.

## ¿Alcanzan los recursos para este costo?
static func can_afford(cost: Dictionary, have: Dictionary) -> bool:
	for k in cost:
		if int(have.get(k, 0)) < int(cost[k]):
			return false
	return true

## La mejor pieza de `table` (WEAPONS o ARMORS) desbloqueada y pagable.
## `stat` es "damage" o "defense". `fallback` es la que no cuesta nada.
static func pick_affordable(table: Dictionary, stat: String, unlocked: Array, have: Dictionary, fallback: String) -> String:
	var best_id := fallback
	var best := -1.0
	for id in table:
		var it: Dictionary = table[id]
		var unlock: String = it.get("unlock", "")
		if not unlock.is_empty() and not unlock in unlocked: continue
		if not can_afford(it.get("cost", {}), have): continue
		var v: float = float(it.get(stat, 0.0))
		if v > best:
			best = v
			best_id = id
	return best_id
