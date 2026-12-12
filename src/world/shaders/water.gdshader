shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx, fog_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Mar de Salmar, estilo facetado (referencias de la fase 0, 2-dic).
//  - Cada triángulo trae su color plano (Water: según la profundidad del fondo) y se
//    sombrea con la normal de su cara: las ondas mueven los vértices y las caras brillan
//    distinto, como vidrio tallado.
//  - Espuma en cinta, por la distancia a la costa (UV.x, por vértice): una franja blanca
//    pegada a la costa que va y viene, y una segunda línea más afuera que respira. Dentro
//    de un triángulo la distancia se interpola en línea recta y cada triángulo corre el
//    corte un poco (UV.y): el borde sale en zigzag, siguiendo las facetas.
//  - El espesor real del agua (profundidad de la escena) solo afina la transparencia en
//    el borde mismo.
//  - Destellos: cada cara inclina su normal un poco al azar y se prende entera cuando
//    refleja el sol (o la luna) hacia la cámara: chispas facetadas que tiemblan.
//  - Bruma del horizonte: por el ÁNGULO del rayo bajo el horizonte (no la distancia), así
//    la franja tiene el mismo grosor en pantalla y se funde con el horizonte del cielo.
//    En dos pasos, como la referencia: el mar lejano se aclara a celeste y recién pegado
//    al horizonte se vuelve la bruma crema. Sin la niebla del motor (fog_disabled): crema
//    encima del azul profundo daba una franja gris violeta (son casi complementarios).
//  - Poco reflejo del cielo (SPECULAR bajo): con 0.55, a ángulo rasante el agua reflejaba
//    casi todo el cielo crema y el mar lejano se volvía leche.
// ═══════════════════════════════════════════════════════════════════════════

uniform vec3 foam_col : source_color = vec3(0.97, 0.98, 0.98);
uniform float max_thickness = 22.0;
uniform float wave_height = 0.22;
uniform float ribbon = 5.0;          // ancho (m) de la cinta pegada a la costa
uniform float second_line = 8.5;     // distancia (m) de la segunda línea
uniform float second_width = 1.1;
// Los pone Atmosphere con la hora: la luz que da los destellos y el color del horizonte
uniform vec3 glint_dir = vec3(0.0, 0.5, -0.8);        // hacia el sol (o la luna), en el mundo
uniform vec3 glint_col : source_color = vec3(1.0, 0.9, 0.75);
uniform float glint_energy = 3.0;
uniform float glint_tilt = 0.13;     // cuánto se inclina cada cara (rad): más = más chispas
uniform vec3 mist_col : source_color = vec3(0.95, 0.88, 0.78);
uniform float mist_energy = 1.0;
uniform float mist_deg = 2.2;        // alto de la franja de bruma bajo el horizonte (grados)
uniform vec3 haze_col : source_color = vec3(0.56, 0.78, 0.90);   // el mar lejano, aclarado
uniform float haze_deg = 9.0;        // desde dónde empieza a aclararse (grados bajo el horizonte)
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
// Tormenta (referencia docs/referencias/fase0/lluvia.jpg): mar gris verdoso y picado,
// más espuma (la cinta más ancha y manchones sueltos de caras blancas), anillos de las
// gotas cerca de la cámara y la niebla de la lluvia (el agua no usa la del motor: la pone
// acá, del color del horizonte, con la densidad que pasa Atmosphere menos la de siempre)
global uniform float global_rain;
#include "res://src/world/shaders/zone_ring.gdshaderinc"
global uniform vec4 global_season;   // (fresh, dry, autumn, winter)
uniform vec3 winter_col : source_color = vec3(0.09, 0.23, 0.30);   // mar de invierno del GDD (#173A4D)
uniform float fog_density = 0.00035;
const float BASE_FOG = 0.00035;
uniform vec3 storm_col : source_color = vec3(0.40, 0.48, 0.46);
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;   // la pone Water (ruido sin costuras)

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	float w = sin(w_pos.x * 0.06 + t * 0.9) + sin(w_pos.z * 0.075 + t * 0.7) * 0.8
		+ sin((w_pos.x + w_pos.z) * 0.11 - t * 1.1) * 0.5;
	VERTEX.y += w * wave_height * 0.4 * (1.0 + 1.8 * global_rain);
}

