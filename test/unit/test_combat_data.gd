extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_combat_data.gd — Tests del sistema de combate
##  Armas, armaduras, cálculos de daño, unlocks
## ═══════════════════════════════════════════════════════════


# ═══ WEAPONS CATALOG ═══

func test_all_weapons_have_required_fields() -> void:
	var required: Array = ["name", "icon", "damage", "attack_speed", "range", "knockback", "unlock", "cost"]
	for wid in CombatData.WEAPONS:
		var w: Dictionary = CombatData.WEAPONS[wid]
		for field in required:
			assert_has(w, field, "Arma '%s' debe tener campo '%s'" % [wid, field])


func test_fists_always_available() -> void:
	var fists: Dictionary = CombatData.WEAPONS["fists"]
	assert_eq(fists["unlock"], "", "Puños no deben requerir edificio")
	assert_eq(fists["cost"].size(), 0, "Puños deben ser gratis")


func test_weapon_damage_positive() -> void:
	for wid in CombatData.WEAPONS:
		var dmg: float = CombatData.WEAPONS[wid]["damage"]
		assert_gt(dmg, 0.0, "Arma '%s' debe tener daño positivo" % wid)


func test_weapon_range_positive() -> void:
	for wid in CombatData.WEAPONS:
		var r: float = CombatData.WEAPONS[wid]["range"]
		assert_gt(r, 0.0, "Arma '%s' debe tener rango positivo" % wid)


func test_sword_stronger_than_fists() -> void:
	var fist_dmg: float = CombatData.WEAPONS["fists"]["damage"]
	var sword_dmg: float = CombatData.WEAPONS["sword"]["damage"]
	assert_gt(sword_dmg, fist_dmg, "Espada debe hacer más daño que puños")


func test_bow_is_ranged() -> void:
	assert_true(CombatData.is_ranged("bow"), "Arco debe ser ranged")
	assert_false(CombatData.is_ranged("sword"), "Espada NO debe ser ranged")
	assert_false(CombatData.is_ranged("fists"), "Puños NO deben ser ranged")


# ═══ ARMORS CATALOG ═══

func test_all_armors_have_required_fields() -> void:
	var required: Array = ["name", "icon", "defense", "speed_penalty", "unlock", "cost"]
	for aid in CombatData.ARMORS:
		var a: Dictionary = CombatData.ARMORS[aid]
		for field in required:
			assert_has(a, field, "Armadura '%s' debe tener campo '%s'" % [aid, field])


func test_none_armor_no_penalty() -> void:
	var none: Dictionary = CombatData.ARMORS["none"]
	assert_eq(none["defense"], 0.0, "Sin armadura = 0 defensa")
	assert_eq(none["speed_penalty"], 0.0, "Sin armadura = sin penalización")


func test_chainmail_better_than_leather() -> void:
	var leather_def: float = CombatData.ARMORS["leather"]["defense"]
	var chain_def: float = CombatData.ARMORS["chainmail"]["defense"]
	assert_gt(chain_def, leather_def, "Cota de malla > cuero en defensa")


func test_heavier_armor_more_penalty() -> void:
	var leather_pen: float = CombatData.ARMORS["leather"]["speed_penalty"]
	var chain_pen: float = CombatData.ARMORS["chainmail"]["speed_penalty"]
	assert_gt(chain_pen, leather_pen, "Cota de malla debe ser más lenta que cuero")


# ═══ DAMAGE CALCULATION ═══

func test_minimum_damage_is_one() -> void:
	# Puños (3 dmg) vs chainmail (7 def) → debe ser mínimo 1
	# Pero tiene variación ±20%, así que esperamos >= 1
	for i in range(20):
		var dmg: float = CombatData.calculate_damage("fists", "chainmail")
		assert_gte(dmg, 1.0, "Daño mínimo debe ser 1.0 (iteración %d)" % i)


func test_critical_doubles_base() -> void:
	# Con muchas iteraciones, el promedio con crítico debe ser ~2x el promedio sin
	var sum_normal: float = 0.0
	var sum_crit: float = 0.0
	var iters: int = 100
	for i in range(iters):
		sum_normal += CombatData.calculate_damage("sword", "none", false)
		sum_crit += CombatData.calculate_damage("sword", "none", true)
	var avg_normal: float = sum_normal / iters
	var avg_crit: float = sum_crit / iters
	assert_gt(avg_crit, avg_normal * 1.5, "Crítico debería ser ~2x el daño normal")


