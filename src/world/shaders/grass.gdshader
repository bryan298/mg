shader_type spatial;
render_mode cull_disabled, specular_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Matas de pasto (GrassView; referencia docs/referencias/fase0/pradera_viento.jpg).
//  - El color es el del suelo donde nace la mata (INSTANCE_CUSTOM.rgb, lineal): oliva en
//    el pasto, dorado en las manchas secas. La base, oscura (la sombra del manojo); la
//    punta, clara y cálida.
//  - Viento con los uniformes globales (los mueve Atmosphere): una inclinación fija, el
//    pasto "peinado" de la referencia, más ráfagas: una onda que cruza el prado en la
//    dirección del viento (depende de dónde está la mata: se ve avanzar sobre el campo)
//    y un temblor chico por mata.
//  - Sombras de las nubes y nieve, como el terreno (los pone Atmosphere).
// ═══════════════════════════════════════════════════════════════════════════

global uniform float global_wind_strength;
// Las marcas del suelo (12-dic, GroundMarks): en la tierra pisada no hay pasto; en la orilla de los campos, ralo
global uniform sampler2D global_marks_tex : filter_linear, repeat_disable;
global uniform vec2 global_marks_map;
global uniform vec3 global_wind_dir;
global uniform float global_wetness;
#include "res://src/world/shaders/season.gdshaderinc"
// Las capas del suelo (SoilView): con una prendida, el pasto toma el color del suelo donde nace
global uniform sampler2D global_soil_tex;
global uniform vec2 global_soil_map;
global uniform float global_soil_view;
#include "res://src/world/shaders/soil.gdshaderinc"
#include "res://src/world/shaders/zone_ring.gdshaderinc"
#include "res://src/world/shaders/clearing.gdshaderinc"
global uniform sampler2D global_road_tex : filter_linear, repeat_disable;
global uniform vec2 global_road_map;
// Las matas que vuelven donde se taló (12-dic, Clearings): crecen con lo que volvió a ser pradera y no salen en un camino
instance uniform float regrow : instance_index(8) = 0.0;

uniform float lean = 0.26;          // m que se inclina la punta con viento normal (peinado)
uniform float sway = 0.22;          // m que suman las ráfagas en la punta
uniform vec2 cloud_offset = vec2(0.0);
uniform float cloud_shadow : hint_range(0.0, 1.0) = 0.22;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// La luz que atraviesa las hojas (lo pone Atmosphere: color y fuerza del sol; de noche, 0):
// la punta dorada encendida de la referencia, que además compensa lo que el SSAO oscurece
// una geometría tan tupida
uniform vec3 sun_glow : source_color = vec3(0.0);
uniform float glow_strength = 3.0;
uniform float night = 0.0;                   // 0 de día … 1 de noche (lo pone Atmosphere)
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // hacia el sol, en el mundo (lo pone Atmosphere)

varying float v_h;
varying vec3 v_col;
varying vec3 w_pos;
varying float v_shade;
varying vec3 v_root;   // la raíz de la mata (la nieve se decide por mata)

