shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

// ── Color Estilizado ─────────────────────────────────────────────────
uniform vec4 color_shallow : source_color = vec4(0.00, 0.65, 0.75, 0.85);
uniform vec4 color_deep    : source_color = vec4(0.02, 0.15, 0.35, 0.98);
uniform vec4 color_foam    : source_color = vec4(0.95, 0.98, 1.00, 1.00);

// ── Absorción Óptica ─────────────────────────────────────────────────
uniform float depth_distance : hint_range(0.1, 50.0) = 6.0;
uniform float beers_law : hint_range(0.1, 10.0) = 4.0;

// ── Oleaje Gerstner Multi-Direccional ────────────────────────────────
uniform float wave_speed : hint_range(0.0, 5.0) = 0.6;
uniform float wave_steepness : hint_range(0.0, 1.0) = 0.35;
uniform float wave_amplitude : hint_range(0.0, 5.0) = 0.6;
uniform float wind_angle : hint_range(-3.14159, 3.14159) = 0.6435;
uniform float wave_spread : hint_range(0.5, 3.14159) = 2.4;

// ── Estilo ────────────────────────────────────────────────────────────
uniform bool  low_poly_shading = true;

// ── Espuma ────────────────────────────────────────────────────────────
uniform float foam_shore_min = 0.4;
uniform float foam_shore_max = 1.2;
uniform float foam_crest_threshold = 2.5;

// ── Island Mask ──────────────────────────────────────────────────────
uniform sampler2D island_mask_tex : filter_linear;
uniform vec2 mask_world_origin = vec2(0.0, 0.0);
uniform vec2 mask_world_size   = vec2(1400.0, 1400.0);

// ── Coast Gradient: RG=dirección hacia costa, B=distancia normalizada ─
uniform sampler2D coast_gradient_tex : filter_linear;

// ── Viento Global (del WeatherSystem) ─────────────────────────────────
global uniform vec3  global_wind_dir;
global uniform float global_wind_strength;

// ── Wave LOD ──────────────────────────────────────────────────────────
uniform float lod_near  : hint_range(50.0, 300.0)  = 100.0;
uniform float lod_far   : hint_range(200.0, 800.0) = 500.0;

// ── Caustics ──────────────────────────────────────────────────────────
uniform float caustic_strength : hint_range(0.0, 0.5) = 0.15;
uniform float caustic_scale    : hint_range(0.5, 10.0) = 3.0;

// ── Refracción ────────────────────────────────────────────────────────
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.025;

// ── Subsurface Scattering ─────────────────────────────────────────────
uniform vec4 sss_color : source_color = vec4(0.0, 0.45, 0.35, 1.0);
uniform float sss_strength : hint_range(0.0, 1.0) = 0.5;

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

varying vec3 v_world_pos;
varying float v_wave_height;
varying float v_island_mask;
varying float v_lod_factor;

// ═══════════════════════════════════════════════════════════════════════
//  FUNCIONES AUXILIARES
// ═══════════════════════════════════════════════════════════════════════

float hash12(vec2 p) {
	vec3 p3  = fract(vec3(p.xyx) * .1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Hash de mejor calidad para Voronoi
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// Voronoi celular para espuma orgánica
float voronoi(vec2 p) {
    vec2 i_st = floor(p);
    vec2 f_st = fract(p);
    float m_dist = 1.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 neighbor = vec2(float(x), float(y));
            vec2 point = hash22(i_st + neighbor);
            point = 0.5 + 0.5 * sin(TIME * 0.6 + 6.2831 * point); // animar
            vec2 diff = neighbor + point - f_st;
            float dist = length(diff);
            m_dist = min(m_dist, dist);
        }
    }
    return m_dist;
}

// Procedural micro-normal noise (2 octaves de gradiente)
vec3 procedural_normal(vec2 uv, float scale, float time_offset) {
    float eps = 0.5 / scale;
    vec2 p = uv * scale + vec2(time_offset);
    float h_c = hash12(floor(p));
    float h_r = hash12(floor(p + vec2(1.0, 0.0)));
    float h_u = hash12(floor(p + vec2(0.0, 1.0)));
    float dx = h_r - h_c;
    float dz = h_u - h_c;
    return normalize(vec3(-dx, 1.0, -dz));
}

