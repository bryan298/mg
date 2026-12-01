class_name MenuFaroScene
extends Node3D
## Fondo vivo del menú principal: un cabo con el faro encendido a la hora azul.
##
## Es una escena chica y aparte del mundo del juego (no carga WorldGenerator3D):
##   - un promontorio de acantilados armado con ruido, en low poly facetado como las
##     rocas del kit, con pasto arriba, roca en los cortes y canto rodado en la orilla;
##   - el faro del juego (LighthouseVisual) con su haz girando, y la bruma del juego
##     (bruma.gdshader) que el faro despeja alrededor;
##   - la casa del farero con la ventana prendida, pinos y piedras del kit, un barco
##     mercante que cruza al fondo;
##   - la cámara deriva despacio y deja el faro en el tercio derecho: la izquierda es
##     del menú.
## Todo sale de una semilla fija: el menú se ve siempre igual.

const SEED: int = 20261130
const CELL: float = 2.5
const N: int = 104                       ## celdas por lado del relieve (260 m)
const PLATEAU: float = 12.0              ## altura de la meseta del cabo
const TIP := Vector2(14.0, 6.0)          ## punta del cabo, donde va el faro
const ROOT_PT := Vector2(-150.0, -70.0)  ## de dónde sale el cabo (fuera de cuadro)
const NECK_R: float = 34.0
## Farallones: x, z, radio
const STACKS: Array[Vector3] = [Vector3(58, 34, 10), Vector3(40, 52, 6), Vector3(-118, 36, 8)]

const SKY_TOP := Color(0.08, 0.12, 0.30)
const SKY_HORIZON := Color(0.86, 0.52, 0.36)
const COL_GRASS := Color(0.27, 0.34, 0.19)
const COL_GRASS_DRY := Color(0.40, 0.40, 0.25)
const COL_ROCK := Color(0.33, 0.32, 0.31)
const COL_ROCK_DARK := Color(0.20, 0.20, 0.21)
const COL_SHINGLE := Color(0.47, 0.44, 0.39)

var _noise := FastNoiseLite.new()
var _warp := FastNoiseLite.new()
var _heights := PackedFloat32Array()
var _lighthouse: Node3D = null
var _beam_pivot: Node3D = null
var _camera: Camera3D = null
var _boat: Node3D = null
var _t: float = 0.0
var _fog_mat: ShaderMaterial = null
## false = la cámara queda donde la deja frame() (para renderizar fondos fijos).
var animate_camera: bool = true

func _ready() -> void:
	_noise.seed = SEED
	_noise.frequency = 0.035
	_noise.fractal_octaves = 4
	_warp.seed = SEED + 7
	_warp.frequency = 0.018
	_build_environment()
	_build_heights()
	_build_land()
	_build_sea()
	_build_lighthouse()
	_build_props()
	_build_boat()
	_build_bruma()
	_build_camera()
	_update_camera(0.0)
	_build_sound()

## Mar y viento de fondo (los mismos bucles del juego), por el bus Ambiente para que
## respete el volumen que eligió el jugador. Entran de a poco con el fundido del menú.
func _build_sound() -> void:
	var cfg = get_node_or_null("/root/GraphicsConfig")
	if cfg and cfg.has_method("ensure_audio_buses"):
		cfg.ensure_audio_buses()
	for pair in [["mar", -7.0], ["viento", -15.0]]:
		var path: String = "res://assets/audio/salmar/%s.ogg" % pair[0]
		if not ResourceLoader.exists(path): continue
		var st := load(path) as AudioStreamOggVorbis
		if st == null: continue
		st = st.duplicate()
		st.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Ambiente" if AudioServer.get_bus_index("Ambiente") >= 0 else "Master"
		p.volume_db = -60.0
		add_child(p)
		p.play()
		create_tween().tween_property(p, "volume_db", float(pair[1]), 3.0).set_trans(Tween.TRANS_SINE)
	_build_music()

