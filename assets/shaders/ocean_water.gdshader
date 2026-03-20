shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;

// ═══════════════════════════════════════════════════════════
//  ocean_water.gdshader — Océano realista con olas y espuma
//  Vertex displacement para olas, espuma depth-based en orillas,
//  fresnel, cáusticas, refracción y colores de profundidad.
// ═══════════════════════════════════════════════════════════

// ── Colores ──────────────────────────────────────────────────
uniform vec4 color_shallow   : source_color = vec4(0.12, 0.45, 0.50, 0.90);
uniform vec4 color_deep      : source_color = vec4(0.02, 0.08, 0.22, 0.98);
uniform vec4 color_foam      : source_color = vec4(0.85, 0.93, 0.97, 1.0);
uniform vec4 color_reflect   : source_color = vec4(0.45, 0.60, 0.78, 1.0);

// ── Ondas ────────────────────────────────────────────────────
uniform float wave_amplitude : hint_range(0.0, 2.0)  = 0.35;
uniform float wave_speed     : hint_range(0.1, 3.0)  = 0.6;
uniform float wave_scale     : hint_range(0.2, 4.0)  = 1.2;

// ── Superficie ───────────────────────────────────────────────
uniform float normal_strength   : hint_range(0.0, 2.0)  = 0.7;
uniform float fresnel_power     : hint_range(1.0, 8.0)  = 3.5;
uniform float fresnel_intensity : hint_range(0.0, 1.0)  = 0.5;
uniform float depth_max         : hint_range(1.0, 20.0) = 6.0;
uniform float caustic_strength  : hint_range(0.0, 0.5)  = 0.10;

// ── Espuma en orillas ────────────────────────────────────────
uniform float foam_width        : hint_range(0.0, 3.0)  = 1.2;
uniform float foam_intensity    : hint_range(0.0, 1.0)  = 0.7;
uniform float foam_speed        : hint_range(0.0, 2.0)  = 0.4;

// ── Depth / Screen textures ─────────────────────────────────
uniform sampler2D DEPTH_TEX : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEX : hint_screen_texture, filter_linear_mipmap;

varying vec3 world_pos;

// ═══════════════════════════════════════════════════════════
//  Funciones de ruido
// ═══════════════════════════════════════════════════════════

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); // quintic
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int oct) {
	float v = 0.0, a = 0.5;
	mat2 rot = mat2(vec2(0.866, -0.5), vec2(0.5, 0.866));
	for (int i = 0; i < oct; i++) {
		v += a * noise(p);
		p = rot * p * 2.1;
		a *= 0.5;
	}
	return v;
}

// ═══════════════════════════════════════════════════════════
//  Ondas oceánicas (multi-capa)
// ═══════════════════════════════════════════════════════════

float ocean_wave(vec2 pos, float t) {
	float w = 0.0;
	// Onda principal — grande y lenta
	w += sin(dot(pos, vec2(0.6, 0.4)) * wave_scale + t * wave_speed * 1.5) * 0.4;
	// Onda secundaria — dirección cruzada
	w += sin(dot(pos, vec2(-0.4, 0.7)) * wave_scale * 1.3 + t * wave_speed * 2.0 + 1.2) * 0.3;
	// Onda terciaria — detalle
	w += sin(dot(pos, vec2(0.25, -0.85)) * wave_scale * 2.0 + t * wave_speed * 2.5 + 3.5) * 0.15;
	// Onda cuarta — alta frecuencia
	w += sin(dot(pos, vec2(0.9, 0.1)) * wave_scale * 3.2 + t * wave_speed * 3.2 + 5.0) * 0.08;
	// Onda quinta — variedad
	w += sin(dot(pos, vec2(-0.7, -0.5)) * wave_scale * 1.8 + t * wave_speed * 1.8 + 2.3) * 0.12;
	// FBM orgánico
	w += (fbm(pos * 0.04 + vec2(t * 0.05, t * 0.03), 3) - 0.5) * 0.35;
	return w;
}

// ═══════════════════════════════════════════════════════════
//  VERTEX
// ═══════════════════════════════════════════════════════════

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wh = ocean_wave(world_pos.xz, TIME);
	VERTEX.y += wh * wave_amplitude;
}

