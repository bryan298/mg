shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;

// ═══════════════════════════════════════════════════════════
//  TROPICAL ISLAND WATER SHADER  v4.0
//  - Foam delgado y orgánico como en la referencia
//  - Orilla semi-transparente que se opaca al alejarse
//  - Animación suave y lenta del foam
// ═══════════════════════════════════════════════════════════

// ── COLORES ─────────────────────────────────────────────────
uniform vec4 color_deep    : source_color = vec4(0.05, 0.20, 0.42, 1.00);
uniform vec4 color_mid     : source_color = vec4(0.05, 0.42, 0.65, 0.97);
uniform vec4 color_shallow : source_color = vec4(0.02, 0.72, 0.82, 0.93);
uniform vec4 color_shore   : source_color = vec4(0.16, 0.76, 0.80, 0.88);

// ── ONDAS ────────────────────────────────────────────────────
uniform float wave_amplitude : hint_range(0.1, 5.0)  = 0.55;
uniform float wave_speed     : hint_range(0.05, 2.0) = 0.45;
uniform float gerstner_steep : hint_range(0.0, 0.5)  = 0.08;

// ── FOAM ─────────────────────────────────────────────────────
// foam_threshold: distancia del fondo donde aparece el foam (unidades de mundo)
// Valor bajo = foam muy pegado a la orilla (más delgado)
uniform float foam_threshold    : hint_range(0.0, 5.0)  = 0.45;
// foam_edge_width: qué tan delgada es la línea (menor = más fina)
uniform float foam_edge_width   : hint_range(0.01, 1.0) = 0.12;
// foam_speed: velocidad de la animación del foam (más lento = más natural)
uniform float foam_speed        : hint_range(0.01, 1.0) = 0.06;
// foam_scale: escala del patrón de foam (mayor = detalles más finos)
uniform float foam_scale        : hint_range(0.01, 0.2) = 0.035;
uniform float foam_intensity    : hint_range(0.0, 1.0)  = 0.88;

// ── TRANSPARENCIA COSTERA ───────────────────────────────────
// El agua en la orilla es casi transparente y se opaca al alejarse
// shore_transparent_dist: hasta qué depth_diff el agua es más transparente
uniform float shore_transparent_dist : hint_range(0.1, 5.0) = 1.80;
// shore_min_alpha: opacidad mínima en la orilla más inmediata
uniform float shore_min_alpha        : hint_range(0.0, 0.8) = 0.22;

// ── PROFUNDIDAD ──────────────────────────────────────────────
uniform float depth_max       : hint_range(1.0, 30.0) = 14.0;
uniform float depth_blend_exp : hint_range(0.3, 3.0)  = 1.35;

// ── SUPERFICIE ───────────────────────────────────────────────
uniform float fresnel_power     : hint_range(1.0, 8.0) = 4.0;
uniform float fresnel_intensity : hint_range(0.0, 1.0) = 0.18;

// ── SOL ──────────────────────────────────────────────────────
uniform vec3  sun_direction = vec3(0.45, 0.75, 0.35);
uniform vec4  sun_color     : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform float sun_energy    : hint_range(0.0, 3.0) = 1.8;
uniform vec4  horizon_color  : source_color = vec4(0.55, 0.78, 0.95, 1.0);

// ── TEXTURAS ─────────────────────────────────────────────────
uniform sampler2D DEPTH_TEXTURE      : hint_depth_texture, filter_linear;
uniform sampler2D noise_tex          : filter_linear, repeat_enable;
uniform sampler2D island_mask_tex    : filter_linear;
uniform sampler2D coast_gradient_tex : filter_linear;
uniform sampler2D heightmap_tex      : filter_linear;
uniform sampler2D lake_mask_tex       : filter_linear;

// ── ISLA ─────────────────────────────────────────────────────
uniform vec2 mask_world_origin = vec2(0.0, 0.0);
uniform vec2 mask_world_size   = vec2(1400.0, 1400.0);

// ── DEBUG ────────────────────────────────────────────────────
uniform float debug_depth : hint_range(0.0, 1.0) = 0.0;

// ── VARYINGS ─────────────────────────────────────────────────
varying vec3  world_pos;
varying vec3  world_pos_orig;
varying vec3  view_pos;
varying float v_wave_height;

