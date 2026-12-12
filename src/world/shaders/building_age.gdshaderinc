// ═══════════════════════════════════════════════════════════════════════════
//  El paso del tiempo en lo construido (12-dic, el usuario: "las casas se van ensuciando con el tiempo"). Reemplaza al
//  material de cada superficie de un edificio terminado (BuildingAge.aged_material) y se ve IGUAL que él con `wear` y
//  `grime` en cero: el mismo color (el del material por el del vértice, que ColorMerge guarda en sRGB), la misma
//  rugosidad, el mismo metal. Cómo envejece: aging.gdshaderinc. Nada de esto toca la simulación.
// ═══════════════════════════════════════════════════════════════════════════
#include "res://src/world/shaders/aging.gdshaderinc"
uniform vec4 albedo : source_color = vec4(1.0);
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform bool vertex_color = false;
uniform bool vertex_srgb = false;

varying vec3 vcol;
varying float model_y;
varying vec3 w_pos;
varying vec3 w_n;

void vertex() {
	vec3 c = COLOR.rgb;
	if (vertex_srgb) c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	vcol = vertex_color ? c : vec3(1.0);
	model_y = VERTEX.y;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = age_color(albedo.rgb * vcol, w_pos, w_n, model_y);
	ROUGHNESS = mix(roughness, 0.95, wear * 0.5);
	METALLIC = metallic;
	SPECULAR = specular;
}
