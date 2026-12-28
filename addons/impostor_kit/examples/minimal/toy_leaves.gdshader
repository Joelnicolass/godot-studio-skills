shader_type spatial;
render_mode cull_disabled;

// Leaves cut out of each quad, that sway. It shows the two things that a shader of your own can do for its impostor:
// leave its pixels to it, and leave out of the photos what must not be there.

uniform vec3 color : source_color = vec3(0.22, 0.42, 0.12);
uniform float sway_m = 0.03;
uniform float impostor_from_m = 1e6;
uniform float impostor_fade_m = 5.0;

#include "res://addons/impostor_kit/shaders/impostor_fade.gdshaderinc"

varying float shade;
varying flat float away;

void vertex() {
	shade = COLOR.r;
	away = distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
#ifndef IMPOSTOR_SHOT
	VERTEX.x += sin(TIME * 1.5 + VERTEX.y + NODE_POSITION_WORLD.x) * sway_m;
#endif
}

void fragment() {
	if (is_impostor_pixel(away, impostor_from_m, impostor_fade_m, FRAGCOORD.xy)) {
		discard;
	}
	// Four leaves per quad, each one an ellipse.
	vec2 spot = fract(UV * 2.0) - 0.5;
	spot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * spot;
	ALPHA = 1.0 - dot(spot * vec2(2.0, 3.6), spot * vec2(2.0, 3.6));
	ALPHA_SCISSOR_THRESHOLD = 0.1;
	ALBEDO = color * mix(0.6, 1.3, fract(dot(floor(UV * 2.0), vec2(0.37, 0.61)) + shade * 7.0));
	ROUGHNESS = 0.8;
	AO = shade;
	BACKLIGHT = color * 0.3;
}
