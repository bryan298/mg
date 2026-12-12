// Lo talado vuelve a ser pradera (12-dic, Clearings): r cuánto se taló alrededor, g el día en que se taló; `global_day`
// la hora de juego. Lo leen el terreno (el color de cada cara) y el pasto (las matas que vuelven a crecer).
global uniform sampler2D global_clear_tex : filter_nearest, repeat_disable;
global uniform vec2 global_clear_map;
global uniform float global_day;
const float CLEAR_BARE_DAYS = 3.0;     // tierra pelada (Clearings.BARE_DAYS)
const float CLEAR_MEADOW_DAYS = 21.0;  // y pradera (Clearings.MEADOW_DAYS)

// Lo talado en el punto `xz` del mundo: (cuánto, cuánto volvió a crecer: 0 tierra pelada … 1 pradera)
vec2 clearing_at(vec2 xz) {
	vec2 c = texture(global_clear_tex, xz * global_clear_map.x + global_clear_map.y).rg;
	return vec2(c.r, smoothstep(CLEAR_BARE_DAYS, CLEAR_MEADOW_DAYS, global_day - c.g));
}
