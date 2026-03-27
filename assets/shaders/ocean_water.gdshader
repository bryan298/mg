shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

// ═══════════════════════════════════════════════════════════
//  Ocean Water v3 — Realistic Wave System
//
//  - Open ocean: Gerstner waves (unchanged)
//  - Shore waves: read from CPU-generated wave_field texture
//  - Foam: physics-based (only on breaking waves)
//  - Terrain masking: height clamp from mask B channel
//  - Soft shore: depth-based alpha fade
// ═══════════════════════════════════════════════════════════

// ── Mask (RGBA8) ─────────────────────────────────────────────
// R = SDF distance, G = is_ocean, B = terrain height, A = 1.0
uniform sampler2D ocean_mask : filter_linear, repeat_disable;
uniform float mask_world_size = 1000.0;
uniform float terrain_height_range = 30.0;

// ── Wave Field (from IslandWaveManager CPU) ──────────────────
// R = wave height (0.5 = neutral), G = foam activation
uniform sampler2D wave_field : filter_linear, repeat_disable;

// ── Colors ───────────────────────────────────────────────────
uniform vec4 albedo         : source_color = vec4(0.04, 0.18, 0.35, 0.88);
uniform vec4 albedo_fresnel : source_color = vec4(0.22, 0.48, 0.70, 0.96);
uniform vec4 color_deep     : source_color = vec4(0.01, 0.04, 0.14, 0.98);
uniform vec4 color_shallow  : source_color = vec4(0.12, 0.55, 0.62, 0.55);
uniform vec4 foam_color     : source_color = vec4(0.96, 0.98, 1.00, 1.00);
uniform vec4 color_shore    : source_color = vec4(0.30, 0.60, 0.55, 0.50);

// ── Surface ──────────────────────────────────────────────────
uniform float specular   : hint_range(0.0, 1.0) = 0.65;
uniform float roughness  : hint_range(0.0, 1.0) = 0.08;
uniform float metallic   : hint_range(0.0, 1.0) = 0.0;

// ── Depth ────────────────────────────────────────────────────
uniform float beers_law    : hint_range(0.1, 10.0) = 1.2;
uniform float depth_offset : hint_range(-3.0, 0.0)  = -0.15;
uniform float shore_end    : hint_range(0.1, 10.0)  = 3.5;

// ── Refraction ───────────────────────────────────────────────
uniform float refraction_strength : hint_range(0.0, 1.0) = 0.35;
uniform float refraction_opacity  : hint_range(0.0, 1.0) = 0.78;

// ── Waves ────────────────────────────────────────────────────
uniform float wave_intensity      : hint_range(0.0, 5.0)  = 1.0;
global uniform vec3 global_wind_dir;
// wind_direction local usada como fallback en _wave_dirs si global_wind_dir == 0

// ── Shore Waves ──────────────────────────────────────────────
uniform float shore_wave_amplitude : hint_range(0.5, 12.0)  = 6.0;
uniform float shore_influence_radius : hint_range(20.0, 120.0) = 60.0;

// ── Foam ─────────────────────────────────────────────────────
uniform float foam_intensity       : hint_range(0.0, 2.0) = 1.0;
uniform float crest_foam_subtle    : hint_range(0.0, 0.3) = 0.06;
uniform float shore_fade_distance  : hint_range(0.1, 5.0) = 1.8;

// ── Textures ─────────────────────────────────────────────────
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture  : hint_depth_texture,  filter_linear_mipmap;

varying vec3 world_pos;
varying float wave_h;
varying float v_sdf;

// ══════════════════════════════════════════════════════════════
//  Noise
// ══════════════════════════════════════════════════════════════

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x),
	           mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p); p = p * 2.1 + vec2(1.7, 2.3); a *= 0.48;
	}
	return v;
}

// ══════════════════════════════════════════════════════════════
//  Gerstner (open ocean — unchanged)
// ══════════════════════════════════════════════════════════════

