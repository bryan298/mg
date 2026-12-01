shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, specular_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Camino de tierra apisonada (RoadPlacement). UV.x cruza el camino (0…1),
//  UV.y avanza en metros. Todo procedural, en coordenadas del mundo para que dos
//  caminos que se cruzan no repitan el mismo dibujo.
//  - dos surcos de carreta un poco ondulados;
//  - piedritas sueltas fuera de los surcos;
//  - el pasto se come los bordes de forma irregular (no una cinta de borde recto);
//  - COLOR.a funde los extremos (lo pone RoadPlacement).
// ═══════════════════════════════════════════════════════════════════════════

uniform vec3 dirt_a : source_color = vec3(0.47, 0.38, 0.27);
uniform vec3 dirt_b : source_color = vec3(0.36, 0.29, 0.20);
uniform vec3 rut : source_color = vec3(0.27, 0.21, 0.15);
uniform vec3 grass : source_color = vec3(0.33, 0.46, 0.17);
uniform vec3 pebble : source_color = vec3(0.58, 0.55, 0.50);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;   // WeatherSystem: barro con lluvia

varying vec3 wp;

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
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = UV.x;
	float n = fbm(wp.xz * 0.7);
	float fine = vnoise(wp.xz * 5.0);

	vec3 col = mix(dirt_a, dirt_b, n) * (0.93 + fine * 0.12);

	// Surcos de carreta: dos bandas oscuras, onduladas con el ruido
	float wob = (n - 0.5) * 0.08;
	float r1 = 1.0 - smoothstep(0.035, 0.10, abs(u - 0.33 + wob));
	float r2 = 1.0 - smoothstep(0.035, 0.10, abs(u - 0.67 + wob));
	float ruts = max(r1, r2);
	col = mix(col, rut, ruts * 0.6);

	// Piedritas (fuera de los surcos)
	float peb = smoothstep(0.80, 0.86, vnoise(wp.xz * 8.0)) * (1.0 - ruts);
	col = mix(col, pebble * (0.85 + fine * 0.3), peb * 0.7);

	// Bordes: el pasto avanza sobre la tierra con un borde comido, no recto
	float edge = abs(u - 0.5) * 2.0;
	float ragged = edge + (fbm(wp.xz * 1.4 + 7.0) - 0.5) * 0.55;
	float g = smoothstep(0.50, 0.80, ragged);
	col = mix(col, grass * (0.85 + fine * 0.25), g);

	// Barro con lluvia: más oscuro y brillante en los surcos
	col *= 1.0 - wetness * (0.25 + ruts * 0.2);

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.5, wetness * (0.4 + ruts * 0.6));
	ALPHA = COLOR.a * (1.0 - smoothstep(0.78, 1.0, ragged));
}
