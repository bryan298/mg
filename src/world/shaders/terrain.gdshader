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
// medio, B cuánta huella (en la piedra, 0 grava y 1 empedrado), A tierra (0) o piedra (1)
global uniform sampler2D global_road_tex : filter_linear, repeat_disable;   // filtrada: sin filtro el borde salía en escalones de medio metro
global uniform vec2 global_road_map;
uniform vec3 road_dirt : source_color = vec3(0.52, 0.43, 0.32);   // tierra apagada, marrón grisáceo (panel "Dirt path")
uniform vec3 road_rut : source_color = vec3(0.45, 0.36, 0.26);    // las huellas de carro, tenues
uniform vec3 road_edge : source_color = vec3(0.47, 0.45, 0.30);   // la orilla: tierra con pasto ralo
// La grava y el empedrado (13c; paneles "Gravel road" y "Cobbled road" de la referencia)
uniform vec3 road_gravel : source_color = vec3(0.70, 0.66, 0.58);   // grava clara, arena gris
uniform vec3 road_pebble : source_color = vec3(0.47, 0.46, 0.44);   // las piedritas
uniform vec3 road_cobble : source_color = vec3(0.60, 0.61, 0.62);   // el adoquín, gris
uniform vec3 road_mortar : source_color = vec3(0.35, 0.31, 0.26);   // la junta: tierra oscura
uniform vec3 road_curb : source_color = vec3(0.34, 0.35, 0.37);     // el cordón, más oscuro
// Las marcas del suelo (12-dic, GroundMarks): R la aldea, G la tierra pisada, B la orilla de los campos
global uniform sampler2D global_marks_tex : filter_linear, repeat_disable;
global uniform vec2 global_marks_map;
#include "res://src/world/shaders/clearing.gdshaderinc"
uniform vec3 clear_bare : source_color = vec3(0.36, 0.29, 0.20);       // la tierra del bosque recién talado, con hojarasca
uniform vec3 clear_bare_dark : source_color = vec3(0.27, 0.21, 0.14);  // y húmeda
uniform float soft_far : hint_range(0.0, 1.0) = 0.2;    // cuánto se suaviza la luz de las facetas lejos de la aldea
uniform float soft_near : hint_range(0.0, 1.0) = 0.8;   // y en la aldea (las facetas grandes se leían como un mosaico)
uniform float sub_m = 2.2;                               // el lado de las facetas chicas de la aldea (dibujadas, no de la malla)
uniform vec3 tread_dirt : source_color = vec3(0.49, 0.41, 0.30);   // la tierra pisada
uniform vec3 tread_dark : source_color = vec3(0.35, 0.28, 0.20);   // lo más pisado: barro oscuro junto a la puerta
uniform vec3 edge_grass : source_color = vec3(0.44, 0.45, 0.27);   // la orilla del campo: pasto pisado (apenas más apagado)
uniform vec3 edge_soil : source_color = vec3(0.40, 0.31, 0.22);    // y tierra removida
#include "res://src/world/shaders/soil.gdshaderinc"
#include "res://src/world/shaders/season.gdshaderinc"
#include "res://src/world/shaders/zone_ring.gdshaderinc"

varying vec3 w_pos;
varying vec3 w_nrm;
varying vec3 w_soft;    // la normal suave del vértice (TerrainView la trae en UV: x, z)
varying vec2 face_xz;   // el centro de la cara (UV2): la nieve, por cara
varying vec4 face_open; // CUSTOM0 (TerrainView): rgb el color de la cara sin bosque (sRGB), a 1 si está bajo el agua

// Las piedras de la grava y el empedrado (13c): celdas de Voronoi en el mundo. Devuelve (F1, F2 − F1,
// azar de la celda); `to_c`: de este punto al centro de su piedra (para el relieve).
vec2 road_hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
vec3 road_cells(vec2 x, out vec2 to_c) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	to_c = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + road_hash2(n + g) * 0.7 + 0.15 - f;   // el centro lejos del borde de la celda: piedras más parejas
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = road_hash2(n + g + 17.31).x; to_c = r; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(sqrt(d1), sqrt(d2) - sqrt(d1), id);
}

void vertex() {
	face_open = CUSTOM0;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 sn = vec3(UV.x, sqrt(max(1.0 - dot(UV, UV), 0.0)), UV.y);
	w_soft = normalize((MODEL_MATRIX * vec4(sn, 0.0)).xyz);
	face_xz = UV2;
}