void _wave_dirs(out vec2 d10, out vec2 d15, out vec2 d20, out vec2 d35, out vec2 d50) {
	// Usar dirección global de viento (xz del vec3); fallback a dirección estática si no hay magnitud
	vec2 gwd = global_wind_dir.xz;
	vec2 wd = length(gwd) > 0.01 ? normalize(gwd) : vec2(0.85, 0.52);
	d10 = wd;
	d15 = vec2(wd.x*0.97+wd.y*0.26, -wd.x*0.26+wd.y*0.97);
	d20 = vec2(wd.x*0.94-wd.y*0.34,  wd.x*0.34+wd.y*0.94);
	d35 = vec2(wd.x*0.82+wd.y*0.57, -wd.x*0.57+wd.y*0.82);
	d50 = vec2(wd.x*0.64-wd.y*0.77,  wd.x*0.77+wd.y*0.64);
}

float gerstner_height(vec2 pos, float t) {
	vec2 d10, d15, d20, d35, d50;
	_wave_dirs(d10, d15, d20, d35, d50);
	float wi = wave_intensity;
	float h = 0.0;
	h += 0.50*wi*sin(dot(pos,d10)*0.08 + t*1.4);
	h += 0.30*wi*sin(dot(pos,d15)*0.12 + t*1.1);
	h += 0.18*wi*sin(dot(pos,d20)*0.20 + t*1.8);
	h += 0.12*wi*sin(dot(pos,d35)*0.28 + t*2.4);
	h += 0.08*wi*sin(dot(pos,d50)*0.45 + t*3.2);
	h += 0.05*wi*sin(dot(pos,-d20)*0.60 + t*4.0);
	return sign(h) * pow(abs(h), 0.78);
}

vec3 gerstner_normal(vec2 pos, float t) {
	vec2 d10, d15, d20, d35, d50;
	_wave_dirs(d10, d15, d20, d35, d50);
	float wi = wave_intensity; float nx = 0.0, nz = 0.0; float c;
	c = cos(dot(pos,d10)*0.08+t*1.4);   nx -= d10.x*0.08*0.50*wi*c; nz -= d10.y*0.08*0.50*wi*c;
	c = cos(dot(pos,d15)*0.12+t*1.1);   nx -= d15.x*0.12*0.30*wi*c; nz -= d15.y*0.12*0.30*wi*c;
	c = cos(dot(pos,d20)*0.20+t*1.8);   nx -= d20.x*0.20*0.18*wi*c; nz -= d20.y*0.20*0.18*wi*c;
	c = cos(dot(pos,d35)*0.28+t*2.4);   nx -= d35.x*0.28*0.12*wi*c; nz -= d35.y*0.28*0.12*wi*c;
	c = cos(dot(pos,d50)*0.45+t*3.2);   nx -= d50.x*0.45*0.08*wi*c; nz -= d50.y*0.45*0.08*wi*c;
	c = cos(dot(pos,-d20)*0.60+t*4.0);  nx -= (-d20.x)*0.60*0.05*wi*c; nz -= (-d20.y)*0.60*0.05*wi*c;
	return normalize(vec3(nx, 1.0, nz));
}

// ══════════════════════════════════════════════════════════════
//  Helpers
// ══════════════════════════════════════════════════════════════

float depth_from_water_to_object(vec2 screen_uv, mat4 inv_proj, vec3 vertex) {
	float dr = textureLod(depth_texture, screen_uv, 0.0).r;
	vec4 view = inv_proj * vec4(screen_uv*2.0-1.0, dr, 1.0);
	view.xyz /= view.w;
	return (-view.z) - (-vertex.z);
}

float fresnel_func(float amount, vec3 n, vec3 v) {
	return pow(1.0 - clamp(dot(normalize(n), normalize(v)), 0.0, 1.0), amount);
}

