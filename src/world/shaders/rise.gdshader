shader_type spatial;
// Un edificio que se levanta (pulido de las obras, 3-dic): se ve hasta `cut_y` (altura en el
// espacio del modelo) y lo de arriba todavía no está. El filo de lo recién puesto es más claro,
// como la madera recién cortada. Lo usa SitesView con un material por superficie del modelo.
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform float cut_y = 100.0;
uniform vec4 fresh : source_color = vec4(0.93, 0.80, 0.56, 1.0);
// El color del vértice, como lo usaba el material (10-dic): los edificios juntados por ColorMerge
// lo llevan ahí (en sRGB) y los de Gemini, la sombra horneada (lineal).
uniform bool vertex_color = false;
uniform bool vertex_srgb = false;
varying float model_y;
varying vec3 vcol;

void vertex() {
	model_y = VERTEX.y;
	vec3 c = COLOR.rgb;
	if (vertex_srgb) c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	vcol = vertex_color ? c : vec3(1.0);
}

void fragment() {
	if (model_y > cut_y) discard;
	float edge = smoothstep(cut_y - 0.12, cut_y, model_y);
	ALBEDO = mix(albedo.rgb * vcol, fresh.rgb, edge * 0.55);
	ROUGHNESS = roughness;
}