// ═══════════════════════════════════════════════════════════
//  FRAGMENT
// ═══════════════════════════════════════════════════════════

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME;

	// ═══════ DEPTH (para espuma y color) ═══════
	float depth_raw = texture(DEPTH_TEX, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view_coords = INV_PROJECTION_MATRIX * ndc;
	view_coords.xyz /= view_coords.w;
	float scene_depth = -view_coords.z;
	float water_depth = -VERTEX.z;
	float depth_diff = scene_depth - water_depth;
	float depth_factor = clamp(depth_diff / depth_max, 0.0, 1.0);

	// ═══════ COLOR BASE (profundidad) ═══════
	vec3 col = mix(color_shallow.rgb, color_deep.rgb, depth_factor);

	// ═══════ NORMALES ANIMADAS ═══════
	float eps = 0.2;
	float hc = ocean_wave(wp, t);
	float hr = ocean_wave(wp + vec2(eps, 0.0), t);
	float hu = ocean_wave(wp + vec2(0.0, eps), t);
	float nx = (hc - hr) * normal_strength;
	float nz = (hc - hu) * normal_strength;

	// Detalle fino de normales
	float nd1 = noise(wp * 2.5 + vec2(t * 0.7, -t * 0.4)) * 2.0 - 1.0;
	float nd2 = noise(wp * 3.0 + vec2(-t * 0.5, t * 0.6) + vec2(4.3, 7.1)) * 2.0 - 1.0;
	nx += nd1 * normal_strength * 0.12;
	nz += nd2 * normal_strength * 0.12;

	NORMAL = normalize(vec3(nx, 1.0, nz));

	// ═══════ FRESNEL ═══════
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	col = mix(col, color_reflect.rgb, fresnel);

	// ═══════ CÁUSTICAS ═══════
	float c1 = fbm(wp * 0.15 + vec2(t * 0.12, t * 0.08), 3);
	float c2 = fbm(wp * 0.18 + vec2(-t * 0.10, t * 0.11) + vec2(5.0, 3.0), 3);
	float caustic = c1 * c2;
	caustic = pow(max(caustic, 0.0), 2.0) * caustic_strength;
	caustic *= (1.0 - depth_factor); // más visibles en zonas poco profundas
	col += vec3(caustic * 0.7, caustic * 0.9, caustic);

	// ═══════ ESPUMA EN ORILLAS (depth-based) ═══════
	// Línea de espuma principal — donde el agua toca la tierra
	float foam_edge = 1.0 - smoothstep(0.0, foam_width, depth_diff);

	// Patrón orgánico animado para la espuma
	float foam_t = t * foam_speed;
	float foam_n1 = fbm(wp * 1.8 + vec2(foam_t * 0.5, -foam_t * 0.3), 3);
	float foam_n2 = fbm(wp * 2.5 + vec2(-foam_t * 0.4, foam_t * 0.6) + vec2(7.0, 2.0), 2);
	float foam_pattern = mix(foam_n1, foam_n2, 0.5);
	foam_pattern = smoothstep(0.25, 0.55, foam_pattern);

	// Ondas de espuma que se acercan a la orilla
	float shore_wave = sin(depth_diff * 6.0 - t * wave_speed * 3.0) * 0.5 + 0.5;
	shore_wave = smoothstep(0.3, 0.7, shore_wave);

	// Combinar espuma
	float foam = foam_edge * mix(foam_pattern, shore_wave, 0.4) * foam_intensity;
	// Segunda línea de espuma más fina
	float foam_edge2 = 1.0 - smoothstep(0.0, foam_width * 0.4, depth_diff);
	foam = max(foam, foam_edge2 * foam_pattern * foam_intensity * 0.8);

	col = mix(col, color_foam.rgb, clamp(foam, 0.0, 1.0));

	// ═══════ REFRACCIÓN SUBTIL ═══════
	vec2 refract_offset = vec2(nx, nz) * 0.015;
	vec3 screen_col = texture(SCREEN_TEX, SCREEN_UV + refract_offset).rgb;
	col = mix(col, screen_col, (1.0 - depth_factor) * 0.12);

	// ═══════ BRILLO EN CRESTAS ═══════
	float wave_val = ocean_wave(wp, t) * 0.5 + 0.5;
	float crest = smoothstep(0.65, 0.85, wave_val) * 0.05;
	col += vec3(crest);

	// ═══════ SALIDA ═══════
	ALBEDO = col;
	ALPHA = mix(color_shallow.a, 1.0, depth_factor);
	METALLIC = 0.02;
	ROUGHNESS = mix(0.02, 0.15, clamp(foam, 0.0, 1.0)); // espuma es más matte
	SPECULAR = 0.6;
}
