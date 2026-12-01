extends GutTest
## Equipo de la milicia: se paga con lo que hay (CombatData.pick_affordable).

func test_sin_recursos_va_con_los_punos() -> void:
	assert_eq(CombatData.pick_affordable(CombatData.WEAPONS, "damage", ["barracks", "blacksmith"], {}, "fists"), "fists")

func test_con_madera_lleva_garrote_o_arco() -> void:
	var w := CombatData.pick_affordable(CombatData.WEAPONS, "damage", ["barracks"], {"wood": 10}, "fists")
	assert_true(w == "bow" or w == "club", "sin hierro: arco (si hay cuartel) o garrote")

func test_la_espada_necesita_herreria_y_lingotes() -> void:
	var sin_herreria := CombatData.pick_affordable(CombatData.WEAPONS, "damage", ["barracks"], {"wood": 10, "iron_ingot": 5}, "fists")
	assert_ne(sin_herreria, "sword")
	var con := CombatData.pick_affordable(CombatData.WEAPONS, "damage", ["barracks", "blacksmith"], {"wood": 10, "iron_ingot": 5}, "fists")
	assert_eq(con, "sword")

func test_la_armadura_de_cuero_cuesta_cuero() -> void:
	assert_eq(CombatData.pick_affordable(CombatData.ARMORS, "defense", ["barracks"], {"wood": 50}, "none"), "none")
	assert_eq(CombatData.pick_affordable(CombatData.ARMORS, "defense", ["barracks"], {"leather": 2}, "none"), "leather")
	assert_eq(CombatData.pick_affordable(CombatData.ARMORS, "defense", ["barracks", "blacksmith"], {"leather": 2, "iron_ingot": 4}, "none"), "chainmail")
