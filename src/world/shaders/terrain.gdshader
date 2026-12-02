shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  Terreno de Salmar (reinicio). Todo procedural, sin texturas.
//  - Pasto oliva suave (docs/referencias/) con manchones a tres escalas:
//    macro (pasto seco y húmedo), meso (matas más oscuras) y grano fino.
//  - Tierra desnuda en manchas chicas y en las pendientes medias.
//  - Roca gris cálida en las pendientes fuertes y los acantilados, con estratos.
//  - Arena seca arriba de la orilla, mojada en la línea del agua, y fondo marino
//    que se oscurece con la profundidad.
//  - Nieve según la estación (snow_amount, lo pone Atmosphere).
// ═══════════════════════════════════════════════════════════════════════════

uniform float sea_level = 0.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dryness : hint_range(0.0, 1.0) = 0.25;

uniform vec3 grass_lush : source_color = vec3(0.43, 0.53, 0.24);
uniform vec3 grass_dry : source_color = vec3(0.62, 0.59, 0.34);
uniform vec3 grass_dark : source_color = vec3(0.30, 0.41, 0.18);
uniform vec3 dirt : source_color = vec3(0.47, 0.38, 0.26);
uniform vec3 rock_a : source_color = vec3(0.56, 0.53, 0.48);
uniform vec3 rock_b : source_color = vec3(0.41, 0.39, 0.36);
uniform vec3 sand_dry : source_color = vec3(0.86, 0.78, 0.60);
uniform vec3 sand_wet : source_color = vec3(0.60, 0.52, 0.40);
uniform vec3 seabed : source_color = vec3(0.42, 0.46, 0.40);
uniform vec3 snow_col : source_color = vec3(0.93, 0.94, 0.97);

varying vec3 w_pos;
varying vec3 w_nrm;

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
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = w_pos.y - sea_level;
	float slope = 1.0 - clamp(w_nrm.y, 0.0, 1.0);   // 0 llano … 1 vertical

	float macro = clamp((fbm(w_pos.xz * 0.010) - 0.5) * 1.7 + 0.5, 0.0, 1.0);
	float meso = fbm(w_pos.xz * 0.085 + 31.0);
	float micro = vnoise(w_pos.xz * 1.6);

	// Pasto
	float dry_amt = smoothstep(0.55, 0.92, macro) * (0.35 + dryness * 0.8);
	vec3 grass = mix(grass_lush, grass_dry, clamp(dry_amt, 0.0, 1.0));
	grass = mix(grass, grass_dark, smoothstep(0.58, 0.86, meso) * 0.45);
	grass *= 0.95 + micro * 0.09;
	// Tierra: manchas chicas y pendientes medias
	float bare = smoothstep(0.80, 0.93, meso) * 0.55 + smoothstep(0.16, 0.30, slope) * 0.6;
	vec3 col = mix(grass, dirt * (0.92 + micro * 0.12), clamp(bare, 0.0, 1.0));

	// Roca en pendiente fuerte, con estratos ondulados
	float strata = 0.5 + 0.5 * sin(w_pos.y * 1.9 + fbm(w_pos.xz * 0.05) * 6.0);
	vec3 rock = mix(rock_a, rock_b, clamp(fbm(w_pos.xz * 0.12) * 1.3 - 0.15, 0.0, 1.0)) * (0.84 + strata * 0.24);
	float rock_mask = smoothstep(0.28, 0.42, slope + (meso - 0.5) * 0.08);
	col = mix(col, rock, rock_mask);

	// Orilla: arena seca y mojada (los acantilados quedan de roca)
	float sand_mask = (1.0 - smoothstep(0.9, 1.8, h + (meso - 0.5) * 0.6)) * (1.0 - rock_mask);
	vec3 sand = sand_dry * (0.95 + micro * 0.08);
	sand = mix(sand, sand_wet, 1.0 - smoothstep(0.05, 0.45, h));
	col = mix(col, sand, clamp(sand_mask, 0.0, 1.0));

	// Fondo marino: arena mojada que se apaga con la profundidad
	float under = clamp(-h / 8.0, 0.0, 1.0);
	col = mix(col, mix(sand_wet, seabed, under) * (1.0 - under * 0.35), smoothstep(0.0, 0.6, -h));

	// Nieve sobre lo llano, por manchas
	float snow = snow_amount * smoothstep(0.75, 0.9, 1.0 - slope) * smoothstep(0.15, 0.55, macro + snow_amount * 0.6) * step(0.4, h);
	col = mix(col, snow_col, clamp(snow, 0.0, 1.0));

	// Relieve fino: la normal se perturba con ruido (más en la roca), así la luz rasante
	// marca matas de pasto y grietas sin geometría.
	float e = 0.35;
	vec2 q = w_pos.xz * 0.9;
	float b0 = vnoise(q) + vnoise(q * 2.7) * 0.5;
	float bx = vnoise(q + vec2(e, 0.0)) + vnoise((q + vec2(e, 0.0)) * 2.7) * 0.5;
	float bz = vnoise(q + vec2(0.0, e)) + vnoise((q + vec2(0.0, e)) * 2.7) * 0.5;
	float bump_k = mix(0.55, 1.6, rock_mask) * (1.0 - smoothstep(0.0, 0.6, -h));
	vec3 n_w = normalize(w_nrm + vec3(b0 - bx, 0.0, b0 - bz) * bump_k);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_w, 0.0)).xyz);
	// Pasto con grano: manchitas claras y oscuras chicas (de cerca se lee como pasto)
	float speck = vnoise(w_pos.xz * 4.5);
	col *= mix(1.0, 0.9 + speck * 0.2, (1.0 - rock_mask) * (1.0 - clamp(sand_mask, 0.0, 1.0)));

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, (1.0 - smoothstep(0.0, 0.4, h)) * (1.0 - step(h, -0.05)) * sand_mask);
	SPECULAR = 0.3;
}
