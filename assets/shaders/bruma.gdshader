shader_type fog;
// La Bruma (Salmar, pilar 2): niebla volumétrica que cubre el archipiélago y que
// los faros encendidos despejan en su radio. Ruido procedural animado con el
// viento; más densa cerca del agua y de noche (night_factor lo pone LighthouseSystem).

uniform vec4 albedo : source_color = vec4(0.72, 0.77, 0.76, 1.0);
// 0,014 por metro: a la distancia de la cámara (~80 m) vela el paisaje sin taparlo.
// Con 0,045 absorbía el 97 % de la luz y de noche dejaba la pantalla en negro.
uniform float base_density = 0.014;
uniform float night_factor = 1.0;        // 0.4 de día, 1.0 de noche
// De noche la bruma brilla apenas, gris azulada (luna en la niebla): sin esto se leía
// como un apagón y no como niebla.
uniform vec3 night_glow_color : source_color = vec3(0.30, 0.36, 0.46);
uniform float night_glow = 0.0;          // 0 de día, 1 de noche (LighthouseSystem)
uniform float sea_level = 0.0;
uniform float height_falloff = 0.12;     // cuanto más alto, menos bruma
uniform vec2 wind = vec2(0.6, 0.25);
uniform int faro_count = 0;
uniform vec4 faros[8];                    // xyz = posición, w = radio despejado

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
	               mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
	               mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fog() {
	vec3 p = WORLD_POSITION;
	vec3 q = p * 0.018 + vec3(wind.x, 0.0, wind.y) * TIME * 0.02;
	float n = noise(q) * 0.6 + noise(q * 2.3) * 0.3 + noise(q * 5.1) * 0.1;
	float h = max(p.y - sea_level, 0.0);
	float d = base_density * night_factor * smoothstep(0.25, 0.75, n) * exp(-h * height_falloff);

	for (int i = 0; i < 8; i++) {
		if (i >= faro_count) break;
		float r = faros[i].w;
		float dist = distance(p.xz, faros[i].xz);
		d *= smoothstep(r * 0.65, r, dist);
	}
	DENSITY = d;
	ALBEDO = albedo.rgb;
	EMISSION = night_glow_color * night_glow * 0.35 * smoothstep(0.0, 0.004, d);
}
