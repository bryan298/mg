shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  Árboles y plantas con viento (VegetationView reemplaza con este los materiales de
//  los modelos que se mueven). El GDD pide "viento por vértice": cuanto más alto el
//  vértice sobre la base del modelo (VERTEX.y / height), más se mueve, así el pie del
//  tronco queda quieto y la copa se balancea. Las ráfagas son la misma onda que cruza el
//  pasto (se ven avanzar del prado al bosque) y cada árbol tiene su fase propia.
// ═══════════════════════════════════════════════════════════════════════════

global uniform float global_wind_strength;
global uniform vec3 global_wind_dir;
global uniform float global_wetness;
global uniform float global_bloom;
#include "res://src/world/shaders/season.gdshaderinc"

uniform vec3 albedo : source_color = vec3(1.0);
uniform float roughness = 0.9;
uniform float height = 4.0;      // alto del modelo (malla): arriba se mueve todo, la base nada
uniform float sway = 0.2;        // m que se mueve la punta con viento normal
uniform float flutter = 0.03;    // temblor de las hojas
// Qué es este material (lo pone VegetationView): hojas de un árbol que las cambia (roble,
// abedul, matas: no el pino), una hierba (se seca a paja en otoño) o una planta del año
// (flores, nenúfares: se marchitan en otoño y en invierno no están)
uniform float leaf = 0.0;
uniform float deciduous = 0.0;
uniform float herb = 0.0;
uniform float annual = 0.0;
// Las bayas (la superficie "Baya" de la mata, pulido del 3-dic): no están en una mata ya
// juntada (INSTANCE_CUSTOM.b = 1, lo pone VegetationView.set_fruit) ni en invierno, como
// en Harvest.ready
uniform float fruit = 0.0;
uniform float snow_hold = 0.55;
uniform float snow_from = 0.5;    // desde qué inclinación de la cara se queda la nieve (el pino, en sus pisos inclinados)
uniform float snow_patchy = 0.0;  // 1: la nieve queda en algunas caras y en otras no (el pino: entero blanco parecía de yeso)   // cuánta nieve le queda encima: poca a las copas, mucha a rocas y troncos

varying float v_hash;    // el azar de cada planta (VegetationView.plant_hash): su color de otoño y si florece
varying float v_hash2;   // y cuándo cambia

// Los tintes de los árboles (color lineal ÷ su brillo): flor de almendro rosada, y el
// otoño dorado, naranja (#C8662E del GDD) y rojizo
const vec3 TINT_BLOSSOM = vec3(1.57, 0.72, 0.94);
const vec3 TINT_GOLD = vec3(1.68, 0.83, 0.065);
const vec3 TINT_ORANGE = vec3(2.27, 0.52, 0.11);
const vec3 TINT_RED = vec3(2.65, 0.31, 0.15);

void vertex() {
	float k = clamp(VERTEX.y / height, 0.0, 1.0);
	k *= k;
	vec3 root = MODEL_MATRIX[3].xyz;
	v_hash = INSTANCE_CUSTOM.r;    // VegetationView.plant_hash
	v_hash2 = INSTANCE_CUSTOM.g;
	// Las plantas del año se achican en otoño y en invierno no están (crecen de nuevo en primavera)
	float wilt = clamp(max(global_season.z * 0.6, global_season.w * 1.3), 0.0, 1.0) * annual;
	VERTEX *= 1.0 - wilt;
	float no_fruit = fruit * max(step(0.5, INSTANCE_CUSTOM.b), step(0.5, global_season.w));
	VERTEX *= 1.0 - no_fruit;
	vec2 wd = normalize(global_wind_dir.xz + vec2(0.0001));
	float s = global_wind_strength;
	float phase = dot(root.xz, vec2(0.37, 0.23));
	float gust = sin(dot(root.xz, wd) * 0.11 - TIME * 2.1) * 0.5 + 0.5;
	float bend = sway * (0.3 + s * 3.0) * (0.35 + 0.65 * gust)
		+ sway * 0.3 * sin(TIME * 1.3 + phase) * (0.4 + s * 2.0);
	// El viento en el espacio de la malla: con giro y escala pareja, la transpuesta hace
	// de inversa (normalizada). inverse() de una 4×4 por vértice costaba ~40 FPS.
	vec3 lw = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += lw * bend * k;
	VERTEX += vec3(sin(TIME * 5.3 + VERTEX.y * 3.1 + phase), 0.0, cos(TIME * 4.7 + VERTEX.x * 2.7 + phase))
		* flutter * k * (0.5 + s * 3.0);
}

void fragment() {
	// Mojado (lluvia): más oscuro y con algo de brillo
	vec3 col = albedo * (1.0 - 0.25 * global_wetness);
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	float tree = leaf * deciduous;
	// Primavera: hojas nuevas verde claro y uno de cada cuatro en flor rosada
	col = mix(col, lum * TINT_FRESH * 1.2, global_season.x * 0.3 * tree);
	col = mix(col, lum * TINT_BLOSSOM * 2.8, global_bloom * tree * step(v_hash, 0.27) * 0.9);
	// Otoño: cada árbol con su color y a su tiempo; la hierba, paja
	float fall = clamp(global_season.z * 1.4 - v_hash2 * 0.4, 0.0, 1.0);
	vec3 autumn_tint = v_hash < 0.45 ? TINT_GOLD : (v_hash < 0.8 ? TINT_ORANGE : TINT_RED);
	col = mix(col, lum * autumn_tint * 1.5, fall * tree * 0.92);
	col = mix(col, lum * TINT_STRAW * 1.15, fall * herb * 0.7);
	// La sequía: la hierba se agosta y las hojas amarillean un poco
	col = mix(col, lum * TINT_STRAW * 1.15, global_drought * herb * 0.6);
	col = mix(col, lum * TINT_WHEAT * 1.2, global_drought * tree * 0.22);
	// Invierno: el pino apagado, las hojas que quedan secas y pardas, la hierba dormida
	float l2 = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(l2) * vec3(0.9, 0.95, 1.0), global_season.w * 0.35);
	col = mix(col, l2 * vec3(1.08, 1.0, 0.92), global_season.w * 0.6 * max(tree, herb));
	// La nieve que cayó, sobre lo que mira al cielo (copas, pisos del pino)
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// La helada, apenas, en lo que mira al cielo (las hierbas, más)
	col = mix(col, snow_shade(FROST), global_frost * (0.2 + 0.4 * herb) * smoothstep(0.3, 0.8, wn.y));
	// Cada cara con su azar (la normal es la misma en toda la cara facetada): en el pino unas
	// caras blancas y otras verdes, como las ramas que sacuden la nieve
	float fh = fract(sin(dot(wn * 17.0 + vec3(v_hash * 31.0), vec3(12.9898, 78.233, 45.164))) * 43758.5453);
	float patch = mix(1.0, step(0.42, fh), snow_patchy);
	col = mix(col, snow_shade(vec3(0.84, 0.88, 0.93)), smoothstep(0.1, 0.7, global_snow) * snow_hold * patch * smoothstep(snow_from, snow_from + 0.35, wn.y));
	ALBEDO = col;
	ROUGHNESS = mix(roughness, 0.45, global_wetness);
}
