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

group_uniforms Aspecto;
// Salmar: menos saturado, más oscuro abajo de la copa y distinto en cada árbol.
uniform float desaturate : hint_range(0.0, 1.0) = 0.22;
uniform float canopy_ao : hint_range(0.0, 1.0) = 0.38;   // oscurecimiento en la base
uniform float canopy_height = 4.5;                        // altura local donde termina la AO
uniform float tree_variation : hint_range(0.0, 0.4) = 0.14;
// Salmar: cerca de la cámara el árbol se vuelve trama y deja ver lo de atrás (como
// en Manor Lords). Si no, de cerca y en el bosque la cámara quedaba entre las copas.
uniform float near_fade_start = 3.0;
uniform float near_fade_end = 6.5;
uniform float tree_height = 9.0;     // el tronco va del origen a esta altura

varying float v_local_y;
varying vec3 v_origin;


void vertex() {
	v_local_y = VERTEX.y;
	v_origin = MODEL_MATRIX[3].xyz;   // origen de la instancia (MultiMesh) o del nodo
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
	// Trama cerca de la cámara (en la pasada de sombras la "cámara" es la luz, que
	// está lejos: las sombras no cambian)
	// El árbol entero se desvanece parejo según qué tan cerca está su tronco de la
	// cámara (no punto por punto: eso se veía como estática), con una trama Bayer
	// ordenada a resolución completa, que se lee como transparencia.
	vec3 base = v_origin;
	vec3 top = v_origin + vec3(0.0, tree_height, 0.0);
	vec3 cam = CAMERA_POSITION_WORLD;
	float tseg = clamp(dot(cam - base, top - base) / dot(top - base, top - base), 0.0, 1.0);
	float d_tree = distance(cam, mix(base, top, tseg));
	float near_fade = 1.0 - smoothstep(near_fade_start, near_fade_end, d_tree);
	if (near_fade > 0.0) {
		int bx = int(mod(FRAGCOORD.x, 4.0));
		int by = int(mod(FRAGCOORD.y, 4.0));
		int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
		float thr = (float(bayer[by * 4 + bx]) + 0.5) / 16.0;
		if (near_fade > thr) discard;
	}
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

	// Desaturar hacia la luminancia
	float l = dot(tinted_color, vec3(0.299, 0.587, 0.114));
	tinted_color = mix(tinted_color, vec3(l), desaturate);
	// Oclusión de copa: abajo más oscuro y apenas más frío
	float ao = mix(1.0 - canopy_ao, 1.05, clamp(v_local_y / canopy_height, 0.0, 1.0));
	tinted_color *= ao;
	// Variación por árbol (hash de su posición): valor y un toque de matiz
	float h = rand(floor(v_origin.xz * 0.7));
	float h2 = rand(floor(v_origin.zx * 1.3) + 7.0);
	tinted_color *= 1.0 + (h - 0.5) * tree_variation * 2.0;
	tinted_color = mix(tinted_color, tinted_color * vec3(1.06, 1.0, 0.86), h2 * 0.5);

	ALBEDO = tinted_color;
	ROUGHNESS = 0.95;
}
