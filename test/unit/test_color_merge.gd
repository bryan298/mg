extends GutTest
## La fusión de colores de los edificios (ColorMerge, 10-dic): junta lo liso con el color en los vértices,
## deja aparte lo que brilla, lo transparente y lo que el código busca por nombre, y el color sale igual.

func _mat(c: Color, name := "Madera", rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.resource_name = name
	return m

## Un triángulo en `x`, con o sin color en los vértices.
func _tri(mat: Material, x := 0.0, vcol: Variant = null, indexed := true) -> Dictionary:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x, 0, 0), Vector3(x + 1, 0, 0), Vector3(x, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	if vcol != null: a[Mesh.ARRAY_COLOR] = PackedColorArray([vcol, vcol, vcol])
	if indexed: a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	return {"primitive": Mesh.PRIMITIVE_TRIANGLES, "arrays": a, "material": mat, "name": ""}

func test_dos_colores_lisos_van_en_una_superficie() -> void:
	var out := ColorMerge.merge([_tri(_mat(Color(0.8, 0.6, 0.2), "Paja")), _tri(_mat(Color(0.3, 0.2, 0.1), "Corteza"), 2.0)])
	assert_eq(out.size(), 1, "una sola superficie")
	var a: Array = out[0].arrays
	assert_eq((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 6)
	assert_eq(Array(a[Mesh.ARRAY_INDEX]), [0, 1, 2, 3, 4, 5], "los índices del segundo corridos")
	var m := out[0].material as StandardMaterial3D
	assert_true(m.vertex_color_use_as_albedo and m.vertex_color_is_srgb, "el color sale del vértice, en sRGB")
	assert_eq(m.albedo_color, Color.WHITE)

func test_el_color_de_cada_vertice_es_el_que_mostraba() -> void:
	var paja := Color(0.8, 0.6, 0.2)
	var out := ColorMerge.merge([_tri(_mat(paja)), _tri(_mat(Color(0.1, 0.1, 0.1)), 2.0)])
	var cols: PackedColorArray = out[0].arrays[Mesh.ARRAY_COLOR]
	assert_almost_eq(cols[0].r, paja.r, 0.001)
	assert_almost_eq(cols[0].g, paja.g, 0.001)
	assert_almost_eq(cols[3].r, 0.1, 0.001)

func test_el_ao_del_vertice_de_gemini_se_multiplica() -> void:
	# Gemini: el material usa el color del vértice (lineal) como sombra horneada
	var m := _mat(Color(1, 1, 1))
	m.vertex_color_use_as_albedo = true
	var ao := Color(0.5, 0.5, 0.5)
	var out := ColorMerge.merge([_tri(m, 0.0, ao), _tri(_mat(Color(1, 0, 0)), 2.0)])
	var c: Color = (out[0].arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	assert_almost_eq(c.srgb_to_linear().r, 0.5, 0.002, "blanco por 0.5 lineal")

func test_un_color_del_vertice_que_el_material_no_usaba_no_cuenta() -> void:
	var out := ColorMerge.merge([_tri(_mat(Color(0.4, 0.4, 0.4)), 0.0, Color(0, 0, 0)), _tri(_mat(Color(1, 0, 0)), 2.0)])
	assert_almost_eq((out[0].arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[0].r, 0.4, 0.001)

func test_lo_que_brilla_lo_transparente_y_la_luz_quedan_aparte() -> void:
	var brilla := _mat(Color(1, 0.8, 0.4), "Farol_Luz")
	brilla.emission_enabled = true
	var vidrio := _mat(Color(0.6, 0.7, 0.8), "Cristal")
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ventana := _mat(Color(1, 0.9, 0.5), "Luz")
	var out := ColorMerge.merge([_tri(_mat(Color.RED)), _tri(brilla, 2.0), _tri(_mat(Color.BLUE), 4.0), _tri(vidrio, 6.0), _tri(ventana, 8.0)])
	assert_eq(out.size(), 4, "las dos lisas juntas y las otras tres como estaban")
	assert_eq(out[1].material, brilla)
	assert_eq(out[2].material, vidrio)
	assert_eq(out[3].material, ventana)

func test_distinta_rugosidad_o_caras_van_en_grupos_distintos() -> void:
	var metal := _mat(Color.GRAY, "Hierro", 0.4)
	var doble := _mat(Color.GREEN, "Hoja")
	doble.cull_mode = BaseMaterial3D.CULL_DISABLED
	var doble2 := _mat(Color.DARK_GREEN, "Hoja_Osc")
	doble2.cull_mode = BaseMaterial3D.CULL_DISABLED
	var out := ColorMerge.merge([_tri(_mat(Color.RED)), _tri(metal, 2.0), _tri(_mat(Color.BLUE), 4.0), _tri(doble, 6.0), _tri(doble2, 8.0)])
	assert_eq(out.size(), 3, "lo liso (2), las hojas de dos caras (2) y el hierro solo")
	assert_eq(int(out[0].juntadas), 2)
	assert_eq(int(out[1].juntadas), 2)
	assert_eq((out[1].material as StandardMaterial3D).cull_mode, BaseMaterial3D.CULL_DISABLED)
	assert_eq(out[2].material, metal, "uno solo en su grupo no se toca")

func test_sin_indices_se_numeran_y_una_sola_no_se_toca() -> void:
	var sola := _tri(_mat(Color.RED))
	assert_eq(ColorMerge.merge([sola]), [sola])
	var out := ColorMerge.merge([_tri(_mat(Color.RED), 0.0, null, false), _tri(_mat(Color.BLUE), 2.0)])
	assert_eq(Array(out[0].arrays[Mesh.ARRAY_INDEX]), [0, 1, 2, 3, 4, 5])

func test_la_obra_en_construccion_sabe_usar_el_color_del_vertice() -> void:
	var src := FileAccess.get_file_as_string("res://src/world/shaders/rise.gdshader")
	assert_true(src.contains("COLOR"), "rise.gdshader: un edificio juntado tiene el color en el vértice")

func test_con_mate_desde_lo_mate_va_junto_y_promedia_la_rugosidad() -> void:
	var a := _mat(Color.RED, "Tierra", 0.95)
	var b := _mat(Color.BLUE, "Piedra", 0.75)
	var brillo := _mat(Color.WHITE, "Charco", 0.2)
	assert_eq(ColorMerge.merge([_tri(a), _tri(b, 2.0), _tri(brillo, 4.0)]).size(), 3, "exacta (los edificios): cada una en su grupo")
	var out := ColorMerge.merge([_tri(a), _tri(b, 2.0), _tri(brillo, 4.0)], 0.55)
	assert_eq(out.size(), 2, "los caminos: lo mate junto, lo brillante aparte")
	assert_almost_eq((out[0].material as StandardMaterial3D).roughness, 0.85, 0.001, "el promedio")
	assert_eq(out[1].material, brillo)
