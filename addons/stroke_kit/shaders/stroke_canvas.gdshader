shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// A stroke that only draws over the picture: it never reads the screen, which is what costs the most on a phone.
#include "res://addons/stroke_kit/shaders/stroke_canvas_body.gdshaderinc"
