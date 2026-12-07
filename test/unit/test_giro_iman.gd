extends GutTest
## El giro libre y el imán a los caminos al poner una obra (6-dic, como Manor Lords): lo puro
## (BuildTool.road_snap): el punto del camino más cerca, la distancia a su borde y el giro que deja la
## puerta (Sites.door_of, el frente +Z) mirando al camino a DOOR_GAP m de su borde.

const R := 2.0

func _door(snap: Dictionary) -> Vector3:
	return Sites.door_of({"pos": snap.pos, "yaw": snap.yaw, "radio": R, "tipo": "choza"})

func _edge_gap(path: PackedVector3Array, p: Vector3) -> float:
	return float(Roads.nearest_on(path, p).d) - Roads.HALF

func test_cerca_de_un_camino_recto_mira_al_camino() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var s := BuildTool.road_snap(Vector3(10, 0, 4), R, [path])
	assert_false(s.is_empty(), "a 2,7 m del borde: se imanta")
	assert_almost_eq(float(s.d), 4.0 - Roads.HALF, 0.01, "la distancia al borde")
	assert_almost_eq((s.punto as Vector3).distance_to(Vector3(10, 0, 0)), 0.0, 0.01, "el punto más cerca")
	assert_almost_eq(float(s.yaw), PI, 0.001, "la puerta hacia −Z, al camino")
	assert_almost_eq(_edge_gap(path, _door(s)), BuildTool.DOOR_GAP, 0.01, "la puerta a 1,5 m del borde")
	assert_almost_eq((s.pos as Vector3).x, 10.0, 0.01, "se corre de frente, no de costado")
	assert_true(_edge_gap(path, s.pos) > R + Roads.CLEAR, "la obra no pisa el camino")

func test_del_otro_lado_gira_al_reves() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var s := BuildTool.road_snap(Vector3(6, 0, -3), R, [path])
	assert_false(s.is_empty())
	assert_almost_eq(float(s.yaw), 0.0, 0.001, "la puerta hacia +Z")
	assert_lt((s.pos as Vector3).z, 0.0, "queda del lado donde estaba el mouse")
	assert_almost_eq(_edge_gap(path, _door(s)), BuildTool.DOOR_GAP, 0.01)

func test_lejos_no_se_imanta() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	assert_true(BuildTool.road_snap(Vector3(10, 0, 7.0), R, [path]).is_empty(), "a 5,7 m del borde: no")
	assert_false(BuildTool.road_snap(Vector3(10, 0, 6.0), R, [path]).is_empty(), "a 4,7 m: sí")
	assert_true(BuildTool.road_snap(Vector3(10, 0, 3), R, []).is_empty(), "sin caminos: nada")

func test_camino_en_diagonal_y_el_mas_cerca() -> void:
	var diag := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 20)])
	var far := Roads.curve([Vector3(0, 0, 40), Vector3(20, 0, 40)])
	var s := BuildTool.road_snap(Vector3(12, 0, 8), R, [far, diag])
	assert_false(s.is_empty())
	var door := _door(s)
	assert_almost_eq(_edge_gap(diag, door), BuildTool.DOOR_GAP, 0.02, "la puerta a 1,5 m del borde del diagonal")
	var facing := Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 1)
	var to_road: Vector3 = (s.punto as Vector3) - (s.pos as Vector3)
	to_road.y = 0.0
	assert_almost_eq(facing.dot(to_road.normalized()), 1.0, 0.001, "el frente mira derecho al camino")
	assert_almost_eq(float(s.yaw), fposmod(atan2(-1.0, 1.0), TAU), 0.001, "a 45°: hacia (−x, +z)")

func test_encima_del_camino_lo_saca_a_un_costado() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(0, 0, 20)])
	var s := BuildTool.road_snap(Vector3(0.5, 0, 10), R, [path])
	assert_false(s.is_empty())
	assert_almost_eq(float(s.d), 0.0, 0.001, "encima: distancia 0 al borde")
	assert_gt((s.pos as Vector3).x, R + Roads.HALF, "corrida hacia el lado del mouse, fuera del camino")
	assert_almost_eq(_edge_gap(path, _door(s)), BuildTool.DOOR_GAP, 0.01)

func test_r_deja_angulos_rectos() -> void:
	assert_almost_eq(BuildTool.next_right(0.0), PI * 0.5, 0.0001, "0° → 90°")
	assert_almost_eq(BuildTool.next_right(deg_to_rad(37.0)), PI * 0.5, 0.0001, "37° → 90°")
	assert_almost_eq(BuildTool.next_right(PI * 0.5), PI, 0.0001, "90° → 180°")
	assert_almost_eq(BuildTool.next_right(deg_to_rad(271.0)), 0.0, 0.0001, "271° → 0°")
	assert_almost_eq(BuildTool.next_right(PI * 1.5 - 0.00001), PI * 1.5 + PI * 0.5 - TAU, 0.001, "casi 270° cuenta como 270°: → 0°")