void vertex() {
	v_h = UV.y;
	float rnd = INSTANCE_CUSTOM.a;
	vec3 root = MODEL_MATRIX[3].xyz;
	// La estación, como el suelo donde nace (el mismo ruido, en la raíz de la mata)
	v_col = season_grass(INSTANCE_CUSTOM.rgb, texture(noise_tex, root.xz / 180.0 + vec2(0.23, 0.61)).r, 0.0);
	// Los manchones del suelo (los mismos que terrain.gdshader): la mata del color de donde nace
	float mv = texture(noise_tex, root.xz / 38.0 + vec2(0.71, 0.27)).r;
	float mv2 = texture(noise_tex, root.xz / 9.0 + vec2(0.17, 0.53)).r;
	v_col *= mix(vec3(0.9, 0.93, 0.88), vec3(1.07, 1.04, 0.94), mv) * (0.96 + 0.08 * mv2);
	// La tierra pisada y la orilla de los campos (el mismo borde con ruido que el suelo): la mata se achica hasta no estar
	vec4 mk = texture(global_marks_tex, root.xz * global_marks_map.x + global_marks_map.y);
	float nzt = (texture(noise_tex, root.xz / 2.4 + vec2(0.31, 0.77)).r - 0.5) * 0.6 + (texture(noise_tex, root.xz / 8.5 + vec2(0.62, 0.14)).r - 0.5) * 0.45;
	float nzf = (texture(noise_tex, root.xz / 3.1 + vec2(0.83, 0.41)).r - 0.5) * 0.55 + (texture(noise_tex, root.xz / 10.0 + vec2(0.27, 0.66)).r - 0.5) * 0.4;
	float gone = smoothstep(0.2, 0.6, mk.g + nzt * min(mk.g * 2.0, 1.0)) + smoothstep(0.4, 0.85, mk.b + nzf * 1.0) * 0.4;
	VERTEX *= 1.0 - clamp(gone, 0.0, 1.0);
	if (regrow > 0.5) {
		vec2 cl = clearing_at(root.xz);
		float road = texture(global_road_tex, root.xz * global_road_map.x + global_road_map.y).r;
		VERTEX *= smoothstep(0.35, 0.75, cl.x) * smoothstep(0.15, 0.85, cl.y) * (1.0 - smoothstep(0.15, 0.5, road));
	}
	v_root = root;
	vec2 wd = normalize(global_wind_dir.xz + vec2(0.0001));
	float s = global_wind_strength;
	float gust = sin(dot(root.xz, wd) * 0.11 - TIME * 2.1) * 0.5 + 0.5;
	gust *= gust;
	float flutter = sin(TIME * 3.7 + rnd * 40.0 + VERTEX.x * 4.0 + VERTEX.z * 3.0);
	float bend = lean * (0.5 + s * 3.0) + sway * (0.4 + s * 3.5) * (gust + flutter * 0.18);
	bend *= v_h * v_h;
	// El viento en el espacio de la malla: con giro y escala pareja, la transpuesta hace
	// de inversa (normalizada). inverse() de una 4×4 por vértice costaba ~40 FPS.
	vec3 lw = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(wd.x, 0.0, wd.y));
	VERTEX += lw * bend;
	VERTEX.y -= bend * 0.35 * v_h;     // al doblarse, la punta baja (la hoja no se estira)
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Facetado de las hojas: la que mira al sol (de frente o de espaldas: deja pasar luz) un
	// poco más clara, la de canto más oscura
	vec3 fn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_shade = 0.8 + 0.34 * abs(dot(fn, normalize(sun_dir)));
}

void fragment() {
	// Base sombreada y punta clara y dorada (la luz de la tarde en las puntas, como la referencia)
	vec3 tip = v_col * mix(1.5, 1.08, night) + vec3(0.07, 0.06, 0.0) * (1.0 - night);
	vec3 col = mix(v_col * 0.82, tip, smoothstep(0.0, 1.0, v_h));
	// La nieve (la misma regla que el terreno): tapa la base y asoman las puntas; con mucha,
	// la mata entera
	float cover = max(snow_cover(v_root, global_snow, noise_tex), snow_dust(global_snow, 0.5));
	col = mix(col, snow_shade(vec3(0.84, 0.88, 0.93)), cover * (1.0 - smoothstep(global_snow * 0.9, global_snow * 0.9 + 0.5, v_h)) * 0.95);
	// La helada: las puntas blancas de escarcha (la base, a la sombra del manojo, menos)
	col = mix(col, snow_shade(FROST), global_frost * smoothstep(0.25, 0.9, v_h) * 0.8);
	float cloud = smoothstep(0.52, 0.72, texture(noise_tex, (w_pos.xz + cloud_offset) / 700.0).r);
	col *= 1.0 - cloud * cloud_shadow;
	col *= 1.0 - 0.28 * global_wetness;     // mojado, más oscuro
	if (global_soil_view > 0.5) {
		vec3 soil = texture(global_soil_tex, v_root.xz * global_soil_map.x + global_soil_map.y).rgb;
		col = mix(col, soil_overlay(soil, global_soil_view) * mix(0.8, 1.15, v_h), soil_alpha(soil, global_soil_view));
	}
	vec4 zr = zone_rings(v_root.xz);   // el área de trabajo también en las matas (si no, el pasto alto la tapaba)
	col = mix(col, zr.rgb, zr.a * 0.85);
	ALBEDO = col * v_shade;
	EMISSION = col * sun_glow * glow_strength * v_h * v_h * (1.0 - cloud * 0.8) * (1.0 - global_wetness * 0.7) * (1.0 - global_frost * 0.6);
	// Cada hoja se ilumina como el suelo plano donde nace: con su propia normal las caras
	// de canto y de espaldas quedaban más oscuras y azuladas que el suelo (al revés de la
	// referencia, donde el pasto es más claro). El facetado lo da v_shade.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.85;
}
