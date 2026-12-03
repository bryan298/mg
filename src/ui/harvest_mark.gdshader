shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  El medallón sobre lo marcado para cosechar (HarvestTool, paso 9.1), como en la referencia
//  del usuario (docs/referencias/fase9/obras_9.2.jpg, panel 6): un disco de color con borde
//  oscuro y aro claro, el ícono de lo que es (pino, piedra, bayas: los del pipeline de íconos)
//  y una línea de puntos que baja hasta lo marcado. Siempre a la vista (aunque lo tape la
//  copa) y más grande de lejos. INSTANCE_CUSTOM.x = 0 árbol, 1 roca, 2 bayas.
//  El quad mide 1 × 2,4: arriba el medallón (centrado en el origen), abajo la línea.
// ═══════════════════════════════════════════════════════════════════════════
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float size = 0.9;
uniform float grow_from = 30.0;
uniform float grow_max = 3.5;
uniform sampler2D tex_tree : source_color, filter_linear_mipmap;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap;
uniform sampler2D tex_berry : source_color, filter_linear_mipmap;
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
		// La línea de puntos hasta lo marcado
		float t = (v_uv.y - BADGE) / (1.0 - BADGE);
		if (abs(v_uv.x - 0.5) > 0.028 || fract(t * 9.0) > 0.5) discard;
		ALBEDO = vec3(0.95, 0.90, 0.78);
		ALPHA = 0.85 * (1.0 - t * 0.6);
	} else {
		vec2 q = vec2(v_uv.x * 2.0 - 1.0, v_uv.y / BADGE * 2.0 - 1.0);
		float r = length(q);
		if (r > 1.0) discard;
		vec3 disc = v_kind < 0.5 ? vec3(0.22, 0.50, 0.20) : (v_kind < 1.5 ? vec3(0.52, 0.52, 0.53) : vec3(0.66, 0.12, 0.12));
		// Un poco de relieve: más claro arriba, más oscuro abajo
		vec3 col = disc * (1.08 - q.y * 0.18);
		if (r > 0.80) col = mix(disc * 1.45, vec3(0.97, 0.92, 0.80), 0.35);   // el aro claro
		if (r > 0.90) col = vec3(0.14, 0.09, 0.05);                            // el borde oscuro
		vec2 iuv = q * 0.62 * 0.5 + 0.5;                                       // el ícono, adentro
		if (r < 0.80 && all(greaterThanEqual(iuv, vec2(0.0))) && all(lessThanEqual(iuv, vec2(1.0)))) {
			vec4 ic = v_kind < 0.5 ? texture(tex_tree, iuv) : (v_kind < 1.5 ? texture(tex_rock, iuv) : texture(tex_berry, iuv));
			col = mix(col, ic.rgb * 1.1, ic.a);
		}
		ALBEDO = col;
		ALPHA = 0.97;
	}
}