## El tema de Salmar en el menú: entra a los 2 s y, cuando termina, vuelve después
## de 25 s de mar y viento.
var _music: AudioStreamPlayer = null
func _build_music() -> void:
	var path := "res://assets/audio/salmar/musica/tema.ogg"
	if not ResourceLoader.exists(path): return
	var st := (load(path) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
	st.loop = false
	_music = AudioStreamPlayer.new()
	_music.name = "Musica"
	_music.stream = st
	_music.bus = "Musica" if AudioServer.get_bus_index("Musica") >= 0 else "Master"
	add_child(_music)
	_music.finished.connect(func():
		if is_inside_tree():
			get_tree().create_timer(25.0).timeout.connect(func(): if is_instance_valid(_music): _music.play()))
	get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(_music): _music.play())

# ── Forma del cabo ──────────────────────────────────────────────────────────

## 0 en el mar abierto, 1 dentro del cabo. Una cápsula entre ROOT_PT y TIP, con el
## borde deformado por ruido (calas y salientes) y un islote suelto frente a la punta.
func _land_mask(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var w := Vector2(_warp.get_noise_2d(x, z), _warp.get_noise_2d(x + 300.0, z - 200.0)) * 30.0
	var q := p + w
	var ab := TIP - ROOT_PT
	var t := clampf((q - ROOT_PT).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := q.distance_to(ROOT_PT + ab * t)
	var r := lerpf(NECK_R + 10.0, NECK_R * 0.62, t)          # se afina hacia la punta
	var main := 1.0 - smoothstep(r - 9.0, r + 3.0, d)
	# Farallones sueltos frente a la costa: restos del cabo que el mar ya separó.
	var stacks := 0.0
	for st in STACKS:
		var sd: float = p.distance_to(Vector2(st.x, st.y)) + _noise.get_noise_2d(x * 3.0, z * 3.0) * 2.5
		stacks = maxf(stacks, (1.0 - smoothstep(st.z * 0.45, st.z, sd)) * 0.42)
	return maxf(main, stacks)

func _height(x: float, z: float) -> float:
	var m := _land_mask(x, z)
	# Acantilado: la meseta cae casi a pique en la última franja de la máscara.
	var cliff := smoothstep(0.08, 0.55, m)
	var top := PLATEAU + _noise.get_noise_2d(x, z) * 3.5 + _noise.get_noise_2d(x * 0.3, z * 0.3) * 6.0
	# Hacia el oeste el cabo se hunde en una loma suave: no es una pared pareja.
	top -= 6.0 * smoothstep(-20.0, -110.0, x) * (0.5 + 0.5 * _noise.get_noise_2d(x * 0.2, 9.0))
	# La punta se levanta un poco: el faro queda arriba de todo.
	top += 4.0 * (1.0 - smoothstep(0.0, 40.0, Vector2(x, z).distance_to(TIP)))
	var h := lerpf(-6.0, top, cliff)
	# Al pie del acantilado, una repisa de canto rodado apenas sobre el agua.
	if m > 0.02 and m < 0.12:
		h = maxf(h, 0.4 + _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.5)
	return h

func _build_heights() -> void:
	_heights.resize((N + 1) * (N + 1))
	for iz in N + 1:
		for ix in N + 1:
			var p := _grid_pos(ix, iz)
			_heights[iz * (N + 1) + ix] = _height(p.x, p.y)

func _grid_pos(ix: int, iz: int) -> Vector2:
	return Vector2(-N * CELL * 0.5 + ix * CELL, -N * CELL * 0.5 + iz * CELL)

## Altura bilineal del relieve ya armado (para apoyar el faro, la casa y los árboles).
func height_at(x: float, z: float) -> float:
	var fx := (x + N * CELL * 0.5) / CELL
	var fz := (z + N * CELL * 0.5) / CELL
	var ix := clampi(int(fx), 0, N - 1)
	var iz := clampi(int(fz), 0, N - 1)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var h00 := _heights[iz * (N + 1) + ix]
	var h10 := _heights[iz * (N + 1) + ix + 1]
	var h01 := _heights[(iz + 1) * (N + 1) + ix]
	var h11 := _heights[(iz + 1) * (N + 1) + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func _build_land() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for iz in N:
		for ix in N:
			var a := _v(ix, iz); var b := _v(ix + 1, iz)
			var c := _v(ix, iz + 1); var d := _v(ix + 1, iz + 1)
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) < -3.0: continue   # fondo de mar: no se ve
			# La diagonal alterna: sin el serrucho de una grilla toda igual.
			if (ix + iz) % 2 == 0:
				_tri(st, a, b, d, rng); _tri(st, a, d, c, rng)
			else:
				_tri(st, a, b, c, rng); _tri(st, b, d, c, rng)
	st.generate_normals()      # sin índice: cada cara con su normal (facetado)
	var mi := MeshInstance3D.new()
	mi.name = "Cabo"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true      # los COL_* están en sRGB: sin esto salían lavados, como nieve
	mat.roughness = 0.95
	mi.material_override = mat
	add_child(mi)

func _v(ix: int, iz: int) -> Vector3:
	var p := _grid_pos(ix, iz)
	# Un poco de jitter horizontal: los cortes de roca no quedan alineados a la grilla.
	var j := Vector2(_noise.get_noise_2d(p.x * 5.0, p.y * 5.0), _noise.get_noise_2d(p.y * 5.0, p.x * 5.0)) * CELL * 0.35
	return Vector3(p.x + j.x, _heights[iz * (N + 1) + ix], p.y + j.y)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, rng: RandomNumberGenerator) -> void:
	var n := (c - a).cross(b - a).normalized()
	var h := (a.y + b.y + c.y) / 3.0
	var slope := 1.0 - absf(n.y)
	var col: Color
	if h < 1.6 and slope < 0.45:
		col = COL_SHINGLE
	elif slope > 0.42 or h < 3.0:
		col = COL_ROCK.lerp(COL_ROCK_DARK, clampf((3.0 - h) / 6.0 + rng.randf() * 0.35, 0.0, 1.0))
		# Estratos: bandas más claras y más oscuras según la altura
		col = col.lightened(0.06 * sin(h * 1.7))
	else:
		col = COL_GRASS.lerp(COL_GRASS_DRY, clampf(0.5 + _noise.get_noise_2d(a.x * 2.0, a.z * 2.0), 0.0, 1.0) * 0.6)
		if slope > 0.25:                                  # borde: el pasto se gasta
			col = col.lerp(COL_ROCK, (slope - 0.25) * 3.0)
	col = col * (0.93 + rng.randf() * 0.12)
	col.a = 1.0
	for v in [a, b, c]:
		st.set_color(col)
		st.add_vertex(v)

# ── Mar, cielo y luz ────────────────────────────────────────────────────────

func _build_sea() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Mar"
	# Malla fina cerca (las olas se ven) y el resto del plano grande hasta el horizonte.
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	pm.subdivide_width = 300
	pm.subdivide_depth = 300
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/mar_menu.gdshader")
	mat.set_shader_parameter("sun_dir", _sun_dir())
	mat.set_shader_parameter("sky_low", SKY_HORIZON)
	mat.set_shader_parameter("sky_high", SKY_TOP)
	var rip := NoiseTexture2D.new()
	rip.width = 512; rip.height = 512
	rip.seamless = true
	rip.as_normal_map = true
	rip.bump_strength = 6.0
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 3
	rip.noise = fn
	mat.set_shader_parameter("ripple_tex", rip)
	mi.material_override = mat
	add_child(mi)
	var far := MeshInstance3D.new()
	far.name = "MarLejano"
	var fm := PlaneMesh.new()
	fm.size = Vector2(20000, 20000)
	far.mesh = fm
	far.position.y = -0.05
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fmat := mat.duplicate() as ShaderMaterial
	fmat.set_shader_parameter("amplitude", 0.0)
	far.material_override = fmat
	add_child(far)

## El sol se está poniendo detrás del faro (la cámara lo ve a contraluz): 3° sobre el
## horizonte, del lado del mar abierto. Devuelve la dirección HACIA el sol.
const SUN_ROT := Vector3(-3.0, 142.0, 0.0)
func _sun_dir() -> Vector3:
	return Basis.from_euler(SUN_ROT * (PI / 180.0)) * Vector3.BACK

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SKY_TOP
	sky_mat.sky_horizon_color = SKY_HORIZON
	sky_mat.sky_curve = 0.03
	sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.06)
	sky_mat.ground_horizon_color = Color(0.48, 0.36, 0.36)
	sky_mat.sun_angle_max = 7.0
	sky_mat.sun_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.44, 0.33, 0.36)
	env.fog_density = 0.0011
	env.fog_sun_scatter = 0.12
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.08
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0012
	env.volumetric_fog_albedo = Color(0.70, 0.70, 0.76)
	env.volumetric_fog_length = 520.0
	env.volumetric_fog_detail_spread = 3.0
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sol"
	sun.light_color = Color(1.0, 0.60, 0.40)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300.0
	sun.rotation = SUN_ROT * (PI / 180.0)
	add_child(sun)
	# Luz de cielo fría desde el otro lado: la cara del cabo que da a la cámara no queda negra.
	var fill := DirectionalLight3D.new()
	fill.name = "Cielo"
	fill.light_color = Color(0.45, 0.52, 0.75)
	fill.light_energy = 0.25
	fill.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0.0)
	add_child(fill)

