shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// ═══════════════════════════════════════════════════════════
//  lake_water.gdshader — Lago low-poly con movimiento visible
//  Combina noise orgánico con ondas sinusoidales diagonales
//  para evitar bandas pero tener movimiento claro.
// ═══════════════════════════════════════════════════════════

uniform vec4 color_shallow : source_color = vec4(0.11, 0.46, 0.54, 1.0);
uniform vec4 color_mid : source_color = vec4(0.06, 0.28, 0.42, 1.0);
uniform vec4 color_deep : source_color = vec4(0.03, 0.14, 0.28, 1.0);
uniform vec4 color_sparkle : source_color = vec4(0.50, 0.78, 0.88, 1.0);
uniform vec4 sky_color : source_color = vec4(0.48, 0.62, 0.78, 1.0);

uniform float normal_strength : hint_range(0.0, 0.8) = 0.30;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.8;
uniform float fresnel_intensity : hint_range(0.0, 0.5) = 0.28;

varying vec3 world_pos;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p = rot * p * 2.1;
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME;

	// ═══════ ONDAS (noise + sinusoidales diagonales) ═══════
	// Capa 1: FBM que se mueve — patrón orgánico
	float n1 = fbm(wp * 0.08 + vec2(t * 0.12, t * 0.08));
	float n2 = fbm(wp * 0.11 + vec2(-t * 0.09, t * 0.06) + vec2(7.3, 3.1));

	// Capa 2: Ondas diagonales (NO horizontales/verticales = sin bandas)
	// Dirección 1: diagonal 30°
	float diag1 = sin((wp.x * 0.87 + wp.y * 0.5) * 1.8 + t * 0.8) * 0.15;
	// Dirección 2: diagonal 120°
	float diag2 = sin((wp.x * -0.5 + wp.y * 0.87) * 2.2 + t * 1.1 + 2.0) * 0.10;
	// Dirección 3: diagonal 75°
	float diag3 = sin((wp.x * 0.26 + wp.y * 0.97) * 3.0 + t * 1.4 + 4.5) * 0.06;

	float wave = mix(n1, n2, 0.5) + diag1 + diag2 + diag3;
	wave = clamp(wave, 0.0, 1.0);

	// ═══════ DETALLE FINO (onditas rápidas) ═══════
	float ripple = noise(wp * 0.35 + vec2(t * 0.4, -t * 0.3));
	float ripple2 = noise(wp * 0.5 + vec2(-t * 0.35, t * 0.45) + vec2(3.7, 8.2));
	float detail = mix(ripple, ripple2, 0.5) * 0.15;
	wave = clamp(wave + detail, 0.0, 1.0);

	// ═══════ COLOR ═══════
	vec3 col;
	if (wave < 0.4) {
		col = mix(color_deep.rgb, color_mid.rgb, wave / 0.4);
	} else {
		col = mix(color_mid.rgb, color_shallow.rgb, (wave - 0.4) / 0.6);
	}

	// ═══════ SPARKLES ═══════
	float sp = noise(wp * 3.0 + vec2(t * 0.5, t * 0.4));
	float sp2 = noise(wp * 4.5 + vec2(-t * 0.6, t * 0.35));
	float sparkle = sp * sp2;
	sparkle = pow(max(sparkle, 0.0), 3.5) * 0.15;
	sparkle *= smoothstep(0.5, 0.7, wave);
	col = mix(col, color_sparkle.rgb, sparkle);

	// ═══════ NORMALES ═══════
	float eps = 0.3;
	float hc = fbm(wp * 0.08 + vec2(t * 0.12, t * 0.08));
	float hr = fbm((wp + vec2(eps, 0.0)) * 0.08 + vec2(t * 0.12, t * 0.08));
	float hu = fbm((wp + vec2(0.0, eps)) * 0.08 + vec2(t * 0.12, t * 0.08));
	// Agregar las ondas diagonales a las normales
	float nd1 = cos((wp.x * 0.87 + wp.y * 0.5) * 1.8 + t * 0.8) * 0.15;
	float nx = (hc - hr) * normal_strength + nd1 * normal_strength * 0.5;
	float nz = (hc - hu) * normal_strength + nd1 * normal_strength * 0.3;
	NORMAL = normalize(vec3(nx, 1.0, nz));

	// ═══════ FRESNEL ═══════
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	col = mix(col, sky_color.rgb, fresnel);

	// ═══════ SALIDA ═══════
	ALBEDO = col;
	METALLIC = 0.10;
	ROUGHNESS = 0.12;
	SPECULAR = 0.45;
}
