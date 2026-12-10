shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  El cartel de estado sobre un edificio con un problema (10-dic, SiteStatus; como los carteles de Manor Lords). El
//  mismo medallón que harvest_mark (disco con aro de bronce y borde oscuro, la línea de puntos que baja al techo,
//  siempre a la vista y más grande de lejos), con un color y un ícono por estado. INSTANCE_CUSTOM.x:
//  0 lleno (ámbar, la carretilla llena), 1 no llegan (rojo oscuro; ícono provisorio), 2 sin gente (pizarra, la gente),
//  3 sin insumo (castaño; ícono provisorio), 4 parado por su meta (pergamino gris, el de "parar en" de la ficha).
//  El quad mide 1 × 2,4: arriba el medallón (centrado en el origen), abajo la línea.
// ═══════════════════════════════════════════════════════════════════════════
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float size = 0.9;
uniform float grow_from = 30.0;
uniform float grow_max = 3.5;
uniform sampler2D tex_0 : source_color, filter_linear_mipmap;
uniform sampler2D tex_1 : source_color, filter_linear_mipmap;
uniform sampler2D tex_2 : source_color, filter_linear_mipmap;
uniform sampler2D tex_3 : source_color, filter_linear_mipmap;
uniform sampler2D tex_4 : source_color, filter_linear_mipmap;
const float BADGE = 1.0 / 2.4;   // qué parte del alto es el medallón

varying vec2 v_uv;
varying float v_kind;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(center - CAMERA_POSITION_WORLD);
	float s = size * clamp(d / grow_from, 1.0, grow_max);
	vec3 p = center + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	v_uv = UV;
	v_kind = INSTANCE_CUSTOM.x;
}

void fragment() {
	if (v_uv.y > BADGE) {
		// La línea de puntos hasta el techo
		float t = (v_uv.y - BADGE) / (1.0 - BADGE);
		if (abs(v_uv.x - 0.5) > 0.028 || fract(t * 9.0) > 0.5) discard;
		ALBEDO = vec3(0.95, 0.90, 0.78);
		ALPHA = 0.85 * (1.0 - t * 0.6);
	} else {
		vec2 q = vec2(v_uv.x * 2.0 - 1.0, v_uv.y / BADGE * 2.0 - 1.0);
		float r = length(q);
		if (r > 1.0) discard;
		// Oscuros y saturados: la luz del día (AgX) los aclara mucho; con los valores del medallón del frío salían pastel
		vec3 disc = v_kind < 0.5 ? vec3(0.46, 0.27, 0.05) : (v_kind < 1.5 ? vec3(0.34, 0.06, 0.04) : (v_kind < 2.5 ? vec3(0.12, 0.17, 0.26) : (v_kind < 3.5 ? vec3(0.24, 0.14, 0.06) : vec3(0.30, 0.28, 0.22))));
		vec3 col = disc * (1.08 - q.y * 0.18);   // un poco de relieve: más claro arriba
		if (r > 0.78) col = mix(vec3(0.78, 0.55, 0.26), vec3(0.98, 0.84, 0.55), clamp(0.5 - q.y * 0.5, 0.0, 1.0));   // el aro de bronce
		if (r > 0.90) col = vec3(0.14, 0.09, 0.05);                            // el borde oscuro
		vec2 iuv = q * 0.68 + 0.5;                                              // el ícono entero, adentro del aro (estos íconos llenan su lámina)
		if (r < 0.80 && all(greaterThanEqual(iuv, vec2(0.0))) && all(lessThanEqual(iuv, vec2(1.0)))) {
			vec4 ic = v_kind < 0.5 ? texture(tex_0, iuv) : (v_kind < 1.5 ? texture(tex_1, iuv) : (v_kind < 2.5 ? texture(tex_2, iuv) : (v_kind < 3.5 ? texture(tex_3, iuv) : texture(tex_4, iuv))));
			col = mix(col, ic.rgb * 0.9, ic.a);
		}
		ALBEDO = col;
		ALPHA = 0.97;
	}
}
