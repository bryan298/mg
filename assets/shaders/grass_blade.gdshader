shader_type spatial;
render_mode cull_disabled;

// ═══════════════════════════════════════════════════════════
//  grass_blade.gdshader — Césped estilizado tipo TABS
//  Opaco, colores que coinciden con el terreno, viento suave.
//  Diseñado para verse bien con cámara RTS top-down.
// ═══════════════════════════════════════════════════════════

// ── Colores (coinciden con BIOME_GRASS del terreno) ──────────
uniform vec4 color_root  : source_color = vec4(0.40, 0.52, 0.24, 1.0);  // Base = terreno iluminado
uniform vec4 color_mid   : source_color = vec4(0.46, 0.58, 0.28, 1.0);  // Medio = verde lime
uniform vec4 color_tip   : source_color = vec4(0.53, 0.64, 0.33, 1.0);  // Punta = lima brillante

// ── Viento (controlado globalmente por WeatherSystem) ───────────
global uniform float global_wind_strength;
global uniform vec3  global_wind_dir;
// Override local para ajuste fino desde el Inspector
uniform float wind_speed     : hint_range(0.1, 4.0) = 1.2;


varying float v_height;      // 0=base, 1=punta
varying float v_variation;   // variación por instancia
varying vec3  v_world_pos;
varying vec3  v_up_viewspace; // world-up transformado a view space

// ── Ruido simple ─────────────────────────────────────────────
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_height = UV.y;
	v_variation = hash(floor(v_world_pos.xz * 0.7));
	// Transformar "arriba en el mundo" a view space para iluminación consistente
	v_up_viewspace = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);

	// ═══ VIENTO (global) ═══
	float wind_influence = v_height * v_height;
	float t = TIME * wind_speed;
	vec2 wdir = normalize(global_wind_dir.xz + vec2(0.0001)); // xz del vector 3D

	// Onda principal
	float wave = sin(dot(v_world_pos.xz * 0.08, wdir) * 6.28 + t);
	// Turbulencia
	float turb = noise(v_world_pos.xz * 0.12 + vec2(t * 0.2));

	float wind = (wave * 0.6 + turb * 0.4) * global_wind_strength * wind_influence;

	VERTEX.x += wind * wdir.x;
	VERTEX.z += wind * wdir.y;
}

void fragment() {
	// Gradiente tricolor: root → mid → tip
	vec3 col;
	if (v_height < 0.5) {
		col = mix(color_root.rgb, color_mid.rgb, v_height * 2.0);
	} else {
		col = mix(color_mid.rgb, color_tip.rgb, (v_height - 0.5) * 2.0);
	}

	// Variación por instancia (+/- brillo)
	col *= 0.9 + v_variation * 0.2;

	// Variación espacial (parches sutiles)
	float patch = noise(v_world_pos.xz * 0.04);
	col = mix(col, col * 1.1, patch * 0.15);

	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	NORMAL = v_up_viewspace;  // World-up en view space = iluminación consistente al girar cámara
}
