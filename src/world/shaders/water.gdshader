shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// ═══════════════════════════════════════════════════════════════════════════
//  Mar de Salmar (reinicio).
//  - El color sale del espesor real del agua (la profundidad de la escena detrás):
//    celeste transparente en la orilla, verde azulado a media agua, azul profundo lejos.
//  - Espuma en la línea de costa, con bandas que avanzan como olas que rompen.
//  - Ondas suaves en los vértices y dos mapas de normales que se cruzan, para que el
//    sol y el cielo se reflejen con brillo.
// ═══════════════════════════════════════════════════════════════════════════

uniform vec3 shallow : source_color = vec3(0.36, 0.78, 0.74);
uniform vec3 mid : source_color = vec3(0.10, 0.50, 0.60);
uniform vec3 deep : source_color = vec3(0.04, 0.22, 0.38);
uniform vec3 foam_col : source_color = vec3(0.96, 0.98, 0.97);
uniform float depth_scale = 5.0;
uniform float wave_height = 0.14;
uniform float foam_width = 1.1;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_noise : filter_linear_mipmap, repeat_enable;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	VERTEX.y += (sin(w_pos.x * 0.07 + t * 0.8) + sin(w_pos.z * 0.09 + t * 0.65) * 0.8) * wave_height * 0.5;
}

void fragment() {
	// Dónde está el fondo detrás de este píxel (mundo)
	float depth = textureLod(DEPTH_TEXTURE, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 bottom = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float thickness = max(w_pos.y - bottom.y, 0.0);
	float td = 1.0 - exp(-thickness / depth_scale);

	vec3 col = mix(shallow, mid, smoothstep(0.0, 0.55, td));
	col = mix(col, deep, smoothstep(0.55, 1.0, td));

	// Normales cruzadas
	vec2 uv1 = w_pos.xz * 0.025 + TIME * vec2(0.010, 0.006);
	vec2 uv2 = w_pos.xz * 0.043 - TIME * vec2(0.007, 0.011);
	vec3 n1 = texture(normal_a, uv1).rgb;
	vec3 n2 = texture(normal_b, uv2).rgb;
	NORMAL_MAP = normalize((n1 + n2) * 0.5);
	NORMAL_MAP_DEPTH = 0.55;

	// Espuma de orilla: una franja fija y bandas que avanzan hacia la costa
	float fn = texture(foam_noise, w_pos.xz * 0.06 + TIME * 0.02).r;
	float edge = 1.0 - smoothstep(0.0, foam_width, thickness + (fn - 0.5) * 0.5);
	float bands = smoothstep(0.75, 0.95, sin(thickness * 4.0 - TIME * 1.6) * 0.5 + 0.5)
		* (1.0 - smoothstep(0.4, 2.4, thickness)) * smoothstep(0.35, 0.65, fn);
	float foam = clamp(edge * 0.9 + bands * 0.6, 0.0, 1.0);
	col = mix(col, foam_col, foam);

	ALBEDO = col;
	ALPHA = clamp(mix(0.45, 0.94, td) + foam * 0.6, 0.0, 1.0);
	ROUGHNESS = mix(0.05, 0.5, foam);
	SPECULAR = 0.6;
}