void fragment() {
	vec3 col = COLOR.rgb;
	float forest_a = COLOR.a;
	// Lo talado (Clearings): del piso del bosque a tierra pelada y, con los días, al pasto que tendría sin el bosque
	// (CUSTOM0, por cara). Se lee en el centro de la cara: el borde sigue las facetas
	vec2 clr = clearing_at(face_xz);
	if (clr.r > 0.004 && face_open.a < 0.5) {
		float grow = clr.g;
		vec3 open_c = face_open.rgb;
		open_c = mix(pow((open_c + vec3(0.055)) / 1.055, vec3(2.4)), open_c / 12.92, lessThan(open_c, vec3(0.04045)));
		vec3 bare = mix(col, mix(clear_bare, clear_bare_dark, road_hash2(face_xz).x), 0.6);   // tierra oscura con la hojarasca del bosque
		col = mix(col, mix(bare, open_c, grow), clr.r);
		forest_a *= 1.0 - clr.r;   // la hojarasca del otoño, solo bajo el bosque que queda
	}
	vec3 base = col;
	float h = w_pos.y - sea_level;
	// Nieve: en las caras que miran al cielo, en manchones que crecen con el invierno
	float macro = texture(noise_tex, w_pos.xz / 900.0).r;
	// En manchones (pareja dejaba todo blanco y al usuario no le gustó): crecen con el
	// invierno pero dejan pasto a la vista; un poco más en lo alto
	// La estación en el pasto (verde fresco, trigo, paja, hojarasca, dormido): sobre el
	// agua; por la cara, para que cada faceta cambie entera
	float sn = texture(noise_tex, face_xz / 180.0 + vec2(0.23, 0.61)).r;
	if (h > 0.4) col = season_grass(col, sn, forest_a);
	// El pasto no es de un solo color por faceta (12-dic): manchones grandes entre oliva y pajizo, y menudos
	float grassy_f = smoothstep(0.006, 0.028, base.g - max(base.r, base.b)) * step(0.4, h);
	float mv = texture(noise_tex, w_pos.xz / 38.0 + vec2(0.71, 0.27)).r;
	float mv2 = texture(noise_tex, w_pos.xz / 9.0 + vec2(0.17, 0.53)).r;
	col *= mix(vec3(1.0), mix(vec3(0.9, 0.93, 0.88), vec3(1.07, 1.04, 0.94), mv) * (0.96 + 0.08 * mv2), grassy_f);
	// Las marcas del suelo (GroundMarks)
	vec4 mk = texture(global_marks_tex, w_pos.xz * global_marks_map.x + global_marks_map.y);
	float fpx0 = max(fwidth(w_pos.x), fwidth(w_pos.z));
	// En la aldea las facetas se ven más suaves (la luz con la normal suave) y más chicas: un tejido de triángulos de
	// sub_m dibujado, cada uno con su inclinación y su tono (de lejos se apaga: no titila)
	vec3 n_base = normalize(mix(w_nrm, w_soft, mix(soft_far, soft_near, mk.r)));
	float sub_k = mk.r * (1.0 - smoothstep(0.06, 0.2, fpx0)) * step(0.4, h);
	if (sub_k > 0.01) {
		vec2 q = mat2(vec2(0.956, 0.292), vec2(-0.292, 0.956)) * w_pos.xz / sub_m;   // girado 17°: no se alinea con nada
		q.x += q.y * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		vec2 rr = road_hash2(cell * vec2(2.0, 1.0) + vec2(step(1.0, f.x + f.y), 0.0));
		n_base = normalize(n_base + vec3(rr.x - 0.5, 0.0, rr.y - 0.5) * 0.28 * sub_k);
		col *= 1.0 + (fract(rr.x * 7.13 + rr.y) - 0.5) * 0.08 * sub_k;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n_base, 0.0)).xyz);
	// La tierra pisada: debajo de las obras, la lengua de la puerta, el pozo. El borde se rompe con ruido (como el de
	// los caminos) y el pasto entra de a poco; lo más pisado, más oscuro
	if (mk.g > 0.004 && h > 0.3) {
		float nzt = (texture(noise_tex, w_pos.xz / 2.4 + vec2(0.31, 0.77)).r - 0.5) * 0.6 + (texture(noise_tex, w_pos.xz / 8.5 + vec2(0.62, 0.14)).r - 0.5) * 0.45;
		float trod = smoothstep(0.28, 0.72, mk.g + nzt * min(mk.g * 2.0, 1.0));
		float mott = texture(noise_tex, w_pos.xz / 1.2 + vec2(0.45, 0.09)).r;
		vec3 earth = mix(tread_dirt, tread_dark, clamp(smoothstep(0.6, 1.0, mk.g) * 0.55 + (mott - 0.5) * 0.5, 0.0, 1.0));
		earth = mix(road_edge, earth, smoothstep(0.25, 0.85, trod));
		col = mix(col, earth, trod);
	}
	// La orilla de los campos: pasto pisado y tierra removida, despareja: el campo no queda pegado sobre el prado
	if (mk.b > 0.004 && h > 0.3) {
		float nzf = (texture(noise_tex, w_pos.xz / 3.1 + vec2(0.83, 0.41)).r - 0.5) * 0.55 + (texture(noise_tex, w_pos.xz / 10.0 + vec2(0.27, 0.66)).r - 0.5) * 0.4;
		// Sobre todo pasto pisado y en manchas (con 0,9 parejo era un marco marrón alrededor de cada campo); la tierra,
		// solo pegada al borde y salteada
		float fe = smoothstep(0.4, 0.85, mk.b + nzf * 1.0);
		vec3 band = mix(edge_grass, edge_soil, smoothstep(0.8, 1.05, mk.b + nzf * 0.6));
		col = mix(col, band, fe * 0.6);
	}
	// Los caminos (13a): el borde se come con ruido (el pasto entra de a poco y no hay línea recta), las
	// huellas a una distancia fija del medio, la orilla con pasto ralo y cada cara con su tono (facetado)
	float road = 0.0;
	float w_dirt = 1.0;   // cuánto de tierra (lo demás, grava o empedrado: menos charcos)
	vec4 rd = texture(global_road_tex, w_pos.xz * global_road_map.x + global_road_map.y);
	if (rd.r > 0.004) {
		float nz = (texture(noise_tex, w_pos.xz / 3.4).r - 0.5) * 0.5 + (texture(noise_tex, w_pos.xz / 11.0 + vec2(0.41, 0.17)).r - 0.5) * 0.35;
		// El nivel (13c), en dos canales (RoadMask): A cuánto es de piedra y B, en la piedra, cuánto empedrado.
		// Entre un tramo de grava y uno empedrado se pasa neto (donde se dejó de poner adoquines)
		float stone = rd.a;
		float w_cob = stone * smoothstep(0.35, 0.65, rd.b / max(stone, 0.001));   // B / A: entre tierra (sin huellas cerca de la piedra) y piedra, el filtro no inventa grava
		float w_grav = stone - w_cob;
		w_dirt = 1.0 - stone;
		float fpx = max(fwidth(w_pos.x), fwidth(w_pos.z));   // metros por píxel: de lejos el detalle se aplana (sin titilar)
		// El borde: la tierra se pierde de a poco en el pasto; la grava, neta pero despareja; el empedrado, neto contra su cordón
		float soft = smoothstep(0.2, 0.75, rd.r + nz * min(rd.r * 2.5, 1.0));
		float er = clamp(fwidth(rd.r), 0.004, 0.03);   // con tope: de lejos el cordón no se come el camino (el borde se ensanchaba con la distancia)
		float firm = smoothstep(0.52 - er * 2.0, 0.52 + er * 2.0, rd.r + nz * 0.55 * min(rd.r * 2.5, 1.0));
		float hard = smoothstep(0.605 - er, 0.615 + er, rd.r);
		road = soft * w_dirt + firm * w_grav + hard * w_cob;
		float fr_road = fract(sin(dot(floor(face_xz * 4.0), vec2(12.99, 78.23))) * 43758.5);
		vec3 surf = vec3(0.0);
		if (w_dirt > 0.001) {
			vec3 dirt = road_dirt * (0.93 + 0.14 * fr_road);
			float rut = rd.b * (1.0 - smoothstep(0.0, 0.15, stone)) * (1.0 - smoothstep(0.035, 0.09, abs(rd.g - 0.42)));   // las huellas, solo en la tierra
			dirt = mix(dirt, road_rut, rut * 0.45);
			dirt = mix(road_edge * (0.93 + 0.14 * fr_road), dirt, smoothstep(0.35, 0.95, soft));
			surf += dirt * w_dirt;
		}
		if (w_grav > 0.001) {   // la grava: arena clara manchada, con piedritas de varios tamaños y tres tonos
			vec2 tc;
			float mott = texture(noise_tex, w_pos.xz / 1.7 + vec2(0.13, 0.71)).r;
			vec3 grav = road_gravel * (0.9 + 0.12 * fr_road + 0.2 * (mott - 0.5)) * (0.97 + 0.06 * nz);
			vec3 pc = road_cells(w_pos.xz / 0.26, tc);   // las piedritas: cada celda con una o ninguna, de su tamaño y su tono
			float rad = 0.1 + 0.17 * fract(pc.z * 7.31);
			float aa = max(fwidth(pc.x), 0.01);
			float peb = (1.0 - smoothstep(rad - aa, rad + aa, pc.x)) * step(0.6, pc.z);   // ralas: con más, parecía un estampado de lunares
			float tone = fract(pc.z * 13.7);
			vec3 pcol = tone < 0.4 ? road_pebble : (tone < 0.75 ? road_pebble * vec3(1.18, 1.1, 0.98) : road_gravel * 1.15);
			float det = 1.0 - smoothstep(0.03, 0.08, fpx);
			grav = mix(grav, pcol, peb * det * 0.7);   // planas: con relieve, de este tamaño se leían como pozos
			vec3 sc = road_cells(w_pos.xz / 0.1, tc);   // la arenilla, más fina y más tenue
			float grit = (1.0 - smoothstep(0.18, 0.3, sc.x)) * step(0.5, sc.z) * (1.0 - smoothstep(0.012, 0.03, fpx));
			grav = mix(grav, road_pebble * 1.05, grit * 0.35);
			grav = mix(road_edge * 0.95, grav, smoothstep(0.5, 0.8, rd.r + nz * 0.3));   // la orilla: grava y tierra con el pasto
			surf += grav * w_grav;
		}
		if (w_cob > 0.001) {   // el empedrado: piedras redondas con su junta y el cordón oscuro a cada lado
			vec2 tc;
			vec3 cc = road_cells(w_pos.xz / 0.3, tc);
			float det = 1.0 - smoothstep(0.07, 0.16, fpx);
			vec3 stone_c = road_cobble * (0.82 + 0.3 * cc.z) * (1.0 - 0.28 * smoothstep(0.15, 0.55, cc.x));   // cada piedra con su tono, el centro más claro
			float aa = max(fwidth(cc.y), 0.002);
			float mortar = 1.0 - smoothstep(0.07 - aa, 0.07 + aa, cc.y);
			vec3 cob = mix(stone_c, road_mortar, mortar);
			cob = mix(mix(road_cobble * 0.84, road_mortar, 0.2), cob, det);   // de lejos, el gris de todo junto (el mismo promedio que de cerca)
			// El cordón: la franja de adentro del borde (la cobertura entre 0,61 y 0,85 es el último cuarto de metro);
			// sigue también el borde redondeado de los cruces
			float curb = hard * (1.0 - smoothstep(0.83 - er, 0.87 + er, rd.r));
			vec2 kc_to;
			vec3 kc = road_cells(w_pos.xz / 0.55, kc_to);
			vec3 curbc = road_curb * (0.86 + 0.26 * kc.z);
			curbc = mix(curbc, road_curb * 0.55, (1.0 - smoothstep(0.05 - aa, 0.05 + aa, kc.y)) * det);
			cob = mix(cob, curbc, curb);
			surf += cob * w_cob;
			// El relieve de cada piedra: la normal se inclina hacia afuera del centro (el sol las marca); la junta, plana
			vec2 tilt = -tc * 0.55 * (1.0 - mortar) * (1.0 - curb) * det * w_cob * hard;
			vec3 nw = normalize(w_nrm + vec3(tilt.x, 0.0, tilt.y));
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(nw, 0.0)).xyz, w_cob * hard));
		}
		col = mix(col, surf, road);
	}
	// La helada: el pasto de lo plano amanece blanquecino (el bosque abriga: menos)
	float grassy0 = smoothstep(0.006, 0.028, base.g - max(base.r, base.b));
	col = mix(col, snow_shade(FROST) * (0.8 + 0.4 * macro), global_frost * 0.28 * grassy0 * (1.0 - road) * (1.0 - forest_a * 0.7) * smoothstep(0.7, 0.9, w_nrm.y) * step(0.4, h));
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
	pud = max(pud, road * w_dirt * smoothstep(0.62, 0.67, pa) * 0.85);   // la tierra del camino junta más charcos; la grava y el empedrado escurren (13c)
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
	// El área de trabajo de un edificio (ZoneRing): pintada en el suelo, con un poco de luz propia (se lee en la sombra)
	vec4 zr = zone_rings(w_pos.xz) * (1.0 - step(0.5, face_open.a));   // bajo el agua lo pinta el agua (si no, se veía doble)
	col = mix(col, zr.rgb, zr.a);
	ALBEDO = col;
	EMISSION = zr.rgb * zr.a * 0.3;
	ROUGHNESS = mix(mix(mix(0.92, 0.45, wet), 0.03, puddle), 0.95, soil_k);
	SPECULAR = mix(mix(0.25, 0.45, wet), 0.7, puddle);
}
