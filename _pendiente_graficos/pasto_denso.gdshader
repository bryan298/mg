shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// ═══════════════════════════════════════════════════════════════════════════
//  Pasto denso de Salmar (GrassField.gd)
// ═══════════════════════════════════════════════════════════════════════════
//  Baldosas de 8 m que siguen a la cámara y comparten UNA malla de matas. Todo lo
//  que depende del lugar lo resuelve este shader:
//    - la altura del suelo, de la textura de alturas del mundo (bilineal exacta,
//      la misma cuenta que WorldGenerator3D.get_height);
//    - si crece pasto: sobre el nivel del mar y la playa, en pendientes suaves, por
//      debajo de las cumbres, fuera de edificios, caminos y lagos (clear_tex);
//    - tamaño, giro, inclinación y desplazamiento de cada mata, con un hash de su
//      posición en el MUNDO: la baldosa se repite pero no se nota;
//    - el color: suelo_pasto(), la misma función que el terreno;
//    - el viento: ráfagas que recorren el campo (global_wind_*).
//  Hacia el borde del radio las matas se achican hasta desaparecer en el terreno.
// ═══════════════════════════════════════════════════════════════════════════

#include "res://assets/shaders/salmar_suelo.gdshaderinc"

uniform sampler2D height_tex : filter_linear;      // RF, (grid+1)², un texel por metro (bilineal por hardware)
uniform sampler2D clear_tex : filter_linear;       // R8: 1 crece, 0 despejado
uniform float world_cells = 1400.0;
uniform float sea_level = 0.0;
uniform float radius = 56.0;
uniform vec3 focus = vec3(0.0);
uniform float dryness = 0.25;
uniform float snow_amount = 0.0;
uniform float height_scale = 1.0;                  // 1 cerca; la baldosa lejana usa matas más grandes

global uniform float global_wind_strength;
global uniform vec3 global_wind_dir;

varying float v_h;          // 0 base … 1 punta
varying vec3 v_wpos;
varying vec3 v_col;
varying float v_rand;
varying float v_tone;
varying float v_alive;

// Altura bilineal: el filtro del hardware sobre la textura de alturas (centro del
// texel = punto de la grilla). Una lectura en vez de cuatro.
float alt(vec2 p) {
	return texture(height_tex, (p + 0.5) / (world_cells + 1.0)).r;
}

void vertex() {
	// Origen de la mata en el mundo (MODEL_MATRIX ya incluye la baldosa y la instancia,
	// que solo trasladan). Los sorteos salen de esa posición: cada mata distinta aunque
	// la baldosa se repita.
	vec3 mata = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float r1 = s_hash2(mata.xz * 0.731 + vec2(0.5, 1.3));
	float r2 = s_hash2(mata.xz * 1.117 + vec2(17.3, 4.1));
	float r3 = s_hash2(mata.xz * 0.519 + vec2(41.9, 9.7));
	vec2 jitter = (vec2(r1, r2) - 0.5) * 0.45;
	vec2 base_xz = mata.xz + jitter;

	// ¿Crece acá?
	float h = alt(base_xz);
	float hx = alt(base_xz + vec2(1.5, 0.0));
	float hz = alt(base_xz + vec2(0.0, 1.5));
	float slope = length(vec2(hx - h, hz - h)) / 1.5;
	float above = h - sea_level;
	vec2 uvw = (base_xz + 0.5) / (world_cells + 1.0);
	float clear = texture(clear_tex, uvw).r;
	float grow = smoothstep(1.4, 2.6, above)               // la playa y lo que moja la marea
		* (1.0 - smoothstep(0.55, 0.85, slope))            // pendientes: roca
		* (1.0 - smoothstep(24.0, 34.0, above))            // cumbres
		* smoothstep(0.35, 0.65, clear);
	// Matas altas y bajas, y claros donde asoma la tierra (los mismos del terreno)
	float matas = suelo_matas_rapido(base_xz);
	float claro = suelo_claros_rapido(base_xz);
	float alto = mix(0.55, 1.25, smoothstep(0.25, 0.75, matas)) * (1.0 - claro * 0.85);
	// Distancia a la cámara: se achica hacia el borde del radio
	float d = length(base_xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(radius * 0.62, radius * 0.97, d);
	float s = grow * alto * fade * (0.75 + r3 * 0.5) * height_scale * (1.0 - snow_amount * 0.7);
	v_alive = step(0.02, s);

	// Giro por mata (la malla gira entera alrededor de su base)
	float ang = r1 * 6.2831;
	mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
	vec3 lv = VERTEX;
	lv.xz = rot * lv.xz;
	lv.y *= s;
	lv.xz *= mix(0.7, 1.0, clamp(s, 0.0, 1.0));
	v_h = UV.y;
	v_tone = UV.x;

	// Viento: una onda larga que recorre el campo + temblor de cada hoja
	vec2 wdir = normalize(global_wind_dir.xz + vec2(0.0001));
	float t = TIME;
	float gust = sin(dot(base_xz, wdir) * 0.18 - t * 1.6) * 0.5 + 0.5;
	gust = gust * gust;
	float flutter = sin(t * 3.7 + r2 * 20.0 + base_xz.x * 0.7) * 0.25;
	float bend = (0.15 + global_wind_strength * 2.2) * (0.35 + gust * 0.9) + flutter * 0.15;
	float k = v_h * v_h;
	lv.xz += wdir * bend * k * 0.35 * s;
	lv.y -= abs(bend) * k * 0.08 * s;

	vec3 wpos = vec3(base_xz.x, h - 0.03, base_xz.y) + lv;
	v_wpos = wpos;
	// El color se calcula una vez por vértice (en el fragmento se repetía por cada
	// píxel de cada hoja superpuesta)
	v_col = suelo_pasto_rapido(base_xz, dryness);
	v_rand = r3;
	// Vuelta a espacio local: la matriz solo traslada, alcanza con restar el origen
	VERTEX = wpos - mata;
	// Normal hacia arriba e inclinada con la hoja: iluminación de pradera, no de tarjeta
	NORMAL = normalize(vec3(lv.x * 0.6, 1.0, lv.z * 0.6));
}

void fragment() {
	if (v_alive < 0.5) { discard; }
	vec3 pr = v_col;
	// Base oscura (sombra entre tallos), punta más clara y un poco más seca
	vec3 col = mix(pr * 0.45, pr * 1.08, smoothstep(0.0, 0.85, v_h));
	col = mix(col, SUELO_DRY, smoothstep(0.7, 1.0, v_h) * (0.10 + dryness * 0.25));
	col *= 0.88 + v_rand * 0.18;
	// Cada hoja con su tono: algunas más amarillas o secas, otras más oscuras
	col = mix(col, col * vec3(1.10, 1.02, 0.80), smoothstep(0.75, 1.0, v_tone) * 0.6);
	col = mix(col, col * vec3(0.80, 0.90, 0.78), smoothstep(0.25, 0.0, v_tone) * 0.5);
	// Nieve que se asienta en las puntas
	col = mix(col, vec3(0.90, 0.92, 0.95), snow_amount * smoothstep(0.4, 1.0, v_h) * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.18;
	// La luz atraviesa la hoja a contraluz: el pasto brilla contra el sol bajo
	BACKLIGHT = col * vec3(0.45, 0.55, 0.30) * v_h;
	AO = mix(0.45, 1.0, v_h);
	AO_LIGHT_AFFECT = 0.6;
}