float sample_island_mask(vec2 world_xz) {
    vec2 uv = (world_xz - mask_world_origin) / mask_world_size;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return 0.0;
    }
    return textureLod(island_mask_tex, uv, 0.0).r;
}

vec3 sample_coast_data(vec2 world_xz) {
    vec2 uv = (world_xz - mask_world_origin) / mask_world_size;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return vec3(0.5, 0.5, 1.0);
    }
    return textureLod(coast_gradient_tex, uv, 0.0).rgb;
}

vec3 gerstner_wave(vec3 pos, vec2 dir, float steepness, float wavelength, float amp, float speed, float time) {
    float k = 6.28318 / wavelength;
    float c = sqrt(9.8 / k) * speed;
    float f = k * (dot(dir, pos.xz) - c * time);
    return vec3(
        dir.x * (steepness / k) * amp * cos(f),
        amp * sin(f),
        dir.y * (steepness / k) * amp * cos(f)
    );
}

// ═══════════════════════════════════════════════════════════════════════
//  VERTEX SHADER
// ═══════════════════════════════════════════════════════════════════════

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

    // ── Island mask ──────────────────────────────────────────────────
    float mask = sample_island_mask(v_world_pos.xz);
    v_island_mask = mask;
    float wave_factor = 1.0 - smoothstep(0.0, 0.25, mask);

    // ── Dirección de viento dinámica (del WeatherSystem) ─────────────
    // Combinar el wind_angle base con el global_wind_dir del clima
    vec2 dynamic_wind = normalize(global_wind_dir.xz);
    float dyn_angle = atan(dynamic_wind.y, dynamic_wind.x);
    // Mezcla suave: el viento del clima domina cuando tiene fuerza
    float wind_blend = clamp(global_wind_strength * 3.0, 0.0, 1.0);
    float effective_angle = mix(wind_angle, dyn_angle, wind_blend);

    // ── Storm scaling: olas más grandes con viento fuerte ─────────────
    float storm_amp = 1.0 + global_wind_strength * 1.5; // hasta +82% amplitud
    float storm_speed = 1.0 + global_wind_strength * 0.8;

    // ── Dirección costera ────────────────────────────────────────────
    vec3 coast_data = sample_coast_data(v_world_pos.xz);
    vec2 coast_dir = coast_data.rg * 2.0 - 1.0;
    float shore_prox = 1.0 - coast_data.b;

    // ── Wave LOD: atenuar olas lejanas ────────────────────────────────
    float dist_cam = length(v_world_pos - CAMERA_POSITION_WORLD);
    float lod = smoothstep(lod_far, lod_near, dist_cam);
    v_lod_factor = lod;

    vec3 w = vec3(0.0);
    float t = TIME * wave_speed * storm_speed;

    // ═══ 6 capas Gerstner multi-direccionales ═══════════════════════
    // Olas largas refractan más hacia la costa; chop mantiene el viento.
    float eff_amp = wave_amplitude * storm_amp * lod;
    float eff_steep = min(wave_steepness, 0.95); // clamp seguridad anti-intersección

    // Capa 0: swell principal (centro)
    vec2 wd0 = vec2(cos(effective_angle), sin(effective_angle));
    vec2 d0 = normalize(mix(wd0, coast_dir, shore_prox * 0.7));
    w += gerstner_wave(v_world_pos, d0, eff_steep, 45.0, eff_amp, 1.0, t);

    // Capa 1: swell secundario (izquierda)
    float a1 = effective_angle - wave_spread * 0.2;
    vec2 d1 = normalize(mix(vec2(cos(a1), sin(a1)), coast_dir, shore_prox * 0.6));
    w += gerstner_wave(v_world_pos, d1, eff_steep * 0.8, 30.0, eff_amp * 0.5, 1.15, t);

    // Capa 2: ola media (derecha)
    float a2 = effective_angle + wave_spread * 0.25;
    vec2 d2 = normalize(mix(vec2(cos(a2), sin(a2)), coast_dir, shore_prox * 0.55));
    w += gerstner_wave(v_world_pos, d2, eff_steep * 0.65, 22.0, eff_amp * 0.35, 1.3, t);

    // Capa 3: cruzada izquierda
    float a3 = effective_angle - wave_spread * 0.45;
    vec2 d3 = normalize(mix(vec2(cos(a3), sin(a3)), coast_dir, shore_prox * 0.35));
    w += gerstner_wave(v_world_pos, d3, eff_steep * 0.5, 15.0, eff_amp * 0.2, 1.45, t);

    // Capa 4: cruzada derecha
    float a4 = effective_angle + wave_spread * 0.5;
    vec2 d4 = normalize(mix(vec2(cos(a4), sin(a4)), coast_dir, shore_prox * 0.3));
    w += gerstner_wave(v_world_pos, d4, eff_steep * 0.4, 11.0, eff_amp * 0.15, 1.6, t);

    // Capa 5: chop de detalle
    float a5 = effective_angle + wave_spread * 0.1;
    vec2 d5 = normalize(mix(vec2(cos(a5), sin(a5)), coast_dir, shore_prox * 0.2));
    w += gerstner_wave(v_world_pos, d5, eff_steep * 0.25, 7.0, eff_amp * 0.08, 1.85, t);

    w *= wave_factor;
    VERTEX += w;

    // Hundir donde hay isla
    if (mask > 0.05) {
        VERTEX.y -= 10.0;
    }

    v_wave_height = w.y;
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ═══════════════════════════════════════════════════════════════════════
//  FRAGMENT SHADER
// ═══════════════════════════════════════════════════════════════════════

