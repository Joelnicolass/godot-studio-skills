// PostKit's main pass: ONE full-screen quad that reads the opaque scene (the screen texture) and its
// depth and draws every effect but the shade in one go, in Forward+, Mobile and Compatibility (the
// web's): the shockwaves (rings, lens pulse) and the lens (vignette, colour fringes), a soft far depth
// of field, a radial speed blur, god rays and glare. Full-screen passes do not chain in Godot (they
// all read the same copy of the screen), so it is one pass with a switch per effect; each effect is a
// file of its own (post_*.gdshaderinc), and the pass's body is post_pass.gdshaderinc. A look
// (looks/*.tres) holds the numbers of every effect, the shade pass's too (post_shade.gdshader:
// ambient occlusion and contact shadows); PostStack draws a copy of it and writes
// post_feed.gdshaderinc's uniforms.
//
// It blends with premultiplied alpha, so what it does not bend or blur stays as it was underneath,
// transparent things drawn before it included; colour fringes add their difference over it.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled,
		shadows_disabled, blend_premul_alpha;

#include "res://addons/post_kit/shaders/post_pass.gdshaderinc"
