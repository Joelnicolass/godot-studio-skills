shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// A fire in a 2D scene (Flames2D).
#include "res://addons/fire_kit/shaders/fire_look.gdshaderinc"

void fragment() {
	// The node's own colour: its alpha fades all of it.
	COLOR = fire_look(UV) * vec4(COLOR.rgb * COLOR.a, COLOR.a);
}
