shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  Terreno de Salmar, estilo facetado (referencias de la fase 0, 2-dic).
//  Cada triángulo trae su color plano (COLOR, ya en lineal: TerrainPalette) y su normal
//  de cara: acá solo se suman la nieve de la estación, las sombras de nubes y lo mojado
//  de la lluvia (global_wetness): más oscuro y con brillo, y charcos en lo plano que
//  reflejan el cielo (referencia docs/referencias/fase0/lluvia.jpg).
// ═══════════════════════════════════════════════════════════════════════════
render_mode cull_back;

uniform float sea_level = 0.0;
uniform vec2 cloud_offset = vec2(0.0);
uniform float cloud_shadow : hint_range(0.0, 1.0) = 0.22;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// Nieve blanca azulada (paleta de invierno del GDD #E7EEF2), un poco menos que blanca: con
// 0.93/0.94/0.97 se quemaba a blanco parejo y se perdían las facetas
uniform vec3 snow_col : source_color = vec3(0.86, 0.9, 0.95);
uniform vec3 slate_col : source_color = vec3(0.36, 0.48, 0.55);   // pizarra mojada del invierno (#5D7C8C)
global uniform float global_wetness;
global uniform float global_rain;
// Las capas del suelo (SoilView): fertilidad o agua de abajo pintadas sobre el terreno
global uniform sampler2D global_soil_tex;
global uniform vec2 global_soil_map;
global uniform float global_soil_view;
// Los caminos (13a): la tierra pintada en el terreno (RoadMask): R cuánto camino, G a qué distancia del
// medio, B cuánta huella, A el nivel
global uniform sampler2D global_road_tex : filter_linear, repeat_disable;   // filtrada: sin filtro el borde salía en escalones de medio metro
global uniform vec2 global_road_map;
uniform vec3 road_dirt : source_color = vec3(0.52, 0.43, 0.32);   // tierra apagada, marrón grisáceo (panel "Dirt path")
uniform vec3 road_rut : source_color = vec3(0.45, 0.36, 0.26);    // las huellas de carro, tenues
uniform vec3 road_edge : source_color = vec3(0.47, 0.45, 0.30);   // la orilla: tierra con pasto ralo
#include "res://src/world/shaders/soil.gdshaderinc"
#include "res://src/world/shaders/season.gdshaderinc"

