// ═══════════════════════════════════════════════════════════════════════════
//  Cómo envejece un color de lo construido (12-dic, BuildingAge): lo comparten el material de lo terminado
//  (building_age.gdshaderinc) y el del corte (rise.gdshader: mientras lo desarman, la casa vieja sigue vieja).
//    - el sol lo destiñe: lo de color vivo (la paja dorada, la madera anaranjada, la teja) se va al gris pardo y se
//      oscurece; la piedra casi no cambia; lo verde de las huertas está vivo y no se destiñe;
//    - la lluvia lo raya: vetas oscuras que bajan por las paredes;
//    - el musgo: manchas verde oscuro en lo que mira al cielo y está alto (el techo);
//    - el barro: la salpicadura de la lluvia al pie, hasta medio metro, con el borde roto (`grime`, más rápido).
//  Números PROPUESTOS.
// ═══════════════════════════════════════════════════════════════════════════
// Con su lugar fijo entre los valores por instancia: la misma malla lleva el overlay de la nieve (snow_overlay: cold, rot,
// ice en los primeros), y sin esto `wear` caía en el lugar de `cold` y la casa vieja salía escarchada.
instance uniform float wear : instance_index(10) = 0.0;    // 0 recién hecho … 1 muy viejo (BuildingAge.wear)
instance uniform float grime : instance_index(11) = 0.0;   // 0 … 1: el barro al pie (BuildingAge.grime)
const vec3 AGE_MOSS = vec3(0.0732, 0.0946, 0.022);         // el musgo seco de un techo viejo (sRGB 0.30, 0.34, 0.16)
const vec3 AGE_WEATHERED = vec3(0.2738, 0.233, 0.1789);    // el gris pardo de la madera y la paja viejas (sRGB 0.56, 0.52, 0.46)

// El ruido del terreno (TerrainView, 1024 px, se repite sin costura): una lectura de textura en vez de calcular un ruido
// 3D a mano en cada píxel (eso costaba de 0,3 a 0,8 ms con la aldea en pantalla). Para que valga en las paredes y en el
// techo, el punto se proyecta torcido: la altura corre el lugar en el plano.
global uniform sampler2D global_age_noise : filter_linear_mipmap, repeat_enable;

float age_noise(vec3 p) {
	return texture(global_age_noise, (p.xz + vec2(p.y * 0.7, -p.y * 0.45)) * 0.25).r;
}

// El color `c` (lineal) con los años: `wp` y `wn` el punto y la normal en el mundo, `my` el alto en el modelo
vec3 age_color(vec3 c, vec3 wp, vec3 wn, float my) {
	if (wear <= 0.001 && grime <= 0.001) return c;
	float n1 = age_noise(wp * 0.8);
	float n2 = age_noise(wp * 2.9 + vec3(7.1, 3.3, 1.7));
	float alive = smoothstep(0.004, 0.03, c.g - max(c.r, c.b));   // lo verde de las huertas y las macetas está vivo
	float w = clamp(wear * mix(0.75, 1.2, n1), 0.0, 1.0) * (1.0 - alive);
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float mx = max(c.r, max(c.g, c.b));
	float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.0001);
	// El sol destiñe lo de color vivo hacia el gris pardo (con su luz: lo claro sigue más claro que lo oscuro)
	c = mix(c, AGE_WEATHERED * (lum / 0.21), clamp(w * 0.75 * smoothstep(0.12, 0.55, sat), 0.0, 1.0));
	// Y lo oscurece: más a lo claro (la paja nueva brilla, la vieja no)
	c *= 1.0 - w * (0.1 + 0.22 * smoothstep(0.05, 0.4, lum));
	// La lluvia: vetas oscuras que bajan por las caras de pie
	float side = 1.0 - smoothstep(0.3, 0.6, abs(wn.y));
	float streak = texture(global_age_noise, vec2((wp.x + wp.z) * 5.0, wp.y * 0.4) * 0.25).r;
	c *= 1.0 - side * w * 0.22 * smoothstep(0.5, 0.85, streak);
	// El musgo: en lo que mira al cielo y está alto (el techo), a manchas que crecen con los años
	float up = smoothstep(0.45, 0.8, wn.y) * smoothstep(1.0, 1.6, my);
	float m = up * smoothstep(0.62, 0.78, n2 * 0.65 + n1 * 0.45 + w * 0.3) * w;
	c = mix(c, AGE_MOSS * mix(0.75, 1.15, n2) * (0.4 + lum * 2.0), clamp(m * 0.85, 0.0, 1.0));
	// El barro al pie: la salpicadura de la lluvia, con el borde roto
	float foot = 1.0 - smoothstep(0.12, 0.42 + 0.25 * n2, my);
	return mix(c, c * vec3(0.55, 0.47, 0.38), clamp(foot * grime * 0.85, 0.0, 1.0));
}
