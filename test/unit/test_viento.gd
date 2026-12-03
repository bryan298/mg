extends GutTest
## Las líneas de viento (WindStreaks): la cinta y cada cuánto aparecen.

func test_la_cinta() -> void:
	var m := WindStreaks.strip_mesh()
	var arrays := m.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_eq(uvs.size(), WindStreaks.SEGMENTS * 6, "dos triángulos por tramo")
	var umin := 1.0
	var umax := 0.0
	for uv in uvs:
		umin = minf(umin, uv.x)
		umax = maxf(umax, uv.x)
		assert_true(uv.y == 0.0 or uv.y == 1.0, "un borde o el otro")
	assert_eq(umin, 0.0)
	assert_eq(umax, 1.0, "la cinta va de punta a punta")

func test_de_vez_en_cuando_y_mas_con_rafagas() -> void:
	var calma := WindStreaks.interval(0.06, 0.5)
	var rafaga := WindStreaks.interval(0.32, 0.5)
	assert_gt(calma, 2.5, "con brisa, de vez en cuando")
	assert_lt(rafaga, 1.0, "con ráfagas, más seguido")
	for r in [0.0, 0.5, 1.0]:
		assert_gt(WindStreaks.interval(0.2, r), 0.3, "nunca una lluvia de líneas")