// ══════════════════════════════════════════════════════════════
//  VERTEX
// ══════════════════════════════════════════════════════════════

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;

	// ── Sample mask ──────────────────────────────────────────
	vec2 mask_uv = world_pos.xz / mask_world_size;
	vec4 mask_data = textureLod(ocean_mask, mask_uv, 0.0);
	float sdf_val = mask_data.r;
	float terrain_h_norm = mask_data.b;

	// ── Open-ocean Gerstner waves ────────────────────────────
	float ocean_att = smoothstep(0.08, 0.75, sdf_val);
	float h_ocean = gerstner_height(world_pos.xz, t) * 6.0 * ocean_att;

	// ── Shore waves from CPU wave field ──────────────────────
	float h_shore = 0.0;
	float dist_shore = sdf_val * shore_influence_radius;

	// Only sample wave field near islands (save perf in open ocean)
	if (sdf_val < 0.85) {
		vec2 wf_uv = world_pos.xz / mask_world_size;
		float wf_val = textureLod(wave_field, wf_uv, 0.0).r;
		// R=0.5 is neutral; deviation from 0.5 is displacement
		float displacement = (wf_val - 0.5) * 2.0;

		// Shore envelope: stronger near shore, zero in open ocean
		float shore_env = smoothstep(shore_influence_radius, 5.0, dist_shore)
		                * smoothstep(0.0, 3.0, dist_shore);
		h_shore = displacement * shore_wave_amplitude * wave_intensity * shore_env;
	}

	// ── Flatten near shore ───────────────────────────────────
	// Wider zone: water goes flat well before reaching shore
	float flatten = smoothstep(0.0, 0.12, sdf_val);
	float h = (h_ocean + h_shore) * flatten;

	// ── Terrain height clamp (Problem 1) ─────────────────────
	float terrain_h = terrain_h_norm * terrain_height_range;
	if (sdf_val < 0.15 && terrain_h > 0.0) {
		float clamp_blend = smoothstep(0.15, 0.02, sdf_val);
		float max_y = terrain_h - 0.35;
		h = mix(h, min(h, max_y), clamp_blend);
	}

	VERTEX.y    += h;
	wave_h       = h;
	world_pos.y += h;
	v_sdf        = sdf_val;

	// Normal: blend between ocean and shore
	vec3 n_ocean = gerstner_normal(world_pos.xz, t);
	// Shore normal perturbation from wave field gradient
	vec3 n_final = n_ocean;
	if (sdf_val < 0.85 && abs(h_shore) > 0.01) {
		float shore_blend = smoothstep(0.85, 0.1, sdf_val);
		float grad_eps = 4.0 / mask_world_size;
		float wf_l = textureLod(wave_field, mask_uv + vec2(-grad_eps, 0), 0.0).r;
		float wf_r = textureLod(wave_field, mask_uv + vec2( grad_eps, 0), 0.0).r;
		float wf_u = textureLod(wave_field, mask_uv + vec2(0, -grad_eps), 0.0).r;
		float wf_d = textureLod(wave_field, mask_uv + vec2(0,  grad_eps), 0.0).r;
		vec3 n_shore = normalize(vec3(
			(wf_l - wf_r) * shore_wave_amplitude * 0.8,
			1.0,
			(wf_u - wf_d) * shore_wave_amplitude * 0.8
		));
		n_final = normalize(mix(n_ocean, n_shore, shore_blend * 0.6));
	}
	NORMAL = n_final;
}

// ══════════════════════════════════════════════════════════════
//  FRAGMENT
// ══════════════════════════════════════════════════════════════

