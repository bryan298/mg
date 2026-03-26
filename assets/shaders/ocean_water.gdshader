shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

// ═══════════════════════════════════════════════════════════
//  Ocean Water — Fix agua metiéndose a la isla
//
//  Cambios críticos en VERTEX:
//   - flatten: smoothstep(0.0, 0.06) en vez de 0.02
//     Con 0.02 y max_dist 40u → la zona "segura" era solo 0.8u
//     Con 0.06 y max_dist 60u → la zona segura es 3.6u real
//   - shore_att: smoothstep(0.65, 0.06) → piso más alto (antes 0.03)
//     Evita que h_shore sea != 0 en píxeles de arena
//   - h_shore amplitudes reducidas levemente (5.0→3.8, 2.5→1.8)
//     ya que el SDF más suave da mejor transición con menos amp
// ═══════════════════════════════════════════════════════════

uniform sampler2D ocean_mask : filter_linear, repeat_disable;
uniform float mask_world_size = 1000.0;

uniform vec4 albedo         : source_color = vec4(0.04, 0.18, 0.35, 0.88);
uniform vec4 albedo_fresnel : source_color = vec4(0.22, 0.48, 0.70, 0.96);
uniform vec4 color_deep     : source_color = vec4(0.01, 0.04, 0.14, 0.98);
uniform vec4 color_shallow  : source_color = vec4(0.05, 0.38, 0.50, 0.82);
uniform vec4 foam_color     : source_color = vec4(0.96, 0.98, 1.00, 1.00);

uniform float specular   : hint_range(0.0, 1.0) = 0.65;
uniform float roughness  : hint_range(0.0, 1.0) = 0.08;
uniform float metallic   : hint_range(0.0, 1.0) = 0.0;

uniform float beers_law    : hint_range(0.1, 10.0) = 2.2;
uniform float depth_offset : hint_range(-3.0, 0.0)  = -0.75;
uniform float shore_end    : hint_range(0.1, 10.0)  = 3.5;

uniform float refraction_strength : hint_range(0.0, 1.0) = 0.35;
uniform float refraction_opacity  : hint_range(0.0, 1.0) = 0.78;
uniform float wave_intensity      : hint_range(0.0, 5.0)  = 1.0;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture  : hint_depth_texture,  filter_linear_mipmap;

varying vec3 world_pos;
varying float wave_h;

// ── Ruido ────────────────────────────────────────────────────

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

// ── Gerstner ─────────────────────────────────────────────────

uniform vec2 wind_direction = vec2(0.85, 0.52);