# ── Faro, casa y vegetación ─────────────────────────────────────────────────

func _build_lighthouse() -> void:
	_lighthouse = Node3D.new()
	_lighthouse.name = "Faro"
	_lighthouse.position = Vector3(TIP.x, height_at(TIP.x, TIP.y) - 0.3, TIP.y)
	add_child(_lighthouse)
	LighthouseVisual.build(_lighthouse, false)
	var lbl := _lighthouse.get_node_or_null("Label")
	if lbl: lbl.queue_free()                       # el cartel es del juego, no del menú
	LighthouseVisual.set_lit(_lighthouse, true, 260.0)
	LighthouseVisual.set_beam_strength(_lighthouse, 1.0)
	_beam_pivot = _lighthouse.get_node_or_null("Lantern/BeamPivot")
	# En el menú el haz lo dibuja el cono. Con el foco a 4× en la niebla volumétrica,
	# el borde del claro que abre el faro en la bruma se encendía como un arco punteado.
	var spot := _lighthouse.find_child("Beam", true, false) as SpotLight3D
	if spot: spot.light_volumetric_fog_energy = 0.6

func _place(path: String, x: float, z: float, scale_f: float, rot_y: float, sink: float = 0.15) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var ps: PackedScene = load(path)
	var n: Node3D = ps.instantiate()
	n.position = Vector3(x, height_at(x, z) - sink, z)
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale_f
	add_child(n)
	return n

