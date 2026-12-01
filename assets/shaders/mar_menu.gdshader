shader_type spatial;
render_mode cull_back, shadows_disabled, specular_schlick_ggx;
// Mar del menú principal (MenuFaroScene). El ocean.gdshader del juego depende de las
// máscaras del archipiélago y se vuelve transparente pasados los 600 m (el borde del
// mundo): en el menú se ve hasta el horizonte, así que va un mar propio y simple.
//   - olas Gerstner en el vértice (tres trenes, sin máscaras);
//   - color: fondo oscuro de pizarra, el cielo reflejado por Fresnel (cálido en el
//     horizonte, frío arriba) y el camino de brillos hacia el sol poniente;
//   - espuma donde el agua toca la roca (profundidad de la escena).

uniform vec3 deep_color : source_color = vec3(0.025, 0.05, 0.08);
uniform vec3 sky_low : source_color = vec3(0.86, 0.52, 0.36);     // horizonte
uniform vec3 sky_high : source_color = vec3(0.10, 0.13, 0.25);    // cenit
uniform vec3 sun_color : source_color = vec3(1.0, 0.66, 0.40);
uniform vec3 sun_dir = vec3(0.6, 0.05, -0.8);                    // hacia el sol
uniform float amplitude = 0.6;
uniform float wave_speed = 0.6;
uniform vec4 foam_color : source_color = vec4(0.80, 0.80, 0.82, 1.0);
uniform sampler2D ripple_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;

varying vec3 wpos;

vec3 gerstner(vec2 p, vec2 dir, float steep, float wl, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = TAU / wl;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(dir);
	float f = k * (dot(d, p) - c * t);
	float a = steep / k;
	tangent += vec3(-d.x * d.x * steep * sin(f), d.x * steep * cos(f), -d.x * d.y * steep * sin(f));
	binormal += vec3(-d.x * d.y * steep * sin(f), d.y * steep * cos(f), -d.y * d.y * steep * sin(f));
	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	vec3 tg = vec3(1.0, 0.0, 0.0);
	vec3 bn = vec3(0.0, 0.0, 1.0);
	vec3 off = vec3(0.0);
	off += gerstner(w.xz, vec2(1.0, 0.35), 0.16 * amplitude, 34.0, t, tg, bn);
	off += gerstner(w.xz, vec2(0.6, -0.8), 0.12 * amplitude, 19.0, t, tg, bn);
	off += gerstner(w.xz, vec2(-0.3, 1.0), 0.09 * amplitude, 9.0, t, tg, bn);
	VERTEX += off;
	NORMAL = normalize(cross(bn, tg));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Rizos finos que el vértice no alcanza: dos capas de ruido (mapa de normales) que se
// deslizan en direcciones distintas. Con senos sueltos el mar salía en cuadrícula.
void fragment() {
	vec3 cam = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 v = normalize(cam - wpos);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Las dos capas van giradas entre sí y a escalas que no se dividen: si no, la
	// repetición del ruido (una baldosa cada ~80 m) dibujaba una cuadrícula a lo lejos.
	vec2 p1 = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * wpos.xz;
	vec2 p2 = mat2(vec2(0.92, -0.39), vec2(0.39, 0.92)) * wpos.xz;
	vec3 r1 = texture(ripple_tex, p1 * 0.0123 + vec2(TIME * 0.006, TIME * 0.004)).rgb * 2.0 - 1.0;
	vec3 r2 = texture(ripple_tex, p2 * 0.0317 - vec2(TIME * 0.009, -TIME * 0.007)).rgb * 2.0 - 1.0;
	// Más lejos, más suaves (si no, el horizonte titila y se nota la baldosa)
	float far_k = 1.0 - smoothstep(60.0, 380.0, length(cam - wpos));
	vec3 rn = vec3((r1.x + r2.x) * 0.22 * far_k, 1.0, (r1.y + r2.y) * 0.22 * far_k);
	// Las olas del vértice, vistas de lejos, se cruzan en un tablero de ajedrez: con la
	// distancia la normal vuelve a ser casi plana y el mar lejano queda liso, como se ve.
	float wave_k = 1.0 - smoothstep(70.0, 420.0, length(cam - wpos));
	nw = normalize(mix(vec3(0.0, 1.0, 0.0), nw, wave_k));
	vec3 n = normalize(vec3(nw.x + rn.x, nw.y, nw.z + rn.z));

	// Reflejo del cielo: el color depende de hacia dónde rebota la mirada.
	vec3 r = reflect(-v, n);
	float up = clamp(r.y, 0.0, 1.0);
	// El cálido del horizonte solo en el reflejo rasante; apenas sube, el cielo es azul.
	vec3 sky = mix(sky_low, sky_high, smoothstep(0.0, 0.45, up));
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 col = mix(deep_color, sky, clamp(fres * 0.85, 0.0, 1.0));

	// Camino del sol: brillos que se estiran hacia el horizonte.
	vec3 s = normalize(sun_dir);
	float glint = pow(max(dot(r, s), 0.0), 400.0) * 4.0 + pow(max(dot(r, s), 0.0), 60.0) * 0.12;
	col += sun_color * glint;

	// Espuma donde el agua toca roca o fondo
	float depth_raw = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 vp = INV_PROJECTION_MATRIX * ndc;
	vp.xyz /= vp.w;
	float water_depth = clamp(-vp.z - (-VERTEX.z), 0.0, 50.0);
	float foam = 1.0 - smoothstep(0.0, 1.6, water_depth);
	foam *= 0.55 + 0.45 * sin(wpos.x * 1.7 + wpos.z * 1.3 + TIME * 2.0);
	col = mix(col, foam_color.rgb * (sky_low * 0.6 + 0.4), clamp(foam, 0.0, 1.0) * 0.8);

	ALBEDO = vec3(0.0);
	EMISSION = col;          // el color ya trae la luz del cielo: no se ilumina de nuevo
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
