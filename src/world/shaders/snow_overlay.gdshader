shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  La nieve y la escarcha encima de lo construido (paso 11a, panel 4 de
//  docs/referencias/fase11/lena_11a.jpg): se pone como `material_overlay` de cada edificio y
//  blanquea las caras que miran al cielo (techos, el lomo de los troncos, la leña apilada)
//  según la nieve del suelo (`global_snow`) y la helada (`global_frost`). Con `cold` (por
//  instancia: la casa sin leña con frío) la escarcha cubre el techo entero, azulada: la casa
//  fría se ve fría sin abrir nada.
// ═══════════════════════════════════════════════════════════════════════════
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;
#include "res://src/world/shaders/season.gdshaderinc"

instance uniform float cold = 0.0;   // 0 … 1: la casa sin leña con frío
// Lo que se pudre (paso 11c, panel 1 y 2 de docs/referencias/fase11/pudre_11c.jpg): en las mallas
// de comida de una pila, manchas de su color de podrido (oliva el pescado, marrón la manzana,
// verde azulado el queso) que crecen con `rot.a` (0 … 1). Va en este mismo overlay porque una
// malla tiene uno solo.
instance uniform vec4 rot = vec4(0.0);
// Agua que se congela (los estanques de la salina, 11d; panel 4 de su referencia): con la helada o
// la nieve, hielo gris azulado entero, nunca nieve blanca (el blanco ahí es la costra de sal).
instance uniform float ice = 0.0;
// Lo pisado (los caminos, 13a; panel 8 de docs/referencias/fase13/caminos_1_tipos.jpg): la nieve no
// se junta tanto donde camina la gente y queda gris, más oscura que la del prado.
instance uniform float trod = 0.0;

varying vec3 v_wn;
varying vec3 v_wpos;

void vertex() {
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Un azar por faceta (las caras de los manojos de paja y de los troncos), estable
float facet_rand(vec3 p) {
	return fract(sin(dot(floor(p * 2.7), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float up = smoothstep(0.42, 0.78, v_wn.y);
	float r = facet_rand(v_wpos);
	float snow = smoothstep(0.08, 0.6, global_snow) * mix(0.55, 0.9, r);
	float frost = max(global_frost * 0.35, cold * mix(0.65, 0.95, r));
	if (ice > 0.5) {
		snow = 0.0;
		frost = max(global_frost, smoothstep(0.1, 0.6, global_snow)) * mix(0.72, 0.9, r);
	}
	snow *= 1.0 - trod * 0.4;
	float a = up * max(snow, frost);
	// Las manchas de lo podrido: primero unas facetas, después casi todas
	float spots = rot.a > 0.0 ? smoothstep(1.0 - rot.a * 1.15, 1.0 - rot.a * 1.15 + 0.22, facet_rand(v_wpos * 1.7 + 3.1)) * mix(0.82, 0.98, r) * min(rot.a * 1.4, 1.0) : 0.0;
	float all = 1.0 - (1.0 - a) * (1.0 - spots);
	if (all < 0.01) discard;
	vec3 c = mix(FROST, vec3(0.84, 0.88, 0.93), clamp(snow - frost * 0.5, 0.0, 1.0));
	c = mix(c, vec3(0.58, 0.60, 0.64), trod * 0.45);
	vec3 rc = pow(rot.rgb, vec3(2.2)) * mix(0.75, 1.05, r);   // el color llega en sRGB (como se escribe en CampView)
	ALBEDO = snow_shade(mix(rc, c, a / max(all, 0.001)));
	ROUGHNESS = 0.9;
	ALPHA = all;
}