void fragment() {
    if (v_island_mask > 0.08) {
        discard;
    }

    // 1. ── LOW POLY FLAT SHADING ─────────────────────────────────────
    vec3 flat_normal = NORMAL;
    if (low_poly_shading) {
        vec3 dpdx = dFdx(v_world_pos);
        vec3 dpdy = dFdy(v_world_pos);
        flat_normal = normalize(cross(dpdy, dpdx));
    }

    // 2. ── MICRO-NORMALES PROCEDURALES ───────────────────────────────
    // Dos octavas de detalle a diferentes escalas y velocidades
    vec3 micro1 = procedural_normal(v_world_pos.xz, 0.08, TIME * 0.015);
    vec3 micro2 = procedural_normal(v_world_pos.xz, 0.15, -TIME * 0.008);
    vec3 micro_blend = normalize(micro1 + micro2);

    // Mezclar flat normal con micro-detalle (sutil, ~20%)
    // Más detalle cerca de cámara, menos lejos (LOD)
    float micro_amount = 0.2 * v_lod_factor;
    vec3 final_normal = normalize(mix(flat_normal, micro_blend, micro_amount));
    NORMAL = (VIEW_MATRIX * vec4(final_normal, 0.0)).xyz;

    // 3. ── PROFUNDIDAD (Beer-Lambert) ────────────────────────────────
    float raw_depth = texture(DEPTH_TEXTURE, SCREEN_UV).r;
    vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
    vec4 view_coords = INV_PROJECTION_MATRIX * ndc;
    view_coords /= view_coords.w;

    float depth_blend = -view_coords.z - (-VERTEX.z);
    float depth_factor = clamp(depth_blend / depth_distance, 0.0, 1.0);
    depth_factor = 1.0 - exp(-depth_factor * beers_law);
    vec4 water_base = mix(color_shallow, color_deep, depth_factor);

    // 4. ── REFRACCIÓN SUBMARINA ───────────────────────────────────────
    // Distorsionar el fondo visible según la normal y la profundidad
    vec2 refract_offset = final_normal.xz * refraction_strength * (1.0 - depth_factor);
    vec2 refract_uv = clamp(SCREEN_UV + refract_offset, vec2(0.001), vec2(0.999));
    vec3 refracted_bg = texture(SCREEN_TEXTURE, refract_uv).rgb;
    // Mezclar fondo refractado con color del agua (más opaco en profundidad)
    vec3 water_with_refraction = mix(refracted_bg, water_base.rgb, water_base.a);

    // 5. ── CAUSTICS PROCEDURALES ──────────────────────────────────────
    // Patrones de luz submarinos en zonas poco profundas
    float c1 = sin(v_world_pos.x * caustic_scale + TIME * 1.2)
             * sin(v_world_pos.z * caustic_scale + TIME * 0.8);
    float c2 = sin(v_world_pos.x * caustic_scale * 1.3 - TIME * 0.9)
             * sin(v_world_pos.z * caustic_scale * 0.7 + TIME * 1.1);
    float caustic = (c1 + c2 + 2.0) * 0.25; // normalizar a 0..1
    caustic = caustic * caustic; // sharpen
    // Solo visible en zonas poco profundas, desaparece con profundidad
    float caustic_mask = (1.0 - depth_factor) * caustic_strength;
    water_with_refraction += vec3(caustic * caustic_mask);

    // 6. ── ESPUMA MEJORADA (Voronoi + smoothstep) ─────────────────────
    float shore_anim = sin(TIME * 1.5 + v_world_pos.x * 0.4 + v_world_pos.z * 0.4) * 0.5 + 0.5;
    float foam_edge  = mix(foam_shore_min, foam_shore_max, shore_anim);

    // Espuma de costa con Voronoi orgánico (escala fina)
    float vor_foam = voronoi(v_world_pos.xz * 2.0 + TIME * 0.15);
    float foam_coast_1 = (1.0 - smoothstep(foam_edge - 0.3, foam_edge, depth_blend))
                         * smoothstep(0.05, 0.25, vor_foam);
    float foam_coast_2 = (1.0 - smoothstep(foam_edge + 0.6, foam_edge + 1.4, depth_blend))
                         * step(vor_foam, 0.3);

    // Espuma de cresta con Voronoi — threshold alto para 6 capas
    float local_crest = clamp((v_wave_height - foam_crest_threshold) / 1.2, 0.0, 1.0);
    float crest_vor = voronoi(v_world_pos.xz * 2.5);
    float foam_crest = smoothstep(0.5, 0.85, local_crest * (crest_vor + 0.2));

    // Modular cresta por viento: casi nada con viento suave, full en tormenta
    float wind_foam_factor = smoothstep(0.15, 0.45, global_wind_strength);
    foam_crest *= mix(0.12, 1.0, wind_foam_factor);

    // Espuma extra por viento fuerte (tormenta) — Voronoi orgánico
    float storm_foam = wind_foam_factor * 0.3
                     * smoothstep(0.6, 0.85, voronoi(v_world_pos.xz * 0.3 + TIME * 0.12));

    float final_foam = clamp(foam_coast_1 + foam_coast_2 + foam_crest + storm_foam, 0.0, 1.0);

    // 7. ── FRESNEL ────────────────────────────────────────────────────
    float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
    vec3 sky_color = vec3(0.5, 0.7, 0.9);
    vec3 mixed_water = mix(water_with_refraction, sky_color, fresnel * 0.3);

    // 8. ── SUBSURFACE SCATTERING AVANZADO ─────────────────────────────
    // Translucencia cuando la ola está retroiluminada (back-lit SSS)
    vec3 light_dir = normalize(vec3(0.3, -0.8, 0.5)); // dirección solar aproximada
    float back_sss = pow(max(0.0, dot(VIEW, -light_dir)), 4.0);

    // Altura de ola normalizada (más SSS en crestas)
    float wave_thin = smoothstep(0.2, 0.9, v_wave_height / max(wave_amplitude, 0.01));

    // Proximidad a la superficie (más SSS en zonas shallow)
    float depth_sss = (1.0 - depth_factor);

    // Combinar: backlit + cresta + shallow
    float sss_total = (back_sss * wave_thin + wave_thin * 0.3) * depth_sss * sss_strength;
    mixed_water += sss_color.rgb * sss_total;

    // 9. ── ASIGNACIÓN FINAL ───────────────────────────────────────────
    ALBEDO = mix(mixed_water, color_foam.rgb, final_foam);
    ALPHA = mix(water_base.a, 1.0, final_foam);

    ROUGHNESS = mix(0.15, 0.85, final_foam);
    METALLIC = mix(0.2, 0.0, final_foam);
    SPECULAR = mix(0.6, 0.1, final_foam);
}