func _slope_at(x: float, z: float) -> float:
	var dx := height_at(x + 1.5, z) - height_at(x - 1.5, z)
	var dz := height_at(x, z + 1.5) - height_at(x, z - 1.5)
	return Vector2(dx, dz).length() / 3.0

func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 3
	# La casa del farero, a sotavento del faro, con la ventana encendida.
	var hx := TIP.x - 17.0
	var hz := TIP.y - 9.0
	var house := _place("res://assets/buildings/salmar/stone_house.glb", hx, hz, 1.0, deg_to_rad(35.0), 0.3)
	if house:
		var win := OmniLight3D.new()
		win.light_color = Color(1.0, 0.72, 0.42)
		win.light_energy = 2.2
		win.omni_range = 9.0
		win.position = Vector3(0, 2.0, 3.2)
		house.add_child(win)
	# Pinos en grupos sobre la meseta, nunca encima del faro ni de la casa
	var pines := ["res://assets/trees/salmar/pine_large.glb", "res://assets/trees/salmar/pine_medium.glb", "res://assets/trees/salmar/pine_small.glb"]
	var placed := 0
	var tries := 0
	while placed < 90 and tries < 1400:
		tries += 1
		var x := rng.randf_range(-125.0, 0.0)
		var z := rng.randf_range(-110.0, 40.0)
		if _land_mask(x, z) < 0.75 or _slope_at(x, z) > 0.35: continue
		if Vector2(x, z).distance_to(TIP) < 26.0 or Vector2(x, z).distance_to(Vector2(hx, hz)) < 10.0: continue
		# Ralea hacia la punta: el viento del mar no deja crecer el bosque
		if _noise.get_noise_2d(x * 0.6, z * 0.6) < -0.05 + 0.3 * smoothstep(-60.0, 0.0, x): continue
		_place(pines[rng.randi() % 3], x, z, rng.randf_range(1.5, 2.3), rng.randf() * TAU)
		placed += 1
	# Matas y helechos sueltos, rocas en los bordes y troncos en la repisa
	var bushes := ["res://assets/ground/salmar/mata_a.glb", "res://assets/ground/salmar/mata_b.glb", "res://assets/ground/salmar/helecho.glb", "res://assets/ground/salmar/flores_blancas.glb"]
	for i in 70:
		var x := rng.randf_range(-110.0, TIP.x + 14.0)
		var z := rng.randf_range(-100.0, 30.0)
		if _land_mask(x, z) < 0.7 or _slope_at(x, z) > 0.4: continue
		if Vector2(x, z).distance_to(TIP) < 5.0: continue
		_place(bushes[rng.randi() % bushes.size()], x, z, rng.randf_range(0.8, 1.3), rng.randf() * TAU, 0.05)
	var rocks := ["res://assets/ground/salmar/roca_a.glb", "res://assets/ground/salmar/roca_b.glb", "res://assets/ground/salmar/roca_c.glb", "res://assets/ground/salmar/piedra_grande.glb"]
	for i in 40:
		var x := rng.randf_range(-120.0, 70.0)
		var z := rng.randf_range(-110.0, 60.0)
		var m := _land_mask(x, z)
		if m < 0.03 or m > 0.35: continue                 # solo en el borde y en la repisa
		_place(rocks[rng.randi() % rocks.size()], x, z, rng.randf_range(1.2, 2.8), rng.randf() * TAU, 0.4)
	for i in 6:
		var x := rng.randf_range(-60.0, 40.0)
		var z := rng.randf_range(-40.0, 40.0)
		var h := height_at(x, z)
		if h < 0.2 or h > 1.4: continue
		_place("res://assets/ground/salmar/tronco_deriva.glb", x, z, 1.2, rng.randf() * TAU, 0.1)

