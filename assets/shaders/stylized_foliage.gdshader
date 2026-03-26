shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_lambert, specular_disabled;

// ==========================================================
// FOLIAGE SHADER — LOW POLY CITY BUILDER 
// Soporta: Viento, Tintes de Estación y Caída de Hojas (Dither)
// ==========================================================

group_uniforms Colores_y_Estacion;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest;

uniform vec4 season_tint : source_color = vec4(1.0);
uniform float season_mix : hint_range(0.0, 1.0) = 0.0;

// Oculta las hojas con un dither noise perfecto (sin lag de transparencia)
uniform float leaf_fall_factor : hint_range(0.0, 1.0) = 0.0;

group_uniforms Animacion_Viento;
global uniform float global_wind_strength;
global uniform vec3  global_wind_dir;
uniform float wind_speed = 1.0;
uniform float base_stiffness = 2.0;


void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_mask = max(0.0, VERTEX.y / base_stiffness);
	float time = TIME * wind_speed + (world_pos.x * 0.1) + (world_pos.z * 0.1);
	// Tomamos solo el componente XZ de la dirección global
	vec2 wdir = normalize(global_wind_dir.xz + vec2(0.0001));
	
	vec3 sway = vec3(0.0);
	sway.x = sin(time) * cos(time * 0.5) * wdir.x;
	sway.z = cos(time * 0.8) * sin(time * 1.2) * wdir.y;
	
	float flutter = sin(TIME * wind_speed * 3.0 + VERTEX.x * 12.0 + VERTEX.z * 12.0) * 0.03;
	sway.x += flutter;
	sway.z += flutter;
	
	VERTEX += sway * height_mask * global_wind_strength;
}

float rand(vec2 co){
	return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
	// DITHER FADE OUT PARA INVIERNO
	// Compara el factor de caída con ruido basado en los píxeles de la pantalla
	if (leaf_fall_factor > 0.0) {
		float noise_val = rand(floor(FRAGCOORD.xy * 0.5)); 
		if (leaf_fall_factor > noise_val) {
			discard;
		}
	}

	vec4 tex_color = texture(albedo_texture, UV);
	vec3 base_color = albedo_color.rgb * tex_color.rgb;
	
	vec3 tinted_color = mix(base_color, base_color * season_tint.rgb, season_mix);
	
	ALBEDO = tinted_color;
	ROUGHNESS = 0.95;
}
