extends GutTest
## Legado: cómo cae la aldea, quién sube al bote y qué recuerdo lleva.

func before_each() -> void:
	Legacy.file_path = "user://legado_test.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Legacy.file_path))

func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Legacy.file_path))
	Legacy.file_path = Legacy.FILE

func test_las_tres_caidas() -> void:
	var ok := {"pop": 8, "died": 0, "camp_drowned": false, "dry_homes": 0, "dark_nights": 0}
	assert_eq(Legacy.fall_reason(ok), "", "una aldea sana no cae")
	assert_eq(Legacy.fall_reason({"pop": 1, "died": 7}), "despoblacion", "queda uno solo: huye en el bote")
	assert_eq(Legacy.fall_reason({"pop": 0, "died": 8}), "despoblacion")
	assert_eq(Legacy.fall_reason({"pop": 1, "died": 0}), "", "al arrancar no se cuenta: nadie murió todavía")
	assert_eq(Legacy.fall_reason({"pop": 8, "camp_drowned": true, "dry_homes": 0}), "ahogo")
	assert_eq(Legacy.fall_reason({"pop": 8, "camp_drowned": true, "dry_homes": 2}), "", "con otro hogar en seco se aguanta")
	assert_eq(Legacy.fall_reason({"pop": 8, "dark_nights": 2}), "", "dos noches oscuras todavía no")
	assert_eq(Legacy.fall_reason({"pop": 8, "dark_nights": 3}), "llama")

func test_quien_sube_al_bote() -> void:
	var alive := [
		{"name": "Nino", "gender": "male", "age": 9.0, "health": 100.0},
		{"name": "Vieja", "gender": "female", "age": 60.0, "health": 40.0},
		{"name": "Joven", "gender": "female", "age": 22.0, "health": 80.0},
		{"name": "Otro", "gender": "male", "age": 30.0, "health": 80.0},
	]
	assert_eq(Legacy.pick_heir(alive).name, "Joven", "un adulto sano; a igual salud, el más joven")
	assert_eq(Legacy.pick_heir([alive[0]]).name, "Nino", "si no hay adultos, el que haya")
	assert_true(Legacy.pick_heir([]).is_empty(), "si no queda nadie, no hay heredero")

func test_el_recuerdo() -> void:
	var heir := {"name": "Teresa", "gender": "female", "trait": 1}
	var m := Legacy.pick_memory(["muros_de_marea", "redes"], heir)
	assert_eq(m, {"type": "saber", "id": "muros_de_marea"}, "el primer Saber que aprendió la aldea")
	var r := Legacy.pick_memory([], heir)
	assert_eq(r.type, "rasgo")
	assert_eq(Legacy.memory_label(r), "su costumbre de ser madrugadora", "concuerda con ella")
	r.gender = "male"
	assert_eq(Legacy.memory_label(r), "su costumbre de ser madrugador")
	assert_true(Legacy.pick_memory([], {"trait": 0}).is_empty(), "sin Saber ni rasgo no hay recuerdo")
	assert_string_contains(Legacy.memory_label(m), "Muros de marea")

func test_cartel_y_oferta() -> void:
	var heir := {"name": "Teresa", "gender": "female"}
	var t := Legacy.epitaph("ahogo", heir, {"type": "saber", "id": "redes"}, 40)
	assert_string_contains(t, "Salmar cayó el día 40")
	assert_string_contains(t, "Teresa subió al bote")
	assert_string_contains(t, "Redes de los Fareros")
	assert_string_contains(t, "La próxima partida empieza con Teresa")
	var nadie := Legacy.epitaph("despoblacion", {}, {}, 12)
	assert_string_contains(nadie, "No quedó nadie")
	var o := Legacy.offer_text({"heir": heir, "memory": {}, "day": 63, "tier": 1})
	assert_eq(o, "Teresa huyó de Salmar el día 63, cuando era una aldea. Llega con el naufragio.")

func test_el_archivo_se_usa_una_vez() -> void:
	assert_true(Legacy.available().is_empty(), "sin caídas no hay legado")
	Legacy.save_record({"heir": {"name": "Teresa"}, "memory": {}, "day": 5, "generation": 1, "used": false})
	assert_eq(String(Legacy.available().heir.name), "Teresa")
	var rec := Legacy.load_record()
	rec.used = true
	Legacy.save_record(rec)
	assert_true(Legacy.available().is_empty(), "usado, no se vuelve a ofrecer")
