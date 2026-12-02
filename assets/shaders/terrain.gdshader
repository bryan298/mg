shader_type spatial;
render_mode cull_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Terreno de Salmar
// ═══════════════════════════════════════════════════════════════════════════
//  El color de bioma llega por vértice (BiomeColorizer). Este shader lo vuelve
//  naturalista: baja la saturación, agrega variación a tres escalas (macro:
//  manchones de pasto seco y húmedo; meso: matas; micro: grano), pone roca en
//  las pendientes, oscurece la arena mojada hasta donde llega la pleamar y cubre
//  de nieve según la estación. Todo procedural: no usa texturas.
// ═══════════════════════════════════════════════════════════════════════════

// Arte nuevo (docs/referencias/): oliva suave, menos saturado; el camino usa el mismo verde.
uniform vec3 grass_lush : source_color = vec3(0.400, 0.500, 0.230);
uniform vec3 grass_dry : source_color = vec3(0.580, 0.560, 0.330);
uniform vec3 grass_dark : source_color = vec3(0.290, 0.390, 0.170);
uniform vec3 soil : source_color = vec3(0.330, 0.255, 0.170);
uniform vec3 rock_a : source_color = vec3(0.360, 0.345, 0.315);
uniform vec3 rock_b : source_color = vec3(0.255, 0.245, 0.225);
uniform vec3 sand_dry : source_color = vec3(0.780, 0.700, 0.530);
uniform vec3 sand_wet : source_color = vec3(0.520, 0.450, 0.340);
uniform vec3 snow_col : source_color = vec3(0.900, 0.920, 0.950);

uniform float sea_level = 0.0;
uniform float tide_high = 0.5;          // TideSystem: pleamar de hoy
uniform float biome_weight = 0.45;      // cuánto manda el color del bioma original
uniform float dryness = 0.25;           // 0 primavera húmeda … 1 verano seco
uniform float snow_amount = 0.0;        // estación
uniform float rock_slope_start = 0.80;  // normal.y bajo esto empieza la roca
uniform float rock_slope_full = 0.62;
uniform int debug_view = 0;           // 1: color de vértice crudo · 2: máscaras (R arena, G pasto, B roca)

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
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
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
	vec3 biome = COLOR.rgb;
	float biome_luma = dot(biome, vec3(0.299, 0.587, 0.114));
	float h = w_pos.y - sea_level;
	// La malla del terreno sale con las normales hacia abajo (orden de vértices del
	// SurfaceTool; se ve bien porque no descarta caras). Se usa el valor absoluto.
	float slope = abs(w_nrm.y);

	// ¿Qué dice el bioma? Verde = pasto/bosque (lo reemplaza el pasto procedural y
	// solo aporta cuán oscuro es); cálido y claro = arena; el resto (roca, lecho de
	// lago, nieve) conserva su color.
	float is_green = smoothstep(0.05, 0.15, biome.g - max(biome.r, biome.b));
	float is_sand = smoothstep(0.12, 0.25, biome.r - biome.b) * smoothstep(0.40, 0.55, biome_luma) * (1.0 - is_green);
	// La arena es de la costa: el color cálido y claro que el BiomeColorizer da a las
	// cumbres secas también pasaba por arena y pintaba de playa la cima de los cerros.
	is_sand *= 1.0 - smoothstep(5.0, 9.0, h);
	float forest_dark = clamp(biome.g / 0.43, 0.62, 1.05);

	// Pasto con variación a tres escalas.
	float macro = fbm(w_pos.xz * 0.012);
	macro = clamp((macro - 0.5) * 1.6 + 0.5, 0.0, 1.0);   // más contraste entre manchones
	float meso = fbm(w_pos.xz * 0.09 + 31.0);
	float micro = vnoise(w_pos.xz * 1.7);
	float dry_amt = smoothstep(0.55, 0.90, macro) * (0.30 + dryness * 0.85);
	vec3 grass = mix(grass_lush, grass_dry, clamp(dry_amt, 0.0, 1.0));
	grass = mix(grass, grass_dark, smoothstep(0.58, 0.85, meso) * 0.45);
	grass = mix(grass, soil, smoothstep(0.82, 0.95, meso) * 0.25);
	grass *= forest_dark * (0.92 + micro * 0.14);

	vec3 biome_soft = mix(vec3(biome_luma), biome, 0.65);
	// Lo que no es pasto ni arena (cumbres, roca, lecho de lago) pasa a roca con un poco
	// del tono del bioma. El BiomeColorizer pinta las alturas de gris muy claro: en las
	// lomas planas (sin máscara de pendiente) quedaba una mancha casi blanca, justo en la
	// cumbre donde está el faro. Solo los picos altos de verdad conservan su nieve.
	// Roca con estratos (bandas por altura, onduladas) y manchas grandes: un cerro de
	// un solo gris se veía como un cono de yeso.
	float strata = 0.5 + 0.5 * sin(w_pos.y * 1.7 + fbm(w_pos.xz * 0.05) * 6.0);
	float blotch = clamp(fbm(w_pos.xz * 0.11) * 1.4 - 0.2, 0.0, 1.0);
	vec3 rock_tone = mix(rock_a, rock_b, blotch) * (0.80 + strata * 0.30);
	vec3 other = mix(rock_tone, biome_soft, 0.10) * (0.90 + micro * 0.16);
	// El pasto trepa por las partes bajas y menos empinadas del cerro.
	float climb = smoothstep(0.55, 0.85, slope) * (1.0 - smoothstep(10.0, 30.0, h)) * smoothstep(0.42, 0.6, meso);
	other = mix(other, grass, climb * 0.75);
	float true_peak = smoothstep(0.80, 0.90, biome_luma) * smoothstep(45.0, 70.0, h);
	other = mix(other, biome_soft, true_peak);
	vec3 col = mix(other, grass, is_green);

	// Arena: seca arriba, mojada hasta la pleamar.
	vec3 sand = sand_dry * (0.93 + micro * 0.1);
	float wet = 1.0 - smoothstep(tide_high - 0.1, tide_high + 0.35, h);
	sand = mix(sand, sand_wet, wet * 0.85);
	col = mix(col, sand, is_sand);

	// Roca en las pendientes fuertes.
	// (smoothstep con los bordes invertidos no está definido en GLSL: se invierte a mano)
	float rock_mask = 1.0 - smoothstep(rock_slope_full, rock_slope_start, slope + (meso - 0.5) * 0.08);
	vec3 rock = mix(rock_a, rock_b, fbm(w_pos.xz * 0.25));
	col = mix(col, rock, rock_mask);

	// Nieve sobre lo plano.
	float snow = snow_amount * smoothstep(0.55, 0.85, slope) * smoothstep(0.2, 0.6, macro + snow_amount * 0.6);
	col = mix(col, snow_col, clamp(snow, 0.0, 1.0));

	ALBEDO = col;
	if (debug_view == 1) { ALBEDO = biome; }
	if (debug_view == 2) { ALBEDO = vec3(is_sand, is_green, rock_mask); }

	ROUGHNESS = mix(0.95, 0.55, wet * is_sand);
	SPECULAR = 0.25;
}
