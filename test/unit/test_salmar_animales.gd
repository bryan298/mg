extends GutTest
## Animales de la aldea (arte nuevo): cuántos hay según lo construido.

func test_el_campamento_trae_perro_gato_y_gallinas() -> void:
	var w := FarmAnimals.wanted({"camp": 1})
	assert_eq(w.perro, 1)
	assert_eq(w.gato, 1)
	assert_eq(w.gallina, 3)
	assert_eq(w.oveja, 0, "sin granja no hay ovejas")

func test_granjas_casas_y_cuartel() -> void:
	var w := FarmAnimals.wanted({"camp": 1, "farm": 2, "hut": 3, "house": 3, "barracks": 1, "lumberjack": 1, "storehouse": 1})
	assert_eq(w.oveja, 4)
	assert_eq(w.vaca, 2)
	assert_eq(w.cabra, 2)
	assert_eq(w.gallina, 9, "tres del campamento y una por casa")
	assert_eq(w.cerdo, 2, "uno cada tres casas")
	assert_eq(w.caballo, 1)
	assert_eq(w.buey, 1)
	assert_eq(w.gato, 2)

func test_topes() -> void:
	var w := FarmAnimals.wanted({"camp": 1, "farm": 20, "house": 40})
	assert_eq(w.oveja, FarmAnimals.CAPS.oveja)
	assert_eq(w.gallina, FarmAnimals.CAPS.gallina)

func test_modelos_y_animaciones() -> void:
	for sp in ["gallina", "perro", "gato", "oveja", "cabra", "cerdo", "vaca", "caballo", "buey", "carro"]:
		assert_true(ResourceLoader.exists(FarmAnimal.DIR + sp + ".glb"), sp)
	var vaca: Node = (load(FarmAnimal.DIR + "vaca.glb") as PackedScene).instantiate()
	var ap := RivalUnit._find_anim(vaca)
	assert_not_null(ap)
	for a in ["quieto", "caminar", "correr", "comer", "morir"]:
		assert_true(ap.has_animation(a), "la vaca tiene " + a)
	vaca.free()
	var perro: Node = (load(FarmAnimal.DIR + "perro.glb") as PackedScene).instantiate()
	assert_true(RivalUnit._find_anim(perro).has_animation("sentarse"), "el perro se sienta")
	perro.free()

func test_salvajes_de_bloques() -> void:
	for sp in ["ciervo", "cierva", "lobo"]:
		assert_true(ResourceLoader.exists(FarmAnimal.DIR + sp + ".glb"), sp)
		var m: Node = (load(FarmAnimal.DIR + sp + ".glb") as PackedScene).instantiate()
		var ap := RivalUnit._find_anim(m)
		for a in ["quieto", "caminar", "correr", "comer", "morir"]:
			assert_true(ap.has_animation(a), "%s tiene %s" % [sp, a])
		m.free()
	var lobo_cfg: Dictionary = load("res://scripts/enemies/Wolf3D.gd").get_script_constant_map()
	assert_eq(lobo_cfg.WOLF_MODEL, "res://assets/animales/lobo.glb", "el lobo usa el modelo nuevo")
