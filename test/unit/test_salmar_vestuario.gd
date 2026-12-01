extends GutTest
## Vestuario de los aldeanos (VillagerOutfit.look_for): la lógica, sin instanciar modelos.

func test_mismo_nombre_misma_ropa() -> void:
	# Al cargar la partida el aldeano se vuelve a vestir: tiene que salir igual.
	var a := VillagerOutfit.look_for("lumberjack", "male", "Ciro", false)
	var b := VillagerOutfit.look_for("lumberjack", "male", "Ciro", false)
	assert_eq(a, b)

func test_nombres_distintos_varian() -> void:
	var vistos := {}
	for nombre in ["Ana", "Bruno", "Celia", "Damián", "Eloy", "Fermina", "Gil", "Hilda", "Iván", "Juana"]:
		var l := VillagerOutfit.look_for("idle", "male", nombre, false)
		vistos["%s|%s|%s" % [l.tunic, l.pants, l.cap]] = true
	assert_gt(vistos.size(), 5, "diez aldeanos sin oficio no deberían vestir casi igual")

func test_el_campo_lleva_sombrero_de_paja() -> void:
	for job in ["farmer", "forager", "salter"]:
		assert_eq(VillagerOutfit.look_for(job, "male", "x", false).hat, "straw", job)

func test_milicia_y_vigia_llevan_capacete_y_azul() -> void:
	var m := VillagerOutfit.look_for("farmer", "male", "Dario", true)
	assert_eq(m.hat, "helmet", "la milicia se pone el capacete aunque sea campesino")
	assert_eq(m.tunic, "glasto", "túnica con los colores de Salmar")
	assert_eq(VillagerOutfit.look_for("watchman", "female", "Ines", false).hat, "helmet")

func test_mujer_falda_y_cofia() -> void:
	var f := VillagerOutfit.look_for("baker", "female", "Elvira", false)
	assert_true(f.female)
	assert_ne(f.skirt, "", "lleva falda")
	assert_true(f.cap in ["lino", "crudo"], "cofia de lino o lana cruda")
	assert_eq(VillagerOutfit.look_for("baker", "male", "Elvio", false).skirt, "")

func test_oficio_de_tunica_negra() -> void:
	# El herrero no sale de lino: las telas del oficio mandan.
	for nombre in ["a", "b", "c", "d", "e", "f"]:
		var l := VillagerOutfit.look_for("blacksmith", "male", nombre, false)
		assert_true(l.tunic in ["negro", "pardo"], l.tunic)

func test_todos_los_colores_existen() -> void:
	# Cada tela que puede salir tiene que estar en la paleta (si no, apply() rompe).
	for job in VillagerOutfit.JOB_LOOK.keys() + ["idle"]:
		for g in ["male", "female"]:
			for militia in [false, true]:
				var l := VillagerOutfit.look_for(job, g, job + g, militia)
				for key in ["tunic", "pants", "belt", "cap"]:
					assert_true(VillagerOutfit.CLOTH.has(l[key]), "%s/%s: %s" % [job, key, l[key]])
				if l.female:
					assert_true(VillagerOutfit.CLOTH.has(l.skirt), "falda " + l.skirt)

func test_cofia_clara_tambien_bajo_el_capacete() -> void:
	# La vigía lleva capacete, pero debajo sigue la cofia de lino o lana cruda (salía roja).
	for nombre in ["Ines", "Juana", "Lucia", "Marta"]:
		var l := VillagerOutfit.look_for("watchman", "female", nombre, false)
		assert_eq(l.hat, "helmet")
		assert_true(l.cap in ["lino", "crudo"], nombre + ": " + l.cap)

func test_delantal_solo_en_mujeres_y_de_la_paleta() -> void:
	var f := VillagerOutfit.look_for("baker", "female", "Elvira", false)
	assert_true(VillagerOutfit.CLOTH.has(f.apron), "delantal " + f.apron)
	assert_eq(VillagerOutfit.look_for("baker", "male", "Elvio", false).apron, "")

func test_modelos_de_aldeana_y_estaticos_existen() -> void:
	assert_true(ResourceLoader.exists(Villager3D.VILLAGER_MODEL_FEMALE), "aldeana con esqueleto")
	assert_true(ResourceLoader.exists("res://assets/characters/aldeano_estatico.glb"))
	assert_true(ResourceLoader.exists("res://assets/characters/aldeana_estatica.glb"))
