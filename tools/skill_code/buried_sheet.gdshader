// A white sheet that uses over_ground.gdshaderinc, for check.gd.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled;

#include "res://code/over_ground.gdshaderinc"

uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ground = vec4(0.0, 1.0, 0.0, 0.0);

void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = over_ground(depth, SCREEN_UV, -VERTEX.z, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, ground);
}