void fragment() {
	// Normal de la cara: sombreado plano, facetado
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));

	float depth = textureLod(DEPTH_TEXTURE, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 bottom = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float thickness = clamp(w_pos.y - bottom.y, 0.0, max_thickness);

	vec3 col = COLOR.rgb;
	float dist = UV.x;
	float rnd = UV.y;
	// La cinta pegada a la costa sube y baja la playa (la resaca)
	float wash = sin(TIME * 0.7 + w_pos.x * 0.013 + w_pos.z * 0.011) * 0.6;
	float rain = global_rain;
	float edge = 1.0 - step(ribbon + wash + (rnd - 0.5) * 1.4, dist);
	// La segunda línea, más afuera, respira despacio
	float sl = second_line + sin(TIME * 0.45 + w_pos.x * 0.008 - w_pos.z * 0.01) * 1.3;
	float line2 = step(abs(dist - sl - (rnd - 0.5) * 1.2), second_width * (0.6 + rnd * 0.6));
	float foam = max(edge, line2 * 0.92);
	// Invierno: el mar oscuro y frío (lo bajo junto a la costa sigue más claro)
	col = mix(col, winter_col * (0.85 + 0.3 * rnd), global_season.w * 0.6 * smoothstep(4.0, 30.0, dist));
	// Mar de tormenta: gris verdoso (la referencia lo tiene claro, no casi negro)
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, mix(vec3(lum) * 1.3, storm_col, 0.75), rain * 0.85);
	// Espuma de tormenta: un encaje roto que sale del ruido (no de las caras: mar adentro
	// miden hasta 90 m y daban triángulos blancos gigantes), ancho junto a la costa y
	// cada vez más ralo hacia afuera; se corre despacio con el oleaje
	// (manchones de 1 a 3 m como la referencia; más fino se veía granulado)
	vec2 fuv = w_pos.xz / 38.0 + vec2(TIME * 0.006, TIME * 0.003);
	float lace = texture(foam_noise, fuv).r * 0.8 + texture(foam_noise, fuv * 1.9 + 0.3).r * 0.2;
	float band = 1.0 - smoothstep(3.0, 28.0, dist + (rnd - 0.5) * 3.0);
	float storm_foam = smoothstep(0.62 - band * 0.12, 0.66 - band * 0.12, lace) * band * rain;
	foam = max(foam, storm_foam * 0.92);
	col = mix(col, foam_col, foam);

	vec3 ray = normalize(w_pos - CAMERA_POSITION_WORLD);
	// Destellos: la normal de la cara, inclinada por su número propio, que cambia despacio
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 tl = vec2(sin(rnd * 91.0 + TIME * 0.8), cos(rnd * 57.0 + TIME * 0.6)) * glint_tilt;
	vec3 ng = normalize(nw + vec3(tl.x, 0.0, tl.y));
	// Gradual: unas pocas caras blancas y alrededor algunas apenas más claras (con un corte
	// seco, desde arriba el mar se llenaba de triángulos blancos como papelitos)
	float glint = smoothstep(0.992, 0.9995, dot(reflect(ray, ng), normalize(glint_dir)));
	glint *= glint;
	glint *= 0.55 + 0.45 * sin(TIME * 2.3 + rnd * 60.0);   // titila
	float gd = length(w_pos - CAMERA_POSITION_WORLD);
	glint *= smoothstep(45.0, 110.0, gd);   // de cerca, una cara es enorme
	// La cara encendida brilla en chispas chicas (un rombo por celda de 2,4 m), no entera:
	// con el sol bajo, mirando hacia él, el mar se llenaba de triángulos blancos grandes.
	// Muy lejos la celda ya es menos que un píxel y vuelve a brillar la cara.
	vec2 gc = w_pos.xz / 2.4;
	float gh = fract(sin(dot(floor(gc), vec2(12.9898, 78.233))) * 43758.5453);
	vec2 gp = fract(gc) - (0.3 + 0.4 * vec2(gh, fract(gh * 13.7)));
	float spark = 1.0 - smoothstep(0.17, 0.25, abs(gp.x) + abs(gp.y));
	glint *= mix(spark, 1.0, smoothstep(260.0, 560.0, gd));
	// Lejos el mar se aclara (iluminado como el agua: de noche no brilla)
	float below = -ray.y;
	float haze = 1.0 - smoothstep(0.0, sin(radians(haze_deg)), below);
	col = mix(col, haze_col, haze * haze * 0.85);
	// Bruma del horizonte: 1 en la línea del horizonte, 0 a mist_deg por debajo
	float mist = 1.0 - smoothstep(0.0, sin(radians(mist_deg)), below);
	mist *= mist;

	// Anillos de las gotas: uno por celda de 1,6 m que crece y se borra, solo cerca
	float cam_d = length(w_pos - CAMERA_POSITION_WORLD);
	if (rain > 0.01) {
		vec2 cell = floor(w_pos.xz / 1.6);
		float hh = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
		float tt = fract(TIME * 0.8 + hh);
		vec2 ctr = (cell + 0.25 + 0.5 * vec2(hh, fract(hh * 7.13))) * 1.6;
		float ring = 1.0 - smoothstep(0.0, 0.05, abs(length(w_pos.xz - ctr) - tt * 0.55));
		ring *= (1.0 - tt) * rain * (1.0 - smoothstep(25.0, 70.0, cam_d));
		col = mix(col, foam_col, ring * 0.55);
	}
	// La niebla de la lluvia sobre el agua
	float rfog = 1.0 - exp(-cam_d * max(fog_density - BASE_FOG, 0.0));
	col = mix(col, mist_col * 0.9, rfog);

	vec4 zr = zone_rings(w_pos.xz);   // el área de trabajo del pescador cae sobre el agua (ZoneRing)
	col = mix(col, zr.rgb, zr.a);
	ALBEDO = col * (1.0 - mist);
	EMISSION = zr.rgb * zr.a * 0.3 + foam_col * foam * 0.18   // la espuma sigue blanca aun en la sombra
		+ glint_col * glint_energy * glint * (1.0 - foam) * (1.0 - mist) * (1.0 - rain)
		+ mist_col * mist_energy * mist;
	// En el borde mismo el agua se vuelve transparente (no corta en seco contra la arena)
	ALPHA = max(max(max(clamp(mix(0.8, 0.96, smoothstep(0.0, 6.0, thickness)) * smoothstep(0.0, 0.06, thickness), 0.0, 1.0), foam), mist), zr.a);
	ROUGHNESS = mix(0.25, 0.6, foam);
	SPECULAR = 0.18 * (1.0 - mist);
}
