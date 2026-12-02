class_name Water
extends Node3D
## El mar alrededor de la isla: un plano subdividido (para las ondas) con el shader
## de agua, a la altura del nivel del mar. Cubre el mundo con margen; más allá lo
## tapa la niebla de distancia.

const SHADER := preload("res://src/world/shaders/water.gdshader")
const MARGIN: float = 1400.0

var material: ShaderMaterial = null

func build(t: TerrainData) -> void:
	for c in get_children(): c.queue_free()
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("normal_a", _normal_tex(11, 0.012))
	material.set_shader_parameter("normal_b", _normal_tex(23, 0.02))
	material.set_shader_parameter("foam_noise", _noise_tex(37, 0.03, false))
	var size := t.world_size() + MARGIN * 2.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 300
	plane.subdivide_depth = 300
	var mi := MeshInstance3D.new()
	mi.name = "Mar"
	mi.mesh = plane
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(t.world_size() * 0.5, t.sea_level, t.world_size() * 0.5)
	add_child(mi)

func _noise_tex(s: int, freq: float, normal: bool) -> NoiseTexture2D:
	var nz := FastNoiseLite.new()
	nz.seed = s
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = nz
	tex.generate_mipmaps = true
	if normal:
		tex.as_normal_map = true
		tex.bump_strength = 6.0
	return tex

func _normal_tex(s: int, freq: float) -> NoiseTexture2D:
	return _noise_tex(s, freq, true)
