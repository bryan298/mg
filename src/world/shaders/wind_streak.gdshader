shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// ═══════════════════════════════════════════════════════════════════════════
//  Línea de viento (WindStreaks): un trazo blanco fino y ondulado, como en los juegos
//  estilizados. La malla es una cinta recta (UV.x a lo largo, UV.y de un borde al otro);
//  acá se le da la forma: dos ondas (arriba-abajo y a los lados) que corren con el
//  tiempo, y el ancho se gira siempre hacia la cámara (se ve igual de fina desde arriba
//  que al ras). Lo visible es una franja que corre por la cinta: aparece la punta, se
//  dibuja y se borra la cola (progress 0 → 1). Una sola malla y un solo material para
//  todas: el avance, la onda y el largo van por instancia.
// ═══════════════════════════════════════════════════════════════════════════

instance uniform float progress = 0.0;   // vida de la línea, 0 … 1
instance uniform float seed = 0.0;
instance uniform float line_len = 9.0;   // m
instance uniform float fade = 1.0;       // de noche, casi nada

uniform float width = 0.1;               // m
uniform float wave = 0.75;               // m de la onda a los lados
uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 0.5);

varying float v_u;
varying float v_side;

vec3 shape(float u) {
	float ph = seed * 6.2831 + progress * 2.4;
	return vec3(u * line_len,
		sin(u * 9.0 + ph) * wave * 0.35,
		sin(u * 5.0 + ph * 1.3) * wave);
}

void vertex() {
	// VERTEX viene en el mundo (world_vertex_coords): se rehace desde la forma local
	float u = UV.x;
	v_u = u;
	v_side = UV.y * 2.0 - 1.0;
	vec3 p = (MODEL_MATRIX * vec4(shape(u), 1.0)).xyz;
	vec3 q = (MODEL_MATRIX * vec4(shape(u + 0.01), 1.0)).xyz;
	vec3 tangent = normalize(q - p);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - p);
	vec3 side = normalize(cross(tangent, to_cam));
	VERTEX = p + side * v_side * width * 0.5;
}

void fragment() {
	// La franja visible corre por la cinta: la punta va adelante, la cola la borra
	float head = progress * 1.45;
	float tail = head - 0.55;
	float a = smoothstep(tail, tail + 0.25, v_u) * (1.0 - smoothstep(head - 0.12, head, v_u));
	a *= 1.0 - smoothstep(0.35, 1.0, abs(v_side));          // bordes suaves
	a *= smoothstep(0.0, 0.08, v_u) * (1.0 - smoothstep(0.92, 1.0, v_u));
	ALBEDO = color.rgb;
	ALPHA = color.a * a * fade;
}
