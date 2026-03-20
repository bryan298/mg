shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;

// ═══════════════════════════════════════════════════════════
//  lake_water.gdshader — Agua realista para lagos
//  Ondas suaves, reflejos fresnel, profundidad por color,
//  espuma en orillas, cáusticas y refracción subtil.
// ═══════════════════════════════════════════════════════════

// ── Colores ──────────────────────────────────────────────────
uniform vec4 color_shallow   : source_color = vec4(0.18, 0.56, 0.52, 0.88);
uniform vec4 color_deep      : source_color = vec4(0.04, 0.14, 0.28, 0.97);

uniform vec4 color_reflect   : source_color = vec4(0.50, 0.65, 0.82, 1.0);

// ── Ondas ────────────────────────────────────────────────────
uniform float wave_amplitude : hint_range(0.0, 0.5) = 0.08;
uniform float wave_speed     : hint_range(0.1, 3.0) = 0.7;
uniform float wave_scale     : hint_range(0.5, 8.0) = 2.0;

// ── Superficie ───────────────────────────────────────────────
uniform float normal_strength   : hint_range(0.0, 2.0)  = 0.6;
uniform float fresnel_power     : hint_range(1.0, 8.0)  = 3.5;
uniform float fresnel_intensity : hint_range(0.0, 1.0)  = 0.45;

uniform float depth_max         : hint_range(0.5, 10.0) = 3.0;
uniform float caustic_strength  : hint_range(0.0, 0.5)  = 0.12;

// ── Depth texture para espuma en orilla ──────────────────────
uniform sampler2D DEPTH_TEX : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEX : hint_screen_texture, filter_linear_mipmap;

varying vec3 world_pos;

// ═══════════════════════════════════════════════════════════
//  Funciones de hash y ruido (smooth)
// ═══════════════════════════════════════════════════════════

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); // quintic smoothstep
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
//  Ondas GerstnerLike suaves
// ═══════════════════════════════════════════════════════════

float wave_height(vec2 pos, float t) {
	float w = 0.0;
	// 4 capas de olas con distintas direcciones y frecuencias
	w += sin(dot(pos, vec2(0.7, 0.5)) * wave_scale + t * wave_speed * 1.8) * 0.35;
	w += sin(dot(pos, vec2(-0.5, 0.8)) * wave_scale * 1.4 + t * wave_speed * 2.2 + 1.5) * 0.25;
	w += sin(dot(pos, vec2(0.3, -0.9)) * wave_scale * 2.2 + t * wave_speed * 2.8 + 3.7) * 0.15;
	w += sin(dot(pos, vec2(0.85, 0.15)) * wave_scale * 3.5 + t * wave_speed * 3.5 + 5.2) * 0.08;
	// FBM sutil para romper repetición
	w += (fbm(pos * 0.08 + vec2(t * 0.06, t * 0.04), 3) - 0.5) * 0.3;
	return w;
}

// ═══════════════════════════════════════════════════════════
//  VERTEX
// ═══════════════════════════════════════════════════════════

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wh = wave_height(world_pos.xz, TIME);
	VERTEX.y += wh * wave_amplitude;
}

// ═══════════════════════════════════════════════════════════
//  FRAGMENT
// ═══════════════════════════════════════════════════════════

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME;

	// ═══════ DEPTH-BASED EFFECTS (foam + color) ═══════
	float depth_raw = texture(DEPTH_TEX, SCREEN_UV).r;
	// Reconstruir profundidad lineal
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view_coords = INV_PROJECTION_MATRIX * ndc;
	view_coords.xyz /= view_coords.w;
	float scene_depth = -view_coords.z;
	float water_depth = -VERTEX.z; // depth del fragmento de agua en view space
	float depth_diff = scene_depth - water_depth;
	float depth_factor = clamp(depth_diff / depth_max, 0.0, 1.0);

	// ═══════ COLOR BASE (profundidad) ═══════
	vec3 col = mix(color_shallow.rgb, color_deep.rgb, depth_factor);

	// ═══════ NORMALES ANIMADAS ═══════
	float eps = 0.15;
	float hc = wave_height(wp, t);
	float hr = wave_height(wp + vec2(eps, 0.0), t);
	float hu = wave_height(wp + vec2(0.0, eps), t);
	float nx = (hc - hr) * normal_strength;
	float nz = (hc - hu) * normal_strength;

	// Detalle fino en normales (alta frecuencia)
	float nd1 = noise(wp * 3.0 + vec2(t * 0.8, -t * 0.5)) * 2.0 - 1.0;
	float nd2 = noise(wp * 3.5 + vec2(-t * 0.6, t * 0.7) + vec2(5.5, 3.2)) * 2.0 - 1.0;
	nx += nd1 * normal_strength * 0.15;
	nz += nd2 * normal_strength * 0.15;

	NORMAL = normalize(vec3(nx, 1.0, nz));

	// ═══════ FRESNEL (reflejo en ángulos rasantes) ═══════
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	col = mix(col, color_reflect.rgb, fresnel);

	// ═══════ CÁUSTICAS ═══════
	float c1 = fbm(wp * 0.2 + vec2(t * 0.15, t * 0.1), 3);
	float c2 = fbm(wp * 0.25 + vec2(-t * 0.12, t * 0.14) + vec2(5.0, 3.0), 3);
	float caustic = c1 * c2;
	caustic = pow(max(caustic, 0.0), 2.0) * caustic_strength;
	// Cáusticas más visibles en zonas poco profundas
	caustic *= (1.0 - depth_factor);
	col += vec3(caustic * 0.8, caustic, caustic * 0.9);



	// ═══════ REFRACCIÓN SUBTIL ═══════
	vec2 refract_offset = vec2(nx, nz) * 0.02;
	vec3 screen_col = texture(SCREEN_TEX, SCREEN_UV + refract_offset).rgb;
	// Solo aplicar refracción donde hay profundidad (se ve el fondo)
	col = mix(col, screen_col, (1.0 - depth_factor) * 0.15);

	// ═══════ BRILLO EN CRESTAS ═══════
	float wave_val = wave_height(wp, t) * 0.5 + 0.5;
	float crest = smoothstep(0.6, 0.85, wave_val) * 0.06;
	col += vec3(crest);

	// ═══════ SALIDA ═══════
	ALBEDO = col;
	ALPHA = mix(color_shallow.a, color_deep.a, depth_factor);
	METALLIC = 0.02;
	ROUGHNESS = mix(0.02, 0.18, 1.0 - depth_factor);
	SPECULAR = 0.6;
}