varying vec3 w_pos;
varying vec3 w_nrm;
varying vec2 face_xz;   // el centro de la cara (UV2): la nieve, por cara

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	face_xz = UV2;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float h = w_pos.y - sea_level;
	// Nieve: en las caras que miran al cielo, en manchones que crecen con el invierno
	float macro = texture(noise_tex, w_pos.xz / 900.0).r;
	// En manchones (pareja dejaba todo blanco y al usuario no le gustó): crecen con el
	// invierno pero dejan pasto a la vista; un poco más en lo alto
	// La estación en el pasto (verde fresco, trigo, paja, hojarasca, dormido): sobre el
	// agua; por la cara, para que cada faceta cambie entera
	float sn = texture(noise_tex, face_xz / 180.0 + vec2(0.23, 0.61)).r;
	if (h > 0.4) col = season_grass(col, sn, COLOR.a);
	// Los caminos (13a): el borde se come con ruido (el pasto entra de a poco y no hay línea recta), las
	// huellas a una distancia fija del medio, la orilla con pasto ralo y cada cara con su tono (facetado)
	float road = 0.0;
	vec4 rd = texture(global_road_tex, w_pos.xz * global_road_map.x + global_road_map.y);
	if (rd.r > 0.004) {
		float nz = (texture(noise_tex, w_pos.xz / 3.4).r - 0.5) * 0.5 + (texture(noise_tex, w_pos.xz / 11.0 + vec2(0.41, 0.17)).r - 0.5) * 0.35;
		road = smoothstep(0.2, 0.75, rd.r + nz * min(rd.r * 2.5, 1.0));   // ancha: la tierra se pierde de a poco en el pasto
		float fr_road = fract(sin(dot(floor(face_xz * 4.0), vec2(12.99, 78.23))) * 43758.5);
		vec3 dirt = road_dirt * (0.93 + 0.14 * fr_road);
		float rut = rd.b * (1.0 - smoothstep(0.035, 0.09, abs(rd.g - 0.42)));
		dirt = mix(dirt, road_rut, rut * 0.45);
		dirt = mix(road_edge * (0.93 + 0.14 * fr_road), dirt, smoothstep(0.35, 0.95, road));
		col = mix(col, dirt, road);
	}
	// La helada: el pasto de lo plano amanece blanquecino (el bosque abriga: menos)
	float grassy0 = smoothstep(0.006, 0.028, COLOR.g - max(COLOR.r, COLOR.b));
	col = mix(col, snow_shade(FROST) * (0.8 + 0.4 * macro), global_frost * 0.28 * grassy0 * (1.0 - road) * (1.0 - COLOR.a * 0.7) * smoothstep(0.7, 0.9, w_nrm.y) * step(0.4, h));
	// La nieve que cayó: en las caras que miran al cielo, en manchones
	float cover = snow_cover(vec3(face_xz.x, w_pos.y, face_xz.y), global_snow, noise_tex);
	float fr = fract(sin(dot(floor(face_xz * 4.0), vec2(12.99, 78.23))) * 43758.5);
	float snow = smoothstep(0.82, 0.94, w_nrm.y) * max(cover, snow_dust(global_snow, fr)) * step(0.4, h);
	// En el camino la nieve está pisada: menos y más gris (panel 8 de la referencia de los caminos)
	snow = max(snow, road * smoothstep(0.1, 0.5, global_snow) * 0.55 * smoothstep(0.82, 0.94, w_nrm.y) * step(0.4, h));   // el camino también se cubre (si no, quedaba la tierra pelada en el medio de la nieve); no en la playa ni en lo empinado, como el prado
	col = mix(col, snow_shade(mix(snow_col, vec3(0.62, 0.6, 0.58), road * 0.5)), clamp(snow * (1.0 - road * 0.35), 0.0, 1.0));
	// Las caras empinadas en invierno: pizarra mojada
	col = mix(col, slate_col * (0.8 + 0.4 * macro), global_season.w * (1.0 - smoothstep(0.6, 0.85, w_nrm.y)) * 0.55);
	// Sombras de nubes: manchas grandes que cruzan despacio
	float cloud = smoothstep(0.52, 0.72, texture(noise_tex, (w_pos.xz + cloud_offset) / 700.0).r);
	col *= 1.0 - cloud * cloud_shadow;
	// Mojado: más oscuro y con brillo; en las caras planas, charcos donde el ruido es alto
	float wet = global_wetness;
	// Mojado: más oscuro y tirando a pardo oliva (la referencia), no verde oscuro
	col *= mix(vec3(1.0), vec3(0.74, 0.7, 0.56), wet);
	// Pocos charcos y chicos (con muchos se veía feo): solo en lo muy llano donde coinciden
	// un manchón chico y una zona baja del ruido grande, y recién con todo empapado
	float pa = texture(noise_tex, w_pos.xz / 36.0 + vec2(0.37, 0.71)).r;
	float pb = texture(noise_tex, w_pos.xz / 210.0 + vec2(0.11, 0.53)).r;
	float pud = smoothstep(0.69, 0.73, pa) * smoothstep(0.52, 0.6, pb);
	pud = max(pud, road * smoothstep(0.62, 0.67, pa) * 0.85);   // la tierra del camino junta más charcos
	float puddle = smoothstep(0.55, 1.0, wet) * pud * smoothstep(0.985, 0.998, w_nrm.y) * step(0.6, h);
	col = mix(col, vec3(0.045, 0.06, 0.075), puddle * 0.9);
	// Las gotas en los charcos: anillos que crecen y se borran
	if (puddle > 0.01 && global_rain > 0.01) {
		vec2 cell = floor(w_pos.xz / 0.9);
		float hh = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
		float tt = fract(TIME * 1.1 + hh);
		vec2 ctr = (cell + 0.25 + 0.5 * vec2(hh, fract(hh * 7.13))) * 0.9;
		float ring = 1.0 - smoothstep(0.0, 0.035, abs(length(w_pos.xz - ctr) - tt * 0.38));
		col = mix(col, vec3(0.5, 0.55, 0.6), ring * (1.0 - tt) * puddle * global_rain * 0.7);
	}
	// La capa del suelo, por cara (se lee facetada como el terreno)
	float soil_k = 0.0;
	if (global_soil_view > 0.5) {
		vec3 soil = texture(global_soil_tex, face_xz * global_soil_map.x + global_soil_map.y).rgb;
		col = mix(col, soil_overlay(soil, global_soil_view), soil_alpha(soil, global_soil_view));
		soil_k = 1.0;
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(mix(0.92, 0.45, wet), 0.03, puddle), 0.95, soil_k);
	SPECULAR = mix(mix(0.25, 0.45, wet), 0.7, puddle);
}
