extends GutTest
## Las marcas del suelo (12-dic, GroundMarks): la aldea, la tierra pisada y la orilla de los campos.

func _choza(yaw: float = 0.0) -> Dictionary:
	return {"id": 1, "tipo": "choza", "pos": Vector3(100, 0, 100), "yaw": yaw, "estado": "lista"}

func test_debajo_de_la_obra_y_en_su_puerta_hay_tierra_pisada() -> void:
	var s := _choza()
	var info: Dictionary = Sites.BUILDINGS.choza
	assert_almost_eq(GroundMarks.site_values(Vector2(100, 100), s, info).g, 1.0, 0.001, "debajo")
	var door := Sites.door_of(s)
	var front := Vector2(door.x, door.z) + Vector2(0, 2.0)   # con giro 0 la puerta mira a +Z
	var back := Vector2(100, 100) - (Vector2(door.x, door.z) - Vector2(100, 100)) - Vector2(0, 2.0)
	assert_gt(GroundMarks.site_values(front, s, info).g, 0.6, "la lengua de la puerta")
	assert_lt(GroundMarks.site_values(back, s, info).g, 0.05, "detrás, pasto")

func test_la_puerta_gira_con_la_obra() -> void:
	var s := _choza(PI * 0.5)
	var info: Dictionary = Sites.BUILDINGS.choza
	var door := Sites.door_of(s)
	var out := (Vector2(door.x, door.z) - Vector2(100, 100)).normalized()
	assert_gt(GroundMarks.site_values(Vector2(door.x, door.z) + out * 2.0, s, info).g, 0.6)

func test_la_aldea_se_apaga_lejos() -> void:
	var s := _choza()
	var info: Dictionary = Sites.BUILDINGS.choza
	assert_almost_eq(GroundMarks.site_values(Vector2(105, 100), s, info).r, 1.0, 0.001, "al lado")
	assert_eq(GroundMarks.site_values(Vector2(160, 100), s, info).r, 0.0, "lejos")

func test_el_pozo_tiene_su_anillo_y_el_cementerio_no_se_pisa() -> void:
	var w := {"id": 2, "tipo": "pozo", "pos": Vector3(50, 0, 50), "yaw": 0.0}
	assert_gt(GroundMarks.site_values(Vector2(52.0, 50), w, Sites.BUILDINGS.pozo).g, 0.6, "alrededor del pozo")
	var c := {"id": 3, "tipo": "cementerio", "pos": Vector3(0, 0, 0), "yaw": 0.0}
	assert_eq(GroundMarks.site_values(Vector2(0, 0), c, Sites.BUILDINGS.cementerio).g, 0.0, "el cementerio es pasto")

func test_la_orilla_del_campo() -> void:
	var poly := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	assert_almost_eq(GroundMarks.field_value(Vector2(20, 10), poly), 1.0, 0.001, "en el borde")
	assert_gt(GroundMarks.field_value(Vector2(21.0, 10), poly), 0.3, "afuera, cerca")
	assert_eq(GroundMarks.field_value(Vector2(30, 10), poly), 0.0, "lejos")
	assert_eq(GroundMarks.field_value(Vector2(10, 10), poly), 0.0, "en el medio del campo")

func test_lo_humedo_es_mas_oscuro() -> void:
	var dry := TerrainPalette.face_color(5.0, 3.0, 0.0, 0.0, 1.6, 0.0, -0.5, 0.5, 0.0, -99.0, 0.0)
	var wet := TerrainPalette.face_color(5.0, 3.0, 0.0, 0.0, 1.6, 0.0, -0.5, 0.5, 0.0, -99.0, 0.95)
	assert_lt(wet.get_luminance(), dry.get_luminance())
