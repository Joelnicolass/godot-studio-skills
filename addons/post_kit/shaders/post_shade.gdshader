// PostKit's shade pass: ambient occlusion and contact shadows (post_pass.gdshaderinc's POSTKIT_SHADE
// half), a full-screen quad PostStack draws first among the transparent things, before the blur pass
// (post_blur.gdshader), with a copy of the same look. It only darkens (ALBEDO 0, ALPHA = 1 - the light
// kept), the opaque scene alone. Unlit: where no sun shines, in Compatibility (its shadow lookup is
// per vertex) and with vertex shading forced; a pixel bright enough counts as sunlit there. Lit by the
// sun: post_shade_lit.gdshader.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;
// For PostStack.shade_skip_stencil, the stack builds a copy of this shader with the next line as
// "stencil_mode read, compare_not_equal, <value>;" (the value is a literal in a shader).
//postkit:stencil

#define POSTKIT_SHADE
#include "res://addons/post_kit/shaders/post_pass.gdshaderinc"
