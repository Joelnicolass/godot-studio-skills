// PostKit's shade pass lit by the sun (post_shade.gdshader's twin, the same uniforms): every pixel is
// lit where the picture is (LIGHT_VERTEX, rebuilt from depth), so the sun's light() gets the sun's own
// shadow and light there. Contact shadows then take only the sun's light, never where the shadow map
// already shades, and the occlusion only the rest of it. PostStack draws with it in Forward+ and
// Mobile while it has a sun.
//
// The quad also goes through the scene's other lights (their shadows are read before light() can
// skip them) and its decals, which land on it at the pixel's real place (an emissive one's emission
// shows twice): with many shadowed lamps or emissive decals, put PostStack.layers on a layer they
// leave out of their light_cull_mask or cull_mask (and the sun keeps). PostStack warns of the decals.
shader_type spatial;
render_mode fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, blend_premul_alpha,
		ambient_light_disabled, specular_disabled;
// For PostStack.shade_skip_stencil, the stack builds a copy of this shader with the next line as
// "stencil_mode read, compare_not_equal, <value>;" (the value is a literal in a shader).
//postkit:stencil

#define POSTKIT_SHADE
#define POSTKIT_LIT
#include "res://addons/post_kit/shaders/post_pass.gdshaderinc"
