shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// ══════════════════════════════════════════════════════════════
// Wind Streaks Shader — Estilo Valheim
// Rayas orgánicas que se generan en el mundo (no partículas),
// scrollean con el viento, y aparecen/desaparecen con ruido temporal.
// ══════════════════════════════════════════════════════════════

global uniform float global_wind_strength;
global uniform vec3  global_wind_dir;

uniform float master_alpha   : hint_range(0.0, 1.0) = 0.0;
uniform float streak_scale   : hint_range(0.01, 0.3) = 0.045;  // densidad de rayas
uniform float streak_sharp   : hint_range(4.0, 30.0) = 14.0;   // qué tan delgadas
uniform float gust_freq      : hint_range(0.05, 1.0) = 0.20;   // frecuencia de ráfagas
uniform float scroll_speed   : hint_range(0.5, 8.0)  = 2.5;    // velocidad de scroll

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ── Hash / Noise ─────────────────────────────────────────────
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i),               hash(i + vec2(1,0)), f.x),
		mix(hash(i + vec2(0,1)),   hash(i + vec2(1,1)), f.x),
		f.y
	);
}

// FBM: 2 octavas para ruido más orgánico
float fbm(vec2 p) {
	float v = 0.0;
	v += 0.60 * noise2(p);
	v += 0.40 * noise2(p * 2.1 + vec2(5.2, 1.3));
	return v;
}

void fragment() {
	float ws = max(global_wind_strength, 0.08);
	vec2  wdir = normalize(global_wind_dir.xz + vec2(0.0001));
	vec2  perp = vec2(-wdir.y, wdir.x);

	vec2 wp = v_world_pos.xz * streak_scale;

	// Coordenadas en espacio de viento
	float t        = TIME * scroll_speed;
	float along    = dot(wp, wdir) - ws * t;   // Scrollea con el viento
	float across   = dot(wp, perp);             // Perpendicular = "carril"

	// ── CARRIL (lane) ─────────────────────────────────────────
	// Discretizamos el eje perpendicular en carriles.
	// Solo algunos carriles están activos (disperso, no saturado).
	float lane     = floor(across * 4.0);
	float lane_f   = fract(across * 4.0);       // 0..1 dentro del carril

	float lr       = hash(vec2(lane,  3.71));   // random por carril
	float lr2      = hash(vec2(lane, 19.43));

	// Activación del carril: ruido lento (aparece/desaparece con el tiempo)
	float act_A    = noise2(vec2(lane * 0.28,  TIME * gust_freq       + lr  * 17.0));
	float act_B    = noise2(vec2(lane * 0.55,  TIME * gust_freq * 0.4 + lr2 * 9.0));
	float active   = smoothstep(0.38, 0.55, act_A * act_B);  // solo ~25% activos a la vez

	if (active < 0.01) {
		discard;
	}

	// ── FORMA DE LA LÍNEA ─────────────────────────────────────
	// Gradiente suave: el centro del carril es brillante, los bordes se desvanecen
	float edge     = abs(lane_f - 0.5) * 2.0;        // 0=centro, 1=borde
	float line     = pow(max(0.0, 1.0 - edge), streak_sharp);

	// ── LONGITUD DE CADA RAYA ─────────────────────────────────
	// Cada carril tiene rayas de longitud finita separadas por espacios.
	float period   = 0.8 + lr  * 1.2;   // período entre rayas
	float seg_len  = 0.2 + lr2 * 0.45;  // longitud de raya (fracción del período)
	float along_l  = fract((along + lr * 5.0) / period);
	float len_mask = smoothstep(0.0, 0.07, along_l)
	               * (1.0 - smoothstep(seg_len - 0.07, seg_len, along_l));

	// ── VARIACIÓN ORGÁNICA (curvatura) ────────────────────────
	// Pequeña ondulación en el carril para que no sean perfectamente rectas
	float wobble   = fbm(vec2(across * 0.4, along * 0.6 + lr * 3.0)) - 0.5;
	line          *= 1.0 - smoothstep(0.0, 0.4, abs(wobble) * 1.5);

	// ── ALPHA FINAL ───────────────────────────────────────────
	float alpha    = line * len_mask * active * master_alpha;

	// Color: blanco puro con leve tinte celeste en los extremos de la raya
	vec3 col       = mix(vec3(0.85, 0.90, 1.0), vec3(1.0, 1.0, 1.0), len_mask);

	ALBEDO = col;
	ALPHA  = clamp(alpha * 0.6, 0.0, 1.0);  // blend_add: mantener sutil
}