// ═══════════════════════════════════════════════════════════
//  GERSTNER
// ═══════════════════════════════════════════════════════════
vec3 gerstner(vec2 pos, vec2 dir, float steep, float wlen, float spd, float t) {
	float k = TAU / wlen;
	float c = sqrt(9.81 / k) * spd;
	float a = steep / k;
	vec2  d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

vec3 total_wave(vec2 pos, float t) {
	vec3  w  = vec3(0.0);
	float s  = gerstner_steep;
	float sp = wave_speed;
	w += gerstner(pos, vec2( 1.0,  0.3),  s,        62.0, sp,       t);
	w += gerstner(pos, vec2(-0.4,  1.0),  s * 0.70, 42.0, sp * 1.1, t);
	w += gerstner(pos, vec2( 0.6, -0.7),  s * 0.40, 28.0, sp * 0.9, t);
	w += gerstner(pos, vec2( 0.2,  0.9),  s * 0.25, 18.0, sp * 1.3, t);
	return w * wave_amplitude;
}

// ═══════════════════════════════════════════════════════════
//  VERTEX
// ═══════════════════════════════════════════════════════════
void vertex() {
	world_pos_orig = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	vec2 mask_uv = (world_pos_orig.xz - mask_world_origin) / mask_world_size;
	mask_uv = clamp(mask_uv, vec2(0.001), vec2(0.999));

	float land_mask = texture(island_mask_tex,    mask_uv).r;
	float terrain_h = texture(heightmap_tex,      mask_uv).r;
	float coast_d   = texture(coast_gradient_tex, mask_uv).b;

	float suppress  = 1.0 - smoothstep(0.02, 0.30, land_mask);
	suppress *= smoothstep(0.0, 0.12, coast_d);
	suppress *= 1.0 - smoothstep(0.0, 0.4, terrain_h);

	// Suprimir ondas del océano sobre lagos (el lago tiene su propio shader)
	float lake_m_v = texture(lake_mask_tex, mask_uv).r;
	suppress *= 1.0 - smoothstep(0.2, 0.6, lake_m_v);

	vec3  disp  = total_wave(world_pos_orig.xz, TIME);
	float vert  = clamp(disp.y * suppress, -wave_amplitude, wave_amplitude * suppress);
	float horiz = suppress * suppress;

	VERTEX.y += vert;
	VERTEX.x += disp.x * 0.28 * horiz;
	VERTEX.z += disp.z * 0.28 * horiz;

	v_wave_height = vert;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_pos  = (VIEW_MATRIX  * vec4(world_pos, 1.0)).xyz;
}

// ═══════════════════════════════════════════════════════════
//  FRAGMENT
// ═══════════════════════════════════════════════════════════
void fragment() {
	// ── NORMAL FLAT ─────────────────────────────────────────
	vec3 flat_n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (flat_n.y < 0.0) flat_n = -flat_n;
	NORMAL = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);

	// ── PROFUNDIDAD (view space correcto) ───────────────────
	float depth_raw  = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec4  ndc_floor  = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4  view_floor = INV_PROJECTION_MATRIX * ndc_floor;
	view_floor.xyz  /= view_floor.w;
	float floor_z    = -view_floor.z;
	float water_z    = -view_pos.z;
	float depth_diff = max(floor_z - water_z, 0.0);

	float depth_t = pow(clamp(depth_diff / depth_max, 0.0, 1.0), 1.0 / depth_blend_exp);

	// ── DEBUG vs RENDER NORMAL ──────────────────────────────
	if (debug_depth > 0.5) {
		ALBEDO    = vec3(depth_t);
		ALPHA     = 1.0;
		METALLIC  = 0.0;
		ROUGHNESS = 0.5;
		SPECULAR  = 0.0;
	} else {
		// ── COLOR POR PROFUNDIDAD ───────────────────────────────
		float t01 = smoothstep(0.00, 0.20, depth_t);
		float t12 = smoothstep(0.16, 0.46, depth_t);
		float t23 = smoothstep(0.38, 0.75, depth_t);

		vec3 col = color_shore.rgb;
		col = mix(col, color_shallow.rgb, t01);
		col = mix(col, color_mid.rgb,     t12);
		col = mix(col, color_deep.rgb,    t23);

		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(gray), col, 1.28);

		// ── TRANSPARENCIA COSTERA ───────────────────────────────
		// En la orilla más inmediata: casi transparente (se ve la arena)
		// Al alejarse: va ganando opacidad con el color del agua
		float base_alpha = mix(color_shore.a, color_deep.a, depth_t);

		// Factor de transparencia en orilla: 0 = orilla, 1 = ya no es orilla
		float shore_t = smoothstep(0.0, 1.0, clamp(depth_diff / shore_transparent_dist, 0.0, 1.0));
		// En la orilla más inmediata baja la alpha a shore_min_alpha
		base_alpha = mix(shore_min_alpha, base_alpha, shore_t);

		// ── FOAM DELGADO Y ORGÁNICO ─────────────────────────────
		float ft = TIME * foam_speed;

		// Capa 1: movimiento diagonal lento
		vec2 fuv1 = world_pos_orig.xz * foam_scale +
		            vec2(ft * 0.80, ft * 0.55);
		// Capa 2: movimiento opuesto, escala ligeramente diferente
		vec2 fuv2 = world_pos_orig.xz * foam_scale * 1.45 +
		            vec2(-ft * 0.60, ft * 0.75);
		// Capa 3: detalle muy fino, casi estático
		vec2 fuv3 = world_pos_orig.xz * foam_scale * 0.45 +
		            vec2(ft * 0.20, -ft * 0.30);

		float n1 = texture(noise_tex, fuv1).r;
		float n2 = texture(noise_tex, fuv2).r;
		float n3 = texture(noise_tex, fuv3).r;

		// Combinar: n3 da la forma general, n1/n2 el detalle fino
		float noise_combined = n3 * 0.50 + n1 * 0.30 + n2 * 0.20;

		// Máscara de profundidad para el foam:
		// Solo aparece en la zona MUY somera (orilla)
		float foam_depth_mask = 1.0 - smoothstep(
			foam_threshold - foam_edge_width,
			foam_threshold + foam_edge_width * 0.5,
			depth_diff
		);

		// Cortar el foam con el ruido → línea irregular natural
		float foam_noise_cut = smoothstep(0.38, 0.72, noise_combined);

		// Foam final = máscara de profundidad × patrón de ruido
		float foam_raw = foam_depth_mask * foam_noise_cut;

		// Desvanecimiento en el borde exterior (justo donde toca la arena)
		float foam_outer_fade = smoothstep(0.0, foam_edge_width * 1.5, depth_diff);
		foam_raw *= foam_outer_fade;

		// Foam de crestas (muy sutil, solo en olas grandes)
		float crest_foam = smoothstep(
			wave_amplitude * 1.6,
			wave_amplitude * 2.4,
			abs(v_wave_height)
		) * 0.40;

		float foam_final = clamp(max(foam_raw, crest_foam), 0.0, 1.0);

		// El foam también tiene su propia transparencia
		float foam_alpha_boost = foam_final * 0.45;
		base_alpha = clamp(base_alpha + foam_alpha_boost, 0.0, 1.0);

		col = mix(col, vec3(0.97, 0.99, 1.0), foam_final * foam_intensity);

		// ── ILUMINACIÓN ─────────────────────────────────────────
		vec3  s_dir = normalize(sun_direction);
		float sun_e = clamp(sun_energy, 0.0, 1.5);
		col *= 0.80 + max(dot(flat_n, s_dir), 0.0) * 0.42 * sun_e;

		vec3  cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3  view_d  = normalize(cam_pos - world_pos);
		vec3  half_v  = normalize(view_d + s_dir);
		float spec    = pow(max(dot(flat_n, half_v), 0.0), 52.0) * sun_e;
		spec *= smoothstep(0.35, 0.75, flat_n.y);
		col  += sun_color.rgb * spec * 0.35;

		// ── FRESNEL ──────────────────────────────────────────────
		float ndv     = max(dot(NORMAL, normalize(cam_pos - world_pos)), 0.0);
		float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
		col = mix(col, color_mid.rgb * 1.12, fresnel);

		// ── FOG (horizon blend — oculta bordes del plano) ────────
		float dist     = length(world_pos - cam_pos);
		float fog_near = smoothstep(200.0, 600.0, dist);
		float fog_far  = smoothstep(600.0, 900.0, dist);
		vec3  fog_col  = mix(color_deep.rgb, horizon_color.rgb, fog_near * 0.65);
		col = mix(col, fog_col, fog_near);

		// ── SUPRESIÓN EN LAGOS ────────────────────────────────────
		vec2 lake_uv = (world_pos_orig.xz - mask_world_origin) / mask_world_size;
		lake_uv = clamp(lake_uv, vec2(0.001), vec2(0.999));
		float lake_m_f = texture(lake_mask_tex, lake_uv).r;
		float lake_suppress = 1.0 - smoothstep(0.2, 0.6, lake_m_f);

		// ── OUTPUT ───────────────────────────────────────────────
		ALBEDO    = col;
		ALPHA     = clamp(base_alpha * (1.0 - fog_far) * lake_suppress, 0.0, 1.0);
		METALLIC  = 0.0;
		ROUGHNESS = mix(0.08, 0.42, depth_t);
		SPECULAR  = 0.55;
	}
}