func _build_boat() -> void:
	if not ResourceLoader.exists("res://assets/boats/merchant_boat.glb"): return
	_boat = (load("res://assets/boats/merchant_boat.glb") as PackedScene).instantiate()
	_boat.name = "Mercante"
	add_child(_boat)
	var lamp := OmniLight3D.new()                        # farol de popa
	lamp.light_color = Color(1.0, 0.7, 0.4)
	lamp.light_energy = 1.6
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, 3.0, 4.5)
	_boat.add_child(lamp)

func _build_bruma() -> void:
	if not ResourceLoader.exists("res://assets/shaders/bruma.gdshader"): return
	var fog := FogVolume.new()
	fog.name = "Bruma"
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fog.size = Vector3(900.0, 30.0, 900.0)
	fog.position = Vector3(0, 12.0, 0)
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = load("res://assets/shaders/bruma.gdshader")
	_fog_mat.set_shader_parameter("base_density", 0.0055)
	_fog_mat.set_shader_parameter("night_factor", 0.8)
	_fog_mat.set_shader_parameter("night_glow", 0.6)
	_fog_mat.set_shader_parameter("height_falloff", 0.16)
	# El faro despeja la bruma alrededor: el pilar del juego, visto desde el menú.
	var arr: Array = [Vector4(_lighthouse.position.x, _lighthouse.position.y, _lighthouse.position.z, 70.0)]
	while arr.size() < 8: arr.append(Vector4.ZERO)
	_fog_mat.set_shader_parameter("faros", arr)
	_fog_mat.set_shader_parameter("faro_count", 1)
	fog.material = _fog_mat
	add_child(fog)

