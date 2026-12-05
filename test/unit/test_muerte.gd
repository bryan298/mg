extends GutTest
## La muerte, parte a (paso 11.5·4; docs/ALDEANOS.md 5.19): el cuerpo queda donde murió, en su
## mortaja, y cada muerto queda anotado con lo que va a decir su lápida.
## (El cuerpo dibujado, en la sonda: sonda_muerte.gd.)

func _person(name: String, years: float, sex := "f") -> Person:
	var p := Person.new()
	p.name = name
	p.sex = sex
	p.born = Person.born_for(years, 10.0)
	return p

func test_se_anota_al_morir() -> void:
	var d := Deaths.new()
	var p := _person("Ilda Corvo", 71.4)
	var rec := d.add(p, "vejez", 10.0, Vector3(3, 1, 4), 0.5)
	assert_eq([rec.nombre, rec.sexo, rec.causa, int(rec.edad), rec.pos, rec.tumba], ["Ilda Corvo", "f", "vejez", 71, Vector3(3, 1, 4), -1])
	assert_eq(d.unburied().size(), 1, "sin enterrar")
	d.dead[0].tumba = 4
	assert_true(d.unburied().is_empty(), "con tumba ya no se ve el cuerpo")
	assert_eq(d.get_dead(p.id).nombre, "Ilda Corvo")

func test_lo_que_dice_la_lapida() -> void:
	assert_eq(Deaths.epitaph({"nombre": "Ilda Corvo", "edad": 71.6, "causa": "vejez"}), "Ilda Corvo · 71 años · de vejez")
	assert_eq(Deaths.epitaph({"nombre": "Nerea", "edad": 0.4, "causa": "hambre"}), "Nerea · menos de un año · de hambre")
	assert_eq(Deaths.epitaph({"nombre": "Sancho", "edad": 1.2, "causa": "frío"}), "Sancho · un año · de frío")

func test_el_cuerpo_de_un_chico_es_mas_chico() -> void:
	assert_eq(Deaths.body_scale({"edad": 40.0}), 1.0)
	assert_lt(Deaths.body_scale({"edad": 6.0}), 0.8)

func test_se_guarda() -> void:
	var d := Deaths.new()
	d.add(_person("Ilda Corvo", 71.0), "vejez", 10.0, Vector3(3, 1, 4), 0.5)
	d.add(_person("Sancho", 30.0, "m"), "hambre", 12.5, Vector3(-2, 1, 8), 2.0)
	d.dead[1].tumba = 3
	var q := Deaths.new()
	q.load_state(JSON.parse_string(JSON.stringify(d.save_state())))
	assert_eq(q.dead.map(func(x): return [x.nombre, x.causa, x.tumba, int(x.edad)]), [["Ilda Corvo", "vejez", -1, 71], ["Sancho", "hambre", 3, 30]])
	assert_almost_eq(Vector3(q.dead[0].pos).distance_to(Vector3(3, 1, 4)), 0.0, 0.001)
	var broken := Deaths.new()
	broken.load_state({"muertos": ["roto", {"id": 4, "nombre": "Sin lugar"}, {"nombre": "Sin id", "pos": [1, 2, 3]}, {"id": 5, "nombre": "Bien", "pos": [1, 2, 3]}]})
	assert_eq(broken.dead.map(func(x): return x.nombre), ["Bien"], "sin dónde está el cuerpo, o sin id, no entra")

func test_en_el_juego_el_cuerpo_queda_donde_murio() -> void:
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.deaths = Deaths.new()
	add_child_autofree(sim)
	var p := pp.add(Person.new())
	p.name = "Teodric Vane"
	p.born = Person.born_for(40.0, Clock.day)
	p.position = Vector3(7, 0, -3)
	sim.die(p, "hambre")
	assert_null(pp.get_person(p.id), "ya no está entre los vivos")
	var rec := sim.deaths.get_dead(p.id)
	assert_eq([rec.nombre, rec.causa, rec.pos], ["Teodric Vane", "hambre", Vector3(7, 0, -3)])

func test_no_queda_encima_de_una_pila() -> void:
	# Tres pilas pegadas, como las del campamento
	var piles := [[Vector3(10, 0, 0), PeopleSim.BODY_CLEAR_M], [Vector3(10, 0, 2), PeopleSim.BODY_CLEAR_M], [Vector3(10, 0, -2), PeopleSim.BODY_CLEAR_M]]
	var at := Vector3(9.2, 0, 0.3)
	var spot := PeopleSim.body_spot(at, piles)
	for pile in piles:
		assert_gte(Vector2(spot.x - pile[0].x, spot.z - pile[0].z).length(), PeopleSim.BODY_CLEAR_M - 0.01, "afuera de todas las pilas")
	assert_lt(Vector2(spot.x - at.x, spot.z - at.z).length(), 3.0, "cerca de donde murió")
	assert_eq(PeopleSim.body_spot(Vector3(3, 0, 3), piles), Vector3(3, 0, 3), "lejos de las pilas, donde murió")

func test_ni_en_el_agua_ni_encima_de_otro() -> void:
	var dry := func(q: Vector3) -> bool: return q.x >= 5.0   # al oeste de x = 5, agua
	var spot := PeopleSim.body_spot(Vector3(3, 0, 0), [], dry)
	assert_gte(spot.x, 5.0, "a la orilla, no bajo el agua")
	var other := [[Vector3(20, 0, 0), PeopleSim.BODY_APART_M]]
	var second := PeopleSim.body_spot(Vector3(20.2, 0, 0), other)
	assert_gte(Vector2(second.x - 20, second.z).length(), PeopleSim.BODY_APART_M - 0.01, "al lado del otro, no encima")

func test_enterrado_deja_de_verse() -> void:
	var d := Deaths.new()
	d.add(_person("Ilda Corvo", 71.0), "vejez", 10.0, Vector3(3, 0, 4), 0.5)
	var view := BodiesView.new()
	add_child_autofree(view)
	view.setup(d, null)
	var id := int(d.dead[0].id)
	assert_not_null(view.body_of(id), "el cuerpo, a la vista")
	d.bury(id, 7)
	assert_eq(int(d.dead[0].tumba), 7)
	assert_null(view.body_of(id), "enterrado, ya no")
