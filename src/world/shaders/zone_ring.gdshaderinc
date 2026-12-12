// ═══════════════════════════════════════════════════════════════════════════
//  El área de trabajo de un edificio (12-dic; antes una malla que se rehacía midiendo el suelo en miles de puntos: 20 ms
//  cada vez que se movía, y la zona quedaba casi 3 m atrás del mouse). Ahora la pinta el suelo mismo: el terreno, el
//  agua, el lago, el pasto y el piso de los campos leen hasta cuatro círculos de los globales `global_zoneN` (ZoneRing:
//  x, z, radio, estado; estado 0 no se ve, > 0 bien, < 0 se pasa de lejos) y se tiñen. Moverla es cambiar cuatro
//  números: no cuesta nada, va pegada al relieve y la línea tiene siempre el mismo ancho. Números PROPUESTOS.
// ═══════════════════════════════════════════════════════════════════════════
global uniform vec4 global_zone0;
global uniform vec4 global_zone1;
global uniform vec4 global_zone2;
global uniform vec4 global_zone3;

// Lineales (como piensa el shader): en sRGB, dorado 1.0, 0.80, 0.40 y rojo 0.96, 0.33, 0.24
const vec3 ZONE_OK = vec3(1.0, 0.604, 0.133);   // dorado
const vec3 ZONE_BAD = vec3(0.913, 0.089, 0.047);   // rojo: se pasa de lejos

// Una línea de `w` m de ancho centrada en `at` (con el borde suave de un píxel)
float zone_band(float d, float at, float w, float aa) {
	return 1.0 - smoothstep(w * 0.5 - aa, w * 0.5 + aa, abs(d - at));
}

// Un círculo: color (rgb) y cuánto tapa (a) en el punto `p` del suelo. El diseño "sutil" (lo eligió el usuario, 12-dic,
// entre tres): sin relleno, dos hilos finos, un halo suave por fuera y un brillo que recorre el borde.
vec4 zone_one(vec4 z, vec2 p) {
	if (z.w == 0.0) return vec4(0.0);
	vec2 rel = p - z.xy;
	float d = length(rel);
	float r = z.z;
	if (d > r + 2.5) return vec4(0.0);
	float aa = max(fwidth(d), 0.01);
	float pulse = z.w > 0.0 ? 1.0 : 0.75 + 0.25 * sin(TIME * 6.0);   // lejos: late
	float ang = atan(rel.y, rel.x);
	float l1 = zone_band(d, r - 0.08, 0.14, aa);                        // el hilo del borde
	float l2 = zone_band(d, r - 0.5, 0.08, aa);                         // el de adentro, más tenue
	float halo = smoothstep(r + 1.8, r, d) * step(r, d) * 0.22;         // el halo de afuera
	float sweep = pow(0.5 + 0.5 * cos(ang - TIME * 0.8), 12.0);        // el brillo que da la vuelta
	float a = max(max(l1 * (0.8 + 0.2 * sweep), l2 * 0.55), halo * (0.6 + 0.4 * sweep));
	return vec4(z.w > 0.0 ? ZONE_OK : ZONE_BAD, clamp(a * pulse * abs(z.w), 0.0, 1.0));
}

// Los cuatro círculos juntos (el granero muestra dos; su ficha abierta con el fantasma de otro, cuatro)
vec4 zone_rings(vec2 p) {
	vec4 o = zone_one(global_zone0, p);
	vec4 b = zone_one(global_zone1, p);
	o = b.a > o.a ? b : o;
	b = zone_one(global_zone2, p);
	o = b.a > o.a ? b : o;
	b = zone_one(global_zone3, p);
	return b.a > o.a ? b : o;
}
