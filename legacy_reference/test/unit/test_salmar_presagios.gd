extends GutTest
## Presagios (modificadores de partida).

var _prev: Array = []

func before_each() -> void:
	_prev = Presagios.active.duplicate()
	Presagios.active = []

func after_each() -> void:
	Presagios.active = _prev

func test_el_catalogo() -> void:
	var ids: Array = Presagios.CATALOG.map(func(p): return p.id)
	assert_eq(ids, ["invierno_eterno", "mareas_vivas", "peste_bruma", "sin_faros"], "los cuatro de la biblia")

func test_sin_presagios_nada_cambia() -> void:
	assert_eq(Presagios.tide_amp_mult(), 1.0)
	assert_eq(Presagios.fever_mult(), 1.0)
	assert_eq(Presagios.faro_protection_mult(), 1.0)
	assert_eq(Presagios.cold_season(2), 2)
	assert_eq(Presagios.winter_wood_mult(3), 1)

func test_cada_presagio() -> void:
	Presagios.active = ["invierno_eterno", "mareas_vivas", "peste_bruma", "sin_faros"]
	assert_eq(Presagios.cold_season(2), 3, "el otoño se vive como invierno")
	assert_eq(Presagios.cold_season(1), 1, "el verano sigue siendo verano")
	assert_eq(Presagios.winter_wood_mult(3), 2)
	assert_eq(Presagios.tide_amp_mult(), 2.0)
	assert_eq(Presagios.fever_mult(), 3.0)
	assert_eq(Presagios.faro_protection_mult(), 0.0)

func test_nombres() -> void:
	assert_eq(Presagios.names(["mareas_vivas", "sin_faros"]), "Mareas vivas, Sin faros")

func test_guardado() -> void:
	Presagios.active = ["sin_faros"]
	var p := Presagios.new()
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.serialize()))
	Presagios.active = []
	p.deserialize(d)
	assert_eq(Presagios.active, ["sin_faros"])
	p.free()
