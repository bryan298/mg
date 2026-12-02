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
	# En el campo, casi siempre paja (alguno con capucha): ya no todos iguales.
	for job in ["farmer", "salter"]:
		var paja := 0
		for nombre in ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l"]:
			var h: String = VillagerOutfit.look_for(job, "male", nombre, false).hat
			assert_true(h in VillagerOutfit.JOB_LOOK[job].head, job + ": " + h)
			if h == "straw": paja += 1
		assert_gte(paja, 6, job + ": la mayoría con paja")

func test_ningun_hombre_con_el_gorro_de_lana() -> void:
	# El gorro de la malla se esconde siempre: cada aldeano lleva un tocado de época.
	for job in VillagerOutfit.JOB_LOOK.keys() + ["idle"]:
		for nombre in ["Ciro", "Lope", "Nuño", "Pelayo"]:
			var l := VillagerOutfit.look_for(job, "male", nombre, false)
			assert_true(l.hat in VillagerOutfit.HEADWEAR, "%s/%s: '%s'" % [job, nombre, l.hat])
			assert_true(VillagerOutfit.HAIR_COLORS.has(l.hair))
			assert_true(VillagerOutfit.CLOTH.has(l.hood) and VillagerOutfit.CLOTH.has(l.felt))

func test_variedad_de_tocados() -> void:
	var vistos := {}
	for nombre in ["Ana", "Bruno", "Celia", "Damián", "Eloy", "Fermina", "Gil", "Hilda", "Iván", "Juana", "Lope", "Mencía"]:
		vistos[VillagerOutfit.look_for("idle", "male", nombre, false).hat] = true
	assert_gte(vistos.size(), 3, "entre doce sin oficio hay al menos tres tocados distintos")

func test_contextura_propia() -> void:
	var a := VillagerOutfit.build_for("Ciro")
	assert_eq(a, VillagerOutfit.build_for("Ciro"), "la misma al cargar la partida")
	assert_between(a.y, 0.94, 1.06)
	assert_between(a.x, 0.92, 1.10)
	assert_eq(a.x, a.z)
	assert_ne(VillagerOutfit.build_for("Lope"), a)

func test_tocados_existen() -> void:
	for p in [VillagerOutfit.HAIR, VillagerOutfit.COIF, VillagerOutfit.HOOD, VillagerOutfit.FELT]:
		assert_true(ResourceLoader.exists(p), p)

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

func test_canas_solo_de_grandes() -> void:
	for nombre in ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p"]:
		assert_ne(VillagerOutfit.look_for("idle", "male", nombre, false, "", 20.0).hair, "canoso", nombre)

func test_modelo_por_edad() -> void:
	assert_eq(Villager3D.model_for("male", 9.0), Villager3D.VILLAGER_MODEL_MALE_CHILD)
	assert_eq(Villager3D.model_for("female", 9.0), Villager3D.VILLAGER_MODEL_FEMALE_CHILD)
	assert_eq(Villager3D.model_for("male", 30.0), Villager3D.VILLAGER_MODEL_MALE)
	assert_eq(Villager3D.model_for("female", 60.0), Villager3D.VILLAGER_MODEL_FEMALE_OLD)
	for p in [Villager3D.VILLAGER_MODEL_MALE_CHILD, Villager3D.VILLAGER_MODEL_FEMALE_CHILD, Villager3D.VILLAGER_MODEL_MALE_OLD, Villager3D.VILLAGER_MODEL_FEMALE_OLD]:
		assert_true(ResourceLoader.exists(p), p)
	assert_eq(VillagerOutfit.look_for("idle", "male", "Abuelo", false, "", 70.0).hair, "canoso", "los ancianos, canosos")

func test_armaduras_por_nivel() -> void:
	assert_string_contains(Villager3D.model_for("male", 30.0, "leather"), "aldeano_cuero")
	assert_string_contains(Villager3D.model_for("female", 30.0, "chainmail"), "aldeana_cota")
	assert_string_contains(Villager3D.model_for("male", 30.0, "plate"), "aldeano_placas")
	assert_eq(Villager3D.model_for("male", 30.0, "none"), Villager3D.VILLAGER_MODEL_MALE)
	assert_eq(Villager3D.model_for("male", 9.0, "plate"), Villager3D.VILLAGER_MODEL_MALE_CHILD, "un chico no va a la guerra")
	for a in ["leather", "chainmail", "plate"]:
		for g in ["male", "female"]:
			assert_true(ResourceLoader.exists(Villager3D.model_for(g, 30.0, a)), g + " " + a)
	assert_true(CombatData.ARMORS.has("plate"), "el tercer escalón, como Farthest Frontier")
	assert_gt(float(CombatData.ARMORS.plate.defense), float(CombatData.ARMORS.chainmail.defense))

func test_todas_las_animaciones_en_cada_modelo() -> void:
	var todas := ["Idle_3", "Walking_4", "Run_5", "Take_2", "Building_6", "Dead_1", "shot_arrow",
		"talar", "cavar", "comer", "sentado", "tajo", "estocada"]
	for path in [Villager3D.VILLAGER_MODEL_MALE, Villager3D.VILLAGER_MODEL_FEMALE, Villager3D.VILLAGER_MODEL_MALE_CHILD,
			Villager3D.VILLAGER_MODEL_FEMALE_OLD, Villager3D.model_for("male", 30.0, "plate")]:
		var m: Node = (load(path) as PackedScene).instantiate()
		var ap := RivalUnit._find_anim(m)
		for a in todas:
			assert_true(ap.has_animation(a), "%s tiene %s" % [path.get_file(), a])
		m.free()

func test_pelea_segun_el_arma() -> void:
	assert_eq(VillagerVisual.melee_anim("spear"), "estocada")
	assert_eq(VillagerVisual.melee_anim("sword"), "tajo")
	assert_eq(VillagerVisual.melee_anim("club"), "tajo")

func test_el_senor_tiene_su_modelo() -> void:
	assert_true(ResourceLoader.exists("res://assets/characters/senor_bloques.glb"), "el señor de bloques")
	var m: Node = (load("res://assets/characters/senor_bloques.glb") as PackedScene).instantiate()
	var ap := RivalUnit._find_anim(m)
	for a in ["Idle_3", "Walking_4", "Run_5"]:
		assert_true(ap.has_animation(a), "el señor camina con " + a)
	m.free()

func test_sombreros_de_bloques() -> void:
	for k in VillagerOutfit.BLOCK_HATS:
		assert_true(ResourceLoader.exists(VillagerOutfit.BLOCK_HATS[k]), k)
	# Todo tocado que no es pelo al aire tiene su sombrero de bloques.
	for h in VillagerOutfit.HEADWEAR:
		if h != "pelo": assert_true(VillagerOutfit.BLOCK_HATS.has(h), h)
