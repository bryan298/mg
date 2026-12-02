extends GutTest
## Marea, Crecida y faros (Salmar, pilares 1 y 2).

class MockWorld extends Node:
	var sea_level: float = 0.0
	var world_size: float = 100.0
	var h: float = 1.0
	func get_height(_x: float, _z: float) -> float: return h

var _tide: TideSystem
var _world: MockWorld
var _faros: LighthouseSystem

func before_each() -> void:
	_world = MockWorld.new()
	add_child_autofree(_world)
	_tide = TideSystem.new()
	add_child_autofree(_tide)
	_tide._world = _world
	_tide._gm = null
	_faros = LighthouseSystem.new()
	add_child_autofree(_faros)

func test_pleamar_y_bajamar_en_su_hora() -> void:
	assert_almost_eq(_tide.tide_offset_at(15.0), TideSystem.TIDE_AMPLITUDE, 0.001, "pleamar a las 15")
	assert_almost_eq(_tide.tide_offset_at(3.0), TideSystem.TIDE_AMPLITUDE, 0.001, "pleamar a las 03")
	assert_almost_eq(_tide.tide_offset_at(9.0), -TideSystem.TIDE_AMPLITUDE, 0.001, "bajamar a las 09")
	assert_almost_eq(_tide.tide_offset_at(21.0), -TideSystem.TIDE_AMPLITUDE, 0.001, "bajamar a las 21")

func test_niveles_suman_la_crecida() -> void:
	_tide.crecida = 0.45
	assert_almost_eq(_tide.get_high_tide_level(), 0.95, 0.001)
	assert_almost_eq(_tide.get_low_tide_level(), -0.05, 0.001)

func test_riesgo_de_inundacion_por_altura() -> void:
	_world.h = -1.0
	assert_eq(_tide.flood_risk_at(0, 0), 3, "bajo la bajamar: perdido")
	_world.h = 0.3
	assert_eq(_tide.flood_risk_at(0, 0), 2, "lo moja la pleamar")
	_world.h = 0.8
	assert_eq(_tide.flood_risk_at(0, 0), 1, "lo alcanzará la Crecida del próximo invierno")
	_world.h = 5.0
	assert_eq(_tide.flood_risk_at(0, 0), 0, "seguro")

func test_no_se_construye_bajo_la_pleamar() -> void:
	_world.h = 0.55
	assert_false(_tide.is_buildable_height(0, 0))
	_world.h = 0.7
	assert_true(_tide.is_buildable_height(0, 0))

func test_crecida_sin_faros_sube_completa() -> void:
	_tide._on_season_changed(3, 2)
	assert_almost_eq(_tide.crecida, TideSystem.CRECIDA_PER_WINTER, 0.001)
	_tide._on_season_changed(1, 0)
	assert_almost_eq(_tide.crecida, TideSystem.CRECIDA_PER_WINTER, 0.001, "solo el invierno trae Crecida")

func test_faros_frenan_la_crecida() -> void:
	_faros.faros = []
	for i in LighthouseSystem.TOTAL_FAROS:
		_faros.faros.append({"name": "F%d" % i, "pos": Vector3(i * 500, 0, 0), "state": "encendido", "fuel": "sal", "charcoal_hours": 0})
	assert_almost_eq(_faros.get_protection(), 1.0, 0.001, "siete faros con sal = protección total")
	_tide._on_season_changed(3, 2)
	assert_almost_eq(_tide.crecida, 0.0, 0.001, "con todos los faros la Crecida se detiene")

func test_carbon_protege_la_mitad() -> void:
	_faros.faros = [{"name": "F", "pos": Vector3.ZERO, "state": "encendido", "fuel": "carbon", "charcoal_hours": 10}]
	assert_almost_eq(_faros.get_protection(), 0.5 / LighthouseSystem.TOTAL_FAROS, 0.0001)
	assert_true(_faros.is_in_light(Vector3(LighthouseSystem.LIGHT_RADIUS_CARBON - 1.0, 0, 0)))
	assert_false(_faros.is_in_light(Vector3(LighthouseSystem.LIGHT_RADIUS_CARBON + 1.0, 0, 0)))

func test_guardado_de_faros_ida_y_vuelta() -> void:
	_faros.faros = [{"name": "Faro de la Llegada", "pos": Vector3(10, 11, 12), "state": "reparado", "fuel": "", "charcoal_hours": 0, "home": true}]
	_faros.sal_de_luz_reserve = 0
	var data := _faros.serialize()
	var otro := LighthouseSystem.new()
	add_child_autofree(otro)
	otro.deserialize(JSON.parse_string(JSON.stringify(data)))
	assert_eq(otro.faros.size(), 1)
	assert_eq(otro.faros[0].state, "reparado")
	assert_eq(otro.faros[0].pos, Vector3(10, 11, 12))
	assert_eq(otro.sal_de_luz_reserve, 0)

func test_guardado_de_marea() -> void:
	_tide.crecida = 0.9
	_tide.winters_survived = 2
	var otro := TideSystem.new()
	add_child_autofree(otro)
	otro.deserialize(JSON.parse_string(JSON.stringify(_tide.serialize())))
	assert_almost_eq(otro.crecida, 0.9, 0.0001)
	assert_eq(otro.winters_survived, 2)
