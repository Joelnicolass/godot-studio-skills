// PostKit's main pass: ONE full-screen quad, drawn last among the transparent things, in Forward+,
// Mobile and Compatibility (the web's): what a lens does over everything. It darkens the corners
// (vignette), adds the colour fringes (the lens's and the kicks') and adds light (god rays, glare). The
// effects that move or blur the picture (shockwaves, depth of field, speed blur) are the blur pass's
// (post_blur.gdshader), drawn before the transparent things; this pass reads the opaque scene (the
// screen texture) and its depth to know where. Each effect is a file of its own
// (post_*.gdshaderinc), and the passes' body is post_pass.gdshaderinc. A look (looks/*.tres) holds the
// numbers of every effect, the other passes' too; PostStack draws copies of it and writes
// post_feed.gdshaderinc's uniforms.
//
// It blends with premultiplied alpha, so what it does not darken stays as it was underneath,
// transparent things drawn before it included; colour fringes add their difference over it.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;

#include "res://addons/post_kit/shaders/post_pass.gdshaderinc"
