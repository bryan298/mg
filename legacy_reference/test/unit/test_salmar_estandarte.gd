extends GutTest
## Estandarte de reunión (RallyBanner).

func test_el_rayo_toca_el_suelo_plano() -> void:
	var flat := func(_x, _z): return 0.0
	var hit := RallyBanner.ray_ground(Vector3(0, 10, 0), Vector3(0, -1, 1).normalized(), flat)
	assert_almost_eq(hit.z, 10.0, 0.05, "a 45° desde 10 m, toca a 10 m")
	assert_eq(hit.y, 0.0)

func test_el_rayo_toca_un_cerro() -> void:
	# Un cerro que sube hacia adelante: lo toca antes que en el plano
	var cerro := func(_x, z): return maxf(0.0, (z - 4.0) * 1.0)
	var hit := RallyBanner.ray_ground(Vector3(0, 10, 0), Vector3(0, -1, 1).normalized(), cerro)
	assert_almost_eq(hit.z, 7.0, 0.05, "10 − z = z − 4 → z = 7")
	assert_almost_eq(hit.y, 3.0, 0.05)

func test_un_rayo_al_cielo_no_toca() -> void:
	var flat := func(_x, _z): return 0.0
	assert_eq(RallyBanner.ray_ground(Vector3(0, 10, 0), Vector3(0, 1, 1).normalized(), flat), Vector3.INF)
	assert_eq(RallyBanner.ray_ground(Vector3(0, 10, 0), Vector3(0, -0.001, 1).normalized(), flat, 50.0), Vector3.INF,
		"casi horizontal y corto: no llega")

func test_sin_estandarte_forma_donde_siempre() -> void:
	var prev = RallyBanner.current
	RallyBanner.current = null
	assert_eq(RallyBanner.rally_point_or(Vector3(5, 0, 5)), Vector3(5, 0, 5))
	RallyBanner.current = prev

func test_guardado() -> void:
	var b := RallyBanner.new()
	b.placed = true
	b.banner_pos = Vector3(10, 2, 30)
	var b2 := RallyBanner.new()
	b2.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))
	assert_true(b2.placed)
	assert_eq(b2.banner_pos, Vector3(10, 2, 30))
	b2.deserialize({})
	assert_false(b2.placed, "una partida vieja no tiene estandarte")
	b.free()
	b2.free()
