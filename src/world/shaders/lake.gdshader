shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// ═══════════════════════════════════════════════════════════════════════════
//  Agua de los lagos (LakeView; referencia docs/referencias/fase0/lago_arroyo.jpg).
//  Facetada como el mar pero quieta: ondas chicas, más verde y oscura, con brillo de
//  espejo (refleja el cielo). Cada cara trae su color por la hondura (COLOR) y UV.y su
//  número propio. Con lluvia: anillos de las gotas y el agua más gris.
//  En invierno se congela de a poco, desde la orilla y lo bajo hacia lo hondo: hielo
//  celeste pálido con grietas y la nieve que cayó encima, en manchones.
// ═══════════════════════════════════════════════════════════════════════════

global uniform float global_rain;
#include "res://src/world/shaders/zone_ring.gdshaderinc"
global uniform float global_wind_strength;
global uniform vec4 global_season;   // (fresh, dry, autumn, winter)
global uniform float global_snow;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform vec3 ring_col : source_color = vec3(0.86, 0.9, 0.9);
uniform vec3 sky_col : source_color = vec3(0.7, 0.8, 0.9);   // el cielo que refleja (lo pone Atmosphere)
uniform vec3 ice_col : source_color = vec3(0.58, 0.76, 0.86);
uniform vec3 ice_deep : source_color = vec3(0.30, 0.50, 0.63);   // hielo sobre lo hondo: se ve el agua oscura debajo
uniform vec3 crack_col : source_color = vec3(0.86, 0.92, 0.96);   // las grietas, blancas (aire en el hielo)
uniform vec3 snow_col : source_color = vec3(0.86, 0.9, 0.95);

// Grietas del hielo: los bordes de celdas de Voronoi (F2 − F1 chico)
float cracks(vec2 p) {
	vec2 c = floor(p);
	float f1 = 9.0;
	float f2 = 9.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = c + vec2(float(i), float(j));
			vec2 o = fract(sin(vec2(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)))) * 43758.5453);
			float d = length(g + o - p);
			if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
		}
	}
	return 1.0 - smoothstep(0.03, 0.09, f2 - f1);
}

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = (0.025 + global_wind_strength * 0.08) * (1.0 - smoothstep(0.4, 0.8, global_season.w));
	VERTEX.y += (sin(w_pos.x * 0.35 + TIME * 1.1) + sin(w_pos.z * 0.41 - TIME * 0.9)) * a;
}

void fragment() {
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float depth = textureLod(DEPTH_TEXTURE, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 bottom = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float thickness = clamp(w_pos.y - bottom.y, 0.0, 10.0);
	vec3 col = COLOR.rgb;
	float rain = global_rain;
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(lum) * vec3(0.92, 1.0, 1.0) * 0.95, rain * 0.45);
	if (rain > 0.01 && global_season.w < 0.4) {
		vec2 cell = floor(w_pos.xz / 1.3);
		float hh = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5);
		float tt = fract(TIME * 0.9 + hh);
		vec2 ctr = (cell + 0.25 + 0.5 * vec2(hh, fract(hh * 7.13))) * 1.3;
		float ring = 1.0 - smoothstep(0.0, 0.045, abs(length(w_pos.xz - ctr) - tt * 0.5));
		col = mix(col, ring_col, ring * (1.0 - tt) * rain * 0.6);
	}
	// Espejo: cuanto más rasante la mirada, más cielo refleja (de arriba se ve el fondo)
	vec3 V = normalize(CAMERA_POSITION_WORLD - w_pos);
	// (con más cielo el agua salía celeste pálida; la referencia es verde azulada)
	float fres = 0.05 + 0.35 * pow(1.0 - clamp(V.y, 0.0, 1.0), 2.5);
	// El hielo: primero en lo bajo de la orilla, al final en lo hondo
	float ice = smoothstep(0.0, 0.3, global_season.w * 3.2 - thickness * 0.32 - 0.25);
	float facet = fract(sin(dot(floor(w_pos.xz / 3.0), vec2(41.3, 289.1))) * 9631.7);
	vec3 icy = mix(ice_col, ice_deep, smoothstep(0.8, 3.5, thickness)) * (0.9 + 0.16 * facet);
	icy = mix(icy, crack_col, cracks(w_pos.xz / 9.0) * 0.2);
	// La nieve que cayó se junta contra la orilla (en el medio la barre el viento)
	float rim = 1.0 - smoothstep(0.25, 1.1, thickness);
	icy = mix(icy, snow_col, rim * smoothstep(0.1, 0.6, global_snow) * 0.9);
	col = mix(col * (1.0 - fres * 0.5), icy, ice);
	vec4 zr = zone_rings(w_pos.xz);   // el área de trabajo sobre el lago (ZoneRing)
	col = mix(col, zr.rgb, zr.a);
	ALBEDO = col;
	EMISSION = zr.rgb * zr.a * 0.3 + sky_col * fres * 0.32 * (1.0 - ice * 0.4);
	ALPHA = max(mix(clamp(mix(0.7, 0.97, smoothstep(0.0, 2.0, thickness)) * smoothstep(0.0, 0.05, thickness), 0.0, 1.0), 0.97, ice), zr.a);
	ROUGHNESS = mix(mix(0.06, 0.25, rain), 0.3, ice);
	SPECULAR = mix(0.4, 0.55, ice);
}
