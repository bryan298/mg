// ═══════════════════════════════════════════════════════════════════════════
//  Las estaciones en el suelo y el pasto (las comparten terrain y grass: un pasto de otro
//  color que el suelo donde nace se notaba). Los valores los pone Atmosphere por globales:
//    global_season = (fresh, dry, autumn, winter) de Seasons.look, cada uno 0 … 1
//    global_snow   = la nieve en el suelo (se junta al nevar y se derrite: WeatherPlanner)
//  Cada color se arma como "tinte × brillo propio": el pasto claro sigue más claro que el
//  oscuro, y las facetas no se pierden. Los cambios no llegan parejos a toda la isla:
//  avanzan en manchones (`n`, ruido grande), así el paso de una estación se ve llegar.
// ═══════════════════════════════════════════════════════════════════════════
global uniform vec4 global_season;
global uniform float global_snow;
global uniform float global_night;   // 0 de día … 1 de noche (Atmosphere.night_amount)
global uniform float global_frost;   // la helada de la mañana (WeatherPlanner.frost_at)
global uniform float global_drought; // la sequía (verano sin lluvia: WeatherPlanner.drought_at)

const vec3 FROST = vec3(0.70, 0.78, 0.84);   // escarcha: blanco azulado, más gris que la nieve

// Los tintes (color lineal ÷ su brillo): verde fresco #82A561 (era #7FBF6A, un lima que hacía todo
// "muy para niños": el usuario, 12-dic), trigo #C9B458, paja ocre de otoño #B8925A y el pasto
// dormido del invierno
const vec3 TINT_FRESH = vec3(0.74, 1.24, 0.40);
const vec3 TINT_WHEAT = vec3(1.28, 1.0, 0.22);
const vec3 TINT_STRAW = vec3(1.48, 0.88, 0.31);
const vec3 TINT_DORMANT = vec3(1.16, 1.05, 0.78);
const vec3 LITTER = vec3(0.25, 0.10, 0.025);   // hojarasca del otoño en el bosque (#8A5A2B)

// Cuánto le llegó la estación a un lugar: primero a unos manchones y después al resto, y
// nunca entera en todos lados (lo seco y la paja quedan en manchas: con el campo parejo
// el otoño parecía un desierto)
float season_patch(float amount, float n) {
	float arrive = clamp(amount * 1.6 - n * 0.6, 0.0, 1.0);
	return arrive * mix(0.15, 1.0, smoothstep(0.4, 0.62, n));
}

// col: color lineal del pasto o del suelo; n: ruido grande 0 … 1 donde está; forest:
// cuánto es suelo de bosque (el terreno lo trae en el alfa)
vec3 season_grass(vec3 col, float n, float forest) {
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	float grassy = smoothstep(0.006, 0.028, col.g - max(col.r, col.b));
	float fresh = global_season.x * mix(0.7, 1.0, n);
	// La sequía agosta el pasto también fuera de los manchones secos de siempre
	float dry = max(season_patch(global_season.y, n), global_drought * mix(0.55, 1.0, n));
	float autumn = season_patch(global_season.z, n);
	float winter = global_season.w;
	col = mix(col, lum * TINT_FRESH * 1.08, fresh * 0.32 * grassy);
	col = mix(col, lum * TINT_WHEAT * 1.08, dry * 0.42 * grassy * (1.0 - forest));
	col = mix(col, lum * TINT_STRAW * 1.05, autumn * 0.32 * grassy * (1.0 - forest));
	// La sequía, encima: el pasto agostado, entre paja y ocre (también bajo los árboles, menos)
	col = mix(col, lum * TINT_STRAW * 1.1, global_drought * mix(0.3, 0.55, n) * grassy * (1.0 - forest * 0.6));
	col = mix(col, LITTER * (0.7 + 6.0 * lum), global_season.z * 0.7 * forest);
	float l2 = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, l2 * TINT_DORMANT, winter * 0.6);
	return col;
}

// Dónde queda nieve (0 … 1): manchones que aparecen y crecen mientras más nieve hay
// (pareja dejaba todo blanco y al usuario no le gustó). Dos tamaños de ruido: con uno
// solo grande quedaban media isla blanca y media pelada, partidas por una raya. Con
// poca nieve hay pocos manchones, no manchones transparentes; un poco más en lo alto.
float snow_cover(vec3 p, float amount, sampler2D nt) {
	float n = texture(nt, p.xz / 90.0 + vec2(0.5, 0.2)).r * 0.65
		+ texture(nt, p.xz / 330.0 + vec2(0.13, 0.77)).r * 0.35 + p.y * 0.005;
	float thr = 1.05 - amount * 0.48;
	return smoothstep(thr, thr + 0.02, n);
}

// La nieve fina que blanquea de a poco todo lo que mira al cielo mientras nieva (antes de
// que se junte en manchones: si no, durante la nevada aparecían triángulos blancos sueltos
// sobre el pasto verde). Cada cara con su poco (`r` 0 … 1, su azar).
float snow_dust(float amount, float r) {
	return smoothstep(0.0, 0.6, amount) * (0.2 + 0.1 * r);
}

// La nieve, un poco más apagada de noche: con la luna era lo más brillante de la imagen,
// celeste eléctrico (la noche azul de NightGrade la levanta)
vec3 snow_shade(vec3 c) {
	return c * mix(1.0, 0.7, global_night);
}
