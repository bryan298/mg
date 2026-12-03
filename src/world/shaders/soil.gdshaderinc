// ═══════════════════════════════════════════════════════════════════════════
//  Los colores de las capas del suelo (SoilView), compartidos por el terreno y el pasto.
//  `soil` es la muestra de global_soil_tex: r fertilidad, g agua de abajo, b sal.
//  `view`: 1 fertilidad, 2 agua de pozo. Devuelve el color en lineal.
//  - Fertilidad: pardo (pobre), ocre, verde amarillo, verde, verde hondo (muy buena).
//  - Agua de pozo: arena (seca), celeste, azul, azul hondo (a flor de tierra); violeta
//    donde el agua es salobre (la sal del mar).
// ═══════════════════════════════════════════════════════════════════════════
vec3 soil_overlay(vec3 soil, float view) {
	vec3 c;
	if (view < 1.5) {
		float f = soil.r;
		c = mix(vec3(0.54, 0.35, 0.24), vec3(0.79, 0.64, 0.29), smoothstep(0.05, 0.3, f));
		c = mix(c, vec3(0.65, 0.72, 0.29), smoothstep(0.3, 0.5, f));
		c = mix(c, vec3(0.31, 0.6, 0.23), smoothstep(0.5, 0.7, f));
		c = mix(c, vec3(0.12, 0.42, 0.16), smoothstep(0.7, 0.92, f));
	} else {
		float w = soil.g;
		c = mix(vec3(0.85, 0.8, 0.65), vec3(0.61, 0.76, 0.79), smoothstep(0.12, 0.35, w));
		c = mix(c, vec3(0.31, 0.56, 0.75), smoothstep(0.35, 0.6, w));
		c = mix(c, vec3(0.11, 0.31, 0.6), smoothstep(0.6, 0.9, w));
		c = mix(c, vec3(0.69, 0.42, 0.7), 0.7 * smoothstep(0.3, 0.4, soil.b) * smoothstep(0.2, 0.3, w));
	}
	return pow(c, vec3(2.2));
}
