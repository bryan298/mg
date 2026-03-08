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
	
	for px in range(w.MINIMAP_RES):
		for pz in range(w.MINIMAP_RES):
			var wx: float = (float(px) / float(w.MINIMAP_RES)) * ws
			var wz: float = (float(pz) / float(w.MINIMAP_RES)) * ws
			
			# Color según terreno
			var color: Color
			if w._is_water(wx, wz):
				color = Color(0.15, 0.40, 0.65)  # Agua azul
			else:
				color = w._get_ground_color(wx, wz)
				# Oscurecer bosques
				var fv: float = w._forest_noise.get_noise_2d(wx, wz)
				if fv > 0.1:
					color = color.darkened(clampf((fv - 0.1) * 0.4, 0.0, 0.15))
			
			w._minimap_image.set_pixel(px, pz, color)
	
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
	
	# Shader OPACO — usa discard para zonas reveladas
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D fog_map : filter_linear;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
	           mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.0; a *= 0.5; }
	return v;
}

void fragment() {
	float revealed = texture(fog_map, UV).r;
	
	// Si está completamente revelado, descartar (transparente)
	if (revealed > 0.98) {
		discard;
	}
	
	// Nubes animadas sobre la niebla
	vec2 cloud_uv = UV * 6.0 + vec2(TIME * 0.015, TIME * 0.01);
	float clouds = fbm(cloud_uv);
	float cloud2 = fbm(cloud_uv * 1.3 + vec2(TIME * -0.008, 0.02));
	float cloud_val = mix(clouds, cloud2, 0.5);
	
	// Color: negro denso con variación de nubes oscuras
	ALBEDO = vec3(cloud_val * 0.08, cloud_val * 0.05, cloud_val * 0.10);
	
	// Borde suave: semi-transparente solo en los bordes de lo revelado
	if (revealed > 0.3) {
		ALPHA = clamp((1.0 - revealed) / 0.7, 0.0, 1.0);
	} else {
		ALPHA = 1.0;  // Completamente opaco
	}
}
"""
	
	# Plano grande — cubre toda la vista incluso con ángulo de cámara
	var plane := PlaneMesh.new()
	plane.size = Vector2(ws * 1.5, ws * 1.5)
	
	w._fog_mesh = MeshInstance3D.new()
	w._fog_mesh.name = "FogOfWar"
	w._fog_mesh.mesh = plane
	w._fog_mesh.position = Vector3(ws / 2.0, 12.0, ws / 2.0)  # Alto: sobre todo
	w._fog_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("fog_map", w._fog_texture)
	mat.render_priority = 100  # Renderizar después de todo
	w._fog_mesh.material_override = mat
	
	w.add_child(w._fog_mesh)

func reveal_fog_circle(wx: float, wz: float, radius: int) -> void:
	"""Revelar un círculo en el fog dado coordenadas del mundo."""
	if w._fog_image == null: return
	var ws: float = w.world_size * 2.0
	var px: int = int(wx / ws * w.FOG_RES)
	var pz: int = int(wz / ws * w.FOG_RES)
	
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			if dx * dx + dz * dz > radius * radius: continue
			var fx: int = clampi(px + dx, 0, w.FOG_RES - 1)
			var fz: int = clampi(pz + dz, 0, w.FOG_RES - 1)
			# Gradiente suave en los bordes
			var dist: float = sqrt(float(dx * dx + dz * dz)) / float(radius)
			var intensity: float = clampf(1.0 - dist * dist, 0.0, 1.0)
			var current: float = w._fog_image.get_pixel(fx, fz).r
			if intensity > current:
				w._fog_image.set_pixel(fx, fz, Color(intensity, intensity, intensity))

func reveal_at(world_x: float, world_z: float, radius: int = w.FOG_REVEAL_RADIUS) -> void:
	"""Llamar desde aldeanos para revelar niebla."""
	if w._fog_image == null or w._fog_texture == null: return
	reveal_fog_circle(world_x, world_z, radius)
	w._fog_texture.update(w._fog_image)
