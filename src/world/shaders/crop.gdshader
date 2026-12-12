shader_type spatial;
render_mode cull_disabled, specular_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Las matas del campo (FieldsView; siembra, parte 3: docs/referencias/fase11/siembra_2_campos.jpg,
//  siembra_3_cultivos.jpg y siembra_5_clima.jpg). Las mallas traen su color pintado en los
//  vértices (tools/blender/salmar_cultivos.py); acá se les pone lo que cambia sin rehacerlas:
//  - `grow` (0 … 1 dentro de la etapa): la mata joven, más baja;
//  - `health` (la de la simulación): lo que se llevaron la helada y la sequía, amarillea y se
//    achica; `lodge` (lo tardío, o lo que mató el invierno): se vence y se acuesta;
//  - el viento de los globales, como el pasto; la nieve tapa la base y asoman las puntas (el
//    trigo de invierno); la helada blanquea las puntas.
//  Una mata ≈ 0,6 m: INSTANCE_CUSTOM.r es su azar (el tono y el giro del viento).
// ═══════════════════════════════════════════════════════════════════════════

global uniform float global_wind_strength;
global uniform vec3 global_wind_dir;
global uniform float global_wetness;
#include "res://src/world/shaders/zone_ring.gdshaderinc"
#include "res://src/world/shaders/season.gdshaderinc"

instance uniform float grow = 1.0;
instance uniform float health = 1.0;
instance uniform float lodge = 0.0;
instance uniform float dead = 0.0;

const vec3 DRY = vec3(0.36, 0.26, 0.08);    // lo seco por la sequía (lineal)
const vec3 DEAD = vec3(0.10, 0.07, 0.04);   // lo que mató el invierno: pardo apagado (más claro que la tierra, se ve tirado)

varying float v_h;
varying float v_y;     // el alto de verdad (m) sobre la raíz: la nieve tapa hasta su alto
varying vec3 v_col;
varying vec2 v_xz;     // dónde está en el mundo (el área de trabajo, ZoneRing)

void vertex() {
	v_xz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	float rnd = INSTANCE_CUSTOM.r;
	float h = max(VERTEX.y, 0.0);
	v_h = clamp(h / 0.8, 0.0, 1.0);
	// Joven, más baja; con poca salud, más baja todavía
	float k = mix(0.55, 1.0, clamp(grow, 0.0, 1.0)) * mix(1.0, 0.7, (1.0 - clamp(health, 0.0, 1.0)) * 0.8);
	VERTEX.y *= k;
	// Vencida (tarde, o muerta): la parte de arriba se acuesta hacia un lado de la mata
	float fall = clamp(max(lodge, dead), 0.0, 1.0);
	vec2 side = normalize(vec2(cos(rnd * 6.283), sin(rnd * 6.283)));
	float bend = fall * v_h * v_h;
	VERTEX.xz += side * bend * 0.55;
	VERTEX.y -= bend * 0.45 * h;
	// El viento: el mismo de los globales que el pasto, más suave (son tallos)
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 wd = normalize(global_wind_dir.xz + vec2(0.0001));
	float s = global_wind_strength;
	float gust = sin(dot(root.xz, wd) * 0.12 - TIME * 1.9) * 0.5 + 0.5;
	float sway = (0.04 + s * 0.16) * (0.6 + gust) + 0.02 * sin(TIME * 3.1 + rnd * 30.0);
	vec3 lw = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += lw * sway * v_h * v_h * (1.0 - fall);
	v_y = max(VERTEX.y, 0.0);
	v_col = COLOR.rgb * mix(0.88, 1.1, rnd);
}

void fragment() {
	vec3 col = v_col;
	col = mix(col, DRY * mix(0.8, 1.1, v_h), (1.0 - clamp(health, 0.0, 1.0)) * 0.85);
	col = mix(col, DEAD, dead * 0.9);
	// La base de la mata, a la sombra de las otras
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.5, v_h));
	// La nieve tapa la base (asoman las puntas del trigo de invierno); la helada blanquea las puntas
	float snow_line = global_snow * 0.08;   // con nieve plena, 6 cm: el trigo de invierno asoma verde
	col = mix(col, snow_shade(vec3(0.84, 0.88, 0.93)), (1.0 - smoothstep(snow_line, snow_line + 0.03, v_y)) * smoothstep(0.05, 0.3, global_snow));
	col = mix(col, snow_shade(FROST), global_frost * smoothstep(0.3, 0.9, v_h) * 0.7);
	col *= 1.0 - 0.22 * global_wetness;
	vec4 zr = zone_rings(v_xz);   // el área de trabajo de la granja, sobre lo sembrado (ZoneRing)
	col = mix(col, zr.rgb, zr.a * 0.85);
	ALBEDO = col;
	// Como el pasto: cada mata se ilumina como el suelo plano donde nace (de canto no se oscurece)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.85;
}
