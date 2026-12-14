// PostKit's blur pass: the effects that move or blur the picture (post_pass.gdshaderinc's POSTKIT_BLUR
// half), a full-screen quad PostStack draws right after the shade pass, before every other transparent
// thing, with a copy of the same look: the shockwaves' bend (rings, lens pulse), a soft far depth of
// field and a radial speed blur. It reads the screen copy, which holds only the opaque scene, so the
// transparent things (mist, particles, glass) are drawn over what it blurs, sharp, instead of being
// replaced by it. Where it moves or blurs nothing it draws nothing (premultiplied alpha, ALPHA 0).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;

#define POSTKIT_BLUR
#include "res://addons/post_kit/shaders/post_pass.gdshaderinc"
