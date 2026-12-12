shader_type spatial;
// El piso de los campos (la tierra arada) y del mercado (la tierra apisonada): el color del vértice, escrito como se ve
// (sRGB), mate y de las dos caras, como el StandardMaterial3D que tenían; y encima el área de trabajo (ZoneRing), que
// si no quedaba tapada por el piso (12-dic).
render_mode cull_disabled;
#include "res://src/world/shaders/zone_ring.gdshaderinc"
uniform float roughness = 0.95;
varying vec3 vcol;
varying vec3 w_pos;

void vertex() {
	vec3 c = COLOR.rgb;
	vcol = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 zr = zone_rings(w_pos.xz);
	ALBEDO = mix(vcol, zr.rgb, zr.a);
	EMISSION = zr.rgb * zr.a * 0.3;
	ROUGHNESS = roughness;
}
