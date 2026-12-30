shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A stroke in the world that only draws over what is behind it: it never reads the screen.
#include "res://addons/stroke_kit/shaders/stroke_world_body.gdshaderinc"