void _wave_dirs(out vec2 d10, out vec2 d15, out vec2 d20, out vec2 d35, out vec2 d50) {
	vec2 wd = normalize(wind_direction);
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

float depth_from_water_to_object(vec2 screen_uv, mat4 inv_proj, vec3 vertex) {
	float dr = textureLod(depth_texture, screen_uv, 0.0).r;
	vec4 view = inv_proj * vec4(screen_uv*2.0-1.0, dr, 1.0);
	view.xyz /= view.w;
	return (-view.z) - (-vertex.z);
}

float fresnel_func(float amount, vec3 n, vec3 v) {
	return pow(1.0 - clamp(dot(normalize(n), normalize(v)), 0.0, 1.0), amount);
}

// ════════════════════════════════════════════════════════════
//  VERTEX
// ════════════════════════════════════════════════════════════

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;

	vec2 mask_uv = world_pos.xz / mask_world_size;
	float sdf_val = textureLod(ocean_mask, mask_uv, 0.0).r;

	float eps = 2.0 / mask_world_size;
	float dx = textureLod(ocean_mask, mask_uv + vec2(eps,0), 0.0).r
	         - textureLod(ocean_mask, mask_uv - vec2(eps,0), 0.0).r;
	float dz = textureLod(ocean_mask, mask_uv + vec2(0,eps), 0.0).r
	         - textureLod(ocean_mask, mask_uv - vec2(0,eps), 0.0).r;
	vec2 shore_dir = -normalize(vec2(dx, dz) + vec2(0.0001));

	// Olas de mar abierto
	float ocean_att = smoothstep(0.08, 0.75, sdf_val);
	float h_ocean   = gerstner_height(world_pos.xz, t) * 6.0 * ocean_att;

	// ── Shore waves ──
	// FIX: piso más alto (0.06 en vez de 0.03)
	// Con max_dist 60u, sdf=0.06 equivale a 3.6u real de la orilla.
	// Esto garantiza que h_shore sea 0 en los ~3.6u más cercanos a la arena,
	// eliminando el efecto "agua puntiaguda que se mete a la isla".
	float shore_near  = smoothstep(0.65, 0.06, sdf_val);
	float shore_floor = smoothstep(0.0, 0.04, sdf_val);
	float shore_att   = shore_near * shore_floor;

	float h_shore = 0.0;
	vec3  n_shore = vec3(0.0, 1.0, 0.0);

	if (shore_att > 0.001) {
		float dp = dot(world_pos.xz, shore_dir);

		float sh1 = sin(dp * 0.55 - t * 3.0);
		float c1  = sign(sh1) * pow(abs(sh1), 0.62);

		float sh2 = sin(dp * 0.35 - t * 2.2 + 1.8);
		float c2  = sign(sh2) * pow(abs(sh2), 0.70);

		float sh3 = sin(dp * 0.80 - t * 4.5 + 3.2);
		float c3  = sign(sh3) * pow(abs(sh3), 0.80);

		// FIX: amplitudes levemente reducidas (3.8 + 1.8 + 0.8 en vez de 5.0 + 2.5 + 1.0)
		// El SDF más suave ya aporta suficiente transición; menos amplitud evita picos.
		h_shore = wave_intensity * shore_att * (3.8*c1 + 1.8*c2 + 0.8*c3);

		float d1 = cos(dp*0.55 - t*3.0) * 0.55 * wave_intensity * shore_att * 3.8;
		n_shore = normalize(vec3(-shore_dir.x*d1, 1.0, -shore_dir.y*d1));
	}

	// ── FIX: flatten más agresivo ──
	// Antes: smoothstep(0.0, 0.02) con max_dist 40u → zona segura 0.8u
	// Ahora: smoothstep(0.0, 0.06) con max_dist 60u → zona segura 3.6u real
	// Esto crea un "cinturón" de agua plana en la arena que impide
	// que los vértices deformados atraviesen el mesh de la isla.
	float flatten = smoothstep(0.0, 0.06, sdf_val);
	float h = (h_ocean + h_shore) * flatten;

	VERTEX.y    += h;
	wave_h       = h;
	world_pos.y += h;

	vec3 n_ocean = gerstner_normal(world_pos.xz, t);
	NORMAL = normalize(mix(n_shore, n_ocean, ocean_att));
}

// ════════════════════════════════════════════════════════════
//  FRAGMENT
// ════════════════════════════════════════════════════════════

