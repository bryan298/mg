shader_type spatial;
// ═══════════════════════════════════════════════════════════════════════════
//  La gente de lejos (PeopleView con BoneBake): un MultiMesh por modelo. Cada vértice se
//  mueve con la matriz de SU hueso, leída de la textura de huesos horneada, en el cuadro de
//  la animación que manda cada persona. Por persona (INSTANCE_CUSTOM):
//    x = fila del cuadro, y = fila del cuadro siguiente,
//    z = aspecto + mezcla entre los dos cuadros (la parte entera es el aspecto:
//        pelo·64 + piel·8 + ropa; la fracción, cuánto del cuadro siguiente).
//  Por vértice: COLOR = el color de su material (lineal); CUSTOM0.x = su hueso,
//  CUSTOM0.y = su papel (0 tal cual, 1 piel, 2 pelo, 3 ropa) para teñirlo por persona.
// ═══════════════════════════════════════════════════════════════════════════
render_mode cull_back;

uniform sampler2D bones : filter_nearest;
uniform vec3 hair_colors[8];
uniform vec3 skin_colors[8];
uniform vec3 clothes_colors[8];
uniform float roughness_value = 0.85;

varying vec3 v_col;

mat4 bone(int row, int b) {
	vec4 r0 = texelFetch(bones, ivec2(b * 3, row), 0);
	vec4 r1 = texelFetch(bones, ivec2(b * 3 + 1, row), 0);
	vec4 r2 = texelFetch(bones, ivec2(b * 3 + 2, row), 0);
	return mat4(vec4(r0.x, r1.x, r2.x, 0.0), vec4(r0.y, r1.y, r2.y, 0.0), vec4(r0.z, r1.z, r2.z, 0.0), vec4(r0.w, r1.w, r2.w, 1.0));
}

void vertex() {
	int b = int(CUSTOM0.x + 0.5);
	int ra = int(INSTANCE_CUSTOM.x + 0.5);
	int rb = int(INSTANCE_CUSTOM.y + 0.5);
	float look = floor(INSTANCE_CUSTOM.z);
	float k = INSTANCE_CUSTOM.z - look;
	mat4 ma = bone(ra, b);
	mat4 mb = bone(rb, b);
	VERTEX = mix((ma * vec4(VERTEX, 1.0)).xyz, (mb * vec4(VERTEX, 1.0)).xyz, k);
	NORMAL = normalize(mix(mat3(ma) * NORMAL, mat3(mb) * NORMAL, k));
	int code = int(look + 0.5);
	int hair = code / 64;
	int skin = (code / 8) % 8;
	int clothes = code % 8;
	int role = int(CUSTOM0.y + 0.5);
	v_col = COLOR.rgb;
	if (role == 1) v_col = skin_colors[skin];
	else if (role == 2) v_col = hair_colors[hair];
	else if (role == 3) v_col = clothes_colors[clothes];
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = roughness_value;
}
