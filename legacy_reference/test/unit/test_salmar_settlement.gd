extends GutTest
## Deseabilidad y viviendas por niveles (SettlementSystem).

class MockBM extends Node:
	var placed_buildings: Array = []
	func get_buildings_of_type(t: String) -> Array:
		var r: Array = []
		for b in placed_buildings:
			if b.type == t: r.append(b)
		return r
	func _index_add(_b) -> void: pass
	func _index_remove(_b) -> void: pass

class MockGM extends Node:
	signal game_notification(msg: String, kind: String)
	signal day_changed(day: int)
	var stock: Dictionary = {"wood": 100, "stone": 100}
	func has_resources(cost: Dictionary) -> bool:
		for r in cost:
			if stock.get(r, 0) < cost[r]: return false
		return true
	func spend_resource(r: String, n: int) -> bool:
		if stock.get(r, 0) < n: return false
		stock[r] -= n
		return true

var _sys: SettlementSystem
var _bm: MockBM
var _gm: MockGM

func _b(t: String, pos: Vector3) -> BuildingInstance:
	var b := BuildingInstance.new()
	b.type = t
	b.position = pos
	b.data = BuildingData3D.get_building(t)
	b.active = true
	b.stored = {}
	b.occupants = []
	_bm.placed_buildings.append(b)
	return b

func before_each() -> void:
	_bm = MockBM.new()
	_gm = MockGM.new()
	add_child_autofree(_bm)
	add_child_autofree(_gm)
	_sys = SettlementSystem.new()
	add_child_autofree(_sys)
	_sys.bm_override = _bm
	_sys._gm = _gm

func test_choza_sola_vale_cero() -> void:
	var h := _b("hut", Vector3(0, 0, 0))
	assert_eq(_sys.desirability_of(h), 0)

func test_pozo_letrina_y_granero_suman() -> void:
	var h := _b("hut", Vector3(0, 0, 0))
	_b("well", Vector3(10, 0, 0))
	_b("latrine", Vector3(0, 0, 12))
	_b("granary", Vector3(30, 0, 0))
	assert_eq(_sys.desirability_of(h), 4)

func test_taller_ruidoso_resta() -> void:
	var h := _b("hut", Vector3(0, 0, 0))
	_b("well", Vector3(10, 0, 0))
	_b("blacksmith", Vector3(5, 0, 5))
	assert_eq(_sys.desirability_of(h), 0)

func test_choza_deseable_se_vuelve_casa_y_paga_la_diferencia() -> void:
	var h := _b("hut", Vector3(0, 0, 0))
	_b("well", Vector3(10, 0, 0))
	_b("latrine", Vector3(0, 0, 12))
	_sys._update_houses()
	assert_eq(h.type, "house")
	assert_eq(h.housing_total, 4)
	assert_eq(_gm.stock.wood, 95, "choza 5 de madera → casa 10: paga 5")
	assert_eq(_gm.stock.stone, 95)

func test_sin_materiales_no_mejora() -> void:
	_gm.stock = {"wood": 0, "stone": 0}
	var h := _b("hut", Vector3(0, 0, 0))
	_b("well", Vector3(10, 0, 0))
	_b("latrine", Vector3(0, 0, 12))
	_sys._update_houses()
	assert_eq(h.type, "hut")