func test_armor_reduces_damage() -> void:
	var sum_no_armor: float = 0.0
	var sum_leather: float = 0.0
	var iters: int = 50
	for i in range(iters):
		sum_no_armor += CombatData.calculate_damage("spear", "none")
		sum_leather += CombatData.calculate_damage("spear", "leather")
	assert_gt(sum_no_armor, sum_leather, "Armadura debe reducir daño")


# ═══ ATTACK COOLDOWN ═══

func test_attack_cooldown_fists() -> void:
	var cd: float = CombatData.get_attack_cooldown("fists")
	assert_eq(cd, 1.0, "Puños: 1 golpe/seg = 1.0s cooldown")


func test_attack_cooldown_bow() -> void:
	var cd: float = CombatData.get_attack_cooldown("bow")
	assert_eq(cd, 2.0, "Arco: 0.5 ataques/seg = 2.0s cooldown")


# ═══ WEAPON RANGE ═══

func test_get_weapon_range() -> void:
	assert_eq(CombatData.get_weapon_range("fists"), 1.5)
	assert_eq(CombatData.get_weapon_range("bow"), 18.0)
	assert_eq(CombatData.get_weapon_range("spear"), 3.5)


func test_invalid_weapon_falls_back_to_fists() -> void:
	var r: float = CombatData.get_weapon_range("laser_gun")
	assert_eq(r, 1.5, "Arma inválida debe caer a puños (1.5 range)")


# ═══ SPEED MULTIPLIER ═══

func test_speed_no_armor() -> void:
	assert_eq(CombatData.get_speed_multiplier("none"), 1.0)


func test_speed_leather() -> void:
	assert_almost_eq(CombatData.get_speed_multiplier("leather"), 0.95, 0.01)


func test_speed_chainmail() -> void:
	assert_almost_eq(CombatData.get_speed_multiplier("chainmail"), 0.85, 0.01)


# ═══ UNLOCKS ═══

func test_available_weapons_no_buildings() -> void:
	var available: Array[String] = CombatData.get_available_weapons([])
	assert_has(available, "fists", "Puños siempre disponibles")
	assert_has(available, "club", "Garrote siempre disponible")
	assert_does_not_have(available, "spear", "Lanza requiere cuartel")
	assert_does_not_have(available, "sword", "Espada requiere herrería")


func test_available_weapons_with_barracks() -> void:
	var available: Array[String] = CombatData.get_available_weapons(["barracks"])
	assert_has(available, "spear", "Lanza disponible con cuartel")
	assert_has(available, "bow", "Arco disponible con cuartel")
	assert_does_not_have(available, "sword", "Espada aún requiere herrería")


func test_available_armors_no_buildings() -> void:
	var available: Array[String] = CombatData.get_available_armors([])
	assert_has(available, "none", "Sin armadura siempre disponible")
	assert_does_not_have(available, "leather", "Cuero requiere cuartel")


func test_available_armors_with_barracks() -> void:
	var available: Array[String] = CombatData.get_available_armors(["barracks"])
	assert_has(available, "leather", "Cuero disponible con cuartel")
	assert_does_not_have(available, "chainmail", "Cota requiere herrería")


# ═══ BEST WEAPON/ARMOR ═══

func test_best_weapon_no_buildings() -> void:
	var best: String = CombatData.get_best_weapon([])
	assert_eq(best, "club", "Mejor arma sin edificios = garrote (6 dmg vs 3 de puños)")


func test_best_weapon_with_barracks() -> void:
	var best: String = CombatData.get_best_weapon(["barracks"])
	assert_eq(best, "bow", "Mejor arma con cuartel = arco (12 dmg)")


func test_best_armor_with_blacksmith() -> void:
	var best: String = CombatData.get_best_armor(["barracks", "blacksmith"])
	assert_eq(best, "chainmail", "Mejor armadura con herrería = cota de malla")


# ═══ NAMES ═══

func test_weapon_names() -> void:
	assert_eq(CombatData.get_weapon_name("fists"), "Puños")
	assert_eq(CombatData.get_weapon_name("sword"), "Espada")


func test_armor_names() -> void:
	assert_eq(CombatData.get_armor_name("none"), "Sin armadura")
	assert_eq(CombatData.get_armor_name("chainmail"), "Cota de malla")