void fragment() {
	vec2  mask_uv  = world_pos.xz / mask_world_size;
	vec2  mask_vec = texture(ocean_mask, mask_uv).rg;
	float sdf_val  = mask_vec.r;
	float is_ocean = mask_vec.g;
	if (is_ocean < 0.5) { discard; }

	METALLIC = metallic; SPECULAR = specular; ROUGHNESS = roughness;

	float t  = TIME;
	vec2  wp = world_pos.xz;

	// Micro-normales 3 capas
	float ns = vnoise(wp*0.15 + vec2(t*0.06, -t*0.04));
	float n1 = vnoise(wp*0.50 + vec2(t*0.14, -t*0.09));
	float n2 = vnoise(wp*0.50 + vec2(-t*0.11, t*0.16) + vec2(5.3, 3.1));
	float nf = vnoise(wp*1.40 + vec2(t*0.25, t*0.18));
	NORMAL = normalize(NORMAL + vec3(
		(ns-0.5)*0.15 + (n1-0.5)*0.28 + (nf-0.5)*0.10,
		0.0,
		(ns-0.5)*0.15 + (n2-0.5)*0.28 + (nf-0.5)*0.10
	));

	// Refracción y Fresnel
	vec2  ref_off  = NORMAL.xz * refraction_strength * 0.12;
	vec2  scr_uv   = SCREEN_UV - ref_off;
	float fres     = fresnel_func(2.8, NORMAL, VIEW);
	vec4  surf_col = mix(albedo, albedo_fresnel, fres);

	// Depth fog (Beer's Law)
	float z_diff  = depth_from_water_to_object(scr_uv, INV_PROJECTION_MATRIX, VERTEX);
	float db      = clamp(1.0 - exp((z_diff + depth_offset) * -beers_law), 0.0, 1.0);
	float dbp     = clamp(pow(db, 2.5), 0.0, 1.0);
	vec3  scr_col = textureLod(screen_texture, scr_uv, dbp*2.5 + roughness*8.0).rgb;
	scr_col = mix(mix(scr_col, color_shallow.rgb, color_shallow.a),
	              mix(scr_col, color_deep.rgb,    color_deep.a), dbp);

	float srb  = (1.0 - surf_col.a) * refraction_opacity;
	ALBEDO     = surf_col.rgb * (1.0 - srb);
	EMISSION   = scr_col * srb;

	// ── Shore foam ──
	float z_shore       = depth_from_water_to_object(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX);
	float dist_shore    = sdf_val * 60.0;   // metros reales (max_dist 60u)

	float eps2 = 2.0 / mask_world_size;
	float sdx  = texture(ocean_mask, mask_uv+vec2(eps2,0)).r - texture(ocean_mask, mask_uv-vec2(eps2,0)).r;
	float sdz  = texture(ocean_mask, mask_uv+vec2(0,eps2)).r - texture(ocean_mask, mask_uv-vec2(0,eps2)).r;
	vec2  sdir = normalize(vec2(-sdx,-sdz) + vec2(0.0001));
	float proj = dot(world_pos.xz, sdir);

	float base_foam = max(1.0 - smoothstep(0.0, 14.0, dist_shore),
	                      1.0 - smoothstep(0.0, shore_end*1.8, z_shore));
	base_foam = clamp(base_foam, 0.0, 1.0);

	float fb1 = fbm(wp*0.40 + vec2(t*0.16, -t*0.09));
	float fb2 = fbm(wp*0.65 + vec2(-t*0.12, t*0.19) + vec2(4.1, 6.3));
	float foam_tex = smoothstep(0.28, 0.68, mix(fb1, fb2, 0.55));

	float la = smoothstep(0.55, 0.82, sin(proj*2.2 - t*4.0 + 0.0)*0.5+0.5);
	float lb = smoothstep(0.58, 0.84, sin(proj*1.5 - t*3.2 + 2.1)*0.5+0.5);
	float lc = smoothstep(0.60, 0.86, sin(proj*3.0 - t*5.2 + 4.3)*0.5+0.5);
	float ld = smoothstep(0.57, 0.83, sin(proj*1.8 - t*3.7 + 1.4)*0.5+0.5);

	float shore_lines = clamp((
		la*(1.0-smoothstep(2.0,35.0,dist_shore))*smoothstep(0.25,0.70,fb1) +
		lb*(1.0-smoothstep(4.0,28.0,dist_shore))*smoothstep(0.30,0.75,fb2) +
		lc*(1.0-smoothstep(1.0,20.0,dist_shore))*smoothstep(0.20,0.65,mix(fb1,fb2,0.4)) +
		ld*(1.0-smoothstep(5.0,32.0,dist_shore))*smoothstep(0.35,0.72,fb2)
	) * 0.6, 0.0, 1.0);

	float final_foam = clamp(max(base_foam * foam_tex, shore_lines), 0.0, 1.0);

	EMISSION *= (1.0 - final_foam);
	ALBEDO    = mix(ALBEDO, foam_color.rgb, final_foam);
	ALPHA     = 1.0;
}