# ── Cámara y animación ──────────────────────────────────────────────────────

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "CamaraMenu"
	_camera.fov = 48.0
	_camera.far = 12000.0     # el mar lejano llega al horizonte (con 1500 se veía el "suelo" del cielo, una franja oscura)
	add_child(_camera)
	_camera.make_current()

## La cámara mira el cabo desde el mar y deriva en un arco corto (un ciclo cada 80 s).
## El punto al que apunta queda a la izquierda del faro: el faro cae en el tercio derecho.
func _update_camera(t: float) -> void:
	if _camera == null or _lighthouse == null: return
	var focus := _lighthouse.position + Vector3(0, 2.0, 0)
	var ang := deg_to_rad(118.0 + 9.0 * sin(t * TAU / 80.0))
	var dist := 150.0 + 8.0 * sin(t * TAU / 53.0)
	var pos := focus + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	pos.y = 30.0 + 3.0 * sin(t * TAU / 37.0)
	_camera.global_position = pos
	_camera.look_at(focus, Vector3.UP)
	# Corre la mirada hacia la izquierda de la pantalla: el faro queda a la derecha.
	_camera.rotate_object_local(Vector3.UP, deg_to_rad(12.0))

## Encuadre fijo: desde qué ángulo (grados alrededor del faro), distancia y altura se
## mira, cuánto se corre la mirada (yaw_offset, grados) y hacia dónde apunta el haz.
## Lo usa tools/render/fondos_carga.gd para las pantallas de carga.
func frame(ang_deg: float, dist: float, height: float, yaw_offset: float, beam_deg: float, look_up: float = 2.0) -> void:
	animate_camera = false
	var focus := _lighthouse.position + Vector3(0, look_up, 0)
	var ang := deg_to_rad(ang_deg)
	_camera.global_position = focus + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	_camera.global_position.y = height
	_camera.look_at(focus, Vector3.UP)
	_camera.rotate_object_local(Vector3.UP, deg_to_rad(yaw_offset))
	if _beam_pivot: _beam_pivot.rotation.y = deg_to_rad(beam_deg)

func _process(delta: float) -> void:
	_t += delta
	if animate_camera:
		_update_camera(_t)
	else:
		delta = 0.0
	if _beam_pivot:
		_beam_pivot.rotation.y += delta * TAU / 12.0        # una vuelta cada 12 s, como en el juego
	if _boat:
		# Cruza de derecha a izquierda muy lejos, con el cabeceo de la ola, y vuelve a entrar.
		# Pasa por detrás del faro, sobre el camino de luz del sol: se lee a contraluz.
		var u := fmod(_t / 150.0 + 0.35, 1.0)
		var x := lerpf(420.0, -320.0, u)
		var z := -260.0
		_boat.position = Vector3(x, 0.2 + sin(_t * 1.3) * 0.25, z)
		_boat.rotation = Vector3(sin(_t * 0.9) * 0.04, deg_to_rad(90.0), sin(_t * 1.3) * 0.05)
