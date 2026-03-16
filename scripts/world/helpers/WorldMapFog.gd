class_name WorldMapFog
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldMapFog.gd — Generación de Minimapa y Fog of War
## ═══════════════════════════════════════════════════════════

var w: Variant  # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world

func generate_minimap_image() -> void:
	"""Generar imagen top-down del terreno para el minimapa."""
	var ws: float = w.world_size * 2.0
	w._minimap_image = Image.create(w.MINIMAP_RES, w.MINIMAP_RES, false, Image.FORMAT_RGB8)
	
	if w._world_gen_cpp:
		# ── C++ path: genera todos los colores de una vez ──
		var pixel_data: PackedColorArray = w._world_gen_cpp.generate_minimap_data(w, ws, w.MINIMAP_RES)
		for px in range(w.MINIMAP_RES):
			for pz in range(w.MINIMAP_RES):
				w._minimap_image.set_pixel(px, pz, pixel_data[px * w.MINIMAP_RES + pz])
	else:
		# ── GDScript fallback con yields ──
		for px in range(w.MINIMAP_RES):
			for pz in range(w.MINIMAP_RES):
				var wx: float = (float(px) / float(w.MINIMAP_RES)) * ws
				var wz: float = (float(pz) / float(w.MINIMAP_RES)) * ws
				var color: Color
				if w.is_water_at(wx, wz):
					color = Color(0.15, 0.40, 0.65)
				else:
					color = w._get_ground_color(wx, wz)
					var fv: float = w._forest_noise.get_noise_2d(wx, wz)
					if fv > 0.1:
						color = color.darkened(clampf((fv - 0.1) * 0.4, 0.0, 0.15))
				w._minimap_image.set_pixel(px, pz, color)
			if px % 50 == 0:
				await w.get_tree().process_frame
	
	# Marcar campamento
	var cx: int = int(w._center.x / ws * w.MINIMAP_RES)
	var cz: int = int(w._center.z / ws * w.MINIMAP_RES)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var mpx: int = clampi(cx + dx, 0, w.MINIMAP_RES - 1)
			var mpz: int = clampi(cz + dz, 0, w.MINIMAP_RES - 1)
			w._minimap_image.set_pixel(mpx, mpz, Color(1.0, 0.8, 0.2))  # Amarillo
	
	# Marcar parches de bayas
	for patch in w.berry_patches:
		var bpx: int = int(patch.center.x / ws * w.MINIMAP_RES)
		var bpz: int = int(patch.center.z / ws * w.MINIMAP_RES)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var mpx: int = clampi(bpx + dx, 0, w.MINIMAP_RES - 1)
				var mpz: int = clampi(bpz + dz, 0, w.MINIMAP_RES - 1)
				w._minimap_image.set_pixel(mpx, mpz, Color(0.8, 0.2, 0.5))  # Rosa/berry
	
	w._minimap_texture = ImageTexture.create_from_image(w._minimap_image)

func setup_fog_of_war() -> void:
	var ws: float = w.world_size * 2.0
	
	# Crear imagen negra (no explorado)
	w._fog_image = Image.create(w.FOG_RES, w.FOG_RES, false, Image.FORMAT_L8)
	w._fog_image.fill(Color.BLACK)
	
	# Revelar zona del campamento al inicio
	reveal_fog_circle(w._center.x, w._center.z, w.FOG_REVEAL_RADIUS + 5)
	
	w._fog_texture = ImageTexture.create_from_image(w._fog_image)
	
	# ═══ Shader de Nubes estilo Farthest Frontier ═══
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D fog_map : filter_linear;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
	           mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

// 4 octavas (antes: 6 + domain warping = ~18 muestras → ahora ~8)
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = rot * p * 2.0 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	float revealed = texture(fog_map, UV).r;
	
	if (revealed > 0.95) {
		discard;
	}
	
	// Nubes: 1 capa de FBM con viento (antes: 5 llamadas fbm → ahora 2)
	vec2 wind = vec2(TIME * 0.008, TIME * 0.004);
	float clouds = fbm(UV * 4.0 + wind);
	float detail = fbm(UV * 8.0 - wind * 0.5 + vec2(5.2, 1.3));
	float density = smoothstep(0.2, 0.7, mix(clouds, detail, 0.35));
	
	// Color de nube
	vec3 cloud_white = vec3(0.95, 0.95, 0.97);
	vec3 cloud_shadow = vec3(0.78, 0.80, 0.88);
	vec3 color = mix(cloud_shadow, cloud_white, density);
	
	ALBEDO = color;
	
	// Alpha: opaco en no explorado
	float cloud_alpha = 1.0;
	if (revealed > 0.05) {
		cloud_alpha = smoothstep(0.95, 0.05, revealed);
		cloud_alpha *= density * 0.3 + 0.7;
	}
	
	if (cloud_alpha < 0.01) {
		discard;
	}
	
	ALPHA = cloud_alpha;
}
"""
	
	# Plano que cubre el mapa — tamaño EXACTO del mundo para alinear UVs 1:1
	var plane := PlaneMesh.new()
	plane.size = Vector2(ws, ws)
	
	w._fog_mesh = MeshInstance3D.new()
	w._fog_mesh.name = "CloudFog"
	w._fog_mesh.mesh = plane
	w._fog_mesh.position = Vector3(ws / 2.0, 15.0, ws / 2.0)
	w._fog_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("fog_map", w._fog_texture)
	mat.render_priority = 100
	w._fog_mesh.material_override = mat
	w._fog_mesh.transparency = 0.5  # Indicar que tiene transparencia
	
	w.add_child(w._fog_mesh)

func reveal_fog_circle(wx: float, wz: float, radius: int) -> void:
	"""Revelar un círculo en el fog dado coordenadas del mundo."""
	if w._fog_image == null: return
	var ws: float = w.world_size * 2.0
	var px: int = int(wx / ws * w.FOG_RES)
	var pz: int = int(wz / ws * w.FOG_RES)
	
	var changed: bool = false
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			if dx * dx + dz * dz > radius * radius: continue
			var fx: int = clampi(px + dx, 0, w.FOG_RES - 1)
			var fz: int = clampi(pz + dz, 0, w.FOG_RES - 1)
			var dist: float = sqrt(float(dx * dx + dz * dz)) / float(radius)
			var intensity: float = clampf(1.0 - dist * dist, 0.0, 1.0)
			var current: float = w._fog_image.get_pixel(fx, fz).r
			if intensity > current:
				w._fog_image.set_pixel(fx, fz, Color(intensity, intensity, intensity))
				changed = true
	
	if changed:
		w._fog_dirty = true  # Marcar para flush

func reveal_at(world_x: float, world_z: float, radius: int = w.FOG_REVEAL_RADIUS) -> void:
	"""Acumular revelación — NO actualiza textura GPU inmediatamente."""
	if w._fog_image == null: return
	reveal_fog_circle(world_x, world_z, radius)

func flush_fog() -> void:
	"""Enviar cambios acumulados a la GPU. Llamar 1 vez por frame max."""
	if w._fog_dirty and w._fog_texture != null and w._fog_image != null:
		w._fog_texture.update(w._fog_image)
		w._fog_dirty = false
