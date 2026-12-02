shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, specular_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Camino empedrado (RoadPlacement), como las plazas de docs/referencias/.
//  UV.x cruza el camino (0…1) y UV.y avanza en metros. Todo es procedural, en
//  coordenadas del mundo, así dos caminos que se cruzan no repiten el dibujo.
//  - Adoquines irregulares (Voronoi con la distancia al borde de cada celda),
//    con un tono propio cada uno y el borde biselado con una normal falsa.
//  - Junta de tierra oscura entre adoquines.
//  - Hacia los bordes faltan piedras (tierra apisonada) y el pasto se come el
//    borde de forma irregular (ahí el camino se transparenta).
//  - COLOR.a funde los extremos (lo pone RoadPlacement).
//  - wetness (WeatherSystem): con lluvia, piedra más oscura y brillante.
// ═══════════════════════════════════════════════════════════════════════════

uniform vec3 stone_a : source_color = vec3(0.64, 0.61, 0.56);
uniform vec3 stone_b : source_color = vec3(0.52, 0.50, 0.47);
uniform vec3 stone_warm : source_color = vec3(0.62, 0.55, 0.45);
uniform vec3 joint : source_color = vec3(0.38, 0.34, 0.28);
uniform vec3 dirt_a : source_color = vec3(0.47, 0.39, 0.28);
uniform vec3 dirt_b : source_color = vec3(0.38, 0.31, 0.22);
uniform vec3 grass : source_color = vec3(0.42, 0.53, 0.24);
uniform float stones_per_meter = 2.7;     // ~0,37 m por adoquín
uniform float bevel = 0.16;               // ancho del bisel, en unidades de celda
uniform float bump = 0.12;                // cuánto inclina la normal el bisel
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 wp;
varying vec3 wn;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
vec2 hash22(vec2 p) {
	return vec2(hash2(p), hash2(p + vec2(37.7, 11.3)));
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

// Voronoi con la distancia exacta al borde de la celda (Íñigo Quílez).
// Devuelve: x = distancia al borde, yz = dirección hacia ese borde (para la normal);
// cell = la celda del adoquín (para su tono).
vec3 cobbles(vec2 x, out vec2 cell) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = 0.15 + 0.7 * hash22(n + g);   // puntos no tan pegados: adoquines parejos
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) { md = d; mr = r; mg = g; }
		}
	}
	md = 8.0;
	vec2 mn = vec2(0.0, 1.0);
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = 0.15 + 0.7 * hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				vec2 dir = normalize(r - mr);
				float d = dot(0.5 * (mr + r), dir);
				if (d < md) { md = d; mn = dir; }
			}
		}
	}
	cell = n + mg;
	return vec3(md, mn);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float u = UV.x;
	float fine = vnoise(wp.xz * 5.0);

	// Bordes comidos por el pasto, con una franja de tierra antes del pasto.
	float edge = abs(u - 0.5) * 2.0;
	float ragged = edge + (fbm(wp.xz * 1.4 + 7.0) - 0.5) * 0.55;

	vec2 cell;
	vec3 vo = cobbles(wp.xz * stones_per_meter, cell);
	float d = vo.x;
	float hc = hash2(cell);
	float hc2 = hash2(cell + 19.1);

	// ¿Hay adoquín acá? Hacia el borde faltan piedras de a una: el umbral depende
	// de la celda, así que el corte cae entre adoquines.
	float stone_here = 1.0 - step(0.66 + (hc2 - 0.5) * 0.35, ragged);

	// Tono de cada adoquín: gris claro, gris oscuro o algo cálido, con grano.
	vec3 stone = mix(stone_a, stone_b, hc);
	stone = mix(stone, stone_warm, step(0.78, hc2) * 0.7);
	stone *= 0.94 + fine * 0.10;

	// Bisel: la piedra se redondea hacia la junta.
	float t = clamp(d / bevel, 0.0, 1.0);
	float top = t * t * (3.0 - 2.0 * t);
	stone *= 0.88 + 0.14 * top;               // el canto apenas más oscuro, la cara un poco más clara
	float in_joint = 1.0 - smoothstep(0.018, 0.045, d);

	vec3 dirt = mix(dirt_a, dirt_b, fbm(wp.xz * 0.7)) * (0.93 + fine * 0.12);
	vec3 col = mix(dirt, stone, stone_here);
	col = mix(col, joint, in_joint * stone_here);

	// El borde se vuelve transparente y deja ver el pasto del terreno (pintar un pasto
	// propio dejaba un halo: el terreno se ilumina con otro modelo de luz).
	float g = smoothstep(0.62, 0.84, ragged);
	col = mix(col, grass * (0.88 + fine * 0.18), g * 0.35);

	// Barro y piedra mojada con lluvia.
	col *= 1.0 - wetness * 0.28;

	// Normal falsa: el bisel inclina la superficie hacia la junta más cercana.
	float slope_d = 6.0 * t * (1.0 - t) / bevel;
	vec2 grad = -vo.yz * slope_d * bump * stone_here * (1.0 - g);
	vec3 up = wn * (wn.y < 0.0 ? -1.0 : 1.0);   // la cinta puede venir con la normal hacia abajo
	vec3 n_w = normalize(up + vec3(-grad.x, 0.0, -grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_w, 0.0)).xyz);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.35, wetness * stone_here);
	ALPHA = COLOR.a * (1.0 - g);
}
