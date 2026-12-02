extends GutTest
## Nerea: sus dibujos como pistas de exploración y la primera Farera nueva.

const ISLAS := [{"id": 1, "name": "Liga del Manglar", "discovered": true}, {"id": 2, "name": "Los Saqueadores", "discovered": false}]
const FAROS := [
	{"index": 0, "name": "Faro de la Llegada", "state": "encendido", "home": true, "island_discovered": true},
	{"index": 1, "name": "Faro del Manglar", "state": "ruina", "home": false, "island_discovered": true},
	{"index": 2, "name": "Faro Hundido", "state": "ruina", "home": false, "island_discovered": false},
]

func test_primero_una_isla_que_nadie_vio() -> void:
	var d := NereaStory.pick_drawing(ISLAS, FAROS)
	assert_eq(d.kind, "isla")
	assert_eq(d.id, 2)

func test_despues_un_faro_apagado_en_una_isla_conocida() -> void:
	var todas := [{"id": 1, "discovered": true}, {"id": 2, "discovered": true}]
	var d := NereaStory.pick_drawing(todas, FAROS)
	assert_eq(d.kind, "faro")
	assert_eq(d.name, "Faro del Manglar", "no el de una isla que nadie conoce, ni el de casa")

func test_si_no_queda_nada_dibuja_la_aldea() -> void:
	var todas := [{"id": 1, "discovered": true}]
	var faros := [{"index": 0, "state": "encendido", "home": true, "island_discovered": true}]
	assert_eq(NereaStory.pick_drawing(todas, faros).kind, "aldea")
	assert_string_contains(NereaStory.drawing_text({"kind": "faro", "name": "Faro del Manglar"}), "Faro del Manglar")

func test_cada_cuanto_dibuja() -> void:
	assert_false(NereaStory.is_due(1, -100), "el primer día todavía no")
	assert_true(NereaStory.is_due(3, -100), "el tercero, el primero")
	assert_false(NereaStory.is_due(5, 3))
	assert_true(NereaStory.is_due(9, 3), "cada seis días")

func test_la_farera_gasta_menos_y_la_luz_sin_nerea() -> void:
	var n := NereaStory.new()
	add_child_autofree(n)
	assert_eq(NereaStory.fuel_mult(), 1.0)
	n.present = true
	n.farera = true
	assert_almost_eq(NereaStory.fuel_mult(), 0.8, 0.001, "la primera Farera nueva cuida la llama")
	n.dead = true
	assert_eq(NereaStory.fuel_mult(), 1.0, "si muere, se pierde")
	assert_string_contains(Endings.text_for("luz", "ilda", true), "Nerea")
	assert_false(Endings.text_for("luz", "ilda", false).contains("Nerea"), "sin Nerea, el final no la nombra")
	var copia := NereaStory.new()
	add_child_autofree(copia)
	copia.deserialize(n.serialize())
	assert_true(copia.farera and copia.dead and copia.present, "se guarda con la partida")
