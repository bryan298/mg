shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Pasto (matas de GrassView). El color de la base sale del MISMO cálculo que el
//  terreno en ese punto (manchones de pasto seco y oscuro): la mata no se despega
//  del suelo. La punta, más clara y cálida. Viento con los uniformes globales.
//  La normal apunta hacia arriba (toda la mata se ilumina como el suelo).
// ═══════════════════════════════════════════════════════════════════════════

global uniform float global_wind_strength;
global uniform vec3 global_wind_dir;

uniform vec3 grass_lush : source_color = vec3(0.43, 0.53, 0.24);
uniform vec3 grass_dry : source_color = vec3(0.62, 0.59, 0.34);
uniform vec3 grass_dark : source_color = vec3(0.30, 0.41, 0.18);
uniform vec3 tip_tint : source_color = vec3(0.70, 0.72, 0.40);
uniform float dryness : hint_range(0.0, 1.0) = 0.25;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;

varying float v_h;
varying vec3 v_base;   // color del suelo en la raíz (por vértice: es parejo en toda la mata)

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
	           mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_h = UV.y;
	vec3 root_p = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float macro = clamp((fbm(root_p.xz * 0.010) - 0.5) * 1.7 + 0.5, 0.0, 1.0);
	float meso = fbm(root_p.xz * 0.085 + 31.0);
	float dry_amt = smoothstep(0.55, 0.92, macro) * (0.35 + dryness * 0.8);
	v_base = mix(grass_lush, grass_dry, clamp(dry_amt, 0.0, 1.0));
	v_base = mix(v_base, grass_dark, smoothstep(0.58, 0.86, meso) * 0.45);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wdir = normalize(global_wind_dir.xz + vec2(0.0001));
	float wave = sin(dot(wp.xz * 0.09, wdir) * 6.28 + TIME * 1.3) * 0.6 + vnoise(wp.xz * 0.15 + TIME * 0.25) * 0.4;
	float bend = wave * (0.25 + global_wind_strength * 2.0) * v_h * v_h * 0.35;
	vec3 local_wind = (inverse(MODEL_MATRIX) * vec4(wdir.x, 0.0, wdir.y, 0.0)).xyz;
	VERTEX += local_wind * bend;
	NORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec3 base = v_base;
	vec3 col = mix(base * 0.92, mix(base, tip_tint, 0.3) * 1.08, v_h);
	col = mix(col, vec3(0.92, 0.94, 0.97), snow_amount * v_h * 0.8);
	// La normal, arriba en el mundo también en la cara de atrás (si no, Godot la da
	// vuelta y la hoja queda negra).
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
