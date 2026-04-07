shader_type spatial;
render_mode cull_disabled, depth_draw_always, shadows_disabled;

// ═══════════════════════════════════════════════════════════
//  ocean.gdshader — Low-poly faceted ocean
//  Large Gerstner waves, flat shading via dFdx/dFdy,
//  depth-based coloring, angular foam on crests.
// ═══════════════════════════════════════════════════════════

// ── Color Palette ───────────────────────────────────────────
uniform vec4 color_deep    : source_color = vec4(0.03, 0.10, 0.22, 1.0);
uniform vec4 color_mid     : source_color = vec4(0.06, 0.22, 0.36, 0.97);
uniform vec4 color_shallow : source_color = vec4(0.20, 0.55, 0.53, 0.90);
uniform vec4 color_shore   : source_color = vec4(0.48, 0.82, 0.78, 0.70);

// ── Waves ───────────────────────────────────────────────────
uniform float wave_amplitude  : hint_range(0.1, 5.0) = 1.8;
uniform float wave_speed      : hint_range(0.05, 2.0) = 0.5;
uniform float gerstner_steep  : hint_range(0.0, 0.5)  = 0.25;

// ── Foam ────────────────────────────────────────────────────
uniform float foam_crest_min   : hint_range(0.0, 3.0) = 0.7;
uniform float foam_shore_width : hint_range(0.0, 5.0) = 1.5;
uniform float foam_intensity   : hint_range(0.0, 1.0) = 0.88;

// ── Surface ─────────────────────────────────────────────────
uniform float face_variation    : hint_range(0.0, 0.3)  = 0.10;
uniform float fresnel_power     : hint_range(1.0, 8.0)  = 3.5;
uniform float fresnel_intensity : hint_range(0.0, 1.0)  = 0.30;
uniform float depth_max         : hint_range(1.0, 15.0) = 5.0;

// ── Island / Coast textures (set by WaterMeshBuilder) ───────
uniform sampler2D island_mask_tex    : filter_linear;
uniform sampler2D coast_gradient_tex : filter_linear;
uniform vec2 mask_world_origin;
uniform vec2 mask_world_size;

// ── Screen textures ─────────────────────────────────────────
uniform sampler2D DEPTH_TEX  : hint_depth_texture, filter_linear_mipmap;

varying vec3 world_pos;
varying vec3 world_pos_orig;
varying float v_wave_height;

// ═══════════════════════════════════════════════════════════
//  Noise helpers
// ═══════════════════════════════════════════════════════════

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm3(vec2 p) {
	float v = 0.0, a = 0.5;
	mat2 rot = mat2(vec2(0.866, -0.5), vec2(0.5, 0.866));
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = rot * p * 2.1;
		a *= 0.5;
	}
	return v;
}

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
	// Large primary swell
	w += gerstner(pos, vec2(1.0, 0.5),  s,        55.0, sp,        t);
	// Secondary cross-wave
	w += gerstner(pos, vec2(-0.3, 1.0), s * 0.80, 38.0, sp * 1.15, t);
	// Tertiary detail
	w += gerstner(pos, vec2(0.6, -0.8), s * 0.55, 22.0, sp * 0.85, t);
	// Small choppy
	w += gerstner(pos, vec2(-0.7, 0.4), s * 0.30, 13.0, sp * 1.40, t);
	// FBM organic break
	w.y += (fbm3(pos * 0.025 + vec2(t * 0.03, t * 0.02)) - 0.5) * 0.3;
	return w * wave_amplitude;
}

// ═══════════════════════════════════════════════════════════
//  VERTEX
// ═══════════════════════════════════════════════════════════

