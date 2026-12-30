shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// A stroke that bends the picture behind it.
#define STROKE_AIR
#include "res://addons/stroke_kit/shaders/stroke_canvas_body.gdshaderinc"
