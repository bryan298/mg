shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;

// ═══════════════════════════════════════════════════════════
//  ocean.gdshader — Low-poly faceted ocean v3
//  Vibrant tropical colors, clean faces, no wash-out.
// ═══════════════════════════════════════════════════════════

// ── Color Palette (vibrant tropical — reference matched) ────
uniform vec4 color_deep    : source_color = vec4(0.03, 0.10, 0.32, 1.0);
uniform vec4 color_mid     : source_color = vec4(0.05, 0.25, 0.50, 1.0);
uniform vec4 color_shallow : source_color = vec4(0.08, 0.52, 0.55, 0.95);
uniform vec4 color_shore   : source_color = vec4(0.15, 0.72, 0.68, 0.88);

// ── Waves ───────────────────────────────────────────────────
uniform float wave_amplitude  : hint_range(0.1, 5.0) = 0.8;
uniform float wave_speed      : hint_range(0.05, 2.0) = 0.4;
uniform float gerstner_steep  : hint_range(0.0, 0.5)  = 0.12;

// ── Foam ────────────────────────────────────────────────────
uniform float foam_crest_min   : hint_range(0.0, 3.0) = 2.0;
uniform float foam_shore_width : hint_range(0.0, 5.0) = 0.8;
uniform float foam_intensity   : hint_range(0.0, 1.0) = 0.45;

// ── Surface ─────────────────────────────────────────────────
uniform float fresnel_power     : hint_range(1.0, 8.0)  = 4.0;
uniform float fresnel_intensity : hint_range(0.0, 1.0)  = 0.15;
uniform float depth_max         : hint_range(1.0, 15.0) = 6.0;

// ── Dynamic lighting (set by DayNightCycle3D) ───────────────
uniform vec3  sun_direction = vec3(0.5, 0.707, 0.354);
uniform vec4  sun_color : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform float sun_energy : hint_range(0.0, 3.0) = 1.0;

// ── Island / Coast textures (set by WaterMeshBuilder) ───────
uniform sampler2D island_mask_tex    : filter_linear;
uniform sampler2D coast_gradient_tex : filter_linear;
uniform sampler2D heightmap_tex      : filter_linear;
uniform vec2 mask_world_origin;
uniform vec2 mask_world_size;

// ── Screen textures ─────────────────────────────────────────
uniform sampler2D DEPTH_TEX   : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEX  : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex   : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_pos_orig;
varying float v_wave_height;

// ═══════════════════════════════════════════════════════════
//  Gerstner wave
// ═══════════════════════════════════════════════════════════

