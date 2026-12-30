shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A stroke in the world that bends the picture behind it.
#define STROKE_AIR
#include "res://addons/stroke_kit/shaders/stroke_world_body.gdshaderinc"
