shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// fog_disabled: la niebla del Environment se mezclaba sobre el cono y, al ser aditivo,
// le SUMABA el color de la niebla en toda su superficie (una cuña gris con el corte
// del final a la vista, aunque el haz se apagara). El cono ya se desvanece solo.
// Haz del faro: cono aditivo que se desvanece a lo largo y hacia los bordes.
// Un SpotLight3D solo dibuja su haz donde hay niebla volumétrica, y alrededor del
// faro encendido la Bruma se despeja a propósito: sin esto el haz no se veía.

uniform vec4 color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform float intensity = 1.0;      // LighthouseSystem: fuerte de noche, casi nada de día
uniform float half_len = 35.0;      // media longitud del cono (local Y: −half_len en la linterna)

varying float along;

void vertex() {
	along = clamp((VERTEX.y + half_len) / (2.0 * half_len), 0.0, 1.0);   // 0 linterna … 1 punta
}

void fragment() {
	// Más brillante hacia el centro del cono visto de frente; se apaga en la silueta.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, 2.0);
	// max(…, 0): en la punta, la interpolación deja along apenas por encima de 1 y
	// pow() de un negativo es NaN: salía un anillo de puntos negros en la boca del cono.
	float fade = pow(max(1.0 - along, 0.0), 1.6);
	ALBEDO = color.rgb * intensity * 0.22 * core * fade;
}
