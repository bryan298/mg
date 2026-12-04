extends GutTest
## Los bueyes, parte a (paso 10·3, como Manor Lords; docs/ALDEANOS.md 5.17): los dos del naufragio en
## la estaca, el corral con dos lugares, la mudanza y su aviso, el guardado y lo que hacen quietos.
## (Caminar hasta el corral y dibujarlos, en la sonda: sonda_bueyes.gd.)

func _pen(s: Sites, at: Vector3, done := true) -> int:
	var id := s.place("corral", at)
	if done: s.get_site(id).estado = "lista"
	return id

func test_los_del_naufragio_en_la_estaca() -> void:
	var o := Oxen.new()
	o.start(Vector3(10, 0, 10))
	assert_eq(o.oxen.size(), Oxen.START, "se salvan dos")
	assert_eq(o.oxen.map(func(x): return x.nombre), ["Lucero", "Barroso"])
	for ox in o.oxen:
		assert_eq(int(ox.corral), -1, "atados a la estaca")
		assert_true(Vector2(ox.pos.x - 10, ox.pos.z - 10).length() < 2.5, "al lado de ella")
	assert_ne(o.oxen[0].pos, o.oxen[1].pos, "cada uno en su lugar")

func test_el_corral_y_la_mudanza() -> void:
	var o := Oxen.new()
	o.start(Vector3(0, 0, 0))
	var s := Sites.new()
	var building := _pen(s, Vector3(30, 0, 0), false)
	assert_eq(o.free_places(s.get_site(building)), 0, "en obra todavía no")
	assert_true(o.house(s).is_empty(), "sin corral terminado, se quedan en la estaca")
	var pen := _pen(s, Vector3(40, 0, 0))
	assert_eq(o.free_places(s.get_site(pen)), Oxen.PEN_PLACES)
	var moved := o.house(s)
	assert_eq(moved.size(), 2, "los dos se mudan")
	assert_eq(o.in_pen(pen).size(), 2)
	assert_eq(o.free_places(s.get_site(pen)), 0, "el corral lleno")
	var a := o.home_spot(o.oxen[0], s)
	var b := o.home_spot(o.oxen[1], s)
	assert_true(Vector2(a.x - 40, a.z).length() < 2.5 and Vector2(b.x - 40, b.z).length() < 2.5, "adentro del corral")
	assert_ne(a, b, "cada uno en su lugar")
	assert_true(o.house(s).is_empty(), "ya mudados, nada más")
	assert_eq(Oxen.moved_text(["Lucero", "Barroso"], "al corral"), "Los bueyes Lucero y Barroso se van a vivir al corral.")
	assert_eq(Oxen.moved_text(["Lucero"], "al corral"), "El buey Lucero se va a vivir al corral.")

func test_se_guarda() -> void:
	var o := Oxen.new()
	o.start(Vector3(5, 1, 6))
	o.oxen[1].corral = 7
	o.oxen[1].pos = Vector3(20, 1, 3)
	var q := Oxen.new()
	q.load_state(JSON.parse_string(JSON.stringify(o.save_state())))
	assert_eq(q.stake, Vector3(5, 1, 6))
	assert_eq(q.oxen.map(func(x): return [x.id, x.nombre, x.corral]), o.oxen.map(func(x): return [x.id, x.nombre, x.corral]))
	assert_almost_eq(Vector3(q.oxen[1].pos).distance_to(Vector3(20, 1, 3)), 0.0, 0.001)
	q.add("Pinto")
	assert_eq(int(q.oxen.back().id), 3, "los ids siguen")
	var empty := Oxen.new()
	empty.load_state({"bueyes": ["roto", {"nombre": "Moreno"}]})
	assert_eq(empty.oxen.size(), 1, "lo roto no entra")

func test_quietos() -> void:
	assert_eq(OxenView.idle_anim(1, 0.0, true, 22.0), "echado", "en el corral, de noche, echado")
	var seen := {}
	for k in 70: seen[OxenView.idle_anim(1, float(k), false, 12.0)] = true
	assert_true(seen.has("pastar") and seen.has("quieto"), "de día, pasta y mira")
	assert_false(seen.has("echado"), "en la estaca no se echa")
	assert_ne(OxenView.idle_anim(1, 10.0, false, 12.0) == OxenView.idle_anim(2, 10.0, false, 12.0) and OxenView.idle_anim(1, 40.0, false, 12.0) == OxenView.idle_anim(2, 40.0, false, 12.0), true, "cada uno a su tiempo")

func test_la_estaca_afuera_del_campamento() -> void:
	var camp := {"centro": Vector3(50, 0, 50), "obstacles": [[Vector3(59, 0, 50), 2.0, "una pila"]]}
	var p := OxenRun.stake_spot(null, camp)
	assert_true(Vector2(p.x - 50, p.z - 50).length() >= OxenRun.STAKE_FROM - 0.01, "afuera de las pilas y las carpas")
	assert_true(Vector2(p.x - 59, p.z - 50).length() >= 4.5, "lejos de lo que ya está")
	assert_true(Sites.BUILDINGS.has("corral") and Sites.BUILDINGS.corral.get("corral", false))
	assert_true(BuildTool.OPTIONS.any(func(o): return o[0] == "corral"), "se construye desde el menú")
