shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  La barrita de vida sobre la cabeza (HealthBars), como en Farthest Frontier. Un quad por
//  persona en un MultiMesh, siempre mirando a la cámara; un poco más grande de lejos para que
//  se lea. INSTANCE_CUSTOM.x = la vida que le queda (0 … 1): verde, amarilla, roja.
// ═══════════════════════════════════════════════════════════════════════════
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 size = vec2(0.9, 0.12);       // metros, de cerca
uniform float grow_from = 35.0;            // desde acá crece con la distancia…
uniform float grow_max = 3.0;              // …hasta este tanto

varying vec2 v_uv;
varying float v_fill;

void vertex() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(center - CAMERA_POSITION_WORLD);
	vec2 s = size * clamp(d / grow_from, 1.0, grow_max);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 p = center + right * VERTEX.x * s.x + up * VERTEX.y * s.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	v_uv = UV;
	v_fill = clamp(INSTANCE_CUSTOM.x, 0.0, 1.0);
}

void fragment() {
	vec3 dark = vec3(0.04, 0.035, 0.03);
	vec3 col = mix(vec3(0.85, 0.12, 0.08), vec3(0.95, 0.75, 0.12), smoothstep(0.15, 0.5, v_fill));
	col = mix(col, vec3(0.3, 0.8, 0.22), smoothstep(0.5, 0.8, v_fill));
	float border = step(v_uv.x, 0.03) + step(0.97, v_uv.x) + step(v_uv.y, 0.16) + step(0.84, v_uv.y);
	vec3 c = v_uv.x < v_fill ? col : dark * 2.5;
	ALBEDO = border > 0.0 ? dark : c;
	ALPHA = 0.92;
}
