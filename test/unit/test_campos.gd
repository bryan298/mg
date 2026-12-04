extends GutTest
## Los campos (docs/SIEMBRA.md): la lista con su guardado, el reparto del trabajo entre los
## labradores de una granja (de a franjas, sin pisarse) y el paso de los días y las estaciones.

func _farm(at: Vector3) -> Dictionary:
	return {"id": 99, "tipo": "granja", "pos": at, "yaw": 0.0}

func _flat(_c) -> float: return 0.8
func _dry(_f) -> float: return 0.0

func test_se_guarda() -> void:
	var fs := Fields.new()
	var id := fs.add(Vector3(10, 0, 10), 0.3, 5, 4)
	var f := fs.get_field(id)
	f.stage = "creciendo"
	f.crop = "nabo"
	f.grown = 2.5
	f.history = ["habas"]
	fs.soil.add(Vector2i(2, 2), -0.2, 0.8)
	var back := Fields.new()
	back.load_state(JSON.parse_string(JSON.stringify(fs.save_state())))
	var g := back.get_field(id)
	assert_eq(String(g.stage), "creciendo")
	assert_eq(String(g.crop), "nabo")
	assert_almost_eq(float(g.grown), 2.5, 0.01)
	assert_eq(g.history, ["habas"])
	assert_eq(int(g.w), 5)
	assert_almost_eq(back.soil.value(Vector2i(2, 2), 0.8), 0.6, 0.01, "el suelo cultivado también")
	assert_eq(back.add(Vector3.ZERO, 0.0, 3, 3), id + 1, "los ids siguen")
	# Lo que no se entiende no rompe la carga
	var bad := Fields.new()
	bad.load_state({"campos": [{"id": 1, "pos": [0, 0, 0], "plan": ["torta", "nabo"], "etapa": "volando", "cultivo": "torta"}]})
	assert_eq(bad.fields.size(), 1)
	assert_eq(String(bad.fields[0].stage), "vacio")
	assert_eq(bad.fields[0].plan, PeopleBalance.FIELD_ROTATION, "un plan roto vuelve a la plantilla")

func test_el_reparto_de_a_franjas() -> void:
	var fs := Fields.new()
	var near := fs.add(Vector3(10, 0, 0), 0.0, 3, 3)   # 9 celdas
	fs.add(Vector3(500, 0, 0), 0.0, 3, 3)                # fuera del área de la granja
	var farm := _farm(Vector3.ZERO)
	var seeds := {"nabo": 99.0}
	var a := fs.next_job(farm, Vector3.ZERO, 0, seeds)
	assert_eq(int(a.campo), near, "el de su área")
	assert_eq(String(a.tarea), "arar")
	assert_eq(int(a.celdas), Fields.STRIP_CELLS)
	fs.reserve(int(a.campo), String(a.tarea), int(a.celdas), 1)
	var b := fs.next_job(farm, Vector3.ZERO, 0, seeds)
	assert_eq(int(b.celdas), Fields.STRIP_CELLS, "el segundo toma otra franja")
	fs.reserve(int(b.campo), String(b.tarea), int(b.celdas), 2)
	var c := fs.next_job(farm, Vector3.ZERO, 0, seeds)
	assert_eq(int(c.celdas), 1, "la que queda")
	fs.reserve(int(c.campo), String(c.tarea), int(c.celdas), 3)
	assert_true(fs.next_job(farm, Vector3.ZERO, 0, seeds).is_empty(), "el campo entero tomado")
	fs.release(3)
	assert_false(fs.next_job(farm, Vector3.ZERO, 0, seeds).is_empty(), "suelta y vuelve a haber")
	# La prioridad manda sobre lo cerca
	var far := fs.add(Vector3(30, 0, 0), 0.0, 3, 3)
	fs.get_field(far).prioridad = 1
	fs.release(1)
	fs.release(2)
	assert_eq(int(fs.next_job(farm, Vector3.ZERO, 0, seeds).campo), far)

func test_los_dias_y_las_estaciones() -> void:
	var fs := Fields.new()
	var id := fs.add(Vector3(10, 0, 0), 0.0, 3, 3)
	var f := fs.get_field(id)
	f.stage = "creciendo"
	f.crop = "habas"
	var lost := []
	fs.lost.connect(func(i, crop): lost.append([i, crop]))
	fs.tick(1.0, 10, 1, 0.0, 0.0, _dry, _flat, 10.0)   # verano: crece
	assert_almost_eq(float(f.grown), 1.0, 0.001)
	fs.tick(1.0, 22, 3, 0.0, 0.0, _dry, _flat, 22.0)   # llega el invierno: las habas no lo pasan
	assert_eq(lost, [[id, "habas"]], "y avisa")
	assert_eq(String(f.stage), "vacio")
	# El barbecho repone el suelo al llegar la primavera
	var g := fs.get_field(fs.add(Vector3(60, 0, 0), 0.0, 3, 3))
	g.plan = ["barbecho", "nabo", "habas"]
	for c in Farming.world_cells(g): fs.soil.add(c, -0.3, 0.8)
	var before := float(fs.soil_of(g, _flat).valor)
	fs.tick(0.1, 29, 0, 0.0, 0.0, _dry, _flat, 29.0)   # primavera del año que viene
	assert_almost_eq(float(fs.soil_of(g, _flat).valor), before + PeopleBalance.FALLOW_GAIN, 0.001)

func test_donde_se_trabaja() -> void:
	var fs := Fields.new()
	var f := fs.get_field(fs.add(Vector3(100, 0, 100), 0.0, 4, 4))
	var first := fs.strip_spot(f)
	f.work = 0.5
	var later := fs.strip_spot(f)
	assert_gt(first.distance_to(later), 1.0, "la franja avanza con el trabajo")
	assert_lt(Vector2(first.x - 100.0, first.z - 100.0).length(), 4 * PeopleBalance.CELL_M, "adentro del campo")
