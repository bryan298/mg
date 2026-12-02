extends GutTest
## Primeros pasos (FirstSteps): la lista de metas del principio.

func test_al_empezar_no_hay_nada_hecho_salvo_el_techo() -> void:
	var d := FirstSteps.done({"pop": 8, "housing": 8, "built": ["camp"], "food": 60})
	assert_eq(d, ["techo"] as Array[String], "el campamento alcanza para los ocho")

func test_cada_meta_con_lo_suyo() -> void:
	var d := FirstSteps.done({"pop": 21, "housing": 20, "built": ["camp", "lumberjack", "fisher_hut", "well", "storehouse", "granary"], "food": 200})
	for id in ["lenador", "comida", "pozo", "almacen", "reservas", "granero", "veinte"]:
		assert_has(d, id)
	assert_does_not_have(d, "techo", "21 personas y lugar para 20: alguien duerme afuera")
	assert_does_not_have(d, "faro")

func test_muestra_las_tres_siguientes_en_orden() -> void:
	var nx := FirstSteps.next(["lenador", "pozo"])
	assert_eq(nx.size(), 3)
	assert_eq(nx[0].id, "comida")
	assert_eq(nx[1].id, "techo")
	assert_eq(nx[2].id, "almacen", "el pozo ya está: lo saltea")
	var ids: Array = []
	for g in FirstSteps.GOALS: ids.append(g.id)
	assert_lt(ids.find("granero"), ids.find("reservas"), "sin granero no se pueden juntar 150 de comida (el campamento guarda 60)")

func test_todas_cumplidas() -> void:
	var ids: Array = []
	for g in FirstSteps.GOALS: ids.append(g.id)
	assert_true(FirstSteps.all_done(ids))
	assert_false(FirstSteps.all_done(ids.slice(1)))
	assert_eq(FirstSteps.next(ids), [])
