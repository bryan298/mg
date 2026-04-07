shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ── Colores ───────────────────────────────────────────────────
uniform vec4  color_shallow : source_color = vec4(0.15, 0.55, 0.68, 0.92);
uniform vec4  color_deep    : source_color = vec4(0.03, 0.15, 0.38, 0.98);
uniform vec4  color_edge    : source_color = vec4(0.85, 0.95, 1.00, 0.95);

// ── Profundidad ───────────────────────────────────────────────
uniform float depth_distance : hint_range(0.5, 20.0) = 5.0;
uniform float edge_distance  : hint_range(0.05, 3.0) = 0.6;

// ── Movimiento ────────────────────────────────────────────────
uniform float wave_height : hint_range(0.0, 0.6) = 0.08;
uniform float wave_speed  : hint_range(0.1, 2.0) = 0.5;

// ── Island Mask (ocultar bajo isla) ───────────────────────────
uniform sampler2D island_mask_tex    : filter_linear;
uniform sampler2D coast_gradient_tex : filter_linear;
uniform vec2 mask_world_origin = vec2(0.0, 0.0);
uniform vec2 mask_world_size   = vec2(1400.0, 1400.0);

// ── Depth/Screen textures del motor ───────────────────────────
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	// Hundir bajo la isla suavemente
	vec2 muv = clamp((v_world.xz - mask_world_origin) / mask_world_size, vec2(0.001), vec2(0.999));
	float mask = texture(island_mask_tex, muv).r;
	VERTEX.y -= smoothstep(0.0, 0.4, mask) * 12.0;

	// Olas suaves
	float t = TIME * wave_speed;
	float wave = sin(v_world.x * 0.015 + t) * 0.55
	           + sin(v_world.z * 0.012 + t * 1.15) * 0.45;
	VERTEX.y += wave * wave_height * (1.0 - mask);
}

void fragment() {
	// --- Island mask: descartar sobre la isla ---
	vec2 muv = clamp((v_world.xz - mask_world_origin) / mask_world_size, vec2(0.001), vec2(0.999));
	float mask = texture(island_mask_tex, muv).r;
	if (mask > 0.15) discard;

	// --- Profundidad de escena (DEPTH_TEXTURE) ---
	// Esto da bordes SUAVES a nivel de píxel, no depende del mesh.
	float raw_depth  = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec4  upos       = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	upos.xyz        /= upos.w;
	float scene_depth = -upos.z;
	float water_depth = -VERTEX.z;
	float depth_diff  = scene_depth - water_depth;

	// --- Color por profundidad (Beer's Law simple) ---
	float depth_blend = clamp(depth_diff / depth_distance, 0.0, 1.0);
	depth_blend       = 1.0 - exp(-depth_blend * 2.5);
	vec4  water       = mix(color_shallow, color_deep, depth_blend);

	// --- Borde de costa (edge) suave ---
	float edge = 1.0 - smoothstep(0.0, edge_distance, depth_diff);

	// --- Refracción sutil del fondo ---
	vec3  bg    = texture(SCREEN_TEXTURE, SCREEN_UV).rgb;
	vec3  base  = mix(bg, water.rgb, mix(0.7, 1.0, depth_blend));

	// --- Combinar ---
	vec3  final_color = mix(base, color_edge.rgb, edge * 0.65);

	ALBEDO    = final_color;
	ALPHA     = mix(water.a, 1.0, edge * 0.5);
	ROUGHNESS = 0.25;
}