vec3 gerstner(vec2 pos, vec2 dir, float steep, float wlen, float spd, float t) {
	float k = TAU / wlen;
	float c = sqrt(9.81 / k) * spd;
	float a = steep / k;
	vec2 d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

vec3 total_wave(vec2 pos, float t) {
	vec3 w = vec3(0.0);
	float s = gerstner_steep;
	float sp = wave_speed;
	w += gerstner(pos, vec2(1.0, 0.3),  s,        60.0, sp,       t);
	w += gerstner(pos, vec2(-0.4, 1.0), s * 0.70, 40.0, sp * 1.1, t);
	w += gerstner(pos, vec2(0.6, -0.7), s * 0.40, 28.0, sp * 0.9, t);
	return w * wave_amplitude;
}

// ═══════════════════════════════════════════════════════════
//  VERTEX
// ═══════════════════════════════════════════════════════════

void vertex() {
	world_pos_orig = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	vec2 mask_uv = (world_pos_orig.xz - mask_world_origin) / mask_world_size;
	mask_uv = clamp(mask_uv, vec2(0.001), vec2(0.999));
	float land_mask = texture(island_mask_tex, mask_uv).r;
	float terrain_h = texture(heightmap_tex, mask_uv).r;
	float coast_d   = texture(coast_gradient_tex, mask_uv).b;

	float suppress = 1.0 - smoothstep(0.02, 0.30, land_mask);
	suppress *= smoothstep(0.0, 0.15, coast_d);
	suppress *= 1.0 - smoothstep(0.0, 0.5, terrain_h);

	vec3 disp = total_wave(world_pos_orig.xz, TIME);

	float vert = clamp(disp.y * suppress, -wave_amplitude, wave_amplitude * suppress);
	float horiz = suppress * suppress;

	VERTEX.y += vert;
	VERTEX.x += disp.x * 0.3 * horiz;
	VERTEX.z += disp.z * 0.3 * horiz;
	v_wave_height = vert;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ═══════════════════════════════════════════════════════════
//  FRAGMENT
// ═══════════════════════════════════════════════════════════

void fragment() {
	// Flat normal → low-poly look
	vec3 flat_n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (flat_n.y < 0.0) flat_n = -flat_n;
	NORMAL = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);

	// Coast data
	vec2 mask_uv = (world_pos_orig.xz - mask_world_origin) / mask_world_size;
	mask_uv = clamp(mask_uv, vec2(0.001), vec2(0.999));
	float island_mask = texture(island_mask_tex, mask_uv).r;
	float coast_dist  = texture(coast_gradient_tex, mask_uv).b;

	if (island_mask > 0.32) discard;

	// Depth buffer
	float depth_raw = texture(DEPTH_TEX, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 vc = INV_PROJECTION_MATRIX * ndc;
	vc.xyz /= vc.w;
	float depth_diff_raw = -vc.z - (-VERTEX.z);
	// Descartar píxeles donde el agua está detrás del terreno (incluye pequeño margen)
	if (depth_diff_raw < 0.05) discard;
	float depth_diff = depth_diff_raw;
	float depth_factor = clamp(depth_diff / depth_max, 0.0, 1.0);

	// ── Color gradient (wide, smooth transitions) ──
	// Zona turquesa amplia: coast_dist < 0.50
	float shore_blend = smoothstep(0.0, 0.50, coast_dist);
	float ct = mix(coast_dist, max(coast_dist, depth_factor), shore_blend);
	// Suavizado hermite para transición gradual
	ct = ct * ct * (3.0 - 2.0 * ct);
	// Bandas amplias y superpuestas para mezcla suave
	vec3 col = mix(color_shore.rgb, color_shallow.rgb, smoothstep(0.0, 0.35, ct));
	col = mix(col, color_mid.rgb, smoothstep(0.15, 0.60, ct));
	col = mix(col, color_deep.rgb, smoothstep(0.45, 1.0, ct));

	// ── Underwater visibility (decoraciones visibles, teñido turquesa) ──
	vec3 screen_col = texture(SCREEN_TEX, SCREEN_UV).rgb;
	// El fondo adquiere color del agua: 50% mezcla
	vec3 tinted = mix(col, screen_col, 0.25); 
	// Ver el fondo gradualmente hasta los 25 metros
	float see_through = 1.0 - smoothstep(1.0, 25.0, depth_diff);
	col = mix(col, tinted, see_through * 0.3);

	// ── Per-face sun contrast ──
	vec3 s_dir = normalize(sun_direction);
	float sun_e = clamp(sun_energy, 0.0, 1.0);
	float sun_facing = max(dot(flat_n, s_dir), 0.0);
	col *= 0.88 + sun_facing * 0.25 * sun_e;

	// ── Shore foam (narrow, only at waterline) ──
	float shore_foam = (1.0 - smoothstep(0.0, foam_shore_width, depth_diff));
	shore_foam *= step(0.05, depth_diff); // No foam at very edge
	float ft = TIME * 0.12;
	vec2 fuv1 = world_pos_orig.xz * 0.02 + vec2(ft, ft * 0.7);
	vec2 fuv2 = world_pos_orig.xz * 0.03 + vec2(-ft * 0.5, ft * 0.9);
	float fp = texture(noise_tex, fuv1).r * 0.6 + texture(noise_tex, fuv2).r * 0.4;
	shore_foam *= smoothstep(0.35, 0.65, fp);

	// Storm crest foam (only during storms)
	float crest_foam = smoothstep(foam_crest_min * 2.5, foam_crest_min * 3.5, v_wave_height);

	float foam = max(shore_foam, crest_foam);
	col = mix(col, vec3(0.95, 0.97, 0.99), foam * foam_intensity);

	// ── Fresnel → deep ocean tint, NOT white ──
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	vec3 fresnel_col = color_mid.rgb * 1.15;
	col = mix(col, fresnel_col, fresnel);

	// ── SSS (very subtle) ──
	vec3 view_dir = normalize(cam_pos - world_pos);
	float sss = pow(max(dot(view_dir, -s_dir), 0.0), 6.0) * 0.10 * sun_e;
	sss *= smoothstep(0.0, wave_amplitude * 1.5, v_wave_height);
	col += vec3(0.04, 0.16, 0.12) * sss;

	// ── Sun specular (tight highlights) ──
	vec3 half_v = normalize(view_dir + s_dir);
	float spec = pow(max(dot(flat_n, half_v), 0.0), 48.0) * sun_e;
	spec *= smoothstep(0.4, 0.8, flat_n.y);
	col += sun_color.rgb * spec * 0.15;

	// ── Distance fog ──
	float dist = length(world_pos - cam_pos);
	float fog = smoothstep(120.0, 300.0, dist);
	vec3 fog_col = mix(color_deep.rgb, vec3(0.50, 0.68, 0.85), 0.4);
	col = mix(col, fog_col, fog * 0.45);

	// ── Output ──
	ALBEDO = col;
	float alpha = mix(color_shore.a, color_deep.a, ct);
	// Fade más agresivo en la orilla para eliminar franja azul
	alpha *= smoothstep(0.05, 0.8, max(depth_diff, 0.001));
	// Fade adicional por cercanía a tierra (island_mask)
	alpha *= 1.0 - smoothstep(0.18, 0.32, island_mask);
	ALPHA = clamp(alpha * (1.0 - fog * 0.25), 0.0, 1.0);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.05, 0.30, 1.0 - ct);
	SPECULAR = 0.5;
}
