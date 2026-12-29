shader_type spatial;
render_mode specular_schlick_ggx, blend_mix, depth_draw_never, specular_occlusion_disabled;

// Over the ground, the water again, only where it reflects something of the screen.
#define REFLECTIONS
#include "res://addons/ground_kit/ground/soft_ground.gdshaderinc"
