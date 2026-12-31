// The two functions of heat_air.gdshaderinc on a flat sheet, for check.gd.
shader_type spatial;
render_mode unshaded, depth_draw_never;

#include "res://code/heat_air.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float bend = 0.0;
uniform bool show_room = false;

void fragment() {
	vec3 behind = through_heat(screen, SCREEN_UV, vec2(bend, 0.0), 1.0, VIEWPORT_SIZE);
	ALBEDO = show_room ? vec3(room_for_light(screen, SCREEN_UV)) : behind;
	ALPHA = 1.0;
}
