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
	var z_far := Roads.HALF + R + 5.7   # el borde de la obra, a 5,7 m del borde del camino
	assert_true(BuildTool.road_snap(Vector3(10, 0, z_far), R, [path]).is_empty(), "borde a 5,7 m del borde: no")
	assert_false(BuildTool.road_snap(Vector3(10, 0, z_far - 1.0), R, [path]).is_empty(), "a 4,7 m: sí")
	assert_true(BuildTool.road_snap(Vector3(10, 0, 3), R, []).is_empty(), "sin caminos: nada")

## El imán mide desde el BORDE de la obra (Sites.radius_of), no desde su centro: una obra grande se
## imanta antes de pisar el camino (medido desde el centro, una de radio 5,5 pisaba primero).
func test_obra_grande_se_imanta_antes_de_pisar_el_camino() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var big := 5.5
	for z in [big + Roads.HALF + Roads.CLEAR + 0.2, big + Roads.HALF + 3.0, big + Roads.HALF + 4.9]:
		var s := BuildTool.road_snap(Vector3(10, 0, z), big, [path])
		assert_false(s.is_empty(), "radio 5,5 con el centro a %.1f m: se imanta" % z)
		if s.is_empty(): continue
		assert_true(_edge_gap(path, s.pos) > big + Roads.CLEAR, "y queda fuera del camino")
		assert_almost_eq(float(Roads.nearest_on(path, Sites.door_of({"pos": s.pos, "yaw": s.yaw, "radio": big, "tipo": "choza"})).d) - Roads.HALF, BuildTool.DOOR_GAP, 0.01, "con la puerta a 1,5 m del borde")
	assert_true(BuildTool.road_snap(Vector3(10, 0, big + Roads.HALF + 5.2), big, [path]).is_empty(), "el borde a 5,2 m: no")
	var deposito := Sites.radius_of({"tipo": "deposito"})
	assert_false(BuildTool.road_snap(Vector3(10, 0, deposito + Roads.HALF + 4.0), deposito, [path]).is_empty(), "el radio de la obra sale de Sites.radius_of")

## La guía del giro: a menos de 3° de un múltiplo de 45° se engancha; más lejos, o con Alt/Ctrl (`free`), no.
func test_el_giro_se_engancha_a_45() -> void:
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(43.0)), PI * 0.25, 0.0001, "43° → 45°")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(92.5)), PI * 0.5, 0.0001, "92,5° → 90°")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(358.0)), 0.0, 0.0001, "358° → 0°")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(-1.0)), 0.0, 0.0001, "−1° → 0°")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(41.0)), deg_to_rad(41.0), 0.0001, "41°: a 4°, queda")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(37.0)), deg_to_rad(37.0), 0.0001, "37° queda")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(43.0), true), deg_to_rad(43.0), 0.0001, "con Alt o Ctrl: 43° queda")
	assert_almost_eq(BuildTool.hook_angle(deg_to_rad(400.0), true), deg_to_rad(40.0), 0.0001, "siempre entre 0 y 360°")

func test_el_aviso_dice_el_giro() -> void:
	assert_eq(BuildTool.angle_text(deg_to_rad(37.0)), "Giro 37°")
	assert_eq(BuildTool.angle_text(0.0), "Giro 0°")
	assert_eq(BuildTool.angle_text(TAU - 0.001), "Giro 0°", "359,94° se redondea a 0°, no a 360°")
	assert_eq(BuildTool.angle_text(-PI * 0.5), "Giro 270°")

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

