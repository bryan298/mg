extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_grass_shader.gd — Test de regresión: césped con normal
##  en world space (no view space) para iluminación consistente.
## ═══════════════════════════════════════════════════════════


func test_grass_shader_exists() -> void:
	assert_true(
		ResourceLoader.exists("res://assets/shaders/grass_blade.gdshader"),
		"El shader grass_blade.gdshader debe existir"
	)


func test_grass_shader_no_hardcoded_normal() -> void:
	"""El shader NO debe tener NORMAL = vec3(0,1,0) hardcodeado en fragment.
	Eso causa iluminación dependiente de la cámara (oscuro al girar 180°).
	Debe usar VIEW_MATRIX para transformar world-up a view space."""
	var shader: Shader = load("res://assets/shaders/grass_blade.gdshader")
	assert_not_null(shader, "El shader de césped debe cargarse")
	var code: String = shader.code
	# No debe tener el patrón problemático: NORMAL = vec3(0.0, 1.0, 0.0)
	assert_false(
		code.find("NORMAL = vec3(0.0, 1.0, 0.0)") >= 0,
		"NORMAL no debe ser vec3(0,1,0) hardcodeado — causa oscurecimiento al girar cámara"
	)


func test_grass_shader_uses_view_matrix_for_normal() -> void:
	"""El shader debe usar VIEW_MATRIX para transformar la normal
	de world space a view space correctamente."""
	var shader: Shader = load("res://assets/shaders/grass_blade.gdshader")
	var code: String = shader.code
	assert_true(
		code.find("VIEW_MATRIX") >= 0,
		"El shader debe usar VIEW_MATRIX para transformar normales de world→view space"
	)