void vertex() {
	world_pos_orig = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 disp = total_wave(world_pos_orig.xz, TIME);
	VERTEX.y += disp.y;
	VERTEX.x += disp.x * 0.35;
	VERTEX.z += disp.z * 0.35;
	v_wave_height = disp.y;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ═══════════════════════════════════════════════════════════
//  FRAGMENT
// ═══════════════════════════════════════════════════════════

void fragment() {
	// ═══ FLAT NORMAL — faceted shading ═══
	vec3 flat_n = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
	if (flat_n.y < 0.0) flat_n = -flat_n;
	NORMAL = normalize((VIEW_MATRIX * vec4(flat_n, 0.0)).xyz);

	// ═══ COAST DATA ═══
	vec2 mask_uv = (world_pos_orig.xz - mask_world_origin) / mask_world_size;
	mask_uv = clamp(mask_uv, vec2(0.001), vec2(0.999));
	float island_mask = texture(island_mask_tex, mask_uv).r;
	float coast_dist  = texture(coast_gradient_tex, mask_uv).b;

	// ═══ DEPTH BUFFER ═══
	float depth_raw = texture(DEPTH_TEX, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 vc  = INV_PROJECTION_MATRIX * ndc;
	vc.xyz /= vc.w;
	float depth_diff = max(-vc.z - (-VERTEX.z), 0.0);
	float depth_factor = clamp(depth_diff / depth_max, 0.0, 1.0);

	// ═══ COLOR (4-stop gradient: shore → shallow → mid → deep) ═══
	float ct = max(coast_dist, depth_factor);
	ct = ct * ct * (3.0 - 2.0 * ct); // smoothstep curve
	vec3 col;
	if (ct < 0.15) {
		col = mix(color_shore.rgb, color_shallow.rgb, ct / 0.15);
	} else if (ct < 0.45) {
		col = mix(color_shallow.rgb, color_mid.rgb, (ct - 0.15) / 0.30);
	} else {
		col = mix(color_mid.rgb, color_deep.rgb, (ct - 0.45) / 0.55);
	}

	// Darken valleys, lighten peaks
	float height_mod = clamp(v_wave_height / (wave_amplitude * 2.5), -1.0, 1.0);
	col *= 1.0 + height_mod * 0.12;

	// ═══ PER-FACE COLOR VARIATION ═══
	vec2 face_seed = floor(world_pos.xz * 0.22);
	float fh = hash21(face_seed);
	col *= 1.0 + (fh - 0.5) * face_variation * 2.0;
	col.r += (fh - 0.5) * face_variation * 0.25;
	col.b += (0.5 - fh) * face_variation * 0.20;

	// ═══ CREST FOAM ═══
	float crest_foam = smoothstep(foam_crest_min, foam_crest_min + wave_amplitude * 0.4, v_wave_height);
	// Also add foam on steep forward-facing slopes
	float slope_foam = smoothstep(0.75, 0.55, flat_n.y) * step(foam_crest_min * 0.3, v_wave_height);

	// ═══ SHORE FOAM ═══
	float shore_f = (1.0 - smoothstep(0.0, foam_shore_width, depth_diff)) * step(0.01, depth_diff);
	float foam_pat = noise(world_pos_orig.xz * 0.5 + vec2(TIME * 0.15, TIME * 0.1));
	shore_f *= smoothstep(0.25, 0.55, foam_pat);

	// Combine all foam
	float foam = clamp(max(crest_foam, max(slope_foam * 0.7, shore_f * 0.8)), 0.0, 1.0);
	vec3 foam_col = vec3(0.88, 0.93, 0.96) + vec3(fh * 0.05);
	col = mix(col, foam_col, foam * foam_intensity);

	// ═══ FRESNEL ═══
	float ndv = max(dot(NORMAL, VIEW), 0.0);
	float fresnel = pow(1.0 - ndv, fresnel_power) * fresnel_intensity;
	col = mix(col, vec3(0.50, 0.65, 0.80), fresnel);

	// ═══ OUTPUT ═══
	ALBEDO = col;
	float alpha = mix(color_shore.a, color_deep.a, ct);
	alpha *= (1.0 - island_mask);
	ALPHA = alpha;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.08, 0.35, 1.0 - ct);
	SPECULAR = 0.6;
}
