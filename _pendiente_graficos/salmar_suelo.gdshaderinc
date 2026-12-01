// ═══════════════════════════════════════════════════════════════════════════
//  Salmar · suelo compartido (terreno y pasto denso)
// ═══════════════════════════════════════════════════════════════════════════
//  El terreno y las hojas del pasto (pasto_denso.gdshader) usan EXACTAMENTE la
//  misma función de color: así la hoja tiene el color del suelo que tapa y, más
//  allá del radio del pasto, el terreno solo ya se ve como esa pradera.
//
//  La paleta sale de praderas templadas reales (y de cómo las pinta Manor Lords):
//  verdes apagados, oliva, manchones de paja seca y hondonadas más oscuras y
//  húmedas. Nada de verde lima saturado.
// ═══════════════════════════════════════════════════════════════════════════

const vec3 SUELO_LUSH  = vec3(0.255, 0.420, 0.120);
const vec3 SUELO_OLIVE = vec3(0.360, 0.445, 0.170);
const vec3 SUELO_DRY   = vec3(0.640, 0.585, 0.350);
const vec3 SUELO_DARK  = vec3(0.175, 0.270, 0.095);
const vec3 SUELO_SOIL  = vec3(0.330, 0.255, 0.170);
const vec3 SUELO_SOIL_DARK = vec3(0.205, 0.160, 0.110);

float s_hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float s_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = s_hash2(i);
	float b = s_hash2(i + vec2(1.0, 0.0));
	float c = s_hash2(i + vec2(0.0, 1.0));
	float d = s_hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float s_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * s_vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

// Manchones grandes (40–150 m): 0 = verde húmedo, 1 = pradera seca.
float suelo_macro(vec2 xz) {
	float m = s_fbm(xz * 0.0085 + vec2(3.7, 1.1));
	return clamp((m - 0.5) * 2.2 + 0.5, 0.0, 1.0);
}

// Matas y claros (3–15 m): dónde el pasto es alto y tupido y dónde ralo.
float suelo_matas(vec2 xz) {
	return s_fbm(xz * 0.11 + vec2(31.0, 7.0));
}

// Color de la pradera en este punto. sequia: 0 primavera húmeda … 1 fin del verano.
// (No se llama "dryness": choca con el uniform de ese nombre en los shaders que incluyen esto.)
vec3 suelo_pasto(vec2 xz, float sequia) {
	float macro = suelo_macro(xz);
	float matas = suelo_matas(xz);
	float fino = s_vnoise(xz * 0.9);
	// Primero verde → oliva según los manchones; la sequía de la estación empuja a paja.
	vec3 c = mix(SUELO_LUSH, SUELO_OLIVE, smoothstep(0.30, 0.85, macro) * 0.8);
	// Paja seca: solo en los manchones más secos, y casi nada fuera del verano
	float seco = smoothstep(0.70, 1.0, macro + sequia * 0.30) * (0.10 + sequia * 0.80);
	c = mix(c, SUELO_DRY, clamp(seco, 0.0, 0.80));
	// Hondonadas húmedas y matas más oscuras
	c = mix(c, SUELO_DARK, smoothstep(0.55, 0.85, matas) * 0.55);
	// Grano fino
	c *= 0.90 + fino * 0.18;
	return c;
}

// ── Versiones baratas (2 octavas) para el vértice del pasto: se calculan miles de
// veces por cuadro; la diferencia con las de 4 octavas no se ve en una hoja.
float s_fbm2(vec2 p) {
	return s_vnoise(p) * 0.6667 + s_vnoise(p * 2.03 + vec2(17.1, 9.2)) * 0.3333;
}
float suelo_matas_rapido(vec2 xz) { return s_fbm2(xz * 0.11 + vec2(31.0, 7.0)); }
vec3 suelo_pasto_rapido(vec2 xz, float sequia) {
	float macro = clamp((s_fbm2(xz * 0.0085 + vec2(3.7, 1.1)) - 0.5) * 2.2 + 0.5, 0.0, 1.0);
	float matas = suelo_matas_rapido(xz);
	vec3 c = mix(SUELO_LUSH, SUELO_OLIVE, smoothstep(0.30, 0.85, macro) * 0.8);
	float seco = smoothstep(0.70, 1.0, macro + sequia * 0.30) * (0.10 + sequia * 0.80);
	c = mix(c, SUELO_DRY, clamp(seco, 0.0, 0.80));
	c = mix(c, SUELO_DARK, smoothstep(0.55, 0.85, matas) * 0.55);
	return c;
}
float suelo_claros_rapido(vec2 xz) {
	float n = s_fbm2(xz * 0.21 + vec2(5.3, 77.0));
	return smoothstep(0.66, 0.80, n) * (1.0 - smoothstep(0.45, 0.65, suelo_matas_rapido(xz)));
}

// Dónde asoma la tierra entre el pasto (claros pequeños, huellas): 0 … 1
float suelo_claros(vec2 xz) {
	float n = s_fbm(xz * 0.21 + vec2(5.3, 77.0));
	float m = suelo_matas(xz);
	return smoothstep(0.66, 0.80, n) * (1.0 - smoothstep(0.45, 0.65, m));
}
