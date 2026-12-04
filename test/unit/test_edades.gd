extends GutTest
## Las edades (paso 11.5·1, como Farthest Frontier): se trabaja desde los 16, el tamaño crece sin
## saltos, los ancianos se lastiman más en lo pesado y pueden morir de viejos (desde los 65).

func test_el_tamaño_crece_sin_saltos() -> void:
	assert_almost_eq(Person.age_scale(6.0), 0.6375, 0.001, "un chico de 6, dos tercios")
	assert_almost_eq(Person.age_scale(12.0), 0.855, 0.001)
	assert_almost_eq(Person.age_scale(PeopleBalance.ADULT_AGE), 1.0, 0.001, "adulto a los 16")
	assert_true(Person.age_scale(15.9) > 0.98, "y llega sin salto al modelo de adulto")
	var p := Person.new()
	p.born = Person.born_for(15.0, 1.0)
	assert_eq(p.stage(1.0), "nino", "a los 15 todavía no trabaja")

func test_morir_de_viejo() -> void:
	assert_eq(Person.old_age_chance(61.0, 28.0), 0.0, "Ilda (61) no corre riesgo el primer año")
	assert_eq(Person.old_age_chance(64.9, 1.0), 0.0)
	var c65 := Person.old_age_chance(65.0, 28.0)   # un año de juego son 5 de vida
	assert_almost_eq(c65, 1.0 - pow(0.97, 5.0), 0.0001, "a los 65, 3 % por año de vida")
	assert_true(Person.old_age_chance(75.0, 1.0) > Person.old_age_chance(70.0, 1.0), "más viejo, más chance")
	assert_true(Person.old_age_chance(85.0, 28.0) > 0.9, "a los 85, en un año de juego casi seguro")
	assert_eq(Person.old_age_chance(95.0, 0.0), 0.0)

func test_los_ancianos_se_lastiman_mas() -> void:
	assert_true(Person.elder_hurts("anciano", "madera", 0.01), "talando")
	assert_true(Person.elder_hurts("anciano", "piedra", 0.01), "picando")
	assert_true(Person.elder_hurts("anciano", "", 0.01), "construyendo")
	assert_false(Person.elder_hurts("anciano", "bayas", 0.01), "juntar bayas no es pesado")
	assert_false(Person.elder_hurts("adulto", "madera", 0.01), "un adulto, no")
	assert_false(Person.elder_hurts("anciano", "madera", 0.5), "y es una chance chica")

func test_el_aviso_de_vejez_es_tranquilo() -> void:
	assert_eq(Notices.icon_for("Ilda Corvo murió de vieja, a los 72 años.", "info").get_file(), "icon_cross_resource.png", "la cruz, no la advertencia")
	assert_eq(Notices.icon_for("Sancho murió (frío).", "danger").get_file(), "icon_warning_resource.png", "las otras muertes, alarmantes")