void fragment() {
	vec2  mask_uv  = world_pos.xz / mask_world_size;
	vec4  mask_data = texture(ocean_mask, mask_uv);
	float sdf_val  = mask_data.r;
	float is_ocean = mask_data.g;
	if (is_ocean < 0.5) { discard; }
	// Discard pixels too close to shore — prevents water invading coast
	if (sdf_val < 0.012) { discard; }

	METALLIC = metallic; SPECULAR = specular; ROUGHNESS = roughness;

	float t  = TIME;
	vec2  wp = world_pos.xz;

	// ── Micro-normals 3 layers ───────────────────────────────
	float ns = vnoise(wp*0.15 + vec2(t*0.06, -t*0.04));
	float n1 = vnoise(wp*0.50 + vec2(t*0.14, -t*0.09));
	float n2 = vnoise(wp*0.50 + vec2(-t*0.11, t*0.16) + vec2(5.3, 3.1));
	float nf = vnoise(wp*1.40 + vec2(t*0.25, t*0.18));
	NORMAL = normalize(NORMAL + vec3(
		(ns-0.5)*0.15 + (n1-0.5)*0.28 + (nf-0.5)*0.10,
		0.0,
		(ns-0.5)*0.15 + (n2-0.5)*0.28 + (nf-0.5)*0.10
	));

	// ── Refraction & Fresnel ─────────────────────────────────
	vec2  ref_off  = NORMAL.xz * refraction_strength * 0.12;
	vec2  scr_uv   = SCREEN_UV - ref_off;
	float fres     = fresnel_func(2.8, NORMAL, VIEW);
	vec4  surf_col = mix(albedo, albedo_fresnel, fres);

	// ── Depth fog (Beer's Law) ───────────────────────────────
	float z_diff  = depth_from_water_to_object(scr_uv, INV_PROJECTION_MATRIX, VERTEX);
	float db      = clamp(1.0 - exp((z_diff + depth_offset) * -beers_law), 0.0, 1.0);
	float dbp     = clamp(pow(db, 2.5), 0.0, 1.0);
	vec3  scr_col = textureLod(screen_texture, scr_uv, dbp*2.5 + roughness*8.0).rgb;
	scr_col = mix(mix(scr_col, color_shallow.rgb, color_shallow.a),
	              mix(scr_col, color_deep.rgb,    color_deep.a), dbp);

	float srb  = (1.0 - surf_col.a) * refraction_opacity;
	ALBEDO     = surf_col.rgb * (1.0 - srb);
	EMISSION   = scr_col * srb;

	// ── Shore alpha (Problem 2) ──────────────────────────────
	float z_shore = depth_from_water_to_object(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX);
	float shore_alpha = smoothstep(0.0, shore_fade_distance, z_shore);
	// Also fade based on SDF — push water back from coast
	float sdf_fade = smoothstep(0.02, 0.10, sdf_val);
	shore_alpha *= sdf_fade;

	// Shallow water color blend
	float shallow_blend = 1.0 - smoothstep(0.0, 4.0, z_shore);
	ALBEDO = mix(ALBEDO, color_shore.rgb, shallow_blend * color_shore.a * 0.5);

	// ══════════════════════════════════════════════════════════
	//  FOAM — Physics-based (only on breaking waves)
	// ══════════════════════════════════════════════════════════

	// Read wave field foam channel (G)
	vec2 wf_uv = world_pos.xz / mask_world_size;
	float wave_foam = texture(wave_field, wf_uv).g;

	// FBM noise for organic foam breakup
	float fb1 = fbm(wp*0.40 + vec2(t*0.16, -t*0.09));
	float fb2 = fbm(wp*0.65 + vec2(-t*0.12, t*0.19) + vec2(4.1, 6.3));
	float foam_noise = smoothstep(0.25, 0.72, mix(fb1, fb2, 0.55));

	// Breaking wave foam (strong, from CPU wave manager)
	float breaking_foam = wave_foam * foam_noise;

	// Subtle crest shimmer on ALL waves (very faint)
	float wave_h_local = texture(wave_field, wf_uv).r;
	float crest_val = smoothstep(0.58, 0.72, wave_h_local);
	float subtle_crest = crest_val * crest_foam_subtle * foam_noise;

	// Very thin shore intersection foam (not blanket!)
	float shore_line_foam = (1.0 - smoothstep(0.0, 0.4, z_shore))
	                      * smoothstep(-0.1, 0.1, z_shore)
	                      * foam_noise * 0.35;

	// Combine: breaking foam dominates, then shore line, then subtle crest
	float final_foam = clamp(
		max(max(breaking_foam, shore_line_foam), subtle_crest)
		* foam_intensity,
		0.0, 1.0
	);

	EMISSION *= (1.0 - final_foam);
	ALBEDO    = mix(ALBEDO, foam_color.rgb, final_foam);

	// ── Final alpha ──────────────────────────────────────────
	// Near shore: fully opaque to hide underwater terrain mesh artifacts
	// In deep water: also fully opaque
	// Only fade at the very edge where water meets land
	float edge_fade = smoothstep(0.012, 0.06, sdf_val);
	ALPHA = edge_fade;
}