## Pasada la punta libre del camino, la obra va adelante, mirando a la punta, y con el mouse sobre el eje no
## salta de un costado al otro (el revisor del 6-dic: con la normal del último tramo, de (20, +5,9) a (20, −5,9)).
func test_pasada_la_punta_va_adelante_sin_saltar() -> void:
	var path := Roads.curve([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var up := BuildTool.road_snap(Vector3(24, 0, 0.05), R, [path])
	var down := BuildTool.road_snap(Vector3(24, 0, -0.05), R, [path])
	assert_false(up.is_empty())
	assert_false(down.is_empty())
	assert_lt((up.pos as Vector3).distance_to(down.pos), 0.5, "con el mouse sobre el eje no salta")
	assert_gt((up.pos as Vector3).x, 20.0 + R, "adelante de la punta, no al costado")
	assert_almost_eq(_edge_gap(path, _door(up)), BuildTool.DOOR_GAP, 0.05, "la puerta mira a la punta, a 1,5 m")
	# Al costado del camino, como siempre
	var side := BuildTool.road_snap(Vector3(10, 0, 4), R, [path])
	assert_almost_eq((side.pos as Vector3).x, 10.0, 0.01)

# ── Lo que pidió el usuario tras el revisor del 6-dic ──────────────────────────

func _tool(t: String) -> BuildTool:
	var bt := BuildTool.new()
	add_child_autofree(bt)
	bt.tipo = t
	bt.active = true
	return bt

func _wheel(up: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	return e

func _key_r() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_R
	e.pressed = true
	return e

## Pegada al camino, ni la rueda ni la R giran (antes giraban el giro del jugador, que no se veía: parecía
## muerta); la rueda queda para el zoom de la cámara.
func test_imantada_la_rueda_y_la_r_no_giran() -> void:
	var bt := _tool("choza")
	bt.snapped_road = true
	bt.yaw = 1.0
	bt._free_yaw = 0.3
	bt._input(_wheel(true))
	bt._input(_wheel(false))
	bt._input(_wheel(false))
	bt._unhandled_input(_key_r())
	assert_almost_eq(bt.yaw, 1.0, 0.0001, "el giro del imán no se toca")
	assert_almost_eq(bt._free_yaw, 0.3, 0.0001, "ni el del jugador, que vuelve al soltarse")
	bt._release_snap()
	assert_almost_eq(bt.yaw, 0.3, 0.0001, "al soltarse, el giro libre de antes")
	bt._input(_wheel(true))
	assert_almost_eq(bt.yaw, 0.3 + BuildTool.TURN_STEP, 0.0001, "suelta, la rueda gira como siempre")

## El cementerio gira de a 15° también con la rueda (su aviso dice "R gira"; la rueda iba de a 5°).
func test_el_cementerio_gira_de_a_15_con_la_rueda() -> void:
	var bt := _tool("cementerio")
	bt.yaw = 0.0
	bt._input(_wheel(true))
	assert_almost_eq(bt.yaw, PI / 12.0, 0.0001, "la rueda: 15°")
	bt._input(_wheel(false))
	bt._input(_wheel(false))
	assert_almost_eq(bt.yaw, TAU - PI / 12.0, 0.0001, "para atrás, 15° menos")
	bt._unhandled_input(_key_r())
	assert_almost_eq(bt.yaw, 0.0, 0.0001, "la R, de a 15° como siempre")

func _flat_tool(z_roads: Array) -> BuildTool:
	var bt := _tool("choza")
	var t := TerrainData.new(60, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 1.0
	bt.terrain = t
	bt.sites = Sites.new()
	bt.roads = Roads.new()
	for z in z_roads: bt.roads.add(Roads.curve([Vector3(5, 1, z), Vector3(55, 1, z)]), [])
	return bt

## El imán suelta si su lugar no sirve y el del mouse sí: entre dos caminos paralelos a 9 m, la choza del
## medio entra, pero imantada pisaba el otro camino de los dos lados (solo se ponía con Ctrl).
func test_el_iman_suelta_si_su_lugar_no_sirve_y_el_del_mouse_si() -> void:
	var bt := _flat_tool([20.0, 32.5])   # la choza con patio (10-dic, radio 4,5): entra justo entre dos caminos a 12,5 m
	bt.yaw = 0.3
	var mouse := Vector3(30, 1, 26.2)
	assert_eq(bt.check(mouse), "", "la choza entra en el medio")
	var at := bt._aim(mouse)
	assert_false(bt.snapped_road, "no se imanta")
	assert_almost_eq(at.distance_to(mouse), 0.0, 0.001, "va donde está el mouse")
	assert_almost_eq(bt.yaw, 0.3, 0.0001, "con el giro del jugador, sin cambiar")
	assert_eq(bt.check(at), "", "y se puede poner")
	# Un camino solo: el imán manda, como siempre
	var one := _flat_tool([20.0])
	one.yaw = 0.3
	one._aim(Vector3(30, 1, 23.5))
	assert_true(one.snapped_road, "con lugar, se imanta")
	assert_eq(one.check(one._aim(Vector3(30, 1, 23.5))), "")
	# Si no sirve ninguno, el imán (como antes)
	var tight := _flat_tool([20.0, 29.0])
	tight.yaw = 0.3
	tight._aim(Vector3(30, 1, 24.5))
	assert_true(tight.snapped_road, "si el del mouse tampoco sirve, manda el imán")
	tight._release_snap()
	assert_almost_eq(tight.yaw, 0.3, 0.0001, "y al soltarse vuelve el giro de antes")
