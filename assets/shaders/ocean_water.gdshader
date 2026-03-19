shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// ═══════════════════════════════════════════════════════════
//  ocean_water.gdshader — Océano abierto
//  SIN vertex displacement — todo visual en fragment
//  Esto evita la cuadrícula visible en mallas con pocas subdivisiones
// ═══════════════════════════════════════════════════════════

uniform vec4 color_base : source_color = vec4(0.05, 0.20, 0.42, 1.0);
uniform vec4 color_deep : source_color = vec4(0.02, 0.08, 0.22, 1.0);
uniform vec4 color_crest : source_color = vec4(0.08, 0.35, 0.48, 1.0);
uniform vec4 color_foam : source_color = vec4(0.78, 0.88, 0.94, 1.0);

uniform float wave_speed : hint_range(0.01, 1.0) = 0.15;
uniform float wave_scale : hint_range(0.5, 8.0) = 2.0;
uniform float detail_scale : hint_range(2.0, 20.0) = 6.0;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.5;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.3;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.5;
uniform float fresnel_intensity : hint_range(0.0, 0.4) = 0.18;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	mat2 rot = mat2(vec2(0.87, -0.48), vec2(0.48, 0.87));
	for (int i = 0; i < 4; i++) {
		v += a * noise(p); p = rot * p * 2.0; a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// NO vertex displacement — evita la cuadrícula
}

void fragment() {
	vec2 wp = world_pos.xz;
	float t = TIME * wave_speed;

	// Olas principales
	float w1 = sin(wp.x * wave_scale * 0.7 + wp.y * wave_scale * 0.3 + t * 2.5);
	float w2 = sin(wp.x * wave_scale * -0.3 + wp.y * wave_scale * 0.8 + t * 3.0 + 1.2);
	float w3 = sin((wp.x - wp.y) * wave_scale * 0.5 + t * 2.0 + 2.8);
	float wave_main = (w1 + w2 * 0.7 + w3 * 0.4) * 0.33;

	// Detalle fino
	float d1 = sin(wp.x * detail_scale + t * 5.0) * cos(wp.y * detail_scale * 0.9 + t * 4.2);
	float d2 = sin(wp.x * detail_scale * 1.3 + t * 5.5 + 1.0) * cos(wp.y * detail_scale * 1.2 + t * 4.8 + 0.7);
	float detail = (d1 + d2 * 0.5) * 0.12;

	float wave_01 = (wave_main + detail) * 0.5 + 0.5;

	// Color
	vec3 col = mix(color_deep.rgb, color_base.rgb, wave_01);
	col = mix(col, color_crest.rgb, smoothstep(0.55, 0.80, wave_01) * 0.35);

	// Espuma
	float foam_wave = smoothstep(0.72, 0.92, wave_01);
	float fn1 = fbm(wp * 3.5 + vec2(t * 0.6, t * 0.4));
	float fn2 = fbm(wp * 5.0 + vec2(-t * 0.8, t * 0.7));
	float foam = foam_wave * mix(fn1, fn2, 0.5);
	foam = smoothstep(0.2, 0.5, foam) * foam_amount;
	col = mix(col, color_foam.rgb, foam);

	// Normales
	float nx = cos(wp.x * wave_scale * 1.4 + wp.y * 0.5 + t * 3.0) * normal_strength;
	float nz = cos(wp.y * wave_scale * 1.2 - wp.x * 0.3 + t * 2.6 + 1.0) * normal_strength;
	float nx2 = cos(wp.x * detail_scale * 0.8 + t * 4.5) * normal_strength * 0.3;
	float nz2 = cos(wp.y * detail_scale * 0.7 + t * 4.0 + 0.5) * normal_strength * 0.3;
	NORMAL = normalize(vec3(nx + nx2, 1.0, nz + nz2));

	// Fresnel
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	col = mix(col, vec3(0.45, 0.58, 0.72), fresnel);

	ALBEDO = col;
	METALLIC = 0.1;
	ROUGHNESS = mix(0.08, 0.35, foam);
	SPECULAR = 0.4;
}
