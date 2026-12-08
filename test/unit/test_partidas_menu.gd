extends GutTest
## La portada y las partidas con nombre (8-dic, pedido del usuario; docs/referencias/inicio/inicio_1.jpg): el nombre que
## escribe el jugador y su ranura, lo que dice cada fila, la gente que se anota al guardar y el mapa chico de la isla.

func test_la_ranura_de_un_nombre() -> void:
	assert_eq(SaveStore.slot_for_name("Bahía del Norte 2"), "bahia_del_norte_2")
	assert_eq(SaveStore.slot_for_name("  La Peña!!  "), "la_pena")
	assert_eq(SaveStore.slot_for_name(""), "partida", "vacío")
	assert_eq(SaveStore.slot_for_name("¿?¿?"), "partida", "sin nada que sirva")
	assert_eq(SaveStore.slot_for_name("Auto"), "auto_1", "no pisa el autoguardado")
	assert_eq(SaveStore.slot_for_name("rapido"), "rapido_1")
	var long := SaveStore.slot_for_name("una aldea con un nombre larguísimo que no entra entero")
	assert_lte(long.length(), 32)
	assert_true(SaveStore.valid_slot(long))
	for n in ["Mi aldea", "Ñandú 3", "a-b_c d"]: assert_true(SaveStore.valid_slot(SaveStore.slot_for_name(n)), n)

func test_lo_que_dice_la_fila() -> void:
	var data := SaveGame.build({"gente": {"personas": [{}, {}, {}]}}, {"semilla": 7}, 40, 9.5, 120.0, "Mi aldea")
	assert_eq(int(data.resumen.gente), 3, "la gente que tenía")
	assert_eq(String(data.resumen.nombre), "Mi aldea")
	var row := SaveGame.row_of("mi_aldea", data)
	assert_eq(row.nombre, "Mi aldea")
	assert_eq(int(row.gente), 3)
	assert_string_contains(row.fecha, "año")
	assert_eq(SaveGame.row_of("auto", SaveGame.build({}, {}, 1, 8.0, 0.0)).nombre, "Autoguardado", "sin nombre, el de la ranura")
	assert_eq(int(SaveGame.row_of("vieja", {"resumen": {"dia": 3}}).gente), -1, "una partida de antes no sabe la gente")

## Guardar sin nombre conserva el que ya tenía esa ranura (el autoguardado de una partida con nombre).
func test_el_nombre_se_conserva() -> void:
	var dir := "user://salmar/pruebas_partidas_menu"
	SaveStore.remove("mi_aldea", dir)
	assert_eq(SaveStore.write("mi_aldea", SaveGame.to_text(SaveGame.build({}, {"semilla": 7}, 5, 8.0, 0.0, "Mi aldea")), dir), OK)
	var list := SaveStore.list(dir)
	assert_eq(list.size(), 1)
	assert_eq(String(list[0].fila.nombre), "Mi aldea")
	assert_eq(String(list[0].foto), "", "sin foto no inventa una")
	assert_eq(SaveFlow.kept_name("mi_aldea", "", dir), "Mi aldea", "guardar sin nombre (el autoguardado) conserva el que tenía")
	assert_eq(SaveFlow.kept_name("mi_aldea", "Otro", dir), "Otro", "con nombre, el nuevo")
	assert_eq(SaveFlow.kept_name("no_existe", "", dir), "", "una ranura nueva sin nombre")
	SaveStore.remove("mi_aldea", dir)
	assert_eq(SaveStore.list(dir).size(), 0, "borrar saca la partida")

func test_el_mapa_chico() -> void:
	assert_eq(Menus.cell_color(-10.0, 0.0, false), Menus.SEA_DEEP, "el mar hondo")
	assert_eq(Menus.cell_color(0.5, 0.0, false), Menus.SAND, "la orilla")
	assert_eq(Menus.cell_color(20.0, 0.0, false), Menus.ROCK, "lo alto")
	assert_eq(Menus.cell_color(5.0, 0.0, true), Menus.LAKE, "un lago")
	var t := IslandGenerator.generate(1234)
	var img := Menus.island_image(t, 64)
	assert_eq(img.get_size(), Vector2i(64, 64))
	var corner := img.get_pixel(0, 0)
	assert_almost_eq(Vector3(corner.r, corner.g, corner.b), Vector3(Menus.SEA_DEEP.r, Menus.SEA_DEEP.g, Menus.SEA_DEEP.b), Vector3.ONE * 0.01, "la esquina es mar")
	var c := Vector2i(int(t.spawn.x / t.world_size() * 64), int(t.spawn.z / t.world_size() * 64))
	assert_gt(img.get_pixelv(c).r, 0.6, "el campamento, marcado en rojo")
